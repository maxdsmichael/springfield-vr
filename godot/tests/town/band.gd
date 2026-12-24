extends Node

const Concert := preload("res://town/band/concert.gd")
const Parts := Concert.Parts
const Chair := Concert.Chair
const Notation := preload("res://town/band/notation.gd")
var failures := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("BAND FAIL ", label)


func _key(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = pressed
		get_viewport().push_input(event)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _reader() -> void:
	var reader := Parts.Reader.new()
	reader.ensemble = true
	# Running status, two overlapping parts, a doubled attack, channel 10.
	var track := PackedByteArray([0, 199, 57, 0, 151, 46, 42, 0, 46, 75, 0, 53, 50,
			48, 153, 40, 89, 0, 135, 46, 0, 48, 53, 0, 0, 153, 40, 0, 0, 255, 47, 0])
	var file := "MThd".to_ascii_buffer()
	file.append_array(PackedByteArray([0, 0, 0, 6, 0, 0, 0, 1, 0, 96]))
	file.append_array("MTrk".to_ascii_buffer())
	file.append_array(PackedByteArray([0, 0, 0, track.size()]))
	file.append_array(track)
	var score := Parts.new()
	_check(reader.decode(file), "MIDI reader")
	score.arrange(reader, false)
	_check(score.unisons == 1 and score.notes.size() == 3, "collapse one doubled attack")
	if score.notes.size() == 3:
		_check(score.notes[0].velocity == 75 and score.notes[0].seat != score.notes[1].seat, "brass divisi")
		_check(score.lines[Parts.SNARE].size() == 1 and score.notes[2].start == .25, "snare on channel 10")
	_check(not reader.decode(file.slice(0, -1)), "truncated track")
	_check(Chair.extension(46) == 0. and Chair.extension(40) > .54, "Bb and E slide positions")
	_check(Chair.fingering(Chair.SAX, 60) == 63, "tenor sounding C4 closes all six for D5")
	_check(Chair.fingering(Chair.SAX, 72) == (Chair.NECK | Chair.PALM_D), "tenor palm D")
	_check(Chair.fingering(Chair.HORN, 53) == 0 and Chair.fingering(Chair.HORN, 55) == 1, "F horn C and D")


func _check_music(band: Concert) -> void:
	var engraving := Notation.new()
	engraving.read(band.score)
	var folios := band.folios
	_check(folios.books.size() == Parts.COUNT + 1, "one open part per line plus the full score")
	_check(engraving.title(15) == "Trombone 3" and engraving.title(20) == "Harp", "desk labels")
	_check(engraving.written(3, 53) == 60 and engraving.written(2, 60) == 74
			and engraving.written(8, 40) == 52 and engraving.written(15, 43) == 43, "written pitches")
	_check(engraving.written(19, 67) == (67 if band.score.marimba else 55), "mallet transposition")
	_check(engraving.title(Parts.KEYBOARD) == "Celesta" and engraving.written(Parts.KEYBOARD, 60) == 48,
			"celesta part sounds one octave up")
	_check(band.celesta.midi.size() == 61 and band.celesta.order.size() == 61, "five-octave keyboard")
	for n: Parts.Note in band.score.lines[Parts.KEYBOARD]:
		_check(band.celesta.midi[n.lane] == n.key, "correct white or black key")
		_check(n.take == band.players.bells[n.key - Parts.CELESTA_LOW], "celesta recording")
	var seen := {}
	var count := 0
	for i in Parts.COUNT:
		var timeline := 0
		for cell: Vector2i in engraving.bars_on_part[i]:
			_check(cell.x == timeline, "unbroken part")
			timeline += cell.y
			if cell.y > 1:
				for b in range(cell.x, timeline):
					_check(engraving.voices[i][b].is_empty(), "no notes hidden in a multirest")
		_check(timeline == band.score.measures, "part has every measure")
		for bar in band.score.measures:
			for event: Notation.Event in engraving.voices[i][bar]:
				if event.tick / 240 == bar:
					for note in event.heads:
						_check(note.seat == i and not seen.has(note), "the sounding seat owns this note")
						seen[note] = true
						count += 1
	_check(count == band.score.notes.size(), "every attack printed once")
	var pages := 0
	for i in folios.books.size():
		var images: Texture2DArray = folios.leaves[i].get_shader_parameter("music")
		_check(images != null, "printed pages")
		pages += folios.spreads[i].size() * 2
		for j in range(1, folios.spreads[i].size()):
			var t: float = folios.spreads[i][j]
			folios.show_beat(t - .93)
			_check(folios._turn[i] > 0. and folios._turn[i] < 1., "turn the leaf before the new bar")
			folios.show_beat(t)
			_check(folios._offset[i] == j * 2 and folios._turn[i] == -1., "correct spread on downbeat")
	folios.show_beat(0.)
	_check(folios._offset.count(0) == folios.books.size(), "rewind every desk")
	print("BAND music ", count, " attacks on ", pages, " pages")
	var last: Parts.Note
	for n in band.score.notes:
		if n.seat not in Parts.STRINGS:
			continue
		if n.program == 45:
			_check(n.bow == 0, "pizzicato")
		else:
			_check(absi(n.bow) == 1, "arco")
			if last and last.start == n.start:
				_check(last.bow == n.bow, "section bows together")
			last = n


func _check_levers(band: Concert) -> void:
	for chair in band.chairs:
		if chair.kind != Chair.HORN:
			continue
		var points := chair.keys[0].mesh.get_faces()
		for j in 17:
			var angle := Chair.Horn.TOUCH * j / 16.
			for i in 4:
				chair._valve(i, angle)
				var clearance := INF
				for point in points:
					if point.x < .029:
						continue  # pivot and linkage
					var p := chair.keys[i].transform * point
					clearance = minf(clearance, .136 - p.z if i == 3 else p.z - .235)
				_check(clearance > .003, "valve paddle clears tubing")
				var rod := chair.rods[i].transform
				_check(rod.origin.is_equal_approx(chair.keys[i].transform * Chair.Horn.LINK)
						and (rod * Vector3.UP).is_equal_approx(chair.cranks[i].transform * Chair.Horn.PIN),
						"connected levers")
		for i in 4:
			chair._valve(i, 0.)
		break


func _performance(app: Node, band: Concert) -> void:
	await _frames(12)
	_check(band.active and band.available() and band._live.visible and not band._rehearsal.visible, "automatic arrival")
	if not band.active:
		return
	_key(KEY_ENTER)
	var when := band.elapsed
	_check(band._paper.mesh == band._at_play and band._at_play.get_surface_count() == 1, "concert pages")
	_check(band._at_play == band._paper.get_meta("posters"), "only wall prints behind the concert")
	_check_music(band)
	_check_levers(band)
	for note in band.score.notes:
		if not note.take or note.take.get_length() <= 0. or note.rate <= 0.:
			_check(false, "missing recording")
			break
		if note.program == 60 and note.end - note.start > 1.:
			_check(note.take.get_length() / note.rate >= note.end - note.start, "long horn sustain")
	await _frames(4)
	_check(band.paused and band.elapsed == when, "keyboard pause")
	app.grabber.take(app.player.left, band.pages[0])
	app.grabber.release(app.player.left)
	await _frames(6)
	_check(not band.paused and band.elapsed > when, "left hand resumes")
	app.grabber.take(app.player.right, band.pages[1])
	app.grabber.release(app.player.right)
	_check(not band.active and band._live.visible and band.players.mix.is_empty(), "right hand stops")
	_check(band._paper.mesh == band._at_play, "parts stay open while visiting")
	band._cinema(true)
	_check(band._rehearsal.visible and not band.baton.enabled and not band._controls.visible, "intro clears the podium")
	band._cinema(false)
	await _frames(3)
	var cork := band.baton.part.to_global(band.baton.CORK.get_center())
	var eye := cork + band.global_basis * Vector3(-.25, .46, .62)
	var ray := PhysicsRayQueryParameters3D.create(eye, cork, app.travel.REACH)
	var stop := band.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(not stop.is_empty() and stop.collider == band.baton._pick, "desktop ray reaches handle")
	var space := band.get_world_3d().direct_space_state
	var landing := preload("res://town/travel/landing.gd").new()
	for seat in band.folios.books.size():
		var surface := band.folios.books[seat].global_transform
		var readable := false
		var level := .012
		if seat < 18:
			level = .117 + ((seat % 9) / 3) * .218
		elif seat == Parts.RIDE:
			level = .553
		# The reading side runs along +Z of the book. Search inside
		# arm's reach, then require a clear line of sight to the music.
		var away := Vector3(surface.basis.z.x, 0, surface.basis.z.z).normalized()
		for distance: float in [.35, .30, .265, .39, .45, .54, .62]:
			if readable:
				break
			for offset: float in [0., .08, -.08, .16, -.16, .24, -.24, .32, -.32]:
				var feet := surface.origin + away * distance + surface.basis.x * offset
				feet.y = band.global_position.y + level
				if not landing.check(space, feet, 1.72).is_finite():
					continue
				var sight := landing.cast(space, feet + Vector3.UP * 1.60, surface.origin)
				if sight.is_empty():
					readable = true
					if seat == Parts.RIDE:
						print("BAND ride reading position ", band.to_local(feet))
					break
		_check(readable, "standing room and clear view of seat " + str(seat))
	if not stop.is_empty():
		var palm: Vector3 = stop.position + cork.direction_to(eye) * .045
		_check(app.grabber.nearest(app.player.right, Holdable.awake(), true, [palm]) == band.baton,
				"aiming at rest selects baton")
	for hand: XRController3D in [app.player.left, app.player.right]:
		var grip := band.baton
		var rest := grip.automatic
		var desktop: Callable = app.grabber.squeeze
		var centre := grip.part.to_global(grip.CORK.get_center())
		_check(grip.takeable(hand) and grip.distance(centre) < .001, "reachable cork")
		_check(grip.distance(grip.part.to_global(Vector3.UP * .40)) > .27, "tip leaves pages reachable")
		app.grabber.squeeze = func(c: XRController3D, _threshold: float): return c == hand
		app.grabber.take(hand, grip)
		await _frames(3)
		_check(grip.holder == hand and grip.part.global_position.distance_to(hand.global_position) < .08,
				"take the cork in either hand")
		band._conduct(.85)
		_check(grip.part.transform != grip.automatic, "automatic pattern yields to the wrist")
		app.grabber.squeeze = desktop
		app.grabber.release(hand)
		band._conduct(.0)
		await _frames(44)
		_check(not grip.holder and not grip.is_processing() and grip.part.transform.is_equal_approx(rest),
				"baton returns and sleeps")
	_key(KEY_ENTER)
	await _frames(4)
	_check(band.active, "replay")
	if not band.active:
		return
	# Displacing a head beyond the sticks must prevent the hit.
	var snare := band.percussion[0]
	if not snare.sticks[0].line.is_empty():
		var stroke := snare.sticks[0].line[0]
		snare.head.position.x = 1.
		snare.move(stroke.start - .034, band.players)
		snare.move(stroke.start + .005, band.players)
		_check(snare.hits == 0 and snare.misses == 1 and band.players.played == 0, "miss stays silent")
		snare.head.position.x = 0.
		snare.reset()
	var bars := band.percussion[2]
	for mallet in bars.sticks:
		if mallet.line.is_empty():
			continue
		var bar := mallet.line[0]
		var top := bar.contact + Vector3.UP * .15
		_check(bars._touch(top, bar.contact, bar), "mallet lands on its own bar")
		_check(not bars._touch(bar.contact, top, bar), "upstroke stays silent")
		bars.head.position.x = .058
		_check(not bars._touch(top, bar.contact, bar), "next bar cannot play this pitch")
		bars.head.position.x = 0.
	app.seasons.toggle()
	await _frames(5)
	when = band.elapsed
	await _frames(5)
	_check(band.elapsed == when and band._silent, "season picker holds the clock")
	app.seasons.close()
	var first := band.score.notes[0].start
	while band.active and band.elapsed < first + .05:
		await get_tree().process_frame
	_check(band.players.played > 0, "first attack")
	_key(KEY_ENTER)
	await _frames(4)
	_check(band.players.sources[0].stream_paused, "pause silences the players")
	_key(KEY_ENTER)
	var count := 0
	# Follow the entire book with normal calls to the audio mixer.
	while band.active and count < (band.score.duration + 5.) * 100:
		await get_tree().process_frame
		count += 1
	_check(not band.active and not band.is_processing(), "last release sleeps")
	for drum in band.percussion:
		print("BAND contact ", drum.seat, " hits=", drum.hits, " misses=", drum.misses)
		_check(drum.hits == band.score.lines[drum.seat].size() and not drum.misses, "contact count")
	if band.players.dropped:
		var lost := {}
		for n in band.score.notes:
			if n.voice < 0:
				lost[n.seat] = lost.get(n.seat, 0) + 1
		print("BAND missing by seat ", lost)
	print("BAND notes=", band.score.notes.size(), " unisons=", band.score.unisons,
			" ignored=", band.score.ignored, " played=", band.players.played, " dropped=", band.players.dropped,
			" duration=", band.score.duration, " frames=", count)
	_check(band.players.played == band.score.notes.size() and not band.players.dropped, "all attacks")
	_check(band.players.sounding.is_empty() and band.players.mix.is_empty(), "quiet end")
	_key(KEY_ENTER)
	await _frames(5)
	app.player.spawn(app.destinations.school, 0.)
	await _frames(10)
	_check(not band.active and not band.available() and not band.is_processing(), "leaving the room stops play")
	_check(band._rehearsal.visible and band._paper.mesh == band._at_rest, "restore rehearsal at the door")


func run(app: Node) -> void:
	_reader()
	var band: Concert = app.band
	if "--band-play" in OS.get_cmdline_user_args():
		await _performance(app, band)
	else:
		_check(not band.active and not band.is_processing(), "quiet arrival")
	print("BAND ", "PASS" if not failures else "FAIL", " failures=", failures)
	if failures:
		get_tree().quit(1)
		await get_tree().create_timer(60.).timeout
