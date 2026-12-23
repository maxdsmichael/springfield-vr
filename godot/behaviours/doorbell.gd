# Behaviour "doorbell": the bell push outside the front door. Push the button in and the chime in the
# front hall rings "ding"; let it come back out and it rings "dong", as a real two-note door chime does.
# Hold it in and you hear only the ding. Anything thrown at the button presses it too.
#
# The prop needs (rooms/front-porch/spec.json):
#   "moving doorbell button"   a part with a "button"
# and the house needs a "doorbell chime" run by behaviours/door_chime.gd. The push only drives the chime's
# plunger, which strikes the chime's tubes: the sound is theirs, from the hall, so you hear it through the
# door. It does nothing between presses: the button watches for fingertips, as every button does.
extends Node3D

const GAP := 0.45   # space the two notes on a quick tap, unless power fails or the next press arrives

var button: PushButton
var chime: Node3D   # the chime's behaviour (door_chime.gd)
var rang := 0       # how many times it has rung "ding", and "dong": for the room's test
var donged := 0
var _powered := true
var _release := Timer.new()
var _dinged_at := -1.0   # when the last ding rang, in seconds since the app started; -1 when the dong has rung


func setup(prop: Node3D, main: Node) -> void:
	button = PushButton.on(prop.find_child("moving doorbell button", true, false))
	if Settings.pc_detail:
		load("res://lib/pc_shapes/housefittings.gd").bell_push(prop.find_child("doorbell plate", true, false), button.part, main.house)
	_find_chime.call_deferred(main)   # in the hall, not on the porch: its room may load after this one, so look once all are in
	button.pressed.connect(_ding)
	button.let_up.connect(_dong)
	_release.one_shot = true
	_release.timeout.connect(_let_out)
	add_child(_release)


func _find_chime(main: Node) -> void:
	var box: Node = main.house.find_child("doorbell chime", true, false)
	chime = box.get_meta("behaviour", null) if box else null
	if chime == null:
		push_warning("doorbell: no \"doorbell chime\" with its behaviour in the house; the bell push rings nothing")


func supply_changed(powered: bool) -> void:
	_powered = powered
	if not powered:
		_let_out()   # a spring returns the plunger when its coil loses power


func _ding(_hand: XRController3D) -> void:
	if not _powered:
		return
	_let_out()
	rang += 1
	_dinged_at = Time.get_ticks_msec() / 1000.0
	if chime:
		chime.pull_in()


func _dong() -> void:
	if _dinged_at < 0.0:
		return
	var wait := _dinged_at + GAP - Time.get_ticks_msec() / 1000.0
	if wait > 0.0:
		_release.start(wait)
	else:
		_let_out()


func _let_out() -> void:
	if _dinged_at < 0.0:
		return
	_release.stop()
	_dinged_at = -1.0
	donged += 1
	if chime:
		chime.let_out()


# A thrown thing that strikes the button rings the bell: the button is seen to go in, and comes back
# out a moment later with the dong. One that strikes the chime box or the plate does nothing.
func hit(_by: Node3D, at: Vector3, _speed: float) -> void:
	var mi := button.part as MeshInstance3D
	if button.down or not (mi.global_transform * mi.mesh.get_aabb()).grow(0.03).has_point(at):
		return
	button.stays = true
	button.press()
	await get_tree().create_timer(0.2).timeout
	button.stays = false


# "Tidy the room": the button comes out, silently.
func tidy() -> void:
	_release.stop()
	button.stays = false
	_dinged_at = -1.0
