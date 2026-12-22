# Exercise the actual standalone room, the shared Grabber and the physical rail buttons.
# godot --headless --xr-mode off --fixed-fps 72 --path godot -- --moes --run-shot-script res://tests/test_moes.gd
extends Node

const Game := preload("res://lib/pool/game.gd")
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


func stroke(a: XRController3D, b: XRController3D, lane := 0.0) -> void:
	hand(a, -0.82, lane)
	hand(b, -1.36, lane)
	await frames(15)
	down[a] = true
	await frames(4)
	check(pool.bridge.holder == a, "planted on felt")
	down[b] = true
	await frames(4)
	check(pool.butt.holder == b, "back hand takes shaft")
	for j in 12:
		hand(b, -1.36 - (j + 1) * 0.012, lane)
		await frames(1)
	check(pool.cue.locked and not pool.table.moving, "no premature stroke")
	for j in 5:
		hand(b, -1.504 + (j + 1) * 0.047, lane)
		await frames(1)
	check(pool.table.moving and pool.table.vel[0].x > 1, "forward stroke")
	down.clear()
	await frames(4)
	check(not pool.bridge.holder and not pool.butt.holder, "grips cleared")


func run(main: Node) -> void:
	app = main
	app.player.body.enabled = false
	pool = app.house.get_node("moes").find_child("pool bed", true, false).get_meta("behaviour")
	var left: XRController3D = app.player.left
	var right: XRController3D = app.player.right
	check(not app.house.has_node("kitchen"), "isolated room")
	await acoustics()
	check_urinals()
	app.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return down.has(c)
	await flush_urinals()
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
	await frames(1100)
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
