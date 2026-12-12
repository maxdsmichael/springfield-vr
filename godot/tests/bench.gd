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
#
# Detail levels: write level names in the bench file (or pass `--bench-levels a,b` on a desktop), and the
# tour runs once per level, the house tidied between as the menu's Tidy does (main.gd tidy: spilt water mopped
# up, and the lights as the settings say), then every door opened again. Tidying lifts the record player's
# needle, so a music `autostart` plays only in a plain tour; the TV's `autostart` keeps the set on. Each
# step's line then starts with its level (`BENCH fov-high:view_tv-room ...`), each level's settings are
# logged as the headset took them (`BENCH level ...`: the eye picture's size and the refresh rate really in
# use), and each ends with its own `BENCH total`. `sweep` runs every level in LEVELS. An empty file runs the
# tour once, as the game is. Foveation, render size, refresh rate and the compositor only exist on a headset.
#   echo sweep > bench && adb push bench /sdcard/Android/data/org.springfieldvr.app/files/bench
#
# Weather: write `weather` in the bench file too (or pass `--bench-weather` on a desktop), and after the tour
# (or after the last level, with the game's own settings back) one more pass measures the same lawn clear, in
# rain and under a moving umbrella, then rain at the kitchen sink, the rumpus room and the treehouse, a storm in
# the yard and a snowy lawn; with the yards built, also the front walk clear and then in autumn with leaves
# blowing about. Its lines start `BENCH weather:` and it ends with `BENCH total level=weather`. It runs once,
# never once per level: it adds 50 seconds, which a sweep would pay at every level. Every tour and
# level starts in clear summer weather, so whatever weather the game was left in can't move its numbers; that
# weather comes back at the end. `--weather-only` runs the weather pass alone, for a short desktop comparison.
#   echo sweep weather > bench && adb push bench /sdcard/Android/data/org.springfieldvr.app/files/bench
extends Node

const WARMUP_S := 20.0    # the house settles, the menu goes, shaders that warm up at load have warmed up
const SETTLE_S := 3.0     # after a level's tidy and settings: a new render size or refresh rate takes hold
const MAIN := preload("res://main.gd")   # the game's own eye picture size (EYE_SCALE), for a desktop run's log
# What each level changes from the game as it is ("base"), one thing each. Since 2026-12-12 the game is what the
# "all" level was before (docs/decisions.md R10), so most levels step one thing back down from it. "old-base" is
# the game as it was before then (foveation 3, scale 1.0, normal filter, the window tiers, props culled as
# built), to compare with the sweeps before it. A headset slows as it warms, so a sweep runs "base" then
# "old-base" first, on a headset that is still cool, one after the other: the two compare with no heat between
# them, and old-base runs where the old base did on 2026-12-12 (first, cool). That night's "all", which base is
# now, ran last on a hot headset, so its numbers are the hotter case. Base differs from that "all" in one pane's
# picture, not its cost: that night only panes named pane_surface got a level's fades, so the back door's porthole
# kept the tiers' (5.0 to 6.6 m) under "all". Now it has "full" too, so past 6.6 m its night lamp glow stays light
# (window_glass.gdshader GLOW_NEAR) instead of rising to full. old-base gives it the tiers', as that night's base
# had. Worth knowing when comparing pictures. old-base's smaller picture (scale 1.0) is one the headset took
# while running that night (the old "all" came straight after scale-1.4). A bigger render size and a faster
# refresh rate come last in a sweep: if the headset can't take one while running, the levels before it are
# already in bench.log.
# foveation: 0 off .. 3 high (dynamic stays as it is, so the headset still lowers it when there's headroom).
#   The game: 1 (project.godot).
# scale: the eye pictures' size, times the headset's own (1680 x 1760 on a Quest 3). The game: 1.2 on a Quest,
#   the runtime's own size on PC VR (main.gd).
# supersampling: the compositor's filter for our picture, 1 normal, 2 quality. The game: 2 (project.godot).
# hz: the refresh rate, with physics ticking as often. The game: 72.
# windows: the window tiers from a yard (RoomView.WINDOW_TIERS). The game: "full", never a painted room.
# props: how far small props and outlines are drawn (House.set_distance_lod: 1 as built, 0 any distance).
#   The game: 0.
const LEVELS := {
	"base": {},
	"old-base": {"foveation": 3, "scale": 1.0, "supersampling": 1, "windows": "tiers", "props": 1.0},
	"fov-medium": {"foveation": 2},
	"fov-high": {"foveation": 3},
	"fov-off": {"foveation": 0},
	"supersample-normal": {"supersampling": 1},
	"windows-tiers": {"windows": "tiers"},
	"windows-first": {"windows": "first"},
	"props-built": {"props": 1.0},
	"props-2x": {"props": 2.0},
	"hz-90": {"hz": 90.0},
	"scale-1.0": {"scale": 1.0},
	"scale-1.4": {"scale": 1.4},
}
const WALK_SPEED := 1.3   # metres a second, a normal walk
const EYE := 1.6

var app: Node
var _steps: Array[Dictionary] = []
var _i := -1
var _t := 0.0
var _wait := WARMUP_S
var _s := {}               # the step being measured
var _all := {"frames": 0, "time": 0.0, "drops": 0, "worst": 0.0, "gpu": 0.0, "draws": 0}
var _file: FileAccess      # the same lines in bench.log (the Quest's files folder, else user://): the log can drop lines
var _levels: Array = []    # detail levels still to run; empty: one tour, as the game is
var _level := ""           # the level running now ("" with no levels)
var _base := {}            # the game's own settings, put back before each level changes its one thing
var _then := Callable()    # what to do once _wait runs out
var _hz := 72.0            # the refresh rate in use: a frame slower than 1.5 of these is a drop
var _with_weather := false              # "weather" in the bench file, or --bench-weather
var _weather_steps: Array[Dictionary] = []   # the weather pass, still to run once the tour and levels are done


func _ready() -> void:
	app = get_parent()
	var dir := Media.QUEST_DIR if DirAccess.dir_exists_absolute(Media.QUEST_DIR) else "user://"
	var flag := FileAccess.get_file_as_string(Media.QUEST_DIR + "bench") if FileAccess.file_exists(Media.QUEST_DIR + "bench") else ""
	_file = FileAccess.open(dir + "bench.log", FileAccess.WRITE)
	_levels = _wanted(flag)   # first: it also reads whether the weather pass was asked for, which _plan needs
	_plan()
	_base = _settings_now()
	_then = _begin


func _plan() -> void:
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
	# And close up, 3.5 m out from the front and the back walls, looking up at both storeys' windows: where
	# the window tiers decide between the real room and its painted stand-in.
	for v in [["front-porch", [5.0, 1.26, 8.75], [5.0, 3.2, 0.0]], ["back-yard", [4.4, 1.26, -8.25], [4.4, 3.2, 0.0]]]:
		if layout.get("yards", {}).has(v[0]):
			_steps.append({"name": "yard %s near" % v[0], "secs": 4.0, "path": [_v(v[1]), _v(v[2])]})
	if _with_weather:
		_plan_weather()
	if "--weather-only" in OS.get_cmdline_user_args():
		_steps.clear()    # straight to the weather pass: no house tour, no levels
		_levels.clear()
	_say("BENCH plan steps=%d weather=%d rooms=%d" % [_steps.size(), _weather_steps.size(), rooms.size()])


# The weather pass: the same lawn clear, in rain and under a moving umbrella, so the three compare; then rain
# where it is heard through the house (the kitchen sink, a corner of the rumpus room, under the treehouse
# roof), a storm with a flash in the back yard, and snow on the front lawn.
func _plan_weather() -> void:
	var lawn := [Vector3(5.6, 1.34, 10.5), Vector3(6, 1.2, 4.8)]
	_weather("clear", "lawn", lawn)
	_weather("rain", "lawn", lawn)
	if app.weather.cover.umbrella:
		_weather_steps.append({"name": "rain umbrella", "secs": 5.0, "path": lawn,
				"start": _umbrella.bind(true), "end": _umbrella.bind(false)})
	_weather("rain", "kitchen", [Vector3(6.46, 1.38, -3.9), Vector3(6.4, 1.44, -6.9)])
	_weather("rain", "rumpus", [Vector3(13.34, 1.15, -5.45), Vector3(13.5, 1.45, -7.0)])
	_weather("rain", "treehouse", [Vector3(8.35, 3.6, -15.4), Vector3(8.4, 3.6, -12.0)])
	_weather("storm", "yard", [Vector3(6.1, 1.34, -9.3), Vector3(5.3, 1.4, -4.4)])
	# The front walk clear in summer, then the same walk in autumn with leaves blown about: the pair compare
	# (`weather:clear_walk`, `weather:autumn_leaves`). Part of this pass, so it runs once and never in the tour.
	if app.house.layout.has("leaf_yards"):
		var walk := [Vector3(3.0, 1.25, 12.78), Vector3(1.15, .8, 10.68)]
		_weather("clear", "walk", walk)
		_weather_steps.append({"name": "autumn leaves", "secs": 5.0, "path": walk,
				"start": func(): app.weather.configure("clear", "autumn"),
				"end": func(): app.weather.leaves.tidy(),
				"leaves": true})
	_weather("snow", "lawn", lawn)


# One weather step. Its name leaves out "weather": the pass's lines already start `BENCH weather:`.
func _weather(mode: String, place: String, path: Array) -> void:
	_weather_steps.append({"name": "%s %s" % [mode, place], "secs": 5.0, "path": path,
		"start": func():
			app.weather.configure(mode, "winter" if mode == "snow" else "summer")
			if mode == "storm":
				app.weather._next_flash = 1.1   # a flash and its thunder inside the five seconds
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


# The levels the bench file (or --bench-levels) names, known ones only, in order; "sweep" is all of them.
# The word "weather" among them (or --bench-weather, or --weather-only) asks for the weather pass as well.
func _wanted(flag: String) -> Array:
	var args := OS.get_cmdline_user_args()
	if "--bench-levels" in args:
		flag = args[args.find("--bench-levels") + 1]
	_with_weather = "--bench-weather" in args or "--weather-only" in args
	var names: Array = []
	# New lines count as spaces too, so `echo weather >> bench` after `echo sweep > bench` still reads as two words.
	for word in flag.replace(",", " ").replace("\n", " ").split(" ", false):
		word = word.strip_edges()
		if word == "sweep":
			names.append_array(LEVELS.keys())
		elif word == "weather":
			_with_weather = true
		elif LEVELS.has(word):
			names.append(word)
		elif word != "":
			_say("BENCH unknown level %s (known: sweep weather %s)" % [word, " ".join(LEVELS.keys())])
	return names


# Starts the tour, or the next level's: the house tidied, every door open, the level's settings on, and a
# few seconds for them to take hold before anything is measured.
func _begin() -> void:
	app.player.body.enabled = false
	var want := {}
	if not _levels.is_empty():
		_level = _levels.pop_front()
		app.tidy()   # as the menu's Tidy: house.tidy() alone would leave every light on with "Lights: All off" saved
		want = _base.merged(LEVELS[_level], true)
		_apply(want)
	# Clear and summer for every tour and level: rain, snow or a storm left on in the settings would add their
	# drops and sounds to every step and the numbers wouldn't compare. The weather pass measures those itself.
	app.weather.configure("clear", "summer")
	if "doorways" in app:
		app.doorways.set_all(true, true)
	_i = -1
	_all = {"frames": 0, "time": 0.0, "drops": 0, "worst": 0.0, "gpu": 0.0, "draws": 0}
	if _level == "":
		_say(_describe(_base))
		_report_tv()
		_next()
		return
	_wait = SETTLE_S
	_then = func():
		_say(_describe(want))   # after the settle: a new render size or refresh rate has taken hold by now
		_next()


# The weather pass, once, after the tour or the last level: tidied like a level, so the water the tour spilt
# isn't still on the kitchen floor, with the game's own settings and every door open.
func _begin_weather() -> void:
	var after_levels := LEVELS.has(_level)
	_steps = _weather_steps
	_weather_steps = []
	_level = "weather"
	app.tidy()
	if "doorways" in app:
		app.doorways.set_all(true, true)
	_i = -1
	_all = {"frames": 0, "time": 0.0, "drops": 0, "worst": 0.0, "gpu": 0.0, "draws": 0}
	if not after_levels:
		_next()
		return
	# The game's own settings just went back on: the same settle as a level, then its log line, which also
	# reads the refresh rate back, so drops count against the game's own rate and not the last level's.
	_wait = SETTLE_S
	_then = func():
		_say(_describe(_base))
		_next()


func _process(dt: float) -> void:
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0:
			_then.call()
		return
	_t += dt
	var s := _s
	_place(s)
	if s.get("leaves", false):
		# A worst case: a stream that stands in for the leaf blower the game doesn't have yet (the body is off
		# on the bench, so there are no footsteps), sweeping the same patch so that leaves are picked up, fly
		# and settle all through the step. It keeps the most leaves the field allows in the air (40); wind and
		# feet alone have never put more than about 8 up at once.
		var direction := Vector3(sin(_t * 4.2) * .65, -.18, -1)
		app.weather.leaves.blow(Vector3(2.06, -.13, 12.82), direction, 3.2, .94, dt)
	var settled: bool = s.get("walk", false) or _t > 0.5
	if not settled:
		s["arrive"] = maxf(s["arrive"], dt)
	else:
		s["frames"] += 1
		s["time"] += dt
		s["worst"] = maxf(s["worst"], dt)
		if dt > 1.5 / _hz:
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
		if not _steps.is_empty():   # --weather-only has no house tour to total
			_say("BENCH total%s fps=%.1f worst_ms=%.1f drops=%d gpu_ms=%.1f draws=%d frames=%d measured_s=%.2f" % [(" level=" + _level) if _level != "" else "",
				_all["frames"] / maxf(_all["time"], 0.001), _all["worst"] * 1000.0, _all["drops"], _all["gpu"], _all["draws"],
				_all["frames"], _all["time"]])
			_report_tv()
		if not _levels.is_empty():
			_begin()
			return
		if LEVELS.has(_level):
			_apply(_base)   # the game as it was, for whoever puts the headset on next, and for the weather pass
		if not _weather_steps.is_empty():
			_begin_weather()
			return
		app.weather.configure(app.settings.value("weather"), app.settings.season())   # the saved weather, as main.gd sets it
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
	_all["gpu"] = maxf(_all["gpu"], s["gpu"])
	_all["draws"] = maxi(_all["draws"], s["draws"])
	_say("BENCH %s fps=%.1f avg_ms=%.2f worst_ms=%.1f arrive_ms=%.1f drops=%d cpu_ms=%.1f phys_ms=%.1f gpu_ms=%.1f draws=%d prims=%d" % [
		((_level + ":") if _level != "" else "") + s["name"].replace(" ", "_"), s["frames"] / maxf(s["time"], 0.001), 1000.0 * s["time"] / maxi(s["frames"], 1), s["worst"] * 1000.0,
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


func _report_tv() -> void:
	# Prove playback without putting the owner's filenames in a shareable log.
	for prop in app.house.behaviours:
		if prop.get_script() == preload("res://behaviours/tv.gd"):
			var video: VideoStreamPlayer = prop.video
			if video and video.is_playing() and not video.paused:
				var texture := video.get_video_texture()
				_say("BENCH video %dx%d position_s=%.2f defaults=%s" % [
					texture.get_width(), texture.get_height(), video.stream_position, str(prop.using_defaults)])
				return
	_say("BENCH video off")


func _say(line: String) -> void:
	print(line)
	if _file:
		_file.store_line(line)
		if line.begins_with("BENCH total") or line == "BENCH done":
			_file.flush()


func _taps(on: bool) -> void:
	for b in app.house.behaviours:
		if b.has_method("run") and b.get_script() and String(b.get_script().resource_path).ends_with("tap.gd"):
			b.run(on)


# The settings a level can change, as they are now. Off a headset, the headset's ones are what the game would ask
# a Quest for (PC VR keeps its runtime's own size, so a PC VR headset reads back its own scale here).
func _settings_now() -> Dictionary:
	var xr := _xr()
	return {
		"foveation": xr.foveation_level if xr else int(ProjectSettings.get_setting("xr/openxr/foveation_level", 0)),
		"scale": xr.render_target_size_multiplier if xr else MAIN.EYE_SCALE,
		"hz": xr.display_refresh_rate if xr and xr.display_refresh_rate > 0.0 else 72.0,
		"supersampling": int(ProjectSettings.get_setting("xr/openxr/extensions/meta/composition_layer_settings/main_projection_layer/filtering/supersampling_mode", 1)),
		"windows": app.house.view.window_tiers,
		"props": app.house.distance_lod,
	}


# Puts these settings on.
func _apply(want: Dictionary) -> void:
	var xr := _xr()
	if xr:
		xr.foveation_level = want.foveation
		xr.render_target_size_multiplier = want.scale
		for rate: float in xr.get_available_display_refresh_rates():
			if absf(rate - float(want.hz)) < 0.5:   # the headset's own numbers can be a hair off 72.0, 90.0
				xr.display_refresh_rate = rate
				Engine.physics_ticks_per_second = roundi(want.hz)   # int() would make a reported 71.99 Hz tick at 71
		if Engine.has_singleton("OpenXRFbCompositionLayerSettingsExtension"):
			var layer: Object = Engine.get_singleton("OpenXRFbCompositionLayerSettingsExtension")
			if layer.call("is_enabled"):
				layer.call("set_projection_layer_supersampling_mode", want.supersampling)
	app.house.view.set_window_tiers(want.windows)
	app.house.set_distance_lod(want.props)


# What the headset really took: a setting it can't change while running shows here as unchanged. The eye
# picture's size (rt) is what OpenXR was asked for; if gpu_ms doesn't move with it, it wasn't taken. Off a
# headset nothing is taken: the line shows what was asked (scale, foveation) and says so.
func _describe(want: Dictionary) -> String:
	var xr := _xr()
	_hz = xr.display_refresh_rate if xr and xr.display_refresh_rate > 0.0 else 72.0
	var size := xr.get_render_target_size() if xr else Vector2.ZERO
	return "BENCH level %s rt=%dx%d scale=%.2f hz=%.0f physics=%d foveation=%d dynamic=%s supersampling=%d windows=%s props=%.1f%s" % [
		_level if _level != "" else "default", size.x, size.y, xr.render_target_size_multiplier if xr else float(want.scale), _hz, Engine.physics_ticks_per_second,
		xr.foveation_level if xr else int(want.foveation), str(xr.foveation_dynamic) if xr else "-", want.supersampling,
		want.windows, want.props, "" if xr else " (no headset: as asked)"]


func _xr() -> OpenXRInterface:
	var xr := XRServer.find_interface("OpenXR") as OpenXRInterface
	return xr if xr and xr.is_initialized() else null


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
