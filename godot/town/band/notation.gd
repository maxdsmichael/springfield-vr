# The two editions share one set of voices, including ties across a turn.
# Durations are in sixtieths of a beat to represent both fours and fives.
extends RefCounted
const Parts := preload("res://town/band/parts.gd")
const Ink := preload("res://town/band/engraving_ink.gd").INK
const CONDUCTOR := Parts.COUNT
const ORDER := [2, 11, 14, 13, 12, 10, 3, 17, 16, 15, 7, 18, 19, 21, 20, 9, 0, 1, 4, 5, 6, 8]
const TITLES := ["Violin 2", "Violin 3", "Tenor Saxophone 1 in Bb", "Horn 4 in F",
		"Violin 4", "Viola", "Cello", "Snare Drum", "Double Bass", "Violin 1",
		"Horn 3 in F", "Tenor Saxophone 2 in Bb", "Horn 2 in F", "Horn 1 in F",
		"Tenor Saxophone 3 in Bb", "Trombone 3", "Trombone 2", "Trombone 1",
		"Ride Cymbal", "Xylophone", "Harp", "Celesta", "Full Score"]
const SHORT := ["Vln. 2", "Vln. 3", "T. Sax. 1", "Hn. 4", "Vln. 4", "Vla.", "Vc.", "Sn. Dr.",
		"Db.", "Vln. 1", "Hn. 3", "T. Sax. 2", "Hn. 2", "Hn. 1", "T. Sax. 3",
		"Tbn. 3", "Tbn. 2", "Tbn. 1", "Ride", "Xyl.", "Hp.", "Cel."]
const STEP := [0, 0, 1, 2, 2, 3, 3, 4, 5, 5, 6, 6]
const SIGN := [0, 1, 0, -1, 0, 0, 1, 0, -1, 0, -1, 0]
const BAR := 240
const PART := Vector2i(84, 112)
const SCORE := Vector2i(204, 236)

class Event:
	var heads: Array[Parts.Note] = []
	var tick := 0
	var end := 0
	var mark := ""
	var dynamic := ""
	var roll := false

var score: Parts
var voices: Array[Array] = []
var fives := {}
var bars_on_part: Array[Array] = []
var spreads: Array[PackedFloat32Array] = []
var _limits: Array[PackedInt32Array] = []
var _page := PackedStringArray()
var _signs := {}
var _seat: int
var _top: int
var _staff_y: float
var _low_keys := false
var _full: bool
var _beam: Array[Vector4] = []


func read(parts: Parts) -> void:
	score = parts
	# Celesta sounds an octave higher than written. A single low
	# keyboard line reads more clearly in bass clef in both books.
	var pitches := 0
	var keyboard := score.lines[Parts.KEYBOARD]
	for n: Parts.Note in keyboard:
		pitches += n.key
	_low_keys = not keyboard.is_empty() and pitches < 72 * keyboard.size()
	voices.clear()
	bars_on_part.clear()
	spreads.clear()
	_limits.clear()
	fives.clear()
	for seat in Parts.COUNT:
		var bars := []
		for bar in parts.measures:
			bars.append([])
		voices.append(bars)
		var line := score.lines[seat]
		for n: Parts.Note in line:
			var beat := roundi(n.beat * 60.)
			if seat != Parts.HARP and absi(beat - roundi(beat / 15.) * 15) > 4:
				fives[Vector2i(seat, beat / 60)] = true
		var events: Array[Event] = []
		var last_mark := ""
		for n: Parts.Note in line:
			var tick := _snap(seat, n.beat)
			var end := _snap(seat, n.off)
			var prev: Event = events.back() if not events.is_empty() else null
			# A spread chord shares a release. Write all its heads and a
			# roll sign while the performance retains the actual offsets.
			if prev and (tick == prev.tick or (seat == Parts.HARP and end == prev.end and tick - prev.tick <= 36)):
				prev.heads.append(n)
				prev.roll = prev.roll or tick != prev.tick
				prev.end = maxi(prev.end, end)
				continue
			if prev:
				prev.end = mini(prev.end, tick)
			var e := Event.new()
			e.tick = tick
			e.end = maxi(tick + _grid(seat, tick), end)
			e.heads.append(n)
			if seat in Parts.STRINGS:
				var mark := "pizz." if n.program == 45 else "arco"
				if mark != last_mark:
					e.mark = mark
					last_mark = mark
			# Velocity indicates relative strength. Mark phrase entries,
			# leaving individual accents and changes to the performance.
			if not prev or tick - prev.end >= 4 * 60:
				var v := n.velocity / float(score.peak)
				e.dynamic = "p" if v < .45 else ("mp" if v < .67 else ("mf" if v < .88 else "f"))
			events.append(e)
		for event in events:
			for b in range(event.tick / BAR, mini(score.measures, (event.end - 1) / BAR + 1)):
				bars[b].append(event)
		_layout(seat)
	var podium := PackedFloat32Array()
	for bar in range(0, score.measures, 8):
		podium.append(float(4 * bar))
	spreads.append(podium)


# The harp should have its entrance in view, even during a long wait.
# Only the parts condense empty bars. The full score keeps every column.
func _layout(seat: int) -> void:
	var cells := []
	var bars := voices[seat]
	var bar := 0
	while bar < score.measures:
		var end := bar + 1
		if bars[bar].is_empty():
			while end < score.measures and bars[end].is_empty():
				end += 1
		cells.append(Vector2i(bar, end - bar))
		bar = end
	bars_on_part.append(cells)
	var starts := PackedFloat32Array()
	var limits := PackedInt32Array()
	var pairs := ceili(cells.size() / 32.)
	for i in pairs:
		var slot := 2 * floori(i * cells.size() / (2. * pairs))
		limits.append(slot)
		starts.append(float(cells[slot].x * 4))
	limits.append(cells.size())
	_limits.append(limits)
	spreads.append(starts)


func _grid(seat: int, tick: int) -> int:
	return 12 if fives.has(Vector2i(seat, tick / 60)) else 15


func _snap(seat: int, q: float) -> int:
	var step := _grid(seat, roundi(q * 60.))
	return roundi(q * 60. / step) * step


func title(seat: int) -> String:
	return "Marimba" if seat == Parts.BARS and score.marimba else TITLES[seat]


func written(seat: int, pitch: int) -> int:
	if seat in Parts.SAXES:
		return pitch + 14
	if seat in Parts.HORNS:
		return pitch + 7
	if seat == 8:
		return pitch + 12
	if seat == Parts.KEYBOARD or (seat == Parts.BARS and not score.marimba):
		return pitch - 12
	return pitch


func _glyph(id: String, x: float, y: float, size := 1.) -> void:
	_page.append('<path transform="translate(%.3f %.3f) scale(%.7f)" d="%s"/>' % [x, y, size * .004, Ink[id][1]])


func _type(label: String, x: float, y: float, size: float, align := 0.) -> void:
	var scale := size / 1000.
	for c in label:
		x -= Ink[c][0] * scale * align
	for c in label:
		if c != " ":
			_glyph(c, x, y, size * .25)
		x += Ink[c][0] * scale


func _line(x: float, y: float, w: float, h: float, weight := .12) -> void:
	_page.append('<path stroke="black" stroke-width="%.3f" d="M%.3f %.3fl%.3f %.3f"/>' % [weight, x, y, w, h])


func _tie(x: float, y: float, span: float, side: float) -> void:
	_page.append('<path d="M%.2f %.2fq%.2f %.2f %.2f 0q%.2f %.2f %.2f 0"/>' % [
			x, y, span * .5, side * 1.28, span, -span * .5, side * .88, -span])


func _header(seat: int, page: int, width: float) -> void:
	_type("SPRINGFIELD  /  SCHOOL ORCHESTRA", 3, 3.4, 1.42)
	_type("%02d" % (page + 1), width - 3, 3.5, 2., 1.)
	_line(3, 4.7, width - 6, 0, .16)
	_type(title(seat), width * .5, 9., 3.8, .5)
	_type("4/4", width - 3, 8.7, 1.7, 1.)
	_glyph("black", 3, 8.4, .86)
	_line(3.95, 8.4, 0, -2.7)
	_line(4.6, 7.7, 1.1, 0)
	_line(4.6, 8.2, 1.1, 0)
	_type(str(roundi(60. * score.quarters_at(.01) * 100.)), 6.3, 8.7, 1.75)


func sheet(seat: int, page: int, resolution := 10) -> Image:
	_full = seat == CONDUCTOR
	var size := SCORE if _full else PART
	_page.clear()
	_page.append('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d"><rect width="100%%" height="100%%" fill="white"/>' % [
			size.x * resolution, size.y * resolution, size.x, size.y])
	_header(seat, page, size.x)
	if _full:
		var lines := _staff_positions(page)
		for row in ORDER.size():
			var y := lines[row]
			var id: int = ORDER[row]
			var label: String = "Mar." if id == Parts.BARS and score.marimba else SHORT[id]
			_type(label, 12., y + 2.6, 1.92, 1.)
			_system(id, page * 4, y, 13.5, size.x - 3., 4, row == 0)
			if row > 0 and row not in [3, 7, 10, 14, 15]:
				_line(13.5, lines[row - 1] + 4., 0, y - lines[row - 1] - 4.)
	else:
		var start := _limits[seat][page / 2]
		var count := _limits[seat][page / 2 + 1] - start
		# A one-page part goes opposite its flyleaf. Balance longer
		# spreads across the fold, with at most eight systems per side.
		var split := 0 if count <= 16 else 2 * ceili(count / 4.)
		if page % 2:
			start += split
			count -= split
		else:
			count = split
		if not count:
			_cover(seat)
		else:
			var step := minf(17., 100. / ceili(count * .5))
			for j in range(0, count, 2):
				_system(seat, start + j, 15.3 + (j / 2) * step, 3., size.x - 3., mini(2, count - j), true)
	_page.append('</svg>')
	var img := Image.new()
	if img.load_svg_from_string("".join(_page)) != OK:
		push_error("Cannot typeset the school music")
		return null
	img.convert(Image.FORMAT_R8)
	img.generate_mipmaps()
	return img


func _bass(seat: int) -> bool:
	return seat in [6, 8, 15, 16, 17] or (seat == Parts.KEYBOARD and _low_keys)


# Reserve space for low xylophone figures and high brass/sax ledger
# lines on the pages where they occur. Keep the bar lines aligned.
func _staff_positions(page: int) -> PackedFloat32Array:
	var rows := PackedFloat32Array()
	var y := 15.4
	for id: int in ORDER:
		var above := 0.
		var below := 0.
		_seat = id
		_top = 26 if _bass(id) else (32 if id == 5 else 38)
		for bar in range(page * 4, mini(score.measures, page * 4 + 4)):
			for e: Event in voices[id][bar]:
				for n in e.heads:
					var line := _position(written(id, n.key)) * .5
					above = maxf(above, -line + (1.4 if n.bow else .6) - 1.6)
					below = maxf(below, line + (1.9 if e.mark or e.dynamic else .6) - 5.)
		y += above
		rows.append(y)
		y += 9.3 + below
	var spare := 233. - y
	for i in rows.size():
		rows[i] += spare * i / (rows.size() - 1)
	return rows


func _cover(seat: int) -> void:
	var clef := "treble"
	if _bass(seat):
		clef = "bass"
	elif seat == 5:
		clef = "alto"
	elif seat in [Parts.SNARE, Parts.RIDE]:
		clef = "perc"
	for side: int in [-1, 1]:
		_line(42 + side * 37, 13, 0, 94, .24)
		_line(42 + side * 36.4, 13.5, 0, 93, .1)
	for h: float in [13., 13.5, 106.5, 107.]:
		_line(5, h, 74., 0, .2)
	_type("SPRINGFIELD", 42, 32, 5., .5)
	_type("SCHOOL   ORCHESTRA", 42, 38, 2., .5)
	_line(29., 43., 26., 0.)
	_glyph(clef, 42. - float(Ink[clef][0]) * .007, 62., 3.5)
	_line(29., 77., 26., 0.)
	_type(title(seat), 42., 86., 3.35, .5)
	_type("ORCHESTRAL   PARTS", 42., 98., 1.45, .5)


func _system(seat: int, bar: int, y: float, left: float, right: float, count: int, numbers: bool) -> void:
	_seat = seat
	_staff_y = y
	for j in 5:
		_line(left, y + j, right - left, 0, .135)
	_line(left, y, 0, 4)
	_top = 38
	if _bass(seat):
		_top = 26
		_glyph("bass", left + .5, y + 1.)
	elif seat == 5:
		_top = 32
		_glyph("alto", left + .5, y + 2.)
	elif seat in [Parts.SNARE, Parts.RIDE]:
		_glyph("perc", left + .8, y + 2.)
	else:
		_glyph("treble", left + .5, y + 3.)
	var first := left + 4.5
	if bar == 0:
		_glyph("four", first, y + 1.)
		_glyph("four", first, y + 3.)
		first += 2.55
	var width := (right - first) / count
	for i in count:
		var x := first + width * i
		var cell := Vector2i(bar + i, 1) if _full else Vector2i(bars_on_part[seat][bar + i])
		if numbers and cell.x < score.measures:
			_type(str(cell.x + 1), x - .32, y - 2.61, 1.32)
		if cell.y > 1:
			_type(str(cell.y), x + width * .5, y - .48, 2.1, .5)
			_line(x + width * .28, y + 2., width * .44, 0, .88)
			for end: float in [.28, .72]:
				_line(x + width * end, y + 1., 0, 2., .19)
		elif cell.x < score.measures:
			_measure(cell.x, x + 1.59, width - 2.18)
		if cell.x + cell.y == score.measures:
			_line(x + width - 1., y, 0, 4, .17)
			_line(x + width - .33, y, 0, 4, .55)
		else:
			_line(x + width, y, 0, 4, .16)


func _measure(bar: int, left: float, width: float) -> void:
	var events: Array = voices[_seat][bar]
	var y := _staff_y
	if events.is_empty():
		_glyph("r1", left + width * .5 - .9, y + 1.)
		return
	_signs.clear()
	var tick := bar * BAR
	var limit := tick + BAR
	var i := 0
	while tick < limit:
		while i < events.size() and events[i].end <= tick:
			i += 1
		var event: Event = events[i] if i < events.size() else null
		var rest := event == null or event.tick > tick
		var until := limit if not event else mini(limit, event.tick if rest else event.end)
		var step := _grid(_seat, tick)
		var remain := until - tick
		var offset := tick % 60
		if offset or step == 12:
			remain = mini(remain, 60 - offset)
		elif remain < 120 and remain != 90:
			remain = mini(remain, 60)
		elif tick % 120 and remain < 180:
			remain = mini(remain, 60)
		var value := 1
		for length: int in [16, 12, 8, 6, 4, 3, 2]:
			if length * step <= remain:
				value = length
				break
		var x := left + width * (tick % BAR) / BAR
		var span := width * value * step / BAR
		if step == 12 and not offset:
			_type("5", x + width * .125, y - 1.95, 1.27, .5)
			for side: int in [-1, 1]:
				_line(x + width * .125 + side, y - 2.4, side * (width * .125 - 1.3), 0, .1)
		if rest:
			_finish_beam()
			var symbol := "r2" if value >= 8 else ("r4" if value >= 4 else ("r8" if value >= 2 else "r16"))
			_glyph(symbol, x + .1, y + 2.)
			if value in [3, 6, 12]:
				_dot(x + 1.68, y + 1.5)
		else:
			_chord(event, tick, value, x, span, tick + value * step)
		tick += value * step
		if not tick % 60:
			_finish_beam()
	_finish_beam()


func _dot(x: float, y: float) -> void:
	_page.append('<circle cx="%.2f" cy="%.2f" r=".183"/>' % [x, y])


func _position(key: int) -> int:
	if _seat == Parts.SNARE:
		return 3
	if _seat == Parts.RIDE:
		return -2
	return _top - ((key / 12 - 1) * 7 + STEP[key % 12])


func _chord(e: Event, tick: int, value: int, x: float, span: float, end: int) -> void:
	var low := -100
	var high := 100
	var origin := _staff_y
	var first := e.heads[0]
	for n in e.heads:
		var pitch := written(_seat, n.key)
		var pos := _position(pitch)
		var y := origin + pos * .5
		low = maxi(low, pos)
		high = mini(high, pos)
		var sign_value: int = SIGN[pitch % 12]
		if _seat not in [Parts.SNARE, Parts.RIDE] and sign_value != _signs.get(pos, 0):
			_glyph(["natural", "sharp", "flat"][sign_value], x - 1.09, y, .83)
			_signs[pos] = sign_value
		for ledger in range(-2, pos - 1, -2):
			_line(x - .25, origin + ledger * .5, 1.69, 0, .15)
		for ledger in range(10, pos + 1, 2):
			_line(x - .25, origin + ledger * .5, 1.69, 0, .15)
		var head := "whole" if value == 16 else ("half" if value >= 8 else "black")
		_glyph("cross" if _seat == Parts.RIDE else head, x, y)
		if value in [3, 6, 12]:
			_dot(x + 1.61, y if pos % 2 else y - .5)
		if end < e.end:
			var side := 1. if pos >= 4 else -1.
			_tie(x + .94, y + side * .45, maxf(.92, span - 1.), side)
		if tick > e.tick and tick % BAR == 0:
			_tie(x - 1.32, y + .5, 1.41, 1.)
	if e.roll and tick == e.tick:
		for j in range(high, low + 1):
			_line(x - 1.42 + (j % 2) * .19, origin + j * .5, .19 if j % 2 == 0 else -.19, .5, .15)
	if tick == e.tick:
		if e.mark:
			_type(e.mark, x, origin + maxf(6.6, low * .5 + 1.9), 1.55)
		if e.dynamic and not e.mark:
			var y := origin + maxf(6.65, low * .5 + 1.9)
			if e.dynamic.begins_with("m"):
				_glyph("mezzo", x - .55, y, .72)
			_glyph("forte" if e.dynamic.ends_with("f") else "piano", x + (.65 if e.dynamic.length() == 2 else 0.), y, .72)
		if first.bow:
			_glyph("down" if first.bow > 0 else "up", x, origin + minf(-1.32, high * .5 - .65), .81)
	if value >= 4:
		_finish_beam()
		if value < 16:
			var up := low + high > 8
			var at := origin + .5 * (low if up else high)
			_line(x + (1.12 if up else .06), at, 0, (-1. if up else 1.) * (3.4 + (low - high) * .5), .132)
	else:
		_beam.append(Vector4(x, origin + (low + high) * .25, value, (low - high) * .25))


func _finish_beam() -> void:
	if _beam.is_empty():
		return
	var mean := 0.
	for pt in _beam:
		mean += pt.y - _staff_y
	var up := mean > 2. * _beam.size()
	var dir := -1. if up else 1.
	var dx := 1.12 if up else .06
	var a := _beam[0]
	var b := _beam[-1]
	var rise := clampf(b.y - a.y, -.72, .72)
	var slope := rise / maxf(.01, b.x - a.x)
	var level := a.y + dir * 3.3
	for pt in _beam:
		var line := pt.y + dir * (3.1 + pt.w) - slope * (pt.x - a.x)
		level = minf(line, level) if up else maxf(line, level)
	for j in _beam.size():
		var pt := _beam[j]
		var top := level + slope * (pt.x - a.x)
		_line(pt.x + dx, pt.y - dir * pt.w, 0, top - pt.y + dir * pt.w, .132)
		if _beam.size() == 1:
			_glyph(("f" if up else "g") + ("16" if pt.z == 1 else "8"), pt.x + dx, top)
		elif pt.z == 1:
			var next := j + 1 < _beam.size() and _beam[j + 1].z == 1
			if next or not (j and _beam[j - 1].z == 1):
				var run := _beam[j + 1].x - pt.x if next else (1. if j == 0 else -1.)
				_line(pt.x + dx, top - .78 * dir, run, slope * run, .4)
	if _beam.size() > 1:
		_line(a.x + dx, level, b.x - a.x, rise, .47)
	_beam.clear()
