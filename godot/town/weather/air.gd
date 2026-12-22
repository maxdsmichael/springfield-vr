extends Node3D
## What the weather does between the ground and your knees: splashes where drops strike the street
## near you, and mist that lies in the hollows after rain and at dawn.

## After every change of the hour or of the ground. town/life listens.
signal changed

const SPLASHES := 420
const CARDS := 5          # to a hollow

var breezy: Array[ShaderMaterial] = []     # paints elsewhere that only want to know the wind
var splash := ShaderMaterial.new()
var mist := ShaderMaterial.new()
var _drops := MultiMeshInstance3D.new()
var _banks := MultiMeshInstance3D.new()
var _amount := -1.0


func setup(town: Node) -> void:
	name = "Low air"
	splash.shader = preload("res://town/weather/splash.gdshader")
	mist.shader = preload("res://town/weather/mist.gdshader")
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var card := QuadMesh.new()
	_drops.name = "Splashes"
	_drops.multimesh = _copies(card, SPLASHES)
	_drops.multimesh.custom_aabb = AABB(Vector3(-9, -4, -9), Vector3(18, 6, 18))
	for i in SPLASHES:
		_drops.multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		_drops.multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_drops.material_override = splash
	_plain(_drops)
	# The falling drops already follow the eye, on foot and in the film.
	town.weather.fall.drops.add_child(_drops)
	_drops.hide()

	var spots := _hollows(town.terrain)
	_banks.name = "Mist"
	_banks.multimesh = _copies(card, spots.size() * CARDS)
	for i in spots.size() * CARDS:
		var at: Vector3 = spots[i / CARDS]
		var turn := rng.randf() * TAU
		at += Vector3(cos(turn), 0, sin(turn)) * rng.randf_range(1.0, 11.0)
		at.y = town.terrain.G + town.terrain.ground(at.x, at.z)
		_banks.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		_banks.multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_banks.material_override = mist
	_plain(_banks)
	_banks.hide()
	add_child(_banks)


func _copies(mesh: Mesh, count: int) -> MultiMesh:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_custom_data = true
	copies.mesh = mesh
	copies.instance_count = count
	return copies


func _plain(part: GeometryInstance3D) -> void:
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.set_meta(&"no_ink", true)


# The dips in the streets, and the lowest corner of town by the bypass.
func _hollows(land: RefCounted) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for i: int in land.SAGS:
		for z: float in [38.0, 48.0, 58.0]:
			found.append(Vector3(land.xs[i], 0, z))
	for i in land.xs.size() - 1:
		for j in land.zs.size() - 1:
			var at := Vector2((land.xs[i] + land.xs[i + 1]) * .5, (land.zs[j] + land.zs[j + 1]) * .5)
			var rim := 0.0
			for way in 4:
				var p := at + Vector2.RIGHT.rotated(way * PI * .5) * 22.0
				rim += land.height(p.x, p.y) * .25
			if rim - land.height(at.x, at.y) > .35 and not land.CORE.grow(20).has_point(at):
				found.append(Vector3(at.x, 0, at.y))
	return found


func rain(on: bool) -> void:
	_drops.visible = on


func set_mist(amount: float, tint: Color) -> void:
	_banks.visible = amount > .01
	if _banks.visible and amount != _amount:
		mist.set_shader_parameter("amount", amount)
	_amount = amount
	mist.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	changed.emit()


func set_wind(wind: Vector2) -> void:
	for paint in breezy:
		paint.set_shader_parameter("wind", wind)
