# Moves the eye by a tenth of a millimetre before every mirror. Nothing may change places in the glass: a poster and its wall,
# a door and its panels. In a headset that is a flicker, and one still picture does not show it. It needs a window:
# godot --path godot --xr-mode off --rendering-method forward_plus --rendering-driver vulkan --windowed --resolution 1280x720
# --audio-driver Dummy res://town/main.tscn -- --pc-detail --run-shot-script res://tests/town/mirror_steps.gd
extends Node

const STEPS := 4
const MOST := 60        # pixels of 921,600 that may change at a step. The room itself, seen without a mirror, has up to 40
var _failed := 0


func run(app: Node) -> void:
	if DisplayServer.get_name() == "headless":
		print("MIRROR STEPS skipped: it looks at pictures, so it needs a window")
		return
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.fov = 60.0
	add_child(cam)
	cam.make_current()
	app.player.body.enabled = false
	app.travel._hud.hide()
	var views := 0
	for hour: String in ["day", "night"]:
		app.house.set_time_of_day(hour)
		app.weather.configure("clear", "summer")
		for m: Node in get_tree().get_nodes_in_group("mirrors"):
			if m.glass_mesh == null:
				continue
			m._update_mirror_plane()
			var room: AABB = (app.house.view.rooms[m._my_room_name] as AABB).grow(-0.25)
			for side: float in [-1.0, 0.0, 1.0]:
				# From straight before it and from either side, across a wide one: from there it is worst.
				var eye: Vector3 = m._mirror_origin + m._mirror_normal * maxf(m.half_size.x * 1.5, 1.0) + m._mirror_u * side * maxf(m.half_size.x * 1.6, 0.6)
				eye = eye.clamp(room.position, room.end)
				views += 1
				var most := await _most(app, cam, eye, m._mirror_origin)
				print("MIRROR STEPS %s, %s, side %d: %d" % [m._my_room_name, hour, int(side), most])
				if most > MOST:
					_failed += 1
					push_error("FAIL %d pixels change places in the mirror of %s, %s, side %d" % [most, m._my_room_name, hour, int(side)])
	print("MIRROR STEPS views=", views, " failures=", _failed)
	get_tree().quit(1 if _failed else 0)


func _most(app: Node, cam: Camera3D, eye: Vector3, look: Vector3) -> int:
	cam.look_at_from_position(eye, look)
	app.player.spawn(Vector3(eye.x, eye.y - 1.6, eye.z), 0.0)
	app.house.view.look(cam)
	app.house.view.settle()
	await get_tree().create_timer(1.0).timeout
	var most := 0
	var before: PackedByteArray
	for i in STEPS + 1:
		cam.global_position = eye + cam.global_basis.x * 0.0001 * i
		for frame in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var picture := get_viewport().get_texture().get_image()
		picture.convert(Image.FORMAT_L8)
		var now := picture.get_data()
		if i:
			most = maxi(most, _patches(before, now, picture.get_width()))
		before = now
	return most


# Pixels that changed clearly together with all eight round them. An edge that moved does not count.
func _patches(a: PackedByteArray, b: PackedByteArray, wide: int) -> int:
	var hit := PackedInt32Array()
	var on := PackedByteArray()
	on.resize(a.size())
	for i in a.size():
		if absi(a[i] - b[i]) > 16:
			on[i] = 1
			hit.append(i)
	var count := 0
	for i in hit:
		if i > wide and i < a.size() - wide - 1 and on[i - wide - 1] + on[i - wide] + on[i - wide + 1] + on[i - 1] + on[i + 1] \
				+ on[i + wide - 1] + on[i + wide] + on[i + wide + 1] == 8:
			count += 1
	return count
