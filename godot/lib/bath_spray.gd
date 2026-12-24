# One real stream shared across the outlets, in turn. A palm under one
# side or a cup held off centre intercepts just that part of the shower.
extends MultiMeshInstance3D

const JETS := 23
const SIDES := 16
static var _spray: ShaderMaterial
static var _steam: ShaderMaterial
var mist := Mist.new()
var offset := Vector3.ZERO
var _index := -1
var _pressure := -1.0
var _axis: Vector2
var _starts := PackedVector3Array()
var _slopes := PackedVector2Array()
var _lengths := PackedFloat32Array()
var _tub: Vessel
var backing := RID()
var curtain: Cloth


static func materials() -> Array[Material]:
	if not _spray:
		_spray = ShaderMaterial.new()
		_spray.shader = preload("res://shaders/pc_shower.gdshader")
		_steam = ShaderMaterial.new()
		_steam.shader = preload("res://shaders/pc_bath_steam.gdshader")
	return [_spray, _steam]


static func _batch(instance: MultiMeshInstance3D, mesh: Mesh, count: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = count
	instance.multimesh = batch
	instance.set_meta("no_ink", true)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in count:
		batch.set_instance_custom_data(i, Color(fmod(.618034 * i, 1.0), 0, 0, 0))
	return batch


func fit(tub: Vessel, panel: Node) -> void:
	_tub = tub
	# The solid stop for a hand lies well inside the drawn curtain.
	# Water should hit the moving folds themselves, even when bunched.
	if panel:
		for child in panel.get_children():
			if child is Cloth and child._backing:
				curtain = child
				backing = child._backing.get_parent().get_rid()
				break
	var head := global_position
	top_level = true
	global_transform = Transform3D(Basis.IDENTITY, head)
	var delta := tub.global_position - head
	_axis = Vector2(delta.x, delta.z) * (.72 / absf(delta.y))
	var thread := CylinderMesh.new()
	thread.radial_segments = 6
	thread.rings = 16
	thread.top_radius = .00145
	thread.bottom_radius = .0025
	thread.height = 1.0
	thread.cap_bottom = false
	thread.material = materials()[0]
	_batch(self, thread, JETS)
	_lengths.resize(JETS)
	for i in JETS:
		var r := sqrt(float(i) / (JETS - 1))
		var radial := Vector2.from_angle(i * 2.39996) * r
		_starts.append(Vector3(radial.x, 0.0, radial.y) * .024)
		_slopes.append(_axis + radial * .102)
	tub.add_child(mist)
	var curl := CylinderMesh.new()
	curl.top_radius = .075
	curl.bottom_radius = .055
	curl.height = .30
	curl.cap_top = false
	curl.cap_bottom = false
	curl.radial_segments = 10
	curl.rings = 10
	curl.material = _steam
	_batch(mist, curl, SIDES)
	mist.fit(tub.global_position.lerp(head, .23))


func pressure(flow: float) -> void:
	if flow == _pressure:
		return
	_pressure = flow
	if flow <= 0.0:
		return
	# Prime every jet before the spray is seen. The next contact along
	# each path then trims it to the actual water line, hand or prop.
	var fall := global_position.y - _tub.surface().y
	for i in JETS:
		_draw(i, fall)


func next_jet() -> Vector2:
	_index = (_index + 1) % JETS
	offset = _starts[_index]
	return _slopes[_index]


func finish_at(hit: Vector3) -> void:
	var fall := maxf(.001, global_position.y - hit.y)
	if absf(_lengths[_index] - fall) > .002:
		_draw(_index, fall)


func run_down(at: Vector3, amount: float, colour: Color, warmth: float) -> void:
	# Both hems hang inside their bath. Count runoff where it lands,
	# keeping the end of the visible jet on the cloth.
	_tub.add(amount, colour, warmth)
	_tub.stir_ripples_at(at)


func _draw(i: int, fall: float) -> void:
	_lengths[i] = fall
	var slope := _slopes[i]
	var span := Vector3(slope.x, -1, slope.y) * fall
	var width := lerpf(.45, 1.0, _pressure)
	var basis := Basis(Quaternion(Vector3.DOWN, span.normalized())).scaled_local(Vector3(width, span.length(), width))
	multimesh.set_instance_transform(i, Transform3D(basis, _starts[i] + span * .5))


class Mist extends MultiMeshInstance3D:
	var _strength := -1.0
	var _head := false

	func fit(centre: Vector3) -> void:
		hide()
		top_level = true
		global_transform = Transform3D(Basis.IDENTITY, centre)
		var batch := multimesh
		var rng := RandomNumberGenerator.new()
		rng.seed = 23
		for i in batch.instance_count:
			var angle := rng.randf() * TAU
			var r := sqrt(rng.randf())
			var centre_offset := Vector3(.45 * sin(angle), 0.0, .19 * cos(angle)) * r
			batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, centre_offset))
		# Include the shader's highest rise even when the tub is out of view.
		custom_aabb = AABB(Vector3(-.78, -.22, -.48), Vector3(1.56, 1.98, .96))

	func update_heat(strength: float, head: bool, surface: Vector3) -> void:
		if strength != _strength:
			_strength = strength
			visible = strength > 0.0
			set_instance_shader_parameter("humidity", strength)
		if not visible:
			return
		if head != _head:
			_head = head
			set_instance_shader_parameter("shower", 1.0 if head else 0.0)
		if absf(global_position.y - surface.y) > .004:
			global_position.y = surface.y
