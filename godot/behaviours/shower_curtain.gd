# Behaviour "shower_curtain": the rattle of a shower curtain's rings on its rod. The curtain itself is
# shared cloth from the spec ("cloth": "curtain"), which slides along its rod on rings when a hand draws
# it or pushes it aside; this adds what you hear, and lets a hand by a loose thing take that thing.
#
# How it sounds: while the rings slide, a metal scrape and rattle, about three times a second, as long
# as the curtain keeps moving. A curtain at rest is silent and this does no work: it only listens to
# the cloth's `drawn`.
#
# It gives way to loose things. A curtain hangs a few centimetres inside the tub's front rim, where a
# rubber duck may sit, and a hand reaching for the duck has its fingertip in the curtain. So a hand that
# is within reach of a loose thing (the duck, a bottle put down on the rim, the duck floating in the
# bath) takes that, not the curtain: the curtain can be taken anywhere else along its width.
#
# Every cloth part of the prop rattles, so a prop with two curtains on one rod works too.
extends Node3D

const EVERY := 0.3   # seconds: the rattle plays at most this often while the rings keep sliding

var prop: Node3D
var curtains: Array[Cloth] = []
var rattles := 0             # how many times it has rattled: for the room's test
var _last := -1000           # physics step: when it last rattled


func setup(the_prop: Node3D, _main: Node) -> void:
	prop = the_prop
	for cloth: Cloth in prop.find_children("*", "Cloth", true, false):
		curtains.append(cloth)
		cloth.drawn.connect(_rattle.bind(cloth))
		cloth.allowed = _no_loose_thing_in_reach.bind(cloth)
		if Settings.pc_detail:
			load("res://lib/pc_shapes/waterworks.gd").curtain_rings(cloth)
	print("SHOWER CURTAIN %s: %d curtains" % [prop.name, curtains.size()])


func _rattle(cloth: Cloth) -> void:
	var now := Engine.get_physics_frames()
	if now - _last < EVERY * Engine.physics_ticks_per_second:
		return
	_last = now
	rattles += 1
	var at: Vector3 = cloth.holder.global_position if cloth.holder else cloth.part.global_position   # where the hand draws it
	Sounds.play("shower_curtain_rings", at, -3.0, randf_range(0.9, 1.12))


# Whether this hand may take the curtain: not while it is within reach of both the curtain and a loose
# thing. The Grabber asks this every frame a hand is right by the curtain (reaching into the tub), so it
# is kept cheap as the Grabber keeps itself: the hand's reach points are worked out once, only awake
# things are looked at (Holdable.awake), and the quick test (far_from) passes over those out of reach
# before any is measured. The curtain is measured last, and only if a loose thing is in reach.
func _no_loose_thing_in_reach(hand: XRController3D, cloth: Cloth) -> bool:
	var points := Hands.reach_points(hand)
	var middle: Vector3 = points[0]
	var spread := 0.0   # every reach point is within this of `middle`
	for p: Vector3 in points:
		spread = maxf(spread, p.distance_to(middle))
	for thing: Holdable in Holdable.awake():
		if thing is Carried and not thing.far_from(middle, spread) and thing.takeable(hand) and thing.reach_from(points) < thing.within:
			return cloth.reach_from(points) >= cloth.within
	return true
