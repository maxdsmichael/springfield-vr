# Behaviour "doorbell": a bell push and a chime. Push the button in and the chime rings "ding"; let it
# come back out and it rings "dong", as a real two-note door chime does. Hold it in and you hear only
# the ding. Anything thrown at the button presses it too.
#
# The prop needs (rooms/front-porch/spec.json):
#   "moving doorbell button"   a part with a "button"
# and the house needs a "doorbell chime", where the sound comes from: the chime box on the wall. It can be
# a part of this prop, or a prop in another room: the bell push is outside the front door, on the porch,
# and the chime hangs inside in the front hall, so you hear it through the door.
# It does nothing between presses: the button watches for fingertips, as every button does.
extends Node3D

const GAP := 0.45   # seconds: the dong never comes sooner than this after the ding, even after a quick tap

var button: PushButton
var chime: Node3D
var rang := 0       # how many times it has rung "ding", and "dong": for the room's test
var donged := 0
var _dinged_at := -1.0   # when the last ding rang, in seconds since the app started; -1 when the dong has rung


func setup(prop: Node3D, main: Node) -> void:
	button = PushButton.on(prop.find_child("moving doorbell button", true, false))
	chime = prop.find_child("doorbell chime", true, false)
	if chime == null:   # in the hall, not on the porch: its room may load after this one, so look once all are in
		_find_chime.call_deferred(main)
	button.pressed.connect(_ding)
	button.let_up.connect(_dong)


func _find_chime(main: Node) -> void:
	chime = main.house.find_child("doorbell chime", true, false)
	if chime == null:
		push_warning("doorbell: no \"doorbell chime\" in the house; it rings from the button")
		chime = button.part


func _ding(_hand: XRController3D) -> void:
	rang += 1
	_dinged_at = Time.get_ticks_msec() / 1000.0
	Sounds.play("doorbell_ding", _at())


func _dong() -> void:
	if _dinged_at < 0.0:
		return
	var wait := _dinged_at + GAP - Time.get_ticks_msec() / 1000.0
	_dinged_at = -1.0
	if wait > 0.0:
		await get_tree().create_timer(wait).timeout
	donged += 1
	Sounds.play("doorbell_dong", _at())


func _at() -> Vector3:
	return chime.global_transform * (chime as MeshInstance3D).mesh.get_aabb().get_center()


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
	button.stays = false
	_dinged_at = -1.0
