# One gravity-fed jug. Only the litres delivered by the two ordinary Water
# streams admit air. Letting go stops the tap but leaves a free bubble rising.
extends Node3D

const JUG := preload("res://shaders/cooler_jug.gdshader")
const FULL := 18.0                   # litres in a replacement jug
const RATE := .15                    # litres per second through one tap
const BREATH := .19                  # litres between gulps of air
const NECK := -.186                  # height in metres relative to the jug mesh's centre
const SHOULDER := -.129
const RAD := .036                    # radius of 190 mL of air
const RISE := .53                    # terminal speed, metres per second
static var _paint: ShaderMaterial

var jug: MeshInstance3D
var glug := AudioStreamPlayer3D.new()
var taps: Array[PushButton] = []
var streams: Array[Water] = []
var remaining := FULL
var head := 0.0
var bubbles := 0
var _drawn := 0.0
var _age := -1.0
var _y := NECK
var _wave := -1.0


static func bottle_paint() -> ShaderMaterial:
	if not _paint:
		_paint = ShaderMaterial.new()
		_paint.shader = JUG
	return _paint


func setup(prop: Node3D, _app: Node) -> void:
	jug = prop.get_node("cooler jug")
	# House._warm_up collects the override with the other room materials.
	jug.material_override = bottle_paint()
	jug.add_child(glug)
	glug.position.y = NECK
	glug.unit_size = Sounds.REACH
	glug.volume_db = -1.5
	for key in ["cold", "warm"]:
		var pad := PushButton.on(prop.get_node("moving " + key + " button"))
		pad.pressed.connect(_press)
		taps.append(pad)
		var nozzle := prop.get_node(key + " nozzle") as MeshInstance3D
		var stream := Water.new()
		# Advance the stream here so both taps share the last mouthful exactly.
		stream.runoff = true
		nozzle.add_child(stream)
		stream.position.y = nozzle.mesh.get_aabb().position.y - .003
		streams.append(stream)
	tidy()


func _press(_hand: XRController3D) -> void:
	if remaining > 0.0:
		set_physics_process(true)


func _level() -> void:
	# The short tapered shoulder holds about 1.8 L. Above it the sides are straight.
	if remaining < 1.8:
		head = lerpf(NECK, SHOULDER, sqrt(remaining / 1.8))
	else:
		head = lerpf(SHOULDER, .135, (remaining - 1.8) / (FULL - 1.8))
	jug.set_instance_shader_parameter(&"level", head)


func _physics_process(dt: float) -> void:
	var available := minf(remaining, RATE * dt)
	if taps[0].down and taps[1].down:
		available = minf(remaining * .5, .10 * dt)
	var poured := 0.0
	for i in 2:
		var stream := streams[i]
		if not taps[i].down or not taps[i].can_process() or available <= 0.0:
			stream.flow = 0.0
			continue
		stream.temperature = Water.HOT_TAP if i == 1 and get_meta("room").get_meta("district_on", true) else 0.0
		stream.flow = available / (Water.FULL * dt)
		stream.poured = 0.0
		stream.advance(dt)
		poured += stream.poured
	if poured > 0.0:
		remaining = maxf(0.0, remaining - poured)
		_level()
		_drawn += poured
		if _drawn >= BREATH and _age < 0.0:
			_drawn -= BREATH
			if head > NECK + RAD:
				bubbles += 1
				_age = 0.0
				_y = NECK + RAD * .45
				glug.stream = Sounds.decoded(preload("res://sounds/cooler_glug.ogg"))
				glug.pitch_scale = randf_range(.95, 1.035)
				glug.play()
	if _age >= 0.0 or poured > 0.0:
		_bubble(dt)
	if _wave >= 0.0:
		_wave += dt
		if _wave > .35:
			_wave = -1.0
		jug.set_instance_shader_parameter(&"wave", _wave)
	if poured == 0.0 and _age < 0.0 and _wave < 0.0:
		streams[0].flow = 0.0
		streams[1].flow = 0.0
		set_physics_process(false)


func _bubble(dt: float) -> void:
	var pocket := Vector4.ZERO
	if _age >= 0.0:
		_age += dt
		_y += RISE * (1.0 - exp(-_age * 17.0)) * dt
		if _y > head + RAD:
			_age = -1.0
		else:
			if _wave < 0.0 and _y >= head - RAD * .62:
				_wave = 0.0
			var sway := .018 * smoothstep(0., .21, _age)
			pocket = Vector4(sin(16. * _age) * sway, _y, sin(9. * _age) * sway, RAD)
	elif head > NECK + RAD:
		# The meniscus swells at the neck before a single large bubble pinches off.
		var r := RAD * smoothstep(.60, 1., _drawn / BREATH)
		pocket = Vector4(0., NECK + r * .45, 0., r)
	jug.set_instance_shader_parameter(&"pocket", pocket)


func tidy() -> void:
	glug.stop()
	for stream in streams:
		stream.flow = 0.0
	remaining = FULL
	bubbles = 0
	_drawn = 0.0
	_age = -1.0
	_wave = -1.0
	_level()
	jug.set_instance_shader_parameter(&"pocket", Vector4.ZERO)
	jug.set_instance_shader_parameter(&"wave", -1.0)
	set_physics_process(false)
