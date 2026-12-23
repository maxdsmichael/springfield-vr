## Back gardens in the middle of the blocks.
##
## Each house gets its own strip from its back wall to a lane that runs the length of the block. Its
## fences follow the hill, its gate opens on the lane, and a path is worn from the back door to it.
## One thing in each garden says who lives there. Warehouse blocks have nobody to mow them, so theirs
## is a meadow with a stand of trees.
extends RefCounted

const Flora := preload("res://town/flora/flora.gd")
const Stock := preload("res://town/flora/stock.gd")
const Batch := preload("res://town/exteriors/batch.gd")
const Solids := preload("res://town/exteriors/solids.gd")
const Layers := preload("res://lib/layers.gd")

const EDGE := 8.7            # from a street's centre line to the garden fence beside it
const LANE := 1.5            # half the gap between the two rows of back fences
const GATE := 1.3
const RIM := 64             # corners round a patch of lawn. With half as many you can count them
const WORN := Color("#a89868")
const LUSH := Color("#5c9d50d9")      # the lawn tag, so patches turn with the grass round them
const SUNNY := Color("#7bb962d9")
const PAVED := Color("#acadc1")
const BARN := Color("#b9574a")
const TEAL := Color("#6f9fae")
const OCHRE := Color("#c9a25d")
const SHEDS: Array[Color] = [BARN, TEAL, OCHRE]
const TRIM := Color("#f6ecd6")
const ROOF := Color("#5b4a66")
const PANE := Color("#8fc9f0")
const FOOTING := Color("#9a98a6")
const BRASS := Color("#d8a944")
const IRON := Color("#35344b")
const MADE_SHED := {BARN: "timber", TEAL: "timber", OCHRE: "timber", TRIM: "painted_wood", ROOF: "slate", PANE: "glass", FOOTING: "concrete"}
const MADE_FITTINGS := {BRASS: "brass", IRON: "iron"}      # apart, because brass is a shade of the ochre wall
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
var _town: Node           # holds the sheds
var _sheds := {}          # square of the planter -> [number of its paint, shed] for each shed in it
var _good_sheds := {}     # number of the paint -> mesh
var _rng := RandomNumberGenerator.new()


func _init(land: RefCounted, green: Flora.Planter) -> void:
	_land = land
	_green = green
	var bed := Grown.new()
	bed.grow(&"vegetables", 0, true)
	var mesh: ArrayMesh = Stock.plant(&"vegetables", 0).mesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bed.arrays())
	for plant: Array in [[&"vegetables", 0], [&"shed", 0], [&"shed", 1], [&"shed", 2]]:
		var far := Grown.new()
		far.grow(plant[0], plant[1], false)
		Stock.plant(plant[0], plant[1]).plain = [far.points, far.normals, far.paints, far.uv, far.uv2, Stock._as_points(far.index)]


# `taken` is world x and z. The batch is flat and draped by its owner.
func block(parent: Node, key: String, lots: Array, taken: Array[Rect2], dirt: Batch) -> void:
	var where: Vector2 = lots[0].rect.get_center()
	var i: int = clampi(_land.xs.bsearch(where.x) - 1, 0, _land.xs.size() - 2)
	var west: float = _land.xs[i] + EDGE
	var east: float = _land.xs[i + 1] - EDGE
	_town = parent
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
				var seed := _rng.randi()
				_green.add(&"shed", Vector3(at.x, _land.G + y, at.y), turn, 1.0, seed)
				_put_up(Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, _land.G + y, at.y)), seed)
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
			var at := heart + Vector2.RIGHT.rotated(k * 2.4) * (1.1 + 1.55 * sqrt(k)) * Vector2(1.5, 1.0)
			_tree(kinds[k % 3], at, _rng.randf_range(0.8, 1.15))
		for k in 5:
			_bush(&"shrub", heart + Vector2.RIGHT.rotated(k * 2.4 + 1.0) * _rng.randf_range(2.5, 6.0), _rng.randf_range(0.9, 1.5))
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


func _tree(kind: StringName, at: Vector2, size: float) -> void:
	var seed := _rng.randi()
	var plant := Flora.tree(kind, seed, size)
	# The crown may lean over a fence but never into a wall, and the trunk needs its own ground.
	for zone in _shut:
		if zone.grow(minf(plant.canopy - 0.9, 2.2) if zone.size.x > 5.0 and zone.size.y > 5.0 else 0.4).has_point(at):
			return
	if _walls.any(func(wall: Rect2) -> bool: return wall.has_point(at)):
		return
	_shut.append(Rect2(at, Vector2.ZERO).grow(plant.canopy * 0.8 if kind == &"pine" else 0.8))
	var foot := _stand(at)
	_green.add(kind, foot, seed % 6, size, seed)
	_box(Transform3D(Basis.IDENTITY, foot + Vector3.UP * 1.25), Vector3(plant.trunk * 1.7, 2.6, plant.trunk * 1.7))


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
	var others := _dirt.made
	_dirt.made = {WORN: "soil"}      # a bare colour on flat ground is paving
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
	_dirt.made = others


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


# --- the shed --------------------------------------------------------------------------------------

# foliage.gdshader draws every shed as the plain copy of Grown and gives it a shadow. Near you a good one stands round it.
func _put_up(at: Transform3D, seed: int) -> void:
	var shed := MeshInstance3D.new()
	shed.name = "Shed"
	shed.transform = at
	shed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shed.set_meta(&"no_ink", true)
	shed.visibility_range_end = Stock.DETAIL
	shed.visibility_range_end_margin = 4.0
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		shed.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	_town.add_child(shed)
	# The planter paints all sheds of one square in the colour that most of them have, so these follow it.
	var square := Vector2i((Vector2(at.origin.x, at.origin.z) / Stock.NEAR_CELL).floor())
	var group: Array = _sheds.get_or_add(square, [])
	group.append([posmod(seed, SHEDS.size()), shed])
	var votes := {}
	for one: Array in group:
		votes[one[0]] = votes.get(one[0], 0) + 1
	var most: int = votes.keys()[0]
	for paint: int in votes:
		if votes[paint] > votes[most]:
			most = paint
	if not _good_sheds.has(most):
		_good_sheds[most] = _shed(SHEDS[most]).mesh_with(_town._landscape.outdoors)
	for one: Array in group:
		one[1].mesh = _good_sheds[most]


# Boards on a footing, a door with ledges and a brace, a window, and a roof of shingles. Its door looks along +Z.
static func _shed(paint: Color) -> Solids:
	const LEAN := 0.522      # of the roof
	var b := Solids.new()
	b.made = MADE_SHED
	var trim := TRIM.darkened(0.05)
	b.box(Vector3(0, -0.285, 0), Vector3(2.26, 0.63, 1.76), FOOTING)
	var corners: Array[Vector3] = [Vector3(-1.15, 0.02, 0.9), Vector3(1.15, 0.02, 0.9), Vector3(1.15, 0.02, -0.9), Vector3(-1.15, 0.02, -0.9)]
	var plan := PackedVector3Array()
	for side in 4:
		plan.append_array(_boards(corners[side], corners[(side + 1) % 4], 9 if side % 2 else 12))
	var top := PackedVector3Array()
	for p in plan:
		top.push_back(Vector3(p.x, 2.52 - tan(LEAN) * absf(p.x), p.z))
	_raise(b, plan, top, paint, 42)
	b.edge = 0.010
	for corner in corners:
		b.box(Vector3(corner.x, 0.92, corner.z), Vector3(0.11, 1.88, 0.11), TRIM)
	b.edge = 0.0
	for x: Vector2 in [Vector2(-0.9375, 0.315), Vector2(0.5875, 1.015)]:      # skirting on both sides of the door
		b.box(Vector3(x.x, 0.08, 0.908), Vector3(x.y, 0.12, 0.04), TRIM)
	b.box(Vector3(0, 0.08, -0.908), Vector3(2.19, 0.12, 0.04), TRIM)
	for x: float in [-1.158, 1.158]:
		b.box(Vector3(x, 0.08, 0), Vector3(0.04, 0.12, 1.69), TRIM)
	# The door.
	_frame(b, Vector2(-0.78, 0.03), Vector2(0.08, 1.70), 0.07, 0.958, trim, true)
	b.box(Vector3(-0.35, 0.010, 0.95), Vector3(0.92, 0.045, 0.11), trim)
	plan = _boards(Vector3(-0.712, 0.035, 0.945), Vector3(0.012, 0.035, 0.945), 4)
	plan.append_array([Vector3(0.012, 0.035, 0.90), Vector3(-0.712, 0.035, 0.90)])
	_raise(b, plan, Transform3D(Basis.IDENTITY, Vector3.UP * 1.60) * plan, paint.darkened(0.25), 4)
	b.edge = 0.007
	for y: float in [0.35, 1.25]:
		b.box(Vector3(-0.35, y, 0.957), Vector3(0.69, 0.11, 0.028), trim)
	b.frame = Transform3D(Basis(Vector3.BACK, -0.594), Vector3(-0.35, 0.80, 0.953))
	b.box(Vector3.ZERO, Vector3(0.09, 1.02, 0.022), trim)
	b.frame = Transform3D.IDENTITY
	# The window. Light falls across its pane in two bands.
	_frame(b, Vector2(0.36, 0.99), Vector2(0.88, 1.51), 0.055, 0.945, TRIM)
	b.box(Vector3(0.62, 0.972, 0.945), Vector3(0.61, 0.036, 0.10), TRIM)
	b.edge = 0.0
	b.box(Vector3(0.62, 1.25, 0.917), Vector3(0.022, 0.42, 0.020), TRIM)
	b.box(Vector3(0.62, 1.25, 0.916), Vector3(0.42, 0.022, 0.018), TRIM)
	const LOW: Array[float] = [0.0, 0.09, 0.19, 0.225, 0.265, 0.42]
	const HIGH: Array[float] = [0.0, 0.21, 0.31, 0.345, 0.385, 0.42]
	for i in 5:
		b.face(Vector3(0.41 + LOW[i], 1.04, 0.908), Vector3(0.41 + LOW[i + 1], 1.04, 0.908), Vector3(0.41 + HIGH[i + 1], 1.46, 0.908),
				PANE.lightened(0.45) if i % 2 else PANE, Vector3(0.41 + HIGH[i], 1.46, 0.908))
	# A vent in the gable. Its slats lean out at the foot, so the rain runs off.
	b.turn(Vector3(0, 2.05, 0.895), Vector3.BACK, [TRIM, Vector2(0.126, 0.0), Vector2(0.126, 0.030), Vector2(0.104, 0.036),
			paint.darkened(0.70), Vector2(0.100, 0.012), Vector2(0.0, 0.012)], 20)
	for y: float in [-0.054, 0.0, 0.054]:
		b.frame = Transform3D(Basis(Vector3.RIGHT, -0.6), Vector3(0, 2.05 + y, 0.917))
		b.box(Vector3.ZERO, Vector3(0.20 if y == 0.0 else 0.168, 0.044, 0.009), trim)
	# The roof. In each half x runs down the slope and z along the ridge.
	for half in 2:
		b.frame = Transform3D(Basis(Vector3.UP, PI * half), Vector3.ZERO) * Transform3D(Basis(Vector3.BACK, -LEAN), Vector3(0.61, 2.20, 0))
		b.box(Vector3(0.0425, -0.022, 0), Vector3(1.485, 0.045, 2.10), ROOF.darkened(0.35))
		b.box(Vector3(0.775, -0.058, 0), Vector3(0.026, 0.088, 2.06), trim)
		for course in 5:
			for n in 8 + course % 2:
				_shingle(b, 0.80 - 0.30 * course, -1.09 + 0.2725 * (n - 0.5 * (course % 2)), hash(course * 31 + n * 7 + half * 101))
	b.frame = Transform3D.IDENTITY
	var up := func(x: float, off: float) -> float:      # how high the roof is there, `off` metres above its boards
		return 2.5508 + off / cos(LEAN) - tan(LEAN) * absf(x)
	for end: float in [-1.066, 1.066]:      # a board along each gable, mitred at the top
		var rings: Array[PackedVector3Array] = []
		for stop: Vector2 in [Vector2(-1.273, 0), Vector2(-1.273, 1), Vector2(0, 1), Vector2(1.273, 1), Vector2(1.273, 0)]:
			var ring := PackedVector3Array()
			for p in Solids.plate(Vector2(0.034, 0.125), 0.009, 1):
				ring.push_back(Vector3(stop.x, up.call(stop.x, -0.066 - p.y * stop.y), end + p.x * stop.y))
			rings.push_back(ring)
		b.skin(rings, PackedColorArray([TRIM, TRIM, TRIM, TRIM, TRIM]))
	const FOLD: Array[float] = [-0.128, -0.022, 0.022, 0.128]
	for k in 7:      # shingles folded over the ridge, each a little over the one before it
		var z := 1.10 - 0.315 * k
		var tint := ROOF.darkened(0.06 + 0.05 * (k * 5 % 3))
		var near := PackedVector3Array()
		var far := PackedVector3Array()
		for x in FOLD:
			near.push_back(Vector3(x, up.call(x, 0.050), z))
			far.push_back(Vector3(x, up.call(x, 0.030), z - 0.34))
		var thick := Vector3.UP * 0.024
		for i in 3:
			b.face(near[i], near[i + 1], far[i + 1], tint, far[i])
			b.face(near[i] - thick, near[i + 1] - thick, near[i + 1], tint, near[i])
		b.face(near[3] - thick, far[3] - thick, far[3], tint, near[3])
		b.face(far[0] - thick, near[0] - thick, near[0], tint, far[0])
	_fittings(b)
	return b


# Iron straps on the ledges of the door, and a brass handle with a latch for the thumb.
static func _fittings(b: Solids) -> void:
	b.made = MADE_FITTINGS
	var strap := PackedVector2Array([Vector2(0.021, 0), Vector2(0.014, 0.225), Vector2(0.022, 0.250), Vector2(0.022, 0.270), Vector2(0.013, 0.290),
			Vector2(-0.013, 0.290), Vector2(-0.022, 0.270), Vector2(-0.022, 0.250), Vector2(-0.014, 0.225), Vector2(-0.021, 0)])
	for y: float in [0.35, 1.25]:
		b.frame = Transform3D(Basis(Vector3.DOWN, Vector3.RIGHT, Vector3.BACK), Vector3(-0.705, y, 0.970))
		b.raise(strap, Vector2(0.02, 0.27), [IRON, Vector2(0, 0), Vector2(0, 0.0045), Vector2(0.16, 0.007), Vector2(1, 0.007)])
		for along: float in [0.075, 0.258]:
			b.turn(Vector3(0, along, 0.0065), Vector3.BACK, [IRON.lightened(0.12), Vector2(0.0090, 0), Vector2(0.0068, 0.004), Vector2(0, 0.0055)], 8)
		b.frame = Transform3D(Basis.IDENTITY, Vector3(-0.712, y, 0.966))
		b.rod(Vector3.DOWN * 0.045, Vector3.UP * 0.045, 0.011, IRON, 9)
	b.frame = Transform3D(Basis.IDENTITY, Vector3(-0.07, 0.82, 0.945))
	b.raise(Solids.plate(Vector2(0.046, 0.185), 0.022, 3), Vector2(-0.07, 0.07), [BRASS, Vector2(0, 0), Vector2(0, 0.003), Vector2(0.12, 0.005), Vector2(1, 0.005)])
	b.pipe(Solids.bend([Vector3(0, -0.058, 0.002), Vector3(0, -0.058, 0.040), Vector3(0, 0.050, 0.040), Vector3(0, 0.050, 0.002)], 0.022, 0.55),
			0.0068, 0.0068, BRASS, 8)
	b.ball(Vector3(0, 0.076, 0.009), Vector3(0.013, 0.007, 0.015), BRASS, 8, 4)
	b.frame = Transform3D.IDENTITY


# One shingle. `tail` is its lower edge. It lies on the row below, so it is higher there than at its head.
static func _shingle(b: Solids, tail: float, z: float, dice: int) -> void:
	var a := maxf(z, -1.09) + 0.004
	var c := minf(z + 0.2725, 1.09) - 0.004
	var head := maxf(tail - 0.33, -0.70)
	tail += 0.009 * (dice % 3 - 1)
	var shade := dice / 3 % 4
	var tint := ROOF.lightened(0.07) if shade == 0 else ROOF.darkened(0.045 * (shade - 1))
	b.face(Vector3(head, 0.006, c), Vector3(tail - 0.012, 0.036, c), Vector3(tail - 0.012, 0.036, a), tint, Vector3(head, 0.006, a))
	b.face(Vector3(tail - 0.012, 0.036, c), Vector3(tail, 0.027, c), Vector3(tail, 0.027, a), tint, Vector3(tail - 0.012, 0.036, a))
	b.face(Vector3(tail, 0.027, c), Vector3(tail, 0.0, c), Vector3(tail, 0.0, a), tint, Vector3(tail, 0.027, a))
	if c > 1.08:
		b.face(Vector3(head, 0.0, c), Vector3(tail, 0.0, c), Vector3(tail - 0.006, 0.033, c), tint, Vector3(head, 0.006, c))
	if a < -1.08:
		b.face(Vector3(tail, 0.0, a), Vector3(head, 0.0, a), Vector3(head, 0.006, a), tint, Vector3(tail - 0.006, 0.033, a))


# Boards side by side from `a` to `b`, seen from above, with a groove between each two. Five points a board, and the first
# one lies in the groove. The way out is on the right.
static func _boards(a: Vector3, b: Vector3, count: int) -> PackedVector3Array:
	var line := PackedVector3Array()
	var step := (b - a) / count
	var cut := step.normalized() * 0.008
	for k in count:
		var at := a + step * k
		line.append_array([at - cut.cross(Vector3.UP) * 1.6, at + cut, at + cut, at + step - cut, at + step - cut])
	return line


# Raises that line. Its first `count` boards are cut from different wood, and the groove beside each is dark.
static func _raise(b: Solids, plan: PackedVector3Array, top: PackedVector3Array, paint: Color, count: int) -> void:
	var first := b._points.size()
	b.skin([plan, top], PackedColorArray([paint, paint]), Vector3.UP)
	for i in range(first, b._points.size()):
		var n := (i - first) % plan.size()
		if n >= count * 5:
			continue
		var dice := hash(n / 5 + count)
		b._colors[i] = paint.darkened(0.42 if n % 5 == 0 else 0.018 * (dice % 5))
		if b._own:
			b._own[i * 4] += dice % 97 * 0.031
			b._own[i * 4 + 1] += dice / 97 % 89 * 0.031


# Boards round an opening, mitred at the corners. `front` is how far out they come. An open one has none at its foot.
static func _frame(b: Solids, low: Vector2, high: Vector2, wide: float, front: float, tint: Color, open := false) -> void:
	const SOFT := 0.007
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for n in (4 if open else 5):
		var way := Vector2(1 if n % 4 < 2 else -1, 1 if n % 4 in [1, 2] else -1)
		var corner := Vector2(high.x if way.x > 0.0 else low.x, high.y if way.y > 0.0 else low.y)
		if open and way.y < 0.0:
			way.y = 0.0
		var ring := PackedVector3Array()
		for p: Vector2 in [Vector2(0, front - SOFT), Vector2(0, 0.89), Vector2(wide, 0.89), Vector2(wide, front - SOFT), Vector2(wide - SOFT, front), Vector2(SOFT, front)]:
			ring.push_back(Vector3(corner.x - way.x * p.x, corner.y - way.y * p.x, p.y))
		rings.push_back(ring)
		tints.push_back(tint)
	b.skin(rings, tints)


# --- the kitchen garden ------------------------------------------------------------------------------

# Cabbages, tomatoes on canes and carrots in a frame of boards, and what is seen of a shed from far away.
# foliage.gdshader draws them, and growth.gd says how.
class Grown extends "res://town/flora/growth.gd":
	const WOOD := Color("#9c5a38")
	const SOIL := Color("#5a3b2c")
	const CABBAGE := Color("#7cc05e")
	const HEART := Color("#a5d97e")
	const RIPE := Color("#df3c30")
	const CARROT := Color("#ef8a3c")

	var detail := 0      # 0 is the far copy, 1 the Quest and 2 the PC

	# Boards are drawn at every distance, so these lie a little inside the good shed.
	func _shed(variant: int) -> void:
		var wall: Color = SHEDS[variant]
		var trim := TRIM.darkened(0.05)
		_slab(Vector3(0, -0.29, 0), Vector3(2.22, 0.60, 1.72), FOOTING)
		_slab(Vector3(0, 0.94, 0), Vector3(2.26, 1.82, 1.76), wall)
		for x: float in [-1.15, 1.15]:
			for z: float in [-0.9, 0.9]:
				_slab(Vector3(x, 0.92, z), Vector3(0.08, 1.84, 0.08), TRIM)
		_slab(Vector3(-0.35, 0.86, 0.89), Vector3(0.83, 1.64, 0.05), trim)
		_slab(Vector3(-0.35, 0.81, 0.90), Vector3(0.70, 1.54, 0.06), wall.darkened(0.25))
		_slab(Vector3(0.62, 1.25, 0.88), Vector3(0.49, 0.49, 0.03), TRIM)
		_slab(Vector3(0.62, 1.25, 0.89), Vector3(0.40, 0.40, 0.03), PANE)
		wall.a = BARK
		for way: float in [-1.0, 1.0]:
			var a := _point(Vector3(-1.13 * way, 1.85, 0.88 * way), Vector3.BACK * way, wall, Vector2.ZERO, 0.5)
			_point(Vector3(1.13 * way, 1.85, 0.88 * way), Vector3.BACK * way, wall, Vector2.ZERO, 0.5)
			_point(Vector3(0, 2.50, 0.88 * way), Vector3.BACK * way, wall, Vector2.ZERO, 0.5)
			index.append_array([a, a + 2, a + 1])
			var first := points.size()
			_slab(Vector3(0.045, -0.022, 0), Vector3(1.47, 0.036, 2.09), ROOF)
			for end: float in [-1.066, 1.066]:
				_slab(Vector3(0.032, -0.066, end), Vector3(1.464, 0.10, 0.022), TRIM)
			var tilt := Transform3D(Basis(Vector3.UP, PI * (0.5 - 0.5 * way)), Vector3.ZERO) * Transform3D(Basis(Vector3.BACK, -0.522), Vector3(0.61, 2.20, 0))
			for i in range(first, points.size()):
				points[i] = tilt * points[i]
				normals[i] = tilt.basis * normals[i]
		for i in uv.size():
			uv[i].x = -2.0      # the shader stains fences, and a shed has its own paint

	func _vegetables(_variant: int) -> void:
		trunk = 0.0
		detail = 0 if not fine else 2 if Stuff.on() else 1
		if fine:
			_bed()
		else:
			_slab(Vector3.ZERO, Vector3(3.0, 0.17, 1.9), SOIL)
			for way: float in [-1.0, 1.0]:
				_slab(Vector3(0, 0.03, 0.98 * way), Vector3(3.06, 0.32, 0.04), WOOD, SAWN)
				_slab(Vector3(1.54 * way, 0.03, 0), Vector3(0.04, 0.32, 1.9), WOOD.darkened(0.08), SAWN)
		for k in 6:
			_cabbage(Vector3(-1.2 + 0.48 * k, 0.145, 0.62), k)
			_tomato(Vector3(-1.2 + 0.48 * k, 0.14, 0), k)
		for k in 8:
			_carrot(Vector3(-1.25 + 0.36 * k, 0.14, -0.62), k)

	# Two boards on each side between posts, round soil that was raked into three ridges.
	func _bed() -> void:
		const LOWER: Array[Vector2] = [Vector2(0.022, -0.13), Vector2(0.030, -0.122), Vector2(0.030, 0.042), Vector2(0.022, 0.050)]
		const UPPER: Array[Vector2] = [Vector2(0.028, 0.054), Vector2(0.038, 0.064), Vector2(0.038, 0.220), Vector2(0.028, 0.230),
				Vector2(-0.024, 0.230), Vector2(-0.034, 0.220), Vector2(-0.034, 0.10)]
		for side in 4:
			var out := Vector3.BACK.rotated(Vector3.UP, side * PI / 2)
			var along := Vector3.UP.cross(out)
			var reach := out * (1.54 if side % 2 else 0.98)
			var half := along * (0.94 if side % 2 else 1.50)
			var paint := WOOD.darkened(0.08) if side % 2 else WOOD
			for board: Array[Vector2] in [LOWER, UPPER]:
				for i in board.size() - 1:
					var low := reach + out * board[i].x + Vector3.UP * board[i].y
					var high := reach + out * board[i + 1].x + Vector3.UP * board[i + 1].y
					_side([low - half, low + half, high + half, high - half], along, paint.darkened(0.06) if board == LOWER else paint)
		for x: float in [-1.54, 1.54]:
			for z: float in [-0.98, 0.98]:
				var at := Vector3(x, 0, z)
				for side in 4:
					var out := Vector3.BACK.rotated(Vector3.UP, side * PI / 2)
					var along := Vector3.UP.cross(out)
					var high := at + out * 0.055 + Vector3.UP * 0.250
					var rim := at + out * 0.040 + Vector3.UP * 0.268
					_side([high - along * 0.055 - Vector3.UP * 0.38, high + along * 0.055 - Vector3.UP * 0.38, high + along * 0.055, high - along * 0.055],
							Vector3.UP, WOOD.darkened(0.16))
					_side([high - along * 0.055, high + along * 0.055, rim + along * 0.040, rim - along * 0.040], along, WOOD.darkened(0.10))
				at.y = 0.268
				_side([at + Vector3(-0.04, 0, 0.04), at + Vector3(0.04, 0, 0.04), at + Vector3(0.04, 0, -0.04), at + Vector3(-0.04, 0, -0.04)], Vector3.RIGHT, WOOD.darkened(0.10))
		var first := points.size()
		for j in 13:
			for i in 4:
				var z := -0.93 + 0.155 * j
				var ridge := 0.5 + 0.5 * cos(TAU * z / 0.62)
				var paint := SOIL.darkened(0.30 * (1.0 - ridge))
				paint.a = BARK
				_point(Vector3(-1.5 + i, 0.095 + 0.055 * ridge + 0.007 * sin(i * 2.3 + j), z + 0.018 * sin(i * 1.9)), Vector3(0, 1, 0.45 * sin(TAU * z / 0.62)).normalized(),
						paint, Vector2(-2.0, 0.0), 0.5)
		_weave(first, 13, 4)

	# One side of a board, counter-clockwise from outside. It lies in the middle of a plank of its own, so the shader puts no joint on it.
	func _side(corners: Array[Vector3], grain: Vector3, paint: Color) -> void:
		paint.a = SAWN
		var way := (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
		var over := way.cross(grain)
		var middle := (corners[0] + corners[2]) * 0.5
		var shift := PLANK * (hash(middle) % 400 + 0.5) - over.dot(middle)
		var first := points.size()
		for p in corners:
			_point(p, way, paint, Vector2(-1.0, grain.dot(p)), over.dot(p) + shift)
		index.append_array([first, first + 2, first + 1, first, first + 3, first + 2])

	# A round heart, three leaves that wrap it and five that lie open round it.
	func _cabbage(at: Vector3, k: int) -> void:
		# How far out, how high and half how wide an open leaf is, from its stalk to its tip.
		const OPEN: Array[Vector3] = [Vector3(0.050, 0.008, 0.045), Vector3(0.100, 0.040, 0.086), Vector3(0.150, 0.062, 0.106), Vector3(0.200, 0.064, 0.100),
				Vector3(0.240, 0.044, 0.070), Vector3(0.264, 0.016, 0.026)]
		# How far up the ball, half how far round it and how far off it a leaf that wraps the heart is.
		const WRAP: Array[Vector3] = [Vector3(-0.45, 0.55, 0.004), Vector3(0.15, 1.10, 0.007), Vector3(0.62, 1.05, 0.012), Vector3(1.05, 0.80, 0.024)]
		_dome(at + Vector3.UP * 0.075, Vector3(0.112, 0.120, 0.112), 0.1 if fine else -0.3, [6, 6, 12][detail], 2, HEART, GRASS)
		var paint := CABBAGE
		paint.a = GRASS
		for n in 5:
			var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * n / 5 + k * 1.1)
			var big := 1.0 + 0.10 * sin(n * 2.4 + k)
			var first := points.size()
			for i: int in [[0, 2, 5], [0, 2, 4, 5], [0, 1, 2, 3, 4, 5]][detail]:
				var row := OPEN[i]
				for side: float in [-1.0, 0.0, 1.0]:
					_point(at + (way * row.x + Vector3.UP.cross(way) * row.z * side) * big + Vector3.UP * (row.y + (0.28 * row.z + 0.007 * sin(i * 2.6 + side)) * absf(side)),
							Vector3.UP, paint, Vector2(0.5, row.x), 0.10 + 3.2 * row.x + (0.30 if side == 0.0 else 0.0))
			_weave(first, [3, 4, 6][detail], 3)
		paint = CABBAGE.lerp(HEART, 0.45)
		paint.a = GRASS
		var wide: int = [0, 5, 7][detail]
		for n in (3 if fine else 0):
			var first := points.size()
			for i: int in ([0, 1, 3] if detail == 1 else [0, 1, 2, 3]):
				var row := WRAP[i]
				for j in wide:
					var side := 1.0 - 2.0 * j / (wide - 1)
					var tilt := row.x - 0.18 * side * side * maxf(row.x, 0.0)      # its rim is round
					var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * n / 3 + k * 0.7 + 0.3 + side * row.y) * cos(tilt) + Vector3.UP * sin(tilt)
					_point(at + Vector3.UP * 0.075 + way * (0.115 + row.z + 0.008 * absf(side)), way, paint, Vector2(0.4, 0.1),
							0.36 + 0.42 * row.x + (0.36 if j == wide / 2 else 0.30 * side * side))
			_weave(first, 4 if detail == 2 else 3, wide)

	# A cane with tiers of drooping leaves round it, the young ones on top. The ripe fruit hangs between them.
	func _tomato(at: Vector3, k: int) -> void:
		const TIERS: Array[Vector3] = [Vector3(0.29, 0.245, 0.92), Vector3(0.47, 0.260, 0.78), Vector3(0.65, 0.240, 0.64), Vector3(0.82, 0.200, 0.46), Vector3(0.98, 0.155, 0.30)]
		_stick(at - Vector3.UP * 0.02, at + Vector3(0.012 * sin(k * 2.0), 1.18, 0.012 * cos(k * 3.0)), 0.013 if fine else 0.010, HONEY, [3, 4, 7][detail])
		for n in 5:
			var tier := TIERS[n]      # how high it sits, how long its leaves are and how far they droop
			var count := 5 if detail == 2 and n < 4 else 4
			for j in count:
				var way := Vector3.RIGHT.rotated(Vector3.UP, k * 1.3 + n * 0.63 + TAU * (j + 0.12 * sin(j * 2.4 + n + k)) / count)
				var droop := tier.z + 0.14 * sin(j * 1.9 + n * 2.0 + k)
				_leaf(at + Vector3.UP * tier.x + way * 0.010, way * cos(droop) - Vector3.UP * sin(droop), tier.y * (1.0 + 0.12 * sin(j * 3.1 + k + n)),
						FOREST.lightened(0.025 * n), 0.78 + 0.055 * n)
		for n in (2 if fine else 0):
			var way := Vector3.RIGHT.rotated(Vector3.UP, k * 1.3 + (n + 1) * 0.63 + TAU * (k * (n + 1) + 0.5) / 5)
			_fruit(at + way * 0.128 + Vector3.UP * (0.345 + 0.165 * n), way, 0.050 - 0.005 * n)

	func _fruit(at: Vector3, way: Vector3, r: float) -> void:
		var size := Vector3(r, r * 0.88, r)
		_dome(at, size, -0.92 if detail == 2 else -0.76, [0, 9, 12][detail], [0, 3, 5][detail], RIPE, PETAL)
		var paint := STALK
		paint.a = GRASS
		for j in 5:      # the green star on top of it
			var arm := way.rotated(Vector3.UP, TAU * j / 5 + 0.6) * r
			var first := points.size()
			_point(at + arm.rotated(Vector3.UP, 2.0) * 0.25 + Vector3.UP * r, Vector3.UP, paint, Vector2(0.5, 0.0), 0.45)
			_point(at + arm.rotated(Vector3.UP, -2.0) * 0.25 + Vector3.UP * r, Vector3.UP, paint, Vector2(0.5, 0.0), 0.45)
			_point(at + arm * 0.95 + Vector3.UP * r * 0.62, Vector3.UP, paint, Vector2(0.5, 0.0), 1.0)
			index.append_array([first, first + 2, first + 1])
		if detail < 2:
			return
		paint = RIPE.lightened(0.6)      # the sky in its skin
		paint.a = PETAL
		var spot := points.size()
		for j in 7:
			var out := (way * 0.80 + Vector3.UP * 0.60 + way.cross(Vector3.UP) * 0.24 * cos(TAU * j / 7) + (Vector3.UP * 0.80 - way * 0.60) * 0.13 * sin(TAU * j / 7)).normalized()
			_point(at + out * size * 1.012, Vector3.UP, paint, Vector2(0.5, 0.1), 0.95)
			if j > 1:
				index.append_array([spot, spot + j, spot + j - 1])

	# A leaf with points along its rim, folded along its middle. One half is lighter. It hides what is under it, so it has no back.
	func _leaf(at: Vector3, out: Vector3, size: float, paint: Color, light: float) -> void:
		const FAR: Array[Vector2] = [Vector2.ZERO, Vector2(0.42, 0.34), Vector2(1, 0)]
		const THREE: Array[Vector2] = [Vector2.ZERO, Vector2(0.36, 0.42), Vector2(0.50, 0.18), Vector2(1, 0)]
		const FIVE: Array[Vector2] = [Vector2.ZERO, Vector2(0.19, 0.30), Vector2(0.33, 0.225), Vector2(0.56, 0.36), Vector2(0.65, 0.16), Vector2(1, 0)]
		var edge: Array[Vector2] = [FAR, THREE, FIVE][detail]
		paint.a = GRASS
		var side := out.cross(Vector3.UP).normalized()
		var up := side.cross(out)
		for half: float in [-1.0, 1.0]:
			var first := points.size()
			for n in edge.size():
				var p := edge[n]
				_point(at + (out * p.x + side * p.y * half - up * (0.20 * p.x * p.x + 0.24 * p.y * p.y)) * size, up, paint, Vector2(0.3, p.x),
						(0.15 + 0.75 * p.x + 0.9 * p.y * (1.0 - p.x)) * light * (1.0 if half > 0.0 else 0.80))
				if n > 1:
					index.append_array([first, first + n, first + n - 1] if half > 0.0 else [first, first + n - 1, first + n])

	# Feathery green on an orange shoulder that looks out of the soil.
	func _carrot(at: Vector3, k: int) -> void:
		if fine:
			_dome(at - Vector3.UP * 0.010, Vector3(0.034, 0.036, 0.034), 0.0, [0, 6, 10][detail], 2, CARROT, PETAL)
		for j in (5 if detail == 2 else 4):
			var way := Vector3.RIGHT.rotated(Vector3.UP, j * 1.3 + k)
			if detail == 2:
				_fern(at + way * 0.006 + Vector3.UP * 0.015, way, 0.27 * (1.0 + 0.12 * sin(j * 2.2 + k)))
			else:
				# The far copy has flat soil below these ridges. Its leaves grow out of that, or they would hang over it.
				_blade(at if fine else at - Vector3.UP * 0.07, at + way * 0.1 + Vector3.UP * 0.24, 0.05, STALK)

	# A leaf with three pairs of leaflets and a tip on a rib that bends outwards, seen from both sides.
	func _fern(at: Vector3, way: Vector3, size: float) -> void:
		var paint := STALK
		paint.a = GRASS
		var side := Vector3.UP.cross(way)
		var rib: Array[Vector3] = []
		for t: float in [0.0, 0.26, 0.48, 0.70, 1.0]:
			rib.append(at + (Vector3.UP * (t - 0.20 * t * t) + way * (0.10 * t + 0.46 * t * t)) * size)
		for face: float in [1.0, -1.0]:
			for n in 4:
				for half: float in ([1.0] if n == 3 else [-1.0, 1.0]):
					var tip := rib[4] if n == 3 else rib[n + 1] + (rib[n + 2] - rib[n + 1]) * 0.7 + (side * half * (0.17 - 0.035 * n) + way * 0.04) * size
					var near := rib[3] - side * 0.035 * size if n == 3 else rib[n]
					var far := rib[3] + side * 0.035 * size if n == 3 else rib[n + 1]
					var first := points.size()
					_point(near, Vector3.UP * face, paint, Vector2(0.4, 0.3), (0.25 + 0.16 * n) * (1.0 if face > 0.0 else 0.75))
					_point(far, Vector3.UP * face, paint, Vector2(0.4, 0.4), (0.40 + 0.16 * n) * (1.0 if face > 0.0 else 0.75))
					_point(tip, Vector3.UP * face, paint, Vector2(0.4, 0.6), 1.0 if face > 0.0 else 0.72)
					index.append_array([first, first + 1, first + 2] if half * face > 0.0 else [first, first + 2, first + 1])

	func _stick(a: Vector3, b: Vector3, r: float, paint: Color, sides: int) -> void:
		paint.a = SAWN
		var first := points.size()
		for i in sides + 1:
			var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / sides)
			for end: Vector3 in [a, b]:
				_point(end + out * r, out, paint, Vector2(-2.0, end.y), PLANK * 40.5 + TAU * r * (float(i) / sides - 0.5))
			if i > 0:
				var n := first + i * 2
				index.append_array([n - 2, n - 1, n, n, n - 1, n + 1])
		var tip := _point(b + Vector3.UP * r * 0.35, Vector3.UP, paint, Vector2(-2.0, b.y), PLANK * 40.5)
		for i in sides:
			index.append_array([first + i * 2 + 1, tip, first + i * 2 + 3])

	# The upper part of a ball, from `low` on. Its middle is 0 and its top 1.
	func _dome(at: Vector3, size: Vector3, low: float, sides: int, bands: int, paint: Color, part: float) -> void:
		paint.a = part
		var first := points.size()
		for j in bands + 1:
			var tilt := lerpf(asin(low), PI / 2, float(j) / bands)
			for i in sides:
				var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / sides) * cos(tilt) + Vector3.UP * sin(tilt)
				_point(at + out * size, out, paint, Vector2(0.5, 0.1), 0.6 + 0.35 * float(j) / bands)
				if j > 0:
					var n := first + j * sides + i
					var k := first + j * sides + (i + 1) % sides
					if j < bands:
						index.append_array([n - sides, n, k])
					index.append_array([n - sides, k, k - sides])

	# Joins `rows` of `wide` corners that were just added.
	func _weave(first: int, rows: int, wide: int) -> void:
		for i in range(1, rows):
			for j in range(1, wide):
				var n := first + i * wide + j
				index.append_array([n, n - wide - 1, n - wide, n, n - 1, n - wide - 1])
