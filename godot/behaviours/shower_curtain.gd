# Behaviour "shower_curtain": the sound of a shower curtain drawn along its rail. The curtain is cloth on
# rings (lib/interact/cloth.gd, from the spec); this only listens to its rings while a hand holds it, and
# plays the rings' scrape each time they have slid a hand's width along the rail.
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
	set_physics_process(false)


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
