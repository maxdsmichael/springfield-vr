# The Globex cartoon prop keeps the old Scorchbug key for existing rooms.
extends Node3D

const REACH := 3.0
const SPACING := 0.085
const SOLIDS := Layers.HAND_WORLD | Layers.WORLD | Layers.MOVING | Layers.HINGED | Layers.ITEMS | Layers.CLOTH_SOUND | Layers.FUEL
const BREATH := preload("res://shaders/scorchbug.gdshader")
const COPIES := 24   # one centre, seven forks, six rolls and ten embers

var app: Node
var prop: MeshInstance3D
var carried: Carried
var plume: MultiMeshInstance3D
var _flame_mat: ShaderMaterial
var _glow := OmniLight3D.new()
var _roar := AudioStreamPlayer3D.new()
var _tail := AudioStreamPlayer3D.new()
var _mouth: Vector3
var _points: Array[Vector3] = []
var _clock := 0.0
var _next_rumble := 0.0
var _next_told := 0.0
var _fork_time := 0.0
var _fork := 0
var _impact := Vector3.ZERO
var _wet := false
var _flame := Fire.Flame.new()   # what it lights and singes on its way. What it strikes gets its heat here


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
	_flame.feed = self
	_flame.on = prop
	_flame.at = _mouth
	_flame.tall = 0.13
	_flame.wide = 0.13
	_flame.power = 10.0
	_flame.shown = false
	_flame.own = [carried.body.get_rid()]
	var tube := CylinderMesh.new()
	tube.radial_segments = 8
	tube.rings = 14
	tube.height = 1.0
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.cap_top = false
	tube.cap_bottom = false
	# The clock, contact plane and transform are shared by all the tongues.
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = tube
	batch.instance_count = COPIES
	for i in COPIES:
		batch.set_instance_transform(i, Transform3D.IDENTITY)
	_flame_mat = ShaderMaterial.new()
	_flame_mat.shader = BREATH
	plume = MultiMeshInstance3D.new()
	plume.name = "Scorchbug breath"
	plume.set_meta("no_ink", true)
	plume.set_meta("no_reflection", true)
	plume.multimesh = batch
	plume.material_override = _flame_mat
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.visible = false
	prop.add_child(plume)
	_glow.light_color = Color(1.0, 0.48, 0.10)
	_glow.omni_range = 2.7
	_glow.omni_attenuation = 1.25
	_glow.shadow_enabled = false
	_glow.visible = false
	prop.add_child(_glow)
	# The attack is part of the recording. Wrap past it, at the crossfade
	# prepared in tools/sounds/recordings/scorchbug.py.
	var loop := Sounds.looping("scorchbug_roar") as AudioStreamOggVorbis
	if loop != null:
		loop.loop_offset = 0.8
	_roar.stream = loop
	_tail.stream = Sounds.stream("scorchbug_tail")
	for voice: AudioStreamPlayer3D in [_roar, _tail]:
		voice.position = _mouth
		voice.unit_size = 3.6
		voice.volume_db = -4.0
		voice.max_db = -1.5
		prop.add_child(voice)
	carried.taken.connect(func(_hand): set_physics_process(true))
	carried.released.connect(func(_hand): tidy())
	set_physics_process(false)


func flame_points() -> Array[Vector3]:
	return _points


func _physics_process(dt: float) -> void:
	var hand := carried.holder
	if hand == null or not app.grabber.pulling_trigger(hand):
		_wet = false
		_stop(hand != null)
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
	var normal: Vector3 = hit.get("normal", Vector3.ZERO)
	if not normal.is_equal_approx(_impact):
		_impact = normal
		_flame_mat.set_shader_parameter("impact", normal)
	_glow.position = plume.position
	_glow.light_energy = minf(length, 1.0) * (1.25 + 0.14 * sin(19.0 * _clock) + 0.08 * sin(31.0 * _clock))
	if not plume.visible:
		Haptics.thump(hand)
		_next_rumble = _clock + 0.10
		_tail.stop()
		_roar.play()
		_glow.visible = true
		plume.visible = true
	elif _clock >= _next_rumble:
		# Keep a low flutter under the roar. Short pulses end on their own
		# even if the hand lets go in the middle of one.
		Haptics.pulse(hand, 0.25 + 0.07 * sin(19.0 * _clock), 0.070, 122.0)
		_next_rumble = _clock + 0.085
	var count := ceili(length / SPACING)
	_points.resize(count + 1)
	for i in count + 1:
		_points[i] = start + direction * (length * i / count)
	if _clock >= _next_told:   # a town only gets ready for a fire what may soon be reached
		_next_told = _clock + 0.25
		Fire.blaze.tell(start + direction * REACH * 0.5, REACH * 0.5 + 0.5)
	_flame.along = direction * length
	Fire.light(_flame)
	# The rolling flame widens with distance. Keep the centre on the first
	# face struck, and sample a fork in turn so a grazing burst can catch a
	# neighbouring object without projecting the burn through that face.
	var spread := smoothstep(0.0, 2.7, length)
	var radius := lerpf(0.065, 0.245, spread)
	if not hit.is_empty():
		Fire.scorch_hit(hit, start, ray.to + direction * 0.004, radius, dt, 3.6)
		Fire.heat(hit, 130.0, dt, radius)
	_fork_time += dt
	if _fork_time >= 0.04 and length > 0.12:
		var turn := TAU * _fork / 6.0
		var side := prop.global_basis.y * cos(turn) + prop.global_basis.z * sin(turn)
		ray.to = start + direction * (length + 0.004) + side * (radius * 0.93)
		var fork := prop.get_world_3d().direct_space_state.intersect_ray(ray)
		if not fork.is_empty() and (hit.is_empty() or fork.collider != hit.collider):
			var reach := start.distance_to(fork.position)
			var width := lerpf(0.036, 0.12, smoothstep(0.0, 2.7, reach))
			Fire.scorch_hit(fork, start, ray.to, width, _fork_time, 2.1)
			Fire.heat(fork, 130.0, _fork_time, width)
		_fork = (_fork + 1) % 6
		_fork_time = 0.0


func douse_at(at: Vector3, radius: float, litres: float) -> float:
	if litres > 0.0005:
		for point in _points:
			if point.distance_to(at) <= radius + 0.06:
				_wet = true
				_stop()
				Fire.spawn_steam_burst(self, at)
				return minf(litres, 0.001)
	return 0.0


func _stop(release_sound := false) -> void:
	Fire.put_out(_flame)
	_points.clear()
	_fork_time = 0.0
	_clock = 0.0
	_next_told = 0.0
	if plume.visible:
		plume.visible = false
		_glow.visible = false
		_roar.stop()
		if release_sound:
			_tail.stream = Sounds.decoded(_tail.stream)
			_tail.play()


func tidy() -> void:
	_wet = false
	_stop()
	_tail.stop()
	set_physics_process(false)
