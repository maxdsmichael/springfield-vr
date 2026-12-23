# Behaviour "tv": a television that plays your own episodes.
#
# The prop needs these split parts (see rooms/tv-room/spec.json):
#   "tv screen"               the picture tube; the picture is drawn on it
#   "moving tv knob top"      season selector
#   "moving tv knob bottom"   episode selector
#   "moving tv button left"   ON, a push button that stays in while the set is on
#   "moving tv button right"  OFF
#   "moving tv knob volume"   optional: a knob with "turns", for the volume. Clockwise is louder
# The set may face any of the four walls ("rot" 0, 90, 180 or 270 in the spec) and be any size: which way
# is worked out from where the screen is on it, and how big from its width (the game's set is 0.9 m wide
# in the TV room, where its readouts were measured). Its knobs turn about the way it faces.
#
# How it feels: buttons are pushed with a fingertip; a hand coming near them points its index finger by
# itself. The knobs are shared Knobs (lib/interact/knob.gd), switched on in the spec: twist one and it
# clicks to the next position. Clockwise goes forward. Turning on plays a random episode, and another
# starts when one ends.
#
# Around the set:
#   - sound comes from its one small speaker, in mono (lib/speaker_feed.gd); the menu picks how it sounds
#   - the box on top shows the season and the episode (lib/readout.gd); the menu can switch that off
#   - its power cord goes to the nearest wall outlet. Pull the plug and the set is dead; push it back
#     into the outlet and it works again. The cord is only so long.
#   - the two antennas ("moving tv antenna south" / "north", hinges in the spec) swing. Out of their
#     middle position the picture tears and fills with snow, and stays so until you put them back.
#   - switching off, the picture collapses to a line and then a dot, as old tubes do.
#   - a loose part called "tv remote" in the same room (rooms/tv-room/spec.json lays it on the couch's arm)
#     is its remote control (lib/remote_control.gd): power, channel up and down, volume up and down, from
#     anywhere in the room, no aiming. The remote does just what the set's own buttons and knobs do, and
#     its volume buttons turn the volume knob, so you see it move.
#
# Episodes are Ogg Theora files named like S03E02.ogv in your episodes folder (lib/media.gd), put there
# by tools/media.py. A file named "autostart" in that folder switches the set on at launch, for testing
# without wearing the headset.
#
# An episode starts where the "Episodes start" setting says: with its opening, at its couch gag, or after
# the opening. tools/media.py finds each one's opening by its sound and leaves starts.json beside them.
# An episode with a scene before its opening plays that scene, then jumps over the opening.
#
# The set lights the room (House.set_glow), which shows most with the lights off. With a glow track beside
# the episode (S03E02.glow, tools/media.py: the picture's average colour, GLOW_RATE times a second) the
# light follows the picture, as a tube's does at night: it jumps at a cut, goes blue-white on a bright shot
# and dims on a dark one. Without one it is a steady blue-white. While the set is on, its room is "live"
# (lib/room_view.gd): seen from the yards through a window in front of the screen, the room is drawn as it is,
# picture and light, however far away, not as the window glass's painted room.
extends Node3D

const SKIP_INTRO := 90.0                # seconds: past the opening, for an episode starts.json doesn't know
const COLD_OPEN := 5.0                  # seconds: an opening this far in has a scene before it, not a lead-in
const STATIC_SECONDS := 0.35            # the moment of snow between channels
const STATIC_FADE := 0.12               # seconds: it fades out over its end, rather than stopping dead
const STATIC_VOLUME := -14.0            # dB
const EPISODE := "(?i)S(\\d+)E(\\d+)(.*)\\.ogv$"
const DEFAULT_EPISODES := "res://episodes"   # shown when you have no episodes of your own (public domain, see its CREDITS.md)
const OFF_SECONDS := 0.7                # the picture collapsing
const DETUNED := deg_to_rad(25.0)       # an antenna this far out of place: nothing but snow
const CORD := 1.4                       # metres of power cord
const CORD_BITS := 10
const PLUG := Vector3(0.03, 0.028, 0.028)   # deep, high, wide
const PLUG_IN := 0.05                   # the plug this near the outlet goes in
const PLUG_CLEAR := 0.12                # pulled out, it must come this far away before it can go in again
const SOUNDS := {"small": [250.0, 5000.0], "old": [500.0, 2600.0]}   # the speaker passes these frequencies, Hz
const REMOTE_RANGE := 6.0               # metres: the remote works this near the set (anywhere in the TV room)
const VOLUME_STEP := deg_to_rad(27.0)   # one press of a volume button turns the knob this far: ten presses right round
const OSD_SECONDS := 2.4                # seconds the retro green volume bar lingers after a change
const GLOW := Color(0.14, 0.20, 0.32)   # the set's light on the room with no glow track: a steady blue-white
const GLOW_RATE := 12                   # glow track samples a second: must match GLOW_RATE in tools/media.py
const GLOW_MID := 0.44                  # a middling frame's average, in each colour (measured on an episode): it lights the room GLOW...
const GLOW_CONTRAST := 1.7              # ...and a brighter or darker one this much more or less, as a tube's light swings
const GLOW_RISE := 0.85                 # each sample the light goes this share of the way to a brighter picture: a jump at a cut...
const GLOW_FALL := 0.45                 # ...and this share to a darker one: it eases down
const GLOW_STEP := 0.012                # the room is painted again only when its light changed this much (r + g + b, in the dark)
# The remote's buttons, on its top: name, colour (docs/style.md), where (along it from its middle toward
# its back, across it), the mark on it. Its front end, which points at the set as it lies, is -x; held,
# channel is on your left and volume on your right. Then the words printed between them.
const REMOTE_BUTTONS := [
	["power", Color("#E0402B"), Vector2(-0.062, 0.0), "power"],
	["channel up", Color("#F2D45C"), Vector2(-0.026, 0.0135), "up"],
	["volume up", Color("#80C4C9"), Vector2(-0.026, -0.0135), "plus"],
	["channel down", Color("#F2D45C"), Vector2(0.018, 0.0135), "down"],
	["volume down", Color("#80C4C9"), Vector2(0.018, -0.0135), "minus"]]
const REMOTE_WORDS := [["POWER", Vector2(-0.046, 0.0)], ["CH", Vector2(-0.004, 0.0135)], ["VOL", Vector2(-0.004, -0.0135)]]
# The four rubber keys mirror the stick. The long bare tail sits in the palm.
const THUMB_BUTTONS := [
	["power", Color("#E0402B"), Vector2(-.073, 0), "power"],
	["channel up", Color("#F2D45C"), Vector2(-.040, 0), "up"],
	["channel down", Color("#F2D45C"), Vector2(.004, 0), "down"],
	["volume down", Color("#80C4C9"), Vector2(-.018, .015), "minus"],
	["volume up", Color("#80C4C9"), Vector2(-.018, -.015), "plus"]]
const THUMB_WORDS := [["POWER", Vector2(-.057, 0)], ["CH", Vector2(-.022, 0)], ["VOL", Vector2(-.014, 0)]]

var app: Node
var tv: Node3D
var seasons := {}            # season number -> sorted file paths
var using_defaults := false  # true when playing built-in res://episodes placeholders
var starts := {}             # "S03E02" -> {intro, couch, show} seconds, or null: no opening found (starts.json)
var _jump_at := -1.0         # where the opening comes, after a scene before it: it is skipped from there...
var _jump_to := 0.0          # ...to here
var season := 0
var episode := 0
var on := false
var video: VideoStreamPlayer
var _cue: Cue
var _discard_cue := false
var screen: MeshInstance3D
var picture: ShaderMaterial
var click: AudioStreamPlayer3D
var chunk: AudioStreamPlayer3D
var hiss: AudioStreamPlayer3D
var on_button: PushButton    # goes in and stays in while the set is on
var off_button: PushButton   # switches off, and pops ON back out
var static_left := 0.0
var off_left := 0.0          # seconds of the switching-off collapse still to go
var _osd_left := 0.0
var feed: SpeakerFeed
var sound := ""              # the menu's choice the speaker is set up for
var lines: Array[Readout] = []   # season, episode
var antennas: Array[Hinge] = []
var detune := 0.0            # 0 tuned in, 1 lost
var plug: Carried            # null when the room has no outlet
var plugged := true
var socket: Vector3          # where the plug sits when it is in
var cord_from: Vector3       # where the cord leaves the set
var _power_cord: PowerCord
var cord := []               # compatibility wrapper holding the single cord MeshInstance3D
var _speaker_at: Vector3
var _set_body: Carried
var volume_knob: Knob        # null for a set without one
var remote: RemoteControl    # null when the room has no "tv remote"
var _is_portable := false    # true for compact tabletop portable CRT sets (< 0.38 m tall)
var front := Vector3.RIGHT   # the way the screen faces, in the world: along x or z
var _front_local := Vector3.RIGHT
var set_scale := 1.0         # its size, as a share of the TV room's set
var _uniforms := {}          # what the picture's per-frame uniforms were last set to: a frame that changes nothing writes nothing
var _placed_from := Transform3D()   # where the set was when its speaker's sounds were last put in it
var _menu_seen := [-1, -1]   # the menu's readouts and tv_sound choices, as last looked at
var _track := PackedByteArray()   # the episode's glow track: RGB bytes, GLOW_RATE a second. Empty: the steady GLOW
var _glow := Color.BLACK     # the set's light on the room, as last worked out...
var _glow_told := Color.BLACK   # ...and as House was last told it
var _glow_wait := 0.0        # seconds to the next glow track sample
var _room_name := ""         # the room it stands in, as RoomView names it...
var _room_key := ""          # ...and its group there, drawn while "room <name>" is in RoomView.drawn


func setup(prop: Node3D, main: Node) -> void:
	app = main
	tv = prop
	if has_meta("room"):
		_room_name = String((get_meta("room") as Node3D).name)
		_room_key = "room " + _room_name
	_set_body = prop.get_meta("carried") as Carried if prop.has_meta("carried") else null
	if _set_body and (tv is MeshInstance3D and (tv as MeshInstance3D).mesh != null and (tv as MeshInstance3D).mesh.get_aabb().size.y >= 0.45):
		_set_body.needs_two_hands = true
	if tv is MeshInstance3D and (tv as MeshInstance3D).mesh != null:
		_is_portable = (tv as MeshInstance3D).mesh.get_aabb().size.y < 0.38
	screen = _part("tv screen")
	var tube := screen.global_transform * (screen as MeshInstance3D).mesh.get_aabb()
	var cabinet := tv.global_transform * (tv as MeshInstance3D).mesh.get_aabb()
	var thin := 0 if tube.size.x < tube.size.z else 2   # the screen is a thin sheet on the front of the cabinet
	front = Vector3.ZERO
	front[thin] = signf(tube.get_center()[thin] - cabinet.get_center()[thin])
	_front_local = (tv.global_basis.inverse() * front).normalized()
	set_scale = cabinet.size[2 - thin] / 0.9
	for which: Array in [["season", "moving tv knob top"], ["episode", "moving tv knob bottom"]]:
		var knob: Knob = _part(which[1]).find_children("*", "Knob", false, false)[0]
		knob.priority = 1
		knob.turned.connect(_knob_turned.bind(which[0]))
	on_button = PushButton.on(_part("moving tv button left"))
	off_button = PushButton.on(_part("moving tv button right"))
	var volume := tv.find_child("moving tv knob volume", true, false)
	if volume:
		volume_knob = volume.find_children("*", "Knob", false, false)[0]
		volume_knob.priority = 1
		volume_knob.turned.connect(func(_way: int):
			_volume()
			_show_volume_osd())
	on_button.pressed.connect(func(_hand):   # ON while off, or OFF while on; other presses do nothing
		if not on:
			_power())
	off_button.pressed.connect(func(_hand):
		if on:
			_power())
	_scan(Media.folder("episodes"))
	if seasons.is_empty():
		_scan(DEFAULT_EPISODES)
		using_defaults = not seasons.is_empty()
	var listed := Media.folder("episodes") + "/starts.json"
	if not using_defaults and FileAccess.file_exists(listed):
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(listed))
		if read is Dictionary:
			starts = read
	for part_name in ["moving tv antenna south", "moving tv antenna north"]:
		var part := tv.find_child(part_name, true, false)
		if part:
			var antenna: Hinge = part.find_children("*", "Hinge", false, false)[0]
			antenna.priority = 1
			antenna.as_wire()   # felt only where its wire is: its box was an invisible wall round it
			antennas.append(antenna)
			if _set_body:
				antenna.mount_on(_set_body.body)
	# The speaker grille is under the knobs.
	_speaker_at = tv.to_local(_part("moving tv knob bottom").global_position) + Vector3(0, -0.06 if _is_portable else -0.17 * set_scale, 0)
	feed = SpeakerFeed.new("TV", [tv.to_global(_speaker_at)], 1.5)
	add_child(feed)
	_attach(VideoStreamPlayer.new())
	_readouts()
	click = _sound("res://sounds/knob_click.wav")
	chunk = _sound("res://sounds/knob_chunk.wav")
	hiss = _sound("res://sounds/tv_static.wav")
	hiss.volume_db = STATIC_VOLUME
	_cord()
	picture = ShaderMaterial.new()
	picture.shader = load("res://shaders/tv_screen.gdshader")
	screen.material_override = picture
	_rim()
	_remote()
	_volume()
	if FileAccess.file_exists(Media.folder("episodes") + "/autostart"):
		_power()


func supply_changed(powered: bool) -> void:
	if not powered and on:
		on = false
		_switch_off()


# The middle of the picture: a couch faces it (behaviours/couch.gd).
func screen_middle() -> Vector3:
	return screen.global_transform * (screen as MeshInstance3D).mesh.get_aabb().get_center()


# The plane of the picture, facing the way it does, wherever the set stands now: RoomView draws the room from
# outside only where this can be seen (set_live).
func _screen_plane() -> Plane:
	return Plane((tv.global_basis * _front_local).normalized(), screen_middle())


func _part(part_name: String) -> Node3D:
	var n := tv.find_child(part_name, true, false) as Node3D
	assert(n != null, "tv: the prop has no part called \"%s\"" % part_name)
	return n


func _scan(folder: String) -> void:
	var files: Array = []
	if folder.begins_with("res://"):
		# In an exported APK, built-in episodes are packed resources listed via ResourceLoader.
		files = Array(ResourceLoader.list_directory(folder)) if ResourceLoader.exists(folder) or DirAccess.dir_exists_absolute(folder) else []
		if files.is_empty() and DirAccess.dir_exists_absolute(folder):
			files = Array(DirAccess.get_files_at(folder))
	else:
		if not DirAccess.dir_exists_absolute(folder):
			Media.detail("TV no episodes folder at " + folder)
			return
		files = Array(DirAccess.get_files_at(folder))
	var pattern := RegEx.create_from_string(EPISODE)
	for f: String in files:
		var m := pattern.search(f)
		if m:
			var s := int(m.get_string(1))
			if not seasons.has(s):
				seasons[s] = []
			seasons[s].append(folder + "/" + f)
	for s in seasons:
		seasons[s].sort()
	var count: int = seasons.values().reduce(func(n, list): return n + list.size(), 0)
	Media.detail("TV found %d episodes in %d seasons in %s" % [count, seasons.size(), folder])


# The game's picture tube is a 16-sided patch, and its outline flickers where it meets the cabinet. A
# smooth raised rim covers that join, like the mask around a real tube: a dark band with an ink line
# along its inner edge. Sizes are shares of the tube's own width and height.
func _rim() -> void:
	var tube := (screen as MeshInstance3D).mesh.get_aabb()   # the tube bulges the way the set faces; its edge is its back
	var mid := tube.get_center()
	var thin := 0 if absf(_front_local.x) > absf(_front_local.z) else 2
	var across := 2 - thin
	var half := Vector2(tube.size[across], tube.size.y) / 2.0
	var back := tube.position[thin] if _front_local[thin] > 0.0 else tube.end[thin]
	# inner edge (across, up), outer edge (across, up), how far in front of the tube's edge, colour
	var outer_mask_col := Color(0.19, 0.22, 0.25) if _is_portable else Color(0.3, 0.17, 0.36)
	if Settings.pc_detail:
		if set_scale > 0.9:   # the PC's models of the small sets have a mask of their own
			load("res://lib/pc_shapes/recorder.gd").mask(screen, _front_local)
		return
	for band in [[Vector2(0.954, 0.935), Vector2(1.07, 1.10), 0.013, outer_mask_col],
			[Vector2(0.936, 0.91), Vector2(0.96, 0.943), 0.014, Color(0.10, 0.063, 0.063)]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in 97:
			var t := TAU * i / 96.0
			var round_box := Vector2(signf(cos(t)) * pow(absf(cos(t)), 0.4), signf(sin(t)) * pow(absf(sin(t)), 0.4))
			for edge: Vector2 in [band[0], band[1]]:
				var p := round_box * half * edge
				var at := Vector3(0, mid.y + p.y, 0)
				at[thin] = back + signf(_front_local[thin]) * band[2] * set_scale
				at[across] = mid[across] + p.x
				st.add_vertex(at)
		var ring := MeshInstance3D.new()
		ring.mesh = st.commit()
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		paint.albedo_color = band[3]
		ring.material_override = paint
		screen.add_child(ring)


func _sound(path: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path)
	add_child(p)
	p.global_position = screen.global_position
	return p


# ---------- channels ----------

func _power() -> void:
	click.play()
	if not on and (not plugged or not app.house.appliances_on):   # the button clicks, and that is all
		return
	on = not on
	if not on:
		_switch_off()
		return
	_glow = GLOW
	_glow_told = GLOW
	_glow_wait = 0.0
	app.house.set_glow(get_meta("room", null), "tv", GLOW)
	app.house.view.set_live(_room_name, true, _screen_plane())
	off_left = 0.0
	if video.is_playing():
		video.stop()
	video.paused = false
	picture.set_shader_parameter("collapse", 0.0)
	if not seasons.is_empty():
		_random_episode()
		return
	picture.set_shader_parameter("mode", 3)   # on with nothing to play: snow
	print("TV on, but no episodes on this device")


# The picture stands still and collapses; _process finishes the job.
func _switch_off() -> void:
	app.house.set_glow(get_meta("room", null), "tv", Color.BLACK)
	app.house.view.set_live(_room_name, false)
	cancel_tune()
	video.paused = true
	off_left = OFF_SECONDS
	_osd_left = 0.0
	if picture != null:
		_uniform("osd_alpha", 0.0)
	_say("", "")
	print("TV off")


func _random_episode() -> void:
	var keys := seasons.keys()
	season = keys[randi() % keys.size()]
	episode = randi() % seasons[season].size()
	_tune()


func _step(knob: String, by: int) -> void:
	if knob == "season":
		var keys := seasons.keys()
		keys.sort()
		season = keys[posmod(keys.find(season) + by, keys.size())]
		episode = 0
	else:
		episode = posmod(episode + by, seasons[season].size())
	_tune()


func _tune() -> void:   # a moment of snow, then the episode
	if not app.house.appliances_on:   # the VCR can also request a channel directly
		return
	cancel_tune()
	if video.is_playing():
		video.stop()
	video.paused = false
	static_left = STATIC_SECONDS
	PerfHud.mark_event("tv_tune")
	picture.set_shader_parameter("mode", 3)
	var file: String = seasons[season][episode].get_file()
	var found := RegEx.create_from_string(EPISODE).search(file)
	var title := found.get_string(3).replace("_", " ").replace(".", " ").strip_edges().trim_prefix("-").strip_edges()
	_say("SEASON %d" % season, title if title else "EPISODE %d" % int(found.get_string(2)))


func _say(top: String, bottom: String) -> void:
	lines[0].text = top if app.house.appliances_on else ""
	lines[1].text = bottom if app.house.appliances_on else ""


# Opening the movie and decoding up to the first picture can take several
# refreshes. Give the worker a private player outside the scene tree. Only
# the main thread attaches it, starts the sound or touches the live set.
class Cue extends RefCounted:
	var player := VideoStreamPlayer.new()
	var track := PackedByteArray()
	var task := -1

	func prepare(path: String, at: float) -> void:
		task = WorkerThreadPool.add_task(_read.bind(path, at))

	func _read(path: String, at: float) -> void:
		var stream: VideoStream
		# Give each worker its own decoder, including for built-in Ogg files.
		# Repeated resource loads from parallel channel changes can retain
		# the previous stream. Only a remapped export needs the loader.
		if FileAccess.file_exists(path):
			stream = VideoStreamTheora.new()
			stream.file = path
		elif path.begins_with("res://"):
			stream = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as VideoStream
		if stream == null:
			return
		player.stream = stream
		if at < 0.0:
			at = guess_start(path, player)
		if at > 0.0:
			player.stream_position = at
		var glow_file := path.get_basename() + ".glow"
		if FileAccess.file_exists(glow_file):
			track = FileAccess.get_file_as_bytes(glow_file)

	static func guess_start(path: String, player: VideoStreamPlayer) -> float:
		var fa := FileAccess.open(path, FileAccess.READ)
		var is_full_episode := fa != null and fa.get_length() > 5_000_000
		var length := player.get_stream_length() if player else 0.0
		return SKIP_INTRO if is_full_episode and (length > SKIP_INTRO * 2.0 or length == 0.0) else 0.0

	func ready() -> bool:
		return WorkerThreadPool.is_task_completed(task)

	func finish(discard: bool) -> void:
		WorkerThreadPool.wait_for_task_completion(task)
		if discard:
			player.free()


func _attach(next: VideoStreamPlayer) -> void:
	if video:
		video.queue_free()
	video = next
	video.bus = feed.bus
	video.modulate = Color(1, 1, 1, 0)   # only the tube draws it
	video.finished.connect(_random_episode)
	add_child(video)
	feed.source = video


# No waiting on a knob turn, eject or power cut. At most one decoder prepares
# per set, and a cancelled tune can never start the wrong episode.
func cancel_tune() -> void:
	static_left = 0.0
	_jump_at = -1.0
	_discard_cue = _cue != null


func _exit_tree() -> void:
	if _cue:
		_cue.finish(true)
		_cue = null
	_discard_cue = false


func _snow(dt: float) -> void:
	if _discard_cue and _cue.ready():
		_cue.finish(true)
		_cue = null
		_discard_cue = false
	if static_left <= 0.0:
		return
	static_left = maxf(0.001, static_left - dt)
	# Let quick clicks pass before reading. Keep the hiss if storage is slow.
	if _discard_cue or static_left > STATIC_SECONDS - 0.06:
		return
	if not seasons.has(season) or episode < 0 or episode >= seasons[season].size():
		cancel_tune()
		return
	var path: String = seasons[season][episode]
	if _cue == null:
		_cue = Cue.new()
		_cue.prepare(path, start_at(path, app.settings.value("intro"), true))
	if static_left > 0.001 or not _cue.ready():
		return
	static_left = 0.0
	_cue.finish(false)
	if _cue.player.stream == null:
		_cue.player.free()
		_cue = null
		_jump_at = -1.0
		return
	_attach(_cue.player)
	_track = _cue.track
	_cue = null
	PerfHud.mark_event("tv_play")
	if _track.is_empty():
		# No track: the steady light, now. The last episode's light would stay otherwise, since only a track
		# moves it (_follow_picture), and it may be well off GLOW: a bright frame's, or a dark one's held while
		# the room was out of sight. One paint, even unseen: the episode only changes once.
		_glow = GLOW
		if _glow_told != GLOW:
			_glow_told = GLOW
			app.house.set_glow(get_meta("room", null), "tv", GLOW)
	video.play()
	feed.wake()
	picture.set_shader_parameter("tex", video.get_video_texture())
	picture.set_shader_parameter("mode", 1)
	Media.detail("TV playing %s" % path.get_file())


# Where an episode starts, in seconds: "full" with its opening, "couch" at its couch gag, "show" after the
# opening. One with a scene before its opening starts at the beginning and jumps over the opening (_jump_at).
# One starts.json found no opening in (Halloween specials, one-off openings) always starts at the beginning.
func start_at(path: String, intro: String, defer_probe := false) -> float:
	_jump_at = -1.0
	var found := RegEx.create_from_string(EPISODE).search(path.get_file())
	var code := "S%02dE%02d" % [int(found.get_string(1)), int(found.get_string(2))] if found else ""
	if intro == "full":
		return 0.0
	if starts.has(code):
		var marks: Variant = starts[code]
		if not marks is Dictionary:
			return 0.0
		var to: float = marks.get(intro, 0.0)
		if marks.get("intro", 0.0) > COLD_OPEN:
			_jump_at = marks.intro
			_jump_to = to
			return 0.0
		return to
	# Not looked at: full 22-minute user episodes (> 5 MB) skip a guessed 90 s; short test/default clips start
	# at 0. Only the file's length is asked for: reading the whole 45 MB file here stalled the frame.
	if intro != "show" or using_defaults or path.begins_with("res://"):
		return 0.0
	# An unknown clip needs the new decoder's duration, never the last channel's.
	return -1.0 if defer_probe else Cue.guess_start(path, video)


# ---------- knobs ----------

# A knob clicked one position. Seen from the front, clockwise is a negative turn about its axis.
func _knob_turned(steps: int, which: String) -> void:
	chunk.play()
	if not on:
		_power()
	elif not seasons.is_empty():
		_step(which, -steps)


func _process(dt: float) -> void:
	if static_left > 0.0 or _discard_cue:
		_snow(dt)
	if _jump_at >= 0.0 and video.is_playing() and video.stream_position >= _jump_at:
		PerfHud.mark_event("tv_opening")
		video.stream_position = _jump_to
		_jump_at = -1.0
	if off_left > 0.0:
		off_left -= dt
		picture.set_shader_parameter("collapse", (1.0 - off_left / OFF_SECONDS) * 3.0)
		if off_left <= 0.0:
			video.stop()
			video.paused = false
			picture.set_shader_parameter("mode", 0)
			picture.set_shader_parameter("collapse", 0.0)
	# The antennas: the further either one is from its middle, the worse the picture and the louder the hiss.
	detune = 0.0
	for a in antennas:
		detune = maxf(detune, clampf(absf(a.angle()) / DETUNED, 0.0, 1.0))
	_uniform("detune", detune)
	if _osd_left > 0.0:
		_osd_left = maxf(0.0, _osd_left - dt)
	if picture != null:
		var vol := 1.0 - volume_knob.share() if volume_knob != null else 0.8
		_uniform("osd_volume", vol)
		_uniform("osd_alpha", clampf(_osd_left / 0.35, 0.0, 1.0) if on else 0.0)
	var loud := linear_to_db(1.0 - 0.8 * detune)
	if video.volume_db != loud:
		video.volume_db = loud
	var hissing := on and (static_left > 0.0 or detune > 0.02) and feed.loudness_db() > SpeakerFeed.SILENT
	if hissing:
		var level := clampf(static_left / STATIC_FADE, 0.05, 1.0) if static_left > 0.0 else maxf(detune, 0.02)
		hiss.volume_db = STATIC_VOLUME + feed.loudness_db() + linear_to_db(level)   # the snow comes out of the same speaker
	if hissing != hiss.playing:
		hiss.playing = hissing
	if video.is_playing() and not video.paused:
		feed.wake()   # also after the VCR's play button carries on (wake does nothing while it is awake)
	if on and not _track.is_empty():
		_follow_picture(dt)
	_menu_choices()
	_plug_and_cord()
	# The set's sounds come from its speaker: moved only when the set has moved. A sound's place
	# set again, even to where it was, makes the sound walls look up its room again.
	if not tv.global_transform.is_equal_approx(_placed_from):
		_placed_from = tv.global_transform
		var speaker := tv.to_global(_speaker_at)
		feed.outs[0].global_position = speaker
		click.global_position = speaker
		chunk.global_position = speaker
		hiss.global_position = speaker
		if on:   # carried while on: the windows that show the screen may have changed (RoomView lets small moves be)
			app.house.view.set_live(_room_name, true, _screen_plane())
	on_button.stays = on


# The set's light on the room follows the picture, one glow track sample at a time: most of the way to a
# brighter one (a cut), less of the way to a darker one. Snow, between channels or with the antennas out,
# lights the room the steady GLOW. One paint goes over every mesh in the room (House._paint), so the room is
# painted again only while it is drawn, and only when its light has changed enough to see: with the room's
# lights on (House.glow_share), that takes a bigger change.
func _follow_picture(dt: float) -> void:
	_glow_wait -= dt
	if _glow_wait > 0.0:
		return
	_glow_wait = 1.0 / GLOW_RATE
	var want := GLOW
	var at := int(video.stream_position * GLOW_RATE) * 3
	if static_left <= 0.0 and at + 2 < _track.size():
		want = _light_of(Color8(_track[at], _track[at + 1], _track[at + 2]))
	want = want.lerp(GLOW, detune)
	_glow = _glow.lerp(want, GLOW_RISE if want.get_luminance() > _glow.get_luminance() else GLOW_FALL)
	var view: RoomView = app.house.view
	if view.on and not view.drawn.has(_room_key):
		return
	var room: Node3D = get_meta("room", null)
	var change := absf(_glow.r - _glow_told.r) + absf(_glow.g - _glow_told.g) + absf(_glow.b - _glow_told.b)
	if change * app.house.glow_share(room) < GLOW_STEP:
		return
	_glow_told = _glow
	app.house.set_glow(room, "tv", _glow)


# The set's light on the room for a frame of this average colour: GLOW for a middling one, blue-white and
# up to two and a half times as bright for a bright one, and the picture's own colour cast. Even a black
# frame leaves a little light: the tube still glows.
func _light_of(frame: Color) -> Color:
	var light := Color(1, 1, 1)
	for i in 3:
		light[i] = GLOW[i] * clampf(((frame[i] - GLOW_MID) * GLOW_CONTRAST + GLOW_MID) / GLOW_MID, 0.15, 2.5)
	return light


# A uniform of the picture, set only when it changes. The VCR sets "detune" itself while it shuttles,
# and gives it back when it stops.
func _uniform(param: StringName, value: float) -> void:
	if _uniforms.get(param, NAN) != value:
		_uniforms[param] = value
		picture.set_shader_parameter(param, value)


func _physics_process(_dt: float) -> void:
	for antenna in antennas:
		antenna.sync_mount()


# ---------- volume and the remote ----------

# The volume knob moved: the speaker follows it, smoothly (SpeakerFeed.volume_from).
func _volume() -> void:
	if volume_knob:
		feed.loudness(SpeakerFeed.volume_from(volume_knob))


func _show_volume_osd() -> void:
	if on:
		_osd_left = OSD_SECONDS


# Louder (+1) or quieter (-1) by one step: the knob turns, as if by hand. Clockwise is louder.
func step_volume(by: int) -> void:
	if volume_knob == null:
		return
	volume_knob.turn_to(clampf(volume_knob.angle - by * VOLUME_STEP, volume_knob.low, volume_knob.high))
	_volume()
	_show_volume_osd()


func _remote() -> void:
	var looks := tv.get_parent().find_child("tv remote", true, false)
	if looks == null or not looks.has_meta("carried"):
		return
	if Settings.pc_detail:
		remote = RemoteControl.make(looks.get_meta("carried"), THUMB_BUTTONS, app.house, THUMB_WORDS)
		remote.thumb_controls(app.player)
	else:
		remote = RemoteControl.make(looks.get_meta("carried"), REMOTE_BUTTONS, app.house, REMOTE_WORDS)
	remote.pressed.connect(_remote_pressed)


# A button on the remote: just what the set's own buttons and knobs do.
func _remote_pressed(key: String) -> void:
	if remote.carried.body.global_position.distance_to(tv.global_position) > REMOTE_RANGE:
		return
	match key:
		"power":
			_power()
		"channel up", "channel down":
			if not on:
				_power()
			elif not seasons.is_empty():
				_step("episode", 1 if key == "channel up" else -1)
		"volume up":
			step_volume(1)
		"volume down":
			step_volume(-1)


# ---------- what the menu chooses ----------

func _menu_choices() -> void:
	# The menu's choices are looked at by their place in its list: finding a setting by name every frame cost more than all the rest.
	var chosen: Dictionary = app.settings.chosen
	if chosen.get("readouts", -1) == _menu_seen[0] and chosen.get("tv_sound", -1) == _menu_seen[1]:
		return
	_menu_seen = [chosen.get("readouts", -1), chosen.get("tv_sound", -1)]
	var show: String = app.settings.value("readouts")
	for line in lines:
		line.shown = show in ["both", "tv"]
	var choice: String = app.settings.value("tv_sound")
	if choice == sound:
		return
	sound = choice
	var effects := []
	if SOUNDS.has(choice):
		var low_cut := AudioEffectHighPassFilter.new()
		low_cut.cutoff_hz = SOUNDS[choice][0]
		var high_cut := AudioEffectLowPassFilter.new()
		high_cut.cutoff_hz = SOUNDS[choice][1]
		effects = [low_cut, high_cut]
	feed.colour(effects)


# ---------- the readout ----------

# Two lines on the dark strips of the box that sits on the set: the season, and the episode.
func _readouts() -> void:
	var facing := Basis(Vector3.UP, atan2(-_front_local.z, _front_local.x))   # from the east, where they were measured, to the way this set faces
	if _is_portable:
		var box := (tv as MeshInstance3D).mesh.get_aabb()
		var top_y := box.end.y + (0.002 if not Settings.pc_detail else -0.0065)   # on the PC the handle shows behind them
		var depth_half := absf(_front_local.dot(box.size)) * 0.5
		for strip in [[top_y + 0.020, 0.015, depth_half - 0.02, 0.12], [top_y + 0.004, 0.015, depth_half - 0.02, 0.12]]:
			var line := Readout.new(Vector2(strip[3], strip[1]), 12)
			tv.add_child(line)
			line.transform = Transform3D(facing, Vector3(box.get_center().x, 0.0, box.get_center().z)) * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(strip[2], strip[0], 0.0))
			lines.append(line)
		if Settings.pc_detail:
			load("res://lib/pc_shapes/recorder.gd").housing(lines[0], get_meta("room").name)
		return
	# Measured on the game's set, in its own frame: the box's front is turned a little to the south.
	# The upper strip is a window set 1 cm into the box; the lower one is the face of a raised block. Each
	# readout lies on that surface itself (0.4 mm proud, so the two don't flicker), not in front of it.
	for strip in [[0.74875, 0.0251, 0.1658, 0.1915], [0.7071, 0.0296, 0.184, 0.19]]:   # height of its middle, how tall, how far forward, how wide
		var line := Readout.new(Vector2(strip[3], strip[1]) * set_scale, 12)
		tv.add_child(line)
		line.transform = Transform3D(facing, Vector3.ZERO) * Transform3D(Basis(Vector3.UP, PI / 2.0 - 0.077), Vector3(strip[2], strip[0], 0.182) * set_scale)
		lines.append(line)
	if Settings.pc_detail and set_scale < 0.9:
		load("res://lib/pc_shapes/recorder.gd").displays(lines, get_meta("room").name)


# ---------- the power cord ----------

# From the back of the set to the nearest wall outlet (a prop whose name starts with "outlet").
func _cord() -> void:
	var set_box := (tv as MeshInstance3D).mesh.get_aabb()
	var jack := set_box.get_center() - _front_local * (absf(_front_local.dot(set_box.size)) / 2.0 - 0.022)
	jack.y = set_box.position.y + minf(0.22 * set_scale, set_box.size.y * 0.32)
	var outlet: MeshInstance3D = null
	for p in tv.get_parent().get_children():
		if p is MeshInstance3D and String(p.name).begins_with("outlet"):
			if outlet == null or p.global_position.distance_to(tv.global_position) < outlet.global_position.distance_to(tv.global_position):
				outlet = p as MeshInstance3D
	if outlet == null:
		cord_from = tv.to_global(jack)
		return
	var across := 2 if absf(_front_local.x) > absf(_front_local.z) else 0
	var plate_center := tv.to_local(outlet.global_position)
	var margin := minf(0.12 * set_scale, set_box.size[across] * 0.25)
	jack[across] = clampf(plate_center[across], set_box.position[across] + margin, set_box.end[across] - margin)

	_power_cord = PowerCord.new()
	_power_cord.name = "TVPowerCord"
	add_child(_power_cord)
	if _power_cord.setup_to_nearest_outlet(tv, app, jack, 999.0, Color(0.22, 0.16, 0.26), click):
		plug = _power_cord.plug
		socket = _power_cord.socket
		cord_from = _power_cord.cord_from
		plugged = _power_cord.plugged
		cord = [_power_cord._cord_mi]
		_power_cord.unplugged.connect(_on_unplugged)
		_power_cord.replugged.connect(func(): plugged = true)
	else:
		_power_cord.queue_free()
		_power_cord = null


func _on_unplugged() -> void:
	plugged = false
	print("TV unplugged")
	if on:
		on = false
		_switch_off()


func _plug_and_cord() -> void:
	if _power_cord == null:
		return
	_power_cord.step()
	cord_from = _power_cord.cord_from
	plugged = _power_cord.plugged


# Shot from across the room (Homer's revolver!) or struck hard: switches the set on, or steps the channel.
func hit(_by: Node3D, _at: Vector3, speed: float) -> void:
	if speed < 8.0 or not plugged:
		return
	if not on:
		_power()
	elif not seasons.is_empty():
		chunk.play()
		_step("episode", 1)


func tidy() -> void:   # the plug has gone home with everything else, the volume is back, and the set switches off
	if _power_cord != null:
		_power_cord.tidy()
		cord_from = _power_cord.cord_from
		plugged = _power_cord.plugged
	else:
		plugged = true
	_osd_left = 0.0
	if picture != null:
		_uniform("osd_alpha", 0.0)
	if volume_knob:
		volume_knob.turn_to(0.0)
		_volume()
	var want_on := plugged and FileAccess.file_exists(Media.folder("episodes") + "/autostart")
	if on and not want_on:
		on = false
		_switch_off()
		off_left = 0.0
		video.stop()
		video.paused = false
		picture.set_shader_parameter("mode", 0)
		picture.set_shader_parameter("collapse", 0.0)
	elif not on and want_on:
		_power()
