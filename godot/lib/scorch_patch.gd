# A scorch grows in the shader. Its geometry is fitted once, in the space
# of the mesh it landed on. No updates are needed between flame contacts.
extends MeshInstance3D

const SPOKES := 16
const SIDES := [Plane(Vector3.RIGHT, 1), Plane(Vector3.LEFT, 1),
		Plane(Vector3.UP, 1), Plane(Vector3.DOWN, 1),
		Plane(Vector3.BACK, 1), Plane(Vector3.FORWARD, 1)]
const DENSE := 384   # triangles
const AROUND := 0.01 # metres: how far a flame comes round an edge or into a groove, on the PC
const BACK := -0.01  # a face that looks further away from the flame than this shows it its back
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


# Where a line first meets a mesh. Godot takes a triangle for one seen edge on if it is small for the
# length of the line: on a line of 24 cm, all under 20 square millimetres, and larger ones on a shorter line.
# The coals are made of such triangles, on the Quest too, and so are the PC's models. So the line runs on for
# 100 m, and what it meets after its end doesn't count.
# Godot also leaves out what lies in the first 100 000th of a line, here 1 mm. A stream that flies in short
# steps went through a coal where a step ended just above it. So the line starts that 1 mm earlier.
static func meet(faces: TriangleMesh, from: Vector3, to: Vector3) -> Dictionary:
	var way := (to - from).normalized()
	var hit := faces.intersect_segment(from - way * 0.001, from + way * 99.999)
	return hit if hit and from.distance_squared_to(hit.position) <= from.distance_squared_to(to) else {}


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
			mesh = _clip(faces, on.mesh)
			return
	mesh = _disc


func _clip(faces: TriangleMesh, of: Mesh) -> ArrayMesh:
	var inverse := transform.affine_inverse()
	var local := inverse * faces.get_faces()
	# When a jet envelops a detailed small object, projecting its faces in
	# one batch costs less than clipping thousands of triangles in script.
	# Only do this for a small footprint on screen, never a whole wall.
	if local.size() > 3 * DENSE and (inverse * of.get_aabb()).size.length_squared() < 16.0:
		return _surface(_without_back(faces, _without_specks(local, of)))
	var pc := Settings.pc_detail
	var verts := PackedVector3Array()
	for i in range(0, local.size(), 3):
		var a := local[i]
		var b := local[i + 1]
		var c := local[i + 2]
		var lo := a.min(b).min(c)
		var hi := a.max(b).max(c)
		if lo.x > 1 or lo.y > 1 or lo.z > 1 or hi.x < -1 or hi.y < -1 or hi.z < -1:
			continue
		var out := (a - b).cross(c - a)   # to the side that the face is seen from
		var winding := -out.z
		if absf(winding) < 1e-9 and not pc:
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
		var hit := meet(faces, transform * Vector3(mid.x, mid.y, 1.001), transform * (mid - Vector3.BACK * 0.001))
		if hit.is_empty() or hit.face_index != i / 3:
			if not pc or not _reached(faces, mid, out.normalized()):
				continue
			winding = -1.0   # it keeps the side that it was drawn with
		for j in range(2, poly.size()):
			verts.append(poly[0])
			verts.append(poly[j - 1] if winding < 0.0 else poly[j])
			verts.append(poly[j] if winding < 0.0 else poly[j - 1])
	return _surface(verts) if not verts.is_empty() else null


# Whether the flame comes to a face that it does not shine on straight. The PC's pans have a groove over a thick base, and
# other things have a rim. There one half of each square of the mesh was black and the other one bright, like a saw.
# `at` and `out`: the middle of the face and the way it looks, in the space of the patch. The flame is at +z.
func _reached(faces: TriangleMesh, at: Vector3, out: Vector3) -> bool:
	if absf(at.z) * limit > AROUND:
		return false   # or the soot would run over the flat end of a can to its back
	var back := out.z < BACK
	var from := at + out * (0.0005 / limit)
	var to := from + Vector3.FORWARD * (AROUND / limit) if back else Vector3(from.x, from.y, 1.01)
	var hit := meet(faces, transform * from, transform * to)
	if hit.is_empty():
		return not back   # nothing between it and the flame, or nothing behind it that would make it a groove
	return (global_basis * (transform.affine_inverse() * hit.position - from)).length() < AROUND


# The PC draws the inside of a pan too. Soot on the bottom doesn't come through to there.
func _without_back(faces: TriangleMesh, points: PackedVector3Array) -> PackedVector3Array:
	if not Settings.pc_detail:
		return points
	var kept := PackedVector3Array()
	for i in range(0, points.size(), 3):
		var out := (points[i] - points[i + 1]).cross(points[i + 2] - points[i]).normalized()
		if out.z > BACK or _reached(faces, (points[i] + points[i + 1] + points[i + 2]) / 3.0, out):
			kept.append(points[i])
			kept.append(points[i + 1])
			kept.append(points[i + 2])
	return kept if kept else points   # from inside a thing with one side the flame sees only backs


# A model drawn for the PC keeps every old paint that it doesn't use as one speck of a triangle deep inside
# it (tools/blender/pc_props/kit.py). Nobody sees that, so it takes no soot. `points`: all its corners.
static func _without_specks(points: PackedVector3Array, of: Mesh) -> PackedVector3Array:
	if not Settings.pc_detail or not of is ArrayMesh:
		return points
	var end := points.size()
	for i in range(of.get_surface_count() - 1, -1, -1):
		var count: int = of.surface_get_array_index_len(i)
		if count == 0:   # a mesh made in code may have no index
			count = of.surface_get_array_len(i)
		if count == 3:
			points = points.slice(0, end - 3) + points.slice(end)
		end -= count
	return points


static func _surface(vertices: PackedVector3Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
