# Fixed parts of the lamp and the rails share a single coloured mesh.
extends Node3D

signal pressed(key: String)

const Table := preload("res://lib/pool/table.gd")
const Scoreboard := preload("res://lib/pool/scoreboard.gd")
const INK := Color("#291824")
const WOOD := Color("#8e3d38")
const BRASS := Color("#efb04a")
const IVORY := Color("#fff2c5")
const GREEN := Color("#218572")
const CALLED := Color("#6effb9")
const KEYS := ["GAME", "RACK", "SKILL", "GUIDE", "SPIN", "RETRY"]
var board := Scoreboard.new()
var buttons := {}
var rings: Array[MeshInstance3D] = []
var _batch := SurfaceTool.new()
var _materials := {}


func build() -> void:
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bed()
	_lamp()
	_controls()
	var mesh := MeshInstance3D.new()
	mesh.name = "Walnut and cloth"
	mesh.set_meta("no_ink", true)
	mesh.mesh = _batch.commit()
	mesh.material_override = paint(Color.WHITE)
	mesh.material_override.vertex_color_use_as_albedo = true
	add_child(mesh)
	_batch.clear()
	if Settings.pc_detail:
		load("res://lib/pc_shapes/poolroom.gd").table(self, mesh)


func paint(colour: Color) -> StandardMaterial3D:
	if not _materials.has(colour):
		var mat := StandardMaterial3D.new()
		if not Settings.pc_detail or colour == CALLED:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = colour
		_materials[colour] = mat
	return _materials[colour]


func _add(shape: PrimitiveMesh, at: Vector3, colour: Color, basis := Basis.IDENTITY) -> void:
	var data := shape.get_mesh_arrays()
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var index: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	for k in index:
		var n := basis * normals[k]
		_batch.set_color(colour.darkened(clampf(0.16 - n.y * 0.16 + 0.05 * n.z, 0, 0.34)))
		_batch.add_vertex(at + basis * points[k])


func block(at: Vector3, size: Vector3, colour: Color, yaw := 0.0) -> void:
	var box := BoxMesh.new()
	box.size = size
	_add(box, at, colour, Basis(Vector3.UP, yaw))


func disc(at: Vector3, radius: float, height: float, colour: Color) -> void:
	var tube := CylinderMesh.new()
	tube.radial_segments = 28
	tube.rings = 0
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = height
	_add(tube, at, colour)


func _bed() -> void:
	block(Vector3(0, -0.0075, 0), Vector3(2.28, 0.015, 1.16), GREEN)
	for side: float in [-1.0, 1.0]:
		# Dark beds, maple caps and the green rubber nose.
		block(Vector3(side * 1.171, 0.018, 0), Vector3(0.050, 0.067, 1.044), INK)
		block(Vector3(side * 1.22, 0.018, 0), Vector3(0.048, 0.067, 1.308), INK)
		block(Vector3(side * 1.193, 0.052, 0), Vector3(0.084, 0.006, 1.04), WOOD)
		block(Vector3(side * 1.135, 0.018, 0), Vector3(0.030, 0.036, 2*(Table.Z - Table.CORNER)), Color("#125947"))
		block(Vector3(0, 0.018, side * 0.641), Vector3(2.392, 0.067, 0.026), INK)
		for end: float in [-1.0, 1.0]:
			block(Vector3(end * 0.558, 0.018, side * 0.605), Vector3(0.991, 0.067, 0.083), INK)
			block(Vector3(end * 0.558, 0.052, side * 0.607), Vector3(0.978, 0.006, 0.075), WOOD)
			block(Vector3(end * 0.55, 0.018, side * 0.575), Vector3(Table.X-Table.CORNER-Table.SIDE, 0.036, 0.03), Color("#125947"))
			block(Vector3(end * 1.064, 0.018, side * 0.599), Vector3(0.035, 0.066, 0.068), INK, -end * side * 0.43)
			block(Vector3(end * 1.176, 0.018, side * 0.503), Vector3(0.065, 0.066, 0.035), INK, -end * side * 0.43)
			block(Vector3(end * 1.092, -0.004, side * 0.582), Vector3(0.165, 0.009, 0.10), INK)
			for a: float in [Table.SIDE, Table.X - Table.CORNER]:
				disc(Vector3(a * end, 0.018, (Table.Z + Table.JAW) * side), Table.JAW, 0.036, Color("#165d48"))
			disc(Vector3((Table.X + Table.JAW) * end, 0.018, (Table.Z - Table.CORNER) * side), Table.JAW, 0.036, Color("#165d48"))
			for n in range(1, 4):
				block(Vector3(end * 0.28 * n, 0.056, side * 0.607), Vector3(0.017, 0.002, 0.017), IVORY, PI / 4)
		block(Vector3(0, -0.087, side * 0.618), Vector3(2.34, 0.012, 0.006), BRASS)
		block(Vector3(side * 1.197, -0.188, 0), Vector3(0.009, 0.111, 0.49), INK)
		block(Vector3(side * 1.203, -0.235, 0), Vector3(0.025, 0.016, 0.493), BRASS)
		disc(Vector3(side * 0.56, 0.0003, 0), 0.012, 0.0006, Color("#b6d3a0"))
	for p: Vector2 in Table.POCKETS:
		var at := Vector3(p.x, 0, p.y)
		disc(at, 0.066, 0.004, Color("#080813"))
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.rings = 28
		torus.ring_segments = 6
		torus.inner_radius = 0.058
		torus.outer_radius = 0.071
		ring.mesh = torus
		ring.position = at + Vector3.UP * 0.009
		ring.set_meta("no_ink", true)
		ring.material_override = paint(INK)
		add_child(ring)
		rings.append(ring)
	_rail_collisions()


func _rail_collisions() -> void:
	# The built bed stops the body. Fingers also meet the raised rails.
	var body := StaticBody3D.new()
	body.collision_layer = Layers.HAND_WORLD
	body.collision_mask = 0
	add_child(body)
	for s: int in [-1, 1]:
		_rail(body, Vector3(s * 1.18, 0.027, 0), Vector3(0.12, 0.054, 1.01))
		for end: int in [-1, 1]:
			_rail(body, Vector3(end * 0.55, 0.027, s * 0.605), Vector3(0.96, 0.054, 0.09))


func _rail(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position = at
	body.add_child(collider)


func calls(enabled: bool, called: int) -> void:
	for i in 6:
		rings[i].material_override = paint(CALLED if i == called else (BRASS if enabled else INK))
		Stuff.again_whole(rings[i], false)


func _lamp() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 352)
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	viewport.add_child(board)
	var display := StandardMaterial3D.new()
	display.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	display.albedo_texture = viewport.get_texture()
	var y := 1.519
	block(Vector3(0, y, 0), Vector3(1.738, 0.482, 0.94), INK)
	block(Vector3(0, y - 0.255, 0), Vector3(1.81, 0.035, 0.996), Color("#99344a"))
	block(Vector3(0, y - 0.278, 0), Vector3(1.726, 0.014, 0.898), IVORY)
	block(Vector3(0, y + 0.254, 0), Vector3(1.78, 0.033, 0.976), BRASS)
	for s: float in [-1.0, 1.0]:
		disc(Vector3(0.584 * s, 1.936, 0), 0.016, 0.318, INK)
		block(Vector3(0.852 * s, y, 0), Vector3(0.024, 0.482, 0.951), BRASS)
		for end in [true, false]:
			var quad := MeshInstance3D.new()
			var face := QuadMesh.new()
			face.size = Vector2(0.915, 0.385) if end else Vector2(1.65, 0.451)
			quad.mesh = face
			quad.position = Vector3(s * 0.870, y, 0) if end else Vector3(0, y, s * 0.472)
			quad.rotation.y = s * PI / 2 if end else (PI if s < 0 else 0.0)
			quad.set_meta("no_ink", true)
			quad.material_override = display
			add_child(quad)


func _controls() -> void:
	for sign_x: int in [-1, 1]:
		for i in KEYS.size():
			var key: String = KEYS[i]
			var cap := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.070, 0.016, 0.117)
			cap.mesh = box
			cap.set_meta("no_ink", true)
			cap.name = key + (" west" if sign_x < 0 else " east")
			cap.position = Vector3(1.192 * sign_x, 0.063, (2.5-i) * 0.142 * sign_x)
			cap.material_override = paint(Color("#8d2c3d") if i == 1 else Color("#182531"))
			add_child(cap)
			var label := Label3D.new()
			label.text = key
			label.font_size = 48
			label.outline_size = 0
			label.pixel_size = 0.00061
			label.modulate = IVORY if i != 1 else GOLD_TEXT
			label.position.y = 0.0087
			label.basis = Basis(Vector3.UP, sign_x * PI / 2) * Basis(Vector3.RIGHT, -PI / 2)
			cap.add_child(label)
			var button := PushButton.new()
			cap.add_child(button)
			button.build(Vector3.DOWN, 0.008)
			button.pressed.connect(_button.bind(key))
			buttons[cap.name] = button


const GOLD_TEXT := Color("#ffdd72")


func _button(_hand: XRController3D, key: String) -> void:
	pressed.emit(key)
