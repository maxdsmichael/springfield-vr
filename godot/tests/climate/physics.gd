# --headless --xr-mode off --script res://tests/climate/physics.gd
# The heat and damp of lib/climate, with no house, town or car: only the numbers.
extends SceneTree

const MoistAir := preload("res://lib/climate/moist_air.gd")
const Pane := preload("res://lib/climate/pane.gd")
const Space := preload("res://lib/climate/space.gd")
const Outdoors := preload("res://lib/climate/outdoors.gd")
const Surface := preload("res://lib/climate/surface.gd")
const Climate := preload("res://lib/climate/climate.gd")
const GroundCover := preload("res://lib/climate/ground_cover.gd")

var checks := 0
var errors := 0


func _initialize() -> void:
	_tables()
	_still_pane()
	_closed_room()
	_warm_and_cold_house()
	_thaw()
	_front()
	_what_falls()
	_snow_lies()
	_wet_then_cold()
	_ground_cover()
	_hoar_frost()
	_warm_bonnet()
	print("CLIMATE PHYSICS checks=", checks, " failures=", errors)
	quit(1 if errors else 0)


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("CLIMATE " + what)


func _near(value: float, wanted: float, slack: float, what: String) -> void:
	_check(absf(value - wanted) <= slack, "%s: %f, wanted %f" % [what, value, wanted])


# Against the steam tables.
func _tables() -> void:
	_near(MoistAir.saturation_pressure(0.0), 611.0, 1.0, "water at 0")
	_near(MoistAir.saturation_pressure(20.0), 2339.0, 6.0, "water at 20")
	_near(MoistAir.saturation_pressure(-10.0), 286.5, 1.5, "supercooled water at -10")
	_near(MoistAir.saturation_pressure_ice(-10.0), 259.9, 1.0, "ice at -10")
	_near(MoistAir.saturation_pressure_ice(-20.0), 103.2, .6, "ice at -20")
	# A room at 20 degrees and half full of vapour: 7.3 g in a kg, dew at 9.3.
	var room := MoistAir.ratio_of(20.0, .5)
	_near(room, .00726, .00006, "ratio at 20 and 50%")
	_near(MoistAir.dew_point(room), 9.3, .15, "dew point at 20 and 50%")
	_near(MoistAir.relative(20.0, room), .5, .0001, "and back")
	# Below freezing the same question gives the frost point, which is higher than the dew point would be.
	var dry := MoistAir.ratio_of(20.0, .1)
	_near(MoistAir.dew_point(dry), -11.2, .3, "frost point at 20 and 10%")
	_near(MoistAir.saturation(MoistAir.dew_point(dry)), dry, 2e-6, "the frost point is where ice holds it")
	_near(MoistAir.density(20.0), 1.204, .003, "air at 20")
	_check(MoistAir.wind_film(15.0) > 3.0 * MoistAir.wind_film(0.0), "a gale strips more heat than still air")


# A pane between a room and the frost comes to rest where the two films say.
func _still_pane() -> void:
	var pane := Pane.new(1.0, 3.0, 21.0)
	var out := MoistAir.wind_film(4.0)
	for i in 400:
		pane.step(5.0, 21.0, 0.0, 8.0, -15.0, out)
	var rest := (8.0 * 21.0 + out * -15.0) / (8.0 + out)
	_near(pane.glass, rest, .01, "single glass at rest")
	_check(pane.glass < -5.0, "one sheet of glass is nearer the frost than the room")
	_near(pane.heat_taken, 8.0 * (21.0 - rest), .05, "and the room pays for it")
	# The same weather behind a sealed double unit leaves the inner sheet above freezing.
	var double := Pane.new(1.0, 3.0, 21.0)
	double.outer_cover = .17
	for i in 400:
		double.step(5.0, 21.0, 0.0, 8.0, -15.0, out)
	_check(double.glass > 2.0 and double.glass < 9.0, "a double unit keeps its inner sheet above freezing: %f" % double.glass)
	var quick := Pane.new(1.0, 3.0, 21.0)
	quick.step(4000.0, 21.0, 0.0, 8.0, -15.0, out)
	_check(quick.glass > rest - .05 and quick.glass < 21.0, "one long step lands near the end, not past it")


# Shut a damp room behind cold glass. Every gram that leaves the air is on the glass, and none is made.
func _closed_room() -> void:
	var air := Space.new(40.0, 21.0, MoistAir.ratio_of(21.0, .45))
	var pane := Pane.new(2.0, 3.0, 5.0)
	var at_first := air.ratio * air.air()
	var mass := air.air()
	var out := MoistAir.wind_film(3.0)
	var saw_frost_grow := false
	for i in 5000:
		pane.step(5.0, air.temp, air.ratio, 8.0, -12.0, out)
		# Hold the room's warmth and take only what the glass took.
		air.ratio -= pane.vapour_taken * 5.0 / mass
		saw_frost_grow = saw_frost_grow or pane.ice > .002
	var on_glass := (pane.water + pane.ice + pane.glaze) * pane.area + pane.ran_off
	_near(air.ratio * mass + on_glass, at_first, 1e-7, "vapour is neither made nor lost")
	_check(saw_frost_grow and pane.ice > .01, "it is frost, since the glass is below freezing: %f" % pane.ice)
	_check(pane.water == 0.0, "no water lies on glass that cold")
	_near(MoistAir.dew_point(air.ratio), pane.glass, .6, "and it stops when the air is as dry as the glass is cold")
	_check(pane.rime() > .7 and pane.mist() == 0.0, "which the eye sees as frost")
	# Now dry the room. The frost goes back into the air, slowly, with nothing warming the glass.
	var before := pane.ice
	air.ratio = MoistAir.ratio_of(21.0, .03)
	for i in 3000:
		pane.step(5.0, air.temp, air.ratio, 8.0, -12.0, out)
	_check(pane.ice < before * .5, "frost sublimes into dry air")


# The same sky over two houses. This is the whole point: a warm lived-in room frosts its glass, a cold
# empty one does not.
func _warm_and_cold_house() -> void:
	var sky := Outdoors.new()
	sky.aim("winter", "blizzard", 21.0, .96)
	_check(sky.temp < -15.0 and sky.temp > -25.0, "a blizzard night is bitter: %f" % sky.temp)
	var out := MoistAir.wind_film(sky.wind)
	# Lived in: heated to 21, with the breath and cooking of a family over the outdoor damp.
	var warm := Pane.new(1.5, 3.0, 21.0)
	var lived_in := sky.ratio + .0022
	# Empty and unheated: the air inside is the air outside, a little late.
	var cold := Pane.new(1.5, 3.0, sky.temp)
	for i in 1500:
		warm.step(5.0, 21.0, lived_in, 8.0, sky.temp, out)
		cold.step(5.0, sky.temp + .5, sky.ratio, 8.0, sky.temp, out)
	_check(warm.glass < MoistAir.dew_point(lived_in), "the warm room's glass is colder than its air's frost point")
	_check(warm.rime() > .5, "the warm house frosts over: %f" % warm.rime())
	_check(cold.clear(), "the cold house has nothing on its glass: %f %f" % [cold.water, cold.ice])
	# A mild wet day: no frost anywhere, at most a little mist.
	sky.aim("winter", "rain", 13.0, .8)
	sky.settle()
	var mild := Pane.new(1.5, 3.0, 21.0)
	for i in 1500:
		mild.step(5.0, 21.0, sky.ratio + .0022, 8.0, sky.temp, MoistAir.wind_film(sky.wind))
	_check(mild.ice == 0.0, "no frost above freezing")
	# Summer: nothing at all.
	sky.aim("summer", "clear", 15.0, 0.0)
	sky.settle()
	var summer := Pane.new(1.5, 3.0, 24.0)
	for i in 600:
		summer.step(5.0, 23.0, sky.ratio + .002, 8.0, sky.temp, MoistAir.wind_film(sky.wind))
	_check(summer.clear(), "nothing forms on summer glass")


# Warm frosted glass: it stays at zero while the frost melts, then the water dries.
func _thaw() -> void:
	var pane := Pane.new(1.0, 5.0, -10.0)
	pane.ice = .02
	var held := false
	var melted_at := -1
	for i in 600:
		pane.step(2.0, 30.0, .002, 40.0, -10.0, 30.0)
		if pane.ice > 0.0 and pane.water > 0.0:
			held = held or absf(pane.glass) < .01
		if melted_at < 0 and pane.ice == 0.0:
			melted_at = i
	_check(held, "thawing glass waits at zero")
	_check(melted_at > 3, "and takes its time")
	_check(pane.clear() and pane.glass > 0.0, "then warm dry air clears it: %f %f" % [pane.water, pane.glass])


# A change of weather arrives over minutes.
func _front() -> void:
	var sky := Outdoors.new()
	sky.aim("winter", "flurries", 18.8, .4)
	var mild := sky.temp
	sky.aim("winter", "blizzard", 18.8, .96)
	_check(sky.temp == mild, "the thermometer does not jump")
	sky.advance(60.0)
	_check(sky.temp < mild - 1.0 and sky.temp > mild - 4.0, "a minute in it has begun to fall: %f from %f" % [sky.temp, mild])
	sky.advance(Outdoors.FRONT * 8.0)
	_near(sky.temp, Outdoors.forecast("winter", "blizzard", 18.8), .2, "and it gets there")
	_check(sky.settled(), "then rests")
	_check(sky.ratio <= MoistAir.saturation(sky.temp) + 1e-9, "cold air cannot carry the old damp")
	_near(Outdoors.forecast("winter", "blizzard", 3.0), -24.0, .01, "the night's low is the one the radio gives")


# One surface under one sky, for so many simulated seconds, in the clock's own steps.
func _weather(top: Surface, sky: Outdoors, seconds: float, deep: float, film := -1.0) -> void:
	var t := 0.0
	while t < seconds:
		sky.advance(4.0)
		top.step(4.0, sky.temp, sky.ratio, MoistAir.wind_film(sky.wind) if film < 0.0 else film, sky.sun, sky.glow,
				sky.snowfall, sky.rainfall, sky.fresh, deep)
		t += 4.0


func _road() -> Surface:
	var road := Surface.new()
	road.capacity = 90000.0     # the top five centimetres of asphalt
	road.under = 3.0            # to the ground half a metre down
	road.shine = .1
	return road


# Rain, sleet or snow, and what kind of snow: the air decides.
func _what_falls() -> void:
	_check(Outdoors.frozen_share(-6.0) == 1.0 and Outdoors.frozen_share(6.0) == 0.0, "all snow in frost, all rain in the warm")
	_check(Outdoors.frozen_share(0.0) > .75 and Outdoors.frozen_share(2.0) < .2, "the change comes just above zero on the wet bulb")
	_near(Outdoors.fresh_density(-15.0, 1.0), 52.0, 8.0, "still, cold air lays powder")
	_check(Outdoors.fresh_density(-1.0, 2.0) > 1.5 * Outdoors.fresh_density(-15.0, 2.0), "snow near zero is heavy")
	_check(Outdoors.fresh_density(-15.0, 15.0) > 250.0, "a gale packs it")
	_check(Outdoors.sky_loss(-5.0, .002, 0.0) > 55.0 and Outdoors.sky_loss(-5.0, .002, 1.0) < .6 * Outdoors.sky_loss(-5.0, .002, 0.0),
			"a clear sky takes far more from a roof than a covered one")
	var seen := {}
	for sky_is: Array in [["winter", "flurries", 15.0], ["winter", "snow", 15.0], ["winter", "blizzard", 3.0],
			["winter", "rain", 15.0], ["winter", "rain", 3.0], ["spring", "rain", 12.0], ["winter", "clear", 12.0]]:
		var sky := Outdoors.new()
		sky.aim(sky_is[0], sky_is[1], sky_is[2], .8)
		seen["%s %s at %d" % sky_is] = sky.kind
		print("CLIMATE %s, %s at %02d h: %.1f degrees, wet bulb %.1f: %s%s" % [sky_is[0], sky_is[1], sky_is[2], sky.temp,
				MoistAir.wet_bulb(sky.temp, sky.ratio), sky.kind if sky.kind != Outdoors.DRY else &"nothing falls",
				"" if sky.snowfall < sky.falling * .1 else ", %.0f kg/m3 as it lands, %.1f cm an hour" % [sky.fresh, sky.snowfall * 360000.0 / sky.fresh]])
	_check(seen["winter blizzard at 3"] == Outdoors.POWDER, "arctic air brings powder")
	_check(seen["winter snow at 15"] == Outdoors.SNOW and seen["spring rain at 12"] == Outdoors.RAIN, "snow in frost, rain in spring")
	_check(seen["winter rain at 3"] in [Outdoors.SLEET, Outdoors.WET_SNOW], "winter rain turns to sleet in the small hours")
	_check(seen["winter clear at 12"] == Outdoors.DRY, "nothing falls from a clear sky")
	# Rain that turns to snow as the cold air comes in. Nobody says so: the forecast changed, and the air followed.
	var front := Outdoors.new()
	front.aim("winter", "rain", 16.0, .8)
	front.aim("winter", "snow", 16.0, .9)
	var kinds: Array[StringName] = []
	for i in 400:
		front.advance(4.0)
		if kinds.is_empty() or kinds[-1] != front.kind:
			kinds.append(front.kind)
	_check(kinds.size() >= 3 and kinds[0] == Outdoors.RAIN and kinds[-1] == Outdoors.SNOW, "A cold front turns rain to sleet and then to snow: %s" % [kinds])


# Snow lies where the surface is cold, melts where it is warm, and all of it is accounted for.
func _snow_lies() -> void:
	var sky := Outdoors.new()
	sky.aim("winter", "snow", 16.0, .9)
	var cold := _road()
	cold.rest(sky.temp, MoistAir.wind_film(sky.wind), 0.0, 2.0)
	_weather(cold, sky, 3600.0, 2.0)
	_near(cold.snow, 1.5, .02, "an hour of snow at 1.5 mm of water an hour leaves 1.5 kg on a cold road")
	_near(cold.bulk, 1.5 / sky.fresh, .002, "as deep as its density makes it")
	_check(cold.water == 0.0 and cold.ice == 0.0, "and none of it melts at five below")
	_near(cold.counted(), cold.fell, 1e-9, "every gram is accounted for")
	_check(cold.white() > .99, "the road is white")
	# The same snow on a road that the autumn left warm.
	var warm := _road()
	warm.temp = 6.0
	var first := -1.0
	var t := 0.0
	while t < 7200.0:
		_weather(warm, sky, 60.0, 6.0)
		t += 60.0
		if first < 0.0 and warm.white() > .5:
			first = t
	_check(first > 300.0, "Snow melts on a warm road at first, and lies once the road has cooled: after %.0f s" % first)
	_check(warm.ran_off > 0.0 and warm.snow < cold.snow * 2.0, "what melted ran off")
	_near(warm.counted(), warm.fell, 1e-9, "the warm road's ledger")
	# Under a blanket of snow the ground keeps its warmth while the air does not.
	var lawn := Surface.new()
	lawn.capacity = 60000.0
	lawn.under = 2.0
	lawn.temp = -1.0
	lawn.lie(20.0, .2)
	var bare := Surface.new()
	bare.capacity = 60000.0
	bare.under = 2.0
	bare.temp = -1.0
	var arctic := Outdoors.new()
	arctic.aim("winter", "clear", 3.0, 0.0)
	arctic.temp = -20.0
	arctic._temp = -20.0
	_weather(lawn, arctic, 6.0 * 3600.0, 4.0)
	_weather(bare, arctic, 6.0 * 3600.0, 4.0)
	_check(lawn.temp > bare.temp + 10.0, "Twenty centimetres of snow keep the ground %.1f degrees warmer than bare ground (%.1f)" % [lawn.temp - bare.temp, bare.temp])
	# A thaw. The heat that goes in is the heat that melts: no more snow goes than that pays for.
	var pack := _road()
	pack.temp = 0.0
	pack.lie(6.0, .06)
	var mild := Outdoors.new()
	mild.aim("spring", "cloudy", 14.0, .5)
	var hours := 0.0
	while pack.snow > 0.0 and hours < 48.0:
		_weather(pack, mild, 600.0, 6.0)
		hours += 1.0 / 6.0
	var most := (MoistAir.wind_film(mild.wind) * mild.temp + mild.sun) * hours * 3600.0 / MoistAir.FREEZING
	_check(hours > .5 and hours < 12.0 and 6.0 < most, "Six centimetres thaw in %.1f hours of spring, and the air and the sun had heat for %.1f kg" % [hours, most])
	_near(pack.counted(), pack.fell, 1e-9, "the thaw's ledger")


# "Will it ice up after it was wet and gets cold?" Rain, then the cold front.
func _wet_then_cold() -> void:
	var sky := Outdoors.new()
	sky.aim("winter", "rain", 16.0, .8)
	var road := _road()
	road.rest(sky.temp, MoistAir.wind_film(sky.wind), 0.0, 4.0)
	_weather(road, sky, 1800.0, 4.0)
	_check(road.water > .15 and road.ice == 0.0 and road.wet() > .7, "Rain leaves the road wet")
	sky.aim("winter", "clear", 20.0, 0.0)
	var iced := -1.0
	var t := 0.0
	while t < 4.0 * 3600.0 and iced < 0.0:
		_weather(road, sky, 60.0, 4.0)
		t += 60.0
		if road.icy() > .3:
			iced = t
	_check(iced > 600.0, "The wet road freezes when the cold comes: black ice after %.0f minutes" % (iced / 60.0))
	_check(road.temp < .5 and road.temp > -3.0, "and it holds near zero while it freezes (%.2f)" % road.temp)
	_near(road.counted(), road.fell, 1e-9, "the wet road's ledger")
	# Thin steel has no such store of heat: a wet car ices far sooner than the road.
	var roof := Surface.new()
	roof.capacity = 3000.0
	roof.holds = .08
	var rain := Outdoors.new()
	rain.aim("winter", "rain", 16.0, .8)
	roof.rest(rain.temp, MoistAir.wind_film(rain.wind), 0.0, 0.0)
	_weather(roof, rain, 600.0, 0.0)
	rain.aim("winter", "clear", 20.0, 0.0)
	var sooner := -1.0
	t = 0.0
	while t < 4.0 * 3600.0 and sooner < 0.0:
		_weather(roof, rain, 20.0, 0.0)
		t += 20.0
		if roof.icy() > .3:
			sooner = t
	_check(sooner > 0.0 and sooner < iced, "A wet car roof ices in %.0f minutes, before the road" % (sooner / 60.0))


# A clear, still night puts frost on a roof while the air is above its frost point. Cloud prevents it.
# The ground under the town (lib/climate/ground_cover.gd), on a clock of its own.
func _ground_cover() -> void:
	var clock := Climate.new()
	var sky: Outdoors = clock.sky
	var ground := GroundCover.new()
	sky.aim("winter", "cloudy", 14.0, .9)
	sky.settle()
	ground.fit(clock)
	_check(ground.look == 0.0 and not ground.advance(4.0), "Bare ground on a dry day is at rest")
	for mode: String in ["flurries", "snow", "blizzard", "snowed_in"]:
		sky.aim("winter", mode, 14.0, .9)
		sky.settle()
		ground.settle()
		_near(ground.look, {"flurries": .26, "snow": .72, "blizzard": .94, "snowed_in": 1.0}[mode], .003, "a scene that begins in %s looks as it was drawn" % mode)
	# Snow comes to a town that was bare. It lies as deep as it has fallen.
	sky.aim("winter", "cloudy", 14.0, .9)
	sky.settle()
	ground.settle()
	sky.aim("winter", "snow", 14.0, .9)
	var changes := [0]
	ground.changed.connect(func() -> void: changes[0] += 1)
	var first := -1.0
	var t := 0.0
	while t < 3600.0:
		clock.advance(60.0)
		t += 60.0
		if first < 0.0 and ground.look > .02:
			first = t
	var hour := ground.open.bulk
	clock.advance(3.0 * 3600.0)
	print("CLIMATE snow on bare ground at %.1f degrees: it shows after %.0f minutes (%.0f s at the wall clock), %.1f cm after an hour, %.1f cm after four (cover %.2f); the road has %.1f cm" % [
			sky.temp, first / 60.0, first / clock.PACE, hour * 100.0, ground.open.bulk * 100.0, ground.look, ground.road.bulk * 100.0])
	_check(first > 0.0 and hour > .008 and hour < .02 and ground.open.bulk > 3.0 * hour, "Snow lies on cold ground as fast as it falls: about a centimetre an hour")
	_check(changes[0] > 10 and changes[0] < 600, "The paints hear of it in small steps, not at every tick (%d)" % changes[0])
	_near(ground.open.counted(), ground.open.fell, 1e-6, "the ground's ledger")
	# The sky clears and the frost holds: the snow stays.
	var lay := ground.open.snow
	sky.aim("winter", "clear", 2.0, 0.0)
	clock.advance(6.0 * 3600.0)
	_check(ground.open.snow > .9 * lay and not ground.thaw, "It stays when the sky clears in frost (%.0f%% left after six hours at %.0f degrees)" % [100.0 * ground.open.snow / lay, sky.temp])
	# Spring comes.
	sky.aim("spring", "clear", 13.0, 0.0)
	var gone := -1.0
	var thawed := false
	t = 0.0
	while t < 48.0 * 3600.0 and gone < 0.0:
		clock.advance(300.0)
		t += 300.0
		thawed = thawed or ground.thaw
		if ground.look == 0.0:
			gone = t
	print("CLIMATE then spring sun at %.0f degrees: the %.1f kg/m2 of snow are gone after %.1f hours (%.0f minutes at the wall clock)" % [sky.temp, lay, gone / 3600.0, gone / clock.PACE / 60.0])
	_check(gone > 600.0 and thawed, "A mild day thaws it in hours, through slush, not at once")
	# Rain on a mild winter day, and then the cold.
	sky.aim("winter", "rain", 15.0, .9)
	sky.settle()
	ground.settle()
	clock.advance(1800.0)
	_check(ground.road.water > .05 and ground.ice == 0.0, "Rain leaves the road wet")
	sky.aim("winter", "clear", 3.0, 0.0)
	var iced := -1.0
	t = 0.0
	while t < 12.0 * 3600.0 and iced < 0.0:
		clock.advance(120.0)
		t += 120.0
		if ground.ice > .1:
			iced = t
	print("CLIMATE a wet road, then a clear night at %.0f degrees: ice on it after %.0f minutes (%.0f s at the wall clock)" % [sky.temp, iced / 60.0, iced / clock.PACE])
	_check(iced > 0.0, "The wet road freezes over when the cold comes")
	# The first snow of the year, after a mild autumn day. The road is dark and heavy and keeps its warmth.
	sky.aim("autumn", "cloudy", 14.0, .9)
	sky.settle()
	ground.settle()
	var warm := ground.road.temp
	sky.aim("winter", "snow", 15.0, .9)
	var on_grass := -1.0
	var on_road := -1.0
	t = 0.0
	while t < 12.0 * 3600.0 and on_road < 0.0:
		clock.advance(60.0)
		t += 60.0
		if on_grass < 0.0 and ground.open.snow > .1:
			on_grass = t
		if ground.road.snow > .1:
			on_road = t
	print("CLIMATE the first snow after a mild day (road at %.1f degrees): it lies on the grass after %.0f minutes and on the road after %.0f (%.0f s and %.0f s at the wall clock)" % [
			warm, on_grass / 60.0, on_road / 60.0, on_grass / clock.PACE, on_road / clock.PACE])
	_check(on_grass > 0.0 and on_road > on_grass, "The first snow melts on a road that is still warm, and lies on the grass first")
	clock.free()


func _hoar_frost() -> void:
	var frosts := {}
	for overcast: float in [0.0, 1.0]:
		var sky := Outdoors.new()
		sky.aim("winter", "clear", 3.0, overcast)      # the same air, under a clear sky and under a covered one
		sky.wind = .5
		var roof := Surface.new()
		roof.capacity = 3000.0
		roof.rest(sky.temp, MoistAir.wind_film(sky.wind), 0.0, 0.0)
		_weather(roof, sky, 4.0 * 3600.0, 0.0)
		frosts[overcast] = roof.frost
		print("CLIMATE a car roof, four hours of still night at %.1f, sky %s: the roof is at %.1f (frost point %.1f), %.0f g/m2 of hoar frost" % [
				sky.temp, "clear" if overcast == 0.0 else "covered", roof.temp, MoistAir.dew_point(sky.ratio), roof.frost * 1000.0])
		_near(roof.counted(), roof.fell, 1e-9, "the frosted roof's ledger")
	# A covered sky is warmer than a clear one, and still colder than the roof (Walton's cloud term).
	_check(frosts[0.0] > .02 and frosts[1.0] < frosts[0.0] * .7, "Frost under a clear sky, less of it under cloud")
	# By day the same air is far from full, and the sun is on the roof.
	var noon := Outdoors.new()
	noon.aim("winter", "clear", 13.0, 0.0)
	_check(noon.relative() < .6 and MoistAir.dew_point(noon.ratio) < noon.temp - 4.0, "The afternoon air of a clear day is dry (%.0f%%)" % (noon.relative() * 100.0))


# Snow on a warm bonnet melts. With the engine off, what is still wet there freezes on.
func _warm_bonnet() -> void:
	var sky := Outdoors.new()
	sky.aim("winter", "snow", 20.0, .9)
	var bonnet := Surface.new()
	bonnet.capacity = 3000.0
	bonnet.under = 6.0
	bonnet.holds = .08
	bonnet.temp = sky.temp
	bonnet.lie(1.0, .01)
	_weather(bonnet, sky, 3600.0, 80.0)
	_check(bonnet.white() < .3 and bonnet.temp > 0.0, "A hot engine clears the bonnet of a centimetre of snow, and melts the flakes that land after")
	_check(bonnet.water > 0.0, "The bonnet is wet with it")
	_weather(bonnet, sky, 3600.0, sky.temp)
	_check(bonnet.ice > 0.0 and bonnet.snow > .5, "Engine off: the wet bonnet ices over, and new snow lies on the ice")
	_near(bonnet.counted(), bonnet.fell, 1e-9, "the bonnet's ledger")
