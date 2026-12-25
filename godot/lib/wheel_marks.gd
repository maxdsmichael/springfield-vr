# What wheels do to the ground, for every wheel there is: the cars, the bicycle and the skateboards, in
# play and in the opening. Snow takes a rut and gives powder, standing water splashes, a wet street sprays,
# a locked wheel raises dust from a dry one, and in autumn the leaves in the street fly up.
#
# Whoever owns a wheel calls roll() with the point where it touches the ground. The tracks, the spray and
# the wings of water are one draw each. A mark is written once, with the moment it was made, and its shader does the
# rest, so nothing here runs while no wheel turns. The film has a copy of its own (town/opening/director.gd):
# it rolls every wheel through its shots before the first frame, then shows the marks at any moment.
extends Node3D

enum { DROP, CLOD, MIST, POWDER, DUST, SHEET, LEAF }   # the order of PAINT in shaders/wheel_spray.gdshader
const LAYER := 1 << 15    # their drawing layer: the shade under a car leaves it out (lib/car_shade.gd)
const RAIN := {"rain": .55, "storm": 1.0, "hurricane": 1.0}
const SNOW := {"flurries": .26, "snow": .72, "blizzard": .94, "snowed_in": 1.0}   # as town/weather/ground_state.gd
const REFILL := {"flurries": 900.0, "snow": 420.0, "blizzard": 110.0, "snowed_in": 420.0}   # seconds until new snow has filled a track
const JUMP := 1.6         # metres: a wheel that moved further since its last call was put there
const BRAKED := 5.6       # metres a second, each second: braking harder than this scuffs the tyre
const LOCKED := 8.0       # and harder than this it slides
const SMOKES := 4.0       # metres it slides until it smokes in full
const ROAD := .009        # metres the town's streets are drawn above its ground (town/roads.gd), and a hair more
const WALK := .019        # and its walks and kerbs
const PUDDLE := .05       # deeper than this, water is thrown and heard
const LOW := .35          # how high water flies on the side of a tyre where its car is, against the other side
const SHED := 200         # tracks that go at once when there is no room for more: the oldest
const LONG := 3.2         # metres of puddle for one wing of water. A longer puddle gets one after another
const RING := .34         # seconds a ring stays where a drop has landed (shaders/wheel_spray.gdshader)
const FALL := 9.81

class Trail:
	var at := Vector3.INF
	var metres := 0.0      # since it touched down
	var speed := 0.0
	var slid := 0.0        # metres, since the tyre locked
	var owed := 0.0        # parts of a speck not thrown yet
	var leaves := 0.0      # and of a leaf
	var pooled := false
	var when := 0.0        # the moment it was here
	var heave := 0.0       # how fast it threw water up here, metres a second
	var inner := 0.0       # on which side the rest of the car is: 1 right, -1 left, 0 none
	var wing := -1         # the first of the two wings of water it is throwing up now
	var root := Vector3.ZERO   # where they began, when, how fast the highest water leaves, and their own number
	var began := 0.0
	var reach := 0.0
	var number := 0.0

var mode := "clear"        # the forecast. In the house app it decides what the ground is
var laid := 0              # tracks laid since the last clear
var splashes: Array[Array] = []   # in the film: when, where, how loud and how high each puddle was hit (opening/ambience.gd)
var _app: Node
var _town: Node3D          # the town's weather on the ground, if this is the town (town/seasons/landscape.gd)
var _land: RefCounted      # and its hills
var _drive: Node           # the snow on the plot at home, with its real depth (lib/drive_snow.gd)
var _pools: Image          # the noise behind the drifts and the puddles there (shaders/rain_paving.gdshader)
var _paving: Array[Rect2] = []   # the flat paving there that shows puddles
var _dug_marks := {}       # half-metre cell at home -> the tracks in it, for when their snow is dug away
var _cells := {}           # track -> its cell
var _held := 0.0           # when the game was paused
var _film := false
var _now := 0.0
var _base := 0.0
var _trails := {}
var _tracks := MultiMeshInstance3D.new()
var _spray := MultiMeshInstance3D.new()
var _wings := MultiMeshInstance3D.new()
var _track_paint := ShaderMaterial.new()
var _spray_paint := ShaderMaterial.new()
var _wing_paint := ShaderMaterial.new()
var _blank := PackedFloat32Array()
var _top := 0              # track n lies at _top - n
var _next_speck := 0
var _next_wing := 0
var _full := 0.0           # how much snow has fallen since the last clear, in whole tracks filled
var _since := 0.0          # up to this moment
var _snow_end := 0.0       # when the last track in snow is full, in the same measure
var _wet_end := 0.0        # when the last one in water has closed
var _spray_end := 0.0
var _wing_end := 0.0
var _fade := Timer.new()
var _chance := RandomNumberGenerator.new()
static var _soft: Shader
static var _noises: Array[Texture2D] = []   # what tears the water: the game and the film share them
var _sky := PhysicsRayQueryParameters3D.new()


func setup(app: Node, film := false) -> void:
	_film = film
	_app = app
	if "landscape" in app:
		_town = app.landscape
		_land = app.terrain
		_town.painted.append_array([_track_paint, _wing_paint])
	_drive = app.weather.fall.drive
	for pair: Array in app.house.layout.get("paving", []):
		_paving.append(Rect2(pair[0][0], pair[0][2], pair[1][0] - pair[0][0], pair[1][2] - pair[0][2]))
	var drifts: Texture2D = _drive.paint.get_shader_parameter("drifts")
	if drifts:
		_pools = drifts.get_image()   # now, at load: reading a picture back is a stall
	_draws()
	_sky.collision_mask = Layers.WORLD
	add_child(_fade)
	_fade.wait_time = 2.0
	_fade.timeout.connect(_process.bind(0.0))
	set_process(false)
	clear()
	if not film:
		app.weather.cloud_cover_changed.connect(_weather.bind(app.weather))
		app.house.tidying.connect(clear)
		_drive.cut.connect(_dug)
		_drive.fell.connect(func(deep: float) -> void: _track_paint.set_shader_parameter("fallen", deep))
		_weather(app.weather)
		if _town:
			var steps := preload("res://lib/snow_steps.gd").new()
			add_child(steps)
			steps.setup(app, self)


func _draws() -> void:
	# On the ground, over its puddles and under everything else that is see-through.
	_track_paint.render_priority = -1
	_track_paint.shader = preload("res://shaders/wheel_track.gdshader")
	_spray_paint.shader = spray()
	_wing_paint.shader = preload("res://shaders/wheel_splash.gdshader")
	if _noises.is_empty():
		_noises = [_noise(FastNoiseLite.TYPE_CELLULAR), _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH)]
	_wing_paint.set_shader_parameter("cells", _noises[0])
	_wing_paint.set_shader_parameter("waves", _noises[1])
	_batch(_tracks, _track_paint, 3000 if _film else 1600, Vector2(2, 1))
	_blank.resize(_tracks.multimesh.instance_count * 12)
	_batch(_spray, _spray_paint, 9000 if _film else 1200, Vector2(2, 2))
	_batch(_wings, _wing_paint, 160 if _film else 64, Vector2(2, 2))
	_wings.multimesh.mesh.subdivide_width = 39 if Settings.pc_detail else 11
	_wings.multimesh.mesh.subdivide_depth = 13 if Settings.pc_detail else 5
	# Written once, or the first mark in play would read them all back from the graphics card.
	for batch: MultiMeshInstance3D in [_tracks, _wings]:
		batch.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


# On the PC a puff thins out near what is behind it. The depth it looks up is not free on the Quest.
static func spray() -> Shader:
	var plain: Shader = preload("res://shaders/wheel_spray.gdshader")
	if not Settings.pc_detail:
		return plain
	if _soft == null:
		_soft = Shader.new()
		_soft.code = "#define SOFT\n" + plain.code
	return _soft


# Sixteen cells of noise. The cellular one tells how far it is to the nearest of many scattered points: holes that grow
# round such points tear a sheet of water into threads.
static func _noise(kind: FastNoiseLite.NoiseType) -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = kind
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = 16.0 / 512.0
	var picture := noise.get_image(512, 512)
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)


func _batch(on: MultiMeshInstance3D, paint: Material, count: int, size: Vector2) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = quad
	batch.instance_count = count
	batch.visible_instance_count = 0
	on.multimesh = batch
	on.material_override = paint
	on.custom_aabb = AABB(Vector3.ONE * -2000, Vector3.ONE * 4000)   # the shader places them, all over town
	on.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.layers = LAYER
	on.set_meta("no_ink", true)
	add_child(on)


# While the town soaks, thaws or drifts over, its tracks go with their snow. A change that arrives finished
# finds clean ground, and so does one that lays the blanket at home afresh.
func _weather(weather: Node) -> void:
	if weather.mode == mode:
		return
	_now = Time.get_ticks_msec() * .001 - _base
	_full = _filled()
	_since = _now
	var stay: bool = _town and _town.easing and not "snowed_in" in [mode, weather.mode]
	mode = weather.mode
	if not stay:
		clear()


# How much new snow has fallen by now, in whole tracks filled.
func _filled() -> float:
	return _now * 1e-6 if _film else _full + (_now - _since) / REFILL.get(mode, INF)


func clear() -> void:
	_trails.clear()
	_dug_marks.clear()
	_cells.clear()
	_chance.seed = 742
	laid = 0
	splashes.clear()
	_next_speck = 0
	_next_wing = 0
	_full = 0.0
	_since = 0.0
	_now = 0.0
	_snow_end = 0.0
	_wet_end = 0.0
	_spray_end = 0.0
	_wing_end = 0.0
	_base = Time.get_ticks_msec() * .001
	_spray.multimesh.visible_instance_count = 0
	_spray.hide()
	_wings.multimesh.visible_instance_count = 0
	_wings.hide()
	_tracks.multimesh.visible_instance_count = 0
	_tracks.hide()
	_fade.stop()
	set_process(false)


# The film's moment. Marks made later are not drawn yet.
func show_at(seconds: float) -> void:
	_now = seconds
	_track_paint.set_shader_parameter("clock", seconds)
	_track_paint.set_shader_parameter("filled", _filled())
	var air := get_world_3d().environment if is_inside_tree() else null
	_track_paint.set_shader_parameter("haze", air.fog_density if air and air.fog_enabled else 0.0)
	_spray_paint.set_shader_parameter("clock", seconds)
	_wing_paint.set_shader_parameter("clock", seconds)


func _notification(what: int) -> void:   # the film pauses the game: the marks wait for it
	if what == NOTIFICATION_PAUSED:
		_held = Time.get_ticks_msec() * .001
	elif what == NOTIFICATION_UNPAUSED:
		_base += Time.get_ticks_msec() * .001 - _held


func _process(_dt: float) -> void:
	show_at(Time.get_ticks_msec() * .001 - _base)
	_spray.visible = _now < _spray_end
	_wings.visible = _now < _wing_end
	_tracks.visible = _now < _wet_end or _filled() < _snow_end and (not _town or _town.ground.snow > 0)
	set_process(_spray.visible)
	if not _spray.visible and _tracks.visible:
		if _fade.is_stopped():
			_fade.start()   # snow fills a track over minutes: a look now and then is enough
	else:
		_fade.stop()
	if not _film and not _spray.visible and not _tracks.visible:
		clear()   # nothing is left to see, and it must not come back with the next snow


# How deep the snow is at a point on the ground, from none to the most there is.
func snow_at(p: Vector3) -> float:
	var most: float = _town.ground.snow if _town else SNOW.get(mode, 0.0)
	if most == 0 or (not _film and _app.weather.cover.under_roof(p + Vector3.UP * .25)):
		return 0.0
	if _at_home(p):
		return most * _drive.left(p) if _town else clampf(_drive.depth(p) / .04, 0, 1)
	return most


## 0 to 1: how much of the road hard ice covers. A wet road that froze over (lib/climate/ground_cover.gd).
func iced() -> float:
	return _town.ground.ice if _town else 0.0


# How wet the ground is, from dry to a downpour. In town it stays wet for a while after the rain.
func _damp() -> float:
	return maxf(_town.ground.rain, _town.ground.wet * .5) if _town else RAIN.get(mode, 0.0)


# How deep the water stands at a point on wet ground, from none to the middle of a puddle. The town knows. In
# the house app this repeats the pattern of shaders/rain_paving.gdshader, on the flat paving that wears it.
func puddle_at(p: Vector3) -> float:
	if _town:
		return _town.puddle_at(p)
	var m := Vector2(p.x, p.z)
	for slab in _paving:
		if slab.has_point(m):
			return smoothstep(.55, .66, _drift(m * Vector2(.104, .134)))
	return 0.0


func _at_home(p: Vector3) -> bool:
	var plot: AABB = _drive.bounds
	return p.x > plot.position.x and p.x < plot.end.x and p.z > plot.position.z and p.z < plot.end.z


func _drift(at: Vector2) -> float:
	var size := _pools.get_width()
	return _pools.get_pixel(int(fposmod(at.x, 1.0) * size), int(fposmod(at.y, 1.0) * size)).r


# How high a mark lies: on the ground as it is drawn, or on the snow at home, which has a real height
# (shaders/snow_ground.gdshader, and town/home/snow.gdshader in the town).
func _surface(p: Vector3, snow: float) -> float:
	var high := p.y
	if _land:
		var road: bool = _land.on_road(p.x, p.z)
		var paved: float = _land.G + _land.ground(p.x, p.z) + (ROAD if road else WALK)
		if absf(paved - high) < .16:   # not up on a deck or down in a cellar
			high = paved if road else maxf(high, paved)   # a tyre may bridge the gutter
	if snow > .02 and _at_home(p):
		var deep: float = _drive.heap(p)
		high = maxf(high, _drive.ground_at(p)) + .0025 + deep + minf(deep, .15) * (_drift(Vector2(p.x * .057, p.z * .081)) - .5) * .24
	return high


# A shovel, a hand or the blower has been here: the tracks go with the snow.
func _dug(p: Vector3, radius: float) -> void:
	if _dug_marks.is_empty():
		return
	var reach := Vector2.ONE * (radius + .1)
	var low := _cell(Vector2(p.x, p.z) - reach)
	var high := _cell(Vector2(p.x, p.z) + reach)
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var here: Dictionary = _dug_marks.get(Vector2i(x, z), {})
			for i: int in here.keys():
				if here[i].distance_to(Vector2(p.x, p.z)) < reach.x:
					_tracks.multimesh.set_instance_transform(_top - i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
					_forget_cell(i)


static func _cell(at: Vector2) -> Vector2i:
	return Vector2i((at * 2.0).floor())


func _forget_cell(track: int) -> void:
	if _cells.has(track):
		var cell: Vector2i = _cells[track]
		_cells.erase(track)
		_dug_marks[cell].erase(track)
		if _dug_marks[cell].is_empty():
			_dug_marks.erase(cell)


# A cut in the film: every wheel starts afresh.
func forget() -> void:
	_trails.clear()


# The wheel has left the ground.
func lift(wheel: int) -> void:
	if _trails.has(wheel):
		_trails[wheel].at = Vector3.INF


# A wheel on the ground: `at` is its lowest point, `width` its tyre's, `speed` in metres a second. Call it
# as the wheel travels. `slip` is how much it slides, from 0 to 1. In the film `brakes` finds hard braking
# from the speeds. The car you drive says so itself, and a hand that stops a skateboard locks no wheel.
func roll(wheel: int, at: Vector3, width: float, speed: float, slip := 0.0, brakes := false) -> void:
	if _drive == null:   # a bench with no weather
		return
	var trail: Trail = _trails.get(wheel)
	if trail == null:
		trail = Trail.new()
		_trails[wheel] = trail
	var along := at - trail.at
	if not at.is_finite() or not along.is_finite() or along.length() > JUMP:
		trail.at = at
		trail.metres = 0.0
		trail.speed = absf(speed)
		trail.heave = 0.0
		trail.wing = -1
		trail.pooled = true   # it did not drive into this water: no splash for being put there
		return
	var gap := along.length()
	speed = absf(speed)
	if gap < clampf(width * 1.6, .06, .30):
		if speed == 0:
			trail.speed = 0.0   # it stopped here: pulling away is not braking
		return
	if brakes and trail.speed > 1.5:
		var hard := (trail.speed * trail.speed - speed * speed) / (2.0 * gap)
		slip = maxf(slip, .55 if hard > LOCKED else (.2 if hard > BRAKED else 0.0))
	trail.slid = trail.slid + gap if slip > .5 else 0.0
	if slip > .5:   # rubber smokes when it is hot
		slip *= lerpf(.35, 1.0, minf(trail.slid / SMOKES, 1.0))
	var from := trail.at
	trail.at = at
	trail.speed = speed
	var rain := _damp()
	var snow := snow_at(at)
	if (rain > 0 or snow > 0) and not _film and _covered(at):
		rain = 0.0
		snow = 0.0
	var pool := puddle_at(at) if rain > 0 else 0.0
	if not _film:
		_now = Time.get_ticks_msec() * .001 - _base
	var rise := Vector3.UP * (_surface(at, snow) - at.y) if snow > .02 or rain > 0 else Vector3.ZERO
	if snow > .02:
		_mark(trail.metres, from + rise, at + rise, width, snow)
	elif rain > 0:
		_mark(trail.metres, from + rise, at + rise, width, -minf(1.0, rain * (.45 + pool)))
	trail.metres += gap
	var slush: bool = _town and _town.ground.slush > .5   # old snow that melts flies as water
	if slush or snow <= .02:
		if width > .1:
			_splash(trail, from + rise, at + rise, along / gap, width, speed, pool)
		else:
			_curtain(trail, from + rise, at + rise, along / gap, width, speed, pool)
	trail.when = _now
	_throw(trail, from + rise, at + rise, along / gap, width, speed, slip, 0.0 if slush else snow, rain, pool)
	if snow <= .02 and pool <= PUDDLE and speed > 1.5 and _town and _town.littered():
		_scuff(trail, from + rise, at + rise, along / gap, width, speed)
	if pool > PUDDLE and not trail.pooled and speed > .8:
		var loud := clampf(speed / 7.0 * sqrt(width / .19) * lerpf(.5, 1.0, pool), .1, 1.0)
		var pitch := 1.12 if width < .1 else .86
		if _film:
			splashes.append([_now, at, loud, pitch])
		else:
			Sounds.play("puddle_splash", at, linear_to_db(loud), pitch)
	trail.pooled = pool > PUDDLE * (.7 if trail.pooled else 1.0)


# Under the eaves, where the rain cover keeps the paving dry, or a ceiling: a shop, the garage.
func _covered(at: Vector3) -> bool:
	if _app.weather.cover.under_roof(at + Vector3.UP * .25):
		return true
	_sky.from = at + Vector3.UP * .25
	_sky.to = at + Vector3.UP * 9.0
	return not get_world_3d().direct_space_state.intersect_ray(_sky).is_empty()


# Wheels count metres from zero. Negative values leave the same space for
# the side of a boot and the snow level below which this patch is bare.
func footprint(heel: Vector3, toe: Vector3, depth: float, side: float, threshold: float) -> void:
	_now = Time.get_ticks_msec() * .001 - _base
	_mark((-1.0 if side > 0 else -2.0) - threshold, heel, toe, .105, depth)


func _mark(metres: float, from: Vector3, to: Vector3, width: float, depth: float) -> void:
	var along := to - from
	var across := along.cross(Vector3.UP).normalized() * width * .82   # the bed is as wide as the tyre: the rest is shoulder
	var middle := (from + to) * .5 + Vector3.UP * .006
	# At home the snow goes on rising, and lifts the track with it. One number holds both facts: the snowfall
	# so far in whole millimetres, and a quarter of the share that stays here. Where some was dug away first
	# it rises longer than this, and buries the track early.
	across.y = -1.0
	if depth > 0 and not _film and _at_home(middle):
		across.y = roundf(minf(_drive.total, _drive.DEPTH[_drive.level]) * 1000.0) + clampf(_drive.share(middle) * .25, 0, .99)
	var batch := _tracks.multimesh
	if laid == 0:
		batch.buffer = _blank   # the rest are nowhere until they are used
		batch.visible_instance_count = batch.instance_count
		_top = batch.instance_count
	laid += 1
	# Filled from the last to the first, so the newest is drawn first: a pixel takes one track only.
	if laid > _top:   # full: all move up, and the oldest fall off the end
		var kept := batch.buffer
		if not kept.is_empty():   # headless it is
			batch.buffer = _blank.slice(0, SHED * 12) + kept.slice(0, -SHED * 12)
		for i in range(_top - batch.instance_count + 1, _top - batch.instance_count + SHED + 1):
			_forget_cell(i)
		_top += SHED
	var phase := metres + along.length() * .5 if metres >= 0 else metres
	batch.set_instance_transform(_top - laid, Transform3D(across, Vector3(_filled() if depth > 0 else _now, depth, phase), along, middle))
	if not _film and depth > 0:
		if _at_home(middle):
			var spot := Vector2(middle.x, middle.z)
			_cells[laid] = _cell(spot)
			if not _dug_marks.has(_cells[laid]):
				_dug_marks[_cells[laid]] = {}
			_dug_marks[_cells[laid]][laid] = spot
	if depth > 0:
		_snow_end = _filled() + 1.0
	else:   # water closes in seconds: keep the clock smooth until it has
		_wet_end = _now + 4.0
		_spray_end = maxf(_spray_end, _wet_end)
	_wake(_tracks)


func _throw(trail: Trail, from: Vector3, to: Vector3, ahead: Vector3, width: float, speed: float, slip: float, snow: float, rain: float, pool: float) -> void:
	var pace := clampf(speed / 9.0, 0, 1.4)
	var big := sqrt(width / .19)
	var gap := from.distance_to(to)
	if speed < .7:
		return
	var rate := slip * 7.0                                                  # specks for each metre
	if snow > .02:
		rate += snow * minf(pace, 1.0) * 6.0
	elif rain > 0:
		rate += rain * minf(pace, 1.0) * 3.0
		if trail.heave > 0:
			rate += (8.0 + 9.0 * pool) * minf(1.0, pace * 1.5) * maxf(1.0, 1.8 * big)
	trail.owed = minf(trail.owed + gap * rate, 14.0 * maxf(1.0, 2.0 * big) if trail.heave > 0 else 14.0)
	var side := ahead.cross(Vector3.UP).normalized()
	while trail.owed >= 1.0:
		trail.owed -= 1.0
		var dice := _chance.randf()
		var out := side * (1.0 if _chance.randf() < .5 else -1.0)
		var start := from.lerp(to, _chance.randf()) + out * width * .45 + Vector3.UP * .012
		var up := _chance.randf()
		if dice < slip * .8:
			# On a wet street a sliding tyre raises thin spray. Thick white puffs would be smoke.
			var kind := POWDER if snow > .02 else (MIST if rain > 0 else DUST)
			_speck(kind, start, ahead * speed * .22 + out * (.3 + 1.3 * up) + Vector3.UP * (.4 + 1.5 * _chance.randf()),
					.7 + .6 * up, (.42 + .75 * _chance.randf()) * big * (.7 if kind == MIST else 1.0), .22 if kind == MIST else (.55 * slip if kind == DUST else .28 + .36 * snow), to.y)
		elif snow > .02:
			if dice > .62:
				_speck(CLOD, start, ahead * speed * (.1 + .3 * up) + out * (.2 + .5 * pace) + Vector3.UP * (.5 + 1.9 * pace * up),
						.7, (.008 + .016 * _chance.randf()) * big, 1.0, to.y)
			else:
				_speck(POWDER, start, ahead * speed * .30 + out * .4 * up + Vector3.UP * (.25 + 1.3 * pace * up),
						.5 + .5 * up, (.10 + .26 * pace) * big, .28 + .42 * snow * minf(pace, 1.0), to.y)
		elif trail.heave > 0:
			# Drops leave with the rim of the wing and fly on past it. Few of them stay under the car.
			if out.dot(side) * trail.inner > 0 and _chance.randf() < .6:
				out = -out
				start += out * width * .9
			var fast := (.52 + .52 * up) * trail.heave * (LOW if out.dot(side) * trail.inner > 0 else 1.0)
			_speck(DROP, start, (ahead * _chance.randf_range(-.05, .65) + out * _chance.randf_range(.55, 1.0) + Vector3.UP * _chance.randf_range(.85, 1.1)) * fast,
					0.0, (.006 + .022 * pow(_chance.randf(), 2.2)) * big, .95, to.y)
		elif rain > 0 and dice > (.80 if width > .1 else .22):
			# A small wheel flicks up drops. A wide tyre at speed makes mist as well, and a board with a trail of fog looks on fire.
			_speck(DROP, start, ahead * speed * (.10 + .30 * _chance.randf()) + out * (.2 + .7 * up) + Vector3.UP * (.35 + speed * (.05 + .12 * up)),
					.7, (.006 + .012 * _chance.randf()) * maxf(big, .75), .9, to.y)
		elif rain > 0:
			_speck(MIST, start, ahead * speed * .34 + out * .5 * up + Vector3.UP * (.2 + .7 * pace * up),
					.35 + .4 * up, (.12 + .26 * pace) * big, .07 + .13 * rain * minf(pace, 1.0), to.y)


# The water that a tyre squeezes out of a puddle: on each side one sheet that stands up and one that lies low and
# wide. Each stretch begins where and when the last one ended, so together they are one curtain along the way. From
# one frame of the film to the next a wheel can jump a whole puddle, so the depth is read in shorter steps.
func _curtain(trail: Trail, from: Vector3, to: Vector3, ahead: Vector3, width: float, speed: float, pool: float) -> void:
	var strong := 5.2 * (1.0 - exp(-speed / 6.5)) * pow(width / .19, .25) if speed > 1.2 else 0.0
	if trail.heave == 0 and (pool <= PUDDLE or strong == 0):
		return
	var side := ahead.cross(Vector3.UP).normalized()
	if trail.heave == 0:
		trail.inner = _car_side(trail, side)
	var gap := from.distance_to(to)
	var steps := ceili(gap / .35)
	var since := clampf(_now - trail.when, .001, .15) / steps
	var step := (to - from) / steps
	for i in steps:
		var left := steps - 1 - i
		var end := to - step * left
		var wet := puddle_at(end) if left > 0 else pool
		var before := trail.heave
		trail.heave = strong * (.62 + .38 * sqrt(wet)) if wet > PUDDLE else 0.0
		if before == 0 and trail.heave == 0:
			continue
		for hand: float in [-1.0, 1.0]:
			var under := hand * trail.inner > 0
			var share := LOW if under else 1.0
			for layer in 1 if under else 2:
				_put(Transform3D(step, Vector3(_now - since * left, since, before * share),
						Vector3(SHEET + layer * .5 + minf(width, .4), trail.metres - gap * left / steps, hand * maxf(trail.heave * share, .001)),
						end - step + side * hand * width * .45), .8)


# The water that a tyre squeezes out of a puddle stands up beside it, one wing on each side (shaders/wheel_splash.gdshader).
# While the tyre is in the water its two wings grow with it. From one frame of the film to the next a wheel can jump a
# whole puddle, so the depth is read in shorter steps.
func _splash(trail: Trail, from: Vector3, to: Vector3, ahead: Vector3, width: float, speed: float, pool: float) -> void:
	var gap := from.distance_to(to)
	if trail.wing < 0 and pool <= PUDDLE and gap < .5:   # .42 m is a usual step at 10 and at 15 m/s: do not ask twice
		trail.heave = 0.0
		return
	var side := ahead.cross(Vector3.UP).normalized()
	var steps := ceili(gap / .35)
	var since := clampf(_now - trail.when, .001, .15) / steps
	var strong := pow(speed, .68) * pow(width / .19, .25) if speed > .7 else 0.0
	for i in steps:
		var left := steps - 1 - i
		var end := to - (to - from) / steps * left
		var wet := puddle_at(end) if left > 0 else pool
		var when := _now - since * left
		if wet <= PUDDLE or strong == 0:
			if trail.wing >= 0:
				_spread(trail, end, when, side, width, false)
			trail.wing = -1
			trail.heave = 0.0
			continue
		trail.heave = strong * (.62 + .38 * sqrt(wet))
		if trail.wing >= 0 and trail.root.distance_to(end) > LONG:
			_spread(trail, end, when, side, width, false)
			trail.wing = -1
		if trail.wing < 0:
			trail.inner = _car_side(trail, side)
			trail.wing = _next_wing
			_next_wing = (_next_wing + 2) % _wings.multimesh.instance_count
			# The next wing of a long puddle rises before the last one has sunk.
			var back := maxf(gap / steps, .6 if left < steps - 1 or trail.pooled else 0.0)
			trail.root = end - ahead * back
			trail.began = when - since * back * steps / gap
			trail.reach = 0.0
			trail.number = _chance.randf()
		trail.reach = maxf(trail.reach, trail.heave)
		_spread(trail, end, when, side, width, true)


func _spread(trail: Trail, to: Vector3, when: float, side: Vector3, width: float, open: bool) -> void:
	var batch := _wings.multimesh
	var span := maxf(when - trail.began, .001)
	for k in 2:
		var hand := 1.0 - 2.0 * k
		var up := trail.reach * (LOW if hand * trail.inner > 0 else 1.0)
		batch.set_instance_transform(trail.wing + k, Transform3D(to - trail.root, Vector3(trail.began, -span if open else span, up),
				Vector3(hand, fposmod(trail.number + k * .37, 1.0), width), trail.root + side * hand * width * .5))
	batch.visible_instance_count = maxi(batch.visible_instance_count, _next_wing if _next_wing > trail.wing else batch.instance_count)
	_wing_end = maxf(_wing_end, when + trail.reach / FALL * 2.5 + .1)
	_spray_end = maxf(_spray_end, _wing_end)
	_wake(_wings)


# The side where the other tyre of the axle rolls. Water thrown there stays low, or it would come up through the floor.
func _car_side(trail: Trail, side: Vector3) -> float:
	for id: int in _trails:
		var off: Vector3 = _trails[id].at - trail.at
		if off.is_finite() and absf(absf(off.dot(side)) - 1.4) < .4 and (off - side * off.dot(side)).length() < .9:
			return signf(off.dot(side))
	return 0.0


# Dead leaves lie in drifts along the street, so they fly up in bursts and not in an even stream.
func _scuff(trail: Trail, from: Vector3, to: Vector3, ahead: Vector3, width: float, speed: float) -> void:
	var drift := smoothstep(.46, .60, _drift(Vector2(to.x, to.z) * .083)) if _pools else .5
	trail.leaves += from.distance_to(to) * drift * minf(speed / 9.0, 1.0) * 1.1 * sqrt(width / .19)
	while trail.leaves >= 1.0:
		trail.leaves -= 1.0
		var side := ahead.cross(Vector3.UP).normalized() * _chance.randf_range(-1.0, 1.0)
		_speck(LEAF, from.lerp(to, _chance.randf()) + side * width * .5 + Vector3.UP * .02,
				ahead * speed * _chance.randf_range(.10, .42) + side * (.6 + .09 * speed) + Vector3.UP * _chance.randf_range(.8, .8 + .17 * speed),
				_chance.randf_range(2.6, 4.2), _chance.randf_range(.055, .090), 1.0, to.y)


func _speck(kind: int, start: Vector3, velocity: Vector3, life: float, size: float, solid: float, ground: float) -> void:
	if kind == DROP:   # it lives until it lands, and then as a ring
		life = (velocity.y + sqrt(velocity.y * velocity.y + 2.0 * FALL * maxf(start.y - ground, 0.0))) / FALL + RING
	_put(Transform3D(velocity, Vector3(_now, life, size), Vector3(kind + _chance.randf() * .99, ground, solid), start), life)


func _put(made: Transform3D, life: float) -> void:
	var batch := _spray.multimesh
	batch.set_instance_transform(_next_speck, made)
	_next_speck = (_next_speck + 1) % batch.instance_count
	batch.visible_instance_count = maxi(batch.visible_instance_count, _next_speck if _next_speck > 0 else batch.instance_count)
	_spray_end = maxf(_spray_end, _now + life)
	_wake(_spray)


func _wake(batch: MultiMeshInstance3D) -> void:
	batch.show()
	if not _film:
		set_process(true)
