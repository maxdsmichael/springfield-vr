# A thing that answers with a moment from the player's own episodes: the toaster, the till, the pulpit.
#
# The clips are the numbered files of one group, clips/<room>/<group>/1.ogg, 2.ogg and so on, cut by
# `python tools/media.py clips`. Without them `say` gives back false, and the thing does what it always did.
#
#   const ShowVoice := preload("res://lib/show_voice.gd")
#   var voice: ShowVoice
#
#   voice = ShowVoice.on(prop, "kitchen/toaster")   # in setup: the first clip is read while the house loads
#   voice.rest = 300.0                              # after the last clip, five minutes of just the toaster
#   ...
#   Sounds.play("toaster_down", at)                 # the real sound first
#   voice.say(0.4)                                  # the voice a moment later
#
# Call tidy() from the behaviour's own tidy(), and set `powered` in supply_changed.
#
# Only the next clip of a group is kept in memory. It is read on a worker thread once the last one is over,
# so nothing waits for the disk. A new voice fades out any other in the same room. While it is silent it
# does no work: it runs each frame only between `say` and the clip's first sound.
extends Node

signal began(number: int)   # its first sound: wake a SpeakerFeed here
# Comes once for every `say` that gave back true: true at the clip's own end, false when it was stopped.
signal ended(whole: bool)

const FADE_OUT := 0.25      # seconds a stopped clip takes to die away. The fade in is in the files themselves
const SILENT := 0.001       # -60 dB, where that fade ends
const EARSHOT := 9.0        # metres: of two voices this near each other in one room, the newer one is heard

var player: Node            # an AudioStreamPlayer3D, or the AudioStreamPlayer that plays into a SpeakerFeed
var loud := 0.0             # decibels. The clips are all cut to one loudness
var pause := 0.0            # seconds of quiet after a clip, before the next one may start
var rest := 0.0             # the same after the last clip of the row, when that is longer
var shuffled := false       # a new order each time through the row, instead of 1, 2, 3
var fits := Callable()      # func(number: int) -> bool, for clips that only suit the snow or the winter
var powered := true:        # a machine's voice stops with its power
	set(on_now):
		powered = on_now
		if not powered:
			stop()
var number := 0             # the clip heard now or last, 0 before the first
var said := 0               # how many clips have started, for tests

static var _talking: Array[Node] = []   # the voices speaking now, or about to

var _files := {}            # number -> path
var _row: Array = []        # the numbers still to come this time through
var _ahead: Media.Ahead     # the next clip, read on a worker thread
var _ahead_number := 0
var _unwanted: Array[Media.Ahead] = []   # readers still busy with a clip nobody wants now
var _active := false        # talking, or about to
var _due := 0.0             # seconds until it may start
var _then := 0.0            # the pause that follows this clip
var _quiet_until := 0.0
var _fade: Tween


# A voice that comes from a thing and moves with it. `at` is in the thing's own frame.
static func on(thing: Node3D, group: String, at := Vector3.ZERO) -> Node:
	var speaker := AudioStreamPlayer3D.new()
	speaker.unit_size = Sounds.REACH
	speaker.max_db = 0.0   # no louder than the file when you stand close, so a shout stays clean
	speaker.position = at
	thing.add_child(speaker)
	return through(speaker, group)


# The same through a player of your own, which should play nothing else.
static func through(speaker: Node, group: String) -> Node:
	var voice := new()
	voice.player = speaker
	voice._files = find(group)
	speaker.finished.connect(voice._finished)
	speaker.add_child(voice)
	return voice


# One voice for many things alike, such as all the bottles: they share its turns and its pause. It belongs
# to the house, so set `voice.player.global_position` before `say`.
static func shared(house: Node3D, group: String) -> Node:
	var title := "voice " + group.replace("/", " ")
	var speaker := house.get_node_or_null(title)
	if speaker == null:
		var voice := on(house, group)
		speaker = voice.player
		speaker.name = title
		speaker.set_meta("voice", voice)
	return speaker.get_meta("voice")


# The numbered recordings of a group such as "kitchen/toaster", number -> path, in order. It lists a
# folder, so ask while the house loads.
static func find(group: String) -> Dictionary:
	var folder := Media.folder("clips/" + group)
	var found := {}
	if DirAccess.dir_exists_absolute(folder):
		for file in DirAccess.get_files_at(folder):
			if file.get_extension().to_lower() in Media.AUDIO_EXTENSIONS and file.get_basename().is_valid_int():
				found[int(file.get_basename())] = folder.path_join(file)
	found.sort()
	Media.detail("VOICE found %d clips in %s" % [found.size(), folder])
	return found


# Fades out the voices near a point, for a thing that starts to talk without this helper. Behind a wall or a
# floor they talk on: a bottle in the kitchen is no reason for the clock radio upstairs to stop.
static func hush(at: Vector3, but: Node = null) -> void:
	var walls := (Engine.get_main_loop() as SceneTree).get_first_node_in_group(SoundWalls.GROUP) as SoundWalls
	for voice: Node in _talking.duplicate():
		var from: Vector3 = voice._where()
		if voice != but and from.distance_to(at) < EARSHOT and (walls == null or walls.together(from, at)):
			voice.stop()


func _ready() -> void:
	set_process(false)
	_read_next.call_deferred()   # by then its maker has set `shuffled` and `fits`


func has_clips() -> bool:
	return not _files.is_empty()


# Talking now, or about to.
func talking() -> bool:
	return _active


# The next clip, `after` seconds from now, or the one numbered `which`. A clip that still plays is faded out
# first. Gives back whether one will come: none without clips or power, nor within the pause.
func say(after := 0.4, which := 0) -> bool:
	if not powered or (_then > 0.0 if _active else _now() < _quiet_until):
		return false
	var next := which if which > 0 else _coming()
	if not _files.has(next):
		return false
	stop()
	hush(_where(), self)
	var last := not _row.any(func(n: int) -> bool: return n != next and _suits(n))
	_then = maxf(pause, rest) if last else pause
	_read(next)
	_due = after
	_active = true
	_talking.append(self)
	set_process(true)
	return true


# For a thing you touch: the next clip, or silence if it is talking.
func toggle(after := 0.4) -> bool:
	if _active:
		stop()
		return false
	return say(after)


func stop() -> void:
	if not _active:
		return
	if is_processing():   # not begun yet, so no pause either
		set_process(false)
	else:
		_quiet_until = _now() + _then
		_fade = create_tween()
		_fade.tween_property(player, "volume_linear", SILENT, FADE_OUT)
		_fade.tween_callback(_put_away)
	_over(false)


# Back to the first clip, with no pause to wait out.
func rewind() -> void:
	_row.clear()
	number = 0
	_quiet_until = 0.0


# "Tidy the house": silent, and as it was at the start.
func tidy() -> void:
	stop()
	rewind()
	if not player.playing:   # otherwise at the end of the fade
		_read_next()


# For tests, which have no episodes: these files in place of the group's, numbered from 1.
func lend(paths: Array) -> void:
	_files.clear()
	for path: String in paths:
		_files[_files.size() + 1] = path
	tidy()


func _process(dt: float) -> void:
	_due -= dt
	if _due > 0.0 or player.playing or not _ahead.done():
		return
	set_process(false)
	number = _ahead_number
	_row.erase(number)
	var clip := _ahead.take()
	_ahead = null
	if clip == null:   # a broken file: leave it out from now on
		_files.erase(number)
		_active = false
		_read_next()
		_over(false)
		return
	if _fade:
		_fade.kill()   # the last clip may have reached its end before its fade did
	player.stream = clip
	player.volume_db = loud
	player.play()
	said += 1
	began.emit(number)


func _finished() -> void:   # the clip's own end: a stopped player doesn't send it
	if _active and not is_processing():
		_quiet_until = _now() + _then
		_active = false
		_put_away()
		_over(true)


# Always the last thing done: whoever hears `ended` may start the next clip, or be gone with this one.
func _over(whole: bool) -> void:
	_active = false
	_talking.erase(self)
	ended.emit(whole)


func _put_away() -> void:
	player.stop()
	player.stream = null   # one clip in memory: this one goes before the next is read
	_read_next()


# The number whose turn it is, or 0. When nothing left in the row fits, the others are dealt again behind
# what is left: a clip that waits for snow comes first when the snow does.
func _coming() -> int:
	for deal in 2:
		var fit := _row.filter(_suits)
		if fit.size() > 1 and fit[0] == number:   # dealt again, and the same one on top
			return fit[1]
		if not fit.is_empty():
			return fit[0]
		var dealt := _files.keys().filter(func(n: int) -> bool: return n not in _row)
		if shuffled:
			dealt.shuffle()
		_row.append_array(dealt)
	return 0


func _suits(n: int) -> bool:
	return not fits.is_valid() or fits.call(n)


func _read_next() -> void:
	if not _active and is_inside_tree():
		_read(_coming())


func _read(n: int) -> void:
	_ahead_number = n
	if _ahead and _ahead.path == _files.get(n, ""):
		return
	if _ahead:
		_unwanted.append(_ahead)
		_ahead = null
	# Every reader is taken once, but never waited for in play.
	for reader: Media.Ahead in _unwanted.duplicate():
		if reader.done():
			reader.take()
			_unwanted.erase(reader)
	if _files.has(n):
		_ahead = Media.Ahead.new(_files[n])


func _where() -> Vector3:
	var place: Node = player if player is Node3D else player.get_parent()
	return (place as Node3D).global_position if place is Node3D else Vector3.ZERO


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _exit_tree() -> void:
	_talking.erase(self)
	if _ahead:
		_unwanted.append(_ahead)
		_ahead = null
	for reader in _unwanted:
		reader.take()
	_unwanted.clear()
