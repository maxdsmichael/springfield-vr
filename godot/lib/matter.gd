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
static func _struck_part(body: Node, shape_index := -1) -> Node:
	if shape_index >= 0 and body is CollisionObject3D:
		var owner: Object = body.shape_owner_get_owner(body.shape_find_owner(shape_index))
		if owner and owner.has_meta("prop"):
			return owner.get_meta("prop")
	if body.has_meta("prop"):
		return body.get_meta("prop")
	var thing := Holdable.of(body)
	if thing is Carried:
		return thing.looks
	return thing.part if thing else null


static func surface(body: Node, shape_index := -1, at := Vector3.INF) -> String:
	if body.has_meta("surface"):
		return body.get_meta("surface")
	var part := _struck_part(body, shape_index)
	while part:
		var info := House.extras(part)
		if at.is_finite() and info.has("contact_boxes"):
			var point: Vector3 = part.to_local(at)
			var bounds: Array = info.contact_boxes
			var names: PackedStringArray = info.contact_surfaces.split("|")
			for i in names.size():
				var j := i * 6
				var lo := Vector3(bounds[j], bounds[j + 1], bounds[j + 2])
				var hi := Vector3(bounds[j + 3], bounds[j + 4], bounds[j + 5])
				if AABB(lo, hi - lo).grow(0.004).has_point(point):
					return names[i]
		if info.has("cloth"):
			return "cloth"
		if info.has("surface") or info.has("material"):
			return info.get("surface", info.get("material", "wood"))
		if info.get("handle", false):
			return "metal"
		if info.get("kind", "") in ["wall", "floor", "trim", "ceiling", "beyond"]:
			return "wood"
		part = part.get_parent()
	var thing := Holdable.of(body)
	if thing is Cloth:
		return "cloth"
	if thing is Carried:
		var material: Variant = KINDS.find_key(thing.kind)
		if material != null:
			return material
	if thing or body.has_meta("prop"):
		return "wood"
	return ""


# Soft materials absorb a hard strike from either side. On a hard surface, hear what was struck.
static func contact_cue(target: String, striker := "") -> String:
	if target.is_empty():
		return ""
	if target in ["cloth", "carpet"] or striker in ["cloth", "carpet"]:
		return "knock_cloth"
	if target in ["grass", "rubber"] or striker in ["grass", "rubber"]:
		return "land_soft"
	if target == "paper" or striker == "paper":
		return "paper_rustle"
	match target:
		"wood": return "door_knock"
		"picture_frame": return "picture_knock"
		"metal": return "knock_metal"
		"ceramic": return "knock_ceramic"
		"concrete": return "knock_concrete"
		"plastic": return "knock_plastic"
		"glass": return "land_glass"
	return ""


# Door faces, hanging frames, the bag and musical keys have a dedicated contact voice.
# The piano case and the xylophone frame still sound like the material that was hit.
static func knock_on(body: Node, shape_index := -1, striker := "", at := Vector3.INF) -> String:
	var part := _struck_part(body, shape_index)
	if Holdable.of(body) is Door and (not striker.is_empty() or not (part and House.extras(part).get("handle", false))):
		return ""
	var piece := part
	while piece:
		var info := House.extras(piece)
		if piece.get_meta("voices_contact", false) or info.get("behaviour", "") in ["punching_bag", "wall_picture"]:
			return ""
		piece = piece.get_parent()
	return contact_cue(surface(body, shape_index, at), striker)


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
