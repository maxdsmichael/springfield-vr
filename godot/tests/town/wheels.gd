# Every wheel turns as far as it rolls, and leaves the marks its ground calls for.
# PC town only, --xr-mode off -- --pc-detail --run-shot-script res://tests/town/wheels.gd
# In a window it also checks where the marks lie. Add --views with a private folder to save pictures.
extends Node

const Streets := preload("res://town/roads.gd")

var _checks := 0
var _errors := 0
var _folder := ""
var _camera := Camera3D.new()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		push_error("WHEELS " + what)


func _picture(title: String, eye: Vector3, at: Vector3) -> void:
	if _folder == "":
		return
	var before := get_viewport().get_camera_3d()
	_camera.look_at_from_position(eye, at)
	_camera.make_current()
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(_folder.path_join(title + ".jpg"), .92)
	before.make_current()


func drive_from(marks: Node) -> Vector3:   # on the drive at home
	var at: Vector3 = marks._drive.slabs[1].get_center()
	at.y = marks._drive.ground_at(at)
	return at


func _turn(wheel: Object) -> float:   # how far the wheel you see has gone round its axle
	var turned: Basis = wheel.rest.basis.inverse() * wheel.part.transform.basis
	return atan2(turned.x.y, turned.x.x)


# The body leans on its springs with the wheels flat on the road, comes to rest, and a knock is felt.
func _springs(town: Node) -> void:
	var car: Node3D = town.car
	var body: Node3D = car._model.sprung
	var start := car.global_transform
	for wheel in car._model.wheels:
		_check(wheel.get_parent() == car, "a wheel does not lean with the body")
	var go := func(steer: float, pedal: float, ticks: int) -> void:
		for i in ticks:
			var before: float = car.speed
			car._drive(steer, pedal, 1.0/72)
			car._rock(before, 1.0/72)
	go.call(0.0, 1.0, 30)
	_check(body.rotation.x > .003, "it squats as it pulls away")
	for ride: Node3D in [town.seasons.motoring._screens[0], town.seasons.motoring._beams[0]]:
		_check(ride.get_parent() == body, "the wipers and the lamps lean with it")
	go.call(0.0, 1.0, 40)
	_check(not car._locked, "pulling away slides no tyre")
	go.call(0.0, -1.0, 4)
	_check(car._locked, "the pedal to the floor does")
	go.call(0.0, -1.0, 18)   # a brake grows for .25 s
	_check(body.rotation.x < -.005, "it dips as it brakes")
	car.global_transform = start
	car.speed = 5.0
	go.call(1.0, 1.0, 40)
	_check(body.rotation.z * car._steer > .003, "it leans out of a bend")
	Haptics.recording = true
	Haptics.clear_recorded()
	car.speed = 5.0
	var wall := StaticBody3D.new()
	var block := CollisionShape3D.new()
	block.shape = BoxShape3D.new()
	wall.add_child(block)
	town.add_child(wall)
	wall.collision_layer = Layers.WORLD
	wall.global_position = car.global_position - car.global_basis.z * 2.85 + Vector3.UP * .8
	await get_tree().physics_frame
	await get_tree().physics_frame
	go.call(0.0, 1.0, 3)
	wall.free()
	_check(car.speed < .1 and Haptics.recorded.size() == 2, "a knock stops it and is felt once in each hand")
	Haptics.recording = false
	car.speed = 0.0
	var ticks := 0
	while car._rock(0.0, 1.0/72) and ticks < 720:
		ticks += 1
	_check(ticks < 360 and body.transform.is_equal_approx(Transform3D.IDENTITY), "it comes to rest upright")
	car._steer = 0.0
	car.global_transform = start


# A cut box is closed, faces outward and keeps its size.
func _edges() -> void:
	var made := preload("res://town/vehicle/coachwork.gd").new()
	made._batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	made._box(0, 0, 0, .4, .2, .3, "ffffff")
	var mesh: ArrayMesh = made._batch.commit()
	var volume := 0.0
	var corners := mesh.get_faces()
	for i in range(0, corners.size(), 3):
		volume -= corners[i].dot(corners[i+1].cross(corners[i+2])) / 6.0
	_check(mesh.get_aabb().size.is_equal_approx(Vector3(.4, .2, .3)), "a cut box keeps its size")
	_check(absf(volume / (.4*.2*.3) - .989584) < .0001, "a cut box is closed and faces outward (%.6f)" % volume)   # one corner missing changes it by .0004


# The PC draws the red car anew, the Quest keeps its light one. All that moves, and all that a hand holds, is in the same place.
func _two_drawings(town: Node) -> void:
	_check(town.car._model.has_method("running") == Settings.pc_detail, "the PC has its own red car, and only the PC")
	var made: Array[RefCounted] = [preload("res://town/vehicle/coachwork.gd").new(), preload("res://town/vehicle/red_car.gd").new()]
	var bodies: Array[AABB] = []
	var cars: Array[Node3D] = []
	for model in made:
		var car := Node3D.new()
		cars.append(car)
		model.build(car)
		var body := AABB()
		var count := 0
		for part: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
			count += part.mesh.get_faces().size() / 3
			if part.name == "Coachwork":
				body = part.mesh.get_aabb()
		bodies.append(body)
		_check(count < 90000, "%d triangles are no more than the family cars have" % count)
		for i in 4:
			var tyre: MeshInstance3D = model.wheels[i].get_child(0)
			_check(model.wheels[i].position.is_equal_approx(made[0].wheels[i].position) and absf(tyre.mesh.get_aabb().end.y - .322) < .001, "a wheel is where it was")
		_check(model.steering.transform.is_equal_approx(made[0].steering.transform) and model.needle.position.distance_to(made[0].needle.position) < .002, "so are the steering wheel and the needle")
	for car in cars:
		car.free()
	_check(bodies[0].grow(.015).encloses(bodies[1]) and bodies[1].grow(.015).encloses(bodies[0]), "both are of one size: %s and %s" % bodies)


# A change of the forecast takes its time, and the tracks go with their snow.
func _thaw(town: Node, marks: Node, drive: Callable) -> void:
	town.seasons.forecast("winter", "snow")
	town.landscape.finish()
	await drive.call()
	var laid: int = marks.laid
	town.seasons.forecast("winter", "blizzard")
	_check(marks.laid == laid, "thicker snow keeps the tracks it falls on")
	# Snow stays when the sky clears in frost. It goes when mild air comes (lib/climate).
	town.seasons.forecast("winter", "clear")
	town.landscape.pass_time(20.0)
	marks._process(0.0)
	_check(marks.laid == laid and marks._tracks.visible and town.landscape.ground.snow > .5, "a clear sky in frost leaves the snow and its tracks")
	town.seasons.forecast("spring", "clear")
	town.landscape.pass_time(20.0)
	marks._process(0.0)
	_check(marks.laid == laid and marks._tracks.visible, "a thaw leaves them while there is snow")
	_check(is_equal_approx(marks._track_paint.get_shader_parameter("snow"), town.landscape.ground.snow), "and they thin out with it")
	town.landscape.pass_time(900.0)
	marks._process(0.0)
	var began := Time.get_ticks_msec()   # the last powder is still in the air
	while marks._spray.visible and Time.get_ticks_msec() - began < 4000:
		await get_tree().process_frame
	_check(not marks._tracks.visible and marks.laid == 0, "and then they are gone, and the next snow does not bring them back")
	town.weather.configure("snow", "winter")


# Snowed in, the lawn at home carries a real drift, and it goes on rising with the track on it.
func _deep(town: Node, marks: Node, drawn: bool) -> void:
	town.weather.configure("snowed_in", "winter")
	var fall: Node = marks._drive
	# Roll across open lawn at 742. The first full-depth vertex in the
	# blanket is below the house, where wheels correctly leave no tracks.
	var at := Vector3(8.4, 0, 6.7)
	at.y = fall.ground_at(at)
	var before: int = marks.laid
	for i in 8:
		marks.roll(8, at + Vector3(i * .12, 0, 0), .07, 1.0)
	_check(marks.laid > before, "rolling over the drift leaves a track")
	if marks.laid <= before:
		return
	var made: Transform3D = marks._tracks.multimesh.get_instance_transform(marks._top - marks.laid)
	_check(not drawn or made.origin.y > at.y + fall.heap(at) * .8 and fall.heap(at) > .15, "a track lies on the drift (%.3f of %.3f)" % [made.origin.y - at.y, fall.heap(at)])
	var born := made.basis.x.y
	fall.fall(.01)      # a centimetre more comes down
	fall.advance(.1)
	var lifted: float = marks._track_paint.get_shader_parameter("fallen")
	_check(lifted > 0 and is_equal_approx(lifted, minf(fall.total, fall.DEPTH[fall.level])), "falling snow lifts the tracks at home")
	_check(not drawn or born >= 0 and floorf(born) * .001 < lifted and absf(fposmod(born, 1) * 4 - fall.share(made.origin)) < .02,
			"and a track there knows when it was made, and how much snow stays there (%.3f, %.3f)" % [born, fall.share(made.origin)])
	var full: float = fall.heap(at)
	fall.paint.set_shader_parameter("share", .1)
	_check(absf(fall.heap(at) - full * .1) < .001, "a drift that has only begun to rise is as low as it is drawn")
	fall.paint.set_shader_parameter("share", 1.0)
	fall.clear_at(at, .3)
	_check(marks.snow_at(at) < .1, "a shovel leaves nothing to mark")
	town.weather.configure("clear", "summer")
	town.weather.configure("snow", "winter")


# The water beside a tyre is a wing on each side. In a long puddle the next one rises before the last has sunk, and
# out of the water none goes on growing. On the side of the car it stays low, or it would come up through the floor.
func _wing_pairs(marks: Node, deep: Vector3, drawn: bool) -> void:
	marks.clear()
	for i in 90:
		for k in 2:
			marks.roll(k + 1, deep + Vector3(i * .1 - 4.5, 0, -1.4 * k), .19, 8.0)
	var batch: MultiMesh = marks._wings.multimesh
	var ends := {}
	var gap := -INF
	var lowest := INF
	var share := 0.0
	var growing := 0
	for i in range(0, batch.visible_instance_count if drawn else 0, 2):
		var right := batch.get_instance_transform(i)
		var left := batch.get_instance_transform(i + 1)
		var outer := right.origin.z > deep.z - .7
		growing += int(right.basis.y.y < 0)
		if ends.has(outer) and right.origin.x < ends[outer] + .7:   # still the same puddle
			gap = maxf(gap, right.origin.x - ends[outer])
		ends[outer] = right.origin.x + right.basis.x.x
		lowest = minf(lowest, maxf(right.basis.y.z, left.basis.y.z))
		share = maxf(share, minf(right.basis.y.z, left.basis.y.z) / maxf(right.basis.y.z, left.basis.y.z))
	var open: int = marks._trails.values().filter(func(trail: Object) -> bool: return trail.wing >= 0).size()
	_check(batch.visible_instance_count >= 4 and marks._wings.visible, "a tyre throws a wing of water to each side (%d)" % batch.visible_instance_count)
	_check(not drawn or gap < -.3, "one wing rises out of the last (%.2f m)" % gap)
	_check(not drawn or growing == open, "and it grows only while the tyre is in the water (%d, %d in it)" % [growing, open])
	_check(not drawn or lowest > 2.0 and share < .5, "it is high beside the car and low under it (%.1f m/s, %.2f)" % [lowest, share])
	marks.clear()
	_check(not marks._wings.visible, "and gone with the marks")


func run(town: Node) -> void:
	var args := OS.get_cmdline_user_args()
	var drawn := DisplayServer.get_name() != "headless"   # headless, a MultiMesh forgets where its marks are
	if "--views" in args and drawn:
		_folder = args[args.find("--views") + 1]
	_camera.fov = 50
	town.add_child(_camera)
	for i in 10:
		await get_tree().process_frame
	var marks: Node = town.house.wheel_marks
	var car: Node3D = town.car
	var road := car.global_position
	var used := func() -> Vector2i:
		return Vector2i(marks.laid, marks._spray.multimesh.visible_instance_count)
	var drive := func() -> void:   # eastward, at road speed
		car.global_position = road
		car.speed = 8.0
		for i in 150:
			car.global_position.x += .1
			car._instruments(.1)
			await get_tree().physics_frame
		car.speed = 0.0

	town.weather.configure("clear", "summer")
	await drive.call()
	_check(used.call() == Vector2i.ZERO, "a dry road stays clean")
	_check(not marks.is_processing(), "and costs nothing")

	await _springs(town)
	_edges()
	_two_drawings(town)

	town.weather.configure("snow", "winter")
	_check(marks.snow_at(road) > .5, "there is snow on the street")
	await drive.call()
	var snow: Vector2i = used.call()
	# 15 metres, four tyres, a mark at least every 30 cm.
	_check(snow.x > 150 and snow.x <= 320, "the car leaves four tracks in snow (%d marks)" % snow.x)
	_check(snow.y > 30, "and throws powder (%d)" % snow.y)
	await _picture("snow", car.global_position + Vector3(-7, 2.2, 4.5), car.global_position + Vector3(-1, .3, 0))
	await _picture("snow-tracks", car.global_position + Vector3(-3.2, 1.1, 2.2), car.global_position + Vector3(-3.4, 0, .4))
	var first: Transform3D = marks._tracks.multimesh.get_instance_transform(marks._top - marks.laid)
	var above := first.origin.y - road.y
	_check(not drawn or above > 0 and above < .12 and first.basis.z.length() < .4, "a track lies on the snow (%.3f m up, %.2f m long)" % [above, first.basis.z.length()])
	var began := Time.get_ticks_msec()   # the marks go by the clock
	while marks._spray.visible and Time.get_ticks_msec() - began < 4000:
		await get_tree().process_frame
	_check(marks._tracks.visible and not marks._spray.visible, "tracks stay after the powder has settled")
	_check(not marks.is_processing(), "and cost nothing")
	await _thaw(town, marks, drive)
	_deep(town, marks, drawn)
	marks.clear()
	car.global_position = car._start.origin + car._start.basis.x * 1.4
	car._instruments(0)
	car._reset_pose()
	_check(marks.laid == 0, "a car put back in its place leaves no track (%d)" % marks.laid)
	var pads := 0
	for part: MeshInstance3D in town.get_node("Parking").find_children("Pads*", "MeshInstance3D", true, false):
		pads += int(part.get_active_material(0) in town.landscape.props.values())
	_check(pads == 4, "the parking places get wet and white like the walks (%d)" % pads)

	town.weather.configure("storm", "summer")
	_check(used.call() == Vector2i.ZERO, "new weather begins with clean ground")
	# A street is domed: water stands where the outer wheels roll, and the middle sheds it (town-pc.md).
	var hills: RefCounted = town.terrain
	var middle := road
	middle.z = hills.zs[hills._nearest(hills.zs, road.z)]
	var wet := 0
	var crown := 0
	var deep := middle
	for i in 400:
		var p := middle + Vector3(i * .5 - 100, 0, 2.2)
		p.y = hills.G + hills.ground(p.x, p.z)
		crown += int(marks.puddle_at(p + Vector3(0, 0, -2.2)) > marks.PUDDLE)
		if marks.puddle_at(p) > marks.puddle_at(deep):
			deep = p
		wet += int(marks.puddle_at(p) > marks.PUDDLE)
	_check(wet > 4 and wet < 300, "puddles stand in places (%d of 400)" % wet)
	_check(crown == 0, "and none on the dome of the street (%d of 400)" % crown)
	if _folder != "":
		var from := road
		road = deep + Vector3(-15.5, 0, -.8)
		await drive.call()
		await _picture("storm", car.global_position + Vector3(-6, 1.6, 4.5), car.global_position + Vector3(-1, .4, 0))
		road = from
	marks.clear()
	for i in 40:
		marks.roll(1, deep + Vector3(i * .1 - 2, 0, 0), .19, 8.0)
	var splash: int = used.call().y
	marks.clear()
	for i in 40:
		marks.roll(1, deep + Vector3(i * .1 - 2, 0, 0), .19, 1.0)
	_check(splash > 25 and splash > used.call().y * 2, "speed makes the splash (%d, slowly %d)" % [splash, used.call().y])
	_wing_pairs(marks, deep, drawn)

	# The street stays wet for minutes, and a tyre still throws that water.
	town.seasons.forecast("summer", "clear")
	marks.clear()
	for i in 40:
		marks.roll(1, road + Vector3(i * .1, 0, 0), .19, 8.0)
	_check(town.landscape.ground.wet > .9 and used.call().x > 0 and used.call().y > 5, "after the rain the wet street still sprays")
	town.landscape.pass_time(600.0)
	marks.clear()
	for i in 40:
		marks.roll(1, road + Vector3(i * .1, 0, 0), .19, 8.0)
	_check(used.call() == Vector2i.ZERO, "and stops when it is dry")

	# A wheel in the hand locks for nobody.
	town.weather.configure("clear", "summer")
	marks.clear()
	for i in 40:
		marks.roll(2, road + Vector3(i * .1, 0, 0), .03, 4.0 if i < 20 else 0.0)
	_check(used.call().y == 0, "a hand that stops a wheel raises no dust")
	for i in 40:
		marks.roll(3, road + Vector3(i * .1, 0, 0), .19, 8.0 - i * .15, 0.0, true)
	_check(used.call().y > 0, "a dry skid raises dust")
	for i in marks._spray.multimesh.visible_instance_count if drawn else 0:
		_check(int(marks._spray.multimesh.get_instance_transform(i).basis.z.x) == marks.DUST, "a dry skid is dust, not mist")
	var smoke := {}
	for hard: float in [4.0, 6.5, 10.0]:   # metres a second, each second
		marks.clear()
		for i in 100:
			var left := 144.0 - 2.0 * hard * i * .1
			if left > 1.0:
				marks.roll(3, road + Vector3(i * .1, 0, 0), .19, sqrt(left), 0.0, true)
		smoke[hard] = used.call().y
	_check(smoke[4.0] == 0 and smoke[6.5] > 0 and smoke[6.5] * 2 < smoke[10.0], "easy braking raises none, hard braking a hint and a locked tyre a cloud (%s)" % smoke)

	# The leaves in the street fly up behind a car in autumn. A slow wheel leaves them where they lie.
	town.weather.configure("clear", "autumn")
	marks.clear()
	for i in 300:
		marks.roll(6, road + Vector3(i * .1, 0, 0), .19, 9.0)
	var leaves: int = used.call().y
	_check(leaves > 3 and leaves < 60, "leaves fly up behind a car (%d in 30 m)" % leaves)
	marks.clear()
	for i in 300:
		marks.roll(6, road + Vector3(i * .1, 0, 0), .19, 1.0)
	_check(used.call().y == 0, "and lie still when it creeps")
	town.weather.configure("clear", "summer")

	marks.clear()
	for i in 20:
		marks.roll(5, road + Vector3(i * .1, 0, 0), .19, 7.0, 0.0, true)
	marks.roll(5, road + Vector3(1.9, 0, 0), .19, 0.0, 0.0, true)
	for i in 10:
		marks.roll(5, road + Vector3(1.9 - i * .1, 0, 0), .19, 1.0, 0.0, true)
	_check(used.call().y == 0, "backing away from a knock is no skid")

	# Every pavement in town is drawn a little above the floor. A mark lies on top of it.
	town.weather.configure("snow", "winter")
	var land: RefCounted = town.terrain
	var kerb := road
	while land.on_road(kerb.x, kerb.z) or marks._at_home(kerb):
		kerb.z += .25
	kerb.y = Streets.G + land.ground(kerb.x, kerb.z)
	for i in 4:
		marks.roll(6, kerb + Vector3(i * .1, 0, 0), .07, 2.0)
	var over: float = marks._tracks.multimesh.get_instance_transform(marks._top - marks.laid).origin.y
	_check(not drawn or over > kerb.y + Streets.CURB_RISE and over < kerb.y + .04, "a track lies on the pavement (%.3f)" % (over - kerb.y))

	# On a hill every tyre stands on its own piece of road.
	var hill := road
	for i in range(land.xs.size() - 1):
		for z: float in land.zs:
			var half := Vector3(lerpf(land.xs[i], land.xs[i + 1], .5), 0, z + 1.7)
			if absf(land.gradient(half.x, half.z).x) > absf(land.gradient(hill.x, hill.z).x):
				hill = half
	marks.clear()
	var worst := 0.0
	var parked: Transform3D = car.global_transform
	for i in 60:
		var flat := Transform3D(Basis(Vector3.UP, -PI / 2), hill + Vector3(i * .1, 0, 0))
		car._feel(flat.origin.x, flat.origin.z, flat.basis, car._heights)
		var pose: Transform3D = car._ride(flat)
		if not pose.is_finite():
			break
		car.global_transform = pose
		car.speed = 6.0
		car._instruments(.1)
	for i in marks.laid if drawn else 0:
		var p: Vector3 = marks._tracks.multimesh.get_instance_transform(marks._top - marks.laid + i).origin
		worst = maxf(worst, absf(p.y - land.G - land.ground(p.x, p.z) - Streets.ROAD_RISE))
	_check(marks.laid > 50 and worst < .03, "tracks lie on a sloping road (%d of them, %.3f m off, slope %.3f)" % [marks.laid, worst, land.gradient(hill.x, hill.z).x])
	await _picture("hill", car.global_position + Vector3(-6, 2.0, 4.0), car.global_position + Vector3(-1.5, .2, 0))
	car.speed = 0.0
	car.global_transform = parked
	car._feel(parked.origin.x, parked.origin.z, parked.basis, car._heights)
	car._instruments(0)

	# When the tracks run out the oldest go, and the newest is still drawn first.
	marks.clear()
	for i in 2000:
		marks.roll(7, drive_from(marks) + Vector3(0, 0, .12 * (i % 2)), .07, 1.0)
	_check(marks.laid > 1700 and marks._top - marks.laid >= 0 and marks._top - marks.laid < marks.SHED, "the newest track is drawn first (%d of %d)" % [marks._top - marks.laid, marks.laid])
	_check(marks._cells.size() <= 1600 and marks._cells.keys().min() > marks._top - 1600, "and those that went are forgotten")

	# Snow at home: none under the roof, and a track goes with the snow it was pressed in.
	town.weather.configure("blizzard", "winter")
	town.weather.configure("snow", "winter")
	var bedroom: Vector3 = town.house.view.rooms["barts-room"].get_center()
	_check(marks.snow_at(bedroom) == 0.0, "no snow in Bart's room")
	var drive_at := drive_from(marks)
	for i in 8:
		marks.roll(4, drive_at + Vector3(0, 0, i * .12), .07, 1.0)
	var kept: int = marks._cells.size()
	_check(kept >= 6, "a board marks the snow on the drive (%d)" % kept)
	for i in 8:
		marks._drive.clear_at(drive_at + Vector3(0, 0, i * .12), .2)
	_check(marks._cells.is_empty() and marks._dug_marks.is_empty(), "the marks go with the snow")

	# The live skateboard: its wheels turn by the ground they cover, not by a clock.
	town.weather.configure("clear", "summer")
	var board: Node
	for behaviour: Node in town.house.behaviours:
		if behaviour.get_script() == preload("res://behaviours/skateboard.gd"):
			board = behaviour
	var wheels: Node = board.body.get_node_or_null("Wheels")
	_check(wheels != null and wheels.wheels.size() == 4, "the skateboard has four wheels")
	if wheels:
		var body: RigidBody3D = board.body
		_check(wheels.wheels.filter(func(w): return w.marks).size() == 2, "front and back wheels share a track")
		body.freeze = false
		board.carried.hit.emit(null, body.global_position, .5)
		for i in 15:   # let it settle on the floor
			await get_tree().physics_frame
		board.carried.hit.emit(null, body.global_position, .5)
		body.sleeping = false
		body.linear_velocity = body.global_basis.x.normalized() * .5
		var wheel: Object = wheels.wheels[0]
		var rolled := 0.0
		var angle := 0.0
		var hub: Vector3 = wheel.part.global_position
		var spun: float = _turn(wheel)
		for i in 60:
			await get_tree().physics_frame
			rolled += (wheel.part.global_position - hub).dot(body.global_basis.x.normalized())
			angle += angle_difference(spun, _turn(wheel))
			hub = wheel.part.global_position
			spun = _turn(wheel)
		# Rolling toward +x, the top of a wheel goes toward +x too: a turn the other way about z.
		_check(rolled > .15 and absf(rolled + angle * wheel.radius) < rolled * .04,
				"its wheels turn with the floor (%.3f m, %.3f m round the rim)" % [rolled, -angle * wheel.radius])
	for behaviour: Node in town.house.behaviours:
		var on: Carried
		if behaviour.get_script() == preload("res://behaviours/barbecue.gd"):
			on = behaviour.carried
		elif behaviour.get_script() == preload("res://behaviours/yard_tools.gd"):
			on = behaviour.thrower
		if on:
			var own: Node = on.body.get_node_or_null("Wheels")
			_check(own != null and own.wheels.size() == 2, "%s has two wheels" % on.looks.name)
	if wheels:
		var body: RigidBody3D = board.body
		for i in 400:
			await get_tree().physics_frame
		_check(not wheels.is_physics_processing(), "and rest when it does")
		var top := body.global_position
		await _picture("board", top + Vector3(-.5, .75, .75), top)

	# Car and film wheels go round once for each length of their rim.
	var axle: Node3D = car._model.wheels[0].get_child(0)
	var before := axle.basis
	car._instruments(.322 * PI / 2)
	_check((before.inverse() * axle.basis).get_euler().is_equal_approx(Basis(Vector3.RIGHT, -PI / 2).get_euler()), "a car wheel turns as far as the car goes")
	town.opening.pose(1215)
	var spoke: float = town.opening._rollers[0].rotation.z
	var at: Vector3 = town.opening._board.position
	town.opening.pose(1216)
	var went: float = town.opening._board.position.x - at.x
	_check(went > .1 and absf(angle_difference(spoke, town.opening._rollers[0].rotation.z) + fposmod(went / .054 + PI, TAU) - PI) < .02, "so do the board's in the film")
	town.opening.pose(1350)
	var lens: Vector3 = town.opening.camera.global_position
	_check(preload("res://town/weather/winter.gd").LOW_SHOT.has_point(Vector2(lens.x, lens.z)), "the plough leaves the kerb open where the film looks along it (%s)" % lens)
	town.opening.hide()

	# The film: laid once, the same every time, and clean in the classic's summer.
	town.weather.configure("snow", "winter")
	_check(town.opening.lay_tracks() and not town.opening.lay_tracks(), "tracks are laid once for each weather")
	var film: MultiMesh = town.opening._marks._tracks.multimesh
	var count: int = town.opening._marks.laid
	var specks: int = town.opening._marks._spray.multimesh.visible_instance_count
	var sample := film.get_instance_transform(film.instance_count - count / 2)
	var floats := 0.0
	for i in count if drawn else 0:
		var p: Vector3 = film.get_instance_transform(film.instance_count - 1 - i).origin
		if not marks._at_home(p):
			floats = maxf(floats, absf(p.y - land.G - land.ground(p.x, p.z) - .012))
	_check(floats < .035, "the film's tracks lie on the ground (%.3f)" % floats)
	town.opening._laid_on = []
	town.opening.lay_tracks()
	_check(count > 500 and count < film.instance_count, "the film's wheels mark the snow (%d)" % count)
	_check(specks > 500 and specks < 9000, "with powder (%d)" % specks)
	_check(town.opening._marks.laid == count and film.get_instance_transform(film.instance_count - count / 2) == sample, "a second showing is the same")
	town.weather.configure("storm", "summer")
	town.opening.lay_tracks()
	_check(town.opening._marks._spray.multimesh.visible_instance_count < 9000, "the storm's spray fits (%d)" % town.opening._marks._spray.multimesh.visible_instance_count)
	var wings: MultiMesh = town.opening._marks._wings.multimesh
	_check(wings.visible_instance_count > 20 and wings.visible_instance_count < wings.instance_count, "and so do its wings of water (%d)" % wings.visible_instance_count)
	var hits: Array = town.opening._marks.splashes
	_check(hits.size() > 2 and hits.all(func(hit: Array) -> bool: return hit[0] > 20.0 and hit[2] > 0.0), "and the film can sound each puddle (%d)" % hits.size())
	town.weather.configure("clear", "summer")
	town.opening.lay_tracks()
	_check(town.opening._marks.laid == 0, "a dry film has no tracks")
	print("WHEELS %s | %d checks, %d failed" % ["PASS" if _errors == 0 else "FAIL", _checks, _errors])
	if _errors:
		get_tree().quit(1)
		await get_tree().create_timer(60.0).timeout   # the caller quits too, with 0
