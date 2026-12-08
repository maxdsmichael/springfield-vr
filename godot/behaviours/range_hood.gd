# Behaviour "range_hood": the kitchen range hood over the stove, with an under-hood work lamp button
# and a two-state exhaust fan button that hums and pulls rising stove smoke & steam up into the hood.
extends Node3D

var app: Node
var prop: Node3D
var light_btn: PushButton
var fan_btn: PushButton
var light_on := false
var fan_on := false
var _lamp_panel: MeshInstance3D
var _lamp_mat: StandardMaterial3D
var _fan_audio: AudioStreamPlayer3D


func setup(p: Node3D, main: Node) -> void:
	app = main
	prop = p
	var lb := prop.find_child("moving hood light button", true, false)
	var fb := prop.find_child("moving hood fan button", true, false)
	if lb:
		light_btn = PushButton.on(lb)
		light_btn.pressed.connect(func(_h): toggle_light())
	if fb:
		fan_btn = PushButton.on(fb)
		fan_btn.pressed.connect(func(_h): toggle_fan())

	_lamp_panel = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.46, 0.012, 0.22)
	_lamp_panel.mesh = bm
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = Color(0.75, 0.74, 0.70)
	_lamp_panel.material_override = _lamp_mat
	prop.add_child(_lamp_panel)
	_lamp_panel.position = Vector3(0.0, 0.008, 0.05)

	_fan_audio = AudioStreamPlayer3D.new()
	_fan_audio.stream = Sounds.stream("hood_fan")
	_fan_audio.volume_db = -12.0
	_fan_audio.unit_size = 1.3
	_fan_audio.max_distance = 8.0
	add_child(_fan_audio)
	_fan_audio.global_position = _lamp_panel.global_position
	_fan_audio.finished.connect(func(): if fan_on: _fan_audio.play())


func toggle_light() -> void:
	light_on = not light_on
	if light_btn:
		light_btn.stays = light_on
	Sounds.play("knob_click", _lamp_panel.global_position)
	_lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if light_on else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_lamp_mat.albedo_color = Color(1.0, 0.95, 0.72) if light_on else Color(0.75, 0.74, 0.70)
	app.house.set_glow(get_meta("room", null), "range_hood", Color(0.14, 0.12, 0.06) if light_on else Color.BLACK)


func toggle_fan() -> void:
	fan_on = not fan_on
	if fan_btn:
		fan_btn.stays = fan_on
	Sounds.play("knob_click", _lamp_panel.global_position)
	if fan_on:
		Fire.hood_suction_at = _lamp_panel.global_position - Vector3(0, 0.04, 0)
		if _fan_audio.stream != null:
			_fan_audio.play()
	else:
		if Fire.hood_suction_at.distance_to(_lamp_panel.global_position) < 0.25:
			Fire.hood_suction_at = Vector3.INF
		_fan_audio.stop()


func tidy() -> void:
	if light_on:
		toggle_light()
	if fan_on:
		toggle_fan()
