# Behaviour "toaster": push or pull the lever down and it latches in. Two seconds later it pops up with a
# spring snap ("toaster_pop") and its bell rings ("toaster_ding").
#
# The snap alone is a quarter-second clunk, which nobody hears as a ding: the bell is a cue of its own,
# with a ring to it. Until it has a recording, the doorbell's bell rings an octave up in its place.
#
# The lever is all of the game's lever, its knob and the stem behind it, and runs straight down the slot
# in the toaster's end: the spec gives it the travel, and the button holds it near the bottom (`stays`).
#
# The prop needs one split part with a "button" that is pushed down (rooms/kitchen/spec.json):
#   "moving toaster lever"
# It does no work between runs: a single timer counts down the toast and is cancelled cleanly if the room is tidied.
extends Node3D

const TOASTS := 2.0   # seconds

var lever: PushButton
var _timer: Timer


func setup(prop: Node3D, _main: Node) -> void:
	lever = PushButton.on(prop.find_child("moving toaster lever", true, false))
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = TOASTS
	_timer.timeout.connect(_pop)
	add_child(_timer)
	lever.pressed.connect(_on_pressed)


func _on_pressed(hand: XRController3D) -> void:
	if lever.stays:
		return
	lever.stays = true
	if lever.grip and lever.grip.holder:   # latched at the bottom: let go of the pinch cleanly
		lever.grip.enabled = false
		lever.grip.set_deferred("enabled", true)
	if hand:
		Haptics.clack(hand, 0.75)
	Sounds.play("toaster_down", lever.part.global_position)
	_timer.start(TOASTS)


func _pop() -> void:
	if not lever.stays:
		return
	lever.stays = false
	Sounds.play("toaster_pop", lever.part.global_position)
	if Sounds.play("toaster_ding", lever.part.global_position) == null:
		Sounds.play("doorbell_ding", lever.part.global_position, -3.0, 2.0)


# "Tidy the room": cancel any toast in flight and bring the lever back up silently.
func tidy() -> void:
	if _timer:
		_timer.stop()
	lever.stays = false
