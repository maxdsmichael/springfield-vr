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
const MOUTH := Vector3(0, -0.055, -0.09)   # under and in front of the player's eyes
const AT_MOUTH := 0.16  # metres: Maggie's pacifier brought to the mouth double-sucks rhythmically

var app: Node
var carried: Carried
var sound := ""
var squeaks := 0        # how many times it has squeaked: for the room's test
var mouth_sucks := 0    # how many times it has sucked at the player's mouth
var _is_pacifier := false
var _suck_clock := 0.0
var _suck_beat := 0
var _last := -1.0       # when it last squeaked, in seconds


func setup(prop: Node3D, main: Node) -> void:
	app = main
	carried = prop.get_meta("carried") if prop.has_meta("carried") else null
	if carried == null:
		push_error("squeaky: %s is not a grabbable thing" % prop.name)
		set_physics_process(false)
		return
	sound = String(prop.name).replace(" ", "_") + "_squeak"
	_is_pacifier = prop.name == "pacifier"
	carried.taken.connect(func(_hand):
		squeak(0.0)
		if _is_pacifier:
			_suck_clock = 0.08
			_suck_beat = 0
			set_physics_process(true))
	carried.released.connect(func(_hand): set_physics_process(false))
	carried.hit.connect(func(_by, _at, speed): squeak(_loud(speed)))
	carried.body.body_entered.connect(_on_touch)
	set_physics_process(false)


func _physics_process(dt: float) -> void:
	if not _is_pacifier or carried == null or carried.holder == null or app == null or app.head == null:
		set_physics_process(false)
		return
	var mouth_pt: Vector3 = app.head.global_transform * MOUTH
	var tip: Vector3 = carried.body.global_transform * carried.box.get_center()
	if tip.distance_to(mouth_pt) > AT_MOUTH:
		_suck_clock = 0.05
		_suck_beat = 0
		return
	_suck_clock -= dt
	if _suck_clock <= 0.0:
		mouth_sucks += 1
		squeaks += 1
		var pitch := 1.14 if _suck_beat == 0 else 1.02
		Sounds.play(sound, tip, -1.5, pitch)
		Haptics.tap(carried.holder, 0.30 if _suck_beat == 0 else 0.22)
		_suck_clock = 0.19 if _suck_beat == 0 else 0.52   # Maggie's signature double suck-suck ... pause!
		_suck_beat = 1 - _suck_beat


func _on_touch(_other: Node) -> void:
	var speed: float = carried.moving().length()   # how fast it was going before it struck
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
