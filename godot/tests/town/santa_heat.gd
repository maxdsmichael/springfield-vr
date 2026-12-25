extends RefCounted
## School run. The first glance follows the weather change. The last one
## follows the radio report, after both hands have been back on the wheel.
## Recompute the moving targets every physics step, using the movie clock.

const Broadcast := preload("res://town/christmas/broadcast.gd")
const FIRST := .775   # leave a little over two divisions for the last nudge
# Seconds after the storm arrives.
const CLOSE := 2.11
const LIFT := 3.11
const MODE := 3.83
const OPEN := 4.61
const DRIVE := 5.36
# Seconds into the report.
const AGAIN := 7.38
const FINISH := 8.16
const BACK := 8.89

var reaching := false
var done := false
var _play: Node
var _hand: XRController3D
var _head: Camera3D
var _grips: RefCounted
var _wheel: Node3D
var _dash: RefCounted
var _heat: Knob
var _mode: Knob
var _rim: Transform3D
var _fingers := {}
var _fov: float
var _cold: float
var _warm_angle: float
var _floor: float
var _start := -1
var _report := -1
var _flurries := false
var _warm := false
var _defrost := false
var _hot := false


func _init(cabin: RefCounted) -> void:
	_play = cabin.play
	_hand = _play._right
	_head = cabin.head
	_grips = cabin.grips
	_wheel = cabin.car.wheel.part
	_dash = cabin.dash.dashboard
	_heat = _dash.heat
	_mode = _dash.mode
	_cold = _heat.angle
	_warm_angle = lerpf(_cold, _heat.high, FIRST)
	_floor = _mode.angle
	_fov = _head.fov


func _look(t: float, panel: Basis, last: bool) -> void:
	# Each glance starts from this tick's driving view. Check the road as
	# the hand crosses between the two dials, then look at the new setting.
	var glance: float
	var across := 0.
	if last:
		glance = smoothstep(6.44, 7.20, t) - smoothstep(8.35, 8.98, t)
	else:
		glance = smoothstep(1.18, 1.92, t) - smoothstep(4.58, 5.26, t)
		glance -= .65 * (smoothstep(2.83, 3.40, t) - smoothstep(3.40, 3.98, t))
		across = smoothstep(LIFT, MODE, t)
	_head.position += Vector3(.176 + .038 * across, -.102, -.035) * glance
	var at := _heat.part.global_position.lerp(_mode.part.global_position, across)
	at += panel * Vector3(.012, .021, .012)
	var gaze := Basis.looking_at(at - _head.global_position, Vector3.UP)
	_head.global_basis = _head.global_basis.slerp(gaze, glance)
	_head.fov = lerpf(_fov, 50. if last else 58., glance)


# Roll the thumb over the rim on the way there and back. A direct slerp
# between wheel and knob can reverse mid-reach as the wheel turns past
# half a revolution relative to the approaching wrist.
static func wrist_at(rim: Basis, pinch: Basis, panel: Basis, out: float, back: bool) -> Basis:
	var over := panel * Basis(Vector3.BACK, 1.4 if back else 2.) * Basis(Vector3.RIGHT, -.32)
	return rim.slerp(over, out).slerp(over.slerp(pinch, out), out)


func _turn(dial: Knob, start: float, end: float, fraction: float, panel: Basis) -> Transform3D:
	# Knob amplifies wrist input only while held. Let go at the full
	# visible angle so the hand doesn't jump back to its input pose.
	var turn := (end - start) * fraction
	if dial.holder == _hand:
		turn = (turn + (.006 * fraction if end == dial.high else 0.)) / Knob.FOLLOW
	var clock := panel * Basis(dial.axis, start + turn)
	return Transform3D(clock, dial.part.global_position) * _dash.heater_grip(false, start)


func _reach(t: float, panel: Basis, last: bool) -> void:
	if not reaching:
		_rim = _grips._grips[_hand]
		_fingers = Hands.fingers(_hand).curl.duplicate()
		for digit: String in _fingers:
			_fingers[digit] *= .68
		_grips.reaching_hand = _hand
		reaching = true
	var close := AGAIN if last else CLOSE
	var release := FINISH if last else OPEN
	var pose: Transform3D
	if last:
		pose = _turn(_heat, _warm_angle, _heat.high, smoothstep(7.73, 8.02, t), panel)
	else:
		var warm := _turn(_heat, _cold, _warm_angle, smoothstep(2.28, 3.00, t), panel)
		var air := _turn(_mode, _floor, _mode.high, smoothstep(4.00, 4.46, t), panel)
		# Open the fingers, lift them clear of both bezels and unwind the
		# wrist in the air before taking the adjacent mode selector.
		var cross := smoothstep(LIFT + .08, MODE - .07, t)
		pose = warm.interpolate_with(air, cross)
		pose.origin += panel.z * .072 * (smoothstep(LIFT, 3.38, t) - smoothstep(3.56, MODE, t))
		pose.origin -= panel.y * .022 * sin(PI * cross)
	var back := t >= release
	var home := BACK if last else DRIVE
	var out := smoothstep(close - .76, close, t) - smoothstep(release, home, t)
	# Curl around the approaching rim. A flat open hand would strike the
	# glass of the instruments before its palm could reach the wheel.
	if t >= home - .24 and not _fingers.is_empty():
		Hands.fingers(_hand).cup(_fingers)
		_fingers.clear()
	var rim := _wheel.global_transform * _rim
	pose.basis = wrist_at(rim.basis, pose.basis, panel, out, back)
	var gap := .024 * (1. - smoothstep(close - .05, close + .10, t)) + .035 * smoothstep(release, release + .12, t)
	pose.origin = rim.origin.lerp(pose.origin + panel.z * gap, out)
	pose.origin += panel * Vector3(.072, -.049 if back else .016, .096) * sin(PI * out)
	_hand.global_transform = pose
	_play._down[_hand] = t >= close and t < release and (last or t < LIFT or t >= MODE)


func _held(dial: Knob, start: float) -> bool:
	var anchor: Node3D = _play._app.grabber.anchor_of(_hand)
	var expected: Transform3D = _dash.heater_grip(false, start)
	var held: bool = dial.holder == _hand and anchor and anchor.position.distance_to(expected.origin) < .0005
	held = held and anchor.basis.get_rotation_quaternion().angle_to(expected.basis.get_rotation_quaternion()) < .003
	held = held and Hands.fingers(_hand).curl.size() == 4
	return _play._check(held and _play._car.speed > 0., "hold %s while driving" % dial.part.name)


func _steering() -> bool:
	return _hand in _grips._grips and Hands.fingers(_hand).curl.size() == 4 \
			and not _heat.holder and not _mode.holder


func _return_to_wheel() -> void:
	if _grips.reaching_hand == _hand:
		Hands.fingers(_hand).open()
		_grips.reaching_hand = null


func _prelude(t: float, frame: int) -> bool:
	if t < 1.18:
		return true
	var panel := (_heat.part.get_parent() as Node3D).global_basis.orthonormalized()
	_look(t, panel, false)
	if t >= CLOSE - .76 and t < DRIVE:
		_reach(t, panel, false)
	elif t >= DRIVE and reaching:
		_return_to_wheel()
		if t >= DRIVE + .17:
			reaching = false
			if not _play._check(_steering(), "steer with both hands before the report"):
				return false
	if t >= CLOSE + .14 and t < LIFT and not _held(_heat, _cold):
		return false
	if t >= 3.02 and not _warm:
		if not _play._check(_cold < 0. and absf(_heat.angle - _warm_angle) < .003, "first heater turn"):
			return false
		_warm = true
		print("CABIN heater warm ", frame, " angle ", _heat.angle)
	if t >= MODE + .14 and t < OPEN and not _held(_mode, _floor):
		return false
	if t >= 4.50 and not _defrost:
		var full: bool = _dash.air_mode() == _dash.DEFROST and is_equal_approx(_mode.angle, _mode.high)
		if not _play._check(full and absf(_heat.angle - _warm_angle) < .003, "direct warm air to the windscreen"):
			return false
		_defrost = true
		print("CABIN heater defrost ", frame, " angle ", _mode.angle)
	return true


func tick() -> bool:
	if done:
		return true
	var frame := Engine.get_process_frames()
	if _start < 0:
		_flurries = _flurries or _play._app.weather.mode == "flurries"
		if not _flurries or _play._app.weather.mode != "blizzard":
			return true
		_start = frame
	if frame - _start < roundi(Broadcast.LEAD * _play.FPS):
		return _prelude(float(frame - _start) / _play.FPS, frame)
	if _report < 0:
		if not _play._check(_warm and _defrost and _steering(), "report follows the warm defrost setting"):
			return false
		_report = frame
		print("CABIN heater report ", frame)
	var t: float = float(frame - _report) / _play.FPS
	if t < 6.44:
		return true
	var panel := (_heat.part.get_parent() as Node3D).global_basis.orthonormalized()
	_look(t, panel, true)
	if t >= AGAIN - .76 and t < BACK:
		_reach(t, panel, true)
	elif t >= BACK and reaching:
		_return_to_wheel()
		if t >= 9.11:
			if not _play._check(_steering(), "right hand regains wheel"):
				return false
			reaching = false
			print("CABIN heater regrip ", frame)
	if t >= AGAIN + .14 and t < FINISH and not _held(_heat, _warm_angle):
		return false
	if t >= 8.05 and not _hot:
		if not _play._check(is_equal_approx(_heat.angle, _heat.high), "heater reaches hot stop"):
			return false
		_hot = true
		print("CABIN heater hot ", frame, " angle ", _heat.angle)
	if t >= 9.11:
		var settled: bool = _steering() and _dash.air_mode() == _dash.DEFROST and is_equal_approx(_heat.angle, _heat.high)
		if not _play._check(settled, "leave hot defrost set through the laugh"):
			return false
	done = t >= 11.53
	return true
