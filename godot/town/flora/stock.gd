## The plants themselves, grown once at boot and shared by every builder, and the two paints they wear.
## Builders use flora.gd.
extends RefCounted

const Growth := preload("res://town/flora/growth.gd")
const FOLIAGE := preload("res://town/flora/foliage.gdshader")
const BURNT := preload("res://town/flora/burnt_foliage.gdshader")
const VARIANTS := {
	oak = 3, maple = 2, poplar = 2, birch = 2, pine = 2, blossom = 2, willow = 1, cypress = 1,
	shrub = 2, bloom_shrub = 2, rose = 2, hedge = 1, topiary = 1,
	tulip = 3, daisy = 1, lavender = 1, tuft = 1, reeds = 1, leaves = 1,
	rose_bush = 1, climber = 1, drift = 2, plumes = 1, meadow = 2, lily = 1, magnolia = 1,
	board = 1, picket = 1, rail = 1, shed = 3, vegetables = 1,
}
# These are gone from sight long before a plain copy would be worth drawing.
const SMALL: Array[StringName] = [&"tulip", &"daisy", &"lavender", &"tuft", &"reeds", &"leaves"]
# Flowers and hedges that grow by the hundred change to the plain copy at half the distance.
const EARLY: Array[StringName] = [&"drift", &"meadow", &"lily", &"rose_bush", &"plumes", &"climber", &"hedge"]
# These lie so low that nobody misses their shadow. A climber's falls on the walk under its arch.
const LOW: Array[StringName] = [&"drift", &"meadow", &"lily", &"rose_bush", &"plumes"]
const DETAIL := 48.0     # a plant farther than this is its plain copy
const NEAR_CELL := 60.0
const FAR_CELL := 96.0     # larger squares are drawn whole into every shadow map. Smaller ones cost more in draws
const SMALL_REACH := 36.0

static var rooted := {}               # kind -> [foot, size, seed, full basis, drawn variant] for whoever lives on these plants
static var _plants := {}              # [kind, variant] -> what tree() answers, and the plain copy's arrays
static var close: ShaderMaterial     # one paint for every plant near you, one for the merged copies
static var afar: ShaderMaterial
static var burnt: Array[ShaderMaterial] = []     # one for each plant that has been near a fire
static var breezy: Array[ShaderMaterial] = []    # what else moves in this wind: the parks' swings and water


static func set_climate(season: int, rain: float, snow: float) -> void:
	paints()
	for paint: ShaderMaterial in [close, afar] + burnt:
		paint.set_shader_parameter("season", season)
		paint.set_shader_parameter("rain", rain)
		paint.set_shader_parameter("snow", snow)


static func set_wind(wind: Vector2) -> void:
	paints()
	close.set_shader_parameter("wind", wind)
	afar.set_shader_parameter("wind", wind)
	for paint in breezy + burnt:
		paint.set_shader_parameter("wind", wind)


static func paints() -> void:
	if close:
		return
	close = ShaderMaterial.new()
	close.shader = FOLIAGE
	close.set_shader_parameter("detail", DETAIL)
	afar = close.duplicate()
	afar.set_shader_parameter("merged", true)


# What a plant wears once it has caught. `traits`: its own number and swatch (Planter._traits).
static func burnt_paint(traits: Color) -> ShaderMaterial:
	paints()
	var paint: ShaderMaterial = close.duplicate()
	paint.shader = BURNT
	paint.set_shader_parameter("own", traits)
	burnt.append(paint)
	return paint


static func plant(kind: StringName, variant: int) -> Dictionary:
	if _plants.is_empty():
		_grow_all()
	return _plants[[kind, variant]]


# Shape everything once, at boot and on the worker threads, so nothing is ever grown during play.
static func _grow_all() -> void:
	var from := Time.get_ticks_msec()
	Growth.prepare()
	var jobs := []
	for kind: String in VARIANTS:
		for variant: int in VARIANTS[kind]:
			for fine: bool in [true, false]:
				if fine or StringName(kind) not in SMALL:
					jobs.append([StringName(kind), variant, fine, Growth.new()])
	var task := WorkerThreadPool.add_group_task(func(n: int) -> void:
		jobs[n][3].grow(jobs[n][0], jobs[n][1], jobs[n][2]), jobs.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	for job: Array in jobs:
		var grown: Growth = job[3]
		var key := [job[0], job[1]]
		if not _plants.has(key):
			_plants[key] = {}
		var plant: Dictionary = _plants[key]
		if not job[2]:
			plant.plain = [grown.points, grown.normals, grown.paints, grown.uv, grown.uv2, _as_points(grown.index)]
			continue
		plant.mesh = ArrayMesh.new()
		plant.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, grown.arrays())
		plant.mesh.resource_name = "%s %d" % key
		plant.trunk = grown.trunk
		plant.height = plant.mesh.get_aabb().end.y
		var round := 0.0
		for p in grown.points:
			round = maxf(round, Vector2(p.x, p.z).length_squared())
		plant.canopy = sqrt(round)
	print("FLORA READY | ", _plants.size(), " plants grown in ", Time.get_ticks_msec() - from, " ms")


# Three corner numbers of a triangle in one point. The engine can then shift a whole list of them at
# once, where a loop over two million corners would hold up the start.
static func _as_points(index: PackedInt32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, index.size(), 3):
		out.push_back(Vector3(index[i], index[i + 1], index[i + 2]))
	return out
