# A millimetre of rain over a square metre gives one litre. Keep the water
# together in short batches on its way from the eaves to the street.
extends Node3D

const Cover := preload("res://lib/rain_cover.gd")
const STEP := 0.2
const EAVES := 5       # steps in the gutters
const DOWNPIPE := 3    # then down to the grates
const BURIED := 10     # then along the buried line to the street
const TRANSIT := EAVES + DOWNPIPE + BURIED
const HOT_AREA := 0.2  # m² of hot coals under the open sky
const COOLING := 36.0  # like a bath's gain, compress time for heat loss alone
const DRIES := 180.0   # seconds until what stood in the rain is dry again, as the streets of the town

var roof_area := 0.0
var street: WaterDrain
var outlets := PackedVector3Array()
var flow_lps := 0.0
var _weather: Node
var _view: RoomView
var _vessels: Array[Vessel] = []
var _cover_test := PhysicsRayQueryParameters3D.new()
var _rate := 0.0
var stopped := -1000000   # the millisecond in which the last rain ended
var _elapsed := 0.0
var _depth := 0.0
var _line := PackedFloat64Array()
var _next := 0
var _waiting := 0.0
var _channels: MeshInstance3D
var _spouts: MeshInstance3D
var _sump: MeshInstance3D
var _hands: Array[XRController3D]
var _falls: Array[Water] = []
var _areas := PackedFloat64Array()
var _active := 0      # which outlets currently use a physical stream
var _blocked := 0     # items left under an outlet, including a cup on the grate
var _batch := 0       # water at the outlets this step, before the buried line
var _probe := PhysicsRayQueryParameters3D.new()
var windows: Node
var basement: WaterDrain


func setup(app: Node, weather: Node) -> void:
	set_physics_process(false)
	_weather = weather
	_view = app.house.view
	_hands = app.player.hands
	_probe.collision_mask = Layers.ITEMS | Layers.MOVING | Layers.HINGED
	_line.resize(TRANSIT)
	_cover_test.collision_mask = Layers.HAND_WORLD | Layers.ITEMS | Layers.HINGED | Layers.MOVING
	_vessels.assign(get_tree().get_nodes_in_group(Vessel.GROUP))
	# Lighter fluid normally makes this on its first pour. Have it ready for
	# rain along with all the other possible sources, even while unlit.
	FluidTrail.for_house(app.house, app)
	_fit_pipes(app.house)
	if Settings.pc_detail:
		windows = preload("res://lib/window_rain.gd").new()
		add_child(windows)
		windows.setup(app.house, weather.cover)
		var laundry := app.house.get_node_or_null("basement/laundry sink") as MeshInstance3D
		if laundry and street:
			basement = preload("res://lib/basement_sump.gd").new()
			laundry.get_parent().add_child(basement)
			basement.setup(app.house, laundry)


func set_rain(mm_per_hour: float) -> void:
	if _rate > 0.0 and mm_per_hour <= 0.0:
		stopped = Time.get_ticks_msec()
	_rate = maxf(0.0, mm_per_hour)
	if windows and _weather.mode != "hurricane":
		windows.clear()
	if _rate > 0.0 and not is_physics_processing():
		set_physics_process(true)


# How much of the rain lies on what stands under the open sky: all while it falls, none three minutes later.
func lies() -> float:
	return 1.0 if _rate > 0.0 else clampf(1.0 - (Time.get_ticks_msec() - stopped) * 0.001 / DRIES, 0.0, 1.0)


func _physics_process(dt: float) -> void:
	# Integrate even the last fraction of a shower when the weather changes.
	if flow_lps > 0.0:
		_pour(minf(dt, STEP - _elapsed))
	_depth += _rate * dt / 3600.0
	_elapsed += dt
	if _elapsed < STEP:
		return
	_elapsed -= STEP
	if _depth > 0.0:
		_collect(_depth)
		_cool(_depth)
		if windows and _weather.mode == "hurricane":
			windows.advance(_depth, STEP)
	if street:
		_route(_depth * roof_area)
		# A physics tick can straddle two batches. Deliver the fraction from
		# the new batch at its own rate, even on the first and last drops.
		if flow_lps > 0.0:
			_pour(_elapsed)
	_depth = 0.0
	if _rate == 0.0 and WaterDrain.roof_transit_litres == 0.0:
		_elapsed = 0.0
		set_physics_process(false)


func _exit_tree() -> void:
	WaterDrain.roof_transit_litres = 0.0


func _open_sky(point: Vector3) -> bool:
	if not _weather.exposed(point):
		return false
	# A plate laid over a cup or a lid set on the grill can also shelter it.
	# Only ask the physics about a mouth or a flame already clear of roofs.
	_cover_test.from = point + Vector3.UP * 0.005
	_cover_test.to = point + _weather.cover.upstream * 1.5
	return get_world_3d().direct_space_state.intersect_ray(_cover_test).is_empty()


func _collect(depth: float) -> void:
	for vessel in _vessels:
		if not is_instance_valid(vessel) or vessel.sealed or not vessel.is_visible_in_tree():
			continue
		var frame := vessel.global_transform
		if frame.basis.y.y < 0.5:
			continue  # tipped over, as for Vessel.catches()
		var rim := frame * Vector3(0, vessel.deep, 0)
		if not _open_sky(rim):
			continue
		var area := vessel.mouth.x * vessel.mouth.y * (PI if vessel.round else 4.0)
		var litres := depth * area * maxf(frame.basis.y.dot(_weather.cover.upstream), 0.0)
		if litres > 0.0:
			WaterDrain.caught_rain_litres += litres
			vessel.add(litres)
			var spot := Vector3(randf_range(-0.55, 0.55) * vessel.mouth.x, 0.0, randf_range(-0.55, 0.55) * vessel.mouth.y)
			vessel.stir_ripples_at(vessel.surface() + frame.basis * spot)


# Rain on what burns in the open: each fire's share for the bed under it.
func _cool(depth: float) -> void:
	for source: Node in Fire.blaze.fed.keys():   # one that goes out leaves the list
		for point: Vector3 in source.flame_points() if source.has_method(&"flame_points") else []:
			if not _open_sky(point):
				continue
			var litres := HOT_AREA * depth
			WaterDrain.steam_rain_litres += litres
			WaterDrain.record_evaporation(litres)
			Fire.douse(get_tree(), point, 0.05, litres * COOLING, source)
			break  # the grill's three flame tips share one bed of coals


func _route(litres: float) -> void:
	WaterDrain.roof_rain_litres += litres
	# Only divert what made it past the downspouts and through the buried pipe.
	# The same litre cannot land in a bucket, the sump and the street.
	var arrived := _line[_next]
	if basement and arrived > 0.0 and _weather.mode == "hurricane":
		arrived -= basement.backflow(arrived, roof_area, STEP)
	_waiting += arrived
	_line[_next] = litres
	_batch = (_next + BURIED) % TRANSIT
	flow_lps = _line[_batch] / STEP
	_blocked = 0
	if flow_lps > 0.0:
		var space := get_world_3d().direct_space_state
		for i in outlets.size():
			_probe.from = outlets[i]
			_probe.to = Vector3(_probe.from.x, _falls[i].return_grate.end.y, _probe.from.z)
			if not space.intersect_ray(_probe).is_empty():
				_blocked |= 1 << i
	elif _active:
		_switch(0)
	_next = (_next + 1) % TRANSIT
	# A restricted grate can back up. Only subtract what it really took.
	street.draining_rate = 0.0
	_waiting -= street.accept_runoff(_waiting, Water.COLOUR, STEP)
	var transit := _waiting
	for batch in _line:
		transit += batch
	WaterDrain.roof_transit_litres = transit
	if transit == 0.0:
		street.draining_rate = 0.0
	var front := not _view.on or _view.drawn.has("room front-porch")
	var yard := front or _view.drawn.has("room back-yard")
	_channels.visible = yard and litres > 0.0
	_spouts.visible = yard and flow_lps > 0.0
	_sump.visible = front and (_waiting > 0.0 or street.draining_rate > 0.0)


# A hand needs an immediate response. A cup left on a grate continues
# filling after the hand leaves. Distant, empty falls share one cheap mesh.
func _pour(dt: float) -> void:
	var needed := _blocked
	for hand in _hands:
		var at := hand.global_position
		for i in outlets.size():
			if at.distance_squared_to(outlets[i]) < 0.48 * 0.48:
				needed |= 1 << i
	if needed != _active:
		_switch(needed)
	if _active == 0 or dt <= 0.0:
		return
	for i in outlets.size():
		if not (_active & (1 << i)):
			continue
		var fall := _falls[i]
		fall.flow = flow_lps * _areas[i] / roof_area / Water.FULL
		fall.poured = 0.0
		fall.advance(dt)
		var used := clampf(fall.poured, 0.0, _line[_batch])
		_line[_batch] -= used
		WaterDrain.roof_transit_litres -= used


func _switch(needed: int) -> void:
	_active = needed
	var mesh := _spouts.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if needed != (1 << outlets.size()) - 1:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in outlets.size():
			if needed & (1 << i):
				continue
			_falls[i].flow = 0.0
			_stream(mesh, outlets[i], _falls[i].return_grate.end.y + 0.002)
		mesh.surface_end()


# All roof and grate positions come from the built yard. Only a roof with its
# own gutter, outlet and sump feeds this drain. The neighbour's roof is separate.
func _fit_pipes(house: House) -> void:
	var grate := house.get_node_or_null("front-porch/street storm drain") as MeshInstance3D
	if not grate:
		return
	var roofs: Array[Dictionary] = []
	var channels := ImmediateMesh.new()
	var spouts := ImmediateMesh.new()
	channels.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	spouts.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for roof: Dictionary in house.layout.get("roofs", []):
		var prefix: String = roof.room + "/" + roof.name
		var channel := house.get_node_or_null(prefix + " gutter") as MeshInstance3D
		var spout := house.get_node_or_null(prefix + " outlet") as MeshInstance3D
		var sump := house.get_node_or_null(prefix + " sump") as MeshInstance3D
		if not channel or not spout or not sump:
			continue
		roofs.append(roof)
		var gutter := channel.global_transform * channel.get_aabb()
		var a := gutter.get_center()
		var b := a
		var along := Vector3.AXIS_Z if gutter.size.z > gutter.size.x else Vector3.AXIS_X
		a[along] = gutter.position[along] + 0.018
		b[along] = gutter.end[along] - 0.018
		var tube := spout.global_transform * spout.get_aabb()
		var foot := sump.global_transform * sump.get_aabb()
		var mouth := tube.get_center()
		mouth.y = tube.position.y
		mouth.z = foot.get_center().z
		outlets.append(mouth)
		var fall := Water.new()
		fall.return_grate = foot
		add_child(fall)
		fall.global_position = mouth
		_falls.append(fall)
		var join := a
		join[along] = clampf(mouth[along], a[along], b[along])
		var across := Vector3.RIGHT if along == Vector3.AXIS_Z else Vector3.BACK
		_strip(channels, a, join, across * 0.039)
		_strip(channels, b, join, across * 0.039)
		_stream(spouts, mouth, foot.end.y + 0.002)
	if roofs.is_empty():
		return
	roof_area = _catchment(roofs)
	channels.surface_end()
	spouts.surface_end()
	var streaks := Water.stream_paint(Water.COLOUR.darkened(0.22))
	_channels = _water_mesh(channels, streaks)
	_spouts = _water_mesh(spouts, streaks)
	var box := grate.global_transform * grate.get_aabb()
	street = WaterDrain.new()
	street.drain_id = &"front-porch/street storm drain"
	street.drain_kind = &"roof_runoff"
	street.slope_radius = 2.0
	add_child(street)
	street.global_position = Vector3(box.get_center().x, box.end.y, box.get_center().z)
	var plane := PlaneMesh.new()
	plane.size = Vector2(box.size.x, box.size.z) * 0.95
	var surface := Water.surface_paint(Water.COLOUR.darkened(0.38), false)
	surface.set_shader_parameter("ripple", 0.65)
	_sump = _water_mesh(plane, surface)
	_sump.global_position = street.global_position + Vector3.UP * 0.003


func _water_mesh(mesh: Mesh, paint: Material) -> MeshInstance3D:
	var water := MeshInstance3D.new()
	water.set_meta("no_ink", true)
	water.mesh = mesh
	water.material_override = paint
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.visible = false
	add_child(water)
	return water


static func _strip(mesh: ImmediateMesh, a: Vector3, b: Vector3, half: Vector3, u0 := 0.0, u1 := 1.0) -> void:
	for uv: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
		mesh.surface_set_uv(Vector2(lerpf(u0, u1, uv.x), uv.y))
		mesh.surface_add_vertex(a.lerp(b, uv.y) + half * (2.0 * uv.x - 1.0))


# A narrow stream with depth from either eye. Lay all five in one draw.
static func _stream(mesh: ImmediateMesh, top: Vector3, low: float) -> void:
	var base := Vector3(top.x, low, top.z)
	for i in 8:
		var angle := (float(i) + 0.5) * TAU / 8.0
		var normal := Vector3(cos(angle), 0, sin(angle))
		var mid := normal * 0.009
		_strip(mesh, top + mid, base + mid, Vector3.UP.cross(mid) * tan(PI / 8.0), (i + 1) / 8.0, i / 8.0)


# The roof seen from the front and the one seen from the back overlap.
# Split at their edges once and count each patch of sky only once.
func _catchment(roofs: Array[Dictionary]) -> float:
	_areas.resize(roofs.size())
	var xs: Array[float] = []
	var zs: Array[float] = []
	var faces: Array[Rect2] = []
	var holes: Array = []
	for roof in roofs:
		var parts: Array[Rect2] = []
		for bounds: Array in [roof.box] + roof.cut:
			var box := Cover.bounds(bounds)
			var rect := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
			parts.append(rect)
			xs.append_array([rect.position.x, rect.end.x])
			zs.append_array([rect.position.y, rect.end.y])
		faces.append(parts.pop_front())
		holes.append(parts)
	xs.sort()
	zs.sort()
	var area := 0.0
	for x in range(1, xs.size()):
		for z in range(1, zs.size()):
			var mid := Vector2((xs[x] + xs[x - 1]) * 0.5, (zs[z] + zs[z - 1]) * 0.5)
			var covered := 0
			for i in faces.size():
				if not faces[i].has_point(mid):
					continue
				var cut := false
				for hole: Rect2 in holes[i]:
					if hole.has_point(mid):
						cut = true
						break
				if not cut:
					covered |= (1 << i)
			if covered:
				# Opposite eaves sharing the same roof divide its catchment.
				var patch := (xs[x] - xs[x - 1]) * (zs[z] - zs[z - 1])
				var count := 0
				for i in faces.size():
					if covered & (1 << i):
						count += 1
				for i in faces.size():
					if covered & (1 << i):
						_areas[i] += patch / count
				area += patch
	return area
