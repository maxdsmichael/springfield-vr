# The benchmark tour: moves your head through the house on its own and logs how long frames took, so a
# change can be measured on the headset before and after. Start it with `--bench`, or on the Quest by
# putting an empty file named `bench` in the app's files folder:
#   adb push bench /sdcard/Android/data/org.springfieldvr.app/files/bench
# Each step prints one line (adb logcat -s godot:*), then `BENCH done` and a total:
#   BENCH <step> fps=.. avg_ms=.. worst_ms=.. arrive_ms=.. drops=.. cpu_ms=.. phys_ms=.. gpu_ms=.. draws=.. prims=..
# `drops` counts frames slower than 1.5 refreshes, which you see as a stutter. `arrive_ms` is the slowest
# frame in a view's first half second (teleporting there), kept apart so it doesn't hide the steady cost.
# Walks go through every doorway and arch at walking pace with every door open, which is where frames
# dropped when you crossed a threshold. The water steps run every tap and spill a bucket on the kitchen floor.
extends Node

const WARMUP_S := 20.0    # the house settles, the menu goes, shaders that warm up at load have warmed up
const WALK_SPEED := 1.3   # metres a second, a normal walk
const EYE := 1.6

var app: Node
var _steps: Array[Dictionary] = []
var _i := -1
var _t := 0.0
var _wait := WARMUP_S
var _s := {}               # the step being measured
var _all := {"frames": 0, "time": 0.0, "drops": 0, "worst": 0.0}
var _file: FileAccess      # the same lines in bench.log (the Quest's files folder, else user://): the log can drop lines


func _ready() -> void:
	app = get_parent()
	var dir := Media.QUEST_DIR if DirAccess.dir_exists_absolute(Media.QUEST_DIR) else "user://"
	_file = FileAccess.open(dir + "bench.log", FileAccess.WRITE)
	_plan()


func _plan() -> void:
	var saved_mode: String = app.weather.mode
	var saved_season: String = app.weather.season
	app.weather.configure("clear", "summer")
	var layout: Dictionary = app.house.layout if "layout" in app.house else {}
	if layout.is_empty():
		var f := FileAccess.open("res://generated/house.json", FileAccess.READ)
		layout = JSON.parse_string(f.get_as_text()).get("layout", {}) if f else {}
	var rooms: Dictionary = layout.get("rooms", {})
	# Spec views (rooms/<room>/spec.json cameras) in house coordinates: standing still.
	for v in [["tv-room", [3.4, 1.15, -1.75], [0.3, 0.8, -2.3]], ["kitchen", [8.54, 1.6, -0.75], [5.94, 1.1, -4.6]],
			["living-room", [3.9, 1.6, 3.14], [0.0, 0.9, 3.04]], ["front-hall", [4.94, 1.6, 4.99], [6.36, 1.0, 1.24]],
			["dining-room", [7.38, 1.6, 4.79], [9.58, 1.0, 0.64]], ["rumpus-room", [10.82, 1.6, -3.7], [14.72, 0.8, -3.84]],
			["garage", [15.42, 1.6, 3.24], [12.02, 0.9, -1.76]], ["basement", [0.35, -1.14, -0.3], [7.07, -1.74, -3.68]],
			["upstairs-hall", [6.24, 4.34, 0.79], [10.28, 3.74, 0.14]], ["parents-bedroom", [3.3, 4.34, -0.01], [1.0, 3.64, 4.54]],
			["bathroom", [8.08, 4.34, 1.54], [7.53, 3.49, 4.84]], ["barts-room", [8.85, 4.34, -0.95], [8.18, 3.54, -4.2]]]:
		_steps.append({"name": "view " + v[0], "secs": 3.5, "path": [_v(v[1]), _v(v[2])]})
	# Through every doorway and arch: from 1.5 m before it to 1.5 m past it, across its thin side.
	for p in layout.get("portals", []):
		var box := _box(p["box"])
		var thin := 0 if box.size.x < box.size.z else 2
		if box.size.y < 0.5 or box.size[thin] > 0.6:
			continue   # the hole over a flight of stairs: the stairs walk below goes through those
		var c := box.get_center()
		c.y = box.position.y + EYE
		var across := Vector3.ZERO
		across[thin] = 1.5
		_steps.append({"name": "walk %s>%s" % p["rooms"], "secs": 3.0 / WALK_SPEED, "path": [c - across, c + across], "walk": true})
	# Up the stairs from the front hall to the upstairs hall, and back down.
	var up: Array[Vector3] = [Vector3(5.04, 1.65, 1.09), Vector3(5.5, 1.65, 4.2), Vector3(4.69, 4.34, 3.91), Vector3(6.24, 4.34, 1.36), Vector3(8.5, 4.34, 0.6)]
	_steps.append({"name": "walk stairs up", "secs": 9.0, "path": up, "walk": true})
	var down := up.duplicate()
	down.reverse()
	_steps.append({"name": "walk stairs down", "secs": 9.0, "path": down, "walk": true})
	# Water: every tap on, looking at the kitchen sink; then a bucket on the kitchen floor; then the bathroom.
	var sink := [Vector3(8.54, 1.6, -0.75), Vector3(5.94, 1.1, -4.6)]
	_steps.append({"name": "water taps", "secs": 8.0, "path": sink, "start": func(): _taps(true)})
	_steps.append({"name": "water spill", "secs": 10.0, "path": sink, "start": func(): Water.splash(app.get_world_3d(), app, Vector3(7.0, 0.05, -2.6), 1.5)})
	_steps.append({"name": "water bathroom", "secs": 6.0, "path": [Vector3(8.08, 4.34, 1.54), Vector3(7.53, 3.49, 4.84)],
		"end": func(): _taps(false)})
	# Outdoors, looking back at the house from the far side of each yard.
	var middle := Vector3(7.0, 1.5, -0.5)
	for yard in layout.get("yards", {}):
		var b := _box(layout["yards"][yard])
		var far := b.get_center()
		far.y = b.position.y + EYE
		far += (far - middle).normalized() * 0.4 * maxf(b.size.x, b.size.z)
		_steps.append({"name": "yard " + yard, "secs": 4.0, "path": [far, middle]})
	if "--weather-only" in OS.get_cmdline_user_args():
		_steps.clear()
	var lawn := [Vector3(5.6, 1.34, 10.5), Vector3(6, 1.2, 4.8)]
	_weather("clear", "lawn", lawn)
	_weather("rain", "lawn", lawn)
	if app.weather.cover.umbrella:
		_steps.append({"name": "weather rain umbrella", "secs": 5.0, "path": lawn,
				"start": _umbrella.bind(true), "end": _umbrella.bind(false)})
	_weather("rain", "kitchen", [Vector3(6.46, 1.38, -3.9), Vector3(6.4, 1.44, -6.9)])
	_weather("rain", "rumpus", [Vector3(13.34, 1.15, -5.45), Vector3(13.5, 1.45, -7.0)])
	_weather("rain", "treehouse", [Vector3(8.35, 3.6, -15.4), Vector3(8.4, 3.6, -12.0)])
	_weather("storm", "yard", [Vector3(6.1, 1.34, -9.3), Vector3(5.3, 1.4, -4.4)])
	if app.house.layout.has("leaf_yards"):
		var walk := [Vector3(3.0, 1.25, 12.78), Vector3(1.15, .8, 10.68)]
		_weather("clear", "walk", walk)
		_steps.append({"name": "weather autumn leaves", "secs": 5.0, "path": walk,
				"start": func(): app.weather.configure("clear", "autumn"),
				"end": func(): app.weather.leaves.tidy(),
				"leaves": true})
	_weather("snow", "lawn", lawn)
	_steps[-1]["end"] = func(): app.weather.configure(saved_mode, saved_season)
	_say("BENCH plan steps=%d rooms=%d" % [_steps.size(), rooms.size()])


func _weather(mode: String, place: String, path: Array) -> void:
	_steps.append({"name": "weather %s %s" % [mode, place], "secs": 5.0, "path": path,
		"start": func():
			app.weather.configure(mode, "winter" if mode == "snow" else "summer")
			if mode == "storm":
				app.weather._next_flash = 1.1
	})


# Keep the same lawn view and rain. Sweep a tilted rim across both ears.
func _umbrella(open: bool) -> void:
	var prop: Node = app.weather.cover.umbrella
	var view: Node = app.house.view
	var entry: Dictionary = view._entry_of[prop.carried]
	if open:
		var pole: RigidBody3D = prop.carried.body
		pole.freeze = true
		pole.global_transform = Transform3D(Basis(Vector3.BACK, 0.13), Vector3(5.70, 1.05, 10.27))
		prop._set_cover(true)
		prop._dome.scale = Vector3.ONE
		view._lies_in(entry, "front-porch", true)
		var sweep := create_tween().set_trans(Tween.TRANS_SINE)
		for x in [6.46, 4.94, 5.70]:
			sweep.tween_property(pole, "global_position:x", x, 1.5)
	else:
		prop.tidy()
		prop.carried.tidy()
		view._lies_in(entry, entry.home, false)
	view._show_loose(entry)


func _process(dt: float) -> void:
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0:
			app.player.body.enabled = false
			if "doorways" in app:
				app.doorways.set_all(true, true)
			_next()
		return
	_t += dt
	var s := _s
	_place(s)
	if s.get("leaves", false):
		# Several passes through the same patch exercise pickup, flight and settling.
		var direction := Vector3(sin(_t * 4.2) * .65, -.18, -1)
		app.weather.leaves.blow(Vector3(2.06, -.13, 12.82), direction, 3.2, .94, dt)
	var settled: bool = s.get("walk", false) or _t > 0.5
	if not settled:
		s["arrive"] = maxf(s["arrive"], dt)
	else:
		s["frames"] += 1
		s["time"] += dt
		s["worst"] = maxf(s["worst"], dt)
		if dt > 1.5 / 72.0:
			s["drops"] += 1
		s["cpu"] = maxf(s["cpu"], Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		s["phys"] = maxf(s["phys"], Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		s["draws"] = maxi(s["draws"], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		s["prims"] = maxi(s["prims"], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		if s["frames"] % 12 == 0:
			s["gpu"] = maxf(s["gpu"], _gpu_ms())
	if _t >= s["secs"]:
		_report(s)
		_next()


func _next() -> void:
	if _i >= 0 and _steps[_i].has("end"):
		_steps[_i]["end"].call()
	_i += 1
	if _i >= _steps.size():
		_say("BENCH total fps=%.1f worst_ms=%.1f drops=%d" % [_all["frames"] / maxf(_all["time"], 0.001), _all["worst"] * 1000.0, _all["drops"]])
		_say("BENCH done")
		set_process(false)
		if "--bench" in OS.get_cmdline_user_args():
			get_tree().quit()   # a desktop run ends here; on the headset the app stays open
		return
	_t = 0.0
	_s = _steps[_i].merged({"frames": 0, "time": 0.0, "worst": 0.0, "arrive": 0.0, "drops": 0, "cpu": 0.0, "phys": 0.0, "gpu": 0.0, "draws": 0, "prims": 0})
	if _s.has("start"):
		_s["start"].call()


func _report(s: Dictionary) -> void:
	_all["frames"] += s["frames"]
	_all["time"] += s["time"]
	_all["drops"] += s["drops"]
	_all["worst"] = maxf(_all["worst"], s["worst"])
	_say("BENCH %s fps=%.1f avg_ms=%.2f worst_ms=%.1f arrive_ms=%.1f drops=%d cpu_ms=%.1f phys_ms=%.1f gpu_ms=%.1f draws=%d prims=%d" % [
		s["name"].replace(" ", "_"), s["frames"] / maxf(s["time"], 0.001), 1000.0 * s["time"] / maxi(s["frames"], 1), s["worst"] * 1000.0,
		s["arrive"] * 1000.0, s["drops"], s["cpu"], s["phys"], s["gpu"], s["draws"], s["prims"]])


# Puts the head on the step's path: the eye moves along it over the step, looking along it (a walk) or at
# its last point (a view). The headset's own turn and tilt still add on top, as when you wear it.
func _place(s: Dictionary) -> void:
	var path: Array = s["path"]
	var eye: Vector3 = path[0]
	var look: Vector3 = path[-1]
	if s.get("walk", false):
		var along := clampf(_t / s["secs"], 0.0, 1.0) * (path.size() - 1)
		var k := mini(int(along), path.size() - 2)
		eye = (path[k] as Vector3).lerp(path[k + 1], along - k)
		look = eye + ((path[k + 1] as Vector3) - (path[k] as Vector3))
	var head: Node3D = app.player.head
	var origin: Node3D = head.get_parent()
	var fwd := -head.global_basis.z
	fwd.y = 0.0
	var want := look - eye
	want.y = 0.0
	if fwd.length() > 0.01 and want.length() > 0.01:
		var pivot := head.global_position
		origin.global_transform = origin.global_transform.translated(-pivot).rotated(Vector3.UP, fwd.signed_angle_to(want, Vector3.UP)).translated(pivot)
	origin.global_position += eye - head.global_position


func _say(line: String) -> void:
	print(line)
	if _file:
		_file.store_line(line)
		_file.flush()


func _taps(on: bool) -> void:
	for b in app.house.behaviours:
		if b.has_method("run") and b.get_script() and String(b.get_script().resource_path).ends_with("tap.gd"):
			b.run(on)


func _gpu_ms() -> float:
	var m: Variant = app.get("_xr_metrics")
	if m == null:
		return 0.0
	var state: Variant = m.call("query_performance_metrics_counter", "/perfmetrics_meta/app/gpu_time")
	return float(state.get("float_value", 0.0)) if state is Dictionary and int(state.get("counter_flags", 0)) & 4 else 0.0


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func _box(b: Array) -> AABB:
	return AABB(_v(b[0]), _v(b[1]) - _v(b[0]))
