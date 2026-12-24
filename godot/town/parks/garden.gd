extends RefCounted
## What every park is made of: curved walks, mown lawns, borders, hedges, seats and lamps. A park is a
## script that extends this one and lays them out. x runs east and z south from the park's own middle,
## in metres, on the flat. The hills are added here.

const Solids := preload("res://town/exteriors/solids.gd")
const Flora := preload("res://town/flora/flora.gd")
const Lively := preload("res://town/parks/lively.gd")
const TactileProps := preload("res://town/streetscape/tactile_props.gd")
const Layers := preload("res://lib/layers.gd")

const IRON := Color("#35344b")
const IVORY := Color("#ffe6bb")
const COPPER := Color("#47877c")
const BRICK := Color("#ad5141")
const GOLD := Color("#edac4d")
const WOOD := Color("#b0693c")
const OAK := Color("#8a4f33")
const PATH := Color("#deb693")
const EDGING := Color("#b98f78")
const STONE := Color("#c9c3cf")
const SOIL := Color("#6b4636f5")    # alpha .96 is bare earth in outdoors.gdshader: it mirrors no lamp
# The alpha marks turf in outdoors.gdshader, so stripes and worn patches turn with the lawn round them.
const STRIPE := Color("#77b965d9")
const LUSH := Color("#5c9d50d9")
const WORN := Color("#a89868")

# What stands up. The ground needs no table, except its worn paths: walks, beds and lawns stay as they are.
const MADE := {
	IRON: "iron", GOLD: "brass", STONE: "stone", SOIL: "soil", WOOD: "timber", OAK: "timber",
	# Copper that has gone green is dull. It looks like a casting and not like a kettle. The rose arches are iron too.
	COPPER: "iron",
	# The paint on the bandstand and the water tank.
	IVORY: "painted_wood", BRICK: "painted_wood",
	# A notice board with its sheets, and the music on the stands.
	Color("#d6a468"): "cork", Color("#fff8e6"): "paper", Color("#bfe0f2"): "paper", Color("#ffd9e2"): "paper",
	Color("#fff0a8"): "paper", Color("#d8efc8"): "paper",
}
const MADE_BIN := {IRON: "iron", COPPER: "painted_wood"}
# A plinth, a coping, a low wall round a bed.
const MADE_MASONRY := {BRICK: "brick", IVORY: "stone", IRON: "stone", Color("#a67b6d"): "stone", SOIL: "soil"}

# Heights above the lawn. Everything of one kind lies at one height, so walks that meet become one walk.
const MOWN := 0.0
const PATCH := 0.004
const EDGE := 0.010
const FILL := 0.016
const INLAY := 0.021

var app: Node
var land: RefCounted
var green: Flora.Planter
var mesh: Solids         # what stands up and casts a shadow
var ground: Solids       # what lies flat and does not
var live := Lively.new()
var body := StaticBody3D.new()
var lights: Array[OmniLight3D] = []
var outings: Array[Node3D] = []      # what people bring along on a fine day and take home again
var ways: Array[PackedVector3Array] = []     # every walk and worn path as (x, z, width), so nothing is sown on one
var rounds: Array[Vector3] = []             # places where walks meet: x, z, radius
var _parent: Node3D
var _name := ""
var _origin := Vector3.ZERO
var _seats := 0
var _count := 0
var _rng := RandomNumberGenerator.new()


func _init(town: Node, parent: Node3D, label: String, x: float, z: float, number: int) -> void:
	app = town
	land = town.terrain
	green = town.green
	_parent = parent
	_name = label
	_origin = Vector3(x, land.G, z)
	_rng.seed = hash(label)
	live.park = number
	mesh = Solids.new()
	ground = Solids.new()
	for shape: Solids in [mesh, ground]:
		shape.land = land
		shape.frame.origin = _origin
	mesh.made = MADE
	body.name = label + " fixtures"
	body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	body.collision_mask = 0


func lay_out() -> void:
	pass


func finish(distance: float) -> void:
	lay_out()
	mesh.bake(_parent, _name, app.landscape.outdoors, distance)
	# Benches and arches would float on the lawn without their shadows.
	(_parent.get_child(-1) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	ground.bake(_parent, _name + " ground", app.landscape.outdoors, distance)
	live.bake(_parent, _name + " water and lamps", 110.0)
	land.lift_children(body)
	_parent.add_child(body)
	mesh = null
	ground = null


# --- where things are ------------------------------------------------------------------------------

# A point of the park in the world, `y` above its lawn.
func spot(x: float, z: float, y := 0.0) -> Vector3:
	var at := _origin + Vector3(x, 0, z)
	return at + Vector3.UP * (land.height(at.x, at.z) + y)


func _pose(x: float, z: float, yaw := 0.0, y := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))


func _solid(at: Transform3D, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_collide(at, box)


# Stands on the ground.
func _solid_round(x: float, z: float, r: float, height: float) -> void:
	var tube := CylinderShape3D.new()
	tube.radius = r
	tube.height = height
	_collide(_pose(x, z, 0.0, height * 0.5), tube)


func _collide(at: Transform3D, shape: Shape3D) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = Transform3D(Basis.IDENTITY, _origin) * at
	body.add_child(collider)


# --- ground ----------------------------------------------------------------------------------------

# Any quad that lies on the ground, whichever way its corners were given.
func _flat(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	if (b - a).cross(c - a).y + (c - a).cross(d - a).y < 0.0:
		ground.face(a, d, c, tint, b)
	else:
		ground.face(a, b, c, tint, d)


func _polygon(outline: PackedVector2Array, y: float, tint: Color) -> void:
	var corners := Geometry2D.triangulate_polygon(outline)
	for i in range(0, corners.size(), 3):
		var p := outline[corners[i]]
		var q := outline[corners[i + 1]]
		var r := outline[corners[i + 2]]
		if (q - p).cross(r - p) > 0.0:
			ground.face(Vector3(p.x, y, p.y), Vector3(r.x, y, r.y), Vector3(q.x, y, q.y), tint)
		else:
			ground.face(Vector3(p.x, y, p.y), Vector3(q.x, y, q.y), Vector3(r.x, y, r.y), tint)


# A smooth line through points given as (x, z, width).
static func line(points: Array, steps := 7) -> PackedVector3Array:
	return Solids.flow(points, steps)


# The two sides of such a line. `out` widens it, `shift` moves it sideways.
static func sides(path: PackedVector3Array, out := 0.0, shift := 0.0) -> Array[PackedVector2Array]:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in path.size():
		var a := path[maxi(i - 1, 0)]
		var b := path[mini(i + 1, path.size() - 1)]
		var way := Vector2(b.x - a.x, b.y - a.y).normalized()
		var across := Vector2(-way.y, way.x)
		var at := Vector2(path[i].x, path[i].y) + across * shift
		left.push_back(at - across * (path[i].z * 0.5 + out))
		right.push_back(at + across * (path[i].z * 0.5 + out))
	return [left, right]


func _ribbon(path: PackedVector3Array, y: float, tint: Color, out := 0.0, other := Color.TRANSPARENT) -> void:
	var edge := sides(path, out)
	for i in path.size() - 1:
		_flat(Vector3(edge[0][i].x, y, edge[0][i].y), Vector3(edge[1][i].x, y, edge[1][i].y),
				Vector3(edge[1][i + 1].x, y, edge[1][i + 1].y), Vector3(edge[0][i + 1].x, y, edge[0][i + 1].y),
				tint if i % 2 == 0 or other.a == 0.0 else other)


func walk(points: Array, tint := PATH) -> PackedVector3Array:
	var path := line(points)
	_ribbon(path, EDGE, EDGING, 0.13, EDGING.lightened(0.10))
	_ribbon(path, FILL, tint)
	ways.append(path)
	return path


# A short cut that feet have made. Its edges wander.
func worn(points: Array) -> void:
	var path := line(points)
	for i in path.size():
		path[i].z *= 1.0 + 0.22 * sin(i * 1.9) + 0.12 * sin(i * 4.3)
	_ribbon(path, PATCH, _thin(0.45), 0.16)
	ground.made = {WORN: "soil"}      # a bare colour on flat ground is paving
	_ribbon(path, PATCH + 0.003, WORN)
	ground.made = {}
	ways.append(path)


# Thin grass on bare earth. It keeps the turf's alpha, so it turns with the lawn round it.
static func _thin(grass: float) -> Color:
	return Color(WORN.lerp(LUSH, grass), LUSH.a)


static func ring(x: float, z: float, r: float, count := 40, wobble := 0.0, squash := 1.0, turn := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in count:
		var a := TAU * i / count
		var reach := r * (1.0 + wobble * (0.6 * sin(a * 3.0 + x) + 0.4 * sin(a * 5.0 + z)))
		out.push_back(Vector2(x, z) + Vector2(cos(a) * reach, sin(a) * reach * squash).rotated(turn))
	return out


# A round place where walks meet.
func circle(x: float, z: float, r: float, tint := PATH) -> void:
	_polygon(ring(x, z, r + 0.13, 48), EDGE, EDGING)
	_polygon(ring(x, z, r, 48), FILL, tint)
	rounds.append(Vector3(x, z, r))


func inlay(x: float, z: float, from: float, to: float, tint: Color) -> void:
	var count := 48
	for i in count:
		var a := Vector2.from_angle(TAU * i / count)
		var b := Vector2.from_angle(TAU * (i + 1) / count)
		_flat(Vector3(x + a.x * from, INLAY, z + a.y * from), Vector3(x + a.x * to, INLAY, z + a.y * to),
				Vector3(x + b.x * to, INLAY, z + b.y * to), Vector3(x + b.x * from, INLAY, z + b.y * from), tint)


# Stripes from the mower, cut off at the edge of the lawn.
func mown(lawn: PackedVector2Array, angle: float, wide := 1.9) -> void:
	var middle := Vector2.ZERO
	for p in lawn:
		middle += p / lawn.size()
	var reach := 0.0
	for p in lawn:
		reach = maxf(reach, p.distance_to(middle))
	var along := Vector2.from_angle(angle)
	var across := along.orthogonal()
	for k in range(-ceili(reach / wide / 2.0), ceili(reach / wide / 2.0) + 1):
		var at := middle + across * k * wide * 2.0
		var strip := PackedVector2Array([at - along * reach, at + along * reach, at + along * reach + across * wide, at - along * reach + across * wide])
		for piece in Geometry2D.intersect_polygons(strip, lawn):
			_polygon(piece, MOWN, STRIPE)


func patch(x: float, z: float, r: float, tint: Color, squash := 0.8, y := PATCH) -> void:
	_polygon(ring(x, z, r, 26, 0.16, squash, x), y, tint)


# --- planting --------------------------------------------------------------------------------------

func plant(kind: StringName, x: float, z: float, size := 1.0, seed := -1, yaw := INF, stretch := Vector3.ONE) -> void:
	_count += 1
	green.add(kind, spot(x, z), _rng.randf() * TAU if yaw == INF else yaw, size, _count * 7 if seed < 0 else seed, stretch)


func dyed(kind: StringName, colour: Flora.Dye, x: float, z: float, size := 1.0) -> void:
	_count += 1
	plant(kind, x, z, size, Flora.dyed(colour, _count))


func tree(kind: StringName, x: float, z: float, size: float) -> void:
	_count += 1
	# A willow goes gold in autumn. The swatch comes from the seed, see planter.gd.
	var seed := _count * 61 + 57 if kind == &"willow" else _count * 7 + 3
	var grown := Flora.tree(kind, seed, size)
	plant(kind, x, z, size, seed)
	_solid_round(x, z, grown.trunk * 1.15, 2.6)
	if kind in [&"oak", &"maple", &"birch", &"blossom", &"poplar", &"willow"]:
		app.landscape.understory.plant(_origin + Vector3(x, 0, z), grown.canopy * 1.25)
		# Grass does not do well in the shade right round a trunk.
		patch(x, z, grown.trunk * 4.4, _thin(0.35))


# A clipped hedge along a line of (x, z). Each piece stands at its own height on the hill.
func hedge(points: Array, height: float, thick := 0.6, closed := false) -> void:
	_count += 1
	var seed := _count * 61
	var last := points.size() if closed else points.size() - 1
	for i in last:
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		var pieces := maxi(1, roundi(a.distance_to(b) / 1.7))
		var yaw := -(b - a).angle()
		var long := a.distance_to(b) / pieces
		for k in pieces:
			var at := a.lerp(b, (k + 0.5) / pieces)
			plant(&"hedge", at.x, at.y, 1.0, seed, yaw, Vector3(long + 0.05, height / 0.86, thick / 0.6))
		_solid(_pose((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, yaw, height * 0.5), Vector3(a.distance_to(b), height, thick * 0.85))


# A bed all the way round something.
func round_bed(x: float, z: float, r: float, wide: float, rows: Array) -> void:
	var points := []
	for i in 13:
		var way := Vector2.from_angle(TAU * i / 12)
		points.append(Vector3(x + way.x * r, z + way.y * r, wide))
	border(points, rows)


static func arc(x: float, z: float, r: float, from: float, to: float, step := 0.95) -> Array:
	var out := []
	var count := maxi(1, roundi(absf(to - from) * r / step))
	for i in count + 1:
		out.append(Vector2(x, z) + Vector2.from_angle(lerpf(from, to, float(i) / count)) * r)
	return out


# A flower border: a low back of earth between two rows of edging stones. Points are (x, z, width). Each
# row is [how far across from -1 to 1, kind, spacing, size, colours]. A colour runs on for a few plants.
func border(points: Array, rows: Array, stones := true) -> void:
	var path := line(points)
	var edge := sides(path)
	for i in path.size() - 1:
		var a := Vector3(path[i].x, 0.13, path[i].y)
		var b := Vector3(path[i + 1].x, 0.13, path[i + 1].y)
		for side in edge:
			_flat(Vector3(side[i].x, 0.012, side[i].y), a, b, Vector3(side[i + 1].x, 0.012, side[i + 1].y), SOIL)
	if stones and points[0].is_equal_approx(points[-1]):
		# Two rings of stones, each closed where it began.
		for side in edge:
			var ring_of := PackedVector3Array()
			for i in side.size():
				ring_of.push_back(Vector3(side[i % (side.size() - 1)].x, 0.035, side[i % (side.size() - 1)].y))
			ground.sweep(ring_of, [EDGING.lightened(0.12), Vector2(0.075, 0), Vector2(0.075, Solids.length(ring_of))], 6)
	elif stones:
		var rim := PackedVector3Array()
		for p in edge[0]:
			rim.push_back(Vector3(p.x, 0.035, p.y))
		for i in range(edge[1].size() - 1, -1, -1):
			rim.push_back(Vector3(edge[1][i].x, 0.035, edge[1][i].y))
		rim.push_back(rim[0])
		ground.sweep(rim, [EDGING.lightened(0.12), Vector2(0.075, 0), Vector2(0.075, Solids.length(rim))], 6)
	for row: Array in rows:
		_row(path, row[0], row[1], row[2], row[3], row[4] if row.size() > 4 else [])


func _row(path: PackedVector3Array, across: float, kind: StringName, spacing: float, size: float, colours: Array) -> void:
	var due := spacing * 0.5
	var planted := 0
	for i in path.size() - 1:
		var a := Vector2(path[i].x, path[i].y)
		var b := Vector2(path[i + 1].x, path[i + 1].y)
		var run := a.distance_to(b)
		var way := (b - a) / maxf(run, 0.001)
		while due < run:
			var wide := lerpf(path[i].z, path[i + 1].z, due / run) * 0.5
			var at := a + way * due + Vector2(-way.y, way.x) * wide * across
			at += Vector2(_rng.randf_range(-0.10, 0.10), _rng.randf_range(-0.10, 0.10))
			var grown := size * _rng.randf_range(0.90, 1.12)
			if colours.is_empty():
				plant(kind, at.x, at.y, grown)
			else:
				dyed(kind, colours[(planted / 3) % colours.size()], at.x, at.y, grown)
			planted += 1
			due += spacing
		due -= run


# Is the lawn free here, or is it paved or worn?
func _lawn(at: Vector2) -> bool:
	for r in rounds:
		if at.distance_to(Vector2(r.x, r.y)) < r.z + 0.35:
			return false
	for path in ways:
		for i in path.size() - 1:
			var a := Vector2(path[i].x, path[i].y)
			var b := Vector2(path[i + 1].x, path[i + 1].y)
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b)) < maxf(path[i].z, path[i + 1].z) * 0.5 + 0.25:
				return false
	return true


# Fill a patch with one kind, evenly but not in rows. Nothing is sown on a path.
func sow(kind: StringName, x: float, z: float, r: float, count: int, size := 1.0, squash := 1.0) -> void:
	for i in count:
		var at := Vector2.from_angle(i * 2.4 + x) * r * sqrt((i + 0.5) / count) * Vector2(1.0, squash)
		at += Vector2(x + _rng.randf_range(-0.2, 0.2), z + _rng.randf_range(-0.2, 0.2))
		var grown := size * _rng.randf_range(0.85, 1.2)
		if _lawn(at):
			plant(kind, at.x, at.y, grown)


# --- furniture -------------------------------------------------------------------------------------

# A sawn board or beam from a to b, with its long edges planed off so they catch the light.
func _slat(shape: Solids, a: Vector3, b: Vector3, wide: float, thick: float, tint: Color, across := Vector3.BACK) -> void:
	var way := (b - a).normalized()
	var x := (across - way * across.dot(way)).normalized()
	var y := way.cross(x)
	var ends := [PackedVector3Array(), PackedVector3Array()]
	var first := shape._points.size()
	for p in Solids.plate(Vector2(wide, thick), minf(wide, thick) * 0.24, 1):
		var out := x * p.x + y * p.y
		ends[0].push_back(a + out)
		ends[1].push_back(b + out)
	for i in 8:
		var j := (i + 1) % 8
		shape._face(ends[0][i], ends[0][j], ends[1][j], tint, ends[1][i])
	for i in [1, 3, 5]:
		shape._face(ends[0][0], ends[0][i + 2], ends[0][i + 1], tint, ends[0][i])
		shape._face(ends[1][0], ends[1][i], ends[1][i + 1], tint, ends[1][i + 2])
	if shape.made:      # one piece of wood, with its grain from a to b
		shape._piece(first, way)


static var _bench: Solids


# A bevelled plank for the park bench, aligned to the current frame of `shape` (kept separate from _slat).
func _bench_plank(shape: Solids, at: Vector3, size: Vector3, tilt: float, tint: Color, bevel := 0.007) -> void:
	shape.frame = Transform3D(Basis(Vector3.RIGHT, tilt), at)
	shape.edge = bevel
	shape.box(Vector3.ZERO, size, tint)


# A small domed carriage-bolt or screw head sitting on a surface facing `out`.
func _bolt_head(shape: Solids, at: Vector3, out: Vector3, radius: float, height: float, tint: Color, sides := 8) -> void:
	shape.turn(at, out, [tint, Vector2(radius, 0.0), Vector2(radius * 0.76, height * 0.68), Vector2(0.0, height)], sides)


# Its back is to the north. You can sit on it, as on the ones in the street.
func bench(x: float, z: float, yaw: float) -> void:
	if _bench == null:
		_bench = Solids.new()
		_bench.made = MADE
		var bolt := IRON.lightened(0.35)
		for side: float in [-0.72, 0.72]:
			# Front and rear legs with cast foot pads so nothing ends as a bare cut tube on the ground.
			for foot_z: float in [0.240, -0.270]:
				_bench.turn(Vector3(side, 0.0, foot_z), Vector3.UP, [IRON, Vector2(0.042, 0.0), Vector2(0.040, 0.009), Vector2(0.028, 0.018)], 10)
			var front := Solids.flow([Vector3(side, 0.012, 0.240), Vector3(side, 0.210, 0.198), Vector3(side, 0.415, 0.210)], 3)
			_bench.pipe(front, 0.027, 0.023, IRON, 8)
			var post := Solids.flow([Vector3(side, 0.012, -0.270), Vector3(side, 0.230, -0.192), Vector3(side, 0.440, -0.184), Vector3(side, 0.905, -0.326)], 3)
			_bench.pipe(post, 0.027, 0.022, IRON, 8)
			# Rounded ball finial closing the top of the rear post.
			_bench.ball(Vector3(side, 0.916, -0.330), Vector3(0.025, 0.025, 0.025), IRON, 10, 6)
			# Seat bearer and under-seat leg brace.
			_bench.rod(Vector3(side, 0.412, 0.228), Vector3(side, 0.412, -0.195), 0.021, IRON, 8)
			var brace := Solids.flow([Vector3(side, 0.215, -0.192), Vector3(side, 0.248, 0.0), Vector3(side, 0.215, 0.198)], 2)
			_bench.pipe(brace, 0.014, 0.014, IRON, 6)
			# Curved armrest: collared into the rear post and closed on a cast-iron foot cap atop the front leg lug,
			# clear of the front seat plank so nothing cuts raw polygons through the wood.
			var arm := Solids.flow([Vector3(side, 0.656, -0.248), Vector3(side, 0.662, -0.02), Vector3(side, 0.625, 0.205), Vector3(side, 0.525, 0.234), Vector3(side, 0.432, 0.232)], 4)
			_bench.pipe(arm, 0.019, 0.018, IRON, 8)
			_bench.turn(Vector3(side, 0.656, -0.248), Vector3(0, 0.26, 0.96).normalized(), [IRON, Vector2(0.028, -0.008), Vector2(0.028, 0.012), Vector2(0.019, 0.020)], 8)
			_bench.turn(Vector3(side, 0.410, 0.228), Vector3.UP, [IRON, Vector2(0.032, 0.0), Vector2(0.030, 0.018), Vector2(0.022, 0.030)], 10)
		# Tie rod linking the two cast frames.
		_bench.strut(Vector3(-0.72, 0.245, -0.01), Vector3(0.72, 0.245, -0.01), 0.012, IRON, 8)
		for side: float in [-1.0, 1.0]:
			_bolt_head(_bench, Vector3(side * 0.734, 0.245, -0.01), Vector3(side, 0, 0), 0.016, 0.007, bolt, 6)
		# Four bevelled seat planks with two carriage bolts where each plank crosses an iron frame.
		for i in 4:
			var pz := 0.172 - 0.112 * i
			_bench_plank(_bench, Vector3(0.0, 0.445, pz), Vector3(1.84, 0.036, 0.096), 0.0, WOOD.darkened(0.05 * (i % 2)))
			for side: float in [-0.72, 0.72]:
				for dz: float in [-0.025, 0.025]:
					_bolt_head(_bench, Vector3(side, 0.018, dz), Vector3.UP, 0.010, 0.0055, bolt, 6)
		# Three tilted back planks flush against the sloped rear posts, each bolted twice per side.
		var back_tilt := deg_to_rad(-16.0)
		for i in 3:
			var py := 0.60 + 0.13 * i
			var pz := -0.214 - 0.038 * i
			_bench_plank(_bench, Vector3(0.0, py, pz), Vector3(1.84, 0.104, 0.034), back_tilt, WOOD.darkened(0.05 * (i % 2)))
			for side: float in [-0.72, 0.72]:
				for dy: float in [-0.028, 0.028]:
					_bolt_head(_bench, Vector3(side, dy, 0.017), Vector3.BACK, 0.010, 0.0055, bolt, 6)
		_bench.frame = Transform3D.IDENTITY
		_bench.edge = 0.0
	var at := _pose(x, z, yaw)
	_bench.stamp(mesh, at)
	_solid(at * _pose(0, 0, 0, 0.23), Vector3(1.86, 0.46, 0.48))
	_solid(at * _pose(0, -0.27, 0, 0.70), Vector3(1.86, 0.48, 0.12))
	_seats += 1
	TactileProps.attach_bench_seat(_parent, app, Transform3D(at.basis, spot(x, z)), false, "%s bench %d" % [_name, _seats])


# One curved plank segment of a circular tree seat, 8 mm rounded on all four long edges, with grain along its arc.
func _tree_segment(r0: float, r1: float, a0: float, a1: float, y0: float, y1: float, at: Vector3, tint: Color, arc_steps := 8) -> void:
	var r_mid := (r0 + r1) * 0.5
	var y_mid := (y0 + y1) * 0.5
	var cross := Solids.plate(Vector2(r1 - r0, y1 - y0), 0.008, 2)
	cross.reverse()
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for s in arc_steps + 1:
		var a := lerpf(a0, a1, float(s) / arc_steps)
		var out := Vector3(sin(a), 0.0, cos(a))
		var ring := PackedVector3Array()
		for p: Vector2 in cross:
			ring.push_back(at + out * (r_mid + p.x) + Vector3.UP * (y_mid + p.y))
		rings.push_back(ring)
		tints.push_back(tint)
	var first := mesh._points.size()
	mesh.skin(rings, tints)
	# Cap both cut ends cleanly so the 6 mm joint between neighbouring segments shows solid timber end-grain.
	var n := cross.size()
	for end_i: Array in [[0, true], [arc_steps, false]]:
		var ring := rings[end_i[0]]
		var a_end := a0 if end_i[1] else a1
		var cap_n := Vector3(-cos(a_end), 0.0, sin(a_end)) * (1.0 if end_i[1] else -1.0)
		var center := at + Vector3(sin(a_end), 0.0, cos(a_end)) * r_mid + Vector3.UP * y_mid
		var hub := mesh._points.size()
		mesh._points.push_back(mesh.frame * center)
		mesh._normals.push_back(mesh.frame.basis * cap_n)
		mesh._colors.push_back(tint)
		for k in n:
			mesh._points.push_back(mesh.frame * ring[k])
			mesh._normals.push_back(mesh.frame.basis * cap_n)
			mesh._colors.push_back(tint)
		for k in n:
			var next := (k + 1) % n
			if end_i[1]:
				mesh._indices.append_array([hub, hub + 1 + k, hub + 1 + next])
			else:
				mesh._indices.append_array([hub, hub + 1 + next, hub + 1 + k])
	if mesh.made:
		var a_mid := (a0 + a1) * 0.5
		mesh._piece(first, Vector3(cos(a_mid), 0.0, -sin(a_mid)))


# A seat all the way round an old trunk: four 64-sided rings cut into eight curved planks with 6 mm joints and screws.
func tree_seat(x: float, z: float, trunk: float) -> void:
	var at := Vector3(x, 0, z)
	var inner := trunk + 0.32
	var screw := IRON.lightened(0.35)
	var saved_frame := mesh.frame
	var saved_edge := mesh.edge
	for i in 8:
		var a := TAU * i / 8.0
		var out := Vector3(sin(a), 0, cos(a))
		mesh.rod(at + out * (inner + 0.10) + Vector3.UP * -0.05, at + out * (inner + 0.10) + Vector3.UP * 0.405, 0.035, OAK, 10)
		mesh.rod(at + out * (inner + 0.46) + Vector3.UP * -0.05, at + out * (inner + 0.42) + Vector3.UP * 0.405, 0.035, OAK, 10)
		# Radial bearer beam under each 6 mm joint so every plank end rests visibly on timber.
		mesh.frame = saved_frame * Transform3D(Basis(Vector3.UP, a), at + out * (inner + 0.265) + Vector3.UP * 0.404)
		mesh.edge = 0.004
		mesh.box(Vector3.ZERO, Vector3(0.056, 0.032, 0.50), OAK)
		mesh.frame = saved_frame
		mesh.edge = saved_edge
	mesh.frame = saved_frame
	mesh.edge = saved_edge
	for i in 4:
		var r0 := inner + i * 0.135
		var r1 := r0 + 0.115
		var r_mid := (r0 + r1) * 0.5
		var half_gap := 0.003 / r_mid
		var inset := 0.015 / r_mid
		var tint := WOOD.darkened(0.06 * (i % 2))
		for seg in 8:
			var a0 := TAU * seg / 8.0 + half_gap
			var a1 := TAU * (seg + 1) / 8.0 - half_gap
			_tree_segment(r0, r1, a0, a1, 0.420, 0.462, at, tint, 8)
			for sa: float in [a0 + inset, a1 - inset]:
				var out := Vector3(sin(sa), 0.0, cos(sa))
				for sr: float in [r0 + 0.028, r1 - 0.028]:
					_bolt_head(mesh, at + out * sr + Vector3.UP * 0.462, Vector3.UP, 0.0055, 0.0022, screw, 6)
	_solid_round(x, z, inner + 0.52, 0.45)


static var _post: Solids


# A post with a round glass on top. It is lit from dusk while the district has power.
func lantern(x: float, z: float) -> void:
	if _post == null:
		_post = Solids.new()
		_post.made = MADE
		_post.turn(Vector3.ZERO, Vector3.UP, [IRON, Vector2(0.21, -0.04), Vector2(0.20, 0.10), Vector2(0.13, 0.20), Vector2(0.10, 0.52), Vector2(0.115, 0.56),
				GOLD, Vector2(0.115, 0.60), IRON, Vector2(0.075, 0.66), Vector2(0.050, 2.0), Vector2(0.046, 2.92), GOLD, Vector2(0.085, 2.95), Vector2(0.085, 2.99),
				IRON, Vector2(0.13, 3.04), Vector2(0.15, 3.09), Vector2(0.0, 3.10)], 10)
		_post.turn(Vector3(0, 3.44, 0), Vector3.UP, [IRON, Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.16, 0.035), Vector2(0.06, 0.11), GOLD, Vector2(0.035, 0.13), Vector2(0.045, 0.17), Vector2(0.0, 0.21)], 10)
	_post.stamp(mesh, _pose(x, z))
	var glass := spot(x, z, 3.27)
	live.lamp(glass, Vector3(0.185, 0.21, 0.185))
	_solid_round(x, z, 0.14, 3.0)
	_parent.lanterns.append(glass)
	# Wet paths mirror it, for as long as the park itself has power (parks.gd, _blocks).
	app.landscape.lamp(glass, app.nearest_site(_origin))
	glow(x, z, 3.27, 8.5, 1.9)


func glow(x: float, z: float, y: float, reach: float, energy: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = spot(x, z, y)
	lamp.light_color = Color("#ffd08a")
	lamp.set_meta("full", energy)
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.2
	lamp.light_specular = 0.05
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 38.0
	lamp.distance_fade_length = 14.0
	lamp.visible = false
	_parent.add_child(lamp)
	lights.append(lamp)


# A sagging wire with a bulb every half metre. Both ends are places in the park with their own height.
func festoon(a: Vector3, b: Vector3, sag: float) -> void:
	var wire := PackedVector3Array()
	for i in 13:
		var t := i / 12.0
		wire.push_back(a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t))
	mesh.sweep(wire, [IRON, Vector2(0.009, 0), Vector2(0.009, Solids.length(wire))], 4)
	var count := roundi(a.distance_to(b) / 0.52)
	for i in range(1, count):
		var t := float(i) / count
		var at := a.lerp(b, t) - Vector3.UP * (sag * 4.0 * t * (1.0 - t) + 0.075)
		live.lamp(spot(at.x, at.z, at.y), Vector3(0.042, 0.055, 0.042), [Color("#fff1c9"), Color("#ffd9a0"), Color("#ffc9b0")][i % 3], 6)


func bin(x: float, z: float) -> void:
	var at := Vector3(x, 0, z)
	mesh.made = MADE_BIN
	mesh.turn(at, Vector3.UP, [IRON, Vector2(0.0, 0.05), Vector2(0.24, 0.05), Vector2(0.255, 0.60), Vector2(0.22, 0.60), IRON.darkened(0.4), Vector2(0.20, 0.45), Vector2(0.0, 0.45)], 12)
	for i in 12:
		var out := Vector3(sin(TAU * i / 12), 0, cos(TAU * i / 12))
		_slat(mesh, at + out * 0.262 + Vector3.UP * 0.03, at + out * 0.285 + Vector3.UP * 0.68, 0.115, 0.03, COPPER.lightened(0.05 * (i % 2)), Vector3.UP.cross(out))
	mesh.hoop(at + Vector3.UP * 0.69, Vector3.UP, 0.275, 0.028, IRON, 16, 6)
	mesh.made = MADE
	_solid_round(x, z, 0.30, 0.72)


# Two oak legs, a little roof and whatever people have pinned up.
func notice_board(x: float, z: float, yaw: float, title: String) -> void:
	var at := _pose(x, z, yaw)
	var saved := mesh.frame
	mesh.frame = saved * at
	for side: float in [-0.82, 0.82]:
		mesh.pipe(PackedVector3Array([Vector3(side, -0.05, 0), Vector3(side, 2.02, 0)]), 0.065, 0.055, OAK, 8)
	mesh.box(Vector3(0, 1.36, 0), Vector3(1.56, 1.06, 0.07), OAK.darkened(0.1))
	mesh.box(Vector3(0, 1.28, 0.03), Vector3(1.42, 0.80, 0.04), Color("#d6a468"))
	mesh.lettering(title, Vector3(0, 1.79, 0.037), 1.35, 0.12, IVORY)
	for slope: float in [-1.0, 1.0]:
		_slat(mesh, Vector3(-1.02, 2.10, 0.15 * slope), Vector3(1.02, 2.10, 0.15 * slope), 0.36, 0.05, COPPER, Vector3(0, -0.55 * slope, 1.0))
	var sheets := [[-0.48, 1.40, 0.30, 0.38, 0.06, Color("#fff8e6"), "BAND TONIGHT"], [-0.10, 1.31, 0.32, 0.26, -0.05, Color("#bfe0f2"), "FOUND: ONE MITTEN"],
			[0.27, 1.43, 0.26, 0.32, 0.04, Color("#ffd9e2"), "PIE TABLE SUNDAY"], [0.53, 1.18, 0.24, 0.28, -0.09, Color("#fff0a8"), "PLEASE FEED DUCKS OATS"],
			[-0.52, 1.03, 0.30, 0.20, -0.04, Color("#d8efc8"), "SEED SWAP"], [0.12, 1.02, 0.34, 0.20, 0.07, Color("#fff8e6"), "CHOIR NEEDS A BASS"]]
	for i in sheets.size():
		var sheet: Array = sheets[i]
		mesh.frame = saved * at * Transform3D(Basis(Vector3.BACK, sheet[4]), Vector3(sheet[0], sheet[1], 0.053 + 0.002 * i))
		mesh.panel(0, 0, 0, sheet[2], sheet[3], sheet[5])
		mesh.lettering(sheet[6], Vector3(0, sheet[3] * 0.30, 0.002), sheet[2] * 0.86, 0.045, IRON)
		for row in 3:
			mesh.panel(-0.02 * (row % 2), sheet[3] * (0.06 - 0.17 * row), 0.002, sheet[2] * (0.72 - 0.08 * row), 0.012, Color("#a89aa8"))
		mesh.ball(Vector3(0, sheet[3] * 0.44, 0.006), Vector3.ONE * 0.014, BRICK, 6, 4)
	mesh.frame = saved
	_solid(at * _pose(0, 0, 0, 1.05), Vector3(1.8, 2.1, 0.16))


# A stone pillar with a bowl and a small arc of water that always runs.
func drinking_fountain(x: float, z: float) -> void:
	mesh.turn(Vector3(x, 0, z), Vector3.UP, [STONE.darkened(0.12), Vector2(0.30, -0.04), Vector2(0.30, 0.08), STONE, Vector2(0.21, 0.13), Vector2(0.16, 0.30), Vector2(0.17, 0.66),
			Vector2(0.31, 0.80), Vector2(0.33, 0.88), Vector2(0.29, 0.90), STONE.darkened(0.2), Vector2(0.22, 0.83), Vector2(0.0, 0.81)], 16)
	mesh.pipe(Solids.flow([Vector3(x - 0.20, 0.82, z), Vector3(x - 0.20, 0.93, z), Vector3(x - 0.15, 0.96, z)], 3), 0.018, 0.014, GOLD, 6)
	live.jet(spot(x - 0.15, z, 0.96), spot(x + 0.09, z, 0.83), 0.09, 0.010)
	_solid_round(x, z, 0.32, 0.9)


func picnic_table(x: float, z: float, yaw: float) -> void:
	var at := _pose(x, z, yaw)
	var saved := mesh.frame
	mesh.frame = saved * at
	for i in 5:
		_slat(mesh, Vector3(-0.95, 0.74, -0.31 + 0.155 * i), Vector3(0.95, 0.74, -0.31 + 0.155 * i), 0.142, 0.045, WOOD.darkened(0.05 * (i % 2)))
	for side: float in [-1.0, 1.0]:
		for i in 2:
			_slat(mesh, Vector3(-0.95, 0.44, side * (0.64 + 0.15 * i)), Vector3(0.95, 0.44, side * (0.64 + 0.15 * i)), 0.138, 0.045, WOOD.darkened(0.05 * (i % 2)))
		_slat(mesh, Vector3(side * 0.66, 0.40, -0.80), Vector3(side * 0.66, 0.40, 0.80), 0.045, 0.09, OAK, Vector3.RIGHT)
		_slat(mesh, Vector3(side * 0.66, 0.69, -0.36), Vector3(side * 0.66, 0.69, 0.36), 0.045, 0.09, OAK, Vector3.RIGHT)
		for lean: float in [-1.0, 1.0]:
			_slat(mesh, Vector3(side * 0.61, -0.04, lean * 0.62), Vector3(side * 0.61, 0.71, lean * 0.24), 0.045, 0.10, OAK, Vector3.RIGHT)
	mesh.frame = saved
	_solid(at * _pose(0, 0, 0, 0.72), Vector3(1.9, 0.1, 0.8))
	for side: float in [-0.71, 0.71]:
		_solid(at * _pose(0, side, 0, 0.23), Vector3(1.9, 0.46, 0.3))


func boulder(x: float, z: float, size: Vector3, tint := STONE) -> void:
	var others := mesh.made
	mesh.made = {tint: "stone"}      # each stone of the rain garden has a colour of its own
	mesh.ball(Vector3(x, size.y * 0.30, z), size, tint, 9, 5)
	mesh.made = others
	if size.y > 0.25:
		_solid(_pose(x, z, 0.0, size.y * 0.5), Vector3(size.x * 1.4, size.y * 1.4, size.z * 1.4))


# Where a walk comes in from the street: two stone piers with a ball on top, and a clump at the foot.
func gate(x: float, z: float, across: Vector2, colour: Flora.Dye) -> void:
	for side: float in [-1.0, 1.0]:
		var px := x + across.x * side
		var pz := z + across.y * side
		mesh.turn(Vector3(px, 0, pz), Vector3.UP, [STONE.darkened(0.14), Vector2(0.36, -0.10), Vector2(0.36, 0.14), STONE, Vector2(0.28, 0.20), Vector2(0.27, 1.28),
				STONE.lightened(0.18), Vector2(0.37, 1.34), Vector2(0.37, 1.42), Vector2(0.17, 1.50), Vector2(0.10, 1.56), Vector2(0.0, 1.56)], 14)
		mesh.ball(Vector3(px, 1.72, pz), Vector3.ONE * 0.20, STONE.lightened(0.18), 12, 8)
		_solid_round(px, pz, 0.32, 1.9)
		for k in 5:
			var way := Vector2.from_angle(k * 1.26 + 0.4)
			dyed(&"drift", colour, px + way.x * 0.62, pz + way.y * 0.62, 0.72)


# Rings run from bottom to top as (radius, height). A zero radius closes the surface at a point.
func _lathe(at: Vector3, rings: Array, colors: Array, count := 12) -> void:
	for i in count:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / count)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / count)
		for j in rings.size() - 1:
			var low: Vector2 = rings[j]
			var high: Vector2 = rings[j + 1]
			var p := at + Vector3.UP * low.y
			var q := at + Vector3.UP * high.y
			var tint: Color = colors[j % colors.size()]
			if high.x == 0:
				mesh.face(p + a * low.x, p + b * low.x, q, tint)
			elif low.x == 0:
				mesh.face(p, q + b * high.x, q + a * high.x, tint)
			else:
				mesh.face(p + a * low.x, p + b * low.x, q + b * high.x, tint, q + a * high.x)


func _block(at: Vector3, size: Vector3, color: Color) -> void:
	mesh.box(at, size, color)
	_solid(Transform3D(Basis.IDENTITY, at), size)


func plinth(p: Vector3, words: String) -> void:
	mesh.made = MADE_MASONRY
	_block(p + Vector3.UP * 0.25, Vector3(3.2, 0.5, 2.25), IRON)
	_block(p + Vector3.UP * 1.03, Vector3(2.5, 1.1, 1.75), Color("#a67b6d"))
	mesh.box(p + Vector3.UP * 1.6, Vector3(2.7, 0.18, 1.86), IVORY)
	mesh.made = MADE
	mesh.panel(p.x, 1.04, p.z + 0.9, 1.94, 0.65, IRON)
	mesh.lettering(words, p + Vector3(0, 1.04, 0.912), 1.78, 0.33, GOLD)


func wheel(p: Vector3) -> void:
	plinth(p, "THE FIRST WHEEL")
	var saved := mesh.frame
	var hub := p + Vector3.UP * 3.37
	for i in 16:
		mesh.frame = saved * Transform3D(Basis(Vector3.BACK, TAU * i / 16), hub)
		mesh.box(Vector3.UP * 1.38, Vector3(0.58, 0.32, 0.37), COPPER)
		mesh.box(Vector3.UP * 1.63, Vector3(0.28, 0.25, 0.29), GOLD)
		if i % 2 == 0:
			mesh.box(Vector3.UP * 0.78, Vector3(0.16, 1.17, 0.22), COPPER)
	mesh.frame = saved * Transform3D(Basis(Vector3.RIGHT, PI / 2), hub)
	_lathe(Vector3.ZERO, [Vector2(0, -0.36), Vector2(0.42, -0.36),
			Vector2(0.42, 0.36), Vector2(0, 0.36)], [GOLD, IRON, GOLD])
	mesh.frame = saved
	_solid(Transform3D(Basis.IDENTITY, hub), Vector3(2.94, 3.3, 0.42))
