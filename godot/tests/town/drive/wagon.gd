# The wagon stands in the garage, behind a shut door and the sedan. Out of there by trigger and by key, in again, and what
# the door does over a car. Then the button on the visor, the way home, and Tidy.
# --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/drive/wagon.gd
# HZ=180 before it: the same with 180 steps a second. PART=_tidy: only what is called so.
extends "res://tests/town/drive/trip.gd"

const KERB_AT := Vector2(26, 15)
const DOORWAY := 3.61          # metres z of the garage door
const DEEP := .55              # and of the wagon when it stands so far in that its liftgate is free of the door

var opener: Node
var moves := 0                 # how often the garage door has said that it moved


func run(the_app: Node) -> void:
	if OS.get_environment("HZ"):
		Engine.physics_ticks_per_second = int(OS.get_environment("HZ"))
	await _ready_all(the_app)
	opener = wagon._one._opener
	opener.moved.connect(func() -> void: moves += 1)
	if OS.get_environment("PART"):
		for one in OS.get_environment("PART").split(","):
			await call(one)
		await _done()
		return
	await _by_trigger()
	await _by_key()
	await _says_so()
	await _over_a_car()
	await _no_power()
	await _visor()
	await _places_taken()
	await _comes_along()
	await _ten_places()
	await _tidy_in_doorway()
	await _tidy_others()
	await _hose()
	await _done()


func _wait(seconds: float) -> void:
	await _frames(ceili(seconds * 72))


# Everything at home, the door shut, you outside.
func _morning() -> void:
	player.spawn(app.destinations.home, 0)
	await _frames(4)
	for car: Node3D in [sedan, wagon, app.car]:
		_go_home(car)
	opener.tidy()
	await _frames(6)


func _at_kerb(x: float) -> bool:
	var at := sedan.global_position
	return sedan.away and Vector2(at.x - x, at.z - KERB_AT.y).length() < .01 and absf(at.y - land.G - land.ground(at.x, at.z)) < .03 \
			and (-sedan.global_basis.z).x > .999


# Sit, pull: the sedan is gone, the door goes up, the card says what to do. Pull again, and out onto the street, the nose to
# the west or to the east.
func _by_trigger() -> void:
	for west: float in [1.0, -1.0]:
		await _out_by_trigger(west)


func _out_by_trigger(west: float) -> void:
	var how := "by trigger, the nose %s" % ("west" if west > 0 else "east")
	await _beside(wagon)
	await _in(wagon)
	_check(_at_kerb(KERB_AT.x), "%s: the sedan stands at our kerb, at %s" % [how, sedan.global_position])
	var from := wagon.global_position
	await _hold(wagon, [right, left])
	_press_pedals(1.0)
	var said := false
	for i in 72 * 3:
		await _frames(1)
		if opener.heading > 0:
			break
	_check(opener.heading == 1 and wagon.gear == -1 and wagon.state == wagon.READY, "%s: the engine runs, the lever is at R, the door goes up" % how)
	var began := Engine.get_physics_frames()
	for i in 72 * 10:
		await _frames(1)
		said = said or wagon._line == wagon._lines[&"garage"]
		if opener.heading == 0:
			break
	var took := float(Engine.get_physics_frames() - began) / Engine.physics_ticks_per_second
	await _wait(1)
	_check(said and opener.opening == 1.0 and took < 8.3 and wagon._line == wagon._lines[&"ready"] and wagon.global_position == from,
			"%s: up after %.1f s. The card said so, and says now that it is ready. The trigger is still held, and the wagon stands" % [how, took])
	_press_pedals(0.0)
	await _frames(6)
	_met = 0
	_was = 0.0
	meter_start()
	await _back(west)
	_check(_met == 0 and absf(wagon.global_position.z - land.zs[2]) < HALF_ROAD, "%s: the second pull, and out, at %s, the nose %.0f degrees west, met something %d times" % [how, wagon.global_position, rad_to_deg(wagon.global_rotation.y), _met])
	await _change_gear()
	var at := Vector2(wagon.global_position.x, wagon.global_position.z)
	var street: float = land.zs[2]
	var goal := Vector2(-20, street - LANE) if west > 0 else Vector2(50, street + LANE)
	await _follow(wagon, _way([at, Vector2(4, street + LANE), Vector2(-6, street - LANE), goal], [3, 3]) if west > 0 else _way([at, Vector2(at.x + 8, street + LANE), goal], [3]))
	var over := meter_stop(_limits(wagon))
	_check(over.is_empty() and _met == 0 and Vector2(wagon.global_position.x, wagon.global_position.z).distance_to(goal) < 3, "%s: and along the street, to %s %s" % [how, wagon.global_position, over])
	await _leave_wheel()
	await _out()
	await _morning()


# Backwards out of the garage and round into the street, as _back_out does it.
func _back(west: float) -> void:
	for i in Engine.physics_ticks_per_second * 25:
		if absf(wagon.global_rotation.y) > deg_to_rad(84):
			break
		_ask(wagon, west if _rear(wagon).y > 13.6 else 0.0, 0.0 if wagon.speed < -2.0 else -1.0)
		await get_tree().physics_frame
	await _nothing(wagon)


# S, held from the seat to the street: one go. Then in again, nose first, the door down behind you, and the liftgate opens.
func _by_key() -> void:
	_by_keys = true
	await _beside(wagon)
	await _in(wagon)
	var from := wagon.global_position
	_met = 0
	_was = 0.0
	_key(KEY_S, true)
	var early := false
	for i in 72 * 14:
		await _frames(1)
		early = early or wagon.global_position != from and opener.opening < 1.0
		if wagon.global_position.z > 9.0:
			break
	_check(not early and wagon.global_position.z > 9.0 and _met == 0 and wagon.gear == -1, "S held from the start: the door goes up, and then the wagon drives out, at %s" % wagon.global_position)
	await _back(1.0)
	_check(_met == 0 and absf(wagon.global_position.z - land.zs[2]) < HALF_ROAD, "and into the street, at %s" % wagon.global_position)
	var street: float = land.zs[2]
	_stand_at(wagon, Vector3(52, 0, street - LANE), PI / 2)
	_was = 0.0
	await _frames(4)
	await _follow(wagon, _way([Vector2(52, street - LANE), Vector2(44, street - LANE), Vector2(36, street + .4), Vector2(wagon.home.origin.x, street + .4), Vector2(wagon.home.origin.x, DEEP - 1.49)], [3, 3, INTO_DRIVE]))
	_by_keys = false
	var at := wagon.global_position
	_check(_met == 0 and at.z < 1.6 and absf(at.x - wagon.home.origin.x) < .3 and wagon.away, "in again, at %s" % at)
	var gate: Hinge = wagon._one._gate
	for deep: float in [wagon.home.origin.z, DEEP]:
		_stand_at(wagon, Vector3(wagon.home.origin.x, 0, deep), 0)
		await _press(wagon._one.garage_button)
		await _wait(8.6)
		var free: bool = gate.allowed.call(right)
		_check(opener.shut() and free == (deep == DEEP), "%.2f m in: the door is down, and the liftgate %s" % [deep, "opens" if free else "waits for the door"])
		if free:
			gate.set_angle(gate.high)
			var door: AABB = opener.door_box()
			var swings: AABB = gate.body.global_transform * gate._box
			for k in 21:
				gate.set_angle(gate.high * k / 20.0)
				swings = swings.merge(gate.body.global_transform * gate._box)
			_check(not swings.intersects(door), "and it swings %.3f m clear of it" % (door.position.z - swings.end.z))
			gate.set_angle(0)
		opener.press()
		await _wait(8.6)
	await _out()
	await _morning()


# `moved`: once for a start, once for an end, once for a stop on the way, once when somebody puts it.
func _says_so() -> void:
	var counts := []
	moves = 0
	opener.press()
	await _frames(3)
	counts.append(moves)
	await _wait(3)
	opener.press()
	await _frames(3)
	counts.append(moves)
	opener.press()
	await _frames(3)
	counts.append(moves)
	await _wait(6)
	counts.append(moves)
	_check(counts == [1, 2, 3, 4] and opener.shut(), "the door says that it moved: at the start, at a stop, down again, at the end: %s" % [counts])
	moves = 0
	opener.opening = .5
	opener._place()
	_check(moves == 1, "put half open it says so once (%d)" % moves)
	opener.tidy()
	_check(moves == 2 and opener.shut(), "and tidied once (%d)" % moves)


# It comes down on a car half under it: it stops above it, and goes up again. The sedan has its hood up, higher than its roof.
func _over_a_car() -> void:
	for car: Node3D in [wagon, sedan, app.car]:
		player.spawn(app.destinations.home, 0)
		opener.opening = 1.0
		opener._place()
		_stand_at(car, Vector3(13.6, 0, DOORWAY + (1.65 if car == sedan else .3)), 0)
		await _frames(4)
		if car == sedan:
			sedan._hood.set_angle(sedan._hood.high)
			await _frames(4)
		var roof := _roof(car)
		moves = 0
		opener.press()
		var least := INF
		var lowest := 1.0
		var fastest := 0.0
		var was: float = opener.door_box().position.y
		var pace := 0.0
		for i in Engine.physics_ticks_per_second * 17:
			await get_tree().physics_frame
			var foot: float = opener.door_box().position.y
			least = minf(least, foot - roof)
			lowest = minf(lowest, opener.opening)
			var goes := (foot - was) * Engine.physics_ticks_per_second
			if i > 2:
				fastest = maxf(fastest, absf(goes - pace) * Engine.physics_ticks_per_second)
			pace = goes
			was = foot
			if opener.heading == 0:
				break
		_check(least > .02 and least < .4 and opener.opening == 1.0 and moves == 3, "down on the %s: it turns round %.3f m over its roof, %.0f%% open, and goes up (%d times it said so, changed its pace by %.1f m/s2 at most)" % [_title(car), least, lowest * 100, moves, fastest])
		await _morning()
	# Tidy leaves it up over a car that nobody can move.
	_stand_at(wagon, Vector3(13.6, 0, DOORWAY), 0)
	opener.tidy()
	_check(opener.opening == 1.0, "and tidied by itself it does not shut on a car")
	await _morning()


# The highest that you see of it.
func _roof(car: Node3D) -> float:
	var high := -INF
	var of: Node3D = car if car == app.car else car.prop
	for part: MeshInstance3D in of.find_children("*", "MeshInstance3D", true, false) + ([of] if of is MeshInstance3D else []):
		if part.is_visible_in_tree() and part.mesh and part.global_position.distance_to(car.global_position) < 4.0:
			high = maxf(high, (part.global_transform * part.mesh.get_aabb()).end.y)
	return high


# The street has no current: the door stays, twice a tick, and X lets you out.
func _no_power() -> void:
	await _beside(wagon)
	await _in(wagon)
	app.house.set_mains(false)
	await _hold(wagon, [right, left])
	Haptics.clear_recorded()
	_press_pedals(1.0)
	await _wait(1)
	await _wait(1)
	_check(opener.shut() and opener.heading == 0 and wagon.speed == 0 and wagon._line == wagon._lines[&"power"], "no power: the door stays shut, and the card says so")
	_press_pedals(0.0)
	await _frames(20)
	for what in 2:                           # by trigger, and by the button on the visor
		Haptics.clear_recorded()
		Haptics.recording = true
		if what == 0:
			_press_pedals(1.0)
			await _frames(20)
			_press_pedals(0.0)
		else:
			await _leave_wheel()
			Haptics.clear_recorded()
			wagon._one.garage_button.press(right)
		await _frames(20)
		Haptics.recording = false
		var ticks := Haptics.recorded.filter(func(p: Dictionary) -> bool: return p.hand == right and p.frequency == 195.0).size()
		_check(ticks == 2 and opener.shut() and _lamp() == "red", "no power, %s: %d ticks, and the lamp is red" % [["the trigger", "the button"][what], ticks])
	await _out()
	# It goes off while the door is on its way.
	app.house.set_mains(true)
	await _beside(wagon)
	await _in(wagon)
	_by_keys = true
	_key(KEY_S, true)
	await _wait(3)
	var part_way: float = opener.opening
	app.house.set_mains(false)
	await _wait(1)
	_check(part_way > .1 and opener.heading == 0 and absf(opener.opening - part_way) < .02 and wagon.speed == 0, "the power goes off while it moves: it stops %.0f%% open, and the wagon stands" % (opener.opening * 100))
	app.house.set_mains(true)
	_key(KEY_S, false)
	await _frames(6)
	_key(KEY_S, true)
	await _wait(8)
	_check(opener.opening == 1.0 and wagon.global_position.z > 1.5, "it is on again, S again: up, and out, at %s" % wagon.global_position)
	await _nothing(wagon)
	_by_keys = false
	await _out()
	await _morning()


func _lamp() -> String:
	var lamps: Array = wagon._one.dashboard._door_lamps
	return "red" if lamps[0].visible and not lamps[1].visible else "green" if lamps[1].visible and not lamps[0].visible else "?"


# The button on the visor, in both cars. From its rest on the rim a hand gets there, and the wheel stays.
func _visor() -> void:
	var bulb: Node = wagon._one._bulb
	for car: Node3D in [wagon, sedan]:
		var title := _title(car)
		var button: PushButton = car._one.garage_button
		await _morning()
		app.house.set_time_of_day("23")
		bulb.set_lights(false)
		await _beside(car, 1.75)
		await _in(car)
		await _rest_hand(car, left)
		var tip := left.global_position - Hands.fingertip(left)
		var before: Vector3 = button._out_at() - button._into * (button._face + .05)
		var presses: int = opener.presses
		await _go(left, before + tip)
		tip = left.global_position - Hands.fingertip(left)      # by now the finger points
		await _go(left, before + tip)
		await _go(left, before + button._into * (.05 + button.travel + .004) + tip, 8)
		await _go(left, before + tip, 8)
		_check(opener.presses == presses + 1 and opener.heading == 1 and app.grabber.held(left) == null and absf(rad_to_deg(car.wheel.angle)) < 3.0, "%s: from the rim to the visor, one press, and the door goes up. The wheel turned %.2f degrees" % [title, rad_to_deg(car.wheel.angle)])
		_check(bulb.on and _lamp() == "green", "%s: after dusk the lamp in the garage comes on, and the button's own is green" % title)
		left.position = Vector3(-.29, .94, -.1)
		await _wait(8.6)
		_check(opener.opening == 1.0 and _lamp() == "red", "%s: up, it is red again" % title)
		for far: Array in [[24.0, 1], [27.0, 0]]:
			_stand_at(car, Vector3(opener.closed_center().x + sqrt(far[0] ** 2 - (land.zs[2] - DOORWAY) ** 2), 0, land.zs[2]), -PI / 2)
			await _wait(1)
			var stood: float = opener.opening
			await _press(button)
			await _wait(8.6)
			var down: float = opener.opening
			await _press(button)
			await _wait(8.6)
			_check(stood == 1.0 and opener.opening == 1.0 and down == (0.0 if far[1] else 1.0), "%s: %.1f m away the door %s" % [title, car.prop.global_position.distance_to(opener.closed_center()), "comes down, and goes up" if far[1] else "does not hear it"])
		await _out()
	app.house.set_time_of_day("day")
	await _morning()


# Something stands at the kerb already: 6 m on, and with four places taken the sedan stays.
func _places_taken() -> void:
	var blocks: Array[StaticBody3D] = []
	for taken in 5:
		await _beside(wagon)
		await _in(wagon)
		_check(_at_kerb(KERB_AT.x + 6 * taken) and not sedan._blocked(sedan.global_transform) if taken < 4 else not sedan.away, "%d places taken: the sedan stands at %s" % [taken, sedan.global_position])
		await _out()
		await _morning()
		var block := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(1, 1, 1)
		block.add_child(shape)
		app.add_child(block)
		block.global_position = Vector3(KERB_AT.x + 6 * taken, .4, KERB_AT.y)
		blocks.append(block)
		await _frames(3)
	for block in blocks:
		block.queue_free()
	await _frames(3)


# What lies in the sedan goes with it, and a door that stood open is shut.
func _comes_along() -> void:
	var broom := _find("broom")
	await _lay(broom, sedan.prop.global_transform * Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, .53, 1.9)))
	var lies: Transform3D = sedan.prop.global_transform.affine_inverse() * broom.body.global_transform
	sedan._one.doors[0].set_angle(deg_to_rad(50))
	await _beside(wagon)
	await _in(wagon)
	var off: float = (sedan.prop.global_transform.affine_inverse() * broom.body.global_transform).origin.distance_to(lies.origin)
	_check(_at_kerb(KERB_AT.x) and off < .002 and sedan.cargo.riders.is_empty() and absf(sedan._one.doors[0].angle()) < .001, "the broom in the trunk has come along, %.4f m from where it lay, and the open door is shut" % off)
	await _out()
	broom.tidy()
	await _morning()


# B held, from ten places: the wagon at home and you in it, whether the sedan stands on the drive or not.
func _ten_places() -> void:
	await _beside(wagon)
	await _in(wagon)
	var b := func(seconds: float) -> void:
		await _control(right, "by_button", true)
		await _wait(seconds)
		await _control(right, "by_button", false)
		await _wait(.9)
	var good := 0
	var places := [Vector3(26, 0, 19), Vector3(-20, 0, 15.2), Vector3(100, 0, 96.8), Vector3(-160, 0, 40), Vector3(60.3, 0, 150),
			Vector3(136, 0, -100), Vector3(13.4, 0, 9), Vector3(13.42, 0, 3), Vector3(-100, 0, 254.8), Vector3(218, 0, 100)]
	for i in places.size():
		if i == 5:
			sedan.go_home()                  # behind it now
		_stand_at(wagon, places[i], TAU * i / 10)
		await _frames(4)
		await b.call(1.2)
		var ok: bool = wagon.prop.global_transform.is_equal_approx(wagon.home) and driver.car == wagon and player.seated and player.head.global_position.distance_to(wagon.eye_point()) < WITHIN and Player.carried_speed() == Vector3.ZERO
		good += int(ok)
		if not ok:
			print("  not from ", places[i], ": ", wagon.prop.global_position)
	_check(good == 10, "B held, from %d of ten places: the wagon is at home, and you in it" % good)
	_stand_at(wagon, places[0], 0)
	await b.call(.6)
	_check(wagon.away, "B let go after .6 s does nothing")
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	block.add_child(shape)
	app.add_child(block)
	block.global_position = wagon.home.origin + Vector3.UP
	await _frames(3)
	Haptics.clear_recorded()
	Haptics.recording = true
	await b.call(1.2)
	Haptics.recording = false
	var ticks := Haptics.recorded.filter(func(p: Dictionary) -> bool: return p.hand == right and p.frequency == 195.0).size()
	_check(wagon.away and ticks == 2 and driver.car == wagon, "something stands in its place: it stays, and ticks twice (%d)" % ticks)
	block.queue_free()
	await _out()
	await _morning()


func _home_exactly(car: Node3D) -> bool:
	var stands: Transform3D = car.prop.global_transform if car != app.car else car.global_transform
	var home: Transform3D = car.home if car != app.car else car._start
	return stands.origin.distance_to(home.origin) < .001 and stands.basis.is_equal_approx(home.basis)


# What your body touches where it stands.
func _touches() -> Array:
	var space := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = .2
	body.height = 1.6
	space.shape = body
	space.transform = Transform3D(Basis(), player.body.global_position + Vector3.UP * .9)
	space.collision_mask = Layers.WORLD | Layers.FURNITURE | Layers.DOORS
	return player.get_world_3d().direct_space_state.intersect_shape(space).map(func(hit: Dictionary) -> String: return hit.collider.name)


# Tidy while you sit in the wagon, half through the garage door.
func _tidy_in_doorway() -> void:
	await _beside(wagon)
	await _in(wagon)
	opener.opening = 1.0
	opener._place()
	_stand_at(wagon, Vector3(13.6, 0, DOORWAY + .2), 0)
	await _frames(6)
	app._show_menu(true)
	await _frames(6)
	var hung: Transform3D = player.head.global_transform.affine_inverse() * app.menu.global_transform
	app.panel.tidy.emit()
	_check(_home_exactly(sedan) and _home_exactly(wagon) and _home_exactly(app.car) and opener.shut(), "Tidy in the doorway: all three cars at home, and the door shut")
	await _frames(20)
	var feet := player.body.global_position
	var beside := wagon.to_local(feet)
	_check(driver.car == null and not player.seated and player.body.enabled and absf(absf(beside.x) - 1.49) < .02 and absf(beside.z) < .7 and _touches().is_empty(), "you stand beside it, at %s, and touch %s" % [feet, _touches()])
	var panel: Transform3D = player.head.global_transform.affine_inverse() * app.menu.global_transform
	_check(panel.origin.distance_to(hung.origin) < .02 and _home_exactly(wagon), "the panel hangs before you as it did, %.4f m off" % panel.origin.distance_to(hung.origin))
	app._show_menu(false)
	await _morning()


# Tidy with the red car in the doorway, and with somebody on foot where a car stands at home.
func _tidy_others() -> void:
	_stand_at(sedan, Vector3(26, 0, 15), -PI / 2)
	_stand_at(app.car, Vector3(13.6, 0, DOORWAY), 0)
	player.spawn(Vector3(13.25, -.14, 7.4), 0)
	await _frames(10)
	app.tidy()
	await _frames(20)
	var feet := player.body.global_position
	_check(_home_exactly(sedan) and _home_exactly(wagon) and _home_exactly(app.car) and opener.shut(), "the red car in the doorway, and Tidy: all at home, the door shut")
	_check(Vector2(feet.x - app.house.spawn_at.x, feet.z - app.house.spawn_at.z).length() < .05 and _touches().is_empty(), "you stood in the sedan's place, and stand at the front door now, at %s, touching %s" % [feet, _touches()])
	# At the wheel of the red one, in the sedan's place.
	_stand_at(sedan, Vector3(26, 0, 15), -PI / 2)
	_stand_at(app.car, Vector3(13.25, 0, 7.6), 0)
	await _beside(app.car)
	await _in(app.car)
	app.tidy()
	await _frames(20)
	_check(_home_exactly(sedan) and _home_exactly(app.car) and not app.car.driving and not app.get_meta("town_driving") and player.body.enabled and _touches().is_empty(), "at the wheel of the red car in the sedan's place, and Tidy: both at home, you at %s, touching %s" % [player.body.global_position, _touches()])
	# Far off in the street it is nobody's business.
	_stand_at(app.car, Vector3(60, 0, land.zs[2] + LANE), -PI / 2)
	var stood: Transform3D = app.car.global_transform
	app.tidy()
	await _frames(4)
	_check(app.car.global_transform == stood, "the red car in the street stays there")
	await _morning()


# The hose lies round the wagon where it stands, not where it stood in the morning.
func _hose() -> void:
	var hose: Node
	for b: Node in app.house.behaviours:
		if "_car_box" in b:
			hose = b
	var at_home: AABB = hose._car_box
	_stand_at(wagon, Vector3(13.42, 0, 9), 0)
	hose._update_car()
	var moved: AABB = hose._car_box
	_check(absf(moved.position.z - at_home.position.z - 8.06) < .1 and hose._supports[hose._car_index] == moved, "the wagon outside: the hose goes round it there, %.2f m on" % (moved.position.z - at_home.position.z))
	await _morning()
	hose._update_car()
	_check(hose._car_box.is_equal_approx(at_home), "and at home again round its old place")