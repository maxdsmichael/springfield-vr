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
const FUNNEL := 0.11   # metres: how deep the whirlpool goes at its lowest
const SINKS := 0.06    # metres the middle of the water goes down the whirlpool
const FASTEST := 16.0  # radians a second: how fast it swirls just before it is gone
const UNDER := deg_to_rad(60.0)   # the lid must be lifted this far before a hand can get at the seat
const DOWN := deg_to_rad(10.0)    # the seat must be this near the bowl before the lid comes down onto it
const GAP := deg_to_rad(3.0)      # a lifted seat stops this short of the lid above it

var lid: Hinge
var seat: Hinge
var handle: PushButton
var water: MeshInstance3D
var whirl: MeshInstance3D      # the whirlpool: a funnel of water, drawn here, seen only while it flushes
var flushes := 0               # how many times it has been flushed: for the room's test
var _rest: Transform3D         # the water as the room was built
var _t := -1.0                 # seconds into a flush, or -1 when there isn't one
var _turn := 0.0               # how far the water has swirled round
var _seat_top := 0.0           # how far the seat opens, as the spec says
var _round := 1.0              # the water's narrow way over its long way: swirling, it is drawn round


func setup(prop: Node3D, _main: Node) -> void:
	lid = _hinge(prop, "moving toilet lid")
	seat = _hinge(prop, "moving toilet seat")
	handle = PushButton.on(prop.find_child("moving toilet handle", true, false))
	water = prop.find_child("moving toilet water", true, false) as MeshInstance3D
	_rest = water.transform
	for body in water.find_children("*", "StaticBody3D", false, false):   # a hand goes into water: it isn't solid
		body.queue_free()
	seat.allowed = func(_hand: XRController3D) -> bool: return lid.angle() > UNDER
	# A seat lifted under a lid that is only part way up stops just under it, not through it. Only
	# while a hand holds the seat is this watched (the hand may push the lid up ahead of it).
	_seat_top = seat.high
	seat.taken.connect(func(_hand):
		_under_lid()
		set_physics_process(true))
	_build_whirl()
	lid.allowed = func(_hand: XRController3D) -> bool: return seat.angle() < DOWN or lid.angle() < seat.angle()
	lid.shut.connect(func(): Sounds.play("toilet_clack", lid.part.global_position))
	seat.shut.connect(func(): Sounds.play("toilet_clack", seat.part.global_position, -4.0, 1.15))
	handle.pressed.connect(func(_hand): flush())
	set_process(false)
	set_physics_process(false)


# The funnel the water goes down: as wide as the water at the top, coming to a point below it, and the
# water's own colour. Hidden until a flush.
func _build_whirl() -> void:
	var size := (water.global_transform * water.mesh.get_aabb()).size
	_round = minf(size.x, size.z) / maxf(size.x, size.z)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.5
	cone.bottom_radius = 0.0
	cone.height = 1.0
	cone.radial_segments = 20
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	whirl = MeshInstance3D.new()
	whirl.name = "toilet whirlpool"
	whirl.set_meta("no_ink", true)
	whirl.mesh = cone
	var paint := StandardMaterial3D.new()
	var wet := water.get_active_material(0)
	paint.albedo_color = (wet.albedo_color if wet is BaseMaterial3D else Color(0.36, 0.72, 0.91)).darkened(0.12)
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	whirl.material_override = paint
	whirl.visible = false
	water.get_parent().add_child(whirl)


# The seat goes no higher than just under the lid.
func _under_lid() -> void:
	seat.high = clampf(lid.angle() - GAP, 0.0, _seat_top)


func _physics_process(_dt: float) -> void:
	_under_lid()
	if seat.holder == null:
		set_physics_process(false)


func _hinge(prop: Node3D, part_name: String) -> Hinge:
	return prop.find_child(part_name, true, false).find_children("*", "Hinge", false, false)[0]


# The handle goes down: whoosh. Pressing it again mid-flush does nothing, as with a real cistern.
func flush() -> void:
	if _t >= 0.0:
		return
	flushes += 1
	_t = 0.0
	whirl.visible = true
	Sounds.play("toilet_flush", water.global_position)
	set_process(true)


func flushing() -> bool:
	return _t >= 0.0


# Only while it flushes: a whirlpool opens in the water and deepens, the water turning faster and faster
# as its middle goes down it; then the bowl fills again, slowing to a stop. The water's top is drawn as
# the round surface at the whirlpool's throat, which is where its mark shows the swirl.
func _process(dt: float) -> void:
	var was := _t
	_t += dt
	var low := 0.0   # 0 full, 1 drained
	var speed := 0.0
	if _t < SWIRL:
		low = _t / SWIRL
		speed = lerpf(1.0, FASTEST, low)
	else:
		if was < SWIRL:
			Sounds.play("toilet_refill", water.global_position)
		var back := minf((_t - SWIRL) / REFILL, 1.0)
		low = 1.0 - smoothstep(0.0, 1.0, back)
		speed = FASTEST * 0.5 * (1.0 - back)
	_turn = wrapf(_turn + speed * dt, 0.0, TAU)
	var dip := SINKS * low                                           # how far down the whirlpool the water's top is
	var deep := dip + (FUNNEL - SINKS) * minf(low / 0.3, 1.0)        # the whirlpool opens quickly, and deepens as it drains
	var wide := 1.0 - dip / deep if deep > 0.0 else 1.0              # the funnel's width that far down, as a share
	var oval := lerpf(1.0, _round, smoothstep(0.0, 0.15, low))       # an oval turning in an oval bowl would go through it: round it first
	var squash := _long_way(oval) * wide
	squash.y = 1.0
	water.transform = Transform3D(_rest.basis * Basis(Vector3.UP, _turn) * Basis.from_scale(squash), _rest.origin + Vector3.DOWN * dip)
	whirl.visible = deep > 0.002
	var top := (water.get_parent() as Node3D).global_transform * _rest
	var size := top * water.mesh.get_aabb()
	whirl.global_transform = Transform3D(Basis.from_scale(Vector3(size.size.x, deep, size.size.z)), size.get_center() + Vector3.DOWN * deep / 2.0)
	if _t >= SWIRL + REFILL:
		_still()


# The scale that makes the water as wide as its narrow way along its long one (both, when 1).
func _long_way(oval: float) -> Vector3:
	var box := water.mesh.get_aabb().size
	return Vector3(oval if box.x > box.z else 1.0, 0.0, oval if box.z > box.x else 1.0)


func _still() -> void:
	_t = -1.0
	water.transform = _rest
	whirl.visible = false
	set_process(false)


# "Tidy the room": the bowl is full and still. The lid and seat close by themselves (every hinge does).
func tidy() -> void:
	_still()
