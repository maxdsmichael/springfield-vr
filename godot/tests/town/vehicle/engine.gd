# The engine's voice, driven without a car: what the engine does, and what it costs.
# --headless --xr-mode off --script res://tests/town/vehicle/engine.gd
# It runs in real time, a minute long, because the engine takes its beat from the sound itself.
# With `-- --take drive --out <file without ending>` it records one take, for the ear and for the spectrograms.
extends SceneTree

const HZ := 72

var EngineVoice: GDScript               # loaded late: a script of the main loop comes before the autoloads
var voice: Node3D
var speed := 0.0
var ears := Camera3D.new()
var errors := 0
var spent := 0                         # microseconds in `step`
var steps := 0
var worst := 0
var lines := PackedStringArray()


func _initialize() -> void:
	Engine.physics_ticks_per_second = HZ
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("ENGINE %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		errors += 1


# A car that does what the feet say. The foot is `gas` from 0 to 1, below 0 it brakes.
func go(seconds: float, gas: float, lever: int, each := Callable()) -> void:
	for i in roundi(seconds * HZ):
		await physics_frame
		var dt := 1.0 / HZ
		var push := gas * lerpf(2.7, 1.5, speed / 12.0) * absf(lever) if gas > 0.0 else 5.0 * gas - 1.2
		if lever != 0 and gas == 0.0 and speed < .8:
			push = .3                          # it creeps
		speed = clampf(speed + push * dt, 0.0, 12.0)
		var from := Time.get_ticks_usec()
		voice.step(speed, maxf(gas, 0.0), lever, dt)
		var took := Time.get_ticks_usec() - from
		spent += took
		steps += 1
		if took > 300:
			print("ENGINE slow %d us at step %d, %.0f rpm, piece %d" % [took, steps, voice.rpm, voice._pieces.find(voice._one)])
		worst = maxi(worst, took)
		lines.append("%.4f %.1f %.3f %d %.2f %.2f %d %.3f" % [lines.size() / float(HZ), voice.rpm, voice.load, voice.gear, speed, voice._lead,
				voice._pieces.find(voice._one), voice._clock.get_playback_position()])
		if each.is_valid():
			each.call()


func _run() -> void:
	EngineVoice = load("res://town/vehicle/engine_voice.gd")
	voice = EngineVoice.new()
	root.add_child(voice)
	root.add_child(ears)
	var buses := AudioServer.bus_count
	voice.setup()
	ears.position = Vector3(-3, 1.6, 4)
	ears.look_at_from_position(ears.position, Vector3.ZERO)
	ears.make_current()
	await physics_frame
	var args := OS.get_cmdline_user_args()
	if "--take" in args:
		await _take(args[args.find("--take") + 1], args[args.find("--out") + 1])
	else:
		await _checks(buses)
	quit(mini(errors, 1))


func plays() -> bool:
	return voice.get_children().any(func(p: Node) -> bool: return p.get("playing"))


func _checks(buses: int) -> void:
	for row: Array in [EngineVoice.COAST, EngineVoice.GAS]:
		for k in row.size() - 1:
			check(sqrt(float(row[k + 1]) / row[k]) * (1.0 + EngineVoice.CROSS) < 1.08, "the loop of %d reaches the next one" % row[k])
	check(not voice.is_processing() and not voice.is_physics_processing() and not plays(), "off, it rests")
	var from := Time.get_ticks_usec()
	for i in 1000:
		voice.step(0, 0, 0, .014)
	print("ENGINE      off: %.4f ms a step" % ((Time.get_ticks_usec() - from) / 1e6))

	voice.start()
	await go(.5, 0, 0)
	check(not voice.running, "the starter turns, and it does not run yet")
	await go(4.0, 0, 0)
	check(voice.running and absf(voice.rpm - EngineVoice.IDLE) < 25, "it settles at idle: %d" % voice.rpm)
	await go(1.5, 0, 1, func() -> void: speed = 0.0)
	check(voice.rpm < EngineVoice.IDLE - 25, "D pulls the idle down: %d" % voice.rpm)
	await go(1.0, 0, 0)

	var top := [0.0]
	await go(1.4, 1, 0, func() -> void: top[0] = maxf(top[0], voice.rpm))
	check(top[0] > 2200, "a stab at the gas goes up to %d" % top[0])
	var seen := [false]
	var falls := func() -> void: seen[0] = seen[0] or voice._pieces.find(voice._one) >= EngineVoice.RISES.size()
	await go(.12, 0, 0, falls)
	check(voice.load < .1, "the foot off: quiet at once")
	await go(.15, 0, 0, falls)               # a rise that was just fading out goes first
	check(seen[0], "and the real fall back takes over")
	check(voice.rpm > 1700, "while the flywheel still turns: %d" % voice.rpm)
	await go(3.6, 0, 0)
	check(absf(voice.rpm - EngineVoice.IDLE) < 30, "back at idle: %d" % voice.rpm)

	# From rest, with more and more gas: up all the way to the first shift, and never at one speed like a mixer.
	for gas: float in [.5, .8, .85, 1.0]:
		speed = 0.0
		voice._held = 0.0
		await go(1.0, 0, 1, func() -> void: speed = 0.0)
		var up := []
		await go(4.5, gas, 1, func() -> void:
			if voice.gear == 1 and speed > .7:
				up.append(voice.rpm))
		var least := INF                     # turns gained in each third of a second
		for k in range(24, up.size(), 24):
			least = minf(least, up[k] - up[k - 24])
		check(least > 25.0 and up[-1] > up[0] * 1.35, "%d %% gas: %d to %d, at least %d more each third of a second" % [gas * 100, up[0], up[-1], least])
		await go(3, -1, 1)

	spent = 0
	steps = 0
	worst = 0
	speed = 0.0
	var flare := [0.0]
	var drops := []
	var before := [1, 0.0]
	await go(9, 1, 1, func() -> void:
		if speed < 2.0:
			flare[0] = maxf(flare[0], voice.rpm)
		if voice.gear != before[0]:
			before[0] = voice.gear
			before[1] = voice.rpm
			drops.append([voice.rpm, voice.rpm])
		elif drops and voice._held < .8:
			drops[-1][1] = minf(drops[-1][1], voice.rpm))
	check(flare[0] > 1300, "the engine runs up before the car: %d" % flare[0])
	check(drops.size() == 2, "two shifts: %s" % str(drops))
	for d: Array in drops:
		check(d[1] < d[0] * .82 and d[1] > d[0] * .55, "a shift drops it by a quarter or a third: %d to %d" % [d[0], d[1]])
	var high: float = voice.rpm
	await go(.12, 0, 1)
	check(voice.load < .1 and voice.rpm > high * .85, "the foot off: quiet at once, %d still at %d" % [high, voice.rpm])
	await go(2, 0, 1)
	await go(3, -.6, 1)
	print("ENGINE      it runs: %.4f ms a step, at worst %.3f" % [spent / 1000.0 / steps, worst / 1000.0])
	check(spent / steps < 100, "under .1 ms a step")

	voice.stop()
	check(not voice.running and not voice.awake, "the key off")
	await create_timer(2.5).timeout
	check(not plays(), "and all of it rests again")
	voice.free()
	check(AudioServer.bus_count == buses, "its bus goes with it")


# ---------- to listen ----------

func _take(take: String, file: String) -> void:
	var tape := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, tape)
	if "in" in take:
		voice.shut = 1.0
		ears.position = Vector3(-.4, 1.1, -.1)
		ears.rotation = Vector3.ZERO
	tape.set_recording_active(true)
	lines.clear()
	match take.trim_suffix("in"):
		"start":
			voice.start()
			await go(9, 0, 0)
		"keys":                                # on, gas before it has settled, off, on again and off
			voice.start()
			await go(1.9, 0, 0)
			await go(.4, .8, 0)
			await go(3, 0, 0)
			voice.stop()
			await go(2.5, 0, 0)
			voice.start()
			await go(6, 0, 0)
			voice.stop()
			await go(2.5, 0, 0)
		"stab":
			voice.run_on()
			await go(1.5, 0, 0)
			await go(.45, 1, 0)
			await go(3.0, 0, 0)
			await go(1.3, 1, 0)
			await go(3.2, 0, 0)
			await go(.7, .5, 0)
			await go(3.2, 0, 0)
		"sweep":                               # as a hand on a slow throttle: the loops alone, up and down
			voice.run_on()
			for way: Array in [[700.0, 2400.0, 0.0], [2400.0, 700.0, 0.0], [1000.0, 2400.0, 1.0], [2400.0, 1000.0, 1.0]]:
				voice.load = way[2]
				for i in 12 * HZ:
					await physics_frame
					voice.rpm = way[0] * pow(way[1] / way[0], i / (12.0 * HZ))
					voice._sound(voice._phase(), 1.0 / HZ)
					lines.append("%.4f %.1f %.3f 0 0 0 -1 %.3f" % [lines.size() / float(HZ), voice.rpm, voice.load, voice._clock.get_playback_position()])
		"same":                                # the speeds of a real rev-up, step by step, from a text file: turns and load
			voice.run_on()
			await create_timer(.3).timeout
			tape.set_recording_active(false)
			tape.set_recording_active(true)
			for line in FileAccess.get_file_as_string(file + "-curve.txt").split("\n"):
				await physics_frame
				voice.rpm = float(line.get_slice(" ", 0))
				voice.load = float(line.get_slice(" ", 1))
				voice._sound(voice._phase(), 1.0 / HZ)
		"steady":
			voice.run_on()
			voice.load = .12
			for i in 60 * HZ:
				await physics_frame
				voice.rpm = 1500.0 + 40.0 * sin(i / float(HZ) * .3)
				voice._sound(voice._phase(), 1.0 / HZ)
				lines.append("%.4f %.1f %.3f 0 0 0 -1 0" % [lines.size() / float(HZ), voice.rpm, voice.load])
		"drive":                               # a minute round the block
			voice.run_on()
			await go(1.5, 0, 0)
			await go(1.5, 0, 1)
			await go(7.5, .85, 1)
			await go(5, .3, 1)
			await go(3, 0, 1)
			await go(2.5, .7, 1)
			await go(6, .25, 1)
			await go(4, 0, 1)
			await go(2.0, -.5, 1)
			await go(4, .35, 1)
			await go(9, .3, 1)
			await go(3, 1, 1)
			await go(4, .1, 1)
			await go(3, -.7, 1)
			await go(4, 0, 1, func() -> void: speed = 0.0)
	tape.set_recording_active(false)
	tape.get_recording().save_to_wav(file + ".wav")
	var log := FileAccess.open(file + ".txt", FileAccess.WRITE)
	log.store_string("\n".join(lines))
	print("ENGINE took %s, %.1f s; %.4f ms a step" % [take, lines.size() / float(HZ), spent / 1000.0 / maxi(steps, 1)])
