# A leaf can cross a lawn, path or sloping drive without a physics body.
# The two small maps use the roof grid so a test never has to search the yard.
extends RefCounted

const Cover := preload("res://lib/rain_cover.gd")
const OUT := -100.0

var _yard := Image.create_empty(Cover.SIZE, Cover.SIZE, false, Image.FORMAT_RF)
var _paving := Image.create_empty(Cover.SIZE, Cover.SIZE, false, Image.FORMAT_RF)
var _cover: Cover
var _ramps: Array[AABB] = []
var _grades: Array[Vector3] = []


func bake(layout: Dictionary, cover: Cover) -> void:
	_cover = cover
	_yard.fill(Color(OUT, 0, 0))
	_paving.fill(Color(OUT, 0, 0))
	var yards: Dictionary = layout.get("leaf_yards", {})
	for room: String in yards:
		for pair: Array in [layout.yards[room]] + layout.get("also", {}).get(room, []):
			var land := Cover.bounds(pair)
			_yard.fill_rect(_area(land), Color(land.position.y, 0, 0))
	for room: String in yards:
		for pair: Array in yards[room].edges:
			_yard.fill_rect(_area(Cover.bounds(pair).grow(0.04)), Color(OUT, 0, 0))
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


func _area(box: AABB) -> Rect2i:
	return _cover._footprint(box)


func _ramp(p: Vector3) -> int:
	for i in _ramps.size():
		var b := _ramps[i]
		if p.x >= b.position.x and p.x <= b.end.x and p.z >= b.position.z and p.z <= b.end.z:
			return i
	return -1


func normal(p: Vector3) -> Vector3:
	var i := _ramp(p)
	return (Vector3.UP - _grades[i]).normalized() if i >= 0 else Vector3.UP


func height(p: Vector3) -> float:
	var uv := (Vector2(p.x, p.z) - Cover.ORIGIN) / Cover.CELL
	if uv.x < 0 or uv.y < 0 or uv.x >= Cover.SIZE or uv.y >= Cover.SIZE:
		return OUT
	var y := _yard.get_pixel(int(uv.x), int(uv.y)).r
	if y == OUT or _cover.under_roof(Vector3(p.x, y + 0.08, p.z)):
		return OUT
	var i := _ramp(p)
	if i >= 0:
		var mid := _ramps[i].get_center()
		return mid.y + _grades[i].dot(p - mid)
	return maxf(y, _paving.get_pixel(int(uv.x), int(uv.y)).r)


# Check every crossed strip. A quick stroke must not pull litter through a
# hedge, over the edge of the raised drive or into the house.
func slide(at: Vector3, offset: Vector3) -> Vector3:
	var n := maxi(1, ceili(offset.length() / (Cover.CELL * 0.85)))
	var step := offset / n
	for i in n:
		var next := at + step
		next.y = height(next)
		if absf(next.y - at.y) > 0.07:
			break
		at = next
	return at
