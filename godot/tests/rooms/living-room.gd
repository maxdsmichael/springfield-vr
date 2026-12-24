# The living room's own test, run by tests/test_house.gd (see README.md here): the piano's keys and lid,
# the standing lamp's pull chain, the photos and the poker, the light switch, the mantel clock and the bay
# curtains, then "Tidy the room" puts it all back.
extends RefCounted

const ROOM := "living-room"
const ShowVoice := preload("res://lib/show_voice.gd")
const Spoken := preload("res://tests/spoken.gd")


func run(t: Node) -> void:
	await _piano(t)
	await _lamp(t)
	await _poker_and_photos(t)
	await _switch(t)
	_clock(t)
	await _fireplace_and_armchair(t)
	await _armchair(t)
	await _curtains(t)
	await _music_and_bench(t)
	await _tidy(t)


func _piano(t: Node) -> void:
	var piano: Node = _mine(t, "piano")
	t.check("the piano has its behaviour, with 88 keys", piano != null and piano.midi.size() == 88)
	if piano == null:
		return
	var lid: Hinge = t._holdable("moving piano lid", ROOM)
	t.check("the piano has a lid over its keys, standing open (%.0f degrees)" % (rad_to_deg(lid.angle()) if lid else 0.0),
			lid != null and absf(rad_to_deg(lid.angle()) - 92) < 3)
	var c4: int = piano.midi.find(60)
	var c_sharp: int = piano.midi.find(61)
	t.check("its white keys run A0 to C8, middle C the 24th, and C sharp is a black key",
			piano.midi[0] == 21 and piano.midi[51] == 108 and c4 == 23 and c_sharp >= 52)
	t.check("the keyboard fills the keybed, a little bigger than a real piano's 1.22 m (%.2f m), so a white key is %.1f mm wide" % [piano.length, piano.white_wide * 1000],
			absf(piano.length - 1.324) < 0.02)
	# Every key has a recorded note that loads, pitched a semitone up or down at most, so it sounds natural.
	var silent := []
	for note: int in piano.midi:
		var s: Array = piano.sample_for(note)
		if absi(s[1]) > 1 or Sounds.stream(s[0]) == null:
			silent.append(note)
	t.check("every key's note loads and is pitched a semitone at most (%d not)" % silent.size(), silent.is_empty())
	t.check("middle C plays the recorded middle C as it is, and C sharp it a semitone up",
			piano.sample_for(60) == ["piano_c4", 0] and piano.sample_for(61) == ["piano_c4", 1] and piano.sample_for(21) == ["piano_a0", 0])

	# With no hand near, the piano does no work each frame; a hand coming near wakes it.
	PushButton.fake_tips = []
	var keys_at: Vector3 = piano.key_top(c4)
	await t._go(t.left, keys_at + Vector3(2.5, 0.8, 0), 10)   # the middle of the room
	await t._go(t.right, keys_at + Vector3(2.8, 0.8, -1.0), 10)
	t.check("with both hands across the room, the piano sleeps", not piano._awake())
	await t._go(t.left, keys_at + Vector3(0.5, 0.3, 0), 5)
	t.check("a hand coming near wakes it", piano._awake())

	# A fingertip pushed into middle C plays it, and holds the key down until it lifts; its ink lines pivot with it
	# and stop clear of the wooden keybed rail below.
	var c4_line_before: Vector3 = piano._line_verts[piano._line_starts[c4] + 4]
	PushButton.fake_tips = [[piano.key_top(c4, 0.008), piano.key_top(c4, 0.008)]]
	await t._frames(3)
	var c4_line_down: Vector3 = piano._line_verts[piano._line_starts[c4] + 4]
	var c4_lowest := INF
	for vi in range(c4 * 36, c4 * 36 + 36):
		c4_lowest = minf(c4_lowest, piano._verts[vi].y)
	t.check("a fingertip pressing middle C plays it (note %d) and the key goes down" % piano.last_note, piano.last_note == 60 and piano.key_is_down(c4))
	t.check("middle C's ink outline pivots down with the key (%.1f mm) and stays above the keybed rail" % ((c4_line_before.y - c4_line_down.y) * 1000.0),
			c4_line_before.y - c4_line_down.y > 0.007 and c4_lowest >= -piano.high + 0.0004)
	PushButton.fake_tips = [[piano.key_top(c4, -0.05), piano.key_top(c4, -0.05)]]
	await t._frames(3)
	t.check("lifted off, the key and its ink outline come back up", not piano.key_is_down(c4) and piano._line_verts[piano._line_starts[c4] + 4].is_equal_approx(c4_line_before))
	var cs_line_before: Vector3 = piano._line_verts[piano._line_starts[c_sharp] + 4]
	PushButton.fake_tips = [[piano.key_top(c_sharp, 0.008), piano.key_top(c_sharp, 0.008)]]
	await t._frames(3)
	var cs_line_down: Vector3 = piano._line_verts[piano._line_starts[c_sharp] + 4]
	t.check("the black key behind it plays C sharp (note %d) and its outline pivots down with it (%.1f mm)" % [piano.last_note, (cs_line_before.y - cs_line_down.y) * 1000.0],
			piano.last_note == 61 and piano.key_is_down(c_sharp) and cs_line_before.y - cs_line_down.y > 0.005)
	PushButton.fake_tips = [[piano.key_top(c_sharp, -0.05), piano.key_top(c_sharp, -0.05)]]
	await t._frames(3)
	# Struck again while it still rings, a key's old note fades out under the new one rather than piling up.
	var first = piano._ringing.get(c4)
	PushButton.fake_tips = [[piano.key_top(c4, 0.008), piano.key_top(c4, 0.008)]]
	await t._frames(3)
	var second = piano._ringing.get(c4)
	t.check("middle C struck again plays a new note", is_instance_valid(second) and second != first and second.playing)
	await t.get_tree().create_timer(0.2).timeout
	t.check("and its old note has faded out", not is_instance_valid(first))
	PushButton.fake_tips = [[piano.key_top(c4, -0.05), piano.key_top(c4, -0.05)]]
	await t._frames(3)
	# Resting on a key's top, not pushing, plays nothing.
	piano.last_note = -1
	var a0: int = 0
	PushButton.fake_tips = [[piano.key_top(a0, 0.001), piano.key_top(a0, 0.001)]]
	await t._frames(3)
	t.check("a fingertip resting on a key plays nothing", piano.last_note == -1)
	PushButton.fake_tips = []
	await t._frames(2)

	# Keybed collision & pointing hand physics: no hollow ConcavePolygonShape3D can trap curled fingers,
	# squeezing grip over black keys to point never snatches the open fallboard lid, and a pointing
	# collision hand sweeps a two-octave glissando without snagging on the keybed.
	var has_concave := false
	for sb in t.app.house._solids.get_children():
		if sb is StaticBody3D and (sb as StaticBody3D).collision_layer == Layers.HAND_WORLD and sb.get_meta("prop", null) in [piano.prop, piano.keys_part]:
			for cs in sb.get_children():
				if cs is CollisionShape3D and (cs as CollisionShape3D).shape is ConcavePolygonShape3D:
					has_concave = true
	t.check("the piano's hand collision uses sealed convex boxes with zero hollow concave traps", not has_concave)
	if lid != null:
		await t._go(t.left, piano.key_top(c_sharp, 0.004))
		await t._grip(t.left, true)
		await t._frames(3)
		t.check("squeezing grip while playing a black key does not grab the open piano lid", lid.holder == null)
		await t._grip(t.left, false)
	var seen_left := Hands.collision_hand(t.left)
	if seen_left != null:
		var c3: int = piano.midi.find(48)
		var c5: int = piano.midi.find(72)
		Hands.set_pose(t.left, piano, "Sign 1", "Sign 1")
		Hands.sync_pointing_colliders(t.left, seen_left)
		var tip_to_ctrl: Vector3 = (t.left as Node3D).global_position - Hands.fingertip(t.left)
		var start_glide: Vector3 = piano.key_top(c3, 0.004) + tip_to_ctrl
		var end_glide: Vector3 = piano.key_top(c5, 0.004) + tip_to_ctrl
		t.left.global_position = start_glide
		seen_left.global_transform = t.left.global_transform
		await t._frames(3)
		var worst_snag := 0.0
		for step in 28:
			t.left.global_position = start_glide.lerp(end_glide, float(step + 1) / 28.0)
			await t._frames(1)
			worst_snag = maxf(worst_snag, seen_left.global_position.distance_to(t.left.global_position))
		Hands.clear_pose(t.left, piano)
		Hands.sync_pointing_colliders(t.left, seen_left)
		t.check("a pointing collision hand glides two octaves across the keybed without snagging (max lag %.3f m)" % worst_snag, worst_snag < 0.04)

	if lid == null:
		return
	# The lid, taken by its front edge and brought down part way, falls shut when let go, and latches.
	var shut_edge := _lid_front(lid)
	var shut_count := [0]
	lid.shut.connect(func(): shut_count[0] += 1)
	var lid_heard := []
	var listen := func(node: Node) -> void:
		if node is AudioStreamPlayer3D and node.stream and "piano_lid" in node.stream.resource_path:
			lid_heard.append(node.stream.resource_path.get_file())
	t.get_tree().node_added.connect(listen)
	await t._go(t.left, _at_angle(lid, shut_edge, 92) + Vector3(0.15, 0, 0))
	await t._go(t.left, _at_angle(lid, shut_edge, 92))
	await t._grip(t.left, true)
	t.check("a hand takes the piano's lid", lid.holder == t.left)
	await t._swing(t.left, lid, shut_edge, 55, 92)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(0.3, 0.2, 0), 10)
	await t._frames(60)
	t.check("let go below upright, the lid falls shut and latches (%.1f degrees, %d thud)" % [rad_to_deg(lid.angle()), shut_count[0]],
			absf(lid.angle()) < deg_to_rad(1) and lid.body.freeze and shut_count[0] == 1)
	t.check("and slams (%s)" % [lid_heard], lid_heard == ["piano_lid_shut.ogg"])
	PushButton.fake_tips = [[piano.key_top(c4, 0.008), piano.key_top(c4, 0.008)]]
	piano.last_note = -1
	await t._frames(3)
	t.check("with the lid shut, the keys play nothing", piano.last_note == -1)
	PushButton.fake_tips = []

	# Lifted past upright, it stays open.
	await t._go(t.left, shut_edge + Vector3(0.15, 0.05, 0))
	await t._go(t.left, shut_edge)
	await t._grip(t.left, true)
	await t._swing(t.left, lid, shut_edge, 94)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(0.3, 0.1, 0), 10)
	await t._frames(60)
	t.check("lifted past upright and let go, the lid stays open (%.0f degrees)" % rad_to_deg(lid.angle()), rad_to_deg(lid.angle()) > 85)

	# Led down by a hand all the way, it lands softly, also when it fell on a hand before and did not shut.
	piano._slam = 9.0
	lid_heard.clear()
	var open_edge := _at_angle(lid, shut_edge, rad_to_deg(lid.angle()))
	await t._go(t.left, open_edge + Vector3(0.15, 0, 0))
	await t._go(t.left, open_edge)
	await t._grip(t.left, true)
	await t._swing(t.left, lid, shut_edge, 0, rad_to_deg(lid.angle()))
	await t._grip(t.left, false)
	await t._frames(20)
	t.check("led shut by a hand, it lands softly (%s)" % [lid_heard], lid.body.freeze and lid_heard == ["piano_lid_shut_soft.ogg"])
	t.get_tree().node_added.disconnect(listen)
	await t._go(t.left, t.left.global_position + Vector3(0.3, 0.1, 0), 10)
	lid.set_angle(piano.START)

	# The piano's bus is dry and has a peak limiter for chords.
	var bus_idx := AudioServer.get_bus_index("Piano room")
	var has_reverb := false
	var has_limiter := false
	for e_i in range(AudioServer.get_bus_effect_count(bus_idx)) if bus_idx >= 0 else []:
		var effect := AudioServer.get_bus_effect(bus_idx, e_i)
		if effect is AudioEffectReverb:
			has_reverb = true
		if effect is AudioEffectHardLimiter:
			has_limiter = effect.ceiling_db <= -5.0
	t.check("the piano plays dry with a chord limiter below full scale", bus_idx >= 0 and not has_reverb and has_limiter)

	# Something thrown onto the keys plays the one it lands on.
	piano.last_note = -1
	piano.hit(null, piano.key_top(c4, -0.01), 3.0)
	t.check("a thing thrown onto middle C plays it", piano.last_note == 60)
	await t._frames(20)
	t.check("and the key bobs back up", not piano.key_is_down(c4))


func _music_and_bench(t: Node) -> void:
	# The open sheet music folio on the piano's ledge is loose paper, stays undisturbed by the lid,
	# can be lifted off, and snaps back onto its ledge when placed near home.
	var music: Carried = t._holdable("Loose sheet music", ROOM)
	t.check("the piano's sheet music folio is a loose paper prop with a home on the music ledge",
			music != null and music.kind == Matter.KINDS.paper and music.has_place and music.body.freeze)
	if music:
		var music_at := music.body.global_transform * music.box.get_center()
		await t._go(t.left, music_at + Vector3(0.25, 0, 0))
		await t._go(t.left, music_at)
		await t._grip(t.left, true)
		t.check("a hand takes the sheet music off the piano", music.holder == t.left)
		await t._go(t.left, music_at + Vector3(0.30, 0.05, 0), 15)
		await t._go(t.left, music_at, 15)
		await t._grip(t.left, false)
		await t._frames(5)
		t.check("placed back on the piano's music ledge, the sheet music stays there", music.body.freeze)
		await t._go(t.left, music_at + Vector3(0.35, 0.2, 0), 10)
		await _folio(t, music)

	# The piano bench is movable (11 kg wood) and supports two-handed carrying.
	var bench: Carried = t._holdable("Loose piano bench", ROOM)
	t.check("the piano bench is movable heavy wood (>= 10 kg)", bench != null and bench.body.mass >= 10.0)
	if bench:
		var b_mid := bench.body.global_transform * bench.box.get_center()
		var south_end := b_mid + Vector3(0, 0.1, 0.30)
		var north_end := b_mid + Vector3(0, 0.1, -0.30)
		await t._go(t.left, south_end + Vector3(0.25, 0.1, 0))
		await t._go(t.left, south_end)
		await t._grip(t.left, true)
		await t._go(t.right, north_end + Vector3(0.25, 0.1, 0))
		await t._go(t.right, north_end)
		await t._grip(t.right, true)
		t.check("both hands hold the heavy piano bench at once", bench.holder == t.left and bench.second_holder == t.right)
		await t._go(t.left, south_end + Vector3(0.25, 0.18, 0), 15)
		await t._go(t.right, north_end + Vector3(0.25, 0.18, 0), 15)
		await t._frames(10)
		t.check("two hands carry the piano bench back from the piano", bench.body.global_position.x > b_mid.x + 0.12)
		await t._grip(t.left, false)
		await t._grip(t.right, false)
		await t._frames(30)
		await t._go(t.left, b_mid + Vector3(0.5, 0.6, 0.3), 10)
		await t._go(t.right, b_mid + Vector3(0.5, 0.6, -0.3), 10)


# A hand folds the folio shut and open again on its desk. Without clips that is all. With clips (here two of the
# project's own recordings) the piano plays at each opening, and shutting it, a key or tidying ends that.
func _folio(t: Node, music: Carried) -> void:
	var piano: Node = _mine(t, "piano")
	var song: ShowVoice = piano._song
	if not song.has_clips():   # a local media run has real ones
		await _fold(t, piano, 150.0)
		t.check("a hand folds the folio shut", piano._folio_shut and piano._leaf_grip.holder == null)
		await _fold(t, piano, 0.0)
		t.check("and open again, and without clips the piano says nothing", not piano._folio_shut and not song.talking())
	var files: Dictionary = song._files.duplicate()
	var long := "res://sounds/cooler_hum.ogg"   # 30 s
	song.lend([long, long])
	t.check("the open folio on the desk starts nothing by itself", not song.talking())
	await _fold(t, piano, 150.0)
	t.check("shutting the folio starts nothing", not song.talking())
	await _fold(t, piano, 0.0)
	t.check("opening the folio is heard before the song", song.talking() and not song.player.playing)
	await t.get_tree().create_timer(1.2).timeout
	t.check("then the piano plays its song, from the piano", song.player.playing and song.number == 1
			and song.player.global_position.distance_to(piano.prop.global_position) < 1.5)
	await _fold(t, piano, 150.0)
	t.check("shutting the folio ends the song", not song.talking())
	await _fold(t, piano, 0.0)
	await t.get_tree().create_timer(1.2).timeout
	t.check("the next opening plays the other one", song.player.playing and song.number == 2)
	piano.play(40)
	t.check("a key ends it, fading out", not song.talking() and song.player.playing)
	await t.get_tree().create_timer(0.4).timeout
	t.check("and then the song is silent", not song.player.playing)
	await _fold(t, piano, 150.0)
	await _fold(t, piano, 0.0)
	await t.get_tree().create_timer(1.2).timeout
	t.check("and opened once more, it plays again", song.player.playing)
	var at := music.body.global_transform * music.box.get_center()
	await t._go(t.left, at + Vector3(0.25, 0, 0))
	await t._go(t.left, at)
	await t._grip(t.left, true)
	t.check("taking the folio away ends the song", music.holder == t.left and not song.talking())
	await t._grip(t.left, false)
	await t._go(t.left, at + Vector3(0.25, 0, 0))
	await _fold(t, piano, 150.0)
	piano.tidy()
	await t.get_tree().create_timer(0.4).timeout
	t.check("tidying opens the folio without a song", not piano._folio_shut and is_zero_approx(piano._leaf_angle)
			and not song.talking() and not song.player.playing)
	song._files = files
	song.tidy()
	await t._go(t.left, at + Vector3(0.35, 0.2, 0), 10)


# The left hand takes the folio's front leaf at its free edge and turns it to an angle.
func _fold(t: Node, piano: Node, degrees: float) -> void:
	var edge := func(angle: float) -> Vector3:
		return piano._folio.to_global(piano._leaf_pivot
				+ Basis(piano.FOLIO_AXIS, angle) * (piano._leaf_rest * piano._leaf_edge - piano._leaf_pivot))
	var from: float = piano._leaf_angle
	var start: Vector3 = edge.call(from)
	await t._go(t.left, start + Vector3(0.2, 0.1, 0), 8)
	await t._go(t.left, start, 8)
	await t._grip(t.left, true)
	t.check("a hand takes the folio's leaf at %.0f degrees" % rad_to_deg(from), piano._leaf_grip.holder == t.left)
	for i in 30:
		t.left.global_position = edge.call(lerpf(from, deg_to_rad(degrees), (i + 1) / 30.0))
		await t.get_tree().physics_frame
	await t.get_tree().process_frame
	await t._grip(t.left, false)


# The lid's front edge, in the world, when it is shut: as far again from the hinge line as its middle.
func _lid_front(lid: Hinge) -> Vector3:
	var rest: Transform3D = lid.get("_rest")
	var middle := rest * (lid.part as MeshInstance3D).mesh.get_aabb().get_center()
	var pivot: Vector3 = lid.get("_pivot")
	var axis: Vector3 = lid.get("_axis")
	var on_line := pivot + axis * axis.dot(middle - pivot)
	return on_line + (middle - on_line) * 1.9


func _at_angle(lid: Hinge, shut_point: Vector3, degrees: float) -> Vector3:
	var pivot: Vector3 = lid.get("_pivot")
	var axis: Vector3 = lid.get("_axis")
	return pivot + Basis(axis, deg_to_rad(degrees)) * (shut_point - pivot)


func _lamp(t: Node) -> void:
	var lamp: Node = _mine(t, "lamp", "standing lamp")
	var chain: PushButton = t._button("moving lamp chain", ROOM)
	t.check("the standing lamp has a pull chain, and starts off", lamp != null and chain != null and not lamp.on)
	if lamp == null or chain == null:
		return
	await t._press(chain)
	t.check("pulling its chain lights it", lamp.on)
	await t._press(chain)
	t.check("pulling it again puts it out", not lamp.on)

	# Playtest: "I can kind of grab onto it, but I can't move it anywhere." It is the TV room's lamp, and
	# moves as that one does: carried within its cord's reach the plug stays in; further, it comes out.
	var stand: Carried = lamp._carried
	var cord: PowerCord = lamp._power_cord
	t.check("the standing lamp is a loose metal thing a hand can carry, its cord plugged in",
			stand != null and stand.kind == Matter.of({"material": "metal"}) and cord != null and cord.plugged)
	if stand == null or cord == null:
		return
	await t._frames(5)
	t.check("standing still, its cord does no work each frame", not lamp.is_physics_processing())
	var home := stand.body.global_position
	var pole := home + Vector3.UP * 0.8   # the body stands on the middle of the lamp's foot
	await t._go(t.right, pole + Vector3(0.25, 0, 0.1))
	await t._go(t.right, pole)
	await t._grip(t.right, true)
	t.check("a hand takes it by its pole", stand.holder == t.right)
	await t._go(t.right, pole + Vector3(0.35, 0, 0.35), 40)   # out of its corner, into the room
	await t._frames(20)
	var moved := stand.body.global_position.distance_to(home)
	t.check("it comes with the hand (%.2f m), the plug still in" % moved, moved > 0.25 and cord.plugged)
	lamp.switch()
	t.check("and lights there", lamp.on)
	await t._go(t.right, pole + Vector3(2.6, 0, 1.6), 120)
	await t._frames(10)
	t.check("carried further than its cord reaches, the plug comes out and it goes out (%.2f m)" % stand.body.global_position.distance_to(home),
			not cord.plugged and not lamp.on)
	await t._grip(t.right, false)
	await t._go(t.right, pole + Vector3(2.6, 0.6, 1.6))
	stand.tidy()
	lamp.tidy()
	await t._frames(30)
	t.check("tidied, it stands in its corner (%.3f m off), plugged in (%s) and off" % [stand.body.global_position.distance_to(home), cord.plugged],
			stand.body.global_position.distance_to(home) < 0.01 and cord.plugged and not lamp.on)
	t.check("and at rest again, its cord does no work each frame", not lamp.is_physics_processing())


func _poker_and_photos(t: Node) -> void:
	# The poker lifts out of its stand and is carried.
	var poker: Carried = t._holdable("Loose poker", ROOM)
	t.check("the poker is a loose thing, metal", poker != null and poker.kind == Matter.of({"material": "metal"}))
	if poker:
		var handle := poker.body.global_transform * Vector3(poker.box.get_center().x, poker.box.end.y - 0.05, poker.box.get_center().z)
		var start := poker.body.global_position
		await t._go(t.right, handle + Vector3(0.2, 0, 0))
		await t._go(t.right, handle)
		await t._grip(t.right, true)
		t.check("a hand takes the poker by its handle", poker.holder == t.right)
		await t._go(t.right, handle + Vector3(0.35, 0.3, 0), 30)
		await t._frames(20)
		t.check("and lifts it out of the stand (it rose %.2f m)" % (poker.body.global_position.y - start.y), poker.body.global_position.y - start.y > 0.2)
		await t._grip(t.right, false)
		await t._frames(40)

	# A photo on the mantel is carried off it.
	var aunts: Carried = t._holdable("Loose photo aunts", ROOM)
	t.check("the photos on the mantel are loose things", aunts != null)
	if aunts:
		var middle := aunts.body.global_transform * aunts.box.get_center()
		await t._go(t.left, middle + Vector3(0.25, 0.05, 0))
		await t._go(t.left, middle)
		await t._grip(t.left, true)
		t.check("a hand takes a photo off the mantel", aunts.holder == t.left)
		await t._go(t.left, middle + Vector3(0.5, -0.1, 0), 30)
		await t._frames(10)
		t.check("and carries it (%.2f m)" % aunts.body.global_position.distance_to(middle), aunts.body.global_position.distance_to(middle) > 0.3)
		await t._grip(t.left, false)
		await t._frames(10)

	# A photo struck by something thrown is knocked loose: it tilts, and topples.
	var lisa: Carried = t._holdable("Loose photo lisa", ROOM)
	if lisa and poker:
		var up := lisa.body.global_basis.y
		var target := lisa.body.global_transform * lisa.box.get_center()
		poker.body.freeze = false
		poker.body.global_transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), target + Vector3(0.0, 0.0, -0.35))   # lying flat, just north of it
		poker.body.linear_velocity = Vector3(0, 0, 4.0)   # thrown south at it
		poker.body.angular_velocity = Vector3.ZERO
		await t._frames(60)
		var tilt := rad_to_deg(up.angle_to(lisa.body.global_basis.y))
		t.check("a photo hit by a thrown poker tilts or falls (%.0f degrees, moved %.2f m)" % [tilt, lisa.body.global_position.distance_to(target)],
				not lisa.body.freeze and (tilt > 10 or lisa.body.global_position.distance_to(target) > 0.1))


func _switch(t: Node) -> void:
	var switch: Node = _mine(t, "light_switch")
	var ceiling: Node = _mine(t, "lamp", "ceiling lamp")
	t.check("the living room has a light switch by the front hall arch", switch != null)
	t.check("and a ceiling lamp that is on (%s)" % (ceiling.on if ceiling else "missing"), ceiling != null and ceiling.on)
	if switch == null or ceiling == null:
		return
	# A fingertip touches the plate, comes away, and touches it again.
	var plate: Vector3 = switch._middle
	var out := Vector3.LEFT   # the plate is on the east wall: out of it is west
	var touch := func(on: bool) -> void:
		PushButton.fake_tips = [[plate + out * 0.01, plate + out * 0.01]] if on else [[plate + out * 0.2, plate + out * 0.2]]
		await t._frames(3)
	await touch.call(true)
	t.check("a fingertip on the switch darkens the room, and the ceiling lamp goes out with it", not switch.on and not ceiling.on)
	await t._frames(10)
	t.check("resting there, it doesn't flip again", not switch.on)
	await touch.call(false)
	await t._frames(30)   # it stays quiet a moment after a touch
	await touch.call(true)
	t.check("touched again, it lights the room", switch.on and ceiling.on)
	await touch.call(false)
	await t._frames(30)
	await touch.call(true)
	PushButton.fake_tips = []
	t.check("and a third touch leaves it dark, for tidying to light", not switch.on)


func _clock(t: Node) -> void:
	var clock: Node = _mine(t, "mantel_clock")
	t.check("the mantel clock has its behaviour", clock != null)
	if clock == null:
		return
	clock.show_time({"hour": 15, "minute": 0, "second": 0})
	var hour := rad_to_deg(clock.hand_angle(clock.hour_hand, clock._hour_rest))
	var minute := rad_to_deg(clock.hand_angle(clock.minute_hand, clock._minute_rest))
	t.check("at three o'clock its hour hand points to three (%.0f degrees round) and its minute hand to twelve (%.0f)" % [hour, minute],
			absf(hour - 90) < 1 and (minute < 1 or minute > 359))
	# Seen from the front (from the east), three o'clock is to the right: north, which is -z.
	var tip: Vector3 = clock.hour_hand.global_transform * Vector3.ZERO
	t.check("and three is on the right as you face the clock (the hand's middle is %.3f m north of the face's)" % (clock._pivot.z - tip.z), clock._pivot.z - tip.z > 0.01)
	clock.show_time(Time.get_time_dict_from_system())


func _fireplace_and_armchair(t: Node) -> void:
	var fp: Node = _mine(t, "fireplace")
	var chair_seat: Node = _mine(t, "couch")
	var lighter: Node = _mine(t, "grill_lighter", "mantel lighter")
	t.check("the living room has a lightable hearth fireplace, mantel lighter and sittable armchair",
			fp != null and chair_seat != null and chair_seat.seats.size() >= 1 and lighter != null)
	if fp and lighter:
		lighter.set_lit(true)
		lighter.prop.global_position = fp.coals_world() + Vector3(0.0, 0.06, 0.0)
		await t._frames(5)
		t.check("a flame on dry hearth logs leaves the fireplace off", not fp.lit)
		lighter.set_lit(false)
		fp.add_lighter_fluid(0.02)
		await t._frames(5)
		t.check("fuel on its own leaves the fireplace off", not fp.lit)
		lighter.set_lit(true)
		await t._frames(5)
		t.check("a flame lights the fueled hearth and consumes the starter fuel", fp.lit and fp.fluid_litres == 0.0)
		# The coals under the logs follow the fire: burning, dying down under a little water, out.
		var embers: MeshInstance3D = fp._hearth_root.get_node_or_null("Embers")
		var heat := func() -> float: return fp._ember_mat.get_shader_parameter("heat")
		t.check("the coals lie on the firebox floor under the logs, not floating in front of them",
				embers != null and embers.global_position.y < fp.coals_world().y - 0.05)
		t.check("the coals glow fully while the fire burns (heat %.2f)" % heat.call(), heat.call() > 0.99)
		fp.douse_at(fp.coals_world(), 0.05, 0.02)
		t.check("a splash of water dies the fire down and dims its coals (heat %.2f)" % heat.call(),
				fp.lit and heat.call() > 0.1 and heat.call() < 0.9)
		fp.douse_at(fp.coals_world(), 0.05, 0.1)
		t.check("doused out, the coals go grey (heat %.2f)" % heat.call(), not fp.lit and heat.call() == 0.0)
		t.app.house.tidy()
		await t._frames(3)
		await _hearth_song(t, fp)


# With episodes somebody sings before each new fire, some seconds after it caught, until it is doused.
func _hearth_song(t: Node, fp: Node) -> void:
	var catches := func() -> void:
		fp.add_lighter_fluid(0.02)
		fp.ignite()
	catches.call()
	t.check("without episodes nobody sings", fp.lit and not fp.singer.talking())
	fp.tidy()
	fp.singer.lend(["res://sounds/cooler_hum.ogg"])   # 30 s
	catches.call()
	t.check("with them the fire is heard first", fp.singer.talking() and not fp.singer.player.playing)
	t.check("then somebody sings before the hearth", await Spoken.begins(t, fp.singer, 1)
			and fp.singer.player.global_position.distance_to(fp.coals_world()) < 0.9)
	fp.add_lighter_fluid(0.02)
	fp.ignite()
	t.check("more fluid on the fire doesn't start it over", fp.singer.said == 1 and fp.singer.player.playing)
	fp.douse_at(fp.coals_world(), 0.05, 0.12)
	t.check("dousing the fire ends the song", not fp.lit and not fp.singer.talking() and await Spoken.quiet(t, fp.singer))
	catches.call()
	t.check("a new fire gets it again", fp.singer.talking())
	fp.tidy()
	t.check("tidying ends it", not fp.singer.talking() and await Spoken.quiet(t, fp.singer))
	fp.singer.lend([])


# Each bay curtain: an open hand pressed on it rests on it, in front of the window (it hangs behind the
# pelmet, so this is where it must know which way is into the room), and taken by its hem it draws aside.
func _curtains(t: Node) -> void:
	# A tracked hand can be a few parts per million off a unit basis after
	# composing transforms. Even a tiny turn must leave a pure rotation.
	var seen_hand := Hands.collision_hand(t.left)
	var pose := seen_hand.global_basis.orthonormalized()
	seen_hand.global_basis = pose.scaled(Vector3.ONE * 1.00002)
	seen_hand.rotate_and_collide(pose.scaled(Vector3.ONE * 1.00001))
	t.check("the collision hand sheds drift before turning against cloth",
			absf(seen_hand.global_basis.determinant() - 1.0) < 0.000002)
	for side in ["west", "east"]:
		var curtain = t._holdable("moving curtain " + side, ROOM)
		t.check("the bay window's %s curtain is cloth" % side, curtain is Cloth and not curtain.rag)
		if not curtain is Cloth:
			continue
		var cloth: Cloth = curtain
		t.check("the %s curtain faces into the room, north (%s)" % [side, cloth._out], cloth._out.dot(Vector3.BACK) < -0.9)
		var hand: XRController3D = t.left
		var middle := cloth._corner + cloth._across / 2.0 + cloth._down * 0.6
		var down := Vector3.DOWN   # the palm to the curtain, fingers up
		hand.global_basis = Basis(-cloth._out, down.cross(-cloth._out), down)
		await t._go(hand, middle + cloth._out * 0.3, 30)
		await t._frames(20)
		await t._go(hand, middle - cloth._out * 0.15, 45)   # flat onto it and on toward the window
		await t._frames(20)
		var seen: Vector3 = Hands.collision_hand(hand).global_position
		t.check("an open hand pressed on the %s curtain rests on it (%.3f m in front of the window)" % [side, (seen - cloth._wall).dot(cloth._out)],
				(seen - cloth._wall).dot(cloth._out) > 0.01)
		await t._go(hand, middle + cloth._out * 0.3, 30)
		hand.global_basis = Basis.IDENTITY
		await t._frames(72)   # let it stop swinging from the press: a hand reaching for a swinging hem shoves it away

		# Taken by its hem near its inner edge and pulled toward the side of the window, it draws aside.
		var window_middle := 2.1   # house x of the bay's middle
		var far_end_inner := absf((cloth._corner + cloth._across).x - window_middle) < absf(cloth._corner.x - window_middle)
		var inner := 0.9 if far_end_inner else 0.1   # the edge nearer the middle of the window
		var aside := (-cloth._across if far_end_inner else cloth._across).normalized()   # toward the side of the window
		var hem := cloth._corner + cloth._across * inner + cloth._down * 0.8
		await t._go(hand, hem + cloth._out * 0.3, 30)
		await t._go(hand, hem + cloth._out * 0.03, 20)
		await t._grip(hand, true)
		t.check("a hand takes the %s curtain by its hem" % side, cloth.holder == hand)
		var rings_before: Array = cloth._rings.duplicate()
		await t._go(hand, hem + aside * 0.35 + cloth._out * 0.1, 60)
		await t._grip(hand, false)
		await t._go(hand, hem + aside * 0.35 + cloth._out * 0.5, 20)
		await t._frames(144)
		var moved := 0.0
		for i in rings_before.size():
			moved = maxf(moved, absf(cloth._rings[i] - rings_before[i]))
		t.check("pulled toward the side and let go, the %s curtain stays drawn (its rings moved up to %.2f m)" % [side, moved], moved > 0.08)


# "Tidy the room" puts back everything the tests above left about: the poker and photos, the piano lid
# (shut here first), the lights (left off) and the curtains (left drawn).
func _tidy(t: Node) -> void:
	var lid: Hinge = t._holdable("moving piano lid", ROOM)
	if lid:
		lid.set_angle(0.0)
	var curtains := []
	for side in ["west", "east"]:
		curtains.append(t._holdable("moving curtain " + side, ROOM))
	t.app.house.tidy()
	await t._frames(72)
	for part_name in ["Loose photo aunts", "Loose photo lisa", "Loose poker", "Loose piano bench", "Loose sheet music"]:
		var thing: Carried = t._holdable(part_name, ROOM)
		if thing:
			t.check("tidying puts the %s back" % part_name.trim_prefix("Loose "),
					thing.body.freeze and thing.body.global_transform.origin.distance_to(thing.get("_home").origin) < 0.001)
	if lid:
		t.check("tidying stands the piano lid open again (%.0f degrees)" % rad_to_deg(lid.angle()), absf(rad_to_deg(lid.angle()) - 92) < 3)
	var switch: Node = _mine(t, "light_switch")
	var ceiling: Node = _mine(t, "lamp", "ceiling lamp")
	if switch and ceiling:
		t.check("tidying switches the living room's lights back on", switch.on and ceiling.on)
	for c in curtains:
		if c is Cloth:
			var off := 0.0   # how far any ring is from where it hangs, evenly along the rail
			for i in c._rings.size():
				off = maxf(off, absf(c._rings[i] - c._across.length() * i / (c._rings.size() - 1.0)))
			t.check("tidying hangs the %s back across its rail (rings %.3f m from home)" % [c.part.name, off], off < 0.001)


# This room's behaviour of that script, and on that prop if it says which prop it runs. Not by the
# node's name: a second "light_switch (light switch)" in the house is renamed by Godot.
# The armchair is a chair that moves: a hand on it above the cushion (its back) drags it out into the
# room, slowly, for it is heavy. Patting its cushion still sits you, wherever it now stands, and while
# you sit in it no hand can pull it from under you. "Tidy the room" puts it back.
func _armchair(t: Node) -> void:
	await t._movable_chair("armchair", ROOM, 18.0, 35.0)   # an upholstered armchair
	var chair := t._holdable("Loose armchair", ROOM) as Carried
	var couch: Node = _mine(t, "couch")
	if chair == null or couch == null or couch.seats.is_empty():
		return
	var player: Player = t.app.player
	var seat: Dictionary = couch.seats[0]
	var out := Vector3(1, 0, 1).normalized()   # south-east, into the open room, away from the standing lamp
	var top := chair.body.global_transform * Vector3(chair.box.get_center().x, chair.box.end.y, chair.box.get_center().z)
	await t._go(t.left, top + Vector3(0, 0.3, 0))
	await t._go(t.left, top)
	await t._grip(t.left, true)
	t.check("a hand above the armchair's seat takes the chair, not the cushion", chair.holder == t.left and not player.seated)
	var from := chair.body.global_position
	await t._go(t.left, top + out * 0.5 + Vector3(0, 0.02, 0), 60)   # dragged half a metre out into the room
	await t._frames(20)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.6, 0))
	await t._frames(150)
	var moved := Vector2(chair.body.global_position.x - from.x, chair.body.global_position.z - from.z).length()
	t.check("let go, the armchair stands %.2f m out from where it was, upright and asleep" % moved,
			moved > 0.35 and chair.body.global_basis.y.normalized().y > 0.99 and chair.body.sleeping)

	var cushion: AABB = seat.cushion
	var pat: Vector3 = couch._to_now() * Vector3(cushion.get_center().x, cushion.position.y + 0.1, cushion.get_center().z)
	await t._go(t.left, pat + Vector3(0, 0.3, 0))
	await t._go(t.left, pat)
	await t._grip(t.left, true)
	await t._frames(int(Player.SIT_FADE * 2.0 * 60.0) + 20)
	var eye := player.head.global_position
	var meant: Vector3 = couch._to_now() * (seat.eye as Vector3)
	t.check("patting the moved armchair's cushion sits you in it where it stands now (eyes %.3f m from its seat's, %.2f m from where it was built)" % [eye.distance_to(meant), eye.distance_to(seat.eye)],
			player.seated and eye.distance_to(meant) < 0.01 and eye.distance_to(seat.eye) > 0.3)
	await t._grip(t.left, false)
	await t._go(t.right, top + out * 0.5 + Vector3(0, 0.3, 0))
	await t._go(t.right, chair.body.global_transform * Vector3(chair.box.get_center().x, chair.box.end.y, chair.box.get_center().z))
	await t._grip(t.right, true)
	t.check("sitting in it, no hand can take the armchair from under you", chair.holder == null)
	await t._grip(t.right, false)
	await t._go(t.right, t.right.global_position + Vector3(0, 0.5, 0))
	player.stand()
	await t._frames(int(Player.SIT_FADE * 2.0 * 60.0) + 20)
	t.check("and you stand up again", not player.seated)
	t.app.house.tidy()
	await t._frames(3)
	t.check("tidying puts the armchair back by the fireplace", chair.body.freeze and chair.body.global_transform.origin.distance_to(chair._home.origin) < 0.005)


func _mine(t: Node, script: String, prop_name := "") -> Node:
	for b: Node in t.app.house.behaviours:
		var prop = b.get("prop")
		if b.get_script().resource_path == "res://behaviours/%s.gd" % script and b.get_meta("room").name == ROOM \
				and (prop_name == "" or (prop is Node and prop.name == prop_name)):
			return b
	return null
