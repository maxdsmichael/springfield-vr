# Behaviour "toilet": lift the lid and the seat, press the handle and it flushes. The water in the bowl
# swirls round and sinks away with a rush, then the bowl fills again with a hiss. Written for every
# toilet in the house: the half bath has the first, and the two bathrooms upstairs use it too.
#
# The prop needs these parts, in its room spec (rooms/half-bath/spec.json has one; its sheet explains it):
#   "moving toilet lid"     a "hinge" along the back of the bowl: the lid
#   "moving toilet seat"    a "hinge" along the back of the bowl, just under the lid's: the seat (a "ring")
#   "moving toilet handle"  a "button" pushed down, with a long "travel": the flush lever on the tank
#   "moving toilet water"   a flat "round" with a "mark", lying in the bowl: the water. The mark shows the swirl
# The lid and seat swing by themselves, as every hinge does. This only adds what a toilet does besides:
# the seat lies under the lid, the lid comes down only onto a lowered seat, they clack shut, and the flush.
extends Node3D

const SWIRL := 2.2     # seconds the water swirls and sinks away
const REFILL := 3.5    # seconds the bowl takes to fill again
const SINKS := 0.05    # metres the water sinks as it drains
const NARROWS := 0.55  # how small it gets at the bottom, as a share of its size
const FASTEST := 16.0  # radians a second: how fast it swirls just before it is gone
const UNDER := deg_to_rad(60.0)   # the lid must be lifted this far before a hand can get at the seat
const DOWN := deg_to_rad(10.0)    # the seat must be this near the bowl before the lid comes down onto it

var lid: Hinge
var seat: Hinge
var handle: PushButton
var water: MeshInstance3D
var flushes := 0               # how many times it has been flushed: for the room's test
var _rest: Transform3D         # the water as the room was built
var _t := -1.0                 # seconds into a flush, or -1 when there isn't one
var _turn := 0.0               # how far the water has swirled round


func setup(prop: Node3D, _main: Node) -> void:
	lid = _hinge(prop, "moving toilet lid")
	seat = _hinge(prop, "moving toilet seat")
	handle = PushButton.on(prop.find_child("moving toilet handle", true, false))
	water = prop.find_child("moving toilet water", true, false) as MeshInstance3D
	_rest = water.transform
	for body in water.find_children("*", "StaticBody3D", false, false):   # a hand goes into water: it isn't solid
		body.queue_free()
	seat.allowed = func(_hand: XRController3D) -> bool: return lid.angle() > UNDER
	lid.allowed = func(_hand: XRController3D) -> bool: return seat.angle() < DOWN or lid.angle() < seat.angle()
	lid.shut.connect(func(): Sounds.play("toilet_clack", lid.part.global_position))
	seat.shut.connect(func(): Sounds.play("toilet_clack", seat.part.global_position, -4.0, 1.15))
	handle.pressed.connect(func(_hand): flush())
	set_process(false)


func _hinge(prop: Node3D, part_name: String) -> Hinge:
	return prop.find_child(part_name, true, false).find_children("*", "Hinge", false, false)[0]


# The handle goes down: whoosh. Pressing it again mid-flush does nothing, as with a real cistern.
func flush() -> void:
	if _t >= 0.0:
		return
	flushes += 1
	_t = 0.0
	Sounds.play("toilet_flush", water.global_position)
	set_process(true)


func flushing() -> bool:
	return _t >= 0.0


# Only while it flushes: the water turns faster and faster as it sinks and shrinks, then rises again,
# slowing to a stop.
func _process(dt: float) -> void:
	var was := _t
	_t += dt
	var low := 0.0   # 0 full, 1 drained
	var speed := 0.0
	if _t < SWIRL:
		low = _t / SWIRL
		speed = lerpf(4.0, FASTEST, low)
	else:
		if was < SWIRL:
			Sounds.play("toilet_refill", water.global_position)
		var back := minf((_t - SWIRL) / REFILL, 1.0)
		low = 1.0 - smoothstep(0.0, 1.0, back)
		speed = FASTEST * 0.5 * (1.0 - back)
	_turn = wrapf(_turn + speed * dt, 0.0, TAU)
	var size := lerpf(1.0, NARROWS, low)
	water.transform = Transform3D(_rest.basis * Basis(Vector3.UP, _turn).scaled(Vector3(size, 1.0, size)), _rest.origin + Vector3.DOWN * SINKS * low)
	if _t >= SWIRL + REFILL:
		_still()


func _still() -> void:
	_t = -1.0
	water.transform = _rest
	set_process(false)


# "Tidy the room": the bowl is full and still. The lid and seat close by themselves (every hinge does).
func tidy() -> void:
	_still()
