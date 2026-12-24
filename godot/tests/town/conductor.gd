# Drive the same cork and free hand used by PC VR. Run with --band-play,
# then again with --marimba. No score or audio fixture is bundled here.
extends Node
const Concert := preload("res://town/band/concert.gd")
const Pulse := Concert.Pulse
const Parts := Concert.Parts
const PATTERN := [Vector2(.06, -.375), Vector2(-.14, -.24), Vector2(.285, -.23), Vector2(.13, -.08)]
const DT := 1. / 72.
var failures := 0
var app: Node
var band: Concert
var hand: XRController3D
var free: XRController3D
var cue := false


func _check(ok: bool, label: String) -> void:
	if not ok:
		if failures < 24:
			print("CONDUCT FAIL ", label)
		failures += 1


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _key(key: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = key
		e.pressed = pressed
		get_viewport().push_input(e)


func _tip(p: Vector2) -> void:
	var target := band.to_local(app.head.global_position)
	target += Vector3(-p.x if hand == app.player.left else p.x, p.y, -.85)
	var wrist := Basis(Vector3.RIGHT, -.36)
	hand.global_transform = band.global_transform * Transform3D(wrist, target - wrist * Concert.Baton.POSE.y * .379)


func _stroke(start: Vector2, end: Vector2, frames: int) -> void:
	for i in frames:
		_tip(start.lerp(end, smoothstep(0., 1., (i + 1.) / frames)))
		band._process(DT)


func _ready_pose() -> void:
	_stroke(PATTERN[0], PATTERN[3], 18)
	_stroke(PATTERN[3], PATTERN[3], 30)
	_check(band.pulse.state == Pulse.READY and band.pulse.lift > .98, "raise and wait")
	_check(band.chairs[0].body.transform != band.chairs[0]._rest, "players up")
	_check(band.percussion[0].sticks[0].tip.y > band.percussion[0].sticks[0].rest.y + .11, "sticks up")
	_check(not band.active and band.players.mix.is_empty(), "no premature entrance")
	_stroke(PATTERN[3], Vector2(.13, .053), 15)
	_check(band.pulse.state == Pulse.PREP and not band.active, "breath before downbeat")


func _down() -> void:
	_stroke(Vector2(.13, .053), PATTERN[0], 26)
	_stroke(PATTERN[0], PATTERN[0], 4)
	_check(band.pulse.accepted == 1 and band.active and band.players.played > 0, "one immediate attack")
	_check(band.pulse.period > .32 and band.pulse.period < .45, "preparation sets the initial pace")


func _gesture_checks() -> void:
	# The recognition test has no dependency on the private file.
	var map := Parts.new()
	map.beats.assign([Vector3(0., 0., .6), Vector3(1.5, 2.5, .41), Vector3(2.32, 4.5, .29)])
	for i in 121:
		var beat := i / 12.
		_check(absf(map.quarters_at(map.seconds_at(beat)) - beat) < .0001, "tempo map round trip")
	for hz: int in [36, 72, 90, 120]:
		for length: float in [.29, .40, .67]:
			var p := Pulse.new()
			p.setup(0., 39.5, 40.)
			for i in hz / 2:
				p.sample(PATTERN[3], 1. / hz)
			for i in hz / 5:
				p.sample(Vector2(.13, .05), 1. / hz)
			var frames := roundi(length * hz)
			var error := 0.
			for b in 41:
				var start: Vector2 = PATTERN[(b + 3) % 4] if b else Vector2(.13, .05)
				for i in frames:
					var t := (i + 1.) / frames
					var tip := start.lerp(PATTERN[b % 4], smoothstep(0., 1., t))
					tip += Vector2(sin(i * .31), cos(i * .45)) * .003
					p.sample(tip, 1. / hz)
					if b > 3 and b < 40:
						error = maxf(error, absf(p.phase - (b - 1. + t)))
			for i in hz / 6:
				p.sample(PATTERN[0], 1. / hz)
			_check(p.accepted == 40 and p.state == Pulse.BOW, "no doubles or omissions at %d Hz, %.2f" % [hz, length])
			_check(error < .20, "steady phase error %.3f" % error)
	_rounded_beats()
	_level_beats()
	var tired := Pulse.new()
	tired.setup(0., 99., 100.)
	for i in 50:
		tired.sample(PATTERN[3], DT)
	for i in 14:
		tired.sample(Vector2(.13, .05), DT)
	for i in 600:
		tired.sample(Vector2(.11, -.16 + .21 * cos(PI * i / 26.)), DT)
	_check(tired.state == Pulse.LOST, "two repeated vertical directions cannot carry four")
	var open := Pulse.new()
	open.setup(0., 0., .6)
	for i in 50:
		open.sample(PATTERN[3], DT)
	for i in 14:
		open.sample(Vector2(.13, .05), DT)
	for i in 28:
		open.sample(Vector2(.13, .05).lerp(PATTERN[0], (i + 1.) / 28.), DT)
	for i in 36:
		open.sample(PATTERN[0], DT)
	_check(open.state == Pulse.CUT, "one chord waits for a release")
	for i in 145:
		open.sample(PATTERN[0], DT)
	_check(open.state == Pulse.LOST, "a missed cutoff is not a bow")


# Broad curves put the middle two turns at different points in their
# strokes. A steady bar should still sound steady.
func _rounded_beats() -> void:
	var p := Pulse.new()
	p.setup(0., 63.5, 64.)
	for i in 40:
		p.sample(PATTERN[3], DT)
	for i in 16:
		p.sample(Vector2(.13, .04), DT)
	var drift := 0.
	var jitter := 0.
	for beat in 48:
		var start: Vector2 = PATTERN[(beat + 3) % 4] if beat else Vector2(.13, .04)
		for i in 36:
			var t := (i + 1.) / 36.
			var tip := start.lerp(PATTERN[beat % 4], smoothstep(0., 1., t))
			if beat:
				tip.y += .11 * sin(PI * t)
			p.sample(tip, DT)
			if beat >= 8:
				drift += absf(p.phase - (beat - 1. + t))
				jitter += absf(p.period - .5)
	_check(drift / (40 * 36) < .10 and jitter / (40 * 36) < .015, "steady pulse through rounded turns")


func _level_beats() -> void:
	for i in 4:
		_check(absf(Pulse.four(i).y) < .001, "all four beats land on the same plane")
	_check(Pulse.four(3.5).y > .30 and Pulse.four(3.5).y > 2. * Pulse.four(2.5).y,
			"the big lift leads from four to one")
	for frames: int in [20, 31, 49]:
		var p := Pulse.new()
		p.setup(0., 32., 33.)
		for i in 40:
			p.sample(Vector2(.04, -.075), DT)
		for i in 13:
			p.sample(Vector2(.04, .05), DT)
		var plane := Vector2(.04, -.315)
		for i in frames:
			p.sample(plane + Vector2(0, .365 * cos(PI * .5 * i / frames)), DT)
		for i in frames * 24:
			var q := float(i) / frames
			p.sample(plane + Pulse.four(q) + Vector2(sin(i * .33), cos(i * .42)) * .003, DT)
			if i % frames == frames / 2:
				_check(p.accepted == 1 + i / frames, "no extra beat at the crest")
		_check(p.accepted == 24 and p.confidence > .95 and absf(p.phase - 24.) < .12,
				"the beat stays at the bottom of the arc")
		# Lose the middle of a bar. The preparation for the next
		# downbeat should neither count nor accelerate the orchestra.
		for i in frames * 4:
			var q := float(i) / frames
			var y := .047 * smoothstep(0., .18, q) + .293 * smoothstep(2.6, 3.5, q)
			if q > 3.5:
				y = .34 * cos((q - 3.5) * PI)
			p.sample(plane + Vector2(0., y), DT)
		_check(p.accepted == 25 and p.confidence < .75, "waiting through a fresh preparation")
		for i in frames * 4:
			p.sample(plane + Pulse.four(float(i) / frames), DT)
		_check(p.accepted == 29 and p.confidence > .80, "level pattern resumes on one")


func _misses() -> void:
	for drum in band.percussion:
		var line := band.score.lines[drum.seat]
		if line.is_empty():
			continue
		var first: float = line[0].start
		var old := band.players.played
		drum.head.position.x = 1.3
		drum.move(first - .077, band.players, .08)
		drum.move(first + .009, band.players, .08)
		_check(drum.hits == 0 and drum.misses >= 1 and band.players.played == old,
				"displaced target stays silent under the baton")
		drum.head.position.x = 0.
		drum.reset()


func _trouble() -> void:
	# An ordinary performance doesn't grade the person waving along.
	app.grabber.take(hand, band.baton)
	for i in 80:
		_tip(PATTERN[(i / 20) % 4])
		band._process(DT)
	_check(not band.pulse and band.active, "free conducting remains automatic")
	free.global_position = band.pages[2].part.global_position
	_check(app.grabber.nearest(free) == band.pages[2], "the gold tab is within reach")
	app.grabber.take(free, band.pages[2])
	app.grabber.release(free)
	_check(band.pulse != null and band._slip.visible and not band.active, "gold tab calls the band")
	_ready_pose()
	_down()
	# AudioStreamPlayer3D starts its spatial voice at the physics boundary.
	await _frames(4)
	_misses()
	var now := band.elapsed
	var count := band.pulse.accepted
	app.menu.visible = true
	await _frames(4)
	_stroke(PATTERN[0], PATTERN[3], 96)
	_check(band.players.sources[0].stream_paused and band.elapsed == now, "menu holds the chord")
	app.menu.visible = false
	band._process(DT)
	_check(band.pulse.accepted == count and not band._silent, "pointer return is not a beat")
	_stroke(PATTERN[3], PATTERN[3], 91)
	var weak := band.pulse.confidence
	_check(weak > .12 and weak < .79 and band.players.level[10] < -1., "a shaky passage sounds hesitant")
	for b in range(4, 11):
		_stroke(PATTERN[(b + 3) % 4], PATTERN[b % 4], 26)
	_check(band.pulse.confidence > .95 and band.active, "save the passage")
	print("CONDUCT recovery ", weak, " -> ", band.pulse.confidence)
	var lost := band.pulse
	_stroke(PATTERN[2], PATTERN[2], 280)
	_check(lost.state == Pulse.LOST and not band.active and band.players.mix.is_empty(), "breakdown and silence")
	_check(band.baton.holder == hand and band.pulse != lost, "retry without dropping")
	_ready_pose()
	_down()
	now = band.elapsed
	app.grabber.release(hand)
	band._process(DT)
	_check(not band.pulse and band.active and band.elapsed > now and band.elapsed - now < .05, "seamless handoff")
	band.stop()


func _desktop() -> void:
	_key(KEY_B)
	await _frames(4)
	_check(band.desktop.active and band.baton.holder == app.player.right, "desktop pickup")
	if not band.desktop.active:
		return
	for i in band.desktop.KEYS.size():
		_key(band.desktop.KEYS[i])
		await _frames(15)
		_check(band.sections.group == i, "aim at section %d" % i)
		_key(band.desktop.KEYS[i])
		await _frames(2)
	_check(not app.opening.refusal().is_empty(), "intro waits while conducting")
	_key(KEY_UP)
	await _frames(39)
	_check(band.pulse.state == Pulse.READY, "desktop raise")
	_key(KEY_UP)
	await _frames(16)
	_key(KEY_DOWN)
	await _frames(21)
	_check(band.active and band.pulse.accepted == 1, "desktop preparation and down")
	var piece := band.pulse
	var first := band.elapsed
	app._show_menu(true)
	await _frames(22)
	_check(band.elapsed == first and band.pulse == piece and band._silent, "settings holds beat one")
	app._show_menu(false)
	await _frames(4)
	_check(band.desktop.active and band.baton.holder == app.player.right and band.pulse == piece
			and piece.accepted == 1 and band.elapsed > first, "settings returns the cork between beats")
	_key(KEY_LEFT)
	_key(KEY_X)
	await _frames(18)
	_check(band.sections.group == 1, "desktop horn cue")
	for i in 4:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		get_viewport().push_input(wheel)
	_key(KEY_RIGHT)
	await _frames(21)
	_check(band.pulse.accepted == 3 and band.players.level[3] > band.players.level[2] + 4., "desktop dynamics")
	_key(KEY_UP)
	var bottom := INF
	for i in 21:
		await _frames(1)
		bottom = minf(bottom, band.baton.tip().y)
	_check(band.pulse.accepted == 4 and band.baton.tip().y > bottom + .22,
			"up arrow marks four before sweeping up")
	_key(KEY_DOWN)
	await _frames(21)
	_check(band.pulse.accepted == 5, "one beat on the returning downstroke")
	app.seasons.toggle()
	await _frames(6)
	var before := band.elapsed
	await _frames(7)
	_check(band.elapsed == before and band.desktop.active and band._silent, "picker holds desktop baton")
	app.seasons.close()
	_key(KEY_ENTER)
	await _frames(5)
	_check(band.elapsed == before and band.paused, "pause tab")
	_key(KEY_ENTER)
	await _frames(5)
	_key(KEY_B)
	_check(not band.desktop.active and not band.baton.holder and band.active, "hand back")
	before = band.elapsed
	app.opening.begin(true)
	await _frames(5)
	_check(app.opening.active and band.elapsed == before and not band._live.visible
			and not band._controls.visible and band._rehearsal.visible, "the opening has its own stage")
	app.opening.finish()
	await _frames(5)
	_check(band.elapsed > before and band._live.visible and band._controls.visible, "back to the same concert")
	_key(KEY_BACKSPACE)
	_check(not band.active and not band.is_processing(), "stop after handoff")


func _show() -> void:
	band.invite()
	hand.global_position = band.baton.part.to_global(Concert.Baton.CORK.get_center())
	_check(app.grabber.nearest(hand) == band.baton, "the cork is within reach")
	app.grabber.take(hand, band.baton)
	_ready_pose()
	_down()
	var pulse := band.pulse
	var slow := 0.
	var fast := 0.
	var min_gain := 0.
	var max_gain := 0.
	var turning := false
	var q := 1
	var last := roundi(band.score.quarters_at(band.score.duration)) - floori(pulse.phase)
	var rates := PackedFloat32Array()
	for n in band.score.notes:
		rates.append(n.rate)
	# The trajectory changes size, tempo and curvature mid-performance.
	while q < 4 * band.score.measures + 12 and pulse.state == Pulse.PLAY:
		var frames := 27
		if q >= 10 and q < 54:
			frames = mini(43, 27 + (q - 10) * 2)
		if q >= 54 and q < 130:
			frames = maxi(21, 43 - (q - 54) * 2)
		var start: Vector2 = PATTERN[(q + 3) % 4]
		var end: Vector2 = PATTERN[q % 4]
		for i in frames:
			var t := (i + 1.) / frames
			var at := start.lerp(end, smoothstep(0., 1., t))
			at.y += .035 * sin(t * PI)
			if band.score.marimba:
				# Run the complete printed pattern as well as the
				# simpler, directional version in the other edition.
				at = PATTERN[0] + Pulse.four(minf(last - .5, q - 1. + t))
			elif q >= last:
				at = PATTERN[3]
			at.y += .002 * sin(i * .7)
			_tip(at)
			cue = q >= 17 and q < 37
			var up := .24 if q >= 19 and q < 27 else (-.25 if q >= 27 else 0.)
			var origin: Vector3 = app.head.global_position + band.global_basis * Vector3(.30, up - .32, -.31)
			free.look_at_from_position(origin, band.players.sources[3].global_position)
			await get_tree().process_frame
			if q == 12:
				_check(band.sections.group < 0, "pointing alone is inert")
			if cue:
				var gain := band.players.level[3] - band.players.level[2]
				max_gain = maxf(max_gain, gain)
				min_gain = minf(min_gain, gain)
			if band.folios._turn[Parts.COUNT] > 0.:
				turning = true
			if pulse.state != Pulse.PLAY:
				break
		if q == 40:
			slow = pulse.period
		if q == 99:
			fast = pulse.period
		q += 1
	_check(pulse.state == Pulse.CUT, "reach final chord")
	_check(pulse.accepted == last, "one arrival for every beat")
	_check(slow > .55 and fast < .33, "follow both tempi")
	_check(min_gain < -14. and max_gain > 5., "lift and hush just the horns")
	_check(turning and band.folios._offset[Parts.COUNT] > 0, "turn with the conducted score")
	print("CONDUCT ", "marimba" if band.score.marimba else "xylo", " beats=", pulse.accepted,
			" quarters=", pulse.phase, " periods=", slow, " / ", fast, " dynamics=", min_gain, " / ", max_gain)
	if pulse.state == Pulse.CUT:
		_tip(PATTERN[3])
		await _frames(5)
		var hold := band.elapsed
		await _frames(27)
		var sounding := false
		for note in band.players.sounding:
			if note.sustain and note.end > hold and band.players.mix[note.seat].is_stream_playing(note.voice):
				sounding = true
		_check(band.elapsed == hold and sounding, "fermata holds a recorded voice")
		for i in 19:
			_tip(Vector2(.13 - .023 * i, -.12))
			await get_tree().process_frame
		_check(pulse.state == Pulse.BOW and pulse.confidence > .85, "cutoff and bow")
		await _frames(106)
	_check(not band.is_processing() and not band.active and not band.pulse, "finish and sleep")
	print("CONDUCT attacks=", band.players.played, " dropped=", band.players.dropped)
	_check(band.players.played == band.score.notes.size() and not band.players.dropped, "complete book")
	for i in rates.size():
		_check(is_equal_approx(rates[i], band.score.notes[i].rate), "unchanged tuning")
	for drum in band.percussion:
		print("CONDUCT contacts ", drum.seat, " hits=", drum.hits, " misses=", drum.misses)
		_check(drum.hits == band.score.lines[drum.seat].size() and not drum.misses, "every contact")
	_check(band.players.mix.is_empty() and band.players.sounding.is_empty(), "all releases")
	app.grabber.release(hand)
	band.stop()


func run(town: Node) -> void:
	app = town
	band = app.band
	_gesture_checks()
	await _frames(10)
	if band.baton and band.active:
		await _desktop()
		hand = app.player.right
		free = app.player.left
		app.grabber.squeeze = func(c, _threshold): return c == hand and band.baton.holder == hand
		app.grabber.trigger = func(c): return c == free and cue
		band.toggle()
		await _trouble()
		await _frames(10)
		hand = app.player.left if not band.score.marimba else app.player.right
		free = app.player.right if hand == app.player.left else app.player.left
		await _show()
		band.invite()
		app.grabber.take(hand, band.baton)
		_ready_pose()
		_down()
		app.player.spawn(band.to_global(Vector3(1.8, .012, -2.6)), PI)
		await _frames(10)
		_check(band.active and not band.pulse and not band.baton.holder, "walk off podium")
		app.player.spawn(app.destinations.school, 0.)
		await _frames(18)
		_check(not band.active and not band.is_processing() and not band._live.visible, "leave the room")
	elif "--band-play" in OS.get_cmdline_user_args():
		_check(false, "full performance requires a playable local score")
	elif band.baton:
		_check(not band.is_processing() and not band.pulse, "quiet arrival with the score installed")
	else:
		app.player.spawn(band.to_global(Vector3(0, .012, -2.8)), PI)
		await _frames(8)
		_key(KEY_B)
		_key(KEY_ENTER)
		_check(not band.active and not band.is_processing() and not band.pulse, "unscored school")
		_check(band._live == null and app.shells.get_node("School band").visible, "original rehearsal")
	print("CONDUCT ", "PASS" if not failures else "FAIL", " failures=", failures)
	if failures:
		get_tree().quit(1)
		await get_tree().create_timer(60.).timeout
