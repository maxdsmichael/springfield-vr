# The three keys of the machine in the plant's lunch corner. works.gd draws them. A key clicks and lights up, a motor
# turns, and then the light goes out. It keeps its goods: this one has always done that.
#
# With the owner's own episodes, somebody then has trouble with the machine, heard from its flap. A press while they
# talk ends that. The next one brings the next moment. After the last, the machine is left alone for a while.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const EYE := preload("res://town/fronts/swing.gd").EYE
const NEAR := 4.0                     # metres: with your head further away than this the keys sleep
const TRAVEL := .009                  # metres: a pressed key still covers the plain box that the room has behind it
const WORKS := 2.6                    # seconds from the key until the motor has run down: as long as its recording...
const AFTER := 3.0                    # ...and to the voice
const REST := 120.0
const INSIDE := Vector3(0, .8, .5)    # z points out of the machine, whose front is at .82
const FLAP := Vector3(0, .55, .9)

var voice: ShowVoice
var buttons: Array[PushButton] = []
var lit := -1                         # which key is lit, or -1
var _powered := true
var _block: String
var _glow := StandardMaterial3D.new()
var _works := Timer.new()
var _motor := AudioStreamPlayer3D.new()   # its own, so that a power cut can stop it


func setup(app: Node, keys: Array[MeshInstance3D]) -> void:
	_glow.vertex_color_use_as_albedo = true
	_glow.vertex_color_is_srgb = true
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var panel := Node3D.new()
	panel.process_mode = PROCESS_MODE_DISABLED
	add_child(panel)
	for i in keys.size():
		panel.add_child(keys[i])
		var button := PushButton.new()
		keys[i].add_child(button)
		button.build(Vector3.FORWARD, TRAVEL)
		button.pressed.connect(_press.bind(i))
		buttons.append(button)
	var near := Area3D.new()
	near.collision_layer = 0
	near.collision_mask = EYE
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = NEAR
	near.add_child(shape)
	near.position = keys[0].position
	near.area_entered.connect(func(_eye: Area3D): panel.process_mode = PROCESS_MODE_INHERIT)
	near.area_exited.connect(func(_eye: Area3D): panel.process_mode = PROCESS_MODE_DISABLED)
	add_child(near)
	_works.one_shot = true
	_works.timeout.connect(_light.bind(-1))
	add_child(_works)
	_motor.stream = Sounds.stream("vending_works")
	_motor.unit_size = Sounds.REACH
	_motor.volume_db = -9.0
	_motor.position = INSIDE
	add_child(_motor)
	voice = ShowVoice.on(self, "plant/vending", FLAP)
	voice.rest = REST
	app.house.tidying.connect(_tidy)
	_block = app.lots[app.index.plant].block
	app.grid.power_changed.connect(_power)
	_power(_block, app.grid.has_power(app.index.plant))


func _press(_hand: XRController3D, key: int) -> void:
	Sounds.play("vending_key", buttons[key].part.global_position, -14.0)
	if not _powered:
		return
	if voice.talking() and voice.player.playing:   # this press was to end it
		voice.stop()
		return
	_light(key)
	if not _works.is_stopped():   # it turns already, for the key before
		return
	_works.start(WORKS)
	_motor.play()
	voice.say(AFTER)


func _light(key: int) -> void:
	lit = key
	for i in buttons.size():
		(buttons[i].part as MeshInstance3D).material_override = _glow if i == key else null


func _power(block: String, on: bool) -> void:
	if block != _block:
		return
	_powered = on
	voice.powered = on
	if not on:
		_halt()


func _halt() -> void:
	_works.stop()
	_motor.stop()
	_light(-1)


func _tidy() -> void:
	voice.tidy()
	_halt()
