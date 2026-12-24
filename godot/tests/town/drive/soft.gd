# A car looks where it goes. It brakes in time before what stands in the way, and never for nothing. It drives slowly off
# the road, and into no house. A script drives here without waiting for pictures: many kilometres, at 72 and at 180 steps
# a second. Then once with you in it: what your hands feel backwards, and at a wall.
# --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/drive/soft.gd
# PART=_doors: only what is called so.
extends "res://tests/town/drive/trip.gd"

const FAST := 12.0
const RIGHT := 5.2             # metres: the radius of a turn to the right. To the left it is CORNER
const STEPS := [72, 180]       # a second
# Straight ways of 20 to 90 m into something: a place on a street, and the way the nose points, in steps of 15 degrees. Every
# fifth or so of the 190 there are,
const WAYS := [[0, 5], [0, 13], [1, 9], [1, 14], [2, 10], [3, 19], [4, 17], [6, 17], [7, 19], [9, 5], [10, 5], [11, 5], [12, 1], [12, 19],
		[14, 5], [15, 5], [16, 5], [17, 2], [17, 19], [19, 5], [20, 5], [20, 19], [22, 1], [23, 5], [24, 13], [25, 10], [26, 19], [27, 9], [29, 1],
		[29, 19], [30, 8], [31, 19], [32, 19], [33, 19], [34, 20], [35, 21], [36, 20], [37, 5], [37, 20], [39, 1]]
# and the five where it is worst: a pole met aslant, the foot of a bank, a bench.
const WORST := [[13, 7], [16, 17], [30, 3], [33, 11], [35, 17]]
# Walls of less than half a metre, of gardens, a street and a square: x, z and the way there, in steps of 45 degrees.
const LOW := [[-210, -145, 5], [-186, 8, 1], [-74, 244, 7], [-68, 244, 7], [44, 86, 1], [46, -76, 1], [-64, 70, 0], [-4, 52, 7]]


func run(the_app: Node) -> void:
	await _ready_all(the_app)
	if OS.get_environment("PART"):
		for one in OS.get_environment("PART").split(","):
			await call(one)
	else:
		_never_for_nothing()
		_in_time()
		_low_walls()
		_backwards()
		_off_the_road()
		_doors()
		_along_the_walls()
		_alone(sedan)
		await _felt()
	await _done()


# ---------- a script at the wheel ----------

# Its back wheels here, its nose that way. False: there is no room for it.
func _set_down(car: Node3D, rear: Vector2, yaw: float) -> bool:
	var turned := Basis(Vector3.UP, yaw)
	var middle: Vector3 = Vector3(rear.x, 0, rear.y) - turned.z * car.wheel_at.y
	car.speed = 0.0
	car._push = 0.0
	car._steer = 0.0
	car._feel(middle.x, middle.z, turned, car._heights)
	var stands: Transform3D = car._ride(Transform3D(turned, middle))
	if not stands.is_finite() or car._blocked(stands):
		return false
	car.go(stands)
	return true


# The other two are not on its way.
func _alone(car: Node3D) -> void:
	for other: Node3D in [sedan, wagon]:
		if other != car:
			other.go_home()
	if car != app.car:
		app.car.go(Transform3D(Basis(), Vector3(0, -60, 0)))


# Corners of streets -> the lane, `off` metres further to the right.
func _lane(points: Array, off: float) -> PackedVector3Array:
	var corners := []
	var radii := []
	for i in points.size():
		var into: Vector2 = (points[i] - points[i - 1]).normalized() if i > 0 else Vector2.ZERO
		var on: Vector2 = (points[i + 1] - points[i]).normalized() if i + 1 < points.size() else Vector2.ZERO
		corners.append(points[i] + Vector2(-into.y - on.y, into.x + on.x) * (LANE + off))
		if i > 0 and i + 1 < points.size():
			radii.append(RIGHT if into.cross(on) > 0 else CORNER)
	return _way(corners, radii)


# Along there as _follow() does it, a careful person. Answers how often the look-ahead wanted it slower than it was.
func _along(car: Node3D, way: PackedVector3Array, hz: int, ends := 0.0) -> Dictionary:
	var out := {"held": 0, "met": 0, "fast": 0.0, "steps": 0, "least": 1.0, "where": Vector3.ZERO, "far": 0.0}
	var on := Vector2(way[1].x - way[0].x, way[1].y - way[0].y)
	if not _set_down(car, Vector2(way[0].x, way[0].y), atan2(-on.x, -on.y)):
		out.met = 1
		return out
	var slows: float = car.brake / 5.0
	var bends: float = car.side / 3.0
	var i := 0
	for step in 200 * hz:
		i = _next(car, way, i)
		var v: float = car.speed
		var steer := _steer_to(car, way, i)
		var most := INF
		for k in range(i, mini(i + 80, way.size())):
			most = minf(most, sqrt(minf(way[k].z * way[k].z * bends, 1000.0) + 2 * 2.6 * slows * maxf((k - i) * .25 - v * car.soft, 0.0)))
		var left_over: float = (way.size() - 1 - i) * .25 - car.wheel_at.y
		most = minf(most, sqrt(maxf(left_over - .15 - v * .12, 0.0) * 2 * 3.2 * slows))
		if left_over < .3 and v < .6 or v == 0.0 and step > hz * 3:
			break
		car._drive(steer, 1.0 if v < most - .3 else 0.0, 1.0 / hz, 0.0 if v < most + .2 else 1.0)
		out.steps += 1
		out.fast = maxf(out.fast, car.speed)
		if v > .3 and car.speed == 0.0:
			out.met += 1
			out.where = car.global_position
		var may: float = car._allowed() if car.speed else INF
		if car.speed > may + .01 and left_over > ends:
			out.held += 1
			if may / car.speed < out.least:
				out.least = may / car.speed
				out.where = car.global_position
	out.far = way.size() * .25
	return out


# Straight on from there with the pedal down, until it stands. `pace` below nought: backwards.
func _into(car: Node3D, rear: Vector2, yaw: float, pace: float, hz: int, most := 90.0) -> Dictionary:
	var out := {"blow": -1.0, "gone": 0.0, "hardest": 0.0, "late": false, "saw": INF}
	if not _set_down(car, rear, yaw):
		return out
	car.speed = pace
	var had := INF
	while out.gone < most:
		var was: float = absf(car.speed)
		var at: Vector3 = car.global_position
		car._drive(0.0, signf(pace), 1.0 / hz)
		had -= was / hz                      # so far away it must be now, if it is the same thing
		if car.seen < had - .3 and (was * was - car.BUMP * car.BUMP) / (2.0 * maxf(car.seen - car.LOOK_GAP, .01)) > car.look + .1:      # it can no more stop in time with less
			out.late = true
		if car.seen < had - .3 or car.seen > had:
			had = car.seen
		if car.seen < INF:
			out.saw = minf(out.saw, out.gone)
		if car.speed == 0.0:
			out.blow = was
			break
		out.hardest = maxf(out.hardest, (was - absf(car.speed)) * hz)
		out.gone += car.global_position.distance_to(at)
	return out


# ---------- it does not brake for nothing ----------

func _never_for_nothing() -> void:
	var x: PackedFloat32Array = land.xs
	var z: PackedFloat32Array = land.zs
	var home := Vector2(13.9, z[2])
	var routes := {
		"school": [home, Vector2(-128, z[2])],
		"tavern by Chestnut": [home, Vector2(x[3], z[2]), Vector2(x[3], z[3]), Vector2(6, z[3])],
		"tavern by Main": [home, Vector2(x[4], z[2]), Vector2(x[4], z[3]), Vector2(6, z[3])],
		"shop": [home, Vector2(100, z[2])],
		"plant": [home, Vector2(x[5], z[2]), Vector2(x[5], z[4]), Vector2(177, z[4])],
		"manor": [home, Vector2(x[2], z[2]), Vector2(x[2], z[1]), Vector2(-125, z[1])],
		"Bypass and Riverfront": [home, Vector2(x[7], z[2]), Vector2(x[7], z[6] - 6)],
		"Reservoir and Riverfront": [home, Vector2(x[0], z[2]), Vector2(x[0], z[6] - 6)],
	}
	for one: Array in [[sedan, "family"], [wagon, "family"], [app.car, "red"], [sedan, "family gentle"], [wagon, "family gentle"], [app.car, "red gentle"]]:
		var car: Node3D = one[0]
		_alone(car)
		if car != sedan:                 # it stands in the drive
			sedan.go(Transform3D(Basis(), Vector3(0, -80, 0)))
		car.use(car.FEEL[one[1]])
		# Up our drive, from both sides. There it ends before the garage door: the last metres are not asked.
		var ends := Vector2(PARKED.x, PARKED.y - 1.49 + _nose(sedan) - _nose(car))
		var up := {
			"home from the east": _way([Vector2(50, z[2] - LANE), Vector2(30, z[2] - LANE), Vector2(24, z[2] + .4), Vector2(PARKED.x, z[2] + .4), ends], [3, 3, INTO_DRIVE]),
			"home from the west": _way([Vector2(-30, z[2] + LANE), Vector2(PARKED.x, z[2] + LANE), ends], [CORNER]),
		}
		for hz: int in STEPS:
			var held := 0
			var met := 0
			var far := 0.0
			var fast := 0.0
			for title: String in routes.keys() + up.keys():
				for off: float in [0.0, -.8, .8]:
					if off and (title in up or one[1] != "family" or car != sedan or hz != 72):
						continue
					var got := _along(car, up[title], hz, 3.5) if title in up else _along(car, _lane(routes[title], off), hz)
					held += got.held
					met += got.met
					far += got.far
					fast = maxf(fast, got.fast)
					if got.held or got.met:
						print("  %s %+.1f m, %d steps: held back in %d, down to %.2f, met %d, at %s" % [title, off, hz, got.held, got.least, got.met, got.where])
			_check(held == 0 and met == 0 and fast > car.top - .1, "%s, \"%s\", %d steps a second: %.0f m along the streets, up to %.1f m/s, held back in %d steps, met %d" % [_title(car), one[1], hz, far, fast, held, met])
		car.use(car.FEEL[one[1].trim_suffix(" gentle")])
	_alone(sedan)


# ---------- and it does brake ----------

func _place(i: int) -> Vector2:
	return Vector2(-150 + (i % 10) * 32, land.zs[i / 10] + 1.5)


func _in_time() -> void:
	for one: Array in [[sedan, "family"], [app.car, "red"], [sedan, "family gentle"]]:
		var car: Node3D = one[0]
		_alone(car)
		car.use(car.FEEL[one[1]])
		for hz: int in STEPS:
			var soft := 0
			var fastest := 0.0
			var hardest := 0.0
			var hardest_in_time := 0.0
			for w: Array in WAYS:
				var got := _into(car, _place(w[0]), w[1] * TAU / 24, minf(FAST, car.top), hz)
				soft += int(got.blow > 0 and got.blow <= .6)
				fastest = maxf(fastest, got.blow)
				hardest = maxf(hardest, got.hardest)
				if not got.late:
					hardest_in_time = maxf(hardest_in_time, got.hardest)
				if got.blow > .6 or got.blow < 0 or not got.late and got.hardest > car.look + .5:
					print("  %s: %.1f m/s after %.1f m, slowed by %.1f m/s2%s, at %s" % [w, got.blow, got.gone, got.hardest, ", seen late" if got.late else "", car.global_position])
			_check(soft >= 32 and fastest < 7.0 and hardest <= 7.01 and hardest_in_time <= car.look + .5, "%s, \"%s\", %d steps: %d of %d long ways into something end at walking pace, the worst at %.1f m/s. Slowed by %.2f m/s2 at most where it was in sight in time, else %.2f"
					% [_title(car), one[1], hz, soft, WAYS.size(), fastest, hardest_in_time, hardest])
			var blows := []
			for w: Array in WORST:
				blows.append(snappedf(_into(car, _place(w[0]), w[1] * TAU / 24, minf(FAST, car.top), hz).blow, .1))
			_check(blows.max() < 8.0 and blows.min() > 0.0, "%s, \"%s\", %d steps: and the five worst places, m/s: %s" % [_title(car), one[1], hz, blows])
		car.use(car.FEEL[one[1].trim_suffix(" gentle")])


func _low_walls() -> void:
	_alone(sedan)
	var over := PhysicsShapeQueryParameters3D.new()     # a look that starts at .45 m
	over.shape = BoxShape3D.new()
	over.shape.size = Vector3(1.9, .8, .5)
	over.collision_mask = sedan.SOLID
	over.exclude = sedan._way.exclude
	var seen := 0
	var over_them := 0
	var worst := 0.0
	for w: Array in LOW:
		var yaw: float = w[2] * PI / 4
		var to := Vector2(w[0], w[1])
		var ahead := Vector2(-sin(yaw), -cos(yaw))
		var got := _into(sedan, to - ahead * 24.0, yaw, FAST, 72)
		over.transform = sedan.global_transform.translated_local(Vector3(0, .85, sedan._bumper(1.0) + .3))
		over.motion = -sedan.global_basis.z * 1.0
		over_them += int(sedan.get_world_3d().direct_space_state.cast_motion(over)[0] == 1.0)
		seen += int(got.saw < INF and Vector2(sedan.global_position.x, sedan.global_position.z).distance_to(to) < 3.7)
		worst = maxf(worst, got.blow)
	_check(seen == LOW.size() and worst <= .6 and over_them == LOW.size(), "%d of %d low walls are seen, and met at %.2f m/s at most. A look from .45 m up goes over %d of them" % [seen, LOW.size(), worst, over_them])


# Backwards at full speed into the fronts of houses, beside their steps.
func _backwards() -> void:
	for car: Node3D in [sedan, wagon, app.car]:
		_alone(car)
		for hz: int in STEPS:
			var hits := 0
			var worst := 0.0
			var hardest := 0.0
			for lot: Dictionary in app.lots:
				if lot.special or absf(lot.entry.z - lot.rect.end.y) > .1 or hits == 20:
					continue
				var got := _into(car, Vector2(lot.entry.x + 3.0, lot.rect.end.y + 9.0), PI, -car.top_back, hz, 12.0)
				if got.blow > 0 and got.gone > 3.0:
					hits += 1
					worst = maxf(worst, got.blow)
					hardest = maxf(hardest, got.hardest)
			_check(hits == 20 and worst <= .55, "%s, %d steps: backwards at %.1f m/s to %d house fronts, met at %.2f m/s at most, slowed by %.1f m/s2" % [_title(car), hz, car.top_back, hits, worst, hardest])


# ---------- where it may drive ----------

# From a street onto the lawns, the pedal down all the way.
func _off_the_road() -> void:
	for car: Node3D in [sedan, app.car]:
		_alone(car)
		for row: String in ["family", "family gentle"] if car == sedan else ["red", "red gentle"]:
			car.use(car.FEEL[row])
			var free := range(0, 960, 3)     # where nothing stands in the way for long enough, by the first turn
			for hz: int in STEPS:
				var tries := free
				free = []
				var hardest := 0.0
				var over := 0.0
				for i: int in tries:
					if not _set_down(car, _place(i % 40), i / 40 * TAU / 24):
						continue
					car.speed = car.top
					var off := 0.0           # seconds
					for step in 9 * hz:
						var was: float = car.speed
						var on: bool = land.on_road(car.global_position.x, car.global_position.z)
						off = 0.0 if on else off + 1.0 / hz
						car._drive(0.0, 1.0, 1.0 / hz)
						if car.speed == 0.0 or car.seen < 20.0 and car.speed > car._allowed() - .1:
							break
						if not on:
							hardest = maxf(hardest, (was - car.speed) * hz)
						if off > (car.top - car.top_off_road) / 2.5 + car.soft:
							over = maxf(over, car.speed - car.top_off_road)
							if free.is_empty() or free.back() != i:
								free.append(i)
				_check(free.size() >= 3 and hardest <= 2.51 and over < .001, "%s, \"%s\", %d steps: off the road %d times. Slowed by %.2f m/s2 at most, and then never over %.0f m/s" % [_title(car), row, hz, free.size(), hardest, car.top_off_road])
			car.use(car.FEEL[row.trim_suffix(" gentle")])


# Straight at the doors a car would fit through, from the street and from behind, forward and backwards.
func _doors() -> void:
	var into := 0
	for car: Node3D in [sedan, wagon, app.car]:
		_alone(car)
		var deepest := 0.0
		var tried := 0
		var fastest := 0.0
		for id: String in car.WIDE_DOORS:
			var lot: Dictionary = app.lots[app.index[id]]
			var tries := 0
			for south: float in [1.0, -1.0]:
				for way: float in [1.0, -1.0]:
					for off: float in [16.0, 13.0, 10.0, 8.0, 6.5, 5.0]:
						var wall: float = lot.rect.end.y if south > 0 else lot.rect.position.y
						var got := _into(car, Vector2(lot.entry.x, wall + south * off), 0.0 if south * way > 0 else PI, way * minf(off - 3.0, car.top_off_road if way > 0 else car.top_back), 72, 60.0)
						if got.gone < 1.0:           # something stands there already
							continue
						var tip: float = (car.global_transform * Vector3(0, 0, car._bumper(way))).z
						deepest = maxf(deepest, (wall - tip) * south)
						fastest = maxf(fastest, got.blow)
						tries += 1
						break
			tried += int(tries > 1)
		_check(tried == 8 and deepest < 1.0 and fastest <= .6, "%s: at the doors of %d houses it gets %.2f m in at most, and stops at %.2f m/s" % [_title(car), tried, deepest, fastest])
	# And that is the rule's doing.
	var halls: Array[AABB] = app.car._halls.duplicate()
	app.car._halls.clear()
	for id: String in app.car.WIDE_DOORS:
		var lot: Dictionary = app.lots[app.index[id]]
		for off: float in [10.0, 8.0, 5.0]:
			if _into(app.car, Vector2(lot.entry.x, lot.rect.end.y + off), 0.0, app.car.top_off_road, 72, 60.0).blow >= 0.0:
				break
		into += int(lot.rect.end.y - app.car.global_position.z > 2.0)
	app.car._halls.assign(halls)
	_check(into >= 6 and halls.size() == 8, "without that rule the red car drives into %d of them" % into)


# Along the fronts of those houses, .3 m from the wall: the rule does not hold a car that is outside. The office's front
# door leads into the plant.
func _along_the_walls() -> void:
	for car: Node3D in [sedan, wagon, app.car]:
		_alone(car)
		var same := 0
		var free := 0
		for id: String in car.WIDE_DOORS:
			var rect: Rect2 = app.lots[app.index[id]].rect
			var gone := []
			var halls: Array[AABB] = car._halls.duplicate()
			for ruled in 2:
				car._halls.assign(halls if ruled else [])
				var most := 0.0
				for from: float in [rect.position.x - 6.0, rect.position.x, rect.position.x + 2.0]:
					most = maxf(most, _into(car, Vector2(from, rect.end.y + .3 + car.size.x * .5), -PI / 2, 2.0, 72, rect.size.x).gone)
				gone.append(snappedf(most, .01))
			car._halls.assign(halls)
			same += int(gone[0] == gone[1] or id == "plant-office")
			free += int(gone[1] >= rect.size.x - .5)
			print("  %s, %.1f m of front: %s m without the rule and with it" % [id, rect.size.x, gone])
		# Most fronts have steps and bushes. So the rule alone, too, at every metre of every side.
		var held := 0
		var asked := 0
		for id: String in car.WIDE_DOORS:
			var rect: Rect2 = app.lots[app.index[id]].rect
			for q in 4:
				var turned := Basis(Vector3.UP, q * PI / 2)
				var half: float = absf((turned.inverse() * Vector3(rect.size.x, 0, rect.size.y)).x) * .5
				var deep: float = absf((turned.inverse() * Vector3(rect.size.x, 0, rect.size.y)).z) * .5 + .3 + car.size.x * .5
				for along in range(-int(half), int(half) + 1):
					var at: Vector3 = Vector3(rect.get_center().x, 0, rect.get_center().y) + turned * Vector3(along, 0, deep)
					if app.lots.any(func(lot: Dictionary) -> bool: return lot.id != id and lot.rect.grow(car.size.z * .5).has_point(Vector2(at.x, at.z))):
						continue                 # the next house, wall to wall
					for way: float in [1.0, -1.0]:
						asked += 1
						held += int(car._indoors(Transform3D(turned * Basis(Vector3.UP, way * PI / 2), Vector3(at.x, 0, at.z))))
		_check(same == car.WIDE_DOORS.size() and free >= 1 and held == 0 and asked > 200, "%s: .3 m from the walls it goes as far as without the rule, and that holds it at %d of %d places along them" % [_title(car), held, asked])


# ---------- what you feel of it ----------

func _wall(at: Vector3, yaw := 0.0) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(.2, 2.5, 6)
	wall.add_child(shape)
	app.add_child(wall)
	wall.global_position = at + Vector3.UP * 1.2
	wall.rotation.y = yaw
	return wall


# In a street, a wall 6 m behind you and one 45 m ahead. Backwards into the one, and forward into the other.
func _felt() -> void:
	await _in_and_awake(sedan)
	for hz: int in STEPS:
		Engine.physics_ticks_per_second = hz
		_stand_at(sedan, Vector3(-60, 0, land.zs[3] + LANE), -PI / 2)
		var walls := [_wall(sedan.to_global(Vector3(0, 0, sedan._bumper(-1.0) + 6.1))), _wall(sedan.to_global(Vector3(0, 0, sedan._bumper(1.0) - 45.1)))]
		await _frames(4)
		var ticks := {left: [], right: []}       # how far it was from the wall
		var pulses := {left: 0, right: 0}
		var from := sedan.global_position
		var leans := 0.0
		var hardest := 0.0
		_met = 0
		_was = 0.0
		meter_start()
		Haptics.clear_recorded()
		Haptics.recording = true
		_stick(left, Vector2(0, -1))
		for i in hz * 8:
			var was: float = sedan.speed
			await get_tree().physics_frame
			if not _met:
				hardest = maxf(hardest, (sedan.speed - was) * hz)
			for p: Dictionary in Haptics.recorded:
				if p.frequency == 195.0 and p.strength < .4:       # the lever's own are stronger
					ticks[p.hand].append(6.0 - sedan.global_position.distance_to(from))
				elif p.frequency == 90.0:
					pulses[p.hand] += 1
			Haptics.clear_recorded()
			leans = maxf(leans, rad_to_deg(sedan._tilt.length()) if _met else 0.0)
			if _met and sedan._tilt == Vector3.ZERO:
				break
		# The bump itself, half a metre a second at once, is 6.0 on this meter.
		var over := meter_stop({"brake": 6.1, "tilt": .1, "drift": WITHIN})
		var near: Array = ticks[left]
		_check(_met == 1 and pulses == {left: 1, right: 1} and near == ticks[right] and near.size() >= 5 and near[0] < 1.5 and near.back() < .2, "backwards, %d steps: %d ticks in both hands, from %.2f m on. Then the wall: one pulse %s" % [hz, near.size(), near[0] if near else INF, pulses])
		_check(over.is_empty() and leans > .1 and hardest < 5.0, "the car dips by %.2f degrees, your view by %.3f. Slowed by %.2f m/s2 before it %s" % [leans, _worst.tilt, hardest, over])
		_stick(left, Vector2.ZERO)
		await _frames(20)
		_met = 0
		_was = 0.0
		var blow := 0.0
		var fast := 0.0
		hardest = 0.0
		meter_start()
		_stick(left, Vector2(0, 1))
		for i in hz * 12:
			var was: float = sedan.speed
			await get_tree().physics_frame
			fast = maxf(fast, sedan.speed)
			if _met:
				blow = was
				break
			hardest = maxf(hardest, (was - sedan.speed) * hz)
		over = meter_stop({"brake": 6.1, "tilt": .1, "drift": WITHIN, "gas": 2.7 * 1.1})
		_stick(left, Vector2.ZERO)
		Haptics.recording = false
		_check(_met == 1 and blow <= .55 and fast > 9.0 and hardest < 5.0 and over.is_empty(), "the stick held forward, %d steps: from %.1f m/s to the wall, met at %.2f m/s, slowed by %.2f m/s2 at most %s" % [hz, fast, blow, hardest, over])
		for wall: Node in walls:
			wall.queue_free()
		await _frames(20)
	Engine.physics_ticks_per_second = 72
	await _out_home(sedan)
