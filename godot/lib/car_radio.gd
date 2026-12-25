# A mechanical tuner. The dial moves continuously, including through the hiss between stations.
# Both cars hear the same stations (lib/radio_programme.gd). No channel contains a recording in the project.
#
# Press a station's key and it is on. Press it again for the next piece. Two weak voices lie in the static
# between the stations, and are there only while the needle stands on them.
#
# A piece is read on a worker thread while the one before it plays. The radio works in a frame only while
# its sound changes, while it waits for a piece, and while a weak voice comes and goes.
extends Node3D

const CALLS := ["KJAZZ", "KUDD", "KBBL"]
const MHZ := [90.5, 96.3, 102.5]
const TRACK := 0.19
const WIDTH := 1.72
const WEAK_MHZ := [93.4, 99.4]   # further than WIDTH from every station
const WEAK_WIDTH := .55
const WEAK := .4          # how much of a weak voice comes through the static, at best
const WEAK_QUIET := 30.0  # seconds of static before it says it again
const STANDS := .4        # seconds the needle must stand on a weak voice
const FADE := .25         # seconds: how fast a station goes, and comes in half-way through a song...
const USUAL := .6         # ...at this volume, which is about what a station's key sets
const SOFTEST := .0001
const Dashboard := preload("res://lib/car_dashboard.gd")
const Trim := preload("res://lib/car_trim.gd")
const Programme := preload("res://lib/radio_programme.gd")
const ReadAhead := preload("res://lib/read_ahead.gd")

var volume: Knob
var tuning: Knob
var keys: Array[PushButton] = []
var needle: MeshInstance3D
var programme := AudioStreamPlayer3D.new()
var hiss := AudioStreamPlayer3D.new()
var frequency := 102.5
var station := -1          # what the needle is on: a place in `sent`, or -1
var sent: Array = []       # the three stations, then the two weak voices
var _signal := 0.0
var _power := false
var _bulletin: Node      # a temporary live report on the tuned station
var _storm := false
var _ahead := ReadAhead.new()
var _waiting := false      # for the next piece of `station`
var _going := false        # the piece that plays is not wanted any more: it fades out
var _piece: Array = []     # what plays now, and who sends it
var _sender: Programme
var _stood := 0.0          # seconds the needle has stood on this station
var _heard := Vector2()    # how loud the programme and the hiss are now, 0 to 1
var _hush := Timer.new()   # the silence between two calls of a weak voice
var _dashboard: Dashboard
var _lamp: MeshInstance3D


func setup(frame: Node3D, sedan: bool, dashboard: Dashboard = null) -> void:
	name = "Trackstar" if sedan else "AM FM stereo"
	position = Vector3(-0.03, 0.797, -0.485)
	frame.add_child(self)
	_dashboard = dashboard
	if _dashboard:
		_dashboard.radio_face(self)
	else:
		_standard_face(sedan)
	volume = _dial("volume", -.141, 12)
	tuning = _dial("tuning", .141, 40)
	volume.turned.connect(func(_way): _update())
	tuning.turned.connect(func(_way): _update())
	for i in CALLS.size():
		var key: MeshInstance3D
		if _dashboard:
			key = _dashboard.station_key(self, CALLS[i], i)
		else:
			key = Trim.block(self, CALLS[i], Vector3((i - 1) * .071, -.044, .023),
					Vector3(.062,.028,.024), "#E5CC9E")
			Trim.letter(key, CALLS[i], Vector3(0,0,.0127), .012, Color("#382938"))
		keys.append(Trim.button(key, .009))
		keys[i].pressed.connect(_preset.bind(i))
	for speaker in [programme, hiss]:
		speaker.unit_size = 1.45
		speaker.max_distance = 24.0
		add_child(speaker)
	hiss.stream = Sounds.looping("tv_static")
	programme.finished.connect(_finished)
	_hush.one_shot = true
	_hush.timeout.connect(_await_piece)
	add_child(_hush)
	for title: String in CALLS:
		sent.append(Programme.station(title.to_lower()))
	for i in WEAK_MHZ.size():
		sent.append(Programme.weak(i + 1, WEAK_QUIET))
	tidy()


func _standard_face(sedan: bool) -> void:
	var t := Trim.new()
	t.cushion(Vector3(0, 0, -0.044), Vector3(.38, .16, .096), Color("#342836"))
	t.cushion(Vector3(0, 0, .002), Vector3(.361, .147, .012), Color("#C9BBB2"))
	t.cushion(Vector3(0, 0, .008), Vector3(.349, .134, .011), Color("#3F3743"))
	t.cushion(Vector3(0, .032, .015), Vector3(.218, .056, .006), Color("#132B31"))
	for i in range(41):
		var height := .013 if i % 4 == 0 else .007
		t.bar(Vector3(TRACK * (i / 40.0 - .5), .017 + height * .5, .019),
				Vector3(.0014, height, .002), Color("#FFE2A2"))
	for f: float in MHZ:
		t.bar(Vector3(_on_scale(f), .013, .02), Vector3(.008,.004,.003), Color("#F37848"))
	t.cushion(Vector3(0,-.011,.014), Vector3(.18,.017,.012), Color("#16141F"))
	t.bar(Vector3(0,-.01,.021), Vector3(.157, .005, .003), Color("#8A7263"))
	Trim.solid(t.finish(self, "radio bezel and tape slot"))
	Trim.letter(self, "88   92   96   100   104   108", Vector3(0,.044,.021), .012)
	Trim.letter(self, "VOL", Vector3(-.14,.052,.016), .012)
	Trim.letter(self, "TUNE", Vector3(.14,.052,.016), .012)
	Trim.letter(self, "TRACKSTAR   8" if sedan else "FM   STEREO", Vector3(0,-.011,.024), .009)
	needle = Trim.block(self, "tuning needle", Vector3(0,.034,.024), Vector3(.003,.045,.002), "#FF6240")
	_lamp = Trim.block(self, "stereo light", Vector3(.1,-.011,.021), Vector3(.009,.006,.003), "#7BFEC9")


func _dial(title: String, x: float, ticks: int) -> Knob:
	var dial := _dashboard.radio_dial(self, title, x) if _dashboard else _standard_dial(title, x)
	Trim.solid(dial)
	var knob := Knob.new()
	knob.axis = Vector3.FORWARD if _dashboard else Vector3.DOWN
	knob.low = 0.0
	knob.high = deg_to_rad(264.0)
	knob.ticks = ticks
	dial.add_child(knob)
	knob.within = .067
	return knob


func _standard_dial(title: String, x: float) -> MeshInstance3D:
	var dial := MeshInstance3D.new()
	dial.name = "moving radio " + title
	var wheel := CylinderMesh.new()
	wheel.height = .042
	wheel.top_radius = .026
	wheel.bottom_radius = .03
	wheel.radial_segments = 14
	dial.mesh = wheel
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("#292633")
	dial.material_override = rubber
	dial.transform = Transform3D(Basis(Vector3.RIGHT, PI/2), Vector3(x,.008,.033))
	add_child(dial)
	Trim.block(dial, "dial index", Vector3(-.012,.022,.013), Vector3(.005,.003,.011), "#FFD694")
	return dial


func _preset(_hand: XRController3D, index: int) -> void:
	Sounds.play("alarm_clock_click", keys[index].part.global_position, -28.0, 1.08)
	if station == index and is_equal_approx(frequency, MHZ[index]):   # already on it: the next piece
		if sent[index].ready():
			sent[index].skip()
			_tune(true)
		return
	if not _power:
		volume.turn_to(volume.high * .68)
	tuning.turn_to(tuning.high * inverse_lerp(88, 108, MHZ[index]))
	_update()


func _on_scale(f: float) -> float:
	return TRACK * ((f - 88.0) / 20.0 - .5)


# A short announcement can cut into the broadcast. Keep the music running
# quietly underneath so it never has to seek back to the beginning.
func bulletin(voice: Node, number: int) -> bool:
	if _bulletin or not voice or station < 0 or not voice.say(.18, number):
		return false
	_bulletin = voice
	voice.ended.connect(_back_on_air, CONNECT_ONE_SHOT)
	_set_report_level()
	set_process(true)
	return true


func _set_report_level() -> void:
	if _bulletin:
		_bulletin.loud = linear_to_db(maxf(SOFTEST, volume.share() * .87 * _signal))
		_bulletin.player.volume_db = _bulletin.loud


func _back_on_air(_whole: bool) -> void:
	_bulletin = null
	set_process(true)


func set_storm(active: bool) -> void:
	if active != _storm:
		_storm = active
		if _power:
			_update()


func _update() -> void:
	var powered := volume.share() > .035
	if powered != _power:
		if _dashboard:
			_dashboard.radio_paint.set_shader_parameter("powered", powered)
		Sounds.play("knob_click", global_position, -16)
	_power = powered
	frequency = lerpf(88, 108, tuning.share())
	needle.position.x = _on_scale(frequency)
	var found := -1
	_signal = 0.0
	if _power:
		for i in MHZ.size():
			var delta := absf(frequency - float(MHZ[i]))
			if delta < WIDTH:
				found = i
				_signal = 1.0 - smoothstep(.32, WIDTH, delta)
				break
		# In 'Round Springfield a storm carries the jazz broadcast across the dial.
		# Let it leak into the static without interrupting a programme or moving the needle.
		if _storm and found == -1 and sent[0].has_clips():
			found = 0
			_signal = .48
		for i in WEAK_MHZ.size():
			var delta := absf(frequency - float(WEAK_MHZ[i]))
			if found == -1 and delta < WEAK_WIDTH and sent[CALLS.size() + i].has_clips():
				found = CALLS.size() + i
				_signal = WEAK * (1.0 - smoothstep(.15, WEAK_WIDTH, delta))
	if station != found:
		if _bulletin:
			_bulletin.stop()
		station = found
		_tune()
	_set_report_level()
	set_process(true)


# Something else is wanted from the loudspeaker: another station, another piece, or nothing.
func _tune(skipped := false) -> void:
	_hush.stop()
	_waiting = false
	_stood = 0.0
	var now: Programme = sent[station] if station >= 0 else null
	# Back before its song has faded out, that just goes on.
	_going = programme.playing and (skipped or now != _sender or not is_same(_piece, now.piece))
	if now and now.has_clips() and (_going or not programme.playing):
		_await_piece()
	set_process(true)


func _await_piece() -> void:
	_waiting = true
	set_process(true)


func _weak() -> bool:
	return station >= CALLS.size()


# How loud the programme and the hiss should be.
func _mix() -> Vector2:
	var gain := volume.share() * .87 if _power else 0.0
	var clear := _signal if programme.playing and not _going else 0.0
	if _weak() and clear > 0.0:   # it comes and goes, as far stations do
		var time := Time.get_ticks_msec() * .001
		clear *= .8 + .2 * sin(time * 1.9) * sin(time * .7)
	if _bulletin:
		_lamp.visible = true
		return Vector2(gain * clear * .055, 0.)
	_lamp.visible = clear > .82
	return Vector2(gain * clear, .26 * gain * (1.0 - clear))


func _process(dt: float) -> void:
	_stood += dt
	if _going and _heard.x == 0.0:
		_going = false
		programme.stop()
	if _waiting and not _going and (not _weak() or _stood > STANDS):
		_play()
	var wanted := _mix()
	_heard.x = move_toward(_heard.x, wanted.x, dt * USUAL / FADE)
	_heard.y = move_toward(_heard.y, wanted.y, dt * USUAL / FADE)
	programme.volume_db = linear_to_db(maxf(SOFTEST, _heard.x)) + (_piece[2] if _piece else 0.0)
	hiss.volume_db = linear_to_db(maxf(SOFTEST, _heard.y))
	if _heard.y < .0013:
		hiss.stop()
	elif not hiss.playing and hiss.stream:
		hiss.play()
	if _heard == wanted and not _waiting and not _going and not (_weak() and programme.playing):
		set_process(false)


# The piece that is on the air now, from where it has got to. It may still be on its way from the disk.
func _play() -> void:
	var now: Programme = sent[station]
	if not now.ready():
		_waiting = now.has_clips()
		return
	var at := now.tune()
	_ahead.want(now.piece[0])
	if not _ahead.done():
		return
	_waiting = false
	if at > now.piece[1] - .1:   # over, but for the silence after it
		_hush.start(maxf(now.left(), .05))
		return
	if _ahead.stream == null:    # gone since the house was loaded
		now.skip()
		_hush.start(1.0)
		return
	_piece = now.piece
	_sender = now
	now.heard()
	programme.stream = _ahead.stream
	programme.play(at)
	if at < .05:                 # from its beginning: all of it, so no first word is lost
		_heard.x = _mix().x
	_ahead.want(now.coming[0])


func _finished() -> void:
	_sender.over(_piece)
	if not _going and station >= 0:
		_await_piece()


func tidy() -> void:
	volume.turn_to(0)
	tuning.turn_to(tuning.high * inverse_lerp(88, 108, 102.5))
	_update()
	for programme_sent: Programme in sent:
		programme_sent.rewind()


func _exit_tree() -> void:
	_ahead.let_go()
	for programme_sent: Programme in sent:
		programme_sent.let_go()
