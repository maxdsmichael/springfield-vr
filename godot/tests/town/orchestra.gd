# The private mixed-meter book is optional. Use --band-play and a
# fixed 72 Hz clock. Drive the cork through the same path as a hand.
extends "res://tests/town/conductor.gd"


const Wind := preload("res://town/band/wind_player.gd")
const Fingers := Wind.Fingers
const Chair := Concert.Chair


func _hardware(seats: Dictionary) -> void:
	# Use the actual part to exercise repeated low notes. Sample the
	# centre of the ring in the trumpet frame, before breathing motion.
	for i in [26, 27, 28]:
		var player: Wind = seats[i]
		var counts := Vector2i.ZERO
		var ring := Wind.W.THIRD_RING
		var reach := player.third.mesh.get_aabb()
		_check(reach.has_point(ring) and reach.has_point(Vector3(.012, .008, .079)), "ring and crook")
		for n: Parts.Note in player.line:
			player.move(n.start, 1. / 72., 1., 0.)
			var travel := (player.third.transform * ring) - ring
			var pull := .023 if n.key == 59 else (.013 if n.key == 60 else 0.)
			_check(travel.is_equal_approx(Vector3.BACK * pull), "third slide position on attack")
			if n.key == 59:
				counts.x += 1
			if n.key == 60:
				counts.y += 1
		var expected: Vector2i = [Vector2i.ZERO, Vector2i(6, 2), Vector2i(0, 5)][i - 26]
		_check(counts == expected, "low C sharp and D in the part")
		player.reset()
		_check(player.third.position.is_zero_approx(), "slide home after reset")
	var sax: Chair = seats[2]
	for n: Parts.Note in sax.line:
		sax.move(n.start, .03, 1.)
		for j in sax.keys.size():
			var pin := sax._sax_pins[j]
			_check((sax.keys[j].transform * pin).distance_to(pin) < .00001, "sax axle")
		var body := Vector3(-.033, .758, .003)
		var neck := Vector3(-.074, .990, 0)
		_check(((sax.keys[14].transform * body).x < body.x - .002) == (n.key >= 60 and n.key < 67),
				"sax body vent")
		_check(((sax.keys[6].transform * neck).y > neck.y + .002) == (n.key >= 67), "sax neck vent")
	sax.reset()
	var bassoon: Wind = seats[24]
	var pad := Wind.Keywork.WHISPER_SEAT
	for press: int in [0, Fingers.WHISPER]:
		bassoon.action.move(bassoon.keys, press, .03)
		var distance := (bassoon.keys[6].transform * pad).distance_to(pad)
		_check((distance < .0001) == (press != 0), "whisper pad seats on bocal")
	bassoon.reset()
	_check(band.harp.discs.instance_count == 94, "paired harp forks")
	for j in 47:
		var anchor: Vector3 = band.harp.anchors[j]
		var axle: Vector3 = band.harp.axles[j * 2]
		_check(absf(anchor.x - axle.x) < .00001 and anchor.z > axle.z and anchor.z < axle.z + .006,
				"harp wire between prongs")


func _players() -> void:
	var seats := {}
	for wind in band.orchestra.winds:
		seats[wind.seat] = wind
	for chair in band.chairs:
		seats[chair.seat] = chair
	var sax: Chair = seats[2]
	_hardware(seats)
	var table := sax.keys[12].mesh.get_aabb()
	_check(table.position.y > .46 and table.end.y < .54, "G sharp cup stays on its stack")
	var flute: Wind = seats[4]
	var piccolo: Wind = seats[9]
	var oboe: Wind = seats[11]
	var clarinet: Wind = seats[22]
	var trumpet: Wind = seats[27]
	_check((flute.fingering(66) & 63) == 39, "flute F sharp uses the right ring finger")
	_check((flute.fingering(74) & 63) == 62 and (flute.fingering(62) & 63) == 63, "flute D vents")
	_check(piccolo.fingering(86) == flute.fingering(74), "piccolo octave")
	_check((oboe.fingering(74) & Fingers.HALF) != 0, "oboe half hole")
	_check(clarinet.fingering(69) == (Fingers.T | Fingers.REG | Fingers.LOW_E | 63), "long B")
	_check(trumpet.fingering(59) == 7 and trumpet.fingering(60) == 5, "low C sharp and D")
	_check(trumpet.fingering(70) == 0 and trumpet.fingering(72) == 1, "upper C and D")
	_check(Chair.fingering(Chair.HORN, 61) == 14, "thumb 23 on written A flat")
	_check(Chair.valves(35) == 3 and Chair.valves(39) == 1 and Chair.valves(40) == 0,
			"bass trombone attachment change")
	for shift in 7:
		var reach := Chair.extension(46 - shift)
		_check(absf(12. * log(1. + reach / 1.37) / log(2.) - shift) < .001, "slide length")
	_check(Chair.extension(67) == Chair.extension(55), "fourth position G")
	for i in Parts.SLIDES:
		var bone: Chair = seats[i]
		for n: Parts.Note in bone.line:
			bone.move(n.start, .04, 1.)
			_check(absf(bone.slide.position.z - Chair.extension(n.key)) < .0001, "slide lands at attack")
			if n.style in [3, 4]:
				_check(is_equal_approx(n.gate, n.end), "bend lasts through the tie")
		bone.reset()
	for i in [0, 1, 6]:
		var strings: Chair = seats[i]
		var last: Parts.Note
		for n: Parts.Note in strings.line:
			if last and is_equal_approx(last.start, n.start):
				strings.move(n.start, .02, 1.)
				var action := strings.strings
				_check(action.second >= 0 and action.second + 1 == action.stopped, "double stop")
			last = n
		strings.reset()
	var lead: Wind = seats[26]
	_check(lead.mutes.size() == 1 and trumpet.mutes.size() == 2, "straight and cup mutes")
	if not lead.mutes.is_empty():
		var mute: Wind.Mutes = lead.mutes[0]
		var base := mute.floor_pose * (Vector3.BACK * Wind.Mutes.BASE)
		_check(absf(base.y) < .0001, "mute rests on floor")
		for bar in [8, 9, 10, 11, 12, 13, 14]:
			lead.move(band.score.seconds_at((bar - 1) * 4. + .5), .03, 1., 0.)
			_check(mute.prop.position.is_equal_approx(lead.body.transform * mute.bell), "mute held through rest")
		lead.move(band.score.seconds_at(65.), .03, 1., 0.)
		_check(mute.prop.transform.is_equal_approx(mute.floor_pose), "return mute after phrase")
		lead.reset()
		_check(mute.current == 0 and mute.prop.transform.is_equal_approx(mute.floor_pose), "mute reset")
	_check(band.harp.anchors.size() == 47 and band.harp.feet.size() == 7, "pedal harp")


func _timpani() -> void:
	var set_up := band.players.timpani
	_check(set_up != null, "three playable timpani")
	if not set_up:
		return
	for n: Parts.Note in band.score.lines[18]:
		var i := n.bowl
		_check(i >= 0 and i < 3, "timpani head")
		if i < 0 or i > 2:
			continue
		var distance := n.contact.distance_to(set_up.CENTRES[i])
		var radius: float = set_up.RADII[i]
		_check(distance > .66 * radius and distance < .75 * radius, "near-edge stroke")
		var speaker := band.players.outputs[set_up.outputs[i]]
		_check(speaker.position.is_equal_approx(set_up.points[i]), "sound on the struck head")
		set_up.advance(n.start - .03)
		_check(is_equal_approx(set_up.pitch(i), n.key), "settled before contact")
		var hz := set_up.centre_hz(i) * set_up.ratio[i]
		_check(absf(hz - 440. * pow(2., (n.key - 69) / 12.)) < .001, "sounding pitch")
		if set_up.cursor < set_up.changes.size() and set_up.bowls[set_up.cursor] == i:
			_check(set_up.changes[set_up.cursor].x >= n.gate + n.release - .001, "leave ringing head alone")
	set_up.reset()
	for i in 3:
		var heel := set_up.pedals[i].basis * Vector3.FORWARD
		var ratio := set_up.ratio[i]
		set_up.tune(i, set_up.initial[i] + 1)
		_check((set_up.pedals[i].basis * Vector3.FORWARD).y > heel.y, "heel up raises pitch")
		_check(is_equal_approx(set_up.ratio[i] / ratio, pow(2., 1. / 12.)), "pedal semitone")
	set_up.reset()


func _score_checks() -> void:
	_timpani()
	var score := band.score
	_check(score.measures == 65 and score.patterns.size() == 258, "written bar lengths")
	_check(band.folios.books.size() == 34 and band.players.sources.size() == 33, "all desks")
	var allocation := {}
	for group: Array in band.sections.groups:
		for i: int in group:
			_check(not allocation.has(i), "duplicate section")
			allocation[i] = true
	for i in 33:
		_check(allocation.has(i) and not score.lines[i].is_empty(), "scored player %d" % i)
		_check(band.folios.books[i].name == score.titles[i], "page title %d" % i)
		_check(band.folios.spreads[i].size() == 2, "two spreads per desk")
	_check(score.patterns.slice(152, 162) == PackedInt32Array([0, 2, 3, 0, 2, 3, 0, 1, 2, 3]), "three into four")
	_check(band.folios.spreads[33].size() == 5, "ten full score pages")
	for q in 258:
		var period := 60. / (165 if q < 198 else (115 if q < 238 else 160))
		_check(absf(score.periods[q] - period) < .00001, "quarter at %d" % q)
		_check(absf(score.quarters_at(score.seconds_at(q)) - q) < .0001, "invert clock")
	var last := {}
	for n in score.notes:
		if n.beat > 253.99:
			last[roundi(n.beat * 2.)] = true
			_check(n.gate < score.seconds_at(256.) + .001, "release into rest")
	_check(last.keys() == [508, 509, 510, 511], "last four eighths and a half rest")
	for p in band.percussion:
		var n: Parts.Note = p.sticks[0].line[0]
		p.head.position.y = -.22
		_check(not p._touch(n.contact + Vector3.UP * .05, n.contact, n), "moved drum misses")
		p.head.position.y = 0.


func _ensemble() -> void:
	hand = app.player.left
	free = app.player.right
	app.grabber.squeeze = func(c, _threshold): return c == hand and band.baton.holder == hand
	app.grabber.trigger = func(c): return c == free and cue
	band.invite()
	hand.global_position = band.baton.part.to_global(Concert.Baton.CORK.get_center())
	app.grabber.take(hand, band.baton)
	_ready_pose()
	_down()
	var pulse := band.pulse
	var score := band.score
	var cards := {}
	var gain := 0.
	var paused_once := false
	# Around each written change use the actual score period. Also
	# broaden a phrase and then accelerate through the same tempo mark.
	for q in range(1, 260):
		if pulse.state != Pulse.PLAY:
			break
		var frames := roundi(score.periods[mini(q - 1, 257)] * 72.)
		if q >= 14 and q < 45:
			frames = 39
		if q >= 45 and q < 67:
			frames = 21
		for i in frames:
			var beat := minf(257.54, q - 1. + (i + 1.) / frames)
			_tip(PATTERN[0] + Pulse.trace(beat, score.patterns))
			cue = q >= 19 and q < 33
			var up := .236 if q > 21 else 0.
			var origin: Vector3 = app.head.global_position + band.global_basis * Vector3(.31, up - .32, -.31)
			free.look_at_from_position(origin, band.players.sources[20].global_position)
			await get_tree().process_frame
			cards[band._card] = true
			if cue:
				gain = maxf(gain, band.players.level[20] - band.players.level[1])
			if pulse.state != Pulse.PLAY:
				break
		if q == 24:
			_check(pulse.period > .49, "broaden the phrase")
		if q == 55:
			_check(pulse.period < .323, "respond to a faster hand")
		if q in [153, 156, 159, 199, 239]:
			print("PULSE q=", q, " phase=", pulse.phase, " accepted=", pulse.accepted, " period=", pulse.period)
			_check(absf(pulse.period - score.periods[q]) < .049, "new tempo on downbeat %d" % (q - 1))
			_check(absf(pulse.phase - q) < .39, "no skip or extra beat at %d" % q)
		if q == 155:
			var place := band.elapsed
			band.toggle()
			await _frames(12)
			paused_once = is_equal_approx(band.elapsed, place)
			band.toggle()
	print("ORCHESTRA counts ", pulse.accepted, " state ", pulse.state, " phase ", pulse.phase,
			" gain ", gain, " cue cards ", cards, " plays ", band.players.played, " drops ", band.players.dropped)
	_check(gain > 4., "harp responds to free hand")
	_check(paused_once, "pause in three")
	_check(pulse.state == Pulse.CUT and pulse.accepted == 258, "258 beats plus release")
	_check(cards.size() == band._cards.size() - 1, "all meter and tempo cues")
	_check(band.players.sounding.is_empty(), "quiet final beats")
	for i in band.folios.books.size():
		_check(band.folios._offset[i] == (8 if i == 33 else 2), "last spread %d" % i)
	_check(band.players.played == score.notes.size() and not band.players.dropped, "all attacks")
	for p in band.percussion:
		print("CONTACT ", p.seat, " ", p.hits, " miss ", p.misses)
		_check(p.hits == score.lines[p.seat].size() and p.misses == 0, "physical contacts")
	if pulse.state == Pulse.CUT:
		for i in 21:
			_tip(Vector2(.13 - .023 * i, -.12))
			await get_tree().process_frame
		await _frames(107)
		_check(not band.active and not band.is_processing(), "bow and sleep")
	app.grabber.release(hand)
	band.stop()


func _keyboard_show() -> void:
	_key(KEY_B)
	await _frames(4)
	_key(KEY_UP)
	await _frames(40)
	_key(KEY_UP)
	await _frames(26)
	var p := band.pulse
	if not p:
		_check(false, "keyboard invitation")
		return
	var score := band.score
	for q in score.patterns.size():
		_key(band.desktop.ARROWS[score.patterns[q]])
		await _frames(roundi(72. * score.periods[q]))
		if p.state == Pulse.LOST or p != band.pulse:
			_check(false, "lost keyboard pattern at %d" % q)
			break
		if q in [152, 155, 158, 198, 238]:
			print("KEY q=", q, " phase=", p.phase, " accepted=", p.accepted, " period=", p.period)
			_check(p.accepted == q + 1, "keyboard transition %d" % q)
	await _frames(6)
	print("KEYBOARD beats ", p.accepted, " count ", band.players.played, " state ", p.state)
	_check(p.accepted == 258 and p.state == Pulse.CUT, "keyboard through rest")
	_check(band.players.played == score.notes.size() and band.players.dropped == 0, "keyboard complete book")
	_key(KEY_LEFT)
	await _frames(114)
	_check(not band.active and not band.pulse, "keyboard cutoff and bow")
	band.stop()


func run(town: Node) -> void:
	app = town
	band = app.band
	await _frames(10)
	if band.score.orchestra and band.active:
		_score_checks()
		_players()
		await _desktop()
		band.stop()
		await _frames(6)
		await _ensemble()
		await _frames(8)
		app.grabber.squeeze = func(c, _threshold): return c == app.player.right and band.desktop.active
		await _keyboard_show()
	else:
		_check(false, "a local orchestra library and --band-play are required")
	print("ORCHESTRA ", "PASS" if not failures else "FAIL", " failures=", failures)
	if failures:
		get_tree().quit(1)
		await get_tree().create_timer(60.).timeout
