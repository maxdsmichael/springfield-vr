# A portable camping light. Carried handles both hands, drops and snapping back to the clip.
extends Node3D

const BAIL := Vector3(0, 0.373, 0)  # the handle's centre line inside the clip
const GLOBE := Vector3(0, 0.14, 0)
const MANTLE := Color("#FFDE79")

var prop: MeshInstance3D
var carried: Carried
var light: OmniLight3D
var lit := true
var hanging := true
var _grabber: HandGrabber
var _rest: Transform3D
var _phase := 0.0
var _trigger_was := false
var _globe_surface := -1
var _glow := ShaderMaterial.new()
var _boards: Array[ShaderMaterial] = []


func setup(the_prop: Node3D, app: Node) -> void:
	prop = the_prop
	carried = prop.get_meta("carried")
	_rest = carried.body.global_transform
	_grabber = app.grabber
	carried.taken.connect(func(hand):
		hanging = false
		_trigger_was = _grabber.pulling_trigger(hand))
	carried.hit.connect(func(_by, _at, _speed): hanging = false)
	carried.put_back.connect(_hang)

	_glow.shader = preload("res://shaders/lantern_globe.gdshader")
	for i in prop.mesh.get_surface_count():
		var paint := prop.get_surface_override_material(i) as BaseMaterial3D
		if paint and paint.albedo_color.is_equal_approx(MANTLE):
			_globe_surface = i
			_glow.set_shader_parameter("tint", Color.WHITE)
			prop.set_surface_override_material(i, _glow)
			break

	# A single short-range light for hands, toys and whatever room it's carried into.
	light = OmniLight3D.new()
	light.position = GLOBE
	light.light_color = Color("#FFBA67")
	light.light_energy = 0.72
	light.omni_range = 2.2
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 5.0
	light.distance_fade_length = 2.0
	prop.add_child(light)
	_prepare_wood()
	_switch(true)


# Only the flat, fixed wood near the hanger gets the cage pattern. Reuse one paint per swatch.
func _prepare_wood() -> void:
	var paints := {}
	var centre := _rest * GLOBE
	for node in prop.get_parent().get_children():
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var info := House.extras(mi)
		if info.get("tag", "") != "fixed" or info.get("decoration", false):
			continue
		if info.get("surface", "") != "wood" and info.get("kind", "") != "trim":
			continue
		var box := mi.global_transform * mi.get_aabb()
		if centre.distance_to(centre.clamp(box.position, box.end)) > 2.5:
			continue
		for i in mi.mesh.get_surface_count():
			var own := mi.get_surface_override_material(i) as BaseMaterial3D
			if not own or own.albedo_texture or own.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var colour := own.albedo_color
			if not paints.has(colour):
				var paint := ShaderMaterial.new()
				paint.shader = Stuff.version(preload("res://shaders/lantern_wood.gdshader"))
				Stuff.give(paint)
				paint.set_shader_parameter("wood", colour)
				paint.set_shader_parameter("tint", Color.WHITE)
				paints[colour] = paint
				_boards.append(paint)
			mi.set_surface_override_material(i, paints[colour])


func _switch(on: bool) -> void:
	lit = on
	light.visible = lit
	_glow.set_shader_parameter("lit", lit)
	for paint in _boards:
		paint.set_shader_parameter("lit", lit)
	if lit:
		_project()


func _project() -> void:
	var to_globe := carried.body.global_transform.translated_local(GLOBE).affine_inverse()
	for paint in _boards:
		paint.set_shader_parameter("world_to_globe", to_globe)


func _hang() -> void:
	hanging = true
	_phase = 0.0


func tidy() -> void:
	_hang()
	_trigger_was = false
	_switch(true)


func _physics_process(dt: float) -> void:
	if carried.holder:
		var pressed := _grabber.pulling_trigger(carried.holder)
		if pressed and not _trigger_was:
			_switch(not lit)
			Sounds.play("lamp_click", light.global_position)
		_trigger_was = pressed
	elif hanging:
		if (prop.layers & ~RoomView.PARKED) == 0:
			return  # RoomView has put the yard away.
		# A slow cross breeze and a smaller drift. Rotate around the clip, never the fuel tank.
		_phase += dt
		var sway := Basis.from_euler(Vector3(0.042 * sin(_phase * 1.29), 0, 0.112 * sin(_phase * 1.78)))
		carried.body.global_transform = _rest * Transform3D(sway, BAIL - sway * BAIL)
	elif carried.lies_still():
		return
	if lit:
		_project()
