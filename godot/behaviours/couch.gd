# Behaviour "couch": a couch or an armchair you can sit on (decision R8).
#
# How it feels: reach down to a seat cushion and squeeze, as if to pat it. The view fades, and fades in
# with you sitting on that cushion, eyes at a seated height, facing the room's TV if it has one (or
# straight out of the couch if not). The couch can't push you about while you sit, and your real head
# still moves the view, so you can lean over to the arm or a side table. Push the stick, or walk away in
# your real room, and you stand up in front of the couch. How the view is lowered is in Player.sit.
#
# Nothing in the spec but "behaviour": "couch". The seats are found from the couch's own shape: the
# low, flat part along its front is the seat, the tall part behind it the back. The seat is shared out
# into cushions about SEAT_WIDE across, so a three-seater has three and an armchair one.
#
# It does no work each frame. Each seat is a plain Holdable (the Grabber decides when a hand takes it);
# taking one sits you there, and the hand stays shut until you let go.
#
# An armchair can be loose too ("grabbable" in the spec): a hand on its arm or its back takes the
# chair, a hand patting the cushion sits you. Its seats are found where the room put it and ride on it,
# so you sit wherever it has been dragged, as long as it stands upright and still. While you sit on it,
# no hand can take it from under you.
extends Node3D

const SEAT_WIDE := 0.5      # metres of seat for one person
const EYE := 1.15           # metres: seated eyes over the floor
const LEAN_BACK := 0.2      # your eyes are this far in front of where the back rises
const STAND_OUT := 0.35     # standing up, you are put this far in front of the seat's front edge
const PAT_ABOVE := 0.25     # a hand up to this far above a cushion takes it
const STEPS := 24           # rays across and along the couch, to find its shape

var app: Node
var couch: MeshInstance3D
var carried: Carried        # the chair itself, if it is loose; null for a couch fixed in its room
var home: Transform3D       # where the room put it: seats are worked out there
var seats: Array[Dictionary] = []   # {holdable, eye, forward, stand, cushion}: what each cushion does when taken


func setup(prop: Node3D, main: Node) -> void:
	app = main
	couch = prop as MeshInstance3D
	home = couch.global_transform
	if couch.has_meta("carried"):
		carried = couch.get_meta("carried")
		carried.priority = -2   # under the cushions (-1): a hand patting the seat sits, one on the arm or back drags
		carried.allowed = func(_hand: XRController3D) -> bool: return not _sat_on()
	_find_seats()
	print("COUCH %s: %d seats" % [couch.name, seats.size()])


# The couch's height at a point on the floor (world x and z): the top of whatever is there, or -INF.
func _height(shape: TriangleMesh, at: Vector3) -> float:
	var to_couch := couch.global_transform.affine_inverse()
	var hit := shape.intersect_ray(to_couch * Vector3(at.x, 10.0, at.z), (to_couch.basis * Vector3.DOWN).normalized())
	return (couch.global_transform * (hit.position as Vector3)).y if hit else -INF


func _find_seats() -> void:
	var shape := couch.mesh.generate_triangle_mesh()
	var box := couch.global_transform * couch.mesh.get_aabb()
	var floor_y := box.position.y
	# Its length runs along the longer side on the floor. Across it, the low side is the front.
	var along := Vector3.RIGHT if box.size.x >= box.size.z else Vector3.BACK
	var across := Vector3.BACK if along == Vector3.RIGHT else Vector3.RIGHT
	var middle := box.get_center()
	var long := box.size.dot(along)
	var deep := box.size.dot(across)
	var profile: Array[float] = []   # heights across, at its middle
	for i in STEPS:
		profile.append(_height(shape, middle + across * deep * ((i + 0.5) / STEPS - 0.5)))
	var half := STEPS / 2
	var first_half: float = profile.slice(0, half).max()
	var second_half: float = profile.slice(half).max()
	var forward := -across if first_half < second_half else across   # out of the front, across the floor
	if forward == across:
		profile.reverse()   # from the front edge back
	var front_half := profile.slice(0, half).filter(func(h: float) -> bool: return h > -INF)
	if front_half.is_empty():
		push_error("couch %s: found no seat" % couch.name)
		return
	front_half.sort()
	var seat_top: float = front_half[front_half.size() / 2]   # the middle height: the front edge curves down, a dip between cushions
	var back := deep   # how far back from the front edge the back rises
	for i in STEPS:
		if profile[i] > seat_top + 0.2:
			back = deep * float(i) / STEPS
			break
	var front_edge := middle + forward * deep / 2.0
	# Along its length, at the middle of the seat: where it is no higher than the cushions, the seat runs.
	var seat_line := front_edge - forward * back / 2.0
	var start := INF
	var end := -INF
	for i in STEPS * 2:
		var t := long * ((i + 0.5) / (STEPS * 2) - 0.5)
		if _height(shape, seat_line + along * t) < seat_top + 0.12:
			start = minf(start, t)
			end = maxf(end, t)
	if start > end:
		push_error("couch %s: found no seat" % couch.name)
		return
	var count := maxi(1, roundi((end - start) / SEAT_WIDE))
	var wide := (end - start) / count
	for n in count:
		var centre := seat_line + along * (start + wide * (n + 0.5))
		var eye := centre + forward * (LEAN_BACK - back / 2.0)   # LEAN_BACK in front of the back
		eye.y = floor_y + EYE
		var stand := centre + forward * (back / 2.0 + STAND_OUT)
		stand.y = floor_y
		var spot := Node3D.new()   # what the hand takes: the top of the cushion. On the couch, so it goes where a loose one goes
		spot.name = "seat %d" % (n + 1)
		couch.add_child(spot)
		spot.global_position = Vector3(centre.x, seat_top, centre.z)
		var cushion := AABB(Vector3.ZERO, Vector3.ZERO)   # in the world: the cushion's top, and the air just above it
		cushion.position = Vector3(centre.x, seat_top - 0.03, centre.z) - (along * wide + forward * back).abs() / 2.0
		cushion.size = (along * wide + forward * back).abs() + Vector3(0, 0.03 + PAT_ABOVE, 0)
		var seat := {"eye": eye, "forward": forward, "stand": stand, "cushion": cushion}
		var holdable := Holdable.new()
		holdable.locks_hand = false   # the hand stays your own, shut, while the view fades
		holdable.priority = -1        # anything else in reach (the remote on the arm) comes first
		holdable.within = 0.06
		holdable.measure = func(p: Vector3) -> float:   # measured where the chair was built, wherever it is now
			var q := _to_home() * p
			return q.distance_to(q.clamp(cushion.position, cushion.end))
		holdable.allowed = func(_hand: XRController3D) -> bool: return _upright() and not (_to_now() * eye).is_equal_approx(app.player.seat_eye)   # not the one you sit on
		holdable.taken.connect(func(_hand: XRController3D): app.player.sit(_to_now() * eye, facing(seat), _to_now() * stand))
		spot.add_child(holdable)
		seat.holdable = holdable
		spot.add_to_group("seats")
		spot.set_meta("seat", seat)
		seats.append(seat)


# Which way you face, sitting on a seat (radians, counter-clockwise from north): at the room's TV if it
# is in front of you, or else straight out of the couch.
func facing(seat: Dictionary) -> float:
	var now := _to_now()
	var eye: Vector3 = now * seat.eye
	var forward := now.basis * (seat.forward as Vector3)
	var looking := Vector3(forward.x, 0.0, forward.z).normalized()
	var screen := _screen()
	if screen != Vector3.INF and (screen - eye).normalized().dot(looking) > 0.5:
		looking = Vector3(screen.x - eye.x, 0.0, screen.z - eye.z).normalized()
	return atan2(-looking.x, -looking.z)


# From where the room put the couch to where it is now, and back. A fixed couch: no change at all.
func _to_now() -> Transform3D:
	return couch.global_transform * home.affine_inverse()


func _to_home() -> Transform3D:
	return home * couch.global_transform.affine_inverse()


# A loose chair can be sat on only standing upright and at rest: not in a hand, tipped over or sliding.
func _upright() -> bool:
	return carried == null or (carried.lies_still() and couch.global_basis.y.normalized().y > 0.94)


# You sit on this chair now.
# ponytail: a thrown thing that knocks the chair while you sit leaves you where you sat; follow it if that matters.
func _sat_on() -> bool:
	if not app.player.seated:
		return false
	for seat in seats:
		if (_to_now() * (seat.eye as Vector3)).is_equal_approx(app.player.seat_eye):
			return true
	return false


# The middle of the picture of a TV in the same room, or INF.
func _screen() -> Vector3:
	for b: Node in app.house.behaviours:
		if b.get_meta("room") == get_meta("room") and b.has_method("screen_middle"):
			return b.screen_middle()
	return Vector3.INF
