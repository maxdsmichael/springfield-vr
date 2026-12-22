# PC town, --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/water_impact.gd
# Add --impact-view for a fixed-camera listening comparison.
extends Node

const AT := Vector3(5.025, 0.35, -7.775)
const HEIGHTS := [0.0254, 0.254, 3.048]
var jet := Water.new()
var floor_body := StaticBody3D.new()
var checks := 0
var failures := 0


class Absorber extends Node:
	var share := 0.6

	func intercept(_a: Vector3, _b: Vector3, _floor_y: float, litres: float) -> float:
		WaterDrain.record_wiped(litres * share)
		return litres * share


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("WATER IMPACT FAIL ", label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _clear() -> void:
	jet.flow = 0.0
	var sheet := Water.floor_sheet_at(AT)
	if sheet:
		WaterDrain.record_wiped(sheet.water)
		sheet.free()


func _pour(height: float, rate: float, hz := 72, pressure := 0.0) -> Dictionary:
	_clear()
	jet.global_position = AT + Vector3.UP * height
	jet.flow = rate / Water.FULL
	jet.incoming_speed = pressure
	var wakes := Water._pool.wakes
	var voices: int = wakes._take
	var start := jet.poured
	for i in hz:
		jet.advance(1.0 / hz)
	var hit := jet._landing
	var sheet := Water.floor_sheet_at(AT)
	_check(sheet != null and hit.point.distance_to(AT) < 0.001, "stream reached the test floor")
	if not sheet:
		return {}
	var total := 0.0
	for d in sheet._depth:
		total += d
	_check(absf(total * sheet.cell_full_l - rate) < 0.00001 and absf(sheet.water - rate) < 0.00001
		and absf(jet.poured - start - rate) < 0.00001, "all litres accounted for in the actual cells")
	_check(absf(hit.speed - sqrt(19.62 * height + pressure * pressure)) < 0.001, "speed from the last release")
	_check(jet._sound.playing and jet._sound.global_position.distance_to(AT) < 0.001
		and jet._sound.stream == Water._loops.water_stone, "material loop follows the floor")
	_check(not jet._splash.emitting and wakes._count <= wakes.LIMIT, "one bounded spray")
	_check(posmod(wakes._take - voices, wakes._shots.size()) == (1 if hit.strength > 0.32 and rate >= 0.042 else 0), "at most one opening splash")
	var peak := 0.0
	for i in wakes._count:
		peak = maxf(peak, wakes._drops[i].velocity.y ** 2 / 19.62)
	var out := {"speed": hit.speed, "peak": peak, "count": wakes._count, "centre": sheet.depth_at(AT) * sheet.cell_full_l / rate,
		"ring": sheet._wave.w, "db": jet._sound.volume_db, "pitch": jet._sound.pitch_scale}
	print("WATER IMPACT ", height, " m ", rate, " L/s ", hz, " Hz ", out)
	return out


func _last_was(cue: String) -> bool:
	var wakes := Water._pool.wakes
	var voice: AudioStreamPlayer3D = wakes._shots[wakes._take - 1]
	for take in Sounds.takes(cue):
		if voice.stream == Sounds.decoded(take):
			return true
	return false


func _tests(app: Node) -> void:
	var low := _pour(HEIGHTS[0], 0.42)
	var mid := _pour(HEIGHTS[1], 0.42)
	var high := _pour(HEIGHTS[2], 0.42)
	for key in ["speed", "peak", "count", "ring", "db", "pitch"]:
		_check(low[key] < mid[key] and mid[key] < high[key], "height increases " + key)
	_check(low.centre > mid.centre and mid.centre > high.centre, "same dose reaches more neighbours at speed")
	var thin := _pour(0.254, 0.05)
	var heavy := _pour(0.254, 1.2)
	for key in ["peak", "count", "ring", "db"]:
		_check(thin[key] < mid[key] and mid[key] < heavy[key], "flow increases " + key)
	_check(thin.pitch > mid.pitch and mid.pitch > heavy.pitch, "more flow sounds fuller")
	for hz in [36, 180]:
		var other := _pour(0.254, 0.42, hz)
		_check(other.count == mid.count and is_equal_approx(other.db, mid.db), "spray and sound independent of tick rate")
	var hose := _pour(0.0254, 0.42, 72, 6.0)
	_check(hose.peak > mid.peak and hose.db > mid.db, "pressure survives a short final segment")
	_clear()
	var world := floor_body.get_world_3d()
	var from := AT + Vector3.UP * 0.254
	var wakes := Water._pool.wakes
	var sheet := Water.splash(world, app, from, 0.0005) as Water.WaterSheet
	var cell := sheet._world_to_cell(AT)
	var east := sheet._cell_to_world(cell.x + 1, cell.y)
	var width := sheet.cell_m * 0.75
	_check(_last_was("drip_stone"), "a first drop hears dry concrete")
	sheet.add_water(AT, 0.1, Water.COLOUR)
	Water.splash(world, app, from, 0.0005)
	_check(_last_was("drip_pool"), "a drop onto standing water plops")
	_clear()
	Water.splash(world, app, from, 0.025)
	var small: int = wakes._count
	_clear()
	Water.splash(world, app, from, 0.5)
	_check(wakes._count > small and _last_was("puddle_splash_3"), "half a litre throws more spray than 25 ml")
	_clear()
	jet.global_position = from
	jet.flow = 0.003 / Water.FULL
	var before: int = wakes._take
	for i in 15:
		jet.advance(1.0 / 72)
	_check(not wakes._count and wakes._take == before, "first fraction of a drip is quiet")
	jet.advance(1.0 / 72)
	_check(not jet._sound.playing and _last_was("drip_stone") and wakes._count == 1
		and Water.floor_sheet_at(AT)._wave.w > 0.0, "metered trickle starts the ring, drop and sound together")
	_clear()
	jet.flow = 1.0
	jet.advance(0.12)
	jet.global_position += Vector3.UP * (Water.FALLS + 1.0)
	jet.advance(0.12)
	_check(not jet._sound.playing and not jet._splash.emitting and not jet._landing.point.is_finite(), "no phantom landing on a miss")
	_clear()
	_check(not jet.is_physics_processing() and not jet._sound.playing and jet.incoming_speed == 0.0, "stopped stream sleeps and forgets pressure")
	var cloth := Absorber.new()
	Water.held_towels.append(cloth)
	jet.global_position = from
	jet.flow = 1.0
	jet.advance(0.1)
	_check(is_equal_approx(jet._landing.rate, Water.FULL * 0.4) and jet._sound.volume_db < mid.db, "absorption reduces impact and sound")
	_clear()
	cloth.share = 1.0
	jet.flow = 1.0
	jet.advance(0.1)
	_check(not jet._sound.playing and not Water.floor_sheet_at(AT) and not wakes._count, "absorbing the last drop leaves no splash")
	Water.held_towels.erase(cloth)
	cloth.free()
	_clear()
	var wall := CollisionShape3D.new()
	var edge := BoxShape3D.new()
	edge.size = Vector3(width, 0.06, width)
	wall.shape = edge
	floor_body.add_child(wall)
	wall.global_position = east + Vector3.UP * 0.03
	await _frames(2)
	jet.flow = 1.0
	jet.advance(0.1)
	sheet = Water.floor_sheet_at(AT)
	var dose := Water.FULL * 0.1
	var centre := sheet.depth_at(AT) * sheet.cell_full_l
	_check(sheet.depth_at(east) == 0.0
		and is_equal_approx(centre, dose * (1.0 - 0.75 * jet._landing.scatter)), "blocked spray stays in the central cell")
	jet.flow = 0.0
	await _frames(48)
	_check(not wakes._count and not wakes.is_physics_processing(), "airborne beads land and go to sleep")
	_clear()
	print("WATER IMPACT ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	if failures:
		get_tree().quit(1)
		await get_tree().create_timer(60.0).timeout


func run(app: Node) -> void:
	app.seasons.choose("clear")
	floor_body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	floor_body.set_meta("surface", "concrete")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6, 0.2, 6)
	shape.shape = box
	floor_body.add_child(shape)
	add_child(floor_body)
	floor_body.global_position = AT - Vector3.UP * 0.1
	add_child(jet)
	await _frames(8)
	if "--impact-view" in OS.get_cmdline_user_args():
		await _view(app)
	else:
		await _tests(app)


# Keep both the listener and the framing still across every trial.
func _view(app: Node) -> void:
	app.travel._hud.hide()
	# Keep the ordinary spatial mix and quiet just the outdoor ambience
	# in this listening test so birds cannot mask the smallest drops.
	app.weather.sound.process_mode = Node.PROCESS_MODE_DISABLED
	app.player.spawn(AT + Vector3.BACK * 1.8, 0.0)
	var tile := MeshInstance3D.new()
	tile.mesh = PlaneMesh.new()
	tile.mesh.size = Vector2(6, 6)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("#b0a697")
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tile.material_override = paint
	add_child(tile)
	tile.global_position = AT
	var nozzle := MeshInstance3D.new()
	nozzle.mesh = CylinderMesh.new()
	nozzle.mesh.top_radius = 0.015
	nozzle.mesh.bottom_radius = 0.015
	nozzle.mesh.height = 0.7
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#43607b")
	nozzle.material_override = metal
	jet.add_child(nozzle)
	nozzle.position.y = 0.35
	var camera := Camera3D.new()
	add_child(camera)
	camera.fov = 47
	camera.look_at_from_position(AT + Vector3(0.0, 0.47, 0.69), AT + Vector3.UP * 0.085)
	camera.make_current()
	app.house.view.look(camera)
	app.house.view.settle()
	await _frames(48)
	var walls := get_tree().get_first_node_in_group(SoundWalls.GROUP) as SoundWalls
	print("IMPACT EARS ", walls._ears, " ", walls._head, " floor ", walls.room_of(AT))
	for test in [[0.0254, 0.42], [0.254, 0.42], [3.048, 0.42], [0.254, 0.05], [0.254, 1.2], [0.254, 0.003], [0.254, 0.003, true]]:
		_clear()
		jet.global_position = AT + Vector3.UP * test[0]
		if test.size() > 2:
			Water.place_puddle(app, AT, 0.45, Water.COLOUR, floor_body)
		print("IMPACT VIEW ", Engine.get_process_frames(), " ", test)
		await _frames(12)
		jet.flow = test[1] / Water.FULL
		await _frames(32)
		if jet._sound.playing:
			print("IMPACT MIX ", jet._sound.bus, " ", walls.heard_db(jet._sound), " dB")
		else:
			print("IMPACT DROPS ", jet._landing.drip_cue())
		await _frames(83 if test[1] < 0.01 else 112)
		jet.flow = 0.0
		await _frames(44)
	nozzle.hide()
	for amount: float in [0.025, 0.5]:
		_clear()
		print("IMPACT VIEW ", Engine.get_process_frames(), " ", amount)
		await _frames(15)
		Water.splash(floor_body.get_world_3d(), app, AT + Vector3.UP * 0.254, amount)
		await _frames(86)
	_clear()
