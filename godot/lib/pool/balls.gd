extends Node3D

const Table := preload("res://lib/pool/table.gd")
const BALL := preload("res://shaders/pool_ball.gdshader")
const PALETTE := ["#efb326", "#284ecc", "#da3726", "#773baf", "#ef6a15", "#087c53", "#8f1930", "#1b1725"]
const HIDDEN := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -0.2, 0))
var table: Table
var balls: MultiMesh
var shadows: MultiMesh
var angles: Array[Basis] = []
var falls := PackedFloat32Array()
var holes := PackedInt32Array()
var falling := 0
var picked := -1


class Numbers extends Control:
	func _draw() -> void:
		for i in range(1, 16):
			var at := Vector2(i % 4, i / 4) * 128
			draw_string(ThemeDB.fallback_font, at + Vector2(0, 90), str(i), HORIZONTAL_ALIGNMENT_CENTER,
					128, 77 if i < 10 else 68, Color.BLACK)
			if i == 6 or i == 9:
				draw_line(at + Vector2(47, 99), at + Vector2(81, 99), Color.BLACK, 5)


func _copies(shape: Mesh, material: Material) -> MultiMesh:
	var node := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = shape
	mm.instance_count = 16
	node.multimesh = mm
	node.material_override = material
	mm.custom_aabb = AABB(Vector3(-1.3, -0.3, -0.7), Vector3(2.6, 0.53, 1.4))
	add_child(node)
	return mm


func build(surface: Table) -> void:
	table = surface
	var atlas := SubViewport.new()
	atlas.size = Vector2i(512, 512)
	atlas.transparent_bg = true
	atlas.disable_3d = true
	atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(atlas)
	atlas.add_child(Numbers.new())
	var colours := PackedVector3Array()
	for hex: String in PALETTE:
		var c := Color(hex)
		colours.append(Vector3(c.r, c.g, c.b))
	var material := ShaderMaterial.new()
	material.shader = BALL
	material.set_shader_parameter("spots", atlas.get_texture())
	material.set_shader_parameter("swatches", colours)
	var ball := SphereMesh.new()
	ball.radius = Table.R
	ball.height = Table.D
	ball.radial_segments = 28
	ball.rings = 15
	balls = _copies(ball, material)
	var shade := StandardMaterial3D.new()
	shade.albedo_color = Color("#114d40")
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Flat ellipses under the balls.
	var circle := CylinderMesh.new()
	circle.top_radius = Table.R * 0.92
	circle.bottom_radius = circle.top_radius
	circle.height = 0.0005
	circle.rings = 0
	circle.radial_segments = 18
	shadows = _copies(circle, shade)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/poolroom.gd").balls(self, atlas, PALETTE)
	holes.resize(16)
	falls.resize(16)
	for i in 16:
		angles.append(Basis.IDENTITY)
	table.sunk.connect(_sink)


func _sink(ball: int, pocket: int) -> void:
	falls[ball] = 0.19
	holes[ball] = pocket
	falling += 1


func reset() -> void:
	falls.fill(0)
	falling = 0
	picked = -1
	for i in 16:
		angles[i] = Basis(Vector3.UP, -PI / 2)
	draw_balls(0)


func draw_balls(dt: float) -> void:
	for i in 16:
		if not table.live[i] and falls[i] <= 0:
			if dt == 0:
				balls.set_instance_transform(i, HIDDEN)
				shadows.set_instance_transform(i, HIDDEN)
			continue
		if dt > 0 and not falls[i] and table.vel[i] == Vector2.ZERO and table.roll[i] == Vector2.ZERO:
			continue
		var p := Vector3(table.pos[i].x, Table.R, table.pos[i].y)
		if falls[i] > 0:
			falls[i] = maxf(0, falls[i] - dt)
			var target: Vector2 = Table.POCKETS[holes[i]]
			var f := 1.0 - falls[i] / 0.19
			p = p.lerp(Vector3(target.x, Table.R, target.y), minf(f * 2.0, 1.0))
			p.y -= f * f * 0.14
			if falls[i] == 0:
				falling -= 1
				balls.set_instance_transform(i, HIDDEN)
				continue
		elif dt > 0:
			var rim := table.roll[i]
			var spin := Vector3(rim.y, -table.side[i], -rim.x)
			if spin.length_squared() > 0.000001:
				angles[i] = (Basis(spin.normalized(), spin.length() * dt / Table.R) * angles[i]).orthonormalized()
		shadows.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p.x, 0.001, p.z)) if table.live[i] else HIDDEN)
		if picked == i:
			p.y += 0.045
		balls.set_instance_transform(i, Transform3D(angles[i], p))
