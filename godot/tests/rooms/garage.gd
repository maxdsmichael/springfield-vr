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
