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
	go.call(0.0, -1.0, 8)
	_check(body.rotation.x < -.005, "it dips as it brakes")
	car.global_transform = start
	car.speed = 5.0
	go.call(1.0, 1.0, 40)
	_check(body.rotation.z * car._steer > .003, "it leans out of a bend")
	Haptics.recording = true
	Haptics.clear_recorded()
	car.speed = 5.0
	car.global_position.y -= .5   # now the road itself is in the way
	go.call(0.0, 1.0, 3)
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

	_springs(town)
	_edges()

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
	var fall: Node = marks._drive
	var home := drive_from(marks)
	for i in 8:
		marks.roll(8, home + Vector3(0, 0, i * .12), .07, 1.0)
	var made: Transform3D = marks._tracks.multimesh.get_instance_transform(marks._top - marks.laid)
	var born := made.basis.x.y
	fall.advance(3.0)
	var lifted: float = marks._track_paint.get_shader_parameter("fallen")
	_check(lifted > 0 and is_equal_approx(lifted, minf(fall.total, fall.DEPTH[fall.level])), "falling snow lifts the tracks at home")
	_check(not drawn or born >= 0 and floorf(born) * .001 < lifted and absf(fposmod(born, 1) * 4 - fall.share(made.origin) * marks._edge(made.origin)) < .02,
			"and a track there knows when it was made, and how much snow stays there (%.3f, %.3f)" % [born, fall.share(made.origin)])

	town.weather.configure("storm", "summer")
	_check(used.call() == Vector2i.ZERO, "new weather begins with clean ground")
	var wet := 0
	var deep := road
	for i in 400:
		var p := road + Vector3(i * .5 - 100, 0, 0)
		if marks.puddle_at(p) > marks.puddle_at(deep):
			deep = p
		wet += int(marks.puddle_at(p) > marks.PUDDLE)
	_check(wet > 10 and wet < 300, "puddles stand in places (%d of 400)" % wet)
	if _folder != "":
		var from := road
		road = deep + Vector3(-15.5, 0, .8)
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

	# Only the ground that shows puddles has them, and a wheel in the hand locks for nobody.
	var plot: AABB = marks._drive.bounds
	var lawn := 0
	for i in 400:
		var p := plot.position + Vector3(plot.size.x * fmod(i * .618, 1.0), 0, plot.size.z * i / 400.0)
		var paved: bool = marks._paving.any(func(r: Rect2) -> bool: return r.has_point(Vector2(p.x, p.z)))
		lawn += int(not paved and marks.puddle_at(p) > 0)
	_check(lawn == 0, "no puddles on the grass at home")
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

	marks.clear()
	for i in 20:
		marks.roll(5, road + Vector3(i * .1, 0, 0), .19, 7.0, 0.0, true)
	marks.roll(5, road + Vector3(1.9, 0, 0), .19, 0.0, 0.0, true)
	for i in 10:
		marks.roll(5, road + Vector3(1.9 - i * .1, 0, 0), .19, 1.0, 0.0, true)
	_check(used.call().y == 0, "backing away from a knock is no skid")

	# Every pavement in town is drawn a little above the floor. A mark lies on top of it.
	town.weather.configure("snow", "winter")
	var kerb := road
	while marks._on_street(Vector2(kerb.x, kerb.z)) or marks._at_home(kerb):
		kerb.z += .25
	kerb.y = Streets.G
	for i in 4:
		marks.roll(6, kerb + Vector3(i * .1, 0, 0), .07, 2.0)
	var over: float = marks._tracks.multimesh.get_instance_transform(marks._top - marks.laid).origin.y
	_check(not drawn or over > Streets.G + Streets.CURB_RISE and over < Streets.G + .04, "a track lies on the pavement (%.3f)" % over)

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
	_check(kept >= 6 and marks._snow_top(drive_at) > drive_at.y + .015, "a board marks the snow on the drive (%d)" % kept)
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
	town.opening.hide()

	# The film: laid once, the same every time, and clean in the classic's summer.
	town.opening.lay_tracks("snow")
	var film: MultiMesh = town.opening._marks._tracks.multimesh
	var count: int = town.opening._marks.laid
	var specks: int = town.opening._marks._spray.multimesh.visible_instance_count
	var sample := film.get_instance_transform(film.instance_count - count / 2)
	town.opening.lay_tracks("snow")
	_check(count > 500 and count < film.instance_count, "the film's wheels mark the snow (%d)" % count)
	_check(specks > 500 and specks < 9000, "with powder (%d)" % specks)
	_check(town.opening._marks.laid == count and film.get_instance_transform(film.instance_count - count / 2) == sample, "a second showing is the same")
	town.opening.lay_tracks("storm")
	_check(town.opening._marks._spray.multimesh.visible_instance_count < 9000, "the storm's spray fits (%d)" % town.opening._marks._spray.multimesh.visible_instance_count)
	town.opening.lay_tracks("clear")
	_check(town.opening._marks.laid == 0, "a dry film has no tracks")
	print("WHEELS %s | %d checks, %d failed" % ["PASS" if _errors == 0 else "FAIL", _checks, _errors])
	if _errors:
		get_tree().quit(1)
		await get_tree().create_timer(60.0).timeout   # the caller quits too, with 0
