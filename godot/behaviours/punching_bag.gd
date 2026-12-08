# Behaviour "punching_bag": the rumpus room's punching bag, which thumps when it is hit.
#
# How it feels: punch it, slap it or throw something at it, and it swings on its rope (the spec's
# "swings": "down") with a dull thump, louder the harder it was hit. It is heavy: a hard punch knocks it
# out about 20 degrees and your fist sinks into it, a thrown block barely moves it, and it swings back and
# forth for a few seconds before it settles. Take hold of it and you can pull it aside; let go and it
# swings back.
#
# The swinging itself is the shared part (godot/lib/interact/swinging.gd). This adds the thump and makes
# the bag heavy. It costs nothing while it hangs still: the thump comes from the physics telling it
# something touched it, not from watching it every frame, as the dining room's chandelier does.
extends Node3D

const MASS := 6.0        # kilograms. A real heavy bag is 20 to 40, but then a hand could hardly move it
const SETTLES := 1.5     # how quickly it comes to rest: lower than a lamp's (3), so it swings on a while
const QUIET_FOR := 0.25  # seconds between two thumps, so a hand resting on it doesn't drum
const TOP_TURN := 1.0    # radians a second: the fastest a punch sets it swinging (about 20 degrees out)
const SINKS := 0.3       # seconds a fist passes into it after a punch, so it doesn't shove it on
const CLEAR := 0.06      # metres: then it waits until the hand is this far out of it, so it never starts inside

var app: Node
var prop: Node3D
var thumps := 0          # how many times it has thumped: for the room test
var _swinging: Swinging
var _next := 0.0


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	_swinging = prop.get_meta("swinging") if prop.has_meta("swinging") else null
	if _swinging == null:
		push_error("punching_bag %s: it doesn't swing (\"swings\": \"down\" in the spec)" % prop.name)
		return
	var body := _swinging.body
	body.mass = MASS
	body.angular_damp = SETTLES
	_swinging.hit.connect(func(_by: Node3D, at: Vector3, speed: float): thump(at, speed))
	body.contact_monitor = true   # a fist or a palm: the physics says so once, when it starts touching
	body.max_contacts_reported = 2
	body.body_entered.connect(func(other: Node):
		if other is CollisionObject3D and other.collision_layer & (Layers.HANDS | Layers.ITEMS):   # not a wall it swings into
			_thump_soon(other))


# A hand's body is told before the bag has moved: wait a frame, then thump as hard as the bag now swings.
# A hand pushes it as hard as it moves, whatever the bag weighs, so a punch would send it flying up to
# the ceiling. So a punch gives it one knock, no more than a heavy bag takes, and the fist then sinks into
# it for a moment (it passes through, as hands pass through loose things) instead of shoving it on.
# A hand holding it is left alone: that is the swinging part's.
func _thump_soon(other: Node) -> void:
	await get_tree().physics_frame
	var body := _swinging.body
	var at: Vector3 = (other as Node3D).global_position if other is Node3D else body.global_position
	var arm := at - _swinging._pivot
	thump(at, maxf(1.0, body.angular_velocity.cross(arm).length()))
	var hand := other as PhysicsBody3D
	if hand == null or hand.collision_layer & Layers.HANDS == 0 or _swinging.holder != null:
		return
	body.angular_velocity = body.angular_velocity.limit_length(TOP_TURN)
	body.add_collision_exception_with(hand)
	hand.add_collision_exception_with(body)
	await get_tree().create_timer(SINKS).timeout
	while is_instance_valid(hand) and _swinging.reach(hand.global_position) < CLEAR:   # still in it: wait till it's out
		await get_tree().physics_frame
	if is_instance_valid(hand) and _swinging.holder != hand.get_parent():   # a hand that took hold meanwhile: the swinging part's now
		body.remove_collision_exception_with(hand)
		hand.remove_collision_exception_with(body)


# A thump from where it was hit. `speed` is in metres a second: 1 is a pat, 6 a good punch.
func thump(at: Vector3, speed: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _next:
		return
	_next = now + QUIET_FOR
	thumps += 1
	Sounds.play("punching_bag_thump", at, linear_to_db(clampf(speed / 5.0, 0.2, 1.0)), randf_range(0.92, 1.06))
