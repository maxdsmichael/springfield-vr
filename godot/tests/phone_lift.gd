# Lifting a phone's handset from its cradle to your ear, checked the same way for each phone that stands
# on something (tests/rooms/tv-room.gd, parents-bedroom.gd). A playtest found the TV room's handset
# "glitches all about when being picked up": it lay deep in its cradle's shape, and physics pushed it out
# every step while the hand pulled it back in (behaviours/phone.gd, _through_phone).
extends RefCounted

const CLEAR := 0.03   # metres: the least room it keeps from what it must stay clear of, all the way


# `facing` is the way you face: held to your ear, the handset's middle is a little in front of it and
# lower, its length running forward and down to your mouth. It goes up off the cradle, over and to the
# ear at 0.8 m a second, the wrist turning it as it goes. It must stay where the hand holds it all the
# way and touch nothing. `clear_of` are parts it must also keep CLEAR from, measured from the handset's
# box to their surfaces, every triangle of them: a lamp's shade and chain beside the phone. `grip` is
# where the hand takes it, from its middle as it lies: a hand may take it by an end. It is let go and
# put back on its cradle at the end.
static func to_ear(t: Node, handset: Carried, hand: XRController3D, ear: Vector3, facing: Vector3, how: String, clear_of: Array = [], grip := Vector3.ZERO) -> void:
	var b := handset.body
	var take_at := b.to_global(handset.box.get_center()) + grip   # where the hand takes it, in its cradle
	hand.global_basis = Basis.IDENTITY
	await t._go(hand, take_at + Vector3(0, 0.25, 0), 20)
	await t._go(hand, take_at)
	await t._grip(hand, true)
	var hold := hand.global_transform.affine_inverse() * b.global_transform   # where it lies in the hand
	var worst := {"off": 0.0, "twist": 0.0, "step": 0.0, "met": [], "gap": INF, "nearest": ""}
	var surfaces := {}   # part name -> its triangles' corners in the world, three by three: what it must stay clear of stands still
	for part: MeshInstance3D in clear_of:
		surfaces[String(part.name)] = part.global_transform * part.mesh.get_faces()
	var was := b.global_position
	for i in 20:   # a moment's pause, the hand on it, before it comes up
		await t.get_tree().physics_frame
		was = _in_hand(handset, hand, hold, was, worst, surfaces)
	# Up off the cradle, over and to the ear at 0.8 m a second, the wrist turning it as it goes.
	var at_ear := ear + facing * 0.07 + Vector3(0, -0.04, 0)
	var path: Array[Vector3] = [take_at + Vector3(0, 0.15, 0), take_at.lerp(at_ear, 0.5) + Vector3(0, 0.12, 0), at_ear]
	var length := 0.0
	var from := take_at
	for p in path:
		length += from.distance_to(p)
		from = p
	var basis_from := hand.global_basis
	var long_way := b.global_basis[handset.box.size.max_axis_index()].normalized()   # along the handset
	var basis_to := Basis(Quaternion(long_way, (facing + Vector3(0, -0.8, 0)).normalized())) * basis_from
	var gone := 0.0
	for p in path:
		from = hand.global_position
		var steps := ceili(from.distance_to(p) / 0.011)
		for i in steps:
			var step := from.lerp(p, float(i + 1) / steps)
			gone += hand.global_position.distance_to(step)
			hand.global_transform = Transform3D(basis_from.slerp(basis_to, gone / length), step)
			await t.get_tree().physics_frame
			was = _in_hand(handset, hand, hold, was, worst, surfaces)
	t.check("%s, the handset comes from its cradle to your ear in the hand: at most %.1f cm from where it is held, turned %.0f degrees from it, moving %.1f cm in a step"
			% [how, worst.off * 100.0, worst.twist, worst.step * 100.0],
			handset.holder == hand and worst.off < 0.01 and worst.twist < 3.0 and worst.step < 0.03)
	var met: Array = worst.met
	t.check("%s, it touches nothing on the way (it met %s)" % [how, "nothing" if met.is_empty() else ", ".join(PackedStringArray(met))], met.is_empty())
	if not clear_of.is_empty():
		t.check("%s, it keeps %.1f cm clear of the %s on the way (nearest: %s)"
				% [how, worst.gap * 100.0, ", ".join(PackedStringArray(clear_of.map(func(n: Node) -> String: return String(n.name)))), worst.nearest],
				worst.gap >= CLEAR)
	await t._grip(hand, false)
	hand.global_basis = Basis.IDENTITY
	t.app.house.tidy()   # back on its cradle
	await t._frames(5)


# How far the handset is from where the hand holds it, what it touches, and how near it comes to what it
# must stay clear of, this physics frame.
static func _in_hand(handset: Carried, hand: XRController3D, hold: Transform3D, was: Vector3, worst: Dictionary, surfaces: Dictionary) -> Vector3:
	var b := handset.body
	var held := hand.global_transform * hold
	worst.off = maxf(worst.off, b.global_position.distance_to(held.origin))
	worst.twist = maxf(worst.twist, rad_to_deg(held.basis.get_rotation_quaternion().angle_to(b.global_basis.get_rotation_quaternion())))
	worst.step = maxf(worst.step, b.global_position.distance_to(was))
	for other: Node in b.get_colliding_bodies():
		var what := String(other.get_meta("prop").name) if other.has_meta("prop") else String(other.name)
		if not what in worst.met:
			worst.met.append(what)
	var to_handset := b.global_transform.affine_inverse()
	for part_name: String in surfaces:
		var tri := to_handset * (surfaces[part_name] as PackedVector3Array)
		for i in range(0, tri.size(), 3):
			# A triangle whose own box is no nearer than the nearest so far can't be nearer itself.
			var around := AABB(tri[i], Vector3.ZERO).expand(tri[i + 1]).expand(tri[i + 2])
			if _apart(handset.box, around) >= worst.gap:
				continue
			var gap := _to_triangle(handset.box, tri[i], tri[i + 1], tri[i + 2])
			if gap < worst.gap:
				worst.gap = gap
				worst.nearest = part_name
	return b.global_position


# How far a triangle is from a box, both in the box's frame: 0 if they meet. Two shapes like these, apart,
# are nearest at a corner of one and the face of the other, or at an edge of each, so those are measured:
# a face's middle can be much nearer than any of its corners, on a coarse shape such as a lamp's shade.
static func _to_triangle(box: AABB, a: Vector3, b: Vector3, c: Vector3) -> float:
	var tri: Array[Vector3] = [a, b, c]
	if (b - a).cross(c - a).length_squared() < 1e-14:   # no area: only its edges count
		var near := INF
		for i in 3:
			near = minf(near, _box_to_segment(box, tri[i], tri[(i + 1) % 3]))
		return near
	var corners: Array[Vector3] = []
	for i in 8:
		corners.append(box.get_endpoint(i))
	var nearest := INF
	for i in 3:   # the triangle's edges: through the box, or their ends or middles nearest it
		nearest = minf(nearest, _box_to_segment(box, tri[i], tri[(i + 1) % 3]))
	for p in corners:   # the box's corners to the triangle's face
		nearest = minf(nearest, p.distance_to(_on_triangle(p, a, b, c)))
	for i in 8:   # the box's edges through the triangle (each pair of corners one axis apart)
		for bit in [1, 2, 4]:
			if i & bit == 0 and Geometry3D.segment_intersects_triangle(corners[i], corners[i | bit], a, b, c) != null:
				return 0.0
	return nearest


# How far a segment is from a box: 0 if it passes through, else the nearest of its ends, or of the
# box's edges to it.
static func _box_to_segment(box: AABB, from: Vector3, to: Vector3) -> float:
	if box.intersects_segment(from, to) != null:
		return 0.0
	var nearest := minf(_outside(box, from), _outside(box, to))
	for i in 8:
		for bit in [1, 2, 4]:
			if i & bit == 0:
				nearest = minf(nearest, _segments_apart(box.get_endpoint(i), box.get_endpoint(i | bit), from, to))
	return nearest


# How far apart two segments are, p1-q1 and p2-q2: the nearest points of their lines, each held to its
# own segment, the second found again from the first once that is held. Not
# Geometry3D.get_closest_points_between_segments: for some pairs it gives points much further apart than
# the nearest (2.3 cm for 1.3 cm in one), which would make a gap look bigger than it is.
static func _segments_apart(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3) -> float:
	var d1 := q1 - p1
	var d2 := q2 - p2
	var r := p1 - p2
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(r)
	if a < 1e-12 or e < 1e-12:   # a segment with no length is a point
		return p1.distance_to(Geometry3D.get_closest_point_to_segment(p1, p2, q2)) if a < 1e-12 else p2.distance_to(Geometry3D.get_closest_point_to_segment(p2, p1, q1))
	var c := d1.dot(r)
	var b := d1.dot(d2)
	var across := a * e - b * b   # 0 when they run side by side: then any point of the first will do
	var s := clampf((b * f - c * e) / across, 0.0, 1.0) if across > 1e-12 else 0.0
	var t := (b * s + f) / e
	if t < 0.0:
		t = 0.0
		s = clampf(-c / a, 0.0, 1.0)
	elif t > 1.0:
		t = 1.0
		s = clampf((b - c) / a, 0.0, 1.0)
	return (p1 + d1 * s).distance_to(p2 + d2 * t)


# The point of a triangle's face nearest to p: straight across to its plane if that lands inside it,
# else the nearest point of its edges.
static func _on_triangle(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var n := (b - a).cross(c - a).normalized()
	var flat := p - n * n.dot(p - a)
	var w := Geometry3D.get_triangle_barycentric_coords(flat, a, b, c)
	if w.x >= 0.0 and w.y >= 0.0 and w.z >= 0.0:
		return flat
	var best := Geometry3D.get_closest_point_to_segment(p, a, b)
	for q: Vector3 in [Geometry3D.get_closest_point_to_segment(p, b, c), Geometry3D.get_closest_point_to_segment(p, c, a)]:
		if p.distance_squared_to(q) < p.distance_squared_to(best):
			best = q
	return best


# How far apart two boxes are: 0 if they overlap.
static func _apart(one: AABB, other: AABB) -> float:
	var apart := Vector3.ZERO
	for i in 3:
		apart[i] = maxf(0.0, maxf(one.position[i] - other.end[i], other.position[i] - one.end[i]))
	return apart.length()


# How far a point is outside a box: 0 inside it.
static func _outside(box: AABB, p: Vector3) -> float:
	var apart := Vector3.ZERO
	for i in 3:
		apart[i] = maxf(0.0, maxf(box.position[i] - p[i], p[i] - box.end[i]))
	return apart.length()
