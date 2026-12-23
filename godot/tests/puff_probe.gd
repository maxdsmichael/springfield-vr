# The PC's puff of smoke (lib/pc_shapes/smoke.gd), from many sides, before a loud colour. A fresh one hides all that is behind
# it but for its soft rim, and its light has no crumbs: small patches by themselves in the dark part.
# It needs a window, not --headless:
# godot --xr-mode off --path godot -- --pc-detail --run-shot-script res://tests/puff_probe.gd
# `--views FOLDER` keeps the pictures.
extends Node

const WIDE := 360               # the picture, in pixels
const BEHIND := Color(1, 0, 1)  # nothing in grey smoke is like it
const SIDES := 24
const WAYS: Array[Vector2] = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1),
		Vector2(.7, .7), Vector2(-.7, .7), Vector2(.7, -.7), Vector2(-.7, -.7)]

var _view := SubViewport.new()


func run(_app: Node) -> void:
	_view.size = Vector2i(WIDE, WIDE)
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = BEHIND
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	_view.add_child(world)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = .01
	camera.position.z = .4
	_view.add_child(camera)
	Fire._ensure_meshes()
	var puff: MeshInstance3D = Fire._pc_puff.new()
	puff.mesh = Fire._puff_mesh
	puff.material_override = Fire.puff_paint(Color(0.32, 0.31, 0.34))
	puff.max_radius = .07
	puff.life = 1.8
	puff.drift = Vector3.ZERO
	_view.add_child(puff)
	puff.set_process(false)
	var args := OS.get_cmdline_user_args()
	var folder := args[args.find("--views") + 1] if "--views" in args else ""
	var gaps := 0
	var crumbs := 0
	var seen := 0
	for i in SIDES:
		puff.phase = i * TAU / SIDES
		puff.age = puff.life * lerpf(.1, .34, (i % 4) / 3.0)   # after that it thins out
		puff._process(.0001)
		puff.position = Vector3.ZERO
		camera.size = puff.scale.x * 1.25   # it fills the picture
		for k in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var picture := _view.get_texture().get_image()
		if folder:
			picture.save_png(folder.path_join("puff_%02d.png" % i))
		var found := _look(picture)
		print("PUFF side %d: %d points of it, %d show what is behind, light crumbs %s" % [i, found[0], found[1], found[2]])
		seen += int(found[0] > WIDE * WIDE * .1)
		gaps += int(found[1] > 0)
		crumbs += int(not found[2].is_empty())
	if seen < SIDES or gaps or crumbs:
		push_error("PUFF seen from %d of %d sides, gaps in %d, crumbs in %d" % [seen, SIDES, gaps, crumbs])
		get_tree().quit(1)
	else:
		print("PUFF ok")
		get_tree().quit()


# How many points it covers, in how many of them well inside its outline you see through it, and how large its light crumbs are.
func _look(picture: Image) -> Array:
	picture.convert(Image.FORMAT_RGBF)
	var its := PackedByteArray()      # 1: something of it is here
	var light := PackedByteArray()    # 1: here it is light
	its.resize(WIDE * WIDE)
	light.resize(WIDE * WIDE)
	var most := 0.0
	var count := 0
	for y in WIDE:
		for x in WIDE:
			var c := picture.get_pixel(x, y)
			if c.r - c.g < .9:
				its[y * WIDE + x] = 1
				count += 1
				if c.r - c.g < .02:
					most = maxf(most, c.g)
	var rim := roundi(sqrt(count) * .06)   # well inside: so many points on, in all eight ways, it is there too
	var inside := PackedByteArray()
	inside.resize(WIDE * WIDE)
	var through := 0
	for y in range(rim, WIDE - rim):
		for x in range(rim, WIDE - rim):
			var i := y * WIDE + x
			var c := picture.get_pixel(x, y)
			light[i] = int(c.r - c.g < .02 and c.g > most * .86)
			inside[i] = its[i]
			for way in WAYS:
				if its[roundi(y + way.y * rim) * WIDE + roundi(x + way.x * rim)] == 0:
					inside[i] = 0
					break
			through += int(inside[i] == 1 and c.r - c.g > .05)
	# A light patch that comes to the outline is the top of a lobe there.
	var crumbs := []
	for from in light.size():
		if light[from] == 0:
			continue
		var todo := PackedInt32Array([from])
		light[from] = 0
		var size := 0
		var lone := true
		while todo:
			var p := todo[-1]
			todo.resize(todo.size() - 1)
			size += 1
			lone = lone and inside[p] == 1
			for next: int in [p - 1, p + 1, p - WIDE, p + WIDE]:
				if next >= 0 and next < light.size() and light[next]:
					light[next] = 0
					todo.append(next)
		if lone and size > 8 and size < count * .05:
			crumbs.append(size)
	return [count, through, crumbs]
