# Behaviour "sandbox": the sand as one dug-over surface, with a heap, the hole it
# came out of, a corner kicked over the frame and the castles turned out of the pail. The prop is only the flat bed
# under it. Nothing here runs once the yard is built.
extends Node3D

const STEP := 0.045
const BED := 0.05     # how far over the lawn the bed's underside is, as in the spec
const LEVEL := 0.15   # where a bucket or a spade lies flat, as in the spec
const SPILL := 0.16   # how far over the frame the kicked corner reaches
const DRY := Color("ecd08a")
const DAMP := Color("b98f50")
# The middle in room metres from the bed's south-west corner, half its width, its height.
const LUMPS := [
	Vector4(1.10, 1.08, 0.36, 0.21), Vector4(0.80, 1.28, 0.26, 0.09), Vector4(1.24, 0.70, 0.22, 0.06),
	Vector4(0.42, 0.64, 0.20, -0.085), Vector4(0.20, 0.92, 0.16, 0.05), Vector4(0.16, 0.44, 0.15, 0.045),
	Vector4(1.50, 0.03, 0.19, 0.15),
	Vector4(0.64, 0.30, 0.19, 0.035), Vector4(0.89, 0.21, 0.19, 0.03), Vector4(1.10, 0.36, 0.17, 0.025),
]
const AROUND := 48    # corners round a castle, a multiple of its battlements

var _size: Vector2
var _built := 0       # corners the castles have used so far


func setup(the_prop: Node3D, _main: Node) -> void:
	var bed := the_prop as MeshInstance3D
	var box := bed.global_transform * bed.mesh.get_aabb()
	_size = Vector2(box.size.x, box.size.z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := ceili((_size.x + SPILL) / STEP)
	var deep := ceili((_size.y + SPILL) / STEP)
	for j in deep + 1:
		for i in wide + 1:
			# The extra rows lie over the frame's south-east corner.
			var p := Vector2(minf(i * STEP, _size.x + SPILL), minf(j * STEP, _size.y + SPILL) - SPILL)
			var h := _height(p)
			st.set_color(DRY.lerp(DAMP, smoothstep(LEVEL - 0.015, LEVEL - 0.075, h)))
			st.add_vertex(Vector3(p.x, h, -p.y))
	for j in deep:
		for i in wide:
			var a := j * (wide + 1) + i
			for k in [a, a + wide + 1, a + 1, a + 1, a + wide + 1, a + wide + 2]:
				st.add_index(k)
	var floor := func(p: Vector2) -> float: return _height(p)
	_castle(st, Vector2(0.64, 0.30), 0.082, 0.140, floor)
	var stage := _height(Vector2(0.64, 0.30)) + 0.140 - 0.022
	_castle(st, Vector2(0.64, 0.30), 0.046, 0.085, func(_p: Vector2) -> float: return stage)
	_castle(st, Vector2(0.89, 0.21), 0.080, 0.132, floor, 0.9)
	_castle(st, Vector2(1.10, 0.36), 0.074, 0.105, floor)
	st.generate_normals()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 1.0
	paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	st.set_material(paint)
	var sand := MeshInstance3D.new()
	sand.name = "Dug sand"
	sand.mesh = st.commit()
	sand.set_meta("no_ink", true)   # it runs out into the frame, with no edge to draw
	add_child(sand)
	sand.global_position = Vector3(box.position.x, box.position.y - BED, box.end.z)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.HAND_WORLD
	body.collision_mask = 0
	body.set_meta("surface", "grass")
	var shape := CollisionShape3D.new()
	shape.shape = sand.mesh.create_trimesh_shape()
	body.add_child(shape)
	sand.add_child(body)


# One bucket of damp sand turned out: battlements from the notches in the mould, a
# slumped foot that runs into the sand round it and, with `broken` over 0, a side
# that has slid down. It narrows upward because a pail narrows downward.
func _castle(st: SurfaceTool, at: Vector2, wide: float, tall: float, ground: Callable, broken := 0.0) -> void:
	var first := (ceili((_size.x + SPILL) / STEP) + 1) * (ceili((_size.y + SPILL) / STEP) + 1) + _built
	var size := wide / 0.08   # the little one on top is a smaller mould
	var base: float = ground.call(at)
	var rows := 0
	for i in AROUND:
		var a := TAU * i / AROUND
		var way := Vector2(cos(a), sin(a))
		var tooth := 0.024 * size * clampf(0.5 + 2.2 * cos(6.0 * a), 0.0, 1.0)
		var gone := broken * pow(maxf(0.5 + 0.5 * cos(a + 1.3), 0.0), 5.0)
		var h := tall * (1.0 - 0.62 * gone)
		var top := wide * 0.76 + 0.012 * gone
		var rim := h - 0.024 * size + tooth * (1.0 - gone)
		var foot := wide + (0.040 + 0.055 * gone) * size * (1.0 + 0.25 * sin(3.0 * a + at.x * 40.0))
		var low: float = ground.call(at + way * foot)
		# Out from the foot, up the side with the pail's one ridge in it, and in over the top.
		var line: Array[Vector2] = [
			Vector2(foot, low - 0.004), Vector2(lerpf(wide, foot, 0.42), lerpf(base, low, 0.4) + 0.010 * size),
			Vector2(wide + 0.003, base + h * 0.16), Vector2(lerpf(wide, top, 0.50), base + h * 0.50),
			Vector2(lerpf(wide, top, 0.50) - 0.004 * size, base + h * 0.54), Vector2(top + 0.002, base + h - 0.030 * size),
			Vector2(top, base + rim - 0.004 * size), Vector2(top - 0.006 * size, base + rim),
			Vector2(top - 0.020 * size, base + rim), Vector2(top - 0.025 * size, base + minf(rim, h - 0.026 * size)),
			Vector2(0.0, base + tall * (1.0 - 0.18 * broken) - 0.021 * size),
		]
		rows = line.size()
		for k in rows:
			var p: Vector2 = at + way * line[k].x
			st.set_color(DRY.lerp(DAMP, [0.0, 0.12, 0.30, 0.34, 0.48, 0.34, 0.24, 0.16, 0.20, 0.46, 0.34][k]))
			st.add_vertex(Vector3(p.x, line[k].y, -p.y))
	for i in AROUND:
		for k in rows - 1:
			var here := first + i * rows + k
			var next := first + (i + 1) % AROUND * rows + k
			for corner in [here, here + 1, next, next, here + 1, next + 1]:
				st.add_index(corner)
	_built += AROUND * rows


func _height(p: Vector2) -> float:
	# Small lumps everywhere, from hands and knees.
	var h := LEVEL + 0.008 * sin(p.x * 17.0 + 2.0 * sin(p.y * 9.0)) * sin(p.y * 14.0 + p.x * 5.0)
	for lump: Vector4 in LUMPS:
		var away := Vector2(p.x - lump.x, p.y - lump.y).length() / lump.z
		h += lump.w * exp(-1.6 * away * away) * (1.0 + 0.10 * sin(5.0 * atan2(p.y - lump.y, p.x - lump.x) + lump.x * 9.0))
	# Past the frame only the kicked corner shows. The rest dips out of sight inside the wood.
	var past := maxf(p.x - _size.x, -p.y)
	if past > 0.0:
		h -= 0.05 * smoothstep(0.0, 0.03, past) + 8.0 * maxf(past - 0.095, 0.0)
	return h
