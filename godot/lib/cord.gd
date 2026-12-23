# A curly cord between two things, like a telephone's: a tight coil at rest, which stretches and sags
# as its ends are drawn apart.
#
#   var cord := Cord.new()
#   add_child(cord)
#   cord.join(phone, stub, handset, end, colour)   # each point in that node's own frame
#   app.house.outline(cord)
#
# It is drawn, not simulated: it pulls on nothing and passes through things. While the thing at its far end lies
# in its place, nothing runs.
# ponytail: it stretches without limit. Give it a longest length that tugs the handset back when a
# phone needs one.
class_name Cord
extends MeshInstance3D

const TURNS := 20
const PER_TURN := 6       # points drawn round each turn
const SIDES := 3          # of the wire
const COIL := 0.007       # the coil's radius, metres
const WIRE := 0.002       # the wire's
const SLACK := 1.15       # its length at rest, over the gap between its ends when it was joined

const STILL := 0.0005     # metres: an end that moved less than this since the cord was drawn has not moved
const SETTLED := 10       # frames without a move until it stops looking: what you see of a thing follows its body a little late

var _ends: Array[Node3D] = []
var _at: Array[Vector3] = []
var _rest := 0.0
var _drawn_a := Vector3.INF
var _drawn_b := Vector3.INF
var _loose: Carried       # the thing at its far end, if a hand can take it
var _still := 0           # frames since it was drawn
var _arrays := []         # the mesh's arrays, kept: only the corners and their normals change
static var _triangles: PackedInt32Array   # which corners make each triangle: the same for every cord
var ways: Array[Vector3] = [Vector3.DOWN, Vector3.DOWN]   # the way it leaves each of its things, in that node's own frame. For the PC, as is...
var table := -1000.0      # ...the height of what it may lie on, in the world
static var _fine: GDScript   # draws it on the PC


func join(from: Node3D, from_at: Vector3, to: Node3D, to_at: Vector3, colour: Color) -> void:
	_ends = [from, to]
	_at = [from_at, to_at]
	_rest = from.to_global(from_at).distance_to(to.to_global(to_at)) * SLACK
	top_level = true   # drawn in the world's own frame, wherever its two ends go
	global_transform = Transform3D.IDENTITY
	mesh = ArrayMesh.new()   # one mesh for life: its outline (House.outline) draws the same one
	var paint := StandardMaterial3D.new()
	paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	paint.roughness = 1.0
	paint.albedo_color = colour
	material_override = paint
	if Settings.pc_detail:
		_fine = load("res://lib/pc_shapes/records.gd")
		Stuff.whole(self, "plastic")
	if to.has_meta("carried"):
		_loose = to.get_meta("carried")
		_loose.taken.connect(wake.unbind(1))
		_loose.hit.connect(wake.unbind(3))
		_loose.body.sleeping_state_changed.connect(wake)


# Its far end may move now. Needed only after a move that no hand and no knock made (tidying).
func wake() -> void:
	_still = 0
	set_process(true)


# The middle line of the coil: `count` + 1 points from a to b, hanging in a curve.
static func coil(a: Vector3, b: Vector3, rest: float, count: int) -> PackedVector3Array:
	var gap := a.distance_to(b)
	var length := maxf(rest, gap * 1.02)   # a coil gives: it is never quite taut
	var hang := (a + b) / 2.0 + Vector3.DOWN * sqrt(length * length - gap * gap) * 0.8
	var side := (b - a).cross(Vector3.DOWN)   # square to the upright plane the curve hangs in, so the coil never twists
	side = (side if side.length() > 0.0001 else Vector3.RIGHT).normalized()
	var points := PackedVector3Array()
	for i in count + 1:
		var t := float(i) / count
		var along := (hang - a).lerp(b - hang, t).normalized()
		var wide := COIL * minf(1.0, minf(t, 1.0 - t) * 10.0)   # it narrows to nothing at each end
		var turn := TAU * TURNS * t
		points.append(a.lerp(hang, t).lerp(hang.lerp(b, t), t) + (side * cos(turn) + side.cross(along) * sin(turn)) * wide)
	return points


# While the handset is carried, this runs every frame. So each corner of the wire is worked out once
# (3 round each of the coil's points) and the triangles say which corners they join, instead of every
# triangle working out its own three.
func _process(_dt: float) -> void:
	if _ends.is_empty():
		return
	var a := _ends[0].to_global(_at[0])
	var b := _ends[1].to_global(_at[1])
	if a.distance_squared_to(_drawn_a) < STILL * STILL and b.distance_squared_to(_drawn_b) < STILL * STILL:
		_still += 1   # nothing moved
		# Frozen, in no hand and in no drawer: only what calls wake can move it.
		if _still > SETTLED and _loose and _loose.body.freeze and _loose.holder == null and _loose.seat == null:
			set_process(false)
		return
	_still = 0
	_drawn_a = a
	_drawn_b = b
	if _fine:
		_arrays = _fine.cord(a, b, _ends[0].global_basis * ways[0], _ends[1].global_basis * ways[1], _rest, table)
	else:
		_wind(a, b)
	var wire := mesh as ArrayMesh
	wire.clear_surfaces()
	wire.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays)


func _wind(a: Vector3, b: Vector3) -> void:
	var points := coil(a, b, _rest, TURNS * PER_TURN)
	var count := points.size()
	if _triangles.is_empty():
		for i in count - 1:
			for k in SIDES:
				var k1 := (k + 1) % SIDES
				_triangles.append_array([i * SIDES + k, (i + 1) * SIDES + k, i * SIDES + k1, i * SIDES + k1, (i + 1) * SIDES + k, (i + 1) * SIDES + k1])
	var corners := PackedVector3Array()
	var normals := PackedVector3Array()
	corners.resize(count * SIDES)
	normals.resize(count * SIDES)
	for i in count:
		var along := (points[mini(i + 1, count - 1)] - points[maxi(i - 1, 0)]).normalized()
		var out := along.cross(b - a)
		out = (out if out.length() > 0.0001 else along.cross(Vector3.UP)).normalized()
		for k in SIDES:
			var n := out.rotated(along, TAU * k / SIDES)
			normals[i * SIDES + k] = n
			corners[i * SIDES + k] = points[i] + n * WIRE
	if _arrays.is_empty():
		_arrays.resize(Mesh.ARRAY_MAX)
		_arrays[Mesh.ARRAY_INDEX] = _triangles
	_arrays[Mesh.ARRAY_VERTEX] = corners
	_arrays[Mesh.ARRAY_NORMAL] = normals
