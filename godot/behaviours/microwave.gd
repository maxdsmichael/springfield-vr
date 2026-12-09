# Behaviour "microwave": the kitchen's countertop microwave with an inlaid 3D membrane touchpad,
# recessed VFD glass readout, mechanical door-eject push bar, and spinning glass turntable.
#
# Care for 3D VR:
# - Nothing floats in front of the cabinet: the control faceplate sits directly on the microwave's own
#   south-right front strip (local x = -0.0900, 3.6 cm recessed behind the curved door handle), with a
#   molded bezel around the dark VFD glass and the 7-segment green digits lying 0.4 mm proud of that glass
#   (the same rule as tv.gd and record_player.gd).
# - Below the VFD is a 12-key membrane touchpad (1..9, STOP/CLEAR, 0, START/+5s) drawn by
#   tools/draw_microwave_pad.py and wired with real fingertip TouchPoints + depressing 3D Start/Stop/Open
#   controls: punch in digits (e.g. 1-5 -> "0:15") and tap START, or tap START directly for +5 s; tap
#   STOP to cancel/clear; push the mechanical DOOR release bar at the bottom to pop the latch open 28 deg.
# - Idle, the display is a clock: the house's one time. Four digits and START set it, for the whole house
#   (1-2-3-0, START: half past twelve); a cooking time is three digits at most. END and ERR go back to
#   the time after a few seconds, or when the door is opened.
extends Node3D

const STEP_SECONDS := 5.0
const MAX_SECONDS := 599.0
const TURN_SPEED := 2.1       # radians a second of the glass turntable
const CAVITY_LIT := Color("#FFE9AE")
const CAVITY_OFF := Color("#D6D2C7")
const PLATTER_COLOUR := Color("#D7EEF4")

# Window opening in `moving microwave door`'s local frame (matching the full inner bezel opening of the door):
const DOOR_WIN_Y0 := -0.079
const DOOR_WIN_Y1 := 0.078
const DOOR_WIN_Z0 := -0.118
const DOOR_WIN_Z1 := 0.085

# Measured on the game microwave's actual right-hand front control strip in prop-local Godot coords
# (microwave faces -X; door occupies z = -0.182..+0.094; control panel strip occupies z = +0.098..+0.194,
# y = +0.030..+0.236, front surface at x = -0.0900).
const PANEL_X := -0.0902
const PAD_WIDTH := 0.086
const PAD_HEIGHT := 0.168
const PAD_CENTER := Vector3(PANEL_X, 0.144, 0.146)
const KEYS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "stop", "0", "start"]

var app: Node
var prop: Node3D
var door: Hinge
var start_button: PushButton
var eject_button: PushButton
var pad_keys: TouchPoints
var readout: Readout
var time_left := 0.0
var typed_digits := ""        # digits punched on the numeric touchpad before pressing START (up to 3 digits)
var running := false
var sparked := false          # true if metal inside tripped the safety cutout

var _cavity_box := AABB()     # world-space interior box where items sit on the turntable
var _liner_mat: StandardMaterial3D
var _turntable: Node3D
var _hum: AudioStreamPlayer3D
var _sparks: CPUParticles3D
var _metal_time := 0.0
var _key_indicator: MeshInstance3D
var _key_flash_left := 0.0
var _pad_spots := {}
var _spinning_items: Array[Carried] = []
var _time_shown := ""        # the house's time as the idle display last showed it: while it still says that, it keeps time
var _word_seconds := 0       # how long the idle display has said END or ERR in place of the time
const WORD_SECONDS := 4      # after that long it is a clock again


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	var door_node := prop.find_child("moving microwave door", true, false) as MeshInstance3D
	assert(door_node != null, "microwave: needs a 'moving microwave door' part")
	door = door_node.find_children("*", "Hinge", false, false)[0]
	var whole: AABB = prop.global_transform * (prop as MeshInstance3D).mesh.get_aabb()
	var door_box: AABB = door_node.global_transform * door_node.mesh.get_aabb()
	_carve_door_window(door_node)

	# Warm interior cavity liner and glass turntable behind the door gasket.
	var low := Vector3(door_box.end.x + 0.008, door_box.position.y + 0.020, door_box.position.z + 0.022)
	var high := Vector3(whole.end.x - 0.025, door_box.end.y - 0.020, door_box.end.z - 0.038)
	_cavity_box = AABB(low, (high - low).max(Vector3(0.14, 0.13, 0.14)))

	var liner := MeshInstance3D.new()
	var liner_mesh := BoxMesh.new()
	liner_mesh.size = _cavity_box.size
	liner_mesh.flip_faces = true
	liner.mesh = liner_mesh
	_liner_mat = _flat(CAVITY_OFF)
	liner.material_override = _liner_mat
	liner.set_meta("no_ink", true)
	add_child(liner)
	liner.global_position = _cavity_box.get_center()
	app.house.box_lines(liner, AABB(-liner_mesh.size * 0.5, liner_mesh.size))

	_turntable = Node3D.new()
	add_child(_turntable)
	_turntable.global_position = Vector3(_cavity_box.get_center().x, _cavity_box.position.y + 0.008, _cavity_box.get_center().z)
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	var r := minf(_cavity_box.size.x, _cavity_box.size.z) * 0.42
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = 0.008
	cyl.radial_segments = 16
	cyl.rings = 0
	disc.mesh = cyl
	disc.material_override = _flat(PLATTER_COLOUR)
	_turntable.add_child(disc)
	app.house.outline(disc)

	var solids: Node3D = app.house.get_node_or_null("Solids")
	if solids:
		var floor_body := StaticBody3D.new()
		floor_body.collision_layer = Layers.HAND_WORLD
		floor_body.set_meta("prop", prop)
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(_cavity_box.size.x, 0.016, _cavity_box.size.z)
		cs.shape = b
		floor_body.add_child(cs)
		solids.add_child(floor_body)
		floor_body.global_position = Vector3(_cavity_box.get_center().x, _cavity_box.position.y + 0.004, _cavity_box.get_center().z)

	_build_flush_control_panel()

	_hum = AudioStreamPlayer3D.new()
	_hum.stream = Sounds.looping("microwave_hum")
	_hum.unit_size = 1.8
	_hum.volume_db = -5.0
	add_child(_hum)
	_hum.global_position = _cavity_box.get_center()

	_sparks = _build_sparks()
	add_child(_sparks)
	_sparks.global_position = _cavity_box.get_center()

	door.opened.connect(_on_door_opened)
	door.shut.connect(_on_door_shut)


func _carve_door_window(door_node: MeshInstance3D) -> void:
	# Carve the opaque window fill and solid back-cap out of `moving microwave door`'s window opening while
	# keeping a solid 4-sided back bezel + inner window jambs (preserving `"cap "` so the door frame is closed
	# all round) and inserting a real translucent smoked screen-glass pane so you see inside clearly in VR.
	var src := door_node.mesh as ArrayMesh
	if src == null or src.get_surface_count() == 0:
		return
	var dbox := src.get_aabb()
	var out := ArrayMesh.new()
	var cap_mat: Material = null
	for s in src.get_surface_count():
		var mat := src.surface_get_material(s)
		var mname := mat.resource_name if mat != null else ""
		if mname.begins_with("cap "):
			cap_mat = mat
			continue
		if "glass_whiteline" in mname.to_lower():
			continue
		var arr := src.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(verts.size())
			for k in verts.size():
				idx[k] = k
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var kept := 0
		for t in idx.size() / 3:
			var i0 := idx[t * 3]
			var i1 := idx[t * 3 + 1]
			var i2 := idx[t * 3 + 2]
			var c := (verts[i0] + verts[i1] + verts[i2]) / 3.0
			if "simpsons_palette" in mname.to_lower() and c.y > DOOR_WIN_Y0 - 0.005 and c.y < DOOR_WIN_Y1 + 0.005 and c.z > DOOR_WIN_Z0 - 0.005 and c.z < DOOR_WIN_Z1 + 0.005:
				continue
			if src.get_surface_count() == 1 and c.y > DOOR_WIN_Y0 + 0.002 and c.y < DOOR_WIN_Y1 - 0.002 and c.z > DOOR_WIN_Z0 + 0.002 and c.z < DOOR_WIN_Z1 - 0.002:
				continue
			for ii in [i0, i1, i2]:
				if norms.size() == verts.size():
					st.set_normal(norms[ii])
				if uvs.size() == verts.size():
					st.set_uv(uvs[ii])
				st.add_vertex(verts[ii])
			kept += 1
		if kept > 0:
			var out_arr := st.commit_to_arrays()
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arr)
			if mat != null:
				out.surface_set_material(out.get_surface_count() - 1, mat)

	# Build the 4-sided back bezel around the window opening + 4 inner window-jamb reveal strips:
	if cap_mat == null:
		var cm := _flat(Color("#7DCCEE"))
		cm.resource_name = "cap moving microwave door"
		cap_mat = cm
	var st_cap := SurfaceTool.new()
	st_cap.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xb := dbox.end.x - 0.0005
	var xf := clampf(0.0035, dbox.position.x + 0.004, xb - 0.003)
	var y0 := dbox.position.y
	var y1 := dbox.end.y
	var z0 := dbox.position.z
	var z1 := dbox.end.z
	# 4 back-face bezel strips (+X normal): bottom, top, north, south
	_add_quad_x(st_cap, xb, y0, DOOR_WIN_Y0, z0, z1, 1.0)
	_add_quad_x(st_cap, xb, DOOR_WIN_Y1, y1, z0, z1, 1.0)
	_add_quad_x(st_cap, xb, DOOR_WIN_Y0, DOOR_WIN_Y1, z0, DOOR_WIN_Z0, 1.0)
	_add_quad_x(st_cap, xb, DOOR_WIN_Y0, DOOR_WIN_Y1, DOOR_WIN_Z1, z1, 1.0)
	# 4 inner window-jamb reveal strips connecting xf..xb around the window cutout
	_add_jamb_y(st_cap, DOOR_WIN_Y0, xf, xb, DOOR_WIN_Z0, DOOR_WIN_Z1, 1.0)
	_add_jamb_y(st_cap, DOOR_WIN_Y1, xf, xb, DOOR_WIN_Z0, DOOR_WIN_Z1, -1.0)
	_add_jamb_z(st_cap, DOOR_WIN_Z0, xf, xb, DOOR_WIN_Y0, DOOR_WIN_Y1, 1.0)
	_add_jamb_z(st_cap, DOOR_WIN_Z1, xf, xb, DOOR_WIN_Y0, DOOR_WIN_Y1, -1.0)
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st_cap.commit_to_arrays())
	out.surface_set_material(out.get_surface_count() - 1, cap_mat)
	door_node.mesh = out

	# Sync the door's silhouette Ink hull to the carved window mesh and strip any baked glare lines across the glass:
	for child in door_node.get_children():
		if child is MeshInstance3D and child.material_override == app.house.ink_material:
			(child as MeshInstance3D).mesh = out
		elif child is MeshInstance3D and child.material_override == app.house.line_material and child.mesh is ArrayMesh:
			_trim_window_lines(child as MeshInstance3D)

	# Insert a translucent smoked microwave window-screen pane inside the carved door bezel:
	var glass := MeshInstance3D.new()
	glass.name = "microwave door glass"
	glass.set_meta("no_ink", true)
	var gbox := BoxMesh.new()
	gbox.size = Vector3(0.0025, DOOR_WIN_Y1 - DOOR_WIN_Y0, DOOR_WIN_Z1 - DOOR_WIN_Z0)
	glass.mesh = gbox
	var gmat := StandardMaterial3D.new()
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.cull_mode = BaseMaterial3D.CULL_BACK
	gmat.roughness = 0.25
	gmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	gmat.albedo_color = Color(0.11, 0.14, 0.17, 0.28)
	glass.material_override = gmat
	glass.position = Vector3((xf + xb) * 0.5, (DOOR_WIN_Y0 + DOOR_WIN_Y1) * 0.5, (DOOR_WIN_Z0 + DOOR_WIN_Z1) * 0.5)
	door_node.add_child(glass)
	app.house.box_lines(glass, AABB(-gbox.size * 0.5, gbox.size))


static func _add_quad_x(st: SurfaceTool, x: float, ya: float, yb: float, za: float, zb: float, nx: float) -> void:
	if yb <= ya + 0.0002 or zb <= za + 0.0002:
		return
	var n := Vector3(nx, 0.0, 0.0)
	var p00 := Vector3(x, ya, za)
	var p01 := Vector3(x, ya, zb)
	var p11 := Vector3(x, yb, zb)
	var p10 := Vector3(x, yb, za)
	var pts: Array = [p00, p10, p11, p00, p11, p01] if nx > 0.0 else [p00, p11, p10, p00, p01, p11]
	for p: Vector3 in pts:
		st.set_normal(n)
		st.add_vertex(p)


static func _add_jamb_y(st: SurfaceTool, y: float, xa: float, xb: float, za: float, zb: float, ny: float) -> void:
	var n := Vector3(0.0, ny, 0.0)
	var p00 := Vector3(xa, y, za)
	var p01 := Vector3(xa, y, zb)
	var p11 := Vector3(xb, y, zb)
	var p10 := Vector3(xb, y, za)
	var pts: Array = [p00, p01, p11, p00, p11, p10] if ny > 0.0 else [p00, p11, p01, p00, p10, p11]
	for p: Vector3 in pts:
		st.set_normal(n)
		st.add_vertex(p)


static func _add_jamb_z(st: SurfaceTool, z: float, xa: float, xb: float, ya: float, yb: float, nz: float) -> void:
	var n := Vector3(0.0, 0.0, nz)
	var p00 := Vector3(xa, ya, z)
	var p01 := Vector3(xa, yb, z)
	var p11 := Vector3(xb, yb, z)
	var p10 := Vector3(xb, ya, z)
	var pts: Array = [p00, p10, p11, p00, p11, p01] if nz > 0.0 else [p00, p11, p10, p00, p01, p11]
	for p: Vector3 in pts:
		st.set_normal(n)
		st.add_vertex(p)


static func _trim_window_lines(lines_mi: MeshInstance3D) -> void:
	var am := lines_mi.mesh as ArrayMesh
	if am == null or am.get_surface_count() == 0:
		return
	var arr := am.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var custom0: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	if verts.is_empty() or idx.is_empty() or custom0.size() != verts.size() * 4:
		return
	var kept_idx := PackedInt32Array()
	for t in idx.size() / 3:
		var a := verts[idx[t * 3]]
		var b := verts[idx[t * 3 + 1]]
		var c := verts[idx[t * 3 + 2]]
		var mid := (a + b + c) / 3.0
		if mid.y > DOOR_WIN_Y0 + 0.004 and mid.y < DOOR_WIN_Y1 - 0.004 and mid.z > DOOR_WIN_Z0 + 0.004 and mid.z < DOOR_WIN_Z1 - 0.004:
			continue
		kept_idx.append(idx[t * 3])
		kept_idx.append(idx[t * 3 + 1])
		kept_idx.append(idx[t * 3 + 2])
	if kept_idx.size() == idx.size() or kept_idx.is_empty():
		return
	arr[Mesh.ARRAY_INDEX] = kept_idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {},
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	lines_mi.mesh = out


func _build_flush_control_panel() -> void:
	# 1. Flush inlaid membrane touchpad slab sitting directly on the real control panel face (2 mm relief).
	var pad_mesh := MeshInstance3D.new()
	pad_mesh.name = "microwave touchpad"
	var pbox := BoxMesh.new()
	pbox.size = Vector3(0.0024, PAD_HEIGHT, PAD_WIDTH)
	pad_mesh.mesh = pbox
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_texture = load("res://textures/microwave_pad.png")
	pad_mat.roughness = 0.85
	pad_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	# Orient UV on the -X face of BoxMesh so left-to-right runs north-to-south (+Z) and top-to-bottom runs -Y.
	var quad := QuadMesh.new()
	quad.size = Vector2(PAD_WIDTH, PAD_HEIGHT)
	var face_decal := MeshInstance3D.new()
	face_decal.mesh = quad
	var decal_mat := StandardMaterial3D.new()
	decal_mat.albedo_texture = load("res://textures/microwave_pad.png")
	decal_mat.roughness = 0.9
	decal_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	face_decal.material_override = decal_mat
	prop.add_child(pad_mesh)
	pad_mesh.material_override = _flat(Color(0.22, 0.21, 0.24))
	pad_mesh.position = PAD_CENTER + Vector3(0.0008, 0.0, 0.0)
	app.house.outline(pad_mesh)

	pad_mesh.add_child(face_decal)
	face_decal.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-0.0013, 0.0, 0.0))

	# 2. Molded recessed window rim around the VFD glass (top 18..110 / 560 of pad = y_off +0.050..+0.078).
	var vfd_y := PAD_CENTER.y + PAD_HEIGHT * (0.5 - 64.0 / 560.0)
	var vfd_h := PAD_HEIGHT * (84.0 / 560.0)
	var vfd_w := PAD_WIDTH * (216.0 / 256.0)
	var vfd_surface_x := pad_mesh.position.x - 0.0013

	# Readout sits 0.4 mm proud of the recessed dark VFD glass itself — coplanar with the panel, never floating!
	readout = Readout.new(Vector2(vfd_w * 0.88, vfd_h * 0.72), 5, Color("#58F08A"))
	add_child(readout)
	readout.global_transform = prop.global_transform * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(vfd_surface_x - 0.0004, vfd_y, PAD_CENTER.z))
	_show_time()
	var minute := Timer.new()   # idle, it is a clock: it looks at the house's time once a second, like the alarm clock
	minute.timeout.connect(_keep_time)
	add_child(minute)
	minute.start(1.0)
	app.house.time_set.connect(_keep_time)

	# Subtle tactile depression highlight ring when a membrane key is pressed.
	_key_indicator = MeshInstance3D.new()
	var kq := QuadMesh.new()
	kq.size = Vector2(PAD_WIDTH * 0.27, PAD_HEIGHT * 0.14)
	_key_indicator.mesh = kq
	var kmat := StandardMaterial3D.new()
	kmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	kmat.albedo_color = Color(1.0, 0.96, 0.68)
	_key_indicator.material_override = kmat
	_key_indicator.visible = false
	prop.add_child(_key_indicator)

	# 3. 3x4 TouchPoints mapped cleanly onto the 12 membrane keys (rows y = 144..536 / 560, cols x = 16..240 / 256).
	var spots := {}
	var start_local := Vector3.ZERO
	for i in KEYS.size():
		var col := i % 3
		var row := i / 3
		var u := (16.0 + (float(col) + 0.5) * ((256.0 - 32.0) / 3.0)) / 256.0
		var v := (144.0 + (float(row) + 0.5) * ((536.0 - 144.0) / 4.0)) / 560.0
		# On a -X-facing quad (Basis rotated -90 deg around Y): +X_quad maps to +Z_local!
		var loc := Vector3(vfd_surface_x - 0.0005, PAD_CENTER.y + (0.5 - v) * PAD_HEIGHT, PAD_CENTER.z + (u - 0.5) * PAD_WIDTH)
		spots[KEYS[i]] = prop.to_global(loc)
		if KEYS[i] == "start":
			start_local = loc
	_pad_spots = spots
	pad_keys = TouchPoints.new(spots, 0.012)

	# Physical tactile membrane PushButton right on the START pad ("moving microwave start") so both
	# TouchPoints and PushButton presses depress 1.5 mm into the real membrane panel cleanly!
	var btn_mesh := MeshInstance3D.new()
	btn_mesh.name = "moving microwave start"
	var btn_box := BoxMesh.new()
	btn_box.size = Vector3(0.002, PAD_HEIGHT * 0.145, PAD_WIDTH * 0.26)
	btn_mesh.mesh = btn_box
	var start_mat := _flat(Color("#3EB260"))
	start_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	start_mat.albedo_color = Color(0.24, 0.70, 0.38, 0.02)   # flush membrane overlay over the drawn START pad
	btn_mesh.material_override = start_mat
	prop.add_child(btn_mesh)
	btn_mesh.position = start_local + Vector3(-0.0006, 0.0, 0.0)
	start_button = PushButton.new()
	btn_mesh.add_child(start_button)
	start_button.build(Vector3.RIGHT, 0.0018)
	start_button.pressed.connect(_on_start_pressed)

	# 4. Real 3D mechanical DOOR EJECT / OPEN push-bar below the touchpad (`y = 0.042`), flush with the panel!
	var eject_mesh := MeshInstance3D.new()
	eject_mesh.name = "moving microwave open"
	var ebox := BoxMesh.new()
	ebox.size = Vector3(0.008, 0.020, PAD_WIDTH * 0.90)
	eject_mesh.mesh = ebox
	eject_mesh.material_override = _flat(Color(0.82, 0.79, 0.72))
	prop.add_child(eject_mesh)
	eject_mesh.position = Vector3(PANEL_X - 0.0025, 0.044, PAD_CENTER.z)
	app.house.outline(eject_mesh)
	eject_button = PushButton.new()
	eject_mesh.add_child(eject_button)
	eject_button.build(Vector3.RIGHT, 0.0055)
	eject_button.pressed.connect(_on_eject_pressed)


func _on_eject_pressed(hand: XRController3D) -> void:
	Sounds.play("knob_chunk", eject_button.part.global_position, -2.0, 1.05)
	if hand:
		Haptics.clack(hand, 0.72)
	if door and not door_is_open():
		door.body.freeze = false
		door.set_angle(deg_to_rad(28.0))
		door.opened.emit()


func _press_pad_key(key: String) -> void:
	if key == "start":
		_on_start_pressed(null)
		return
	var spot_w: Vector3 = _pad_spots.get(key, prop.to_global(PAD_CENTER))
	_key_indicator.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), prop.to_local(spot_w) + Vector3(-0.0003, 0, 0))
	_key_indicator.visible = true
	_key_flash_left = 0.12
	Sounds.play("microwave_key", spot_w, -4.0)
	for hand: XRController3D in app.hands:
		if Hands.fingertip(hand).distance_to(spot_w) < 0.035:
			Haptics.tick(hand, 0.42, 200.0)
	if key == "stop":
		if running:
			_stop_run(false)
			_update_clock()
		else:
			typed_digits = ""
			time_left = 0.0
			sparked = false
			_show_time()
		return
	if key.is_valid_int() and not running:
		if typed_digits.length() >= 4:   # three are a cooking time, four a time of day for the clock
			typed_digits = typed_digits.substr(1)
		typed_digits += key
		var val := int(typed_digits)
		var mins := val / 100
		var secs := val % 100
		readout.text = "%d:%02d" % [mins, secs]


func _build_sparks() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 0.009
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#FED90F")
	m.material = mat
	p.mesh = m
	p.amount = 14
	p.lifetime = 0.22
	p.one_shot = true
	p.explosiveness = 0.85
	p.spread = 180.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.emitting = false
	return p


func door_is_open() -> bool:
	return door != null and absf(door.angle()) > deg_to_rad(2.5)


func _on_door_opened() -> void:
	if running:
		_stop_run(false)
	_set_light(true)
	if time_left <= 0.0 and typed_digits == "":   # END or ERR, and the food is being taken out: it is a clock again
		_show_time()


func _on_door_shut() -> void:
	if not running:
		_set_light(false)


func _on_start_pressed(hand: XRController3D) -> void:
	Sounds.play("knob_click", start_button.part.global_position, -3.0, 1.35)
	if hand:
		Haptics.clack(hand, 0.58)
	if not running and typed_digits.length() == 4:
		_set_clock()
		return
	if door_is_open():
		Sounds.play("microwave_key", _cavity_box.get_center(), -4.0)
		if hand:
			Haptics.thud(hand, 0.55)
		return
	sparked = false
	_metal_time = 0.0
	if not running and typed_digits != "":
		var val := int(typed_digits)
		var entered := float((val / 100) * 60 + (val % 100))
		typed_digits = ""
		time_left = clampf(entered if entered > 0.0 else STEP_SECONDS, 1.0, MAX_SECONDS)
	else:
		time_left = minf(time_left + STEP_SECONDS, MAX_SECONDS)
	_update_clock()
	if not running:
		running = true
		_gather_items_on_platter()
		_set_light(true)
		if _hum.stream and not _hum.playing:
			_hum.play()


func _gather_items_on_platter() -> void:
	_spinning_items.clear()
	var check_box := _cavity_box.grow(0.015)
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried and not (h as Carried).broken and (h as Carried).holder == null:
			var c := h as Carried
			if check_box.has_point(c.body.global_transform * c.box.get_center()):
				_spinning_items.append(c)


func _physics_process(dt: float) -> void:
	if pad_keys != null and app != null:
		for key: String in pad_keys.poll(app.hands):
			if key != "start":   # physical PushButton on "start" already triggers _on_start_pressed for fingertips
				_press_pad_key(key)
	if _key_flash_left > 0.0:
		_key_flash_left -= dt
		if _key_flash_left <= 0.0 and _key_indicator:
			_key_indicator.visible = false

	if not running:
		return
	if door_is_open():
		_stop_run(false)
		_set_light(true)
		return
	var step_angle := TURN_SPEED * dt
	_turntable.rotate_y(step_angle)
	var has_metal := false
	var axis_origin := _turntable.global_position
	for c in _spinning_items:
		if not is_instance_valid(c) or c.broken or c.holder != null:
			continue
		if c.kind == Matter.KINDS.metal:
			has_metal = true
		var rel := c.body.global_position - axis_origin
		var turned := Basis(Vector3.UP, step_angle) * rel
		c.body.global_transform = Transform3D(Basis(Vector3.UP, step_angle) * c.body.global_basis, axis_origin + turned)
	if has_metal:
		_metal_time += dt
		if _metal_time >= 0.8:
			sparked = true
			_sparks.emitting = true
			Sounds.play("tv_static", _cavity_box.get_center(), -2.0, 1.6)
			Sounds.play("microwave_key", _cavity_box.get_center(), -2.0)
			time_left = 0.0
			readout.text = "ERR"
			_stop_run(false)
			return
	var prev_sec := ceili(time_left)
	time_left = maxf(time_left - dt, 0.0)
	if ceili(time_left) != prev_sec:
		_update_clock()
	if time_left <= 0.0:
		_stop_run(true)


# With no timer set or running, the display is a clock: the house's one time (house.gd time_dict), as
# every clock in the house shows it.
func _show_time() -> void:
	_time_shown = House.time_text(app.house.time_dict())
	readout.text = _time_shown
	_word_seconds = 0


# Once a second, and when a clock is set: the clock moves on, unless the display has something else to
# say (a time being punched in, a countdown, one stopped part way). END and ERR are said for a few
# seconds, and then it is a clock again.
func _keep_time() -> void:
	if running or typed_digits != "" or time_left > 0.0:
		return
	if readout.text != _time_shown:
		_word_seconds += 1
		if _word_seconds < WORD_SECONDS:
			return
	_show_time()


# Four digits and START: that is the time, on this clock and every other in the house (house.gd
# set_time). As a twelve-hour clock is set, one to twelve o'clock stays in the half of the day it is now;
# thirteen to twenty-three is the afternoon. Not a time of day (2-5-7-0): it beeps and stays as it was.
func _set_clock() -> void:
	var hour := int(typed_digits) / 100
	var minute := int(typed_digits) % 100
	typed_digits = ""
	if hour > 23 or minute > 59:
		Sounds.play("microwave_key", _cavity_box.get_center(), -4.0)
	else:
		if hour <= 12:
			hour = hour % 12 + (12 if app.house.time_dict().hour >= 12 else 0)
		app.house.set_time(hour, minute)
	_show_time()


func _update_clock() -> void:
	var secs := ceili(time_left)
	if secs <= 0:
		readout.text = "END"
	else:
		readout.text = "%d:%02d" % [secs / 60, secs % 60]


func _stop_run(finished_cleanly: bool) -> void:
	running = false
	_spinning_items.clear()
	if _hum.playing:
		_hum.stop()
	_set_light(door_is_open())
	if finished_cleanly:
		readout.text = "END"
		Sounds.play("microwave_ding", _cavity_box.get_center())


func _set_light(on: bool) -> void:
	if _liner_mat:
		_liner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if on else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		_liner_mat.albedo_color = CAVITY_LIT if on else CAVITY_OFF
	if app and app.house:
		app.house.set_glow(get_meta("room", null), "microwave", Color(0.10, 0.08, 0.04) if on else Color.BLACK)


func tidy() -> void:
	time_left = 0.0
	typed_digits = ""
	sparked = false
	_stop_run(false)
	_set_light(false)
	if _key_indicator:
		_key_indicator.visible = false
	if readout:
		_show_time()


static func _flat(colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m
