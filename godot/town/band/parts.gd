# The score stays in the player's library. Allocate the written chords to
# physical seats once, before there is a clock to keep up with.
extends RefCounted

const Reader := preload("res://town/organ/score.gd")
const STRINGS := [8, 6, 5, 4, 1, 0, 9]  # bass, cello, viola, four violins
const HORNS := [3, 10, 12, 13]
const SAXES := [2, 11, 14]
const SLIDES := [15, 16, 17]
const SNARE := 7
const RIDE := 18
const BARS := 19
const HARP := 20
# This chair is piano in the orchestra book, celesta in the MIDI band.
const KEYBOARD := 21
const CELESTA_LOW := 48
const CELESTA_HIGH := 108
const COUNT := 22
# Let the short bongo attacks carry through the orchestra without lifting
# the cymbal rolls and glockenspiel that share the same chairs.
const BONGO_DB := 7.5

class Note:
	var start: float
	var end: float
	var key: int
	var velocity: int
	var program: int
	var seat: int
	var beat: float
	var off: float
	var bow := 0  # +1 down bow from the frog, -1 up bow from the tip
	var take: AudioStream
	var sustain: AudioStream
	var rate := 1.0
	var db: float
	var release := .086
	var voice := -1
	var kind := 0
	var style := 0
	var gate := -1.
	var held := false
	var gain := 0.
	var contact := Vector3.ZERO
	var lane := 0
	var bowl := -1

	func struck() -> bool:
		return kind != 0 or seat == SNARE or seat == RIDE or seat == BARS

var notes: Array[Note] = []
var lines: Array[Array] = []
var beats: Array[Vector3] = []
var duration := 0.
var peak := 1
var marimba := false
var pedal: Array[Vector2] = []  # time, sustain down
var measures := 0
var unisons := 0
var ignored := 0
var orchestra := false
var library := ""
var titles := PackedStringArray()
var turns: Array[PackedFloat32Array] = []
var patterns := PackedInt32Array()
var periods := PackedFloat32Array()


# A library book has a fixed seating plan. Its attacks are independent
# mono recordings, so the player can change time without bending pitch.
func load_orchestra(folder: String) -> bool:
	var file := folder.path_join("score.json")
	if not FileAccess.file_exists(file):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not data is Dictionary or data.get("version") != 1:
		return false
	for field in ["desks", "bars", "turns", "events"]:
		if not data.get(field) is Array or data[field].is_empty():
			return false
	if data.desks.size() != 34 or data.turns.size() != 34 or data.bars.size() > 512:
		return false
	library = folder
	titles = PackedStringArray(data.desks)
	for i in titles.size():
		if not data.turns[i] is Array or data.turns[i].is_empty() or data.turns[i].size() > 64:
			return false
		turns.append(PackedFloat32Array(data.turns[i]))
		for page in turns[i].size() * 2:
			if not FileAccess.file_exists(page_file(i, page)):
				return false
		if i < titles.size() - 1:
			lines.append([])
	measures = data.bars.size()
	var tempo := 0.
	for bar in data.bars:
		if not bar is Array or bar.size() != 2 or int(bar[0]) not in [3, 4]:
			return false
		var bpm := float(bar[1])
		if bpm < 40. or bpm > 240.:
			return false
		if tempo != bpm:
			beats.append(Vector3(duration, periods.size(), 60. / bpm))
			tempo = bpm
		# Down, out, up in three. Down, in, out, up in four.
		for step in int(bar[0]):
			patterns.append(step + int(int(bar[0]) == 3 and step > 0))
			periods.append(60. / bpm)
			duration += 60. / bpm
	var bank := FileAccess.open(folder.path_join("takes.pcm"), FileAccess.READ)
	if not bank or data.events.size() > 64000:
		return false
	# The private recordings use the same import settings as the
	# school's reed bank. Copy its mono PCM format and replace the
	# data with the selected recorded slice, as for the MIDI banks.
	var reeds := load("res://sounds/band_reeds.wav") as AudioStreamWAV
	if not reeds or reeds.format != AudioStreamWAV.FORMAT_16_BITS or reeds.mix_rate != 32000 or reeds.stereo:
		return false
	var template := reeds.duplicate() as AudioStreamWAV
	template.data = PackedByteArray()
	var length := bank.get_length()
	var loaded := {}
	var total := 0
	for row in data.events:
		if not row is Array or row.size() != 14:
			return false
		var n := Note.new()
		n.seat = int(row[0])
		n.start = float(row[1])
		n.end = float(row[2])
		n.key = int(row[3])
		n.program = int(row[4])
		n.kind = int(row[5])
		n.style = int(row[6])
		var offset := int(row[7])
		var size := int(row[8])
		if n.seat < 0 or n.seat >= lines.size() or n.start < 0. or n.start >= duration or n.end <= n.start:
			return false
		if not notes.is_empty() and n.start < notes[-1].start:
			return false
		if size < 2 or size % 2 or offset < 0 or offset > length - size:
			return false
		if n.seat == BARS and (n.key < 60 or n.key > 96):
			return false
		if n.seat == KEYBOARD and (n.key < 21 or n.key > 108):
			return false
		if not loaded.has(offset):
			total += size
			if total > 512 * 1024 * 1024:
				return false
			bank.seek(offset)
			var clip := template.duplicate() as AudioStreamWAV
			clip.data = bank.get_buffer(size)
			loaded[offset] = clip
		n.take = loaded[offset]
		n.db = clampf(float(row[9]), -90., 0.)
		if n.seat in [30, 31] and n.kind in [8, 9]:
			n.db = minf(0., n.db + BONGO_DB)
		n.gate = n.start + maxf(.01, float(row[10]))
		# A recorded bend can span several tied notes. Older books stored
		# the first note's gate even though the take runs to the last tie.
		if n.seat in SLIDES and n.style in [3, 4] and size >= (n.end - n.start) * 64000.:
			n.gate = n.end
		n.release = maxf(.01, float(row[11]))
		n.held = bool(row[12])
		n.velocity = clampi(int(row[13]), 1, 127)
		n.beat = quarters_at(n.start)
		n.off = quarters_at(n.end)
		peak = maxi(peak, n.velocity)
		notes.append(n)
		lines[n.seat].append(n)
	for line in lines:
		if line.is_empty():
			return false
	orchestra = true
	_mark_bows()
	return true


func page_file(desk: int, page: int) -> String:
	return library.path_join("%02d-%02d.png" % [desk, page])


func load_book(path: String, use_marimba: bool) -> bool:
	var reader := Reader.new()
	reader.ensemble = true
	if not FileAccess.file_exists(path) or not reader.open(path):
		return false
	arrange(reader, use_marimba)
	return not notes.is_empty()


func arrange(reader: Reader, use_marimba: bool) -> void:
	beats = reader.beats
	marimba = use_marimba
	pedal.clear()
	duration = 0.
	peak = 1
	unisons = 0
	ignored = 0
	notes.clear()
	lines.clear()
	for i in COUNT:
		lines.append([])
	var programs := PackedInt32Array()
	programs.resize(16)
	var held := {}
	for event in reader.events:
		var channel := event.y & 15
		var op := event.y >> 4
		var id := channel * 128 + event.z
		var time := event.x * .001
		if op == 12:
			programs[channel] = event.z
			continue
		if op == 11 and event.z == 64:
			if channel != 9 and programs[channel] in [8, 10]:
				var down := event.w >= 64
				if down != (not pedal.is_empty() and pedal.back().y > 0.):
					pedal.append(Vector2(time, float(down)))
			continue
		if op == 11:
			if channel != 9 and programs[channel] in [8, 10] and not pedal.is_empty() and pedal.back().y > 0.:
				pedal.append(Vector2(time, 0.))
			for k: int in held.keys():
				if k / 128 == channel:
					held[k].end = time
					held.erase(k)
			continue
		var on := op == 9 and event.w > 0
		if held.has(id):
			var last: Note = held[id]
			# Some arrangements double a player's line on the same channel.
			# One lung, one attack. Don't cut it off with a zero-length note.
			if on and time - last.start < .005:
				last.velocity = maxi(last.velocity, event.w)
				peak = maxi(peak, event.w)
				unisons += 1
				continue
			last.end = maxf(last.start + .024, time)
			held.erase(id)
		if not on:
			continue
		var n := Note.new()
		n.key = event.z
		n.start = time
		n.end = time + .35
		n.velocity = event.w
		n.program = -1 if channel == 9 else programs[channel]
		match n.program:
			-1:
				match n.key:
					38, 40: n.seat = SNARE
					51, 59: n.seat = RIDE
					_: n.seat = -1
			8, 10: n.seat = KEYBOARD
			12, 13:
				n.seat = BARS
				marimba = marimba or n.program == 12
			40, 41, 42, 43, 45, 48, 49: n.seat = STRINGS[0]
			46: n.seat = HARP
			57: n.seat = SLIDES[0]
			60: n.seat = HORNS[0]
			66: n.seat = SAXES[0]
			_: n.seat = -1
		if n.seat < 0 or (n.seat == BARS and (n.key < 53 or n.key > 89)) \
				or (n.seat == KEYBOARD and (n.key < CELESTA_LOW or n.key > CELESTA_HIGH)):
			ignored += 1
			continue
		held[id] = n
		notes.append(n)
		peak = maxi(peak, n.velocity)
	notes.sort_custom(func(a: Note, b: Note):
		return a.key < b.key if a.start == b.start else a.start < b.start)
	for n in notes:
		match n.program:
			40, 41, 42, 43, 45, 48, 49:
				n.seat = _choose(n, STRINGS, [28, 36, 48, 55, 55, 55, 55], [36, 45, 54, 59, 63, 67, 73])
			57: n.seat = _choose(n, SLIDES, [28, 34, 34], [37, 49, 60])
			60: n.seat = _choose(n, HORNS, [0, 0, 0, 0], [56, 62, 67, 75])
			66: n.seat = _choose(n, SAXES, [0, 0, 0], [66, 73, 57])
		lines[n.seat].append(n)
		duration = maxf(duration, n.end)
		# Preserve the written release before assigning acoustic decays.
		n.beat = quarters_at(n.start)
		n.off = quarters_at(n.end)
	# Sustain holds the sound, never the key or its printed duration.
	if not pedal.is_empty():
		if pedal.back().y > 0.:
			pedal.append(Vector2(maxf(duration, pedal.back().x) + .15, 0.))
		for n: Note in lines[KEYBOARD]:
			# Count pedal edges at or before the release, including
			# a new depression exactly on the key-up.
			var j := pedal.bsearch(Vector2(n.end, 2.))
			if j % 2:
				n.gate = pedal[j].x
				duration = maxf(duration, n.gate)
	measures = maxi(1, ceili((quarters_at(duration) - .01) / 4.))
	_mark_bows()


func quarters_at(time: float) -> float:
	var first := 0
	var limit := beats.size()
	while first + 1 < limit:
		var mid := (first + limit) / 2
		if beats[mid].x <= time:
			first = mid
		else:
			limit = mid
	var mark := beats[first]
	return mark.y + (time - mark.x) / mark.z


# Inverse of quarters_at. A conductor sets a real quarter-note pulse,
# even across a written tempo change in the middle of a beat.
func seconds_at(beat: float) -> float:
	var first := 0
	var limit := beats.size()
	while first + 1 < limit:
		var mid := (first + limit) / 2
		if beats[mid].y <= beat:
			first = mid
		else:
			limit = mid
	var mark := beats[first]
	return mark.x + (beat - mark.y) * mark.z


# Choose one bowing across the section for shared attacks. A desk playing
# its own rhythm alternates from its previous stroke. Retake after a rest.
func _mark_bows() -> void:
	var previous := {}
	var chord: Array[Note] = []
	for n in notes:
		if n.seat not in STRINGS or n.program == 45 or (orchestra and n.seat in [4, 9]):
			continue
		if not chord.is_empty() and n.start - chord[0].start > .018:
			_stroke(chord, previous)
			chord.clear()
		chord.append(n)
	_stroke(chord, previous)


func _stroke(chord: Array[Note], previous: Dictionary) -> void:
	var votes := 0
	for n in chord:
		var last: Note = previous.get(n.seat)
		if last and n.start - last.end < .32:
			votes -= last.bow
	for n in chord:
		n.bow = -1 if votes < 0 else 1
		previous[n.seat] = n


# An available chair in range first, then the player nearest in register.
# Keep the same player on a run unless the next note would overlap.
func _choose(n: Note, seats: Array, low: Array, centre: Array) -> int:
	var best := INF
	var selected := 0
	for i in seats.size():
		var seat: int = seats[i]
		var distance := absf(n.key - centre[i])
		if n.key < low[i]:
			distance += 500.
		var line := lines[seat]
		if not line.is_empty():
			var prev: Note = line.back()
			if prev.end > n.start + .004:
				distance += 1000. + 100. * (prev.end - n.start)
			elif n.start - prev.end < .22:
				distance -= maxf(0., 6. - absf(prev.key - n.key) * .7)
		if distance < best:
			best = distance
			selected = seat
	return selected
