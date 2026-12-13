# Behaviour "squeaky": a rubber thing that squeaks when you squeeze it: Maggie's pacifier.
#
# How it feels: take it in your hand and it squeaks, as a squeezed rubber toy does. Throw it or drop it
# and it squeaks again when it lands, softer for a gentle drop. Something thrown at it makes it squeak too.
#
# What the spec gives the prop: "tag": "grabbable" (best with "material": "rubber"). The sound is named
# for the prop: "<its name, with spaces as underscores>_squeak", so the pacifier plays "pacifier_squeak"
# and the optional pairs come from the player's clips folder.
#
# Taking hold is the squeeze: a behaviour never reads the trigger itself (docs/interactions.md), so a
# squeeze is heard when the hand takes it. Only the held pacifier needs a mouth check.
extends Node3D

const LANDS := 1.0      # metres a second: landing faster than this, it squeaks
const AGAIN := 0.25     # seconds: one bounce squeaks once
const MOUTH := Vector3(0, -0.055, -0.09)   # under and in front of the player's eyes
const AT_MOUTH := 0.115
const AWAY := 0.155     # a little slack so small head movements don't restart the pair
# Times of the two pulses within each whole recording, in clips.json order.
const PULSES := [Vector2(0.16, 0.44), Vector2(0.07, 0.43)]
const PAIR_INTERVAL := 0.93

var app: Node
var carried: Carried
var sound := ""
var squeaks := 0        # how many times it has squeaked: for the room's test
var mouth_sucks := 0    # how many times it has sucked at the player's mouth
var pairs_played := 0   # whole recordings started, excluding the rubber fallback
var pairs: Array[AudioStream] = []
var _pulses: Array[Vector2] = []
var _player: AudioStreamPlayer3D
var _is_pacifier := false
var _near := false
var _suck_clock := 0.0
var _suck_beat := 0
var _beats := Vector2.ZERO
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
	if _is_pacifier:
		_prepare_pairs()
	set_physics_process(false)
	carried.taken.connect(func(_hand):
		if is_physics_processing():
			return   # passed straight to the other hand
		squeak(-8.0 if _is_pacifier else 0.0)
		if _is_pacifier:
			set_physics_process(true))
	carried.released.connect(func(_hand): tidy())
	carried.hit.connect(func(_by, _at, speed): squeak(_loud(speed)))
	carried.body.body_entered.connect(_on_touch)


func _prepare_pairs() -> void:
	_player = AudioStreamPlayer3D.new()
	_player.position = carried.box.get_center()
	_player.unit_size = 0.22
	_player.max_db = 4.0
	carried.body.add_child(_player)
	# Read during the house load, never when the pacifier reaches the face.
	var folder := Media.folder("clips/maggies-room/pacifier")
	for i in PULSES.size():
		var file := folder.path_join("%d.ogg" % (i + 1))
		if FileAccess.file_exists(file):
			_load_pair(Media.Ahead.new(file), PULSES[i])


func _load_pair(recording: Media.Ahead, pulses: Vector2) -> void:
	await app.house.finished_loading
	var stream := recording.take()
	if stream != null:
		pairs.append(stream)
		_pulses.append(pulses)


func tidy() -> void:
	_stop_pair()
	set_physics_process(false)


func _stop_pair() -> void:
	if _near:
		_player.stop()
		_near = false


func _start_pair() -> void:
	_near = true
	_suck_clock = 0.0
	_suck_beat = 0
	if pairs.is_empty():
		_beats = Vector2(0.05, 0.32)
		return
	var index := pairs_played % pairs.size()
	_beats = _pulses[index]
	_player.stream = pairs[index]
	_player.play()
	pairs_played += 1


func _physics_process(dt: float) -> void:
	if not _is_pacifier or carried == null or carried.holder == null or app == null or app.head == null:
		tidy()
		return
	var mouth_pt: Vector3 = app.head.global_transform * MOUTH
	var tip: Vector3 = carried.body.global_transform * carried.box.get_center()
	if tip.distance_to(mouth_pt) > (AWAY if _near else AT_MOUTH):
		_stop_pair()
		return
	if not _near or _suck_clock >= PAIR_INTERVAL:
		_start_pair()
	_suck_clock += dt
	if _suck_beat < 2 and _suck_clock >= _beats[_suck_beat]:
		mouth_sucks += 1
		if pairs.is_empty():
			squeaks += 1
			Sounds.play(sound, tip, -12.0, 1.14 if _suck_beat == 0 else 1.02)
		Haptics.tap(carried.holder, 0.30 if _suck_beat == 0 else 0.22)
		_suck_beat += 1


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
