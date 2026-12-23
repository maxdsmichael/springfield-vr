# Behaviour "blender": Marge's countertop kitchen blender.
#
# Operable two ways in VR:
#   - On the counter: press the front PULSE or BLEND buttons ("moving blender button") with a fingertip.
#   - Held in one hand: pull the index trigger to pulse, or tap the top thumb button to toggle continuous
#     blending one-handed!
# Spins a vibrant cel smoothie vortex inside the pitcher with "blender_run" motor roar and VCM vibration.
extends Node3D

const RUN_TIMEOUT := 8.0

var app: Node
var prop: MeshInstance3D
var carried: Carried
var run_button: PushButton
var running := false
var runs := 0

var _vortex: Node3D
var _motor_sound: AudioStreamPlayer3D
var _time_left := 0.0
var _thumb_was := false
var _pulse_held := false
var _need_release := false
var _buzz_cd := 0.0


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	carried = prop.get_meta("carried", null)

	_build_button_and_vortex()

	_motor_sound = AudioStreamPlayer3D.new()
	_motor_sound.stream = Sounds.looping("blender_run")
	_motor_sound.unit_size = 1.5
	prop.add_child(_motor_sound)

	if carried:
		carried.taken.connect(func(hand: XRController3D):
			_thumb_was = app.grabber.pressing_thumb(hand)
			set_physics_process(true))
		carried.released.connect(func(_hand: XRController3D):
			_need_release = false
			if _pulse_held:
				_pulse_held = false
				_set_running(false)
			if not running:
				set_physics_process(false))
	set_physics_process(false)


func _build_button_and_vortex() -> void:
	var btn := MeshInstance3D.new()
	btn.name = "moving blender button"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.036, 0.022, 0.014)
	btn.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("#D9443F")
	btn.material_override = bmat
	# On the front of the base's lower band, its back sunk a few millimetres in: the band's face is 5.0 to
	# 5.5 cm out from the middle (measured on the built mesh). At 8.4 cm it floated beside the base.
	btn.position = Vector3(0.0, 0.060, 0.054)
	prop.add_child(btn)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/cooking.gd").blender_button(btn, bmat.albedo_color)
	else:
		app.house.box_lines(btn, AABB(-bm.size * 0.5, bm.size))

	run_button = PushButton.new()
	btn.add_child(run_button)
	run_button.build(Vector3.FORWARD, 0.006)
	run_button.pressed.connect(func(hand):
		toggle(hand))

	_vortex = Node3D.new()
	_vortex.name = "smoothie vortex"
	_vortex.position = Vector3(0.0, 0.205, 0.0)
	_vortex.visible = false
	prop.add_child(_vortex)

	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.052
	cm.bottom_radius = 0.028
	cm.height = 0.115
	cm.radial_segments = 10
	cone.mesh = cm
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color("#F06A8A")
	cone.material_override = smat
	_vortex.add_child(cone)

	var foam_mat := StandardMaterial3D.new()
	foam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam_mat.albedo_color = Color("#FFF6F8")
	if Settings.pc_detail:
		load("res://lib/pc_shapes/cooking.gd").drink(cone, smat.albedo_color, foam_mat.albedo_color)
		return
	for i in 3:
		var rib := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.098, 0.012, 0.014)
		rib.mesh = rm
		rib.material_override = foam_mat
		rib.position = Vector3(0.0, -0.03 + float(i) * 0.03, 0.0)
		rib.rotation.y = float(i) * 1.05
		_vortex.add_child(rib)


func toggle(hand: Node = null) -> void:
	_pulse_held = false
	_set_running(not running, hand)


func supply_changed(powered: bool) -> void:
	if not powered:
		_need_release = _pulse_held
		_pulse_held = false
		_set_running(false)
		set_physics_process(carried != null and carried.holder != null)


func _set_running(on_now: bool, hand: Node = null) -> void:
	if on_now and not app.house.appliances_on:
		return
	if running == on_now:
		return
	running = on_now
	if running:
		runs += 1
		_time_left = RUN_TIMEOUT
	if _vortex:
		_vortex.visible = running
	if _motor_sound:
		if running and not _motor_sound.playing:
			_motor_sound.play()
		elif not running and _motor_sound.playing:
			_motor_sound.stop()
	if hand is XRController3D:
		Haptics.tap(hand, 0.52)
	if running:
		set_physics_process(true)


func _physics_process(dt: float) -> void:
	var holder := carried.holder if carried else null
	if holder != null:
		var thumb_now: bool = app.grabber.pressing_thumb(holder)
		if thumb_now and not _thumb_was:
			toggle(holder)
		_thumb_was = thumb_now

		var trig_now: bool = app.grabber.pulling_trigger(holder)
		if not trig_now:
			_need_release = false
		elif not app.house.appliances_on:
			_need_release = true
		if trig_now and not _need_release and not running:
			_pulse_held = true
			_set_running(true, holder)
		elif not trig_now and _pulse_held:
			_pulse_held = false
			_set_running(false, holder)

	if running:
		_vortex.rotate_y(28.0 * dt)
		if not _pulse_held:
			_time_left -= dt
			if _time_left <= 0.0:
				_set_running(false)
				return
		if holder != null:
			_buzz_cd -= dt
			if _buzz_cd <= 0.0:
				_buzz_cd = 0.044
				Haptics.pulse(holder, 0.42, 0.036, 172.0)
	elif holder == null:
		set_physics_process(false)


func tidy() -> void:
	_need_release = false
	_pulse_held = false
	_set_running(false)
	set_physics_process(false)
