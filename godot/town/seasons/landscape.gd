extends Node3D
## One outdoor paint per kind of surface, shared across the town. Builders borrow
## them before setup so a weather change never has to walk the streets again.
##
## The paints read one GroundState: wet, puddles, snow. A key press eases it along on a slow timer
## that stops once the town has settled. Everything else gets the settled town at once.

const UNDERSTORY := preload("res://town/seasons/landscape/understory.gd")
const FLORA := preload("res://town/flora/flora.gd")
const OUTDOORS := preload("res://town/seasons/landscape/outdoors.gdshader")
const COAT := preload("res://town/home/coat.gdshader")
const GroundState := preload("res://town/weather/ground_state.gd")
const Winter := preload("res://town/weather/winter.gd")
const Air := preload("res://town/weather/air.gd")
const Home := preload("res://town/home/home.gd")
const Garden := preload("res://town/home/garden.gd")
const SEASONS := ["summer", "spring", "autumn", "winter"]
const TICK := .1
# Nodes whose plain paints never heard of the weather: doors, parked cars, shop fronts, signs, letter boxes.
const PLAIN := ["Storefronts", "Entrances", "Tavern entrance", "Parking", "Street furniture",
		"Manor trim", "Town square", "Public services", "Architecture"]
const MELT := 6.0             # mm of rain an hour, a fifth of a storm: snow running off the roofs and lawns
const LAMP_REACH := 46.0

# The puddle map that everything outside the shaders reads: splashes, spray, marks. These are the numbers
# of puddle_at() and hollow_at() in weather/weathering.gdshaderinc, and of the calls to them in asphalt.gdshader
# (street) and outdoors.gdshader (walk, lawn, kerb). Whoever tunes one there has to tune it here.
const FLAT := Vector2(.010, .034)            # slope: level enough to hold water, and too steep for any
const LOW := Vector2(.012, .10)              # metres below the land around it: a hollow starts, and is full
const BED := Vector4(.047, .86, .139, .14)   # the noise: scale and share, coarse and fine
const BED_SHIFT := .37
const SHORE := Vector4(1.04, .70, .50, .5)   # dry, on the level, in a hollow, and how much thirst counts there
const STREET := Vector3(.07, .34, .4)        # thirst: anywhere, more on the crown, more in the gutter
const CROWN := Vector2(.2, 1.9)              # metres from the middle of the street
const GUTTER := Vector2(2.45, 3.0)
const MIDDLE := Vector2(.45, -.9)            # more thirst in the middle of a crossing, all of it from here inwards
const PAN := 3.05                            # beyond this lies the concrete gutter, which drains (roads.gd, LANE)
const PAVED := .06
const TURF := Vector4(.30, .24, .02, .10)    # thirst: a lawn, less in a hollow, which starts and is full
const SEAM := .45                            # how paved the edge of a walk is. The turf beside it is as wet
const KERB := Vector3(.30, 3.55, 4.15)       # water keeps off the edge of the walk
const CORNER := Vector3(.60, 6.2, 8.2)       # and off the ramps at a crossing
const BEND := 6.2                            # kerbs turn there about a point this far from both streets
const HOLLOWS := 2.0                         # metres to a pixel of that picture (terrain.gd, publish)
const OUTSKIRT := 5.0                        # and how many of those the hollows take to run out at the edge of town
const PUDDLE := .16                          # above the shore line, the middle of a big puddle

var outdoors := ShaderMaterial.new()
var roofs := ShaderMaterial.new()
var asphalt := ShaderMaterial.new()
var understory := UNDERSTORY.new()
var ground := GroundState.new()
var _jump := false      # time is being jumped ahead: the paints hear of the ground once, at the end
var _lying: Array = []  # what lay on the ground and on the cars when the film began (hold)
var winter := Winter.new()
var air := Air.new()
var _bare := true       # nothing wears its film
var _snowed := false    # and those that only carry snow do not wear theirs, either
var garden := Garden.new()    # 742's own trees and hedges
# calendar.gd sets this around a change that should take its time. The air is told too: snow that
# lies when the season changes stays, and thaws (lib/climate/climate.gd).
var easing := false:
	set(on):
		easing = on
		if _town:
			_town.weather.climate.eased = on
var props := {}         # each plain paint that was replaced -> its weatherproof twin
var _coated := {}       # what stands at 742 with a paint of its own -> the film of weather for it
var _on_glass := {}     # the paint of a car's windows -> the snow that lies on them
static var _behind: Shader
var _beads := ShaderMaterial.new()
var _glazing: ShaderMaterial
var _paints: Array[ShaderMaterial] = []
## Paints of other builders. Append one at any time: it is brought up to date at once by follow(), or
## with the next change of the weather.
var painted: Array[ShaderMaterial] = []
var _followed := 0             # how many of those are in _paints by now
var _told := {}                # what every paint heard last
var _shared := {}              # the pictures and maps that every paint reads
var _noise: Image              # the picture behind `blobs`, for puddle_at()
var _hollows: Image            # and the one behind `basins`
var _slabs: Image              # and behind `slabs`: 1 where the ground is paved, one cell to a metre
var _yard := {}         # the plain paints of 742's own yards -> their dry colour
var _blanket: Node3D            # the snow over 742's own yard (drive_snow.gd)
var _deep := 0.0                # how much town snow it stood for when it was last falling
var _wind := Vector2.ZERO
var _season := ""
var _mode := ""
var _town: Node
var _clock := Timer.new()
var trees := {}         # where the street trees stand, in 64 m cells: Vector4(x, y, z, crown height)
var _lamps := PackedVector3Array()
var _feeds := PackedInt32Array()    # and the building whose district feeds each
var _lamps_at := Vector3.INF
var _pools: ImageTexture        # the light under the street lamps, as a map
var _glow: Image                # the picture behind it
var _corner := Vector2.ZERO     # where on the ground it begins
var _baked := PackedByteArray()       # which of the lamps are in it
var _sockets := Timer.new()     # a power cut goes from block to block: wait until it is all round
var _low := Color.BLACK
var _high := Color.BLACK
var _drip_in := 0.0
var _kept := []


func _init() -> void:
	for paint: ShaderMaterial in [outdoors, roofs]:
		paint.shader = Stuff.version(OUTDOORS)
		_sow(paint)
	roofs.set_shader_parameter("roof_only", true)
	asphalt.shader = preload("res://town/asphalt.gdshader")


func _sow(paint: ShaderMaterial) -> void:
	Stuff.give(paint)
	paint.set_shader_parameter("turf", Stuff.kind("lawn"))
	paint.set_shader_parameter("slab", Stuff.kind("concrete"))


func setup(town: Node) -> void:
	_town = town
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

	var fall: Node3D = town.weather.fall
	var coat := _film()
	var little := _film()
	little.set_shader_parameter("heaped", .2)
	for thing in Home.coated(town.house):
		var size := (thing.global_transform * thing.get_aabb()).size
		_coated[thing] = little if size.y < 1.2 and maxf(size.x, size.z) < 3.0 else coat
	# The map of the roofs knows nothing as small as a barbecue, whose pan hangs under its bowl.
	var grill := town.house.get_node_or_null("back-yard/barbecue") as MeshInstance3D
	if grill in _coated:
		_coated[grill] = _film()
		_coated[grill].set_shader_parameter("heaped", .2)
		_coated[grill].set_shader_parameter("bowl", Vector2(.42, .50))
	# The two family cars carry their weather with them. A door has nothing on it for snow to lie on.
	for look: Array in [["front-porch/homers car", 1.05], ["garage/marges car", 2.05]]:      # and how far back its cabin goes
		var parked := town.house.get_node_or_null(look[0]) as MeshInstance3D
		if parked == null:
			continue
		_coat_car(parked, look[1])
		for part: MeshInstance3D in parked.find_children("moving car *", "MeshInstance3D", false, false) + [parked]:
			for pane: int in part.get_meta("glass_surfaces", []) if part in _coated else []:
				_on_glass[part.get_active_material(pane)] = _over_glass(_coated[part])
	_coated[town.get_node("Family sedan").find_child("Coachwork", true, false)] = _film(.80, Vector4(.95, -1.05, 1.05, 1.43))

	garden.plant(town)
	_weatherproof(town)
	add_child(winter)
	winter.setup(town)
	Home.icicles(winter, town.house)
	add_child(air)
	air.setup(town)
	_blanket = fall.drive
	# It has to melt with the rest of the town, after the flakes have stopped and gone.
	_blanket.reparent(self)
	_beads.shader = preload("res://town/weather/beads.gdshader")
	_glazing = town.shells.lights.glazing
	_paints = [outdoors, roofs, asphalt, winter.paint, air.splash, air.mist, _beads]
	for film: ShaderMaterial in _coated.values():
		if not film in _paints:
			_paints.append(film)
	for snow: ShaderMaterial in _on_glass.values():
		_paints.append(snow)
		_paints.append(snow.next_pass)
	for paint: ShaderMaterial in props.values():
		_paints.append(paint)
	var cover: RefCounted = town.weather.cover
	cover.publish()        # with the roofs the parks and the streets have put up
	_noise = _blobs()
	_hollows = _basins(town.terrain)
	_slabs = _paving(town.get_node("Roads/Walking paths"), town.get_node("Parks").ways, town.get_node("Gardens").pads)
	_shared = {
		"streets": axes, "street_count": count, "drifts": fall.drive.paint.get_shader_parameter("drifts"),
		"blobs": ImageTexture.create_from_image(_noise), "basins": ImageTexture.create_from_image(_hollows),
		"slabs": ImageTexture.create_from_image(_slabs), "heights": cover.texture,
		"field": Vector3(cover.origin.x, cover.origin.y, 1.0 / cover.span_m)}
	for key: String in _shared:
		_tell(key, _shared[key])
	_bake_lamps()
	for i in town.streets.lamp_globes.size():      # the parks and the valley have put theirs in already
		lamp(town.streets.lamp_globes[i], town.streets.lamp_sites[i])
	town.grid.power_changed.connect(func(_block: String, _on: bool) -> void:
		relight()
		_sockets.start())

	understory.name = "Under the trees"
	add_child(understory)
	trees = understory._sites.duplicate()
	understory.setup()
	_clock.wait_time = TICK
	_clock.timeout.connect(_tick)
	add_child(_clock)
	# The snow on the ground is as deep as the weather has made it (lib/climate/ground_cover.gd).
	ground.cover = town.weather.ground
	ground.cover.changed.connect(_cover_changed)
	_sockets.wait_time = .1
	_sockets.one_shot = true
	_sockets.timeout.connect(_bake_lamps)
	add_child(_sockets)
	town.weather.lightning_changed.connect(_flash)


# The car is shut at setup. Save each panel's place now so that the snow
# crosses the seams and the same patch travels with a lid when lifted.
func _coat_car(body: MeshInstance3D, back: float) -> void:
	var cabin := Vector4(.80, -.95, back, 1.30)
	if not Stuff.on():
		# The plain model has no material codes. Its glass is inside this box.
		cabin = Vector4(.85, -1.02, maxf(back, 1.57), 1.30)
	_coated[body] = _film(.70, cabin)
	for part: String in ["moving car hood", "moving car trunk", "moving car liftgate"]:
		var panel := body.get_node_or_null(part) as MeshInstance3D
		if panel:
			_coated[panel] = _film(.70, cabin, panel.transform)
	# Rain wets these two as it wets the town. Their snow is their own (lib/climate/car_shell.gd).
	for panel: MeshInstance3D in [body, body.get_node_or_null("moving car hood"), body.get_node_or_null("moving car trunk"), body.get_node_or_null("moving car liftgate")]:
		if panel:
			(_coated[panel] as ShaderMaterial).set_shader_parameter("own_snow", true)


func _film(belt := INF, cabin := Vector4.ZERO, closed := Transform3D.IDENTITY) -> ShaderMaterial:
	var film := ShaderMaterial.new()
	film.shader = COAT
	film.render_priority = 1
	if belt != INF:
		film.render_priority = -1   # what lies on the paint of a car is behind its windows. See _over_glass for those
		film.set_shader_parameter("car", true)
		film.set_shader_parameter("snow_only", Stuff.on())
		film.set_shader_parameter("closed_pose", closed)
		if Stuff.on():
			film.set_shader_parameter("glass_kind", int(Stuff.kind("glass")))
		film.set_shader_parameter("belt", belt)
		film.set_shader_parameter("cabin", cabin)
	return film


# A car's window is drawn after all that is seen through it, so the snow that lies on it comes last. From the other side it
# is one of the things seen through it, and comes before. By distance alone the two would change places with your view.
func _over_glass(film: ShaderMaterial) -> ShaderMaterial:
	var over: ShaderMaterial = film.duplicate()
	over.render_priority = 2
	var under: ShaderMaterial = film.duplicate()
	under.shader = behind()
	over.next_pass = under
	return over


# Made once. The warm-up in house.gd draws it, too.
static func behind() -> Shader:
	if _behind == null:
		_behind = Shader.new()
		_behind.code = COAT.code.replace("shader_type spatial;", "shader_type spatial;\n#define BEHIND").replace("cull_back", "cull_front")
	return _behind


# Smooth noise at one scale gives round shores. The house's drift pattern has fine octaves and
# would fray them.
func _blobs() -> Image:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = 742
	noise.frequency = .017
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	var picture := noise.get_seamless_image(256, 256)
	picture.generate_mipmaps()
	return picture


# How far each spot lies under the land around it: the ground, blurred, less the ground. With it goes the
# slope of the land, in green. All the country beyond the town reads the outermost cells, so those need a true
# slope of their own. And there the hollows run out, because the blur sees the land on one side only, and a bank
# that falls away from the town would pass for a hollow.
func _basins(land: RefCounted) -> Image:
	var picture: Image = land._picture.get_image()
	var size := picture.get_size()
	var wide := picture.duplicate() as Image
	wide.resize(size.x / 10, size.y / 10, Image.INTERPOLATE_TRILINEAR)
	wide.resize(size.x, size.y, Image.INTERPOLATE_CUBIC)
	var here := picture.get_data().to_float32_array()
	var around := wide.get_data().to_float32_array()
	var out := PackedFloat32Array()
	out.resize(here.size() * 2)
	for y in size.y:
		var north := mini(y, 1)
		var south := mini(size.y - 1 - y, 1)
		for x in size.x:
			var i := y * size.x + x
			var west := mini(x, 1)
			var east := mini(size.x - 1 - x, 1)
			var inside := mini(mini(x, size.x - 1 - x), mini(y, size.y - 1 - y))
			out[i * 2] = maxf(0.0, around[i] - here[i]) * smoothstep(0.0, OUTSKIRT, inside)
			out[i * 2 + 1] = Vector2((here[i + east] - here[i - west]) / (west + east),
					(here[i + size.x * south] - here[i - size.x * north]) / (north + south)).length() / HOLLOWS
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGF, out.to_byte_array())


# A plan of the pavement: turf drinks the rain, and concrete does not. Slabs are rectangles, and so is the
# box round each of their triangles. So are the pads behind the shops. The walks of the parks are lines, laid
# down as rows of discs. At one cell to a metre the edges are soft, so a puddle ends in a round shore a little
# way into the grass.
func _paving(walks: MeshInstance3D, parks: Dictionary, pads: Array[Rect2]) -> Image:
	var land: Rect2 = _town.terrain.LIMITS
	var plan := Image.create_empty(int(land.size.x) * 4, int(land.size.y) * 4, false, Image.FORMAT_R8)
	var arrays := walks.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, index.size(), 3):
		var k := index[i]
		if colours[k].a < .9 or normals[k].y < .9:
			continue
		var a := points[k]
		var b := points[index[i + 1]]
		var c := points[index[i + 2]]
		var low := (Vector2(minf(a.x, minf(b.x, c.x)), minf(a.z, minf(b.z, c.z))) - land.position) * 4.0
		var high := (Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.z, maxf(b.z, c.z))) - land.position) * 4.0
		var from := Vector2i((low - Vector2(.5, .5)).ceil())
		var to := Vector2i((high - Vector2(.5, .5)).ceil())
		if to.x > from.x and to.y > from.y:
			plan.fill_rect(Rect2i(from, to - from), Color.RED)
	for pad in pads:
		plan.fill_rect(Rect2i(Rect2((pad.position - land.position) * 4.0, pad.size * 4.0)), Color.RED)
	for park: Array in parks.values():
		for path: PackedVector3Array in park[1]:
			for i in path.size() - 1:
				for k in ceili(path[i].distance_to(path[i + 1]) / .4):
					_disc(plan, park[0], path[i].lerp(path[i + 1], k * .4 / path[i].distance_to(path[i + 1])) * Vector3(1, 1, .5))
		for place: Vector3 in park[2]:
			_disc(plan, park[0], place)
	plan.shrink_x2()
	plan.shrink_x2()
	# One bare cell all round, because whatever lies beyond the town reads the last one. That is also the
	# rectangle of the land's own picture (terrain.gd, publish), so the shader needs no other.
	var out := Image.create_empty(plan.get_width() + 2, plan.get_height() + 2, false, Image.FORMAT_R8)
	out.blit_rect(plan, Rect2i(Vector2i.ZERO, plan.get_size()), Vector2i.ONE)
	return out


# `place` is x, z and the radius, from the middle of its park.
func _disc(plan: Image, middle: Vector2, place: Vector3) -> void:
	var at: Vector2 = (middle + Vector2(place.x, place.y) - _town.terrain.LIMITS.position) * 4.0
	var r := place.z * 4.0
	for y in range(ceili(at.y - r - .5), floori(at.y + r - .5) + 1):
		var half := sqrt(maxf(r * r - pow(y + .5 - at.y, 2.0), 0.0))
		plan.fill_rect(Rect2i(roundi(at.x - half), y, roundi(half * 2.0), 1), Color.RED)


## How deep you would step into water at a world point: 0 is dry, 1 the middle of a big puddle. The same
## sum as in the shaders, so a splash lands where the drawn puddle is. Works without a frame of rendering.
func puddle_at(p: Vector3) -> float:
	if ground.pool <= 0.0:
		return 0.0
	var land: RefCounted = _town.terrain
	if not land.LIMITS.has_point(Vector2(p.x, p.z)) or absf(p.y - land.G - land.ground(p.x, p.z)) > .8 \
			or _town.weather.cover.under_roof(Vector3(p.x, p.y + .2, p.z)):
		return 0.0
	# Metres from the middle of the street. At a crossing it counts back from the round kerb, as in the shaders.
	var off := Vector2(absf(p.x - land.xs[land._nearest(land.xs, p.x)]), absf(p.z - land.zs[land._nearest(land.zs, p.z)]))
	var side := BEND - (Vector2.ONE * BEND - off).max(Vector2.ZERO).length()
	var road: bool = land.on_road(p.x, p.z)
	# On the edge of town the far gutter goes straight past the side streets.
	if road and (side > PAN or p.x < land.xs[0] - PAN or p.x > land.xs[-1] + PAN or p.z < land.zs[0] - PAN or p.z > land.zs[-1] + PAN):
		return 0.0
	var spot: Vector2 = (Vector2(p.x, p.z) - land.LIMITS.position) / HOLLOWS + Vector2(.5, .5)
	var hollow := _look_up(_hollows, spot, false)
	var thirst := PAVED
	if road:
		thirst = STREET.x + STREET.y * (1.0 - smoothstep(CROWN.x, CROWN.y, side)) + STREET.z * smoothstep(GUTTER.x, GUTTER.y, side) \
				+ MIDDLE.x * (1.0 - smoothstep(MIDDLE.y, 0.0, side))
	else:
		thirst = lerpf(TURF.x - TURF.y * smoothstep(TURF.z, TURF.w, hollow), PAVED,
				smoothstep(0.0, SEAM, _look_up(_slabs, Vector2(p.x, p.z) - land.LIMITS.position + Vector2.ONE, false)))
	var flat: float = 1.0 - smoothstep(FLAT.x, FLAT.y, land.gradient(p.x, p.z).length())
	var bed := _look_up(_noise, Vector2(p.x, p.z) * BED.x * _noise.get_width(), true) * BED.y \
			+ _look_up(_noise, (Vector2(p.z, p.x) * BED.z + Vector2.ONE * BED_SHIFT) * _noise.get_width(), true) * BED.w
	var level := lerpf(SHORE.y + thirst, SHORE.z + SHORE.w * thirst, smoothstep(LOW.x, LOW.y, hollow))
	var depth := bed - lerpf(SHORE.x, level, sqrt(ground.pool) * flat)
	if not road:
		depth -= maxf(CORNER.x * (1.0 - smoothstep(CORNER.y, CORNER.z, maxf(off.x, off.y))), KERB.x * (1.0 - smoothstep(KERB.y, KERB.z, side)))
	return clampf(depth / PUDDLE, 0.0, 1.0)


## Whether the ground beside the streets is paved, from 0 on turf to 1. It changes over the width of a tyre at the edge of
## a slab. The map of the slabs leaves out the walks round a corner.
func paved(x: float, z: float) -> float:
	var land: RefCounted = _town.terrain
	var off := maxf(absf(x - land.xs[land._nearest(land.xs, x)]), absf(z - land.zs[land._nearest(land.zs, z)]))
	return maxf(1.0 - smoothstep(BEND - .4, BEND - .2, off),
			smoothstep(.4, .6, _look_up(_slabs, Vector2(x, z) - land.LIMITS.position + Vector2.ONE, false)))


# What texture() answers, from the picture itself. `at` is in pixels.
static func _look_up(picture: Image, at: Vector2, tiled: bool) -> float:
	at -= Vector2(.5, .5)
	var from := Vector2i(at.floor())
	var part := at - at.floor()
	return lerpf(lerpf(_texel(picture, from, tiled), _texel(picture, from + Vector2i(1, 0), tiled), part.x),
			lerpf(_texel(picture, from + Vector2i(0, 1), tiled), _texel(picture, from + Vector2i(1, 1), tiled), part.x), part.y)


static func _texel(picture: Image, c: Vector2i, tiled: bool) -> float:
	c = Vector2i(posmod(c.x, picture.get_width()), posmod(c.y, picture.get_height())) if tiled \
			else c.clamp(Vector2i.ZERO, picture.get_size() - Vector2i.ONE)
	return picture.get_pixelv(c).r


# Once, at the end of the build: a plain vertex-coloured paint becomes one that gets wet and
# carries snow. Anything that glows, is see-through or has a picture on it is left alone.
func _weatherproof(town: Node) -> void:
	for place: String in PLAIN:
		var root := town.get_node_or_null(place)
		if root == null:
			continue
		for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if part.material_override:
				part.material_override = _twin(part.material_override)
			elif part.mesh:
				for i in part.mesh.get_surface_count():
					if part.get_surface_override_material(i):
						part.set_surface_override_material(i, _twin(part.get_surface_override_material(i)))
					elif part.mesh is ArrayMesh:
						part.mesh.surface_set_material(i, _twin(part.mesh.surface_get_material(i)))
	# 742's own yards are the house's paint. They only darken, all in one, with the lawns next door.
	for yard: String in town.house.layout.get("yards", {}):
		var root: Node = town.house.get_node_or_null(yard)
		if root == null:
			continue
		for part: MeshInstance3D in root.find_children("*StaticBatch*", "MeshInstance3D", true, false):
			for i in part.mesh.get_surface_count():
				var plain := part.get_active_material(i) as StandardMaterial3D
				if plain:
					_yard[plain] = plain.albedo_color


func _twin(paint: Material) -> Material:
	var plain := paint as StandardMaterial3D
	if plain == null or not plain.vertex_color_use_as_albedo or plain.emission_enabled or plain.next_pass \
			or plain.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or plain.albedo_texture \
			or plain.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or not plain.albedo_color.is_equal_approx(Color.WHITE):
		return paint
	if not props.has(plain):
		var twin := ShaderMaterial.new()
		twin.shader = Stuff.version(OUTDOORS)
		_sow(twin)
		twin.set_shader_parameter("roof_only", true)
		twin.set_shader_parameter("linear_paint", not plain.vertex_color_is_srgb)
		twin.set_shader_parameter("finish", plain.roughness)
		props[plain] = twin
	return props[plain]


# A metre per texel. The two post heights get separate channels because
# their reflections fall in different places. The same map lights the
# road and both sidewalks without adding a draw or a light per post.
# A power cut in one district takes its lamps out of the map. All of them at once would be a long
# frame, so only the patch round the lamps that changed is painted again.
func _bake_lamps() -> void:
	var globes: PackedVector3Array = _town.streets.lamp_globes
	# When lightning has taken out the whole town, `lamplight` keeps the map dark.
	if globes.is_empty() or not _town.weather.supplied:
		return
	if _glow == null:
		var bounds := Rect2(Vector2(globes[0].x, globes[0].z), Vector2.ZERO)
		for at in globes:
			bounds = bounds.expand(Vector2(at.x, at.z))
		bounds = bounds.grow(9.0)
		_corner = bounds.position
		_glow = Image.create_empty(ceili(bounds.size.x), ceili(bounds.size.y), false, Image.FORMAT_RG8)
		_baked.resize(globes.size())
	var field := _glow
	var patch := Rect2i()
	for i in globes.size():
		var on := int(_town.grid.has_power(_town.streets.lamp_sites[i]))
		if on != _baked[i]:
			_baked[i] = on
			patch = patch.merge(_pool(globes[i])) if patch.has_area() else _pool(globes[i])
	if not patch.has_area():
		return
	field.fill_rect(patch, Color.BLACK)
	for i in globes.size():
		# A pool that only reaches into the patch is painted over itself, which changes nothing.
		var at := globes[i]
		if not _baked[i] or not _pool(at).intersects(patch):
			continue
		var high: bool = at.y - _town.terrain.height(at.x, at.z) > 3.4
		var centre := Vector2(at.x, at.z) - _corner - Vector2(.5, .5)
		var mid := Vector2i(centre.round())
		for y in range(mid.y - 6, mid.y + 7):
			for x in range(mid.x - 6, mid.x + 7):
				var d := centre.distance_squared_to(Vector2(x, y))
				if d >= 36.0:
					continue
				var power := 1.0 - d / 36.0
				power *= power * power
				var pair := field.get_pixel(x, y)
				if high:
					pair.r = maxf(pair.r, power)
				else:
					pair.g = maxf(pair.g, power)
				field.set_pixel(x, y, pair)
	field.generate_mipmaps()
	if _pools:
		_pools.update(field)
		return
	_pools = ImageTexture.create_from_image(field)
	var uv := Vector4(_corner.x, _corner.y, 1.0 / field.get_width(), 1.0 / field.get_height())
	# Late additions to the street need the same pool of light across the join.
	_tell("lamps", _pools)
	_tell("lamp_uv", uv)


# The texels one lamp can light.
func _pool(at: Vector3) -> Rect2i:
	return Rect2i(Vector2i((Vector2(at.x, at.z) - _corner - Vector2(.5, .5)).round()) - Vector2i(6, 6), Vector2i(13, 13))


func set_night(share: float) -> void:
	_tell("lamplight", share)


# Dead leaves lie in the streets.
func littered() -> bool:
	return _season == "autumn"


func set_climate(season: String, mode: String) -> void:
	if season == _season and mode == _mode:
		return
	_season = season
	_mode = mode
	outdoors.set_shader_parameter("season", SEASONS.find(season))
	# Aim at the forecast. What the sky shows now may still be on its way there from the weather before.
	ground.aim(season, mode, _town.weather.OVERCAST[mode])
	if mode == "hurricane":
		ground.cloud = _town.weather.OVERCAST[mode]    # its bands of cloud keep their own time (weather.gd)
	if easing:
		_clock.start()
	else:
		ground.settle()
	_apply()
	if not (mode in GroundState.RAIN or mode in GroundState.SNOW):
		set_wind(Vector2.ZERO)


func finish() -> void:
	ground.settle()
	_apply()
	_town.squalls.arrive()
	# A dry scene in the film leaves the water in the town where it is.
	if ground.rain == 0.0 and _town.grid and _kept.is_empty():
		_town.grid.drain()


# Jump `seconds` ahead, for tests and pictures of a drying street. The air and all that it leaves on
# the ground, the houses and the cars go that far ahead too, at their own pace.
func pass_time(seconds: float) -> void:
	ground.advance(seconds, _wind)
	_jump = true
	var climate: Node = _town.weather.climate
	climate.advance(seconds * climate.PACE)
	_jump = false
	_apply()


# The family cars that keep their own snow and ice (lib/climate/car_shell.gd). Asked only as a film begins and ends.
func _weathered_cars() -> Array:
	return _town.house.behaviours.filter(func(b: Object) -> bool: return b.get("shell") != null)


# The true ground shows more snow or less, begins to thaw or stops, or its road has iced over.
func _cover_changed() -> void:
	ground.lie(ground.cover.look, ground.cover.thaw, ground.cover.ice)
	if _jump or ground.held:
		return
	if not ground.settled():
		_clock.start()      # a thaw wets the streets and fills the hollows
	_apply()


func _tick() -> void:
	if not ground.settled():
		ground.advance(TICK, _wind)
		_apply()
	elif ground.rain > 0.0 and _kept.is_empty():
		ground.advance(TICK, _wind)      # the wind goes on turning, and the rain with it
		_tell("soak", ground.soak)
	elif not (_town.lamps > 0.0 and ground.wet > 0.0):
		_clock.stop()
	var eye: Vector3 = _town.head.global_position
	if ground.wet > 0.0:
		lamps_near(eye)
	if ground.rain == 0.0 and (ground.wet > .12 or ground.slush > .2):
		_drip(eye)


# Eaves and trees go on dripping for as long as the street is wet, slower and slower.
func _drip(eye: Vector3) -> void:
	_drip_in -= TICK
	if _drip_in > 0.0:
		return
	_drip_in = randf_range(.35, 1.1) / maxf(.12, ground.wet)
	if _town.weather.cover.under_roof(eye):
		return
	var at := eye + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(1.4, 5.0)
	at.y = _town.terrain.G + _town.terrain.ground(at.x, at.z) + .05
	Sounds.play("rain_drip", at, lerpf(-19.0, -10.0, ground.wet), randf_range(.88, 1.12))


## Brings paints that were appended to `painted` since the last time up to date with all the others.
func follow() -> void:
	while _followed < painted.size():
		var paint := painted[_followed]
		_followed += 1
		if paint in _paints:
			continue
		for key: String in _told:
			paint.set_shader_parameter(key, _told[key])
		_paints.append(paint)


func _tell(key: String, value: Variant) -> void:
	follow()
	_told[key] = value
	for paint in _paints:
		paint.set_shader_parameter(key, value)


func _apply() -> void:
	for key: String in ["rain", "wet", "pool", "snow", "slush", "soak", "spell"]:
		_tell(key, ground.get(key))
	var bare := ground.wet == 0.0 and ground.snow == 0.0
	var snowed := ground.snow > 0.0
	if bare != _bare or snowed != _snowed:
		_bare = bare
		_snowed = snowed
		for thing: GeometryInstance3D in _coated:
			var film: ShaderMaterial = _coated[thing]
			thing.material_overlay = null if bare or not snowed and film.get_shader_parameter("snow_only") else film
		for pane: Material in _on_glass:
			pane.next_pass = _on_glass[pane] if snowed else null
		_town.get_node("Parks").picnic()
	understory.set_climate(_season, ground.rain)
	var damp := maxf(ground.rain, ground.wet * .5)
	# Leaves and reeds shed their snow first. The open ground keeps it longest.
	var perched := ground.snow * lerpf(1.0, smoothstep(.1, .6, ground.snow), ground.slush)
	FLORA.set_climate(SEASONS.find(_season), damp, perched)
	garden.paint.set_shader_parameter("season", SEASONS.find(_season))
	garden.paint.set_shader_parameter("rain", damp)
	garden.paint.set_shader_parameter("snow", perched)
	var dim := 1.0 - .16 * ground.wet
	for paint: StandardMaterial3D in _yard:
		var dry: Color = _yard[paint]
		paint.albedo_color = Color(dry.r * dim, dry.g * dim, dry.b * dim, dry.a)
		Stuff.follow(paint, paint.get_meta("lit", dry) * dim)
	winter.show_snow(ground.snow)
	_melt()
	var beads: Material = _beads if ground.wet > .35 and ground.snow == 0.0 else null
	if _glazing.next_pass != beads:
		_glazing.next_pass = beads
	_town.squalls.ground_changed(ground)
	var melt := MELT if ground.thawing() and _mode not in GroundState.SNOW else 0.0
	if melt != _town.weather.melt:
		_town.weather.melt = melt
		_town.weather.runoff.set_rain(_town.weather._rate())
		_town.run_off()
	if not _clock.is_stopped() or ground.rain > 0.0 or _town.lamps > 0.0 and ground.wet > 0.0:
		_clock.start()


func _melt() -> void:
	if _blanket.level > 0:
		_deep = ground.SNOW.get(_mode, 1.0)
	elif ground.snow > 0.0:
		_blanket.show()
		var depth: float = _blanket.DEPTH[2]
		_blanket.paint.set_shader_parameter("ceiling", depth)
		_blanket.paint.set_shader_parameter("fallen", depth)
	else:
		_blanket.hide()
	_blanket.paint.set_shader_parameter("share", clampf(ground.snow / maxf(_deep, .01), 0.0, 1.0))


# The sky the puddles mirror, from the same palette as the dome.
func sunlight(hour: float, overcast: float) -> void:
	var w := House.time_weights(hour)
	var dusk := clampf(w.y + w.z, 0.0, 1.0)
	var sum := maxf(w.x + dusk + w.w, .001)
	# The sunset covers the blue, as in the dome. Mixed evenly the two only make a chalky white.
	var glow := smoothstep(0.0, .55, dusk / sum)
	var rest := maxf(w.x + w.w, .001)
	var low := ((Color(.30, .58, .90) * w.x + Color(.050, .075, .19) * w.w) / rest).lerp(Color(.78, .30, .22), glow)
	var high := ((Color(.05, .24, .62) * w.x + Color(.008, .014, .055) * w.w) / rest).lerp(Color(.24, .08, .20), glow)
	var dim := (w.x + .5 * dusk + .10 * w.w) / sum
	var grey := smoothstep(.35, .8, overcast)      # under a rain cloud there is no sunset to mirror
	# By night the cloud keeps a little of the town's blue, or the puddles would look like oil.
	_low = low.lerp(Color(.155, .21, .30) * dim + Color(.012, .020, .060) * (w.w / sum), grey)
	_high = high.lerp(Color(.048, .075, .135) * dim + Color(.006, .010, .034) * (w.w / sum), grey)
	_mirror(0.0)
	var day := smoothstep(5.8, 7.4, hour) * (1.0 - smoothstep(17.3, 19.4, hour))
	_tell("daylight", day * (1.0 - overcast * .48))   # for lacquer that mirrors the sky
	var fair := (1.0 - smoothstep(.10, .60, overcast)) * w.x / sum
	_tell("shade", Vector3(.30 * fair, .35 + .65 * minf(1.0, _wind.length()), w.w / sum))
	relight()


# The lamps have come on, grown or gone out: find the ones in the wet ground again.
func relight() -> void:
	_lamps_at = Vector3.INF
	if _town.lamps == 0.0:
		var dark := PackedVector4Array()
		dark.resize(8)
		_tell("wet_lamps", dark)
	elif ground.wet > 0.0:
		lamps_near(_town.head.global_position)
		_clock.start()


func _mirror(flash: float) -> void:
	var light := Color(.30, .37, .70) * (flash * .55)
	var low := _low + light
	var high := _high + light * .5
	_tell("sky_low", Vector3(low.r, low.g, low.b))
	_tell("sky_high", Vector3(high.r, high.g, high.b))


func _flash(strength: float, _bearing: Vector2) -> void:
	_mirror(strength)


## Wet ground and the river show the reflection of a lamp in this list while its district has power.
func lamp(at: Vector3, site: int) -> void:
	_lamps.push_back(at)
	_feeds.push_back(site)


# Only eight lamps can shine in the water at once, so take the ones ahead of and beside you.
func lamps_near(eye: Vector3) -> void:
	if _town.lamps == 0.0 or eye.distance_squared_to(_lamps_at) < 1.0:
		return
	_lamps_at = eye
	var near := []
	for i in _lamps.size():
		var d := eye.distance_to(_lamps[i])
		if d < LAMP_REACH and _town.grid.has_power(_feeds[i]):
			near.append([d, _lamps[i]])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var lit := PackedVector4Array()
	lit.resize(8)
	for i in mini(8, near.size()):
		var at: Vector3 = near[i][1]
		lit[i] = Vector4(at.x, at.y, at.z, _town.lamps * (1.0 - smoothstep(LAMP_REACH * .7, LAMP_REACH, near[i][0])))
	_tell("wet_lamps", lit)


# The film shows the finished weather, whatever the streets were still doing, and gives them back.
func hold(on: bool) -> void:
	if on:
		_kept = ground.keep()
		# The film shows its own weather on the ground and on the cars, and gives back what lay there.
		_lying = [ground.cover.keep()]
		for car: Node in _weathered_cars():
			_lying.append(car.shell.keep())
		ground.held = true
		ground.settle()
	elif not _kept.is_empty():
		ground.restore(_kept)
		_kept = []
		ground.held = false
		ground.cover.restore(_lying[0])
		var cars := _weathered_cars()
		for i in mini(cars.size(), _lying.size() - 1):
			cars[i].shell.restore(_lying[i + 1])
		_lying = []
		ground.lie(ground.cover.look, ground.cover.thaw, ground.cover.ice)
		if not ground.settled():
			_clock.start()
	_lamps_at = Vector3.INF
	_apply()
	_town.squalls.hold(on)


func set_wind(wind: Vector2, blown := Vector2.INF) -> void:
	if _wind == wind:
		return
	_wind = wind
	outdoors.set_shader_parameter("wind", wind)
	if blown != Vector2.INF:
		outdoors.set_shader_parameter("blown", blown)
	understory.paint.set_shader_parameter("wind", wind)
	FLORA.set_wind(wind)
	garden.paint.set_shader_parameter("wind", wind)
	air.set_wind(wind)


# The alpha byte is free in the opaque batches. All points of a tree
# share one autumn hue, even when its crown is built from several lobes.
# The three bands are broadleaf, bare in winter, and flowering fruit trees.
static func crown(key: int, bare := false, fruit := false) -> float:
	var band := .5 if fruit else (.25 if bare else 0.0)
	return band + .02 + .21 * posmod(key, 61) / 60.0
