extends Node3D
## The town square: a paved cross of walks meeting at a circular hub, with the
## sculpted bronze monument to the town founder at its middle. The hall stands
## directly north (-Z) and the courthouse east (+X), so the north walk runs to
## the hall steps and the figure faces south over the open square. Everything
## is batched into two static surfaces; obstacles and the pedestal carry box
## collision, the walks none, and nothing runs after setup.

const Batch := preload("res://town/exteriors/batch.gd")

# The square's block in absolute world metres: X -64.7..-45.3, Z 56..85,
# flat ground at -0.34. The batch frame carries the offset, so every
# measurement below is local to the hub centre at ground level.
const GROUND := -0.34
const CENTER := Vector3(-55.0, GROUND, 70.0)

const IRON := Color("35344b")
const IVORY := Color("ffe6bb")
const GOLD := Color("edac4d")
const WOOD := Color("994c34")
const PATH := Color("deb693")
const BRICK := Color("ad5141")
const PAVER := Color("c8977e")
const STONE := Color("c3cad1")
const STONE_LIGHT := Color("d8dde3")
const STONE_DARK := Color("a8b0b9")
const TABLET := Color("e9ecef")
const BRONZE := Color("8d6130")
const BRONZE_DARK := Color("6f4a24")
const BRONZE_LIT := Color("a5793e")
const PATINA := Color("6d7f52")
const HEDGE := Color("3f7a44")
const HEDGE_LIGHT := Color("55924f")

var _paint := StandardMaterial3D.new()
var _mesh: Batch
var _body: StaticBody3D
var _random := RandomNumberGenerator.new()


func setup(_app: Node) -> void:
	_random.seed = 4651
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.roughness = 0.96
	_body = StaticBody3D.new()
	_body.name = "Square fixtures"
	_body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	_body.collision_mask = 0
	add_child(_body)
	_start()
	_paving()
	_pedestal()
	_figure()
	_bear()
	# The monument is the block's landmark, so it is never range-culled.
	_mesh.bake(self, "Founder monument", _paint, 0)
	_start()
	_greenery()
	_mesh.bake(self, "Square gardens", _paint, 235)
	_mesh = null


func _start() -> void:
	_mesh = Batch.new()
	_mesh.frame = Transform3D(Basis.IDENTITY, CENTER)


func _solid(at: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.transform = _mesh.frame.translated_local(at)
	_body.add_child(collider)


func _block(at: Vector3, size: Vector3, tint: Color) -> void:
	_mesh.box(at, size, tint)
	_solid(at, size)


# Rings run from bottom to top as (radius, height). A zero radius closes
# the surface at a point, so a profile that starts and ends at zero is sealed.
func _lathe(at: Vector3, rings: Array, colors: Array, sides: int = 12) -> void:
	for i in sides:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / sides)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / sides)
		for j in rings.size() - 1:
			var low: Vector2 = rings[j]
			var high: Vector2 = rings[j + 1]
			var p := at + Vector3.UP * low.y
			var q := at + Vector3.UP * high.y
			var tint: Color = colors[j % colors.size()]
			if high.x == 0:
				_mesh.face(p + a * low.x, p + b * low.x, q, tint)
			elif low.x == 0:
				_mesh.face(p, q + b * high.x, q + a * high.x, tint)
			else:
				_mesh.face(p + a * low.x, p + b * low.x, q + b * high.x, tint, q + a * high.x)


# A lathe whose axis runs from a to b, for limbs and anything else that
# does not stand upright. Rings are (radius, distance along the axis).
func _roll(a: Vector3, b: Vector3, rings: Array, colors: Array, sides: int = 8) -> void:
	var saved := _mesh.frame
	var up := (b - a).normalized()
	var side := up.cross(Vector3.BACK if absf(up.z) < 0.99 else Vector3.RIGHT).normalized()
	_mesh.frame = saved * Transform3D(Basis(side, up, side.cross(up)), a)
	_lathe(Vector3.ZERO, rings, colors, sides)
	_mesh.frame = saved


# A sealed tapered cylinder between two joints: an arm, a shin, a barrel.
func _limb(a: Vector3, b: Vector3, r0: float, r1: float, tint: Color, sides: int = 7) -> void:
	var length := a.distance_to(b)
	_roll(a, b, [Vector2(0, 0), Vector2(r0, 0), Vector2(r1, length), Vector2(0, length)],
			[tint], sides)


func _ball(at: Vector3, r: float, tint: Color, sides: int = 8) -> void:
	_lathe(at, [Vector2(0, -r), Vector2(0.78 * r, -0.62 * r), Vector2(r, 0),
			Vector2(0.78 * r, 0.62 * r), Vector2(0, r)], [tint], sides)


func _path(x: float, z: float, w: float, d: float, y: float = 0.016, color: Color = PATH) -> void:
	var p := Vector3(x - w * 0.5, y, z - d * 0.5)
	var a := Vector3.RIGHT * w
	var b := Vector3.BACK * d
	_mesh.face(p, p + b, p + a + b, color, p + a)


func _disc(r: float, y: float, tint: Color, sides: int = 28) -> void:
	_lathe(Vector3(0, y, 0), [Vector2(r, 0), Vector2(0, 0)], [tint], sides)


# The cross walks reach every edge of the block: hall to the north, street to
# the south, courthouse to the east. Each overlapping course sits a few
# millimetres above the one below it, so no two faces share a plane.
func _paving() -> void:
	_path(0, 0.5, 3.0, 29.0, 0.016)
	_path(0, 0, 19.4, 3.0, 0.018)
	for side: int in [-1, 1]:
		_path(side * 1.62, 0.5, 0.14, 29.0, 0.020, BRICK)
		_path(0, side * 1.62, 19.4, 0.14, 0.022, BRICK)
	_disc(6.2, 0.025, IVORY)
	_disc(5.7, 0.028, PATH)
	_disc(3.0, 0.031, BRICK)
	_disc(2.7, 0.034, STONE_LIGHT)
	var saved := _mesh.frame
	for i in 12:
		_mesh.frame = saved * Transform3D(Basis(Vector3.UP, TAU * i / 12.0), Vector3.ZERO)
		_path(0, 4.3, 0.10, 2.6, 0.037, PAVER)
	_mesh.frame = saved


# Pale weathered stone: two steps, a base moulding, the die with its carved
# tablets, a cornice and the top plinth the bronze stands on. Each course
# sinks a little into the one below so nothing is coplanar.
func _pedestal() -> void:
	_mesh.box(Vector3(0, 0.24, 0), Vector3(3.4, 0.52, 3.4), STONE_DARK)
	_mesh.box(Vector3(0, 0.66, 0), Vector3(2.75, 0.36, 2.75), STONE)
	_mesh.box(Vector3(0, 0.86, 0), Vector3(2.18, 0.16, 2.18), STONE_LIGHT)
	_mesh.box(Vector3(0, 1.55, 0), Vector3(2.0, 1.5, 2.0), STONE)
	_mesh.box(Vector3(0, 2.41, 0), Vector3(2.3, 0.26, 2.3), STONE_LIGHT)
	_mesh.box(Vector3(0, 2.58, 0), Vector3(1.75, 0.14, 1.75), STONE)
	# Verdigris streaks run down the die's flanks from the bronze above.
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			_mesh.box(Vector3(sx * 1.006, 2.10, sz * 0.5), Vector3(0.03, 0.34, 0.15), PATINA)
	_mesh.box(Vector3(0, 1.60, 0.975), Vector3(1.74, 1.14, 0.11), TABLET)
	_mesh.lettering("JEBEDIAH", Vector3(0, 1.84, 1.036), 1.40, 0.34, IRON)
	_mesh.lettering("SPRINGFIELD", Vector3(0, 1.44, 1.036), 1.52, 0.30, IRON)
	_mesh.lettering("EST. 1796", Vector3(0, 1.17, 1.036), 0.72, 0.15, IRON)
	# The rear tablet faces the hall and carries the town motto.
	_mesh.box(Vector3(0, 1.60, -0.975), Vector3(1.74, 1.14, 0.11), TABLET)
	var saved := _mesh.frame
	_mesh.frame = saved * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	_mesh.lettering("A NOBLE SPIRIT", Vector3(0, 1.92, 1.036), 1.50, 0.22, IRON)
	_mesh.lettering("EMBIGGENS", Vector3(0, 1.62, 1.036), 1.24, 0.22, IRON)
	_mesh.lettering("THE SMALLEST MAN", Vector3(0, 1.32, 1.036), 1.50, 0.22, IRON)
	_mesh.frame = saved
	_solid(Vector3(0, 0.24, 0), Vector3(3.4, 0.52, 3.4))
	_solid(Vector3(0, 0.66, 0), Vector3(2.75, 0.36, 2.75))
	_solid(Vector3(0, 1.67, 0), Vector3(2.3, 1.74, 2.3))
	# One box stops thrown things at the bronze itself, high over any hand.
	_solid(Vector3(0, 4.35, 0.1), Vector3(1.5, 3.5, 1.7))


# The founder in warm bronze, about three metres of him, facing south down
# the main walk: left boot planted, right boot up on the bear, right arm
# flung high toward the horizon, left hand resting on his long musket. Every
# limb is a sealed lathe, so the silhouette reads clean from any side.
func _figure() -> void:
	var y0 := 2.65   # top of the stone plinth
	# Standing left leg (+X side), toe south.
	_mesh.box(Vector3(0.27, y0 + 0.065, 0.14), Vector3(0.24, 0.13, 0.5), BRONZE_DARK)
	_limb(Vector3(0.26, y0 + 0.10, 0.02), Vector3(0.26, y0 + 0.52, 0.0), 0.16, 0.17, BRONZE_DARK)
	_lathe(Vector3(0.26, y0 + 0.52, 0.0), [Vector2(0, 0), Vector2(0.19, 0),
			Vector2(0.20, 0.15), Vector2(0, 0.15)], [BRONZE_DARK], 8)
	_limb(Vector3(0.26, y0 + 0.62, 0.0), Vector3(0.26, y0 + 1.12, -0.01), 0.145, 0.14, BRONZE_DARK)
	_limb(Vector3(0.26, y0 + 1.12, -0.01), Vector3(0.24, y0 + 1.44, 0.03), 0.15, 0.19, BRONZE_DARK)
	# Right leg raised onto the bear's shoulder.
	_mesh.box(Vector3(-0.30, y0 + 0.61, 0.66), Vector3(0.24, 0.13, 0.44), BRONZE_DARK)
	_limb(Vector3(-0.30, y0 + 0.66, 0.58), Vector3(-0.29, y0 + 1.10, 0.44), 0.145, 0.135, BRONZE_DARK)
	_lathe(Vector3(-0.30, y0 + 0.86, 0.52), [Vector2(0, 0), Vector2(0.18, 0),
			Vector2(0.19, 0.16), Vector2(0, 0.16)], [BRONZE_DARK], 8)
	_limb(Vector3(-0.29, y0 + 1.10, 0.44), Vector3(-0.24, y0 + 1.42, 0.06), 0.15, 0.19, BRONZE_DARK)
	# The buckskin coat: flared skirt, torso, belt and collar.
	_lathe(Vector3(0, y0, 0.02), [Vector2(0, 1.10), Vector2(0.52, 1.10),
			Vector2(0.46, 1.34), Vector2(0.40, 1.56)], [BRONZE_DARK, BRONZE, BRONZE], 10)
	_lathe(Vector3(0, y0, 0.02), [Vector2(0.38, 1.50), Vector2(0.44, 1.84),
			Vector2(0.46, 2.06), Vector2(0.33, 2.30), Vector2(0, 2.42)],
			[BRONZE, BRONZE, BRONZE, BRONZE_DARK], 10)
	_lathe(Vector3(0, y0, 0.02), [Vector2(0.40, 1.50), Vector2(0.45, 1.53),
			Vector2(0.45, 1.65), Vector2(0.40, 1.67)], [BRONZE_DARK], 10)
	_mesh.box(Vector3(0, y0 + 1.585, 0.44), Vector3(0.18, 0.14, 0.05), BRONZE_LIT)
	_lathe(Vector3(0, y0, 0.02), [Vector2(0.16, 2.33), Vector2(0.22, 2.38),
			Vector2(0.20, 2.48), Vector2(0.13, 2.50)], [BRONZE_DARK], 8)
	# Fringe swings round the hem and across the chest.
	for i in 12:
		var hem := TAU * i / 12.0
		_mesh.box(Vector3(sin(hem) * 0.50, y0 + 1.08, cos(hem) * 0.50 + 0.02),
				Vector3(0.07, 0.15, 0.07), BRONZE_DARK)
	for i in 9:
		var arc := -1.1 + 2.2 * i / 8.0
		_mesh.box(Vector3(sin(arc) * 0.47, y0 + 1.98, cos(arc) * 0.47 + 0.02),
				Vector3(0.055, 0.16, 0.055), BRONZE_DARK)
	_mesh.box(Vector3(0, y0 + 1.98, 0.455), Vector3(0.07, 0.72, 0.05), BRONZE_DARK)
	_mesh.box(Vector3(0.15, y0 + 1.80, 0.46), Vector3(0.05, 0.05, 0.04), BRONZE_LIT)
	_mesh.box(Vector3(0.15, y0 + 2.02, 0.465), Vector3(0.05, 0.05, 0.04), BRONZE_LIT)
	# Shoulders, the raised right arm (-X) and its open pointing hand.
	_ball(Vector3(0.44, y0 + 2.24, 0.01), 0.155, BRONZE)
	_ball(Vector3(-0.44, y0 + 2.24, 0.01), 0.155, BRONZE)
	_limb(Vector3(-0.44, y0 + 2.26, 0.02), Vector3(-0.64, y0 + 2.60, 0.16), 0.13, 0.115, BRONZE)
	_limb(Vector3(-0.64, y0 + 2.60, 0.16), Vector3(-0.55, y0 + 3.02, 0.33), 0.11, 0.09, BRONZE)
	_mesh.box(Vector3(-0.56, y0 + 2.42, 0.10), Vector3(0.06, 0.14, 0.06), BRONZE_DARK)
	_mesh.box(Vector3(-0.50, y0 + 2.31, 0.05), Vector3(0.06, 0.14, 0.06), BRONZE_DARK)
	_mesh.box(Vector3(-0.54, y0 + 3.12, 0.37), Vector3(0.13, 0.17, 0.10), BRONZE_LIT)
	_mesh.box(Vector3(-0.53, y0 + 3.27, 0.41), Vector3(0.10, 0.15, 0.08), BRONZE_LIT)
	_mesh.box(Vector3(-0.52, y0 + 3.39, 0.44), Vector3(0.08, 0.11, 0.06), BRONZE_LIT)
	_mesh.box(Vector3(-0.46, y0 + 3.10, 0.42), Vector3(0.06, 0.10, 0.06), BRONZE_LIT)
	# Left arm down to the musket standing at his side.
	_limb(Vector3(0.44, y0 + 2.24, 0.02), Vector3(0.58, y0 + 1.90, 0.08), 0.13, 0.11, BRONZE)
	_limb(Vector3(0.58, y0 + 1.90, 0.08), Vector3(0.47, y0 + 1.78, 0.18), 0.105, 0.085, BRONZE)
	_mesh.box(Vector3(0.455, y0 + 1.76, 0.215), Vector3(0.14, 0.16, 0.14), BRONZE_LIT)
	_mesh.box(Vector3(0.45, y0 + 0.12, 0.29), Vector3(0.13, 0.28, 0.26), BRONZE_DARK)
	_limb(Vector3(0.45, y0 + 0.24, 0.28), Vector3(0.45, y0 + 1.02, 0.26), 0.06, 0.05, BRONZE_DARK)
	_limb(Vector3(0.45, y0 + 1.00, 0.26), Vector3(0.45, y0 + 2.12, 0.26), 0.045, 0.035, BRONZE_DARK)
	_mesh.box(Vector3(0.49, y0 + 1.12, 0.26), Vector3(0.06, 0.16, 0.09), BRONZE_DARK)
	# Neck and head: heavy brow, long nose, square chin, ears and hair.
	_limb(Vector3(0, y0 + 2.34, 0.03), Vector3(0, y0 + 2.62, 0.05), 0.135, 0.12, BRONZE_LIT)
	_lathe(Vector3(0, y0 + 2.56, 0.04), [Vector2(0, 0), Vector2(0.16, 0.05),
			Vector2(0.215, 0.17), Vector2(0.225, 0.33), Vector2(0.165, 0.45), Vector2(0, 0.52)],
			[BRONZE_LIT], 9)
	_mesh.box(Vector3(0, y0 + 2.62, 0.20), Vector3(0.15, 0.13, 0.13), BRONZE_LIT)
	_mesh.box(Vector3(0, y0 + 2.70, 0.245), Vector3(0.12, 0.025, 0.04), BRONZE_DARK)
	_mesh.box(Vector3(0, y0 + 2.82, 0.24), Vector3(0.10, 0.13, 0.15), BRONZE_LIT)
	_mesh.box(Vector3(0, y0 + 2.93, 0.19), Vector3(0.34, 0.07, 0.09), BRONZE)
	for side: int in [-1, 1]:
		_mesh.box(Vector3(side * 0.085, y0 + 2.895, 0.245), Vector3(0.065, 0.045, 0.05), BRONZE_DARK)
		_mesh.box(Vector3(side * 0.225, y0 + 2.80, 0.02), Vector3(0.05, 0.13, 0.09), BRONZE_LIT)
		_mesh.box(Vector3(side * 0.20, y0 + 2.70, -0.02), Vector3(0.09, 0.28, 0.20), BRONZE_DARK)
	_mesh.box(Vector3(0, y0 + 2.76, -0.16), Vector3(0.42, 0.34, 0.14), BRONZE_DARK)
	# The coonskin cap, weathered green on top, its ringed tail down the back.
	_lathe(Vector3(0, y0 + 2.98, 0.02), [Vector2(0, 0), Vector2(0.26, 0),
			Vector2(0.275, 0.10), Vector2(0.21, 0.20), Vector2(0, 0.27)],
			[BRONZE_DARK, BRONZE_DARK, PATINA, PATINA], 9)
	_limb(Vector3(0, y0 + 3.00, -0.20), Vector3(0.07, y0 + 2.80, -0.36), 0.065, 0.06, BRONZE_DARK)
	_limb(Vector3(0.07, y0 + 2.82, -0.345), Vector3(0.11, y0 + 2.58, -0.46), 0.06, 0.052, PATINA)
	_limb(Vector3(0.11, y0 + 2.60, -0.45), Vector3(0.14, y0 + 2.38, -0.52), 0.05, 0.028, BRONZE_DARK)


# The bear lies along the front of the plinth, head west, flattened where
# the founder's boot pins its shoulder. Darker bronze than the man, as the
# lower casting weathers first.
func _bear() -> void:
	var y0 := 2.65
	var rump := Vector3(0.52, y0 + 0.26, 0.62)
	var neck := Vector3(-0.52, y0 + 0.26, 0.58)
	_roll(rump, neck, [Vector2(0, 0), Vector2(0.26, 0.08), Vector2(0.32, 0.40),
			Vector2(0.31, 0.72), Vector2(0.27, 0.90), Vector2(0, 1.04)],
			[BRONZE_DARK, BRONZE_DARK, BRONZE, BRONZE, BRONZE_DARK], 9)
	_ball(Vector3(-0.56, y0 + 0.30, 0.575), 0.21, BRONZE_DARK, 9)
	_limb(Vector3(-0.56, y0 + 0.27, 0.60), Vector3(-0.80, y0 + 0.20, 0.64), 0.115, 0.065, BRONZE_DARK)
	_mesh.box(Vector3(-0.84, y0 + 0.20, 0.65), Vector3(0.07, 0.07, 0.07), BRONZE)
	_mesh.box(Vector3(-0.52, y0 + 0.47, 0.47), Vector3(0.07, 0.09, 0.07), BRONZE_DARK)
	_mesh.box(Vector3(-0.52, y0 + 0.47, 0.69), Vector3(0.07, 0.09, 0.07), BRONZE_DARK)
	# Paws: one forepaw stretched south, one tucked, a hind leg kicked back.
	_limb(Vector3(-0.44, y0 + 0.17, 0.68), Vector3(-0.58, y0 + 0.07, 0.80), 0.085, 0.065, BRONZE_DARK)
	_mesh.box(Vector3(-0.60, y0 + 0.055, 0.80), Vector3(0.13, 0.09, 0.14), BRONZE_DARK)
	_mesh.box(Vector3(-0.56, y0 + 0.07, 0.36), Vector3(0.14, 0.10, 0.15), BRONZE_DARK)
	_limb(Vector3(0.48, y0 + 0.20, 0.72), Vector3(0.68, y0 + 0.08, 0.80), 0.09, 0.07, BRONZE_DARK)
	_mesh.box(Vector3(0.70, y0 + 0.06, 0.81), Vector3(0.13, 0.09, 0.13), BRONZE_DARK)
	_mesh.box(Vector3(0.56, y0 + 0.34, 0.60), Vector3(0.10, 0.08, 0.10), BRONZE_DARK)


# Warm park details round the hub: a clipped hedge ring broken by the four
# walks, lanterns on the plaza, benches looking in at the founder, flower
# beds along the walks and a loose ring of shade trees on the lawns.
func _greenery() -> void:
	for q in 4:
		for k: int in [-1, 1]:
			_hedge(q * PI / 2 + PI / 4 + k * 0.14)
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			_lantern(sx * 3.6, sz * 3.6)
			# Each bench turns to face the monument across the hub.
			_bench(sx * 5.6, sz * 5.6, atan2(-sx, -sz))
			_flowers(sx * 6.9, sz * 2.95, 4.4)
	for side: int in [-1, 1]:
		_flowers(side * 2.95, -10.4, 3.4)
		_tree(side * 7.4, -11.6, _random.randf_range(8.2, 9.4))
		_tree(side * 7.4, 12.9, _random.randf_range(8.2, 9.4))
		_tree(side * 7.4, -6.3, _random.randf_range(6.4, 7.8))
		_tree(side * 7.4, 6.5, _random.randf_range(6.4, 7.8))


# A kerbed planter box of clipped hedge, set tangent to the hub circle.
func _hedge(angle: float) -> void:
	var saved := _mesh.frame
	var at := Vector3(sin(angle) * 3.85, 0, cos(angle) * 3.85)
	_mesh.frame = saved * Transform3D(Basis(Vector3.UP, angle), at)
	_mesh.box(Vector3(0, 0.10, 0), Vector3(1.72, 0.22, 0.64), STONE_DARK)
	_mesh.box(Vector3(0, 0.42, 0), Vector3(1.56, 0.52, 0.5), HEDGE)
	_mesh.box(Vector3(0, 0.66, 0), Vector3(1.44, 0.14, 0.4), HEDGE_LIGHT)
	_solid(Vector3(0, 0.36, 0), Vector3(1.72, 0.74, 0.64))
	_mesh.frame = saved


func _lantern(x: float, z: float) -> void:
	# The base ring sits just over the hub paving, sealed underneath.
	var p := Vector3(x, 0.03, z)
	_lathe(p, [Vector2(0, 0), Vector2(0.23, 0), Vector2(0.19, 0.47), Vector2(0.08, 0.6),
			Vector2(0.064, 2.82), Vector2(0.23, 2.95), Vector2(0.29, 3.43),
			Vector2(0.36, 3.45), Vector2(0, 3.75)],
			[IRON, IRON, GOLD, IRON, IRON, IVORY, GOLD, IRON], 8)
	_solid(p + Vector3.UP * 1.5, Vector3(0.24, 3.1, 0.24))


func _bench(x: float, z: float, yaw: float) -> void:
	var saved := _mesh.frame
	_mesh.frame = saved * Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z))
	for side: int in [-1, 1]:
		_mesh.box(Vector3(side * 0.78, 0.21, 0), Vector3(0.11, 0.46, 0.46), IRON)
		_mesh.box(Vector3(side * 0.78, 0.65, -0.24), Vector3(0.08, 0.64, 0.08), IRON)
	for i in 3:
		_mesh.box(Vector3(0, 0.46, (i - 1) * 0.17), Vector3(2, 0.07, 0.16), WOOD)
		_mesh.box(Vector3(0, 0.68 + 0.135 * i, -0.18), Vector3(2, 0.115, 0.057), WOOD)
	_solid(Vector3(0, 0.245, 0), Vector3(2, 0.49, 0.52))
	_solid(Vector3(0, 0.755, -0.21), Vector3(2, 0.53, 0.12))
	_mesh.frame = saved


func _flowers(x: float, z: float, width: float) -> void:
	var base := Vector3(x, 0, z)
	_mesh.box(base + Vector3.UP * 0.17, Vector3(width, 0.42, 1.25), BRICK)
	_solid(base + Vector3.UP * 0.17, Vector3(width, 0.42, 1.25))
	_mesh.box(base + Vector3.UP * 0.40, Vector3(width + 0.08, 0.08, 1.33), IVORY)
	_mesh.box(base + Vector3.UP * 0.50, Vector3(width - 0.2, 0.19, 1.08), Color("438443"))
	for i in floori(width * 3):
		var p := base + Vector3(_random.randf_range(-0.45, 0.45) * width,
				_random.randf_range(0.6, 0.71), _random.randf_range(-0.4, 0.4))
		_mesh.box(p, Vector3(0.2, 0.17, 0.2), [IVORY, Color("e95274"), GOLD][i % 3])


func _tree(x: float, z: float, height: float) -> void:
	var root := Vector3(x, 0, z)
	var green := Color("34784d").lerp(Color("8db744"), _random.randf() * 0.79)
	var trunk := height * 0.46
	_block(root + Vector3.UP * (trunk * 0.5 - 0.02), Vector3(0.45, trunk + 0.04, 0.45), WOOD)
	for i in 3:
		var offset := Vector3((i - 1) * 0.139, 0, 0.066 if i == 1 else -0.03)
		var scale := height * (1.0 if i == 1 else 0.81)
		_lathe(root + offset * height, [Vector2(0, scale * 0.47),
				Vector2(0.216, 0.56) * scale, Vector2(0.237, 0.76) * scale,
				Vector2(0.154, 0.93) * scale, Vector2(0, scale)],
				[green.darkened(0.28), green, green.lightened(0.08), green.lightened(0.2)], 7)
