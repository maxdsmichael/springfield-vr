# Each moving panel keeps its own small volume of remaining dirt. A stream striking an
# open door therefore cleans the mark on the door when it swings back into place.
extends Node

const PAINT := preload("res://shaders/car_dirt.gdshader")
const GRAIN := preload("res://shaders/road_grime.png")
const DENSITY := 20.0       # wash samples per metre; the separate grain texture supplies fine detail
const COLUMNS := 8
const UPLOAD_INTERVAL := 1.0 / 18.0

class Coat:
	var mesh: MeshInstance3D
	var rest: Transform3D
	var lower: Vector3
	var cells: Vector3i
	var image: Image
	var texture: ImageTexture
	var dirty := false

	func pixel(x: int, y: int, z: int) -> Vector2i:
		return Vector2i((y % COLUMNS) * cells.x + x, floori(float(y) / COLUMNS) * cells.z + z)

var _coats := {}
var _bodies := {}
var _pending: Array[Coat] = []
var _until_upload := 0.0


func setup(car: MeshInstance3D, panels: Array) -> void:
	set_process(false)
	for mesh: MeshInstance3D in panels:
		if mesh == null or mesh.mesh == null or _coats.has(mesh):
			continue
		var coat := Coat.new()
		coat.mesh = mesh
		coat.rest = car.global_transform.affine_inverse() * mesh.global_transform
		var bounds: AABB = (coat.rest * mesh.mesh.get_aabb()).grow(0.07)
		coat.lower = bounds.position
		coat.cells = Vector3i((bounds.size * DENSITY).ceil()) + Vector3i.ONE
		coat.image = Image.create_empty(coat.cells.x * COLUMNS, coat.cells.z * ceili(float(coat.cells.y) / COLUMNS), false, Image.FORMAT_R8)
		coat.image.fill(Color.WHITE)
		coat.texture = ImageTexture.create_from_image(coat.image)
		_coats[mesh] = coat
		for surface in mesh.mesh.get_surface_count():
			var old := mesh.get_active_material(surface) as BaseMaterial3D
			if old == null:
				continue
			var paint := ShaderMaterial.new()
			paint.shader = PAINT
			paint.set_shader_parameter("base_color", old.albedo_color)
			if old.albedo_texture != null:
				paint.set_shader_parameter("base_picture", old.albedo_texture)
			paint.set_shader_parameter("grain", GRAIN)
			paint.set_shader_parameter("dirt", coat.texture)
			paint.set_shader_parameter("rest_pose", coat.rest)
			paint.set_shader_parameter("grid_origin", coat.lower)
			paint.set_shader_parameter("cells", Vector3(coat.cells))
			paint.set_shader_parameter("density", DENSITY)
			paint.set_shader_parameter("columns", float(COLUMNS))
			mesh.set_surface_override_material(surface, paint)


func bind_body(body: CollisionObject3D, mesh: MeshInstance3D) -> void:
	if body == null or not _coats.has(mesh):
		return
	_bodies[body] = _coats[mesh]
	body.set_meta(&"car_wash", self)


func _grid_point(coat: Coat, world_point: Vector3) -> Vector3:
	return (coat.rest * coat.mesh.to_local(world_point) - coat.lower) * DENSITY


# Fraction of the original coat left at this point, including partially washed brush edges.
func remaining_at(body: CollisionObject3D, world_point: Vector3) -> float:
	var coat: Coat = _bodies.get(body)
	if coat == null:
		return 1.0
	var p := Vector3i(_grid_point(coat, world_point).round()).clamp(Vector3i.ZERO, coat.cells - Vector3i.ONE)
	return coat.image.get_pixelv(coat.pixel(p.x, p.y, p.z)).r


func spray(body: CollisionObject3D, world_point: Vector3, _normal: Vector3, flow: float, dt: float) -> void:
	var coat: Coat = _bodies.get(body)
	if coat == null or flow <= 0.0 or dt <= 0.0:
		return
	var centre := _grid_point(coat, world_point)
	var radius := lerpf(0.11, 0.18, clampf(flow, 0.0, 1.0)) * DENSITY
	var r2 := radius * radius
	var low := Vector3i((centre - Vector3.ONE * radius).ceil()).max(Vector3i.ZERO)
	var high := Vector3i((centre + Vector3.ONE * radius).floor()).min(coat.cells - Vector3i.ONE)
	var strength := minf(dt, 0.08) * flow * 3.5
	var changed := false
	for y in range(low.y, high.y + 1):
		var dy := y - centre.y
		for z in range(low.z, high.z + 1):
			var dz := z - centre.z
			var row := coat.pixel(0, y, z)
			for x in range(low.x, high.x + 1):
				var dx := x - centre.x
				var weight := 1.0 - (dx * dx + dy * dy + dz * dz) / r2
				if weight <= 0.0:
					continue
				var at := row + Vector2i(x, 0)
				var dirt := coat.image.get_pixelv(at).r
				var next := roundf(maxf(0.0, dirt - strength * weight) * 255.0) / 255.0
				if next < dirt - 0.001:
					coat.image.set_pixelv(at, Color(next, 0, 0))
					changed = true
	if changed and not coat.dirty:
		coat.dirty = true
		_pending.append(coat)
		set_process(true)


func _process(dt: float) -> void:
	_until_upload -= dt
	if _until_upload > 0.0:
		return
	for coat: Coat in _pending:
		coat.texture.update(coat.image)
		coat.dirty = false
	_pending.clear()
	_until_upload = UPLOAD_INTERVAL
	set_process(false)
