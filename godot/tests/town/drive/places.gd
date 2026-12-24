# Wherever a car stands, you get out of it. A hundred places all over the town, always the same ones: on lawns and roads, in
# the gaps between houses, and against whatever stood in the way. X, and you stand beside the car. Or there is no room, and
# you drive on a little first. Or it is stuck, and B sets it down in a street. Then the same with walls put round it, and
# with somebody who does nothing but what the cards say.
# --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/drive/places.gd
# MANY=500 before it: so many places. PART=_shut_in: only what is called so.
extends "res://tests/town/drive/soft.gd"

const FREE := -60.0            # x of a free stretch of the fourth street
const SOON := 3                # seconds from X to your feet on the ground
const HOLDS := 80              # pictures that B is held


func run(the_app: Node) -> void:
	if OS.get_environment("HZ"):
		Engine.physics_ticks_per_second = int(OS.get_environment("HZ"))
	await _ready_all(the_app)
	if OS.get_environment("PART"):
		for one in OS.get_environment("PART").split(","):
			await call(one)
	else:
		_lanes()
		await _everywhere()
		for how: String in ["stick", "hands", "keys"]:
			await _shut_in(how)
		await _to_and_fro()
		await _both_pedals()
		await _behind_the_door()
	await _done()


# ---------- all over the town ----------

# The next place for this car. Each fourth one is anywhere, one is in the gap beside a house, and two are against something: it
# was driven there, or backed.
func _find_place(car: Node3D, dice: RandomNumberGenerator, kind: int) -> void:
	while true:
		var at := Vector2(dice.randf_range(land.xs[0] + 8, land.xs[-1] - 8), dice.randf_range(land.zs[0] + 8, land.zs[-1] - 8))
		var yaw := dice.randf_range(0, TAU)
		if kind == 1:
			var lot: Dictionary = app.lots[dice.randi() % app.lots.size()]
			var beside: float = car.size.x * .5 + dice.randf_range(.1, 1.2)
			at = Vector2(lot.rect.position.x - beside if dice.randf() < .5 else lot.rect.end.x + beside, dice.randf_range(lot.rect.position.y, lot.rect.end.y))
			yaw = PI * float(dice.randi() % 2) + dice.randf_range(-.06, .06)
		if app.lots.any(func(lot: Dictionary) -> bool: return lot.rect.has_point(at)):     # nobody drives into a shut house
			continue
		if kind < 2 and _set_down(car, at, yaw) or kind >= 2 and _into(car, at, yaw, 2.0 if kind == 2 else -2.0, 72, 60.0).blow > 0.0:
			return


func _everywhere() -> void:
	var many := int(OS.get_environment("MANY")) if OS.get_environment("MANY") else 100
	var dice := RandomNumberGenerator.new()
	dice.seed = 6
	var ways := {"at once": 0, "after a little drive": 0, "from the street": 0}
	var bad := 0
	var slowest := 0.0
	for i in many:
		var car := wagon if i % 5 == 4 else sedan
		_alone(car)
		_find_place(car, dice, i % 4)
		var stands := car.global_transform
		_stand_at(car, Vector3(FREE, 0, land.zs[3] + LANE), -PI / 2)
		await _beside(car, 1.75)
		await _x()
		for k in 144:
			if _sits_in(car) and not player._changing:
				break
			await _frames(1)
		_stand_at(car, stands.origin, atan2(stands.basis.z.x, stands.basis.z.z))
		await _frames(2)
		var how := "at once"
		var wrong := ""
		var took := await _leave()
		if took == INF and not car.stuck:
			how = "after a little drive"
			_stick(left, Vector2(0, -1 if car._line == car._lines[&"pull"] else 1))
			for k in 72 * 4:
				await _frames(1)
				if car.global_position.distance_to(stands.origin) > 1.5:
					break
			await _nothing(car)
			took = await _leave()
		if took == INF and car.stuck:
			how = "from the street"
			await _hold_b()
			if not land.on_road(car.global_position.x, car.global_position.z):
				wrong = "not in a street"
			took = await _leave()
		await _frames(20)
		if took == INF:
			wrong = "you cannot get out"
			player.spawn(app.destinations.home, 0)
			await _frames(4)
		elif not wrong:
			wrong = _stands_ill(car)
			slowest = maxf(slowest, took)
		if wrong:
			bad += 1
			print("  %d, %s at %s: %s, %s" % [i, _title(car), stands.origin, how, wrong])
		else:
			ways[how] += 1
	_check(bad == 0 and slowest <= SOON, "%d places all over the town: %s, and you stand well after %.1f s at most" % [many, ways, slowest])
	_check(ways["at once"] >= many * .9, "nearly always at once")
	_alone(sedan)


# Seconds from X until you are on your feet. INF: you are not.
func _leave() -> float:
	await _x()
	for i in 72 * SOON:
		if driver.car == null and not player._changing:
			return (i + 3) / 72.0
		await _frames(1)
	return INF


# On the ground, in no wall and not in the car. Empty: all is well.
func _stands_ill(car: Node3D) -> String:
	var feet := player.body.global_position
	var world := car.get_world_3d().direct_space_state
	var down := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * .4, feet - Vector3.UP * .4, Layers.WORLD | Layers.STEPS)
	var hit := world.intersect_ray(down)
	if hit.is_empty() or absf(hit.position.y - feet.y) > .1:
		return "no ground under your feet at %s" % feet
	var you := PhysicsShapeQueryParameters3D.new()
	you.shape = BoxShape3D.new()
	you.shape.size = Vector3(.4, 1.3, .4)
	you.collision_mask = car.SOLID
	you.transform.origin = feet + Vector3.UP * 1.1
	var walls := world.intersect_shape(you, 1)
	if walls:
		return "in %s at %s, %s of the car" % [walls[0].collider.get_child(0), feet, car.to_local(feet)]
	if AABB(car.center - car.size * .5, car.size).has_point(car.to_local(feet + Vector3.UP * .5)):
		return "in the car"
	if not car._cuts(car.global_transform, AABB(car.center - car.size * .5, car.size).grow(1.2), feet, feet + Vector3.UP):
		return "%.1f m away from the car" % feet.distance_to(car.global_position)
	return ""


# From anywhere: a free place on the right side of a street, and not far.
func _lanes() -> void:
	_alone(sedan)
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var good := 0
	var farthest := 0.0
	var began := Time.get_ticks_usec()
	for i in 200:
		var at := Vector3(dice.randf_range(land.xs[0] - 20, land.xs[-1] + 20), 0, dice.randf_range(land.zs[0] - 20, land.zs[-1] + 20))
		var place: Transform3D = sedan.lane_near(at)
		var ahead := -place.basis.z
		# Its middle line lies to the left.
		var left_of := place.origin + Vector3(ahead.z, 0, -ahead.x) * LANE
		var line := INF
		for street in (land.zs if absf(ahead.x) > .5 else land.xs):
			line = minf(line, absf((left_of.z if absf(ahead.x) > .5 else left_of.x) - street))
		good += int(place.is_finite() and line < .15 and not sedan._blocked(place) and land.on_road(place.origin.x, place.origin.z))
		farthest = maxf(farthest, Vector2(place.origin.x - at.x, place.origin.z - at.z).length())
	_check(good == 200 and farthest < 60, "from 200 points %d times a free place on the right-hand lane, %.0f m away at most, found in %.1f ms" % [good, farthest, (Time.get_ticks_usec() - began) / 200e3])


# ---------- walls round it ----------

func _hold_b() -> void:
	if _by_keys:
		await _tap_key(KEY_R)
	else:
		await _control(right, "by_button", true)
		await _frames(HOLDS)
		await _control(right, "by_button", false)
	await _frames(90)


# Gas that way, until a card comes. Its name, and the seconds that took.
func _push(way: float) -> Array:
	sedan._put_card_down()
	await _frames(20)
	_ask(sedan, 0.0, way)
	var took := 0
	while took < 72 * 8:                   # it creeps, and then the gas is held for 2 s more
		await _frames(1)
		took += 1
		if sedan._refused:
			break
	await _frames(12)
	var card: Variant = sedan._lines.find_key(sedan._line)
	await _nothing(sedan)
	await _frames(4)
	return [card, took / 72.0]


func _shut_in(how: String) -> void:
	await _in_and_awake(sedan)
	_by_keys = how == "keys"
	driver._flat = _by_keys            # else as in a headset: everything must be let go once
	if how == "hands":
		await _hold(sedan, [left, right])
	var at := Vector3(FREE, 0, land.zs[3] + LANE)
	_stand_at(sedan, at, -PI / 2)
	var walls: Array[StaticBody3D] = [_wall(sedan.to_global(Vector3(0, 0, sedan._bumper(1.0) - .6)))]
	await _frames(4)
	# One wall ahead. The first push says so, the second creeps up to it, and after 2 s there you are told to go back.
	await _push(1.0)
	var got := await _push(1.0)
	_check(got[0] == &"room" and got[1] > 2.0 and got[1] < 4.0 and not sedan.stuck, "%s: gas at a wall, and after %.1f s the card says how to get back: %s" % [how, got[1], got[0]])
	var from := sedan.global_position
	if how == "hands":
		await _change_gear()
	_ask(sedan, 0.0, -1.0)
	await _frames(100)
	await _nothing(sedan)
	_check(sedan.global_position.distance_to(from) > .5 and sedan._tried == 0.0, "%s: it does go back, %.1f m" % [how, sedan.global_position.distance_to(from)])
	if how == "hands":
		await _change_gear()
	# Walls on all sides, and nobody gets out.
	_stand_at(sedan, at, -PI / 2)
	walls.append(_wall(sedan.to_global(Vector3(0, 0, sedan._bumper(-1.0) + .5))))
	for side: float in [-1.3, 1.3]:
		walls.append(_wall(sedan.to_global(Vector3(side, 0, 0)), PI / 2))
	await _frames(4)
	sedan.stuck = false
	await _x()
	await _frames(40)
	_check(driver.car == sedan and player.seated and player.ride_on and sedan.stuck and sedan._line == sedan._lines[&"street"], "%s: walls on all sides, X, and the card says that B leads to the street" % how)
	sedan.stuck = false
	got = await _push(1.0)
	_check(got[0] == &"street" and sedan.stuck, "%s: gas says the same, after %.1f s" % [how, got[1]])
	if not _by_keys:
		_ask(sedan, 0.0, 1.0)          # still held when it gets there
	await _hold_b()
	var there := sedan.global_position
	_check(sedan._one.sedan and there.distance_to(at) < 25 and there.distance_to(at) > 1 and land.on_road(there.x, there.z) and not sedan._blocked(sedan.global_transform) and not sedan.stuck,
			"%s: B, and it stands in the street, %.1f m from there, not at home" % [how, there.distance_to(at)])
	_check(sedan.speed == 0.0 and _sits_in(sedan) and player.head.global_position.distance_to(sedan.eye_point()) < WITHIN and Player.carried_speed() == Vector3.ZERO, "%s: you sit in it, and it waits until you let go" % how)
	await _nothing(sedan)
	await _frames(4)
	_ask(sedan, 0.0, 1.0)
	await _frames(100)
	await _nothing(sedan)
	_check(sedan.global_position.distance_to(there) > 1.0, "%s: then it drives on, %.1f m" % [how, sedan.global_position.distance_to(there)])
	await _hold_b()
	_check(sedan.prop.global_transform.is_equal_approx(sedan.home) and _sits_in(sedan), "%s: free again, and B leads home" % how)
	for wall in walls:
		wall.queue_free()
	if _with:
		await _leave_wheel()
	await _out()
	_by_keys = false
	driver._flat = true
	player.spawn(app.destinations.home, 0)
	sedan.go_home()
	await _frames(6)


# A little room before it and a little behind it, metres. Every card names the other way, and somebody does just that. One push
# may do nothing, the first. From then on each one goes, and when it has been at both ends the card leads to the street.
func _to_and_fro() -> void:
	var at := Vector3(FREE, 0, land.zs[3] + LANE)
	for how: String in ["stick", "hands", "keys"]:
		await _in_and_awake(sedan)
		_by_keys = how == "keys"
		driver._flat = _by_keys
		if how == "hands":
			await _hold(sedan, [left, right])
		for room: Array in [[.6, 2.0], [1.5, 2.5], [2.0, .6], [2.8, 2.9], [1.2, 1.2]]:
			_stand_at(sedan, at, -PI / 2)
			var walls: Array[StaticBody3D] = []
			for way: float in [1.0, -1.0]:
				walls.append(_wall(sedan.to_global(Vector3(0, 0, sedan._bumper(way) - way * (room[0 if way > 0 else 1] + .1)))))
			await _frames(4)
			if how == "hands" and sedan.gear < 0:
				await _change_gear()
			var way := 1.0
			var cards := []
			var went := []
			while went.size() < 8 and not sedan.stuck:
				var from := sedan.global_position
				cards.append((await _push(way))[0])
				went.append(snappedf(sedan.global_position.distance_to(from), .01))
				way = -way
				if how == "hands" and not sedan.stuck:
					await _change_gear()
			var title := "%s, %.1f m before it and %.1f behind" % [how, room[0], room[1]]
			_check(went.slice(1).min() > .5 and went.size() <= 3, "%s: who does what the cards say moves, metres: %s" % [title, went])
			_check(sedan.stuck and cards[-1] == &"street" and cards.count(&"street") == 1, "%s: at both ends, and then it is the street: %s" % [title, cards])
			if room[0] != room[1]:
				await _hold_b()
				var there := sedan.global_position
				_check(there.distance_to(at) < 25 and land.on_road(there.x, there.z) and not sedan._blocked(sedan.global_transform) and not sedan.stuck, "%s: B, and it stands in the street, %.1f m from there" % [title, there.distance_to(at)])
				_check(sedan._room_for(1.0, sedan.POCKET) == sedan.POCKET, "%s: not between the walls again, %.1f m are free before it" % [title, sedan._room_for(1.0, 20.0)])
			for wall in walls:
				wall.queue_free()
			await _frames(4)
		# The last time the walls are gone. It drives away from there, and B is the way home again.
		if how == "hands" and sedan.gear < 0:
			await _change_gear()
		var left_there := sedan.global_position
		_ask(sedan, 0.0, 1.0)
		await _frames(72 * 4)
		await _nothing(sedan)
		_check(not sedan.stuck and sedan.global_position.distance_to(left_there) > 6.0, "%s: the walls are gone, it drives %.1f m, and is not stuck any more" % [how, sedan.global_position.distance_to(left_there)])
		if _with:
			await _leave_wheel()
		_by_keys = false
		driver._flat = true
		await _out_home(sedan)


# Gas and brake together, in the middle of an empty street. The brake holds it and no wall does, so nobody speaks of one. And
# without the brake it goes.
func _both_pedals() -> void:
	for how: String in ["hands", "keys"]:
		await _in_and_awake(sedan)
		_stand_at(sedan, Vector3(FREE, 0, land.zs[3] + LANE), -PI / 2)
		await _frames(4)
		var from := sedan.global_position
		if how == "hands":
			await _hold(sedan, [left, right])
			for c in _with:
				(trackers[c] as XRControllerTracker).set_input("trigger", 1.0)
		else:
			_key(KEY_SPACE, true)
			_key(KEY_W, true)
		var told := false
		for i in 72 * 5:
			await _frames(1)
			told = told or sedan._refused
		_check(not told and not sedan.stuck and sedan.global_position == from, "%s: gas and brake together for 5 s, it stands and no card speaks of a wall" % how)
		if how == "hands":
			(trackers[left] as XRControllerTracker).set_input("trigger", 0.0)
		else:
			_key(KEY_SPACE, false)
		await _frames(100)
		_check(sedan.global_position.distance_to(from) > 1.0, "%s: the brake off, and it goes, %.1f m" % [how, sedan.global_position.distance_to(from)])
		await _nothing(sedan)
		if _with:
			await _leave_wheel()
		await _out_home(sedan)


# Nose to the garage door, the gas held while it goes up: you wait for the door, and are not told that you are stuck.
func _behind_the_door() -> void:
	_by_keys = true
	await _beside(sedan)
	await _in(sedan)
	_key(KEY_W, true)
	await _frames(START + 10)
	_key(KEY_W, false)
	await _frames(10)
	_key(KEY_W, true)
	for i in 72 * 5:
		await _frames(1)
		if sedan.speed == 0.0 and sedan._tried > .3:
			break
	var opener: Node = sedan._one._opener
	sedan._one.open_garage()
	var waited := 0
	var told := false
	for i in 72 * 20:
		await _frames(1)
		if opener.heading == 0:
			break
		waited += int(sedan.speed == 0.0)
		told = told or sedan._refused or sedan.stuck
	_check(opener.opening >= 1.0 and waited > 72 * 2 and not told, "before the garage door, the gas held: it goes up for %.1f s, and nobody says that you are stuck" % (waited / 72.0))
	await _nothing(sedan)
	await _out_home(sedan)
	_by_keys = false
