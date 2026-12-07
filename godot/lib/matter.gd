# What a thing is made of: how heavy it is, how it bounces and slides, whether it breaks, how it
# sounds when it lands, and, for cloth, how it hangs. One table, so every glass in the house behaves
# like glass and nobody tunes a cup by hand.
#
# A room spec names one with "material" on a grabbable prop or a loose part (docs/room-spec.md).
# "mass" there, in kilograms, overrides the weight worked out here. Nothing named: wood.
#
# To add a material, add a line. To change how one feels, change its line: everything made of it follows.
#   density   kilograms for a cubic metre of its bounding box (most things are part air)
#   bounce    0 lands dead, 1 keeps all its speed
#   friction  0 ice, 1 rubber on a table
#   breaks    metres a second: landing faster than this, it shatters (lib/interact/carried.gd). Left out: never
#   sound     what it sounds like when it lands, and when it breaks: sounds/land_<sound> and break_<sound> (lib/sounds.gd)
# Cloth only (lib/interact/cloth.gd):
#   sheet     kilograms for a square metre
#   stiff     0 stretches like a net, 1 hardly at all
#   settles   how quickly a swinging cloth comes to rest: higher is sooner
#   drag      how much the air slows it
class_name Matter
extends RefCounted

const KINDS := {
	"wood": {"density": 40.0, "bounce": 0.2, "friction": 0.6, "sound": "wood"},
	"metal": {"density": 150.0, "bounce": 0.15, "friction": 0.4, "sound": "metal"},
	"glass": {"density": 400.0, "bounce": 0.1, "friction": 0.4, "sound": "glass", "breaks": 4.5},
	"ceramic": {"density": 500.0, "bounce": 0.1, "friction": 0.5, "sound": "glass", "breaks": 5.0},
	"plastic": {"density": 80.0, "bounce": 0.35, "friction": 0.5, "sound": "plastic"},
	"rubber": {"density": 300.0, "bounce": 0.8, "friction": 0.9, "sound": "soft"},
	"paper": {"density": 100.0, "bounce": 0.05, "friction": 0.6, "sound": "soft"},
	"cloth": {"density": 30.0, "bounce": 0.0, "friction": 0.9, "sound": "soft", "sheet": 0.6, "stiff": 0.9, "settles": 2.5, "drag": 0.2},
}


static func of(info: Dictionary) -> Dictionary:
	return KINDS[info.get("material", "wood")]


# Give a body the weight and feel of what the part's extras say it is made of.
static func apply(body: RigidBody3D, size: AABB, info: Dictionary) -> void:
	var kind := of(info)
	body.mass = info.get("mass", clampf(size.get_volume() * kind.density, 0.05, 12.0))
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.bounce = kind.bounce
	body.physics_material_override.friction = kind.friction


# The colour a mesh is mostly painted in: its palette picture, at the spot most of its corners use.
static func colour_of(pattern: MeshInstance3D) -> Color:
	if pattern == null:
		return Color.WHITE
	var paint := pattern.get_active_material(0) as BaseMaterial3D
	if paint == null or paint.albedo_texture == null:
		return paint.albedo_color if paint else Color.WHITE
	var picture := paint.albedo_texture.get_image()
	if picture.is_compressed():
		picture.decompress()
	var votes := {}
	for uv: Vector2 in pattern.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]:
		var spot := Vector2i(posmod(int(uv.x * picture.get_width()), picture.get_width()), posmod(int(uv.y * picture.get_height()), picture.get_height()))
		votes[spot] = votes.get(spot, 0) + 1
	var most: Vector2i = votes.keys()[0]
	for spot: Vector2i in votes:
		if votes[spot] > votes[most]:
			most = spot
	return picture.get_pixelv(most)
