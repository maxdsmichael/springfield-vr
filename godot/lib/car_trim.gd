# Original cabin trim. Each door liner and the fixed cabin use one vertex-coloured surface.
# Geometry is built at load time so the seats, dials and armrests never need a per-frame update.
extends RefCounted

var surface := SurfaceTool.new()
var paint := StandardMaterial3D.new()

func _init() -> void:
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.94
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for point: Vector3 in [a, b, c, a, c, d]:
		surface.set_color(colour)
		surface.set_normal(normal)
		surface.add_vertex(point)

# Four octagonal rings give the vinyl a bevel at its top and bottom and soften the corners in plan.
func cushion(at: Vector3, size: Vector3, colour: Color, tilt := 0.0) -> void:
	var half := size * 0.5
	var bevel := minf(minf(size.x, size.z) * 0.16, size.y * 0.16)
	var rings: Array[PackedVector3Array] = []
	for layer in 4:
		var end := layer == 0 or layer == 3
		var x := half.x - (bevel if end else 0.0)
		var z := half.z - (bevel if end else 0.0)
		var y := [-half.y, -half.y + bevel, half.y - bevel, half.y][layer] as float
		var cut := minf(x, z) * 0.23
		var ring := PackedVector3Array()
		for corner: Vector2 in [Vector2(-x + cut, -z), Vector2(x - cut, -z), Vector2(x, -z + cut), Vector2(x, z - cut), Vector2(x - cut, z), Vector2(-x + cut, z), Vector2(-x, z - cut), Vector2(-x, -z + cut)]:
			ring.append(at + Vector3(corner.x, y, corner.y).rotated(Vector3.RIGHT, tilt))
		rings.append(ring)
	for i in 8:
		var j := (i + 1) % 8
		for layer in 3:
			_face(rings[layer][i], rings[layer][j], rings[layer + 1][j], rings[layer + 1][i], colour)
	# Triangulate each flat cap from its first corner.
	for i in range(1, 7):
		for layer in [0, 3]:
			var ring := rings[layer]
			var ids := [0, i, i + 1] if layer == 3 else [0, i + 1, i]
			var normal := Vector3.UP.rotated(Vector3.RIGHT, tilt) * (1.0 if layer == 3 else -1.0)
			for index: int in ids:
				surface.set_color(colour)
				surface.set_normal(normal)
				surface.add_vertex(ring[index])

func finish(parent: Node3D, title: String) -> MeshInstance3D:
	surface.index()
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = surface.commit()
	part.material_override = paint
	parent.add_child(part)
	return part

func cabin(prop: Node3D) -> MeshInstance3D:
	var carpet := Color("#493841")
	var vinyl := Color("#975D63")
	var piping := Color("#B97A7B")
	var charcoal := Color("#38313C")
	# Kick panels and the broad dashboard join the cabin to the sill and the base of the windscreen.
	cushion(Vector3(0, 0.83, -0.70), Vector3(1.59, 0.13, 0.33), Color("#4A3642"))
	for side in [-1, 1]:
		cushion(Vector3(side * 0.825, 0.40, 0.19), Vector3(0.13, 0.13, 1.95), Color("#654851"))
		cushion(Vector3(side * 0.785, 0.59, -0.73), Vector3(0.09, 0.41, 0.22), carpet)
	cushion(Vector3(0, 0.34, 0.32), Vector3(1.70, 0.065, 2.92), carpet)
	cushion(Vector3(0, 0.52, 1.62), Vector3(1.57, 0.10, 0.85), carpet)
	for row in 2:
		var z := 0.08 + row * 0.88
		for side in [-1, 1]:
			var x: float = side * 0.41
			cushion(Vector3(x, 0.49, z), Vector3(0.72, 0.18, 0.58), vinyl)
			cushion(Vector3(x, 0.72, z + 0.26), Vector3(0.69, 0.48, 0.145), vinyl, 0.14)
			cushion(Vector3(x, 1.015, z + 0.30), Vector3(0.33, 0.15, 0.14), piping, 0.14)
			for seam in [-1, 0, 1]:
				cushion(Vector3(x + seam * 0.12, 0.584, z), Vector3(0.012, 0.008, 0.42), piping)
				cushion(Vector3(x + seam * 0.12, 0.73, z + 0.182), Vector3(0.012, 0.32, 0.008), piping, 0.14)
	cushion(Vector3(0, 0.45, -0.14), Vector3(0.18, 0.15, 0.80), charcoal)
	cushion(Vector3(0, 0.58, -0.23), Vector3(0.035, 0.20, 0.035), Color("#A19AA0"), -0.18)
	cushion(Vector3(0, 0.68, -0.25), Vector3(0.08, 0.055, 0.055), charcoal)
	# The speedometer strip and its pale markings face the driver, just over the wheel.
	cushion(Vector3(-0.40, 0.89, -0.61), Vector3(0.48, 0.135, 0.10), charcoal)
	for i in 11:
		cushion(Vector3(-0.60 + i * 0.039, 0.902, -0.553), Vector3(0.006, 0.024 if i % 2 == 0 else 0.013, 0.003), Color("#F2DFB4"))
	cushion(Vector3(-0.55, 0.885, -0.55), Vector3(0.007, 0.043, 0.008), Color("#D57A52"))
	for x in [-0.06, 0.19]:
		cushion(Vector3(x, 0.825, -0.54), Vector3(0.21, 0.085, 0.035), charcoal)
		for i in 4:
			cushion(Vector3(x, 0.802 + i * 0.015, -0.518), Vector3(0.16, 0.005, 0.006), Color("#877780"))
	return finish(prop, "wagon cabin trim")

func liner(prop: MeshInstance3D, panel: MeshInstance3D, side: float, rear: bool) -> MeshInstance3D:
	var z := 0.66 if rear else -0.30
	var width := 0.71 if rear else 0.90
	cushion(Vector3(side * 0.85, 0.62, z), Vector3(0.045, 0.39, width), Color("#794F5B"))
	cushion(Vector3(side * 0.806, 0.66, z), Vector3(0.09, 0.064, width * 0.58), Color("#A77679"))
	cushion(Vector3(side * 0.817, 0.755, z - width * 0.22), Vector3(0.035, 0.03, 0.13), Color("#CBC0B5"))
	if not rear:
		# A short stalk and a dark rubber gasket set the glass back inside the wing mirror.
		cushion(Vector3(side * 0.88, 0.875, -0.68), Vector3(0.15, 0.045, 0.075), Color("#493F47"))
		cushion(Vector3(side * 0.975, 0.90, -0.68), Vector3(0.16, 0.099, 0.12), Color("#624754"))
		cushion(Vector3(side * 0.975, 0.90, -0.618), Vector3(0.139, 0.076, 0.009), Color("#A3B8C2"))
	var trim := finish(prop, "wagon inner door trim")
	trim.reparent(panel, true)
	return trim
