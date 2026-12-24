## Shows the water that the grid moves. One ribbon lies along every gutter in town, and the roof drains,
## the grates and the wash down the hills are in the same meshes. The shader opens each part as wide as
## the flow in `rates`, so nothing here moves a vertex, and in dry weather nothing is drawn or run.
extends Node3D

const FLOW := preload("stream.gdshader")
const Ironwork := preload("ironwork.gd")
const STEP := 0.25
const AREA := 110.0        # one mesh for each square of town this wide
const RANGE := 150.0
const WIDE := 128          # of the picture that carries the rates
# Across the gutter, close together where the water has its edge most of the time.
const ACROSS := [0.002, 0.11, 0.22, 0.33, 0.448, 0.75, 1.15, 1.7]
const HEAR := 12.0
const VOICES := ["sump_inflow", "sump_inflow", "rain_gutter"]
enum { STREAM, FALL, PAST, SPOUT, FAN, SHEET, DROP }

var _grid: Node
var _head: Node3D
var _weather: Node
var _plan: RefCounted
var _water := Node3D.new()
var _flow := ShaderMaterial.new()
var _rates: Image
var _texture: ImageTexture
var _clock := 0.0
var _rain := 0.0
var _wash := 0.0
var _voices: Array[AudioStreamPlayer3D] = []
var _near := {}            # Vector2i -> [[place, index in the rates, is it an inlet], ...]
var _lots: Array
# What the roof drains show, by lot.
var _last: Array:
	get:
		return range(_lots.size()).map(func(i: int) -> float: return _grid.litres_per_second(i))


class Batch:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var tints := PackedColorArray()
	var index := PackedInt32Array()

	func point(at: Vector3, where: Vector2, rate: float, part: int, tint: Color) -> int:
		points.push_back(at)
		normals.push_back(Vector3.UP)
		uv.push_back(where)
		uv2.push_back(Vector2(rate, part))
		tints.push_back(tint)
		return points.size() - 1

	# Join the last two rows of `count` points.
	func strip(count: int) -> void:
		var b := points.size() - count
		var a := b - count
		for k in count - 1:
			index.append_array([a + k, a + k + 1, b + k, b + k, a + k + 1, b + k + 1])


func setup(app: Node, lots: Array, grid: Node) -> void:
	set_process(false)
	_grid = grid
	_head = app.get("head")
	_weather = app.weather
	_lots = lots
	_plan = grid.streets.plan
	add_child(_water)
	_water.hide()
	var size: int = grid.streets.flows.size() / 2
	_rates = Image.create_empty(WIDE, ceili(size / float(WIDE)) + 1, false, Image.FORMAT_RGF)
	_texture = ImageTexture.create_from_image(_rates)
	_flow.shader = FLOW
	_flow.set_shader_parameter("rates", _texture)
	var batches := {}
	var times := PackedFloat32Array()      # how long the water takes to its grate
	for reach in _plan.reaches:
		var middle: Vector2 = reach.points[reach.points.size() / 2]
		times.push_back(_ribbon(_batch(batches, middle), reach))
	for n in _plan.inlets.size():
		_inlet(_batch(batches, _plan.inlets[n].at), n, times)
	for n in lots.size():
		if _plan.spouts[n].has("cell"):
			_spout(_batch(batches, _plan.spouts[n].at), n, lots[n].outlet)
	_hills(batches)
	for key: Vector2i in batches:
		_finish(batches[key], key)
	for sound: String in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.stream = Sounds.looping(sound)
		voice.unit_size = 1.7
		voice.max_distance = HEAR + 4.0
		voice.pitch_scale = 0.92 if _voices.size() == 1 else 1.0
		voice.volume_linear = 0.0
		add_child(voice)
		_voices.append(voice)
	_weather.climate_changed.connect(_climate)
	_climate()


func _batch(batches: Dictionary, at: Vector2) -> Batch:
	var key := Vector2i((at / AREA).floor())
	if not batches.has(key):
		batches[key] = Batch.new()
	return batches[key]


func _finish(batch: Batch, key: Vector2i) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = batch.points
	arrays[Mesh.ARRAY_NORMAL] = batch.normals
	arrays[Mesh.ARRAY_TEX_UV] = batch.uv
	arrays[Mesh.ARRAY_TEX_UV2] = batch.uv2
	arrays[Mesh.ARRAY_COLOR] = batch.tints
	arrays[Mesh.ARRAY_INDEX] = batch.index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var part := MeshInstance3D.new()
	part.name = "Water %d %d" % [key.x, key.y]
	part.mesh = mesh
	part.material_override = _flow
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.extra_cull_margin = 0.5
	part.set_meta(&"no_ink", true)
	part.visibility_range_end = RANGE + mesh.get_aabb().size.length() * 0.5
	_water.add_child(part)


static func _pace(fall: float) -> float:
	return 0.3 + 6.0 * sqrt(fall)


# COLOR along a stream: how far it has opened from the crown of the street, then how close it is to the
# grate; its pace; the height of this point over the bottom of the gutter; and the slant of the gutter.
func _ribbon(batch: Batch, reach: RefCounted) -> float:
	var inlet: RefCounted = _plan.inlets[reach.inlet]
	var first: int = reach.first
	var from: float = _plan.GRATE if reach.above >= 0 else 0.0
	var to: float = reach.length - (0.20 if inlet.home else _plan.GRATE)
	var stops := [from]
	var bends := Array(reach.far)
	bends.append(from + 2.5)      # below an inlet: by here it is as wide as the first cell says
	bends.sort()
	for s: float in bends:
		if s > from + 0.3 and s < to - 0.3:
			stops.append(s)
	for s: float in [to - 0.9, to - 0.35]:
		if s > stops[-1] + 0.05:
			stops.append(s)
	stops.append(to)
	var before := from
	var time := fposmod(first * 7.31, 60.0)      # or both sides of a street carry the same ripples
	var k := 0
	var per: float = reach.length / reach.cells
	for s: float in stops:
		while k < reach.far.size() - 2 and s > reach.far[k + 1]:
			k += 1
		var share := clampf((s - reach.far[k]) / (reach.far[k + 1] - reach.far[k]), 0.0, 1.0)
		var foot: Vector2 = reach.points[k].lerp(reach.points[k + 1], share)
		var out: Vector2 = reach.outs[k].lerp(reach.outs[k + 1], share)
		var pace := _pace(reach.fall[clampi(int(s / per), 0, reach.cells - 1)])
		time += (s - before) / pace
		before = s
		var open := 1.0 if reach.above >= 0 else clampf(s / 6.0, 0.0, 1.0)
		var rush := clampf((s - to + 0.9) / 0.9, 0.0, 1.0)
		var cell: float = first + clampf(s / per - 0.5, 0.0, reach.cells - 1.0)
		if s == from and reach.above >= 0:
			cell = -float(_plan.cell_count + reach.above)
		var bed := ACROSS.map(func(o: float) -> Vector3: return _plan.surface(foot + out * o))
		var low: float = bed[0].y
		var slant: float = (bed[4].y - low) / 0.448
		for n in ACROSS.size():
			var at: Vector3 = bed[n]
			batch.point(at + Vector3.UP * (Ironwork.ROAD_RISE + 0.007), Vector2(ACROSS[n], time), cell, STREAM,
					Color(open * 0.5 + rush * 0.5, pace * 0.25, (at.y - low) * 4.0, slant * 2.0))
		if s > from:
			batch.strip(ACROSS.size())
	return time


func _inlet(batch: Batch, n: int, times: PackedFloat32Array) -> void:
	var inlet: RefCounted = _plan.inlets[n]
	var rate: int = _plan.cell_count + n
	var where: Vector3 = _plan.surface(inlet.at + inlet.out * 0.2)
	_listen(where, rate, true)
	if inlet.home:
		return
	var f: Transform3D = Ironwork.frame(_plan, inlet.at, inlet.out, true)
	var slant := maxf(f.basis.z.y, 0.0) * 2.0
	var along3 := Vector2(inlet.out.y, -inlet.out.x)
	for m: int in inlet.from:
		var reach: RefCounted = _plan.reaches[m]
		# It runs out over the bars, bending in to the mouth, and is gone between them.
		var last: Vector2 = reach.points[-1] - reach.points[-2]
		var way := signf(last.dot(along3))
		var rows := [Vector2(-0.01, 0.008), Vector2(0.05, 0.002), Vector2(0.17, -0.002), Vector2(0.29, -0.004),
				Vector2(0.41, -0.006), Vector2(0.53, -0.008)]
		for k in rows.size():
			for o: float in [0.002, 0.13, 0.26, 0.39]:
				batch.point(f * Vector3(way * (rows[k].x - _plan.GRATE), rows[k].y, o * (1.0 - 0.07 * k)), Vector2(o, times[m] + k * 0.09),
						reach.first + reach.cells - 1, FALL, Color(1.0, 0.5, k / 5.0, slant))
			if k:
				batch.strip(4)
	# What the grate can't take shoots over it, or stands on it.
	var flow := 1.0
	if inlet.next >= 0:
		var on: RefCounted = _plan.reaches[inlet.next]
		flow = signf((on.points[1] - on.points[0]).dot(along3))
	for s: float in [-1.0, 0.0, 1.0]:
		var foot: Vector2 = inlet.at + along3 * (s * flow * _plan.GRATE)
		var low: float = _plan.surface(foot + inlet.out * ACROSS[0]).y
		for o: float in ACROSS:
			var at: Vector3 = _plan.surface(foot + inlet.out * o)
			batch.point(at + Vector3.UP * (Ironwork.ROAD_RISE + 0.009), Vector2(o, (s + 1.0) * 0.6), rate, PAST,
					Color(0.5, 0.25, (at.y - low) * 4.0, slant))
		if s > -1.0:
			batch.strip(ACROSS.size())
	for k in 6:
		_drop(batch, f * Vector3(-0.42 + k * 0.17, 0.0, 0.14 + 0.05 * (k % 3)), rate, k, 0.0)


func _drop(batch: Batch, at: Vector3, rate: int, k: int, second: float) -> void:
	var first := batch.points.size()
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		batch.point(at, corner, rate, DROP + k, Color(second, 0, 0, 0))
	batch.index.append_array([first, first + 1, first + 2, first + 2, first + 1, first + 3])


func _spout(batch: Batch, n: int, outlet: Vector3) -> void:
	var spout: Dictionary = _plan.spouts[n]
	var rate: int = _plan.cell_count + _plan.inlets.size() + n
	var f: Transform3D = Ironwork.frame(_plan, spout.at, spout.out, false)
	_listen(f.origin, rate, false)
	const HALF := 0.036
	for k in 6:
		var t := k / 5.0
		var middle := Vector3(0.0, 0.074 - 0.062 * t * t, 0.022 + 0.105 * t)
		var lift := Vector3(0.0, 0.024 - 0.010 * t, 0.010 * t)
		for side in 5:
			var a := (side - 2) * 0.5
			batch.point(f * (middle + Vector3(a * HALF, 0.0, 0.0) + lift * (1.0 - a * a)), Vector2(a, t), rate, SPOUT, Color(0, 0, 0, 0))
		if k:
			batch.strip(5)
	var g: Transform3D = Ironwork.frame(_plan, spout.at, spout.out, true)
	var way := signf(spout.flow.dot(Vector2(spout.out.y, -spout.out.x)))
	for s: float in [-0.16, 0.95]:
		for o: float in [0.002, 0.42]:
			batch.point(g * Vector3(way * s, 0.021 - o * minf(g.basis.z.y, 0.05), o), Vector2(o, s), rate, FAN, Color(0, 0, 0, 0))
	batch.strip(2)
	for k in 4:
		_drop(batch, f * Vector3(-0.03 + k * 0.02, 0.012, 0.125), rate, k, 0.0)
	# From the downpipe into its collar.
	for k in 2:
		for side in 7:
			var p := Vector3.BACK.rotated(Vector3.UP, TAU * side / 6.0) * (0.043 - 0.006 * k)
			batch.point(outlet + p + Vector3.UP * (0.115 - 0.14 * k), Vector2((side % 2) * 0.35, k * 0.7), rate, SPOUT, Color(1, 0, 0, 0))
	batch.strip(7)
	for k in 3:
		_drop(batch, outlet + Vector3.UP * 0.05, rate, k, 1.0)


# Rain runs straight down the road where it is steep, zebras and all.
func _hills(batches: Dictionary) -> void:
	var land: RefCounted = _plan.land
	for axis in 2:
		var lines: PackedFloat32Array = land.zs if axis == 0 else land.xs
		var ends: PackedFloat32Array = land.xs if axis == 0 else land.zs
		var cuts: PackedFloat32Array = land._town.xs if axis == 0 else land._town.zs
		for n in lines.size():
			var time := 0.0
			var open := false
			for k in cuts.size() - 1:
				if cuts[k] < ends[0] or cuts[k + 1] > ends[-1]:
					continue
				var a: float = land.along_avenue(n, cuts[k]) if axis == 0 else land.along_street(n, cuts[k])
				var b: float = land.along_avenue(n, cuts[k + 1]) if axis == 0 else land.along_street(n, cuts[k + 1])
				var fall := absf(a - b) / (cuts[k + 1] - cuts[k])
				if fall < 0.022:
					open = false
					continue
				var spend := (cuts[k + 1] - cuts[k]) / _pace(fall) * signf(a - b)
				var middle := Vector2((cuts[k] + cuts[k + 1]) * 0.5, lines[n])
				var batch := _batch(batches, middle if axis == 0 else Vector2(middle.y, middle.x))
				for s: float in [cuts[k], cuts[k + 1]]:
					for o: float in [-3.0, 0.0, 3.0]:
						var at := Vector2(s, lines[n] + o) if axis == 0 else Vector2(lines[n] + o, s)
						batch.point(_plan.surface(at) + Vector3.UP * (Ironwork.ROAD_RISE + 0.004),
								Vector2(o + 3.0, time if s == cuts[k] else time + spend), 0, SHEET, Color(0, 0, 0, 0))
				batch.strip(3)
				time += spend


func _listen(at: Vector3, rate: int, inlet: bool) -> void:
	var key := Vector2i(floori(at.x / HEAR), floori(at.z / HEAR))
	if not _near.has(key):
		_near[key] = []
	_near[key].append([at, rate, inlet])


# --- running ---------------------------------------------------------------------------------------

func _climate() -> void:
	var frozen: bool = _weather.mode in Settings.SNOW_LEVELS
	_flow.set_shader_parameter("ice", 1.0 if frozen else 0.0)
	# A storm's last leaves are still going down after it.
	var leaves: float = {"hurricane": 0.7, "storm": 0.35}.get(_weather.mode, 0.2 if _grid.flowing() else 0.0)
	_flow.set_shader_parameter("leaves", 1.0 if _weather.season == "autumn" else leaves)
	if frozen:
		_water.show()
		_hush()
	elif not is_processing():
		_water.hide()


func set_rain(mm_per_hour: float) -> void:
	_rain = maxf(mm_per_hour, 0.0)
	if (_rain > 0.0 or _grid.flowing()) and not is_processing():
		_water.show()
		_clock = STEP
		set_process(true)


func _process(dt: float) -> void:
	_clock += dt
	if _clock < STEP:
		return
	_wash = move_toward(_wash, clampf(_rain / 40.0, 0.0, 1.0), _clock * 0.08)
	_clock = 0.0
	_flow.set_shader_parameter("wash", _wash)
	var bytes: PackedByteArray = _grid.streets.flows.to_byte_array()
	bytes.resize(_rates.get_width() * _rates.get_height() * 8)
	_rates.set_data(_rates.get_width(), _rates.get_height(), false, Image.FORMAT_RGF, bytes)
	_texture.update(_rates)
	if _rain == 0.0 and _wash == 0.0 and not _grid.flowing():
		_water.visible = _weather.mode in Settings.SNOW_LEVELS
		_hush()
		set_process(false)
		return
	_hear()


func _hush() -> void:
	for voice in _voices:
		voice.stop()
		voice.volume_linear = 0.0


# The two nearest inlets and the nearest roof drain, each as loud as its flow.
func _hear() -> void:
	var ear := _head.global_position
	var middle := Vector2i(floori(ear.x / HEAR), floori(ear.z / HEAR))
	var best := [null, null, null]
	var far := [HEAR, HEAR, HEAR]
	if is_visible_in_tree() and _weather.mode not in Settings.SNOW_LEVELS:
		for x in range(middle.x - 1, middle.x + 2):
			for z in range(middle.y - 1, middle.y + 2):
				for place: Array in _near.get(Vector2i(x, z), []):
					var d := ear.distance_to(place[0])
					if place[2] and d < far[0]:
						far[1] = far[0]
						best[1] = best[0]
						far[0] = d
						best[0] = place
					elif d < far[1 if place[2] else 2]:
						far[1 if place[2] else 2] = d
						best[1 if place[2] else 2] = place
	# Keep an inlet on the voice that already has it, so walking past two of them never makes a jump.
	if best[0] and _voices[1].playing and _voices[1].position == best[0][0] or best[1] and _voices[0].playing and _voices[0].position == best[1][0]:
		best = [best[1], best[0], best[2]]
	for k in 3:
		var voice := _voices[k]
		var place = best[k]
		var level := 0.0
		if place:
			var litres: float = _grid.streets.flows[place[1] * 2]
			level = (0.5 if k < 2 else 0.32) * litres / (litres + 5.0)
		if place and voice.position != place[0] and voice.volume_linear < 0.02:
			voice.position = place[0]
		elif place and voice.position != place[0]:
			level = 0.0        # fade out here first
		voice.volume_linear = move_toward(voice.volume_linear, level, 0.12)
		if voice.volume_linear > 0.003 and not voice.playing:
			voice.play(randf() * voice.stream.get_length())
		elif voice.volume_linear <= 0.003 and level == 0.0 and voice.playing:
			voice.stop()
