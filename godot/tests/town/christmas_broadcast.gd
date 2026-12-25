# Run headless with --xr-mode off --fixed-fps 72 --script res://tests/town/christmas_broadcast.gd
# No episode or library is needed. A recorded effect stands in for the cue.
extends SceneTree

var failures := 0
var checks := 0


class Weather extends Node:
	signal climate_changed
	var season := "winter"
	var mode := "flurries"

	func change(to: String) -> void:
		mode = to
		climate_changed.emit()


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _run() -> void:
	var Bulletin = load("res://town/christmas/broadcast.gd")
	var Voice = load("res://lib/show_voice.gd")
	var dash := Node3D.new()
	root.add_child(dash)
	var sky := Weather.new()
	dash.add_child(sky)
	var radio = load("res://lib/car_radio.gd").new()
	radio.setup(dash, true)
	var alert = Bulletin.new()
	alert._radio = radio
	alert._weather = sky
	sky.climate_changed.connect(alert._changed)
	alert.reset()
	alert.enabled = true
	radio._preset(null, Bulletin.KBBL)
	sky.change("blizzard")
	alert._due = Engine.get_physics_frames()
	alert.step()
	_check(alert._due == -1 and not radio._bulletin, "missing report leaves station playing")
	var voice = Voice.on(radio, "test-only-weather")
	voice.fits = func(number: int) -> bool: return number == 6
	var stand_in := ProjectSettings.globalize_path("res://sounds/car_door_open.ogg")
	voice.lend([stand_in, stand_in, stand_in, stand_in, stand_in, stand_in])
	alert._voice = voice
	alert.reset()
	sky.change("blizzard")
	_check(alert._due == -1 and not radio._bulletin, "no stale warning on load")
	sky.change("snow")
	sky.change("blizzard")
	alert.step()
	_check(alert._due > Engine.get_physics_frames() and not radio._bulletin, "leave time for heating and defrost")
	alert._due -= 6 * Engine.physics_ticks_per_second
	alert.step()
	_check(not radio._bulletin, "a beat to settle back at the wheel")
	alert._due = Engine.get_physics_frames()
	alert.step()
	_check(alert._due == -1 and radio._bulletin == voice, "report after the storm sets in")
	_check(radio._mix().y == 0., "no tuning hiss over the bulletin")
	for i in 72:
		await process_frame
		if voice.said:
			break
	_check(voice.number == 6 and voice.said == 1, "only the winter report")
	radio._preset(null, Bulletin.KUDD)
	_check(radio._bulletin == null and not voice._active, "tune away stops voice")
	sky.change("flurries")
	sky.change("blizzard")
	_check(voice.said == 1 and not radio._bulletin, "one report per outing")
	alert.reset()
	sky.change("flurries")
	sky.change("blizzard")
	alert._due = Engine.get_physics_frames()
	alert.step()
	_check(alert._due == -1 and not radio._bulletin, "other stations stay on air")
	alert.reset()
	radio._preset(null, Bulletin.KBBL)
	sky.change("snow")
	sky.change("blizzard")
	sky.change("flurries")
	_check(alert._due == -1 and not radio._bulletin, "easing snow cancels a pending bulletin")
	alert.reset()
	radio.volume.turn_to(0.)
	radio._update()
	sky.change("snow")
	sky.change("blizzard")
	alert._due = Engine.get_physics_frames()
	alert.step()
	_check(radio.station < 0 and not radio._bulletin, "no radio when switched off")
	alert.reset()
	alert.enabled = false
	sky.change("snow")
	sky.change("blizzard")
	_check(alert._due == -1, "no warning after retirement")
	dash.queue_free()
	await process_frame
	print("RADIO ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
