# Behaviour "doorbell": the bell push outside a front door. Push the button in and it rings "ding"; let it come
# back out and it rings "dong", as a real two-note door chime does. Hold it in and you hear only the ding.
# Anything thrown at the button presses it too.
#
# The prop needs (rooms/front-porch/spec.json):
#   "moving doorbell button"   a part with a "button"
#   "doorbell plate"           what it sits in
#
# At 742 the push drives the chime in the front hall (behaviours/door_chime.gd), which strikes its tubes: the
# sound is theirs, so you hear it through the door. The other houses (HOUSES) have no chime to look at. Their
# bell rings inside their own house.
#
# With your own episodes somebody answers from inside, once the bell has rung out:
#   742           once, then the house keeps quiet for a while. The knocker and a rap on the door are answered
#                 too, and hard knocking has an answer of its own. Five quick rings and the bell will not stop:
#                 the next press brings the end of that.
#   the others    each press brings the next answer. Some bring their own bell with them, so ours is silent.
# A press while somebody talks silences them. So does opening the door, or walking in.
#
# It does nothing between presses: the button watches for fingertips, as every button does.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const GAP := 0.45   # space the two notes on a quick tap, unless power fails or the next press arrives
const AFTER := 1.3          # seconds from the dong to the voice, at 742
const AFTER_KNOCK := 0.9    # ...and from the last knock
const REST := 120.0         # seconds 742 keeps quiet after an answer
const HARD := 0.55          # how hard a rap is hard knocking (Door.knocked, 0 to 1)
const QUICK := 1.3          # seconds: rings no further apart than this are quick...
const STUCK := 5            # ...and this many of them jam the bell
const STUCK_REST := 600.0   # seconds before it can jam again
const AJAR := 0.05          # radians
# Decibels. At 742 they call out: its shut door takes 16 dB away (lib/sound_walls.gd), and what is left has to stand
# above the street. The jammed bell stays nearer to the chime. The street doors open, so there it only evens out quiet clips.
const LOUDER := {
	"front-hall/answer": 14.0, "front-hall/knock": 14.0, "front-hall/stuck-bell": 11.0,
	"flanders/door-with-bell": 4.0, "mansion/door": 3.0,
}
const HALL := Vector3(0.6, 1.5, -1.3)   # where they stand at 742: from the foot of the front door
const LATE := 22.0          # the hour from which nobody expects a caller...
const EARLY := 6.0          # ...until this one
const STEP := 1.0           # metres in front of the other houses' pushes: whoever stands there wakes them

# The other houses. `inside` is where the bell hangs and people talk, from the push: across, up, and into the
# house (every door here looks south). `pitch` is the bell's, and `after` the seconds its last note takes to die
# away before the voice. `own_bell` are the answers that ring for themselves. `late` are the numbers of the answers
# for a caller at night, who gets no other.
const HOUSES := {
	&"flanders": {"inside": Vector3(-0.8, 0.45, -1.7), "pitch": 1.09, "after": 1.7, "answer": "flanders/door",
			"own_bell": "flanders/door-with-bell", "plate": Color("6e3a70"), "button": Color("f4f1e6")},
	&"mansion": {"inside": Vector3(-1.2, 0.6, -2.4), "pitch": 0.56, "after": 2.6, "answer": "mansion/door",
			"own_bell": "", "plate": Color("b98f3e"), "button": Color("f4f1e6")},
	&"milhouse": {"inside": Vector3(-0.6, 0.45, -1.8), "pitch": 0.93, "after": 1.8, "answer": "milhouse/door",
			"own_bell": "", "late": [6, 7], "plate": Color("d89840"), "button": Color("fff1cd")},
}

var button: PushButton
var chime: Node3D   # the chime's behaviour (door_chime.gd)
var rang := 0       # how many times it has rung "ding", and "dong": for the room's test
var donged := 0
var voices := {}    # "answer", and "own bell" or, at 742, "knock" and "stuck" -> ShowVoice
var front: Door     # 742's front door
var opening: float:   # how far a street door stands open, 0 to 1, for SoundWalls: it is no Door of ours
	get:
		var doors := _app.get_node_or_null("Entrances")   # built after the house
		return 1.0 if doors and doors.opened.get(_room.name) else 0.0
var _app: Node
var _room: Node3D
var _home := {}     # its entry in HOUSES; empty at 742
var _inside: Vector3
var _door_z: float
var _powered := true
var _release := Timer.new()
var _clock := 0.0        # _now()
var _clock_step := 0
var _dinged_at := -1.0   # when the last ding rang, in seconds since the app started; -1 when the dong has rung
var _quiet_until := 0.0
var _last_ring := -10.0
var _quick := 0          # rings in quick succession
var _stuck_until := 0.0
var _jammed := false     # the next press brings the end of the bell that will not stop
var _turn := 0


func setup(prop: Node3D, main: Node) -> void:
	_app = main
	_room = get_meta("room")
	_home = HOUSES.get(_room.name, {})
	button = PushButton.on(prop.find_child("moving doorbell button", true, false))
	if Settings.pc_detail:
		load("res://lib/pc_shapes/housefittings.gd").bell_push(prop.find_child("doorbell plate", true, false), button.part, main.house,
				_home.get("plate", Color("663748")), _home.get("button", Color("96548b")))
	if _home:
		_door_z = prop.global_position.z
		_inside = prop.global_position + _home.inside
		_add_voice("answer", _home.answer)
		if _home.has("late"):
			voices.answer.fits = func(number: int) -> bool: return (number in _home.late) == _late()
		if _home.own_bell:
			_add_voice("own bell", _home.own_bell)
		main.house.finished_loading.connect(_face_the_street, CONNECT_ONE_SHOT)
	else:
		_find_hall.call_deferred()   # in the hall, not on the porch: its room may load after this one, so look once all are in
	button.pressed.connect(_ding)
	button.let_up.connect(_dong)
	_release.one_shot = true
	_release.timeout.connect(_let_out)
	add_child(_release)
	set_process(false)


func _add_voice(title: String, group: String) -> void:
	var voice: ShowVoice = ShowVoice.on(_app.house, group)
	voice.player.global_position = _inside
	voice.loud = LOUDER.get(group, 0.0)
	voice.player.max_db = voice.loud
	voice.player.process_mode = Node.PROCESS_MODE_ALWAYS   # walk away and they finish what they are saying
	voice.ended.connect(func(_whole: bool): set_process(false))
	voices[title] = voice


func _find_hall() -> void:
	var box: Node = _app.house.find_child("doorbell chime", true, false)
	chime = box.get_meta("behaviour", null) if box else null
	if chime == null:
		push_warning("doorbell: no \"doorbell chime\" with its behaviour in the house; the bell push rings nothing")
	for thing in get_tree().get_nodes_in_group(Holdable.GROUP):
		if thing is Door and thing.entrance:
			front = thing
	if front == null:   # the porch by itself
		return
	var leaf: AABB = front.body.global_transform * front._box
	_door_z = leaf.get_center().z
	_inside = Vector3(leaf.get_center().x, leaf.position.y, _door_z) + HALL
	for title: String in ["answer", "knock", "stuck"]:
		_add_voice(title, "front-hall/" + ("stuck-bell" if title == "stuck" else title))
	front.knocked.connect(_knocked)


# The push is outside, where its room would sleep. And the street doors open by themselves when you come near:
# they are no wall then to the bell and the voices.
func _face_the_street() -> void:
	_app.house.view.reach_out(_room.name, button.part.global_position + Vector3.BACK * STEP)
	_app.house.walls.add_front_door(_room.name, self)


# This is 742's own fuse box. The town's grid tells the other houses' rooms (_has_power).
func supply_changed(powered: bool) -> void:
	if _home:
		return
	_powered = powered
	if not powered:
		_let_out()   # a spring returns the plunger when its coil loses power


func _has_power() -> bool:
	return _powered and _room.get_meta("district_on", true)


func _ding(_hand: XRController3D) -> void:
	if not _has_power():
		return
	_let_out()
	var talked := _silence()
	if _bell_of_their_own(talked):
		return
	rang += 1
	_dinged_at = _now()
	if talked:   # this press was to silence them
		_quiet_until = maxf(_quiet_until, _dinged_at + 3.0)
	if chime:
		chime.pull_in()
	elif _home:
		Sounds.play("doorbell_ding", _inside, 0.0, _home.pitch)


func _dong() -> void:
	if _dinged_at < 0.0:
		return
	var wait := _dinged_at + GAP - _now()
	if wait > 0.0:
		_release.start(wait)
	else:
		_let_out()


func _let_out() -> void:
	if _dinged_at < 0.0:
		return
	_release.stop()
	_dinged_at = -1.0
	donged += 1
	if chime:
		chime.let_out()
	elif _home:
		Sounds.play("doorbell_dong", _inside, 0.0, _home.pitch)
	if _has_power():
		_call("answer", _home.get("after", AFTER))


# ---------- who answers ----------

# A press that brings a clip with a bell in it, so ours keeps silent.
func _bell_of_their_own(talked: bool) -> bool:
	if not _outside():
		return false
	if voices.has("own bell"):
		_turn += 1
		return not talked and _turn % 3 == 2 and _say("own bell", 0.0)
	if not voices.has("stuck"):
		return false
	var now := _now()
	_quick = _quick + 1 if now - _last_ring < QUICK else 1
	_last_ring = now
	if _jammed:
		_jammed = false
		return _say("stuck", 0.0, 2)
	if _quick >= STUCK and now >= _stuck_until and _say("stuck", 0.0, 1):
		_jammed = true
		_quick = 0
		_stuck_until = now + STUCK_REST
		return true
	return false


# Somebody answers, if you stand outside a shut door and they have not only just done so.
func _call(title: String, after: float) -> void:
	if voices.has(title) and _outside() and _now() >= _quiet_until:
		_say(title, after)


func _say(title: String, after: float, which := 0) -> bool:
	var coming: bool = voices[title].say(after, which)
	if coming:
		set_process(true)
	return coming


func _knocked(how_hard: float) -> void:
	if _speaking():   # the last raps of the knock they are answering
		return
	if voices.knock.has_clips() and (how_hard >= HARD or voices.knock.talking()):
		_call("knock", AFTER_KNOCK)
	else:
		_call("answer", AFTER_KNOCK)


# By the sky, which need not follow the clocks.
func _late() -> bool:
	return _app.house.solar_hour >= LATE or _app.house.solar_hour < EARLY


func _speaking() -> bool:
	return voices.values().any(func(v: ShowVoice) -> bool: return v.talking() and v.player.playing)


# Gives back whether somebody was talking. One who was only about to waits for this ring instead.
func _silence() -> bool:
	var talked := _speaking()
	for voice: ShowVoice in voices.values():
		voice.stop()
	return talked


# Before the shut door. The street doors open for anyone who comes, so there it is enough not to have walked in.
func _outside() -> bool:
	return _app.head.global_position.z > _door_z - 0.1 and (front == null or front.angle() < AJAR)


# Only while somebody talks, or is about to.
func _process(_dt: float) -> void:
	if front and _speaking():
		_quiet_until = maxf(_quiet_until, _now() + REST)   # counted from the last word
	if not _outside():
		_silence()


# The game's own clock, in seconds: the dong waits by it. "Picture detail" may change how many steps a second has, so only
# the steps since the last look are turned into time.
func _now() -> float:
	var step := Engine.get_physics_frames()
	_clock += (step - _clock_step) / float(Engine.physics_ticks_per_second)
	_clock_step = step
	return _clock


# A thrown thing that strikes the button rings the bell: the button is seen to go in, and comes back
# out a moment later with the dong. One that strikes the chime box or the plate does nothing.
func hit(_by: Node3D, at: Vector3, _speed: float) -> void:
	var mi := button.part as MeshInstance3D
	if button.down or not (mi.global_transform * mi.mesh.get_aabb()).grow(0.03).has_point(at):
		return
	button.stays = true
	button.press()
	await get_tree().create_timer(0.2).timeout
	button.stays = false


# "Tidy the room": the button comes out, silently.
func tidy() -> void:
	_release.stop()
	button.stays = false
	_dinged_at = -1.0
	for voice: ShowVoice in voices.values():
		voice.tidy()
	_quiet_until = 0.0
	_stuck_until = 0.0
	_quick = 0
	_jammed = false
	_turn = 0
