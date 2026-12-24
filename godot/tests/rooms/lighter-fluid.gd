# The lighter-fluid bottle at the living-room fireplace, as the Quest playtests found it:
# - held, it sits upright in the fist with its nozzle ahead, and the hand you see is your own, shut round it;
# - squirted onto a lit fire, the fluid flares it at once, and none of it lies on the logs as wet fluid;
# - it pours only what its thin stream carries, so a full bottle lasts 15-25 s of squeezing;
# - sprayed through a flame, the stream catches, and what it lands on burns rather than lying wet;
# - a wet line laid on the hearth up to the logs catches when they are lit, and burns back along its length;
# - sprayed up the fireplace's brick front onto lit logs, it lies on the wall too, and catches there;
# - sprayed at the ceiling it drips to the floor, aimed level it lands past where the stream is drawn, and
#   sprayed up at the top of the firebox it drips onto the logs: every litre poured lands somewhere;
# - fluid reaching dry logs while a trail beside them burns lights them;
# - rain never puts out the fireplace, or fluid burning on the hearth.
# The bottle lives on the back-yard patio, so this needs the living room and the back yard.
extends RefCounted

const ROOM := "living-room"
const OUT := Vector3.RIGHT   # the fireplace is on the living room's west wall: out of it is east
const FLAME := Vector3(0.042, 0.21, 0.042)   # a trail's burning spot licks this far to each side and stands this tall (FluidTrail.FLAME_W, FLAME_H)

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
	await _lands_on_logs(t)
	await _off_the_ceiling(t)
	await _past_the_stream_drawn(t)
	await _drips_onto_the_logs(t)
	await _trail_to_logs(t, lighter, true)
	await _trail_to_logs(t, lighter, false)
	await _rain_spares_the_hearth(t)
	await _loose_bottle(t)


# Let the regular Grabber release the bottle and the rigid body carry it the rest of the way.
func _drop(t: Node, coals: Vector3, litres: float) -> void:
	if lf.carried.holder == null:
		t.app.grabber.take(t.left, lf.carried)
	lf.fluid_left = litres
	lf._update_fluid_gauge()
	var body: RigidBody3D = lf.carried.body
	body.global_transform = Transform3D(Basis.IDENTITY, coals + Vector3.UP * 0.43 - lf.carried.box.get_center())
	body.linear_velocity = Vector3.DOWN * 1.5
	body.angular_velocity = Vector3.ZERO
	t.squeezing[t.left] = false
	t.app.grabber.release(t.left)


# Count the pale puffs that are actually on screen, ignoring the fire's own orange ones.
func _puff_sizes(t: Node, coals: Vector3) -> Array[float]:
	var sizes: Array[float] = []
	var pool: Node = t.get_tree().root.get_node_or_null("Fire puffs")
	if pool != null:
		for puff in pool.get_children():
			if puff.visible and puff.global_position.distance_to(coals) < 0.7 and Color(Fire._puff_paint.find_key(puff.material_override), 1.0).is_equal_approx(Color(0.92, 0.95, 0.98)):
				sizes.append(puff.max_radius)
	return sizes


func _loose_bottle(t: Node) -> void:
	var grill: Node = t._behaviour("barbecue", "back-yard")
	t.check("the patio has its grill", grill != null)
	if grill == null:
		return
	_drop(t, c, lf.CAPACITY)
	await t._frames(20)
	t.check("a cold hearth leaves the loose bottle alone",
			lf.fluid_left == lf.CAPACITY and lf.popped_litres == 0.0 and not fp.lit and _puff_sizes(t, c).is_empty())
	fp.add_lighter_fluid(0.004)
	fp.ignite()
	_drop(t, c, 0.0)
	await t._frames(20)
	t.check("an empty bottle is quiet at the lit hearth",
			lf.popped_litres == 0.0 and not lf.is_physics_processing() and _puff_sizes(t, c).is_empty())
	_drop(t, c, lf.CAPACITY)
	t.app.grabber.take(t.left, lf.carried)
	t.check("catching the bottle cancels the toss", lf._flight_left == 0.0 and lf.carried.holder == t.left)
	_drop(t, c, lf.CAPACITY)
	await t._frames(20)
	var spent: float = lf.CAPACITY if Settings.pc_detail else 0.0
	var full := _puff_sizes(t, c)
	t.check("only PC uses the full bottle for one cartoon puff at the hearth (%.3f L, %s)" % [lf.popped_litres, full],
			full.size() == int(Settings.pc_detail) and lf.popped_litres == spent
			and lf.fluid_left == lf.CAPACITY - spent and lf._gauge_mi.visible != Settings.pc_detail)
	t.check("the puff leaves the hearth and floor alone", fp.lit and fp.fluid_litres == 0.0 and trail.nodes.is_empty())
	await t._frames(Engine.physics_ticks_per_second)
	t.check("the puff fades and the bottle sleeps without a repeat",
			lf.popped_litres == spent and not lf.is_physics_processing() and _puff_sizes(t, c).is_empty())
	lf.tidy()
	t.check("Tidy restores the gauge and clears the toss",
			lf.fluid_left == lf.CAPACITY and lf._gauge_mi.visible and lf.popped_litres == 0.0 and not lf.is_physics_processing())
	grill.ignite()
	var count: int = grill.fireball_count
	_drop(t, grill.coals_world(), lf.CAPACITY * 0.5)
	await t._frames(20)
	var half := _puff_sizes(t, grill.coals_world())
	t.check("a half bottle at the grill gives a smaller puff on PC (%.3f L, %s)" % [lf.popped_litres, half],
			half.size() == int(Settings.pc_detail) and (half.is_empty() or (not full.is_empty() and half[0] < full[0]))
			and lf.popped_litres == spent * 0.5 and lf.fluid_left == (lf.CAPACITY - spent) * 0.5)
	t.check("the grill does not flare or spill",
			grill.lit and grill.fireball_count == count and grill.fluid_litres == 0.0 and trail.nodes.is_empty())
	grill.tidy()
	fp.tidy()
	lf.tidy()
	lf.carried.tidy()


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


# The playtest: "it hits a hitbox above and in front" of the logs. It stopped wherever it first came into
# the fire's bed (Fire.BED), up to 26 cm above them. Aimed at them from the front and from above, it lands
# on them, where you see them.
func _lands_on_logs(t: Node) -> void:
	var seen := [fp.room.find_child("fireplace", true, false), fp._hearth_root.get_node("Embers")]
	for aim in [["from the front", c + OUT * 0.6 + Vector3(0, 0.3, -0.05), c + Vector3(0, 0.26, -0.05)],
			["from above", c + OUT * 0.2 + Vector3(0, 0.6, -0.05), c + Vector3(-0.03, 0.15, -0.05)]]:
		await _aim(t, aim[1], aim[2])
		t.triggering[t.left] = true
		await t._frames(6)
		var tip := stream_tip(lf)
		var want := seen_landing(lf, seen)
		t.triggering[t.left] = false
		await t._frames(3)
		t.check("aimed at the logs %s, the stream lands on them where you see them (%.1f cm off, at %s from their root)" % [aim[0], tip.distance_to(want) * 100.0, want - c],
				want != Vector3.INF and Fire.in_bed(c, want) and want.y > c.y - 0.03 and tip.distance_to(want) < 0.03)
	await _clear(t)


# The review's probe: the bottle held 1.75 m up, squeezed hard and aimed up, reaches the living room's
# 2.44 m ceiling. What it pours drips off onto the floor below, all of it. (The drip was cast only 2 m
# down, so it reached nothing and the litres were lost.)
func _off_the_ceiling(t: Node) -> void:
	var spot := c + OUT * 1.5 + Vector3(0, 0, 0.3)
	var floor_y := _floor_under(t, spot)
	var from := Vector3(spot.x, floor_y + 1.75, spot.z)
	await _aim(t, from, from + Vector3(0.25, 1.0, 0.0))
	var spilt: float = lf.spilt_litres
	var full: float = lf.fluid_left
	t.thumbing[t.left] = true   # all the way: the stream rises about 80 cm
	await t._frames(20)
	var tip := stream_tip(lf)
	t.thumbing[t.left] = false
	await t._frames(3)
	var poured: float = full - lf.fluid_left
	var on_floor := trail.nodes.filter(func(nd: Dictionary) -> bool: return absf((nd.pos as Vector3).y - floor_y) < 0.02).size()
	t.check("aimed up from 1.75 m, the stream reaches the ceiling (%.2f m up) and drips onto the floor: %d of %d places on the floor, holding %.1f of the %.1f ml poured, %.1f ml spilt"
			% [tip.y - floor_y, on_floor, trail.nodes.size(), _trail_litres() * 1000.0, poured * 1000.0, (lf.spilt_litres - spilt) * 1000.0],
			tip.y - floor_y > 2.35 and trail.nodes.size() > 0 and on_floor == trail.nodes.size() and absf(_trail_litres() - poured) < 0.00001 and lf.spilt_litres == spilt)
	await _clear(t)


# Aimed level from 1.6 m up and squeezed hard, the stream drawn falls only 72 cm and ends in the air. What
# it pours still lands, further on, where its arc meets something, and none of it is lost in the air.
func _past_the_stream_drawn(t: Node) -> void:
	var spot := c + OUT * 1.0 + Vector3(0, 0, 0.3)
	var floor_y := _floor_under(t, spot)
	var from := Vector3(spot.x, floor_y + 1.6, spot.z)
	await _aim(t, from, from + OUT)
	var spilt: float = lf.spilt_litres
	var full: float = lf.fluid_left
	t.thumbing[t.left] = true
	await t._frames(15)
	var tip := stream_tip(lf)
	t.thumbing[t.left] = false
	await t._frames(3)
	var poured: float = full - lf.fluid_left
	var out := func(p: Vector3) -> float: return Vector2(p.x - from.x, p.z - from.z).length()
	var beyond := trail.nodes.filter(func(nd: Dictionary) -> bool: return out.call(nd.pos) > out.call(tip) + 0.1).size()
	t.check("aimed level from 1.6 m up, the stream drawn ends in the air (%.2f m above the floor, %.2f m out); what it pours lands further on: %d of %d places beyond it, holding %.1f of the %.1f ml poured, %.1f ml spilt"
			% [tip.y - floor_y, out.call(tip), beyond, trail.nodes.size(), _trail_litres() * 1000.0, poured * 1000.0, (lf.spilt_litres - spilt) * 1000.0],
			tip.y - floor_y > 0.4 and trail.nodes.size() > 0 and beyond == trail.nodes.size() and absf(_trail_litres() - poured) < 0.00001 and lf.spilt_litres == spilt)
	await _clear(t)


# Sprayed up into the firebox from low in front, at its top over the logs: the fluid drips off it onto the
# logs and soaks them, as fluid landing on them does. (The drip was laid where it landed, as the trail, not
# fed to the fire.)
func _drips_onto_the_logs(t: Node) -> void:
	await _aim(t, c + OUT * 0.4 + Vector3(0, 0.1, 0), c + Vector3(0, 0.75, 0))
	t.triggering[t.left] = true
	await t._frames(12)
	var tip := stream_tip(lf)
	t.triggering[t.left] = false
	await t._frames(3)
	t.check("sprayed up at the top of the firebox (it lands %.2f m above the logs' root, %.2f m out), it drips onto the logs: %.1f ml on them, %d places laid elsewhere"
			% [tip.y - c.y, tip.x - c.x, fp.fluid_litres * 1000.0, trail.nodes.size()],
			tip.y - c.y > 0.45 and fp.fluid_litres > 0.001 and trail.nodes.is_empty())
	await _clear(t)


# Rain puts out fires under the open sky (lib/rain_runoff.gd, Fire.douse), and never the fireplace. Logs
# with a little fluid on them, lit by fluid burning on the hearth beside them, burn on through a shower at
# full heat, and so does the fluid on the hearth, while a patch alight out on the patio goes out at once.
func _rain_spares_the_hearth(t: Node) -> void:
	var weather: Node = t.app.weather
	var mode: String = weather.mode
	var season: String = weather.season
	weather.configure("clear", "summer")
	var hearth := c + OUT * 0.24 + Vector3(0, 0, 0.1)
	hearth.y = _floor_under(t, hearth + Vector3(0, 0.3, 0))
	fp.add_lighter_fluid(0.004)
	trail.deposit(hearth, Vector3.UP, 0.01, true)
	t.check("fluid burning on the hearth beside logs with a little fluid on them lights them (fire %s)" % ("lit" if fp.lit else "out"), fp.lit)
	var patio := Vector3(4.8, -0.328, -7.8)   # out under the sky, as in rain-runoff.gd
	trail.deposit(patio, Vector3.UP, 0.01, true)
	weather.configure("rain", "summer")
	await t._frames(2 * Engine.physics_ticks_per_second)
	var on_hearth := trail.nodes.filter(func(nd: Dictionary) -> bool: return nd.burning and (nd.pos as Vector3).distance_to(hearth) < 0.1).size()
	var on_patio := trail.nodes.filter(func(nd: Dictionary) -> bool: return (nd.pos as Vector3).distance_to(patio) < 0.3).size()
	t.check("2 s into a shower the patch alight on the patio is out (%d left), the fluid on the hearth burns on (%d) and so does the fire, at full heat (%s, %.2f)"
			% [on_patio, on_hearth, "lit" if fp.lit else "out", fp._burn_heat], on_patio == 0 and on_hearth > 0 and fp.lit and fp._burn_heat == 1.0)
	await t._frames(3 * Engine.physics_ticks_per_second)
	t.check("5 s in, the fire still burns at full heat (%s, %.2f)" % ["lit" if fp.lit else "out", fp._burn_heat], fp.lit and fp._burn_heat == 1.0)
	weather.configure(mode, season)
	await _rain_drained(t)
	await _clear(t)


# The playtest: "a fire trail leading up to soaked logs (even a bit of fluid on the log) should ignite".
# A short squirt on the logs (less than a lighter needs to light them), then swept out across the hearth
# and the floor to a metre out, lit there: the flame runs back along it and lights the logs. Laid the same
# way from the hearth's edge, with no fluid on the logs, it burns up to them and they stay dry and unlit:
# a few seconds of burning fluid beside dry logs only blackens them.
func _trail_to_logs(t: Node, lighter: Node, soaked: bool) -> void:
	# Walking back from the logs (or the hearth's edge), the bottle held 35 cm up and 12 cm behind where it lands.
	var path := func(k: float) -> Vector3:
		return c + OUT * lerpf(0.0 if soaked else 0.12, 1.15, k) + Vector3(0, -0.2, 0.1)
	_hold(t, path.call(0.0) + OUT * 0.12 + Vector3(0, 0.35, 0), path.call(0.0) + (Vector3(0, 0.3, 0) if soaked else Vector3.ZERO))
	await t._frames(10)
	t.triggering[t.left] = true
	if soaked:
		await t._frames(10)   # about 4 ml on the logs
	for k in 60:
		var at: Vector3 = path.call(k / 59.0)
		_hold(t, at + OUT * 0.12 + Vector3(0, 0.35, 0), at)
		await t._frames(1)
	t.triggering[t.left] = false
	await t._frames(3)
	var far := {}
	var near := INF
	for nd in trail.nodes:
		near = minf(near, (nd.pos as Vector3).distance_to(c))
		if far.is_empty() or (nd.pos as Vector3).distance_to(c) > (far.pos as Vector3).distance_to(c):
			far = nd
	var wet: float = fp.fluid_litres
	t.check("%s, a trail lies from %.2f m to %.2f m out from the logs, its flame reaching them (%s)" % ["a little fluid on the logs (%.1f ml, a lighter needs %.0f)" % [wet * 1000.0, fp.IGNITION_FUEL * 1000.0] if soaked else "the logs dry",
			near, (far.pos as Vector3).distance_to(c) if not far.is_empty() else 0.0, reaches(trail, c)],
			not far.is_empty() and (far.pos as Vector3).distance_to(c) > 0.9 and reaches(trail, c) and ((wet > 0.0 and wet < fp.IGNITION_FUEL) if soaked else wet == 0.0) and not fp.lit)
	if far.is_empty():
		await _clear(t)
		return
	var home: Vector3 = lighter.prop.global_position
	lighter.set_lit(true)
	lighter.prop.global_position += (far.pos as Vector3) + Vector3(0, 0.03, 0) - lighter.flame_points()[0]
	await t._frames(10)
	lighter.set_lit(false)
	lighter.prop.global_position = home
	await t._frames(80)
	var burnt := trail.nodes.filter(func(nd: Dictionary) -> bool: return nd.burning).size()
	if soaked:
		t.check("lit a metre out, the trail burns back to the logs and lights them (%d of %d places burning, fire %s)" % [burnt, trail.nodes.size(), "lit" if fp.lit else "out"], fp.lit)
	else:
		t.check("lit a metre out, the trail burns back to the dry logs and they stay unlit (%d of %d places burning, fire %s)" % [burnt, trail.nodes.size(), "lit" if fp.lit else "out"],
				not fp.lit and burnt == trail.nodes.size())
		# The review's probe: fluid reaching the logs while the trail beside them still burns lights them
		# too, not only fluid on them before it caught. 4 ml, handed over as a stream landing on them does
		# (lighter_fluid.gd _feed): less than a lighter needs.
		var burning_by := reaches(trail, c, true)
		fp.add_lighter_fluid(0.004)
		await t._frames(30)
		t.check("then 4 ml reaching the dry logs while the trail beside them still burns (%s) lights them (fire %s)" % [burning_by, "lit" if fp.lit else "out"],
				burning_by and fp.lit)
	await _clear(t)


# Whether some spot of the trail (burning now, if `burning`; else once it burns) licks into the bed of the
# fire whose coals are at `coals`.
static func reaches(fluid: FluidTrail, coals: Vector3, burning := false) -> bool:
	var bed := AABB(coals + Fire.BED.position, Fire.BED.size)
	return fluid.nodes.any(func(nd: Dictionary) -> bool: return (nd.burning or not burning) and bed.intersects(AABB(nd.pos, Vector3(0, FLAME.y, 0)).grow(FLAME.x)))


# Litres of fluid lying on the trail now.
func _trail_litres() -> float:
	var sum := 0.0
	for nd in trail.nodes:
		sum += float(nd.fuel)
	return sum


# The height of the floor (or hearth) under `at`.
static func _floor_under(t: Node, at: Vector3) -> float:
	var hit: Dictionary = t.app.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 3.0, Layers.WORLD | Layers.HAND_WORLD))
	return (hit.position as Vector3).y if not hit.is_empty() else at.y


# After a shower in a test, until the water in the gutters and the buried line has reached the street
# drain (lib/rain_runoff.gd), so the next test starts with the yard dry. At most 6 s.
static func _rain_drained(t: Node) -> void:
	var runoff: Node = t.app.weather.runoff
	for k in 6 * Engine.physics_ticks_per_second:
		if not runoff.is_physics_processing():
			return
		await t._frames(1)


# Where the stream drawn now ends: the middle of its tube's last ring.
static func stream_tip(bottle: Node) -> Vector3:
	var mi := bottle.find_child("FluidStreamArc", false, false) as MeshInstance3D
	if mi == null or not mi.visible or mi.mesh.get_surface_count() == 0:
		return Vector3.INF
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var sum := Vector3.ZERO
	var n := 0
	for i in verts.size():
		if uvs[i].y > 0.999:
			sum += verts[i]
			n += 1
	return sum / n if n > 0 else Vector3.INF


# Where the stream, as the bottle is held now and squeezed as the test trigger squeezes it (0.9), first
# meets the faces drawn of the meshes `seen`: in its own straight steps, as lighter_fluid.gd casts it. In
# millimetres, because in metres Godot's line goes straight through the small triangles that coals are made
# of (scorch_patch.gd, meet), and the test would look for the stream below the coals that you see.
static func seen_landing(bottle: Node, seen: Array) -> Vector3:
	var to_mm := Transform3D.IDENTITY.scaled(Vector3.ONE * 1000.0)
	var drawn: Array[TriangleMesh] = []
	for mi: MeshInstance3D in seen:
		var faces := TriangleMesh.new()
		faces.create_from_faces(to_mm * mi.mesh.get_faces())
		drawn.append(faces)
	var dir: Vector3 = bottle.spout_dir()
	var start: Vector3 = bottle.spout_world() + dir * 0.006
	var v0 := dir * lerpf(bottle.JET_SPEED_MIN, bottle.JET_SPEED_MAX, 0.9)
	var prev := start
	for k in range(1, bottle.STREAM_STEPS + 1):
		var tt := float(k) * 0.024
		var nxt := start + v0 * tt + Vector3(0, -4.9 * tt * tt, 0)
		var best := Vector3.INF
		for i in seen.size():
			var to_mesh: Transform3D = to_mm * (seen[i] as MeshInstance3D).global_transform.affine_inverse()
			var hit := drawn[i].intersect_segment(to_mesh * prev, to_mesh * nxt)
			if hit.is_empty():
				continue
			var met: Vector3 = to_mesh.affine_inverse() * (hit.position as Vector3)
			if best == Vector3.INF or prev.distance_to(met) < prev.distance_to(best):
				best = met
		if best != Vector3.INF:
			return best
		prev = nxt
	return Vector3.INF


# Holds the bottle with its nozzle at `from`, pointing at `to`.
func _aim(t: Node, from: Vector3, to: Vector3) -> void:
	var nozzle: Vector3 = t.left.global_basis.inverse() * lf.spout_dir()
	t.left.global_basis = Basis(Quaternion(nozzle.normalized(), (to - from).normalized()))
	for k in 3:
		await t._go(t.left, t.left.global_position + from - lf.spout_world(), 8)


# Puts the hand where the bottle's nozzle is at `from`, pointing at `to`, at once: by the bottle's hold in
# the hand, not by where the bottle is this tick, which lags the hand. A hand pouring a trail as it goes.
static func hold(hand: XRController3D, bottle: Node, from: Vector3, to: Vector3) -> void:
	var grip: Transform3D = bottle.carried._grip
	var turn := Basis(Quaternion(grip.basis.y.normalized(), (to - from).normalized()))   # the nozzle is the bottle's +y (spout_dir)
	hand.global_transform = Transform3D(turn, from - turn * (grip * bottle._spout_local))


func _hold(t: Node, from: Vector3, to: Vector3) -> void:
	hold(t.left, lf, from, to)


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
