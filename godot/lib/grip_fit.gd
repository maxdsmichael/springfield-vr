# Contact between the skinned XR hand and loose things. Sample the four visible
# digits once while building the player. On pickup, first seat the open palm,
# then close each digit up to first contact. Nothing needs checking again as it moves.
extends RefCounted

const CLEARANCE := 0.0018
const SEAT := 0.019   # distance from the centre of the grip to the line of knuckles
const BENDS := 32
const NIPS := 16          # the steps of a pinch, from wide open to shut
const REACHES := 0.05     # metres of reach that the way of the fingers is worth, where a hand takes the edge of a plate
const SLANTS := [0.0, 0.35]                            # radians: how far it may slant along that edge, thumb inward
const ROUND := Vector3(-0.74, -0.69, -0.84)            # and how it is turned round it, as for a page
const ASIDE := 7.0        # radians for each metre: rather slant than take the edge further along
const CLOSE := 0.028      # metres: so near the edge the hand has to be, or something pushed it off,
const OVER := Vector2(0.013, 0.038)   # and so far in over the plate its thumb and its fingers reach, or it does not hold it
const TRIES := 8          # each takes about a millisecond, once for each grab. Mostly the first or the second one is good
var _side: float
var _digits := {}   # finger -> array of skin samples for each bend, in the hand's frame
var _open := PackedVector3Array()
var _flat_thumb: Array[PackedVector3Array] = []
var _flat_open := PackedVector3Array()
var _areas := {}
var _pads := {}
var _pinches := {}         # finger -> the same for a pinch, in NIPS steps
var flat := false
var pinch := false         # the thumb against the first fingers: something small that is fixed (grip_drawn.gd)
var _pad := Vector3.ZERO
var _braced := {}


func prepare(wrap, local: Transform3D, side: float) -> void:
	_side = side
	var model := Hands.model(wrap.hand)
	if not model:
		return
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		return
	var mesh: MeshInstance3D = meshes[0]
	if not mesh.skin or not mesh.mesh:
		return
	var sk: Skeleton3D = wrap.get_skeleton()
	var skin := mesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = skin[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = skin[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = skin[Mesh.ARRAY_WEIGHTS]
	var width := int(bones.size() / points.size())
	var binds := PackedInt32Array()
	for i in mesh.skin.get_bind_count():
		var bone := mesh.skin.get_bind_bone(i)
		if bone < 0:
			bone = sk.find_bone(mesh.skin.get_bind_name(i))
		if bone < 0:
			return
		binds.append(bone)
	var saved := {}
	for finger: String in wrap._poses:
		saved[finger] = wrap._pose_of(finger)
		_digits[finger] = []
		_pinches[finger] = []
	# Keep seams only once. A vertex that spans two joints follows the digit
	# with the greater weight. The wrist is part of the stationary palm.
	var samples := {}
	var unique := {}
	for i in points.size():
		var key := (points[i] * 10000.0).round()
		if unique.has(key):
			continue
		unique[key] = true
		var strongest := i * width
		for k in width:
			if weights[i * width + k] > weights[strongest]:
				strongest = i * width + k
		var name := String(sk.get_bone_name(binds[bones[strongest]])).get_slice("_", 0)
		if name in _digits or name == "Wrist":
			samples[i] = name
	for frame in (BENDS + 1) * 2 + NIPS + 1:
		var step := frame % (BENDS + 1)
		pinch = frame >= (BENDS + 1) * 2
		flat = frame > BENDS and not pinch
		for finger: String in _digits:
			wrap._bend(finger, pinch_curl(float(step) / NIPS) if pinch else float(step) / BENDS, 1.0)
			if not flat:
				(_pinches if pinch else _digits)[finger].append(PackedVector3Array())
		if flat:
			_flat_thumb.append(PackedVector3Array())
		var pose: Array[Transform3D] = []
		for i in binds.size():
			pose.append(local * sk.get_bone_global_pose(binds[i]) * mesh.skin.get_bind_pose(i))
		for i: int in samples:
			if flat and step > 0 and samples[i] != "Thumb":
				continue
			var p := Vector3.ZERO
			for k in range(i * width, (i + 1) * width):
				if weights[k] > 0.0:
					p += (pose[bones[k]] * points[i]) * weights[k]
			if flat:
				if step == 0:
					_flat_open.append(p)
				if samples[i] == "Thumb":
					_flat_thumb[step].append(p)
			elif step == 0 and not pinch:
				_open.append(p)
			if not flat and samples[i] != "Wrist":
				(_pinches if pinch else _digits)[samples[i]][step].append(p)
	flat = false
	pinch = false
	for finger: String in saved:
		wrap._put_back(finger, saved[finger])
		_areas[finger] = _digits[finger].map(_area)
	_areas["spread"] = _flat_thumb.map(_area)
	_areas["flat"] = _area(_flat_open)
	_areas["open"] = _area(_open)
	for finger: String in _digits:
		_pads[finger] = _digits[finger].map(_extremes)
	_pads["spread"] = _flat_thumb.map(_extremes)
	# A hand laid against a broad face always meets the same plane in hand
	# space. Find that contact once, including the reach of the longest digit.
	var across := Vector3.RIGHT * _side
	for p in _flat_open:
		if p.dot(across) < _pad.dot(across):
			_pad = p
	for finger: String in _digits:
		var steps: Array = _flat_thumb if finger == "Thumb" else _digits[finger]
		var last := 0
		for step in range(1, steps.size()):
			var clear := true
			for p: Vector3 in steps[step]:
				if p.dot(across) < _pad.dot(across):
					clear = false
					break
			if not clear:
				break
			last = step
		_braced[finger] = float(last) / BENDS


# How far a pinch is shut, for the pose, given how far it is on its way from wide open. Its open pose is no wider than an egg.
static func pinch_curl(share: float) -> float:
	return lerpf(-0.75, 1.0, share)


func available(thing: Carried) -> bool:
	return not _open.is_empty() and thing.box.has_volume() and thing.body != null


# Use the hull even if its physics is temporarily disabled (a tape in a rack).
# Intersect silhouettes from the sides and diagonals so the shoulder of a bottle and the taper of
# a glass matter. A box needs only the bounds test.
class Surface:
	var bounds: AABB
	var parts: Array[Surface] = []
	var xy: PackedVector2Array
	var xz: PackedVector2Array
	var yz: PackedVector2Array
	var diagonal: PackedVector2Array
	var opposite: PackedVector2Array
	var radius := 0.0
	var sphere := false

	func _init(box: AABB, shape: CollisionShape3D) -> void:
		bounds = box.grow(CLEARANCE)
		if not shape:
			return
		if shape.shape is BoxShape3D:
			var size: Vector3 = shape.shape.size
			bounds = (shape.transform * AABB(-size * 0.5, size)).grow(CLEARANCE)
		elif shape.shape is SphereShape3D:
			sphere = true
			radius = shape.shape.radius + CLEARANCE
			bounds = AABB(shape.position - Vector3.ONE * radius, Vector3.ONE * 2.0 * radius)
		elif shape.shape is CylinderShape3D:
			var half := Vector3(shape.shape.radius, shape.shape.height * 0.5, shape.shape.radius)
			bounds = (shape.transform * AABB(-half, half * 2.0)).grow(CLEARANCE)
			if shape.transform.basis.y.is_equal_approx(Vector3.UP):
				radius = shape.shape.radius + CLEARANCE
		elif shape.shape is ConvexPolygonShape3D:
			var pts: PackedVector3Array = shape.transform * shape.shape.points
			if pts.is_empty():
				return
			var tight := AABB(pts[0], Vector3.ZERO)
			for p in pts:
				tight = tight.expand(p)
			bounds = tight.grow(CLEARANCE)
			var centre := tight.get_center()
			var grow := bounds.size / tight.size.max(Vector3.ONE * 0.0001)
			for point in pts:
				var p := (point - centre) * grow + centre
				xy.append(Vector2(p.x, p.y))
				xz.append(Vector2(p.x, p.z))
				yz.append(Vector2(p.y, p.z))
				diagonal.append(Vector2(p.x + p.z, p.y))
				opposite.append(Vector2(p.x - p.z, p.y))
			xy = Geometry2D.convex_hull(xy)
			xz = Geometry2D.convex_hull(xz)
			yz = Geometry2D.convex_hull(yz)
			diagonal = Geometry2D.convex_hull(diagonal)
			opposite = Geometry2D.convex_hull(opposite)

	func meets(at: Transform3D, skin: PackedVector3Array, area: AABB) -> bool:
		if not parts.is_empty():
			var near := at * area
			for part in parts:
				if near.intersects(part.bounds) and part.meets(at, skin, area):
					return true
			return false
		for p in at * skin:
			if not bounds.has_point(p):
				continue
			if radius > 0.0:
				var d: Vector3 = p - bounds.get_center()
				if not sphere:
					d.y = 0.0
				if d.length_squared() <= radius * radius:
					return true
			elif xy.is_empty() or (Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), xz)
					and Geometry2D.is_point_in_polygon(Vector2(p.x, p.y), xy)
					and Geometry2D.is_point_in_polygon(Vector2(p.y, p.z), yz)
					and Geometry2D.is_point_in_polygon(Vector2(p.x + p.z, p.y), diagonal)
					and Geometry2D.is_point_in_polygon(Vector2(p.x - p.z, p.y), opposite)):
				return true
		return false


# A thin plate that is bent as it likes: the deck of a skateboard. Its box is mostly air, so a hand cannot be fitted to that. The
# behaviour of such a thing makes one of these as it loads, and hangs it on the body as "plate" (behaviours/skateboard.gd).
class Plate:
	var edge: PackedVector3Array    # points close together all the way round it, halfway through its thickness,
	var ups: PackedVector3Array     # which way its upper side faces there,
	var taken: PackedByteArray      # and 1 where a wheel or the like leaves no room for fingers
	var parts: Array[Surface] = []  # thin slices of it, and what else a finger could meet


# A snowball has no rigid body. Seat it against the same skin samples as a
# carried sphere, just below the middle knuckle, in the moving hand's frame.
func ball(radius: float, bends: Dictionary) -> Vector3:
	var normal := Vector3.RIGHT * _side
	var at := Transform3D(Basis.IDENTITY, normal * radius + Vector3(0, -.003, .028))
	if _open.is_empty():
		return -at.origin
	var half := Vector3.ONE * radius
	var surface := Surface.new(AABB(-half, 2 * half), null)
	surface.sphere = true
	surface.radius = radius + CLEARANCE
	flat = false
	return -_seat(at, normal, surface, bends).origin


# A round handle fixed to something: `frame` is its place in the world, and its y runs along the handle.
func handle(frame: Transform3D, radius: float, low: float, high: float, reach: Transform3D, bends: Dictionary) -> Transform3D:
	var box := AABB(Vector3(-radius, low, -radius), Vector3(2 * radius, high - low, 2 * radius))
	var surface := Surface.new(box, null)
	surface.radius = radius + CLEARANCE
	return frame * _wrap(frame.affine_inverse() * reach, box, surface, bends)


func place(thing: Carried, reach: Transform3D, bends: Dictionary) -> Transform3D:
	if thing.body.has_meta(&"plate"):
		return thing.body.global_transform * _pinch(thing.body.get_meta(&"plate"), thing.body.global_transform.affine_inverse() * reach, bends)
	var surface := Surface.new(thing.box, null)
	var parts: Array[Surface] = []
	var parked: CollisionShape3D
	for node in thing.body.get_children():
		if node is CollisionShape3D and node.shape:
			if node.disabled:
				parked = node
			else:
				parts.append(Surface.new(thing.box, node))
	if parts.size() == 1:
		surface = parts[0]
	elif parts.is_empty() and parked:
		surface = Surface.new(thing.box, parked)
	else:
		surface.parts = parts
	var hand := thing.body.global_transform.affine_inverse() * reach
	var box := surface.bounds.grow(-CLEARANCE)
	# A narrow handle can stick out of a much wider prop. Choose the
	# part at the palm when it is clear of the rest, but still check the
	# fingers against every part. Adjacent pieces of a bowl stay together.
	if parts.size() > 1:
		var point := hand * Hands.GRIP
		var nearby: Surface
		for part in parts:
			if point.distance_to(point.clamp(part.bounds.position, part.bounds.end)) > 0.06:
				continue
			if nearby:
				nearby = null
				break
			nearby = part
		if nearby:
			var size := nearby.bounds.size
			var along := size.max_axis_index()
			var width := maxf(size[(along + 1) % 3], size[(along + 2) % 3])
			if width < 0.10 and size[along] > width * 2.5:
				box = nearby.bounds.grow(-CLEARANCE)
	var centre := box.get_center()
	var palm := hand * Hands.GRIP - centre
	var half := box.size * 0.5
	var axes := [0, 1, 2]
	axes.sort_custom(func(a: int, b: int) -> bool: return half[a] < half[b])
	var thin: int = axes[0]
	var wide: int = axes[1]
	var long: int = axes[2]
	var normal := Vector3.ZERO
	var at := Transform3D()
	flat = false
	var edge := wide if half[wide] - absf(palm[wide]) < half[long] - absf(palm[long]) else long
	if thing.grip_pose != Transform3D.IDENTITY:
		# Rest the thumb over the top edge and curl the remaining fingers
		# under the remote. The two hands approach opposite edges.
		normal = Vector3(0, -.78, -.63 * _side).normalized()
		var forward := Vector3.LEFT
		at.basis = Basis(normal * _side, forward, normal.cross(forward) * _side)
		at.origin = centre + Vector3.RIGHT * .049 + normal * .022 + at.basis.z * SEAT
	elif half[thin] < 0.022 and half[wide] > maxf(0.032, half[thin] * 2.5) and half[edge] - absf(palm[edge]) < 0.065:
		# A page or cassette. Fingers underneath, thumb on top, palm on the
		# nearest reachable edge. Keep the hand free to pull it straight out.
		normal[edge] = 1.0 if palm[edge] >= 0 else -1.0
		var up := Vector3.ZERO
		up[thin] = 1.0 if hand.basis.y[thin] >= 0.0 else -1.0
		var along := up.cross(normal)
		flat = true
		var tilt := Vector3(-0.74, -0.69 * _side, -0.84 * _side)
		at.basis = Basis(along, up, normal) * Basis.from_euler(tilt)
		at.origin = centre + normal * half[edge] + along * _along(half, palm, along) - up * (half[thin] * 0.42)
	elif half[wide] < 0.061:
		return thing.body.global_transform * _wrap(hand, box, surface, bends)
	else:
		# For a broad surface lay the palm flat, preserving wrist roll.
		var face := (palm.abs() / half).max_axis_index()
		normal[face] = 1.0 if palm[face] >= 0.0 else -1.0
		if surface.sphere and not palm.is_zero_approx():
			normal = palm.normalized()
		flat = true
		if not surface.xy.is_empty() and half[wide] > 0.085:
			var braced := _brace(thing, hand, box, normal)
			if braced != Transform3D.IDENTITY:
				bends.assign(_braced)
				return thing.body.global_transform * braced
		var out := hand.basis * Vector3(_side, 0, -0.10)
		at.basis = Basis(Quaternion(out.normalized(), normal)) * hand.basis
		var on := palm.clamp(-half, half)
		at.origin = centre + on.slide(normal) + normal * half[face] + at.basis.z.slide(normal) * 0.035
		at = _seat(at, normal, surface, bends)
		# A backrest can catch the heel. Jolt rounds convex corners
		# differently from the mesh, so also check the pads against it.
		if not surface.sphere:
			var heel := Vector3(-0.017 * _side, -0.017, 0.076)
			for i in 5:
				if not thing.touches(thing.body.to_global(at * heel), 0.004):
					break
				at.origin += normal * 0.005
			var shifted := 0
			for finger: String in bends:
				var row: Array = _pads["spread" if finger == "Thumb" else finger]
				for p: Vector3 in row[roundi(bends[finger] * BENDS)]:
					while shifted < 5 and thing.touches(thing.body.to_global(at * p), 0.0005) and thing.touches(thing.body.to_global(at * p + normal * 0.002), 0.0005):
						at.origin += normal * 0.002
						shifted += 1
		return thing.body.global_transform * at
	return thing.body.global_transform * _seat(at, normal, surface, bends)


# The hand closes round the edge of a plate: fingers on one side, the thumb on the other, the edge in between. Which side the
# thumb takes, and how far the hand slants along the edge: whatever turns it least from how the controller is held.
func _pinch(plate: Plate, hand: Transform3D, bends: Dictionary) -> Transform3D:
	var palm := hand * Hands.GRIP
	var fingers := -hand.basis.z
	var count := plate.edge.size()
	var nearest := 0
	var least := INF
	for i in count:
		# The fingers point in over the edge. Pointing out over it from the middle, they reach for the edge behind them.
		var far := palm.distance_to(plate.edge[i]) + REACHES * fingers.dot(_outward(plate, i))
		if far < least:
			least = far
			nearest = i
	var ways := []
	for shift: int in range(-2, 3):   # past a wheel, if one is in the way
		var i := posmod(nearest + shift * 4, count)
		var out := _outward(plate, i)
		for side: float in [1.0, -1.0]:
			var up := plate.ups[i] * side
			for slant: float in SLANTS:
				var basis := Basis(up, slant * _side) * Basis(up.cross(out), up, out) * Basis.from_euler(Vector3(ROUND.x, ROUND.y * _side, ROUND.z * _side))
				var turned := basis.get_rotation_quaternion().angle_to(hand.basis.get_rotation_quaternion())
				ways.append([turned + TAU * plate.taken[i] + ASIDE * plate.edge[i].distance_to(plate.edge[nearest]), i, out, Transform3D(basis, plate.edge[i] - up * .003)])
	ways.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var surface := Surface.new(AABB(), null)
	surface.parts = plate.parts
	flat = true
	var best := Transform3D()
	var most := -INF
	for way: Array in ways.slice(0, TRIES):
		var bent := {}
		var at := _seat(way[3], way[2], surface, bent)
		var over := minf(_over(plate, at * (_pads["spread"][roundi(bent["Thumb"] * BENDS)] as PackedVector3Array)) - OVER.x,
				_over(plate, at * (_pads["Middle"][roundi(bent["Middle"] * BENDS)] as PackedVector3Array)) - OVER.y)
		var holds := minf(0.0, over) + minf(0.0, CLOSE - at.origin.distance_to(plate.edge[way[1]]))
		if holds > most:
			most = holds
			best = at
			bends.assign(bent)
		if holds >= 0.0:
			break
	return best


# How far in over a plate the outermost points of a finger reach: from the edge nearest to them, for that may be round.
func _over(plate: Plate, tips: PackedVector3Array) -> float:
	var most := -INF
	for tip in tips:
		var nearest := 0
		for i in range(0, plate.edge.size(), 3):
			if tip.distance_squared_to(plate.edge[i]) < tip.distance_squared_to(plate.edge[nearest]):
				nearest = i
		most = maxf(most, (plate.edge[nearest] - tip).dot(_outward(plate, nearest)))
	return most


func _outward(plate: Plate, i: int) -> Vector3:
	var count := plate.edge.size()
	return (plate.edge[(i + 1) % count] - plate.edge[(i + count - 1) % count]).cross(plate.ups[i]).normalized()


func _wrap(hand: Transform3D, box: AABB, surface: Surface, bends: Dictionary) -> Transform3D:
	var centre := box.get_center()
	var palm := hand * Hands.GRIP - centre
	var wrist := hand * Hands.PALM - centre
	var half := box.size * 0.5
	var axes := [0, 1, 2]
	axes.sort_custom(func(a: int, b: int) -> bool: return half[a] < half[b])
	var thin: int = axes[0]
	var wide: int = axes[1]
	var long: int = axes[2]
	var normal := Vector3.ZERO
	var at := Transform3D()
	flat = false
	# Wrap across a handle, glass or bottle. Use the side approached, with
	# the thumb on the wrist side and room for the fingertips on the far side.
	# A handle can make a mug wider than it is tall. A round cross
	# section is a better clue than length in that case.
	if half[long] < half[wide] * 1.08 or (half[long] < half[wide] * 1.3 and half[wide] > half[thin] * 1.05):
		long = hand.basis.y.abs().max_axis_index()
	var axis := Vector3.ZERO
	axis[long] = 1.0 if hand.basis.y[long] >= 0.0 else -1.0
	var across := (hand.basis.x * _side).slide(axis)
	var radial := palm.slide(axis)
	if radial.length() < 0.004:
		radial = wrist.slide(axis)
	var toward := radial.normalized()
	var around := toward.cross(axis) * _side
	normal = (toward - around * 0.55 + across * 1.2).normalized()
	if normal.is_zero_approx():
		normal[(long + 1) % 3] = _side
	at.basis = Basis(normal * _side, axis, normal.cross(axis) * _side)
	at.origin = centre + axis * _along(half, palm, axis) + normal * half[wide] + at.basis.z * SEAT
	# A broad handle can catch the open thumb before any finger gets
	# near it. Seat it farther into the fingers or open the thumb wide.
	for i in 2:
		if not surface.meets(at, _digits["Thumb"][0], _areas["Thumb"][0]):
			break
		at.origin += at.basis.z * 0.010
	flat = surface.meets(at, _digits["Thumb"][0], _areas["Thumb"][0])
	return _seat(at, normal, surface, bends)


# A chair back or a sloping cushion can be well inside its enclosing box.
# One ray at the finger pads gives the actual slope. The whole convex hull
# lies behind that plane. Never brace on an intervening shelf or a neighbour.
func _brace(thing: Carried, hand: Transform3D, box: AABB, normal: Vector3) -> Transform3D:
	var body := thing.body
	var centre := box.get_center()
	var turn := Basis(Quaternion(hand.basis.x * _side, normal)) * hand.basis
	var reach := hand * Hands.GRIP + (turn * _pad).slide(normal) * 0.56
	var from := reach.clamp(box.position, box.end)
	from += normal * ((centre - from).dot(normal) + 0.012 + box.size.dot(normal.abs()) * 0.5)
	var ray := PhysicsRayQueryParameters3D.create(body.to_global(from), body.to_global(from - normal * 0.22), body.collision_layer)
	var hit := body.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.get("collider") != body:
		return Transform3D.IDENTITY
	var outward: Vector3 = body.global_basis.inverse() * hit.normal
	if outward.dot(normal) < 0.75:
		return Transform3D.IDENTITY   # a glancing hit, often on a narrow corner
	var basis := Basis(Quaternion(hand.basis.x * _side, outward)) * hand.basis
	var origin := body.to_local(hit.position) + outward * (CLEARANCE + 0.001) - basis * _pad
	if origin.distance_to(hand.origin) > 0.095 or thing.touches(body.to_global(origin + basis * _pad), 0.001):
		return Transform3D.IDENTITY
	return Transform3D(basis, origin)


func _along(half: Vector3, palm: Vector3, axis: Vector3) -> float:
	var room := maxf(0.0, half.dot(axis.abs()) - 0.031)
	return clampf(palm.dot(axis), -room, room)


func _area(points: PackedVector3Array) -> AABB:
	var area := AABB(points[0], Vector3.ZERO)
	for p in points:
		area = area.expand(p)
	return area


func _extremes(points: PackedVector3Array) -> PackedVector3Array:
	var tips := PackedVector3Array()
	for direction: Vector3 in [Vector3(-_side, 0, 0), Vector3.FORWARD, Vector3(-_side, 0, -1), Vector3(-_side, 0, 0.4)]:
		var outer := points[0]
		for p in points:
			if p.dot(direction) > outer.dot(direction):
				outer = p
		if outer not in tips:
			tips.append(outer)
	return tips


func _seat(at: Transform3D, normal: Vector3, surface: Surface, bends: Dictionary) -> Transform3D:
	var skin := _flat_open if flat else _open
	var area := _areas["flat" if flat else "open"] as AABB
	var lo := 0.0
	var hi := 0.0
	if surface.meets(at, skin, area):
		hi = 0.010
		while hi < 0.100 and surface.meets(at.translated(normal * hi), skin, area):
			lo = hi
			hi *= 2.0
	else:
		lo = -0.006
		while lo > -0.082 and not surface.meets(at.translated(normal * lo), skin, area):
			hi = lo
			lo -= minf(absf(lo), 0.018)
		if lo <= -0.082:
			# A hand in the empty part of a big frame. Stay where it
			# reached instead of dragging it into the centre of the prop.
			lo = 0.0
			hi = 0.0
	while hi - lo > 0.0006:
		var mid := (hi + lo) * 0.5
		if surface.meets(at.translated(normal * mid), skin, area):
			lo = mid
		else:
			hi = mid
	at.origin += normal * (hi + 0.001)
	var contact := 0.0
	var count := 0
	for finger: String in _digits:
		var steps: Array = _flat_thumb if flat and finger == "Thumb" else _digits[finger]
		var areas: Array = _areas["spread" if flat and finger == "Thumb" else finger]
		var last := 0
		var stride := 4 if flat and surface.bounds.size[surface.bounds.size.min_axis_index()] > 0.12 else 2
		for step in range(stride, steps.size(), stride):
			if surface.meets(at, steps[step], areas[step]):
				for fine in range(last + 1, step):
					if surface.meets(at, steps[fine], areas[fine]):
						break
					last += 1
				break
			last = step
		bends[finger] = float(last) / (steps.size() - 1)
		if last < BENDS and finger != "Thumb":
			contact += bends[finger]
			count += 1
	# A short object can end between fingers. Keep the spare fingers
	# beside their neighbours instead of curling them into a separate fist.
	for finger: String in bends:
		if bends[finger] == 1.0:
			if finger == "Thumb":
				bends[finger] = 0.56
			else:
				bends[finger] = contact / count if count else 0.22
	return at
