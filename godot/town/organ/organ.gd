# The organ console lives in the town. Only the key action is shared with the upright.
extends Node3D

const Manual = preload("res://lib/interact/keybed.gd")
const Cabinet = preload("res://town/organ/cabinet.gd")
const Wind = preload("res://town/organ/wind.gd")
const ShowVoice = preload("res://lib/show_voice.gd")
const Plate = preload("res://town/touch_plate.gd")
const SHEET := Vector3(.204,.136,.03)
const MIDWAY := 2   # the hymn that is cut in where the music is already loud (rooms/church/clips.json)
const SEAT := Vector3(0,1.342,.489)
const BENCH := Vector3(0,.623,.397)
const AISLE := Vector3(-1.09,0.,.57)
const CHURCH := AABB(Vector3(-11.,-.6,-2.),Vector3(13.,6.6,15.3))
const GREAT := [KEY_Z,KEY_S,KEY_X,KEY_D,KEY_C,KEY_V,KEY_G,KEY_B,KEY_H,KEY_N,KEY_J,KEY_M,KEY_COMMA]
const SWELL := [KEY_Q,KEY_2,KEY_W,KEY_3,KEY_E,KEY_R,KEY_5,KEY_T,KEY_6,KEY_Y,KEY_7,KEY_U,KEY_I]
const NAMES := ["C","C#","D","Eb","E","F","F#","G","Ab","A","Bb","B"]
const MOUSE := "mouse"
const FOOT := "foot"
const SET := 0
const CANCEL := 5
const MOTOR := 6
const MIDI := 7

class Grip extends Holdable:
	var size := Vector3(.061,.061,.032)

	func _reach_box() -> AABB:
		return AABB(-size*.5,size)

	func reach(point: Vector3) -> float:
		var p := part.to_local(point)
		return p.distance_to(p.clamp(-size*.5, size*.5))

var wind := Wind.new()
var cabinet := Cabinet.new()
var recital := preload("res://town/organ/recital.gd").new()
var singing: ShowVoice   # the congregation in the pews (town/opening/nave.gd)
var sheet: Plate         # its hymn sheet, or null while there is nothing to sing
var _rise: Tween
var _autoplay := false
var _tabs: Array[Label3D] = []
var manuals: Array[Manual] = []
var pedal_down: Array[int] = []
var memory := [0x0111, 0x0135, 0x5335, 0x737f]
var selected := 12
var octave := 60
var midi_open := false
var _app: Node
var _player: Player
var _controls := Node3D.new()
var _owners := {}  # source -> manual * 128 + MIDI number
var _fingers := {}
var _pulls := {}
var _pressed := {}
var _local := false
var _suspended := false
var _sitting := false
var _writing := false
var _pedal_step := 0
var _mouse_down := false
var _look := false
var _initial_pitch := 0.
var _hint: Label
var _hud_was_visible := true
var _midi_owned := false
var _saved_mouse: Input.MouseMode


func setup(app: Node) -> void:
	_app = app
	_player = app.player
	var site: int = app.index["row-03"]
	position = app.lots[site].entry + Vector3(4.577,.388,-12.826)
	add_child(wind)
	add_child(cabinet)
	recital.load_book()
	if recital.available():
		cabinet.build(app.shells.paint,recital.score.title,recital.score.artist)
		# The lower edge sits behind an oak lip. Leave the tabs above it even from the bench.
		for page in cabinet.pages:
			recital.library.leaf(page, Transform3D(Basis.IDENTITY, Vector3(0,.006,.002)), Vector2(.189,.175))
	else:
		cabinet.build(app.shells.paint)
	for i in 2:
		_manual(i)
	pedal_down.resize(32)
	pedal_down.fill(0)
	add_child(_controls)
	_controls.process_mode = PROCESS_MODE_DISABLED
	_install_grips()
	_proximity()
	singing = app.get_node("Entrances/row-03/Nave").singing
	singing.began.connect(_rise_in)
	singing.ended.connect(func(_whole: bool):
		if _rise:
			_rise.kill())
	_hymn_sheet()
	wind.pressure_changed.connect(func(value: float): cabinet.needle.rotation.z = 1.25 - value*2.5)
	var district: String = app.grid.block_of(site)
	app.grid.power_changed.connect(func(block: String, on: bool):
		if block == district:
			wind.supply(on, wind.blower)
			_supplied()
			_status())
	wind.supply(app.grid.has_power(site),true)
	_supplied()
	cabinet.needle.rotation.z = -1.25
	cabinet.select(selected)
	set_expression(.85)
	registration(memory[0],true)
	set_process(false)
	_autoplay = "--organ-play" in OS.get_cmdline_user_args()
	if _autoplay or "--organ" in OS.get_cmdline_user_args():
		app.player_positioned.connect(_arrive,CONNECT_ONE_SHOT)
	if get_viewport().use_xr:
		_player.right.button_pressed.connect(_vr_button)
	else:
		var panel := CanvasLayer.new()
		add_child(panel)
		_hint = Label.new()
		panel.add_child(_hint)
		_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_hint.offset_top = -88. if recital.available() else -65.
		_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hint.add_theme_color_override("font_outline_color", Color("241928"))
		_hint.add_theme_constant_override("outline_size", 6)
		_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hint.hide()


# Without its blower the organ gives no note, and nobody sings.
func _supplied() -> void:
	var on := wind.mains and wind.blower
	cabinet.lamps(on)
	singing.powered = on


# A sheet of its own beside the book, which turns the owner's recital. It is there only with something to sing.
func _hymn_sheet() -> void:
	if sheet or not singing.has_clips():
		return
	sheet = Plate.new()
	cabinet.hymn_sheet(sheet)
	sheet.setup(SHEET,singing)
	sheet.touched.connect(_hymn)


func _hymn() -> void:
	recital.stop(self)
	Sounds.play("paper_rustle",sheet.global_position,-6.)
	singing.toggle(.5)


func _rise_in(number: int) -> void:
	if number == MIDWAY:
		singing.player.volume_linear = .02
		_rise = create_tween()
		_rise.tween_property(singing.player,"volume_linear",db_to_linear(singing.loud),1.2)


# Let a headset wearer choose when to sit. Desktop players can start at
# the keys, with a clear space beside the bench when they stand up.
func _arrive() -> void:
	_player.spawn(to_global(AISLE),-.98)
	if not get_viewport().use_xr:
		await sit()
	if _autoplay:
		if not recital.available():
			push_warning("Place a MIDI score in organ/recital.mid to play automatically.")
		elif _local:
			_start_score()


func _start_score() -> void:
	_autoplay = false
	recital.toggle(self)


func _let_ring() -> void:
	# The low sub bass plays its recorded release at half speed.
	await get_tree().create_timer(2.8).timeout
	if not _local and not recital.active:
		wind.listen(false)


func _manual(i: int) -> void:
	var m := Manual.new()
	m.name = "Great" if i == 0 else "Swell"
	add_child(m)
	m.app = _app
	m.length = .851
	m.depth = .148
	m.high = .034
	m._frame = global_transform.translated_local(Vector3(-m.length/2.,.825+.092*i,-.126*i))
	m.build_action(36,36)
	m.keys.visibility_range_end = 17.
	m.lines.visibility_range_end = 7.
	m.key_pressed.connect(func(k: int, _speed: float): wind.key(i,m.midi[k],true))
	m.key_released.connect(func(k: int): wind.key(i,m.midi[k],false))
	manuals.append(m)
	# A solid stop at the bottom of the stroke leaves the fingertip free
	# to cross the threshold. A collider on each key would trap the hand.
	var bed := StaticBody3D.new()
	bed.collision_layer = Layers.HAND_WORLD
	bed.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(m.length,.031,m.depth)
	shape.shape = box
	shape.position = Vector3(m.length/2.,-Manual.DIP-.0155,-m.depth/2.)
	bed.add_child(shape)
	m.add_child(bed)
	bed.global_transform = m._frame


func _grip(at: Node3D, size: Vector3, priority := 1) -> Grip:
	var grip := Grip.new()
	grip.size = size
	grip.priority = priority
	grip.within = .043
	grip.locks_hand = false
	grip.part = at
	_controls.add_child(grip)
	return grip


func _install_grips() -> void:
	var seat := Node3D.new()
	seat.position = BENCH
	add_child(seat)
	var bench := _grip(seat,Vector3(1.566,.14,.44),-1)
	bench.taken.connect(func(_hand: XRController3D): sit())
	for i in cabinet.pages.size():
		var page := _grip(cabinet.pages[i],Vector3(.182,.172,.016))
		page.taken.connect(func(_hand: XRController3D): _page(i))
		if recital.library.tunes.size() > 1:
			var corner := Node3D.new()
			corner.position = Vector3(-.06 if i == 0 else .06,-.072,.003)
			cabinet.pages[i].add_child(corner)
			var tag := Label3D.new()
			tag.text = "< TUNE" if i == 0 else "TUNE >"
			tag.font_size = 42
			tag.pixel_size = .00030
			tag.modulate = Color("fff4d5")
			tag.outline_modulate = Color("12618b")
			tag.outline_size = 16
			corner.add_child(tag)
			tag.visible = recital.library.current.pages.is_empty()
			_tabs.append(tag)
			var tab := _grip(corner,Vector3(.049,.029,.01),2)
			tab.within = .015
			tab.taken.connect(func(_hand: XRController3D): _turn_book(i))
	for i in cabinet.knobs.size():
		var knob := cabinet.knobs[i]
		var grip := _grip(knob,Vector3(.058,.058,.043))
		grip.taken.connect(_begin_pull.bind(i))
		grip.released.connect(_end_pull)
	for i in cabinet.pistons.size():
		var grip := _grip(cabinet.pistons[i],Vector3(.044,.044,.036))
		grip.taken.connect(func(_hand: XRController3D): piston(i))
	var shoe := _grip(cabinet.shoe,Vector3(.142,.242,.048))
	shoe.taken.connect(func(hand: XRController3D):
		_pulls[hand] = [-1, to_local(hand.global_position).y, wind.expression])
	shoe.released.connect(_end_pull)


func _begin_pull(hand: XRController3D, index: int) -> void:
	var mount := cabinet.knobs[index].get_parent_node_3d()
	_pulls[hand] = [index, mount.to_local(hand.global_position).z, false]


func _end_pull(hand: XRController3D) -> void:
	if not _pulls.has(hand):
		return
	var action: Array = _pulls[hand]
	_pulls.erase(hand)
	if action[0] >= 0 and not action[2]:
		toggle(action[0])


func _pull(hand: XRController3D, action: Array) -> void:
	var i: int = action[0]
	if i < 0:
		set_expression(action[2] + (to_local(hand.global_position).y - action[1])*4.)
		return
	var mount := cabinet.knobs[i].get_parent_node_3d()
	var distance: float = mount.to_local(hand.global_position).z - action[1]
	if absf(distance) > .02:
		action[2] = true
		if (distance > 0.) != bool(wind.stops & (1 << i)):
			toggle(i)
			Haptics.tick(hand,.37,185.)


func _proximity() -> void:
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = preload("res://town/fronts/swing.gd").EYE
	var trigger := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.8,3.6,4.4)
	trigger.shape = box
	trigger.position = Vector3(0,1.1,.44)
	area.add_child(trigger)
	area.area_entered.connect(func(_eye: Area3D): _near(true))
	area.area_exited.connect(func(_eye: Area3D): _near(false))
	add_child(area)


func _near(on: bool) -> void:
	if _local == on:
		return
	_local = on
	if not on:
		_leave()
		_pulls.clear()
		if not recital.active:
			_suspended = false
	_controls.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
	wind.listen(on or recital.active)
	set_process(on or recital.active)
	_status()


func at_bench() -> bool:
	return _player != null and _player.seated and _player.seat_eye.is_equal_approx(to_global(SEAT))


func sit() -> void:
	if _player._changing or _player.seated or _app.opening.active or _app.travel._blocked():
		return
	var near := _local
	var back: Vector3 = to_global(AISLE) if near else _player.head.global_position
	_initial_pitch = _player.head.rotation.x
	_app.travel._cancel()
	await _player.sit(to_global(SEAT),0.,back)
	if at_bench():
		_sitting = true
		_player.reserve_stick(_player.left,true)
		_player.reserve_stick(_player.right,true)
		if not get_viewport().use_xr:
			_hud_was_visible = _app.travel._hud.visible
			_app.travel._hud.hide()
			_player.head.rotation.x = -.536
			_saved_mouse = Input.mouse_mode
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_status()


func _stand() -> void:
	# The desktop shortcut can seat a player from the front walk. Stand
	# inside for a running recital so the first step doesn't end the music.
	if recital.active and at_bench() and not CHURCH.has_point(to_local(_player._seat_stand)):
		_player._seat_stand = to_global(AISLE)
	_player.stand()


func _leave() -> void:
	release_all(true)
	if _sitting:
		_sitting = false
		_player.reserve_stick(_player.left,false)
		_player.reserve_stick(_player.right,false)
		if not get_viewport().use_xr:
			_app.travel._hud.visible = _hud_was_visible
			_player.head.rotation.x = _initial_pitch
			Input.mouse_mode = _saved_mouse
		_status()
	if midi_open:
		_close_midi()


func registration(mask: int, instant := false) -> void:
	wind.register(mask & 0xffff)
	cabinet.draw(wind.stops,instant)
	_status()


func toggle(i: int) -> void:
	wind.click()
	registration(wind.stops ^ (1 << i))


func piston(i: int) -> void:
	wind.click()
	match i:
		SET:
			_writing = not _writing
		CANCEL:
			registration(0)
		MOTOR:
			wind.supply(wind.mains,not wind.blower)
			_supplied()
		MIDI:
			if midi_open:
				_close_midi()
			else:
				_midi_owned = OS.get_connected_midi_inputs().is_empty()
				if _midi_owned:
					OS.open_midi_inputs()
				midi_open = true
		_:
			if _writing:
				memory[i-1] = wind.stops
			else:
				registration(memory[i-1])
	if i != SET and _writing:
		_writing = false
		cabinet.push(SET,false)
	cabinet.push(i, _writing or (i == MOTOR and not wind.blower) or (i == MIDI and midi_open))
	_status()


func set_expression(amount: float) -> void:
	wind.swell(amount)
	cabinet.swell(wind.expression)
	_status()


# MIDI, a finger, and a computer key may all be holding the same note.
func play(source: Variant, division: int, note: int) -> void:
	if not _local and not (recital.active and source is Vector2i):
		return
	if division < 0 or division > 2 or note < 36 or note > (67 if division == 2 else 96):
		return
	var id := division * 128 + note
	if _owners.get(source,-1) == id:
		return
	release(source)
	singing.stop()
	_owners[source] = id
	if division == 2:
		var index := note-36
		pedal_down[index] += 1
		if pedal_down[index] == 1:
			cabinet.pedal(index,true)
			if index == selected:
				cabinet.select(index)
			wind.key(2,note,true)
	else:
		var m := manuals[division]
		m._press(m.midi.find(note),1.)


func release(source: Variant) -> void:
	if not _owners.has(source):
		return
	var id: int = _owners[source]
	_owners.erase(source)
	var note := id % 128
	if id / 128 == 2:
		var index := note - 36
		pedal_down[index] -= 1
		if pedal_down[index] == 0:
			cabinet.pedal(index,false)
			if index == selected:
				cabinet.select(index)
			wind.key(2,note,false)
	else:
		var m := manuals[id / 128]
		m._let_go(m.midi.find(note))


func release_all(keep_score := false) -> void:
	if not keep_score:
		recital.stop(self)
		singing.stop()
	for source in _owners.keys():
		if not keep_score or not source is Vector2i:
			release(source)
	_fingers.clear()
	_pressed.clear()
	_mouse_down = false
	_look = false
	_pedal_step = 0
	for m in manuals:
		for hand: XRController3D in m._pointing:
			if m._pointing[hand]:
				Hands.clear_pose(hand,m)
		m._pointing.clear()


func _touch(who: Variant, point: Vector3) -> void:
	for i in 2:
		var m := manuals[i]
		var hit := m.contact(m._frame.affine_inverse() * point)
		if hit.x < 0:
			continue
		var note := m.midi[int(hit.x)]
		var already: bool = _owners.get(who,-1) == i*128+note
		if hit.y >= (Manual.LIFT if already else Manual.PRESS):
			if not already and who is XRController3D:
				Haptics.clack(who,.26)
			play(who,i,note)
			return
	release(who)
	var p := to_local(point)
	if p.y < .205:
		var pedal := cabinet.foot_at(p)
		if pedal >= 0:
			play(who,2,pedal+36)
		return
	if p.y < .715 or p.y > .79 or p.z > .086 or p.z < .018:
		_pressed.erase(who)
		return
	for i in cabinet.pistons.size():
		var button := cabinet.pistons[i].to_local(point)
		if button.z < -.004 and button.z > -.033 and Vector2(button.x,button.y).length() < .025:
			if _pressed.get(who,-1) != i:
				_pressed[who] = i
				piston(i)
			return


func _process(dt: float) -> void:
	if _sitting and not at_bench():
		_leave()
	if _app.menu.visible or _app.opening.active or _app.seasons.is_open():
		_suspend()
		return
	if _suspended:
		_suspended = false
		if not recital.paused:
			recital.silence(self,false)
		if _sitting and not get_viewport().use_xr:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_status()
	if _autoplay and _local and (get_viewport().use_xr or _sitting):
		_start_score()
	if recital.active:
		# You can walk down the aisle and listen from the pews. The
		# proximity trigger still puts the controls to sleep at the bench.
		var p := to_local(_player.head.global_position)
		if not CHURCH.has_point(p):
			recital.stop(self)
		else:
			recital.advance(self,dt)
			if not recital.active and not _local:
				set_process(false)
				_let_ring()
				return
	if not _local:
		if not recital.active:
			wind.listen(false)
			set_process(false)
		return
	if _player._changing:
		return
	for hand: XRController3D in _pulls:
		_pull(hand,_pulls[hand])
	for hand: XRController3D in _app.hands:
		if hand.get_has_tracking_data() and not _app.grabber.holding.has(hand):
			_touch(hand,Hands.fingertip(hand))
		elif _owners.has(hand):
			release(hand)
	for m in manuals:
		m._point_fingers()
	var count := PushButton.fake_tips.size()
	for i in count:
		var who := -1-i
		_fingers[who] = true
		_touch(who,PushButton.fake_tips[i][0])
	if count < _fingers.size():
		for i in range(count,_fingers.size()):
			release(-1-i)
			_pressed.erase(-1-i)
			_fingers.erase(-1-i)
	if _sitting and get_viewport().use_xr:
		_feet(_player.thumb.call(_player.left),_player.thumb.call(_player.right),dt)


func _select(index: int) -> void:
	selected = clampi(index,0,31)
	cabinet.select(selected)
	for source in [FOOT,KEY_SPACE]:
		if _owners.has(source):
			play(source,2,36+selected)
	_status()


func _feet(left: Vector2, right: Vector2, dt: float) -> void:
	var move := int(signf(left.x)) if absf(left.x) > .52 else 0
	if move and move != _pedal_step:
		_select(selected+move)
	if move != 0 or absf(left.x) < .28:
		_pedal_step = move
	if left.y > .47:
		play(FOOT,2,36+selected)
	elif left.y < .28:
		release(FOOT)
	if absf(right.y) > .18:
		set_expression(wind.expression + right.y * dt * .68)


func _vr_button(button: String) -> void:
	if not _sitting or _app.travel._blocked() or _app.opening.active:
		return
	if button == "by_button":
		_stand()
	elif button == "ax_button":
		_page(0)


func _turn_book(index: int) -> void:
	singing.stop()
	recital.change(self, -1 if index == 0 else 1)
	for tag in _tabs:
		tag.visible = recital.library.index == 0 and recital.library.current.pages.is_empty()


func _page(index: int) -> void:
	singing.stop()
	if index == 0:
		recital.toggle(self)
	else:
		recital.stop(self)


func _status() -> void:
	if not _hint:
		return
	_hint.visible = _local and (_sitting or _app.travel._hud.visible)
	if not _sitting:
		_hint.text = "O   Sit at the pipe organ"
		return
	var line := "Great   Z S X D C V G B H N J M ,     •     Swell   Q 2 W 3 E R 5 T 6 Y 7 U I"
	var base := "← →  C%d     [ ]  %s%d  Space     ↑ ↓  Swell %d%%     Right drag  Look     O  Stand" % [
			octave/12-1,NAMES[selected%12],selected/12+2,roundi(wind.expression*100.)]
	if _writing:
		base = "Press 1, 2, 3 or 4 on the console to store this registration"
	elif not wind.mains:
		base = "Church power off"
	elif not wind.blower:
		base = "Blower off   •   Press WIND to restart"
	elif (wind.stops & 0xfff) == 0:
		base = "All stops in   •   Pull a stop or press a numbered piston"
	if midi_open:
		base += "     MIDI  " + str(OS.get_connected_midi_inputs().size())
	_hint.text = (recital.hint() + "\n" if recital.available() else "") + line + "\n" + base


func _input(event: InputEvent) -> void:
	if not _app or _app.opening.active or _app.menu.visible or _app.travel._blocked():
		return
	if event is InputEventMIDI:
		if midi_open and _local:
			_midi(event)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_O:
		var p := to_local(_player.head.global_position)
		if _sitting:
			_stand()
		elif p.x > -11. and p.x < 2. and p.z > -2. and p.z < 18. and not _player.seated:
			sit()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if not _sitting:
		return
	if event is InputEventKey:
		if _key(event):
			get_viewport().set_input_as_handled()
	elif not get_viewport().use_xr and event is InputEventMouse:
		_mouse(event)
		get_viewport().set_input_as_handled()


func _key(event: InputEventKey) -> bool:
	var key: int = event.physical_keycode if event.physical_keycode else event.keycode
	if key >= KEY_F1 and key <= KEY_F12:
		return false
	if event.echo:
		return true
	if not event.pressed:
		release(key)
	elif GREAT.has(key):
		play(key,0,octave+GREAT.find(key))
	elif SWELL.has(key):
		play(key,1,octave+SWELL.find(key))
	else:
		match key:
			KEY_ENTER, KEY_KP_ENTER: _page(0)
			KEY_PAGEUP: _turn_book(0)
			KEY_PAGEDOWN: _turn_book(1)
			KEY_ESCAPE: _stand()
			KEY_LEFT, KEY_RIGHT:
				octave = clampi(octave + (12 if key == KEY_RIGHT else -12),36,84)
				_status()
			KEY_BRACKETLEFT, KEY_BRACKETRIGHT: _select(selected+(1 if key == KEY_BRACKETRIGHT else -1))
			KEY_SPACE: play(key,2,36+selected)
			KEY_UP, KEY_DOWN: set_expression(wind.expression+(.05 if key == KEY_UP else -.05))
			KEY_BACKSPACE: release_all()
			KEY_KP_0, KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4:
				piston(CANCEL if key == KEY_KP_0 else key-KEY_KP_0)
	return true


func _mouse(event: InputEventMouse) -> void:
	if event is InputEventMouseMotion and _look:
		_player.head.rotation.x = clampf(_player.head.rotation.x - event.relative.y*.003,-1.47,.36)
		_player.head.rotation.y -= event.relative.x*.003
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_look = event.pressed
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		_mouse_down = event.pressed
		if not _mouse_down:
			release(MOUSE)
	if _mouse_down:
		var camera := get_viewport().get_camera_3d()
		_ray(camera.project_ray_origin(event.position),camera.project_ray_normal(event.position),
				event is InputEventMouseButton)


func _on_page(page: Node3D, half: Vector2, origin: Vector3, ray: Vector3) -> bool:
	var point: Variant = Plane(page.global_basis.z,page.global_position).intersects_ray(origin,ray)
	if point == null:
		return false
	var p := page.to_local(point)
	return absf(p.x) <= half.x and absf(p.y) <= half.y


func _ray(origin: Vector3, ray: Vector3, first: bool) -> void:
	if first:
		for i in cabinet.pages.size():
			if _on_page(cabinet.pages[i],Vector2(.095,.095),origin,ray):
				var page := cabinet.pages[i]
				var point: Vector3 = Plane(page.global_basis.z,page.global_position).intersects_ray(origin,ray)
				var p := page.to_local(point)
				if recital.library.tunes.size() > 1 and p.y < -.054 and (p.x < -.029 if i == 0 else p.x > .029):
					_turn_book(i)
				else:
					_page(i)
				_mouse_down = false
				return
		if sheet and _on_page(sheet,Vector2(SHEET.x,SHEET.y)*.5,origin,ray):
			_hymn()
			_mouse_down = false
			return
		for parts: Array in [cabinet.knobs,cabinet.pistons]:
			for i in parts.size():
				var node: Node3D = parts[i]
				var hit: Variant = Plane(node.global_basis.z,node.global_position).intersects_ray(origin,ray)
				if hit != null and node.global_position.distance_to(hit) < (.035 if parts == cabinet.knobs else .025):
					if parts == cabinet.knobs:
						toggle(i)
					else:
						piston(i)
					_mouse_down = false
					return
	for i in [1,0]:
		var m := manuals[i]
		for high in [true,false]:
			var y := m._frame.origin.y + (Manual.BLACK_HIGH if high else 0.)
			var p: Variant = Plane(Vector3.UP,y).intersects_ray(origin,ray)
			if p == null:
				continue
			var index := int(m.contact(m._frame.affine_inverse()*p).x)
			if index >= 0 and (index >= m.white_count) == high:
				play(MOUSE,i,m.midi[index])
				return
	release(MOUSE)
	var shoe := cabinet.shoe
	var foot: Variant = Plane(shoe.global_basis.z,shoe.global_position).intersects_ray(origin,ray)
	if foot != null:
		var local := shoe.to_local(foot)
		if absf(local.x) < .075 and absf(local.y) < .126:
			set_expression(.5+local.y*4.)
			return
	for y in [.174,.122]:
		var p: Variant = Plane(Vector3.UP,global_position.y+y).intersects_ray(origin,ray)
		if p != null:
			var index := cabinet.foot_at(to_local(p))
			if index >= 0:
				play(MOUSE,2,36+index)
				return


func _close_midi() -> void:
	if _midi_owned:
		OS.close_midi_inputs()
	_midi_owned = false
	midi_open = false
	release_all(true)
	cabinet.push(MIDI,false)
	_status()


func _midi(event: InputEventMIDI) -> void:
	if event.channel > 2:
		return
	var source := Vector3i(event.device,event.channel,event.pitch)
	match event.message:
		MIDI_MESSAGE_NOTE_ON, MIDI_MESSAGE_NOTE_OFF:
			if event.message == MIDI_MESSAGE_NOTE_ON and event.velocity > 0:
				play(source,event.channel,event.pitch)
			else:
				release(source)
		MIDI_MESSAGE_CONTROL_CHANGE:
			match event.controller_number:
				11: set_expression(event.controller_value/127.)
				120,123: release_all(true)
		MIDI_MESSAGE_PROGRAM_CHANGE:
			if event.instrument < 4:
				piston(event.instrument+1)


func _suspend() -> void:
	if not _suspended:
		_suspended = true
		if _hint:
			_hint.hide()
		recital.silence(self,true)
		singing.stop()
		release_all(true)


func _notification(what: int) -> void:
	if (_local or recital.active) and what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_PAUSED]:
		_suspend()


func _exit_tree() -> void:
	if _midi_owned:
		OS.close_midi_inputs()
