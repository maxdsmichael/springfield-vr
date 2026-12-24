# The first trip. On foot to the pink sedan, X, out of the drive backwards, to the tavern, out, to its door. And home.
# Once with one stick, once with keys only. Then what can go wrong at home: a shut garage, open doors, things in the
# trunk and in your hands, three cars beside each other, a chair that slid. All by fake controllers and keys.
# --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/drive/trip.gd
# HZ=180 before it: the same with 180 steps a second, as a headset on a PC has them.
extends "res://tests/town/drive/hands.gd"

const LANE := 1.76             # metres from the middle of a street
const HALF_ROAD := 3.5
const CORNER := 7.0            # metres: the radius of a corner,
const INTO_DRIVE := 5.6        # and of the one into the drive
const WITHIN := .01            # metres: your eye from the seat's
const PARKED := Vector2(13.25, 7.48)     # where the sedan stands at home, x and z
const ARMS := 3.2              # radians a second: arms turn a wheel no faster
const START := 74              # steps: the key turns and the engine catches
const KERB_UP := 4.0           # m/s2: how a kerb may lift your eye
const ON_RIM := .002           # metres: a seen hand from the middle of the rim

var sedan: Node3D
var wagon: Node3D
var driver: Node
var land: RefCounted
var _down := {}                # keys held
var _by_keys := false
var _met := 0                  # steps in which the car ran into something
var _was := 0.0                # its speed the step before
var _with: Array[XRController3D] = []    # hands that hold the wheel: _ask() drives with them,
var _round := {}               # each so far round the rim, radians,
var _outside := 0.0            # and the real one so far outside it, metres
var _off_rim := 0.0            # the worst seen hand


func run(the_app: Node) -> void:
	if OS.get_environment("HZ"):
		Engine.physics_ticks_per_second = int(OS.get_environment("HZ"))
	await _ready_all(the_app)
	await _trip(false)
	await _trip(true)
	await _trip(false, [right, left])
	for c: XRController3D in [right, left]:
		await _one_hand(c)
	await _fast_headsets()
	for car: Node3D in [sedan, wagon]:
		await _resting(car)
		await _hands_come_back(car)
		await _side_by_side(car)
		await _hands_outside(car)
		await _on_the_way(car)
	await _red_wheel()
	await _forgotten()
	await _short_pulls()
	await _tall_box()
	await _first_corner()
	for car: Node3D in [sedan, wagon]:
		await _wall_ahead(car)
	await _loaded_up()
	await _let_go()
	for car: Node3D in [sedan, wagon]:
		await _all_open(car)
	await _held_open()
	await _doors_and_sticks()
	await _three_cars()
	await _full_hand()
	await _slid()
	await _no_room()
	await _home_from_far()
	await _tidy_far()
	for car: Node3D in [sedan, app.car]:
		await _kerbs(car)
		await _steepest(car)
		await _menu_open(car)
		await _laid_down(car)
		await _out_at_speed(car)
		await _elsewhere(car)
		await _real_chair(car)
	await _page()
	for car: Node3D in [sedan, wagon, app.car]:
		await _gentle(car)
	await _cost()
	await _screen()
	await _done()


func _ready_all(the_app: Node) -> void:
	await _begin(the_app)
	await _trackers()
	driver = app.get_meta("town_driver")
	land = app.terrain
	for one: Node3D in app.family:
		if one._one.sedan:
			sedan = one
		else:
			wagon = one


# Pictures, 72 a second. With more steps than that it waits as long.
func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
		await get_tree().process_frame


# A pull is the change of speed over 6 steps of 72 a second. With more of them the way of your eye is read at 72 too.
func meter_stop(limits: Dictionary) -> Array:
	var hz := Engine.physics_ticks_per_second
	var eyes := _eyes
	var yaws := _yaws
	var cuts := _cuts
	if hz != 72:
		_eyes = PackedVector3Array()
		_yaws = PackedFloat32Array()
		_cuts = {}
		for i in maxi(int((eyes.size() - 1) * 72.0 / hz), 0):
			var at := i * hz / 72.0
			var k := int(at)
			_eyes.append(eyes[k].lerp(eyes[k + 1], at - k))
			_yaws.append(lerp_angle(yaws[k], yaws[k + 1], at - k))
		for k: int in cuts:
			_cuts[int(k * 72.0 / hz)] = true
			_cuts[int(k * 72.0 / hz) + 1] = true
		Engine.physics_ticks_per_second = 72
	var over := super(limits)
	Engine.physics_ticks_per_second = hz
	_eyes = eyes
	return over


# What the comfort meter may show in this car, by its row of the table. Your seat is .4 m off the middle: in a bend it is
# pushed a little harder than the car.
func _limits(car: Node3D) -> Dictionary:
	return {"drift": WITHIN, "tilt": .1, "side": car.side + .1, "turn": rad_to_deg(car.turn) + 1.3, "brake": car.brake + .2, "gas": car.gas * 1.2, "up": KERB_UP}


# ---------- asking ----------

func _stick(c: XRController3D, to: Vector2) -> void:
	(trackers[c] as XRControllerTracker).set_input("primary", to)


func _key(code: Key, down: bool) -> void:
	if _down.get(code, false) == down:
		return
	_down[code] = down
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap_key(code: Key) -> void:
	_key(code, true)
	await _frames(2)
	_key(code, false)


func _x() -> void:
	if _by_keys:
		await _tap_key(KEY_E)
		return
	await _control(left, "ax_button", true)
	await _frames(2)
	await _control(left, "ax_button", false)


# `steer` and `gas`, each -1 to 1, by the left stick or by keys. A key knows only all or nothing, so it is tapped.
func _ask(car: Node3D, steer: float, gas: float) -> void:
	if _with:
		_turn_to(car, steer)
		_press_pedals(gas if car.gear >= 0 else -gas)
		return
	if _by_keys:
		var off: float = steer - car._steer
		_key(KEY_D, off > .04)
		_key(KEY_A, off < -.04)
		_key(KEY_W, gas > 0)
		_key(KEY_S, gas < 0)
		return
	var x := absf(steer) * .86 + .14 if steer else 0.0       # past the dead zone,
	if gas:                                                  # and up and aside at once a stick reaches less of both
		x = sqrt((sqrt(1.0 + 4.0 * x * x) - 1.0) * .5)
	_stick(left, Vector2(x * signf(steer), gas))


func _nothing(car: Node3D) -> void:
	_stick(left, Vector2.ZERO)
	_stick(right, Vector2.ZERO)
	_press_pedals(0.0)
	for code: Key in _down:
		_key(code, false)
	for i in Engine.physics_ticks_per_second * 12:
		if car.speed == 0.0 and not car.get("rolling"):
			break
		if _with:
			_turn_to(car, 0.0)
		await get_tree().physics_frame       # each step, or arms are slower in a faster headset


func _physics_process(dt: float) -> void:
	super(dt)
	var car: Node3D = app.car if app.car.driving else driver.car
	if car:
		_worst.seat = maxf(_worst.get("seat", 0.0), player.head.global_position.distance_to(car.to_global(car.eye)))
		if absf(_was) > .3 and car.speed == 0.0:
			_met += 1
			print("  met something at %s, %.1f m/s" % [car.global_position, _was])
		_was = car.speed
		for c in _with:
			_off_rim = maxf(_off_rim, car.wheel.reach(Hands.collision_hand(c).global_transform * Hands.GRIP))


# ---------- with hands on the wheel ----------

# The car may carry you on the way.
func _go(c: XRController3D, to: Vector3, frames := 15) -> void:
	var from := c.position
	var there := (c.get_parent() as Node3D).to_local(to)
	for i in frames:
		c.position = from.lerp(there, float(i + 1) / frames)
		await get_tree().physics_frame
	await get_tree().process_frame


# Where this hand must be for its palm to lie there on the rim, or outside it.
func _on_rim(car: Node3D, c: XRController3D) -> Vector3:
	return car.wheel._straight() * (Vector3(cos(_round[c]), sin(_round[c]), 0) * (car.wheel.ring + _outside)) - c.global_basis * Hands.GRIP


# These hands go to the rim, a quarter to three, and close.
func _hold(car: Node3D, hands: Array) -> void:
	for c: XRController3D in hands:
		_round[c] = 0.0 if c == right else PI
		await _go(c, _on_rim(car, c))
		await _grip(c, true)
	_with.assign(hands)
	await _frames(6)
	_check(car.wheel.hands_on() == hands.size(), "%d on the wheel" % hands.size())
	_off_rim = 0.0


func _leave_wheel() -> void:
	for c in _with:
		await _grip(c, false)
	_with.clear()
	left.position = Vector3(-.29, .94, -.1)
	right.position = Vector3(.29, .94, -.1)
	await _frames(6)


# One step nearer to it, as fast as arms go. `steer` as the car has it, plus is right.
func _turn_to(car: Node3D, steer: float) -> void:
	var most := ARMS / Engine.physics_ticks_per_second
	var by := clampf(-clampf(steer, -1.0, 1.0) * car.WHEEL_LOCK - car.wheel.angle, -most, most)
	for c in _with:
		_round[c] += by
		c.global_position = _on_rim(car, c)


# `gas`, -1 to 1, below nought is the brake. Two hands have a trigger for each. One hand has its own stick.
func _press_pedals(gas: float) -> void:
	for c in _with:
		var pull := 0.0
		if _with.size() == 2 or c == right:
			pull = maxf(gas if c == right else -gas, 0.0)
		(trackers[c] as XRControllerTracker).set_input("trigger", pull)
		_stick(c, Vector2(0, 0.0 if _with.size() == 2 else minf(gas, 0.0) if c == right else gas))


# ---------- in and out ----------

func _in(car: Node3D) -> void:
	await _x()
	for i in 90:
		if _sits_in(car) and not player._changing:
			break
		await _frames(1)
	await _frames(4)
	_check(_sits_in(car) and app.get_meta("town_driving"), "in the %s" % _title(car))


func _sits_in(car: Node3D) -> bool:
	return car.driving if car == app.car else driver.car == car and player.seated


func _title(car: Node3D) -> String:
	return "red car" if car == app.car else String(car.prop.name)


func _out() -> void:
	await _x()
	for i in 72 * 5:
		if not app.get_meta("town_driving") and not player._changing:
			break
		await _frames(1)
	await _frames(4)
	_check(driver.car == null and not app.car.driving and not player.seated and not app.get_meta("town_driving") and player.body.enabled, "out, at %s" % player.body.global_position)


# Beside its driver's door, facing it. At once.
func _beside(car: Node3D, off := 1.6) -> void:
	if car == app.car:                       # its door is nearer
		off = 1.4
	player.head.rotation = Vector3.ZERO
	var at: Vector3 = car.to_global(Vector3(-off, 0, -.1))
	at.y = car._ground(at.x, at.z)
	player.spawn(at, car.global_rotation.y - PI / 2)
	await _frames(8)


# ---------- the way ----------

# Corners rounded, a point each quarter of a metre: x, z and how fast you may be there.
func _way(corners: Array, radii: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var at: Vector2 = corners[0]
	for i in range(1, corners.size()):
		var to: Vector2 = corners[i]
		var ahead := at.direction_to(to)
		if i == corners.size() - 1:
			_line(out, at, to)
			break
		var next := to.direction_to(corners[i + 1])
		var radius: float = radii[i - 1]
		_line(out, at, to - ahead * radius)
		for k in 45:
			var turned := deg_to_rad(k * 2.0)
			var p := to + (next - ahead) * radius + (ahead * sin(turned) - next * cos(turned)) * radius
			out.append(Vector3(p.x, p.y, sqrt(2.6 * radius)))
		at = to + next * radius
	return out


func _line(out: PackedVector3Array, from: Vector2, to: Vector2) -> void:
	var n := maxi(1, ceili(from.distance_to(to) * 4))
	for k in n:
		var p := from.lerp(to, float(k) / n)
		out.append(Vector3(p.x, p.y, INF))


# How far the wheel must be turned for this bend, one over the radius, at the speed it has.
func _wheel_for(car: Node3D, bend: float) -> float:
	var v := maxf(absf(car.speed), .1)
	var share := bend / minf(tan(car.LOCK) / (2 * car.wheel_at.y), minf(car.side / (v * v), car.turn / v))
	var low := 0.0
	var high := 1.0
	for i in 10:
		var s := (low + high) * .5
		if car._share(s) < absf(share):
			low = s
		else:
			high = s
	return signf(share) * (low + high) * .5


func _rear(car: Node3D) -> Vector2:
	var at := car.global_transform * Vector3(0, 0, car.wheel_at.y)
	return Vector2(at.x, at.z)


# The point of the way that its back wheels have come to.
func _next(car: Node3D, way: PackedVector3Array, i: int) -> int:
	var at := _rear(car)
	while i < way.size() - 1 and at.distance_to(Vector2(way[i + 1].x, way[i + 1].y)) <= at.distance_to(Vector2(way[i].x, way[i].y)):
		i += 1
	return i


# On to a point of it further on.
func _steer_to(car: Node3D, way: PackedVector3Array, i: int) -> float:
	var ahead := mini(i + int((1.6 + .42 * car.speed) * 4), way.size() - 1)
	var to := Vector2(way[ahead].x, way[ahead].y) - _rear(car)
	if to.length() < .8:
		return 0.0
	var nose := Vector2(-car.global_basis.z.x, -car.global_basis.z.z).normalized()
	return _wheel_for(car, 2.0 * sin(nose.angle_to(to)) / to.length())


# Along these points, as a careful person would: off the gas before a corner, and to a stop at the end. In a gentle car
# he does it all earlier.
func _follow(car: Node3D, way: PackedVector3Array) -> void:
	var i := 0
	var slows: float = car.brake / 5.0
	var bends: float = car.side / 3.0
	for step in 90 * Engine.physics_ticks_per_second:
		i = _next(car, way, i)
		var v: float = car.speed
		var steer := _steer_to(car, way, i)
		var most := INF
		for k in range(i, mini(i + 80, way.size())):
			most = minf(most, sqrt(minf(way[k].z * way[k].z * bends, 1000.0) + 2 * 2.6 * slows * maxf((k - i) * .25 - v * car.soft, 0.0)))
		var left_over: float = (way.size() - 1 - i) * .25 - 1.0 * car.wheel_at.y
		most = minf(most, sqrt(maxf(left_over - .15 - v * .12, 0.0) * 2 * 3.2 * slows))
		if left_over < .3 and v < .6 or v == 0.0 and step > 200:
			break
		_ask(car, steer, 1.0 if v < most - .3 else 0.0 if v < most + .2 else -1.0)
		await get_tree().physics_frame
	await _nothing(car)


# Out of the drive backwards, the nose to the west. It ends in the far lane: before the house stands the red car.
func _back_out(car: Node3D) -> void:
	for i in 72 * 20:
		var turned := angle_difference(0.0, car.global_rotation.y)
		if turned > deg_to_rad(84):
			break
		var fast: bool = car.speed < -2.0
		_ask(car, 1.0 if _rear(car).y > 13.6 else 0.0, 0.0 if fast else -1.0)
		await get_tree().physics_frame
	await _nothing(car)


func _nose(car: Node3D) -> float:   # metres z of its front bumper
	return car.center.z - car.size.z * .5


func _off_road(car: Node3D) -> float:   # metres its middle is off the nearest street
	var nearest := INF
	for z: float in land.zs:
		nearest = minf(nearest, absf(car.position.z - z))
	for x: float in land.xs:
		nearest = minf(nearest, absf(car.position.x - x))
	return maxf(nearest - HALF_ROAD, 0.0)


# ---------- there and back ----------

func _trip(keys: bool, hands: Array = [], car: Node3D = sedan) -> void:
	_by_keys = keys
	var how := "by hand" if hands else "by keys" if keys else "by stick"
	if car != sedan or app.settings.gentle:
		how = "the %s, gentle%s" % [_title(car), ", by hand" if hands else ""]
	var limits := _limits(car)
	if keys:                                 # a key turns the wheel all the way at once, and on a screen nobody gets ill
		limits = {"drift": WITHIN, "tilt": .1, "up": KERB_UP}
	var street: float = land.zs[2]
	var tavern_street: float = land.zs[3]
	var side_street: float = land.xs[3]
	var back_street: float = land.xs[4]
	var home: Vector3 = app.destinations.home
	player.spawn(home, PI)
	await _frames(20)
	await _walk([Vector3(6, home.y, 12.6), Vector3(11.4, home.y, 12.6), Vector3(11.5, home.y, 8.2)])
	_check(driver.nearest_car(player.head.global_position) == car, "%s: beside its door" % how)
	if hands:
		await _get_in_by_hand()
		await _start_by_hand(car)
		await _hold(car, hands)
	else:
		await _in(car)
	_met = 0
	_was = 0.0
	meter_start()
	var began := Engine.get_physics_frames()
	await _back_out(car)
	_check(_met == 0 and car.global_position.z > street - HALF_ROAD, "%s: out of the drive, at %s, the nose %.0f degrees west" % [how, car.global_position, rad_to_deg(car.global_rotation.y)])
	var at := Vector2(car.global_position.x, car.global_position.z)
	if hands:
		await _change_gear()
		_check(car.gear == 1, "%s: A, and the lever is at D" % how)
	# Past the red car, back to the right side, and left twice.
	var door: Vector3 = app.destinations.moes
	await _follow(car, _way([at, Vector2(4, street + LANE), Vector2(-6, street - LANE), Vector2(side_street - LANE, street - LANE),
			Vector2(side_street - LANE, tavern_street + LANE), Vector2(-12, tavern_street + LANE), Vector2(-2, tavern_street - HALF_ROAD + 1.35), Vector2(door.x + 3, tavern_street - HALF_ROAD + 1.35)],
			[3, 3, CORNER, CORNER, 3, 3]))
	var over := meter_stop(limits)
	_check(over.is_empty() and _met == 0, "%s: at the tavern after %.0f s, at %s. Eye %.4f m from the seat's at most, view tipped %.3f degrees, ran into something %d times" % [how,
			(Engine.get_physics_frames() - began) / float(Engine.physics_ticks_per_second), car.global_position, _worst.drift, _worst.tilt, _met])
	if over:
		print("  over: ", over)
	print("GO %s, there: side %.2f, turn %.0f, brake %.2f, gas %.2f, up %.2f, hands %.4f" % [how, _worst.side, _worst.turn, _worst.brake, _worst.gas, _worst.up, _worst.hands])
	if hands:
		_drove_well(how)
	await _out()
	await _leave_wheel()
	var feet := player.body.global_position
	_check(absf(feet.z - (tavern_street - HALF_ROAD)) < 1.2 and absf(feet.y - land.G - land.ground(feet.x, feet.z)) < .06, "%s: you stand at the walk, at %s" % [how, feet])
	_check(car.speed == 0 and (car == app.car or car.gear == 0 and not car.rolling) and Player.carrier == null and player.walker.enabled and player.turner.enabled, "%s: the car is parked, and you are free" % how)
	await _walk([Vector3(door.x, door.y, door.z + 1), door])
	await _walk([Vector3(door.x, door.y, door.z + 1), Vector3(feet.x, door.y, feet.z - .2)])
	await _in(car)
	if hands:
		await _hold(car, hands)
		await _wake(car)
	_met = 0
	_was = 0.0
	meter_start()
	at = Vector2(car.global_position.x, car.global_position.z)
	await _follow(car, _way([at, Vector2(at.x + 5, at.y), Vector2(at.x + 15, tavern_street + LANE), Vector2(back_street + LANE, tavern_street + LANE), Vector2(back_street + LANE, street - LANE),
			Vector2(30, street - LANE), Vector2(24, street + .4), Vector2(PARKED.x, street + .4), Vector2(PARKED.x, PARKED.y - 1.49 + _nose(sedan) - _nose(car))],
			[3, 3, CORNER, CORNER, 3, 3, INTO_DRIVE]))
	over = meter_stop(limits)
	_check(over.is_empty() and _met == 0, "%s: home again, at %s. Eye %.4f m from the seat's at most, ran into something %d times" % [how, car.global_position, _worst.drift, _met])
	print("GO %s, back: side %.2f, turn %.0f, brake %.2f, gas %.2f, up %.2f, %.3f m off the seat %s" % [how, _worst.side, _worst.turn, _worst.brake, _worst.gas, _worst.up, _worst.seat, over])
	_check(Vector2(car.global_position.x, car.global_position.z).distance_to(PARKED) < 1.5, "%s: and up the drive, %.2f m from its place" % [how, Vector2(car.global_position.x, car.global_position.z).distance_to(PARKED)])
	if hands:
		_drove_well(how)
	await _out()
	await _leave_wheel()
	_go_home(car)
	await _frames(4)
	_by_keys = false


# What the hands and the car did on the way.
func _drove_well(how: String) -> void:
	_check(_off_rim < ON_RIM, "%s: the seen hands were %.5f m off the rim at most" % [how, _off_rim])
	print("GO %s: side %.2f, turn %.0f, brake %.2f, gas %.2f, up %.2f" % [how, _worst.side, _worst.turn, _worst.brake, _worst.gas, _worst.up])


# A on the right controller: back, or forward.
func _change_gear() -> void:
	await _control(right, "ax_button", true)
	await _frames(2)
	await _control(right, "ax_button", false)
	await _frames(10)


# ---------- by hand, one thing after the other ----------

func _front_door(car: Node3D) -> Door:
	for door: Door in car._one.doors:
		if door.part.name == &"moving car door front left":
			return door
	return null


# The door open by its edge, in by a squeeze at the seat, and the door shut by the lever on its lining.
func _get_in_by_hand() -> void:
	var door := _front_door(sedan)
	var out := 1.0 if door.high > -door.low else -1.0
	var edge: Vector3 = (door.knobs[0] as Node3D).global_position
	await _go(left, edge)
	await _grip(left, true)
	_check(door.holder == left, "a hand has the door")
	await _swing(left, door, edge, 65.0 * out)
	await _grip(left, false)
	await _frames(10)
	await _go(right, sedan.prop.to_global(sedan._one.SEAT_GRAB_LOCAL + Vector3(-.3, .1, 0)))
	await _grip(right, true)
	await _grip(right, false)
	await _frames(50)
	_check(driver.car == sedan and player.seated, "a squeeze at the seat, and you sit")
	right.position = Vector3(.29, .94, -.1)
	var pull := door.part.find_child("inner pull", true, false) as Node3D
	await _go(left, pull.global_position + sedan.global_basis.x * .015)
	await _grip(left, true)
	_check(door.holder == left, "a hand has it by its inner lever")
	await _swing(left, door, left.global_position, -rad_to_deg(door.angle()))
	await _grip(left, false)
	left.position = Vector3(-.29, .94, -.1)
	await _frames(40)
	_check(door.body.freeze and door.angle() == 0.0 and driver.car == sedan, "and it is shut")


# A squeeze, a twist, and the engine runs. Then the lever to R.
func _start_by_hand(car: Node3D) -> void:
	var title: String = car.prop.name
	var stood := car.global_transform
	_check(car.state == car.PARKED and car._key.angle == 0.0 and car.gear == 0, "%s: key at OFF, lever at P" % title)
	await _go(right, car._key.part.global_position)
	await _grip(right, true)
	_check(app.grabber.held(right) == car._key, "%s: a hand has the key" % title)
	await _twist(right, 52.0)
	_check(car._key.angle == car.KEY_WAY and car.state == car.WAKING, "%s: turned to its stop, and the starter turns" % title)
	var began := Engine.get_physics_frames()
	await _frames(8)                         # the stop's own thud
	Haptics.clear_recorded()
	Haptics.recording = true
	var fired := 0
	var leans := 0.0
	var jumps := 0.0
	var rest: float = car._needle.rotation.z
	for i in 120:
		await _frames(1)
		if fired == 0 and car.state == car.READY:
			fired = Engine.get_physics_frames()
		leans = maxf(leans, rad_to_deg(car._tilt.length()))
		jumps = maxf(jumps, rad_to_deg(rest - car._needle.rotation.z))
	Haptics.recording = false
	var thuds := [left, right].map(func(c: XRController3D) -> int: return Haptics.recorded.filter(func(p: Dictionary) -> bool: return p.hand == c).size())
	var took := float(fired - began) / Engine.physics_ticks_per_second
	_check(car.state == car.READY and took > .5 and took < .8 and thuds == [2, 2], "%s: after %.2f s the engine fires, %s thuds in the hands" % [title, took, thuds])
	_check((leans > .3 and leans < 1.5 or car.rock == 0.0 and leans == 0.0) and jumps > 5 and car.global_transform == stood, "%s: the body rocks %.2f degrees, the needle jumps %.0f, the car stands" % [title, leans, jumps])
	await _grip(right, false)
	right.basis = Basis()
	_check(car.state == car.READY and car._key.angle == car.KEY_WAY, "%s: let go it runs on" % title)
	await _pull_lever(car, 1)
	_check(car.gear == -1 and absf(car._lever.angle - car.TOOTH) < .001, "%s: the lever at R, %.2f degrees" % [title, rad_to_deg(car._lever.angle)])
	right.position = Vector3(.29, .94, -.1)


# About the way it points, clockwise.
func _twist(c: XRController3D, degrees: float) -> void:
	var from := c.basis
	for i in 30:
		c.basis = Basis(Vector3.FORWARD, deg_to_rad(degrees) * (i + 1) / 30) * from
		await get_tree().physics_frame
	await _frames(2)


# A hand takes the lever at its knob and goes so many teeth on.
func _pull_lever(car: Node3D, teeth: int, c := right) -> void:
	var knob := Vector3(.16, .005, .006) if car == sedan else Vector3(0, .155, -.03)
	await _go(c, car._lever.part.global_transform * knob)
	await _grip(c, true)
	_check(app.grabber.held(c) == car._lever, "a hand has the lever")
	var at: Vector3 = car._lever._place(c.global_position)
	for i in 24:
		c.global_position = car._lever._straight() * (Basis(Vector3.BACK, car.TOOTH * teeth * (i + 1) / 24) * at)
		await get_tree().physics_frame
	await _grip(c, false)
	await _frames(8)


# The trigger from P: it does all that is missing, says so, and stands. The next pull goes.
func _wake(car: Node3D) -> void:
	var from := car.global_position
	_press_pedals(1.0)
	for i in 72 * 4:
		await _frames(1)
		if car._line == car._lines[&"ready"]:
			break
	await _frames(40)
	_check(car.state == car.READY and car.gear != 0 and car._line == car._lines[&"ready"] and car.global_position == from, "the trigger from P: it starts, chooses %s, says so and stands" % ["R", "P", "D"][car.gear + 1])
	_press_pedals(0.0)
	await _frames(4)


# The same with the gas held all the way, from the street before the house on, and left held from the first corner on.
func _first_corner() -> void:
	_by_keys = true
	var street: float = land.zs[2]
	var into: float = land.xs[3]
	await _beside(sedan)
	await _in(sedan)
	await _back_out(sedan)
	var way := _way([Vector2(sedan.global_position.x, sedan.global_position.z), Vector2(4, street + LANE), Vector2(-6, street - LANE), Vector2(into - 20, street - LANE)], [3, 3])
	_met = 0
	_was = 0.0
	meter_start()
	var off := 0.0
	var turned := 0.0
	var fast := 0.0
	var i := 0
	for step in 72 * 25:
		if sedan.global_position.x - sedan.wheel_at.y > into + 3.0:
			i = _next(sedan, way, i)
			_ask(sedan, _steer_to(sedan, way, i), 1.0)
			fast = sedan.speed
		else:
			_ask(sedan, -2.0, 1.0)
		await _frames(1)
		off = maxf(off, _off_road(sedan))
		turned = rad_to_deg(angle_difference(PI / 2, sedan.global_rotation.y))
		if turned > 85 or _met:
			break
	var over := meter_stop({"drift": WITHIN, "tilt": .1})
	_check(over.is_empty() and turned > 85 and off < 1.0 and _met == 0, "gas held all the way, left held from the first corner on: round it, %.2f m off the road, from %.1f to %.1f m/s" % [off, fast, sedan.speed])
	await _nothing(sedan)
	await _out_home(sedan)
	_by_keys = false

func _stand_at(car: Node3D, at: Vector3, yaw: float) -> void:
	var flat := Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, 0, at.z))
	car._feel(at.x, at.z, flat.basis, car._heights)
	car.go(car._ride(flat))
	car._show(0)
	car.level_eye(car._eased)
	if driver.car == car:
		player.ride(car.view(), car.eye_point())
	elif car == app.car and car.driving:
		player.global_transform = car.view() * car._seat


func _go_home(car: Node3D) -> void:
	if car == app.car:
		car._reset_pose()
	else:
		car.go_home()
	if car == wagon:                     # the sedan has made room for it, and the next part looks for it in the drive
		sedan.go_home()


# ---------- before it sets off ----------

# W from home, the garage shut: the first push does nothing, the second creeps.
func _wall_ahead(car: Node3D) -> void:
	_by_keys = true
	var title: String = car.prop.name
	await _beside(car)
	await _in(car)
	var from := car.global_position
	_key(KEY_W, true)
	await _frames(START + 20)
	_check(car.global_position == from and car.speed == 0 and car._line == car._lines[&"wall"], "%s: W before the shut garage moves nothing, and the card says why" % title)
	_key(KEY_W, false)
	await _frames(10)
	_key(KEY_W, true)
	var fast := 0.0
	for i in 72:
		await _frames(1)
		fast = maxf(fast, absf(car.speed))
	_key(KEY_W, false)
	_check(car.global_position.distance_to(from) > .05 and fast < 1.05, "%s: again, and it creeps, %.2f m at %.2f m/s at most" % [title, car.global_position.distance_to(from), fast])
	await _nothing(car)
	await _out_home(car)
	_by_keys = false


# Out of it wherever it is, and it goes home by itself.
func _out_home(car: Node3D) -> void:
	await _x()
	for i in 72 * 5:
		if not app.get_meta("town_driving") and not player._changing:
			break
		await _frames(1)
	if app.get_meta("town_driving"):
		_check(false, "you got out of the %s" % _title(car))
		player.spawn(app.destinations.home, 0)
		await _frames(4)
	player.spawn(app.destinations.home, 0)
	_go_home(car)
	await _frames(6)


func _find(title: String) -> Carried:
	return (app.house._solids.find_child("Loose " + title, true, false) as Node).get_meta("holdable")


# It lies there, as somebody put it: still.
func _lay(thing: Carried, pose: Transform3D) -> void:
	thing._leave_seat()
	thing.body.freeze = true
	thing.body.global_transform = pose * Transform3D(Basis(), -thing.box.get_center())
	await _frames(2)


# A broom in the trunk, a stool on the back seat, a box in the hand.
func _loaded_up() -> void:
	await _beside(sedan)
	var broom := _find("broom")
	var stool := _find("breakfast stool north")
	var box := _find("tissue box")
	var car: Transform3D = sedan.prop.global_transform
	await _lay(broom, car * Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, .53, 1.9)))
	await _lay(stool, car * Transform3D(Basis(), Vector3(.42, .59 + stool.box.size.y * .5, .8)))
	await _in(sedan)
	await _give(left, box)
	_check(box.holder == left, "a box in the left hand")
	var lay: Array[Transform3D] = [sedan.prop.global_transform.affine_inverse() * broom.body.global_transform, sedan.prop.global_transform.affine_inverse() * stool.body.global_transform]
	_met = 0
	_was = 0.0
	meter_start()
	var held := 0.0
	_stick(right, Vector2(0, -1))
	for i in 72 * 5:
		await _frames(1)
		held = maxf(held, box.body.global_position.distance_to(left.global_position))
		if sedan.global_position.z > 13.0:
			break
	meter_stop({})
	_check(_met == 0 and sedan.global_position.z > 13.0, "with all that it leaves the drive, at %s" % sedan.global_position)
	var off := 0.0
	for n in 2:
		var thing: Carried = [broom, stool][n]
		off = maxf(off, (sedan.prop.global_transform.affine_inverse() * thing.body.global_transform).origin.distance_to(lay[n].origin))
	_check(off < .001 and sedan.cargo.riders.size() == 2, "broom and stool have not moved in it (%.4f m, %d riders)" % [off, sedan.cargo.riders.size()])
	_check(box.holder == left and held < .08, "and the box is in the hand, %.3f m from it at most" % held)
	await _nothing(sedan)
	await _frames(60)
	_check(sedan.cargo.riders.is_empty() and broom.body.freeze and stool.body.freeze and broom.body.global_position.distance_to(sedan.prop.global_transform * lay[0].origin) < .005,
			"standing, they are loose things at rest again")
	app.grabber.release(left)
	await _frames(30)
	for thing: Carried in [broom, stool, box]:
		thing.tidy()
	await _out_home(sedan)


# Into this hand, as if it had taken it from where the hand is now.
func _give(c: XRController3D, thing: Carried) -> void:
	thing._leave_seat()
	thing.body.freeze = false
	thing.body.global_transform = Transform3D(Basis(), c.global_position - thing.box.get_center())
	await _grip(c, true)
	app.grabber.take(c, thing)
	await _grip(c, false)
	await _frames(6)


# A mug let go over the seat at 10 m/s, and another one at the window.
func _let_go() -> void:
	await _beside(sedan)
	var mug := _find("blue mug")
	await _in(sedan)
	var street: float = land.zs[2]
	_stand_at(sedan, Vector3(-20, 0, land.zs[3] + LANE), -PI / 2)
	await _frames(4)
	right.position = player.global_transform.affine_inverse() * (sedan.prop.global_transform * Vector3(.3, .95, .0))
	await _frames(4)
	await _give(right, mug)
	_check(mug.holder == right, "a mug in the right hand")
	_stick(left, Vector2(0, 1))
	for i in 72 * 12:
		await _frames(1)
		if sedan.speed >= 10.0:
			break
	_check(sedan.speed >= 10.0 and mug.holder == right, "with it to %.1f m/s" % sedan.speed)
	app.grabber.release(right)
	var steps := 0
	for i in 72 * 3:
		await _frames(1)
		steps += 1
		if sedan.cargo.riders.size() == 1 and sedan.cargo._places[0].sunk == sedan.cargo._places[0].deep:
			break
	var lies: Transform3D = sedan.prop.global_transform.affine_inverse() * mug.body.global_transform
	_check(steps <= 72 and lies.origin.y < .75, "let go over the seat it lies there after %.2f s, at %s" % [steps / 72.0, lies.origin])
	_stick(left, Vector2(-1, .4))        # a bend
	await _frames(100)
	_stick(left, Vector2(0, 1))
	await _frames(30)
	var now: Transform3D = sedan.prop.global_transform.affine_inverse() * mug.body.global_transform
	_check(now.origin.distance_to(lies.origin) < .0005 and sedan.speed > 2, "and after a bend still, %.4f m off" % now.origin.distance_to(lies.origin))
	await _nothing(sedan)
	await _frames(60)
	_check(mug.body.global_position.distance_to(sedan.prop.global_transform * lies.origin) < .006 and not mug.broken, "and at rest")

	# Out at the window.
	left.position = player.global_transform.affine_inverse() * (sedan.prop.global_transform * Vector3(-1.05, .98, -.1))
	await _frames(4)
	await _give(left, mug)
	_stand_at(sedan, Vector3(-20, 0, land.zs[3] + LANE), -PI / 2)
	await _frames(4)
	_stick(right, Vector2(0, 1))
	for i in 72 * 12:
		await _frames(1)
		if sedan.speed >= 10.0:
			break
	app.grabber.release(left)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var flies := mug.body.linear_velocity
	_check(sedan.cargo.riders.is_empty() and absf(flies.length() - sedan.speed) < 1.0, "let go outside the window it flies on at %.1f m/s, the car at %.1f" % [flies.length(), sedan.speed])
	await _nothing(sedan)
	await _frames(72)
	var fell: Vector3 = mug.body.global_position
	_check(absf(fell.y - land.G - land.ground(fell.x, fell.z)) < .12 and fell.distance_to(sedan.global_position) > 1.0 or mug.broken, "and lies in the street, at %s" % fell)
	left.position = Vector3(-.29, .94, -.1)
	right.position = Vector3(.29, .94, -.1)
	mug.tidy()
	_stand_at(sedan, Vector3(PARKED.x + 20, 0, street + LANE), -PI / 2)
	await _out_home(sedan)


# The hood and the trunk lifted by hand, all doors open. Then the gas.
func _all_open(car: Node3D) -> void:
	_by_keys = true
	var title: String = car.prop.name
	_stand_at(car, Vector3(30, 0, land.zs[2] + LANE), -PI / 2)
	await _beside(car, 1.75)
	for lid: Hinge in car._one.lids:
		var edge := _edge(lid)
		var hand_at: Vector3 = edge
		player.spawn(Vector3(hand_at.x + (1.0 if lid == car._hood else -1.0) * .7, car._ground(hand_at.x, hand_at.z), hand_at.z), 0)
		await _frames(6)
		await _go(right, hand_at)
		await _grip(right, true)
		var way := 1.0 if lid.high > -lid.low else -1.0
		if lid.holder == right:
			await _swing(right, lid, hand_at, way * rad_to_deg(maxf(lid.high, -lid.low)))
		await _grip(right, false)
		await _grip(right, true)
		await _grip(right, false)
		app.grabber.release_all()
		await _frames(20)
		_check(absf(lid.angle()) > .8 * maxf(lid.high, -lid.low), "%s: %s lifted by hand, %.0f degrees" % [title, lid.part.name, rad_to_deg(lid.angle())])
	for door: Door in car._one.doors:
		door.set_angle(door.high if door.high > -door.low else door.low)
	player.spawn(car.to_global(Vector3(-1.75, 0, .4)), 0)
	right.position = Vector3(.29, .94, -.1)
	await _frames(6)
	await _in(car)
	var from := car.global_position
	_key(KEY_W, true)
	var shut := -1
	var first := -1
	for i in 72 * 4:
		await _frames(1)
		if shut < 0 and car.leaves.all(func(leaf: Hinge) -> bool: return leaf.body.freeze and absf(leaf.angle()) < Hinge.LATCHED):
			shut = i
		if first < 0 and car.global_position != from:
			first = i
	_key(KEY_W, false)
	_check(shut > 0 and first >= shut and car.speed > 2, "%s: all open, and W: shut after %.2f s, it goes after %.2f s" % [title, shut / 72.0, first / 72.0])
	_check(car._one.doors.all(func(d: Door) -> bool: return d.bolted) and car._one.lids.all(func(l: Hinge) -> bool: return not l.enabled) and car._one.dashboard.glove_box.stays, "%s: nothing opens on the road" % title)
	await _nothing(car)
	_check(car._one.doors.all(func(d: Door) -> bool: return not d.bolted) and car._one.lids.all(func(l: Hinge) -> bool: return l.enabled) and not car._one.dashboard.glove_box.stays, "%s: standing it does" % title)
	await _out_home(car)
	_by_keys = false


# Your own hand holds a door open: no start, and a word about it. Let go: it goes.
func _held_open() -> void:
	_stand_at(sedan, Vector3(30, 0, land.zs[2] + LANE), -PI / 2)
	await _beside(sedan, 1.75)
	await _in(sedan)
	var door: Door
	for one: Door in sedan._one.doors:
		if one.part.name == &"moving car door front left":
			door = one
	var pull := door.part.find_child("inner pull", true, false) as Node3D
	await _go(left, pull.global_position)
	await _grip(left, true)
	await _swing(left, door, left.global_position, 35.0 * (1.0 if door.high > -door.low else -1.0))
	_check(door.holder == left and absf(rad_to_deg(door.angle())) > 25, "from the seat a hand holds the door open")
	var from := sedan.global_position
	driver.car.opened_inside = false         # as if it had stood open before
	_stick(right, Vector2(0, 1))
	await _frames(72)
	_check(sedan.global_position == from and sedan._line == sedan._lines[&"door"], "the car waits, and the card says a door is open")
	_stick(right, Vector2.ZERO)
	await _grip(left, false)
	await _frames(20)
	_stick(right, Vector2(0, 1))
	await _frames(START + 90)
	_check(sedan.global_position != from and door.bolted, "let go it shuts, and the car goes")
	left.position = Vector3(-.29, .94, -.1)
	await _nothing(sedan)
	await _out_home(sedan)


# A door that was open when you got in: the stick is the gas. One that you opened in there: the stick is the way out.
func _doors_and_sticks() -> void:
	_stand_at(sedan, Vector3(30, 0, land.zs[2] + LANE), -PI / 2)
	await _beside(sedan, 1.75)
	var door: Door
	for one: Door in sedan._one.doors:
		if one.part.name == &"moving car door rear left":
			door = one
	door.set_angle(door.high if door.high > -door.low else door.low)
	await _in(sedan)
	_stick(left, Vector2(0, 1))
	await _frames(START)
	var shut := door.angle() == 0.0      # before it rolls: then the angle is measured between two moving things
	await _frames(110)
	_check(driver.car == sedan and sedan.speed > 0 and shut and door.bolted, "a door stood open as you got in: the stick shuts it and drives")
	await _nothing(sedan)
	door.set_angle(deg_to_rad(20) * (1.0 if door.high > -door.low else -1.0))
	door.opened.emit()
	await _frames(10)
	var from := sedan.global_position
	_stick(left, Vector2(0, 1))
	for i in 72 * 3:
		await _frames(1)
		if driver.car == null and not player._changing:
			break
	_stick(left, Vector2.ZERO)
	await _frames(10)
	_check(driver.car == null and not player.seated and sedan.global_position == from, "you opened one in there: the stick lets you out")
	player.spawn(app.destinations.home, 0)
	sedan.go_home()
	await _frames(6)


# ---------- whose X it is ----------

func _three_cars() -> void:
	var z: float = land.zs[2]
	var north := Transform3D(Basis(), Vector3(30, 0, z))
	_stand_at(sedan, Vector3(30, 0, z), 0)
	_stand_at(wagon, Vector3(33.6, 0, z), 0)
	var red: Node3D = app.car
	var parked := red.global_transform
	var flat := north.translated(Vector3(-3.6, 0, 0))
	red._feel(flat.origin.x, flat.origin.z, flat.basis, red._heights)
	red.go(red._ride(flat))
	await _frames(6)
	for n in 3:
		var one: Node3D = [red, sedan, wagon][n]
		player.head.rotation = Vector3.ZERO
		player.spawn(one.to_global(Vector3(-1.4, 0, -.1)), 0)
		await _frames(12)
		await _x()
		await _frames(60)
		var into := [red.driving, driver.car == sedan, driver.car == wagon]
		_check(into.count(true) == 1 and into[n], "three beside each other: X gets you into the nearest, the %s" % ["red one", "sedan", "wagon"][n])
		await _x()
		await _frames(60)
		_check(not red.driving and driver.car == null, "and out")
	player.spawn(app.destinations.home, 0)
	await _frames(6)
	red.go(parked)
	red._feel(parked.origin.x, parked.origin.z, parked.basis, red._heights)
	sedan.go_home()
	wagon.go_home()
	await _frames(6)
	# Not through a wall, not from another floor.
	player.spawn(Vector3(9.4, 0, wagon.global_position.z), 0)
	_check(driver.nearest_car(Vector3(10.95, 1.6, wagon.global_position.z)) == null, "not through the wall of the garage")
	_check(driver.nearest_car(wagon.to_global(Vector3(-1.2, 4.3, 0))) == null, "nor from the floor above it")


# X with a full left hand is that thing's. A held is the way out.
func _full_hand() -> void:
	await _beside(sedan)
	await _in(sedan)
	var box := _find("tissue box")
	await _give(left, box)
	await _x()
	await _frames(40)
	_check(driver.car == sedan and player.seated and box.holder == left, "X with a full left hand does nothing")
	await _control(right, "ax_button", true)
	await _frames(40)
	_check(driver.car == sedan and not player._changing, "nor does A at once")
	await _frames(30)
	await _control(right, "ax_button", false)
	await _frames(50)
	_check(driver.car == null and not player.seated and box.holder == left, "A held gets you out, and the box too")
	app.grabber.release(left)
	await _frames(20)
	box.tidy()
	player.spawn(app.destinations.home, 0)
	await _frames(6)


# ---------- the seat ----------

# Your chair slid half a metre on the way: at the stop you still sit, right again. Then a step: you stand.
func _slid() -> void:
	_stand_at(sedan, Vector3(30, 0, land.zs[2] + LANE), -PI / 2)
	await _beside(sedan, 1.75)
	await _in(sedan)
	_stick(left, Vector2(0, 1))
	await _frames(START + 100)
	var still := player.head.position
	for i in 50:                             # it slides
		player.head.position = still + Vector3(.5, 0, 0) * (i + 1) / 50
		await _frames(1)
	_check(sedan.speed > 2 and player.seated and player.ride_on, "half a metre off the seat, on the way: you sit")
	await _nothing(sedan)
	await _frames(40)
	var off := player.head.global_position.distance_to(player.seat_eye)
	_check(player.seated and driver.car == sedan and off < WITHIN and player.seat_eye.distance_to(sedan.eye_point()) < WITHIN, "at the stop you still sit, your eye %.4f m from the seat's" % off)
	still = player.head.position
	for i in 40:
		player.head.position = still + Vector3(-.7, 0, 0) * (i + 1) / 40
		await _frames(1)
	await _frames(60)
	_check(not player.seated and driver.car == null, "a real step stands you up")
	player.head.position = Vector3(0, 1.6, 0)
	player.spawn(app.destinations.home, 0)
	sedan.go_home()
	await _frames(6)
	# By a squeeze, too, when it stands.
	await _beside(sedan)
	await _in(sedan)
	player.head.position += Vector3(.2, 0, 0)
	await _go(right, sedan.prop.to_global(sedan._one.SEAT_GRAB_LOCAL + Vector3(.05, -.2, .25)))
	await _grip(right, true)
	await _grip(right, false)
	await _frames(30)
	off = player.head.global_position.distance_to(sedan.eye_point())
	_check(player.seated and off < WITHIN, "a squeeze at the seat sets your view again (%.4f m)" % off)
	right.position = Vector3(.29, .94, -.1)
	# The other stick turns you, about your head.
	var yaw := player.global_rotation.y
	_stick(left, Vector2(0, -1))
	await _frames(10)
	_stick(right, Vector2(.9, 0))
	await _frames(12)
	_check(absf(rad_to_deg(angle_difference(yaw, player.global_rotation.y)) + player.turner.step_turn_angle) < .5 and player.head.global_position.distance_to(player.seat_eye) < WITHIN,
			"while one stick drives the other one looks round, %.0f degrees" % rad_to_deg(angle_difference(yaw, player.global_rotation.y)))
	await _nothing(sedan)
	await _out_home(sedan)


# No place to stand on either side: you get out behind it. Walls behind and before it, too: you stay in it, and the card says so.
func _no_room() -> void:
	await _beside(sedan)
	await _in(sedan)
	var walls: Array[StaticBody3D] = []
	for side: float in [-1.0, 1.0]:
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(.1, 2.5, 6)
		wall.add_child(shape)
		app.add_child(wall)
		wall.global_position = sedan.to_global(Vector3(side * 1.3, 1.3, 0))
		walls.append(wall)
	await _frames(4)
	await _out()
	var feet := sedan.to_local(player.body.global_position)
	_check(absf(feet.x) < .9 and feet.z > sedan._bumper(-1.0) + .3 and feet.z < sedan._bumper(-1.0) + .8, "no room beside it: you stand behind it, at %s" % feet)
	for wall in walls:
		wall.position.y += 50.0
	await _beside(sedan)
	await _in(sedan)
	for wall in walls:
		wall.position.y -= 50.0
	for way: float in [-1.0, 1.0]:
		var wall: StaticBody3D = walls[0].duplicate()
		app.add_child(wall)
		wall.rotation.y = PI / 2
		wall.global_position = sedan.to_global(Vector3(0, 1.3, sedan._bumper(way) - way * .4))
		walls.append(wall)
	await _frames(4)
	await _x()
	await _frames(40)
	_check(driver.car == sedan and player.seated and player.ride_on and sedan.stuck and sedan._line == sedan._lines[&"street"], "no room anywhere: you stay, and the card says how you get to the street")
	for wall in walls:
		wall.queue_free()
	await _frames(4)
	await _out()
	player.spawn(app.destinations.home, 0)
	await _frames(6)


# R from far away: in the black, the car with you in it stands at home.
func _home_from_far() -> void:
	_by_keys = true
	await _beside(sedan)
	await _in(sedan)
	_stand_at(sedan, Vector3(100, 0, land.zs[3] + LANE), -PI / 2)
	await _frames(6)
	await _tap_key(KEY_R)
	await _frames(70)
	_check(driver.car == sedan and player.seated and sedan.prop.global_transform.is_equal_approx(sedan.home) and player.head.global_position.distance_to(sedan.eye_point()) < WITHIN,
			"R, and the car stands at home with you in it")
	_check(Player.carried_speed() == Vector3.ZERO, "and nobody was flung")
	await _out()
	_by_keys = false


# "Tidy the house" on the open panel, far from home: the car goes home, and you stand beside it, the panel before you.
func _tidy_far() -> void:
	await _beside(sedan)
	await _in(sedan)
	_stand_at(sedan, Vector3(-20, 0, land.zs[3] + LANE), -PI / 2)
	app._show_menu(true)
	await _frames(6)
	var hung: Transform3D = player.head.global_transform.affine_inverse() * app.menu.global_transform
	app.panel.tidy.emit()
	await _frames(20)
	var to_eye: Transform3D = player.head.global_transform.affine_inverse()
	var off: float = (to_eye * app.menu.global_transform).origin.distance_to(hung.origin)
	var solid: float = (to_eye * app.menu.get_node("StaticBody3D").global_transform).origin.distance_to(hung.origin)
	var spot: Vector3 = sedan.exit_spot()
	var feet := player.body.global_position
	_check(driver.car == null and not player.seated and player.body.enabled and not app.get_meta("town_driving") and sedan.prop.global_transform.is_equal_approx(sedan.home)
			and Vector2(feet.x - spot.x, feet.z - spot.z).length() < WITHIN and Player.carried_speed() == Vector3.ZERO,
			"Tidy from far away, and the car stands at home, you beside it")
	_check(app.menu.visible and off < .01 and solid < .02, "the panel has come along, %.4f m from its place before you" % off)
	app._show_menu(false)
	player.spawn(app.destinations.home, 0)
	await _frames(6)


# ---------- one hand, resting hands, and what you forget ----------

# With one hand only, from the drive to the tavern. The left one has its own stick for the gas, and reaches over for the
# lever.
func _one_hand(c: XRController3D) -> void:
	var how := "the right hand alone" if c == right else "the left hand alone"
	var street: float = land.zs[2]
	await _beside(sedan)
	await _in(sedan)
	await _hold(sedan, [c])
	await _wake(sedan)
	_check(sedan.gear == -1, "%s: before the shut garage it chose R" % how)
	_met = 0
	_was = 0.0
	meter_start()
	var thuds := await _thuds_out(left if c == right else right)
	_check(thuds == 2, "%s: over the kerb, one thud for each axle (%d)" % [how, thuds])
	if c == right:
		await _change_gear()
	else:
		await _leave_wheel()
		await _pull_lever(sedan, 1, left)
		await _hold(sedan, [left])
	_check(sedan.gear == 1, "%s: the lever at D" % how)
	var tavern: float = land.zs[3]
	await _follow(sedan, _way([Vector2(sedan.global_position.x, sedan.global_position.z), Vector2(4, street + LANE), Vector2(-6, street - LANE),
			Vector2(land.xs[3] - LANE, street - LANE), Vector2(land.xs[3] - LANE, tavern + LANE), Vector2(0, tavern + LANE)], [3, 3, CORNER, CORNER]))
	var over := meter_stop(_limits(sedan))
	_check(over.is_empty() and _met == 0 and absf(sedan.global_position.z - tavern - LANE) < .4 and sedan.global_position.x > -4, "%s: to the tavern's street, at %s %s" % [how, sedan.global_position, over])
	_drove_well(how)
	await _leave_wheel()
	await _out_home(sedan)


# Out of the drive backwards. What the hand feels that is not on the wheel: that one feels no stop of it.
func _thuds_out(free: XRController3D) -> int:
	Haptics.clear_recorded()
	Haptics.recording = true
	await _back_out(sedan)
	Haptics.recording = false
	return Haptics.recorded.filter(func(p: Dictionary) -> bool: return p.hand == free and p.frequency == 142.0).size()


# More steps a second, and the kerb is still one kerb.
func _fast_headsets() -> void:
	var as_set := Engine.physics_ticks_per_second
	for hz: int in [90, 120, 144, 180]:
		Engine.physics_ticks_per_second = hz
		await _beside(sedan)
		await _in(sedan)
		await _hold(sedan, [right])
		await _wake(sedan)
		var thuds := await _thuds_out(left)
		_check(thuds == 2, "at %d steps a second: over the kerb, one thud for each axle (%d)" % [hz, thuds])
		await _leave_wheel()
		await _out_home(sedan)
	Engine.physics_ticks_per_second = as_set


# A tap, and it lies on the rim. From there one squeeze or one press works everything round it, and the wheel stays: you
# lift the hand off, and then it goes there. (Along the rim it would steer.)
func _resting(car: Node3D) -> void:
	var title: String = car.prop.name
	_stand_at(car, Vector3(30, 0, land.zs[2] + LANE), -PI / 2)
	await _beside(car, 1.75)
	await _in(car)
	var one: Node = car._one
	var pressed := [0]
	for button: PushButton in [one.headlight_button, one.washer_button]:
		button.pressed.connect(func(_c: XRController3D) -> void: pressed[0] += 1)
	for grip: Holdable in [car._key, car._lever, one.radio.volume]:
		await _rest_hand(car, right)
		var at: Vector3 = grip.part.global_position
		if grip == car._lever:
			at = grip.part.global_transform * (Vector3(.16, .005, .006) if car == sedan else Vector3(0, .155, -.03))
		await _go(right, at)
		await _grip(right, true)
		_check(app.grabber.held(right) == grip and absf(rad_to_deg(car.wheel.angle)) < 3.0, "%s: from its rest on the rim one squeeze takes the %s, the wheel turned %.2f degrees" % [title, grip.part.name, rad_to_deg(car.wheel.angle)])
		await _grip(right, false)
		right.position = Vector3(.29, .94, -.1)
		await _frames(6)
	for button: PushButton in [one.headlight_button, one.washer_button]:
		await _rest_hand(car, left)
		pressed[0] = 0
		var tip := left.global_position - Hands.fingertip(left)
		var before: Vector3 = button._out_at() - button._into * (button._face + .05)
		await _go(left, before + tip)
		await _go(left, before + button._into * (.05 + button.travel + .004) + tip, 8)
		await _go(left, before + tip, 8)
		_check(pressed[0] == 1 and app.grabber.held(left) == null and absf(rad_to_deg(car.wheel.angle)) < 3.0, "%s: and one press works the %s (%d), the wheel turned %.2f degrees" % [title, button.part.name, pressed[0], rad_to_deg(car.wheel.angle)])
		left.position = Vector3(-.29, .94, -.1)
		await _frames(6)
	await _rest_hand(car, right)
	await _go(right, _on_rim(car, right))
	for i in 20:
		_round[right] += deg_to_rad(1.0)
		right.global_position = _on_rim(car, right)
		await _frames(1)
	_check(absf(rad_to_deg(car.wheel.angle) - 20.0) < 2.0, "%s: back on the rim the resting hand steers again, %.1f degrees" % [title, rad_to_deg(car.wheel.angle)])
	await _grip(right, true)
	await _grip(right, false)
	car.wheel.show_at(0)
	right.basis = Basis.from_euler(Vector3(deg_to_rad(30), 0, 0))      # a finger lies on the stalk
	for tooth in 3:
		car._show_lever(tooth)
		for round_at: float in [-45, -30, -15, 0, 15, 30, 45]:
			_round[right] = deg_to_rad(round_at)
			right.global_position = _on_rim(car, right)
			await _frames(2)
			if app.grabber.nearest(right) != car.wheel:
				_check(false, "%s: at %.0f degrees on the rim, the lever at %d, the hand would take %s" % [title, round_at, tooth, app.grabber.nearest(right)])
	right.basis = Basis()
	await _out_home(car)


func _rest_hand(car: Node3D, c: XRController3D) -> void:
	car._steer = 0
	car.wheel.show_at(0)
	_round[c] = 0.0 if c == right else PI
	await _go(c, _on_rim(car, c))
	await _grip(c, true)
	await _grip(c, false)
	await _frames(4)
	_check(car.wheel.held_by(c) and app.grabber.is_latched(c), "after a tap the %s hand rests on it" % ["left", "right"][int(c == right)])
	await _go(c, c.global_position + car.wheel._straight().basis.z * .07, 6)


# Resting arms sink a little, and lie wide of the rim or before it. They come 6 cm nearer to you, go back to where they
# were, and steer on. The first few millimetres tell the wheel that they do.
func _hands_come_back(car: Node3D) -> void:
	_stand_at(car, Vector3(30, 0, land.zs[2] + LANE), -PI / 2)
	await _beside(car, 1.75)
	await _in(car)
	await _steer_after_a_dip(car, car.prop.name)
	await _out_home(car)


func _steer_after_a_dip(car: Node3D, title: String) -> void:
	for lies: Vector2 in [Vector2.ZERO, Vector2(.035, 0), Vector2(.05, 0), Vector2(.03, .02), Vector2(0, .035)]:
		for c: XRController3D in [right, left]:
			await _rest_hand(car, c)
		_outside = lies.x
		var before: Vector3 = car.wheel._straight().basis.z * lies.y
		for c: XRController3D in [right, left]:
			await _go(c, _on_rim(car, c) + before)
		var from: float = car.wheel.angle
		for i in 40:
			for c: XRController3D in [right, left]:
				_round[c] += deg_to_rad(1.5)
				c.global_position = _on_rim(car, c) + before
			await _frames(1)
		var turned := rad_to_deg(car.wheel.angle - from)
		_check(turned > 55.0 and turned < 61.0 and absf(from) < deg_to_rad(3.0) and car.wheel.hands_on() == 2,
				"%s: hands that rest %.1f cm wide of the rim and %.1f before it come off and back, then go 60 degrees round: %.1f" % [title, lies.x * 100, lies.y * 100, turned])
		_outside = 0.0
		for c: XRController3D in [right, left]:
			app.grabber.release(c)
		left.position = Vector3(-.29, .94, -.1)
		right.position = Vector3(.29, .94, -.1)
		await _frames(6)


# The red car's wheel is the same one.
func _red_wheel() -> void:
	var red: Node3D = app.car
	player.head.rotation = Vector3.ZERO
	player.spawn(red.to_global(Vector3(-1.4, 0, -.1)), 0)
	await _frames(12)
	await _x()
	await _frames(60)
	_check(red.driving, "in the red car")
	await _steer_after_a_dip(red, "the red car")
	await _x()
	await _frames(60)
	_check(not red.driving, "and out")
	player.spawn(app.destinations.home, 0)
	await _frames(6)


# The volume, the key and the end of the sedan's lever lie within a few centimetres. A hand never comes to the very middle,
# nor level. It gets the one it goes to.
func _side_by_side(car: Node3D) -> void:
	var title: String = car.prop.name
	_stand_at(car, Vector3(30, 0, land.zs[2] + LANE), -PI / 2)
	await _beside(car, 1.75)
	await _in(car)
	var volume: Knob = car._one.radio.volume
	var knob: Vector3 = car._lever.part.global_transform * (Vector3(.16, .005, .006) if car == sedan else Vector3(0, .155, -.03))
	for grip: Holdable in [volume, car._key, car._lever]:
		var wrong := []
		for pitch: float in [-40, -20, 0, 20]:
			right.basis = Basis.from_euler(Vector3(deg_to_rad(pitch), 0, 0))
			for x: float in [-.02, 0, .02]:
				for y: float in [-.02, 0, .02]:
					for z: float in [0, .02, .04]:
						if grip != volume and Vector3(x, y, z) != Vector3.ZERO:
							continue
						right.global_position = (knob if grip == car._lever else grip.part.global_position) + car.prop.global_basis * Vector3(x, y, z)
						await _frames(2)
						await _grip(right, true)
						var got: Holdable = app.grabber.held(right)
						if got != grip:
							wrong.append([pitch, x, y, z, got.part.name if got else &"nothing"])
						await _grip(right, false)
		_check(wrong.is_empty(), "%s: a hand at the %s gets it, however it comes (%d other) %s" % [title, grip.part.name, wrong.size(), wrong.slice(0, 5)])
		car._show_lever(0)
		car.gear = 0
	right.basis = Basis()
	right.position = Vector3(.29, .94, -.1)
	await _out_home(car)


# Real hands go wide of the rim. From stop to stop nothing else feels them.
func _hands_outside(car: Node3D) -> void:
	_stand_at(car, Vector3(30, 0, land.zs[2] + LANE), -PI / 2)
	await _beside(car, 1.75)
	await _in(car)
	var pressed := []
	for button: PushButton in car.prop.find_children("*", "PushButton", true, false):
		button.pressed.connect(func(_c: XRController3D) -> void: pressed.append(button.part.name))
	await _hold(car, [right, left])
	for wide: float in [.05, .1, .15]:
		_outside = wide
		for to: float in [1.0, -1.0, 0.0]:
			for i in 3 * Engine.physics_ticks_per_second:
				_turn_to(car, to)
				await get_tree().physics_frame
			_check(absf(car.wheel.angle + to * car.WHEEL_LOCK) < .02 and car.wheel.hands_on() == 2, "%s: hands %.2f m wide of the rim turn it to %.0f degrees" % [car.prop.name, wide, rad_to_deg(car.wheel.angle)])
	_outside = 0.0
	_check(pressed.is_empty(), "%s: and press nothing on the way %s" % [car.prop.name, pressed])
	# Set anew, a hand never has to go to the top or the bottom.
	await _leave_wheel()
	for i in 4:
		await _hold(car, [right])
		var from := absf(car.wheel.angle)
		for k in 40:
			_round[right] -= deg_to_rad(1.0)
			right.global_position = _on_rim(car, right)
			await _frames(1)
		_check(absf(car.wheel.angle) - from > deg_to_rad(29), "%s: stroke %d, set anew: %.0f degrees" % [car.prop.name, i + 1, rad_to_deg(car.wheel.angle)])
		await _leave_wheel()
	await _out_home(car)


# The lever stays while the car rolls. The key does not.
func _on_the_way(car: Node3D) -> void:
	var title: String = car.prop.name
	_stand_at(car, Vector3(30, 0, land.zs[2] + LANE), -PI / 2)
	await _beside(car, 1.75)
	await _in(car)
	await _hold(car, [left])
	await _wake(car)
	_check(car.gear == 1, "%s: with room both ways it chooses D" % title)
	Haptics.clear_recorded()
	Haptics.recording = true
	_press_pedals(1.0)
	await _frames(60)
	_check(Haptics.recorded.is_empty(), "%s: setting off, the hands feel no hum" % title)
	_check(car.speed > 1.0 and car._pedals[0].rotation.x > .95 * car.PRESSED.x and car._pedals[1].rotation.x < .01, "%s: it goes, the gas pedal %.0f degrees down" % [title, rad_to_deg(car._pedals[0].rotation.x)])
	await _pull_lever(car, -1)
	Haptics.recording = false
	var thuds := Haptics.recorded.filter(func(p: Dictionary) -> bool: return p.hand == right and p.frequency == 142.0).size()
	_check(car.gear == 1 and is_equal_approx(car._lever.angle, car.TOOTH * 2) and thuds == 1, "%s: at %.1f m/s the lever stays at D, with %d thud" % [title, car.speed, thuds])
	await _go(right, car._key.part.global_position)
	await _grip(right, true)
	await _twist(right, -55.0)
	await _grip(right, false)
	right.basis = Basis()
	right.position = Vector3(.29, .94, -.1)
	var fast: float = car.speed
	_check(car.state == car.PARKED and car._key.angle == 0.0, "%s: the key turned off at %.1f m/s" % [title, fast])
	await _frames(40)
	_check(car.speed < fast - .4 and car.rolling and car.state == car.PARKED, "%s: with the gas still held it rolls out, %.1f m/s" % [title, car.speed])
	_press_pedals(0.0)
	await _frames(3)
	_press_pedals(1.0)
	await _frames(START + 60)
	_check(car.state == car.READY and car.speed > fast, "%s: the next pull starts it on the way, %.1f m/s" % [title, car.speed])
	# Beside the volume and before it, where the key is not far.
	var volume: Knob = car._one.radio.volume
	volume.turn_to(volume.high * .5)
	var loud := volume.angle
	await _go(right, volume.part.global_position + car.prop.global_basis * Vector3(.02, 0, .02))
	await _grip(right, true)
	await _twist(right, -52.0)
	await _grip(right, false)
	right.basis = Basis()
	right.position = Vector3(.29, .94, -.1)
	_check(car.state == car.READY and car.gear == 1 and volume.angle != loud, "%s: at %.1f m/s a hand turns the volume from %.0f to %.0f degrees, and the engine runs on" % [title, car.speed, rad_to_deg(loud), rad_to_deg(volume.angle)])
	volume.turn_to(0)
	_press_pedals(-1.0)
	await _frames(20)
	_check(car._pedals[1].rotation.x > .95 * car.PRESSED.y and car._pedals[0].rotation.x < .01, "%s: the brake pedal goes down" % title)
	for i in 72 * 8:
		if car.speed == 0.0:
			break
		await _frames(1)
	_press_pedals(0.0)                   # or the next car goes back by that stick
	await _leave_wheel()
	await _x()
	await _frames(70)
	_check(driver.car == null and car.state == car.PARKED and car._key.angle == 0.0 and car.gear == 0 and car._lever.angle == 0.0 and absf(car._needle.rotation.z - 2.16) < .0001 and car._feet == Vector2.ZERO,
			"%s: out of it, the key is at OFF, the lever at P, the needle at 0, the pedals up" % title)
	player.spawn(app.destinations.home, 0)
	_go_home(car)
	await _frames(6)


# Doors open, no key, the lever at P. You pull the trigger.
func _forgotten() -> void:
	for held: bool in [false, true]:
		await _beside(sedan)
		for door: Door in sedan._one.doors:
			door.set_angle(door.high if door.high > -door.low else door.low)
		await _in(sedan)
		await _hold(sedan, [right, left])
		var from := sedan.global_position
		_press_pedals(1.0)
		var shut := -1
		var ready := -1
		for i in 72 * 4:
			await _frames(1)
			if shut < 0 and sedan.leaves.all(func(leaf: Hinge) -> bool: return leaf.body.freeze and absf(leaf.angle()) < Hinge.LATCHED):
				shut = i
			if ready < 0 and sedan.state == sedan.READY:
				ready = i
		_check(shut > 0 and ready > shut and sedan.gear == -1 and sedan._line == sedan._lines[&"ready"] and sedan.global_position == from and sedan.speed == 0,
				"forgotten: shut after %.2f s, started after %.2f s, R, and it says so and stands" % [shut / 72.0, ready / 72.0])
		if held:
			await _frames(72 * 6)
			_check(sedan.global_position == from and sedan.speed == 0 and not sedan.rolling, "the trigger held for ten seconds: it still stands")
		_press_pedals(0.0)
		await _frames(4)
		_press_pedals(1.0)
		await _frames(30)
		_check(sedan.speed < -.3, "the second pull goes, back, at %.1f m/s" % sedan.speed)
		await _nothing(sedan)
		await _leave_wheel()
		await _out_home(sedan)
	# A door in your own hand: it ticks there, and the car waits for it.
	_stand_at(sedan, Vector3(30, 0, land.zs[2] + LANE), -PI / 2)
	await _beside(sedan, 1.75)
	await _in(sedan)
	var door := _front_door(sedan)
	var pull := door.part.find_child("inner pull", true, false) as Node3D
	await _go(left, pull.global_position)
	await _grip(left, true)
	await _swing(left, door, left.global_position, 35.0 * (1.0 if door.high > -door.low else -1.0))
	sedan.opened_inside = false
	var stood := sedan.global_position
	Haptics.clear_recorded()
	Haptics.recording = true
	_stick(right, Vector2(0, 1))
	await _frames(72 * 2)
	Haptics.recording = false
	var ticks := [left, right].map(func(c: XRController3D) -> int: return Haptics.recorded.filter(func(p: Dictionary) -> bool: return p.hand == c).size())
	_check(sedan.global_position == stood and sedan._line == sedan._lines[&"door"] and ticks[0] in [3, 4] and ticks[1] == 0, "a door in your hand: the car waits, %s ticks in 2 s in left and right" % [ticks])
	await _swing(left, door, left.global_position, -rad_to_deg(door.angle()))
	await _grip(left, false)
	await _frames(START + 60)
	_check(sedan.speed > .5 and door.bolted, "shut by you it goes on by itself, %.1f m/s" % sedan.speed)
	left.position = Vector3(-.29, .94, -.1)
	await _nothing(sedan)
	await _out_home(sedan)


# The first pull is let go long before the car is ready. What it began goes on, and the second pull drives off.
func _short_pulls() -> void:
	for pull: float in [.1, .3, .6, .9]:
		for open: bool in [false, true]:
			await _beside(sedan)
			for door: Door in sedan._one.doors:
				if open:
					door.set_angle(door.high if door.high > -door.low else door.low)
			await _in(sedan)
			await _hold(sedan, [right, left])
			var from := sedan.global_position
			_press_pedals(1.0)
			await _frames(roundi(pull * 72))
			_press_pedals(0.0)
			await _frames(72 * (4 if open else 2))
			var how := "a first pull of %.1f s, the doors %s" % [pull, "open" if open else "shut"]
			_check(sedan.state == sedan.READY and sedan.gear == -1 and sedan._line == sedan._lines[&"ready"] and sedan.global_position == from, "%s: it starts, chooses R, says so and stands" % how)
			_press_pedals(1.0)
			await _frames(36)
			_check(sedan.speed < -.3, "%s: the second one goes, %.1f m/s" % [how, sedan.speed])
			await _nothing(sedan)
			await _leave_wheel()
			await _out_home(sedan)
	# Then you want to do it yourself: nothing takes the key out of your hand.
	await _beside(sedan)
	for door: Door in sedan._one.doors:
		door.set_angle(door.high if door.high > -door.low else door.low)
	await _in(sedan)
	await _hold(sedan, [left])
	_press_pedals(1.0)
	await _frames(10)
	_press_pedals(0.0)
	await _go(right, sedan._key.part.global_position)
	await _grip(right, true)
	await _frames(72 * 3)
	_check(app.grabber.held(right) == sedan._key and sedan.state == sedan.PARKED and sedan._key.angle == 0.0, "a short pull, and a hand that takes the key before it turns keeps it")
	await _grip(right, false)
	await _leave_wheel()
	await _out_home(sedan)


# Something tall in the trunk holds its lid open.
func _tall_box() -> void:
	_stand_at(sedan, Vector3(30, 0, land.zs[2] + LANE), -PI / 2)
	await _beside(sedan, 1.75)
	var lid: Hinge
	for one: Hinge in sedan._one.lids:
		if one != sedan._hood:
			lid = one
	lid.set_angle(lid.high if lid.high > -lid.low else lid.low)
	var box := _find("breakfast stool north")
	await _lay(box, sedan.prop.global_transform * Transform3D(Basis(), Vector3(0, .47 + box.box.size.y * .5, 1.75)))
	await _in(sedan)
	await _hold(sedan, [right])
	var from := sedan.global_position
	var told := 0
	var line: Label3D = null
	_press_pedals(1.0)
	for i in 72 * 6:
		await _frames(1)
		if sedan._line != line and sedan._line == sedan._lines[&"trunk"]:
			told += 1
		line = sedan._line
	_check(sedan.global_position == from and sedan.state == sedan.PARKED and sedan._key.angle == 0.0 and told == 1 and absf(rad_to_deg(lid.angle())) > 15,
			"%.2f m tall in the trunk: no start, the card says it once (%d), the lid stands at %.0f degrees" % [box.box.size.y, told, rad_to_deg(lid.angle())])
	_press_pedals(0.0)
	await _frames(6)
	_press_pedals(1.0)
	await _frames(10)
	_press_pedals(0.0)
	await _frames(72 * 3)
	_check(sedan.state == sedan.PARKED and sedan._line == sedan._lines[&"trunk"] and not sedan._called, "a short pull ends there as well, and the card says why")
	box.tidy()
	await _frames(6)
	await _wake(sedan)
	_check(lid.body.freeze and absf(lid.angle()) < 1e-6, "out of it, and the trunk shuts and the car starts")   # bolted. The car is not quite level here, and that angle has a rounding
	_press_pedals(1.0)
	await _frames(60)
	_check(sedan.speed > 1.0, "and goes, %.1f m/s" % sedan.speed)
	await _nothing(sedan)
	await _leave_wheel()
	await _out_home(sedan)


# ---------- soft, gentle, and when nobody drives ----------

# Set down there, its nose that way, and rolling at once. The stick holds the speed. Then `metres` on. In `_worst` is
# what your eye felt. `step_up`: m/s2 up or down over one step.
func _roll(car: Node3D, at: Vector3, yaw: float, fast: float, metres: float) -> void:
	_stand_at(car, at, yaw)
	var from := car.global_position
	_stick(left, Vector2(0, fast / car.top * .86 + .14))
	car.speed = fast
	await get_tree().physics_frame
	await get_tree().physics_frame
	meter_start()
	_met = 0
	_was = 0.0
	for i in Engine.physics_ticks_per_second * 30:
		await get_tree().physics_frame
		if car.global_position.distance_to(from) > metres or car.speed == 0.0:
			break
	meter_stop({})
	var hz := float(Engine.physics_ticks_per_second)
	_worst.step_up = 0.0
	for i in range(2, _eyes.size()):
		_worst.step_up = maxf(_worst.step_up, absf(_eyes[i].y - 2.0 * _eyes[i - 1].y + _eyes[i - 2].y) * hz * hz)


# In it, somewhere on a free street, and the engine runs.
func _in_and_awake(car: Node3D) -> void:
	_stand_at(car, Vector3(-20, 0, land.zs[3] + LANE), -PI / 2)
	await _beside(car, 1.75)
	await _in(car)
	_stick(left, Vector2(0, 1))
	await _frames(START + 30)
	await _nothing(car)


# Through the gutter and up the kerb onto a lawn, straight and askew, and down again. For each: x, which street, and where
# the nose points. The first kerb is dropped for a crossing: 1 cm. The others stand 14 cm high.
const KERBS := [[-125.0, 1, PI], [-120.0, 1, PI + .5], [-190.0, 2, PI], [-221.0, 1, PI], [-190.0, 2, 0.0]]

func _kerbs(car: Node3D) -> void:
	await _in_and_awake(car)
	var as_set := Engine.physics_ticks_per_second
	for hz: int in [72, 180]:
		Engine.physics_ticks_per_second = hz
		for fast: float in [3.0, 5.0, 8.0]:
			for spot: Array in KERBS:
				var yaw: float = spot[2]
				var at := Vector3(spot[0], 0, land.zs[spot[1]] + HALF_ROAD)
				var high: float = land.ground(at.x, at.z + .02) - land.ground(at.x, at.z - .01)
				await _roll(car, at + Basis(Vector3.UP, yaw).z * 5.0, yaw, fast, 10.0)
				_check(_worst.step_up < KERB_UP and _worst.side < 2.0 and _worst.tilt < .1 and _met == 0 and (high > .12 or spot == KERBS[0]), "%s %s a kerb of %.3f m at %.0f m/s, %.0f degrees askew, %d steps: the eye is lifted by %.2f m/s2, to the side %.2f, %.3f m off the seat"
						% [_title(car), "up" if yaw >= PI else "down", high, fast, rad_to_deg(fmod(yaw, PI)), hz, _worst.step_up, _worst.side, _worst.seat])
	Engine.physics_ticks_per_second = as_set
	await _roll(car, Vector3(108, 0, land.zs[4]), 0, car.top, 9.0)
	_check(_worst.step_up < 10.0 and _worst.seat < .45, "%s up the steepest bank as it drives off the road: the eye is lifted by %.2f m/s2, %.3f m off the seat" % [_title(car), _worst.step_up, _worst.seat])
	# No car gets there so fast any more: it slows on a lawn, and for the wall up there. The spring is tried without that.
	var slow: float = car.top_off_road
	car.top_off_road = car.top
	car._way.collision_mask = 0
	await _roll(car, Vector3(108, 0, land.zs[4]), 0, car.top, 9.0)
	car.top_off_road = slow
	car._way.collision_mask = car.SOLID
	_check(_worst.step_up < 10.0 and _worst.seat < .45 and _worst.seat > car.EYE_DEEP, "%s up the steepest bank at %.0f m/s: your eye sinks and is lifted again by %.2f m/s2, %.3f m off the seat, and never jumps" % [_title(car), car.speed, _worst.step_up, _worst.seat])
	_stick(left, Vector2.ZERO)


# Up and down the steepest street, as fast as it goes. And then to a stand there.
func _steepest(car: Node3D) -> void:
	var hill := Vector3.ZERO
	var most := 0.0
	for j in land.zs.size():
		for x in range(int(land.xs[0]) + 20, int(land.xs[-1]) - 20, 2):
			var rise: float = absf(land.along_avenue(j, x + 4) - land.along_avenue(j, x - 4))
			if rise > most:
				most = rise
				hill = Vector3(x, 0, land.zs[j])
	for way: float in [1.0, -1.0]:
		await _roll(car, hill + Vector3(way * -45, 0, way * LANE), way * -PI / 2, car.top, 50.0)
		_check(_worst.step_up < 6.0 and _worst.seat < .08 and _worst.tilt < .1 and _met == 0 and car.speed > car.top - .1, "%s on the steepest street, %.1f in 100, at %.0f m/s: the eye is lifted by %.2f m/s2, %.3f m off the seat"
				% [_title(car), most / 8 * 100, car.speed, _worst.step_up, _worst.seat])
		await _nothing(car)
		await _frames(90)
		var off := player.head.global_position.distance_to(car.to_global(car.eye))
		var stands := player.head.global_position
		await _frames(20)
		_check(off < .001 and player.head.global_position == stands, "%s: and as it stands there your eye is at the seat's, %.5f m off" % [_title(car), off])


# The menu, or the headset taken off, at full speed, the right trigger pulled. The left hand rests on the rim.
func _menu_open(car: Node3D) -> void:
	var title := _title(car)
	driver._flat = false                     # as in a headset: afterwards all must be let go once
	for how: String in ["squeezing", "resting", "off"]:
		_stand_at(car, Vector3(-20, 0, land.zs[3] + LANE), -PI / 2)
		for c: XRController3D in [left, right]:
			_round[c] = 0.0 if c == right else PI
			await _go(c, _on_rim(car, c))
			await _grip(c, true)
			if c == left or how == "resting":   # a tap, and it stays there
				await _grip(c, false)
		_with.assign([right])
		if car != app.car and car.gear != 1:
			await _wake(car)
		_press_pedals(1.0)
		await _frames(4)
		car.speed = car.top
		await _frames(4)
		meter_start()
		var from: float = car.speed
		if how == "off":
			driver.Controls.headset_off = true
		else:
			app._show_menu(true)
		var hung: Transform3D = player.head.global_transform.affine_inverse() * app.menu.global_transform
		var steps := 0
		while car.speed > 0.0 and steps < Engine.physics_ticks_per_second * 6:
			await get_tree().physics_frame
			steps += 1
		var took := float(steps) / Engine.physics_ticks_per_second
		var over := meter_stop({"brake": 5.1, "drift": WITHIN})
		_check(took < 3.0 and over.is_empty() and from > car.top - .3, "%s: %s at %.1f m/s, and it stands after %.2f s, slowed by %.2f m/s2 at most"
				% [title, "the headset comes off" if how == "off" else "the menu opens", from, took, _worst.brake])
		await _frames(40)
		if how != "off":
			var hangs: Transform3D = player.head.global_transform.affine_inverse() * app.menu.global_transform
			var solid: Transform3D = player.head.global_transform.affine_inverse() * app.menu.get_node("StaticBody3D").global_transform
			_check(hangs.origin.distance_to(hung.origin) < .01 and hangs.basis.z.angle_to(hung.basis.z) < .01 and solid.origin.distance_to(hangs.origin) < .02,
					"%s: the panel has come along, %.4f m from its place before you" % [title, hangs.origin.distance_to(hung.origin)])
		_check(car.wheel.held_by(right) == (how != "squeezing") and car.wheel.held_by(left), "%s: the right hand, %s, is %s the wheel, the left one still rests on it" % [title, "the headset off" if how == "off" else how, "on" if car.wheel.held_by(right) else "off"])
		app._show_menu(false)
		driver.Controls.headset_off = false
		if car != app.car and how != "squeezing":   # the red one asks the view itself whether there is a headset
			await _frames(40)
			_check(car.speed == 0.0, "%s: back again with the trigger still held, and it stands" % title)
			_press_pedals(0.0)
			await _frames(4)
			_press_pedals(1.0)
			await _frames(40)
			_check(car.speed > .3, "%s: let go and pulled again it goes, %.1f m/s" % [title, car.speed])
		_press_pedals(0.0)
		await _nothing(car)
		app.grabber.release_all()
		await _leave_wheel()
	driver._flat = true


# The headset comes off and lies on a table, turned aside: on the way, and as the car stands. That is nobody's head. Worn
# again you sit as before.
func _laid_down(car: Node3D) -> void:
	driver._flat = false
	var title := _title(car)
	for fast: float in [8.0, 0.0]:
		for table: Vector3 in [Vector3(.5, -.4, 0), Vector3(.9, -.5, .3)]:
			_stand_at(car, Vector3(-60, 0, land.zs[3] + LANE), -PI / 2)
			_stick(left, Vector2(0, 1) if fast else Vector2.ZERO)
			car.speed = fast
			await _frames(10)
			var worn := player.head.transform
			driver.Controls.headset_off = true
			for i in 60:
				player.head.position = worn.origin + table * (i + 1) / 60
				player.head.rotation.y = 1.8 * (i + 1) / 60
				await _frames(1)
			await _frames(200)
			_check(_sits_in(car) and car.speed == 0.0 and player.head.position.distance_to(worn.origin + table) < .001, "%s: the headset came off at %.0f m/s and lies %.1f m aside, and you still sit in it" % [title, fast, table.length()])
			player.head.transform = worn
			driver.Controls.headset_off = false
			_stick(left, Vector2.ZERO)
			await _frames(120)
			var off := player.head.global_position.distance_to(car.to_global(car.eye))
			var ahead := rad_to_deg((-player.head.global_basis.z).angle_to(-car.global_basis.z))
			_check(_sits_in(car) and off < WITHIN and ahead < 1.0, "%s: on again, your eye %.3f m from the seat's, looking ahead within %.1f degrees" % [title, off, ahead])
	if car != app.car:                       # and if you sit somewhere else by then, the seat comes to you
		var was := player.head.position
		driver.Controls.headset_off = true
		await _frames(10)
		player.head.position += Vector3(.5, 0, .2)
		driver.Controls.headset_off = false
		await _frames(120)
		_check(_sits_in(car) and player.head.global_position.distance_to(car.eye_point()) < WITHIN, "%s: on again half a metre further on, and you see from the seat" % title)
		player.head.position = was
		player.reseat(true)
		await _frames(30)
	driver._flat = true


# X at full speed: a soft brake, and you stand beside it.
func _out_at_speed(car: Node3D) -> void:
	await _roll(car, Vector3(-60, 0, land.zs[3] + LANE), -PI / 2, car.top, 10.0)
	var fast: float = car.speed
	meter_start()
	await _control(left, "ax_button", true)
	for i in 72 * 5:
		if car.speed == 0.0:
			break
		await _frames(1)
	var over := meter_stop({"brake": car.brake * .6 + .2, "up": KERB_UP})
	await _control(left, "ax_button", false)
	_stick(left, Vector2.ZERO)
	await _frames(60)
	_check(fast > car.top - .1 and over.is_empty() and not app.get_meta("town_driving"), "%s: X at %.1f m/s, slowed by %.2f m/s2 at most %s, and out" % [_title(car), fast, _worst.brake, over])


# On the way the headset is recentred: you stay in the seat. Then Y held: at the front door, and the car stands there.
func _elsewhere(car: Node3D) -> void:
	var title := _title(car)
	var tall: float = player.head.global_position.y - player.body.global_position.y
	await _in_and_awake(car)
	await _roll(car, Vector3(-60, 0, land.zs[3] + LANE), -PI / 2, 5.0, 5.0)
	var still := player.head.transform
	player.head.position += Vector3(.3, .1, -.2)
	player.head.rotation.y = .6
	app._recentred()
	await _frames(50)
	var ahead := rad_to_deg((-player.head.global_basis.z).angle_to(-car.global_basis.z))
	_check(_sits_in(car) and player.head.global_position.distance_to(car.eye_point()) < WITHIN and ahead < 1.0 and car.speed > 1.0, "%s: recentred at %.1f m/s, still in the seat, %.4f m off, looking ahead within %.2f degrees"
			% [title, car.speed, player.head.global_position.distance_to(car.eye_point()), ahead])
	tall += player.head.position.y - still.origin.y      # you stay where you sit in your real room
	_stick(left, Vector2.ZERO)              # the thumb is on Y now
	await _control(left, "by_button", true)
	for i in 72 * 2:
		await _frames(1)
		if not app.get_meta("town_driving"):
			break
	await _control(left, "by_button", false)
	var at := car.global_position
	await _frames(30)
	var feet := player.body.global_position
	var door: Vector3 = app.house.spawn_at
	_check(not _sits_in(car) and not player.seated and Player.carrier == null and Vector2(feet.x - door.x, feet.z - door.z).length() < .01 and absf(player.head.global_position.y - feet.y - tall) < .01,
			"%s: Y held, and you are at the front door, %.4f m off, your eyes %.3f m high, before %.3f" % [title, Vector2(feet.x - door.x, feet.z - door.z).length(), player.head.global_position.y - feet.y, tall])
	_check(car.speed == 0.0 and car.global_position == at and (car == app.car or car.gear == 0 and not car.rolling), "%s: it stands where you left it" % title)
	player.head.transform = still
	player.spawn(app.destinations.home, 0)
	_go_home(car)
	await _frames(6)


# You got in on your feet and then sat down on your real chair, further on. Out of the car you stand where there is room
# for you, and look on where you looked.
func _real_chair(car: Node3D) -> void:
	for recentred: bool in [true, false]:
		for moved: Vector3 in [Vector3(.8, -.35, 0), Vector3(1.5, -.35, 0), Vector3(0, -.35, -.8)]:
			if not recentred and car != app.car:     # there that is a step out of the seat
				continue
			await _in_and_awake(car)
			player.head.position += moved
			if recentred:
				app._recentred()
			await _frames(30)
			player.head.rotation.y = .5
			var looks := -player.head.global_basis.z
			var spot: Vector3 = car.exit_spot()
			await _out()
			var at := player.head.global_position
			_check(Vector2(at.x - spot.x, at.z - spot.z).length() < .07 and rad_to_deg(looks.angle_to(-player.head.global_basis.z)) < 1.0, "%s: your head %s further on in your room, %s, and out: %.3f m from the place with room, turned by %.1f degrees"
					% [_title(car), moved, "recentred" if recentred else "not recentred", Vector2(at.x - spot.x, at.z - spot.z).length(), rad_to_deg(looks.angle_to(-player.head.global_basis.z))])
			player.head.transform = Transform3D(Basis(), Vector3(0, 1.6, 0))
			await _frames(2)                     # the body turns back with it, or you would start askew
			player.spawn(app.destinations.home, 0)
			_go_home(car)
			await _frames(30)


# The page of the settings panel, and its switch.
func _page() -> void:
	var file := Settings.file
	Settings.file = "user://trip-test.cfg"   # not the player's own
	var panel: Menu = app.panel
	app._show_menu(true)
	_check(panel.tabs.size() == 6 and panel.tabs.has("Driving"), "the panel has six tabs %s" % [panel.tabs.keys()])
	panel.show_tab("Driving")
	await _frames(6)
	var room := Rect2(Vector2.ZERO, Menu.SIZE).grow(-8.0)
	var out := []
	for one: Control in panel.find_children("*", "Control", true, false):
		if one.is_visible_in_tree() and (one is Label or one is Button) and not room.encloses(one.get_global_rect()):
			out.append(one.text)
	for tab: Button in panel.tabs.values():
		if tab.get_theme_font("font").get_string_size(tab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tab.get_theme_font_size("font_size")).x > tab.size.x:
			out.append(tab.text)
	_check(out.is_empty() and panel.get_combined_minimum_size().y <= Menu.SIZE.y, "all of it is whole on the panel %s, the page %.0f high" % [out, panel.pages.Driving.get_combined_minimum_size().y])
	for on: bool in [true, false]:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.position = driver._switch.get_global_rect().get_center()
		press.global_position = press.position
		for down: bool in [true, false]:
			press.pressed = down
			panel.get_viewport().push_input(press.duplicate())
			await _frames(2)
		_check(app.settings.gentle == on and driver._switch.text == ("Gentle: on" if on else "Gentle: off") and [app.car.top, sedan.top, wagon.top] == ([6.0, 7.0, 7.0] if on else [8.0, 12.0, 12.0]),
				"one click: \"%s\", and the cars go %s m/s" % [driver._switch.text, [app.car.top, sedan.top, wagon.top]])
		app._show_menu(false)
		_check(Settings.new().gentle == on, "and it is saved")
		app._show_menu(true)
	app._show_menu(false)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.file))
	Settings.file = file


# The same trip, with the numbers of the gentle column, in the sedan by hand too. The other cars start on its place.
func _gentle(car: Node3D) -> void:
	driver.be_gentle(true)
	if car != sedan:
		_stand_at(sedan, Vector3(100, 0, land.zs[3] + LANE), -PI / 2)
		_stand_at(car, Vector3(PARKED.x, 0, PARKED.y), 0)
		await _frames(4)
	await _trip(false, [], car)
	if car == sedan:
		await _trip(false, [right, left])
	sedan.go_home()
	driver.be_gentle(false)
	await _frames(4)


# What the Driver and his car cost at full speed, in a picture of 90 a second.
func _cost() -> void:
	await _in_and_awake(sedan)
	var as_set := Engine.physics_ticks_per_second
	for hz: int in [72, 180]:
		Engine.physics_ticks_per_second = hz
		_stand_at(sedan, Vector3(-150, 0, land.zs[3] + LANE), -PI / 2)
		_stick(left, Vector2(0, 1))
		sedan.speed = sedan.top
		await _frames(4)
		driver.process_mode = Node.PROCESS_MODE_DISABLED     # the test calls it
		var spent := 0
		for i in hz * 6:
			await get_tree().physics_frame
			var began := Time.get_ticks_usec()
			driver._physics_process(1.0 / hz)
			spent += Time.get_ticks_usec() - began
		driver.process_mode = Node.PROCESS_MODE_INHERIT
		var each := spent / 1000.0 / 6 / 90
		_check(sedan.speed > sedan.top - .1 and (each < .6 or OS.get_name() != "macOS"), "driver and car at %.0f m/s, %d steps a second: %.3f ms a picture (%.0f us a step)" % [sedan.speed, hz, each, spent / 6.0 / hz])
	Engine.physics_ticks_per_second = as_set
	await _nothing(sedan)
	await _out_home(sedan)


# ---------- on a screen ----------

# One click each: the horn, the lamps. And a click on the rim stops nothing.
func _screen() -> void:
	_by_keys = true
	await _beside(sedan)
	await _in(sedan)
	var one: Node = sedan._one
	var honks: int = one.honks
	var lit: bool = one.headlights_on
	await _click(one.horn_button.part.global_position)
	_check(one.honks == honks + 1, "one click on the horn honks once (%d)" % (one.honks - honks))
	await _click(one.headlight_button.part.global_position)
	_check(one.headlights_on != lit, "one click switches the lamps")
	await _click(sedan.wheel.part.global_transform * Vector3(sedan.RIM, 0, 0))
	_key(KEY_S, true)
	await _frames(START + 50)
	_key(KEY_S, false)
	_check(sedan.speed < -.5, "after a click on the rim the keys still drive (%.1f m/s)" % sedan.speed)
	await _nothing(sedan)
	player.head.rotation = Vector3.ZERO
	await _out_home(sedan)
	await _frames(200)
	_check(not driver.is_physics_processing() and not app.car.is_physics_processing(), "and when all cars stand and nobody sits in one, nothing of it costs any time")
	_by_keys = false


# Look there and press the left button of the mouse for a tenth of a second.
func _click(at: Vector3) -> void:
	player.head.look_at(at)
	player.head.rotation.z = 0
	await _frames(3)
	for down: bool in [true, false]:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = down
		app.travel._input(press)
		await _frames(8)
	await _frames(20)
