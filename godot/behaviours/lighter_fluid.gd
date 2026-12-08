# Behaviour "lighter_fluid": squeezable charcoal lighter fluid bottle (Treehouse of Horror I, S02E03!).
#
# - Operable one-handed while held: squeeze the analog index trigger OR press the top thumb button (A/X/B)
#   to squash the yellow plastic bottle, play `fluid_squirt` + resonant 142 Hz TruTouch jet haptics, and
#   shoot an arcing parabolic stream of clear lighter-fluid droplets out of the tapered white spout.
# - Droplets landing in or over the hollow kettle `barbecue` bowl (or living-room `fireplace`) soak the
#   coals (`add_lighter_fluid(litres)`): a light squirt lights a normal barbecue fire, while soaking the
#   coals (`>= 0.18 L`) primes Homer's iconic towering mushroom-cloud fireball!
# - Squirting directly onto an ALREADY lit fire flares an immediate orange whoosh puff!
# - Holds 0.50 L per bottle (two bottles on the garage shelf = 1.00 L total; `Tidy` refills).
extends Node3D

const CAPACITY := 0.50          # litres in a full bottle
const FLOW_RATE := 0.20         # litres per second at full squeeze
const JET_SPEED_MIN := 1.85     # m/s
const JET_SPEED_MAX := 4.10     # m/s

var app: Node
var prop: MeshInstance3D
var carried: Carried
var fluid_left := CAPACITY

var _spout_local := Vector3(0.0, 0.218, 0.0)
var _rest_scale := Vector3.ONE
var _drop_cd := 0.0
var _haptic_cd := 0.0
var _sound_cd := 0.0
var _droplets: Array[Dictionary] = []   # {mesh, pos, vel, litres, age}
var _drop_mesh: SphereMesh
var _drop_mat: StandardMaterial3D


func setup(p: Node3D, main: Node) -> void:
	app = main
	prop = p as MeshInstance3D
	if prop != null:
		_rest_scale = prop.scale
		if prop.mesh != null:
			var box := prop.mesh.get_aabb()
			_spout_local = Vector3(box.get_center().x, box.end.y + 0.005, box.get_center().z)

	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried and (h as Carried).looks == prop:
			carried = h as Carried
			break

	_drop_mesh = SphereMesh.new()
	_drop_mesh.radius = 0.0075
	_drop_mesh.height = 0.022
	_drop_mesh.radial_segments = 6
	_drop_mesh.rings = 4
	_drop_mat = StandardMaterial3D.new()
	_drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_drop_mat.albedo_color = Color(0.92, 0.96, 1.0)

	if carried != null:
		carried.taken.connect(func(_h): set_physics_process(true))
		carried.released.connect(_on_released)

	set_physics_process(false)


func _on_released(_hand: XRController3D) -> void:
	if prop != null:
		prop.scale = _rest_scale
	if _droplets.is_empty():
		set_physics_process(false)


func spout_world() -> Vector3:
	return prop.to_global(_spout_local) if prop != null else global_position


func spout_dir() -> Vector3:
	return prop.global_basis.y.normalized() if prop != null else Vector3.UP


# Deterministic helper for tests or direct pours, plus used when droplets strike a target.
func squirt(litres: float, explicit_target: Node = null) -> float:
	var used := clampf(litres, 0.0, fluid_left)
	if used <= 0.0:
		return 0.0
	fluid_left -= used
	var target := explicit_target if explicit_target != null else _nearest_fire_target(spout_world() + spout_dir() * 0.42, 0.72)
	if target != null and target.has_method("add_lighter_fluid"):
		target.add_lighter_fluid(used)
	return used


func _nearest_fire_target(at: Vector3, radius := 0.52) -> Node:
	if app == null or not ("house" in app) or app.house == null:
		return null
	var best: Node = null
	var best_d := radius
	for b: Node in app.house.behaviours:
		if not b.has_method("add_lighter_fluid"):
			continue
		var pt: Vector3 = b.coals_world() if b.has_method("coals_world") else (b as Node3D).global_position
		var d := Vector2(at.x - pt.x, at.z - pt.z).length()
		var dy := absf(at.y - pt.y)
		if d < best_d and dy < 0.65:
			best_d = d
			best = b
	return best


func _physics_process(dt: float) -> void:
	var hand: XRController3D = carried.holder if carried != null else null
	var squeeze := 0.0
	if hand != null and app != null and "grabber" in app:
		squeeze = Hands.trigger_amount(hand)
		if app.grabber.pulling_trigger(hand):
			squeeze = maxf(squeeze, 0.85)
		if app.grabber.pressing_thumb(hand):
			squeeze = 1.0
		# Tipping the bottle upside down also lets a slow glug drip out even at light squeeze!
		var tip_down := clampf(-spout_dir().y, 0.0, 1.0)
		if tip_down > 0.35 and squeeze < 0.25:
			squeeze = maxf(squeeze, tip_down * 0.32)

	if prop != null:
		# Elastic plastic bottle squeeze deformation along flat faces:
		var dent := 1.0 - 0.16 * squeeze
		var bulge := 1.0 + 0.07 * squeeze
		prop.scale = Vector3(_rest_scale.x * bulge, _rest_scale.y, _rest_scale.z * dent)

	if squeeze > 0.10 and fluid_left > 0.0005:
		var pour := minf(FLOW_RATE * squeeze * dt, fluid_left)
		fluid_left -= pour
		_sound_cd -= dt
		if _sound_cd <= 0.0:
			_sound_cd = 0.24
			Sounds.play("fluid_squirt", spout_world(), -6.0, lerpf(0.92, 1.18, squeeze))
		if hand != null:
			_haptic_cd -= dt
			if _haptic_cd <= 0.0:
				_haptic_cd = 0.036
				Haptics.pulse(hand, 0.22 + 0.28 * squeeze, 0.032, 142.0)

		_drop_cd -= dt
		if _drop_cd <= 0.0:
			_drop_cd = 0.028
			_spawn_droplet(squeeze, FLOW_RATE * squeeze * 0.028)

	_step_droplets(dt)

	if hand == null and _droplets.is_empty():
		set_physics_process(false)


func _spawn_droplet(squeeze: float, litres: float) -> void:
	var dir := spout_dir()
	var speed := lerpf(JET_SPEED_MIN, JET_SPEED_MAX, squeeze)
	var jitter := Vector3(randf_range(-0.08, 0.08), randf_range(-0.05, 0.05), randf_range(-0.08, 0.08))
	var mi := MeshInstance3D.new()
	mi.mesh = _drop_mesh
	mi.material_override = _drop_mat
	add_child(mi)
	var start := spout_world() + dir * 0.012
	mi.global_position = start
	_droplets.append({
		"mesh": mi,
		"pos": start,
		"vel": dir * speed + jitter,
		"litres": litres,
		"age": 0.0,
	})


func _step_droplets(dt: float) -> void:
	var i := _droplets.size() - 1
	while i >= 0:
		var d := _droplets[i]
		d.age = float(d.age) + dt
		var vel: Vector3 = d.vel + Vector3(0.0, -9.8, 0.0) * dt
		var next_pos: Vector3 = d.pos + vel * dt
		d.vel = vel
		d.pos = next_pos
		var mi: MeshInstance3D = d.mesh
		if is_instance_valid(mi):
			mi.global_position = next_pos
			if vel.length() > 0.2:
				var up := vel.normalized()
				var side := up.cross(Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD).normalized()
				mi.global_basis = Basis(side, up * 1.4, side.cross(up).normalized())

		var hit_target := _nearest_fire_target(next_pos, 0.46)
		var hit_flame := Fire.any_flame_near(get_tree(), next_pos, 0.14)
		if hit_target != null:
			hit_target.add_lighter_fluid(float(d.litres))
			_retire_droplet(i)
		elif hit_flame:
			Fire.spawn_puff(self, next_pos, Color(1.0, 0.56, 0.12), 0.075, 0.65, 0.42, true)
			_retire_droplet(i)
		elif next_pos.y <= 0.02 or float(d.age) > 1.35:
			_retire_droplet(i)
		i -= 1


func _retire_droplet(idx: int) -> void:
	var mi: MeshInstance3D = _droplets[idx].mesh
	if is_instance_valid(mi):
		mi.queue_free()
	_droplets.remove_at(idx)


func tidy() -> void:
	fluid_left = CAPACITY
	if prop != null:
		prop.scale = _rest_scale
	for d in _droplets:
		if is_instance_valid(d.mesh):
			(d.mesh as Node).queue_free()
	_droplets.clear()
	set_physics_process(false)
