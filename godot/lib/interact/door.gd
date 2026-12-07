# A door in a doorway: a Hinge with what a room's door needs on top. A room spec switches one on with
# "door" on an opening (docs/room-spec.md, "Doors"); the build makes the leaf, its frame, a round knob
# on each face and, if asked, a thumb-turn lock on this room's side. House adds the Door.
#
# How it feels: take it by either knob, or by its free edge while it stands open, and swing it. It
# hangs on the same physics joint as every hinge, so thrown things and elbows swing it too. Nearly
# shut it pulls itself closed and latches with a click; swung fast it creaks. Shut, it stops the body
# like a wall; open, the body pushes it aside. Turn the thumb-turn and a shut door stays shut: the
# knob rattles in the hand and nothing moves.
class_name Door
extends Hinge

const KNOB := 0.028         # metres: the radius of a knob's ball. A hand that close is on it
const EDGE := 0.05          # metres: the strip along the free edge a hand can take an open door by
const CREAK_SPEED := 1.2    # radians a second: a door swinging faster than this creaks...
const QUIET_SPEED := 0.4    # ...once, until it has slowed below this

var start := 0.0            # radians: how far open it stands at the start, and after tidying
var knobs: Array[Node3D] = []   # the round knobs on its faces, which ride on the leaf
var lock: Knob              # the thumb-turn on this room's side, or null
var _edge := AABB()         # the free edge, in the leaf's own frame
var _creaks := true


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
	shut.connect(func(): Sounds.play("door_latch", _middle()))
	_find_lock.call_deferred()   # the lock's own Knob is added after this, with the rest of the room
	if start != 0.0:
		set_angle(start)


func _find_lock() -> void:
	for child in part.get_children():
		for k in child.get_children():
			if k is Knob:
				lock = k
				lock.priority = 1   # right by the knob: a hand on the thumb-turn takes the thumb-turn
				lock.turned.connect(func(_steps: int):
					if lock.angle == lock.low or lock.angle == lock.high:   # the bolt goes home
						Sounds.play("knob_chunk", lock.part.global_position, -6.0))
				return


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


func _reach_box() -> AABB:   # the leaf and its knobs, which ride on it (Holdable.far_from)
	var box := super()
	for k in knobs:
		var at := part.global_transform.affine_inverse() * k.global_position
		box = box.merge(AABB(at - Vector3.ONE * KNOB, Vector3.ONE * KNOB * 2.0))
	return box


func _on_taken(c: XRController3D) -> void:
	if locked() and body.freeze:   # locked shut: the knob rattles and the door stays
		let_pass(c, body)
		set_physics_process(true)
		Hands.buzz(c, 0.5, 0.05)
		Sounds.play("door_rattle", _middle())
		return
	super(c)


func _physics_process(dt: float) -> void:
	if holder and body.freeze and not locked():   # unlocked by the other hand while this one holds the knob
		super._on_taken(holder)
	super(dt)
	if body == null or body.freeze or body.sleeping:
		return
	var speed := absf(body.angular_velocity.dot(_axis))
	if _creaks and speed > CREAK_SPEED:
		_creaks = false
		Sounds.play("door_creak", _middle(), -4.0)
	elif speed < QUIET_SPEED:
		_creaks = true


func tidy() -> void:
	set_angle(start)
	if lock:
		lock.turn_to(lock.low)


func _middle() -> Vector3:
	return part.global_transform * (part as MeshInstance3D).mesh.get_aabb().get_center()
