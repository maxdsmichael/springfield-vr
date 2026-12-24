# What else a hand finds in the cabin of a family car: the visors with the remote and the map, the stalk of the indicators, the
# windows with their cranks, the wipers that stay on, the lamp in the roof, and a card that says nothing twice.
# --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/drive/toys.gd
# PART=_windows: only what is called so.
extends "res://tests/town/drive/trip.gd"

const Toys := preload("res://town/vehicle/cabin_toys.gd")
const Turner := preload("res://lib/interact/turner.gd")

var toys: Toys


func run(the_app: Node) -> void:
	await _ready_all(the_app)
	for car: Node3D in [sedan, wagon]:
		toys = car.toys
		await _beside(car)
		await _in(car)
		for part: String in OS.get_environment("PART").split(",") if OS.get_environment("PART") else ["_visors", "_indicators", "_gears", "_windows", "_wipers", "_lamp", "_card"]:
			await call(part, car)
		await _hold_in(car._one.washer_button)
		_check(car._one._stay_on, "%s: the wipers are left on," % _title(car))
		await _out()
		_check(not car._one._stay_on, "and getting out stops them")
		await _all_rest(car)
	await _done()


# The hand goes round the axis of what it holds.
func _turn_by(c: XRController3D, grip: Turner, degrees: float, frames := 40) -> void:
	var from: Vector3 = grip._place(c.global_position)
	for i in frames:
		c.global_position = grip._straight() * from.rotated(Vector3.BACK, deg_to_rad(degrees) * (i + 1) / frames)
		await get_tree().physics_frame


# It takes this place of it, in the part's own frame.
func _take(c: XRController3D, grip: Turner, at: Vector3) -> void:
	await _go(c, grip.part.to_global(at))
	await _grip(c, true)
	_check(app.grabber.held(c) == grip, "a hand has the %s (%s)" % [grip.part.name, app.grabber.held(c)])
	_check(grip.box_reach(app.grabber.anchor_of(c).global_transform * Hands.GRIP) < .001, "and you see it on that, not beside it")


func _visors(car: Node3D) -> void:
	var title := _title(car)
	for i in 2:
		var c := [left, right][i] as XRController3D
		var visor := toys.visors[i]
		await _take(c, visor, Vector3(0, -.02, .15))
		await _turn_by(c, visor, 100)
		await _grip(c, false)
		_check(absf(visor.angle - Toys.FOLDS) < .001, "%s: it folds down %.0f degrees and stays there" % [title, rad_to_deg(visor.angle)])
	var map: MeshInstance3D = toys._map
	var names := map.find_children("*", "Label3D", false, false).map(func(l: Label3D) -> String: return l.text)
	_check(map.visible and map.mesh.get_surface_count() == 1 and names.size() == 5, "behind the other one is a map, all its lines one drawing, with %s" % [names])
	_check(map.global_basis.z.dot(car.global_basis.z) > .95 and map.global_basis.y.y > .95, "it hangs upright and faces the seats")
	var opener: Node = car._one._opener
	if car == sedan:                     # the wagon stands in the way of the test itself
		await _press(car._one.garage_button)
		_check(opener.heading != 0, "%s: the remote hangs on the folded visor and works the garage" % title)
		await _frames(72)
		opener.press()
	await _take(left, toys.visors[0], Vector3(0, 0, .15))
	await _turn_by(left, toys.visors[0], -100)
	await _grip(left, false)
	_check(toys.visors[0].angle == 0.0, "and back up")


func _indicators(car: Node3D) -> void:
	var title := _title(car)
	var stalk := toys.stalk
	var box: AABB = (stalk.part as MeshInstance3D).mesh.get_aabb()
	for way: int in [-1, 1]:
		await _take(left, stalk, Vector3(box.position.x + .01, box.get_center().y, box.get_center().z))
		await _turn_by(left, stalk, 16.0 * way, 20)
		await _grip(left, false)
		_check(toys.blinks == way and absf(stalk.angle - Toys.SIGNALS * way) < .001, "%s: %s the lamps on that side begin" % [title, "down," if way < 0 else "up,"])
		var flips := 0
		var was := toys.lit
		var right_side := true
		for i in 72 * 3:
			await _frames(1)
			flips += int(toys.lit != was)
			was = toys.lit
			var on := int(way > 0)
			right_side = right_side and toys._plates[on].visible == toys.lit and toys._arrows[on].visible == toys.lit and not toys._plates[1 - on].visible
		_check(flips in [8, 9] and right_side, "they go on and off %d times in 3 s, with the arrow at the dials, and the other side stays dark" % flips)
		_stick(left, Vector2(way, 0))
		await _frames(72)
		var bent: float = car._steer
		_check(toys.blinks == way, "in the bend they go on (%.2f)" % bent)
		_stick(left, Vector2.ZERO)
		await _frames(2)
		car._steer = 0.0                     # on the way the wheel runs back by itself
		await _frames(90)
		_check(bent * way > .3 and toys.blinks == 0 and not toys.lit and absf(stalk.angle) < .001, "straight again (%.2f), the stalk is back" % car._steer)


# No toy, but the hand lies on it in the same way.
func _gears(car: Node3D) -> void:
	await _take(right, car._lever, Vector3(.17, .001, 0) if car == sedan else Vector3(0, .16, -.03))
	await _grip(right, false)
	right.position = Vector3(.29, .94, -.1)
	await _frames(20)
	_check(car.gear == 0, "%s: let go, the lever stays at P" % _title(car))


func _windows(car: Node3D) -> void:
	var title := _title(car)
	for i in 2:
		var c := [left, right][i] as XRController3D
		var side: float = [-1.0, 1.0][i]
		var crank := toys.cranks[i]
		var door := _doors(car, i)
		var from := Vector3(side * .55, 1.02, -.35)
		_check(_stopped(car, from, Vector3(side * 1.4, 1.02, -.35)) == door.body, "%s: the shut window %d stops a hand" % [title, i])
		await _take(c, crank, Vector3(-side * .062, 0, .097))
		var seen: Node3D = app.grabber.anchor_of(c)
		var up := seen.global_basis.y
		var palm := seen.global_transform * Hands.GRIP - (crank.part.global_transform * Vector3(-side * .062, 0, .097))
		var tips := 0.0
		var slips := 0.0
		for k in 6:
			await _turn_by(c, crank, 95, 30)
			await get_tree().process_frame
			tips = maxf(tips, seen.global_basis.y.angle_to(up))
			slips = maxf(slips, absf((seen.global_transform * Hands.GRIP - crank.part.global_transform * Vector3(-side * .062, 0, .097)).length() - palm.length()))
		_check(toys.open[i] > .999, "%s: one round and a half, and it is open (%.3f)" % [title, toys.open[i]])
		_check(rad_to_deg(tips) < 2.0 and slips < .005 and palm.length() < .035, "the hand stays on the knob (%.3f m from its middle, %.4f m to and fro) and upright (%.1f degrees)" % [palm.length(), slips, rad_to_deg(tips)])
		await _grip(c, false)
		var pane: MeshInstance3D = toys._panes[i]
		var least := INF
		var most := 0.0
		var top := -INF
		var lies: Transform3D = car.prop.global_transform.affine_inverse() * pane.global_transform
		for p: Vector3 in pane.mesh.get_faces():
			p = lies * p
			least = minf(least, absf(p.x))
			most = maxf(most, absf(p.x))
			top = maxf(top, p.y)
		_check(top < .90 and least > .812 and most < .945, "it is all in the door: up to %.3f, from %.3f to %.3f from the middle" % [top, least, most])
		_check(_stopped(car, from, Vector3(side * 1.4, 1.02, -.35)) == null, "nothing is in the open window (%s)" % _stopped(car, from, Vector3(side * 1.4, 1.02, -.35)))
		await _go(c, car.prop.to_global(from))
		await _go(c, car.prop.to_global(Vector3(side * 1.15, 1.02, -.35)), 40)
		await _frames(10)
		_check(Hands.collision_hand(c).global_position.distance_to(c.global_position) < .03, "a hand reaches out through it")
		await _go(c, car.prop.to_global(from), 40)
		var raps := []
		var rap := func(hard: float) -> void: raps.append(hard)
		door.knocked.connect(rap)
		for speed: float in [.5, 1.0, 1.6, 2.2]:
			for x: float in [1.15, .55]:
				await _go(c, car.prop.to_global(Vector3(side * x, 1.02, -.35)), roundi(.6 / speed * 72))
		door.knocked.disconnect(rap)
		_check(raps.is_empty(), "slow or fast, out and back in: it raps on nothing (%s)" % [raps])
		await _open_door(c, door, i)
		await _go(c, car.prop.to_global(from))
		_check(absf(app.house.walls.cabin_share - (1.0 - .25 * (i + 1))) < .01, "and the street is as much louder (%.2f)" % app.house.walls.cabin_share)
	for i in 2:
		var c := [left, right][i] as XRController3D
		var side: float = [-1.0, 1.0][i]
		var crank := toys.cranks[i]
		await _go(c, car.prop.to_global(Vector3(side * .5, .8, -.3)))
		await _take(c, crank, Vector3(-side * .062, 0, .097))
		await _turn_by(c, crank, -600, 200)
		await _grip(c, false)
		_check(toys.open[i] == 0.0 and (toys._panes[i] as Node3D).transform.is_equal_approx(Transform3D()) and _stopped(car, Vector3(side * .55, 1.02, -.35), Vector3(side * 1.4, 1.02, -.35)) != null, "%s: and shut again" % title)
	left.position = Vector3(-.29, .94, -.1)
	right.position = Vector3(.29, .94, -.1)
	await _frames(4)


# The door stands open and its window is down. A hand goes through that and leaves the door alone. What is below still gives way to it.
func _open_door(c: XRController3D, door: Door, i: int) -> void:
	var pane: MeshInstance3D = toys._panes[i]
	var middle: Vector3 = toys._slots[i] + toys._rises[i] * .5 + Vector3.BACK * pane.mesh.get_aabb().get_center().z
	toys._lower(i, .5)
	var past := [.25, .75].map(func(up: float) -> float: return door._past_edge(door.body.global_transform * (middle + toys._rises[i] * (up - .5))))
	_check(past[0] == 0.0 and past[1] > .06, "half down, the glass is still a part of the door, and over it is air (%s)" % [past])
	toys._lower(i, 1.0)
	for low: bool in [false, true]:
		var at := middle - Vector3.UP * (.35 if low else 0.0)
		door.set_angle(deg_to_rad(40) * (1.0 if door.high > -door.low else -1.0))
		var was := door.angle()
		var out: Vector3 = door.body.global_basis.x * [-1.0, 1.0][i]
		var there: Vector3 = door.body.global_transform * at
		await _go(c, there - out * .3)
		await _go(c, there + out * .3, 43)
		var gave := rad_to_deg(absf(door.angle() - was))
		await _go(c, there - out * .3, 43)
		if low:
			_check(gave > 10, "and against the door below it, that gives way (%.1f degrees)" % gave)

		else:
			_check(maxf(gave, rad_to_deg(absf(door.angle() - was))) < .5, "the door stands open: through its window and back, a hand moves it %.1f degrees" % gave)
	door.set_angle(0)


func _doors(car: Node3D, i: int) -> Door:
	for door: Door in car._one.doors:
		if String(door.part.name).ends_with(["front left", "front right"][i]):
			return door
	return null


func _stopped(car: Node3D, from: Vector3, to: Vector3) -> Object:
	var ask := PhysicsRayQueryParameters3D.create(car.prop.to_global(from), car.prop.to_global(to), Layers.HAND_WORLD | Layers.HINGED)
	return car.get_world_3d().direct_space_state.intersect_ray(ask).get("collider")


# One press is one wash. Held in, they go on until the next press.
func _wipers(car: Node3D) -> void:
	var title := _title(car)
	var one: Node = car._one
	var button: PushButton = one.washer_button
	await _press(button)
	_check(one._wipe_time > 0.0 and not one._stay_on, "%s: a press wipes once" % title)
	await _frames(72 * 4)
	_check(one._wipe_time == 0.0 and not one.is_processing(), "and then it rests")
	await _hold_in(button)
	await _frames(72 * 6)
	_check(one._stay_on and one._wipe_time > 0.0, "%s: held in, they go on and on" % title)
	await _press(button)
	await _frames(72 * 3)
	_check(not one._stay_on and one._wipe_time == 0.0 and not one.is_processing(), "%s: the next press stops them" % title)


func _hold_in(button: PushButton) -> void:
	var home := button._out_at() - button._into * (button._face - button.travel - .002)
	PushButton.fake_tips = [[home, home]]
	await _frames(50)
	PushButton.fake_tips = []


func _lamp(car: Node3D) -> void:
	var title := _title(car)
	var door := _doors(car, 1)
	_check(not toys._glows.visible, "%s: all shut, the lamp in the roof is off" % title)
	door.set_angle(deg_to_rad(20) * (1.0 if door.high > -door.low else -1.0))
	door.opened.emit()
	_check(toys._glows.visible, "a door opens, it is on")
	door.set_angle(0)
	door.shut.emit()
	await _frames(72 * 4)
	_check(toys._glows.visible, "and a while longer")
	await _frames(72 * 5)
	_check(not toys._glows.visible, "then off")


# What you have done it does not tell you again, not after a restart either. But it does if you pull and pull in vain.
func _card(car: Node3D) -> void:
	var title := _title(car)
	var settings: Settings = app.settings
	settings.learned.clear()
	car._put_card_down()
	await _frames(30)
	car.tell(&"go", 1.0)
	await _frames(20)
	_check(car._line == car._lines[&"go"], "%s: it says how to go" % title)
	car.learn(&"go")
	await _frames(100)
	car.tell(&"go", 1.0)
	await _frames(20)
	_check(car._line == null, "once you know that, it does not")
	_check(&"go" in Settings.new().learned, "and it is still known after a restart (%s)" % Settings.new().learned)
	await _control(right, "trigger", 1.0)
	await _frames(int(car.IN_VAIN * 72) + 30)
	await _control(right, "trigger", 0.0)
	_check(car._line == car._lines[&"go"], "%s: a trigger pulled in vain for %.0f s, and it says so again" % [title, car.IN_VAIN])
	settings.learned.clear()
	car._put_card_down()
	await _frames(30)


func _all_rest(car: Node3D) -> void:
	await _hold_in(car._one.washer_button)
	_check(car._one._wipe_time > 0.0, "%s: from outside WASH washes, too" % _title(car))
	await _frames(72 * 4)
	var busy: Array = toys.visors + toys.cranks + [toys.stalk]
	busy = busy.filter(func(grip: Turner) -> bool: return grip.is_physics_processing() or grip.is_processing())
	_check(busy.is_empty() and toys._blink.is_stopped() and not toys.is_processing() and not car._one.is_processing(), "%s: left alone, all of it rests (%s)" % [_title(car), busy])
