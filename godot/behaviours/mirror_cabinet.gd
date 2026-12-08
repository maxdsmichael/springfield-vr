# Behaviour "mirror_cabinet": a medicine cabinet's sounds. Its door is a shared hinge from the spec, and
# the mirror on it rides along ("on"), and the things on its shelves may be loose (Homer and Marge's
# bathroom); this only adds what you hear.
#
# How it sounds: opening the door pulls its magnet catch off with a soft click; swung back nearly shut,
# it closes itself (every hinge does) and the catch snaps it home with a click and a little rattle of
# the bottles inside.
#
# Every part of the prop with a hinge is a door of the cabinet, so a cabinet with two doors works too.
extends Node3D

var prop: Node3D
var doors: Array[Hinge] = []
var mirror: Node


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	for hinge: Hinge in prop.find_children("*", "Hinge", true, false):
		doors.append(hinge)
		hinge.shut.connect(func(): Sounds.play("mirror_cabinet_shut", hinge.part.global_position))
		hinge.opened.connect(func(): Sounds.play("mirror_cabinet_open", hinge.part.global_position, -4.0))
	var glass := prop.find_child("moving cabinet mirror", true, false) as MeshInstance3D
	if glass != null and ResourceLoader.exists("res://behaviours/mirror.gd"):
		var mirror_script: GDScript = load("res://behaviours/mirror.gd")
		mirror = mirror_script.new()
		mirror.name = "cabinet_mirror"
		add_child(mirror)
		mirror.setup(glass, main)
	print("MIRROR CABINET %s: %d doors" % [prop.name, doors.size()])


func tidy() -> void:
	if mirror and mirror.has_method("tidy"):
		mirror.tidy()
