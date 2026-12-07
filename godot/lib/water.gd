# Running water: a stream that falls straight down from where this node is, onto the first thing under
# it. A Vessel under it (lib/vessel.gd: a cup, a sink's basin) fills. Anything else gets a puddle,
# which soon dries.
#
#   var water := Water.new()
#   spout.add_child(water)
#   water.flow = 1.0   # 0 shut, 1 a tap full on
#
# Not a simulation: the stream is one straight column, and water is counted in litres, not drops.
# It makes the sound "water_run" (lib/sounds.gd).
class_name Water
extends Node3D

const COLOUR := Color("#bfe8fb")   # paler than the kitchen counter, so a pool reads as water
const FULL := 0.15      # litres a second at flow 1
const THIN := 0.003     # metres: the stream's radius at a trickle...
const THICK := 0.008    # ...and full on
const FALLS := 4.0      # metres: as far down as it looks for something to land on
const PUDDLES := "puddles"

const STREAKS := """
shader_type spatial;
render_mode specular_disabled, cull_disabled;
uniform vec3 water : source_color;
void fragment() {   // pale streaks that run down it, so it is seen to flow
	float streak = step(0.7, fract(UV.x * 3.0 + sin(UV.y * 12.0 - TIME * 16.0) * 0.1));
	ALBEDO = mix(water, vec3(1.0), streak * 0.55);
	ROUGHNESS = 1.0;
}
"""

var flow := 0.0
var litres := FULL       # litres a second at flow 1: a bath tap runs faster than a basin's
var past: Array[RID] = []   # bodies it falls straight past: the cup it pours out of
var from: Vessel            # the vessel it pours out of, which it does not fall back into
var _column: MeshInstance3D
var _splash: CPUParticles3D
var _sound: AudioStreamPlayer3D


# Flat, matt and opaque, like the rest of the house.
static func paint() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = COLOUR
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


func _ready() -> void:
	_column = MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 8
	tube.rings = 0
	_column.mesh = tube
	var streaks := ShaderMaterial.new()
	streaks.shader = Shader.new()
	streaks.shader.code = STREAKS
	streaks.set_shader_parameter("water", COLOUR)
	_column.material_override = streaks
	_splash = CPUParticles3D.new()
	var drop := SphereMesh.new()
	drop.radius = 0.004
	drop.height = 0.008
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = paint()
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


func _physics_process(dt: float) -> void:
	var on := flow > 0.0 and is_visible_in_tree()
	_column.visible = on
	_splash.emitting = on
	if on != _sound.playing and _sound.stream:
		_sound.playing = on
	if not on:
		return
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
		into.add(flow * litres * dt)
		end.y = into.surface().y
	elif hit and hit.normal.y > 0.7:
		_puddle(end, flow * litres * dt)
	var thick := lerpf(THIN, THICK, minf(flow, 1.0))
	_column.global_transform = Transform3D(Basis.from_scale(Vector3(thick, maxf(top.y - end.y, 0.001), thick)), (top + end) / 2.0)
	_splash.global_position = end
	_sound.global_position = end
	_sound.volume_db = linear_to_db(lerpf(0.3, 1.0, minf(flow, 1.0)))


# Water landing where nothing holds it: it spreads, then dries.
func _puddle(at: Vector3, litres: float) -> void:
	for puddle: Puddle in get_tree().get_nodes_in_group(PUDDLES):
		var away := puddle.global_position - at
		if absf(away.y) < 0.02 and Vector2(away.x, away.z).length() < maxf(0.1, puddle.scale.x):
			puddle.water += litres
			return
	var made := Puddle.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.001
	disc.radial_segments = 20
	disc.rings = 0
	made.mesh = disc
	made.material_override = paint()
	made.water = litres
	made.scale = Vector3(0.001, 1, 0.001)
	made.add_to_group(PUDDLES)
	get_tree().current_scene.add_child(made)
	made.global_position = at + Vector3(0, 0.002, 0)


class Puddle extends MeshInstance3D:
	var water := 0.0   # litres

	func _process(dt: float) -> void:
		water -= (0.04 + water * 0.4) * dt   # a splash is gone in a moment, a cupful in a few seconds
		if water <= 0.0:
			queue_free()
			return
		var across := minf(sqrt(water / (PI * 2.0)), 0.4)   # spread two millimetres deep
		scale = Vector3(across, 1, across)
