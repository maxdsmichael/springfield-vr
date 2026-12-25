# The light of the lamps on a PC: what a program can see of it. Run it with `--room lamps --pc-detail`.
extends RefCounted

const LAMP := preload("res://behaviours/lamp.gd")
const MIRROR := preload("res://behaviours/mirror.gd")
const Detail := preload("res://lib/pc_detail.gd")
# The other drawing layers that have a name: the yards, what is put away, the picture cars, the cinema, the swing,
# what the sun leaves out, and what stands in the shade indoors with its parts of the day.
const TAKEN := [1, House.YARD_SURFACE, RoomView.PARKED, preload("res://town/opening/cues.gd").CABIN,
		preload("res://town/opening/screen.gd").LAYER, preload("res://town/fronts/swing.gd").EYE, preload("res://town/home/home.gd").SUNLESS,
		RoomView.INDOORS, RoomView.SUNNY]


func run(t: Node) -> void:
	if not Settings.pc_detail:
		t.check("without PC detail no lamp casts a light", t.app.house.find_children("BulbLight", "", true, false).is_empty())
		return
	_below(t)
	var screen: Viewport = t.get_viewport()
	var sizes := range(4).map(screen.get_positional_shadow_atlas_quadrant_subdiv)
	t.check("a lamp keeps the size of its shadow map when you look away %s" % [sizes], sizes.min() == sizes.max())
	_maps(t)
	await _stays_in(t)
	_steps(t)
	await _rests(t)


# What moves has the shadow maps of the lamps near it drawn again. In a house at rest nothing may do that all the time.
func _rests(t: Node) -> void:
	var were := {}
	for part: MeshInstance3D in t.app.house.find_children("*", "MeshInstance3D", true, false):
		if part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not part is SoftBody3D and part.is_visible_in_tree():
			were[part] = part.global_transform
	await t._frames(20)
	var moved: Array = were.keys().filter(func(part: Variant) -> bool: return is_instance_valid(part) and not part.global_transform.is_equal_approx(were[part]))
	t.check("nothing that throws a shadow moves all the time %s" % [moved.map(func(part: Node) -> String: return String(t.app.house.get_path_to(part)))],
			not were.is_empty() and moved.is_empty())


# The atlas has 64 maps, and a round lamp takes two. Here all lamps, windows and screens burn at once, as seen from each room.
func _maps(t: Node) -> void:
	var lights: Array = t.app.find_children("*", "Light3D", true, false) \
			.filter(func(light: Light3D) -> bool: return light.shadow_enabled and not light is DirectionalLight3D)
	var most := 0
	for room: AABB in t.app.house.view.rooms.values():
		for turn in 24:
			var ahead := Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 24.0)
			var wanted := 0
			for light: Light3D in lights:
				var box: AABB = light.global_transform * light.get_aabb()
				var way := box.get_center() - room.get_center()
				var wide := asin(minf(1.0, box.size.length() / 2.0 / maxf(way.length(), 0.01)))
				var far := light.distance_fade_enabled and light.global_position.distance_to(room.get_center()) > light.distance_fade_shadow + light.distance_fade_length
				if not far and ahead.angle_to(way) - wide < deg_to_rad(62.0):     # a headset sees a little less to the sides
					wanted += 2 if light is OmniLight3D else 1
			most = maxi(most, wanted)
	t.check("there is a shadow map for each lamp in view (at most %d of 64 wanted)" % most, most > 0 and most <= 64)


# A shade, a glass or a candle that hangs lower than the light stands in it, and the table stays dark.
func _below(t: Node) -> void:
	var dark: Array[String] = []
	var seen := 0
	for lamp: Node in t.app.house.behaviours:
		if not lamp is LAMP or not lamp.lights_room or t.app.house._yards.has(String(lamp.room.name)):
			continue
		seen += 1
		var light := lamp.prop.find_child("BulbLight", true, false) as SpotLight3D
		if light == null:
			dark.append("%s has no light" % lamp.name)
			continue
		for part: Node in [lamp.prop] + lamp.prop.find_children("*", "MeshInstance3D", true, false):
			if part is MeshInstance3D and part.mesh and not part.has_meta("no_ink") and not String(part.name).begins_with("moving") \
					and (part.global_transform * part.get_aabb()).position.y < light.global_position.y:
				dark.append("%s: %s" % [lamp.name, part.name])
	t.check("each of %d ceiling lamps shines from below all of itself %s" % [seen, dark], seen > 0 and dark.is_empty())
	var chandelier := t.app.house.find_child("ceiling chandelier", true, false) as Node3D
	var body := chandelier.find_child("chandelier body", true, false) as Node3D if chandelier else null
	var light := chandelier.find_child("BulbLight", true, false) as Node3D if chandelier else null
	t.check("the chandelier's light hangs under the middle of its candles", body and light
			and Vector2(light.global_position.x - body.global_position.x, light.global_position.z - body.global_position.z).length() < 0.02)


# In the shade only the paint tells the tread of a concrete step from its riser.
func _steps(t: Node) -> void:
	for named: String in ["front step", "front steps", "patio steps"]:
		var steps := t.app.house.find_child(named, true, false) as MeshInstance3D
		var corners := 0
		var alike := 0
		for surface in steps.mesh.get_surface_count():
			var arrays := steps.mesh.surface_get_arrays(surface)
			if not "concrete" in steps.get_active_material(surface).resource_name:
				continue
			for i in arrays[Mesh.ARRAY_NORMAL].size():
				var light: float = arrays[Mesh.ARRAY_COLOR][i].v if arrays[Mesh.ARRAY_COLOR] else 1.0
				var up: float = arrays[Mesh.ARRAY_NORMAL][i].y
				corners += 1
				if up > 0.95 and light < 0.95 or absf(up) < 0.1 and light > 0.9:
					alike += 1
		t.check("the risers of the %s are darker than the treads (%d of %d corners are not)" % [named, alike, corners], corners > 0 and alike == 0)


# A lamp must not shine through a closed wall, and must not go out because you look away from its room.
func _stays_in(t: Node) -> void:
	var house: House = t.app.house
	var walls: Array = house.get_children() \
			.filter(func(node: Node) -> bool: return node is MeshInstance3D and node.layers & Detail.PARTY_WALL) \
			.map(func(wall: MeshInstance3D) -> TriangleMesh: return wall.mesh.generate_triangle_mesh())
	var leaks: Array[String] = []
	var lights: Array[Light3D] = []
	for named: String in ["BulbLight", "WindowLight", "ScreenLight"]:
		for light: Light3D in house.find_children(named, "Light3D", true, false):
			lights.append(light)
			if not light.shadow_enabled or not light.shadow_caster_mask & Detail.PARTY_WALL \
					or light.distance_fade_enabled and light.distance_fade_shadow < light.distance_fade_begin:
				leaks.append(String(house.get_path_to(light)))
			elif light is SpotLight3D and light.name == &"BulbLight":
				var met := 0
				for i in 16:
					var far := light.global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0) * 12.0
					if walls.any(func(wall: TriangleMesh) -> bool: return not wall.intersect_segment(light.global_position, far).is_empty()):
						met += 1
				if met < 9:     # the rest are doorways and windows
					leaks.append("%s meets a wall in %d directions of 16" % [house.get_path_to(light), met])
	t.check("walls hold the light of all %d lamps, windows and screens %s" % [lights.size(), leaks], lights.size() > 30 and leaks.is_empty())
	# A room can stand over the garden. A shadow map only has the back of a face, so the back is what must be hit.
	var faces: Array = house.get_children().filter(func(node: Node) -> bool: return node is MeshInstance3D and node.layers & Detail.PARTY_WALL) \
			.map(func(wall: MeshInstance3D) -> PackedVector3Array: return wall.mesh.get_faces())
	var through: Array[String] = []
	for light in lights:
		var aim := (-light.global_basis.z if light is SpotLight3D else Vector3.DOWN) * 12.0
		if not faces.any(func(wall: PackedVector3Array) -> bool:
			for i in range(0, wall.size(), 3):
				if Plane(wall[i], wall[i + 1], wall[i + 2]).normal.dot(aim) > 0.0 \
						and Geometry3D.segment_intersects_triangle(light.global_position, light.global_position + aim, wall[i], wall[i + 1], wall[i + 2]) != null:
					return true
			return false):
			through.append(String(house.get_path_to(light)))
	t.check("a floor or a wall stops the middle of each light %s" % [through], through.is_empty())
	t.check("the sun does not see the walls of the lamps", not t.app.sun.shadow_caster_mask & Detail.PARTY_WALL)
	var bare: Array = house.view.portals.filter(func(way: Dictionary) -> bool: return way.door and not way.door.part.has_node("Lamp wall"))
	t.check("a shut door stops the light too", bare.is_empty())
	var low: Array = house.view.portals.filter(func(way: Dictionary) -> bool:
		if not way.door or not way.door.part.has_node("Lamp wall"):
			return false
		var shade: MeshInstance3D = way.door.part.get_node("Lamp wall")
		return (shade.global_transform * shade.get_aabb()).end.y < way.box.end.y)
	t.check("and leaves no gap over the door %s" % [low.map(func(way: Dictionary) -> Array: return way.rooms)], low.is_empty())
	var others: Array = t.app.find_children("*", "GeometryInstance3D", true, false).filter(func(part: GeometryInstance3D) -> bool:
		return part.layers & Detail.PARTY_WALL and part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not part.name.begins_with("Lamp wall"))
	t.check("on the layer of the unseen walls nothing else throws a shadow %s" % [others], others.is_empty())
	var named := TAKEN + [Detail.PARTY_WALL]     # of numbers without a bit in common the sum is all their bits
	t.check("no two of the named drawing layers share a bit", named.reduce(func(all: int, one: int) -> int: return all + one)
			== named.reduce(func(all: int, one: int) -> int: return all | one))
	t.check("the camera lets the unseen walls into the shadow maps", t.get_viewport().get_camera_3d().cull_mask & Detail.PARTY_WALL)
	var mirrors: Array = t.app.find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool: return node is MIRROR and not node._pair_src.is_empty())
	var shown: Array = mirrors.filter(func(mirror: Node) -> bool:
		return mirror._pair_src.any(func(part: Variant) -> bool: return is_instance_valid(part) and part.layers & Detail.PARTY_WALL))
	t.check("none of %d mirrors shows an unseen wall or door %s" % [mirrors.size(), shown.map(func(mirror: Node) -> String: return mirror._my_room_name)],
			mirrors.size() >= 4 and shown.is_empty())
	await t._frames(120)     # RoomView puts the rooms away that are out of view
	var gone: Array[String] = []
	for way: Dictionary in house.view.portals:
		for here in 2:
			if house.view.drawn.has("room " + way.rooms[1 - here]):
				for light in lights:
					if house.get_node(way.rooms[here]).is_ancestor_of(light) and not light.layers & 1 and t.app.get_node("PCDetail")._reaches(light, way.box):
						gone.append(String(house.get_path_to(light)))
	t.check("a lamp stays while the room next door is in view %s" % [gone], not house.view.drawn.is_empty() and gone.is_empty())
	t.check("the lamps far away are put away (%d of %d)" % [lights.filter(func(light: Light3D) -> bool: return not light.layers & 1).size(), lights.size()],
			lights.any(func(light: Light3D) -> bool: return not light.layers & 1))
