# The kitchen's own test, run by tests/test_house.gd (see README.md here): what a hand does in the
# kitchen that the house test doesn't already walk through.
extends RefCounted


func run(t: Node) -> void:
	# The microwave door, taken by a hand and swung open, stays open where it is left.
	var door: Hinge = t._holdable("moving microwave door", "kitchen")
	t.check("the microwave has a door on a hinge", door != null)
	if door:
		var middle: Vector3 = door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb().get_center()
		await t._go(t.left, middle + Vector3(-0.3, 0, 0))
		await t._go(t.left, middle)
		await t._grip(t.left, true)
		t.check("a hand takes the microwave door", door.holder == t.left)
		await t._swing(t.left, door, middle, 60)
		await t._grip(t.left, false)
		await t._frames(30)
		t.check("the microwave door swings open and stays there (%.0f degrees)" % rad_to_deg(door.angle()), absf(rad_to_deg(door.angle()) - 60) < 8)
		await t._go(t.left, t.left.global_position + Vector3(-0.4, 0.3, 0))

	# A stove dial, twisted by the hand that holds it, clicks round one position and stays there.
	var dial: Knob = t._holdable("moving stove dial 1", "kitchen")
	t.check("the stove has a dial", dial != null)
	if dial:
		var front: Vector3 = dial.part.global_position
		await t._go(t.left, front + Vector3(0, 0, 0.3))
		await t._go(t.left, front + Vector3(0, 0, 0.03))
		await t._grip(t.left, true)
		t.check("a hand takes the stove dial", dial.holder == t.left)
		var clicks := []
		dial.turned.connect(func(steps: int): clicks.append(steps))
		t.left.global_basis = Basis(Vector3.FORWARD, deg_to_rad(30))
		await t._frames(5)
		await t._grip(t.left, false)
		t.left.global_basis = Basis.IDENTITY
		t.check("twisted, the dial clicks one position round (%s, %.0f degrees)" % [clicks, rad_to_deg(dial.angle)],
				clicks.size() == 1 and absf(absf(rad_to_deg(dial.angle)) - 30) < 1)
		await t._go(t.left, front + Vector3(0, 0.2, 0.4))

	# The toaster's lever, pushed down by a fingertip, stays down while it toasts.
	var lever: PushButton = t._button("moving toaster lever", "kitchen")
	t.check("the toaster has a lever", lever != null)
	if lever:
		await t._press(lever)
		t.check("pushed down by a fingertip, the toaster's lever stays down (%.3f m)" % lever.depth, lever.stays and lever.depth > 0.03)
