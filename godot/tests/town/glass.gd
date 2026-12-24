# Check the built town, including the thick wall and the street mesh.
# One centre ray can land exactly on a sash or a lead strip. Sample a
# grid instead, then require glass and a view along the same sightline.
extends Node

const Layers = preload("res://lib/layers.gd")
const ROOMS := ["moes", "king-toots", "flanders", "milhouse", "plant", "plant-office", "school", "school-commons", "kwik", "mansion"]
const RAYS := 35

var _faces := {}
var _failed := 0
var _projecting := 0


func run(app: Node) -> void:
	await get_tree().physics_frame
	var counts := {}
	var total := 0
	for window: Dictionary in app.house.layout.windows:
		if not window.room in ROOMS:
			continue
		var room: String = window.room
		counts[room] = counts.get(room, 0) + 1
		total += 1
		var low := _point(window.box[0])
		var box := AABB(low, _point(window.box[1]) - low)
		var node: Node3D = app.house.get_node(room)
		var block: String = app.lots[app.index[room]].block
		_check_window(app, block, node, box)
	if _projecting != 2:
		_failure("Both recesses must reach the projecting bay")
	_check_sill(app.shells.get_node("Bay glass"))
	for room: String in ROOMS:
		if not counts.has(room):
			_failure("No windows built in " + room)
		var node: Node3D = app.house.get_node(room)
		for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			var sky: bool = mi.get_meta("extras", {}).get("kind", "") == "sky"
			if mi.visible and (sky or mi.name == &"StudyWindows"):
				_failure("Opaque backing in " + room + "/" + mi.name)
	_check_bar_mirror(app)
	print("GLAZING openings=", total, " failures=", _failed, " rooms=", counts)
	if _failed:
		get_tree().quit(1)


func _point(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _failure(message: String) -> void:
	_failed += 1
	push_error("GLAZING " + message)


func _check_window(app: Node, block: String, room: Node3D, box: AABB) -> void:
	var middle := box.get_center()
	var extent := .77 if room.name == &"milhouse" else .48
	var through := Vector3.RIGHT if box.size.x < box.size.z else Vector3.BACK
	var along := through.cross(Vector3.UP).abs()
	var width := along.dot(box.size)
	var sealed := false
	for body: StaticBody3D in room.find_children("*", "StaticBody3D", true, false):
		if body.get_meta("surface", "") != "glass" or not body.global_position.is_equal_approx(middle):
			continue
		var shape := body.get_child(0) as CollisionShape3D
		var flags := Layers.WORLD | Layers.HAND_WORLD
		if shape and shape.shape is BoxShape3D and body.collision_layer & flags == flags:
			# Compare world extents. The tavern's long wall faces west in town.
			var size := (shape.global_transform * AABB(Vector3.ZERO, shape.shape.size)).size
			sealed = absf(along.dot(size) - width) < .002 and absf(size.y - box.size.y) < .002
	# A projecting bay has three colliders beyond the two wall cuts.
	var bay: StaticBody3D = app.shells.get_node("Bay glass")
	var projected := room.name == &"milhouse" and middle.distance_to(
			bay.get_child(0).global_position) < 1.1
	if sealed == projected:
		_failure("Unexpected flat glass collision at " + room.name + str(middle))
	if projected:
		_projecting += 1
	var glass := PackedByteArray()
	var contacts := PackedVector3Array()
	contacts.resize(RAYS)
	var solid := PackedByteArray()
	glass.resize(RAYS)
	solid.resize(RAYS)
	var region := box.grow(.03).expand(middle + through * extent).expand(middle - through * extent)
	for key: String in ["Buildings ", "Trim ", "Windows/Glass "]:
		var path := key + block
		if not _faces.has(path):
			var mesh: MeshInstance3D = app.shells.get_node(path)
			_faces[path] = mesh.global_transform * mesh.mesh.get_faces()
		var faces: PackedVector3Array = _faces[path]
		var hits := glass if key == "Windows/Glass " else solid
		for j in range(0, faces.size(), 3):
			var a := faces[j]
			var b := faces[j + 1]
			var c := faces[j + 2]
			var lo := a.min(b).min(c)
			if not region.intersects(AABB(lo, a.max(b).max(c) - lo)):
				continue
			for i in RAYS:
				if hits[i]:
					continue
				var eye := middle + along * width * ((i % 7 + .43) / 7 - .5)
				eye.y += box.size.y * ((floori(i / 7.0) + .46) / 5 - .5)
				var hit: Variant = Geometry3D.segment_intersects_triangle(eye - through * extent,
						eye + through * extent, a, b, c)
				if hit != null:
					hits[i] = 1
					if projected and key == "Windows/Glass ":
						contacts[i] = hit
	var views := 0
	for i in RAYS:
		if glass[i] and not solid[i]:
			views += 1
			if projected:
				_check_contact(bay, contacts[i], middle.z)
	if views < 5:
		_failure("Blocked " + room.name + str(middle) + " clear " + str(views) +
				" glass " + str(glass.count(1)) + " opaque " + str(solid.count(1)))


# The leaded lights belong to the street. The mirror behind the bar gets its own copy of them, or it would show blank sheets.
func _check_bar_mirror(app: Node) -> void:
	var found := false
	for m: Node in get_tree().get_nodes_in_group("mirrors"):
		if m.glass_mesh == null:
			continue
		var blank: PackedStringArray = load("res://tests/rooms/perf-mirror.gd").new()._blank(m)
		if not blank.is_empty():
			_failure("White blocks in the mirror of %s: %s" % [m._my_room_name, ", ".join(blank)])
		var wrong: PackedStringArray = load("res://tests/rooms/perf-mirror.gd").new()._layers(m)
		if not wrong.is_empty():
			_failure("The mirror of %s is out of its layers: %s" % [m._my_room_name, ", ".join(wrong)])
		if m._my_room_name != "moes":
			continue
		found = true
		var colours := {}    # which window -> what is coloured glass there
		for entry: Array in m._apart:
			if not entry[1] is Transform3D:
				continue
			var arrays: Array = entry[0].mesh.surface_get_arrays(0)
			for i in arrays[Mesh.ARRAY_VERTEX].size():
				if arrays[Mesh.ARRAY_COLOR][i].a > .8:
					continue
				var at: Vector3 = entry[1] * arrays[Mesh.ARRAY_VERTEX][i]
				for window: Dictionary in app.house.layout.windows:
					var low := _point(window.box[0])
					if window.room == "moes" and AABB(low, _point(window.box[1]) - low).grow(.05).has_point(at):
						colours[window] = true
		var all: int = app.house.layout.windows.filter(func(w: Dictionary) -> bool: return w.room == "moes").size()
		if colours.size() != all or all == 0:
			_failure("The bar's mirror shows %d of the tavern's %d coloured windows" % [colours.size(), all])
	if Settings.pc_detail and not found:
		_failure("No mirror behind the bar")


func _check_contact(bay: StaticBody3D, pane: Vector3, wall_z: float) -> void:
	var space := bay.get_world_3d().direct_space_state
	var inside := Vector3(pane.x, pane.y, wall_z - .055)
	var street := pane + Vector3.BACK * .37
	for mask in [Layers.WORLD, Layers.HAND_WORLD]:
		for direction in [true, false]:
			var ray := PhysicsRayQueryParameters3D.create(inside if direction else street,
					street if direction else inside, mask)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or hit.collider != bay or pane.distance_to(hit.position) > .025:
				_failure("Bay contact misses visible glass at " + str(pane))


func _check_sill(bay: StaticBody3D) -> void:
	# A dropped can must land on the shelf, and a fist sweeping out from
	# the mudroom must reach the projecting front before it meets glass.
	var space := bay.get_world_3d().direct_space_state
	var front: Vector3 = bay.get_child(0).global_position
	var test := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = .038
	test.shape = sphere
	test.collision_mask = Layers.HAND_WORLD
	test.transform = Transform3D(Basis.IDENTITY, front + Vector3(.315,0,-.583))
	test.motion = Vector3.BACK
	var contact := space.cast_motion(test)
	if contact[0] < .51 or contact[1] > .56:
		_failure("A hand stopped at the wrong depth in the mudroom " + str(contact))
	test.collision_mask = Layers.WORLD
	test.transform = Transform3D(Basis.IDENTITY, front - Vector3.BACK * .19)
	test.motion = Vector3.DOWN
	contact = space.cast_motion(test)
	if contact[0] < .57 or contact[1] > .61:
		_failure("A falling item missed the sill " + str(contact))
