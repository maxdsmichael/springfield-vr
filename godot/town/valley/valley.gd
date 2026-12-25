extends Node3D
## Everything past the last street: the river and the reservoir, their banks, the farms on the far side and
## the hills. You cannot walk there, so nothing here is solid beyond the edge of the town.
##
## The ground is one sheet of columns that start on the town's edge and run outward to the rim. Each column
## puts its rows where that place needs them: on the lip of the turf, at the foot of it and on the water
## line. So the bank is drawn with clean edges, and the first row lies exactly on the edge of the lawns.

const Shape := preload("res://town/valley/shape.gd")
const Bridge := preload("res://town/valley/bridge.gd")
const Ends := preload("res://town/valley/ends.gd")
const Country := preload("res://town/valley/country.gd")
const Solids := preload("res://town/exteriors/solids.gd")
const Banks := preload("res://town/valley/banks.gd")
const Flora := preload("res://town/flora/flora.gd")
const Sounds := preload("res://lib/sounds.gd")
const Layers := preload("res://lib/layers.gd")
const LAMP := 2.6           # what the globe at the end of a street gives
const RIVER := preload("res://town/valley/river.gdshader")
const COUNTRY := preload("res://town/valley/country.gdshader")
const SPILL := preload("res://town/valley/spill.gdshader")

# Rows of a column, from the town outward.
enum { EDGE, LIP = 7, NOSE, FOOT, STRAND, WET, BED, DEEP, SHOAL, FAR_WET, FAR_STRAND, FAR_FOOT, FAR_NOSE, FAR_LIP, FIELDS }
const ROWS := FIELDS + 27
const REACH := 74.0        # a shore farther than this from the town is not worth a lip of its own
const SECTION := 40        # columns in one mesh

# The alpha of the turf tag: outdoors.gdshader turns it with the seasons.
const TURF := Color("#6bad5bd9")
const BANK := Color("#5f9f50d9")
const EARTH := Color("#8a6547")
const SHINGLE := Color("#d2bd92")
const DAMP := Color("#a68d69")
const SILT := Color("#7d7458")
const MEADOW := Color("#7bb05cd9")
const FELL := Color("#5c9a5bd9")
const PASTURES: Array[Color] = [Color("#83b85cd9"), Color("#6ea657d9"), Color("#d6c164d9"), Color("#c3a869d9"),
		Color("#5b9a52d9"), Color("#a57c58d9"), Color("#93bd62d9"), Color("#e2cf62d9")]
const ROCK := Color("#7f82a0")
const MESA := Color("#b98a68")
const CAP := Color("#dbe6f4")


class Column:
	var edge: Vector2
	var way: Vector2
	var rise: float
	var up := Vector3.UP       # as the lawn is shaded where the two meet
	var main := true           # the far country only uses these
	var order := 0             # and counts them
	var bank := false          # it runs through a shore close to the town
	var at := PackedFloat32Array()        # how far out each row is
	var points := PackedVector3Array()
	var normals := PackedVector3Array()


class Sheet:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var index := PackedInt32Array()
	var uv := PackedVector2Array()       # only the river, the country and the spill carry these
	var uv2 := PackedVector2Array()

	func corner(at: Vector3, normal: Vector3, tint: Color) -> void:
		points.push_back(at)
		normals.push_back(normal)
		tints.push_back(tint)

	func spot(at: Vector3, normal: Vector3, tint: Color, a: Vector2, b: Vector2) -> void:
		corner(at, normal, tint)
		uv.push_back(a)
		uv2.push_back(b)

	func quad(a: Vector3, an: Vector3, b: Vector3, bn: Vector3, c: Vector3, cn: Vector3, d: Vector3, dn: Vector3, tint: Color) -> void:
		var i := points.size()
		corner(a, an, tint)
		corner(b, bn, tint)
		corner(c, cn, tint)
		corner(d, dn, tint)
		index.append_array([i, i + 2, i + 1, i + 1, i + 2, i + 3])

	func mesh(paint: Material) -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = tints
		arrays[Mesh.ARRAY_INDEX] = index
		if uv:
			arrays[Mesh.ARRAY_TEX_UV] = uv
			arrays[Mesh.ARRAY_TEX_UV2] = uv2
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(0, paint)
		return out


var shape: Shape
var river := ShaderMaterial.new()
var country := ShaderMaterial.new()
var spill := ShaderMaterial.new()
var _town: Node
var _paint: Material
var _g := 0.0
var _columns: Array[Column] = []
var _order := 0
var _patches := {}         # stretches of country, each a batch of whatever stands there
var _body := StaticBody3D.new()
var _voices: Array[AudioStreamPlayer3D] = []
var _lights := []          # one at the end of a street, and the building whose district feeds it
var _globes := {}          # by that building: its globes, until they are baked
var _falling := 0.0        # how thick the snow comes down
var _clouds: Tween


func setup(town: Node) -> void:
	var from := Time.get_ticks_msec()
	_town = town
	_g = town.terrain.G
	_paint = town.landscape.outdoors
	shape = Shape.new(town.terrain)
	river.shader = RIVER
	country.shader = COUNTRY
	spill.shader = SPILL
	country.set_shader_parameter("flakes", 0.0)
	# The landscape hands the weather and the sky to every paint in this list.
	for paint: String in ["river", "country", "spill"]:
		town.landscape.props[StringName(paint)] = get(paint)
	_body.name = "Solid"
	_body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	_body.collision_mask = 0
	add_child(_body)

	_plan()
	_spread(_measure, _columns.size())
	_spread(_shade, _columns.size())
	var sheets: Array[Sheet] = []
	for first in range(0, _columns.size(), SECTION):
		sheets.append(Sheet.new())
		sheets.append(Sheet.new())
	_spread(func(n: int) -> void: _cover(sheets[n], n), sheets.size())
	for n in sheets.size():
		_show(sheets[n].mesh(country if n % 2 else _paint), "%s %d" % ["Far country" if n % 2 else "Bank", n / 2])
	_flood()

	var lit := Solids.new()       # the windows of the farms, in the lanterns' own paint. They make their own power
	var build := Country.new()
	build.build(self, lit)
	var bridge := Bridge.new()
	var span := Vector3(Bridge.AT.x, 0, Bridge.AT.y)
	bridge.build(self, globes(span))
	for at in bridge.lamps:
		town.landscape.lamp(at, town.feeder(span))
	var green := Flora.Planter.new()
	Ends.new().build(self, green)
	lit.bake(self, "Lit windows", town.streets._lantern_material, 0)
	(get_child(-1) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for site: int in _globes:
		_globes[site].bake(self, "Lamps %d" % site, town.streets._lantern_material, 0)
		(get_child(-1) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		town.streets.hang((get_child(-1) as MeshInstance3D).mesh, 0, site)
	_globes.clear()
	Banks.new().build(self, green, build)
	for key: Vector2i in _patches:
		_patches[key].bake(self, "Stretch %d %d" % [key.x, key.y], _paint, 0)
		(get_child(-1) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_patches.clear()
	_columns.clear()
	town.weather.climate_changed.connect(_climate)
	_climate()
	# The town has to hear of the hour before the lamps ask it.
	town.ready.connect(func() -> void:
		town.house.daylight_changed.connect(func(_hour: float) -> void: _light_up())
		town.grid.power_changed.connect(func(_block: String, _on: bool) -> void: _light_up())
		_light_up(), CONNECT_ONE_SHOT)
	print("VALLEY READY | ", Time.get_ticks_msec() - from, " ms")


func _climate() -> void:
	country.set_shader_parameter("season", _town.landscape.SEASONS.find(_town.weather.season))
	var falling: float = {"flurries": 0.35, "snow": 0.75, "blizzard": 1.0, "snowed_in": 0.9}.get(_town.weather.mode, 0.0)
	if falling != _falling:
		_falling = falling
		if _clouds:
			_clouds.kill()
		_clouds = create_tween()
		_clouds.tween_property(country, "shader_parameter/flakes", falling, 4.0)
	for voice in _voices:
		if not _town.weather.mode in _town.landscape.GroundState.RAIN:    # it can clear up again while they start
			voice.stop()
		elif not voice.playing:
			voice.play(randf() * voice.stream.get_length())
			# One a frame. Finding a place in the recording takes a while, and all at once held up a frame.
			await get_tree().process_frame


func _light_up() -> void:
	for light: Array in _lights:
		light[0].light_energy = LAMP * _town.lamps
		light[0].visible = _town.lamps > 0.0 and _town.grid.has_power(light[1])


# The batch for lamp globes near a point. Each hangs on one district.
func globes(at: Vector3) -> Solids:
	return _globes.get_or_add(_town.feeder(at), Solids.new())


# A globe that lights the end of a street. You only pay for the one you stand under.
func lamp(at: Vector3) -> void:
	var site: int = _town.feeder(at)
	_town.landscape.lamp(at, site)
	var light := OmniLight3D.new()
	light.position = at + Vector3.UP * 0.2
	light.light_color = Color("#ffd08a")
	light.light_energy = LAMP
	light.omni_range = 11.0
	light.omni_attenuation = 1.2
	light.light_specular = 0.05
	light.distance_fade_enabled = true
	light.distance_fade_begin = 38.0
	light.distance_fade_length = 14.0
	light.visible = false
	add_child(light)
	_lights.append([light, site])


# The batch for whatever stands near a point. Each covers a square of country, so what is behind you is not drawn.
func patch(p: Vector2) -> Solids:
	const CELL := 190.0
	var key := Vector2i((p / CELL).floor())
	if not _patches.has(key):
		_patches[key] = Solids.new()
	return _patches[key]


# A box to walk into, laid out on the flat like the thing it belongs to.
func solid(at: Transform3D, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var part := CollisionShape3D.new()
	part.shape = box
	part.transform = at
	part.position.y += _town.terrain.height(at.origin.x, at.origin.z)
	_body.add_child(part)


# Water running from a pipe, heard only while it rains.
func voice(at: Vector3) -> void:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = Sounds.looping("sump_inflow")
	sound.position = at
	sound.unit_size = 2.2
	sound.max_distance = 34.0
	add_child(sound)
	_voices.append(sound)


static func _spread(work: Callable, count: int) -> void:
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(work, count, 8, true))


func _show(mesh: Mesh, label: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.set_meta(&"no_ink", true)
	add_child(part)
	return part


# --- the ground --------------------------------------------------------------------------------------

# Where the columns stand. Along an edge that is on every line where the lawn may fold, so no gap can open.
func _plan() -> void:
	var land: RefCounted = _town.terrain
	var low := Shape.TOWN.position
	var high := Shape.TOWN.end
	var sides := [[low, Vector2(high.x, low.y), Vector2.UP, land._town.xs, false],
			[Vector2(high.x, low.y), high, Vector2.RIGHT, land._town.zs, true],
			[high, Vector2(low.x, high.y), Vector2.DOWN, land._town.xs, true],
			[Vector2(low.x, high.y), low, Vector2.LEFT, land._town.zs, true]]
	for side: Array in sides:
		var from: Vector2 = side[0]
		var to: Vector2 = side[1]
		var stops := []
		var last := INF
		for line: float in side[3]:
			var t := (line - from.x) / (to.x - from.x) if from.x != to.x else (line - from.y) / (to.y - from.y)
			if side[4] and last != INF:
				stops.append((t + last) * 0.5)     # the river wants them closer together
			stops.append(t)
			last = t
		stops.sort()
		var gone := -INF
		for t: float in stops:
			var far := t * from.distance_to(to)
			var main := t == 0.0 or t == 1.0 or far - gone > 11.0 and t < 1.0 - 8.0 / from.distance_to(to)
			if main:
				gone = far
			_column(from.lerp(to, t), side[2], main)
		# Fan round the corner.
		for k in range(1, 24):
			_column(to, (side[2] as Vector2).rotated(PI / 2.0 * k / 24.0), true)


func _column(edge: Vector2, way: Vector2, main: bool) -> void:
	var c := Column.new()
	c.edge = edge
	c.way = way
	c.main = main
	c.order = _order
	_order += int(main)
	c.rise = _town.terrain.height(edge.x, edge.y)
	c.up = _town.terrain.normal(edge.x, edge.y)
	_columns.append(c)


func _measure(n: int) -> void:
	var c := _columns[n]
	var gap := func(s: float) -> float: return shape.shore(c.edge + c.way * s).x
	var wet := _crossing(gap, 0.0, REACH, 3.0, 1.0)
	c.bank = wet < REACH
	if not c.bank:
		wet = 26.0
	var dry := _crossing(gap, wet + 4.0, 330.0, 5.0, -1.0) if c.bank else 60.0
	var near_beach := shape.beach(c.edge + c.way * wet)
	var far_beach := shape.beach(c.edge + c.way * dry)
	var lip := maxf(wet - near_beach - 0.55, 1.0)
	var at := PackedFloat32Array([0.0, lip * 0.10, lip * 0.26, lip * 0.45, lip * 0.64, lip * 0.82, lip * 0.93, lip])
	at.append_array([lip + 0.24, lip + 0.32, lerpf(lip + 0.32, wet, 0.6), wet,
			wet + 3.0, (wet + dry) * 0.5, dry - 3.0, dry,
			dry + far_beach * 0.4, dry + far_beach + 0.12, dry + far_beach + 0.26, dry + far_beach + 0.6])
	var first: float = dry + far_beach + 5.0
	# Out to the rim, each step longer than the one before.
	var a := c.edge - Shape.CENTRE
	var reach := -a.dot(c.way) + sqrt(maxf(a.dot(c.way) * a.dot(c.way) - a.length_squared() + Shape.RIM * Shape.RIM, 0.0))
	var count := ROWS - FIELDS
	for k in count:
		var t := k / (count - 1.0)
		var s := first + (reach - first) * (pow(11.0, t) - 1.0) / 10.0
		var p := c.edge + c.way * s
		at.push_back(s * (1.0 + 0.09 * sin(PI * t) * shape._hills.get_noise_2d(p.x * 0.008, p.y * 0.008)))
	c.at = at
	for s in at:
		var p := c.edge + c.way * s
		var ground := _g + shape.height_from(p, c.rise)
		# The paved yard takes over at grade, including the two room floors.
		# Tuck the continuous turf (and its snow) under the slab. Keep the
		# survey height intact for collision, pipes and street drainage.
		if c.way == Vector2.UP and Shape.Site.YARD.has_point(p):
			ground -= .05
		c.points.push_back(Vector3(p.x, ground, p.y))
	if c.bank:
		# The turf hangs a little over the bare earth.
		c.points[NOSE].y = _g + Shape.WATER + near_beach * 0.13 + 0.5
		c.points[FOOT].y = _g + Shape.WATER + near_beach * 0.13
		c.points[FAR_FOOT].y = _g + Shape.WATER + far_beach * 0.13
		c.points[FAR_NOSE].y = _g + Shape.WATER + far_beach * 0.13 + 0.5
	# The lawn is drawn a little under the grade of the walks (roads.gd).
	c.points[EDGE].y = _g + _town.terrain.ground(c.edge.x, c.edge.y) - 0.006


# Where `gap` changes sign, or `to` if it never does.
static func _crossing(gap: Callable, from: float, to: float, step: float, side: float) -> float:
	var s := from
	while s < to:
		if gap.call(s + step) * side <= 0.0:
			var a := s
			var b := s + step
			for k in 9:
				var m := (a + b) * 0.5
				if gap.call(m) * side > 0.0:
					a = m
				else:
					b = m
			return b
		s += step
	return to


func _shade(n: int) -> void:
	var c := _columns[n]
	var left := _columns[posmod(n - 1, _columns.size())]
	var right := _columns[(n + 1) % _columns.size()]
	# The two columns on a corner share its edge.
	for r in ROWS:
		var across := right.points[r] - left.points[r]
		var out := c.points[mini(r + 1, ROWS - 1)] - c.points[maxi(r - 1, 0)]
		var normal := across.cross(out)
		c.normals.push_back(c.up if r == EDGE or normal.length_squared() < 0.000001 else (normal * signf(normal.y)).normalized())


# Even numbers are the banks close to town, odd ones the country behind.
func _cover(sheet: Sheet, n: int) -> void:
	var first := n / 2 * SECTION
	var last := mini(first + SECTION, _columns.size())
	if n % 2 == 0:
		for i in range(first, last):
			_near(sheet, i)
		return
	for i in range(first, last):
		if _columns[i].main:
			_beyond(sheet, i, _next_main(i))


func _next_main(i: int) -> int:
	i = (i + 1) % _columns.size()
	while not _columns[i].main:
		i = (i + 1) % _columns.size()
	return i


func _near(sheet: Sheet, i: int) -> void:
	var a := _columns[i]
	var b := _columns[(i + 1) % _columns.size()]
	var wet := a.bank and b.bank
	# Tucked in under the lawn, so no sky can show through the join whatever the hills do.
	var sink := Vector3.DOWN * 0.05
	var tuck := func(c: Column) -> Vector3: return c.points[EDGE] + sink - Vector3(c.way.x, 0, c.way.y) * 0.4
	sheet.quad(tuck.call(a), a.up, tuck.call(b), b.up, a.points[EDGE], a.up, b.points[EDGE], b.up, TURF)
	for r in FIELDS:
		var tint := TURF
		if wet:
			if r >= BED and r < SHOAL:
				continue      # under the river
			match r:
				LIP, FAR_NOSE: tint = BANK
				NOSE, FAR_FOOT: tint = EARTH
				FOOT, FAR_STRAND: tint = SHINGLE
				STRAND, FAR_WET: tint = DAMP
				WET, BED, SHOAL: tint = SILT
				FAR_LIP: tint = MEADOW
				_: tint = TURF.lerp(BANK, smoothstep(1.0, float(LIP), float(r)))
		elif r > LIP:
			tint = TURF.lerp(MEADOW, smoothstep(float(LIP), float(FIELDS), float(r)))
		var c0 := a.points[r + 1]
		var c1 := b.points[r + 1]
		if r + 1 == FIELDS:
			c0 = _seam(i)
			c1 = _seam((i + 1) % _columns.size())
		sheet.quad(a.points[r], a.normals[r], b.points[r], b.normals[r], c0, a.normals[r + 1], c1, b.normals[r + 1], tint)


# The last near row meets country that has a column only here and there, so it lies on the line between those.
func _seam(i: int) -> Vector3:
	if _columns[i].main:
		return _columns[i].points[FIELDS]
	var from := i
	while not _columns[from].main:
		from -= 1
	var to := _next_main(i)
	var t := (i - from) / float(posmod(to - from, _columns.size()))
	return _columns[from].points[FIELDS].lerp(_columns[to].points[FIELDS], t)


func _beyond(sheet: Sheet, i: int, j: int) -> void:
	const WIDE := 5        # columns to a field, and rows
	const DEEP := 2
	var a := _columns[i]
	var b := _columns[j]
	var order: int = a.order
	for r in range(FIELDS, ROWS - 1):
		var middle := (a.points[r] + b.points[r + 1]) * 0.5
		var at := Vector2(middle.x, middle.z)
		var d := shape.shore(at).x
		if d < -8.0:
			continue
		var out := at.distance_to(at.clamp(Shape.TOWN.position, Shape.TOWN.end))
		var pick := posmod(hash(Vector2i(order / WIDE, (r - FIELDS) / DEEP)), 11)
		if d > 14.0 and out < 330.0 and r > FIELDS and pick < PASTURES.size() \
				and maxf(1.0 - a.normals[r].y, 1.0 - b.normals[r + 1].y) < 0.05:
			var tint := PASTURES[pick]
			var u := float(order % WIDE)
			var v := float((r - FIELDS) % DEEP)
			var across := a.points[r].distance_to(b.points[r])
			var along := a.points[r].distance_to(a.points[r + 1])
			var sown := 5.0 if pick in [2, 3, 5, 7] else 0.0
			var first := sheet.points.size()
			for corner: Array in [[a, r, 0.0, 0.0], [b, r, 1.0, 0.0], [a, r + 1, 0.0, 1.0], [b, r + 1, 1.0, 1.0]]:
				var near := Vector2(minf(u + corner[2], WIDE - u - corner[2]) * across, minf(v + corner[3], DEEP - v - corner[3]) * along)
				sheet.spot(corner[0].points[corner[1]], corner[0].normals[corner[1]], tint, Vector2(0, sown * (order + corner[2]) + 0.001 * signf(sown)), near)
			sheet.index.append_array([first, first + 2, first + 1, first + 1, first + 2, first + 3])
			continue
		var grass := SHINGLE if d < 3.0 else MEADOW.lerp(FELL, smoothstep(120.0, 460.0, out))
		_slope(sheet, [a.points[r], b.points[r], a.points[r + 1]], [a.normals[r], b.normals[r], a.normals[r + 1]], grass)
		_slope(sheet, [b.points[r], b.points[r + 1], a.points[r + 1]], [b.normals[r], b.normals[r + 1], a.normals[r + 1]], grass)


# Grass, then rock, then snow. Each begins on one drawn line, cut through the triangles. The brown hills
# behind the reservoir never see snow: toward them the snow line climbs over the peaks and the rock warms.
func _slope(sheet: Sheet, points: Array, normals: Array, grass: Color) -> void:
	for part: Array in _cut(points, normals, _above(points, 62.0)):
		if part[2] < 0.0:
			_fan(sheet, part, grass)
			continue
		var line := _above(part[0], 124.0)
		for i in line.size():
			line[i] -= 160.0 * _west(part[0][i])
		for bit: Array in _cut(part[0], part[1], line):
			var first := sheet.tints.size()
			_fan(sheet, bit, ROCK if bit[2] < 0.0 else CAP)
			for i in bit[0].size():
				sheet.tints[first + i] = sheet.tints[first + i].lerp(MESA, _west(bit[0][i]))


# How far a place belongs to the brown hills, 0 to 1. The change takes more than a hundred metres.
func _west(p: Vector3) -> float:
	var from := Vector2(p.x, p.z) - Shape.CENTRE
	return smoothstep(-0.10, 0.10, -from.x / from.length() - 0.72 + 0.16 * shape._bends.get_noise_2d(p.x * 0.004, p.z * 0.004))


func _above(points: Array, line: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for p: Vector3 in points:
		out.push_back(p.y - line - 13.0 * shape._hills.get_noise_2d(p.x * 0.013, p.z * 0.013)
				- 6.0 * shape._bends.get_noise_2d(p.x * 0.03, p.z * 0.03))
	return out


# How thick the woods stand: none on the flat by the river, most on the shoulders of the hills.
func _wooded(p: Vector3) -> float:
	var at := Vector2(p.x, p.z)
	var out := at.distance_to(at.clamp(Shape.TOWN.position, Shape.TOWN.end))
	return 0.10 + 0.62 * smoothstep(90.0, 330.0, out) + 0.85 * shape._hills.get_noise_2d(p.x * 0.0072 + 31.0, p.z * 0.0072) * smoothstep(40.0, 130.0, out) \
			- 0.5 * smoothstep(48.0, 74.0, p.y)


# Split a convex piece where the value passes zero: [points, normals, side] for each half that is there.
static func _cut(points: Array, normals: Array, value: PackedFloat32Array) -> Array:
	var under := [[], [], -1.0]
	var over := [[], [], 1.0]
	for i in points.size():
		var j := (i + 1) % points.size()
		var half: Array = under if value[i] < 0.0 else over
		half[0].append(points[i])
		half[1].append(normals[i])
		if (value[i] < 0.0) != (value[j] < 0.0):
			var t := value[i] / (value[i] - value[j])
			for each: Array in [under, over]:
				each[0].append((points[i] as Vector3).lerp(points[j], t))
				each[1].append((normals[i] as Vector3).lerp(normals[j], t).normalized())
	return [under, over].filter(func(half: Array) -> bool: return half[0].size() > 2)


func _fan(sheet: Sheet, part: Array, tint: Color) -> void:
	var first: int = sheet.points.size()
	for i in part[0].size():
		sheet.spot(part[0][i], part[1][i], tint, Vector2(_wooded(part[0][i]) if tint.a < 0.9 else 0.0, 0), Vector2.ONE * 99.0)
	for i in range(2, part[0].size()):
		sheet.index.append_array([first, first + i, first + i - 1])


# --- the water ---------------------------------------------------------------------------------------

# One flat sheet of squares, small ones near the town. It runs in under the banks, so the ground draws the
# shore. UV: metres along the water and across it. UV2: metres to the shore, and how open the water is.
func _flood() -> void:
	const SMALL := 4.0
	const LARGE := 12.0
	var spots := {}
	var squares := []
	var near := Shape.TOWN.grow(150.0)
	for x in range(floori((Shape.CENTRE.x - Shape.RIM) / LARGE), ceili((Shape.CENTRE.x + Shape.RIM) / LARGE)):
		for z in range(floori((Shape.CENTRE.y - Shape.RIM) / LARGE), ceili((Shape.CENTRE.y + Shape.RIM) / LARGE)):
			var middle := Vector2(x + 0.5, z + 0.5) * LARGE
			if middle.distance_to(Shape.CENTRE) > Shape.RIM or Shape.TOWN.has_point(middle):
				continue
			var d := shape.shore(middle).x
			if d > LARGE:
				continue
			if near.has_point(middle):
				for i in 9:
					var a := Vector2i(x * 3 + i % 3, z * 3 + i / 3)
					if shape.shore((Vector2(a) + Vector2.ONE * 0.5) * SMALL).x < 6.5:
						squares.append([a, 1])
			else:
				squares.append([Vector2i(x * 3, z * 3), 3])
	var sheet := Sheet.new()
	for square: Array in squares:
		var corners := PackedInt32Array()
		for step: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
			var key: Vector2i = square[0] + step * square[1]
			if not spots.has(key):
				var p := Vector2(key) * SMALL
				var here := shape.shore(p)
				spots[key] = sheet.points.size()
				# Open water has no current to follow.
				sheet.spot(Vector3(p.x, _g + Shape.WATER, p.y), Vector3.UP, Color.WHITE, Vector2(here.y, here.z),
						Vector2(here.x, smoothstep(-300.0, -335.0, p.x) * smoothstep(420.0, 380.0, p.y)))
			corners.push_back(spots[key])
		sheet.index.append_array([corners[0], corners[1], corners[2], corners[2], corners[1], corners[3]])
	_show(sheet.mesh(river), "River and reservoir").extra_cull_margin = 1.0
