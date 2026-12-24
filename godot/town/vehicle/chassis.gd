# How a car of the town rolls: its speed, its steering, the ground under its four wheels, the walls round it
# and its body on the springs. It knows nothing of hands, buttons or the seat. car.gd is the red car.
extends Node3D

const Home := preload("res://town/home/home.gd")
const Roads := preload("res://town/roads.gd")
const Board := preload("res://behaviours/skateboard.gd")
const EYE := Vector3(-.40, 1.17, 0)      # the red car's
const SOLID := Layers.WORLD | Layers.FURNITURE | Layers.STEPS | Layers.DOORS
const LOCK := .55         # radians the front wheels turn at full steering
const CALM := .45         # how much less a tuned car steers in the middle of its wheel
const SLOW_FOR_BEND := 5.0     # m/s2 at most, when you ask for a tighter bend than your speed allows
const OUT_OF_WALL := 1.0       # m/s, for a car that stands in something and is on its way out
const FEELER := .5        # metres: how thick the box is that looks for room before or behind the car,
const INSET := .2         # and how far inside the bumper it starts. It does not see what it stands in already
const BUMP := .5          # m/s: what is left at a wall
const LOOK_BRAKE := 4.5   # m/s2: so hard it brakes by itself for what it sees in time, or a tenth less than its row brakes,
const LOOK_LATE := 7.0    # and at most so hard for what comes into view late. The blow would be worse
const LOOK_GAP := .6      # metres: the last ones it creeps, so that you can park close
const WARNS := 1.5        # metres: at least so far it looks. Backwards your hands feel what is there
const TOUCHES := .2       # m/s: slower than this nobody hears or feels a wall
const OFF_ROAD_SLOWS := 2.5    # m/s2, from the road onto a lawn
const NEAR := .1          # metres
const ROLL := .7          # rounder than the tyre, so a kerb is a gentle bump
const STEPS := [0.0, -.14, .14, -.28, .28, -.42, .42]
const SEES := .05         # metres over and under the solid ground: there the drawn one lies. A drain's hood stands 32 mm up
const DROP := .3          # a wheel does not climb or drop further than this at once: that is a wall
const EYE_SPRING := 12.0  # a second: how quickly your eye follows a car that the road lifts. 0: at once, as in the yard
const EYE_LIFT := 3.0     # m/s2: a kerb lifts it or drops it no harder than this,
const EYE_DEEP := .15     # metres: and only a bank taken far too fast, which leaves it further than this off its height, does
const EYE_TIPS := 6.0     # a second, as EYE_SPRING, for a car that the road tips: that throws a head to the side, which is worse
const KNOWS_HILL := .2    # seconds in which it takes on the climb of a hill, so that you do not sink into the seat there
const LOST := .5          # metres: a seat this far away was not lifted by a road. The car was put somewhere else
const LANE := 1.76        # metres from the middle of a street to the middle of a lane
const FLANK := .96        # metres from the middle of a car to just outside its doors,
const SIDE_STEP := .53    # from there to the middle of who stands beside it,
const AWAY := .5          # and from its bumper
const DRIVES_OFF := 6.0   # metres that are free before a car that was set down in a street
# Cars drive outdoors only. These houses have a door that is wide enough for one. false: in at the school's front, out at its back
const OUTDOORS_ONLY := true
const WIDE_DOORS := ["school", "school-commons", "plant", "plant-office", "mansion", "kwik", "row-03", "E3-s2"]
# Our lot, by x and z. For the town's land it is all one level lawn, but the drive rises from here to the garage.
const HOME := Rect2(-2.5, -5, 20.1, 17)

# How each kind of ride feels. Change a number here and nowhere else. What each one is: the variables below.
const FEEL := {
	"family": {"top": 12.0, "top_off_road": 4.0, "top_back": 3.0, "gas": 2.7, "gas_at_top": 1.5, "coast": 1.2,
			"brake": 5.0, "soft": .25, "side": 3.0, "turn": .78, "steers": 2.4, "rock": 1.0},
	"family gentle": {"top": 7.0, "top_off_road": 3.0, "top_back": 2.0, "gas": 1.5, "gas_at_top": 1.0, "coast": 1.0,
			"brake": 3.0, "soft": .4, "side": 2.0, "turn": .52, "steers": 1.2, "rock": 0.0},
	"red": {"top": 8.0, "top_off_road": 4.0, "top_back": 3.2, "gas": 2.7, "gas_at_top": 1.5, "coast": 1.95,
			"brake": 5.0, "soft": .25, "side": 3.0, "turn": .78, "steers": 2.4, "rock": 1.0},
	"red gentle": {"top": 6.0, "top_off_road": 3.0, "top_back": 2.0, "gas": 1.5, "gas_at_top": 1.0, "coast": 1.0,
			"brake": 3.0, "soft": .4, "side": 2.0, "turn": .52, "steers": 1.2, "rock": 0.0},
}

# What differs from car to car. As it stands here it is the red car in its practice yard.
var eye := EYE
var size := Vector3(1.89, 1.34, 4.53)
var center := Vector3(0, .82, 0)
var wheel_at := Vector2(.781, 1.39)      # from the middle: half the track, half the wheelbase
# What use() changes, in metres and seconds.
var top := 8.0
var top_off_road := INF   # on a drive, a walk or a lawn
var top_back := 3.2
var gas := 2.7            # up to 4 m/s, from there in a straight line to
var gas_at_top := 2.7
var coast := 1.95         # no pedal
var brake := 5.4
var soft := 0.0           # seconds in which a push or a brake grows to its full strength
var side := INF           # the biggest pull to the side
var turn := .78           # radians a second
var steers := 2.4         # of its whole way a second: how fast a stick or a key turns the wheel. That throws your seat aside
var calm := 0.0
var rock := 1.0           # share of the body's lean on its springs
var look := LOOK_BRAKE    # m/s2
var tuned := false        # has a row. Then it looks ahead for walls, too, and slows for a bend

var speed := 0.0
var bodies: Array[CollisionObject3D] = []      # what is solid of the car, and goes where it goes
var whole: AABB                                # all that you see of it, up to its roof
var seen := INF               # metres to what stands in its way, as far as it looks. INF: nothing, or it stands
var _steer := 0.0
var _push := 0.0              # how the speed changes now, while it is growing
var _locked := false          # braking so hard that the tyres slide
var _tilt := Vector3.ZERO     # how the body leans on its springs, and how fast that changes
var _rocking := Vector3.ZERO
var _test := PhysicsShapeQueryParameters3D.new()
var _clearance := PhysicsShapeQueryParameters3D.new()
var _way := PhysicsShapeQueryParameters3D.new()
var _floor := PhysicsRayQueryParameters3D.new()
var _beam := PhysicsRayQueryParameters3D.new()     # down to the ground at home
var _look_down := PhysicsRayQueryParameters3D.new()    # and to the ground as it is drawn
var _land: RefCounted      # the hills, if there are any
var _paths: Object         # and what is paved on them (landscape.gd)
var _halls: Array[AABB] = []     # inside the houses with a wide door
var _heights := PackedFloat32Array([0, 0, 0, 0])
var _eased := false        # somebody sits in it, and his eye is on the spring:
var _lift := 0.0           # how high the road has lifted your eye, and how fast that changes,
var _lift_goes := 0.0
var _tip := Vector3.ZERO   # how far the road's tilt has moved it over the ground, as the car is turned, and how fast that changes,
var _tip_goes := Vector3.ZERO
var _hill := 0.0           # how high the land was a step ago, without kerbs and gutters,
var _climb := 0.0          # and how fast the car climbs it


# Once, when `bodies` is filled. `cars`: what is solid of the other cars. A wheel does not stand on them.
func _prepare(land: RefCounted, cars: Array[RID]) -> void:
	_land = land
	var own: Array[RID] = []
	for body in bodies:
		own.append(body.get_rid())
	var shape := BoxShape3D.new()
	shape.size = size
	_test.shape = shape
	_test.collision_mask = SOLID
	_test.exclude = own + _land.solid if _land else own   # the wheels feel the hills themselves
	var space := BoxShape3D.new()
	space.size = Vector3(.54, 1.95, .54)
	_clearance.shape = space
	_clearance.collision_mask = SOLID
	var feeler := BoxShape3D.new()       # over a kerb and under a lintel, and just as wide as the car: a narrower one misses poles
	feeler.size = Vector3(size.x, 1.0, FEELER)
	_way.shape = feeler
	_way.collision_mask = SOLID
	_way.exclude = _test.exclude
	_floor.collision_mask = Layers.WORLD | Layers.STEPS
	_floor.exclude = own
	_beam.collision_mask = Layers.WORLD | Layers.STEPS
	own.append_array(cars)
	_beam.exclude = own
	_look_down.collision_mask = 0


# Once, too, when all cars stand in the town: the houses that a car does not drive into, half a metre in from their walls. And from
# now on it looks for the drawn ground. Before that there is no paving to find, and a ray into the half-built town ends the program.
func keep_out(lots: Array) -> void:
	_look_down.collision_mask = Board.PAVED
	for lot: Dictionary in lots:
		if OUTDOORS_ONLY and lot.id in WIDE_DOORS:
			var r: Rect2 = lot.rect.grow(-.5)
			_halls.append(AABB(Vector3(r.position.x, -50, r.position.y), Vector3(r.size.x, 100, r.size.y)))


# A loose thing that rides in the car is no wall to it, nor is the open settings panel. Nothing that the car asks from inside itself may find it.
func ignore(body: RID, on: bool) -> void:
	for ask: RefCounted in [_test, _clearance, _way, _floor, _beam]:
		var out: Array[RID] = ask.exclude
		if on:
			out.append(body)
		else:
			out.erase(body)
		ask.exclude = out


# Take one row of FEEL, from now on.
func use(row: Dictionary) -> void:
	for what: String in row:
		set(what, row[what])
	calm = CALM
	look = minf(LOOK_BRAKE, brake * .9)
	tuned = true


# ---------- what a car fills in ----------

func _lean(_by: Vector3) -> void:   # its body on the springs, radians
	pass


func _show(_distance: float) -> void:   # its wheels and its dials, after rolling this far
	pass


func _knock(_pace: float) -> void:   # it ran into something, this fast
	pass


# ---------- your view ----------

# The frame you ride in. The cabin pitches and rolls with the road. Your view stays upright: a tilted horizon makes
# people ill. And a kerb lifts it softly.
func view() -> Transform3D:
	var turned := Basis(Vector3.UP, global_rotation.y)
	return Transform3D(turned, eye_point() - turned * eye)


func eye_point() -> Vector3:
	if not _eased:
		return to_global(eye)
	return Vector3(global_position.x, _lift, global_position.z) + Basis(Vector3.UP, global_rotation.y) * (eye + _tip)


# How far the road has tipped the seat's eye from where it would be on level ground.
func _tipped() -> Vector3:
	return Basis(Vector3.UP, -global_rotation.y) * (global_basis * eye) - eye


# Somebody sits in it from now on, or nobody does. Or the car was put somewhere else: your eye is there at once.
func level_eye(sits: bool) -> void:
	_eased = sits and tuned and EYE_SPRING > 0
	_tip = _tipped()
	_lift = global_position.y + _tip.y
	_lift_goes = 0.0
	_tip.y = 0.0
	_tip_goes = Vector3.ZERO
	_hill = _land_height()
	_climb = 0.0


# Once a step, when the car has moved. Your eye follows on springs that do not swing: a kerb comes to it as a gentle
# rise. The hill itself it knows. A plain spring would leave you .14 m deep in the seat on the steepest street, and a
# softer one deeper still, so the push up and down has a limit of its own. The springs are too calm to overshoot with it.
# True while your eye moves in the car.
func _ease_eye(dt: float) -> bool:
	if not _eased:
		return false
	var aside := _tipped() - _tip
	var up := global_position.y + aside.y - _lift
	aside.y = 0.0
	if absf(up) > LOST:
		level_eye(true)
		return true
	var hill := _land_height()
	_climb += ((hill - _hill) / dt - _climb) * minf(dt / KNOWS_HILL, 1.0)
	_hill = hill
	if speed == 0 and absf(up) + aside.length() < .0003 and absf(_lift_goes) + _tip_goes.length() < .003:
		var rests := up == 0.0 and aside == Vector3.ZERO
		_lift += up
		_tip += aside
		_lift_goes = 0.0
		_tip_goes = Vector3.ZERO
		return not rests
	var most := EYE_LIFT * maxf(1.0, absf(up) / EYE_DEEP)
	_lift_goes += clampf((up * EYE_SPRING - (_lift_goes - _climb) * 2.0) * EYE_SPRING, -most, most) * dt
	_lift += _lift_goes * dt
	_tip_goes += (aside * EYE_TIPS - _tip_goes * 2.0) * EYE_TIPS * dt
	_tip += _tip_goes * dt
	return true


func _land_height() -> float:
	return _land.height(global_position.x, global_position.z) if _land else 0.0


# The open settings panel comes along until the car stands. `was` and `now`: your origin before this step and after it.
func carry_panel(app: Node, was: Transform3D, now: Transform3D) -> void:
	var panel: Node3D = app.menu
	var turned := now.basis * was.basis.inverse()
	panel.global_transform = Transform3D(turned * panel.global_basis, now.origin + turned * (panel.global_position - was.origin))
	panel.get_node("StaticBody3D").force_update_transform()   # or the laser finds it where it was
	app._menu_player_y = now.origin.y    # main.gd lifts it when your height changes. It has come along already


# ---------- rolling ----------

func _axis(value: float) -> float:
	return signf(value) * clampf((absf(value) - .14) / .86, 0, 1)


# The car and what is solid of it stand here now. The bodies are told at once, or whoever asks later in this
# step finds them where they were.
func go(pose: Transform3D) -> void:
	global_transform = pose
	for body in bodies:
		body.force_update_transform()


# `pedal` is the speed you want, -1 to 1 of the top. `braking`, 0 to 1, wins over it.
func _drive(steer: float, pedal: float, dt: float, braking := 0.0) -> void:
	seen = INF
	if speed == 0 and pedal == 0 and _steer == steer:
		return
	_steer = move_toward(_steer, steer, dt * steers)
	var target := pedal * (top if pedal > 0 else top_back)
	var off_road: bool = tuned and _land != null and not _land.on_road(global_position.x, global_position.z)
	if off_road:
		target = clampf(target, -top_off_road, top_off_road)
	var rate := lerpf(gas, gas_at_top, clampf((absf(speed) - 4.0) / (top - 4.0), 0, 1))
	if target * speed < 0:
		rate = brake
	elif target == 0 or tuned and absf(target) < absf(speed):
		rate = coast
	_locked = target * speed < 0 and absf(pedal) > .9 and absf(speed) > 2.0   # the pedal to the floor
	if braking > 0:
		target = 0
		rate = maxf(coast, brake * braking)
		_locked = braking > .9 and absf(speed) > 2.0
	if tuned:
		var fits := _fits(steer)
		target = clampf(target, -fits, fits)
		if absf(speed) > fits:
			rate = maxf(rate, SLOW_FOR_BEND)
		if off_road and absf(speed) > top_off_road:
			rate = maxf(rate, OFF_ROAD_SLOWS)
		if speed != 0:
			var may := _allowed()
			target = clampf(target, -may, may)
			if absf(speed) > may:            # over the last metres it gives away 10 cm of the gap, rather than brake harder for them
				rate = maxf(rate, clampf((speed * speed - BUMP * BUMP) / (2.0 * maxf(seen - LOOK_GAP + NEAR, .01)), look, LOOK_LATE))
	if soft > 0:
		var way := signf(target - speed)
		_push = 0.0 if speed == 0 else maxf(_push * way, 0.0)   # from a stand, or the other way: from nothing
		rate = minf(_push + dt * rate / soft, rate)
		_push = way * rate
	speed = move_toward(speed, target, dt * rate)
	# Bicycle model. Bound each step even on a long frame, including bumper swing.
	var steps := maxi(1, ceili(absf(speed * dt) / .075))
	var distance := speed * dt / steps
	for i in steps:
		if distance == 0:
			break
		var yaw := _yaw_rate() * dt / steps
		var next := Transform3D(Basis(Vector3.UP, global_rotation.y), global_position).translated_local(Vector3(0, 0, wheel_at.y))
		next = next.rotated_local(Vector3.UP, yaw).translated_local(Vector3(0, 0, -wheel_at.y - distance))
		next = _ride(next)
		var free := next.is_finite() and not _blocked(next)
		if not free and next.is_finite() and _leads_out(next):
			speed = clampf(speed, -OUT_OF_WALL, OUT_OF_WALL)
			free = true
		if not free:
			_hit(absf(speed))
			speed = 0
			break
		global_transform = next
		_show(distance)
	if distance != 0:
		go(global_transform)
	if speed == 0:
		_show(0)


# Heard at the bumper, felt in both hands, and the nose dips. Your view does not.
func _hit(pace: float) -> void:
	if pace < TOUCHES:                   # the gas held on, against it
		return
	var thud := Sounds.play("garage_door_thud", to_global(Vector3(0, .5, _bumper(signf(speed)))), lerpf(-14.0, 0.0, minf(pace / 4.0, 1.0)))
	if thud:
		thud.unit_size = 4.0             # as its doors and lids: sheet metal, out of doors
	_knock(pace)


# The speed that still ends at walking pace before what stands in the way. A brake needs `soft` seconds to grow, so it
# begins that much earlier.
func _allowed() -> float:
	var pace := absf(speed)
	var gap := LOOK_GAP + pace * soft * .5
	var need := maxf((pace * pace - BUMP * BUMP) / (2.0 * look), 0.0) + gap
	var far := maxf(need, WARNS)
	var way := signf(speed)
	# In a bend it looks where the bumper goes, which is far to the side: the rear wheels turn about a point beside them. Straight
	# ahead stands what it drives past, as on the way into our drive.
	var room := _room_for(way, far, clampf(_bend() * (far * .5 + absf(_bumper(way) - wheel_at.y)), -1.0, 1.0))
	seen = room if room < far else INF
	return INF if room >= need else sqrt(BUMP * BUMP + 2.0 * look * maxf(room - gap, 0.0))


# ---------- steering ----------

func _share(steer: float) -> float:   # of full steering, calm in the middle
	return steer * (1.0 - calm + calm * steer * steer)


# One over the radius, plus is right. The whole way of the wheel is spread over the bend that this speed
# allows, so no part of it is dead.
func _bend() -> float:
	var v := maxf(absf(speed), .1)
	return _share(_steer) * minf(tan(LOCK) / (2.0 * wheel_at.y), minf(side / (v * v), turn / v))


func _yaw_rate() -> float:
	if tuned:
		return -speed * _bend()
	return clampf(-speed * tan(_steer * LOCK) / (2.0 * wheel_at.y), -turn, turn)


# The speed that fits the bend you ask for, not the one the wheels have come to: they need .4 s. Faster than
# this, the car slows down for you. At full speed no bend of a street is gentle, and who holds the gas down
# would end in a garden.
func _fits(steer: float) -> float:
	return sqrt(side / maxf(absf(_share(steer)) * tan(LOCK) / (2.0 * wheel_at.y), .001))


# ---------- the ground ----------

# Metres above nought. At home a ray finds the drive and the garage, which the land does not know. In the
# street the land is right: the solid ground there lies flat over the gutter, and the drawn one dips.
func _ground(x: float, z: float) -> float:
	if HOME.has_point(Vector2(x, z)):
		_beam.from = Vector3(x, 1.0, z)   # under the lintel of the garage
		_beam.to = Vector3(x, -1.0, z)
		var hit := get_world_3d().direct_space_state.intersect_ray(_beam)
		if hit:
			return hit.position.y
	return _land.G + _land.ground(x, z)


# How far the ground you see lies over the one that the wheels feel, metres. The town draws its streets and walks a little
# over its land, and its lawns a little under it (roads.gd). The board has all that is drawn as something solid (board_ride.gd,
# _pave), so a ray finds a patch, a lid or a drain, too. Gravel and worn earth lie there 6 mm lower than you see them: wheels
# sink into those. Where the ray finds nothing, it is the usual lawn or our own lot. The foot of our drive dips to meet the
# walk (home.gd). Every wheel that is drawn on the ground asks here, and nowhere else. Nobody asks for a car that stands.
func _drawn_over(x: float, z: float) -> float:
	if _paths == null:
		return 0.0
	var solid := _ground(x, z)
	if _look_down.collision_mask:
		_look_down.from = Vector3(x, solid + SEES, z)
		_look_down.to = Vector3(x, solid - SEES, z)
		var hit := get_world_3d().direct_space_state.intersect_ray(_look_down)
		if hit:
			return hit.position.y - solid
	if HOME.has_point(Vector2(x, z)):
		var drive := x > Home.DRIVE.x and x < Home.DRIVE.y
		if z < Home.LOT.end.y:
			return -.0156 * Home._ease(Vector3(x, 0, z)) if drive else 0.0
		if drive:                        # what is solid of it still falls here, under the level walk
			return _land.G + Roads.WALK_RISE - solid
	if _land.on_road(x, z):
		return Roads.ROAD_RISE
	return lerpf(Roads.GRASS_RISE, Roads.WALK_RISE, _paths.paved(x, z))


# How far wheel k is drawn over the plane that the car stands on. `at` is its place in the car. One on a kerb rises by itself.
func _rise(k: int, at: Vector3) -> float:
	var foot := global_transform * Vector3(at.x, 0, at.z)
	return clampf(_heights[k] - foot.y, -.1, .1) + _drawn_over(foot.x, foot.z)


# How high each wheel stands: front right, front left, back right, back left.
func _feel(x: float, z: float, turned: Basis, into: PackedFloat32Array) -> void:
	var ahead := -turned.z
	for i in 4:
		var off := turned.x * (wheel_at.x if i % 2 == 0 else -wheel_at.x) + ahead * (wheel_at.y if i < 2 else -wheel_at.y)
		var high := -INF
		for step: float in STEPS:
			high = maxf(high, _ground(x + off.x + ahead.x * step, z + off.z + ahead.z * step)
					+ sqrt(ROLL * ROLL - step * step) - ROLL)
		into[i] = high


# Set the car down on its four wheels. No answer means a wheel met a wall or an edge.
func _ride(flat: Transform3D) -> Transform3D:
	if not _land:
		return flat
	var next := PackedFloat32Array([0, 0, 0, 0])
	_feel(flat.origin.x, flat.origin.z, flat.basis, next)
	for i in 4:
		if absf(next[i] - _heights[i]) > DROP:
			return Transform3D(Basis(), Vector3.INF)
	var rise := (next[0] + next[1] - next[2] - next[3]) / (4 * wheel_at.y)
	var lean := (next[0] + next[2] - next[1] - next[3]) / (4 * wheel_at.x)
	var ahead := (Vector3.UP * rise - flat.basis.z).normalized()
	var across := (flat.basis.x + Vector3.UP * lean).normalized()
	var up := across.cross(ahead).normalized()
	var pose := Transform3D(Basis(ahead.cross(up), up, -ahead), flat.origin)
	pose.origin.y = (next[0] + next[1] + next[2] + next[3]) / 4
	# The bumpers reach well past the wheels, and meet a garden wall first.
	var reach := size * .5 - Vector3(.045, 0, .065)
	for i in 4:
		var at := pose * Vector3(center.x + (reach.x if i % 2 else -reach.x), .35, center.z + (reach.z if i < 2 else -reach.z))
		if _ground(at.x, at.z) > at.y:
			return Transform3D(Basis(), Vector3.INF)
	_heights = next
	return pose


# ---------- walls ----------

func _blocked(pose: Transform3D) -> bool:
	_test.transform = pose.translated_local(center)
	return _indoors(pose) or not get_world_3d().direct_space_state.intersect_shape(_test, 1).is_empty()


# The middle of its front or of its back is in a house.
func _indoors(pose: Transform3D) -> bool:
	var front := pose * Vector3(0, .75, _bumper(1.0))
	var back := pose * Vector3(0, .75, _bumper(-1.0))
	for hall in _halls:
		if hall.has_point(front) or hall.has_point(back):
			return true
	return false


# Whether it is on this line as it stands now, give or take NEAR. Asked of the nodes: the physics moves some of a car a
# step later.
func crosses(from: Vector3, to: Vector3) -> bool:
	return _cuts(global_transform, whole, from, to)


static func _cuts(at: Transform3D, box: AABB, from: Vector3, to: Vector3) -> bool:
	var into := at.affine_inverse()
	return box.grow(NEAR).intersects_segment(into * from, into * to) != null


# How deep the car's box sits in what is solid there.
func _depth(pose: Transform3D) -> float:
	_test.transform = pose.translated_local(center)
	var pairs := get_world_3d().direct_space_state.collide_shape(_test, 16)
	var deep := 0.0
	for i in range(0, pairs.size(), 2):
		deep = maxf(deep, pairs[i].distance_to(pairs[i + 1]))
	return deep


# Who stands in a wall already may go where it is less deep. Asked 5 cm ahead: one step from a stand is
# shorter than the physics can tell apart.
func _leads_out(next: Transform3D) -> bool:
	return not _indoors(next) and _depth(next.translated_local(Vector3(0, 0, -signf(speed) * .05))) < _depth(global_transform)


func _bumper(way: float) -> float:   # z of the front one (1) or of the back one (-1)
	return center.z - way * size.z * .5


# Metres of room before the bumper (`way` 1) or behind it (-1), as far as `most`. `aside`: so far to the right for each metre.
func _room_for(way: float, most: float, aside := 0.0) -> float:
	var goes := global_basis * Vector3(aside, 0, -way).normalized()
	_way.transform = global_transform.translated_local(Vector3(0, .75, _bumper(way) + way * (FEELER * .5 + INSET)))
	_way.motion = goes * (most + INSET)
	var free: float = get_world_3d().direct_space_state.cast_motion(_way)[0]
	var room := most if free == 1.0 else clampf(free * (most + INSET) - INSET, 0.0, most)
	var from := to_global(Vector3(0, .75, _bumper(way)))
	var to := from + goes * most
	for hall in _halls:
		var door: Variant = hall.intersects_segment(from, to)
		if door != null:
			room = minf(room, from.distance_to(door))
	return room


# Where there is room to stand by the car: beside it, on this side first. Then behind it, before it, and at its two back
# corners. INF: nowhere.
func exit_spot(beside := -1.0) -> Vector3:
	for flank: float in [beside, -beside]:
		for along: float in [0.0, .65, -.65]:
			var spot := _exit_point(Vector3(flank * FLANK, 0, along), Vector3(flank * (FLANK + SIDE_STEP), 0, along))
			if spot.is_finite():
				return spot
	for way: float in [-1.0, 1.0]:
		var end := _bumper(way)
		for x: float in [0.0, .8 * beside, -.8 * beside]:
			var spot := _exit_point(Vector3(x, 0, end), Vector3(x, 0, end - way * AWAY))
			if spot.is_finite():
				return spot
	for flank: float in [beside, -beside]:
		var spot := _exit_point(Vector3(flank * FLANK, 0, _bumper(-1.0)), Vector3(flank * (FLANK + SIDE_STEP), 0, _bumper(-1.0) + AWAY))
		if spot.is_finite():
			return spot
	return Vector3.INF


# `edge` is the point of the car that is next to it.
func _exit_point(edge: Vector3, stand: Vector3) -> Vector3:
	var spot := to_global(stand)
	var world := get_world_3d().direct_space_state
	_floor.from = spot + Vector3.UP * .35
	_floor.to = spot - Vector3.UP * .30
	_floor.collision_mask = Layers.WORLD | Layers.STEPS
	var hit := world.intersect_ray(_floor)
	if hit.is_empty() or hit.normal.y < .86:
		return Vector3.INF
	spot = hit.position
	# Across a steep slope it leans over you. You are .4 m wide.
	if _cuts(global_transform, whole.grow(.2), spot + Vector3.UP * .3, spot + Vector3.UP * 1.75):
		return Vector3.INF
	# Include the gap to the door so a narrow wall cannot be crossed on dismount.
	_clearance.transform = Transform3D(Basis(Vector3.UP, global_rotation.y),
			spot + Vector3.UP * (1.01 + .38 * sqrt(1.0 / (hit.normal.y * hit.normal.y) - 1.0)))
	if not world.intersect_shape(_clearance, 1).is_empty():
		return Vector3.INF
	_floor.from = to_global(edge + Vector3.UP * .84)
	_floor.to = spot + Vector3.UP * .84
	_floor.collision_mask = SOLID
	if not world.intersect_ray(_floor).is_empty():
		return Vector3.INF
	return spot


# The nearest place on a lane where the car can stand and drive off, its nose the way that lane goes. On each lane it looks on from the
# point that is nearest to you, 2 m by 2 m.
func lane_near(point: Vector3) -> Transform3D:
	var best := Transform3D(Basis(), Vector3.INF)
	var nearest := INF
	var was := _heights.duplicate()
	for quarter in 4:
		var turned := Basis(Vector3.UP, quarter * PI / 2)
		var up_street := quarter % 2 == 0
		var streets: PackedFloat32Array = _land.xs if up_street else _land.zs
		var crossed: PackedFloat32Array = _land.zs if up_street else _land.xs
		for street in streets:
			var middle := street + LANE * roundf(turned.x.x + turned.x.z)
			var from := clampf(point.z if up_street else point.x, crossed[0] + 8.0, crossed[-1] - 8.0)
			for k in 400:
				var along := from + 2.0 * ceilf(k * .5) * (1.0 if k % 2 else -1.0)
				var flat := Transform3D(turned, Vector3(middle, 0, along) if up_street else Vector3(along, 0, middle))
				var far := Vector2(flat.origin.x - point.x, flat.origin.z - point.z).length()
				if far >= nearest:
					break
				if along < crossed[0] + 7.0 or along > crossed[-1] - 7.0:
					continue
				_feel(along if not up_street else middle, along if up_street else middle, turned, _heights)
				var stands := _ride(flat)
				if (stands.is_finite() and not _blocked(stands) and not _blocked(stands.translated_local(Vector3(0, 0, -DRIVES_OFF * .5)))
						and not _blocked(stands.translated_local(Vector3(0, 0, -DRIVES_OFF)))):
					best = stands
					nearest = far
					break
	_heights = was
	return best


# ---------- the springs ----------

# The body on its springs: it squats as the car pulls away, dips as it brakes and leans out of a bend.
# Only speed and steering push it. True until it is still again.
func _rock(before: float, dt: float) -> bool:
	if speed == before and speed == 0 and _tilt == Vector3.ZERO and _rocking == Vector3.ZERO:
		return false
	var pull := clampf((speed - before) / dt, -40., 40.)
	var bend := speed * _yaw_rate() if tuned else -speed * speed * tan(_steer * LOCK) / (2.0 * wheel_at.y)
	var rest := Vector3(.0042 * pull, 0, -.0042 * clampf(bend, -6.3, 6.3)) * rock
	_rocking += (68. * (rest - _tilt) - 7.4 * _rocking) * dt
	_tilt = (_tilt + _rocking * dt).clampf(-.04, .04)
	if speed == 0 and _tilt.length() < .0004 and _rocking.length() < .004:
		_tilt = Vector3.ZERO
		_rocking = Vector3.ZERO
	_lean(_tilt)
	return true
