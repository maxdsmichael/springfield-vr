# The kitchen's own test, run by tests/test_house.gd (see README.md here): what a hand does in the
# kitchen that the house test doesn't already walk through.
extends RefCounted


func run(t: Node) -> void:
	var heard: Array[String] = []
	var take_re := RegEx.create_from_string("_take\\d+$")
	var listen := func(node: Node):
		if node is AudioStreamPlayer3D and node.stream:
			heard.append(take_re.sub(node.stream.resource_path.get_file().get_basename(), ""))
	t.get_tree().node_added.connect(listen)
	# 1. Sink water spreads right across the basin floor instead of sitting as a tiny dot.
	var tap_beh: Node = null
	for b: Node in t.app.house.behaviours:
		if String(b.name).begins_with("tap") and t._in_room(b.get("prop") if b.get("prop") else b, "kitchen"):
			tap_beh = b
			break
	if tap_beh == null:
		for v: Vessel in t.get_tree().get_nodes_in_group(Vessel.GROUP):
			if v.drains > 0.5 and t._in_room(v, "kitchen"):
				v.add(0.08, Water.COLOUR)
				await t._frames(4)
				var span_x: float = v._surface.global_transform.basis.get_scale().x
				t.check("running water spreads across the kitchen sink basin floor (%.3f of %.3f m)" % [span_x, v.bottom.x],
						v._surface.visible and span_x > v.bottom.x * 0.75)
				v.tidy()
				break
	else:
		var basin: Vessel = tap_beh.basins[0]
		basin.add(0.08, Water.COLOUR)
		await t._frames(4)
		var span_x: float = basin._surface.global_transform.basis.get_scale().x
		t.check("running water spreads across the kitchen sink basin floor (%.3f of %.3f m)" % [span_x, basin.bottom.x],
				basin._surface.visible and span_x > basin.bottom.x * 0.75)
		basin.tidy()

	# 2. Hollow shelved cupboards hold ceramic mugs that hands can reach in and take out.
	var cup_door: Hinge = t._holdable("wall left door 1", "kitchen")
	var blue_mug: Carried = t._holdable("Loose blue mug", "kitchen")
	t.check("the kitchen wall cupboard has a hinged door and a ceramic mug on its shelf", cup_door != null and blue_mug != null)
	if cup_door and blue_mug:
		cup_door.set_angle(deg_to_rad(85.0))
		await t._frames(5)
		var mug_at: Vector3 = blue_mug.body.global_transform * blue_mug.box.get_center()
		await t._go(t.left, mug_at + Vector3(0, 0, 0.25), 15)
		await t._go(t.left, mug_at, 15)
		await t._grip(t.left, true)
		await t._go(t.left, mug_at + Vector3(0, -0.02, 0.30), 20)
		t.check("a hand pulls the blue mug out of the shelved cupboard, and it is a vessel",
				blue_mug.holder == t.left and blue_mug.looks.find_children("*", "Vessel", false, false).size() == 1)
		await t._grip(t.left, false)
		await t._go(t.left, Vector3(6.0, 1.4, -2.0), 15)

	# 3. Stocked fridge, uncapping a malt bottle, pouring amber beer, dry empty break, wet full break, and held jagged bottle-neck weapon.
	var fridge_beh: Node = null
	for b: Node in t.app.house.behaviours:
		if String(b.name).begins_with("fridge"):
			fridge_beh = b
			break
	t.check("the fridge is stocked with four cold malt bottles and cartons",
			fridge_beh != null and fridge_beh.bottles.size() == 4 and fridge_beh.cartons.size() >= 3)
	if fridge_beh and fridge_beh.bottles.size() == 4:
		var fdoor: Hinge = t._holdable("moving fridge door", "kitchen")
		fdoor.set_angle(deg_to_rad(95.0))
		fdoor.opened.emit()
		await t._frames(5)
		t.check("opening the fridge switches on its warm interior light",
				fridge_beh._fridge_liner_mat.albedo_color.is_equal_approx(fridge_beh.LINER_LIT))

		var b1: Bottle = fridge_beh.bottles[0]
		var b1_at: Vector3 = b1.body.global_position
		await t._go(t.left, b1_at + Vector3(-0.35, 0, 0), 15)
		await t._go(t.left, b1_at, 15)
		await t._grip(t.left, true)
		await t._go(t.left, b1_at + Vector3(-0.65, 0.02, 0), 20)
		await t._go(t.left, Vector3(7.35, 1.15, -1.2), 20)
		t.check("a hand takes a cold malt bottle off the fridge shelf", b1.carried.holder == t.left)

		var since_uncap := heard.size()
		b1.uncap(t.left)
		var uncap_sounds := heard.slice(since_uncap)
		t.check("cracking the bottle open pops the crown cap and fizzes (%s)" % [uncap_sounds],
				not b1.sealed and not b1.vessel.sealed and "bottle_pop" in uncap_sounds and "bottle_fizz" in uncap_sounds)

		# Pouring golden malt liquid onto the kitchen floor.
		t.get_tree().call_group(Water.PUDDLES, "free")
		await t._frames(2)
		t.left.global_basis = Basis(Vector3.FORWARD, deg_to_rad(145.0))
		await t._frames(45)
		t.left.global_basis = Basis.IDENTITY
		await t._frames(10)
		var poured_puddles := t.get_tree().get_nodes_in_group(Water.PUDDLES)
		t.check("tipping an open bottle pours an amber puddle onto the floor (%d puddles, %.2f L left)" % [poured_puddles.size(), b1.vessel.water],
				not poured_puddles.is_empty() and b1.vessel.water < Bottle.CAPACITY - 0.03 and (poured_puddles[0] as Water.Puddle).colour.r > 0.7)

		# Smashing a HELD half-full bottle leaves the jagged broken bottle neck in your hand + spawns a puddle.
		t.get_tree().call_group(Water.PUDDLES, "free")
		await t._frames(2)
		b1.vessel.water = 0.18
		b1.carried.shatter()
		await t._frames(4)
		var neck_puddles := t.get_tree().get_nodes_in_group(Water.PUDDLES)
		t.check("smashing a held bottle leaves a jagged broken-bottle neck in your hand and spills its liquid",
				b1.jagged and not b1.carried.broken and b1.carried.holder == t.left and b1.body.has_meta("sharp") and not neck_puddles.is_empty())
		await t._grip(t.left, false)
		await t._frames(5)

		# Breaking an EMPTY bottle leaves dry shards and NO puddle.
		t.get_tree().call_group(Water.PUDDLES, "free")
		await t._frames(2)
		var b2: Bottle = fridge_beh.bottles[1]
		b2.uncap()
		b2.vessel.water = 0.0
		b2.body.global_position = Vector3(7.35, 0.5, -1.2)
		b2.carried.shatter()
		await t._frames(4)
		t.check("breaking an empty bottle shatters dry with zero puddle (%d puddles)" % t.get_tree().get_nodes_in_group(Water.PUDDLES).size(),
				b2.carried.broken and t.get_tree().get_nodes_in_group(Water.PUDDLES).is_empty())

		# Breaking a FULL/HALF-FULL thrown bottle leaves an amber puddle sized to what remained.
		var b3: Bottle = fridge_beh.bottles[2]
		b3.vessel.water = 0.30
		b3.body.global_position = Vector3(7.35, 0.5, -1.2)
		b3.carried.shatter()
		await t._frames(4)
		var full_puddles := t.get_tree().get_nodes_in_group(Water.PUDDLES)
		t.check("breaking a full bottle spawns a puddle sized to its remaining liquid (%d puddles)" % full_puddles.size(),
				b3.carried.broken and not full_puddles.is_empty() and (full_puddles[0] as Water.Puddle).water > 0.2)

	# 4. Working microwave: door interlock, spinning turntable rotating an item inside, countdown and bell ding.
	var mw: Node = null
	for b: Node in t.app.house.behaviours:
		if String(b.name).begins_with("microwave"):
			mw = b
			break
	var door: Hinge = t._holdable("moving microwave door", "kitchen")
	var mw_start: PushButton = t._button("moving microwave start", "kitchen")
	t.check("the microwave has a door, readout, turntable and start button", mw != null and door != null and mw_start != null)
	if mw and door and mw_start:
		var middle: Vector3 = door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb().get_center()
		await t._go(t.left, middle + Vector3(-0.3, 0, 0))
		await t._go(t.left, middle)
		await t._grip(t.left, true)
		t.check("a hand takes the microwave door", door.holder == t.left)
		await t._swing(t.left, door, middle, 65)
		await t._grip(t.left, false)
		await t._frames(20)
		t.check("the microwave door swings open and stays there (%.0f degrees)" % rad_to_deg(door.angle()), absf(rad_to_deg(door.angle()) - 65) < 8)
		await t._go(t.left, t.left.global_position + Vector3(-0.4, 0.3, 0))

		# Door interlock: pressing Start while open refuses to run.
		await t._press(mw_start)
		t.check("the microwave refuses to run while its door is open", not mw.running)

		# Place the yellow mug inside on the glass turntable, shut the door, and press Start.
		var yellow_mug: Carried = t._holdable("Loose yellow mug", "kitchen")
		if yellow_mug:
			yellow_mug.body.linear_velocity = Vector3.ZERO
			yellow_mug.body.angular_velocity = Vector3.ZERO
			yellow_mug.body.global_position = mw._turntable.global_position + Vector3(0.025, 0.055, 0.0)
			await t._frames(20)
		var yaw_before: float = yellow_mug.body.global_rotation.y if yellow_mug else 0.0
		door.set_angle(0.0)
		door.body.freeze = true
		door.shut.emit()
		await t._frames(3)

		var since_mw := heard.size()
		await t._press(mw_start)
		t.check("pressing Start with the door shut lights the cavity and starts a 5 s run (readout %s)" % mw.readout.text,
				mw.running and mw.readout.text == "0:05")
		await t._frames(36)
		if yellow_mug:
			t.check("the spinning turntable rotates the mug placed inside",
					absf(angle_difference(yellow_mug.body.global_rotation.y, yaw_before)) > 0.3)

		# Fast-forward final fraction of a second to test completion ding.
		mw.time_left = 0.08
		await t._frames(12)
		var mw_sounds := heard.slice(since_mw)
		t.check("when the timer finishes, the microwave stops, shows END and dings (%s)" % [mw_sounds],
				not mw.running and mw.readout.text == "END" and "microwave_ding" in mw_sounds)

	# 5. Stove dial and toaster lever.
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

	var lever: PushButton = t._button("moving toaster lever", "kitchen")
	t.check("the toaster has a lever", lever != null)
	if lever:
		await t._press(lever)
		t.check("pushed down by a fingertip, the toaster's lever stays down (%.3f m)" % lever.depth, lever.stays and lever.depth > 0.03)

	# 6. Tidying resets bottles, puddles, microwave, toaster and cupboards cleanly.
	t.app.grabber.release_all()
	t.app.house.tidy()
	await t._frames(5)
	t.check("tidying the kitchen restores every broken bottle, clears puddles and resets the microwave",
			t.get_tree().get_nodes_in_group(Water.PUDDLES).is_empty()
			and (mw == null or (not mw.running and mw.readout.text == "12:00"))
			and (fridge_beh == null or fridge_beh.bottles.all(func(b: Bottle) -> bool: return b.sealed and not b.jagged and not b.carried.broken and absf(b.vessel.water - Bottle.CAPACITY) < 0.001)))
	t.get_tree().node_added.disconnect(listen)

