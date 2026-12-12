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
# box to their surfaces: a lamp's shade and chain beside the phone. It is let go and put back on its
# cradle at the end.
static func to_ear(t: Node, handset: Carried, hand: XRController3D, ear: Vector3, facing: Vector3, how: String, clear_of: Array = []) -> void:
	var b := handset.body
	var cradle := b.to_global(handset.box.get_center())
	hand.global_basis = Basis.IDENTITY
	await t._go(hand, cradle + Vector3(0, 0.25, 0), 20)
	await t._go(hand, cradle)
	await t._grip(hand, true)
	var hold := hand.global_transform.affine_inverse() * b.global_transform   # where it lies in the hand
	var worst := {"off": 0.0, "twist": 0.0, "step": 0.0, "met": [], "gap": INF, "nearest": ""}
	var surfaces := {}   # part name -> its surface's corners in the world: what it must stay clear of stands still
	for part: MeshInstance3D in clear_of:
		surfaces[String(part.name)] = part.global_transform * part.mesh.get_faces()
	var was := b.global_position
	for i in 20:   # a moment's pause, the hand on it, before it comes up
		await t.get_tree().physics_frame
		was = _in_hand(handset, hand, hold, was, worst, surfaces)
	# Up off the cradle, over and to the ear at 0.8 m a second, the wrist turning it as it goes.
	var at_ear := ear + facing * 0.07 + Vector3(0, -0.04, 0)
	var path: Array[Vector3] = [cradle + Vector3(0, 0.15, 0), cradle.lerp(at_ear, 0.5) + Vector3(0, 0.12, 0), at_ear]
	var length := 0.0
	var from := cradle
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
		for p: Vector3 in to_handset * (surfaces[part_name] as PackedVector3Array):
			var gap := _outside(handset.box, p)
			if gap < worst.gap:
				worst.gap = gap
				worst.nearest = part_name
	return b.global_position


# How far a point is outside a box: 0 inside it.
static func _outside(box: AABB, p: Vector3) -> float:
	var apart := Vector3.ZERO
	for i in 3:
		apart[i] = maxf(0.0, maxf(box.position[i] - p[i], p[i] - box.end[i]))
	return apart.length()
