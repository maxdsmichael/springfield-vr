extends Node

## Launch the real desktop town with --christmas --run-shot-script res://tests/town/christmas.gd.
## Optional --views <folder> keeps local images. No campaign save is read or written.

var _failed := 0
var _count := 0
var _folder := ""
var _app: Node
var _event: Node


func _check(value: bool, what: String) -> void:
	_count += 1
	if not value:
		_failed += 1
		printerr("FAIL Christmas ", what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
	await get_tree().process_frame


func _change_seat(inside: bool) -> void:
	# A reach is already under way when the shortcut starts swinging the
	# door. The walking controls must not send that hand back to the hip.
	var hand: XRController3D = _app.player.right if inside else _app.player.left
	if not inside:
		_app.get_meta("town_driver").desktop_grip.reaching_hand = hand
		await _frames(3)
	var sedan: Node3D = _event.sedan
	for leaf: Door in sedan._one.doors:
		if leaf.part.name == &"moving car door front left":
			var offset := Vector3(-.075, 0, 0) if inside else Vector3(.084, .044, .107)
			hand.global_position = leaf.knobs[0 if inside else -1].global_position + sedan.global_basis * offset
	await _frames(3)
	var start := hand.position
	_press(KEY_E)
	await _frames(2)
	_check(hand.position.distance_to(start) < .01, "maintain reach as the driver’s door starts to swing")
	for i in Engine.physics_ticks_per_second * 4:
		await get_tree().physics_frame
		if _event.sedan.driven == inside and not _app.player._changing:
			return
	_check(false, "driver seat transition")


func _view(label: String) -> void:
	if _folder.is_empty():
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	_check(image.save_png(_folder.path_join(label + ".png")) == OK, "save " + label)


func _press(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = key
		e.physical_keycode = key
		e.pressed = down
		get_viewport().push_input(e, true)


func _click(pt: Vector2) -> void:
	var p: Vector2 = _event.phone._flat.position + pt * _event.phone._flat.scale
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		get_viewport().push_input(e, true)
	await _frames(3)


func run(app: Node) -> void:
	_app = app
	var args := OS.get_cmdline_user_args()
	if "--views" in args:
		_folder = args[args.find("--views") + 1]
	_event = app.get_node_or_null("Santa's Route")
	if not _event:
		_check(false, "outing installed")
		get_tree().quit(1)
		return
	# A tiny headless display can put the centre of the screen on the
	# opening movie button. Test the actual pointer with a desktop layout.
	if DisplayServer.get_name() == "headless":
		get_window().size = Vector2i(1152,648)
	await _frames(6)
	var phone = _event.phone
	var trip = _event.rounds
	_check(phone.open and not trip.santa and trip.sender == "Mayor Quimby", "text from Mayor Quimby")
	await _frames(21)
	await _view("notification")
	await _click(Vector2(159,84))
	_check(phone.screen._page == "Chat" and trip.phase == "invite" and not trip.mail.town.unread, "opening a text is not an acceptance")
	await _view("invitation")
	await _click(Vector2(316, 554))
	_check(trip.phase == "later" and not phone.open, "rain check returns to town")
	_press(KEY_P)
	await _frames(3)
	await _click(Vector2(144, 552))
	_check(trip.phase == "active" and trip.santa and app.seasons.holiday == "christmas", "start")
	_check(is_equal_approx(app.house.solar_hour, _event.evening.HOURS[0]) and app.lamps < .01, "start in daylight")
	_check(_event.parcels.size() == 6 and _event.visitors.guests.size() == 6, "six parcels and six receiving hands")
	_check(not _event.trunk.opened and _event.trunk.latch.enabled, "locked boxes, active catch")
	for key: String in _event.visitors.guests:
		var person: Node3D = _event.visitors.guests[key]
		for distance: float in [7., 20., 70.]:
			_event.visitors.show_guest(key, distance)
			_check(person.visible == (distance < 32.), "visibility at %s m for %s" % [distance, key])
			_check(person.get_node("Street").visible == (distance == 7.) and
					person.get_node("Far").visible == (distance == 20.) and not person.get_node("Near").visible,
					"one mesh level at %s m for %s" % [distance, key])
		_check(person.get_node("Standing room").collision_layer == 0, "no invisible obstacle at " + key)
		if _event.visitors._eyes.has(key):
			_check(not _event.visitors._eyes[key].is_processing(), "no distant turns " + key)
	_event.act("deliver")
	_check(trip.delivered.is_empty(), "no gift from afar")
	await _view("guide")
	var display: Control = phone.screen
	display._process(4.5)
	await _frames(6)
	if not app.settings.gentle:
		_check(phone._flat.position.y < phone.desktop_box.position.y, "refund lifts only the handset")
	await _frames(32)
	_check(phone._flat.position.is_equal_approx(phone.desktop_box.position), "phone settles after the refund")
	display._process(6.)
	await _click(Vector2(346,557))
	_check("beard" in trip.replies and trip.message == trip.CONFIRM, "second message to Quimby")
	display._process(5.4)
	await _frames(24)
	_check(display._buttons.address.visible, "Quimby shares the first address")
	await _click(display._buttons.address.get_rect().get_center())
	_check(display._buttons.go.visible and trip.pinned.is_empty(), "address previews directions")
	await _click(Vector2(331,554))
	_check(display._page == "Map" and trip.target() == "flanders", "open 744 in Maps")
	_press(KEY_P)
	await _frames(3)
	_check(not phone.open, "pocket")
	_event.act("pin:plant")
	_check(trip.target() == "plant", "choose the plant for the drive")
	var sedan: Node3D = _event.sedan
	app.player.spawn(sedan.to_global(Vector3(-1.60, 0., -.10)), sedan.global_rotation.y - PI / 2)
	await _frames(8)
	await _change_seat(true)
	await _frames(3)
	_check(sedan.driven and phone.case_body.visible, "phone on the vent")
	_check(not _event.trunk.latch.enabled, "no trunk grab while driving")
	_check(phone.case_body.get_parent() == phone.mount, "one attached handset")
	await _view("driver")
	app.head.look_at(phone.mount.global_position, Vector3.UP)
	await _frames(3)
	await _view("vent")
	# Exercise the mounted hit test with a ray from the real driver's eye.
	var aim: Transform3D = app.head.transform
	for metric: bool in [true, false]:
		var glass: Node3D = phone._glass
		var target: Vector3 = glass.to_global(Vector3(.0386,-.0803,0.))
		app.head.look_at(target,Vector3.UP)
		for down: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = app.head.unproject_position(target)
			event.pressed = down
			get_viewport().push_input(event,true)
		_check(phone.screen.units.metric == metric and sedan.driven, "vent click changes only units")
	app.head.transform = aim
	if _folder:
		var seated: Transform3D = app.head.transform
		var field: float = app.head.fov
		app.head.fov = 84.
		var vent: Node3D = phone.mount.get_parent()
		app.head.global_position = vent.to_global(Vector3(.204,.116,.120))
		app.head.look_at(vent.to_global(Vector3(-.012,.093,.062)),Vector3.UP)
		await _frames(3)
		await _view("clip")
		app.head.transform = seated
		app.head.fov = field
	await _drive()
	await _change_seat(false)
	_check(sedan.to_local(app.head.global_position).x < -1.2, "driver gets out on the left")
	await _frames(3)
	_check(not sedan.driven and not phone.case_body.visible, "pocket after driving")
	app.head.rotation = Vector3.ZERO
	_event.act("pin:flanders")
	var first: Node3D = _event.parcels.flanders
	app.player.spawn(first.to_global(Vector3(0,0,1.65)),0.)
	await _frames(22)
	_press(KEY_P)
	await _frames(4)
	await _view("doorstep")
	await _click(Vector2(220,560))
	_event.act("deliver")
	_check(phone.open and trip.delivered.is_empty(), "no on-site delivery by phone")
	_press(KEY_P)
	await _frames(5)
	# The first attempt takes the correct parcel to somebody else.
	await _physical("flanders","row-03")
	_check(trip.delivered.is_empty(), "wrong hand gets no credit")
	_check(_event.visitors._note.visible and "Flanders" in _event.visitors._words.text, "recipient reads the wrong tag")
	var evening: RefCounted = _event.evening
	for key: String in trip.STOPS:
		await _physical(key,key)
		var guest: Node3D = _event.visitors.guests[key]
		_check(guest.get_node("Near").visible, "close up " + key)
		if guest.find_child("Face",true,false):
			var eyes: Node = _event.visitors._eyes[key]
			_check(eyes.is_processing() and eyes._inspect > 0., "looks at the gift " + key)
			if key not in ["moes","plant"]:
				_check(_event.visitors._reactions.has(guest), "wave " + key)
			_check(guest.name == trip.STOPS[key].actor, "named guest at " + key)
		_check(_event.visitors._note.visible, "reply " + key)
		app.player.spawn(guest.global_position + Vector3(-.24,0,2.05),0.)
		app.head.look_at(guest.global_position + Vector3(-.14,.84 if key == "school" else 1.23,0),Vector3.UP)
		await _frames(18)
		await _view("thanks-" + key)
		var guests: Node = _event.visitors
		var name: String = trip.STOPS[key].to
		_check(guests._sender.text == name and guests._words.text == trip.STOPS[key].lines[0], "first line " + key)
		_check(guests._sender.visible == (name == trip.STOPS[key].to) and guests._tails[0].visible, "no group label over an individual at " + key)
		_check(not _event._notice.visible, "clear view of the guest at " + key)
		if key == "flanders":
			await _frames(Engine.physics_ticks_per_second * 4)
			_check(guests._sender.text == "Homer" and guests._words.text == trip.STOPS[key].lines[1], "Homer answers")
			_check(not guests._tails[0].visible, "no tail to the guest while Homer speaks")
		if key == "flanders":
			for mug in get_tree().get_nodes_in_group(Holdable.GROUP):
				if mug is Carried:
					for link: Dictionary in mug.taken.get_connections():
						if link.callable.get_object() == _event:
							link.callable.call(app.player.right)
							break
				if trip.stars.has(key):
					break
			_check(trip.stars.has(key), "mug earns a star")
		if key == "plant":
			for dial in app.console._dials:
				if dial:
					dial.turned.emit(1)
					break
			_check(trip.stars.has(key), "dial earns a star")
		if key == "kwik":
			app.get_node("Groceries/Register").drawer.opened.emit()
			_check(trip.stars.has(key), "till earns a star")
		if key == "school":
			app.storefronts.boards.school.lid.opened.emit()
			_check(trip.stars.has(key), "sign earns a star")
		if key == "row-03":
			app.organ.manuals[0].key_pressed.emit(0,1.)
			_check(trip.stars.has(key), "a note earns a star")
		if key == "moes":
			var bed: Node = app.house.get_node("moes").find_child("pool bed",true,false)
			bed.get_meta("behaviour").table.impact.emit("cue", Vector2.ZERO, 2.)
			_check(trip.stars.has(key), "pool earns a star")
		# Let each leg take its allotted time without waiting through it.
		var count: int = trip.delivered.size()
		evening.step(count, false)
		if count == 3:
			var before: float = app.house.solar_hour
			evening._last -= 60 * Engine.physics_ticks_per_second
			evening.step(count, true)
			evening.step(count, false)
			_check(is_equal_approx(before, app.house.solar_hour), "menu time does not skip sunset")
		evening._last -= ceili(evening.SECONDS[count] * Engine.physics_ticks_per_second)
		evening.step(count, false)
		_check(is_equal_approx(app.house.solar_hour, evening.HOURS[count]), "light after stop %d at %.2f" % [count, app.house.solar_hour])
		if count == 3:
			_check(app.weather.mode == "flurries", "clear view to the west before the storm")
		if count == 4:
			_check(app.weather.mode == "flurries" and not evening.warning() and _event.broadcast._due < 0, "stay in flurries while parked, including after pool")
			evening._last -= 40 * Engine.physics_ticks_per_second
			evening.step(count, true, true)
			evening._last -= 2 * Engine.physics_ticks_per_second
			evening.step(count, false, true)
			_check(app.weather.mode == "flurries" and evening.warning(), "warn while the weather is still mild")
			evening._last -= 24 * Engine.physics_ticks_per_second
			evening.step(count, true)
			evening._last -= 5 * Engine.physics_ticks_per_second
			evening.step(count, false)
			_check(evening.warning() and _event.broadcast._due < 0, "the menu cannot skip a warning")
			evening._last -= 2 * Engine.physics_ticks_per_second
			evening.step(count, false)
			_check(app.weather.mode == "blizzard" and not evening.warning() and _event.broadcast._due > Engine.get_physics_frames(), "storm starts before the radio cuts in")
		if count == 5:
			_check(app.weather.mode == "snow" and not evening.warning() and _event.broadcast._due < 0, "snow eases for the last drive")
		app.head.rotation = Vector3.ZERO
	_check(trip.phase == "done" and trip.delivered.size() == 6, "all six gifts")
	_check(trip.stars.size() == 6, "all six stars")
	_check(trip.sender == "Marge" and not "stars" in trip.message, "Marge texts when all six visits are done")
	await _frames(24)
	_check(app.house.solar_hour >= 21. and app.lamps > .99 and app.festivals._evening > .99, "street and holiday lights after dark")
	app.house.set_time_of_day("14.25")
	evening._last -= 72
	evening.step(6, false)
	_check(not evening._active and is_equal_approx(app.house.solar_hour, 14.25), "manual time wins")
	_press(KEY_P)
	await _frames(24)
	_check(phone.screen.notice.contact=="home","Marge’s final banner")
	await _click(Vector2(138,80))
	await _view("complete")
	await _click(Vector2(141,555))
	_check("home" in trip.replies and trip.phase == "done", "a text to Marge leaves all deliveries intact")
	# Replay refills all six slots, and retiring disables the catch.
	await _click(Vector2(30,51))
	await _click(Vector2(30,51))
	await _click(Vector2(323,392))
	_check(phone.screen._page == "Suit", "replay lives with the suit")
	await _click(Vector2(141,555))
	_check(trip.phase == "active" and trip.delivered.is_empty(), "replay")
	_check(is_equal_approx(app.house.solar_hour, evening.HOURS[0]) and evening._active, "replay restores daylight")
	_check("town" in trip.replies and "beard" not in trip.replies, "a replay can text the mayor again")
	if phone.open:
		_press(KEY_P)
	await _handset(phone)
	await _open_trunk(false)
	for parcel: Node in _event.parcels.values():
		_check(not parcel.done and parcel.gift.enabled, "repacked for replay")
	_event.act("end")
	_check(trip.phase == "later" and not trip.santa and not _event.trunk.latch.enabled, "end")
	_check(not _event.parcels.school.gift.body.visible and not _event.visitors.guests.school.visible, "no props after exit")
	app.menu.show()
	phone.toggle()
	_check(not phone.open and not _event._notice.visible, "keep the welcome guide clear")
	app.menu.hide()
	_check(not _event._notice.visible, "no duplicate mission text on the HUD")
	_press(KEY_P)
	await _frames(4)
	_check(phone.open and phone.screen._buttons.accept.visible and trip.phase == "later", "postponed invite stays in Messages")
	phone.pocket()
	for sample in _app.find_children("*", "AudioStreamPlayer3D", true, false):
		sample.stop()
	# The audio thread runs on wall time even when fixed-fps physics
	# finishes a whole walk in milliseconds. Let it drain the last rustle.
	for i in 16:
		if DisplayServer.get_name() == "headless":
			OS.delay_msec(14)
		await get_tree().process_frame
	print("CHRISTMAS ", "FAIL" if _failed else "PASS", " checks=", _count, " failed=",_failed)
	get_tree().quit(1 if _failed else 0)


func _pedal(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _drive() -> void:
	var phone: Node3D = _event.phone
	var car: Node3D = _event.sedan
	_check(not car.prop.has_node("dash card"), "no dashboard pop-up card")
	var origin := car.global_position
	var before: int = phone.screen._data.distance
	_pedal(KEY_W,true)
	for i in 4 * Engine.physics_ticks_per_second:
		if car.global_position.distance_to(origin) > 2.5:
			break
		await get_tree().physics_frame
	_pedal(KEY_W,false)
	_check(car.global_position.distance_to(origin) > 2., "sedan sets off")
	_check(phone.case_body.global_transform.is_equal_approx(phone.mount.global_transform), "cradle follows the springs")
	_check(phone.screen._data.distance < before, "distance counts down while driving")
	_pedal(KEY_SPACE,true)
	for i in Engine.physics_ticks_per_second:
		if car.speed <= .09:
			break
		await get_tree().physics_frame
	_pedal(KEY_SPACE,false)
	await _frames(8)
	_check(absf(car.speed) < .12, "park before getting out")


func _mouse(down: bool) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.position = get_viewport().get_visible_rect().get_center()
	button.global_position = button.position
	button.pressed = down
	var sent := Engine.get_process_frames()
	get_viewport().push_input(button,true)
	await _frames(7)
	# Travel places the pointer during physics. HandGrabber samples it in
	# _process, after the process_frame signal. A slow GUI frame can span
	# all seven physics ticks, so wait for that sample before inspecting it.
	if Engine.get_process_frames() < sent + 2:
		await get_tree().process_frame


func _aim(at: Vector3) -> void:
	# Capturing the cursor can itself deliver a mouse motion on desktop.
	# Let it settle before taking aim, then press in the very same frame.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _frames(3)
	_app.head.look_at(at,Vector3.UP)


func _open_trunk(photograph: bool) -> void:
	var car: Node3D = _event.sedan
	var trunk: Node3D = _event.trunk
	var head: Node3D = _app.head
	_app.player.spawn(car.to_global(Vector3(0,0,2.65)),car.global_rotation.y)
	await _frames(12)
	await _aim(trunk.to_global(trunk.LATCH))
	await _mouse(true)
	await _mouse(false)
	await _frames(ceili(Engine.physics_ticks_per_second*.8))
	_check(not get_tree().paused, "the trunk click leaves the town running")
	_check(trunk.ready_to_take, "open the parked trunk")
	_check(not "trunk handle" in _event._notice.text, "no handle prompt over the trunk")
	if photograph and _folder:
		_app.player.spawn(car.to_global(Vector3(.06,0,2.65)),car.global_rotation.y)
		await _frames(8)
		head.look_at(car.to_global(Vector3(0,.69,1.80)),Vector3.UP)
		await _frames(4)
		await _view("trunk")


func _physical(key: String, recipient: String) -> void:
	var old := Input.mouse_mode
	var head: Node3D = _app.head
	var car: Node3D = _event.sedan
	var parcel: Node3D = _event.parcels[key]
	var person: Node3D = _event.parcels[recipient]
	await _open_trunk(key != recipient)
	var x := car.to_local(parcel.gift.where()).x
	_app.player.spawn(car.to_global(Vector3(x,0,2.65)),car.global_rotation.y)
	await _frames(9)
	await _aim(parcel.gift.where())
	var travel: Node = _app.travel
	var eye := head.global_transform
	var hit: Dictionary = travel.desktop_hit(head.get_world_3d().direct_space_state, eye)
	_check(hit.get("collider") == parcel.gift.body, "desktop pointer hits gift " + key)
	await _mouse(true)
	var hand: XRController3D = _app.player.right
	if parcel.gift.holder != hand:
		var held: Holdable = _app.grabber.held(hand)
		print("PICKUP ", key, " hit ", hit.get("collider"), " held ", held.get_path() if held else "nothing",
				" mouse ", Input.mouse_mode, " grab ", travel._grab, " reaching ", travel._reaching,
				" ready ", _event.trunk.ready_to_take, " enabled ", parcel.gift.enabled,
				" eye ", car.to_local(eye.origin), " wrist ", car.to_local(hand.global_position),
				" gift ", car.to_local(parcel.gift.where()), " gap ", parcel.gift.reach_from(Hands.reach_points(hand)))
	_check(parcel.gift.holder == hand, "desktop trunk pickup " + key)
	if key == _event.rounds.target():
		_check(not _event._notice.visible, "read the physical tag on " + key)
	var aim := car.to_global(Vector3(x,1.43,2.04))
	for i in 18:
		head.look_at(parcel.gift._home.origin.lerp(aim,(i+1.)/18.),Vector3.UP)
		await get_tree().physics_frame
	# A town jump stands in for the walk, with the real mouse held down.
	var palm: Vector3 = person.palm.origin
	var spot := palm + Vector3(0,0,.48 if recipient == "school" else .66)
	spot.y = person.global_position.y
	_app.player.spawn(spot,0.)
	head.look_at(palm,Vector3.UP)
	await _frames(ceili(Engine.physics_ticks_per_second*.98))
	_check(_event.nearest() == recipient, "in range " + recipient)
	_check(not _event.trunk.opened and parcel.gift.holder == _app.player.right, "walk with box " + key)
	_check(not key in _event.rounds.delivered, "must let go " + key)
	if not person.in_reach(head.global_position,parcel.gift.where()):
		print("MISSED ",key," eye ",head.global_position," hand ",palm," box ",parcel.gift.where())
	await _view("offer-" + key)
	await _mouse(false)
	if recipient == key:
		_check(key in _event.rounds.delivered, "hand to " + key)
		_check(parcel.gift.where().is_equal_approx(palm) and not parcel.gift.enabled, "rests in hand " + key)
	else:
		_check(not parcel.gift.enabled and not parcel.done, "wrong gift safely repacked")
	head.rotation = Vector3.ZERO
	Input.mouse_mode = old


func _handset(phone: Node3D) -> void:
	# Exercise the tracked hand code with the desktop player's two controllers.
	# Move a spare controller tip in and back out of the Messages button.
	phone._xr = true
	phone._button("primary_click", _app.player.left)
	_check(phone.open and phone.case_body.visible, "hold phone in left hand")
	if phone.open:
		var tap := XRController3D.new()
		add_child(tap)
		phone._finger = tap
		for offset in [.03, .001, .024]:
			var at: Vector3 = phone._glass.to_global(Vector3(-.034,-.08,offset))
			tap.global_position = at - Hands.FINGER
			phone._process(.014)
		_check(phone.screen._page == "Messages", "tap with the other index finger")
		for offset in [.03,.001,.024]:
			var at: Vector3 = phone._glass.to_global(Vector3(0,-.102,offset))
			tap.global_position = at - Hands.FINGER
			phone._process(.014)
		_check(phone.screen._page=="Home","physical button under the glass opens apps")
		phone._finger = _app.player.right
		phone._button("primary_click",_app.player.left)
		tap.queue_free()
	_check(not phone.open and _app.grabber.resting.is_empty(), "release the hands")
	phone._xr = false
