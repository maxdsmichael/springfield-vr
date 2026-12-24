# Behaviour "bat": Bart's wooden baseball bat.
#
# Swung one-handed or two-handed into a ball, bottle or loose prop, the barrel transfers crisp batting
# momentum with a wooden home-run CRACK and resonant handle shock in your hands. Sleeps when resting.
extends Node3D

const MIN_SWING_SPEED := 1.25
const MAX_BAT_LAUNCH := 18.0
const COOLDOWN := 0.12

var app: Node
var prop: Node3D
var carried: Carried
var hits := 0

var _tip_local := Vector3(-0.06, 0.56, 0.04)
var _mid_local := Vector3(-0.06, 0.34, 0.04)
var _last_tip := Vector3.ZERO
var _last_mid := Vector3.ZERO
var _tip_vel := Vector3.ZERO
var _last_hit := -1000   # physics step
var _sweep_query: PhysicsShapeQueryParameters3D
var _sweep_sphere: SphereShape3D


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop
	carried = prop.get_meta("carried", null)
	if carried == null:
		set_physics_process(false)
		return
	var box := carried.box
	_tip_local = Vector3(box.get_center().x, box.end.y - 0.03, box.get_center().z)
	_mid_local = Vector3(box.get_center().x, lerpf(box.position.y, box.end.y, 0.62), box.get_center().z)
	_sweep_sphere = SphereShape3D.new()
	_sweep_sphere.radius = 0.065
	_sweep_query = PhysicsShapeQueryParameters3D.new()
	_sweep_query.shape = _sweep_sphere
	_sweep_query.collision_mask = Layers.ITEMS
	_sweep_query.exclude = [carried.body.get_rid()]
	carried.taken.connect(func(_c: XRController3D):
		_last_tip = carried.body.to_global(_tip_local)
		_last_mid = carried.body.to_global(_mid_local)
		_tip_vel = Vector3.ZERO
		set_physics_process(true))
	carried.released.connect(func(_c: XRController3D):
		_tip_vel = Vector3.ZERO
		set_physics_process(false))
	carried.body.body_entered.connect(_on_body_entered)
	set_physics_process(false)


func _physics_process(dt: float) -> void:
	if carried == null or carried.holder == null:
		set_physics_process(false)
		return
	var tip_now := carried.body.to_global(_tip_local)
	var mid_now := carried.body.to_global(_mid_local)
	if dt > 0.0001:
		_tip_vel = _tip_vel.lerp((tip_now - _last_tip) / dt, 0.65)
	if _tip_vel.length() >= MIN_SWING_SPEED:
		var space := get_world_3d().direct_space_state
		for probe_pt: Vector3 in [tip_now, (_last_tip + tip_now) * 0.5, mid_now, (_last_mid + mid_now) * 0.5]:
			_sweep_query.transform = Transform3D(Basis.IDENTITY, probe_pt)
			for hit_info: Dictionary in space.intersect_shape(_sweep_query, 4):
				var col: Object = hit_info.get("collider", null)
				if col is Node:
					_on_body_entered(col as Node)
	_last_tip = tip_now
	_last_mid = mid_now


func _apply_launch(tc: Carried, launch: Vector3) -> void:
	if tc == null or not is_instance_valid(tc.body) or tc.broken:
		return
	tc.body.freeze = false
	tc.body.sleeping = false
	tc.body.linear_velocity = launch


func _on_body_entered(other: Node) -> void:
	if carried == null or carried.holder == null:
		return
	if not other is RigidBody3D:
		return
	var target: Variant = other.get_meta("holdable", null)
	if not target is Carried or (target as Carried).holder != null:
		return
	var speed := maxf(_tip_vel.length(), carried.moving().length())
	if speed < MIN_SWING_SPEED:
		return
	var now := Engine.get_physics_frames()
	if now - _last_hit < COOLDOWN * Engine.physics_ticks_per_second:
		return
	_last_hit = now

	var tc := target as Carried
	var swing_dir := _tip_vel.normalized() if _tip_vel.length() > 0.25 else (tc.body.global_position - carried.body.global_position).normalized()
	var launch := (swing_dir * minf(speed * 1.55 + 2.2, MAX_BAT_LAUNCH)) + Vector3(0.0, minf(speed * 0.30, 2.4), 0.0)
	var hit_pt := tc.body.global_transform * tc.box.get_center()
	carried.sound_impact(tc.body, hit_pt, speed)
	Holdable.strike(tc.body, carried.body, hit_pt, speed * 1.4)
	_apply_launch.call_deferred(tc, launch)
	hits += 1
	Haptics.hard_stop(carried.holder, clampf(speed / 6.0, 0.55, 1.0))
	if carried.second_holder:
		Haptics.hard_stop(carried.second_holder, clampf(speed / 6.0, 0.55, 1.0))
