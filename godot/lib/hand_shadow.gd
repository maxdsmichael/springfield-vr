# Soft cel-tinted VR hand proximity contact shadow projected onto nearby solid surfaces (doors, walls,
# window glass, counters) within 0..20 cm of the player's hands.
#
# As a hand reaches out to knock on a door or touch glass, the contact shadow converges onto the surface
# directly under the knuckles/palm, shrinking tighter and darkening smoothly as gap -> 0 cm so binocular
# depth to flat cartoon surfaces reads to the millimetre.
class_name HandShadow
extends MeshInstance3D

const MAX_DIST := 0.22          # metres: hidden completely beyond this gap
const SURFACE_OFFSET := 0.0025  # metres: stands 2.5 mm proud of the hit surface to prevent Z-fighting
const MIN_SIZE := 0.125         # metres: tight contact shadow framing the knuckles at contact
const MAX_SIZE := 0.245         # metres: soft ambient halo at 22 cm (wide enough to peek around the hand along your sightline)

const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform float proximity = 0.0;   // 0 at MAX_DIST, 1 at contact

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float r = length(p);
	float soft_edge = mix(0.20, 0.50, proximity);
	float halo = 1.0 - smoothstep(soft_edge, 1.0, r);
	float core = (1.0 - smoothstep(0.0, 0.52, r)) * proximity;
	float a = clamp((halo * 0.65 + core * 0.60) * mix(0.18, 0.56, proximity) * smoothstep(0.0, 0.12, proximity), 0.0, 0.56);
	ALBEDO = vec3(0.075, 0.042, 0.060);
	ALPHA = a;
}
"""

static var _shared_shader: Shader

var distance := INF
var proximity := 0.0
var hit_normal := Vector3.UP
var _mat: ShaderMaterial
var _quad: QuadMesh
var _cached_seen: Node3D
var _self_rids: Array[RID] = []


func _init() -> void:
	name = "HandShadow"
	set_meta("no_ink", true)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad = QuadMesh.new()
	_quad.size = Vector2(MAX_SIZE, MAX_SIZE)
	mesh = _quad
	if _shared_shader == null:
		_shared_shader = Shader.new()
		_shared_shader.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = _shared_shader
	_mat.render_priority = 2
	material_override = _mat
	visible = false


func update_for_hand(space: PhysicsDirectSpaceState3D, controller: XRController3D, seen: Node3D,
		held_body: CollisionObject3D = null) -> void:
	if space == null or seen == null or not is_instance_valid(seen):
		clear()
		return
	var tracked := controller != null and controller.get_has_tracking_data()
	var xf := seen.global_transform if tracked else (controller.global_transform if controller != null else seen.global_transform)
	var origin := xf * Hands.KNUCKLES
	var b := xf.basis
	var dirs: Array[Vector3] = [
		-b.z,
		(-b.z - b.y * 0.55).normalized(),
		(-b.z + b.y * 0.55).normalized(),
		-b.x,
		b.x,
		Vector3.DOWN,
	]
	if controller != null:
		var push := controller.global_position - seen.global_position
		if push.length_squared() > 0.000016:
			dirs.push_front(push.normalized())

	if _cached_seen != seen:
		_cached_seen = seen
		_self_rids.clear()
		if seen is CollisionObject3D:
			_self_rids.append((seen as CollisionObject3D).get_rid())
		for child_co: CollisionObject3D in seen.find_children("*", "CollisionObject3D", true, false):
			_self_rids.append(child_co.get_rid())
		var p := get_parent()
		if p != null:
			for body_co: CollisionObject3D in p.find_children("*", "CollisionObject3D", false, false):
				_self_rids.append(body_co.get_rid())
	var exclude: Array[RID] = _self_rids.duplicate()
	if held_body != null and is_instance_valid(held_body):
		exclude.append(held_body.get_rid())

	var mask := Layers.HAND_WORLD | Layers.HINGED | Layers.DOORS | Layers.WORLD | Layers.MOVING
	var best_d := MAX_DIST + 0.01
	var best_pos := Vector3.ZERO
	var best_n := Vector3.UP
	var found := false
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = mask
	query.exclude = exclude

	for d_vec: Vector3 in dirs:
		var dir := d_vec.normalized()
		if dir.length_squared() < 0.5:
			continue
		query.from = origin - dir * 0.025
		query.to = origin + dir * MAX_DIST
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var hn: Vector3 = hit.normal
		if hn.length_squared() < 0.25:
			continue
		hn = hn.normalized()
		if hn.dot(dir) > 0.0:
			hn = -hn
		var hp: Vector3 = hit.position
		var forwardness := maxf(0.0, dir.dot(-b.z))
		var skin_reach := lerpf(0.036, 0.068, forwardness)
		var press_in := maxf(0.0, (seen.global_position - controller.global_position).dot(hn)) if (tracked and controller != null) else 0.0
		var gap := maxf(0.0, (origin - hp).dot(hn) - skin_reach - press_in)
		if gap < best_d and gap <= MAX_DIST:
			best_d = gap
			best_pos = hp
			best_n = hn
			found = true

	if not found:
		clear()
		return

	distance = best_d
	hit_normal = best_n
	proximity = clampf(1.0 - best_d / MAX_DIST, 0.0, 1.0)
	var s := lerpf(MAX_SIZE, MIN_SIZE, proximity)
	_quad.size = Vector2(s, s)
	_mat.set_shader_parameter("proximity", proximity)

	var up_ref := Vector3.RIGHT if absf(best_n.dot(Vector3.UP)) > 0.94 else Vector3.UP
	var drop := Vector3.ZERO if absf(best_n.dot(Vector3.UP)) > 0.85 else Vector3(0.0, -0.016 * (1.0 - proximity * 0.5), 0.0)
	global_transform = Transform3D(Basis.looking_at(-best_n, up_ref), best_pos + drop + best_n * SURFACE_OFFSET)
	visible = true


func clear() -> void:
	visible = false
	distance = INF
	proximity = 0.0
