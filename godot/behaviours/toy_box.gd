# Behaviour "toy_box": the rumpus room's toy box. Its lid is a shared hinge and the toys are loose
# things, all from the spec; this only adds what you hear.
#
# How it sounds: lift the lid and its hinge creaks; let it down nearly shut and it closes itself with a
# hollow wooden thud. The toys inside (wooden blocks and a rubber ball) land with their own sounds.
#
# It finds the lid by its name, "moving toy box lid". It does nothing between those two moments.
extends Node3D

var app: Node
var prop: Node3D
var lid: Hinge
var creaks := 0   # how many times the lid has creaked open, and thudded shut: for the room test
var thuds := 0


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	var part := prop.find_child("moving toy box lid", false, false)
	if part == null:
		push_error("toy_box %s: no \"moving toy box lid\"" % prop.name)
		return
	lid = part.find_children("*", "Hinge", false, false)[0]
	# A palm under the front edge holds it about 8 cm up (the hand's radius
	# plus half the lid thickness). Let this half-metre lid fall the last
	# hand-width as the hand slips out. The hinge still checks for obstacles.
	lid.shut_within = asin((Hands.PUSH + 0.02) / 0.50)
	lid.opened.connect(func():
		creaks += 1
		Sounds.play("toy_box_creak", lid.part.global_position, -4.0, randf_range(0.95, 1.05)))
	lid.shut.connect(func():
		thuds += 1
		Sounds.play("toy_box_shut", lid.part.global_position))
