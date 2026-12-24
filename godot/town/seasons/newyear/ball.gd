extends Node3D
## The mast on the point of Town Hall, the ratchet on top of it, and the ball of light bulbs that comes
## down it a notch at a time, sticks, and then comes down all at once.
##
## Everything before the blow is a pure function of the show's clock, so a paused or held clock holds
## it, and a replay is the same. The fall has one constant acceleration, chosen so that the ball needs
## exactly `PLUNGE` seconds for the way it measures. Whether it hits is found with a ray on the real roof.

signal crashed(at: Vector3, normal: Vector3, speed: float)
signal shard(at: Vector3, velocity: Vector3)

const Batch := preload("res://town/exteriors/batch.gd")
const Civic := preload("res://town/opening/civic.gd")
const FOOT := Vector3(-55, 13.28, 55.60)
const TALL := 9.02             # metres: the mast
const R := .80                 # the ball with its bulbs
const TOP := 21.4 - FOOT.y     # the middle of the ball at ten
const WAIT := TOP - .8         # and before the show
const STEP := .45              # one number
const JERK := .12              # how far it gets when it sticks
const PLUNGE := 1.75           # seconds from the latch to the roof
const WOUND: Array[float] = [-2.6, -2.1, -1.6, -1.1]    # when the ratchet winds it up, a click each
const WHEEL := .43             # its teeth are one number apart: a sixth of a turn
const BULBS := 240
const POPPED := 6              # bulbs that jump out when the latch gives way
const HOT := 9                 # hot splinters to each side
const FRONT := 55.87            # just clear of the cornice
const PIECES := 74
const GRAVITY := 9.8
const SLOPE := .3657           # how far the roof falls in each metre to the side
# A cold splinter, a hot one and a bulb, in the air and where they came to rest.
const BRIGHT: Array[Color] = [Color(1.1, .74, .16), Color(1.5, .55, .12), Color(1.5, .86, .32)]
const COLD: Array[Color] = [Color("8a611c"), Color("7d5518"), Color("8a744c")]
const MASK := Layers.WORLD | Layers.FURNITURE

var hold_above := 0.0          # tests: the ball stops this far above the ridge
var hit := false
var _rig := Node3D.new()       # the mast and all it carries: it shivers
var _wheel: MeshInstance3D
var _pawl: MeshInstance3D
var _ball := Node3D.new()
var _paint := ShaderMaterial.new()
var _bulbs := MultiMesh.new()
var _ways := PackedVector3Array()
var _popped := {}              # the bulbs that jumped out before the blow
var _light := OmniLight3D.new()
var _halo := StandardMaterial3D.new()
var _halo_strength := .5
var _power := 1.0
var _level := Vector2.ONE      # how bright the bulbs burn and how far they shine, before the power is asked
var _from := 0.0               # where the fall began, and how far it is from there to the roof
var _drop := 0.0
var _tilt := 0.0
var _hit_at := INF             # the show's clock at the blow
var _wheel_at := 0.0
var _ridge := 0.0              # the roof there, above the foot of the mast
var _ray := PhysicsRayQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()
# Splinters, loose bulbs and hot fragments, all in one mesh.
var _bits := MultiMesh.new()
var _at := PackedVector3Array()
var _speed := PackedVector3Array()
var _size := PackedVector3Array()
var _spin := PackedVector2Array()    # how it lies in the end, and what it is
var _flying := PackedByteArray()
var _next_bit := 0


func setup(town: Node) -> void:
	position = FOOT
	add_child(_rig)
	_mast(town.shells.paint)
	_rig.add_child(_ball)
	_paint.shader = preload("res://town/seasons/newyear/ball.gdshader")
	_core()
	_glass()
	_glow()
	_scatter()
	_ray.collision_mask = MASK
	rest()


func _mast(paint: Material) -> void:
	var b := Batch.new()
	const SIDES := 12
	for band in 15:    # painted like a barber's pole, so a ball that moves is seen to move
		var low := band * TALL / 15
		var high := (band + 1) * TALL / 15
		for i in SIDES:
			var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / SIDES)
			var c := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / SIDES)
			var r0 := lerpf(.065, .045, low / TALL)
			var r1 := lerpf(.065, .045, high / TALL)
			b.face(a * r0 + Vector3.UP * low, c * r0 + Vector3.UP * low, c * r1 + Vector3.UP * high,
					Civic.IVORY if band % 2 else Color("c8443a"), a * r1 + Vector3.UP * high)
	b.box(Vector3(0, .06, 0), Vector3(.30, .16, .30), Civic.BRONZE)
	b.box(Vector3(0, TALL + .27, -.10), Vector3(.10, .62, .06), Civic.BRONZE)    # the fork of the wheel
	b.box(Vector3(.30, TALL + .10, 0), Vector3(.52, .07, .06), Civic.BRONZE)     # and the arm of the pawl
	b.bake(_rig, "Mast", paint, 0, false)
	b = Batch.new()
	for i in 6:
		# Six teeth that lean one way, in two colours, so every notch can be seen from the street.
		var tint: Color = Color("f3b53a") if i % 2 else Color("d8463c")
		var a := Vector3.UP.rotated(Vector3.BACK, i * TAU / 6)
		var c := Vector3.UP.rotated(Vector3.BACK, (i + 1) * TAU / 6)
		var tip := a * (WHEEL + .11)
		var root := c * (WHEEL - .06)
		var mid := ((a + c) * .5).normalized() * (WHEEL + .02)
		var z := Vector3.BACK * .05
		b.face(z, tip + z, mid + z, tint)
		b.face(z, mid + z, root + z, tint)
		b.face(-z, mid - z, tip - z, tint)
		b.face(-z, root - z, mid - z, tint)
		b.face(tip - z, mid - z, mid + z, tint.darkened(.2), tip + z)
		b.face(mid - z, root - z, root + z, tint.darkened(.2), mid + z)
		b.face(root - z, c * (WHEEL + .11) - z, c * (WHEEL + .11) + z, tint.darkened(.35), root + z)
	b.box(Vector3(0, 0, .02), Vector3(.17, .17, .12), Civic.BRONZE)
	b.bake(_rig, "Ratchet wheel", paint, 0, false)
	_wheel = _rig.get_child(-1)
	_wheel.position = Vector3(0, TALL + .52, .02)
	b = Batch.new()
	b.frame = Transform3D(Basis(Vector3.BACK, .55), Vector3.ZERO)
	b.box(Vector3(0, .25, .02), Vector3(.10, .56, .09), Civic.IVORY)
	b.box(Vector3(-.05, .50, .02), Vector3(.17, .09, .09), Civic.IVORY)
	b.bake(_rig, "Pawl", paint, 0, false)
	_pawl = _rig.get_child(-1)
	_pawl.position = Vector3(.56, TALL + .12, 0)


# Dark metal with a brass socket under every bulb, a crown at the top and a boss at the bottom.
func _core() -> void:
	for i in BULBS:
		var y := 1.0 - 2.0 * (i + .5) / BULBS
		var side := sqrt(1.0 - y * y)
		_ways.append(Vector3(cos(i * 2.399963) * side, y, sin(i * 2.399963) * side))
	var b := Batch.new()
	const DARK := Color("4a3226", 0.0)
	const SEAM := Color("6b4a2c", 0.0)
	const BRASS := Color("d79a3a", 0.0)
	const HOLE := Color("0d090b", 0.0)
	for lat in 16:
		for lon in 28:
			var tint: Color = SEAM if lat in [7, 8] or lon % 7 == 0 else DARK
			var a := _on(lat, lon)
			var c := _on(lat, lon + 1)
			var d := _on(lat + 1, lon + 1)
			var e := _on(lat + 1, lon)
			if lat < 15:
				b.face(a, e, d, tint)
			if lat > 0:
				b.face(a, d, c, tint)
	for way: Vector3 in _ways:
		b.frame = Transform3D(Basis(Quaternion(Vector3.UP, way)), way * .69)
		for i in 7:
			var p := Vector3.BACK.rotated(Vector3.UP, TAU * i / 7)
			var q := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / 7)
			var up := Vector3.UP * .03
			b.face(p * .062, q * .062, q * .052 + up, BRASS, p * .052 + up)
			b.face(up, p * .052 + up, q * .052 + up, HOLE)
	b.frame = Transform3D.IDENTITY
	for i in 10:
		var p := Vector3.BACK.rotated(Vector3.UP, TAU * i / 10)
		var q := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / 10)
		b.face(p * .22 + Vector3.UP * .70, q * .22 + Vector3.UP * .70, q * .12 + Vector3.UP * .92, BRASS, p * .12 + Vector3.UP * .92)
		b.face(p * .12 + Vector3.UP * .92, q * .12 + Vector3.UP * .92, Vector3.UP * .92, BRASS)
	var core := MeshInstance3D.new()
	core.name = "Core"
	core.mesh = b.mesh_with(_paint)
	_add(_ball, core)


func _on(lat: int, lon: int) -> Vector3:
	return (Vector3.UP * .70).rotated(Vector3.RIGHT, PI * lat / 16).rotated(Vector3.UP, TAU * lon / 28)


func _add(to: Node3D, item: GeometryInstance3D) -> void:
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.custom_aabb = AABB(Vector3.ONE * -2.1, Vector3.ONE * 4.2)    # the shader bends it, and the glare is wide
	item.set_meta(&"no_ink", true)
	to.add_child(item)


func _glass() -> void:
	var bulb := SphereMesh.new()
	bulb.radius = .068
	bulb.height = .136
	bulb.radial_segments = 10
	bulb.rings = 5
	_bulbs.transform_format = MultiMesh.TRANSFORM_3D
	_bulbs.use_custom_data = true
	_bulbs.use_colors = true
	_bulbs.mesh = bulb
	_bulbs.instance_count = BULBS
	_rng.seed = 240
	for i in BULBS:
		_bulbs.set_instance_transform(i, Transform3D.IDENTITY)
		# Chances of its own, or the dark ones would lie in rows: that it breaks, that it goes out, and
		# how fast it flickers.
		_bulbs.set_instance_color(i, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	var item := MultiMeshInstance3D.new()
	item.name = "Bulbs"
	item.multimesh = _bulbs
	item.material_override = _paint
	_add(_ball, item)


# The glare round it. Forward+ blooms by itself and needs less of it.
func _glow() -> void:
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		_halo_strength = .42
	var fade := Gradient.new()
	fade.offsets = [0.0, .28, .55, 1.0]
	fade.colors = [Color.WHITE, Color(.62, .62, .62), Color(.17, .17, .17), Color.BLACK]
	var disc := GradientTexture2D.new()
	disc.gradient = fade
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(.5, .5)
	disc.fill_to = Vector2(.5, 0)
	disc.width = 128
	disc.height = 128
	_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo.disable_fog = true
	_halo.albedo_texture = disc
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 4.2
	quad.material = _halo
	var item := MeshInstance3D.new()
	item.name = "Glare"
	item.mesh = quad
	_add(_ball, item)
	_light.light_color = Color("ffbe5c")
	_light.omni_range = 11.0
	_light.omni_attenuation = 1.1
	_light.light_specular = .2
	_light.position = Vector3(0, 0, 1.1)    # in front of the wall it lights
	_ball.add_child(_light)


func _scatter() -> void:
	var grain := SphereMesh.new()
	grain.radius = .5
	grain.height = 1.0
	grain.radial_segments = 8
	grain.rings = 4
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	_bits.transform_format = MultiMesh.TRANSFORM_3D
	_bits.use_colors = true
	_bits.mesh = grain
	_bits.instance_count = PIECES
	_bits.custom_aabb = AABB(Vector3(-22, -15, -12), Vector3(44, 26, 34))
	for list: Variant in [_at, _speed, _size, _spin, _flying]:
		list.resize(PIECES)
	var item := MultiMeshInstance3D.new()
	item.name = "Fragments"
	item.multimesh = _bits
	item.material_override = paint
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.set_meta(&"no_ink", true)
	add_child(item)


# As before the show.
func rest() -> void:
	hit = false
	_hit_at = INF
	_tilt = 0.0
	_rng.seed = 2134    # of three hundred, the one that scatters the hot splinters best
	_next_bit = 0
	_flying.fill(0)
	for i in PIECES:
		_at[i] = Vector3.ZERO
		_bits.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	_popped.clear()
	for i in BULBS:
		_plug(i, _rng.randf())
	_paint.set_shader_parameter("whole", 1.0)
	_paint.set_shader_parameter("crush", 0.0)
	hang(-INF)


# A bulb in its socket, and when it flickers, or -1 for a socket that is empty.
func _plug(i: int, when: float) -> void:
	var at := _ways[i] * .735
	_bulbs.set_instance_custom_data(i, Color(at.x, at.y, at.z, when))


func set_power(on: bool) -> void:
	_power = float(on)
	_shine(_level.x, _level.y)


func _shine(bulbs: float, spread: float) -> void:
	_level = Vector2(bulbs, spread)
	_paint.set_shader_parameter("power", _power * bulbs)
	_light.light_energy = 3.4 * _power * spread
	_light.visible = _light.light_energy > .01
	_halo.albedo_color = Color("ffae3c") * (_power * spread * _halo_strength)


# The middle of the ball, in metres above the foot of the mast.
func height() -> float:
	return _ball.position.y


func _set_height(y: float) -> void:
	_ball.position.y = y
	_wheel.rotation.z = (TOP - y) / WHEEL


# The ball at a moment before the latch gives way.
func hang(clock: float) -> void:
	var y := WAIT
	var strain := 0.0
	var shiver := 0.0
	var snap := 0.0
	var flash := 0.0
	_tilt = 0.0
	if clock < 0.0:
		# The ratchet winds it up, four clicks, and then there is a moment to look at it.
		for when in WOUND:
			y += .2 * smoothstep(0.0, .17, clock - when)
			snap = maxf(snap, _click(clock - when))
	elif clock < 3.0:
		for number: float in [1.0, 2.0]:
			y = (TOP if number == 1.0 else y) - STEP * _landing(clock - number)
			snap = maxf(snap, _click(clock - number))
			_tilt += _sway(clock - number, .07 if number == 1.0 else -.08)
		flash = exp(-5.0 * fposmod(clock, 1.0))
	else:
		# It tries again every second, a little harder each time.
		var second := floorf(clock)
		var u := clock - second
		var hard := 1.0 + .16 * minf(second - 3.0, 7.0)
		y = TOP - 2.0 * STEP - JERK * _tug(u, hard)
		strain = minf(.36 * hard + .2, 1.0) * (1.0 - smoothstep(.30, .72, u))
		shiver = .010 * hard * sin(50.0 * u) * exp(-5.0 * u)
		snap = .7 * absf(sin(26.0 * u)) * exp(-5.0 * u)
		var way := 1.0 if int(second) % 2 else -1.0
		_tilt = _sway(u, .15 * hard * way) + _sway(u + 1.0, -.15 * hard * way)
	_set_height(y)
	_rig.rotation.z = shiver
	_pawl.rotation.z = -snap
	_hang_as(_tilt, 0.0)
	_paint.set_shader_parameter("strain", strain)
	_paint.set_shader_parameter("beat", maxf(clock, -10.0))
	_shine(1.0 - .3 * strain + .4 * flash, 1.0 - .7 * strain + .5 * flash)


func _hang_as(tilt: float, turn: float) -> void:
	_paint.set_shader_parameter("hang", Basis(Vector3.BACK, tilt) * Basis(Vector3.UP, turn))


# A lever that jumps over a tooth and drops behind it.
static func _click(u: float) -> float:
	return .55 * sin(PI * clampf(u / .17, 0.0, 1.0))


static func _sway(u: float, much: float) -> float:
	return much * exp(-2.4 * u) * sin(8.5 * u) if u > 0.0 else 0.0


# One notch down: it drops, lands, and hops.
static func _landing(u: float) -> float:
	if u <= 0.0:
		return 0.0
	if u < .2:
		return pow(u / .2, 2.0)
	return 1.0 - .12 * exp(-7.0 * (u - .2)) * absf(sin(15.0 * (u - .2)))


# A short way down, a stop with a shudder, and three grudging clicks back up.
static func _tug(u: float, hard: float) -> float:
	if u < .07:
		return pow(u / .07, 2.0)
	if u < .34:
		return 1.0 + .10 * hard * sin(80.0 * u)
	var v := clampf((u - .34) / .16, 0.0, 3.0)
	return 1.0 - (floorf(v) + smoothstep(0.0, .45, v - floorf(v))) / 3.0


# The latch gives way. The way down is measured on the roof that is really there.
func let_go() -> void:
	_from = height() - R
	_ridge = 0.0
	var below := _cast(_from, _from - 14.0)
	if below:
		_ridge = below.position.y - FOOT.y
	_drop = _from - _ridge - hold_above
	# A few bulbs jump out of the side that faces the square.
	while _popped.size() < POPPED:
		var i := _rng.randi_range(BULBS / 5, BULBS * 4 / 5)
		var way := _ways[i]
		if way.z < .45 or _popped.has(i):
			continue
		_popped[i] = true
		_plug(i, -1.0)
		_throw(global_position + Vector3.UP * height() + way * .85,
				way * _rng.randf_range(1.6, 3.2) + Vector3.UP * _rng.randf_range(1.0, 2.6), Vector3.ONE * .15, 2.0)


func _cast(from: float, to: float) -> Dictionary:
	_ray.from = FOOT + Vector3.UP * from
	_ray.to = FOOT + Vector3.UP * to
	return get_world_3d().direct_space_state.intersect_ray(_ray)


# `since` is seconds after the latch gave way. Returns false once everything here is at rest.
func fall(clock: float, since: float, dt: float) -> bool:
	_paint.set_shader_parameter("beat", clock)
	var busy := _fly(dt)
	_pawl.rotation.z = -2.3 * (1.0 - exp(-9.0 * since) * cos(14.0 * since))    # sprung, and out of the way for good
	if hit:
		return _settle(clock - _hit_at) or busy
	var pull := 2.0 * _drop / (PLUNGE * PLUNGE)
	var low := _from - .5 * pull * since * since
	if hold_above > 0.0 and since >= PLUNGE:
		# Something caught it. It bobs there.
		low = _ridge + hold_above + .07 * exp(-3.0 * (since - PLUNGE)) * absf(sin(9.0 * (since - PLUNGE)))
	_set_height(low + R)
	_tilt *= 1.0 - 2.0 * dt
	_rig.rotation.z = 0.0
	_hang_as(_tilt + .05 * sin(30.0 * since), 1.4 * since * since)
	_paint.set_shader_parameter("strain", .35 * exp(-3.0 * since))
	_shine(1.0 + .15 * since, 1.0 + .35 * since)
	var before := _from - .5 * pull * pow(maxf(since - dt, 0.0), 2.0)
	var met := _cast(before, low - .002)
	if met and hold_above <= 0.0:
		_break_up(met, clock, sqrt(2.0 * pull * (_from - (met.position.y - FOOT.y))))
	return since < PLUNGE + 3.0


func _break_up(met: Dictionary, clock: float, speed: float) -> void:
	hit = true
	_hit_at = clock
	_wheel_at = _wheel.rotation.z
	_ridge = met.position.y - FOOT.y
	_paint.set_shader_parameter("whole", .56)
	_paint.set_shader_parameter("strain", 0.0)
	crashed.emit(met.position, met.normal, speed)
	var from: Vector3 = met.position
	for side: float in [-1, 1]:
		for i in HOT:
			# They come down all along the slope, up to a hand short of its end, and the last of them within
			# .85 s. Each has a start, a hop and a size of its own, or they would fly in a row.
			var out := _rng.randf_range(.02, .35)
			var high := _rng.randf_range(.03, .30)
			var far := lerpf(1.2, 5.5, (i + _rng.randf()) / HOT) - out
			var up := _rng.randf_range(0.0, 1.7)
			var flight := (up + sqrt(up * up + 2.0 * GRAVITY * (high + SLOPE * far))) / GRAVITY
			# The hall's cornice runs across the front, over both slopes. Only the last ten centimetres of the
			# boards stand out in front of it. They start in front of it too, and come down on those.
			var forward := (_rng.randf_range(55.87, 55.93) - FRONT) / flight
			var at := Vector3(from.x + side * out, from.y + high - SLOPE * out, FRONT)
			var way := Vector3(side * far / flight, up, forward)
			_throw(at, way, Vector3(_rng.randf_range(.08, .26), _rng.randf_range(.03, .06), .07), 1.0)
			shard.emit(at, way)
	while _next_bit < PIECES:
		var loose := _next_bit % 2 == 0
		var side := 1.0 if _next_bit % 4 < 2 else -1.0
		var way := Vector3(side * _rng.randf_range(.8, 8.0), _rng.randf_range(.6, 6.2), _rng.randf_range(-1.0, 5.2))
		var at := from + Vector3(side * _rng.randf_range(0.0, .7), _rng.randf_range(.1, 1.2), _rng.randf_range(-.3, .5))
		_throw(at, way, Vector3.ONE * .14 if loose else Vector3(_rng.randf_range(.16, .30), .025, .08), 2.0 if loose else 0.0)


# The wreck: it folds up in a tenth of a second, sits there, and slips once more when nobody expects it.
func _settle(age: float) -> bool:
	var crush := 1.0 - exp(-26.0 * age) * cos(20.0 * age)
	var slip := smoothstep(1.15, 1.24, age)
	var lean := .16 * (1.0 - exp(-14.0 * age)) + .15 * slip * (1.0 - .35 * exp(-6.0 * (age - 1.24)) * sin(24.0 * (age - 1.24)))
	var above := lerpf(R, .47, 1.0 - exp(-20.0 * age)) - .07 * slip
	_ball.position.y = _ridge + above
	_wheel.rotation.z = _wheel_at + 11.3 * (1.0 - exp(-1.5 * age))    # it freewheels
	_paint.set_shader_parameter("crush", crush)
	_paint.set_shader_parameter("ridge", above)
	_hang_as(_tilt - lean, 1.4 * PLUNGE * PLUNGE)
	var surge := 1.6 * exp(-18.0 * age)
	_shine(1.0 + surge, lerpf(1.0, .42, smoothstep(0.0, .25, age)) + surge)
	return age < 3.4


# ---------- what flies off ----------

# kind: 0 a cold splinter, 1 a hot one, 2 a bulb.
func _throw(at: Vector3, way: Vector3, size: Vector3, kind: float) -> void:
	var i := _next_bit
	_next_bit += 1
	_at[i] = at
	_speed[i] = way
	_size[i] = size
	_spin[i] = Vector2(_rng.randf() * TAU, kind)
	_flying[i] = 1
	_show_bit(i)


func _fly(dt: float) -> bool:
	var busy := false
	var space := get_world_3d().direct_space_state
	for i in _next_bit:
		if not _flying[i]:
			continue
		busy = true
		var way := _speed[i]
		way.y -= GRAVITY * dt
		var next := _at[i] + way * dt
		_ray.from = _at[i]
		_ray.to = next
		var met := space.intersect_ray(_ray)
		if met:
			next = met.position + met.normal * _size[i].y * .5
			# It stays where it is once it is slow on something flat, or caught between two things. A hot one
			# bites into the wood at once, because that is where the fire will start.
			if way.length() < .4 or met.normal.y > .5 and (way.length() < 3.2 or _spin[i].y == 1.0):
				_flying[i] = 0
				way = met.normal    # it lies on whatever stopped it
			else:
				way = way.bounce(met.normal) * .32
		elif next.y < -4.0:
			_flying[i] = 0
			way = Vector3.UP
		_at[i] = next
		_speed[i] = way
		_show_bit(i)
	return busy


func _show_bit(i: int) -> void:
	var spin := _spin[i]
	var way := _speed[i]
	var size := _size[i]
	var basis_: Basis
	var kind := int(spin.y)
	if _flying[i]:
		# Drawn out along its way, so a fast splinter is a streak and not a dot. A bulb stays round.
		var fast := way.length()
		size.x += (.006 if kind == 2 else .028) * fast
		basis_ = Basis(Quaternion(Vector3.RIGHT, way / fast)) if fast > .1 else Basis.IDENTITY
	else:
		basis_ = Basis(Quaternion(Vector3.UP, way)) * Basis(Vector3.UP, spin.x)
	_bits.set_instance_transform(i, Transform3D(basis_.scaled_local(size), _at[i] - global_position))
	_bits.set_instance_color(i, (BRIGHT if _flying[i] else COLD)[kind])
