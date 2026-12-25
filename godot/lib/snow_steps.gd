# Snow under the player's feet. Share the tyre marks' one draw, refill
# clock and shovel clearing. Sample the body only while snow can settle.
extends Timer

const BEAT := .10                # seconds, less than half a running step
const PRINT := .32               # length of the sole with its raised rim
var _app: Node
var _marks: Node
var _last := Vector3.INF
var _anchor := Vector3.INF
var _side := -1.0
var _stride := .34               # first step from rest


func setup(app: Node, marks: Node) -> void:
	name = "Snow steps"
	_app = app
	_marks = marks
	process_callback = Timer.TIMER_PROCESS_PHYSICS
	wait_time = BEAT
	timeout.connect(_sample)
	app.player.placed.connect(_reset)
	app.house.tidying.connect(_reset)
	app.weather.climate_changed.connect(_weather)
	_weather()


func _weather() -> void:
	if _app.weather.mode in _marks.SNOW or _app.landscape.ground.snow > .02:
		if is_stopped():
			start()
	else:
		stop()
		_reset()


func _reset() -> void:
	_last = Vector3.INF
	_anchor = Vector3.INF
	_side = -1.0
	_stride = .34


func _sample() -> void:
	if _app.landscape.ground.snow <= .02:
		_reset()
		if _app.weather.mode not in _marks.SNOW:
			stop()   # the thaw has finished
		return
	var player: Node3D = _app.player
	if player.seated or player._changing or _app.get_meta("town_driving", false) \
			or _app.board_ride.riding or _app.opening.active or _app.menu.visible:
		_reset()
		return
	var body: Node3D = player.body
	if body.enabled and not body.on_ground:
		_reset()
		return
	# XR Tools follows both stick movement and real steps in the room.
	# With the body off a walking rig moves the head directly instead.
	var here: Vector3 = body.global_position if body.enabled else player.head.global_position
	_walk(here, -player.head.global_basis.z, body.enabled)


func _walk(here: Vector3, facing: Vector3, feet: bool) -> void:
	var moved := here - _last
	if not _last.is_finite() or moved.length_squared() > 1.0 or absf(moved.y) > .35:
		_reset()
		_last = here
		_anchor = here
		return
	_last = here
	# Distance from the last planted foot, not accumulated headset jitter.
	var delta := here - _anchor
	delta.y = 0.
	var distance := delta.length()
	if distance < _stride or moved.length_squared() < .0001:
		return
	var ahead := delta / distance
	_anchor = here - ahead * (distance - _stride)
	moved.y = 0.
	_stride = lerpf(.47, .86, smoothstep(.25, 4.8, moved.length() / BEAT))
	# Backing away from a doorstep still leaves toes towards the door.
	if ahead.dot(facing) < -.50:
		ahead = -ahead
	var side := _side
	_side = -side
	var at := _anchor + ahead.cross(Vector3.UP) * (.098 * side)
	_plant(at, ahead.rotated(Vector3.UP, -.09 * side), side, feet)


func _plant(at: Vector3, aim: Vector3, side: float, feet: bool) -> void:
	var land: RefCounted = _app.terrain
	if not land.LIMITS.has_point(Vector2(at.x, at.z)):
		return
	var high: float = land.G + land.ground(at.x, at.z)
	var above := at.y - high
	if (feet and absf(above) > .18) or (not feet and (above < .62 or above > 2.45)):
		return
	at.y = high
	var depth: float = _marks.snow_at(at)
	if depth < .02 or _marks._covered(at):
		return
	var threshold := _threshold(at, land)
	if depth <= threshold:
		return
	var toe := at + aim * (.5 * PRINT)
	var heel := at - aim * (.5 * PRINT)
	heel.y = _marks._surface(heel, depth)
	toe.y = _marks._surface(toe, depth)
	if absf(toe.y - heel.y) > .07:
		return   # do not bridge a vertical kerb
	_marks.footprint(heel, toe, depth, side, threshold)


# A dusting leaves bare patches. Read the same noise as asphalt.gdshader
# and outdoors.gdshader, once per step from the images cached at boot.
func _threshold(at: Vector3, land: RefCounted) -> float:
	var ground: Node = _app.landscape
	var point := Vector2(at.x, at.z)
	var drift: Image = _marks._pools
	if not drift:
		return 0.
	if _marks._at_home(at) and _marks._drive.heap(at) > .021:
		return 0.
	if land.on_road(at.x, at.z):
		var off := Vector2(absf(at.x - land.xs[land._nearest(land.xs, at.x)]),
				absf(at.z - land.zs[land._nearest(land.zs, at.z)]))
		var across := 6.2 - (Vector2.ONE * 6.2 - off).max(Vector2.ZERO).length()
		var field: float = ground._look_up(ground._noise, point * .113 * ground._noise.get_width(), true) * .9 \
				+ ground._look_up(drift, point * .19 * drift.get_width(), true) * .1
		return maxf(0., (.10 + field * .74 - .30 * smoothstep(2.3, 3.2, across)) / 1.12)
	var grain: float = ground._look_up(drift, point * Vector2(.057, .081) * drift.get_width(), true) * .78 \
			+ ground._look_up(drift, point * Vector2(.25, .48) * drift.get_width(), true) * .22
	return (.10 + grain * .84) / 1.32
