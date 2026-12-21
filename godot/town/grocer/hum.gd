# The coolers, the vending machines and the frozen drink machine hum while the
# store has power and somebody is inside. Outside, no loop plays at all.
extends Area3D

const EYE := preload("res://town/fronts/swing.gd").EYE
# Loop, room place (east, north, up), level in dB, seconds into the loop.
const PLACES := [
	["cooler_hum", Vector3(.6, 5.3, 1.1), -17.0, 0.0],
	["cooler_hum", Vector3(6.9, 8.9, 1.1), -17.0, 13.0],
	["cooler_hum", Vector3(13.4, 7.0, 1.1), -19.0, 21.0],
	["vending_hum", Vector3(13.4, 3.7, .7), -19.0, 0.0],
	["slush_motor", Vector3(9.2, 5.85, 1.2), -17.0, 0.0],
]
var _grid: Node
var _site: int
var _block: String
var _inside := false
var _voices: Array[AudioStreamPlayer3D] = []


func setup(app: Node, site: Dictionary, origin: Vector3) -> void:
	_grid = app.grid
	_site = app.index.kwik
	_block = site.block
	global_position = origin
	collision_layer = 0
	collision_mask = EYE
	monitorable = false
	var shape := CollisionShape3D.new()
	var room := BoxShape3D.new()
	room.size = Vector3(14, 3.5, 12.5)
	shape.shape = room
	shape.position = Vector3(7, 1.75, -4.75)  # and a step outside the doors
	add_child(shape)
	for place: Array in PLACES:
		var voice := AudioStreamPlayer3D.new()
		voice.stream = Sounds.looping(place[0])
		voice.volume_db = place[2]
		voice.unit_size = 1.6
		voice.max_distance = 9.0
		add_child(voice)
		voice.position = Vector3(place[1].x, place[1].z, -place[1].y)
		_voices.append(voice)
	area_entered.connect(_step.bind(true))
	area_exited.connect(_step.bind(false))
	_grid.power_changed.connect(_power)


func _step(_eye: Area3D, inside: bool) -> void:
	_inside = inside
	_run()


func _power(block: String, _on: bool) -> void:
	if block == _block:
		_run()


func _run() -> void:
	var on: bool = _inside and _grid.has_power(_site)
	for i in _voices.size():
		if on and not _voices[i].playing:
			_voices[i].play(PLACES[i][3])
		elif not on:
			_voices[i].stop()
