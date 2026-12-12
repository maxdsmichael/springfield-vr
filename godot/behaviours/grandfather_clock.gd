# The dial, ticking and time setting are shared with the living room clock.
extends "res://behaviours/mantel_clock.gd"

var pendulum := Node3D.new()
var _elapsed := 0.0
var _last_minute := -1
var _remaining := 0
var _bell: AudioStreamPlayer3D
var _weights: Array[AABB] = []
var _struck := [-100, -100]
var _notes: Array[AudioStreamPlayer3D] = [null, null]


func setup(prop: Node3D, main: Node) -> void:
	super.setup(prop, main)
	var rod := prop.find_child("moving pendulum rod", false, false) as MeshInstance3D
	var bob := prop.find_child("moving pendulum bob", false, false) as MeshInstance3D
	prop.add_child(pendulum)
	var box := rod.mesh.get_aabb()
	pendulum.global_position = rod.global_transform * (box.get_center() + Vector3.UP * box.size.y / 2)
	rod.reparent(pendulum)
	bob.reparent(pendulum)
	_tick.pitch_scale = 0.78
	var now: Dictionary = app.house.time_dict()
	_last_minute = now.hour * 60 + now.minute
	app.house.time_set.connect(_reset_hour)
	for i in 2:
		var weight := prop.find_child("brass weight %d" % (i + 1), false, false) as MeshInstance3D
		_weights.append(weight.global_transform * weight.get_aabb())
		weight.set_meta("voices_contact", true)
		weight.set_meta("knocked", func(_point: Vector3, speed: float) -> void: _knock(i, speed))


# Use the shared house clock, including turns of another clock's minute hand.
# Moving off the hour cancels any unfinished count. Loading on the hour is silent.
func _reset_hour() -> void:
	var now: Dictionary = app.house.time_dict()
	_observe(now.hour, now.minute)


func _observe(hour: int, minute: int) -> void:
	var stamp := hour * 60 + minute
	if stamp == _last_minute:
		return
	_last_minute = stamp
	_remaining = 0
	if minute == 0:
		_remaining = (hour + 11) % 12 + 1
		_strike_hour()


func _on_second() -> void:
	super._on_second()
	var before := _last_minute
	_reset_hour()
	if _last_minute == before and _remaining > 0:
		_strike_hour()


func _strike_hour() -> void:
	_remaining -= 1
	_bell = Sounds.play("doorbell_dong", _pivot, -5.0, 0.52)


# These are brass weights, separate from the internal bell and the wooden columns.
# A knock rings briefly at the weight itself. Suppress repeat contacts on a bounce.
func _knock(i: int, speed: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _struck[i] < 80:
		return
	_struck[i] = now
	_notes[i] = Sounds.play("knock_metal", _weights[i].get_center(),
			linear_to_db(clampf(speed / 3.0, 0.08, 1.0)), 0.83 if i == 0 else 1.07)


func hit(_by: Node3D, at: Vector3, speed: float) -> void:
	for i in _weights.size():
		if _weights[i].grow(0.012).has_point(at):
			_knock(i, speed)
			return


func tidy() -> void:
	_remaining = 0


# One second from one side to the other, in step with the tick. Use the room's
# physics clock so the motion sleeps with the room even while the minute hand is idle.
func _physics_process(delta: float) -> void:
	_elapsed = fmod(_elapsed + delta, 2.0)
	# The case can face any wall. Swing in the plane of the dial.
	pendulum.global_basis = Basis(_axis, 0.088 * cos(PI * _elapsed))
