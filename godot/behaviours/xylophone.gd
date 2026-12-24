# Behaviour "xylophone": Maggie's toy xylophone. Each bar plays its note when struck.
#
# How it feels: tap a bar with a fingertip and it dips and rings, or strike it with the little mallet
# lying beside it, harder for louder. A block thrown onto it plays the bar it lands on. The bars run
# from the long one, the lowest note, to the short one: C, D, E, F, G and A, the first six notes of a
# C major scale, so "Twinkle, twinkle" can be picked out.
#
# What the spec gives the prop (rooms/maggies-room/spec.json):
#   - "moving xylophone bar 1" to "moving xylophone bar 6": the bars, lowest note first, each a part
#     with a "button" pushed down a few millimetres. The shared push button feels the fingertip.
#
# It does no work each frame: the buttons say when they are pressed, and a strike calls hit().
extends Node3D

const NOTES := [0, 2, 4, 5, 7, 9]   # each bar's note, in semitones above C6, the recorded bar's own note
const NEAR := 0.05                   # metres: a strike this near a bar's middle, across the toy, and its top, plays it
const TOUCH := 0.02                  # metres: a thing this near the top of a bar is striking it
const AGAIN := 0.08                  # seconds: one strike rings a bar once, though the mallet touches it more than once

var bars: Array[MeshInstance3D] = []
var played := 0                      # notes played: for the room's test
var last_bar := -1                   # the last bar played, from 0 (the lowest), or -1
var _rang := {}                      # bar -> the physics step when it last rang


func setup(prop: Node3D, _main: Node) -> void:
	for i in NOTES.size():
		var bar := prop.find_child("moving xylophone bar %d" % (i + 1), true, false) as MeshInstance3D
		if bar == null:
			push_error("xylophone: no \"moving xylophone bar %d\"" % (i + 1))
			return
		bar.set_meta("voices_contact", true)
		bars.append(bar)
		PushButton.on(bar).pressed.connect(func(_hand): ring(i, 0.0))


# Bar `i` rings, `loud` decibels from a firm tap.
func ring(i: int, loud: float) -> void:
	var now := Engine.get_physics_frames()
	if now - _rang.get(i, -1000) < AGAIN * Engine.physics_ticks_per_second:
		return
	_rang[i] = now
	last_bar = i
	played += 1
	Sounds.note("xylophone_c5", bars[i].global_position, NOTES[i], loud)


# Something struck the toy: the mallet, or a thrown block. The bar it is touching rings, louder the
# harder. Where it struck is the thing's own middle, which for a mallet is halfway down its handle,
# so each bar asks the physics whether the thing is right on top of it; failing that, the bar under
# that middle rings. A strike on the frame, clear of the bars, plays nothing.
func hit(by: Node3D, at: Vector3, speed: float) -> void:
	var loud := linear_to_db(clampf(speed / 3.0, 0.25, 1.0))
	if by is CollisionObject3D:
		var probe := PhysicsShapeQueryParameters3D.new()
		probe.shape = SphereShape3D.new()
		probe.shape.radius = TOUCH
		probe.collision_mask = (by as CollisionObject3D).collision_layer
		var space := get_world_3d().direct_space_state
		for i in bars.size():
			var box := bars[i].global_transform * bars[i].mesh.get_aabb()
			for along in [-0.3, 0.0, 0.3]:   # three spots along the bar
				probe.transform.origin = Vector3(box.get_center().x, box.end.y + TOUCH * 0.5, box.get_center().z + box.size.z * along)
				if space.intersect_shape(probe).any(func(found: Dictionary) -> bool: return found.collider == by):
					ring(i, loud)
					return
	var best := -1
	var nearest := NEAR
	for i in bars.size():
		var box := bars[i].global_transform * bars[i].mesh.get_aabb()   # the bars lie square to the house
		var middle := box.get_center()
		var on_it := absf(at.z - middle.z) < box.size.z / 2.0 + 0.02 and absf(at.y - box.end.y) < NEAR
		if on_it and absf(at.x - middle.x) < nearest:
			nearest = absf(at.x - middle.x)
			best = i
	if best >= 0:
		ring(best, loud)
