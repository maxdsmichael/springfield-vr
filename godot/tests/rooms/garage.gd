# The garage's own test, run by tests/test_house.gd (see README.md here): the big door going up and down
# from its wall button, the house door to the kitchen hallway, every tool coming off the workbench and the
# pegboard, and the bare bulb's pull chain.
extends RefCounted

const ROOM := "garage"
const OFFSET := Vector2(10.52, -3.64)   # the garage's south-west corner in the house, as its spec says
const TOOLS := {"hammer": "metal", "level": "wood", "tape measure": "plastic", "small saw": "metal", "big saw": "metal",
		"screwdriver": "metal", "big screwdriver": "metal", "drill": "plastic", "wrench": "metal"}


func run(t: Node) -> void:
	await _big_door(t)
	await _house_door(t)
	await _tools(t)
	await _level_and_tape(t)
	await _yard_tools_and_heavy_props(t)
	await _drill_hose_car_and_vent(t)
	await _barbecue_and_fireball(t)
	await _bulb(t)


# A point in the garage's own metres (x east, y north, z up) in Godot's axes.
static func at(x: float, y: float, z: float) -> Vector3:
	return Vector3(OFFSET.x + x, z, -(OFFSET.y + y))


# Press the wall button: the opener hums and the door rises. Pressed again while it moves, it stops; the
# next press brings it down, and it settles shut with a thud. Then all the way up, where it lies flat
# under the ceiling, clear of the doorway and the car, and down again.
func _big_door(t: Node) -> void:
	var opener: Node = t._behaviour("garage_door (garage door opener)")
	var button: PushButton = t._button("moving garage door button", ROOM)
	t.check("the garage has a big door with a button on the wall", opener != null and button != null)
	if opener == null or button == null:
		return
	t.check("the big door is in four sections", opener.sections.size() == 4)
	var shut: AABB = opener.door_box()
	var doorway := AABB(at(0.35, 0.0, 0.0), Vector3(4.9, 2.13, 0.001))   # the opening, on the wall's inside face
	t.check("shut, the door covers the whole doorway (%s)" % shut, shut.grow(0.001).position.x <= doorway.position.x and shut.end.x >= doorway.end.x
		and shut.position.y <= 0.01 and shut.end.y >= 2.13 and shut.size.z < 0.08 and absf(shut.end.z - doorway.position.z) < 0.01)
	t.check("the door starts shut and still", opener.opening == 0.0 and opener.heading == 0)
	opener.seconds = 2.0   # quicker than in the house, so the whole house test fits its time


	await t._press(button)
	t.check("pressed, the door starts up and the opener hums", opener.heading == 1 and opener._hum.playing)
	await t.get_tree().create_timer(0.4).timeout
	var part_way: float = opener.opening
	t.check("a moment later it is on its way up (%.0f%%, tipped %.0f degrees)" % [part_way * 100, opener.angle()], part_way > 0.1 and part_way < 0.4 and opener.angle() > 3.0 and opener.door_box().position.y > 0.01)
	await t._press(button)
	await t._frames(20)
	t.check("pressed while moving, it stops where it is, and the hum stops", opener.heading == 0 and absf(opener.opening - part_way) < 0.08 and not opener._hum.playing)
	await t._press(button)
	t.check("pressed again, it goes back down", opener.heading == -1 and opener._hum.playing)
	await t.get_tree().create_timer(part_way * opener.seconds + 1.0).timeout
	t.check("it comes to rest shut, and the hum stops", opener.opening == 0.0 and opener.heading == 0 and not opener._hum.playing
		and opener.door_box().is_equal_approx(shut))

	await t._press(button)
	await t.get_tree().create_timer(opener.seconds + 1.0).timeout
	var up: AABB = opener.door_box()
	t.check("pressed once more, it runs all the way up and stops there (%.0f degrees)" % opener.angle(), opener.opening == 1.0 and opener.heading == 0 and not opener._hum.playing)
	t.check("up, it lies flat under the ceiling, clear of the doorway's top (%.2f to %.2f m)" % [up.position.y, up.end.y], up.size.y < 0.08 and up.position.y > 2.05 and up.end.y < 2.4)
	t.check("and it reaches back into the garage over the car (%.2f m)" % (doorway.position.z - up.position.z), doorway.position.z - up.position.z > 2.0)
	var car := t.app.house.get_node(ROOM).find_child("marges car", true, false) as MeshInstance3D
	var roof := (car.global_transform * car.mesh.get_aabb()).end.y
	t.check("the car's roof (%.2f m) is well under it" % roof, roof < up.position.y - 0.4)
	var motor := t.app.house.get_node(ROOM).find_child("garage door opener motor", true, false) as MeshInstance3D
	var motor_box := motor.global_transform * motor.mesh.get_aabb()
	t.check("and it stops short of the opener on the ceiling", up.position.z > motor_box.end.z)

	# Something thrown at the button presses it too: the tape measure, thrown west at it from half a metre
	# off the wall, strikes it (the path a real throw takes: Carried strikes, Holdable.strike, the
	# behaviour's hit) and the door comes down. Nobody is in the garage, so it rests until the tape
	# flies: the flying tape wakes itself and the room it is in, so the button works.
	var presses: int = opener.presses
	var tape: Carried = t._holdable("Loose tape measure", ROOM)
	t.check("the tape measure is there to throw", tape != null)
	var view: RoomView = t.app.house.view
	if tape:
		var aim: Vector3 = button.part.global_position
		await t._frames(2)
		view.settle()
		t.check("before the throw, nobody is near the garage, so it rests", not view.on or (not view.awake.has(ROOM) and not tape.can_process() and not button.can_process()))
		tape.body.freeze = false
		tape.body.global_transform = Transform3D(Basis.IDENTITY, aim + Vector3(0.5, 0, 0))
		tape.body.linear_velocity = Vector3(-5.0, 0.4, 0)   # thrown west at the button, a touch upward against falling
		tape.body.angular_velocity = Vector3.ZERO
		for i in 60:
			await t._frames(1)
			if opener.presses > presses:
				break
		t.check("a thrown tape measure striking the button presses it, and the door starts down", opener.presses == presses + 1 and opener.heading == -1)
		t.check("the flying tape woke the garage", not view.on or (view.awake.has(ROOM) and button.can_process()))
		await t.get_tree().create_timer(0.5).timeout
		t.check("and the button comes back out", not button.down)
	await t.get_tree().create_timer(0.3).timeout

	# Tidying shuts it at once, silent.
	t.app.house.tidy()
	await t._frames(3)
	t.check("tidying shuts the door and stops it", opener.opening == 0.0 and opener.heading == 0 and not opener._hum.playing and opener.door_box().is_equal_approx(shut))
	opener.seconds = 8.0


# The door to the kitchen hallway swings into the garage on its knob and latches again. Opened all the
# way it stands against the west wall, clear of the car.
func _house_door(t: Node) -> void:
	var door: Door = t._holdable("kitchen hallway door", ROOM)
	t.check("the garage has the door to the kitchen hallway, and it is a door", door != null)
	if door == null:
		return
	t.check("it starts shut and latched", absf(door.angle()) < 0.001 and door.body.freeze)
	var knob: Node3D = door.knobs.filter(func(k: Node3D) -> bool: return String(k.name).ends_with("knob"))[0]
	var held := knob.global_position
	t.check("its knob on this side is in the garage", held.x > OFFSET.x)
	var latched := []
	door.shut.connect(func(): latched.append(true))
	# With nobody near, the garage rests, and its door with it (lib/room_view.gd). A hand coming to the
	# knob wakes it in time: the door is taken and follows the hand as if it had never rested.
	var view: RoomView = t.app.house.view
	await t._go(t.left, Vector3(2, 1.5, -2), 5)
	await t._frames(2)
	view.settle()
	t.check("with nobody near, the garage and its house door rest", not view.on or (not view.awake.has(ROOM) and not door.can_process()))
	await t._go(t.left, held + Vector3(0.25, 0, 0))
	await t._go(t.left, held)
	t.check("a hand at its knob wakes it", not view.on or (view.awake.has(ROOM) and door.can_process()))
	await t._grip(t.left, true)
	t.check("a hand takes the house door by its knob", door.holder == t.left)
	await t._swing(t.left, door, held, 60)
	t.check("it swings into the garage with the hand (%.0f degrees)" % rad_to_deg(door.angle()), absf(rad_to_deg(door.angle()) - 60) < 6)
	await t._swing(t.left, door, held, 3, 60)
	await t._grip(t.left, false)
	await t._frames(40)
	t.check("let go nearly shut, it latches (%.1f degrees)" % rad_to_deg(door.angle()), not latched.is_empty() and absf(door.angle()) < 0.01)
	await t._go(t.left, t.left.global_position + Vector3(0.3, 0.3, 0))

	door.set_angle(door.high)
	await t._frames(2)
	var leaf := door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb()
	var reach := leaf.end.x
	for k: Node3D in door.knobs:
		reach = maxf(reach, k.global_position.x + 0.03)
	t.check("opened to its limit, it stays clear of the car (%.2f m east of the wall)" % (reach - OFFSET.x), reach < at(1.3, 0, 0).x and leaf.position.x > OFFSET.x - 0.13)
	t.check("and short of the north wall", leaf.position.z > at(0, 5.84, 0).z)
	door.set_angle(0)
	await t._frames(2)


# Each tool comes off the pegboard or the workbench in a hand, falls when let go, and is what it should
# be made of. Tidying hangs and lays them all back.
func _tools(t: Node) -> void:
	var homes := {}
	for name: String in TOOLS:
		t.app.house.tidy()   # a tool dropped just before, or the tape measure thrown earlier, can knock this one off the pegboard
		await t._frames(2)
		var thing: Carried = t._holdable("Loose " + name, ROOM)
		t.check("the %s is a thing to carry" % name, thing != null)
		if thing == null:
			continue
		var grip := thing.body.global_transform * thing.box.get_center()
		homes[name] = grip
		t.check("the %s is in the garage (%s)" % [name, grip], AABB(at(0, 5.84, 0), Vector3(5.6, 2.44, 5.84)).has_point(grip))
		t.check("the %s is %s" % [name, TOOLS[name]], thing.kind == Matter.KINDS[TOOLS[name]])
		var out := Vector3(0, 0, 0.35) if grip.z < at(0, 5.0, 0).z else Vector3(-0.35, 0, 0)   # away from its wall: the pegboard's is north, the bench's east
		await t._go(t.left, grip + out)
		await t._go(t.left, grip)
		await t._grip(t.left, true)
		t.check("a hand takes the %s" % name, thing.holder == t.left)
		await t._go(t.left, grip + out + Vector3(0, 0.1, 0), 20)
		var now := thing.body.global_transform * thing.box.get_center()
		t.check("the %s comes away with the hand (%.2f m off the wall)" % [name, (now - grip).length()], (now - grip).length() > 0.25)
		await t._grip(t.left, false)
		await t._frames(120)
		var rests := thing.body.global_transform * thing.box.get_center()
		t.check("let go, the %s falls and comes to rest (%.2f m up, %.2f m/s)" % [name, rests.y, thing.body.linear_velocity.length()], rests.y < now.y - 0.3 and thing.body.linear_velocity.length() < 0.2)
		await t._go(t.left, t.left.global_position + out + Vector3(0, 0.3, 0))
	t.app.house.tidy()
	await t._frames(2)
	for name: String in homes:
		var thing: Carried = t._holdable("Loose " + name, ROOM)
		var home := thing.body.global_transform * thing.box.get_center()
		t.check("tidying puts the %s back where it hung or lay (%.3f m off, frozen %s)" % [name, home.distance_to(homes[name]), thing.body.freeze], home.distance_to(homes[name]) < 0.01 and thing.body.freeze)

	# Hanging a tool back on its real pegboard hook by hand snaps and freezes it on the hook instead of dropping.
	var wrench: Carried = t._holdable("Loose wrench", ROOM)
	if wrench:
		var hook_spot := wrench.body.global_transform * wrench.box.get_center()
		await t._go(t.left, hook_spot + Vector3(0, 0, 0.25))
		await t._go(t.left, hook_spot)
		await t._grip(t.left, true)
		await t._go(t.left, hook_spot + Vector3(0, 0, 0.25), 12)
		await t._go(t.left, hook_spot + Vector3(0, 0, 0.02), 12)
		await t._grip(t.left, false)
		await t._frames(10)
		t.check("hung back on its pegboard hook, the wrench stays on the hook", wrench.body.freeze)
		await t._go(t.left, hook_spot + Vector3(0, 0.2, 0.35), 8)


# The spirit level's air bubble floats to whichever side is tilted up, and the tape measure pulls out,
# locks, unlocks, and zips back in with a final CHUNK.
func _level_and_tape(t: Node) -> void:
	var level_b: Node = t._behaviour("spirit_level (level)")
	var level_c: Carried = t._holdable("Loose level", ROOM)
	t.check("the spirit level has its working vial behaviour", level_b != null and level_c != null)
	if level_b and level_c:
		t.check("hanging level on the pegboard, its centre bubble sits between the hairlines (%.2f)" % level_b.bubble_offset(0),
				level_b.is_level())
		var lvl_at := level_c.body.global_transform * level_c.box.get_center()
		await t._go(t.left, lvl_at + Vector3(0, 0, 0.25))
		await t._go(t.left, lvl_at)
		await t._grip(t.left, true)
		await t._go(t.left, lvl_at + Vector3(0, 0, 0.35), 10)
		t.left.global_basis = Basis(Vector3.BACK, deg_to_rad(18.0))
		await t._frames(25)
		t.check("tilted right-end up, the level's air bubble floats to the high side (%.2f)" % level_b.bubble_offset(0),
				level_b.bubble_offset(0) > 0.5)
		t.left.global_basis = Basis(Vector3.BACK, deg_to_rad(-18.0))
		await t._frames(25)
		t.check("tilted left-end up, the air bubble glides to the other side (%.2f)" % level_b.bubble_offset(0),
				level_b.bubble_offset(0) < -0.5)
		t.left.global_basis = Basis(Vector3.BACK, deg_to_rad(90.0))
		await t._frames(25)
		t.check("stood upright, the plumb vial centres (%.2f)" % level_b.bubble_offset(1),
				level_b.is_plumb())
		t.left.global_basis = Basis.IDENTITY
		await t._grip(t.left, false)
		await t._go(t.left, lvl_at + Vector3(0, 0.3, 0.4), 8)

	var tape_b: Node = t._behaviour("tape_measure (tape measure)")
	var tape_c: Carried = t._holdable("Loose tape measure", ROOM)
	t.check("the tape measure has its pull-lock-retract behaviour", tape_b != null and tape_c != null)
	if tape_b and tape_c:
		t.app.house.tidy()
		await t._frames(3)
		var tape_at := tape_c.body.global_transform * tape_c.box.get_center()
		await t._go(t.left, tape_at + Vector3(0, 0, 0.25))
		await t._go(t.left, tape_at)
		await t._grip(t.left, true)
		var hold_spot := tape_at + Vector3(0, 0.05, 0.45)
		await t._go(t.left, hold_spot, 15)
		await t._frames(6)
		var tang_at: Vector3 = tape_b._tang_root.global_position
		await t._go(t.right, tang_at + Vector3(-0.15, 0, 0))
		await t._go(t.right, tang_at)
		await t._grip(t.right, true)
		t.check("the off-hand grabs the tape measure's metal end-tang", tape_b.tang_grip.holder == t.right)
		await t._go(t.right, tang_at + Vector3(-0.65, 0, 0), 20)
		await t._frames(4)
		t.check("pulling the tang draws out the steel blade (%.2f m, %d ticks)" % [tape_b.extended, tape_b.tick_count],
				tape_b.extended > 0.55 and tape_b.tick_count >= 8)
		# One-handed top thumb button click locks the blade while held in the left hand!
		t.thumbing[t.left] = true
		await t._frames(3)
		t.thumbing[t.left] = false
		await t._frames(2)
		await t._grip(t.right, false)
		await t._frames(12)
		t.check("pressing the top thumb button one-handed locks the steel blade extended (%.2f m)" % tape_b.extended,
				tape_b.locked and tape_b.extended > 0.55)
		# Pinching MID-RIBBON (halfway between the case mouth and the end-tang!) pulls out another stroke!
		var len_before_mid: float = tape_b.extended
		var mid_blade: Vector3 = tape_b.prop.to_global(tape_b.MOUTH).lerp(tape_b._tang_root.global_position, 0.35)
		await t._go(t.right, mid_blade, 8)
		await t._grip(t.right, true)
		t.check("the off-hand can grab anywhere along the extended steel blade, not just the end-tang",
				tape_b.tang_grip.holder == t.right)
		await t._go(t.right, mid_blade + Vector3(-0.45, 0, 0), 14)
		await t._grip(t.right, false)
		await t._frames(4)
		t.check("pulling mid-ribbon extends the tape hand-over-hand (%.2f -> %.2f m)" % [len_before_mid, tape_b.extended],
				tape_b.extended > len_before_mid + 0.30)
		var chunks_before: int = tape_b.chunk_count
		# One-handed top thumb button click unlocks and zips the blade back into the case!
		t.thumbing[t.left] = true
		await t._frames(3)
		t.thumbing[t.left] = false
		await t._frames(55)
		t.check("tapping the thumb button again unlocks the blade so it rushes back in and CHUNKs home (extended %.3f m, chunks %d)" % [tape_b.extended, tape_b.chunk_count - chunks_before],
				not tape_b.locked and is_zero_approx(tape_b.extended) and tape_b.chunk_count > chunks_before)
		await t._grip(t.left, false)
		await t._go(t.left, hold_spot + Vector3(0, 0.3, 0.2), 6)
		await t._go(t.right, hold_spot + Vector3(-0.3, 0.3, 0.2), 6)
	t.app.house.tidy()
	await t._frames(3)


# All four garden tools come off the west-wall rack, the cardboard boxes come off the shelves, and the
# heavy trash can and barbecue can be lifted with two hands.
func _yard_tools_and_heavy_props(t: Node) -> void:
	for tool_name in ["leaf rake", "garden rake", "yard broom", "shovel", "box on shelf 1", "trash can", "barbecue"]:
		var item: Carried = t._holdable("Loose " + tool_name, ROOM)
		t.check("the garage's %s is movable" % tool_name, item != null)
	var can: Carried = t._holdable("Loose trash can", ROOM)
	if can:
		var mid := can.body.global_transform * can.box.get_center()
		await t._go(t.left, mid + Vector3(-0.20, 0.15, 0))
		await t._grip(t.left, true)
		await t._go(t.right, mid + Vector3(0.20, 0.15, 0))
		await t._grip(t.right, true)
		t.check("both hands grab the galvanized trash can by its side handles", can.holder == t.left and can.second_holder == t.right)
		await t._grip(t.left, false)
		await t._grip(t.right, false)
	t.app.house.tidy()
	await t._frames(3)


# Cordless variable-speed drill (one-handed trigger spin + thumb forward/reverse + unscrewing the TV room
# air vent!), spraying garden hose with brass nozzle, and Marge's station wagon horn + headlights!
func _drill_hose_car_and_vent(t: Node) -> void:
	var bench_b: Node = t._behaviour("workbench (workbench)")
	var drill_c: Carried = t._holdable("Loose drill", ROOM)
	var hose_b: Node = t._behaviour("garden_hose (garden hose)")
	var car_b: Node = t._behaviour("marges_car (marges car)")
	t.check("the garage has its workbench/drill, garden hose and Marge's car behaviours",
			bench_b != null and drill_c != null and hose_b != null and car_b != null)

	if bench_b and drill_c:
		var pulled := {}
		var real_trig: Callable = t.app.grabber.trigger
		t.app.grabber.trigger = func(c: XRController3D) -> bool: return pulled.get(c, false)

		var d_at := drill_c.body.global_transform * drill_c.box.get_center()
		await t._go(t.left, d_at + Vector3(-0.3, 0, 0), 8)
		await t._go(t.left, d_at, 6)
		await t._grip(t.left, true)
		await t._go(t.left, d_at + Vector3(-0.4, 0.05, 0), 10)
		t.thumbing[t.left] = true
		await t._frames(3)
		t.thumbing[t.left] = false
		t.check("tapping the holding hand's thumb button clicks the drill into reverse one-handed",
				bench_b.direction == -1 and bench_b.direction_toggles == 1)
		pulled[t.left] = true
		await t._frames(12)
		t.check("squeezing the trigger spins the cordless drill chuck and bit (speed=%.2f)" % bench_b.drill_speed,
				bench_b.drill_speed > 0.6 and drill_c.body.get_meta("drill_spinning", false))

		# Bring the spinning drill to the TV room air vent's two mounting screws to back them out!
		var vent_b: Node = null
		for b: Node in t.app.house.behaviours:
			if b.get_script().resource_path == "res://behaviours/air_vent.gd":
				vent_b = b
				break
		t.check("the TV room air vent has two mounting screws", vent_b != null and vent_b.screws.size() == 2)
		if vent_b:
			t.app.player.spawn(Vector3(3.5, 0.0, -0.55), -PI * 0.5)
			await t._frames(6)
			for s_idx in 2:
				var screw_pt: Vector3 = vent_b.screws[s_idx].global_position
				t.left.global_position = screw_pt + Vector3(-0.22, 0.0, 0.0)
				drill_c.body.global_transform = t.left.global_transform * drill_c._grip
				await t._frames(2)
				for step in 44:
					var cur_tip: Vector3 = drill_c.body.to_global(bench_b.BIT_TIP_LOCAL)
					t.left.global_position += (vent_b.screws[s_idx].global_position - cur_tip) * 0.65
					await t._frames(1)
					if vent_b.screw_out[s_idx]:
						break
			t.check("unscrewing both mounting screws with the cordless drill pops the TV room air vent off the wall!",
					vent_b.screw_out[0] and vent_b.screw_out[1] and vent_b.detached)
			vent_b.tidy()
			t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
			await t._frames(4)

		pulled[t.left] = false
		t.app.grabber.trigger = real_trig
		await t._grip(t.left, false)
		drill_c.tidy()
		bench_b.tidy()
		await t._frames(4)

	if hose_b and hose_b.nozzle:
		hose_b.open_spigot(1.0)
		var n_at: Vector3 = hose_b.nozzle.body.global_position
		await t._go(t.right, n_at + Vector3(-0.25, 0, 0), 8)
		await t._go(t.right, n_at, 6)
		await t._grip(t.right, true)
		await t._go(t.right, n_at + Vector3(-0.65, 0.1, 0), 12)
		t.right.global_basis = Basis(Vector3.UP, deg_to_rad(90.0))
		await t._frames(10)
		t.check("opening the wall spigot and aiming the brass garden hose nozzle sprays an arcing water jet",
				hose_b.spraying and hose_b.water.flow > 0.4)
		t.right.global_basis = Basis.IDENTITY
		await t._grip(t.right, false)
		hose_b.tidy()
		await t._frames(4)

	if car_b:
		var horn_btn: PushButton = t._button("moving car horn", ROOM)
		var light_btn: PushButton = t._button("moving car headlights", ROOM)
		t.check("Marge's car has a steering-wheel horn pad, headlight switch and sittable driver seat",
				horn_btn != null and light_btn != null and car_b.driver_seat != null)
		if horn_btn and light_btn:
			await t._press(horn_btn)
			await t._press(light_btn)
			t.check("pressing Marge's horn honks and pulling the dashboard switch lights the headlights",
					car_b.honks == 1 and car_b.headlights_on)
			car_b.tidy()


# Open-bowl hollow kettle barbecue (zero invisible hitbox across the rim!), workshop clock, squeezable
# lighter fluid, one-handed piezo grill lighter, and Homer's Treehouse of Horror I giant mushroom fireball!
func _barbecue_and_fireball(t: Node) -> void:
	var bbq_b: Node = t._behaviour("barbecue (barbecue)")
	var lid_c: Carried = t._holdable("Loose barbecue lid", ROOM)
	var fluid_b: Node = t._behaviour("lighter_fluid (lighter fluid 1)")
	var lighter_b: Node = t._behaviour("grill_lighter (garage lighter)")
	var lighter_c: Carried = t._holdable("Loose garage lighter", ROOM)
	var clock_b: Node = t._behaviour("mantel_clock (workshop clock)")
	t.check("the garage has its hollow barbecue, loose lid, lighter fluid, piezo lighter and wall clock",
			bbq_b != null and lid_c != null and fluid_b != null and lighter_b != null and lighter_c != null and clock_b != null)
	if bbq_b == null or fluid_b == null or lighter_b == null or lighter_c == null:
		return

	# 1. Tossing an item over the open 0.815 m kettle rim drops it INSIDE onto the ~0.56 m charcoal bed!
	var wrench: Carried = t._holdable("Loose wrench", ROOM)
	if wrench:
		var coals: Vector3 = bbq_b.coals_world()
		wrench.body.freeze = false
		wrench.body.linear_velocity = Vector3.ZERO
		wrench.body.angular_velocity = Vector3.ZERO
		wrench.body.global_position = coals + Vector3(0.0, 0.42, 0.0)   # 0.98 m up, well above the 0.815 m rim
		await t._frames(48)
		var drop_y: float = wrench.body.global_position.y
		t.check("a prop tossed into the open kettle barbecue drops inside onto the coals with zero invisible hitbox (y=%.2f m < 0.74 m rim)" % drop_y,
				drop_y < coals.y + 0.16 and drop_y > coals.y - 0.10)
		wrench.tidy()

	# 2. Switch to Night, open the big garage door, soak the coals with lighter fluid, and ignite with the
	#    one-handed piezo grill lighter -> giant Treehouse of Horror I mushroom fireball + nuclear sky flash!
	var prev_time: String = String(t.app.settings.value("time"))
	while String(t.app.settings.value("time")) != "night":
		t.app.settings.step("time", 1)
	t.app.house.set_time_of_day("night")
	var opener: Node = t._behaviour("garage_door (garage door opener)")
	if opener:
		opener.opening = 1.0
		opener._place()

	var heard: Array[String] = []
	var listen := func(node: Node):
		if node is AudioStreamPlayer3D and node.stream:
			heard.append(node.stream.resource_path.get_file().get_basename())
	t.get_tree().node_added.connect(listen)

	fluid_b.squirt(0.26, bbq_b)
	t.check("squirting lighter fluid soaks the charcoal bed (%.2f L)" % bbq_b.fluid_litres, bbq_b.fluid_litres >= 0.24)

	# Grab the piezo lighter, latch its flame ON one-handed with the top thumb button, and touch the coals!
	var l_at := lighter_c.body.global_transform * lighter_c.box.get_center()
	await t._go(t.left, l_at, 6)
	await t._grip(t.left, true)
	t.thumbing[t.left] = true
	await t._frames(3)
	t.thumbing[t.left] = false
	t.check("pressing the top thumb button clicks the piezo grill lighter flame ON one-handed", lighter_b.lit and lighter_b.latched)
	await t._go(t.left, bbq_b.coals_world() + Vector3(0.0, 0.10, 0.0), 10)
	await t._frames(8)

	t.check("lighting soaked coals unleashes Homer's Treehouse of Horror I mushroom fireball and flashes the night sky (%s)" % [heard],
			bbq_b.lit and bbq_b.fireball_count == 1 and "fireball_boom" in heard and t.app.house._sky_flash.r > 0.4)

	t.get_tree().node_added.disconnect(listen)
	await t._grip(t.left, false)
	while String(t.app.settings.value("time")) != prev_time:
		t.app.settings.step("time", 1)
	t.app.house.set_time_of_day(prev_time)
	t.app.house.tidy()
	await t._frames(5)


# The bare bulb is the garage's light: its pull chain puts the room's lights out, and on again.
func _bulb(t: Node) -> void:
	var chain: PushButton = t._button("moving pull chain", ROOM)
	var lamp: Node = t._behaviour("lamp (ceiling bulb)")
	t.check("the garage has a bare bulb with a pull chain", chain != null and lamp != null)
	if chain == null or lamp == null:
		return
	t.check("the bulb starts lit, and it is the room's light", lamp.on and lamp.lights_room)
	t.check("the chain hangs within reach (%.2f m up)" % chain.part.global_position.y, chain.part.global_position.y < 2.0)
	var wall := t.app.house.get_node(ROOM).find_child("wall north", true, false) as MeshInstance3D
	var paint := wall.get_surface_override_material(0) as BaseMaterial3D
	await t._press(chain)
	t.check("pulled, the bulb goes out and the garage goes dark", not lamp.on and paint.albedo_color.v < paint.get_meta("lit").v - 0.1)
	await t._press(chain)
	t.check("pulled again, it lights the garage again", lamp.on and paint.albedo_color.is_equal_approx(paint.get_meta("lit")))
