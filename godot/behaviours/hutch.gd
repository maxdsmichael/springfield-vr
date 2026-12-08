# Behaviour "hutch": the china hutch's sounds. Its doors, drawer and the china in it are all shared parts
# from the spec (hinges, a slide, loose things that break); this only adds what you hear.
#
# How it sounds: a glass door that swings shut closes with a wooden knock and a little chink of its
# glass; one of the cupboard doors below closes with a duller knock. Opening a door clicks its catch.
#
# It finds the doors by name: the glass doors are the hutch's own parts ("moving hutch door ..."), and
# the cupboard doors are the "hutch base" cupboard's ("hutch base door 1", "door 2").
extends Node3D

var app: Node
var prop: Node3D


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	var room: Node3D = get_meta("room")
	var found := 0
	for node: Node in room.find_children("*hutch*door*", "Node3D", true, false):
		var hinges := node.find_children("*", "Hinge", false, false)
		if hinges.is_empty():
			continue
		var hinge: Hinge = hinges[0]
		var glass := String(node.name).begins_with("moving hutch door")
		hinge.shut.connect(func(): Sounds.play("hutch_glass_shut" if glass else "hutch_door_shut", hinge.part.global_position))
		hinge.opened.connect(func(): Sounds.play("knob_click", hinge.part.global_position, -8.0, 0.8))
		found += 1
	print("HUTCH %s: %d doors" % [prop.name, found])
