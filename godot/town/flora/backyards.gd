## Back gardens in the middle of the blocks.
##
## Each house gets its own strip from its back wall to a lane that runs the length of the block. Its
## fences follow the hill, its gate opens on the lane, and a path is worn from the back door to it.
## One thing in each garden says who lives there. Warehouse blocks have nobody to mow them, so theirs
## is a meadow with a stand of trees.
extends RefCounted

const Flora := preload("res://town/flora/flora.gd")
const Batch := preload("res://town/exteriors/batch.gd")
const Layers := preload("res://lib/layers.gd")

const EDGE := 8.7            # from a street's centre line to the garden fence beside it
const LANE := 1.5            # half the gap between the two rows of back fences
const GATE := 1.3
const RIM := 64             # corners round a patch of lawn. With half as many you can count them
const WORN := Color("#a89868")
const LUSH := Color("#5c9d50d9")      # the lawn tag, so patches turn with the grass round them
const SUNNY := Color("#7bb962d9")
const PAVED := Color("#acadc1")
const FENCES: Array[StringName] = [&"board", &"picket", &"rail", &"hedge", &"board", &"hedge"]

var parks: Array[Rect2] = []      # no pad lies on their lawns
var pads: Array[Rect2] = []       # those that were laid, for the puddle map (seasons/landscape.gd)
var _land: RefCounted
var _green: Flora.Planter
var _shut: Array[Rect2] = []      # houses, parks, forecourts and whatever the gardens already hold
var _walls: Array[Rect2] = []     # the block's stone garden walls. A fence may cross one, a trunk may not stand in it
var _body: StaticBody3D
var _dirt: Batch
var _patches := 0
var _rng := RandomNumberGenerator.new()


func _init(land: RefCounted, green: Flora.Planter) -> void:
	_land = land
	_green = green


# `taken` is world x and z. The batch is flat and draped by its owner.
func block(parent: Node, key: String, lots: Array, taken: Array[Rect2], dirt: Batch) -> void:
	var where: Vector2 = lots[0].rect.get_center()
	var i: int = clampi(_land.xs.bsearch(where.x) - 1, 0, _land.xs.size() - 2)
	var west: float = _land.xs[i] + EDGE
	var east: float = _land.xs[i + 1] - EDGE
	_dirt = dirt
	_dirt.frame = Transform3D.IDENTITY
	_shut = taken.duplicate()
	_walls.clear()
	for wall: Dictionary in _land.patch_at(where.x, where.y).walls:
		var size := Vector2(wall.to - wall.from, 0.0) if wall.along_x else Vector2(0.0, wall.to - wall.from)
		_walls.append(Rect2(Vector2(wall.from, wall.at) if wall.along_x else Vector2(wall.at, wall.from), size).grow(0.9))
	for lot: Dictionary in lots:
		_shut.append(lot.rect.grow(0.5))
	var rows := {}
	for front: String in ["north", "south"]:
		rows[front] = lots.filter(func(lot: Dictionary) -> bool: return lot.front == front)
		rows[front].sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rect.position.x < b.rect.position.x)
	if rows.north.is_empty() or rows.south.is_empty():
		return
	var top := -INF
	var foot := INF
	for lot: Dictionary in rows.north:
		top = maxf(top, lot.rect.end.y)
	for lot: Dictionary in rows.south:
		foot = minf(foot, lot.rect.position.y)
	if foot - top < 9.0:
		return
	_body = StaticBody3D.new()
	_body.name = "Back fences " + key
	_body.collision_layer = Layers.FURNITURE | Layers.HAND_WORLD
	_body.collision_mask = 0
	_rng.seed = hash("lane/" + key)
	var middle := (top + foot) * 0.5
	if lots.all(func(lot: Dictionary) -> bool: return lot.kind == "warehouse"):
		_meadow(Rect2(west, top + 1.5, east - west, foot - top - 3.0))
	else:
		_lane(west, east, middle)
		for front: String in rows:
			var row: Array = rows[front]
			for n in row.size():
				var lot: Dictionary = row[n]
				var left: float = west if n == 0 else (row[n - 1].rect.end.x + lot.rect.position.x) * 0.5
				var right: float = east if n == row.size() - 1 else (lot.rect.end.x + row[n + 1].rect.position.x) * 0.5
				_rng.seed = hash("yard/" + str(lot.id))
				_yard(lot, left, right, middle, 1.0 if front == "north" else -1.0, n == row.size() - 1)
	if _body.get_child_count() > 0:
		parent.add_child(_body)
	else:
		_body.free()


# `out` is +1 where the garden runs south from the house.
func _yard(lot: Dictionary, left: float, right: float, middle: float, out: float, last: bool) -> void:
	var home: bool = lot.kind in ["house", "apartment"]
	var wall: float = lot.rect.end.y if out > 0.0 else lot.rect.position.y
	var back := middle - out * LANE
	var deep := absf(back - wall)
	var wide := right - left
	if deep < 3.5:
		return
	var gate := clampf(lot.rect.get_center().x + _rng.randf_range(-2.0, 2.0), left + 2.0, right - 2.0)
	var style: StringName = FENCES[_rng.randi() % FENCES.size()] if home else &"board"
	# A shop's yard is shut on the lane side. A few people never fence at all.
	var open := home and _rng.randf() < 0.18
	if not open:
		if home:
			_fence(style, Vector2(left, back), Vector2(gate - GATE * 0.5, back))
			_fence(style, Vector2(gate + GATE * 0.5, back), Vector2(right, back))
		else:
			_fence(style, Vector2(left, back), Vector2(right, back))
	# The west side is this garden's own fence. The last one along closes the row beside the street.
	var side: StringName = FENCES[_rng.randi() % FENCES.size()]
	_fence(side, Vector2(left, wall + out * 0.9), Vector2(left, back))
	if last:
		_fence(&"hedge" if _rng.randf() < 0.5 else side, Vector2(right, wall + out * 0.9), Vector2(right, back))
	# Patches where the grass grows thicker, or the sun has dried it.
	for k in 2:
		_patch(Vector2(_rng.randf_range(left + 2.0, right - 2.0), wall + out * _rng.randf_range(2.0, deep - 1.0)),
				_rng.randf_range(1.6, 3.2), LUSH if k == 0 else SUNNY)
	if not home:
		# A slab outside the back door for deliveries.
		_slab(Rect2(Vector2(lot.rect.position.x + 1.0, minf(wall, wall + out * 3.2)), Vector2(lot.rect.size.x - 2.0, 3.2)))
	else:
		var door := Vector2(lot.rect.get_center().x, wall + out * 0.2)
		var way: Array[Vector2] = [door, Vector2(lerpf(door.x, gate, 0.35) + _rng.randf_range(-0.8, 0.8), wall + out * deep * 0.5),
				Vector2(gate, back), Vector2(gate + 0.5, middle)]
		_path(way, 0.62)
		# Keep the way through clear of everything that follows.
		for n in way.size() - 1:
			_shut.append(Rect2(way[n], Vector2.ZERO).expand(way[n + 1]).grow(0.5))
	var hand := 1.0 if _rng.randf() < 0.5 else -1.0       # which side the shade tree stands on
	var corner := Vector2((right if hand > 0.0 else left) - hand * 3.1, back - out * 2.9)
	var shade: StringName = [&"oak", &"oak", &"maple", &"willow", &"birch", &"pine"][_rng.randi() % 6] if home \
			else [&"poplar", &"pine", &"maple"][_rng.randi() % 3]
	_tree(shade, corner, _rng.randf_range(0.95, 1.28))
	if wide > 14.0 and deep > 9.0:
		_tree([&"blossom", &"birch", &"blossom", &"maple"][_rng.randi() % 4], Vector2((left if hand > 0.0 else right) + hand * 2.6, wall + out * 4.2), _rng.randf_range(0.8, 1.05))
	if not home:
		# Nobody gardens behind a shop. Trees were planted along the back fence once, and what the
		# mower misses under them has gone to seed.
		for k in 3:
			var row := lerpf(left + 3.0, right - 3.0, (k + _rng.randf_range(0.3, 0.7)) / 3.0)
			_tree([&"maple", &"birch", &"poplar", &"oak"][_rng.randi() % 4], Vector2(row, back - out * _rng.randf_range(2.0, 3.4)), _rng.randf_range(0.75, 1.0))
		_wild(Rect2(Vector2(left + 0.6, minf(back, back - out * 4.0)), Vector2(wide - 1.2, 4.0)), int(wide * 1.3))
	else:
		_pastime(Vector2((left if hand > 0.0 else right) + hand * 2.7, back - out * 1.9), out, hand)
	# Bushes soften the corners where fences meet.
	for spot: Vector2 in [Vector2(left + 0.8, back - out * 0.8), Vector2(right - 0.8, back - out * 0.8),
			Vector2(left + 0.75, back - out * deep * 0.45), Vector2(gate + 1.25, back - out * 0.7)]:
		if _rng.randf() < 0.75:
			_bush([&"shrub", &"bloom_shrub", &"rose"][_rng.randi() % 3], spot, _rng.randf_range(0.8, 1.35))
	_fringe(Vector2(left, back - out * 0.35), Vector2(right, back - out * 0.35))
	_fringe(Vector2(left + 0.4, wall + out), Vector2(left + 0.4, back))
	_fringe(Vector2(right - 0.4, wall + out), Vector2(right - 0.4, back))


# What this family does with its garden.
func _pastime(at: Vector2, out: float, hand: float) -> void:
	var turn := 0.0 if out < 0.0 else PI      # its front faces the house
	match _rng.randi() % 5:
		0:
			if _claim(at, Vector2(1.6, 1.3)):
				# On a slope the shed stands level on its uphill edge.
				var y := -INF
				for u: float in [-1.0, 1.0]:
					for v: float in [-0.8, 0.8]:
						y = maxf(y, _land.height(at.x + u, at.y + v))
				_green.add(&"shed", Vector3(at.x, _land.G + y, at.y), turn, 1.0, _rng.randi())
				_box(Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, _land.G + y + 1.0, at.y)), Vector3(2.3, 2.4, 1.8))
		1:
			for k in 2:
				var bed := at + Vector2(0, -out * 2.5 * k)
				if _claim(bed, Vector2(1.7, 1.15)):
					_grow(&"vegetables", bed, turn, 1.0)
					_box(Transform3D(Basis.IDENTITY, _stand(bed) + Vector3.UP * 0.1), Vector3(3.1, 0.3, 2.0))
		2:
			# A little orchard. The grass under it is never cut.
			for k in 3:
				_tree(&"blossom", at + Vector2(hand * 0.4 * (k % 2), -out * 3.6 * k), 0.62)
			_wild(Rect2(at - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), 14)
		3:
			var kind: StringName = [&"rose", &"lavender", &"tulip"][_rng.randi() % 3]
			for k in 7:
				_grow(kind, at + Vector2(-2.1 + 0.7 * k, 0.6 * out), k * 1.7, 0.85 if kind == &"rose" else 1.3)
			_grow(&"leaves", at + Vector2(0, -out * 1.8), hand, 1.1)
		4:
			_wild(Rect2(at - Vector2(2.4, 2.0), Vector2(4.8, 4.0)), 22)
			_grow(&"leaves", at + Vector2(0, -out * 1.2), hand, 1.2)


# The lane is walked every day and mown by nobody.
func _lane(west: float, east: float, middle: float) -> void:
	var way: Array[Vector2] = []
	var x := west - 2.6
	while x < east + 2.6:
		way.append(Vector2(x, middle + _rng.randf_range(-0.35, 0.35)))
		x += 5.0
	way.append(Vector2(east + 2.6, middle))
	_path(way, 0.8)
	x = west
	while x < east:
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var at := Vector2(x, middle + side * _rng.randf_range(0.75, 1.2))
		_grow([&"tuft", &"tuft", &"daisy", &"tuft", &"lavender", &"tulip"][_rng.randi() % 6], at, x, _rng.randf_range(0.9, 1.35))
		x += _rng.randf_range(0.5, 1.2)


func _meadow(plot: Rect2) -> void:
	for k in 9:
		_patch(_within(plot, 2.0), _rng.randf_range(2.0, 4.4), LUSH if k % 2 else SUNNY)
	var way: Array[Vector2] = []
	for k in 8:
		way.append(Vector2(lerpf(plot.position.x - 2.6, plot.end.x + 2.6, k / 7.0), plot.get_center().y + _rng.randf_range(-1.8, 1.8)))
	_path(way, 0.7)
	for n in way.size() - 1:
		_shut.append(Rect2(way[n], Vector2.ZERO).expand(way[n + 1]).grow(0.3))
	# A copse is a tight group with one tree apart from it. Evenly spread trees would read as an orchard.
	var kinds: Array = [[&"birch", &"birch", &"pine"], [&"maple", &"oak", &"birch"], [&"pine", &"pine", &"maple"]][_rng.randi() % 3]
	for copse in 2:
		var heart := Vector2(lerpf(plot.position.x, plot.end.x, 0.22 + 0.5 * copse + _rng.randf_range(-0.06, 0.1)), plot.get_center().y)
		for k in 6:
			var size := _rng.randf_range(0.8, 1.15)
			for go in 6:      # the path or another tree may be in the way
				# Any way round the heart. With one turn from tree to tree every copse in town was the same one.
				var at := heart + Vector2.RIGHT.rotated(_rng.randf() * TAU) * (1.1 + 1.55 * sqrt(k)) * Vector2(1.5, 0.72)
				if _tree(kinds[k % 3], at, size):
					break
		for k in 5:
			_bush(&"shrub", heart + Vector2.RIGHT.rotated(_rng.randf() * TAU) * _rng.randf_range(2.5, 6.0), _rng.randf_range(0.9, 1.5))
	_wild(plot, int(plot.get_area() * 0.30))


# Tall grass with drifts of the same flower, never an even mixture.
func _wild(plot: Rect2, count: int) -> void:
	var drift: StringName = &"daisy"
	for k in count:
		if k % 9 == 0:
			drift = [&"daisy", &"lavender", &"tulip", &"daisy"][_rng.randi() % 4]
		_grow(&"tuft" if k % 3 else drift, _within(plot, 0.3), k * 1.3, _rng.randf_range(0.9, 1.35))


# The mower never quite reaches the foot of a fence.
func _fringe(from: Vector2, to: Vector2) -> void:
	var length := from.distance_to(to)
	var s := _rng.randf() * 0.8
	while s < length:
		var at := from.lerp(to, s / length) + Vector2(_rng.randf_range(-0.12, 0.12), _rng.randf_range(-0.12, 0.12))
		_grow(&"tuft" if _rng.randf() < 0.82 else &"daisy", at, s * 2.0, _rng.randf_range(0.8, 1.35))
		s += _rng.randf_range(0.35, 1.5)


# --- placing ---------------------------------------------------------------------------------------

func _within(plot: Rect2, inset: float) -> Vector2:
	return Vector2(_rng.randf_range(plot.position.x + inset, plot.end.x - inset), _rng.randf_range(plot.position.y + inset, plot.end.y - inset))


func _stand(at: Vector2) -> Vector3:
	return Vector3(at.x, _land.G + _land.height(at.x, at.y), at.y)


func _free(area: Rect2) -> bool:
	for zone in _shut:
		if zone.intersects(area):
			return false
	return true


func _claim(at: Vector2, half: Vector2) -> bool:
	var area := Rect2(at - half, half * 2.0)
	if not _free(area):
		return false
	_shut.append(area)
	return true


func _grow(kind: StringName, at: Vector2, yaw: float, size: float) -> void:
	var seed := _rng.randi()
	if kind == &"vegetables" or _free(Rect2(at, Vector2.ZERO).grow(0.08)):
		_green.add(kind, _stand(at), yaw, size, seed)


func _bush(kind: StringName, at: Vector2, size: float) -> void:
	var seed := _rng.randi()
	if _claim(at, Vector2.ONE * 0.45 * size):
		_green.add(kind, _stand(at), seed % 6, size, seed)


# True when there was room for it.
func _tree(kind: StringName, at: Vector2, size: float) -> bool:
	var seed := _rng.randi()
	var plant := Flora.tree(kind, seed, size)
	# The crown may lean over a fence but never into a wall, and the trunk needs its own ground.
	for zone in _shut:
		if zone.grow(minf(plant.canopy - 0.9, 2.2) if zone.size.x > 5.0 and zone.size.y > 5.0 else 0.4).has_point(at):
			return false
	if _walls.any(func(wall: Rect2) -> bool: return wall.has_point(at)):
		return false
	_shut.append(Rect2(at, Vector2.ZERO).grow(plant.canopy * 0.8 if kind == &"pine" else 0.8))
	var foot := _stand(at)
	_green.add(kind, foot, seed % 6, size, seed)
	_box(Transform3D(Basis.IDENTITY, foot + Vector3.UP * 1.25), Vector3(plant.trunk * 1.7, 2.6, plant.trunk * 1.7))
	return true


# Two metres at a time. Each piece leans along the slope while its posts stay upright.
func _fence(kind: StringName, from: Vector2, to: Vector2) -> void:
	var length := from.distance_to(to)
	if length < 1.2:
		return
	var step := 0.95 if kind == &"hedge" else 2.0
	var count := maxi(1, roundi(length / step))
	var tall: float = {&"board": 1.7, &"picket": 0.95, &"rail": 0.9, &"hedge": 1.25}[kind]
	var across := (to - from) / length
	var run := absi(hash([kind, from]))     # one number for the whole run, so it is one colour
	for k in count:
		var a := from.lerp(to, float(k) / count)
		var b := from.lerp(to, float(k + 1) / count)
		var area := Rect2(a, Vector2.ZERO).expand(b).grow(0.1)
		if not _free(area):
			continue
		var p := _stand(a)
		var q := _stand(b)
		var lean := Basis(Vector3(across.x, (q.y - p.y) / a.distance_to(b), across.y), Vector3.UP, Vector3(-across.y, 0, across.x))
		var high := 1.0
		if kind == &"hedge":
			high = tall / 0.86
		_green.add(kind, (p + q) * 0.5, 0.0, 1.0, run, Vector3(a.distance_to(b) / (1.0 if kind == &"hedge" else 2.0), high, 1.0 if kind != &"hedge" else 1.25), lean)
		if kind != &"hedge" or k % 2 == 0:
			var flat := Basis(Vector3(across.x, 0, across.y), Vector3.UP, Vector3(-across.y, 0, across.x))
			_box(Transform3D(flat, (p + q) * 0.5 + Vector3.UP * (tall * 0.5 - 0.1)), Vector3(a.distance_to(b) * (2.0 if kind == &"hedge" else 1.0), tall + 0.2, 0.62 if kind == &"hedge" else 0.14))


func _box(at: Transform3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var solid := CollisionShape3D.new()
	solid.shape = shape
	solid.transform = at
	_body.add_child(solid)


# --- marks on the lawn -----------------------------------------------------------------------------

func _path(way: Array[Vector2], width: float) -> void:
	var line := PackedVector2Array()
	for n in way.size() - 1:
		var before := way[maxi(n - 1, 0)]
		var after := way[mini(n + 2, way.size() - 1)]
		# Not finer than a metre: the hill only cuts pieces wider than 0.8 m to fit, and a smaller one would
		# dip under the lawn at a crease.
		var steps := maxi(1, roundi(way[n].distance_to(way[n + 1])))
		for k in steps:
			line.push_back(way[n].cubic_interpolate(way[n + 1], before, after, float(k) / steps))
	line.push_back(way[-1])
	var y: float = _land.G + 0.009
	var last_l := Vector3.ZERO
	var last_r := Vector3.ZERO
	for k in line.size():
		var along := (line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]).normalized()
		var side := along.orthogonal() * width * 0.5
		# Feet wear an uneven edge, and the ends fade to a point.
		var thin := minf(1.0, minf(k, line.size() - 1 - k) * 0.4 + 0.35)
		var l := line[k] + side * thin * (1.0 + 0.2 * sin(k * 1.31))
		var r := line[k] - side * thin * (1.0 + 0.2 * sin(k * 1.13 + 2.0))
		var now_l := Vector3(l.x, y, l.y)
		var now_r := Vector3(r.x, y, r.y)
		if k > 0 and _bare(line[k]) and _bare(line[k - 1]):
			_up(last_l, last_r, now_r, WORN)
			_up(last_l, now_r, now_l, WORN)
		last_l = now_l
		last_r = now_r


func _patch(at: Vector2, reach: float, tint: Color) -> void:
	if not _free(Rect2(at, Vector2.ZERO).grow(reach * 0.8)):
		return
	var phase := _rng.randf() * TAU
	_patches += 1
	var y: float = _land.G + 0.0005 * (_patches % 10)     # neighbours overlap, so each lies on its own level
	var rim := []
	for k in RIM:
		var turn := TAU * k / RIM
		var r := reach * (1.0 + 0.16 * sin(turn * 3.0 + phase) + 0.10 * sin(turn * 5.0 - phase))
		rim.append(Vector3(at.x + cos(turn) * r * 1.35, y, at.y + sin(turn) * r * 0.85))
	for k in RIM:
		_up(Vector3(at.x, y, at.y), rim[k], rim[(k + 1) % RIM], tint)


# Cut into short bays, so it can follow the hill and shows its joints.
func _slab(area: Rect2) -> void:
	_shut.append(area)
	if parks.any(func(park: Rect2) -> bool: return park.grow(1.0).intersects(area)):
		return      # the park's own beds and trees grow up to this wall
	pads.append(area)
	var bays := maxi(1, roundi(area.size.x / 2.4))
	var wide := area.size.x / bays
	var y: float = _land.G + 0.012
	for k in bays:
		var a := Vector3(area.position.x + wide * k + 0.03, y, area.position.y)
		var b := a + Vector3(wide - 0.06, 0, area.size.y)
		_up(a, Vector3(b.x, y, a.z), b, PAVED)
		_up(a, b, Vector3(a.x, y, b.z), PAVED)


# Dirt stops at a wall or a pavement but runs through a gate, where a garden's own things are listed too.
func _bare(at: Vector2) -> bool:
	for zone in _shut:
		if zone.size.x > 5.0 and zone.size.y > 5.0 and zone.has_point(at):
			return false
	return true


func _up(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	if (b - a).cross(c - a).y > 0.0:
		_dirt.face(a, b, c, tint)
	else:
		_dirt.face(a, c, b, tint)
