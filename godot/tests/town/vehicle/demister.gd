# --headless --xr-mode off --fixed-fps 72 --script res://tests/town/vehicle/demister.gd
# Real wrist turns on the heater dials, and what they do to the family cars' glass, without a town.
# Nothing here sets a film on the glass. Each check is what the cabin's air (lib/climate/cabin.gd)
# leaves there in that weather, with the dials and the key as they are.
extends SceneTree

const Climate := preload("res://lib/climate/climate.gd")

class Ignition extends Node3D:
	enum {PARKED, WAKING, READY}
	var state := PARKED
	var open := true
	var driven := false
	var speed := 0.0
	var wheel := {"others": []}
	var grabber: Node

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


func _twist(hand: XRController3D, knob: Node, radians: float) -> void:
	var basis: Basis = knob.part.get_parent().global_basis
	hand.global_transform = Transform3D(basis, knob.part.global_position + basis.z*.031)
	grip = true
	for i in 3:
		await process_frame
	_check(knob.holder == hand, "wrist takes " + knob.part.name)
	for i in 8:
		hand.global_basis = basis * Basis(knob.axis, radians*(i+1)/8.0)
		await process_frame
	grip = false
	for i in 3:
		await process_frame
	_check(knob.holder == null, "released " + knob.part.name)


# Simulated seconds until `done` says so, or -1 if it never does within `limit`.
func _until(clock: Node, limit: float, done: Callable) -> float:
	var t := 0.0
	while t < limit:
		clock.advance(clock.STEP)
		t += clock.STEP
		if done.call():
			return t
	return -1.0


func _exercise(sedan: bool) -> void:
	var car := Ignition.new()
	root.add_child(car)
	car.set_meta("town", true)
	car.transform = Transform3D(Basis(Vector3.UP, .92), Vector3(7,.4,20))
	var hand := XRController3D.new()
	car.add_child(hand)
	car.grabber = load("res://lib/interact/grabber.gd").new()
	car.add_child(car.grabber)
	car.grabber.hands.append(hand)
	car.grabber.squeeze = func(_hand: XRController3D, _threshold: float) -> bool: return grip
	var one = load("res://behaviours/marges_car.gd").new()
	one.app = car
	one.car = car
	one.sedan = sedan
	one.prop = MeshInstance3D.new()
	car.add_child(one.prop)
	one.dashboard = one.Dashboard.new(sedan)
	var dash = one.dashboard
	dash.build(car)
	var wash: Node = one.wash
	car.add_child(wash)
	wash.set_process(false)
	# One pane of glass on the body, as the wash makes them.
	var coat = one.CarWash.Coat.new()
	coat.mesh = one.prop
	var glass := ShaderMaterial.new()
	glass.shader = wash.GLASS_PAINT
	coat.glass.append(glass)
	wash._coats[one.prop] = coat
	# The clock is not in the tree: this test moves the air on by hand.
	var clock := Climate.new()
	var sky: RefCounted = clock.sky
	one.climate = clock
	sky.aim("winter", "cloudy", 14.0, .5)
	one.shell = one.Shell.new()
	one.shell.fit(one, sky)
	one._connect_heater()
	var cabin: RefCounted = one.cabin
	var shell: RefCounted = one.shell
	var screen = cabin._screen
	var back = cabin._glass[1]
	_check(dash.mode.part in car.wheel.others, "the wheel yields to the selector")
	_check(glass.get_shader_parameter("rear_pane") == (cabin.SEDAN_BACK if sedan else cabin.WAGON_SIDES), "the paint knows where the back glass ends")
	clock.advance(3600.0)
	_check(not cabin.advance(clock.STEP), "A cold, shut, empty car comes to rest on a dry day")
	sky.aim("winter", "flurries", 20.4, .4)
	sky.settle()
	cabin.reset()
	_check(cabin.advance(clock.STEP) and shell.tops[shell.ROOF].snow > 0.0, "Snow falls on it, so it is not: the first flakes lie on the roof")

	# The dials are plain cable controls: they move and latch with the key off.
	await _twist(hand, dash.mode, .95)
	_check(dash.air_mode() == dash.DEFROST, "manual defrost latches without power")
	await _twist(hand, dash.mode, -.97)
	_check(dash.air_mode() == dash.FLOOR and is_zero_approx(dash.mode.angle), "partial wrist overrun settles into the floor stop")
	await _twist(hand, dash.mode, .42)
	_check(dash.air_mode() == dash.MIX and dash.screen_share() == .5 and is_equal_approx(dash.mode.angle, dash.MODE_STEP), "floor and screen split the flow")
	await _twist(hand, dash.mode, -.45)
	_check(dash.air_mode() == dash.FLOOR, "back to the floor")
	if not sedan:
		car.free()
		one.radio.programme.free()
		one.radio.hiss.free()
		one.radio._hush.free()
		one.radio.free()
		one.free()
		clock.free()
		return

	# A snowy evening, heater at its cool end, air to the feet: as the car stands in the morning.
	car.driven = true
	car.state = Ignition.READY
	car.speed = 10.0
	clock.advance(152.0)
	_check(cabin.mats > .04, "Snow came in on the driver's boots")
	_check(cabin.engine < 20.0 and cabin.supply < 0.0, "A cold engine has no heat to give")
	clock.advance(1400.0)
	_check(cabin.engine > 87.0, "The engine reaches its thermostat")
	_check(cabin.hidden() == 0.0 and back.rim.rime() == 0.0, "Street air through the fan keeps the glass clear in light snow")
	# Two calls on the way: out into the snow and in again, with the engine off meanwhile.
	for stop in 2:
		car.driven = false
		car.state = Ignition.PARKED
		car.speed = 0.0
		clock.advance(120.0)
		car.driven = true
		car.state = Ignition.READY
		car.speed = 10.0
		clock.advance(300.0)
	_check(cabin.mats > .12 and cabin.hidden() == 0.0, "More snow on the mats after each call, and the glass still clear")
	print("CABIN flurries: out %.1f  cabin %.1f  dew point %.1f  screen %.1f" % [sky.temp, cabin.air.temp, cabin.air.dew_point(), screen.middle.glass])

	# The blizzard arrives and nobody touches the heater.
	sky.aim("winter", "blizzard", 20.6, .96)
	var first := _until(clock, 1500.0, func() -> bool: return screen.rim.rime() >= .05)
	_check(first > 60.0 and first < 1200.0, "Frost comes with the cold, in minutes, not at once")
	clock.advance(1200.0 - first)
	_check(screen.rim.rime() > screen.middle.rime() and screen.middle.rime() > .01, "It starts at the rim of the screen")
	_check(shell.tops[shell.SCREEN].snow > .02 and shell.tops[shell.SCREEN].water == 0.0, "Snow lies on a screen that is below freezing")
	print("CABIN blizzard, heater untouched: on the screen %.2f kg/m2 of snow, %.1f cm; on the roof %.2f kg/m2; on the bonnet %.2f kg/m2 (engine %.0f degrees)" % [
			shell.tops[shell.SCREEN].snow, shell.tops[shell.SCREEN].bulk * 100.0, shell.tops[shell.ROOF].snow, shell.tops[shell.BONNET].snow, cabin.engine])
	print("CABIN blizzard, heater untouched: rim frost shows after %.0f s, %.2f of the screen hidden after 1200 s (out %.1f)" % [first, cabin.hidden(), sky.temp])

	# Hot air to wet feet: the mats steam and the cold glass takes it.
	var before: float = cabin.hidden()
	await _twist(hand, dash.heat, 2.2)
	_check(dash.heat.share() == 1.0, "heat to the red stop")
	clock.advance(300.0)
	print("CABIN hot air to wet feet for 300 s: screen hidden %.2f, was %.2f. Back glass rim %.2f" % [cabin.hidden(), before, back.rim.rime()])
	_check(cabin.hidden() > before + .1 and back.rim.rime() > .1, "Hot air sent to the feet steams up every pane")
	_check(screen.low.rime() > .2, "and does not heat the screen")

	# Defrost.
	await _twist(hand, dash.mode, .95)
	_check(dash.air_mode() == dash.DEFROST, "full defrost")
	var low := _until(clock, 600.0, func() -> bool: return screen.low.clear())
	_check(low > 0.0 and low < 120.0 and screen.rim.rime() > .2, "The screen clears from the slots up")
	var all := low + _until(clock, 900.0, func() -> bool: return cabin.hidden() == 0.0 and screen.rim.clear())
	_check(all > low and all < 600.0, "then all of it")
	_check(glass.get_shader_parameter("inside_low") == Vector2.ZERO and glass.get_shader_parameter("inside_film") == Vector4.ZERO, "The paint shows the clear screen")
	_check(back.rim.rime() > .1 and glass.get_shader_parameter("inside_rear").w > .1, "The back glass has no vent and stays frosted")
	# The car drives into the storm: several times what falls on the ground meets its screen. On cold
	# glass the dry flakes bounce off. On the warm glass they melt where they land, and there is more
	# of them than the heater can melt: slush lies over the slots until the blades take it.
	var low_top = shell.tops[shell.SCREEN_LOW]
	_check(low_top.temp > 0.0 and low_top.water > 0.0 and low_top.wet() > .1, "Snow melts where it lands on the warm glass")
	_check(shell.tops[shell.SCREEN].snow < .1 and shell.tops[shell.SCREEN].water == 0.0, "and bounces off the glass that is still cold")
	print("CABIN hot defrost in the blizzard at 36 km/h, no wipers: over the slots %.2f kg/m2 of slush on glass at %.0f degrees; higher up %.2f kg/m2 of dry snow on glass at %.0f degrees" % [
			low_top.snow + low_top.water, low_top.temp, shell.tops[shell.SCREEN].snow, shell.tops[shell.SCREEN].temp])
	one.wipers_on = true
	clock.advance(300.0)
	_check(shell.tops[shell.SCREEN].snow < .05, "The blades keep the screen clear of what lands on it")
	one.wipers_on = false
	print("CABIN hot defrost: lower screen clear after %.0f s, whole screen after %.0f s" % [low, all])

	# A scene that starts in the middle of a journey.
	cabin.reset()
	_check(glass.get_shader_parameter("inside_rear") == Vector4.ZERO and cabin.mats == 0.0, "Tidy leaves a dry, clear car")
	cabin.settle()
	_check(cabin.engine > 80.0 and cabin.hidden() == 0.0 and cabin.air.temp > 5.0, "A journey can begin warm")

	# The Christmas drive (tests/town/santa_heat.gd): flurries at night, a journey long under way, the heat
	# at its blue stop and the air to the floor. The blizzard arrives. Three seconds later the driver
	# turns the heat most of the way up. At four and a half he sends it to the screen. Fifteen seconds
	# in he turns it right up. Nothing tells the glass about any of this: it is what those turns do.
	var alone := -1.0
	var worst := 0.0
	for touched: bool in [false, true]:
		sky.aim("winter", "flurries", 20.4, .4)
		sky.settle()
		dash.heat.turn_to(dash.heat.low)
		dash.mode.turn_to(0.0)
		car.state = Ignition.READY
		car.driven = true
		car.speed = 10.0
		cabin.reset()
		cabin.settle()
		_check(dash.air_mode() == dash.FLOOR and cabin.hidden() == 0.0, "The drive starts with clear glass and the air at the floor")
		sky.aim("winter", "blizzard", 20.6, .96)
		if not touched:
			alone = _until(clock, 3600.0, func() -> bool: return screen.rim.rime() >= .05)
			continue
		for step in 95:   # nineteen seconds at the wall clock: to the end of the radio report
			var real: float = step * clock.TICK
			if real >= 3.0:
				dash.heat.turn_to(lerpf(dash.heat.low, dash.heat.high, .775 if real < 15.3 else 1.0))
			if real >= 4.5:
				dash.mode.turn_to(dash.mode.high)
			clock.advance(clock.STEP)
			worst = maxf(worst, cabin.hidden())
	print("CABIN the Christmas drive: left alone, frost shows at the rim of the screen %.0f s after the storm arrives (%.0f s at the wall clock). With the driver's three turns the screen loses at most %.2f of the view" % [alone, alone / clock.PACE, worst])
	_check(alone > 200.0, "Left alone the screen frosts, but not within the first ten seconds of the storm")
	_check(worst < .01 and dash.air_mode() == dash.DEFROST, "Heat sent to the screen ahead of the cold keeps it clear")

	# Does it fog up again? A blizzard at night, the screen cleared by hot air and kept clear, snow from two
	# calls on the mats. Then one thing changes. Each answer is what the cabin's air leaves on the glass.
	var again := {}
	for change: String in ["floor", "vents", "cold", "key off", "left"]:
		sky.aim("winter", "blizzard", 20.6, .96)
		sky.settle()
		dash.heat.turn_to(dash.heat.high)
		dash.mode.turn_to(dash.mode.high)
		car.state = Ignition.READY
		car.driven = true
		car.speed = 10.0
		cabin.reset()
		cabin.settle()
		for stop in 2:
			car.driven = false
			clock.advance(60.0)
			car.driven = true
			clock.advance(240.0)
		_check(cabin.hidden() == 0.0 and cabin.mats > .1 and dash.air_mode() == dash.DEFROST,
				"Hot air on the screen keeps it clear with wet mats, before " + change)
		match change:
			"floor":
				dash.mode.turn_to(0.0)
			"vents":
				dash.mode.turn_to(dash.mode.low)
			"cold":
				dash.heat.turn_to(dash.heat.low)
			"key off":
				car.state = Ignition.PARKED
				car.speed = 0.0
			"left":
				car.state = Ignition.PARKED
				car.speed = 0.0
				car.driven = false
		var first_film := _until(clock, 1200.0, func() -> bool: return cabin.hidden() >= .05)
		var at_first: float = cabin.hidden()
		if first_film > 0.0:
			clock.advance(1200.0 - first_film)
		again[change] = Vector3(first_film, cabin.hidden(), back.rim.rime())
		print("CABIN again, %s: %s. After 20 minutes %.2f of the screen is hidden, back glass rim %.2f, cabin %.1f, mats %.2f kg" % [
				change, ("the screen shows film after %.0f s (%.0f s at the wall clock)" % [first_film, first_film / clock.PACE]) if first_film > 0.0 else "the screen stays clear",
				cabin.hidden(), back.rim.rime(), cabin.air.temp, cabin.mats])
	_check(again.floor.x > 0.0, "Hot air taken off the screen and sent to wet feet: it fogs again")
	# The face vents blow warmed street air, which in a blizzard is very dry, and they leave the mats cold.
	_check(again.vents.x < 0.0 and again.vents.y == 0.0, "Hot air from the face vents steams nothing: the screen stays clear")
	_check(again.cold.x < 0.0, "Cold street air on the screen is dry: it stays clear, and the driver freezes")
	_check(again["key off"].x > 0.0 and again.left.y > 0.0, "With the key off the warm, damp cabin cools and frosts its glass, with the driver or without")

	# Key off, driver still in it: no fan, no heat, his breath stays.
	car.state = Ignition.PARKED
	car.speed = 0.0
	clock.advance(1200.0)
	_check(cabin.hidden() > .05 and screen.low.rime() > .05, "No heat with the key off: the driver's breath frosts the screen")
	_check(dash.air_mode() == dash.DEFROST and dash.heat.share() == 1.0, "whatever the dials say")

	# A wet spring morning: mist, not frost, and the same remedy.
	car.driven = false
	sky.aim("spring", "rain", 9.0, .78)
	sky.settle()
	cabin.reset()
	car.driven = true
	clock.advance(600.0)
	_check(screen.middle.mist() > .2 and screen.middle.rime() == 0.0, "A shut car fogs in the rain with someone in it")
	car.state = Ignition.READY
	var dry := _until(clock, 900.0, func() -> bool: return cabin.hidden() == 0.0)
	_check(dry > 0.0, "and the demister dries it")
	print("CABIN rain: mist gone %.0f s after the engine starts, from cold" % dry)

	# Summer: nothing to do, and it goes to sleep.
	car.driven = false
	car.state = Ignition.PARKED
	sky.aim("summer", "clear", 14.0, 0.0)
	sky.settle()
	cabin.reset()
	car.driven = true
	car.state = Ignition.READY
	car.speed = 10.0
	clock.advance(300.0)
	_check(cabin.hidden() == 0.0 and back.rim.mist() == 0.0, "Dry glass in summer")
	car.driven = false
	car.state = Ignition.PARKED
	car.speed = 0.0
	var rests := _until(clock, 8000.0, func() -> bool: return not cabin.advance(0.001))
	_check(rests > 0.0, "A parked car comes to rest")
	# Paint that is made later, for a body drawn again, wears what the air has left.
	cabin._screen.low.water = .01
	cabin.advance(.001)
	var later: ShaderMaterial = wash._washable(coat, wash.GLASS_PAINT)
	_check(later.get_shader_parameter("inside_low").x > .9 and later.get_shader_parameter("rear_pane") == cabin.SEDAN_BACK, "New paint wears the same film")
	car.free()
	one.radio.programme.free()
	one.radio.hiss.free()
	one.radio._hush.free()
	one.radio.free()
	one.free()
	clock.free()


func _run() -> void:
	await _exercise(true)
	await _exercise(false)
	print("DEMISTER checks=", checks, " failures=", errors)
	quit(1 if errors else 0)
