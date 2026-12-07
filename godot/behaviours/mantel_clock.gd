# Behaviour "mantel_clock": a clock on the mantel whose hands show the real time, and which ticks softly.
#
# What the spec gives the prop: "moving clock hour hand" and "moving clock minute hand", thin parts
# drawn pointing at twelve from the middle of "clock face". They turn about the face's middle, clockwise
# as you look at it. Once a second it ticks and moves the hands: no work in between.
extends Node3D

var app: Node
var hour_hand: Node3D
var minute_hand: Node3D
var _pivot := Vector3.ZERO        # the face's middle, in the world
var _axis := Vector3.ZERO         # out of the face, toward whoever looks at it
var _hour_rest: Transform3D
var _minute_rest: Transform3D
var _tick := AudioStreamPlayer3D.new()
var _timer := Timer.new()


func setup(prop: Node3D, main: Node) -> void:
	app = main
	var face := prop.find_child("clock face", false, false) as MeshInstance3D
	hour_hand = prop.find_child("moving clock hour hand", false, false)
	minute_hand = prop.find_child("moving clock minute hand", false, false)
	if face == null or hour_hand == null or minute_hand == null:
		push_error("mantel_clock: %s needs a clock face and two hands" % prop.name)
		return
	var box := face.mesh.get_aabb()
	_pivot = face.global_transform * box.get_center()
	# The face is a flat round: its thin side looks out of it, away from the clock's body behind it.
	var thin := 0
	for i in 3:
		if box.size[i] < box.size[thin]:
			thin = i
	_axis = face.global_basis[thin].normalized()
	var body := prop.find_child("clock body", false, false) as Node3D
	if body and _axis.dot(_pivot - body.global_transform * (body as MeshInstance3D).mesh.get_aabb().get_center()) < 0.0:
		_axis = -_axis
	_hour_rest = hour_hand.global_transform
	_minute_rest = minute_hand.global_transform
	_tick.stream = Sounds.stream("mantel_clock_tick")
	_tick.volume_db = -16.0
	_tick.unit_size = 0.6
	_tick.max_distance = 4.0
	add_child(_tick)
	_tick.global_position = _pivot
	_timer.wait_time = 1.0
	_timer.timeout.connect(_on_second)
	add_child(_timer)
	_timer.start()
	show_time(Time.get_time_dict_from_system())


func _on_second() -> void:
	show_time(Time.get_time_dict_from_system())
	if _tick.stream:
		_tick.play()


# Puts the hands at a time: {"hour": 0-23, "minute": 0-59, "second": 0-59}, as the system clock gives it.
func show_time(time: Dictionary) -> void:
	var minutes: float = time.minute + time.second / 60.0
	var hours: float = fmod(time.hour, 12.0) + minutes / 60.0
	_turn(hour_hand, _hour_rest, hours / 12.0 * TAU)
	_turn(minute_hand, _minute_rest, minutes / 60.0 * TAU)


# Clockwise, seen from the front, is a turn the wrong way about the axis that comes out of the face.
func _turn(hand: Node3D, rest: Transform3D, angle: float) -> void:
	hand.global_transform = Transform3D(Basis(_axis, -angle), _pivot) * Transform3D(Basis.IDENTITY, -_pivot) * rest


# How far round a hand is, clockwise from twelve, in radians: for the room's test.
func hand_angle(hand: Node3D, rest: Transform3D) -> float:
	var up := rest.basis * Vector3.UP
	var now := hand.global_basis * Vector3.UP
	return wrapf(-atan2(_axis.dot(up.cross(now)), up.dot(now)), 0.0, TAU)
