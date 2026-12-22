# One gravity-fed jug. Only the litres delivered by the two ordinary Water
# streams admit air. Letting go stops the tap but leaves a free bubble rising.
extends Node3D

const JUG := preload("res://shaders/cooler_jug.gdshader")
const Contents := preload("res://lib/bottle_liquid.gd")
const FULL := 18.0                   # litres in a replacement jug
const RATE := .15                    # litres per second through one tap
const BREATH := .19                  # litres between gulps of air
const NECK := -.186                  # height in metres relative to the jug mesh's centre
const INSIDE := [Vector2(0, NECK), Vector2(.051, NECK), Vector2(.099, -.167),
		Vector2(.140, -.129), Vector2(.140, .177), Vector2(.121, .200), Vector2(0, .200)]
const CAPACITY := 22.14              # volume to the brim, including the air above a full jug
const RAD := .036                    # radius of 190 mL of air
const RISE := .53                    # terminal speed, metres per second
static var _paint: ShaderMaterial
static var _heights: Array[PackedFloat32Array] = []

var jug: MeshInstance3D
var bottle: Carried
var _shell_kg: float
var _socket: Vector3
var _up := Vector3.UP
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
	bottle = jug.get_meta("carried")
	_shell_kg = bottle.body.mass
	_socket = jug.transform * (Vector3.UP * NECK)
	bottle.has_place = false
	bottle.body.set_meta(&"contact_voice", _knock)
	bottle.taken.connect(_lift)
	bottle.released.connect(_let_go)
	bottle.put_back.connect(_seat)
	bottle.body.sleeping_state_changed.connect(_motion)
	if _heights.is_empty():
		_heights = Contents.measure(INSIDE, .25)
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
	if bottle.secured and remaining > 0.0:
		set_physics_process(true)


func _lift(_hand: XRController3D) -> void:
	# The valve seals as the neck leaves the socket. The jug keeps its contents.
	bottle.secured = false
	for stream in streams:
		stream.flow = 0.0
	_age = -1.0
	_wave = -1.0
	jug.set_instance_shader_parameter(&"pocket", Vector4.ZERO)
	jug.set_instance_shader_parameter(&"wave", -1.0)
	set_physics_process(true)


func _let_go(hand: XRController3D) -> void:
	# A full bottle can hang 9 cm below the hand. Line up the actual neck
	# with the socket instead of measuring the distance from the grip.
	var neck := jug.transform * (Vector3.UP * NECK)
	if jug.basis.y.y > .94 and neck.distance_to(_socket) < Carried.PLACE_NEAR:
		bottle.go_back(hand)


func _seat() -> void:
	bottle.secured = true
	_level()
	set_physics_process(remaining > 0.0 and (taps[0].down or taps[1].down))


func _motion() -> void:
	if not bottle.secured:
		set_physics_process(true)


func _level() -> void:
	# A litre adds a kilogram to the same body the Grabber lifts and throws.
	bottle.body.mass = _shell_kg + remaining
	_surface(Vector3.UP)


func _surface(up: Vector3) -> void:
	_up = up
	head = Contents.height(up.y, remaining / CAPACITY, _heights) if remaining > 0.0 else -.30
	jug.set_instance_shader_parameter(&"plane", Vector4(up.x, up.y, up.z, head))


func _knock(at: Vector3, source: Vector3, loud: float) -> void:
	# A knuckle straddling the line excites both sides. Use the same plane as
	# the shader so the boundary stays horizontal even in a tipped jug.
	var depth := head - _up.dot(jug.to_local(at))
	var wet := smoothstep(-.016, .016, depth)
	var fill := remaining / FULL
	if wet < 1.0:
		# The air cavity rings higher and dies sooner as it gets smaller.
		var pitch := 1.0 / sqrt(1.0 - .69 * fill)
		Sounds.play("jug_air", source, loud - 2.0 * fill + linear_to_db(sqrt(1.0 - wet)), pitch)
	if wet > 0.0:
		# Water loads the wall. The short, damped tap drops in pitch with
		# both the total load and the amount of water above the strike.
		var pitch := .88 / sqrt(1.0 + 1.8 * fill + 1.5 * maxf(depth, 0.0))
		Sounds.play("jug_water", source, loud - 2.5 * fill + linear_to_db(sqrt(wet)), pitch)


func _physics_process(dt: float) -> void:
	if not bottle.secured:
		var up := bottle.body.global_basis.transposed() * Vector3.UP
		if not _up.is_equal_approx(up):
			_surface(up)
		if bottle.lies_still():
			set_physics_process(false)
		return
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
	_seat()
	jug.set_instance_shader_parameter(&"pocket", Vector4.ZERO)
	jug.set_instance_shader_parameter(&"wave", -1.0)
	set_physics_process(false)
