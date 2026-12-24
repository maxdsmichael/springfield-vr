# A part that turns about a line as a hand goes round it: a steering wheel, a gear lever, a stalk, a window
# crank, a sun visor. It is no body, and it works only while a hand holds it. The hand's way round is measured
# as what the part sits on sees it: a car that takes a bend with both of them turns nothing. Nor does a road
# that tips the car you sit in: your view stays level, so a hand that is still beside you moves in the cabin,
# and that is not the hand's doing.
#
# A steering wheel (make_wheel) takes two hands and goes as far round as they do on the mean, hand over hand
# if you like. At its stop the hands slide on along the rim, so the way back answers at once. It holds while you
# squeeze, and only by the grip: the triggers are pedals. A tap rests the hand on it until the next click, and
# a resting hand that has gone to another handle of the cabin lets go by itself.
#
# Set `axis` and add it to its part while the part stands at 0. Whoever turns the part without a hand (a
# stick, a car on its way home) calls show_at.
extends Holdable

signal moved(angle: float)      # while a hand turns it
signal settled(stop: int)       # let go, on this one of its `stops`

const RESTING := true           # a tap may rest a hand on a wheel. False: hold it while you squeeze
const SLIP := 0.30              # metres: your real hand this far off the rim has slipped off it
const TAP := 0.35               # seconds: a longer squeeze is no tap. INF: click to hold, as loose things do
const TAP_TURN := deg_to_rad(10.0)   # and one that turned the wheel this far is none either
const OFF_PLANE := 0.05         # metres: a resting hand that has come this far out of the wheel's plane turns it no more,
const LEAVES := 0.08            # and one that has gone this far, to
const NEAR_OTHER := 0.10        # this near another handle, lets go
const ROUND := 2.5              # Back near the plane it may be on its way to a button behind it. It steers again, at whatever
                                # distance, once it goes so many times further round than outward and through,
const LATELY := 0.005           # metres: as far as its last way of about this length tells
const HUB := 0.05               # metres: nearer the middle the smallest move is half a turn, and counts nothing
const JUMP := 1.0               # radians in one step: no arm is so quick. The headset had lost the hand and finds it elsewhere
const TUBE := 0.015             # metres: how thick a rim is, from its middle, for the fingers round it
const CLEAR := deg_to_rad(2.0)  # this far off a stop, the next touch of it is felt again
const ASIDE := deg_to_rad(6.0)  # turned this far, the wheel ticks when it comes back past the middle

var axis := Vector3.BACK:       # through the part's origin, in the part's own frame
	set(to):
		axis = to
		_across = Basis(Quaternion(Vector3.BACK, to))
var low := -INF                 # radians
var high := INF
var stops := PackedFloat32Array()   # a lever's teeth, radians. Empty: it stays where it is let go
var ring := 0.0                 # metres: the radius of a rim. 0: a lever, taken by the box round it
var knob := AABB()              # what of a lever the hand you see lies on, in the part's own frame. Empty: anywhere on it
var middle_tick := false        # a light tick as it passes straight ahead
var others: Array[Node3D] = []  # the cabin's other handles and buttons, where a resting hand may be going
var angle := 0.0
var _grabber: HandGrabber
var _second: Second
var _rest: Transform3D          # the part at 0, as its parent has it
var _across := Basis()          # turns z onto the axis
# For the first hand and the second:
var _lay := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])   # where it lay a step ago, as the part at 0 has it
var _car: Array[Node3D] = [null, null]     # what carried you when it took hold (Player.carrier),
var _sat: Array[Transform3D] = [Transform3D(), Transform3D()]   # and how your origin lay in that a step ago
var _went := PackedFloat32Array([0, 0])    # how far round it has gone in this step,
var _counts: Array[bool] = [false, false]  # and whether that turns the wheel
var _began := PackedFloat32Array([0, 0])   # the angle when it took hold
var _took := PackedVector2Array([Vector2.ZERO, Vector2.ZERO])   # how it lay off the rim then: no hand lies on it exactly
var _rests: Array[bool] = [false, false]
var _gone: Array[bool] = [false, false]    # a resting hand that has come off
var _way := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])    # and its last way: round, outward, through
var _at_stop := false
var _aside := false


# The other hand's hold on a wheel. A Holdable has one holder, so without this the second hand would take the
# wheel out of the first.
class Second extends Holdable:
	var wheel: Holdable

	func can_take(hand: XRController3D) -> bool:
		return holder == null and wheel.holder != null and wheel.holder != hand

	func reach(point: Vector3) -> float:
		return wheel.reach(point)

	func _reach_box() -> AABB:
		return wheel._reach_box()

	func touches(point: Vector3, near: float) -> bool:
		return wheel.touches(point, near)

	func grip_at(hand: Transform3D) -> Transform3D:
		return wheel.grip_at(hand)

	func keeps_latched(held_for: float) -> bool:
		return wheel._stays(1, held_for)

	func yields_to(c: XRController3D) -> Holdable:
		return wheel.yields_to(c)


func _ready() -> void:
	_rest = part.transform
	process_physics_priority = -95   # after the car that carries you (-101), before the hands you see (-90)
	set_physics_process(false)
	taken.connect(_on_taken.bind(0))
	released.connect(_on_released.bind(0))


# Once, when it is on its part.
func make_wheel(radius: float, the_grabber: HandGrabber) -> void:
	ring = radius
	_grabber = the_grabber
	_second = Second.new()
	_second.wheel = self
	_second.part = part
	for grip: Holdable in [self, _second]:
		grip.grip_only = true
		grip.latchable = RESTING
		grip.priority = 1
		grip.within = 0.05
	_second.taken.connect(_on_taken.bind(1))
	_second.released.connect(_on_released.bind(1))
	part.add_child(_second)


func hands_on() -> int:
	return int(holder != null) + int(_second != null and _second.holder != null)


func held_by(c: XRController3D) -> bool:
	return holder == c or (_second != null and _second.holder == c)


# Without a hand: a stick turns it, it runs back, the car goes home.
func show_at(radians: float) -> void:
	angle = clampf(radians, low, high)
	part.transform = Transform3D(_rest.basis * Basis(axis, angle), _rest.origin)


# ---------- where a hand is ----------

# The part as it stands at 0, in the world: x and y across the axis, z along it.
func _straight() -> Transform3D:
	return (part.get_parent() as Node3D).global_transform * _rest * Transform3D(_across, Vector3.ZERO)


func _place(point: Vector3) -> Vector3:   # a point in the world, as that sees it
	return _straight().affine_inverse() * point


# How your origin lies in the car. Only the road changes that: on its springs the cabin moves inside the car.
func _sits(i: int, c: XRController3D) -> Transform3D:
	return _car[i].global_transform.affine_inverse() * (c.get_parent() as Node3D).global_transform


func _off_rim(p: Vector3) -> Vector2:   # outward, and along the axis
	return Vector2(Vector2(p.x, p.y).length() - ring, p.z)


func reach(point: Vector3) -> float:
	return _off_rim(_place(point)).length() if ring > 0.0 else super(point)


func _reach_box() -> AABB:
	return AABB(Vector3(-ring, -ring, 0), Vector3(ring, ring, 0) * 2.0) if ring > 0.0 else super()


func touches(point: Vector3, near: float) -> bool:
	return reach(point) < near + (TUBE if ring > 0.0 else 0.0)


# The hand you see goes onto the rim, or onto the outside of a lever, by the nearest way. A cabin is full of things that may
# have stopped it a hand's breadth short.
func grip_at(hand: Transform3D) -> Transform3D:
	var palm := hand * Hands.GRIP
	if ring == 0.0:
		var box := knob if knob.has_volume() else _reach_box()
		var at := part.global_transform.affine_inverse() * palm
		var on := at.clamp(box.position, box.end)
		if on == at:                     # the palm is in it: out by the nearest side
			var ways := [box.position - at, box.end - at]
			var least := INF
			for i in 6:
				var way := Vector3.ZERO
				way[i % 3] = ways[i / 3][i % 3]
				if way.length() < least:
					least = way.length()
					on = at + way
		return hand.translated(part.global_transform * on - palm)
	var p := _place(palm)
	var on := Vector2(p.x, p.y).normalized() * ring
	return hand.translated(_straight() * Vector3(on.x, on.y, 0) - palm)


func _hand(i: int) -> XRController3D:
	return holder if i == 0 else _second.holder if _second else null


# ---------- a hand that rests ----------

func keeps_latched(held_for: float) -> bool:
	return _stays(0, held_for)


# The Grabber asks once, as the squeeze opens. So this is also when the hand begins to rest.
func _stays(i: int, held_for: float) -> bool:
	_rests[i] = ring == 0.0 or (held_for < TAP and absf(angle - _began[i]) < TAP_TURN)
	return _rests[i]


# Only your real hand counts here: the one you see is still on the rim.
func yields_to(c: XRController3D) -> Holdable:
	var points := [c.global_position, Hands.fingertip(c)]
	var best: Holdable = null
	var nearest := reach_from(points)
	for other in others:
		for n in other.get_children():
			var thing := n as Holdable
			if thing and thing.takeable(c):
				var d := thing.reach_from(points)
				if d < thing.within and d < nearest:
					nearest = d
					best = thing
	return best


func _at_another(c: XRController3D) -> bool:
	var tip := Hands.fingertip(c)
	for other in others:
		if minf(_from(other, c.global_position), _from(other, tip)) < NEAR_OTHER:
			return true
	return false


static func _from(other: Node3D, point: Vector3) -> float:   # metres to what you see of it
	var p := other.global_transform.affine_inverse() * point
	var box := (other as MeshInstance3D).mesh.get_aabb() if other is MeshInstance3D else AABB()
	return p.distance_to(p.clamp(box.position, box.end))


# ---------- turning ----------

func _on_taken(c: XRController3D, i: int) -> void:
	_lay[i] = _place(c.global_position)
	_car[i] = Player.carrier as Node3D
	if _car[i]:
		_sat[i] = _sits(i, c)
	_took[i] = _off_rim(_lay[i])
	_began[i] = angle
	_rests[i] = false
	_gone[i] = false
	_at_stop = _near_stop()   # it stands there already: a trembling hand is no knock
	set_physics_process(true)


func _on_released(_c: XRController3D, _i: int) -> void:
	if hands_on() > 0:
		return
	set_physics_process(false)
	if not stops.is_empty():
		var tooth := _tooth()
		show_at(stops[tooth])
		settled.emit(tooth)


func _near_stop() -> bool:
	return angle - low < CLEAR or high - angle < CLEAR


func _tooth() -> int:   # the one it is nearest to
	var best := 0
	for i in stops.size():
		if absf(stops[i] - angle) < absf(stops[best] - angle):
			best = i
	return best


# It goes on by what the hands have gone in this step, not to where they are. So nothing jumps when one of
# them takes hold, lets go, or stops counting.
func _physics_process(_dt: float) -> void:
	var way := 0.0
	var count := 0
	for i in 2:
		_counts[i] = false
		var c := _hand(i)
		if c == null:
			continue
		var p := _place(c.global_position)
		var off := _off_rim(p)
		if ring > 0.0 and off.length() > SLIP:
			Haptics.thud(c, 0.5)
			_grabber.release(c)
			continue
		var gone := p
		if _car[i]:   # where the hand would lie if the road had not tipped the car since the last step
			var at_0 := (_car[i].global_transform.affine_inverse() * _straight()).affine_inverse()
			var sits := _sits(i, c)
			p = at_0 * (sits * c.position)   # as before, but not by way of the world: far from its middle that trembles
			gone = at_0 * (_sat[i] * c.position)
			_sat[i] = sits
			_took[i] += _off_rim(p) - _off_rim(gone)
		var was_at := _lay[i]
		_lay[i] = p
		if _rests[i] and off.distance_to(_took[i]) > LEAVES and _at_another(c):
			Haptics.tick(c, 0.22)
			_grabber.release(c)
			continue
		_went[i] = wrapf(atan2(gone.y, gone.x) - atan2(was_at.y, was_at.x), -PI, PI)
		if absf(off.y - _took[i].y) > OFF_PLANE:
			_gone[i] = true
			_way[i] = Vector3.ZERO
		elif _gone[i]:
			var across := _off_rim(gone) - _off_rim(was_at)
			var way_on := Vector3(_went[i] * ring, across.x, across.y)
			_way[i] = _way[i] * exp(-way_on.length() / LATELY) + way_on
			_gone[i] = absf(_way[i].x) < maxf(LATELY * 0.5, ROUND * Vector2(_way[i].y, _way[i].z).length())
			if not _gone[i]:
				_went[i] = _way[i].x / ring   # and that bit of its way counts too
		if off.x + ring > HUB and absf(_went[i]) < JUMP and not (_rests[i] and _gone[i]):
			_counts[i] = true
			way += _went[i]
			count += 1
	if count == 0:
		return
	var was := angle
	var tooth := _tooth()
	var want := was + way / count
	show_at(want)
	for i in 2:
		if _counts[i]:
			_slide(i, _went[i] - (angle - was))
	if want < low or want > high:
		if not _at_stop:
			_feel(true)
		_at_stop = true
	elif not _near_stop():
		_at_stop = false
	if absf(angle) > ASIDE:
		_aside = true
	elif _aside and was * angle <= 0.0:
		_aside = false
		if middle_tick:
			_feel(false)
	if tooth != _tooth():
		_feel(false)
	if angle != was:
		moved.emit(angle)


# A hand that has gone further than the wheel, or less far: the one you see slides along the rim to it.
func _slide(i: int, by: float) -> void:
	if ring == 0.0 or absf(by) < 0.00001:
		return
	var anchor := _grabber.anchor_of(_hand(i))
	if anchor:
		anchor.transform = (Transform3D(Basis(axis, by), Vector3.ZERO) * anchor.transform).orthonormalized()


func _feel(stop: bool) -> void:
	for i in 2:
		var c := _hand(i)
		if c and stop:
			Haptics.thud(c, 0.6)
		elif c:
			Haptics.tick(c)
