# Not a room: the show-off picket signs (lib/picket_signs.gd). Switched off, as the house starts here,
# there are none. Switched on, a hand reached over the shoulder takes sign 1, then sign 2, and lets them
# go back into the backpack there; let go anywhere else, a sign falls, and "Tidy the room" puts it away.
# Sign 2 is lettered on both faces, each facing out from its own side of the card.
extends RefCounted


func run(t) -> void:
	t.check("signs: switched off, there are none", t.app.find_child("PicketSigns", false, false) == null
			and t.app.find_child("Loose picket sign*", true, false) == null)
	var signs: Node3D = load("res://lib/picket_signs.gd").new()
	t.app.add_child(signs)   # as main.gd does when switched on
	await t._frames(2)
	var one: Carried = signs.signs[0]
	var two: Carried = signs.signs[1]
	t.check("signs: both wait in the backpack, hidden and out of the physics", not one.body.visible and not two.body.visible
			and one.body.process_mode == Node.PROCESS_MODE_DISABLED and not one in Holdable.awake())

	var hand: XRController3D = t.right
	var front: Vector3 = t.app.head.global_transform * Vector3(0.1, -0.3, -0.45)
	await t._go(hand, front)
	await t._grip(hand, true)
	await t._frames(3)
	t.check("signs: a fist in front of you takes no sign", not _held(t, hand) in signs.signs)
	await t._grip(hand, false)

	await t._go(hand, signs.behind_shoulder(0.15))
	await t._grip(hand, true)
	await t._frames(3)
	t.check("signs: a hand over the shoulder takes sign 1", _held(t, hand) == one and one.body.visible)
	var stake_up: Vector3 = one.body.global_basis.y
	t.check("signs: its stake runs up through the fist", stake_up.dot(Hands.collision_hand(hand).global_basis.y) > 0.95)
	await t._go(hand, front)
	t.check("signs: it comes with the hand", one.body.global_position.distance_to(hand.global_position) < 0.15)
	var let_go_at := one.body.global_position
	await t._grip(hand, false)
	await t._frames(40)
	t.check("signs: let go in front of you, it falls", one.body.visible and one.body.global_position.y < let_go_at.y - 0.1)

	await t._go(hand, signs.behind_shoulder(-0.1))
	await t._grip(hand, true)
	await t._frames(3)
	t.check("signs: the next reach over the shoulder takes sign 2", _held(t, hand) == two)
	var faces := _faces(two)
	t.check("signs: sign 2 is lettered on its front and its back (%d, %d corners)" % faces, faces[0] > 100 and faces[1] > 100)
	await t._grip(hand, false)
	await t._frames(3)
	t.check("signs: let go over the shoulder, it is back in the backpack", not two.body.visible
			and two.body.process_mode == Node.PROCESS_MODE_DISABLED and not t.app.grabber.holding.has(hand))

	await t._grip(hand, true)
	await t._frames(3)
	t.check("signs: then sign 1 again, out of the backpack whatever it lay", _held(t, hand) == one)
	await t._go(hand, front)
	await t._grip(hand, false)
	await t._frames(5)
	t.app.house.tidy()
	await t._frames(2)
	t.check("signs: Tidy the room puts a sign lying about back in the backpack", not one.body.visible
			and one.body.process_mode == Node.PROCESS_MODE_DISABLED)
	signs.queue_free()
	await t._frames(2)


static func _held(t, hand: XRController3D) -> Holdable:
	return t.app.grabber.holding[hand].thing if t.app.grabber.holding.has(hand) else null


# Corners of a sign's lettering facing out of its front (+z) and out of its back.
static func _faces(picket: Carried) -> Array:
	var words: MeshInstance3D = picket.body.find_child("Lettering", false, false)
	var normals: PackedVector3Array = words.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var out := [0, 0]
	for n in normals:
		if n.z > 0.9:
			out[0] += 1
		elif n.z < -0.9:
			out[1] += 1
	return out
