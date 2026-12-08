# Behaviour "tape_measure": a pullable, lockable, spring-retracting contractor tape measure.
#
# How it feels:
#   - Hold the tape measure in one hand and pinch the metal end-tang at its mouth with your other hand:
#     pull out up to 2.5 m of cambered yellow steel blade with real centimetre and inch markings,
#     ticking softly every 4.5 cm.
#   - Pull the trigger on the hand holding the case (or press the thumb-lock slider on its nose with a
#     fingertip) to click the thumb lock down: let go of the tang and the blade stays extended.
#   - Unlock it (or let go of the tang while unlocked) and the coil spring zips the steel blade back
#     into your palm with accelerating TruTouch haptics, finishing with a heavy mechanical CHUNK!
extends Node3D

const MOUTH := Vector3(-0.041, 0.013, 0.0)       # where the blade leaves the front-bottom nose (prop frame)
const LOCK_UP := Vector3(-0.040, 0.046, 0.0)     # thumb-lock slider position when unlocked
const LOCK_DOWN := Vector3(-0.042, 0.039, 0.0)   # thumb-lock slider position when locked
const OUT_DIR := Vector3.LEFT                    # default blade direction out of the mouth (-X)
const MAX_LENGTH := 2.5                          # metres of steel tape
const TICK_STEP := 0.045                         # metres between spring-coil ticks
const RETRACT_ACCEL := 15.0                      # m/s^2 spring pull
const RETRACT_TOP := 4.2                         # m/s fastest retraction speed
const BLADE_HALF_W := 0.0095                     # 19 mm wide contractor blade
const BLADE_CAMBER := 0.0018                     # subtle U-curve camber across the steel ribbon

const BLADE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float extended_m = 0.0;

void fragment() {
	// UV.x runs 0 at the metal tang to 1 at the mouth; UV.y runs 0..1 across the 19 mm width.
	float m = UV.x * extended_m;
	vec3 yellow = vec3(0.96, 0.78, 0.11);
	vec3 ink = vec3(0.10, 0.09, 0.09);
	vec3 red = vec3(0.80, 0.18, 0.15);
	vec3 col = yellow;

	// Dark steel borders along top & bottom edges.
	float edge = min(UV.y, 1.0 - UV.y);
	if (edge < 0.045) {
		col = ink;
	} else {
		// Metric edge (UV.y < 0.5): 1 cm, 5 cm, and 10 cm ticks.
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

		// Imperial edge (UV.y > 0.5): 1 inch (0.0254 m) and 1 foot (0.3048 m) stud marks.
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

var app: Node
var prop: Node3D
var carried: Carried
var tang_grip: Holdable
var extended := 0.0                # metres of blade currently pulled out
var locked := false                # whether the thumb lock holds the blade extended
var chunk_count := 0               # how many times the retracting tang has CHUNKed home, for tests
var tick_count := 0                # how many pull/retract ticks have fired, for tests

var _dir_local := OUT_DIR          # current blade unit vector in prop's local space
var _retract_speed := 0.0
var _last_tick_at := 0.0
var _zip_played := false
var _haptic_clock := 0.0
var _was_trigger := false
var _ignore_initial_trigger := false
var _finger_on_lock := false

var _tang_root: Node3D
var _lock_mesh: MeshInstance3D
var _blade_mesh: MeshInstance3D
var _blade_mat: ShaderMaterial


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
			_ignore_initial_trigger = false
			_wake())
	set_process(false)


func _build_parts() -> void:
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.76, 0.80, 0.83)
	steel_mat.roughness = 0.45

	var lock_mat := StandardMaterial3D.new()
	lock_mat.albedo_color = Color(0.82, 0.22, 0.18)
	lock_mat.roughness = 0.8

	# Sliding thumb-lock switch on the front slope above the mouth.
	_lock_mesh = MeshInstance3D.new()
	_lock_mesh.name = "tape_lock"
	var l_box := BoxMesh.new()
	l_box.size = Vector3(0.008, 0.013, 0.016)
	_lock_mesh.mesh = l_box
	_lock_mesh.material_override = lock_mat
	_lock_mesh.position = LOCK_UP
	prop.add_child(_lock_mesh)

	# Riveted L-shaped steel end-tang at the mouth, carrying a priority-2 Holdable.
	_tang_root = Node3D.new()
	_tang_root.name = "tape_tang"
	_tang_root.position = MOUTH
	prop.add_child(_tang_root)

	var hook_plate := MeshInstance3D.new()
	var h_box := BoxMesh.new()
	h_box.size = Vector3(0.003, 0.021, 0.020)
	hook_plate.mesh = h_box
	hook_plate.material_override = steel_mat
	hook_plate.position = Vector3(-0.0015, -0.004, 0.0)
	_tang_root.add_child(hook_plate)

	var rivet_tab := MeshInstance3D.new()
	var r_box := BoxMesh.new()
	r_box.size = Vector3(0.014, 0.002, 0.018)
	rivet_tab.mesh = r_box
	rivet_tab.material_override = steel_mat
	rivet_tab.position = Vector3(0.006, 0.004, 0.0)
	_tang_root.add_child(rivet_tab)

	tang_grip = Holdable.new()
	tang_grip.within = 0.085
	tang_grip.priority = 2
	tang_grip.measure = func(point: Vector3) -> float:
		return point.distance_to(_tang_root.global_position)
	tang_grip.allowed = func(hand: XRController3D) -> bool:
		# When retracted and not held, grabbing the tool picks up the tape measure itself;
		# once held in one hand (or already locked out), the other hand grabs the end-tang!
		return (carried != null and carried.holder != null and hand != carried.holder) or extended > 0.015
	_tang_root.add_child(tang_grip)
	tang_grip.taken.connect(func(hand: XRController3D):
		_retract_speed = 0.0
		_zip_played = false
		Haptics.clack(hand, 0.30)
		_wake())
	tang_grip.released.connect(func(_hand: XRController3D):
		_retract_speed = 0.0
		_zip_played = false
		_wake())

	# Dynamic cambered yellow steel blade mesh between MOUTH and _tang_root.
	_blade_mesh = MeshInstance3D.new()
	_blade_mesh.name = "tape_blade"
	_blade_mesh.mesh = ArrayMesh.new()
	var sh := Shader.new()
	sh.code = BLADE_SHADER
	_blade_mat = ShaderMaterial.new()
	_blade_mat.shader = sh
	_blade_mesh.material_override = _blade_mat
	_blade_mesh.visible = false
	prop.add_child(_blade_mesh)


func _on_body_taken(hand: XRController3D) -> void:
	var trig_now: bool = bool(app.grabber.pulling_trigger(hand))
	var pull_only: bool = trig_now and hand.get_has_tracking_data() and hand.get_float("grip") < 0.35
	_ignore_initial_trigger = pull_only
	_was_trigger = trig_now
	_wake()


func _wake() -> void:
	set_process(true)


func set_locked(on: bool) -> void:
	if locked == on:
		return
	locked = on
	_lock_mesh.position = LOCK_DOWN if locked else LOCK_UP
	_retract_speed = 0.0
	_zip_played = false
	Sounds.play("knob_click", _lock_mesh.global_position, -4.0, 1.08 if locked else 0.96)
	if carried and carried.holder:
		Haptics.clack(carried.holder, 0.44)
	_wake()


func toggle_lock() -> void:
	set_locked(not locked)


func _check_lock_inputs() -> void:
	if carried and carried.holder:
		var trig: bool = app.grabber.pulling_trigger(carried.holder)
		if not trig:
			_ignore_initial_trigger = false
		elif not _was_trigger and not _ignore_initial_trigger:
			toggle_lock()
		_was_trigger = trig
	# Also allow pressing the physical thumb-lock slider with a fingertip of the other hand!
	var lock_world := _lock_mesh.global_position
	var near_tip := false
	for pair: Array in PushButton.tips():
		var tip: Vector3 = pair[0]
		if tip.distance_to(lock_world) < 0.024:
			near_tip = true
			break
	if near_tip and not _finger_on_lock:
		toggle_lock()
	_finger_on_lock = near_tip


func _update_blade_visual() -> void:
	_tang_root.position = MOUTH + _dir_local * extended
	var up := Vector3.UP
	if absf(_dir_local.dot(up)) > 0.92:
		up = Vector3.BACK
	var width_ax := _dir_local.cross(up).normalized()
	var normal_ax := width_ax.cross(_dir_local).normalized()
	_tang_root.basis = Basis(-_dir_local, normal_ax, width_ax)

	if extended <= 0.003:
		_blade_mesh.visible = false
		return
	_blade_mesh.visible = true
	_blade_mat.set_shader_parameter("extended_m", extended)

	var p_mouth := MOUTH
	var p_tang := _tang_root.position
	# Three across-ribbon strips (-W, 0 cambered up, +W) = 2 curved steel quads (4 triangles)!
	var w := width_ax * BLADE_HALF_W
	var c := normal_ax * BLADE_CAMBER
	var m_l := p_mouth - w
	var m_c := p_mouth + c
	var m_r := p_mouth + w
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
	norms.fill(normal_ax)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var am := _blade_mesh.mesh as ArrayMesh
	am.clear_surfaces()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _process(dt: float) -> void:
	_check_lock_inputs()

	if tang_grip.holder != null:
		var local_pull := prop.global_transform.affine_inverse() * tang_grip.holder.global_position - MOUTH
		var raw_len := local_pull.length()
		if raw_len > 0.008:
			var dir := local_pull / raw_len
			# Clamp to a generous forward cone out of the mouth so the blade never folds backward through the case.
			if dir.dot(OUT_DIR) < 0.35:
				dir = (dir - OUT_DIR * dir.dot(OUT_DIR)).normalized() * 0.936 + OUT_DIR * 0.35
			_dir_local = dir.normalized()
			var forward_len := clampf(local_pull.dot(_dir_local), 0.0, MAX_LENGTH)
			extended = forward_len
		else:
			extended = 0.0
			_dir_local = OUT_DIR
		if absf(extended - _last_tick_at) >= TICK_STEP:
			_last_tick_at = extended
			tick_count += 1
			Sounds.play("tape_tick", prop.global_transform * MOUTH, -8.0, randf_range(0.95, 1.06))
			Haptics.tick(tang_grip.holder, 0.16, 260.0)
			if carried and carried.holder:
				Haptics.tick(carried.holder, 0.12, 220.0)
		_update_blade_visual()
		return

	if not locked and extended > 0.0:
		if not _zip_played and extended > 0.12:
			_zip_played = true
			Sounds.play("tape_zip", prop.global_transform * MOUTH, -5.0, randf_range(0.96, 1.05))
		_retract_speed = minf(_retract_speed + RETRACT_ACCEL * dt, RETRACT_TOP)
		extended = maxf(0.0, extended - _retract_speed * dt)
		_dir_local = _dir_local.lerp(OUT_DIR, clampf(14.0 * dt, 0.0, 1.0)).normalized()

		if absf(extended - _last_tick_at) >= TICK_STEP:
			_last_tick_at = extended
			tick_count += 1
		if carried and carried.holder and extended > 0.0:
			_haptic_clock -= dt
			if _haptic_clock <= 0.0:
				_haptic_clock = 0.028
				var share := clampf(_retract_speed / 3.6, 0.0, 1.0)
				Haptics.rub(carried.holder, lerpf(0.18, 0.58, share), lerpf(135.0, 265.0, share))

		if extended <= 0.0:
			extended = 0.0
			_dir_local = OUT_DIR
			_last_tick_at = 0.0
			if _retract_speed > 0.30:
				chunk_count += 1
				var loud := linear_to_db(clampf(_retract_speed / 2.0, 0.35, 1.0))
				Sounds.play("tape_chunk", prop.global_transform * MOUTH, loud, randf_range(0.97, 1.03))
				if carried and carried.holder:
					Haptics.thud(carried.holder, clampf(0.58 + _retract_speed * 0.12, 0.58, 1.0))
			_retract_speed = 0.0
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
	_retract_speed = 0.0
	_last_tick_at = 0.0
	_zip_played = false
	_dir_local = OUT_DIR
	if _lock_mesh:
		_lock_mesh.position = LOCK_UP
	_update_blade_visual()
	set_process(false)
