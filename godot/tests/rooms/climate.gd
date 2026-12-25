extends RefCounted
# The air of the house (lib/climate/house_air.gd). The furnace keeps the rooms warm and the garage gets
# none of it. Each window takes its mist and its frost from the room behind it and the weather in front
# of it. Nothing in this test sets a film: it changes the weather, a door, a tap or the power, and waits.
#
# For pictures, run it in a desktop window (no --headless) and add --views with an existing local folder.

const Pane := preload("res://lib/climate/pane.gd")
const MoistAir := preload("res://lib/climate/moist_air.gd")

var _clock: Node
var _garage: RefCounted
var _spare: Pane             # a pane that the garage does not have: what its air would leave on one
var _folder := ""
var _camera: Camera3D
var _sheet: MeshInstance3D


func run(t: Node) -> void:
	var house: Node = t.app.house
	var weather: Node = t.app.weather
	var fall: Node = weather.fall
	_clock = weather.climate
	var air: RefCounted = _clock.rooms
	var sky: RefCounted = _clock.sky
	t.check("the house has air of its own", air != null and air.rooms.size() > 6)
	if air == null:
		return
	var hall: RefCounted = air.air_of("front-hall")
	var living: RefCounted = air.air_of("living-room")
	var bath: RefCounted = air.air_of("bathroom")
	var cellar: RefCounted = air.air_of("basement")
	_garage = air.air_of("garage")
	var front: RefCounted = living.windows[0]
	var small: RefCounted = bath.windows[0]
	var was := [weather.mode, weather.season]

	# A grey winter day that has gone on for hours.
	weather.configure("cloudy", "winter")
	_clock.finish()
	print("CLIMATE grey day %.1f out: hall %.1f, living %.1f (dew %.1f), garage %.1f, basement %.1f, glass %.1f / rim %.1f" % [
		sky.temp, hall.temp, living.temp, living.dew_point(), _garage.temp, cellar.temp, front.middle.glass, front.rim.glass])
	t.check("the furnace holds the hall near its thermostat", absf(hall.temp - air.SET) < 1.0)
	var coldest := 99.0
	for room: RefCounted in air.rooms:
		if room.heated:
			coldest = minf(coldest, room.temp)
	t.check("every room with a duct is warm", coldest > 15.5)
	t.check("the garage gets no heat: it is cold, a little above the street", not _garage.heated and _garage.temp < 6.0 and _garage.temp > sky.temp)
	t.check("the basement lies between the house and the ground", not cellar.heated and cellar.temp > 9.0 and cellar.temp < hall.temp - 2.0)
	t.check("winter air indoors is dry, as in a heated house", living.relative() > .12 and living.relative() < .45)
	t.check("glass is the coldest thing in a warm room", front.middle.glass < living.temp - 8.0 and front.middle.glass > sky.temp
			and front.rim.glass < front.middle.glass)
	var damp: float = living.dew_point()
	t.check("a grey day leaves every pane clear", fall.frost == 0.0 and front.sent == Vector4.ZERO and small.sent == Vector4.ZERO)
	var sheet: MeshInstance3D
	for pane: MeshInstance3D in fall.panes:
		if pane.get_meta("window_index") == front.index:
			sheet = pane
	t.check("with every pane clear and no rain, no sheet is drawn", sheet != null and not sheet.is_visible_in_tree())
	var args := OS.get_cmdline_user_args()
	if "--views" in args and DisplayServer.get_name() != "headless":
		_folder = args[args.find("--views") + 1]
		_camera = Camera3D.new()
		t.add_child(_camera)
		_camera.make_current()
		_sheet = sheet
	await _picture(t, "1-grey-day")
	_run(600.0)
	t.check("nothing changes: the air goes to sleep", not air.advance(_clock.STEP) and sky.settled())

	# The blizzard comes in. Nobody tells the glass.
	_spare = Pane.new(1.0, 3.0, 0.0)
	_spare.rest(_garage.temp, air.STILL, sky.temp, MoistAir.wind_film(sky.wind))
	weather.configure("blizzard", "winter")
	_run(40.0)
	t.check("the front takes its time: two seconds in, the glass is still clear", fall.frost == 0.0 and sky.temp > _goal(weather, house) + 5.0)
	var first := -1.0
	var most := 0.0
	for i in 220:
		_run(8.0)
		if first < 0.0 and front.rim.rime() > .05:
			first = 48.0 + i * 8.0
		if i == 70:
			most = fall.frost
		if i in [34, 52, 70, 110, 219]:
			await _picture(t, "2-blizzard-%d-min" % roundi((48.0 + i * 8.0) / 60.0))
	print("CLIMATE blizzard: rim frost on the living room window after %.0f s (%.0f s at the wall clock), %.0f%% of the house's glass hidden after 10 min, %.0f%% after 30" % [
		first, first / _clock.PACE, most * 100.0, fall.frost * 100.0])
	print("CLIMATE blizzard %.1f out: living %.1f (dew %.1f), glass %.1f with %.1f g/m2 of ice; garage %.1f (dew %.1f), a pane there %.1f with %.1f g/m2" % [
		sky.temp, living.temp, living.dew_point(), front.middle.glass, front.middle.ice * 1000.0,
		_garage.temp, _garage.dew_point(), _spare.glass, _spare.ice * 1000.0])
	t.check("warm rooms frost their glass in a blizzard, the rim first", first > 40.0 and first < 900.0 and most > .05 and fall.frost > .4
			and front.middle.ice > 0.0 and small.middle.ice > 0.0)
	t.check("the frost is on the glass that is drawn", sheet.is_visible_in_tree() and _drawn(fall, front.index).distance_to(front.sent) < .01
			and front.sent.z > .3)
	t.check("the rooms stay warm behind it", absf(hall.temp - air.SET) < 2.0 and living.temp > 17.0)
	t.check("the frost took its water from the room's air, which is drier for it", living.dew_point() < damp - 1.0)
	# The garage is not heated. But the house and the ground keep it some degrees above the street, and
	# its boards are damp. So a pane there would frost too, and less: there is less behind it.
	t.check("a pane in the garage would gather less ice than one in a heated room", _spare.ice < .75 * front.middle.ice)
	var then: float = _spare.ice
	var grown: float = front.middle.ice
	_run(5400.0)
	await _picture(t, "3-blizzard-2-hours")
	print("CLIMATE two hours on: garage %.1f (dew %.1f), a pane there %.1f with %.1f g/m2; living room %.1f g/m2" % [
		_garage.temp, _garage.dew_point(), _spare.glass, _spare.ice * 1000.0, front.middle.ice * 1000.0])
	t.check("as the garage cools its pane gains less and less: the heated room's keeps growing", _garage.temp < -4.0
			and _spare.ice - then < .5 * (front.middle.ice - grown) and front.middle.rime() > .95)

	# The power goes: no blower, so no heat.
	var kept: bool = house.appliances_on
	house.appliances_on = false
	house.appliance_power_changed.emit(false)
	_run(4.0 * 3600.0)
	print("CLIMATE four hours without power: hall %.1f, living %.1f, glass %.1f" % [hall.temp, living.temp, front.middle.glass])
	t.check("without power the house cools, slowly, and stays above the street", hall.temp < air.SET - 3.0 and hall.temp > sky.temp + 10.0)
	var low: float = hall.temp
	house.appliances_on = kept
	house.appliance_power_changed.emit(kept)
	_run(3.0 * 3600.0)
	t.check("with it back the furnace starts to bring the hall up again", hall.temp > low + 2.0)

	# The weather eases. Frost melts to water, runs and dries.
	weather.configure("cloudy", "winter")
	var thawing := 0.0
	for i in 12:
		_run(300.0)
		thawing = maxf(thawing, front.middle.mist() * (1.0 - front.middle.rime()))
		if i in [1, 3, 6]:
			await _picture(t, "4-thaw-%d-min" % ((i + 1) * 5))
	_run(5.0 * 3600.0)
	await _picture(t, "4-thaw-360-min")
	print("CLIMATE eased: hall %.1f, glass %.1f, water left %.1f g/m2, %.1f l ran to the sill" % [
		hall.temp, front.middle.glass, front.middle.water * 1000.0, front.middle.ran_off + front.rim.ran_off])
	t.check("when it eases the frost melts to water, and that dries off", thawing > .5 and fall.frost == 0.0 and front.sent == Vector4.ZERO)
	t.check("and the furnace has the house warm again", absf(hall.temp - air.SET) < 1.0)

	# A hot tap in the bathroom.
	var tap: Node
	for b: Node in house.behaviours:
		if b.get_script().resource_path.get_file() == "tap.gd" and String((b.get_meta("room") as Node).name) == "bathroom" and b._has_shower:
			tap = b
	t.check("the bathroom has a shower", tap != null)
	if tap:
		tap._steam = 1.0
		tap.steam_changed.emit()
		var steamed := -1.0
		for i in 150:
			_run(8.0)
			if steamed < 0.0 and small.middle.mist() > .3:
				steamed = (i + 1) * 8.0
			# A few minutes more under the shower, then out.
			if steamed > 0.0 and (i + 1) * 8.0 > steamed + 240.0:
				break
		print("CLIMATE shower: bathroom window misted after %.0f s (%.0f s at the wall clock); bathroom %.0f%%, living room %.0f%%" % [
			steamed, steamed / _clock.PACE, bath.relative() * 100.0, living.relative() * 100.0])
		t.check("a hot shower mists the bathroom window", steamed > 0.0 and steamed < 900.0 and small.sent.x > .3)
		t.check("and no window downstairs", front.sent == Vector4.ZERO and living.relative() < .5)
		# In dry weather a sheet with nothing on it would be a draw call for no picture.
		var drawn := 0
		var idle := 0
		for pane: MeshInstance3D in fall.panes:
			if pane.is_visible_in_tree():
				drawn += 1
				if not fall._filmed.has(pane):
					idle += 1
		t.check("only the misted sheets are drawn", drawn > 0 and idle == 0 and not sheet.is_visible_in_tree())
		tap._steam = 0.0
		tap.steam_changed.emit()
		var wet := 0.0
		while wet < 12.0 and small.sent != Vector4.ZERO:
			_run(1800.0)
			wet += .5
		print("CLIMATE the bathroom window is dry %.1f hours after the shower" % wet)
		t.check("with the tap off the window dries, in its own time", small.sent == Vector4.ZERO and wet >= .5)
		t.check("and then no sheet is drawn at all", not fall.sheets.visible)

	# An open window.
	var sash: Node
	var aired: RefCounted
	for room: RefCounted in air.rooms:
		for window: RefCounted in room.windows:
			for one: Node in window.opens:
				if sash == null and one.has_method(&"set_rise"):
					sash = one
					aired = room
	t.check("a window with a sash knows its room", sash != null and aired.title == sash.room)
	if sash:
		var before: float = aired.temp
		var beside: float = hall.temp
		sash.set_rise(sash.travel)
		_run(900.0)
		print("CLIMATE %s window open a quarter of an hour: %.1f from %.1f, hall %.1f from %.1f" % [aired.title, aired.temp, before, hall.temp, beside])
		t.check("an open window lets the winter in, into its own room most", aired.temp < before - 1.0 and before - aired.temp > 2.0 * (beside - hall.temp))
		sash.set_rise(0.0)
		_run(2.0 * 3600.0)
		t.check("shut again, the room recovers", aired.temp > before - 1.0)

	# Summer: no cold glass anywhere.
	weather.configure("clear", "summer")
	t.check("a new season is months later: the house is already there", sky.settled() and fall.frost == 0.0 and living.temp > 18.0)
	var filmed := false
	for room: RefCounted in air.rooms:
		for window: RefCounted in room.windows:
			if window.sent != Vector4.ZERO:
				filmed = true
	t.check("summer leaves every pane clear", not filmed)
	weather.configure("rain", "summer")
	_run(1800.0)
	# Five times a second the rain sorts the sheets by how far the eye is. Stand at the front window.
	fall.show_panes(sheet.position)
	t.check("rain beads on the outside of the glass and the rooms leave nothing inside", fall.glass.get_shader_parameter("wet") and sheet.is_visible_in_tree()
			and front.sent == Vector4.ZERO)
	weather.configure(was[0], was[1])
	_clock.finish()
	# A script error stops a room test without failing it. This line says that the test reached its end.
	print("CLIMATE room test ran to its end")


# What the glass of one window is told to draw: its texel in the table.
func _drawn(fall: Node, window: int) -> Vector4:
	var c: Color = fall.films.get_pixel(window, 0)
	return Vector4(c.r, c.g, c.b, c.a)


# The living room window from the front garden, and from the room.
func _picture(t: Node, title: String) -> void:
	if _folder == "":
		return
	var out := _sheet.global_transform.basis.z
	var middle := _sheet.global_position
	for side: float in [1.0, -1.0]:
		var aside := Vector3(-1.1, .15, 0) if side > 0.0 else Vector3(.5, .15, 0)
		_camera.global_position = middle + out * (3.4 if side > 0.0 else -2.6) + aside
		_camera.look_at(middle)
		await t._frames(6)
		t.get_viewport().get_texture().get_image().save_png(_folder.path_join("climate-%s-%s.png" % [title, "out" if side > 0.0 else "in"]))


func _run(seconds: float) -> void:
	if _spare == null:
		_clock.advance(seconds)
		return
	while seconds > 0.0:
		_clock.advance(8.0)
		_spare.step(8.0, _garage.temp, _garage.ratio, 8.0, _clock.sky.temp, MoistAir.wind_film(_clock.sky.wind))
		seconds -= 8.0


func _goal(weather: Node, house: Node) -> float:
	return _clock.sky.forecast(weather.season, weather.mode, house.solar_hour)
