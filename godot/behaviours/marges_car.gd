# The station wagon and the sedan share their controls and their wash. Cabin measurements are
# relative to the car floor. Only the sedan needs the uphill transform.
extends Node3D

const Trim := preload("res://lib/car_trim.gd")
const CarWash := preload("res://lib/car_wash.gd")
const Radio := preload("res://lib/car_radio.gd")

const DRIVER_EYE_LOCAL := Vector3(-0.42, 1.10, -0.08)
const DRIVER_STAND_LOCAL := Vector3(-1.28, 0.0, -0.22)
const SEAT_GRAB_LOCAL := Vector3(-0.58, 0.84, -0.22)
const HORN_LOCAL := Vector3(-0.42, 0.827, -0.43)
const SWITCH_LOCAL := Vector3(-0.626, 0.751, -0.496)
const HEADLIGHTS_LOCAL := [Vector3(-0.731, 0.60, -2.40), Vector3(0.731, 0.60, -2.40)]   # the middles of the two headlight lenses

var sedan := false
var app: Node
var prop: MeshInstance3D
var driver_seat: Holdable
var horn_button: PushButton
var headlight_button: PushButton
var headlights_on := false
var honks := 0
var doors: Array[Door] = []
var wash := CarWash.new()
var radio := Radio.new()
var frame: Node3D
var washer_button: PushButton
var _blades: Array[Node3D] = []
var _wipe_time := 0.0
var _weather_time := 0.0
var _opener: Node
var _weather: Node
var _flashes: Tween
var _yard: Node

var _beam_root: Node3D
var _head_lenses: MeshInstance3D   # the car's own lenses: parts of the prop
var _tail_lenses: MeshInstance3D
var _lens_on_mat: StandardMaterial3D
var _tail_on_mat: StandardMaterial3D


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	frame = prop
	if sedan:
		# The model's local cabin is pitched at its original grade. Its
		# parent aligns the whole assembly with the current driveway.
		frame = Node3D.new()
		frame.name = "uphill cabin"
		frame.transform = Transform3D(Basis(Vector3.RIGHT, atan(.085)), Vector3(0,.12992,-.03041))
		prop.add_child(frame)
	if "weather" in app:
		_weather = app.weather
	_build_driver_seat()
	_build_controls()
	_build_bodywork()
	_build_lights()
	_apply_lights()
	radio.setup(frame, sedan)
	_build_washers()
	set_physics_process(false)


# The cabin is one mesh and each liner travels on its own door. The shared hinges handle contact,
# latching, handle grips and tidy. Wash rays need the sloping window and sill of each actual skin.
func _build_bodywork() -> void:
	Trim.new().contact(frame, sedan)
	var cabin := Trim.new().cabin(frame, sedan)
	var interior := StaticBody3D.new()
	interior.collision_layer = Layers.HAND_WORLD
	interior.collision_mask = 0
	interior.set_meta("surface", "cloth")
	var seats := CollisionShape3D.new()
	var seat_shape := cabin.mesh.create_trimesh_shape()
	seat_shape.backface_collision = true
	seats.shape = seat_shape
	interior.add_child(seats)
	cabin.add_child(interior)

	var panels: Array = [prop]
	for panel: MeshInstance3D in prop.find_children("moving car door *", "MeshInstance3D", false, false):
		var hinges := panel.find_children("*", "Door", false, false)
		if hinges.is_empty():
			continue
		var door := hinges[0] as Door
		doors.append(door)
		panels.append(panel)
		var skin := door.body.get_child(0) as CollisionShape3D
		skin.shape = panel.mesh.create_convex_shape()
		skin.position = Vector3.ZERO
		var side := -1.0 if String(panel.name).ends_with("left") else 1.0
		var rear := "rear" in String(panel.name)
		Trim.new().liner(frame, panel, side, rear)
		if not rear:
			var mirror_shape := CollisionShape3D.new()
			var housing := BoxShape3D.new()
			housing.size = Vector3(0.18, 0.10, 0.13)
			mirror_shape.shape = housing
			door.body.add_child(mirror_shape)
			mirror_shape.global_position = frame.to_global(Vector3(side * 0.965, 0.90, -0.68))
	for panel_mi: MeshInstance3D in panels:
		_split_car_window_glass(panel_mi)
	add_child(wash)
	wash.setup(prop, panels, frame)
	wash.finished.connect(_clean)
	for door in doors:
		wash.bind_body(door.body, door.part as MeshInstance3D)
	for body in app.house._solids.get_children():
		if body is StaticBody3D and body.get_meta("prop", null) == prop and body.collision_layer == Layers.HAND_WORLD:
			if sedan:
				wash.bind_body(body, prop)
				continue
			# Add an inset weatherstrip seal under the windshield cowl, roof headliner, and rear hatch glass
			# so high-pressure wash rays grazing acute pillar/door seams can never leak into the cabin:
			for seal_cfg in [
				[Vector3(1.36, 0.06, 2.02), Vector3(0.0, 1.25, 0.62), 0.0],
				[Vector3(1.42, 0.06, 0.76), Vector3(0.0, 1.02, -0.66), deg_to_rad(37.0)],
				[Vector3(1.38, 0.06, 0.72), Vector3(0.0, 1.00, 1.92), deg_to_rad(-42.0)],
			]:
				var scs := CollisionShape3D.new()
				var sbox := BoxShape3D.new()
				sbox.size = seal_cfg[0]
				scs.shape = sbox
				scs.transform = Transform3D(Basis(Vector3.RIGHT, float(seal_cfg[2])), seal_cfg[1])
				body.add_child(scs)
			wash.bind_body(body, prop)


func _build_driver_seat() -> void:
	var spot := Node3D.new()
	spot.name = "car driver seat"
	spot.position = SEAT_GRAB_LOCAL
	frame.add_child(spot)

	var eye := frame.to_global(DRIVER_EYE_LOCAL)
	var stand := frame.to_global(DRIVER_STAND_LOCAL)

	driver_seat = Holdable.new()
	driver_seat.locks_hand = false
	driver_seat.priority = -1
	driver_seat.within = 0.24
	driver_seat.measure = func(p: Vector3) -> float:
		var box := AABB(frame.to_global(SEAT_GRAB_LOCAL) - Vector3(0.38, 0.28, 0.34), Vector3(0.76, 0.56, 0.68))
		return p.distance_to(p.clamp(box.position, box.end))
	driver_seat.allowed = func(_hand: XRController3D) -> bool:
		return not eye.is_equal_approx(app.player.seat_eye) and _driver_door_open()
	driver_seat.taken.connect(func(_hand: XRController3D):
		app.player.sit(eye, 0.0, stand))
	spot.add_child(driver_seat)
	spot.add_to_group("seats")


func _driver_door_open() -> bool:
	for door in doors:
		if door.part.name == &"moving car door front left":
			return door.angle() > deg_to_rad(20.0)
	return true


# The wagon uses a palette swatch and the sedan uses a separate glass material. Keep the
# triangles for collision and washing, but leave the window panes out of the black outline.
func _split_car_window_glass(mi: MeshInstance3D) -> void:
	if mi == null or not (mi.mesh is ArrayMesh):
		return
	var am := mi.mesh as ArrayMesh
	var new_mesh := ArrayMesh.new()
	var new_overrides: Array[Material] = []
	var glass_indices: Array[int] = []
	var ink_st := SurfaceTool.new()
	ink_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_ink_tris := false
	var any_glass := false

	for s in am.get_surface_count():
		var arr := am.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(verts.size())
			for k in verts.size():
				idx[k] = k
		var body_tris: Array[int] = []
		var glass_tris: Array[int] = []
		var tri_n := idx.size() / 3
		var paint := am.surface_get_material(s) as BaseMaterial3D
		var pane := sedan and paint != null and paint.albedo_color.to_html(false) == "9cddea"
		for t in tri_n:
			var is_glass := pane
			if uvs.size() == verts.size():
				var avg_uv := (uvs[idx[t * 3]] + uvs[idx[t * 3 + 1]] + uvs[idx[t * 3 + 2]]) / 3.0
				if absf(avg_uv.x - 0.352) < 0.022 and (absf(avg_uv.y - 0.398) < 0.022 or absf(avg_uv.y - (1.0 - 0.398)) < 0.022):
					is_glass = true
			if is_glass:
				glass_tris.append(t)
				any_glass = true
			else:
				body_tris.append(t)
		var base_mat := am.surface_get_material(s)
		var ov_mat := mi.get_surface_override_material(s)
		if not body_tris.is_empty():
			var bst := SurfaceTool.new()
			bst.begin(Mesh.PRIMITIVE_TRIANGLES)
			for t in body_tris:
				for k in 3:
					var vi := idx[t * 3 + k]
					if norms.size() == verts.size():
						bst.set_normal(norms[vi])
						ink_st.set_normal(norms[vi])
					if uvs.size() == verts.size():
						bst.set_uv(uvs[vi])
					bst.add_vertex(verts[vi])
					ink_st.add_vertex(verts[vi])
					has_ink_tris = true
			new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bst.commit_to_arrays())
			new_mesh.surface_set_name(new_mesh.get_surface_count() - 1, am.surface_get_name(s))
			if base_mat != null:
				new_mesh.surface_set_material(new_mesh.get_surface_count() - 1, base_mat)
			new_overrides.append(ov_mat)
		if not glass_tris.is_empty():
			var gst := SurfaceTool.new()
			gst.begin(Mesh.PRIMITIVE_TRIANGLES)
			for t in glass_tris:
				for k in 3:
					var vi := idx[t * 3 + k]
					if norms.size() == verts.size():
						gst.set_normal(norms[vi])
					if uvs.size() == verts.size():
						gst.set_uv(uvs[vi])
					gst.add_vertex(verts[vi])
			var gmat := StandardMaterial3D.new()
			gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
			gmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			gmat.albedo_color = Color(0.70, 0.90, 0.94, 0.22)
			new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, gst.commit_to_arrays())
			var g_idx := new_mesh.get_surface_count() - 1
			new_mesh.surface_set_name(g_idx, "car_glass")
			new_mesh.surface_set_material(g_idx, gmat)
			new_overrides.append(gmat)
			glass_indices.append(g_idx)

	if not any_glass:
		return
	mi.mesh = new_mesh
	mi.set_meta("glass_surfaces", glass_indices)
	for s in new_overrides.size():
		mi.set_surface_override_material(s, new_overrides[s])
	for child in mi.get_children():
		if child is MeshInstance3D and child.material_override == app.house.ink_material:
			(child as MeshInstance3D).mesh = ink_st.commit() if has_ink_tris else ArrayMesh.new()


func _build_controls() -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#342A30")
	dark.roughness = 0.7

	var dash_mat := StandardMaterial3D.new()
	dash_mat.albedo_color = Color("#4A3642")
	dash_mat.roughness = 0.82

	# 0. Cabin dashboard shelf, firewall bulkhead & steering column so the hollow engine bay / wheel arches
	# are cleanly closed off when sitting in the driver's seat:
	var firewall := MeshInstance3D.new()
	firewall.name = "car cabin dash"
	var fw_box := BoxMesh.new()
	fw_box.size = Vector3(1.36, 0.48, 0.16)
	firewall.mesh = fw_box
	firewall.material_override = dash_mat
	firewall.position = Vector3(0.0, 0.67, -0.63)
	frame.add_child(firewall)
	app.house.outline(firewall)

	var col_mesh := MeshInstance3D.new()
	col_mesh.name = "steering column"
	var col_cyl := CylinderMesh.new()
	col_cyl.top_radius = 0.036
	col_cyl.bottom_radius = 0.044
	col_cyl.height = 0.22
	col_cyl.radial_segments = 10
	col_mesh.mesh = col_cyl
	col_mesh.material_override = dark
	var wheel_basis := Basis(Vector3.RIGHT, deg_to_rad(62.0))
	col_mesh.transform = Transform3D(wheel_basis, HORN_LOCAL + wheel_basis * Vector3(0.0, -0.10, 0.0))
	frame.add_child(col_mesh)
	app.house.outline(col_mesh)

	# 1. Steering wheel rim + centre horn pad:
	var wheel_rim := MeshInstance3D.new()
	wheel_rim.name = "steering wheel"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.145
	torus.outer_radius = 0.172
	torus.rings = 32
	torus.ring_segments = 8
	wheel_rim.mesh = torus
	wheel_rim.material_override = dark
	wheel_rim.transform = Transform3D(wheel_basis, HORN_LOCAL)
	frame.add_child(wheel_rim)
	app.house.outline(wheel_rim)

	var horn_mesh := MeshInstance3D.new()
	horn_mesh.name = "moving car horn"
	var hm := CylinderMesh.new()
	hm.top_radius = 0.047
	hm.bottom_radius = 0.051
	hm.height = 0.024
	hm.radial_segments = 12
	horn_mesh.mesh = hm
	horn_mesh.material_override = dark
	# Seat the pad on the end of the column, along the tilted wheel's own axis.
	horn_mesh.transform = Transform3D(wheel_basis, HORN_LOCAL + wheel_basis.y * .022)
	frame.add_child(horn_mesh)
	Trim.solid(horn_mesh)
	app.house.outline(horn_mesh)
	horn_button = PushButton.new()
	horn_mesh.add_child(horn_button)
	horn_button.build(-wheel_basis.y, 0.012)
	horn_button.pressed.connect(func(hand):
		honk(hand))

	var wheel := Trim.new()
	for sign_x in [-1,1]:
		wheel.bar(Vector3(sign_x*.094, 0, .008),Vector3(.124,.022,.026),Color("#46343F"))
		wheel.bar(Vector3(sign_x*.099, .012, .008),Vector3(.091,.004,.012),Color("#BB9B83"))
	wheel.bar(Vector3(0,0,.093),Vector3(.036,.022,.128),Color("#46343F"))
	wheel.finish(wheel_rim, "wheel spokes")
	var badge := Trim.letter(horn_mesh, "✦", Vector3(0,.0125,0), .036)
	badge.rotation.x = -PI/2
	var stalk := Trim.new()
	stalk.bar(Vector3(-.527,.788,-.454),Vector3(.169,.015,.016),Color("#A9B4AF"),-.09)
	stalk.cushion(Vector3(-.603,.796,-.454),Vector3(.054,.028,.027),Color("#302733"))
	if sedan:
		stalk.bar(Vector3(-.340,.821,-.458),Vector3(.175,.012,.014),Color("#CBC0B5"),.32)
		stalk.cushion(Vector3(-.261,.848,-.458),Vector3(.052,.025,.026),Color("#352837"))
	stalk.finish(frame,"column stalks")
	# Both switches sit proud of the dash. Their sockets run back into its face.
	var sockets := Trim.new()
	sockets.bar(Vector3(SWITCH_LOCAL.x, SWITCH_LOCAL.y, -.53), Vector3(.027,.027,.048), Color("#46343F"))
	sockets.bar(Vector3(-.645,.682,-.533), Vector3(.048,.032,.033), Color("#302733"))
	sockets.finish(frame, "dashboard sockets")
	# 2. Chrome dashboard headlight pull-knob:
	var sw_mesh := MeshInstance3D.new()
	sw_mesh.name = "moving car headlights"
	var sm := CylinderMesh.new()
	sm.top_radius = 0.020
	sm.bottom_radius = 0.020
	sm.height = 0.024
	sm.radial_segments = 10
	sw_mesh.mesh = sm
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color("#E4E8EC")
	chrome.roughness = 0.35
	sw_mesh.material_override = chrome
	sw_mesh.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), SWITCH_LOCAL)
	frame.add_child(sw_mesh)
	Trim.solid(sw_mesh)
	app.house.outline(sw_mesh)
	headlight_button = PushButton.new()
	sw_mesh.add_child(headlight_button)
	headlight_button.build(Vector3.FORWARD, 0.012)
	headlight_button.pressed.connect(func(hand):
		toggle_headlights(hand))


func _clean() -> void:
	# A pair of parking flashes, then leave the switch exactly as the driver set it.
	_flashes = create_tween()
	for i in 2:
		_flashes.tween_callback(func():
			_head_lenses.material_override = _lens_on_mat
			_tail_lenses.material_override = _tail_on_mat
			Sounds.note("note_music_box", frame.to_global(Vector3(0,.7,-2)), 7 + 5*i, -7))
		_flashes.tween_interval(.15)
		_flashes.tween_callback(_apply_lights)
		_flashes.tween_interval(.12)


func _build_washers() -> void:
	var key := Trim.block(frame, "moving washer", Vector3(-.645,.682,-.498), Vector3(.056,.039,.042), "#455761")
	Trim.letter(key, "WASH", Vector3(0,0,.0215), .009)
	washer_button = Trim.button(key, .009)
	washer_button.pressed.connect(_wash_glass)
	for i in 2:
		var parts := Trim.new()
		parts.bar(Vector3(.235,0,0),Vector3(.47,.012,.013),Color("#342737"))
		parts.bar(Vector3(.297,.008,0),Vector3(.337,.009,.021),Color("#564951"))
		parts.bar(Vector3(.28,.017,0),Vector3(.127,.013,.018),Color("#BBB5B0"))
		_blades.append(parts.finish(frame, "wiper %d" % i))
	_blade_angle(0)
	if sedan:
		Trim.letter(frame, "2 0 2 V X X", Vector3(0,.568,2.306), .062, Color("#392B40"))
	else:
		var plate := Trim.new()
		plate.cushion(Vector3(0,.309,2.431), Vector3(.376,.15,.046), Color("#4C4140"))
		plate.cushion(Vector3(0,.31,2.456), Vector3(.355,.128,.009), Color("#FADE97"))
		for x in [-.132, .132]:
			plate.bar(Vector3(x,.357,2.462),Vector3(.011,.007,.004),Color("#766975"))
		plate.finish(frame, "tailgate plate")
		Trim.letter(frame, "S I M P", Vector3(0,.308,2.462), .067, Color("#3B3344"))
		_find_garage.call_deferred()
	_weather_time = 0


func _find_garage() -> void:
	for b in app.house.behaviours:
		if b.get_meta("room", null) != get_meta("room"):
			continue
		if b.has_method("door_box"):
			_opener = b
		if b.has_method("set_snow"):
			_yard = b


func _wash_glass(_hand: XRController3D) -> void:
	_wipe_time = 2.4
	wash.washer()
	Sounds.play("hose_rewind", frame.to_global(Vector3(0,.86,-1)), -14, 1.5)


func _blade_angle(t: float) -> void:
	for i in _blades.size():
		var pivot := -.116 + i*.612
		var base := _screen(pivot, 0)
		var tip := _screen(pivot - .47*cos(t+.055), .47*sin(t+.055))
		var x := (tip-base).normalized()
		var z := x.cross(Vector3(0,.77,-.64)).normalized()
		_blades[i].transform = Transform3D(Basis((tip-base)/.47,z.cross(x),z),base)
	wash.wipe(t)


func _screen(x: float, up: float) -> Vector3:
	if sedan:
		return Vector3(x, .852 + up*.659, -1.015 + up*.752)
	return Vector3(x, .864 + up*.603, -1.067 + absf(x)*.175 + up*.798)


func _process(dt: float) -> void:
	if _wipe_time > 0:
		_wipe_time = maxf(0, _wipe_time - dt)
		_blade_angle(1.49 * (.5 - .5*cos(TAU * _wipe_time / 1.2)))
	_weather_time -= dt
	if _weather_time > 0:
		return
	_weather_time = .4
	var mode := ""
	if _weather:
		mode = _weather.mode
	else:
		var args := OS.get_cmdline_user_args()
		var i := args.find("--weather")
		if i >= 0 and i+1 < args.size():
			mode = args[i+1]
	# Only the tail of the wagon catches windblown rain under the raised shutter.
	var exposure := 1.0 if sedan else (float(_opener.opening) if _opener else 0.0)
	wash.weather(mode, exposure)
	radio.set_storm(mode == "storm")
	if _yard:
		_yard.set_snow(mode in Settings.SNOW_LEVELS, exposure)


func _build_lights() -> void:
	_lens_on_mat = StandardMaterial3D.new()
	_lens_on_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lens_on_mat.albedo_color = Color(1.0, 0.96, 0.78)

	_tail_on_mat = StandardMaterial3D.new()
	_tail_on_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tail_on_mat.albedo_color = Color(1.0, 0.18, 0.14)

	_beam_root = Node3D.new()
	_beam_root.name = "headlight beams"
	frame.add_child(_beam_root)

	_head_lenses = prop.find_child("car head lights", false, false) as MeshInstance3D
	_tail_lenses = prop.find_child("car tail lights", false, false) as MeshInstance3D
	var beam_cone := CylinderMesh.new()
	beam_cone.top_radius = 0.08
	beam_cone.bottom_radius = 0.36
	beam_cone.height = 0.68
	beam_cone.radial_segments = 12
	beam_cone.cap_top = false
	beam_cone.cap_bottom = false
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.no_depth_test = false
	beam_mat.albedo_color = Color(1.0, 0.95, 0.72, 0.24)

	var lights := [Vector3(-.706,.61,-2.32),Vector3(.706,.61,-2.32)] if sedan else HEADLIGHTS_LOCAL
	for pos: Vector3 in lights:
		var cone := MeshInstance3D.new()
		cone.mesh = beam_cone
		cone.material_override = beam_mat
		cone.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), pos + Vector3(0.0, -0.05, -0.35))
		_beam_root.add_child(cone)


func honk(hand: Node = null) -> void:
	honks += 1
	Sounds.play("car_horn", frame.to_global(Vector3(0,.65,-2.1)), 2.0, .84 if sedan else 1.0)
	if hand is XRController3D:
		Haptics.pulse(hand, 0.82, 0.12, 145.0)


func toggle_headlights(hand: Node = null) -> void:
	headlights_on = not headlights_on
	Sounds.play("knob_chunk", frame.to_global(SWITCH_LOCAL), -3.0, 1.1 if headlights_on else 0.92)
	if hand is XRController3D:
		Haptics.clack(hand, 0.55)
	_apply_lights()


func _apply_lights() -> void:
	if _beam_root:
		_beam_root.visible = headlights_on
	_head_lenses.material_override = _lens_on_mat if headlights_on else null   # off, they are as the car is painted
	_tail_lenses.material_override = _tail_on_mat if headlights_on else null
	var room: Node3D = get_meta("room", null)
	if app and app.house and room:
		app.house.set_glow(room, "car_headlights", Color(0.18, 0.17, 0.13) if headlights_on else Color.BLACK)


func tidy() -> void:
	if _flashes:
		_flashes.kill()
	headlights_on = false
	_apply_lights()
	radio.tidy()
	_wipe_time = 0
	_blade_angle(0.0)
	if wash != null:
		wash.reset()
