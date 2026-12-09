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
	await _driveway(t)
	await _joined(t)
	await _house_door(t)
	await _car_doors(t)
	await _tools(t)
	await _level_and_tape(t)
	await _wash_car(t)
	await _yard_tools_and_heavy_props(t)
	await _drill_hose_car_and_vent(t)
	await _vice_hose_and_drill_fit(t)
	await _barbecue_and_fireball(t)
	await _bulb(t)


func _car_doors(t: Node) -> void:
	var car: Node = t._behaviour("marges_car (marges car)")
	t.check("the wagon has four separate passenger doors", car != null and car.doors.size() == 4)
	if car == null:
		return
	for door: Door in car.doors:
		var label := String(door.part.name)
		t.check(label + " has its own handle", door.knobs.size() == 1)
		if door.knobs.is_empty():
			continue
		var handle: Vector3 = door.knobs[0].global_position
		await t._go(t.left, handle)
		await t._grip(t.left, true)
		t.check("a hand takes " + label + " by its handle", door.holder == t.left)
		await t._swing(t.left, door, handle, 52)
		t.check(label + " opens outward with the hand", door.angle() > deg_to_rad(45.0) and absf(door.knobs[0].global_position.x - handle.x) > 0.35)
		var side := -1.0 if label.ends_with("left") else 1.0
		var z := 0.72 if "rear" in label else -0.27
		var ray := PhysicsRayQueryParameters3D.create(car.prop.to_global(Vector3(side*1.10, .72, z)), car.prop.to_global(Vector3(side*.78, .72, z)), Layers.HAND_WORLD | Layers.HINGED)
		var hit: Dictionary = car.prop.get_world_3d().direct_space_state.intersect_ray(ray)
		t.check(label + " leaves a real opening into the cabin", hit.is_empty())
		await t._swing(t.left, door, handle, 2, 52)
		await t._grip(t.left, false)
		await t._frames(40)
		t.check(label + " latches again", door.body.freeze and absf(door.angle()) < .02)
	t.app.house.tidy()



# Aim the real nozzle at the hood to cover jet collision and wash registration together.
func _wash_car(t: Node) -> void:
	var car: Node = t._behaviour("marges_car (marges car)")
	var hose: Node = t._behaviour("garden_hose (garden hose)")
	if not car or not hose:
		t.check("the garage has a car and hose to wash it", false)
		return
	var above: Vector3 = car.prop.to_global(Vector3(0.0, 1.72, -1.70))
	var ray := PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * 1.6, Layers.HAND_WORLD | Layers.HINGED)
	var hit: Dictionary = car.prop.get_world_3d().direct_space_state.intersect_ray(ray)
	t.check("the hood catches the stream on its washable surface", hit.has("collider") and hit.collider.get_meta(&"car_wash", null) == car.wash)
	if hit.is_empty() or hit.collider.get_meta(&"car_wash", null) != car.wash:
		return
	var before: Transform3D = hose.nozzle.body.global_transform
	var aim := Basis(Quaternion((hose._tip as Vector3).normalized(), Vector3.DOWN))
	hose.nozzle.body.global_transform = Transform3D(aim, above - aim * hose._mouth)
	var dirt: float = car.wash.remaining_at(hit.collider, hit.position)
	hose._spray(1.0, null)
	var partial: float = car.wash.remaining_at(hit.collider, hit.position)
	t.check("the first splash starts lifting dirt at the actual jet tip", partial < dirt and partial > 0.0)
	hose._stop_water()
	hose.nozzle.body.global_transform = before
	for i in 60:
		car.wash.spray(hit.collider, hit.position, hit.normal, 1.0, 1.0 / 72.0)
	t.check("the washed spot reaches clean and the paint beside it stays dirty",
		car.wash.remaining_at(hit.collider, hit.position) < 0.01 and car.wash.remaining_at(hit.collider, hit.position + Vector3.RIGHT * 0.45) > 0.99)
	if car.doors.is_empty():
		return
	var door: Door = car.doors[0]
	var panel := door.part as MeshInstance3D
	var middle := panel.mesh.get_aabb().get_center()
	door.set_angle(door.high * 0.60)
	await t._frames(4)
	for i in 60:
		car.wash.spray(door.body, panel.to_global(middle), Vector3.LEFT, 1.0, 1.0 / 72.0)
	door.set_angle(0.0)
	await t._frames(4)
	t.check("a spot washed on an open door stays clean when it closes", car.wash.remaining_at(door.body, panel.to_global(middle)) < 0.01)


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
		t.app.player.spawn(Vector3(2, 0, -2), 0.0)   # away from the front yard: with the big door up, the yard is next to the garage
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
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	await t._frames(3)


# The big door leads out onto the driveway (rooms/front-porch). Shut, it stops you and hides the yard
# from the garage and the garage from the yard. Up, the yard is drawn through the doorway, and the stick
# walks you out under it, across the apron and down the drive to the level of the lawn. What looking
# out costs is printed (GARAGE DOOR VIEW).
func _driveway(t: Node) -> void:
	var opener: Node = t._behaviour("garage_door (garage door opener)")
	var view: RoomView = t.app.house.view
	if opener == null or not view.on or not view.rooms.has("front-porch"):
		t.check("the garage door leads out to the front yard", false)
		return
	t.check("the garage's big doorway leads to the front yard", "front-porch" in view.neighbours(ROOM))
	var inside := at(4.1, 2.0, 1.6)
	var outside := at(4.1, -3.0, 1.3)   # on the drive, 3 m out from the door
	t.check("out on the drive you are in the front yard (%s)" % [view.rooms_at(outside)], view.rooms_at(outside) == ["front-porch"])
	t.check("and on the apron just outside the door too (%s)" % [view.rooms_at(at(4.1, -0.8, 1.6))], view.rooms_at(at(4.1, -0.8, 1.6)) == ["front-porch"])
	var camera := Camera3D.new()
	camera.fov = 90.0
	t.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(inside, outside)
	await t._frames(3)
	view.settle()
	var shut_cost := _drawn(view)
	t.check("door shut, looking at it from the garage, the yard isn't drawn", not view.drawn.has("room front-porch"))
	opener.opening = 1.0
	opener._place()
	await t._frames(3)
	view.settle()
	var open_cost := _drawn(view)
	t.check("door up, the yard is drawn through the doorway", view.drawn.has("room front-porch"))
	print("GARAGE DOOR VIEW from the garage, looking out: door shut %d rooms, %d things, %d triangles; door up %d rooms, %d things, %d triangles: the open door adds %d rooms, %d things, %d triangles." % [
			shut_cost[0], shut_cost[1], shut_cost[2], open_cost[0], open_cost[1], open_cost[2], open_cost[0] - shut_cost[0], open_cost[1] - shut_cost[1], open_cost[2] - shut_cost[2]])
	camera.look_at_from_position(inside, at(1.0, 5.0, 1.0))
	await t._frames(3)
	view.settle()
	t.check("door up but looking the other way, into the garage, the yard isn't drawn", not view.drawn.has("room front-porch"))
	camera.look_at_from_position(outside, inside)
	await t._frames(3)
	view.settle()
	var in_cost := _drawn(view)
	t.check("from the drive, looking in under the open door, the garage is drawn", view.drawn.has("room " + ROOM))
	opener.tidy()
	await t._frames(3)
	view.settle()
	var out_cost := _drawn(view)
	t.check("door shut, from the drive the garage isn't drawn, but the door itself is", not view.drawn.has("room " + ROOM) and opener.sections[0].is_visible_in_tree())
	print("GARAGE DOOR VIEW from the drive, looking in: door shut %d rooms, %d things, %d triangles; door up %d rooms, %d things, %d triangles." % [
			out_cost[0], out_cost[1], out_cost[2], in_cost[0], in_cost[1], in_cost[2]])
	t.app.head.make_current()
	camera.queue_free()

	var body: XRToolsPlayerBody = t.app.player.body
	var stick: XRToolsMovementProvider = t.Stick.new()
	body._movement_providers.append(stick)
	t.app.player.spawn(at(4.1, 1.6, 0.0), PI)   # east of the car, facing the big door
	await t._frames(30)
	stick.push = Vector2(0, t.app.player.walker.max_speed)
	for i in 250:
		await t.get_tree().physics_frame
	var stopped := body.global_position
	t.check("the shut door stops you like a wall (you are at %s)" % stopped, stopped.z < at(0, 0.05, 0).z and stopped.z > at(0, 0.6, 0).z)
	opener.opening = 1.0
	opener._place()
	var on_slope := Vector3.ZERO
	for i in 1500:
		await t.get_tree().physics_frame
		if on_slope == Vector3.ZERO and body.global_position.z > at(0, -3.84, 0).z:   # half way down the slope
			on_slope = body.global_position
		if body.global_position.z > at(0, -7.0, 0).z:
			break
	var out := body.global_position
	stick.push = Vector2.ZERO
	t.check("the apron outside is level with the garage floor, and half way down the slope you are half way down (%.2f m)" % on_slope.y, on_slope.y < -0.1 and on_slope.y > -0.25)
	t.check("door up, the stick walks you out and down the drive to the level of the lawn (you are at %s)" % out, out.z > at(0, -7.0, 0).z and absf(out.y + 0.34) < 0.04)
	body._movement_providers.erase(stick)
	stick.free()
	opener.tidy()
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	await t._frames(5)


# What the room view has on: rooms, things, and their triangles.
func _drawn(view: RoomView) -> Array:
	var things := 0
	var triangles := 0
	for n in view._shown.size():
		var vi: Node = view._nodes[n]
		if view._shown[n] != 1 or not is_instance_valid(vi):
			continue
		things += 1
		if vi is MeshInstance3D and vi.mesh is ArrayMesh:
			for s in vi.mesh.get_surface_count():
				triangles += (vi.mesh.surface_get_array_index_len(s) if vi.mesh.surface_get_array_index_len(s) > 0 else vi.mesh.surface_get_array_len(s)) / 3
		elif vi is MeshInstance3D and vi.mesh:
			triangles += vi.mesh.get_faces().size() / 3
	return [view.drawn.keys().filter(func(k: String) -> bool: return k.begins_with("room ")).size(), things, triangles]


# Whether a point is inside a closed mesh: a line from it crosses the surface an odd number of times.
func _inside(mi: MeshInstance3D, point: Vector3) -> bool:
	var faces := mi.mesh.get_faces()
	var from := mi.global_transform.affine_inverse() * point
	var crossings := 0
	for i in range(0, faces.size(), 3):
		if Geometry3D.ray_intersects_triangle(from, Vector3(0.013, 1.0, 0.007), faces[i], faces[i + 1], faces[i + 2]) != null:
			crossings += 1
	return crossings % 2 == 1


# How things are joined (headset review cards 50 to 56): the tools hang against the pegboard, the saws
# are solid, the car is a closed body with its steering wheel inside and its lamps its own lenses, and
# the door button's plate stands proud of the wall.
func _joined(t: Node) -> void:
	t.app.house.tidy()
	await t._frames(3)
	var room: Node = t.app.house.get_node(ROOM)
	var board := at(0, 5.818, 0).z   # the pegboard's face
	for name: String in ["tape measure", "level", "wrench", "small saw", "big saw"]:
		var thing: Carried = t._holdable("Loose " + name, ROOM)
		if thing == null:
			t.check("the %s hangs on the pegboard" % name, false)
			continue
		var box: AABB = thing.body.global_transform * thing.box
		t.check("the %s hangs against the pegboard, not out in front of it (%.0f mm off)" % [name, (box.position.z - board) * 1000], absf(box.position.z - board) < 0.012 and thing.body.freeze)
	for name: String in ["small saw", "big saw"]:
		var saw: Carried = t._holdable("Loose " + name, ROOM)
		if saw:
			var size: Vector3 = saw.box.size
			var thin := minf(size.x, minf(size.y, size.z))
			t.check("the %s is a solid model with a handle (%.0f mm thick, %.2f m long)" % [name, thin * 1000, maxf(size.x, maxf(size.y, size.z))], thin > 0.012 and thin < 0.03)

	var car := room.find_child("marges car", true, false) as MeshInstance3D
	var car_b: Node = t._behaviour("marges_car (marges car)")
	var wheel := car.find_child("steering wheel", false, false) as MeshInstance3D
	t.check("Marge's car has its steering wheel", car_b != null and wheel != null)
	if car_b and wheel:
		var out := []
		for i in 16:   # round the outside of the rim
			var rim: Vector3 = wheel.global_transform * (Vector3(cos(i * TAU / 16), 0, sin(i * TAU / 16)) * 0.175)
			if not _inside(car, rim):
				out.append(rim)
		t.check("every point of the steering wheel's rim is inside the car's body, behind the windshield (%d of 16 are out: %s)" % [out.size(), out], out.is_empty())
		t.check("and so are the horn pad and the headlight knob", _inside(car, car_b.horn_button.part.global_position) and _inside(car, car_b.headlight_button.part.global_position))
		t.check("a point over the bonnet isn't: the body is closed, so inside can be told from outside", not _inside(car, car.to_global(Vector3(-0.44, 1.1, -1.6))) and not _inside(car, car.to_global(Vector3(0, 0.1, 0))))
		var body_box: AABB = car.global_transform * car.mesh.get_aabb()
		for lamps: MeshInstance3D in [car_b._tail_lenses, car_b._head_lenses]:
			t.check("the car's lamps are its own lenses", lamps != null and lamps.get_parent() == car)
			if lamps:
				var box: AABB = lamps.global_transform * lamps.mesh.get_aabb()
				t.check("the %s sit in the body, not out from it (%s)" % [lamps.name, box], body_box.grow(0.002).encloses(box))
		var was: bool = car_b.headlights_on
		if not was:
			car_b.toggle_headlights()
		t.check("lit, the lenses themselves glow", car_b._tail_lenses.material_override != null and car_b._head_lenses.material_override != null)
		car_b.toggle_headlights()
		t.check("off, they are as the car is painted", car_b._tail_lenses.material_override == null)
		if was:
			car_b.toggle_headlights()

	var plate := room.find_child("garage door button plate", true, false) as MeshInstance3D
	t.check("the door button has a plate", plate != null)
	if plate:
		var box: AABB = plate.global_transform * plate.mesh.get_aabb()
		t.check("the plate is a solid box proud of the wall and let into it (%.0f mm out, %.0f mm in)" % [(box.end.x - OFFSET.x) * 1000, (OFFSET.x - box.position.x) * 1000],
				box.end.x - OFFSET.x > 0.01 and OFFSET.x - box.position.x > 0.001)

	var bench_b: Node = t._behaviour("workbench (workbench)")
	if bench_b:
		bench_b.vice_knob.turn_to(TAU)
		bench_b.vice_knob.turned.emit(1)
		await t._frames(3)
		t.check("one turn of the vice's handle winds its jaw half way out (%.3f m)" % bench_b.vice_jaw.offset(), absf(bench_b.vice_jaw.offset() - bench_b.vice_jaw.high / 2) < 0.005)
		t.check("and the handle rides out with the jaw", bench_b.vice_knob.get_parent().global_position.x < at(4.84, 0, 0).x)
		bench_b.tidy()
	var hose_b: Node = t._behaviour("garden_hose (garden hose)")
	if hose_b:
		t.check("the hose's tap is turned by its own handle", String(hose_b.spigot_knob.get_parent().name) == "moving hose tap")
		var tap: Knob = hose_b.spigot_knob
		t.check("the horizontal tap handle turns about its upright stem", (tap.part.global_basis * tap.axis).normalized().dot(Vector3.UP) > 0.999)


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
		for i in 36:   # two seconds, or up to six for a long thing that lands on its end and topples (a saw)
			await t._frames(10)
			if i >= 11 and thing.body.linear_velocity.length() < 0.2:
				break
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
		var handle: Vector3 = t.left.global_transform.affine_inverse() * drill_c.body.to_global(bench_b.HANDLE_LOCAL)
		t.check("the drill's handle lies in the fist, beside the palm and not through it (%s from the hand)" % handle, handle.x > 0.03 and handle.length() < 0.07)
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
				for step in 90:   # the bit homes in on the screw a little each frame, then turns it out: how long depends on how the drill settles in the hand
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


# The vice grips what is between its jaws until it is unwound. The hose on the wall is the hose: its
# nozzle comes away and the coil pays out behind it, no water comes until the tap is turned, the
# stream is one smooth arc that ends where it lands, out on the drive, and hung up it winds back.
# The drill is felt as its own pieces, hangs on a peg, and its sleeve hides the game's chuck.
func _vice_hose_and_drill_fit(t: Node) -> void:
	var bench_b: Node = t._behaviour("workbench (workbench)")
	var hose_b: Node = t._behaviour("garden_hose (garden hose)")
	var opener: Node = t._behaviour("garage_door (garage door opener)")
	var room: Node3D = t.app.house.get_node(ROOM)
	t.app.house.tidy()
	await t._frames(2)

	var driver: Carried = t._holdable("Loose screwdriver", ROOM)
	if bench_b and driver:
		var knob: Knob = bench_b.vice_knob
		knob.turn_to(TAU * bench_b.VICE_TURNS)
		knob.turned.emit(1)
		await t._frames(2)
		t.check("two turns open the vice all the way (%.3f m)" % bench_b.vice_jaw.offset(), absf(bench_b.vice_jaw.offset() - bench_b.vice_jaw.high) < 0.001)
		var gap: Dictionary = bench_b._gap(bench_b.vice_jaw.offset())
		var grip := driver.body.global_transform * driver.box.get_center()
		await t._go(t.left, grip + Vector3(-0.2, 0, 0), 8)
		await t._go(t.left, grip, 6)
		await t._grip(t.left, true)
		await t._go(t.left, grip + Vector3(-0.3, 0.1, 0), 8)
		await t._go(t.left, t.left.global_position + gap.middle - driver.body.global_transform * driver.box.get_center(), 12)
		await t._frames(4)
		knob.turn_to(0.0)
		knob.turned.emit(-1)
		await t._frames(3)
		var out: float = bench_b.vice_jaw.offset()
		t.check("wound in on a screwdriver, the vice grips it: it leaves the hand, and the jaw and the handle stop at it (%.0f mm, %.0f degrees)" % [out * 1000, rad_to_deg(knob.angle)],
				bench_b.gripped == driver and driver.holder == null and driver.body.freeze and out > 0.004 and out < 0.06 and knob.angle > 0.1)
		var held := driver.body.global_transform * driver.box.get_center()
		await t._grip(t.left, false)
		await t._go(t.left, held + Vector3(-0.2, 0.05, 0), 6)
		await t._go(t.left, held, 6)
		await t._grip(t.left, true)
		await t._go(t.left, held + Vector3(-0.3, 0.1, 0), 8)
		t.check("a hand cannot pull it out of the shut vice", driver.holder == null and (driver.body.global_transform * driver.box.get_center()).distance_to(held) < 0.002)
		await t._grip(t.left, false)
		knob.turn_to(TAU * bench_b.VICE_TURNS)
		knob.turned.emit(1)
		await t._frames(2)
		t.check("unwound, the vice lets it go", bench_b.gripped == null and driver.enabled)
		await t._go(t.left, held, 6)
		await t._grip(t.left, true)
		t.check("and a hand takes it again", driver.holder == t.left)
		await t._grip(t.left, false)
		t.app.house.tidy()
		await t._frames(2)

	var drill_c: Carried = t._holdable("Loose drill", ROOM)
	var peg := room.find_child("drill peg", true, false) as MeshInstance3D
	t.check("the drill has a peg to hang on", peg != null)
	if bench_b and drill_c and peg:
		t.check("the drill is felt as six pieces, not one lump that fills its crook", drill_c.body.find_children("*", "CollisionShape3D", false, false).size() == 6)
		var peg_box: AABB = peg.global_transform * peg.mesh.get_aabb()
		var faces: PackedVector3Array = bench_b.drill_mesh.global_transform * bench_b.drill_mesh.mesh.get_faces()
		var over := INF   # how far over the peg's top the drill's own mesh is, at its nearest
		for k in 9:
			var from := Vector3(lerpf(peg_box.position.x, peg_box.end.x, (k + 0.5) / 9.0), peg_box.end.y, peg_box.get_center().z)
			for f in range(0, faces.size(), 3):
				var hit = Geometry3D.ray_intersects_triangle(from, Vector3.UP, faces[f], faces[f + 1], faces[f + 2])
				if hit != null:
					over = minf(over, hit.y - from.y)
		t.check("the drill rests on its peg (%.1f mm over it)" % (over * 1000), over < 0.003)
		var widest := 0.0
		for v: Vector3 in bench_b.drill_mesh.mesh.get_faces():
			if absf(v.y - bench_b.CHUCK_LOCAL.y) < 0.028:
				widest = maxf(widest, Vector2(v.x - bench_b.CHUCK_LOCAL.x, v.z - bench_b.CHUCK_LOCAL.z).length())
		t.check("the spinning sleeve holds the whole of the game's chuck inside it (%.1f mm inside 23.4)" % (widest * 1000), widest < 0.027 * cos(PI / 6))

	if hose_b and opener:
		var nozzle: Carried = hose_b.nozzle
		var tail := room.find_child("hose tail", true, false) as MeshInstance3D
		t.check("the hose's nozzle is the one that hangs on the wall", nozzle != null and nozzle == t._holdable("Loose hose nozzle", ROOM))
		var east_wall_x := at(5.6, 0, 0).x
		var tail_box: AABB = tail.global_transform * tail.mesh.get_aabb()
		var noz_box: AABB = nozzle.body.global_transform * nozzle.box
		var protrude_m := east_wall_x - minf(tail_box.position.x, noz_box.position.x)
		var noz_dir: Vector3 = (nozzle.body.global_basis * hose_b._tip).normalized()
		t.check("at rest, the garden hose tail and nozzle drape flat along the east wall instead of jutting out (%.0f mm from wall, tip.y=%.2f)" % [protrude_m * 1000.0, noz_dir.y],
				protrude_m < 0.22 and noz_dir.y < -0.90)
		t.check("hung up, all three loops are on the hook and no water runs", hose_b.loops_on_hook() == 3 and hose_b.paid == 0.0 and tail.visible and hose_b.water.flow == 0.0)
		opener.seconds = 0.3
		opener.press()
		await t._frames(30)
		var home: Vector3 = nozzle.body.global_position
		await t._go(t.right, home + Vector3(-0.25, 0, 0), 8)
		await t._go(t.right, home, 6)
		await t._grip(t.right, true)
		await t._go(t.right, at(4.4, 1.6, 1.2), 20)
		await t._frames(4)
		t.check("taken a metre off, the hose pays out behind the nozzle from the coil (%.2f m out, %d loops left)" % [hose_b.paid, hose_b.loops_on_hook()],
				nozzle.holder == t.right and hose_b.paid > 1.0 and not tail.visible and hose_b.loops_on_hook() < 3)
		t.check("with the tap shut no water comes", not hose_b.spraying and hose_b.water.flow == 0.0)
		t.right.global_basis = Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, deg_to_rad(20.0))   # facing out of the big door, a little up
		await t._go(t.right, at(4.2, -3.0, 0.9), 40)
		hose_b.open_spigot(1.0)
		await t._frames(10)
		var jet: PackedVector3Array = hose_b.jet
		t.check("out on the drive with the tap on, it sprays (%.2f m of hose out, %d loops left)" % [hose_b.paid, hose_b.loops_on_hook()], hose_b.spraying and jet.size() > 20 and hose_b.loops_on_hook() < 2)
		if jet.size() > 2:
			var bend := 0.0
			for i in range(2, jet.size()):
				bend = maxf(bend, rad_to_deg((jet[i - 1] - jet[i - 2]).angle_to(jet[i] - jet[i - 1])))
			var lands := jet[jet.size() - 1]
			t.check("the stream is one smooth arc (it bends at most %.1f degrees from one step to the next)" % bend, bend < 6.0)
			t.check("the water starts where the arc ends: no column stands on the landing (%.0f mm off)" % (hose_b.water.global_position.distance_to(lands) * 1000), hose_b.water.global_position.distance_to(lands) < 0.02)
			t.check("it lands on the drive, metres from the nozzle (%s)" % lands, lands.z > at(0, -5.0, 0).z and lands.y < 0.1 and lands.distance_to(jet[0]) > 3.0)
		hose_b.open_spigot(0.0)
		t.right.global_basis = Basis.IDENTITY
		await t._go(t.right, at(4.4, 1.6, 1.2), 20)
		t.right.global_transform = nozzle._home * nozzle._grip.affine_inverse()
		await t._frames(6)
		await t._grip(t.right, false)
		await t._frames(4)
		t.right.global_transform = Transform3D(Basis.IDENTITY, at(4.0, 1.6, 1.2))
		t.check("hung up, the hose starts back onto the hook", nozzle.body.freeze and hose_b.paid > 0.5)
		await t._frames(150)
		t.check("and winds all the way back: three loops and the tail (%.2f m still out)" % hose_b.paid, hose_b.paid == 0.0 and hose_b.loops_on_hook() == 3 and tail.visible and nozzle.body.global_position.distance_to(home) < 0.01)

		# Carried over the car to its far side, the hose goes round the car, not through it (D11).
		var car := room.find_child("marges car", false, false) as MeshInstance3D
		var car_box: AABB = car.global_transform * car.mesh.get_aabb()
		await t._go(t.right, home + Vector3(-0.25, 0, 0), 8)
		await t._go(t.right, home, 6)
		await t._grip(t.right, true)
		for stop: Vector3 in [at(4.2, 1.4, 1.75), at(2.3, 1.2, 1.8), at(1.0, 1.2, 1.8), at(0.95, 1.2, 1.0)]:
			await t._go(t.right, stop, 14)
		await t._frames(6)
		var inside := 0
		var lowest := INF
		var drawn: PackedVector3Array = hose_b._hose.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if hose_b._hose.mesh.get_surface_count() > 0 else PackedVector3Array()
		for v: Vector3 in drawn:
			lowest = minf(lowest, v.y)
			if car_box.grow(-0.01).has_point(v):
				inside += 1
		t.check("held on the far side of the car, the hose goes round it: %d of its %d points are inside the car's box, %.2f m out" % [inside, drawn.size(), hose_b.paid],
				nozzle.holder == t.right and drawn.size() > 100 and inside == 0 and hose_b.paid > 4.0)
		t.check("and it lies on the floor, not under it (lowest point %.3f m)" % lowest, lowest > -0.005)
		await t._grip(t.right, false)
		t.app.house.tidy()
		await t._frames(4)
		t.check("tidied from there, the hose is back on its hook", hose_b.paid == 0.0 and hose_b.loops_on_hook() == 3)
		t.app.house.tidy()
		await t._frames(4)
