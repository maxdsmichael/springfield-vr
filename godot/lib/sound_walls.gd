# Sound through walls. A sound is heard through the house the way it would be: in its own room, as it
# was; through an open doorway, a little quieter and duller; behind a shut door, clearly muffled;
# through a wall or a floor, only a low murmur, and only if it was loud to start with.
#
# How. The house is rooms joined by openings (RoomView has them, from generated/house.json). Each room
# has a bus of its own, "Walls <room>", with a low-pass filter and a volume (an Amplify effect) on it,
# and every 3D sound made in a room plays through its room's bus. When your head goes into another room,
# or a door opens or shuts, the easiest way for sound to come to you from every room is worked out once:
# a shortest path over the rooms, where each step costs what it passes (below). Each room's bus is then
# turned down by what its way costs, and its low-pass brought down to match. So nothing is worked out
# per sound each frame: a sound looks up its room once as it starts (and again if it is carried
# somewhere else), and its room's bus does the rest for every sound in that room. A change glides over
# about 0.15 s, so a door opening sweeps the sound open rather than switching it. The volume is the
# Amplify effect's, not the bus's own: Godot jumps a bus's volume from one mix to the next, but the
# Amplify effect slides across each mix, so a loud steady sound (the washer, the TV) has no zipper noise
# as a door swings.
#
# A door is any door in a doorway, and also the basement door at the head of its stairs (a prop's door
# that stands across an opening, as lib/doorways.gd finds them). A door hung in an outside wall (the back
# door) lets the house out to you when you stand outside every room.
#
# A sound on a bus of its own (a speaker's, whose volume is the knob, or the piano's) keeps it: the
# last bus on its way to Master is sent through its room's walls instead, so the knob and the walls
# stack. Such a bus belongs to one room. A plain AudioStreamPlayer (not 3D) is heard everywhere, as is.
#
# Sounds also fall off with distance indoors. Godot's default reach (unit_size 10) means none inside a
# house, so a 3D sound left at it gets Sounds.REACH. One that sets its own reach keeps it.
class_name SoundWalls
extends Node

# What each step between two rooms takes away: x decibels quieter, y octaves duller (the low-pass comes
# down from 20 kHz by that many halvings). Along a way they add up.
const ARCH := Vector2(4.0, 0.7)        # an arch or a square opening: to about 12 kHz
const STAIRS := Vector2(6.0, 1.0)      # the hole over a flight of stairs
const DOOR_OPEN := Vector2(5.0, 0.8)   # a doorway with its door open
const DOOR_SHUT := Vector2(16.0, 4.0)  # ...and shut: to about 1.2 kHz, clearly muffled
const AJAR := 0.35                     # radians (20 degrees): a door open this far lets through all an open doorway does; nearer shut, in step
const WALL := Vector2(28.0, 5.0)       # straight through a wall: to about 600 Hz
const GLASS := Vector2(22.0, 4.5)      # a wall with a window in it
const FLOOR := Vector2(26.0, 6.0)      # through a floor or a ceiling: to about 300 Hz, a bass murmur
const FULL_WALL := 6.0                 # square metres: two rooms that share less wall or floor than this hear less of each other, up to 10 dB less
const TOUCH := 0.5                     # metres: rooms this close across a wall or a floor, overlapping by 0.3 m both other ways, share it
const MOST := 80.0                     # decibels: never more off than this (it is silence by then)
const BRIGHT := 20000.0                # Hz: no low-pass
const DULLEST := 150.0                 # Hz: the low-pass never comes down further than this
const SMOOTH := 0.05                   # seconds: a change is 95% there after three times this
const LOOK_EVERY := 18                 # frames (a quarter of a second): each sound is looked at this often, in case it was carried to another room
const MOVED := 0.25                    # metres: moved this far since its room was found, its room is looked up again
const DOORWAY := 0.2                   # metres: a sound this near a doorway's box is in whichever of its two rooms hears it better (a latch, a creak)
const OUTDOORS := "outdoors"           # in the ears' rooms: the head is outside every room, by the first one
const STEPS := 10                      # how finely a door's openness is followed, from shut to AJAR
const PREFIX := "Walls "

var on := false             # false: no layout (or the test room), so sounds are only given their reach
var view: RoomView
var cost_us := 0            # microseconds this took last frame (sounds starting, and the frame's own work)
var slowest_us := 0         # the most it took in a frame since the log last read it (main.gd sets it back to 0)
# Rooms are numbered, in the layout's order, so the frame's work is on plain arrays.
var _names := PackedStringArray()
var _number := {}           # room name -> its number
var _buses: Array[StringName] = []   # each room's bus
var _bus_at := PackedInt32Array()    # and where it is in the AudioServer's list now (_find_buses)
var _doorways := []         # for each room: [[a doorway's box, grown by DOORWAY, the other room], ...]
var _filters: Array[AudioEffectLowPassFilter] = []
var _amps: Array[AudioEffectAmplify] = []   # each room's bus's volume
var _windowed := PackedByteArray()  # for each room: 1 if it has a window, so it is heard from outside through glass
var _outside_doors := []    # for each room: its doors in outside walls, by number in _doors (the back door)
var _edges := []            # for each room: [[other room, cost: Vector2, its door's number in _doors or -1], ...]
var _target := PackedVector2Array()  # for each room: (decibels off, octaves duller), what its bus should be
var _now := PackedVector2Array()     # the same, as its bus is now, gliding toward _target
var _settling := {}         # rooms whose bus hasn't reached its target yet
var _ears := []             # the rooms the head was in when the ways were last worked out
var _head := Vector3.INF    # where it was when they were last looked up
var _doors: Array[Door] = []         # the doors in doorways and outside walls...
var _open := PackedInt32Array()      # ...how open each was then, 0 (shut) to STEPS (AJAR or more); -1 not looked at yet
var _wide := PackedVector2Array()    # ...and what each lets through when open (an open door over stairs: the stairs)
var _next_door := 0
var _sounds: Array[AudioStreamPlayer3D] = []
var _at := {}               # a sound -> [its room's number, where it was when that was found, whether it is in _quiet]
var _quiet: Array[AudioStreamPlayer3D] = []   # sounds not playing when last looked at: watched to see one start
var _turn := 0              # which sound the look round is up to
var _spent := 0             # microseconds spent this frame so far


# After RoomView.begin. Every 3D sound in the tree now, and every one added from now on, plays
# through its room's walls.
func begin(the_view: RoomView) -> void:
	view = the_view
	on = view.on
	if on:
		for room: String in view.rooms:
			_number[room] = _names.size()
			_names.append(room)
		_target.resize(_names.size())
		_now.resize(_names.size())
		_make_buses()
		_make_edges()
		_windowed.resize(_names.size())
		for w: Dictionary in view.windows:
			if _number.has(w.room):
				_windowed[_number[w.room]] = 1
	# Before the sounds' own physics step, so one started since the last is in its room as it starts.
	process_physics_priority = -100
	get_tree().node_added.connect(_added)
	for p in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
		_join(p)


# A bus for each room, just after Master: a bus may only send to one before it, so every bus made
# later (a speaker's, the piano's) can send through a room's.
func _make_buses() -> void:
	var at := 1
	for room in _names:
		var bus := StringName(PREFIX + room)
		if AudioServer.get_bus_index(bus) < 0:   # not left from an earlier house (the app built again)
			AudioServer.add_bus(at)
			AudioServer.set_bus_name(at, bus)
			var cut := AudioEffectLowPassFilter.new()
			cut.db = AudioEffectFilter.FILTER_12DB
			AudioServer.add_bus_effect(at, cut)
		var i := AudioServer.get_bus_index(bus)
		if AudioServer.get_bus_effect_count(i) < 2:   # also on a bus left by an app built before the volume was an effect
			AudioServer.add_bus_effect(i, AudioEffectAmplify.new(), 1)
		AudioServer.set_bus_send(i, "Master")
		AudioServer.set_bus_volume_db(i, 0.0)   # the Amplify effect turns it down
		_buses.append(bus)
		_filters.append(AudioServer.get_bus_effect(i, 0))
		_amps.append(AudioServer.get_bus_effect(i, 1))
		at = i + 1
	_find_buses()
	AudioServer.bus_layout_changed.connect(_find_buses)   # a bus added before ours, or one taken away
	AudioServer.bus_renamed.connect(_renamed)
	for r in _names.size():
		_apply(r, Vector2.ZERO)


func _renamed(_i: int, _old_name: StringName, _new_name: StringName) -> void:
	_find_buses()


func _find_buses() -> void:
	_bus_at.resize(_buses.size())
	for r in _buses.size():
		_bus_at[r] = AudioServer.get_bus_index(_buses[r])


# The steps sound can take between rooms: each opening, and each wall or floor two rooms share.
func _make_edges() -> void:
	for room in _names:
		_edges.append([])
		_doorways.append([])
		_outside_doors.append([])
	var hung: Array[Door] = []    # doors hung in a room's wall
	var props: Array[Door] = []   # doors that belong to a prop: a closet's, or the basement's, across its stairs
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Door:
			if Doorways.hung_in_wall(h):
				hung.append(h)
			elif not h.entrance:
				props.append(h)
	for p: Dictionary in view.portals:
		var box: AABB = p.box
		var cost := ARCH
		if box.size.y < minf(box.size.x, box.size.z):   # thin from top to bottom: a hole in a floor
			cost = STAIRS
		var leaf: Door = p.door
		if leaf == null:
			for d in props:
				if Doorways.stands_across(d, box):
					leaf = d
					break
		var door := -1
		if leaf:   # what it costs is worked out from how open it is (_ways); open, at least what the opening costs
			door = _add_door(leaf, Vector2(maxf(cost.x, DOOR_OPEN.x), maxf(cost.y, DOOR_OPEN.y)))
		var a: int = _number[p.rooms[0]]
		var b: int = _number[p.rooms[1]]
		_edges[a].append([b, cost, door])
		_edges[b].append([a, cost, door])
		_doorways[a].append([box.grow(DOORWAY), b])
		_doorways[b].append([box.grow(DOORWAY), a])
	for a in _names.size():
		for b in range(a + 1, _names.size()):
			var cost := _shared(_names[a], _names[b])
			if cost != Vector2.ZERO:
				_edges[a].append([b, cost, -1])
				_edges[b].append([a, cost, -1])
	for h in hung:   # the rest lead outside: the back door
		if not h.entrance and h not in _doors:
			var r: int = _number[room_of(h.body.global_transform * h._box.get_center())]
			_outside_doors[r].append(_add_door(h, DOOR_OPEN))


func _add_door(door: Door, wide: Vector2) -> int:
	_doors.append(door)
	_open.append(-1)
	_wide.append(wide)
	return _doors.size() - 1


# What it costs to hear straight through the wall or floor two rooms share, or zero if they share none.
func _shared(a: String, b: String) -> Vector2:
	var one: AABB = view.rooms[a]
	var two: AABB = view.rooms[b]
	var gap := Vector3.ZERO   # along each axis, how far apart they are; below zero, how much they overlap
	for axis in 3:
		gap[axis] = maxf(one.position[axis] - two.end[axis], two.position[axis] - one.end[axis])
	for axis in 3:
		var across := Vector2(gap[(axis + 1) % 3], gap[(axis + 2) % 3])
		if gap[axis] > -0.05 and gap[axis] <= TOUCH and across.x < -0.3 and across.y < -0.3:
			var cost := FLOOR if axis == 1 else (GLASS if _window_between(a, b) else WALL)
			var area := across.x * across.y
			return cost + Vector2(clampf(10.0 * log(FULL_WALL / area) / log(10.0), 0.0, 10.0), 0.0)
	return Vector2.ZERO


func _window_between(a: String, b: String) -> bool:
	for w: Dictionary in view.windows:
		if w.room == a or w.room == b:
			var glass := AABB(w.corners[0], w.corners[7] - w.corners[0]).grow(TOUCH)
			if glass.intersects(view.rooms[b if w.room == a else a]):
				return true
	return false


func _process(dt: float) -> void:
	if not on:
		return
	var start := Time.get_ticks_usec()
	var ears := _ears_now()
	var changed := ears != _ears
	# A door that is moving (swinging, in a hand, being opened by the settings) runs its physics step:
	# it is followed every frame. One more door a frame, in turn, catches one put somewhere at once.
	for d in _doors.size():
		if _doors[d].is_physics_processing():
			changed = _look_at_door(d) or changed
	if not _doors.is_empty():
		_next_door = (_next_door + 1) % _doors.size()
		changed = _look_at_door(_next_door) or changed
	if changed:
		_ears = ears
		_ways(ears)
	if not _settling.is_empty():
		_glide(dt)
	_look_round()
	_spent += Time.get_ticks_usec() - start
	cost_us = _spent
	slowest_us = maxi(slowest_us, _spent)
	_spent = 0


# Whether a door has opened or shut a step since it was last looked at.
func _look_at_door(d: int) -> bool:
	var open := roundi(clampf(absf(_doors[d].angle()) / AJAR, 0.0, 1.0) * STEPS)
	if open == _open[d]:
		return false
	_open[d] = open
	return true


# A sound that wasn't playing and now is (an alarm going off, a skateboard set rolling after it was
# carried) is put in the room it is in now, before its first sound goes out.
func _physics_process(_dt: float) -> void:
	if not on or _quiet.is_empty():
		return
	var start := Time.get_ticks_usec()
	for k in range(_quiet.size() - 1, -1, -1):
		var p := _quiet[k]
		if p.playing:
			_quiet.remove_at(k)
			_at[p][2] = false
			_relook(p)
	_spent += Time.get_ticks_usec() - start


# The rooms the listener's head is in (two, in a doorway): the camera's, as Godot hears from it.
# Outside every room (past the garage's far end, or with the head in a wall), the nearest room and OUTDOORS.
func _ears_now() -> Array:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_squared_to(_head) < 0.0004:   # moved less than 2 cm
		return _ears
	_head = camera.global_position
	var found := view.rooms_at(_head)
	return found if not found.is_empty() else [room_of(_head), OUTDOORS]


# The easiest way from the ears to every room (Dijkstra, by decibels), and what each room's bus should be.
func _ways(ears: Array) -> void:
	var count := _names.size()
	var through := []   # what each door lets through now
	for d in _doors.size():
		through.append(DOOR_SHUT.lerp(_wide[d], maxi(_open[d], 0) / float(STEPS)))
	var outdoors := OUTDOORS in ears
	var db := PackedFloat32Array()
	db.resize(count)
	db.fill(INF)
	var dull := PackedFloat32Array()
	dull.resize(count)
	var done := PackedByteArray()
	done.resize(count)
	var todo := PackedInt32Array()   # rooms reached but not yet settled
	for room: String in ears:
		if room == OUTDOORS:
			continue
		var r: int = _number[room]
		var start := _outside(r, through) if outdoors else Vector2.ZERO
		db[r] = start.x
		dull[r] = start.y
		todo.append(r)
	while not todo.is_empty():
		var at := 0
		for k in range(1, todo.size()):
			if db[todo[k]] < db[todo[at]]:
				at = k
		var here := todo[at]
		todo.remove_at(at)
		if done[here]:
			continue
		done[here] = 1
		for e: Array in _edges[here]:
			var there: int = e[0]
			if done[there]:
				continue
			var step: Vector2 = e[1] if e[2] < 0 else through[e[2]]
			if db[here] + step.x < db[there]:
				if db[there] == INF:
					todo.append(there)
				db[there] = db[here] + step.x
				dull[there] = dull[here] + step.y
	for r in count:
		var want := Vector2(minf(db[r], MOST), minf(dull[r], 8.0))
		if want != _target[r]:
			_target[r] = want
			_settling[r] = true


# What it costs to hear a room from just outside it: through its outside wall (glass, if it has a window),
# or through a door in that wall, if that lets more through.
func _outside(r: int, through: Array) -> Vector2:
	var best := GLASS if _windowed[r] else WALL
	for d: int in _outside_doors[r]:
		if through[d].x < best.x:
			best = through[d]
	return best


# Each room's bus a little nearer what it should be.
func _glide(dt: float) -> void:
	var k := 1.0 - exp(-dt / SMOOTH)
	for r: int in _settling.keys():
		var want := _target[r]
		var now := _now[r].lerp(want, k)
		if absf(now.x - want.x) < 0.3 and absf(now.y - want.y) < 0.03:   # too little to hear: there
			now = want
			_settling.erase(r)
		_now[r] = now
		_apply(r, now)


func _apply(r: int, v: Vector2) -> void:
	var i := _bus_at[r]
	_amps[r].volume_db = -v.x
	_filters[r].cutoff_hz = maxf(BRIGHT / pow(2.0, v.y), DULLEST)
	AudioServer.set_bus_effect_enabled(i, 0, v.y > 0.02)   # in your own room the filter is off, and the sound as it was


# A few sounds each frame, so each is looked at every LOOK_EVERY frames: one carried into another room
# plays through that room's walls from then on, playing or not. One that has stopped is watched from
# then on (_physics_process), so it is put right the moment it starts again.
func _look_round() -> void:
	if _sounds.is_empty():
		return
	for j in ceili(_sounds.size() / float(LOOK_EVERY)):
		_turn = (_turn + 1) % _sounds.size()
		var p := _sounds[_turn]
		var seen: Array = _at[p]
		if not seen[2] and not p.playing:
			seen[2] = true
			_quiet.append(p)
		if p.global_position.distance_squared_to(seen[1]) > MOVED * MOVED:
			_relook(p)


# Find the room a sound is in again, and send it through that room's walls if it has changed.
func _relook(p: AudioStreamPlayer3D) -> void:
	var seen: Array = _at[p]
	seen[1] = p.global_position
	var room := _room_for(seen[1])
	if room != seen[0]:
		seen[0] = room
		_route(p, room)


func _added(node: Node) -> void:
	if node is AudioStreamPlayer3D:
		_join.call_deferred(node)   # at the end of the frame: whoever made it has placed it and chosen its bus


func _join(p) -> void:
	if not is_instance_valid(p) or not p.is_inside_tree() or _at.has(p):
		return
	var start := Time.get_ticks_usec()
	if is_equal_approx(p.unit_size, 10.0):   # Godot's default: as loud across the house as next to it
		p.unit_size = Sounds.REACH
	if on:
		var room := _room_for(p.global_position)
		_at[p] = [room, p.global_position, not p.playing]
		_sounds.append(p)
		if not p.playing:
			_quiet.append(p)
		p.tree_exiting.connect(_left.bind(p), CONNECT_ONE_SHOT)
		_route(p, room)
	_spent += Time.get_ticks_usec() - start


func _left(p: AudioStreamPlayer3D) -> void:
	if _at.has(p) and _at[p][2]:
		_quiet.erase(p)
	_at.erase(p)
	_sounds.erase(p)


# Send a sound through its room's walls: on its room's bus, or, if it has a bus of its own, that bus
# (or the last one on its way to Master) sends through them.
func _route(p: AudioStreamPlayer3D, room: int) -> void:
	var walls := _buses[room]
	var bus := String(p.bus)
	var i := AudioServer.get_bus_index(bus)
	if i <= 0 or bus.begins_with(PREFIX):
		p.bus = walls
		return
	for guard in 8:
		var send := String(AudioServer.get_bus_send(i))
		var j := AudioServer.get_bus_index(send)
		if j <= 0 or send.begins_with(PREFIX):
			break
		i = j
	if AudioServer.get_bus_index(walls) < i:
		AudioServer.set_bus_send(i, walls)


# The room a sound is in, by number. In a doorway, whichever of its two rooms hears it better now, so a
# latch clicks as loud as it should on your side of the door.
func _room_for(point: Vector3) -> int:
	var inside: int = _number[room_of(point)]
	var found := inside
	for d: Array in _doorways[inside]:
		if (d[0] as AABB).has_point(point) and _target[d[1]].x < _target[found].x:
			found = d[1]
	return found


# The room a point is deepest inside, or nearest to when it is in none (inside a wall, out in the street).
# It is measured 10 cm higher, so a thing on the floor is in its room and not the one below.
func room_of(point: Vector3) -> String:
	var at := point + Vector3(0, 0.1, 0)
	var found := ""
	var deepest := -INF
	for room: String in view.rooms:
		var box: AABB = view.rooms[room]
		var inside := (at - box.position).min(box.end - at)
		var depth := minf(inside.x, minf(inside.y, inside.z))
		if depth > deepest:
			deepest = depth
			found = room
	return found


# What the walls do to a sound now, as its room's bus has it: x decibels off, y the low-pass's cutoff in
# Hz (BRIGHT for none). For the tests.
func through(p: AudioStreamPlayer3D) -> Vector2:
	var i := AudioServer.get_bus_index(p.bus)
	for guard in 9:
		if i <= 0:
			break
		if AudioServer.get_bus_name(i).begins_with(PREFIX):
			var cut: AudioEffectLowPassFilter = AudioServer.get_bus_effect(i, 0)
			return Vector2(-_bus_db(i), cut.cutoff_hz if AudioServer.is_bus_effect_enabled(i, 0) else BRIGHT)
		i = AudioServer.get_bus_index(AudioServer.get_bus_send(i))
	return Vector2(0.0, BRIGHT)


# How loud a sound reaches the listener, in decibels (0 as recorded): its own volume, how far away it is
# (worked out as Godot does), and every bus on its way to the speakers: a knob, the walls, Master.
# -INF if one of them is muted. For the tests.
func heard_db(p: AudioStreamPlayer3D) -> float:
	var camera := get_viewport().get_camera_3d()
	var d := p.global_position.distance_to(camera.global_position) if camera else 0.0
	var db := 0.0
	match p.attenuation_model:
		AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE:
			db = linear_to_db(1.0 / (d / p.unit_size + 0.00001))
		AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE:
			db = linear_to_db(1.0 / (pow(d / p.unit_size, 2.0) + 0.00001))
		AudioStreamPlayer3D.ATTENUATION_LOGARITHMIC:
			db = -20.0 * log(d / p.unit_size + 0.00001)
	db = minf(db + p.volume_db, p.max_db)
	if p.max_distance > 0.0:
		db += linear_to_db(maxf(1.0 - d / p.max_distance, 0.0))
	var i := AudioServer.get_bus_index(p.bus)
	for guard in 9:
		if i < 0:
			break
		if AudioServer.is_bus_mute(i):
			return -INF
		db += _bus_db(i)
		if i == 0:
			break
		i = AudioServer.get_bus_index(AudioServer.get_bus_send(i))
	return db


# A bus's volume in decibels: its own, and for a room's bus, its Amplify effect's too.
func _bus_db(i: int) -> float:
	var db := AudioServer.get_bus_volume_db(i)
	if AudioServer.get_bus_name(i).begins_with(PREFIX) and AudioServer.get_bus_effect_count(i) > 1:
		db += (AudioServer.get_bus_effect(i, 1) as AudioEffectAmplify).volume_db
	return db
