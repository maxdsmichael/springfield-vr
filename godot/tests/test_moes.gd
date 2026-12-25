# Exercise the actual standalone room, the shared Grabber and the physical rail buttons.
# godot --headless --xr-mode off --fixed-fps 72 --path godot -- --moes --run-shot-script res://tests/test_moes.gd
extends Node

const Game := preload("res://lib/pool/game.gd")
const ShowVoice := preload("res://lib/show_voice.gd")
const Spoken := preload("res://tests/spoken.gd")
var failures := 0
var down := {}
var pool
var app: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL Moe's ", what)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func hand(c: XRController3D, x: float, z: float, height := 0.09) -> void:
	c.global_transform = Transform3D(Basis(Vector3.UP, -PI / 2), pool.to_global(Vector3(x, height, z)))


func press(key: String) -> void:
	var button: PushButton = pool.furniture.buttons[key + " west"]
	var p := button.part.global_position
	PushButton.fake_tips = [[p, p]]
	await frames(12)
	PushButton.fake_tips = []
	await frames(12)


func _felt() -> void:
	var top: MeshInstance3D = pool.furniture.get_node("Walnut and cloth")
	check(top.mesh.get_surface_count() == 2, "cloth and lamp share one draw")
	var lit: StandardMaterial3D = top.get_active_material(1)
	check(lit.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED, "no screen-space streaks on the bed")
	var bed := top.mesh.surface_get_arrays(1)
	var points: PackedVector3Array = bed[Mesh.ARRAY_VERTEX]
	var colours: PackedColorArray = bed[Mesh.ARRAY_COLOR]
	var centre := 0.
	var edge := 0.
	for i in points.size():
		if points[i].length_squared() < .0001:
			centre = colours[i].g
		if points[i].distance_squared_to(Vector3(0, 0, .41)) < .0001:
			edge = colours[i].g
	check(centre > edge and edge > .2, "lamp falls off towards the rail")


func stroke(a: XRController3D, b: XRController3D, lane := 0.0) -> void:
	hand(a, -0.82, lane)
	hand(b, -1.36, lane)
	await frames(15)
	var seen := Hands.collision_hand(a)
	var wrist := seen.global_basis.get_rotation_quaternion()
	down[a] = true
	await frames(4)
	check(pool.bridge.holder == a, "planted on felt")
	check(wrist.angle_to(seen.global_basis.get_rotation_quaternion()) < .8, "bridge wrist rolls down gradually")
	down[b] = true
	await frames(4)
	check(pool.butt.holder == b, "back hand takes shaft")
	for j in 12:
		hand(b, -1.36 - (j + 1) * 0.012, lane)
		await frames(1)
	check(pool.cue.locked and not pool.table.moving, "no premature stroke")
	var planted := seen.global_basis.get_rotation_quaternion()
	check(planted.angle_to(wrist) > 1., "bridge settles into position")
	for j in 5:
		hand(b, -1.504 + (j + 1) * 0.047, lane)
		await frames(1)
	check(pool.table.moving and pool.table.vel[0].x > 1, "forward stroke")
	down.clear()
	await frames(4)
	check(not pool.bridge.holder and not pool.butt.holder, "grips cleared")
	check(pool.cue.visible and not pool.cue.guide.visible, "cue follows through after contact")
	check(planted.angle_to(seen.global_basis.get_rotation_quaternion()) < 1.2, "wrist eases out of the bridge")
	await frames(12)
	check(not pool._front.is_physics_processing() and not pool._back.is_physics_processing(), "both wrists released")
	check(wrist.angle_to(seen.global_basis.get_rotation_quaternion()) < .03, "free hand follows the controller again")


func run(main: Node) -> void:
	app = main
	app.player.body.enabled = false
	pool = app.house.get_node("moes").find_child("pool bed", true, false).get_meta("behaviour")
	var left: XRController3D = app.player.left
	var right: XRController3D = app.player.right
	check(not app.house.has_node("kitchen"), "isolated room")
	if Settings.pc_detail:
		_felt()
	await acoustics()
	await mirrors()
	check_urinals()
	app.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return down.has(c)
	await flush_urinals()
	await love_tester()
	await bar_phone()
	check(not pool.is_physics_processing(), "sleep at rest")
	for key: String in pool.audio._sounds:
		check(pool.audio._sounds[key].size() > 0, key + " is recorded")
	check(pool.audio._cloth.stream != null, "rolling recording")
	await press("GUIDE")
	check(pool.cue.help, "guide")
	await press("SKILL")
	check(pool.bot.skill == 2, "skill")
	await press("SPIN")
	check(pool.cue.spin == 1, "spin")
	await press("GAME")
	await press("RACK")
	check(pool.game.mode == Game.BOWLS and pool.game.left() == 10, "Bowlliards")
	await stroke(left, right)
	await frames(5)
	check(pool.audio._cloth.playing, "roll follows the white")
	await frames(36)
	check(not pool.cue.visible, "shaft withdrawn while the balls roll")
	await frames(1064)
	check(not pool.audio._cloth.playing, "cloth quiet at rest")
	check(pool.game.in_hand and pool.game.left() == 10 and not pool.is_physics_processing(), "settled break with ball in hand")
	pool.tidy()
	await stroke(right, left)
	await frames(1100)
	check(not pool.game.breaking and pool.table.first > 0, "eight ball break")
	pool._start(Game.PRACTICE)
	hand(left, -0.56, 0, 0.046)
	await frames(12)
	down[left] = true
	await frames(5)
	check(pool.balls.picked == 0, "white selected")
	hand(left, 0.56, 0, 0.046)
	await frames(5)
	check(pool.table.pos[0].x < 0, "blocked placement")
	hand(left, -0.41, -0.12, 0.046)
	await frames(5)
	down.clear()
	await frames(5)
	check(pool.table.pos[0].distance_to(Vector2(-0.41, -0.12)) < 0.01 and pool.balls.picked < 0, "white replaced")
	pool.tidy()
	pool.game.suit = 1
	pool.game.breaking = false
	pool.table.clear()
	# Shoot along the bar side cushion into the far corner.
	pool.table.place(0, Vector2(-0.56, -0.52))
	pool.table.place(8, Vector2(-0.30, -0.52))
	pool.balls.reset()
	pool._refresh()
	check(not pool.bridge.enabled, "must call")
	var p: Vector3 = pool.furniture.rings[2].global_position
	PushButton.fake_tips = [[p, p]]
	await frames(10)
	PushButton.fake_tips = []
	check(pool.game.called == 2 and pool.bridge.enabled, "called physical pocket")
	await stroke(left, right, -0.52)
	await frames(600)
	check(pool.game.over and "You win" in pool.game.event, "called eight down the rail")
	pool.tidy()
	pool.game.ai = true
	pool.game.suit = 1
	pool.game.breaking = false
	pool.table.clear()
	pool.table.place(0, Vector2.ZERO)
	pool.table.place(8, Vector2(0.28, 0))
	pool.bot.rng.seed = 15
	pool.balls.reset()
	pool._refresh()
	await frames(145)
	check(pool.cue.front.is_visible_in_tree() and pool.game.called >= 0, "AI lines up and calls")
	await frames(670)
	check(pool.game.over and not pool.is_physics_processing(), "AI finished and asleep")
	app.tidy()
	check(not pool.game.over and pool.game.left() == 15 and not pool.cue.visible, "tidy")
	app.grabber.squeeze = Hands.squeezing
	# As in test_house, release the audio playbacks before the mixer exits.
	app.process_mode = Node.PROCESS_MODE_DISABLED
	for player: AudioStreamPlayer3D in app.find_children("*", "AudioStreamPlayer3D", true, false):
		player.stop()
	for player: AudioStreamPlayer in app.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
	# The audio thread runs in real time even during a fixed-fps test.
	var stopped := Time.get_ticks_msec()
	while Time.get_ticks_msec() - stopped < 100:
		# With processing off a fast PC can exhaust --quit-after before
		# the mixer reaches its next real-time audio buffer.
		OS.delay_msec(4)
		await get_tree().process_frame
	print("MOES tests complete, failures=", failures)


# The PC hangs the house's mirror on the boards that are painted as mirrors. The Quest keeps the boards.
func mirrors() -> void:
	var hung := get_tree().get_nodes_in_group("mirrors")
	if not Settings.pc_detail:
		check(hung.is_empty(), "painted mirrors stay painted on the Quest")
		return
	var rooms := hung.map(func(m: Node) -> String: return m._my_room_name)
	rooms.sort()
	check(rooms == ["moes", "moes-men", "moes-office"], "a mirror over the bar, one in the men's room and one in the office, not " + str(rooms))
	var origin: Node3D = app.player.head.get_parent()
	var was := origin.global_transform
	for m: Node in hung:
		var room: String = m._my_room_name
		var out: Vector3 = m._mirror_normal
		check((app.house.view.rooms[room] as AABB).has_point(m._mirror_origin + out * 0.5), "the mirror faces the room " + room)
		await look(origin, m._mirror_origin + out * (6.0 if room == "moes" else 1.0), -out)
		check(m.active_reflection and m._pair_seen.count(1) > 0, "the mirror reflects the room " + room)
		var blank: PackedStringArray = load("res://tests/rooms/perf-mirror.gd").new()._blank(m)
		check(blank.is_empty(), "with nothing in it as a white block: " + ", ".join(blank))
		var wrong: PackedStringArray = load("res://tests/rooms/perf-mirror.gd").new()._layers(m)
		check(wrong.is_empty(), "and in its layers, or thin things flicker: " + ", ".join(wrong))
		if room == "moes":
			await look(origin, m._mirror_origin + out * 3.0, -out)   # nearer: the table is low behind the bar
			pool_in(m)
		await look(origin, m._mirror_origin + out, out)
		check(not m.active_reflection, "and rests behind your back in " + room)
	origin.global_transform = was
	await frames(4)


# The pool table's cloth, its lamp and the balls are made by the game, beside the room and not in it. The balls roll in the glass too.
func pool_in(m: Node) -> void:
	var refl: Transform3D = m.reflection_transform()
	var missing := []
	for part: MeshInstance3D in pool.furniture.find_children("*", "MeshInstance3D", true, false):
		var i: int = m._pair_src.find(part)
		if i < 0 or m._pair_dst[i].mesh != part.mesh or not m._pair_dst[i].global_transform.is_equal_approx(refl * part.global_transform):
			missing.append(part.name)
	check(missing.is_empty(), "the bar's mirror shows the whole pool table and its lamp, without " + str(missing))
	check(not m._pair_src.any(func(part: Node3D) -> bool: return pool.cue.is_ancestor_of(part) and m._pair_dst[m._pair_src.find(part)].visible),
			"the cue that is put away is not in it")
	var racks: Array = m._apart.filter(func(pair: Array) -> bool: return pair[0] is MultiMeshInstance3D and pair[0].multimesh == pool.balls.balls)
	check(racks.size() == 1 and racks[0][0].visible and racks[0][0].global_transform.is_equal_approx(refl * racks[0][1].global_transform),
			"the balls are in it, where the table is, and roll with those on it")
	check(racks.size() == 1 and pool.balls.balls.use_colors and racks[0][0].material_override.get_shader_parameter("use_vcol") == 2.0, "and each has a colour")


func look(origin: Node3D, eye: Vector3, way: Vector3) -> void:
	origin.global_basis = Basis.looking_at(way)
	origin.global_position += eye - app.player.head.global_position
	for i in 30:
		await get_tree().process_frame


# The hand shuts on the grip, and holds on for so many frames. It takes 317 to a verdict.
func squeeze(machine: Node, c: XRController3D, count: int) -> void:
	c.global_transform = Transform3D(machine.global_basis, machine.grip.to_global(Vector3(0, 0.06, 0.02)))
	down[c] = true
	await frames(count)


# Whether the hand you see has its fingertips on the round handle, not in the air beside it.
func on_handle(machine: Node, c: XRController3D) -> bool:
	return ["Middle", "Ring"].all(func(finger: String) -> bool:
		var tip: Vector3 = machine.grip.to_local(Hands.seen_bone(c, finger + "_Tip"))
		return absf(Vector2(tip.x, tip.z).length() - machine.ROUND) < 0.007)


func let_go(c: XRController3D) -> void:
	down.erase(c)
	await frames(4)


func love_tester() -> void:
	var machine = app.house.get_node("moes/love tester").get_meta("behaviour")
	var voice: ShowVoice = machine.voice
	var c: XRController3D = app.player.right
	var bright := func(row: int, share: float) -> bool: return is_equal_approx(machine.bright[row], share)
	voice.lend([])
	check(machine._run == null and not machine.is_processing() and machine.verdict == -1 and machine.level == 0.0, "the love tester waits")
	var rest: Vector3 = machine.grip.position
	await squeeze(machine, c, 5)
	check(machine.hold.holder == c and machine.testing and machine.grip.position.y < rest.y, "a hand squeezes the grip")
	check(machine.shine == null or machine.shine.visible, "the lamps light up the hand")
	var top := 0.0
	var steps := 0
	var last := 0
	for i in 330:
		await frames(1)
		top = maxf(top, machine.level)
		steps += int(machine._step != last)
		last = machine._step
	check(top > 5.5 and steps > 8, "the lamps climb and flutter")
	var first: int = machine.verdict
	check(machine.judged == 1 and not machine.testing and first in range(7) and machine.level == first + 1.0, "they settle on a verdict")
	check(range(7).all(func(row: int) -> bool: return bright.call(row, machine.LIT) == (row == first)), "which alone is bright")
	check(not voice.talking(), "without clips the bell is all you hear")
	check(on_handle(machine, c), "the fingertips lie on the handle")
	await let_go(c)
	check(machine.verdict == first and machine.grip.position == rest, "it stays lit after you let go")
	await squeeze(machine, c, 110)
	check(machine.level > 1.0 and machine.testing, "again")
	await let_go(c)
	await frames(60)
	check(machine.judged == 1 and machine.level == 0.0 and not machine._run.is_running() and not machine._hum.playing, "let go too soon: the lamps drop, and there is no verdict")
	var goals := {}
	for i in 80:
		machine.verdict = i % 7
		machine._squeeze(c)
		check(machine._goal != machine.verdict, "never the same twice in a row")
		goals[machine._goal] = true
		machine._let_go(c)
	check(goals.size() == 7, "every verdict comes up")
	voice.lend([Spoken.CLIP, Spoken.LONG, Spoken.CLIP])
	await squeeze(machine, c, 322)
	check(machine.judged == 2 and voice.talking() and not voice.player.playing, "the bell first")
	check(await Spoken.begins(self, voice, 1), "then it talks")
	check(await Spoken.quiet(self, voice), "until it is done")
	await let_go(c)
	await squeeze(machine, c, 322)
	check(await Spoken.begins(self, voice, 2), "the next verdict brings the next clip")
	var other: XRController3D = app.player.left
	await squeeze(machine, other, 20)
	check(machine.hold.holder == other and voice.talking() and not machine.testing and on_handle(machine, other), "the other hand takes the grip over: it talks on")
	await let_go(c)
	check(machine.hold.holder == other and voice.talking() and not machine.testing and machine.grip.position.y < rest.y, "...also when the first hand goes")
	await let_go(other)
	check(voice.talking(), "it talks on when you let go")
	await squeeze(machine, c, 5)
	check(not voice.talking() and machine.testing, "another squeeze ends it")
	var run: Tween = machine._run
	await squeeze(machine, other, 5)
	await let_go(c)
	check(machine.testing and machine._run == run and machine.hold.holder == other, "changing hands does not begin the test again")
	await frames(310)
	check(await Spoken.begins(self, voice, 3) and await Spoken.quiet(self, voice), "and brings the last")
	await let_go(other)
	other.global_position += Vector3.UP
	await squeeze(machine, c, 322)
	check(machine.judged == 5 and not voice.talking(), "after that it only tests for a while")
	await let_go(c)
	voice.rewind()
	await squeeze(machine, c, 100)
	machine.district_changed(false)
	check(not machine.testing and not machine._hum.playing and range(7).all(func(row: int) -> bool: return bright.call(row, machine.DARK)), "a power cut leaves it dark")
	await let_go(c)
	await squeeze(machine, c, 330)
	check(machine.judged == 5 and not voice.talking() and machine.grip.position.y < rest.y, "and the grip only clunks")
	await let_go(c)
	machine.district_changed(true)
	check(bright.call(0, machine.IDLE), "with power it waits again")
	await squeeze(machine, c, 322)
	check(voice.talking(), "it talks before tidying")
	await let_go(c)
	app.tidy()
	check(not voice.talking() and machine.verdict == -1 and machine.level == 0.0 and await Spoken.quiet(self, voice) and voice.number == 0, "tidying silences it")
	voice.lend([])


func bar_phone() -> void:
	var phone = app.house.get_node("moes/bar phone").get_meta("behaviour")
	var handset: Carried = phone._loose
	var c: XRController3D = app.player.right
	var home := handset.body.global_position
	var tone: AudioStream = load("res://sounds/dial_tone.wav")
	check(phone.slots == ShowVoice.find("moes/phone"), "the bar's phone has calls of its own")
	check(absf(phone.keys.points["5"].z - home.z) > 0.03 and phone.keys.points["5"].z > home.z, "its keys face the stools")
	phone.slots.clear()
	await frames(200)
	check(not phone.voice.playing and not phone.beep.playing, "it never rings")
	check(not phone.cord.is_processing(), "nor does its cord do anything")
	for call in 3:
		c.global_position = handset.where()
		await frames(4)
		down[c] = true
		await frames(6)
		check(handset.holder == c and phone.off_hook and phone.voice.playing and (phone.voice.stream == tone) == (call == 0),
				"picked up: " + ("a dial tone without clips" if call == 0 else "call %d" % call))
		for i in 10:
			c.global_position += Vector3(0, 0.02, 0.01)
			await frames(1)
		check(phone.voice.global_position.distance_to(handset.where()) < 0.2, "the voice is in the handset")
		check(phone.cord.is_processing() and phone.cord._drawn_b.distance_to(phone.cord._ends[1].to_global(phone.cord._at[1])) < 0.05, "the cord goes along")
		if call == 2:
			break
		for i in 10:
			c.global_position -= Vector3(0, 0.02, 0.01)
			await frames(1)
		await frames(10)
		down.erase(c)
		await frames(8)
		check(not phone.off_hook and not phone.voice.playing and handset.body.freeze, "put back, the line is dead")
		if call == 0:
			phone.next_slot = 0
			for slot in [1, 2, 3]:
				phone.slots[slot] = Spoken.CLIP
			phone._read_ahead(1)
			await frames(20)
	var key: Vector3 = phone.keys.points["3"]
	PushButton.fake_tips = [[key, key]]
	await frames(4)
	PushButton.fake_tips = []
	check(phone.beep.playing and not phone.voice.playing, "a key beeps and ends the call")
	await Spoken.wait(self, 0.2)
	await frames(60)
	check(phone.voice.playing and phone.voice.stream != tone, "and calls somebody else")
	down.erase(c)
	app.tidy()
	await frames(6)
	check(not phone.off_hook and not phone.voice.playing and handset.body.global_position.distance_to(home) < 0.01, "tidying hangs up")
	await frames(20)
	check(not phone.cord.is_processing() and phone.cord._drawn_b.distance_to(phone.cord._ends[1].to_global(phone.cord._at[1])) < 0.001, "and its cord hangs still again")


func check_urinals() -> void:
	var world := pool.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	for label in ["near urinal", "far urinal"]:
		var fixture := app.house.get_node("moes-men").find_child(label, true, false) as MeshInstance3D
		check(fixture != null, label + " present")
		if not fixture:
			continue
		# Probe the actual contact surface from inside the bowl. The old
		# rolled edges left air between the high back and the low front lip.
		var p := fixture.global_position
		p.z += fixture.get_aabb().end.z - 0.032  # measure from the finished tile face
		for sample: Vector3 in [Vector3(0, 0.57, -0.153), Vector3(0, 0.35, -0.188)]:
			var center := p + sample
			for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT]:
				var ray := PhysicsRayQueryParameters3D.create(center, center + side * 0.24, Layers.HAND_WORLD)
				var hit := world.intersect_ray(ray)
				check(not hit.is_empty() and absf(center.distance_to(hit.position) - 0.15) < 0.02,
						label + " solid side " + str(side))
		var start := p + Vector3(0, 0.52, -0.20)
		var drain := world.intersect_ray(PhysicsRayQueryParameters3D.create(
				start, start + Vector3.DOWN * 0.5, Layers.HAND_WORLD))
		check(not drain.is_empty() and absf(drain.position.y - p.y - 0.115) < 0.01, label + " clear path down to grate")


func flush_urinals() -> void:
	var room := app.house.get_node("moes-men") as Node3D
	var near = room.find_child("near urinal", true, false).get_meta("behaviour")
	var far = room.find_child("far urinal", true, false).get_meta("behaviour")
	var lever: PushButton = near.handle
	var rest := lever.part.global_transform
	var pin := lever.part.to_global(-lever._arm)
	var admitted := WaterDrain.urinal_supply_litres
	var drained := WaterDrain.total_drained_litres
	check(not near.is_processing() and not near.wash.visible, "dry at rest")
	# Enter from above. A brush should move the lever without tripping it.
	var p := rest.origin + Vector3.UP * 0.05
	PushButton.fake_tips = [[p, p]]
	await frames(12)
	p = rest.origin + Vector3.UP * 0.013
	PushButton.fake_tips = [[p, p]]
	await frames(4)
	check(lever.depth > 0.0 and near.flushes == 0, "partial stroke")
	p = rest.origin - Vector3.UP * 0.018
	PushButton.fake_tips = [[p, p]]
	await frames(15)
	check(near.flushes == 1 and near.wash.visible and far.flushes == 0, "only the pressed bowl rinses")
	check(lever.part.to_global(-lever._arm).distance_to(pin) < 0.0001 and
			not lever.part.global_basis.is_equal_approx(rest.basis), "lever pivots at the collar")
	check(near.supplied > 0.0 and near.discharged == 0.0, "water leaves the lip before reaching the grate")
	check(near.voice.playing and near.voice.bus == &"Walls moes-men", "flush uses the tiled room bus")
	await frames(25)
	check(near.flushes == 1 and near.discharged > 0.0, "held lever meters one flush")
	PushButton.fake_tips = []
	await frames(5)
	check(lever.part.global_transform.is_equal_approx(rest), "lever springs back")
	await press_lever(lever)
	check(near.flushes == 1, "a second press cannot overlap an active flush")
	var finger: XRController3D = app.player.left
	var wet := near.wash.to_global(near._origin + Vector3(0.012, 0.88, -0.094)) as Vector3
	PushButton.fake_tips = [[wet, wet, finger]]
	await frames(8)
	check(finger.get_meta("wet_until_ms", 0) > Time.get_ticks_msec(), "a fingertip in the rinse gets wet")
	PushButton.fake_tips = []
	var right: XRController3D = app.player.right
	var saved := right.global_transform
	right.global_position = far.handle.part.global_position
	down[right] = true
	app.grabber.take(right, far.handle.grip)
	await frames(3)
	right.global_position += Vector3.DOWN * 0.038
	await frames(10)
	check(far.flushes == 1 and far.wash.visible, "gripping the second lever works during the first flush")
	down.clear()
	app.grabber.release(right)
	right.global_transform = saved
	await frames(6)
	var balance := WaterDrain.summary(get_tree())
	var input := WaterDrain.urinal_supply_litres - admitted
	var output := WaterDrain.total_drained_litres - drained
	check(absf(input - output - balance.urinal_transit_litres) < 0.00001, "two simultaneous rinses conserve water")
	await frames(295)
	for unit in [near, far]:
		check(not unit.is_processing() and not unit.wash.visible, "rinse stops and sleeps")
		check(absf(unit.drain.drained_litres - unit.LITRES) < 0.00001, "metered volume reaches its own drain")
	check(absf(WaterDrain.urinal_transit_litres) < 0.00001, "grates clear")
	check(absf(WaterDrain.total_drained_litres - drained - 2.0 * near.LITRES) < 0.00001,
			"both drains reported their full volume")
	await press_lever(lever)
	check(near.flushes == 2, "valve can be used again")
	await frames(12)
	var final_volume: float = near.LITRES + near.supplied
	app.tidy()
	check(not near.is_processing() and not near.voice.playing and not near.wash.visible and
			absf(WaterDrain.urinal_transit_litres) < 0.00001, "tidy settles the rinse")
	check(absf(near.drain.drained_litres - final_volume) < 0.00001, "tidy drains only the water already supplied")


func press_lever(lever: PushButton) -> void:
	var p := lever.part.global_position - Vector3.UP * 0.017
	PushButton.fake_tips = [[p, p]]
	await frames(12)
	PushButton.fake_tips = []
	await frames(6)


func acoustics() -> void:
	var walls: SoundWalls = app.house.walls
	check(walls.responses.size() == 4 and walls.view.portals.size() == 3, "four surveyed rooms with three doorways")
	if not walls.responses.has("moes-men"):
		return
	var men: SoundWalls.RoomReverb = walls.responses["moes-men"]
	var office: SoundWalls.RoomReverb = walls.responses["moes-office"]
	var landing: SoundWalls.RoomReverb = walls.responses["moes-landing"]
	check(men.rt60 > office.rt60 and men.tail.wet > office.tail.wet, "tile rings longer than the office")
	check((men.early != null) == Settings.pc_detail, "reflection tier")
	check(pool.audio._voices[0].bus == &"Walls moes", "the rack and cue play through the tavern")
	var door: Door
	for portal: Dictionary in walls.view.portals:
		if "moes-men" in portal.rooms:
			door = portal.door
	check(door != null, "men's door exists")
	if not door:
		return
	var shut := Vector3(men.rt60, landing.rt60, office.rt60)
	door.set_angle(door.high)
	await frames(45)
	check(men.rt60 < shut.x and landing.rt60 < shut.y and is_equal_approx(office.rt60, shut.z), "only the two rooms on the door change")
	door.set_angle(0.0)
	await frames(50)
	check(absf(men.rt60 - shut.x) < 0.001 and walls._changing.is_empty(), "closing settles")
	var voice := AudioStreamPlayer3D.new()
	add_child(voice)
	for name: String in walls.view.rooms:
		voice.global_position = (walls.view.rooms[name] as AABB).get_center()
		walls.place(voice)
		check(voice.bus == StringName("Walls " + name), "carried sound changes room in " + name)
	voice.queue_free()
	# A visible gap can still be blocked by an old door in the scenery mesh.
	app.doorways.set_all(true, true)
	await frames(8)
	var world := pool.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	for portal: Dictionary in walls.view.portals:
		for height: float in [0.25, 1.0, 1.65]:
			var center: Vector3 = portal.box.get_center()
			center.y = height
			var ray := PhysicsRayQueryParameters3D.create(center + Vector3.LEFT * 0.28,
					center + Vector3.RIGHT * 0.28, Layers.WORLD | Layers.DOORS | Layers.FURNITURE)
			ray.hit_back_faces = true
			check(world.intersect_ray(ray).is_empty(), "open passage at " + str(center))
	app.doorways.set_all(false, true)
	await frames(50)
