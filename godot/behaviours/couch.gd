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
# into cushions about SEAT_WIDE across, so a three-seater has three and an armchair one. A bed has a seat
# on the edge of each long side that you can get up from.
#
# A soft one gives (PC models, shaders/soft_dent.gdshaderinc): the cushion sinks under you and comes up
# again after you stand, and a thing thrown on it dents it for a moment. Its springs work each step only
# until they are still.
#
# At rest it does no work each frame. Each seat is a plain Holdable (the Grabber decides when a hand takes it);
# taking one sits you there, and the hand stays shut until you let go.
#
# An armchair can be loose too ("grabbable" in the spec): a hand on its arm or its back takes the
# chair, a hand patting the cushion sits you. Its seats are found where the room put it and ride on it,
# so you sit wherever it has been dragged, as long as it stands upright and still. While you sit on it,
# no hand can take it from under you.
extends Node3D

const SEAT_WIDE := 0.5      # metres of seat for one person
const EYE := 1.15           # metres: seated eyes over the floor
const SITS := 0.68          # and at least this over the seat: a bed is higher than a sofa
const EDGE := 0.5           # metres of a bed's side that you sit on
const EDGE_GIVES := 0.1     # and how far in from the side it sinks most: the border goes down with you
const LEAN_BACK := 0.2      # your eyes are this far in front of where the back rises
const STAND_OUT := 0.35     # standing up, you are put this far in front of the seat's front edge
const PAT_ABOVE := 0.25     # a hand up to this far above a cushion takes it
const DENTS: Array[StringName] = [&"dent_0", &"dent_1", &"dent_2", &"dent_3", &"dent_4"]
const SOFT := [preload("res://shaders/pc_cloth.gdshader"), preload("res://shaders/pc_furniture.gdshader")]
const SAT := 0.062          # metres you sink in
const WIDE := 0.23          # and how far across that is, from the middle
const STIFF := 260.0        # the stuffing's spring, per second squared
const SLOW := 14.0          # and how it is damped, per second: it sinks a little too far, then settles
const STEPS := 24           # rays across and along the couch, to find its shape

var app: Node
var couch: MeshInstance3D
var carried: Carried        # the chair itself, if it is loose; null for a couch fixed in its room
var home: Transform3D       # where the room put it: seats are worked out there
var seats: Array[Dictionary] = []   # {holdable, eye, forward, stand, cushion}: what each cushion does when taken
var top := 0.0              # the seat's height, in the couch's own frame
var _depth := PackedFloat32Array([0, 0, 0, 0, 0])    # each dent's depth now,
var _speed := PackedFloat32Array([0, 0, 0, 0, 0])    # how fast it deepens,
var _load := PackedFloat32Array([0, 0, 0, 0, 0])     # and the depth it settles at
var _place: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]   # x, z, how far across
var _next := 0


func setup(prop: Node3D, main: Node) -> void:
	app = main
	couch = prop as MeshInstance3D
	home = couch.global_transform
	if couch.has_meta("carried"):
		carried = couch.get_meta("carried")
		carried.priority = -2   # under the cushions (-1): a hand patting the seat sits, one on the arm or back drags
		carried.allowed = func(_hand: XRController3D) -> bool: return not _sat_on()
	set_physics_process(false)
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
	top = couch.to_local(Vector3(middle.x, seat_top, middle.z)).y
	var back := deep   # how far back from the front edge the back rises
	for i in STEPS:
		if profile[i] > seat_top + 0.2:
			back = deep * float(i) / STEPS
			break
	if back == deep and deep > 1.0:
		_find_edges(middle, along, across, deep, seat_top, floor_y)
		return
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
		_add_seat(centre, forward, along * wide, back, seat_top, floor_y)


# A bed has no back to lean on. You sit on the edge, at the middle of each long side where there is
# floor to stand up on: not against the wall, nor in a bedside table.
func _find_edges(middle: Vector3, along: Vector3, across: Vector3, deep: float, seat_top: float, floor_y: float) -> void:
	var room: Node = get_meta("room")
	var ground := room.get_node("floor") as MeshInstance3D
	var inside := (ground.global_transform * ground.get_aabb()).grow(-0.15)
	for forward: Vector3 in [-across, across]:
		var centre := middle + forward * (deep - EDGE) / 2.0
		var stand := centre + forward * (EDGE / 2.0 + STAND_OUT)
		var free := stand.x > inside.position.x and stand.x < inside.end.x and stand.z > inside.position.z and stand.z < inside.end.z
		stand.y = floor_y + 0.4
		for thing: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false) if free else []:
			if thing != couch and thing.mesh and House.extras(thing).get("kind", "") in ["prop", "part"] \
					and (thing.global_transform * thing.get_aabb()).grow(0.12).has_point(stand):
				free = false
		if free:
			_add_seat(centre, forward, along * SEAT_WIDE, EDGE, seat_top, floor_y, EDGE / 2.0 - EDGE_GIVES)


# `wide`: along the front, as long as the cushion is. `back`: from its front edge to where the back rises.
# `sinks`: how far in front of its middle it gives the most.
func _add_seat(centre: Vector3, forward: Vector3, wide: Vector3, back: float, seat_top: float, floor_y: float, sinks := 0.0) -> void:
	var eye := centre + forward * (LEAN_BACK - back / 2.0)   # LEAN_BACK in front of the back
	eye.y = maxf(floor_y + EYE, seat_top + SITS)
	var stand := centre + forward * (back / 2.0 + STAND_OUT)
	stand.y = floor_y
	var spot := Node3D.new()   # what the hand takes: the top of the cushion. On the couch, so it goes where a loose one goes
	spot.name = "seat %d" % (seats.size() + 1)
	couch.add_child(spot)
	spot.global_position = Vector3(centre.x, seat_top, centre.z)
	var cushion := AABB(Vector3.ZERO, Vector3.ZERO)   # in the world: the cushion's top, and the air just above it
	cushion.position = Vector3(centre.x, seat_top - 0.03, centre.z) - (wide + forward * back).abs() / 2.0
	cushion.size = (wide + forward * back).abs() + Vector3(0, 0.03 + PAT_ABOVE, 0)
	var seat := {"eye": eye, "forward": forward, "stand": stand, "cushion": cushion, "sinks": couch.to_local(spot.global_position + forward * sinks)}
	var holdable := Holdable.new()
	holdable.locks_hand = false   # the hand stays your own, shut, while the view fades
	holdable.priority = -1        # anything else in reach (the remote on the arm) comes first
	holdable.within = 0.06
	holdable.measure = func(p: Vector3) -> float:   # measured where the chair was built, wherever it is now
		var q := _to_home() * p
		return q.distance_to(q.clamp(cushion.position, cushion.end))
	holdable.allowed = func(_hand: XRController3D) -> bool: return _upright() and not (_to_now() * eye).is_equal_approx(app.player.seat_eye)   # not the one you sit on
	holdable.taken.connect(func(_hand: XRController3D): app.player.sit(_to_now() * eye, facing(seat), _to_now() * stand))
	holdable.taken.connect(_sink.bind(seat).unbind(1))
	spot.add_child(holdable)
	seat.holdable = holdable
	spot.add_to_group("seats")
	spot.set_meta("seat", seat)
	seats.append(seat)


# Whether what is drawn can give. The room's own meshes and wooden benches can't.
func _soft() -> bool:
	var paint := couch.get_active_material(0) as ShaderMaterial
	return paint != null and paint.shader in SOFT and House.extras(couch).get("material", "") == "cloth"


# The PC's drawing can be plumper than the mesh the seats were found on: a quilt stands 5 cm over it.
# There, hands and thrown things have to meet the drawing, or a remote dropped on a bed is lost in it.
func measure_top() -> void:
	var built := top
	var shape := couch.mesh.generate_triangle_mesh()
	var highest := -INF
	for seat in seats:
		highest = maxf(highest, _height(shape, seat.holdable.get_parent().global_position))
	if highest > -INF:
		top = couch.to_local(Vector3(couch.global_position.x, highest, couch.global_position.z)).y
	if top - built > 0.02:
		for solid in app.house._solids.get_children():
			if solid is StaticBody3D and solid.collision_layer == Layers.HAND_WORLD and solid.get_meta("prop", null) == couch:
				(solid.get_child(0) as CollisionShape3D).shape.set_faces(couch.mesh.get_faces())
	print("COUCH %s: gives from %.3f" % [couch.name, top])


# Press a dent into a cushion. For the film too, which poses it from the clock (town/opening/parlour.gd).
func dent(slot: int, at: Vector3, wide: float, depth: float) -> void:
	# The import's coarser copies drop corners from what is flat, and a mattress without them can't sink.
	couch.lod_bias = 100.0
	couch.set_instance_shader_parameter(&"dent_top", top)
	couch.set_instance_shader_parameter(DENTS[slot], Vector4(at.x, at.z, wide, depth))


# You sit on this seat: it stays down until you are up again. Nothing says when that is, so look now
# and then, not every step.
func _sink(seat: Dictionary) -> void:
	if not _soft():
		return
	var slot := _press(seat.sinks, WIDE)
	_load[slot] = SAT
	while app.player._changing or (app.player.seated and (_to_now() * (seat.eye as Vector3)).is_equal_approx(app.player.seat_eye)):
		await get_tree().create_timer(0.2).timeout
	_load[slot] = 0.0
	set_physics_process(true)


# Something landed on it.
func hit(by: Node3D, at: Vector3, speed: float) -> void:
	var spot := couch.to_local(at)
	if absf(spot.y - top) > 0.06 or not _soft():
		return
	var item := Holdable.of(by) as Carried
	var wide := clampf(item.box.size.length() * 0.35, 0.09, WIDE) if item else 0.12
	_speed[_press(spot, wide)] = minf(speed, 4.0) * clampf(sqrt(item.body.mass) if item else 0.5, 0.25, 1.0) * 0.45


# A dent for a new weight: a free one, or else the one that has had the longest.
func _press(at: Vector3, wide: float) -> int:
	for i in DENTS.size():
		_next = (_next + 1) % DENTS.size()
		if _load[_next] == 0.0 and _depth[_next] == 0.0:
			break
	while _load[_next] > 0.0:   # not the one you sit in
		_next = (_next + 1) % DENTS.size()
	_place[_next] = Vector3(at.x, wide, at.z)
	_speed[_next] = 0.0
	set_physics_process(true)
	return _next


func _physics_process(dt: float) -> void:
	var still := true
	for i in DENTS.size():
		if _depth[i] == _load[i] and _speed[i] == 0.0:
			continue
		_speed[i] += ((_load[i] - _depth[i]) * STIFF - _speed[i] * SLOW) * dt
		_depth[i] += _speed[i] * dt
		if absf(_depth[i] - _load[i]) < 0.0003 and absf(_speed[i]) < 0.004:
			_depth[i] = _load[i]
			_speed[i] = 0.0
		else:
			still = false
		dent(i, _place[i], _place[i].y, _depth[i])
	set_physics_process(not still)
	if still and _load.count(0.0) == DENTS.size():
		couch.lod_bias = 1.0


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
