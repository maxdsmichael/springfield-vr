# A scorch grows in the shader. Its geometry is fitted once, in the space
# of the mesh it landed on. No updates are needed between flame contacts.
extends MeshInstance3D

const SPOKES := 16
const SIDES := [Plane(Vector3.RIGHT, 1), Plane(Vector3.LEFT, 1),
		Plane(Vector3.UP, 1), Plane(Vector3.DOWN, 1),
		Plane(Vector3.BACK, 1), Plane(Vector3.FORWARD, 1)]
const DENSE := 384   # triangles
const SHADER := preload("res://shaders/scorch.gdshader")
static var _paint: ShaderMaterial
static var _disc: ArrayMesh
static var _directions := PackedVector3Array()

var radius := 0.0
var limit := 0.0
var heat := 0.0
var _chars := 1.0
var _seed := 0.0


static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = SHADER
		for i in SPOKES:
			var angle := TAU * i / SPOKES
			_directions.append(Vector3(cos(angle), sin(angle), 0.0))
		var verts := PackedVector3Array()
		for i in SPOKES:
			verts.append(Vector3.ZERO)
			verts.append(_directions[(i + 1) % SPOKES])
			verts.append(_directions[i])
		_disc = _surface(verts)
	return _paint


func start(on: MeshInstance3D, at: Vector3, normal: Vector3, size: float, material: String, seed: float) -> void:
	name = "scorch mark"
	set_meta("no_ink", true)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = paint()
	_seed = seed
	_chars = 0.0 if material in ["metal", "sheet_metal", "glass", "ceramic", "concrete"] else 1.0
	radius = 0.0
	heat = 0.0
	limit = 0.0
	var side := normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
	var axes := Basis(side, normal.cross(side), normal) * Basis(Vector3.BACK, seed * TAU)
	transform = on.global_transform.affine_inverse() * Transform3D(axes, at)
	on.add_child(self)
	_fit(on, size)


func expose(size: float, seconds: float, strength: float) -> void:
	# A brief jet over an old singe shouldn't start out completely black.
	var dose := seconds * strength
	var before := radius
	var new_heat := heat
	if size > limit * 1.15:
		new_heat *= limit / size
		_fit(get_parent() as MeshInstance3D, size)
	# A candle touching a wide stain heats only a fraction of the area.
	var portion := minf(1.0, size / maxf(radius, 0.001))
	new_heat = minf(1.0, new_heat + dose * portion * portion * lerpf(0.56, 1.0, _chars))
	var target := minf(size, limit)
	if radius < target:
		radius = minf(target, maxf(radius, target * 0.38) + target * dose)
	if radius != before or new_heat != heat:
		heat = new_heat
		set_instance_shader_parameter(&"burn", Vector4(radius / limit, heat, _chars, _seed))


# Most walls and floors can share one disc. A disc joining points on a
# curve cuts through the middle of the prop. There, keep the actual faces
# inside the footprint, in coordinates relative to the contact.
func _fit(on: MeshInstance3D, size: float) -> void:
	limit = size
	var axes := global_basis.orthonormalized().scaled(Vector3.ONE * limit)
	transform = on.global_transform.affine_inverse() * Transform3D(axes, global_position)
	var faces := on.mesh.generate_triangle_mesh()
	var bias := Vector3.BACK * (0.00025 / limit)
	for dir in _directions:
		if faces.intersect_segment(transform * (dir + bias), transform * (dir - bias)).is_empty() or \
				faces.intersect_segment(transform * (dir * 0.5 + bias), transform * (dir * 0.5 - bias)).is_empty():
			mesh = _clip(faces, on.mesh.get_aabb())
			return
	mesh = _disc


func _clip(faces: TriangleMesh, bounds: AABB) -> ArrayMesh:
	var inverse := transform.affine_inverse()
	var local := inverse * faces.get_faces()
	# When a jet envelops a detailed small object, projecting its faces in
	# one batch costs less than clipping thousands of triangles in script.
	# Only do this for a small footprint on screen, never a whole wall.
	if local.size() > 3 * DENSE and (inverse * bounds).size.length_squared() < 16.0:
		return _surface(local)
	var verts := PackedVector3Array()
	for i in range(0, local.size(), 3):
		var a := local[i]
		var b := local[i + 1]
		var c := local[i + 2]
		var lo := a.min(b).min(c)
		var hi := a.max(b).max(c)
		if lo.x > 1 or lo.y > 1 or lo.z > 1 or hi.x < -1 or hi.y < -1 or hi.z < -1:
			continue
		var winding := (b - a).cross(c - a).z
		if absf(winding) < 1e-9:
			continue
		var poly := PackedVector3Array([a, b, c])
		for plane: Plane in SIDES:
			if plane.distance_to(lo) <= 0.0 and plane.distance_to(hi) <= 0.0:
				continue
			poly = Geometry3D.clip_polygon(poly, plane)
			if poly.size() < 3:
				break
		if poly.size() < 3:
			continue
		var mid := (poly[0] + poly[1] + poly[2]) / 3.0
		# Exclude the far wall of a glass and the back of a thin door.
		# A face has to be visible from the flame side of the patch.
		if absf(mid.z) > absf(mid.x) + absf(mid.y) + 0.002:
			continue
		var hit := faces.intersect_segment(transform * Vector3(mid.x, mid.y, 1.001), transform * (mid - Vector3.BACK * 0.001))
		if hit.is_empty() or hit.face_index != i / 3:
			continue
		for j in range(2, poly.size()):
			verts.append(poly[0])
			verts.append(poly[j - 1] if winding < 0.0 else poly[j])
			verts.append(poly[j] if winding < 0.0 else poly[j - 1])
	return _surface(verts) if not verts.is_empty() else null


static func _surface(vertices: PackedVector3Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
