# Behaviour "mirror_cabinet": the sounds of a mirror cabinet's door. The door swings on its hinge and the
# things on the shelves are loose (both from the spec); this only adds what you hear: a soft click as the
# door comes off its magnetic catch, and a click with a little rattle of the mirror as it swings shut.
#
# The prop needs a part named "moving cabinet door" with a "hinge".
extends Node3D

var door: Hinge


func setup(prop: Node3D, _main: Node) -> void:
	door = prop.find_child("moving cabinet door", true, false).find_children("*", "Hinge", false, false)[0]
	door.opened.connect(func(): Sounds.play("cabinet_open", door.part.global_position, -4.0))
	door.shut.connect(func(): Sounds.play("cabinet_shut", door.part.global_position))
