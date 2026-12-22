extends Node3D
## One outdoor paint per kind of surface, shared across the town. Builders borrow
## them before setup so a weather change never has to walk the streets again.
##
## The paints read one GroundState: wet, puddles, snow. A key press eases it along on a slow timer
## that stops once the town has settled. Everything else gets the settled town at once.

const UNDERSTORY := preload("res://town/seasons/landscape/understory.gd")
const FLORA := preload("res://town/flora/flora.gd")
const OUTDOORS := preload("res://town/seasons/landscape/outdoors.gdshader")
const GroundState := preload("res://town/weather/ground_state.gd")
const Winter := preload("res://town/weather/winter.gd")
const Air := preload("res://town/weather/air.gd")
const SEASONS := ["summer", "spring", "autumn", "winter"]
const TICK := .1
# Nodes whose plain paints never heard of the weather: doors, cars, shop fronts, signs, letter boxes.
const PLAIN := ["Storefronts", "Entrances", "Tavern entrance", "Parking", "Family sedan", "Street furniture",
		"Manor trim", "Town square", "Public services", "Architecture"]
const LAMP_REACH := 46.0
const MOONLIT := Color(.16, .19, .36)    # night snow, against the same snow by day

var outdoors := ShaderMaterial.new()
var roofs := ShaderMaterial.new()
var asphalt := ShaderMaterial.new()
var understory := UNDERSTORY.new()
var ground := GroundState.new()
var winter := Winter.new()
var air := Air.new()
var easing := false     # calendar.gd sets this around a change that should take its time
var props := {}         # each plain paint that was replaced -> its weatherproof twin
var _shingles: Array[ShaderMaterial] = []
var _beads := ShaderMaterial.new()
var _glazing: ShaderMaterial
var _paints: Array[ShaderMaterial] = []
var _yard := {}         # the plain paints of 742's own yards -> their dry colour
var _street: ShaderMaterial    # the wet film over 742's own piece of street
var _patches: Array[MeshInstance3D] = []
var _blanket: Node3D            # the snow over 742's own yard (drive_snow.gd)
var _deep := 0.0                # how much town snow it stood for when it was last falling
var _wind := Vector2.ZERO
var _season := ""
var _mode := ""
var _town: Node
var _clock := Timer.new()
var trees := {}         # where the street trees stand, in 64 m cells: Vector4(x, y, z, crown height)
var _lamps := PackedVector3Array()
var _lamps_at := Vector3.INF
var _night := false
var _low := Color.BLACK
var _high := Color.BLACK
var _drip_in := 0.0
var _kept := []


func _init() -> void:
	outdoors.shader = OUTDOORS
	roofs.shader = OUTDOORS
	roofs.set_shader_parameter("roof_only", true)
	asphalt.shader = preload("res://town/asphalt.gdshader")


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
	_bake_lamps(town.streets.lamp_globes)

	# Share the house's mipmapped drift pattern. Its shovel grid extends
	# to the horizon in house mode, but here other blocks own that ground.
	var fall: Node3D = town.weather.fall
	var blanket: ShaderMaterial = fall.drive.paint
	var plot: AABB = fall.drive.bounds
	# Number 742's own piece of street runs on to x = 18, where roads.gd takes over. Its yard stops sooner.
	blanket.set_shader_parameter("town_bounds", Vector4(plot.position.x, plot.position.z, maxf(plot.end.x, 18.0), plot.end.z))
	blanket.set_shader_parameter("street", town.lots[town.index.home].street)
	for roof: Dictionary in town.house.layout.get("roofs", []):
		var top := town.house.get_node_or_null(roof.room + "/" + roof.name) as MeshInstance3D
		if top and top.get_surface_override_material_count() > 0:
			var paint := top.get_surface_override_material(0) as ShaderMaterial
			if paint and paint.shader == preload("res://shaders/pc_roof.gdshader"):
				_shingles.append(paint)

	_weatherproof(town)
	add_child(winter)
	winter.setup(town)
	add_child(air)
	air.setup(town)
	_blanket = fall.drive
	# It has to melt with the rest of the town, after the flakes have stopped and gone.
	_blanket.reparent(self)
	_street = fall.paving
	_street.set_shader_parameter("town", true)
	_patches = fall.patches
	for patch in _patches:
		# Puddles outlast the rain, so they cannot hang under the falling drops.
		patch.reparent(self)
	_beads.shader = preload("res://town/weather/beads.gdshader")
	_glazing = town.shells.lights.glazing
	_paints = [outdoors, roofs, asphalt, _street, winter.paint, air.splash, air.mist, _beads]
	for paint: ShaderMaterial in props.values():
		_paints.append(paint)
	var cover: RefCounted = town.weather.cover
	var shared := {
		"streets": axes, "street_count": count, "drifts": blanket.get_shader_parameter("drifts"),
		"blobs": _blobs(), "basins": _basins(town.terrain), "heights": cover.texture,
		"field": Vector3(cover.origin.x, cover.origin.y, 1.0 / cover.span_m)}
	blanket.set_shader_parameter("blobs", shared.blobs)
	for paint in _paints:
		for key: String in shared:
			paint.set_shader_parameter(key, shared[key])
	_lamps = town.streets.lamp_globes

	understory.name = "Under the trees"
	add_child(understory)
	trees = understory._sites.duplicate()
	understory.setup()
	_clock.wait_time = TICK
	_clock.timeout.connect(_tick)
	add_child(_clock)
	town.weather.lightning_changed.connect(_flash)


# Smooth noise at one scale gives round shores. The house's drift pattern has fine octaves and
# would fray them.
func _blobs() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = 742
	noise.frequency = .017
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	var picture := noise.get_seamless_image(256, 256)
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)


# How far each spot lies under the land around it: the ground, blurred, less the ground.
func _basins(land: RefCounted) -> ImageTexture:
	var picture: Image = land._picture.get_image()
	var size := picture.get_size()
	var wide := picture.duplicate() as Image
	wide.resize(size.x / 10, size.y / 10, Image.INTERPOLATE_TRILINEAR)
	wide.resize(size.x, size.y, Image.INTERPOLATE_CUBIC)
	var here := picture.get_data().to_float32_array()
	var around := wide.get_data().to_float32_array()
	for i in here.size():
		here[i] = maxf(0.0, around[i] - here[i])
	return ImageTexture.create_from_image(
			Image.create_from_data(size.x, size.y, false, Image.FORMAT_RF, here.to_byte_array()))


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
		twin.shader = OUTDOORS
		twin.set_shader_parameter("roof_only", true)
		twin.set_shader_parameter("linear_paint", not plain.vertex_color_is_srgb)
		twin.set_shader_parameter("finish", plain.roughness)
		props[plain] = twin
	return props[plain]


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
		var high: bool = at.y - _town.terrain.height(at.x, at.z) > 3.4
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
				if high:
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
	outdoors.set_shader_parameter("season", SEASONS.find(season))
	ground.aim(season, mode, _town.house.overcast)
	if mode == "hurricane":
		ground.cloud = _town.house.overcast    # its bands of cloud keep their own time (weather.gd)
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


# Jump `seconds` ahead, for tests and pictures of a drying street.
func pass_time(seconds: float) -> void:
	ground.advance(seconds)
	_apply()


func _tick() -> void:
	if not ground.settled():
		ground.advance(TICK)
		_apply()
	elif not (_night and ground.wet > 0.0):
		_clock.stop()
	var eye: Vector3 = _town.head.global_position
	if _night and ground.wet > 0.0:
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


func _apply() -> void:
	for paint in _paints:
		paint.set_shader_parameter("rain", ground.rain)
		paint.set_shader_parameter("wet", ground.wet)
		paint.set_shader_parameter("pool", ground.pool)
		paint.set_shader_parameter("snow", ground.snow)
		paint.set_shader_parameter("slush", ground.slush)
	for paint in _shingles:
		paint.set_shader_parameter("snow", ground.snow)
		paint.set_shader_parameter("rain", maxf(ground.rain, ground.wet * .5))
	understory.set_climate(_season, ground.rain)
	FLORA.set_climate(SEASONS.find(_season), maxf(ground.rain, ground.wet * .5), ground.snow)
	var dim := 1.0 - .16 * ground.wet
	for paint: StandardMaterial3D in _yard:
		var dry: Color = _yard[paint]
		paint.albedo_color = Color(dry.r * dim, dry.g * dim, dry.b * dim, dry.a)
	for patch in _patches:
		patch.visible = ground.wet > 0.0 and ground.snow < .2
	winter.show_snow(ground.snow)
	_melt()
	var beads: Material = _beads if ground.wet > .35 and ground.snow == 0.0 else null
	if _glazing.next_pass != beads:
		_glazing.next_pass = beads
	_town.squalls.ground_changed(ground)
	if not _clock.is_stopped() or _night and ground.wet > 0.0:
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
	_blanket.paint.set_shader_parameter("town_snow", ground.snow)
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
	var grey := smoothstep(.35, 1.0, overcast)
	# By night the cloud keeps a little of the town's blue, or the puddles would look like oil.
	_low = low.lerp(Color(.155, .21, .30) * dim + Color(.012, .020, .060) * (w.w / sum), grey)
	_high = high.lerp(Color(.048, .075, .135) * dim + Color(.006, .010, .034) * (w.w / sum), grey)
	_mirror(0.0)
	_blanket.paint.set_shader_parameter("gloom", smoothstep(.72, .96, overcast))
	# The town falls dark faster than that paint's own light (precipitation.gd), so divide the one by the other.
	var day := smoothstep(5.8, 7.4, hour) * (1.0 - smoothstep(17.3, 19.4, hour))
	var own := .52 + .48 * smoothstep(4.8, 7.5, hour) * (1.0 - smoothstep(17.5, 20.0, hour))
	var blue := MOONLIT.lerp(Color.WHITE, pow(day, 1.6)) / (own * own)
	_blanket.paint.set_shader_parameter("moonlit", Vector3(blue.r, blue.g, blue.b))
	_night = w.w > .5 or dusk > .6
	var fair := (1.0 - smoothstep(.10, .60, overcast)) * w.x / sum
	for paint in _paints:
		paint.set_shader_parameter("shade", Vector3(.30 * fair, .35 + .65 * minf(1.0, _wind.length()), 0))
	if _night and ground.wet > 0.0:
		_lamps_at = Vector3.INF
		lamps_near(_town.head.global_position)
		_clock.start()
	elif not _night:
		_lamps_at = Vector3.INF
		var dark := PackedVector4Array()
		dark.resize(8)
		for paint in _paints:
			paint.set_shader_parameter("wet_lamps", dark)


func _mirror(flash: float) -> void:
	var light := Color(.56, .65, .86) * (flash * .9)
	var low := _low + light
	var high := _high + light * .5
	for paint in _paints:
		paint.set_shader_parameter("sky_low", Vector3(low.r, low.g, low.b))
		paint.set_shader_parameter("sky_high", Vector3(high.r, high.g, high.b))


func _flash(strength: float, _bearing: Vector2) -> void:
	_mirror(strength)


# Only eight lamps can shine in the water at once, so take the ones ahead of and beside you.
func lamps_near(eye: Vector3) -> void:
	if not _night or eye.distance_squared_to(_lamps_at) < 1.0:
		return
	_lamps_at = eye
	var near := []
	for lamp in _lamps:
		var d := eye.distance_to(lamp)
		if d < LAMP_REACH:
			near.append([d, lamp])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var lit := PackedVector4Array()
	lit.resize(8)
	for i in mini(8, near.size()):
		var at: Vector3 = near[i][1]
		lit[i] = Vector4(at.x, at.y, at.z, 1.0 - smoothstep(LAMP_REACH * .7, LAMP_REACH, near[i][0]))
	for paint in _paints:
		paint.set_shader_parameter("wet_lamps", lit)


# The film shows the finished weather, whatever the streets were still doing, and gives them back.
func hold(on: bool) -> void:
	if on:
		_kept = ground.keep()
		ground.settle()
	elif not _kept.is_empty():
		ground.restore(_kept)
		_kept = []
		if not ground.settled():
			_clock.start()
	_lamps_at = Vector3.INF
	_apply()


func set_wind(wind: Vector2, blown := Vector2.INF) -> void:
	if _wind == wind:
		return
	_wind = wind
	outdoors.set_shader_parameter("wind", wind)
	if blown != Vector2.INF:
		outdoors.set_shader_parameter("blown", blown)
	understory.paint.set_shader_parameter("wind", wind)
	FLORA.set_wind(wind)


# The alpha byte is free in the opaque batches. All points of a tree
# share one autumn hue, even when its crown is built from several lobes.
# The three bands are broadleaf, bare in winter, and flowering fruit trees.
static func crown(key: int, bare := false, fruit := false) -> float:
	var band := .5 if fruit else (.25 if bare else 0.0)
	return band + .02 + .21 * posmod(key, 61) / 60.0
