# A mechanical rain and roof-drain gauge. Only the little pilot needs mains power.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const INK := Color("271e2c")
const IVORY := Color("fff1c3")
const BRASS := Color("d89446")
const BLUE := Color("146999")
const RED := Color("bf3930")
const SWEEP := 1.28
const PIVOT := .018

var _weather: Node
var _grid: Node
var _site := -1
var _capacity := 5
var _rain: MeshInstance3D
var _flow: MeshInstance3D
var _pilot: MeshInstance3D
var _screen := VisibleOnScreenNotifier3D.new()
var _timer := Timer.new()
var _paint := StandardMaterial3D.new()


func setup(prop: MeshInstance3D, app: Node) -> void:
	_weather = app.weather
	var plant := prop.get_parent().name == &"plant"
	# The builder bakes the case's turn into its vertices. Stand the dial
	# on its front face, pointing south over the tub or east over the wheel.
	var case_box := prop.global_transform * prop.get_aabb()
	var normal := Vector3.RIGHT if plant else Vector3.BACK
	global_position = case_box.get_center() + normal * case_box.size.dot(normal) * .5
	rotation.y = PI / 2 if plant else 0.0
	_capacity = 25 if plant else 5
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.roughness = .85
	_face()
	_rain = _pointer("Rain", 1, BLUE)
	_flow = _pointer("Runoff", -1, RED)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/housefittings.gd").gauge(self, prop, app.house)
	_timer.wait_time = .2
	_timer.timeout.connect(_sample)
	add_child(_timer)
	_screen.aabb = AABB(Vector3(-.14, -.14, 0), Vector3(.28, .28, .01))
	add_child(_screen)
	_screen.screen_entered.connect(_sample)
	_screen.screen_exited.connect(_timer.stop)
	# The town starts the melt after this signal. Look once the frame is over, or the gauge misses it.
	_weather.climate_changed.connect(_weather_changed, CONNECT_DEFERRED)
	if plant:
		# The town connects its districts after all the rooms have loaded.
		_connect_plant.call_deferred(app)
	else:
		app.house.mains_changed.connect(_power)
		_power(app.house.mains_on)
		_sample()


func _connect_plant(app: Node) -> void:
	_grid = app.grid
	_site = app.index.plant
	_grid.power_changed.connect(_district)
	_power(_grid.has_power(_site))
	_sample()


func _district(block: String, on: bool) -> void:
	if block == _grid.block_of(_site):
		_power(on)


func _power(on: bool) -> void:
	_pilot.visible = on


func _weather_changed() -> void:
	if _screen.is_on_screen():
		_sample()


func _sample() -> void:
	var rain: float = _weather.rainfall()
	# The five house gutters have their own transit time. Their grid entry
	# deliberately has no simulated roof, even during a hurricane.
	var flow: float = _grid.litres_per_second(_site) if _grid else _weather.runoff.flow_lps
	_set_needle(_rain, rain / 100.0, 1)
	_set_needle(_flow, flow / _capacity, -1)
	var draining: bool = _grid.roof_flow if _grid else _weather.runoff.is_physics_processing()
	if not _screen.is_on_screen() or (rain == 0 and not draining):
		_timer.stop()
	elif _timer.is_stopped():
		_timer.start()


func _set_needle(needle: MeshInstance3D, fraction: float, side: int) -> void:
	var angle := side * SWEEP * (1.0 - 2.0 * clampf(fraction, 0, 1))
	if not is_equal_approx(needle.rotation.z, angle):
		needle.rotation.z = angle


func _face() -> void:
	# Printed scales, collars and screw heads share one surface. The two
	# pivots leave a clear strip for the units even at either end stop.
	var dial := Batch.new()
	_disc(dial, Vector3(0, 0, .0005), .134, INK)
	_disc(dial, Vector3(0, 0, .001), .130, BRASS)
	_disc(dial, Vector3(0, .002, .0015), .126, Color("ffcf75"))
	_disc(dial, Vector3(0, 0, .002), .123, INK)
	_disc(dial, Vector3(0, 0, .0025), .119, IVORY)
	_print(dial)
	for x: float in [-.105, .105]:
		_disc(dial, Vector3(x, 0, .003), .006, INK, 16)
		_disc(dial, Vector3(x, 0, .0035), .0045, BRASS, 16)
		dial.panel(x, 0, .004, .007, .0015, INK)
	_disc(dial, Vector3(0, 0, .003), .0085, INK, 20)
	_disc(dial, Vector3(0, 0, .0035), .0065, Color("38473c"), 20)
	dial.bake(self, "Enamel face", _paint, 0)
	var lens := Batch.new()
	_disc(lens, Vector3(0, 0, .004), .0065, Color("4cff87"), 20)
	_disc(lens, Vector3(-.002, .002, .0045), .002, Color.WHITE, 10)
	var glow := _paint.duplicate() as StandardMaterial3D
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lens.bake(self, "Power", glow, 0)
	_pilot = get_node("Power")


func _print(dial: Batch) -> void:
	_scale_marks(dial, 1, 100, BLUE)
	_scale_marks(dial, -1, _capacity, RED)
	dial.lettering("RAIN", Vector3(-.052, .012, .003), .061, .012, BLUE)
	dial.lettering("mm/h", Vector3(.052, .012, .003), .059, .012, INK)
	dial.lettering("RUNOFF", Vector3(-.052, -.012, .003), .066, .012, RED)
	dial.lettering("L/s", Vector3(.052, -.012, .003), .048, .012, INK)
	# A stamped bolt identifies the pilot even when the lens is dark.
	dial.face(Vector3(.018, .009, .003), Vector3(.011, 0, .003),
			Vector3(.017, 0, .003), INK)
	dial.face(Vector3(.014, -.009, .003), Vector3(.021, 0, .003),
			Vector3(.015, 0, .003), INK)


func _scale_marks(dial: Batch, side: int, maximum: int, color: Color) -> void:
	var pivot := Vector3(0, PIVOT * side, .003)
	for i in 26:
		var angle := side * SWEEP * (1.0 - 2.0 * i / 25.0)
		var axis := (Vector3.UP * side).rotated(Vector3.BACK, angle)
		var major := i % 5 == 0
		var half := Vector3(-axis.y, axis.x, 0) * (.0016 if major else .0008)
		var a := pivot + axis * (.061 if major else .068)
		var b := pivot + axis * .074
		dial.face(a - half, b - half, b + half, color if major else INK, a + half)
		if major:
			dial.lettering(str(roundi(maximum * i / 25.0)), pivot + axis * .089, .027, .012, INK)


func _pointer(label: String, side: int, color: Color) -> MeshInstance3D:
	var pointer := Batch.new()
	var tip := Vector3(0, .068 * side, 0)
	var base := Vector3(.0045 * side, 0, 0)
	pointer.face(-base, base, tip, INK)
	pointer.face(-base * .7 + Vector3.BACK * .0005, base * .7 + Vector3.BACK * .0005,
			tip * .94 + Vector3.BACK * .0005, color)
	_disc(pointer, Vector3(0, 0, .001), .008, INK, 20)
	_disc(pointer, Vector3(0, 0, .0015), .005, BRASS, 20)
	pointer.bake(self, label, _paint, 0)
	var needle := get_node(label) as MeshInstance3D
	needle.position = Vector3(0, PIVOT * side, .005)
	return needle


func _disc(batch: Batch, center: Vector3, radius: float, color: Color, count := 56) -> void:
	var previous := center + Vector3.RIGHT * radius
	for i in range(1, count + 1):
		var next := center + Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / count) * radius
		batch.face(center, previous, next, color)
		previous = next
