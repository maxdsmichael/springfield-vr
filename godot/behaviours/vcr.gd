# Behaviour "vcr": a 1990s motorized slot-loading VHS deck on top of the TV + a walnut 10-slot VHS tower
# holding grabbable Seasons 1–10 cassettes beside the TV.
#
# How it feels:
#   - Pick any Season 1–10 VHS cassette off the walnut tower stand beside the TV. Each cassette has its own
#     collector-colour molded 90s plastic shell, dual tape-reel windows, and either your own box-art cover
#     from `Media.folder("vhs")` (installed by `python tools/media.py vhs`) or a retro 1990s ruled T-120
#     home-taped sticker label!
#   - Push the nose of a cassette up to the VCR slot on top of the TV: the spring-loaded smoked flap swings
#     inward, motorized rollers catch and pull the tape smoothly into the throat, and the internal carriage
#     drops it onto the capstan spindle with a mechanical whir-CHUNK—switching the TV onto that Season!
#   - Four physical 3D transport PushButtons on the VCR face:
#       REW (<<)   scrub backward 15 s (or hold to shuttle-rewind with CRT tracking lines)
#       PLAY (>||) play / pause the loaded tape
#       FF  (>>)   scrub forward 15 s (or hold to shuttle-fast-forward with CRT tracking lines)
#       EJECT (^)  lifts the carriage and motorized-spits the cassette halfway out of the flap to grab!
extends Node3D

const TAPE_SIZE := Vector3(0.188, 0.025, 0.104)   # real VHS cassette: 18.8 cm wide x 2.5 cm thick x 10.4 cm deep
const SLOT_CATCH_DIST := 0.082                    # metres from slot mouth where motorized rollers catch a held tape
const PERCH_Z := 0.080                            # metres out from slot frame when ejected: ~77% of tape protruding cleanly to grab
const EJECT_CLEAR_Z := 0.145                      # metres: an ejected tape must pull clear past this before auto-insert re-arms
const PULL_IN_TIME := 0.40                        # seconds: horizontal roller feed into throat
const DROP_DOWN_TIME := 0.18                      # seconds: vertical carriage drop onto spindle
const EJECT_LIFT_TIME := 0.16                     # seconds: carriage lift off spindle
const EJECT_OUT_TIME := 0.34                      # seconds: motorized spit halfway out of flap
const DRY_EJECT_TIME := 0.30                     # seconds the flap kicks open when EJECT is pressed with no tape in
const SCRUB_TAP_SEC := 15.0                      # seconds jumped on a quick REW / FF tap
const SHUTTLE_RATE := 14.0                        # seconds per second while holding REW / FF
const DRAWN := "res://lib/pc_shapes/recorder.gd"  # the PC's drawings of all this

const SHELL_COLOURS := [
	Color("#F2C21A"),   # Season 1: Simpsons Yellow
	Color("#DF4A2A"),   # Season 2: Bart Shirt Red-Orange
	Color("#3A8CE6"),   # Season 3: Springfield Sky Blue
	Color("#7B48C2"),   # Season 4: Krusty Purple
	Color("#4CB244"),   # Season 5: Isotope Green
	Color("#2C4E8E"),   # Season 6: Marge Hair Navy
	Color("#E26DA2"),   # Season 7: Frosted Donut Pink
	Color("#22968A"),   # Season 8: Couch Teal
	Color("#28272E"),   # Season 9: Classic 90s T-120 Charcoal Black
	Color("#E4921E"),   # Season 10: Duff Amber Gold
]

var app: Node
var tv: Node3D
var tv_b: Node
var tapes: Array[Dictionary] = []   # [{season, body, carried, visual, reel_l, reel_r, home_xf}, ...]
var loaded_tape: Dictionary = {}
var perched_tape: Dictionary = {}   # ejected out of the slot mouth, waiting to be grabbed
var _ejected_must_clear: Dictionary = {}   # prevents an ejected tape from re-triggering slot catch before being pulled free

var state := "empty"                # "empty", "loading_pull", "loading_drop", "loaded", "ejecting_lift", "ejecting_push", "perched"
var _anim_t := 0.0
var _anim_tape: Dictionary = {}
var _anim_from := Transform3D.IDENTITY
var _powered := true
var _autoplay := false
var _motor: AudioStreamPlayer3D
var _stalled_at: Transform3D

var _deck_root: Node3D
var _flap_pivot: Node3D
var _flap_angle := 0.0
var _dry_eject_t := 0.0             # seconds left of an empty EJECT's flap kick
var _tower_root: Node3D

var btn_rew: PushButton
var btn_play: PushButton
var btn_ff: PushButton
var btn_eject: PushButton

var _shuttle_dir := 0               # -1 while holding REW, +1 while holding FF, 0 otherwise
var _shuttle_hold_t := 0.0
var _counter_tick := 0.0
var _blank_label_tex: ImageTexture


# Attaches `vcr (tv)` once per House.build() without modifying house.gd or rooms/tv-room/spec.json.
static func ensure_attached(main: Node) -> Node:
	if main == null or main.house == null:
		return null
	var house: House = main.house
	var existing: Node = house.get_node_or_null("vcr (tv)")
	if existing != null:
		return existing
	var tv_room := house.get_node_or_null("tv-room") as Node3D
	if tv_room == null:
		return null
	var tv_prop := tv_room.find_child("tv", true, false) as Node3D
	if tv_prop == null:
		return null
	var vcr: Node3D = (load("res://behaviours/vcr.gd") as GDScript).new()
	vcr.name = "vcr (tv)"
	vcr.set_meta("room", tv_room)
	house.add_child(vcr)
	tv_prop.set_meta("vcr_behaviour", vcr)
	vcr.setup(tv_prop, main)
	house.behaviours.append(vcr)
	if house.view != null and house.view._scenes.has("tv-room"):
		house.view._scenes["tv-room"].append(vcr)
	return vcr


func setup(prop: Node3D, main: Node) -> void:
	app = main
	tv = prop
	tv_b = tv.get_meta("behaviour", null)
	_blank_label_tex = _make_retro_vhs_label_texture()
	_build_vcr_slot_and_buttons()
	_build_walnut_tower_and_tapes()
	if Settings.pc_detail:
		# This deck is attached at runtime, outside the room behaviour loader.
		app.house.appliance_power_changed.connect(supply_changed)
		_powered = app.house.appliances_on


func supply_changed(powered: bool) -> void:
	_powered = powered
	if powered:
		if state == "empty":
			_check_slot_insertion(true)   # don't snatch a tape already in someone's hand
		return
	_stop_shuttle()
	_dry_eject_t = 0.0
	_autoplay = false   # finish seating an interrupted tape without starting the TV
	if not _anim_tape.is_empty():
		_stalled_at = _slot_frame().affine_inverse() * _anim_tape.body.global_transform
	_stop_motor()


func _stop_motor() -> void:
	if is_instance_valid(_motor):
		_motor.stop()
		_motor.queue_free()
		_motor = null


func _run_motor(inward: bool) -> void:
	if Settings.pc_detail:
		_stop_motor()   # eject can reverse the motor while it is still pulling in
	var sfx := "vcr_insert" if inward else "vcr_eject"
	if Sounds.stream(sfx) == null:
		sfx = "tape_zip"
	_motor = Sounds.play(sfx, slot_mouth_world(), -3.0 if inward else -2.5, 0.78 if inward else 0.92)


func _slot_local() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI / 2.0 - 0.077), Vector3(0.1658, 0.74875, 0.182))


func _slot_frame() -> Transform3D:
	# Exact coordinates of the 19.15 cm x 2.51 cm cassette throat on the blue VCR box atop the TV (tv.gd:415):
	# In this frame: +X is right across the slot, +Y is up, +Z points outward from the VCR face into the room.
	return _deck_root.global_transform if _deck_root != null and _deck_root.is_inside_tree() else tv.global_transform * _slot_local()


func slot_mouth_world() -> Vector3:
	return _slot_frame() * Vector3(0.0, 0.0, 0.045)


func _build_vcr_slot_and_buttons() -> void:
	_deck_root = Node3D.new()
	_deck_root.name = "vcr deck assembly"
	_deck_root.transform = _slot_local()
	tv.add_child(_deck_root)

	# Smoked charcoal hinged VHS dust flap set just behind the upper Readout plane so nothing flickers:
	_flap_pivot = Node3D.new()
	_flap_pivot.name = "vcr slot flap pivot"
	_flap_pivot.position = Vector3(0.0, 0.0122, -0.0012)
	_deck_root.add_child(_flap_pivot)

	var flap_mi := MeshInstance3D.new()
	flap_mi.name = "vcr slot flap"
	var fm := BoxMesh.new()
	fm.size = Vector3(0.189, 0.024, 0.0025)
	flap_mi.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("#1A2028")
	fmat.roughness = 0.65
	fmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	flap_mi.material_override = fmat
	flap_mi.position = Vector3(0.0, -0.012, 0.0)
	_flap_pivot.add_child(flap_mi)

	# Sleek molded silver-trim throat lip below the cassette opening:
	var lip_mi := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.194, 0.003, 0.007)
	lip_mi.mesh = lm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color("#343D4B")
	smat.roughness = 0.8
	smat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	lip_mi.material_override = smat
	lip_mi.position = Vector3(0.0, -0.0138, 0.002)
	_deck_root.add_child(lip_mi)
	if Settings.pc_detail:
		var drawn: GDScript = load(DRAWN)
		drawn.slot(lip_mi)
		drawn.flap(flap_mi)
		drawn.throat(_deck_root)
		app.house.finished_loading.connect(func() -> void: load(DRAWN).open_mouth(tv, _deck_root), CONNECT_ONE_SHOT)
		if tv_b != null:
			drawn.counter(tv_b.lines[1], _deck_root.transform)
			drawn.lay_on(tv_b.lines[0], _flap_pivot)

	# Four tactile 3D transport keys mounted along the top-front brow of the VCR box (above the cassette slot):
	var specs := [
		["moving vcr button rew",   -0.066, Color("#495261"), "<<"],
		["moving vcr button play",  -0.022, Color("#3A7D5C"), ">"],
		["moving vcr button ff",     0.022, Color("#495261"), ">>"],
		["moving vcr button eject",  0.068, Color("#C84B31"), "EJ"],
	]
	var made_btns: Array[PushButton] = []
	for item: Array in specs:
		var cap := MeshInstance3D.new()
		cap.name = item[0]
		var bm := BoxMesh.new()
		bm.size = Vector3(0.036, 0.014, 0.009)
		cap.mesh = bm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = item[2]
		bmat.roughness = 0.7
		bmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		cap.material_override = bmat
		# The box's face is 9.9 mm in front of the slot's frame: each key's back is 1 mm into it. At 0.0195
		# they stood 5 mm proud of it and seemed to float.
		cap.position = Vector3(float(item[1]), 0.0245, 0.0134)
		_deck_root.add_child(cap)
		if Settings.pc_detail:
			load(DRAWN).key(cap, item[2], item[3])
		else:
			var lbl := Label3D.new()
			lbl.text = String(item[3])
			lbl.font_size = 42
			lbl.pixel_size = 0.00018
			lbl.modulate = Color("#F5F3EB")
			lbl.outline_size = 0
			lbl.shaded = true
			lbl.position = Vector3(0.0, 0.0, 0.0049)
			cap.add_child(lbl)
		app.house.outline(cap)

		var pb := PushButton.new()
		cap.add_child(pb)
		pb.build(Vector3(0.0, 0.0, -1.0), 0.005)
		made_btns.append(pb)

	btn_rew = made_btns[0]
	btn_play = made_btns[1]
	btn_ff = made_btns[2]
	btn_eject = made_btns[3]

	btn_rew.pressed.connect(func(hand: XRController3D): _on_transport_pressed("rew", hand))
	btn_rew.let_up.connect(func():
		if _shuttle_dir < 0:
			_stop_shuttle())
	btn_play.pressed.connect(func(hand: XRController3D): _on_transport_pressed("play", hand))
	btn_ff.pressed.connect(func(hand: XRController3D): _on_transport_pressed("ff", hand))
	btn_ff.let_up.connect(func():
		if _shuttle_dir > 0:
			_stop_shuttle())
	btn_eject.pressed.connect(func(hand: XRController3D): _on_transport_pressed("eject", hand))


func _build_walnut_tower_and_tapes() -> void:
	var tv_room := get_meta("room", null) as Node3D
	var stand_world := (tv_room.to_global(Vector3(0.17, 0.0, -3.10)) if tv_room != null
			else tv.global_position + Vector3(-0.15, 0.0, -0.80))

	_tower_root = Node3D.new()
	_tower_root.name = "vhs walnut tower"
	add_child(_tower_root)
	# Stand against the west wall, open side facing east (+X) into the TV room:
	_tower_root.global_transform = Transform3D(Basis.IDENTITY, stand_world)

	var walnut_mat := StandardMaterial3D.new()
	walnut_mat.albedo_color = Color("#6B3E23")
	walnut_mat.roughness = 0.88
	walnut_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	var dark_trim := StandardMaterial3D.new()
	dark_trim.albedo_color = Color("#3D2213")
	dark_trim.roughness = 0.92
	dark_trim.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	# Tower dimensions: 0.145 m deep (X), 0.48 m tall (Y), 0.224 m wide (Z), 10 horizontal slots!
	var depth_x := 0.145
	var width_z := 0.224
	var wall_t := 0.014
	var base_h := 0.036
	var slot_pitch := 0.041
	var total_h := base_h + 10.0 * slot_pitch + wall_t

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Left & right vertical walnut side panels:
	var side_bm := BoxMesh.new()
	side_bm.size = Vector3(depth_x, total_h, wall_t)
	for sz: float in [-width_z * 0.5 + wall_t * 0.5, width_z * 0.5 - wall_t * 0.5]:
		st.append_from(side_bm, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, total_h * 0.5, sz)))
	# Plinth base + top cap:
	var base_bm := BoxMesh.new()
	base_bm.size = Vector3(depth_x, base_h, width_z - wall_t * 2.0)
	st.append_from(base_bm, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, base_h * 0.5, 0.0)))
	var top_bm := BoxMesh.new()
	top_bm.size = Vector3(depth_x + 0.008, wall_t, width_z + 0.008)
	st.append_from(top_bm, 0, Transform3D(Basis.IDENTITY, Vector3(0.004, total_h - wall_t * 0.5, 0.0)))
	# Back panel:
	var back_bm := BoxMesh.new()
	back_bm.size = Vector3(0.010, total_h - base_h, width_z - wall_t * 2.0)
	st.append_from(back_bm, 0, Transform3D(Basis.IDENTITY, Vector3(-depth_x * 0.5 + 0.005, base_h + (total_h - base_h) * 0.5, 0.0)))

	var cabinet_mi := MeshInstance3D.new()
	cabinet_mi.name = "vhs tower cabinet"
	cabinet_mi.mesh = st.commit()
	cabinet_mi.material_override = walnut_mat
	_tower_root.add_child(cabinet_mi)

	# Thin divider shelves between the 10 Season slots + brass header badge:
	var div_st := SurfaceTool.new()
	div_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var div_bm := BoxMesh.new()
	div_bm.size = Vector3(depth_x - 0.016, 0.0035, width_z - wall_t * 2.0)
	for i in range(1, 10):
		var sy := base_h + float(i) * slot_pitch
		div_st.append_from(div_bm, 0, Transform3D(Basis.IDENTITY, Vector3(-0.004, sy, 0.0)))
	var divs_mi := MeshInstance3D.new()
	divs_mi.name = "vhs tower dividers"
	divs_mi.mesh = div_st.commit()
	divs_mi.material_override = dark_trim
	_tower_root.add_child(divs_mi)
	if Settings.pc_detail:
		load(DRAWN).tower(cabinet_mi, divs_mi)
	app.house.outline(cabinet_mi)

	# Populate Seasons 1–10 (Season 1 at top slot, Season 10 at bottom slot), spines facing east (+X) toward player:
	for idx in 10:
		var season_num := idx + 1
		var slot_idx_from_bottom := 9 - idx
		var slot_y := base_h + (float(slot_idx_from_bottom) + 0.5) * slot_pitch
		# Orient cassette in cubby so its 18.8 cm spine (+Z) faces east (+X) toward the player:
		var cubby_basis := Basis(Vector3.UP, PI * 0.5)
		var home_xf := _tower_root.global_transform * Transform3D(cubby_basis, Vector3(0.018, slot_y, 0.0))
		tapes.append(_make_vhs_cassette(season_num, SHELL_COLOURS[idx], home_xf))


func _make_vhs_cassette(season_num: int, shell_col: Color, home_xf: Transform3D) -> Dictionary:
	var body := RigidBody3D.new()
	body.name = "Loose vhs season %d" % season_num
	var shape := CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = TAPE_SIZE
	shape.shape = bshape
	shape.disabled = true   # zero Jolt broadphase cost while racked in its cubby; enabled on grab!
	body.add_child(shape)
	var box := AABB(-TAPE_SIZE * 0.5, TAPE_SIZE)
	Matter.apply(body, box, {"material": "plastic", "mass": 0.19})
	if tv != null and tv.has_meta("carried"):
		var tv_c := tv.get_meta("carried") as Carried
		if tv_c != null and tv_c.body != null:
			body.add_collision_exception_with(tv_c.body)
	add_child(body)
	body.global_transform = home_xf

	var visual := Node3D.new()
	visual.name = "vhs_visual_s%02d" % season_num
	body.add_child(visual)

	# 1. Merge cassette shell + guard flap + top window into 1 vertex-coloured ArrayMesh (1 draw + 1 Ink):
	var shell_st := SurfaceTool.new()
	shell_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shell_bm := BoxMesh.new()
	shell_bm.size = TAPE_SIZE
	_append_tinted_box(shell_st, shell_bm, Transform3D.IDENTITY, shell_col)
	var gm := BoxMesh.new()
	gm.size = Vector3(TAPE_SIZE.x * 0.98, TAPE_SIZE.y * 0.88, 0.008)
	_append_tinted_box(shell_st, gm, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -TAPE_SIZE.z * 0.5 + 0.002)), shell_col.darkened(0.28))
	var wm := BoxMesh.new()
	wm.size = Vector3(0.118, 0.0012, 0.044)
	_append_tinted_box(shell_st, wm, Transform3D(Basis.IDENTITY, Vector3(0.0, TAPE_SIZE.y * 0.5 + 0.0004, -0.004)), Color("#17181E"))
	var shell_mi := MeshInstance3D.new()
	shell_mi.mesh = shell_st.commit()
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color.WHITE
	smat.vertex_color_use_as_albedo = true
	smat.vertex_color_is_srgb = true
	smat.roughness = 0.65
	smat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	shell_mi.material_override = smat
	if Settings.pc_detail:
		load(DRAWN).shell(shell_mi, shell_col)
	visual.add_child(shell_mi)
	app.house.outline(shell_mi)

	# 2. Dual magnetic tape reels on top (+Y face):
	var reel_mat := StandardMaterial3D.new()
	reel_mat.albedo_color = Color("#EAE6DC")
	reel_mat.roughness = 0.6
	reel_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var reel_cyl := CylinderMesh.new()
	reel_cyl.top_radius = 0.017
	reel_cyl.bottom_radius = 0.017
	reel_cyl.height = 0.0018
	reel_cyl.radial_segments = 10
	var reels: Array[MeshInstance3D] = []
	for rx: float in [-0.036, 0.036]:
		var rmi := MeshInstance3D.new()
		rmi.set_meta("no_ink", true)
		rmi.mesh = reel_cyl
		rmi.material_override = reel_mat
		rmi.position = Vector3(rx, TAPE_SIZE.y * 0.5 + 0.0009, -0.004)
		visual.add_child(rmi)
		reels.append(rmi)

	# 3. Custom user VHS box-art texture OR retro 1990s T-120 ruled sticker label:
	var user_cover := _load_user_vhs_cover(season_num)
	var face_mat := StandardMaterial3D.new()
	face_mat.roughness = .8
	face_mat.albedo_texture = user_cover if user_cover != null else _blank_label_tex

	# Top face sticker / slipcase art panel:
	var top_label := MeshInstance3D.new()
	top_label.set_meta("no_ink", true)
	var tqm := QuadMesh.new()
	tqm.size = Vector2(0.158, 0.088) if user_cover != null else Vector2(0.108, 0.034)
	top_label.mesh = tqm
	top_label.material_override = face_mat
	top_label.rotation.x = -PI * 0.5
	top_label.position = Vector3(0.0, TAPE_SIZE.y * 0.5 + (0.0016 if user_cover != null else 0.0011), 0.0 if user_cover != null else 0.028)
	visual.add_child(top_label)

	# Spine label along +Z (faces outward toward the player while racked in the walnut tower!):
	var spine_label := MeshInstance3D.new()
	spine_label.set_meta("no_ink", true)
	var sqm := QuadMesh.new()
	sqm.size = Vector2(0.156, 0.019)
	spine_label.mesh = sqm
	var spine_mat := StandardMaterial3D.new()
	spine_mat.roughness = .8
	spine_mat.albedo_texture = _blank_label_tex
	spine_label.material_override = spine_mat
	spine_label.position = Vector3(0.0, 0.0, TAPE_SIZE.z * 0.5 + 0.0006)
	visual.add_child(spine_label)

	var spine_text := Label3D.new()
	spine_text.text = "SEASON %d" % season_num
	spine_text.font_size = 52
	spine_text.pixel_size = 0.00024
	spine_text.modulate = Color("#1B1924")
	spine_text.outline_size = 0
	spine_text.shaded = true
	spine_text.position = Vector3(0.0, -0.001, TAPE_SIZE.z * 0.5 + 0.0011)
	visual.add_child(spine_text)

	if user_cover == null:
		var top_text := Label3D.new()
		top_text.text = "SIMPSONS  S%02d" % season_num
		top_text.font_size = 46
		top_text.pixel_size = 0.00022
		top_text.modulate = Color("#1B1924")
		top_text.outline_size = 0
		top_text.shaded = true
		top_text.rotation.x = -PI * 0.5
		top_text.position = Vector3(0.0, TAPE_SIZE.y * 0.5 + 0.0016, 0.028)
		visual.add_child(top_text)
	if Settings.pc_detail:
		load(DRAWN).tape(visual, reels, spine_label, top_label, user_cover != null)

	var carried := Carried.new()
	carried.box = box
	carried.kind = Matter.KINDS.plastic
	carried.has_place = true
	carried.priority = 2
	carried.within = 0.036
	if Settings.pc_detail:
		# The transport holds the tape even if its rollers stall halfway in.
		carried.allowed = func(_hand): return body != _anim_tape.get("body") and body != loaded_tape.get("body")
	body.add_child(carried)

	var entry := {
		"season": season_num,
		"body": body,
		"shape": shape,
		"carried": carried,
		"visual": visual,
		"reel_l": reels[0],
		"reel_r": reels[1],
		"home_xf": home_xf,
	}
	carried.taken.connect(func(hand: XRController3D): _on_tape_taken(entry, hand))
	carried.put_back.connect(func(): shape.set_deferred("disabled", true))
	return entry


func _load_user_vhs_cover(season_num: int) -> Texture2D:
	var dir := Media.folder("vhs")
	var candidates := [
		"S%02d.png" % season_num, "S%02d.jpg" % season_num, "S%02d.jpeg" % season_num,
		"s%02d.png" % season_num, "s%02d.jpg" % season_num,
		"season_%d.png" % season_num, "season_%d.jpg" % season_num,
		"Season %d.png" % season_num, "Season %d.jpg" % season_num,
	]
	for fname: String in candidates:
		var tex := Media.picture(dir + "/" + fname)
		if tex != null:
			return tex
	return null


static func _make_retro_vhs_label_texture() -> ImageTexture:
	# Classic 1990s blank T-120 VHS cream sticker with 4 nostalgic sunset colour bands & ruled pen lines:
	var w := 128
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var cream := Color("#F7F2E2")
	var rule := Color("#C9C2AE")
	img.fill(cream)
	var bands := [Color("#D93829"), Color("#E87A24"), Color("#F2BD29"), Color("#6C3B9E")]
	for b in bands.size():
		var y0 := 3 + b * 3
		for y in range(y0, y0 + 3):
			for x in range(4, w - 4):
				img.set_pixel(x, y, bands[b])
	for ry in [30, 44, 56]:
		for x in range(6, w - 6):
			img.set_pixel(x, ry, rule)
	return ImageTexture.create_from_image(img)


func _on_tape_taken(entry: Dictionary, _hand: XRController3D) -> void:
	# Carried keeps the point that was actually grabbed, including the exposed end of
	# an ejected tape. Changing its grip here used to jump the cassette through the hand.
	if entry.has("shape") and entry.shape != null:
		(entry.shape as CollisionShape3D).set_deferred("disabled", false)
	var c: Carried = entry.carried
	c.priority = 2
	c.within = 0.036
	var was_perched: bool = not perched_tape.is_empty() and int(perched_tape.get("season", -1)) == int(entry.season)
	if was_perched:
		_ejected_must_clear = entry
		perched_tape = {}
		state = "empty"
		Sounds.play("knob_click", slot_mouth_world(), -4.0, 1.15)


func insert_tape(entry: Dictionary) -> void:
	if not _powered or state != "empty" or entry.is_empty():
		return
	if not _ejected_must_clear.is_empty() and int(_ejected_must_clear.get("season", -1)) == int(entry.get("season", -2)):
		_ejected_must_clear = {}
	var c: Carried = entry.carried
	c.priority = 2
	c.within = 0.036
	var hand: XRController3D = c.holder
	if hand != null and app != null and app.grabber != null:
		app.grabber.release(hand)
		Haptics.play(hand, [
			[145.0, 0.55, 0.045],
			[180.0, 0.35, 0.080],
		])
	var body: RigidBody3D = entry.body
	body.freeze = true
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	if entry.has("shape") and entry.shape != null:
		(entry.shape as CollisionShape3D).set_deferred("disabled", true)

	_anim_tape = entry
	_anim_from = _slot_frame().affine_inverse() * body.global_transform
	_anim_t = 0.0
	state = "loading_pull"
	_autoplay = true
	_run_motor(true)


func eject() -> void:
	if not _powered:
		return
	if state in ["loading_pull", "loading_drop"] and not _anim_tape.is_empty():
		_stop_shuttle()
		_ejected_must_clear = _anim_tape
		var body_mid: RigidBody3D = _anim_tape.body
		body_mid.visible = true
		body_mid.freeze = true
		_anim_t = 0.0
		state = "ejecting_push"
		_run_motor(false)
		return
	if state != "loaded" or loaded_tape.is_empty():
		# Nothing in to spit out: the carriage still cycles, so it clunks and the flap kicks open and falls
		# shut. A quiet click alone read as a broken key. Mid-eject or perched the flap is already open: only the clunk.
		if state == "empty":
			_dry_eject_t = DRY_EJECT_TIME
		var clunk := "vcr_latch" if Sounds.stream("vcr_latch") != null else "knob_chunk"
		Sounds.play(clunk, slot_mouth_world(), -4.0, 1.12)
		return
	_stop_shuttle()
	_anim_tape = loaded_tape
	_ejected_must_clear = _anim_tape
	loaded_tape = {}
	var body: RigidBody3D = _anim_tape.body
	body.visible = true
	body.freeze = true
	if _anim_tape.has("shape") and _anim_tape.shape != null:
		(_anim_tape.shape as CollisionShape3D).set_deferred("disabled", true)
	_anim_t = 0.0
	state = "ejecting_lift"
	if tv_b != null and tv_b.on and tv_b.video != null:
		tv_b.cancel_tune()
		tv_b.video.paused = true
		if tv_b.picture != null:
			tv_b.picture.set_shader_parameter("mode", 3)   # snowy blue/static VCR screen on eject
		tv_b._say("VCR EJECT", "")
	_run_motor(false)


func _finish_tape_load(entry: Dictionary) -> void:
	loaded_tape = entry
	_anim_tape = {}
	state = "loaded"
	var body: RigidBody3D = entry.body
	body.visible = false
	body.freeze = true
	var latch_sfx := "vcr_latch" if Sounds.stream("vcr_latch") != null else "knob_chunk"
	Sounds.play(latch_sfx, slot_mouth_world(), -1.5, 0.86)
	if _autoplay:
		_tune_tv_to_loaded_season(int(entry.season))


func _tune_tv_to_loaded_season(wanted_season: int) -> void:
	if tv_b == null:
		return
	if not tv_b.plugged:
		return
	if not tv_b.on:
		tv_b._power()
	if tv_b.seasons.has(wanted_season) and not tv_b.seasons[wanted_season].is_empty():
		tv_b.season = wanted_season
		tv_b.episode = 0
		tv_b._tune()
	elif not tv_b.seasons.is_empty():
		var keys: Array = tv_b.seasons.keys()
		keys.sort()
		tv_b.season = keys[0]
		tv_b.episode = 0
		tv_b._tune()
		tv_b._say("VHS SEASON %d" % wanted_season, "TAPE READY")
	else:
		tv_b._say("VHS SEASON %d" % wanted_season, "NO EPISODES")


func _on_transport_pressed(which: String, hand: XRController3D = null) -> void:
	Sounds.play("knob_click", slot_mouth_world(), -3.0, 1.08)
	if hand != null:
		Haptics.tap(hand, 0.45)
	if not _powered:
		return
	match which:
		"eject":
			eject()
		"play":
			_stop_shuttle()
			if tv_b == null or not tv_b.plugged:
				return
			if not tv_b.on:
				tv_b._power()
				if not loaded_tape.is_empty():
					_tune_tv_to_loaded_season(int(loaded_tape.season))
			elif tv_b.video != null:
				tv_b.video.paused = not tv_b.video.paused
				if not tv_b.video.paused:
					tv_b.feed.wake()   # its speaker rests while the tape is paused
				if not tv_b.video.paused and tv_b.picture != null:
					tv_b.picture.set_shader_parameter("mode", 1)
		"rew":
			_scrub_step(-SCRUB_TAP_SEC)
			_shuttle_dir = -1
			_shuttle_hold_t = 0.0
		"ff":
			_scrub_step(SCRUB_TAP_SEC)
			_shuttle_dir = 1
			_shuttle_hold_t = 0.0


func _stop_shuttle() -> void:
	if _shuttle_dir != 0 and tv_b != null and tv_b.picture != null:
		tv_b.picture.set_shader_parameter("detune", tv_b.detune)
	_shuttle_dir = 0
	_shuttle_hold_t = 0.0


func _scrub_step(delta_sec: float) -> void:
	if tv_b == null or not tv_b.on or tv_b.video == null or tv_b.video.stream == null:
		return
	var cur := float(tv_b.video.stream_position)
	var total := float(tv_b.video.get_stream_length())
	var next_pos := maxf(0.0, cur + delta_sec)
	if total > 1.0:
		next_pos = minf(next_pos, maxf(0.0, total - 0.5))
	tv_b.video.stream_position = next_pos
	_update_vcr_counter(true)


func _format_clock(sec: float) -> String:
	var s := maxi(0, int(sec))
	var mins := s / 60
	var rem := s % 60
	return "%02d:%02d" % [mins, rem]


func _update_vcr_counter(force := false) -> void:
	if loaded_tape.is_empty() or tv_b == null or not tv_b.on or tv_b.lines.size() < 2:
		return
	if not force and tv_b.static_left > 0.0:
		return
	var s_num := int(loaded_tape.season)
	var ep_num := int(tv_b.episode) + 1
	var pos_s := float(tv_b.video.stream_position) if tv_b.video != null else 0.0
	var prefix := "REW " if _shuttle_dir < 0 else ("FF  " if _shuttle_dir > 0 else ("PAUSE " if (tv_b.video != null and tv_b.video.paused) else ""))
	tv_b.lines[0].text = "VHS SEASON %d" % s_num
	tv_b.lines[1].text = "%sE%02d %s" % [prefix, ep_num, _format_clock(pos_s)]


func _check_slot_insertion(restoring := false) -> void:
	var sf := _slot_frame()
	var sf_inv := sf.affine_inverse()
	if not _ejected_must_clear.is_empty():
		var ej_body := _ejected_must_clear.get("body", null) as RigidBody3D
		if ej_body == null or not is_instance_valid(ej_body):
			_ejected_must_clear = {}
		else:
			var en := sf_inv * (ej_body.global_position - ej_body.global_basis.z * (TAPE_SIZE.z * 0.45))
			var at_tower := ej_body.freeze and ej_body.global_position.distance_to((_ejected_must_clear.home_xf as Transform3D).origin) < 0.025
			if at_tower or en.z > EJECT_CLEAR_Z or absf(en.x) > 0.14 or absf(en.y) > 0.085:
				_ejected_must_clear = {}
	if not _powered or state != "empty":
		return
	for entry: Dictionary in tapes:
		var c: Carried = entry.carried
		if c.broken:
			continue
		if not _ejected_must_clear.is_empty() and int(_ejected_must_clear.get("season", -1)) == int(entry.season):
			continue
		var body: RigidBody3D = entry.body
		var center_loc := sf_inv * body.global_position
		var loose := c.holder != null or not body.freeze
		if not loose and center_loc.length() >= 0.09:   # racked in the tower, where nine tapes always are: nothing more to ask
			continue
		# Require the front guard edge (-Z) aimed straight into the throat with tight horizontal/vertical/rotational alignment:
		var z_dot := sf.basis.z.dot(body.global_basis.z)
		var y_dot := sf.basis.y.dot(body.global_basis.y)
		if z_dot < 0.88 or y_dot < 0.85:
			continue
		var nose := sf_inv * (body.global_position - body.global_basis.z * (TAPE_SIZE.z * 0.45))
		if absf(nose.x) <= 0.034 and absf(nose.y) <= 0.024 and nose.z >= -0.015 and nose.z <= 0.058:
			if restoring:
				_ejected_must_clear = entry   # pull clear and offer it again, just like a returned tape
			else:
				insert_tape(entry)
			return


static func _append_tinted_box(st: SurfaceTool, bm: BoxMesh, xf: Transform3D, col: Color) -> void:
	var arr := bm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for ii in idx:
		st.set_color(col)
		st.set_normal(xf.basis * norms[ii])
		st.add_vertex(xf * verts[ii])


func _process(dt: float) -> void:
	if _powered:
		_check_slot_insertion()
	elif not _anim_tape.is_empty():
		# A stalled tape still travels with a TV lifted by hand.
		var stalled: RigidBody3D = _anim_tape.body
		var pose := _slot_frame() * _stalled_at
		if not stalled.global_transform.is_equal_approx(pose):
			stalled.global_transform = pose
		return
	elif state == "loaded" or (state == "empty" and _flap_angle == 0.0):
		return

	# Smoothly animate the smoked plastic dust flap:
	var wanted_flap := 0.0
	if state in ["loading_pull", "ejecting_push", "perched"]:
		wanted_flap = deg_to_rad(-76.0)
	elif state in ["loading_drop", "ejecting_lift"]:
		wanted_flap = deg_to_rad(-42.0)
	elif _dry_eject_t > 0.0:   # EJECT pressed with nothing in (eject())
		_dry_eject_t -= dt
		wanted_flap = deg_to_rad(-34.0)
	if _flap_angle != wanted_flap:   # moved only while it swings: at rest it is left alone
		_flap_angle = lerpf(_flap_angle, wanted_flap, clampf(16.0 * dt, 0.0, 1.0))
		if absf(_flap_angle - wanted_flap) < 0.0005:   # a thirtieth of a degree: there
			_flap_angle = wanted_flap
		if _flap_pivot != null:
			_flap_pivot.rotation.x = _flap_angle

	var sf := _slot_frame()
	match state:
		"loading_pull":
			_anim_t += dt
			var u := clampf(_anim_t / PULL_IN_TIME, 0.0, 1.0)
			var smooth_u := u * u * (3.0 - 2.0 * u)
			var target_loc := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, lerpf(0.068, -0.036, smooth_u)))
			var blended_basis := _anim_from.basis.orthonormalized().slerp(Basis.IDENTITY, minf(smooth_u * 1.35, 1.0))
			var blended_pos := _anim_from.origin.lerp(target_loc.origin, smooth_u)
			(_anim_tape.body as RigidBody3D).global_transform = sf * Transform3D(blended_basis, blended_pos)
			_spin_reels(_anim_tape, dt * 8.0)
			if u >= 1.0:
				_anim_t = 0.0
				state = "loading_drop"
		"loading_drop":
			_anim_t += dt
			var u := clampf(_anim_t / DROP_DOWN_TIME, 0.0, 1.0)
			var pos := Vector3(0.0, lerpf(0.0, -0.014, u), -0.036)
			(_anim_tape.body as RigidBody3D).global_transform = sf * Transform3D(Basis.IDENTITY, pos)
			if u >= 1.0:
				_finish_tape_load(_anim_tape)
		"ejecting_lift":
			_anim_t += dt
			var u := clampf(_anim_t / EJECT_LIFT_TIME, 0.0, 1.0)
			var pos := Vector3(0.0, lerpf(-0.014, 0.0, u), -0.036)
			(_anim_tape.body as RigidBody3D).global_transform = sf * Transform3D(Basis.IDENTITY, pos)
			if u >= 1.0:
				_anim_t = 0.0
				state = "ejecting_push"
				var latch_sfx := "vcr_latch" if Sounds.stream("vcr_latch") != null else "knob_chunk"
				Sounds.play(latch_sfx, slot_mouth_world(), -2.5, 1.05)
		"ejecting_push":
			_anim_t += dt
			var u := clampf(_anim_t / EJECT_OUT_TIME, 0.0, 1.0)
			var ease_out := 1.0 - pow(1.0 - u, 2.4)
			var pos := Vector3(0.0, 0.0, lerpf(-0.036, PERCH_Z, ease_out))
			(_anim_tape.body as RigidBody3D).global_transform = sf * Transform3D(Basis.IDENTITY, pos)
			_spin_reels(_anim_tape, -dt * 7.0)
			if u >= 1.0:
				perched_tape = _anim_tape
				var pc: Carried = perched_tape.carried
				pc.priority = 4
				pc.within = 0.056
				_anim_tape = {}
				state = "perched"
		"perched":
			if not perched_tape.is_empty():
				var c: Carried = perched_tape.carried
				if c.holder != null:
					_ejected_must_clear = perched_tape
					c.priority = 2
					c.within = 0.036
					perched_tape = {}
					state = "empty"
				else:
					(perched_tape.body as RigidBody3D).global_transform = sf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, PERCH_Z))

	# Continuous high-speed shuttle REW / FF while button stays held down:
	if _shuttle_dir != 0:
		var still_down: bool = (btn_rew != null and btn_rew.down) if _shuttle_dir < 0 else (btn_ff != null and btn_ff.down)
		if not still_down:
			_stop_shuttle()
		else:
			_shuttle_hold_t += dt
			if _shuttle_hold_t > 0.24:
				_scrub_step(float(_shuttle_dir) * SHUTTLE_RATE * dt)
				if tv_b != null and tv_b.picture != null:
					tv_b.picture.set_shader_parameter("detune", maxf(float(tv_b.detune), 0.36))

	# Live VFD tape counter readout update twice a second while a VHS tape is loaded:
	if state == "loaded" and not loaded_tape.is_empty():
		_counter_tick += dt
		if _counter_tick >= 0.45:
			_counter_tick = 0.0
			_update_vcr_counter(false)


static func _spin_reels(entry: Dictionary, radians: float) -> void:
	if entry.has("reel_l") and entry.reel_l != null:
		(entry.reel_l as Node3D).rotate_y(radians)
	if entry.has("reel_r") and entry.reel_r != null:
		(entry.reel_r as Node3D).rotate_y(radians)


func tidy() -> void:
	_stop_shuttle()
	if Settings.pc_detail:
		_stop_motor()
	loaded_tape = {}
	perched_tape = {}
	_ejected_must_clear = {}
	_anim_tape = {}
	state = "empty"
	_dry_eject_t = 0.0
	_flap_angle = 0.0
	if _flap_pivot != null:
		_flap_pivot.rotation.x = 0.0
	for entry: Dictionary in tapes:
		var body: RigidBody3D = entry.body
		var c: Carried = entry.carried
		c.priority = 2
		c.within = 0.036
		if c.holder != null and app != null and app.grabber != null:
			app.grabber.release(c.holder)
		if entry.has("shape") and entry.shape != null:
			(entry.shape as CollisionShape3D).disabled = true
		body.visible = true
		body.freeze = true
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		body.global_transform = entry.home_xf
