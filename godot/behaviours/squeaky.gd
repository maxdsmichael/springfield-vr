# Behaviour "squeaky": a rubber thing that squeaks when you squeeze it: Maggie's pacifier.
#
# How it feels: take it in your hand and it squeaks, as a squeezed rubber toy does. Throw it or drop it
# and it squeaks again when it lands, softer for a gentle drop. Something thrown at it makes it squeak too.
#
# What the spec gives the prop: "tag": "grabbable" (best with "material": "rubber"). The sound is named
# for the prop: "<its name, with spaces as underscores>_squeak", so the pacifier plays "pacifier_squeak"
# and a rubber duck would play "rubber_duck_squeak". Each room's own sound script makes its sound.
#
# Taking hold is the squeeze: a behaviour never reads the trigger itself (docs/interactions.md), so a
# squeeze is heard when the hand takes it. It does no work each frame: it listens to the carried thing.
extends Node3D

const LANDS := 1.0      # metres a second: landing faster than this, it squeaks
const AGAIN := 0.25     # seconds: one bounce squeaks once

var carried: Carried
var sound := ""
var squeaks := 0        # how many times it has squeaked: for the room's test
var _last := -1.0       # when it last squeaked, in seconds


func setup(prop: Node3D, _main: Node) -> void:
	carried = prop.get_meta("carried") if prop.has_meta("carried") else null
	if carried == null:
		push_error("squeaky: %s is not a grabbable thing" % prop.name)
		return
	sound = String(prop.name).replace(" ", "_") + "_squeak"
	carried.taken.connect(func(_hand): squeak(0.0))
	carried.hit.connect(func(_by, _at, speed): squeak(_loud(speed)))
	carried.body.body_entered.connect(_on_touch)


func _on_touch(_other: Node) -> void:
	var speed: float = carried.get("_moving").length()   # how fast it was going before it struck
	if carried.holder == null and speed > LANDS:
		squeak(_loud(speed))


func _loud(speed: float) -> float:
	return linear_to_db(clampf(speed / 4.0, 0.3, 1.0))


func squeak(loud: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last < AGAIN:
		return
	_last = now
	squeaks += 1
	Sounds.play(sound, carried.body.global_position, loud, randf_range(0.93, 1.08))
