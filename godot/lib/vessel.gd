# Something that holds liquid: a cup, a bottle, a sink's basin, a bath.
#
# Liquid that falls into its mouth fills it (lib/water.gd) and blends its colour (clear tap water,
# golden malt beer). You see the surface rise and ripple. Tip it, and what it can no longer hold runs
# out at the lowest point of its rim, as a stream of its own: into the sink, another cup, or onto the
# floor. One that `drains` (a basin) spreads across the basin floor while running, then draws inward
# into the drain and empties by itself.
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
var sealed := false   # a capped bottle neither catches drops nor pours out until uncapped
var liquid := Water.COLOUR
var deep := 0.1       # metres from its bottom to its mouth
var bottom := Vector2(0.03, 0.03)   # half its width and length inside, at the bottom...
var mouth := Vector2(0.04, 0.04)    # ...and at the mouth
var body: CollisionObject3D         # its own solid shape, which its water falls past
var _surface: MeshInstance3D
var _surface_mat: ShaderMaterial
var _pour: Water
var _ripple := 0.0
var _told := 0.0      # how high its water stood, in metres, when it last said level_changed


# For a cup or bottle: its shape is measured from its mesh. `way` is the way its mouth faces, in the mesh's own frame.
static func of(part: MeshInstance3D, way: Vector3) -> Vessel:
	var vessel := Vessel.new()
	var box := part.mesh.get_aabb()
	var up := way.normalized()
	var side := Vector3.FORWARD if absf(up.x) > 0.9 else Vector3.RIGHT
	side = (side - up * side.dot(up)).normalized()
	var fwd := side.cross(up).normalized()
	vessel.deep = box.size.dot(up.abs())
	var max_bowl_r := minf(box.size.dot(side.abs()), box.size.dot(fwd.abs())) * 0.5
	# Centre on the vessel's bottom footprint so a side handle (mug, coffee pot, saucepan) never shifts or widens the water disc!
	var base_origin := box.get_center() - up * (vessel.deep * 0.5)
	var base_basis := Basis(side, up, fwd)
	var probe_inv := Transform3D(base_basis, base_origin).affine_inverse()
	var foot_min := Vector2(INF, INF)
	var foot_max := Vector2(-INF, -INF)
	var foot_n := 0
	for surface in part.mesh.get_surface_count():
		for corner: Vector3 in part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var p := probe_inv * corner
			if p.y < vessel.deep * 0.16:
				foot_min = foot_min.min(Vector2(p.x, p.z))
				foot_max = foot_max.max(Vector2(p.x, p.z))
				foot_n += 1
	if foot_n > 0:
		var foot_mid := (foot_min + foot_max) * 0.5
		base_origin += side * foot_mid.x + fwd * foot_mid.y
	vessel.transform = Transform3D(base_basis, base_origin)
	var ends := [0.0, 0.0]   # how wide it is at the bottom and at the mouth
	var to_own := vessel.transform.affine_inverse()
	for surface in part.mesh.get_surface_count():
		for corner: Vector3 in part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var p := to_own * corner
			var r := Vector2(p.x, p.z).length()
			if r > max_bowl_r * 1.06:   # ignore protruding handles
				continue
			var end := 0 if p.y < vessel.deep * 0.2 else 1 if p.y > vessel.deep * 0.8 else -1
			if end >= 0:
				ends[end] = maxf(ends[end], minf(r, max_bowl_r))
	if ends[1] <= 0.005:
		ends[1] = max_bowl_r
	if ends[0] <= 0.005:
		ends[0] = ends[1]
	vessel.bottom = Vector2.ONE * maxf(ends[0], 0.012) * WALL
	vessel.mouth = Vector2.ONE * maxf(ends[1], 0.010) * WALL
	vessel.holds = maxf(PI * vessel.deep / 3.0 * (ends[0] * ends[0] + ends[0] * ends[1] + ends[1] * ends[1]) * WALL * WALL * 1000.0, 0.05)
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
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(2.0, 2.0)
	_surface.mesh = sheet
	_surface_mat = Water.surface_paint(liquid, round)
	_surface.material_override = _surface_mat
	_surface.top_level = true
	_surface.visible = false
	add_child(_surface)
	_pour = Water.new()
	_pour.from = self
	_pour.liquid = liquid
	if body:
		_pour.past = [body.get_rid()]
	add_child(_pour)


func set_liquid(colour: Color) -> void:
	liquid = colour
	if _surface_mat:
		_surface_mat.set_shader_parameter("water", liquid)
	if _pour:
		_pour.set_liquid(liquid)


func stir_ripples() -> void:
	_ripple = 1.0


# Where a drop falling straight down from `from` would enter its mouth: how high that is in the world,
# or -INF if it would miss, or the mouth is turned away or sealed.
func catches(from: Vector3) -> float:
	if sealed:
		return -INF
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


# Liquid poured into it, each litre counting `gain` litres. Blends the liquid colour by volume.
func add(litres: float, colour := Water.COLOUR) -> void:
	var added := litres * gain
	var after := minf(water + added, maxf(water, holds + POURS))
	if after > 0.0001 and added > 0.0:
		set_liquid(liquid.lerp(colour, clampf(added / after, 0.0, 1.0)))
	water = after


# The middle of its water's surface, in the world.
func surface() -> Vector3:
	return global_transform * Vector3(0, maxf(0.004, clampf(water / holds, 0.0, 1.0) * deep), 0)


func tidy() -> void:
	water = 0.0
	set_liquid(Water.COLOUR)


func _process(dt: float) -> void:
	var holder_part := get_parent() as Node3D
	var owner_carried: Carried = holder_part.get_meta("carried") if holder_part and holder_part.has_meta("carried") else null
	if (owner_carried and owner_carried.broken) or (holder_part and not holder_part.visible):   # it broke (ignore RoomView hiding whole rooms)
		water = 0.0
	if water <= 0.0 and _told == 0.0 and _pour.flow == 0.0 and not _surface.visible:
		return   # empty, and already drawn so: nothing to do this frame
	water = maxf(water - water * drains * dt, 0.0)
	_ripple = move_toward(_ripple, 0.0, dt * 1.4)
	if _surface_mat:
		_surface_mat.set_shader_parameter("ripple", _ripple)
		_surface_mat.set_shader_parameter("round_shape", 1.0 if round else 0.0)
	# Tipped (and unsealed), it keeps less; over the brim, none of the extra.
	var out := 0.0
	var down := global_basis.orthonormalized().inverse() * Vector3.DOWN
	if not sealed:
		var tip := mouth.x / maxf(deep, 0.01) * Vector2(down.x, down.z).length() / maxf(-down.y, 0.0001) if down.y < 0.0 else INF
		var keeps := holds * (1.0 - tip if tip < 0.5 else 0.25 / tip)
		out = clampf(water - keeps, 0.0, POURS * dt)
		water -= out
	_pour.set_liquid(liquid)
	_pour.flow = out / dt / Water.FULL if dt > 0.0 else 0.0
	var low := Vector2(down.x, down.z)   # the lowest point of the rim, just outside it
	low = low.normalized() if low.length() > 0.05 else Vector2.RIGHT
	_pour.position = Vector3(low.x, 0, low.y) * (mouth.x + 0.006) + Vector3(0, deep, 0)
	# The surface: level in the world. A draining sink basin wets right across its bottom as soon as a tap
	# runs (~0.07 L), then draws smoothly inward into the drain when shut off.
	var level := clampf(water / maxf(holds, 0.001), 0.0, 1.0)
	_surface.visible = water > 0.0015 and not sealed
	var spread := 1.0
	if drains > 0.05:
		var wet_full := clampf(holds * 0.008, 0.025, 0.08)
		spread = minf(0.97, pow(clampf(water / wet_full, 0.0, 1.0), 0.36))
	var half := bottom.lerp(mouth, level) * spread
	var flat := Basis.IDENTITY if round else global_basis.orthonormalized()
	_surface.global_transform = Transform3D(flat.scaled_local(Vector3(maxf(half.x, 0.002), 1.0, maxf(half.y, 0.002))), surface())
	var height := level * deep
	if absf(height - _told) >= TELLS or (height > 0.0) != (_told > 0.0):
		_told = height
		level_changed.emit()
