# Soft pools of light around distinctive objects. Forward+ rejects distant
# lights by range. Outages and dusk update a district only when its state changes.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const Windows := preload("res://town/lights/windows.gd")
const WARM := Color("ffcb8b")
const COOL := Color("cdefff")
const SODIUM := Color("ffbd6e")
# What each colour is painted on (docs/materials.md): the hangers, the housing and the reflector. What glows stays plain.
const MADE := {Color("424156"): "painted_metal", Color("464662"): "painted_metal", Color("9295ac"): "painted_metal"}
var _groups := {}
var _grid: Node
var _lots: Array
var _site := 0
var _hour := 12.0
var _dusk := 0.0
var _beams := {}      # light from the front of 742 -> the room it comes from
var _trim := Batch.new()
var _tubes := Batch.new()


func setup(app: Node, lots: Array) -> void:
	_grid = app.grid
	_lots = lots
	_site = app.index.plant
	var grade: float = lots[_site].floor
	var shift: Vector3 = lots[_site].entry - Vector3(177,grade,156)
	_trim.made = MADE
	# Recessed flanges and hangers give the light source a real thickness
	# when seen in stereo. Fixtures span the floor, between the cable trays.
	for x: float in [169,175,179,186,190]:
		for z: float in [130.5,138,145.5,152.5]:
			if x == 169 and z > 136:
				continue
			var at := Vector3(x,grade+4.08,z) + shift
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
	_light(shift + Vector3(169,2.09,130.6),Color("ffe3b6"),3.75,1.34)
	_light(shift + Vector3(165.7,2.52,144),Color("8cd2ef"),6.7,2.5)
	_light(shift + Vector3(177,2.92,158),WARM,5.8,2.25,true)
	_light(shift + Vector3(184,2.0,162.72),COOL,5.2,1.85,true)      # under the lamp in the gatehouse (grounds.gd, _booth)
	_site = app.index["plant-office"]
	_light(shift + Vector3(185,2.65,118.05), WARM,5.2,1.72)
	_light(shift + Vector3(185,2.25,123.35), Color("ffdfa5"),4.05,1.35)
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
	_after_dark(app)
	_grid.power_changed.connect(_change)
	_trim = null
	_tubes = null


# What makes a street livable at night: a pool under every lamp post, a small one at every front door
# and a warm patch in front of every lit shop window. None has a shadow, so each is only a few more
# lights for the pixels it falls on, and it fades out before the next street. The parks light their own.
func _after_dark(app: Node) -> void:
	for i in app.streets.lamp_globes.size():
		var globe: Vector3 = app.streets.lamp_globes[i]
		_site = app.streets.lamp_sites[i]
		var pool := SpotLight3D.new()
		pool.rotation.x = -PI / 2
		pool.position = globe + Vector3.UP * .1
		pool.light_color = SODIUM
		# A lamp on a low post is nearer to what it lights.
		pool.light_energy = 4.0 if globe.y - app.terrain.G - app.terrain.height(globe.x, globe.z) > 3.7 else 2.9
		pool.light_specular = .25
		pool.spot_range = 10.5
		pool.spot_angle = 64
		pool.spot_angle_attenuation = .55
		pool.spot_attenuation = .9
		pool.distance_fade_enabled = true
		pool.distance_fade_begin = 80
		pool.distance_fade_length = 40
		add_child(pool)
		_register(pool, true)
	for door: Array in app.shells.lights.sconces:
		_site = app.index[door[1]]
		_light(door[0], WARM, 4.2, 1.0, true, door[2])
	for pane: Array in app.shells.lights.spills:
		if pane.size() < 4:      # the candy shop lights its own window and leaves the group to us. windows.gd counts the same way
			pane.append(4 + posmod(hash(pane[1]), 10))
		_site = app.index[pane[1]]
		_light(pane[0], WARM, 3.2 + .5 * minf(pane[2], 4.0), 1.2, true, pane[3])
	_home(app.house, app.index.home)


# The front windows and the porch lamp of 742 follow their own switches. These lights look out and down
# from the wall, so none of it comes back into the rooms.
func _home(house: Node3D, site: int) -> void:
	_site = site
	for spill: Array in [["living-room", Vector3(2.1, 1.75, 5.62), 50.0, 5.5, 1.5],
			["dining-room", Vector3(8.68, 1.75, 5.62), 50.0, 5.0, 1.3], ["front-porch", Vector3(5.05, 2.25, 5.72), 8.0, 4.4, 2.0]]:
		var room: Node3D = house.get_node(spill[0])
		var face := Node3D.new()
		add_child(face)
		var beam := SpotLight3D.new()
		beam.position = spill[1]
		beam.rotation = Vector3(deg_to_rad(spill[2] - 90.0), PI, 0)
		beam.light_color = WARM
		beam.light_energy = spill[4]
		beam.light_specular = .1
		beam.spot_range = spill[3]
		beam.spot_angle = 70
		beam.spot_angle_attenuation = .6
		beam.distance_fade_enabled = true
		beam.distance_fade_begin = 40
		beam.distance_fade_length = 12
		face.add_child(beam)
		_register(face, true, beam)
		_beams[beam] = room
	var follow := func() -> void:
		for beam: SpotLight3D in _beams:
			beam.visible = house._lamp_level(_beams[beam]) > 0.0
	house.lit.connect(follow.unbind(2))
	house.mains_changed.connect(follow.unbind(1))
	follow.call()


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


# `light` is what shines in it, and `group` counts the door lamps and the shops, which come on in turn.
func _register(item: Node3D, night_only: bool, light := item as Light3D, group := -1) -> void:
	var district: String = _lots[_site].block
	if not _groups.has(district):
		_groups[district] = {"items":[], "index":_site}
	_groups[district].items.append([item, night_only, light, light.light_energy if light else 0.0, group])
	item.visible = _grid.has_power(_site) and not night_only


func _light(at: Vector3, tint: Color, reach: float, energy: float, night_only := false, group := -1) -> void:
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
	_register(light, night_only, light, group)


# The lights outside grow with the dusk, and are only there while they show.
func set_hour(hour: float) -> void:
	var dusk := Windows.dusk(hour)
	_hour = hour
	if dusk == _dusk and (dusk == 0.0 or dusk == 1.0):
		return
	_dusk = dusk
	for key: String in _groups:
		_change(key, _grid.has_power(_groups[key].index))


func _change(block: String, powered: bool) -> void:
	if _groups.has(block):
		for item: Array in _groups[block].items:
			var share := 1.0
			if item[1]:
				share = _dusk if item[4] < 0 or Windows.porch(_hour, item[4]) else 0.0
				item[2].light_energy = item[3] * share
			item[0].visible = powered and share > 0.0
