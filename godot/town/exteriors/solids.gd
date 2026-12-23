extends "res://town/exteriors/batch.gd"
## Rounded parts for props that are seen close up. Every part is a stack of rings
## with shared normals, so a tube looks round without needing many sides. Build a
## prop here once, then stamp it into the batch that draws it.
const Batch := preload("res://town/exteriors/batch.gd")
# Rings that fold by more than about fifty degrees keep a hard edge. A rolled rim
# turns in smaller steps than that and stays round.
const CREASE := .64


# Follow a path with a round section. The profile lists (radius, distance along
# the path) and a Color changes the paint from there on. Distances may run past
# the end or double back, which is how a bell gets its rim and its inside.
func sweep(path: PackedVector3Array, profile: Array, sides: int, squash := Vector2.ONE,
		across := Vector3.ZERO) -> void:
	var marks := PackedFloat32Array([0.0])
	for i in range(1, path.size()):
		marks.push_back(marks[-1] + path[i - 1].distance_to(path[i]))
	var frames := _frames(path, across)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	var last := Vector2.INF
	var widest := 0.0
	var low := INF
	var high := -INF
	for item: Variant in profile:
		if item is Color:
			tint = item
			continue
		var stop: Vector2 = item
		if last != Vector2.INF:
			# The path's own corners need a ring too, or a bend would be cut short.
			var inner := range(1, path.size() - 1)
			if stop.y < last.y:
				inner.reverse()
			for i: int in inner:
				if marks[i] > minf(last.y, stop.y) + .0001 and marks[i] < maxf(last.y, stop.y) - .0001:
					var r := lerpf(last.x, stop.x, (marks[i] - last.y) / (stop.y - last.y))
					rings.push_back(_ring(path[i], frames[i], r * squash, sides))
					tints.push_back(tint)
		var k := 0
		while k < path.size() - 2 and marks[k + 1] < stop.y:
			k += 1
		var t := (stop.y - marks[k]) / (marks[k + 1] - marks[k])
		var pose := Basis(frames[k].get_rotation_quaternion().slerp(
				frames[k + 1].get_rotation_quaternion(), clampf(t, 0, 1)))
		rings.push_back(_ring(path[k].lerp(path[k + 1], t), pose, stop.x * squash, sides))
		tints.push_back(tint)
		widest = maxf(widest, stop.x * maxf(squash.x, squash.y))
		low = minf(low, stop.y)
		high = maxf(high, stop.y)
		last = stop
	# The grain of a leg runs along it. A seat or a drum head is cut flat across.
	var along := path[-1] - path[0]
	skin(rings, tints, along if widest * 2.0 < high - low and along.length() > .001 else frames[0].x)


# Turned on a lathe. Distances in the profile run along the axis from "at".
func turn(at: Vector3, axis: Vector3, profile: Array, sides: int) -> void:
	sweep(PackedVector3Array([at, at + axis.normalized()]), profile, sides)


# A closed tube. Two radii make it a cone.
func pipe(path: PackedVector3Array, start: float, end: float, tint: Color, sides: int) -> void:
	var run := length(path)
	sweep(path, [tint, Vector2.ZERO, Vector2(start, 0), Vector2(end, run), Vector2(0, run)], sides)


func rod(a: Vector3, b: Vector3, r: float, tint: Color, sides := 6) -> void:
	pipe(PackedVector3Array([a, b]), r, r, tint, sides)


# A rod with open ends, for when both are buried in something else.
func strut(a: Vector3, b: Vector3, r: float, tint: Color, sides := 6) -> void:
	turn(a, b - a, [tint, Vector2(r, 0), Vector2(r, a.distance_to(b))], sides)


# A closed hoop. The normal is the line through its middle.
func hoop(at: Vector3, normal: Vector3, reach: float, r: float, tint: Color, steps := 12, sides := 5) -> void:
	var axis := normal.normalized()
	var arm := axis.cross(Vector3.RIGHT if absf(axis.x) < .9 else Vector3.BACK).normalized()
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for j in steps + 1:
		var out := arm.rotated(axis, TAU * j / steps)
		rings.push_back(_ring(at + out * reach, Basis(out, -axis, axis.cross(out)), Vector2(r, r), sides))
		tints.push_back(tint)
	skin(rings, tints)


func ball(at: Vector3, size: Vector3, tint: Color, sides := 10, bands := 5) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for j in bands + 1:
		var tilt := PI * (float(j) / bands - .5)
		var ring := PackedVector3Array()
		for i in sides:
			var a := TAU * i / sides
			ring.push_back(at + size * Vector3(cos(a) * cos(tilt), sin(tilt), -sin(a) * cos(tilt)))
		rings.push_back(ring)
		tints.push_back(tint)
	skin(rings, tints)


# A patch on the floor, dark under a foot and fading out to the floor's own colour.
# It holds furniture down in a room the sun does not reach.
func shade(foot: Vector3, ground: Color) -> void:
	var rim := _points.size()
	turn(foot + Vector3.UP * .002, Vector3.UP, [ground.darkened(.55), Vector2(.055, 0), Vector2.ZERO], 6)
	for i in 6:
		_colors[rim + i] = ground


# Raise a flat outline into a body. Each layer is (how far the edge has moved in,
# height), from the back to the front. Fully in, the edge meets on the spine, a
# line up the middle. Repeat a point in the outline to keep a sharp corner there.
func raise(outline: PackedVector2Array, spine: Vector2, layers: Array) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	for item: Variant in layers:
		if item is Color:
			tint = item
			continue
		var ring := PackedVector3Array()
		for p in outline:
			var q := p.lerp(Vector2(0, clampf(p.y, spine.x, spine.y)), item.x)
			ring.push_back(Vector3(q.x, q.y, item.y))
		rings.push_back(ring)
		tints.push_back(tint)
	var reach := Rect2(outline[0], Vector2.ZERO)
	for p in outline:
		reach = reach.expand(p)
	skin(rings, tints, Vector3.RIGHT if reach.size.x > reach.size.y else Vector3.UP)


# Join rings of equal size. Points run counterclockwise seen from the far end. `grain`: which way it runs.
func skin(rings: Array[PackedVector3Array], tints: PackedColorArray, grain := Vector3.RIGHT) -> void:
	var n := rings[0].size()
	var first := _points.size()
	var walls: Array[PackedVector3Array] = []
	for j in rings.size() - 1:
		var low := rings[j]
		var high := rings[j + 1]
		var wall := PackedVector3Array()
		wall.resize(n)
		for i in n:
			var k := (i + 1) % n
			wall[i] = (high[k] - low[i]).cross(high[i] - low[k])
		walls.push_back(wall)
	var below := 0
	for j in walls.size():
		if j == 0 or tints[j] != tints[j + 1] or _folds(walls[j - 1], walls[j]):
			below = _vertices(rings[j], walls, j, j, tints[j + 1])
		var folds := j + 2 < rings.size() and (tints[j + 1] != tints[j + 2] or _folds(walls[j], walls[j + 1]))
		var above := _vertices(rings[j + 1], walls, j, j if folds else j + 1, tints[j + 1])
		for i in n:
			var k := (i + 1) % n
			_triangle(below + i, below + k, above + k)
			_triangle(below + i, above + k, above + i)
		below = above
	if made and _points.size() > first:
		_piece(first, grain)


# Copy the finished prop into another batch, in that batch's current frame.
func stamp(target: Batch, at := Transform3D.IDENTITY) -> void:
	var pose := target.frame * at
	var first := target._points.size()
	target._points.append_array(pose * _points)
	target._normals.append_array(Transform3D(pose.basis.orthonormalized(), Vector3.ZERO) * _normals)
	target._colors.append_array(_colors)
	for i in _indices:
		target._indices.push_back(first + i)
	if _own:
		# Every copy is cut from another piece of the same stuff.
		var big := absf(pose.basis.get_scale().x)
		var dice := hash(pose.origin)
		var shift := Vector3(dice % 97, dice / 97 % 89, dice / 8633 % 83) * .031
		var own := _own.duplicate()
		own.resize(_points.size() * 4)
		for i in range(0, own.size(), 4):
			if own[i + 3] > 0.0:
				own[i] = own[i] * big + shift.x
				own[i + 1] = own[i + 1] * big + shift.y
				own[i + 2] = own[i + 2] * big + shift.z
		target._own.resize(first * 4)
		target._own.append_array(own)


# Round off the corners of a line of points, as a tube bender would. One radius
# serves every corner, or give one per corner.
static func bend(points: Array, radius: Variant, step := .42) -> PackedVector3Array:
	var path := PackedVector3Array([points[0]])
	for i in range(1, points.size() - 1):
		var corner: Vector3 = points[i]
		var back := corner.direction_to(points[i - 1])
		var on := corner.direction_to(points[i + 1])
		var r: float = radius[i - 1] if radius is Array else radius
		var turn_by := PI - back.angle_to(on)
		if turn_by < .02 or r <= 0:
			path.push_back(corner)
			continue
		var axis := (-back).cross(on).normalized()
		var from := corner + back * r * tan(turn_by * .5)
		var hub := from + axis.cross(-back) * r
		var steps := maxi(1, ceili(turn_by / step))
		for j in steps + 1:
			var p := hub + (from - hub).rotated(axis, turn_by * j / steps)
			if p.distance_to(path[-1]) > .0005:
				path.push_back(p)
	if path[-1].distance_to(points[-1]) > .0005:
		path.push_back(points[-1])
	return path


# A smooth line through every point.
static func flow(points: Array, steps: int) -> PackedVector3Array:
	var path := PackedVector3Array([points[0]])
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var before: Vector3 = points[i - 1] if i > 0 else a * 2 - b
		var after: Vector3 = points[i + 2] if i + 2 < points.size() else b * 2 - a
		for j in range(1, steps + 1):
			path.push_back(a.cubic_interpolate(b, before, after, float(j) / steps))
	return path


# A rectangle with round corners, counterclockwise from the lower right.
static func plate(size: Vector2, radius: float, steps := 3) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for i in 4:
		var hub := (size * .5 - Vector2.ONE * radius) * Vector2(1 if i in [0, 1] else -1, 1 if i in [1, 2] else -1)
		for j in steps + 1:
			outline.push_back(hub + Vector2.from_angle(PI * .5 * (i - 1 + float(j) / steps)) * radius)
	return outline


# Carry one set of axes along the path so the section never twists.
static func _frames(path: PackedVector3Array, across: Vector3) -> Array[Basis]:
	var frames: Array[Basis] = []
	var side := across
	for i in path.size():
		var back := path[i] - path[i - 1] if i > 0 else path[1] - path[0]
		var on := path[i + 1] - path[i] if i + 1 < path.size() else back
		var axis := (back.normalized() + on.normalized()).normalized()
		if side == Vector3.ZERO:
			side = Vector3.RIGHT if absf(axis.x) < .9 else Vector3.BACK
		side = (side - axis * side.dot(axis)).normalized()
		frames.push_back(Basis(side, axis.cross(side), axis))
	return frames


static func length(path: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total


static func _ring(at: Vector3, pose: Basis, r: Vector2, sides: int) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in sides:
		var a := TAU * i / sides
		ring.push_back(at + pose.x * cos(a) * r.x + pose.y * sin(a) * r.y)
	return ring


func _folds(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	for i in a.size():
		if a[i].dot(b[i]) < CREASE * sqrt(a[i].length_squared() * b[i].length_squared()) - 1e-16:
			return true
	return false


# One vertex per point, leaning towards the larger of the walls it joins.
func _vertices(ring: PackedVector3Array, walls: Array[PackedVector3Array], from: int, to: int,
		tint: Color) -> int:
	var first := _points.size()
	var n := ring.size()
	var normals := PackedVector3Array()
	normals.resize(n)
	for j in range(from, mini(to, walls.size() - 1) + 1):
		for i in n:
			normals[i] += walls[j][i] + walls[j][i - 1 if i > 0 else n - 1]
	if ring[0].is_equal_approx(ring[n / 2]) and ring[0].is_equal_approx(ring[n / 4]):
		# The tip of a dome faces straight along its axis.
		var tip := Vector3.ZERO
		for normal in normals:
			tip += normal
		normals.fill(tip)
	else:
		# A repeated point only keeps its edge where the two sides really turn.
		for i in n:
			var k := (i + 1) % n
			if ring[i].is_equal_approx(ring[k]) and normals[i].normalized().dot(normals[k].normalized()) > CREASE:
				normals[i] += normals[k]
				normals[k] = normals[i]
	for i in n:
		_points.push_back(frame * ring[i])
		_normals.push_back((frame.basis * normals[i]).normalized())
		_colors.push_back(tint)
	return first


func _triangle(a: int, b: int, c: int) -> void:
	if (_points[b] - _points[a]).cross(_points[c] - _points[a]).length_squared() < 1e-17:
		return
	_indices.push_back(a)
	_indices.push_back(c)
	_indices.push_back(b)
