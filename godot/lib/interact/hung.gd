# A loose thing that hangs on a hook. Brush it, or hit it lightly with something, and it swings about
# the hook, knocks against the wall behind it and settles. Hit hard, it comes off the hook.
#
# The thing stays frozen while it swings, so it can never slide off or shake its neighbours loose. This
# only turns it about the hook. Give one to any Carried with a place (Hung.on).
class_name Hung
extends Node

const COMES_OFF := 1.7    # metres a second: struck harder than this by a door or a hand, it leaves its hook
const JOLT := 0.9         # and the speed a loose thing has to leave it with, by their weights: a tossed
                          # screwdriver only sets a shovel swinging, a paint tin thrown hard fetches it down
const FEELS := 0.06       # metres: how near a palm has to pass to brush it
const HIP := 0.24         # and how near the middle of somebody walking past
const SLOWEST := 0.15     # metres a second: under this a hand is reaching for it, not brushing it
const DAMPING := 0.07
const LAST := 0.02        # radians: a swing this small dies quickly, and doesn't fade for ever
const KNOCKS := 0.07      # metres a second at the tip: slower than this, it meets the wall in silence
const PLAYER := 1 << 19   # XR Tools puts the body here itself

var carried: Carried
var hook: Vector3         # where it hangs from, in its own frame
var out: Vector3          # the way out from the wall behind it
var most := 0.12          # radians: as far as it swings
var back := 0.12          # and as far as it swings toward the wall
var angle := Vector2.ZERO # along the wall, and out from it
var speed := Vector2.ZERO
var wind := Vector2.ZERO  # a lean on top of the swing, for a thing that hangs in a breeze
var knocks := 0           # times it has met the wall, for tests
var _rest: Transform3D
var _now: Transform3D
var _pull: float          # how hard its weight draws it back, as (radians a second) squared
var _reach: float         # from the hook to its far end
var _near := {}           # who is close: body -> where it was
var _brushed := {}


# `at` is the hook in the thing's own frame. `gap` is how far its lower end hangs from the wall, in
# metres (0: no wall). `lean` is how far off plumb it rests, in degrees, as nothing hangs quite true.
static func on(thing: Carried, at: Vector3, outward: Vector3, gap := 0.0, lean := 0.0, limit := 0.12) -> Hung:
	var hung := Hung.new()
	hung.carried = thing
	hung.hook = at
	hung.out = outward
	hung.most = limit
	thing.body.add_child(hung)
	hung._hang(gap, deg_to_rad(lean))
	return hung


func _hang(gap: float, lean: float) -> void:
	_reach = maxf(hook.y - carried.box.position.y, 0.05)
	_pull = 9.81 / (_reach * 0.67)
	back = minf(gap / _reach, most) if gap > 0.0 else most
	_rest = carried.body.global_transform
	_rest = _turned(Vector2(lean, 0.0))
	carried._home = _rest
	pose()
	# A Carried lets go of its place at any touch. Here a light one only sets it swinging.
	carried.hit.disconnect(carried._on_hit)
	carried.hit.connect(_on_hit)
	carried.put_back.connect(func() -> void: _start(Vector2(0.4, 0.5) * most * sqrt(_pull)))
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = carried.box.size + Vector3.ONE * 0.2
	shape.position = carried.box.get_center()
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = Layers.HANDS | PLAYER
	area.monitorable = false
	area.add_child(shape)
	carried.body.add_child(area)
	area.body_entered.connect(func(who: Node3D) -> void:
		_near[who] = _middle(who)
		set_physics_process(true))
	area.body_exited.connect(func(who: Node3D) -> void:
		_near.erase(who)
		_brushed.erase(who))
	set_physics_process(false)


# On its hook, swinging or not. Taken, knocked off or lying somewhere else, it is not.
func hangs() -> bool:
	if carried.holder or not carried.body.freeze or carried.broken:
		return false
	var at := carried.body.global_transform
	if at.is_equal_approx(_now):
		return true
	if not at.is_equal_approx(_rest):
		return false
	angle = Vector2.ZERO   # hung up again, or tidied while it swung
	speed = Vector2.ZERO
	_now = _rest
	return true


func pose() -> void:
	_now = _turned(angle + wind)
	carried.body.global_transform = _now


func _turned(by: Vector2) -> Transform3D:
	var pivot := _rest * hook
	var turn := Basis(out, by.x) * Basis(out.cross(Vector3.UP), by.y)
	return Transform3D(turn * _rest.basis, pivot + turn * (_rest.origin - pivot))


# Pushed at a point, at that point's speed. `share` is how much of the push it takes up.
func push(at: Vector3, velocity: Vector3, share := 0.7) -> void:
	var arm := at - _now * hook
	var spin := arm.cross(velocity) / maxf(arm.length_squared(), 0.02) * share
	_start(Vector2(spin.dot(out), spin.dot(out.cross(Vector3.UP))))


func _start(spin: Vector2) -> void:
	speed = (speed + spin).limit_length(most * sqrt(_pull))
	set_physics_process(true)


func _on_hit(by: Node3D, at: Vector3, how_fast: float) -> void:
	var striker := Holdable.of(by) as Carried
	var weight := striker.body.mass / (striker.body.mass + carried.body.mass) if striker else 1.0
	if how_fast * weight > (JOLT if striker else COMES_OFF) or not hangs():
		carried._on_hit(by, at, how_fast)
		return
	var velocity := striker.moving() if striker else Vector3.ZERO
	if velocity.length_squared() < 0.01:
		velocity = -out * how_fast
	push(at, velocity, minf(1.4 * weight, 1.0) if striker else 0.7)


# The middle of a palm, or of a walker at the height of the thing.
func _middle(who: Node3D) -> Vector3:
	if who is CharacterBody3D:
		var middle := carried.body.global_transform * carried.box.get_center()
		return Vector3(who.global_position.x, middle.y, who.global_position.z)
	return who.global_transform * Hands.GRIP


func _brush(dt: float) -> void:
	for who: Node3D in _near:
		var at := _middle(who)
		var velocity: Vector3 = (at - _near[who]) / dt
		_near[who] = at
		# Snapped back to the controller, or set down somewhere else: that is no push.
		if who in _brushed or velocity.length() < SLOWEST or velocity.length() > 6.0:
			continue
		if carried.touches(at, HIP if who is CharacterBody3D else FEELS):
			_brushed[who] = true
			push(at, velocity)


func _physics_process(dt: float) -> void:
	if not hangs():
		angle = Vector2.ZERO
		speed = Vector2.ZERO
		_brushed.clear()
		set_physics_process(false)
		return
	_brush(dt)
	if speed == Vector2.ZERO and angle == Vector2.ZERO:
		if _near.is_empty():
			set_physics_process(false)
		return
	var size := sqrt(angle.length_squared() + speed.length_squared() / _pull)   # how far it still swings
	var damping := DAMPING + 0.16 * (1.0 - minf(size / LAST, 1.0))
	speed += (-_pull * angle - 2.0 * damping * sqrt(_pull) * speed) * dt
	angle += speed * dt
	if angle.y < -back:
		angle.y = -back
		_knock(-speed.y * _reach)
		speed.y *= -0.5
	angle = angle.limit_length(most)
	if size < 0.0012:
		angle = Vector2.ZERO
		speed = Vector2.ZERO
	pose()


func _knock(tip: float) -> void:
	if tip < KNOCKS:
		return
	knocks += 1
	var end := _now * Vector3(hook.x, carried.box.position.y, hook.z)
	Sounds.play(Matter.contact_cue(Matter.surface(carried.body)), end, linear_to_db(clampf(tip / 3.0, 0.03, 0.4)))
