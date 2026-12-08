# Something that holds water: a cup, a sink's basin.
#
# Water that falls into its mouth fills it (lib/water.gd). You see the water's surface rise. Tip it,
# and what it can no longer hold runs out at the lowest point of its rim, as a stream of its own:
# into the sink, another cup, or onto the floor. One that `drains` (a basin) empties by itself.
#
# A room spec makes one by giving a prop or a part a "vessel" (docs/room-spec.md); a tap's basins are
# made by behaviours/tap.gd. Its own frame: the middle of its bottom, with +y toward its mouth.
#
# Not a simulation: the water is a flat disc that stays level, and a number of litres.
class_name Vessel
extends Node3D

const GROUP := "vessels"
const POURS := 0.2    # litres a second: the most that runs out of a tipped cup
const WALL := 0.9     # the inside is this much of the outside
const TELLS := 0.01   # metres: it says `level_changed` each time its water has gone up or down this much

signal level_changed  # its water rose or fell by TELLS since it last said so, or came or went: for a duck floating on it

var holds := 0.5      # litres, full to the brim
var water := 0.0      # litres in it now
var drains := 0.0     # the share of its water that runs away each second (a basin with no plug). 0: it keeps it
var gain := 1.0       # each litre that falls in counts as this many: a bath fills in a minute, not half an hour
var round := true     # a disc of water, or a rectangle
var deep := 0.1       # metres from its bottom to its mouth
var bottom := Vector2(0.03, 0.03)   # half its width and length inside, at the bottom...
var mouth := Vector2(0.04, 0.04)    # ...and at the mouth
var body: CollisionObject3D         # its own solid shape, which its water falls past
var _surface: MeshInstance3D
var _pour: Water
var _told := 0.0      # how high its water stood, in metres, when it last said level_changed


# For a cup: its shape is measured from its mesh. `way` is the way its mouth faces, in the mesh's own frame.
static func of(part: MeshInstance3D, way: Vector3) -> Vessel:
	var vessel := Vessel.new()
	var box := part.mesh.get_aabb()
	var up := way.normalized()
	var side := Vector3.FORWARD if absf(up.x) > 0.9 else Vector3.RIGHT
	side = (side - up * side.dot(up)).normalized()
	vessel.deep = box.size.dot(up.abs())
	vessel.transform = Transform3D(Basis(side, up, side.cross(up)), box.get_center() - up * vessel.deep / 2.0)
	var ends := [0.0, 0.0]   # how wide it is at the bottom and at the mouth
	var to_own := vessel.transform.affine_inverse()
	for surface in part.mesh.get_surface_count():
		for corner: Vector3 in part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var p := to_own * corner
			var end := 0 if p.y < vessel.deep * 0.2 else 1 if p.y > vessel.deep * 0.8 else -1
			if end >= 0:
				ends[end] = maxf(ends[end], Vector2(p.x, p.z).length())
	vessel.bottom = Vector2.ONE * ends[0] * WALL
	vessel.mouth = Vector2.ONE * ends[1] * WALL
	vessel.holds = PI * vessel.deep / 3.0 * (ends[0] * ends[0] + ends[0] * ends[1] + ends[1] * ends[1]) * WALL * WALL * 1000.0
	if part.has_meta("carried"):
		vessel.body = part.get_meta("carried").body
	part.add_child(vessel)
	return vessel


# For a sink: a box-shaped hollow in `prop`'s frame, open at the top, which drains. `oval`: the oval that
# fits in the box instead (a washbasin), so its water is drawn oval too.
static func basin(prop: Node3D, box: AABB, oval := false) -> Vessel:
	var vessel := Vessel.new()
	vessel.round = oval
	vessel.deep = box.size.y
	vessel.bottom = Vector2(box.size.x, box.size.z) / 2.0
	vessel.mouth = vessel.bottom
	vessel.holds = box.get_volume() * 1000.0
	vessel.drains = 1.0
	vessel.position = box.get_center() - Vector3(0, box.size.y / 2.0, 0)
	prop.add_child(vessel)
	return vessel


func _ready() -> void:
	add_to_group(GROUP)
	_surface = MeshInstance3D.new()
	if round:
		var disc := CylinderMesh.new()
		disc.top_radius = 1.0
		disc.bottom_radius = 1.0
		disc.height = 0.001
		disc.radial_segments = 16
		disc.rings = 0
		_surface.mesh = disc
	else:
		var sheet := BoxMesh.new()
		sheet.size = Vector3(2, 0.001, 2)
		_surface.mesh = sheet
	_surface.material_override = Water.paint()
	_surface.top_level = true
	_surface.visible = false
	add_child(_surface)
	_pour = Water.new()
	_pour.from = self
	if body:
		_pour.past = [body.get_rid()]
	add_child(_pour)


# Where a drop falling straight down from `from` would enter its mouth: how high that is in the world,
# or -INF if it would miss, or the mouth is turned away.
func catches(from: Vector3) -> float:
	var to_own := global_transform.affine_inverse()
	var start := to_own * from
	var down := to_own.basis * Vector3.DOWN
	if down.y > -0.5 or start.y < 0.0 or not is_visible_in_tree():
		return -INF
	# Water that starts already inside it, below its brim, falls in from where it starts: a glass standing
	# in a deep sink runs over into the sink.
	var enters := start + down * ((deep - start.y) / down.y) if start.y > deep else start
	var inside := Vector2(enters.x / mouth.x, enters.z / mouth.y).length() < 1.0 if round else absf(enters.x) < mouth.x and absf(enters.z) < mouth.y
	return (global_transform * enters).y if inside else -INF


# Water poured into it, each litre counting `gain` litres. A full one keeps no more than it holds, and a
# moment's spill over its brim: a cup under a tap left on spills a trickle onto the floor, not all the tap gives.
func add(litres: float) -> void:
	water = minf(water + litres * gain, maxf(water, holds + POURS))


# The middle of its water's surface, in the world.
func surface() -> Vector3:
	return global_transform * Vector3(0, maxf(0.003, clampf(water / holds, 0.0, 1.0) * deep), 0)


func tidy() -> void:
	water = 0.0


func _process(dt: float) -> void:
	if not is_visible_in_tree():   # it broke
		water = 0.0
	if water <= 0.0 and _told == 0.0 and _pour.flow == 0.0 and not _surface.visible:
		return   # empty, and already drawn so: nothing to do this frame
	water -= water * drains * dt
	# Tipped, it keeps less; over the brim, none of the extra.
	var down := global_basis.orthonormalized().inverse() * Vector3.DOWN
	var tip := mouth.x / deep * Vector2(down.x, down.z).length() / maxf(-down.y, 0.0001) if down.y < 0.0 else INF   # the tangent of how far it leans, times how squat it is
	var keeps := holds * (1.0 - tip if tip < 0.5 else 0.25 / tip)
	var out := clampf(water - keeps, 0.0, POURS * dt)
	water -= out
	_pour.flow = out / dt / Water.FULL if dt > 0.0 else 0.0
	var low := Vector2(down.x, down.z)   # the lowest point of the rim, just outside it
	low = low.normalized() if low.length() > 0.05 else Vector2.RIGHT
	_pour.position = Vector3(low.x, 0, low.y) * (mouth.x + 0.006) + Vector3(0, deep, 0)
	# The surface: level in the world, as wide as the vessel is there. The last of a basin's water draws in toward its drain.
	var level := clampf(water / holds, 0.0, 1.0)
	_surface.visible = water > 0.002
	var half := bottom.lerp(mouth, level) * (minf(1.0, sqrt(water / (holds * 0.03))) if drains > 0.0 else 1.0)
	var flat := Basis.IDENTITY if round else global_basis.orthonormalized()
	_surface.global_transform = Transform3D(flat.scaled_local(Vector3(half.x, 1, half.y)), surface())
	var height := level * deep
	if absf(height - _told) >= TELLS or (height > 0.0) != (_told > 0.0):
		_told = height
		level_changed.emit()
