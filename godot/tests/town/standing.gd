# Does everything in town stand on the ground? Every drawn piece is joined to whatever it touches.
# A cluster that never reaches the land is floating. Every solid shape is checked by itself, then
# every front walk, doorstep and lawn. Run after moving a hill or adding furniture.
extends Node

const SLACK := 0.04
# Drawn ground, and things that hang in the air on purpose. "Hall signs" hang from real ceilings, rockets are
# folded away at the height where they burst, the live glasses of the car mirrors wait hidden until you sit down in a car,
# and "XROrigin3D" is you.
const SKIP := ["XROrigin3D", "Fourth of July fireworks", "Roads", "Skyline", "Cooling towers", "Opening", "Travel", "Rain channels", "Seasonal landscape",
	"Town weather", "Seasons", "Pipe organ", "Family sedan", "Waypoints", "Hall signs", "Car mirrors"]
const REACH := 0.012    # pieces this close are one thing
const MOUNT := 0.17     # letters, cornices and gutters stand up to this far off the wall that carries them
# Gate leaves hang from hinges, and the facings of a sign cover its posts only part of the way down.
const HUNG := ["Grounds/Grounds", "Storefronts/Enamel and slats"]

var _app: Node
var _quick := false
var _land: RefCounted
var _valley: Node      # past the last street it knows the ground
var _boxes: Array[AABB] = []
var _names := PackedStringArray()
var _up: PackedInt32Array = []      # union-find
var _foot := PackedFloat32Array()   # height of the lowest corner above the land
var _cells := {}


func run(app: Node) -> void:
	_app = app
	_land = app.terrain
	_valley = app.get_node_or_null("Valley")
	_quick = "--grades" in OS.get_cmdline_user_args()    # leave out the slow search for floating pieces
	await get_tree().process_frame
	var bad := 0
	for child in app.get_children():
		if _quick:
			break
		# The rain on the panes of 742 has no name of its own. Its walls are part of the house, which is left out.
		if child is Node3D and child.name not in SKIP and not String(child.name).begins_with("@") and not child is House and child.has_method("setup"):
			_gather(child, child.name)
	# The weather films aren't ground, but the new trees beside the driveway
	# live under the same parent. Include their branches and the toys in them.
	if not _quick:
		_gather(app.landscape.get_node("Garden of 742"), "Garden of 742")
	_join(REACH)
	_join(MOUNT, 0.09)
	var floating := _floating()
	floating.append_array(_stilts())
	bad += _check(floating.is_empty(), "nothing floats: %d of %d pieces" % [floating.size(), _boxes.size()], floating)
	var solids := _solids()
	bad += _check(solids.is_empty(), "solid shapes meet the ground: %d" % solids.size(), solids)
	var walks := _walks()
	bad += _check(walks.is_empty(), "front walks can be walked: %d" % walks.size(), walks)
	var bare := _bare_ends()
	bad += _check(bare.is_empty(), "the school paths have a side where they end: %d" % bare.size(), bare)
	var lawns := _lawns()
	bad += _check(lawns.is_empty(), "no lawn is a cliff: %d" % lawns.size(), lawns)
	var ends := _ends()
	bad += _check(ends.is_empty(), "garden walls end where the lawns meet: %d" % ends.size(), ends)
	print("STANDING ", "ok" if bad == 0 else "FAILED %d" % bad)
	get_tree().quit(1 if bad else 0)


func _check(ok: bool, what: String, list: Array) -> int:
	print("  ", "ok   " if ok else "FAIL ", what)
	for line in list.slice(0, 400):
		print("       ", line)
	return 0 if ok else 1


func _above(p: Vector3) -> float:
	var at := Vector2(p.x, p.z)
	if _valley and not _land.LIMITS.has_point(at):
		return p.y - _land.G - maxf(_valley.shape.height(at), _valley.shape.WATER)
	return p.y - _land.G - _land.ground(p.x, p.z)


func _gather(node: Node, label: String) -> void:
	# Flowers drawn from afar are loose dots.
	if node.name in SKIP or node.name.begins_with("Low "):
		return
	if node is MeshInstance3D and node.mesh is ArrayMesh:
		for s in node.mesh.get_surface_count():
			if node.mesh.surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES:
				_pieces(node.mesh.surface_get_arrays(s), node.global_transform, label + "/" + node.name)
	elif node is MeshInstance3D and node.mesh:
		_piece(node.global_transform * node.mesh.get_aabb(), label + "/" + node.name)
	for child in node.get_children():
		_gather(child, label)


func _piece(box: AABB, label: String, foot := INF) -> void:
	# A sheet this wide is ground. Its box would tie everything over it into one thing that stands.
	if maxf(box.size.x, box.size.z) > 120.0:
		return
	# Butterflies are flat, and share a mesh with the lamps of their park.
	if box.size.y < 0.005 and label.ends_with(" water and lamps"):
		return
	if foot == INF:
		foot = _above(Vector3(box.get_center().x, box.position.y, box.get_center().z))
	_up.push_back(_boxes.size())
	_boxes.append(box)
	_names.push_back(label)
	_foot.push_back(foot)


# Triangles that share corners make one piece.
func _pieces(arrays: Array, at: Transform3D, label: String) -> void:
	var points: PackedVector3Array = at * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
	var same := {}
	var root := PackedInt32Array()
	root.resize(points.size())
	for i in points.size():
		var key := Vector3i((points[i] * 500.0).round())
		root[i] = same.get_or_add(key, i)
	for t in range(0, index.size(), 3):
		var a := _find(root, index[t])
		for k in [1, 2]:
			var b := _find(root, index[t + k])
			root[maxi(a, b)] = mini(a, b)
			a = mini(a, b)
	var box := {}
	var foot := {}
	for i in index:
		var r := _find(root, i)
		var p := points[i]
		if box.has(r):
			box[r] = (box[r] as AABB).expand(p)
			foot[r] = minf(foot[r], _above(p))
		else:
			box[r] = AABB(p, Vector3.ZERO)
			foot[r] = _above(p)
	for r: int in box:
		_piece(box[r], label, foot[r])


static func _find(root: PackedInt32Array, i: int) -> int:
	while root[i] != i:
		i = root[i]
	return i


# Only pieces higher than `above` look for what carries them.
func _join(reach: float, above := -INF) -> void:
	const CELL := 3.0
	_cells = {}
	for n in _boxes.size():
		var b := _boxes[n].grow(reach)
		var low := Vector2i((Vector2(b.position.x, b.position.z) / CELL).floor())
		var high := Vector2i((Vector2(b.end.x, b.end.z) / CELL).floor())
		for x in range(low.x, high.x + 1):
			for z in range(low.y, high.y + 1):
				var here: Array = _cells.get_or_add(Vector2i(x, z), [])
				for m: int in here:
					if maxf(_foot[n], _foot[m]) > above and b.intersects(_boxes[m]):
						var p := _find(_up, n)
						var q := _find(_up, m)
						_up[maxi(p, q)] = mini(p, q)
				here.append(n)


func _floating(from := 0) -> Array:
	var lowest := {}
	for n in _boxes.size():
		var r := _find(_up, n)
		if not lowest.has(r) or _foot[n] < _foot[lowest[r]]:
			lowest[r] = n
	var list := []
	for r: int in lowest:
		var n: int = lowest[r]
		if _foot[n] > SLACK and n >= from:
			var c := _boxes[n].get_center()
			list.append("%.2f m  %s  (%.1f, %.1f, %.1f) size %.2f %.2f %.2f" % [_foot[n], _names[n], c.x, c.y, c.z,
					_boxes[n].size.x, _boxes[n].size.y, _boxes[n].size.z])
	list.sort_custom(func(a: String, b: String) -> bool: return a.to_float() > b.to_float())
	return list


# A trunk or a post can touch a neighbour that stands properly. It still needs something under it.
func _stilts() -> Array:
	var list := []
	for n in _boxes.size():
		var b := _boxes[n]
		if _foot[n] < 0.06 or _foot[n] > 0.7 or b.size.y < 0.7 or maxf(b.size.x, b.size.z) > 1.2:
			continue
		var held := _names[n] in HUNG or _frond(n)
		for m: int in _cells[Vector2i((Vector2(b.get_center().x, b.get_center().z) / 3.0).floor())]:
			held = held or m != n and _boxes[m].position.y < b.position.y - 0.02 and _boxes[m].grow(MOUNT).intersects(b)
		if not held:
			list.append("%.2f m  on nothing: %s  (%.1f, %.1f, %.1f) size %.2v" % [_foot[n], _names[n],
					b.get_center().x, b.position.y, b.get_center().z, b.size])
	return list


# A willow's branches hang to within a hand of the grass. Its own trunk stands close by.
func _frond(n: int) -> bool:
	if not _names[n].contains("/Plain "):
		return false
	var c := _boxes[n].get_center()
	for x in [-3, 0, 3]:
		for z in [-3, 0, 3]:
			for m: int in _cells.get(Vector2i((Vector2(c.x + x, c.z + z) / 3.0).floor()), []):
				if _names[m] == _names[n] and _foot[m] < 0.0 and _boxes[m].size.y > 1.5:
					return true
	return false


# The solid shapes, by the same rule, with room for the gaps between a seat and its back.
func _solids() -> Array:
	var list := []
	var first := _boxes.size()    # the drawn pieces stay, so a board on a painted post is not in the air
	for shape: CollisionShape3D in _app.find_children("*", "CollisionShape3D", true, false):
		var top: Node = shape
		while top.get_parent() != _app and top.get_parent():
			top = top.get_parent()
		if top is House or top.name in SKIP or not shape.get_parent() is StaticBody3D or not shape.shape or shape.shape is ConcavePolygonShape3D:
			continue
		var box := shape.global_transform * shape.shape.get_debug_mesh().get_aabb()
		if box.size.x > 40.0 or box.size.z > 40.0:
			continue
		var low := INF
		var high := -INF
		for x: float in [box.position.x, box.end.x]:
			for z: float in [box.position.z, box.end.z]:
				var a := _above(Vector3(x, box.position.y, z))
				low = minf(low, a)
				high = maxf(high, a)
		_piece(box, top.name, low)
		if high < -0.6 and box.size.y < 3.0:
			list.append("%.2f buried %s (%.1f, %.1f, %.1f) size %.1v" % [high, top.name,
					box.get_center().x, box.position.y, box.get_center().z, box.size])
	if not _quick:
		_join(0.1)
		list.append_array(_floating(first))
	return list


func _walks() -> Array:
	var list := []
	for lot: Dictionary in _app.lots:
		if lot.id == "home":
			continue
		var ahead := signf(lot.street - lot.entry.z)
		var z: float = lot.entry.z + ahead * 0.1
		var step: float = lot.entry.y - _land.G - _land.height(lot.entry.x, z)
		var steep := 0.0
		while (lot.street - z) * ahead > 5.9:
			steep = maxf(steep, absf(_land.height(lot.entry.x, z + ahead * 0.5) - _land.height(lot.entry.x, z)) * 2.0)
			z += ahead * 0.5
		if absf(step) > 0.2 or steep > 0.2:
			list.append("%s %s step %.2f steepest %.0f%% at (%.0f, %.0f)" % [lot.id, lot.kind, step, steep * 100, lot.entry.x, lot.entry.z])
	return list


# Behind the school two paths end in the middle of the lawn. Without a side there you look under the slab, at the sky.
func _bare_ends() -> Array:
	var list := []
	for end: Vector2 in [Vector2(-128.0, -22.0), Vector2(-107.88, -21.4)]:
		var sides := 0
		for mesh: MeshInstance3D in _app.get_node("Roads").find_children("*", "MeshInstance3D", true, false):
			if not (mesh.global_transform * mesh.get_aabb()).intersects(AABB(Vector3(end.x - 1.0, -9.0, end.y - 0.05), Vector3(2.0, 18.0, 0.1))):
				continue
			var points := mesh.global_transform * mesh.mesh.get_faces()
			for i in range(0, points.size(), 3):
				var on := true
				for k in 3:
					on = on and absf(points[i + k].z - end.y) < 0.004 and absf(points[i + k].x - end.x) < 1.4
				sides += int(on)
		if sides < 2:
			list.append("the path that ends at (%.1f, %.1f)" % [end.x, end.y])
	return list


func _lawns() -> Array:
	var list := []
	var x: float = _land.LIMITS.position.x + 1.0
	while x < _land.LIMITS.end.x - 1.0:
		var z: float = _land.LIMITS.position.y + 1.0
		while z < _land.LIMITS.end.y - 1.0:
			var h: float = _land.height(x, z)
			if _by_wall(x, z):
				z += 1.0
				continue
			var g := Vector2(_land.height(x + 0.5, z) - h, _land.height(x, z + 0.5) - h).length() * 2.0
			if g > 0.5:
				list.append("%.0f%% at (%.0f, %.0f)" % [g * 100, x, z])
			z += 1.0
		x += 1.0
	list.sort_custom(func(a: String, b: String) -> bool: return a.to_float() > b.to_float())
	return list


# A wall must not stop beside a drop, and two must not stand in the same place.
func _ends() -> Array:
	var list := []
	for patch in _land._blocks:
		for wall: Dictionary in patch.walls:
			for way: String in ["from", "to"]:
				if wall.has("turn_" + way):
					continue
				var t: float = wall[way] + (0.8 if way == "from" else -0.8)
				var a: float = wall.at - _land.THIN
				var b: float = wall.at + _land.THIN
				var drop: float = patch.at(patch.h, t, a) - patch.at(patch.h, t, b) if wall.along_x \
						else patch.at(patch.h, a, t) - patch.at(patch.h, b, t)
				if absf(drop) > 0.75:
					list.append("%.2f m drop at the %s end of the wall at %.1f, %.1f to %.1f" % [absf(drop), way, wall.at, wall.from, wall.to])
			for other: Dictionary in patch.walls:
				if other != wall and other.along_x == wall.along_x and absf(other.at - wall.at) < 0.5 \
						and minf(other.to, wall.to) - maxf(other.from, wall.from) > 0.5:
					list.append("two walls in one place at %.1f, %.1f to %.1f" % [wall.at, wall.from, wall.to])
	return list


func _by_wall(x: float, z: float) -> bool:
	for wall: Dictionary in _land.patch_at(x, z).walls:
		var t := x if wall.along_x else z
		if absf((z if wall.along_x else x) - wall.at) < 0.8 and t > wall.from - 0.6 and t < wall.to + 0.6:
			return true
	return false
