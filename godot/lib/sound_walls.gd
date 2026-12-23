# Sound through walls. A sound is heard through the house the way it would be: in its own room, as it
# was; through an open doorway, a little quieter and duller; behind a shut door, clearly muffled;
# through a wall or a floor, only a low murmur, and only if it was loud to start with.
#
# How. The house is rooms joined by openings (RoomView has them, from generated/house.json). Each room
# has a bus of its own, "Walls <room>", with a low-pass filter and a volume (an Amplify effect) on it,
# and every 3D sound made in a room plays through its room's bus. When your head goes into another room,
# or a door opens or shuts, the easiest way for sound to come to you from every room is worked out once:
# a shortest path over the rooms, where each step costs what it passes (below). Each room's bus is then
# turned down by what its way costs, and its low-pass brought down to match. Each sound follows its room bus. A nearby source also tests its direct path
# against fixed partitions when it or the listener moves. A change glides over
# about 0.15 s, so a door opening sweeps the sound open rather than switching it. The volume is the
# Amplify effect's, not the bus's own: Godot jumps a bus's volume from one mix to the next, but the
# Amplify effect slides across each mix, so a loud steady sound (the washer, the TV) has no zipper noise
# as a door swings.
#
# A door is any door in a doorway, a roll-up shutter across a garage opening, and also the basement door
# at the head of its stairs (a prop's door that stands across an opening, as lib/doorways.gd finds them).
# A door hung in an outside wall lets the house out to you when you stand outside every room.
#
# A sound on a bus of its own (a speaker's, whose volume is the knob, or the piano's) keeps it: the
# last bus on its way to Master is sent through its room's walls instead, so the knob and the walls
# stack. Such a bus belongs to one room. A plain AudioStreamPlayer (not 3D) is heard everywhere, as is.
#
# In a car that you drive all of it comes through the car's own glass and doors as well (cabin).
#
# Sounds also fall off with distance indoors. Godot's default reach (unit_size 10) means none inside a
# house, so a 3D sound left at it gets Sounds.REACH. One that sets its own reach keeps it. The same goes for
# Godot's own treble filter, which dulls every quiet sound, near or far: Sounds.clear takes it off.
class_name SoundWalls
extends Node

const GROUP := &"sound_walls"
const RoomReverb := preload("res://lib/room_reverb.gd")

var profiles := {}  # room surveys from the build, absent on old builds and outdoors
var responses := {}  # room name -> RoomReverb
var _filter_slot := PackedInt32Array()
var _leaks: Array[Array] = []  # per door: response on each side and the area of the passage
var _apertures := PackedFloat32Array()
var _changing: Array[RoomReverb] = []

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
const MOVED := 0.03                    # metres before rechecking an emitter against same-room partitions
const OUTDOORS := "outdoors"           # in the ears' rooms: the head is outside every room, by the first one
const STEPS := 10                      # how finely a door's openness is followed, from shut to AJAR
const PREFIX := "Walls "
const CABIN := Vector2(12.0, 3.0)      # what the shut cabin of a car that you sit in takes from all outside it
const CABIN_TIME := 0.3                # seconds from none of that to all of it
var yard_bus: StringName       # one continuous mix for wind, rain and distant street sounds
var audible_yard := ""         # the garden heard most clearly, for individual bird calls
# The town has one sky. Its streets are nobody's room, but they are as open as the garden at 742, so
# rain, wind and thunder reach you there, and a bird over the square is not behind a wall.
# weather_sounds.gd sets this. The standalone house never does.
var open_air := false:
	set(value):
		open_air = value
		_vent_changed = true

# Indexed by room when its imported shell is loaded, before props start moving.
var shells := {}
const PARTITION := Vector2(12.0, 2.5)  # a fixed barrier in the same room: sound can still go round it
const LOCAL_PREFIX := "Behind shell: "

class Source:
	var room: int
	var point: Vector3
	var dry_bus: StringName
	var checked_from := Vector3.INF

var _in_room := []  # emitters by room, so walking only tests local sources
var _local_room := -1
var _next_local := 0

var on := false             # a standalone room needs only its own shell
var view: RoomView
var cost_us := 0            # microseconds this took last frame (sounds starting, and the frame's own work)
var slowest_us := 0         # the most it took in a frame since the log last read it (main.gd sets it back to 0)
# Rooms are numbered, in the layout's order, so the frame's work is on plain arrays.
var _names := PackedStringArray()
var _number := {}           # room name -> its number
var _buses: Array[StringName] = []   # each room's bus
var _bus_at := PackedInt32Array()    # and where it is in the AudioServer's list now (_find_buses)
var _doorways := []         # for each room: exact box of each passage, the room across it and its door's number in _doors or -1
var _filters: Array[AudioEffectLowPassFilter] = []
var _filter_on := PackedByteArray()
var _amps: Array[AudioEffectAmplify] = []   # each room's bus's volume
var _windowed := PackedByteArray()  # for each room: 1 if it has a window, so it is heard from outside through glass
var _outside_doors := []    # for each room: its doors in outside walls, by number in _doors
var _seams := []            # slabs between exact room volumes, with the two rooms on their faces
var _edges := []            # for each room: [[other room, cost: Vector2, its door's number in _doors or -1], ...]
var _target := PackedVector2Array()  # for each room: (decibels off, octaves duller), what its bus should be
var _now := PackedVector2Array()     # the same, as its bus is now, gliding toward _target
var _settling := {}         # rooms whose bus hasn't reached its target yet
var _ears := []             # the rooms the head was in when the ways were last worked out
var _head := Vector3.INF    # where it was when they were last looked up
var _doors: Array[Node] = []         # the doors and shutters in doorways and outside walls...
var _open := PackedInt32Array()      # ...how open each was then, 0 (shut) to STEPS (AJAR or more); -1 not looked at yet
var _wide := PackedVector2Array()    # ...and what each lets through when open (an open door over stairs: the stairs)
var _next_door := 0
var _sounds: Array[AudioStreamPlayer3D] = []
var _at := {}               # sound -> Source
var _spent := 0             # microseconds spent this frame so far
var cabin_share := 0.0      # how much of a car is shut round you now, 0 to 1
var _cabin_wanted := 0.0
var _car: Node3D            # the one you sit in. What sounds in it goes by no wall:
var _car_box: AABB
var _car_room := -1         # it is a room of its own, behind all others in _buses
var _got_out := false


# A child of an emitter receives its movement notifications, including movement inherited from a prop.
# Idle sources cost nothing per frame and a stopped source changes rooms as it moves.
class EmitterPosition extends Node3D:
	var walls: SoundWalls

	func _ready() -> void:
		set_notify_transform(true)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSFORM_CHANGED and is_inside_tree() and is_instance_valid(walls):
			walls._source_moved(get_parent() as AudioStreamPlayer3D, global_position)


func _ready() -> void:
	Sounds.warm()   # as the house starts loading, so the sounds are read while it loads: no sound's first play waits for the disk


# After RoomView.begin. Every 3D sound in the tree now, and every one added from now on, plays
# through its room's walls.
func begin(the_view: RoomView) -> void:
	view = the_view
	on = view.on or shells.size() == 1
	if on:
		for room: String in (view.rooms.keys() if view.on else shells.keys()):
			_number[room] = _names.size()
			_names.append(room)
			_in_room.append([])
		_make_buses()
		_in_room.resize(_buses.size())
		_in_room[_car_room] = []
		_target.resize(_buses.size())
		_now.resize(_buses.size())
		_make_edges()
		_windowed.resize(_names.size())
		for w: Dictionary in view.windows:
			if _number.has(w.room):
				_windowed[_number[w.room]] = 1
		_ears = _ears_now()
		for d in _doors.size():
			_look_at_door(d)
		for response: RoomReverb in responses.values():
			response.aperture = response.target
			response.apply()
		_changing.clear()
		_ways(_ears)
		_local_room = int(_number[_ears[0]]) if _ears.size() == 1 else -1
		for r in _buses.size():
			_now[r] = _target[r]
			_apply(r, _now[r])
		_settling.clear()
	add_to_group(GROUP)
	get_tree().node_added.connect(_added)
	for p in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
		_join(p)


# A bus for each room, just after Master: a bus may only send to one before it, so every bus made
# later (a speaker's, the piano's) can send through a room's.
func _make_buses() -> void:
	var at := 1
	var destinations := _names.duplicate()
	if not view._yards.is_empty():
		destinations.append("garden ambience")
		yard_bus = StringName(PREFIX + destinations[-1])
	_car_room = destinations.size()
	destinations.append("own car")
	for room in destinations:
		var bus := StringName(PREFIX + room)
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus(at)
			AudioServer.set_bus_name(at, bus)
		var i := AudioServer.get_bus_index(bus)
		# These buses outlive a scene. Clear the previous room's delay lines
		# on reload. Reflections travel through the same wall as the direct hit.
		while AudioServer.get_bus_effect_count(i) > 0:
			AudioServer.remove_bus_effect(i, 0)
		if profiles.has(room) and not view._yards.has(room):
			var response := RoomReverb.new(profiles[room], Settings.pc_detail)
			responses[room] = response
			response.install(i)
		var cut := AudioEffectLowPassFilter.new()
		cut.db = AudioEffectFilter.FILTER_12DB
		var amp := AudioEffectAmplify.new()
		_filter_slot.append(AudioServer.get_bus_effect_count(i))
		AudioServer.add_bus_effect(i, cut)
		AudioServer.add_bus_effect(i, amp)
		AudioServer.set_bus_send(i, "Master")
		AudioServer.set_bus_volume_db(i, 0.0)   # the Amplify effect turns it down
		_buses.append(bus)
		_filters.append(cut)
		_filter_on.append(1)
		_amps.append(amp)
		at = i + 1
	for room in _names:   # a partition's bus for every room's, now, not the first time a sound is behind one in play
		_local_bus(StringName(PREFIX + room))
	_find_buses()
	AudioServer.bus_layout_changed.connect(_find_buses)   # a bus added before ours, or one taken away
	AudioServer.bus_renamed.connect(_renamed)
	for r in _buses.size():
		_apply(r, Vector2.ZERO)


func _exit_tree() -> void:
	Sounds.finish_warming(true)   # quitting while the sounds are still being read: let that end first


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
		var leaf: Node = p.door if p.door else p.get("shutter", null)
		if leaf == null:
			for d in props:
				if Doorways.stands_across(d, box):
					leaf = d
					break
		if p.get("missing_barrier", false):
			cost = DOOR_SHUT
		var door := -1
		if leaf:   # what it costs is worked out from how open it is (_ways); open, at least what the opening costs
			door = _add_door(leaf, Vector2(maxf(cost.x, DOOR_OPEN.x), maxf(cost.y, DOOR_OPEN.y)))
		if not p.get("missing_barrier", false):
			for name: String in p.rooms:
				_opening(name, box.size, door)
		var a: int = _number[p.rooms[0]]
		var b: int = _number[p.rooms[1]]
		_edges[a].append([b, cost, door])
		_edges[b].append([a, cost, door])
		_doorways[a].append([box, b, door])
		_doorways[b].append([box, a, door])
	for a in _names.size():
		for b in range(a + 1, _names.size()):
			var cost := _shared(_names[a], _names[b])
			if cost != Vector2.ZERO:
				_edges[a].append([b, cost, -1])
				_edges[b].append([a, cost, -1])
	for h in hung:   # any non-entrance exterior wall doors
		if not h.entrance and h not in _doors:
			var r: int = _number[room_of(h.body.global_transform * h._box.get_center())]
			var index := _add_door(h, DOOR_OPEN)
			_outside_doors[r].append(index)
			_opening(_names[r], h._box.size, index)


func _opening(room: String, size: Vector3, door: int) -> void:
	var response: RoomReverb = responses.get(room)
	if response == null:
		return
	var area := maxf(size.x * size.z, maxf(size.x, size.z) * size.y)
	if door < 0:
		response.target += area
	else:
		_leaks[door].append([response, area])


func _add_door(door: Node, wide: Vector2) -> int:
	_doors.append(door)
	_leaks.append([])
	_apertures.append(0.0)
	_open.append(-1)
	_wide.append(wide)
	return _doors.size() - 1


# A street door that opens by itself has no Door. `leaf` says how far it stands open (`opening`, 0 to 1), so
# the hall behind it is heard from the doorstep as through any other door. After begin().
func add_front_door(room: String, leaf: Node) -> void:
	if on and _number.has(room):
		_outside_doors[_number[room]].append(_add_door(leaf, DOOR_OPEN))
		_vent_changed = true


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
			var low := one.position.max(two.position)
			var high := one.end.min(two.end)
			var seam := AABB(low.min(high), (high - low).abs()).grow(0.002)
			var glass := axis != 1 and _window_between(a, b, axis, seam)
			if not glass and not (shells[a].has_boundary(seam, axis) or shells[b].has_boundary(seam, axis)):
				continue
			_seams.append([seam, a, b])
			var cost := FLOOR if axis == 1 else (GLASS if glass else WALL)
			var area := across.x * across.y
			return cost + Vector2(clampf(10.0 * log(FULL_WALL / area) / log(10.0), 0.0, 10.0), 0.0)
	return Vector2.ZERO


func _window_between(a: String, b: String, axis: int, seam: AABB) -> bool:
	for w: Dictionary in view.windows:
		if w.axis == axis and (w.room == a or w.room == b):
			var glass := AABB(w.corners[0], w.corners[7] - w.corners[0])
			if glass.intersects(seam):
				return true
	return false


var _vents := {}
var _vent_changed := false


# A lifted sash is another route to the yard. Keep both directions
# together and let the normal room buses smooth each change.
func set_window(sash: Holdable, room: String, yard: String, share: float) -> void:
	if not on or not _number.has(room) or not _number.has(yard):
		return
	var a: int = _number[room]
	var b: int = _number[yard]
	if not _vents.has(sash):
		_vents[sash] = [_edges[a].size(), _edges[b].size()]
		_edges[a].append([b, GLASS, -1])
		_edges[b].append([a, GLASS, -1])
	var cost := Vector2(INF, 8) if share == 0 else GLASS.lerp(Vector2(4, .4), sqrt(share))
	_edges[a][_vents[sash][0]][1] = cost
	_edges[b][_vents[sash][1]][1] = cost
	_vent_changed = true


func _process(dt: float) -> void:
	Sounds.finish_warming()
	if not on:
		return
	var start := Time.get_ticks_usec()
	var ears := _ears_now()
	var changed := ears != _ears or _vent_changed
	_vent_changed = false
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
	var local := int(_number[ears[0]]) if ears.size() == 1 else -1
	if local != _local_room:
		var previous := _local_room
		_local_room = local
		if previous >= 0:
			for p: AudioStreamPlayer3D in _in_room[previous]:
				_local_path(p, _at[p], true)
		if local >= 0:
			for p: AudioStreamPlayer3D in _in_room[local]:
				_local_path(p, _at[p], true)
	elif local >= 0 and not _in_room[local].is_empty():
		var sources: Array = _in_room[local]
		for i in mini(6, sources.size()):
			_next_local = (_next_local + 1) % sources.size()
			var p: AudioStreamPlayer3D = sources[_next_local]
			_local_path(p, _at[p])
	if not _settling.is_empty():
		_glide(dt)
	if cabin_share != _cabin_wanted:
		cabin_share = move_toward(cabin_share, _cabin_wanted, dt / CABIN_TIME)
		for r in _buses.size():
			_apply(r, _now[r])
	elif _got_out and _car:   # only now: before, its own sounds would have dropped with the town's and come back
		_leave_car()
	var index := _changing.size()
	while index > 0:
		index -= 1
		if _changing[index].step(dt):
			_changing.remove_at(index)
	_spent += Time.get_ticks_usec() - start
	cost_us = _spent
	slowest_us = maxi(slowest_us, _spent)
	_spent = 0


# Whether a door or roll-up shutter has opened or shut a step since it was last looked at.
func _look_at_door(d: int) -> bool:
	var node: Node = _doors[d]
	var angle := absf((node as Door).angle()) if node is Door else float(node.get("opening"))
	# Direct transmission saturates early. The area available for sound
	# to escape keeps growing all the way to a right angle.
	var fraction := sin(minf(angle, PI / 2.0)) if node is Door else clampf(angle, 0.0, 1.0)
	var change := fraction - _apertures[d]
	if absf(change) > 0.003 or (change != 0.0 and fraction == 0.0):
		_apertures[d] = fraction
		for opening: Array in _leaks[d]:
			var response: RoomReverb = opening[0]
			response.target += change * opening[1]
			if response not in _changing:
				_changing.append(response)
	var share := clampf(angle / (AJAR if node is Door else 0.15), 0.0, 1.0)
	var open := roundi(share * STEPS)
	if open == _open[d]:
		return false
	_open[d] = open
	return true


# A listener has one acoustic room, including while crossing a doorway.
# Outside every room (past the garage's far end, or with the head in a wall), the nearest room and OUTDOORS.
func _ears_now() -> Array:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_squared_to(_head) < 0.0004:   # moved less than 2 cm
		return _ears
	_head = camera.global_position
	var room := room_of(_head)
	if view.rooms.is_empty():   # standalone scene, with no room-to-room visibility graph
		return [room]
	if view.depth_in(room, _head) >= 0.0:
		return [room]
	# In a doorway's own thickness you hear as from the room you came from, until you are into the next:
	# a head swaying at the middle of the wall would otherwise turn every way through the house round
	# and back, each time.
	if _ears.size() == 1 and _number.has(_ears[0]):
		for opening: Array in _doorways[_number[_ears[0]]]:
			if (opening[0] as AABB).has_point(_head):
				return _ears
	# Only a real passage extends the interior through the thickness of a wall.
	for opening: Array in _doorways[_number[room]]:
		if (opening[0] as AABB).has_point(_head):
			return [room]
	# A head leaning into the thickness between two rooms is still on the side
	# it entered from. Never route that interior seam through an exterior window.
	for seam: Array in _seams:
		if (seam[0] as AABB).has_point(_head):
			if _ears.size() == 1 and (_ears[0] == seam[1] or _ears[0] == seam[2]):
				return _ears
			return [room]
	return [room, OUTDOORS]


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
	dull.fill(8.0)
	var done := PackedByteArray()
	done.resize(count)
	var todo := PackedInt32Array()   # rooms reached but not yet settled
	for room: String in ears:
		if room == OUTDOORS:
			if open_air:
				for yard: String in view._yards:
					db[_number[yard]] = 0.0
					dull[_number[yard]] = 0.0
					todo.append(_number[yard])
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
		_aim(r, Vector2(minf(db[r], MOST), minf(dull[r], 8.0)))
	# Let the diffuse bed follow the clearest garden without changing bus
	# mid-recording. A point sound in the far yard still has the house in its way.
	if yard_bus != &"":
		var best := INF
		for name: String in view._yards:
			var r: int = _number[name]
			if _target[r].x < best:
				best = _target[r].x
				audible_yard = name
		var sky := _target[_number[audible_yard]]
		if open_air and not outdoors:
			# Inside another building the weather comes through that building's own windows and doors.
			for r in count:
				if not view._yards.has(_names[r]) and _target[r].x < sky.x:
					var through_wall := _target[r] + _outside(r, through)
					if through_wall.x < sky.x:
						sky = through_wall
		_aim(count, sky)


func _aim(r: int, want: Vector2) -> void:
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
	if r != _car_room:
		v += CABIN * cabin_share
	_amps[r].volume_db = -v.x
	_filters[r].cutoff_hz = maxf(BRIGHT / pow(2.0, v.y), DULLEST)
	var enabled := v.y > 0.02
	# The effect has to change state only at the start or end of a glide.
	if _filter_on[r] != int(enabled):
		_filter_on[r] = int(enabled)
		AudioServer.set_bus_effect_enabled(_bus_at[r], _filter_slot[r], enabled)


# Find the room a sound is in again, and send it through that room's walls if it has changed. Only once
# it has moved MOVED from where it was last looked at: looking for its room asks every room, and a
# sound on something carried, or on running water's landing spot, moves a little every frame.
func _source_moved(p: AudioStreamPlayer3D, point: Vector3) -> void:
	var source: Source = _at.get(p)
	if source == null or point.distance_squared_to(source.point) < MOVED * MOVED:
		return
	var start := Time.get_ticks_usec()
	source.point = point
	_move_in(p, source, _home_of(point))
	_spent += Time.get_ticks_usec() - start


func _move_in(p: AudioStreamPlayer3D, source: Source, room: int) -> void:
	if source.room != room:
		_in_room[source.room].erase(p)
		p.bus = source.dry_bus
		source.room = room
		_in_room[room].append(p)
		_route(p, room)
		source.dry_bus = p.bus
	_local_path(p, source, true)


# The room an emitter belongs to. Out in the open town it belongs to the open air, not to the nearest shop.
func _home_of(point: Vector3) -> int:
	if _car and _in_car(point):   # first: all that sounds in it moves with every step, and this is quickly said
		return _car_room
	var room := room_of(point)
	if open_air and not audible_yard.is_empty() and view.depth_in(room, point) < -.6:
		room = audible_yard
	return _number[room]


# You sit in this car, and so much of it is shut, 0 to 1. The rooms and the open air get quieter and duller by that, and
# what sounds in the car does not. `car` is null when you are out of it.
func cabin(share: float, car: MeshInstance3D) -> void:
	if not on:
		return
	_cabin_wanted = share
	_got_out = car == null
	if _got_out or car == _car:
		return
	_leave_car()
	_car = car
	_car_box = car.mesh.get_aabb().grow(0.3)
	for p in _sounds:
		if _in_car(p.global_position):
			_move_in(p, _at[p], _car_room)


func _leave_car() -> void:
	_car = null
	for p: AudioStreamPlayer3D in _in_room[_car_room].duplicate():
		_move_in(p, _at[p], _home_of(p.global_position))


func _in_car(point: Vector3) -> bool:
	return _car_box.has_point(_car.global_transform.affine_inverse() * point)


# Whether two sounds are in one room, or both out in the open.
func together(one: Vector3, other: Vector3) -> bool:
	return _number.is_empty() or _home_of(one) == _home_of(other)


# Whether the head is under the open sky.
func outside() -> bool:
	return not _ears.is_empty() and (view._yards.has(_ears[0]) or open_air and OUTDOORS in _ears)


func _added(node: Node) -> void:
	if node is AudioStreamPlayer3D:
		_join.call_deferred(node)   # at the end of the frame: whoever made it has placed it and chosen its bus


# One-shots already know their point and bus, so the very first sample can go through the right room.
func place(player: AudioStreamPlayer3D) -> void:
	if _at.has(player):
		_source_moved(player, player.global_position)
	else:
		_join(player)


func _join(p) -> void:
	if not is_instance_valid(p) or not p.is_inside_tree() or _at.has(p):
		return
	var start := Time.get_ticks_usec()
	if is_equal_approx(p.unit_size, 10.0):   # Godot's default: as loud across the house as next to it
		p.unit_size = Sounds.REACH
	Sounds.clear(p)
	if on:
		var source := Source.new()
		source.point = p.global_position
		source.room = _home_of(source.point)
		_at[p] = source
		_in_room[source.room].append(p)
		_sounds.append(p)
		p.tree_exiting.connect(_left.bind(p), CONNECT_ONE_SHOT)
		_route(p, source.room)
		source.dry_bus = p.bus
		_local_path(p, source, true)
		var listener := EmitterPosition.new()
		listener.walls = self
		p.add_child(listener)
	_spent += Time.get_ticks_usec() - start


func _left(p: AudioStreamPlayer3D) -> void:
	_in_room[_at[p].room].erase(p)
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


# A partition filter sits before the emitter's normal effects. Two stereo speakers can
# therefore take different paths and still share their original volume knob and effects.
func _local_path(p: AudioStreamPlayer3D, source: Source, force := false) -> void:
	if not force and _head.distance_squared_to(source.checked_from) < 0.0036:
		return
	source.checked_from = _head
	var output := source.dry_bus
	if source.room == _local_room:
		var room := _names[source.room]
		if shells.has(room) and shells[room].blocks(source.point, _head):
			output = _local_bus(source.dry_bus)
	if p.bus != output:
		p.bus = output


# The bus a sound goes through behind a fixed partition: duller and quieter, then on to its own bus.
# Made once. Making a bus tells every sound player about it, so the rooms' are made at the start.
func _local_bus(dry_bus: StringName) -> StringName:
	var output := StringName(LOCAL_PREFIX + dry_bus)
	if AudioServer.get_bus_index(output) < 0:
		var i := AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(i, output)
		AudioServer.set_bus_send(i, dry_bus)
		var filter := AudioEffectLowPassFilter.new()
		filter.cutoff_hz = BRIGHT / pow(2.0, PARTITION.y)
		AudioServer.add_bus_effect(i, filter)
		AudioServer.set_bus_volume_db(i, -PARTITION.x)
	return output


# An ear and an emitter use the same physical room boundary. The renderer's
# expanded visibility boxes may overlap through a closed wall or an entire slab.
# A point in a wall's thickness belongs to the nearest room, except in a doorway whose door is shut: there
# the leaf divides it. A front door shuts at the inside of its wall, so a knock on its outside face is
# nearer the hall's box than the porch's, but it is on the porch.
func room_of(point: Vector3) -> String:
	if _names.size() == 1:
		return _names[0]
	var found := ""
	var deepest := -INF
	var inside := false
	for room: String in view.rooms:
		var depth := view.depth_in(room, point)
		# A yard's viewing box can reach through a wing of the house.
		# A real room around the ear or emitter takes priority there.
		var indoors := depth >= 0.0 and not view._yards.has(room)
		if inside and not indoors:
			continue
		if (indoors and not inside) or depth > deepest or (depth == deepest and (view.rooms[room] as AABB).has_point(point)):
			inside = indoors
			deepest = depth
			found = room
	if deepest < 0.0 and _number.has(found):
		for opening: Array in _doorways[_number[found]]:
			var box: AABB = opening[0]
			var d: int = opening[2]
			if d < 0 or _open[d] != 0 or not _doors[d] is Door or not box.has_point(point) or box.size.y < minf(box.size.x, box.size.z):
				continue
			var leaf: Door = _doors[d]
			var across := 0 if box.size.x < box.size.z else 2   # the doorway's thin way, through the wall
			var mid := (leaf.body.global_transform * leaf._box.get_center())[across]
			if (point[across] - mid) * ((view.rooms[found] as AABB).get_center()[across] - mid) < 0.0:
				return _names[opening[1]]   # on the far side of the shut leaf
	return found


# What the walls do to a sound now, as its room's bus has it: x decibels off, y the low-pass's cutoff in
# Hz (BRIGHT for none). For the tests.
func through(p: AudioStreamPlayer3D) -> Vector2:
	var i := AudioServer.get_bus_index(p.bus)
	var partition := Vector2.ZERO
	for guard in 9:
		if i <= 0:
			break
		if AudioServer.get_bus_name(i).begins_with(LOCAL_PREFIX):
			partition = PARTITION
		if AudioServer.get_bus_name(i).begins_with(PREFIX):
			var slot := AudioServer.get_bus_effect_count(i) - 2
			var cut: AudioEffectLowPassFilter = AudioServer.get_bus_effect(i, slot)
			var hz := cut.cutoff_hz if AudioServer.is_bus_effect_enabled(i, slot) else BRIGHT
			return Vector2(partition.x - _bus_db(i), minf(hz, BRIGHT / pow(2.0, partition.y)))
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
		db += (AudioServer.get_bus_effect(i, AudioServer.get_bus_effect_count(i) - 1) as AudioEffectAmplify).volume_db
	return db
