# On a screen, the keys steer and each free hand rides the rim. The grabber
# still owns all real holds, including a mouse reach for a dashboard control.
extends RefCounted

const Turner := preload("res://lib/interact/turner.gd")
const LOCK := 1.02    # radians shown at full keyboard lock, within reach of both arms
# A short key tap moves the tyres in a single physics step. Give the rim and
# both arms the same gradual start and stop. This is the combined average
# over four and six ticks, centred four ticks (56 ms) behind the tyres.
const WEIGHTS := [1., 2., 3., 4., 4., 4., 3., 2., 1.]
# Bend correction and minimum closure on the 15 mm leather. The test
# wheel_skin measures both the fingertip and the rest of each finger.
const PADS := {"Thumb": Vector2(.020, .83), "Index": Vector2(-.081, .4745),
		"Middle": Vector2(.054, .636), "Ring": Vector2(.071, .593)}

var _grips := {}      # controller poses in the rotating part's frame
var _modes := {}
var reaching_hand: XRController3D   # a desktop reach can use either hand
var _travel: Node
var _car: Node3D
var _recent := PackedFloat32Array()
var _next := 0


func enter(car: Node3D, player: Player) -> void:
	_car = car
	_recent.resize(WEIGHTS.size())
	_recent.fill(car._steer)
	var app := player.get_parent()
	_travel = app.get_meta("town_travel") if app.has_meta("town_travel") else null
	step(car, player)


func _rim_angle(steer: float) -> float:
	_recent[_next] = steer
	_next = (_next + 1) % WEIGHTS.size()
	var total := 0.
	for i in WEIGHTS.size():
		total += _recent[(_next + i) % WEIGHTS.size()] * WEIGHTS[i]
	return -LOCK * total / 24.


func step(car: Node3D, player: Player) -> void:
	if not _car or _car != car:
		return
	var wheel: Turner = car.wheel
	if not wheel or player.get_viewport().use_xr or player.left.get_has_tracking_data() \
			or player.right.get_has_tracking_data() or wheel.hands_on():
		_recent.fill(car._steer)
		for hand in player.hands:
			_release(hand, player)
		return
	# The regular dial pass has already applied the full tracked range.
	# Change only what we show, leaving steering and the road wheels alone.
	wheel.show_at(_rim_angle(car._steer))
	var reaching: bool = _travel and (_travel._reaching or _travel._pick or _travel._poke or _travel._grab or _travel._use)
	for hand in player.hands:
		if hand == reaching_hand or player.pointer.enabled or player.grabber.held(hand) or (hand == player.right and reaching):
			_release(hand, player)
			continue
		if not _grips.has(hand):
			_take(wheel, hand, hand == player.left)
		if _grips.has(hand):
			hand.global_transform = wheel.part.global_transform * _grips[hand]


func leave(car: Node3D, player: Player) -> void:
	if car != _car:
		return
	for hand in player.hands:
		_release(hand, player)
	reaching_hand = null
	_travel = null
	_car = null


func _release(hand: XRController3D, player: Player) -> void:
	if not _grips.erase(hand):
		return
	if not player.grabber.anchor_of(hand):
		Hands.fingers(hand).open()
		Hands.collision_hand(hand).mode = _modes[hand]
	_modes.erase(hand)


func _take(wheel: Turner, hand: XRController3D, left: bool) -> void:
	var fingers := Hands.fingers(hand)
	var seen := Hands.collision_hand(hand)
	if not fingers or not seen:
		return
	# Fit the same round handle as a tracked grip. Roll the palm across
	# the tangent so the thumb and middle finger also reach at their tips.
	var side := -1.0 if left else 1.0
	var place := Basis(Vector3.BACK, -.44 if left else .53)
	var seat := place * Basis(Vector3.RIGHT, .235)
	var frame := Transform3D(seat, place.x * side * (wheel.ring + .0015) + Vector3.FORWARD * .00225)
	var wrist := Basis(Vector3.UP, -side * .30)
	var reach := frame * Transform3D(wrist, wrist * Vector3(side * .018, 0, .021))
	var fit := fingers.fit_handle(frame, wheel.TUBE, -.056, .056, reach)
	fingers.close_round(Callable(), fit)
	# Across the curve the index meets it first and the last finger
	# must bend farther than it would on a straight handle.
	for digit: String in fingers.curl:
		var pad: Vector2 = PADS[digit]
		fingers.curl[digit] = clampf(fingers.curl[digit] + pad.x, pad.y, 1.)
	_grips[hand] = fit
	_modes[hand] = seen.mode
	seen.mode = XRToolsCollisionHand.CollisionHandMode.TELEPORT
