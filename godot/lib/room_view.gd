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
# Not drawn means only that: the room is still there. Its things still work, its collision is the
# same, and what is hidden is the same frame it was. Nothing is unloaded or changed.
#
# A room that is not drawn and that no part of the player (eye, hands) is in or next to also rests:
# its holdables and buttons stop their work each frame, and start again the moment the player comes
# near or the room comes into view. Behaviours keep running everywhere, because some keep time: a
# record playing, a tap left running, a clock.
#
# The rooms and openings come from generated/house.json ("layout"), written by tools/build.py from the
# room specs. A house built before that has no layout: then everything is drawn and nothing rests.
class_name RoomView
extends Node

const NEAR := 0.25          # metres: a point this near a room counts as in it, so a head in a doorway is in both
const BEHIND := 0.1         # metres: the view is worked out from this far behind the eye, so it covers both eyes
const XR_TAN := Vector2(2.48, 2.05)   # the headset's view to each side and up and down, as tangents: 68 and 64 degrees, wider than a Quest 3 sees, for a head turning during the frame
const ROOMS_DEEP := 8       # the most openings looked through, one behind another
const SHUT := 0.02          # radians: a door nearer shut than this hides what is behind it

var on := false             # false: everything is drawn and nothing rests (no layout, or the test room)
var app: Node               # main.gd: the head and hands
var rooms := {}             # room name -> AABB, from its floor to the floor above
var portals := []           # {rooms: [a, b], box: AABB, corners: [8 points], door: Door or null}
var drawn := {}             # what was drawn last frame: room name -> true for a whole room, and "door <i> <room>" for a doorway
var awake := {}             # room name -> true while its things are working
var _of := {}               # room name -> indices of its portals
var _nodes: Array[VisualInstance3D] = []   # everything a room draws, each switched on and off by its render layers
var _layers := PackedInt32Array()          # each one's own layers, to give back when it is drawn
var _wants := PackedInt32Array()           # how many of the things being drawn now (rooms, doorways) want it
var _groups := {}           # "room <name>" or "door <i> <room>" -> indices into _nodes
var _loose := []            # things you can carry: {carried, nodes, home, at, moved, doors}. They are drawn by where they are now
var _workers := {}          # room name -> its holdables and buttons, which rest with it
var _scenes := {}           # room name -> the nodes it draws (its scene, its outlines, its behaviours)
var _seen := {}             # this frame's look: room -> true
var _doorways := {}         # this frame's look: "door <i> <room>" -> true
var _explored := {}         # room -> the views already looked through into it this frame


# A room's nodes, as House loads it: everything under them that draws belongs to the room.
func add_room(room: String, nodes: Array) -> void:
	_scenes[room] = nodes


# After every room is loaded. `layout` is house.json's, or empty.
func begin(layout: Dictionary, main: Node) -> void:
	app = main
	if layout.is_empty() or not layout.has("rooms"):
		return
	for room: String in layout.rooms:
		if not _scenes.has(room):
			continue
		var b: Array = layout.rooms[room]
		rooms[room] = AABB(_point(b[0]), _point(b[1]) - _point(b[0]))
		_of[room] = []
	for p: Dictionary in layout.portals:
		if not (rooms.has(p.rooms[0]) and rooms.has(p.rooms[1])):
			continue
		var box := AABB(_point(p.box[0]), _point(p.box[1]) - _point(p.box[0]))
		var door: Door = null
		if p.has("door"):
			var leaf: Node = _scenes[p.door[0]][0].find_child(p.door[1], true, false)
			var found := leaf.find_children("*", "Door", false, false) if leaf else []
			door = found[0] if found else null
		var corners := []
		for i in 8:
			corners.append(box.get_endpoint(i))
		_of[p.rooms[0]].append(portals.size())
		_of[p.rooms[1]].append(portals.size())
		portals.append({"rooms": p.rooms, "box": box, "corners": corners, "door": door})
	_sort_nodes()
	on = true


static func _point(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])


# Who draws what. Each room draws what is under its nodes. A door is drawn with either room it opens
# into. A doorway (one room's side of a portal) draws that room's things that reach into it. Things you
# can carry are kept apart (_loose), and what a behaviour makes to carry is always drawn: both can
# leave their room.
func _sort_nodes() -> void:
	var carried_looks := {}   # instance id -> its loose entry, or null for always drawn
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if not h is Carried:
			continue
		var looks: Node3D = h.looks if h.looks else h.body
		var home := ""
		for room: String in rooms:
			if h.looks and _scenes[room][0].is_ancestor_of(h.looks):
				home = room
		var entry := {"carried": h, "nodes": PackedInt32Array(), "home": home, "at": home, "moved": false, "doors": []} if home else {}
		for vi in _visuals(looks):
			carried_looks[vi.get_instance_id()] = entry
			if entry:
				entry.nodes.append(_index(vi))
		if entry:
			_loose.append(entry)
			h.taken.connect(_carried_off.bind(entry))
			h.hit.connect(func(_by: Node3D, _at: Vector3, _speed: float): _carried_off(null, entry))
			h.body.sleeping_state_changed.connect(_carried_rests.bind(entry))
	for room: String in rooms:
		var mine := PackedInt32Array()
		for top: Node in _scenes[room]:
			for vi in _visuals(top):
				if not carried_looks.has(vi.get_instance_id()):
					mine.append(_index(vi))
		_groups["room " + room] = mine
		var workers := []
		for h in get_tree().get_nodes_in_group(Holdable.GROUP) + get_tree().get_nodes_in_group(PushButton.GROUP):
			var anchor: Node = h.looks if h is Carried and h.looks else h
			if _scenes[room][0].is_ancestor_of(anchor):
				workers.append(h)
		_workers[room] = workers
		awake[room] = true
	for i in portals.size():
		var p: Dictionary = portals[i]
		var near: AABB = p.box.grow(0.1)
		if p.door:   # the door, with its knobs and outlines, belongs to both rooms
			var leaf := PackedInt32Array()
			for vi in _visuals(p.door.part):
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
	_wants.resize(_nodes.size())
	_wants.fill(0)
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
		if rooms[room].grow(NEAR).has_point(point):
			found.append(room)
	return found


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
	_rest(camera)


# What can be seen from this camera: fills _seen (whole rooms) and _doorways (shut doors in view).
# From outside every room, everything is drawn.
func look(camera: Camera3D) -> void:
	_seen.clear()
	_doorways.clear()
	_explored.clear()
	var eye := camera.global_transform
	var start := rooms_at(eye.origin)
	if start.is_empty():
		for room: String in rooms:
			_seen[room] = true
		return
	var tan_half := XR_TAN
	if not (camera is XRCamera3D and get_viewport().use_xr):   # a flat camera: the dev shot, the desktop window
		var size := get_viewport().get_visible_rect().size
		var up := tan(deg_to_rad(camera.fov) * 0.5) * 1.1
		tan_half = Vector2(up * size.x / maxf(size.y, 1.0), up) if camera.keep_aspect == Camera3D.KEEP_HEIGHT else Vector2(up, up * size.y / maxf(size.x, 1.0))
	var to_view := eye.translated_local(Vector3(0, 0, BEHIND)).affine_inverse()
	var whole := Rect2(-tan_half, tan_half * 2.0)
	for room: String in start:
		_seen[room] = true
	for room: String in start:
		_look_through(room, whole, -1, 0, to_view)


func _look_through(room: String, view: Rect2, came: int, deep: int, to_view: Transform3D) -> void:
	if deep >= ROOMS_DEEP:
		return
	for i: int in _of[room]:
		if i == came:
			continue
		var p: Dictionary = portals[i]
		var beyond: String = p.rooms[1] if p.rooms[0] == room else p.rooms[0]
		var through := _through(p, view, to_view)
		if through.size.x < 0.0:   # not in view
			continue
		if p.door and absf(p.door.angle()) < SHUT:   # a shut door: only its doorway shows
			_doorways["door %d %s" % [i, beyond]] = true
			continue
		_seen[beyond] = true
		var tried: Array = _explored.get(beyond, [])
		if tried.any(func(r: Rect2) -> bool: return r.encloses(through)):   # seen through as much already
			continue
		tried.append(through)
		_explored[beyond] = tried
		_look_through(beyond, through, i, deep + 1, to_view)


# How much of `view` a portal covers, in the camera's view (as tangents). A size below zero: none.
# A portal reaching behind the eye covers the whole view: it is right beside or around the eye.
func _through(p: Dictionary, view: Rect2, to_view: Transform3D) -> Rect2:
	var low := Vector2(INF, INF)
	var high := -low
	var behind := 0
	for corner: Vector3 in p.corners:
		var v := to_view * corner
		if v.z > -0.01:
			behind += 1
			continue
		var t := Vector2(v.x, v.y) / -v.z
		low = low.min(t)
		high = high.max(t)
	if behind == 8:
		return Rect2(0, 0, -1, -1)
	if behind > 0:
		return view
	var r := Rect2(low, high - low)
	return view.intersection(r) if view.intersects(r, true) else Rect2(0, 0, -1, -1)


# Draw what this frame's look found, and stop drawing the rest. Only what changed is touched.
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


func _want(group: PackedInt32Array, by: int) -> void:
	for n in group:
		var was := _wants[n]
		_wants[n] = was + by
		if not is_instance_valid(_nodes[n]):   # gone: a cloth made afresh when the room was tidied
			continue
		if was == 0 and by > 0:
			_nodes[n].layers = _layers[n]
		elif was + by == 0:
			_nodes[n].layers = 0   # on no layer: no camera draws it


# A thing you can carry is drawn with the room it lies in: its own room until it is first moved. In a
# hand, flying or rolling, it is always drawn, and so is anything riding on it.
func _show_loose(entry: Dictionary) -> void:
	var show: bool = entry.at == "" or drawn.has("room " + entry.at) or (not entry.moved and entry.doors.any(func(d: String) -> bool: return drawn.has(d)))
	for n in entry.nodes:
		if is_instance_valid(_nodes[n]):
			_nodes[n].layers = _layers[n] if show else 0


func _carried_off(_hand, entry: Dictionary) -> void:
	_loose_at(entry, "", true)


func _carried_rests(entry: Dictionary) -> void:
	var body: RigidBody3D = entry.carried.body
	_loose_at(entry, _room_of(body.global_position) if body.sleeping else "", true)


func _loose_at(entry: Dictionary, room: String, moved: bool) -> void:
	entry.at = room
	entry.moved = entry.moved or moved
	if entry.moved and entry.carried.process_mode == Node.PROCESS_MODE_DISABLED:   # moved things never rest with a room
		entry.carried.process_mode = Node.PROCESS_MODE_INHERIT
	_show_loose(entry)
	for rider: Carried in entry.carried.riders:
		for other: Dictionary in _loose:
			if other.carried == rider and rider.seat == entry.carried:
				_loose_at(other, "" if room == "" else _room_of(rider.body.global_position), moved)


# The room a resting thing lies in: well inside one, not in a doorway. "" for none: then it is always drawn.
func _room_of(point: Vector3) -> String:
	for room: String in rooms:
		if rooms[room].grow(-0.1).has_point(point):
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
		_show_loose(entry)
	_adopt.call_deferred()


# What a room made afresh (a cloth is rehung by making it again) is drawn with its room too.
func _adopt() -> void:
	for room: String in rooms:
		for vi in _visuals(_scenes[room][0]):
			if vi.has_meta("room_view"):
				continue
			var n := _index(vi)
			_wants.append(0)
			_groups["room " + room].append(n)
			if drawn.has("room " + room):
				_wants[n] = 1
			else:
				vi.layers = 0


# The rooms that are drawn, that the eye or a hand is in, and those next to them, are awake; the rest
# rest. A test's fingertips (PushButton.fake_tips) count as a hand.
func _rest(camera: Camera3D) -> void:
	var points := [camera.global_position]
	if app:
		points.append(app.head.global_position)
		for c: XRController3D in app.hands:
			points.append(c.global_position)
	for tip: Array in PushButton.fake_tips:
		points.append(tip[0])
	var want := {}
	for d: String in drawn:
		want[d.get_slice(" ", d.get_slice_count(" ") - 1) if d.begins_with("door ") else d.trim_prefix("room ")] = true
	for point: Vector3 in points:
		for room: String in rooms_at(point):
			want[room] = true
			for other: String in neighbours(room):
				want[other] = true
	for room: String in rooms:
		if want.has(room) != awake.has(room):
			wake(room, want.has(room))


func wake(room: String, up: bool) -> void:
	if up:
		awake[room] = true
	else:
		awake.erase(room)
	var moved := {}
	for entry: Dictionary in _loose:
		if entry.moved:
			moved[entry.carried] = true
	for worker: Node in _workers[room]:
		if not moved.has(worker):
			worker.process_mode = Node.PROCESS_MODE_INHERIT if up else Node.PROCESS_MODE_DISABLED
