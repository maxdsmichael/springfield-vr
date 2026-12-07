# Behaviour "wall_picture": pictures hanging on nails. Knock one, with a hand or a thrown thing, and it
# tilts and stays crooked; take its frame and turn it, and it stays where you leave it, level or not.
#
# Each picture is a "moving " part of the prop with a "hinge" whose line runs straight out of the wall
# through its nail, with a "min" and a "max" a little either side of level (the upstairs hall's spec has
# four). The hinge does the turning, as every hinge does. This only changes three things about it:
#   - a picture never latches level. A latched hinge is frozen, and a thrown thing would bounce off it
#     without moving it; a picture hangs free.
#   - struck, it tilts. Something thrown straight at a picture pushes it into the wall, which turns
#     nothing about a line that runs into the wall, so a hit also gives it a turn: the way of the side
#     of the nail it was struck on, more for a harder hit. The hinge's own stiffness stops it a few
#     degrees on, crooked.
#   - it knocks against the wall when struck ("picture_knock"), louder for a harder hit. An open hand
#     that bumps it knocks it too: the hand you see pushes the frame round by itself, as a hand pushes a
#     door, so a hand only adds the sound.
# The rest of the picture (its mat, the picture itself) are parts riding on the frame with "on"; hands
# and thrown things meet the frame, not them.
# A picture at rest sleeps, as every hinge does: no work each frame until something touches it.
extends Node3D

const KICK := 0.35      # radians a second of turn for each metre a second the thing struck it at
const MOST := 1.6       # radians a second: the hardest kick. The hinge's stiffness makes this about 20 degrees
const HAND := 2.0       # metres a second: how hard a hand's bump sounds
const SETTLE := 300     # milliseconds: a hand sliding across a frame touches it more than once; it knocks once

var pictures: Array[Hinge] = []
var knocks := 0         # how many times a picture has been struck: for the room's test
var _bumped_at := {}    # each picture's last knock from a hand, in milliseconds


func setup(prop: Node3D, _main: Node) -> void:
	for hinge: Hinge in prop.find_children("*", "Hinge", true, false):
		hinge.shut_within = 0.0         # never latches, so it is never frozen
		hinge.body.freeze = false
		hinge.body.sleeping = true      # still, until a hand or a thrown thing wakes it
		hinge.hit.connect(_struck.bind(hinge))
		hinge.body.body_entered.connect(_bumped.bind(hinge))
		pictures.append(hinge)
		# What rides on the frame (the mat, the picture) stands a few millimetres proud of it. Left solid,
		# it would take the knocks itself and stop hands short of the frame; without, the frame's own
		# body meets them.
		for riding in hinge.part.get_children():
			for solid in riding.find_children("*", "StaticBody3D", false, false):
				solid.queue_free()


# Something struck the prop itself (its nail, behind the family picture): the nearest picture takes it.
func hit(by: Node3D, at: Vector3, speed: float) -> void:
	var nearest: Hinge = null
	for hinge in pictures:
		if nearest == null or hinge.part.global_position.distance_to(at) < nearest.part.global_position.distance_to(at):
			nearest = hinge
	if nearest:
		_struck(by, at, speed, nearest)


func _struck(_by: Node3D, at: Vector3, speed: float, hinge: Hinge) -> void:
	_knock(at, speed)
	if hinge.holder:
		return
	# Which side of the nail it was struck on: struck right of the nail as you face it, it turns
	# clockwise; left, anticlockwise. Right on the nail's line, either.
	var pivot: Vector3 = hinge.get("_pivot")
	var axis: Vector3 = hinge.get("_axis")
	var lever := axis.cross(at - pivot)   # square to the line: which way a push into the wall there turns it
	var side := signf(lever.dot(Vector3.UP)) if absf(lever.dot(Vector3.UP)) > 0.005 else (1.0 if randf() < 0.5 else -1.0)
	hinge.body.sleeping = false
	hinge.body.angular_velocity += axis * side * clampf(speed * KICK, 0.2, MOST)
	hinge.set_physics_process(true)


# A body touched a picture's frame. If it is a hand you see (not one holding the frame), it knocks, once
# for each bump.
func _bumped(other: Node, hinge: Hinge) -> void:
	var now := Time.get_ticks_msec()
	if other is XRToolsCollisionHand and hinge.holder == null and now - _bumped_at.get(hinge, -SETTLE) >= SETTLE:
		_bumped_at[hinge] = now
		_knock(hinge.part.global_position, HAND)


func _knock(at: Vector3, speed: float) -> void:
	knocks += 1
	Sounds.play("picture_knock", at, clampf(linear_to_db(speed / 3.0), -14.0, 0.0), randf_range(0.9, 1.1))


# "Tidy the room": every picture hangs level again (the hinge's own tidy), and free, not latched.
func tidy() -> void:
	for hinge in pictures:
		hinge.set_angle(0.0)
		hinge.body.sleeping = true
