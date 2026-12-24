# Read a local Standard MIDI File once at boot. Tracks share one tempo map.
# Only note events, expression and combination changes reach the console.
# In particular, never forward device setup messages to connected hardware.
extends RefCounted

const LIMIT := 1024 * 1024
const TEMPO := 0xff
const MAX_EVENTS := 65536

# The school uses the same bounded reader, with GM programs on all
# channels and an elapsed-time map for the conductor's downbeats.
var ensemble := false
var beats: Array[Vector3] = []  # seconds, quarter notes, seconds per quarter
var title := "Organ recital"
var artist := ""
var events: Array[Vector4i] = []  # milliseconds, MIDI status, key or controller, value
var duration := 0
var _bytes: PackedByteArray
var _pos := 0
var _end := 0
var _raw: Array[Vector4i] = []  # tick, original order, status, packed data
var _notes := 0


func open(path: String) -> bool:
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length() > LIMIT:
		return false
	return decode(file.get_buffer(file.get_length()))


func decode(data: PackedByteArray) -> bool:
	title = "Organ recital"
	artist = ""
	duration = 0
	events.clear()
	beats.clear()
	_notes = 0
	_bytes = data
	_pos = 0
	_end = data.size()
	var valid := data.size() <= LIMIT and _tracks()
	_bytes = PackedByteArray()
	_raw.clear()
	if not valid:
		events.clear()
		duration = 0
	return valid


func _number(count: int) -> int:
	if _pos + count > _end:
		return -1
	var value := 0
	for i in count:
		value = (value << 8) | _bytes[_pos]
		_pos += 1
	return value


func _variable() -> int:
	var result := 0
	for i in 4:
		var b := _number(1)
		if b < 0:
			return -1
		result = (result << 7) | (b & 127)
		if b < 128:
			return result
	return -1


func _tracks() -> bool:
	if _number(4) != 0x4d546864 or _number(4) != 6:  # MThd
		return false
	var format := _number(2)
	var count := _number(2)
	var ppqn := _number(2)
	if format not in [0,1] or count < 1 or count > 128 or (format == 0 and count != 1):
		return false
	if ppqn <= 0 or ppqn >= 0x8000:
		return false
	for i in count:
		_end = _bytes.size()
		if _number(4) != 0x4d54726b:  # MTrk
			return false
		var size := _number(4)
		if size < 0 or size > _end - _pos:
			return false
		_end = _pos + size
		if not _track():
			return false
	if not _notes:
		return false
	if count > 1:
		_raw.sort_custom(func(a: Vector4i,b: Vector4i): return a.x < b.x or (a.x == b.x and a.y < b.y))
	var tempo := 500000
	if ensemble:
		beats.append(Vector3(0, 0, .5))
	var last := 0
	var usec := 0.
	for event in _raw:
		usec += (event.x-last)*float(tempo)/ppqn
		last = event.x
		if usec > 3600000000.:
			return false
		if event.z == TEMPO:
			tempo = event.w
			if ensemble:
				beats.append(Vector3(usec * .000001, float(last) / ppqn, tempo * .000001))
			continue
		var ms := roundi(usec/1000.)
		# Keep even malformed files from queuing an unbounded chord.
		if events.size() >= 256 and ms - events[-256].x < 50:
			return false
		events.append(Vector4i(ms,event.z,event.w >> 8,event.w & 255))
	duration = events.back().x
	return duration > 0


func _track() -> bool:
	var tick := 0
	var running := -1
	while _pos < _end:
		var delta := _variable()
		if delta < 0 or _pos >= _end or _raw.size() >= MAX_EVENTS:
			return false
		tick += delta
		if tick > 0x7fffffff:
			return false
		var status := running
		if _bytes[_pos] >= 128:
			status = _number(1)
			running = status if status < 0xf0 else -1
		if status in [0xff,0xf0,0xf7]:
			var kind := _number(1) if status == 0xff else -1
			var size := _variable()
			if size < 0 or _pos + size > _end:
				return false
			if kind == 0x2f:
				return size == 0 and _pos == _end
			if kind == 0x51:
				if size != 3:
					return false
				var tempo := _number(3)
				if tempo == 0:
					return false
				_raw.append(Vector4i(tick,_raw.size(),TEMPO,tempo))
				continue
			if kind in [1,3] and size > 0 and size <= 64:
				var label := _bytes.slice(_pos,_pos+size).get_string_from_ascii().strip_edges()
				if not label.is_empty() and not label.contains("\n") and not label.contains("\r"):
					if kind == 3 and title == "Organ recital":
						title = label.left(36)
					elif kind == 1 and artist.is_empty():
						artist = label.left(32)
			_pos += size
			continue
		if status < 128 or status >= 0xf0:
			return false
		var op := status >> 4
		var channel := status & 15
		var key := _number(1)
		var value := 0 if op in [12,13] else _number(1)
		if key < 0 or key > 127 or value < 0 or value > 127:
			return false
		if ensemble:
			if op not in [8, 9, 12] and not (op == 11 and key in [64, 120, 123]):
				continue
			if op == 9 and value:
				_notes += 1
		elif channel > 2:
			continue
		elif op == 8 or op == 9:
			if key < 36 or key > (67 if channel == 2 else 96):
				continue
			if op == 9 and value:
				_notes += 1
		elif not (op == 11 and key in [11,120,123]) and not (op == 12 and key < 4):
			continue
		_raw.append(Vector4i(tick,_raw.size(),status,(key << 8) | value))
	return false  # Missing end-of-track marker.
