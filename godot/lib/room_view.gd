# Draw only the rooms that can be seen, and let the rooms nobody is near rest. This is what games call
# rooms and portals.
#
# The house is rooms joined by openings: arches, doorways, and the holes over flights of stairs. Each
# frame this finds the room the eye is in, then looks through each opening of that room that is in
# view. The room beyond is drawn, and the view through that opening is narrowed to it, and so on,
# room after room. A room that can't be seen through any chain of openings is not drawn at all. A
# shut door stops the view: of the room beyond it, only what is in the doorway is drawn (the door, its
# frame, the walls round it), since that is all that shows.
#
# Windows look out. Where the house bends round, another room's outside wall can be seen through a
# window. So when a window is in view, every room whose box is in the view through that window, and
# out beyond its wall, is drawn too. Only the part of the box past the wall is measured. The view does not go on into those rooms through their own
# windows: each window has a sky panel just outside it, so you can't see in.
#
# From a yard (the front porch) you do see in: the house's windows there are clear holes. Each window
# that opens on the yard the eye is in, and is in view, draws its room, and the view goes on from
# there narrowed to the window, as through a doorway. Windows out of view draw nothing.
#
# When the view changes, what comes into view is drawn that same frame. What goes out of view stays
# drawn for half a second, then is put away a few hundred things a frame. So one big change does not
# make one slow frame, and a head moving back and forth at the edge of a doorway costs nothing. In the
# same way, a room wakes the moment it is wanted, but rooms go to rest one a frame.
#
# Not drawn means only that: the room is still there. Its things still work, its collision is the
# same, and what is hidden is the same frame it was. Nothing is unloaded or changed.
#
# A room that is not drawn and that no part of the player (eye, hands) is in or next to also rests:
# its holdables and buttons stop their work each frame, and start again the moment the player comes
# near or the room comes into view. A thing in flight wakes the room it is in, and the one it is about
# to fly into. Behaviours keep running everywhere, because some keep time: a record playing, a tap left
# running, a clock.
#
# Things that can leave their room (Holdable.roams: a loose thing, a rag) are kept apart. Each is drawn
# with the room it lies in now, not the room it started in, and is always drawn while it is in a hand
# or on the move. One that has been moved never rests with a room.
#
# The rooms and openings come from generated/house.json ("layout"), written by tools/build.py from the
# room specs. A house built before that has no layout: then everything is drawn and nothing rests.
class_name RoomView
extends Node

const NEAR := 0.25          # metres: a point this near a room counts as in it, so a head in a doorway is in both
const BEHIND := 0.1         # metres: the view is worked out from this far behind the eye, so it covers both eyes
const STEREO_MARGIN := 0.04 # metres: half-IPD + frame-turn slack around portal/window jambs
const XR_TAN := Vector2(1.48, 1.15)   # Quest 3 ~112x98 deg tangents (combined with BEHIND + STEREO_MARGIN, covers 110x96 lenses without behind-shoulder leaks)
const ROOMS_DEEP := 8       # the most openings looked through, one behind another
const SHUT := 0.02          # radians: a door nearer shut than this hides what is behind it
const WALLS := 0.35         # metres: a room's outside walls stand this far out from its box, at most
const INDOOR_WALL := 0.12   # metres: exterior wall thickness of an indoor room horizontally (0 vertically for coplanar storeys)
const EYES := 0.06          # metres: a window's opening counts this much bigger all round, for either eye (3 cm to the side) and a head moving during the frame
const WINDOW_ARCH_DIST := 2.8  # metres: peering into an exterior window draws interior arches behind it (covers front lawn bay test at 2.67 m)
const WINDOW_CULL_DIST := 6.8  # metres: beyond this (once window_glass.gdshader reaches 100% 3D interior mapping at 6.6 m), the 3D room is culled
const WINDOW_HIGH_SILL := 1.38 # metres: looking up from ground level at a 2nd-storey window (sill > 1.38 m above eye) uses 1-quad 3D interior mapping
const HIDE_PER_FRAME := 350 # things put away each frame, at most, after they go out of view
const HIDE_AFTER := 16      # frames (~0.22 s) a thing stays drawn after it goes out of view: a head
                            # moving back and forth at the edge of a doorway costs nothing
const SETTLE_EVERY := 9     # frames between looks at whether a thing on the move has come to rest
const STILL := 0.01         # metres: a thing that moved less than this between two looks, and says it lies still, has come to rest
const AHEAD := 0.15         # seconds: a thing in flight wakes the room it will be in this soon, as well as the one it is in

var on := false             # false: everything is drawn and nothing rests (no layout, or the test room)
var app: Node               # main.gd: the head and hands
var rooms := {}             # room name -> AABB, from its floor to the floor above
var portals := []           # {rooms: [a, b], box: AABB, corners: [8 points], door: Door or null, shutter: a behaviour or null}
var _also := {}             # room name -> more boxes an eye there is in (a yard's driveway: "also" in the layout)
var windows := []           # {room, corners: [8 points], axis: 0 x or 2 z, out: +1 or -1, face: where its wall's outside face is,
                            #  across: the other two axes, low and high: the opening's corners along them}
var drawn := {}             # what was drawn last frame: room name -> true for a whole room, and "door <i> <room>" for a doorway
var awake := {}             # room name -> true while its things are working
var impostor_rooms := {}    # room name -> true when in view through a distant/2nd-storey window and rendered by 1-quad 3D interior mapping
var _yards := {}            # yard room name -> true
var _of := {}               # room name -> indices of its portals
var _windows_of := {}       # room name -> indices of its windows
var _windows_into := {}     # yard name -> indices of the other rooms' windows that open on it: from the yard you see in through them
var _outer_boxes := {}      # room name -> Array[AABB] (unmerged yard/also boxes or horizontally-grown indoor wall boxes)
var _nodes: Array[VisualInstance3D] = []   # everything a room draws, each switched on and off by its render layers
var _layers := PackedInt32Array()          # each one's own layers, to give back when it is drawn
var _wants := PackedInt32Array()           # how many of the things being drawn now (rooms, doorways) want it
var _shown := PackedByteArray()            # 1 while it is on its layers: it may still be, a little after nothing wants it
var _to_hide := PackedInt32Array()         # what nothing wants any more, to put away a few hundred a frame
var _hide_from := PackedInt32Array()       # the frame each of those went out of view
var _hide_at := 0                          # how far along _to_hide the putting away has got
var _groups := {}           # "room <name>" or "door <i> <room>" -> indices into _nodes
var _loose := []            # things that can leave their room: {thing, nodes, home, at, moved, doors, shown, flying, last}. They are drawn by where they are now
var _entry_of := {}         # such a thing -> its entry in _loose
var _flying := []           # the entries of things in a hand or on the move: they wake the rooms they are in
var _workers := {}          # room name -> its holdables and buttons, which rest with it
var _scenes := {}           # room name -> the nodes it draws (its scene, its outlines, its behaviours)
var _seen := {}             # this frame's look: room -> true
var _seen_portal := {}      # rooms reached directly or through open portals (not merely glimpsed through a closed exterior window)
var _doorways := {}         # this frame's look: "door <i> <room>" -> true
var _explored := {}         # room (or "window <i>") -> the views already looked through into it (or out of it) this frame
var _eye := Vector3.ZERO    # this frame's eye


# A room's nodes, as House loads it: everything under them that draws belongs to the room.
func add_room(room: String, nodes: Array) -> void:
	_scenes[room] = nodes


# After every room is loaded. `layout` is house.json's, or empty.
func begin(layout: Dictionary, main: Node) -> void:
	app = main
	if layout.is_empty() or not layout.has("rooms"):
		return
	for yard_name: String in layout.get("yards", {}):
		_yards[yard_name] = true
	for room: String in layout.rooms:
		if not _scenes.has(room):
			continue
		var b: Array = layout.rooms[room]
		rooms[room] = AABB(_point(b[0]), _point(b[1]) - _point(b[0]))
		_of[room] = []
		_windows_of[room] = []
		_also[room] = layout.get("also", {}).get(room, []).map(func(a: Array) -> AABB: return AABB(_point(a[0]), _point(a[1]) - _point(a[0])))
		if _yards.has(room):
			var yard_outer: Array[AABB] = [rooms[room].grow(WALLS)]
			for ab: AABB in _also[room]:
				yard_outer.append(ab.grow(WALLS))
			_outer_boxes[room] = yard_outer
		else:
			_outer_boxes[room] = [AABB(rooms[room].position - Vector3(INDOOR_WALL, 0.0, INDOOR_WALL), rooms[room].size + Vector3(INDOOR_WALL * 2.0, 0.0, INDOOR_WALL * 2.0))]
	var all_doors: Array = get_tree().get_nodes_in_group(Holdable.GROUP).filter(func(h: Node) -> bool: return h is Door)
	for p: Dictionary in layout.portals:
		if not (rooms.has(p.rooms[0]) and rooms.has(p.rooms[1])):
			continue
		var box := AABB(_point(p.box[0]), _point(p.box[1]) - _point(p.box[0]))
		var door: Door = _portal_leaf(p.door, box, false) if p.has("door") else null
		var shutter: Node = _portal_leaf(p.shutter, box, true) if p.has("shutter") else null
		var missing := (p.has("door") and door == null) or (p.has("shutter") and shutter == null)
		if missing:
			push_error("Missing occlusion barrier for portal between %s" % str(p.rooms))
		if door == null and shutter == null:
			door = _standing_door_across(all_doors, box)
		var p_axis := 1 if box.size.y < 0.5 else (0 if box.size.x < box.size.z else 2)
		var r0: String = p.rooms[0]
		var r1: String = p.rooms[1]
		var c0: float = rooms[r0].get_center()[p_axis]
		var c1: float = rooms[r1].get_center()[p_axis]
		var dir01: float = 1.0 if c1 >= c0 else -1.0
		var face0: float = box.position[p_axis] if dir01 > 0.0 else box.end[p_axis]
		var face1: float = box.end[p_axis] if dir01 > 0.0 else box.position[p_axis]
		var porthole_corners: Array = _porthole_corners(door)
		var frame_corners: Array = []
		if door != null and box.size.y < 0.5:
			frame_corners = _corners((door._rest * door._box).grow(STEREO_MARGIN))
		_of[r0].append(portals.size())
		_of[r1].append(portals.size())
		portals.append({
			"rooms": p.rooms, "box": box, "corners": _corners(box.grow(STEREO_MARGIN)),
			"door": door, "shutter": shutter, "missing_barrier": missing,
			"axis": p_axis, "dir": {r0: dir01, r1: -dir01},
			"face": {r0: face0, r1: face1},
			"jamb": {r0: _face_corners(box, p_axis, face0, STEREO_MARGIN), r1: _face_corners(box, p_axis, face1, STEREO_MARGIN)},
			"porthole": porthole_corners, "frame": frame_corners,
		})
	for w: Dictionary in layout.get("windows", []):
		if not rooms.has(w.room):
			continue
		var box := AABB(_point(w.box[0]), _point(w.box[1]) - _point(w.box[0]))
		var axis := 0 if box.size.x < box.size.z else 2   # the thin way: through the wall
		var out := 1 if box.get_center()[axis] > rooms[w.room].get_center()[axis] else -1
		var face: float = box.end[axis] if out > 0 else box.position[axis]
		var across := Vector2i(1, 2) if axis == 0 else Vector2i(0, 1)
		var low := Vector2(box.position[across.x], box.position[across.y]) - Vector2.ONE * EYES
		var high := Vector2(box.end[across.x], box.end[across.y]) + Vector2.ONE * EYES
		_windows_of[w.room].append(windows.size())
		windows.append({"room": w.room, "box": box, "center": box.get_center(), "corners": _corners(box), "axis": axis, "out": out, "face": face, "across": across, "low": low, "high": high})
		var outside := box.get_center()   # the middle of its outside face: in a yard's box, or a wall's thickness short of it
		outside[axis] = face
		for yard: String in layout.get("yards", {}):
			if yard != w.room and rooms.has(yard):
				var in_yard: bool = rooms[yard].grow(WALLS).has_point(outside)
				if not in_yard:
					for ab: AABB in _also.get(yard, []):
						if ab.grow(WALLS).has_point(outside):
							in_yard = true
							break
				if in_yard:
					_windows_into[yard] = _windows_into.get(yard, []) + [windows.size() - 1]
	_sort_nodes()
	on = true


# The manifest references a spec ID, independent of Godot's display names.
# Older imports have no ID. Bind their closed geometry at the passage instead.
func _portal_leaf(reference: Array, box: AABB, shutter: bool) -> Node:
	var room: Node3D = _scenes[reference[0]][0]
	var candidates: Array = _scenes[reference[0]] if shutter else get_tree().get_nodes_in_group(Holdable.GROUP)
	var closest: Node
	var distance := INF
	for node: Node in candidates:
		var part: Node3D
		var center: Vector3
		if shutter and node.has_method("shut") and node.has_method("closed_center"):
			part = node.prop
			center = node.closed_center()
		elif not shutter and node is Door and room.is_ancestor_of(node.part):
			part = node.part
			center = node._rest * node._box.get_center()
		else:
			continue
		var info := House.extras(part)
		if info.has("portal_key"):
			if info.portal_key == reference[1]:
				return node
		elif box.grow(0.25).has_point(center):
			var separation := center.distance_squared_to(box.get_center())
			if separation < distance:
				closest = node
				distance = separation
	return closest


static func _standing_door_across(all_doors: Array, box: AABB) -> Door:
	var best: Door = null
	var best_d := INF
	var center := box.get_center()
	for d: Door in all_doors:
		if d.entrance or Doorways.hung_in_wall(d):
			continue
		if Doorways.stands_across(d, box):
			var dist := (d.body.global_transform * d._box.get_center()).distance_squared_to(center)
			if dist < best_d:
				best_d = dist
				best = d
	return best


static func _porthole_corners(door: Door) -> Array:
	if door == null or door.part == null:
		return []
	var glass_box := AABB()
	var found := false
	for mi: MeshInstance3D in door.part.find_children("*", "MeshInstance3D", true, false):
		if "glass" in String(mi.name).to_lower() and mi.mesh != null:
			var gb := mi.global_transform * mi.mesh.get_aabb()
			glass_box = gb if not found else glass_box.merge(gb)
			found = true
	if not found:
		return []
	return _corners(glass_box.grow(STEREO_MARGIN))


static func _face_corners(box: AABB, axis: int, face_val: float, margin: float) -> Array:
	var b := box.grow(margin)
	var a1 := (axis + 1) % 3
	var a2 := (axis + 2) % 3
	var pts: Array = []
	for s1 in [b.position[a1], b.end[a1]]:
		for s2 in [b.position[a2], b.end[a2]]:
			var v := Vector3.ZERO
			v[axis] = face_val
			v[a1] = s1
			v[a2] = s2
			pts.append(v)
	return pts


static func _point(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])


static func _corners(box: AABB) -> Array:
	var corners := []
	for i in 8:
		corners.append(box.get_endpoint(i))
	return corners


# Who draws what. Each room draws what is under its nodes. A door is drawn with either room it opens
# into. A doorway (one room's side of a portal) draws that room's things that reach into it. Things
# that can leave their room (Holdable.roams: loose things, rags) are kept apart (_loose). Those a room
# put there are drawn with the room they lie in now; those a behaviour made (a record, a torn piece of
# paper) are always drawn.
func _sort_nodes() -> void:
	var roaming := {}   # instance id of each thing that draws a roaming thing -> true
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if not h.roams():
			continue
		var looks: Node3D = h.seen()
		var home := ""
		for room: String in rooms:
			for top: Node in _scenes[room]:
				if top == looks or top.is_ancestor_of(looks):
					home = room
					break
			if home != "":
				break
		var entry := {"thing": h, "nodes": PackedInt32Array(), "home": home, "at": home, "moved": false, "doors": [], "shown": true, "flying": false, "last": Vector3.ZERO}
		for vi in _visuals(looks):
			roaming[vi.get_instance_id()] = true
			if home:   # a behaviour's own things are always drawn, so they need no list
				entry.nodes.append(_index(vi))
		_loose.append(entry)
		_entry_of[h] = entry
		h.taken.connect(_carried_off.bind(entry))
		h.hit.connect(func(_by: Node3D, _at: Vector3, _speed: float): _carried_off(null, entry))
		if h is Carried:   # a loose thing's body says when it falls asleep or wakes
			h.body.sleeping_state_changed.connect(_carried_rests.bind(entry))
	for room: String in rooms:
		var mine := PackedInt32Array()
		for top: Node in _scenes[room]:
			for vi in _visuals(top):
				if not roaming.has(vi.get_instance_id()):
					mine.append(_index(vi))
		_groups["room " + room] = mine
		var workers := []
		for h in get_tree().get_nodes_in_group(Holdable.GROUP) + get_tree().get_nodes_in_group(PushButton.GROUP):
			var anchor: Node = h.seen() if h is Holdable and h.roams() else h   # a loose thing's body lives outside its room; what you see of it is in it
			if _scenes[room].any(func(top: Node) -> bool: return top == anchor or top.is_ancestor_of(anchor)):
				workers.append(h)
		_workers[room] = workers
		awake[room] = true
	for i in portals.size():
		var p: Dictionary = portals[i]
		var near: AABB = p.box.grow(0.1)
		if p.door or p.shutter:   # the door, with its knobs and outlines, belongs to both rooms
			var leaf := PackedInt32Array()
			for vi in _visuals(p.door.part if p.door else p.shutter.prop):
				leaf.append(_index(vi))
			for room: String in p.rooms:
				_groups["room " + room] += leaf
		for room: String in p.rooms:
			var side := PackedInt32Array()
			for n in _groups["room " + room]:
				if _nodes[n].get_aabb().size != Vector3.ZERO and near.intersects(_nodes[n].global_transform * _nodes[n].get_aabb()):
					for vi in _visuals(_nodes[n]):   # with what hangs on it
						side.append(_index(vi))
			_groups["door %d %s" % [i, room]] = side
			for entry: Dictionary in _loose:
				if entry.home == room and entry.nodes.size() > 0 and near.intersects(_nodes[entry.nodes[0]].global_transform * _nodes[entry.nodes[0]].get_aabb()):
					entry.doors.append("door %d %s" % [i, room])
	# Exterior window panes belong to BOTH their indoor room and the outdoor yard they face so that when
	# a distant building's interior room is culled (> WINDOW_CULL_DIST), its 2-triangle 3D interior-mapping
	# window quad stays visible on the building facade.
	for yard: String in _windows_into:
		if not _groups.has("room " + yard):
			continue
		var yard_panes := PackedInt32Array()
		for wi: int in _windows_into[yard]:
			var w: Dictionary = windows[wi]
			if not _scenes.has(w.room):
				continue
			var hole: AABB = (w.box as AABB).grow(WALLS)
			var room_root: Node3D = _scenes[w.room][0]
			for vi in _visuals(room_root):
				if vi.get_meta("window_pane", false) and hole.has_point(vi.global_position):
					var idx := _index(vi)
					if not (idx in yard_panes):
						yard_panes.append(idx)
		if not yard_panes.is_empty():
			_groups["room " + yard] += yard_panes
	_wants.resize(_nodes.size())
	_wants.fill(0)
	_shown.resize(_nodes.size())
	_shown.fill(1)
	for g: String in _groups:   # at first every room is drawn
		if g.begins_with("room "):
			drawn[g] = true
			for n in _groups[g]:
				_wants[n] += 1


func _visuals(top: Node) -> Array:
	var found := top.find_children("*", "VisualInstance3D", true, false)
	if top is VisualInstance3D:
		found.push_front(top)
	return found


func _index(vi: VisualInstance3D) -> int:
	if vi.has_meta("room_view"):
		return vi.get_meta("room_view")
	vi.set_meta("room_view", _nodes.size())
	_nodes.append(vi)
	_layers.append(vi.layers)
	return _nodes.size() - 1


# The rooms a point is in or next to.
func rooms_at(point: Vector3) -> Array:
	var found := []
	for room: String in rooms:
		if rooms[room].grow(NEAR).has_point(point) or _also[room].any(func(a: AABB) -> bool: return a.grow(NEAR).has_point(point)):
			found.append(room)
	return found


# Signed depth in the physical room, including its extra yard volumes.
func depth_in(room: String, point: Vector3) -> float:
	var depth := _box_depth(rooms[room], point)
	for box: AABB in _also[room]:
		depth = maxf(depth, _box_depth(box, point))
	return depth


static func _box_depth(box: AABB, point: Vector3) -> float:
	var inside := (point - box.position).min(box.end - point)
	return minf(inside.x, minf(inside.y, inside.z))


# The rooms that share an opening with this one, whether its door is open or shut.
func neighbours(room: String) -> Array:
	var found := []
	for i in _of.get(room, []):
		var p: Dictionary = portals[i]
		found.append(p.rooms[1] if p.rooms[0] == room else p.rooms[0])
	return found


func _process(_dt: float) -> void:
	if not on:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	look(camera)
	_draw()
	_settle_flying()
	_rest(camera)


# What can be seen from this camera: fills _seen (whole rooms) and _doorways (shut doors in view).
# From outside every room, everything is drawn.
func look(camera: Camera3D) -> void:
	_seen.clear()
	_seen_portal.clear()
	impostor_rooms.clear()
	_doorways.clear()
	_explored.clear()
	var eye := camera.global_transform
	_eye = eye.origin
	var start := rooms_at(eye.origin)
	if start.is_empty():
		for room: String in rooms:
			_seen[room] = true
			_seen_portal[room] = true
		return
	var tan_half := XR_TAN
	if not (camera is XRCamera3D and get_viewport().use_xr):   # a flat camera: the dev shot, the desktop window
		var size := get_viewport().get_visible_rect().size
		var up := tan(deg_to_rad(camera.fov) * 0.5) * 1.1
		tan_half = Vector2(up * size.x / maxf(size.y, 1.0), up) if camera.keep_aspect == Camera3D.KEEP_HEIGHT else Vector2(up, up * size.y / maxf(size.x, 1.0))
	var to_view := eye.translated_local(Vector3(0, 0, BEHIND)).affine_inverse()
	var whole := PackedVector2Array([
		Vector2(-tan_half.x, -tan_half.y),
		Vector2(tan_half.x, -tan_half.y),
		Vector2(tan_half.x, tan_half.y),
		Vector2(-tan_half.x, tan_half.y),
	])
	var inner_start: Array = []
	for room: String in start:
		if depth_in(room, _eye) >= -STEREO_MARGIN:
			inner_start.append(room)
	if inner_start.is_empty():
		inner_start = start.duplicate()
	for room: String in inner_start:
		_seen[room] = true
		_seen_portal[room] = true
	for room: String in inner_start:
		_look_through(room, whole, -1, 0, to_view, false)
		for i: int in _windows_into.get(room, []):
			_look_in(i, whole, to_view)


func _look_through(room: String, view: PackedVector2Array, came: int, deep: int, to_view: Transform3D, via_window := false) -> void:
	if deep >= ROOMS_DEEP or view.size() < 3:
		return
	for i: int in _of[room]:
		if i == came:
			continue
		var p: Dictionary = portals[i]
		var beyond: String = p.rooms[1] if p.rooms[0] == room else p.rooms[0]
		var axis: int = p.axis
		var dir_to: float = float(p.dir[room])
		var face_beyond: float = float(p.face[beyond])
		# Reject impossible 180-degree U-turn portals when the eye is already past the far jamb on `beyond`'s side.
		if (face_beyond - _eye[axis]) * dir_to < -STEREO_MARGIN:
			continue
		var through := _through(p.corners, view, to_view)
		if through.is_empty():   # not in view
			continue
		var door_shut: bool = (p.door and absf(p.door.angle()) < SHUT) or (p.shutter and p.shutter.shut())
		if door_shut:
			_doorways["door %d %s" % [i, beyond]] = true
			if p.door and not p.porthole.is_empty():
				var port_poly := _through(p.porthole, through, to_view)
				if port_poly.size() >= 3 and not (via_window and _yards.has(beyond)):
					var pbox: AABB = p.box
					var dist := _eye.distance_to(_eye.clamp(pbox.position, pbox.end))
					if dist <= WINDOW_CULL_DIST:
						_seen[beyond] = true
						_seen_portal[beyond] = true
						if dist <= WINDOW_ARCH_DIST:
							var tried_p: Array = _explored.get(beyond, [])
							if not tried_p.any(func(poly: PackedVector2Array) -> bool: return _poly_encloses(poly, port_poly)):
								tried_p.append(port_poly)
								_explored[beyond] = tried_p
								_look_through(beyond, port_poly, i, maxi(deep + 1, ROOMS_DEEP - 1), to_view, via_window)
			continue
		if via_window and _yards.has(beyond):   # peering in through an exterior window never chains back out into another outdoor yard
			continue
		_seen[beyond] = true
		if not via_window:
			_seen_portal[beyond] = true
		var deep_poly := _through(p.jamb[room], through, to_view)
		if not deep_poly.is_empty():
			deep_poly = _through(p.jamb[beyond], deep_poly, to_view)
		if not deep_poly.is_empty() and not p.frame.is_empty() and not p.box.grow(0.35).has_point(_eye):
			deep_poly = _through(p.frame, deep_poly, to_view)
		if deep_poly.is_empty():
			continue
		var tried: Array = _explored.get(beyond, [])
		if tried.any(func(poly: PackedVector2Array) -> bool: return _poly_encloses(poly, deep_poly)):   # seen through as much already
			continue
		tried.append(deep_poly)
		_explored[beyond] = tried
		_look_through(beyond, deep_poly, i, deep + 1, to_view, via_window)
	if not via_window and deep <= 1:
		for i: int in _windows_of[room]:
			var w: Dictionary = windows[i]
			var wbox: AABB = w.box
			if _eye.distance_to(_eye.clamp(wbox.position, wbox.end)) > WINDOW_CULL_DIST:
				continue
			var through := _through(w.corners, view, to_view)
			if through.size() >= 3:
				_look_out(i, through, to_view)


# In through a window, from the yard it opens on:
# - Close (<= WINDOW_ARCH_DIST): draw the room and up to 2 interior portal hops behind it.
# - Mid (WINDOW_ARCH_DIST..WINDOW_CULL_DIST): draw the window's own room without chaining deeper through
#   2nd/3rd-hop interior arches while window_glass.gdshader smoothly cross-fades in across 6.2..8.3 m.
# - Far (> WINDOW_CULL_DIST, or steep sidewalk grazing angles): skip the 3D interior room completely and
#   let the window's 2-triangle 3D Stereoscopic Interior Mapping shader stand in for it.
func _look_in(i: int, view: PackedVector2Array, to_view: Transform3D) -> void:
	var window: Dictionary = windows[i]
	var perp: float = (_eye[window.axis] - window.face) * window.out
	if perp <= 0.0:   # the eye is not out in front of its wall
		return
	var through := _through(window.corners, view, to_view)
	if through.size() < 3:   # not in view
		return
	var wbox: AABB = window.box
	var nearest := _eye.clamp(wbox.position, wbox.end)
	var dist := _eye.distance_to(nearest)
	var center_dist := maxf(_eye.distance_to(window.center), 0.001)
	var cos_inc := perp / center_dist
	var below_sill := wbox.position.y - _eye.y
	if dist > WINDOW_CULL_DIST or below_sill > WINDOW_HIGH_SILL or (dist > 4.6 and cos_inc < 0.18):
		if not _seen.has(window.room):
			impostor_rooms[window.room] = true
		return
	_seen[window.room] = true
	impostor_rooms.erase(window.room)
	if dist > WINDOW_ARCH_DIST:
		return
	var tried: Array = _explored.get(window.room, [])
	if tried.any(func(poly: PackedVector2Array) -> bool: return _poly_encloses(poly, through)):   # seen through as much already
		return
	tried.append(through)
	_explored[window.room] = tried
	_explored["window %d" % i] = [view]   # the eye is out here already: no looking back out through it
	_look_through(window.room, through, -1, maxi(1, ROOMS_DEEP - 1), to_view, true)


# Out through a window: the rooms whose outside walls are in this view, out beyond the window's wall,
# are drawn. Only the part of each room's box beyond the plane of that wall is measured, and only if
# it lines up with the window's opening as the eye sees it (_lines_up).
func _look_out(i: int, view: PackedVector2Array, to_view: Transform3D) -> void:
	var window: Dictionary = windows[i]
	var tried: Array = _explored.get("window %d" % i, [])
	if tried.any(func(poly: PackedVector2Array) -> bool: return _poly_encloses(poly, view)):   # looked out through it as much already
		return
	tried.append(view)
	_explored["window %d" % i] = tried
	var axis: int = window.axis
	for room: String in rooms:
		if _seen.has(room) or room == window.room:
			continue
		for outer_src: AABB in _outer_boxes[room]:
			# Only the part of the room's box out beyond the window's wall can be seen through the window.
			var outer: AABB = outer_src
			var near: float = maxf(outer.position[axis], window.face) if window.out > 0 else outer.position[axis]
			var far: float = outer.end[axis] if window.out > 0 else minf(outer.end[axis], window.face)
			if far - near <= 0.02:   # none of it stands past the wall's outside face
				continue
			outer.position[axis] = near
			outer.size[axis] = far - near
			if _lines_up(window, outer) and not _through(_corners(outer), view, to_view).is_empty():
				_seen[room] = true
				break


# Whether any of `box` (all of it out beyond the window's wall) can be seen from the eye through the
# window's opening. Each corner is brought straight in toward the eye until it meets the wall's
# outside face; if the patch they cover there misses the opening, none of the box shows through it.
# An eye right in the window opening (leaning out) sees everything.
func _lines_up(window: Dictionary, box: AABB) -> bool:
	var axis: int = window.axis
	var face: float = window.face
	var behind: float = (face - _eye[axis]) * window.out   # how far the eye is inside the wall's outside face
	if behind <= 0.0:
		return (window.box as AABB).grow(NEAR).has_point(_eye)
	var across: Vector2i = window.across
	var low := Vector2(INF, INF)
	var high := -low
	for i in 8:
		var corner := box.get_endpoint(i)
		var at := _eye + (corner - _eye) * ((face - _eye[axis]) / (corner[axis] - _eye[axis]))
		var flat := Vector2(at[across.x], at[across.y])
		low = low.min(flat)
		high = high.max(flat)
	return low.x < window.high.x and high.x > window.low.x and low.y < window.high.y and high.y > window.low.y


# Clips the convex 2D tangent polygon `view` against the 2D convex hull of `corners` in camera space.
# Returns an empty PackedVector2Array when invisible.
func _through(corners: Array, view: PackedVector2Array, to_view: Transform3D) -> PackedVector2Array:
	const NEAR_Z := -0.01
	var v: Array[Vector3] = []
	v.resize(corners.size())
	var behind := 0
	var pts: Array[Vector2] = []
	for ci in corners.size():
		var c := to_view * (corners[ci] as Vector3)
		v[ci] = c
		if c.z > NEAR_Z:
			behind += 1
		else:
			pts.append(Vector2(c.x, c.y) / -c.z)
	if behind == corners.size():
		return PackedVector2Array()
	if behind > 0 and corners.size() == 8:   # cut the box edges that cross from in front to behind
		for i in 8:
			for bit: int in [1, 2, 4]:
				if i & bit:
					continue
				var a := v[i]
				var b := v[i | bit]
				if (a.z > NEAR_Z) == (b.z > NEAR_Z):
					continue
				var c := a.lerp(b, (NEAR_Z - a.z) / (b.z - a.z))
				pts.append(Vector2(c.x, c.y) / -NEAR_Z)
	elif behind > 0 and corners.size() == 4:   # 4 corners of a portal face (0-1, 0-2, 1-3, 2-3)
		for edge in [[0, 1], [0, 2], [1, 3], [2, 3]]:
			var a := v[edge[0]]
			var b := v[edge[1]]
			if (a.z > NEAR_Z) == (b.z > NEAR_Z):
				continue
			var c := a.lerp(b, (NEAR_Z - a.z) / (b.z - a.z))
			pts.append(Vector2(c.x, c.y) / -NEAR_Z)
	if pts.size() < 3:
		return PackedVector2Array()
	var hull := _convex_hull_2d(pts)
	if hull.size() < 3:
		return PackedVector2Array()
	return _clip_poly_2d(view, hull)


static func _convex_hull_2d(pts: Array[Vector2]) -> PackedVector2Array:
	pts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	var lower: Array[Vector2] = []
	for p: Vector2 in pts:
		while lower.size() >= 2 and (lower[lower.size() - 1] - lower[lower.size() - 2]).cross(p - lower[lower.size() - 2]) <= 1e-7:
			lower.pop_back()
		lower.append(p)
	var upper: Array[Vector2] = []
	for i in range(pts.size() - 1, -1, -1):
		var p := pts[i]
		while upper.size() >= 2 and (upper[upper.size() - 1] - upper[upper.size() - 2]).cross(p - upper[upper.size() - 2]) <= 1e-7:
			upper.pop_back()
		upper.append(p)
	lower.pop_back()
	upper.pop_back()
	var out := PackedVector2Array()
	out.resize(lower.size() + upper.size())
	var idx := 0
	for p: Vector2 in lower:
		out[idx] = p
		idx += 1
	for p: Vector2 in upper:
		out[idx] = p
		idx += 1
	return out


static func _clip_poly_2d(subject: PackedVector2Array, clip_poly: PackedVector2Array) -> PackedVector2Array:
	var output := subject
	var cn := clip_poly.size()
	for ci in cn:
		var a := clip_poly[ci]
		var b := clip_poly[(ci + 1) % cn]
		var edge := b - a
		var input := output
		output = PackedVector2Array()
		var n := input.size()
		if n == 0:
			return output
		var s := input[n - 1]
		var s_in := edge.cross(s - a) >= -1e-6
		for ei in n:
			var e := input[ei]
			var e_in := edge.cross(e - a) >= -1e-6
			if e_in:
				if not s_in:
					output.append(_seg_line_intersect(s, e, a, edge))
				output.append(e)
			elif s_in:
				output.append(_seg_line_intersect(s, e, a, edge))
			s = e
			s_in = e_in
	if output.size() < 3:
		return PackedVector2Array()
	var area2 := 0.0
	var m := output.size()
	for i in m:
		area2 += output[i].cross(output[(i + 1) % m])
	if absf(area2) < 2e-6:
		return PackedVector2Array()
	return output


static func _seg_line_intersect(s: Vector2, e: Vector2, a: Vector2, edge: Vector2) -> Vector2:
	var se := e - s
	var denom := edge.cross(se)
	if absf(denom) < 1e-9:
		return e
	var t := clampf(edge.cross(a - s) / denom, 0.0, 1.0)
	return s + se * t


static func _poly_encloses(outer: PackedVector2Array, inner: PackedVector2Array) -> bool:
	var on_n := outer.size()
	if on_n < 3 or inner.size() < 3:
		return false
	for p: Vector2 in inner:
		for i in on_n:
			var a := outer[i]
			var b := outer[(i + 1) % on_n]
			if (b - a).cross(p - a) < -1e-5:
				return false
	return true


# Draw what this frame's look found, and stop drawing the rest. Only what changed is touched. What
# comes into view is drawn now; what goes out of view is put away a few hundred a frame (_put_away).
func _draw() -> void:
	var now := {}
	for room: String in _seen:
		now["room " + room] = true
	for d: String in _doorways:
		now[d] = true
	var changed := false
	for g: String in now:
		if not drawn.has(g):
			_want(_groups[g], 1)
			changed = true
	for g: String in drawn:
		if not now.has(g):
			_want(_groups[g], -1)
			changed = true
	drawn = now
	if changed:
		for entry: Dictionary in _loose:
			_show_loose(entry)
	_put_away(HIDE_PER_FRAME)


func _want(group: PackedInt32Array, by: int) -> void:
	for n in group:
		var was := _wants[n]
		_wants[n] = was + by
		if was == 0 and by > 0:
			if _shown[n] == 0 and is_instance_valid(_nodes[n]):   # not still on from a moment ago
				_nodes[n].layers = _layers[n]
			_shown[n] = 1
		elif was + by == 0:
			_to_hide.append(n)
			_hide_from.append(Engine.get_process_frames())


# Put away up to `most` things that nothing has wanted for `wait` frames: on no layer, no camera draws
# them. A thing wanted again before its turn is left as it is, so it costs nothing to draw it again.
func _put_away(most: int, wait := HIDE_AFTER) -> void:
	var stop := mini(_hide_at + most, _to_hide.size())
	var before := Engine.get_process_frames() - wait
	while _hide_at < stop and _hide_from[_hide_at] <= before:
		var n := _to_hide[_hide_at]
		_hide_at += 1
		if _wants[n] == 0 and _shown[n] == 1:
			_shown[n] = 0
			if is_instance_valid(_nodes[n]):   # gone: a cloth made afresh when the room was tidied
				_nodes[n].layers = 0
	if _hide_at >= _to_hide.size():
		_to_hide.clear()
		_hide_from.clear()
		_hide_at = 0
	elif _hide_at > 4096:   # keep the list short while it never quite runs out
		_to_hide = _to_hide.slice(_hide_at)
		_hide_from = _hide_from.slice(_hide_at)
		_hide_at = 0


# Put away everything that nothing wants now, and rest every room that should, at once. The tests
# use it, to count what is drawn and what rests.
func settle() -> void:
	var camera := get_viewport().get_camera_3d()
	if on and camera:
		look(camera)
		_draw()
	_put_away(_to_hide.size(), 0)
	if on and camera:
		_rest(camera, rooms.size())


# A thing that can leave its room is drawn with the room it lies in: its own room until it is first
# moved. In a hand, flying or rolling, it is always drawn, and so is anything riding on it.
func _show_loose(entry: Dictionary) -> void:
	var show: bool = entry.at == "" or drawn.has("room " + entry.at) or (not entry.moved and entry.doors.any(func(d: String) -> bool: return drawn.has(d)))
	if show == entry.shown:   # as it is already
		return
	entry.shown = show
	for n in entry.nodes:
		if is_instance_valid(_nodes[n]):
			_nodes[n].layers = _layers[n] if show else 0


# Taken, or struck: it is on the move.
func _carried_off(_hand, entry: Dictionary) -> void:
	_loose_at(entry, "", true, true)


# A loose thing's body fell asleep, or woke. It wakes when anything sets it moving, even with no hand
# or strike: so a thing in a resting room starts working again the moment it flies (_rest_quietly).
# A thing held still in a hand may fall asleep too: it is still in the hand, so still on the move.
func _carried_rests(entry: Dictionary) -> void:
	var body: RigidBody3D = entry.thing.body
	var still: bool = body.sleeping and entry.thing.holder == null
	_loose_at(entry, _room_of(body.global_position) if still else "", true, not still)


# It lies in `room` now, or in no room (""): in a doorway, or on the move (`flying`).
func _loose_at(entry: Dictionary, room: String, moved: bool, flying := false) -> void:
	entry.at = room
	entry.moved = entry.moved or moved
	if flying and not entry.flying:
		entry.last = entry.thing.where()
		_flying.append(entry)
	elif not flying and entry.flying:
		_flying.erase(entry)
	entry.flying = flying
	if entry.moved and entry.thing.process_mode == Node.PROCESS_MODE_DISABLED:   # moved things never rest with a room
		entry.thing.process_mode = Node.PROCESS_MODE_INHERIT
	_show_loose(entry)
	if entry.thing is Carried:
		for rider: Carried in entry.thing.riders:
			if rider.seat == entry.thing and _entry_of.has(rider):
				_loose_at(_entry_of[rider], "" if room == "" else _room_of(rider.body.global_position), moved, flying)


# Things on the move are looked at every few frames: one that has come to rest is drawn with the room
# it lies in from then on. A rag has no body to say it has fallen asleep, so this is how it is known.
func _settle_flying() -> void:
	if _flying.is_empty() or Engine.get_process_frames() % SETTLE_EVERY != 0:
		return
	for entry: Dictionary in _flying.duplicate():
		var thing: Holdable = entry.thing
		var now := thing.where()
		if thing.lies_still() and now.distance_to(entry.last) < STILL:
			_loose_at(entry, _room_of(now), false)
		else:
			entry.last = now


# The room a resting thing lies in: well inside one, not in a doorway. "" for none: then it is always drawn.
# It is measured 15 cm higher than it is, so a thing lying flat on the floor (a rag, a tape measure)
# counts as inside its room, not under it: the room's box is shrunk by 10 cm, and a soft rag can rest a
# hair below the floor, so lifting it by exactly 10 cm left it, now and then, in no room (always drawn).
func _room_of(point: Vector3) -> String:
	for room: String in rooms:
		if rooms[room].grow(-0.1).has_point(point + Vector3(0, 0.15, 0)):
			for p: Dictionary in portals:
				if p.box.grow(0.3).has_point(point):
					return ""
			return room
	return ""


# "Tidy the room" put every thing back where it started.
func tidy() -> void:
	for entry: Dictionary in _loose:
		entry.at = entry.home
		entry.moved = false
		entry.flying = false
		_show_loose(entry)
	_flying.clear()
	_adopt.call_deferred()


# What a room made afresh (a cloth is rehung by making it again) is drawn with its room too. A rag
# made afresh is drawn as its entry says, wherever its room is.
func _adopt() -> void:
	for entry: Dictionary in _loose:   # forget what is gone
		var kept := PackedInt32Array()
		for n in entry.nodes:
			if is_instance_valid(_nodes[n]):
				kept.append(n)
		entry.nodes = kept
	for room: String in rooms:
		for vi in _visuals(_scenes[room][0]):
			if vi.has_meta("room_view"):
				continue
			var n := _index(vi)
			_wants.append(0)
			_shown.append(1)
			var owner = vi.get_meta("holdable") if vi.has_meta("holdable") else null
			if owner and _entry_of.has(owner):
				var entry: Dictionary = _entry_of[owner]
				entry.nodes.append(n)
				vi.layers = _layers[n] if entry.shown else 0
				_shown[n] = 0   # its entry, not its room, switches it
				continue
			_groups["room " + room].append(n)
			if drawn.has("room " + room):
				_wants[n] = 1
			else:
				vi.layers = 0
				_shown[n] = 0


# The rooms that are drawn, that the eye or a hand is in, and those next to them, are awake; and the
# rooms a thing in flight is in or is about to fly into. The rest rest, at most `most_resting` of them
# this frame. A test's fingertips (PushButton.fake_tips) count as a hand.
func _rest(camera: Camera3D, most_resting := 1) -> void:
	var points := [camera.global_position]
	if app:
		points.append(app.head.global_position)
		for c: XRController3D in app.hands:
			points.append(c.global_position)
	for tip: Array in PushButton.fake_tips:
		points.append(tip[0])
	var want := {}
	for d: String in drawn:
		if d.begins_with("door "):
			want[d.get_slice(" ", d.get_slice_count(" ") - 1)] = true
		else:
			var rname := d.trim_prefix("room ")
			if _seen_portal.has(rname):   # seeing a window from across a yard does not wake indoor buttons/holdables
				want[rname] = true
	for point: Vector3 in points:
		for room: String in rooms:
			if rooms[room].grow(0.25).has_point(point):
				want[room] = true
				for i: int in _of.get(room, []):
					var p: Dictionary = portals[i]
					if not (p.shutter and p.shutter.shut()):   # a shut roll-up door has no handle on the far side: nothing there to reach for
						want[p.rooms[1] if p.rooms[0] == room else p.rooms[0]] = true
	for entry: Dictionary in _flying:   # so a button struck by a thrown thing works, in a room nobody is near
		var thing: Holdable = entry.thing
		if thing is Carried and thing.holder != null and (thing as Carried).looks != null and (thing as Carried).looks.has_meta("behaviour") and entry.home != "":
			want[entry.home] = true
		for point: Vector3 in [thing.where(), thing.heading(AHEAD)]:
			for room: String in rooms_at(point):
				want[room] = true
	var moved := {}   # things that have been moved never rest
	for room: String in rooms:
		var up := want.has(room) and not awake.has(room)   # all that should be awake wakes now
		var down := most_resting > 0 and awake.has(room) and not want.has(room)   # but rooms go to rest one a frame
		if not (up or down):
			continue
		if moved.is_empty():
			moved[null] = true
			for entry: Dictionary in _loose:
				if entry.moved:
					moved[entry.thing] = true
		_wake(room, up, moved)
		if down:
			most_resting -= 1


func _wake(room: String, up: bool, moved: Dictionary) -> void:
	if up:
		awake[room] = true
	else:
		awake.erase(room)
	for worker: Node in _workers[room]:
		if not moved.has(worker):
			worker.process_mode = Node.PROCESS_MODE_INHERIT if up else Node.PROCESS_MODE_DISABLED
			if not up and worker is Carried:
				_rest_quietly(worker)


# A loose thing in a resting room does no work, so it can't notice being set moving. Its body is told
# it is asleep (it lies still, frozen where the room put it, so nothing changes). Then anything that
# sets it moving wakes the body, the body says so, and it starts working again (_carried_rests).
func _rest_quietly(thing: Carried) -> void:
	if not thing.body.sleeping and thing.lies_still():
		thing.body.sleeping = true
