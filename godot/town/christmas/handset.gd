extends Node3D
## One live screen, in hand, on the desktop or clipped to the sedan's
## original left vent. Only the clip moves with the empty car.

signal action(id: String)
signal changed

const Screen := preload("res://town/christmas/phone/screen.gd")
const Solids := preload("res://town/exteriors/solids.gd")
const PIXELS := Vector2(400, 720)
const FACE := Vector2(.105, .189)
const RUBBER := Color("211c2d")
const PLASTIC := Color("464055")
const STEEL := Color("bdbccd")
const GOLD := Color("ffbf43")
const CHERRY := Color("bd3142")

var open := false
var desktop_box := Rect2()
var case_body := Node3D.new()
var mount := Node3D.new()
var screen := Screen.new()
var _app: Node
var _view := SubViewport.new()
var _glass := MeshInstance3D.new()
var _flat := Control.new()
var _hud_was_visible := false
var _old_mouse := Input.MOUSE_MODE_VISIBLE
var _left: XRController3D
var _finger: XRController3D
var _pressed := false
var _home_down := false
var _lift: Tween
var _reaction: Tween
var _jump := 0.
var _voice: Node
var _previous := Vector2.INF
var _xr := false
var _paint := StandardMaterial3D.new()


var _in_car := false
var _mounted := false


func setup(app: Node, sedan: Node3D) -> void:
	_app = app
	_xr = get_viewport().use_xr
	_view.size = Vector2i(PIXELS)
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_view.handle_input_locally = true
	add_child(_view)
	if "--run-shot-script" not in OS.get_cmdline_user_args():
		screen.units.setup("user://springbell.cfg")
	screen.size = PIXELS
	_view.add_child(screen)
	screen.changed.connect(func(): _view.render_target_update_mode = SubViewport.UPDATE_ONCE)
	screen.tax_reaction.connect(_refund)
	var voice := preload("res://lib/show_voice.gd")
	var group := preload("res://town/christmas/broadcast.gd").REACTION
	if "--run-shot-script" not in OS.get_cmdline_user_args() and voice.find(group).has(1):
		_voice = voice.on(app.head, group, Vector3(0, -.12, -.15))
	screen.action.connect(func(id: String): action.emit(id))
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_build_case()
	_clip(sedan.prop)
	app.player.placed.connect(func() -> void:
		if _in_car != sedan.driven:
			_in_car = sedan.driven
			_ignition(_in_car))
	app.menu.visibility_changed.connect(_menu)
	if _xr:
		for hand: XRController3D in app.hands:
			hand.button_pressed.connect(_button.bind(hand))
	else:
		_desktop()
	set_process(false)


func _build_case() -> void:
	case_body.name = "Cellphone"
	case_body.hide()
	add_child(case_body)
	var b := Solids.new()
	b.raise(Solids.plate(Vector2(.118,.225), .016, 6), Vector2(-.046,.046), [
		RUBBER, Vector2(1.,-.010), Vector2(.095,-.010), CHERRY, Vector2(0,-.005),
		Vector2(0,.005), GOLD, Vector2(.026,.008), RUBBER, Vector2(.05,.009), Vector2(1.,.009)])
	b.box(Vector3(0,.101,.0092), Vector3(.032,.003,.001), PLASTIC)
	b.ball(Vector3(.024,.101,.0095), Vector3(.0025,.0025,.001), STEEL)
	b.box(Vector3(-.059,.04,0), Vector3(.003,.027,.006), GOLD)
	b.box(Vector3(.059,.028,0), Vector3(.003,.016,.006), CHERRY)
	b.hoop(Vector3(0,-.102,.009), Vector3.BACK, .005, .0009, STEEL, 18)
	b.bake(case_body, "Rubber bumper and speaker", _paint, 0, false)
	var slab := QuadMesh.new()
	slab.size = FACE
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_texture = _view.get_texture()
	light.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	slab.material = light
	_glass.mesh = slab
	_glass.name = "Screen"
	_glass.position.z = .0097
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glass.set_meta("no_ink", true)
	case_body.add_child(_glass)


func _clip(sprung: Node3D) -> void:
	# The four slats, steering wheel and radio stay where the coachbuilder put them.
	var bracket := Node3D.new()
	bracket.name = "Vent clip"
	sprung.add_child(bracket)
	bracket.position = Vector3(-.685, .834, -.505)
	var b := Solids.new()
	for x: float in [-.024,.024]:
		for y: float in [.002,.011]:
			b.box(Vector3(x,y,.014), Vector3(.014,.004,.027), RUBBER)
		b.box(Vector3(x,.0065,.027), Vector3(.016,.014,.008), PLASTIC)
	b.box(Vector3(0,.006,.034), Vector3(.068,.022,.012), PLASTIC)
	var joint := Vector3(-.025,.129,.081)
	b.strut(Vector3(0,.006,.037), joint, .009, STEEL, 10)
	b.ball(joint, Vector3.ONE * .016, RUBBER)
	b.bake(bracket,"Spring arms and swivel",_paint,8.,false)
	mount.name = "Phone cradle"
	bracket.add_child(mount)
	mount.basis = Basis(Vector3.UP, .48) * Basis(Vector3.RIGHT,-.34)
	mount.position = joint + mount.basis.z * .030
	var jaws := Solids.new()
	jaws.edge = .002
	jaws.box(Vector3(0,-.032,-.017), Vector3(.082,.134,.013), PLASTIC)
	jaws.box(Vector3(0,-.024,-.019), Vector3(.130,.025,.012), STEEL)
	for s: float in [-1., 1.]:
		jaws.box(Vector3(.063*s,-.024,-.004), Vector3(.012,.044,.032), RUBBER)
		jaws.box(Vector3(.064*s,-.024,.010), Vector3(.007,.031,.006), PLASTIC)
		jaws.box(Vector3(.025*s,-.107,-.016), Vector3(.014,.027,.009), PLASTIC)
		jaws.box(Vector3(.025*s,-.116,0), Vector3(.014,.008,.036), RUBBER)
	jaws.bake(mount,"Rubber jaws",_paint,8.,false)


# Keep the case hardware outside the tap viewport. The centre button
# below the glass and the little speaker line up with the handheld model.
func _trim(at: Rect2, colour: Color, radius: int) -> void:
	var detail := Panel.new()
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_theme_stylebox_override("panel",Menu._box(colour,0,radius,0,Vector2.ZERO))
	detail.position = at.position
	detail.size = at.size
	_flat.add_child(detail)


func _desktop() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 16
	add_child(layer)
	layer.add_child(_flat)
	_flat.hide()
	_trim(Rect2(-17,-33,446,817),Color("2a183c57"),43)
	_trim(Rect2(-21,-45,442,811),RUBBER,42)
	_trim(Rect2(-26,127,9,80),RUBBER,4)
	_trim(Rect2(-24,130,5,72),GOLD,3)
	_trim(Rect2(417,151,9,56),RUBBER,4)
	_trim(Rect2(419,154,5,48),CHERRY,3)
	_trim(Rect2(-18,-42,436,804),CHERRY,39)
	_trim(Rect2(-18,-42,436,795),GOLD,39)
	_trim(Rect2(-14,-38,428,796),RUBBER,36)
	_trim(Rect2(-3,-3,406,726),Color("100e16"),5)
	_trim(Rect2(151,-27,98,12),Color("534d64"),6)
	_trim(Rect2(153,-26,94,9),Color("100e16"),5)
	for i in 15:
		_trim(Rect2(158+i*6,-24,2,5),PLASTIC,1)
	_trim(Rect2(267,-28,13,13),Color("0d0c16"),7)
	_trim(Rect2(269,-26,9,9),Color("354773"),5)
	_trim(Rect2(270,-25,4,4),Color("A0D6EA"),2)
	_trim(Rect2(184,723,32,32),STEEL,16)
	_trim(Rect2(186,725,28,28),Color("100e16"),14)
	_trim(Rect2(189,728,22,22),PLASTIC,11)
	_trim(Rect2(195,734,10,10),STEEL,3)
	_trim(Rect2(196.5,735.5,7,7),PLASTIC,2)
	var display := TextureRect.new()
	display.texture = _view.get_texture()
	display.size = PIXELS
	_flat.add_child(display)
	get_viewport().size_changed.connect(_fit)
	_fit()


# The phone bobs, never the tracked hand or the camera.
func _refund() -> void:
	if not open or _in_car:
		return
	if _voice:
		_voice.say(0., 1)
	if "--run-shot-script" in OS.get_cmdline_user_args():
		print("REFUND ", Engine.get_process_frames())
	if _app.settings.gentle:
		return
	_settle()
	_reaction = create_tween().set_trans(Tween.TRANS_SINE)
	_reaction.tween_method(_nudge,0.,1.,.095)
	_reaction.tween_method(_nudge,1.,-.16,.18)
	_reaction.tween_method(_nudge,-.16,0.,.17)


func _nudge(amount: float) -> void:
	_jump = amount
	if not _xr:
		_flat.position = desktop_box.position - Vector2(0,14.*_flat.scale.y*amount)


func _settle() -> void:
	if _reaction:
		_reaction.kill()
		_reaction = null
		_nudge(0.)


func _fit() -> void:
	_settle()
	if _lift:
		_lift.kill()
	var size := get_viewport().get_visible_rect().size
	var scale_by := minf((size.y - 28) / 814., (size.x - 32) / 442.)
	_flat.scale = Vector2.ONE * clampf(scale_by, .1, 1.5)
	_flat.position = ((size - PIXELS * _flat.scale) * Vector2(.83,.5)).round()
	desktop_box = Rect2(_flat.position, PIXELS * _flat.scale)


func _ignition(active: bool) -> void:
	var docked := case_body.visible and not open
	if open:
		pocket()
	else:
		changed.emit()
	if docked != case_body.visible:
		Sounds.play("phone_seat" if active else "phone_lift", mount.global_position, -17.)


func dock(active: bool) -> void:
	if open:
		return
	if _mounted and not active:
		_cancel_touch()
	_mounted = active
	set_process(_mounted and _xr)
	case_body.visible = active
	if active:
		if case_body.get_parent() != mount:
			case_body.reparent(mount, false)
		case_body.transform = Transform3D.IDENTITY


func _button(key: String, hand: XRController3D) -> void:
	if key == "primary_click":
		toggle(hand)


func _menu() -> void:
	if _app.menu.visible:
		_cancel_touch()
		pocket()


func toggle(hand: XRController3D = null) -> void:
	if open:
		pocket()
		return
	if _app.get_meta("town_driving", false) or _app.menu.visible or _app.seasons.is_open() or _app.opening.active \
			or _app.organ.at_bench() or _app.player._changing or not _app.grabber.holding.is_empty():
		return
	_app.travel._cancel()
	open = true
	screen.awake = true
	if _xr:
		_left = hand if hand else _app.player.left
		_finger = _app.player.right if _left == _app.player.left else _app.player.left
		_app.grabber.resting.assign(_app.hands)
		Hands.set_pose(_left,self,"Pinch Large")
		Hands.set_pose(_finger,self,"Sign 1")
		if case_body.get_parent() != self:
			case_body.reparent(self, false)
		case_body.show()
		_place()
		set_process(true)
	else:
		_old_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_hud_was_visible = _app.travel._hud.visible
		_app.travel._hud.hide()
		_flat.show()
		if _lift:
			_lift.kill()
		_lift = create_tween()
		_lift.tween_property(_flat,"position",desktop_box.position,.25).from(desktop_box.position+Vector2(0,94)*_flat.scale).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	changed.emit()


func pocket() -> void:
	if not open:
		return
	open = false
	screen.sleep_phone()
	_settle()
	_home_down = false
	set_process(false)
	_cancel_touch()
	if _xr:
		Hands.clear_pose(_left, self)
		Hands.clear_pose(_finger, self)
		if not _app.menu.visible and not _app.get_meta("town_driving", false):
			_app.grabber.resting.clear()
		case_body.hide()
	else:
		_flat.hide()
		_app.travel._hud.visible = _hud_was_visible
		Input.mouse_mode = _old_mouse
	changed.emit()


func _move(pt: Vector2) -> void:
	if pt == _previous:
		return
	var motion := InputEventMouseMotion.new()
	motion.position = pt
	motion.global_position = pt
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if _pressed else 0
	_previous = pt
	_view.push_input(motion, true)


func _mouse(pt: Vector2, down: bool) -> void:
	_pressed = down
	var event := InputEventMouseButton.new()
	event.position = pt
	event.global_position = pt
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	_view.push_input(event, true)


func _input(event: InputEvent) -> void:
	if _xr:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P:
		toggle()
		if open or not _app.organ.at_bench():
			get_viewport().set_input_as_handled()
		return
	if not open:
		if _mounted and event is InputEventMouse and not _app.menu.visible and not _app.opening.active:
			_mounted_mouse(event)
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey:
		if event.pressed and event.keycode == KEY_ESCAPE:
			pocket()
		return
	if event is InputEventPanGesture or (event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]):
		var scroll := event.duplicate()
		scroll.position = (event.position - _flat.position) / _flat.scale
		_view.push_input(scroll,true)
		return
	if event is InputEventMouse:
		var pt: Vector2 = (event.position - _flat.position) / _flat.scale
		_move(pt)
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and pt.distance_to(Vector2(200,739)) < 19.:
				screen.go_home()
			elif event.pressed and not Rect2(Vector2.ZERO,PIXELS).has_point(pt):
				pocket()
			else:
				_mouse(pt,event.pressed)


func _cancel_touch() -> void:
	_move(Vector2(-10,-10))
	if _pressed:
		_mouse(_previous, false)


func _mounted_mouse(event: InputEventMouse) -> void:
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not _pressed and event is InputEventMouseMotion:
		return
	# A click outside the glass belongs to the wheel or dashboard.
	var head: Camera3D = _app.head
	var at := event.position
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		at = get_viewport().get_visible_rect().get_center()
	var start := _glass.to_local(head.project_ray_origin(at))
	var ray := _glass.global_basis.inverse() * head.project_ray_normal(at)
	var pt := Vector2(-10,-10)
	if start.z > 0. and ray.z < -.001:
		var local := start - ray * (start.z / ray.z)
		pt = (Vector2(local.x,-local.y) / FACE + Vector2(.5,.5)) * PIXELS
	if not _pressed and (not event is InputEventMouseButton or not event.pressed or not Rect2(Vector2.ZERO,PIXELS).has_point(pt)):
		return
	get_viewport().set_input_as_handled()
	_move(pt)
	if event is InputEventMouseButton:
		_mouse(pt, event.pressed)


func _place() -> void:
	# Follow the stopped hand. Angle the screen toward the reader, with its
	# lower side resting against the thumb. The opposite index does the tapping.
	var hand: Node3D = Hands.collision_hand(_left)
	var anchor: Vector3 = (hand if hand else _left).global_transform * Hands.GRIP
	var toward := anchor.direction_to(_app.head.global_position)
	if absf(toward.y) > .98 or toward.is_zero_approx():
		toward = _app.head.global_basis.z
	var pose := Basis.looking_at(-toward, Vector3.UP)
	var x := .046 if _left == _app.player.left else -.046
	case_body.global_transform = Transform3D(pose, anchor + pose * Vector3(x,.062+.009*_jump,.019))


func _process(_dt: float) -> void:
	if _app.menu.visible or _app.opening.active or (not _mounted and _app.get_meta("town_driving", false)):
		_cancel_touch()
		pocket()
		return
	if _mounted:
		# Either free fingertip may touch the vent mount. Keep the same
		# finger until release. Do not take a pose away from the wheel.
		if not _pressed:
			_finger = null
			for hand: XRController3D in _app.hands:
				if hand in _app.grabber.holding:
					continue
				var point := _glass.to_local(Hands.seen_bone(hand, "Index_Tip"))
				if point.z >= -.014 and point.z <= .005 and absf(point.x) < FACE.x*.5 and absf(point.y) < FACE.y*.5:
					_finger = hand
					break
		if not _finger or _finger in _app.grabber.holding:
			_cancel_touch()
			return
	else:
		_place()
	var touch := _glass.to_local(Hands.seen_bone(_finger, "Index_Tip"))
	var uv := Vector2(touch.x, -touch.y) / FACE + Vector2(.5,.5)
	if not _mounted and not _pressed and Vector2(touch.x,touch.y+.102).length() < .008 and touch.z>=-.014 and touch.z<=.005:
		if not _home_down:
			_home_down = true
			Haptics.tap(_finger)
			screen.go_home()
		return
	_home_down = false
	var over := Rect2(Vector2.ZERO,Vector2.ONE).has_point(uv)
	_move(uv * PIXELS if over and touch.z < .055 else Vector2(-10,-10))
	if _pressed:
		if not over or touch.z > .018 or touch.z < -.05:
			_mouse(_previous,false)
	elif over and touch.z >= -.014 and touch.z <= .005:
		Haptics.tap(_finger)
		_mouse(_previous,true)
