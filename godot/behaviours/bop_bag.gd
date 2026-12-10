# Behaviour "bop_bag": floor-standing self-righting roly-poly clown bop-bag or spring-pole reflex ball!
#
# Pairs with `"swings": "up"` either on the prop itself (`clown_bop_bag`) or on its swinging upper part
# (`moving reflex ball` split off `reflex_bag`'s weighted floor disc):
# - Punch it, slap it, pull it back and release, or throw a block/can at it: `Swinging` tilts it down on
#   its floor pivot and "negative gravity" pulls it right back upright in a lively wobble!
# - Automatically tunes weight, damping, top angular kick and SFX (`bop_hit` hollow vinyl + squeaker vs
#   `reflex_hit` snappy spring-pole speed-ball twang) from the prop's name, and costs zero frame budget
#   while standing still.
extends Node3D

const QUIET_FOR := 0.18
const SINKS := 0.22
const CLEAR := 0.055

var app: Node
var prop: Node3D
var hits := 0
var is_reflex := false

var _swinging: Swinging
var _next_sound := 0.0


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	is_reflex = "reflex" in String(prop.name).to_lower()
	_swinging = _find_swinging(prop)
	if _swinging == null:
		push_error("bop_bag %s: needs \"swings\": \"up\" on the prop or a moving part" % prop.name)
		return

	var body := _swinging.body
	body.mass = 0.90 if is_reflex else 2.60
	body.angular_damp = 3.20 if is_reflex else 1.85
	body.gravity_scale = -2.80 if is_reflex else -1.85

	_swinging.hit.connect(func(_by: Node3D, at: Vector3, speed: float): smack(at, speed, null))
	body.contact_monitor = true
	body.max_contacts_reported = 2
	body.body_entered.connect(func(other: Node):
		if other is CollisionObject3D and other.collision_layer & (Layers.HANDS | Layers.ITEMS):
			_smack_soon(other))


static func _find_swinging(root: Node3D) -> Swinging:
	if root == null:
		return null
	if root.has_meta("swinging") and root.get_meta("swinging") is Swinging:
		return root.get_meta("swinging") as Swinging
	for ch in root.find_children("*", "Node3D", true, false):
		if ch.has_meta("swinging") and ch.get_meta("swinging") is Swinging:
			return ch.get_meta("swinging") as Swinging
	return null


func _smack_soon(other: Node) -> void:
	await get_tree().physics_frame
	if _swinging == null or not is_instance_valid(_swinging.body):
		return
	var body := _swinging.body
	var at: Vector3 = (other as Node3D).global_position if other is Node3D else body.global_position
	var arm := at - _swinging._pivot
	var speed := maxf(1.1, body.angular_velocity.cross(arm).length())
	var hand_body := other as PhysicsBody3D
	var xr_hand: XRController3D = null
	if hand_body != null and (hand_body.collision_layer & Layers.HANDS) != 0 and hand_body.get_parent() is XRController3D:
		xr_hand = hand_body.get_parent() as XRController3D
	smack(at, speed, xr_hand)

	if hand_body == null or (hand_body.collision_layer & Layers.HANDS) == 0 or _swinging.holder != null:
		return
	var top_turn := 7.2 if is_reflex else 3.4
	body.angular_velocity = body.angular_velocity.limit_length(top_turn)
	body.add_collision_exception_with(hand_body)
	hand_body.add_collision_exception_with(body)
	await get_tree().create_timer(SINKS).timeout
	while is_instance_valid(hand_body) and is_instance_valid(body) and _swinging.reach(hand_body.global_position) < CLEAR:
		await get_tree().physics_frame
	if is_instance_valid(hand_body) and is_instance_valid(body) and _swinging.holder != hand_body.get_parent():
		body.remove_collision_exception_with(hand_body)
		hand_body.remove_collision_exception_with(body)


func smack(at: Vector3, speed: float, xr_hand: XRController3D = null) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _next_sound:
		return
	_next_sound = now + QUIET_FOR
	hits += 1
	var cue := "reflex_hit" if is_reflex else "bop_hit"
	var vol := linear_to_db(clampf(speed / 4.2, 0.25, 1.0))
	Sounds.play(cue, at, vol, randf_range(0.94, 1.07))
	if xr_hand != null:
		Haptics.pulse(xr_hand, clampf(speed / 5.0, 0.28, 0.85), 0.038, 135.0 if is_reflex else 96.0)


func tidy() -> void:
	if _swinging != null:
		_swinging.tidy()
