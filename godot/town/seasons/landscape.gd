extends Node3D
## One outdoor paint per kind of surface, shared across the town. Builders borrow
## them before setup so a weather change never has to walk the streets again.

const UNDERSTORY := preload("res://town/seasons/landscape/understory.gd")
const OUTDOORS := preload("res://town/seasons/landscape/outdoors.gdshader")
const SNOW := {"flurries": .26, "snow": .72, "blizzard": .94, "snowed_in": 1.0}
const SEASONS := ["summer", "spring", "autumn", "winter"]

var outdoors := ShaderMaterial.new()
var roofs := ShaderMaterial.new()
var asphalt := ShaderMaterial.new()
var understory := UNDERSTORY.new()
var _shingles: Array[ShaderMaterial] = []
var _wind := Vector2.ZERO
var _season := ""
var _mode := ""


func _init() -> void:
	outdoors.shader = OUTDOORS
	roofs.shader = OUTDOORS
	roofs.set_shader_parameter("roof_only", true)
	asphalt.shader = preload("res://town/asphalt.gdshader")


func setup(town: Node) -> void:
	# For each street triangle, its nearest intersection supplies both
	# centre lines. A long stretch only needs the line it lies on.
	var axes := PackedVector2Array()
	var xs: Array = town.roads.xs
	var zs: Array = town.roads.zs
	var count := maxi(xs.size(), zs.size())
	axes.resize(16)
	assert(count <= axes.size())
	for i in count:
		axes[i] = Vector2(xs[mini(i, xs.size() - 1)], zs[mini(i, zs.size() - 1)])
	asphalt.set_shader_parameter("streets", axes)
	asphalt.set_shader_parameter("street_count", count)
	_bake_lamps(town.streets.lamp_globes)

	# Share the house's mipmapped drift pattern. Its shovel grid extends
	# to the horizon in house mode, but here other blocks own that ground.
	var blanket: ShaderMaterial = town.weather.fall.drive.paint
	var plot: AABB = town.weather.fall.drive.bounds
	blanket.set_shader_parameter("town_bounds", Vector4(plot.position.x, plot.position.z, plot.end.x, plot.end.z))
	blanket.set_shader_parameter("street", town.lots[town.index.home].street)
	var drifts: Texture2D = blanket.get_shader_parameter("drifts")
	outdoors.set_shader_parameter("drifts", drifts)
	roofs.set_shader_parameter("drifts", drifts)
	for roof: Dictionary in town.house.layout.get("roofs", []):
		var top := town.house.get_node_or_null(roof.room + "/" + roof.name) as MeshInstance3D
		if top and top.get_surface_override_material_count() > 0:
			var paint := top.get_surface_override_material(0) as ShaderMaterial
			if paint and paint.shader == preload("res://shaders/pc_roof.gdshader"):
				_shingles.append(paint)
	understory.name = "Under the trees"
	add_child(understory)
	understory.setup()


# A metre per texel. The two post heights get separate channels because
# their reflections fall in different places. The same map lights the
# road and both sidewalks without adding a draw or a light per post.
func _bake_lamps(globes: PackedVector3Array) -> void:
	if globes.is_empty():
		return
	var bounds := Rect2(Vector2(globes[0].x, globes[0].z), Vector2.ZERO)
	for at in globes:
		bounds = bounds.expand(Vector2(at.x, at.z))
	bounds = bounds.grow(9.0)
	var size := Vector2i(bounds.size.ceil())
	var field := Image.create_empty(size.x, size.y, false, Image.FORMAT_RG8)
	for at in globes:
		var centre := Vector2(at.x, at.z) - bounds.position - Vector2(.5, .5)
		var mid := Vector2i(centre.round())
		for y in range(mid.y - 6, mid.y + 7):
			for x in range(mid.x - 6, mid.x + 7):
				var d := centre.distance_squared_to(Vector2(x, y))
				if d >= 36.0:
					continue
				var power := 1.0 - d / 36.0
				power *= power * power
				var pair := field.get_pixel(x, y)
				if at.y > 3.4:
					pair.r = maxf(pair.r, power)
				else:
					pair.g = maxf(pair.g, power)
				field.set_pixel(x, y, pair)
	field.generate_mipmaps()
	var map := ImageTexture.create_from_image(field)
	var uv := Vector4(bounds.position.x, bounds.position.y, 1.0 / size.x, 1.0 / size.y)
	for paint: ShaderMaterial in [outdoors, asphalt]:
		paint.set_shader_parameter("lamps", map)
		paint.set_shader_parameter("lamp_uv", uv)


func set_night(on: bool) -> void:
	outdoors.set_shader_parameter("lamps_on", on)
	asphalt.set_shader_parameter("lamps_on", on)


func set_climate(season: String, mode: String) -> void:
	if season == _season and mode == _mode:
		return
	_season = season
	_mode = mode
	var rain := 1.0 if mode in ["storm", "hurricane"] else (.55 if mode == "rain" else 0.0)
	var snow := float(SNOW.get(mode, 0.0)) if season == "winter" else 0.0
	outdoors.set_shader_parameter("season", SEASONS.find(season))
	for paint: ShaderMaterial in [outdoors, roofs, asphalt]:
		paint.set_shader_parameter("rain", rain)
		paint.set_shader_parameter("snow", snow)
	for paint in _shingles:
		paint.set_shader_parameter("snow", snow)
		paint.set_shader_parameter("rain", rain)
	understory.set_climate(season, rain)
	if rain == 0.0 and snow == 0.0:
		set_wind(Vector2.ZERO)


func set_wind(wind: Vector2) -> void:
	if _wind == wind:
		return
	_wind = wind
	outdoors.set_shader_parameter("wind", wind)
	understory.paint.set_shader_parameter("wind", wind)


# The alpha byte is free in the opaque batches. All points of a tree
# share one autumn hue, even when its crown is built from several lobes.
# The three bands are broadleaf, bare in winter, and flowering fruit trees.
static func crown(key: int, bare := false, fruit := false) -> float:
	var band := .5 if fruit else (.25 if bare else 0.0)
	return band + .02 + .21 * posmod(key, 61) / 60.0
