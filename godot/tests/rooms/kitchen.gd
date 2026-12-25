# The kitchen's own test, run by tests/test_house.gd (see README.md here): what a hand does in the
# kitchen that the house test doesn't already walk through.
extends RefCounted

const Spoken := preload("res://tests/spoken.gd")
const DrinkTalk := preload("res://lib/drink_talk.gd")


func run(t: Node) -> void:
	_glass_grip(t)
	await _display_cabinet(t)
	for side in ["west", "east"]:
		var panel: Cloth = t._holdable("moving curtain " + side, "kitchen")
		t.check("the " + side + " sink curtain carries the corn print on its moving cloth",
				panel and not panel.rag and panel._paint.get_shader_parameter("picture") == preload("res://textures/corn.svg"))
		if panel and side == "west":
			_curtain_soot(t, panel)
			await _curtain_held(t, panel)
	for chair in ["chair south", "chair west", "chair east", "chair north"]:
		await t._movable_chair(chair, "kitchen", 4.5, 7.0)   # a wooden kitchen chair
	await t._movable_chair("high chair", "kitchen", 5.0, 8.0)   # a wooden high chair
	await _counter_spill(t)
	await _phone_to_ear(t)
	var heard: Array[String] = []
	var take_re := RegEx.create_from_string("_(?:take)?\\d+$")
	var listen := func(node: Node):
		if node is AudioStreamPlayer3D and node.stream:
			heard.append(take_re.sub(node.stream.resource_path.get_file().get_basename(), ""))
	t.get_tree().node_added.connect(listen)
	# 1. Sink water spreads right across the basin floor instead of sitting as a tiny dot.
	var tap_beh: Node = null
	for b: Node in t.app.house.behaviours:
		if String(b.name).begins_with("tap") and b.has_meta("room") and String(b.get_meta("room").name) == "kitchen":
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
		t.check("both bowls have a visible drain strainer",
				tap_beh.basins.size() == 2 and tap_beh.basins.all(func(b: Vessel) -> bool:
					return b._strainer != null and b._strainer.visible and b._outlet.y > 0.0))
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
	t.check("the fridge is stocked with six cold malt bottles and cartons",
			fridge_beh != null and fridge_beh.bottles.size() == 6 and fridge_beh.cartons.size() >= 3)
	if fridge_beh and fridge_beh.bottles.size() == 6:
		_bottle_contents(t, fridge_beh.bottles[0])
		var fdoor: Hinge = t._holdable("moving fridge door", "kitchen")
		var freezer: Hinge = t._holdable("moving freezer door", "kitchen")
		var frame := fridge_beh.get_node("fridge frame") as MeshInstance3D
		var split: float = (fdoor._box.end.y + fdoor.body.global_position.y + freezer._box.position.y + freezer.body.global_position.y) * 0.5
		var middle: Vector3 = fridge_beh._cabinet_box.get_center()
		var eye := frame.to_local(Vector3(middle.x - 1.0, split, middle.z))
		var faces := frame.mesh.get_faces()
		var covered := false
		for i in range(0, faces.size(), 3):
			if Geometry3D.ray_intersects_triangle(eye, Vector3.RIGHT, faces[i], faces[i + 1], faces[i + 2]) != null:
				covered = true
				break
		t.check("the cabinet frame fills the gap between two shut doors", frame.is_visible_in_tree() and covered)
		freezer.set_angle(deg_to_rad(95.0))
		freezer.opened.emit()
		t.check("opening only the freezer leaves the lower shelf hidden and out of reach",
				fridge_beh._inside_freezer[0].visible and not fridge_beh._inside_fridge[0].visible
				and not fridge_beh.bottles[0].carried.takeable(t.left))
		freezer.set_angle(0.0)
		freezer.shut.emit()
		fdoor.set_angle(deg_to_rad(95.0))
		fdoor.opened.emit()
		await t._frames(5)
		t.check("opening the fridge switches on its warm interior light",
				fridge_beh._fridge_liner_mat.albedo_color.is_equal_approx(fridge_beh.LINER_LIT))

		await _six_pack(t, fridge_beh)
		fdoor.set_angle(deg_to_rad(95.0))
		fdoor.opened.emit()
		await t._frames(5)
		var b1: Bottle = fridge_beh.bottles[0]
		var b1_at: Vector3 = b1.body.global_position
		await t._go(t.left, b1_at + Vector3(-0.35, 0, 0), 15)
		await t._go(t.left, b1_at, 15)
		await t._grip(t.left, true)
		await t._go(t.left, b1_at + Vector3.UP * 0.097, 15)
		await t._go(t.left, b1_at + Vector3(-0.45, 0.097, 0), 30)
		await t._go(t.left, Vector3(7.35, 1.15, -1.2), 20)
		t.check("a hand takes a cold malt bottle off the fridge shelf", b1.carried.holder == t.left)
		t.check("a bottle stays capped while it is taken off the shelf", b1.sealed)
		var carrier: Carried = fridge_beh.pack.carried
		t.check("the passing bottle leaves the other five in their pockets",
				carrier.riders.filter(func(r: Carried) -> bool: return r.seat == carrier).size() == 5)
		fdoor.set_angle(0.0)
		fdoor.shut.emit()
		t.check("closing the fridge hides its stock but keeps the bottle in the hand and the frame in view",
				b1.prop.visible and not fridge_beh.bottles[1].prop.visible and frame.is_visible_in_tree())
		fdoor.set_angle(deg_to_rad(95.0))
		fdoor.opened.emit()

		var since_uncap := heard.size()
		await t._go(t.right, b1._cap_mesh.global_position + Vector3.UP * 0.14, 22)
		await t._go(t.right, b1._cap_mesh.global_position, 12)
		await t._grip(t.right, true)
		await t._frames(5)
		t.check("pulling the cap leaves the open bottle in the first hand",
				b1.carried.holder == t.left and t.app.grabber.held(t.right) == null and is_instance_valid(b1._loose_cap))
		await t._grip(t.right, false)
		await t._go(t.right, b1.body.global_position + Vector3.RIGHT * 0.35, 12)
		var uncap_sounds := heard.slice(since_uncap)
		t.check("the crown cap comes off with one recorded pop (%s)" % [uncap_sounds],
				not b1.sealed and not b1.vessel.sealed and uncap_sounds.count("crown_cap") == 1 and "bottle_fizz" not in uncap_sounds)

		# Pouring golden malt liquid onto the kitchen floor.
		t.get_tree().call_group(Water.PUDDLES, "free")
		await t._frames(2)
		t.left.global_basis = Basis(Vector3.FORWARD, deg_to_rad(145.0))
		await t._frames(45)
		t.left.global_basis = Basis.IDENTITY
		await t._frames(10)
		var poured_puddles := t.get_tree().get_nodes_in_group(Water.PUDDLES)
		t.check("tipping an open bottle pours an amber puddle onto the floor (%d puddles, %.2f L left)" % [poured_puddles.size(), b1.vessel.water],
				not poured_puddles.is_empty() and b1.vessel.water < Bottle.CAPACITY - 0.03 and poured_puddles[0].colour.r > 0.7)
		t.check("the beer drops inside the glass as it pours, with no disc outside",
				not b1.vessel._surface.visible and (not b1._drink.visible or b1._drink._plane.w < 0.05))

		# Smashing a HELD half-full bottle leaves the jagged broken bottle neck in your hand + spawns a puddle.
		t.get_tree().call_group(Water.PUDDLES, "free")
		await t._frames(2)
		b1.vessel.water = 0.18
		b1.carried.shatter()
		await t._frames(4)
		var neck_puddles := t.get_tree().get_nodes_in_group(Water.PUDDLES)
		t.check("smashing a held bottle leaves a jagged broken-bottle neck in your hand and spills its liquid",
				b1.jagged and not b1.carried.broken and b1.carried.holder == t.left and b1.body.has_meta("sharp") and not neck_puddles.is_empty()
				and not b1._neck_shape.disabled and b1._intact_shapes.all(func(s): return s.disabled))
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
				b3.carried.broken and not full_puddles.is_empty() and full_puddles[0].water > 0.2)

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
		var latch_start := heard.size()
		await t._swing(t.left, door, middle, 65)
		await t._grip(t.left, false)
		await t._frames(20)
		t.check("the microwave door swings open and stays there (%.0f degrees)" % rad_to_deg(door.angle()), absf(rad_to_deg(door.angle()) - 65) < 8)
		t.check("pulling the door by hand releases its latch once", heard.slice(latch_start).count("microwave_open") == 1)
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
		t.check("the closing latch has its own recording", heard.slice(latch_start).count("microwave_shut") == 1)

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

		# Flush 3D inlaid touchpad & recessed VFD check (never floating out in front of the door!):
		var vfd_local_x: float = (mw.prop.global_transform.affine_inverse() * mw.readout.global_position).x
		var door_in_prop: AABB = mw.prop.global_transform.affine_inverse() * (door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb())
		var door_front_local_x: float = door_in_prop.position.x
		t.check("the microwave's VFD readout sits flush on its recessed control panel (x=%.4f, recessed behind door x=%.4f)" % [vfd_local_x, door_front_local_x],
				absf(vfd_local_x - mw.PANEL_X) < 0.005 and vfd_local_x > door_front_local_x + 0.025)
		mw._press_pad_key("stop")
		mw._press_pad_key("1")
		mw._press_pad_key("5")
		t.check("punching 1 then 5 on the inlaid membrane touchpad enters 0:15 (%s)" % mw.readout.text,
				mw.readout.text == "0:15")
		mw._press_pad_key("start")
		t.check("tapping START on the membrane touchpad begins the 15 s run", mw.running and absf(mw.time_left - 15.0) < 0.5)
		mw._press_pad_key("stop")
		var mw_open_btn: PushButton = t._button("moving microwave open", "kitchen")
		if mw_open_btn:
			latch_start = heard.size()
			await t._press(mw_open_btn)
			await t._frames(4)
			t.check("pressing the mechanical DOOR release bar pops the microwave door open (%.0f deg)" % rad_to_deg(door.angle()),
					mw.door_is_open())
			mw_open_btn.press()
			var released := heard.slice(latch_start)
			t.check("eject releases the latch once without a dial or keypad sound, even when pressed again",
					released.count("microwave_open") == 1 and "knob_chunk" not in released and "microwave_key" not in released)

	# 5. Stove gas burner ignition, hand singeing + soot smudge, tap-water hand diversion & soot wash, range hood, and sunburst clock.
	var stove_beh: Node = null
	var hood_beh: Node = null
	var k_clock: Node = null
	for b: Node in t.app.house.behaviours:
		if not b.has_meta("room") or String(b.get_meta("room").name) != "kitchen":
			continue
		if String(b.name).begins_with("stove"):
			stove_beh = b
		elif String(b.name).begins_with("range_hood"):
			hood_beh = b
		elif String(b.name).begins_with("mantel_clock"):
			k_clock = b
	t.check("the kitchen has a gas stove behaviour, range hood behaviour and local-time sunburst clock",
			stove_beh != null and hood_beh != null and k_clock != null)
	if k_clock:
		k_clock.show_time({"hour": 15, "minute": 0, "second": 0})
		var h_deg := rad_to_deg(k_clock.hand_angle(k_clock.hour_hand, k_clock._hour_rest))
		t.check("the kitchen sunburst clock points to three at 15:00 (%.1f deg)" % h_deg, absf(h_deg - 90.0) < 2.0)
		k_clock.show_time(Time.get_time_dict_from_system())

	if hood_beh:
		var h_light: PushButton = t._button("moving hood light button", "kitchen")
		var h_fan: PushButton = t._button("moving hood fan button", "kitchen")
		if h_light and h_fan:
			await t._press(h_light)
			await t._press(h_fan)
			t.check("the range hood's work light and exhaust blower switch on",
					hood_beh.light_on and hood_beh.fan_on and Fire.hood_suction_at != Vector3.INF)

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
		t.check("twisted, the dial clicks one position round and ignites the front-left gas burner (%s, %.0f degrees)" % [clicks, rad_to_deg(dial.angle)],
				clicks.size() == 1 and absf(absf(rad_to_deg(dial.angle)) - 30) < 1 and stove_beh != null and stove_beh.burner_levels[0] > 0.0)
		if stove_beh:
			# Hold the left hand directly in the lit burner flame to test hand singeing & soot smudge!
			var burner_pos: Vector3 = stove_beh.burner_roots[0].global_position + Vector3(0.0, 0.03, 0.0)
			await t._go(t.left, burner_pos - Hands.GRIP, 8)
			await t._frames(55)
			var singe_after: float = float(t.app.player.hand_singe.get(t.left, 0.0))
			t.check("holding a VR hand in a lit gas burner singes the fingers with a soot smudge (singe=%.2f)" % singe_after,
					singe_after > 0.15)

			# Now turn on the kitchen cold tap and hold the singed hand under the running stream:
			# it must physically divert the water off the tilted fingers AND wash the soot away!
			if tap_beh != null:
				var stream: Water = tap_beh.water
				stream.flow = 0.85
				var spout_pt: Vector3 = stream.global_position
				t.left.global_basis = Basis(Vector3.FORWARD, deg_to_rad(25.0))
				await t._go(t.left, spout_pt + Vector3(0.0, -0.10, 0.0) - t.left.global_basis * Hands.PALM, 8)
				await t._frames(15)
				t.check("putting a VR hand under running tap water physically diverts the stream off the fingers and washes off soot (diverted=%s, singe %.2f -> %.2f)" % [stream.diverted, singe_after, float(t.app.player.hand_singe.get(t.left, 0.0))],
						stream.diverted and stream._runoff_column.visible and float(t.app.player.hand_singe.get(t.left, 0.0)) < singe_after)
				t.left.global_basis = Basis.IDENTITY
				stream.flow = 0.0
				t.check("a shut tap stops its physics, splash and sound", not stream.is_physics_processing() and not stream._splash.emitting and not stream._sound.playing)
		await t._go(t.left, front + Vector3(0, 0.2, 0.4))

	var lever: PushButton = t._button("moving toaster lever", "kitchen")
	t.check("the toaster has a lever", lever != null)
	if lever:
		await t._press(lever)
		t.check("pushed down by a fingertip, the toaster's lever stays down (%.3f m)" % lever.depth, lever.stays and lever.depth > 0.03)

	# 6. Blender vortex, coffee maker brewing into carafe Vessel, dishwasher door/interlock/wash, and wide paper towel wiping puddles.
	var blender_b: Node = null
	var coffee_b: Node = null
	var dw_b: Node = null
	var paper_b: Node = null
	for b: Node in t.app.house.behaviours:
		if not b.has_meta("room") or String(b.get_meta("room").name) != "kitchen":
			continue
		var sp: String = b.get_script().resource_path
		if sp.ends_with("/blender.gd"):
			blender_b = b
		elif sp.ends_with("/coffee_maker.gd"):
			coffee_b = b
		elif sp.ends_with("/dishwasher.gd"):
			dw_b = b
		elif sp.ends_with("/paper_roll.gd"):
			paper_b = b

	t.check("the kitchen has its blender, coffee maker, dishwasher and wide paper towel roll behaviours",
			blender_b != null and coffee_b != null and dw_b != null and paper_b != null)
	if blender_b:
		var b_btn: PushButton = t._button("moving blender button", "kitchen")
		if b_btn:
			await t._press(b_btn)
			await t._frames(6)
			t.check("pressing the blender button spins its smoothie vortex", blender_b.running and blender_b._vortex.visible)
			await t._press(b_btn)
			t.check("pressing it again stops the blender", not blender_b.running)

	if coffee_b and coffee_b.pot_vessel:
		var c_btn: PushButton = t._button("moving coffee switch", "kitchen")
		if c_btn:
			var before_coffee: float = coffee_b.pot_vessel.water
			await t._press(c_btn)
			await t._frames(48)
			t.check("switching on the coffee maker drips dark coffee into the glass carafe Vessel (%.3f -> %.3f L)" % [before_coffee, coffee_b.pot_vessel.water],
					coffee_b.brewing and coffee_b.pot_vessel.water > before_coffee + 0.01)
			await t._press(c_btn)

	if dw_b:
		var dw_btn: PushButton = t._button("moving dishwasher button", "kitchen")
		dw_b.set_door_open(true)
		if dw_btn:
			await t._press(dw_btn)
			t.check("the dishwasher interlock refuses to run while its door is open", not dw_b.running)
			dw_b.set_door_open(false)
			await t._press(dw_btn)
			await t._frames(6)
			t.check("shutting the dishwasher door and pressing Start runs the hot-water wash cycle", dw_b.running and dw_b.runs == 1)
			dw_b.time_left = 0.05
			await t._frames(8)
			t.check("completing the wash cycle stops the dishwasher cleanly", not dw_b.running)

	if paper_b:
		t.check("the kitchen paper towel roll is full towel width (%.2f m > 0.22 m)" % paper_b.wide, paper_b.wide > 0.22)
		var tip_pt: Vector3 = paper_b.end.part.global_position
		await t._go(t.left, tip_pt, 8)
		await t._grip(t.left, true)
		await t._go(t.left, tip_pt + Vector3(0.0, -0.075, 0.36), 8)
		await t._frames(4)
		t.check("a sharp tug tears a wide loose paper towel sheet into your hand", not paper_b.pieces.is_empty())
		if not paper_b.pieces.is_empty():
			var towel := paper_b.pieces.back() as PaperTowel
			t.check("the kitchen towel has a folded sheet with real depth",
					towel != null and towel.holder == t.left and PaperTowel.folded_mesh().get_aabb().size.y > 0.035)
			var puddle := Water.place_puddle(t.get_tree().current_scene, Vector3(6.4, 0.003, -2.2), 0.35, Water.AMBER)
			# The same floor sheet still holds the broken bottle from the earlier check.
			var wiped_before := WaterDrain.total_wiped_litres
			var start_w: float = puddle.water
			# Lift clear of the dish rack and reach around the north chair.
			var beside_chair := Vector3(6.71, 0.19, -2.75)
			await t._go(t.left, Vector3(6.7, 1.11, -3.24), 24)
			await t._go(t.left, beside_chair, 18)
			await t._frames(120)
			t.check("the towel leaves the floor alone until it touches the spill",
					absf(WaterDrain.total_wiped_litres - wiped_before) < 0.001)
			await t._go(t.left, Vector3(6.4, 0.04, -2.2), 12)
			await t._frames(18)
			var left_w: float = puddle.water if is_instance_valid(puddle) else 0.0
			var wiped := WaterDrain.total_wiped_litres - wiped_before
			t.check("one touch picks up a whole 350 ml spill and leaves the separate spill (%.3f L wiped)" % wiped,
					absf(wiped - 0.35) < 0.001 and absf(start_w - left_w - wiped) < 0.001)
			await t._go(t.left, beside_chair, 12)
			await t._go(t.left, Vector3(6.71, 1.0, -2.75), 18)
			var table := Vector3(6.14, 0.75, -1.9)
			var pool := Water.place_puddle(t.get_tree().current_scene, table, 0.2, Water.COLOUR)
			await t._go(t.left, table + Vector3.UP * 0.23, 18)
			await t._go(t.left, table + Vector3.UP * 0.06, 6)
			await t._frames(15)
			t.check("the same towel picks up another 200 ml from the kitchen table",
					not is_instance_valid(pool) and towel != null and absf(towel.soaked - 0.55) < 0.001
					and absf(WaterDrain.total_wiped_litres - wiped_before - 0.55) < 0.001)
		await t._grip(t.left, false)

	# 6b. The shell of the 2026-12-08 review: real cupboards, a real dishwasher, oven and microwave, a spout a hand can swing.
	await _shell_checks(t, dw_b)
	await _working_checks(t, heard, tap_beh, dw_b, coffee_b)

	# 7. Tidying resets bottles, puddles, microwave, toaster and cupboards cleanly.
	t.app.grabber.release_all()
	t.app.house.tidy()
	await t._frames(5)
	t.check("tidying the kitchen restores every broken bottle, clears puddles and resets the microwave",
			t.get_tree().get_nodes_in_group(Water.PUDDLES).is_empty()
			and (mw == null or (not mw.running and mw.readout.text == House.time_text(t.app.house.time_dict())))
			and (fridge_beh == null or fridge_beh.bottles.all(func(b: Bottle) -> bool: return b.sealed and not b.jagged and not b.carried.broken and absf(b.vessel.water - Bottle.CAPACITY) < 0.001)))
	t.get_tree().node_added.disconnect(listen)
	if mw:
		await _somebody_waits(t, mw)
	if fridge_beh:
		await _remarks(t, fridge_beh)
		await _cold_air(t, fridge_beh)


# With episodes somebody waits beside the microwave through the first of every four long runs, and calls the end
# as the bell rings.
func _somebody_waits(t: Node, mw: Node) -> void:
	var him: Node = mw.hungry
	t.check("without episodes nobody waits by the microwave", not await _long_run(t, mw, 20.0))
	mw.tidy()
	him.lend(["res://sounds/cooler_hum.ogg"])   # 30 s
	t.check("nor through a run of 12 seconds", not await _long_run(t, mw, 12.0))
	mw._press_pad_key("stop")
	t.check("but through a longer one somebody does", await _long_run(t, mw, 20.0))
	t.check("beginning so that his bing meets the bell (%.2f s before it)" % mw.time_left, await Spoken.begins(t, him, 1)
			and absf(mw.time_left - mw.BING) < 0.15)
	mw._on_start_pressed(null)
	t.check("more time on the clock silences him", mw.running and not him.talking())
	mw._press_pad_key("stop")
	for i in 3:
		t.check("long run %d after it he misses" % (i + 1), not await _long_run(t, mw, 20.0))
		mw._press_pad_key("stop")
	t.check("the next one he is there again", await _long_run(t, mw, 20.0) and await Spoken.begins(t, him, 1))
	mw.time_left = 0.02
	await t._frames(4)
	t.check("the bell doesn't cut him off", not mw.running and mw.readout.text == "END" and him.talking())
	mw._on_eject_pressed(null)
	t.check("opening the door does", mw.door_is_open() and not him.talking() and await Spoken.quiet(t, him))
	t.app.house.tidy()
	await t._frames(4)
	t.check("the first long run after tidying has him again", await _long_run(t, mw, 20.0))
	mw.tidy()
	t.check("and tidying silences him", not him.talking() and await Spoken.quiet(t, him))
	him.lend([])


# A run of that many seconds, taken on to where he would begin. Gives back whether he does.
func _long_run(t: Node, mw: Node, seconds: float) -> bool:
	mw.typed_digits = str(int(seconds))
	mw._on_start_pressed(null)
	mw.time_left = mw.BING + 0.02
	mw._ran = seconds - mw.time_left
	await t._frames(4)
	return mw.hungry.talking()


# With episodes, one remark over a drink and then none for some minutes, but a round of three gets its song.
func _remarks(t: Node, fridge: Node) -> void:
	var bottles: Array[Bottle] = fridge.bottles
	bottles[0].uncap()
	var said := {}
	for group: String in DrinkTalk.GROUPS:
		said[group] = DrinkTalk._voice(t.app, group)
	var none := func() -> bool: return said.values().all(func(voice: Node) -> bool: return not voice.talking())
	t.check("without episodes nobody remarks on a bottle", none.call())
	for group: String in said:
		said[group].lend([Spoken.CLIP, Spoken.CLIP])
	t.app.house.tidy()
	await t._frames(3)
	bottles[0].uncap()
	t.check("with them the cap comes off first", said.cap.talking() and not said.cap.player.playing)
	t.check("and then somebody remarks on it, from the bottle", await Spoken.begins(t, said.cap, 1)
			and said.cap.player.global_position.distance_to(bottles[0].body.global_position) < 0.2)
	await Spoken.quiet(t, said.cap)
	bottles[1].uncap()
	t.check("nobody remarks on the next one", none.call())
	bottles[2].uncap()
	t.check("the third of a round gets the song", said.song.talking() and not said.cap.talking() and await Spoken.begins(t, said.song, 1))
	await Spoken.quiet(t, said.song)
	for i in [3, 4, 5]:
		bottles[i].uncap()
	t.check("and the round after it nothing", none.call())

	# Broken: only with beer in it.
	t.app.house.tidy()
	await t._frames(3)
	for i in [0, 1]:
		bottles[i].carried.knock_free()
		bottles[i].body.global_position = Vector3(7.35, 0.5, -1.2 + 0.3 * i)
	bottles[0].uncap()
	DrinkTalk.tidy(t.app)
	bottles[0].vessel.water = 0.0
	bottles[0].carried.shatter()
	await t._frames(3)
	t.check("an empty bottle breaks without a word", bottles[0].carried.broken and none.call())
	bottles[1].carried.shatter()
	await t._frames(3)
	t.check("a full one is mourned, after the crash", said.spill.talking() and not said.spill.player.playing and await Spoken.begins(t, said.spill, 1))

	# A toast: one bottle in each hand, knocked together.
	t.app.house.tidy()
	await t._frames(3)
	var door: Hinge = fridge._fridge_hinge
	door.set_angle(deg_to_rad(95.0))
	door.opened.emit()
	await t._frames(5)
	var middle := Vector3(6.2, 1.25, -0.75)
	for i in [0, 1]:
		var hand: XRController3D = [t.left, t.right][i]
		var b: Bottle = bottles[i]
		await t._go(hand, middle + Vector3(-0.2 + 0.4 * i, 0, 0))
		b.carried.knock_free()
		b.body.global_transform = Transform3D(Basis.IDENTITY, hand.global_position)
		await t._grip(hand, true)
	t.check("a bottle in each hand", bottles[0].carried.holder == t.left and bottles[1].carried.holder == t.right and none.call())
	t._go(t.left, middle + Vector3(-0.02, 0, 0), 9)
	await t._go(t.right, middle + Vector3(0.02, 0, 0), 9)
	t.check("knocked together they get a toast", said.toast.talking() and await Spoken.begins(t, said.toast, 1)
			and not bottles[0].carried.broken and not bottles[1].carried.broken)
	await t._go(t.left, middle + Vector3(-0.25, 0, 0))
	await t._grip(t.left, false)
	await t._grip(t.right, false)

	# The last bottle out of the pack.
	t.app.house.tidy()
	await t._frames(3)
	door.set_angle(deg_to_rad(95.0))
	door.opened.emit()
	await t._frames(5)
	for i in range(1, 6):
		bottles[i].carried.knock_free()
		bottles[i].body.global_position = Vector3(6.2, 0.3, -3.6 + 0.3 * i)
	fridge.pack._weigh()
	t.check("nobody remarks while there is one left in the pack", fridge.pack._left == 1 and none.call())
	var last := bottles[0].body.global_position
	await t._go(t.left, last + Vector3(-0.35, 0, 0))
	await t._go(t.left, last)
	await t._grip(t.left, true)
	t.check("the last one leaves it empty, and somebody says so", bottles[0].carried.holder == t.left and fridge.pack._left == 0
			and said.empty.talking() and await Spoken.begins(t, said.empty, 1))
	await t._go(t.left, last + Vector3(-0.4, 0.1, 0))
	await t._grip(t.left, false)
	t.app.house.tidy()
	t.check("tidying silences them all", none.call() and await Spoken.quiet(t, said.empty))

	# No room has a can yet, so one is made here.
	var tin := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.033
	shape.bottom_radius = 0.033
	shape.height = 0.122
	tin.mesh = shape
	t.app.house.add_child(tin)
	tin.global_position = middle
	tin.set_meta("carried", Carried.make(tin, t.app.house.get_node("Solids"), {"tag": "grabbable", "kind": "prop", "material": "metal", "mass": 0.38}))
	var can: Node = load("res://behaviours/soda_can.gd").new()
	t.app.house.add_child(can)
	can.setup(tin, t.app)
	can.open_can()
	t.check("an opened can fizzes, and is remarked on", said.cola.talking() and not said.cola.player.playing and await Spoken.begins(t, said.cola, 1))
	can.tidy()
	t.check("until it is tidied", none.call())
	for group: String in said:
		said[group].lend([])
	can.queue_free()
	tin.get_meta("carried").body.queue_free()
	tin.queue_free()
	await t._frames(3)


# With episodes somebody enjoys the cold when a hand has opened both doors of the fridge wide. One open door is for
# a bottle.
func _cold_air(t: Node, fridge: Node) -> void:
	var voice: Node = fridge.voice
	var lower: Hinge = fridge._fridge_hinge
	var upper: Hinge = fridge._freezer_hinge
	t.app.house.tidy()
	await t._frames(3)
	await _by_hand(t, lower, 0.0, 85.0)
	await _by_hand(t, upper, 0.0, 85.0)
	t.check("both doors of the fridge open wide by hand (%.0f and %.0f degrees)" % [rad_to_deg(lower.angle()), rad_to_deg(upper.angle())],
			lower.angle() > fridge.WIDE and upper.angle() > fridge.WIDE)
	t.check("without episodes that is all", not voice.talking() and voice.said == 0)
	t.app.house.tidy()
	await t._frames(3)
	voice.lend([Spoken.LONG, Spoken.LONG])
	await _by_hand(t, lower, 0.0, 85.0)
	t.check("one open door gets no remark", lower.angle() > fridge.WIDE and not voice.talking())
	await _by_hand(t, upper, 0.0, 85.0)
	t.check("both get one, a moment after the doors", voice.talking() and not voice.player.playing)
	t.check("from inside the fridge", await Spoken.begins(t, voice, 1) and fridge._cooler_box.grow(0.05).has_point(voice.player.global_position))
	await _by_hand(t, upper, 85.0, 80.0)
	t.check("a hand on a door ends it, and then it is quiet for some time", voice.pause >= 60.0 and not voice.talking() and await Spoken.quiet(t, voice))
	voice._quiet_until = 0.0   # that time is over
	await _by_hand(t, upper, 80.0, 85.0)
	t.check("after that comes the next", await Spoken.begins(t, voice, 2))
	lower.set_angle(0.0)
	lower.shut.emit()
	t.check("a door that falls shut ends it", not voice.talking() and await Spoken.quiet(t, voice))
	lower.set_angle(deg_to_rad(85.0))
	lower.opened.emit()
	voice._quiet_until = 0.0
	t.check("a door that opens by itself starts nothing", not voice.talking())
	fridge.supply_changed(false)
	await _by_hand(t, upper, 85.0, 80.0)
	t.check("nor does a fridge without power", not voice.talking())
	fridge.supply_changed(true)
	await _by_hand(t, upper, 80.0, 85.0)
	t.check("with power again it does", await Spoken.begins(t, voice, 1))
	fridge.supply_changed(false)
	t.check("until the power goes", not voice.talking() and await Spoken.quiet(t, voice))
	fridge.supply_changed(true)
	voice._quiet_until = 0.0
	await _by_hand(t, upper, 85.0, 80.0)
	await Spoken.begins(t, voice, 2)
	t.app.house.tidy()
	t.check("tidying shuts the doors and silences it", not voice.talking() and await Spoken.quiet(t, voice) and voice.number == 0
			and absf(lower.angle()) < 0.01 and absf(upper.angle()) < 0.01)
	voice.lend([])


# A hand takes a door of the fridge near its free edge and swings it, from so many degrees to so many.
func _by_hand(t: Node, door: Hinge, from: float, to: float) -> void:
	var part := door.part as MeshInstance3D
	var box := part.mesh.get_aabb()
	var pivot := part.global_transform.affine_inverse() * door._pivot
	var edge := box.position.z + 0.04 if absf(pivot.z - box.end.z) < absf(pivot.z - box.position.z) else box.end.z - 0.04
	var shut_at: Vector3 = Transform3D(Basis(door._axis, -door.angle()), Vector3.ZERO) * (part.to_global(Vector3(box.position.x, box.get_center().y, edge)) - door._pivot) + door._pivot
	var now: Vector3 = door._pivot + Basis(door._axis, deg_to_rad(from)) * (shut_at - door._pivot)
	await t._go(t.left, now + Vector3(-0.25, 0, 0))
	await t._go(t.left, now)
	await t._grip(t.left, true)
	t.check("a hand has the %s" % part.name, door.holder == t.left)
	await t._swing(t.left, door, shut_at, to, from)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(-0.25, 0, 0))


# Move the sealed bottle between physics ticks. The drink follows the same
# transforms as a real pickup, without disturbing its seat or spilling any.
func _bottle_contents(t: Node, bottle: Bottle) -> void:
	var v := bottle.vessel
	var drink := bottle._drink
	var start := bottle.prop.transform
	var dt := 1.0 / 72.0
	t.check("the sealed beer is inside the glass, with air in the neck",
			drink.visible and not v._surface.visible and bottle.prop.get_node_or_null("InkHull") == null
			and drink._plane.w > 0.04 and drink._plane.w < 0.085)
	for i in 8:
		bottle.prop.position.x += 0.001 * (i + 1)
		v._process(dt)
	var trailing := drink._plane.x
	var rebound := 0.0
	for i in 35:
		v._process(dt)
		rebound = minf(rebound, drink._plane.x)
	t.check("the surface climbs the trailing side and rebounds after a stop",
			trailing > 0.04 and rebound < -0.03)
	bottle.prop.basis = Basis(Vector3.RIGHT, PI * 0.5)
	for i in 320:
		v._process(dt)
	t.check("sideways beer settles level with gravity, stays sealed and sleeps",
			drink._plane.z < -0.999 and drink._plane.w > 0.015 and drink._plane.w < 0.030
			and v._resting and v.water == Bottle.CAPACITY)
	bottle.prop.transform = start
	for i in 320:
		v._process(dt)
	t.check("the upright beer settles back to the original fill",
			v._resting and drink._plane.y > 0.999 and drink._plane.w > 0.04)


# Use both tracked poses and the ordinary Grabber, including the narrow lift
# between the cardboard lip and the shelf above it.
func _six_pack(t: Node, fridge: Node) -> void:
	var pack: Carried = fridge.pack.carried
	var carton := pack.looks as MeshInstance3D
	var label := fridge.bottles[0].prop.get_node("Label").material_override as StandardMaterial3D
	t.check("all six bottles share their label", fridge.bottles.all(func(b: Bottle) -> bool:
		return b.prop.get_node("Label").material_override == label))
	if FileAccess.file_exists(Bottle.GAME_LABEL):
		var print_mat := carton.get_surface_override_material(1) as StandardMaterial3D if carton.mesh.get_surface_count() > 1 else null
		t.check("the carrier and bottles have the local print or a custom bottle wrap",
				print_mat != null and print_mat.albedo_texture != null and label.albedo_texture != null
				and label.uv1_scale.y == 2.0 and (label.uv1_scale.x == 1.0 or
				(label.uv1_scale.x == 2.0 and label.albedo_texture == print_mat.albedo_texture)))
	else:
		t.check("without the game print the carrier keeps its painted six", carton.mesh.get_surface_count() == 1)
	var door: Hinge = fridge._fridge_hinge
	var home := pack.body.global_position
	var full := pack.body.mass
	var handle: Vector3 = home + Vector3.UP * fridge.pack.GRIP_Y
	var seated := func() -> int:
		return pack.riders.filter(func(r: Carried) -> bool: return r.seat == pack).size()
	t.check("six full bottles rest on the cardboard base", seated.call() == 6
			and absf(full - (6 * (Bottle.EMPTY_MASS + Bottle.CAPACITY) + fridge.pack.MASS)) < 0.001
			and pack.riders.all(func(r: Carried) -> bool:
				return absf(r.body.global_position.y + r.box.position.y - home.y - fridge.pack.FLOOR) < 0.0001))
	# Pose a bottle over an occupied cell without advancing physics. Its
	# neighbour must block the snap even when perfectly centred.
	var loose: Bottle = fridge.bottles[0]
	var start := loose.body.global_transform
	loose.carried.knock_free()
	loose.body.global_position = fridge.bottles[1].body.global_position + Vector3.UP * 0.06
	fridge.pack._replace(t.left, loose)
	t.check("a second bottle cannot snap into an occupied pocket", loose.carried.seat == null)
	loose.body.global_transform = start
	fridge.pack._replace(t.left, loose)
	t.check("the original free pocket still accepts the bottle", loose.carried.seat == pack)
	for hand in [t.left, t.right]:
		for r in pack.riders:
			hand.global_position = r.body.global_position + Vector3.UP * 0.062
			t.check("%s can select %s without taking its neighbour" % [hand.name, r.looks.name],
					t.app.grabber.nearest(hand) == r)
		hand.global_position = handle + Vector3.LEFT * 0.55
	await t._go(t.right, handle + Vector3.LEFT * 0.35, 16)
	await t._go(t.right, handle, 20)
	await t._grip(t.right, true)
	await t._go(t.right, handle + Vector3.UP * 0.055, 12)
	await t._go(t.right, handle + Vector3(-0.56, 0.055, 0), 42)
	await t._go(t.right, handle + Vector3(-0.56, 0.37, 0), 25)
	await t._frames(8)
	var moved := home.distance_to(pack.body.global_position)
	t.check("a hand draws the six-pack out by its handle with six bottles aboard (%.3f m)" % moved,
			pack.holder == t.right and moved > 0.58 and seated.call() == 6
			and pack.riders.all(func(r: Carried) -> bool: return r.body.global_position.distance_to(r._place().origin) < 0.002))
	door.set_angle(0.0)
	door.shut.emit()
	t.check("the loaded carrier stays visible outside the shut fridge", pack.looks.visible
			and pack.riders.all(func(r: Carried) -> bool: return r.looks.visible))
	var bottle: Bottle = fridge.bottles[0]
	var grip := bottle.body.global_position + Vector3.UP * 0.056
	await t._go(t.left, grip + Vector3.LEFT * 0.22, 15)
	await t._go(t.left, grip, 16)
	await t._grip(t.left, true)
	await t._go(t.left, grip + Vector3.UP * 0.15, 22)
	await t._frames(5)
	t.check("the other hand lifts just one sealed bottle and the carrier is lighter (%.3f kg)" % pack.body.mass,
			bottle.carried.holder == t.left and pack.holder == t.right and bottle.sealed
			and seated.call() == 5 and absf(full - bottle.body.mass - pack.body.mass) < 0.001)
	await t._go(t.left, grip + Vector3.UP * 0.045, 20)
	await t._frames(8)
	await t._grip(t.left, false)
	await t._frames(5)
	t.check("a gentle upright return settles into the empty pocket (%d aboard)" % seated.call(),
			bottle.carried.seat == pack and seated.call() == 6 and absf(pack.body.mass - full) < 0.001)
	await t._go(t.left, grip + Vector3.LEFT * 0.32, 12)
	for i in 60:
		t.right.global_basis = Basis(Vector3.FORWARD, PI * (i + 1) / 60.0)
		await t.get_tree().physics_frame
	await t._frames(8)
	t.check("turning the carrier upside down lets the bottles fall free",
			pack.body.global_basis.y.y < -0.7 and seated.call() == 0 and absf(pack.body.mass - fridge.pack.MASS) < 0.001)
	await t._grip(t.right, false)
	t.right.global_basis = Basis.IDENTITY
	await t._frames(2)
	t.app.house.tidy()
	await t._frames(3)
	t.check("tidying restores a loaded six-pack on the original shelf behind the shut door",
			seated.call() == 6 and not pack.looks.visible and pack.body.global_position.is_equal_approx(home)
			and pack.riders.all(func(r: Carried) -> bool: return not r.looks.visible and r.body.global_position.distance_to(r._place().origin) < 0.0001))


# Review cards 27, 31, 35, 40, 41 and 47: what the kitchen's machines do.
func _working_checks(t: Node, heard: Array[String], tap_beh: Node, dw_b: Node, coffee_b: Node) -> void:
	var room: Node3D = t.app.house.get_node("kitchen")
	var space: PhysicsDirectSpaceState3D = room.get_world_3d().direct_space_state

	# Card 27: the dishwasher runs only with its door shut. Opened part way through, it holds; shut, it goes on.
	var dw_door: Hinge = t._holdable("moving dishwasher door", "kitchen")
	var dw_btn: PushButton = t._button("moving dishwasher button", "kitchen")
	var cold: Knob = t._holdable("moving tap cold", "kitchen")
	var nozzle := room.find_child("moving spout nozzle", true, false) as Node3D
	var mug: Carried = t._holdable("Loose blue mug", "kitchen")
	var box: Carried = t._holdable("Loose cereal box", "kitchen")
	t.check("the kitchen has what these checks work: the dishwasher's button, the tap's cold handle and nozzle, a mug, the cereal box, the brewer and its pot",
			dw_b != null and dw_door != null and dw_btn != null and tap_beh != null and cold != null and nozzle != null and mug != null and box != null
			and coffee_b != null and coffee_b.pot_vessel != null)
	if dw_b and dw_door and dw_btn:
		dw_b.tidy()
		await t._press(dw_btn)
		dw_b.time_left = 3.0
		await t._frames(6)
		var tub: AABB = (dw_b.prop as Node3D).global_transform * dw_b.TUB
		t.check("the running dishwasher's sound comes from inside its own tub", dw_b.running and tub.has_point(dw_b._pump_sound.global_position))
		dw_door.set_angle(deg_to_rad(30.0))
		await t._frames(4)
		var held: float = dw_b.time_left
		await t._frames(30)
		t.check("opening its door part way through holds the wash (%.2f s left, then %.2f)" % [held, dw_b.time_left],
				not dw_b.running and dw_b.paused and held > 2.5 and is_equal_approx(held, dw_b.time_left) and not dw_b._pump_sound.playing)
		dw_door.set_angle(0.0)
		await t._frames(20)
		t.check("shut again, it carries on from where it was (%.2f s left)" % dw_b.time_left,
				dw_b.running and not dw_b.paused and dw_b.time_left < held and dw_b.time_left > held - 1.0 and dw_b.runs == 2)
		await t._press(dw_btn)
		t.check("its button stops a wash that is running", not dw_b.running and not dw_b.paused)
		dw_b.tidy()

	# Card 31: mirrored US handles (hot left CCW, cold right CW), straight-ahead centered spout pivoting left and right.
	var spout: Hinge = t._holdable("moving spout", "kitchen")
	var hot: Knob = t._holdable("moving tap hot", "kitchen")
	if tap_beh and spout and nozzle and cold and hot:
		spout.tidy()   # as "Tidy the room" does it: first every hinge, then the tap
		tap_beh.tidy()
		await t._frames(2)
		t.check("the kitchen spout waits over a basin, not over the bar between the two",
				tap_beh.basins.any(func(basin: Vessel) -> bool: return is_finite(basin.catches(tap_beh.water.global_position))))
		spout.set_angle(0.0)
		await t._frames(2)
		t.check("the kitchen sink's spout points straight ahead with no sideways Z-offset, and its hot (left, CCW) and cold (right, CW) taps are mirrored",
				absf(nozzle.global_position.x - spout.part.global_position.x) < 0.005
				and hot.part.global_position.x < spout.part.global_position.x and cold.part.global_position.x > spout.part.global_position.x
				and (hot.part.global_basis * hot.axis).y > 0.9 and (cold.part.global_basis * cold.axis).y < -0.9)
		var stream: Water = tap_beh.water
		var at: Vector3 = cold.part.global_position
		await t._go(t.right, at + Vector3(0, 0.2, 0.2), 10)
		await t._go(t.right, at, 10)
		await t._grip(t.right, true)
		var took: bool = cold.holder == t.right
		t.right.global_basis = Basis((cold.part.global_basis * cold.axis).normalized(), deg_to_rad(70.0))
		await t._frames(8)
		await t._grip(t.right, false)
		t.right.global_basis = Basis.IDENTITY
		await t._go(t.right, at + Vector3(0, 0.3, 0.3), 10)
		t.check("a hand turns the cold handle clockwise and the water runs (taken %s, %.0f degrees, flow %.2f)" % [took, rad_to_deg(cold.angle), stream.flow],
				took and stream.flow > 0.3)
		var worst := 0.0
		var landed := 0
		for degrees: float in [-40.0, 0.0, 40.0]:
			spout.set_angle(deg_to_rad(degrees))
			for basin: Vessel in tap_beh.basins:
				basin.water = 0.0
			await t._frames(12)
			var off: Vector3 = stream.global_position - nozzle.global_position
			worst = maxf(worst, Vector2(off.x, off.z).length())
			if stream._column.visible and tap_beh.basins.any(func(b: Vessel) -> bool: return b.water > 0.0):
				landed += 1
		t.check("swung left, middle and right, the stream leaves the nozzle (at most %.3f m from its middle) and lands in a basin (%d of 3)" % [worst, landed],
				worst < 0.012 and landed == 3)
		# Aimed straight ahead onto the middle sink divider (0 deg), water pools on the saddle and splits into BOTH basins:
		spout.set_angle(0.0)
		for basin: Vessel in tap_beh.basins:
			basin.water = 0.0
		await t._frames(18)
		t.check("aimed at the middle sink divider, water pools on the divider and splits into both basins simultaneously (west=%.3f L, east=%.3f L)" % [tap_beh.basins[0].water, tap_beh.basins[1].water],
				stream.split_active and stream._divider_pool.visible and stream._sheet_column.visible and stream._runoff_column.visible
				and tap_beh.basins[0].water > 0.01 and tap_beh.basins[1].water > 0.01)

		# Water hand-hit precision: touching with an extended visible fingertip diverts, while 4 cm clear of visible fingers misses!
		spout.set_angle(deg_to_rad(-36.0))
		await t._frames(4)
		var sp_pt: Vector3 = stream.global_position
		var tip_off: Vector3 = Hands.seen_bone(t.left, "Index_Tip") - t.left.global_position
		await t._go(t.left, sp_pt + Vector3(0.0, -0.09, 0.0) - tip_off, 6)
		await t._frames(6)
		var hit_on_finger: bool = stream.diverted
		await t._go(t.left, sp_pt + Vector3(0.045, -0.09, 0.045) - tip_off, 6)
		await t._frames(6)
		var hit_in_air_beside_finger: bool = stream.diverted
		t.check("water intercepts right on the visible VR finger mesh and does not trigger in empty air beside the finger (on=%s, beside=%s)" % [hit_on_finger, hit_in_air_beside_finger],
				hit_on_finger and not hit_in_air_beside_finger)

		# Chained multi-stage deflection:
		# (a) Hand 1 -> Hand 2 -> Offset Mug: left hand deflects the tap stream onto right hand below it,
		#     washing soot off the right hand too and steering the twice-deflected runoff into an offset mug!
		var plate: Carried = t._holdable("Loose plate front", "kitchen")
		var cup_v: Vessel = mug.looks.find_children("*", "Vessel", false, false)[0] if mug else null
		t.check("the kitchen dish rack has a loose ceramic plate and a mug vessel for chained water deflection",
				plate != null and cup_v != null)
		if plate and cup_v:
			mug.seat = null
			mug.body.freeze = true
			plate.seat = null
			plate.body.freeze = true
			cup_v.water = 0.0

			# Roll left palm so its palm normal tilts toward +X, sheeting water right (+X) off the left hand:
			t.left.global_basis = Basis(Vector3.BACK, deg_to_rad(28.0))
			var left_palm_off: Vector3 = Hands.seen_bone(t.left, "Middle_Proximal") - t.left.global_position
			await t._go(t.left, sp_pt + Vector3(0.0, -0.065, 0.0) - left_palm_off, 6)
			await t._frames(6)
			var stage1_mid: Vector3 = stream._fall_columns[1].global_position

			# Place singed right hand in the left hand's deflected runoff stream, tilted forward (+Z):
			t.app.player.hand_singe[t.right] = 0.32
			t.right.global_basis = Basis(Vector3.RIGHT, deg_to_rad(26.0))
			var right_palm_off: Vector3 = Hands.seen_bone(t.right, "Middle_Proximal") - t.right.global_position
			var r_target_y: float = sp_pt.y - 0.145
			var r_stream_pt: Vector3 = Water._point_at_y(
				stream._sheet_columns[0].global_position,
				stream.diverted_to,
				r_target_y
			)
			# Sample exact 3D line of stage-1 fall column at r_target_y:
			var s0_end: Vector3 = sp_pt
			for op_step in 1:
				var seg1_top: Vector3 = stream._fall_columns[1].global_transform * Vector3(0.0, 0.5, 0.0)
				var seg1_bot: Vector3 = stream._fall_columns[1].global_transform * Vector3(0.0, -0.5, 0.0)
				s0_end = Water._point_at_y(seg1_top, seg1_bot, r_target_y)
			r_stream_pt = s0_end
			await t._go(t.right, r_stream_pt - right_palm_off, 6)
			await t._frames(6)

			# Stand the empty blue mug right under the twice-deflected stream's mouth entry height!
			var mug_y: float = r_target_y - 0.13
			var f2_top: Vector3 = stream._fall_columns[2].global_transform * Vector3(0.0, 0.5, 0.0)
			var f2_bot: Vector3 = stream._fall_columns[2].global_transform * Vector3(0.0, -0.5, 0.0)
			var at_brim2: Vector3 = Water._point_at_y(f2_top, f2_bot, mug_y + cup_v.deep)
			var mug_pos := Vector3(at_brim2.x, mug_y, at_brim2.z)
			var cup_off: Vector3 = cup_v.global_position - mug.body.global_position
			mug.body.global_transform = Transform3D(Basis.IDENTITY, mug_pos - Vector3(cup_off.x, 0.0, cup_off.z))
			cup_v.water = 0.0
			await t._frames(24)
			var singe_r_after: float = float(t.app.player.hand_singe.get(t.right, 0.0))
			t.check("one hand deflects running water onto the second hand, which deflects that stream again into an offset mug while washing soot off the second hand (bounces=%d, stage1=%s, singe 0.32->%.2f, mug=%.3f L)" % [
					stream.deflection_count, stage1_mid, singe_r_after, cup_v.water],
					stream.diverted and stream.deflection_count == 2
					and stream.deflectors.size() == 2 and stream.deflectors[0] == t.left and stream.deflectors[1] == t.right
					and stream._fall_columns[2].visible and stream._sheet_columns[1].visible
					and singe_r_after < 0.25 and cup_v.water > 0.025)

			# (b) Solid Prop Deflection (Tilted Dinner Plate -> Offset Mug) + 3-Stage Mixed Chain (Left Hand -> Plate -> Right Hand):
			t.left.global_basis = Basis.IDENTITY
			t.right.global_basis = Basis.IDENTITY
			await t._go(t.left, sp_pt + Vector3(-0.35, 0.25, 0.35), 4)
			await t._go(t.right, sp_pt + Vector3(0.35, 0.25, 0.35), 4)
			await t._frames(4)

			var thin_ax: int = plate.box.size.min_axis_index()
			var local_n := Vector3.ZERO
			local_n[thin_ax] = 1.0
			var wanted_n := Vector3(sin(deg_to_rad(26.0)), cos(deg_to_rad(26.0)), 0.0).normalized()
			var plate_basis := Basis(Quaternion(local_n, wanted_n))
			var plate_origin := sp_pt + Vector3(0.01, -0.095, 0.0) - plate_basis * plate.box.get_center()
			plate.body.global_transform = Transform3D(plate_basis, plate_origin)
			mug.body.global_transform = Transform3D(Basis.IDENTITY, sp_pt + Vector3(-0.5, 0.0, 0.4))
			await t._frames(6)

			var plate_land: Vector3 = stream.diverted_to
			var plate_bounces: int = stream.deflection_count
			var mug_under_plate := Vector3(plate_land.x, sp_pt.y - 0.23, plate_land.z)
			var cup_off2: Vector3 = cup_v.global_position - mug.body.global_position
			mug.body.global_transform = Transform3D(Basis.IDENTITY, mug_under_plate - Vector3(cup_off2.x, 0.0, cup_off2.z))
			cup_v.water = 0.0
			await t._frames(24)
			t.check("a tilted ceramic dinner plate deflects tap water across its face and off its rim into an offset mug (bounces=%d, dx=%.3f m, mug=%.3f L)" % [
					plate_bounces, stream.diverted_to.x - sp_pt.x, cup_v.water],
					stream.diverted and stream.deflection_count == 1
					and stream.deflectors.size() == 1 and stream.deflectors[0] == plate.body
					and stream._sheet_columns[0].visible and stream._fall_columns[1].visible
					and stream.diverted_to.x > sp_pt.x + 0.04 and cup_v.water > 0.03)

			# (c) 3-stage mixed chain: Left Hand -> Tilted Dinner Plate -> Right Hand!
			mug.body.global_transform = Transform3D(Basis.IDENTITY, sp_pt + Vector3(-0.5, 0.0, 0.4))
			t.left.global_basis = Basis(Vector3.BACK, deg_to_rad(24.0))
			var lp_off3: Vector3 = Hands.seen_bone(t.left, "Middle_Proximal") - t.left.global_position
			await t._go(t.left, sp_pt + Vector3(0.0, -0.055, 0.0) - lp_off3, 4)
			await t._frames(4)
			var seg1_a: Vector3 = stream._fall_columns[1].global_transform * Vector3(0.0, 0.5, 0.0)
			var seg1_b: Vector3 = stream._fall_columns[1].global_transform * Vector3(0.0, -0.5, 0.0)
			var p3_hit := Water._point_at_y(seg1_a, seg1_b, sp_pt.y - 0.125)
			plate.body.global_transform = Transform3D(plate_basis, p3_hit - plate_basis * plate.box.get_center())
			await t._frames(4)
			var seg2_a: Vector3 = stream._fall_columns[2].global_transform * Vector3(0.0, 0.5, 0.0)
			var seg2_b: Vector3 = stream._fall_columns[2].global_transform * Vector3(0.0, -0.5, 0.0)
			var r3_hit := Water._point_at_y(seg2_a, seg2_b, sp_pt.y - 0.205)
			t.right.global_basis = Basis(Vector3.RIGHT, deg_to_rad(22.0))
			var rp_off3: Vector3 = Hands.seen_bone(t.right, "Middle_Proximal") - t.right.global_position
			await t._go(t.right, r3_hit - rp_off3, 4)
			await t._frames(6)
			t.check("three-stage mixed chain (left hand -> tilted plate -> right hand) deflects water across all three in sequence (bounces=%d, deflectors=%d)" % [
					stream.deflection_count, stream.deflectors.size()],
					stream.deflection_count == 3
					and stream.deflectors[0] == t.left and stream.deflectors[1] == plate.body and stream.deflectors[2] == t.right
					and stream._fall_columns[3].visible and stream._sheet_columns[2].visible)

			t.left.global_basis = Basis.IDENTITY
			t.right.global_basis = Basis.IDENTITY
			plate.body.freeze = false
			mug.body.freeze = false
			plate.tidy()
			mug.tidy()
			cup_v.tidy()

		await t._go(t.left, sp_pt + Vector3(0.0, 0.3, 0.4), 6)
		await t._go(t.right, sp_pt + Vector3(0.2, 0.3, 0.4), 6)
		tap_beh.tidy()
		spout.tidy()

	# Card 35: the oven heats up over time, and what is left in it gets hot.
	var stove: Node = room.find_child("stove", true, false).get_meta("behaviour")
	var rack: Slide = t._holdable("moving oven rack 1", "kitchen")
	if stove and rack and mug and box:
		var cup: Vessel = mug.looks.find_children("*", "Vessel", false, false)[0]
		cup.water = 0.1
		cup.set_meta("water_temp", 0.0)
		for thing: Carried in [mug, box]:
			thing.body.freeze = true   # held where it is put for the length of the check
		mug.body.global_transform = Transform3D(Basis.IDENTITY, rack.body.global_transform * Vector3(-0.15, 0.03, 0))
		box.body.global_transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), rack.body.global_transform * Vector3(0.12, 0.06, 0))
		await t._frames(3)
		t.check("a mug and a cereal box on the oven's rack are in the oven, and the stove top is not",
				stove.in_oven(cup.global_position) and stove.in_oven(box.body.global_transform * box.box.get_center())
				and not stove.in_oven(stove.burner_roots[0].global_position))
		stove.oven_dial.turn_to(deg_to_rad(120.0))
		stove._on_oven_dial(0)
		await t._frames(72)
		var warm: float = stove.oven_heat
		t.check("switched on, the oven is only a little warm after a second (%.2f) and nothing in it has scorched yet" % warm,
				stove.oven_on and warm > 0.02 and warm < 0.2 and float(box.get_meta("scorch_level", 0.0)) == 0.0)
		stove.oven_heat = 1.0
		await t._frames(72)
		t.check("hot, it warms the water in the mug (%.2f) and scorches the cereal box (%.2f)" % [float(cup.get_meta("water_temp", 0.0)), float(box.get_meta("scorch_level", 0.0))],
				float(cup.get_meta("water_temp", 0.0)) > 0.2 and float(box.get_meta("scorch_level", 0.0)) > 0.1)
		stove.oven_dial.turn_to(0.0)
		stove._on_oven_dial(0)
		await t._frames(72)
		t.check("switched off, it cools slowly (%.2f) and goes on cooling by itself" % stove.oven_heat,
				not stove.oven_on and stove.oven_heat < 1.0 and stove.oven_heat > 0.9 and stove.is_physics_processing())
		for thing: Carried in [mug, box]:
			thing.body.freeze = false
		stove.tidy()
		# Boiling on a lit stove burner drives visible surface boil bubbles on the water shader.
		cup.water = cup.holds * 0.6
		cup.set_meta("water_temp", 0.0)
		mug.body.freeze = true
		mug.body.global_transform = Transform3D(Basis.IDENTITY, stove.burner_roots[0].global_position + Vector3(0, 0.04, 0))
		stove.set_burner(0, 1.0)
		await t._frames(130)
		var surf_boil := float(cup._surface_mat.get_shader_parameter("boil")) if cup._surface_mat else 0.0
		t.check("water heated on a lit burner reaches a visible rolling boil (temp %.2f, shader boil %.2f)" % [float(cup.get_meta("water_temp", 0.0)), surf_boil],
				float(cup.get_meta("water_temp", 0.0)) > 0.7 and surf_boil > 0.5)
		mug.body.freeze = false
		stove.tidy()
		stove.tidy()

	# Card 40: the brewer's switch is the rocker the game drew, and the coffee leaves the filter basket over the pot.
	var c_btn: PushButton = t._button("moving coffee switch", "kitchen")
	t.check("the coffee maker's switch is a part of the game's own model", c_btn != null and c_btn.part is MeshInstance3D and not (c_btn.part as MeshInstance3D).mesh is PrimitiveMesh)
	if coffee_b and c_btn and coffee_b.pot_vessel:
		var maker := coffee_b.prop as MeshInstance3D
		var drip: Vector3 = coffee_b.water.global_position
		# What is drawn of the brewer straight above and straight below the drip: the basket's underside just above it, nothing of the brewer below it for 10 cm.
		var faces := maker.mesh.get_faces()
		var from: Vector3 = maker.global_transform.affine_inverse() * drip
		var above := INF
		var below := INF
		for i in range(0, faces.size(), 3):
			var hit_up: Variant = Geometry3D.ray_intersects_triangle(from + Vector3(0, -0.004, 0), Vector3.UP, faces[i], faces[i + 1], faces[i + 2])
			if hit_up != null:
				above = minf(above, (hit_up as Vector3).y - from.y)
			var hit_down: Variant = Geometry3D.ray_intersects_triangle(from + Vector3(0, -0.004, 0), Vector3.DOWN, faces[i], faces[i + 1], faces[i + 2])
			if hit_down != null:
				below = minf(below, from.y - (hit_down as Vector3).y)
		var lid: float = coffee_b.pot_vessel.catches(drip)
		t.check("the coffee leaves the underside of the filter basket, right over the pot (basket %.3f m above the drip, the brewer next %.3f m below it, the pot's mouth %.3f m below it)" % [above, below, drip.y - lid],
				absf(above) < 0.006 and below > 0.1 and lid > -INF and drip.y > lid)
		coffee_b.pot_vessel.tidy()
		await t._press(c_btn)
		await t._frames(48)
		var dark: Color = coffee_b.pot_vessel.liquid
		t.check("switched on by its rocker, it lights up and fills the pot with dark coffee (%.3f L, colour %s)" % [coffee_b.pot_vessel.water, dark.to_html(false)],
				coffee_b.brewing and coffee_b._switch_mat.albedo_color.is_equal_approx(coffee_b.SWITCH_ON) and coffee_b.pot_vessel.water > 0.01
				and dark.get_luminance() < 0.25 and coffee_b.water._column.visible and maker.is_ancestor_of(c_btn.part))
		await t._press(c_btn)
		t.check("pushed again, the rocker switches it off", not coffee_b.brewing and coffee_b.water.flow == 0.0)

	# Card 41: the toaster's lever goes straight down its slot, latches, and pops back up with its ding.
	var lever: PushButton = t._button("moving toaster lever", "kitchen")
	if lever:
		var toaster_b: Node = room.find_child("toaster", true, false).get_meta("behaviour")
		toaster_b.tidy()
		await t._frames(10)
		var up_at: Vector3 = lever.part.global_position
		var since := heard.size()
		await t._press(lever)
		await t._frames(6)
		var down_at: Vector3 = lever.part.global_position
		var sideways := Vector2(down_at.x - up_at.x, down_at.z - up_at.z).length()
		t.check("the toaster's lever goes straight down and latches (%.3f m down, %.4f m sideways)" % [up_at.y - down_at.y, sideways],
				lever.stays and up_at.y - down_at.y > 0.035 and up_at.y - down_at.y <= lever.travel and sideways < 0.0005)
		var toaster := room.find_child("toaster", true, false) as MeshInstance3D
		var base: float = (toaster.global_transform * toaster.mesh.get_aabb()).position.y
		t.check("latched, it is still inside its slot, which ends 3.6 cm above the toaster's base (its middle is %.3f m above the base)" % (down_at.y - base),
				down_at.y - base > 0.036 + 0.009)   # the lever is 18 mm tall
		toaster_b._timer.start(0.1)
		await t._frames(40)
		var bell: Array = heard.slice(since).filter(func(cue: String) -> bool: return cue in ["toaster_ding", "doorbell_ding"])
		var rings: float = Sounds.stream(bell[0]).get_length() / (1.0 if bell[0] == "toaster_ding" else 2.0) if not bell.is_empty() else 0.0
		t.check("done, it pops back up to where it was with its snap, and a bell rings for longer than the snap lasts (%s, %.2f s)" % [heard.slice(since), rings],
				not lever.stays and lever.part.global_position.distance_to(up_at) < 0.001 and "toaster_pop" in heard.slice(since) and "toaster_down" in heard.slice(since)
				and rings > 0.8 and rings > Sounds.stream("toaster_pop").get_length() * 2.0)

	# Card 47: the microwave's door is solid shut, a key on its pad still takes a fingertip, and idle it shows the house's time.
	var mw: Node = room.find_child("microwave", true, false).get_meta("behaviour")
	var mw_door: Hinge = t._holdable("moving microwave door", "kitchen")
	if mw and mw_door:
		mw.tidy()
		mw_door.tidy()
		await t._frames(3)
		var pane: Vector3 = mw_door.part.global_transform * (mw_door.part as MeshInstance3D).mesh.get_aabb().get_center()
		var poke := space.intersect_ray(PhysicsRayQueryParameters3D.create(pane + Vector3(-0.2, 0, 0), pane + Vector3(0.1, 0, 0), Layers.HAND_WORLD))
		t.check("a finger pushed at the shut microwave door is stopped by the door", not poke.is_empty() and poke.collider == mw_door.body)
		t.check("idle, the microwave shows the house's time (\"%s\")" % mw.readout.text, mw.readout.text == House.time_text(t.app.house.time_dict()))
		var start: PushButton = t._button("moving microwave start", "kitchen")
		await t._press(start)
		t.check("a fingertip on START still starts it, through the solid control column", mw.running)
		var glass_pane := mw_door.part.find_child("microwave door glass", false, false) as MeshInstance3D
		var glass_mat := glass_pane.material_override as BaseMaterial3D if glass_pane else null
		t.check("the microwave door has a see-through smoked glass window revealing the lit cavity",
				glass_pane != null and glass_mat != null and glass_mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and glass_mat.albedo_color.a < 0.40)
		mw.tidy()


# Review cards 27, 31, 35, 37, 47 and 48: what the kitchen is built of.
func _shell_checks(t: Node, dw_b: Node) -> void:
	var room: Node3D = t.app.house.get_node("kitchen")
	var space: PhysicsDirectSpaceState3D = room.get_world_3d().direct_space_state

	# Card 37: no cupboard door opens past a right angle, so none leans over its neighbour, and none hangs back to back with the next.
	var widest := 0.0
	var doors := 0
	for h: Holdable in t.get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Hinge and t._in_room(h.part, "kitchen") and (String(h.part.name).begins_with("base ") or String(h.part.name).begins_with("wall ")):
			doors += 1
			widest = maxf(widest, (h as Hinge).high)
	t.check("the kitchen's %d cupboard doors open to a right angle and no further (%.0f degrees)" % [doors, rad_to_deg(widest)], doors == 20 and widest < deg_to_rad(90.5))
	var corner_a: Hinge = t._holdable("base right door 1", "kitchen")
	var corner_b: Hinge = t._holdable("base east door 4", "kitchen")
	corner_a.set_angle(corner_a.high)
	corner_b.set_angle(corner_b.high)
	await t._frames(3)
	var box_a: AABB = corner_a.part.global_transform * (corner_a.part as MeshInstance3D).mesh.get_aabb()
	var box_b: AABB = corner_b.part.global_transform * (corner_b.part as MeshInstance3D).mesh.get_aabb()
	t.check("both doors by the counter corner stand wide open clear of each other", not box_a.grow(0.005).intersects(box_b))
	corner_a.tidy()
	corner_b.tidy()

	# Card 27: the dishwasher is hollow, its door folds down, and its racks come out only over the open door.
	var dw_door: Hinge = t._holdable("moving dishwasher door", "kitchen")
	var rack: Slide = t._holdable("moving dishwasher rack lower", "kitchen")
	var upper: Slide = t._holdable("moving dishwasher rack upper", "kitchen")
	t.check("the dishwasher has a hinged door and two sliding racks", dw_door != null and rack != null and upper != null)
	if dw_b and dw_door and rack and upper:
		t.check("its racks can't be taken through the shut door", not rack.enabled and not upper.enabled)
		dw_b.set_door_open(true)
		await t._frames(4)
		var top: Vector3 = dw_door.part.global_transform * (dw_door.part as MeshInstance3D).mesh.get_aabb().get_center()
		t.check("its door folds down flat, a hand's width off the floor (%.2f m)" % top.y, top.y > 0.08 and top.y < 0.2 and absf(rad_to_deg(dw_door.angle()) - 90.0) < 1.0)
		t.check("with the door down the racks can be taken", rack.enabled and upper.enabled)
		var front: Vector3 = rack.body.global_transform * Vector3(0, 0, 0.26)
		await t._go(t.left, front + Vector3(0, 0.05, 0.3), 10)
		await t._go(t.left, front, 10)
		await t._grip(t.left, true)
		await t._go(t.left, front + Vector3(0, 0, 0.4), 30)
		t.check("a hand pulls the lower rack out over the open door (%.2f m)" % rack.offset(), rack.holder == t.left and rack.offset() > 0.3)
		await t._grip(t.left, false)
		await t._go(t.left, front + Vector3(0, 0.6, 0.6), 10)
		var inside: Vector3 = rack.body.global_transform * Vector3(0, 0.03, 0)
		t.check("a thing set in the rack is in it, and rides with it", rack.holds(inside))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(inside + Vector3(0, 0.2, 0), inside + Vector3(0, -0.2, 0), Layers.MOVING))
		t.check("the rack has a floor things lie on", not hit.is_empty() and hit.collider == rack.body)
		# The door can't be lifted through a rack that is out: it stops against it, at once, however fast it comes.
		rack.set_offset(0.45)
		dw_door.set_angle(deg_to_rad(40.0))
		dw_b.racks.set_physics_process(true)   # set_angle and set_offset are test hooks and tell nobody
		await t.get_tree().physics_frame
		await t.get_tree().physics_frame
		t.check("lifted with the lower rack right out, the door is back on the rack in one step (%.1f degrees) and no part of the rack is in it" % rad_to_deg(dw_door.angle()),
				rad_to_deg(dw_door.angle()) > 85.0 and _clear_of(dw_door, rack) and rack.enabled)
		rack.set_offset(0.1)
		upper.set_offset(0.2)
		await t._frames(3)
		var stopped: float = dw_b.racks.stop()
		dw_door.set_angle(deg_to_rad(20.0))
		await t.get_tree().physics_frame
		await t.get_tree().physics_frame
		t.check("with the racks part way in it lifts further, as far as the nearest rack lets it (%.1f degrees), and is in neither" % rad_to_deg(dw_door.angle()),
				stopped < deg_to_rad(80.0) and stopped > deg_to_rad(30.0) and absf(dw_door.angle() - stopped) < deg_to_rad(1.0) and _clear_of(dw_door, rack) and _clear_of(dw_door, upper))
		rack.set_offset(0.3)   # a rack pulled out under the part-lifted door presses it down
		await t.get_tree().physics_frame
		await t.get_tree().physics_frame
		t.check("a rack pulled out under the lifted door presses it down (%.1f degrees)" % rad_to_deg(dw_door.angle()), dw_door.angle() > stopped + deg_to_rad(5.0) and _clear_of(dw_door, rack))
		rack.set_offset(0.0)
		upper.set_offset(0.0)
		await t._frames(3)
		dw_door.set_angle(deg_to_rad(40.0))
		await t._frames(3)
		t.check("the racks in, the door lifts freely and they can't be taken behind it", absf(rad_to_deg(dw_door.angle()) - 40.0) < 1.0 and not rack.enabled and not upper.enabled)
		dw_b.set_door_open(false)
		await t._frames(3)
		t.check("the dishwasher's door shuts", dw_door.angle() < deg_to_rad(1.0) and dw_door.low == 0.0)

	# Card 35: the oven is a hollow with racks and an element, not a block.
	var stove: Node = room.find_child("stove", true, false).get_meta("behaviour")
	var oven_door: Hinge = t._holdable("moving oven door", "kitchen")
	var oven_rack: Slide = t._holdable("moving oven rack 1", "kitchen")
	var element := room.find_child("oven element", true, false) as MeshInstance3D
	t.check("the oven has a door, two racks and a heating element",
			oven_door != null and oven_rack != null and t._holdable("moving oven rack 2", "kitchen") != null and element != null)
	if oven_door and oven_rack and element:
		t.check("what the stove heats is that element, not a block of its own", stove._oven_liner == element and stove.find_children("*", "MeshInstance3D", true, false).all(
				func(m: MeshInstance3D) -> bool: return not m.mesh is BoxMesh))
		var middle: Vector3 = element.global_position + Vector3(0, 0.25, 0)
		var through := space.intersect_ray(PhysicsRayQueryParameters3D.create(middle + Vector3(0, 0.2, 0), middle + Vector3(0, -0.1, 0), Layers.HAND_WORLD))
		t.check("the middle of the oven is empty space: a hand reaches in", through.is_empty())
		t.check("its racks stay in behind the shut door", not oven_rack.enabled)
		var oven_b: Node = room.find_child("oven", true, false).get_meta("behaviour")
		oven_door.set_angle(oven_door.high)
		oven_b.set_physics_process(true)   # a hand on the door wakes it; set_angle is a test hook and tells nobody
		await t._frames(6)
		t.check("the door down, a rack can be taken", oven_rack.enabled)
		oven_rack.set_offset(0.25)
		await t._frames(3)
		oven_door.set_angle(deg_to_rad(30.0))
		oven_b.set_physics_process(true)
		await t.get_tree().physics_frame
		await t.get_tree().physics_frame
		t.check("the oven door can't be lifted through a rack that is out: it stops on it (%.1f degrees)" % rad_to_deg(oven_door.angle()),
				rad_to_deg(oven_door.angle()) > 60.0 and _clear_of(oven_door, oven_rack))
		oven_rack.set_offset(0.0)
		await t._frames(3)
		oven_door.set_angle(deg_to_rad(30.0))
		await t._frames(3)
		t.check("the rack pushed in, the oven door lifts", absf(rad_to_deg(oven_door.angle()) - 30.0) < 1.0 and not oven_rack.enabled)
		var oven_back := (oven_door.part as MeshInstance3D).mesh
		t.check("the oven door has a back: it is not a hollow tray", range(oven_back.get_surface_count()).any(func(i: int) -> bool: return oven_back.surface_get_material(i).resource_name.begins_with("cap ")))
		stove.oven_dial.turn_to(deg_to_rad(120.0))
		stove._on_oven_dial(0)
		t.check("the oven on, its element glows", stove.oven_on and stove._oven_mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED)
		stove.tidy()
		oven_door.tidy()
		await t._frames(3)

	# Card 47: the microwave is solid all round. From the middle of its cavity, every way out meets something solid to a hand.
	var mw_prop := room.find_child("microwave", true, false) as MeshInstance3D
	var mw_door: Hinge = t._holdable("moving microwave door", "kitchen")
	mw_door.tidy()
	await t._frames(3)
	var mw_box: AABB = mw_prop.global_transform * mw_prop.mesh.get_aabb()
	var cavity: Vector3 = mw_box.get_center() + Vector3(0, 0.02, -0.05)   # north of the control column
	var open_ways: Array[String] = []
	for way: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var out := PhysicsRayQueryParameters3D.create(cavity, cavity + way * 0.3, Layers.HAND_WORLD)
		out.hit_from_inside = false
		out.hit_back_faces = true
		if space.intersect_ray(out).is_empty():
			open_ways.append(str(way))
	t.check("door shut, nothing gets into the microwave from any side (open: %s)" % [open_ways], open_ways.is_empty())
	var mw_back := (mw_door.part as MeshInstance3D).mesh
	t.check("the microwave door has a back: it is not a hollow tray", range(mw_back.get_surface_count()).any(func(i: int) -> bool: return mw_back.surface_get_material(i).resource_name.begins_with("cap ")))
	var column: Vector3 = mw_box.get_center() + Vector3(0, 0.0, 0.14)   # inside the control column, beside the cavity
	var into := PhysicsRayQueryParameters3D.create(column + Vector3(-0.3, 0, 0), column, Layers.HAND_WORLD)
	t.check("a finger pushed at the control column from the front is stopped", not space.intersect_ray(into).is_empty())

	# Card 31: a hand takes the spout by its arm, a hand's width from the pipe it turns on, and swings it.
	var spout: Hinge = t._holdable("moving spout", "kitchen")
	var arm := room.find_child("moving spout arm", true, false) as Node3D
	t.check("the tap has a spout with an arm", spout != null and arm != null)
	if spout and arm:
		spout.set_angle(0.0)   # it waits a little to one side
		await t._frames(2)
		var hold: Vector3 = arm.global_position + Vector3(0, 0, 0.04)   # past the arm's middle, 12 cm from the pipe
		await t._go(t.right, hold + Vector3(0, 0.15, 0.2), 10)
		await t._go(t.right, hold, 10)
		await t._grip(t.right, true)
		t.check("a hand on the spout's arm takes the spout", spout.holder == t.right)
		await t._swing(t.right, spout, hold, 45.0)
		await t._grip(t.right, false)
		await t._go(t.right, hold + Vector3(0, 0.3, 0.3), 10)
		await t._frames(20)
		var stream: Vector3 = (room.find_child("moving spout nozzle", true, false) as Node3D).global_position + Vector3(0, -0.12, 0)
		t.check("a hand in the falling water, 12 cm under the nozzle, is not on the spout (%.2f m off)" % spout.measure.call(stream), spout.measure.call(stream) > 0.08)
		t.check("it swings with the hand and stays where it is left (%.0f degrees)" % rad_to_deg(spout.angle()), absf(rad_to_deg(spout.angle()) - 45.0) < 8.0)
		spout.tidy()

	# Card 48: the real saucepan, set down tipped over each real burner, is stood level on the grate and stays.
	var pan: Carried = t._holdable("Loose saucepan", "kitchen")
	t.check("the kitchen has its saucepan", pan != null)
	if pan:
		var stove_prop := room.find_child("stove", true, false) as Node3D
		for i in 4:
			var burner: Vector3 = stove_prop.global_transform * stove.BURNER_OFFSETS[i]
			var grip: Vector3 = pan.body.global_transform * pan.box.get_center()
			await t._go(t.left, grip + Vector3(0, 0.2, 0), 8)
			await t._go(t.left, grip, 8)
			await t._grip(t.left, true)
			await t._go(t.left, burner + Vector3(0.02, 0.12, 0.0), 25)
			await t._frames(10)
			var held: bool = pan.holder == t.left
			await t._grip(t.left, false)
			await t._go(t.left, burner + Vector3(0, 0.5, 0.4), 8)
			await t._frames(40)
			var lean := rad_to_deg(acos(clampf(pan.body.global_basis.y.normalized().y, -1.0, 1.0)))
			var under: float = (pan.body.global_transform * pan.box.get_center()).y - pan.box.size.y * 0.5 - burner.y
			var where: Transform3D = pan.body.global_transform
			await t._frames(72)
			t.check("the saucepan set down on burner %d stands level on its grate and stays (held %s, leaning %.1f degrees, %.3f m over the burner, frozen %s)" % [i + 1, held, lean, under, pan.body.freeze],
					held and pan.body.freeze and lean < 1.0 and under > 0.0 and under < 0.04 and pan.body.global_transform.is_equal_approx(where))
		await _burner_soot(t, stove, pan, dw_b)


func _curtain_soot(t: Node, panel: Cloth) -> void:
	var i := (panel._total / 2) * panel._columns + panel._columns / 2
	var at := (panel._pt(i) + panel._pt(i + 1) + panel._pt(i + panel._columns)) / 3.0
	var ray := PhysicsRayQueryParameters3D.create(at + panel._out * 0.09, at - panel._out * 0.09, Layers.CLOTH_SOUND)
	var world := panel.soft.get_world_3d()
	var hit := world.direct_space_state.intersect_ray(ray)
	t.check("a flame can touch the actual weave of the curtain", hit.get("collider") == panel.soft)
	if hit.is_empty():
		return
	Fire.scorch_mark(world, at + panel._out * 0.012)
	t.check("a small flame leaves a spot in the curtain pattern", not panel._burns.is_empty() and panel._burns[0].z < 0.017)
	Fire.scorch_hit(hit, ray.from, ray.to, 0.16, 0.35, 3.6)
	t.check("a sustained jet chars the fabric and preserves its print", not panel._burns.is_empty()
			and panel._burns[0].z > 0.15 and panel._paint.get_shader_parameter("picture") == preload("res://textures/corn.svg"))
	Fire.clear_marks()
	t.check("tidy also clears the cloth", panel._burns.is_empty() and panel._paint.get_shader_parameter("cloth_size") == Vector2.ZERO)


# Held, above all close under its rail, the cloth round a hand jumped to and fro for as long as the hand stayed: the hand's own balls
# squeezed it there.
func _curtain_held(t: Node, panel: Cloth) -> void:
	var along := panel._across.normalized()
	t.left.global_basis = Basis(-panel._out, Vector3.DOWN.cross(-panel._out), Vector3.DOWN)
	for drop: float in [0.12, 0.6]:
		panel.tidy()
		var spot: Vector3 = panel._corner + along * panel._rings[-1] + Vector3.DOWN * drop + panel._out * 0.04
		await t._go(t.left, spot + panel._out * 0.3, 20)
		await t._go(t.left, spot, 20)
		await t._grip(t.left, true)
		t.check("a hand takes the sink curtain %.2f m under its rail" % drop, panel.holder == t.left)
		await t._go(t.left, spot - along * (panel._across.length() - Cloth.GATHERS * (panel._columns - 1)), 30)
		await t._frames(108)
		var from: Vector3 = t.left.global_position
		var was := panel._points().duplicate()
		var moved := 0.0
		for i in 72:   # no hand is quite still
			t.left.global_position = from + Vector3(sin(i * 0.5), sin(i * 0.6), sin(i * 0.4)) * 0.001
			await t._frames(1)
			var now := panel._points()
			for k in now.size():
				moved = maxf(moved, now[k].distance_to(was[k]))
			was = now.duplicate()
		t.check("held still, the gathered curtain does not jump about in the hand (a point moved %.1f mm in a step)" % (moved * 1000.0), moved < 0.004)
		await t._grip(t.left, false)
		moved = 0.0
		was = panel._points().duplicate()
		for i in 20:
			await t._frames(1)
			var now := panel._points()
			for k in now.size():
				moved = maxf(moved, now[k].distance_to(was[k]))
			was = now.duplicate()
		t.check("nor is it knocked away as the hand opens (%.1f mm in a step)" % (moved * 1000.0), moved < 0.006)
		await t._go(t.left, t.left.global_position + along * 0.35, 25)
		t.check("beside its folds, it feels that hand again", panel._spared.is_empty())
		await t._go(t.left, t.left.global_position + panel._out * 0.4, 20)
		await t._frames(72)
	var was := panel._points().duplicate()
	var middle: Vector3 = panel._corner + along * (panel._rings[0] + panel._rings[-1]) / 2.0 + Vector3.DOWN * 0.6
	await t._go(t.left, middle + panel._out * 0.3, 20)
	await t._go(t.left, middle, 30)
	var moved := 0.0
	for k in was.size():
		moved = maxf(moved, panel._pt(k).distance_to(was[k]))
	t.check("and the same hand can push it again (it gives %.0f mm)" % (moved * 1000.0), moved > 0.03)
	await t._go(t.left, middle + panel._out * 0.4, 20)
	t.left.global_basis = Basis.IDENTITY
	panel.tidy()


func _burner_soot(t: Node, stove: Node, pan: Carried, washer: Node) -> void:
	var cup := t._holdable("Loose blue mug", "kitchen") as Carried
	var above: Vector3 = stove.burner_roots[3].global_position + Vector3.UP * 0.145
	cup.body.freeze = true
	cup.body.global_transform = Transform3D(Basis.IDENTITY, above - cup.box.get_center())
	Fire.clear_marks()
	stove.set_burner(3, 1.0)
	await t._frames(60)
	stove.tidy()
	var underside := false
	var shielded := true
	for mark in Fire.marks:
		if pan.looks.is_ancestor_of(mark):
			underside = mark.global_basis.z.normalized().y < -0.8 and mark.radius > 0.055
		if cup.looks.is_ancestor_of(mark):
			shielded = false
	t.check("a burner blackens the underside of the pan and the pan shields a mug above it", underside and shielded)
	cup.tidy()
	pan.body.global_position = washer.prop.to_global(washer.TUB.get_center())
	washer._wash_contents()
	t.check("the dishwasher removes the soot from the pan", underside and Fire.marks.is_empty())
	pan.tidy()


# Whether no part of a rack is inside a door: points all over the rack's box, in the door's own frame.
func _clear_of(door: Hinge, rack: Slide) -> bool:
	var door_box := (door.part as MeshInstance3D).mesh.get_aabb().grow(-0.001)
	var rack_box := (rack.part as MeshInstance3D).mesh.get_aabb()
	var to_door := door.body.global_transform.affine_inverse() * rack.body.global_transform
	for i in 6:
		for j in 6:
			for k in 4:
				if door_box.has_point(to_door * (rack_box.position + rack_box.size * Vector3(i / 5.0, j / 5.0, k / 3.0))):
					return false
	return true


# Start small, then feed a puddle on a raised shelf until it finds the edge.
func _counter_spill(t: Node) -> void:
	var shelf := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 0.1, 1.2)
	shape.shape = box
	shelf.add_child(shape)
	shelf.collision_layer = Layers.HAND_WORLD
	t.add_child(shelf)
	shelf.global_position = Vector3(60, 1, 65)
	await t._frames(2)
	var at := shelf.global_position + Vector3(0.10, 0.05, 0)
	var puddle := Water.place_puddle(t, at, 0.005, Water.COLOUR, shelf)
	t.check("a small spill stays on the shelf", not puddle.has_cliff and puddle._waterfall == null)
	Water.place_puddle(t, at, 0.16, Water.COLOUR, shelf)
	await t._frames(5)
	t.check("a growing spill finds the shelf lip and runs off it", puddle.has_cliff and absf(puddle.nearest_cliff_m - 0.20) < 0.015 and puddle._waterfall != null and puddle._waterfall.flow > 0.0)
	puddle.queue_free()
	shelf.queue_free()


# Take the wall phone's handset off its hook and lift it to your ear, standing, turning it as a wrist
# does, then hang it back up. Six ways. From in front of the phone: the right hand round its middle, and
# low on it by the mouthpiece (where a hand coming up from your side takes it), turning it on the way up;
# and the left hand, lifting it straight up off its hook first, to the left ear. From a step toward the
# arch: the right hand high on it by the earpiece, turning it as it leaves the hook; the same with the
# turn done sooner; and the left hand to the left ear.
# A real hand can't be inside the handset: it holds it from outside, its palm on the handset's outer
# face (Carried.grip_at puts the hand you see there). Held so, the handset's middle is a few cm from the
# hand, and turning the wrist swings it wider than a hand round its middle does. The left hand in front
# and the sooner turn hold it that way, 3 cm out from its middle.
# Every physics step, all the way up and back, it stays within 1 cm and 3 degrees of where the hand
# holds it, moves under 3 cm, and touches nothing. Put back on its hook, it seats there and the phone
# hangs up.
# Two things made it snag. Its hull lies 6 cm deep in the phone's own shape, which in a hand it passes
# through (phone.gd, _through_phone). And it hung on the fridge side of the phone, 5 cm from the fridge:
# turned on the way up, its far end swung into the fridge, and held to your left ear from in front of
# the phone it lay against it. So the handset hangs on the side toward the arch, 15 cm from the fridge
# (models/wall_phone.glb, built by tools/blender/make_easter_egg_models.py).
func _phone_to_ear(t: Node) -> void:
	var handset: Carried = t._holdable("Loose moving phone handset", "kitchen")
	var phone: Node = t._behaviour("phone", "kitchen")
	t.check("the kitchen's wall phone and its handset are there", handset != null and phone != null)
	if handset == null or phone == null:
		return
	var hook := handset.body.to_global(handset.box.get_center())
	var up := handset.body.global_basis.y.normalized()   # it hangs upright, earpiece at the top
	# The phone hangs on the east wall: out into the room is west, and the arch is south of it (+z).
	var palm_out := Vector3.LEFT * 0.03   # a hand on the handset's outer face, the side toward the room
	var head_in_front := hook + Vector3.LEFT * 0.45 + Vector3(0, 1.6 - hook.y, 0)
	var head_by_arch := hook + Vector3.LEFT * 0.40 + Vector3.BACK * 0.30 + Vector3(0, 1.6 - hook.y, 0)
	var to_phone := Vector3(hook.x - head_by_arch.x, 0, hook.z - head_by_arch.z).normalized()
	await _lift_handset(t, handset, phone, t.right, hook, head_in_front, Vector3.RIGHT, 0.0, 0.0, "standing in front of the phone, the right hand round its middle")
	await _lift_handset(t, handset, phone, t.right, hook - up * 0.08, head_in_front, Vector3.RIGHT, 0.0, 0.0, "standing in front of the phone, the right hand low on it")
	await _lift_handset(t, handset, phone, t.left, hook + palm_out, head_in_front, Vector3.RIGHT, 0.0, 0.05, "standing in front of the phone, the left hand on its outside, lifting it up off the hook first, to the left ear")
	await _lift_handset(t, handset, phone, t.right, hook + up * 0.08, head_by_arch, to_phone, 0.12, 0.0, "a step toward the arch, the right hand high on it, turning it as it leaves the hook")
	await _lift_handset(t, handset, phone, t.right, hook + up * 0.08 + palm_out, head_by_arch, to_phone, 0.08, 0.0, "a step toward the arch, the right hand high on its outside, turned within 8 cm")
	await _lift_handset(t, handset, phone, t.left, hook, head_by_arch, to_phone, 0.0, 0.0, "a step toward the arch, the left hand to the left ear")
	await t._go(t.left, Vector3(6.0, 1.4, -2.0), 15)
	await t._go(t.right, Vector3(6.0, 1.4, -1.6), 15)


# The hand takes the handset at `grab`, brings it up and over to the ear on the side of that hand, at
# 0.8 m a second, turning it on the way, and brings it back to the hook and lets go. `facing` is the
# way you face. `turn_within`: the wrist has turned all the way once the hand has gone this far, in
# metres; 0 turns it evenly all the way to the ear. `lift`: first straight up this far, off the hook,
# before it comes out from the wall. Held to your ear, the handset's middle is a little in front of the
# ear and lower, its earpiece tipped back to the ear and its mouthpiece forward to your mouth, its face
# to your cheek.
func _lift_handset(t: Node, handset: Carried, phone: Node, hand: XRController3D, grab: Vector3, head: Vector3, facing: Vector3, turn_within: float, lift: float, how: String) -> void:
	var b := handset.body
	var hook := b.to_global(handset.box.get_center())
	var right := facing.cross(Vector3.UP).normalized()
	var ear := head + (right if hand == t.right else -right) * 0.08
	var at_ear := ear + facing * 0.07 + Vector3(0, -0.04, 0)
	hand.global_basis = Basis.IDENTITY
	await t._go(hand, grab + Vector3.LEFT * 0.25, 20)
	await t._go(hand, grab)
	await t._grip(hand, true)
	t.check("%s, the hand takes the handset and the phone picks up" % how, handset.holder == hand and phone.off_hook)
	if handset.holder != hand:
		await t._grip(hand, false)
		return
	var hold := hand.global_transform.affine_inverse() * b.global_transform   # where it lies in the hand
	var worst := {"off": 0.0, "twist": 0.0, "step": 0.0, "met": []}
	var was := b.global_position
	for i in 10:   # a moment's pause, the hand on it, before it comes off the hook
		await t.get_tree().physics_frame
		was = _in_hand(b, hand, hold, was, worst)
	# The turn: its length from upright to tipped back toward the ear, and its face (the side its
	# earpiece and mouthpiece open on, toward the wall as it hangs) round to the cheek.
	var long_axis := handset.box.size.max_axis_index()
	var length_was := b.global_basis[long_axis].normalized()
	length_was *= signf(length_was.y)
	var face_was := Vector3.ZERO   # of its two short axes, the one into the wall (east)
	for axis in 3:
		var way := b.global_basis[axis].normalized()
		if axis != long_axis and absf(way.x) > absf(face_was.x):
			face_was = way * signf(way.x)
	var length_to := (Vector3.UP - facing * 0.6).normalized()
	var cheek := (head - ear).normalized()
	var face_to := (cheek - length_to * cheek.dot(length_to)).normalized()
	var turn := Basis(length_to, face_to, length_to.cross(face_to)) * Basis(length_was, face_was, length_was.cross(face_was)).inverse()
	var start := hand.global_transform
	var at_hand := at_ear - turn * (hook - grab)   # where the hand is with the handset's middle at the ear
	# Off the hook (straight up first, if `lift`): out from the wall and up a little, over, and to the ear.
	var lifted := start.origin + Vector3.UP * lift
	var path: Array[Vector3] = [lifted + Vector3.LEFT * 0.10 + Vector3(0, 0.03, 0), lifted.lerp(at_hand, 0.5) + Vector3.LEFT * 0.04 + Vector3(0, 0.05, 0), at_hand]
	if lift > 0.0:
		path.push_front(lifted)
	var length := 0.0
	var from := start.origin
	for p in path:
		length += from.distance_to(p)
		from = p
	var gone := 0.0
	for p in path:
		from = hand.global_position
		var steps := ceili(from.distance_to(p) / 0.011)
		for i in steps:
			var step := from.lerp(p, float(i + 1) / steps)
			gone += hand.global_position.distance_to(step)
			var turned := clampf(gone / (turn_within if turn_within > 0.0 else length), 0.0, 1.0)
			hand.global_transform = Transform3D(start.basis.slerp(turn * start.basis, turned), step)
			await t.get_tree().physics_frame
			was = _in_hand(b, hand, hold, was, worst)
	for i in 10:   # at the ear
		await t.get_tree().physics_frame
		was = _in_hand(b, hand, hold, was, worst)
	# Straight back to the hook, turning back, and let go there.
	var hung := [false]
	var on_hook := func(): hung[0] = true
	handset.put_back.connect(on_hook)
	var at := hand.global_transform
	var steps_back := ceili(at.origin.distance_to(start.origin) / 0.011)
	for i in steps_back:
		var k := float(i + 1) / steps_back
		hand.global_transform = Transform3D(at.basis.slerp(start.basis, k), at.origin.lerp(start.origin, k))
		await t.get_tree().physics_frame
		was = _in_hand(b, hand, hold, was, worst)
	var met: Array = worst.met
	t.check("%s, it comes off its hook to your ear and back in the hand, turning: at most %.1f cm from where it is held, turned %.0f degrees from it, moving %.1f cm in a step"
			% [how, worst.off * 100.0, worst.twist, worst.step * 100.0],
			handset.holder == hand and worst.off < 0.01 and worst.twist < 3.0 and worst.step < 0.03)
	t.check("%s, it touches nothing on the way up or back (it met %s)" % [how, "nothing" if met.is_empty() else ", ".join(PackedStringArray(met))], met.is_empty())
	await t._grip(hand, false)
	await t._frames(5)
	handset.put_back.disconnect(on_hook)
	t.check("%s, put back on its hook it seats there and the phone hangs up" % how,
			hung[0] and handset.holder == null and b.freeze and b.global_transform.is_equal_approx(handset._home) and not phone.off_hook and not phone.voice.playing)
	await t._go(hand, grab + Vector3.LEFT * 0.3, 15)
	hand.global_basis = Basis.IDENTITY
	t.app.house.tidy()
	await t._frames(5)


# How far the handset is from where the hand holds it, how far it moved since the last step, and what
# it touches, this physics step (as tests/rooms/tv-room.gd measures its phone).
func _in_hand(b: RigidBody3D, hand: XRController3D, hold: Transform3D, was: Vector3, worst: Dictionary) -> Vector3:
	var held := hand.global_transform * hold
	worst.off = maxf(worst.off, b.global_position.distance_to(held.origin))
	worst.twist = maxf(worst.twist, rad_to_deg(held.basis.get_rotation_quaternion().angle_to(b.global_basis.get_rotation_quaternion())))
	worst.step = maxf(worst.step, b.global_position.distance_to(was))
	for other: Node in b.get_colliding_bodies():
		var what := String(other.get_meta("prop").name) if other.has_meta("prop") else String(other.name)
		if not what in worst.met:
			worst.met.append(what)
	return b.global_position


func _display_cabinet(t: Node) -> void:
	await t._glass_doors("kitchen", "display", Vector3.FORWARD)
	var west: Hinge = t._holdable("moving display door west", "kitchen")
	var glass: Carried = t._holdable("Loose display glass 1", "kitchen")
	var drawer: Slide = t._holdable("display base drawer 1", "kitchen")
	t.check("the breakfast cabinet has loose china, glasses and a drawer",
			west and glass and drawer and t._holdable("Loose display plate east", "kitchen"))
	if not (west and glass and drawer):
		return
	var at := glass.body.to_global(glass.box.get_center())
	await t._go(t.left, at + Vector3.FORWARD * 0.34)
	await t._go(t.left, at + Vector3.FORWARD * 0.10)
	await t._grip(t.left, true)
	t.check("the closed glass stops a hand taking the goblet through it", west.holder == t.left and not glass.holder)
	await t._swing(t.left, west, t.left.global_position, 92)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3.FORWARD * 0.32)
	await t._go(t.right, at + Vector3.FORWARD * 0.45)
	await t._go(t.right, at)
	await t._grip(t.right, true)
	await t._go(t.right, at + Vector3.FORWARD * 0.43, 32)
	t.check("the glass comes off the shelf through the open door",
			glass.holder == t.right and not glass.broken and glass.body.global_position.z < at.z - 0.32)
	await t._grip(t.right, false)
	var box: AABB = drawer.part.global_transform * drawer.part.mesh.get_aabb()
	var front := Vector3(box.get_center().x - 0.17, box.get_center().y, box.position.z)
	await t._go(t.left, front + Vector3.FORWARD * 0.22)
	await t._go(t.left, front)
	await t._grip(t.left, true)
	await t._pull(t.left, drawer, front, 0.18)
	t.check("the lower drawer pulls out by its knob", drawer.holder == t.left and drawer.offset() > 0.14)
	await t._grip(t.left, false)
	await t._go(t.left, front + Vector3.FORWARD * 0.4)
	t.app.house.tidy()
	await t._frames(8)
	t.check("tidying closes the cabinet and restocks its glass", west.body.freeze and absf(drawer.offset()) < 0.001
			and not glass.broken and glass.body.to_global(glass.box.get_center()).distance_to(at) < 0.01)


# A finger joint can be clear while the skin is well through a transparent glass.
# Check the weighted vertices against Jolt independently of the fitting code.
func _glass_grip(t: Node) -> void:
	var glass: Carried = t._holdable("Loose cup", "kitchen")
	t.check("the clear glass is in the rack", glass != null)
	if glass == null:
		return
	var before := glass.body.global_transform
	for hand: XRController3D in [t.left, t.right]:
		var wrap := Hands.fingers(hand)
		var sk := wrap.get_skeleton()
		var model: MeshInstance3D = Hands.model(hand).find_children("*", "MeshInstance3D", true, false)[0]
		var skin := model.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = skin[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = skin[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = skin[Mesh.ARRAY_WEIGHTS]
		var width := int(bones.size() / vertices.size())
		var binds := PackedInt32Array()
		for i in model.skin.get_bind_count():
			var bone := model.skin.get_bind_bone(i)
			binds.append(bone if bone >= 0 else sk.find_bone(model.skin.get_bind_name(i)))
		var rest := {}
		for finger: String in wrap._poses:
			rest[finger] = wrap._pose_of(finger)
		var side := 1.0 if hand == t.right else -1.0
		var good := 0
		for i in 12:
			var pitch: float = [-0.18, -0.77, -1.34][int(i / 4)]
			var roll: float = [0.12, 0.52, -0.31, -0.62][i % 4]
			var basis := Basis.from_euler(Vector3(pitch, (i % 4) * PI / 2, side * roll))
			var aim := basis.z + basis.x * 0.38 * side
			var ratio := aim.abs() / (glass.box.size * 0.5)
			var start := glass.box.get_center() + aim / ratio[ratio.max_axis_index()] - basis * Hands.GRIP
			var at := wrap.fit_carried(glass, before * Transform3D(basis, start))
			wrap.close_round(glass.touches, at)
			for finger: String in wrap.curl:
				wrap._bend(finger, wrap.curl[finger], 1.0)
			var to_world := at * Hands.collision_hand(hand).global_transform.affine_inverse() * sk.global_transform
			var pose: Array[Transform3D] = []
			for j in binds.size():
				pose.append(to_world * sk.get_bone_global_pose(binds[j]) * model.skin.get_bind_pose(j))
			var near := false
			var inside := false
			for j in vertices.size():
				if sk.get_bone_name(binds[bones[j * width]]).begins_with("Little"):
					continue
				var p := Vector3.ZERO
				for k in range(j * width, (j + 1) * width):
					if weights[k] > 0.0:
						p += (pose[bones[k]] * vertices[j]) * weights[k]
				near = near or glass.touches(p, 0.006)
				if glass.touches(p, 0.0005) and [Vector3.RIGHT, Vector3.UP, Vector3.BACK].all(
						func(d: Vector3): return glass.touches(p + d * 0.002, 0.0005) and glass.touches(p - d * 0.002, 0.0005)):
					inside = true
					break
			if near and not inside and wrap.curl.size() == 4:
				good += 1
			wrap.open()
		for finger: String in rest:
			wrap._put_back(finger, rest[finger])
		t.check("%s hand touches the glass without the skin going inside from the side or above (%d/12)" % [Hands.side(hand), good], good == 12)
	t.check("fitting either hand leaves the glass in place", before.is_equal_approx(glass.body.global_transform))
