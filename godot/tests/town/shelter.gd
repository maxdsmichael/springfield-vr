# PC town, --xr-mode off --fixed-fps 72 -- --run-shot-script res://tests/town/shelter.gd
extends Node

const LAWN := -.34
const FLOOR_Y := -2.86
var town: Node
var rig: Player
var door: Door
var down := {}
var failures := 0
var checks := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("SHELTER FAIL ", label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


# Exercise the usual player body and its stair ramps, including stops on the incline.
func _walk(to: Vector3) -> void:
	var body := rig.body
	var budget := ceili((body.global_position.distance_to(to) / 1.9 + 1.2) * Engine.physics_ticks_per_second)
	for i in budget:
		var delta := to - body.global_position
		delta.y = 0
		if delta.length() < .08:
			break
		var local := rig.head.global_basis.inverse() * delta
		town.travel._keyboard.push = Vector2(local.x, -local.z).normalized() * minf(2.5, delta.length() * 6.)
		await get_tree().physics_frame
	town.travel._keyboard.push = Vector2.ZERO
	await _frames(12)
	var at := body.global_position
	print("SHELTER feet ", at)
	if at.distance_to(to) >= .22 and body.get_slide_collision_count():
		print("SHELTER hit ", body.get_last_slide_collision().get_collider())
	_check(at.distance_to(to) < .22, "walking to %s reached %s" % [to, at])


func _hold(hand: XRController3D, at: Vector3) -> void:
	hand.global_transform = Transform3D(Basis.IDENTITY, at)
	await _frames(5)
	down[hand] = true
	await _frames(8)


func _release(hand: XRController3D) -> void:
	down[hand] = false
	await _frames(8)
	hand.position.y = .24


func _swing(hand: XRController3D, knob: Node3D, finish: float) -> void:
	var start := door.angle()
	var arm := knob.global_position - door._pivot
	await _hold(hand, knob.global_position)
	_check(door.holder == hand, "take " + knob.name)
	for i in 62:
		hand.global_position = door._pivot + arm.rotated(door._axis, (finish - start) * smoothstep(0., 61., i))
		await _frames(1)
	await _frames(10)
	await _release(hand)
	_check(absf(door.angle() - finish) < .06, "swing to %.2f reached %.2f" % [finish, door.angle()])


func _take(item: Carried) -> void:
	var hand := rig.right
	var pos := item.body.to_global(item.box.get_center())
	await _hold(hand, pos)
	_check(item.holder == hand, "grip " + item.looks.name)
	for i in 32:
		hand.global_position = pos + Vector3(0, .04, .37) * (i + 1) / 32.
		await _frames(1)
	_check(item.body.to_global(item.box.get_center()).z > pos.z + .29, "lift " + item.looks.name)
	await _release(hand)
	_check(not item.holder, "release " + item.looks.name)


func _mouse(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	town.travel._input(event)
	await _frames(15)


func _sit(x: float, side: float) -> void:
	rig.spawn(Vector3(x, FLOOR_Y, -13.8), 0.)
	await _frames(18)
	rig.head.look_at(Vector3(x + side * .47, FLOOR_Y + .44, -13.8))
	# Scroll to full reach for a seat down at knee height.
	for i in 8:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		town.travel._input(wheel)
	await _mouse(true)
	await _mouse(false)
	await _frames(40)
	_check(rig.seated, "take a seat with the mouse at x=%.2f" % x)
	rig.stand()
	await _frames(65)
	_check(not rig.seated, "stand up")


func _press_pad(button: PushButton) -> void:
	var at := button._out_at()
	PushButton.fake_tips = [[at, at]]


func _cooler(room: Node3D, cup: Carried) -> void:
	var machine: Node = room.get_node("reserve water").get_meta("behaviour")
	var vessel := cup.body.get_meta("portable_vessel") as Vessel
	rig.spawn(Vector3(-5.5, FLOOR_Y, -12.89), 0.)
	var cold: PushButton = machine.taps[0]
	var warm: PushButton = machine.taps[1]
	rig.head.look_at(cold.part.global_position)
	await _frames(20)
	print("COOLER at ", cold.part.global_position, " cup ", vessel.global_position, " holds ", vessel.holds)
	_check(not machine.is_physics_processing(), "cooler sleeps at rest")
	_check(not Sounds.takes("cooler_glug").is_empty(), "cooler bubble recording")
	# A keyboard press follows the desktop ray. Tracked hands use the same pads.
	if DisplayServer.get_name() == "headless":
		var key := InputEventKey.new()
		key.keycode = KEY_Q
		key.pressed = true
		town.travel._input(key)
		await _frames(16)
		_check(cold.down and not warm.down, "Q reaches the cold button")
		key.pressed = false
		town.travel._input(key)
	else:
		_press_pad(cold)
		await _frames(16)
		PushButton.fake_tips = []
	await _frames(9)
	var before := vessel.water
	_check(before > .01 and machine.bubbles == 0, "a short press pours without a glug")
	var full_level: float = machine.head
	_press_pad(cold)
	for i in 110:
		await _frames(1)
		if machine.bubbles > 0:
			break
	var pocket: Vector4 = machine.jug.get_instance_shader_parameter(&"pocket")
	_check(machine.bubbles == 1 and pocket.w > .025, "bubble breaks free at the neck")
	_check(machine.glug.playing, "recording sounds as the bubble detaches")
	PushButton.fake_tips = []
	await _frames(8)
	var draw: float = machine.FULL - machine.remaining
	print("COOLER draw ", draw, " caught ", vessel.water, " level ", machine.head, " bubbles ", machine.bubbles)
	_check(absf(draw - vessel.water) < .005 and vessel.water > before, "cup catches what the jug lost")
	_check(machine.head < full_level and machine.streams[0].flow == 0., "water line drops and flow stops")
	await _frames(16)
	var rising: Vector4 = machine.jug.get_instance_shader_parameter(&"pocket")
	_check(rising.y > pocket.y + .06 and rising.w > .025, "bubble rises after release")
	await _frames(67)
	_check(not machine.is_physics_processing() and machine.jug.get_instance_shader_parameter(&"pocket") == Vector4.ZERO, "bubble reaches surface and cooler rests")
	_check(is_equal_approx(draw, machine.FULL - machine.remaining), "no leak after release")
	_press_pad(warm)
	await _frames(10)
	_check(warm.down and machine.streams[1].temperature > 0 and machine.streams[1].flow > 0, "warm tap runs")
	# The final sip is smaller than one physics step, even with both taps held.
	machine.remaining = .0008
	PushButton.fake_tips = [[cold._out_at(), cold._out_at()], [warm._out_at(), warm._out_at()]]
	await _frames(7)
	_check(machine.remaining < .00001 and machine.streams[0].flow == 0 and machine.streams[1].flow == 0, "empty jug stops")
	PushButton.fake_tips = []
	await _frames(5)
	town.tidy()
	await _frames(12)
	_check(machine.remaining == machine.FULL and vessel.water < .001, "clean cup and fresh jug after tidy")


func _pour_view() -> void:
	var machine: Node = town.house.get_node("flanders-shelter/reserve water").get_meta("behaviour")
	town.travel._hud.hide()
	var camera := Camera3D.new()
	add_child(camera)
	rig.spawn(Vector3(-5.8, FLOOR_Y, -13.4), 0.)
	camera.fov = 61
	camera.look_at_from_position(Vector3(-5.77, -1.54, -13.15), Vector3(-4.935, -1.76, -12.295))
	camera.make_current()
	town.house.view.look(camera)
	town.house.view.settle()
	await _frames(52)
	_press_pad(machine.taps[0])
	await _frames(107)
	PushButton.fake_tips = []
	await _frames(98)


# Optional local review from the approach, the landing and both sides of the door.
func _views(folder: String) -> void:
	town.travel._hud.hide()
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	for shot in [
		["garden", Vector3(-8.22, 1.36, -4.65), Vector3(-6.55, -.98, -8.4)],
		["steps", Vector3(-6.45, 1.1, -5.86), Vector3(-6.62, -1.5, -9.8)],
		["landing", Vector3(-6.38, -.38, -8.88), Vector3(-6.65, -1.58, -11.6)],
		["room", Vector3(-6.61, -1.39, -11.9), Vector3(-6.59, -1.87, -15.64)],
		["pantry", Vector3(-5.83, -1.46, -13.81), Vector3(-7.49, -1.79, -15.56)],
		["exit", Vector3(-7.62, -1.28, -14.91), Vector3(-6.01, -1.84, -11.67)]
	]:
		rig.spawn(Vector3(shot[1].x, shot[1].y - 1.55, shot[1].z), 0.)
		camera.look_at_from_position(shot[1], shot[2])
		town.house.view.look(camera)
		town.house.view.settle()
		await _frames(24)
		await RenderingServer.frame_post_draw
		var path := folder.path_join(shot[0] + ".png")
		print("SHELTER view ", shot[0], " ", get_viewport().get_texture().get_image().save_png(path))


func run(app: Node) -> void:
	town = app
	rig = app.player
	app.seasons.choose("clear")
	await _frames(14)
	var args := OS.get_cmdline_user_args()
	if "--pour-view" in args:
		await _pour_view()
		return
	if "--views" in args and DisplayServer.get_name() != "headless":
		await _views(args[args.find("--views") + 1])
		return
	var room := app.house.get_node("flanders-shelter") as Node3D
	var steps := app.house.get_node("flanders-steps") as Node3D
	var goods := {}
	for item: Holdable in get_tree().get_nodes_in_group(Holdable.GROUP):
		if item is Door and steps.is_ancestor_of(item.part):
			door = item
		if item is Carried and item.looks and room.is_ancestor_of(item.looks):
			goods[String(item.looks.name)] = item
	_check(door and door.knobs.size() == 2 and door.angle() < .02, "two-sided door starts shut")
	if not door or door.knobs.size() != 2:
		get_tree().quit(1)
		await get_tree().create_timer(60.).timeout
	var fragment: Carried = goods["comet fragment"]
	var shelf := fragment.body.global_position
	_check(room.get_node("west bench").get_meta("behaviour").seats.size() == 5, "five west seats")
	_check(room.get_node("east bench").get_meta("behaviour").seats.size() == 4, "four east seats")
	_check(not app.weather.cover.under_roof(Vector3(-6.6, -1.5, -10.7)), "steps open to sky")
	_check(app.weather.cover.under_roof(Vector3(-6.6, -1.5, -13.8)), "sheltered behind door")
	rig.spawn(app.destinations.flanders, 0.)
	await _frames(20)
	# Follow the sidewalk beyond the mailbox and pickets.
	await _walk(Vector3(-6., LAWN, 12.12))
	await _walk(Vector3(-14.3, LAWN, 12.12))
	await _walk(Vector3(-14.3, LAWN, -5.15))
	await _walk(Vector3(-6.6, LAWN, -5.15))
	await _walk(Vector3(-6.6, -1.6, -8.05))
	await _walk(Vector3(-6.6, FLOOR_Y, -11.02))
	var saved: Callable = app.grabber.squeeze
	app.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return down.get(c, false)
	var outer := door.knobs[0] if door.knobs[0].global_position.z > door.knobs[1].global_position.z else door.knobs[1]
	var inner := door.knobs[1] if outer == door.knobs[0] else door.knobs[0]
	await _swing(rig.right, outer, door.high)
	await _walk(Vector3(-6.6, FLOOR_Y, -13.4))
	await _swing(rig.left, inner, 0.)
	var light: Node = room.get_node("light switch").get_meta("behaviour")
	light.flip()
	_check(not light.on, "lights out")
	light.flip()
	_check(light.on, "lights on")
	var block: String = app.lots[app.index.flanders].block
	app._district(block, false)
	_check(not room.get_meta("district_on") and not steps.get_meta("district_on"), "744 power cut")
	app._district(block, true)
	_check(room.get_meta("district_on") and steps.get_meta("district_on"), "744 power restored")
	var tv: Node = room.get_node("shelter television").get_meta("behaviour")
	tv.on_button.press()
	await _frames(12)
	_check(tv.on, "TV on")
	tv.off_button.press()
	await _frames(12)
	_check(not tv.on, "TV off")
	await _walk(Vector3(-5.32, FLOOR_Y, -14.95))
	await _take(fragment)
	await _walk(Vector3(-7.9, FLOOR_Y, -14.95))
	await _take(goods["beans 5"])
	await _walk(Vector3(-6.6, FLOOR_Y, -13.4))
	await _swing(rig.left, inner, door.high)
	await _walk(Vector3(-6.6, FLOOR_Y, -10.86))
	await _walk(Vector3(-6.6, -1.6, -8.05))
	await _walk(Vector3(-6.6, LAWN, -5.15))
	await _walk(Vector3(-8.45, LAWN, -5.15))
	await _walk(Vector3(-8.45, LAWN, -13.8))
	await _walk(Vector3(-6.6, LAWN, -13.8))
	app.grabber.squeeze = saved
	app.tidy()
	await _frames(20)
	_check(door.angle() < .02, "tidy shuts the door")
	_check(fragment.body.global_position.distance_to(shelf) < .03, "tidy restocks the shelf")
	if DisplayServer.get_name() == "headless":
		rig.spawn(Vector3(-6.34, FLOOR_Y, -11.12), 0.)
		await _frames(18)
		rig.head.look_at(outer.global_position)
		await _mouse(true)
		_check(door.holder == rig.right, "take the knob with the mouse")
		await _mouse(false)
		await _sit(-8., -1.)
		await _sit(-5.2, 1.)
	await _cooler(room, goods["cooler cup"])
	print("SHELTER ", "PASS" if not failures else "FAIL", " checks=", checks, " failures=", failures)
	if failures:
		get_tree().quit(1)
		await get_tree().create_timer(60.).timeout
