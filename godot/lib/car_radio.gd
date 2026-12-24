# A mechanical tuner. The dial moves continuously, including through the hiss between stations.
# Both cars read the same local presets. No channel contains a recording in the project.
extends Node3D

const CALLS := ["KJAZZ", "KUDD", "KBBL"]
const MHZ := [90.5, 96.3, 102.5]
const TRACK := 0.19
const WIDTH := 1.72
const Dashboard := preload("res://lib/car_dashboard.gd")
const Trim := preload("res://lib/car_trim.gd")

var volume: Knob
var tuning: Knob
var keys: Array[PushButton] = []
var needle: MeshInstance3D
var programme := AudioStreamPlayer3D.new()
var hiss := AudioStreamPlayer3D.new()
var frequency := 102.5
var station := -1
var _signal := 0.0
var _power := false
var _storm := false
var _lists := {}
var _indices := [0, 0, 0]
var _left_at := [0.0, 0.0, 0.0]
var _left_time := [0, 0, 0]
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
	programme.finished.connect(_next)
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
	if not _power:
		volume.turn_to(volume.high * .68)
	tuning.turn_to(tuning.high * inverse_lerp(88, 108, MHZ[index]))
	Sounds.play("knob_chunk", keys[index].part.global_position, -11.0)
	_update()


func _on_scale(f: float) -> float:
	return TRACK * ((f - 88.0) / 20.0 - .5)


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
		if _storm and found == -1 and not _playlist(0).is_empty():
			found = 0
			_signal = .48
	if station != found:
		if station >= 0 and programme.playing:
			_left_at[station] = programme.get_playback_position()
			_left_time[station] = Time.get_ticks_msec()
		programme.stop()
		station = found
		if station >= 0:
			_air()
	_mix()


func _mix() -> void:
	var gain := volume.share() * .87 if _power else 0.0
	var clear := _signal if programme.playing else 0.0
	programme.volume_db = linear_to_db(maxf(.0001, gain * clear))
	_lamp.visible = clear > .82
	var noise := gain * (1.0 - clear)
	hiss.volume_db = linear_to_db(maxf(.0001, .26 * noise))
	if noise < .005:
		hiss.stop()
	elif not hiss.playing and hiss.stream:
		hiss.play()


func _playlist(index: int) -> PackedStringArray:
	if not _lists.has(index):
		var dir := Media.folder("clips/garage/" + CALLS[index].to_lower())
		var files := PackedStringArray()
		if DirAccess.dir_exists_absolute(dir):
			var names := Array(DirAccess.get_files_at(dir))
			names.sort_custom(func(a: String, b: String): return a.naturalnocasecmp_to(b) < 0)
			for f: String in names:
				if f.get_extension().to_lower() in Media.AUDIO_EXTENSIONS:
					files.append(dir.path_join(f))
		_lists[index] = files
	return _lists[index]


func _air() -> void:
	var files := _playlist(station)
	if files.is_empty():
		return
	# A quick turn away and back catches the song further along. Bound the work on a long absence.
	var offset: float = _left_at[station]
	if _left_time[station] > 0:
		offset += (Time.get_ticks_msec() - int(_left_time[station])) * .001
	_left_time[station] = 0
	_left_at[station] = 0.0
	for attempt in files.size() + 1:
		var stream := Media.audio(files[_indices[station]])
		if stream and stream.get_length() > .05:
			if offset < stream.get_length() or attempt == files.size():
				programme.stream = stream
				programme.play(fmod(offset, stream.get_length()))
				return
			offset -= stream.get_length()
		_indices[station] = (_indices[station] + 1) % files.size()


func _next() -> void:
	if station < 0:
		return
	var count := _playlist(station).size()
	if count > 0:
		_indices[station] = (_indices[station] + 1) % count
		_air()
	_mix()


func tidy() -> void:
	volume.turn_to(0)
	tuning.turn_to(tuning.high * inverse_lerp(88, 108, 102.5))
	_update()
	_left_time.fill(0)
	_left_at.fill(0.0)
	_indices.fill(0)
