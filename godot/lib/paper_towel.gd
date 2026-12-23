# A kitchen sheet folded back on itself. The centre gathers in the hand and the
# loose corners droop under their own weight. Only the folds are drawn in detail.
class_name PaperTowel
extends Carried

const SIZE := Vector3(0.18, 0.048, 0.14)
const PAPER := preload("res://shaders/paper_towel.gdshader")
static var _mesh: ArrayMesh
static var _sheets: Array[PaperTowel] = []
var _paint: ShaderMaterial
var soaked := 0.0
var _stain := Color.WHITE


func _enter_tree() -> void:
	super()
	_sheets.append(self)


func _exit_tree() -> void:
	_sheets.erase(self)
	super()


# A drop can pass right through a fold in one step. Test that short
# segment against the actual tilted folds, nearest first if they overlap.
# The kitchen roll keeps at most eight sheets, usually none.
static func under_drop(start: Vector3, end: Vector3) -> PaperTowel:
	var top: PaperTowel
	var height := -INF
	for paper in _sheets:
		var delta := paper.body.global_position - start
		if absf(delta.x) > .12 or absf(delta.z) > .12 or not paper.body.is_visible_in_tree():
			continue
		var pose := paper.body.global_transform
		var local := pose.affine_inverse()
		var hit: Variant = paper.box.intersects_segment(local * start, local * end)
		if hit is Vector3:
			var point: Vector3 = pose * hit
			if point.y > height:
				height = point.y
				top = paper
	return top


static func make_folded(parent: Node3D, at: Transform3D) -> PaperTowel:
	var towel := PaperTowel.new()
	towel.box = AABB(-SIZE * 0.5, SIZE)
	towel.kind = Matter.of({"material": "paper"})
	var loose := RigidBody3D.new()
	loose.name = "Paper towel"
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = SIZE
	loose.add_child(shape)
	var paper := MeshInstance3D.new()
	paper.mesh = folded_mesh()
	towel._paint = ShaderMaterial.new()
	towel._paint.shader = PAPER
	paper.material_override = towel._paint
	loose.add_child(paper)
	Matter.apply(loose, towel.box, {"material": "paper"})
	# Carried recognises a wiper by name, including the second and later tears.
	parent.add_child(loose, true)
	loose.global_transform = at
	loose.add_child(towel)
	towel.taken.connect(towel._gather.bind(true))
	towel.released.connect(towel._gather.bind(false))
	return towel


func _gather(_hand: XRController3D, held: bool) -> void:
	_paint.set_shader_parameter("grip", 1.0 if held else 0.0)


# The stain saturates, but the towel keeps working.
func absorb(litres: float, tint: Color) -> void:
	if litres <= 0.0:
		return
	soaked += litres
	_stain = _stain.lerp(tint, litres / soaked)
	_paint.set_shader_parameter("stain", _stain)
	_paint.set_shader_parameter("wet", minf(1.0, sqrt(soaked * 3.0)))


# A single continuous sheet, from the torn edge over the knuckles of the
# fold and back underneath. Reuse the same vertices for every towel.
static func folded_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var ACROSS := 44 if Settings.pc_detail else 16
	var ROWS := 36 if Settings.pc_detail else 24
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in ROWS + 1:
		var v := float(row) / ROWS
		var z := 1.0 - absf(2.0 * v - 1.0) * 2.0
		var layer := clampf((0.5 - v) * 14.0, -1.0, 1.0)
		for col in ACROSS + 1:
			var u := float(col) / ACROSS
			var x := 2.0 * u - 1.0
			var ridge := sin(x * 9.0 + z * 1.6) + 0.5 * cos(16.0 * x - z * 3.1)
			var gather := maxf(0.0, 1.0 - x * x - z * z)
			var edge := sin(x * 6.0 + v * 5.0) + 0.3 * cos(23.0 * x)
			var px := x * (0.094 - 0.018 * gather + 0.009 * sin(9.0 * v + x)) + 0.009 * z * layer
			var pz := 0.071 * z + (0.009 * edge + 0.012 * x) * (1.0 - gather) + 0.005 * layer
			var py := 0.009 * layer + 0.009 * ridge + 0.005 * sin(5.0 * z + x)
			py += 0.014 * gather + 0.012 * maxf(0.0, -x * z)
			surface.set_uv(Vector2(u, v))
			surface.add_vertex(Vector3(px, py, pz))
			if col and row:
				var i := row * (ACROSS + 1) + col
				var prev := i - ACROSS - 1
				for index in [prev - 1, prev, i, prev - 1, i, i - 1]:
					surface.add_index(index)
	surface.generate_normals()
	_mesh = surface.commit()
	return _mesh
