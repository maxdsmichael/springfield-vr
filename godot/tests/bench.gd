# The benchmark tour: moves your head through the house on its own and logs how long frames took, so a
# change can be measured on the headset before and after. Start it with `--bench`, or on the Quest by
# putting an empty file named `bench` in the app's files folder:
#   adb push bench /sdcard/Android/data/org.springfieldvr.app/files/bench
# Each step prints one line (adb logcat -s godot:*), then `BENCH done` and a total:
#   BENCH <step> fps=.. avg_ms=.. worst_ms=.. arrive_ms=.. drops=.. cpu_ms=.. phys_ms=.. gpu_ms=.. draws=.. prims=.. early=..
# `early` counts the late frames in the first half second of a moving step.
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
# never once per level. The normal tour starts in clear summer weather. The night route
# starts in rain. Both return to the saved weather at the end. `--weather-only` runs the weather pass alone, for a short desktop comparison.
#   echo sweep weather > bench && adb push bench /sdcard/Android/data/org.springfieldvr.app/files/bench
# Write "crossings" to run just the doorways and stairs.
# Write "walkthrough" to the flag for the recorded night-rain route, including the
# menu, looking at the house from the yard and from the treehouse. Safe for an unworn headset only.
extends Node

const WARMUP_S := 20.0    # the house settles, the menu goes, shaders that warm up at load have warmed up
const SETTLE_S := 3.0     # after a level's tidy and settings: a new render size or refresh rate takes hold
const MAIN := preload("res://main.gd")   # the game's own eye picture size (EYE_SCALE), for a desktop run's log
# Compare one change at a time with the installed defaults. "unlimited" reproduces the
# overdraw from the original yard walk. "old-base" predates the 1.2 eye scale.
const LEVELS := {
	"base": {},
	"msaa-4": {"aa": Viewport.MSAA_4X},
	"unlimited": {"aa": Viewport.MSAA_4X, "windows": "full", "props": 0.0, "dynamic": true},
	"dynamic": {"dynamic": true},
	"windows-full": {"windows": "full"},
	"props-all": {"props": 0.0},
	"old-base": {"aa": Viewport.MSAA_4X, "foveation": 3, "dynamic": true, "scale": 1.0, "supersampling": 1, "windows": "tiers", "props": 1.0},
	"fov-medium": {"foveation": 2},
	"fov-high": {"foveation": 3},
	"fov-off": {"foveation": 0},
	"supersample-normal": {"supersampling": 1},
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
var _walkthrough := false
var _interactions := false
var _fridge := false
var _nursery := false
var _upstairs := false
var _bathrooms := false
var _dry_rooms := false
var _workbench := false
var _crossings := false
var _last_frame_us := 0
var _with_weather := false              # "weather" in the bench file, or --bench-weather
var _weather_steps: Array[Dictionary] = []   # the weather pass, still to run once the tour and levels are done


func _ready() -> void:
	app = get_parent()
	# A separate local release must read and write its own test files.
	var quest := Media.quest_dir()
	var dir := quest if DirAccess.dir_exists_absolute(quest) else "user://"
	var flag := FileAccess.get_file_as_string(quest + "bench") if FileAccess.file_exists(quest + "bench") else ""
	_file = FileAccess.open(dir + "bench.log", FileAccess.WRITE)
	_levels = _wanted(flag)   # first: it also reads whether the weather pass was asked for, which _plan needs
	var walls: SoundWalls = app.house.walls
	_say("BENCH acoustics rooms=%d pc_detail=%s bypass=%s" % [walls.responses.size(), Settings.pc_detail, _dry_rooms])
	if _dry_rooms:
		# A fresh app per pass keeps the delay lines empty. Leave wall
		# transmission and speaker volume active for both measurements.
		for room: String in walls.responses:
			var bus := AudioServer.get_bus_index(SoundWalls.PREFIX + room)
			for slot in AudioServer.get_bus_effect_count(bus) - 2:
				AudioServer.set_bus_effect_enabled(bus, slot, false)
	_plan()
	_base = _settings_now()
	_then = _begin


func _plan() -> void:
	if app.house.has_node("moes"):
		var table: Node = app.house.get_node("moes").find_child("pool bed", true, false).get_meta("behaviour")
		var bed: Vector3 = table.global_position
		var end := [bed + Vector3(-1.64, 0.75, 0), bed]
		var rail := [bed + Vector3(0, 0.83, 1.06), bed + Vector3(0, 0.36, 0)]
		_steps.append({"name": "pool ready", "path": end, "secs": 5.0})
		_steps.append({"name": "pool break", "path": rail, "secs": 9.0, "action": func():
			if table.has_method("strike"):
				table.strike(Vector2.RIGHT, 6.0, Vector2.ZERO)})
		_steps.append({"name": "pool turn", "path": end, "secs": 8.0, "action": func():
			# A repeatable called eight, regardless of the result of the break.
			if table.has_method("strike"):
				table.tidy()
				table.game.ai = true
				table.game.breaking = false
				table.game.suit = 1
				table.table.clear()
				table.table.place(0, Vector2.ZERO)
				table.table.place(8, Vector2(0.28, 0))
				table.bot.rng.seed = 15
				table.balls.reset()
				table._refresh()})
		return
	var layout: Dictionary = app.house.layout if "layout" in app.house else {}
	if layout.is_empty():
		var f := FileAccess.open("res://generated/house.json", FileAccess.READ)
		layout = JSON.parse_string(f.get_as_text()).get("layout", {}) if f else {}
	var rooms: Dictionary = layout.get("rooms", {})
	if _workbench:
		_plan_workbench()
		return
	if _bathrooms:
		_plan_bathrooms()
		return
	if _upstairs:
		_plan_upstairs()
		return
	if _nursery:
		_plan_nursery()
		_say("BENCH plan nursery steps=%d" % _steps.size())
		return
	if _fridge:
		_plan_fridge()
		_say("BENCH plan fridge steps=%d" % _steps.size())
		return
	if _interactions:
		_plan_interactions()
		if _with_weather:
			_plan_weather()
		_say("BENCH plan interactions steps=%d rooms=%d" % [_steps.size(), rooms.size()])
		return
	if _walkthrough:
		_plan_walkthrough()
		if _with_weather:
			_plan_weather()
		_say("BENCH plan walkthrough steps=%d rooms=%d" % [_steps.size(), rooms.size()])
		return
	# Spec views (rooms/<room>/spec.json cameras) in house coordinates: standing still.
	for v in [["tv-room", [3.4, 1.15, -1.75], [0.3, 0.8, -2.3]], ["kitchen", [8.54, 1.6, -0.75], [5.94, 1.1, -4.6]],
			["living-room", [3.9, 1.6, 3.14], [0.0, 0.9, 3.04]], ["front-hall", [4.94, 1.6, 4.99], [6.36, 1.0, 1.24]],
			["dining-room", [7.38, 1.6, 4.79], [9.58, 1.0, 0.64]], ["rumpus-room", [11.42, 1.6, -3.7], [15.32, 0.8, -3.84]],
			["garage", [16.02, 1.6, 3.24], [12.62, 0.9, -1.76]], ["basement", [0.35, -1.14, -0.3], [7.07, -1.74, -3.68]],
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
	if _crossings:
		# Include the room before the first walk so the first turn is the same
		# as in the full tour. Keep abrupt transitions in the measurements.
		_steps = _steps.filter(func(s: Dictionary) -> bool: return s.get("walk", false) or s.name == "view barts-room")
		if _with_weather:
			_plan_weather()
		_say("BENCH plan crossings steps=%d" % _steps.size())
		return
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
	_plan_cars()
	if _with_weather:
		_plan_weather()
	if "--weather-only" in OS.get_cmdline_user_args():
		_steps.clear()    # straight to the weather pass: no house tour, no levels
		_levels.clear()
	_say("BENCH plan steps=%d weather=%d rooms=%d" % [_steps.size(), _weather_steps.size(), rooms.size()])


# Leave the existing garage and yard views intact for comparisons. See
# the engine up close, then look past both cars through the open shutter.
func _plan_cars() -> void:
	var sedan: Node
	var wagon: Node
	var shutter: Node
	for prop in app.house.behaviours:
		match prop.get_script():
			preload("res://behaviours/homers_car.gd"):
				sedan = prop
			preload("res://behaviours/marges_car.gd"):
				wagon = prop
			preload("res://behaviours/garage_door.gd"):
				shutter = prop
	if not sedan or not wagon or not shutter:
		return
	_steps.append({"name": "sedan bay", "secs": 4.0,
		"path": [sedan.frame.to_global(Vector3(-.45,1.65,-2.88)), sedan.frame.to_global(Vector3(0,.74,-1.59))],
		"action": func():
			for lid: Hinge in sedan.lids:
				lid.set_angle(lid.high)})
	_steps.append({"name": "wagon gate", "secs": 5.0,
		"path": [Vector3(11.74,1.52,6.28), wagon.frame.to_global(Vector3(0,.88,1.7))],
		"start": func():
			shutter.opening = 1.0
			shutter._place()
			for lid: Hinge in wagon.lids:
				lid.set_angle(lid.high),
		"end": func():
			for car: Node in [wagon, sedan]:
				for lid: Hinge in car.lids:
					lid.tidy()
			shutter.tidy()})


# Keep the eye fixed for the two door transitions. Trigger after the arrival frames,
# so bringing the shelves into view and popping the cap count towards the frame budget.
func _plan_fridge() -> void:
	for f in app.house.behaviours:
		if f.get_script() != preload("res://behaviours/fridge.gd"):
			continue
		var middle: Vector3 = f._cabinet_box.get_center()
		var view := [middle + Vector3(-1.55, 0.32, 0), middle]
		var shelf := Vector3(middle.x - 0.14, f.bottles[0].body.global_position.y, middle.z)
		var close := [shelf + Vector3(-0.52, 0.21, 0.05), shelf]
		var door: Hinge = f._fridge_hinge
		var freezer: Hinge = f._freezer_hinge
		_steps.append({"name": "closed", "path": view, "secs": 4.0})
		_steps.append({"name": "open", "path": view, "secs": 4.0, "action": _fridge_door.bind(door, true)})
		_steps.append({"name": "cap", "path": close, "secs": 4.0, "action": f.bottles[0].uncap})
		_steps.append({"name": "both", "path": view, "secs": 4.0, "action": _fridge_door.bind(freezer, true)})
		_steps.append({"name": "freezer", "path": view, "secs": 4.0, "action": _fridge_door.bind(door, false)})
		_steps.append({"name": "shut", "path": view, "secs": 4.0, "action": _fridge_door.bind(freezer, false)})
		return


func _fridge_door(door: Hinge, open: bool) -> void:
	door.set_angle(deg_to_rad(95.0) if open else 0.0)
	if open:
		door.opened.emit()
	else:
		door.shut.emit()


# Repeat the interactions that can hitch even when a walk through the room is smooth.
# Use a cold launch without episodes/autostart. Let the snow and the actual seek finish in view.
func _plan_interactions() -> void:
	var sets := {}
	var tap: Node
	var grill: Node
	var fluid: Node
	var deck: Node
	for prop in app.house.behaviours:
		var script: Script = prop.get_script()
		if script == preload("res://behaviours/tv.gd"):
			sets[String(prop.get_meta("room").name)] = prop
		elif script == preload("res://behaviours/vcr.gd") and prop.get_meta("room").name == &"tv-room":
			deck = prop
		elif script == preload("res://behaviours/tap.gd") and prop.get_meta("room").name == &"kitchen":
			tap = prop
		elif script == preload("res://behaviours/barbecue.gd"):
			grill = prop
		elif script == preload("res://behaviours/lighter_fluid.gd") and prop.get_meta("room").name == &"back-yard":
			fluid = prop
	if tap:
		var sink: Vector3 = tap.water.global_position
		var gaze := [sink + Vector3(0, 0.48, 0.65), sink - Vector3.UP * 0.16]
		_steps.append({"name": "sink", "path": gaze, "secs": 8.0, "start": tap.run.bind(true)})
		var hands := SinkHands.new()
		if hands.setup(app, tap):
			_steps.append({"name": "glass", "path": gaze, "secs": 7.5, "hands": hands,
				"start": hands.start, "end": func(): _say(hands.finish())})
		_steps.append({"name": "drain", "path": gaze, "secs": 3.0, "start": tap.run.bind(false)})
	for room in ["rumpus-room", "tv-room"]:
		if not sets.has(room):
			continue
		var tv: Node = sets[room]
		var screen: Vector3 = tv.screen_middle()
		var path := [screen + tv.front * 0.78 + Vector3.UP * 0.42, screen]
		var keys: Array = tv.seasons.keys()
		keys.sort()
		if keys.is_empty():
			_say("BENCH video unavailable")
			continue
		var first: int = keys[0]
		if room == "tv-room" and deck and not deck.tapes.is_empty():
			var tape: Dictionary = deck.tapes[mini(2, deck.tapes.size() - 1)]
			_steps.append({"name": "insert", "path": path, "secs": 5.5, "action": deck.insert_tape.bind(tape), "tv": tv})
		else:
			_steps.append({"name": "power", "path": path, "secs": 4.0, "action": _channel.bind(tv, first), "tv": tv})
		_steps.append({"name": "tune " + room, "path": path, "secs": 4.0, "action": tv._step.bind("episode", 1), "tv": tv})
		_steps.append({"name": "off " + room, "path": path, "secs": 2.0, "action": tv._power})
	if grill:
		var coals: Vector3 = grill.coals_world()
		_steps.append({"name": "flare close", "path": [coals + Vector3(0, 0.75, -0.58), coals + Vector3.UP * 0.47],
			"secs": 4.0, "start": func(): app.weather.configure("cloudy", "summer"), "flare": grill, "end": grill.tidy})
		if fluid:
			var pour := FluidPour.new()
			pour.main = app
			pour.prop = fluid
			pour.grill = grill
			_steps.append({"name": "fluid close", "path": [coals + Vector3(0, 0.75, -0.58), coals], "secs": 6.0,
				"hands": pour, "start": pour.start, "end": func(): _say(pour.finish())})
	var tree := [Vector3(8.35, 3.68, -15.35), Vector3(7.65, 2.35, -4.2)]
	_steps.append({"name": "sky", "path": tree, "secs": 4.5, "menu": true,
		"start": func(): app.weather.configure("storm", "autumn"), "action": _change_sky})


# The normal basement view is across the room. Here the moving parts fill the view.
func _plan_workbench() -> void:
	var floor_at := Vector3(0, -2.74, 0)
	var drawers: Array[Slide] = []
	var lamp: Node
	var level: Node
	for item: Holdable in get_tree().get_nodes_in_group(Holdable.GROUP):
		if item is Slide and item.part.name.begins_with("workbench drawers drawer "):
			drawers.append(item)
	for prop in app.house.behaviours:
		if prop.name == &"lamp (bench lamp)":
			lamp = prop
		elif prop.name == &"spirit_level (bench level)":
			level = prop
	if not lamp or not level:
		_say("BENCH workbench missing basement tools")
		return
	var wide := [floor_at + Vector3(4.52, 1.5, -2.0), floor_at + Vector3(4.5, 0.97, -0.15)]
	var top := [floor_at + Vector3(4.44, 1.31, -1.65), floor_at + Vector3(5.08, 0.55, -0.7)]
	var close := [floor_at + Vector3(4.72, 1.44, -1.27), floor_at + Vector3(4.72, 1.18, -0.61)]
	var lift := LevelLift.new()
	lift.main = app
	lift.prop = level
	var saved := {}
	_steps.append({"name": "workbench", "path": wide, "secs": 5.0, "action": lamp.switch,
		"start": func():
			saved.lit = lamp.on
			lamp.set_lights(false)})
	_steps.append({"name": "tool drawers", "path": top, "secs": 5.0, "action": func():
		for drawer in drawers:
			drawer.set_offset(drawer.high)})
	_steps.append({"name": "spirit level", "path": close, "secs": 6.0, "hands": lift,
		"start": lift.start, "end": func():
			var opened := drawers.filter(func(d: Slide): return d.offset() > 0.34).size()
			_say("BENCH workbench lit=%s drawers=%d %s" % [lamp.on, opened, lift.finish()])
			for drawer in drawers:
				drawer.set_offset(0.0)
			lamp.set_lights(saved.lit)})


# Run the same camera path on the old painted chest and the working one.
# Show all the hollows and their contents together, then lift the real pacifier.
func _plan_nursery() -> void:
	var floor_at := Vector3(8.92, 2.74, 5.24)
	var wide := [floor_at + Vector3(1.55, 1.5, -3.5), floor_at + Vector3(1.1, 0.8, -0.6)]
	var top := [floor_at + Vector3(1.5, 1.18, -1.9), floor_at + Vector3(0.42, 0.45, -0.9)]
	var drawers: Array[Slide] = []
	for item: Holdable in get_tree().get_nodes_in_group(Holdable.GROUP):
		if item is Slide and item.part.name.begins_with("changing chest drawer "):
			drawers.append(item)
	_steps.append({"name": "nursery", "path": wide, "secs": 5.0})
	_steps.append({"name": "drawers", "path": top, "secs": 5.0, "action": func():
		for drawer in drawers:
			drawer.set_offset(drawer.high)})
	_say("BENCH nursery drawers=%d" % drawers.size())
	for prop in app.house.behaviours:
		if prop.get_script() == preload("res://behaviours/squeaky.gd") and prop.carried.looks.name == &"pacifier":
			var lift := NurseryLift.new()
			lift.main = app
			lift.prop = prop
			var path := [floor_at + Vector3(0.95, 1.24, -1.56), floor_at + Vector3(0.24, 0.74, -1.39)]
			_steps.append({"name": "pacifier", "path": path, "secs": 6.0, "hands": lift,
				"start": lift.start, "end": func(): _say(lift.finish())})
			break


# A close view of the trays, then a pickup, a keypad press and a real return
# to the cradle. The normal walkthrough only looks in from the door.
func _plan_upstairs() -> void:
	var hall: Array[Slide] = []
	var bedside: Array[Slide] = []
	for item: Holdable in get_tree().get_nodes_in_group(Holdable.GROUP):
		if item is Slide:
			if item.part.name == &"side table drawer 1":
				hall.append(item)
			elif item.part.name.begins_with("bedside table "):
				bedside.append(item)
	_tray_view("hall drawer", hall, [Vector3(8.92, 3.76, 0.42), Vector3(9.87, 3.26, 0.16)])
	_tray_view("bedside drawers", bedside, [Vector3(1.66, 4.04, 2.49), Vector3(3.7, 3.22, 2.49)])
	for prop in app.house.behaviours:
		if prop.get_script() == preload("res://behaviours/phone.gd") and prop.get_meta("room").name == &"parents-bedroom":
			var lift := ReceiverLift.new()
			lift.main = app
			lift.prop = prop
			lift.item = prop._loose
			_steps.append({"name": "bedside call", "path": [Vector3(3.49, 3.95, 3.47), Vector3(4.04, 3.40, 3.47)],
				"secs": 6.0, "hands": lift, "start": lift.start, "end": func(): _say(lift.finish())})
			return
	_say("BENCH upstairs missing bedside phone")


func _tray_view(label: String, drawers: Array[Slide], path: Array) -> void:
	_steps.append({"name": label, "path": path, "secs": 4.0, "action": func():
		for drawer in drawers:
			drawer.set_offset(drawer.high),
		"end": func():
			var opened := drawers.filter(func(d: Slide): return d.offset() > 0.20).size()
			_say("BENCH upstairs %s open=%d" % [label, opened])
			for drawer in drawers:
				drawer.tidy()})


# The regular tour crosses the door, but never faces the new vanity or leans into the glass.
func _plan_bathrooms() -> void:
	var sink: Node
	var glass: Node
	var toilet: Node
	for prop in app.house.behaviours:
		if prop.name == &"tap (vanity sink)":
			sink = prop
		elif prop.get_script() == preload("res://behaviours/mirror_cabinet.gd") and prop.get_meta("room").name == &"parents-bathroom":
			glass = prop.mirror
		elif prop.get_script() == preload("res://behaviours/toilet.gd") and prop.coriolis_switch:
			toilet = prop
	if not sink or not glass or not toilet:
		_say("BENCH bathrooms missing sink, mirror or switch")
		return
	var origin: Vector3 = glass.glass_mesh.to_global(glass._local_center)
	_steps.append({"name": "vanity doorway", "secs": 4.0, "path": [Vector3(1.45, 4.34, -0.85), origin]})
	_steps.append({"name": "vanity tap", "secs": 5.0,
		"path": [origin + Vector3(-0.85, 0.10, 0), origin + Vector3.DOWN * 0.34],
		"action": sink.run.bind(true), "end": func():
			_say("BENCH bathrooms water=%s mirror=%s" % [sink.water.flow > 0.0, glass.active_reflection])
			sink.run(false)})
	_steps.append({"name": "mirror close", "secs": 4.0, "path": [origin + Vector3.LEFT * 0.16, origin],
		"end": func(): _say("BENCH bathrooms close=%s" % glass.active_reflection)})
	var flick := SwitchFlick.new()
	flick.hand = app.player.right
	flick.lever = toilet.coriolis_switch
	var tip := flick.lever.part.global_position
	_steps.append({"name": "tank switch", "secs": 4.0, "hands": flick, "path": [tip + Vector3(0.4, 0.28, -0.48), tip],
		"start": flick.start, "action": toilet.flush, "end": func():
			flick.restore()
			_say("BENCH bathrooms flips=%d usa=%s" % [flick.flips, not flick.lever.down])
			toilet.tidy()})


# Sweep one fingertip across the tip twice while the bowl swirls. Back off between flicks.
class SwitchFlick extends RefCounted:
	var hand: XRController3D
	var lever: FlipSwitch
	var flips: int
	var saved_pose: StringName
	var saved_transform: Transform3D
	var centre: Vector3
	var down: bool

	func start() -> void:
		saved_pose = hand.pose
		saved_transform = hand.transform
		hand.pose = &"bench_hand"
		centre = lever.part.global_position
		centre.y = lever.part.get_parent_node_3d().global_position.y
		down = lever.down
		flips = 0

	func move(t: float) -> void:
		if lever.down != down:
			down = lever.down
			flips += 1
		var second := t >= 1.95
		var stroke := t - (2.45 if second else 1.45)
		var y := lerpf(0.06, -0.06, smoothstep(-0.15, 0.15, stroke))
		var away := 0.20 * smoothstep(0.18, 0.40, absf(stroke))
		hand.global_basis = Basis(Vector3.UP, PI)
		hand.global_position += centre + Vector3(0, -y if second else y, -away) - Hands.fingertip(hand)

	func restore() -> void:
		hand.pose = saved_pose
		hand.transform = saved_transform


class SingleHandLift extends RefCounted:
	var main: Node
	var prop: Node
	var item: Carried
	var hand: XRController3D
	var saved_pose: StringName
	var saved_transform: Transform3D
	var saved_grip: Callable
	var home: Vector3
	var grip := false

	func start() -> void:
		hand = main.player.right
		saved_pose = hand.pose
		saved_transform = hand.transform
		saved_grip = main.grabber.squeeze
		hand.pose = &"bench_hand"
		grip = false
		main.grabber.squeeze = func(h: XRController3D, _threshold: float) -> bool: return h == hand and grip
		if not item:
			item = prop.carried
		home = item.body.global_transform * item.box.get_center()

	func restore() -> void:
		main.grabber.release(hand)
		main.grabber.squeeze = saved_grip
		hand.pose = saved_pose
		hand.transform = saved_transform
		item.tidy()


class ReceiverLift extends SingleHandLift:
	var picked_up := false
	var key := false
	var answered := false

	func start() -> void:
		super()
		picked_up = false
		key = false
		answered = false

	func move(elapsed: float) -> void:
		grip = elapsed >= 0.8 and elapsed < 5.0
		var height := smoothstep(1.0, 1.8, elapsed) - smoothstep(3.9, 4.75, elapsed)
		hand.global_transform = Transform3D(Basis.IDENTITY, home + Vector3(-0.43, 0.46, 0.07) * height)
		if elapsed > 1.8 and elapsed < 2.3:
			picked_up = picked_up or (item.holder == hand and prop.off_hook and prop.voice.playing)
		if elapsed >= 2.3 and elapsed < 2.4:
			var spot: Vector3 = prop.keys.points["5"]
			PushButton.fake_tips = [[spot, spot]]
			key = key or prop.beep.playing
		else:
			PushButton.fake_tips = []
		if elapsed > 2.9 and elapsed < 3.9:
			answered = answered or (item.holder == hand and prop.voice.playing and prop.voice.stream is AudioStreamOggVorbis)

	func finish() -> String:
		PushButton.fake_tips = []
		var seated: bool = item.body.freeze and not prop.off_hook and not prop.voice.playing
		var line := "BENCH upstairs calls=%d pickup=%s key=%s slot5=%s answered=%s seated=%s" % [
			prop.slots.size(), picked_up, key, prop.slots.has(5), answered, seated]
		restore()
		prop.tidy()
		return line


class LevelLift extends SingleHandLift:
	var low := 0.0
	var high := 0.0

	func start() -> void:
		super()
		low = 0.0
		high = 0.0

	func move(elapsed: float) -> void:
		grip = elapsed >= 0.8
		var at := home + Vector3(0, 0.26, -0.28) * smoothstep(1.0, 1.8, elapsed)
		var tilt := deg_to_rad(22.0) * sin(maxf(0.0, elapsed - 2.0) * PI)
		hand.global_transform = Transform3D(Basis(Vector3.BACK, tilt), at)
		low = minf(low, prop.bubble_offset())
		high = maxf(high, prop.bubble_offset())

	func finish() -> String:
		var line := "held=%s bubble=%.2f..%.2f" % [prop.carried.holder == hand, low, high]
		restore()
		prop.tidy()
		return line


class NurseryLift extends SingleHandLift:
	var before: int

	func start() -> void:
		super()
		before = prop.mouth_sucks

	func move(elapsed: float) -> void:
		grip = elapsed >= 0.8
		var mouth: Vector3 = main.head.global_transform * prop.MOUTH
		var lift := home + Vector3.UP * 0.18
		var at := home.lerp(lift, smoothstep(1.0, 1.4, elapsed))
		hand.global_transform = Transform3D(Basis.IDENTITY, at.lerp(mouth, smoothstep(1.4, 2.4, elapsed)))

	func finish() -> String:
		var line := "BENCH nursery held=%s beats=%d pairs=%s" % [
			prop.carried.holder == hand, prop.mouth_sucks - before, prop.get("pairs_played")]
		restore()
		return line


# Brings the bottle over the cold coals and squeezes it for 4 seconds.
class FluidPour extends SingleHandLift:
	var grill: Node
	var pouring := false
	var saved_trigger: Callable

	func start() -> void:
		prop.carried.tidy()   # the fireball of the step before blew it off its table
		super()
		saved_trigger = main.grabber.trigger
		main.grabber.trigger = func(h: XRController3D) -> bool: return h == hand and pouring

	func move(elapsed: float) -> void:
		grip = elapsed >= 0.4
		pouring = elapsed >= 1.8 and elapsed < 5.8
		if item.holder != hand:
			hand.global_transform = Transform3D(Basis.IDENTITY, home)
			return
		var coals: Vector3 = grill.coals_world()
		var along := smoothstep(0.6, 1.6, elapsed)
		var nozzle := home.lerp(coals + Vector3(0.12, 0.45, 0.0), along) + Vector3.UP * 0.3 * sin(along * PI)
		var turn := Basis(Quaternion(item._grip.basis.y.normalized(), (coals - nozzle).normalized()))   # the nozzle is the bottle's +y
		hand.global_transform = Transform3D(turn, nozzle - turn * (item._grip * prop._spout_local))

	func finish() -> String:
		var line := "BENCH fluid held=%s poured_ml=%.0f in_bed_ml=%.0f" % [
			item.holder == hand, (prop.CAPACITY - prop.fluid_left) * 1000.0, grill.fluid_litres * 1000.0]
		restore()
		main.grabber.trigger = saved_trigger
		prop.tidy()
		grill.tidy()
		FluidTrail.for_house(main.house, main).tidy()
		return line


# Use the real glass, collision hands and Grabber. Drive only the poses and
# grip input. The real trackers stay connected for touch and water haptics.
class SinkHands extends RefCounted:
	var left: XRController3D
	var right: XRController3D
	var grabber: HandGrabber
	var saved_grip: Callable
	var saved := {}
	var tap: Node
	var spout: Hinge
	var cold: Knob
	var cup: Carried
	var glass: Vessel
	var wet := 0
	var turned := false
	var placed := false
	var time := -0.5

	func setup(main: Node, fixture: Node) -> bool:
		left = main.player.left
		right = main.player.right
		grabber = main.grabber
		tap = fixture
		for knob: Knob in tap.handles:
			if knob.part.name == &"moving tap cold":
				cold = knob
		for hinge: Hinge in tap.water.get_parent().find_children("*", "Hinge", false, false):
			if hinge.part.name == &"moving spout":
				spout = hinge
		for item: Holdable in main.get_tree().get_nodes_in_group(Holdable.GROUP):
			if item is Carried and item.looks and item.looks.name == &"cup":
				cup = item
				for vessel: Vessel in cup.looks.find_children("*", "Vessel", false, false):
					glass = vessel
				break
		return cold != null and spout != null and glass != null

	func start() -> void:
		for hand: XRController3D in [left, right]:
			saved[hand] = [hand.pose, hand.transform]
			hand.pose = &"bench_hand"
		saved_grip = grabber.squeeze
		grabber.squeeze = _grip
		wet = 0
		turned = false
		placed = false
		time = -0.5
		spout.set_angle(deg_to_rad(43.0))
		tap.run(false)
		cold.turn_to(cold.high)
		tap._set_flow()

	func _grip(hand: XRController3D, _threshold: float) -> bool:
		return time >= 0.0 if hand == left else time >= 4.6 and time < 5.55

	func move(elapsed: float) -> void:
		# Let the spout settle over the right basin before placing the glass.
		time = elapsed - 0.5
		var nozzle: Vector3 = tap.water.global_position
		var under := nozzle - Vector3.UP * 0.14
		if not placed and time > -0.18:
			placed = true
			cup.seat = null
			cup.body.global_transform = Transform3D(Basis(Vector3.RIGHT, PI), under)
		var aside := Vector3(-0.39, 0.04, 0.12) * smoothstep(1.6, 2.25, time)
		left.global_transform = Transform3D(Basis.IDENTITY, under + aside + Vector3.UP * 0.005 * sin(time * 6.0))
		var sweep := nozzle + Vector3(sin(time * 5.0) * 0.07, -0.105, 0.02) - Hands.PALM
		var reach := sweep.lerp(cold.part.global_position, smoothstep(3.9, 4.6, time))
		var away := under + Vector3(0.15, 0.02, 0.18)
		var twist := smoothstep(4.75, 5.45, time) - smoothstep(5.9, 6.45, time)
		var turn := Basis((cold.part.global_basis * cold.axis).normalized(), -cold.high * 1.1 * twist)
		right.global_transform = Transform3D(turn, reach.lerp(away, smoothstep(5.6, 6.2, time)))
		if tap.water.deflectors.has(right):
			wet += 1
		turned = turned or cold.holder == right

	func finish() -> String:
		var result := "BENCH stream palm_frames=%d held=%s filled=%s turned=%s shut=%s" % [
			wet, cup.holder == left, glass.water > glass.holds * 0.9, turned, tap.water.flow <= 0.001]
		grabber.squeeze = saved_grip
		for hand: XRController3D in [left, right]:
			grabber.release(hand)
			hand.transform = saved[hand][1]
			hand.pose = saved[hand][0]
		glass.tidy()
		cup.tidy()
		spout.tidy()
		return result


func _channel(tv: Node, first: int) -> void:
	if not tv.on:
		tv._power()
	tv.season = first
	tv.episode = 0
	tv._tune()


func _change_sky() -> void:
	app._env.background_color = app.house.set_time_of_day("twilight", true)
	await get_tree().create_timer(0.5).timeout
	app._env.background_color = app.house.set_time_of_day("day", true)


func _plan_walkthrough() -> void:
	var porch := [Vector3(5.55, 1.32, 11.8), Vector3(5.8, 2.45, 3.0)]
	var tree := [Vector3(8.35, 3.68, -15.35), Vector3(7.65, 2.35, -4.2)]
	var patio := [Vector3(7.25, 1.45, -10.0), Vector3(7.3, 2.25, -3.4)]
	var kitchen := [Vector3(7.45, 1.55, -2.0), Vector3(6.25, 1.45, -4.6)]
	var tv := [Vector3(2.55, 1.15, -1.55), Vector3(0.5, 0.85, -2.55)]
	for step in [["lawn", porch], ["lawn menu", porch], ["entry", [Vector3(5.6, 1.6, 4.8), Vector3(5.4, 1.6, 0.0)]],
			["tv", tv], ["kitchen", kitchen], ["treehouse", tree], ["treehouse menu", tree],
			["patio", patio], ["patio menu", patio], ["landing", [Vector3(5.3, 4.32, 1.0), Vector3(9.5, 4.0, -0.2)]]]:
		_steps.append({"name": step[0], "path": step[1], "secs": 4.0, "menu": String(step[0]).ends_with("menu")})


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
	_weather("rain", "rumpus", [Vector3(13.94, 1.15, -5.45), Vector3(14.1, 1.45, -7.0)])
	_weather("rain", "treehouse", [Vector3(8.35, 3.6, -15.4), Vector3(8.4, 3.6, -12.0)])
	_weather("storm", "yard", [Vector3(6.1, 1.34, -9.3), Vector3(5.3, 1.4, -4.4)])
	# The front walk clear in summer, then the same walk in autumn with leaves blown about: the pair compare
	# (`weather:clear_walk`, `weather:autumn_leaves`). Part of this pass, so it runs once and never in the tour.
	if app.house.layout.has("leaf_yards"):
		var walk := [LEAF_PATCH + Vector3(.94, 1.58, .68), LEAF_PATCH + Vector3(-.91, 1.13, -1.42)]
		_weather("clear", "walk", walk)
		_weather_steps.append({"name": "autumn leaves", "secs": 5.0, "path": walk,
				"start": func(): app.weather.configure("clear", "autumn"),
				"end": func(): app.weather.leaves.tidy(),
				"leaves": true})
	_weather("snow", "lawn", lawn)
	# Move across the distance thresholds, then face the patio from the treehouse.
	# The first frame of a walk also includes the move from the previous scene.
	_weather_steps.append({"name": "rain approach", "secs": 7.0, "walk": true,
		"path": [Vector3(5.64, 1.32, 15.0), Vector3(5.64, 1.32, 6.4)],
		"start": func(): app.weather.configure("rain", "summer")})
	_weather("rain", "treehouse facing house", [Vector3(8.35, 3.68, -15.35), Vector3(7.65, 2.35, -4.2)])
	for prop in app.house.behaviours:
		if prop.get_script() == preload("res://behaviours/barbecue.gd"):
			_weather_steps.append({"name": "patio flare", "secs": 6.0,
				"path": [prop.coals_world() + Vector3(0, 0.82, -2.1), prop.coals_world() + Vector3.UP * 0.48],
				"start": func(): app.weather.configure("clear", "summer"),
				"end": func(): prop.tidy(),
				"flare": prop})
			break
	# Keep the original weather views in the same order. Measure the new
	# work separately so the old lawn and blower runs still compare.
	if app.house.layout.get("leaf_yards", {}).has("front-porch"):
		_weather_steps.append({"name": "leaf fire", "secs": 6.0,
			"path": [LEAF_PATCH + Vector3(.69, .93, 1.15), LEAF_PATCH + Vector3.UP * .35],
			"start": _rake_pile, "action": _light_pile, "end": app.weather.leaves.tidy})
		var drive: Node = app.weather.fall.drive
		if not drive.slabs.is_empty():
			_weather_steps.append({"name": "blizzard drive", "secs": 5.0, "scrape": true,
				"path": [Vector3(14.8, 1.1, 10.3), Vector3(14.8, drive.floor_at(6.4) + .08, 6.4)],
				"start": func(): app.weather.configure("blizzard", "winter")})
		_weather_steps.append({"name": "flurries glass", "secs": 5.0,
			"path": [Vector3(6.46, 1.38, -3.9), Vector3(6.4, 1.44, -6.9)],
			"start": func(): app.weather.configure("flurries", "winter")})
		# Approach the living-room window across the former puddle cutoff.
		_weather_steps.append({"name": "rain street", "secs": 5.0, "walk": true,
			"path": [Vector3(2.08, 1.65, 3.6), Vector3(2.08, 1.48, 4.95)],
			"start": func(): app.weather.configure("rain", "summer")})
		_weather_steps.append({"name": "snow through arch", "secs": 5.0, "walk": true,
			"path": [Vector3(2.08, 1.67, -3.1), Vector3(2.08, 1.5, -.8)],
			"start": func(): app.weather.configure("snow", "winter")})
		_weather_steps.append({"name": "snow on glass", "secs": 6.0, "snowballs": true,
			"path": [Vector3(3.1, 1.43, 8.08), Vector3(2.4, 1.3, 5.9)],
			"start": func(): app.weather.configure("snowed_in", "winter"),
			"end": func(): _say("BENCH snow marks=%d" % app.weather.snow_play.marks.count)})


const LEAF_PATCH := Vector3(.39, -.34, 9.06)  # 92 cm east and 1.42 m south of the west tree


func _rake_pile() -> void:
	app.weather.configure("clear", "autumn")
	for i in 4:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, i * PI / 2)
		for j in 6:
			var p := LEAF_PATCH - dir * (1.12 - j * .128)
			app.weather.leaves.sweep(p, p + dir * .128, .36)


func _light_pile() -> void:
	var field: Node = app.weather.leaves
	var leaf = field.nearest(LEAF_PATCH, .4)
	if leaf:
		field.soak(leaf.point, .025)
		field.fires.ignite(leaf.point)
	_say("BENCH leaf fire lit=%s count=%d" % [field.fires.is_processing(), field.amount])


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
		if word == "dry":
			_dry_rooms = true
		elif word == "walkthrough":
			_walkthrough = true
		elif word == "fridge":
			_fridge = true
		elif word == "workbench":
			_workbench = true
		elif word == "nursery":
			_nursery = true
		elif word == "bathrooms":
			_bathrooms = true
		elif word == "upstairs":
			_upstairs = true
		elif word == "interactions":
			_interactions = true
			_walkthrough = true
		elif word == "crossings":
			_crossings = true
		elif word == "sweep":
			names.append_array(LEVELS.keys())
		elif word == "weather":
			_with_weather = true
		elif LEVELS.has(word):
			names.append(word)
		elif word != "":
			_say("BENCH unknown level %s (known: sweep weather walkthrough interactions fridge nursery upstairs bathrooms workbench crossings %s)" % [word, " ".join(LEVELS.keys())])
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
	# Keep weather and doors consistent between runs regardless of saved preferences.
	if _walkthrough:
		app._env.background_color = app.house.set_time_of_day("night")
		app._set_lights(false)
		app.weather.configure("storm" if _interactions else "rain", "summer")
	else:
		app.weather.configure("clear", "summer")
	if "doorways" in app:
		app.doorways.set_all(not _walkthrough, true)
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
	if _walkthrough:
		app._env.background_color = app.house.set_time_of_day(app.settings.value("time"))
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
	# Godot can smooth or limit the simulation delta. Measure elapsed time between
	# submissions instead so a long render cannot disappear from a tour.
	var now := Time.get_ticks_usec()
	if _last_frame_us:
		dt = (now - _last_frame_us) * 0.000001
	_last_frame_us = now
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0:
			_then.call()
		return
	_t += dt
	var s := _s
	_place(s)
	if s.has("hands"):
		s.hands.move(_t)
	if s.has("action") and _t >= 1.0 and _t - dt < 1.0:
		s.action.call()
	if s.has("flare") and _t >= 1.0 and _t - dt < 1.0:
		s.flare.add_lighter_fluid(0.18)
		s.flare.ignite()
		_say("BENCH patio flare count=%d" % s.flare.fireball_count)
	if s.has("flare") and _t >= 1.2 and _t - dt < 1.2:
		var sound: AudioStreamPlayer3D = s.flare._surge
		_say("BENCH flare visible=%s playing=%s" % [s.flare._fireball_pool.is_visible_in_tree(),
			is_instance_valid(sound) and sound.playing])
	if s.get("menu", false):
		# Use the same hover path as the hand laser, including button transitions.
		var motion := InputEventMouseMotion.new()
		motion.position = Vector2(720.0 + 605.0 * sin(_t * 2.5), 410)
		motion.global_position = motion.position
		app.panel.get_viewport().push_input(motion, true)
	if s.get("leaves", false):
		# A repeatable stream stands in for the handheld blower, sweeping the same patch so leaves lift, fly
		# and settle all through the step. It keeps the most leaves the field allows in the air (40); wind and
		# feet alone have never put more than about 8 up at once.
		var direction := Vector3(sin(_t * 4.2) * .65, -.18, -1)
		app.weather.leaves.blow(LEAF_PATCH + Vector3(0, .2, .72), direction, 3.2, .94, dt)
	if s.get("scrape", false):
		var drive: Node = app.weather.fall.drive
		var z := 5.7 + _t * .78
		drive.clear_at(Vector3(14.8, drive.floor_at(z) + .035, z), .29)
	if s.get("snowballs", false) and int(_t * 4) > int((_t - dt) * 4):
		var play: Node = app.weather.snow_play
		play.launch(Vector3(2.4 + .3 * sin(_t * 5), 1.16 + .23 * cos(_t * 7), 8),
				Vector3(0, 1.92, -7.2), .052, play.BALL)
	var settled: bool = s.get("walk", false) or _t > 0.5
	if not settled:
		s["arrive"] = maxf(s["arrive"], dt)
		if dt > 1.5 / _hz:
			s["arrive_drops"] += 1
	else:
		s["frames"] += 1
		s["time"] += dt
		s["worst"] = maxf(s["worst"], dt)
		if dt > 1.5 / _hz:
			s["drops"] += 1
			if _t < 0.5:
				s["early"] += 1
		s["cpu"] = maxf(s["cpu"], Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		s["phys"] = maxf(s["phys"], Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		s["draws"] = maxi(s["draws"], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		s["prims"] = maxi(s["prims"], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		if s["frames"] % 12 == 0:
			s["gpu"] = maxf(s["gpu"], app.perf_hud.gpu_time_ms())
	if _t >= s["secs"]:
		_report(s)
		if s.has("tv"):
			_report_tv(s.tv)
		if s.get("menu", false):
			app.panel.pointer_left()
			app.menu.visible = false
			app.menu.enabled = false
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
		if _walkthrough:
			app._env.background_color = app.house.set_time_of_day(app.settings.value("time"))
			app._set_lights(app.settings.value("lights") == "on")
		app.weather.configure(app.settings.value("weather"), app.settings.season())   # the saved weather, as main.gd sets it
		_say("BENCH done")
		set_process(false)
		if "--bench" in OS.get_cmdline_user_args():
			get_tree().quit()   # a desktop run ends here; on the headset the app stays open
		return
	_t = 0.0
	_s = _steps[_i].merged({"frames": 0, "time": 0.0, "worst": 0.0, "arrive": 0.0, "arrive_drops": 0, "early": 0, "drops": 0, "cpu": 0.0, "phys": 0.0, "gpu": 0.0, "draws": 0, "prims": 0})
	if _s.get("menu", false):
		_place(_s)
		app.menu.visible = true
		app.menu.enabled = true
		app.panel.show_tab("Comfort" if _s.name == "patio menu" else "House")
		app._place_menu(app.player.head.global_transform)
	if _s.has("start"):
		_s["start"].call()


func _report(s: Dictionary) -> void:
	_all["frames"] += s["frames"]
	_all["time"] += s["time"]
	_all["drops"] += s["drops"]
	_all["worst"] = maxf(_all["worst"], s["worst"])
	_all["gpu"] = maxf(_all["gpu"], s["gpu"])
	_all["draws"] = maxi(_all["draws"], s["draws"])
	_say("BENCH %s fps=%.1f avg_ms=%.2f worst_ms=%.1f arrive_ms=%.1f drops=%d cpu_ms=%.1f phys_ms=%.1f gpu_ms=%.1f draws=%d prims=%d early=%d arrive_drops=%d" % [
		((_level + ":") if _level != "" else "") + s["name"].replace(" ", "_"), s["frames"] / maxf(s["time"], 0.001), 1000.0 * s["time"] / maxi(s["frames"], 1), s["worst"] * 1000.0,
		s["arrive"] * 1000.0, s["drops"], s["cpu"], s["phys"], s["gpu"], s["draws"], s["prims"], s["early"], s["arrive_drops"]])


# Puts the head on the step's path: the eye moves along it over the step, looking along it (a walk) or at
# its last point (a view). Cancel the entire tracked pose, including desk tilt and roll.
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
	var direction := look - eye
	if direction.length_squared() > 0.0001 and direction.cross(Vector3.UP).length_squared() > 0.0001:
		origin.global_transform = Transform3D(Basis.looking_at(direction, Vector3.UP), eye) * head.transform.affine_inverse()
	else:
		origin.global_position += eye - head.global_position


func _report_tv(only: Node = null) -> void:
	# Prove playback without putting the owner's filenames in a shareable log.
	for prop in app.house.behaviours:
		if (not only or only == prop) and prop.get_script() == preload("res://behaviours/tv.gd"):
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
		"aa": get_viewport().msaa_3d,
		"dynamic": xr.foveation_dynamic if xr else false,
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
		get_viewport().msaa_3d = want.aa
		xr.foveation_dynamic = want.dynamic
		xr.foveation_level = want.foveation
		if not is_equal_approx(xr.render_target_size_multiplier, want.scale):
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
	return "BENCH level %s rt=%dx%d scale=%.2f hz=%.0f physics=%d foveation=%d dynamic=%s supersampling=%d windows=%s props=%.1f msaa=%d%s" % [
		_level if _level != "" else "default", size.x, size.y, xr.render_target_size_multiplier if xr else float(want.scale), _hz, Engine.physics_ticks_per_second,
		xr.foveation_level if xr else int(want.foveation), str(xr.foveation_dynamic) if xr else "-", want.supersampling,
		want.windows, want.props, 1 << get_viewport().msaa_3d, "" if xr else " (no headset: as asked)"]


func _xr() -> OpenXRInterface:
	var xr := XRServer.find_interface("OpenXR") as OpenXRInterface
	return xr if xr and xr.is_initialized() else null


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func _box(b: Array) -> AABB:
	return AABB(_v(b[0]), _v(b[1]) - _v(b[0]))
