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
#   rings     it rings when it lands on anything hard, so you hear it (land_<sound>), not what it fell on:
#             a steel kettle grill on the patio clangs. On something soft (grass, a rug) the soft wins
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
	"sheet_metal": {"density": 150.0, "bounce": 0.15, "friction": 0.4, "sound": "sheet_metal", "impact": "land_sheet_metal", "rings": true},
	"glass": {"density": 400.0, "bounce": 0.1, "friction": 0.4, "sound": "glass", "rings": true, "breaks": 4.5},
	"ceramic": {"density": 500.0, "bounce": 0.1, "friction": 0.5, "sound": "glass", "breaks": 5.0, "break_cue": "break_ceramic"},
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
	if rings(striker):
		return "land_" + KINDS[striker].sound
	match target:
		"wood": return "door_knock"
		"picture_frame": return "picture_knock"
		"metal", "sheet_metal": return "knock_metal"
		"ceramic": return "knock_ceramic"
		"concrete": return "knock_concrete"
		"plastic": return "knock_plastic"
		"glass": return "land_glass"
	return ""


# Steel and glass are heard on anything hard.
static func rings(material: String) -> bool:
	return KINDS.get(material, {}).get("rings", false)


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


# A light touch on a tile, with paper or with a pan is nearly all treble. Godot used to cut that for being quiet
# (Sounds.clear), and so these were lighter still. Now they are played softer instead: this many decibels less for
# each one below LIGHT, and never more than the second number. A knock or a drop stays as it is.
const LIGHT := -11.3   # decibels: louder than this, a touch at arm's length never lost any treble
const SOFTER := {"knock_ceramic": Vector2(1.2, 9.0), "paper_rustle": Vector2(0.8, 6.0), "land_metal": Vector2(0.35, 4.0)}


static func _light(cue: String, loud: float) -> float:
	var softer: Vector2 = SOFTER.get(cue, Vector2.ZERO)
	return loud - minf(maxf(LIGHT - loud, 0.0) * softer.x, softer.y)


# Sample the spill at the contact itself. The sound source can sit above it on the
# listener's side of a thin floor. One impact owns the sound even when both objects ring.
# Gives back its player, or null when the target answered in a voice of its own.
static func play_contact(cue: String, target: Node, striker: Node, at: Vector3, source: Vector3, loud: float, material := "") -> AudioStreamPlayer3D:
	# A closed container can sound different at each point along its wall.
	# Still use the usual impact strength, wet-hand damping and haptics.
	var custom := target.has_meta(&"contact_voice") and not cushioned(cue)
	var pitch := randf_range(0.97, 1.03)
	if not Settings.pc_detail and not custom:
		return Sounds.play(cue, source, _light(cue, loud), pitch)
	var struck := Holdable.of(target)
	var saturation: float = struck.dampness() if struck is Cloth else 0.0
	var strike_db := loud
	var moving_cup := Vessel.on_body(striker.body) if striker is Carried else null
	var depth := Water.spill_mm_at(at, clampf(0.3 + db_to_linear(loud), 0.35, 1.0), moving_cup)
	var damp := depth > 0.0 or _damp_at(striker, at) or _damp_at(struck, at)
	if depth > 0.0 or saturation >= 0.6:
		# Only fresh water wets the next spot. Repeated taps cannot renew the timer.
		if striker is Carried:
			striker.mark_wet(at)
		elif striker is XRController3D:
			striker.set_meta("wet_until_ms", Time.get_ticks_msec() + Water.DAMP_MS)
	var hit_cup := Vessel.on_body(target)
	var fill := maxf(_shake(hit_cup, at), _shake(moving_cup, at))
	var soft := cushioned(cue)
	if striker is XRController3D:
		_tap(striker, cue, loud, soft, damp or saturation >= 0.25, hit_cup)
	if not soft:
		# A pan or mug landing rings differently from a knuckle on tile.
		if moving_cup and cue in ["knock_concrete", "knock_ceramic", "knock_metal", "door_knock"]:
			match material:
				"metal":
					if loud > -8.0 and cue != "door_knock":
						cue = "pan_clang"
						pitch *= 0.85
						loud -= 3.0
					else:
						cue = "land_metal"
				"plastic": cue = "land_plastic"
				"ceramic": cue = "knock_ceramic"
		# Water loads the vibrating walls. Ice locks them more firmly.
		pitch *= 1.0 - 0.19 * fill
		loud -= 4.5 * fill
	elif saturation > 0.0:
		pitch *= 1.0 - 0.14 * saturation
		if saturation > 0.75 and loud > -12.0 and depth == 0.0:
			Sounds.play("soap_slip", source, loud - 21.0, 0.78)
	loud = _light(cue, loud)
	if damp:
		if striker is XRController3D and cue == "knock_plastic":
			cue = "bop_hit_2"   # this take is a hand slapping wet plastic
		elif depth > 0.0 and striker is Carried:
			var deep := depth >= 3.0 and strike_db > -15.0
			Sounds.play("puddle_splash_3" if deep else "puddle_splash_1", source, strike_db - (5.0 if deep else 8.0))
		loud -= 6.0 if depth > 0.0 else 4.0
	elif saturation > 0.0:
		loud -= 4.0 * smoothstep(0.0, 0.75, saturation)
	if custom:
		target.get_meta(&"contact_voice").call(at, source, loud)
		return null
	return Sounds.play(cue, source, loud, pitch)


static func _shake(cup: Vessel, at: Vector3) -> float:
	if not cup or cup.water <= 0.0:
		return 0.0
	if cup.free_water() > 0.002:
		cup.stir_ripples_at(at)
	var solid := cup.ice.litres if cup.ice else 0.0
	return clampf((cup.water + solid * 0.35) / cup.holds, 0.0, 1.25)


static func cushioned(cue: String) -> bool:
	return cue == "knock_cloth" or cue == "land_soft" or cue == "paper_rustle"


# A hand rap has already crossed the speed and repeat thresholds in SurfaceKnocks.
# Held objects get their own feedback from Carried, never a second pulse here.
static func _tap(hand: XRController3D, cue: String, loud: float, soft: bool, damp: bool, cup: Vessel) -> void:
	var strength := lerpf(0.16, 0.55, clampf((loud + 20.0) / 14.0, 0.0, 1.0))
	if damp:
		strength *= 0.72
	var temperature := cup.thermal_state() if cup else 0
	if soft:
		Haptics.pulse(hand, strength * 0.47, 0.049, 109.0)
	elif temperature > 0:
		Haptics.pulse(hand, strength, 0.076, 136.0)
	elif temperature < 0:
		Haptics.pulse(hand, strength, 0.036, 210.0)
	elif cue == "door_knock" or cue == "knock_plastic":
		Haptics.pulse(hand, strength * 0.82, 0.043, 149.0)
	else:
		Haptics.pulse(hand, strength, 0.032, 189.0)


static func _damp_at(thing: Node, at: Vector3) -> bool:
	if thing is XRController3D:
		return int(thing.get_meta("wet_until_ms", 0)) > Time.get_ticks_msec()
	return thing is Carried and thing.wet_at(at)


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
#
# A plain surface's colour and corner count cost nothing to ask of a room's mesh. A pictured surface's
# votes need its corners and its picture read back from the graphics: a stall. `read` is what
# pictures_of read before: given, the colour is worked out from that, whatever colours the mesh has
# been painted since (a room's light, a fresh material); only a picture it has not read is read now.
static func colour_of(pattern: MeshInstance3D, read := {}) -> Color:
	if pattern == null or pattern.mesh == null:
		return Color.WHITE
	# Coloured glass drawn by a shader has no StandardMaterial albedo to sample.
	if pattern.has_meta(&"shard_colour"):
		return pattern.get_meta(&"shard_colour")
	var votes := {}    # a colour, rounded so near shades count together -> corners
	var shades := {}   # the same key -> the colour itself
	for surface in pattern.mesh.get_surface_count():
		var picture := picture_on(pattern, surface)
		if picture == null:
			var paint := pattern.get_active_material(surface) as BaseMaterial3D
			var colour := paint.albedo_color if paint else Color.WHITE
			var key := Vector3i(roundi(colour.r * 32.0), roundi(colour.g * 32.0), roundi(colour.b * 32.0))
			votes[key] = votes.get(key, 0) + _corners(pattern.mesh, surface)
			shades[key] = colour
			continue
		var counted: Array = read.get([pattern.mesh, surface, picture], [])
		if counted.is_empty():
			counted = _read_picture(pattern.mesh, surface, picture)
		for key: Vector3i in counted[0]:   # in the order the corners first met them, as if counted here
			votes[key] = votes.get(key, 0) + counted[0][key]
			shades[key] = counted[1][key]
	if votes.is_empty():
		return Color.WHITE
	var most: Vector3i = votes.keys()[0]
	for key: Vector3i in votes:
		if votes[key] > votes[most]:
			most = key
	return shades[most]


# The picture a surface's corners vote by (colour_of), or null where its own colour votes: no picture, no
# corners to place on one, or not painted with a BaseMaterial3D.
static func picture_on(pattern: MeshInstance3D, surface: int) -> Texture2D:
	var paint := pattern.get_active_material(surface) as BaseMaterial3D
	if paint == null or paint.albedo_texture == null:
		return null
	var mesh := pattern.mesh
	if mesh is ArrayMesh:   # any mesh from a room: it knows what its corners have, without reading itself back
		if ((mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_TEX_UV) == 0 or (mesh as ArrayMesh).surface_get_array_len(surface) == 0:
			return null
	elif not mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV]:   # a box made in code: read back, as before
		return null
	return paint.albedo_texture


# How many corners a surface has. A room's mesh (an ArrayMesh) keeps the count; any other is read back.
static func _corners(mesh: Mesh, surface: int) -> int:
	if mesh is ArrayMesh:
		return (mesh as ArrayMesh).surface_get_array_len(surface)
	return (mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()


# What colour_of reads back from the graphics for a mesh as it is painted now: each pictured surface's
# votes, under [mesh, surface, picture]. Those in `had` are kept, not read again.
static func pictures_of(pattern: MeshInstance3D, had := {}) -> Dictionary:
	var read := {}
	if pattern == null or pattern.mesh == null:
		return read
	for surface in pattern.mesh.get_surface_count():
		var picture := picture_on(pattern, surface)
		if picture:
			var key := [pattern.mesh, surface, picture]
			read[key] = had[key] if had.has(key) else _read_picture(pattern.mesh, surface, picture)
	return read


# One pictured surface's votes: [rounded colour -> corners, rounded colour -> the colour], each corner
# voting with the picture's colour at its spot. Reads the corners and the picture back: slow.
static func _read_picture(mesh: Mesh, surface: int, texture: Texture2D) -> Array:
	var votes := {}
	var shades := {}
	var uvs: PackedVector2Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV]
	var picture := texture.get_image()
	if picture.is_compressed():
		picture.decompress()
	for uv: Vector2 in uvs:
		var colour := picture.get_pixel(posmod(int(uv.x * picture.get_width()), picture.get_width()), posmod(int(uv.y * picture.get_height()), picture.get_height()))
		var key := Vector3i(roundi(colour.r * 32.0), roundi(colour.g * 32.0), roundi(colour.b * 32.0))
		votes[key] = votes.get(key, 0) + 1
		shades[key] = colour
	return [votes, shades]
