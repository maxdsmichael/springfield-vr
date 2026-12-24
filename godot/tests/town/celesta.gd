# Use the town's --run-shot-script in either seating plan. No test tune.
extends Node
const Celesta := preload("res://town/band/celesta.gd")
const Cabinet := Celesta.Cabinet
const Parts := Celesta.Parts
var failures := 0
var checks := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("CELESTA FAIL ", label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _mechanics(c: Celesta) -> void:
	_check(c.midi.size() == 61 and c.white_count == 36, "keyboard range")
	for key in 61:
		var k := c.order[key]
		_check(c.midi[k] == key + 48, "concert pitch")
		var dark := k >= c.white_count
		var at := c.key_top(k, .006)
		var hit := c.contact(c._frame.affine_inverse() * at)
		_check(int(hit.x) == k and hit.y >= c.PRESS, "contact across all keys")
		c.automatic[k] = 1.
		c.attack[k] = 1.
		c._pose(k)
		var hammer := c.hammer_pose(k) * Cabinet.HAMMER
		if DisplayServer.get_name() != "headless":
			# The dummy render server returns identity for MultiMesh reads.
			_check(c.hammers.get_instance_transform(k).is_equal_approx(c.hammer_pose(k)), "rendered hammer")
			_check(c.pads.get_instance_transform(k).is_equal_approx(c.pad_pose(k)), "rendered pad")
			_check(c.board[k].get_instance_transform(c.slots[k]).is_equal_approx(c.key_pose(k)), "rendered key")
		_check(absf(hammer.y + Cabinet.FELT_RADIUS - Cabinet.level(dark)) < .00001, "felt to bar")
		_check(absf(hammer.z - Cabinet.BAR) < .00001, "centre hit")
		_check(c.pad_pose(k).origin.y < Cabinet.level(dark) - .01, "clear damper")
		# Check key dip relative to the hinge, without a translation scale.
		var dip := -c.key_pose(k).basis.z.y * (c.BLACK_LONG if dark else c.depth)
		_check(absf(dip - (c.BLACK_DIP if dark else c.DIP)) < .00004, "key travel")
		c.automatic[k] = 0.
		c.attack[k] = 0.
		c._pose(k)
		_check(is_equal_approx(c.pad_pose(k).origin.y, Cabinet.level(dark)), "seat damper")


func _touch(c: Celesta, app: Node) -> void:
	# Stand along the playing side. A Q press uses the same collision
	# plane and the same contact method as a tracked index fingertip.
	app.player.spawn(c.to_global(Vector3(0, .002, .791)), -.105)
	await _frames(14)
	_check(c.near and c.is_processing(), "hand zone wakes")
	var space := c.get_world_3d().direct_space_state
	var landing := preload("res://town/travel/landing.gd").new()
	_check(landing.check(space, c.to_global(Vector3(0, .004, .791)), 1.73).is_finite(), "clear playing position")
	for k in c.midi.size():
		var aim := c.key_top(k)
		var eye := c.to_global(Vector3(c.to_local(aim).x * .72, 1.663, .723))
		var hit := landing.cast(space, eye, eye + eye.direction_to(aim) * 1.1, app.travel.REACH)
		_check(not hit.is_empty() and hit.collider == c.solid, "desktop reaches " + str(k))
		if not hit.is_empty():
			var touch := c.contact(c._frame.affine_inverse() * (hit.position - hit.normal * .027))
			_check(int(touch.x) == k and touch.y > c.PRESS, "desktop key " + str(k))
	var a := c.order[12]
	var b := c.order[13]
	var p := c.key_top(a, .008)
	var q := c.key_top(b, .007)
	PushButton.fake_tips.append([p, p, "cel left"])
	PushButton.fake_tips.append([q, q, "cel right"])
	await _frames(4)
	_check(c.key_is_down(a) and c.key_is_down(b), "two live touches")
	_check(c.voices[a].playing and c.voices[b].playing, "two live voices")
	_check(c.voices[a].bus == Celesta.Players.BUS and c.voices[b].bus == Celesta.Players.BUS,
			"two live bars routed through room effects")
	var voice := c.voices[a].get_stream_playback()
	var held_db := c.voices[a].max_db
	var other_db := c.voices[b].max_db
	PushButton.fake_tips[-1] = [p, p, "cel right"]
	await _frames(4)
	_check(c.down[a] == 2 and c.down[b] == 0 and c.voices[a].get_stream_playback() == voice, "shared note without retrigger")
	_check(c.voices[b].max_db < other_db and c.voices[a].max_db == held_db, "only released key damped")
	PushButton.fake_tips.pop_back()
	await _frames(3)
	_check(c.down[a] == 1, "other finger still holds")
	c.sustain = true
	c._foot()
	_check(c.pedal.rotation.x > .10 and c._pads.count(1.) == c.KEYS, "sustain lifts every damper")
	c._let_go(a)
	c.owners.erase("cel left")
	c._dampen(.04)
	_check(c.fade[a] < 0. and c.down[a] == 0, "pedal outlasts key")
	PushButton.fake_tips.pop_back()
	await _frames(21)
	_check(c.down[a] == 0 and c.ringing.is_empty() and not c.voices[a].playing and not c.voices[b].playing, "release and sleep")
	_check(c._key_depth[a] == 0. and c._hammer[a] == 0., "hammer returns")
	app.player.spawn(c.to_global(Vector3(0, .002, -1.64)), PI)
	await _frames(12)
	_check(not c.near and not c.is_processing(), "sleep outside reach")


func _release(players: Celesta.Players, n: Parts.Note) -> void:
	players.begin(true)
	var free := players.available.size()
	players.play(n)
	await _frames(3)
	_check(n.voice >= 0 and players.available.size() == free - 1, "reserved one bar")
	if n.voice >= 0:
		var bar := players.bars[n.voice]
		_check(bar.playing and bar.bus == Celesta.Players.BUS and bar.stream == n.take, "band room recording")
		players.pause(true)
		_check(bar.stream_paused, "bar pauses with the band")
		players.pause(false)
		var gate := n.gate if n.gate >= 0. else n.end
		players.level[n.seat] = -3.
		players.damp(gate - .001)
		_check(is_equal_approx(bar.max_db, bar.desk.max_db + n.db - 3.), "conductor gain close to the bars")
		var start_db := bar.volume_db
		var ceiling := bar.max_db
		players.damp(gate + n.release * .5)
		_check(is_equal_approx(bar.volume_db, start_db - 11.) and is_equal_approx(bar.max_db, ceiling - 11.),
				"same release close up and at a distance")
		players.damp(gate + n.release + .01)
		_check(not bar.playing and players.available.size() == free, "bar available after release")
	players.stop()
	_check(players.available.size() == free, "no duplicate voices on stop")


func run(app: Node) -> void:
	var band = app.band
	var c: Celesta = band.celesta
	band.stop()
	await _frames(5)
	_mechanics(c)
	c.rewind()
	var count := 0
	if band.score.orchestra:
		_check(c.line.is_empty(), "orchestra piano remains independent")
	else:
		for n: Parts.Note in c.line:
			c.perform(n.start)
			_check(c.automatic[n.lane] == 1. and c.attack[n.lane] == 1., "score contact on attack")
			_check(n.take == c.samples.bells[n.key - 48], "pitched recording")
			count += 1
		c.rewind()
		_check(c.strokes.is_empty() and c.automatic.count(0.) == 61, "reset")
		if not c.line.is_empty():
			await _release(band.players, c.line[0])
	await _touch(c, app)
	print("CELESTA CHECK ", checks, " strikes=", count, " failures=", failures)
	if failures:
		get_tree().quit(1)
		await get_tree().create_timer(30.).timeout
