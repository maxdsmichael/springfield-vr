extends Node
## Santa's Route, from the invitation to the text from home. Desktop only.
## A fixed rate gives every movie frame two physics steps. This script
## drives the same car, handset, grabber and attractions the player uses.
## A shot script always gets a fresh in-memory round in delivery.gd.

const Travel = preload("res://town/travel/travel.gd")
const Driver = preload("res://tests/town/santa_driver.gd")
const Cabin = preload("res://tests/town/santa_cabin.gd")
const FPS := 36
const WRIST := Basis(Vector3.UP, .85) * Basis(Vector3.RIGHT, -.19)
# Reach down the side of the package. Keep the cuff above the neighbouring
# box and the forearm inside the well until the box clears the sill.
const CARRY := Basis(Vector3.RIGHT, -.97) * Basis(Vector3.UP, -.10)
const GRIP := Vector3(.175, .107, -.019)
var _app: Node
var _event: Node
var _head: Camera3D
var _car: Node3D
var _right: XRController3D
var _left: XRController3D
var _pilot: Driver
var _cabin: Cabin
var _down := {}
var _black: ColorRect
var _quick := false
var _fault := false
var _steps := 0.
var _motion := 0.


# A 4K render can be larger than the physical display. Render at the
# requested size, then let the window shrink just the preview. Increase
# the two UI textures separately, keeping their original tap coordinates.
func _uhd() -> void:
	get_window().content_scale_size = Vector2i(3840, 2160)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	var phone: Node = _event.phone
	for child in phone._flat.get_children():
		if child is TextureRect:
			child.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	for view: SubViewport in [phone._view, _event.visitors._view]:
		view.size_2d_override = view.size
		view.size_2d_override_stretch = true
		view.size *= 3
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
	phone._flat.scale = Vector2.ONE * 2.4
	phone._flat.position = ((Vector2(3840, 2160) - phone.PIXELS * phone._flat.scale) * Vector2(.83, .5)).round()
	phone.desktop_box = Rect2(phone._flat.position, phone.PIXELS * phone._flat.scale)
	var notice: Label = _event._notice
	notice.add_theme_font_size_override("font_size", 42)
	notice.add_theme_stylebox_override("normal", Menu._box(Menu.CREAM, 6, 30, 7, Vector2(38, 21)))
	notice.position.y = 72.


func _mark(title: String) -> void:
	print("MARK ", Engine.get_process_frames(), " ", title)
	print("DAYLIGHT ", _app.house.solar_hour, " lamps ", _app.lamps, " decorations ", _app.festivals._evening, " sky ", _app.weather.mode)


func _check(ok: bool, message: String) -> bool:
	if not ok:
		print("FAIL ", Engine.get_process_frames(), " ", message)
		_fault = true
		_pilot.release()
		get_tree().quit(1)
	return ok


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _pause(seconds: float) -> void:
	if _quick:
		await _frames(5)
		return
	# Tiny, slow corrections while reading a tag or waiting for a reply.
	# Return to the exact starting pose so a hand stays on its target.
	var start := _head.basis
	var n := roundi(seconds * FPS)
	var still: bool = _event.phone.open or _app.player.seated or _car.driven
	for i in n:
		if not still:
			var t := (i + 1.) / n
			var shift := sin(PI * t) * .007
			_head.basis = start * Basis(Vector3.UP, shift * sin(3.7 * t + _steps)) * Basis(Vector3.RIGHT, shift * cos(4.53 * t))
		await get_tree().process_frame


func _curtain(dark: bool) -> void:
	_black.show()
	var n := 2 if _quick else 11
	for i in n:
		var u := smoothstep(0., 1., (i + 1.) / n)
		_black.color.a = u if dark else 1. - u
		await get_tree().process_frame
	_black.visible = dark


func _key(code: Key, settle := 5) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		get_viewport().push_input(e, true)
	await _frames(settle)


func _tap(x: float, y: float) -> void:
	var rect: Rect2 = _event.phone.desktop_box
	var p := rect.position + Vector2(x / 400., y / 720.) * rect.size
	var hover := InputEventMouseMotion.new()
	hover.position = p
	get_viewport().push_input(hover, true)
	await _frames(6)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		get_viewport().push_input(e, true)
		await _frames(4)


# Use the same bubbles and map links that the other hand taps in VR.
func _follow_text(key: String) -> void:
	var screen: Control = _event.phone.screen
	print("TEXT sent ",key," ",Engine.get_process_frames())
	if key == "flanders":
		for i in FPS * 12:
			if screen._buttons.reply.visible:
				break
			await get_tree().process_frame
		if not _check(screen._buttons.reply.visible, "typed the beard question"):
			return
		await _pause(.84)
		await _tap(347,557)
	for i in 6*FPS:
		if screen._buttons.address.visible:
			break
		await get_tree().process_frame
	if not _check(screen._buttons.address.visible, "address arrived for "+key):
		return
	print("TEXT link ",key," ",Engine.get_process_frames())
	await _pause(3.48 if key=="flanders" else 2.05)
	var at: Vector2 = screen._buttons.address.get_rect().get_center()
	await _tap(at.x,at.y)
	if not _check(screen._preview == key, "preview " + key):
		return
	await _pause(1.27)
	await _tap(335,564)
	_check(screen._page=="Map" and _event.rounds.target()==key, "message opens directions to "+key)
	print("TEXT map ",key," ",Engine.get_process_frames())


func _read_text(key: String) -> void:
	var screen: Control = _event.phone.screen
	if screen.notice.visible and screen.notice.contact == key and screen.notice._age < screen.notice.DURATION - .6:
		await _tap(161,84)
	else:
		if screen._page != "Messages":
			var icon: Vector2 = screen._buttons.Messages.get_rect().get_center()
			await _tap(icon.x,icon.y)
		if not _check(screen._buttons["thread_" + key].visible, "received " + key):
			return
		await _pause(1.27)
		var row: Vector2 = screen._buttons["thread_" + key].get_rect().get_center()
		await _tap(row.x,row.y)
	_check(screen._page == "Chat" and screen._texts.contact == key, "read " + key)


func _route(key: String) -> void:
	await _key(KEY_P)
	if not _check(_event.phone.open, "open phone before " + key):
		return
	await _pause(1.34)
	if key == "school":
		# Let one banner expire and find Lisa in the inbox.
		await _frames(6*FPS)
	await _read_text(key)
	await _pause(2.06)
	await _tap(216,562)
	await _follow_text(key)
	if not _check(_event.rounds.target() == key, "pin " + key):
		return
	await _pause(1.73)
	await _key(KEY_P)


# Feed a tracked origin on foot. Keep hand poses relative to the level
# direction of travel, so looking down doesn't tip a gift into the ground.
func _body(eye: Vector3, basis: Basis, fov: float) -> void:
	_app.player.global_transform = Transform3D(Basis.IDENTITY, eye - _head.position)
	_head.basis = basis
	_head.fov = fov


func _rest(side: float, carrying := false) -> Transform3D:
	var yaw := Basis(Vector3.UP, _head.global_rotation.y)
	if carrying:
		return Transform3D(yaw*CARRY,_head.global_position+yaw*Vector3(.361,-.372,-.547))
	var idle := Travel.REST_LEFT if side < 0. else Travel.REST_RIGHT
	return Transform3D(yaw,_head.global_position-Vector3.UP*1.6) * idle


func _place(eye: Vector3, aim: Vector3, fov := 63.) -> void:
	_app.player.body.enabled = false
	_body(eye, Basis.looking_at(aim - eye), fov)
	_left.global_transform = _rest(-1)
	_right.global_transform = _rest(1)
	_app.player.reset_physics_interpolation()


func _move(seconds: float, eye: Vector3, aim: Vector3, fov: float, carrying := false) -> void:
	var start := _head.global_transform
	var begin := _head.fov
	var end := Basis.looking_at(aim - eye)
	var first := _right.global_transform
	var span := start.origin.distance_to(eye)
	var walking := span > .88
	var n := maxi(3, roundi(seconds * (9 if _quick else FPS)))
	var cadence := 8.65 + .32 * sin(_steps)
	var scan := .028 * cos(_steps) if walking else .006
	for i in n:
		var t := float(i + 1) / n
		var u := smoothstep(0., 1., t)
		# Ease into a walk, keep a steady speed through the middle.
		var stride := clampf(.5 - absf(t - .5), 0., .12)
		var v := (t - .06) / .88
		if stride < .12:
			v = stride * stride / (.24 * .88)
			if t > .5:
				v = 1. - v
		var ease := sin(t * PI)
		var phase := _motion + v * span * cadence
		var stride_weight := ease * minf(1., span)
		var bob := sin(phase) * .013 * stride_weight
		var sway := sin(phase * .5) * .019 * stride_weight
		var look := start.basis.slerp(end, smoothstep(0., 1., t + ease * .054))
		look *= Basis(Vector3.UP, ease * scan * sin(4.8 * t)) * Basis(Vector3.RIGHT, bob * .28)
		var here := start.origin.lerp(eye, v) + Vector3.UP * bob + look.x * sway
		_body(here, look, lerpf(begin, fov, u))
		_left.global_transform = _rest(-1)
		var hand := _rest(1, carrying)
		if carrying:
			hand.origin += look.x * (sway * .68) - Vector3.UP * bob * .55
			hand.basis *= Basis(Vector3.FORWARD, sway * 1.6)
		_right.global_transform = first.interpolate_with(hand, smoothstep(0., .31, t))
		await get_tree().process_frame
	_motion += span * cadence
	_steps += span


func _reach(at: Vector3, basis: Basis, seconds: float, hand: XRController3D = null, arc := Vector3.ZERO) -> void:
	if not hand:
		hand = _right
	var start := hand.global_transform
	var end := Transform3D(basis, at)
	var n := maxi(3, roundi(seconds * FPS))
	for i in n:
		var t := (i + 1.) / n
		var pose := start.interpolate_with(end, smoothstep(0., 1., t + .066 * sin(t * PI)))
		if arc != Vector3.ZERO:
			pose.origin += arc * sin(PI * t)
		elif not _down.get(hand, false):
			pose.origin.y += minf(.047, .095 * start.origin.distance_to(end.origin)) * sin(PI * t)
		hand.global_transform = pose
		await get_tree().process_frame


func _grip(down: bool, hand: XRController3D = null) -> void:
	_down[hand if hand else _right] = down
	await _frames(7)


func _mirror() -> void:
	var glass := Vector3(10.84, 1.45, -6.11)
	var centre := glass + Vector3.LEFT * .79
	_place(centre, glass, 39.)
	await _frames(14)
	await _curtain(false)
	await _pause(.73)
	# Look up at the pom and down at the beard before trying a wave.
	await _move(.46, centre + Vector3(-.025,.012,.042), glass + Vector3(0,.09,.068), 39.)
	await _move(.61, centre + Vector3(.023,-.031,.048), glass + Vector3(0,-.146,.01), 37.)
	await _pause(.38)
	await _move(.6, centre, glass, 39.)
	var xf := _head.global_transform
	await _reach(xf * Vector3(.22, -.12, -.32), xf.basis * WRIST, .85)
	for side in [-1, 1, -1, 1]:
		await _reach(xf * Vector3(.22 + .047 * side, -.09, -.33), xf.basis * Basis(Vector3.BACK, -.35 * side) * WRIST, .32)
	await _reach(_rest(1).origin, xf.basis * WRIST, .65)
	await _move(1.45, centre + Vector3(0, -.05, -.12), glass, 33.)
	await _pause(1.15)
	await _curtain(true)


func _boot() -> void:
	var latch: Vector3 = _event.trunk.to_global(_event.trunk.LATCH)
	# Walk around the rear corner on the side we are actually standing on.
	var side := signf(_car.to_local(_head.global_position).x)
	if _event.rounds.delivered.size() == 4:
		# Step up onto the snowy pavement, clear of the kerb.
		await _move(.64, _car.to_global(Vector3(2.15 * side, 1.73, .47)), latch, 70.)
		await _move(1.77, _car.to_global(Vector3(2.15 * side, 1.73, 2.99)), latch, 68.)
		# Check the prints in the new drift before opening the boot.
		var here := _head.global_position
		var step := _car.to_global(Vector3(2.15 * side, .12, 1.59))
		await _move(.82, here + Vector3.DOWN * .11, step, 59.)
		await _pause(1.22)
		await _move(.89, here, latch, 68.)
	else:
		await _move(1.92, _car.to_global(Vector3(1.58 * side, 1.6, 2.83)), latch, 68.)
	await _move(1.42 if _event.rounds.delivered.size() == 4 else 1.26, _car.to_global(Vector3(-.08, 1.5, 2.88)), latch + Vector3.UP * .11, 62.)
	var wrist := _car.global_basis * WRIST
	await _reach(latch + _car.global_basis * Vector3(.04, .033, .09), wrist, .62)
	await _grip(true)
	await _grip(false)
	await _reach(_rest(1).origin, wrist, .55)
	await _move(.73, _car.to_global(Vector3(0, 1.51, 2.63)), _car.to_global(Vector3(0, .69, 1.80)), 58.)
	_check(_event.trunk.ready_to_take, "open trunk")


func _take(key: String) -> void:
	if not _check(not _event._notice.visible, "no control hints over trunk"):
		return
	var gift: Carried = _event.parcels[key].gift
	var target := gift.where()
	var wrist := _car.global_basis * CARRY
	var at := target + _car.global_basis * GRIP
	var x := _car.to_local(target).x
	var glance := _car.to_global(Vector3(-.22 * signf(x + .01),  .69, 1.83))
	var eye := _head.global_position
	await _pause(.62)
	await _move(.64, eye + _car.global_basis.x * .043, glance, 53.)
	await _pause(.45 + .13 * cos(_steps))
	await _move(1.04, _car.to_global(Vector3(x - .169, 1.37, 2.41)), target + _car.global_basis * Vector3(-.035, .15, .055), 56.)
	await _pause(.42)
	await _reach(_car.to_global(Vector3(x + .201, 1.013, 2.298)), wrist, .44)
	await _reach(at + _car.global_basis * Vector3(.013, .291, .01), wrist, .48)
	await _reach(at, wrist, .49)
	await _grip(true)
	var cuff := Hands.collision_hand(_right).get_node("Santa cuff") as Node3D
	if not _check(cuff.is_visible_in_tree(), "sleeve stays on the gripping hand for " + key):
		return
	if not _check(not _event._notice.visible, "no duplicate tag for " + key):
		return
	if not _check(gift.holder == _right, "take " + key + " holding " + str(_app.grabber.holding)):
		return
	print("PLAY holding ", key, " at ", gift.where())
	# Check the actual finger-fitted pose, which can differ from the controller.
	var local: Transform3D = _car.prop.global_transform.affine_inverse() * cuff.global_transform
	for point: Vector3 in (cuff as MeshInstance3D).mesh.get_faces():
		var p := local * point
		if p.y < .812 and (p.z > 2.167 or absf(p.x) > .623 or p.y < .681):
			_check(false, "worn cuff clears the trunk for " + key)
			return
	await _lift_box(at, wrist, x)


# Straighten up as the box comes free. Lift vertically above the other row
# before drawing it towards the chest. Keep looking just beyond its ribbon.
func _lift_box(at: Vector3, wrist: Basis, x: float) -> void:
	var first := _head.global_transform
	var tall := _car.to_global(Vector3(.7 * x - .115, 1.56, 2.82))
	var look := _car.to_global(Vector3(x * .69 - .021, 1.14, 1.83))
	var last := Basis.looking_at(look - tall)
	var carry := _car.to_global(Vector3(x * .66 + .16, 1.11, 2.31))
	var n := roundi(.68 * FPS) + roundi(.55 * FPS)
	for i in n:
		var t := float(i + 1) / n
		var straighten := smoothstep(.035, .98, t)
		_body(first.origin.lerp(tall, straighten), first.basis.slerp(last, straighten), lerpf(56., 62., straighten))
		_left.global_transform = _rest(-1)
		var lift := smoothstep(0., .64, t)
		var draw := smoothstep(.49, 1., t)
		var grip := (at + Vector3.UP * (.447 * lift)).lerp(carry, draw)
		_right.global_transform = Transform3D(wrist, grip)
		await get_tree().process_frame


func _give(key: String) -> void:
	var parcel: Node3D = _event.parcels[key]
	var base := parcel.global_position
	var small := key == "school"
	var face := base + Vector3(0, .94 if small else 1.53, .12)
	var palm: Vector3 = parcel.palm.origin
	var step := _car.to_global(Vector3(0, 1.6, 3.22))
	await _move(.68, step, _car.to_global(Vector3(0, 1.38, 1.8)), 67., true)
	if key == "flanders":
		# On the way round the driver's side, catch the borrowed beard in
		# the rear door glass. Keep the package clear of the door skin.
		var glass := _car.to_global(Vector3(-.76, 1.13, .61))
		await _move(1.14, _car.to_global(Vector3(-1.47, 1.56, 2.63)), glass, 68., true)
		await _move(1.32, _car.to_global(Vector3(-1.95, 1.54, .75)), glass, 60., true)
		await _move(.86, _car.to_global(Vector3(-1.72, 1.46, .56)), glass, 51., true)
		print("PLAY window ", Engine.get_process_frames())
		await _pause(1.07)
		await _move(1.05, _car.to_global(Vector3(-2.16, 1.57, .59)), face, 65., true)
	else:
		await _move(1.2, step + Vector3.FORWARD * 1.08, face, 68., true)
	var near := base + Vector3(-.16, 1.49 if small else 1.6, 2.16)
	await _move(maxf(1.1, near.distance_to(_head.global_position) / 1.57), near, face.lerp(palm, .21), 61., true)
	await _pause(.71)
	var offer := base + Vector3(-.155, 1.04 if small else 1.48, 1.19)
	await _move(.98, offer, palm.lerp(face, .83) + Vector3(-.10, .05, 0.), 72., true)
	await _reach(palm + GRIP + Vector3(.016, .047, .02), CARRY, .92)
	await _frames(8)
	print("PLAY offer ", key, " error ", parcel.gift.where() - palm)
	await _grip(false)
	if not _check(key in _event.rounds.delivered, "release into " + key + "'s hand"):
		return
	await _reach(_rest(1).origin, WRIST, .55)
	await _move(1.15, base + Vector3(-.31, 1.26 if small else 1.49, 2.02 if small else 2.32), base + Vector3(-.38, 1.00 if small else 1.34, .11), 55.)
	for i in FPS * (6 * _event.rounds.STOPS[key].lines.size() + 2):
		if _event.visitors._speaking.is_empty():
			break
		# The player nods in reply, then looks back at the guest.
		var nod := exp(-pow((i / float(FPS) - 2.14) / .19, 2.))
		_head.look_at(base + Vector3(-.38 + .023 * sin(i * .045), (1.00 if small else 1.34) - .072 * nod, .11), Vector3.UP)
		await get_tree().process_frame
	_check(_event.visitors._speaking.is_empty(), "heard everyone out at " + key)
	await _pause(.58)


# XR Tools preserves tracked displacement on teleport. Centre the desktop
# rig back over its resting body before returning control to the car.
func _stand(at: Vector3, yaw: float) -> void:
	_head.rotation = Vector3.ZERO
	_app.player.global_transform = _app.player.body.global_transform
	_app.player.body.enabled = true
	_app.player.spawn(at, yaw)


# Glance at the vent when setting off. Lean in from the seat to read the
# first directions. Let the eye settle back on the road before accelerating.
func _check_map(seconds: float) -> void:
	var origin := _head.position
	var start := _head.basis
	var n := roundi(seconds * FPS)
	var first: bool = _event.rounds.delivered.size() == 1
	var lean := Vector3(-.074, -.018, -.096) if first else Vector3(-.046, -.01, -.036)
	for i in n:
		var t := (i + 1.) / n
		var look := smoothstep(0., .27, t) - smoothstep(.70, 1., t)
		_head.position = origin + lean * look
		_head.look_at(_event.phone.mount.global_position, Vector3.UP)
		var ahead := start.slerp(Basis(Vector3.RIGHT, -.168), t)
		_head.basis = ahead.slerp(_head.basis, look * .966)
		_head.fov = lerpf(75., 44. if first else 55., look)
		await get_tree().process_frame


func _seat(inside: bool, door: Door) -> bool:
	var hand := _right if inside else _left
	if inside:
		Hands.set_pose(hand, self, Hands.HOLDING)
	else:
		# Keep the wrist in the same pose as the reach. Curl only the fingers
		# around the lever while the door swings away.
		Hands.fingers(hand).cup({"Thumb": .49, "Index": .56, "Middle": .67, "Ring": .73})
	await _key(KEY_E, 0)
	var released := false
	for i in Engine.physics_ticks_per_second * 4:
		await get_tree().physics_frame
		if _car.driven == inside:
			if not released:
				_release_handle(hand, inside)
				released = true
			if not _app.player._changing:
				return true
		elif inside:
			_right.global_position = door.knobs[0].global_position - _car.global_basis.x * .075
			# Reset the simulated gaze while the seat fade covers the move.
			if _app.player._fade > .89:
				_head.rotation = Vector3(-.174, 0, 0)
		else:
			_left.global_position = _inner_pull(door)
	_release_handle(hand, inside)
	return false


func _release_handle(hand: XRController3D, outside_handle: bool) -> void:
	if outside_handle:
		Hands.clear_pose(hand, self)
	else:
		Hands.fingers(hand).open()


func _inner_pull(door: Door) -> Vector3:
	# Catch the rear end of the 13 cm lever, clear of the vent.
	return door.knobs[-1].global_position + _car.global_basis * Vector3(.084, .044, .107)


func _drive(key: String) -> void:
	var driver: Node = _app.get_meta("town_driver")
	var door := _car.to_global(Vector3(-1.60, 0, -.10))
	door.y = _car._ground(door.x, door.z)
	var panel: Door
	for leaf: Door in _car._one.doors:
		if leaf.part.name == &"moving car door front left":
			panel = leaf
	if not _check(panel != null and not panel.knobs.is_empty(), "driver door hardware"):
		return
	var handle := panel.knobs[0].global_position
	var here := door + Vector3.UP * 1.6
	_place(here + _car.global_basis * Vector3(-2.25, 0, 1.25), _car.to_global(Vector3(0, 1., 0)), 67.)
	await _frames(10)
	await _curtain(false)
	await _route(key)
	if _fault:
		return
	await _move(2.12, here, handle + Vector3.UP * .198, 71.)
	var look := _head.global_basis
	_stand(door, _car.global_rotation.y - PI / 2)
	print("PLAY approach ", key, " eye shift mm ", snappedf(_head.global_position.distance_to(here) * 1000., .01))
	_head.global_basis = look
	# Spawn rotated the tracking origin. Put the wrists back in world
	# space before the next pose sample so they never cross at the waist.
	_left.global_transform = _rest(-1.)
	_right.global_transform = _rest(1.)
	_app.player.reset_physics_interpolation()
	await _frames(9)
	var grip := Basis(Vector3.UP, _head.global_rotation.y) * Basis(Vector3.RIGHT, -.72)
	await _reach(handle - _car.global_basis.x * .075, grip, .69)
	if not _check(await _seat(true, panel), "enter through driver door for " + key):
		return
	if not _check(_event.phone.case_body.visible, "phone on vent"):
		return
	if not _check(await _cabin.depart(key), "cabin before " + key):
		return
	await _check_map(3.68 if key == "kwik" else 2.3 + .23 * sin(_steps))
	_pilot.start(key)
	var seated := _head.position
	var road := _head.rotation
	var heater := preload("res://tests/town/santa_heat.gd").new(_cabin) if key == "school" else null
	var warning_tick := -1
	var parked := false
	var worst := 0.
	var samples := 0
	var before := ""
	for tick in 8500:
		await get_tree().physics_frame
		# Check the visible hands against the rotating wheel, including the
		# cabin's pitch and roll. The left hand steers through the heater reach.
		for hand_at_wheel: XRController3D in _app.player.hands:
			if heater and heater.reaching and hand_at_wheel == _right:
				continue
			var fingers := Hands.fingers(hand_at_wheel)
			if not fingers or fingers.curl.size() != 4 or not hand_at_wheel in driver.desktop_grip._grips:
				_check(false, "missing wheel grip on the way to " + key)
				return
			var seen := Hands.collision_hand(hand_at_wheel)
			var at: Vector3 = _car.wheel.part.to_local(seen.global_position)
			worst = maxf(worst, at.distance_to(driver.desktop_grip._grips[hand_at_wheel].origin))
			samples += 1
		if _pilot.tick():
			parked = true
			break
		if _pilot._stuck > 85:
			break
		var nav: Dictionary = _event.phone.screen._data
		if before != nav.turn:
			before = nav.turn
			print("PLAY gps ", key, " ", nav.turn, " ", nav.street, " in ", nav.turn_distance, " m")
			if before == "Turn around":
				break
		# Check the junction before turning. On a straight, look briefly
		# across the storefronts or down at the next instruction.
		var elapsed := tick / 72.
		var peek := exp(-pow((fmod(elapsed, 13.6) - 6.2) / .58, 2.))
		var shops := exp(-pow((fmod(elapsed, 17.8) - 10.3) / 1.35, 2.))
		var crossing := (1. if before == "Left" else -1.) if before in ["Left", "Right"] else 0.
		var check := crossing * exp(-pow((nav.turn_distance - 11.) / 6., 2.))
		var free := 1. - clampf(absf(_pilot.glance) * 9. + absf(check), 0., 1.)
		var yaw := _pilot.glance + .13 * check + free * (.267 * peek + .23 * shops * sin(.39 * elapsed + _steps))
		# The afternoon sun is now low over the westbound stretch of Walnut.
		var pos := _car.global_position
		var sunset := exp(-pow((pos.x - 146.) / 28., 2.)) if key == "moes" and absf(pos.z - 95.) < 5. else 0.
		# A glance up Industrial Way when the towers come into view.
		var towers := exp(-pow((pos.z + 98.) / 27., 2.)) if key=="plant" else 0.
		yaw += .32 * sunset - .135 * towers
		_head.position = seated + Vector3(.192, -.068, -.110) * sunset
		var pitch := -.168 + .27 * towers + .25 * sunset - .105 * peek * free + .008 * sin(elapsed * 1.48 + .73)
		road = road.lerp(Vector3(pitch, yaw + .025 + sin(tick * .0124) * .023, 0), .135)
		_head.rotation = road
		if heater and _event.phone.screen.notice.visible and warning_tick < 0:
			warning_tick = tick
			print("ALERT ", Engine.get_process_frames(), " ", _app.weather.mode)
		if warning_tick >= 0:
			# Read the incoming banner during a straight. Let it slide away.
			var since := float(tick - warning_tick) / Engine.physics_ticks_per_second
			if since < 3.2:
				var glance := smoothstep(.32, 1.02, since) - smoothstep(2.33, 3.19, since)
				_head.position += Vector3(-.056, -.016, -.064) * glance
				var mount: Node3D = _event.phone.mount
				var at := mount.to_global(Vector3(0.,.036,.0097))
				var gaze := Basis.looking_at(at - _head.global_position, Vector3.UP)
				_head.global_basis = _head.global_basis.slerp(gaze, .91 * glance)
				_head.fov = lerpf(75., 44., glance)
		if heater and not heater.tick():
			return
	_head.position = seated
	if not _check(parked, "park at " + key):
		return
	if heater and not _check(warning_tick >= 0 and not _event.phone.screen.notice.visible, "advance warning received and dismissed"):
		return
	if heater and not _quick and not _check(heater.done, "heater action completed before parking at school"):
		return
	print("PLAY grip ", key, " samples ", samples, " max slip mm ", snappedf(worst * 1000., .01))
	if not _check(worst < .002, "hands follow wheel on the way to " + key):
		return
	print("PLAY parked ", key, " ", _car.global_position, " after ", roundi(_pilot.distance), " m")
	await _pause(1.)
	if not _check(_event.phone.screen._data.turn == "Arrived", "GPS arrival at " + key):
		return
	if not _check(await _cabin.parked(key), "cabin after " + key):
		return
	# Look to the driver's left before stepping out.
	var ahead := _head.basis
	for i in 30:
		var t := smoothstep(0., 1., (i + 1.) / 30.)
		_head.basis = ahead.slerp(Basis(Vector3.UP, 1.32) * Basis(Vector3.RIGHT, -.51), t)
		_head.position = seated + Vector3(-.045, .017, -.086) * t
		await get_tree().process_frame
	# Ease the left hand off the rim before reaching for the inside lever.
	driver.desktop_grip.reaching_hand = _left
	await _frames(4)
	var wrist := _car.global_basis * Basis(Vector3.UP, .93) * Basis(Vector3.RIGHT, -.33)
	# Draw the hand back from the rim and drop below the vent clip.
	var around := _car.global_basis * Vector3(-.012, -.024, .132)
	# The desktop wheel uses direct poses. Keep that mode just for this
	# simulated reach so the closed door's collision box doesn't push the
	# hand off its lever until the latch moves. Leave tracked hands alone.
	var palm := Hands.collision_hand(_left)
	var prior := palm.mode
	palm.mode = XRToolsCollisionHand.CollisionHandMode.TELEPORT
	await _reach(_inner_pull(panel), wrist, .56, _left, around)
	var gap := palm.global_position.distance_to(_inner_pull(panel))
	var outside := await _seat(false, panel)
	palm.mode = prior
	print("PLAY handle ", key, " grip error mm ", snappedf(gap * 1000., .01))
	if not _check(outside and gap < .003, "leave driver seat at " + key):
		return
	var foot := _car.to_local(_head.global_position)
	print("PLAY doors ", key, " driver outside ", foot)
	if not _check(foot.x < -1.2, "driver exit at " + key):
		return
	_app.travel.set_physics_process(false)
	# Keep this view when taking the first step, but undo the local lean.
	# The next door approach uses the original standing calibration.
	var eye := _head.global_position
	_head.position = seated
	_place(eye, eye - _head.global_basis.z, 71.)
	await _pause(.47)



# Each invitation leads to a real interaction. Only the transitions to and
# from the activity are cuts. No changed save, quest flags or reward signals.
func _mug() -> void:
	var mug := Vector3(-8.18, .1685, 3.1)
	var eye := Vector3(-8.26, 1.22, 3.81)
	_place(eye, mug + Vector3.UP * .19, 64.)
	await _frames(16)
	await _curtain(false)
	await _move(1.35, eye + Vector3(0, -.22, -.21), mug, 55.)
	var at := mug + Vector3(.05, .009, .04)
	await _reach(at, WRIST, .92)
	await _grip(true)
	await _reach(at + Vector3(0, .50, .18), WRIST, 1.3)
	await _pause(1.37)
	await _reach(at + Vector3(.032, .018, .04), WRIST, 1.24)
	await _grip(false)
	await _reach(_rest(1).origin, WRIST, .65)
	await _move(1.45, eye, mug + Vector3.UP * .45, 69.)


func _register() -> void:
	var till: Node = _app.get_node("Groceries/Register")
	var eye := Vector3(103.05, 1.26, 2.126)
	var target: Vector3 = till._keys[till.KEYS.find("5")].part.global_position
	var finger := Basis.looking_at(Vector3(-.69, -.58, .56))
	_place(eye + Vector3(.35, .04, .12), target + Vector3.UP * .2, 70.)
	await _frames(15)
	await _curtain(false)
	await _move(1.6, eye, target + Vector3(-.04, .118, .066), 55.)
	Hands.set_pose(_right, self, "Sign 1")
	for k in ["2", "9", "9", "cash"]:
		var button: PushButton = till._keys[till.KEYS.find(k)]
		var p := button.part.global_position
		var at := p - finger * Hands.FINGER
		await _reach(at + Vector3.UP * .074, finger, .47)
		await _reach(at, finger, .19)
		PushButton.fake_tips = [[p, p, _right]]
		await _frames(7)
		PushButton.fake_tips = []
		await _reach(at + Vector3.UP * .075, finger, .25)
	Hands.clear_pose(_right, self)
	await _reach(_rest(1).origin, finger, .5)
	await _move(1.3, eye + Vector3(.24, .03, -.15), target + Vector3(.05, .09, 0), 65.)
	await _pause(1.7)


func _console() -> void:
	var dial: Knob = _app.console._dials[0]
	var p := dial.part.global_position
	var axis := (dial.part.global_basis * dial.axis).normalized()
	var eye: Vector3 = _app.lots[_app.index.plant].entry + Vector3(-8.83,1.60,-26.18)
	_place(eye + Vector3(-.4, .04, .57), p + Vector3(.29, .12, 0), 67.)
	await _frames(16)
	await _curtain(false)
	await _move(1.97, eye, p + Vector3(.175, .047, 0), 57.)
	await _reach(p, Basis.IDENTITY, .9)
	await _grip(true)
	await _reach(p, Basis(axis, .75), .84)
	await _grip(false)
	await _reach(_rest(1).origin, WRIST, .65)
	await _move(1.58, eye + Vector3(.19, .12, .26), p + Vector3(.28, .19, 0), 59.)
	await _pause(1.85)


func _pool() -> void:
	var table: Node3D = _app.house.get_node("moes").find_child("pool bed", true, false).get_meta("behaviour")
	var eye := table.to_global(Vector3(-1.68, .86, -.115))
	var aim := table.to_global(Vector3(-.197, .052, 0))
	_place(eye + Vector3(.25, .18, -.27), aim, 69.)
	await _frames(15)
	await _curtain(false)
	await _move(1.74, eye, aim, 62.)
	# Lead with the fingertips along the table, palm down. Once planted
	# follow the actual bridge so the free hand starts where we see it.
	var palm: Basis = table.global_basis * Basis.looking_at(Vector3.RIGHT) * table.cue.palm_down(1.)
	await _reach(table.to_global(Vector3(-.82, .071, 0)), palm, .96, _left, Vector3.UP * .14)
	await _grip(true, _left)
	if not _check(table.bridge.holder == _left, "plant the bridge behind the white"):
		return
	var bridge: Transform3D = table.global_transform * table.cue.bridge_pose(1., table.cue.bridge_distance)
	_left.global_transform = bridge
	var butt: Transform3D = table.global_transform * table.cue.grip_pose(.737)
	await _reach(butt.origin, butt.basis, .62, _right, Vector3.UP * .11)
	await _grip(true)
	if not _check(table.butt.holder == _right, "take the back of the cue"):
		return
	await _pause(1.13)
	# Feel the backswing stop, then accelerate along the shaft through
	# the white. The normal stroke detector chooses the actual impact.
	var line: Vector3 = table.cue.shaft.global_basis.z
	for i in 28:
		_right.global_position = butt.origin + line * (.15 * smoothstep(0., 1., (i + 1.) / 28.))
		await get_tree().physics_frame
	for i in 8:
		var swing := (i + 1.) / 8.
		_right.global_position = butt.origin + line * (.15 - .19 * swing * swing)
		await get_tree().physics_frame
	_down.clear()
	if not _check(table.table.moving, "break the rack with the forward stroke"):
		return
	# Keep the bridge down through the impact, then bring both arms
	# back over the rail before stepping around to watch the balls.
	for i in 32:
		var lift := smoothstep(.18, 1., (i + 1.) / 32.)
		_left.global_transform = bridge.interpolate_with(_rest(-1), lift)
		_left.global_position += Vector3.UP * (.16 * sin(PI * lift))
		if table.cue.visible:
			_right.global_transform = table.cue.global_transform * table.cue.grip_pose(table.cue.handle_distance)
		await get_tree().process_frame
	await _move(1.88, table.to_global(Vector3(-1.29, 1.02, .58)), aim, 66.)
	await _pause(3.3)


func _board() -> void:
	var sign: Node3D = _app.storefronts.boards.school
	var handle := Vector3(0, .756, .267)
	var hinge := Vector3(0, 1.902, .16)
	var eye := Vector3(-.26, 1.47, 1.73)
	_place(sign.to_global(eye + Vector3(.54, .1, 1.06)), sign.to_global(Vector3(0, 1.3, 0)), 65.)
	await _frames(14)
	await _curtain(false)
	await _move(1.76, sign.to_global(eye), sign.to_global(Vector3(0, 1.21, 0)), 65.)
	await _reach(sign.to_global(handle), WRIST, .96)
	await _grip(true)
	for i in 53:
		var arc := Basis(Vector3.LEFT, 1.63 * smoothstep(0., 1., (i + 1.) / 53))
		_right.global_transform = Transform3D(arc * WRIST, sign.to_global(hinge + arc * (handle - hinge)))
		await get_tree().process_frame
	await _grip(false)
	await _reach(_rest(1).origin, WRIST, .64)
	await _move(1.29, sign.to_global(eye + Vector3(.11, .05, .61)), sign.to_global(Vector3(0, 1.32, 0)), 56.)
	await _pause(1.86)


func _organ() -> void:
	var organ: Node3D = _app.organ
	_stand(organ.to_global(organ.AISLE), -.98)
	await _frames(13)
	_head.look_at(organ.to_global(Vector3(0, 1., .1)), Vector3.UP)
	await _curtain(false)
	await _pause(1.15)
	await _key(KEY_O)
	await _frames(40)
	if not _check(organ.at_bench(), "sit at the organ"):
		return
	await _pause(1.)
	_pilot.press(KEY_Z, true)
	await _pause(.79)
	_pilot.press(KEY_Z, false)
	await _pause(1.68)
	await _key(KEY_O)
	await _frames(41)


func _visit(key: String) -> void:
	await _curtain(true)
	_mark(_event.rounds.STOPS[key].name + " • " + _event.rounds.STOPS[key].gift)
	match key:
		"flanders": await _mug()
		"kwik": await _register()
		"plant": await _console()
		"moes": await _pool()
		"school": await _board()
		"row-03": await _organ()
	print("PLAY visit ", key, " ", _event.rounds.stars)
	_check(key in _event.rounds.stars, "earn a star at " + key)
	await _curtain(true)


func _sky_changed() -> void:
	print("SQUALL ", Engine.get_process_frames(), " ", _app.weather.mode)


func run(app: Node) -> void:
	_app = app
	app.weather.climate_changed.connect(_sky_changed)
	_event = app.get_node("Santa's Route")
	_head = app.head
	_car = _event.sedan
	_pilot = Driver.new(_car)
	_cabin = Cabin.new(self)
	_right = app.player.right
	_left = app.player.left
	_quick = "--rehearse" in OS.get_cmdline_user_args()
	var layer := CanvasLayer.new()
	layer.layer = 119
	add_child(layer)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_black)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app.travel._hidden = true
	app.travel._hud.hide()
	app.travel.set_physics_process(false)
	_event.phone._hud_was_visible = false
	app.player.pointer.enabled = false
	app.player.pointer.hide()
	app.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return _down.get(c, false)

	if "--uhd" in OS.get_cmdline_user_args():
		_uhd()
	await _frames(14)
	print("PLAY frame ", get_viewport().get_visible_rect().size, " scale ", get_viewport().scaling_3d_scale)
	_mark("A text from Mayor Quimby")
	await _curtain(false)
	await _pause(1.56)
	await _read_text("town")
	await _pause(5.59)
	await _tap(144, 552)
	if not _check(_event.rounds.santa and _event.rounds.phase == "active", "accept the invitation"):
		return
	await _follow_text("flanders")
	await _pause(2.65)
	await _curtain(true)
	await _key(KEY_P)
	await _mirror()
	_place(Vector3(8.2, 1.26, 11.35), _car.global_position + Vector3.UP, 69.)
	await _frames(12)
	await _curtain(false)
	await _pause(1.4)
	for key: String in ["flanders"] + Driver.LEGS.keys():
		if key != "flanders":
			_mark("Driving to " + _event.rounds.STOPS[key].name)
			await _drive(key)
			if _fault:
				return
		if key == "school":
			# Once parked, look up the storm that just blew in.
			await _key(KEY_P)
			await _pause(.71)
			await _tap(34,60)
			await _pause(1.49)
			await _tap(77,386)
			if not _check(_event.phone.screen._page=="Weather", "check the blizzard on foot"):
				return
			print("TEXT weather ", Engine.get_process_frames())
			await _pause(2.72)
			await _tap(334,661)
			await _pause(.81)
			await _key(KEY_P)
		_mark("A present for " + _event.rounds.STOPS[key].to)
		await _boot()
		if _fault:
			return
		await _take(key)
		if _fault:
			return
		await _give(key)
		if _fault:
			return
		await _visit(key)
		if _fault:
			return
	_mark("Merry Christmas")
	_place(Vector3(-73.7, 1.26, 11.3), Vector3(-73.9, 1.29, 7.), 70.)
	await _frames(10)
	await _key(KEY_P)
	await _curtain(false)
	await _pause(1.32)
	await _read_text("home")
	await _pause(4.2)
	await _tap(170, 557)
	if not _check("home" in _event.rounds.replies, "answer Marge"):
		return
	print("TEXT home ", Engine.get_process_frames())
	await _pause(5.24)
	await _curtain(true)
	if _check(_event.rounds.phase == "done" and _event.rounds.stars.size() == 6 and _event.phone.open, "text from home"):
		print("PLAY complete 6 deliveries, 6 stars, ", roundi(_pilot.distance), " m, ", Engine.get_process_frames(), " frames")
		get_tree().quit()
