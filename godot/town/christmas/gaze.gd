extends Node
## A close visitor notices the player. The eyes can move first. The neck
## follows only part of the turn, so people stay planted and can look away.

const INK := preload("res://town/christmas/eyes.gdshader")
var _head: Node3D
var _eyes: ShaderMaterial
var _viewer: Node3D
var _home: Basis
var _seed := 0.
var _age := 0.
var _blink_in := 0.
var _blink := 0.
var _look := Vector2.ZERO
var _turn := Vector2.ZERO
var _glance := Vector2.ZERO
var _inspect := 0.
var _glance_time := 0.
var _slot := 0
var _sniff := 0.
var _sigh := 0.


func setup(eyes: MeshInstance3D, viewer: Node3D, actor: String) -> void:
	_head = eyes.get_parent()
	_home = _head.basis
	_viewer = viewer
	_seed = float(actor.hash() % 73) / 11.
	_blink_in = 1.25 + fmod(_seed, 2.15)
	_eyes = ShaderMaterial.new()
	_eyes.shader = INK
	if actor == "apu":
		_eyes.set_shader_parameter("complexion", Vector3(.665,.38,.22))
	if actor in ["lovejoy","lenny"]:
		_eyes.set_shader_parameter("lid", .25 if actor == "lovejoy" else .045)
	eyes.material_override = _eyes
	eyes.visibility_changed.connect(_wake.bind(eyes))
	_wake(eyes)


func _wake(eyes: MeshInstance3D) -> void:
	var visible := eyes.is_visible_in_tree() and is_instance_valid(_viewer)
	set_process(visible)
	if not visible:
		_age = 0.
		_turn = Vector2.ZERO
		_look = Vector2.ZERO
		_inspect = 0.
		_sniff = 0.
		_sigh = 0.
		_head.basis = _home


func gift(long_look: bool) -> void:
	_inspect = 1.47 if long_look else .88


func sniff() -> void:
	_sniff = .94


func sigh() -> void:
	_sigh = 1.52
	_blink_in = .15


func _process(delta: float) -> void:
	var dt := minf(delta, .066)
	_age += dt
	_inspect = maxf(0.,_inspect - dt)
	_blink_in -= dt
	if _blink_in <= 0.:
		_blink_in = 2.62 + .5 * (1. + sin(_age * 2.31 + _seed)) * 2.2
		_blink = .19
	if _blink > 0.:
		_blink = maxf(0.,_blink - dt)
		_eyes.set_shader_parameter("blink", smoothstep(0., .12, _blink) * (1. - smoothstep(.12, .19, _blink)))
	_glance_time -= dt
	if _glance_time <= 0.:
		_slot += 1
		var aside := _slot % 5 == 0
		_glance_time = .33 if aside else .61 + .39 * (1. + sin(_seed + _slot * 2.3))
		_glance = Vector2(sin(_slot * 4.7 + _seed),cos(_slot * 1.9)) * (.22 if aside else .043)
	var parent := _head.get_parent_node_3d()
	var local := parent.global_basis.inverse() * (_viewer.global_position - _head.global_position)
	var aim := Vector2.ZERO
	if local.z > .05 and local.length_squared() < 22.:
		aim = Vector2(atan2(local.x,local.z),atan2(local.y,Vector2(local.x,local.z).length()))
		aim *= smoothstep(.06,.33,local.normalized().z)
	if _inspect > 0.:
		aim = Vector2(-.37, -.69)
	if _sigh > 0.:
		_sigh = maxf(0., _sigh-dt)
		aim = aim.lerp(Vector2(.22,-.52),smoothstep(0.,.55,_sigh))
	var motion := _age + _seed
	var neck := Vector2(clampf(aim.x * .66, -.61, .61),clampf(aim.y * .61, -.37, .34))
	neck += Vector2(.016 * sin(motion*1.73),.019 * sin(motion*2.35))
	if _age > .145:
		_turn = _turn.lerp(neck, 1.-exp(-5.2*dt))
	var target := (aim - _turn + _glance).clamp(Vector2(-.46,-.42),Vector2(.46,.39))
	_look = _look.lerp(target,1.-exp(-22.*dt))
	_eyes.set_shader_parameter("glance",_look)
	var tip := 0.
	if _sniff > 0.:
		_sniff = maxf(0., _sniff-dt)
		tip = .116 * (exp(-pow((_sniff-.68)/.106,2.)) + exp(-pow((_sniff-.34)/.115,2.)))
	_head.basis = Basis.from_euler(Vector3(-_turn.y-tip,_turn.x,.019*sin(motion*1.18))) * _home
