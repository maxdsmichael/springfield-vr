extends Node3D
## Front gardens in the building's own frame. The street is always towards +Z.
const Batch = preload("res://town/exteriors/batch.gd")
const Layers = preload("res://lib/layers.gd")
const BARK := Color("#68402c")
const CLAY := Color("#b85a3c")
const IVORY := Color("#ffedbe")
const STONE := Color("#b19589")
const IRON := Color("#423950")
const GREENS := ["317048", "477735", "3f924f", "698637", "357762", "72a443"]
const PETALS := ["ef688b", "ffcc53", "df594e", "ffeed2", "ae8be1"]

var _main: Batch
var _near: Batch
var _body: StaticBody3D
var _rng := RandomNumberGenerator.new()
var _accent: Color
var _leaf: Color


func setup(_app: Node, _roads: Dictionary, lots: Array) -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 1
	var blocks := {}
	for lot: Dictionary in lots:
		if lot.special or lot.kind not in ["house", "apartment"]:
			continue
		if not blocks.has(lot.block):
			blocks[lot.block] = []
		blocks[lot.block].append(lot)
	for key in blocks:
		_main = Batch.new()
		_near = Batch.new()
		_body = StaticBody3D.new()
		_body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
		_body.collision_mask = 0
		_body.name = "Gardens " + str(key)
		add_child(_body)
		for lot: Dictionary in blocks[key]:
			_yard(lot)
		_main.bake(_body, "Gardens", paint, 198)
		_near.bake(_body, "Flowers and trim", paint, 102)
	_main = null
	_near = null
	_body = null


func _yard(lot: Dictionary) -> void:
	_rng.seed = hash("garden/" + str(lot.id))
	_accent = Color(PETALS[_rng.randi() % PETALS.size()])
	_leaf = Color(GREENS[_rng.randi() % GREENS.size()])
	var front: Basis = Basis.IDENTITY if lot.front == "south" else Basis(Vector3.UP, PI)
	_main.frame = Transform3D(front, lot.entry)
	_near.frame = _main.frame
	var rect: Rect2 = lot.rect
	var half := rect.size.x * 0.5
	var depth := rect.size.y
	var available := absf(lot.street - lot.entry.z) - 6.7
	if available < 2.4:
		return
	var flat: bool = lot.kind == "apartment"
	var infill := str(lot.id).begins_with("row-")
	var fence := _rng.randi_range(0, 4)
	var paint := IVORY if _rng.randf() < 0.69 else BARK.lightened(0.21)
	var gap := _rng.randf_range(1.11, 1.55)
	var tree_side := -1 if _rng.randf() < 0.5 else 1
	if half < 4:
		tree_side = 1 if lot.front == "south" else -1
	var tree_planted := false
	for side: int in [-1, 1]:
		# The west edge carries the visible open gutter from eaves to curb.
		var west := side * front.x.x < 0
		var outer := half - (1.08 if west else 0.28)
		var span := outer - gap
		if span < 0.86:
			continue
		var mid := side * (outer + gap) * 0.5
		var edge := available - 0.32
		if flat or fence == 2:
			_hedge(mid, edge - 0.12, span, 0.73 if flat else 0.59)
		elif fence < 2:
			_pickets(mid, edge, span, paint, fence == 1)
		elif fence == 3:
			_flowers(mid, edge, span * 0.8, 0.25)
		if span > 1.67:
			_foundation(mid, span - 0.27, flat)
		else:
			_planter(mid, 0.62, 0.54)
		var distance := (available - 0.25) * 0.55
		if side == tree_side and span > 1.55 and distance > 1.94:
			var radius := minf(minf(distance - 0.39, span * 0.69), _rng.randf_range(1.75, 2.51))
			_tree(Vector3(mid, 0, distance), radius)
			tree_planted = true
		elif distance > 1.52 and span > 1.16:
			if _rng.randf() < 0.37 and not flat:
				_birdhouse(mid, distance)
			else:
				_island(mid, distance, minf(1.31, span * 0.65))
	if infill:
		return
	# The regular grid leaves at least 2 m between neighbours. Use only the
	# eastern strip of each plot so a person can still walk down the side.
	var east := signf(front.x.x)
	if _rng.randf() < 0.82:
		for i in 4:
			var p := Vector3(east * (half + 0.63), 0, -depth * (0.19 + i * 0.184))
			_shrub(p, Vector3(0.37, _rng.randf_range(0.44, 1.03), 0.72))
	# Even the deepest normal parcel ends 10 m before the middle of a block.
	# Avoid the central lane by planting within 5.7 m of the back wall.
	if not tree_planted or _rng.randf() < 0.73:
		_tree(Vector3(-tree_side * half * 0.53, 0, -depth - 3.05), _rng.randf_range(1.99, 2.5))
	_hedge(half * tree_side * 0.51, -depth - 0.87, half * 0.69, _rng.randf_range(0.56, 1.12))
	if not flat and _rng.randf() < 0.48:
		_vegetables(half * tree_side * 0.5, -depth - 3.03)


func _solid(at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var fixture := CollisionShape3D.new()
	fixture.shape = shape
	fixture.transform = _main.frame.translated_local(at)
	_body.add_child(fixture)


# Use several irregular crowns, each shaded differently above and below.
func _crown(at: Vector3, radii: Vector3, tint: Color, sides: int) -> void:
	var start := _rng.randf_range(0, TAU)
	var lower := at - Vector3.UP * radii.y
	var upper := at + Vector3.UP * radii.y
	var last_low := Vector3.ZERO
	var last_high := Vector3.ZERO
	var first_low := Vector3.ZERO
	var first_high := Vector3.ZERO
	for i in sides + 1:
		var dir := Vector3.BACK.rotated(Vector3.UP, start + TAU * i / sides)
		var low := at + radii * (dir * _rng.randf_range(0.81, 1.0) - Vector3.UP * _rng.randf_range(0.21, 0.49))
		var high := at + radii * (dir * _rng.randf_range(0.61, 0.92) + Vector3.UP * _rng.randf_range(0.41, 0.77))
		if i == 0:
			first_low = low
			first_high = high
		else:
			if i == sides:
				low = first_low
				high = first_high
			_main.face(lower, low, last_low, tint.darkened(0.23))
			_main.face(last_low, low, high, tint, last_high)
			_main.face(last_high, high, upper, tint.lightened(0.16))
		last_low = low
		last_high = high


func _limb(a: Vector3, b: Vector3, base: float, tip: float) -> void:
	var along := (b - a).normalized()
	var start := along.cross(Vector3.RIGHT).normalized()
	var p := start
	for i in 6:
		var q := start.rotated(along, TAU * (i + 1) / 6)
		_main.face(a + p * base, a + q * base, b + q * tip, BARK, b + p * tip)
		p = q


func _tree(base: Vector3, r: float) -> void:
	var leaf := Color(GREENS[_rng.randi() % GREENS.size()])
	if _rng.randf() < 0.12:
		leaf = Color("#b75472") if _rng.randf() < 0.5 else Color("#cd883e")
	var height := _rng.randf_range(2.52, 3.18)
	var fork := base + Vector3(_rng.randf_range(-0.13, 0.13), height, 0)
	var ankle := base + Vector3.UP * 0.35
	_limb(base, ankle, r * 0.178, r * 0.116)
	_limb(ankle, fork, r * 0.12, r * 0.074)
	_solid(base + Vector3.UP * height * 0.5, Vector3(0.2 * r, height, 0.2 * r))
	var yaw := _rng.randf_range(0, TAU)
	var count := _rng.randi_range(4, 6)
	for i in count:
		var dir := Vector3.BACK.rotated(Vector3.UP, yaw + TAU * i / count)
		var elbow := fork + (dir * 0.28 + Vector3.UP * 0.26) * r
		var end := fork + (dir * 0.47 + Vector3.UP * _rng.randf_range(0.51, 0.79)) * r
		_limb(fork - Vector3.UP * 0.13, elbow, r * 0.07, r * 0.046)
		_limb(elbow, end, r * 0.05, r * 0.022)
		_crown(end, Vector3(0.53, 0.58, 0.52) * r, leaf.lightened(0.024 * (i % 3)), 7)
		_crown(end + (dir * 0.28 + Vector3.UP * 0.24) * r,
				Vector3(0.22, 0.26, 0.23) * r, leaf.lightened(0.078), 5)
	_crown(fork + Vector3.UP * r, Vector3(0.72, _rng.randf_range(0.59, 0.86), 0.73) * r, leaf, 8)
	# The distance-limited batch does not cast real-time shadows.
	_disc(base, Vector2(r * 0.71, r * 0.53), Color("#629951"), 0.005)


func _disc(at: Vector3, radii: Vector2, tint: Color, y: float) -> void:
	var p := at + Vector3.UP * y
	var scale := Vector3(radii.x, 0, radii.y)
	var a := Vector3.BACK * scale
	for i in 11:
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / 11) * scale
		_main.face(p, p + a, p + b, tint)
		a = b



func _shrub(at: Vector3, size: Vector3) -> void:
	var center := at + Vector3.UP * size.y * 0.47
	_crown(center, size * Vector3(1, 0.53, 1), _leaf, 6)
	for side: int in [-1, 1]:
		var p := center + size * Vector3(side * 0.46, 0.21, _rng.randf_range(-0.23, 0.23))
		_crown(p, size * Vector3(0.52, 0.43, 0.62), _leaf.lightened(0.078), 5)


func _hedge(x: float, z: float, width: float, h: float) -> void:
	var pieces := ceili(width / 0.84)
	var dx := width / pieces
	var center := Vector3(x, h * 0.34, z)
	_main.box(center, Vector3(width - 0.06, h * 0.68, 0.54), _leaf.darkened(0.15))
	_solid(center, Vector3(width - 0.06, h * 0.68, 0.54))
	for i in pieces:
		var p := Vector3(x + (i + 0.5) * dx - width / 2, h * 0.61, z)
		_crown(p, Vector3(dx * 0.71, h * _rng.randf_range(0.4, 0.61), 0.44), _leaf, 6)
		if i % 2 == 0:
			_crown(p + Vector3(0.18, h * 0.21, 0.16), Vector3(0.26, h * 0.32, 0.27),
					_leaf.lightened(0.11), 5)


func _pickets(x: float, z: float, width: float, paint: Color, curved: bool) -> void:
	for y: float in [0.24, 0.56]:
		_main.box(Vector3(x, y, z), Vector3(width, 0.083, 0.08), paint.darkened(0.16))
	_solid(Vector3(x, 0.34, z + 0.025), Vector3(width, 0.68, 0.121))
	var pieces := ceili(width / 0.242)
	var pitch := width / pieces
	for i in pieces:
		var px := x - width / 2 + (i + 0.5) * pitch
		var h := 0.83 - 0.17 * sin(PI * i / (pieces - 1)) if curved else 0.79
		var at := Vector3(px, h * 0.5, z + 0.064)
		_main.box(at, Vector3(0.137, h, 0.062), paint)
		var apex := Vector3(px, h + 0.104, z + 0.064)
		var corner := Vector3(px - 0.0685, h, z + 0.095)
		var right := Vector3.RIGHT * 0.137
		var back := Vector3.FORWARD * 0.062
		_near.face(corner, corner + right, apex, paint)
		_near.face(corner + right, corner + right + back, apex, paint)
		_near.face(corner + right + back, corner + back, apex, paint)
		_near.face(corner + back, corner, apex, paint)
	for side: int in [-1, 1]:
		var p := Vector3(x + side * width / 2, 0.46, z)
		_main.box(p, Vector3(0.159, 0.92, 0.159), paint)
		_near.box(p + Vector3.UP * 0.46, Vector3(0.21, 0.071, 0.21), paint)


func _foundation(x: float, width: float, flat: bool) -> void:
	if flat or _rng.randf() < 0.41:
		_planter(x, 0.64, width * 0.83)
	elif _rng.randf() < 0.48:
		_flowers(x, 0.73, width, 0.34)
	else:
		_hedge(x, 0.69, width, 0.6)


func _planter(x: float, z: float, width: float) -> void:
	var color := CLAY if _rng.randf() < 0.6 else STONE
	var center := Vector3(x, 0.188, z)
	var size := Vector3(width, 0.376, 0.54)
	_main.box(center, size, color)
	_solid(center, size)
	_main.box(center + Vector3.UP * 0.186, Vector3(width + 0.062, 0.076, 0.593), color.lightened(0.15))
	_main.box(center + Vector3.UP * 0.23, Vector3(width - 0.064, 0.032, 0.446), _leaf)
	_flowers(x, z, width - 0.14, 0.21, 0.427)


func _flowers(x: float, z: float, width: float, height: float, bottom := 0.0) -> void:
	if bottom == 0:
		_disc(Vector3(x, 0, z), Vector2(width * 0.52, 0.328), BARK, 0.006)
	var count := maxi(2, ceili(width * 3))
	for i in count:
		var p := Vector3(x + width * ((i + 0.5) / count - 0.5), bottom, z + 0.077 * sin(i * 4.21))
		var stem := Vector3.UP * height * _rng.randf_range(0.69, 1.14)
		var ray := Vector3.RIGHT * 0.079
		var bloom := p + stem
		var half := Vector3.RIGHT * 0.017
		_near.face(p - half, p + half, bloom + half, _leaf, bloom - half)
		_near.face(p + half, p - half, bloom - half, _leaf, bloom + half)
		for j in 5:
			var arm := Vector3.BACK.rotated(Vector3.UP, j * TAU / 5 + i)
			var a := p + arm * 0.196 + stem * 0.83
			var offset := arm.cross(Vector3.UP) * 0.061
			var leaf := _leaf.lightened(j * 0.041)
			_near.face(p - offset, p + offset, a, leaf)
			_near.face(p + offset, p - offset, a, leaf)
		var color := IVORY if i % 4 == 3 else _accent
		var top := bloom + Vector3.UP * 0.073
		var foot := bloom - Vector3.UP * 0.079
		for j in 5:
			var next := ray.rotated(Vector3.UP, TAU / 5)
			_near.face(bloom + ray, bloom + next, top, color.lightened(0.105))
			_near.face(foot, bloom + next, bloom + ray, color)
			ray = next


func _island(x: float, z: float, width: float) -> void:
	_disc(Vector3(x, 0, z), Vector2(width * 0.6, 0.463), Color("#795437"), 0.007)
	_shrub(Vector3(x, 0, z), Vector3(width * 0.51, _rng.randf_range(0.62, 1.04), 0.42))
	_flowers(x, z + 0.317, width * 0.8, 0.46)


func _birdhouse(x: float, z: float) -> void:
	var at := Vector3(x, 1.29, z)
	_main.box(at * Vector3(1, 0.5, 1), Vector3(0.11, 1.29, 0.11), BARK)
	_solid(at * Vector3(1, 0.5, 1), Vector3(0.11, 1.29, 0.11))
	_main.box(at, Vector3(0.54, 0.057, 0.58), IVORY)
	_main.box(at + Vector3.UP * 0.21, Vector3(0.405, 0.412, 0.39), _accent)
	_solid(at + Vector3.UP * 0.21, Vector3(0.405, 0.412, 0.39))
	_near.box(at + Vector3(0, 0.13, 0.271), Vector3(0.042, 0.041, 0.18), BARK)
	var center := at + Vector3(0, 0.256, 0.201)
	for i in 9:
		var p := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 9)
		var q := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + 1) / 9)
		_near.face(center, center + p * 0.081, center + q * 0.081, IRON)
	for side: int in [-1, 1]:
		var middle := at + Vector3(0, 0.415, side * 0.195)
		var dx := Vector3.RIGHT * side * 0.2025
		_main.face(middle - dx, middle + dx, middle + Vector3.UP * 0.148, _accent)
		var saved := _main.frame
		_main.frame = saved * Transform3D(Basis(Vector3.BACK, -side * 0.632),
				at + Vector3(side * 0.13, 0.488, 0))
		_main.box(Vector3.ZERO, Vector3(0.368, 0.062, 0.55), BARK)
		_main.frame = saved
	_shrub(Vector3(x, 0, z), Vector3(0.39, 0.51, 0.35))


func _vegetables(x: float, z: float) -> void:
	_main.box(Vector3(x, 0.13, z), Vector3(2.46, 0.26, 1.51), BARK)
	_solid(Vector3(x, 0.13, z), Vector3(2.46, 0.26, 1.51))
	_main.box(Vector3(x, 0.261, z), Vector3(2.34, 0.027, 1.39), Color("#472e27"))
	for row in 3:
		_flowers(x, z + (row - 1) * 0.447, 2.21, 0.243, 0.27)

