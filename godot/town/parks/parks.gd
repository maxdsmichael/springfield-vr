extends Node3D
## Public gardens. All heights above street grade.
## Each park has a script of its own: village.gd, roses.gd and foundry.gd. They are built from garden.gd.

const Lively := preload("res://town/parks/lively.gd")
const PARKS := [
	["Market Square", 6.0, 56.0, 225.0, preload("res://town/parks/village.gd")],
	["Rose Gardens", -55.0, 134.0, 240.0, preload("res://town/parks/roses.gd")],
	["Foundry Park", 261.0, 213.0, 275.0, preload("res://town/parks/foundry.gd")],
]
var lanterns := PackedVector3Array()    # glass centres for reflections
var _app: Node
var _lights := []       # the lamps of each park
var ways := {}          # by park: its middle, its walks as lines of (x, z, width), and where they meet
var _outings: Array[Node3D] = []
var _blocks := []       # and the power district it belongs to


func setup(app: Node, _roads: Dictionary, _lots: Array) -> void:
	_app = app
	# Freeze the ponds and reflect the same sky as the rest of town.
	app.landscape.props[Lively.material()] = Lively.material()
	for i in PARKS.size():
		var plan: Array = PARKS[i]
		var park: RefCounted = plan[4].new(app, self, plan[0], plan[1], plan[2], i)
		park.finish(plan[3])
		_lights.append(park.lights)
		_outings.append_array(park.outings)
		ways[plan[0]] = [Vector2(plan[1], plan[2]), park.ways, park.rounds]
		_blocks.append(app.lots[app.nearest_site(Vector3(plan[1], 0, plan[2]))].block)
	# The power grid is built after the parks.
	app.ready.connect(_switch_on, CONNECT_ONE_SHOT)


func _switch_on() -> void:
	_app.house.daylight_changed.connect(func(_hour: float) -> void: _light_up())
	_app.weather.climate_changed.connect(_light_up)
	_app.grid.power_changed.connect(func(_block_name: String, _on: bool) -> void: _light_up())
	_light_up()


func _light_up() -> void:
	var lit := Vector4.ZERO
	for i in _lights.size():
		var on: bool = _app._night and _app.grid.has_power(_app.lots.find_custom(func(lot: Dictionary) -> bool: return lot.block == _blocks[i]))
		lit[i] = float(on)
		for lamp: OmniLight3D in _lights[i]:
			lamp.visible = on
	Lively.material().set_shader_parameter("lit", lit)
	var fair: bool = not _app._night and _app.weather.season in ["summer", "spring"] and _app.weather._rate() == 0.0 and _app.house.overcast < 0.6
	Lively.material().set_shader_parameter("fair", float(fair))
	for thing in _outings:
		thing.visible = fair
