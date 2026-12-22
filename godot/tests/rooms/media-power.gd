# The TV room's mains-powered transports. Run with and without --pc-detail.
extends RefCounted


func run(t: Node) -> void:
	var stereo: Node = t._behaviour("record_player", "tv-room")
	var deck: Node = t._behaviour("vcr", "tv-room")
	t.check("the TV room has a record player and a VCR", stereo != null and deck != null)
	if stereo == null or deck == null:
		return
	t.app.house.set_mains(true)
	deck.tv_b.tidy()
	deck.tidy()
	stereo.tidy()
	var tape: Dictionary = deck.tapes[0]
	var play: PushButton = t._button("moving record button play", "tv-room")
	var player: AudioStreamPlayer = stereo.players[0]
	var pitch := player.pitch_scale
	player.pitch_scale = 0.1   # keep the short test recording playing for the fingertip press
	await _load_tape(t, deck, tape)
	await _playing(t, deck, stereo, play)
	await _eject(t, deck, tape)
	if Settings.pc_detail:
		await _cue_in_dark(t, stereo, play)
	player.pitch_scale = pitch


func _load_tape(t: Node, deck: Node, tape: Dictionary) -> void:
	var house: House = t.app.house
	var tv: Node = deck.tv_b
	var body: RigidBody3D = tape.body
	body.global_transform = deck._slot_frame().translated_local(Vector3.BACK * 0.075)
	if Settings.pc_detail:
		house.set_mains(false)
		await t._frames(5)
		t.check("dead rollers leave a cassette at the mouth alone", deck.state == "empty")
		house.set_mains(true)
		await t._frames(5)
		t.check("restoring power cannot pull in a tape left at the slot", deck.state == "empty" and not tv.on)
		body.global_transform = deck._slot_frame().translated_local(Vector3.BACK * 0.24)
		await t._frames(3)
		body.global_transform = deck._slot_frame().translated_local(Vector3.BACK * 0.075)
		await t._frames(9)
		house.set_mains(false)
		var stopped := body.global_transform
		await t._press(deck.btn_eject)
		house.set_mains(true, true)
		await t._frames(46)
		t.check("the stalled rollers hold the cassette through Eject and a brief lighting retry",
				deck.state == "loading_pull" and body.global_transform.is_equal_approx(stopped)
				and not tape.carried.takeable(t.right) and not is_instance_valid(deck._motor))
		house.set_mains(true)
		await t._frames(50)
		t.check("restoring power seats the same cassette without starting the TV",
				deck.state == "loaded" and is_same(deck.loaded_tape, tape) and not tv.on)
		await t._press(deck.btn_play)
	else:
		await t._frames(50)
	for i in 90:
		if tv.video.is_playing() and not tv.video.paused:
			break
		await t._frames(1)
	t.check("the loaded tape plays on the TV",
			deck.state == "loaded" and tv.on and tv.season == tape.season and tv.video.is_playing() and not tv.video.paused)


func _playing(t: Node, deck: Node, stereo: Node, play: PushButton) -> void:
	var house: House = t.app.house
	var tv: Node = deck.tv_b
	var tape: Dictionary = deck.tapes[0]
	var player: AudioStreamPlayer = stereo.players[0]
	var disc: Dictionary = stereo.discs[0]
	stereo._leave(disc)
	stereo._put_on_platter(disc)
	stereo.volume_knob.turn_to(0.23)
	await t._press(play)
	var recording := player.stream
	var title: String = stereo.readout.text
	t.check("a fingertip starts the stereo", stereo.needle and player.playing and not title.is_empty())
	if Settings.pc_detail:
		deck.btn_ff.press()
		t.check("the shuttle starts", deck._shuttle_dir == 1)
		house.set_mains(false)
		await t._frames(2)   # let the physics body settle at its last turn
		var platter: Basis = disc.body.global_basis
		var groove: float = stereo.swing
		await t._press(play)
		await t._press(t._button("moving record button next", "tv-room"))
		house.set_mains(true, true)
		await t._press(deck.btn_play)
		await t._press(deck.btn_eject)
		t.check("the platter stops with the stylus seated and volume unchanged",
				is_same(stereo.on_platter, disc) and stereo.needle and stereo.swing == groove
				and disc.body.global_basis.is_equal_approx(platter) and is_equal_approx(stereo.volume_knob.angle, 0.23))
		t.check("both speakers and the display stay off",
				stereo.paused and player.stream_paused and stereo.readout.text.is_empty()
				and not stereo.feed.is_processing() and not stereo.feed.outs[0].playing and not stereo.feed.outs[1].playing)
		t.check("the shuttle stops and the transport keys cannot eject or start a loaded tape",
				deck._shuttle_dir == 0 and is_same(deck.loaded_tape, tape) and not tv.on
				and not tv.feed.is_processing() and (tv.video.paused or not tv.video.is_playing()))
		house.set_mains(true)
		await t._frames(8)
		t.check("neither machine starts itself after the outage", not tv.on and stereo.paused and not stereo.feed.is_processing())
		await t._press(play)
		t.check("Play resumes the same recording and relights its title",
				player.playing and not player.stream_paused and is_same(player.stream, recording)
				and stereo.readout.text == title and stereo.feed.is_processing())
		await t._press(deck.btn_play)
		t.check("the VCR still plays the seated tape on demand", tv.on and tv.season == tape.season)
		await t._press(t._button("moving record button stop", "tv-room"))
	else:
		house.set_mains(false)
		t.check("the standard house leaves both transports running", tv.on and player.playing and not player.stream_paused)
		house.set_mains(true)


func _eject(t: Node, deck: Node, tape: Dictionary) -> void:
	var house: House = t.app.house
	var body: RigidBody3D = tape.body
	await t._press(deck.btn_eject)
	if Settings.pc_detail:
		house.set_mains(false)
		await t._frames(45)
		t.check("loss of power stops the eject motor", deck.state.begins_with("ejecting"))
		house.set_mains(true)
	await t._frames(42)
	t.check("the tape comes back out", is_same(deck.perched_tape, tape) and tape.carried.takeable(t.right))
	if Settings.pc_detail:
		house.set_mains(false)
		var out: Vector3 = deck._slot_frame().basis.z
		var grip := body.global_position + out * 0.03
		await t._go(t.right, grip + out * 0.16, 6)
		await t._go(t.right, grip, 6)
		await t._grip(t.right, true)
		t.check("a hand can take the exposed cassette in the dark", tape.carried.holder == t.right and deck.state == "empty")
		await t._grip(t.right, false)


func _cue_in_dark(t: Node, stereo: Node, play: PushButton) -> void:
	stereo.lid_hinge.set_angle(stereo.lid_hinge.high)
	var stylus: Vector3 = stereo._stylus(0.0)
	var pivot: Vector3 = stereo._at(stereo.PIVOT)
	await t._go(t.left, stylus + Vector3(0, 0.3, 0.3))
	await t._go(t.left, stylus)
	await t._grip(t.left, true)
	var second_track: float = lerpf(stereo.swing_first, stereo.swing_last, 0.75)
	await t._go(t.left, pivot + Basis(Vector3.UP, -second_track) * (stylus - pivot), 30)
	await t._grip(t.left, false)
	t.check("a hand can cue the second track in the dark without starting it",
			stereo.needle and stereo.track == 1 and stereo.paused and not stereo.feed.is_processing())
	t.app.house.set_mains(true)
	await t._frames(5)
	t.app.house.set_mains(false)
	t.app.house.set_mains(true)
	t.check("a hand-cued record still waits for Play", stereo.paused and not stereo.feed.is_processing())
	await t._press(play)
	t.check("Play starts the selected track", stereo.players[0].playing and stereo.readout.text.begins_with("2 "))
