extends Node3D
## New Year's clocks on Town Hall: a big one on the gable, and live dials over the four painted ones of
## the tower. They follow the show, never the house's own time. The cracks in the gable are here too,
## because they run round the big clock and never over its face.

const Batch := preload("res://town/exteriors/batch.gd")
const Civic := preload("res://town/opening/civic.gd")
const GABLE := Vector3(-55, 12.023, 55.90)
const TOWER := Vector3(-55, 17.221, 50)
const R := .80
const RED := Color("e0342c")
const WALL := .025    # metres the cracks stand in front of the gable's painted face

var _paint := ShaderMaterial.new()


func setup(town: Node) -> void:
	_paint.shader = preload("res://town/seasons/newyear/clock.gdshader")
	var dials := MultiMesh.new()
	dials.transform_format = MultiMesh.TRANSFORM_3D
	dials.mesh = _dial()
	dials.instance_count = 5
	dials.set_instance_transform(0, Transform3D(Basis.IDENTITY, GABLE))
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI / 2)
		dials.set_instance_transform(i + 1, Transform3D(turn.scaled_local(Vector3.ONE * .9 / R), TOWER + turn.z * 1.20))
	var clocks := MultiMeshInstance3D.new()
	clocks.name = "Clocks"
	clocks.multimesh = dials
	clocks.material_override = _paint
	clocks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clocks.set_meta(&"no_ink", true)
	add_child(clocks)
	_cracks()
	show_time(-10.0)
	set_power(true)


func _disc(b: Batch, z: float, r: float, tint: Color, inner := 0.0) -> void:
	const SIDES := 48
	for i in SIDES:
		var a := Vector3.UP.rotated(Vector3.BACK, TAU * i / SIDES)
		var c := Vector3.UP.rotated(Vector3.BACK, TAU * (i + 1) / SIDES)
		var at := Vector3.BACK * z
		if inner > 0.0:
			b.face(at + a * inner, at + a * r, at + c * r, tint, at + c * inner)
		else:
			b.face(at, at + a * r, at + c * r, tint)


func _dial() -> ArrayMesh:
	var b := Batch.new()
	# A drum reaches back to the wall, so the dial does not float beside it.
	for i in 48:
		var a := Vector3.UP.rotated(Vector3.BACK, TAU * i / 48) * R
		var c := Vector3.UP.rotated(Vector3.BACK, TAU * (i + 1) / 48) * R
		b.face(a + Vector3.FORWARD * .12, c + Vector3.FORWARD * .12, c, Civic.BRONZE, a)
	_disc(b, 0.0, R - .06, Civic.CREAM)
	_disc(b, .012, R, Civic.GOLD, R - .035)
	_disc(b, .012, R - .035, Civic.BRONZE, R - .085)
	for i in 60:
		if i % 5:
			b.frame = Transform3D(Basis(Vector3.BACK, i * TAU / 60), Vector3.ZERO)
			b.panel(0, .672, .006, .012, .045, Civic.EDGE)
	for i in 12:
		b.frame = Transform3D(Basis(Vector3.BACK, -i * TAU / 12), Vector3.ZERO)
		b.panel(0, .655, .006, .05 if i % 3 == 0 else .034, .085, Civic.EDGE)
	b.frame = Transform3D.IDENTITY
	for i in 4:
		var at := Vector3.UP.rotated(Vector3.BACK, -i * PI / 2) * .48
		b.lettering(["12", "3", "6", "9"][i], at + Vector3.BACK * .006, .26, .19, Civic.EDGE)
	# Every hand is modelled pointing at twelve. The shader turns it.
	_hand(b, .022, .34, .085, Color(Civic.EDGE, .75))
	_hand(b, .034, .56, .058, Color(Civic.EDGE, .5))
	_hand(b, .046, .64, .034, Color(RED, .25))
	b.frame = Transform3D(Basis.IDENTITY, Vector3(0, .45, 0))
	_disc(b, .047, .075, Color(RED, .25))
	b.frame = Transform3D.IDENTITY
	_disc(b, .056, .06, Civic.GOLD)
	return b.mesh_with(_paint)


func _hand(b: Batch, z: float, reach: float, wide: float, tint: Color) -> void:
	b.box(Vector3(0, reach * .5 - .07, z), Vector3(wide, reach + .14, .008), tint)


# `left` is in seconds, below zero before midnight and never above it.
func show_time(left: float) -> void:
	left = minf(left, 0.0)
	_paint.set_shader_parameter("hands", Vector3(left / 43200.0, left / 3600.0, left / 60.0) * TAU)


func set_power(on: bool) -> void:
	_paint.set_shader_parameter("power", float(on))


# 0: a whole wall. 1: the cracks have run all the way.
func crack(far: float) -> void:
	_paint.set_shader_parameter("cracked", far)


# Thin dark ribbons that wander down the triangle: one from the point to each side, and more that come
# out from under the boards as the blow runs down them. They are drawn whole at load, and the shader
# lets them out. x is measured from the middle of the gable.
func _cracks() -> void:
	var b := Batch.new()
	b.frame = Transform3D(Basis.IDENTITY, Vector3(-55, 0, 55.785 + WALL))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027
	for side: int in [-1, 1]:
		_crack(b, rng, Vector2(0, 13.06), side, -.40, 0.0, .06)
		for heading: float in [-.46, -.66, -1.0]:
			var out := rng.randf_range(.5, 2.0)
			_crack(b, rng, Vector2(side * out, 13.06 - out * .3657), side, heading, out, .05)
	b.bake(self, "Cracks", _paint, 0, false)


func _crack(b: Batch, rng: RandomNumberGenerator, at: Vector2, side: int, heading: float, run: float, wide: float) -> void:
	const FULL := 5.2    # metres: the longest way a crack can run
	while wide > .014 and run < FULL:
		var step := rng.randf_range(.11, .22)
		var turn := heading + rng.randf_range(-.55, .55)
		var next := at + Vector2(side * cos(turn), sin(turn)) * step
		var middle := Vector2(0, GABLE.y)
		if next.distance_to(middle) < R + .10:    # round the clock, never over it
			next = middle + (next - middle).normalized() * (R + rng.randf_range(.10, .16))
		next.y = minf(next.y, 12.99 - absf(next.x) * .3657)    # under the boards
		if next.y < 11.36 or next.x * side < 0.0 or next.is_equal_approx(at):
			return
		var across := (next - at).orthogonal().normalized() * .5
		var thin := wide * rng.randf_range(.86, .96)
		var near := Color(run / FULL, 0, 0, 0)
		var far := Color((run + step) / FULL, 0, 0, 0)
		_ribbon(b, at, next, across * wide, across * thin, near, far)
		if rng.randf() < .26 and wide > .024:
			_crack(b, rng, next, side, heading + rng.randf_range(.5, .9) * (1 if rng.randf() < .5 else -1), run + step, thin * .6)
		at = next
		run += step
		wide = thin


# Batch paints a face in one colour, and here the two ends differ.
func _ribbon(b: Batch, a: Vector2, c: Vector2, wide: Vector2, thin: Vector2, near: Color, far: Color) -> void:
	b.face(Vector3(a.x - wide.x, a.y - wide.y, 0), Vector3(a.x + wide.x, a.y + wide.y, 0),
			Vector3(c.x + thin.x, c.y + thin.y, 0), near, Vector3(c.x - thin.x, c.y - thin.y, 0))
	var last: int = b._colors.size()
	b._colors[last - 2] = far
	b._colors[last - 1] = far
