# Things in a car come along. Milk on the seat, a crate and more in the trunk, one on the other, a book in the glove box:
# from the shop up a kerb, over a hill and round the corners home, and into the kitchen. Then what hands do with them on
# the way, the skateboard in the back, what comes in from outside, and home with all of it by B.
# --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/drive/cargo.gd
# HZ=180 before it: the same with 180 steps a second. PART=_shopping: only what is called so.
extends "res://tests/town/drive/trip.gd"

const SEAT := Vector3(.41, .588, .1)       # its middle beside the driver, in the car's own frame
const STAYS := .0005           # metres: that is rounding, 200 m from the middle of the town
const SETTLES := .01           # metres in the second after the car has stopped
const COUNTER := Vector3(8.3, .912, -4.1)        # in the kitchen, beside the toaster
const SMALL := .06             # metres across: the smallest thing it asks for a place,
const GRID := .04              # so far apart

var car: Node3D                # the one that is loaded
var _lay_at := {}              # thing -> where it lies in it,
var _off := 0.0                # and the worst corner of any of them off it


func run(the_app: Node) -> void:
	if OS.get_environment("HZ"):
		Engine.physics_ticks_per_second = int(OS.get_environment("HZ"))
	await _ready_all(the_app)
	car = sedan
	if OS.get_environment("PART"):
		for one in OS.get_environment("PART").split(","):
			await call(one)
	else:
		await _shopping()
		await _hands_on_the_way()
		await _held_bowl()
		await _wagon()
		await _skateboard()
		await _every_place()
		await _ends_of_the_cabin()
		await _out_of_the_garage()
		await _home_with_it()
		await _bowl_by_b()
		await _from_outside()
		await _thrown_out()
		await _tidy_on_the_way()
		await _nothing_rides()
		_trunk_is_heard()
	await _done()


func _physics_process(dt: float) -> void:
	super(dt)
	for thing: Carried in _lay_at:
		_off = maxf(_off, _apart(_in_car(thing), _lay_at[thing], thing.box))


func _in_car(thing: Carried) -> Transform3D:
	return car.prop.global_transform.affine_inverse() * thing.body.global_transform


# How far two corners of it are from where they were: it may not turn either.
func _apart(now: Transform3D, was: Transform3D, box: AABB) -> float:
	return maxf((now * box.position).distance_to(was * box.position), (now * box.end).distance_to(was * box.end))


# Let go a little above there and left alone until it sleeps: `at` is the middle of its underside, in the car.
func _put_down(thing: Carried, at: Vector3, turned := Basis()) -> void:
	var middle := thing.box.get_center()
	thing.body.global_transform = car.prop.global_transform * Transform3D(turned, at + Vector3.UP * .003) * Transform3D(Basis(), -Vector3(middle.x, thing.box.position.y, middle.z))
	thing.knock_free()
	await _asleep(thing)
	_check(thing.body.sleeping, "%s lies at %s" % [thing.body.name, _in_car(thing).origin])


func _asleep(thing: Carried) -> void:
	for i in 72 * 5:
		await _frames(1)
		if thing.body.sleeping:
			break


func _remember(things: Array[Carried]) -> void:
	_off = 0.0
	_lay_at.clear()
	for thing in things:
		_lay_at[thing] = _in_car(thing)
	meter_start()


# Off the gas, until it stands and rocks no more.
func _stops() -> void:
	await _nothing(car)
	for i in 72 * 3:
		if car.cargo.riders.is_empty() and car.cargo._passed.is_empty():
			break
		await _frames(1)


func _lid() -> Hinge:
	for one: Hinge in sedan._one.lids:
		if one != sedan._hood:
			return one
	return null


# At the kerb before the shop. The engine is cold.
func _at_shop() -> void:
	_stand_at(sedan, Vector3(100, 0, land.zs[2] - HALF_ROAD + 1.35), PI / 2)
	player.spawn(app.destinations.kwik, 0)
	await _frames(10)


func _away(pace: float) -> void:
	_stick(left, Vector2(0, 1))
	for i in 72 * 15:
		await _frames(1)
		if car.speed >= pace:
			break
	_check(car.speed >= pace, "%.1f m/s" % car.speed)


func _open(lid: Hinge) -> void:
	lid.set_angle(lid.high if lid.high > -lid.low else lid.low)


# Seven things: a crate, a box with soap on it and a bowl with a can in it, milk, and something to read. A crate stands
# across: its lid is low at the back. The lid stays open.
func _load() -> Array[Carried]:
	var crate := _find("aisle bottle crate")
	var box := _find("counter snack box")
	var soap := _find("aisle bath soap")
	var bowl := _find("mixing bowl")
	var can := _find("aisle soda can 1")
	var milk := _find("milk carton one")
	var paper := _find("rack magazine 5")
	_open(_lid())
	await _put_down(crate, Vector3(-.4, .473, 1.72), Basis(Vector3.UP, PI / 2))
	await _put_down(box, Vector3(0, .473, 1.74))
	await _put_down(soap, Vector3(0, .473 + box.box.size.y, 1.74))
	await _put_down(bowl, Vector3(.36, .473, 1.76))
	await _put_down(can, Vector3(.36, .473 + .03, 1.76))
	await _put_down(milk, SEAT)
	await _put_down(paper, Vector3(.443, .6555, -.48), Basis(Vector3.UP, PI / 2))
	_check((_in_car(can) * can.box).position.y < .52 and (_in_car(paper) * paper.box).end.z < -.44, "the can is in the bowl, the magazine in the glove box")
	return [crate, box, soap, bowl, can, milk, paper]


func _shopping() -> void:
	await _at_shop()
	var all := await _load()
	var box := all[1]
	var soap := all[2]
	var lid := _lid()
	await _beside(sedan)
	await _in(sedan)
	_full_costs()
	await _frames(72)                        # that woke them
	_remember(all)
	await _away(4.0)
	_check(_off < STAYS and lid.angle() == 0.0 and sedan.cargo.riders.size() == 7 and all.all(func(t: Carried) -> bool: return t.body.freeze), "the trunk has shut over them, and seven things ride along (%d), the first metres %.5f m off" % [sedan.cargo.riders.size(), _off])
	var spot: Array = KERBS[2]
	_off = 0.0
	await _roll(sedan, Vector3(spot[0], 0, land.zs[spot[1]] + HALF_ROAD) + Basis(Vector3.UP, spot[2]).z * 5.0, spot[2], 5.0, 10.0)
	_check(_off < STAYS and _met == 0 and _worst.up > .5, "up a kerb at 5 m/s, the body rocks: %.5f m off" % _off)
	var hill := _hill()
	_off = 0.0
	await _roll(sedan, hill + Vector3(-45, 0, LANE), -PI / 2, sedan.top, 50.0)
	var entry: Dictionary = app.house.view._entry_of[box]
	_check(entry.at == "" and entry.shown and entry.thing.can_process(), "no room has the box on the way: it is drawn")
	_check(_off < STAYS and _met == 0, "over the steepest hill at %.1f m/s: %.5f m off" % [sedan.speed, _off])
	var street: float = land.zs[2]
	var from := Vector2(30, land.zs[3] + LANE)
	_stand_at(sedan, Vector3(from.x, 0, from.y), -PI / 2)
	_off = 0.0
	_met = 0
	_was = 0.0
	meter_start()
	await _follow(sedan, _way([from, Vector2(land.xs[4] + LANE, from.y), Vector2(land.xs[4] + LANE, street - LANE), Vector2(30, street - LANE),
			Vector2(24, street + .4), Vector2(PARKED.x, street + .4), PARKED + Vector2(0, -1.49)], [CORNER, CORNER, 3, 3, INTO_DRIVE]))
	meter_stop({})
	_check(_off < STAYS and _met == 0 and _worst.side > 2.9 and Vector2(sedan.global_position.x, sedan.global_position.z).distance_to(PARKED) < 1.5,
			"round the corners at %.2f m/s2 and home, to %s: %.5f m off" % [_worst.side, sedan.global_position, _off])
	await _stops()
	_check(sedan.cargo.riders.is_empty() and all.all(func(t: Carried) -> bool: return t.body.sleeping and not t.body.freeze), "it stands, and all of it is loose again and sleeps")
	await _frames(72)
	_check(_off < SETTLES and all.all(func(t: Carried) -> bool: return t.body.sleeping), "a second later: %.5f m off, and still asleep" % _off)
	_lay_at.clear()
	await _out()
	# The box out from under the soap.
	_open(lid)
	player.spawn(sedan.to_global(Vector3(0, 0, 3.4)), sedan.global_rotation.y)
	await _frames(6)
	right.global_position = box.body.global_transform * box.box.get_center()
	app.grabber.take(right, box)
	await _go(right, right.global_position + sedan.global_basis * Vector3(0, .6, .5), 60)
	await _frames(72)
	var rests := _in_car(soap)
	_check(box.holder == right and (rests.origin.y < .5 or soap.body.global_position.distance_to(box.body.global_position) < .3), "the box lifted out: the soap on it does not hang in the air, it is at %s" % rests.origin)
	await _kitchen(box)
	lid.set_angle(0)
	for thing in all:
		thing.tidy()
	_go_home(sedan)
	await _frames(6)


# What a full trunk costs: to look what lies there, and each step on the way.
func _full_costs() -> void:
	var began := Time.get_ticks_usec()
	car.cargo.gather()
	var finds := Time.get_ticks_usec() - began
	var many: int = car.cargo.riders.size()
	var stood: Vector3 = car.prop.position
	began = Time.get_ticks_usec()
	for i in 100:
		car.prop.position.y = stood.y + .0001 * (i % 2)
		car.cargo.go(0)
	var step := (Time.get_ticks_usec() - began) / 100.0
	car.prop.position = stood
	car.cargo.go(0)
	began = Time.get_ticks_usec()
	car.cargo.let_out()
	_check(finds < 2000 and step < 200, "%d things: found in %d us, a step %.0f us with the car's own, let out in %d us" % [many, finds, step, Time.get_ticks_usec() - began])


# As _steepest() finds it.
func _hill() -> Vector3:
	var hill := Vector3.ZERO
	var most := 0.0
	for j in land.zs.size():
		for x in range(int(land.xs[0]) + 20, int(land.xs[-1]) - 20, 2):
			var rise: float = absf(land.along_avenue(j, x + 4) - land.along_avenue(j, x - 4))
			if rise > most:
				most = rise
				hill = Vector3(x, 0, land.zs[j])
	return hill


# From the trunk onto the counter. It belongs to the kitchen from then on, until Tidy.
func _kitchen(box: Carried) -> void:
	var view: RoomView = app.house.view
	var entry: Dictionary = view._entry_of[box]
	await _go(right, player.to_global(Vector3(.29, 1.2, -.35)), 40)
	player.spawn(Vector3(COUNTER.x, 0, COUNTER.z + 1.0), 0)
	await _frames(10)
	_check(box.holder == right, "with the box into the kitchen")
	var over := right.global_position + COUNTER + Vector3.UP * (box.box.size.y * .5 + .02) - box.body.global_transform * box.box.get_center()
	await _go(right, over + Vector3(0, .3, .4), 30)      # not through what stands there
	await _go(right, over + Vector3(0, .3, 0), 30)
	await _go(right, over, 30)
	await _frames(20)
	app.grabber.release(right)
	await _asleep(box)
	await _frames(60)
	view.settle()
	var at := box.body.global_position
	_check(box.body.sleeping and absf(at.y - COUNTER.y) < .02 and entry.at == "kitchen" and entry.shown and not entry.flying, "it stands on the counter, at %s, in the %s" % [at, entry.at])
	_check(box.can_process() and box.body.can_process() and not (app.house._solids as Node).find_child("Loose aisle soap jug 2", true, false).get_meta("holdable").can_process(), "it is awake there, while the shop rests")
	player.spawn(app.destinations.square, 0)
	await _frames(60)
	view.settle()
	_check(not entry.shown, "and is not drawn when the kitchen is not")
	player.spawn(app.destinations.home, 0)
	await _frames(10)
	app.tidy()
	await _frames(10)
	_check(entry.at == "kwik" and box.body.freeze and box.body.global_transform.is_equal_approx(box._home), "Tidy: it is back in the shop")


# A bowl with a piece of soap in it, a box of snacks beside it and a can on that, and a hand that is free.
func _hands_on_the_way() -> void:
	await _in_and_awake(sedan)
	var bowl := _find("mixing bowl")
	var soap := _find("aisle bath soap")
	var snack := _find("counter snack box")
	var can := _find("aisle soda can 1")
	await _put_down(bowl, SEAT + Vector3(-.02, 0, -.12))
	await _put_down(soap, SEAT + Vector3(-.02, .05, -.12))
	await _put_down(snack, SEAT + Vector3(-.02, 0, .1))
	await _put_down(can, SEAT + Vector3(-.02, snack.box.size.y, .1))
	_remember([bowl, soap, snack, can] as Array[Carried])
	await _away(8.0)
	_check(_off < STAYS and sedan.cargo.riders.size() == 4, "four things ride on the seat (%d), %.5f m off" % [sedan.cargo.riders.size(), _off])
	_lay_at.clear()
	# Taken up: the soap comes with the bowl.
	var lies := bowl.body.global_transform.affine_inverse() * soap.body.global_transform
	await _go(right, bowl.body.global_transform * Vector3(-bowl.box.size.x * .5, bowl.box.size.y * .8, 0) - right.global_basis * Hands.GRIP, 20)
	app.grabber.take(right, bowl)
	await _frames(2)
	_check(bowl.holder == right and soap.seat == bowl and sedan.cargo.riders.size() == 2, "a hand takes the bowl at %.1f m/s, and the soap in it comes with it" % sedan.speed)
	var held := 0.0
	var slips := 0.0
	var at := right.position
	_stick(left, Vector2(-.5, .4))
	for i in 72 * 2:
		right.position = at + Vector3(0, .15, 0) * smoothstep(0.0, 40.0, i)
		await _frames(1)
		held = maxf(held, _apart(bowl.body.global_transform.affine_inverse() * soap.body.global_transform, lies, soap.box))
		slips = maxf(slips, bowl.body.global_position.distance_to(bowl._wanted_pose().origin))
	_check(sedan.speed > 2.0 and held < .002 and slips < .12 and _in_car(bowl).origin.y > .68, "lifted, and through a bend: the soap %.5f m off in the bowl, the bowl %.3f m from the hand at most" % [held, slips])
	# Down again, beside the box.
	right.position = at + Vector3(0, .05, 0)
	await _frames(20)
	app.grabber.release(right)
	await _frames(40)
	var rests := _in_car(bowl)
	_check(bowl.body.freeze and soap.seat == bowl and rests.origin.y < .64 and _apart(bowl.body.global_transform.affine_inverse() * soap.body.global_transform, lies, soap.box) < .002, "let go it stands on the seat again, at %s, the soap in it" % rests.origin)
	# The box from under the can.
	app.grabber.take(right, snack)
	await _frames(2)
	_check(snack.holder == right and can.seat == snack and sedan.cargo.riders.size() == 1, "a hand takes the box, and the can on it comes with it")
	app.grabber.release(right)
	await _frames(40)
	# The soap alone, and back into the bowl.
	app.grabber.take(right, soap)
	await _frames(20)
	_check(soap.holder == right and soap.seat == null and bowl.holder == null and _apart(_in_car(bowl), rests, bowl.box) < STAYS, "a hand takes the soap out of the bowl, and the bowl stays")
	right.global_position += bowl.body.global_transform * (bowl.box.get_center() + Vector3.UP * .12) - soap.body.global_transform * soap.box.get_center()
	await _frames(20)
	app.grabber.release(right)
	await _frames(40)
	var in_bowl := bowl.body.global_transform.affine_inverse() * (soap.body.global_transform * soap.box.get_center())
	_check(soap.body.freeze and bowl.box.has_point(in_bowl) and not soap.broken, "and lets it go over the bowl: it lies in there, at %s" % in_bowl)
	_remember([bowl, soap, snack, can] as Array[Carried])
	await _stops()
	await _frames(72)
	_check(_off < SETTLES and [bowl, soap, snack, can].all(func(t: Carried) -> bool: return t.seat == null and not t.body.freeze) and sedan.cargo._with_held.is_empty(), "a second after the stop all four are loose, %.5f m off" % _off)
	_lay_at.clear()
	# Standing, the soap lies in the bowl by its weight alone.
	app.grabber.take(right, bowl)
	await _go(right, right.global_position + Vector3.UP * .1, 30)
	in_bowl = bowl.body.global_transform.affine_inverse() * (soap.body.global_transform * soap.box.get_center())
	_check(bowl.holder == right and soap.seat == null and bowl.box.grow(.02).has_point(in_bowl), "lifted now, the bowl carries the soap by itself, at %s" % in_bowl)
	app.grabber.release(right)
	await _frames(40)
	for thing: Carried in [bowl, soap, snack, can]:
		thing.tidy()
	await _out_home(sedan)


func _take_bowl() -> void:
	var bowl := _find("mixing bowl")
	var soap := _find("aisle bath soap")
	await _put_down(bowl, SEAT + Vector3(-.02, 0, -.05))
	await _put_down(soap, SEAT + Vector3(-.02, .05, -.05))
	await _go(right, bowl.body.global_transform * Vector3(-bowl.box.size.x * .5, bowl.box.size.y * .8, 0) - right.global_basis * Hands.GRIP, 20)
	app.grabber.take(right, bowl)
	await _go(right, right.global_position + Vector3.UP * .12, 40)
	await _frames(40)
	_check(bowl.holder == right and soap.seat == null, "a bowl in the hand, a piece of soap in it")


# The bowl is in your hand as you set off.
func _held_bowl() -> void:
	await _in_and_awake(sedan)
	var bowl := _find("mixing bowl")
	var soap := _find("aisle bath soap")
	await _take_bowl()
	var was := bowl.body.global_transform.affine_inverse() * soap.body.global_transform
	await _away(8.0)
	var lies := bowl.body.global_transform.affine_inverse() * soap.body.global_transform
	_check(soap.seat == bowl and _apart(lies, was, soap.box) < SETTLES, "and at %.1f m/s it still is, %.4f m from where it lay" % [sedan.speed, _apart(lies, was, soap.box)])
	# Out of the bowl and in again by the other hand, while this one moves.
	app.grabber.take(left, soap)
	await _go(left, left.global_position + bowl.body.global_transform * (bowl.box.get_center() + Vector3.UP * .1) - soap.body.global_transform * soap.box.get_center(), 30)
	app.grabber.release(left)
	await _go(right, right.global_position + sedan.global_basis * Vector3(0, .05, -.03), 40)
	lies = bowl.body.global_transform.affine_inverse() * soap.body.global_transform
	_check(soap.seat == bowl and bowl.box.grow(.03).has_point(lies * soap.box.get_center()), "the other hand drops it into the bowl: it goes with that again, at %s" % (lies * soap.box.get_center()))
	was = lies
	await _stops()
	await _frames(72)
	lies = bowl.body.global_transform.affine_inverse() * soap.body.global_transform
	_check(soap.seat == null and bowl.holder == right and _apart(lies, was, soap.box) < .03, "a second after the stop it lies in there by itself, %.4f m from there" % _apart(lies, was, soap.box))
	app.grabber.release(right)
	await _frames(20)
	bowl.tidy()
	soap.tidy()
	await _out_home(sedan)


# The other car, with its long back: a crate, a bowl on it, soap in that.
func _wagon() -> void:
	car = wagon
	await _in_and_awake(wagon)
	var crate := _find("aisle bottle crate")
	var bowl := _find("mixing bowl")
	var soap := _find("aisle bath soap")
	await _put_down(crate, Vector3(.2, .473, 1.72))
	await _put_down(bowl, Vector3(.2, .473 + crate.box.size.y, 1.72))
	await _put_down(soap, Vector3(.2, .473 + crate.box.size.y + .05, 1.72))
	_remember([crate, bowl, soap] as Array[Carried])
	await _away(8.0)
	_stick(left, Vector2(-1, .4))
	await _frames(100)
	_check(_off < STAYS and wagon.cargo.riders.size() == 3, "three things in the back of the wagon (%d), through a bend: %.5f m off" % [wagon.cargo.riders.size(), _off])
	await _stops()
	await _frames(72)
	_check(_off < SETTLES, "a second after the stop %.5f m off" % _off)
	_lay_at.clear()
	for thing: Carried in [crate, bowl, soap]:
		thing.tidy()
	await _out_home(wagon)
	car = sedan


# The skateboard. A hand lifts it into the back and shuts the lid over it. At the school it comes out again and takes you on.
func _skateboard() -> void:
	var ride: Node = app.board_ride
	var thing: Carried = ride.board.carried
	var street: float = land.zs[2]
	for one: Node3D in [sedan, wagon]:
		car = one
		var title := _title(car)
		var over := .95 if car == sedan else .66         # the trunk's edge, or under the open gate
		if car == wagon:                     # at home it stands in the garage, and before the house the red car
			_stand_at(car, Vector3(-8, 0, street - LANE), PI / 2)
			await _frames(20)            # its hinges come a step later
		var lid: Hinge = car._one.lids.filter(func(l: Hinge) -> bool: return l != car._hood)[0]
		await _behind(lid)
		await _give(right, thing)
		var flat := Transform3D(Basis(), -ride._foot())      # across, on its wheels
		await _bring(thing, flat.translated(Vector3(0, over, 2.7)), 40)
		await _bring(thing, flat.translated(Vector3(0, over, 1.75)), 30)
		await _bring(thing, flat.translated(Vector3(0, .48, 1.75)), 30)
		_check(thing.holder == right and _in_car(thing).origin.distance_to(flat.translated(Vector3(0, .48, 1.75)).origin) < .02, "%s: a hand brings the board into the back, to %s" % [title, _in_car(thing).origin])
		app.grabber.release(right)
		await _asleep(thing)
		var lay := _in_car(thing)
		var edge := _edge(lid)
		await _go(right, edge)
		await _grip(right, true)
		_check(lid.holder == right, "%s: and takes the lid" % title)
		await _swing(right, lid, edge, -rad_to_deg(lid.angle()))
		await _grip(right, false)
		app.grabber.release_all()
		await _frames(72)
		_check(absf(lid.angle()) < 1e-6 and thing.body.sleeping and _apart(_in_car(thing), lay, thing.box) < .001 and _in_car(thing).basis.y.y > .999,
				"%s: it shuts over the board (%.1f degrees), that %s, %.1f degrees from flat, %.4f m off" % [title, rad_to_deg(lid.angle()), "sleeps" if thing.body.sleeping else "moves",
				rad_to_deg(_in_car(thing).basis.y.angle_to(Vector3.UP)), _apart(_in_car(thing), lay, thing.box)])
		await _beside(car, 1.75)
		await _in(car)
		await _frames(72)
		_remember([thing] as Array[Carried])
		_met = 0
		if car == sedan:
			await _back_out(car)
		var way := [Vector2(car.global_position.x, car.global_position.z)]
		if car == sedan:
			way += [Vector2(4, street + LANE), Vector2(-8, street - LANE)]
		await _follow(car, _way(way + [Vector2(-108, street - LANE), Vector2(-116, street - HALF_ROAD + 1.35), Vector2(-124, street - HALF_ROAD + 1.35)], [3, 3, 3, 3]))
		await _stops()
		await _frames(72)
		_check(_off < STAYS and _met == 0 and car.global_position.distance_to(app.destinations.school) < 12.0, "%s: to the school, at %s: the board %.5f m off" % [title, car.global_position, _off])
		_lay_at.clear()
		await _out()
		await _behind(lid)
		right.global_position = thing.body.global_transform * thing.box.get_center()
		app.grabber.take(right, thing)
		await _bring(thing, flat.translated(Vector3(0, over, 1.75)), 30)
		await _bring(thing, flat.translated(Vector3(0, over, 3.0)), 40)
		_check(thing.holder == right, "%s: out again" % title)
		lid.set_angle(0)
		# Along the street, and on.
		var there := car.to_global(Vector3(0, 0, 4.2))
		there.y = land.G + land.ground(there.x, there.z)
		player.spawn(there + car.global_basis.x, car.global_rotation.y)
		var on: Transform3D = car.prop.global_transform.affine_inverse() * Transform3D(Basis(Vector3.UP, car.global_rotation.y + PI / 2), there + Vector3.UP * .03) * flat
		await _bring(thing, on, 60)
		app.grabber.release(right)
		await _asleep(thing)
		right.position = Vector3(.29, .94, -.1)
		player.spawn(there, car.global_rotation.y)
		for i in 72 * 3:
			await _frames(1)
			if ride.riding:
				break
		var from := thing.body.global_position
		ride.speed = 2.0
		await _frames(72)
		_check(ride.riding and thing.body.global_position.distance_to(from) > .9, "%s: and you ride on from there, %.2f m in a second" % [title, thing.body.global_position.distance_to(from)])
		ride.step_off(false)
		app.tidy()
		await _frames(30)
		_check(thing.body.freeze and thing.body.global_transform.is_equal_approx(thing._home) and app.house.view.rooms["barts-room"].has_point(thing.body.global_position), "%s: Tidy, and it lies in its bedroom" % title)
		player.spawn(app.destinations.home, 0)
		_go_home(car)
		await _frames(6)
	car = sedan


# On your feet behind the car, its lid up.
func _behind(lid: Hinge) -> void:
	_open(lid)
	var at := car.to_global(Vector3(0, 0, 3.1))
	at.y = car._ground(at.x, at.z)
	player.head.rotation = Vector3.ZERO
	player.spawn(at, car.global_rotation.y)
	right.transform = Transform3D(Basis(), Vector3(.29, 1.1, -.35))
	await _frames(8)


# The right hand goes so that what it holds comes there, in the car's own frame.
func _bring(thing: Carried, to: Transform3D, frames: int) -> void:
	var stands: Transform3D = car.prop.global_transform
	var from := stands.affine_inverse() * thing.body.global_transform
	for i in frames:
		right.global_transform = stands * from.interpolate_with(to, smoothstep(0.0, 1.0, (i + 1.0) / frames)) * thing._grip.affine_inverse()
		await _frames(1)
	await _frames(6)


# Wherever a small thing can be in a shut car, from the seat or the trunk on, the car knows it. And nothing that lies on
# top of the car counts as in it.
func _every_place() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE * SMALL
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape
	ask.collision_mask = Layers.WORLD | Layers.HAND_WORLD | Layers.HINGED | Layers.MOVING
	for one: Node3D in [sedan, wagon]:
		_stand_at(one, Vector3(-20, 0, land.zs[3] + LANE), -PI / 2)
		await _frames(6)
		var space := one.get_world_3d().direct_space_state
		var stands: Transform3D = one.prop.global_transform
		var known := func(at: Vector3) -> bool: return one.cargo.boxes.any(func(box: AABB) -> bool: return box.has_point(at))
		var todo: Array[Vector3i] = [Vector3i((Vector3(.41, .95, .1) / GRID).round()), Vector3i((Vector3(0, .62, 1.72) / GRID).round())]
		var seen := {}
		var missed: Array[Vector3] = []
		while todo and seen.size() < 200000:         # more than that is the street
			var place: Vector3i = todo.pop_back()
			var at := Vector3(place) * GRID
			ask.transform = stands * Transform3D(Basis(), at)
			if seen.has(place) or space.intersect_shape(ask, 1):
				continue
			seen[place] = true
			if not known.call(at):
				missed.append(at)
			for side in 3:
				for way: int in [-1, 1]:
					var next := place
					next[side] += way
					todo.append(next)
		_check(seen.size() > 15000 and todo.is_empty() and missed.is_empty(), "%s: of %d places in it %d are in no box, as %s" % [_title(one), seen.size(), missed.size(), missed.slice(0, 3)])
		var on_top := 0
		var wrong: Array[Vector3] = []
		for i in range(-18, 19):
			for k in range(-48, 49):
				var from := Vector3(i, 0, k) * .05
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(stands * (from + Vector3.UP * 2.2), stands * (from + Vector3.UP * .3), ask.collision_mask))
				if hit and hit.normal.y > .9:
					on_top += 1
					if known.call(one.prop.to_local(hit.position + hit.normal * SMALL * .5)):
						wrong.append(one.prop.to_local(hit.position))
		_check(on_top > 1500 and wrong.is_empty(), "%s: of %d places on top of it %d count as in it, as %s" % [_title(one), on_top, wrong.size(), wrong.slice(0, 3)])
		_go_home(one)
		await _frames(6)


# At the foot of the windscreen, in the front end of the footwell, and on the sedan's shelf.
func _ends_of_the_cabin() -> void:
	for one: Node3D in [sedan, wagon]:
		car = one
		await _in_and_awake(one)
		var mug := _find("blue mug")
		var soap := _find("aisle bath soap")
		var tissues := _find("tissue box")
		var can := _find("aisle soda can 1")
		await _put_down(mug, Vector3(.3, .92, -.8))
		await _put_down(soap, Vector3(.35, .37, -.79))
		var things: Array[Carried] = [mug, soap]
		if one._one.sedan:
			await _put_down(tissues, Vector3(.3, .91, 1.27))
			await _put_down(can, Vector3(-.3, .91, 1.29))
			things.append_array([tissues, can] as Array[Carried])
		_remember(things)
		await _away(8.0)
		_stick(left, Vector2(-1, .4))
		await _frames(100)
		_check(_off < STAYS and one.cargo.riders.size() == things.size(), "%s: %d things ride at both ends of the cabin (%d), through a bend: %.5f m off" % [_title(one), things.size(), one.cargo.riders.size(), _off])
		await _stops()
		await _frames(72)
		_check(_off < SETTLES and not mug.broken, "%s: a second after the stop %.5f m off" % [_title(one), _off])
		_lay_at.clear()
		for thing in things:
			thing.tidy()
		await _out_home(one)
	car = sedan


# Let go in a car that rolls through one of the house's rooms: the garage, or the drive before the porch. It is that
# room's as little as the car is.
func _out_of_the_garage() -> void:
	var view: RoomView = app.house.view
	for one: Node3D in [wagon, sedan]:
		car = one
		await _beside(one)
		await _in(one)
		var mug := _find("blue mug")
		var entry: Dictionary = view._entry_of[mug]
		left.position = player.global_transform.affine_inverse() * (one.prop.global_transform * Vector3(.35, .9, 0))
		await _frames(4)
		await _give(left, mug)
		_stick(right, Vector2(0, -1))
		for i in 72 * 25:
			await _frames(1)
			if one.speed < -.5:
				break
		var room := view._room_of(one.prop.to_global(SEAT))
		app.grabber.release(left)
		await _frames(40)
		view.settle()
		_check(room != "" and mug in one.cargo.riders and entry.at == "" and entry.shown, "%s: a mug let go on the seat in the %s at %.1f m/s is listed in '%s'" % [_title(one), room, one.speed, entry.at])
		for i in 72 * 8:
			await _frames(1)
			if one.global_position.z > 14.2:
				break
		await _stops()
		view.settle()
		_check(entry.at == "" and entry.shown and not entry.adrift and mug.body.sleeping, "%s: and on the street, where it is let out, in '%s'" % [_title(one), entry.at])
		mug.tidy()
		left.position = Vector3(-.29, .94, -.1)
		await _out_home(one)
	car = sedan


# Hold B.
func _by_b() -> void:
	await _control(right, "by_button", true)
	await _frames(80)
	await _control(right, "by_button", false)
	await _frames(100)


# Home with the car, and with what lies in it: from the shop with the trunk still open, and on the way.
func _home_with_it() -> void:
	var crate := _find("aisle bottle crate")
	var snack := _find("counter snack box")
	var soap := _find("aisle bath soap")
	var milk := _find("milk carton one")
	for how: Array in [[sedan, false], [sedan, true], [wagon, true]]:
		var one: Node3D = how[0]
		var drives: bool = how[1]
		car = one
		if drives:
			await _in_and_awake(one)
		else:
			await _at_shop()
			_open(_lid())
		await _put_down(crate, Vector3(-.3, .473, 1.72), Basis(Vector3.UP, PI / 2))
		await _put_down(snack, Vector3(.2, .473, 1.74))
		await _put_down(soap, Vector3(.2, .473 + snack.box.size.y, 1.74))
		await _put_down(milk, SEAT)
		if drives:
			_remember([crate, snack, soap, milk] as Array[Carried])
			await _away(6.0)
			_stick(left, Vector2.ZERO)
		else:
			await _beside(one)
			await _in(one)
			_remember([crate, snack, soap, milk] as Array[Carried])
		var way := one.global_position.distance_to(one.home.origin)
		await _by_b()
		_check(way > 50.0 and one.prop.global_position.distance_to(one.home.origin) < .02 and _sits_in(one) and _lid().angle() == 0.0, "%s, %s: B, and it is home, %.0f m, and you in it" % [_title(one), "on the way" if drives else "at the shop", way])
		_check(_off < SETTLES and one.cargo.riders.is_empty() and one.cargo._passed.is_empty() and _lay_at.keys().all(func(t: Carried) -> bool: return t.body.sleeping and not t.body.freeze), "and all of it lies in there as it did, %.5f m off, loose, and sleeps" % _off)
		_lay_at.clear()
		for thing: Carried in [crate, snack, soap, milk]:
			thing.tidy()
		await _out_home(one)
	car = sedan


# With the bowl in your hand: home, and from there onto the street, as out of a place that the car cannot leave.
func _bowl_by_b() -> void:
	var bowl := _find("mixing bowl")
	var soap := _find("aisle bath soap")
	for stuck: bool in [false, true]:
		if stuck:                            # it only says so: it stands at home, where the seat is level
			await _beside(sedan)
			await _in(sedan)
		else:
			await _in_and_awake(sedan)
		await _take_bowl()
		var lies := bowl.body.global_transform.affine_inverse() * soap.body.global_transform
		var was := sedan.global_position
		sedan.stuck = stuck
		await _by_b()
		var off := _apart(bowl.body.global_transform.affine_inverse() * soap.body.global_transform, lies, soap.box)
		_check(was.distance_to(sedan.global_position) > 5.0 and bowl.holder == right and soap.seat == null and off < .03, "%s with a bowl in the hand, %.0f m: the soap is still in it, %.4f m from there" % ["on the street" if stuck else "home", was.distance_to(sedan.global_position), off])
		app.grabber.release(right)
		await _frames(20)
		bowl.tidy()
		soap.tidy()
		right.position = Vector3(.29, .94, -.1)
		await _out_home(sedan)


# Something flies in at the window of a car that drives, as fast as it.
func _from_outside() -> void:
	await _in_and_awake(sedan)
	var mug := _find("blue mug")
	await _away(8.0)
	mug.body.freeze = false
	mug.body.global_transform = sedan.prop.global_transform * Transform3D(Basis(), SEAT + Vector3(0, .25, 0))
	mug.body.linear_velocity = -sedan.global_basis.z * sedan.speed
	for i in 72:
		await _frames(1)
		if mug in sedan.cargo.riders:
			break
	_check(mug in sedan.cargo.riders and mug.body.freeze and not mug.broken, "a mug from outside meets the car and rides along, at %s" % _in_car(mug).origin)
	await _frames(40)
	_remember([mug] as Array[Carried])
	_stick(left, Vector2(-1, .4))
	await _frames(100)
	_check(_off < STAYS and _in_car(mug).origin.y < .66, "and lies on the seat in a bend, %.5f m off" % _off)
	await _stops()
	await _frames(72)
	_check(_off < SETTLES and not mug.broken, "a second after the stop %.5f m off" % _off)
	_lay_at.clear()
	mug.tidy()
	await _out_home(sedan)


# The car stands, its door is open: what you throw out flies out.
func _thrown_out() -> void:
	await _in_and_awake(sedan)
	var mug := _find("blue mug")
	await _give(left, mug)
	var door := _front_door(sedan)
	door.set_angle(door.high if door.high > -door.low else door.low)
	await _frames(4)
	var from := left.position
	for i in 14:
		left.position = from + Vector3(-.05, .01, 0) * i
		await get_tree().physics_frame
	app.grabber.release(left)
	await _frames(3)
	var flies := mug.body.linear_velocity
	_check(sedan.cargo.riders.is_empty() and not mug.body.freeze and flies.length() > 1.5, "thrown out of the open door of a car that stands, it flies at %.1f m/s" % flies.length())
	await _frames(72 * 3)
	var fell := mug.body.global_position
	_check(mug.broken or absf(fell.y - land.G - land.ground(fell.x, fell.z)) < .12 and sedan.to_local(fell).x < -1.0, "and lies in the street, at %s" % sedan.to_local(fell))
	left.position = Vector3(-.29, .94, -.1)
	door.set_angle(0)
	mug.tidy()
	await _out_home(sedan)


# Tidy with the car on the road: its things lie in their rooms, still, as in the morning.
func _tidy_on_the_way() -> void:
	await _in_and_awake(sedan)
	var bowl := _find("mixing bowl")
	var soap := _find("aisle bath soap")
	var can := _find("aisle soda can 1")
	await _put_down(bowl, SEAT + Vector3(-.02, 0, -.12))
	await _put_down(soap, SEAT + Vector3(-.02, .05, -.12))
	await _put_down(can, SEAT + Vector3(0, 0, .15))
	await _away(6.0)
	app.grabber.take(right, bowl)
	await _frames(4)
	_check(soap.seat == bowl and can in sedan.cargo.riders, "on the way, a bowl in the hand, soap in it, a can on the seat")
	_stick(left, Vector2.ZERO)
	app.tidy()
	await _frames(30)
	for thing: Carried in [bowl, soap, can]:
		_check(thing.body.freeze and thing.seat == null and thing.holder == null and thing.body.global_position.distance_to(thing._home.origin) < .001, "Tidy at 6 m/s: %s is in its place, still" % thing.body.name)
	_check(sedan.cargo.riders.is_empty() and sedan.cargo._passed.is_empty(), "and nothing rides")
	if driver.car:
		await _out_home(sedan)
	player.spawn(app.destinations.home, 0)
	_go_home(sedan)
	await _frames(6)


# What it takes to look what lies in it, once before it sets off.
func _nothing_rides() -> void:
	for one: Node3D in [sedan, wagon]:
		var times: Array[int] = []
		for i in 40:
			var began := Time.get_ticks_usec()
			one.cargo.gather()
			times.append(Time.get_ticks_usec() - began)
			one.cargo.let_out()
			await get_tree().physics_frame
		times.sort()
		_check(times[20] < 200, "%s, nothing rides: %d us, %d at worst" % [_title(one), times[20], times[-1]])


# The latch lies 48 ms into the recording. It is heard as the lid comes free.
func _trunk_is_heard() -> void:
	var before := app.get_tree().current_scene.get_children()
	sedan.lid_opened(_lid(), sedan.global_position)
	var starts := -1.0
	for node: Node in app.get_tree().current_scene.get_children():
		if node is AudioStreamPlayer3D and not node in before:
			starts = node.get_playback_position()
	_check(absf(starts - .048) < .001, "the trunk's sound starts %.3f s into it" % starts)
