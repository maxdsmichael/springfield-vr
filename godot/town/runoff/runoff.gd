# The grid owns the water balance. These batches only show its flow.
extends Node3D

const FLOW := preload("channel.gdshader")
const CELL := 32.0
const RANGE := 35.0
const STEP := 0.25
const UP := Vector3.UP
const IRON := Color("59616c")
const EDGE := Color("939ca1")
const INK := Color("212433")
const BED := Color("726f79")

var _grid: Node
var _head: Node3D
var _cells := {}
var _water := Node3D.new()
var _flow := ShaderMaterial.new()
var _rates: Image
var _texture: ImageTexture
var _last := PackedFloat32Array()
var _clock := 0.0
var _rain := 0.0
var _tail := 0.0


class Batch:
	var solid := ImmediateMesh.new()
	var water := ImmediateMesh.new()

	func _init() -> void:
		solid.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		water.surface_begin(Mesh.PRIMITIVE_TRIANGLES)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
		solid.surface_set_color(tint)
		solid.surface_set_normal((c - a).cross(b - a).normalized())
		solid.surface_add_vertex(a)
		solid.surface_add_vertex(b)
		solid.surface_add_vertex(c)
		solid.surface_add_vertex(a)
		solid.surface_add_vertex(c)
		solid.surface_add_vertex(d)

	# Clockwise across the top. The dark skirt gives each shallow rib depth
	# without hidden bottom faces under the paving.
	func rib(center: Vector3, x: Vector3, z: Vector3, rise: float, tint: Color) -> void:
		var top := center + Vector3.UP * rise
		var a := top - x - z
		var b := top + x - z
		var c := top + x + z
		var d := top - x + z
		var drop := Vector3.UP * rise
		quad(a, b, c, d, tint)
		quad(b, a, a - drop, b - drop, INK)
		quad(c, b, b - drop, c - drop, INK)
		quad(d, c, c - drop, d - drop, INK)
		quad(a, d, d - drop, a - drop, INK)

	func sheet(start: Vector3, end: Vector3, across: Vector3, index: int, part: float, length_m: float) -> void:
		water.surface_set_uv2(Vector2(index, part))
		water.surface_set_normal(Vector3.UP)
		for uv: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1),
				Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			water.surface_set_uv(Vector2(uv.x, uv.y * length_m))
			water.surface_add_vertex(start.lerp(end, uv.y) + across * uv.x)


func setup(app: Node, lots: Array, grid: Node) -> void:
	set_process(false)
	_grid = grid
	_head = app.get("head")
	add_child(_water)
	_water.hide()
	_rates = Image.create_empty(maxi(1, lots.size()), 1, false, Image.FORMAT_RF)
	_rates.fill(Color.BLACK)
	_last.resize(_rates.get_width())
	_texture = ImageTexture.create_from_image(_rates)
	_flow.shader = FLOW
	_flow.set_shader_parameter("rates", _texture)
	var dry := StandardMaterial3D.new()
	dry.vertex_color_use_as_albedo = true
	dry.vertex_color_is_srgb = true
	dry.roughness = 0.83
	var blocks := {}
	for index in lots.size():
		var lot: Dictionary = lots[index]
		if lot.id == "home":
			continue
		var a: Vector3 = lot.outlet
		var b: Vector3 = lot.grate
		if a.distance_to(b) < 0.28:
			continue
		if not blocks.has(lot.block):
			blocks[lot.block] = Batch.new()
		_channel(blocks[lot.block], a, b, index)
		# Register every cell crossed by the run, including long factory lots.
		var first := _cell(a.min(b))
		var last := _cell(a.max(b))
		for x in range(first.x, last.x + 1):
			for z in range(first.y, last.y + 1):
				var key := Vector2i(x, z)
				if not _cells.has(key):
					_cells[key] = []
				_cells[key].append(index)
	for block: String in blocks:
		var batch: Batch = blocks[block]
		_finish(self, batch.solid, dry, block, 66.0)
		_finish(_water, batch.water, _flow, block, RANGE)


func _finish(parent: Node3D, mesh: ImmediateMesh, material: Material, block: String, distance: float) -> void:
	mesh.surface_end()
	var part := MeshInstance3D.new()
	part.name = "Channels " + block
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.extra_cull_margin = 0.25
	part.visibility_range_end = distance + mesh.get_aabb().size.length() * 0.5
	part.visibility_range_end_margin = 2.0
	parent.add_child(part)


func _channel(batch: Batch, a: Vector3, b: Vector3, index: int) -> void:
	# Tops of the sidewalk and paths are 12 mm above the lot datum.
	var z := (b - a).normalized()
	var x := UP.cross(z)
	var run := a.distance_to(b) - 0.216
	var mid := a + z * (run * 0.5)
	var half := z * (run * 0.5)
	batch.rib(mid, x * 0.128, half, 0.015, BED)
	for side: int in [-1, 1]:
		var bank := mid + x * (side * 0.113)
		batch.rib(bank, x * 0.015, half, 0.027, EDGE)
		batch.rib(bank - x * (side * 0.018), x * 0.003, half, 0.018, INK)
	batch.rib(b, x * 0.295, z * 0.216, 0.016, INK)
	var deck := b + UP * 0.016
	for side: int in [-1, 1]:
		batch.rib(deck + x * (side * 0.265), x * 0.021, z * 0.206, 0.012, IRON)
		batch.rib(deck + z * (side * 0.186), x * 0.245, z * 0.020, 0.009, IRON)
		for end: int in [-1, 1]:
			var bolt := deck + x * (side * 0.265) + z * (end * 0.173) + UP * 0.012
			batch.rib(bolt, x * 0.009, z * 0.009, 0.003, EDGE)
	for n in range(-5, 6):
		var bar := deck + x * (n * 0.044)
		batch.rib(bar, x * 0.011, z * 0.166, 0.013, IRON)
		batch.rib(bar - x * 0.008, x * 0.002, z * 0.166, 0.014, EDGE)
	batch.rib(deck, x * 0.244, z * 0.009, 0.010, IRON)
	var mouth := a + UP * 0.021
	# A short free fall between the pipe shoe and the concrete runnel.
	var lip := a + UP * .096 + z * .146
	for step in 5:
		var t := step / 5.0
		var next := (step + 1) / 5.0
		var p := lip + z * (.087*t) - UP * (.074*t*t)
		var q := lip + z * (.087*next) - UP * (.074*next*next)
		batch.sheet(p, q, x * .083, index, 0.0, p.distance_to(q))
	var drain := b + UP * 0.032
	batch.sheet(mouth, mouth + z * run, x * 0.15, index, 0.0, run)
	batch.sheet(mouth + z * run, drain - z * 0.19, x * 0.15, index, 1.0, 0.026)
	batch.sheet(drain - z * 0.19, drain + z * 0.14, x * 0.15, index, 2.0, 0.33)
	for i in 16:
		var base := mouth + z * 0.233 if i < 10 else drain - z * 0.1
		batch.sheet(base, base + UP * 0.01, x * 0.006, index, 3.0 + i, 1.0)


func _cell(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))


func set_rain(mm_per_hour: float) -> void:
	_rain = maxf(mm_per_hour, 0.0)
	if _rain > 0:
		_tail = 0
		_water.show()
		_clock = STEP
		set_process(true)
	elif is_processing():
		_tail = .6


func _process(dt: float) -> void:
	_clock += dt
	if _clock < STEP:
		return
	if _rain == 0:
		_tail -= _clock
		if _tail <= 0 and not _grid.roof_flow:
			_water.hide()
			set_process(false)
			return
	_clock = 0
	var from := _cell(_head.global_position - Vector3.ONE * RANGE)
	var to := _cell(_head.global_position + Vector3.ONE * RANGE)
	var changed := false
	for x in range(from.x, to.x + 1):
		for z in range(from.y, to.y + 1):
			var key := Vector2i(x, z)
			if not _cells.has(key):
				continue
			for index: int in _cells[key]:
				var rate: float = _grid.litres_per_second(index)
				if is_equal_approx(_last[index], rate):
					continue
				_last[index] = rate
				_rates.set_pixel(index, 0, Color(rate, 0, 0))
				changed = true
	if changed:
		_texture.update(_rates)
