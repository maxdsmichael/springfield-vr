# Behaviour "toaster": push the lever down and it stays down. Two seconds later it pops up with a ding.
#
# The prop needs one split part with a "button" that is pushed down (rooms/kitchen/spec.json):
#   "moving toaster lever"
# No toast yet: there is no bread in the house.
extends Node3D

const TOASTS := 2.0   # seconds

var lever: PushButton


func setup(prop: Node3D, _main: Node) -> void:
	lever = PushButton.on(prop.find_child("moving toaster lever", true, false))
	lever.pressed.connect(func(_hand):
		if lever.stays:
			return
		lever.stays = true
		Sounds.play("toaster_down", lever.part.global_position)
		await get_tree().create_timer(TOASTS).timeout
		lever.stays = false
		Sounds.play("toaster_pop", lever.part.global_position))


# "Tidy the room": the lever comes up.
func tidy() -> void:
	lever.stays = false
