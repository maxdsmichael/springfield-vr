# Behaviour "toy_chest": a toy box whose heavy wooden lid falls shut unless it is pushed right back.
# The lid is a shared hinge and the toys are loose things, all from the spec; this adds only the fall
# and what you hear. (The piano's lid falls the same way: behaviours/piano.gd.)
#
# How it feels: lift the lid by its front edge. Push it back past upright and it tips back to rest open
# against its stop. Let go of it lower, or knock it, and it drops shut, faster and faster, with a wooden thud and a
# rattle of the toys inside: louder the further it fell. It creaks as it starts to open.
#
# The prop needs one part:
#   - "moving toy box lid": the lid, a part with a "hinge" along its back edge.
#
# It does nothing between those moments: it works only while the lid falls.
extends Node3D

const BALANCE := deg_to_rad(86.0)   # let go below this, the lid falls shut; at or past it, it stays open
const FALL := 25.0                  # radians a second, each second: how fast the falling lid speeds up
const STOPPED := deg_to_rad(1.0)    # this near fully open, it rests against its stop

var app: Node
var prop: Node3D
var lid: Hinge
var creaks := 0                     # how many times it has creaked open, fallen and thudded shut: for the room test
var falls := 0
var thuds := 0
var _falling := false
var _back := false                  # falling back against its stop, not shut
var _fall_speed := 0.0
var _slam := 0.0                    # how fast it was falling when it shut, in radians a second


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	set_physics_process(false)
	var part := prop.find_child("moving toy box lid", false, false)
	if part == null:
		push_error("toy_chest %s: no \"moving toy box lid\"" % prop.name)
		return
	lid = part.find_children("*", "Hinge", false, false)[0]
	lid.released.connect(func(_hand): _watch())
	lid.hit.connect(func(_by, _at, _speed): _watch.call_deferred())   # after the knock has moved it
	lid.taken.connect(func(_hand): _falling = false)
	lid.opened.connect(func():
		creaks += 1
		Sounds.play("toy_chest_creak", lid.part.global_position, -6.0, randf_range(0.92, 1.08)))
	lid.shut.connect(_on_shut)


# Is it open and let go? Then it falls: shut from below its balance point, back against its stop from
# past it.
func _watch() -> void:
	if lid.holder == null and not _falling and lid.angle() > lid.shut_within and lid.angle() < lid.high - STOPPED:
		_falling = true
		_fall_speed = 0.0
		_back = lid.angle() >= BALANCE
		if not _back:
			falls += 1
		set_physics_process(true)


func falling() -> bool:
	return _falling


func _physics_process(dt: float) -> void:
	if not _falling:
		set_physics_process(false)
		return
	var a := lid.angle()
	if lid.holder or a <= lid.shut_within:   # taken again, or nearly shut: the hinge pulls it home and latches
		_slam = _fall_speed
		_falling = false
		return
	if _back and a >= lid.high - STOPPED:    # resting against its stop: it stays open
		_falling = false
		lid.body.angular_velocity = Vector3.ZERO
		return
	if _back != (a >= BALANCE):              # knocked over its balance point: it falls the other way
		_back = not _back
		_fall_speed = 0.0
		if not _back:
			falls += 1
	_fall_speed += FALL * maxf(absf(cos(a)), 0.2) * dt   # gravity pulls hardest on a lid lying flat
	lid.body.sleeping = false
	lid.body.angular_velocity = lid._axis * (_fall_speed if _back else -_fall_speed)


func _on_shut() -> void:
	thuds += 1
	var loud := linear_to_db(clampf(_slam / 5.0, 0.25, 1.0))
	_slam = 0.0
	Sounds.play("toy_chest_thud", lid.part.global_position, loud, randf_range(0.95, 1.05))


func tidy() -> void:
	_falling = false
	_slam = 0.0
	if lid:
		lid.set_angle(0.0)
