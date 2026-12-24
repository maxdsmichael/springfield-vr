extends Node
## The plants at 742: leaves on every one, planted in the ground, stirred by
## the air and pushed by whatever comes through. In a window it also compares
## pictures. Pass --foliage-shots with a private directory to keep them.
## godot --headless --xr-mode off --path godot res://town/main.tscn -- --pc-detail --run-shot-script res://tests/town/foliage.gd
## The picture checks need a window: leave out --headless.

const HEDGE := Vector3(10.12, 0.1, 9.6)
const BUDGET := 140000   # triangles in every plant together

var _checks := 0
var _failures := 0
var _folder := ""
var _camera: Camera3D


func run(app: Node) -> void:
	var args := OS.get_cmdline_user_args()
	if "--foliage-shots" in args:
		_folder = args[args.find("--foliage-shots") + 1]
	app.seasons.choose("clear")
	app.weather.configure("clear", "summer")
	app.house.set_time_of_day("day")
	app.player.spawn(Vector3(8.4, 0.0, 9.6), 0.0)
	await _frames(20)
	_shapes(app)
	var touch: FoliageTouch = app.house.get_node("FoliageTouch")
	_check(not touch.is_processing(), "asleep while nothing is in a plant")
	await _thrown(app, touch)
	await _walk(app, touch)
	await _snowball(app, touch)
	if DisplayServer.get_name() != "headless":
		await _pictures(app)
	print("FOLIAGE ", "PASS" if not _failures else "FAIL", " checks=", _checks, " failures=", _failures)
	get_tree().quit(1 if _failures else 0)
	# main.gd quits with 0 as soon as this returns, which would hide a failure.
	await get_tree().process_frame
	await get_tree().process_frame


func _shapes(app: Node) -> void:
	var total := 0
	var plants := 0
	for room in ["front-porch", "back-yard"]:
		for part: MeshInstance3D in app.house.get_node(room).find_children("*", "MeshInstance3D", true, false):
			if not part.get_meta("pc_canopy", false):
				continue
			plants += 1
			var box := part.mesh.get_aabb()
			var moving := 0
			var points := 0
			for i in part.mesh.get_surface_count():
				total += part.mesh.surface_get_array_index_len(i) / 3
				var colours: PackedColorArray = part.mesh.surface_get_arrays(i)[Mesh.ARRAY_COLOR]
				points += colours.size()
				for colour in colours:
					moving += int(colour.a > 0.2)
			_check(moving > points / 3, String(part.name) + " is mostly leaves that flutter")
			if box.position.y < 1.0:
				_check(box.position.y < 0.12, String(part.name) + " reaches its soil")
	_check(plants == 16, "all sixteen plants are dressed (%d)" % plants)
	_check(total < BUDGET, "%d triangles stay in the budget" % total)
	print("FOLIAGE triangles ", total)


func _thrown(app: Node, touch: FoliageTouch) -> void:
	var ball := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = 0.05
	ball.add_child(shape)
	ball.collision_layer = Layers.ITEMS
	ball.collision_mask = Layers.WORLD
	app.add_child(ball)
	ball.global_position = HEDGE + Vector3(-1.2, 0.35, 0.0)
	ball.linear_velocity = Vector3(5.0, 0.6, 0.0)
	var pushed := 0.0
	var dragged := 0.0
	for i in 40:
		await get_tree().physics_frame
		for slot in touch._slots:
			if slot.age < 0.1:
				pushed = maxf(pushed, slot.reach * slot.opened)
				dragged = maxf(dragged, slot.lean.x)
	_check(pushed > 0.2 and dragged > 0.02, "a thrown ball opens the leaves and drags them along (%.2f, %.2f)" % [pushed, dragged])
	ball.queue_free()
	await get_tree().create_timer(FoliageTouch.RING + 0.4).timeout
	_check(not touch.is_processing(), "the leaves settle and the work stops")


func _walk(app: Node, touch: FoliageTouch) -> void:
	var held := false
	for i in 40:
		app.player.spawn(Vector3(9.0 + i * 0.03, 0.0, 9.6), 0.0)
		await get_tree().physics_frame
		await get_tree().process_frame
		for slot in touch._slots:
			held = held or (slot.body == app.player.body and slot.opened > 0.9)
	_check(held, "a walker parts the hedge")
	# Standing still in it has to cost nothing, and stirring has to wake it.
	await get_tree().create_timer(FoliageTouch.RING + 0.4).timeout
	_check(not touch.is_processing() and _held_by(app, touch), "asleep, and still open, round someone standing still")
	var there: Vector3 = touch._slots.filter(func(s: FoliageTouch.Slot) -> bool: return s.body != null)[0].at
	app.player.spawn(Vector3(10.17, 0.0, 9.9), 0.0)
	await get_tree().create_timer(FoliageTouch.GLANCE * 3.0).timeout
	_check(touch._slots.any(func(s: FoliageTouch.Slot) -> bool: return s.body and s.at.distance_to(there) > 0.1),
			"the gap follows once they stir")
	app.player.spawn(Vector3(8.4, 0.0, 9.6), 0.0)
	# Leaving is noticed by physics, and any number of frames can pass first.
	for i in 30:
		await get_tree().physics_frame
		if not _held_by(app, touch):
			break
	_check(not _held_by(app, touch) and touch._slots.any(func(s: FoliageTouch.Slot) -> bool:
			return not s.body and s.age < FoliageTouch.RING), "it swings back after the walker leaves")
	await get_tree().create_timer(FoliageTouch.RING + 0.4).timeout
	_check(not touch.is_processing(), "asleep again")


func _held_by(app: Node, touch: FoliageTouch) -> bool:
	return touch._slots.any(func(s: FoliageTouch.Slot) -> bool: return s.body == app.player.body)


# Snowballs are not bodies, so they find the hedge by themselves.
func _snowball(app: Node, touch: FoliageTouch) -> void:
	app.weather.configure("snow", "winter")
	await _frames(20)
	var snow: Node = app.weather.snow_play
	_check(snow.active, "there is snow to throw")
	snow.launch(HEDGE + Vector3(-1.2, 0.3, 0.0), Vector3(9.0, 0.5, 0.0), 0.05, snow.BALL)
	var hit := false
	var through := false
	for i in 40:
		await get_tree().physics_frame
		hit = hit or touch._slots.any(func(s: FoliageTouch.Slot) -> bool: return not s.body and s.age < 0.3 and s.lean.x > 0.05)
		for j in snow._count:
			var piece: Object = snow._pieces[j]
			through = through or (piece.kind == snow.BALL and piece.at.x > HEDGE.x + 0.5)
	_check(hit, "a snowball shakes the hedge")
	_check(not through, "and breaks up in it")
	app.weather.configure("clear", "summer")
	await get_tree().create_timer(FoliageTouch.RING + 0.4).timeout
	_check(not touch.is_processing(), "asleep after the snowball")


# The film can stop and seek, so one moment always has to give one picture.
func _pictures(app: Node) -> void:
	_camera = Camera3D.new()
	_camera.fov = 50.0
	add_child(_camera)
	_camera.make_current()
	_camera.global_position = Vector3(8.7, 0.75, 9.9)
	_camera.look_at(Vector3(10.1, 0.0, 9.3))
	app.travel._hud.hide()
	app.house.view.look(_camera)
	app.house.view.settle()
	await _frames(6)
	var first := await _at(3.0, "air-300")
	var again := await _at(3.0, "")
	var next := await _at(3.0 + 1.0 / 24.0, "air-304")
	var later := await _at(4.2, "air-420")
	print("FOLIAGE change same %.4f, next frame %.4f, 1.2 s %.4f" % [
			_change(first, again), _change(first, next), _change(first, later)])
	_check(_change(first, again) < 0.0005, "the same moment gives the same picture")
	_check(_change(first, next) > 0.0008, "leaves move between two frames in still weather")
	_check(_change(first, later) > 0.004, "whole boughs sway")
	# Hold the air still, so all that changes is the push and the swing back.
	var spot := Vector4(9.95, 0.1, 9.35, 0.45)
	for age: float in [0.0, 0.12, 0.25, 0.5, 1.0, 1.7]:
		RenderingServer.global_shader_parameter_set(FoliageTouch.PUSH[0], spot)
		RenderingServer.global_shader_parameter_set(FoliageTouch.LEAN[0], Vector4(0.1, 0, 0, age))
		var swing := _change(first, await _at(3.0, "push-%03d" % roundi(age * 100)))
		print("FOLIAGE push %.2f s after: %.4f" % [age, swing])
		_check(swing > 0.01 if age == 0.0 else swing < 0.004 if age == 1.7 else true, "the push shows, then dies away")
	RenderingServer.global_shader_parameter_set(FoliageTouch.PUSH[0], Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("town_film_time", -1.0)


func _at(seconds: float, label: String) -> Image:
	RenderingServer.global_shader_parameter_set("town_film_time", seconds)
	await _frames(2)
	await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	if _folder and label:
		picture.save_png(_folder.path_join(label + ".png"))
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


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("FOLIAGE " + what)
