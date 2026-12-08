# Running water and liquid streams: falls straight down from where this node is onto the first thing
# under it. A Vessel under it (lib/vessel.gd: a cup, a sink's basin) fills and takes on the stream's
# colour. Anything else gets an organic cel-shaded puddle clamped to the surface it landed on (dripping
# off counter edges onto the floor below if overfilled), which dries by itself or faster when wiped with
# a rag or mop.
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
void fragment() {   // pale cel streaks that run down it, so it is seen to flow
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
var liquid := COLOUR        # the colour of what pours out (tap water, amber malt, etc.)
var past: Array[RID] = []   # bodies it falls straight past: the cup or bottle it pours out of
var from: Vessel            # the vessel it pours out of, which it does not fall back into
var _column: MeshInstance3D
var _splash: CPUParticles3D
var _sound: AudioStreamPlayer3D
var _streaks: ShaderMaterial
var _drop_paint: StandardMaterial3D


# Flat, matt and opaque, like the rest of the house.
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


# Bursts a puddle of `litres` onto whatever horizontal surface lies under `at` (used when a full or
# half-full bottle shatters; 0 litres leaves nothing).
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


# Horizontal bounds of an elevated table or counter top, so a puddle on a counter clamps to its edges and
# drips onto the floor rather than hanging out in mid-air. Floors get an open Rect2 (size = 0).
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
	_column = MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 8
	tube.rings = 0
	_column.mesh = tube
	_streaks = ShaderMaterial.new()
	_streaks.shader = Shader.new()
	_streaks.shader.code = STREAKS
	_streaks.set_shader_parameter("water", liquid)
	_column.material_override = _streaks
	_splash = CPUParticles3D.new()
	var drop := SphereMesh.new()
	drop.radius = 0.004
	drop.height = 0.008
	drop.radial_segments = 6
	drop.rings = 3
	_drop_paint = paint(liquid)
	drop.material = _drop_paint
	_splash.mesh = drop
	_splash.amount = 10
	_splash.lifetime = 0.3
	_splash.direction = Vector3.UP
	_splash.spread = 65.0
	_splash.initial_velocity_min = 0.4
	_splash.initial_velocity_max = 0.8
	_splash.gravity = Vector3(0, -6, 0)
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = Sounds.stream("water_run")
	if _sound.stream is AudioStreamWAV:   # it runs for as long as the water does
		_sound.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_sound.stream.loop_end = int(_sound.stream.get_length() * _sound.stream.mix_rate)
	elif _sound.stream is AudioStreamOggVorbis:
		_sound.stream.loop = true
	_sound.unit_size = 1.5
	for made: Node3D in [_column, _splash, _sound]:
		made.top_level = true   # placed in the world, whichever way the spout or cup is turned
		add_child(made)
	_column.visible = false
	_splash.emitting = false


func set_liquid(colour: Color) -> void:
	liquid = colour
	if _streaks:
		_streaks.set_shader_parameter("water", liquid)
	if _drop_paint:
		_drop_paint.albedo_color = liquid


func _physics_process(dt: float) -> void:
	var on := flow > 0.0 and is_visible_in_tree()
	_column.visible = on
	_splash.emitting = on
	if on != _sound.playing and _sound.stream:
		_sound.playing = on
	if not on:
		return
	if _streaks:
		_streaks.set_shader_parameter("water", liquid)
	if _drop_paint:
		_drop_paint.albedo_color = liquid
	var top := global_position
	var ray := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * FALLS, Layers.WORLD | Layers.HAND_WORLD | Layers.ITEMS, past)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var end: Vector3 = hit.position if hit else top + Vector3.DOWN * FALLS
	var into: Vessel = null   # of the vessels under it, the smallest: a cup standing in a basin, not the basin
	var mouth := -INF
	for vessel: Vessel in get_tree().get_nodes_in_group(Vessel.GROUP):
		var at := vessel.catches(top) if vessel != from else -INF
		if at > -INF and (into == null or vessel.mouth.x * vessel.mouth.y < into.mouth.x * into.mouth.y):
			mouth = at
			into = vessel
	if into and mouth > end.y - 0.02:   # and nothing is in the way above it
		into.add(flow * FULL * dt, liquid)
		into.stir_ripples()
		end.y = into.surface().y
	elif hit and hit.normal.y > 0.7:
		place_puddle(get_tree().current_scene, end, flow * FULL * dt, liquid, hit.get("collider"))
	var thick := lerpf(THIN, THICK, minf(flow, 1.0))
	_column.global_transform = Transform3D(Basis.from_scale(Vector3(thick, maxf(top.y - end.y, 0.001), thick)), (top + end) / 2.0)
	_splash.global_position = end
	_sound.global_position = end
	_sound.volume_db = linear_to_db(lerpf(0.3, 1.0, minf(flow, 1.0)))


class Puddle extends MeshInstance3D:
	var water := 0.0                 # litres
	var colour := Water.COLOUR
	var surface_bounds := Rect2()    # non-empty on an elevated counter/table: keeps the puddle on the top and drips excess off
	var _wipe_tick := 0

	func set_colour(c: Color) -> void:
		colour = c
		if material_override is ShaderMaterial:
			(material_override as ShaderMaterial).set_shader_parameter("water", colour)

	func _process(dt: float) -> void:
		var dry_rate := 0.018 + water * 0.18   # lingers long enough to see, pool, and wipe up
		_wipe_tick = (_wipe_tick + 1) % 6
		if _wipe_tick == 0 and _wiped_nearby():
			dry_rate = 0.45 + water * 2.5
		water -= dry_rate * dt
		if water <= 0.0005:
			queue_free()
			return
		clamp_and_update(dt)

	func clamp_and_update(_dt: float) -> void:
		var across := minf(sqrt(maxf(water, 0.0) / 1.4), 0.52)   # spreads naturally across floor or counter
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
				# Reached the lip of the counter: spill the excess over the nearest edge onto the floor below.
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
			elif h is Carried and "mop" in String(h.part.name).to_lower():
				if (h as Carried).where().distance_to(global_position) < reach + 0.15:
					return true
		return false
