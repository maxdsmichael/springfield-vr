# The Globex cartoon prop keeps the old Scorchbug key for existing rooms.
extends Node3D

const REACH := 3.0
const SPACING := 0.085
const SOLIDS := Layers.HAND_WORLD | Layers.WORLD | Layers.MOVING | Layers.HINGED | Layers.ITEMS
const PLUME := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float clock = 0.0;
varying float along;

void vertex() {
	// CylinderMesh packs the end caps into its UV map. Measure along the
	// actual side wall so the flame tapers exactly at its far end.
	float t = 0.5 - VERTEX.y;
	along = t;
	float ripple = sin(t * 25.0 - clock * 15.0 + sin(UV.x * 18.84956));
	float taper = smoothstep(0.0, 0.28 + 0.12 * ripple, 1.0 - t);
	VERTEX.xz *= (0.019 + t * (0.14 + 0.044 * ripple)) * taper;
	VERTEX.x += t * 0.018 * sin(t * 18.0 - clock * 13.0);
	VERTEX.z += t * 0.024 * cos(t * 13.0 - clock * 9.0);
}
void fragment() {
	float t = along;
	float edge = abs(dot(normalize(NORMAL), VIEW));
	float wave = t + 0.17 * sin(18.84956 * UV.x + t * 21.0 - clock * 15.0);
	float heat = wave + (1.0 - edge) * 0.55;
	ALBEDO = heat < 0.31 ? vec3(1.0, 0.98, 0.73) :
			(heat < 0.73 ? vec3(1.0, 0.83, 0.13) :
			(heat < 1.04 ? vec3(1.0, 0.45, 0.04) : vec3(0.94, 0.16, 0.05)));
}
"""

var app: Node
var prop: MeshInstance3D
var carried: Carried
var plume: MeshInstance3D
var _flame_mat: ShaderMaterial
var _crackle: AudioStreamPlayer3D
var _mouth: Vector3
var _points: Array[Vector3] = []
var _clock := 0.0
var _wet := false


func setup(p: Node3D, main: Node) -> void:
	app = main
	prop = p
	carried = prop.get_meta("carried")
	add_to_group(Fire.GROUP)
	add_to_group(&"hearth_lighters")
	var bounds := prop.mesh.get_aabb()
	_mouth = bounds.get_center()
	_mouth.x = bounds.end.x
	# The feet lower the middle of the model. Centre the effect on the round end face.
	_mouth.y = bounds.end.y - bounds.size.z * 0.5
	var tube := CylinderMesh.new()
	tube.radial_segments = 12
	tube.rings = 36
	tube.height = 1.0
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.cap_top = false
	tube.cap_bottom = false
	_flame_mat = ShaderMaterial.new()
	_flame_mat.shader = Shader.new()
	_flame_mat.shader.code = PLUME
	plume = MeshInstance3D.new()
	plume.name = "Scorchbug breath"
	plume.set_meta("no_ink", true)
	plume.set_meta("no_reflection", true)
	plume.mesh = tube
	plume.material_override = _flame_mat
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.visible = false
	prop.add_child(plume)
	_crackle = AudioStreamPlayer3D.new()
	_crackle.stream = Sounds.looping("fire_crackle")
	_crackle.pitch_scale = 1.4
	_crackle.volume_db = -4.0
	_crackle.position = _mouth
	prop.add_child(_crackle)
	carried.taken.connect(func(_hand): set_physics_process(true))
	carried.released.connect(func(_hand): tidy())
	set_physics_process(false)


func flame_points() -> Array[Vector3]:
	return _points


# The contact radius of a wick must not reach through a closed door.
func flame_near(at: Vector3, within: float) -> bool:
	if _points.is_empty():
		return false
	var closest := Geometry3D.get_closest_point_to_segment(at, _points.front(), _points.back())
	if closest.distance_to(at) > within:
		return false
	if closest.is_equal_approx(at):
		return true
	var ray := PhysicsRayQueryParameters3D.create(closest, at, Layers.WORLD | Layers.HINGED)
	ray.hit_back_faces = true
	ray.hit_from_inside = true
	return prop.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _physics_process(dt: float) -> void:
	var hand := carried.holder
	if hand == null or not app.grabber.pulling_trigger(hand):
		_wet = false
		_stop()
		return
	if _wet:
		return
	var start := prop.to_global(_mouth)
	if Fire.on_water(get_tree(), start):
		_stop()
		return
	var direction := prop.global_basis.x.normalized()
	_clock += dt
	var length := minf(REACH, 12.0 * _clock)
	var ray := PhysicsRayQueryParameters3D.create(start, start + direction * length, SOLIDS, [carried.body.get_rid()])
	ray.hit_back_faces = true
	ray.hit_from_inside = true
	var hit := prop.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		length = start.distance_to(hit.position)
	if length < 0.005:
		_stop()
		return
	# The +Y end of the cylinder is the mouth, the -Y end is the tip.
	plume.transform = Transform3D(Basis(Vector3.UP, Vector3.LEFT * length, Vector3.BACK),
			_mouth + Vector3.RIGHT * (length * 0.5))
	_flame_mat.set_shader_parameter("clock", _clock)
	if not plume.visible:
		Haptics.thump(hand, 0.55)
		Sounds.play("fluid_ignite", start, -5.0, 1.25)
		_crackle.play()
		plume.visible = true
	var count := ceili(length / SPACING)
	_points.resize(count + 1)
	for i in count + 1:
		_points[i] = start + direction * (length * i / count)
	if not hit.is_empty():
		Fire.scorch_mark(prop.get_world_3d(), hit.position - direction * 0.01, carried.body, dt)


func douse_at(at: Vector3, radius: float, litres: float) -> bool:
	if litres > 0.0005:
		for point in _points:
			if point.distance_to(at) <= radius + 0.06:
				_wet = true
				_stop()
				Fire.spawn_steam_burst(self, at)
				return true
	return false


func _stop() -> void:
	_points.clear()
	_clock = 0.0
	if plume.visible:
		plume.visible = false
		_crackle.stop()


func tidy() -> void:
	_wet = false
	_stop()
	set_physics_process(false)
