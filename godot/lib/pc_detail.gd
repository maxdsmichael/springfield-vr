# Opt-in desktop look. Fit the new drawings once, with the room's original
# collisions, water measurements, seat positions and behaviour nodes in place.
extends Node

const FOLDER := "res://generated/pc_detail/"
const Soft := preload("res://lib/soft_shapes.gd")
const ROOF := preload("res://shaders/pc_roof.gdshader")
const LAMP := preload("res://behaviours/lamp.gd")
const TV := preload("res://behaviours/tv.gd")
const FRIDGE := preload("res://behaviours/fridge.gd")
const CarWash := preload("res://lib/car_wash.gd")
const CLOTH := preload("res://shaders/pc_cloth.gdshader")
const GLAZE := preload("res://shaders/pc_glaze.gdshader")
const FURNITURE := preload("res://shaders/pc_furniture.gdshader")
const FLOOR := preload("res://shaders/pc_floor.gdshader")
# What the floors of the specs are made of (rooms/stuff.json), in the order of pc_floor.gdshader's styles.
const UNDERFOOT := {"carpet": "carpet", "wood": "floorboards", "ceramic": "china", "concrete": "concrete"}
const RISER := Color(0.84, 0.84, 0.84)     # of the colour of the tread
const CEILING_ENERGY := 1.7
const PENDANT_ENERGY := 1.2
# Drawing layer of the unseen walls that keep the light of a lamp in its room. A shadow map only holds what the camera's
# mask lets through, and that mask ends at layer 1 << 19. So they share the layer of the tracks, which throw no shadow.
const PARTY_WALL := preload("res://lib/wheel_marks.gd").LAYER
const SOLID := ["wall", "partition", "head", "stairs well"]   # what the walls of a room are called. Its rails, posts and tiles are not

var house: House
var sun: DirectionalLight3D
var _windows: Array[SpotLight3D] = []
var _lanterns: Array[SpotLight3D] = []
var _day_share := 0.0
var _day_colour: Color
var _key_colour: Color
var _flash := 0.0
var _bearing := Vector2.ZERO
var _key_light: SpotLight3D
var _screens := {}
var _kept := []     # [a light, the name of its room] for each that the walls keep in
var _ceiling := {}  # room -> its lamps that follow its dimmer -> their full energy
var _sources := {}
var _meshes := {}
var _finishes := {}


func setup(home: House, app: Node) -> void:
	name = "PCDetail"
	house = home
	sun = app.sun
	_environment(app._env)
	house.finished_loading.connect(_next_door, CONNECT_ONE_SHOT)
	preload("res://lib/pc_foliage.gd").new().dress(house)
	house.distance_lod = 1.25
	var count := 0
	if FileAccess.file_exists(FOLDER + "detail.json"):
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "detail.json"))
		count += _furnish(data.get("fittings", {}))
		_joinery(data.get("edges", {}))
		for behaviour in house.behaviours:
			if "wash" in behaviour and behaviour.wash is CarWash:
				behaviour.wash.dress_drawing()
		_soften()
		_floors(data.get("floors", {}))
		for room: String in data.props:
			var scene := house.get_node_or_null(room)
			if scene == null:
				continue
			for prop: String in data.props[room]:
				var part := scene.find_child(prop, true, false) as MeshInstance3D
				if part and not part.has_meta("user_model") and _fit(part, room, data.props[room][prop]):
					count += 1
		for room: String in data.roofs:
			for roof: String in data.roofs[room]:
				var top := house.get_node_or_null(room + "/" + roof) as MeshInstance3D
				if top and not top.has_meta("user_model"):
					_shingles(top)
	else:
		push_warning("Build the house again for the PC models.")
	# The fitted meshes and their materials now belong to the room nodes.
	_sources.clear()
	_meshes.clear()
	_finishes.clear()
	for mesh: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		var paint := mesh.material_override
		if paint == house.ink_material or paint == house.line_material or mesh.get_meta("window_pane", false) \
				or House.extras(mesh).get("kind", "") == "sky" or House.extras(mesh).get("dome", false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif mesh.mesh and mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			# Contact shading is enough for small hardware and thin labels.
			# Measure in metres, as some imports use a scaled local frame.
			# Keep the silhouette of the door, the shade and larger props.
			var size := (mesh.global_transform * mesh.get_aabb()).size
			# A pendulum never rests, and what moves makes the engine draw the maps of all lamps near it again in
			# each frame. Its shadow would only fall inside its own clock.
			if size.length_squared() < .15 * .15 or (size.length_squared() < .38 * .38 and size[size.min_axis_index()] < .012) \
					or "pendulum" in mesh.name:
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if paint is ShaderMaterial and paint.shader == house.window_glass_shader:
			paint.set_shader_parameter("smoked_glass", true)
	var rug := house.get_node_or_null("tv-room/rug") as MeshInstance3D
	if rug and not rug.has_meta("user_model"):
		rug.material_override = _cloth(1)
	for sash in house.sashes:
		_window(sash.room, sash.panes[0])
	for bay in house.bays:
		_window(bay.room, bay.center)
	var fridge: Node
	for behaviour in house.behaviours:
		if behaviour is LAMP:   # the chandelier is one too
			_lamp(behaviour)
		elif behaviour.get_script() == TV:
			_screen(behaviour)
		elif behaviour.get_script() == FRIDGE:
			fridge = behaviour
	# Wait until bottles and cans have set their real dimensions. Fixed
	# basins use their own drains and gain and never travel into the cold.
	for vessel in Water.vessels:
		if vessel.body and vessel.drains == 0.0 and vessel.gain == 1.0:
			# Already stocked bottles and cans have their own mass gauges.
			if vessel.body is RigidBody3D and vessel.water == 0.0 and not vessel.sealed:
				vessel.empty_kg = vessel.body.mass
			vessel.ice = VesselIce.new()
			vessel.ice.fit(vessel, house, app.weather, fridge)
	# The pooled grips must be present when RoomView registers everything
	# that can travel between rooms. Weather starts after that registration.
	app.weather.loose_ice = preload("res://lib/loose_ice.gd").new()
	app.add_child(app.weather.loose_ice)
	app.weather.loose_ice.setup(app)
	for item in Water._wipers:
		if item is Cloth and "towel" in String(item.part.name).to_lower():
			var linen := preload("res://lib/bath_linen.gd").new()
			add_child(linen)
			linen.fit(item, app)
	house.tv_glow.connect(_spill)
	house.lit.connect(_dim)
	house.daylight_changed.connect(_sunlight.unbind(1))
	app.weather.cloud_cover_changed.connect(_sunlight)
	app.weather.lightning_changed.connect(_lightning)
	_sun_shell()
	_walls()
	_risers()
	_sunlight()
	print("PC DETAIL %d props, %d windows, %d ceiling groups" % [count, _windows.size(), _ceiling.size()])


func _environment(env: Environment) -> void:
	env.ambient_light_color = Color("#e4dcff")
	env.ambient_light_energy = 0.32
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		env.ssao_enabled = true
		env.ssao_radius = 0.16      # a step is 17 cm high: a wider shade wipes its edges away
		env.ssao_intensity = 2.6
		env.ssao_power = 1.8
		env.ssao_light_affect = 0.42
		env.ssao_detail = 0.55
		if house.layout.has("town_rooms"):
			# At grazing angles the depth edge of a ceiling can lock the
			# half-size AO samples into a moving sawtooth along the wall.
			# Blend across the seam, keeping the broad contact shadow.
			env.ssao_detail = .24
			env.ssao_sharpness = .4
			RenderingServer.environment_set_ssao_quality(
				RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, .5, 3, 50., 300.)
		env.glow_enabled = true
		env.glow_intensity = 0.45
		env.glow_hdr_threshold = 1.06
		env.glow_bloom = 0.04
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	# By default the engine gives a lamp a smaller map as you look away from it, and from one frame to the
	# next the wall shades itself in stripes. Here all maps are alike, 64 of them. A round lamp takes two, and a
	# lamp that finds none free shines through the walls. There is little room for more lamps: tests/rooms/lamps.gd counts.
	var screen := house.get_viewport()
	var device := RenderingServer.get_rendering_device()
	if not device or device.limit_get(RenderingDevice.LIMIT_MAX_TEXTURE_SIZE_2D) >= 8192:
		screen.positional_shadow_atlas_size = 8192
	for quarter in 4:
		screen.set_positional_shadow_atlas_quadrant_subdiv(quarter, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16)
	sun.shadow_enabled = true
	sun.shadow_caster_mask &= ~house.view.camera_exclusions
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 28.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_normal_bias = 0.7
	sun.light_angular_distance = 0.0
	sun.shadow_blur = 1.7


# Follow the arc drawn by sky_cel.gdshader. Weather changes and clock steps
# update the lights, with no extra process running between changes.
func _sunlight() -> void:
	var phase := clampf((house.solar_hour - 6.0) / 13.0, 0.0, 1.0)
	var az := lerpf(0.18, 2.96, phase)
	var el := sin(phase * PI) * 0.98 - 0.04
	var toward := Vector3(cos(az) * cos(el), el, sin(az) * cos(el) * 0.85 + 0.32)
	var day := smoothstep(0.0, 0.24, el)
	sun.look_at(sun.global_position - toward)
	sun.light_color = Color("#ffab6f").lerp(Color("#ffefd4"), smoothstep(0.0, 0.7, el))
	sun.light_energy = 1.13 * day * (1.0 - 0.96 * house.overcast)
	sun.visible = sun.light_energy > 0.02
	_day_share = day * (1.0 - 0.86 * house.overcast)
	# The pendant is still the only key light over a table at night.
	# Reuse its cone for the warm falloff as daylight leaves the room.
	for room: Node3D in _ceiling:
		_dim(room, true)
	for lantern in _lanterns:
		# Let the porch and patio pools emerge as direct sun fades.
		lantern.light_energy = 2.8 * (1.0 - smoothstep(0.08, 0.76, _day_share))
		lantern.visible = lantern.light_energy > 0.02
	var warmth := smoothstep(0.0, 0.6, el)
	_day_colour = Color("#ffa062").lerp(Color("#fff5e2"), warmth)
	_key_colour = Color("#ffa062").lerp(Color("#ffdfaa"), warmth)
	_window_light()


func _lightning(strength: float, bearing: Vector2) -> void:
	_flash = strength
	_bearing = bearing
	_window_light()


# Reuse the shafts of daylight. A short blue wash enters from the side
# facing the bolt, with softer reflected light through the other windows.
func _window_light() -> void:
	for light in _windows:
		var key := light == _key_light
		var colour := _key_colour if key else _day_colour
		var energy := (11.0 if key else 3.5) * _day_share
		if _flash > 0.0:
			var out := light.global_basis.z
			var facing := Vector2(out.x, out.z).dot(_bearing)
			var pulse := _flash * (0.55 + 0.45 * facing) * (18.0 if key else 11.0)
			energy += pulse
			colour = colour.lerp(Color("#b7d8ff"), pulse / energy)
		light.light_color = colour
		light.light_energy = energy
		light.visible = light.light_energy > 0.02


# In the shade the sky lights each side of a concrete step alike, and its edges are lost. So the upright sides wear
# a darker coat than the treads. It is in the corners of the mesh: the paint stays one, and is still drawn with the rest.
func _risers() -> void:
	for yard: String in house._yards:
		for part: MeshInstance3D in house.get_node(yard).find_children("*", "MeshInstance3D", true, false):
			var concrete := func(i: int) -> bool:
				var paint := part.get_active_material(i) as BaseMaterial3D
				return paint and "concrete" in paint.resource_name
			if not part.mesh is ArrayMesh or part.get_aabb().size.y < 0.1 or not range(part.mesh.get_surface_count()).any(concrete):
				continue
			var coated := ArrayMesh.new()
			for i in part.mesh.get_surface_count():
				var arrays := part.mesh.surface_get_arrays(i)
				if concrete.call(i):
					var coat := PackedColorArray()
					for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
						coat.append(RISER.lerp(Color.WHITE, smoothstep(0.3, 0.9, normal.y)))
					arrays[Mesh.ARRAY_COLOR] = coat
					part.get_active_material(i).vertex_color_use_as_albedo = true
					part.get_active_material(i).vertex_color_is_srgb = true
				coated.add_surface_from_arrays(part.mesh.surface_get_primitive_type(i), arrays, [], {}, Stuff.kept(part.mesh, i))
				coated.surface_set_material(i, part.mesh.surface_get_material(i))
			var worn := range(coated.get_surface_count()).map(part.get_surface_override_material)
			part.mesh = coated
			for i in worn.size():
				part.set_surface_override_material(i, worn[i])


func _window(room: String, pane: MeshInstance3D) -> void:
	for frame: MeshInstance3D in house.get_node(room).find_children("*window frame*", "MeshInstance3D", true, false):
		if frame.mesh and not frame.has_meta("user_model") and (frame.global_transform * frame.get_aabb()).grow(.26).has_point(pane.global_position):
			_sliding_glints(frame, pane)
	var light := SpotLight3D.new()
	light.name = "WindowLight"
	light.spot_range = 5.0
	light.spot_angle = 59.0
	light.spot_attenuation = 1.35
	light.spot_angle_attenuation = 0.7
	light.light_specular = 0.6
	light.shadow_blur = 2.5
	_limit_range(light)
	_keep_in(light, room, room in ["tv-room", "kitchen"])
	var inward := -pane.global_basis.z
	pane.get_parent().add_child(light)
	light.global_position = pane.global_position + inward * 0.13 + Vector3.UP * 0.28
	light.look_at(light.global_position + inward + Vector3.DOWN * 0.47)
	if room == "tv-room":
		# Direct the warm pool across the window-side arm and up the wall.
		var couch := house.get_node_or_null("tv-room/couch") as MeshInstance3D
		if couch:
			_key_light = light
			var box := couch.global_transform * couch.get_aabb()
			light.look_at(Vector3(box.end.x, box.end.y - 0.09, box.position.z + 0.19))
			if RenderingServer.get_current_rendering_method() == "forward_plus":
				light.light_projector = _window_shape()
			light.spot_angle = 39.0
			light.spot_angle_attenuation = 0.45
	_windows.append(light)


# On a few older frames the white strokes are triangles spanning the
# opening. Draw these with the glass so they rise with the moving sash.
# Keep the frame, the curtains, the collision and the original file intact.
func _sliding_glints(frame: MeshInstance3D, pane: MeshInstance3D) -> void:
	var source := frame.mesh
	if source.get_surface_count() != 1 or source.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
		return
	var arrays := source.surface_get_arrays(0)
	if arrays[Mesh.ARRAY_INDEX] == null:
		return
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var local := pane.global_transform.affine_inverse() * frame.global_transform
	var half: Vector2 = pane.mesh.size * .5
	var keep := PackedInt32Array()
	for i in range(0, faces.size(), 3):
		var a := local * points[faces[i]]
		var b := local * points[faces[i + 1]]
		var c := local * points[faces[i + 2]]
		var box := AABB(a, Vector3.ZERO).expand(b).expand(c)
		# Thin, flat diagonals wholly inside the glass. The wooden rails
		# are rectangles, and the folds on either side have depth.
		if box.size.z < .001 and absf(box.position.z) < .2 and minf(box.size.x, box.size.y) > .10 \
				and box.position.x > -half.x and box.end.x < half.x and box.position.y > -half.y and box.end.y < half.y \
				and (a - b).cross(c - b).length() < .15 * box.size.x * box.size.y:
			continue
		keep.append(faces[i])
		keep.append(faces[i + 1])
		keep.append(faces[i + 2])
	if keep.size() == faces.size() or keep.is_empty():
		return
	var stripped := ArrayMesh.new()
	arrays[Mesh.ARRAY_INDEX] = keep
	stripped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Stuff.kept(source, 0))
	stripped.surface_set_material(0, source.surface_get_material(0))
	_redraw(frame, stripped, frame.get_active_material(0))
	pane.material_override.set_shader_parameter("sash_glints", true)


# Feather the window edges into the patch of sun instead of projecting a disc.
func _window_shape() -> Texture2D:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var p := (Vector2(x, y) - Vector2(31.5, 31.5)).abs() / 32.0
			# A broad penumbra around the opening, with softer shadows
			# from the meeting rail and central window bar.
			var value := (1.0 - smoothstep(0.38, 0.82, p.x)) * (1.0 - smoothstep(0.24, 0.56, p.y))
			value *= lerpf(0.58, 1.0, smoothstep(0.01, 0.075, minf(p.x, p.y)))
			image.set_pixel(x, y, Color(value, value, value))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


# The renderer fades these in both eyes without a script tick. The shadow lasts as
# long as the light, or the light would come through the walls again from far off.
func _limit_range(light: Light3D) -> void:
	light.distance_fade_enabled = true
	light.distance_fade_shadow = 14.0
	light.distance_fade_begin = 14.0
	light.distance_fade_length = 3.5


# What keeps the sun out of the house, drawn or not, as one unseen mesh: a draw for each step of its shadow.
#
# A room out of view waits on a layer that the sun leaves out too (room_view.gd). Its walls let the evening sun
# through into the room you stood in, and the patches went when you turned your head. So the walls and floors of the
# house throw their shadow from here as well, always, with their own holes. So does what stands fast in the yards
# within a few steps of a window: the outside of the house, the eaves, the porch. The town's other rooms need none
# of it: their walls are drawn from everywhere.
func _sun_shell() -> void:
	var town: Array = house.layout.get("town_rooms", [])
	var close: Array[AABB] = []
	for room: String in house.layout.get("rooms", {}):
		if not house._yards.has(room) and not room in town:
			var b: Array = house.layout.rooms[room]
			close.append(AABB(Vector3(b[0][0], b[0][1], b[0][2]), Vector3(b[1][0] - b[0][0], b[1][1] - b[0][1], b[1][2] - b[0][2])).grow(2.5))
	var faces := PackedVector3Array()
	for part: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue
		var room := String(house.get_path_to(part).get_name(0))
		var kind: String = House.extras(part).get("kind", "")
		if kind == "ceiling":
			faces.append_array(_lid(part, .05 if room in town else .13))
		elif room in town or not part.visible or part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		elif house._yards.has(room):
			var info := House.extras(part)
			var box := part.global_transform * part.get_aabb()
			# The bushes sway, and lose their leaves in the autumn.
			if part.get_parent() == house.get_node(room) and info.get("tag", "fixed") == "fixed" \
					and not info.has("behaviour") and not part.has_meta("pc_canopy") \
					and close.any(func(near: AABB) -> bool: return near.intersects(box)):
				faces.append_array(part.global_transform * part.mesh.get_faces())
		elif kind in ["wall", "floor"]:
			faces.append_array(part.global_transform * part.mesh.get_faces())
	_shade("Sun shell", faces)
	# The front door swings, so it has a shade of its own that goes along. The other doors to the outside face away
	# from the sun, and the garage lets no light into the rooms.
	var door := house.get_node_or_null("front-hall/front door") as MeshInstance3D
	if door:
		var along := RemoteTransform3D.new()
		door.add_child(along)
		along.remote_path = along.get_path_to(_shade("Front door shade", door.mesh.get_faces()))


# Something unseen that throws a shadow. It hangs on the house and not in a room, or it would be put away with the room.
func _shade(title: String, faces: PackedVector3Array) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	var made := SurfaceTool.new()
	made.create_from_arrays(arrays)
	made.index()
	var shade := MeshInstance3D.new()
	shade.name = title
	shade.set_meta("no_ink", true)
	shade.set_meta("no_reflection", true)
	shade.mesh = made.commit()
	var paint := StandardMaterial3D.new()
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	shade.material_override = paint
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	house.add_child(shade)
	return shade


# The sun's shadow begins a few centimetres past what throws it (shadow_bias), and a ceiling is a sheet without
# thickness: the sun shone on the top of every wall as a bright line. A second sheet, unseen, a hand's breadth
# higher in the floor or the loft, stops it. It reaches past the middle of the 24 cm walls, or a low sun slips through
# the slot over them into the next room. Only its outline moves: the holes for the stairs stay as they are.
func _lid(ceiling: MeshInstance3D, reach: float) -> PackedVector3Array:
	var faces := ceiling.global_transform * ceiling.mesh.get_faces()
	var box := ceiling.global_transform * ceiling.get_aabb()
	for i in faces.size():
		var p := faces[i]
		for axis: int in [0, 2]:
			if absf(p[axis] - box.get_center()[axis]) > box.size[axis] * .5 - .01:
				p[axis] += reach * signf(p[axis] - box.get_center()[axis])
		faces[i] = p + Vector3.UP * .10
	return faces


# A light must not shine through a closed wall into the next room. So every wall, floor and ceiling is there once
# more, unseen, for the shadow maps of the lamps alone. Only the far side of a wall throws the shadow, or the side
# that you see would shade itself in stripes. A hand that moves near a lamp makes the engine draw its map again: so
# there is no more in these maps than that, and they do not cost much.
func _walls() -> void:
	sun.shadow_caster_mask &= ~PARTY_WALL    # it has the real walls
	var paint := StandardMaterial3D.new()
	paint.cull_mode = BaseMaterial3D.CULL_FRONT
	for room in house.get_children():
		if house._yards.has(String(room.name)):
			continue
		var corners := PackedVector3Array()
		for part: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
			var kind: String = House.extras(part).get("kind", "")
			var title := String(part.name)
			if not part.mesh or not (kind in ["floor", "ceiling"] or kind == "wall" and SOLID.any(func(word: String) -> bool: return word in title)):
				continue
			var sheet := part.global_transform * part.mesh.get_faces()
			if kind != "ceiling":
				corners.append_array(sheet)
			if kind != "wall":        # well over the walls, or a lamp draws a bright line at the gap between them
				var box := part.global_transform * part.get_aabb()
				var wider := Vector3.ONE + Vector3(0.16, 0.0, 0.16) / box.size.max(Vector3.ONE * 0.1)
				var off := box.get_center() * (Vector3.ONE - wider)
				if kind == "ceiling":     # for the lamps upstairs, so it is higher than the ceiling that you see
					off.y += 0.12
				else:                     # a floor stops a lamp below it. Turned over, it also stops the lamps of its own room
					off.y -= 0.05
					sheet.reverse()
				corners.append_array(Transform3D(Basis.from_scale(wider), off) * sheet)
		if corners:
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = corners
			var made := ArrayMesh.new()
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			house.add_child(_lamp_wall(made, paint), true)


func _lamp_wall(mesh: Mesh, paint: Material) -> MeshInstance3D:
	var shade := MeshInstance3D.new()
	shade.name = "Lamp wall"
	shade.mesh = mesh
	shade.material_override = paint
	shade.layers = PARTY_WALL
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shade.set_meta("no_ink", true)
	shade.set_meta("no_reflection", true)    # a mirror draws its own copy of what is in the room, and it would show
	return shade


func _keep_in(light: Light3D, room: String, furniture := false) -> void:
	light.shadow_enabled = true
	light.shadow_caster_mask = ~house.view.camera_exclusions & 0xffffffff if furniture else PARTY_WALL
	if not furniture:     # on a rail or a wall that the light grazes, a wide soft edge breaks up into dots
		light.shadow_blur = 1.0
	_kept.append([light, room])


# RoomView puts a lamp away with its room. Through an open door it still lit the wall in front of you, and that wall
# went dark in one step. So a lamp also belongs to the rooms next door that it reaches. One that you can carry about
# belongs to the place where it is, and RoomView sees to that. Doors are walls as well, and they move.
func _next_door() -> void:
	var view := house.view
	var loose := {}
	for entry: Dictionary in view._loose:
		for n: int in entry.nodes:
			loose[n] = true
	for way: Dictionary in view.portals:
		for entry: Array in _kept:
			var here: int = way.rooms.find(entry[1])
			var n: int = entry[0].get_meta("room_view")
			if here >= 0 and not loose.has(n) and _reaches(entry[0], way.box):
				view._join_room(way.rooms[1 - here], n)
	var paint := StandardMaterial3D.new()
	paint.cull_mode = BaseMaterial3D.CULL_FRONT
	for way: Dictionary in view.portals:
		for leaf: MeshInstance3D in [way.door.part] if way.door else way.shutter.sections if way.shutter else []:
			var box := BoxMesh.new()
			var shape := leaf.get_aabb()
			# Into the wall above and beside it: a lamp near the door drew a bright streak through the gap of 18 mm.
			box.size = shape.size + Vector3.ONE * .08
			box.size[shape.size.min_axis_index()] = shape.size[shape.size.min_axis_index()]
			var shade := _lamp_wall(box, paint)
			shade.position = shape.get_center()
			shade.set_meta("room_view", -1)    # there also while its room is away
			leaf.add_child(shade)


# Whether a light still shows behind a doorway: in the last fifth of its range it is too weak to see.
func _reaches(light: Light3D, way: AABB) -> bool:
	var spot := light as SpotLight3D
	var reach := (spot.spot_range if spot else (light as OmniLight3D).omni_range) * 0.8
	for i in 9:
		var to := (way.get_endpoint(i) if i < 8 else way.get_center()) - light.global_position
		if to.length() < reach and (not spot or (-spot.global_basis.z).angle_to(to) < deg_to_rad(spot.spot_angle)):
			return true
	return false


# Use the lamp's own halo as the parent. The light moves and goes out with
# the bulb, including when the plug is pulled or a shade swings.
func _lamp(lamp: Node3D) -> void:
	var halo := lamp.prop.find_child("LampHalo", true, false) as MeshInstance3D
	if not halo:
		return
	if house._yards.has(String(lamp.room.name)):
		# A downward cone at the shade, outside the wall. Parenting to
		# the existing halo follows both the switch and a power cut.
		var lantern := SpotLight3D.new()
		lantern.name = "LanternLight"
		lantern.light_color = Color("#ffbe72")
		lantern.light_cull_mask = House.YARD_SURFACE
		lantern.light_specular = 0.38
		lantern.spot_range = 3.75
		lantern.spot_angle = 72.0
		lantern.spot_angle_attenuation = 0.85
		lantern.spot_attenuation = 1.35
		_limit_range(lantern)
		halo.add_child(lantern)
		lantern.global_position.y -= 0.095
		lantern.global_rotation = Vector3(-PI / 2.0, 0, 0)
		_lanterns.append(lantern)
		return
	var light: Light3D
	if lamp.lights_room:
		# One downward shadow map covers the floor and furniture.
		var down := SpotLight3D.new()
		down.spot_angle = 81.0
		down.spot_angle_attenuation = 0.5
		down.spot_attenuation = 1.22
		down.spot_range = 4.1
		down.shadow_blur = 2.0
		light = down
	else:
		var bulb := OmniLight3D.new()
		bulb.omni_range = 1.65
		bulb.omni_attenuation = 1.22
		light = bulb
	light.name = "BulbLight"
	_limit_range(light)
	_keep_in(light, lamp.room.name, lamp.lights_room and lamp.room.name in [&"tv-room", &"kitchen", &"dining-room"])
	light.light_color = Color("#ffdbac")
	light.light_specular = 0.55
	light.light_energy = CEILING_ENERGY if lamp.lights_room else 0.64
	halo.add_child(light)
	if lamp.lights_room:
		# Below all of the lamp, or its own glass stands in its light. Only the pull chain hangs lower.
		var low := INF
		for part: Node in [lamp.prop] + lamp.prop.find_children("*", "MeshInstance3D", true, false):
			if part is MeshInstance3D and part.mesh and not part.has_meta("no_ink") and not String(part.name).begins_with("moving"):
				low = minf(low, (part.global_transform * part.get_aabb()).position.y)
		# The candles of a chandelier share one light, under the middle of them all.
		var middle := halo.global_position
		var candles: Array = lamp.glows.map(func(glow: MeshInstance3D) -> Vector3: return glow.global_transform * glow.get_aabb().get_center() - halo.global_position) \
				.filter(func(off: Vector3) -> bool: return off.length() < 0.6)
		for off: Vector3 in candles:
			middle += off / candles.size()
		light.global_position = Vector3(middle.x, low - 0.045, middle.z)
		light.global_rotation = Vector3(-PI / 2.0, 0, 0)
		if not _ceiling.has(lamp.room):
			_ceiling[lamp.room] = {}
		# A lamp that hangs down over a table is much nearer to what it lights than one on the ceiling.
		_ceiling[lamp.room][light] = CEILING_ENERGY if low - lamp.room.global_position.y > 2.0 else PENDANT_ENERGY


func _dim(room: Node3D, _on: bool) -> void:
	if _ceiling.has(room):
		for light: SpotLight3D in _ceiling[room]:
			var bounce := 1.0 + 0.54 * (1.0 - _day_share)
			light.light_energy = _ceiling[room][light] * bounce * float(house._room_levels.get(room, 1.0))


func _screen(tv: Node3D) -> void:
	tv.picture.set_shader_parameter("polished", true)
	var light := SpotLight3D.new()
	light.name = "ScreenLight"
	light.spot_angle = 74.0
	light.spot_range = 3.6
	light.spot_attenuation = 1.0
	light.light_specular = 0.3
	light.visible = false
	_keep_in(light, tv.get_meta("room").name)
	tv.screen.add_child(light)
	light.global_position = tv.screen_middle() + tv.front * 0.08
	light.look_at(light.global_position + tv.front)
	_screens[tv.get_meta("room")] = light


func _spill(room: Node3D, colour: Color) -> void:
	var light: SpotLight3D = _screens.get(room)
	if light:
		light.visible = colour.v > 0.001
		if light.visible:
			light.light_color = colour / colour.v
			light.light_energy = 5.0 * colour.v


func _room_material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	# House._paint_one looks up this parameter before it writes the room
	# light. A shader default alone can read back as null on a new material.
	mat.set_shader_parameter("tint", Color.WHITE)
	Stuff.give(mat)
	return mat


func _cloth(style: int) -> ShaderMaterial:
	var mat := _room_material(Stuff.version(CLOTH))
	mat.set_shader_parameter("style", style)
	mat.set_shader_parameter("whole", Stuff.kind("velvet" if style == 2 else "carpet"))
	return mat


func _shingles(top: MeshInstance3D) -> void:
	top.set_surface_override_material(0, _room_material(ROOF))


func _fit(part: MeshInstance3D, room: String, spec: Array) -> bool:
	var key: String = spec[0]
	var turn := deg_to_rad(float(spec[1]))
	if not _sources.has(key):
		var scene := load(FOLDER + key + ".glb") as PackedScene
		if scene == null:
			return false
		var root := scene.instantiate()
		var item := root.find_child("*", true, false) as MeshInstance3D
		if item == null or item.mesh.get_surface_count() != 1:
			root.free()
			push_error("Expected one mesh and surface for PC model " + key)
			return false
		_sources[key] = item.mesh
		root.free()
	var box := part.get_aabb()
	var cache_key := [key, turn, box]
	if not _meshes.has(cache_key):
		_meshes[cache_key] = _placed_mesh(_sources[key], box, turn, key in ["mug", "bowl"])
	var finish := _cloth(2) if key == "sofa" else _glaze(part, room, key)
	_redraw(part, _meshes[cache_key], finish)
	if part.mesh.has_meta("well"):
		for child in part.get_children():
			if child is Vessel:
				child.well = part.mesh.get_meta("well")
				child.position = part.mesh.get_meta("foot")
	return true


# The additional GLBs have numbered placeholder materials. Reuse the original
# slots, including their UVs, textures and any behaviour-owned overrides.
func _joinery(rooms: Dictionary) -> void:
	var count := 0
	var drawn := 0
	for room: String in rooms:
		var level := house.get_node_or_null(room)
		if level == null:
			continue
		var made := {}      # the room's own copy of the paint for new colours
		var dressed := Stuff.model(room + "-edges")
		var scene := load(dressed if dressed else FOLDER + room + ".glb") as PackedScene
		if not scene:
			continue
		var root := scene.instantiate()
		for item: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var key: String = rooms[room].get(String(item.name), "")
			if key.is_empty():
				continue
			var part := level.find_child(key, true, false) as MeshInstance3D
			if not part or part.has_meta("user_model") or not part.mesh or part.has_meta("pc_canopy"):
				continue
			var model := item.mesh
			# A prop drawn for the PC (tools/blender/pc_props) may have one surface more, for colours of its own.
			var fresh := String(item.name).begins_with("drawn")
			var scripted := part.mesh.resource_path.is_empty()
			if scripted and not House.extras(item).get("over_code", false):
				if fresh:   # its script cut or built this shape when the room loaded, and the drawing does not know
					print("PC drawing of %s/%s is not shown: its script builds that shape" % [room, key])
				continue
			# Never change the imported paints. The same one can be
			# shared by a door and its trim, even when one gets batched.
			var worn: Array = range(part.mesh.get_surface_count()).map(part.get_active_material)
			if scripted and part.has_meta("paints"):
				for i in part.mesh.get_surface_count():   # the glass that the script put in stays
					var pane := worn[i] as BaseMaterial3D
					if pane and pane.transparency and not pane in part.get_meta("paints"):
						_keep_surface(part, i, pane)
				worn = part.get_meta("paints")
			var old := worn.size()
			if model.get_surface_count() != old and not (fresh and model.get_surface_count() == old + 1):
				push_warning("PC copy of %s/%s has other surfaces" % [room, key])
				continue
			part.mesh = model
			for i in old:
				part.set_surface_override_material(i, worn[i])
				model.surface_set_material(i, worn[i])   # whoever asks the mesh itself, for a name like "cap stove", gets the room's paint and no "Slot 3"
			if model.get_surface_count() > old:
				var paint := model.surface_get_material(old) as BaseMaterial3D
				if not made.has(paint):
					made[paint] = paint.duplicate()
					made[paint].vertex_color_use_as_albedo = true
					made[paint].roughness = .6
				part.set_surface_override_material(old, made[paint])
			if fresh:
				# With ink on, the new shape gives the outline. The old creases do not fit it.
				for child in part.get_children():
					if child is MeshInstance3D and child.material_override == house.ink_material:
						child.mesh = model
					elif child is MeshInstance3D and child.material_override == house.line_material:
						child.mesh = ArrayMesh.new()
				# The import made lighter copies of it for a distance. The room's one merged mesh has none.
				part.set_meta("no_batch", true)
				drawn += 1
			count += 1
		root.free()
	print("PC rounded %d meshes, %d of them drawn" % [count, drawn])


# What the scripts build out of plain boxes, rods and balls.
func _soften() -> void:
	for part: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		if part.mesh is PrimitiveMesh:
			part.mesh = Soft.of(part.mesh, part.get_active_material(0))
			for child in part.get_children():
				if child is MeshInstance3D and child.material_override == house.ink_material:
					child.mesh = part.mesh


func _keep_surface(part: MeshInstance3D, surface: int, paint: Material) -> void:
	var sheet := MeshInstance3D.new()
	sheet.mesh = ArrayMesh.new()
	sheet.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.mesh.surface_get_arrays(surface), [], {}, Stuff.kept(part.mesh, surface))
	sheet.set_surface_override_material(0, paint)
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.set_meta("no_ink", true)
	part.add_child(sheet)


func _floors(rooms: Dictionary) -> void:
	for room: String in rooms:
		var ground := house.get_node_or_null(room + "/floor") as MeshInstance3D
		if not ground or ground.has_meta("user_model") or ground.material_override:
			continue
		var spec: Array = rooms[room] if rooms[room] is Array else [rooms[room], 0]
		# Without a drawn pattern for it the floor keeps the plain grain of its own shader.
		var stuff: float = Stuff.kind(UNDERFOOT.get(spec[0], "")) if Stuff.on() else -1.0
		for i in ground.mesh.get_surface_count():
			var base := ground.get_active_material(i) as BaseMaterial3D
			if not base or base.albedo_texture:
				continue
			var mat := _room_material(Stuff.version(FLOOR) if stuff > 0.0 else FLOOR)
			mat.set_shader_parameter("whole", stuff)
			mat.set_shader_parameter("dye", base.get_meta("lit", base.albedo_color))
			mat.set_shader_parameter("style", UNDERFOOT.keys().find(spec[0]))
			if spec[1]:   # build_room.py stretches the tiles a little, so that whole ones fit
				var span := Vector2(ground.mesh.get_aabb().size.x, ground.mesh.get_aabb().size.z)
				mat.set_shader_parameter("tile_size", span / (span / float(spec[1])).round())
			ground.set_surface_override_material(i, mat)


func _furnish(rooms: Dictionary) -> int:
	if rooms.is_empty():
		return 0
	var dressed := Stuff.model("fittings")
	var scene := load(dressed if dressed else FOLDER + "fittings.glb") as PackedScene
	if not scene:
		return 0
	var root := scene.instantiate()
	var library := {}
	for item: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		library[String(item.name)] = item.mesh
	root.free()
	# The stock tank and lid are solid boxes. Replace just these shapes
	# when their PC drawings provide an open tank and removable cover.
	var shells := {}
	for body in house._solids.get_children():
		if body is StaticBody3D and body.collision_layer == Layers.HAND_WORLD and body.has_meta("prop"):
			var part: Node = body.get_meta("prop")
			if part.name in [&"toilet tank", &"toilet tank lid"]:
				shells[part] = body
	var lamps := {}
	for lamp in house.behaviours:
		if lamp is LAMP:
			for glow in lamp.glows:
				lamps[glow] = lamp
	var count := 0
	for room: String in rooms:
		var level := house.get_node_or_null(room)
		if level == null:
			continue
		var finish := _room_material(FURNITURE)
		var lit := finish.duplicate() as ShaderMaterial
		lit.set_shader_parameter("powered", true)
		for key: String in rooms[room]:
			var part := level.find_child(key, true, false) as MeshInstance3D
			var drawing: String = rooms[room][key]
			if drawing == "cistern-cap":
				continue   # fitted together with its tank
			var model := library.get(drawing) as Mesh
			if not part or not model or model.get_surface_count() != 1:
				push_warning("Missing PC fitting %s/%s (%s)" % [room, key, drawing])
				continue
			if part.has_meta("user_model"):
				continue
			if drawing == "washer-tank":
				# The tank goes in the existing engine bay. Keep the car's
				# washable skin, pitched frame and working hood intact.
				var car: Node = part.get_meta("behaviour", null)
				if car and library.has_all(["washer-cap", "washer-level"]):
					var bottle := preload("res://lib/car_washer.gd").new()
					bottle.fit(car, library, finish)
					count += 3
				continue
			if drawing == "cistern":
				if rooms[room].get("toilet tank lid") == "cistern-cap" and _plumb(part, library, finish, shells):
					count += 2
				continue
			if drawing in ["dome", "chain", "pull", "bulb"]:
				var fit := [drawing, part.get_aabb()]
				if not _meshes.has(fit):
					_meshes[fit] = _placed_mesh(model, part.get_aabb(), 0)
				model = _meshes[fit]
			_redraw(part, model, finish)
			if drawing == "toaster" and library.has_all(["toast-lift", "toast-dial"]):
				var toaster: Node = part.get_meta("behaviour", null)
				if toaster:
					toaster.fit_controls(part, library, finish)
					count += 2 + toaster.bread.size()
			if lamps.has(part):
				part.set_surface_override_material(0, null)
				lamps[part].replace_finish(part, finish, lit)
				part.tree_exiting.connect(_remove_glow.bind(part), CONNECT_ONE_SHOT)
			count += 1
	return count


func _plumb(tank: MeshInstance3D, library: Dictionary, finish: Material, shells: Dictionary) -> bool:
	if not library.has_all(["cistern-cap", "cistern_feed", "cistern_key", "cistern_float"]):
		return false
	var toilet := tank.get_parent() as MeshInstance3D
	var lid := toilet.get_node_or_null("toilet tank lid") as MeshInstance3D
	if not shells.has(tank) or not shells.has(lid) or lid.has_meta("user_model") or toilet.has_meta("user_model"):
		return false
	var wc: Node = toilet.get_meta("behaviour")
	var block := tank.global_transform * tank.mesh.get_aabb()
	var centre: Vector3 = wc.water.global_transform * wc.water.mesh.get_aabb().get_center()
	var front := (centre - block.get_center()) * Vector3(1, 0, 1)
	var frame := Basis.looking_at(-front, Vector3.UP)
	var top := lid.global_transform * lid.mesh.get_aabb().get_center()
	var foot := block.get_center() - Vector3.UP * block.size.y * .5
	shells[tank].free()
	shells[lid].free()
	tank.global_transform = Transform3D(frame, foot)
	lid.global_transform = Transform3D(frame, top)
	_redraw(tank, library.cistern, finish)
	_redraw(lid, library["cistern-cap"], finish)
	var info := House.extras(lid).duplicate()
	info.tag = "grabbable"
	lid.set_meta("extras", info)
	var reservoir := preload("res://lib/toilet_cistern.gd").new()
	reservoir.fit(wc, tank, lid, library, finish, house)
	return true


func _remove_glow(part: MeshInstance3D) -> void:
	part.material_override = null


func _redraw(part: MeshInstance3D, model: Mesh, finish: Material) -> void:
	# Release old surface overrides before shrinking a multi-material prop
	# to one slot. Otherwise the renderer can retain a dead material RID.
	for i in part.get_surface_override_material_count():
		part.set_surface_override_material(i, null)
	part.mesh = model
	part.set_surface_override_material(0, finish)
	# With ink enabled, the smooth model supplies its own silhouette. The old
	# polygon creases would draw a wire cage around a round handle.
	for child in part.get_children():
		if child is MeshInstance3D and child.material_override == house.ink_material:
			child.mesh = part.mesh
		elif child is MeshInstance3D and child.material_override == house.line_material:
			child.mesh = ArrayMesh.new()


# House paints a room's materials together, so its matching cups can share one.
func _glaze(part: MeshInstance3D, room: String, key: String) -> ShaderMaterial:
	var colour := Color.WHITE
	if key == "dessert_spoon":
		colour = Color("#bfcede")
	elif key in ["bowl", "mug"]:
		var base := part.get_active_material(0) as BaseMaterial3D
		if base:
			colour = base.get_meta("lit", base.albedo_color)
	var finish := [room, key, colour]
	if not _finishes.has(finish):
		var mat := _room_material(GLAZE)
		mat.set_shader_parameter("silver", key == "dessert_spoon")
		mat.set_shader_parameter("whole", Stuff.kind("chrome" if key == "dessert_spoon" else "china"))
		mat.set_shader_parameter("dye", colour)
		_finishes[finish] = mat
	return _finishes[finish]


# Bake the spec's turn into the vertices just like build_room.py. Measure the
# rotated points directly since a mug at an angle barely fills its bounding box.
func _placed_mesh(source: Mesh, target: AABB, turn: float, dish := false) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var well := _profile(points, normals) if dish else PackedVector3Array()
	var rotation := Basis(Vector3.UP, turn)
	var box := AABB(rotation * points[0], Vector3.ZERO)
	for i in points.size():
		points[i] = rotation * points[i]
		box = box.expand(points[i])
	var scale := target.size / box.size
	for i in points.size():
		points[i] = (points[i] - box.position) * scale + target.position
		normals[i] = ((rotation * normals[i]) / scale).normalized()
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var result := ArrayMesh.new()
	if not well.is_empty():
		for i in well.size():
			well[i] *= scale
		result.set_meta("well", well)
		result.set_meta("foot", target.position - box.position * scale)
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Stuff.kept(source, 0))
	result.surface_set_material(0, source.surface_get_material(0))
	return result


# Look down one meridian of each turned Blender dish, clear of the handle.
# Integrating the rings once gives an inexpensive table at equal volumes.
# It keeps a small pour above the thick foot and fills a flared rim to its wall.
func _profile(points: PackedVector3Array, normals: PackedVector3Array) -> PackedVector3Array:
	var rings: Array[Vector2] = []
	var floor_y := 0.0
	var lip := 0.0
	for i in points.size():
		var p := points[i]
		if absf(p.x) > 0.00001:
			continue
		lip = maxf(lip, p.y)
		if absf(p.z) < 0.00001:
			floor_y = maxf(floor_y, p.y)
		elif p.z > 0.0 and normals[i].z < -0.01:
			rings.append(Vector2(p.y, p.z))
	rings.sort()
	var profile := PackedVector3Array()
	var volumes := PackedFloat32Array()
	var volume := 0.0
	for ring in rings:
		if ring.x < floor_y - 0.00001 or ring.x > lip * 0.975:
			continue
		if not profile.is_empty():
			var prev := profile[-1]
			if ring.x <= prev.y + 0.00001:
				continue
			# Frustum volume. The constant pi / 3 cancels in the fraction.
			volume += (ring.x - prev.y) * (prev.x * prev.x + prev.x * ring.y + ring.y * ring.y)
		profile.append(Vector3(ring.y, ring.x, ring.y))
		volumes.append(volume)
	var table := PackedVector3Array()
	if volume <= 0.0:
		return table
	var upper := 1
	for i in 33:
		var target := volume * i / 32.0
		while upper + 1 < volumes.size() and target > volumes[upper]:
			upper += 1
		var t := inverse_lerp(volumes[upper - 1], volumes[upper], target)
		table.append(profile[upper - 1].lerp(profile[upper], t))
	return table
