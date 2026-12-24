# A leaf can cross a lawn, path or sloping drive without a physics body.
# The maps share the rain grid, but a roof high above a path is no barrier.
extends RefCounted

const Cover := preload("res://lib/rain_cover.gd")
const OUT := -100.0

var _yard := Image.create_empty(Cover.SIZE, Cover.SIZE, false, Image.FORMAT_RF)
var _paving := Image.create_empty(Cover.SIZE, Cover.SIZE, false, Image.FORMAT_RF)
var _ramps: Array[AABB] = []
var _grades: Array[Vector3] = []
var _verges := preload("res://lib/drive_verges.gd").new()
var _near := {}  # coarse cell -> small list of exact footprints
var _hit: Obstacle


class Obstacle:
	var box: AABB
	var radius: float
	var spine: AABB

	func setup(b: AABB, rounded: bool) -> void:
		box = b
		# A line of shrubs has rounded ends. A single trunk becomes a circle.
		radius = minf(b.size.x, b.size.z) * .5 if rounded else 0.0
		var edge := Vector3(radius, 0, radius)
		spine = AABB(b.position + edge, (b.size - edge * 2).max(Vector3.ZERO))


func bake(layout: Dictionary) -> void:
	_verges.setup(layout)
	_near.clear()
	_ramps.clear()
	_grades.clear()
	_yard.fill(Color(OUT, 0, 0))
	_paving.fill(Color(OUT, 0, 0))
	var yards: Dictionary = layout.get("leaf_yards", {})
	for room: String in yards:
		for pair: Array in [layout.yards[room]] + layout.get("also", {}).get(room, []):
			var land := Cover.bounds(pair)
			_yard.fill_rect(_area(land), Color(land.position.y, 0, 0))
	for room: String in yards:
		for kind in ["edges", "plants"]:
			for pair: Array in yards[room].get(kind, []):
				var obstacle := Obstacle.new()
				obstacle.setup(Cover.bounds(pair), kind == "plants")
				var b := obstacle.box
				for z in range(floori(b.position.z), floori(b.end.z) + 1):
					for x in range(floori(b.position.x), floori(b.end.x) + 1):
						var key := Vector2i(x, z)
						if not _near.has(key):
							_near[key] = []
						_near[key].append(obstacle)
		for path: Dictionary in yards[room].paths:
			var b := Cover.bounds(path.box)
			if path.up == "":
				_paving.fill_rect(_area(b), Color(b.end.y, 0, 0))
			else:
				var axis := 2 if path.up in ["north", "south"] else 0
				var rise := b.size.y / b.size[axis]
				var grade := Vector3.ZERO
				grade[axis] = rise if path.up in ["south", "east"] else -rise
				_ramps.append(b)
				_grades.append(grade)


# The dots of these maps that a footprint covers. They lie on the 48 metres round the house, wherever the
# rain's own map lies: in a town it covers every street.
func _area(box: AABB) -> Rect2i:
	var from := Vector2i(((Vector2(box.position.x, box.position.z) - Cover.ORIGIN) / Cover.CELL).floor())
	var to := Vector2i(((Vector2(box.end.x, box.end.z) - Cover.ORIGIN) / Cover.CELL).ceil())
	return Rect2i(from, to - from).intersection(Rect2i(0, 0, Cover.SIZE, Cover.SIZE))


func _ramp(p: Vector3) -> int:
	for i in _ramps.size():
		var b := _ramps[i]
		if p.x >= b.position.x and p.x <= b.end.x and p.z >= b.position.z and p.z <= b.end.z:
			return i
	return -1


func normal(p: Vector3) -> Vector3:
	var i := _ramp(p)
	if i >= 0:
		return (Vector3.UP - _grades[i]).normalized()
	if _verges.rise(p.x, p.z) > 0:
		# Match the incline over the width of a leaf.
		return Vector3(_verges.rise(p.x - .03, p.z) - _verges.rise(p.x + .03, p.z), .06,
				_verges.rise(p.x, p.z - .03) - _verges.rise(p.x, p.z + .03)).normalized()
	return Vector3.UP


func _blocked(p: Vector3, air: bool) -> bool:
	var nearby: Variant = _near.get(Vector2i(floori(p.x), floori(p.z)))
	if nearby == null:
		return false
	for obstacle: Obstacle in nearby:
		var box := obstacle.box
		if p.x < box.position.x or p.z < box.position.z or p.x > box.end.x or p.z > box.end.z:
			continue
		if air and box.size.y > 0 and p.y > box.end.y:
			continue
		if obstacle.radius > 0.0:
			var delta := p - p.clamp(obstacle.spine.position, obstacle.spine.end)
			delta.y = 0
			if delta.length_squared() >= obstacle.radius * obstacle.radius:
				continue
		_hit = obstacle
		return true
	return false


func height(p: Vector3, air := false) -> float:
	_hit = null
	var uv := (Vector2(p.x, p.z) - Cover.ORIGIN) / Cover.CELL
	if uv.x < 0 or uv.y < 0 or uv.x >= Cover.SIZE or uv.y >= Cover.SIZE:
		return OUT
	var y := _yard.get_pixel(int(uv.x), int(uv.y)).r
	if y == OUT or _blocked(p, air):
		return OUT
	var i := _ramp(p)
	if i >= 0:
		var mid := _ramps[i].get_center()
		return mid.y + _grades[i].dot(p - mid)
	return maxf(y + _verges.rise(p.x, p.z), _paving.get_pixel(int(uv.x), int(uv.y)).r)


# Substeps also catch slender legs. Remove the inward part of a stroke
# against a trunk, keeping the part that brushes past it.
func slide(at: Vector3, offset: Vector3) -> Vector3:
	var n := maxi(1, ceili(offset.length() / .05))
	var step := offset / n
	for i in n:
		var next := at + step
		next.y = height(next)
		if absf(next.y - at.y) > 0.07:
			if _hit:
				# A normal measured inside a curved trunk tilts past the
				# contact and can push a grazing leaf into the bark.
				var outward := at - at.clamp(_hit.spine.position, _hit.spine.end)
				outward.y = 0
				var tangent := step.slide(outward.normalized())
				next = at + tangent
				next.y = height(next)
			else:
				next = at + Vector3(step.x, 0, 0)
				next.y = height(next)
				if absf(next.y - at.y) > .07 or is_zero_approx(step.x):
					next = at + Vector3(0, 0, step.z)
					next.y = height(next)
			if absf(next.y - at.y) > .07 or next.is_equal_approx(at):
				break
		at = next
	return at
