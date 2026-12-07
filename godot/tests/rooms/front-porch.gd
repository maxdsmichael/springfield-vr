# The front porch's own test, run by tests/test_house.gd (see README.md here). The app starts here,
# outside the front door: ring the bell, open the door from outside, walk in, and walk back out. Also the
# front steps, and what is drawn from the porch.
extends RefCounted

const ROOM := "front-porch"
const FACE := 5.48   # Godot z of the house front's outside face (house y -5.48); the hall's own wall is 5.24

var t: Node


# The stick, held forward or back, as test_house.gd's _stairs does it.
class Stick extends XRToolsMovementProvider:
	var push := Vector2.ZERO

	func physics_movement(_dt: float, body: XRToolsPlayerBody, _exclusive: bool) -> bool:
		body.ground_control_velocity = push
		return false


func run(test: Node) -> void:
	t = test
	await _start()
	await _doorbell()
	await _door_from_outside()
	await _walk_in_and_out()
	await _front_steps()
	await _what_is_drawn()
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	await t._frames(10)


# The start: on the front step, facing the front door from about 1.2 m, the bell push within a step.
func _start() -> void:
	var house: House = t.app.house
	t.app.player.spawn(house.spawn_at, house.spawn_yaw)
	await t._frames(20)
	var feet: Vector3 = t.app.player.body.global_position
	t.check("you start on the front porch (%s)" % feet, t.app.house.view.rooms_at(feet + Vector3(0, 1.6, 0)) == ["front-porch"])
	t.check("standing on the front step, level with the hall's floor (%.2f m)" % feet.y, absf(feet.y) < 0.03)
	t.check("facing north, at the door", is_zero_approx(house.spawn_yaw))
	t.check("1.2 to 1.5 m from the front door (%.2f m)" % (feet.z - FACE), feet.z - FACE > 1.15 and feet.z - FACE < 1.5 and absf(feet.x - 5.64) < 0.5)
	var button: PushButton = t._button("moving doorbell button", ROOM)
	if button:
		var to_bell := Vector2(button.part.global_position.x - feet.x, button.part.global_position.z - feet.z).length()
		t.check("the bell push is a short reach away (%.2f m)" % to_bell, to_bell < 1.4)


# The bell push is outside, on the house front by the door's latch side. It rings the chime box inside
# the front hall: ding as it goes in, dong as it comes out.
func _doorbell() -> void:
	var bell: Node = t._behaviour("doorbell (doorbell)")
	var button: PushButton = t._button("moving doorbell button", ROOM)
	t.check("there is a doorbell on the porch with a button", bell != null and button != null)
	if bell == null or button == null:
		return
	var at := button.part.global_position
	t.check("the bell push is on the outside of the house front (%.3f)" % at.z, at.z > FACE and at.z < FACE + 0.05)
	t.check("east of the door, by its latch, at hand height above the step (%.2f m up)" % at.y, at.x > 6.2 and at.x < 6.7 and at.y > 1.05 and at.y < 1.35)
	t.check("its chime box is inside, in the front hall", bell.chime != null and t._in_room(bell.chime, "front-hall") and bell._at().z < 5.24)
	t.check("its sounds have been made", Sounds.stream("doorbell_ding") != null and Sounds.stream("doorbell_dong") != null)
	var rang: int = bell.rang
	var donged: int = bell.donged
	await t._press(button)
	t.check("pushed in, it rings ding (%d)" % (bell.rang - rang), bell.rang == rang + 1)
	await t._frames(40)
	t.check("let out, it rings dong after it (%d)" % (bell.donged - donged), bell.donged == donged + 1)
	bell.hit(null, at, 4.0)
	await t._frames(40)
	t.check("something thrown at the button rings it too", bell.rang == rang + 2 and bell.donged == donged + 2)


# The front door, from outside: not locked, taken by its outside knob, it swings in, into the hall.
func _door_from_outside() -> void:
	var door: Door = t._holdable("front door", "front-hall")
	t.check("the front door is there, shut and not locked", door != null and absf(door.angle()) < 0.001 and not door.locked())
	if door == null:
		return
	t.check("it is the house's entrance (a setting that opens every door leaves it to you)", door.entrance)
	var others: Array = t.app.get_tree().get_nodes_in_group(Holdable.GROUP).filter(func(h: Node) -> bool: return h is Door and h != door and h.entrance)
	t.check("and no other door is", others.is_empty())
	var outside: Array = door.knobs.filter(func(k: Node3D) -> bool: return String(k.name).ends_with("knob beyond"))
	t.check("it has a knob on its outside face", outside.size() == 1)
	if outside.is_empty():
		return
	var at: Vector3 = outside[0].global_position
	t.check("the outside knob is in the doorway, reachable from the step (%.2f m in, %.2f m up)" % [FACE - at.z, at.y], at.z > 5.24 and at.z < FACE and at.y > 0.85 and at.y < 1.05)
	var back := Vector3(0, 0, 0.35)   # out on the porch
	await t._go(t.left, at + back)
	await t._go(t.left, at)
	await t._grip(t.left, true)
	t.check("a hand takes the front door by its outside knob", door.holder == t.left)
	await t._swing(t.left, door, at, 75)
	t.check("pushed, it swings in with the hand (%.0f degrees)" % rad_to_deg(door.angle()), absf(rad_to_deg(door.angle()) - 75) < 6)
	var middle: Vector3 = (door.part as Node3D).global_transform * (door.part as MeshInstance3D).get_aabb().get_center()
	t.check("into the hall, not out onto the porch (its middle is %.2f m inside)" % (5.24 - middle.z), middle.z < 5.24)
	await t._grip(t.left, false)
	await t._frames(20)
	t.check("let go, it stays open (%.0f degrees)" % rad_to_deg(door.angle()), rad_to_deg(door.angle()) > 60)
	await t._go(t.left, t.left.global_position + back * 2.0)


# With the door open, the stick walks you from the step into the hall, and back out onto the step.
func _walk_in_and_out() -> void:
	var door: Door = t._holdable("front door", "front-hall")
	if door == null:
		return
	door.set_angle(deg_to_rad(95.0))
	var body: XRToolsPlayerBody = t.app.player.body
	var stick := Stick.new()
	body._movement_providers.append(stick)
	t.app.player.spawn(t.app.house.spawn_at, 0.0)
	await t._frames(20)
	stick.push = Vector2(0, t.app.player.walker.max_speed)
	for i in 600:
		await t.app.get_tree().physics_frame
		if body.global_position.z < 4.6:   # in the hall, short of the foot of the stairs
			break
	var at := body.global_position
	t.check("the stick walks you in through the front door to the hall (you are at %s)" % at, at.z < 4.6 and absf(at.y) < 0.03)
	stick.push = Vector2(0, -t.app.player.walker.max_speed)
	for i in 600:
		await t.app.get_tree().physics_frame
		if body.global_position.z > 6.7:
			break
	at = body.global_position
	t.check("and back out onto the front step (you are at %s)" % at, at.z > 6.7 and absf(at.y) < 0.03)
	stick.push = Vector2.ZERO
	body._movement_providers.erase(stick)
	stick.free()
	door.tidy()


# The lawn and the walk are two steps below the house floor. The stick walks you up the front steps
# onto the step by the door, and down again; off the edge of the step, you drop onto the lawn.
func _front_steps() -> void:
	var body: XRToolsPlayerBody = t.app.player.body
	var stick := Stick.new()
	body._movement_providers.append(stick)
	t.app.player.spawn(Vector3(5.64, -0.33, 8.6), 0.0)   # on the front walk, facing the house
	await t._frames(30)
	var at := body.global_position
	t.check("on the front walk you stand two steps down (%.2f m)" % at.y, absf(at.y + 0.33) < 0.03)
	stick.push = Vector2(0, t.app.player.walker.max_speed)
	for i in 400:
		await t.app.get_tree().physics_frame
		if body.global_position.z < 6.6:
			break
	at = body.global_position
	t.check("the stick walks you up the front steps (you are at %s)" % at, at.z < 6.6 and absf(at.y) < 0.03)
	stick.push = Vector2(0, -t.app.player.walker.max_speed)
	for i in 400:
		await t.app.get_tree().physics_frame
		if body.global_position.z > 8.2:
			break
	at = body.global_position
	t.check("and back down them to the walk (you are at %s)" % at, at.z > 8.2 and absf(at.y + 0.33) < 0.03)
	stick.push = Vector2.ZERO
	t.app.player.spawn(Vector3(3.0, -0.34, 9.5), 0.0)   # on the lawn, west of the walk
	await t._frames(30)
	at = body.global_position
	t.check("on the lawn you stand on the grass, not on the slab under the house (%.2f m)" % at.y, absf(at.y + 0.34) < 0.03)
	body._movement_providers.erase(stick)
	stick.free()


# From the start, the porch is drawn, and of the hall only the shut door's doorway. Open the door and
# the hall is drawn. From the hall, looking out of the open door, the porch is.
func _what_is_drawn() -> void:
	var view: RoomView = t.app.house.view
	var door: Door = t._holdable("front door", "front-hall")
	if not view.on or door == null:
		t.check("the porch is in the house's rooms", false)
		return
	t.check("the porch is one of the house's rooms, with a doorway to the hall", view.rooms.has(ROOM) and "front-hall" in view.neighbours(ROOM))
	var camera := Camera3D.new()
	camera.fov = 90.0
	t.add_child(camera)
	camera.make_current()
	door.set_angle(0.0)
	camera.look_at_from_position(Vector3(5.9, 1.6, 6.68), Vector3(5.64, 1.2, 5.48))
	await t._frames(3)
	view.settle()
	t.check("from the start, the porch is drawn", view.drawn.has("room " + ROOM))
	t.check("and the hall isn't, behind the shut door", not view.drawn.has("room front-hall") and not view.drawn.has("room living-room"))
	door.set_angle(deg_to_rad(80.0))
	await t._frames(3)
	t.check("open the door and the hall is drawn", view.drawn.has("room front-hall"))
	camera.look_at_from_position(Vector3(5.4, 1.6, 2.8), Vector3(5.7, 1.1, 8.5))
	await t._frames(3)
	t.check("from the hall, the porch is drawn through the open door", view.drawn.has("room " + ROOM))
	t.app.head.make_current()
	camera.queue_free()
	await t._frames(2)
	door.tidy()
