extends RefCounted
## Parked interactions for the desktop long play. Only fingertips, grabs,
## wrist angles and keys are supplied. Each switch still has to work.

var play: Node
var car: Node3D
var dash: Node
var head: Camera3D
var grips: RefCounted
var signals: Node
var _eye: Vector3
var _hand: XRController3D
var _rest: Transform3D
var _errors := 0


func _init(demo: Node) -> void:
	play = demo
	car = play._car
	dash = car._one
	head = play._head
	grips = play._app.get_meta("town_driver").desktop_grip
	signals = car.get_meta("hazards")


func _verify(ok: bool, label: String) -> void:
	print("CABIN ", "ok " if ok else "miss ", label, " ", Engine.get_process_frames())
	if not ok:
		_errors += 1


func _look(at: Vector3, shift: Vector3, seconds: float, field := 67.) -> void:
	var start := head.global_transform
	var from := head.fov
	var stop := _eye + car.global_basis * shift
	var aim := Basis.looking_at(at - stop, Vector3.UP)
	var n := roundi(seconds * play.FPS)
	for i in n:
		var t := (i + 1.) / n
		var turn := smoothstep(0., 1., t + .055 * sin(t * PI))
		var lean := smoothstep(.12, 1., t)
		head.global_transform = Transform3D(start.basis.slerp(aim, turn), start.origin.lerp(stop, lean))
		head.fov = lerpf(from, field, turn)
		await head.get_tree().process_frame


func _ahead() -> void:
	await _look(_eye + car.global_basis * Vector3(-.025, -.177, -1.), Vector3.ZERO, .72, 75.)


func _start(at: Vector3, left: bool, bias := Vector3.ZERO) -> void:
	_hand = play._left if left else play._right
	_rest = car.wheel.part.global_transform.affine_inverse() * _hand.global_transform
	var local := car.to_local(at)
	var lean := Vector3(clampf((local.x + .42) * .28, -.10, .23), -.025, .034)
	if local.y > 1.:
		lean = Vector3(.015, -.054, .086)
	await _look(at + car.global_basis * bias, lean, .67, 66. if local.y < 1. else 77.)
	grips.reaching_hand = _hand
	await play._frames(4)


func _back() -> void:
	var target: Transform3D = car.wheel.part.global_transform * _rest
	await play._reach(target.origin + car.global_basis.z * .057, target.basis, .42, _hand)
	await play._reach(target.origin, target.basis, .18, _hand)
	grips.reaching_hand = null
	await play._frames(6)


func press(button: PushButton, label: String, left := false, duration := 6) -> void:
	var at := button._out_at()
	var into := ((button.part.get_parent() as Node3D).global_basis * button._push).normalized()
	var point := at - into * (button._face - button.travel - .003)
	var off := point - into * .065
	var axis := Basis.looking_at(into, car.global_basis.y if absf(into.y) < .90 else -car.global_basis.z)
	await _start(at, left, Vector3(.042 if left else -.035, .043, 0.))
	Hands.set_pose(_hand, play, "Sign 1")
	await play._frames(5)
	var tip := axis * _hand.to_local(Hands.fingertip(_hand))
	await play._reach(off - tip, axis, .56, _hand)
	var hit := [0]
	var count := func(_who: XRController3D) -> void: hit[0] += 1
	button.pressed.connect(count)
	# Desktop buttons use the position of a simulated fingertip. Move it
	# through the surface in the same direction as the visible index finger.
	for i in 9:
		var p := off.lerp(point, smoothstep(0., 1., (i + 1.) / 9.))
		_hand.global_transform = Transform3D(axis, p - tip)
		PushButton.fake_tips = [[p, p, _hand]]
		await head.get_tree().process_frame
	await play._frames(duration)
	PushButton.fake_tips = []
	await play._reach(off - tip, axis, .23, _hand)
	button.pressed.disconnect(count)
	_verify(hit[0] == 1, label)
	Hands.clear_pose(_hand, play)
	await _back()


func turn(knob: Knob, to: float, label: String) -> void:
	var at := knob.part.global_position
	var axis := (knob.part.global_basis * knob.axis).normalized()
	var delta := (to - knob.angle) / knob.FOLLOW
	var grip := car.global_basis * Basis(Vector3.RIGHT, -.22)
	var palm := at + grip.z * .045
	await _start(at, false, Vector3(.035, .063, 0.))
	await play._reach(palm - axis * .125, grip, .39)
	await play._reach(palm, grip, .37)
	await play._grip(true)
	if knob.holder == _hand:
		var turn_by := Basis(axis, delta + signf(delta) * .016)
		await play._reach(palm, turn_by * grip, .48 + .13 * absf(delta))
	else:
		var held: Node = play._app.grabber.held(_hand)
		print("CABIN missed ", label, " got ", held.get_path() if held else "nothing", " at ", car.to_local(palm))
	await play._grip(false)
	_verify(absf(to - knob.angle) < .05, label)
	await play._reach(palm - axis * .108, grip, .37)
	await _back()


# The wiper dial is down by the driver's door. Reach around the left
# edge of the rim, take the nickel lip, and let the dial find its click.
func _wipers(mode: int) -> void:
	var knob: Knob = dash.wiper_switch
	var at := knob.part.global_position
	var socket := (knob.part.get_parent() as Node3D).global_basis.orthonormalized()
	var pinch: Transform3D = dash.dashboard.heater_grip(true)
	var goal: float = knob.low + mode * dash._wipers.PITCH
	var travel := goal - knob.angle
	var turn_by := travel / knob.FOLLOW
	var start := socket * Basis(knob.axis, knob.angle + (travel - turn_by) * .5)
	var grip := start * pinch.basis
	var palm := at + socket.z * .041
	var arc := car.global_basis * Vector3(-.045,-.035,.065)
	await _start(at, true, Vector3(.027,.03,0))
	await play._reach(at + start * pinch.origin + socket.z * .046, grip, .43, _hand, arc)
	await play._reach(palm, grip, .26, _hand)
	await play._grip(true, _hand)
	var held := knob.holder == _hand
	if held:
		var end := socket * Basis(knob.axis, goal)
		await play._reach(at + end * pinch.origin, start * Basis(knob.axis, turn_by) * pinch.basis, .4 + .18 * absf(turn_by), _hand)
	await play._grip(false, _hand)
	_verify(held and dash._wipers.mode == mode and is_equal_approx(knob.angle, goal),
			"wipers " + ["off","auto","low","high"][mode])
	var rest := knob.part.global_transform * pinch
	await play._reach(rest.origin + socket.z * .061, rest.basis, .29, _hand)
	await _back()


func gear() -> void:
	var lever: Holdable = car._lever
	var start := lever.part.global_transform
	var point := Vector3(.134, 0., 0.)
	var grip := car.global_basis * Basis(Vector3.UP, .25)
	await _start(start * point, false, Vector3(-.06, .044, 0.))
	await play._reach(start * point, grip, .61)
	await play._grip(true)
	if lever.holder == _hand:
		for i in 24:
			var t := smoothstep(0., 1., (i + 1.) / 24.)
			_hand.global_position = start * (Basis(lever.axis, lever.high * t) * point)
			await head.get_tree().process_frame
	await play._grip(false)
	_verify(car.gear == 1, "shift into drive")
	await _back()


func glove_box() -> void:
	var lid: Hinge = dash.dashboard.glove_box
	var palm := lid.part.to_global(Vector3(.006, .046, .033))
	var handle := lid.body.to_local(palm)
	var grip := car.global_basis * Basis(Vector3.RIGHT, -.3)
	await _start(palm, false, Vector3(-.084, .026, 0.))
	await play._reach(palm + car.global_basis.z * .14, grip, .47)
	await play._reach(palm, grip, .31)
	await play._grip(true)
	if lid.holder == _hand:
		for end: float in [lid.high, 0.]:
			var from := lid.angle()
			for i in 30:
				var a := lerpf(from, end, smoothstep(0., 1., (i + 1.) / 30.))
				_hand.global_position = lid._open_by(a) * handle
				await head.get_tree().process_frame
			if end > 0.:
				_verify(lid.angle() > .94, "glove box open")
				await play._pause(.84)
	else:
		_verify(false, "glove box catch")
	await play._grip(false)
	await _back()
	_verify(lid.angle() < .035, "glove box shut")


func radio(preset: int) -> void:
	var stereo: Node = dash.radio
	var approved: Dictionary = play._event.broadcast.cleared
	# A live station may contain the player's personal files. Tune with
	# power off unless we installed a verified holiday-only programme.
	if not approved.has(preset) or not is_same(approved[preset], stereo.sent[preset]):
		await turn(stereo.tuning, stereo.tuning.high * (.42 if preset == 1 else .68), "tune with power off")
		return
	if preset == 1:
		await turn(stereo.tuning, stereo.tuning.high * .37, "tune the dial")
	await press(stereo.keys[preset], "station preset")
	_verify(stereo.station == preset and stereo.programme.playing, "on air " + stereo.CALLS[preset])


func depart(key: String) -> bool:
	_eye = head.global_position
	if signals.active:
		await press(signals.button, "hazards off")
		_verify(not signals.active, "indicators clear")
	match key:
		"kwik":
			await press(dash.garage_button, "garage remote")
			await _look(dash._opener.closed_center(), Vector3(-.039, 0., .019), .88, 75.)
			for i in play.FPS * 10:
				if dash._opener.heading == 0:
					break
				await head.get_tree().process_frame
			_verify(dash._opener.opening >= .99, "garage fully up")
			await play._pause(.47)
			await press(dash.garage_button, "garage remote return")
			await turn(car._key, car.KEY_WAY, "turn ignition key")
			_verify(not dash.wipers_on, "wipers at rest")
			await _ahead()
			await play._pause(1.12)
			await _wipers(dash._wipers.LOW)
			await _ahead()
			await gear()
			_verify(dash._opener.opening <= .01, "garage fully shut")
		"plant":
			await glove_box()
			await turn(dash.dashboard.vent, 1.32, "vent direction")
			await _wipers(dash._wipers.LOW)
		"moes":
			if not dash.headlights_on:
				await press(dash.headlight_button, "headlight switch", true)
			_verify(dash.headlights_on, "headlights lit")
			await radio(1)
			await _wipers(dash._wipers.LOW)
		"school":
			await _wipers(dash._wipers.AUTO)
			if play._app.weather.mode == "flurries":
				_verify(not dash.wipers_on, "automatic wipers wait through flurries")
			await radio(2)
		"row-03":
			await turn(car._key, car.KEY_WAY, "last start")
			await _wipers(dash._wipers.LOW)
			await press(dash.washer_button, "wash windscreen", true)
	await _ahead()
	return _errors == 0


func parked(key: String) -> bool:
	_eye = head.global_position
	await press(signals.button, "hazards on")
	_verify(signals.active, "both flashers")
	if dash._wipers.mode != dash._wipers.OFF:
		await _wipers(dash._wipers.OFF)
	if dash.radio.station >= 0:
		await turn(dash.radio.volume, 0., "radio off")
	if key == "kwik":
		await press(dash.horn_button, "short hello", false, 3)
	if key == "row-03":
		if dash.headlights_on:
			await press(dash.headlight_button, "headlights off", true)
		await turn(car._key, 0., "key off")
	await _ahead()
	return _errors == 0
