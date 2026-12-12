# Both hands use the real Grabber. The rim weather reads must move with the physical pole.
extends RefCounted


func run(t: Node) -> void:
	var b: Node = t._behaviour("umbrella", "front-hall")
	var pole: Carried = t._holdable("Loose umbrella", "front-hall")
	t.check("the front hall has a carried umbrella registered for shelter",
			b != null and pole != null and b.is_in_group("rain_umbrella"))
	if b == null or pole == null:
		return
	var home := pole.body.global_transform
	var handle := home * Vector3(0.0, 0.1, 0.0)
	t.check("it rests closed at hand height", handle.y > 0.8 and handle.y < 1.1
			and b.radius() == 0.0 and not b.is_physics_processing())
	var real_trigger: Callable = t.app.grabber.trigger
	var pressed := {}
	t.app.grabber.trigger = func(c: XRController3D) -> bool: return pressed.get(c, false)
	for hand: XRController3D in [t.left, t.right]:
		hand.global_basis = Basis.IDENTITY
		await t._go(hand, handle + Vector3.FORWARD * 0.2)
		await t._go(hand, handle)
		pressed[hand] = true
		await t._grip(hand, true)
		t.check("the hand takes the handle without opening it", pole.holder == hand and b.radius() == 0.0)
		pressed[hand] = false
		await t._frames(4)
		pressed[hand] = true
		await t._frames(22)
		t.check("the spring won't open the canopy through the wall", b.radius() == 0.0)
		pressed[hand] = false
		await t._go(hand, handle + Vector3(0.0, 0.1, -0.3))
		await t._go(hand, handle + Vector3(0.72, 0.26, -0.72), 36)
		await t._frames(8)
		pressed[hand] = true
		await t._frames(40)
		t.check("one long trigger pull opens the canopy once",
				is_equal_approx(b.radius(), 0.58) and b._dome.visible and not b._folds.visible)
		var rim: Transform3D = b.canopy()
		t.check("the rim spans the pole and the open cover is solid",
				rim.origin.distance_to(pole.body.to_global(Vector3.UP * 0.666)) < 0.001
				and b._cover.shape == b._clearance.shape)
		pressed[hand] = false
		hand.global_basis = Basis(Vector3.BACK, 0.18)
		await t._frames(18)
		rim = b.canopy()
		t.check("tilting a wrist turns the shelter with the ribs",
				rim.basis.y.x < -0.14 and rim.basis.y.dot(pole.body.global_basis.y) > 0.999)
		if hand == t.left:
			pressed[hand] = true
			await t._frames(24)
			t.check("the next pull folds it", b.radius() == 0.0 and b._folds.visible and not b._dome.visible)
		pressed[hand] = false
		if hand == t.left:
			hand.global_basis = Basis.IDENTITY
			await t._go(hand, handle + Vector3(0.0, 0.1, -0.3), 28)
			await t._go(hand, handle)
		await t._grip(hand, false)
		await t._frames(3)
		t.check("the spring sleeps after release, even when open", not b.is_physics_processing())
		if hand == t.left:
			t.check("let go at the shelf, the pole snaps back", pole.body.freeze and pole.body.global_transform.is_equal_approx(home))
		else:
			t.check("setting an open umbrella down keeps its shelter", b.radius() > 0.57)
		hand.global_basis = Basis.IDENTITY
		await t._go(hand, handle + Vector3(0.45, 0.23, -1.15))
		pole.tidy()
		b.tidy()
		t.check("tidying returns it closed to its shelf", b.radius() == 0.0 and pole.body.global_transform.is_equal_approx(home))
	t.app.grabber.trigger = real_trigger
