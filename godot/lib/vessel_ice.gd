# A portable vessel still owns every litre. Some can be solid and stay
# attached when it tips. Time is compressed so the change is visible in VR.
class_name VesselIce
extends Timer

signal breaking

const CHILL := 2.0   # a brief look in the freezer neither freezes a drink nor thaws a block
const LATENT_HEAT := 0.84   # stove heat to melt one full vessel, in water_temp units
static var _paint: ShaderMaterial
static var _cylinder: CylinderMesh
static var _box: BoxMesh

var litres := 0.0
var block := MeshInstance3D.new()
var _cup: Vessel
var _weather: Node
var _fridge: Node
var _chill := 0.0
var _rate := 0.0


static func paint() -> ShaderMaterial:
	if not _paint:
		_paint = ShaderMaterial.new()
		_paint.shader = load("res://shaders/pc_ice.gdshader")
	return _paint


func fit(cup: Vessel, house: House, weather: Node, fridge: Node) -> void:
	_cup = cup
	_weather = weather
	_fridge = fridge
	name = "Freeze"
	wait_time = 0.2
	process_callback = Timer.TIMER_PROCESS_PHYSICS
	timeout.connect(_tick)
	cup.add_child(self)
	if not _cylinder:
		_cylinder = CylinderMesh.new()
		_cylinder.radial_segments = 48
		_cylinder.rings = 6
		_cylinder.top_radius = 1.0
		_cylinder.bottom_radius = 1.0
		_cylinder.height = 1.0
		_box = BoxMesh.new()
		_box.size = Vector3(2, 1, 2)
	block.name = "Ice"
	block.set_meta("no_ink", true)
	block.mesh = _cylinder if cup.round else _box
	block.material_override = paint()
	block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	block.visible = false
	cup.add_child(block)
	block.set_instance_shader_parameter("square", not cup.round)
	block.set_instance_shader_parameter("angle", fmod(cup.global_position.dot(Vector3(14, 9, 11)), TAU))
	# Wider vessels transfer more heat. The larger volume of a full pot
	# still takes longer to freeze than a mugful.
	_rate = 0.024 * clampf((cup.mouth.x + cup.mouth.y) / 0.08, 0.65, 3.0)
	weather.climate_changed.connect(wake)
	house.appliance_power_changed.connect(wake.unbind(1))
	if fridge:
		for door: Hinge in [fridge._freezer_hinge, fridge._fridge_hinge]:
			door.opened.connect(wake)
			door.shut.connect(wake)
	cup.set_notify_transform(true)
	wake()


func wake() -> void:
	if is_stopped() and _cup.water > 0.0 and (litres > 0.0 or _chill > 0.0 or _plain_water()):
		start()


func _plain_water() -> bool:
	return not _cup.sealed and _cup.liquid.is_equal_approx(Water.COLOUR)


func fill_changed() -> void:
	if _cup.water <= 0.0:
		_chill = 0.0
		stop()
	if litres > 0.0:
		_set_solid(minf(litres, _cup.water))
		if litres > 0.0 and _cup.free_water() <= 0.0:
			_cup.set_liquid(Water.COLOUR)   # the last coloured liquid poured off the ice
	wake()


func _cooling() -> float:
	var foot := _cup.global_position
	var rim := _cup.to_global(Vector3.UP * _cup.deep)
	if _fridge:
		var cold: float = _fridge.cooling(foot, rim)
		if cold != 0.0:
			return cold
	if _weather.season == "winter" and not _weather.cover.under_roof(foot.lerp(rim, 0.5)):
		return 0.64 if _weather.mode in Settings.SNOW_LEVELS else 0.35
	return -0.70


func _tick() -> void:
	advance(wait_time)


func advance(seconds: float) -> void:
	if _cup.water <= 0.0:
		return
	var cold := _cooling()
	if cold > 0.0 and float(_cup.get_meta("water_temp", 0.0)) > 0.001:
		# The vessel already sheds stove heat over time. Keep checking
		# until it is cool even if it never moves from this shelf.
		_chill = 0.0
		return
	if not _plain_water():
		cold = -0.85
	if cold > 0.0:
		# Don't freeze an overflowing stream or mould a tilted wedge that
		# would stick out of the liquid. Wait until the pot is set down.
		if _cup.global_basis.y.normalized().y < 0.97 or _cup.water > _cup.holds or _cup.is_physics_processing():
			stop()
			return
		var cooling := cold * seconds
		var first := minf(CHILL - _chill, cooling)
		_chill += first
		if cooling > first and litres < _cup.water:
			_set_solid(minf(_cup.water, litres + (cooling - first) * _rate))
		if litres >= _cup.water:
			stop()
	else:
		# The trapped cold lasts a little while after the player takes
		# the cup out or a storm cuts the power.
		var warming := -cold * seconds
		var first := minf(_chill, warming)
		_chill -= first
		if litres > 0.0 and warming > first:
			_melt((warming - first) * _rate)
		if litres <= 0.0 and _chill <= 0.0:
			stop()


# Stove and oven heat melt the ice first. Only the remainder heats the water.
func heat(amount: float) -> float:
	_chill = 0.0
	if litres <= 0.0:
		return amount
	var needed := LATENT_HEAT * litres / _cup.holds
	if amount >= needed:
		_melt(litres)
		return amount - needed
	_melt(amount * _cup.holds / LATENT_HEAT)
	return 0.0


func _melt(amount: float) -> void:
	var melted := minf(litres, amount)
	var mobile := _cup.free_water()
	if melted > 0.0 and not _cup.liquid.is_equal_approx(Water.COLOUR):
		_cup.set_liquid(_cup.liquid.lerp(Water.COLOUR, melted / (mobile + melted)))
	_set_solid(litres - melted)


# The loose block takes ownership. Leave any meltwater in the cup.
func detach() -> float:
	var amount := litres
	_chill = 0.0
	_set_solid(0.0)
	_cup.water = maxf(0.0, _cup.water - amount)
	return amount


func _set_solid(amount: float) -> void:
	var changed := litres != amount
	litres = amount
	_cup._resting = false
	if not changed:
		return
	block.visible = litres > 0.0
	if not block.visible:
		return
	# Scale one shared mesh. Its walls follow the same taper and fill line
	# as the water, even when carried upside down.
	var level := clampf(litres / _cup.holds, 0.0, 1.0)
	var floor_size := _cup.section(0.0)
	var fill := _cup.section(level)
	var height := maxf(0.001, fill.y - floor_size.y)
	var top := Vector2(fill.x, fill.z)
	var bottom := Vector2(floor_size.x, floor_size.z)
	var extent := top.max(bottom)
	block.scale = Vector3(extent.x, height, extent.y)
	block.position = Vector3.UP * (floor_size.y + height * 0.5)
	var base := bottom / extent
	var end := top / extent
	block.set_instance_shader_parameter("widths", Vector4(base.x, base.y, end.x, end.y))
	if not _cup.well.is_empty():
		var mid := _cup.section(level * 0.35)
		var ratio := (mid.y - floor_size.y) / height
		var bow := Vector2(mid.x, mid.z) / extent - base.lerp(end, ratio)
		block.set_instance_shader_parameter("bow", bow.max(Vector2.ZERO))
