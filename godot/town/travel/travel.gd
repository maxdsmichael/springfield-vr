# Installed only by the PC town entry point. The existing Player still owns
# body motion, floor calibration, turn settings, collision hands and carrying.
extends Node3D

const Landing := preload("res://town/travel/landing.gd")
const Cue := preload("res://lib/pool/cue.gd")
const BRIDGE_REACH := .38
# Keep the palms turned in and fingers down when the hands are free.
# The pool reach and the driving rehearsal start from this same pose.
const REST_LEFT := Transform3D(Basis(Vector3.UP,-.44)*Basis(Vector3.RIGHT,-1.08),Vector3(-.302,.72,-.055))
const REST_RIGHT := Transform3D(Basis(Vector3.UP,.44)*Basis(Vector3.RIGHT,-1.08),Vector3(.302,.72,-.055))
const KEYS := ["home", "flanders", "milhouse", "school", "kwik", "moes", "plant", "mansion",
		"square", "row-03", "music", "E3-s2", "roof", "cooler"]
const NAMES := ["742 Evergreen Terrace", "Flanders", "Milhouse", "Springfield Elementary",
		"Kwik-E-Mart", "Moe's Tavern", "Power Plant", "Burns Manor",
		"Town Square", "First Church", "School music room", "Springfield Grocery", "Roof garden", "Beer cooler"]
const SHORTCUTS := ["1","2","3","4","5","6","7","8","9","0","[","]","G","G"]
const REACH := Layers.HAND_WORLD | Layers.ITEMS | Layers.MOVING | Layers.HINGED | Layers.WORLD | Layers.DOORS
const ARM := 1.1
const LEAN := 1.40
const CARRY := .775  # .73 from eye to wrist, plus .045 from wrist to the ray hit
const FADE := 0.12

class Keyboard extends XRToolsMovementProvider:
	var push := Vector2.ZERO

	func physics_movement(_dt: float, body: XRToolsPlayerBody, exclusive: bool) -> bool:
		if not exclusive and push != Vector2.ZERO:
			body.ground_control_velocity = push
		return false


var jumps_enabled := true
var _app: Node
var _player: Player
var _places: Dictionary
var _flat := false
var _keyboard: Keyboard
var _landing := Landing.new()
var _beam := MeshInstance3D.new()
var _ring := MeshInstance3D.new()
var _paint := StandardMaterial3D.new()
var _label := Label3D.new()
var _hud: CanvasLayer
var _area: Label
var _hint: Label
var _help_open := false
var _intro: Button
var _seasons: Button
var _choice := -1
var _timeout := 0.0
var _aiming := false
var _release := false
var _jump := -1
var _target := Vector3.INF
var _fade := 0.0
var _returning := false
var _grab := false
var _use := false
var _poke := false
var _tap_pending := false
var _pick := false       # a click while you drive: a button is pushed, anything else is taken (_desktop looks which)
var _distance := 0.65
var _leaning := false
var _wrist := 0.0
var _tip := [Vector3.ZERO, Vector3.ZERO, null]
var _last_pos := Vector3.INF
var _hidden := false
var _reaching := false
var _bridge := false
var _reach_fraction := 0.
var _plant := Vector3.INF
var _cue_yaw := 0.0
var _draw := 0.0
const GUIDE := "WASD   Walk      Esc   Cursor      /   Controls      H   Hide"
const HELP := "WASD   Walk      Shift   Run      Space or right click   Aim\n1–0   Travel      [   Music room      ]   Grocery      Esc   Cursor\nLeft click   Grab      Wheel   Reach      F   Use      Q   Press      C   Pool bridge\nF9   Play Intro      F10   Seasons      /   Close controls      H   Hide\nE   Get in or out of a car, step on or off the board      R   Car home"
const BRIDGE_HELP := "Pool   Hold C on cloth behind the white. Hold left click for the back hand.\nMove sideways to aim, pull back, then stroke forward. Release both to reset."
var _driving := false
var _ride_hint := ""     # the keys of what you ride, in place of GUIDE


func setup(app: Node, destinations: Dictionary) -> void:
	_app = app
	_app.set_meta("town_travel", self)
	_places = destinations
	_player = app.get("player")
	_flat = not get_viewport().use_xr
	process_physics_priority = -2
	set_physics_process(false)
	_build_pointer()
	if _flat:
		_keyboard = Keyboard.new()
		_player.body._movement_providers.append(_keyboard)
		_player.stick = func() -> Vector2: return _keyboard.push.normalized()
		_player.grabber.squeeze = _squeeze
		_player.grabber.trigger = func(c: XRController3D) -> bool: return c == _player.right and _use
		_tip[2] = _player.right
		_rest()
		_build_hud()
		if DisplayServer.get_name() != "headless" and "--run-shot-script" not in OS.get_cmdline_user_args():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_player.right.button_pressed.connect(_pressed)
		_player.right.button_released.connect(_released)


func _exit_tree() -> void:
	if is_instance_valid(_label):
		_label.queue_free()
	if is_instance_valid(_keyboard):
		if is_instance_valid(_player) and is_instance_valid(_player.body):
			_player.body._movement_providers.erase(_keyboard)
		_keyboard.free()
		PushButton.fake_tips.erase(_tip)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _build_pointer() -> void:
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var beam := BoxMesh.new()
	beam.size = Vector3(0.009, 0.009, 1)
	_beam.mesh = beam
	var ring := TorusMesh.new()
	ring.inner_radius = 0.14
	ring.outer_radius = 0.17
	ring.rings = 32
	ring.ring_segments = 8
	_ring.mesh = ring
	for part: MeshInstance3D in [_beam, _ring]:
		part.material_override = _paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.hide()
		add_child(part)
	_label.font_size = 32
	_label.pixel_size = 0.00065
	_label.no_depth_test = true
	_label.position = Vector3(0, -0.12, -0.9)
	_label.hide()
	_player.head.add_child(_label)


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_area = Label.new()
	_hint = Label.new()
	add_child(_hud)
	var dot := Label.new()
	for item: Label in [_area, _hint, dot]:
		_hud.add_child(item)
		item.add_theme_color_override("font_outline_color", Color("151627"))
		item.add_theme_constant_override("outline_size", 6)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for label: Label in [_area, _hint]:
		label.add_theme_font_override("font", Menu.font())
		label.add_theme_color_override("font_color", Menu.INK)
		label.add_theme_constant_override("outline_size", 0)
		label.add_theme_stylebox_override("normal", Menu._box(Menu.CREAM, 4, 19, 4, Vector2(16, 8)))
	_area.add_theme_font_size_override("font_size", 21)
	_area.position = Vector2(20, 18)
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.add_theme_constant_override("line_spacing", 6)
	dot.text = "•"
	dot.accessibility_name = "Aim point"
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_area.accessibility_description = "Nearest destination"
	_hint.accessibility_description = "Walking and interaction controls"
	# The headset and desktop camera both start at the origin until the first spawn.
	_app.player_positioned.connect(_update_area, CONNECT_ONE_SHOT)
	_fit_guide()


# The same button as on the settings panel, for a mouse. Esc frees the cursor to reach it.
func add_intro(on_press: Callable) -> void:
	_intro = Button.new()
	_intro.theme = Menu.cartoon(Menu.font())
	_intro.text = "Play Intro  (F9)"
	_intro.focus_mode = Control.FOCUS_NONE
	_intro.scale = Vector2.ONE * 0.5
	_intro.custom_minimum_size = Vector2(400, 84)
	_intro.pressed.connect(on_press)
	_hud.add_child(_intro)
	_intro.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_intro.position = Vector2(_hud.get_viewport().get_visible_rect().size.x - 220, 18)


func add_seasons(on_press: Callable) -> void:
	_seasons = Button.new()
	_seasons.theme = _intro.theme
	_seasons.theme_type_variation = "TabButton"
	_seasons.text = "Seasons  (F10)"
	_seasons.focus_mode = Control.FOCUS_NONE
	_seasons.scale = _intro.scale
	_seasons.custom_minimum_size = _intro.custom_minimum_size
	_seasons.pressed.connect(on_press)
	_hud.add_child(_seasons)
	_seasons.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_seasons.position = _intro.position + Vector2(0, 54)
	_hud.get_viewport().size_changed.connect(_fit_actions)
	_fit_actions()


func _fit_actions() -> void:
	var view := _hud.get_viewport().get_visible_rect().size
	var factor := clampf(view.y / 1580.0, .42, 1.0)
	_intro.scale = Vector2.ONE * factor
	_seasons.scale = _intro.scale
	_intro.position = Vector2(view.x - 400.0 * factor - 20.0, 18.0)
	_seasons.position = _intro.position + Vector2(0, 108.0 * factor)
	_fit_guide()


func _fit_guide() -> void:
	var view := _hud.get_viewport().get_visible_rect().size
	_hint.text = BRIDGE_HELP if _bridge else HELP if _help_open else _ride_hint if _ride_hint else GUIDE
	_hint.reset_size()
	_hint.scale = Vector2.ONE * clampf((view.x - 40.0) / maxf(1.0, _hint.size.x), .1, maxf(1.0, view.y / 1080.0))
	_hint.position = Vector2(20, view.y - 20.0 - _hint.size.y * _hint.scale.y)
	_area.scale = Vector2.ONE * clampf(view.y / 1080.0, .8, 2.0)


func _update_area() -> void:
	var at := _player.head.global_position
	if _last_pos.distance_squared_to(at) < 1.0:
		return
	_last_pos = at
	var best := INF
	for i in KEYS.size():
		if i < 12 and _places.has(KEYS[i]):
			var d := at.distance_squared_to(_places[KEYS[i]])
			if d < best:
				best = d
				_area.text = "%s   %s" % [SHORTCUTS[i], NAMES[i]]
				if KEYS[i] == "row-03" and best < 9.:
					_area.text += "     O   Play organ"
	if _near_door():
		_area.text = "G   Down to shop" if at.y > 3.1 else "G   Up to roof garden"


# Neither a jump nor the mouse now.
func _busy() -> bool:
	return _player.pointer.enabled or _player._changing or _app.seasons.is_open() or _app.opening.active


# No jump now. Driving, the mouse still looks, presses and takes.
func _blocked() -> bool:
	return _app.get_meta("town_driving", false) or _busy()


# You drive or ride, or no longer. `hint`: its keys, shown where the walking keys were. Without one, as in the
# cars, everything is hidden until you ask with /.
func driving_changed(on: bool, hint := "") -> void:
	_driving = on
	_ride_hint = hint if on else ""
	_cancel()
	if _flat:
		if on:
			_help_open = false
		_fit_guide()
		for item: Control in [_area, _intro, _seasons]:   # no street name and no film while you drive
			if item:
				item.visible = not on
		_show_hud()
		if not on:
			_last_pos = Vector3.INF
			_update_area()


func _show_hud() -> void:
	_hud.visible = not _hidden and (not _driving or _ride_hint != "" or _help_open)


func _pressed(button: String) -> void:
	if _app.organ.at_bench():
		return
	if _blocked() or _player.grabber.held(_player.right) != null or _fade > 0:
		return
	if button == "by_button":
		if _aiming:
			_cancel()
		elif jumps_enabled and not _places.is_empty():
			for i in KEYS.size():
				_choice = (_choice + 1) % KEYS.size()
				if _choice >= 12 and (not _near_door() or _choice != _passage()):
					continue
				if _places.has(KEYS[_choice]):
					_label.text = "%s\nB  Next     A  Go" % NAMES[_choice]
					_label.show()
					_timeout = 4.0
					set_physics_process(true)
					break
	elif button == "ax_button":
		if _choice >= 0:
			jump_to(_choice)
		else:
			_begin()


func _released(button: String) -> void:
	if button == "ax_button" and _aiming:
		_release = true


func _begin() -> void:
	if _bridge or _aiming or _blocked() or _player.seated or _fade > 0 or _jump >= 0:
		return
	_aiming = true
	_release = false
	set_physics_process(true)


func _near_door() -> bool:
	var at := _player.head.global_position
	var key := "roof" if at.y > 3.1 else "cooler"
	if not _places.has(key):
		return false
	var point: Vector3 = _places[key]
	return absf(point.y + 1.45 - at.y) < 1.3 and Vector2(point.x,point.z).distance_to(Vector2(at.x,at.z)) < 1.7


func _passage() -> int:
	return 13 if _player.head.global_position.y > 3.1 else 12


func jump_to(index: int) -> void:
	if _bridge or not jumps_enabled or index < 0 or index >= KEYS.size() or not _places.has(KEYS[index]):
		return
	if _blocked() or _fade > 0 or _player.seated:
		return
	# A VR selection can stay on screen for four seconds after walking away.
	if index >= 12 and (not _near_door() or index != _passage()):
		_end_aim()
		return
	_end_aim()
	_jump = index
	set_physics_process(true)


func _end_aim() -> void:
	_release = false
	_aiming = false
	_choice = -1
	_label.hide()
	_ring.hide()
	_beam.hide()


func _cancel() -> void:
	_end_aim()
	_jump = -1
	if _fade > 0 and not _player._changing:
		_player._set_fade(0)
	_fade = 0
	_returning = false
	if _flat:
		_keyboard.push = Vector2.ZERO
		_set_bridge(false)
		_grab = false
		_wrist = 0.0
		_use = false
		_poke = false
		_pick = false
		_tap_pending = false
		_rest()
	set_physics_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(_player):
		_cancel()
		if _flat:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _input(event: InputEvent) -> void:
	if not _flat or not is_instance_valid(_player):
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_cancel()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if _busy():
		return
	if event is InputEventKey:   # driving: jump_to, _begin and _set_bridge refuse
		if event.echo:
			return
		var key: int = event.physical_keycode if event.physical_keycode else event.keycode
		# The vehicle handles E. Waking idle walking controls during the
		# seat fade would cancel the reach and rest both hands at the hip.
		if key == KEY_E:
			return
		if key == KEY_SLASH and event.pressed:
			_help_open = not _help_open
			_fit_guide()
			_show_hud()
			return
		if key == KEY_H and event.pressed:
			_hidden = not _hidden
			_show_hud()
		if key == KEY_G and event.pressed and _near_door():
			jump_to(_passage())
			return
		if event.pressed and key in [KEY_0, KEY_BRACKETLEFT, KEY_BRACKETRIGHT]:
			jump_to(9 + [KEY_0, KEY_BRACKETLEFT, KEY_BRACKETRIGHT].find(key))
			return
		if key >= KEY_1 and key <= KEY_9 and event.pressed:
			jump_to(key - KEY_1)
		if key == KEY_SPACE:
			if event.pressed:
				_begin()
			elif _aiming:
				_release = true
		if key == KEY_C and (not event.pressed or (not _aiming and _fade == 0 and not _player.seated)):
			_set_bridge(event.pressed)
		if key == KEY_F:
			_use = event.pressed
		if key == KEY_Q:
			_poke = event.pressed
			_tap_pending = event.pressed
		set_physics_process(true)
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless":
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if _hud.visible:
				for button: Button in [_intro, _seasons]:
					if button and button.visible and (button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, button.size)).has_point(event.position):
						return   # the button's own click
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event is InputEventMouseMotion:
		if _bridge:
			_cue_yaw += event.relative.x * 0.002
			if _grab:
				_draw = clampf(_draw + event.relative.y * 0.0015, -0.14, 0.32)
			return
		var head := _player.head
		head.rotation.y -= event.relative.x * 0.0024
		head.rotation.x = clampf(head.rotation.x - event.relative.y * 0.0024, -1.48, 1.48)
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_grab = event.pressed and not _driving
				_pick = event.pressed and _driving
				if _driving:
					_poke = false
				_wrist = 0.0
				if not _bridge and _reach_fraction == 0.:
					_draw = 0.0
			MOUSE_BUTTON_RIGHT:
				if event.pressed:
					_begin()
				elif _aiming:
					_release = true
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					var turn := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
					if _player.grabber.held(_player.right) is Knob:
						_wrist += 0.45 * turn
					else:
						_leaning = false
						_distance = clampf(_distance + .06 * turn, .22, ARM)
		set_physics_process(true)


# Keep the front controller planted. The cue's own bridge, grip and stroke
# logic measures the back controller, including its real displacement per tick.
func _squeeze(c: XRController3D, _threshold: float) -> bool:
	# Neither hand can pick up a ball on the way across the rail.
	if _bridge:
		return _reach_fraction >= 1. and (c == _player.left or _grab)
	return c == _player.right and _grab and _reach_fraction == 0.


func _set_bridge(on: bool) -> void:
	if on == _bridge or (on and (_grab or _poke or _use or _blocked())):
		return
	_bridge = on
	_grab = false
	if _reach_fraction == 0.:
		_plant = Vector3.INF
		_draw = 0.
	_fit_guide()


func _two_hands(space: PhysicsDirectSpaceState3D) -> void:
	_reaching = true
	if _bridge:
		_keyboard.push = Vector2.ZERO
	if not _plant.is_finite():
		var eye := _player.head.global_transform
		var hit := _landing.cast(space, eye.origin, eye.origin - eye.basis.z * 1.55, REACH)
		if hit.is_empty() or hit.normal.y < 0.7:
			_set_bridge(false)
			return
		_plant = hit.position + Vector3.UP * 0.055
		_cue_yaw = atan2(eye.basis.z.x, eye.basis.z.z)
	var orientation := Basis(Vector3.UP, _cue_yaw)
	var dt := get_physics_process_delta_time()
	if not _grab and not _player.grabber.held(_player.right):
		_draw = move_toward(_draw, 0., dt)
	var rear := _plant + orientation.z * (0.48 + _draw) + Vector3.UP * 0.07
	var shaft := orientation * Basis(Vector3.RIGHT, -atan(Cue.PITCH))
	var left := Transform3D(shaft * Cue.palm_down(1.), _plant)
	var right := Transform3D(shaft * Cue.GRASP, rear)
	_reach_fraction = move_toward(_reach_fraction, 1. if _bridge else 0., dt / BRIDGE_REACH)
	if _reach_fraction == 0.:
		_rest()
		return
	var t := smoothstep(0., 1., _reach_fraction)
	var arc := Vector3.UP * (.15 * sin(PI * t))
	_player.left.global_transform = (_player.global_transform * REST_LEFT).interpolate_with(left, t).translated(arc)
	_player.right.global_transform = (_player.global_transform * REST_RIGHT).interpolate_with(right, t).translated(arc)


func _rest() -> void:
	_reaching = false
	_reach_fraction = 0.
	_leaning = false
	_distance = minf(_distance, ARM)
	PushButton.fake_tips.erase(_tip)
	_player.right.transform = REST_RIGHT
	_player.left.transform = REST_LEFT


func _has_button(body: Node) -> bool:
	return body.has_meta("prop") and not (body.get_meta("prop") as Node).find_children("*", "PushButton", false, false).is_empty()


# A mouse user has a fixed standing eye and cannot bend at the waist. Allow
# a little lean over the bumper only if the first thing hit is the actual
# parcel. The lid, other gifts and ordinary hand reach still block the ray.
func desktop_hit(space: PhysicsDirectSpaceState3D, eye: Transform3D) -> Dictionary:
	var hit := _landing.cast(space, eye.origin, eye.origin - eye.basis.z * LEAN, REACH)
	if not hit.is_empty() and eye.origin.distance_squared_to(hit.position) > ARM * ARM \
			and not (hit.collider and hit.collider.has_meta(&"desktop_lean")):
		return {}
	return hit


func _desktop(space: PhysicsDirectSpaceState3D) -> void:
	var move := Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
			int(Input.is_physical_key_pressed(KEY_W)) - int(Input.is_physical_key_pressed(KEY_S)))
	_keyboard.push = Vector2.ZERO if _driving else move.normalized() * (4.8 if Input.is_key_pressed(KEY_SHIFT) else 2.1)
	_update_area()
	if _bridge or _reach_fraction > 0.:
		_two_hands(space)
		return
	if not _grab and not _poke and not _use and not _pick:
		# Let the Grabber sample release here before the hand returns to rest.
		if _reaching and _player.grabber.holding.is_empty():
			_rest()
		return
	_reaching = true
	var eye := _player.head.global_transform
	var ray := -eye.basis.z
	var hand := _player.right
	var held := _player.grabber.held(hand)
	# Straighten up after taking a parcel. Turning the wheel always gives
	# direct control of reach back to the player.
	if _leaning and held is Carried and held.body.has_meta(&"desktop_lean"):
		_distance = move_toward(_distance, CARRY, get_physics_process_delta_time() * 1.8)
		_leaning = _distance > CARRY
	elif not held:
		_distance = minf(_distance, ARM)
	var stop := eye.origin + ray * _distance
	var into := ray
	if not held:
		var hit := desktop_hit(space, eye) if _grab else _landing.cast(space, eye.origin, eye.origin + ray * ARM, REACH)
		_leaning = false
		if _pick:
			_pick = false
			_poke = not hit.is_empty() and _has_button(hit.collider)
			_grab = not _poke
		if not hit.is_empty():
			stop = hit.position
			# A mouse press goes into the surface. Continuing along an oblique
			# view ray can put the fingertip a whole key beyond the one under the cursor.
			if not hit.normal.is_zero_approx():
				into = -hit.normal
			_distance = clampf(eye.origin.distance_to(stop), 0.22, LEAN)
			_leaning = _grab and _distance > CARRY and hit.collider and hit.collider.has_meta(&"desktop_lean")
			# One knuckle tap at the crosshair. Holding Q still presses a button.
			if _tap_pending and not _grab and hit.collider.has_meta(&"contact_voice"):
				var cue := Matter.knock_on(hit.collider, hit.shape, "", stop)
				if not cue.is_empty():
					Matter.play_contact(cue, hit.collider, hand, stop, stop - into * .015, -9.0)
	_tap_pending = false
	var palm := eye.basis
	var grip := held as Knob
	if grip:
		palm = Basis((grip.part.global_basis * grip.axis).normalized(), _wrist) * palm
	hand.global_transform = Transform3D(palm, stop - ray * 0.045)
	if _poke and not _grab:
		# Flat mode has no tracked fingertip. Supply the same two contact
		# points used by the house's --hand camera, leaving switches in charge.
		_tip[0] = stop + into * 0.027
		_tip[1] = Hands.seen_bone(hand, "Index_Tip")
		if not _tip in PushButton.fake_tips:
			PushButton.fake_tips.append(_tip)
	else:
		PushButton.fake_tips.erase(_tip)


func _preview(space: PhysicsDirectSpaceState3D) -> void:
	var source: Node3D = _player.head if _flat else _player.right
	var origin := source.global_position
	var direction := -source.global_basis.z
	var end := origin + direction * 12.0
	var hit := _landing.cast(space, origin, end)
	_target = Vector3.INF
	if not hit.is_empty():
		end = hit.position
		# Level with you, or on the hills: up the street the ground can be a metre higher. A roof is neither.
		var land: float = _app.terrain.G + _app.terrain.ground(end.x, end.z)
		if hit.normal.y > Landing.LEVEL and (absf(end.y - _player.body.global_position.y) < 0.38 or absf(end.y - land) < 0.2):
			_target = _checked(space, end)
	var good := _target.is_finite()
	_paint.albedo_color = Color("62ffb8") if good else Color("ff5545")
	_beam.global_transform = Transform3D(source.global_basis.scaled_local(Vector3(1, 1,
			maxf(0.001, origin.distance_to(end)))), (origin + end) * 0.5)
	_beam.show()
	_ring.visible = good
	if good:
		_ring.global_position = _target + Vector3.UP * 0.023


func _checked(space: PhysicsDirectSpaceState3D, at: Vector3) -> Vector3:
	var eye := _player.head.global_position
	var height := eye.y - _player.body.global_position.y
	return _landing.check(space, at, height, eye if _jump < 0 else Vector3.INF)


func _arrive(space: PhysicsDirectSpaceState3D) -> void:
	var at := _checked(space, _target)
	if not at.is_finite():
		return
	var look := _player.head.global_basis.z
	for hand in _player.hands:
		var held := _player.grabber.held(hand)
		if is_instance_valid(held) and held.part.has_meta(ClimbMovement.ANCHOR):
			_player.grabber.release(hand)
	var facing := atan2(look.x, look.z) if _jump < 0 else 0.0
	if _jump >= 0 and KEYS[_jump] == "music":
		facing = PI
	_player.spawn(at, facing)
	_player.body.velocity = Vector3.ZERO
	if _flat:
		_last_pos = Vector3.INF
		_update_area()


func _physics_process(dt: float) -> void:
	if _driving != bool(_app.get_meta("town_driving", false)):
		driving_changed(not _driving)
	if _busy() or ((_driving or _player.seated) and (_bridge or _aiming or _fade > 0 or _jump >= 0)) or (not _flat and (_aiming or _choice >= 0) and (
			not _player.right.get_has_tracking_data() or _player.grabber.held(_player.right) != null)):
		_cancel()
		return
	var space := get_world_3d().direct_space_state
	if _flat:
		_desktop(space)
	if _choice >= 0:
		_timeout -= dt
		if _timeout <= 0:
			_end_aim()
	if _aiming:
		_preview(space)
		if not _release:
			return
		_end_aim()
		if _target.is_finite():
			_fade = 0.001
	elif _jump >= 0 and _fade == 0:
		_target = _checked(space, _places[KEYS[_jump]])
		if _target.is_finite():
			_fade = 0.001
		else:
			_jump = -1
	if _fade > 0:
		_fade = move_toward(_fade, 0.0 if _returning else 1.0, dt / FADE)
		_player._set_fade(_fade)
		if _fade == 1.0:
			_arrive(space)
			_returning = true
			_jump = -1
		elif _fade == 0.0:
			_returning = false
		return
	if _choice < 0 and (not _flat or (_keyboard.push == Vector2.ZERO and not _grab and not _use and not _poke and not _pick
			and not _bridge and _reach_fraction == 0. and _player.grabber.holding.is_empty())):
		set_physics_process(false)
