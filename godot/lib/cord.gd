# A curly cord between two things, like a telephone's: a tight coil at rest, which stretches and sags
# as its ends are drawn apart.
#
#   var cord := Cord.new()
#   add_child(cord)
#   cord.join(phone, stub, handset, end, colour)   # each point in that node's own frame
#   app.house.outline(cord)
#
# It is drawn, not simulated: it pulls on nothing and passes through things.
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

var _ends: Array[Node3D] = []
var _at: Array[Vector3] = []
var _rest := 0.0
var _drawn: Array[Vector3] = [Vector3.INF, Vector3.INF]


func join(from: Node3D, from_at: Vector3, to: Node3D, to_at: Vector3, colour: Color) -> void:
	_ends = [from, to]
	_at = [from_at, to_at]
	_rest = from.to_global(from_at).distance_to(to.to_global(to_at)) * SLACK
	top_level = true   # drawn in the world's own frame, wherever its two ends go
	global_transform = Transform3D.IDENTITY
	mesh = ImmediateMesh.new()
	var paint := StandardMaterial3D.new()
	paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	paint.roughness = 1.0
	paint.albedo_color = colour
	material_override = paint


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


func _process(_dt: float) -> void:
	if _ends.is_empty():
		return
	var a := _ends[0].to_global(_at[0])
	var b := _ends[1].to_global(_at[1])
	if a.is_equal_approx(_drawn[0]) and b.is_equal_approx(_drawn[1]):
		return   # nothing moved
	_drawn = [a, b]
	var points := coil(a, b, _rest, TURNS * PER_TURN)
	var rings: Array[PackedVector3Array] = []
	for i in points.size():
		var along := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var out := along.cross(b - a)
		out = (out if out.length() > 0.0001 else along.cross(Vector3.UP)).normalized()
		var ring := PackedVector3Array()
		for k in SIDES:
			ring.append(out.rotated(along, TAU * k / SIDES))
		rings.append(ring)
	var wire := mesh as ImmediateMesh
	wire.clear_surfaces()
	wire.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size() - 1:
		for k in SIDES:
			for corner in [[i, k], [i + 1, k], [i, (k + 1) % SIDES], [i, (k + 1) % SIDES], [i + 1, k], [i + 1, (k + 1) % SIDES]]:
				var out: Vector3 = rings[corner[0]][corner[1]]
				wire.surface_set_normal(out)
				wire.surface_add_vertex(points[corner[0]] + out * WIRE)
	wire.surface_end()
