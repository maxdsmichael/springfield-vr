# Behaviour "tape_measure": a pullable, one-hand-lockable, spring-retracting contractor tape measure.
#
# How it feels:
#   - The yellow 19 mm cambered steel blade exits strictly straight out of the narrow rigid mouth slit
#     (zero unnatural sideways plane-yaw wobbling!). When held in one hand while pulling at an angle with
#     the other hand in VR, the tape housing naturally pivots in your palm to aim the slit toward your pull!
#   - Hold the tape measure in one hand and pinch either the metal end-tang OR any spot along the extended
#     yellow steel blade with your other hand: pull hand-over-hand out to the full 2.5 m with real centimetre
#     and inch markings, ticking physically every 4.5 cm.
#   - Press your thumb on the top face button (A/X, or B on right controller), pull the trigger while holding
#     by grip, or press the red 3D thumb-lock slider on the nose with a fingertip to click the lock IN or OUT
#     with one hand!
#   - Release the lock (or let go of the blade while unlocked) and the internal coil spring rushes the steel
#     ribbon back into your palm with realistic accelerating TruTouch pulses, finishing with a weighty,
#     speed-scaled mechanical CHUNK!
extends Node3D

const MOUTH := Vector3(-0.041, 0.013, 0.0)       # where the blade leaves the front-bottom nose (prop frame)
const LOCK_UP := Vector3(-0.040, 0.046, 0.0)     # thumb-lock slider position when unlocked
const LOCK_DOWN := Vector3(-0.042, 0.039, 0.0)   # thumb-lock slider position when locked
const OUT_DIR := Vector3.LEFT                    # rigid mouth slit direction (-X in prop frame)
const MAX_LENGTH := 2.5                          # metres of steel tape
const TICK_STEP := 0.045                         # metres between spring-coil ticks
const RETRACT_ACCEL := 18.0                      # m/s^2 coil spring pull
const RETRACT_TOP := 4.6                         # m/s fastest retraction speed
const BLADE_HALF_W := 0.0095                     # 19 mm wide contractor blade
const BLADE_CAMBER := 0.0018                     # U-curve camber across the steel ribbon

const BLADE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float extended_m = 0.0;

void fragment() {
	float m = UV.x * extended_m;
	vec3 yellow = vec3(0.96, 0.78, 0.11);
	vec3 ink = vec3(0.10, 0.09, 0.09);
	vec3 red = vec3(0.80, 0.18, 0.15);
	vec3 col = yellow;

	float edge = min(UV.y, 1.0 - UV.y);
	if (edge < 0.045) {
		col = ink;
	} else {
		float cm_phase = abs( fract(m * 100.0 + 0.5) - 0.5 ) / 100.0;
		float dm_phase = abs( fract(m * 10.0 + 0.5) - 0.5 ) / 10.0;
		float half_dm = abs( fract(m * 20.0 + 0.5) - 0.5 ) / 20.0;
		if (dm_phase < 0.0012 && UV.y < 0.44) {
			col = red;
		} else if (half_dm < 0.0009 && UV.y < 0.34) {
			col = ink;
		} else if (cm_phase < 0.0007 && UV.y < 0.22) {
			col = ink;
		}

		float in_phase = abs( fract(m / 0.0254 + 0.5) - 0.5 ) * 0.0254;
		float ft_phase = abs( fract(m / 0.3048 + 0.5) - 0.5 ) * 0.3048;
		if (ft_phase < 0.0015 && UV.y > 0.56) {
			col = red;
		} else if (in_phase < 0.0008 && UV.y > 0.74) {
			col = ink;
		}
	}
	ALBEDO = col;
}
"""


# Custom Holdable for the steel blade & end-tang so `far_from` covers the entire extended ribbon (up to 2.5 m)
# and `grip_at` locks the pinching hand onto the exact spot along the steel ribbon that was grabbed.
class BladeGrip extends Holdable:
	var owner_tape: Node3D
	var grab_spot: Node3D

	func _init() -> void:
		latchable = true

	func _reach_box() -> AABB:
		var r: float = (float(owner_tape.get("extended")) + 0.18) if owner_tape != null else 0.2
		return AABB(Vector3(-r, -r, -r), Vector3(r * 2.0, r * 2.0, r * 2.0))

	func grip_at(hand: Transform3D) -> Transform3D:
		if owner_tape != null and grab_spot != null:
			var palm := hand * Hands.GRIP
			var mouth_w: Vector3 = owner_tape.prop.to_global(owner_tape.MOUTH)
			var tang_w: Vector3 = owner_tape._tang_root.global_position
			var target := tang_w
			if owner_tape.extended > 0.02:
				target = Geometry3D.get_closest_point_to_segment(palm, mouth_w, tang_w)
				var along := clampf(mouth_w.distance_to(target), 0.0, owner_tape.extended)
				grab_spot.position = owner_tape.MOUTH + owner_tape.OUT_DIR * along
			else:
				grab_spot.position = owner_tape._tang_root.position
			return hand.translated(target - palm)
		return hand


var app: Node
var prop: Node3D
var carried: Carried
var tang_grip: BladeGrip
var extended := 0.0                # metres of blade currently pulled out
var locked := false                # whether the thumb lock holds the blade extended
var chunk_count := 0               # how many times the retracting tang has CHUNKed home, for tests
var tick_count := 0                # how many pull/retract ticks have fired, for tests

var _dir_local := OUT_DIR          # strictly locked to OUT_DIR (rigid housing slit)
var _retract_speed := 0.0
var _retract_start_len := 0.0
var _last_tick_at := 0.0
var _zip_played := false
var _haptic_clock := 0.0
var _was_trigger := false
var _was_thumb := false
var _ignore_initial_trigger := false
var _finger_on_lock := false
var _grab_extra_len := 0.0         # metres of tape beyond the spot pinched on the ribbon (for hand-over-hand pulls!)

var _tang_root: Node3D
var _grab_spot: Node3D
var _lock_mesh: MeshInstance3D
var _blade_mesh: MeshInstance3D
var _blade_mat: ShaderMaterial
var _blade_len := -1.0             # the length the blade is drawn at; it changes only when this differs from `extended`

static var _blade_shader: Shader


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	carried = prop.get_meta("carried", null)
	_build_parts()
	if carried:
		carried.has_place = true
		carried.taken.connect(_on_body_taken)
		carried.released.connect(func(_hand):
			_was_trigger = false
			_was_thumb = false
			_ignore_initial_trigger = false
			_wake())
	set_process(false)


func _build_parts() -> void:
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.76, 0.80, 0.83)
	steel_mat.roughness = 0.45

	var slit_mat := StandardMaterial3D.new()
	slit_mat.albedo_color = Color(0.12, 0.11, 0.12)
	slit_mat.roughness = 0.9

	var lock_mat := StandardMaterial3D.new()
	lock_mat.albedo_color = Color(0.84, 0.20, 0.16)
	lock_mat.roughness = 0.8

	# Visible rigid rectangular mouth-slit bezel on the nose where the 19 mm blade emerges:
	var slit_mesh := MeshInstance3D.new()
	slit_mesh.name = "tape_mouth_slit"
	var s_box := BoxMesh.new()
	s_box.size = Vector3(0.003, 0.005, BLADE_HALF_W * 2.25)
	slit_mesh.mesh = s_box
	slit_mesh.material_override = slit_mat
	slit_mesh.position = MOUTH + Vector3(0.001, 0.0005, 0.0)
	prop.add_child(slit_mesh)

	_lock_mesh = MeshInstance3D.new()
	_lock_mesh.name = "tape_lock"
	var l_box := BoxMesh.new()
	l_box.size = Vector3(0.010, 0.015, 0.018)
	_lock_mesh.mesh = l_box
	_lock_mesh.material_override = lock_mat
	_lock_mesh.position = LOCK_UP
	prop.add_child(_lock_mesh)

	_tang_root = Node3D.new()
	_tang_root.name = "tape_tang"
	_tang_root.position = MOUTH
	prop.add_child(_tang_root)

	_grab_spot = Node3D.new()
	_grab_spot.name = "tape_grab_spot"
	_grab_spot.position = MOUTH
	prop.add_child(_grab_spot)

	var hook_plate := MeshInstance3D.new()
	var h_box := BoxMesh.new()
	h_box.size = Vector3(0.003, 0.022, 0.021)
	hook_plate.mesh = h_box
	hook_plate.material_override = steel_mat
	hook_plate.position = Vector3(-0.0015, -0.004, 0.0)
	_tang_root.add_child(hook_plate)

	var rivet_tab := MeshInstance3D.new()
	var r_box := BoxMesh.new()
	r_box.size = Vector3(0.015, 0.002, 0.019)
	rivet_tab.mesh = r_box
	rivet_tab.material_override = steel_mat
	rivet_tab.position = Vector3(0.006, 0.004, 0.0)
	_tang_root.add_child(rivet_tab)

	tang_grip = BladeGrip.new()
	tang_grip.owner_tape = self
	tang_grip.grab_spot = _grab_spot
	tang_grip.part = _grab_spot
	tang_grip.within = 0.09
	tang_grip.priority = 2
	tang_grip.measure = func(point: Vector3) -> float:
		var mouth_w := prop.to_global(MOUTH)
		var tang_w := _tang_root.global_position
		if extended <= 0.01:
			return point.distance_to(tang_w)
		var closest := Geometry3D.get_closest_point_to_segment(point, mouth_w, tang_w)
		return point.distance_to(closest)
	tang_grip.allowed = func(hand: XRController3D) -> bool:
		return (carried != null and carried.holder != null and hand != carried.holder) or extended > 0.015
	_tang_root.add_child(tang_grip)
	tang_grip.taken.connect(_on_blade_taken)
	tang_grip.released.connect(func(_hand: XRController3D):
		_retract_speed = 0.0
		_retract_start_len = extended
		_zip_played = false
		_wake())

	_blade_mesh = MeshInstance3D.new()
	_blade_mesh.name = "tape_blade"
	_blade_mesh.mesh = _unit_blade()
	_blade_mat = ShaderMaterial.new()
	_blade_mat.shader = blade_shader()
	_blade_mesh.material_override = _blade_mat
	_blade_mesh.visible = false
	prop.add_child(_blade_mesh)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/toolbox.gd").tape(slit_mesh, _lock_mesh, hook_plate, rivet_tab, _blade_mesh)


func _on_blade_taken(hand: XRController3D) -> void:
	_retract_speed = 0.0
	_zip_played = false
	_dir_local = OUT_DIR
	var mouth_w := prop.to_global(MOUTH)
	var tang_w := _tang_root.global_position
	if extended > 0.02:
		var closest := Geometry3D.get_closest_point_to_segment(hand.global_position, mouth_w, tang_w)
		var along := clampf(mouth_w.distance_to(closest), 0.0, extended)
		# Grabbing closer to the mouth lets you pull another full arm-span stroke out of the case!
		_grab_extra_len = maxf(0.0, extended - along)
		_grab_spot.position = MOUTH + OUT_DIR * along
	else:
		_grab_extra_len = 0.0
		_grab_spot.position = _tang_root.position
	Haptics.clack(hand, 0.48)
	_wake()


func _on_body_taken(hand: XRController3D) -> void:
	var trig_now: bool = bool(app.grabber.pulling_trigger(hand))
	var pull_only: bool = trig_now and hand.get_has_tracking_data() and hand.get_float("grip") < 0.35
	_ignore_initial_trigger = pull_only
	_was_trigger = trig_now
	_was_thumb = bool(app.grabber.pressing_thumb(hand))
	_wake()


func _wake() -> void:
	set_process(true)


func set_locked(on: bool) -> void:
	if locked == on:
		return
	locked = on
	_lock_mesh.position = LOCK_DOWN if locked else LOCK_UP
	_retract_speed = 0.0
	_retract_start_len = extended
	_zip_played = false
	Sounds.play("knob_chunk" if locked else "knob_click", _lock_mesh.global_position, -2.0, 1.12 if locked else 1.25)
	if carried and carried.holder:
		Haptics.clack(carried.holder, 0.76 if locked else 0.62)
	_wake()


func toggle_lock() -> void:
	set_locked(not locked)


func _check_lock_inputs() -> void:
	if carried and carried.holder:
		var holder := carried.holder
		# 1. One-handed top thumb button (A/X, or B on right controller): natural thumb press on the lock!
		var thumb_now: bool = bool(app.grabber.pressing_thumb(holder))
		if thumb_now and not _was_thumb:
			toggle_lock()
		_was_thumb = thumb_now

		# 2. Index trigger while holding case by grip also toggles the lock cleanly.
		var trig: bool = bool(app.grabber.pulling_trigger(holder))
		if not trig:
			_ignore_initial_trigger = false
		elif not _was_trigger and not _ignore_initial_trigger:
			toggle_lock()
		_was_trigger = trig

	# 3. Physical 3D thumb-lock slider on top of the nose can also be pushed by the other hand's fingertip.
	var lock_world := _lock_mesh.global_position
	var near_tip := false
	for pair: Array in PushButton.tips():
		var tip: Vector3 = pair[0]
		if tip.distance_to(lock_world) < 0.026:
			near_tip = true
			break
	if near_tip and not _finger_on_lock:
		toggle_lock()
	_finger_on_lock = near_tip


# When holding the case in a tracked VR hand and pulling the blade off-axis with the other hand, pivot the
# case naturally in your grip toward the pulling hand so the blade ALWAYS exits straight out of the rigid slit!
func _steer_case_toward_pull(dt: float) -> void:
	if carried == null or carried.holder == null or tang_grip.holder == null:
		return
	if not carried.holder.get_has_tracking_data():
		return
	var mouth_w := prop.to_global(MOUTH)
	var to_pull := tang_grip.holder.global_position - mouth_w
	var pull_len := to_pull.length()
	if pull_len < 0.09:
		return
	var cur_out_w := (carried.body.global_basis * OUT_DIR).normalized()
	var wanted_out_w := (to_pull / pull_len)
	var turn_q := Quaternion(cur_out_w, cur_out_w.slerp(wanted_out_w, clampf(12.0 * dt, 0.0, 1.0)).normalized())
	var cur_xf := carried.holder.global_transform * carried._grip
	var pivot_w := cur_xf * carried.box.get_center()
	var new_basis := (Basis(turn_q) * cur_xf.basis).orthonormalized()
	var new_origin := pivot_w - new_basis * carried.box.get_center()
	carried._grip = carried.holder.global_transform.affine_inverse() * Transform3D(new_basis, new_origin)


func _update_blade_visual() -> void:
	_dir_local = OUT_DIR
	_tang_root.position = MOUTH + OUT_DIR * extended
	if tang_grip and tang_grip.holder == null:
		_grab_spot.position = _tang_root.position
	var width_ax := Vector3.BACK       # +Z across the 19 mm width
	var normal_ax := Vector3.UP        # +Y camber upward
	_tang_root.basis = Basis(-OUT_DIR, normal_ax, width_ax)

	if extended <= 0.003:
		_blade_mesh.visible = false
		return
	_blade_mesh.visible = true
	if extended == _blade_len:   # held still, or locked out: nothing to redo
		return
	_blade_len = extended
	_blade_mat.set_shader_parameter("extended_m", extended)
	# The 1 m blade made once (_unit_blade), stretched out of the mouth to its length: OUT_DIR is along x.
	_blade_mesh.transform = Transform3D(Basis.from_scale(Vector3(extended, 1.0, 1.0)), MOUTH)


# The blade's shader, one for every tape so it is compiled once; the house's warm-up can draw it.
static func blade_shader() -> Shader:
	if _blade_shader == null:
		_blade_shader = Shader.new()
		_blade_shader.code = BLADE_SHADER
	return _blade_shader


# The steel ribbon, 1 m long from the mouth (at its origin) along OUT_DIR: two strips meeting at the
# raised middle (its camber) and dropping to each edge. The shader marks it by the real length.
func _unit_blade() -> ArrayMesh:
	var p_tang := OUT_DIR
	var w := Vector3.BACK * BLADE_HALF_W   # +Z across the 19 mm width
	var c := Vector3.UP * BLADE_CAMBER     # +Y camber upward
	var m_l := -w
	var m_c := c
	var m_r := w
	var t_l := p_tang - w
	var t_c := p_tang + c
	var t_r := p_tang + w

	var verts := PackedVector3Array([
		t_l, t_c, m_c, t_l, m_c, m_l,
		t_c, t_r, m_r, t_c, m_r, m_c,
	])
	var uvs := PackedVector2Array([
		Vector2(0, 0.0), Vector2(0, 0.5), Vector2(1, 0.5), Vector2(0, 0.0), Vector2(1, 0.5), Vector2(1, 0.0),
		Vector2(0, 0.5), Vector2(0, 1.0), Vector2(1, 1.0), Vector2(0, 0.5), Vector2(1, 1.0), Vector2(1, 0.5),
	])
	var norms := PackedVector3Array()
	norms.resize(12)
	norms.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


func _process(dt: float) -> void:
	_check_lock_inputs()

	if tang_grip.holder != null:
		_steer_case_toward_pull(dt)
		_dir_local = OUT_DIR
		var local_pull := prop.global_transform.affine_inverse() * tang_grip.holder.global_position - MOUTH
		var hand_dist := maxf(local_pull.dot(OUT_DIR), 0.0)
		if hand_dist > 0.004 or _grab_extra_len > 0.0:
			var candidate := clampf(hand_dist + _grab_extra_len, 0.0, MAX_LENGTH)
			if locked and candidate < extended:
				_grab_extra_len = maxf(0.0, extended - hand_dist)
			else:
				extended = candidate
			_grab_spot.position = MOUTH + OUT_DIR * clampf(hand_dist, 0.0, extended)
		else:
			if not locked:
				extended = 0.0
			_grab_spot.position = MOUTH
		if absf(extended - _last_tick_at) >= TICK_STEP:
			_last_tick_at = extended
			tick_count += 1
			Sounds.play("tape_tick", prop.global_transform * MOUTH, -14.0, randf_range(0.95, 1.06))
			Haptics.tick(tang_grip.holder, 0.34, 195.0)
			if carried and carried.holder:
				Haptics.tick(carried.holder, 0.28, 165.0)
		_update_blade_visual()
		return

	if not locked and extended > 0.0:
		if not _zip_played and extended > 0.10:
			_zip_played = true
			_retract_start_len = maxf(_retract_start_len, extended)
			Sounds.play("tape_zip", prop.global_transform * MOUTH, -3.0, randf_range(0.96, 1.05))
		_retract_speed = minf(_retract_speed + RETRACT_ACCEL * dt, RETRACT_TOP)
		extended = maxf(0.0, extended - _retract_speed * dt)
		_dir_local = OUT_DIR

		if absf(extended - _last_tick_at) >= TICK_STEP:
			_last_tick_at = extended
			tick_count += 1
		if carried and carried.holder and extended > 0.0:
			_haptic_clock -= dt
			if _haptic_clock <= 0.0:
				var speed_share := clampf(_retract_speed / 3.8, 0.0, 1.0)
				_haptic_clock = lerpf(0.046, 0.028, speed_share)
				Haptics.pulse(carried.holder, lerpf(0.36, 0.86, speed_share), 0.024, lerpf(138.0, 192.0, speed_share))

		if extended <= 0.0:
			extended = 0.0
			_dir_local = OUT_DIR
			_last_tick_at = 0.0
			if _retract_speed > 0.28:
				chunk_count += 1
				var impact_share := clampf(maxf(_retract_speed / 3.4, _retract_start_len / 1.4), 0.35, 1.0)
				var loud := linear_to_db(lerpf(0.45, 1.0, impact_share))
				Sounds.play("tape_chunk", prop.global_transform * MOUTH, loud, randf_range(0.97, 1.03))
				if carried and carried.holder:
					var punch := lerpf(0.55, 1.0, impact_share)
					Haptics.play(carried.holder, [
						[158.0, punch, 0.062],
						[0.0,   0.0,   0.016],
						[112.0, punch * 0.62, 0.038],
					])
			_retract_speed = 0.0
			_retract_start_len = 0.0
			_zip_played = false
		_update_blade_visual()
		return

	_update_blade_visual()
	if carried == null or carried.holder == null:
		set_process(false)


func tidy() -> void:
	if tang_grip and tang_grip.holder and app and app.grabber:
		app.grabber.release(tang_grip.holder)
	locked = false
	extended = 0.0
	_grab_extra_len = 0.0
	_retract_speed = 0.0
	_retract_start_len = 0.0
	_last_tick_at = 0.0
	_zip_played = false
	_dir_local = OUT_DIR
	if _lock_mesh:
		_lock_mesh.position = LOCK_UP
	_update_blade_visual()
	set_process(false)
