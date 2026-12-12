# The lighter-fluid bottle at the living-room fireplace, as the Quest playtests found it:
# - held, it sits upright in the fist with its nozzle ahead, and the hand you see is your own, shut round it;
# - squirted onto a lit fire, the fluid flares it at once, and none of it lies on the logs as wet fluid;
# - it pours only what its thin stream carries, so a full bottle lasts 15-25 s of squeezing;
# - sprayed through a flame, the stream catches, and what it lands on burns rather than lying wet;
# - a wet line laid on the hearth up to the logs catches when they are lit, and burns back along its length;
# - sprayed up the fireplace's brick front onto lit logs, it lies on the wall too, and catches there.
# The bottle lives on the back-yard patio, so this needs the living room and the back yard.
extends RefCounted

const ROOM := "living-room"
const OUT := Vector3.RIGHT   # the fireplace is on the living room's west wall: out of it is east

var fp: Node   # the fireplace
var lf: Node   # the patio's lighter-fluid bottle
var trail: FluidTrail
var c: Vector3   # the fireplace's coals


func run(t: Node) -> void:
	var lighter: Node = null
	for b: Node in t.app.house.behaviours:
		var path: String = b.get_script().resource_path
		var room: String = b.get_meta("room").name
		if path.ends_with("/fireplace.gd") and room == ROOM:
			fp = b
		elif path.ends_with("/grill_lighter.gd") and room == ROOM:
			lighter = b
		elif path.ends_with("/lighter_fluid.gd") and room == "back-yard":
			lf = b
	t.check("the living room has its fireplace and mantel lighter, and the patio a bottle of lighter fluid", fp != null and lighter != null and lf != null)
	if fp == null or lighter == null or lf == null:
		return
	c = fp.coals_world()
	trail = FluidTrail.for_house(t.app.house, t.app)
	var at: Vector3 = lf.carried.body.global_transform * lf.carried.box.get_center()
	await t._go(t.left, at + Vector3(0, 0.2, 0))
	await t._go(t.left, at)
	await t._grip(t.left, true)
	t.check("a hand takes the lighter fluid", lf.carried.holder == t.left)
	if lf.carried.holder != t.left:
		return
	await t._carry(t.left, c + OUT * 0.6 + Vector3(0, 0.9, 0), 30)   # carried in from the patio
	await _in_the_fist(t)
	await _onto_lit_fire(t)
	await _lasts(t)
	await _through_a_flame(t, lighter)
	await _to_lit_logs(t)
	await _up_the_wall(t)


# The playtest's twisted hand: the bottle turned itself in the hand after the fingers had shut on it, and
# the hand you see, riding on the bottle, turned with it.
func _in_the_fist(t: Node) -> void:
	var h: XRController3D = t.left
	await t._frames(10)
	var own: bool = lf.has_method("hold_in") and lf.carried._grip.is_equal_approx(lf.hold_in(h))
	t.check("held, the bottle is in its own hold (%s)" % own, own)
	var to_hand := h.global_transform.affine_inverse()
	var nozzle: Vector3 = (to_hand.basis * lf.spout_dir()).normalized()
	var spout: Vector3 = to_hand * lf.spout_world()
	var middle: Vector3 = to_hand * (lf.carried.body.global_transform * lf.carried.box.get_center())
	var off := Hands.GRIP - middle
	var palm_to_axis := (off - nozzle * off.dot(nozzle)).length()
	t.check("upright in the palm with its nozzle ahead: leaning %.0f degrees forward, nozzle %.0f cm above the palm, the bottle's middle %.1f cm from it"
			% [rad_to_deg(atan2(-nozzle.z, nozzle.y)), spout.y * 100.0, palm_to_axis * 100.0],
			nozzle.y > 0.7 and -nozzle.z > 0.3 and spout.y > 0.05 and palm_to_axis < 0.04)
	var seen := Hands.collision_hand(h)
	var wrap := Hands.fingers(h)
	t.check("the player has a hand model", seen != null and wrap != null)
	if seen == null or wrap == null:
		return
	var turned := rad_to_deg(seen.global_basis.get_rotation_quaternion().angle_to(h.global_basis.get_rotation_quaternion()))
	var moved := seen.global_position.distance_to(h.global_position)
	t.check("the hand you see is on your real hand, not turned with the bottle (%.1f degrees, %.1f cm off)" % [turned, moved * 100.0], turned < 8.0 and moved < 0.03)
	var shut := ["Index", "Middle", "Ring"].filter(func(f: String) -> bool: return wrap.curl.get(f, 0.0) > 0.05).size()
	t.check("its fingers are shut round the bottle and the thumb is not bent back (%s)" % [wrap.curl], shut == 3 and wrap.curl.get("Thumb", -1.0) > -0.2)


func _onto_lit_fire(t: Node) -> void:
	fp.add_lighter_fluid(0.02)
	fp.ignite()
	# From 30 cm out and 50 cm up, onto the top log: the stream lands on it, as in the playtest.
	await _aim(t, c + OUT * 0.3 + Vector3(0, 0.5, 0), c + Vector3(-0.06, 0.25, 0.1))
	var flares := _flares(t)
	var full: float = lf.fluid_left
	t.triggering[t.left] = true
	await t._frames(8)
	var flared := _flares(t) - flares
	await t._frames(22)
	t.triggering[t.left] = false
	await t._frames(10)
	t.check("lighter fluid squirted onto a lit fire flares it at once (%d flares in 8 frames)" % flared, flared > 0 and fp.lit)
	var wet := _wet_drawn_in_bed()
	t.check("and none of it lies on the logs as wet fluid (%d wet points drawn there, %.3f L poured)" % [wet, full - lf.fluid_left],
			wet == 0 and full - lf.fluid_left > 0.005)   # 30 ticks of a thin stream: about 10 ml
	await _clear(t)


# A bottle lasts: a full squeeze held 5 s pours only what the thin stream carries, and most of the bottle is
# left, so it runs dry only after 15-25 s of squeezing, as a real one does.
func _lasts(t: Node) -> void:
	await _aim(t, c + OUT * 0.9 + Vector3(0, 0.7, -0.5), c + OUT * 1.7 + Vector3(0, -0.25, -0.5))   # onto the carpet
	var full: float = lf.fluid_left
	t.thumbing[t.left] = true   # the thumb button squeezes it all the way
	await t._frames(5 * Engine.physics_ticks_per_second)
	t.thumbing[t.left] = false
	await t._frames(3)
	var poured: float = full - lf.fluid_left
	var lasts := full / maxf(poured / 5.0, 0.0001)
	t.check("a full squeeze held 5 s pours %.0f ml and leaves most of the bottle (%.2f L left)" % [poured * 1000.0, lf.fluid_left],
			poured > 0.0 and lf.fluid_left > 0.6 * lf.CAPACITY)
	t.check("so a full bottle lasts %.1f s of squeezing hard" % lasts, lasts > 15.0 and lasts < 25.0)
	await _clear(t)


func _through_a_flame(t: Node, lighter: Node) -> void:
	# Across the room, onto the carpet, with the mantel lighter's flame held in the stream a hand's width
	# from the nozzle.
	var from := c + OUT * 0.9 + Vector3(0, 0.7, -0.5)
	await _aim(t, from, c + OUT * 1.7 + Vector3(0, -0.25, -0.5))
	var speed: float = lerpf(lf.JET_SPEED_MIN, lf.JET_SPEED_MAX, 0.9)
	var start: Vector3 = lf.spout_world() + lf.spout_dir() * 0.006
	var along: Vector3 = start + lf.spout_dir() * speed * 0.05 + Vector3(0, -4.9 * 0.05 * 0.05, 0)
	lighter.set_lit(true)
	lighter.prop.global_position += along - lighter.flame_points()[0]
	await t._frames(2)
	t.triggering[t.left] = true
	await t._frames(20)
	var alight: bool = lf.get("stream_alight") == true
	t.triggering[t.left] = false
	await t._frames(10)
	var burning := trail.nodes.filter(func(nd: Dictionary) -> bool: return nd.burning).size()
	t.check("sprayed through a lighter's flame, the stream catches (%s)" % alight, alight)
	t.check("and what it lands on burns (%d of %d places burning), none of it drawn wet (%d points)" % [burning, trail.nodes.size(), _wet_drawn()],
			trail.nodes.size() > 0 and burning == trail.nodes.size() and _wet_drawn() == 0)
	lighter.set_lit(false)
	await _clear(t)


func _to_lit_logs(t: Node) -> void:
	# A wet line along the hearth, from 70 cm out to 30 cm from the logs, laid while the fire is out.
	var from := c + OUT * 0.6 + Vector3(0, 0.55, 0.45)
	var line := func(k: float) -> Vector3: return c + OUT * lerpf(0.7, 0.3, k) + Vector3(0, 0, 0.12)
	await _aim(t, from, line.call(0.0))
	t.triggering[t.left] = true
	for k in 40:
		_point(t, line.call(k / 39.0))
		await t._frames(1)
	t.triggering[t.left] = false
	await t._frames(5)
	var laid := trail.nodes.size()
	var nearest := INF
	for nd in trail.nodes:
		nearest = minf(nearest, (nd.pos as Vector3).distance_to(c))
	t.check("a wet line of lighter fluid lies on the hearth (%d places, the nearest %.2f m from the logs), unlit" % [laid, nearest],
			laid >= 3 and trail.nodes.all(func(nd: Dictionary) -> bool: return not nd.burning))
	fp.add_lighter_fluid(0.02)
	fp.ignite()
	await t._frames(72)
	var burning := trail.nodes.filter(func(nd: Dictionary) -> bool: return nd.burning).size()
	t.check("the logs lit, the line catches from them and burns along its length (%d of %d places burning, %d wet points drawn)" % [burning, trail.nodes.size(), _wet_drawn()],
			trail.nodes.size() > 0 and burning == trail.nodes.size() and _wet_drawn() == 0)
	await _clear(t)


func _up_the_wall(t: Node) -> void:
	fp.add_lighter_fluid(0.02)
	fp.ignite()
	# From 70 cm out, up the brick front beside the firebox (10 cm out from the coals), then across into
	# the fire. Aimed a little high: the stream drops on the way.
	var from := c + OUT * 0.7 + Vector3(0, 0.1, 0.42)
	var up := func(k: float) -> Vector3:
		if k < 0.6:
			return c + Vector3(0.1, lerpf(-0.05, 0.3, k / 0.6), 0.42)
		return c + Vector3(lerpf(0.1, 0.0, (k - 0.6) / 0.4), 0.3, lerpf(0.42, 0.1, (k - 0.6) / 0.4))
	await _aim(t, from, up.call(0.0))
	t.triggering[t.left] = true
	for k in 40:
		_point(t, up.call(k / 39.0))
		await t._frames(1)
	t.triggering[t.left] = false
	await t._frames(30)
	var on_wall := trail.nodes.filter(func(nd: Dictionary) -> bool: return absf((nd.normal as Vector3).y) < 0.5).size()
	var burning := trail.nodes.filter(func(nd: Dictionary) -> bool: return nd.burning).size()
	t.check("sprayed up the fireplace's front onto lit logs, the fluid lies on the wall (%d of %d places) and catches (%d burning, %d wet points drawn)" % [on_wall, trail.nodes.size(), burning, _wet_drawn()],
			on_wall > 0 and burning == trail.nodes.size() and _wet_drawn() == 0)
	await _clear(t)


# Holds the bottle with its nozzle at `from`, pointing at `to`.
func _aim(t: Node, from: Vector3, to: Vector3) -> void:
	var nozzle: Vector3 = t.left.global_basis.inverse() * lf.spout_dir()
	t.left.global_basis = Basis(Quaternion(nozzle.normalized(), (to - from).normalized()))
	for k in 3:
		await t._go(t.left, t.left.global_position + from - lf.spout_world(), 8)


# Turns the bottle in the hand to point at `to`.
func _point(t: Node, to: Vector3) -> void:
	var nozzle: Vector3 = t.left.global_basis.inverse() * lf.spout_dir()
	t.left.global_basis = Basis(Quaternion(nozzle.normalized(), (to - lf.spout_world()).normalized()))


# Sounds of fluid catching fire, playing now.
func _flares(t: Node) -> int:
	var n := 0
	for p in t.get_tree().current_scene.get_children():
		if p is AudioStreamPlayer3D and (p as AudioStreamPlayer3D).stream != null and "fluid_ignite" in (p as AudioStreamPlayer3D).stream.resource_path:
			n += 1
	return n


# The corners of the wet fluid drawn on the house's surfaces.
func _wet_points() -> PackedVector3Array:
	if not trail._wet_mi.visible or trail._wet_mesh.get_surface_count() == 0:
		return PackedVector3Array()
	return trail._wet_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


func _wet_drawn() -> int:
	return _wet_points().size()


func _wet_drawn_in_bed() -> int:
	return Array(_wet_points()).filter(func(v: Vector3) -> bool: return Fire.in_bed(c, v)).size()


# The fire out, the trail gone and the bottle full again, for the next check.
func _clear(t: Node) -> void:
	fp.tidy()
	trail.tidy()
	lf.fluid_left = lf.CAPACITY   # not lf.tidy(): that sets it down, and the hand still holds it
	await t._frames(3)
