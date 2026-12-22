# Soft pools of light around distinctive objects. Forward+ rejects distant
# lights by range. Outages and dusk update a district only when its state changes.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const WARM := Color("ffcb8b")
const COOL := Color("cdefff")
var _groups := {}
var _grid: Node
var _lots: Array
var _site := 0
var _night := false
var _trim := Batch.new()
var _tubes := Batch.new()


func setup(app: Node, lots: Array) -> void:
	_grid = app.grid
	_lots = lots
	_site = app.index.plant
	var grade: float = lots[_site].floor
	# Recessed flanges and hangers give the light source a real thickness
	# when seen in stereo. Fixtures span the floor, between the cable trays.
	for x: float in [169,175,179,186,190]:
		for z: float in [130.5,138,145.5,152.5]:
			if x == 169 and z > 136:
				continue
			var at := Vector3(x,grade+4.08,z)
			for side: float in [-1,1]:
				_trim.box(at+Vector3(.78*side,.86,0),Vector3(.031,1.72,.031),Color("424156"))
			_trim.box(at,Vector3(2.21,.13,.56),Color("464662"))
			_trim.box(at-Vector3.UP*.07,Vector3(2.14,.056,.47),Color("9295ac"))
			for side: float in [-1,1]:
				_tubes.box(at+Vector3(0,-.112,.117*side),Vector3(2.03,.046,.115),Color("fff6cc"))
			_light(at-Vector3.UP*.22,COOL,6.3,2.12)
	_trim.bake(self, "Plant lighting rails", app.shells.paint, 60)
	var lit := StandardMaterial3D.new()
	lit.vertex_color_use_as_albedo = true
	lit.vertex_color_is_srgb = true
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tubes.bake(self, "Tube reflectors",lit,60)
	_register(get_child(get_child_count()-1), false)
	_light(Vector3(169,2.09,130.6),Color("ffe3b6"),3.75,1.34)
	_light(Vector3(165.7,2.52,144),Color("8cd2ef"),6.7,2.5)
	_light(Vector3(177,2.92,158),WARM,5.8,2.25,true)
	_light(Vector3(181.3,2.25,164.6),COOL,5.2,1.85,true)
	_site = app.index["plant-office"]
	_light(Vector3(185,2.65,118.05), WARM,5.2,1.72)
	_light(Vector3(185,2.25,123.35), Color("ffdfa5"),4.05,1.35)
	_site = app.index.mansion
	_light(Vector3(-125,3.27,-91.5), WARM,6.6,3.5)
	_light(Vector3(-125,3.4,-99.5), COOL,6.4,3.1)
	_light(Vector3(-132.5,3.2,-93.5), WARM,6.5,3.0)
	_light(Vector3(-117.5,3.25,-91.4), WARM,6.1,3.0)
	for x in [-128.7,-121.3]:
		for z in [-92.25,-95.75]:
			_light(Vector3(x,2.4,z),WARM,2.4,.68)
	_light(Vector3(-125,4.1,-81.8), WARM,8,3.5,true)
	_site = app.index.school
	_light(Vector3(-134.65,2.85,-3.54), Color("fff0cf"),5.6,1.6)
	_light(Vector3(-132.25,2.45,-7.56), WARM,3.1,.87)
	_light(Vector3(-121.4,2.76,-4.73), Color("fff1ce"),4.85,1.73)
	_light(Vector3(-128,2.65,1.52), WARM,4.15,1.18)
	_light(Vector3(-128,2.9,7.11), WARM,6,1.45,true)
	_light(lots[_site].entry + Vector3(-5.75, 2.24, 4.62), COOL, 3.05, 1.4, true)
	_site = app.index["row-03"]
	var porch: Vector3 = lots[_site].entry
	_light(porch + Vector3(0, 3.04, 1.11), WARM, 4.2, 2.15, true)
	_light(porch + Vector3(5.20, 1.04, 4.01), Color("ffecbd"), 3.35, 1.75, true)
	for z: float in [-2.212, -8.131, -12.7]:
		_light(porch + Vector3(0, 4.51, z), Color("ffdcad"), 7.1, 3.25)
	_site = app.index["school-commons"]
	_light(Vector3(-107.2,2.95,-8.4), Color("fff0cf"),6.4,1.85)
	_light(Vector3(-100.7,2.9,-10.7), WARM,4.7,1.35)
	_light(Vector3(-113.6,2.25,-8.25), Color("fff1ce"),3.6,1.0)
	_light(Vector3(-113.6,2.3,-4.7), WARM,4.3,1.4)
	_light(Vector3(-101.1,2.3,-4.9), COOL,4.2,1.35)
	_light(Vector3(-107.88,2.55,-1.7), WARM,4.4,1.3,true)
	_site = app.index.kwik
	_light(Vector3(100,2.22,.23), Color("cafff1"),4.4,1.2)
	_light(Vector3(94.48,1.83,-.87), COOL,4.5,1.51)
	_light(Vector3(103.3,2.21,1.72), Color("fff1d5"),4.1,1.49)
	_light(Vector3(100,2.11,-3.87), COOL,4.15,1.33)
	_light(Vector3(105.45,1.3,-2.26), Color("ffda94"),2.0,1.08)
	_light(Vector3(100,2.69,5.44), WARM,6,2.28,true)
	_site = app.index["E3-s2"]
	_grocery(lots[_site], lit)
	_site = app.index.moes
	for x in [4.05,7.95]:
		_light(Vector3(x,1.52,86.10),Color("ff9953"),3.53,1.56,true)
	_light(Vector3(6,2.52,85.96),Color("ff5945"),2.79,.81,true)
	_light(Vector3(5.06,1.68,80.20),Color("ffbc72"),3.4,1.15)
	_light(Vector3(7.35,1.9,79.5),Color("ffcd81"),3.6,1.28)
	_light(Vector3(6,1.59,76.96),Color("ffdfaa"),3.5,1.76)
	_site = app.index["king-toots"]
	var store: Dictionary = lots[_site]
	var diffusers := Batch.new()
	var origin := Vector3(store.rect.position.x,store.floor,store.rect.end.y)
	for at in preload("res://town/taproom/music_store.gd").fixtures():
		diffusers.frame = Transform3D(Basis(Vector3.RIGHT,PI/2),origin+at-Vector3.UP*.051)
		diffusers.panel(0,0,0,1.86,.528,Color("fff6cf"))
	diffusers.bake(self, "Music shop lights", lit, 38)
	_register(get_child(get_child_count()-1), false)
	_light(Vector3(13.35,2.12,84.4), Color("ffe5ad"), 4.2, 1.26)
	for z in [78.0,81.4]:
		_light(Vector3(14.44,2.62,z), Color("fff1ca"), 6, 1.45)
	for id: String in ["flanders","milhouse"]:
		_site = app.index[id]
		_light(lots[_site].entry + Vector3(-1.18,1.98,.65),WARM,3.8,1.55,true)
	_grid.power_changed.connect(_change)
	_trim = null
	_tubes = null


func _grocery(lot: Dictionary, lit: Material) -> void:
	# The luminous diffusers and their pools of light share a circuit.
	# Keep the unlit housings and louvres in the building during outages.
	var circuit := Node3D.new()
	circuit.name = "Grocery fluorescents"
	var rect: Rect2 = lot.rect
	circuit.position = Vector3(rect.get_center().x, lot.floor, rect.end.y)
	add_child(circuit)
	_register(circuit, false)
	var faces := Batch.new()
	for at in preload("res://town/opening/grocery.gd").fixtures():
		faces.frame = Transform3D(Basis(Vector3.RIGHT, PI/2), at-Vector3.UP*.046)
		faces.panel(0,0,0,2.27,.543,Color("fff1c3"))
		var light := SpotLight3D.new()
		light.position = at-Vector3.UP*.08
		light.rotation.x = -PI/2
		light.light_color = Color("fff1d8")
		light.light_energy = 2.2
		light.light_specular = .035
		light.spot_range = 4.65
		light.spot_angle = 65
		light.spot_attenuation = 1.1
		light.distance_fade_enabled = true
		light.distance_fade_begin = 24
		light.distance_fade_length = 12
		circuit.add_child(light)
	faces.bake(circuit, "Diffusers", lit, 56)


func _register(item: Node3D, night_only: bool) -> void:
	var district: String = _lots[_site].block
	if not _groups.has(district):
		_groups[district] = {"items":[], "index":_site}
	_groups[district].items.append([item,night_only])
	item.visible = _grid.has_power(_site) and (not night_only or _night)


func _light(at: Vector3, tint: Color, reach: float, energy: float, night_only := false) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.19
	light.light_size = .11
	if _lots[_site].id == "kwik":
		light.light_specular = .035
	light.distance_fade_enabled = true
	light.distance_fade_begin = 32
	light.distance_fade_length = 12
	light.shadow_enabled = false
	add_child(light)
	_register(light, night_only)


func set_night(value: bool) -> void:
	if value == _night:
		return
	_night = value
	for key: String in _groups:
		_change(key, _grid.has_power(_groups[key].index))


func _change(block: String, powered: bool) -> void:
	if _groups.has(block):
		for pair in _groups[block].items:
			pair[0].visible = powered and (_night or not pair[1])
