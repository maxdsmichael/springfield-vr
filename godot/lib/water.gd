# Running water and liquid streams: falls from where this node is onto the first thing under it—including
# your VR hands!
#
# Put a hand under a running tap, hose or pouring bottle and the stream hits your skin, flares a splash
# crown off your palm, patters softly in your controller's TruTouch haptics, washes soot off a singed hand,
# sheets downhill across your tilted palm/fingers, and cascades off your low fingertips as a diverted stream
# into whatever mug, basin or floor your tilted hand directs it toward.
class_name Water
extends Node3D

const COLOUR := Color("#bfe8fb")   # paler than the kitchen counter, so a pool reads as water
const AMBER := Color("#e6a124")    # golden malt beverage
const FULL := 0.15                 # litres a second at flow 1
const THIN := 0.003                # metres: the stream's radius at a trickle...
const THICK := 0.008               # ...and full on
const FALLS := 4.0                 # metres: as far down as it looks for something to land on
const PUDDLES := "puddles"

const STREAKS := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 water : source_color;
void fragment() {
	float streak = step(0.68, fract(UV.x * 3.0 + sin(UV.y * 12.0 - TIME * 16.0) * 0.1));
	ALBEDO = mix(water, vec3(1.0), streak * 0.58);
}
"""

const SURFACE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 water : source_color = vec3(0.75, 0.91, 0.98);
uniform float ripple = 0.0;
uniform float round_shape = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = mix(max(abs(p.x), abs(p.y)), length(p), round_shape);
	if (round_shape > 0.5 && edge > 1.0) {
		discard;
	}
	float rim = smoothstep(0.84, 0.98, edge);
	float rings = ripple * step(0.72, sin(length(p) * 20.0 - TIME * 11.0)) * (1.0 - smoothstep(0.15, 0.9, edge));
	vec3 foam = mix(water, vec3(1.0), 0.62);
	ALBEDO = mix(water, foam, clamp(rim * 0.75 + rings * 0.45, 0.0, 1.0));
}
"""

const PUDDLE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 water : source_color = vec3(0.75, 0.91, 0.98);
uniform float seed = 1.0;
uniform float wet = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float lobe = 0.84 + 0.10 * sin(a * 3.0 + seed) + 0.06 * cos(a * 5.0 - seed * 1.7) + 0.03 * sin(a * 7.0 + seed * 2.3);
	if (r > lobe) {
		discard;
	}
	float norm_r = r / max(lobe, 0.001);
	float highlight = step(0.86, norm_r) * 0.55;
	float outline = step(0.955, norm_r);
	vec3 body = mix(water, vec3(1.0), highlight);
	vec3 rim_ink = mix(water * 0.62, vec3(0.10, 0.063, 0.063), 0.35 * wet);
	ALBEDO = mix(body, rim_ink, outline * 0.65);
}
"""

static var _surface_shader: Shader
static var _puddle_shader: Shader

var flow := 0.0
var liquid := COLOUR
var past: Array[RID] = []
var from: Vessel
var diverted := false                  # true while a VR hand is intercepting and diverting this stream
var diverted_to := Vector3.ZERO        # world landing point of the hand-diverted run-off stream
var _column: MeshInstance3D
var _sheet_column: MeshInstance3D      # water film sheeting across your tilted palm/fingers
var _runoff_column: MeshInstance3D     # diverted cascade falling off your low fingertips
var _splash: CPUParticles3D
var _runoff_splash: CPUParticles3D
var _sound: AudioStreamPlayer3D
var _streaks: ShaderMaterial
var _drop_paint: StandardMaterial3D
var _patter_cd := 0.0


static func paint(colour := COLOUR) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


static func surface_paint(colour := COLOUR, is_round := true) -> ShaderMaterial:
	if _surface_shader == null:
		_surface_shader = Shader.new()
		_surface_shader.code = SURFACE_SHADER
	var m := ShaderMaterial.new()
	m.shader = _surface_shader
	m.set_shader_parameter("water", colour)
	m.set_shader_parameter("round_shape", 1.0 if is_round else 0.0)
	m.set_shader_parameter("ripple", 0.0)
	return m


static func puddle_paint(colour := COLOUR, puddle_seed := 1.0) -> ShaderMaterial:
	if _puddle_shader == null:
		_puddle_shader = Shader.new()
		_puddle_shader.code = PUDDLE_SHADER
	var m := ShaderMaterial.new()
	m.shader = _puddle_shader
	m.set_shader_parameter("water", colour)
	m.set_shader_parameter("seed", puddle_seed)
	m.set_shader_parameter("wet", 1.0)
	return m


static func splash(world: World3D, scene_root: Node, at: Vector3, litres: float, colour := COLOUR, ignore: Array[RID] = []) -> Puddle:
	if litres <= 0.002 or world == null or scene_root == null:
		return null
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.08, 0), at + Vector3.DOWN * FALLS, Layers.WORLD | Layers.HAND_WORLD, ignore)
	var hit := world.direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y <= 0.65:
		return null
	return place_puddle(scene_root, hit.position, litres, colour, hit.get("collider"))


static func place_puddle(scene_root: Node, at: Vector3, litres: float, colour := COLOUR, collider: Object = null) -> Puddle:
	if litres <= 0.0 or scene_root == null:
		return null
	var tree := scene_root.get_tree()
	if tree:
		for puddle: Puddle in tree.get_nodes_in_group(PUDDLES):
			var away := puddle.global_position - at
			if absf(away.y) < 0.03 and Vector2(away.x, away.z).length() < maxf(0.14, maxf(puddle.scale.x, puddle.scale.z) * 1.15):
				var total := maxf(puddle.water + litres, 0.0001)
				puddle.set_colour(puddle.colour.lerp(colour, clampf(litres / total, 0.0, 1.0)))
				puddle.water += litres
				return puddle
	var made := Puddle.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(2.0, 2.0)
	made.mesh = quad
	var s := randf_range(0.5, 25.0)
	made.material_override = puddle_paint(colour, s)
	made.colour = colour
	made.water = litres
	made.surface_bounds = _collider_top_bounds(collider, at)
	made.scale = Vector3(0.001, 1, 0.001)
	made.add_to_group(PUDDLES)
	scene_root.add_child(made)
	made.global_position = at + Vector3(0, 0.0025, 0)
	made.clamp_and_update(0.0)
	return made


static func _collider_top_bounds(collider: Object, at: Vector3) -> Rect2:
	if not collider is CollisionObject3D:
		return Rect2()
	var co := collider as CollisionObject3D
	if co.collision_layer & Layers.WORLD:
		return Rect2()
	var merged := AABB()
	var any := false
	for child in co.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			var sz: Vector3 = (child.shape as BoxShape3D).size
			var world_box: AABB = (child as CollisionShape3D).global_transform * AABB(-sz * 0.5, sz)
			if world_box.end.y - world_box.position.y > 0.01 and absf(world_box.end.y - at.y) < 0.06:
				merged = world_box if not any else merged.merge(world_box)
				any = true
	if not any or merged.size.x > 6.0 or merged.size.z > 6.0:
		return Rect2()
	return Rect2(Vector2(merged.position.x, merged.position.z), Vector2(merged.size.x, merged.size.z))


func _ready() -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 8
	tube.rings = 0
	_streaks = ShaderMaterial.new()
	_streaks.shader = Shader.new()
	_streaks.shader.code = STREAKS
	_streaks.set_shader_parameter("water", liquid)

	_column = MeshInstance3D.new()
	_column.mesh = tube
	_column.material_override = _streaks

	_sheet_column = MeshInstance3D.new()
	_sheet_column.mesh = tube
	_sheet_column.material_override = _streaks

	_runoff_column = MeshInstance3D.new()
	_runoff_column.mesh = tube
	_runoff_column.material_override = _streaks

	var drop := SphereMesh.new()
	drop.radius = 0.004
	drop.height = 0.008
	drop.radial_segments = 6
	drop.rings = 3
	_drop_paint = paint(liquid)
	drop.material = _drop_paint

	_splash = _make_particles(drop, 12)
	_runoff_splash = _make_particles(drop, 8)

	_sound = AudioStreamPlayer3D.new()
	_sound.stream = Sounds.stream("water_run")
	if _sound.stream is AudioStreamWAV:
		_sound.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_sound.stream.loop_end = int(_sound.stream.get_length() * _sound.stream.mix_rate)
	elif _sound.stream is AudioStreamOggVorbis:
		_sound.stream.loop = true
	_sound.unit_size = 1.5
	for made: Node3D in [_column, _sheet_column, _runoff_column, _splash, _runoff_splash, _sound]:
		made.top_level = true
		add_child(made)
	_column.visible = false
	_sheet_column.visible = false
	_runoff_column.visible = false
	_splash.emitting = false
	_runoff_splash.emitting = false


func _make_particles(drop: SphereMesh, count: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = drop
	p.amount = count
	p.lifetime = 0.3
	p.direction = Vector3.UP
	p.spread = 65.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 0.85
	p.gravity = Vector3(0, -6, 0)
	return p


func set_liquid(colour: Color) -> void:
	liquid = colour
	if _streaks:
		_streaks.set_shader_parameter("water", liquid)
	if _drop_paint:
		_drop_paint.albedo_color = liquid


func _place_segment(mi: MeshInstance3D, a: Vector3, b: Vector3, radius: float) -> void:
	var seg := b - a
	var len_m := seg.length()
	if len_m < 0.002:
		mi.visible = false
		return
	mi.visible = true
	var dir := seg / len_m
	var basis := Basis(Quaternion(Vector3.UP, dir)).scaled_local(Vector3(radius, len_m, radius))
	mi.global_transform = Transform3D(basis, (a + b) * 0.5)


# Checks whether either VR hand intercepts the vertical stream between `top` and `floor_y`.
# Returns Dictionary {hand, seen, hit_pt, spill_from, spill_xz, splash_dir} or empty {}.
func _check_hand_interception(top: Vector3, floor_y: float) -> Dictionary:
	var player_node := get_tree().root.find_child("XROrigin3D", true, false)
	if player_node == null:
		var origins := get_tree().root.find_children("*", "XROrigin3D", true, false)
		player_node = origins[0] if not origins.is_empty() else null
	if player_node == null or not ("hands" in player_node):
		return {}
	var best_y := -INF
	var best := {}
	for c: XRController3D in player_node.hands:
		var seen := Hands.collision_hand(c)
		var frame: Node3D = seen if seen != null else c
		var candidates := [
			[frame.to_global(Hands.PALM), 0.062],
			[frame.to_global(Hands.KNUCKLES), 0.058],
			[Hands.seen_bone(c, "Middle_Intermediate"), 0.050],
			[Hands.seen_bone(c, "Index_Tip"), 0.044],
			[frame.global_position, 0.060],
		]
		for pair: Array in candidates:
			var pt: Vector3 = pair[0]
			var rad: float = float(pair[1])
			if pt.y > top.y - 0.008 or pt.y < floor_y + 0.015:
				continue
			if Vector2(pt.x - top.x, pt.z - top.z).length() <= rad and pt.y > best_y:
				best_y = pt.y
				# Upward-facing normal of the hand's flat palm/back plane:
				var hand_n := frame.global_basis.y.normalized()
				if hand_n.y < 0.0:
					hand_n = -hand_n
				var downhill := Vector3.DOWN - hand_n * Vector3.DOWN.dot(hand_n)
				var horiz := Vector3(downhill.x, 0.0, downhill.z)
				var tilt := clampf(horiz.length(), 0.0, 1.0)
				if horiz.length_squared() < 0.012:
					# Nearly level palm: water sheets forward off the fingertips (-Z of hand).
					var fwd := -frame.global_basis.z
					horiz = Vector3(fwd.x, 0.0, fwd.z)
					if horiz.length_squared() < 0.001:
						horiz = Vector3.RIGHT
					tilt = 0.25
				var out_dir := horiz.normalized()
				var hit_pt := Vector3(top.x, pt.y + 0.012, top.z)
				var spill_from := hit_pt + out_dir * (0.052 + 0.025 * tilt) - Vector3(0, 0.018 + 0.024 * tilt, 0)
				var throw_out := 0.035 + 0.115 * tilt
				var spill_xz := spill_from + out_dir * throw_out
				best = {
					"hand": c,
					"player": player_node,
					"hit_pt": hit_pt,
					"spill_from": spill_from,
					"spill_xz": spill_xz,
					"splash_dir": (hand_n * 0.75 + out_dir * 0.65).normalized(),
				}
	return best


func _deliver_water(drop_from: Vector3, dt: float, share := 1.0) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(drop_from, drop_from + Vector3.DOWN * FALLS, Layers.WORLD | Layers.HAND_WORLD | Layers.ITEMS, past)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var end: Vector3 = hit.position if hit else drop_from + Vector3.DOWN * FALLS
	var into: Vessel = null
	var mouth := -INF
	for vessel: Vessel in get_tree().get_nodes_in_group(Vessel.GROUP):
		var at := vessel.catches(drop_from) if vessel != from else -INF
		if at > -INF and (into == null or vessel.mouth.x * vessel.mouth.y < into.mouth.x * into.mouth.y):
			mouth = at
			into = vessel
	if into and mouth > end.y - 0.02:
		into.add(flow * FULL * share * dt, liquid)
		into.stir_ripples()
		end.y = into.surface().y
	elif hit and hit.normal.y > 0.7:
		place_puddle(get_tree().current_scene, end, flow * FULL * share * dt, liquid, hit.get("collider"))
	return end


func _physics_process(dt: float) -> void:
	var on := flow > 0.0 and is_visible_in_tree()
	if not on:
		diverted = false
		_column.visible = false
		_sheet_column.visible = false
		_runoff_column.visible = false
		_splash.emitting = false
		_runoff_splash.emitting = false
		if _sound.playing:
			_sound.playing = false
		return

	if not _sound.playing and _sound.stream:
		_sound.playing = true
	if _streaks:
		_streaks.set_shader_parameter("water", liquid)
	if _drop_paint:
		_drop_paint.albedo_color = liquid

	var top := global_position
	var thick := lerpf(THIN, THICK, minf(flow, 1.0))

	# First check raw landing height beneath the spout so we only intercept hands ABOVE the sink/floor.
	var probe_ray := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * FALLS, Layers.WORLD | Layers.HAND_WORLD | Layers.ITEMS, past)
	var probe_hit := get_world_3d().direct_space_state.intersect_ray(probe_ray)
	var raw_floor_y: float = probe_hit.position.y if probe_hit else (top.y - FALLS)

	var hand_hit := _check_hand_interception(top, raw_floor_y)
	if not hand_hit.is_empty():
		diverted = true
		var hand: XRController3D = hand_hit.hand
		var hit_pt: Vector3 = hand_hit.hit_pt
		var spill_from: Vector3 = hand_hit.spill_from
		var spill_xz: Vector3 = hand_hit.spill_xz

		# Wash soot off a stove-singed hand and wet any held soap bar!
		if hand_hit.player.has_method("wash_hand"):
			hand_hit.player.wash_hand(hand, dt * 2.4)
		hand.set_meta("wet_until_ms", Time.get_ticks_msec() + 3500)

		# Cool bubbling droplet-patter haptics on the hand under the stream:
		_patter_cd -= dt
		if _patter_cd <= 0.0:
			_patter_cd = randf_range(0.044, 0.068)
			Haptics.pulse(hand, lerpf(0.12, 0.30, minf(flow, 1.0)) * randf_range(0.8, 1.15), 0.024, randf_range(135.0, 178.0))

		# 1. Main stream stops cleanly on the top of your hand:
		_place_segment(_column, top, hit_pt, thick)
		_splash.direction = hand_hit.splash_dir
		_splash.spread = 78.0
		_splash.global_position = hit_pt
		_splash.emitting = true

		# 2. Glistening sheet across your tilted palm/fingers + diverted cascade off your fingertips:
		_place_segment(_sheet_column, hit_pt, spill_from, thick * 1.15)
		var drop_origin := Vector3(spill_xz.x, spill_from.y, spill_xz.z)
		var land_end := _deliver_water(drop_origin, dt, 0.92)
		diverted_to = land_end
		_place_segment(_runoff_column, spill_from, land_end, thick * 0.86)
		_runoff_splash.global_position = land_end
		_runoff_splash.emitting = true

		_sound.global_position = hit_pt
		_sound.volume_db = linear_to_db(lerpf(0.38, 1.0, minf(flow, 1.0)))
		return

	diverted = false
	_sheet_column.visible = false
	_runoff_column.visible = false
	_runoff_splash.emitting = false
	_splash.direction = Vector3.UP
	_splash.spread = 65.0

	var end := _deliver_water(top, dt, 1.0)
	diverted_to = end
	_place_segment(_column, top, end, thick)
	_splash.global_position = end
	_splash.emitting = true
	_sound.global_position = end
	_sound.volume_db = linear_to_db(lerpf(0.3, 1.0, minf(flow, 1.0)))


class Puddle extends MeshInstance3D:
	var water := 0.0
	var colour := Water.COLOUR
	var surface_bounds := Rect2()
	var _wipe_tick := 0

	func set_colour(c: Color) -> void:
		colour = c
		if material_override is ShaderMaterial:
			(material_override as ShaderMaterial).set_shader_parameter("water", colour)

	func _physics_process(dt: float) -> void:
		var dry_rate := 0.018 + water * 0.18
		_wipe_tick = (_wipe_tick + 1) % 3
		if _wipe_tick == 0 and _wiped_nearby():
			dry_rate = 0.85 + water * 3.6
		water -= dry_rate * dt
		if water <= 0.0005:
			queue_free()
			return
		clamp_and_update(dt)

	func clamp_and_update(_dt: float) -> void:
		var across := minf(sqrt(maxf(water, 0.0) / 1.4), 0.52)
		var rx := across
		var rz := across
		if surface_bounds.size.x > 0.02 and surface_bounds.size.y > 0.02:
			var margin := 0.012
			var bx0 := surface_bounds.position.x + margin
			var bx1 := surface_bounds.end.x - margin
			var bz0 := surface_bounds.position.y + margin
			var bz1 := surface_bounds.end.y - margin
			var pos := global_position
			pos.x = clampf(pos.x, bx0, bx1)
			pos.z = clampf(pos.z, bz0, bz1)
			var max_rx := maxf(minf(pos.x - bx0, bx1 - pos.x), 0.015)
			var max_rz := maxf(minf(pos.z - bz0, bz1 - pos.z), 0.015)
			if across > minf(max_rx, max_rz) + 0.02 and water > 0.04 and is_inside_tree():
				var spill := (water - 0.04) * 0.25
				water -= spill
				var drop_at := pos
				if max_rx <= max_rz:
					drop_at.x = (surface_bounds.position.x - 0.04) if (pos.x - bx0 < bx1 - pos.x) else (surface_bounds.end.x + 0.04)
				else:
					drop_at.z = (surface_bounds.position.y - 0.04) if (pos.z - bz0 < bz1 - pos.z) else (surface_bounds.end.y + 0.04)
				Water.splash(get_world_3d(), get_tree().current_scene, Vector3(drop_at.x, pos.y - 0.05, drop_at.z), spill, colour)
			rx = minf(across, max_rx)
			rz = minf(across, max_rz)
			global_position = pos
		scale = Vector3(maxf(rx, 0.005), 1.0, maxf(rz, 0.005))
		if material_override is ShaderMaterial:
			(material_override as ShaderMaterial).set_shader_parameter("wet", clampf(water / 0.04, 0.25, 1.0))

	func _wiped_nearby() -> bool:
		if not is_inside_tree():
			return false
		var reach := maxf(scale.x, scale.z) + 0.14
		for h in get_tree().get_nodes_in_group(Holdable.GROUP):
			if h is Cloth and (h as Cloth).rag and (h as Cloth).loose:
				if (h as Cloth).where().distance_to(global_position) < reach:
					return true
			elif h is Carried:
				var nm := String(h.part.name).to_lower()
				if "mop" in nm or "towel" in nm or "tissue" in nm or "paper" in nm:
					if (h as Carried).where().distance_to(global_position) < reach + 0.16:
						return true
		return false
