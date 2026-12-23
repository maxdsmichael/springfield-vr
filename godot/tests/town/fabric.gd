extends Node
## Cloth in the open air and round the back yard: the town hall flag, the
## washing, the curtains, the hammock and the sand. In a window it also checks
## that one moment of film always gives one picture.
## godot --headless --xr-mode off --path godot res://town/main.tscn -- --pc-detail --run-shot-script res://tests/town/fabric.gd

const BUDGET := 30000   # triangles in the flag and the wash together

var _checks := 0
var _failures := 0
var _app: Node


class Walk extends XRToolsMovementProvider:
	var push := Vector2.ZERO

	func physics_movement(_dt: float, body: XRToolsPlayerBody, _exclusive: bool) -> bool:
		body.ground_control_velocity = push
		return false


func run(app: Node) -> void:
	_app = app
	app.seasons.choose("clear")
	app.weather.configure("clear", "summer")
	app.house.set_time_of_day("day")
	app.player.spawn(Vector3(1.75, 0.0, -1.5), 0.0)
	await _physics(60)
	var line: Node = _behaviour("clothesline")
	var flag: MeshInstance3D = app.shells.get_node("Town hall flag")
	_cloth(flag, line)
	await _curtain()
	await _towel(line)
	await _hammock(_behaviour("hammock"))
	await _sand()
	if DisplayServer.get_name() != "headless":
		await _pictures(flag, line.wash)
	print("FABRIC ", "PASS" if not _failures else "FAIL", " checks=", _checks, " failures=", _failures)
	get_tree().quit(1 if _failures else 0)
	# main.gd quits with 0 as soon as this returns, which would hide a failure.
	await get_tree().process_frame
	await get_tree().process_frame


func _cloth(flag: MeshInstance3D, line: Node) -> void:
	var total := 0
	for mesh: MeshInstance3D in [flag, line.wash]:
		_check(mesh.mesh.get_surface_count() == 1, String(mesh.name) + " is one draw call")
		total += mesh.mesh.surface_get_array_index_len(0) / 3
		_check(mesh.mesh.surface_get_material(0) in _app.house.crown_materials, String(mesh.name) + " takes the storm's wind")
		_check(mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, String(mesh.name) + " casts a shadow")
	_check(total < BUDGET, "%d triangles stay in the budget" % total)
	_check(not line.is_processing() and not line.is_physics_processing(), "the washing runs no script")
	_app.weather.configure("hurricane", "summer")
	_check((flag.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter("wind") != Vector2.ZERO, "a hurricane reaches the flag")
	_app.weather.configure("clear", "summer")
	_check((flag.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter("wind") == Vector2.ZERO, "and leaves it")


# Walk across the TV room close by the window.
func _curtain() -> void:
	var curtain: Cloth
	for item: Cloth in _app.house.get_node("living-room").find_children("*", "Cloth", true, false):
		if not item.rag:
			curtain = item
	var facing: Vector3 = curtain._out
	var along: Vector3 = curtain._across.normalized()
	var middle: Vector3 = curtain._sheet_mid
	var from := middle + facing * 0.42 - along * 0.95
	_app.player.spawn(Vector3(from.x, 0.0, from.z), 0.0)
	await _physics(200)
	_check(_asleep(curtain), "a curtain at rest is asleep")
	var hem: Vector3 = curtain.soft.get_point_transform(curtain._foot)
	var stick := Walk.new()
	stick.push = Vector2(along.x, -along.z) * 1.4
	_app.player.body._movement_providers.append(stick)
	var moved := 0.0
	for i in 90:
		await get_tree().physics_frame
		moved = maxf(moved, curtain.soft.get_point_transform(curtain._foot).distance_to(hem))
		if i == 60:
			stick.push = Vector2.ZERO
	_app.player.body._movement_providers.erase(stick)
	stick.free()
	print("FABRIC curtain hem moved %.3f m, walker at %s" % [moved, _app.player.body.global_position])
	_check(moved > 0.015 and moved < 0.4, "somebody walking past stirs it softly (%.3f m)" % moved)
	_app.player.spawn(Vector3(6.0, 0.0, 9.0), 0.0)
	await _until(func() -> bool: return _asleep(curtain) or not curtain.soft.can_process(), 420)
	_check(_asleep(curtain) or not curtain.soft.can_process(), "it falls asleep again")


func _asleep(cloth: Cloth) -> bool:
	return PhysicsServer3D.soft_body_get_state(cloth.soft.get_physics_rid(), PhysicsServer3D.BODY_STATE_SLEEPING)


func _towel(line: Node) -> void:
	var towel: Cloth = line.towel
	_check(line._puffs.is_stopped(), "the real towel is left alone while nobody is near")
	_app.player.spawn(Vector3(12.6, -0.34, -11.0), -PI * 0.5)
	await _physics(20)
	_check(not line._puffs.is_stopped(), "it stirs for somebody in the yard")
	var hem: Vector3 = towel.soft.get_point_transform(towel._foot)
	var moved := 0.0
	for i in 300:
		await get_tree().physics_frame
		moved = maxf(moved, towel.soft.get_point_transform(towel._foot).distance_to(hem))
	print("FABRIC towel hem moved %.3f m" % moved)
	_check(moved > 0.003 and not towel.loose, "the breeze stirs it (%.3f m) and does not take it off the line" % moved)
	line._paint.set_shader_parameter("wind", Vector2(12.0, 0.0))   # a storm straight across the line
	moved = 0.0
	for i in 180:
		await get_tree().physics_frame
		moved = maxf(moved, towel.soft.get_point_transform(towel._foot).distance_to(hem))
	line._paint.set_shader_parameter("wind", Vector2.ZERO)
	print("FABRIC towel hem moved %.3f m in a gale" % moved)
	_check(moved > 0.15 and moved < 0.6 and not towel.loose, "a gale swings it with the rest and the pegs hold (%.3f m)" % moved)
	towel._come_off()   # what a hand does first
	await _physics(150)
	_check(towel.loose and towel.where().y < 0.4, "taken off its line it drops")
	towel.tidy()
	await _physics(20)
	_check(not towel.loose and towel.where().y > 0.8, "tidying hangs it up again")
	_app.player.spawn(Vector3(3.0, -0.34, -9.0), 0.0)
	await _physics(20)
	_check(line._puffs.is_stopped(), "the breeze stops when they leave")


func _hammock(bed: Node) -> void:
	_check(not bed.is_processing(), "the hammock hangs still")
	var home: Transform3D = bed.prop.global_transform
	bed.seat.taken.emit(null)
	await get_tree().create_timer(Player.SIT_FADE * 2.0 + 0.3).timeout
	_check(_app.player.seated, "it can be sat in")
	var eye: Vector3 = _app.head.global_position
	var swung := 0.0
	var strayed := 0.0
	for i in 60:
		await get_tree().physics_frame
		swung = maxf(swung, bed.prop.global_transform.origin.distance_to(home.origin) + absf(bed._angle))
		strayed = maxf(strayed, _app.head.global_position.distance_to(eye))
	_check(swung > 0.04 and strayed < 0.001, "it swings (%.3f) under an eye that keeps still (%.4f)" % [swung, strayed])
	_app.player.stand()
	await get_tree().create_timer(Player.SIT_FADE * 2.0 + 0.7).timeout
	_check(bed.is_processing(), "it swings back when they get out")
	await _until(func() -> bool: return not bed.is_processing(), 14 * Engine.physics_ticks_per_second)
	_check(not bed.is_processing() and bed.prop.global_transform.is_equal_approx(home), "it stops where it hung")


func _sand() -> void:
	var space: PhysicsDirectSpaceState3D = _app.get_world_3d().direct_space_state if _app is Node3D else get_viewport().world_3d.direct_space_state
	var heights: Array[float] = []
	for at: Vector2 in [Vector2(5.52, 6.8), Vector2(4.84, 6.36)]:   # the heap and the hole, room metres
		var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, 1.0, -4.84 - at.y), Vector3(at.x, -1.0, -4.84 - at.y), Layers.HAND_WORLD)
		var found := space.intersect_ray(ray)
		heights.append(found.position.y + 0.34 if found else -1.0)
	_check(heights[0] > 0.28 and heights[1] < 0.11 and heights[1] > 0.0, "hands feel the heap and the hole (%s)" % [heights])
	for label: String in ["sand bucket", "sand spade"]:
		var body: RigidBody3D = _app.house.get_node("back-yard/" + label).get_meta("carried").body
		_check(body.global_position.y > -0.25 and body.global_position.y < 0.1, label + " lies on the sand")


func _behaviour(kind: String) -> Node:
	for item: Node in _app.house.behaviours:
		if item.get_script().resource_path.ends_with("/%s.gd" % kind):
			return item
	return null


# The film can stop and seek, so one moment always has to give one picture.
func _pictures(flag: Node3D, wash: Node3D) -> void:
	var camera := Camera3D.new()
	camera.fov = 40.0
	camera.far = 400.0
	add_child(camera)
	camera.make_current()
	_app.travel._hud.hide()
	for shot: Array in [["flag", flag, Vector3(1.3, 0.0, 0.0), Vector3(3.5, -2.0, 9.0)], ["washing", wash, Vector3(2.0, -0.6, 0.0), Vector3(1.0, 0.3, 3.4)]]:
		camera.global_position = shot[1].to_global(shot[2] + shot[3])
		camera.look_at(shot[1].to_global(shot[2]))
		_app.house.view.look(camera)
		_app.house.view.settle()
		await _frames(6)
		var first := await _at(52.0)
		var again := await _at(52.0)
		var next := await _at(52.0 + 1.0 / 24.0)
		var later := await _at(53.1)
		print("FABRIC %s change same %.5f, next frame %.5f, 1.1 s %.5f" % [shot[0], _change(first, again), _change(first, next), _change(first, later)])
		_check(_change(first, again) < 0.0005, shot[0] + ": the same moment gives the same picture")
		_check(_change(first, next) > 0.0002, shot[0] + ": it moves between two frames")
		_check(_change(first, later) > 0.002, shot[0] + ": it moves a good way in a second")
	RenderingServer.global_shader_parameter_set("town_film_time", -1.0)


func _at(seconds: float) -> Image:
	RenderingServer.global_shader_parameter_set("town_film_time", seconds)
	await _frames(2)
	await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	return picture


func _change(a: Image, b: Image) -> float:
	var first := a.get_data()
	var second := b.get_data()
	var total := 0
	for i in range(0, first.size(), 7):
		total += absi(first[i] - second[i])
	return total / (255.0 * first.size() / 7.0)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _physics(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


# At most so many steps: most things are done long before.
func _until(done: Callable, steps: int) -> void:
	while steps > 0 and not done.call():
		steps -= 1
		await get_tree().physics_frame


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("FABRIC " + what)
