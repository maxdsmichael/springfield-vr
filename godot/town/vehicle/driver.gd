# Who drives. One place for the buttons and keys of all cars in the town: X goes to the car whose door is nearest.
# And while you sit in a family car: what you ask of it, your seat in it, and the way in and out. How such a car
# answers is family_car.gd. The red car does all of this itself (car.gd) and gets only its buttons from here.
# And how all three feel, on the page "Driving" of the settings panel.
#
# It works only while you sit in a family car, one still rocks or its engine runs, or something is asked.
extends Node

const Indicators := preload("res://town/vehicle/hazards.gd")
const Controls := preload("res://town/vehicle/controls.gd")
const WAY_OUT := .8       # seconds A is held to get out, when the left hand is full
const HOLD_HOME := 1.0    # seconds B is held to go home
const SAT := .1           # metres: your seat's eye is this car's
const SLID := .35         # metres: your head is this far off when the car comes to rest. The view is set again
const DRIFTS := .4        # and from here a tick says so while it rolls,
const EVERY := 1.0        # so often, in seconds
const PUT_ON := 1.0       # seconds the headset takes to sit on your head again. Before that nothing asks where your eyes are
const LOOKS := .7         # of a stick aside: one turn
const LOOKED := .3        # and it must come back this far before the next
const CLAPS := 1.2        # metres from the middle of a bumper that has met something: so near a letter box claps open
const PAGE := {           # what the settings panel says about driving and riding
	"Driving": ["Clear a place before you, or drive with a stick.", "Hold the wheel: right trigger goes, left brakes.",
			"A: forward or back.", "X: get out, at any speed.", "Hold B: home with the car."],
	"Skateboard": ["Step on and stand still for a moment.", "Make a fist and swing it back: a push.", "Lean over the edge to steer.",
			"Both fists down: brake.", "Step off, or pull the stick aside."],
}

var app: Node
var player: Player
var red: Node3D
var family: Array[Node3D]
var car: Node3D           # the family car you sit in, or null
var wagon: Node3D
var _pink: Node3D         # the other one of the family
var ask := Controls.new()
var desktop_grip := preload("res://town/vehicle/desktop_grip.gd").new()
var _swing := preload("res://town/vehicle/door_assist.gd").new()
var _flat: bool           # on a screen
var _asked := &""
var _thumb := -1.0        # seconds A has been held, or -1
var _home_held := -1.0    # and B
var _neutral := false     # you have just got in: let everything go once
var _leaving := false     # out as soon as it stands
var _going := &""         # home or to the street, in the black
var _rolled := false
var _looked := false
var _since_tick := 0.0
var _put_on := 0.0        # seconds of that left
var _switch: Button       # gentle, on that page
var _letter_boxes: Array[Holdable] = []      # the doors of those that have one: eight in the town


func setup(the_app: Node, the_red: Node3D, the_family: Array[Node3D]) -> void:
	app = the_app
	red = the_red
	family = the_family
	player = app.player
	name = "Driver"
	process_physics_priority = -101   # before XR Tools moves the body and the hands, as the red car
	app.set_meta("town_driver", self)
	red.own_buttons = false
	player.left.button_pressed.connect(_left_button)
	player.right.button_pressed.connect(_right_button)
	player.right.button_released.connect(_right_released)
	player.placed.connect(_placed)
	app.house.tidying.connect(_tidy)
	for one in family:
		if one._one.sedan:
			_pink = one
		else:
			wagon = one
	for one: Node3D in [red] + family:
		one.keep_out(app.lots)
		one.ignore(app.menu.get_node("StaticBody3D").get_rid(), true)
	for door in app.streets.find_children("moving mailbox door", "Node3D", true, false):
		_letter_boxes.append(door.get_child(0))
	_flat = not get_viewport().use_xr
	Controls.headset_off = false
	var xr := XRServer.primary_interface as OpenXRInterface
	if xr:
		xr.session_visible.connect(func() -> void: Controls.headset_off = true)      # it is seen, but gets no hands and no buttons
		xr.session_focussed.connect(func() -> void: Controls.headset_off = false)
	_make_page()
	be_gentle(app.settings.gentle)
	set_physics_process(false)


# ---------- the page "Driving" ----------

func _make_page() -> void:
	var panel: Menu = app.panel
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 24)
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	var cards := GridContainer.new()
	cards.columns = 2
	cards.add_theme_constant_override("h_separation", 26)
	page.add_child(cards)
	for title: String in PAGE:
		var card := panel._guide_box(cards, title, Menu.TEAL if title == "Driving" else Menu.ORANGE)
		for line: String in PAGE[title]:
			panel._guide_text(card, line)
	_switch = panel._button("", func() -> void:
		be_gentle(not app.settings.gentle)
		panel.say("Slower and softer, in every car and on the board." if app.settings.gentle else "Back to the usual speed."))
	_switch.custom_minimum_size.y = 96
	page.add_child(_switch)
	panel.add_page("Driving", page)


# Every car takes its row of the table at once. The board asks for itself. The panel saves it as it closes.
func be_gentle(on: bool) -> void:
	app.settings.gentle = on
	_switch.text = "Gentle: on" if on else "Gentle: off"
	red.use(red.FEEL["red gentle" if on else "red"])
	for one in family:
		one.use(one.FEEL["family gentle" if on else "family"])


# ---------- what is asked ----------

# This hand holds something else than the wheel. Then its thumb button is that thing's: a hose has its tap there.
func _full(c: XRController3D) -> bool:
	return app.grabber.held(c) != null and not (car and car.wheel.held_by(c) or red.wheel.held_by(c))


func _left_button(button: String) -> void:
	if button == "ax_button" and not _full(player.left):
		request(&"door")


func _right_button(button: String) -> void:
	if button == "ax_button" and car:
		_thumb = 0.0
	elif button == "by_button" and (car or red.driving):   # on foot it is the jump's
		_home_held = 0.0
		set_physics_process(true)


func _right_released(button: String) -> void:
	if button == "by_button":
		_home_held = -1.0
	if button != "ax_button" or _thumb < 0.0:
		return
	if _thumb < WAY_OUT and not _full(player.right):
		request(&"gear")
	_thumb = -1.0


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E:
			request(&"door")
		elif event.keycode == KEY_R:
			request(&"home")
		elif car and car.has_meta("hazards") and not player._changing and not player.pointer.enabled:
			var lights: Indicators = car.get_meta("hazards")
			match event.keycode:
				KEY_V:
					lights.toggle()
				KEY_COMMA, KEY_PERIOD:
					var side := -1 if event.keycode == KEY_COMMA else 1
					lights.signal_turn(0 if lights.turn == side else side)


# &"door": in or out. &"gear": forward or back. &"home": the car goes back to its place. &"street": to the nearest lane,
# which is what "home" means while the car is stuck. Answered in the next physics step, where the walls can be asked.
func request(what: StringName) -> void:
	if player.pointer.enabled or player._changing or app.opening.active or app.organ.at_bench():
		return
	_asked = &"street" if what == &"home" and car and car.stuck else what
	set_physics_process(true)


func _answer(what: StringName) -> void:
	match what:
		&"door":
			if car:
				_leaving = true
			elif red.driving:
				red.request_toggle()
			elif not player.seated:
				var one := nearest_car(player.head.global_position)
				if one == red:
					red.request_toggle()
				elif one:
					_swing.start(one, -1.)
					one.sit()
		&"gear":
			if car:
				car.change_gear()
		&"home":
			if not car:
				red.request_reset()
			elif car.home_is_free():
				_going = what
				player.reseat()
			else:
				car.refuse()
		&"street":
			if car:
				_going = what
				player.reseat()


# A bumper has met something there. If that was the post of a letter box, its door falls open.
func bumped(at: Vector3) -> void:
	for door in _letter_boxes:
		var post: Vector3 = door.part.get_parent().global_position
		if Vector2(post.x - at.x, post.z - at.z).length() < CLAPS:
			door.clap()


# The one whose driver's door is nearest, if you can reach it.
func nearest_car(point: Vector3) -> Node3D:
	var best: Node3D = null
	var nearest := INF
	for one: Node3D in [red] + family:
		var far: float = one.door_from(point)
		if far < nearest:
			nearest = far
			best = one
	return best


# The rain keeps out of one sedan and of the wagon (town/seasons/squalls.gd): their cabins have different shapes. That is the
# sedan you sit in, or else the nearer of the two.
func dry_sedan(eye: Vector3) -> Node3D:
	if car == _pink or not red.driving and _pink.prop.global_position.distance_squared_to(eye) < red.global_position.distance_squared_to(eye):
		return _pink.prop
	return red


# ---------- at the wheel ----------

func _physics_process(dt: float) -> void:
	if _home_held >= 0.0:
		_home_held += dt
		if _home_held > HOLD_HOME:
			_home_held = -1.0                  # once per hold
			if car or red.driving:
				request(&"home")
	var asked := _asked
	_asked = &""
	if asked:
		_answer(asked)
	if car:
		_listen(dt)
		car.step(ask, dt)
		if car.moved:                      # only then: ride() tells what you hold that you were moved, and it passes walls
			carry()
		_rules(dt)
		if _flat and car:
			desktop_grip.step(car, player)
	_swing.step(dt)
	var rocks := false
	for one in family:
		rocks = one != car and one.settle(dt) or rocks
	if not car and not rocks and not _swing.door and _asked == &"" and _home_held < 0.0:
		set_physics_process(false)


# To where the car is now, and the open settings panel with you.
func carry() -> void:
	var was := player.global_transform
	player.ride(car.view(), car.eye_point())
	if player.pointer.enabled:
		car.carry_panel(app, was, player.global_transform)


func _listen(dt: float) -> void:
	if _thumb >= 0.0:
		_thumb += dt
		if _thumb > WAY_OUT and _full(player.left):
			_leaving = true
			_thumb = -1.0
	if player.pointer.enabled or Controls.headset_off:
		ask.halt(player, app.grabber, car.wheel, _flat)
		_neutral = true                    # then everything must be let go once
		return
	if player._changing or _leaving:
		ask.stop()
		return
	ask.read(player, app.grabber, car.wheel, _flat)
	_neutral = _neutral and not _flat and not ask.idle()
	if car.opened_inside and car.speed == 0.0 and ask.stick != Vector2.ZERO:   # you have opened a door: you want out
		_leaving = ask.stick.length() > Player.STAND_STICK
		ask.stop()
	elif _neutral:
		ask.stop()


func _rules(dt: float) -> void:
	# Taken off, the headset lies on a table and looks at the wall. That is not your head: it stands nobody up, and your
	# view is not set by it. All of that is asked when you wear it again.
	_put_on = PUT_ON if Controls.headset_off else maxf(_put_on - dt, 0.0)
	if _put_on > 0.0:
		player.ride_on = true
		_rolled = true
		return
	_look_round()
	var off := player.head.global_position.distance_to(player.seat_eye)
	if car.rolling:
		player.ride_on = true
		_since_tick += dt
		if off > DRIFTS and _since_tick > EVERY:
			_since_tick = 0.0
			for c in player.hands:
				Haptics.tick(c, .2)
	elif _leaving:
		_leaving = false
		_get_out()
	elif _rolled:                          # only a step from here on stands you up, not a chair that slid on the way
		_can_stand()
		if off > SLID:
			player.reseat(true)
	_rolled = car.rolling


# Where you would stand now, for whoever stands up. Without a place you stay in the seat.
func _can_stand() -> bool:
	var spot: Vector3 = car.exit_spot()
	player.ride_on = not spot.is_finite()
	if spot.is_finite():
		player.stand_where(spot)
	return spot.is_finite()


func _get_out() -> void:
	if _can_stand():
		var outside := car.to_local(player._seat_stand)
		if absf(outside.z) < 1. and absf(outside.x) > 1.:
			_swing.start(car, outside.x)
		player.stand()
	else:
		car.no_way(1.0, ask.by_hand)


# One stick drives, the other one aside turns you, about your head.
func _look_round() -> void:
	if absf(ask.look) < LOOKED:
		_looked = false
	if _looked or absf(ask.look) < LOOKS:
		return
	_looked = true
	var turn := Basis(Vector3.UP, -signf(ask.look) * deg_to_rad(player.turner.step_turn_angle))
	var at := player.head.global_position
	player.global_transform = Transform3D(turn, at - turn * at) * player.global_transform
	Player.moved_at = Engine.get_physics_frames()


# ---------- in and out ----------

# You were put somewhere else, in the black: into a seat, out of it, or into the same one again.
func _placed() -> void:
	var sits: Node3D = null
	if player.seated:
		for one in family:
			if one.eye_point().distance_to(player.seat_eye) < SAT:
				sits = one
	if car and sits != car:
		_end()
	if sits and not car:
		_begin(sits)
		if not car._one.sedan:             # the wagon stands in the garage, and the sedan before it
			for one in family:
				if one._one.sedan and not one.away:
					one.to_kerb()
	elif sits:
		player.ride_from(car.view())
		if _going == &"home":
			bring_home()
		elif _going == &"street":
			car.to_street()
			_neutral = true                # you may still hold the gas against the wall that was there
			_land()
	_going = &""


# The car, and you and your things in it.
func bring_home() -> void:
	car.go_home(true)
	_land()


func _land() -> void:
	carry()
	Player.ride_speed = Vector3.ZERO           # nothing flies on from that jump


# Tidy, before any part of the house goes back by itself. All cars stand in their morning places when the garage door
# looks for one in its way, and you are on your feet beside yours, the panel you pressed Tidy on still before you.
func _tidy() -> void:
	_swing.cancel()
	var was := player.global_transform
	var yours := car
	if red.driving:
		_put_beside(red)
	var feet := player.body.global_position
	var run_over := not player.seated and family.any(func(one: Node3D) -> bool: return one.away and one.lands_on(feet))
	for one in family:
		one.go_home()
	var red_at: AABB = red.global_transform * red.whole
	if family.any(func(one: Node3D) -> bool: return one.needs(red_at)):
		red._reset_pose()
	if yours:
		_put_beside(yours)
	elif run_over:
		player.spawn(app.house.spawn_at, app.house.spawn_yaw)
	if player.pointer.enabled and player.global_transform != was:
		red.carry_panel(app, was, player.global_transform)


# At once. Without a place there you stand at the front door.
func _put_beside(one: Node3D) -> void:
	var spot: Vector3 = one.exit_spot()
	if spot.is_finite():
		player.spawn(spot, one.global_rotation.y)
	else:
		player.spawn(app.house.spawn_at, app.house.spawn_yaw)
	Player.ride_speed = Vector3.ZERO


# Whether a car, or one of its open doors, is on this line: the garage door asks before it comes down.
func car_on(from: Vector3, to: Vector3) -> bool:
	for one in family:
		if one.crosses(from, to):
			return true
	return red.crosses(from, to)


func _begin(one: Node3D) -> void:
	car = one
	_put_on = 0.0
	Player.carrier = car
	player.ride_from(car.view())
	for c in player.hands:
		var held: Holdable = app.grabber.held(c)
		if held and not held.roams():      # the seat you took, or a letter box: that stays where it is
			app.grabber.finish_action(c)
		player.reserve_stick(c, true)
	_neutral = true
	_rolled = false
	_leaving = false
	_thumb = -1.0
	car.begin()
	if app.mirrors:
		app.mirrors.sit(car)
	_tell_travel(true)
	if _flat:
		desktop_grip.enter(car, player)
	set_physics_process(true)


func _end() -> void:
	for c in player.hands:
		if car.wheel.held_by(c):
			app.grabber.release(c)
		player.reserve_stick(c, false)
	if app.mirrors:
		app.mirrors.leave()
	Player.carrier = null
	player.ride_on = false
	ask.by_hand = false
	_thumb = -1.0
	if _flat:
		desktop_grip.leave(car, player)
	car.quit()
	car = null
	_tell_travel(false)
	set_physics_process(true)              # it may still rock


func _tell_travel(on: bool) -> void:
	app.set_meta("town_driving", on)
	app.travel.driving_changed(on)
