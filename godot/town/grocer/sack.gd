extends "res://town/grocer/stock.gd"
## A paper sack of groceries in one mesh. The paper and what it holds move by
## blend shapes, so the opening can pose it at any frame, a loose one can give when
## it lands, and a resting one is just a mesh.

enum {SETTLE, HOP, SWAY_X, SWAY_Z}
const SHAPES := ["settle", "hop", "sway x", "sway z"]
const LINING := Color("7d4d2b")
const PAPER := .4   # vertex alpha that marks bare kraft for the town's paper shading

var tops: Array[AABB] = []    # what stands above the mouth, so a loose sack can collide with it
var _size: Vector3
var _base: Vector3
var _heave := PackedFloat32Array()    # per corner: how far a jolt lifts it, 0 for the paper
var _grid: Array[PackedVector3Array] = []
var _xs: Array
var _vs: Array
var _rng := RandomNumberGenerator.new()


# label: half its width, its foot and its head, as shares of the front.
func paper(at: Vector3, size: Vector3, tint: Color, label: Vector3, seed_: int, cuff := 0.0) -> void:
	_base = at
	_size = size
	_rng.seed = seed_
	frame = Transform3D(Basis.IDENTITY, at)
	_xs = [-1, -.5 - label.x * .5, -label.x, -label.x / 3, label.x / 3, label.x, .5 + label.x * .5]
	_vs = [0, .045, label.y * .55, label.y, lerpf(label.y, label.z, .33), lerpf(label.y, label.z, .67), label.z,
			lerpf(label.z, 1, .45), lerpf(label.z, 1, .8), 1]
	var plan := []   # front, right, back and left, counterclockwise from above
	for x: float in _xs:
		plan.append([Vector2(x, 1), Vector2(0, 1), 1 - x * x])
	for z: float in [1, .5, 0, -.5]:
		plan.append([Vector2(1, z), Vector2(1, 0), 1 - z * z])
	for x: float in _xs:
		plan.append([Vector2(-x, -1), Vector2(0, -1), 1 - x * x])
	for z: float in [1, .5, 0, -.5]:
		plan.append([Vector2(-1, -z), Vector2(-1, 0), 1 - z * z])
	var tired := _rng.randf() * TAU
	for v: float in _vs:
		var ring := PackedVector3Array()
		for spot: Array in plan:
			var out: Vector2 = spot[1]
			var p: Vector2 = spot[0] * Vector2(size.x, size.z) * .5 * (1. - .045 * v)
			# Cans press the broad sides out. The gusset still folds inwards.
			var push: float = sin(PI * clampf(v * .93 + .05, 0, 1)) * .035 * size.z * spot[2]
			if out.x != 0:
				push = -size.x * (.018 + .075 * v * v) if spot[2] == 1. else push * .3
			p += out * push
			var worn := (.0036 * maxf(1, size.y / .4) if out.y <= 0 or v < label.y or v > label.z else .0014) * minf(v * 9, 1)
			p += Vector2(_rng.randf_range(-worn, worn), _rng.randf_range(-worn, worn))
			# Hands pull one edge of the mouth lower than the other.
			var y := v * size.y
			y += v * v * v * size.y * .03 * sin(atan2(p.y, p.x) * 2. + tired)
			ring.push_back(Vector3(p.x, y, p.y))
		_grid.push_back(ring)
	var n := plan.size()
	for j in _grid.size() - 1:
		var low := _grid[j]
		var high := _grid[j + 1]
		for i in n:
			var k := (i + 1) % n
			var side: bool = plan[i][1].x != 0
			var shade_ := tint.darkened(.13 if side else .0).darkened(_rng.randf() * .07)
			if j == _grid.size() - 2:
				shade_ = shade_.lightened(.12)
			var inside := LINING.lerp(tint, .1 + .5 * _vs[j] * _vs[j])
			_fold(low[i], low[k], high[k], high[i], shade_, (i + j) % 2 == 0)
			var thick := Vector3(1 - .006 / size.x, 1, 1 - .006 / size.z)
			_fold(low[k] * thick, low[i] * thick, high[i] * thick, high[k] * thick, inside, (i + j) % 2 == 0)
	for i in range(1, n - 1):
		face(_grid[0][0], _grid[0][i + 1], _grid[0][i], _bare(tint.darkened(.3)))
		# The same sheet from inside. Without it you look through the sack at the floor.
		var up := Vector3.UP * .004
		face(_grid[0][0] + up, _grid[0][i] + up, _grid[0][i + 1] + up, _bare(LINING.darkened(.2)))
	if cuff > 0:
		_turn_down(cuff, tint.lightened(.16))
	else:
		_pink(tint.lightened(.12))
	_held(0)


func _bare(tint: Color, alpha := PAPER) -> Color:
	tint.a = alpha
	return tint


# Split each patch across alternate corners. Flat triangles read as creased paper.
func _fold(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, other: bool,
		alpha := PAPER) -> void:
	if other:
		face(a, b, c, _bare(tint, alpha))
		face(a, c, d, _bare(tint.darkened(.012 if alpha == 1. else .045), alpha))
	else:
		face(b, c, d, _bare(tint, alpha))
		face(b, d, a, _bare(tint.darkened(.012 if alpha == 1. else .045), alpha))


# The zigzag a paper mill's knife leaves along the mouth.
func _pink(tint: Color) -> void:
	var top := _grid[-1]
	for i in top.size():
		var a := top[i]
		var b := top[(i + 1) % top.size()]
		var teeth := maxi(1, roundi(a.distance_to(b) / .015))
		for j in teeth:
			var p := a.lerp(b, float(j) / teeth)
			var q := a.lerp(b, float(j + 1) / teeth)
			var tip := (p + q) * .5 + Vector3.UP * .009
			face(p, q, tip, _bare(tint))
			face(q, p, tip, _bare(tint.darkened(.3)))


func _turn_down(depth: float, tint: Color) -> void:
	var top := _grid[-1]
	var n := top.size()
	var lip := PackedVector3Array()
	var hem := PackedVector3Array()
	for p in top:
		var out := Vector3(p.x, 0, p.z).normalized()
		lip.push_back(p + out * .005 + Vector3.UP * .004)
		hem.push_back(p + out * (.012 + _rng.randf() * .005) + Vector3.DOWN * depth * _rng.randf_range(.86, 1.1))
	for i in n:
		var k := (i + 1) % n
		_fold(hem[i], hem[k], lip[k], lip[i], tint.darkened(_rng.randf() * .08), i % 2 == 0)
		_fold(lip[i], lip[k], top[k], top[i], tint.lightened(.1), true)
		_fold(hem[k], hem[i], top[i], top[k], tint.darkened(.45), true)


# The label is pasted on: it takes every crease of the paper under it.
func label(tint: Color) -> void:
	for j in range(3, 6):
		for i in range(2, 5):
			var lift := Vector3.BACK * .0014
			_fold(_grid[j][i] + lift, _grid[j][i + 1] + lift, _grid[j + 1][i + 1] + lift,
					_grid[j + 1][i] + lift, tint, (i + j) % 2 == 0, 1.)
	_held(0)


func print_on(words: String, v: float, width: float, height: float, tint: Color) -> void:
	var first := _points.size()
	lettering(words, Vector3(0, v * _size.y, 0), width, height, tint)
	for i in range(first, _points.size()):
		_points[i].z += _front(_points[i] - _base) + .0032
	_held(0)


func _front(p: Vector3) -> float:
	var j := 3
	while j < 5 and p.y > _grid[j + 1][3].y:
		j += 1
	var i := 2
	while i < 4 and p.x > _grid[j][i + 1].x:
		i += 1
	var low := _grid[j]
	var high := _grid[j + 1]
	var s := clampf(inverse_lerp(low[i].x, low[i + 1].x, p.x), 0, 1)
	return lerpf(lerpf(low[i].z, low[i + 1].z, s), lerpf(high[i].z, high[i + 1].z, s),
			clampf(inverse_lerp(low[i].y, high[i].y, p.y), 0, 1))


# The heavy packets at the bottom. They hold up what shows at the mouth.
func bed(top: float, tints: Array) -> void:
	# Clear of the base, which stays put when a hard landing pushes the load down.
	var foot := .08 * _size.y
	var room := Vector2(_size.x * .8, _size.z * .86)
	for i in 4:
		var wide := room.x * (.55 if i % 3 == 0 else .43)
		pack((room.x - wide) * (.5 if i % 2 else -.5), foot, room.y * (.25 if i > 1 else -.25))
		packet(Vector3(wide, top - foot - (0. if i > 1 else .016 + .012 * i), room.y * .48), tints[i])
		stow(.3)


# Aim the next item from the foot of the sack. Close it with stow().
func pack(x: float, y: float, z: float, turned := Vector3.ZERO) -> void:
	frame = Transform3D(Basis.from_euler(turned), _base + Vector3(x, y, z))


func stow(heave: float) -> void:
	var above := AABB()
	for i in range(_heave.size(), _points.size()):
		var p := _points[i] - _base
		if p.y > _size.y:
			above = above.expand(p) if above.position else AABB(p, Vector3.ZERO)
	if above.size.y > .01:
		tops.append(above)
	_held(heave)
	frame = Transform3D(Basis.IDENTITY, _base)


func _held(heave: float) -> void:
	var first := _heave.size()
	_heave.resize(_points.size())
	for i in range(first, _heave.size()):
		_heave[i] = heave


# How each shape at full strength moves a point of the sack.
func _moved(p: Vector3, heave: float, shape: int) -> Vector3:
	var v := p.y / _size.y
	match shape:
		SETTLE:
			if heave > 0:   # the load goes down with its sack but keeps its own form
				return p + Vector3.DOWN * .055 * _size.y
			var crush := sin(PI * clampf(v, 0, 1))
			p.x += p.x * .055 * crush
			p.z += p.z * .15 * crush
			p.y -= _size.y * .1 * v * v
			# Two soft pleats open across the front as it folds.
			p.z += signf(p.z) * .0045 * sin(v * 17.) * crush
		HOP:
			p += Vector3(p.z * .16, 1 + p.x * .9, -p.x * .16) * heave * .075 * _size.y
		SWAY_X:
			p.x += .075 * _size.y * v * v * (1.3 if heave > 0 else 1.)
			p.y -= .06 * p.x * v
		SWAY_Z:
			p.z += .075 * _size.y * v * v * (1.3 if heave > 0 else 1.)
			p.y -= .06 * p.z * v
	return p


func sack_mesh(paint: Material) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	# Godot packs a shape's normals as unit directions, so a small difference would
	# arrive at full length. Whole normals survive that, and this mode blends them.
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var targets: Array[Array] = []
	for shape in SHAPES.size():
		mesh.add_blend_shape(SHAPES[shape])
		var spots := PackedVector3Array()
		var tilt := PackedVector3Array()
		spots.resize(_points.size())
		tilt.resize(_points.size())
		for i in _points.size():
			var p := _points[i] - _base
			var normal := _normals[i]
			var to := _moved(p, _heave[i], shape)
			spots[i] = _base + to
			# Carry two tangents along so the light follows the crease.
			var a := normal.cross(Vector3.RIGHT if absf(normal.x) < .8 else Vector3.UP).normalized()
			var b := normal.cross(a)
			var turned := (_moved(p + a * .001, _heave[i], shape) - to).cross(
					_moved(p + b * .001, _heave[i], shape) - to).normalized()
			# Less than the true turn. A folding sack faces the floor for two frames, and
			# under ceiling lights that reads as a black flash instead of a crease.
			tilt[i] = normal.lerp(turned, .6 if shape == SETTLE else 1.).normalized()
		var target := []
		target.resize(Mesh.ARRAY_MAX)
		target[Mesh.ARRAY_VERTEX] = spots
		target[Mesh.ARRAY_NORMAL] = tilt
		targets.append(target)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, targets)
	mesh.surface_set_material(0, paint)
	return mesh


# The two sacks in the opening's trolley. The space at the front of the second is
# left free: something rises out of it on the next beat.
static func trolley(cart: Node3D, paint: Material) -> void:
	for j in 2:
		var b := new()
		b.paper(Vector3(-.243 + .49 * j, .524, 0), Vector3(.416, .632 + .014 * j, .478),
				Color("c3854a") if j == 0 else Color("bb7c42"), Vector3(.86, .29, .79), 31 + j)
		b.label(Color("edd381"))
		b.print_on("SPRINGFIELD", .647, .329, .066, Color("902d3d"))
		b.print_on("MALL", .468, .24, .116, Color("902d3d"))
		b.bed(.4, [Color("4a88c0"), Color("b62e38"), CREAM, Color("327270")])
		if j == 0:
			b.pack(-.098, .39, .02, Vector3(.1, .5, .09))
			b.loaf(.6, .042)
			b.stow(.75)
			b.pack(-.02, .52, .1, Vector3(.13, .2, .02))
			b.greens(.38, .1, 10)
			b.stow(1.)
			b.pack(.082, .5, .04, Vector3(.03, -.25, -.05))
			b.packet(Vector3(.135, .36, .07), Color("e17d26"))
			b.panel(0, .27, .0362, .1, .07, CREAM)
			b.stow(.55)
		else:
			b.pack(.09, .57, -.02, Vector3(-.05, -.22, -.06))
			b.greens(.42, .085, 10, Color("6da83c"))
			b.stow(1.)
			b.pack(-.094, .55, .03, Vector3(0, .2, .02))
			b.carton(Vector3(.092, .31, .092), Color("4a88c0"))
			b.stow(.5)
			b.pack(-.05, .46, -.09, Vector3(-.05, .9, -.1))
			b.loaf(.6, .04)
			b.stow(.8)
		var part := MeshInstance3D.new()
		part.name = "Trolley" if j == 0 else "Second bag"
		part.mesh = b.sack_mesh(paint)
		part.set_meta(&"no_ink", true)
		cart.add_child(part)


# Where a damped spring is, `age` after it was at `from` moving at `speed`.
static func _spring(age: float, from: float, speed: float, rest: float) -> float:
	const DAMP := 8.5
	const RATE := 25.0
	return rest + exp(-DAMP * age) * ((from - rest) * cos(RATE * age)
			+ (speed + DAMP * (from - rest)) / RATE * sin(RATE * age))


# Everything in the trolley shot from the clock alone. `age` counts from the moment
# the second sack meets the wire, `u` runs over the shot.
static func ride(first: MeshInstance3D, second: MeshInstance3D, age: float, u: float) -> void:
	second.position.y = maxf(0., 4.905 * (.80 * .80 - pow(maxf(0., age + .80), 2)))
	var after := maxf(0., age)
	# The trolley pulls away, then slows. Loose tops trail behind each change.
	var trail := -.5 * (1. - 2. * u) + .16 * sin(age * 8.3) * 4. * u * (1. - u)
	var near := maxf(0., age - .035)
	first.set_blend_shape_value(SETTLE, _spring(near, .12, 9., .12))
	first.set_blend_shape_value(HOP, _toss(near) * .4)
	first.set_blend_shape_value(SWAY_X, trail - _spring(near, 0., 11., 0.))
	first.set_blend_shape_value(SWAY_Z, .13 * sin(age * 11.))
	second.set_blend_shape_value(SETTLE, _spring(after, -.3, 33., .2) if age > 0 else -.3)
	second.set_blend_shape_value(HOP, _toss(after))
	second.set_blend_shape_value(SWAY_X, trail * smoothstep(0., .3, age) + _spring(after, 0., 8., 0.))
	second.set_blend_shape_value(SWAY_Z, _spring(after, 0., -7., 0.) + .13 * sin(age * 11.7) * smoothstep(0., .4, age))


# The load leaves the bottom as the paper springs back, then lands twice more.
static func _toss(age: float) -> float:
	var late := maxf(0., age - .06)
	return absf(sin(late * 13.)) * exp(-5.5 * late)


# Gives a loose sack its weight. Whatever changes the speed of the sack leaves its
# load behind for a moment. Runs only from the first touch until it is calm again.
class Give extends Node:
	var _item: Carried
	var _look: MeshInstance3D
	var _lean := Vector3.ZERO    # sway along x, how far it is squashed, sway along z
	var _speed := Vector3.ZERO
	var _was := Vector3.ZERO

	func _init(item: Carried) -> void:
		_item = item
		_look = item.looks

	func _ready() -> void:
		set_physics_process(false)
		_item.taken.connect(func(_hand: XRController3D): set_physics_process(true))
		_item.hit.connect(_struck)
		_item.body.body_entered.connect(func(_other: Node): set_physics_process(true))

	# Paper dents before the whole sack gets going.
	func _struck(_by: Node3D, at: Vector3, speed: float) -> void:
		var away := _item.body.to_local(at).direction_to(_item.box.get_center())
		_speed += away * Vector3(1, 0, 1) * minf(speed, 4.) * 6.
		_speed.y += minf(speed, 4.) * 3.
		set_physics_process(true)

	func _physics_process(dt: float) -> void:
		var body := _item.body
		var push := body.global_basis.inverse() * (body.linear_velocity - _was).limit_length(6.)
		_was = body.linear_velocity
		_speed += Vector3(-push.x, push.y, -push.z) * 6.5
		var step := minf(dt, 1. / 60.)
		_speed += (-_lean * 640. - _speed * 15.) * step
		_lean = (_lean + _speed * step).clamp(Vector3(-1.2, -.5, -1.2), Vector3(1.2, 1.15, 1.2))
		var calm := _item.lies_still() and _lean.length() < .008 and _speed.length() < .2
		if calm:
			_lean = Vector3.ZERO
			_speed = Vector3.ZERO
			_was = Vector3.ZERO
			set_physics_process(false)
		_look.set_blend_shape_value(SETTLE, _lean.y)
		_look.set_blend_shape_value(HOP, clampf(-_lean.y * 1.7, 0, 1))
		_look.set_blend_shape_value(SWAY_X, _lean.x)
		_look.set_blend_shape_value(SWAY_Z, _lean.z)
