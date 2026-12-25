extends Node3D
## Shared holiday fixtures. A mixed neighbourhood uses the very same strings
## and displays as the individual holidays, with a different choice per site.
const Ornaments := preload("res://town/seasons/festivals/ornaments.gd")
const Mounts := preload("res://town/seasons/festivals/mounts.gd")
const THEMES := ["christmas", "hanukkah", "halloween", "july4"]
const GLOW := {
	"christmas": [Color("ffd084"), Color("ff8c82")],
	"hanukkah": [Color("9bd2ff"), Color("f7e3ba")],
	"holidays": [Color("ffbc71"), Color("b4d4ff")],
	"halloween": [Color("ff8b38"), Color("c08aff")],
	"july4": [Color("ff8179"), Color("89b6ff")],
}

var holiday := "none"
var _paint := ShaderMaterial.new()
var _wiring := {}    # power block -> circuit in the shader
var _circuits := PackedFloat32Array()
var _home: String
var _square: String
var _glow: Array[OmniLight3D] = []
var _lanterns: Array[OmniLight3D] = []
var _glass: MultiMeshInstance3D
var _plant_name: MultiMeshInstance3D
var _greeting: StaticBody3D
var _sets := {}      # holiday -> two groups of interleaved households
var _fireworks := preload("res://town/seasons/festivals/fireworks.gd").new()
var _evening := -1.0
var _dark := false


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
	_plant_gate(town.lots[town.index.plant])
	_lights(maker)
	_fireworks.build()
	_fireworks.hide()
	add_child(_fireworks)
	set_hour(town.house.solar_hour)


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


# The usual fence plate comes down when the Christmas arch goes up.
# Build both at boot and feed them from the same district as the office.
func _plant_gate(lot: Dictionary) -> void:
	var station := preload("res://town/fronts/station.gd").new()
	var place := Transform3D(Basis.IDENTITY,lot.entry)
	_plant_name = _batch(self,station.nameplate(_paint),"Plant name",[[place,lot.block]])
	_greeting = StaticBody3D.new()
	_greeting.name = "Season's greetings"
	_greeting.transform = place
	_greeting.collision_mask = 0
	_greeting.collision_layer = 0
	_greeting.hide()
	add_child(_greeting)
	var sign := _batch(_greeting,station.greeting(_paint),"Arch",[[Transform3D.IDENTITY,lot.block]])
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Narrow segments follow the curve so the opening is clear below it.
	for i in 12:
		var base := station.arch((i-5.5)*.6)
		_support(base + Vector3(0,station.ARCH_HEIGHT*.5,-.08),Vector3(.6,station.ARCH_HEIGHT,.16))
	for side in [-1.,1.]:
		_support(Vector3(side*3.64,5.04,8.04),Vector3(.18,4.24,.18))


func _support(at: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var piece := CollisionShape3D.new()
	piece.shape = box
	piece.position = at
	_greeting.add_child(piece)


func set_holiday(id: String) -> void:
	if id == holiday:
		return
	holiday = id if id in THEMES or id == "holidays" else "none"
	for theme: String in _sets:
		var mixed := holiday == "holidays"
		_sets[theme][0].visible = theme == holiday or (mixed and theme == "christmas")
		_sets[theme][1].visible = theme == holiday or (mixed and theme == "hanukkah")
	var greeting := holiday in ["christmas","holidays"]
	_plant_name.visible = not greeting
	_greeting.visible = greeting
	_greeting.collision_layer = (Layers.WORLD | Layers.HAND_WORLD) if greeting else 0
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
