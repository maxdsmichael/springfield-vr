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
var _last := -1000.0         # when it last rattled, seconds since the app started


func setup(the_prop: Node3D, _main: Node) -> void:
	prop = the_prop
	for cloth: Cloth in prop.find_children("*", "Cloth", true, false):
		curtains.append(cloth)
		cloth.drawn.connect(_rattle.bind(cloth))
		cloth.allowed = _no_loose_thing_in_reach.bind(cloth)
	print("SHOWER CURTAIN %s: %d curtains" % [prop.name, curtains.size()])


func _rattle(cloth: Cloth) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last < EVERY:
		return
	_last = now
	rattles += 1
	var at: Vector3 = cloth.holder.global_position if cloth.holder else cloth.part.global_position   # where the hand draws it
	Sounds.play("shower_curtain_rings", at, -3.0, randf_range(0.9, 1.12))


# Whether this hand may take the curtain: not while a loose thing is within its reach. Only looked at
# for a hand already near the curtain, so a hand anywhere else costs only that cheap test.
func _no_loose_thing_in_reach(hand: XRController3D, cloth: Cloth) -> bool:
	if Hands.reach(hand, cloth.distance) >= cloth.within:
		return true
	for thing: Holdable in get_tree().get_nodes_in_group(Holdable.GROUP):
		if thing is Carried and thing.takeable(hand) and Hands.reach(hand, thing.distance) < thing.within:
			return false
	return true
