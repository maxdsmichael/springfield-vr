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
var painted: Array[ShaderMaterial] = []   # cars and other things that stand out in it: whoever makes one adds its paint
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
	for paint: ShaderMaterial in _shingles + painted:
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
