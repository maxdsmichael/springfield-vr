extends RefCounted
## The town's through streets form a grid. Every stop faces an avenue.
## Keep the driveway on the walking leg. Cars park on the avenue.

# Keep a turn available across both lanes, including left turns made
# a little beyond the centre line. The asphalt extends 3.05 m each side.
const CROSSING := 3.8
const ARRIVE := 6.
const LEAVE := 8.
var _roads: Dictionary
var _last := Vector2.INF
var _destination := Vector2.INF
var _along := true
var _arrived := false


func _init(roads: Dictionary) -> void:
	_roads = roads


func _nearest(numbers: Array, here: float) -> int:
	var best := 0
	for i in range(1, numbers.size()):
		if absf(numbers[i] - here) < absf(numbers[best] - here):
			best = i
	return best


func _crossing(x: float, end: float, facing: float, onward: float) -> int:
	# Prefer continuing ahead over reversing in traffic. For two deliveries
	# on the same avenue, approach from the side that leaves the car pointed
	# towards the following door. Otherwise use the shortest road distance.
	var best := INF
	var pick := 0
	var span: float = _roads.xs.back() - _roads.xs.front()
	for i in _roads.xs.size():
		var cross: float = _roads.xs[i]
		var before := absf(x - cross)
		var travel := before + absf(end - cross)
		if (cross - x) * facing < -CROSSING:
			travel += 4. * span
		if (end - cross) * onward < 0.:
			travel += 2. * span
		# Among routes of equal length take the first available turn.
		var score := travel + before * .001
		if score < best:
			pick = i
			best = score
	return pick


func _bend(heading: Vector2, exit: Vector2) -> String:
	var sign_of_turn := heading.cross(exit)
	if absf(sign_of_turn) < .35:
		return ""
	return "Right" if sign_of_turn > 0. else "Left"


func drive(here: Vector2, facing: Vector2, door: Vector2, street: float, next_stop := Vector2.INF) -> Dictionary:
	var xi := _nearest(_roads.xs, here.x)
	var zi := _nearest(_roads.zs, here.y)
	var dest := _nearest(_roads.zs, street)
	var x: float = _roads.xs[xi]
	var z: float = _roads.zs[zi]
	var dx := absf(here.x - x)
	var dz := absf(here.y - z)
	var continuing := door == _destination and _last.distance_squared_to(here) <= 64.
	_last = here
	_destination = door
	if maxf(dx, dz) < 5.5:
		# The nearest line swaps twice when passing straight through an
		# intersection. Use heading there, with a small dead zone around 45°.
		var heading := absf(facing.x) - absf(facing.y)
		if not continuing or absf(heading) > .11:
			_along = heading > 0.
	else:
		_along = dz <= dx
	var curb := Vector2(door.x, street)
	var start := Vector2(here.x, z) if _along else Vector2(x, here.y)
	var path := PackedVector2Array([start])
	var avenue: String = _roads.avenues[dest]
	var road: String = _roads.avenues[zi] if _along else _roads.streets[xi]
	var upcoming := avenue
	if _along and zi != dest:
		var onward := 0.
		if next_stop.is_finite() and _nearest(_roads.zs, next_stop.y) == dest:
			onward = signf(next_stop.x - door.x)
		xi = _crossing(here.x, door.x, facing.x, onward)
		x = _roads.xs[xi]
		upcoming = _roads.streets[xi]
		path.append(Vector2(x, z))
	if not _along or zi != dest:
		path.append(Vector2(x, street))
	path.append(curb)

	var turn := "Straight"
	var then_turn := ""
	var label := road
	var step := path[1] - start
	var remaining := step.length()
	var behind := step.normalized().dot(facing) < -.35
	_arrived = zi == dest and dz < 4.5 and here.distance_to(curb) <= (LEAVE if continuing and _arrived else ARRIVE)
	if _arrived:
		turn = "Arrived"
		label = avenue
		remaining = 0.
	elif behind and remaining > CROSSING:
		turn = "Turn around"
		remaining = 0.
	elif path.size() > 2:
		# When crossing the centre line, use the direction of travel
		# instead of pointing back at the centre we just passed.
		var entry := step.normalized()
		if behind or remaining < .1:
			entry = Vector2(signf(facing.x), 0) if _along else Vector2(0, signf(facing.y))
			remaining = 0.
			path[0] = path[1]
		var exit := path[1].direction_to(path[2])
		var bend := _bend(entry, exit)
		if bend:
			turn = bend
			label = upcoming
			if path.size() > 3:
				then_turn = _bend(exit, path[2].direction_to(path[3]))
	var distance := 0.
	for i in range(1, path.size()):
		distance += path[i].distance_to(path[i - 1])
	path.append(door)
	return {"turn":turn, "then_turn":then_turn, "turn_distance":roundi(remaining), "street":label,
			"road":road, "distance":0 if _arrived else roundi(distance), "curb":curb, "path":path}
