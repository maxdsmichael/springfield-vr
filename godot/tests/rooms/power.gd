# Follow a single strike from an operating kitchen to the basement, bedroom and porch.
# Step the storm clock independently so even the brief retry is repeatable.
extends RefCounted


func run(t: Node) -> void:
	var app: Node = t.app
	var house: House = app.house
	var weather: Node = app.weather
	var hood: Node = t._behaviour("range_hood (", "kitchen")
	var cook: Node = t._behaviour("microwave (", "kitchen")
	var wash: Node = house.get_node("basement/washer").get_meta("behaviour")
	weather.configure("hurricane" if Settings.pc_detail else "storm", "summer")
	weather.set_process(false)
	weather._next_flash = 999.0
	house.set_time(20, 25)
	await t._press(hood.light_btn)
	await t._press(hood.fan_btn)
	await t._press(wash.button)
	await t._press(cook.start_button)
	t.check("the real switches start the washer, hood and microwave",
			hood.fan_on and hood.light_on and cook.running and wash.running and Fire.hood_suction_at.is_finite())
	if not Settings.pc_detail:
		weather.strike(343.0)
		weather._storm(1.2)
		t.check("standalone weather leaves appliances running and adds no work lights",
				house.appliances_on and wash.running and cook.running and not hood._work_light and not cook._bulb)
		await t._press(hood.fan_btn)
		t.check("a second press still turns off the fan", not hood.fan_on and not hood._fan_audio.playing)
	else:
		await _interrupt(t, house, weather, hood, cook, wash)
	house.tidy()
	app._apply_settings()


func _interrupt(t: Node, house: House, weather: Node, hood: Node, cook: Node, wash: Node) -> void:
	house.set_time_of_day("night")
	var detail: Node = t.app.get_node("PCDetail")
	var kitchen_window := house.get_node("kitchen").find_child("WindowLight", true, false) as SpotLight3D
	t.check("the window casts no sun at night", kitchen_window != null and not kitchen_window.visible)
	var fridge: Node = t._behaviour("fridge (", "kitchen")
	var oven: Node = t._behaviour("stove (", "kitchen")
	var mixer: Node = t._behaviour("blender (", "kitchen")
	var coffee: Node = t._behaviour("coffee_maker (", "kitchen")
	var toast: Node = t._behaviour("toaster (", "kitchen")
	var dishes: Node = t._behaviour("dishwasher (", "kitchen")
	var dryer: Node = house.get_node("basement/dryer").get_meta("behaviour")
	var alarm: Node = t._behaviour("alarm_clock (", "parents-bedroom")
	var motor: Node = t._behaviour("garage_door (", "garage")
	var porch: Node = t._behaviour("doorbell (", "front-porch")
	var torch: Node = t._behaviour("lantern (", "back-yard")
	var freezer: Vector3 = fridge._freezer_box.get_center()
	fridge._fridge_hinge.set_angle(deg_to_rad(94.0))
	fridge._fridge_hinge.opened.emit()
	oven.oven_dial.turn_to(deg_to_rad(120.0))
	oven._on_oven_dial(0)
	oven.set_burner(0, 0.5)
	alarm.alarm_minutes = 6 * 60
	alarm.ring()
	await t._press(dishes.start_button)
	await t._press(dryer.button)
	await t._press(motor.button)
	await t._press(toast.lever)
	await t._press(mixer.run_button)
	coffee.toggle_brew()
	await t._frames(12)
	t.check("the kitchen lights shine and the compressor runs", fridge._bulb.visible and cook._bulb.visible
			and hood._work_light.visible and fridge.cooling(freezer, freezer) > 0.0)
	t.check("loads were in use before the strike", oven.oven_on and oven.oven_heat > 0.0 and coffee.brewing
			and toast.lever.stays and mixer.running and dishes.running and dryer.running and alarm.ringing
			and motor.heading == 1 and motor.opening > 0.0 and motor.opening < 1.0)
	porch.button.press()
	porch.button.let_up.emit()
	var warmth: float = oven.oven_heat
	var left: float = dishes.time_left
	var spin: float = wash._left
	var dry: float = dryer._left
	var opening: float = motor.opening
	var brewed: float = coffee.pot_vessel.water
	weather.strike(343.0)
	t.check("a nearby flash comes through the window on the same bearing as the bolt",
			kitchen_window.visible and kitchen_window.light_color.b > kitchen_window.light_color.r
			and detail._bearing == weather._bearing and detail._flash == 1.0)
	t.check("lightning trips the supply before the thunder", not house.mains_on and not house.appliances_on
			and is_equal_approx(weather._thunder_in, 1.0) and weather._flash > 0.0)
	t.check("latches stay in, light and suction go away", hood.light_btn.stays and hood.fan_btn.stays
			and not hood._work_light.visible and not hood._fan_audio.playing and not Fire.hood_suction_at.is_finite()
			and not fridge._bulb.visible and fridge.cooling(freezer, freezer) < 0.0)
	t.check("a spring releases the toast, the blender stops and the pot keeps its coffee",
			not toast.lever.stays and toast._timer.is_stopped() and not mixer.running and not mixer._motor_sound.playing
			and not mixer._vortex.visible and not coffee.brewing and coffee.water.flow == 0.0
			and coffee.pot_vessel.water == brewed)
	t.check("the microwave forgets its program and the bedroom clock falls silent",
			not cook.running and cook.time_left == 0.0 and not cook._hum.playing and cook._spinning_items.is_empty()
			and cook.readout.text.is_empty() and not alarm.ringing and not alarm._beeps.playing and alarm.readout.text.is_empty())
	t.check("pumps and motors stop, the camping lantern stays lit", not wash.running and wash.interrupted
			and not dryer.running and dryer.interrupted and not dishes.running and dishes.paused and not dishes._pump_sound.playing
			and motor.heading == 0 and not motor._hum.playing and torch.lit and torch.light.visible)
	t.check("power loss releases the door chime once", porch.rang == 1 and porch.donged == 1 and porch._release.is_stopped())
	# Controls in the dark should move but never queue commands for later.
	porch.button.press()
	toast.lever.press()
	wash.button.press()
	motor.button.press()
	coffee.toggle_brew()
	mixer.toggle()
	dishes.toggle_cycle()
	var heard: Array[String] = []
	var listen := func(node: Node):
		if node is AudioStreamPlayer3D and node.stream:
			heard.append(node.stream.resource_path.get_file().get_basename())
	t.get_tree().node_added.connect(listen)
	cook._press_pad_key("8")
	cook.start_button.press()
	cook.eject_button.press()
	t.get_tree().node_added.disconnect(listen)
	t.check("the unpowered microwave releases its latch without a keypad beep or a second switch sound",
			heard.count("microwave_open") == 1 and "microwave_key" not in heard and "knob_chunk" not in heard)
	alarm.push()
	house.set_time(20, 35)
	await t._frames(8)
	t.check("the latch still opens a dark microwave and changing the hour leaves both displays blank",
			cook.door_is_open() and cook.readout.text.is_empty() and cook.typed_digits.is_empty()
			and not cook._key_indicator.visible and not cook.running and not cook._bulb.visible
			and cook._liner_mat.albedo_color.is_equal_approx(cook.CAVITY_OFF)
			and not alarm.ringing and alarm.readout.text.is_empty())
	t.check("gas stays lit but the electric oven gradually loses heat", oven.burner_levels[0] > 0.0
			and oven._ring_lights[0].visible and not oven._ring_lights[1].visible
			and not oven.oven_on and oven.oven_heat > 0.0 and oven.oven_heat < warmth)
	t.check("dark switches cannot start a motor, latch the toaster or ring the bell",
			not toast.lever.stays and not coffee.brewing and not mixer.running and porch.rang == 1 and motor.heading == 0)
	weather._storm(0.5)
	cook.start_button.press()
	motor.press()
	t.check("the retry lights bulbs without starting a motor or chilling ice", house.mains_on and not house.appliances_on
			and fridge._bulb.visible and hood._work_light.visible and not hood._fan_audio.playing and not cook.running
			and not wash.running and not dishes.running and not motor.heading and fridge.cooling(freezer, freezer) < 0.0
			and weather._thunder_in > 0.0)
	weather._storm(0.7)
	t.check("by the second trip the window light has faded and the thunder has arrived",
			not house.mains_on and not fridge._bulb.visible and not hood._work_light.visible
			and not kitchen_window.visible and weather._thunder_in < 0.0)
	await t._frames(52)
	t.check("the garage brakes, the bell does not double-strike and paused cycles keep their time",
			motor.opening == opening and porch.donged == 1 and dishes.time_left == left and wash._left == spin and dryer._left == dry)
	dishes.set_door_open(true)
	await t._press(hood.light_btn)
	t.check("a second fingertip press releases the latched hood light even in the dark",
			not hood.light_on and not hood.light_btn.stays)
	weather._storm(9.0)
	t.check("stable power restores the fan and open fridge, respecting the new light switch position",
			house.appliances_on and house.mains_on and hood._fan_audio.playing and Fire.hood_suction_at.is_finite()
			and not hood._work_light.visible and fridge._bulb.visible and fridge.cooling(freezer, freezer) > 0.0)
	t.check("the clock displays resync without reheating or replaying", cook.readout.text == House.time_text(house.time_dict())
			and alarm.readout.text == cook.readout.text and alarm.alarm_minutes == 360 and not alarm.ringing
			and not oven.oven_on and not cook.running and not mixer.running and not coffee.brewing and motor.heading == 0)
	t.check("a closed washer resumes but a dryer and an open dishwasher wait", wash.running and wash.runs == 1
			and wash._left == spin and not dryer.running and dryer.interrupted and dishes.paused and not dishes.running)
	dishes.set_door_open(false)
	dryer.start()
	motor.press()
	t.check("close the dishwasher, restart the dryer and raise the stopped door",
			dishes.running and dishes.time_left == left and dryer.running and dryer._left == dry and motor.heading == 1)
	await t._press(hood.fan_btn)
	t.check("a fingertip stops the restored fan and releases its button",
			not hood.fan_btn.stays and not hood._fan_audio.playing and not Fire.hood_suction_at.is_finite())
	oven.oven_dial.turn_to(deg_to_rad(90.0))
	oven._on_oven_dial(0)
	t.check("a hot dial must go back to off before the oven restarts", not oven.oven_on)
	oven.oven_dial.turn_to(0.0)
	oven._on_oven_dial(0)
	oven.oven_dial.turn_to(deg_to_rad(50.0))
	oven._on_oven_dial(0)
	t.check("the reset dial works again", oven.oven_on)
	weather.strike(400.0)
	wash.door.opened.emit()
	weather._storm(0.5)
	weather.configure("clear", "summer")
	t.check("clearing mid-flash leaves the night sky without a window light", not kitchen_window.visible
			and detail._flash == 0.0)
	t.check("clearing during the retry restores stable power without running an interrupted open washer",
			house.mains_on and house.appliances_on and not wash.interrupted and not wash.running and dishes.running
			and not dryer.running and motor.heading == 0)
	weather.configure("storm", "summer")
	weather.strike(343.0)
	house.tidy()
	t.check("tidy leaves no rumble, queued cycle, cutout or stale lighting",
			house.appliances_on and not dryer.interrupted and not wash.interrupted and not dishes.paused and not dishes.running
			and not hood._fan_audio.playing and not fridge._bulb.visible and not hood._work_light.visible
			and not cook._bulb.visible and not oven._ring_lights[0].visible
			and not cook.running and not alarm.ringing and weather._outage_age < 0.0)
	await _held_mixer(t, house, mixer)


func _held_mixer(t: Node, house: House, mixer: Node) -> void:
	var hand: XRController3D = t.right
	var thing: Carried = mixer.carried
	var at: Vector3 = thing.body.global_transform * thing.box.get_center()
	await t._go(hand, at + Vector3.LEFT * 0.22)
	await t._go(hand, at)
	await t._grip(hand, true)
	await t._frames(4)
	t.triggering[hand] = true
	await t._frames(3)
	t.check("a trigger pulses the blender in a hand", thing.holder == hand and mixer.running and mixer._pulse_held)
	house.set_mains(false)
	await t._frames(3)
	house.set_mains(true)
	await t._frames(3)
	t.check("a trigger held through the cut cannot start the blender again",
			not mixer.running and not mixer._pulse_held and not mixer._vortex.visible)
	t.triggering[hand] = false
	await t._frames(3)
	t.triggering[hand] = true
	await t._frames(3)
	t.check("a fresh squeeze works", mixer.running and mixer._pulse_held)
	t.triggering[hand] = false
	await t._grip(hand, false)
	await t._frames(4)
	t.check("the released blender is quiet and asleep", not mixer.running and not mixer.is_physics_processing())
