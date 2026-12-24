# The garage's own test, run by tests/test_house.gd (see README.md here): the big door going up and down
# from its wall button, the house door to the kitchen hallway, every tool coming off the workbench and the
# pegboard, and the bare bulb's pull chain.
extends RefCounted

const ROOM := "garage"
const OFFSET := Vector2(11.12, -3.64)   # the garage's south-west corner in the house, as its spec says
const Programme := preload("res://lib/radio_programme.gd")
const Spoken := preload("res://tests/spoken.gd")
const TOOLS := {"hammer": "metal", "level": "metal", "tape measure": "plastic", "small saw": "metal", "big saw": "metal",
		"screwdriver": "metal", "big screwdriver": "metal", "drill": "plastic", "wrench": "metal"}


func run(t: Node) -> void:
	await _big_door(t)
	await _driveway(t)
	await _joined(t)
	await _house_door(t)
	await _car_doors(t)
	await _tools(t)
	await _level_and_tape(t)
	await _wash_car(t)
	await _yard_tools_and_heavy_props(t)
	await _drill_hose_car_and_vent(t)
	await _vice_hose_and_drill_fit(t)
	await _car_wash_drain_and_glass(t)
	await _yard_work(t)
	await _rakes(t)
	await _spice_rack(t)
	await _drivers(t)
	await _parked_cars_rest(t)
	await _bulb(t)
	await _car_lids(t)   # finishes outside, behind the sedan


func _yard_work(t: Node) -> void:
	var yard: Node = t._behaviour("yard_tools (garden tool rack)")
	t.check("the yard rack has four hand tools and both blowers", yard and yard.tools.size() == 6)
	if not yard:
		return
	t.app.house.tidy()
	t.app.player.spawn(at(4,4.65,0), 0)
	await t._frames(4)
	var real_trigger: Callable = t.app.grabber.trigger
	var pulled := {}
	t.app.grabber.trigger = func(hand): return pulled.get(hand, false)
	for tool: Carried in [yard.blower, yard.thrower]:
		var grip := Vector3(-.31,.38,0) if tool == yard.blower else Vector3(0,.93,-.46)
		var where := tool.body.to_global(grip)
		await t._go(t.left, where)
		await t._grip(t.left, true)
		t.check("the handle takes " + tool.body.name, tool.holder == t.left)
		pulled[t.left] = true
		await t._frames(12)
		t.check(tool.body.name + " spins up at the trigger", yard._rev[tool] > .2 and yard._motors[tool].playing)
		if tool == yard.blower:
			var motor: AudioStreamPlayer3D = yard._motors[tool]
			var rising := Vector2(motor.pitch_scale, motor.volume_db)
			await t._frames(12)
			t.check("the blower reaches the recorded speed and loops at its motor",
					motor.stream == Sounds.looping("leaf_blower") and motor.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD
					and motor.get_parent() == tool.body and is_equal_approx(motor.pitch_scale, 1.0)
					and rising.x < motor.pitch_scale and rising.y < motor.volume_db)
		if tool == yard.thrower:
			t.check("the auger turns inside the intake", absf(yard.auger.rotation.x) > .02)
		pulled[t.left] = false
		await t._grip(t.left, false)
		await t._frames(32)
		t.check(tool.body.name + " winds down on release", yard._rev[tool] == 0 and not yard._motors[tool].playing)
		t.app.house.tidy()
	t.app.grabber.trigger = real_trigger
	var p: Vector3 = yard._at[0]
	var start: Transform3D = yard.blower.body.global_transform
	yard.blower.body.global_transform = Transform3D(Basis(Vector3.UP,-PI/2), yard.to_global(p-Vector3(0,.075,1.1)))
	yard._blow(.12)
	t.check("air from the actual nozzle moves a leaf", yard._speed[0].z > 1)
	yard.blower.body.global_transform = start
	yard._at[0] = Vector3(4,.01,-.105)
	yard._speed[0] = Vector3(0,0,2)
	yard.set_snow(false, 0.0)
	yard._advance(0, .02)
	t.check("a shut door catches the leaves", yard._at[0].z < 0 and yard._speed[0].z == 0)
	yard.set_snow(true, 1.0)
	t.check("snow collects on the driveway side", yard._at[0].z > 0)
	yard._at[0] = yard.to_local(yard.thrower.body.to_global(Vector3(0,.04,.45)))
	yard._throw(1.0)
	t.check("the auger throws snow out of the high chute", yard._at[0].y > .6 and yard._speed[0].x < -2)
	yard.set_snow(false, 0.0)
	t.app.house.tidy()


# Tread on the head of a rake that lies on the lawn and its handle comes up at you, with a knock of wood. With
# episodes the next groan of the row follows. Swung into your own head, a rake in your hand does the same.
func _rakes(t: Node) -> void:
	var yard: Node = t._behaviour("yard_tools (garden tool rack)")
	var knocks := [0]
	var listen := func(node: Node) -> void:
		if node is AudioStreamPlayer3D and node.stream and "land_wood" in node.stream.resource_path:
			knocks[0] += 1
	t.get_tree().node_added.connect(listen)
	var spot := Vector3(3.0, -0.34, -9.8)   # the lawn behind the house
	var beside := spot + Vector3(-1.0, 0.02, 0)
	for i in yard.RAKES:
		var rake: Carried = yard.tools[i]
		var name_it: String = rake.looks.name
		t.app.player.spawn(beside, -PI / 2)
		rake.body.freeze = false
		rake.body.linear_velocity = Vector3.ZERO
		rake.body.angular_velocity = Vector3.ZERO
		rake.body.global_transform = Transform3D(Basis(Vector3.BACK, PI / 2), spot + Vector3(rake.box.end.y - 0.07, 0.12, 0))
		await t._frames(100)
		var tines: Vector3 = yard._tines(rake)
		t.check("the %s lies on the lawn (%s)" % [name_it, tines], absf(rake.body.global_basis.y.y) < yard.LIES and rake.body.linear_velocity.length() < 0.1)
		yard.groan.lend([])
		var top := -1.0
		knocks[0] = 0
		t.app.player.spawn(Vector3(tines.x, spot.y + 0.02, tines.z), -PI / 2)
		for f in 40:
			await t.get_tree().physics_frame
			top = maxf(top, yard._handle(rake).y)
			if knocks[0] > 0:
				break
		t.check("trodden on, the %s comes up and knocks you (handle %.2f m over the lawn)" % [name_it, top - spot.y],
				knocks[0] == 1 and top - spot.y > 0.9 and not yard.groan.talking())
		await t._frames(150)
		t.check("it falls back, and standing on it does nothing more", yard._sprung == null and absf(rake.body.global_basis.y.y) < yard.LIES)
		yard.groan.lend([Spoken.CLIP, Spoken.CLIP])
		for n in [1, 2]:
			t.app.player.spawn(beside, -PI / 2)
			await t._frames(20)
			tines = yard._tines(rake)
			t.app.player.spawn(Vector3(tines.x, spot.y + 0.02, tines.z), -PI / 2)
			t.check("with episodes groan %d follows the knock of the %s" % [n, name_it], await Spoken.begins(t, yard.groan, n)
					and yard.groan.player.global_position.distance_to(t.app.head.global_position) < 0.8)
			if n == 1:
				t.check("and another within a second doesn't", not yard.groan.say())
			await Spoken.quiet(t, yard.groan)
			await t._frames(150)
			await Spoken.wait(t, yard.groan.pause)
		t.app.house.tidy()
		await t._frames(4)

	# In your own hand, upright as it hung: brought to your head at a swing, and then slowly.
	var held: Carried = yard.tools[1]
	t.app.player.spawn(at(4, 4.65, 0), 0)
	await t._frames(6)
	yard.groan.lend([Spoken.CLIP, Spoken.CLIP])
	await t._go(t.left, held.body.global_position)
	await t._grip(t.left, true)
	var head: Vector3 = t.app.head.global_position
	var near := Vector3(head.x, head.y - 0.2, head.z)
	await t._go(t.left, near + Vector3(-0.6, 0, -0.1), 40)
	t.check("a rake in the hand is no trouble at arm's length", held.holder == t.left and not yard.groan.talking())
	await t._go(t.left, near + Vector3(-0.08, 0, -0.1), 16)
	t.check("swung into your own head, it gets a groan", yard.groan.talking())
	await Spoken.quiet(t, yard.groan)
	await Spoken.wait(t, yard.groan.pause)
	var said: int = yard.groan.said
	await t._go(t.left, near + Vector3(-0.12, 0, -0.1), 5)
	await t._go(t.left, near + Vector3(-0.05, 0, -0.1), 5)
	t.check("only once for each time it comes to it", yard.groan.said == said and not yard.groan.talking())
	await t._go(t.left, near + Vector3(-0.6, 0, -0.1), 30)
	await t._go(t.left, near + Vector3(-0.08, 0, -0.1), 150)
	t.check("brought there slowly, it does nothing", yard.groan.said == said and not yard.groan.talking())
	await t._go(t.left, near + Vector3(-0.6, 0, -0.1), 30)
	await t._go(t.left, near + Vector3(-0.08, 0, -0.1), 16)
	t.check("the next swing gets the next groan", await Spoken.begins(t, yard.groan, said % 2 + 1))
	await t._grip(t.left, false)
	t.app.house.tidy()
	t.check("tidying ends it", not yard.groan.talking() and await Spoken.quiet(t, yard.groan))
	yard.groan.lend([])
	t.get_tree().node_added.disconnect(listen)


# The crooked spice rack on the bench: with episodes, picking it up gets a word about such racks.
func _spice_rack(t: Node) -> void:
	var bench: Node = t._behaviour("workbench (workbench)")
	var rack: Carried = t._holdable("Loose spice rack", ROOM)
	t.check("the bench listens to the crooked spice rack", rack != null and bench.rack == rack and bench.rack_voice != null)
	if rack == null or bench.rack_voice == null:
		return
	var voice: Node = bench.rack_voice
	await _take_rack(t, rack)
	t.check("without episodes it is only a rack", rack.holder == t.left and not voice.talking() and voice.said == 0)
	await t._grip(t.left, false)
	t.app.house.tidy()
	await t._frames(4)
	voice.lend([Spoken.LONG, Spoken.LONG])
	await _take_rack(t, rack)
	t.check("picked up, it is about to talk", rack.holder == t.left and voice.talking() and not voice.player.playing)
	await t._go(t.left, t.left.global_position + Vector3(-0.3, 0.15, 0))
	t.check("and does, where you hold it", await Spoken.begins(t, voice, 1)
			and voice.player.global_position.distance_to(rack.body.global_transform * rack.box.get_center()) < 0.05)
	await t._go(t.left, t.left.global_position + Vector3(0.3, -0.14, 0))
	await t._grip(t.left, false)
	await t._frames(30)
	t.check("put down, it talks on", rack.holder == null and voice.talking())
	await _take_rack(t, rack)
	t.check("picked up again, it stops", rack.holder == t.left and not voice.talking() and await Spoken.quiet(t, voice))
	await t._grip(t.left, false)
	await _take_rack(t, rack)
	t.check("then it is quiet for some time", rack.holder == t.left and voice.pause >= 60.0 and not voice.talking())
	await t._grip(t.left, false)
	voice._quiet_until = 0.0   # that time is over
	await _take_rack(t, rack)
	t.check("and has the next word after it", await Spoken.begins(t, voice, 2))
	t.app.house.tidy()
	t.check("tidying silences it", not voice.talking() and await Spoken.quiet(t, voice) and voice.number == 0)
	await t._grip(t.left, false)
	voice.lend([])


func _take_rack(t: Node, rack: Carried) -> void:
	var middle := rack.body.global_transform * rack.box.get_center()
	await t._go(t.left, middle + Vector3(-0.3, 0.1, 0))
	await t._go(t.left, middle)
	await t._grip(t.left, true)


func _check_grade(t: Node, car: Node) -> void:
	# Check the mesh itself, since a parked car can have a perfectly
	# level seat and still float by one axle after the ramp changes.
	var road: Node = t.app.weather.fall.drive
	var body: MeshInstance3D = car.prop
	var lowest := [INF, INF, INF, INF]
	for i in body.mesh.get_surface_count():
		var vertices: PackedVector3Array = body.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for p in vertices:
			var world := body.to_global(p)
			var corner := (1 if p.x > 0 else 0) + (2 if p.z > 0 else 0)
			lowest[corner] = minf(lowest[corner], world.y - road.floor_at(world.z))
	t.check("each tire rests within a millimetre of the drive (%s)" % [lowest],
			lowest.all(func(clearance: float) -> bool: return absf(clearance) < .001))
	var pitch: float = (road.floor_at(6.5) - road.floor_at(8.5)) / 2.0
	t.check("the seat, wheel and controls follow the drive", car.frame.global_basis.y.is_equal_approx(Vector3(0, 1, pitch).normalized()))


func _drivers(t: Node) -> void:
	var cars := [t._behaviour("marges_car (marges car)")]
	if t.app.house.has_node("front-porch"):
		cars.append(t._behaviour("homers_car (homers car)"))
	t.check("both cars hear the same programmes", cars.all(func(car: Node) -> bool: return car.radio.sent == cars[0].radio.sent))
	t.check("and each has its own horn", cars.size() < 2 or cars[0]._horn.stream != cars[1]._horn.stream)
	for car: Node in cars:
		t.check("each car has four doors, two wipers and a radio", car and car.doors.size()==4 and car._blades.size()==2 and car.radio.keys.size()==3)
		if not car:
			continue
		var title: String = car.prop.name
		# Stand clear of the swing. Each door stops at the player's body.
		t.app.player.spawn(car.frame.to_global(Vector3(-1.5,0,1.65)),0)
		await t._frames(6)
		if car.sedan:
			_check_grade(t, car)
			for door: Door in car.doors:
				var handle: Vector3 = door.knobs[0].global_position
				await t._go(t.left, handle)
				await t._grip(t.left, true)
				await t._swing(t.left, door, handle, 47)
				t.check("the sedan opens by its %s (%.1f degrees)" % [door.part.name, rad_to_deg(door.angle())],
						door.holder == t.left and door.angle() > deg_to_rad(33))
				await t._grip(t.left, false)
				door.tidy()
			await t._press(car.horn_button)
			await t._press(car.headlight_button)
			t.check("the sedan's horn and lights work", car.honks > 0 and car.headlights_on)
		var driver: Door
		for door: Door in car.doors:
			if door.part.name == &"moving car door front left":
				driver = door
		t.check(title + " blocks sitting through a closed door", not car.driver_seat.allowed.call(t.left))
		driver.set_angle(driver.high)
		await t._go(t.left, car.driver_seat.part.global_position)
		await t._grip(t.left, true)
		await t._grip(t.left, false)
		await t._frames(55)
		t.check(title + " seats the driver behind the wheel", t.app.player.seat_eye.is_equal_approx(car.frame.to_global(car.DRIVER_EYE_LOCAL)))
		driver.tidy()
		await _radio(t, car)
		await _horn(t, car)
		var home: Transform3D = car._blades[0].transform
		await t._press(car.washer_button)
		await t._frames(12)
		t.check(title + " sprays and sweeps the windscreen", car.wash._wash_water > 0 and not home.is_equal_approx(car._blades[0].transform))
		car._process(2.5)
		t.check(title + " parks the wipers", home.is_equal_approx(car._blades[0].transform) and car.wash._swept > .1)
		car.wash.weather("storm",1.0)
		t.check(title + " beads up in the rain", car.wash._weather == Vector2.RIGHT)
		car.wash.weather("snow",0.0)
		t.check(title + " is sheltered under cover", car.wash._weather == Vector2.ZERO)
		await t.app.player.stand()
		await t._frames(4)
		_wash_outside(t,car)
		car.tidy()
		await _until(t, func() -> bool: return not car.radio.is_processing())
		t.check(title + " resets to dusty and quiet", is_zero_approx(car.wash.clean_progress()) and car.radio.station == -1
				and not car.radio.hiss.playing and not car.radio.programme.playing)
	t.app.house.tidy()
	t.app.player.spawn(at(4.1,3.1,0), 0)
	await t._frames(4)


# As long as a finger keeps the pad in, and no longer. Then one hears its end.
func _horn(t: Node, car: Node) -> void:
	var button: PushButton = car.horn_button
	var out := button._out_at()
	var into: Vector3 = ((button.part.get_parent() as Node3D).global_basis * button._push).normalized()
	var home := out - into * (button._face - button.travel - .002)
	var off := out - into * (button._face + .05)
	PushButton.fake_tips = [[off, off]]
	await t._frames(4)
	var honks: int = car.honks
	var before: bool = car._horn.playing
	PushButton.fake_tips = [[home, home]]
	await t._frames(6)
	var steps := 0
	while car._horn.playing and steps < 90:
		steps += 1
		await t._frames(1)
	PushButton.fake_tips = [[off, off]]
	await t._frames(6)
	PushButton.fake_tips = []
	var ends := 0
	for node in t.get_tree().current_scene.get_children():
		if node is AudioStreamPlayer3D and node.stream and node.stream.resource_path.get_file() == car.horn_file("end") + ".ogg":
			ends += 1
	t.check("%s: its horn sounds as long as the pad is in (%d of 90 steps), and ends once as it comes out (%d)" % [car.prop.name, steps, ends],
			not before and car.honks == honks + 1 and steps == 90 and not car._horn.playing and ends == 1)


# A parked car does nothing. The sky and the big door tell it when something changes, and it works only while its wipers
# move, or while the door runs over the wagon's tail.
func _parked_cars_rest(t: Node) -> void:
	var sky: Node = t.app.weather
	var was := [sky.mode, sky.season]
	var opener: Node = t._behaviour("garage_door (garage door opener)")
	var yard: Node = t._behaviour("yard_tools (garden tool rack)")
	var wagon: Node = t._behaviour("marges_car (marges car)")
	var cars: Array[Node] = [wagon]
	if t.app.house.has_node("front-porch"):
		cars.append(t._behaviour("homers_car (homers car)"))
	var resting := func() -> bool: return cars.all(func(car: Node) -> bool: return not car.is_processing())
	# How much rain, and how much snow falls on each: the wagon stands under the roof, the sedan on the drive.
	var meets := func(what: Vector2, storm: bool) -> bool: return cars.all(func(car: Node) -> bool:
		return car.wash._weather.is_equal_approx(what if car.sedan else what * opener.opening) and car.radio._storm == storm)
	sky.configure("clear", "summer")
	await t._frames(3)
	t.check("both parked cars rest", resting.call() and meets.call(Vector2.ZERO, false))
	sky.configure("rain", "summer")
	t.check("rain falls on the sedan alone, and both rest on", resting.call() and meets.call(Vector2(.69, 0), false))
	sky.configure("storm", "summer")
	t.check("a storm is in both radios at once, and both rest on", resting.call() and meets.call(Vector2.RIGHT, true))

	opener.seconds = 2.0
	opener.press()
	var began := Time.get_ticks_msec()
	var most := 0.0
	var late := 0.0
	var wet := 0.0
	var alone := true
	while opener.heading != 0 and Time.get_ticks_msec() - began < 6000:
		await t.get_tree().process_frame
		var now: float = wagon.wash._weather.x
		most = maxf(most, now - wet)
		late = maxf(late, opener.opening - now)
		wet = now
		alone = alone and (opener.heading == 0 or wagon.is_processing()) and (cars.size() == 1 or not cars[1].is_processing())
	t.check("while the door runs the rain comes in over the wagon's tail, at most %.2f of it in one step and %.2f behind the door" % [most, late], most < .3 and late < .3)
	t.check("the wagon works for that, and the sedan does not", alone)
	await t._frames(1)
	t.check("the door is up: all the rain, and both rest again", opener.opening == 1.0 and resting.call() and meets.call(Vector2.RIGHT, true))
	sky.configure("snow", "winter")
	t.check("snow comes in there too, and lies before the yard tools", resting.call() and meets.call(Vector2.DOWN, false) and yard._snow and yard._opening == 1.0)
	opener.tidy()
	t.check("the door is put down: the wagon is dry at once", resting.call() and meets.call(Vector2.DOWN, false) and yard._opening == 0.0)
	opener.seconds = 8.0
	sky.configure("clear", "summer")

	for car: Node in cars:
		var home: Transform3D = car._blades[0].transform
		car._wash_glass(null)
		await t._frames(6)
		t.check(car.prop.name + " works while its wipers move", car.is_processing() and not home.is_equal_approx(car._blades[0].transform))
		began = Time.get_ticks_msec()
		while car._wipe_time > 0.0 and Time.get_ticks_msec() - began < 6000:
			await t.get_tree().process_frame
		await t.get_tree().process_frame
		t.check(car.prop.name + " rests as they lie down", resting.call() and home.is_equal_approx(car._blades[0].transform))
	# Tidy in the middle of all of it: the door half way, the blades up.
	opener.press()
	for car: Node in cars:
		car._wash_glass(null)
	await t._frames(12)
	t.app.house.tidy()
	t.check("and after Tidy both rest", resting.call() and meets.call(Vector2.ZERO, false))
	await t._frames(3)
	t.check("for good", resting.call())
	sky.configure(was[0], was[1])


# Waits until something is so, a few seconds at most. Says whether it is.
func _until(t: Node, so: Callable, seconds := 5.0) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not so.call() and Time.get_ticks_msec() < end:
		await t._frames(1)
	return so.call()


# The radio, without clips and then with the project's own recordings on the air.
func _radio(t: Node, car: Node) -> void:
	var radio: Node = car.radio
	var title: String = car.prop.name
	var player: AudioStreamPlayer3D = radio.programme
	var own: Array = radio.sent
	var still := func() -> bool: return not radio.is_processing()
	if not own.any(func(sent: RefCounted) -> bool: return sent.has_clips()):   # a local media run has real stations
		await t._press(radio.keys[1])
		await t._press(radio.keys[1])
		await _until(t, still)
		t.check(title + " has nothing but static without clips, and does no work",
				radio.station == 1 and radio.hiss.playing and not player.playing and not radio.is_processing())
		radio.tidy()

	var long := ProjectSettings.globalize_path("res://sounds/cooler_hum.ogg")   # 30 s
	var short := ProjectSettings.globalize_path("res://tests/media/clips/tv-room/phone/1.ogg")   # 0.6 s
	radio.sent = []
	for i in 3:
		radio.sent.append(Programme.new([[long, short], [short], [long]]))
	for i in 2:
		radio.sent.append(Programme.new([[short], [], []], .5))
	for i in 3:
		await t._press(radio.keys[i])
		await _until(t, func() -> bool: return player.playing and still.call())
		t.check(title + " tunes " + radio.CALLS[i], radio.station == i and is_equal_approx(radio.frequency, radio.MHZ[i])
				and player.playing and not radio.hiss.playing and not radio.is_processing())
	var kbbl: RefCounted = radio.sent[2]
	var song: Array = kbbl.piece
	t.check(title + " knows how long its song is (%.1f s), and evens out how loud (%.1f dB)" % [song[1], song[2]],
			absf(song[1] - 29.8) < .1 and song[2] != 0.0 and absf(song[2]) <= kbbl.TRIM)

	# Its time goes on while the needle is elsewhere.
	await t._press(radio.keys[1])
	await _until(t, func() -> bool: return radio._sender == radio.sent[1])
	kbbl._began -= 10.0
	await t._press(radio.keys[2])
	await _until(t, func() -> bool: return radio._sender == kbbl and player.playing)
	t.check(title + " finds the song further along when it comes back (%.1f s)" % player.get_playback_position(),
			is_same(radio._piece, song) and player.get_playback_position() > 10.0)
	await t._press(radio.keys[1])
	await _until(t, func() -> bool: return radio._sender == radio.sent[1])
	kbbl._began -= 30.0
	await t._press(radio.keys[2])
	await _until(t, func() -> bool: return radio._sender == kbbl and player.playing)
	t.check(title + " missed the end of the song, the call and the next song, and is in the advertisement (%.1f s)" % player.get_playback_position(),
			is_same(kbbl.piece, kbbl._parts[2][0]) and is_same(radio._piece, kbbl.piece) and player.get_playback_position() > 8.0)

	# The same key again: the next piece, from its beginning. A short one is followed by the next by itself.
	await t._press(radio.keys[2])
	await _until(t, func() -> bool: return is_same(radio._piece, song))
	t.check(title + " skips to the next piece at a second press", is_same(radio._piece, song) and player.get_playback_position() < 1.0)
	await t._press(radio.keys[2])
	var call_ended := [false]
	player.finished.connect(func() -> void: call_ended[0] = true, CONNECT_ONE_SHOT)
	await _until(t, func() -> bool: return is_same(radio._piece, kbbl._parts[1][0]))
	t.check(title + " has a station call between two songs", is_same(radio._piece, kbbl._parts[1][0]))
	await _until(t, func() -> bool: return is_same(radio._piece, kbbl._parts[0][1]))
	t.check(title + " goes on with the next song by itself", call_ended[0] and is_same(radio._piece, kbbl._parts[0][1]))

	# The weak voices between the stations.
	radio.tuning.turn_to(radio.tuning.high * inverse_lerp(88, 108, radio.WEAK_MHZ[0]))
	radio._update()
	await _until(t, func() -> bool: return not player.playing, 1.0)
	t.check(title + " says nothing at once when the needle comes past a weak voice", radio.station == 3 and not player.playing)
	await _until(t, func() -> bool: return player.playing)
	await t._frames(8)
	t.check(title + " finds a weak voice in the static when the needle stands there (%.1f dB)" % player.volume_db,
			player.playing and radio.hiss.playing and radio._heard.x < .3 and radio._sender == radio.sent[3])
	await _until(t, func() -> bool: return not player.playing)
	t.check(title + " leaves the static alone for a while after it", not player.playing and radio.hiss.playing)
	t.check(title + " hears it again if the needle stays", await _until(t, func() -> bool: return player.playing))
	radio.tuning.turn_to(radio.tuning.high * inverse_lerp(88, 108, 106.0))
	radio._update()
	await _until(t, still)
	t.check(title + " loses it when the needle moves on", radio.station == -1 and not player.playing and radio.hiss.playing)

	await t._press(radio.keys[2])
	await _until(t, func() -> bool: return player.playing)
	var knob: Knob = radio.tuning
	var before: float = radio.needle.position.x
	await t._go(t.right, knob.part.global_position)
	await t._grip(t.right, true)
	t.right.global_basis = Basis(car.frame.global_basis.z, .3)   # to 100.6, short of the weak voice
	await _until(t, func() -> bool: return not player.playing)
	t.check(title + " wrist tuning moves the needle into static", knob.holder == t.right and radio.needle.position.x < before and radio.station == -1 and radio.hiss.playing)
	var between: float = radio.frequency
	radio.set_storm(true)
	await _until(t, func() -> bool: return player.playing)
	t.check(title + " carries distant jazz through the static during a storm",
			radio.station == 0 and radio.hiss.playing and player.playing and radio.frequency == between)
	radio.set_storm(false)
	await _until(t, still)
	t.check(title + " returns to static as the storm passes", radio.station == -1 and not player.playing)
	await t._grip(t.right, false)
	t.right.global_basis = Basis.IDENTITY

	await t._press(radio.keys[2])
	await _until(t, func() -> bool: return player.playing)
	radio.tidy()
	t.check(title + " fades its station out rather than cutting it", player.playing and radio.station == -1)
	await _until(t, still)
	t.check(title + " is silent when tidied, and does no work", not player.playing and not radio.hiss.playing and not radio.is_processing())
	for sent: RefCounted in radio.sent:
		sent.let_go()
	radio.sent = own


# Cover the parked car from outside with the same physics rays and fan the nozzle uses.
# No spray from underneath or through a closed door should be needed to finish.
func _wash_outside(t: Node, car: Node) -> void:
	var wash: Node = car.wash
	var state: PhysicsDirectSpaceState3D = car.get_world_3d().direct_space_state
	for axis: Vector3 in [Vector3.UP,Vector3.LEFT,Vector3.RIGHT,Vector3.BACK,Vector3.FORWARD]:
		var across := Vector3.RIGHT if axis.x == 0 else Vector3.BACK
		var up := Vector3.BACK if axis.y != 0 else Vector3.UP
		var edge := 15 if axis.x != 0 else 6
		for i in range(-edge, edge + 1):
			for j in range(-15 if axis.y != 0 else 1, 16 if axis.y != 0 else 9):
				var target := across * i * .16 + up * j * .16
				var start := target + axis * (1.52 if axis.y else (1.17 if axis.x else 2.54))
				var ray := PhysicsRayQueryParameters3D.create(car.frame.to_global(start),car.frame.to_global(target),Layers.HAND_WORLD|Layers.HINGED)
				var hit := state.intersect_ray(ray)
				if hit and hit.collider.has_meta(&"car_wash") and hit.collider.get_meta(&"car_wash") == wash:
					wash.spray(hit.collider, hit.position, hit.normal, 1.85, .08)
	var parts := []
	for coat in wash._coats.values():
		parts.append([coat.scores,coat.totals])
	t.check("%s can finish all eleven sections from outside (%d, %s)" % [car.prop.name, wash.panels_completed, parts],
			wash.total_panels == 11 and wash.panels_completed == 11 and wash.all_clean and is_equal_approx(wash.clean_progress(),1.0))


# The independent mesh sweep crosses a closed shutter. Check the two
# allowed paths here, with each section in its real place along the track.
func _gate_clearance(t: Node, shutter: Node, gate: Hinge) -> void:
	var panels: Array[MeshInstance3D] = []
	for section: MeshInstance3D in shutter.sections:
		panels.append(section)
		for detail in section.get_children():
			if detail is MeshInstance3D:
				panels.append(detail)
	var closed := gate.body.global_transform * gate._box
	var clear := true
	var locked := true
	for step in 51:
		shutter.opening = step / 50.0
		shutter._place()
		if step < 50 and gate.takeable(t.left):
			locked = false
		for panel in panels:
			if closed.intersects(panel.global_transform * panel.mesh.get_aabb()):
				clear = false
	t.check("the moving shutter clears the closed hatch", clear)
	t.check("a partly open shutter keeps the hatch latched", locked and gate.takeable(t.left))
	var lowest := INF
	for panel in panels:
		var bounds := panel.global_transform * panel.mesh.get_aabb()
		lowest = minf(lowest, bounds.position.y)
	var gap := INF
	for step in 51:
		gate.set_angle(gate.high * step / 50.0)
		var bounds := gate.body.global_transform * gate._box
		gap = minf(gap, lowest - bounds.end.y)
	t.check("the entire hatch arc clears the raised shutter (%.0f mm)" % (gap * 1000), gap > 0)
	gate.tidy()


# Approach each catch from outside. The same rays that find a shut lid
# must see the engine or the load floor through the actual opening.
func _car_lids(t: Node) -> void:
	var shutter: Node = t._behaviour("garage_door (garage door opener)")
	t.app.house.tidy()
	var cars := [t._behaviour("marges_car (marges car)")]
	if t.app.house.has_node("front-porch"):
		cars.append(t._behaviour("homers_car (homers car)"))
	for car: Node in cars:
		t.check("the car has a hood and a rear lid", car != null and car.lids.size() == 2)
		if car == null or car.lids.size() != 2:
			continue
		var state := car.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
		t.app.player.spawn(car.frame.to_global(Vector3(1.48,0,.5)),0)
		for lid: Hinge in car.lids:
			var label: String = str(car.prop.name, " ", lid.part.name)
			var front := lid.part.name == &"moving car hood"
			var gate := lid.part.name == &"moving car liftgate"
			var origin := Vector3(0,1.12,-1.56 if front else 1.97)
			var target := Vector3(origin.x,.38,origin.z)
			var handle := Vector3(0,.76,2.285)
			if front:
				handle.z = -2.28 if car.sedan else -2.355
			if gate:
				handle = Vector3(0,.71,2.287)
				origin = Vector3(0,.61,2.58)
				target = Vector3(0,.61,1.17)
				t.check(label + " waits for the shutter", not lid.takeable(t.left))
				_gate_clearance(t, shutter, lid)
			await t._frames(5)
			var ray := PhysicsRayQueryParameters3D.create(car.frame.to_global(origin), car.frame.to_global(target), Layers.HAND_WORLD|Layers.HINGED)
			var hit := state.intersect_ray(ray)
			t.check(label + " catches the hand and jet when closed", hit.get("collider") == lid.body and lid.body.get_meta("car_wash",null) == car.wash)
			var hand: XRController3D = t.left if front else t.right
			var at_grip: Vector3 = car.frame.to_global(handle)
			await t._go(hand, at_grip)
			await t._grip(hand, true)
			t.check(label + " can be taken at the lip", lid.holder == hand)
			var angle := rad_to_deg(lid.high) - 2.0
			await t._swing(hand,lid,at_grip,angle)
			await t._grip(hand,false)
			await t._go(hand, hand.global_position + Vector3.RIGHT*.23 + Vector3.UP*.15)
			await t._frames(15)
			var held := rad_to_deg(lid.angle())
			t.check(label + " stays raised after release (%.1f degrees)" % held, absf(held-angle)<4)
			hit = state.intersect_ray(ray)
			t.check(label + " exposes a solid compartment", hit.has("collider") and hit.collider.has_meta("prop") and hit.collider.get_meta("prop") == car.prop)
			if gate:
				shutter.press()
				t.check("the shutter waits for the liftgate to latch", shutter.heading == 0 and not shutter._hum.playing)
				var gate_box: AABB = lid.part.global_transform * lid.part.mesh.get_aabb()
				t.check("the liftgate clears the raised shutter", gate_box.end.y < shutter.door_box().position.y)
				var down := PhysicsRayQueryParameters3D.create(car.frame.to_global(Vector3(0,.75,1.97)),car.frame.to_global(Vector3(0,.33,1.97)),Layers.HAND_WORLD)
				hit = state.intersect_ray(down)
			if not front:
				t.check(label + " has a reachable cargo floor", hit.has("position") and absf(car.frame.to_local(hit.position).y - .473) < .004)
			var grip_local: Vector3 = lid._rest.affine_inverse() * at_grip
			await t._go(hand,lid.part.to_global(grip_local))
			await t._grip(hand,true)
			await t._frames(3)
			t.check(label + " can be taken again while open (distance %.3f)" % lid.distance(hand.global_position), lid.holder == hand)
			await t._swing(hand,lid,at_grip,1.5,held)
			await t._grip(hand,false)
			await t._frames(28)
			t.check(label + " latches with the hand off it", lid.body.freeze and absf(lid.angle()) < .01)
			if gate:
				shutter.press()
				t.check("the shutter can close after the gate clicks home", shutter.heading == -1 and not lid.takeable(hand))
				shutter.tidy()
			lid.set_angle(lid.high * .7)
			t.app.house.tidy()
			t.check(label + " resets with Tidy", lid.body.freeze and absf(lid.angle()) < .01)
	t.app.house.tidy()


func _car_doors(t: Node) -> void:
	var car: Node = t._behaviour("marges_car (marges car)")
	t.check("the wagon has four separate passenger doors", car != null and car.doors.size() == 4)
	if car == null:
		return
	for door: Door in car.doors:
		var label := String(door.part.name)
		t.check(label + " has its own handle", door.knobs.size() == 1)
		if door.knobs.is_empty():
			continue
		var handle: Vector3 = door.knobs[0].global_position
		await t._go(t.left, handle)
		await t._grip(t.left, true)
		t.check("a hand takes " + label + " by its handle", door.holder == t.left)
		await t._swing(t.left, door, handle, 52)
		t.check(label + " opens outward with the hand", door.angle() > deg_to_rad(45.0) and absf(door.knobs[0].global_position.x - handle.x) > 0.35)
		var side := -1.0 if label.ends_with("left") else 1.0
		var z := 0.72 if "rear" in label else -0.27
		var ray := PhysicsRayQueryParameters3D.create(car.prop.to_global(Vector3(side*1.10, .72, z)), car.prop.to_global(Vector3(side*.78, .72, z)), Layers.HAND_WORLD | Layers.HINGED)
		var hit: Dictionary = car.prop.get_world_3d().direct_space_state.intersect_ray(ray)
		t.check(label + " leaves a real opening into the cabin", hit.is_empty())
		await t._swing(t.left, door, handle, 2, 52)
		await t._grip(t.left, false)
		await t._frames(40)
		t.check(label + " latches again", door.body.freeze and absf(door.angle()) < .02)
	t.app.house.tidy()



# Aim the real nozzle at the hood to cover jet collision and wash registration together.
func _wash_car(t: Node) -> void:
	var car: Node = t._behaviour("marges_car (marges car)")
	var hose: Node = t._behaviour("garden_hose (garden hose)")
	if not car or not hose:
		t.check("the garage has a car and hose to wash it", false)
		return
	var above: Vector3 = car.prop.to_global(Vector3(0.0, 1.72, -1.70))
	var ray := PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * 1.6, Layers.HAND_WORLD | Layers.HINGED)
	var hit: Dictionary = car.prop.get_world_3d().direct_space_state.intersect_ray(ray)
	t.check("the hood catches the stream on its washable surface", hit.has("collider") and hit.collider.get_meta(&"car_wash", null) == car.wash)
	if hit.is_empty() or hit.collider.get_meta(&"car_wash", null) != car.wash:
		return
	var before: Transform3D = hose.nozzle.body.global_transform
	var aim := Basis(Quaternion((hose._tip as Vector3).normalized(), Vector3.DOWN))
	hose.nozzle.body.global_transform = Transform3D(aim, above - aim * hose._mouth)
	var dirt: float = car.wash.remaining_at(hit.collider, hit.position)
	hose._spray(1.0, null)
	var partial: float = car.wash.remaining_at(hit.collider, hit.position)
	t.check("the first splash starts lifting dirt at the actual jet tip", partial < dirt and partial > 0.0)
	hose._stop_water()
	hose.nozzle.body.global_transform = before
	for i in 60:
		car.wash.spray(hit.collider, hit.position, hit.normal, 1.0, 1.0 / 72.0)
	t.check("the washed spot reaches clean and the paint beside it stays dirty",
		car.wash.remaining_at(hit.collider, hit.position) < 0.01 and car.wash.remaining_at(hit.collider, hit.position + Vector3.RIGHT * 0.45) > 0.99)
	if car.doors.is_empty():
		return
	var door: Door = car.doors[0]
	var panel := door.part as MeshInstance3D
	var middle := panel.mesh.get_aabb().get_center()
	door.set_angle(door.high * 0.60)
	await t._frames(4)
	for i in 60:
		car.wash.spray(door.body, panel.to_global(middle), Vector3.LEFT, 1.0, 1.0 / 72.0)
	door.set_angle(0.0)
	await t._frames(4)
	t.check("a spot washed on an open door stays clean when it closes", car.wash.remaining_at(door.body, panel.to_global(middle)) < 0.01)


# A point in the garage's own metres (x east, y north, z up) in Godot's axes.
static func at(x: float, y: float, z: float) -> Vector3:
	return Vector3(OFFSET.x + x, z, -(OFFSET.y + y))


# Press the wall button: the opener hums and the door rises. Pressed again while it moves, it stops; the
# next press brings it down, and it settles shut with a thud. Then all the way up, where it lies flat
# under the ceiling, clear of the doorway and the car, and down again.
func _big_door(t: Node) -> void:
	var opener: Node = t._behaviour("garage_door (garage door opener)")
	var button: PushButton = t._button("moving garage door button", ROOM)
	var outside: PushButton = t._button("moving outside garage button", "front-porch")
	t.check("the garage has buttons inside and on the driveway", opener != null and button != null and outside != null)
	if opener == null or button == null or outside == null:
		return
	var face: AABB = outside.part.global_transform * outside.part.mesh.get_aabb()
	t.check("the outside button stands proud of the west jamb", face.end.x < at(.35, 0, 0).x and face.position.z > at(0, -.24, 0).z + .01)
	t.check("the big door is in four sections", opener.sections.size() == 4)
	var shut: AABB = opener.door_box()
	var doorway := AABB(at(0.35, 0.0, 0.0), Vector3(4.9, 2.13, 0.001))   # the opening, on the wall's inside face
	t.check("shut, the door covers the whole doorway (%s)" % shut, shut.grow(0.001).position.x <= doorway.position.x and shut.end.x >= doorway.end.x
		and shut.position.y <= 0.01 and shut.end.y >= 2.13 and shut.size.z < 0.08 and absf(shut.end.z - doorway.position.z) < 0.01)
	t.check("the door starts shut and still", opener.opening == 0.0 and opener.heading == 0)
	opener.seconds = 2.0   # quicker than in the house, so the whole house test fits its time
	var moves := [0]
	var count := func() -> void: moves[0] += 1
	opener.moved.connect(count)


	await t._press(outside)
	t.check("pressing from the driveway starts the same opener", opener.heading == 1 and opener._hum.playing)
	await t.get_tree().create_timer(0.4).timeout
	var part_way: float = opener.opening
	t.check("a moment later it is on its way up (%.0f%%, tipped %.0f degrees)" % [part_way * 100, opener.angle()], part_way > 0.1 and part_way < 0.4 and opener.angle() > 3.0 and opener.door_box().position.y > 0.01)
	await t._press(button)
	await t._frames(20)
	t.check("pressed while moving, it stops where it is, and the hum stops", opener.heading == 0 and absf(opener.opening - part_way) < 0.08 and not opener._hum.playing)
	await t._press(outside)
	t.check("stopped from inside, another press outside sends it back down", opener.heading == -1 and opener._hum.playing)
	await t.get_tree().create_timer(part_way * opener.seconds + 1.0).timeout
	t.check("it comes to rest shut, and the hum stops", opener.opening == 0.0 and opener.heading == 0 and not opener._hum.playing
		and opener.door_box().is_equal_approx(shut))

	t.check("it said so at each start and each stop (%d times)" % moves[0], moves[0] == 4)

	await t._press(button)
	await t.get_tree().create_timer(opener.seconds + 1.0).timeout
	var up: AABB = opener.door_box()
	t.check("pressed once more, it runs all the way up and stops there (%.0f degrees)" % opener.angle(), opener.opening == 1.0 and opener.heading == 0 and not opener._hum.playing)
	t.check("up, it lies flat under the ceiling, clear of the doorway's top (%.2f to %.2f m)" % [up.position.y, up.end.y], up.size.y < 0.08 and up.position.y > 2.05 and up.end.y < 2.4)
	t.check("and it reaches back into the garage over the car (%.2f m)" % (doorway.position.z - up.position.z), doorway.position.z - up.position.z > 2.0)
	var car := t.app.house.get_node(ROOM).find_child("marges car", true, false) as MeshInstance3D
	var roof := (car.global_transform * car.mesh.get_aabb()).end.y
	t.check("the car's roof (%.2f m) is well under it" % roof, roof < up.position.y - 0.4)
	var motor := t.app.house.get_node(ROOM).find_child("garage door opener motor", true, false) as MeshInstance3D
	var motor_box := motor.global_transform * motor.mesh.get_aabb()
	t.check("and it stops short of the opener on the ceiling", up.position.z > motor_box.end.z)

	# Something thrown at the button presses it too: the tape measure, thrown west at it from half a metre
	# off the wall, strikes it (the path a real throw takes: Carried strikes, Holdable.strike, the
	# behaviour's hit) and the door comes down. Nobody is in the garage, so it rests until the tape
	# flies: the flying tape wakes itself and the room it is in, so the button works.
	var presses: int = opener.presses
	var tape: Carried = t._holdable("Loose tape measure", ROOM)
	t.check("the tape measure is there to throw", tape != null)
	var view: RoomView = t.app.house.view
	if tape:
		var aim: Vector3 = button.part.global_position
		t.app.player.spawn(Vector3(2, 0, -2), 0.0)   # away from the front yard: with the big door up, the yard is next to the garage
		await t._frames(2)
		view.settle()
		t.check("before the throw, nobody is near the garage, so it rests", not view.on or (not view.awake.has(ROOM) and not tape.can_process() and not button.can_process()))
		tape.body.freeze = false
		tape.body.global_transform = Transform3D(Basis.IDENTITY, aim + Vector3(0.5, 0, 0))
		tape.body.linear_velocity = Vector3(-5.0, 0.4, 0)   # thrown west at the button, a touch upward against falling
		tape.body.angular_velocity = Vector3.ZERO
		for i in 60:
			await t._frames(1)
			if opener.presses > presses:
				break
		t.check("a thrown tape measure striking the button presses it, and the door starts down", opener.presses == presses + 1 and opener.heading == -1)
		t.check("the flying tape woke the garage", not view.on or (view.awake.has(ROOM) and button.can_process()))
		await t.get_tree().create_timer(0.5).timeout
		t.check("and the button comes back out", not button.down)
		t.check("one thrown object cannot stop the door again as it falls past the plate",
				opener.presses == presses + 1 and opener.heading == -1)
	await t.get_tree().create_timer(0.3).timeout

	# Tidying shuts it at once, silent.
	moves[0] = 0
	t.app.house.tidy()
	await t._frames(3)
	t.check("and once when it is put (%d)" % moves[0], moves[0] == 1)
	opener.moved.disconnect(count)
	t.check("tidying shuts the door and stops it", opener.opening == 0.0 and opener.heading == 0 and not opener._hum.playing and opener.door_box().is_equal_approx(shut))
	opener.seconds = 8.0
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	await t._frames(3)


# The big door leads out onto the driveway (rooms/front-porch). Shut, it stops you and hides the yard
# from the garage and the garage from the yard. Up, the yard is drawn through the doorway, and the stick
# walks you out under it, across the apron and down the drive to the level of the lawn. What looking
# out costs is printed (GARAGE DOOR VIEW).
func _driveway(t: Node) -> void:
	var opener: Node = t._behaviour("garage_door (garage door opener)")
	var view: RoomView = t.app.house.view
	if opener == null or not view.on or not view.rooms.has("front-porch"):
		t.check("the garage door leads out to the front yard", false)
		return
	t.check("the garage's big doorway leads to the front yard", "front-porch" in view.neighbours(ROOM))
	var inside := at(4.1, 2.0, 1.6)
	var outside := at(4.1, -3.0, 1.3)   # on the drive, 3 m out from the door
	t.check("out on the drive you are in the front yard (%s)" % [view.rooms_at(outside)], view.rooms_at(outside) == ["front-porch"])
	t.check("and on the apron just outside the door too (%s)" % [view.rooms_at(at(4.1, -0.8, 1.6))], view.rooms_at(at(4.1, -0.8, 1.6)) == ["front-porch"])
	var camera := Camera3D.new()
	camera.fov = 90.0
	t.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(inside, outside)
	await t._frames(3)
	view.settle()
	var shut_cost := _drawn(view)
	t.check("door shut, looking at it from the garage, the yard isn't drawn", not view.drawn.has("room front-porch"))
	opener.opening = 1.0
	opener._place()
	await t._frames(3)
	view.settle()
	var open_cost := _drawn(view)
	t.check("door up, the yard is drawn through the doorway", view.drawn.has("room front-porch"))
	print("GARAGE DOOR VIEW from the garage, looking out: door shut %d rooms, %d things, %d triangles; door up %d rooms, %d things, %d triangles: the open door adds %d rooms, %d things, %d triangles." % [
			shut_cost[0], shut_cost[1], shut_cost[2], open_cost[0], open_cost[1], open_cost[2], open_cost[0] - shut_cost[0], open_cost[1] - shut_cost[1], open_cost[2] - shut_cost[2]])
	camera.look_at_from_position(inside, at(1.0, 5.0, 1.0))
	await t._frames(3)
	view.settle()
	t.check("door up but looking the other way, into the garage, the yard isn't drawn", not view.drawn.has("room front-porch"))
	camera.look_at_from_position(outside, inside)
	await t._frames(3)
	view.settle()
	var in_cost := _drawn(view)
	t.check("from the drive, looking in under the open door, the garage is drawn", view.drawn.has("room " + ROOM))
	opener.tidy()
	await t._frames(3)
	view.settle()
	var out_cost := _drawn(view)
	t.check("door shut, from the drive the garage isn't drawn, but the door itself is", not view.drawn.has("room " + ROOM) and opener.sections[0].is_visible_in_tree())
	print("GARAGE DOOR VIEW from the drive, looking in: door shut %d rooms, %d things, %d triangles; door up %d rooms, %d things, %d triangles." % [
			out_cost[0], out_cost[1], out_cost[2], in_cost[0], in_cost[1], in_cost[2]])
	t.app.head.make_current()
	camera.queue_free()

	var body: XRToolsPlayerBody = t.app.player.body
	var stick: XRToolsMovementProvider = t.Stick.new()
	body._movement_providers.append(stick)
	t.app.player.spawn(at(4.1, 1.6, 0.0), PI)   # east of the car, facing the big door
	await t._frames(30)
	stick.push = Vector2(0, t.app.player.walker.max_speed)
	for i in 250:
		await t.get_tree().physics_frame
	var stopped := body.global_position
	t.check("the shut door stops you like a wall (you are at %s)" % stopped, stopped.z < at(0, 0.05, 0).z and stopped.z > at(0, 0.6, 0).z)
	opener.opening = 1.0
	opener._place()
	var on_slope := Vector3.ZERO
	for i in 1500:
		await t.get_tree().physics_frame
		if on_slope == Vector3.ZERO and body.global_position.z > at(0, -3.84, 0).z:   # half way down the slope
			on_slope = body.global_position
		if body.global_position.z > at(0, -7.98, 0).z:
			break
	var out := body.global_position
	stick.push = Vector2.ZERO
	t.check("the apron outside is level with the garage floor, and half way down the slope you are half way down (%.2f m)" % on_slope.y, on_slope.y < -0.1 and on_slope.y > -0.25)
	t.check("door up, the stick walks you out and down the drive to the level of the lawn (you are at %s)" % out, out.z > at(0, -7.98, 0).z and absf(out.y + 0.33) < 0.02)
	body._movement_providers.erase(stick)
	stick.free()
	opener.tidy()
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	await t._frames(5)


# What the room view has on: rooms, things, and their triangles.
func _drawn(view: RoomView) -> Array:
	var things := 0
	var triangles := 0
	for n in view._shown.size():
		var vi: Node = view._nodes[n]
		if view._shown[n] != 1 or not is_instance_valid(vi):
			continue
		things += 1
		if vi is MeshInstance3D and vi.mesh is ArrayMesh:
			for s in vi.mesh.get_surface_count():
				triangles += (vi.mesh.surface_get_array_index_len(s) if vi.mesh.surface_get_array_index_len(s) > 0 else vi.mesh.surface_get_array_len(s)) / 3
		elif vi is MeshInstance3D and vi.mesh:
			triangles += vi.mesh.get_faces().size() / 3
	return [view.drawn.keys().filter(func(k: String) -> bool: return k.begins_with("room ")).size(), things, triangles]


# Each skin has thickness. A ray through the roof crosses both the
# headliner and the roof panel. Check for enclosure above, below and
# in front of the controls, independent of the number of layers.
func _inside(mi: MeshInstance3D, point: Vector3) -> bool:
	var faces := mi.mesh.get_faces()
	var origin := mi.to_local(point)
	for direction: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.FORWARD]:
		var covered := false
		for i in range(0, faces.size(), 3):
			if Geometry3D.ray_intersects_triangle(origin,direction,faces[i],faces[i+1],faces[i+2]) != null:
				covered = true
				break
		if not covered:
			return false
	return true


# How things are joined (headset review cards 50 to 56): the tools hang against the pegboard, the saws
# are solid, the car is a closed body with its steering wheel inside and its lamps its own lenses, and
# the door button's plate stands proud of the wall.
func _joined(t: Node) -> void:
	t.app.house.tidy()
	await t._frames(3)
	var room: Node = t.app.house.get_node(ROOM)
	var board := at(0, 5.818, 0).z   # the pegboard's face
	for name: String in ["tape measure", "level", "wrench", "small saw", "big saw"]:
		var thing: Carried = t._holdable("Loose " + name, ROOM)
		if thing == null:
			t.check("the %s hangs on the pegboard" % name, false)
			continue
		var box: AABB = thing.body.global_transform * thing.box
		t.check("the %s hangs against the pegboard, not out in front of it (%.0f mm off)" % [name, (box.position.z - board) * 1000], absf(box.position.z - board) < 0.012 and thing.body.freeze)
	for name: String in ["small saw", "big saw"]:
		var saw: Carried = t._holdable("Loose " + name, ROOM)
		if saw:
			var size: Vector3 = saw.box.size
			var thin := minf(size.x, minf(size.y, size.z))
			t.check("the %s is a solid model with a handle (%.0f mm thick, %.2f m long)" % [name, thin * 1000, maxf(size.x, maxf(size.y, size.z))], thin > 0.012 and thin < 0.03)

	var car := room.find_child("marges car", true, false) as MeshInstance3D
	var car_b: Node = t._behaviour("marges_car (marges car)")
	var wheel := car.find_child("steering wheel", false, false) as MeshInstance3D
	t.check("Marge's car has its steering wheel", car_b != null and wheel != null)
	if car_b and wheel:
		var out := []
		for i in 16:   # round the outside of the rim
			var rim: Vector3 = wheel.global_transform * (Vector3(cos(i * TAU / 16), 0, sin(i * TAU / 16)) * 0.175)
			if not _inside(car, rim):
				out.append(rim)
		t.check("every point of the steering wheel's rim is inside the car's body, behind the windshield (%d of 16 are out: %s)" % [out.size(), out], out.is_empty())
		t.check("and so are the horn pad and the headlight knob", _inside(car, car_b.horn_button.part.global_position) and _inside(car, car_b.headlight_button.part.global_position))
		t.check("a point over the bonnet isn't: the body is closed, so inside can be told from outside", not _inside(car, car.to_global(Vector3(-0.44, 1.1, -1.6))) and not _inside(car, car.to_global(Vector3(0, 0.1, 0))))
		var body_box: AABB = car.global_transform * car.mesh.get_aabb()
		for lamps: MeshInstance3D in [car_b._tail_lenses, car_b._head_lenses]:
			t.check("the car's lamps are its own lenses", lamps != null and lamps.get_parent() == car)
			if lamps:
				var box: AABB = lamps.global_transform * lamps.mesh.get_aabb()
				t.check("the %s sit in the body, not out from it (%s)" % [lamps.name, box], body_box.grow(0.002).encloses(box))
		var was: bool = car_b.headlights_on
		if not was:
			car_b.toggle_headlights()
		t.check("lit, the lenses themselves glow", car_b._tail_lenses.material_override != null and car_b._head_lenses.material_override != null)
		car_b.toggle_headlights()
		t.check("off, they are as the car is painted", car_b._tail_lenses.material_override == null)
		if was:
			car_b.toggle_headlights()

	var plate := room.find_child("garage door button plate", true, false) as MeshInstance3D
	t.check("the door button has a plate", plate != null)
	if plate:
		var box: AABB = plate.global_transform * plate.mesh.get_aabb()
		t.check("the plate is a solid box proud of the wall and let into it (%.0f mm out, %.0f mm in)" % [(box.end.x - OFFSET.x) * 1000, (OFFSET.x - box.position.x) * 1000],
				box.end.x - OFFSET.x > 0.01 and OFFSET.x - box.position.x > 0.001)

	var bench_b: Node = t._behaviour("workbench (workbench)")
	if bench_b:
		bench_b.vice_knob.turn_to(TAU)
		bench_b.vice_knob.turned.emit(1)
		await t._frames(3)
		t.check("one turn of the vice's handle winds its jaw half way out (%.3f m)" % bench_b.vice_jaw.offset(), absf(bench_b.vice_jaw.offset() - bench_b.vice_jaw.high / 2) < 0.005)
		t.check("and the handle rides out with the jaw", bench_b.vice_knob.get_parent().global_position.x < at(4.84, 0, 0).x)
		bench_b.tidy()
	var hose_b: Node = t._behaviour("garden_hose (garden hose)")
	if hose_b:
		t.check("the hose's tap is turned by its own handle", String(hose_b.spigot_knob.get_parent().name) == "moving hose tap")
		var tap: Knob = hose_b.spigot_knob
		t.check("the horizontal tap handle turns about its upright stem", (tap.part.global_basis * tap.axis).normalized().dot(Vector3.UP) > 0.999)


# The door to the kitchen hallway swings into the garage on its knob and latches again. Opened all the
# way it stands against the west wall, clear of the car.
func _house_door(t: Node) -> void:
	var door: Door = t._holdable("kitchen hallway door", ROOM)
	t.check("the garage has the door to the kitchen hallway, and it is a door", door != null)
	if door == null:
		return
	t.check("it starts shut and latched", absf(door.angle()) < 0.001 and door.body.freeze)
	var knob: Node3D = door.knobs.filter(func(k: Node3D) -> bool: return String(k.name).ends_with("knob"))[0]
	var held := knob.global_position
	t.check("its knob on this side is in the garage", held.x > OFFSET.x)
	var latched := []
	door.shut.connect(func(): latched.append(true))
	# With nobody near, the garage rests, and its door with it (lib/room_view.gd). A hand coming to the
	# knob wakes it in time: the door is taken and follows the hand as if it had never rested.
	var view: RoomView = t.app.house.view
	await t._go(t.left, Vector3(2, 1.5, -2), 5)
	await t._frames(2)
	view.settle()
	t.check("with nobody near, the garage and its house door rest", not view.on or (not view.awake.has(ROOM) and not door.can_process()))
	await t._go(t.left, held + Vector3(0.25, 0, 0))
	await t._go(t.left, held)
	t.check("a hand at its knob wakes it", not view.on or (view.awake.has(ROOM) and door.can_process()))
	await t._grip(t.left, true)
	t.check("a hand takes the house door by its knob", door.holder == t.left)
	await t._swing(t.left, door, held, 60)
	t.check("it swings into the garage with the hand (%.0f degrees)" % rad_to_deg(door.angle()), absf(rad_to_deg(door.angle()) - 60) < 6)
	await t._swing(t.left, door, held, 3, 60)
	await t._grip(t.left, false)
	await t._frames(40)
	t.check("let go nearly shut, it latches (%.1f degrees)" % rad_to_deg(door.angle()), not latched.is_empty() and absf(door.angle()) < 0.01)
	await t._go(t.left, t.left.global_position + Vector3(0.3, 0.3, 0))

	door.set_angle(door.high)
	await t._frames(2)
	var leaf := door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb()
	var reach := leaf.end.x
	for k: Node3D in door.knobs:
		reach = maxf(reach, k.global_position.x + 0.03)
	t.check("opened to its limit, it stays clear of the car (%.2f m east of the wall)" % (reach - OFFSET.x), reach < at(1.3, 0, 0).x and leaf.position.x > OFFSET.x - 0.13)
	t.check("and short of the north wall", leaf.position.z > at(0, 5.84, 0).z)
	door.set_angle(0)
	await t._frames(2)


# Each tool comes off the pegboard or the workbench in a hand, falls when let go, and is what it should
# be made of. Tidying hangs and lays them all back.
func _tools(t: Node) -> void:
	var homes := {}
	for name: String in TOOLS:
		t.app.house.tidy()   # a tool dropped just before, or the tape measure thrown earlier, can knock this one off the pegboard
		await t._frames(2)
		var thing: Carried = t._holdable("Loose " + name, ROOM)
		t.check("the %s is a thing to carry" % name, thing != null)
		if thing == null:
			continue
		var grip := thing.body.global_transform * thing.box.get_center()
		homes[name] = grip
		t.check("the %s is in the garage (%s)" % [name, grip], AABB(at(0, 5.84, 0), Vector3(5.6, 2.44, 5.84)).has_point(grip))
		t.check("the %s is %s" % [name, TOOLS[name]], thing.kind == Matter.KINDS[TOOLS[name]])
		var out := Vector3(0, 0, 0.35) if grip.z < at(0, 5.0, 0).z else Vector3(-0.35, 0, 0)   # away from its wall: the pegboard's is north, the bench's east
		await t._go(t.left, grip + out)
		await t._go(t.left, grip)
		await t._grip(t.left, true)
		t.check("a hand takes the %s" % name, thing.holder == t.left)
		await t._go(t.left, grip + out + Vector3(0, 0.1, 0), 20)
		var now := thing.body.global_transform * thing.box.get_center()
		t.check("the %s comes away with the hand (%.2f m off the wall)" % [name, (now - grip).length()], (now - grip).length() > 0.25)
		await t._grip(t.left, false)
		for i in 36:   # two seconds, or up to six for a long thing that lands on its end and topples (a saw)
			await t._frames(10)
			if i >= 11 and thing.body.linear_velocity.length() < 0.2:
				break
		var rests := thing.body.global_transform * thing.box.get_center()
		t.check("let go, the %s falls and comes to rest (%.2f m up, %.2f m/s)" % [name, rests.y, thing.body.linear_velocity.length()], rests.y < now.y - 0.3 and thing.body.linear_velocity.length() < 0.2)
		await t._go(t.left, t.left.global_position + out + Vector3(0, 0.3, 0))
	t.app.house.tidy()
	await t._frames(2)
	for name: String in homes:
		var thing: Carried = t._holdable("Loose " + name, ROOM)
		var home := thing.body.global_transform * thing.box.get_center()
		t.check("tidying puts the %s back where it hung or lay (%.3f m off, frozen %s)" % [name, home.distance_to(homes[name]), thing.body.freeze], home.distance_to(homes[name]) < 0.01 and thing.body.freeze)

	# Hanging a tool back on its real pegboard hook by hand snaps and freezes it on the hook instead of dropping.
	var wrench: Carried = t._holdable("Loose wrench", ROOM)
	if wrench:
		var hook_spot := wrench.body.global_transform * wrench.box.get_center()
		await t._go(t.left, hook_spot + Vector3(0, 0, 0.25))
		await t._go(t.left, hook_spot)
		await t._grip(t.left, true)
		await t._go(t.left, hook_spot + Vector3(0, 0, 0.25), 12)
		await t._go(t.left, hook_spot + Vector3(0, 0, 0.02), 12)
		await t._grip(t.left, false)
		await t._frames(10)
		t.check("hung back on its pegboard hook, the wrench stays on the hook", wrench.body.freeze)
		await t._go(t.left, hook_spot + Vector3(0, 0.2, 0.35), 8)


# The spirit level's air bubble floats to whichever side is tilted up, and the tape measure pulls out,
# locks, unlocks, and zips back in with a final CHUNK.
func _level_and_tape(t: Node) -> void:
	var level_b: Node = t._behaviour("spirit_level (level)")
	var level_c: Carried = t._holdable("Loose level", ROOM)
	t.check("the spirit level has its working vial behaviour", level_b != null and level_c != null)
	if level_b and level_c:
		var plumb: Transform3D = level_b.tube_transform(1)
		var mitre: Transform3D = level_b.tube_transform(2)
		t.check("the end tubes sit on the pegboard level's centre line", level_c.has_place and
				plumb.origin.distance_to(Vector3(-0.15025, 0.02824, 0)) < 0.0002 and
				mitre.origin.distance_to(Vector3(0.15025, 0.02824, 0)) < 0.0002)
		t.check("hanging level on the pegboard, its centre bubble sits between the hairlines (%.2f)" % level_b.bubble_offset(0),
				level_b.is_level())
		var lvl_at := level_c.body.global_transform * level_c.box.get_center()
		await t._go(t.left, lvl_at + Vector3(0, 0, 0.25))
		await t._go(t.left, lvl_at)
		await t._grip(t.left, true)
		await t._go(t.left, lvl_at + Vector3(0, 0, 0.35), 10)
		t.left.global_basis = Basis(Vector3.BACK, deg_to_rad(18.0))
		await t._frames(25)
		t.check("tilted right-end up, the level's air bubble floats to the high side (%.2f)" % level_b.bubble_offset(0),
				level_b.bubble_offset(0) > 0.5)
		t.left.global_basis = Basis(Vector3.BACK, deg_to_rad(-18.0))
		await t._frames(25)
		t.check("tilted left-end up, the air bubble glides to the other side (%.2f)" % level_b.bubble_offset(0),
				level_b.bubble_offset(0) < -0.5)
		t.left.global_basis = Basis(Vector3.BACK, deg_to_rad(90.0))
		await t._frames(25)
		t.check("stood upright, the plumb vial centres (%.2f)" % level_b.bubble_offset(1),
				level_b.is_plumb())
		t.left.global_basis = Basis.IDENTITY
		await t._grip(t.left, false)
		await t._go(t.left, lvl_at + Vector3(0, 0.3, 0.4), 8)

	var tape_b: Node = t._behaviour("tape_measure (tape measure)")
	var tape_c: Carried = t._holdable("Loose tape measure", ROOM)
	t.check("the tape measure has its pull-lock-retract behaviour", tape_b != null and tape_c != null)
	if tape_b and tape_c:
		t.app.house.tidy()
		await t._frames(3)
		var tape_at := tape_c.body.global_transform * tape_c.box.get_center()
		await t._go(t.left, tape_at + Vector3(0, 0, 0.25))
		await t._go(t.left, tape_at)
		await t._grip(t.left, true)
		var hold_spot := tape_at + Vector3(0, 0.05, 0.45)
		await t._go(t.left, hold_spot, 15)
		await t._frames(6)
		var tang_at: Vector3 = tape_b._tang_root.global_position
		await t._go(t.right, tang_at + Vector3(-0.15, 0, 0))
		await t._go(t.right, tang_at)
		await t._grip(t.right, true)
		t.check("the off-hand grabs the tape measure's metal end-tang", tape_b.tang_grip.holder == t.right)
		await t._go(t.right, tang_at + Vector3(-0.65, 0, 0), 20)
		await t._frames(4)
		t.check("pulling the tang draws out the steel blade (%.2f m, %d ticks)" % [tape_b.extended, tape_b.tick_count],
				tape_b.extended > 0.55 and tape_b.tick_count >= 8)
		# One-handed top thumb button click locks the blade while held in the left hand!
		t.thumbing[t.left] = true
		await t._frames(3)
		t.thumbing[t.left] = false
		await t._frames(2)
		await t._grip(t.right, false)
		await t._frames(12)
		t.check("pressing the top thumb button one-handed locks the steel blade extended (%.2f m)" % tape_b.extended,
				tape_b.locked and tape_b.extended > 0.55)
		# Pinching MID-RIBBON (halfway between the case mouth and the end-tang!) pulls out another stroke!
		var len_before_mid: float = tape_b.extended
		var mid_blade: Vector3 = tape_b.prop.to_global(tape_b.MOUTH).lerp(tape_b._tang_root.global_position, 0.35)
		await t._go(t.right, mid_blade, 8)
		await t._grip(t.right, true)
		t.check("the off-hand can grab anywhere along the extended steel blade, not just the end-tang",
				tape_b.tang_grip.holder == t.right)
		await t._go(t.right, mid_blade + Vector3(-0.45, 0, 0), 14)
		await t._grip(t.right, false)
		await t._frames(4)
		t.check("pulling mid-ribbon extends the tape hand-over-hand (%.2f -> %.2f m)" % [len_before_mid, tape_b.extended],
				tape_b.extended > len_before_mid + 0.30)
		var chunks_before: int = tape_b.chunk_count
		# One-handed top thumb button click unlocks and zips the blade back into the case!
		t.thumbing[t.left] = true
		await t._frames(3)
		t.thumbing[t.left] = false
		await t._frames(55)
		t.check("tapping the thumb button again unlocks the blade so it rushes back in and CHUNKs home (extended %.3f m, chunks %d)" % [tape_b.extended, tape_b.chunk_count - chunks_before],
				not tape_b.locked and is_zero_approx(tape_b.extended) and tape_b.chunk_count > chunks_before)
		await t._grip(t.left, false)
		await t._go(t.left, hold_spot + Vector3(0, 0.3, 0.2), 6)
		await t._go(t.right, hold_spot + Vector3(-0.3, 0.3, 0.2), 6)
	t.app.house.tidy()
	await t._frames(3)


# All four garden tools come off the west-wall rack, the cardboard boxes come off the shelves, and the
# heavy galvanized trash can can be lifted with two hands.
func _yard_tools_and_heavy_props(t: Node) -> void:
	for tool_name in ["leaf rake", "garden rake", "yard broom", "shovel", "box on shelf 1", "trash can"]:
		var item: Carried = t._holdable("Loose " + tool_name, ROOM)
		t.check("the garage's %s is movable" % tool_name, item != null)
	var can: Carried = t._holdable("Loose trash can", ROOM)
	if can:
		var mid := can.body.global_transform * can.box.get_center()
		await t._go(t.left, mid + Vector3(-0.20, 0.15, 0))
		await t._grip(t.left, true)
		await t._go(t.right, mid + Vector3(0.20, 0.15, 0))
		await t._grip(t.right, true)
		t.check("both hands grab the galvanized trash can by its side handles", can.holder == t.left and can.second_holder == t.right)
		await t._grip(t.left, false)
		await t._grip(t.right, false)
	t.app.house.tidy()
	await t._frames(3)


# Cordless variable-speed drill (one-handed trigger spin + thumb forward/reverse + unscrewing the TV room
# air vent!), spraying garden hose with brass nozzle, and Marge's station wagon horn + headlights!
func _drill_hose_car_and_vent(t: Node) -> void:
	var bench_b: Node = t._behaviour("workbench (workbench)")
	var drill_c: Carried = t._holdable("Loose drill", ROOM)
	var hose_b: Node = t._behaviour("garden_hose (garden hose)")
	var car_b: Node = t._behaviour("marges_car (marges car)")
	t.check("the garage has its workbench/drill, garden hose and Marge's car behaviours",
			bench_b != null and drill_c != null and hose_b != null and car_b != null)

	if bench_b and drill_c:
		var pulled := {}
		var real_trig: Callable = t.app.grabber.trigger
		t.app.grabber.trigger = func(c: XRController3D) -> bool: return pulled.get(c, false)

		var d_at := drill_c.body.global_transform * drill_c.box.get_center()
		await t._go(t.left, d_at + Vector3(-0.3, 0, 0), 8)
		await t._go(t.left, d_at, 6)
		await t._grip(t.left, true)
		await t._go(t.left, d_at + Vector3(-.05, 0, 0), 6)
		var tip := drill_c.body.to_global(bench_b.BIT_TIP_LOCAL)
		t.check("the drill slides off its peg bit down, clear of the backboard",
				drill_c.holder == t.left and tip.y < d_at.y - .20 and drill_c.body.global_position.x < d_at.x - .025)
		await t._go(t.left, d_at + Vector3(-0.4, 0.05, 0), 10)
		t.thumbing[t.left] = true
		await t._frames(3)
		t.thumbing[t.left] = false
		var handle: Vector3 = t.left.global_transform.affine_inverse() * drill_c.body.to_global(bench_b.HANDLE_LOCAL)
		t.check("the drill's handle lies in the fist, beside the palm and not through it (%s from the hand)" % handle, handle.x > 0.03 and handle.length() < 0.07)
		t.check("tapping the holding hand's thumb button clicks the drill into reverse one-handed",
				bench_b.direction == -1 and bench_b.direction_toggles == 1)
		pulled[t.left] = true
		await t._frames(3)
		t.check("pulling the drill trigger gives instant cordless-drill torque without a slow spin-up (speed=%.2f in 3 frames)" % bench_b.drill_speed,
				bench_b.drill_speed > 0.85 and drill_c.body.get_meta("drill_spinning", false))

		# Bring the spinning drill to the TV room air vent's two mounting screws to back them out!
		var vent_b: Node = null
		for b: Node in t.app.house.behaviours:
			if b.get_script().resource_path == "res://behaviours/air_vent.gd":
				vent_b = b
				break
		t.check("the TV room air vent has two mounting screws", vent_b != null and vent_b.screws.size() == 2)
		if vent_b:
			t.app.player.spawn(Vector3(3.5, 0.0, -0.55), -PI * 0.5)
			await t._frames(6)
			for s_idx in 2:
				var screw_pt: Vector3 = vent_b.screws[s_idx].global_position
				t.left.global_position = screw_pt + Vector3(-0.22, 0.0, 0.0)
				drill_c.body.global_transform = t.left.global_transform * drill_c._grip
				await t._frames(2)
				for step in 90:   # the bit homes in on the screw a little each frame, then turns it out: how long depends on how the drill settles in the hand
					var cur_tip: Vector3 = drill_c.body.to_global(bench_b.BIT_TIP_LOCAL)
					t.left.global_position += (vent_b.screws[s_idx].global_position - cur_tip) * 0.65
					await t._frames(1)
					if vent_b.screw_out[s_idx]:
						break
			t.check("unscrewing both mounting screws with the cordless drill pops the TV room air vent off the wall!",
					vent_b.screw_out[0] and vent_b.screw_out[1] and vent_b.detached)
			vent_b.tidy()
			t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
			await t._frames(4)

		pulled[t.left] = false
		t.app.grabber.trigger = real_trig
		await t._grip(t.left, false)
		drill_c.tidy()
		bench_b.tidy()
		await t._frames(4)

	if hose_b and hose_b.nozzle:
		hose_b.open_spigot(1.0)
		var n_at: Vector3 = hose_b.nozzle.body.global_position
		await t._go(t.right, n_at + Vector3(-0.25, 0, 0), 8)
		await t._go(t.right, n_at, 6)
		await t._grip(t.right, true)
		await t._go(t.right, n_at + Vector3(-0.65, 0.1, 0), 12)
		t.right.global_basis = Basis(Vector3.UP, deg_to_rad(90.0))
		await t._frames(10)
		t.check("opening the wall spigot and aiming the brass garden hose nozzle sprays an arcing water jet",
				hose_b.spraying and hose_b.water.flow > 0.4)
		t.right.global_basis = Basis.IDENTITY
		await t._grip(t.right, false)
		hose_b.tidy()
		await t._frames(4)

	if car_b:
		var horn_btn: PushButton = t._button("moving car horn", ROOM)
		var light_btn: PushButton = t._button("moving car headlights", ROOM)
		t.check("Marge's car has a steering-wheel horn pad, headlight switch and sittable driver seat",
				horn_btn != null and light_btn != null and car_b.driver_seat != null)
		if horn_btn and light_btn:
			await t._press(horn_btn)
			await t._press(light_btn)
			t.check("pressing Marge's horn honks and pulling the dashboard switch lights the headlights",
					car_b.honks == 1 and car_b.headlights_on)
			car_b.tidy()


# Higher-fidelity car wash, see-through washable car windows, full 180-degree spigot surge, muddy runoff
# mixing across the cellular WaterSheet floor simulation and flowing into the garage floor drain, plus
# systemic hose-extinguishes-lighter-flame without hardcoded hose checks!
func _car_wash_drain_and_glass(t: Node) -> void:
	var car_b: Node = t._behaviour("marges_car (marges car)")
	var hose_b: Node = t._behaviour("garden_hose (garden hose)")
	var drain_b: Node = t._behaviour("floor_drain (floor drain)")
	var clock_b: Node = t._behaviour("mantel_clock (workshop clock)")
	var lighter_b: Node = t._behaviour("grill_lighter (garage lighter)")
	t.check("the garage has Marge's car, garden hose, floor drain, workshop clock and piezo lighter",
			car_b != null and hose_b != null and drain_b != null and clock_b != null and lighter_b != null)
	if car_b == null or hose_b == null or drain_b == null:
		return

	# 1. Marge's car windshield and door windows are genuinely see-through washable glass with 0 opaque black Ink faces over the glass.
	var body_mi := car_b.prop as MeshInstance3D
	var has_car_glass := false
	if body_mi and body_mi.mesh is ArrayMesh:
		for s in (body_mi.mesh as ArrayMesh).get_surface_count():
			var sm := body_mi.get_surface_override_material(s)
			if sm is ShaderMaterial and _is_car_glass(body_mi.mesh, s, sm):
				has_car_glass = true
	var doors_have_glass: bool = car_b.doors.size() == 4
	for d: Door in car_b.doors:
		var dmi := d.part as MeshInstance3D
		var found_g := false
		if dmi and dmi.mesh is ArrayMesh:
			for s in (dmi.mesh as ArrayMesh).get_surface_count():
				var dm := dmi.get_surface_override_material(s) as ShaderMaterial
				if dm != null and _is_car_glass(dmi.mesh, s, dm):
					found_g = true
		doors_have_glass = doors_have_glass and found_g
	t.check("Marge's car body and all four passenger doors have see-through washable glass panes", has_car_glass and doors_have_glass)

	# 2. Opening the spigot fully (180 deg) delivers markedly higher pressure and flow than half-open.
	hose_b.open_spigot(0.5)
	var half_flow: float = hose_b.spigot_power()
	hose_b.open_spigot(1.0)
	var full_flow: float = hose_b.spigot_power()
	t.check("opening the wall spigot all the way surges pressure well past half-open (half=%.2f, full=%.2f)" % [half_flow, full_flow],
			half_flow > 0.30 and full_flow > half_flow * 2.5 and full_flow > 1.35)

	# 3. Systemic water-puts-out-fire: aiming the live water stream across the lit piezo lighter extinguishes it via Fire.douse_path!
	if lighter_b and lighter_b.carried:
		t.app.player.spawn(at(2.8, 1.8, 0.0), 0.0)
		await t._frames(3)
		var lb: RigidBody3D = lighter_b.carried.body
		lb.freeze = true
		lb.global_transform = Transform3D(Basis.IDENTITY, at(4.1, 2.2, 0.85))
		await t._frames(3)
		lighter_b.latched = true
		lighter_b.set_lit(true)
		t.check("the piezo lighter flame is burning before water reaches it", lighter_b.lit)
		var tip_pt: Vector3 = lighter_b.tip_world()
		var aim_fire := Basis(Quaternion((hose_b._tip as Vector3).normalized(), Vector3.DOWN))
		hose_b.nozzle.body.freeze = true
		hose_b.nozzle.body.global_transform = Transform3D(aim_fire, tip_pt + Vector3(0, 0.45, 0) - aim_fire * hose_b._mouth)
		hose_b.open_spigot(1.0)
		await t._frames(14)
		t.check("spraying water across an open flame extinguishes it systemically via Fire.douse", not lighter_b.lit)

	# 4. Power-washing Marge's hood, windshield/roof seam, and right doors strips grime cleanly (including
	#    the curved hood shoulder!), forms ZERO puddles on the hood or inside the car cabin, and sends muddy
	#    runoff streaming across the concrete floor into the floor drain all on its own!
	t.app.house.tidy()
	await t._frames(4)
	hose_b.open_spigot(1.0)
	hose_b.nozzle.body.freeze = true
	var hood: Hinge = car_b.prop.find_child("moving car hood", false, false).find_children("*","Hinge",false,false)[0]

	# 4a. Wash across the curved hood shoulder (from realistic waist height beside the raised fender ridge!),
	#     the hood crown, and the windshield/A-pillar/roof-to-door window seam:
	for step in 72:
		var local_target: Vector3
		var from_pt: Vector3
		if step < 44:
			# Spray from waist height (y = 1.02 m) beside the right fender across the raised fender ridge into the hood:
			var su := float(step) / 43.0
			local_target = Vector3(lerpf(0.66, -0.10, su), 0.86, -1.55)
			from_pt = car_b.prop.to_global(Vector3(1.38, 1.03, -1.55))
		else:
			# Sweep right across the windshield, A-pillar, and roof-to-door window seam (|x| = 0.78, z = -0.82 .. +0.45):
			var wu := float(step - 44) / 27.0
			local_target = Vector3(lerpf(-0.80, 0.80, wu), 1.12, lerpf(-0.82, 0.35, wu))
			from_pt = car_b.prop.to_global(local_target) + Vector3(0.32, 0.48, -0.18)
		var world_target: Vector3 = car_b.prop.to_global(local_target)
		var aim_dir := (world_target - from_pt).normalized()
		var aim_basis := Basis(Quaternion((hose_b._tip as Vector3).normalized(), aim_dir))
		hose_b.nozzle.body.global_transform = Transform3D(aim_basis, from_pt - aim_basis * hose_b._mouth)
		await t._frames(1)

	var rem_center: float = car_b.wash.remaining_at(hood.body, car_b.prop.to_global(Vector3(0.0, .872, -1.55)))
	var rem_gutter: float = car_b.wash.remaining_at(hood.body, car_b.prop.to_global(Vector3(.58, .858, -1.55)))
	var hood_gutter_clean := rem_center < 0.35 and rem_gutter < 0.35
	var elevated_car_puddles := 0
	var car_world_box: AABB = (car_b.prop.global_transform * car_b.prop.mesh.get_aabb()).grow(0.05)
	for p_node: Node in t.get_tree().get_nodes_in_group(Water.PUDDLES):
		if not (p_node is Water.WaterSheet) and p_node is Node3D:
			var pp := (p_node as Node3D).global_position
			if pp.y > 0.14 and car_world_box.has_point(pp):
				elevated_car_puddles += 1
	t.check("washing Marge's hood, windshield and roof seams cleans the hood shoulder and traps zero puddles on the hood or inside the cabin (elevated_puddles=%d)" % elevated_car_puddles,
			hood_gutter_clean and elevated_car_puddles == 0)

	# 4b. Sweep the right passenger doors/fenders and shut the hose OFF — muddy water on the garage floor
	#     must actively flow across the concrete slab into the floor drain on its own!
	for step in 55:
		var sweep_z := lerpf(-0.95, 0.95, float(step) / 54.0)
		var pt: Vector3 = car_b.prop.to_global(Vector3(0.88, 0.72, sweep_z))
		var from_r := pt + Vector3(0.52, 0.24, 0.0)
		var aim_r := Basis(Quaternion((hose_b._tip as Vector3).normalized(), (pt - from_r).normalized()))
		hose_b.nozzle.body.global_transform = Transform3D(aim_r, from_r - aim_r * hose_b._mouth)
		await t._frames(1)
	hose_b.open_spigot(0.0)
	await t._frames(75)
	var sheets := t.get_tree().get_nodes_in_group(Water.PUDDLES).filter(func(n: Node) -> bool: return n is Water.WaterSheet)
	t.check("car-wash runoff actively streams across the sloped concrete floor into the garage floor drain on its own (sheets=%d, drained=%.3f L, mud=%.4f)" % [
			sheets.size(), drain_b.drained_litres, drain_b.mud_drained],
			not sheets.is_empty() and drain_b.drained_litres > 0.02 and drain_b.mud_drained > 0.0005)

	t.app.house.tidy()
	await t._frames(5)


# The bare bulb is the garage's light: its pull chain puts the room's lights out, and on again.
func _bulb(t: Node) -> void:
	var chain: PushButton = t._button("moving pull chain", ROOM)
	var lamp: Node = t._behaviour("lamp (ceiling bulb)")
	t.check("the garage has a bare bulb with a pull chain", chain != null and lamp != null)
	if chain == null or lamp == null:
		return
	t.check("the bulb starts lit, and it is the room's light", lamp.on and lamp.lights_room)
	t.check("the chain hangs within reach (%.2f m up)" % chain.part.global_position.y, chain.part.global_position.y < 2.0)
	# The room builder batches like-coloured walls under one of their names.
	var wall := t.app.house.get_node(ROOM).find_child("wall *", false, false) as MeshInstance3D
	var paint := wall.get_surface_override_material(0) as BaseMaterial3D
	var floor_mi := t.app.house.get_node(ROOM).find_child("floor", false, false) as MeshInstance3D
	var floor_sm := floor_mi.get_surface_override_material(0) as ShaderMaterial if floor_mi != null else null
	var no_checker := floor_mi != null and floor_sm != null
	if floor_mi != null and floor_mi.mesh != null:
		for s in floor_mi.mesh.get_surface_count():
			var m_s := floor_mi.mesh.surface_get_material(s)
			if m_s != null and "floor2" in m_s.resource_name:
				no_checker = false
	t.check("the garage floor is a monolithic poured-concrete slab shader with expansion joints (no floor2 grey checkerboard grid)", no_checker)
	var lit_floor_tint: Color = floor_sm.get_shader_parameter("tint") if floor_sm != null else Color.BLACK
	await t._press(chain)
	var dark_floor_tint: Color = floor_sm.get_shader_parameter("tint") if floor_sm != null else Color.WHITE
	t.check("pulled, the bulb goes out and the garage walls and poured-concrete floor go dark",
			not lamp.on and paint.albedo_color.v < paint.get_meta("lit").v - 0.1 and dark_floor_tint.v < lit_floor_tint.v - 0.1)
	await t._press(chain)
	t.check("pulled again, it lights the garage again", lamp.on and paint.albedo_color.is_equal_approx(paint.get_meta("lit")))


# The vice grips what is between its jaws until it is unwound. The hose on the wall is the hose: its
# nozzle comes away and the coil pays out behind it, no water comes until the tap is turned, the
# stream is one smooth arc that ends where it lands, out on the drive, and hung up it winds back.
# The drill is felt as its own pieces, hangs on a peg, and its sleeve hides the game's chuck.
func _vice_hose_and_drill_fit(t: Node) -> void:
	var bench_b: Node = t._behaviour("workbench (workbench)")
	var hose_b: Node = t._behaviour("garden_hose (garden hose)")
	var opener: Node = t._behaviour("garage_door (garage door opener)")
	var room: Node3D = t.app.house.get_node(ROOM)
	t.app.house.tidy()
	await t._frames(2)

	var driver: Carried = t._holdable("Loose screwdriver", ROOM)
	if bench_b and driver:
		var knob: Knob = bench_b.vice_knob
		knob.turn_to(TAU * bench_b.VICE_TURNS)
		knob.turned.emit(1)
		await t._frames(2)
		t.check("two turns open the vice all the way (%.3f m)" % bench_b.vice_jaw.offset(), absf(bench_b.vice_jaw.offset() - bench_b.vice_jaw.high) < 0.001)
		var gap: Dictionary = bench_b._gap(bench_b.vice_jaw.offset())
		var grip := driver.body.global_transform * driver.box.get_center()
		await t._go(t.left, grip + Vector3(-0.2, 0, 0), 8)
		await t._go(t.left, grip, 6)
		await t._grip(t.left, true)
		await t._go(t.left, grip + Vector3(-0.3, 0.1, 0), 8)
		# Lower the screwdriver between the jaws, beside the horizontal screw.
		# A diagonal sweep through the bench and screw tips it onto its side.
		var target: Vector3 = gap.middle + Vector3(0, 0, 0.08)
		await t._go(t.left, target + Vector3.UP * 0.49, 42)
		await t._go(t.left, target, 24)
		await t._frames(6)
		t.check("the hand seats the screwdriver clear of the vice screw before closing the jaws",
				driver.holder == t.left and (driver.body.global_transform * driver.box.get_center()).distance_to(target) < 0.01)
		knob.turn_to(0.0)
		knob.turned.emit(-1)
		await t._frames(3)
		var out: float = bench_b.vice_jaw.offset()
		t.check("wound in on a screwdriver, the vice grips it: it leaves the hand, and the jaw and the handle stop at it (%.0f mm, %.0f degrees)" % [out * 1000, rad_to_deg(knob.angle)],
				bench_b.gripped == driver and driver.holder == null and driver.body.freeze and out > 0.004 and out < 0.06 and knob.angle > 0.1)
		var held := driver.body.global_transform * driver.box.get_center()
		await t._grip(t.left, false)
		await t._go(t.left, held + Vector3(-0.2, 0.05, 0), 6)
		await t._go(t.left, held, 6)
		await t._grip(t.left, true)
		await t._go(t.left, held + Vector3(-0.3, 0.1, 0), 8)
		t.check("a hand cannot pull it out of the shut vice", driver.holder == null and (driver.body.global_transform * driver.box.get_center()).distance_to(held) < 0.002)
		await t._grip(t.left, false)
		knob.turn_to(TAU * bench_b.VICE_TURNS)
		knob.turned.emit(1)
		await t._frames(36)
		var dropped_pos := driver.body.global_transform * driver.box.get_center()
		t.check("unwound, the vice unfreezes the screwdriver so it drops under gravity instead of floating in mid-air (y=%.2f -> %.2f)" % [held.y, dropped_pos.y],
				bench_b.gripped == null and driver.enabled and not driver.body.freeze and dropped_pos.y < held.y - 0.15)
		# It can still be falling after half a second. Aim at the landing,
		# not the point it passed on the way down.
		for _tick in 144:
			if driver.body.sleeping or (driver.body.linear_velocity.length() < 0.04 and driver.body.angular_velocity.length() < 0.12):
				break
			await t._frames(1)
		var landed := driver.body.global_transform * driver.box.get_center()
		await t._go(t.left, landed, 8)
		await t._grip(t.left, true)
		t.check("and a hand takes it again where it landed", driver.holder == t.left)
		await t._grip(t.left, false)

		# Clamping the garden hose brass nozzle in the vice and opening the vice also drops the nozzle to the floor!
		if hose_b and hose_b.nozzle:
			var noz: Carried = hose_b.nozzle
			knob.turn_to(TAU * bench_b.VICE_TURNS)
			knob.turned.emit(1)
			await t._frames(2)
			var ngap: Dictionary = bench_b._gap(bench_b.vice_jaw.offset())
			var n_home: Vector3 = noz.body.global_position
			await t._go(t.right, n_home + Vector3(-0.25, 0, 0), 6)
			await t._go(t.right, n_home, 6)
			await t._grip(t.right, true)
			await t._go(t.right, t.right.global_position + ngap.middle - (noz.body.global_transform * noz.box.get_center()), 14)
			await t._frames(3)
			knob.turn_to(0.0)
			knob.turned.emit(-1)
			await t._frames(3)
			var noz_clamped_y: float = noz.body.global_position.y
			t.check("the workbench vice clamps the garden hose nozzle hands-free", bench_b.gripped == noz and noz.body.freeze)
			await t._grip(t.right, false)
			knob.turn_to(TAU * bench_b.VICE_TURNS)
			knob.turned.emit(1)
			await t._frames(45)
			t.check("opening the vice again drops the garden hose nozzle down to the floor (y=%.2f -> %.2f)" % [noz_clamped_y, noz.body.global_position.y],
					bench_b.gripped == null and not noz.body.freeze and noz.body.global_position.y < 0.25)
		t.app.house.tidy()
		await t._frames(2)

	var drill_c: Carried = t._holdable("Loose drill", ROOM)
	var peg := room.find_child("drill peg", true, false) as MeshInstance3D
	t.check("the drill has a peg to hang on", peg != null)
	if bench_b and drill_c and peg:
		t.check("the drill is felt as six pieces, not one lump that fills its crook", drill_c.body.find_children("*", "CollisionShape3D", false, false).size() == 6)
		var peg_box: AABB = peg.global_transform * peg.mesh.get_aabb()
		var faces: PackedVector3Array = bench_b.drill_mesh.global_transform * bench_b.drill_mesh.mesh.get_faces()
		var over := INF   # how far over the peg's top the drill's own mesh is, at its nearest
		for k in 9:
			var from := Vector3(lerpf(peg_box.position.x, peg_box.end.x, (k + 0.5) / 9.0), peg_box.end.y, peg_box.get_center().z)
			for f in range(0, faces.size(), 3):
				var hit = Geometry3D.ray_intersects_triangle(from, Vector3.UP, faces[f], faces[f + 1], faces[f + 2])
				if hit != null:
					over = minf(over, hit.y - from.y)
		t.check("the drill rests on its peg (%.1f mm over it)" % (over * 1000), over < 0.003)
		var widest := 0.0
		for v: Vector3 in bench_b.drill_mesh.mesh.get_faces():
			if absf(v.y - bench_b.CHUCK_LOCAL.y) < 0.028:
				widest = maxf(widest, Vector2(v.x - bench_b.CHUCK_LOCAL.x, v.z - bench_b.CHUCK_LOCAL.z).length())
		t.check("the spinning sleeve holds the whole of the game's chuck inside it (%.1f mm inside 23.4)" % (widest * 1000), widest < 0.027 * cos(PI / 6))

	if hose_b and opener:
		var nozzle: Carried = hose_b.nozzle
		var tail := room.find_child("hose tail", true, false) as MeshInstance3D
		t.check("the hose's nozzle is the one that hangs on the wall", nozzle != null and nozzle == t._holdable("Loose hose nozzle", ROOM))
		var east_wall_x := at(5.6, 0, 0).x
		var tail_box: AABB = tail.global_transform * tail.mesh.get_aabb()
		var noz_box: AABB = nozzle.body.global_transform * nozzle.box
		var protrude_m := east_wall_x - minf(tail_box.position.x, noz_box.position.x)
		var noz_dir: Vector3 = (nozzle.body.global_basis * hose_b._tip).normalized()
		t.check("at rest, the garden hose tail and nozzle drape flat along the east wall instead of jutting out (%.0f mm from wall, tip.y=%.2f)" % [protrude_m * 1000.0, noz_dir.y],
				protrude_m < 0.22 and noz_dir.y < -0.90)
		t.check("hung up, all three loops are on the hook and no water runs", hose_b.loops_on_hook() == 3 and hose_b.paid == 0.0 and tail.visible and hose_b.water.flow == 0.0)
		opener.seconds = 0.3
		opener.press()
		await t._frames(30)
		var home: Vector3 = nozzle.body.global_position
		await t._go(t.right, home + Vector3(-0.25, 0, 0), 8)
		await t._go(t.right, home, 6)
		await t._grip(t.right, true)
		await t._go(t.right, at(4.4, 1.6, 1.2), 20)
		await t._frames(4)
		t.check("taken a metre off, the hose pays out behind the nozzle from the coil (%.2f m out, %d loops left)" % [hose_b.paid, hose_b.loops_on_hook()],
				nozzle.holder == t.right and hose_b.paid > 1.0 and not tail.visible and hose_b.loops_on_hook() < 3)
		t.check("with the tap shut no water comes", not hose_b.spraying and hose_b.water.flow == 0.0)
		t.right.global_basis = Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, deg_to_rad(20.0))   # facing out of the big door, a little up
		await t._go(t.right, at(4.2, -3.0, 0.9), 40)
		hose_b.open_spigot(1.0)
		await t._frames(10)
		var jet: PackedVector3Array = hose_b.jet
		t.check("out on the drive with the tap on, it sprays (%.2f m of hose out, %d loops left)" % [hose_b.paid, hose_b.loops_on_hook()], hose_b.spraying and jet.size() > 20 and hose_b.loops_on_hook() < 2)
		if jet.size() > 2:
			var bend := 0.0
			for i in range(2, jet.size()):
				bend = maxf(bend, rad_to_deg((jet[i - 1] - jet[i - 2]).angle_to(jet[i] - jet[i - 1])))
			var lands := jet[jet.size() - 1]
			t.check("the stream is one smooth arc (it bends at most %.1f degrees from one step to the next)" % bend, bend < 6.0)
			t.check("the water starts where the arc ends: no column stands on the landing (%.0f mm off)" % (hose_b.water.global_position.distance_to(lands) * 1000), hose_b.water.global_position.distance_to(lands) < 0.02)
			t.check("it lands on the drive, metres from the nozzle (%s)" % lands, lands.z > at(0, -5.0, 0).z and lands.y < 0.1 and lands.distance_to(jet[0]) > 3.0)
		hose_b.open_spigot(0.0)
		t.right.global_basis = Basis.IDENTITY
		await t._go(t.right, at(4.4, 1.6, 1.2), 20)
		t.right.global_transform = nozzle._home * nozzle._grip.affine_inverse()
		await t._frames(6)
		await t._grip(t.right, false)
		await t._frames(4)
		t.right.global_transform = Transform3D(Basis.IDENTITY, at(4.0, 1.6, 1.2))
		t.check("hung up, the hose starts back onto the hook", nozzle.body.freeze and hose_b.paid > 0.5)
		await t._frames(150)
		t.check("and winds all the way back: three loops and the tail (%.2f m still out)" % hose_b.paid, hose_b.paid == 0.0 and hose_b.loops_on_hook() == 3 and tail.visible and nozzle.body.global_position.distance_to(home) < 0.01)

		# Carried over the car to its far side, the hose goes round the car, not through it (D11).
		var car := room.find_child("marges car", false, false) as MeshInstance3D
		var car_box: AABB = car.global_transform * car.mesh.get_aabb()
		await t._go(t.right, home + Vector3(-0.25, 0, 0), 8)
		await t._go(t.right, home, 6)
		await t._grip(t.right, true)
		for stop: Vector3 in [at(4.2, 1.4, 1.75), at(2.3, 1.2, 1.8), at(1.0, 1.2, 1.8), at(0.95, 1.2, 1.0)]:
			await t._go(t.right, stop, 14)
		await t._frames(6)
		var inside := 0
		var lowest := INF
		var drawn: PackedVector3Array = hose_b._hose.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if hose_b._hose.mesh.get_surface_count() > 0 else PackedVector3Array()
		for v: Vector3 in drawn:
			lowest = minf(lowest, v.y)
			if car_box.grow(-0.01).has_point(v):
				inside += 1
		t.check("held on the far side of the car, the hose goes round it: %d of its %d points are inside the car's box, %.2f m out" % [inside, drawn.size(), hose_b.paid],
				nozzle.holder == t.right and drawn.size() > 100 and inside == 0 and hose_b.paid > 4.0)
		t.check("and it lies on the floor, not under it (lowest point %.3f m)" % lowest, lowest > -0.005)

		# Walk all the way around the front bumper, down the entire west driver side, and around the rear
		# tailgate — the hose telescopes smoothly past its wall-coil length without dropping grip, then
		# collapses back into itself like an extendable baton as you retrace your steps!
		var wrap_path: Array[Vector3] = [
			at(3.8, 5.45, 1.0),
			at(1.05, 5.45, 1.0),
			at(0.92, 2.70, 1.0),
			at(0.95, 0.15, 1.0),
			at(2.40, 0.10, 1.0),
		]
		await t._carry(t.right, wrap_path[0], 40)   # to the start, from the far side: straight across the car, as a shortcut
		for wp_stop: Vector3 in wrap_path.slice(1):   # at about 5 m/s: faster, the nozzle can't keep up, and cuts the car's corners
			await t._go(t.right, wp_stop, 40)
		await t._frames(6)
		var peak_extended_paid: float = hose_b.paid
		var wrap_inside := 0
		var wrap_verts: PackedVector3Array = hose_b._hose.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if hose_b._hose.mesh.get_surface_count() > 0 else PackedVector3Array()
		for v: Vector3 in wrap_verts:
			if car_box.grow(-0.01).has_point(v):
				wrap_inside += 1
		t.check("wrapping all the way around Marge's car extends the hose smoothly without pulling out of the hand (paid=%.2f m > base %.2f m, inside=%d)" % [
				peak_extended_paid, hose_b.length, wrap_inside],
				nozzle.holder == t.right and peak_extended_paid > hose_b.length + 3.0 and wrap_inside == 0)
		for idx_back in [3, 2, 1, 0]:
			await t._go(t.right, wrap_path[idx_back], 40)
		await t._go(t.right, at(4.2, 2.0, 1.0), 18)
		await t._frames(12)
		t.check("walking back around the car collapses the extended hose length smoothly back into itself (%.2f m -> %.2f m)" % [
				peak_extended_paid, hose_b.paid],
				nozzle.holder == t.right and hose_b.paid < peak_extended_paid - 3.0)

		await t._grip(t.right, false)
		t.app.house.tidy()
		await t._frames(4)
		t.check("tidied from there, the hose is back on its hook", hose_b.paid == 0.0 and hose_b.loops_on_hook() == 3)
		t.app.house.tidy()
		await t._frames(4)


# The light body names its glass. The body that is drawn for the PC is told by the shader of the pane.
func _is_car_glass(mesh: ArrayMesh, surface: int, paint: ShaderMaterial) -> bool:
	return mesh.surface_get_name(surface) == "car_glass" \
			or Stuff.on() and paint.shader == Stuff.version(preload("res://shaders/car_glass_dirt.gdshader"))
