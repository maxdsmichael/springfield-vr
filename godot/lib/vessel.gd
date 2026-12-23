# Something that holds liquid: a cup, a bottle, a sink's basin, a bath.
#
# Liquid that falls into its mouth fills it (lib/water.gd) and blends its colour (clear tap water,
# golden malt beer, dark roast coffee). Expanding cel rings radiate outward from the exact spot where
# the stream hits the water surface, and carried cups/pots slosh with damped inertia when swirled.
# Tip it past its geometric fill & neck-headspace angle, and what it can no longer hold runs out at
# the lowest point of its rim as a stream of its own: into the sink, another cup, or onto the floor.
class_name Vessel
extends Node3D

const GROUP := "vessels"
const GRAVITY := 9.81
const DISCHARGE := 0.52        # the jet contracts as it leaves the lip
const AIR_SPEED := 0.26        # m/s through a narrow neck, sharing the passage with returning air
const WALL := 0.86             # the inside is this much of the outside (accounts for ceramic/steel wall thickness)
const TELLS := 0.01            # metres: emits `level_changed` each time its water moves this much
const MENISCUS_HOLD := 0.055   # brim surface-tension + lip margin so a full cup or bottle doesn't dribble at 2° tilt

signal level_changed  # its water rose or fell by TELLS since it last said so, or came or went: for a duck floating on it

var holds := 0.5      # litres, full to the brim
var ice: VesselIce    # only portable vessels in the detailed PC house
var empty_kg := 0.0   # tare for an unstocked dish that can be lifted
var water := 0.0:     # total litres, including the part frozen in the vessel
	set(amount):
		if water != amount:
			water = amount
			if ice:
				ice.fill_changed()
			if empty_kg > 0.0 and water <= 0.0:
				body.mass = empty_kg
var drains := 0.0     # the share of its water that runs away each second (a basin with no plug). 0: it keeps it
var gain := 1.0       # each litre that falls in counts as this many: a bath fills in a minute, not half an hour
var overflow_at := 0.0   # litres at the overflow lip of a detailed bath or washbasin
var _overflow_id: StringName
var _stalled := 0.0
var backed_up := false
var _tap_heat := false
var round := true     # a disc of water, or a rectangle
var sealed := false   # a capped bottle neither catches drops nor pours out until uncapped
var liquid := Water.COLOUR
var impact := "water_glass"
var deep := 0.1       # metres from its bottom to its mouth
var bottom := Vector2(0.03, 0.03)   # half its width and length inside, at the bottom...
var mouth := Vector2(0.04, 0.04)    # ...and at the mouth
var well := PackedVector3Array()   # on turned dishes, the measured inside radius and height at equal fills
var draw_contents: Callable   # clear, enclosed vessels show a volume in place of the open water disc
var body: CollisionObject3D         # its own solid shape, which its water falls past
var _surface: MeshInstance3D
var _surface_mat: ShaderMaterial
var _pour: Water
var _strainer: MeshInstance3D
var _outlet := Vector3.ZERO
var _ripple := 0.0
var _drops: Array[Vector4] = [Vector4(0, 0, 99, 0), Vector4(0, 0, 99, 0), Vector4(0, 0, 99, 0)]
var _drop_slot := 0
var _ring_cd := 0.0
var _slosh := Vector2.ZERO
var _slosh_vel := Vector2.ZERO
var _last_world_pos := Vector3.ZERO
var _prev_world_vel := Vector3.ZERO
var _has_motion_sample := false
var _told := 0.0      # how high its water stood, in metres, when it last said level_changed
var _cached_drain_id: StringName = &""
var _resting := false   # it has settled: nothing below would change while it stays where it is, as full as it is
var _rest_xf := Transform3D()
var _rest_water := 0.0
var _rest_sealed := false
var _keeps := INF       # litres it can keep as it is tilted now: what is over that runs out
var _pour_rate := 0.0   # litres a second, the most it pours
var _sent := 0.0        # litres it gave its stream to carry last physics tick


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


# A sink's strainer sits on its floor. A single cast tub can have a centred waste pipe
# under an off-centre bowl. Keep the grate over that pipe when the base is already there.
func fit_strainer() -> void:
	var radius := clampf(minf(bottom.x, bottom.y) * 0.25, 0.025, 0.043)
	var prop := get_parent() as MeshInstance3D
	var top := 0.0
	if prop and prop.mesh:
		var extent := AABB()
		var found := false
		for s in prop.mesh.get_surface_count():
			for point: Vector3 in prop.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var local := point - position
				if absf(local.y) < 0.009 and Vector2(local.x, local.z).length() < minf(bottom.x, bottom.y) * 0.48:
					extent = extent.expand(local) if found else AABB(local, Vector3.ZERO)
					found = true
		if found and extent.size.x > 0.012 and extent.size.x < radius * 2.4 and extent.size.z < radius * 2.4:
			_outlet = extent.get_center()
			top = extent.end.y
	_outlet.y = maxf(0.003 if round else 0.0, top) + 0.0012
	_strainer = MeshInstance3D.new()
	_strainer.name = "Strainer"
	_strainer.mesh = _surface.mesh
	_strainer.material_override = Water.drain_paint()
	_strainer.position = _outlet
	_strainer.scale = Vector3(radius, 1.0, radius)
	_strainer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_strainer.set_meta("no_ink", true)
	add_child(_strainer)
	_surface_mat.set_shader_parameter("sink", true)
	_surface_mat.set_shader_parameter("outlet", Vector2(_outlet.x, _outlet.z))
	_surface_mat.set_shader_parameter("bowl", bottom)


func _enter_tree() -> void:
	Water.vessels.append(self)
	# Grips and impacts start with the solid. Cache its own cup once so
	# neither event has to search the meshes or visit the other vessels.
	if Settings.pc_detail and body is RigidBody3D and drains == 0.0 and gain == 1.0:
		body.set_meta(&"portable_vessel", self)


func _exit_tree() -> void:
	Water.vessels.erase(self)
	if is_instance_valid(body) and body.has_meta(&"portable_vessel") and body.get_meta(&"portable_vessel") == self:
		body.remove_meta(&"portable_vessel")


static func on_body(solid: Node) -> Vessel:
	if not is_instance_valid(solid) or not solid.has_meta(&"portable_vessel"):
		return null
	var cup := solid.get_meta(&"portable_vessel") as Vessel
	return cup if is_instance_valid(cup) and cup.body == solid and not cup.is_queued_for_deletion() else null


# Ice still feels cold while it melts. The last film left by pouring a
# hot drink cools immediately, and ordinary hot tap water stays below 0.5.
func thermal_state() -> int:
	if water > 0.0 and ice and ice.litres > 0.0:
		return -1
	return 1 if water > 0.002 and float(get_meta(&"water_temp", 0.0)) >= 0.5 else 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and ice:
		ice.wake()


func _ready() -> void:
	add_to_group(GROUP)
	var material := String(House.extras(get_parent()).get("material", "glass"))
	impact = Water.impact_cue(material, drains == 0.0)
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
	set_physics_process(false)   # on only while it pours out
	var part := get_parent()
	if part != null and part.has_meta("carried"):   # a loose cup: when it breaks, its water spills
		(part.get_meta("carried") as Carried).broke.connect(_spill, CONNECT_DEFERRED)


func set_liquid(colour: Color) -> void:
	if liquid == colour:
		return
	liquid = colour
	if _surface_mat:
		_surface_mat.set_shader_parameter("water", liquid)
	if _pour:
		_pour.set_liquid(liquid)


func stir_ripples() -> void:
	_ripple = 1.0
	_push_drop_uv(Vector2.ZERO, 0.75)


func stir_ripples_at(world_pt: Vector3) -> void:
	_ripple = 1.0
	if _ring_cd > 0.0:
		return
	_ring_cd = 0.14
	var uv := Vector2.ZERO
	if _surface != null and _surface.visible:
		var loc := _surface.global_transform.affine_inverse() * world_pt
		uv = Vector2(clampf(loc.x, -0.86, 0.86), clampf(loc.z, -0.86, 0.86))
	else:
		var own := global_transform.affine_inverse() * world_pt
		uv = Vector2(
			clampf(own.x / maxf(mouth.x, 0.01), -0.86, 0.86),
			clampf(own.z / maxf(mouth.y, 0.01), -0.86, 0.86)
		)
	_push_drop_uv(uv, 1.0)


func _push_drop_uv(uv: Vector2, amp: float) -> void:
	_drops[_drop_slot] = Vector4(uv.x, uv.y, 0.0, amp)
	_drop_slot = (_drop_slot + 1) % 3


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


func _drain_endpoint_id() -> StringName:
	if _cached_drain_id == &"":
		var prop_node := get_parent()
		var cur := prop_node
		while cur != null and cur.get_parent() != null and not (cur.get_parent() is House):
			cur = cur.get_parent()
		var prefix := (String(cur.name) + "/") if (cur != null and cur != prop_node) else ""
		var prop_name := String(prop_node.name) if prop_node != null else "vessel"
		_cached_drain_id = StringName(prefix + prop_name + "/" + String(name))
	return _cached_drain_id


func free_water() -> float:
	return maxf(0.0, water - ice.litres) if ice else water


func warm(amount: float, now_ms: int) -> float:
	_tap_heat = false
	if ice:
		amount = ice.heat(amount)
	var temp := clampf(float(get_meta("water_temp", 0.0)) + amount, 0.0, 1.0)
	set_meta("water_temp", temp)
	set_meta("heated_ms", now_ms)
	return temp


# Liquid poured into it, each litre counting `gain` litres. Blends the liquid colour (and temperature) by volume.
func add(litres: float, colour := Water.COLOUR, warmth := 0.0) -> void:
	var heat := warmth * litres * gain
	if heat > 0.0 and ice and ice.litres > 0.0:
		# Heat arrives with the incoming measure. Some or all can be
		# spent melting the block before the liquid starts to warm.
		heat = ice.heat(heat / holds) * holds
	var prev := free_water()   # frozen water joins the mix as it thaws
	var added := litres * gain
	var after := prev + added
	if after > 0.0001 and added > 0.0:
		set_liquid(liquid.lerp(colour, clampf(added / after, 0.0, 1.0)))
		if heat > 0.0 or has_meta("water_temp"):
			var mixed := (float(get_meta("water_temp", 0.0)) * prev + heat) / after
			set_meta("water_temp", mixed)
			if heat > 0.0:
				_tap_heat = mixed <= Water.HOT_TAP + .00001
				set_meta("heated_ms", Time.get_ticks_msec())
	water += added   # no cap: what it can't hold runs over its rim (_physics_process)
	# Its own _process draws the new level this frame. Filling has always stilled its slosh.
	_slosh = Vector2.ZERO
	_slosh_vel = Vector2.ZERO


# Width and depth are radii. Height is measured up from the foot of the dish.
func section(level: float) -> Vector3:
	if not well.is_empty():
		var index := level * (well.size() - 1)
		var i := mini(floori(index), well.size() - 2)
		return well[i].lerp(well[i + 1], index - i)
	var radius := bottom.lerp(mouth, level)
	return Vector3(radius.x, level * deep, radius.y)


# The middle of its water's surface, in the world.
func surface() -> Vector3:
	var floor_y := _outlet.y + 0.001 if _strainer else 0.004
	var level := clampf(water / holds, 0.0, 1.0)
	var depth := level * deep if well.is_empty() else section(level).y
	return global_transform * Vector3(0, maxf(floor_y, depth), 0)


# Litres per second. An open rim can drain its whole cross-section under gravity.
# A bottleneck has to admit air through the same hole. Blend by area ratio so a
# tapered cup, a can and a new vessel measured from its mesh use the same rule.
func neck_openness() -> float:
	return smoothstep(0.30, 0.85, mouth.x * mouth.y / maxf(bottom.x * bottom.y, 0.00001))


func discharge_rate(excess: float) -> float:
	if sealed or excess <= 0.0:
		return 0.0
	var area := mouth.x * mouth.y * (PI if round else 4.0)
	var head := deep * clampf(excess / holds, 0.0, 1.0)
	var speed := DISCHARGE * sqrt(2.0 * GRAVITY * head)
	var air_limited := minf(AIR_SPEED, speed)
	# The far side still needs time to fall to the opening, even in a shallow bowl.
	var transit := sqrt(2.0 * maxf(deep, 0.01) / GRAVITY)
	var rate := minf(1000.0 * area * lerpf(air_limited, speed, neck_openness()), holds / transit)
	if water > holds:   # an incoming tap overflows even an upright vessel
		rate = maxf(rate, Water.FULL * 1.35 + (water - holds) * 4.0)
	return rate


# Litres it has given its stream that the stream has still to carry: the ledger counts them (lib/water_drain.gd).
func falling() -> float:
	return _sent - _pour.poured if _pour != null else 0.0


# `litres` of its water leave the world: drunk, or washed down a dishwasher's drain. The ledger says how.
func take(litres: float, kind: StringName) -> void:
	if ice and kind == &"dishwasher":
		ice.heat(VesselIce.LATENT_HEAT)   # the completed hot wash melts the remainder
	var gone := clampf(litres, 0.0, free_water())
	if gone <= 0.0:
		return
	WaterDrain.record_drain(_drain_endpoint_id(), gone / maxf(gain, 0.001), liquid, kind)
	water -= gone


# Empties it at once, and stops its stream: gives back the litres that were in it or still to fall from it,
# for the caller to put somewhere or write down.
func empty() -> float:
	var litres := water / maxf(gain, 0.001) + falling()
	water = 0.0
	_sent = 0.0
	if _stalled > 0.0:
		_stalled = 0.0
		_set_backed_up(false)
	if _pour != null:
		_pour.poured = 0.0
		_pour.flow = 0.0
	return litres


# It broke: its water splashes down where it was (lib/water.gd), and is not lost with it.
func _spill() -> void:
	if is_inside_tree():
		if ice and ice.litres > 0.0:
			ice.breaking.emit()
		Water.splash(get_world_3d(), get_tree().current_scene, global_position, empty(), liquid, _pour.past)


func tidy() -> void:
	WaterDrain.record_wiped(empty())   # tidied away, as a cloth would
	_tap_heat = false
	if has_meta("water_temp"):
		set_meta("water_temp", 0.0)
	_slosh = Vector2.ZERO
	_slosh_vel = Vector2.ZERO
	_has_motion_sample = false
	for i in 3:
		_drops[i] = Vector4(0, 0, 99, 0)
	set_liquid(Water.COLOUR)
	if _surface_mat != null:
		_surface_mat.set_shader_parameter("boil", 0.0)
	if _surface != null:
		_surface.visible = false


func _update_slosh(dt: float, enclosed: bool) -> void:
	if drains > 0.05 or dt <= 0.0001:
		_slosh = Vector2.ZERO
		_slosh_vel = Vector2.ZERO
		return
	# A bottle pivots in the palm. Sample near its belly, not at the far
	# end of that lever, or a wrist turn throws the whole drink sideways.
	var cur_pos := global_position + global_basis.y * (0.35 * deep) if enclosed else global_position
	if not _has_motion_sample:
		_last_world_pos = cur_pos
		_prev_world_vel = Vector3.ZERO
		_has_motion_sample = true
		return
	var vel := (cur_pos - _last_world_pos) / dt
	_last_world_pos = cur_pos
	var accel := ((vel - _prev_world_vel) / dt).limit_length(18.0)
	_prev_world_vel = vel
	if enclosed:
		# The surface normal leans into the acceleration, so the liquid
		# climbs the trailing wall. A short step keeps long frames stable.
		var step := minf(dt, 0.033)
		var target := (Vector2(accel.x, accel.z) / GRAVITY).limit_length(0.8)
		_slosh_vel += ((target - _slosh) * 196.0 - _slosh_vel * 6.8) * step
		_slosh = (_slosh + _slosh_vel * step).limit_length(0.64)
	else:
		var kick := Vector2(-accel.x, -accel.z) * 0.022
		_slosh_vel += (kick - _slosh * 28.0 - _slosh_vel * 5.8) * dt
		_slosh = (_slosh + _slosh_vel * dt).limit_length(0.28)
	if _slosh.length_squared() < 1e-10 and _slosh_vel.length_squared() < 1e-10 and vel == Vector3.ZERO:
		_slosh = Vector2.ZERO   # a hundred-thousandth of a radian: died away, so it can settle
		_slosh_vel = Vector2.ZERO
	if _slosh_vel.length() > 0.55 and _ripple < 0.45:
		_ripple = minf(_ripple + _slosh_vel.length() * dt * 0.6, 0.75)


func _set_backed_up(on: bool) -> void:
	if on != backed_up:
		backed_up = on
		if _strainer:
			_surface_mat.set_shader_parameter("sink", not on and drains > 0.0)


func _drain_basin(id: StringName, amount: float, kind: StringName) -> float:
	var request := amount / maxf(gain, .001)
	var taken := WaterDrain.drain_basin(id, request, liquid, kind)
	# Subtract the exact last drop, even with a non-unit display scale.
	water = maxf(water - (amount if taken >= request else taken * gain), 0.0)
	return taken


func _process(dt: float) -> void:
	if water <= 0.0 and _told == 0.0 and _pour.flow == 0.0 and not _surface.visible:
		return   # empty, and already drawn so: nothing to do this frame
	# Settled, still, as full as it was and not being heated (the stove sets water_temp): all below would
	# come out as it did last frame. A full bottle on a shelf, a cup on the table, costs no more than this.
	if _resting and _ripple == 0.0 and water == _rest_water and sealed == _rest_sealed and global_transform == _rest_xf \
			and float(get_meta("water_temp", 0.0)) <= 0.001:
		return
	_resting = false
	if overflow_at > 0.0 and water > overflow_at and dt > 0.0:
		# The upper opening can take a full tap plus some of a sudden
		# refill. Only the excess goes this way, even after shutoff.
		var excess := minf(water - overflow_at, 2.0 * Water.FULL * gain * dt)
		if _overflow_id == &"":
			_overflow_id = StringName(String(_drain_endpoint_id()) + "/overflow")
		_drain_basin(_overflow_id, excess, &"sink_overflow" if _strainer else &"bath_overflow")
	if drains > 0.0 and water > 0.0 and dt > 0.0:
		var rate := water * drains
		if overflow_at > 0.0 and drains > 0.01:
			# The open waste empties quickly at first, then slows with
			# the falling water level. The last film leaves in finite time.
			# A small strainer cannot empty a full washbasin at a tub's rate.
			rate = minf(rate, .5 * drains * sqrt(water)) if _strainer else .5 * drains * sqrt(holds * water)
		if _strainer:
			# The thin film keeps moving into the grate instead of taking many seconds to vanish.
			rate = maxf(rate, 0.035 * drains)
		var drained_v := minf(water, rate * dt)
		if water - drained_v < 0.00001:
			drained_v = water   # the last drop runs away too, so an emptied basin comes to rest
		var taken := _drain_basin(_drain_endpoint_id(), drained_v, &"fixture_basin")
		if taken <= 0.0:
			# A busy lateral can pause for one 0.2 s metering window.
			# Only a sustained blockage should still the eddy.
			_stalled += dt
			if _stalled >= .30:
				_set_backed_up(true)
		elif _stalled > 0.0:
			if backed_up and water / gain >= .65 and drains > .01:
				Sounds.play("drain_gurgle", to_global(_outlet), -17.0, 1.07)
			_stalled = 0.0
			_set_backed_up(false)
	_ring_cd = maxf(_ring_cd - dt, 0.0)
	var temp := float(get_meta("water_temp", 0.0)) if has_meta("water_temp") else 0.0
	if temp > 0.001:
		if water <= 0.002:
			temp = 0.0
			set_meta("water_temp", 0.0)
		elif dt > 0.0 and Time.get_ticks_msec() - int(get_meta("heated_ms", 0)) > 180:
			var cooling := .055
			if _tap_heat:
				cooling = .0012 if overflow_at > 0.0 and not _strainer else .007
			temp = move_toward(temp, 0.0, dt * cooling)
			if temp <= .001:
				temp = 0.0
			set_meta("water_temp", temp)
	var boil := clampf((temp - 0.24) / 0.76, 0.0, 1.0)
	_ripple = maxf(move_toward(_ripple, 0.0, dt * 1.4), boil * 0.55)
	for i in 3:
		if _drops[i].z < 2.0:
			_drops[i].z += dt
	var enclosed := draw_contents.is_valid()
	if _surface_mat and not enclosed:
		_surface_mat.set_shader_parameter("ripple", _ripple)
		_surface_mat.set_shader_parameter("boil", boil)   # round_shape was set when it was made
		if ice:
			_surface_mat.set_shader_parameter("frozen_share", ice.litres / water if water > 0.0 else 0.0)
		_surface_mat.set_shader_parameter("drop_0", _drops[0])
		_surface_mat.set_shader_parameter("drop_1", _drops[1])
		_surface_mat.set_shader_parameter("drop_2", _drops[2])

	var mobile := free_water()
	if ice and mobile <= 0.0:
		_slosh = Vector2.ZERO
		_slosh_vel = Vector2.ZERO
		_has_motion_sample = false
	else:
		_update_slosh(dt, enclosed)

	# Realistic fill-dependent & neck-headspace tilt pour:
	# Narrow-necked bottles and brim-full cups hold their liquid under slight hand tilt (~20-28 degrees),
	# then pour smoothly once the tilted liquid plane crests the rim! Here: how much it can keep as it is
	# tilted now. What is over that runs out on the physics tick (_physics_process).
	_keeps = INF
	var neck_ratio := clampf(mouth.x / maxf(bottom.x, 0.008), 0.25, 1.0)
	var down := global_basis.orthonormalized().inverse() * Vector3.DOWN
	if not sealed:
		var body_r := maxf(mouth.x, bottom.x * 0.85)
		var tan_tilt := Vector2(down.x, down.z).length() / maxf(-down.y, 0.0001) if down.y < -0.001 else INF
		var raw_tip := (body_r / maxf(deep, 0.01)) * tan_tilt
		var neck_margin := MENISCUS_HOLD + (1.0 - neck_ratio) * 0.095
		var eff_tip := maxf(raw_tip - neck_margin, 0.0) if down.y < -0.001 else INF
		_keeps = 0.0 if eff_tip == INF else holds * (1.0 - eff_tip if eff_tip < 0.5 else 0.25 / maxf(eff_tip, 0.01))
		if ice:
			_keeps = maxf(_keeps, ice.litres)
		_pour_rate = discharge_rate(water - _keeps)
	var pouring := water > _keeps
	if pouring:
		set_physics_process(true)
	var low := Vector2(down.x, down.z)   # the lowest point of the rim, just outside it
	low = low.normalized() if low.length() > 0.001 else Vector2.RIGHT
	var lip := 1.0 - smoothstep(0.70, 1.0, down.y)
	_pour.position = Vector3(low.x * (mouth.x + 0.006) * lip, deep, low.y * (mouth.y + 0.006) * lip)

	# The surface: level in the world (with subtle inertia slosh tilt when carried!). A draining sink basin
	# wets right across its bottom as soon as a tap runs (~0.07 L), then draws smoothly inward into the drain.
	var level := clampf(water / maxf(holds, 0.001), 0.0, 1.0)
	_surface.visible = not enclosed and mobile > (0.0 if _strainer else 0.0015) and not sealed and down.y < 0.0
	var span := section(level)
	var half := Vector2(span.x, span.z)
	if _strainer and _surface.visible:
		# Keep the plane fixed to the bowl. The wet contour and the eddy move in metres,
		# so rings stay at the actual point of impact as the last film recedes.
		_surface_mat.set_shader_parameter("film", minf(water / 0.085, 1.0))
	var slosh_up := Vector3(_slosh.x, 1.0, _slosh.y).normalized()
	if enclosed:
		var normal := global_basis.orthonormalized().inverse() * slosh_up
		draw_contents.call(normal, level if mobile > 0.0 else 0.0, liquid, _ripple)
	else:
		var slosh_q := Quaternion(Vector3.UP, slosh_up)
		var flat := Basis(slosh_q) if round else (Basis(slosh_q) * global_basis.orthonormalized())
		var bob := Vector3(0.0, sin(float(Time.get_ticks_msec()) * 0.024) * 0.0012 * boil, 0.0) if boil > 0.1 else Vector3.ZERO
		_surface.global_transform = Transform3D(flat.scaled_local(Vector3(maxf(half.x, 0.002), 1.0, maxf(half.y, 0.002))), surface() + bob)
	var height := span.y if level > 0.0 else 0.0
	if absf(height - _told) >= TELLS or (height > 0.0) != (_told > 0.0):
		_told = height
		level_changed.emit()
	_resting = dt > 0.0 and not pouring and _pour.flow == 0.0 and _ripple == 0.0 and boil == 0.0 and _ring_cd == 0.0 \
			and _slosh == Vector2.ZERO and _slosh_vel == Vector2.ZERO and (drains <= 0.0 or water <= 0.0) \
			and (not _strainer or overflow_at <= 0.0 or water <= overflow_at) \
			and _drops[0].z >= 2.0 and _drops[1].z >= 2.0 and _drops[2].z >= 2.0
	if _resting:
		_rest_xf = global_transform
		_rest_water = water
		_rest_sealed = sealed
	# Let Carried share a heavy bucket between two hands. While filling or
	# spilling, change its inertia in small steps and settle to the exact mass.
	if empty_kg > 0.0:
		var kg := empty_kg + clampf(water, 0.0, holds)
		if absf(body.mass - kg) >= 0.025 or (_resting and not is_equal_approx(body.mass, kg)):
			body.mass = kg


# Pouring out is done here, on the physics tick, where its stream runs, and not in _process: frames and
# ticks do not come one for one, so a stream told a rate each frame carried a little more or less than
# the vessel lost. Each tick the stream is given what the vessel loses in that tick, and says what it
# carried: four half-litre bottles fill a two-litre one. The stream carries real litres; in here each
# counts `gain` (a bath's), so a bath running over spills only the water that fell in.
func _physics_process(dt: float) -> void:
	water = maxf(water + (_sent - _pour.poured) * gain, 0.0)   # what the stream did not carry last tick is still in here
	_pour.poured = 0.0
	_sent = clampf(minf(water - _keeps, free_water()), 0.0, _pour_rate * dt) / gain
	var leaving := liquid
	if Settings.pc_detail:
		_pour.temperature = float(get_meta("water_temp", 0.0))
	water -= _sent * gain
	if ice and _sent > 0.0:
		_pour.set_liquid(leaving)   # the last sip retains its colour even as it exposes clear ice
	_pour.flow = _sent / dt / Water.FULL
	if _sent <= 0.0:
		set_physics_process(false)
		if ice:
			ice.wake()
