# Not a room: the house has one time (house.gd time_dict), every clock shows it, and setting one clock
# sets them all. The clocks with hands, the alarm clock and the microwave's idle display are checked
# together; then each kind is set as a hand would: the living room's clock by its minute hand, the
# microwave by four digits and START, the alarm clock by its knob with the bar held in. And the
# microwave goes back to the time after END. Run it alone with `--room house-time`.
extends RefCounted


func run(t: Node) -> void:
	var house: House = t.app.house
	var with_hands := []
	var alarm: Node = null
	var microwave: Node = null
	for b: Node in house.behaviours:
		if String(b.name).begins_with("mantel_clock"):
			with_hands.append(b)
		elif String(b.name).begins_with("alarm_clock"):
			alarm = b
		elif String(b.name).begins_with("microwave"):
			microwave = b
	t.check("the house has clocks with hands, an alarm clock and a microwave (%d with hands)" % with_hands.size(),
			with_hands.size() >= 2 and alarm != null and microwave != null)
	if with_hands.is_empty() or alarm == null or microwave == null:
		return

	var real := Time.get_time_dict_from_system()
	t.check("until a clock is set, the house's time is the real time", _apart(house.time_dict(), real) <= 2)
	t.check("and the microwave's idle display shows it, not 12:00 (\"%s\")" % microwave.readout.text,
			microwave.readout.text == House.time_text(house.time_dict()) or microwave.readout.text == House.time_text(real))

	# Set through the house: every clock shows it at once.
	house.set_time(15, 0)
	t.check("set to three o'clock, the house's time is 15:00", house.time_dict().hour == 15 and house.time_dict().minute == 0)
	for clock: Node in with_hands:
		var hour := rad_to_deg(clock.hand_angle(clock.hour_hand, clock._hour_rest))
		var minute := rad_to_deg(clock.hand_angle(clock.minute_hand, clock._minute_rest))
		t.check("%s points to three (hour hand %.1f degrees round, minute hand %.1f)" % [clock.name, hour, minute],
				absf(hour - 90.0) < 2.0 and (minute < 3.0 or minute > 359.0))
	t.check("the alarm clock says 3:00 (\"%s\")" % alarm.readout.text, alarm.readout.text == "3:00")
	t.check("the microwave says 3:00 (\"%s\")" % microwave.readout.text, microwave.readout.text == "3:00")

	# A countdown takes the microwave's display, and the clock comes back after it.
	microwave._on_start_pressed(null)
	await t._frames(3)
	t.check("started, the microwave counts down in place of the time (\"%s\")" % microwave.readout.text,
			microwave.running and microwave.readout.text != "3:00")
	house.set_time(16, 30)
	await t._frames(3)
	t.check("a clock set meanwhile does not take the countdown off the display (\"%s\"), but the alarm clock follows (\"%s\")" % [microwave.readout.text, alarm.readout.text],
			microwave.readout.text != "4:30" and alarm.readout.text == "4:30")
	microwave.tidy()
	house.set_time(16, 30)
	t.check("stopped and cleared, it is a clock again, at the new time (\"%s\")" % microwave.readout.text, microwave.readout.text == "4:30")

	# Set by hand: take a clock's minute hand and turn it round the face.
	var clock: Node = with_hands[0]
	for c: Node in with_hands:
		if String(c.get_meta("room").name) == "living-room":
			clock = c
	house.set_time(15, 0)
	var hand_mesh := clock.minute_hand as MeshInstance3D
	await t._go(t.left, hand_mesh.global_transform * hand_mesh.mesh.get_aabb().get_center())
	await t._grip(t.left, true)
	t.check("a hand takes the minute hand of %s" % clock.name, clock.setter.holder == t.left)
	if clock.setter.holder == t.left:
		var up: Vector3 = clock._minute_rest.basis * Vector3.UP
		var at := func(minutes: float) -> Vector3:   # a point on the face, that many minutes round from twelve
			return clock._pivot + Basis(clock._axis, -minutes / 60.0 * TAU) * up * 0.06
		await t._go(t.left, at.call(0.5), 10)
		for minutes in [15.5, 30.5, 45.5]:
			await t._go(t.left, at.call(minutes), 20)
		var now := house.time_dict()
		t.check("turned three quarters round, it is 3:45 (%d:%02d)" % [now.hour, now.minute], now.hour == 15 and now.minute == 45)
		await t._go(t.left, at.call(60.5), 20)
		await t._go(t.left, at.call(65.5), 10)
		now = house.time_dict()
		t.check("turned on past twelve, the hour goes with it: 4:05 (%d:%02d)" % [now.hour, now.minute], now.hour == 16 and now.minute == 5)
		var minute := rad_to_deg(clock.hand_angle(clock.minute_hand, clock._minute_rest))
		t.check("its minute hand points where the hand has it, at five past (%.0f degrees round)" % minute, absf(minute - 30.0) < 4.0)
		t.check("and the alarm clock and the microwave were set with it (\"%s\", \"%s\")" % [alarm.readout.text, microwave.readout.text],
				alarm.readout.text == "4:05" and microwave.readout.text == "4:05")
		for other: Node in with_hands:
			var hour := rad_to_deg(other.hand_angle(other.hour_hand, other._hour_rest))
			t.check("%s shows it too (hour hand %.0f degrees round)" % [other.name, hour], absf(hour - 122.5) < 3.0)
	await t._grip(t.left, false)
	t.check("let go, the clock is done being set", not clock.is_processing())

	# Every clock can be set, not only the ones with hands. The microwave: four digits and START.
	house.set_time(15, 0)
	for key: String in ["stop", "0", "7", "3", "0"]:
		microwave._press_pad_key(key)
	t.check("0-7-3-0 punched on the microwave shows as 7:30 (\"%s\")" % microwave.readout.text, microwave.readout.text == "7:30")
	microwave._press_pad_key("start")
	var now_is := house.time_dict()
	t.check("START sets the house to it, in the half of the day it was (%d:%02d), and nothing cooks" % [now_is.hour, now_is.minute],
			now_is.hour == 19 and now_is.minute == 30 and not microwave.running and microwave.time_left == 0.0)
	t.check("and every clock shows it (\"%s\", \"%s\", hour hand of %s %.0f degrees round)" % [microwave.readout.text, alarm.readout.text, clock.name, rad_to_deg(clock.hand_angle(clock.hour_hand, clock._hour_rest))],
			microwave.readout.text == "7:30" and alarm.readout.text == "7:30" and absf(rad_to_deg(clock.hand_angle(clock.hour_hand, clock._hour_rest)) - 225.0) < 2.0)
	for key: String in ["2", "5", "7", "0", "start"]:
		microwave._press_pad_key(key)
	t.check("25:70 is no time of day: the clock stays as it was (\"%s\")" % microwave.readout.text, house.time_dict().hour == 19 and microwave.readout.text == "7:30")
	for key: String in ["1", "3", "0", "5", "start"]:
		microwave._press_pad_key(key)
	t.check("13:05 is five past one in the afternoon whatever the time was", house.time_dict().hour == 13 and house.time_dict().minute == 5)
	for key: String in ["1", "5"]:
		microwave._press_pad_key(key)
	t.check("three digits or fewer are still a cooking time (\"%s\")" % microwave.readout.text, microwave.readout.text == "0:15" and house.time_dict().hour == 13)
	microwave._press_pad_key("stop")

	# After a cook it says END for a few seconds, and then it is a clock again; at once if the door is opened.
	microwave.door.set_angle(0.0)
	microwave._on_start_pressed(null)
	microwave.time_left = 0.05
	await t._frames(12)
	t.check("a cook over, the microwave says END (\"%s\")" % microwave.readout.text, not microwave.running and microwave.readout.text == "END")
	microwave._keep_time()
	t.check("a second later it still does", microwave.readout.text == "END")
	for i in microwave.WORD_SECONDS:
		microwave._keep_time()
	t.check("after %d seconds it is a clock again (\"%s\")" % [microwave.WORD_SECONDS, microwave.readout.text], microwave.readout.text == House.time_text(house.time_dict()))
	microwave._on_start_pressed(null)
	microwave.time_left = 0.05
	await t._frames(12)
	microwave._on_door_opened()
	t.check("END, and the door opened: a clock again at once (\"%s\")" % microwave.readout.text, microwave.readout.text == House.time_text(house.time_dict()))
	microwave.tidy()

	# The alarm clock: its knob sets the alarm; turned while the bar is held in, it sets the time.
	house.set_time(15, 2)
	t.check("the alarm clock has its knob", alarm.set_knob != null)
	var counted := [alarm.rings, alarm.snoozes]   # the bedroom's own test counts them from nothing
	if alarm.set_knob != null:
		alarm.set_knob.turned.emit(1)
		t.check("its knob turned alone sets the alarm, not the time (alarm at %d minutes)" % alarm.alarm_minutes,
				alarm.alarm_minutes == 15 * 60 + 5 and house.time_dict().hour == 15 and house.time_dict().minute == 2)
		alarm.button.stays = true   # a finger holds the bar in
		alarm.button.press(t.left)
		t.check("the bar pushed, the alarm goes off as ever", alarm.ringing)
		alarm.set_knob.turned.emit(2)
		now_is = house.time_dict()
		t.check("turned two clicks with the bar held in, it sets the house's time ten minutes on, to 3:10 (%d:%02d), and the alarm is quiet" % [now_is.hour, now_is.minute],
				now_is.hour == 15 and now_is.minute == 10 and not alarm.ringing and not alarm.snoozed and alarm.alarm_minutes == 15 * 60 + 5)
		alarm.set_knob.turned.emit(-3)
		t.check("and back: 2:55, on the alarm clock, the microwave and the clocks with hands (\"%s\", \"%s\", minute hand %.0f degrees round)" % [alarm.readout.text, microwave.readout.text, rad_to_deg(clock.hand_angle(clock.minute_hand, clock._minute_rest))],
				alarm.readout.text == "2:55" and microwave.readout.text == "2:55" and absf(rad_to_deg(clock.hand_angle(clock.minute_hand, clock._minute_rest)) - 330.0) < 2.0)
		alarm.button.press()   # held in by a thing thrown at it, not by a finger: the knob sets the alarm as ever
		alarm.set_knob.turned.emit(1)
		t.check("the bar knocked in by a thrown thing, the knob still sets the alarm (%d minutes) and not the time" % alarm.alarm_minutes,
				alarm.alarm_minutes == 15 * 60 + 10 and house.time_dict().hour == 14 and house.time_dict().minute == 55)
		alarm.button.stays = false
		alarm.button.down = false
		alarm.tidy()
	alarm.rings = counted[0]
	alarm.snoozes = counted[1]

	_night_windows(t, house)

	# The sky follows the house's time when Time of day is "local".
	house.set_time_of_day("local")
	house.set_time(23, 0)
	t.check("with Time of day on local, the sky is at the house's time (hour %.2f)" % house.solar_hour, absf(house.solar_hour - 23.0) < 0.05)
	t.app._apply_settings()   # the time of day as the settings have it

	# Tidying puts the clocks right.
	house.tidy()
	real = Time.get_time_dict_from_system()
	t.check("tidying puts the house back on the real time", _apart(house.time_dict(), real) <= 2)
	t.check("and the clocks show it (\"%s\", \"%s\")" % [alarm.readout.text, microwave.readout.text],
			alarm.readout.text == House.time_text(real) and microwave.readout.text == House.time_text(real))
	_storm_power(t, house)


# Step just the storm clock so this checks both sides of its short retry
# without depending on frame rate or waiting for random lightning.
func _storm_power(t: Node, house: House) -> void:
	var weather: Node = t.app.weather
	weather.configure("storm", "summer")
	if not Settings.pc_detail:
		weather.strike(343.0)
		weather._storm(1.2)
		t.check("without PC detail even a close strike leaves the lights on", house.mains_on)
		t.app._apply_settings()
		return
	house.set_time_of_day("night")
	var room := house.get_node("living-room") as Node3D
	var switch: Node = room.get_node("light switch").get_meta("behaviour")
	var stand: Node = room.get_node("standing lamp").get_meta("behaviour")
	var bulb := room.get_node("ceiling lamp").find_child("BulbLight", true, false) as Light3D
	var pane: ShaderMaterial = house._window_paints[room][0]
	var tv: Node = t._behaviour("tv (", "tv-room")
	var lantern: Node = t._behaviour("lantern (", "back-yard")
	var kitchen := house.get_node("kitchen") as Node3D
	t.check("rooms built with a TV or camping lantern supply their power checks",
			(not house.has_node("tv-room") or tv != null) and (not house.has_node("back-yard") or lantern != null))
	house.light(kitchen, false)
	house.dim(room, 0.5)
	stand.set_lights(true)
	if tv and not tv.on:
		tv._power()
	var half := bulb.light_energy
	weather._next_flash = 0.0
	weather._storm(0.01)
	t.check("distant lightning leaves both lamps and the TV on", weather._thunder_in > 3.0 and house.mains_on
			and bulb.is_visible_in_tree() and stand._halos[0].visible and (tv == null or tv.on))
	weather._next_flash = 0.0
	weather._storm(0.01)
	t.check("the next strike cuts power without moving the switch or dimmer", not house.mains_on and switch.on
			and not bulb.is_visible_in_tree() and stand.on and not stand._halos[0].visible
			and house._room_levels[room] == 0.5 and pane.get_shader_parameter("glow").a == 0.0)
	if lantern:
		t.check("the camping lantern keeps working", lantern.lit and lantern.light.visible)
	if tv:
		tv._power()
		tv._tune()
		tv._say("VHS", "TAPE READY")
		t.check("the TV loses its picture and cannot tune without power", tv.plugged and not tv.on
				and tv.static_left == 0.0 and not house.view.live.has("tv-room") and tv.lines[0].text == "")
	weather._storm(0.5)
	if tv:
		tv._power()
	t.check("the power returns briefly at the original dimmer level", house.mains_on and bulb.is_visible_in_tree()
			and bulb.light_energy == half and stand._halos[0].visible and (tv == null or not tv.on))
	weather._storm(0.7)
	t.check("an untouched switch goes dark again after the retry", not bulb.is_visible_in_tree() and switch.on)
	stand._power_cord._unplug()
	switch.set_lights(false)
	house.dim(kitchen, 0.25)
	house.set_time_of_day("day")
	t.check("a change of hour and new switch positions leave the house dark", not house.mains_on
			and not switch.on and house.glow_share(kitchen) == 1.0
			and (pane.get_shader_parameter("tint") as Color).is_equal_approx(House.LIGHTS_OFF))
	weather._storm(9.0)
	t.check("power follows the new switches and leaves an unplugged lamp dark", house.mains_on
			and not bulb.is_visible_in_tree() and not stand._halos[0].visible and not stand.plugged
			and is_equal_approx(house.glow_share(kitchen), 1.0 - 0.25 * 0.85) and house.time_of_day == "day")
	if tv:
		tv._power()
		t.check("the TV can be switched back on after the outage", tv.on and house.view.live.has("tv-room"))
	switch.set_lights(true)
	weather.strike(343.0)
	weather.configure("clear", "summer")
	t.check("clearing the storm restores power and stops the weather tick", house.mains_on
			and bulb.is_visible_in_tree() and not weather.is_processing())
	weather.configure("storm", "summer")
	weather.strike(343.0)
	weather._storm(0.5)
	house.tidy()
	weather._storm(1.0)
	t.check("tidying during the brief retry cancels the second trip", house.mains_on and bulb.is_visible_in_tree()
			and weather.mode == "storm" and stand.plugged and not stand.on)
	t.app._apply_settings()


# Windows at night (shaders/window_glass.gdshader, House.window_light). No picture can be taken headless, so
# each pane is looked at as its shader lays it, at its middle, straight on: from inside, its mirror over the
# night outdoors; from outside, its glow over the room behind it. Its own colours are the real ones, as the
# house painted them when the time of day or the room's light changed.
func _night_windows(t: Node, house: House) -> void:
	var panes := {}   # pane material -> its room
	for room_name: String in ["kitchen", "living-room", "parents-bedroom", "tv-room"]:
		var room := house.get_node_or_null(room_name) as Node3D
		if room == null:
			continue
		for mi: MeshInstance3D in room.find_children("pane_surface", "MeshInstance3D", true, false):
			if mi.has_meta("window_pane"):
				panes[mi.material_override] = room
		var porthole := room.find_child("patio door glass", true, false) as MeshInstance3D   # the back door's round window
		if porthole != null:
			panes[porthole.material_override] = room
	t.check("the kitchen, living room, parents' bedroom and TV room have window panes to look at, the back door's too (%d)" % panes.size(), panes.size() >= 4)
	if panes.is_empty():
		return
	var rooms: Array = panes.values()
	for room: Node3D in rooms:
		house.light(room, true)

	house.set_time_of_day("day")
	t.check("by day the glass neither glows nor mirrors the room: clear both ways",
			panes.keys().all(func(m: ShaderMaterial) -> bool: return m.get_shader_parameter("glow").a == 0.0 and m.get_shader_parameter("mirror").a == 0.0))

	house.set_time_of_day("night")
	var night: Dictionary = House.TIME_PALETTES.night
	for m: ShaderMaterial in panes:
		var room: Node3D = panes[m]
		var glow: Color = m.get_shader_parameter("glow")
		var mirror: Color = m.get_shader_parameter("mirror")
		var wall := _wall(m)
		t.check("at night a %s window's glints catch the moonlight from outside, the room's light from inside" % room.name,
				(m.get_shader_parameter("outdoor") as Color).is_equal_approx(night.yard) and (m.get_shader_parameter("tint") as Color).is_equal_approx(night.lit))
		var over_sky := _over(night.sky, mirror)
		var over_moonlit := _over(night.yard, mirror)   # the brightest thing out there: white in the moonlight
		t.check("from inside the lit %s, the night through the glass is dark (%.2f over the sky) and the room shows in it faintly (%.2f)" % [room.name, over_sky.get_luminance(), mirror.a],
				over_sky.get_luminance() < 0.22 and over_moonlit.get_luminance() < (night.yard as Color).get_luminance() and mirror.a > 0.15 and mirror.a < 0.5)
		var seen := _over(wall * night.lit, glow)
		t.check("from outside, the lit %s's window reads warm (%s, hue %.2f)" % [room.name, seen.to_html(false), seen.h],
				seen.r > seen.g and seen.g > seen.b and seen.r - seen.b > 0.25 and seen.h > 0.02 and seen.h < 0.17)

	for room: Node3D in rooms:
		house.light(room, false)
	for m: ShaderMaterial in panes:
		var room: Node3D = panes[m]
		var seen := _over(_wall(m) * night.off, m.get_shader_parameter("glow"))
		t.check("with the %s's lights off, its window is dark from outside (%.2f) and mirrors nothing from inside" % [room.name, seen.get_luminance()],
				m.get_shader_parameter("glow").a == 0.0 and m.get_shader_parameter("mirror").a == 0.0 and seen.get_luminance() < 0.3)

	# By day with the lights off (the switch flicked most often), the glass is clear both ways, and from inside its
	# glints and sheen are white, as the daylight they catch: the dark room's blue-grey would draw them darker than
	# the sky behind them, smudges rather than glints.
	var code: String = house.window_glass_shader.code
	t.check("from inside, the glass's sheen and glints catch the brighter of the room's light and outdoors'",
			code.contains("vec3 inside_light = max(tint.rgb, outdoor.rgb);") and code.contains(": inside_light;")
			and code.count("inside_light") >= 3)
	house.set_time_of_day("day")
	for m: ShaderMaterial in panes:
		var room: Node3D = panes[m]
		var tint: Color = m.get_shader_parameter("tint")
		var outdoor: Color = m.get_shader_parameter("outdoor")
		var inside := Color(maxf(tint.r, outdoor.r), maxf(tint.g, outdoor.g), maxf(tint.b, outdoor.b))
		t.check("by day with the %s's lights off (its light %s), the glass is clear and its glints from inside are white (%s)" % [room.name, tint.to_html(false), inside.to_html(false)],
				m.get_shader_parameter("glow").a == 0.0 and m.get_shader_parameter("mirror").a == 0.0
				and tint.get_luminance() < 0.6 and inside.is_equal_approx(Color.WHITE))
	for room: Node3D in rooms:
		house.light(room, true)

	_night_windows_ignore_glows(t, house, panes)


# A TV's light swings with its picture, and an open fridge's comes and goes: the windows' glow and mirror go by the
# room's lamps alone (House.window_light gets the lamp level, not the glows). So a dark room lit by a bright TV shows
# no warm lamplight in its glass, and a lit room's glow holds steady and warm whatever the TV shows. And the glow is
# laid only lightly over the real room drawn behind the glass close up, so the room stays readable through it.
func _night_windows_ignore_glows(t: Node, house: House, panes: Dictionary) -> void:
	var room := house.get_node_or_null("living-room") as Node3D
	var own: Array = panes.keys().filter(func(m: ShaderMaterial) -> bool: return panes[m] == room)
	if own.is_empty():
		return
	house.set_time_of_day("night")
	var steady: Array = own.map(func(m: ShaderMaterial) -> Color: return m.get_shader_parameter("glow"))
	var picture := Color(0.35, 0.5, 0.8)   # a bright frame's light (behaviours/tv.gd _light_of: up to 2.5 times GLOW)
	house.set_glow(room, "tv", picture)
	t.check("at night with the lights on, a bright TV picture leaves the living room's window glow as it was (%s)" % (own[0].get_shader_parameter("glow") as Color),
			range(own.size()).all(func(i: int) -> bool: return (own[i].get_shader_parameter("glow") as Color).is_equal_approx(steady[i])))
	house.light(room, false)
	var lifted: Color = own[0].get_shader_parameter("tint")
	t.check("with the lights off, the TV lights the living room (%s) but its windows neither glow nor mirror it" % lifted.to_html(false),
			lifted.get_luminance() > (House.TIME_PALETTES.night.off as Color).get_luminance() + 0.05
			and own.all(func(m: ShaderMaterial) -> bool: return m.get_shader_parameter("glow").a == 0.0 and m.get_shader_parameter("mirror").a == 0.0))
	house.set_glow(room, "tv", Color.BLACK)
	house.light(room, true)

	# Close up the real room is drawn behind the glass: its black ink must still read through the glow.
	var found := RegEx.create_from_string("const float GLOW_NEAR = ([0-9.]+);").search(house.window_glass_shader.code)
	var near := float(found.get_string(1)) if found else 1.0
	var glow: Color = steady[0]
	var ink := Color(0.102, 0.063, 0.063)
	var near_ink := _over(ink, Color(glow.r, glow.g, glow.b, glow.a * near))
	t.check("close up, the living room's ink reads through its window's glow (%.2f under %.2f of it; the far painted room gets all %.2f)" % [near_ink.get_luminance(), glow.a * near, glow.a],
			found != null and near < 0.5 and near_ink.get_luminance() < 0.3 and house.window_glass_shader.code.contains("mix(GLOW_NEAR, 1.0, stand_in)"))


# The colour of the room behind a pane (a door's porthole has none of its own: white).
static func _wall(m: ShaderMaterial) -> Color:
	var wall: Variant = m.get_shader_parameter("wall_col")
	return wall if wall is Color else Color.WHITE


# A layer of glass colour (alpha how much) over what is behind it, as window_glass.gdshader's over() lays it.
static func _over(behind: Color, layer: Color) -> Color:
	return behind.lerp(Color(layer.r, layer.g, layer.b), layer.a)


# Seconds between two times of day, the short way round midnight.
static func _apart(a: Dictionary, b: Dictionary) -> int:
	var d := posmod(a.hour * 3600 + a.minute * 60 + a.second - b.hour * 3600 - b.minute * 60 - b.second, 86400)
	return mini(d, 86400 - d)
