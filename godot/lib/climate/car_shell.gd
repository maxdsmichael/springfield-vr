extends RefCounted
## The outside of one car and what the weather leaves on it: snow, meltwater, hard ice and hoar frost,
## on the bonnet, the roof, the boot lid and every pane of glass.
##
## Nothing here says "snow now". Snow comes down as fast as the sky says. Each part is as warm as the
## engine, the cabin and the weather make it, and melts what lands on it or lets it lie
## (lib/climate/surface.gd). What stays wet freezes on when the part falls below zero. On a clear,
## still night the roof and the glass go colder than the air and take hoar frost from it.
##
## The driver's say is physical: the heater warms the glass from inside, the wipers push light snow,
## the wind of the road carries dry snow off, and a brush or a scraper clears what is left
## (lib/car_snow.gd, behaviours/snow_brush.gd).

const MoistAir := preload("res://lib/climate/moist_air.gd")
const Surface := preload("res://lib/climate/surface.gd")
const Pane := preload("res://lib/climate/pane.gd")
const CarSnow := preload("res://lib/car_snow.gd")

## The parts, front to back, and then the glass in the doors. lib/car_snow.gd lays its sheet over the
## first six, in this order.
enum {BONNET, SCREEN_LOW, SCREEN, ROOF, BACK, BOOT, SIDES}
const PARTS := 7

const STEEL := 3000.0        # J/(m2 K): body steel 0.8 mm thick
const GLASS := 8400.0        # J/(m2 K): 4 mm of glass, for a car that has no cabin air of its own
const BONNET_LINK := 12.0    # W/(m2 K) from the engine bay to the bonnet's steel: its air, and the engine's glow
const BAY := .6              # of the way from the street to the coolant: how warm the bay is
const ROOF_LINK := 1.2       # W/(m2 K) through the headlining
const SEALED := 5.0          # W/(m2 K) from the still air of a shut car to its glass
const LEE := .6              # of the wind's film on what is in the body's wake: the back of the car
# Snow on a moving screen. Flakes fall at about a metre a second, so a screen that drives into them
# meets several times what falls on a parked one.
const SWEEPS := .25          # more for each m/s
const HOLDS_TO := 8.0        # m/s: below this, the wind of the road moves no lying snow
const BLOWN := .004          # of the loose, dry snow that it takes each second, for each m/s over that
const BLADES_PUSH := 2.5     # kg/m2: wiper blades move this much snow and no more. A brush has to do the rest
const BLADES_REACH := .6     # of the screen that the two blades pass over
const CLEAN := .9            # of a part cleared by hand: the little that is left no longer counts
const LIFTED := .35          # radians: a lid opened this far sheds what lay on it
# kg/m2, or degrees, in one step: less than this and nothing is changing. Hoar frost grows by a few
# hundredths of a gram in a step, and that still counts: it takes a night.
const RESTS := .00005
const LAIN := 150.0          # kg/m3 at least: snow that fell some hours ago has packed a little
const SEEN := 1.0 / 32.0     # the glass paint is told when its ice has changed by this much

# How much of what falls straight down lands on a square metre of each part: its slope. Then how level
# it is: on a slope, snow that does not cling slides off. A saloon first, then an estate car, whose roof
# runs to the tail and whose back glass stands nearly upright.
const CATCH := [[1.0, .66, .66, 1.0, .6, 1.0, .08], [1.0, .66, .66, 1.0, .15, 0.0, .08]]
const LEVEL := [[1.0, .5, .5, 1.0, .5, 1.0, 0.0], [1.0, .5, .5, 1.0, .1, 1.0, 0.0]]
const WAGON_ENDS := [-.98, -.80, -.47, 2.10, 2.60]

var tops: Array[Surface] = []
var look: CarSnow            # the sheet of snow that is drawn, on a car that has a body to lay it on
var sky: RefCounted          # lib/climate/outdoors.gd
var _one: Node               # behaviours/marges_car.gd
var _wash: Node
var _kind := 0               # 0 a saloon, 1 an estate car
var _panes: Array = []       # for each part, the panes of glass it is the outside of
var _film := PackedFloat32Array()
var _air := 0.0
var _patch := PackedInt32Array()    # the cells of the sheet that the wiper blades pass over
var _ice := {}               # what each mesh's glass paint was last told
var _screen := Vector2(-1, -1)
var _wiped := -1.0           # m of snow that had come down on the screen when the blades last passed
# Glass in the doors stands upright, and all of it has one weather. A scraper clears one pane at a
# time: for each door, how much of the ice is still on its glass, and how much had formed by then.
var _left := {}
var _left_at := {}
var _clock: Node             # lib/climate/climate.gd, for a car that keeps its own time (enrol())


func fit(one: Node, the_sky: RefCounted) -> void:
	_one = one
	_wash = one.wash
	sky = the_sky
	_kind = 0 if one.sedan else 1
	_film.resize(PARTS)
	for part in PARTS:
		var top := Surface.new()
		top.capacity = GLASS if part in [SCREEN_LOW, SCREEN, BACK, SIDES] else STEEL
		top.holds = .08          # paint and glass shed water: a film of beads stays, the rest runs off
		# Glass lets most of the sun through and keeps an eighth of it. Paint keeps about two thirds.
		top.shine = .88 if top.capacity == GLASS else .35
		top.temp = sky.temp
		top.under = [BONNET_LINK, SEALED, SEALED, ROOF_LINK, SEALED, 0.0, SEALED][part]
		tops.append(top)
		_panes.append([])
	var panels: Dictionary = _wash.panels()
	var sheet := CarSnow.new()
	if sheet.fit(panels, PackedFloat32Array(WAGON_ENDS) if _kind == 1 else PackedFloat32Array()):
		look = sheet
		one.prop.add_child(look)
		_patch = look.cells_of(_swept())
		for mesh: MeshInstance3D in panels:
			_wash.inside(mesh, &"patches", look.patches())
			_wash.inside(mesh, &"patch_frame", look.frame())
	else:
		sheet.free()


## The cabin's air works out how warm these panes are. This part is their outside.
func bind(part: int, panes: Array) -> void:
	_panes[part].append_array(panes)
	tops[part].owned = false


# Points on the glass that the two blades pass over, in the car's own frame. The paint draws the same
# sector (shaders/car_glass_dirt.gdshader).
func _swept() -> PackedVector3Array:
	var points := PackedVector3Array()
	var blades: Vector4 = _wash.BLADES      # the two pivots across the car, then the blade's near and far end
	var arc: Vector2 = _wash.ARC            # where a stroke begins, and how far it turns
	for pivot: float in [blades.x, blades.y]:
		var reach := blades.z
		while reach <= blades.w:
			var angle := arc.x
			while angle <= arc.x + arc.y:
				var up := reach * sin(angle)
				points.append(Vector3(pivot - reach * cos(angle), .846 + up * .657, -1.009 + up * .754))
				angle += .04
			reach += .025
	return points


## One step of the weather on every part. out_temp, out_ratio: the air round the car. open: under the
## sky, not under a roof. engine: its coolant. cabin: the air inside. Returns true while anything changes.
func step(dt: float, out_temp: float, out_ratio: float, open: bool, speed: float, engine: float, cabin: float, wipers: bool) -> bool:
	var wind: float = sky.wind if open else 0.0
	var outer := MoistAir.wind_film(sqrt(wind * wind + speed * speed))
	var snowing: float = sky.snowfall if open else 0.0
	var raining: float = sky.rainfall if open else 0.0
	var sun: float = sky.sun if open else 0.0
	var glow: float = sky.glow if open else 0.0
	var busy := snowing > 0.0 or raining > 0.0
	_air = out_temp
	for part in PARTS:
		var top := tops[part]
		var catch: float = CATCH[_kind][part]
		var level: float = LEVEL[_kind][part]
		if catch == 0.0:
			continue
		if top.bare() and not busy and top.owned and absf(top.temp - out_temp) < .05 and glow < 1.0:
			_film[part] = outer
			continue       # nothing on it, nothing coming, and as warm as the air: it has nothing to do
		var meets := catch + (SWEEPS * speed if part in [SCREEN_LOW, SCREEN] else 0.0)
		var deep := out_temp
		match part:
			BONNET:
				deep = lerpf(out_temp, engine, BAY)
			ROOF:
				deep = cabin
			BOOT:
				pass
			_:
				if top.owned:
					deep = cabin
				else:
					var area := 0.0
					var warmth := 0.0
					for pane: Pane in _panes[part]:
						area += pane.area
						warmth += pane.area * pane.glass
					top.temp = warmth / area
		var film := outer * (LEE if part in [BACK, BOOT] else 1.0)
		_film[part] = film
		# On a slope, flakes that do not cling slide off. On a car that moves, the wind of the road
		# carries them off every part: dry powder bounces off cold paint and cold glass.
		var stays := lerpf(lerpf(sky.sticks, 1.0, level), sky.sticks, minf(1.0, speed / HOLDS_TO))
		if top.temp > 0.0 or top.water > 0.0:
			stays = 1.0      # on warm or wet glass a flake melts where it lands: none bounce off
		# A sloping pane sees less of the sky than a roof. An upright one sees half of it.
		top.step(dt, out_temp, out_ratio, film, sun * catch, glow * (.5 + .5 * level),
				snowing * meets * stays, raining * meets, sky.fresh, deep)
		# The wind of the road carries loose, dry snow off. Wet snow and snow frozen on stay.
		if speed > HOLDS_TO and top.snow > 0.0:
			top.sweep(minf(1.0, dt * BLOWN * (speed - HOLDS_TO) * (1.0 - minf(1.0, 8.0 * top.wet()))))
		busy = busy or top.moved > RESTS
	# The blades push what has come down since they last passed, if it is light enough. Blades that
	# never stop are never beaten. Blades that start under a night's snow are. They do not move ice.
	var screen := tops[SCREEN]
	if wipers and screen.snow > 0.0 and screen.fallen != _wiped:
		var since := screen.bulk if _wiped < 0.0 else minf(screen.bulk, screen.fallen - _wiped)
		if since * screen.snow / screen.bulk < BLADES_PUSH:
			_wiped = screen.fallen
			if look:
				look.wipe(_patch)
			else:
				screen.sweep(BLADES_REACH)      # a car with no body to draw: the same share, off the whole screen
	# A part that a brush has cleared, or a scraper, is clear: what the look knows, the weather now knows.
	if look:
		for part in SIDES:
			if look.cleared(part) > CLEAN and tops[part].snow > 0.0:
				tops[part].sweep(1.0)
				look.shed(part)
			if look.scraped_share(part) > CLEAN:
				tops[part].scrape(1.0)
				look.scraped[part] = 0
	for lid: Node in _one.lids:
		if lid.angle() > LIFTED:
			var part := BONNET if lid.part.name == &"moving car hood" else BOOT
			if tops[part].snow > 0.0:
				tops[part].sweep(1.0)
				if look:
					look.shed(part)
	_show()
	return busy


## What the outside of a pane of this part meets: W/(m2 K), towards how many degrees, and W/m2 that the
## glass is owed back. Where a brush or the blades have cleared the snow, that is the open air.
func meets(part: int) -> Vector3:
	var top := tops[part]
	var clear := look.cleared(part) if look and part < SIDES else 0.0
	var link := lerpf(top.face, _film[part], clear)
	if link <= 0.0:
		return Vector3(_film[part], _air, 0.0)
	return Vector3(link, lerpf(top.face * top.facing, _film[part] * _air, clear) / link, top.spare * (1.0 - clear))


## A car with no cabin air of its own keeps its own time on the clock: the one in the drive that
## cannot be driven here. The cabin steps the others (lib/climate/cabin.gd).
func enrol(clock: Node) -> void:
	_clock = clock
	clock.enrol(self)


func _under_sky() -> bool:
	return _one.car.open if _one.car else _one.sedan      # in the house, the saloon stands in the drive


func advance(dt: float) -> bool:
	var open := _under_sky()
	var out_temp: float = sky.temp
	var out_ratio: float = sky.ratio
	if not open and _clock.rooms:
		var room: RefCounted = _clock.rooms.around(_one.prop.global_position)
		if room:
			out_temp = room.temp
			out_ratio = room.ratio
	return step(dt, out_temp, out_ratio, open, absf(_one.car.speed) if _one.car else 0.0, out_temp, out_temp, _one.wipers_on)


## As it stands when a scene begins in this weather, parked and cold: under the snow that the days
## before left, if it stands under the sky.
func settle(open := _under_sky()) -> void:
	if _clock and _clock.eased:
		return      # the forecast changes in its own time: what lies on the car stays (climate.gd)
	reset(sky.temp)
	if not open or sky.lain <= 0.0:
		return
	for part in PARTS:
		var depth: float = sky.lain * CATCH[_kind][part] * lerpf(sky.sticks, 1.0, LEVEL[_kind][part])
		if depth > 0.0:
			tops[part].lie(depth * maxf(sky.fresh, LAIN), depth)
	_show()


## The car as it stands after a long time like this, with nothing on it: a new day, or Tidy.
func reset(out_temp: float) -> void:
	_wiped = -1.0
	_left.clear()
	for part in PARTS:
		tops[part].clear()
		tops[part].temp = out_temp
		tops[part].face = 0.0
	if look:
		look.reset()
	_show()


## All that lies on the car, for the film to put back when it has shown its own weather (landscape.hold).
func keep() -> Array:
	var lying := []
	for top: Surface in tops:
		lying.append(top.keep())
	return [lying, _wiped, _left.duplicate(), _left_at.duplicate(), look.keep() if look else []]


func restore(kept: Array) -> void:
	for part in PARTS:
		tops[part].restore(kept[0][part])
	_wiped = kept[1]
	_left = kept[2].duplicate()
	_left_at = kept[3].duplicate()
	if look:
		look.restore(kept[4])
	_show()


## The part of the car's top that a point of the car's own frame is over.
func part_of(point: Vector3) -> int:
	return look.part_at(point.z) if look else ROOF


## A scraper's blade at this point of the car's own frame, on the glass of the nearest door: it takes
## this share of the ice on that pane. Returns true if there was ice to take.
func scrape_door(point: Vector3, share: float) -> bool:
	var side := tops[SIDES]
	if side.ice + side.frost <= 0.0 or _one.doors.is_empty():
		return false
	var nearest: Node = null
	var gap := INF
	for door: Node in _one.doors:
		var away: float = (_one.prop.to_local(door.part.global_position) - point).length_squared()
		if away < gap:
			gap = away
			nearest = door
	var left: float = _left.get(nearest, 1.0)
	if left <= 0.0:
		return false
	_left[nearest] = maxf(0.0, left - share)
	_left_at[nearest] = side.glazed
	# Every pane scraped: the glass is clear, and the weather starts again on bare glass.
	var most := 0.0
	for door: Node in _one.doors:
		most = maxf(most, _left.get(door, 1.0))
	if most < 1.0 - CLEAN:
		side.scrape(1.0)
		_left.clear()
	_show()
	return true


func _show() -> void:
	if look:
		for part in SIDES:
			look.lie(part, tops[part].bulk, tops[part].fallen, tops[part].glazed)
	# Loose snow and water on the screen, for the blades' own marks (lib/car_wash.gd).
	var screen := Vector2(tops[SCREEN].white(), tops[SCREEN].wet() if tops[SCREEN].snow == 0.0 else 0.0).snappedf(SEEN)
	if screen != _screen:
		_screen = screen
		_wash.screen_film(screen.x, screen.y)
	# Ice and hoar frost on the glass. The body's paint has the screen and the glass behind the seats:
	# a saloon's back glass, an estate car's side glass. A door's paint has its own pane, and so has
	# the estate car's tailgate.
	var behind := tops[BACK].icy() if _kind == 0 else tops[SIDES].icy()
	var body := Vector4(tops[SCREEN_LOW].icy(), tops[SCREEN].icy(), behind, 0.0).snappedf(SEEN)
	var marks := Vector4(tops[SCREEN_LOW].glazed, tops[SCREEN].glazed, tops[BACK].glazed if _kind == 0 else 0.0, 0.0)
	_tell(_one.prop, body, marks, Vector4(tops[SCREEN_LOW].fallen, tops[SCREEN].fallen, tops[BACK].fallen, 0.0))
	var iced := tops[SIDES].icy()
	for door: Node in _one.doors:
		# New ice has formed on a pane that was scraped: it is iced again.
		if _left.has(door) and tops[SIDES].glazed - float(_left_at[door]) > .002:
			_left.erase(door)
		_tell(door.part, Vector4(0.0, 0.0, 0.0, snappedf(iced * float(_left.get(door, 1.0)), SEEN)), Vector4.ZERO, Vector4.ZERO)
	if _one._gate:
		_tell(_one._gate.part, Vector4(0.0, 0.0, 0.0, snappedf(tops[BACK].icy(), SEEN)), Vector4.ZERO, Vector4.ZERO)


# What the glass paint of one mesh was last told is kept, so that it is told only what is new.
func _tell(mesh: MeshInstance3D, ice: Vector4, marks: Vector4, fell: Vector4) -> void:
	var told: Array = _ice.get(mesh, [Vector4.ZERO, Vector4.ZERO])
	if told[0] != ice:
		_wash.inside(mesh, &"outside_ice", ice)
		_wash.inside(mesh, &"ice_formed", marks)
	# While snow comes down this changes at every step of the clock, five times a second, for the body alone.
	if told[1] != fell:
		_wash.inside(mesh, &"snow_fell", fell)
	if told[0] != ice or told[1] != fell:
		_ice[mesh] = [ice, fell]
