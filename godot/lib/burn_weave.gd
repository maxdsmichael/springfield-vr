# The patches of a cloth lie on its weave, one for each of its points (lib/interact/cloth.gd). So a burn
# stays on the same threads while the cloth swings, is drawn along its rail or is carried off. Threads
# burnt through hold nothing: what hangs by them comes down.
extends "res://lib/burn_skin.gd"

const BURNT := preload("res://shaders/burnt_cloth.gdshader")
const WAYS := [Vector3i(1, 0, 0), Vector3i(1, 1, 0), Vector3i(0, 1, 0), Vector3i(-1, 1, 0),
		Vector3i(-1, 0, 0), Vector3i(-1, -1, 0), Vector3i(0, -1, 0), Vector3i(1, -1, 0)]

var cloth: Cloth
var _whole: Shader        # what it was drawn with before the fire


func drape(on: Cloth) -> void:
	cloth = on
	thing = on
	woven = true
	eaten = true
	_grid = Vector3i(on._columns, on._total, 1)
	step = on._across.length() / (on._columns - 1)
	patch = step * on._down.length() / (on._rows - 1)
	_rehung(on.soft)
	on.rehung.connect(_rehung)


func _rehung(sheet: SoftBody3D) -> void:   # the same threads, on a sheet made anew
	body = sheet
	frame = sheet
	_own.assign([sheet.get_physics_rid()])   # the same list its flames have


func stands() -> bool:
	return is_instance_valid(cloth) and is_instance_valid(cloth.soft) and cloth.soft.is_inside_tree()


func fixed() -> bool:
	return false


func stir() -> bool:
	moves = not cloth._sleeping_loose
	return moves


func drenched(kilojoules := 0.0) -> bool:
	if cloth.dampness() <= 0.05:
		return false
	var boiled := minf(cloth.linen.litres, kilojoules / Fuel.BOILS)
	cloth.linen.litres -= boiled
	WaterDrain.record_evaporation(boiled)
	return true


func in_grip(_hand: XRController3D) -> bool:
	return cloth._point < 0 or cloth.gone.is_empty() or not cloth.gone[cloth._point]


func place_of(cell: Cell) -> Vector3:
	return cloth._pt(cell.key.x + cell.key.y * _grid.x)


# The way it faces, on the side the fire came from.
func facing_of(cell: Cell) -> Vector3:
	return _out_at(cell.key.x, cell.key.y) * cell.out.x


func _out_at(x: int, y: int) -> Vector3:
	var pts := cloth._points()
	var w := _grid.x
	var right := pts[mini(x + 1, w - 1) + y * w] - pts[maxi(x - 1, 0) + y * w]
	var down := pts[x + mini(y + 1, _grid.y - 1) * w] - pts[x + maxi(y - 1, 0) * w]
	return down.cross(right).normalized()


func cell_at(at: Vector3, normal: Vector3, make := true) -> Cell:
	var pts := cloth._points()
	var w := _grid.x
	var best := 0
	var least := INF
	for i in range(0, pts.size(), 3):   # each third point, and then those round the nearest
		var d := at.distance_squared_to(pts[i])
		if d < least:
			least = d
			best = i
	var mid := Vector2i(best % w, best / w)
	for y in range(maxi(mid.y - 1, 0), mini(mid.y + 2, _grid.y)):
		for x in range(maxi(mid.x - 2, 0), mini(mid.x + 3, w)):
			var d := at.distance_squared_to(pts[x + y * w])
			if d < least:
				least = d
				best = x + y * w
	return _cell(Vector3i(best % w, best / w, 0), normal, make)


func _cell(key: Vector3i, normal: Vector3, make: bool) -> Cell:
	var cell: Cell = cells.get(key)
	if cell == null and make:
		cell = Cell.new()
		cell.skin = self
		cell.key = key
		cell.stuff = Fuel.of("cloth")
		cell.out = Vector3.ONE * (1.0 if _out_at(key.x, key.y).dot(normal) >= 0.0 else -1.0)
		cells[key] = cell
	return cell


func cells_within(at: Vector3, out: Vector3, radius: float, make := true) -> Array[Cell]:
	var found: Array[Cell] = []
	var first := cell_at(at, out)
	var rings := mini(roundi(radius / step), 5)
	for y in range(maxi(first.key.y - rings, 0), mini(first.key.y + rings + 1, _grid.y)):
		for x in range(maxi(first.key.x - rings, 0), mini(first.key.x + rings + 1, _grid.x)):
			if Vector2(x - first.key.x, y - first.key.y).length() > rings + 0.3:
				continue
			var cell := _cell(Vector3i(x, y, 0), out, make)
			if cell:
				found.append(cell)
	return found


func next_to(cell: Cell, way: int) -> Cell:
	var key: Vector3i = cell.key + WAYS[way]
	if key.x < 0 or key.y < 0 or key.x >= _grid.x or key.y >= _grid.y:
		return null
	return _cell(key, facing_of(cell), true)


func contact(_cell: Cell, _at: Vector3, _normal: Vector3, _across: float) -> void:
	pass   # a thread stays where it is


func used_up(cell: Cell) -> bool:
	cell.fuel = 0.0
	cell.char = 1.0
	repaint(cell)
	_part(cell.key.x + cell.key.y * _grid.x)
	if spent >= _grid.x * _grid.y * (1.0 - LEFT):
		return true
	if not cloth.loose and spent % 8 == 0:
		_cut()
	return false


func _part(point: int) -> void:
	spent += 1
	cloth.burn_through(point)


# What hangs by no thread any more. Scraps go with the fire. When it is most of the cloth, it all comes down.
func _cut() -> void:
	var w := _grid.x
	var held := PackedByteArray()
	held.resize(w * _grid.y)
	var edge: Array[int] = []
	for pin in cloth._pins:
		if not cloth.gone[pin]:
			held[pin] = 1
			edge.append(pin)
	var count := edge.size()
	while not edge.is_empty():
		var i: int = edge.pop_back()
		for j: int in [i - 1 if i % w > 0 else -1, i + 1 if i % w < w - 1 else -1, i - w, i + w]:
			if j >= 0 and j < held.size() and not held[j] and not cloth.gone[j]:
				held[j] = 1
				count += 1
				edge.append(j)
	var adrift := held.size() - spent - count
	if adrift > count * 0.6:
		cloth.come_down()
		return
	if adrift == 0:
		return
	for i in held.size():
		if held[i] or cloth.gone[i]:
			continue
		var cell := _cell(Vector3i(i % w, i / w, 0), Vector3.UP, true)
		if cell.flame:
			cell.fuel = minf(cell.fuel, 0.02)   # its own flame finishes it
		else:
			cell.fuel = 0.0
			cell.char = 1.0
			repaint(cell)
			_part(i)


func _dress() -> void:
	_whole = cloth._paint.shader
	cloth._paint.shader = BURNT
	cloth._paint.set_shader_parameter(&"burn_map", _map)
	cloth._paint.set_shader_parameter(&"weave", Vector2(_grid.x, _grid.y))
	cloth._paint.set_shader_parameter(&"span", Vector2(cloth._across.length(), step * _grid.y))


func clear() -> void:
	super()
	if is_instance_valid(cloth):
		cloth.gone.clear()
		if _whole:
			cloth._paint.shader = _whole
	_whole = null
