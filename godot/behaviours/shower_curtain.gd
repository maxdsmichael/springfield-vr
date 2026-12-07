# Behaviour "shower_curtain": the sound of a shower curtain drawn along its rail. The curtain is cloth on
# rings (lib/interact/cloth.gd, from the spec); this only listens to its rings while a hand holds it, and
# plays the rings' scrape each time they have slid a hand's width along the rail.
#
# It also gives way to loose things. The curtain hangs a few centimetres behind the tub's front rim, where
# the rubber duck sits, and a hand reaching for the duck has its fingertip in the curtain. So a hand that
# is within reach of a loose thing (the duck, a bottle put down on the rim, the duck floating in the bath)
# takes that, not the curtain: the curtain can be taken anywhere else along its width.
#
# The prop needs a part named "moving shower curtain" with "cloth": "curtain".
extends Node3D

const EVERY := 0.12   # metres the rings slide between two scrapes

var curtain: Cloth
var scrapes := 0      # for the room's test
var _last := 0.0      # where its rings were, on average, at the last scrape


func setup(prop: Node3D, _main: Node) -> void:
	curtain = prop.find_child("moving shower curtain", true, false).find_children("*", "Cloth", false, false)[0]
	curtain.taken.connect(func(_hand):
		_last = _middle()
		set_physics_process(true))
	curtain.allowed = _no_loose_thing_in_reach
	set_physics_process(false)


# Whether this hand may take the curtain: not while a loose thing is within its reach. Only looked at
# for a hand already near the curtain, so a hand anywhere else costs only that cheap test.
func _no_loose_thing_in_reach(hand: XRController3D) -> bool:
	if Hands.reach(hand, curtain.distance) >= curtain.within:
		return true
	for thing: Holdable in get_tree().get_nodes_in_group(Holdable.GROUP):
		if thing is Carried and thing.takeable(hand) and Hands.reach(hand, thing.distance) < thing.within:
			return false
	return true


# How far along the rail its rings are, on average.
func _middle() -> float:
	var rings: Array[float] = curtain.get("_rings")
	var sum := 0.0
	for r in rings:
		sum += r
	return sum / maxf(rings.size(), 1.0)


# Only while a hand holds it.
func _physics_process(_dt: float) -> void:
	var now := _middle()
	if absf(now - _last) > EVERY:
		_last = now
		scrapes += 1
		Sounds.play("shower_curtain_rings", (curtain.get_parent() as Node3D).global_position, -3.0, randf_range(0.92, 1.08))
	if curtain.holder == null:
		set_physics_process(false)
