# Ordinary flat windows lift. Projecting bays use hinged side lights.
extends Holdable

signal opening_changed

const Trim := preload("res://lib/car_trim.gd")
const RAIL_HEIGHT := .060

var room: String
var rise := 0.0
var travel := 0.0
var panes: Array[MeshInstance3D] = []
var _shapes: Array[CollisionShape3D] = []
var _sill := 0.0
var _lift := 0.0
var _first := 0.0
var _wet: MeshInstance3D
var _size := 0.0
var _walls: SoundWalls
var _yard := ""
var _step := 0
var _sound := false


func build(surface: MeshInstance3D, owner_room: String, walls: SoundWalls) -> void:
	room = owner_room
	_walls = walls
	var size: Vector2 = surface.mesh.size
	_size = size.y
	_sill = surface.global_position.y - size.y * .5
	travel = size.y * .46
	# The glass, weather and collider all start at sill + rise. Seat that
	# whole edge in the wood, including the corners seen from the yard.
	var trim := Trim.new()
	trim.bar(Vector3.ZERO, Vector3(size.x, RAIL_HEIGHT, .044), Color("#743F35"))
	trim.bar(Vector3(0,.009,0), Vector3(size.x, .032, .047), Color("#F5D49E"))
	trim.bar(Vector3(0,0,-.044), Vector3(.17,.036,.044), Color("#663D35"))
	trim.bar(Vector3(0,.01,-.052), Vector3(.155,.022,.045), Color("#EBAC48"))
	part = trim.finish(surface.get_parent(), "sash lift")
	if Settings.pc_detail:
		load("res://lib/pc_shapes/housefittings.gd").sash(part, size.x)
	part.set_meta("no_ink", true)
	part.set_meta("window_pane", true)
	part.global_transform = surface.global_transform
	part.global_position.y = _sill + RAIL_HEIGHT * .5
	part.add_child(self)
	# The bottom rail is close to the kitchen taps. Let the Grabber
	# choose the nearer part when a hand can reach both.
	within = .082
	add_light(surface)
	taken.connect(_take)
	released.connect(_let_go)
	set_physics_process(false)


func add_light(surface: MeshInstance3D) -> void:
	panes.append(surface)
	for child in surface.get_parent().get_children():
		if child is StaticBody3D and child.get_meta("surface", "") == "glass":
			_shapes.append(child.get_child(0))
			child.set_meta("sash", self)


func weather_pane(pane: MeshInstance3D, yard: String) -> void:
	_wet = pane
	_yard = yard


func _take(hand: XRController3D) -> void:
	_lift = hand.global_position.y - rise
	_first = rise
	_sound = false
	set_physics_process(true)


func _let_go(_hand: XRController3D) -> void:
	set_physics_process(false)


func _physics_process(dt: float) -> void:
	if not holder:
		set_physics_process(false)
		return
	var target := clampf(holder.global_position.y - _lift, 0, travel)
	set_rise(move_toward(rise, target, dt * 1.9))
	if not _sound and absf(rise - _first) > .015:
		_sound = true
		Sounds.play("slide_knock", part.global_position, -14, .87)


func set_rise(value: float) -> void:
	var height := clampf(value, 0, travel)
	if is_equal_approx(rise, height):
		return
	var was_open := rise > .02
	rise = height
	part.global_position.y = _sill + rise + RAIL_HEIGHT * .5
	for surface in panes:
		(surface.material_override as ShaderMaterial).set_shader_parameter("lift", rise)
	for collider in _shapes:
		(collider.shape as BoxShape3D).size.y = _size - rise
		collider.position.y = rise * .5
	if _wet:
		_wet.scale.y = (_size - rise) / _size
		_wet.global_position.y = _sill + (_size + rise) * .5
	var step := roundi(8 * rise / travel)
	if step != _step:
		_step = step
		_walls.set_window(self, room, _yard, step / 8.0)
	if holder and (rise == 0 or rise == travel):
		Haptics.thud(holder, .37)
		Sounds.play("slide_shut" if rise == 0 else "slide_knock", part.global_position, -8)
	if was_open != (rise > .02):
		opening_changed.emit()


func vent_fraction() -> float:
	return smoothstep(.02, travel, rise)


func tidy() -> void:
	set_rise(0)
