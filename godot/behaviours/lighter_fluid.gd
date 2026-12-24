# Behaviour "lighter_fluid": squeezable Simpsons charcoal lighter fluid bottle (Treehouse of Horror I, S02E03!).
#
# - Operable one-handed while held: squeeze the analog index trigger OR press the top thumb button (A/X/B)
#   to squash the yellow plastic bottle, play `fluid_squirt` + resonant 142 Hz TruTouch jet haptics, and
#   shoot a thin, clear, continuous parabolic stream (`no_ink = true`, glossy Fresnel-rimmed liquid shader
#   with travelling highlights, a few fine drops breaking off it and a small splash) out of the nozzle.
# - Live vertical fluid-level sight gauge on the bottle's +X flank drains visibly from full to empty.
# - On PC, a loose bottle passing through a lit hearth or grill spends its remaining fill in one cartoon puff.
# - When empty (`fluid_left <= 0`), squeezing squashes the hollow plastic walls deeper and plays `fluid_empty`
#   (authentic hollow HDPE crinkle/buckle + dry air puff through the tiny nozzle) with a light air puff.
# - The stream landing in a fire's bed (`Fire.BED`: the kettle `barbecue`'s coals, the living-room
#   `fireplace`'s logs) soaks it (`add_lighter_fluid(litres)`): a light squirt lights a normal barbecue fire,
#   while soaking the coals (`>= 0.12 L`, about 5 s of squeezing) primes Homer's iconic towering mushroom-cloud fireball!
# - Squirting onto an ALREADY lit fire flares it at once with an orange whoosh puff.
# - Sprayed through a flame, a lit fire's bed or a burning trail, the stream catches from there on, and what
#   it lands on burns. Anywhere else it lays a wet line (`FluidTrail`) on floors, walls and logs alike, and
#   on the grill or a door, where it goes with them. Off a ceiling or an underside it drips to what is below.
# - Holds 0.50 L per bottle (Tidy refills), and pours only what its thin stream carries (flow_rate): a full
#   bottle lasts about 20 s of squeezing hard.
extends Node3D

const CAPACITY := 0.50          # litres in a full bottle: a small real bottle of charcoal lighter fluid
const EMPTY := 0.0005          # below the last usable squeeze
const NOZZLE_R := 0.0014        # m: the jet's radius where it leaves the nozzle, a 2.8 mm stream (flow_rate)
const JET_SPEED_MIN := 1.85     # m/s
const JET_SPEED_MAX := 4.10     # m/s
const SPUTTER_LITRES := 0.010   # the last of it spurts as air gets in: about 0.4 s of squeezing hard
const STREAM_STEPS := 16
const STREAM_SIDES := 8
const MAX_DROPS := 40           # drops in flight at once: one every 0.034 s, gone when they land
const HOLD_LEAN := 30.0         # degrees the held bottle leans forward of the fist's tunnel: more and the fingers can't wrap it (hold_in)
const HOLD_AT := 0.6            # how far up the bottle the fist is: the cap and nozzle stand out past the thumb
const STREAM_MASK := Layers.WORLD | Layers.HAND_WORLD | Layers.DOORS | Layers.HINGED   # what the stream lands on, besides a fire's fluid_hit
const MOVES := Layers.DOORS | Layers.HINGED | Layers.MOVING | Layers.ITEMS   # of those, what swings or is carried: fluid on it goes with it
const UNDERSIDE := -0.3         # a face looking further down than this is an underside: fluid on it drips off
const DRIP_REACH := 10.0        # m: a drip falls this far at most, past any ceiling (2.44 m) or the treehouse deck (2.78 m) to what is below
const FALL_STEPS := 12          # past its drawn steps, the stream's arc goes on in this many longer ones to find where it lands
const FALL_STEP_T := 0.1        # s each: 1.2 s more of flight, a fall of 12 m; each chord is within 1.2 cm of the arc

const FLUID_STREAM_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float sputter : hint_range(0.0, 1.0) = 0.0;
uniform float lit_from = 2.0;   // how far along the stream (UV.y) it is alight; past 1, not at all

void fragment() {
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float flow = UV.y * 5.5 - TIME * 9.5;
	float streak = smoothstep(0.45, 0.95, 0.5 + 0.5 * sin(flow * 6.28318 + UV.x * 12.56636));
	float highlight = smoothstep(0.60, 0.92, ndv) * (0.55 + 0.45 * streak);
	float rim = 1.0 - smoothstep(0.14, 0.40, ndv);

	// Sputtering air-gap breakup during the final drops in the bottle:
	if (sputter > 0.02) {
		float gap = 0.5 + 0.5 * sin(flow * 11.0);
		if (gap < sputter * 0.62 && UV.y > 0.10) {
			discard;
		}
	}

	vec3 liquid_body = vec3(0.97, 0.95, 0.84);   // clear with a faint straw tint: fuel, not water
	vec3 liquid_gleam = vec3(1.0, 1.0, 0.94);
	vec3 ink_rim = vec3(0.14, 0.21, 0.28);
	vec3 col = mix(liquid_body, liquid_gleam, highlight);
	col = mix(col, ink_rim, rim * 0.85);

	float tip_fade = 1.0 - smoothstep(0.82, 1.0, UV.y);
	float alpha = clamp((0.46 + 0.34 * highlight + 0.40 * rim) * tip_fade, 0.0, 0.92);

	// Alight from where it caught to where it lands: the trail's flame colours, licking along it.
	float burn = smoothstep(lit_from, lit_from + 0.06, UV.y);
	float lick = 0.5 + 0.5 * sin(UV.y * 40.0 - TIME * 22.0 + UV.x * 6.28318);
	col = mix(col, mix(vec3(1.0, 0.455, 0.078), vec3(1.0, 0.91, 0.306), lick), burn);
	ALBEDO = col;
	ALPHA = mix(alpha, 0.95, burn);
}
"""

var app: Node
var prop: MeshInstance3D
var carried: Carried
var fluid_left := CAPACITY
var popped_litres := 0.0       # spent in the cartoon puff, separate from everything poured

var _flight_left := 0.0
var _flight_from := Vector3.ZERO
var _flight_ray: PhysicsRayQueryParameters3D

var _spout_local := Vector3(0.0, 0.216, 0.0)
var _rest_scale := Vector3.ONE
var _drop_cd := 0.0
var _splash_cd := 0.0
var _haptic_cd := 0.0
var _sputter_cd := 0.0
var _flare_cd := 0.0
var _empty_cd := 0.0
var _empty_armed := true
var _wet_squeezing := false
var _wet_hold_t := 0.0
var _peak_wet_squeeze := 0.0
var _smooth_squeeze := 0.0
var _trigger_latched_on_take := false
var _grip_latched_on_take := false
var _thumb_latched_on_take := false
var _squirt_loop: AudioStreamPlayer3D
var _onset_player: AudioStreamPlayer3D

var _stream_mi: MeshInstance3D
var _stream_mesh: ImmediateMesh
var _stream_mat: ShaderMaterial

var _gauge_mi: MeshInstance3D
var _gauge_base_y := 0.026
var _gauge_span_y := 0.097
var _gauge_x := 0.0402

var stream_alight := false     # the stream is on fire: it passed a flame, a lit fire's bed or a burning trail
var _flame := Fire.Flame.new() # the end of it then: what it is held at gets that heat
var spilt_litres := 0.0        # poured where it lies on nothing you can see: on water, where it spreads too thin to see or
                               # light, or off the edge of the world. Every litre poured is in a fire, on the trail or here.

var _droplets: Array[Dictionary] = []   # {pos, vel, age}: only for the look; the stream carries the fluid
var _splashes: Array[Dictionary] = []   # {mesh, mat, age, life}
var _drop_mesh: SphereMesh
var _drop_mm: MultiMesh        # every drop in flight, in one draw
var _catch_cd := 0.0
var _feed_target: Node         # the fire the stream lands in (_feed)
var _feed_litres := 0.0        # poured into it since it was last handed over
var _feed_alight := false      # and some of that was burning
var _feed_cd := 0.0
var _splash_mesh: PlaneMesh
var _splash_base_mat: StandardMaterial3D
var _fire_targets := []        # the house's behaviours that take lighter fluid (_nearest_fire_target)
var _fire_targets_of := -1     # how many behaviours the house had when that list was made


func setup(p: Node3D, main: Node) -> void:
	app = main
	prop = p as MeshInstance3D
	_flame.feed = self
	_flame.fluid = true
	_flame.on = prop
	_flame.tall = 0.1
	_flame.wide = 0.04
	_flame.power = 2.0
	_flame.fierce = 0.6
	if prop != null:
		_rest_scale = prop.scale
		if prop.mesh != null:
			var box := prop.mesh.get_aabb()
			_spout_local = Vector3(box.get_center().x, box.end.y + 0.003, box.get_center().z)
			_gauge_x = box.end.x - 0.0002
			_gauge_base_y = box.position.y + box.size.y * 0.12
			_gauge_span_y = box.size.y * 0.45

	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried and (h as Carried).looks == prop:
			carried = h as Carried
			break

	var sh := Shader.new()
	sh.code = FLUID_STREAM_SHADER
	_stream_mat = ShaderMaterial.new()
	_stream_mat.shader = sh

	_stream_mesh = ImmediateMesh.new()
	_stream_mi = MeshInstance3D.new()
	_stream_mi.name = "FluidStreamArc"
	_stream_mi.set_meta("no_ink", true)
	_stream_mi.mesh = _stream_mesh
	_stream_mi.material_override = _stream_mat
	_stream_mi.top_level = true
	_stream_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stream_mi.visible = false
	add_child(_stream_mi)

	_drop_mesh = SphereMesh.new()
	_drop_mesh.radius = 0.0018
	_drop_mesh.height = 0.0056
	_drop_mesh.radial_segments = 6
	_drop_mesh.rings = 3
	_drop_mm = MultiMesh.new()
	_drop_mm.transform_format = MultiMesh.TRANSFORM_3D
	_drop_mm.mesh = _drop_mesh
	_drop_mm.instance_count = MAX_DROPS
	_drop_mm.visible_instance_count = 0
	var drops := MultiMeshInstance3D.new()
	drops.name = "FluidDrops"
	drops.set_meta("no_ink", true)
	drops.multimesh = _drop_mm
	drops.material_override = _stream_mat
	drops.top_level = true   # at the world's origin: each drop's place is in the world
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drops)

	_splash_mesh = PlaneMesh.new()
	_splash_mesh.size = Vector2(0.03, 0.03)
	_splash_base_mat = StandardMaterial3D.new()
	_splash_base_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_splash_base_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_splash_base_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_splash_base_mat.albedo_color = Color(0.98, 0.95, 0.84, 0.5)

	_build_fluid_gauge()
	_update_fluid_gauge()

	_squirt_loop = AudioStreamPlayer3D.new()
	_squirt_loop.name = "FluidSquirtLoop"
	_squirt_loop.stream = Sounds.looping("fluid_squirt_loop")
	_squirt_loop.unit_size = Sounds.REACH
	_squirt_loop.max_distance = 9.0
	_squirt_loop.volume_db = -24.0
	add_child(_squirt_loop)
	var walls := get_tree().get_first_node_in_group(SoundWalls.GROUP) as SoundWalls
	if walls != null:
		walls.place(_squirt_loop)

	if carried != null:
		carried.taken.connect(_on_taken)
		carried.released.connect(_on_released)
		if Settings.pc_detail:
			_flight_ray = PhysicsRayQueryParameters3D.new()
			_flight_ray.collision_mask = STREAM_MASK | MOVES
			_flight_ray.exclude = [carried.body.get_rid()]

	set_physics_process(false)


func _build_fluid_gauge() -> void:
	if prop == null:
		return
	_gauge_mi = MeshInstance3D.new()
	_gauge_mi.name = "FluidSightGauge"
	_gauge_mi.set_meta("no_ink", true)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.0022, 1.0, 0.0068)
	_gauge_mi.mesh = bm
	_gauge_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.albedo_color = Color(0.95, 0.72, 0.14, 0.86)
	_gauge_mi.material_override = gmat
	prop.add_child(_gauge_mi)


func _update_fluid_gauge() -> void:
	if _gauge_mi == null:
		return
	var fill := clampf(fluid_left / CAPACITY, 0.0, 1.0)
	_gauge_mi.visible = fill > 0.015
	if _gauge_mi.visible:
		var h := maxf(0.003, _gauge_span_y * fill)
		_gauge_mi.scale = Vector3(1.0, h, 1.0)
		_gauge_mi.position = Vector3(_gauge_x, _gauge_base_y + h * 0.5, 0.0)


func _on_taken(hand: XRController3D) -> void:
	_flight_left = 0.0
	var raw_trig := Hands.trigger_amount(hand)
	var raw_grip := clampf(hand.get_float("grip"), 0.0, 1.0) if hand != null and hand.get_has_tracking_data() else 0.0
	var trig_on: bool = raw_trig > 0.30 or (app != null and "grabber" in app and bool(app.grabber.pulling_trigger(hand)))
	var grip_on := raw_grip > 0.35
	# Prevent auto-dumping the bottle on pickup if the player grabbed it using the trigger or a full fist;
	# any free actuator works right away, and releasing a latched finger immediately arms it for pumping!
	_trigger_latched_on_take = trig_on
	_grip_latched_on_take = grip_on
	_thumb_latched_on_take = app != null and "grabber" in app and bool(app.grabber.pressing_thumb(hand))
	_empty_armed = true
	_empty_cd = 0.0
	_smooth_squeeze = 0.0
	_align_bottle_grip(hand)
	set_physics_process(true)


func _align_bottle_grip(hand: XRController3D) -> void:
	if hand == null or carried == null:
		return
	carried._grip = hold_in(hand)
	carried._wanted = (hand.global_transform * carried._grip).origin
	# The hand you see rides on the bottle (the Grabber's anchor): put it back on your real hand, and shut
	# its fingers round the bottle where it now sits, as the drill and the revolver do.
	var anchor: Node3D = app.grabber.anchor_of(hand) if app != null and "grabber" in app else null
	if is_instance_valid(anchor):
		anchor.transform = carried._grip.affine_inverse()
		if Hands.fingers(hand):
			Hands.fingers(hand).close_round(carried.touches, anchor.global_transform)


# The bottle's own hold, in the hand's frame: upright in the fist, its broad back on the palm and its
# fingers round its edge, gripped a little above its middle so the cap and nozzle stand out past the
# thumb, leaning forward (HOLD_LEAN) so the nozzle points ahead of the hand. The fist's tunnel is the
# hand's +y; a palm faces -x on a right hand and +x on a left. Its sight gauge (+x) faces you either way.
func hold_in(hand: XRController3D) -> Transform3D:
	var lean := Basis(Vector3.RIGHT, -deg_to_rad(HOLD_LEAN)) * Basis(Vector3.UP, -PI / 2.0)
	var palm_out := Vector3(1.0 if Hands.side(hand) == "left" else -1.0, 0.0, 0.0)
	var box := carried.box
	var held_at := Vector3(box.get_center().x, box.position.y + box.size.y * HOLD_AT, box.get_center().z)   # the point of the bottle in the middle of the fist
	var in_fist := Hands.GRIP + palm_out * (box.size.z * 0.5 + 0.002)
	return Transform3D(lean, in_fist - lean * held_at)


func _read_bottle_squeeze(hand: XRController3D) -> float:
	if hand == null or app == null or not ("grabber" in app):
		return 0.0
	var raw_trig := Hands.trigger_amount(hand)
	var trig_bool: bool = app.grabber.pulling_trigger(hand)
	var thumb_bool: bool = app.grabber.pressing_thumb(hand)
	var tracked := hand.get_has_tracking_data()
	var raw_grip := clampf(hand.get_float("grip"), 0.0, 1.0) if tracked else 1.0

	if _trigger_latched_on_take and raw_trig < 0.20 and not trig_bool:
		_trigger_latched_on_take = false
	if _grip_latched_on_take and raw_grip < 0.22:
		_grip_latched_on_take = false
	if _thumb_latched_on_take and not thumb_bool:
		_thumb_latched_on_take = false

	var sq := 0.0
	# 1. Standard VR hold (Grip holds the bottle -> Index Trigger squeezes analog 0..1, repeatable or held):
	if not _trigger_latched_on_take:
		if tracked and raw_trig > 0.02:
			sq = maxf(sq, raw_trig)
		elif trig_bool:
			sq = maxf(sq, 0.90)
	# 2. Alternate VR hold (Trigger alone holds the bottle -> Grip fingers squeeze analog 0..1):
	if tracked and _trigger_latched_on_take and not _grip_latched_on_take and raw_grip > 0.08:
		sq = maxf(sq, clampf((raw_grip - 0.08) / 0.85, 0.0, 1.0))
	# 3. Thumb button (A/X/B) also squeezes cleanly for one-button pumping or holding:
	if thumb_bool and not _thumb_latched_on_take:
		sq = 1.0
	return clampf(sq, 0.0, 1.0)


func _on_released(_hand: XRController3D) -> void:
	if prop != null:
		prop.scale = _rest_scale
	_stop_squirt_audio(false)
	_peak_wet_squeeze = 0.0
	_smooth_squeeze = 0.0
	_trigger_latched_on_take = false
	_grip_latched_on_take = false
	_thumb_latched_on_take = false
	_empty_armed = true
	_hide_stream()
	_flush_feed()
	if _flight_ray != null and fluid_left > EMPTY and not carried.body.freeze and not _fires().is_empty():
		_flight_from = carried.body.global_transform * carried.box.get_center()
		_flight_left = 3.0
	set_physics_process(_flight_left > 0.0 or not _droplets.is_empty() or not _splashes.is_empty())


# Watch just this toss. Sweep the centre between physics ticks so a quick pass still counts.
# A lid or wall between the bottle and the flames blocks the gag.
func _step_flight(dt: float) -> void:
	if carried.body.sleeping or carried.body.freeze or fluid_left <= EMPTY:
		_flight_left = 0.0
		return
	_flight_left = maxf(0.0, _flight_left - dt)
	var before := _flight_from
	_flight_from = carried.body.global_transform * carried.box.get_center()
	if before.is_equal_approx(_flight_from):
		return
	for fire: Node in _fire_targets:
		if not fire.lit:
			continue
		var flame: Vector3 = fire.coals_world() + Vector3.UP * 0.14
		var at := Geometry3D.get_closest_point_to_segment(flame, before, _flight_from)
		if at.distance_squared_to(flame) > 0.20 * 0.20:
			continue
		_flight_ray.from = at
		_flight_ray.to = flame
		if not at.is_equal_approx(flame) and not get_world_3d().direct_space_state.intersect_ray(_flight_ray).is_empty():
			continue
		# This is only a sight and sound cue. Nothing is added to the fire or the floor.
		_flight_left = 0.0
		popped_litres = fluid_left
		fluid_left = 0.0
		_update_fluid_gauge()
		var fill := popped_litres / CAPACITY
		Fire.spawn_puff(self, at, Color(0.92, 0.95, 0.98), lerpf(0.055, 0.18, fill), 0.52, 0.55)
		Sounds.play("bottle_pop", at, lerpf(-12.0, -4.0, fill), lerpf(1.35, 1.0, fill))
		return


func _stop_squirt_audio(trim_short_onset: bool) -> void:
	if _squirt_loop != null and _squirt_loop.playing:
		_squirt_loop.stop()
	if trim_short_onset and _wet_hold_t < 0.24 and _onset_player != null and is_instance_valid(_onset_player) and _onset_player.playing:
		_onset_player.volume_db -= 8.0
	_onset_player = null
	_wet_squeezing = false
	_wet_hold_t = 0.0


func _hide_stream() -> void:
	stream_alight = false
	Fire.put_out(_flame)
	if _stream_mi != null and _stream_mi.visible:
		_stream_mesh.clear_surfaces()
		_stream_mi.visible = false


func spout_world() -> Vector3:
	return prop.to_global(_spout_local) if prop != null else global_position


func spout_dir() -> Vector3:
	return prop.global_basis.y.normalized() if prop != null else Vector3.UP


# Deterministic helper for tests or direct pours, plus used when stream/droplets strike a target.
func squirt(litres: float, explicit_target: Node = null) -> float:
	var used := clampf(litres, 0.0, fluid_left)
	if used <= 0.0:
		_update_fluid_gauge()
		return 0.0
	fluid_left -= used
	_update_fluid_gauge()
	var target := explicit_target if explicit_target != null else _nearest_fire_target(spout_world() + spout_dir() * 0.42, 0.72)
	if target != null and target.has_method("add_lighter_fluid"):
		target.add_lighter_fluid(used)
	return used


# Litres a second the stream carries: what crosses the nozzle each second, its area times the jet's speed
# (Q = pi r^2 v). A 2.8 mm jet at 1.85-4.10 m/s carries 11-25 ml/s, so a full 0.5 L bottle lasts about 20 s
# of squeezing hard, as a real one does. Squeezing harder shoots it faster, so more comes out.
func flow_rate(squeeze: float) -> float:
	return PI * NOZZLE_R * NOZZLE_R * lerpf(JET_SPEED_MIN, JET_SPEED_MAX, squeeze) * 1000.0


func _nearest_fire_target(at: Vector3, radius := 0.52) -> Node:
	var best: Node = null
	var best_d := radius
	for b: Node in _fires():
		var pt: Vector3 = b.coals_world() if b.has_method("coals_world") else (b as Node3D).global_position
		var d := Vector2(at.x - pt.x, at.z - pt.z).length()
		var dy := absf(at.y - pt.y)
		if d < best_d and dy < 0.65:
			best_d = d
			best = b
	return best


# The few behaviours that take lighter fluid, picked from all the house's behaviours once: they are asked
# for each tick the bottle pours.
func _fires() -> Array:
	if app == null or not ("house" in app) or app.house == null:
		return []
	if _fire_targets_of != app.house.behaviours.size():
		_fire_targets_of = app.house.behaviours.size()
		_fire_targets = app.house.behaviours.filter(func(b: Node) -> bool: return b.has_method("add_lighter_fluid"))
	return _fire_targets


func _physics_process(dt: float) -> void:
	var hand: XRController3D = carried.holder if carried != null else null
	if _flight_left > 0.0:
		_step_flight(dt)
		if _droplets.is_empty() and _splashes.is_empty():
			if _flight_left <= 0.0:
				set_physics_process(false)
			return
	var squeeze := _read_bottle_squeeze(hand)
	_smooth_squeeze = move_toward(_smooth_squeeze, squeeze, dt * (18.0 if squeeze >= _smooth_squeeze else 14.0))

	var is_empty := fluid_left <= EMPTY
	if prop != null:
		# Hollow empty plastic squashes a little deeper than a liquid-backed bottle and springs right back on release!
		var max_dent := 0.24 if is_empty else 0.17
		var dent := 1.0 - max_dent * _smooth_squeeze
		var bulge := 1.0 + (0.10 if is_empty else 0.075) * _smooth_squeeze
		prop.scale = Vector3(_rest_scale.x * bulge, _rest_scale.y, _rest_scale.z * dent)

	_empty_cd = maxf(0.0, _empty_cd - dt)
	_sputter_cd = maxf(0.0, _sputter_cd - dt)
	_flare_cd = maxf(0.0, _flare_cd - dt)
	_catch_cd = maxf(0.0, _catch_cd - dt)
	_feed_cd = maxf(0.0, _feed_cd - dt)

	if squeeze > 0.10 and not is_empty:
		if not _wet_squeezing:
			_wet_squeezing = true
			_wet_hold_t = 0.0
			_peak_wet_squeeze = squeeze
			_onset_player = Sounds.play("fluid_squirt", spout_world(), lerpf(-8.5, -3.5, squeeze), lerpf(0.94, 1.12, squeeze))
			if _squirt_loop != null and _squirt_loop.stream != null:
				_squirt_loop.global_position = spout_world()
				_squirt_loop.volume_db = -24.0
				_squirt_loop.pitch_scale = lerpf(0.94, 1.12, squeeze)
				if not _squirt_loop.playing:
					_squirt_loop.play()
		else:
			_wet_hold_t += dt
			_peak_wet_squeeze = maxf(_peak_wet_squeeze, squeeze)

		var sputter := clampf(1.0 - fluid_left / SPUTTER_LITRES, 0.0, 1.0)
		var pour := minf(flow_rate(squeeze) * dt, fluid_left)
		fluid_left -= pour
		_update_fluid_gauge()

		if _squirt_loop != null and _squirt_loop.playing:
			_squirt_loop.global_position = spout_world()
			var sustain_blend := clampf(_wet_hold_t / 0.18, 0.0, 1.0)
			var sputter_dip := sputter * (3.5 + 3.5 * sin(_wet_hold_t * 34.0))
			var target_db := lerpf(-10.5, -4.0, squeeze) - sputter_dip
			_squirt_loop.volume_db = lerpf(-24.0, target_db, sustain_blend)
			_squirt_loop.pitch_scale = lerpf(0.93, 1.13, squeeze)

		if sputter > 0.55 and _sputter_cd <= 0.0:
			_sputter_cd = 0.24
			Sounds.play("fluid_empty", spout_world(), -7.5, lerpf(1.04, 1.18, squeeze))

		if hand != null:
			_haptic_cd -= dt
			if _haptic_cd <= 0.0:
				_haptic_cd = 0.036
				Haptics.pulse(hand, 0.22 + 0.28 * squeeze, 0.032, 142.0)

		_update_continuous_stream(squeeze, sputter, dt, pour)

		_drop_cd -= dt
		if _drop_cd <= 0.0:
			_drop_cd = 0.034
			_spawn_droplet(squeeze)
	else:
		if _wet_squeezing:
			var peak_sq := _peak_wet_squeeze
			_stop_squirt_audio(true)
			# Releasing a still-filled bottle plays the wet suck-back & slosh glug to signify fluid remains!
			if squeeze <= 0.10 and fluid_left > SPUTTER_LITRES and peak_sq > 0.18:
				Sounds.play("fluid_glug", spout_world(), lerpf(-8.5, -3.5, peak_sq), randf_range(0.96, 1.05))
			_peak_wet_squeeze = 0.0
			if is_empty:
				_empty_armed = true

		if squeeze < 0.12:
			_empty_armed = true
			_empty_cd = minf(_empty_cd, 0.05)

		_hide_stream()
		_flush_feed()
		if is_empty and squeeze > 0.20 and _empty_armed and _empty_cd <= 0.0:
			_empty_armed = false
			_empty_cd = 0.12
			Sounds.play("fluid_empty", spout_world(), -4.0, lerpf(0.95, 1.08, squeeze))
			if hand != null:
				Haptics.pulse(hand, 0.32 * squeeze, 0.026, 92.0)
			# Subtle dry air puff out the tiny nozzle orifice:
			var puff_at := spout_world() + spout_dir() * 0.025
			Fire.spawn_puff(self, puff_at, Color(0.92, 0.95, 0.98), 0.014, 0.045, 0.22, false)

	_step_droplets(dt)
	_step_splashes(dt)

	if hand == null and _flight_left <= 0.0 and _droplets.is_empty() and _splashes.is_empty():
		_hide_stream()
		set_physics_process(false)


# Where the stream goes this tick, what it lands on, and whether it burns. `litres` is what it pours this
# tick: all of it goes where it lands (_land), into a fire's bed or onto the trail.
func _update_continuous_stream(squeeze: float, sputter: float, dt: float, litres: float) -> void:
	if _stream_mi == null or _stream_mesh == null:
		return
	var dir := spout_dir()
	var speed := lerpf(JET_SPEED_MIN, JET_SPEED_MAX, squeeze)
	var v0 := dir * speed
	var start := spout_world() + dir * 0.006
	var pts: Array[Vector3] = [start]
	var step_t := 0.024
	var prev := start
	var hit_point := Vector3.INF   # where the stream drawn meets something
	var landing := {}              # what what it pours lands on (_meet), drawn or past where it is drawn
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if get_world_3d() != null else null
	var excl: Array[RID] = []
	if carried != null and carried.body != null:
		excl.append(carried.body.get_rid())
	# A grill's body for the physics is a coarse drum much wider than its bowl, and loose things are not in
	# the mask: the stream asks it where it meets what you see of it instead (fluid_hit). The nearest fire
	# that has one, if it is within reach (the stream drawn reaches about 1.6 m).
	var seen_fire: Node = null
	var seen_d := 2.0
	for f: Node in _fires():
		if f.has_method("fluid_hit") and f.coals_world().distance_to(start) < seen_d:
			seen_d = f.coals_world().distance_to(start)
			seen_fire = f

	for k in range(1, STREAM_STEPS + 1):
		var t := float(k) * step_t
		var nxt := start + v0 * t + Vector3(0.0, -4.9 * t * t, 0.0)
		var hit := _meet(space, prev, nxt, excl, seen_fire)
		if not hit.is_empty():
			# It stops on what it meets, and only there: the logs and the coals are solid where you see them.
			# (It used to stop wherever it first came into a fire's bed, Fire.BED, up to 26 cm above the logs.)
			hit_point = hit.position
			pts.append(hit_point)
			landing = hit
			break
		pts.append(nxt)
		prev = nxt
	# Past where it is drawn the stream still flies on, and lands: aimed level from the hand it falls only
	# 72 cm in its drawn steps, and poured off the treehouse deck much further. Its arc goes on, undrawn, in
	# longer steps until it meets something, so what it pours lands where it would and is never lost in the air.
	var k_fall := 0
	while landing.is_empty() and k_fall < FALL_STEPS:
		k_fall += 1
		var t := float(STREAM_STEPS) * step_t + float(k_fall) * FALL_STEP_T
		var nxt := start + v0 * t + Vector3(0.0, -4.9 * t * t, 0.0)
		landing = _meet(space, prev, nxt, excl, seen_fire)
		prev = nxt

	if pts.size() < 2:
		_hide_stream()
		return

	# Alight from the first point that passes a flame, a lit fire's bed or a burning trail: on from there it
	# burns, and so does what it lands on. Once alight it stays so a little further out (hysteresis), so a
	# stream grazing a flame doesn't flicker.
	var tree := get_tree()
	var was_alight := stream_alight
	var lit_from := -1
	for i in pts.size():
		if Fire.burning_at(tree, pts[i], 0.13 if was_alight else 0.09, self):
			lit_from = i
			break
	stream_alight = lit_from >= 0
	if stream_alight:
		_flame.at = prop.to_local(pts[pts.size() - 1])
		Fire.light(_flame)
	else:
		Fire.put_out(_flame)
	var lit_v := float(lit_from) / float(pts.size() - 1) if stream_alight else 2.0

	_stream_mat.set_shader_parameter("sputter", sputter)
	_stream_mat.set_shader_parameter("lit_from", lit_v)
	_build_stream_tube(pts, squeeze, lit_v)
	_stream_mi.global_transform = Transform3D.IDENTITY
	_stream_mi.visible = true

	if stream_alight:
		if not was_alight and _catch_cd <= 0.0:
			_catch_cd = 0.3
			Sounds.play("fluid_ignite", pts[lit_from], -4.5, randf_range(1.04, 1.18))
		if _flare_cd <= 0.0:
			_flare_cd = 0.07 * randf_range(0.6, 1.4)
			Fire.spawn_puff(self, pts[randi_range(lit_from, pts.size() - 1)], Color(1.0, 0.56, 0.12), 0.03, 0.55, 0.3, false)

	_land(landing, litres, space, excl, seen_fire)
	if hit_point != Vector3.INF:
		_splash_cd -= dt
		if _splash_cd <= 0.0:
			_splash_cd = 0.065
			_spawn_splash(hit_point)


# What fluid going from `from` to `to` first meets: the house (STREAM_MASK), or what you see of the grill
# nearby (seen_fire's fluid_hit). {position, normal, host}, or empty. `host` is the thing it is on if that
# swings or is carried (a door, a lid, the grill), so fluid left there goes with it; null on the house itself.
func _meet(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, excl: Array[RID], seen_fire: Node) -> Dictionary:
	var hit := {}
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(from, to, STREAM_MASK)
		q.exclude = excl
		hit = space.intersect_ray(q)
		if not hit.is_empty():
			var body := hit.collider as CollisionObject3D
			hit.host = body if body != null and (body.collision_layer & MOVES) != 0 else null
	if seen_fire != null:
		var on_it: Dictionary = seen_fire.fluid_hit(from, to)
		if not on_it.is_empty() and (hit.is_empty() or from.distance_squared_to(on_it.position) < from.distance_squared_to(hit.position)):
			hit = on_it
	# The mouth and leaves aren't solid physics bodies. Catch the pour at
	# the fill level, before the normal ray would meet the ground below.
	if app and app.weather.leaves.visible:
		var leaves: Node = app.weather.leaves
		if not leaves.contents.is_empty() and to.distance_squared_to(leaves.can.global_position) < .84:
			var top: Vector3 = leaves.can_surface()
			var up: Vector3 = leaves.can.global_basis.y
			var a := (from - top).dot(up)
			var b := ((hit.get("position", to) as Vector3) - top).dot(up)
			if a >= 0 and b < 0:
				var point := from.lerp(hit.get("position", to), a / (a - b))
				if leaves.at_can(point):
					return {"position": point, "normal": up, "host": leaves.can}
	return hit


# Where `litres` poured this tick end up, landing as `landing` (_meet) says: in a fire's bed (its logs, its
# coals), soaking it; dripping off an underside onto what is below; or lying on what it meets as the trail,
# on that thing if it moves (FluidTrail.deposit's host). None is ever dropped: what lies on nothing you can
# see is counted in spilt_litres.
func _land(landing: Dictionary, litres: float, space: PhysicsDirectSpaceState3D, excl: Array[RID], seen_fire: Node) -> void:
	if litres <= 0.0:
		return
	if not landing.is_empty() and (landing.normal as Vector3).y <= UNDERSIDE:
		# The underside of something (a ceiling, the grill's bowl, its ash pan from below): it drips off onto
		# what is below, the floor under a ceiling too. Not into a fire's bed it meets from below, through the bowl.
		var at: Vector3 = landing.position
		landing = _meet(space, at + Vector3.DOWN * 0.01, at + Vector3.DOWN * DRIP_REACH, excl, seen_fire)
	if landing.is_empty() or (landing.normal as Vector3).y <= UNDERSIDE:
		spilt_litres += litres   # nothing below at all: off the edge of the world
		return
	var lies: Vector3 = landing.position
	var into_fire := _fire_bed_at(lies)
	if into_fire != null:
		_feed(into_fire, litres, stream_alight)
		return
	var tree := get_tree()
	if Fire.on_water(tree, lies):
		spilt_litres += litres
		return
	if app and app.weather.leaves.visible and app.weather.leaves.soak(lies, litres):
		if stream_alight:
			app.weather.leaves.fires.ignite(lies)
		else:
			Fire.ask(app.weather.leaves.fires, lies, 0.3)
		return
	var trail := FluidTrail.for_house(app.house if app and "house" in app else null, app)
	if trail == null:
		spilt_litres += litres
		return
	trail.deposit(lies, landing.normal, litres, stream_alight, landing.get("host"))


# The fire whose bed (Fire.BED: its logs, its coals) `at` is in, if any.
func _fire_bed_at(at: Vector3) -> Node:
	var fire := _nearest_fire_target(at, 0.4)
	if fire != null and fire.has_method("coals_world") and Fire.in_bed(fire.coals_world(), at):
		return fire
	return null


# Fluid landing in a fire's bed soaks it, or flares it if it is lit; burning fluid lights it. What lands
# each tick is handed over a few times a second, not every tick: each flare is a whoosh and a puff.
func _feed(fire: Node, litres: float, alight: bool) -> void:
	if fire != _feed_target:
		_flush_feed()
		_feed_target = fire
	_feed_litres += litres
	_feed_alight = _feed_alight or alight
	if _feed_cd <= 0.0:
		_flush_feed()


func _flush_feed() -> void:
	if _feed_litres > 0.0 and is_instance_valid(_feed_target):
		_feed_target.add_lighter_fluid(_feed_litres)
		if _feed_alight and not bool(_feed_target.get("lit")) and _feed_target.has_method("ignite"):
			_feed_target.ignite()
		_feed_cd = 0.12
	_feed_litres = 0.0
	_feed_alight = false


func _build_stream_tube(pts: Array[Vector3], squeeze: float, lit_v: float) -> void:
	_stream_mesh.clear_surfaces()
	var n := pts.size()
	var rings: Array = []
	var up_prev := Vector3.RIGHT if absf(spout_dir().dot(Vector3.RIGHT)) < 0.85 else Vector3.FORWARD
	for i in n:
		var tang: Vector3
		if i == 0:
			tang = (pts[1] - pts[0]).normalized()
		elif i == n - 1:
			tang = (pts[n - 1] - pts[n - 2]).normalized()
		else:
			var s_dir := (pts[i + 1] - pts[i - 1])
			tang = s_dir.normalized() if s_dir.length_squared() > 1e-6 else Vector3.DOWN
		if tang.length_squared() < 0.1:
			tang = Vector3.DOWN
		var side := up_prev - tang * up_prev.dot(tang)
		if side.length_squared() < 1e-5:
			var fb := Vector3.UP if absf(tang.y) < 0.9 else Vector3.RIGHT
			side = (fb - tang * fb.dot(tang)).normalized()
		else:
			side = side.normalized()
		up_prev = side
		var bino := tang.cross(side).normalized()
		var v_frac := float(i) / float(maxi(n - 1, 1))
		# It leaves the nozzle NOZZLE_R thick, the width that sets how much it pours (flow_rate). Further out it is
		# drawn a little fuller, where a real jet starts to wobble and break into drops, so it reads at arm's
		# length; where it burns, the flame round it is fatter.
		var r := NOZZLE_R * lerpf(1.0, 1.25 + 0.15 * squeeze, smoothstep(0.0, 0.55, v_frac)) * (1.0 - 0.30 * smoothstep(0.75, 1.0, v_frac))
		r *= 1.0 + 1.6 * smoothstep(lit_v, lit_v + 0.1, v_frac)
		var ring_p: Array[Vector3] = []
		var ring_n: Array[Vector3] = []
		for s in range(STREAM_SIDES + 1):
			var ang := TAU * float(s % STREAM_SIDES) / float(STREAM_SIDES)
			var nrm := side * cos(ang) + bino * sin(ang)
			ring_n.append(nrm)
			ring_p.append(pts[i] + nrm * r)
		rings.append([ring_p, ring_n, v_frac])

	_stream_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n - 1):
		var p0: Array[Vector3] = rings[i][0]
		var n0: Array[Vector3] = rings[i][1]
		var v0: float = rings[i][2]
		var p1: Array[Vector3] = rings[i + 1][0]
		var n1: Array[Vector3] = rings[i + 1][1]
		var v1: float = rings[i + 1][2]
		for s in STREAM_SIDES:
			var u0 := float(s) / float(STREAM_SIDES)
			var u1 := float(s + 1) / float(STREAM_SIDES)
			_stream_mesh.surface_set_normal(n0[s]); _stream_mesh.surface_set_uv(Vector2(u0, v0)); _stream_mesh.surface_add_vertex(p0[s])
			_stream_mesh.surface_set_normal(n0[s + 1]); _stream_mesh.surface_set_uv(Vector2(u1, v0)); _stream_mesh.surface_add_vertex(p0[s + 1])
			_stream_mesh.surface_set_normal(n1[s + 1]); _stream_mesh.surface_set_uv(Vector2(u1, v1)); _stream_mesh.surface_add_vertex(p1[s + 1])

			_stream_mesh.surface_set_normal(n0[s]); _stream_mesh.surface_set_uv(Vector2(u0, v0)); _stream_mesh.surface_add_vertex(p0[s])
			_stream_mesh.surface_set_normal(n1[s + 1]); _stream_mesh.surface_set_uv(Vector2(u1, v1)); _stream_mesh.surface_add_vertex(p1[s + 1])
			_stream_mesh.surface_set_normal(n1[s]); _stream_mesh.surface_set_uv(Vector2(u0, v1)); _stream_mesh.surface_add_vertex(p1[s])
	_stream_mesh.surface_end()


func _spawn_splash(at: Vector3) -> void:
	if _splashes.size() >= 8:
		return
	var mi := MeshInstance3D.new()
	mi.set_meta("no_ink", true)
	mi.mesh = _splash_mesh
	var mat := _splash_base_mat.duplicate() as StandardMaterial3D
	mi.material_override = mat
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = at + Vector3(0.0, 0.004, 0.0)
	mi.rotation.y = randf() * TAU
	mi.scale = Vector3(0.35, 1.0, 0.35)
	_splashes.append({"mesh": mi, "mat": mat, "age": 0.0, "life": 0.24})


func _step_splashes(dt: float) -> void:
	var i := _splashes.size() - 1
	while i >= 0:
		var sp := _splashes[i]
		var age := float(sp.age) + dt
		var life := float(sp.life)
		sp.age = age
		var mi: MeshInstance3D = sp.mesh
		if age >= life or not is_instance_valid(mi):
			if is_instance_valid(mi):
				mi.queue_free()
			_splashes.remove_at(i)
		else:
			var t := age / life
			var sc := lerpf(0.35, 1.25, t)
			mi.scale = Vector3(sc, 1.0, sc)
			var mat: StandardMaterial3D = sp.mat
			mat.albedo_color.a = 0.58 * (1.0 - t)
		i -= 1


func _spawn_droplet(squeeze: float) -> void:
	if _droplets.size() >= MAX_DROPS:
		return
	var dir := spout_dir()
	var speed := lerpf(JET_SPEED_MIN, JET_SPEED_MAX, squeeze)
	var jitter := Vector3(randf_range(-0.05, 0.05), randf_range(-0.035, 0.035), randf_range(-0.05, 0.05))
	_droplets.append({"pos": spout_world() + dir * 0.012, "vel": dir * speed + jitter, "age": 0.0})


# The fine drops that break off the stream, only for the look: they fly until they land, then go.
func _step_droplets(dt: float) -> void:
	if _droplets.is_empty():
		if _drop_mm.visible_instance_count > 0:
			_drop_mm.visible_instance_count = 0
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if get_world_3d() != null else null
	var excl: Array[RID] = []
	if carried != null and carried.body != null:
		excl.append(carried.body.get_rid())
	var i := _droplets.size() - 1
	while i >= 0:
		var d := _droplets[i]
		d.age = float(d.age) + dt
		var prev_pos: Vector3 = d.pos
		var vel: Vector3 = d.vel + Vector3(0.0, -9.8, 0.0) * dt
		var next_pos: Vector3 = prev_pos + vel * dt
		d.vel = vel
		d.pos = next_pos
		var landed := false
		if space != null and next_pos.distance_squared_to(prev_pos) > 1e-6:
			var q := PhysicsRayQueryParameters3D.create(prev_pos, next_pos, Layers.WORLD | Layers.HAND_WORLD)
			q.exclude = excl
			landed = not space.intersect_ray(q).is_empty()
		if landed or float(d.age) > 1.35:
			_droplets.remove_at(i)
		i -= 1
	_drop_mm.visible_instance_count = _droplets.size()
	for k in _droplets.size():
		var vel: Vector3 = _droplets[k].vel
		var b := Basis.IDENTITY
		if vel.length() > 0.2:   # drawn a little long along its flight
			var up := vel.normalized()
			var side := up.cross(Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD).normalized()
			b = Basis(side, up * 1.65, side.cross(up).normalized())
		_drop_mm.set_instance_transform(k, Transform3D(b, _droplets[k].pos))


func tidy() -> void:
	_flight_left = 0.0
	popped_litres = 0.0
	fluid_left = CAPACITY
	_stop_squirt_audio(false)
	_peak_wet_squeeze = 0.0
	_empty_armed = true
	_update_fluid_gauge()
	_hide_stream()
	if prop != null:
		prop.scale = _rest_scale
	_droplets.clear()
	_drop_mm.visible_instance_count = 0
	_feed_litres = 0.0
	for sp in _splashes:
		if is_instance_valid(sp.mesh):
			(sp.mesh as Node).queue_free()
	_splashes.clear()
	set_physics_process(false)
