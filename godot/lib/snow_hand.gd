# A handful belongs to one palm. The normal Grabber owns the squeeze,
# poses, latching and release just as it does for other portable things.
extends Holdable

var hand: XRController3D
var play: Node
var _grabber: HandGrabber
var _drive: Node
var _last := Vector3.ZERO
var _velocity := Vector3.ZERO
var _throw := Vector3.ZERO
var _age := 0.0
var _ready_for := 0.0
var _buzz := 0.0
var _first := true
var radius := .052


func setup(owner_play: Node, grabber: HandGrabber, controller: XRController3D) -> void:
	play = owner_play
	_grabber = grabber
	_drive = play.drive
	hand = controller
	within = .105
	priority = -3
	latchable = true
	locks_hand = false
	enabled = false
	part.hide()
	taken.connect(_pack)
	released.connect(_throw_ball)


func can_take(c: XRController3D) -> bool:
	return c == hand and holder == null


func reach(point: Vector3) -> float:
	return point.distance_to(part.global_position)


func _reach_box() -> AABB:
	return AABB()


func _palm() -> Vector3:
	var seen := Hands.collision_hand(hand)
	if not seen:
		return hand.global_position
	return seen.global_position.lerp(Hands.seen_bone(hand, "Middle_Proximal"), .67) - seen.global_basis.z * .024


func _pack(_c: XRController3D) -> void:
	var p := _palm()
	_drive.clear_at(p, .148, .065)
	radius = .052
	part.global_position = p
	part.scale = Vector3.ONE * radius
	part.show()
	_throw = Vector3.ZERO
	_velocity = Vector3.ZERO
	_ready_for = 0
	Haptics.pulse(hand, .4, .074, 105)
	Sounds.play("snow_pack", p, -4, randf_range(.91, 1.06))


func _throw_ball(_c: XRController3D) -> void:
	if part.visible and play.active:
		play.launch(part.global_position, _throw.limit_length(15.0), radius, play.BALL)
	part.hide()
	enabled = false


func tidy() -> void:
	part.hide()
	enabled = false
	_first = true
	_ready_for = 0
	_buzz = 0
	_velocity = Vector3.ZERO
	_throw = Vector3.ZERO
	if holder:
		_grabber.finish_action(holder)


func advance(dt: float) -> void:
	var p := _palm()
	var step := p - _last
	var before := _last
	_last = p
	if _first or step.length_squared() > .16:
		_first = false
		_ready_for = 0
		_velocity = Vector3.ZERO
		_throw = Vector3.ZERO
		part.global_position = p
		enabled = false
		return
	_buzz -= dt
	_ready_for -= dt
	_velocity = _velocity.lerp(step / maxf(dt, .001), 1 - exp(-33 * dt))
	var speed := _velocity.length()
	if holder:
		part.global_position = p
		# Remember the throw briefly as the fingers start opening.
		_age += dt
		if _age > .075 or speed >= _throw.length() or _throw.dot(_velocity) < 0:
			_age = 0
			_throw = _velocity
		return
	enabled = false
	if _grabber.held(hand):
		_ready_for = 0
		return
	if speed > 1.1 and _buzz <= 0 and play.knock(before, p, _velocity):
		Haptics.thud(hand, clampf(speed * .12, .25, .83))
		_buzz = .28
	if p.y > 1.55 or not _drive.bounds.grow(.1).has_point(p):
		return
	var dy: float = p.y - _drive.ground_at(p)
	if dy < -.08 or dy > 1.56:
		return
	var depth: float = _drive.depth(p)
	if depth > .003 and dy < depth + .076:
		_ready_for = .17
		if speed > .19 and step.length_squared() > .000003 and dy < depth + .035:
			var cut: int = _drive.clear_at(p, .139, minf(.085, step.length() * 1.8))
			if cut > 0:
				play.brush(p, _velocity)
				if _buzz <= 0:
					Haptics.pulse(hand, clampf(speed * .18, .09, .38), .06, 96)
					Sounds.play("snow_scoop", p, -9, randf_range(.88,1.13))
					_buzz = .22
	if _ready_for > 0 and dy < depth + .13:
		part.global_position = p
		enabled = true
