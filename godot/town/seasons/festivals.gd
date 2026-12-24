extends Node3D
## Shared holiday fixtures. A mixed neighbourhood uses the very same strings
## and displays as the individual holidays, with a different choice per site.
const Ornaments := preload("res://town/seasons/festivals/ornaments.gd")
const Mounts := preload("res://town/seasons/festivals/mounts.gd")
const THEMES := ["christmas", "hanukkah", "halloween", "july4", "newyear"]
const GLOW := {
	"christmas": [Color("ffd084"), Color("ff8c82")],
	"hanukkah": [Color("9bd2ff"), Color("f7e3ba")],
	"holidays": [Color("ffbc71"), Color("b4d4ff")],
	"halloween": [Color("ff8b38"), Color("c08aff")],
	"july4": [Color("ff8179"), Color("89b6ff")],
	"newyear": [Color("ffd084"), Color("a4f7cf")],
}
# A ripple is gone after four seconds, so four fit when one leaves each second.
const RIPPLE_SPEED := 42.0
const RIPPLE_REACH := 168.0

var holiday := "none"
var _paint := ShaderMaterial.new()
var _wiring := {}    # power block -> circuit in the shader
var _circuits := PackedFloat32Array()
var _home: String
var _square: String
var _glow: Array[OmniLight3D] = []
var _lanterns: Array[OmniLight3D] = []
var _glass: MultiMeshInstance3D
var _sets := {}      # holiday -> two groups of interleaved households
var _fireworks := preload("res://town/seasons/festivals/fireworks.gd").new()
var _evening := -1.0
var _dark := false
var _ripples := Vector4(-99, -99, -99, -99)    # how far out each has run. -99 is none
var _runs: Array[Tween] = [null, null, null, null]
var _lane := 0
var _stages := StaticBody3D.new()    # under the displays in the square, solid while they are there


func setup(town: Node) -> void:
	_paint.shader = preload("res://town/seasons/festivals/ornament.gdshader")
	# One uniform change cuts the power to any
	# block without rewriting a buffer for every bulb in its neighbourhood.
	_circuits.resize(64)
	for i in town.lots.size():
		var block: String = town.lots[i].block
		if not _wiring.has(block):
			var index := _wiring.size()
			assert(index < _circuits.size())
			_wiring[block] = index
			_circuits[index] = float(town.grid.has_power(i))
	_paint.set_shader_parameter("circuits", _circuits)
	_home = town.lots[town.index.home].block
	_square = town.lots[town.index["C3-s2"]].block
	var mounts := Mounts.new()
	mounts.plan(town)
	var maker := Ornaments.new()
	for id: String in THEMES:
		_sets[id] = []
		for i in 2:
			var group := Node3D.new()
			group.name = id.capitalize() + str(i)
			group.hide()
			add_child(group)
			_sets[id].append(group)
		for shape: String in mounts.groups:
			var mesh := maker.build(id, shape, _paint)
			for cell: Vector2i in mounts.groups[shape]:
				var sites: Array = mounts.groups[shape][cell]
				for i in 2:
					if not sites[i].is_empty():
						_batch(_sets[id][i], mesh, shape + " " + str(cell), sites[i])
	_stand(mounts.groups.Plinth)
	_lights(maker)
	_fireworks.build()
	_fireworks.hide()
	add_child(_fireworks)
	set_hour(town.house.solar_hour)


func _stand(cells: Dictionary) -> void:
	_stages.name = "Display stages"
	_stages.collision_layer = 0
	_stages.collision_mask = 0
	add_child(_stages)
	for cell: Vector2i in cells:
		for site: Array in cells[cell][0] + cells[cell][1]:
			var solid := CollisionShape3D.new()
			var drum := CylinderShape3D.new()
			drum.radius = Ornaments.STAGE_HALF
			drum.height = Ornaments.STAGE
			solid.shape = drum
			solid.position = site[0].origin + Vector3.DOWN * drum.height * .5
			_stages.add_child(solid)


func _batch(parent: Node, mesh: ArrayMesh, label: String, sites: Array) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = sites.size()
	for i in sites.size():
		var site: Array = sites[i]
		batch.set_instance_transform(i, site[0])
		batch.set_instance_color(i, Color.WHITE)
		batch.set_instance_custom_data(i, Color(_wiring[site[1]], 0, 0, 0))
	var item := MultiMeshInstance3D.new()
	item.name = label
	item.multimesh = batch
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Visibility ranges are measured from the batch centre. A radius keeps
	# the street-facing edge from switching off close to a cell boundary.
	item.visibility_range_end = 117.0 + .5 * batch.get_aabb().size.length()
	item.visibility_range_end_margin = 17
	parent.add_child(item)
	return item


func set_holiday(id: String) -> void:
	if id == holiday:
		return
	holiday = id if id in THEMES or id == "holidays" else "none"
	for theme: String in _sets:
		var mixed := holiday == "holidays"
		_sets[theme][0].visible = theme == holiday or (mixed and theme == "christmas")
		_sets[theme][1].visible = theme == holiday or (mixed and theme == "hanukkah")
	_stages.collision_layer = 0 if holiday == "none" else Layers.WORLD | Layers.HAND_WORLD
	_fireworks.visible = holiday == "july4" and _dark
	_spill()


func set_hour(hour: float) -> void:
	var evening := 1.0 - smoothstep(5.75, 7.0, hour) * (1.0 - smoothstep(17.25, 18.6, hour))
	if evening != _evening:
		_evening = evening
		_paint.set_shader_parameter("evening", evening)
		_spill()
	_dark = hour >= 18.0 or hour < 6.0
	_fireworks.visible = holiday == "july4" and _dark


func set_power(block: String, on: bool) -> void:
	if not _wiring.has(block):
		return
	_circuits[_wiring[block]] = float(on)
	_paint.set_shader_parameter("circuits", _circuits)
	if block == _home or block == _square:
		_spill()


# One wave of brighter bulbs, outwards from here. The shader draws it, and the tween
# only says how far it is. It waits with a paused town and ends by itself. The bulbs keep
# their own circuits, so a dark block stays dark while the wave goes by.
func ripple(from: Vector3) -> void:
	# No bulb brightens more than three times in a second (decision T10).
	if absf(_ripples[_lane]) < RIPPLE_SPEED * .36:
		return
	_lane = (_lane + 1) % 4
	if _runs[_lane]:
		_runs[_lane].kill()
	_paint.set_shader_parameter("ripple_from", Vector2(from.x, from.z))
	_spread(0.0, _lane)
	_runs[_lane] = create_tween()
	_runs[_lane].tween_method(_spread.bind(_lane), 0.0, RIPPLE_REACH, RIPPLE_REACH / RIPPLE_SPEED)
	_runs[_lane].tween_callback(_spread.bind(-99.0, _lane))


func _spread(reach: float, lane: int) -> void:
	_ripples[lane] = reach
	_paint.set_shader_parameter("ripples", _ripples)


# Short-range lights near the porch, garage and town square. The rest
# of town uses only emission on the individual bulbs.
func _lights(maker: Ornaments) -> void:
	for at: Vector3 in [Vector3(5.64, 2.15, 7.57), Vector3(14, 2.46, 4.99),
			Vector3(2.52, 4.75, 6.83), Vector3(8.84, 4.75, 6.83)]:
		_glow.append(_pool(at, 4.4))
	var panes := []
	for x: float in [-3.6, 3.6]:
		for z: float in [-3.6, 3.6]:
			var at := Mounts.SQUARE + Vector3(x, 3.22, z)
			panes.append([Transform3D(Basis.IDENTITY, at), _square])
			# The south pair lights the bronze. Avoid four overlapping
			# light volumes in the square.
			if z > 0:
				var lamp := _pool(at, 8.6)
				lamp.light_color = Color("ffd591")
				_lanterns.append(lamp)
	_glass = _batch(self, maker.build("", "Glass", _paint), "Lanterns", panes)


func _pool(at: Vector3, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.27
	lamp.light_specular = .12
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 24
	lamp.distance_fade_length = 10
	add_child(lamp)
	return lamp


func _spill() -> void:
	if _wiring.is_empty():
		return
	var lit: bool = holiday != "none" and _evening > 0 and _circuits[_wiring[_home]] > 0
	for i in _glow.size():
		var lamp := _glow[i]
		lamp.visible = lit
		if lit:
			lamp.light_color = GLOW[holiday][i % 2]
			lamp.light_energy = (1.55 if i == 1 else 2.35) * _evening
	_glass.visible = _evening > 0 and _circuits[_wiring[_square]] > 0
	for lamp in _lanterns:
		lamp.visible = _glass.visible
		lamp.light_energy = 4.0 * _evening
