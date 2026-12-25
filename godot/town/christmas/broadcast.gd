extends RefCounted
## The sedan's KBBL preset hears the holiday programme. Number six is
## the existing clock-radio cue. Never substitute another voice for it.
const Programme := preload("res://lib/radio_programme.gd")
const ShowVoice := preload("res://lib/show_voice.gd")
const Radio := preload("res://lib/car_radio.gd")
const LEAD := 7.2
const KBBL := 2
const MORNING := 6
const KUDD := 1
const CAROLS := {KUDD: "joy.ogg", KBBL: "angels.ogg"}
# Only these two specific public-domain recordings may go into the longplay.
const RECORDINGS := {
	KUDD: "91989aa587d0dbbf8d1a42f115ee9868e126f86c93a3db36a05cb62112897e69",
	KBBL: "4eb6a431dbe1a8806077e2387152d28c8ead944b062a00c30918426c2980060b"
}
const EXTENDED := "christmas/radio"
const REACTION := "christmas/reaction"
const GROUP := "parents-bedroom/clock-radio"

var _radio: Radio
var _voice: Node
var _weather: Node
var _previous := ""
var _reported := false
var _due := -1
var cleared := {}
var enabled := false


func setup(town: Node, stereo: Radio) -> void:
	_radio = stereo
	_weather = town.weather
	_previous = _weather.mode
	_weather.climate_changed.connect(_changed)
	# Respect a personal station. An empty preset can carry a public-domain
	# carol from the local media folder. Both family cars hear that station.
	for preset: int in CAROLS:
		if stereo.sent[preset].has_clips():
			continue
		var file := Media.folder("christmas").path_join(CAROLS[preset])
		if not FileAccess.file_exists(file) and OS.has_feature("editor") and "--media" not in OS.get_cmdline_user_args():
			file = ProjectSettings.globalize_path("res://").path_join("../media/christmas").path_join(CAROLS[preset]).simplify_path()
		if not FileAccess.file_exists(file):
			continue
		# Leave headroom for the heater, wipers and the DJ. These masters
		# run much louder in the small cabin than a normal talk station.
		var holiday := Programme.new([[file], [], []], 5., -9.)
		for car: Node in town.family:
			car._one.radio.sent[preset] = holiday
		if "--run-shot-script" in OS.get_cmdline_user_args() and FileAccess.get_sha256(file) == RECORDINGS[preset]:
			cleared[preset] = holiday
	# The filmed route never plays show clips, even if they are installed.
	if "--run-shot-script" in OS.get_cmdline_user_args():
		return
	# A private longer cut includes the reply and laugh. Leave the bedroom radio alone.
	var group := EXTENDED if ShowVoice.find(EXTENDED).has(MORNING) else GROUP
	if ShowVoice.find(group).has(MORNING):
		_voice = ShowVoice.on(stereo, group)
		_voice.player.unit_size = stereo.programme.unit_size
		_voice.fits = func(n: int) -> bool: return n == MORNING


func reset() -> void:
	if _voice:
		_voice.stop()
	_previous = _weather.mode
	_reported = false
	_due = -1


func _changed() -> void:
	var was := _previous
	_previous = _weather.mode
	if _weather.season != "winter" or _previous not in ["blizzard", "snowed_in"]:
		_due = -1
		return
	if not enabled or _reported or was not in ["flurries", "snow"]:
		return
	_reported = true
	# The stereo ducks the station for .18 s before starting the voice.
	_due = Engine.get_physics_frames() + roundi((LEAD - .18) * Engine.physics_ticks_per_second)


func step() -> void:
	if _due < 0:
		return
	if not enabled:
		_due = -1
		return
	if Engine.get_physics_frames() >= _due:
		_due = -1
		if _radio.station == KBBL:
			_radio.bulletin(_voice, MORNING)
