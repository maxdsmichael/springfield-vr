extends Node3D
## Static public gardens and the scenery across the river. All heights above street grade.

const Batch = preload("res://town/exteriors/batch.gd")
const Seasons := preload("res://town/seasons/landscape.gd")
const Layers = preload("res://lib/layers.gd")
const IRON := Color("#35344b")
const IVORY := Color("#ffe6bb")
const COPPER := Color("#47877c")
const BRICK := Color("#ad5141")
const GOLD := Color("#edac4d")
const WOOD := Color("#994c34")
const PATH := Color("#deb693")
const LEAF := Color("#4f9a48")
const BLOSSOM := Color("#ff9ca8")
const LIMITS := Rect2(-254, -164, 568, 506)

var _landscape: Seasons
var _mesh: Batch
var _body: StaticBody3D
var _random := RandomNumberGenerator.new()
var _ground := 0.0
var _land: RefCounted


func setup(app: Node, roads: Dictionary, _lots: Array) -> void:
	_ground = roads.floor
	_land = app.terrain
	_random.seed = 9872
	_landscape = app.landscape
	var paint := _landscape.outdoors
	_body = StaticBody3D.new()
	_body.name = "Park fixtures"
	_body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	_body.collision_mask = 0
	add_child(_body)
	_start(0, 0)
	_mesh.land = null    # the far bank is shaped by hand and starts at the height of the edge
	_scenery()
	_mesh.bake(self, "River valley", paint, 0)
	_start(0, 0)
	for x in roads.xs:
		_barrier(Vector3(x, 0, LIMITS.position.y), 0)
		_barrier(Vector3(x, 0, LIMITS.end.y), PI)
	for z in roads.zs:
		_barrier(Vector3(LIMITS.position.x, 0, z), PI / 2)
		_barrier(Vector3(LIMITS.end.x, 0, z), -PI / 2)
	_mesh.bake(self, "Road ends", paint, 0)
	_start(6, 56)
	_market_square()
	_mesh.bake(self, "Market Square", paint, 225)
	_start(-55, 134)
	_gardens()
	_mesh.bake(self, "Rose Gardens", paint, 240)
	_start(261, 213)
	_depot()
	_mesh.bake(self, "Foundry Park", paint, 275)
	_mesh = null
	_land.lift_children(_body)


func _start(x: float, z: float) -> void:
	_mesh = Batch.new()
	_mesh.land = _land
	_mesh.frame.origin = Vector3(x, _ground, z)


func _solid(at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_collide(at, shape)


# Stands on the ground at the given point.
func _solid_round(at: Vector3, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	_collide(at + Vector3.UP * height / 2, shape)


func _collide(at: Vector3, shape: Shape3D) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = _mesh.frame.translated_local(at)
	_body.add_child(collider)


func _block(at: Vector3, size: Vector3, color: Color) -> void:
	_mesh.box(at, size, color)
	_solid(at, size)


# Rings run from bottom to top. A zero radius closes the surface at a point.
# A phase swells some sides more than others. Without one the shape is round.
func _lathe(at: Vector3, rings: Array, colors: Array, sides := 12, phase := 0.0) -> void:
	for i in sides:
		var a := _spoke(TAU * i / sides, phase)
		var b := _spoke(TAU * (i + 1) / sides, phase)
		for j in rings.size() - 1:
			var low: Vector2 = rings[j]
			var high: Vector2 = rings[j+1]
			var p := at + Vector3.UP * low.y
			var q := at + Vector3.UP * high.y
			var tint: Color = colors[j % colors.size()]
			if high.x == 0:
				_mesh.face(p + a * low.x, p + b * low.x, q, tint)
			elif low.x == 0:
				_mesh.face(p, q + b * high.x, q + a * high.x, tint)
			else:
				_mesh.face(p + a * low.x, p + b * low.x, q + b * high.x, tint, q + a * high.x)


func _spoke(turn: float, phase: float) -> Vector3:
	var swell := 0.1 * sin(turn * 3 + phase) + 0.07 * cos(turn * 2 - phase * 2) if phase else 0.0
	return Vector3.BACK.rotated(Vector3.UP, turn) * (1 + swell)


# A cloud of leaves or blossom. The phase sets its lumps and its lean, so it needs no random draw.
func _puff(at: Vector3, radius: float, height: float, tint: Color, phase: float) -> void:
	var saved := _mesh.frame
	_mesh.frame = saved * Transform3D(Basis(Vector3.BACK.rotated(Vector3.UP, phase * 5), 0.26), at)
	var size := Vector2(radius, height)
	_lathe(Vector3.ZERO, [Vector2(0, -0.74) * size, Vector2(0.62, -0.56) * size, Vector2(0.98, -0.14) * size,
			Vector2(0.95, 0.28) * size, Vector2(0.62, 0.68) * size, Vector2(0, 0.86) * size],
			[tint.darkened(0.3), tint.darkened(0.16), tint, tint.lightened(0.14), tint.lightened(0.28)],
			9, phase)
	_mesh.frame = saved


func _path(x: float, z: float, w: float, d: float, y := 0.016, color := PATH) -> void:
	var p := Vector3(x - w * 0.5, y, z - d * 0.5)
	var a := Vector3.RIGHT * w
	var b := Vector3.BACK * d
	_mesh.face(p, p + b, p + a + b, color, p + a)


func _tree(x: float, z: float, height: float, pine := false) -> void:
	var root := Vector3(x, 0, z)
	var green := Color("#34784d").lerp(Color("#8db744"), _random.randf() * 0.79)
	var trunk := height * 0.46
	_block(root + Vector3.UP * trunk / 2, Vector3(0.45, trunk, 0.45), WOOD)
	if pine:
		green.a = .78
		for i in 3:
			var y := (0.25 + 0.2 * i) * height
			_lathe(root, [Vector2(0, y), Vector2((0.24 - i * 0.04) * height, y),
					Vector2(0, y + 0.37 * height)], [IRON, green.lightened(i * 0.07)], 8)
	else:
		var at := _mesh.frame * root
		green.a = Seasons.crown(hash(at), false, height > 8.5)
		_landscape.understory.plant(at, height * .59)
		for i in 3:
			var offset := Vector3((i - 1) * 0.139, 0, 0.066 if i == 1 else -0.03)
			var scale := height * (1.0 if i == 1 else 0.81)
			_lathe(root + offset * height, [Vector2(0, scale * 0.47),
					Vector2(0.216, 0.56) * scale, Vector2(0.237, 0.76) * scale,
					Vector2(0.154, 0.93) * scale, Vector2(0, scale)],
					[green.darkened(0.28), green, green.lightened(0.08), green.lightened(0.2)], 7)


func _bench(x: float, z: float, yaw: float) -> void:
	var saved := _mesh.frame
	_mesh.frame = saved * Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z))
	for side in [-1, 1]:
		_mesh.box(Vector3(side * 0.78, 0.22, 0), Vector3(0.11, 0.44, 0.46), IRON)
		_mesh.box(Vector3(side * 0.78, 0.65, -0.24), Vector3(0.08, 0.64, 0.08), IRON)
	for i in 3:
		_mesh.box(Vector3(0, 0.46, (i - 1) * 0.17), Vector3(2, 0.07, 0.16), WOOD)
		_mesh.box(Vector3(0, 0.68 + 0.135 * i, -0.18), Vector3(2, 0.115, 0.057), WOOD)
	_solid(Vector3(0, 0.245, 0), Vector3(2, 0.49, 0.52))
	_solid(Vector3(0, 0.755, -0.21), Vector3(2, 0.53, 0.12))
	_mesh.frame = saved


func _flowers(x: float, z: float, width: float) -> void:
	var base := Vector3(x, 0, z)
	_block(base + Vector3.UP * 0.19, Vector3(width, 0.38, 1.25), BRICK)
	_mesh.box(base + Vector3.UP * 0.4, Vector3(width + 0.08, 0.08, 1.33), IVORY)
	_mesh.box(base + Vector3.UP * 0.5, Vector3(width - 0.2, 0.19, 1.08), Color("#438443"))
	for i in floori(width * 3):
		var p := base + Vector3(_random.randf_range(-0.45, 0.45) * width,
				_random.randf_range(0.6, 0.71), _random.randf_range(-0.4, 0.4))
		_mesh.box(p, Vector3(0.2, 0.17, 0.2), [IVORY, Color("#e95274"), GOLD][i % 3])



func _market_square() -> void:
	_path(0, -10.8, 4, 46.4)
	_path(13, 0, 64, 4.2, 0.018)
	_path(-3.75, 12.1, 11.5, 2.6, 0.019)
	_path(-7.9, 13.6, 2.6, .8)
	_path(16, 0, 21, 17, 0.022, BRICK)
	_path(16, 0, 20, 16, 0.026, IVORY)
	_path(16, 0, 19.5, 15.5, 0.03)
	for i in 9:
		_path(8 + i * 2, 0, 0.047, 15.5, 0.034, Color("#c8977e"))
	for side in [-1, 1]:
		_bench(-9, side * 3, PI if side > 0 else 0)
		_bench(16, side * 6, PI if side > 0 else 0)
		_flowers(16, side * 7.3, 7)
		_flowers(-10, side * 4.5, 6)
		for x in [-15, -5, 5, 28, 41]:
			_tree(x, side * 9.5, _random.randf_range(6.4, 9.2))
		for x in [9, 23]:
			_lantern(x, side * 6.5)
		_bench(35, side * 3, PI if side > 0 else 0)
	_bandstand(Vector3(16, 0, 0))
	_wheel(Vector3(35, 0, 0))
	_blossom_bed(Vector3(0, 0, -20))


# The front door of 742 looks down the greenway towards the back of Moe's. This bed stands between
# them, so the tavern appears only as you walk round. Its shape is fixed. A draw from _random here would
# rearrange every garden after it.
func _blossom_bed(p: Vector3) -> void:
	# The path opens out to 7.5 m, which leaves 2 m to walk in on either side.
	_lathe(p, [Vector2(3.75, 0.021), Vector2(0, 0.021)], [IVORY], 28)
	_lathe(p, [Vector2(3.52, 0.024), Vector2(0, 0.024)], [PATH], 28)
	_lathe(p, [Vector2(1.6, 0), Vector2(1.6, 0.34), Vector2(1.68, 0.34), Vector2(1.68, 0.45),
			Vector2(1.42, 0.45), Vector2(1.42, 0.38), Vector2(0, 0.38)],
			[BRICK, IVORY, IVORY, IVORY, IVORY, WOOD.darkened(0.45)], 20)
	_solid_round(p, 1.68, 0.45)
	_solid_round(p, 1.4, 1.9)
	# Tall shrubs in the middle, shorter ones between them, and flowers along the edge.
	for i in 5:
		_puff(_around(p, i * 1.257, 0.62, 1.14 + 0.05 * sin(i * 4.0)), 0.62, 0.92,
				LEAF.lerp(Color("#8db744"), 0.2 * (i % 3)), 1.0 + i)
	for i in 7:
		_puff(_around(p, 0.5 + i * 0.898, 0.95, 0.78 + 0.13 * sin(i * 2.6)), 0.46, 0.58,
				LEAF.lerp(Color("#8db744"), 0.25 * (i % 4)).darkened(0.06), 7.0 + i)
	for i in 13:
		var turn := i * 0.483 + 0.09 * sin(i * 3.1)
		_puff(_around(p, turn, 1.17, 0.46), 0.25, 0.25, LEAF.darkened(0.1), 15.0 + i)
		var bloom: Color = [BLOSSOM, IVORY, GOLD, BLOSSOM, Color("#e95274")][i % 5]
		for k in 3:
			var head := _around(p, turn + (k - 1) * 0.11, 1.28 - 0.1 * (k % 2), 0.61 + 0.07 * (k % 2))
			_lathe(head, [Vector2(0, -0.055), Vector2(0.068, -0.02), Vector2(0.06, 0.035), Vector2(0, 0.055)],
					[bloom.darkened(0.14), bloom, bloom.lightened(0.16)], 6, k + 1.0)
	var saved := _mesh.frame
	var bark := WOOD.darkened(0.3)
	_lathe(p, [Vector2(0.24, 0.38), Vector2(0.17, 0.9), Vector2(0.14, 2.36), Vector2(0, 2.5)], [bark], 8)
	# Angle, reach, height and size of each cloud of blossom. The low ones each have a bough.
	for b: Array in [[0.4, 1.04, 3.3, 0.94], [1.5, 0.9, 3.62, 0.8], [2.5, 1.12, 3.36, 0.9],
			[3.55, 0.86, 3.7, 0.86], [4.6, 1.08, 3.28, 0.96], [5.6, 0.92, 3.66, 0.82],
			[0.9, 0.52, 4.3, 0.92], [2.95, 0.5, 4.42, 0.84], [5.0, 0.46, 4.36, 0.9], [2.0, 0.1, 4.86, 0.74]]:
		var size: float = b[3]
		var cloud := _around(p, b[0], b[1], b[2])
		_puff(cloud, size, size * 0.86, BLOSSOM.lightened(0.12 * fmod(size * 7, 1.0)), 30 + b[0])
		if b[1] > 0.6:
			var fork := p + Vector3.UP * 2.1
			var bough := cloud - fork
			_mesh.frame = saved * Transform3D(Basis(Quaternion(Vector3.UP, bough.normalized())), fork)
			_lathe(Vector3.ZERO, [Vector2(0.1, 0), Vector2(0.05, bough.length())], [bark], 6)
			_mesh.frame = saved
	# Fallen petals on the paving.
	for i in 26:
		var at := _around(p, i * 2.4, 1.78 + fmod(i * 0.618, 1.0) * 1.5, 0)
		_path(at.x, at.z, 0.09, 0.07, 0.028, BLOSSOM.lightened(0.2 * (i % 3)))


func _around(p: Vector3, turn: float, reach: float, y: float) -> Vector3:
	return p + Vector3(sin(turn) * reach, y, cos(turn) * reach)


func _lantern(x: float, z: float) -> void:
	var p := Vector3(x, 0, z)
	_lathe(p, [Vector2(0.23, 0), Vector2(0.19, 0.47), Vector2(0.08, 0.6),
			Vector2(0.064, 2.82), Vector2(0.23, 2.95), Vector2(0.29, 3.43),
			Vector2(0.36, 3.45), Vector2(0, 3.75)], [IRON, GOLD, IRON, IRON, IVORY, GOLD, IRON], 8)
	_solid(p + Vector3.UP * 1.53, Vector3(0.24, 3.06, 0.24))


func _bandstand(p: Vector3) -> void:
	_lathe(p, [Vector2(4.45, 0.04), Vector2(0, 0.04)], [IVORY], 8)
	_lathe(p, [Vector2(0, 3.47), Vector2(4.78, 3.47), Vector2(4.78, 3.72),
			Vector2(3.81, 3.84), Vector2(0.88, 5.79), Vector2(0.78, 5.85),
			Vector2(0.78, 6.69), Vector2(1.06, 6.73), Vector2(0, 7.78)],
			[IVORY, BRICK, GOLD, COPPER, IRON, IVORY, BRICK, COPPER], 8)
	for i in 8:
		var post := p + Vector3.BACK.rotated(Vector3.UP, TAU * (i + 0.5) / 8) * 3.89
		_block(post + Vector3.UP * 1.75, Vector3(0.23, 3.5, 0.23), IVORY)
		for level in [0.38, 3.19]:
			_mesh.box(post + Vector3.UP * level, Vector3(0.39, 0.28, 0.39), BRICK)


func _wheel(p: Vector3) -> void:
	_block(p + Vector3.UP * 0.25, Vector3(3.2, 0.5, 2.25), IRON)
	_block(p + Vector3.UP * 1.03, Vector3(2.5, 1.1, 1.75), Color("#a67b6d"))
	_mesh.box(p + Vector3.UP * 1.6, Vector3(2.7, 0.18, 1.86), IVORY)
	_mesh.panel(p.x, 1.04, p.z + 0.9, 1.94, 0.65, IRON)
	_mesh.lettering("THE FIRST WHEEL", p + Vector3(0, 1.04, 0.912), 1.78, 0.33, GOLD)
	var saved := _mesh.frame
	var hub := p + Vector3.UP * 3.37
	for i in 16:
		_mesh.frame = saved * Transform3D(Basis(Vector3.BACK, TAU * i / 16), hub)
		_mesh.box(Vector3.UP * 1.38, Vector3(0.58, 0.32, 0.37), COPPER)
		_mesh.box(Vector3.UP * 1.63, Vector3(0.28, 0.25, 0.29), GOLD)
		if i % 2 == 0:
			_mesh.box(Vector3.UP * 0.78, Vector3(0.16, 1.17, 0.22), COPPER)
	_mesh.frame = saved * Transform3D(Basis(Vector3.RIGHT, PI / 2), hub)
	_lathe(Vector3.ZERO, [Vector2(0, -0.36), Vector2(0.42, -0.36),
			Vector2(0.42, 0.36), Vector2(0, 0.36)], [GOLD, IRON, GOLD])
	_mesh.frame = saved
	_solid(hub, Vector3(2.94, 3.3, 0.42))


func _gardens() -> void:
	_path(0, 0, 3.8, 62)
	_path(0, 0, 50, 3.8, 0.018)
	_lathe(Vector3.ZERO, [Vector2(11, 0.021), Vector2(0, 0.021)], [IVORY], 32)
	_lathe(Vector3.ZERO, [Vector2(10.48, 0.024), Vector2(0, 0.024)], [PATH], 32)
	# The sundial's blade points north.
	_lathe(Vector3.ZERO, [Vector2(2.25, 0), Vector2(2.25, 0.37), Vector2(1.16, 0.5),
			Vector2(0.69, 1.1), Vector2(1.69, 1.29), Vector2(0, 1.3)],
			[BRICK, IVORY, COPPER, IRON, GOLD], 24)
	_solid(Vector3.UP * 0.64, Vector3(3.1, 1.28, 3.1))
	var a := Vector3(0, 1.31, 1)
	var b := Vector3(0, 1.31, -1)
	var c := Vector3(0, 2.9, -1)
	_mesh.face(a, b, c, IRON)
	_mesh.face(c, b, a, IRON)
	_solid(Vector3(0, 1.77, -0.34), Vector3(0.04, 1.01, 1.31))
	for i in 24:
		var p := Vector3.BACK.rotated(Vector3.UP, TAU * i / 24) * 1.43
		_mesh.box(p + Vector3.UP * 1.31, Vector3(0.095, 0.05, 0.095), IRON)
	for side in [-1, 1]:
		for x in [-20, -12, -5, 5, 12, 20]:
			_tree(x, side * 26, _random.randf_range(6.8, 10.5))
		for x in [-21, 21]:
			for z in [6, 13, 20]:
				_tree(x, side * z, _random.randf_range(6.4, 8.3), true)
		for x in [-10, 10]:
			for z in [10, 14, 18]:
				_flowers(x, side * z, 10.5)
			_bench(x, side * 7, PI if side > 0 else 0)
			_lantern(x * 0.49, side * 5)
		_bench(side * 3, side * 16, -side * PI / 2)


func _depot() -> void:
	_path(0, 0, 70, 3)
	_path(0, 0, 3, 64, 0.018)
	for side in [-1, 1]:
		_path(0, side * 20, 50, 2.7, 0.019)
		_path(side * 24, 0, 2.7, 40, 0.021)
		for i in 10:
			_tree(-29 + i * 6.4, side * _random.randf_range(25, 28.5), _random.randf_range(7, 12), true)
		for z in [-17, -10, -5, 5, 10, 17]:
			_tree(side * 30, z, _random.randf_range(6, 9))
		for x in [-12, 12]:
			_bench(x, side * 3, PI if side > 0 else 0)
			_lantern(x * 1.37, side * 3.3)
			_flowers(x, side * 4.3, 5.4)
	_wheel(Vector3(-12, 0, 12))
	_bandstand(Vector3(12, 0, -12))
	# Restored railway water tank on a timber trestle.
	var tank := Vector3(-12, 0, -12)
	for side in [-1, 1]:
		for z in [-2.4, 2.4]:
			_block(tank + Vector3(side * 2.4, 4.5, z), Vector3(0.54, 9, 0.54), WOOD)
		for y in [3.4, 6.6, 8.85]:
			_mesh.box(tank + Vector3(side * 2.4, y, 0), Vector3(0.67, 0.34, 5.65), IRON)
			_mesh.box(tank + Vector3(0, y + 0.24, side * 2.4), Vector3(5.65, 0.34, 0.67), IRON)
	_lathe(tank, [Vector2(0, 9), Vector2(4, 9), Vector2(4, 9.45), Vector2(4, 14),
			Vector2(4.35, 14.22), Vector2(0, 16.64)], [IRON, IRON, BRICK, IVORY, COPPER], 20)
	_mesh.box(tank + Vector3(0, 11.6, 3.95), Vector3(5.27, 1.22, 0.34), IVORY)
	_mesh.lettering("FOUNDRY PARK", tank + Vector3(0, 11.6, 4.14), 4.82, 0.83, IRON)



func _barrier(p: Vector3, yaw: float) -> void:
	var saved := _mesh.frame
	_mesh.frame = saved * Transform3D(Basis(Vector3.UP, yaw), p)
	for x in [-3.25, 0, 3.25]:
		_block(Vector3(x, 0.61, 0.18), Vector3(0.17, 1.22, 0.17), IRON)
		_mesh.box(Vector3(x, 1.27, 0.18), Vector3(0.22, 0.17, 0.22), GOLD)
	_block(Vector3(0, 0.83, 0.32), Vector3(7.2, 0.42, 0.13), IVORY)
	for i in 11:
		var a := Vector3(-3.48 + i * 0.64, 0.62, 0.393)
		var b := a + Vector3.RIGHT * 0.32
		var slant := Vector3(0.23, 0.42, 0)
		_mesh.face(a, b, b + slant, BRICK, a + slant)
	_mesh.frame = saved


func _scenery() -> void:
	# Sample a continuous rectangular shore. Each corner and both ends of the
	# loop reuse the same profile so even the distant ridges meet exactly.
	var corners := [LIMITS.end, Vector2(LIMITS.position.x, LIMITS.end.y),
			LIMITS.position, Vector2(LIMITS.end.x, LIMITS.position.y)]
	var previous: Array = []
	var first: Array = []
	const STEPS := 48
	for i in 4 * STEPS + 1:
		var side := floori(float(i) / STEPS) % 4
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[(side + 1) % 4]
		var edge := a.lerp(b, float(i % STEPS) / STEPS)
		var section := _section(edge, i) if i != STEPS * 4 else first
		if i == 0:
			first = section
		else:
			var colors := [Color("#6bad5b"), Color("#cdaf87"), Color("#429bcd"),
					Color("#67b7da"), Color("#d3bc8c"), Color("#7cab60"), Color("#518957"),
					Color("#567963"), Color("#8485a0"), Color("#686b90"), Color("#cedbee")]
			if side == 1 and i < 78:
				colors[6] = Color("#bd8d65")
				colors[7] = Color("#98644f")
				colors[8] = Color("#c39074")
			for j in section.size() - 1:
				if j in [0, 5, 6, 7]:
					colors[j].a = .85
				if j == 0:
					# The lawn's edge bends with the hills. Tuck the bank under it all the way along, or the
					# sky shows through the join.
					var tuck: Vector3 = (section[0] - section[1]) * Vector3(1, 0, 1) * 0.03
					for k in 6:
						var a0: Vector3 = previous[0].lerp(section[0], k / 6.0)
						var a1: Vector3 = previous[0].lerp(section[0], (k + 1) / 6.0)
						a0.y = _land.height(a0.x, a0.z) - 0.02
						a1.y = _land.height(a1.x, a1.z) - 0.02
						_mesh.face(a0 + tuck, a1 + tuck, previous[1].lerp(section[1], (k + 1) / 6.0), colors[0],
								previous[1].lerp(section[1], k / 6.0))
					continue
				_mesh.face(previous[j], section[j], section[j+1], colors[j], previous[j+1])
			for k in 3:
				var p: Vector3 = previous[5].lerp(section[5], k / 3.0)
				p += (section[6] - section[5]) * _random.randf_range(0.1, 0.86)
				if p.x > 314 and absf(p.z - 173) < 11:
					continue
				var height := _random.randf_range(5.8, 14.7)
				var hue := Color("#285847").lerp(Color("#498f67"), _random.randf())
				hue.a = .78 if i % 3 == 0 else Seasons.crown(hash(p))
				_lathe(p, [Vector2(height * 0.36, -1), Vector2(0, height)], [hue], 6)
		previous = section
	_bridge()


func _section(edge: Vector2, i: int) -> Array:
	var direction := (edge - LIMITS.get_center()).normalized()
	var edge_height: float = _land.height(edge.x, edge.y)
	var bank := 5 + 3.4 * sin(i * 0.46) + 1.5 * edge_height
	var river := 33 + 7 * sin(i * 0.29)
	var peak := _random.randf_range(51, 115)
	var distances := [0, bank, bank + 3, river - 3, river, river + 4, 65, 92, 114, 158, 209, 220]
	var heights := [edge_height, 0.6 * edge_height - 0.2, -1.27, -1.27, -1.27, 0, 2, 13 + sin(i * 0.53) * 5,
			14 + sin(i * 0.53) * 5, 17, peak * 0.83, peak]
	var section := []
	for j in distances.size():
		var point: Vector2 = edge + direction * distances[j]
		section.append(Vector3(point.x, heights[j], point.y))
	return section


func _bridge() -> void:
	var saved := _mesh.frame
	_mesh.frame = saved.translated_local(Vector3(314, 0, 173))
	_mesh.box(Vector3(39, -0.29, 0), Vector3(78, 0.61, 7.45), Color("#696b8b"))
	for x in [9, 49]:
		_mesh.box(Vector3(x, -1.27, 0), Vector3(2.4, 2.42, 8.35), Color("#b5a5a5"))
	for side in [-1, 1]:
		var rail := Vector3(30, 1.18, side * 3.66)
		_mesh.box(rail, Vector3(60, 0.24, 0.23), BRICK)
		for i in 11:
			var x := i * 5.9
			var top := 2.5 + 7.8 * sin(PI * i / 10)
			var a := Vector3(x, top, rail.z)
			_mesh.box(Vector3(x, top / 2, rail.z), Vector3(0.31, top, 0.31), BRICK)
			if i == 10:
				continue
			var b := Vector3(x + 5.9, 2.5 + 7.8 * sin(PI * (i + 1) / 10), rail.z)
			_mesh.frame = saved * Transform3D(Basis(Vector3.BACK, atan2(b.y - a.y, 5.9)),
					Vector3(314, 0, 173) + a.lerp(b, 0.5))
			_mesh.box(Vector3.ZERO, Vector3(a.distance_to(b) + 0.24, 0.49, 0.54), BRICK)
			_mesh.frame = saved.translated_local(Vector3(314, 0, 173))
	_mesh.frame = saved
