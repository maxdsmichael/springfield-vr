# PC only. Pass --run-shot-script res://tests/town/surfaces.gd and optional
# --spots "6,1.3,86;100,1.3,0" --radius 8 --min-cm2 10 --top 20.
# Read-only geometry review. Facing is relative to each sample eye. The
# obstruction hint only samples the largest patch center. It ignores shader
# displacement, material transparency and holes in the sampled meshes. The house parks
# distant geometry on layer 20. Include it as if the eye were there.
extends Node

const DEFAULT := "6,1.3,86;100,1.3,0;6,1.3,15"
const TOL := 0.00005
const CELL := 0.62
const LIMIT := 60000
const SCAN := 1600000
const PAIRS := 4000000
const BIN_LIMIT := 1800
const GROUP_LIMIT := 3000

class Facet:
	var points: PackedVector3Array
	var normal: Vector3
	var bounds: AABB
	var node: String
	var index: int


var _minimum := 0.001
var _radius := 8.0
var _top := 20
var _eye: Vector3
var _box: AABB
var _buckets := {}
var _results := {}
var _kept: Array[Facet] = []
var _faces := 0
var _seen := 0
var _tests := 0
var _dropped := 0
var _both := false


func _option(key: String, fallback: String) -> String:
	var args := OS.get_cmdline_user_args()
	var i := args.find(key)
	return args[i + 1] if i >= 0 and i + 1 < args.size() else fallback


func run(app: Node) -> void:
	if not app.has_meta("town"):
		push_error("SURFACES requires the PC town scene")
		return
	await get_tree().physics_frame
	_radius = clampf(float(_option("--radius", "8")), 1.0, 18.0)
	_minimum = clampf(float(_option("--min-cm2", "10")), 0.5, 10000.0) / 10000.0
	_top = clampi(int(_option("--top", "20")), 1, 100)
	_both = "--all-faces" in OS.get_cmdline_user_args()
	var spots := _option("--spots", DEFAULT).split(";", false, 8)
	var models := app.find_children("*", "MeshInstance3D", true, false)
	print("SURFACES units=Godot_m tolerance_mm=0.05 min_cm2=", _minimum * 10000,
			" radius=", _radius, " all_faces=", _both)
	for place in spots:
		var p := place.split(",", false)
		if p.size() != 3 or not p[0].is_valid_float() or not p[1].is_valid_float() or not p[2].is_valid_float():
			push_error("SURFACES malformed spot " + place)
			continue
		_eye = Vector3(float(p[0]), float(p[1]), float(p[2]))
		_box = AABB(_eye - Vector3.ONE * _radius, Vector3.ONE * _radius * 2)
		var started := Time.get_ticks_msec()
		for item: MeshInstance3D in models:
			if _full():
				break
			# StaticBatch represents the same faces as the source nodes.
			# Audit the sources once so repairs have meaningful names.
			if not item.mesh or not item.is_visible_in_tree() or item.name in [&"StaticBatch", &"InkHull", &"Lines", &"Skyline"]:
				continue
			if item.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				continue
			var bounds := item.global_transform * item.get_aabb()
			if not _box.intersects(bounds.grow(TOL)):
				continue
			if item.visibility_range_end > 0 and bounds.get_center().distance_to(_eye) > item.visibility_range_end + item.visibility_range_end_margin:
				continue
			if item.mesh is TextMesh or item.mesh is ImmediateMesh:
				continue
			_read(item, str(app.get_path_to(item)))
		_report(started)
		_kept.clear()
		_buckets.clear()
		_results.clear()
		_faces = 0
		_seen = 0
		_tests = 0
		_dropped = 0


func _full() -> bool:
	return _faces >= LIMIT or _seen >= SCAN or _tests >= PAIRS or _results.size() >= GROUP_LIMIT


func _read(item: MeshInstance3D, label: String) -> void:
	var transform := item.global_transform
	var points := item.mesh.get_faces()
	var end := mini(points.size(), 3 * (SCAN - _seen))
	for i in range(0, end, 3):
		if _faces >= LIMIT or _tests >= PAIRS or _results.size() >= GROUP_LIMIT:
			return
		_seen += 1
		var a := transform * points[i]
		var b := transform * points[i + 1]
		var c := transform * points[i + 2]
		var lo := a.min(b).min(c)
		var hi := a.max(b).max(c)
		if hi.x < _box.position.x or hi.y < _box.position.y or hi.z < _box.position.z \
				or lo.x > _box.end.x or lo.y > _box.end.y or lo.z > _box.end.z:
			continue
		# Clockwise winding. Work near the origin for clipping accuracy.
		var n := (c - a).cross(b - a)
		if n.length_squared() < 4.0 * _minimum * _minimum:
			continue
		if not _both and n.dot(_eye - a) <= 0:
			continue
		var t := Facet.new()
		t.points = PackedVector3Array([a - _eye, b - _eye, c - _eye])
		t.normal = n.normalized()
		t.node = label
		t.index = i / 3
		t.bounds = AABB(lo - _eye, hi - lo).grow(TOL)
		_kept.append(t)
		_faces += 1
		_insert(t)


func _insert(t: Facet) -> void:
	var side := t.normal.abs().max_axis_index()
	var plane := side + (3 if t.normal[side] > 0 else 0)
	var extent := Vector3.ONE * _radius
	var first := Vector3i((t.bounds.position.max(-extent) / CELL).floor())
	var last := Vector3i((t.bounds.end.min(extent) / CELL).floor())
	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			for z in range(first.z, last.z + 1):
				var key := Vector4i(x, y, z, plane)
				if not _buckets.has(key):
					_buckets[key] = []
				var bucket: Array = _buckets[key]
				if bucket.size() >= BIN_LIMIT:
					_dropped += 1
					continue
				for other: Facet in bucket:
					_tests += 1
					if _tests >= PAIRS:
						return
					if not t.bounds.intersects(other.bounds) or t.normal.dot(other.normal) < 0.999999:
						continue
					# A long face may touch several bins. Test in the first
					# shared one only, without a global list of visited pairs.
					var start := t.bounds.position.max(other.bounds.position).max(-extent)
					if Vector3i(x, y, z) != Vector3i((start / CELL).floor()):
						continue
					_overlap(t, other)
				bucket.append(t)


func _clip(poly: PackedVector3Array, at: Vector3, inward: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a := poly[-1]
	var da := inward.dot(a - at)
	for b in poly:
		var db := inward.dot(b - at)
		if (da < 0) != (db < 0):
			out.append(a.lerp(b, da / (da - db)))
		if db >= 0:
			out.append(b)
		a = b
		da = db
	return out


func _overlap(a: Facet, b: Facet) -> void:
	for i in 3:
		if absf(a.normal.dot(b.points[i] - a.points[0])) > TOL \
				or absf(b.normal.dot(a.points[i] - b.points[0])) > TOL:
			return
	var poly := a.points
	for i in 3:
		var v := b.points[i]
		poly = _clip(poly, v, (b.points[(i + 1) % 3] - v).cross(b.normal))
		if poly.size() < 3:
			return
	for axis in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		for sign_axis: float in [-1.0, 1.0]:
			var direction: Vector3 = axis * sign_axis
			poly = _clip(poly, -direction * _radius, direction)
			if poly.size() < 3:
				return
	var area := 0.0
	var point := Vector3.ZERO
	for i in poly.size():
		point += poly[i]
		area += (poly[i] - poly[0]).cross(poly[(i + 1) % poly.size()] - poly[0]).length() * 0.5
	if area < _minimum:
		return
	point = _eye + point / poly.size()
	var left := a if a.node < b.node else b
	var right := b if left == a else a
	var pair := left.node + " <> " + right.node
	if not _results.has(pair):
		_results[pair] = {"pair": pair, "sum": 0.0, "hits": 0, "peak": 0.0}
	var row: Dictionary = _results[pair]
	row.sum += area
	row.hits += 1
	if area > row.peak:
		row.peak = area
		row.point = point
		row.normal = a.normal
		row.faces = Vector2i(left.index, right.index)


# A road hidden under a forecourt or a roof underside behind a cornice can
# rank above real z-fighting. Stop just before the overlapping surface.
func _obstruction(world: Vector3) -> String:
	var ray := world - _eye
	var end := ray - ray.normalized() * 0.00025
	var bounds := AABB(Vector3.ZERO, Vector3.ZERO).expand(end).grow(TOL)
	var nearest := end.length_squared()
	var label := ""
	for face in _kept:
		if not bounds.intersects(face.bounds):
			continue
		var p := face.points
		var hit: Variant = Geometry3D.segment_intersects_triangle(Vector3.ZERO, end, p[0], p[1], p[2])
		if hit != null and hit.length_squared() < nearest:
			nearest = hit.length_squared()
			label = face.node
	return "blocked_by=" + label if label else "clear_sample"


func _report(started: int) -> void:
	var rows := _results.values()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.sum > b.sum)
	print("SURFACES eye=", _eye, " pairs=", rows.size(), " kept=", _faces, " scanned=", _seen,
			" comparisons=", _tests, " capped=", _full(), " bin_skips=", _dropped,
			" elapsed_ms=", Time.get_ticks_msec() - started)
	for i in mini(rows.size(), _top):
		var r: Dictionary = rows[i]
		print("SURFACE %.6f m2 (%d hits, max %.6f) at %s normal %s faces %s | %s | %s" % [
				r.sum, r.hits, r.peak, r.point, r.normal, r.faces, r.pair, _obstruction(r.point)])
