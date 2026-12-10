# Higher-fidelity PowerWash-style 3D car cleaning mask per panel.
#
# - Uses a crisp 34-samples/m RG8 3D wash volume per panel (`R` = remaining dirt, `G` = active wet
#   sheen & frothy wash-frontier suds) so open doors carry their exact clean/dirty pattern when shut.
# - Precomputes a sparse near-surface voxel mask from each panel's actual mesh triangles so we can:
#   1. Return exact `dirt_removed` rate from `spray()` to tint runoff water muddy brown as grime strips off.
#   2. Track per-panel and whole-car `clean_progress()`, snapping the final 4% stray specks to 100%
#      spotless with a brief cel gleam flash and celebratory PowerWash ding when a panel finishes!
extends Node

const PAINT := preload("res://shaders/car_dirt.gdshader")
const GLASS_PAINT := preload("res://shaders/car_glass_dirt.gdshader")
const GRAIN := preload("res://shaders/road_grime.png")
const DENSITY := 34.0       # ~2.9 cm wash resolution across body panels and windows
const COLUMNS := 8
const UPLOAD_INTERVAL := 1.0 / 22.0
const COMPLETE_SHARE := 0.955

class Coat:
	var mesh: MeshInstance3D
	var rest: Transform3D
	var lower: Vector3
	var cells: Vector3i
	var image: Image
	var texture: ImageTexture
	var materials: Array[ShaderMaterial] = []
	var surface_mask: PackedByteArray
	var surface_total := 0
	var cleaned_count := 0
	var completed := false
	var gleam := 0.0
	var dirty := false
	var has_wet := false

	func pixel(x: int, y: int, z: int) -> Vector2i:
		return Vector2i((y % COLUMNS) * cells.x + x, floori(float(y) / COLUMNS) * cells.z + z)

	func flat_index(x: int, y: int, z: int) -> int:
		return (y * cells.z + z) * cells.x + x

var _coats := {}
var _bodies := {}
var _pending: Array[Coat] = []
var _until_upload := 0.0
var panels_completed := 0
var total_panels := 0
var all_clean := false


func setup(car: MeshInstance3D, panels: Array) -> void:
	set_process(false)
	for mesh: MeshInstance3D in panels:
		if mesh == null or mesh.mesh == null or _coats.has(mesh):
			continue
		var coat := Coat.new()
		coat.mesh = mesh
		coat.rest = car.global_transform.affine_inverse() * mesh.global_transform
		var bounds: AABB = (coat.rest * mesh.mesh.get_aabb()).grow(0.06)
		coat.lower = bounds.position
		coat.cells = Vector3i((bounds.size * DENSITY).ceil()) + Vector3i.ONE
		coat.image = Image.create_empty(coat.cells.x * COLUMNS, coat.cells.z * ceili(float(coat.cells.y) / COLUMNS), false, Image.FORMAT_RG8)
		coat.image.fill(Color(1.0, 0.0, 0.0, 1.0))
		coat.texture = ImageTexture.create_from_image(coat.image)
		_build_surface_mask(coat)
		_coats[mesh] = coat
		apply_panel_materials(mesh)
	total_panels = _coats.size()


func apply_panel_materials(mesh: MeshInstance3D) -> void:
	var coat: Coat = _coats.get(mesh)
	if coat == null or mesh.mesh == null:
		return
	coat.materials.clear()
	for surface in mesh.mesh.get_surface_count():
		var current := mesh.get_active_material(surface)
		var is_glass := bool(mesh.get_meta("glass_surfaces", []).has(surface))
		if current is BaseMaterial3D and (current as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			is_glass = true
		var paint := ShaderMaterial.new()
		paint.shader = GLASS_PAINT if is_glass else PAINT
		if current is BaseMaterial3D:
			var old := current as BaseMaterial3D
			paint.set_shader_parameter("base_color", old.albedo_color)
			if not is_glass and old.albedo_texture != null:
				paint.set_shader_parameter("base_picture", old.albedo_texture)
		elif current is ShaderMaterial:
			var sm := current as ShaderMaterial
			var bc = sm.get_shader_parameter("base_color")
			if bc is Color:
				paint.set_shader_parameter("base_color", bc)
			var bp = sm.get_shader_parameter("base_picture")
			if not is_glass and bp is Texture2D:
				paint.set_shader_parameter("base_picture", bp)
		paint.set_shader_parameter("grain", GRAIN)
		paint.set_shader_parameter("dirt", coat.texture)
		paint.set_shader_parameter("rest_pose", coat.rest)
		paint.set_shader_parameter("grid_origin", coat.lower)
		paint.set_shader_parameter("cells", Vector3(coat.cells))
		paint.set_shader_parameter("density", DENSITY)
		paint.set_shader_parameter("columns", float(COLUMNS))
		paint.set_shader_parameter("gleam", 0.0)
		if is_glass:
			paint.render_priority = 1
		mesh.set_surface_override_material(surface, paint)
		coat.materials.append(paint)


func _build_surface_mask(coat: Coat) -> void:
	var total_voxels := coat.cells.x * coat.cells.y * coat.cells.z
	coat.surface_mask.resize(total_voxels)
	coat.surface_mask.fill(0)
	coat.surface_total = 0
	var faces := coat.mesh.mesh.get_faces()
	var n := faces.size()
	var max_idx := coat.cells - Vector3i.ONE
	var i := 0
	while i + 2 < n:
		var a := (coat.rest * faces[i] - coat.lower) * DENSITY
		var b := (coat.rest * faces[i + 1] - coat.lower) * DENSITY
		var c := (coat.rest * faces[i + 2] - coat.lower) * DENSITY
		i += 3
		for s in [a, b, c, (a + b) * 0.5, (b + c) * 0.5, (c + a) * 0.5, (a + b + c) / 3.0]:
			var p := Vector3i((s as Vector3).round()).clamp(Vector3i.ZERO, max_idx)
			var idx := coat.flat_index(p.x, p.y, p.z)
			if coat.surface_mask[idx] == 0:
				coat.surface_mask[idx] = 1
				coat.surface_total += 1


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


func clean_progress() -> float:
	var surf := 0
	var clean := 0
	for coat: Coat in _coats.values():
		surf += maxi(coat.surface_total, 1)
		clean += coat.surface_total if coat.completed else coat.cleaned_count
	return clampf(float(clean) / float(maxi(surf, 1)), 0.0, 1.0)


# Sprays pressurized water onto `body` at `world_point`, stripping grime and returning normalized
# dirt removed [0..1] this step so runoff water carries visible brown mud down to the garage floor drain!
func spray(body: CollisionObject3D, world_point: Vector3, _normal: Vector3, flow: float, dt: float) -> float:
	var coat: Coat = _bodies.get(body)
	if coat == null or flow <= 0.0 or dt <= 0.0:
		return 0.0
	var centre := _grid_point(coat, world_point)
	var pressure := clampf(flow / 1.85, 0.0, 1.0)
	var radius := lerpf(0.105, 0.185, pressure) * DENSITY
	var r2 := radius * radius
	var low := Vector3i((centre - Vector3.ONE * radius).ceil()).max(Vector3i.ZERO)
	var high := Vector3i((centre + Vector3.ONE * radius).floor()).min(coat.cells - Vector3i.ONE)
	# High spigot opening + trigger squeeze surges stripping power like a real pressure washer:
	var strength := minf(dt, 0.08) * flow * lerpf(3.2, 5.4, pressure)
	var changed := false
	var stripped_dirt := 0.0
	var sx := coat.cells.x
	var sz := coat.cells.z
	for y in range(low.y, high.y + 1):
		var dy := float(y) - centre.y
		var yz_base := y * sz
		for z in range(low.z, high.z + 1):
			var dz := float(z) - centre.z
			var row := coat.pixel(0, y, z)
			var flat_row := (yz_base + z) * sx
			for x in range(low.x, high.x + 1):
				var dx := float(x) - centre.x
				var d2 := dx * dx + dy * dy + dz * dz
				if d2 >= r2:
					continue
				var norm_d := sqrt(d2 / r2)
				# Flat pressurized core (< 0.56) strips crisply; outer fan mists and softens:
				var weight := 1.0 if norm_d < 0.56 else ((1.0 - (norm_d - 0.56) / 0.44) * 0.72)
				var at := row + Vector2i(x, 0)
				var px := coat.image.get_pixelv(at)
				var dirt := px.r
				var wet := px.g
				var next_dirt := roundf(maxf(0.0, dirt - strength * weight) * 255.0) / 255.0
				var next_wet := roundf(maxf(wet, clampf((1.08 - norm_d) * 1.25, 0.0, 1.0)) * 255.0) / 255.0
				if next_dirt < dirt - 0.001 or next_wet > wet + 0.01:
					coat.image.set_pixelv(at, Color(next_dirt, next_wet, 0.0, 1.0))
					changed = true
					if next_wet > 0.02:
						coat.has_wet = true
					var f_idx := flat_row + x
					var mask_state := coat.surface_mask[f_idx]
					if mask_state != 0:
						stripped_dirt += maxf(0.0, dirt - next_dirt)
						if mask_state == 1 and next_dirt <= 0.08:
							coat.surface_mask[f_idx] = 2
							coat.cleaned_count += 1
					else:
						stripped_dirt += maxf(0.0, dirt - next_dirt) * 0.15

	if not coat.completed and coat.surface_total >= 16 and coat.cleaned_count >= int(float(coat.surface_total) * COMPLETE_SHARE):
		_complete_coat(coat)
		changed = true

	if changed:
		if not coat.dirty:
			coat.dirty = true
			_pending.append(coat)
		set_process(true)

	return clampf(stripped_dirt / maxf(dt * 75.0, 0.02), 0.0, 1.0)


func _complete_coat(coat: Coat) -> void:
	coat.completed = true
	coat.cleaned_count = coat.surface_total
	coat.image.fill(Color(0.0, 0.9, 0.0, 1.0))
	coat.has_wet = true
	coat.gleam = 1.0
	for m in coat.materials:
		m.set_shader_parameter("gleam", 1.0)
	panels_completed += 1
	var center := coat.mesh.global_transform * coat.mesh.mesh.get_aabb().get_center()
	Sounds.note("toaster_ding", center, 5.0, -5.0)
	if panels_completed >= total_panels and total_panels > 0 and not all_clean:
		all_clean = true
		Sounds.note("toaster_ding", center, 9.0, -3.5)


func reset() -> void:
	panels_completed = 0
	all_clean = false
	_pending.clear()
	for coat: Coat in _coats.values():
		coat.completed = false
		coat.cleaned_count = 0
		coat.gleam = 0.0
		coat.dirty = false
		coat.has_wet = false
		for i in coat.surface_mask.size():
			if coat.surface_mask[i] == 2:
				coat.surface_mask[i] = 1
		coat.image.fill(Color(1.0, 0.0, 0.0, 1.0))
		coat.texture.update(coat.image)
		for m in coat.materials:
			m.set_shader_parameter("gleam", 0.0)
	set_process(false)


func _process(dt: float) -> void:
	var keep_awake := false
	for coat: Coat in _coats.values():
		if coat.gleam > 0.0:
			coat.gleam = maxf(0.0, coat.gleam - dt * 1.65)
			for m in coat.materials:
				m.set_shader_parameter("gleam", coat.gleam)
			if coat.gleam > 0.001:
				keep_awake = true

	_until_upload -= dt
	if _until_upload <= 0.0 and not _pending.is_empty():
		for coat: Coat in _pending:
			coat.texture.update(coat.image)
			coat.dirty = false
		_pending.clear()
		_until_upload = UPLOAD_INTERVAL

	if not _pending.is_empty():
		keep_awake = true
	if not keep_awake:
		set_process(false)
