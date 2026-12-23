# Behaviour "clothesline": the wash drying between the two T-posts. The line,
# the pegs and the clothes are one mesh that its shader moves, so a day's wash
# costs one draw call and no script. One towel is real cloth from the spec,
# for a hand to take. The prop is the north bar and the lines run south.
extends Node3D

const SPAN := 4.0     # metres between the bars, as in the spec
const SAG := 0.16     # how far the wet wash pulls each line down
const ROWS := [0.40, 0.0, -0.40]   # the three lines, nearest the lawn first
const NEAR := 8.0     # metres: from further off nobody sees the real towel stir
const PEG := Color("c99a5b")
const ROPE := Color("ddc293")
const WHITE := Color("f6f0e2")

var towel: Cloth
var wash: MeshInstance3D
var _paint: ShaderMaterial
var _puffs := Timer.new()
var _air := 0.0


func setup(the_prop: Node3D, main: Node) -> void:
	var bar := the_prop as MeshInstance3D
	var end := bar.global_transform * bar.mesh.get_aabb().get_center()
	var cut := HungCloth.new()
	for z: float in ROWS:
		for i in 16:
			cut.rod(_line(i * SPAN / 16.0, z), _line((i + 1) * SPAN / 16.0, z), 0.012, ROPE)
	_wash(cut)
	_paint = HungCloth.paint()
	wash = cut.build(_paint, 0.7)
	wash.name = "Washing"
	add_child(wash)
	# The mesh runs along its X and faces the lawn, which is west.
	wash.global_transform = Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), end)
	if Settings.pc_detail:
		main.house.crown_materials.append(_paint)
	for cloth: Cloth in the_prop.find_children("*", "Cloth", true, false):
		towel = cloth
	_stir(end)


# Where a line is, a distance from the north bar.
func _line(along: float, z: float) -> Vector3:
	var u := along / SPAN
	return Vector3(along, -SAG * 4.0 * u * (1.0 - u), z)


func _wash(cut: HungCloth) -> void:
	var sky := Color("9cc4dc")
	var leaf := Color("6fae8f")
	var butter := Color("f2d27c")
	var rose := Color("d98a86")
	var plum := Color("8d7bb0")
	# Nearest the lawn: a shirt by its shoulders, two tea towels and a pair of socks.
	_shirt(cut, 0.84, leaf)
	_oblong(cut, 0, 2.62, 0.42, 0.62, 2, func(s: float, a: float) -> Color:
		return rose if absf(a) > 0.15 or absf(s - 0.50) < 0.035 else WHITE)
	_oblong(cut, 0, 3.12, 0.40, 0.56, 2, func(s: float, _a: float) -> Color:
		return plum if int(s / 0.08) % 2 else WHITE)
	for x: float in [3.48, 3.67]:
		_piece(cut, 0, x, [Vector3(0, -0.045, 0.045), Vector3(0.21, -0.04, 0.045), Vector3(0.26, -0.045, 0.11),
				Vector3(0.31, -0.03, 0.135), Vector3(0.335, 0.01, 0.11)], 1, 4,
				func(s: float, a: float) -> Color: return butter if s < 0.045 or a > 0.07 else sky)
	# The sheets go in the middle, where a gale can't sweep them through the hedge.
	_oblong(cut, 1, 1.30, 1.40, 1.08, 4, func(s: float, _a: float) -> Color:
		return butter if s < 0.12 or s > 0.96 else WHITE)
	_oblong(cut, 1, 2.95, 1.66, 1.04, 4, func(s: float, _a: float) -> Color:
		return WHITE if s < 0.04 or absf(s - 0.90) < 0.02 else sky)
	# Beside the hedge only short things.
	_oblong(cut, 2, 0.60, 0.62, 0.74, 2, func(s: float, _a: float) -> Color:
		return plum.lightened(0.45) if absf(s - 0.62) < 0.04 else plum)
	_oblong(cut, 2, 2.10, 0.52, 0.72, 2, func(s: float, _a: float) -> Color:
		return leaf.lightened(0.35) if s > 0.09 else WHITE)
	_oblong(cut, 2, 3.44, 0.46, 0.64, 2, func(s: float, _a: float) -> Color:
		return rose if s > 0.56 else rose.lightened(0.5))
	for x: float in [1.56, 1.94]:   # these two hold the real towel
		_peg(cut, _line(x, ROWS[0]), 0.034)


# A shirt is one front, the inside of its back seen over the neck, and two
# sleeves tucked in behind the seams.
func _shirt(cut: HungCloth, at: float, dye: Color) -> void:
	const NECK := 0.10    # half as wide as the neck
	const LONG := 0.66
	# How far below the line its top edge is, dipping between the two pegs.
	var top := func(a: float) -> float: return 0.026 * (1.0 - pow(a / 0.18, 2.0)) + 0.006
	var dip := func(a: float) -> float: return 0.072 * maxf(1.0 - pow(a / NECK, 2.0), 0.0)
	var fall := func(s: float, a: float) -> float: return top.call(a) + dip.call(a) * (1.0 - s / LONG) + s
	var front := func(s: float, a: float) -> Vector3:
		# The folds die out toward the seams, where the sleeves are sewn on.
		var fold := 0.024 * cos(27.0 * a + 0.8 - 2.0 * s) * smoothstep(0.02, 0.30, s) * maxf(1.0 - pow(a / 0.235, 4.0), 0.0)
		return _line(at + a, ROWS[0]) + Vector3(0.0, -fall.call(s, a), fold)
	var rows := PackedFloat32Array([0.0, 0.026])
	for i in 15:
		rows.append(lerpf(0.026, 0.625, (i + 1.0) / 15.0))
	rows.append(LONG)
	cut.sheet(rows, 26, func(s: float) -> Vector2:
				var half := lerpf(0.215, 0.232, smoothstep(0.0, 0.2, s)) + 0.02 * s
				return Vector2(-half, half),
			front, func(s: float, a: float) -> Color:
				return WHITE if s > 0.625 or (s < 0.026 and absf(a) < NECK) else dye, 1.0, fall)
	var behind := func(s: float, a: float) -> float: return top.call(a) + 0.012 * (1.0 - pow(a / NECK, 2.0)) + s
	cut.sheet([0.0, 0.026, 0.12], 10, func(_s: float) -> Vector2: return Vector2(-NECK - 0.012, NECK + 0.012),
			func(s: float, a: float) -> Vector3: return _line(at + a, ROWS[0]) + Vector3(0.0, -behind.call(s, a), -0.014),
			func(s: float, _a: float) -> Color: return WHITE.darkened(0.12) if s < 0.026 else dye.darkened(0.35), 1.0, behind)
	for side: float in [-1.0, 1.0]:
		# From the shoulder seam to the cuff, and across from the top of the arm to the underside.
		var arm := func(s: float, a: float) -> Vector2:
			var upper := Vector2(0.196, 0.010).lerp(Vector2(0.392, 0.172), s) + Vector2(0.010, -0.012) * sin(PI * s)
			return upper.lerp(Vector2(0.198, 0.205).lerp(Vector2(0.306, 0.276), s), a)
		cut.sheet([0.0, 0.14, 0.28, 0.42, 0.56, 0.70, 0.84, 1.0], 9, func(_s: float) -> Vector2: return Vector2(0.0, 1.0),
				func(s: float, a: float) -> Vector3:
					var p: Vector2 = arm.call(s, a)
					var puff := (0.020 * sin(PI * a) + 0.006 * sin(9.0 * a + 3.0 * s)) * s
					return _line(at + side * p.x, ROWS[0]) + Vector3(0.0, -p.y, puff - 0.007 * (1.0 - s)),
				func(s: float, _a: float) -> Color: return WHITE if s > 0.84 else dye.darkened(0.06), 1.0,
				func(s: float, a: float) -> float: return arm.call(s, a).y)
	for a: float in [-0.18, 0.18]:
		_peg(cut, _line(at + a, ROWS[0]))


func _oblong(cut: HungCloth, line: int, at: float, wide: float, drop: float, spans: int, dye: Callable) -> void:
	_piece(cut, line, at, [Vector3(0, -wide * 0.5, wide * 0.5), Vector3(drop, -wide * 0.5, wide * 0.5)], spans,
			maxi(18, roundi(wide * 24.0)), dye)


# `shape` lists the outline from the line down: how far down, its left end, its
# right end. `spans` is how many gaps there are between its pegs.
func _piece(cut: HungCloth, line: int, at: float, shape: Array, spans: int, columns: int, dye: Callable) -> void:
	var last: Vector3 = shape.back()
	var drops := PackedFloat32Array([0.0])
	for k in shape.size() - 1:
		var steps := maxi(1, roundi((shape[k + 1].x - shape[k].x) / 0.04))
		for i in steps:
			drops.append(lerpf(shape[k].x, shape[k + 1].x, (i + 1.0) / steps))
	var top: Vector3 = shape[0]
	var edge := func(s: float) -> Vector2:
		var k := 0
		while k < shape.size() - 2 and s > shape[k + 1].x:
			k += 1
		var u := inverse_lerp(shape[k].x, shape[k + 1].x, s)
		return Vector2(lerpf(shape[k].y, shape[k + 1].y, u), lerpf(shape[k].z, shape[k + 1].z, u))
	var gap := (top.z - top.y) / spans
	var rest := func(s: float, a: float) -> Vector3:
		var p := _line(at + a, ROWS[line])
		var u := (a - top.y) / gap
		# Between two pegs the top hangs slack. Soft folds fall from each peg and
		# fade where the weight of the hem pulls the cloth flat.
		var slack := 0.045 * gap / 0.4 * absf(sin(PI * u)) * exp(-3.0 * s)
		var fold := cos(TAU * u) * 0.65 + cos(TAU * 2.0 * u + at * 5.0) * 0.35
		return p + Vector3(0.0, -s - slack, 0.034 * minf(gap / 0.2, 1.0) * fold * smoothstep(0.0, 0.16, s) * (1.0 - 0.45 * s / last.x))
	cut.sheet(drops, columns, edge, rest, dye)
	for i in spans + 1:
		_peg(cut, _line(at + lerpf(top.y + 0.02, top.z - 0.02, float(i) / spans), ROWS[line]))


# `open` is how far apart its feet are, for the thickness of what it holds.
func _peg(cut: HungCloth, at: Vector3, open := 0.022) -> void:
	for side: float in [-1.0, 1.0]:   # two legs, closed on the line
		cut.rod(at + Vector3(0, 0.03, side * 0.004), at + Vector3(0, -0.055, side * open * 0.5), 0.013, PEG, 4)


# The real towel gets the same weave as the painted wash round it: a hem that is
# a shade darker, two stripes at its foot, and soft shade in its folds.
func _towel_picture(size: Vector2, line: float) -> Image:
	var coral := Color("ef8e6b")
	var picture := Image.create_empty(144, 288, true, Image.FORMAT_RGB8)
	for y in 288:
		var v := (y + 0.5) / 288.0
		var from_hem := (1.0 - v) * size.y if v > line else v * size.y
		var below := clampf(absf(v - line) / 0.25, 0.0, 1.0)   # the folds start under the pegs
		for x in 144:
			var u := (x + 0.5) / 144.0
			var tint := WHITE if absf(from_hem - 0.085) < 0.016 or absf(from_hem - 0.135) < 0.007 else coral
			if from_hem < 0.022 or minf(u, 1.0 - u) * size.x < 0.010:
				tint = coral.darkened(0.18)
			var fold := 0.5 - 0.5 * cos(TAU * 3.5 * u + 0.5 * sin(4.0 * v))
			picture.set_pixel(x, y, tint.darkened(0.17 * below * fold * fold))
	return picture


# It answers the same wind as the rest, but only with somebody there to see it.
func _stir(at: Vector3) -> void:
	if not towel:
		return
	towel.peg_up(_towel_picture, 0.022)
	if not Settings.pc_detail:
		return
	_puffs.wait_time = 0.05
	_puffs.process_callback = Timer.TIMER_PROCESS_PHYSICS
	_puffs.timeout.connect(_puff)
	add_child(_puffs)
	var ball := SphereShape3D.new()
	ball.radius = NEAR
	var shape := CollisionShape3D.new()
	shape.shape = ball
	var near := Area3D.new()
	near.collision_layer = 0
	near.collision_mask = FoliageTouch.PLAYER
	near.monitorable = false
	near.add_child(shape)
	add_child(near)
	near.global_position = at + Vector3.BACK * SPAN * 0.5
	near.body_entered.connect(func(_body: Node3D): _puffs.start())
	near.body_exited.connect(func(_body: Node3D): _puffs.stop())


# It leans as far as the shader leans the others, by the push that holds it there.
func _puff() -> void:
	_air += _puffs.wait_time
	if towel.loose or towel.holder:
		return
	var gale: Vector2 = _paint.get_shader_parameter("wind") if _paint.get_shader_parameter("wind") != null else Vector2.ZERO
	var lean := 0.05 + 0.05 * sin(0.83 * _air) + 0.03 * sin(2.1 * _air) + 0.05 * gale.x
	lean *= 1.0 + minf(gale.length() * 0.03, 0.35) * sin(5.3 * _air)
	towel.nudge(Vector3.RIGHT * (9.8 * 1.25 * lean / (1.0 + absf(lean)) * _puffs.wait_time))
