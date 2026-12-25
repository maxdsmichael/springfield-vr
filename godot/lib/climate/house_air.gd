extends RefCounted
## The air in each room of the house, and what it leaves on each window.
##
## The furnace in the basement heats the rooms to a thermostat in the front hall, while it has gas
## and the blower has power. The garage and the basement get no warm air: the garage is as cold as
## its thin walls let it be. People, cooking, a hot tap and a fire put heat and damp into the room
## they are in. Doorways, open doors and the furnace's own blower carry both from room to room. Every
## pane then stands between its room and the weather, and takes its mist or its frost from that room
## alone. A warm, lived-in room frosts its glass in a cold snap. The garage's would stay clear.
##
## Sizes are those of a timber house of the 1950s with single glass, in plain building figures.

const MoistAir := preload("res://lib/climate/moist_air.gd")
const Pane := preload("res://lib/climate/pane.gd")
const Space := preload("res://lib/climate/space.gd")
const Outdoors := preload("res://lib/climate/outdoors.gd")

# W for each m2 and degree. A lined timber wall, the loft's quilt, a floor on the ground.
const WALL := .45
const ROOF := .30
const SLAB := .5
const PARTITION := 1.8       # a plastered wall between two rooms
const FLOOR := 1.2           # boards and a ceiling between two storeys
const BARE := 1.6            # the garage: one skin of boards, walls and roof
const SHUTTER := 3.0         # and the steel of its roll-up door
const SOIL_WALL := .9        # a basement wall against the earth
const GROUND := 10.0         # degrees C a metre down, summer and winter
const NEAR := .45            # metres: two rooms nearer than this share that wall
const MASS := 110000.0       # J/K for each m2 of floor: the plaster, the boards and the furniture
const DAMP_STORE := 8.0      # they hold seven times the vapour that the room's air does,
const SOAK := 3600.0         # and take about an hour to follow it
# Air changes an hour through the cracks of each kind of room, and more for each m/s of wind.
const LEAKS := Vector2(.35, .035)
const GARAGE_LEAKS := Vector2(.6, .35)   # a roll-up door has a gap all round it, and a gale finds it
const CELLAR_LEAKS := Vector2(.15, .01)
const DOORWAY := .12         # kg/s each way through an open doorway, for each metre of its width
const DOOR_GAP := .004       # kg/s under a shut door
const OUTSIDE_DOOR := .35    # kg/s through an outside door a metre wide, wide open, in still air
const SASH := .05            # kg/s for each m2 of a window opened wide
const GUST := .15            # of that more for each m/s of wind

const SET := 20.5            # degrees C: the thermostat in the front hall
const BURNER := 6000.0       # W from each of the furnace's four burners
const GAIN := 12000.0        # W more for each degree the hall is under its mark
const BLOWER := .45          # kg/s round the ducts with all four lit
const JACKET := .04          # of its heat stays in the basement

const LIVING_HEAT := 4.0     # W/m2: lamps, the refrigerator, a family
const LIVING_DAMP := 1.0e-4  # kg/s for the whole house: five people, their washing and their plants
const STEAM := 4.0e-4        # kg/s into the room from a hot tap or shower fully on
const RING := 2500.0         # W from one gas ring at full
const OVEN := 2000.0
const FLAME_DAMP := 4.4e-8   # kg of vapour for each joule of gas burnt in the room
const HEARTH := 3000.0       # W into the room from a log fire: the rest goes up the chimney,
const HEARTH_DRAW := .04     # with this many kg/s of the room's air, which the street replaces
const HOOD := .07            # kg/s that the fan over the stove throws out
# Of the sun on level ground, this much comes in through a square metre of window, taking all the sides
# of a house together.
const SUN := .12

const SHEET := 3.0           # mm of window glass, one sheet
const STILL := 8.0           # W/(m2 K) on the room side of a pane
const RIM_STILL := 5.5       # and at its foot, where the cold air it has made lies against it
const SASH_FRAME := 2.5      # W/(m2 K) more through the putty and the wood round its rim
const SEEN := 1.0 / 64.0
const QUICK := 8.0           # simulated seconds in one step while glass films over or a door stands open,
const SLOW := 40.0           # and while nothing changes fast
const RESTS := 2e-5          # degrees a second


class Room extends "res://lib/climate/space.gd":
	# The house owns the rooms. Bidirectional links must not keep them
	# and their panes alive once the house has been released.
	var index: int
	var title := ""
	var box := AABB()
	var floor_area := 0.0
	var glass_area := 0.0
	var heated := true
	var bare := false          # a garage: one skin of boards
	var walls := 0.0           # m2 of outside wall,
	var over := 0.0            # of roof,
	var under := 0.0           # and of floor on the ground or over the open air
	var shutter := 0.0         # m2 of roll-up door
	var out := 0.0             # W/K through its walls and roof to the weather
	var soil := 0.0            # W/K to the ground
	var leaks := Vector2.ZERO
	var share := 0.0           # of the furnace's air
	var links: Array = []      # shared wall or floor: room index, W/K, is it a floor
	var ways: Array = []       # doorways: room index, door number or -1, metres wide
	var doors: Array = []      # outside doors: door number, kg/s wide open
	var windows: Array[Glazing] = []
	var gain := 0.0            # W from what burns or steams in it now
	var damp := 0.0            # kg/s of vapour from the same
	var draw := 0.0            # kg/s of street air that a fan or a chimney pulls in


class Glazing:
	var index := 0             # in the house's list of windows
	var area := 0.0
	var middle: Pane
	var rim: Pane
	var opens: Array = []      # its sashes: each says how far it is up
	var sent := Vector4.ZERO

	func open() -> float:
		var most := 0.0
		for sash: Object in opens:
			most = maxf(most, sash.vent_fraction())
		return most


var rooms: Array[Room] = []
var clock: Node
var frosted := 0.0             # 0 to 1: how much of the house's glass frost hides
var _by_name := {}
var _house: Node
var _walls: Object
var _fall: Node
var _sky: Outdoors
var _stat: Room
var _cellar: Room
var _furnace: Node
var _stove: Node
var _stove_room: Room
var _hearth: Node
var _hearth_room: Room
var _taps: Array = []          # tap, Room, tap, Room
var _lived := 0.0              # m2 of heated floor
var _fabric := 1.0             # J/K of all the heated rooms
var _flame := 0.0              # W from the furnace now
var _owed := 0.0
var _quick := true
var _busy := true


func setup(house: Node, the_clock: Node, fall: Node) -> void:
	_house = house
	_walls = house.walls
	_fall = fall
	clock = the_clock
	_sky = clock.sky
	var view: Object = house.view
	var elsewhere: Array = house.layout.get("town_rooms", [])
	for title: String in view.rooms:
		if house._yards.has(title) or title in elsewhere:
			continue
		var box: AABB = view.rooms[title]
		var room := Room.new(box.get_volume(), SET, .006)
		room.title = title
		room.box = box
		room.floor_area = box.size.x * box.size.z
		room.fabric = MASS * room.floor_area
		room.buffer = DAMP_STORE
		room.soak = SOAK
		room.index = rooms.size()
		rooms.append(room)
		_by_name[title] = room
	if rooms.is_empty():
		return
	_measure()
	_find_ways()
	_seal()
	_find_windows(view)
	_find_sources()
	for room in rooms:
		if room.heated:
			_lived += room.floor_area
			_fabric += room.fabric
			# Ducts are sized by what each room loses on the coldest day.
			room.share = room.out + 6.0 * room.glass_area + .3 * room.volume * LEAKS.x
	var all := 0.0
	for room in rooms:
		all += room.share
	for room in rooms:
		room.share /= maxf(all, 1.0)
	_stat = _by_name.get("front-hall")
	if _stat == null or not _stat.heated:
		for room in rooms:
			if room.heated:
				_stat = room
				break
	house.mains_changed.connect(wake.unbind(1))
	house.appliance_power_changed.connect(wake.unbind(1))
	Fire.watch(wake)
	clock.rooms = self
	clock.enrol(self)


# Walls, roofs and floors, from where the rooms' boxes lie against each other.
func _measure() -> void:
	for room in rooms:
		var b := room.box
		var faces := [b.size.z * b.size.y, b.size.z * b.size.y, b.size.x * b.size.y, b.size.x * b.size.y]   # west, east, north, south
		room.over = room.floor_area
		room.under = room.floor_area
		for other in rooms:
			if other == room:
				continue
			var o := other.box
			var dx := minf(b.end.x, o.end.x) - maxf(b.position.x, o.position.x)
			var dy := minf(b.end.y, o.end.y) - maxf(b.position.y, o.position.y)
			var dz := minf(b.end.z, o.end.z) - maxf(b.position.z, o.position.z)
			var shared := 0.0
			var level := false
			if dy > .5 and dz > .2 and absf(o.end.x - b.position.x) < NEAR:
				shared = dz * dy
				faces[0] -= shared
			elif dy > .5 and dz > .2 and absf(o.position.x - b.end.x) < NEAR:
				shared = dz * dy
				faces[1] -= shared
			elif dy > .5 and dx > .2 and absf(o.end.z - b.position.z) < NEAR:
				shared = dx * dy
				faces[2] -= shared
			elif dy > .5 and dx > .2 and absf(o.position.z - b.end.z) < NEAR:
				shared = dx * dy
				faces[3] -= shared
			elif dx > .2 and dz > .2 and absf(o.position.y - b.end.y) < NEAR:
				shared = dx * dz
				room.over -= shared
				level = true
			elif dx > .2 and dz > .2 and absf(o.end.y - b.position.y) < NEAR:
				shared = dx * dz
				room.under -= shared
				level = true
			if shared > 0.0:
				room.links.append(other.index)
				room.links.append(shared)
				room.links.append(level)
		for face: float in faces:
			room.walls += maxf(0.0, face)
		room.over = maxf(0.0, room.over)
		room.under = maxf(0.0, room.under)


# Doorways between rooms, and doors to the street. A room with a roll-up door is a garage.
func _find_ways() -> void:
	for a in _walls._doorways.size():
		var room: Room = _by_name.get(_walls._names[a])
		if room == null:
			continue
		for opening: Array in _walls._doorways[a]:
			var box: AABB = opening[0]
			var wide := maxf(box.size.x, box.size.z)
			var door: int = opening[2]
			var other: Room = _by_name.get(_walls._names[opening[1]])
			if other:
				room.ways.append(other.index)
				room.ways.append(door)
				room.ways.append(wide)
				continue
			if door < 0:
				continue
			room.doors.append(door)
			room.doors.append(OUTSIDE_DOOR * wide)
			if not _walls._doors[door] is Door:
				room.bare = true
				room.shutter = box.size.y * wide
	for door: Node in _walls._doors:
		if door is Door:
			door.opened.connect(wake)
			door.shut.connect(wake)
		elif door.has_signal(&"moved"):
			door.moved.connect(wake)


# What each room loses, and to what. A basement has earth on every side and no warm air sent down. A
# garage has one skin of boards and no heat: the house wall beside it is built as an outside wall.
func _seal() -> void:
	for room in rooms:
		var below_ground := room.box.end.y < .5
		if below_ground:
			room.heated = false
			room.soil = SOIL_WALL * room.walls + SLAB * room.under
			room.leaks = CELLAR_LEAKS
			_cellar = room
		elif room.bare:
			room.heated = false
			room.leaks = GARAGE_LEAKS
			room.soil = SLAB * room.under
			room.out = BARE * (room.walls + room.over) + SHUTTER * room.shutter
		else:
			room.out = WALL * room.walls + ROOF * room.over
			room.leaks = LEAKS
			if room.box.position.y < .5:
				room.soil = SLAB * room.under
			else:
				room.out += WALL * room.under
		for k in range(0, room.links.size(), 3):
			var other: Room = rooms[room.links[k]]
			var kind := FLOOR if room.links[k + 2] else PARTITION
			if room.bare or other.bare:
				kind = WALL
			room.links[k + 1] *= kind


func _find_windows(view: Object) -> void:
	for i in view.windows.size():
		var w: Dictionary = view.windows[i]
		var room: Room = _by_name.get(w.room)
		if room == null:
			continue
		var b: AABB = w.box
		var window := Glazing.new()
		window.index = i
		window.area = b.size[2 - w.axis] * b.size.y
		# The rim is a hand's width all round.
		var rim := minf(window.area * .5, .2 * (b.size[2 - w.axis] + b.size.y))
		window.middle = Pane.new(window.area - rim, SHEET, SET)
		window.rim = Pane.new(rim, SHEET, SET)
		window.rim.edge_loss = SASH_FRAME
		room.windows.append(window)
		room.glass_area += window.area
	for sash: Node in _house.openable_windows:
		var room: Room = _by_name.get(sash.get("room"))
		if room == null or room.windows.is_empty():
			continue
		var at: Vector3 = sash.panes[0].global_position
		var nearest: Glazing = room.windows[0]
		for window in room.windows:
			if view.windows[window.index].center.distance_squared_to(at) < view.windows[nearest.index].center.distance_squared_to(at):
				nearest = window
		nearest.opens.append(sash)
		sash.opening_changed.connect(wake)


func _find_sources() -> void:
	for b: Node in _house.behaviours:
		var file: String = b.get_script().resource_path.get_file()
		if not file in ["furnace.gd", "stove.gd", "fireplace.gd", "tap.gd"]:
			continue
		var scene := b.get_meta("room", null) as Node
		var room: Room = _by_name.get(String(scene.name)) if scene else null
		if file == "furnace.gd":
			_furnace = b
		elif room == null:
			continue
		elif file == "stove.gd":
			_stove = b
			_stove_room = room
			for dial: Node in b.dials:
				dial.turned.connect(wake.unbind(1))
		elif file == "fireplace.gd":
			_hearth = b
			_hearth_room = room
		else:
			_taps.append(b)
			_taps.append(room)
			b.steam_changed.connect(wake)


## A door, a sash, a tap, a flame or the power changed.
func wake() -> void:
	_quick = true
	clock.wake()


## The room a point is in: a car in the garage asks what air is round it.
func around(point: Vector3) -> Space:
	for room in rooms:
		if room.box.has_point(point):
			return room
	return null


func air_of(title: String) -> Room:
	return _by_name.get(title)


## As after some hours of this weather: yesterday was a plain grey day of the same season, and this
## came in over the morning. So a picked winter scene starts with the frost a cold snap leaves.
func settle() -> void:
	if rooms.is_empty():
		return
	_sky = clock.mild()
	for room in rooms:
		for window in room.windows:
			for pane: Pane in [window.middle, window.rim]:
				pane.wipe()
	# Long steps with no glass in them bring the rooms to rest in yesterday's air.
	for i in 60:
		_step(1e5, false)
	for room in rooms:
		for window in room.windows:
			window.middle.rest(room.temp, STILL, _sky.temp, MoistAir.wind_film(_sky.wind))
			window.rim.rest(room.temp, RIM_STILL, _sky.temp, MoistAir.wind_film(_sky.wind))
			# A room damp enough to wet its glass all day starts with it wet.
			window.middle.stand(room.ratio)
			window.rim.stand(room.ratio)
	clock.aim(_sky)
	for i in 180:
		_sky.advance(60.0)
		_step(60.0, true)
	_sky = clock.sky
	_owed = 0.0
	_quick = true
	_show()


func advance(dt: float) -> bool:
	if rooms.is_empty():
		return false
	# Rooms change over hours. While no glass is filming over and nothing is open, a long step
	# now and then is as good as many short ones.
	_owed += dt
	if _owed < (QUICK if _quick else SLOW):
		return _busy
	_busy = _step(_owed, true)
	_owed = 0.0
	_show()
	return _busy or _quick


func _step(dt: float, glass: bool) -> bool:
	var sky := _sky
	var outer := MoistAir.wind_film(sky.wind)
	var heavy := MoistAir.density(sky.temp) / 3600.0
	var open: PackedFloat32Array = _walls._apertures
	var quick := _sources()

	# The furnace: as much as the hall is under its mark, up to what its lit burners give. No blower
	# without power, and then no heat.
	var lit := 4
	if _furnace:
		lit = _furnace.lit_burners.count(true)
	var most := BURNER * lit if _house.appliances_on else 0.0
	var heat := clampf((SET - _stat.temp) * GAIN, 0.0, most)
	# A step much longer than the house takes to answer would swing the flame from full to nothing.
	# So over a long step it moves only part of the way from where it was.
	_flame += (heat - _flame) / (1.0 + GAIN * dt / _fabric)
	heat = _flame
	var blown := BLOWER * heat / (BURNER * 4.0)
	var back_temp := 0.0
	var back_ratio := 0.0
	for room in rooms:
		back_temp += room.temp * room.share
		back_ratio += room.ratio * room.share
	if _cellar:
		_cellar.gain += heat * JACKET

	var busy := false
	for room in rooms:
		var was := room.temp
		room.begin()
		room.link(room.out, sky.temp)
		room.link(room.soil, GROUND)
		room.flow((room.leaks.x + room.leaks.y * sky.wind) * room.volume * heavy + room.draw, sky.temp, sky.ratio)
		for k in range(0, room.links.size(), 3):
			room.link(room.links[k + 1], rooms[room.links[k]].temp)
		for k in range(0, room.ways.size(), 3):
			var other: Room = rooms[room.ways[k]]
			var door: int = room.ways[k + 1]
			room.flow(DOOR_GAP + DOORWAY * room.ways[k + 2] * (1.0 if door < 0 else open[door]), other.temp, other.ratio)
		for k in range(0, room.doors.size(), 2):
			var gap := open[room.doors[k]]
			if gap > 0.0:
				room.flow(room.doors[k + 1] * gap * (1.0 + GUST * sky.wind), sky.temp, sky.ratio)
				quick = true
		if room.heated:
			room.heat(LIVING_HEAT * room.floor_area + heat * room.share * (1.0 - JACKET))
			room.vapour(LIVING_DAMP * room.floor_area / _lived)
			room.flow(blown * room.share, back_temp, back_ratio)
		room.heat(room.gain + SUN * sky.sun * room.glass_area)
		room.vapour(room.damp)
		for window in room.windows:
			var up: float = window.open()
			if up > 0.0:
				room.flow(SASH * window.area * up * (1.0 + GUST * sky.wind), sky.temp, sky.ratio)
				quick = true
			if glass:
				window.middle.step(dt, room.temp, room.ratio, STILL, sky.temp, outer)
				window.rim.step(dt, room.temp, room.ratio, RIM_STILL, sky.temp, outer)
				room.heat(-window.middle.heat_taken - window.rim.heat_taken)
				room.vapour(-window.middle.vapour_taken - window.rim.vapour_taken)
			else:
				# Glass at rest takes what its two films let through.
				room.link(window.area / (1.0 / STILL + 1.0 / outer), sky.temp)
		room.finish(dt)
		if absf(room.temp - was) > RESTS * dt:
			busy = true
	_quick = quick
	return busy or quick


# What burns and steams now, each in its room. True while any of it does.
func _sources() -> bool:
	for room in rooms:
		room.gain = 0.0
		room.damp = 0.0
		room.draw = 0.0
	var any := false
	if _stove:
		var rings := 0.0
		for level: float in _stove.burner_levels:
			rings += level
		var burns: float = RING * rings + OVEN * _stove.oven_heat
		if burns > 0.0:
			_stove_room.gain += burns
			_stove_room.damp += burns * FLAME_DAMP
			any = true
		if Fire.hood_suction_at != Vector3.INF:
			_stove_room.draw += HOOD
			any = true
	if _hearth and _hearth.lit:
		_hearth_room.gain += HEARTH
		_hearth_room.draw += HEARTH_DRAW
		any = true
	for k in range(0, _taps.size(), 2):
		var steam: float = _taps[k].steam_output()
		if steam > 0.0:
			(_taps[k + 1] as Room).damp += STEAM * steam
			any = true
	return any


func _show() -> void:
	var rime := 0.0
	var all := 0.0
	for room in rooms:
		for window in room.windows:
			var film := Vector4(window.middle.mist(), window.rim.mist(), window.middle.rime(), window.rim.rime()).snappedf(SEEN)
			if film != window.sent:
				window.sent = film
				_fall.film(window.index, film)
				# Short steps while a film can be seen to change. Frost that is already white
				# goes on thickening, but nobody can tell: long steps do for that.
				_quick = true
			rime += window.area * (.7 * film.z + .3 * film.w)
			all += window.area
	frosted = rime / maxf(all, 1.0)
	_fall.frost = frosted
