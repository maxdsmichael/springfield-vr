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
#   impact    override for a drop or a strike when the assembly sounds different from its main material
# Cloth only (lib/interact/cloth.gd):
#   sheet     kilograms for a square metre
#   stiff     0 stretches like a net, 1 hardly at all
#   settles   how quickly a swinging cloth comes to rest: higher is sooner
#   drag      how much the air slows it
class_name Matter
extends RefCounted

const KINDS := {
	"wood": {"density": 40.0, "bounce": 0.2, "friction": 0.6, "sound": "wood"},
	"picture_frame": {"density": 40.0, "bounce": 0.2, "friction": 0.6, "sound": "wood", "impact": "picture_knock"},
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


# The mesh keeps its spec extras even when its physics body lives under the house's solids.
static func _struck_part(body: Node) -> Node:
	var thing := Holdable.of(body)
	if thing is Carried:
		return (thing as Carried).looks
	if thing:
		return thing.part
	return body.get_meta("prop") if body.has_meta("prop") else null


static func surface(body: Node) -> String:
	var carried := Holdable.of(body) as Carried
	if carried:
		# Runtime props such as a loose sheet can have a material without an imported mesh.
		var material: Variant = KINDS.find_key(carried.kind)
		if material != null:
			return material
	var part := _struck_part(body)
	while part != null:
		var info := House.extras(part)
		if info.has("cloth"):
			return "cloth"
		if info.has("material"):
			return info.material
		if info.get("kind", "") in ["wall", "floor", "trim", "ceiling", "prop"]:
			return "wood"
		part = part.get_parent()
	return ""


# Doors, controls and playable instruments already voice their own hand contacts.
static func knock_on(body: Node) -> String:
	var thing := Holdable.of(body)
	if thing is Door or thing is Knob:
		return ""
	var part := _struck_part(body)
	while part != null:
		var info := House.extras(part)
		if info.has("button") or info.has("knob") or info.get("behaviour", "") in ["piano", "xylophone", "wall_picture", "punching_bag"]:
			return ""
		part = part.get_parent()
	match surface(body):
		"wood", "picture_frame": return "door_knock"
		"metal": return "knock_metal"
		"cloth": return "knock_cloth"
		"ceramic": return "knock_ceramic"
		"plastic": return "knock_plastic"
		"glass": return "land_glass"
		"paper", "rubber": return "land_soft"
	return ""


# Give a body the weight and feel of what the part's extras say it is made of.
static func apply(body: RigidBody3D, size: AABB, info: Dictionary) -> void:
	var kind := of(info)
	body.mass = info.get("mass", clampf(size.get_volume() * kind.density, 0.05, 12.0))
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.bounce = kind.bounce
	body.physics_material_override.friction = kind.friction


# The colour a mesh is mostly painted in: the colour most of its corners use, over all its surfaces. A
# piece cut from the PS3 game can be two surfaces (a few palette corners at a curtain's hem, the rest its
# own cloth picture), so every surface counts, by its corners, and corners vote by colour, not by spot:
# a patterned picture spreads one colour over many spots.
static func colour_of(pattern: MeshInstance3D) -> Color:
	if pattern == null or pattern.mesh == null:
		return Color.WHITE
	var votes := {}    # a colour, rounded so near shades count together -> corners
	var shades := {}   # the same key -> the colour itself
	for surface in pattern.mesh.get_surface_count():
		var paint := pattern.get_active_material(surface) as BaseMaterial3D
		var arrays := pattern.mesh.surface_get_arrays(surface)   # any mesh: an imported one, or a box made in code
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if paint and paint.albedo_texture and arrays[Mesh.ARRAY_TEX_UV] else PackedVector2Array()
		if uvs.is_empty():
			var colour := paint.albedo_color if paint else Color.WHITE
			var corners: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var key := Vector3i(roundi(colour.r * 32.0), roundi(colour.g * 32.0), roundi(colour.b * 32.0))
			votes[key] = votes.get(key, 0) + corners
			shades[key] = colour
			continue
		var picture := paint.albedo_texture.get_image()
		if picture.is_compressed():
			picture.decompress()
		for uv: Vector2 in uvs:
			var colour := picture.get_pixel(posmod(int(uv.x * picture.get_width()), picture.get_width()), posmod(int(uv.y * picture.get_height()), picture.get_height()))
			var key := Vector3i(roundi(colour.r * 32.0), roundi(colour.g * 32.0), roundi(colour.b * 32.0))
			votes[key] = votes.get(key, 0) + 1
			shades[key] = colour
	if votes.is_empty():
		return Color.WHITE
	var most: Vector3i = votes.keys()[0]
	for key: Vector3i in votes:
		if votes[key] > votes[most]:
			most = key
	return shades[most]
