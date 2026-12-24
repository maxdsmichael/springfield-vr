# Behaviour "mantel_clock": a clock on the mantel whose hands show the house's time (house.gd time_dict),
# and which ticks softly. Take the minute hand and turn it round the face: that sets the time, on this
# clock and on every other clock in the house, the hours carrying as the hand passes twelve.
#
# What the spec gives the prop: "moving clock hour hand" and "moving clock minute hand", thin parts
# drawn pointing at twelve from the middle of "clock face". They turn about the face's middle, clockwise
# as you look at it. Once a second it ticks and moves the hands: no work in between, but while a hand
# is setting it.
extends Node3D

var app: Node
var hour_hand: Node3D
var minute_hand: Node3D
var _pivot := Vector3.ZERO        # the face's middle, in the world
var _axis := Vector3.ZERO         # out of the face, toward whoever looks at it
var _hour_rest: Transform3D
var _minute_rest: Transform3D
var _tick := AudioStreamPlayer3D.new()
var _beats: Array[AudioStream] = []   # the tick, then the tock
var _beat := 0
var _timer := Timer.new()
var setter := Holdable.new()      # on the minute hand: the hand that takes it turns it, and so sets the time
var _set_minutes := 0             # while it is being set: the time it has been turned to, in minutes since midnight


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
	# The longcase is its own cabinet. Smaller clocks have a separate body on a larger prop.
	var body := prop.find_child("clock body", false, false) as MeshInstance3D
	if not body:
		body = prop as MeshInstance3D
	if body and _axis.dot(_pivot - body.global_transform * body.get_aabb().get_center()) < 0.0:
		_axis = -_axis
	_hour_rest = hour_hand.global_transform
	_minute_rest = minute_hand.global_transform
	_beats = Sounds.takes("mantel_clock_tick")
	_tick.volume_db = -28.0
	_tick.unit_size = 0.6
	_tick.max_distance = 4.0
	add_child(_tick)
	_tick.global_position = _pivot
	_timer.wait_time = 1.0
	_timer.timeout.connect(_on_second)
	add_child(_timer)
	_timer.start()
	setter.priority = 1   # a hand at the minute hand takes it, not the clock it is on...
	setter.within = 0.03  # ...but only a hand right on it: one reaching for the lighter beside the clock takes the lighter
	minute_hand.add_child(setter)
	setter.taken.connect(func(_hand: XRController3D) -> void:
		var now: Dictionary = app.house.time_dict()
		_set_minutes = now.hour * 60 + now.minute
		set_process(true))
	setter.released.connect(func(_hand: XRController3D) -> void: set_process(false))
	set_process(false)
	app.house.time_set.connect(func() -> void: show_time(app.house.time_dict()))   # set on any clock, it shows here at once
	show_time(app.house.time_dict())


func _on_second() -> void:
	show_time(app.house.time_dict())
	if not _beats.is_empty():
		_tick.stream = Sounds.decoded(_beats[_beat])
		_tick.play()
		_beat = (_beat + 1) % _beats.size()


# A hand has the minute hand: it points at that hand, and the house's time goes round with it.
func _process(_dt: float) -> void:
	if setter.holder == null:
		return
	var to := setter.holder.global_position - _pivot
	to -= _axis * _axis.dot(to)   # on the face
	if to.length() < 0.02:   # at the middle there is no telling which way it points
		return
	var up := _minute_rest.basis * Vector3.UP
	var minute := int(wrapf(-atan2(_axis.dot(up.cross(to)), up.dot(to)), 0.0, TAU) / TAU * 60.0)
	var step := wrapi(minute - _set_minutes % 60, -30, 30)   # the short way round: past twelve, the hour goes with it
	if step != 0:
		_set_minutes = posmod(_set_minutes + step, 1440)
		app.house.set_time(_set_minutes / 60, _set_minutes % 60)


# Puts the hands at a time: {"hour": 0-23, "minute": 0-59, "second": 0-59}, as the house gives it.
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
