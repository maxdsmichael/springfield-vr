extends RefCounted
## The air inside each building of the town, and what it leaves on that building's windows.
##
## Every building with window glass has air of its own: one body of it, with the building's walls, its
## heating and whoever is in it. A home is kept warm round the clock. A shop or an office is warm while it
## is open and lets itself cool at night. A church is only kept from freezing between services. A
## warehouse has no heating at all. Homes differ a little in their thermostat, their damp and their glass,
## and some have storm windows. The same weather then frosts one building and leaves the next clear, for
## the reason it would in a street.
##
## Nothing here knows what a blizzard is. It sees the cold and the wind out of doors (lib/climate/outdoors.gd),
## the hour, and whether the block has power.

const MoistAir := preload("res://lib/climate/moist_air.gd")
const Pane := preload("res://lib/climate/pane.gd")
const Space := preload("res://lib/climate/space.gd")
const Outdoors := preload("res://lib/climate/outdoors.gd")

const FLOOR := 100.0         # m2: every figure below is for this much floor, so one size of building does for all
const GROUND := 10.0         # degrees C a metre down
const STILL := 8.0           # W/(m2 K) on the room side of a pane, as in lib/climate/house_air.gd
const RIM_STILL := 5.5
const SASH_FRAME := 2.5
const SHEET := 3.0           # mm of window glass
const PLATE := 6.0           # mm of a shop's plate glass
const STORM := .16           # m2 K/W: the gap between a window and the storm window outside it
const RIM := .33             # of a window is within a hand's width of its frame
const SUN := .12
const DAMP_STORE := 8.0
const SOAK := 3600.0
const SEEN := 1.0 / 64.0
const RESTS := 2e-5          # degrees a second
const EACH := 20             # buildings stepped each time the clock ticks: the whole town in under three seconds

# Each kind of building, for 100 m2 of floor:
#   walls and roof (W/K), floor to the ground (W/K), glass (m2), air changes an hour and more for each m/s
#   of wind, vapour from who is in it (kg/s), what the heating can give (W), lamps and people (W),
#   fabric (J/K), ceiling (m), thermostat while open and while shut (degrees C), open from and to (hours).
# A thermostat of -99 is no heating. Open from 0 to 24 is always.
const HOME := [66.0, 17.0, 11.5, .35, .035, 4.5e-5, 10500.0, 400.0, 11.0e6, 2.6, 20.5, 20.5, 0.0, 24.0]
const FLATS := [45.0, 5.0, 12.0, .30, .03, 6.0e-5, 9000.0, 500.0, 13.0e6, 2.6, 20.5, 20.5, 0.0, 24.0]
const SHOP := [70.0, 17.0, 22.0, .50, .06, 2.0e-5, 12000.0, 900.0, 14.0e6, 3.2, 19.5, 14.0, 8.0, 21.0]
const ALL_NIGHT := [70.0, 17.0, 22.0, .60, .06, 2.5e-5, 12000.0, 1200.0, 14.0e6, 3.2, 19.5, 19.5, 0.0, 24.0]
const TAVERN := [70.0, 17.0, 8.0, .50, .05, 9.0e-5, 12000.0, 900.0, 14.0e6, 3.0, 20.0, 14.0, 15.0, 26.0]
const OFFICE := [60.0, 15.0, 16.0, .25, .02, 1.5e-5, 10000.0, 1000.0, 16.0e6, 3.0, 20.5, 13.0, 7.0, 18.0]
const SCHOOL := [70.0, 17.0, 18.0, .30, .03, 3.0e-5, 11000.0, 800.0, 16.0e6, 3.2, 20.0, 12.0, 7.0, 16.0]
const CHURCH := [110.0, 25.0, 8.0, .30, .04, 0.0, 9000.0, 0.0, 22.0e6, 7.0, 8.0, 8.0, 0.0, 24.0]
const SHED := [400.0, 50.0, 4.0, 1.0, .2, 0.0, 0.0, 0.0, 20.0e6, 6.0, -99.0, -99.0, 0.0, 24.0]
# A building with no heating is two things, not one. Its air is whatever the wind brings through it,
# within minutes. Its floor and its stock stay mild for hours and are damp. Its bare walls are nearly as
# cold inside as its glass, and there is sixty times more of them: they take the frost first.
const BARE := 1.6            # W/(m2 K) through one skin of brick or boards
const BARE_COVER := .45      # the m2 K/W that skin puts between its inner face and the weather
const BARE_HOLDS := 16000.0  # J/(m2 K) of it
const LIGHT := 1.0e6         # J/K of what warms and cools with the air in such a building
const BOND := 3.0            # W/(m2 K) between a floor and the air over it
const SLOW_SOAK := 43200.0   # seconds a dry concrete floor takes to give up its damp: half a day
const SHED_STORE := 4.0
const KINDS := {"house": HOME, "flanders": HOME, "milhouse": HOME, "mansion": HOME, "apartment": FLATS,
		"shop": SHOP, "king-toots": SHOP, "kwik": ALL_NIGHT, "moes": TAVERN,
		"office": OFFICE, "plant": OFFICE, "plant-office": OFFICE, "school": SCHOOL, "school-commons": SCHOOL,
		"church": CHURCH, "warehouse": SHED}
const HOMES := ["house", "flanders", "milhouse", "mansion", "apartment"]


class Lot extends "res://lib/climate/space.gd":
	var id := ""
	var kind := ""
	var index := 0             # in the town's list of lots: the power grid knows it by this
	var slot := Vector2i.ZERO  # its texel in the table the glass reads
	var loss := 0.0
	var soil := 0.0
	var glass := 0.0
	var leaks := Vector2.ZERO
	var damp := 0.0
	var heater := 0.0
	var gains := 0.0
	var warm := 0.0            # thermostat while open,
	var cool := 0.0            # and while shut
	var hours := Vector2.ZERO
	var storm := false         # storm windows outside the glass
	var middle: Pane
	var rim: Pane
	var sent := Vector4.ZERO
	var heating := 0.0         # W, the last time it was looked at
	var skin: Pane             # the inner face of the walls of a building with no heating
	var stock := 0.0           # J/K of its floor and what stands on it,
	var mass := 0.0            # their degrees C,
	var bond := 0.0            # and the W/K between them and its air
	var footing := 0.0         # W/K from them to the ground


var lots: Array[Lot] = []
var clock: Node
var table: ImageTexture
var _image: Image
var _by_id := {}
var _town: Object
var _sky: Outdoors
var _next := 0
var _owed := 0.0             # simulated seconds since the buildings now due were last stepped
var _stale := false          # the table has a texel the glass has not seen
var _quiet := 0              # buildings in a row that had nothing to show for their step


func setup(town: Node, the_clock: Node) -> void:
	_town = town
	clock = the_clock
	_sky = clock.sky
	var lights: Node = town.shells.lights
	var widest := 1
	for id: String in lights.glazed:
		widest = maxi(widest, lights.glazed[id][1] + 1)
	for i in town.lots.size():
		var site: Dictionary = town.lots[i]
		if not lights.glazed.has(site.id) or not KINDS.has(site.kind):
			continue
		var place: Array = lights.glazed[site.id]
		var lot := _make(site, i)
		lot.slot = Vector2i(place[1], lights.rows.get(place[0], 0))
		lots.append(lot)
		_by_id[site.id] = lot
	if lots.is_empty():
		return
	_image = Image.create(widest, maxi(1, lights.rows.size()), false, Image.FORMAT_RGBA8)
	_image.fill(Color(0, 0, 0, 0))
	table = ImageTexture.create_from_image(_image)
	lights.glazing.set_shader_parameter("films", table)
	lights.glazing.set_shader_parameter("films_size", Vector2(_image.get_width(), _image.get_height()))
	town.grid.power_changed.connect(wake.unbind(2))
	clock.enrol(self)
	# The town is built after the first forecast. Its buildings have had the same day as the house.
	settle()


# One building. Its kind gives the figures. Its name gives the small differences between neighbours: the
# same building is the same every time the town is made.
func _make(site: Dictionary, index: int) -> Lot:
	var k: Array = KINDS[site.kind]
	var lot := Lot.new(FLOOR * k[9], 18.0, .005)
	var dice := hash(site.id)
	var home: bool = site.kind in HOMES
	lot.id = site.id
	lot.kind = site.kind
	lot.index = index
	lot.loss = k[0]
	lot.soil = k[1]
	lot.glass = k[2]
	lot.leaks = Vector2(k[3], k[4])
	lot.heater = k[6]
	lot.gains = k[7]
	lot.fabric = k[8]
	lot.buffer = DAMP_STORE
	lot.soak = SOAK
	lot.hours = Vector2(k[12], k[13])
	# One household likes it at 19 and the next at 22. One dries its washing indoors.
	lot.warm = k[10] + (((dice >> 3) % 7) - 3) * .5 if home else k[10]
	lot.cool = lot.warm if home else k[11]
	lot.damp = k[5] * (.6 + .2 * ((dice >> 7) % 5)) if home else k[5]
	# Three homes in ten, and half the offices, have a second sheet outside the first.
	lot.storm = (home and (dice >> 11) % 10 < 3) or (k == OFFICE and (dice >> 11) % 2 == 0)
	var sheet := PLATE if k == SHOP or k == ALL_NIGHT else SHEET
	lot.middle = Pane.new(lot.glass * (1.0 - RIM), sheet, 18.0)
	lot.rim = Pane.new(lot.glass * RIM, sheet, 18.0)
	lot.rim.edge_loss = SASH_FRAME
	if lot.storm:
		lot.middle.outer_cover = STORM
		lot.rim.outer_cover = STORM
	if lot.heater == 0.0:
		lot.skin = Pane.new(lot.loss / BARE, 1.0, 18.0)
		lot.skin.capacity = BARE_HOLDS
		lot.skin.outer_cover = BARE_COVER
		lot.loss = 0.0
		lot.stock = lot.fabric
		lot.fabric = LIGHT
		lot.bond = BOND * FLOOR
		lot.footing = lot.soil
		lot.soil = 0.0
		lot.mass = GROUND
		lot.buffer = SHED_STORE
		lot.soak = SLOW_SOAK
	return lot


## A block lost or got its power.
func wake() -> void:
	clock.wake()


func air_of(id: String) -> Lot:
	return _by_id.get(id)


## Is this building kept warm at this hour? For a report and a test: the model does not ask.
func heated(lot: Lot, hour: float) -> bool:
	return lot.heater > 0.0 and _aim(lot, hour) > 12.0


## As after some hours of this weather, with a grey day of the same season before it
## (lib/climate/house_air.gd does the same for the rooms of the house).
func settle() -> void:
	if lots.is_empty():
		return
	var hour: float = _town.house.solar_hour
	_sky = clock.mild()
	for lot in lots:
		lot.middle.wipe()
		lot.rim.wipe()
		for i in 12:
			_step(lot, 1e5, hour, false)
		var outer := MoistAir.wind_film(_sky.wind)
		lot.middle.rest(lot.temp, STILL, _sky.temp, outer)
		lot.rim.rest(lot.temp, RIM_STILL, _sky.temp, outer)
		# The dampest flats have wet window rims all winter. They start wet, or the town's air would
		# spend its first hours awake while they filled.
		lot.middle.stand(lot.ratio)
		lot.rim.stand(lot.ratio)
		if lot.skin:
			lot.skin.wipe()
			lot.skin.rest(lot.temp, STILL, _sky.temp, outer)
	clock.aim(_sky)
	for i in 36:
		_sky.advance(300.0)
		for lot in lots:
			_step(lot, 300.0, hour, true)
	_sky = clock.sky
	_owed = 0.0
	_quiet = 0
	for lot in lots:
		_show(lot)
	_send()


func advance(dt: float) -> bool:
	if lots.is_empty():
		return false
	# A few buildings each tick, in turn. Each is stepped over all the time since its last turn: a
	# building changes over minutes, and the equations are solved for the end of the step.
	var since := dt * ceilf(float(lots.size()) / EACH)
	var hour: float = _town.house.solar_hour
	for i in mini(EACH, lots.size()):
		var lot := lots[_next]
		_next = (_next + 1) % lots.size()
		var was := lot.temp
		_step(lot, since, hour, true)
		if _show(lot) or absf(lot.temp - was) > RESTS * since:
			_quiet = 0
		else:
			_quiet += 1
	_send()
	# At rest once every building has had a turn with nothing to show for it.
	return _quiet < lots.size()


func _aim(lot: Lot, hour: float) -> float:
	var open := hour >= lot.hours.x and hour < lot.hours.y
	# A tavern is open past midnight.
	if lot.hours.y > 24.0 and hour < lot.hours.y - 24.0:
		open = true
	return lot.warm if open else lot.cool


func _step(lot: Lot, dt: float, hour: float, glass: bool) -> void:
	var sky := _sky
	var outer := MoistAir.wind_film(sky.wind)
	var aim := _aim(lot, hour)
	var open := aim == lot.warm
	lot.begin()
	lot.link(lot.loss, sky.temp)
	lot.link(lot.soil, GROUND)
	lot.flow((lot.leaks.x + lot.leaks.y * sky.wind) * lot.volume * MoistAir.density(sky.temp) / 3600.0, sky.temp, sky.ratio)
	lot.heat(lot.gains * (1.0 if open else .25) + SUN * sky.sun * lot.glass)
	lot.vapour(lot.damp * (1.0 if open else .3))
	if lot.skin:
		lot.link(lot.bond, lot.mass)
	if glass:
		lot.middle.step(dt, lot.temp, lot.ratio, STILL, sky.temp, outer)
		lot.rim.step(dt, lot.temp, lot.ratio, RIM_STILL, sky.temp, outer)
		lot.heat(-lot.middle.heat_taken - lot.rim.heat_taken)
		lot.vapour(-lot.middle.vapour_taken - lot.rim.vapour_taken)
		if lot.skin:
			lot.skin.step(dt, lot.temp, lot.ratio, STILL, sky.temp, outer)
			lot.heat(-lot.skin.heat_taken)
			lot.vapour(-lot.skin.vapour_taken)
	else:
		lot.link(lot.glass / (1.0 / STILL + 1.0 / outer + lot.middle.outer_cover), sky.temp)
		if lot.skin:
			lot.link(lot.skin.area / (1.0 / STILL + 1.0 / outer + BARE_COVER), sky.temp)
	# The heating gives what the thermostat asks, up to what it has. A blower needs power.
	lot.heating = 0.0
	if lot.heater > 0.0 and _town.grid.has_power(lot.index):
		lot.heating = lot.thermostat(dt, aim, lot.heater * .5, lot.heater)
	lot.finish(dt)
	if lot.skin:
		# The floor follows its air and the ground, slowly, and its damp is at its own temperature.
		var hold := lot.stock / dt
		lot.mass = (hold * lot.mass + lot.bond * lot.temp + lot.footing * GROUND) / (hold + lot.bond + lot.footing)
		lot.store_at = lot.mass


# True if its glass looks different now.
func _show(lot: Lot) -> bool:
	var film := Vector4(lot.middle.mist(), lot.rim.mist(), lot.middle.rime(), lot.rim.rime()).snappedf(SEEN)
	if film == lot.sent:
		return false
	lot.sent = film
	_image.set_pixel(lot.slot.x, lot.slot.y, Color(film.x, film.y, film.z, film.w))
	_stale = true
	return true


func _send() -> void:
	if _stale:
		_stale = false
		table.update(_image)
