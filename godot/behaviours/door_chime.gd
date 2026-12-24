# Behaviour "door_chime": the doorbell's chime box in the front hall, with its two brass tubes.
#
# How it feels: strike a tube with a fingertip, a knuckle or something in your hand, or throw a thing at
# it, and that tube rings its own note, louder the harder it was struck. Tube 1, the short one, is the
# higher note, "ding"; tube 2, the long one, the lower, "dong". A tube rings on and dies away as struck
# metal does; a fingertip laid on it while it rings stops it.
#
# The bell push outside, on the porch (behaviours/doorbell.gd), drives the plunger that lies between the
# tubes: pushed in, the plunger shoots across and strikes tube 1; let out, its spring throws it back
# past where it rests to strike tube 2. So the doorbell's ding-dong comes from the tubes themselves,
# here in the hall, and is muffled by the walls and the front door on its way to the porch.
#
# The prop needs (rooms/front-hall/spec.json):
#   "doorbell chime tube 1", "doorbell chime tube 2"   the tubes, the higher note first
#   "moving doorbell chime plunger"                    the rod between them, lying along the line joining them
#
# Idle, it does nothing. A hand's rap is told to it by the hand (lib/surface_knocks.gd, through the tubes'
# "knocked" meta), a thrown or swung thing's by Holdable.strike (hit, below), the bell push by doorbell.gd.
# It watches fingertips only while a tube rings, and the plunger moves on a tween only while it strikes.
extends Node3D

const NOTES := ["doorbell_ding", "doorbell_dong"]   # each tube's recording (godot/sounds/CREDITS.md)
const HARD := 3.0      # metres a second: a strike this fast rings as loud as the recording. The magnet throws the plunger this hard
const SPRING := 1.2    # and its spring throws it back this hard: the dong is softer, by 8 dB, as on the real chime recorded
const SOFT := 0.08     # the share of that a feather-light strike still makes
const NEAR := 0.03     # metres: a thing that struck this near a tube struck that tube
const DAMP := 0.012    # metres: a fingertip this near a ringing tube's surface is touching it...
const HOLD := 0.12     # ...and touching it this long, seconds, stops it (a rap touches it more briefly)
const AGAIN := 0.08    # seconds: one strike rings a tube once, though a thing bounces on it more than once
const HELD := 0.7      # how far toward tube 1 the plunger sits while the bell push is held in: the magnet holds it just clear

var tubes: Array[MeshInstance3D] = []
var plunger: MeshInstance3D
var struck: Array[int] = [0, 0]   # strikes on each tube: for the room's test
var last_loud := 0.0              # how loud the last strike rang, in dB from the recording: for the test
var _boxes: Array[AABB] = []      # each tube in the world (they never move)
var _ringing: Array = [null, null]   # each tube's sound while it rings
var _touched: Array[float] = [0.0, 0.0]   # seconds a fingertip has lain on each ringing tube
var _rang: Array[int] = [-1000, -1000]    # physics step: when each tube last rang
var _rest: Vector3                # where the plunger rests, and where it touches tube 1 and tube 2, in its parent's frame
var _at_1: Vector3
var _at_2: Vector3
var _move: Tween


func setup(prop: Node3D, main: Node) -> void:
	for i in NOTES.size():
		var tube := prop.find_child("doorbell chime tube %d" % (i + 1), true, false) as MeshInstance3D
		if tube == null:
			push_error("door_chime: no \"doorbell chime tube %d\"" % (i + 1))
			return
		tube.set_meta("voices_contact", true)   # its own note, not the house's metal knock (Matter.knock_on)
		tube.set_meta("knocked", func(_at: Vector3, speed: float) -> void: ring(i, speed))
		tubes.append(tube)
		_boxes.append(tube.global_transform * tube.get_aabb())
	plunger = prop.find_child("moving doorbell chime plunger", true, false) as MeshInstance3D
	if plunger == null:
		push_error("door_chime: no \"moving doorbell chime plunger\"")
		return
	# How far the plunger goes each way before its end meets a tube, measured level across from one to the
	# other (the tubes hang to different lengths, so their middles are at different heights).
	var rod := plunger.global_transform * plunger.get_aabb()
	var across := ((_boxes[1].get_center() - _boxes[0].get_center()) * Vector3(1, 0, 1)).normalized()
	var reach := absf(rod.size.dot(across)) / 2.0
	var gap_1 := (rod.get_center() - _boxes[0].get_center()).dot(across) - absf(_boxes[0].size.dot(across)) / 2.0 - reach
	var gap_2 := (_boxes[1].get_center() - rod.get_center()).dot(across) - absf(_boxes[1].size.dot(across)) / 2.0 - reach
	var parent := plunger.get_parent() as Node3D
	_rest = plunger.position
	_at_1 = parent.to_local(plunger.global_position - across * gap_1)
	_at_2 = parent.to_local(plunger.global_position + across * gap_2)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/housefittings.gd").chime(prop, tubes, plunger, main.house)
	set_process(false)


# Tube `i` (0 the higher) is struck `speed` metres a second. It rings anew from this strike.
func ring(i: int, speed: float) -> void:
	var now := Engine.get_physics_frames()
	if now - _rang[i] < AGAIN * Engine.physics_ticks_per_second:
		return
	_rang[i] = now
	struck[i] += 1
	last_loud = linear_to_db(clampf(speed / HARD, SOFT, 1.0))
	if is_instance_valid(_ringing[i]):
		_ringing[i].queue_free()
	_ringing[i] = Sounds.play(NOTES[i], _boxes[i].get_center(), last_loud)
	_touched[i] = 0.0
	set_process(true)


# Something thrown or swung struck the chime: the tube it met rings. The box itself rings nothing.
func hit(_by: Node3D, at: Vector3, speed: float) -> void:
	for i in _boxes.size():
		if _boxes[i].grow(NEAR).has_point(at):
			ring(i, speed)
			return


# The bell push goes in: the solenoid snaps the plunger across into tube 1, and holds it just clear.
func pull_in() -> void:
	_strike(_at_1, 0, HARD, _rest.lerp(_at_1, HELD), 0.025, 0.06)


# The bell push comes out: the spring throws the plunger back past its rest into tube 2, and it settles.
func let_out() -> void:
	_strike(_at_2, 1, SPRING, _rest, 0.045, 0.15)


func _strike(to: Vector3, tube: int, speed: float, then: Vector3, going: float, settling: float) -> void:
	if plunger == null:
		return
	if _move:
		_move.kill()
	_move = create_tween()
	_move.tween_property(plunger, "position", to, going).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_move.tween_callback(ring.bind(tube, speed))
	_move.tween_property(plunger, "position", then, settling).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


# Only while a tube rings: a fingertip that lies on it stops it, as a hand on a bell does.
func _process(dt: float) -> void:
	var any := false
	for i in _ringing.size():
		if not is_instance_valid(_ringing[i]):
			_ringing[i] = null
			continue
		any = true
		var on := false
		for tip: Array in PushButton.tips():
			if _boxes[i].grow(DAMP).has_point(tip[0]) or _boxes[i].grow(DAMP).has_point(tip[1]):
				on = true
				break
		_touched[i] = _touched[i] + dt if on else 0.0
		if _touched[i] >= HOLD:
			damp(i)
	if not any:
		set_process(false)


# Tube `i` stops ringing, quickly but not with a click.
func damp(i: int) -> void:
	var sound: AudioStreamPlayer3D = _ringing[i]
	_ringing[i] = null
	if is_instance_valid(sound):
		var fade := sound.create_tween()
		fade.tween_property(sound, "volume_db", -60.0, 0.12)
		fade.tween_callback(sound.queue_free)


func ringing(i: int) -> bool:
	return is_instance_valid(_ringing[i])


# "Tidy the room": the plunger back at rest, the tubes still.
func tidy() -> void:
	if _move:
		_move.kill()
	if plunger:
		plunger.position = _rest
	for i in _ringing.size():
		damp(i)
