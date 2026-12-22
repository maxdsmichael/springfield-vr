# A metered flush valve. Each lane carries part of the shot down the actual
# ceramic surface. The same travel times drive the water and the drain ledger.
extends Node3D

const LITRES := 1.9
const START := 0.09
const RISE := 0.19
const CLOSING := 2.12
const OFF := 2.95
const PEAK := LITRES / (CLOSING - RISE * 0.5 + (OFF - CLOSING) * 0.5)
const GRATE := Vector3(0, 0.467, -0.200)
const HEIGHTS := [1.099, 1.095, 1.089, 1.079, 1.060, 1.02, 0.95, 0.87,
		0.79, 0.71, 0.65, 0.60, 0.575, 0.555, 0.54]
const RIM_WASH_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float elapsed = 0.0;
uniform vec3 timing;
uniform vec3 water_col : source_color;
uniform float seed = 0.0;

void vertex() {
	// Short splashes leave the moving film and fall back into the sump.
	// Their vertices ride in the same draw as the surface.
	if (UV2.x > 0.5) {
		float speed = 0.58 + 0.35 * fract(UV.x * 7.37);
		float age = fract((elapsed - UV.y) * (2.3 + UV.x) + seed + UV.x * 9.0) * 0.30;
		float height = age * (speed - 4.905 * age);
		VERTEX.y += height;
		VERTEX.xz += vec2(cos(46.7 * UV.x), sin(37.3 * UV.x)) * age * 0.145;
	}
}

void fragment() {
	// The vertical UV is time since water left the rim. Highlights follow
	// the flow even where it accelerates and turns into the grate.
	float t = elapsed - UV.y;
	float flow = clamp(min(t / timing.x, (timing.z - t) / (timing.z - timing.y)), 0.0, 1.0);
	float x = UV.x;
	float roll = 6.283185 * (3.1 * t + seed);
	float bend = smoothstep(0.08, 0.74, UV2.y);
	float ripple = sin(roll + x * 15.0) + 0.5 * sin(2.71 * roll - x * 46.2);
	float lane = x * 62.83 + sin(15.0 * x) + ripple * (0.22 + bend);
	float strand = 0.5 + 0.5 * cos(lane);
	float merge = smoothstep(0.04, 0.18, UV.y);
	float edge = abs(x * 2.0 - 1.0) + 0.038 * ripple + 0.07 * (1.0 - flow);
	float sheets = strand + flow * (0.20 + 0.56 * merge) + ripple * 0.095;
	float cover = smoothstep(0.39, 0.54, sheets) * (1.0 - smoothstep(0.91, 1.0, edge));
	float wave = sin(roll * 2.43 + 2.8 * sin(lane * 0.43) + ripple);
	float flash = smoothstep(0.80, 0.99, wave) * smoothstep(0.48, 0.86, strand);
	float crest = (1.0 - smoothstep(0.01, 0.049, t)) * flow * 4.0;
	float froth = bend * smoothstep(0.56, 1.24, wave + ripple * 0.31);
	float shine = clamp(0.14 * strand + flash + froth + crest, 0.0, 1.0);
	vec3 col = water_col * vec3(0.42, 0.78, 0.95) * (0.94 + 0.08 * wave);
	ALBEDO = mix(col, vec3(0.96, 0.99, 1.0), shine);
	ALPHA = cover * smoothstep(0.0, 0.19, flow) * (0.33 + 0.22 * flow + 0.30 * shine);
	if (UV2.x > 0.5) {
		ALBEDO = mix(water_col, vec3(1.0), 0.6);
		ALPHA = 0.91 * smoothstep(0.37, 0.86, flow);
	}
}
"""

static var _shader: Shader

var handle: PushButton
var wash := MeshInstance3D.new()
var voice := AudioStreamPlayer3D.new()
var drain := WaterDrain.new()
var _room := ""   # whose meter the rinse is on
var flushes := 0
var supplied := 0.0
var discharged := 0.0
var _paint := ShaderMaterial.new()
var _travel := PackedFloat32Array()
var _longest := 0.0
var _elapsed := 0.0
var _next_touch := 0.0
var _film: TriangleMesh
var _contact_time := PackedFloat32Array()
var _origin: Vector3
var _player: Node


func setup(prop: MeshInstance3D, main: Node) -> void:
	_player = main.player
	handle = prop.find_children("*", "PushButton", true, false)[0]
	handle.pressed.connect(_start)
	# Dimensions are measured from the tile face, 32 mm ahead of the wall.
	_origin = Vector3(0, -0.35, prop.mesh.get_aabb().end.z - 0.032)
	if not _shader:
		_shader = Shader.new()
		_shader.code = RIM_WASH_SHADER
	_paint.shader = _shader
	_paint.set_shader_parameter("water_col", Water.COLOUR)
	_paint.set_shader_parameter("timing", Vector3(RISE, CLOSING, OFF))
	_paint.set_shader_parameter("seed", prop.position.x)
	wash.name = "Rim wash"
	wash.set_meta("no_ink", true)
	wash.mesh = _fit_water(prop.mesh.generate_triangle_mesh(), 29 if Settings.pc_detail else 15)
	wash.material_override = _paint
	wash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wash.visible = false
	prop.add_child(wash)
	_room = String((get_meta("room") as Node).name)
	drain.drain_id = StringName(_room + "/" + prop.name)
	drain.drain_kind = &"urinal"
	drain.capture_radius = 0.044
	drain.slope_radius = 0.14
	drain.position = _origin + GRATE
	prop.add_child(drain)
	drain.tree_exiting.connect(_empty_film)
	# SoundWalls registers this stationary emitter with the other room
	# sources at boot. Its room bus keeps ringing after the take ends.
	voice.name = "Flush"
	voice.position = _origin + Vector3(0, 0.77, -0.19)
	voice.unit_size = Sounds.REACH
	voice.volume_db = -4.0
	voice.stream = Sounds.stream("toilet_flush")
	prop.add_child(voice)
	main.house.tidying.connect(_clear)
	set_process(false)


# Follow the inset wall down to its bend, then fan the lanes around the
# grate. Rays run once at load, never while the player operates the valve.
func _fit_water(shell: TriangleMesh, lanes: int) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var bowl := PackedVector2Array()
	var indices := PackedInt32Array()
	const BEND := 14
	var travel_edge := 0.0
	var rows := HEIGHTS.size() + BEND + 1
	for i in lanes + 1:
		var u := float(i) / lanes
		var side := 2.0 * u - 1.0
		var delay := 0.0
		var previous := Vector3.ZERO
		var velocity := 0.58
		var radius := 0.0
		var angle := 0.0
		for j in rows:
			var v := clampf(float(j - HEIGHTS.size() + 1) / BEND, 0.0, 1.0)
			var point: Vector3
			var lift: Vector3
			if j < HEIGHTS.size():
				var h: float = HEIGHTS[j]
				var x := side * lerpf(0.101, 0.123, smoothstep(0.0, 0.30, 1.10 - h))
				var start := _origin + Vector3(x, h, -0.205)
				var hit := shell.intersect_segment(start, start + Vector3.BACK * 0.21)
				point = hit.get("position", start + Vector3.BACK * 0.10) - _origin
				lift = Vector3.FORWARD
				if j == HEIGHTS.size() - 1:
					var offset := point - GRATE
					radius = Vector2(offset.x, offset.z).length()
					angle = atan2(offset.x, offset.z)
			else:
				var a := lerpf(angle, side * 2.30, v)
				var r := lerpf(radius, 0.036, v)
				var start := _origin + GRATE + Vector3(sin(a) * r, 0.12, cos(a) * r)
				# A long segment keeps the tiny grate triangles above the
				# intersection test's near-parallel tolerance.
				var hit := shell.intersect_segment(start, start + Vector3.DOWN * 3.0)
				point = hit.get("position", start + Vector3.DOWN * 0.118) - _origin
				lift = Vector3.FORWARD.lerp(Vector3.UP, minf(v * 5.0, 1.0))
				if j == rows - 1:
					# The lip of the strainer stays exposed as the film
					# turns down between its metal ribs.
					point = GRATE + Vector3(sin(a) * 0.022, -0.009, cos(a) * 0.022)
					lift = Vector3.ZERO
			if j > 0:
				var length_m := point.distance_to(previous)
				# Gain speed from the fall, lose it to wall friction and
				# the bend. Integrate dt = ds / mean speed along the path.
				var speed_sq := velocity * velocity + 2.0 * 9.81 * (previous.y - point.y)
				var speed := maxf(0.36, sqrt(maxf(0.0, speed_sq)) * exp(-length_m * (1.4 + v * 17.0)))
				delay += 2.0 * length_m / (velocity + speed)
				velocity = speed
			vertices.append(_origin + point + lift * 0.0024)
			uv.append(Vector2(u, delay))
			bowl.append(Vector2(0.0, v))
			previous = point
			if i and j:
				var p := i * rows + j
				var a := p - rows - 1
				indices.append_array(PackedInt32Array([a, a + 1, p, p, p - 1, a]))
				_contact_time.append((uv[a].y + uv[a + 1].y + delay) / 3.0)
				_contact_time.append((uv[a].y + uv[p - 1].y + delay) / 3.0)
		if i:
			_travel.append((travel_edge + delay) * 0.5)
		travel_edge = delay
		_longest = maxf(_longest, delay)
	# Keep only the wet china in the fingertip contact mesh.
	var faces := PackedVector3Array()
	faces.resize(indices.size())
	for i in indices.size():
		faces[i] = vertices[indices[i]]
	_film = TriangleMesh.new()
	_film.create_from_faces(faces)
	_add_spray(vertices, uv, bowl, indices)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = bowl
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add_spray(vertices: PackedVector3Array, uv: PackedVector2Array, bowl: PackedVector2Array,
		indices: PackedInt32Array) -> void:
	var count := 20 if Settings.pc_detail else 8
	for i in count:
		var u := (i + 0.5) / count
		var a := 4.25 * (u - 0.5)
		var center := _origin + GRATE + Vector3(0.043 * sin(a), 0.002, 0.043 * cos(a))
		var radius := 0.0012 + 0.0015 * absf(sin(31.0 * u))
		var base := vertices.size()
		for axis: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK]:
			vertices.append(center + axis * radius * Vector3(1.0, 1.4, 1.0))
			uv.append(Vector2(u, _travel[int(u * _travel.size())]))
			bowl.append(Vector2.ONE)
		for j in 4:
			var v := base + 2 + j
			var next := base + 2 + (j + 1) % 4
			indices.append_array(PackedInt32Array([base, v, next, base + 1, next, v]))


# Integral of the trapezoidal valve flow. Differencing this at each
# outlet keeps even a very long frame from losing part of the flush.
static func _litres(t: float) -> float:
	if t <= 0.0:
		return 0.0
	if t < RISE:
		return PEAK * 0.5 * t * t / RISE
	if t < CLOSING:
		return PEAK * (t - RISE * 0.5)
	if t < OFF:
		return LITRES - PEAK * 0.5 * (OFF - t) * (OFF - t) / (OFF - CLOSING)
	return LITRES


func _start(hand: XRController3D) -> void:
	if is_processing():
		return
	if is_instance_valid(WaterDrain.municipal) and WaterDrain.municipal.dry(_room):
		return
	flushes += 1
	_elapsed = -START
	_next_touch = 0.0
	supplied = 0.0
	discharged = 0.0
	_paint.set_shader_parameter("elapsed", _elapsed)
	wash.visible = true
	voice.play()
	if hand:
		Haptics.thump(hand, 0.38)
	set_process(true)


func _process(dt: float) -> void:
	var next := _elapsed + dt
	if is_instance_valid(WaterDrain.municipal) and _elapsed < OFF:
		var wanted := maxf(0.0, _litres(next) - supplied)
		var volume := WaterDrain.supply(wanted, _room)
		if volume < wanted:
			# The rinse film follows the admitted volume, even at low pressure.
			var lo := _elapsed
			var hi := next
			for i in 18:
				var mid := (lo + hi) * .5
				if _litres(mid) <= supplied + volume:
					lo = mid
				else:
					hi = mid
			next = lo
	_elapsed = next
	_paint.set_shader_parameter("elapsed", _elapsed)
	var admitted := _litres(_elapsed)
	var arrived := 0.0
	for delay in _travel:
		arrived += _litres(_elapsed - delay)
	arrived /= _travel.size()
	if _elapsed >= OFF + _longest:
		arrived = LITRES
	var out := drain.accept_runoff(maxf(arrived - discharged, 0.0), Water.COLOUR, dt)
	WaterDrain.urinal_supply_litres += admitted - supplied
	WaterDrain.urinal_transit_litres = maxf(0.0, WaterDrain.urinal_transit_litres + admitted - supplied - out)
	supplied = admitted
	discharged += out
	if _elapsed >= _next_touch:
		_wet_fingers(_elapsed - _next_touch + 0.05)
		_next_touch = _elapsed + 0.05
	if _elapsed >= OFF + _longest and discharged >= LITRES - 0.000001:
		wash.visible = false
		drain.draining_rate = 0.0
		set_process(false)


func _wet_fingers(dt: float) -> void:
	for tip: Array in PushButton.tips():
		if not tip[2] is XRController3D:
			continue
		var hand := tip[2] as XRController3D
		var local := wash.to_local(tip[1])
		var p := local - _origin
		if absf(p.x) > 0.12 or p.y < 0.47 or p.y > 1.10 or p.z < -0.24:
			continue
		var way := Vector3.DOWN if p.y < 0.54 else Vector3.BACK
		var hit := _film.intersect_segment(local - way * 0.012, local + way * 1.0)
		if hit.is_empty() or local.distance_squared_to(hit.position) > 0.019 * 0.019:
			continue
		var delay := _contact_time[hit.face_index]
		if _elapsed <= delay or _elapsed >= OFF + delay:
			continue
		hand.set_meta("wet_until_ms", Time.get_ticks_msec() + Water.DAMP_MS)
		_player.wash_hand(hand, dt * 2.4)
		Haptics.pulse(hand, 0.13, 0.022, 165.0)


# Finish only the water already admitted if we tidy or leave mid-flush.
func _empty_film() -> void:
	if supplied > discharged:
		var left := supplied - discharged
		var out := drain.accept_runoff(left, Water.COLOUR, LITRES / drain.max_rate_lps)
		WaterDrain.urinal_transit_litres = maxf(0.0, WaterDrain.urinal_transit_litres - out)
		discharged += out
	drain.draining_rate = 0.0


func _clear() -> void:
	voice.stop()
	_empty_film()
	wash.visible = false
	set_process(false)
