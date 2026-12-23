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
# - With the player's own episodes, somebody waits beside it through some of the longer runs and calls the
#   end himself, just as the bell rings (clips/kitchen/microwave, docs/audio-and-clips.md).
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const BING := 11.06    # seconds from the start of his piece to the moment he calls the end
const LONG := 15.0     # seconds: he waits only for a run longer than this,
const EVERY := 4       # and only for the first of each so many

const STEP_SECONDS := 5.0
const MAX_SECONDS := 599.0
const TURN_SPEED := 2.1       # radians a second of the glass turntable
const CAVITY_LIT := Color("#FFE9AE")
const CAVITY_OFF := Color("#D6D2C7")
const PLATTER_COLOUR := Color("#D7EEF4")

# Measured on the game microwave's actual right-hand front control strip in prop-local Godot coords
# (microwave faces -X; door occupies z = -0.182..+0.094; control panel strip occupies z = +0.098..+0.194,
# y = +0.030..+0.236, front surface at x = -0.0900).
const PANEL_X := -0.0902
const PAD_WIDTH := 0.086
const PAD_HEIGHT := 0.168
const PAD_CENTER := Vector3(PANEL_X, 0.144, 0.146)
const KEYS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "stop", "0", "start"]
const DRAWN := "res://lib/pc_shapes/cooking.gd"   # the PC's drawings of the plate, the keys and the catch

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
var hungry: ShowVoice         # whoever waits beside it
var _ran := 0.0               # seconds this run has lasted
var _long_runs := 0

var _cavity_box := AABB()     # world-space interior box where items sit on the turntable
var _bulb: OmniLight3D
var _liner_mat: StandardMaterial3D
# The cavity as it looks lit, never shown. While it lives, Godot keeps the lit cavity's shader; with nothing
# else using that shader, it was thrown away each time the light went off and built again when it came on.
var _lit_keeper: StandardMaterial3D
var _turntable: Node3D
var _hum: AudioStreamPlayer3D
var _latch_position: Vector3
var _unlatched := false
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
	_fit_door_glass_and_latch(door_node)

	# Bind the microwave's own rounded inner cooking cavity (and 0-asset cavity walls) to `_liner_mat`
	# so opening or running the microwave lights the real cavity directly with zero double-walled liner box!
	_liner_mat = _flat(CAVITY_OFF)
	_bind_cavity_surfaces()
	_lit_keeper = _flat(CAVITY_LIT)
	_lit_keeper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lit_keeper.get_rid()   # builds its shader now

	var low := Vector3(door_box.end.x + 0.002, door_box.position.y + 0.013, door_box.position.z + 0.018)
	var high := Vector3(whole.end.x - 0.032, door_box.end.y - 0.014, door_box.end.z - 0.051)
	_cavity_box = AABB(low, (high - low).max(Vector3(0.14, 0.13, 0.14)))
	if Settings.pc_detail:
		_bulb = OmniLight3D.new()
		_bulb.name = "Microwave bulb"
		_bulb.omni_range = 0.38
		_bulb.light_color = Color("#ffe5b3")
		_bulb.light_energy = 0.11
		_bulb.shadow_enabled = false
		_bulb.visible = false
		prop.add_child(_bulb)
		_bulb.global_position = Vector3(low.x + 0.04, high.y - 0.025, _cavity_box.get_center().z)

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
	if Settings.pc_detail:
		load(DRAWN).turntable(disc, PLATTER_COLOUR)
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

	hungry = ShowVoice.on(prop, "kitchen/microwave", Vector3(-0.3, 0.5, -0.4))   # his head, before the hinge side

	_sparks = _build_sparks()
	add_child(_sparks)
	_sparks.global_position = _cavity_box.get_center()

	door.opened.connect(_on_door_opened)
	door.shut.connect(_on_door_shut)


func _fit_door_glass_and_latch(door_node: MeshInstance3D) -> void:
	# `rooms/kitchen/spec.json` removes the opaque game pane/glare and caps the rounded 3D door bezel at build
	# time. Fit the translucent smoked window-screen pane inside the 3D bezel, add solid glass collision on
	# `door.body`, and mount a 3D interlock latch hook on the inner latch stile.
	var dbox := door_node.mesh.get_aabb()
	var wy0 := dbox.position.y + 0.011
	var wy1 := dbox.end.y - 0.012
	var wz0 := dbox.position.z + 0.016
	var wz1 := dbox.end.z - 0.049
	var gx := dbox.end.x - 0.0035

	var glass := MeshInstance3D.new()
	glass.name = "microwave door glass"
	glass.set_meta("no_ink", true)
	var gbox := BoxMesh.new()
	gbox.size = Vector3(0.0025, maxf(wy1 - wy0, 0.08), maxf(wz1 - wz0, 0.08))
	glass.mesh = gbox
	var gmat := StandardMaterial3D.new()
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.cull_mode = BaseMaterial3D.CULL_BACK
	gmat.roughness = 0.25
	gmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	gmat.albedo_color = Color(0.11, 0.14, 0.17, 0.28)
	glass.material_override = gmat
	glass.position = Vector3(gx, (wy0 + wy1) * 0.5, (wz0 + wz1) * 0.5)
	door_node.add_child(glass)

	if door and door.body:
		var glass_cs := CollisionShape3D.new()
		var glass_shape := BoxShape3D.new()
		glass_shape.size = Vector3(0.010, gbox.size.y, gbox.size.z)
		glass_cs.shape = glass_shape
		door.body.add_child(glass_cs)
		glass_cs.global_transform = glass.global_transform

	# 3D inner safety-interlock latch hook on the latch stile (facing +X into the cabinet face when shut):
	var latch := MeshInstance3D.new()
	latch.name = "microwave door latch"
	var lbox := BoxMesh.new()
	lbox.size = Vector3(0.014, 0.020, 0.005)
	latch.mesh = lbox
	latch.material_override = _flat(Color("#34383E"))
	latch.position = Vector3(dbox.end.x + 0.006, (wy0 + wy1) * 0.5, dbox.end.z - 0.024)
	if Settings.pc_detail:
		load(DRAWN).door_catch(latch, latch.material_override.albedo_color)
	door_node.add_child(latch)
	_latch_position = prop.to_local(latch.global_position)
	app.house.outline(latch)


func _bind_cavity_surfaces() -> void:
	# Separate the PS3 microwave's rounded inner cooking cavity (`y_local > 0.04`) from its 4 bottom feet
	# (`y_local <= 0.04`) so `_liner_mat` lights the actual rounded cavity with zero extra inner BoxMesh.
	var mi := prop as MeshInstance3D
	var src := mi.mesh as ArrayMesh if mi else null
	if src != null:
		var rebuilt := ArrayMesh.new()
		var changed := false
		for s in src.get_surface_count():
			var mat := mi.get_active_material(s)
			if mat == null:
				mat = src.surface_get_material(s)
			var mname := mat.resource_name.to_lower() if mat != null else ""
			if not ("simpsons_palette" in mname):
				rebuilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(s), [], {}, Stuff.kept(src, s))
				if mat != null:
					rebuilt.surface_set_material(rebuilt.get_surface_count() - 1, mat)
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
			var st_feet := SurfaceTool.new()
			st_feet.begin(Mesh.PRIMITIVE_TRIANGLES)
			var n_feet := 0
			var st_cav := SurfaceTool.new()
			st_cav.begin(Mesh.PRIMITIVE_TRIANGLES)
			var n_cav := 0
			for t in idx.size() / 3:
				var i0 := idx[t * 3]
				var i1 := idx[t * 3 + 1]
				var i2 := idx[t * 3 + 2]
				var cy := (verts[i0].y + verts[i1].y + verts[i2].y) / 3.0
				var target := st_cav if cy > 0.04 else st_feet
				for ii in [i0, i1, i2]:
					if norms.size() == verts.size():
						target.set_normal(norms[ii])
					if uvs.size() == verts.size():
						target.set_uv(uvs[ii])
					target.add_vertex(verts[ii])
				if cy > 0.04:
					n_cav += 1
				else:
					n_feet += 1
			if n_feet > 0:
				rebuilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st_feet.commit_to_arrays())
				if mat != null:
					rebuilt.surface_set_material(rebuilt.get_surface_count() - 1, mat)
			if n_cav > 0:
				rebuilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st_cav.commit_to_arrays())
				rebuilt.surface_set_material(rebuilt.get_surface_count() - 1, _liner_mat)
				changed = true
		if changed:
			mi.mesh = rebuilt
			for s in mi.mesh.get_surface_count():
				mi.set_surface_override_material(s, null)

	for wall_name in ["microwave top", "microwave bottom", "microwave back", "microwave north side", "microwave control column"]:
		var w := prop.find_child(wall_name, false, false) as MeshInstance3D
		if w != null:
			w.material_override = _liner_mat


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
	pad_mesh.add_child(face_decal)
	face_decal.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-0.0013, 0.0, 0.0))
	if Settings.pc_detail:   # keys to touch in place of the printed ones
		face_decal.free()
		load(DRAWN).keypad(pad_mesh, KEYS)
	app.house.outline(pad_mesh)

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
	if Settings.pc_detail:
		load(DRAWN).key_light(_key_indicator)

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
	if Settings.pc_detail:   # after build, so a finger finds it where it always was
		load(DRAWN).start_key(btn_mesh)

	# 4. Real 3D mechanical DOOR EJECT / OPEN push-bar below the touchpad (`y = 0.042`), flush with the panel!
	var eject_mesh := MeshInstance3D.new()
	eject_mesh.name = "moving microwave open"
	var ebox := BoxMesh.new()
	ebox.size = Vector3(0.008, 0.020, PAD_WIDTH * 0.90)
	eject_mesh.mesh = ebox
	eject_mesh.material_override = _flat(Color(0.82, 0.79, 0.72))
	prop.add_child(eject_mesh)
	eject_mesh.position = Vector3(PANEL_X - 0.0025, 0.044, PAD_CENTER.z)
	if Settings.pc_detail:
		load(DRAWN).door_bar(eject_mesh, eject_mesh.material_override.albedo_color)
	app.house.outline(eject_mesh)
	eject_button = PushButton.new()
	eject_mesh.add_child(eject_button)
	eject_button.build(Vector3.RIGHT, 0.0055)
	eject_button.pressed.connect(_on_eject_pressed)


func _on_eject_pressed(hand: XRController3D) -> void:
	if hand:
		Haptics.clack(hand, 0.72)
	if door and not door_is_open():
		door.body.freeze = false
		door.set_angle(deg_to_rad(28.0))
		door.opened.emit()


func _press_pad_key(key: String) -> void:
	if not app.house.appliances_on:
		return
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
	if Settings.pc_detail:
		load(DRAWN).sparks(p)
	return p


func door_is_open() -> bool:
	return door != null and absf(door.angle()) > deg_to_rad(2.5)


func _on_door_opened() -> void:
	# Both a hand pull and the mechanical release move this latch, even without power.
	_unlatched = true
	hungry.stop()
	Sounds.play("microwave_open", prop.to_global(_latch_position))
	if running:
		_stop_run(false)
	_set_light(true)
	if time_left <= 0.0 and typed_digits == "":   # END or ERR, and the food is being taken out: it is a clock again
		_show_time()


func _on_door_shut() -> void:
	# A handle released within the hinge's closed range can also emit shut.
	if _unlatched:
		_unlatched = false
		Sounds.play("microwave_shut", prop.to_global(_latch_position))
	if not running:
		_set_light(false)


func _on_start_pressed(hand: XRController3D) -> void:
	Sounds.play("knob_click", start_button.part.global_position, -3.0, 1.35)
	if hand:
		Haptics.clack(hand, 0.58)
	if not app.house.appliances_on:
		return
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
	hungry.stop()   # with more time on the clock he would call the end too soon
	_update_clock()
	if not running:
		running = true
		_ran = 0.0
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
	if pad_keys != null and app != null and _pad_busy():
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
			_sparks.visible = true
			_sparks.emitting = true
			Sounds.play("microwave_key", _cavity_box.get_center(), -2.0)
			time_left = 0.0
			readout.text = "ERR"
			_stop_run(false)
			return
	var prev_sec := ceili(time_left)
	var due := time_left > BING
	time_left = maxf(time_left - dt, 0.0)
	_ran += dt
	if due and time_left <= BING and _ran + time_left > LONG:
		if _long_runs % EVERY == 0:
			hungry.say(0.0)
		_long_runs += 1
	if ceili(time_left) != prev_sec:
		_update_clock()
	if time_left <= 0.0:
		_stop_run(true)


# With no timer set or running, the display is a clock: the house's one time (house.gd time_dict), as
# every clock in the house shows it.
func _show_time() -> void:
	_time_shown = House.time_text(app.house.time_dict()) if app.house.appliances_on else ""
	readout.text = _time_shown
	_word_seconds = 0


# Once a second, and when a clock is set: the clock moves on, unless the display has something else to
# say (a time being punched in, a countdown, one stopped part way). END and ERR are said for a few
# seconds, and then it is a clock again.
func _keep_time() -> void:
	if not app.house.appliances_on or running or typed_digits != "" or time_left > 0.0:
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
	else:
		hungry.stop()


# Whether the keypad could feel anything this tick: a fingertip or a loose thing in reach of it, or a touch
# it still has to give or let go of. Nearly always no, and then its twelve keys need not be asked one by one.
# The keys lie within 10 cm of PAD_CENTER, so these reaches are generous.
func _pad_busy() -> bool:
	if not pad_keys._struck.is_empty() or pad_keys._resting.values().any(func(on: String) -> bool: return on != ""):
		return true
	var mid := prop.to_global(PAD_CENTER)
	for t: Array in PushButton.tips():
		if (t[0] as Vector3).distance_to(mid) < 0.3:
			return true
	for thing in Carried.astir:
		if is_instance_valid(thing) and (thing as Carried).near_to(mid, 0.15):
			return true
	return false


func _set_light(on: bool) -> void:
	on = on and app.house.appliances_on
	if _bulb:
		_bulb.visible = on
	if _liner_mat:
		var glows := on and _bulb == null   # on the PC the bulb lights the walls, so the corners stay to be seen
		_liner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if glows else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		_liner_mat.albedo_color = CAVITY_LIT if glows else CAVITY_OFF
	if app and app.house:
		app.house.set_glow(get_meta("room", null), "microwave", Color(0.10, 0.08, 0.04) if on else Color.BLACK)


func supply_changed(powered: bool) -> void:
	if not powered:
		_clear_program()
	else:
		_set_light(door_is_open())
		_show_time()


func _clear_program() -> void:
	time_left = 0.0
	typed_digits = ""
	sparked = false
	_sparks.emitting = false
	_sparks.visible = false
	_metal_time = 0.0
	_key_flash_left = 0.0
	_stop_run(false)
	if _key_indicator:
		_key_indicator.visible = false
	if readout:
		_show_time()


func tidy() -> void:
	_unlatched = false
	_clear_program()
	_set_light(false)
	hungry.tidy()
	_long_runs = 0


static func _flat(colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m
