# The fridge: two doors that swing open (the fridge below and the freezer above), a lit hollow cabinet
# with solid shelves hands can reach onto, and cold drinks and cartons stocked inside.
#
# Parts it expects in the prop (split off in the room's spec.json):
#   "moving fridge door", "moving freezer door"   each door with its handle and whatever is stuck on it
#   "fridge front"                                 the game's solid wall behind the doors, which is hidden
#
# With your own episodes, somebody enjoys the cold (clips/kitchen/open-fridge, docs/audio-and-clips.md): open both
# doors wide by hand and leave them like that. Touch a door and they stop. One open door is for getting a drink, and
# says nothing.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const SixPack := preload("res://behaviours/six_pack.gd")
const WALL := 0.035                  # thickness of the cabinet around the liner
const LINER_LIT := Color(0.98, 0.96, 0.84)   # warm bulb glow when the fridge door opens
const LINER_OFF := Color(0.82, 0.89, 0.88)
const SHELF := Color(0.72, 0.86, 0.90)
const WIDE := deg_to_rad(45.0)       # both doors open further than this: you want the cold, not a bottle
const AFTER := 0.8                   # seconds from letting go of the door to the voice
const REST := 180.0                  # seconds of quiet after it
const BULB := 0.8                    # how bright the light in it is on the PC, in a kitchen with its lamps on

var app: Node
var fridge: Node3D
var bottles: Array[Bottle] = []
var pack: SixPack
var cartons: Array[Carried] = []
var _fridge_liner_mat: StandardMaterial3D
var _fridge_hinge: Hinge
var _freezer_hinge: Hinge
var _inside_fridge: Array[Node3D] = []
var _inside_freezer: Array[Node3D] = []
var _stock_items: Array[Carried] = []
var _freezer_stock: Carried
var _cabinet_box := AABB()
var _freezer_box := AABB()
var _cooler_box := AABB()
var _bulb_switch := false
var _bulb: OmniLight3D
var _drawn: GDScript   # its rounder look on the PC (lib/pc_shapes/coldstore.gd). Null on the Quest
var _frame_st: SurfaceTool
# The liner as it looks with the bulb on, never shown. While it lives, Godot keeps the lit liner's shader;
# with nothing else using that shader, it was thrown away at every shut and built again at every open.
var _lit_keeper: StandardMaterial3D
var voice: ShowVoice


func setup(prop: Node3D, main: Node) -> void:
	app = main
	fridge = prop
	if Settings.pc_detail:
		_drawn = load("res://lib/pc_shapes/coldstore.gd")
	assert(fridge.global_basis.is_equal_approx(Basis.IDENTITY), "fridge: must not be rotated for now (it faces west)")
	var front := fridge.find_child("fridge front", true, false) as Node3D
	if front:
		front.visible = false
	_open_hand_collision()
	var cabinet: AABB = fridge.global_transform * (fridge as MeshInstance3D).mesh.get_aabb()
	_cabinet_box = cabinet.grow(0.05)
	var face: AABB = front.global_transform * (front as MeshInstance3D).mesh.get_aabb()
	var openings := []
	var all_shelves := []
	for spec in [["moving fridge door", 2, true], ["moving freezer door", 1, false]]:
		var node := fridge.find_child(spec[0], true, false) as MeshInstance3D
		assert(node != null, "fridge: the prop has no part called \"%s\"" % spec[0])
		var box: AABB = node.global_transform * node.mesh.get_aabb()
		face = face.merge(box.grow(-0.004))
		var built := _inside(box, cabinet, spec[1], spec[2])
		var compartment := AABB(built[0], built[1] - built[0])
		if spec[2]:
			_cooler_box = compartment
		else:
			_freezer_box = compartment
		openings.append([built[0], built[1]])
		all_shelves.append(built[2])
		var hinge: Hinge = node.find_children("*", "Hinge", false, false)[0]
		_fit_door_liner(node, spec[2])
		# A door can be held a few degrees ajar without crossing the bulb switch.
		hinge.taken.connect(func(_hand): _sync_interior_visibility())
		hinge.opened.connect(func():
			Sounds.play("fridge_door_open", node.global_position, -5.0)
			_sync_interior_visibility())
		hinge.shut.connect(func():
			Sounds.play("fridge_door_close", node.global_position, -5.0)
			_sync_interior_visibility())
		if spec[2]:
			_fridge_hinge = hinge
			hinge.opened.connect(func(): _set_bulb(true))
			hinge.shut.connect(func(): _set_bulb(false))
		else:
			_freezer_hinge = hinge
		if FileAccess.file_exists(Media.QUEST_DIR + "fridge_open"):   # test hook, like the TV's autostart: both doors start open
			hinge.set_angle(deg_to_rad(80.0))
			if spec[2]:
				_set_bulb(true)
	face = face.grow(-0.002)   # just inside the cabinet's own sides: level with them, the two would flicker
	# The front face: bands across, under, between and over the openings, merged into one frame mesh.
	_frame_st = SurfaceTool.new()
	_frame_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x: float = openings[0][0].x
	var up := face.position.y
	for opening in openings + [[Vector3(0, face.end.y, 0)]]:
		_slab(Vector3(x, up, face.position.z), Vector3(x, opening[0].y, face.end.z))
		if opening.size() == 2:
			_slab(Vector3(x, opening[0].y, face.position.z), Vector3(x, opening[1].y, opening[0].z))
			_slab(Vector3(x, opening[0].y, opening[1].z), Vector3(x, opening[1].y, face.end.z))
			up = opening[1].y
	var frame_mi := MeshInstance3D.new()
	frame_mi.name = "fridge frame"
	frame_mi.set_meta("no_ink", true)
	frame_mi.mesh = _frame_st.commit()
	frame_mi.material_override = _paint(LINER_OFF)
	add_child(frame_mi)
	if _drawn:
		_drawn.front(frame_mi, x + 0.001, face, openings)
	# This is exterior trim too. The middle band fills the gap between the shut doors.
	_frame_st = null
	_stock_fridge(openings[0], all_shelves[0], openings[1], all_shelves[1])
	for item in _stock_items:
		if not item.allowed.is_valid():
			item.allowed = func(_hand): return item.looks.visible
	if _drawn:
		_bulb = OmniLight3D.new()
		_bulb.name = "Fridge bulb"
		_bulb.light_color = Color(1.0, 0.91, 0.73)
		_bulb.omni_range = 1.5
		_bulb.omni_attenuation = 0.6
		_bulb.light_specular = 0.4
		_bulb.shadow_enabled = true   # or it would shine through the floor of the freezer
		_bulb.shadow_blur = 1.8
		_bulb.shadow_bias = 0.06
		_bulb.shadow_normal_bias = 0.4
		_bulb.shadow_caster_mask &= ~app.house.view.camera_exclusions
		_bulb.visible = _bulb_switch and app.house.mains_on
		fridge.add_child(_bulb)
		_bulb.global_position = Vector3(_cooler_box.position.x + 0.02, _cooler_box.end.y - 0.09, _cooler_box.get_center().z)
		var lamp := MeshInstance3D.new()
		add_child(lamp)
		lamp.global_position = Vector3(_cooler_box.position.x + 0.08, _cooler_box.end.y, _cooler_box.get_center().z)
		_drawn.lamp(lamp, _bulb)
		_inside_fridge.append(lamp)
		app.house.mains_changed.connect(func(_powered: bool): _set_bulb(_bulb_switch))
		app.house.lit.connect(func(_room: Node3D, _on: bool): _set_bulb(_bulb_switch))
	_sync_interior_visibility()
	voice = ShowVoice.on(fridge, "kitchen/open-fridge", fridge.to_local(_cooler_box.get_center()))
	voice.pause = REST
	voice.player.process_mode = Node.PROCESS_MODE_ALWAYS   # walk away and it is said to its end
	for hinge: Hinge in [_fridge_hinge, _freezer_hinge]:
		hinge.taken.connect(func(_hand): voice.stop())
		hinge.shut.connect(voice.stop)
		hinge.released.connect(func(_hand):
			if absf(_fridge_hinge.angle()) > WIDE and absf(_freezer_hinge.angle()) > WIDE:
				voice.say(AFTER))
	if _fridge_liner_mat and not _drawn:
		_lit_keeper = _fridge_liner_mat.duplicate()
		_lit_keeper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lit_keeper.get_rid()   # builds its shader now


# A cup on the counter beside the freezer must stay warm. Allow a few mm at
# the shelf for the difference between a prop's drawn foot and its collider.
func cooling(foot: Vector3, rim: Vector3) -> float:
	if _freezer_box.grow(0.005).has_point(foot) and _freezer_box.has_point(rim):
		if absf(_freezer_hinge.angle()) > _freezer_hinge.shut_within:
			return -0.38
		return 1.0 if app.house.appliances_on else -0.12
	if _cooler_box.has_point(foot.lerp(rim, 0.5)):
		return -0.22 if app.house.appliances_on and absf(_fridge_hinge.angle()) <= _fridge_hinge.shut_within else -0.55
	return 0.0


# House gave `fridge` one solid closed box on HAND_WORLD because its raw game mesh is hollow. Replace that
# front-blocking box with the real cabinet walls and shelves in _inside(), so hands reach onto the shelves.
func _open_hand_collision() -> void:
	var solids: Node3D = app.house.get_node_or_null("Solids")
	if solids == null:
		return
	for b in solids.get_children():
		if b is StaticBody3D and (b.collision_layer & Layers.HAND_WORLD):
			var p: Node = b.get_meta("prop", null)
			if p != null and (p == fridge or fridge.is_ancestor_of(p)):
				b.collision_layer &= ~Layers.HAND_WORLD


func _add_wall_collider(low: Vector3, high: Vector3, surface := "plastic") -> void:
	var solids: Node3D = app.house.get_node_or_null("Solids")
	if solids == null:
		return
	var sb := StaticBody3D.new()
	sb.collision_layer = Layers.HAND_WORLD
	sb.set_meta("prop", fridge)
	sb.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = (high - low).max(Vector3.ONE * 0.008)
	cs.shape = box
	sb.add_child(cs)
	solids.add_child(sb)
	sb.global_position = (low + high) * 0.5


func _set_bulb(on: bool) -> void:
	_bulb_switch = on
	if _bulb:
		on = on and app.house.mains_on
		_bulb.visible = on
	var colour := LINER_LIT if on else LINER_OFF
	if _drawn:   # a real light shines here, so the liner keeps its shading. The house darkens it with the room
		var dark: Color = _fridge_liner_mat.albedo_color / _fridge_liner_mat.get_meta("lit", _fridge_liner_mat.albedo_color)
		_fridge_liner_mat.set_meta("lit", colour)
		_fridge_liner_mat.albedo_color = colour * dark
		Stuff.follow(_fridge_liner_mat, colour)
	elif _fridge_liner_mat:
		_fridge_liner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if on else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		_fridge_liner_mat.albedo_color = colour
	if app and app.house:
		app.house.set_glow(get_meta("room", null), "fridge", Color(0.18, 0.15, 0.08) if on else Color.BLACK)
	if _bulb:   # a dark room has dark paints. The bulb makes up for that, or it would be dim at night
		_bulb.light_energy = BULB * minf(colour.get_luminance() / maxf(_fridge_liner_mat.albedo_color.get_luminance(), 0.01), 3.0)


func _slab(low: Vector3, high: Vector3) -> void:
	var bm := BoxMesh.new()
	bm.size = high - low + Vector3(0.004, 0, 0)
	var pos := (low + high) / 2.0 + Vector3(0.003, 0, 0) - global_position   # clear of the backs of the doors, or the two flicker
	_frame_st.append_from(bm, 0, Transform3D(Basis.IDENTITY, pos))


func _fit_door_liner(door_node: MeshInstance3D, main_compartment: bool) -> void:
	# Moulded inner fridge/freezer door liner + perimeter magnetic rubber gasket on the +X inside face
	# (projects 10 mm inward, well clear of the 32 mm-recessed interior shelves).
	var inside := _inside_fridge if main_compartment else _inside_freezer
	var dbox := door_node.mesh.get_aabb()
	if _drawn:
		var lining := MeshInstance3D.new()
		lining.name = "door lining"
		door_node.add_child(lining)
		_drawn.door(lining, dbox.end.x, door_node.global_transform.affine_inverse() * (_cooler_box if main_compartment else _freezer_box), main_compartment)
		app.house.outline(lining)
		inside.append(lining)
		return
	var x_back := dbox.end.x
	var y0 := dbox.position.y + 0.024
	var y1 := dbox.end.y - 0.024
	var z0 := dbox.position.z + 0.028
	var z1 := dbox.end.z - 0.036
	if y1 - y0 < 0.12 or z1 - z0 < 0.16:
		return
	var gasket_mat := _paint(Color("#8E9C9A"))
	var liner_mat := _paint(Color("#E9F2F1"))
	var g_thick := 0.005
	var g_wide := 0.016
	for strip: Array in [
		[Vector3(g_thick, g_wide, z1 - z0), Vector3(x_back + g_thick * 0.5, y0 + g_wide * 0.5, (z0 + z1) * 0.5)],
		[Vector3(g_thick, g_wide, z1 - z0), Vector3(x_back + g_thick * 0.5, y1 - g_wide * 0.5, (z0 + z1) * 0.5)],
		[Vector3(g_thick, y1 - y0 - g_wide * 2.0, g_wide), Vector3(x_back + g_thick * 0.5, (y0 + y1) * 0.5, z0 + g_wide * 0.5)],
		[Vector3(g_thick, y1 - y0 - g_wide * 2.0, g_wide), Vector3(x_back + g_thick * 0.5, (y0 + y1) * 0.5, z1 - g_wide * 0.5)],
	]:
		var gm := MeshInstance3D.new()
		var gb := BoxMesh.new()
		gb.size = strip[0]
		gm.mesh = gb
		gm.material_override = gasket_mat
		gm.position = strip[1]
		door_node.add_child(gm)
		app.house.outline(gm)
		inside.append(gm)   # inside the cabinet while the doors are shut: hidden with the shelves
	var panel := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.008, y1 - y0 - g_wide * 2.4, z1 - z0 - g_wide * 2.4)
	panel.mesh = pb
	panel.material_override = liner_mat
	panel.position = Vector3(x_back + 0.004, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	door_node.add_child(panel)
	app.house.outline(panel)
	inside.append(panel)
	var bar_shares := [0.22, 0.58] if main_compartment else [0.28]
	for sh: float in bar_shares:
		var rail := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.014, 0.024, pb.size.z - 0.024)
		rail.mesh = rb
		rail.material_override = _paint(SHELF)
		rail.position = Vector3(x_back + 0.009, lerpf(y0 + g_wide, y1 - g_wide, sh), (z0 + z1) * 0.5)
		door_node.add_child(rail)
		app.house.outline(rail)
		inside.append(rail)


# The compartment behind a door: a pale box seen from inside, with solid shelves.
func _inside(door: AABB, cabinet: AABB, shelves: int, main_compartment: bool) -> Array:
	var inside := _inside_fridge if main_compartment else _inside_freezer
	var low := Vector3(door.end.x + 0.002, door.position.y + WALL, door.position.z + WALL + 0.02)
	var high := Vector3(cabinet.end.x - WALL, door.end.y - WALL, door.end.z - WALL)
	var liner := MeshInstance3D.new()
	liner.mesh = BoxMesh.new()
	liner.mesh.size = high - low
	liner.mesh.flip_faces = true   # you look at it from inside
	var mat := _paint(LINER_OFF)
	if main_compartment:
		_fridge_liner_mat = mat
	liner.material_override = mat
	add_child(liner)
	liner.global_position = (low + high) / 2.0
	if not _drawn:
		app.house.box_lines(liner, AABB(-liner.mesh.size / 2.0, liner.mesh.size))
	inside.append(liner)
	# Five solid walls (back, floor, ceiling, south side, north side), leaving the west doorway open.
	_add_wall_collider(Vector3(high.x, low.y, low.z), Vector3(high.x + WALL, high.y, high.z))
	_add_wall_collider(Vector3(low.x, low.y - WALL, low.z), Vector3(high.x, low.y, high.z))
	_add_wall_collider(Vector3(low.x, high.y, low.z), Vector3(high.x, high.y + WALL, high.z))
	_add_wall_collider(Vector3(low.x, low.y, low.z - WALL), Vector3(high.x, high.y, low.z))
	_add_wall_collider(Vector3(low.x, low.y, high.z), Vector3(high.x, high.y, high.z + WALL))
	var shelf_tops: Array[float] = [low.y]
	for i in shelves:
		# Give the middle bottle shelf generous headroom (0.33 and 0.73) so tall bottles and their crown caps sit well clear of the upper shelf.
		var share := (0.33 if i == 0 else 0.73) if (main_compartment and shelves == 2) else (i + 1.0) / (shelves + 1.0)
		var sy := lerpf(low.y, high.y, share)
		var shelf := MeshInstance3D.new()
		shelf.mesh = BoxMesh.new()
		# Set the shelf above the bottles back so the handle and both rows of
		# caps are in view when standing. Its glass and collider share the edge.
		var recess := 0.145 if main_compartment and i == 1 else 0.03
		var sz := Vector3(high.x - low.x - recess, 0.015, high.z - low.z)
		shelf.mesh.size = sz
		shelf.material_override = _paint(SHELF)
		add_child(shelf)
		shelf.global_position = Vector3((low.x + high.x + recess) * 0.5, sy, (low.z + high.z) / 2.0)
		if _drawn:
			_drawn.shelf(shelf, sz, main_compartment and i == 0)
		else:
			app.house.box_lines(shelf, AABB(-sz / 2.0, sz))
		app.house.outline(shelf)
		inside.append(shelf)
		_add_wall_collider(shelf.global_position - sz * 0.5, shelf.global_position + sz * 0.5, "glass")
		shelf_tops.append(sy + sz.y * 0.5)
	if _drawn:
		_drawn.lining(liner, high - low, shelf_tops.map(func(y: float) -> float: return y - (low.y + high.y) * 0.5), main_compartment)
		if main_compartment:   # the drawers hang behind the cartons, below the lowest shelf
			var drawers := Node3D.new()
			drawers.name = "crisper"
			add_child(drawers)
			var from := Vector3(low.x + 0.185, low.y + 0.012, low.z)
			var to := Vector3(high.x - 0.035, shelf_tops[1] - 0.026, high.z)
			drawers.global_position = (from + to) * 0.5
			_drawn.crisper(drawers, to - from)
			inside.append(drawers)
	return [low, high, shelf_tops]


func _stock_fridge(main_box: Array, main_shelves: Array, freezer_box: Array, freezer_shelves: Array) -> void:
	var room_scene: Node3D = get_meta("room") if has_meta("room") else fridge.get_parent()
	var solids: Node3D = app.house.get_node_or_null("Solids")
	if room_scene == null or solids == null:
		return
	var low: Vector3 = main_box[0]
	var high: Vector3 = main_box[1]
	var x_front := low.x + 0.103
	# Leave room for the gasket at the front and a hand above the handle.
	if main_shelves.size() >= 2:
		pack = SixPack.new()
		add_child(pack)
		var base := Vector3(low.x + 0.126, main_shelves[1], (low.z + high.z) * 0.5)
		bottles = pack.stock(app, room_scene, solids, base)
		_stock_items.append(pack.carried)
		for bottle in bottles:
			_stock_items.append(bottle.carried)

	# Bottom compartment floor: a milk carton and an orange juice carton.
	var floor_y: float = main_shelves[0]
	var milk := _make_carton(room_scene, solids, "milk carton", Vector3(x_front, floor_y + 0.095, lerpf(low.z, high.z, 0.32)),
			Vector3(0.075, 0.19, 0.075), Color("#F6F5EE"), Color("#4FA6DC"), "paper", 0.65)
	cartons.append(milk)
	_stock_items.append(milk)
	var oj := _make_carton(room_scene, solids, "orange juice", Vector3(x_front, floor_y + 0.095, lerpf(low.z, high.z, 0.68)),
			Vector3(0.075, 0.19, 0.075), Color("#F5EDE0"), Color("#F08A24"), "paper", 0.70)
	cartons.append(oj)
	_stock_items.append(oj)

	# Freezer shelf: a round strawberry ice-cream tub.
	if freezer_shelves.size() >= 2:
		var f_low: Vector3 = freezer_box[0]
		var f_high: Vector3 = freezer_box[1]
		var tub := _make_tub(room_scene, solids, "ice cream tub",
				Vector3(lerpf(f_low.x, f_high.x, 0.38), float(freezer_shelves[1]) + 0.056, lerpf(f_low.z, f_high.z, 0.5)),
				0.062, 0.11, Color("#E98FB0"), Color("#F4F1E6"))
		_freezer_stock = tub
		cartons.append(tub)
		_stock_items.append(tub)


func _make_carton(room_scene: Node3D, solids: Node3D, item_name: String, at: Vector3, sz: Vector3, base: Color, stripe_col: Color, mat_kind: String, kg: float) -> Carried:
	var mi := MeshInstance3D.new()
	mi.name = item_name
	var box := BoxMesh.new()
	box.size = sz
	mi.mesh = box
	mi.material_override = _paint(base)
	room_scene.add_child(mi)
	mi.global_position = at
	var band := MeshInstance3D.new()
	var band_box := BoxMesh.new()
	band_box.size = Vector3(sz.x + 0.002, sz.y * 0.38, sz.z + 0.002)
	band.mesh = band_box
	band.material_override = _paint(stripe_col)
	band.set_meta("extras", {"tag": "fixed"})
	mi.add_child(band)
	var spout := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(sz.x * 0.96, 0.036, sz.z * 0.96)
	spout.mesh = prism
	spout.material_override = _paint(stripe_col)
	spout.position = Vector3(0, sz.y * 0.5 + 0.018, 0)
	spout.set_meta("extras", {"tag": "fixed"})
	mi.add_child(spout)
	var info := {"tag": "grabbable", "kind": "prop", "material": mat_kind, "mass": kg}
	mi.set_meta("extras", info)
	var c := Carried.make(mi, solids, info)
	mi.set_meta("carried", c)
	if _drawn:   # after its solid shape was taken from the plain one
		_drawn.carton(mi, band, spout, sz, base, stripe_col, item_name == "orange juice")
	else:
		app.house.box_lines(mi, AABB(-sz * 0.5, sz))
	app.house.outline(mi)
	return c


func _make_tub(room_scene: Node3D, solids: Node3D, item_name: String, at: Vector3, radius: float, height: float, base: Color, lid_col: Color) -> Carried:
	var mi := MeshInstance3D.new()
	mi.name = item_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 0.86
	cyl.height = height
	cyl.radial_segments = 14
	cyl.rings = 0
	mi.mesh = cyl
	mi.material_override = _paint(base)
	room_scene.add_child(mi)
	mi.global_position = at
	var lid := MeshInstance3D.new()
	var lid_cyl := CylinderMesh.new()
	lid_cyl.top_radius = radius * 1.04
	lid_cyl.bottom_radius = radius * 1.04
	lid_cyl.height = 0.014
	lid_cyl.radial_segments = 14
	lid_cyl.rings = 0
	lid.mesh = lid_cyl
	lid.material_override = _paint(lid_col)
	lid.position = Vector3(0, height * 0.5 + 0.004, 0)
	lid.set_meta("extras", {"tag": "fixed"})
	mi.add_child(lid)
	var info := {"tag": "grabbable", "kind": "prop", "material": "plastic", "mass": 0.45}
	mi.set_meta("extras", info)
	var c := Carried.make(mi, solids, info)
	mi.set_meta("carried", c)
	if _drawn:
		_drawn.tub(mi, lid, radius, height, base, lid_col)
	app.house.outline(mi)
	return c


# Hide only what the shut door covers. A loose bottle in someone's hand or on
# the counter stays visible even when the door closes behind it.
func _sync_interior_visibility() -> void:
	var lower := not _fridge_hinge.body.freeze
	var upper := not _freezer_hinge.body.freeze
	for part in _inside_fridge:
		part.visible = lower
	for part in _inside_freezer:
		part.visible = upper
	for item in _stock_items:
		if item.broken:
			continue
		var open := upper if item == _freezer_stock else lower
		# A rider is frozen even as it moves. Use the carrier for the whole pack.
		var support: Carried = item.seat if item.seat is Carried else item
		# A bottle brushing the lip wakes the pack. It can settle back on
		# the shelf asleep without ever being frozen again.
		item.looks.visible = open or not support.lies_still() or not _cabinet_box.encloses(support.body.global_transform * support.box)


# No cold without power.
func supply_changed(powered: bool) -> void:
	voice.powered = powered


func tidy() -> void:
	voice.tidy()
	if pack:
		pack.tidy()
	_set_bulb(_fridge_hinge.angle() > 0.03)
	_sync_interior_visibility()


func _paint(colour: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 1.0
	mat.albedo_color = colour
	return mat
