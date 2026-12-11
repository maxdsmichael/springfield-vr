# Measures what spilt and running water costs, so a change to lib/water.gd can be compared before and after.
# Run on a desktop with a built house:
#   godot --headless --xr-mode off --path godot -- --run-shot-script res://tests/water_perf_probe.gd
# Each phase prints one line: the physics time per tick (mean, 95th percentile, worst), how many sheets
# and wet cells there are, and the water ledger. Desktop times are about a quarter of the Quest's.
extends Node

var app: Node
var _ticks: Array[float] = []
var _sheet_us: Array[float] = []   # each tick: what every sheet took, driven from here so it can be timed alone
var _peak_cells := 0
var _measuring := false


func run(main: Node) -> void:
	app = main
	await _wait(3.0)   # the house settles
	app.player.body.enabled = false

	# 1. A bucket spilt on the kitchen floor, as in the benchmark (tests/bench.gd), watched from the kitchen.
	_look(Vector3(8.54, 1.6, -0.75), Vector3(5.94, 1.1, -4.6))
	WaterDrain.reset_ledger()
	Water.splash(app.get_world_3d(), app, Vector3(7.0, 0.05, -2.6), 1.5)
	await _phase("kitchen spill 0-3 s", 3.0, 1.5)
	await _phase("kitchen spill 3-10 s", 7.0, 1.5)
	await _phase("kitchen spill 10-20 s", 10.0, 1.5)
	await _clear()

	# 2. A tap left running onto the floor, then shut: a steady source, then what it leaves.
	var floor_pt := Vector3(7.2, 0.05, -2.4)
	WaterDrain.reset_ledger()
	var poured := 0.0
	_start()
	for i in 72 * 8:
		var l := Water.FULL / 72.0
		Water.place_puddle(app, floor_pt, l, Water.COLOUR)
		poured += l
		await get_tree().physics_frame
	_report("kitchen tap on the floor 0-8 s", poured)
	await _phase("kitchen tap shut 0-5 s", 5.0, poured)
	await _phase("kitchen tap shut 5-15 s", 10.0, poured)
	await _clear()

	# 3. Runoff on the garage floor near its open drain (the car wash), then what it leaves.
	var drain: Node = null
	for b in app.house.behaviours:
		if b is WaterDrain:
			drain = b
	if drain:
		var near: Vector3 = (drain as WaterDrain).drain_world() + Vector3(1.2, 0.0, 0.8)
		_look(near + Vector3(2.0, 1.6, 2.0), near)
		WaterDrain.reset_ledger()
		poured = 0.0
		_start()
		for i in 72 * 6:
			var l := 0.7 / 72.0
			Water.place_puddle(app, near, l, Color("#8a6a40"))
			poured += l
			await get_tree().physics_frame
		_report("garage runoff 0-6 s", poured)
		await _phase("garage runoff stopped 0-6 s", 6.0, poured)
		await _clear()

	# 4. Same kitchen spill, watched from upstairs: the sheet is out of sight.
	_look(Vector3(8.08, 4.34, 1.54), Vector3(7.53, 3.49, 4.84))
	WaterDrain.reset_ledger()
	Water.splash(app.get_world_3d(), app, Vector3(7.0, 0.05, -2.6), 1.5)
	await _phase("unseen kitchen spill 0-3 s", 3.0, 1.5)
	await _phase("unseen kitchen spill 3-10 s", 7.0, 1.5)
	await _clear()

	# 5. One running stream, timed alone: the kitchen tap, with and without a hand in it.
	var tap: Node = null
	for b in app.house.behaviours:
		if str(b.get_meta("room").name) == "kitchen" and b.has_method("_set_flow"):
			tap = b
	if tap:
		_look(Vector3(8.54, 1.6, -0.75), Vector3(5.94, 1.1, -4.6))
		tap.run(true)
		await _wait(1.0)
		print("WATERPERF stream alone: %s" % await _time_stream(tap.water))
		var hand: XRController3D = app.hands[0]
		var spout: Vector3 = tap.water.global_position
		var was := hand.global_transform
		var frozen := hand.process_mode
		hand.process_mode = Node.PROCESS_MODE_DISABLED   # the hand stays where it is put
		hand.global_transform = Transform3D(Basis(Vector3.RIGHT, -0.3), spout + Vector3(0.0, -0.12, 0.05))
		await _wait(0.3)
		print("WATERPERF stream with a hand in it: %s (diverted=%s)" % [await _time_stream(tap.water), tap.water.diverted])
		hand.global_transform = was
		hand.process_mode = frozen
		tap.run(false)
		await _wait(6.0)
	print("WATERPERF complete")


func _physics_process(dt: float) -> void:
	var spent := 0
	for n in get_tree().get_nodes_in_group(Water.PUDDLES):
		if n is Water.WaterSheet and is_instance_valid(n):
			var ws := n as Water.WaterSheet
			ws.set_physics_process(false)   # not process_mode: its waterfalls, its children, must keep running
			ws.set_process(false)
			var at := Time.get_ticks_usec()
			var phase_was := ws._phase
			ws._physics_process(dt)
			if is_instance_valid(ws) and not ws.is_queued_for_deletion():
				ws._process(dt)
			var took := Time.get_ticks_usec() - at
			spent += took
			if _measuring and took > 2000 and is_instance_valid(ws):   # a slow tick: say what the sheet was doing
				print("WATERPERF   slow tick %.2f ms: phase %d -> %d, %d wet cells, %d touched, %d probes left" % [
					took / 1000.0, phase_was, ws._phase, ws._wet.size(), ws._touched.size(), ws._probes_left])
			if _measuring and is_instance_valid(ws) and not ws.is_queued_for_deletion() and Engine.get_physics_frames() % 18 == 0:
				var cells := 0
				for d in ws._depth:
					if d > 0.002:
						cells += 1
				_peak_cells = maxi(_peak_cells, cells)
	if _measuring:
		_ticks.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		_sheet_us.append(spent / 1000.0)


func _start() -> void:
	_ticks.clear()
	_sheet_us.clear()
	_peak_cells = 0
	_measuring = true


func _phase(label: String, secs: float, poured: float) -> void:
	_start()
	await _wait(secs)
	_report(label, poured)


func _report(label: String, poured: float) -> void:
	_measuring = false
	var t := _ticks.duplicate()
	t.sort()
	var mean := 0.0
	for v in t:
		mean += v
	mean /= maxf(t.size(), 1)
	var sheets := 0
	var cells := 0
	var puddles := 0
	for n in get_tree().get_nodes_in_group(Water.PUDDLES):
		if n is Water.WaterSheet:
			sheets += 1
			var ws := n as Water.WaterSheet
			for d in ws._depth:
				if d > 0.002:
					cells += 1
		else:
			puddles += 1
	var st := _sheet_us.duplicate()
	st.sort()
	var st_mean := 0.0
	for v in st:
		st_mean += v
	st_mean /= maxf(st.size(), 1)
	var sum := WaterDrain.summary(get_tree())
	var accounted := float(sum["active_surface_litres"]) + float(sum["drained_litres"]) + float(sum["evaporated_litres"]) + float(sum["wiped_litres"])
	print("WATERPERF %s: sheet ms/tick mean=%.3f p95=%.2f worst=%.2f | worst tick each second mean=%.2f worst=%.2f ms | sheets=%d cells=%d peak=%d puddles=%d | surface=%.3f drained=%.3f evaporated=%.3f wiped=%.3f accounted=%.3f of %.3f L" % [
		label, st_mean, st[int(st.size() * 0.95)] if st.size() > 0 else 0.0, st[-1] if st.size() > 0 else 0.0,
		mean, t[-1] if t.size() > 0 else 0.0, sheets, cells, _peak_cells, puddles,
		float(sum["active_surface_litres"]), float(sum["drained_litres"]), float(sum["evaporated_litres"]), float(sum["wiped_litres"]), accounted, poured])


func _time_stream(w: Water) -> String:
	var us: Array[int] = []
	for i in 64:
		await get_tree().physics_frame
		var at := Time.get_ticks_usec()
		w._physics_process(1.0 / 72.0)
		us.append(Time.get_ticks_usec() - at)
	us.sort()
	return "median=%d p95=%d us" % [us[32], us[60]]


func _clear() -> void:
	for n in get_tree().get_nodes_in_group(Water.PUDDLES):
		n.free()
	await _wait(0.2)


func _wait(secs: float) -> void:
	for i in int(secs * 72.0):
		await get_tree().physics_frame


func _look(eye: Vector3, at: Vector3) -> void:
	var head: Node3D = app.player.head
	var origin: Node3D = head.get_parent()
	var fwd := -head.global_basis.z
	fwd.y = 0.0
	var want := at - eye
	want.y = 0.0
	if fwd.length() > 0.01 and want.length() > 0.01:
		var pivot := head.global_position
		origin.global_transform = origin.global_transform.translated(-pivot).rotated(Vector3.UP, fwd.signed_angle_to(want, Vector3.UP)).translated(pivot)
	origin.global_position += eye - head.global_position
