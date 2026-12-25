# The house: every room built by tools/build.py (godot/generated/<room>/), with its collision, its ink
# outlines and the behaviours of its props.
#
# Rooms are built at real size (1 unit = 1 metre) and already in their place in the house. Every object
# carries glTF extras written by tools/blender/build_room.py: kind, tag, solid and behaviour.
class_name House
extends Node3D

const RoomOccluder := preload("res://lib/room_occluder.gd")
const GENERATED := "res://generated/"
const LIGHTS_OFF := Color(0.42, 0.45, 0.6)   # what a room's colours are multiplied by with its lights off by day
const YARD_LAMP := 0.6   # how much darker a yard is with its lamp off, times how dark the sky makes it (none by day, a third at night)
const YARD_SURFACE := 1 << 16   # keep clear of the cinema screen and the hidden room layer
const TIME_PALETTES := {
	"day":      {"lit": Color.WHITE,               "off": LIGHTS_OFF,                "yard": Color.WHITE,               "sky": Color("#8FC9F0")},
	"twilight": {"lit": Color(1.00, 0.94, 0.86),   "off": Color(0.35, 0.33, 0.52),   "yard": Color(1.00, 0.79, 0.65),   "sky": Color("#E88D67")},
	"night":    {"lit": Color(1.00, 0.92, 0.79),   "off": Color(0.21, 0.24, 0.39),   "yard": Color(0.38, 0.44, 0.68),   "sky": Color("#1C254A")},
}
const CYCLE_SECONDS := 900.0   # 15-minute full 24-hour day/night loop when Time of day is "cycle"

signal lit(room: Node3D, on: bool)   # a room's lights went off or on (light()): its switches and ceiling lamps follow
signal mains_changed(powered: bool)
signal appliance_power_changed(powered: bool)   # the brief flicker after a trip only lights the lamps
signal tidying
signal tv_glow(room: Node3D, colour: Color)
signal time_set                      # a clock was set (set_time()): every clock shows the new time at once
signal finished_loading              # every room, portal and sound wall is in place
signal daylight_changed(hour: float)

var spawn_at := Vector3.ZERO
var layout := {}  # The same room, window and roof bounds for sight, sound and weather.
var spawn_yaw := 0.0
var time_of_day := "day"
var solar_hour := 13.2
var overcast := 0.0
var sky_shader: Shader
var window_glass_shader: Shader
var sky_materials: Array[ShaderMaterial] = []
var crown_materials: Array[ShaderMaterial] = []
var _cycle_accum := 0.0
var _last_paint_hour := -99.0
var _sky_flash := Color.BLACK
var _sky_flash_decay := 1.8
var ink_material: ShaderMaterial
var line_material: ShaderMaterial
var ink_nodes: Array[Node3D] = []
var line_nodes: Array[Node3D] = []
var behaviours: Array[Node] = []
var view := RoomView.new()      # draws only the rooms that can be seen, and lets far rooms rest (lib/room_view.gd)
var walls := SoundWalls.new()   # muffles sounds through walls, doors and floors (lib/sound_walls.gd)
var wheel_marks := preload("res://lib/wheel_marks.gd").new()   # tracks and spray behind every wheel (main.gd sets it up)
var _solids: Node3D             # collision, kept apart from what you see
var _untinted: Array[Node] = []   # what no room's lamps colour (untint)
var _wells: Array[Rect2] = []   # where a flight goes down from the ground floor (x and z): the ground leaves them open
var _lawns: Array[Rect2] = []   # yards a step below the house, with ground of their own
var _room_levels := {}          # room Node3D -> 0..1 indoor light switch/dimmer level
var mains_on := true
var appliances_on := true
var _changing_mains := false
var _room_glows := {}           # room Node3D -> Dictionary {source_name: Color} of local glows (TV, open fridge, microwave)
var _yards := {}                # outdoor room names (front-porch)
var _clock_ahead := 0           # seconds the house's time is ahead of the real time: 0 until a clock is set
var _pending_auto_ink: Array[WeakRef] = []
var _auto_ink_queued := false
var _tree_hooked := false
var _flat_mats := {}
var _paint_lists := {}          # room Node3D -> [its meshes to paint, what each is (PAINT_* bits)]: see _paint
var _user_models := -1          # whether Media.folder("models") holds any .glb: -1 not looked yet, 0 no, 1 yes
var _repaint_queue := []           # rooms still to repaint for a change of sky, one a frame
var room_light := {}               # room Node3D -> [the tint its paints wear now, the sky's colour]: its mirrors show the same
var _window_paints := {}          # panes seen from outside even when their room is not drawn
const BayWindow := preload("res://lib/bay_window.gd")
var bays: Array[BayWindow] = []
var sashes: Array[Holdable] = []
var openable_windows: Array[Holdable] = []
var _ink_ranges := {}             # unscaled reach -> shared silhouette and crease paints
var _distance_lod: Array = []      # [GeometryInstance3D, the visibility_range_end _apply_distance_lod gave it]
# How far the small props and outlines _apply_distance_lod picks out are drawn, times the distances it gives them:
# Use 0.8 for busy crossings. The comparison level can still use 0 to draw them at any distance.
var distance_lod := 0.8


func _init() -> void:
	name = "House"
	ink_material = ShaderMaterial.new()
	ink_material.shader = load("res://shaders/ink.gdshader")
	line_material = ShaderMaterial.new()
	line_material.shader = load("res://shaders/line.gdshader")
	sky_shader = load("res://shaders/sky_cel.gdshader")
	window_glass_shader = load("res://shaders/window_glass.gdshader")


# `app` is main.gd: behaviours read the player's hands and head from it.
func build(app: Node) -> void:
	var boot_ms := Time.get_ticks_msec()
	if not app.has_meta("town"):
		Media.mount_optional_packs()
	_solids = Node3D.new()
	_solids.name = "Solids"
	add_child(_solids)
	view.name = "RoomView"
	add_child(view)
	walls.name = "SoundWalls"
	add_child(walls)
	Water.prepare_runoff(app)
	var manifest_file := GENERATED + "house.json"
	if not FileAccess.file_exists(manifest_file):
		push_error("No built house. Run: python tools/build.py")
		return
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(manifest_file))
	# Standalone destinations share the player. A dedicated test export can
	# select its room with a feature tag, without a flag file on the headset.
	var start := manifest
	if app.has_meta("town"):
		if not manifest.has("town"):
			push_error("Missing PC town rooms. Run python tools/build.py.")
			return
		start = manifest.town
		app.load_plan(start)
	for key: String in ["gym", "moes"]:
		if app.has_meta("town"):
			break
		if manifest.has(key) and (OS.has_feature(key) or "--" + key in OS.get_cmdline_user_args()
				or FileAccess.file_exists(Media.quest_dir() + key)):
			start = manifest[key]
			break
	var standalone := start.has("room")
	layout = start.get("layout", {})
	walls.profiles = manifest.get("acoustics", {})
	for yard_name: String in layout.get("yards", {}).keys():
		_yards[yard_name] = true
	spawn_at = Vector3(start.spawn[0], start.spawn[1], start.spawn[2])
	spawn_yaw = deg_to_rad(start.spawn_yaw)
	var all_rooms: Array = start.rooms if start.has("rooms") else [start.room]
	for room: String in all_rooms:
		_load_room(room, app, layout)
	_finalize_house(app, layout, standalone)
	print("HOUSE built (%d rooms) in %d ms" % [all_rooms.size(), Time.get_ticks_msec() - boot_ms])


func _finalize_house(app: Node, layout: Dictionary, gym: bool) -> void:
	if not gym:
		_step_down(layout)
		_no_skies_in_yards(layout)
	_apply_user_pictures()
	_setup_window_panes(layout)
	if Settings.pc_detail and not gym:
		# Measure all grips, vessels and seats first. Only the drawing changes.
		var detail: Node = load("res://lib/pc_detail.gd").new()
		app.add_child(detail)
		detail.setup(self, app)
	_auto_ink_subtree(self)
	_suppress_transparent_ink(self)
	_apply_distance_lod()
	if not gym and not layout.is_empty():
		if app.has_meta("town"):
			load("res://town/home/home.gd").grates(self)
		_batch_static_rooms()
		if app.has_meta("town"):
			load("res://town/home/home.gd").walls(self, app.landscape.outdoors)
	# Apply the scale after batching so every distance setting uses the same meshes.
	set_distance_lod(distance_lod)
	if not _tree_hooked and is_inside_tree():
		get_tree().node_added.connect(_on_tree_node_added)
		get_tree().node_removed.connect(_on_tree_node_removed)
		_tree_hooked = true
	_ground(app)
	view.begin(layout, app)
	if layout.has("town_rooms"):
		view.set_window_tiers("street")
	walls.begin(view)
	Stuff.dress(self)
	load("res://lib/grip_drawn.gd").prepare(get_tree())
	_prewarm_shaders()
	finished_loading.emit()


# Shader warm-up. GL Compatibility builds a material's GPU program the first time something is drawn with
# it, on the main thread: tens of milliseconds the first time you see a room, a splash, a lamp or a fire.
# So once everything is loaded, every material in the scene, and the ones the game makes later (water,
# scorch marks, flames), is drawn once on a speck in front of the eye while the view is black. Each is drawn
# the ways the game can draw it: with and without a fire's light on it, as a batch of copies (particles)
# where it is used that way, and lit or self-lit where an appliance switches its light on and off.
const WARM_FRAMES := 4          # frames all the specks are drawn in the headset
const WARM_PER_FRAME := 12      # specks added a frame: each new one can build a program
const WARM_TIMEOUT_MS := 20000  # give up after waiting this long in all for the headset to show frames

static var _key_props: Array[StringName] = []   # what makes two BaseMaterial3Ds share one program
static var _key_textures: Array[StringName] = []
var _warm_keep: Array[Resource] = []   # shaders loaded only for the warm-up: kept, so later loads reuse them


func _prewarm_shaders() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or "--shot" in args or "--run-shot-script" in args:
		return
	_warm_up()


func _warm_up() -> void:
	var load_ms := Time.get_ticks_msec()
	XRToolsFade.set_fade(self, Color.BLACK)
	await get_tree().process_frame   # main.gd has made the settings panel by now: it is drawn too
	var plain := {}       # program key -> a material drawn once on its own
	var copies := {}      # program key -> a material drawn as a batch of copies (particles, flames)
	var labels := {}      # key -> a Label3D (its material is made inside the engine)
	var seen := {}        # material -> true, and per kind of draw
	var seen_copies := {}
	var keys := {}        # material -> its program key and those of what is drawn over it
	var layouts := {}     # those keys with a mesh's layout -> true
	var models: Array[GeometryInstance3D] = []   # the first thing of each layout, on the PC
	for gi: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if gi is Label3D:
			var l := gi as Label3D
			var lkey := [l.shaded, l.double_sided, l.no_depth_test, l.fixed_size, l.alpha_cut, l.alpha_antialiasing_mode,
					l.texture_filter, l.billboard, l.outline_size > 0, l.font.get("multichannel_signed_distance_field") if l.font else null].hash()
			if not labels.has(lkey):
				labels[lkey] = l
			continue
		var into := plain
		var into_seen := seen
		var found: Array[Material] = [gi.material_override, gi.material_overlay]
		var mesh: Mesh = null
		if gi is MeshInstance3D:
			var mi := gi as MeshInstance3D
			mesh = mi.mesh
			for i in mi.get_surface_override_material_count():
				found.append(mi.get_surface_override_material(i))
		elif gi is CPUParticles3D:
			mesh = (gi as CPUParticles3D).mesh
			into = copies
			into_seen = seen_copies
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
			mesh = (gi as MultiMeshInstance3D).multimesh.mesh
			into = copies
			into_seen = seen_copies
		if mesh != null:
			for i in mesh.get_surface_count():
				found.append(mesh.surface_get_material(i))
		for first in found:
			var m := first
			while m != null and not into_seen.has(m):   # and what is drawn over it (next_pass)
				into_seen[m] = true
				_warm_add(into, m)
				m = m.next_pass
		# On the PC a program also depends on how a mesh stores its points. The engine readies most of them by
		# itself, but not all: the first doorways built 90 in two frames. So one thing of each kind is drawn small.
		if Settings.pc_detail and mesh is ArrayMesh:
			var fresh := false
			for i in mesh.get_surface_count():
				var m := gi.material_override
				if m == null and gi is MeshInstance3D:
					m = (gi as MeshInstance3D).get_active_material(i)
				elif m == null:
					m = mesh.surface_get_material(i)
				if m != null and not keys.has(m):
					var chain := []
					var over := m
					while over != null:
						chain.append(_warm_key(over))
						over = over.next_pass
					keys[m] = chain.hash()
				var layout_key := [keys.get(m), (mesh as ArrayMesh).surface_get_format(i), (mesh as ArrayMesh).surface_get_primitive_type(i), into == copies].hash()
				if not layouts.has(layout_key):
					layouts[layout_key] = true
					fresh = true
			if fresh:
				models.append(gi)
	var known_codes := {}   # code of a Shader in the scene: that one is warmed already
	for m: Material in plain.values() + copies.values():
		if m is ShaderMaterial:
			known_codes[(m as ShaderMaterial).shader.code] = true
	for m in _warm_extras(known_codes):
		_warm_add(plain, m)
	for m in _warm_extra_copies():
		_warm_add(copies, m)
	# An appliance's light (the fridge, the microwave, the oven, the range hood) switches its material between
	# lit and self-lit: a different program each way.
	for key in plain.keys():
		var bm := plain[key] as BaseMaterial3D
		if bm != null and bm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and bm.shading_mode != BaseMaterial3D.SHADING_MODE_PER_VERTEX:
			var twin := bm.duplicate() as BaseMaterial3D
			twin.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED else BaseMaterial3D.SHADING_MODE_UNSHADED
			_warm_add(plain, twin)

	var camera := get_viewport().get_camera_3d()
	var rig := Node3D.new()
	rig.name = "ShaderWarmup"
	rig.set_meta("no_ink", true)
	if camera != null:
		camera.add_child(rig)
	else:
		rig.position = spawn_at + Vector3(0.0, 1.55, 0.0) - Vector3(sin(spawn_yaw), 0.0, cos(spawn_yaw)) * 0.25
		add_child(rig)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.0004, 0.0004)
	# Two clusters of specks: one inside a tiny fire-coloured light, one out of its reach. A fire's light
	# (hearth, barbecue, burning trail) needs the lit program; everywhere else the unlit one is drawn.
	var warm_light := OmniLight3D.new()
	warm_light.light_color = Color(1.0, 0.55, 0.18)
	warm_light.light_energy = 0.002
	warm_light.omni_range = 0.04
	warm_light.shadow_enabled = false
	warm_light.position = Vector3(-0.1, 0.0, -0.4)
	rig.add_child(warm_light)
	var specks: Array[Node3D] = []
	for at: Vector3 in [Vector3(-0.1, 0.0, -0.4), Vector3(0.1, 0.0, -0.4)]:
		for m: Material in plain.values():
			var speck := MeshInstance3D.new()
			speck.mesh = quad
			speck.material_override = m
			speck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			speck.position = at
			specks.append(speck)
		for m: Material in copies.values():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true        # as CPUParticles3D lays its copies out
			mm.use_custom_data = true
			mm.mesh = quad
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D.IDENTITY)
			var batch := MultiMeshInstance3D.new()
			batch.multimesh = mm
			batch.material_override = m
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			batch.position = at
			specks.append(batch)
		for l: Label3D in labels.values():
			var copy := l.duplicate(0) as Label3D
			copy.text = "8"
			copy.pixel_size = 0.00001
			copy.transform = Transform3D(Basis.IDENTITY, at)
			copy.visible = true
			specks.append(copy)
	for gi in models:
		specks.append(_warm_model(gi, Vector3(0.1, 0.0, -0.4)))
	var listed_ms := Time.get_ticks_msec()
	# The specks go in a few at a time, so no one frame holds up the headset for long building programs.
	# Only frames the headset really draws count: before its session shows, frames go nowhere.
	var xr := XRServer.find_interface("OpenXR")
	var waited := 0
	var shown := 0
	var drawn := 0
	while drawn < WARM_FRAMES:
		var before := Time.get_ticks_msec()
		await RenderingServer.frame_post_draw
		var state := int(xr.call("get_session_state")) if xr != null and get_viewport().use_xr and xr.has_method("get_session_state") else 4
		if state != 4 and state != 5:   # not visible or focused: nothing was drawn
			waited += Time.get_ticks_msec() - before
			if waited > WARM_TIMEOUT_MS:
				break
		elif shown < specks.size():
			for speck in specks.slice(shown, shown + WARM_PER_FRAME):
				rig.add_child(speck)
			shown += WARM_PER_FRAME
		else:
			drawn += 1
	for speck in specks.slice(shown):   # given up waiting: never in the tree, so freed here
		speck.free()
	rig.queue_free()
	XRToolsFade.set_fade(self, Color.TRANSPARENT)
	print("HOUSE shader warm-up: %d materials, %d as copies, %d kinds of label, %d models, listed in %d ms, drawn in %d ms" % [
			plain.size(), copies.size(), labels.size(), models.size(), listed_ms - load_ms, Time.get_ticks_msec() - listed_ms])


# A thing's own mesh and materials, shrunk to a speck.
func _warm_model(gi: GeometryInstance3D, at: Vector3) -> GeometryInstance3D:
	var mesh: Mesh = null
	var speck: GeometryInstance3D
	if gi is MeshInstance3D:
		mesh = (gi as MeshInstance3D).mesh
		var one := MeshInstance3D.new()
		one.mesh = mesh
		for i in mesh.get_surface_count():
			one.set_surface_override_material(i, (gi as MeshInstance3D).get_surface_override_material(i))
		speck = one
	else:
		mesh = (gi as CPUParticles3D).mesh if gi is CPUParticles3D else (gi as MultiMeshInstance3D).multimesh.mesh
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = gi is CPUParticles3D or (gi as MultiMeshInstance3D).multimesh.use_colors
		mm.use_custom_data = gi is CPUParticles3D or (gi as MultiMeshInstance3D).multimesh.use_custom_data
		mm.mesh = mesh
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = mm
		speck = batch
	speck.material_override = gi.material_override
	speck.cast_shadow = gi.cast_shadow
	var box := mesh.get_aabb()
	var small := 0.0004 / maxf(box.get_longest_axis_size(), 0.0004)
	speck.transform = Transform3D(Basis.from_scale(Vector3.ONE * small), at - box.get_center() * small)
	return speck


# Adds a material under the key of the GPU program it is drawn with, if that program is not there yet.
func _warm_add(into: Dictionary, m: Material) -> void:
	var key := _warm_key(m)
	if key != 0 and not into.has(key):
		into[key] = m


# Which GPU program a material is drawn with. 0 for none.
func _warm_key(m: Material) -> int:
	if m is ShaderMaterial:
		if (m as ShaderMaterial).shader == null:
			return 0
		return (m as ShaderMaterial).shader.get_instance_id()   # one program per Shader object
	elif m is BaseMaterial3D:
		# Godot makes one shader per combination of a BaseMaterial3D's switches and modes, and which
		# textures it has; colours and numbers are only inputs to it.
		if _key_props.is_empty():
			for p: Dictionary in StandardMaterial3D.new().get_property_list():
				if p.usage & PROPERTY_USAGE_STORAGE and p.name != "resource_name" and p.name != "resource_path":
					if p.type == TYPE_BOOL or p.type == TYPE_INT:
						_key_props.append(StringName(p.name))
					elif p.type == TYPE_OBJECT:
						_key_textures.append(StringName(p.name))
		var parts := [m.get_class()]
		for p in _key_props:
			parts.append(m.get(p))
		for p in _key_textures:
			parts.append(m.get(p) != null)
		return parts.hash()
	return 0


# Materials the game makes later, so the walk can't find them on anything yet. Water and scorch marks keep
# one Shader each in a static, made here if not yet: the game then draws with the very ones warmed here.
func _warm_extras(known: Dictionary) -> Array[Material]:
	var out: Array[Material] = []
	if Water._stream_shader == null:
		Water._stream_shader = Shader.new()
		Water._stream_shader.code = Water.STREAKS
	if Water._sheet_shader == null:
		Water._sheet_shader = Water.spill_shader(Water.SHEET_SHADER)
	if HandShadow._shared_shader == null:
		HandShadow._shared_shader = Shader.new()
		HandShadow._shared_shader.code = HandShadow.SHADER_CODE
	for sh: Shader in [Water._stream_shader, Water._sheet_shader, HandShadow._shared_shader]:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		out.append(sm)
	out.append(Water.surface_paint())
	if Settings.pc_detail:
		out.append(VesselIce.paint())
		out.append_array(Stuff.warm())
		out.append(_crown_paint())
		out.append(preload("res://lib/basement_sump.gd").material())
		var flood := ShaderMaterial.new()
		flood.shader = preload("res://shaders/sump_water.gdshader")
		out.append(flood)
	if layout.has("town_rooms"):
		var glazing := ShaderMaterial.new()
		glazing.shader = load("res://town/lights/glazing.gdshader")
		out.append(glazing)
		out.append(load("res://town/opening/cart.tres"))
		out.append(load("res://town/opening/music_prints.tres"))
		for path: String in ["opening/cloud_card", "opening/title_sky", "seasons/landscape/outdoors",
				"flora/foliage", "asphalt", "seasons/festivals/fireworks", "seasons/windshield", "vehicle/rear_view",
				"runoff/stream", "weather/beads", "home/coat", "parks/lively",
				"valley/river", "valley/country", "valley/spill",
				"lights/night", "life/sway", "life/critter"]:
			var paint := ShaderMaterial.new()
			paint.shader = Stuff.version(load("res://town/" + path + ".gdshader"))
			out.append(paint)
		var snow := ShaderMaterial.new()
		snow.shader = load("res://town/seasons/landscape.gd").behind()
		out.append(snow)
	out.append(Water.drain_paint())
	out.append(Water.puddle_paint())
	if Settings.pc_detail:
		out.append(Water.spray_paint())
	out.append(Fire.Patch.paint())
	out.append(Fire.puff_paint())   # smoke and steam
	if Settings.pc_detail:
		out.append_array(load("res://lib/pc_shapes/fires.gd").warm())
	# Shaders loaded from a file are shared by everyone who loads that file while one is alive: keep them.
	for path: String in ["res://shaders/fireball.gdshader", "res://shaders/glow.gdshader", "res://shaders/tv_screen.gdshader",
			"res://shaders/car_dirt.gdshader", "res://shaders/car_glass_dirt.gdshader", "res://shaders/car_snow.gdshader", "res://shaders/cloth.gdshader",
			"res://shaders/concrete_slab.gdshader", "res://shaders/fireplace_brick.gdshader",
			"res://shaders/pc_hand.gdshader" if Settings.pc_detail else "res://shaders/hand_skin.gdshader",
			"res://shaders/car_lamp.gdshader" if Settings.pc_detail else "", "res://shaders/car_beam.gdshader" if Settings.pc_detail else "",
			"res://town/vehicle/red_car.gdshader" if Settings.pc_detail else "", "res://town/vehicle/red_car_glass.gdshader" if Settings.pc_detail else "",
			"res://shaders/hearth_embers.gdshader", "res://shaders/paper_towel.gdshader", "res://shaders/rain_glass.gdshader",
			"res://shaders/rain_paving.gdshader", "res://shaders/snow_ground.gdshader", "res://shaders/branch_snow.gdshader"]:
		if ResourceLoader.exists(path):
			var sh := Stuff.version(load(path))
			_warm_keep.append(sh)
			var sm := ShaderMaterial.new()
			sm.shader = sh
			out.append(sm)
	for sh: Shader in [sky_shader, window_glass_shader]:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		out.append(sm)
	# Shaders a behaviour makes for itself, from code, when it first needs them (a lighter-fluid trail on its
	# first pour). A copy with the same code: Godot's shader cache then has the program ready on disk.
	var codes: Array[String] = [FluidTrail.WET_TRAIL_SHADER]
	for shader: Shader in load("res://behaviours/mirror.gd").shaders():   # the PC's differ from the Quest's
		codes.append(shader.code)
	for script_path: String in ["res://behaviours/barbecue.gd", "res://behaviours/toilet.gd",
			"res://behaviours/lamp.gd", "res://behaviours/tape_measure.gd", "res://behaviours/lighter_fluid.gd"]:
		var script: GDScript = load(script_path)
		if script == null:
			continue
		var consts := script.get_script_constant_map()
		for c: String in ["WET_SHEEN_SHADER", "WHIRL_SHADER", "RIM_WASH_SHADER",
				"HALO_SHADER", "BLADE_SHADER", "FLUID_STREAM_SHADER"]:
			if consts.has(c):
				codes.append(consts[c])
	for code: String in codes:
		if known.has(code):
			continue
		known[code] = true
		var sm := ShaderMaterial.new()
		sm.shader = Shader.new()
		sm.shader.code = code
		out.append(sm)
	# Plain kinds a behaviour makes in the moment (a splash, a spark, a glow), in case nothing uses them at load.
	for kind in 4:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED if kind % 2 == 1 else BaseMaterial3D.CULL_BACK
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if kind >= 2 else BaseMaterial3D.BLEND_MODE_MIX
		out.append(m)
	return out


# Materials drawn as a batch of copies that the game makes later: water drops and a burning trail's flames.
func _warm_extra_copies() -> Array[Material]:
	var out: Array[Material] = [Water.paint()]
	if layout.has("town_rooms"):
		for path: String in ["seasons/festivals/ornament", "seasons/landscape/understory", "seasons/landscape/outdoors",
				"flora/foliage"]:
			var paint := ShaderMaterial.new()
			paint.shader = Stuff.version(load("res://town/" + path + ".gdshader"))
			out.append(paint)
		for path: String in ["banks", "splash", "mist"]:
			var paint := ShaderMaterial.new()
			paint.shader = load("res://town/weather/" + path + ".gdshader")
			out.append(paint)
		for path: String in ["flutter", "motes", "litter", "plume", "flock", "perch", "sway", "spray"]:
			var paint := ShaderMaterial.new()
			paint.shader = load("res://town/life/" + path + ".gdshader")
			out.append(paint)
		var finish := ShaderMaterial.new()
		finish.shader = load("res://shaders/finish.gdshader")
		out.append(finish)
	if Settings.pc_detail:
		out.append_array(preload("res://lib/bath_spray.gd").materials())
		out.append(preload("res://lib/window_rain.gd").material())
	var smoke := ShaderMaterial.new()
	smoke.shader = preload("res://shaders/fireball_smoke.gdshader")
	out.append(smoke)
	var breath := ShaderMaterial.new()
	breath.shader = preload("res://shaders/scorchbug.gdshader")
	out.append(breath)
	for shader: Shader in [preload("res://shaders/wheel_track.gdshader"), preload("res://lib/wheel_marks.gd").spray(),
			preload("res://shaders/wheel_splash.gdshader")]:
		var mark := ShaderMaterial.new()
		mark.shader = shader
		out.append(mark)
	var rain := ShaderMaterial.new()
	rain.shader = preload("res://shaders/rain.gdshader")
	out.append(rain)
	out.append(preload("res://lib/leaf_art.gd").material())
	out.append(preload("res://lib/leaf_fire.gd").paint(1))
	# Shaving foam and lipstick marks (lib/smears.gd), and a spray's mist (behaviours/spray_bottle.gd):
	# made at load by their behaviours, but kept here too should those rooms ever load later.
	out.append(Smears.paint(Smears.Kind.FOAM))
	out.append(Smears.paint(Smears.Kind.LIPSTICK))
	out.append(load("res://behaviours/spray_bottle.gd").mist_paint())
	var flames := FluidTrail._build_flame_tongue_mesh()
	for i in flames.get_surface_count():
		if flames.surface_get_material(i) != null:
			out.append(flames.surface_get_material(i))
	return out


# Hot-swaps any optional user-supplied .glb model from Media.folder("models") before materials & collision build.
func _apply_user_models(room_name: String, scene: Node3D) -> void:
	# Looked up once per load: with no models there, that saves a few file checks for each of thousands of meshes.
	if _user_models < 0:
		_user_models = 0
		var dir := Media.folder("models")
		for file: String in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
			if file.get_extension().to_lower() == "glb":
				_user_models = 1
				break
	if _user_models == 0:
		return
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var glb_path := Media.find_model_file(room_name, String(mi.name))
		if glb_path == "":
			continue
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(glb_path, state) != OK:
			continue
		var imported := doc.generate_scene(state)
		if imported == null:
			continue
		var src_meshes := imported.find_children("*", "MeshInstance3D", true, false)
		if imported is MeshInstance3D:
			src_meshes.push_front(imported)
		var target_box := mi.mesh.get_aabb()
		var raw_box := AABB()
		var has_box := false
		for smi: MeshInstance3D in src_meshes:
			if smi.mesh == null:
				continue
			var b := smi.transform * smi.mesh.get_aabb()
			raw_box = b if not has_box else raw_box.merge(b)
			has_box = true
		if has_box and raw_box.size.length() > 0.0001:
			var ratios := target_box.size / raw_box.size.max(Vector3.ONE * 0.0001)
			var uniform := minf(ratios.x, minf(ratios.y, ratios.z))
			var xform := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * uniform), target_box.get_center() - raw_box.get_center() * uniform)
			var out_mesh := ArrayMesh.new()
			for smi: MeshInstance3D in src_meshes:
				if smi.mesh == null:
					continue
				var local_xf := xform * smi.transform
				for s in smi.mesh.get_surface_count():
					var st := SurfaceTool.new()
					st.append_from(smi.mesh, s, local_xf)
					var mat := smi.get_active_material(s)
					out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
					if mat != null:
						out_mesh.surface_set_material(out_mesh.get_surface_count() - 1, mat)
			if out_mesh.get_surface_count() > 0:
				mi.mesh = out_mesh
				mi.set_meta("user_model", true)
		imported.free()


# Hot-swaps optional user-supplied PNG/JPG/WebP wall paintings, portraits and posters from Media.folder("pictures").
func _apply_user_pictures() -> void:
	if not FileAccess.file_exists("res://pictures_catalog.json"):
		return
	var entries: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://pictures_catalog.json"))
	if not entries is Array:
		return
	for entry: Dictionary in entries:
		var slot := String(entry.get("slot", ""))
		var room_name := String(entry.get("room", ""))
		var node_name := String(entry.get("node", ""))
		if slot == "" or not has_node(room_name):
			continue
		var pic_path := Media.find_picture_file(slot)
		if pic_path == "":
			continue
		var tex := Media.picture(pic_path)
		if tex == null:
			continue
		var room_node := get_node(room_name) as Node3D
		var mi := room_node.find_child(node_name, true, false) as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		_apply_picture_to_mesh(mi, room_node, String(entry.get("surface_hint", "")), tex)


func _apply_picture_to_mesh(mi: MeshInstance3D, room_node: Node3D, hint: String, tex: Texture2D) -> void:
	var src_mesh := mi.mesh
	if not src_mesh is ArrayMesh or src_mesh.get_surface_count() == 0:
		return
	var am := src_mesh as ArrayMesh
	var target_s := -1
	var hint_low := hint.to_lower()
	for s in am.get_surface_count():
		var sname := am.surface_get_name(s).to_lower()
		var smat := am.surface_get_material(s)
		var mname := smat.resource_name.to_lower() if smat != null else ""
		if "canvas" in sname or "canvas" in mname:
			target_s = s
			break
		if hint_low != "" and (hint_low in sname or hint_low in mname):
			target_s = s
	if target_s < 0:
		for s in am.get_surface_count():
			var ov := mi.get_surface_override_material(s)
			if ov is BaseMaterial3D and (ov as BaseMaterial3D).albedo_texture != null:
				if (ov as BaseMaterial3D).albedo_texture.get_width() > 64:
					target_s = s
					break
	if target_s < 0:
		target_s = 0

	var arr := am.surface_get_arrays(target_s)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if verts.is_empty():
		return
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if idx.is_empty():
		idx.resize(verts.size())
		for k in verts.size():
			idx[k] = k

	var sname_target := am.surface_get_name(target_s).to_lower()
	var is_dedicated_canvas := "canvas" in sname_target
	var room_center := room_node.global_position + Vector3(2.0, 1.2, -2.0)
	var floor_mi := room_node.find_child("floor", false, false) as MeshInstance3D
	if floor_mi and floor_mi.mesh:
		room_center = (floor_mi.global_transform * floor_mi.mesh.get_aabb()).get_center() + Vector3(0.0, 1.2, 0.0)
	var inward := (room_center - (mi.global_transform * am.get_aabb().get_center())).normalized()

	var tri_count := idx.size() / 3
	var uv_spans := PackedFloat32Array()
	uv_spans.resize(tri_count)
	var has_wide_uv := false
	for t in tri_count:
		if uvs.size() == verts.size():
			var u0 := uvs[idx[t * 3]]
			var u1 := uvs[idx[t * 3 + 1]]
			var u2 := uvs[idx[t * 3 + 2]]
			var sp := maxf(maxf(u0.x, maxf(u1.x, u2.x)) - minf(u0.x, minf(u1.x, u2.x)),
					maxf(u0.y, maxf(u1.y, u2.y)) - minf(u0.y, minf(u1.y, u2.y)))
			uv_spans[t] = sp
			if sp > 0.12:
				has_wide_uv = true

	# Pick dominant canvas normal (facing into the room)
	var best_n := inward
	var best_score := -INF
	for t in tri_count:
		if has_wide_uv and uv_spans[t] <= 0.08:
			continue
		var w0 := mi.global_transform * verts[idx[t * 3]]
		var w1 := mi.global_transform * verts[idx[t * 3 + 1]]
		var w2 := mi.global_transform * verts[idx[t * 3 + 2]]
		var cross_n := (w1 - w0).cross(w2 - w0)
		var area := cross_n.length() * 0.5
		if area < 0.000001:
			continue
		var wn := cross_n.normalized()
		if wn.dot(inward) < -0.1:
			wn = -wn
		var score := area * (1.0 + maxf(wn.dot(inward), 0.0))
		if score > best_score:
			best_score = score
			best_n = wn

	var canvas_tris: Array[int] = []
	var frame_tris: Array[int] = []
	for t in tri_count:
		if is_dedicated_canvas:
			canvas_tris.append(t)
			continue
		var w0 := mi.global_transform * verts[idx[t * 3]]
		var w1 := mi.global_transform * verts[idx[t * 3 + 1]]
		var w2 := mi.global_transform * verts[idx[t * 3 + 2]]
		var cross_n := (w1 - w0).cross(w2 - w0)
		var wn := cross_n.normalized() if cross_n.length() > 0.000001 else best_n
		var aligned := absf(wn.dot(best_n)) > 0.72
		if has_wide_uv:
			if uv_spans[t] > 0.08 and aligned:
				canvas_tris.append(t)
			else:
				frame_tris.append(t)
		else:
			if wn.dot(best_n) > 0.72:
				canvas_tris.append(t)
			else:
				frame_tris.append(t)

	if canvas_tris.is_empty():
		return

	var up_dir := Vector3.FORWARD if absf(best_n.y) > 0.9 else (Vector3.UP - best_n * Vector3.UP.dot(best_n)).normalized()
	var right_dir := (-best_n).cross(up_dir).normalized()
	var r_min := INF
	var r_max := -INF
	var u_min := INF
	var u_max := -INF
	for t: int in canvas_tris:
		for k in 3:
			var wp := mi.global_transform * verts[idx[t * 3 + k]]
			var rv := wp.dot(right_dir)
			var uv_y := wp.dot(up_dir)
			r_min = minf(r_min, rv)
			r_max = maxf(r_max, rv)
			u_min = minf(u_min, uv_y)
			u_max = maxf(u_max, uv_y)

	var r_span := maxf(r_max - r_min, 0.001)
	var u_span := maxf(u_max - u_min, 0.001)

	# Rebuild ArrayMesh preserving all other surfaces & override materials, splitting frame_tris if needed
	var prev_overrides: Array[Material] = []
	for s in am.get_surface_count():
		prev_overrides.append(mi.get_surface_override_material(s))

	var new_mesh := ArrayMesh.new()
	var new_overrides: Array[Material] = []
	for s in am.get_surface_count():
		if s != target_s:
			new_mesh.add_surface_from_arrays(am.surface_get_primitive_type(s), am.surface_get_arrays(s), [], {}, Stuff.kept(am, s))
			new_mesh.surface_set_name(new_mesh.get_surface_count() - 1, am.surface_get_name(s))
			new_mesh.surface_set_material(new_mesh.get_surface_count() - 1, am.surface_get_material(s))
			new_overrides.append(prev_overrides[s])
			continue
		if not frame_tris.is_empty():
			var fst := SurfaceTool.new()
			fst.begin(Mesh.PRIMITIVE_TRIANGLES)
			for t: int in frame_tris:
				for k in 3:
					var vi := idx[t * 3 + k]
					if norms.size() == verts.size():
						fst.set_normal(norms[vi])
					if uvs.size() == verts.size():
						fst.set_uv(uvs[vi])
					fst.add_vertex(verts[vi])
			new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fst.commit_to_arrays())
			new_mesh.surface_set_name(new_mesh.get_surface_count() - 1, am.surface_get_name(s))
			new_mesh.surface_set_material(new_mesh.get_surface_count() - 1, am.surface_get_material(s))
			new_overrides.append(prev_overrides[s])

		var cst := SurfaceTool.new()
		cst.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t: int in canvas_tris:
			for k in 3:
				var vi := idx[t * 3 + k]
				var wp := mi.global_transform * verts[vi]
				var cu := clampf((wp.dot(right_dir) - r_min) / r_span, 0.0, 1.0)
				var cv := clampf(1.0 - (wp.dot(up_dir) - u_min) / u_span, 0.0, 1.0)
				if norms.size() == verts.size():
					cst.set_normal(norms[vi])
				cst.set_uv(Vector2(cu, cv))
				cst.add_vertex(verts[vi])
		new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cst.commit_to_arrays())
		new_mesh.surface_set_name(new_mesh.get_surface_count() - 1, "canvas")
		var pic_mat := StandardMaterial3D.new()
		pic_mat.albedo_color = Color.WHITE
		pic_mat.albedo_texture = tex
		pic_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pic_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		pic_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		pic_mat.metallic = 0.0
		pic_mat.roughness = 1.0
		new_mesh.surface_set_material(new_mesh.get_surface_count() - 1, pic_mat)
		new_overrides.append(pic_mat)

	mi.mesh = new_mesh
	for s in new_overrides.size():
		mi.set_surface_override_material(s, new_overrides[s])


func _load_room(room: String, app: Node, layout: Dictionary = {}) -> void:
	var folder := GENERATED + room + "/"
	var lot: Script = null   # in the town, 742's yards lie on the town's own ground
	if layout.has("town_rooms") and room in ["front-porch", "back-yard"]:
		folder = GENERATED + "town-" + room + "/"
		lot = load("res://town/home/home.gd")
	var dressed := Stuff.model(folder.trim_prefix(GENERATED).trim_suffix("/"))   # the same room, with what it is made of
	var scene: Node3D = load(dressed if dressed else folder + "room.glb").instantiate()
	scene.name = room
	var shift: Array = layout.get("shifts", {}).get(room, [0, 0, 0])
	var yaw := deg_to_rad(float(shift[3])) if shift.size() > 3 else 0.0
	var placement := Transform3D(Basis(Vector3.UP, yaw), Vector3(shift[0], shift[1], shift[2]))
	scene.transform = placement * scene.transform
	add_child(scene)
	_apply_user_models(room, scene)
	if lot:
		lot.tuck(scene)
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		_flatten_materials(mi)
		if not mi.get_meta("public", false):
			_add_collision(mi)
	var shell := RoomOccluder.new(scene)
	walls.shells[room] = shell
	var ink := _add_ink(scene, folder)
	ink.transform = placement * ink.transform
	_add_lines(scene, folder, "")
	if lot:
		lot.concrete(scene, Color("#b1a49e"))
		lot.ink(scene, ink)
	var nodes := scene.find_children("*", "Node3D", true, false)
	for node: Node3D in nodes:   # first, so a behaviour finds its parts' hinges ready
		var pane: Array = extras(node).get("pane", [])
		# The town builds the three projecting lights and sill together.
		# No sheet spans the two openings behind that bay.
		var bay := room == "milhouse" and layout.has("town_rooms") and node.name in [&"foyer bay pane", &"mudroom bay pane"]
		if not pane.is_empty() and not bay:
			var glass := StaticBody3D.new()
			glass.collision_layer = Layers.HAND_WORLD
			if room in layout.get("town_rooms", []):
				glass.collision_layer |= Layers.WORLD
			glass.collision_mask = 0
			glass.set_meta("surface", "glass")
			var box := BoxShape3D.new()
			box.size = Vector3(pane[0], pane[1], pane[2])
			glass.add_child(_shape(box))
			node.add_child(glass)
		_add_interactions(node)
	_fill_drawers(scene)
	print("HOUSE %s: %d things to hold" % [room, get_tree().get_nodes_in_group(Holdable.GROUP).size()])
	for node: Node3D in nodes:
		var behaviour: String = extras(node).get("behaviour", "")
		if behaviour:
			var script: Node3D = load("res://behaviours/%s.gd" % behaviour).new()
			script.name = "%s (%s)" % [behaviour, node.name]
			add_child(script)
			node.set_meta("behaviour", script)
			script.set_meta("room", scene)
			if Settings.pc_detail:   # a script may build its part again: lib/pc_detail.gd still needs the paints it had
				for part in [node] + node.find_children("*", "MeshInstance3D", true, false):
					if part is MeshInstance3D and part.mesh:
						part.set_meta("paints", range(part.mesh.get_surface_count()).map(part.get_active_material))
			script.setup(node, app)
			if Settings.pc_detail and script.has_method("supply_changed"):
				appliance_power_changed.connect(script.supply_changed)
			behaviours.append(script)
	_suppress_transparent_ink(scene)
	if room == "moes" or room.begins_with("moes-"):
		_tavern_scenery(scene, folder + "tavern.glb", app)
	view.add_room(room, [scene, ink] + behaviours.filter(func(b: Node) -> bool: return b.get_meta("room") == scene))


# Each section belongs to its own room so a closed door also hides the scenery.
func _tavern_scenery(room: Node3D, path: String, app: Node) -> void:
	if not ResourceLoader.exists(path):
		return
	# The PC has a copy that knows what things are made of. It stands in the light of the room, except its own lamps.
	var dressed := Stuff.model(path.get_base_dir().get_file() + "-tavern")
	var scene: Node3D = load(dressed if dressed else path).instantiate()
	room.add_child(scene)
	var lit := StandardMaterial3D.new()
	lit.vertex_color_use_as_albedo = true
	lit.cull_mode = BaseMaterial3D.CULL_DISABLED
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mesh.name == &"StudyWindows" and layout.has("town_rooms"):
			mesh.visible = false
			continue
		mesh.set_meta("no_ink", true)
		if dressed and mesh.name == &"Tavern":
			mesh.set_surface_override_material(0, lit)     # Stuff.dress lays the grain over it
			load("res://behaviours/mirror.gd").hang_on_boards(mesh, room, app)
		else:
			mesh.material_override = paint
		var body := StaticBody3D.new()
		body.collision_layer = Layers.FURNITURE | Layers.HAND_WORLD
		body.collision_mask = 0
		mesh.add_child(body)
		body.add_child(_shape(mesh.mesh.create_trimesh_shape()))


# The shared parts a room's spec asks for (docs/interactions.md). The build writes what the spec says
# into the part's extras, in the part's own frame and Blender's axes (z up).
func _add_interactions(node: Node3D) -> void:
	var info := extras(node)
	if info.has("hinge"):
		var h: Array = info.hinge
		var hinge := Door.new() if info.has("door") else Hinge.new()   # a door in a doorway: "door" is how far open it starts
		node.add_child(hinge)
		hinge.build(Vector3(h[0], h[2], -h[1]), Vector3(h[3], h[5], -h[4]), info.swing, _solids)
		if hinge is Door:
			hinge.setup(info.door)
			hinge.entrance = info.get("entrance", false)
	elif info.get("climb", false):
		ClimbMovement.add_rung(node)
	elif info.has("slide"):
		var s: Array = info.slide   # the way it opens, how far, and how much of it is hidden when shut
		var slide := Slide.new()
		node.add_child(slide)
		var boxes := []
		var b: Array = info.get("shapes", [])
		for i in range(0, b.size(), 6):   # the boxes it is made of: two corners each, in Blender's axes
			var low := Vector3(b[i], b[i + 2], -b[i + 4])
			boxes.append(AABB(low, Vector3(b[i + 3], b[i + 5], -b[i + 1]) - low))
		slide.build(Vector3(s[0], s[2], -s[1]), s[3], s[4], boxes, _solids)
	elif info.has("spin"):
		var s: Array = info.spin   # the axis it turns about, and its drag
		var spin := Spin.new()
		spin.drag = s[3]
		spin.click = info.get("click", "")
		node.add_child(spin)
		var p: Array = info.get("pivot", [0.0, 0.0, 0.0])   # a point on its axle, in the part's frame; default its middle
		spin.build(Vector3(s[0], s[2], -s[1]), Vector3(p[0], p[2], -p[1]), _solids)
	elif info.has("knob"):
		var k: Array = info.knob
		var knob := Knob.new()
		knob.axis = Vector3(k[0], k[2], -k[1])
		knob.detent = deg_to_rad(k[3])
		if k.size() > 4:   # it turns between two stops
			knob.low = deg_to_rad(k[4])
			knob.high = deg_to_rad(k[5])
		knob.ticks = info.get("ticks", 0)   # a volume knob ticks at even steps between its stops
		node.add_child(knob)
	elif info.has("knocker"):
		var kn: Array = info.knocker
		var knocker := DoorKnocker.new()
		knocker.axis = Vector3(kn[0], kn[2], -kn[1]).normalized()
		if kn.size() > 3:
			knocker.high = deg_to_rad(float(kn[3]))
		node.add_child(knocker)
	elif info.has("button"):
		var b: Array = info.button
		var button := PushButton.new()
		node.add_child(button)
		button.build(Vector3(b[0], b[2], -b[1]), b[3])
		if info.has("pivot"):
			var p: Array = info.pivot
			button.swing_from(Vector3(p[0], p[2], -p[1]))
	elif info.has("cloth"):
		var rail := AABB()
		if info.has("rail"):   # the bar a rag is folded over: two corners in the part's frame, Blender's axes
			var r: Array = info.rail
			var low := Vector3(r[0], r[2], -r[4])
			rail = node.global_transform * AABB(low, Vector3(r[3], r[5], -r[1]) - low)
		Cloth.make(node as MeshInstance3D, info.cloth, node.get_parent().find_child(info.on, false, false) if info.has("on") else null, rail, info.get("look", ""))
	elif info.has("swings") and not node.has_meta("swinging"):
		var on: RigidBody3D = null
		if info.has("on"):   # it grows on another swinging part (a leaf on its stem): that one first
			var other := node.get_parent().find_child(info.on, false, false) as Node3D
			_add_interactions(other)
			on = other.get_meta("swinging").body
		node.set_meta("swinging", Swinging.make(node as MeshInstance3D, _solids, info.swings == "up", info, on))
	elif _loose(info):
		var carried := Carried.make(node as MeshInstance3D, _solids, info)
		node.set_meta("carried", carried)
		preload("res://lib/interact/wheels.gd").fit(carried, wheel_marks)
		if node.get_parent().has_meta("carried"):   # a loose part of a loose prop sits on it
			carried.sit_on(node.get_parent().get_meta("carried"))
	if info.has("vessel"):   # it holds water, whatever else it is
		var way: Array = info.vessel
		Vessel.of(node as MeshInstance3D, Vector3(way[0], way[2], -way[1]))


# A loose thing lying in a drawer when the room loads rides in it until a hand takes it out.
func _fill_drawers(scene: Node3D) -> void:
	var slides := scene.find_children("*", "Slide", true, false)
	if slides.is_empty():
		return
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var carried: Carried = node.get_meta("carried") if node.has_meta("carried") else null
		if carried == null or carried.seat != null:
			continue
		for slide: Slide in slides:
			if slide.holds(carried.body.global_transform * carried.box.get_center()):
				carried.sit_on(slide)
				break


# A whole prop tagged "grabbable", or a part split off as "loose": it gets a body of its own in place
# of the fixed collision.
static func _loose(info: Dictionary) -> bool:
	return info.get("tag", "") == "grabbable" and info.get("kind", "prop") in ["prop", "part"]


static func extras(node: Node) -> Dictionary:
	return node.get_meta("extras", {})


# The cartoon look: no gloss, no transparency sorting problems, pixel-sharp palette colours.
func _flatten_materials(mi: MeshInstance3D) -> void:
	var room_key := ""
	var cur: Node = mi
	while cur != null and cur.get_parent() != self:
		cur = cur.get_parent()
	if cur != null:
		room_key = String(cur.name)
	var mesh := mi.mesh
	var info := extras(mi)
	var kind: String = info.get("kind", "prop")
	var is_dome := bool(info.get("dome", false))
	if layout.has("town_rooms") and (is_dome or (kind == "sky" and not _yards.has(room_key))):
		# The town supplies the actual view behind the glass. Keep the
		# baked sky cards for standalone rooms and the separate pool scene.
		mi.visible = false
	var is_open_sky := kind == "sky" or is_dome or String(mi.name) == "beyond driveway back"
	var watertight: bool = (kind in ["wall", "floor", "ceiling", "beyond", "trim"] or bool(info.get("closed", false))) and not is_dome and not String(mi.name).ends_with(" well")
	var mi_name_low := String(mi.name).to_lower()
	for i in mesh.get_surface_count():
		var src_mat := mesh.surface_get_material(i) as BaseMaterial3D
		if src_mat == null:
			continue
		var texture := src_mat.albedo_texture
		if is_open_sky and sky_shader != null:
			var sm := ShaderMaterial.new()
			sm.shader = sky_shader
			sm.set_shader_parameter("hour", solar_hour)
			if is_dome and texture != null:
				sm.set_shader_parameter("clouds_tex", texture)
				sm.set_shader_parameter("has_clouds_tex", 1.0)
			mi.set_surface_override_material(i, sm)
			if not sm in sky_materials:
				sky_materials.append(sm)
			continue
		var mat_name_low := src_mat.resource_name.to_lower()
		var is_real_glass_tex := "glass" in mat_name_low and "bulb" not in mi_name_low and "light glass" not in mi_name_low and "chandelier" not in mi_name_low
		var cache_key := "%s:%d:%d:%d:%d" % [room_key, src_mat.get_instance_id(), 1 if watertight else 0, 1 if is_real_glass_tex else 0, 1 if is_dome else 0]
		var mat := _flat_mats.get(cache_key) as BaseMaterial3D
		if mat == null:
			mat = src_mat.duplicate()
			# The game colours its structure from a 64x64 palette: keep it pixel-sharp so swatches don't blend.
			# Pictures get smooth, mipmapped filtering so they don't shimmer from afar.
			if texture and texture.get_width() <= 64:
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			else:
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			# Alpha-blended surfaces sort badly on opaque furniture, so cut out plant leaves via alpha scissor,
			# EXCEPT genuine glass materials (`glass_whiteline` on display cabinets/glassware), which stay see-through.
			if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				if is_real_glass_tex:
					mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					if mat.albedo_texture == null:
						mat.albedo_color.a = clampf(mat.albedo_color.a, 0.18, 0.34)
				else:
					mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					mat.alpha_scissor_threshold = 0.5
			mat.cull_mode = BaseMaterial3D.CULL_BACK if watertight else BaseMaterial3D.CULL_DISABLED
			if is_dome:   # an outdoor room's sky: its picture's colours, with no sun on it
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			mat.metallic = 0.0
			mat.roughness = 1.0
			_flat_mats[cache_key] = mat
		mi.set_surface_override_material(i, mat)


# Two kinds of collision. Hands feel the exact shape of everything (layer HAND_WORLD). The body is kept
# cheap: walls, floors and ceilings keep their exact shape, each piece of furniture is one box on the
# FURNITURE layer (see Player's leaning), and flat things you walk over get nothing.
func _add_collision(mi: MeshInstance3D) -> void:
	var info := extras(mi)
	var kind: String = info.get("kind", "prop")
	if kind == "sky" or info.get("decoration", false):
		return
	if info.has("hinge") or info.has("slide") or info.has("spin") or info.has("swings") or info.has("cloth") or _loose(info):   # a door, a drawer, a wheel, a hanging lamp, a curtain or a loose thing has a body of its own
		return
	var on := extras(mi.get_parent())
	if kind == "part" and (on.has("swings") or on.has("spin") or on.has("hinge") or _loose(on)):   # it rides on a thing that moves: that thing's body takes its shape (a mobile's hanging sun, a door's knob)
		return
	if info.get("tag", "") == "moves":   # a knob or button: solid to hands, and it carries its shape as it moves
		var moving := _static_body(mi, Layers.HAND_WORLD, false)
		moving.add_child(_shape(mi.mesh.create_convex_shape()))
		return
	if info.has("ramp"):   # a flight of stairs: the body walks up a slope over the steps' noses. Hands and things feel the steps
		var c: Array[Vector3] = []   # four corners of one side (foot, top, the end of the level stretch, under the top), then of the other
		for i in range(0, info.ramp.size(), 3):
			c.append(Vector3(info.ramp[i], info.ramp[i + 2], -info.ramp[i + 1]))   # Blender's axes (z up) to Godot's
		var slope := ConcavePolygonShape3D.new()   # exact faces: a convex shape's rounded edges catch the feet
		slope.backface_collision = true
		slope.set_faces(PackedVector3Array([c[0], c[1], c[5], c[0], c[5], c[4], c[1], c[2], c[6], c[1], c[6], c[5],   # the slope, the level stretch
				c[0], c[1], c[3], c[4], c[5], c[7], c[3], c[1], c[5], c[3], c[5], c[7]]))                             # its two sides, its back
		_static_body(mi, Layers.STEPS, true).add_child(_shape(slope))
		var foot := mi.global_transform * c[0]
		var top := mi.global_transform * c[1]
		if absf(top.y) < 0.05 and foot.y < -1.0:   # it comes up to the ground floor from below: a basement's stairs
			var well := Rect2(Vector2(top.x, top.z), Vector2.ZERO)
			for i in [0, 1, 4, 5]:
				var corner := mi.global_transform * c[i]
				well = well.expand(Vector2(corner.x, corner.z))
			_wells.append(well)
			var drop := top.y - foot.y
			if drop > 2.2:   # solid subfloor backing under the lidded ground floor over the deep foot of the stairs
				var s0 := clampf(2.10 / drop, 0.0, 0.95)
				var p_init := mi.global_transform * c[1].lerp(c[0], s0)
				var lid_rect := Rect2(Vector2(p_init.x, p_init.z), Vector2.ZERO)
				for pt_v: Vector3 in [c[1].lerp(c[0], s0), c[5].lerp(c[4], s0), c[0], c[4]]:
					var wp := mi.global_transform * pt_v
					lid_rect = lid_rect.expand(Vector2(wp.x, wp.z))
				if lid_rect.size.x > 0.05 and lid_rect.size.y > 0.05:
					var sub := StaticBody3D.new()
					sub.set_meta("safety_ground", true)
					sub.collision_layer = Layers.WORLD
					var sub_box := BoxShape3D.new()
					sub_box.size = Vector3(lid_rect.size.x, 0.18, lid_rect.size.y)
					var sub_cs := _shape(sub_box)
					sub_cs.position = Vector3(lid_rect.get_center().x, top.y - 0.09, lid_rect.get_center().y)
					sub.add_child(sub_cs)
					_solids.add_child(sub)
	var exact_faces := PackedVector3Array()
	if info.get("closed", false):   # a shut box: a hand that got inside its hollow shell would be trapped there
		_static_body(mi, Layers.HAND_WORLD, true).add_child(_box(mi))
	else:
		exact_faces = mi.mesh.get_faces()
		var exact := ConcavePolygonShape3D.new()
		exact.backface_collision = true
		exact.set_faces(exact_faces)
		_static_body(mi, Layers.HAND_WORLD, true).add_child(_shape(exact))
	if kind == "part" or kind == "trim" or info.get("climb", false) or not info.get("solid", true):
		return
	if kind in ["wall", "floor", "ceiling", "beyond"]:
		var world_shape := ConcavePolygonShape3D.new()
		world_shape.set_faces(exact_faces if not exact_faces.is_empty() else mi.mesh.get_faces())
		_static_body(mi, Layers.WORLD, true).add_child(_shape(world_shape))
	else:
		_static_body(mi, Layers.FURNITURE, true).add_child(_box(mi))


func _static_body(mi: MeshInstance3D, layer: int, in_solids: bool) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	b.set_meta("prop", mi)   # so a thing that strikes it can tell its behaviour (Holdable.strike)
	if in_solids:
		_solids.add_child(b)
		b.global_transform = mi.global_transform
	else:
		mi.add_child(b)
	return b


func _box(mi: MeshInstance3D) -> CollisionShape3D:   # one box around the whole mesh
	var box := BoxShape3D.new()
	box.size = mi.mesh.get_aabb().size
	var shape := _shape(box)
	shape.position = mi.mesh.get_aabb().get_center()
	return shape


func _shape(shape: Shape3D) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.shape = shape
	return c


# An outdoor room a step or two below the house (the front porch's lawn, down its front steps) has its
# own ground. The slab under the house is left open over it, as over a basement's stairs, so you stand
# on that ground and not on the slab. The slab's edge round it, a step high, keeps you in the yard.
func _step_down(layout: Dictionary) -> void:
	var grounds: Dictionary = layout.get("yards", layout.get("rooms", {}))   # a yard's own ground; its room box reaches further, for the eye
	var boxes: Array = grounds.values()
	for more: Array in layout.get("also", {}).values():   # and more of a yard's ground beside it (outdoors.also: a driveway)
		boxes += more
	for b: Array in boxes:   # Godot's low and high corners: [x, floor, z]
		if b[0][1] < -0.05 and b[0][1] > -1.0:
			_lawns.append(Rect2(Vector2(b[0][0], b[0][2]), Vector2(b[1][0] - b[0][0], b[1][2] - b[0][2])))


# Attaches universal Simpsons cartoon glass streaks + 3D Stereoscopic Interior Mapping quads to every
# window opening across every building, plus cartoon glass streaks on unbacked exterior facade windows.
func _setup_window_panes(layout: Dictionary) -> void:
	if window_glass_shader == null:
		return
	var img_cache := {}
	var rooms_layout: Dictionary = layout.get("rooms", {})
	var streak_idx := 0
	var markers: Array[Node3D] = []
	for yard: String in _yards:
		var exterior := get_node_or_null(NodePath(yard))
		if exterior:
			for marker in exterior.get_children():
				if extras(marker).has("bay_light"):
					markers.append(marker)
	for child in get_children():
		if not (child is Node3D) or child == _solids or child == view or child == walls or child in behaviours:
			continue
		var room_node := child as Node3D
		var rname := String(room_node.name)
		if rname.begins_with("Ink ") or rname == "ShaderWarmup":
			continue
		if rname == "moes" or rname in layout.get("town_rooms", []):
			# These panes are fixed glass batched with the street. They have
			# their own frames and should never acquire a sliding house sash.
			continue
		if _yards.has(rname):
			var yard_mid := room_node.global_position
			if rooms_layout.has(rname):
				var yb: Array = rooms_layout[rname]
				yard_mid = (Vector3(yb[0][0], yb[0][1], yb[0][2]) + Vector3(yb[1][0], yb[1][1], yb[1][2])) * 0.5
			for gmi: MeshInstance3D in room_node.find_children("glass *", "MeshInstance3D", true, false):
				if gmi.mesh == null or extras(gmi).get("kind", "") != "sky":
					continue
				var wb := gmi.global_transform * gmi.mesh.get_aabb()
				var g_axis := 0 if wb.size.x < wb.size.z else 2
				var g_pw := wb.size.z if g_axis == 0 else wb.size.x
				var g_ph := wb.size.y
				var g_sign := 1.0 if yard_mid[g_axis] >= wb.get_center()[g_axis] else -1.0
				var g_out := Vector3(g_sign, 0.0, 0.0) if g_axis == 0 else Vector3(0.0, 0.0, g_sign)
				var g_surf := MeshInstance3D.new()
				g_surf.name = "pane_surface"
				g_surf.set_meta("no_ink", true)
				var g_qm := QuadMesh.new()
				g_qm.size = Vector2(g_pw, g_ph)
				g_surf.mesh = g_qm
				var g_sm := ShaderMaterial.new()
				g_sm.shader = window_glass_shader
				g_sm.set_shader_parameter("pane_size", Vector2(g_pw, g_ph))
				g_sm.set_shader_parameter("pane_center", wb.get_center())
				g_sm.set_shader_parameter("pane_outward", g_out)
				g_sm.set_shader_parameter("draw_streaks", 1.0)
				g_sm.set_shader_parameter("streak_seed", float(streak_idx) * 1.37)
				g_sm.set_shader_parameter("has_interior", 0.0)
				g_surf.material_override = g_sm
				room_node.add_child(g_surf)
				g_surf.global_transform = Transform3D(Basis.looking_at(-g_out, Vector3.UP), wb.get_center() + g_out * 0.012)
				streak_idx += 1
			continue

		# Indoor room: gather room AABB, shell palette colours, and top 4 hero furniture silhouette blocks.
		var pane_nodes: Array[Node3D] = []
		for n: Node3D in room_node.find_children("*", "Node3D", true, false):
			if not extras(n).get("pane", []).is_empty():
				pane_nodes.append(n)
		if pane_nodes.is_empty():
			continue

		var room_box := AABB()
		var has_rbox := false
		if rooms_layout.has(rname):
			var rb: Array = rooms_layout[rname]
			var p0 := Vector3(rb[0][0], rb[0][1], rb[0][2])
			var p1 := Vector3(rb[1][0], rb[1][1], rb[1][2])
			room_box = AABB(p0, p1 - p0)
			has_rbox = true

		var wall_col := Color("#E98FB0")
		var skirt_col := Color("#C96A93")
		var floor_col := Color("#2F8C74")
		var ceil_col := Color("#F3B9CC")
		var skirt_h := 0.10
		var got_wall := false
		var got_skirt := false
		var got_floor := false
		var got_ceil := false
		var furn_candidates: Array = []

		for mi: MeshInstance3D in room_node.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or mi.material_override == ink_material or mi.material_override == line_material:
				continue
			var info := extras(mi)
			var kind := String(info.get("kind", "prop"))
			var wb := mi.global_transform * mi.mesh.get_aabb()
			if not has_rbox and kind in ["wall", "floor", "ceiling"]:
				room_box = wb if room_box.size == Vector3.ZERO else room_box.merge(wb)
			var mlow := String(mi.name).to_lower()
			var c := _sample_mesh_colour(mi, img_cache)
			if kind == "wall" and not got_wall:
				wall_col = c
				got_wall = true
			elif kind == "floor" and not got_floor and not mlow.begins_with("threshold"):
				floor_col = c
				got_floor = true
			elif kind == "ceiling" and not got_ceil:
				ceil_col = c
				got_ceil = true
			elif "skirting" in mlow and not got_skirt:
				skirt_col = c
				skirt_h = clampf(wb.size.y, 0.06, 0.22)
				got_skirt = true
			elif kind == "prop" and not bool(info.get("dome", false)) and not _all_surfaces_transparent(mi):
				if "window" in mlow or "curtain" in mlow or "rug" in mlow or "carpet" in mlow or "outlet" in mlow or "switch" in mlow:
					continue
				var vol := wb.get_volume()
				if vol >= 0.035 and maxf(wb.size.x, maxf(wb.size.y, wb.size.z)) >= 0.35:
					furn_candidates.append({"box": wb, "vol": vol, "col": c})

		if not got_skirt:
			skirt_col = wall_col.darkened(0.16)
		furn_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.vol) > float(b.vol))
		var furn_mins := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
		var furn_maxs := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
		var furn_cols := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
		var picked_centers: Array[Vector3] = []
		var fcount := 0
		for cand: Dictionary in furn_candidates:
			if fcount >= 4:
				break
			var cb: AABB = cand.box
			if room_box.size != Vector3.ZERO:
				cb = cb.intersection(room_box)
			if cb.get_volume() < 0.025:
				continue
			var cc := cb.get_center()
			if picked_centers.any(func(pc: Vector3) -> bool: return pc.distance_to(cc) < 0.38):
				continue
			picked_centers.append(cc)
			furn_mins[fcount] = cb.position
			furn_maxs[fcount] = cb.end
			var col_c: Color = cand.col
			furn_cols[fcount] = Vector3(col_c.r, col_c.g, col_c.b)
			fcount += 1

		for pnode: Node3D in pane_nodes:
			var pane: Array = extras(pnode).get("pane", [])
			var psize := Vector3(float(pane[0]), float(pane[1]), float(pane[2]))
			var axis := 0 if psize.x < psize.z else 2
			var pw := psize.z if axis == 0 else psize.x
			var ph := psize.y
			var pcenter := pnode.global_position
			var rmid := room_box.get_center() if room_box.size != Vector3.ZERO else room_node.global_position
			var out_s := 1.0 if pcenter[axis] >= rmid[axis] else -1.0
			var outward := Vector3(out_s, 0.0, 0.0) if axis == 0 else Vector3(0.0, 0.0, out_s)
			var probe := AABB(pcenter - psize * 0.5, psize).grow(0.26)
			var has_prop_streaks := false
			for fmi: MeshInstance3D in room_node.find_children("*window frame*", "MeshInstance3D", true, false):
				if fmi.mesh == null or not probe.intersects(fmi.global_transform * fmi.mesh.get_aabb()):
					continue
				for s in fmi.mesh.get_surface_count():
					var fmat := fmi.get_surface_override_material(s) as BaseMaterial3D
					if fmat == null:
						fmat = fmi.mesh.surface_get_material(s) as BaseMaterial3D
					if fmat != null and fmat.albedo_texture != null:
						has_prop_streaks = true
						break
				if has_prop_streaks:
					break

			var surf := MeshInstance3D.new()
			surf.name = "pane_surface"
			surf.set_meta("no_ink", true)
			surf.set_meta("window_pane", true)
			var qm := QuadMesh.new()
			qm.size = Vector2(pw, ph)
			surf.mesh = qm
			var sm := ShaderMaterial.new()
			sm.shader = window_glass_shader
			sm.set_shader_parameter("tint", Color.WHITE)
			sm.set_shader_parameter("pane_size", Vector2(pw, ph))
			sm.set_shader_parameter("pane_center", pcenter)
			sm.set_shader_parameter("street", layout.has("town_rooms"))
			sm.set_shader_parameter("pane_outward", outward)
			sm.set_shader_parameter("draw_streaks", 0.0 if has_prop_streaks else 1.0)
			sm.set_shader_parameter("streak_seed", float(streak_idx) * 1.73)
			sm.set_shader_parameter("has_interior", 1.0 if room_box.size != Vector3.ZERO else 0.0)
			sm.set_shader_parameter("room_min", room_box.position)
			sm.set_shader_parameter("room_max", room_box.end)
			sm.set_shader_parameter("skirting_h", skirt_h)
			sm.set_shader_parameter("wall_col", wall_col)
			sm.set_shader_parameter("skirt_col", skirt_col)
			sm.set_shader_parameter("floor_col", floor_col)
			sm.set_shader_parameter("ceil_col", ceil_col)
			sm.set_shader_parameter("furn_count", fcount)
			sm.set_shader_parameter("furn_min", furn_mins)
			sm.set_shader_parameter("furn_max", furn_maxs)
			sm.set_shader_parameter("furn_col", furn_cols)
			surf.material_override = sm
			if not _window_paints.has(room_node):
				_window_paints[room_node] = []
			_window_paints[room_node].append(sm)
			pnode.add_child(surf)
			surf.global_transform = Transform3D(Basis.looking_at(-outward, Vector3.UP), pcenter)
			var lights := BayWindow.lights_at(surf, markers)
			if lights.is_empty():
				var sash := preload("res://lib/window_sash.gd").new()
				sash.build(surf, rname, walls)
				sashes.append(sash)
				openable_windows.append(sash)
			else:
				var bay := BayWindow.new()
				bay.fit(surf, lights, rname, self, _window_paints[room_node])
				bays.append(bay)
				openable_windows.append_array(bay.leaves)
			streak_idx += 1


static func _sample_mesh_colour(mi: MeshInstance3D, img_cache: Dictionary) -> Color:
	if mi.mesh == null or mi.mesh.get_surface_count() == 0:
		return Color(0.75, 0.72, 0.70)
	var mat := mi.material_override as BaseMaterial3D
	if mat == null:
		mat = mi.get_surface_override_material(0) as BaseMaterial3D
	if mat == null:
		mat = mi.mesh.surface_get_material(0) as BaseMaterial3D
	if mat == null:
		return Color(0.75, 0.72, 0.70)
	var base := mat.albedo_color
	var tex := mat.albedo_texture
	if tex == null:
		return Color(base.r, base.g, base.b, 1.0)
	var img: Image = img_cache.get(tex)
	if img == null:
		img = tex.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			img_cache[tex] = img
	if img == null or img.is_empty():
		return Color(base.r, base.g, base.b, 1.0)
	if mi.mesh is ArrayMesh:
		var arr := (mi.mesh as ArrayMesh).surface_get_arrays(0)
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr.size() > Mesh.ARRAY_TEX_UV and arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		if not uvs.is_empty():
			var acc := Color(0, 0, 0, 0)
			var samples := mini(uvs.size(), 12)
			var step := maxi(1, uvs.size() / samples)
			var count := 0
			var w := img.get_width()
			var h := img.get_height()
			for idx in range(0, uvs.size(), step):
				if count >= samples:
					break
				var uv := uvs[idx]
				var px := clampi(int(fposmod(uv.x, 1.0) * float(w)), 0, w - 1)
				var py := clampi(int(fposmod(uv.y, 1.0) * float(h)), 0, h - 1)
				var pc := img.get_pixel(px, py)
				acc += pc
				count += 1
			if count > 0:
				acc /= float(count)
				return Color(acc.r * base.r, acc.g * base.g, acc.b * base.b, 1.0)
	var mid := img.get_pixel(img.get_width() / 2, img.get_height() / 2)
	return Color(mid.r * base.r, mid.g * base.g, mid.b * base.b, 1.0)


# C++ hardware distance culling (GeometryInstance3D.visibility_range_end) for small interior clutter and
# distant prop 3x outlines, so looking across multi-room arches or mid-distance windows sheds tiny clutter
# and sub-pixel outline shimmer before draw calls are even submitted to GLES3. These are the distances at
# distance_lod 1. The benchmark can vary this once the batches have been built.
func _apply_distance_lod() -> void:
	var pc := OS.has_feature("pc")
	for child in get_children():
		if not (child is Node3D) or child == _solids or child == view or child == walls:
			continue
		var room_node := child as Node3D
		var rname := String(room_node.name)
		if rname.begins_with("Ink ") or rname == "ShaderWarmup":
			continue
		for mi: MeshInstance3D in room_node.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or mi.material_override == ink_material or mi.material_override == line_material:
				continue
			if mi.material_override is ShaderMaterial or mi.get_meta("no_ink", false) or mi.get_meta("window_pane", false) or mi.extra_cull_margin > 2.0:
				continue
			var info := extras(mi)
			var kind := String(info.get("kind", "prop"))
			if kind in ["wall", "floor", "ceiling", "beyond", "trim", "sky"] or bool(info.get("dome", false)):
				continue
			if info.has("door") or info.has("portal_key"):
				continue
			var diag := mi.mesh.get_aabb().size.length()
			if diag <= 0.001 or diag >= 1.15:
				continue
			var roams := _loose(info)
			var mesh_end := 0.0
			var outline_end := 0.0
			if diag < 0.22:
				mesh_end = 14.0 if roams else 7.5
				outline_end = 5.5
			elif diag < 0.55:
				mesh_end = 16.0 if roams else 12.5
				outline_end = 8.5
			else:
				mesh_end = 0.0
				outline_end = 14.0
			# PC rooms can show a whole corridor. A visible prop should survive
			# the trip through it. Keep the existing distances for mobile.
			if pc:
				if mesh_end > 0.0:
					# Keep the fade beyond a 16 m sightline even at .8.
					mesh_end = 26.0 + diag * 16.0
					# Layered solids cannot alpha-fade. Let them recede to a
					# few pixels before culling, still subject to room visibility.
					if mi.mesh.get_surface_count() > 1:
						mesh_end = maxf(mesh_end, diag * 128.0)
				# Start thinning where the old outline would have vanished.
				outline_end *= 2.0
			# Keep the entry hardware and the mailbox lid with their
			# frames across the street. Only the fine outlines fall away.
			if rname == "front-hall" and extras(mi.get_parent()).get("entrance", false):
				mesh_end = 0.0
			if rname == "front-porch":
				var parent := mi.get_parent()
				if info.get("behaviour") == "doorbell" or extras(parent).get("behaviour") == "doorbell" \
						or parent.name == &"mailbox" or parent.name == &"moving mailbox flag":
					mesh_end = 0.0
			if info.has("wheel"):
				mesh_end = 0.0   # a wheel is seen as far off as the prop it carries
			# A fixed mesh without its own silhouette is inked in the room bake.
			# It must stay with that ink or we leave a floating outline behind.
			var own_ink := false
			for sub in mi.get_children():
				if sub is MeshInstance3D and (sub.material_override == ink_material or sub.material_override == line_material):
					own_ink = own_ink or sub.material_override == ink_material
					sub.visibility_range_end = outline_end
					_distance_lod.append([sub, outline_end])
					if pc:
						_range_ink(sub, outline_end)
			if mesh_end > 0.0 and own_ink:
				mi.visibility_range_end = mesh_end
				_distance_lod.append([mi, mesh_end])


# The Compatibility renderer has very little space for per-instance
# uniforms. Three pairs of paints cover the whole house. Assign them at
# the renderer so behaviours can still recognise the original ink nodes
# by material_override, just as they do for merged geometry.
func _range_ink(part: MeshInstance3D, reach: float) -> void:
	if not _ink_ranges.has(reach):
		_ink_ranges[reach] = [ink_material.duplicate(), line_material.duplicate()]
	var brush: ShaderMaterial = _ink_ranges[reach][int(part.material_override == line_material)]
	RenderingServer.instance_geometry_set_material_override(part.get_instance(), brush.get_rid())


# How far the small props and outlines _apply_distance_lod picks out are drawn (distance_lod): 1 as it set them,
# 2 twice as far, 0 at any distance. The house sets its own once built; the benchmark tour's detail levels change
# it (tests/bench.gd). What it picked out was kept out of the room's StaticBatch, so with 0 those meshes are each
# still drawn on their own.
func set_distance_lod(scale: float) -> void:
	distance_lod = scale
	for distance: float in _ink_ranges:
		for paint: ShaderMaterial in _ink_ranges[distance]:
			paint.set_shader_parameter("ink_end", distance * scale)
	var fade := OS.has_feature("pc") and RenderingServer.get_current_rendering_method() == "forward_plus"
	for pair: Array in _distance_lod:
		if is_instance_valid(pair[0]):
			var part := pair[0] as MeshInstance3D
			var reach: float = pair[1] * scale
			part.visibility_range_end = reach
			if not fade or part.material_override == ink_material or part.material_override == line_material:
				continue
			# Alpha sorting can put a book's pages in front of its cover.
			# Keep the depth test and use the margin for hysteresis instead.
			if part.mesh and part.mesh.get_surface_count() > 1:
				part.visibility_range_end_margin = minf(2.0, reach * .05)
				part.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			else:
				part.visibility_range_end_margin = minf(8.0, reach * .2)
				part.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


func _crown_paint() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/tree_wind.gdshader")
	material.set_shader_parameter("tint", Color.WHITE)
	return material


# Each room's still, plain-painted meshes are merged into one StaticBatch: a draw call for each paint, not
# for each mesh. Things at a doorway go in too. The batch spans its room, so RoomView puts it in every
# doorway group of the room, and a shut door's doorway draws it whole, hidden behind the door. Keeping
# doorway things out of the batch saved nothing there and cost every open room draw calls: about 8% more
# on the benchmark tour, measured.
func _batch_static_rooms() -> void:
	for child in get_children():
		if not (child is Node3D) or get_node_or_null("Ink " + String(child.name)) == null:
			continue
		var room_node := child as Node3D
		var room_inv := room_node.global_transform.affine_inverse()
		var merged_sources: Array[MeshInstance3D] = []
		var crowns := {}
		for tree: Dictionary in layout.get("leaf_yards", {}).get(String(room_node.name), {}).get("trees", []):
			crowns[tree.name] = true
		var buckets := {}
		var bucket_order: Array[String] = []
		for mi: MeshInstance3D in room_node.find_children("*", "MeshInstance3D", true, false):
			if mi.owner != room_node or not mi.visible or mi.mesh == null or mi.mesh.get_surface_count() == 0:
				continue
			if (mi.layers & 1) == 0 or mi.material_override != null or mi.visibility_range_end != 0.0:
				continue
			if mi.get_meta("window_pane", false) or mi.get_meta("no_ink", false):
				continue
			if not _can_batch_static_mesh(mi, room_node):
				continue
			var surf_mats := _batch_surface_materials(mi)
			if surf_mats.is_empty():
				continue
			merged_sources.append(mi)
			var local_xf := room_inv * mi.global_transform
			if extras(mi).get("kind", "") == "ceiling":
				# 2 mm into the walls: edge to edge, the sky shone through the seam as single white dots
				var sheet := local_xf * mi.get_aabb()
				var over := Vector3(1.0 + .004 / sheet.size.x, 1.0, 1.0 + .004 / sheet.size.z)
				local_xf = Transform3D(Basis.from_scale(over), sheet.get_center() * (Vector3.ONE - over)) * local_xf
			var norm_xf := local_xf.basis.inverse().transposed()
			for s in mi.mesh.get_surface_count():
				var bm: StandardMaterial3D = surf_mats[s]
				var arrays := mi.mesh.surface_get_arrays(s)
				var src_verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				if src_verts.is_empty():
					continue
				var tex: Texture2D = bm.albedo_texture
				var tex_id := tex.get_instance_id() if tex != null else 0
				var use_vcol := tex == null or not bm.albedo_color.is_equal_approx(Color.WHITE)
				var bkey := "%d:%d:%d" % [tex_id, int(bm.cull_mode), 1 if use_vcol else 0]
				var crown := tex == null and not crowns.is_empty() and crowns.has(String(mi.name))
				if Settings.pc_detail and (crown or mi.get_meta("pc_canopy", false)):
					# The hedge and tree tips bend together. Only the trees change paint.
					bkey = "canopy"
				if not buckets.has(bkey):
					buckets[bkey] = {
						"tex": tex,
						"cull": bm.cull_mode,
						"use_vcol": use_vcol,
						"filter": bm.texture_filter,
						"verts": PackedVector3Array(),
						"norms": PackedVector3Array(),
						"uvs": PackedVector2Array(),
						"cols": PackedColorArray(),
						"idx": PackedInt32Array(),
						"stuff": PackedFloat32Array(),
					}
					bucket_order.append(bkey)
				var bucket: Dictionary = buckets[bkey]
				var b_verts: PackedVector3Array = bucket.verts
				var b_norms: PackedVector3Array = bucket.norms
				var b_uvs: PackedVector2Array = bucket.uvs
				var b_cols: PackedColorArray = bucket.cols
				var b_idx: PackedInt32Array = bucket.idx
				var base := b_verts.size()
				var src_norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				var src_uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
				var src_cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
				var src_idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var tint_col := bm.albedo_color
				var linear := bm.vertex_color_use_as_albedo and not bm.vertex_color_is_srgb   # a prop drawn for the PC
				# Keep just the colour ranges of the trees. The rest of the yard
				# stays in the same draw when autumn changes their leaves.
				if crown:
					if not bucket.has("crowns"):
						bucket.crowns = []
					bucket.crowns.append([String(mi.name), s, base, src_verts.size(), tint_col])
				for vi in src_verts.size():
					b_verts.append(local_xf * src_verts[vi])
					var n := (norm_xf * src_norms[vi]).normalized() if vi < src_norms.size() else Vector3.UP
					b_norms.append(n)
					if tex != null:
						b_uvs.append(src_uvs[vi] if vi < src_uvs.size() else Vector2.ZERO)
					if use_vcol:
						var own := src_cols[vi] if vi < src_cols.size() else Color.WHITE
						b_cols.append((own.linear_to_srgb() if linear else own) * tint_col)
				if not src_idx.is_empty():
					for ii in src_idx:
						b_idx.append(base + ii)
				else:
					for vi in src_verts.size():
						b_idx.append(base + vi)
				if Settings.pc_detail:
					var b_stuff: PackedFloat32Array = bucket.stuff
					if arrays[Mesh.ARRAY_CUSTOM0] != null:
						b_stuff.append_array(arrays[Mesh.ARRAY_CUSTOM0])
					b_stuff.resize(b_verts.size() * 4)   # nothing to show: zeros
					bucket.stuff = b_stuff
				bucket.verts = b_verts
				bucket.norms = b_norms
				bucket.uvs = b_uvs
				bucket.cols = b_cols
				bucket.idx = b_idx
		if bucket_order.is_empty():
			continue
		var batch_mesh := ArrayMesh.new()
		var batch_mats: Array[Material] = []
		for bkey in bucket_order:
			var bucket: Dictionary = buckets[bkey]
			var b_verts: PackedVector3Array = bucket.verts
			if b_verts.is_empty():
				continue
			var out_arr := []
			out_arr.resize(Mesh.ARRAY_MAX)
			out_arr[Mesh.ARRAY_VERTEX] = b_verts
			out_arr[Mesh.ARRAY_NORMAL] = bucket.norms
			out_arr[Mesh.ARRAY_INDEX] = bucket.idx
			if bucket.tex != null:
				out_arr[Mesh.ARRAY_TEX_UV] = bucket.uvs
			if bucket.use_vcol:
				out_arr[Mesh.ARRAY_COLOR] = bucket.cols
			var flags := 0
			if bucket.has("crowns"):
				flags = Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE
				# One [surface, spans] entry per bucket that holds crowns: two buckets (a different cull mode,
				# say) each keep theirs, rather than the second overwriting the first and leaving trees green.
				var crown_surfaces: Array = batch_mesh.get_meta("crowns", [])
				crown_surfaces.append([batch_mesh.get_surface_count(), bucket.crowns])
				batch_mesh.set_meta("crowns", crown_surfaces)
			elif Settings.pc_detail:
				out_arr[Mesh.ARRAY_CUSTOM0] = bucket.stuff
				flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			batch_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arr, [], {}, flags)
			if Settings.pc_detail and bucket.has("crowns"):
				var leaves := _crown_paint()
				crown_materials.append(leaves)
				batch_mats.append(leaves)
				continue
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color.WHITE
			bmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			bmat.roughness = 1.0
			bmat.metallic = 0.0
			bmat.cull_mode = bucket.cull
			if bucket.use_vcol:
				bmat.vertex_color_use_as_albedo = true
				bmat.vertex_color_is_srgb = true
			if bucket.tex != null:
				bmat.albedo_texture = bucket.tex
				bmat.texture_filter = bucket.filter
			batch_mats.append(bmat)
		if batch_mesh.get_surface_count() == 0:
			continue
		var batch_mi := MeshInstance3D.new()
		batch_mi.name = "StaticBatch"
		if _yards.has(String(room_node.name)):
			batch_mi.layers |= YARD_SURFACE
		batch_mi.set_meta("no_ink", true)
		# Thin, one-sided walls must block the sun from outside as well as inside.
		batch_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if Settings.pc_detail else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch_mi.mesh = batch_mesh
		for s in batch_mats.size():
			batch_mi.set_surface_override_material(s, batch_mats[s])
		room_node.add_child(batch_mi)
		for mi: MeshInstance3D in merged_sources:
			RenderingServer.instance_set_base(mi.get_instance(), RID())
			mi.set_meta("batched", true)   # drawn by the batch now: a mirror reflects the batch, not it (behaviours/mirror.gd)


func _can_batch_static_mesh(mi: MeshInstance3D, room_node: Node3D) -> bool:
	for child in mi.get_children():
		if child is MeshInstance3D and (child.material_override == ink_material or child.material_override == line_material):
			return false
	var cur: Node = mi
	while cur != null and cur != room_node:
		var cname := String(cur.name)
		if cname.to_lower() == "fireplace" or cname.begins_with("moving "):
			return false
		if cur.has_meta("behaviour") or cur.has_meta("holdable") or cur.has_meta("push_button") or cur.get_meta("no_batch", false):
			return false
		var info := extras(cur)
		if info.has("behaviour") or info.has("door") or info.has("portal_key") or info.has("hinge") or info.has("slide") or info.has("spin") or info.has("knob") or info.has("knocker") or info.has("button") or info.has("cloth") or info.has("swings") or info.has("climb") or _loose(info):
			return false
		var tag := String(info.get("tag", ""))
		var kind := String(info.get("kind", "prop"))
		if tag == "moves" or kind == "sky" or bool(info.get("dome", false)):
			return false
		cur = cur.get_parent()
	return true


func _batch_surface_materials(mi: MeshInstance3D) -> Array[StandardMaterial3D]:
	var mats: Array[StandardMaterial3D] = []
	for s in mi.mesh.get_surface_count():
		var mat := mi.get_surface_override_material(s)
		if mat == null:
			mat = mi.mesh.surface_get_material(s)
		if not (mat is StandardMaterial3D):
			return []
		var bm := mat as StandardMaterial3D
		if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or bm.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL or bm.emission_enabled:
			return []
		if not bm.uv1_scale.is_equal_approx(Vector3.ONE) or not bm.uv1_offset.is_equal_approx(Vector3.ZERO):
			return []
		mats.append(bm)
	return mats


# A window's sky panel stands just outside the house wall, so you can't see out past it. Where a yard
# is out there (the front porch), the yard's own glass in that wall is the view out, and the panel would
# stand in the yard: a blue slab on the lawn in front of the wall, whenever its room is drawn. So it is
# hidden. Only the indoor rooms' panels: the yard's glass and its sky dome stay.
func _no_skies_in_yards(layout: Dictionary) -> void:
	for yard: String in layout.get("yards", {}):
		var yard_boxes: Array[AABB] = []
		var b: Array = layout.rooms[yard]
		yard_boxes.append(AABB(Vector3(b[0][0], b[0][1], b[0][2]), Vector3(b[1][0] - b[0][0], b[1][1] - b[0][1], b[1][2] - b[0][2])).grow(0.45))
		for ab: Array in layout.get("also", {}).get(yard, []):
			yard_boxes.append(AABB(Vector3(ab[0][0], ab[0][1], ab[0][2]), Vector3(ab[1][0] - ab[0][0], ab[1][1] - ab[0][1], ab[1][2] - ab[0][2])).grow(0.45))
		for other: String in layout.rooms:
			var room := get_node_or_null(NodePath(other))
			if other == yard or room == null:
				continue
			for mi: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
				var ex := extras(mi)
				if ex.get("kind", "") != "sky" or bool(ex.get("dome", false)):
					continue
				var center := mi.global_transform * mi.get_aabb().get_center()
				for yb in yard_boxes:
					if yb.has_point(center):
						mi.visible = false
						break


# Solid ground under the whole house, level with the floor: if tracking jumps or you walk through a
# wall, you stand outside instead of falling forever. Where stairs go down to a basement it is left
# open, so you can walk down them: the slab is cut into pieces round each well.
func _ground(app: Node) -> void:
	var ground := StaticBody3D.new()
	ground.set_meta("safety_ground", true)
	ground.collision_layer = Layers.WORLD
	_solids.add_child(ground)
	var xs := [-30.0, 30.0]
	var zs := [-30.0, 30.0]
	var city := layout.has("town_rooms")
	if city:
		# The street is below the house slab. Keep the opening for the stairs. Beyond the garden the
		# town's own hills take over.
		var core: Rect2 = app.terrain.CORE.grow(0.05)   # lapped over, so nothing drops through the seam
		xs = [core.position.x, core.end.x, 0.0, 16.5]
		zs = [core.position.y, core.end.y, -4.84, 5.48]
		# A body of its own, so the car can roll over the hills and still be stopped by the slab.
		var land := StaticBody3D.new()
		land.set_meta("safety_ground", true)
		land.collision_layer = Layers.WORLD
		land.add_child(_shape(app.terrain.collider()))
		_solids.add_child(land)
		# The slope over each kerb is for feet and wheels. What you drop rolls on down into the gutter.
		var kerbs := StaticBody3D.new()
		kerbs.set_meta("safety_ground", true)
		kerbs.collision_layer = Layers.STEPS
		kerbs.add_child(_shape(app.terrain.ramps()))
		_solids.add_child(kerbs)
		app.terrain.solid = [land.get_rid(), kerbs.get_rid()]
		_net(app.terrain)
		for hole: Rect2 in layout.get("ground_holes", []):
			_wells.append(hole)
	for well: Rect2 in _wells + _lawns:
		xs.append_array([well.position.x, well.end.x])
		zs.append_array([well.position.y, well.end.y])
	xs.sort()
	zs.sort()
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var cell := Rect2(Vector2(xs[i], zs[j]), Vector2(xs[i + 1] - xs[i], zs[j + 1] - zs[j]))
			if cell.size.x < 0.001 or cell.size.y < 0.001 or _wells.any(func(w: Rect2) -> bool: return w.has_point(cell.get_center())):
				continue
			var on_lawn := _lawns.any(func(w: Rect2) -> bool: return w.has_point(cell.get_center()))
			if on_lawn and not city:
				continue
			var slab := BoxShape3D.new()
			slab.size = Vector3(cell.size.x, 1, cell.size.y)
			var shape := _shape(slab)
			shape.position = Vector3(cell.get_center().x, -0.5, cell.get_center().y)
			# In town the street, the yard and next door are one ground. The yard's own is narrower than
			# its box, and a strip of nothing beside the drive let you fall out of the world.
			if city and (on_lawn or not Rect2(0.0, -4.84, 16.5, 10.32).has_point(cell.get_center())):
				shape.position.y -= 0.34
			ground.add_child(shape)


# The hills are a skin, not a block: a spoon that lands hard can slip through. Whatever falls out of
# the town is laid back on the ground above. It costs nothing until something does.
func _net(land: RefCounted) -> void:
	var net := Area3D.new()
	net.collision_layer = 0
	net.collision_mask = Layers.ITEMS
	net.monitorable = false
	var under := BoxShape3D.new()
	under.size = Vector3(land.LIMITS.size.x, 40, land.LIMITS.size.y)
	var middle: Vector2 = land.LIMITS.get_center()
	net.add_child(_shape(under))
	net.position = Vector3(middle.x, -25, middle.y)
	_solids.add_child(net)
	net.body_entered.connect(func(thing: Node3D):
		var body := thing as RigidBody3D
		if body == null or body.freeze or land.CORE.has_point(Vector2(body.position.x, body.position.z)):
			return
		(func():
			var at := body.global_position
			body.global_transform = Transform3D(Basis(), Vector3(at.x, land.G + land.ground(at.x, at.z) + 0.02, at.z))
			body.linear_velocity = Vector3.ZERO
			body.angular_velocity = Vector3.ZERO
			body.freeze = true).call_deferred())   # as on its shelf: it lies there until a hand takes it


# Outlines, baked by tools/blender/bake_ink.py: one silhouette hull and one mesh of edge lines for the
# fixed room, and a pair of its own for everything the app can move or hide. This is the one place a
# built thing gets its outline: both are hung under it, so they turn, travel and hide with it. Which
# things have their own is the bake's rule alone (moves, own_outline and carrier there);
# tests/rooms/outlines.gd checks that nothing that moves was left in the fixed pair.
func _add_ink(scene: Node3D, folder: String) -> Node3D:
	var ink: Node3D = load(folder + "ink.glb").instantiate()
	ink.name = "Ink " + scene.name
	add_child(ink)
	for mi: MeshInstance3D in ink.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = ink_material
		ink_nodes.append(mi)
		var part_name := String(mi.name).trim_prefix("Ink ")
		if part_name != "Ink":
			var part := scene.find_child(part_name, true, false) as Node3D
			if part:
				mi.reparent(part, false)
				mi.transform = Transform3D.IDENTITY
				_add_lines(part, folder, part_name + "_")
			else:   # a stale bake: an outline with nothing to follow would stand in the room by itself
				push_error("%s: no part \"%s\" for its outline to follow. Build the room again." % [scene.name, part_name])
				ink_nodes.erase(mi)
				mi.queue_free()
	return ink


# Crease and border lines, baked as quads that the line shader widens on screen.
func _add_lines(parent: Node3D, folder: String, prefix: String) -> void:
	# The positions are float triples, as a Vector3 is laid out: read straight in, not point by point.
	var verts := FileAccess.get_file_as_bytes(folder + "lines_%spos.bin" % prefix).to_vector3_array()
	if verts.is_empty():   # a part with no sharp edges of its own
		return
	var other := FileAccess.get_file_as_bytes(folder + "lines_%sother.bin" % prefix).to_float32_array()
	var idx := FileAccess.get_file_as_bytes(folder + "lines_%sidx.bin" % prefix).to_int32_array()
	_line_mesh(parent, verts, other, idx)


# Ink for what a behaviour makes itself (a stand, a fridge's shelves, a cord, a plug, a lock slider),
# so every runtime mesh carries its own outline child and moves, turns and hides with it automatically.
# `outline` gives a mesh its dark silhouette. `box_lines` draws the twelve edges of a box in `parent`'s frame.
func outline(mi: MeshInstance3D) -> void:
	for child in mi.get_children():
		if child is MeshInstance3D and child.material_override == ink_material:
			return
	var hull := MeshInstance3D.new()
	hull.name = "InkHull"
	hull.mesh = mi.mesh
	hull.layers = mi.layers
	hull.material_override = ink_material
	var ink_w = ink_material.get_shader_parameter("ink")
	if ink_w != null:
		hull.visible = float(ink_w) > 0.0
	mi.add_child(hull)
	ink_nodes.append(hull)


func box_lines(parent: Node3D, box: AABB) -> void:
	var verts := PackedVector3Array()
	var other := PackedFloat32Array()
	var idx := PackedInt32Array()
	for i in 8:
		for axis in 3:   # each corner starts the edges that leave it along +x, +y, +z
			if i & (1 << axis):
				continue
			var a := box.position + box.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1)
			var b := a + box.size * Vector3(int(axis == 0), int(axis == 1), int(axis == 2))
			var n := verts.size()
			for corner in [[a, b, 1.0], [a, b, -1.0], [b, a, -1.0], [b, a, 1.0]]:   # as tools/blender/bake_ink.py lays them
				verts.append(corner[0])
				other.append_array([corner[1].x, corner[1].y, corner[1].z, corner[2]])
			idx.append_array([n, n + 1, n + 2, n + 1, n + 3, n + 2])
	_line_mesh(parent, verts, other, idx)


func _line_mesh(parent: Node3D, verts: PackedVector3Array, other: PackedFloat32Array, idx: PackedInt32Array) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_CUSTOM0] = other
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var node := MeshInstance3D.new()
	node.name = "Lines"
	node.mesh = mesh
	if parent is VisualInstance3D:
		node.layers = (parent as VisualInstance3D).layers
	node.material_override = line_material
	# The shader moves each corner at most 3 mm toward the eye and a pixel or two sideways: a hair of margin
	# covers that. A metre made a knob's lines count as a 2 m box, drawn even when it was behind you.
	node.extra_cull_margin = 0.02
	var line_w = line_material.get_shader_parameter("width_px")
	if line_w != null:
		node.visible = float(line_w) > 0.0
	parent.add_child(node)
	line_nodes.append(node)


# Engine-level guarantee for runtime-created meshes: any opaque, shaded MeshInstance3D added inside the
# house (either during behaviour setup() or spawned mid-game like shards, plugs, buttons or cords)
# automatically receives its own child outline attached to that MeshInstance3D unless it already has one
# or opts out (FX shaders, unshaded lights/flames, transparent glass/water, SoftBody3D cloth, or `no_ink`).
func _on_tree_node_added(node: Node) -> void:
	if node is MeshInstance3D and is_ancestor_of(node):
		_forget_paint_list(node)
		if node is SoftBody3D:
			return
		var mi := node as MeshInstance3D
		if mi.material_override == ink_material or mi.material_override == line_material:
			return
		_pending_auto_ink.append(weakref(mi))
		if not _auto_ink_queued:
			_auto_ink_queued = true
			_flush_auto_ink.call_deferred()


func _on_tree_node_removed(node: Node) -> void:
	if node is MeshInstance3D and is_ancestor_of(node):
		_forget_paint_list(node)


func _flush_auto_ink() -> void:
	_auto_ink_queued = false
	var batch := _pending_auto_ink.duplicate()
	_pending_auto_ink.clear()
	for ref: WeakRef in batch:
		var mi := ref.get_ref() as MeshInstance3D
		if mi != null:
			ensure_outline(mi)


func _auto_ink_subtree(root: Node) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		ensure_outline(mi)


# Transparent panes (such as a record player's smoked acrylic dust cover or glass windows) keep their
# crisp edge `Lines` wireframe, while clearing any baked back-face `Ink` hull triangles that would render
# as an opaque black wall behind the transparent surface.
func _suppress_transparent_ink(root: Node) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not is_instance_valid(mi) or mi.mesh == null:
			continue
		if mi.material_override == ink_material or mi.material_override == line_material:
			continue
		# One-way glass has an opaque front. Its inverted ink hull
		# would fill in the view from the clear side.
		if not _all_surfaces_transparent(mi) and not extras(mi).get("one_way", false):
			continue
		for child in mi.get_children():
			if child is MeshInstance3D and child.material_override == ink_material:
				(child as MeshInstance3D).mesh = ArrayMesh.new()


static func _all_surfaces_transparent(mi: MeshInstance3D) -> bool:
	if mi.material_override != null:
		return mi.material_override is BaseMaterial3D and (mi.material_override as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	var count := mi.mesh.get_surface_count() if mi.mesh != null else 0
	if count <= 0:
		return false
	for s in count:
		var mat: Material = mi.get_surface_override_material(s)
		if mat == null:
			mat = mi.mesh.surface_get_material(s)
		if not (mat is BaseMaterial3D) or (mat as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			return false
	return true


func ensure_outline(mi: MeshInstance3D) -> void:
	if not is_instance_valid(mi) or mi is SoftBody3D or not is_ancestor_of(mi) or mi.mesh == null:
		return
	if mi.material_override == ink_material or mi.material_override == line_material:
		return
	if (mi.layers & (1 | RoomView.INDOORS)) == 0:
		return
	if mi.owner != null and mi.owner.get_parent() == self:
		return   # built meshes from room.glb already get their baked Ink/lines in _add_ink()
	var n: Node = mi
	while n != null and n != self:
		if n.get_meta("no_ink", false):
			return
		n = n.get_parent()
	var info := extras(mi)
	if info.get("kind", "") == "sky" or bool(info.get("dome", false)):
		return
	for child in mi.get_children():
		if child is MeshInstance3D and (child.material_override == ink_material or child.material_override == line_material):
			return
	var mat: Material = mi.material_override
	if mat == null and mi.mesh.get_surface_count() > 0:
		mat = mi.get_surface_override_material(0)
		if mat == null:
			mat = mi.mesh.surface_get_material(0)
	if mat is ShaderMaterial:
		return
	if mat is BaseMaterial3D:
		var bm := mat as BaseMaterial3D
		if bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			return
		if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return
	if not (mi.mesh is ImmediateMesh) and mi.mesh.get_surface_count() > 0:
		var sz := mi.mesh.get_aabb().size
		if maxf(sz.x, maxf(sz.y, sz.z)) < 0.008 or minf(sz.x, minf(sz.y, sz.z)) < 0.0018:
			return
	outline(mi)
	if mi.mesh is BoxMesh:
		var bsz := (mi.mesh as BoxMesh).size
		if minf(bsz.x, minf(bsz.y, bsz.z)) >= 0.003:
			box_lines(mi, AABB(-bsz * 0.5, bsz))


func show_ink(silhouette: float, line_width: float) -> void:
	for n in ink_nodes:
		if is_instance_valid(n):   # an outline goes when the thing it hangs on is removed (a cloth made afresh)
			n.visible = silhouette > 0.0
	for n in line_nodes:
		if is_instance_valid(n):
			n.visible = line_width > 0.0
	ink_material.set_shader_parameter("ink", silhouette)
	line_material.set_shader_parameter("width_px", line_width)
	for paints: Array in _ink_ranges.values():
		paints[0].set_shader_parameter("ink", silhouette)
		paints[1].set_shader_parameter("width_px", line_width)


# A room's lights, off or on. No lamps are simulated: the house is drawn in flat colours, and lamps
# would shade it. With the lights off everything in the room is painted darker and a little blue, as
# rooms look by day with the lights out (and deeper at twilight or night, decision L2). Things that glow
# by themselves (the TV picture, an open fridge) add subtle local spill when a room is dark.
func light(room: Node3D, on: bool) -> void:
	_room_levels[room] = 1.0 if on else 0.0
	_refresh_room_light(room)
	lit.emit(room, on)


# A room's lights turned down: `level` 1 is full, 0 as dark as off, and between is part way. A dimmer
# knob uses it (behaviour "dimmer"). Any level above 0 counts as on, for the room's switches and lamps.
func dim(room: Node3D, level: float) -> void:
	var clamped := clampf(level, 0.0, 1.0)
	_room_levels[room] = clamped
	_refresh_room_light(room)
	lit.emit(room, clamped > 0.0)


# The supply changes independently of the switch plates and dimmers. A switch
# turned in the dark still decides what comes back when the storm passes.
var _district_available := true
var _weather_mains := true
var _weather_retry := false


func set_district(powered: bool) -> void:
	_district_available = powered
	set_mains(_weather_mains, _weather_retry)


func set_mains(powered: bool, retry := false) -> void:
	if not Settings.pc_detail:
		return
	_weather_mains = powered
	_weather_retry = retry
	powered = powered and _district_available
	# Clearing a storm during the flicker restores the motors even though the lights are already on.
	var stable := powered and not retry
	var lamps_changed := mains_on != powered
	var devices_changed := appliances_on != stable
	if not lamps_changed and not devices_changed:
		return
	mains_on = powered
	appliances_on = stable
	_changing_mains = true
	if lamps_changed:
		mains_changed.emit(powered)
	if devices_changed:
		appliance_power_changed.emit(stable)
	_changing_mains = false
	# Update visible surfaces together, including the windows of distant rooms.
	# The normal daylight queue can catch the rest up one room per frame.
	_repaint_queue.clear()
	for key: String in view.rooms:
		var room := get_node_or_null(key) as Node3D
		if room == null:
			continue
		if not view.on or view.drawn.is_empty() or view.drawn.has("room " + key):
			_refresh_room_light(room)
		else:
			if _window_paints.has(room):
				_refresh_room_light(room, true)
			_repaint_queue.append(room)


# Switches the whole house between Day, Twilight, Night, Local time, 15m cycle, or an explicit numeric hour.
func set_time_of_day(mode: String, spread_hidden := false) -> Color:
	if mode.is_valid_float():
		time_of_day = "custom"
		solar_hour = fposmod(float(mode), 24.0)
	elif mode == "local":
		time_of_day = "local"
		solar_hour = _clock_hour()
	elif mode == "cycle":
		time_of_day = "cycle"
	elif mode == "twilight":
		time_of_day = "twilight"
		solar_hour = 18.6
	elif mode == "night":
		time_of_day = "night"
		solar_hour = 23.2
	else:
		time_of_day = "day"
		solar_hour = 13.2
	_cycle_accum = 0.0
	return _apply_solar_hour(true, spread_hidden and view.on and not view.drawn.is_empty())


# The house's one time: {"hour": 0-23, "minute": 0-59, "second": 0-59}. Every clock in the house shows
# it (the clocks with hands, the alarm clock, the microwave), and so does the sky when Time of day is
# "local". It is the real time where you are, until a clock is set.
func time_dict() -> Dictionary:
	var real := Time.get_time_dict_from_system()
	var s := posmod(int(real.hour) * 3600 + int(real.minute) * 60 + int(real.second) + _clock_ahead, 86400)
	return {"hour": s / 3600, "minute": s / 60 % 60, "second": s % 60}


# Setting one clock sets them all: the house's time is now this, and runs on from here. "Tidy the room"
# puts it back to the real time.
func set_time(hour: int, minute: int, second := 0) -> void:
	var real := Time.get_time_dict_from_system()
	_clock_ahead = posmod(hour * 3600 + minute * 60 + second - int(real.hour) * 3600 - int(real.minute) * 60 - int(real.second), 86400)
	_time_was_set()


func _time_was_set() -> void:
	time_set.emit()
	if time_of_day == "local":
		solar_hour = _clock_hour()
		_apply_solar_hour(true)


func _clock_hour() -> float:
	var now := time_dict()
	return now.hour + now.minute / 60.0 + now.second / 3600.0


# A time as a clock with figures shows it, twelve hours: "7:05", "12:30".
static func time_text(time: Dictionary) -> String:
	var hour: int = int(time.hour) % 12
	return "%d:%02d" % [12 if hour == 0 else hour, time.minute]


# How much of each palette an hour takes: x day, y dawn, z dusk, w night (dawn and dusk both use "twilight").
# The sky and rooms (_palette_for_hour) and the outdoor sounds (lib/weather_sounds.gd) follow the same weights,
# so the birds and crickets cross over as the colours do. Not normalised: _palette_for_hour divides by the sum.
static func time_weights(h: float) -> Vector4:
	var hr := fposmod(h, 24.0)
	var day_w := smoothstep(5.6, 7.6, hr) * (1.0 - smoothstep(17.2, 19.6, hr))
	var dawn_w := smoothstep(4.8, 6.4, hr) * (1.0 - smoothstep(6.4, 8.2, hr))
	var dusk_w := smoothstep(16.8, 18.5, hr) * (1.0 - smoothstep(18.5, 20.3, hr))
	var nig_w := clampf(1.0 - day_w - clampf(dawn_w + dusk_w, 0.0, 1.0) * 0.65, 0.0, 1.0)
	return Vector4(day_w, dawn_w, dusk_w, nig_w)


func _palette_for_hour(h: float) -> Dictionary:
	var w := time_weights(h)
	var day_w := w.x
	var twi_w := clampf(w.y + w.z, 0.0, 1.0)
	var nig_w := w.w
	var sum_w := maxf(day_w + twi_w + nig_w, 0.001)
	var out := {}
	for k: String in ["lit", "off", "yard", "sky"]:
		var d: Color = TIME_PALETTES.day[k]
		var tw: Color = TIME_PALETTES.twilight[k]
		var ng: Color = TIME_PALETTES.night[k]
		out[k] = (d * day_w + tw * twi_w + ng * nig_w) / sum_w
	return out


func flash_sky(colour: Color, decay_rate := 1.6) -> void:
	_sky_flash = Color(maxf(_sky_flash.r, colour.r), maxf(_sky_flash.g, colour.g), maxf(_sky_flash.b, colour.b), 1.0)
	_sky_flash_decay = maxf(decay_rate, 0.2)
	_push_sky_uniforms()


const NEW_MOON := 947182440.0   # a known new moon, 2000-01-06 18:14 UTC, as Unix time: the moon's age counts from it
const LUNAR_MONTH := 29.530588  # days from one new moon to the next, on average


# The moon as it really is on `date` (year, month, day, and the hour and minute if given, in UTC): its age
# from a known new moon gives how much of it is lit. A sliver stays lit even at new moon, as a cartoon sky
# still has its moon. It waxes lit on the right, as seen from the north, and wanes lit on the left: after
# full moon the shader mirrors the lit side (moon_waning). Set at start and each midnight, never per frame.
func set_moon_date(date: Dictionary) -> void:
	var days := (float(Time.get_unix_time_from_datetime_dict(date)) - NEW_MOON) / 86400.0
	var age := TAU * fposmod(days, LUNAR_MONTH) / LUNAR_MONTH   # 0 at new moon, PI at full
	var phase := 0.29 - 0.83 * cos(age)
	var waning := 1.0 if sin(age) < 0.0 else 0.0
	for sm in sky_materials:
		sm.set_shader_parameter("moon_phase", phase)
		sm.set_shader_parameter("moon_waning", waning)


func _push_sky_uniforms() -> void:
	var fv := Vector3(_sky_flash.r, _sky_flash.g, _sky_flash.b)
	for sm in sky_materials:
		sm.set_shader_parameter("hour", solar_hour)
		sm.set_shader_parameter("sky_flash", fv)


func _apply_solar_hour(force_rooms: bool, spread_hidden := false) -> Color:
	_push_sky_uniforms()
	var pal := _palette_for_hour(solar_hour)
	if force_rooms or absf(solar_hour - _last_paint_hour) >= 0.08:
		_last_paint_hour = solar_hour
		daylight_changed.emit(solar_hour)
		_repaint_queue.clear()
		for child in get_children():
			# Rooms only: a mesh that hangs on the house itself, like the walls for the lamps' shadows, would take a frame of its own.
			if child is Node3D and not child is VisualInstance3D and child != _solids and not String(child.name).begins_with("Ink ") and not child in behaviours:
				# A menu change colours the view immediately. A closed room can
				# wait its turn, except for its glass seen from a yard.
				if force_rooms and (not spread_hidden or _in_view(child)):
					_refresh_room_light(child)
				else:
					if spread_hidden and _window_paints.has(child):
						_refresh_room_light(child, true)
					_repaint_queue.append(child)
	return pal.sky


func _in_view(room: Node3D) -> bool:
	var key := String(room.name)
	return _yards.has(key) or view.drawn.has("room " + key) or view.awake.has(key)


func _process(dt: float) -> void:
	while not _repaint_queue.is_empty():
		var room: Variant = _repaint_queue.pop_back()   # untyped: a room freed meanwhile is skipped, not an error
		if is_instance_valid(room) and (room as Node3D).is_inside_tree():
			_refresh_room_light(room)
			break
	var dirty_sky := false
	if _sky_flash.r > 0.002 or _sky_flash.g > 0.002 or _sky_flash.b > 0.002:
		var keep := exp(-dt * _sky_flash_decay)
		_sky_flash = Color(_sky_flash.r * keep, _sky_flash.g * keep, _sky_flash.b * keep, 1.0)
		dirty_sky = true
	if time_of_day == "cycle":
		solar_hour = fposmod(solar_hour + (24.0 / CYCLE_SECONDS) * dt, 24.0)
		_apply_solar_hour(false)
		return
	elif time_of_day == "local":
		_cycle_accum += dt
		if _cycle_accum >= 5.0:
			_cycle_accum = 0.0
			solar_hour = _clock_hour()
			_apply_solar_hour(false)
			return
	if dirty_sky:
		_push_sky_uniforms()


# Registers or clears a subtle local colour spill in `room` (CRT TV glow at night, open fridge bulb in a dark kitchen).
func set_glow(room: Node3D, source: String, glow_colour: Color) -> void:
	if room == null:
		return
	var sources: Dictionary = _room_glows.get(room, {})
	if glow_colour.r <= 0.001 and glow_colour.g <= 0.001 and glow_colour.b <= 0.001:
		if not sources.has(source):
			return
		sources.erase(source)
	else:
		if sources.has(source) and sources[source] == glow_colour:
			return   # the same glow again (a stove dial's every click): the room looks the same
		sources[source] = glow_colour
	_room_glows[room] = sources
	if source == "tv":
		tv_glow.emit(room, glow_colour)
	if _changing_mains:
		return   # paint once when all lamps and screens have responded
	if _yards.has(String(room.name)):
		return   # a yard's colour doesn't take glows (_refresh_room_light): the barbecue's flash fades with nothing to repaint
	_refresh_room_light(room)


func _lamp_level(room: Node3D) -> float:
	var supplied: bool = room.get_meta("district_on", mains_on)
	return _room_levels.get(room, 1.0) if supplied else 0.0


# How much of a glow shows in a room: all of it with the lights off, a little with them on.
func glow_share(room: Node3D) -> float:
	return 1.0 - _lamp_level(room) * 0.85


func _refresh_room_light(room: Node3D, panes_only := false) -> void:
	var pal: Dictionary = TIME_PALETTES[time_of_day] if TIME_PALETTES.has(time_of_day) else _palette_for_hour(solar_hour)
	var tint: Color
	var lamps: Color   # the room's light from its lamps alone: what its windows glow with at night
	var level := _lamp_level(room)
	if _yards.has(String(room.name)):
		# A yard's lamp (the porch light) lights it after dark: switched off, the yard is moonlight only, a
		# shade darker. By day the sun outshines it, so it changes nothing.
		var yard: Color = pal.yard
		var unlit := YARD_LAMP * (1.0 - yard.get_luminance()) * (1.0 - level)
		lamps = yard.darkened(unlit)   # its own glass, as the outer light of a bay, never glows: the room behind it does
		if layout.has("town_rooms"):
			yard = Color.WHITE   # the town's own dusk and night already fall on it
			unlit = 0.0   # and no other lawn goes dark with its porch lamp
		tint = yard.darkened(unlit)
	else:
		tint = (pal.off as Color).lerp(pal.lit as Color, level)
		lamps = tint
		var glow := Color.BLACK
		for c: Color in _room_glows.get(room, {}).values():
			glow += c
		var dark_share := glow_share(room)
		tint = Color(minf(tint.r + glow.r * dark_share, 1.0), minf(tint.g + glow.g * dark_share, 1.0), minf(tint.b + glow.b * dark_share, 1.0), 1.0)
	if panes_only:
		var done := {}
		for pane: ShaderMaterial in _window_paints[room]:
			_paint_one(pane, 0, tint, lamps, pal.sky, pal.yard, done)
	else:
		room_light[room] = [tint, pal.sky]
		_paint(room, tint, lamps, pal.sky, pal.yard)


# Every colour in the room, times `tint` (and window skies / outdoor sky domes shifted to the time of day).
# The meshes to paint are listed once per room (_paintable) and listed again only when a mesh comes or goes
# under it: a light switch or a glow then costs a short loop, not a walk over the room's thousands of nodes.
# Their materials are read afresh each time, since behaviours swap them (a lamp's glow), and a colour is
# only written when it changes. `lamps` is the room's light from its lamps alone, without the TV's or an open
# fridge's glow: its windows' glow and mirror come from that (window_light), so they hold steady while a TV's
# picture flickers, and take no green or blue cast from it.
func _paint(room: Node3D, tint: Color, lamps: Color, sky_colour := Color("#8FC9F0"), yard_tint := Color.WHITE) -> void:
	var list: Array = _paint_lists.get(room, [])
	if list.is_empty():
		list = _paintable(room)
		if _tree_hooked and room.get_parent() == self:   # only a room in the house hears of meshes coming and going (_forget_paint_list)
			_paint_lists[room] = list
	var meshes: Array[MeshInstance3D] = list[0]
	var kinds: PackedByteArray = list[1]
	var done := {}   # material -> how it was painted: a room's meshes share a few dozen materials
	for n in meshes.size():
		var mi := meshes[n]
		if not is_instance_valid(mi):
			continue
		var kind := kinds[n]
		var own := mi.material_override
		if own != null:
			_paint_one(own, kind, tint, lamps, sky_colour, yard_tint, done)
		for i in mi.get_surface_override_material_count():
			var surface := mi.get_surface_override_material(i)
			if surface != null:
				_paint_one(surface, kind, tint, lamps, sky_colour, yard_tint, done)


const WINDOW_GLOW := 1.1     # how much a lit room's glass glows from outside, for each step it is brighter than outdoors
const WINDOW_MIRROR := 0.7   # how much the dark glass mirrors a lit room from inside, the same way
const LAMP_WARMTH := Color(1.0, 0.86, 0.5)   # the glow's colour for a room in white light: lamplight, yellower than the room


# How a window's glass looks in the light (shaders/window_glass.gdshader), worked out when its room is painted:
# never per frame. By day, or with the room's lights off, nothing: the glass is clear both ways. Once the room
# is lit brighter than outdoors (at dusk and at night), seen from outside its glass glows the warm colour of its
# lamps, and seen from inside the dark glass mirrors the lit room faintly and dims the view out, as windows do
# at night. Both grow with how much brighter the room is. Returns [glow, mirror]: a colour each, alpha how much.
static func window_light(room_light: Color, outdoor: Color, wall: Color) -> Array[Color]:
	var brighter := clampf(room_light.get_luminance() - outdoor.get_luminance(), 0.0, 1.0)
	var top := maxf(maxf(room_light.r, room_light.g), maxf(room_light.b, 0.001))
	var lamp := Color(room_light.r / top, room_light.g / top, room_light.b / top) * LAMP_WARMTH
	var room := wall * room_light * 0.3   # the room's own colour, seen faintly in dark glass
	return [Color(lamp.r, lamp.g, lamp.b, brighter * WINDOW_GLOW), Color(room.r, room.g, room.b, brighter * WINDOW_MIRROR)]


const PAINT_SKY := 1    # what a mesh is, as bits: a window's sky panel takes the sky's colour,
const PAINT_DOME := 2   # an outdoor room's sky dome its own colours times the yard's


func _paint_one(paint: Material, kind: int, tint: Color, lamps: Color, sky_colour: Color, yard_tint: Color, done: Dictionary) -> void:
	if done.get(paint, -1) == kind:
		return
	done[paint] = kind
	if paint is ShaderMaterial:
		var sm := paint as ShaderMaterial
		if (kind & PAINT_SKY) == 0:   # a shader of ours that takes the room's light (cloth)
			var had: Variant = sm.get_shader_parameter("tint")
			if had != null and had != tint:
				sm.set_shader_parameter("tint", tint)
		if sm.shader == window_glass_shader:   # a window's glass: the light on both sides of it
			var wall: Variant = sm.get_shader_parameter("wall_col")
			var light_on := window_light(lamps, yard_tint, wall if wall is Color else Color.WHITE)
			sm.set_shader_parameter("outdoor", yard_tint)
			sm.set_shader_parameter("glow", light_on[0])
			sm.set_shader_parameter("mirror", light_on[1])
		return
	if not paint is BaseMaterial3D:
		return
	var bm := paint as BaseMaterial3D
	if not bm.has_meta("lit"):
		bm.set_meta("lit", bm.albedo_color)
	var want: Color
	if (kind & PAINT_DOME) != 0:
		want = bm.get_meta("lit") * yard_tint
	elif (kind & PAINT_SKY) != 0:
		want = sky_colour
	elif bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return   # self-lit screens, glowing lamp shades and lit appliance liners keep their own glow
	else:
		want = bm.get_meta("lit") * tint
	if bm.albedo_color != want:
		bm.albedo_color = want
	if bm.has_meta("stuff"):
		bm.get_meta("stuff").set_shader_parameter("tint", tint)


# The meshes _paint colours in a room: its own, and what its behaviours made themselves (records, a power
# cord). Not the outlines, which are ink.
func _paintable(room: Node3D) -> Array:
	var things := room.find_children("*", "MeshInstance3D", true, false)
	for b in behaviours:
		if b.get_meta("room") == room:
			things += b.find_children("*", "MeshInstance3D", true, false)
	var meshes: Array[MeshInstance3D] = []
	var kinds := PackedByteArray()
	for mi: MeshInstance3D in things:
		if mi.material_override == ink_material or mi.material_override == line_material:
			continue
		if _untinted.any(func(top: Node) -> bool: return top == mi or top.is_ancestor_of(mi)):
			continue
		var info := extras(mi)
		meshes.append(mi)
		kinds.append((PAINT_SKY if String(info.get("kind", "")) == "sky" else 0) | (PAINT_DOME if bool(info.get("dome", false)) else 0))
	return [meshes, kinds]


# A car that drives out of its garage. From now on the room's lamps do not colour it, or it would wear their colour in
# the street: it is painted like what stands in a yard of the town (_refresh_room_light), where the real light falls on it.
func untint(top: Node) -> void:
	_untinted.append(top)
	_forget_paint_list(top)
	var done := {}
	for mi: MeshInstance3D in [top] + top.find_children("*", "MeshInstance3D", true, false):
		if mi.material_override != ink_material and mi.material_override != line_material:
			for paint: Material in [mi.material_override] + range(mi.get_surface_override_material_count()).map(mi.get_surface_override_material):
				if paint:
					_paint_one(paint, 0, Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, done)


# A mesh came or went somewhere in the house: the room it is in lists its meshes again at its next paint.
func _forget_paint_list(node: Node) -> void:
	var top := node
	while top != null and top.get_parent() != self:
		top = top.get_parent()
	if top == null:
		return
	_paint_lists.erase(top)
	if top.has_meta("room"):   # a behaviour: its meshes are painted with its room
		_paint_lists.erase(top.get_meta("room"))


func tidy() -> void:
	tidying.emit()
	view.tidy()
	var glow_rooms: Array = _room_glows.keys()
	_room_glows.clear()
	if _sky_flash != Color.BLACK:
		_sky_flash = Color.BLACK
		_push_sky_uniforms()
	Fire.restore_all_scorched(get_tree())
	if _clock_ahead != 0:   # the clocks go back to the real time
		_clock_ahead = 0
		_time_was_set()
	var player_node := get_parent().find_child("XROrigin3D", false, false)
	if player_node and player_node.has_method("clear_singe"):
		player_node.clear_singe()
	get_tree().call_group(Holdable.GROUP, "tidy")
	get_tree().call_group(Vessel.GROUP, "tidy")
	get_tree().call_group(Water.PUDDLES, "queue_free")
	WaterDrain.reset_ledger()
	get_tree().call_group(FluidTrail.GROUP, "tidy")
	for b in behaviours:
		if b.has_method("tidy"):
			b.tidy()
	for room: Node3D in _room_levels.keys():
		if _room_levels[room] < 1.0:
			light(room, true)
		elif room in glow_rooms:
			_refresh_room_light(room)
	for room in glow_rooms:
		if room is Node3D and not _room_levels.has(room):
			_refresh_room_light(room)
