# What one station of the car radio sends (lib/car_radio.gd). It is your own clips in clips/garage: the songs
# in "kbbl", the talk and the station calls in "kbbl-talk", the advertisements in "kbbl-ads". They come round
# as on a wheel: a song, talk, a song, an advertisement. A group with no clips is passed over.
#
# Every radio hears the same programme, and its time goes on while nobody listens: tune away and back, and
# the song is further along, or over. It starts with its first piece when somebody first tunes in.
#
# How long and how loud each piece is, a worker thread finds out while the house loads. Broadcasts are cut
# from many episodes, and a station plays them all equally loud.
extends RefCounted

const PARTS := ["", "-talk", "-ads"]
const WHEEL := [0, 1, 0, 2]      # which of those comes when
const LEVEL := -18.0             # decibels: how loud a station plays its pieces (Media.loudness)
const TRIM := 6.0                # decibels: and how far it turns one up or down for that, at most

var piece := []                  # on the air now: [file, seconds, decibels to turn it up]
var coming := []                 # and after that
var _quiet: float                # seconds of nothing after each piece
var _parts: Array[Array] = []
var _task := -1
var _slot := 0
var _turns := [0, 0, 0]
var _began := 0.0
var _held := true                # the piece waits for its first listener

static var _all := {}


# The programme of a station. The radios share it.
static func station(call_sign: String) -> RefCounted:
	if not _all.has(call_sign):
		_all[call_sign] = new(PARTS.map(func(part: String) -> Array: return _files(call_sign + part)))
	return _all[call_sign]


# A weak station with one thing to say, over and over with a long silence between: a file of "between".
static func weak(number: int, silence: float) -> RefCounted:
	var title := "between %d" % number
	if not _all.has(title):
		_all[title] = new([_files("between").slice(number - 1, number), [], []], silence)
	return _all[title]


# It lists a folder, so ask while the house loads.
static func _files(group: String) -> Array:
	var folder := Media.folder("clips/garage/" + group)
	if not DirAccess.dir_exists_absolute(folder):
		return []
	var names := Array(DirAccess.get_files_at(folder)).filter(func(f: String) -> bool:
		return f.get_extension().to_lower() in Media.AUDIO_EXTENSIONS)
	names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return names.map(func(f: String) -> String: return folder.path_join(f))


func _init(files: Array, silence := 0.0, trim_db := 0.0) -> void:
	_quiet = silence
	for part: Array in files:
		_parts.append(part.map(func(file: String) -> Array: return [file, 0.0, 0.0]))
	if has_clips():
		_task = WorkerThreadPool.add_task(_measure.bind(_parts.duplicate(), trim_db))


func has_clips() -> bool:
	return _parts.any(func(part: Array) -> bool: return not part.is_empty())


# Whether it can go on the air: not in the first moments, while its pieces are still being measured.
func ready() -> bool:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return false
		let_go()
		for i in _parts.size():
			_parts[i] = _parts[i].filter(func(p: Array) -> bool: return p[1] > 0.05)
	return has_clips()


func let_go() -> void:   # waits for the worker
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


# How far along the piece on the air is, in seconds. Whatever ended unheard is passed by.
func tune() -> float:
	if piece.is_empty():
		coming = _deal()
		skip()
	if _held:
		_began = _now()
	while _now() - _began >= piece[1] + _quiet:
		_began += piece[1] + _quiet
		_advance()
	return _now() - _began


# Seconds until the next piece.
func left() -> float:
	return maxf(_began + piece[1] + _quiet - _now(), 0.0)


func heard() -> void:   # somebody hears the piece now, so its time runs
	_held = false


func over(heard_piece: Array) -> void:   # a listener came to the end of this one
	if is_same(heard_piece, piece) and _quiet == 0.0:
		skip()


func skip() -> void:
	_advance()
	_held = true


func rewind() -> void:   # back to the first piece
	piece = []
	_slot = 0
	_turns.fill(0)


func _advance() -> void:
	piece = coming
	coming = _deal()


func _deal() -> Array:
	while _parts[WHEEL[_slot]].is_empty():
		_slot = (_slot + 1) % WHEEL.size()
	var part: int = WHEEL[_slot]
	_slot = (_slot + 1) % WHEEL.size()
	_turns[part] += 1
	return _parts[part][(_turns[part] - 1) % _parts[part].size()]


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


static func _measure(parts: Array, trim_db: float) -> void:   # on a worker thread
	for part: Array in parts:
		for p: Array in part:
			var recording := Media.audio(p[0])
			if recording:
				p[1] = recording.get_length()
				p[2] = clampf(LEVEL - Media.loudness(recording), -TRIM, TRIM) + trim_db
