# The PC town shares the house player, physics, hand tools, clocks and weather.
extends "res://main.gd"

const Grammar := preload("res://town/exteriors/grammar.gd")
var lots: Array = []
var index := {}
var roads := {}
var terrain := preload("res://town/terrain/terrain.gd").new()
var destinations := {}
var green := preload("res://town/flora/planter.gd").new()    # everything planted joins this. streetscape.gd finishes it
var grid: Node
var channels: Node3D
var streets: Node3D
var storefronts := preload("res://town/lots/lots.gd").new()
var accents := preload("res://town/lights/fixtures.gd").new()
var shells := preload("res://town/exteriors/exteriors.gd").new()
var indoors: RefCounted    # the air inside the town’s buildings
var _cells := {}
var travel := preload("res://town/travel/travel.gd").new()
var organ := preload("res://town/organ/organ.gd").new()
var car := preload("res://town/vehicle/car.gd").new()
var family: Array[Node3D] = []      # cars: the pink sedan and the wagon (town/vehicle/family_car.gd)
var mirrors: Node3D                 # cars: of the one you sit in, on the PC look (town/vehicle/rear_view.gd)
# board
var board_ride := preload("res://lib/interact/board_ride.gd").new()
# board end
var console := preload("res://town/console/console.gd").new()
var opening := preload("res://town/opening/director.gd").new()
var landscape := preload("res://town/seasons/landscape.gd").new()
var festivals := preload("res://town/seasons/festivals.gd").new()
var squalls := preload("res://town/seasons/squalls.gd").new()
var seasons := preload("res://town/seasons/calendar.gd").new()
var light := preload("res://town/sky/daylight.gd").new()
var picture := preload("res://town/picture_detail.gd").new()
var _weather_step := Timer.new()
var _night := false
var _porch := true
var _dull := Vector4.ZERO
var lamps := 0.0      # how much of the street lamps' light shows: none by day or in a power cut, all of it by night


func _ready() -> void:
	set_meta("town", true)
	super._ready()
	if lots.is_empty():
		get_tree().quit(1)
		return
	_sun_shadows()
	_build_city()
	picture.setup(self)


# Called while reading the manifest, before the rain shadow is baked.
func load_plan(plan: Dictionary) -> void:
	preload("res://town/works/site.gd").place(plan)
	roads = plan.roads
	lots = plan.lots
	# The street slab is a metre thick. Leave the stairs open and bridge
	# the chamber and its doorway with a thinner, walkable roof.
	if plan.layout.yards.has("flanders-steps") and plan.layout.rooms.has("flanders-shelter"):
		var steps: Array = plan.layout.yards["flanders-steps"]
		var room: Array = plan.layout.rooms["flanders-shelter"]
		roads.stairwell = Rect2(steps[0][0], steps[0][2], steps[1][0] - steps[0][0], steps[1][2] - steps[0][2])
		roads.shelter_roof = Rect2(room[0][0], room[0][2], room[1][0] - room[0][0], steps[0][2] - room[0][2])
		roads.roof_depth = roads.floor - room[1][1]
		plan.layout.ground_holes = [roads.stairwell, roads.shelter_roof]
	var markers := Node3D.new()
	markers.name = "Waypoints"
	add_child(markers)
	var facades := []
	for i in lots.size():
		var lot: Dictionary = lots[i]
		index[lot.id] = i
		var r: Array = lot.rect
		lot.rect = Rect2(r[0], r[1], r[2], r[3])
		var cell := Vector2i((lot.rect.get_center() / 48.0).floor())
		if not _cells.has(cell):
			_cells[cell] = []
		_cells[cell].append(i)
		for key in ["entry", "outlet", "grate"]:
			var a: Array = lot[key]
			lot[key] = Vector3(a[0], a[1], a[2])
	var now := Time.get_ticks_msec()
	terrain.build(roads, lots)
	terrain.publish()
	print("TERRAIN READY | ", Time.get_ticks_msec() - now, " ms")
	landscape.understory.land = terrain
	for lot: Dictionary in lots:
		# The house stands on its own slab. Every other building goes up with its pad.
		lot.floor += lot.pad
		lot.entry.y += lot.pad
		lot.outlet.y += lot.pad
		lot.grate.y = terrain.G + terrain.ground(lot.grate.x, lot.grate.z)
		if lot.kind in Grammar.HOMES:
			facades.append_array(Grammar.shelters(lot))
		if not lot.special:
			facades.append(lot)
			continue
		_mark(markers, lot.id + " entrance", lot.entry)
		if lot.id == "school-commons":
			for z: float in [lot.rect.position.y - .92, lot.rect.end.y]:   # its canopies keep the rain off
				facades.append({"rect": Rect2(lot.entry.x - 1.6, z, 3.2, .92), "floor": lot.floor, "height": 2.88})
		if lot.id in ["plant-office", "school-commons"]:
			continue   # part of the stop next door
		var at := _on_ground(lot.entry + Vector3.BACK * 3.5)
		if lot.id == "home":
			at = Vector3(6, -.34, 11)
		destinations[lot.id] = at
		_mark(markers, lot.id + " arrival", at)
	destinations.roof = Vector3(103.81, 3.294, -.14)
	destinations.cooler = Vector3(105.12, -.34, -3)
	destinations.square = Vector3(-55, -.34, 82.4)
	destinations.music = preload("res://town/opening/music.gd").ROOM * Vector3(.25,0,-2.2)
	for id: String in ["row-03", "E3-s2"]:
		destinations[id] = _on_ground(lots[index[id]].entry + Vector3.BACK * 3.6)
	plan.layout.facades = facades
	plan.layout.erase("paving")   # the town's own paint gets wet. A second film would end at the lot line


func _on_ground(at: Vector3) -> Vector3:
	return Vector3(at.x, terrain.G + terrain.ground(at.x, at.z), at.z)


func _mark(group: Node3D, place: String, point: Vector3) -> void:
	var marker := Marker3D.new()
	marker.name = place
	marker.position = point
	group.add_child(marker)


func _attach(node: Node, label: String) -> void:
	node.name = label
	add_child(node)


func _build_city() -> void:
	var now := Time.get_ticks_msec()
	head.far = 1700.0
	_horizon()
	var cooling := preload("res://town/sky/cooling.gd").new()
	_attach(cooling, "Cooling towers")
	cooling.setup(lots[index.plant])
	var road := preload("res://town/roads.gd").new()
	_attach(road, "Roads")
	road.setup(self, roads, lots)
	_attach(shells, "Architecture")
	shells.setup(self, lots, house.layout.windows)
	var square := preload("res://town/opening/square.gd").new()
	_attach(square, "Town square")
	square.setup(self)
	var swing := preload("res://town/fronts/swing.gd").new()
	_attach(swing,"Tavern entrance")
	swing.setup(head, lots[index.moes].entry, shells.paint)
	var entrances := preload("res://town/fronts/entrances.gd").new()
	_attach(entrances, "Entrances")
	entrances.setup(self, lots)
	var parks := preload("res://town/parks/parks.gd").new()
	_attach(parks, "Parks")
	parks.setup(self, roads, lots)
	var birds := preload("res://town/birds/birds.gd").new()
	_attach(birds, "Pigeons")
	birds.setup(self, lots)
	var ground := preload("res://town/grounds/grounds.gd").new()
	_attach(ground, "Grounds")
	ground.setup(self, lots)
	var gardens := preload("res://town/landscape/landscape.gd").new()
	_attach(gardens, "Gardens")
	gardens.setup(self, roads, lots)
	var parked := preload("res://town/parked/parked.gd").new()
	_attach(parked,"Parking")
	parked.setup(self, roads, lots)
	_attach(storefronts, "Storefronts")
	storefronts.setup(shells.lights, lots, green)
	preload("res://town/lots/marquee.gd").install(self)
	streets = preload("res://town/streetscape/streetscape.gd").new()
	_attach(streets, "Street furniture")
	streets.setup(self, roads, lots)
	var valley := preload("res://town/valley/valley.gd").new()
	_attach(valley, "Valley")
	valley.setup(self)
	grid = preload("res://town/utilities/grid.gd").new()
	_attach(grid, "Public services")
	grid.setup(self, lots)
	var signs := preload("res://town/wayfinding/wayfinding.gd").new()
	_attach(signs, "Hall signs")
	signs.setup(self, lots)
	var office := preload("res://town/office/office.gd").new()
	_attach(office, "Executive wing")
	office.setup(self, lots)
	var estate := preload("res://town/estate/estate.gd").new()
	_attach(estate,"Manor trim")
	estate.setup(self,lots)
	var grocer := preload("res://town/grocer/grocer.gd").new()
	_attach(grocer, "Groceries")
	grocer.setup(self, lots)
	var taproom := preload("res://town/taproom/taproom.gd").new()
	_attach(taproom, "Back bar")
	taproom.setup(self, lots)
	var instruments := preload("res://town/taproom/music_store.gd").new()
	_attach(instruments, "King Toot's")
	instruments.setup(lots[index["king-toots"]], shells.paint)
	var works := preload("res://town/works/works.gd").new()
	_attach(works, "Turbine hall")
	works.setup(self, lots)
	_attach(console, "Break time")
	console.setup(self, lots[index.plant])
	var homes := preload("res://town/domestic/domestic.gd").new()
	_attach(homes, "Neighborhood interiors")
	homes.setup(self, lots)
	_attach(accents,"Street and task lighting")
	accents.setup(self,lots)
	var meter_link := preload("res://town/services.gd").new()
	_attach(meter_link,"Service lines")
	meter_link.setup(grid,index)
	var slush := preload("res://town/slush/slush.gd").new()
	_attach(slush, "Slush")
	slush.setup(self, lots)
	grid.power_changed.connect(_district)
	for room: String in house.layout.town_rooms:
		house.get_node(room).set_meta("district_on",true)
	channels = preload("res://town/runoff/runoff.gd").new()
	_attach(channels, "Rain channels")
	channels.setup(self, lots, grid)
	_weather_step.wait_time = .2
	_attach(_weather_step, "Catchment clock")
	_weather_step.timeout.connect(_rain)
	_attach(travel, "Travel")
	travel.setup(self, destinations)
	var net := preload("res://town/terrain/net.gd").new()
	_attach(net, "Safety net")
	net.setup(self, destinations)
	_attach(car, "Family sedan")
	var christmas := Settings.pc_detail and "--christmas" in OS.get_cmdline_user_args()
	car.setup(self, Vector3(-11 if christmas else 7,-.34,15))
	# cars: the two family cars can drive
	for b: Node in house.behaviours:
		if "car" in b and b.car:
			b.car.start(self)
			family.append(b.car)
	var driver := preload("res://town/vehicle/driver.gd").new()
	add_child(driver)
	driver.setup(self, car, family)
	# cars end
	# board: it waits by the front walk, nose to the street and clear of the letter box, and it carries you
	_attach(board_ride, "Board ride")
	for b: Node in house.behaviours:
		if b.name.begins_with("skateboard"):
			board_ride.setup(self, player, b)
			board_ride.lay(Vector3(6.6, -.34, 8.6), PI - .26)
	opening.visibility_changed.connect(func() -> void: board_ride.leave_picture(opening.visible))
	# board end
	if not get_viewport().use_xr:
		var meter := preload("res://town/instruments/panel.gd").new()
		_attach(meter, "Public works")
		meter.setup(self, lots, grid)
	_attach(opening, "Opening")
	opening.setup(self)
	_attach(landscape, "Seasonal landscape")
	landscape.setup(self)
	var life := preload("res://town/life/life.gd").new()
	_attach(life, "Signs of life")
	life.setup(self)
	preload("res://town/home/home.gd").snow(self, weather.fall.drive)
	preload("res://town/home/home.gd").sump(weather.runoff)
	preload("res://town/home/home.gd").fronts(house)
	_attach(festivals, "Holiday lights and decorations")
	festivals.setup(self)
	_attach(squalls, "Town weather")
	squalls.setup(self)
	_attach(seasons, "Seasons")
	seasons.setup(self)
	_attach(organ, "Pipe organ")
	organ.setup(self)
	Stuff.dress(self)       # after the weather paint: rooms, instruments, whatever keeps a plain paint of its own
	light.setup(self)
	house.daylight_changed.connect(_daylight)
	# The house app moves the sun for its own rooms when cloud or lightning passes. These come after it.
	weather.cloud_cover_changed.connect(func() -> void: light.set_hour(house.solar_hour))
	weather.lightning_changed.connect(light.flash)
	weather.supply_changed.connect(_supply)
	weather.climate_changed.connect(_climate)
	_climate()
	# cars: their mirrors show the town with the light it has now
	if Settings.pc_detail and family:
		mirrors = preload("res://town/vehicle/rear_view.gd").new()
		_attach(mirrors, "Car mirrors")
		mirrors.setup(self, family[0]._one.DRIVER_EYE_LOCAL)
	# cars end
	# Air of its own for every building with windows, and what it leaves on them (lib/climate/town_air.gd).
	indoors = preload("res://lib/climate/town_air.gd").new()
	indoors.setup(self, weather.climate)
	var parcels := []
	if christmas and driver._pink:
		var route: Node = load("res://town/christmas/delivery.gd").new()
		_attach(route, "Santa's Route")
		route.setup(self, driver._pink)
		parcels = route.parcels.values()
	if Stuff.on() and not family.is_empty():
		var reflection := preload("res://town/vehicle/window_reflection.gd").new()
		_attach(reflection, "Car window reflection")
		reflection.setup(self, parcels)
	print("TOWN READY | ",lots.size()," buildings | ", destinations.size()," arrivals | ",Time.get_ticks_msec()-now," ms, hills ",terrain.spent," ms")


# Recentring the headset during the film moves the screen. You are put back where you stood afterwards.
func _spawn() -> void:
	if opening.playback.running():
		opening.playback.recenter(true)
	else:
		super._spawn()


# You may sit in the film: there too the screen comes to you, not you to the seat.
func _recentred() -> void:
	if opening.playback.running():
		_spawn()
	# cars
	elif car.driving:                    # its seat is its own
		car.recentre()
	# cars end
	else:
		super._recentred()


func _horizon() -> void:
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://town/sky/suburbs.gdshader")
	sky.set_shader_parameter("cloud_atlas", preload("res://textures/clouds.png"))
	sky.set_shader_parameter("overcast",house.overcast)
	house.sky_materials.append(sky)
	house._push_sky_uniforms()
	house.set_moon_date(Time.get_date_dict_from_system())
	var dome := SphereMesh.new()
	dome.radius = 1050
	dome.height = 2100
	dome.material = sky
	var horizon := MeshInstance3D.new()
	horizon.mesh = dome
	horizon.position = Vector3(30,0,89)
	horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_attach(horizon, "Skyline")


# A single near map covering 14 m left visible steps under thin projections.
# Concentrate the first two maps on doorways, storefronts and the opposite
# sidewalk. The last reaches a whole block, or the end of a street looks unlit.
func _sun_shadows() -> void:
	sun.light_cull_mask &= ~preload("res://town/home/home.gd").SUNLESS
	sun.directional_shadow_max_distance = 62.0
	if not Settings.pc_detail or RenderingServer.get_current_rendering_method() != "forward_plus":
		sun.directional_shadow_split_1 = .23
		sun.shadow_blur = 1.2
		sun.shadow_normal_bias = .52
		return
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_split_1 = .05
	sun.directional_shadow_split_2 = .135
	sun.directional_shadow_split_3 = .29   # 32 m: the way to the school is still in the fine part
	sun.directional_shadow_blend_splits = true
	# Keep the shadow attached to the sill even in the coarser street view.
	sun.shadow_bias = .05
	# Less, and a wall that the noon sun only grazes shades itself in fine stripes.
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.0
	# These affect every viewport. Select once at town startup, including the
	# cinema. Both eyes share the same detail.
	var device := RenderingServer.get_rendering_device()
	if device and device.limit_get(RenderingDevice.LIMIT_MAX_TEXTURE_SIZE_2D) >= 8192:
		RenderingServer.directional_shadow_atlas_set_size(8192, true)
	# One step above this looks the same and costs up to 0.7 ms more.
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)


# Hands and thrown things feel best with two steps to a picture. On Low there is one, as on the Quest, where the
# runtime says how fast its pictures come. A wrong guess would leave pictures without a step.
func _pc_rate(rate: float) -> void:
	super._pc_rate(rate)
	if settings.value("detail") == "low" and roundi(rate) in [72, 80, 90]:
		Engine.physics_ticks_per_second = roundi(rate)


func _daylight(hour: float) -> void:
	_night = hour < 6.1 or hour >= 18.0
	shells.lights.set_hour(hour)
	accents.set_hour(hour)
	_light_lamps(hour)
	var day := smoothstep(5.8,7.4,hour) * (1.0-smoothstep(17.3,19.4,hour))
	light.set_hour(hour)
	festivals.set_hour(hour)
	seasons.motoring.set_night(_night)
	squalls.set_hour(hour)
	shells.lights.set_daylight(day * (1.0 - house.overcast * .48), landscape._low, landscape._high)
	var low: Color = landscape._low
	var dull := Vector4(low.r, low.g, low.b, day * smoothstep(.35, .8, house.overcast))
	if dull != _dull:
		_dull = dull
		for panes: Array in house._window_paints.values():
			for pane: ShaderMaterial in panes:
				pane.set_shader_parameter("dull", dull)
	# The lamp at 742's door keeps the hours of the others, until somebody works its switch.
	var porch: bool = shells.lights.porch(hour, 0)
	if porch != _porch:
		_porch = porch
		house.light(house.get_node("front-porch"), porch)


func _light_lamps(hour: float) -> void:
	lamps = shells.lights.dusk(hour) if weather.supplied else 0.0
	if streets:
		streets.set_night(lamps)
		landscape.set_night(lamps)


# Lightning takes out the whole town, number 742 among the others (weather.gd).
func _supply(on: bool) -> void:
	grid.trip(on)
	_light_lamps(house.solar_hour)
	landscape.relight()
	get_node("Valley")._light_up()


func _climate() -> void:
	seasons.dress(weather.season, weather.mode, seasons.holiday)
	_daylight(house.solar_hour)
	run_off()


# Rain or melting snow has begun or ended.
func run_off() -> void:
	if grid:
		_rain()
		if weather._rate() > 0:
			_weather_step.start()
		else:
			_weather_step.stop()


func _rain() -> void:
	var rate := weather._rate()
	grid.set_rain(rate)
	channels.set_rain(rate)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_F1: seasons.forecast("summer", "clear")
		KEY_F2: seasons.forecast("summer", "rain")
		KEY_F3: seasons.forecast("summer", "storm")
		KEY_F4: seasons.forecast("winter", "snow")
		KEY_F5: seasons.time_of_day("day" if _night else "night")
		KEY_F6: seasons.time_of_day("twilight")
		KEY_F7: seasons.forecast("summer", "hurricane")
		KEY_F8:
			if grid:
				var site := nearest_site(head.global_position)
				grid.set_power(lots[site].block, not grid.has_power(site))


func nearest_site(at: Vector3) -> int:
	var point := Vector2(at.x, at.z)
	var cell := Vector2i((point / 48.0).floor())
	var best := INF
	var site := 0
	for x in range(cell.x-1,cell.x+2):
		for z in range(cell.y-1,cell.y+2):
			var key := Vector2i(x,z)
			if not _cells.has(key):
				continue
			for i: int in _cells[key]:
				var r: Rect2 = lots[i].rect
				var d := point.distance_squared_to(point.clamp(r.position, r.end))
				if d < best:
					site = i
					best = d
	return site


# Which building's district feeds a lamp in the street, a park or at the edge of town: one in the same block.
# A park has none, so it hangs on the nearest.
func feeder(at: Vector3) -> int:
	var i := clampi(roads.xs.bsearch(at.x) - 1, 0, roads.xs.size() - 2)
	var j := clampi(roads.zs.bsearch(at.z) - 1, 0, roads.zs.size() - 2)
	var block := String.chr(65 + i) + str(1 + j)
	var site := lots.find_custom(func(lot: Dictionary) -> bool: return lot.block == block)
	return site if site >= 0 else nearest_site(Vector3(roads.xs[i] + roads.xs[i + 1], 0, roads.zs[j] + roads.zs[j + 1]) * .5)


func _district(block: String, powered: bool) -> void:
	shells.lights.set_power(block,powered)
	streets.set_power(block, powered)
	festivals.set_power(block, powered)
	if block == lots[index.home].block:
		house.set_district(powered)
	for room: String in house.layout.town_rooms:
		var key := "moes" if room.begins_with("moes-") else room
		if room.begins_with("flanders-"):
			key = "flanders"
		if lots[index[key]].block == block:
			var shell := house.get_node(room) as Node3D
			shell.set_meta("district_on", powered)
			house._refresh_room_light(shell)
			for script: Node in house.behaviours:   # a machine in it stops talking
				if script.has_method("district_changed") and script.get_meta("room") == shell:
					script.district_changed(powered)
