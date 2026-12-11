# A door in a doorway: a Hinge with what a room's door needs on top. A room spec switches one on with
# "door" on an opening (docs/room-spec.md, "Doors"); the build makes the leaf, its frame, a round knob
# on each face and, if asked, a thumb-turn lock on this room's side. House adds the Door.
#
# How it feels: take it by either knob, or by its free edge while it stands open, and swing it. It
# hangs on the same physics joint as every hinge, so thrown things and elbows swing it too. Nearly
# shut it pulls itself closed and latches with a click; swung fast it creaks. Shut, it stops the body
# like a wall; open, the body pushes it aside. Turn the thumb-turn and a shut door stays shut: the
# knob rattles in the hand and nothing moves.
#
# Rap on it with your knuckles, or with something in your hand, and it knocks: louder the harder you
# rap, with a tick in the hand. A knock never moves a latched door, and reaching for a knob is no knock.
#
# Taken by a knob, the hand you see goes onto the knob, where your real hand is, not where the face of
# the door stopped it. Pulled toward where you stand, it stops at you: it never shoves you.
class_name Door
extends Hinge

signal knocked(how_hard: float)   # rapped by a hand or by something held or thrown: 0 (a tap) to 1

const KNOB := 0.028         # metres: the radius of a knob's ball. A hand that close is on it
const EDGE := 0.05          # metres: the strip along the free edge a hand can take an open door by
const CREAK_SPEED := 1.2    # radians a second: a door swinging faster than this creaks...
const QUIET_SPEED := 0.4    # ...once, until it has slowed below this
const SNEAK_LOW := 0.18     # radians a second: moved slowly between this and SNEAK_HIGH, the hinge groans softly
const SNEAK_HIGH := 0.75
const SLAM_SPEED := 3.2     # radians a second: arriving at the frame this fast slams instead of merely latching
const KNOB_GRIP := 0.15     # metres: a hand whose grip is this near a knob as it takes the door goes onto the knob
const TALL := 2.0           # metres: how tall you count as, holding a door. A door wholly above or below that is on another floor
const KNOCK_SPEED := 0.6    # metres a second into its face: a hand slower than this touches it, it doesn't rap
const KNOCK_HARD := 3.0     # and this fast is as loud as a knock gets
const KNOCK_GAP := 0.12     # seconds: the least between two knocks, so one rap of a whole hand is one knock
const KNUCKLES_OFF := 0.03  # metres: how far the middle of a hand's ball is from the face when the knuckles meet it

var start := 0.0            # radians: how far open it stands at the start, and after tidying
var entrance := false       # the way into the house (the front door, "entrance" in its spec): the player opens it
                            # himself, so a setting that swings every door open leaves this one shut
var knobs: Array[Node3D] = []   # the round knobs on its faces, which ride on the leaf
var lock: Knob              # the thumb-turn on this room's side, or null
var knocker: DoorKnocker    # the swinging brass eagle knocker ring on the front door, or null
var _edge := AABB()         # the free edge, in the leaf's own frame
var _creaks := true
var _sneak_travel := 0.0    # radians crept slowly since the last soft groan
var _last_hand: XRController3D
var _you: XRToolsPlayerBody # the walking body of the person holding it, once found (Player.body)
var _you_side := 0.0        # which face of the door you are on: +1 or -1, 0 if not in its swing
var _raps := {}             # a hand's ball -> [how far out of the face it was, the physics step it was seen, the side it raps from, whether it is in the door] (feel)
var _raps_step := -1        # the physics step the hands were last looked at for a knock
var _knocked_at := -1.0     # seconds: when it last knocked


# After build(): `open_degrees` is how far open it starts. The knobs are the leaf's children marked
# "handle" by the build, and the lock is the one with a Knob on it.
func setup(open_degrees: float) -> void:
	body.collision_layer |= Layers.DOORS
	start = deg_to_rad(open_degrees)
	var box := (part as MeshInstance3D).mesh.get_aabb()
	var hinge_at := part.global_transform.affine_inverse() * _pivot   # still shut: the leaf's frame
	var wide := 0 if box.size.x > box.size.z else 2   # the leaf is wide one way and thin the other
	var far_end := box.end[wide] if absf(box.end[wide] - hinge_at[wide]) > absf(box.position[wide] - hinge_at[wide]) else box.position[wide]
	_edge = box
	_edge.position[wide] = far_end - EDGE if far_end == box.end[wide] else far_end
	_edge.size[wide] = EDGE
	for child in part.get_children():
		if House.extras(child).get("handle", false):
			knobs.append(child)
	shut.connect(_on_door_shut)
	hit.connect(func(by: Node3D, at: Vector3, speed: float):   # something held or thrown struck it
		var thing := Holdable.of(by) as Carried
		_knock(at, speed, thing.holder if thing else null, Matter.surface(by)))
	_find_lock.call_deferred()   # the lock's own Knob is added after this, with the rest of the room
	if start != 0.0:
		set_angle(start)


func _find_lock() -> void:
	for child in part.get_children():
		for k in child.get_children():
			if k is Knob and lock == null:
				lock = k
				lock.priority = 1   # right by the knob: a hand on the thumb-turn takes the thumb-turn
				lock.turned.connect(func(_steps: int):
					if lock.angle == lock.low or lock.angle == lock.high:   # the bolt goes home
						Sounds.play("knob_chunk", lock.part.global_position, -6.0))
			elif k is DoorKnocker and knocker == null:
				knocker = k
				knocker.door = self


# A hand is near (Player says so each physics step, for each hand): besides waking the hinge, the door
# looks for a rap. Your real hand goes on through a shut door while the hand you see stops at it, so a
# rap is a ball of your real hand (Hands.add_pusher) coming onto the face fast, from in front of it.
# That ball is then in the door, or through it: drawing it back out is no second knock, and it can rap
# again only once it is back out on the side it came from. A ball that arrives without having been seen
# coming (it jumped: a snap turn, a hand found again), or that goes round the edge of an open door,
# knocks nothing. A ball where a grab would take the door (by a knob, or the edge of an open door) is a
# hand reaching for it, not knocking.
func feel() -> void:
	super()
	var step := Engine.get_physics_frames()
	if step == _raps_step:
		return
	_raps_step = step
	var a := angle()
	var face := _box.size[_thin] * 0.5 + KNUCKLES_OFF
	for ball: Node3D in get_tree().get_nodes_in_group(Hands.PUSHERS):
		var p := _real(ball)
		var out := _out_of_face(p, a)
		var was: Array = _raps.get(ball, [])
		var side := 0.0      # the side it raps from: +1 or -1 along the face, 0 while that is not known
		var inside := false  # it has come onto the face from that side, and is not yet back out
		if not was.is_empty() and step - was[1] <= 2 and absf(out - was[0]) <= JUMP:
			side = was[2]
			inside = was[3]
		if side == 0.0:
			if absf(out) >= face:
				side = signf(out)
		elif inside:
			if out * side >= face:
				inside = false
			elif _past_edge(p) > Hands.PUSH:   # it left round the leaf's edge, not back out of its face
				side = 0.0
				inside = false
		elif out * side < face:
			inside = true
			var c := ball.get_parent().get_parent() as XRController3D
			var speed: float = (was[0] - out) * side * Engine.physics_ticks_per_second
			if c != holder and speed >= KNOCK_SPEED and _past_edge(p) == 0.0 and reach(p) > KNOB_GRIP:
				_knock(p - (Basis(_axis, a) * _face) * out, speed, c, "", -6.0)
		_raps[ball] = [out, step, side, inside]


# One knock: louder and sharper in the hand the harder it was rapped.
func _knock(at: Vector3, speed: float, hand: XRController3D, striker := "", gain_db := 0.0) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _knocked_at < KNOCK_GAP:
		return
	_knocked_at = now
	var hard := clampf((speed - KNOCK_SPEED) / (KNOCK_HARD - KNOCK_SPEED), 0.0, 1.0)
	Sounds.play(Matter.contact_cue(Matter.surface(body), striker), at, lerpf(-14.0, 0.0, hard) + gain_db, randf_range(0.96, 1.05))
	Haptics.tick(hand, lerpf(0.25, 0.85, hard), 150.0)
	knocked.emit(hard)


# Turned more than halfway, the lock holds a shut door shut.
func locked() -> bool:
	return lock != null and lock.angle > (lock.low + lock.high) * 0.5


# A hand takes it by a knob, or by its free edge while it is unlatched.
func reach(point: Vector3) -> float:
	var nearest := INF
	if not body.freeze:
		var local := part.global_transform.affine_inverse() * point
		nearest = local.distance_to(local.clamp(_edge.position, _edge.end))
	for k in knobs:
		nearest = minf(nearest, maxf(0.0, point.distance_to(k.global_position) - KNOB))
	return nearest


# Taken near a knob, the hand you see sits on it: its grip (Hands.GRIP) on the knob's ball. Reaching
# for a shut door, the hand you see stops where its fingers meet the face, short of the knob.
func grip_at(hand: Transform3D) -> Transform3D:
	var grip := hand * Hands.GRIP
	var nearest: Node3D = null
	for k in knobs:
		if nearest == null or k.global_position.distance_to(grip) < nearest.global_position.distance_to(grip):
			nearest = k
	if nearest == null or nearest.global_position.distance_to(grip) > KNOB_GRIP:
		return hand
	return hand.translated(nearest.global_position - grip)


# Held, it stops at the body of whoever holds it rather than shoving them: XR Tools would move the
# body out of the door's way, and your view with it. You are treated as a post as wide as your body,
# standing where you stand, at the height of the door's middle. A body on another floor (a door held
# from up or down the stairs, or a test's fake hand far from the body) is not in the way.
func _held_limit(want: float, a: float) -> float:
	if _you == null and holder.get_parent() is Player:
		_you = (holder.get_parent() as Player).body
	if _you == null:
		return want
	var leaf := body.global_transform * _box
	var feet := _you.global_position.y
	if leaf.position.y > feet + TALL or leaf.end.y < feet:
		_you_side = 0.0
		return want
	var mid := body.global_transform * _box.get_center()
	var p := Vector3(_you.global_position.x, mid.y, _you.global_position.z)
	var gap := _box.size[_thin] * 0.5 + _you.player_radius + 0.03
	if not _over_leaf(p, _you.player_radius):
		_you_side = 0.0
		return want
	var now := _out_of_face(p, a)
	if absf(now) >= gap:
		_you_side = signf(now)
	if _you_side == 0.0:
		return want
	var then := _out_of_face(p, want)
	if _you_side * then >= gap or _you_side * then >= _you_side * now:   # clear of you there, or no nearer
		return want
	var stop := _angle_for(p, _you_side * gap, a)
	if is_nan(stop) or (stop - a) * (want - a) <= 0.0:
		return a
	return stop if absf(stop - a) < absf(want - a) else want


func _reach_box() -> AABB:   # the leaf and its knobs, which ride on it (Holdable.far_from)
	var box := super()
	for k in knobs:
		var at := part.global_transform.affine_inverse() * k.global_position
		box = box.merge(AABB(at - Vector3.ONE * KNOB, Vector3.ONE * KNOB * 2.0))
	return box


func _on_taken(c: XRController3D) -> void:
	_last_hand = c
	if locked() and body.freeze:   # locked shut: the knob rattles and the door stays
		let_pass(c, body)
		set_physics_process(true)
		Haptics.thud(c, 0.65)
		Sounds.play("door_rattle", _middle())
		return
	var was_latched := body.freeze
	super(c)
	if was_latched:   # the spindle turns and the latch bolt draws out of the strike plate
		Haptics.clack(c, 0.38)
		Sounds.play("door_unlatch", _middle(), -5.0, randf_range(0.96, 1.05))


func _on_door_shut() -> void:
	var v := closing_speed
	closing_speed = 0.0
	_sneak_travel = 0.0
	if v >= SLAM_SPEED:
		var loud := lerpf(0.0, 2.5, clampf((v - SLAM_SPEED) / 4.0, 0.0, 1.0))
		Sounds.play("door_slam", _middle(), loud, randf_range(0.95, 1.04))
		if _last_hand and is_instance_valid(_last_hand) and _last_hand.global_position.distance_to(_middle()) < 0.8:
			Haptics.thud(_last_hand, 0.9)
	else:
		# Eased gently shut, the latch clicks softly; swung firmly, the wood meets the stop with full weight.
		var share := clampf((v - 0.8) / (SLAM_SPEED - 0.8), 0.0, 1.0)
		Sounds.play("door_latch", _middle(), lerpf(-8.0, 0.5, share), lerpf(1.04, 0.96, share))


func _physics_process(dt: float) -> void:
	if holder and body.freeze and not locked():   # unlocked by the other hand while this one holds the knob
		super._on_taken(holder)
		Haptics.clack(holder, 0.38)
		Sounds.play("door_unlatch", _middle(), -5.0)
	super(dt)
	if body == null or body.freeze or body.sleeping:
		return
	var speed := absf(body.angular_velocity.dot(_axis))
	if _creaks and speed > CREAK_SPEED:
		_creaks = false
		_sneak_travel = 0.0
		var share := clampf((speed - CREAK_SPEED) / 3.5, 0.0, 1.0)
		Sounds.play("door_creak", _middle(), lerpf(-6.5, -2.0, share), lerpf(0.92, 1.12, share))
	elif speed >= SNEAK_LOW and speed <= SNEAK_HIGH:
		_sneak_travel += speed * dt
		if _sneak_travel > deg_to_rad(14.0):   # a slow, sneaky push elicits a quiet low hinge groan
			_sneak_travel = 0.0
			Sounds.play("door_creak", _middle(), -11.0, randf_range(0.74, 0.83))
	elif speed < QUIET_SPEED:
		_creaks = true


func tidy() -> void:
	set_angle(start)
	if lock:
		lock.turn_to(lock.low)


func _middle() -> Vector3:
	return part.global_transform * (part as MeshInstance3D).mesh.get_aabb().get_center()
