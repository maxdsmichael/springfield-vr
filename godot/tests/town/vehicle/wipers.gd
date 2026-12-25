# --headless --xr-mode off --fixed-fps 72 --script res://tests/town/vehicle/wipers.gd -- --pc-detail
# Real family dashboard, grabber, motor and glass on a stand, without a town.
extends SceneTree

# Listen at the other end of the motor, where the snow receives each strip of glass.
class Trail extends "res://lib/climate/car_shell.gd":
	var travel := 0.0
	var position := 0.0

	func wipe(start: float, finish: float) -> void:
		travel += absf(finish - start)
		position = finish


class Stand extends Node3D:
	enum {PARKED, READY}
	var state := PARKED
	var open := true
	var driven := true
	var wheel := {"others": []}
	var _one: Node
	var grabber: Node
	var house: Node = self
	var behaviours := []
	var shots := 0
	var strokes := 0

	func say(sound: String, _loud: float, _pitch: float) -> void:
		if sound in ["car_wiper_wet_out", "car_wiper_dry_out"]:
			strokes += 1

	func pump(_hand: XRController3D) -> float:
		shots += 1
		return .25

var checks := 0
var errors := 0
var grip := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(what)


func _frames(n := 3) -> void:
	for i in n:
		await process_frame


func _advance(one: Node, seconds: float) -> void:
	for i in roundi(72.0 * seconds):
		if one.is_processing():
			one._process(1.0/72.0)
		if one.wash.is_processing():
			one.wash._process(1.0/72.0)


func _exercise(sedan: bool) -> void:
	var stand := Stand.new()
	root.add_child(stand)
	stand.set_meta("town", true)
	stand.transform = Transform3D(Basis(Vector3.UP, .74), Vector3(7, -.34, 15))
	var one = load("res://behaviours/marges_car.gd").new()
	stand.add_child(one)
	one.app = stand
	one.car = stand
	one.sedan = sedan
	one.frame = MeshInstance3D.new()
	one.add_child(one.frame)
	one.dashboard = one.Dashboard.new(sedan)
	one.dashboard.build(one.frame)
	for node in [one.radio.programme, one.radio.hiss, one.radio._hush]:
		one.radio.add_child(node)
	one.add_child(one.radio)
	one.radio.set_process(false)
	var wash: Node = one.wash
	one.add_child(wash)
	wash.set_process(false)
	wash._car = one.frame
	wash.roams = true
	var coat = wash.Coat.new()
	coat.mesh = one.frame
	coat.sections = 5
	var glass: ShaderMaterial = wash._washable(coat, load("res://lib/pc_stuff.gd").version(wash.GLASS_PAINT) if sedan else wash.GLASS_PAINT)
	var uniforms := glass.shader.get_shader_uniform_list()
	_check(uniforms.any(func(item: Dictionary) -> bool: return item.name == "stroke_clock"), "glass shader accepts stroke timing")
	_check(glass.get_shader_parameter("blades") == wash.BLADES and glass.get_shader_parameter("arc") == wash.ARC, "motor and shader share the sweep")
	one.washer_tank = stand
	one._build_washers()
	var motor = load("res://town/vehicle/wiper_switch.gd").new()
	one._wipers = motor
	var knob = motor.install(one)
	one.wiper_switch = knob
	var home: Transform3D = one._blades[0].transform
	_check(knob.part in stand.wheel.others and knob.ticks == 3 and knob.angle == knob.low, "four positions within a hand's reach")
	_check(one._blades[0].get_aabb().end.x > .589, "long blade")
	one._blade_angle(wash.ARC.y)
	for i in 2:
		var pose: Transform3D = one._blades[i].transform
		var tip := pose * Vector3(wash.BLADES.w,-.010,0)
		var up := Vector2(tip.y - .846, tip.z + 1.009).dot(Vector2(.657,.754))
		var angle: float = atan2(up, wash.BLADES[i] - tip.x) - wash.ARC.x
		_check(absf(angle - wash.ARC.y) < .001 and up > .565 and up < .606, "tip reaches upper glass and matches cleared edge")
		_check(absf(tip.x) < .778 - .208 * up, "tip clears pillar")
	one._blade_angle(0.0)
	var player = load("res://player.gd").new()
	var hand := XRController3D.new()
	stand.add_child(hand)
	player.right = hand
	player.left = XRController3D.new()
	stand.add_child(player.left)
	player.head = XRCamera3D.new()
	stand.add_child(player.head)
	var grabber = load("res://lib/interact/grabber.gd").new()
	stand.add_child(grabber)
	grabber.hands.append(hand)
	player.grabber = grabber
	var travel = load("res://town/travel/travel.gd").new()
	travel._player = player
	travel._keyboard = travel.Keyboard.new()
	travel._build_pointer()
	travel._driving = true
	grabber.squeeze = func(_c: XRController3D, _threshold: float) -> bool: return grip or travel._grab
	one._mode = "blizzard"
	one.look_out()
	await _frames()
	var space := stand.get_world_3d().direct_space_state
	player.head.global_position = stand.to_global(one.DRIVER_EYE_LOCAL)
	player.head.look_at(knob.part.global_position)
	travel._pick = true
	travel._desktop(space)
	await _frames()
	_check(grabber.held(hand) == knob, "desktop click picks WIPERS")
	travel._wrist = .45
	travel._desktop(space)
	await _frames()
	travel._grab = false
	await _frames()
	travel._desktop(space)
	_check(motor.mode == motor.AUTO and is_equal_approx(knob.angle, -.5 * motor.PITCH), "one wheel notch selects AUTO")
	_check(not one.wipers_on and not one.is_processing(), "ignition off")
	stand.state = stand.READY
	# In the game the cabin's air works out how cold the screen is to the snow that lands on it
	# (lib/climate/cabin.gd, tested in demister.gd). This stand has no cabin, so the test says it.
	wash.screen_cold(1.0)
	one._mode = "flurries"
	one.look_out()
	_advance(one, 13.)
	_check(not one.wipers_on and not wash.is_processing() and wash._winter.x > .2, "flurries settle without starting AUTO")
	one._mode = "snow"
	one.look_out()
	_check(motor.running == motor.LOW and is_equal_approx(wash._timing.x, motor.SLOW), "steady snow starts the slow sweep")
	_advance(one, .7)
	_check(stand.shots == 0 and wash._wash_water == 0.0 and wash._blade > 1.7, "slow sweep uses no fluid")
	one._mode = "blizzard"
	one.look_out()
	_check(is_equal_approx(wash._timing.x, motor.SLOW), "finish the current stroke before speeding up")
	_advance(one, 1.0)
	_check(motor.running == motor.HIGH and is_equal_approx(wash._timing.x, motor.FAST) and is_equal_approx(wash._timing.w, motor.SLOW), "fast sweep retains the previous trail")
	var worst := 0.0
	for fps: float in [36.,72.]:
		for i in int(fps * 3):
			one._process(1.0/fps)
			wash._process(1.0/fps)
			var clock: Vector4 = glass.get_shader_parameter("stroke_clock")
			var motion: Vector4 = glass.get_shader_parameter("washer_motion")
			var expected: float = wash.ARC.y * (.5 - .5 * cos(TAU * motion.x / clock.x))
			worst = maxf(worst, absf(motion.y - expected) * wash.BLADES.w)
	_check(worst < .0001, "visual sweep and blade tip agree at 36 and 72 fps, maximum %.3f mm" % [worst*1000])
	_check(wash._winter.x > .9 and wash._winter.y < .1, "powder builds on cold glass")
	one.dashboard.mode.turn_to(one.dashboard.mode.high)   # direct the hot air at the glass
	one.dashboard.heat.turn_to(one.dashboard.heat.high)
	one.look_out()
	wash.screen_cold(.08)   # and the glass is warm: nearly all that lands on it melts
	_advance(one, 2.0)
	_check(wash._winter.x > .2 and wash._winter.x < .6 and wash._winter.y > .3, "hot air melts snow into water")
	_advance(one, 4.0)
	_check(wash._winter.x < .1 and wash._winter.y > .75, "new flakes melt on warm glass")
	one.washer_button.press(null)
	one.washer_button.press(null)
	_check(stand.shots == 0, "WASH waits for the return")
	_advance(one, 1.)
	_check(stand.shots == 1 and wash._timing.y == 2 and wash._dose == .25, "one dose for both sweeps")
	_advance(one, 2.6)
	_check(stand.shots == 1 and motor.mode == motor.AUTO and is_equal_approx(wash._timing.x, motor.FAST), "WASH resumes the chosen setting")
	stand.open = false
	one.look_out()
	_advance(one, 2.0)
	_check(not one.wipers_on and home.is_equal_approx(one._blades[0].transform), "AUTO parks under cover")
	one._mode = "clear"
	one.look_out()
	_advance(one, 18.0)
	_check(not wash.is_processing() and not one.is_processing() and wash._winter == Vector2.ZERO, "water drains and dry glass sleeps")
	for choice: int in [motor.LOW, motor.HIGH, motor.OFF]:
		var start: Basis = motor.global_basis
		hand.global_transform = Transform3D(start, knob.part.global_position + start.z * .041)
		grip = true
		await _frames()
		_check(grabber.held(hand) == knob, "a hand takes the rim of the dial")
		var twist: float = (knob.low + choice * motor.PITCH - knob.angle) / knob.FOLLOW
		for i in 9:
			hand.global_basis = start * Basis(knob.axis, twist * (i + 1) / 9.0)
			await _frames(1)
		grip = false
		await _frames()
		_check(motor.mode == choice and motor.running == choice, "manual selection %d works even in a dry garage" % choice)
		var before := stand.strokes
		_advance(one, 5.)
		var count := stand.strokes - before
		_check(count in [[0], [], [3,4], [5,6]][choice], "%d sweeps with the switch on %d" % [count, choice])
	_check(not one.is_processing() and home.is_equal_approx(one._blades[0].transform), "OFF finishes the stroke and sleeps")
	stand.open = true
	one._mode = "storm"
	one.look_out()
	_advance(one, 5.)
	_check(not one.wipers_on and stand.shots == 1, "OFF stays selected in a storm")
	one._mode = "clear"
	one.look_out()
	_check(wash._winter.y > .5, "the rain stops before the glass dries")
	_advance(one, 10.)
	_check(not wash.is_processing() and wash._winter.y == 0.0, "residual rain drains away")
	var trail := Trail.new()
	one.shell = trail
	one.washer_button.press(null)
	_advance(one, 2.5)
	_check(is_equal_approx(trail.travel, 4.0 * wash.ARC.y) and is_zero_approx(trail.position), "WASH crosses every angle twice each way even between frames")
	one.shell = null
	_check(not one.wipers_on and wash._winter.y > .03 and stand.shots == 2, "WASH in OFF leaves moisture behind the parked blades")
	_advance(one, 4.)
	_check(not wash.is_processing() and wash._winter.y == 0.0, "washer film dries and sleeps")
	if sedan:
		stand.grabber = grabber
		stand._one = one
		stand.wheel.part = one.frame
		stand.set_meta("town_driver", {"desktop_grip": load("res://town/vehicle/desktop_grip.gd").new()})
		stand.set_meta("hazards", stand)
		var demo = load("res://tests/town/santa_play.gd").new()
		stand.add_child(demo)
		demo._car = stand
		demo._app = stand
		demo._head = player.head
		demo._left = hand
		demo._right = player.left
		grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return demo._down.get(c, false)
		var cabin = demo.Cabin.new(demo)
		cabin._eye = demo._head.global_position
		for choice: int in [motor.AUTO, motor.OFF, motor.LOW, motor.OFF]:
			await cabin._wipers(choice)
			_check(cabin._errors == 0 and motor.mode == choice, "longplay hand reaches position %d" % choice)
		_check(load("res://tests/town/drive/town.gd").can_instantiate(), "town drive script compiles")
	travel._keyboard.free()
	travel.free()
	player.free()
	stand.free()


func _run() -> void:
	var settings = load("res://settings.gd")
	settings.pc_detail = true
	await _exercise(true)
	await _exercise(false)
	print("WIPERS checks=", checks, " failures=", errors)
	quit(1 if errors else 0)
