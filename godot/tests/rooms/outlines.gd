# Not a room: every part of the house that can move, or that the app hides, carries its own ink outline.
#
# The fixed room is one silhouette hull and one mesh of edge lines. Anything else has its own pair, hung
# under it, so they turn, travel and hide with it (house.gd `_add_ink`, tools/blender/bake_ink.py). A
# part left in the fixed pair leaves its outline behind when it moves: the box under the piano's keys did.
#
# What can move, of what the build made: a part with a shared interaction on it (hinge, slide, spin,
# knob, button, cloth, a swinging or loose thing), a part named "moving ...", whatever rides on one of
# those, a prop with a behaviour (its behaviour may move the whole of it: the dishwasher swings open
# whole), a part its behaviour has hidden to draw its own in its place, and a part a behaviour finds by a
# pattern in its source (find_child("moving tap*"), begins_with("moving book")). Each must have its own
# outline. A plain part of a prop with a behaviour shares the prop's. Then everything is set going (doors
# swung, drawers pulled, buttons pushed, taps run), and whatever is seen to move or hide by itself, apart
# from what carries its outline, must have its own too. What a behaviour makes itself has no baked
# outline to leave behind: its outlines are only checked to hang on it (the last check).
#
# A room built before a change to the bake's rule fails here until it is built again (tools/build.py).
# Run it alone with `--room outlines`.
extends RefCounted

const SHARED := ["hinge", "slide", "spin", "knob", "button", "cloth", "swings"]
# Parts a behaviour finds by the start of their name and only reads, never moves or hides. A new such
# lookup fails this test until its parts have their own outline, or it is looked at and named here.
const ONLY_READ := ["outlet"]   # tv.gd measures its cord to the nearest outlet


func run(t: Node) -> void:
	var house: House = t.app.house
	# This test compares visibility as well as transforms. Exercise the ink
	# switch when the selected profile starts with outlines turned off.
	var widths: Array = t.app.settings.value("ink")
	if widths[0] == 0.0:
		house.show_ink(0.0035, 2.0)
	var rooms: Array[Node3D] = []
	for child in house.get_children():
		if child is Node3D and child.get_node_or_null("../Ink " + child.name) != null:
			rooms.append(child)
	t.check("the house has rooms to look at (%d)" % rooms.size(), rooms.size() > 0)

	var meshes: Array[MeshInstance3D] = []   # everything a room is drawn with, but not the outlines themselves
	var room_of := {}
	var before := {}
	for room in rooms:
		for mi: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
			if mi.owner != room or _is_outline(mi, house) or House.extras(mi).get("kind", "") == "sky" or House.extras(mi).get("dome", false):
				continue
			meshes.append(mi)
			room_of[mi] = room
			before[mi] = [_place(mi, room, house), mi.visible]

	# Anything cut off by distance must take its ink with it. Otherwise a fixed
	# outlet, for instance, leaves a rectangle floating over the wall.
	var detached: Array[String] = []
	for mi: MeshInstance3D in meshes:
		if mi.visibility_range_end <= 0.0:
			continue
		var ink := _hull(mi, house)
		if not ink or ink.visibility_range_end <= 0.0 or ink.visibility_range_end > mi.visibility_range_end:
			detached.append(_path(mi, room_of[mi]))
	t.check("distance-limited meshes own their ink and outlast it (%s)" % [detached], detached.is_empty())

	# 1. What can move by what it is.
	var movers := {}   # MeshInstance3D -> why
	for mi in meshes:
		var why := _why(mi, room_of[mi])
		if why == "" and not mi.visible:
			why = "hidden by the app"
		if why != "":
			movers[mi] = why

	# 1b. What a behaviour finds by a pattern, not by a name ("moving tap*", names that begin with "moving
	# book"): it means to move it, and the bake's rule knows a part only by its whole name in quotes.
	var finder := RegEx.create_from_string("(find_child|find_children|begins_with)\\(\"([^\"]+)\"")
	var by_pattern := 0
	for file in DirAccess.get_files_at("res://behaviours"):
		if not file.ends_with(".gd"):
			continue
		for found in finder.search_all(FileAccess.get_file_as_string("res://behaviours/" + file)):
			var pattern := found.get_string(2)
			if found.get_string(1) == "begins_with":
				pattern += "*"
			if not "*" in pattern or pattern.replace("*", "") == "" or pattern.trim_suffix("*") in ONLY_READ:
				continue
			for mi in meshes:
				if not movers.has(mi) and String(mi.name).match(pattern):
					movers[mi] = "found by %s as \"%s\"" % [file, pattern]
					by_pattern += 1

	# 2. What is seen to move or hide when everything is set going. The behaviours' counts are kept, to put
	# back afterwards: the rooms' own tests count from nothing (how often the alarm clock has rung).
	var counts := []
	for b: Node in house.behaviours:
		for property: Dictionary in (b.get_script() as Script).get_script_property_list():
			if property.type == TYPE_INT:
				counts.append([b, property.name, b.get(property.name)])
	for h in t.get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Hinge:
			h.set_angle(lerpf(h.low, h.high, 0.6) if "low" in h else deg_to_rad(40.0))
		elif h is Slide:
			h.set_offset(h.high * 0.8)
		elif h is Spin:
			h.spin_at(6.0)
		elif h is Knob:
			h.turn_to(h.angle + h.detent)
	for b: PushButton in t.get_tree().get_nodes_in_group(PushButton.GROUP):
		b.press()
	for b in house.behaviours:
		if b.has_method("run"):
			b.run(true)
	await t._frames(90)
	var seen_moving := 0
	for mi in meshes:
		if not is_instance_valid(mi) or movers.has(mi):
			continue
		var was: Array = before[mi]
		if not _place(mi, room_of[mi], house).is_equal_approx(was[0]):
			movers[mi] = "seen to move"
			seen_moving += 1
		elif mi.visible != was[1]:
			movers[mi] = "seen to hide" if was[1] else "seen to appear"
			seen_moving += 1

	# 3. Each has its own outline, and the outline goes where it goes.
	var offenders := []
	for mi: MeshInstance3D in movers:
		if not is_instance_valid(mi):
			continue
		var hull := _hull(mi, house)
		var lines: MeshInstance3D = null
		for child in mi.get_children():
			if child is MeshInstance3D and child.material_override == house.line_material:
				lines = child
		var room: Node3D = room_of[mi]
		var baked := FileAccess.file_exists(House.GENERATED + "%s/lines_%s_pos.bin" % [room.name, mi.name])
		var wrong := ""
		if hull == null:
			wrong = "no silhouette of its own"
		elif not baked:
			wrong = "no edge lines baked for it"
		elif lines == null and FileAccess.get_file_as_bytes(House.GENERATED + "%s/lines_%s_pos.bin" % [room.name, mi.name]).size() > 0:
			wrong = "its edge lines are not hung on it"
		else:   # moved, its outline is where it is
			var keep := mi.global_transform
			mi.global_transform = Transform3D(Basis(Vector3.UP, 0.7), Vector3(0.31, 0.17, -0.23)) * keep
			for o in [hull, lines]:
				if o != null and not (o.global_transform.is_equal_approx(mi.global_transform) and o.is_visible_in_tree() == mi.is_visible_in_tree()):
					wrong = "its outline stays behind when it moves"
			mi.global_transform = keep
		if wrong != "":
			offenders.append("%s / %s (%s): %s" % [room.name, _path(mi, room), movers[mi], wrong])
	offenders.sort()
	for line: String in offenders:
		print("OUTLINE OFFENDER ", line)
	print("OUTLINES %d rooms, %d meshes, %d can move (%d only found by a pattern, %d only seen to), %d offenders" % [rooms.size(), meshes.size(), movers.size(), by_pattern, seen_moving, offenders.size()])
	t.check("every part that can move or hide has its own outline, hung on it (%d do not: see OUTLINE OFFENDER above)" % offenders.size(), offenders.is_empty())

	# 4. An outline the house keeps is hung on the mesh it outlines, or is a room's one fixed pair.
	var strays := []
	for o: Node3D in house.ink_nodes + house.line_nodes:
		if not is_instance_valid(o) or o.get_parent() is MeshInstance3D:
			continue
		var p := o.get_parent()
		if (p.get_parent() == house and (String(p.name).begins_with("Ink ") or p in rooms)) or (p.get_parent() != null and String(p.get_parent().name).begins_with("Ink ")):
			if String(o.name) == "Ink" or o.material_override == house.line_material:
				continue   # the fixed room's
		strays.append("%s under %s" % [o.name, o.get_parent().get_path()])
	for line: String in strays:
		print("OUTLINE STRAY ", line)
	t.check("no outline is left loose in the house, away from what it outlines (%d are)" % strays.size(), strays.is_empty())

	# 5. Runtime-created solid shaded meshes (cords, plugs, buttons, locks, hooks, shelves, keys) also carry
	# an outline child hung directly on them so runtime-built parts never move un-inked or leave ink behind.
	var runtime_offenders := []
	var runtime_checked := 0
	for mi: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		if not is_instance_valid(mi) or mi is SoftBody3D or _is_outline(mi, house) or mi.mesh == null:
			continue
		if mi.owner != null and mi.owner in rooms:
			continue
		if (mi.layers & 1) == 0:
			continue
		var skip := false
		var cur: Node = mi
		while cur != null and cur != house:
			if cur.get_meta("no_ink", false):
				skip = true
				break
			cur = cur.get_parent()
		if skip:
			continue
		var mat: Material = mi.material_override
		if mat == null and mi.mesh.get_surface_count() > 0:
			mat = mi.get_surface_override_material(0)
			if mat == null:
				mat = mi.mesh.surface_get_material(0)
		if mat is ShaderMaterial:
			continue
		if mat is BaseMaterial3D:
			var bm := mat as BaseMaterial3D
			if bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
		if not (mi.mesh is ImmediateMesh) and mi.mesh.get_surface_count() > 0:
			var sz := mi.mesh.get_aabb().size
			if maxf(sz.x, maxf(sz.y, sz.z)) < 0.008 or minf(sz.x, minf(sz.y, sz.z)) < 0.0018:
				continue
		runtime_checked += 1
		var has_own := false
		for child in mi.get_children():
			if child is MeshInstance3D and _is_outline(child, house):
				has_own = true
				break
		if not has_own:
			runtime_offenders.append(String(house.get_path_to(mi)))
	for line: String in runtime_offenders:
		print("RUNTIME OUTLINE OFFENDER ", line)
	t.check("every solid runtime mesh (%d checked) carries its own attached outline (%d missing)" % [runtime_checked, runtime_offenders.size()], runtime_offenders.is_empty())
	if widths[0] == 0.0:
		house.show_ink(widths[0], widths[1])

	# The house as it was found, for the tests after this one.
	house.tidy()
	await t._frames(30)
	for count: Array in counts:
		count[0].set(count[1], count[2])


static func _is_outline(mi: MeshInstance3D, house: House) -> bool:
	return mi.material_override == house.ink_material or mi.material_override == house.line_material


# The silhouette hung on this mesh, if it has one of its own.
static func _hull(mi: Node, house: House) -> MeshInstance3D:
	for child in mi.get_children():
		if child is MeshInstance3D and child.material_override == house.ink_material:
			return child
	return null


# Where this mesh is, as seen from what carries its outline: the nearest thing above it with an outline
# of its own, or the room, which stays put.
static func _place(mi: MeshInstance3D, room: Node3D, house: House) -> Transform3D:
	var above := mi.get_parent()
	while above != room and _hull(above, house) == null:
		above = above.get_parent()
	return mi.global_transform if above == room else (above as Node3D).global_transform.affine_inverse() * mi.global_transform


# Why this mesh can move: itself, or what it rides on, up to its room.
static func _why(mi: MeshInstance3D, room: Node3D) -> String:
	if House.extras(mi).has("behaviour"):
		return "has a behaviour"
	var node: Node = mi
	while node != null and node != room:
		var info := House.extras(node)
		for key: String in SHARED:
			if info.has(key):
				return key if node == mi else "rides on a %s" % key
		if info.get("tag", "") == "moves" or String(node.name).begins_with("moving "):
			return "moves" if node == mi else "rides on a moving part"
		if House._loose(info):
			return "loose" if node == mi else "rides on a loose thing"
		node = node.get_parent()
	return ""


static func _path(mi: Node, room: Node) -> String:
	return String(room.get_path_to(mi))
