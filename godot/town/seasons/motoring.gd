extends RefCounted
## One windscreen material for the drivable car and the two cars in the film.
## Ignition, light and weather changes are the only times we touch the cars.

const Batch := preload("res://town/exteriors/batch.gd")
var _glass := ShaderMaterial.new()
var _lamps := StandardMaterial3D.new()
var _screens: Array[MeshInstance3D] = []
var _beams: Array[Node3D] = []
var _night := false
var _ignition := false
var _wet := false
var _red: RefCounted      # the red car as the PC draws it: its own lamps glow, and its wipers have a place to rest


func setup(town: Node) -> void:
	_glass.shader = preload("res://town/seasons/windshield.gdshader")
	_lamps.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamps.vertex_color_use_as_albedo = true
	_lamps.vertex_color_is_srgb = true
	if town.car._model.has_method("running"):
		_red = town.car._model
	_mount(town.car._model.sprung, false)   # they lean with the body
	_mount(town.opening._drive._saloon.body, true)
	_mount(town.opening._drive._wagon.body, true)
	town.car.driving_changed.connect(_drive)
	_drive(town.car.driving)


func _mount(body: Node3D, picture: bool) -> void:
	var glass := MeshInstance3D.new()
	glass.name = "Wipers"
	var sheet := QuadMesh.new()
	sheet.size = Vector2(1.55, .697)
	sheet.material = _glass
	glass.mesh = sheet
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.rotation.x = .68
	glass.position = Vector3(0, 1.162 if picture else 1.15, -.79) - glass.basis.z * .008
	body.add_child(glass)
	_screens.append(glass)

	# The lit lenses sit just proud of the glass on each of the two different body shapes.
	var lights := Node3D.new()
	lights.name = "Running lights"
	body.add_child(lights)
	_beams.append(lights)
	lights.add_child(pool())
	var lenses := Batch.new()
	for side in [-1, 1]:
		if picture:
			_disc(lenses, Vector3(side*.656,.664,-2.243), .115)
			_disc(lenses, Vector3(side*.692,.593,2.207), .082)
		elif _red == null:
			for dx in [-.09, .09]:
				_disc(lenses, Vector3(side*.632+dx,.66,-2.214), .078)
			lenses.panel(side*.633, .671, 2.206, .36, .094, Color("ff2819"))
	lenses.bake(lights, "Lenses", _lamps, 95.)


# A single broad pool of light covers both headlamps. Those of the family have it from here, too (town/vehicle/family_car.gd).
static func pool() -> SpotLight3D:
	var light := SpotLight3D.new()
	light.position = Vector3(0, .66, -2.27)
	light.rotation.x = -.108
	light.light_color = Color("ffedbb")
	light.light_energy = 3.5
	light.spot_range = 18.
	light.spot_angle = 32.
	return light


func _disc(batch: Batch, at: Vector3, radius: float) -> void:
	var front := at.z < 0.
	var step := TAU / 24. * (-1. if front else 1.)
	var edge := at + Vector3.RIGHT * radius
	for i in range(1, 25):
		var next := at + Vector3(cos(i*step), sin(i*step), 0.) * radius
		batch.face(at, edge, next, Color("fffdc8") if front else Color("ff2819"))
		edge = next


func _drive(active: bool) -> void:
	_ignition = active
	_update()


func set_weather(mode: String) -> void:
	var snow := mode in Settings.SNOW_LEVELS
	_wet = snow or mode in ["rain", "storm", "hurricane"]
	_glass.set_shader_parameter("snow", snow)
	_glass.set_shader_parameter("fast", mode in ["storm", "hurricane", "blizzard"])
	_update()


func set_night(on: bool) -> void:
	if _night != on:
		_night = on
		_update()


func _update() -> void:
	for i in _screens.size():
		var running := i > 0 or _ignition
		_screens[i].visible = running and _wet
		_beams[i].visible = running and (_night or _wet)
	if _red:
		_red.running(_beams[0].visible, _screens[0].visible)
