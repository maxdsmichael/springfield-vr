# Behaviour "tv": a television that plays your own episodes.
#
# The prop needs these split parts (see rooms/tv-room/spec.json):
#   "tv screen"               the picture tube; the picture is drawn on it
#   "moving tv knob top"      season selector
#   "moving tv knob bottom"   episode selector
#   "moving tv button left"   ON, a push button that stays in while the set is on
#   "moving tv button right"  OFF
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
#
# Episodes are Ogg Theora files named like S03E02.ogv in your episodes folder (lib/media.gd), put there
# by tools/media.py. A file named "autostart" in that folder switches the set on at launch, for testing
# without wearing the headset.
extends Node3D

const SKIP_INTRO := 90.0                # seconds: episodes start after the opening titles
const STATIC_SECONDS := 0.45
const STATIC_VOLUME := -14.0            # dB
const EPISODE := "(?i)S(\\d+)E(\\d+)(.*)\\.ogv$"
const OFF_SECONDS := 0.7                # the picture collapsing
const DETUNED := deg_to_rad(25.0)       # an antenna this far out of place: nothing but snow
const CORD := 1.4                       # metres of power cord
const CORD_BITS := 10
const PLUG := Vector3(0.03, 0.028, 0.028)   # deep, high, wide
const PLUG_IN := 0.05                   # the plug this near the outlet goes in
const PLUG_CLEAR := 0.12                # pulled out, it must come this far away before it can go in again
const SOUNDS := {"small": [250.0, 5000.0], "old": [500.0, 2600.0]}   # the speaker passes these frequencies, Hz

var app: Node
var tv: Node3D
var seasons := {}            # season number -> sorted file paths
var season := 0
var episode := 0
var on := false
var video: VideoStreamPlayer
var screen: MeshInstance3D
var picture: ShaderMaterial
var click: AudioStreamPlayer3D
var chunk: AudioStreamPlayer3D
var hiss: AudioStreamPlayer3D
var on_button: PushButton    # goes in and stays in while the set is on
var off_button: PushButton   # switches off, and pops ON back out
var static_left := 0.0
var off_left := 0.0          # seconds of the switching-off collapse still to go
var feed: SpeakerFeed
var sound := ""              # the menu's choice the speaker is set up for
var lines: Array[Readout] = []   # season, episode
var antennas: Array[Hinge] = []
var detune := 0.0            # 0 tuned in, 1 lost
var plug: Carried            # null when the room has no outlet
var plugged := true
var socket: Vector3          # where the plug sits when it is in
var cord_from: Vector3       # where the cord leaves the set
var cord := []               # the pieces of cord you see
var _plug_clear := false
var _cord_to := Vector3.INF
var front := Vector3.RIGHT   # the way the screen faces, in the world: along x or z
var set_scale := 1.0         # its size, as a share of the TV room's set


func setup(prop: Node3D, main: Node) -> void:
	app = main
	tv = prop
	screen = _part("tv screen")
	var tube := screen.global_transform * (screen as MeshInstance3D).mesh.get_aabb()
	var cabinet := tv.global_transform * (tv as MeshInstance3D).mesh.get_aabb()
	var thin := 0 if tube.size.x < tube.size.z else 2   # the screen is a thin sheet on the front of the cabinet
	front = Vector3.ZERO
	front[thin] = signf(tube.get_center()[thin] - cabinet.get_center()[thin])
	set_scale = cabinet.size[2 - thin] / 0.9
	for which: Array in [["season", "moving tv knob top"], ["episode", "moving tv knob bottom"]]:
		var knob: Knob = _part(which[1]).find_children("*", "Knob", false, false)[0]
		knob.turned.connect(_knob_turned.bind(which[0]))
	on_button = PushButton.on(_part("moving tv button left"))
	off_button = PushButton.on(_part("moving tv button right"))
	on_button.pressed.connect(func(_hand):   # ON while off, or OFF while on; other presses do nothing
		if not on:
			_power())
	off_button.pressed.connect(func(_hand):
		if on:
			_power())
	_scan(Media.folder("episodes"))
	for part_name in ["moving tv antenna south", "moving tv antenna north"]:
		var part := tv.find_child(part_name, true, false)
		if part:
			antennas.append(part.find_children("*", "Hinge", false, false)[0])
	# The speaker grille is under the knobs.
	feed = SpeakerFeed.new("TV", [_part("moving tv knob bottom").global_position + Vector3(0, -0.17 * set_scale, 0)], 1.5)
	add_child(feed)
	video = VideoStreamPlayer.new()
	video.bus = feed.bus
	video.finished.connect(_random_episode)
	add_child(video)
	_readouts()
	_cord()
	picture = ShaderMaterial.new()
	picture.shader = load("res://shaders/tv_screen.gdshader")
	screen.material_override = picture
	_rim()
	click = _sound("res://sounds/knob_click.wav")
	chunk = _sound("res://sounds/knob_chunk.wav")
	hiss = _sound("res://sounds/tv_static.wav")
	hiss.volume_db = STATIC_VOLUME
	if FileAccess.file_exists(Media.folder("episodes") + "/autostart"):
		_power()


func _part(part_name: String) -> Node3D:
	var n := tv.find_child(part_name, true, false) as Node3D
	assert(n != null, "tv: the prop has no part called \"%s\"" % part_name)
	return n


func _scan(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		print("TV no episodes folder at ", folder)
		return
	var pattern := RegEx.create_from_string(EPISODE)
	for f in DirAccess.get_files_at(folder):
		var m := pattern.search(f)
		if m:
			var s := int(m.get_string(1))
			if not seasons.has(s):
				seasons[s] = []
			seasons[s].append(folder + "/" + f)
	for s in seasons:
		seasons[s].sort()
	var count: int = seasons.values().reduce(func(n, files): return n + files.size(), 0)
	print("TV found %d episodes in %d seasons in %s" % [count, seasons.size(), folder])


# The game's picture tube is a 16-sided patch, and its outline flickers where it meets the cabinet. A
# smooth raised rim covers that join, like the mask around a real tube: a dark band with an ink line
# along its inner edge. Sizes are shares of the tube's own width and height.
func _rim() -> void:
	var tube := (screen as MeshInstance3D).mesh.get_aabb()   # the tube bulges the way the set faces; its edge is its back
	var mid := tube.get_center()
	var thin := 0 if front.x != 0.0 else 2
	var across := 2 - thin
	var half := Vector2(tube.size[across], tube.size.y) / 2.0
	var back := tube.position[thin] if front[thin] > 0.0 else tube.end[thin]
	# inner edge (across, up), outer edge (across, up), how far in front of the tube's edge, colour
	for band in [[Vector2(0.954, 0.935), Vector2(1.07, 1.10), 0.013, Color(0.3, 0.17, 0.36)],
			[Vector2(0.936, 0.91), Vector2(0.96, 0.943), 0.014, Color(0.10, 0.063, 0.063)]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in 97:
			var t := TAU * i / 96.0
			var round_box := Vector2(signf(cos(t)) * pow(absf(cos(t)), 0.4), signf(sin(t)) * pow(absf(sin(t)), 0.4))
			for edge: Vector2 in [band[0], band[1]]:
				var p := round_box * half * edge
				var at := Vector3(0, mid.y + p.y, 0)
				at[thin] = back + front[thin] * band[2] * set_scale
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
	if not on and not plugged:   # the button clicks, and that is all
		return
	on = not on
	if not on:
		_switch_off()
		return
	off_left = 0.0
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
	video.paused = true
	static_left = 0.0
	off_left = OFF_SECONDS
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
	video.stop()
	static_left = STATIC_SECONDS
	picture.set_shader_parameter("mode", 3)
	var file: String = seasons[season][episode].get_file()
	var found := RegEx.create_from_string(EPISODE).search(file)
	var title := found.get_string(3).replace("_", " ").replace(".", " ").strip_edges().trim_prefix("-").strip_edges()
	_say("SEASON %d" % season, title if title else "EPISODE %d" % int(found.get_string(2)))


func _say(top: String, bottom: String) -> void:
	lines[0].text = top
	lines[1].text = bottom


func _start_episode() -> void:
	var stream := VideoStreamTheora.new()
	stream.file = seasons[season][episode]
	video.stream = stream
	video.play()
	if video.get_stream_length() > SKIP_INTRO * 2.0 or video.get_stream_length() == 0.0:
		video.stream_position = SKIP_INTRO
	picture.set_shader_parameter("tex", video.get_video_texture())
	picture.set_shader_parameter("mode", 1)
	print("TV playing %s" % stream.file.get_file())


# ---------- knobs ----------

# A knob clicked one position. Seen from the front, clockwise is a negative turn about its axis.
func _knob_turned(steps: int, which: String) -> void:
	chunk.play()
	if not on:
		_power()
	elif not seasons.is_empty():
		_step(which, -steps)


func _process(dt: float) -> void:
	if static_left > 0.0:
		static_left -= dt
		if static_left <= 0.0:
			_start_episode()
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
	picture.set_shader_parameter("detune", detune)
	video.volume_db = linear_to_db(1.0 - 0.8 * detune)
	var hissing := on and (static_left > 0.0 or detune > 0.02)
	hiss.volume_db = STATIC_VOLUME + (0.0 if static_left > 0.0 else linear_to_db(maxf(detune, 0.02)))
	if hissing != hiss.playing:
		hiss.playing = hissing
	_menu_choices()
	_plug_and_cord()
	on_button.stays = on


# ---------- what the menu chooses ----------

func _menu_choices() -> void:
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
	# Measured on the game's set, in its own frame: the box's front is turned a little to the south.
	# The upper strip is a window set 1 cm into the box; the lower one is the face of a raised block. Each
	# readout lies on that surface itself (0.4 mm proud, so the two don't flicker), not in front of it.
	for strip in [[0.74875, 0.0251, 0.1658, 0.1915], [0.7071, 0.0296, 0.184, 0.19]]:   # height of its middle, how tall, how far forward, how wide
		var line := Readout.new(Vector2(strip[3], strip[1]) * set_scale, 12)
		add_child(line)
		var facing := Basis(Vector3.UP, atan2(-front.z, front.x))   # from the east, where they were measured, to the way this set faces
		line.global_transform = tv.global_transform * Transform3D(facing, Vector3.ZERO) * Transform3D(Basis(Vector3.UP, PI / 2.0 - 0.077), Vector3(strip[2], strip[0], 0.182) * set_scale)
		lines.append(line)


# ---------- the power cord ----------

# From the back of the set to the nearest wall outlet (a prop whose name starts with "outlet").
func _cord() -> void:
	var outlet: MeshInstance3D
	for prop in tv.get_parent().get_children():
		if prop is MeshInstance3D and String(prop.name).begins_with("outlet"):
			if outlet == null or prop.global_position.distance_to(tv.global_position) < outlet.global_position.distance_to(tv.global_position):
				outlet = prop
	if outlet == null:
		return
	# The outlet is a thin plate on its wall: its thin side points into the room, toward the set's side of it.
	var plate := outlet.global_transform * outlet.mesh.get_aabb()
	var out := Vector3.ZERO
	out[plate.size.min_axis_index()] = 1.0
	if out.dot(tv.global_transform * (tv as MeshInstance3D).mesh.get_aabb().get_center() - plate.get_center()) < 0.0:
		out = -out
	socket = plate.get_center() + out * (plate.size[plate.size.min_axis_index()] + PLUG.x) / 2.0 + Vector3(0, 0.02, 0)
	var set_box := tv.global_transform * (tv as MeshInstance3D).mesh.get_aabb()
	var across := 2 if front.x != 0.0 else 0   # out of the back of the set, low down, as near the outlet as its width allows
	cord_from = set_box.get_center() - front * (absf(front.dot(set_box.size)) / 2.0 - 0.05)
	cord_from.y = set_box.position.y + 0.25 * set_scale
	cord_from[across] = clampf(socket[across], set_box.position[across] + 0.05, set_box.end[across] - 0.05)

	var body := RigidBody3D.new()
	body.name = "tv plug"
	body.mass = 0.05
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = PLUG
	body.add_child(shape)
	var look := MeshInstance3D.new()
	look.mesh = BoxMesh.new()
	look.mesh.size = PLUG
	look.material_override = _cord_paint()
	body.add_child(look)
	add_child(body)
	body.global_transform = Transform3D(Basis(Quaternion(Vector3.RIGHT, out)), socket)
	plug = Carried.new()
	plug.box = AABB(-PLUG / 2.0, PLUG)
	body.add_child(plug)
	plug.taken.connect(func(_c: XRController3D): _unplug())
	plug.hit.connect(func(_by: Node3D, _at: Vector3, _speed: float): _unplug())   # knocked out by something thrown

	var piece := CylinderMesh.new()
	piece.top_radius = 0.004
	piece.bottom_radius = 0.004
	piece.height = 1.0
	piece.radial_segments = 6
	piece.rings = 0
	for i in CORD_BITS:
		var bit := MeshInstance3D.new()
		bit.mesh = piece
		bit.material_override = look.material_override
		add_child(bit)
		cord.append(bit)


func _cord_paint() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(0.16, 0.1, 0.2)
	return paint


func _unplug() -> void:
	if not plugged:
		return
	plugged = false
	_plug_clear = false
	print("TV unplugged")
	if on:
		on = false
		_switch_off()


func _plug_and_cord() -> void:
	if plug == null:
		return
	var at := plug.body.global_position
	# The cord is only so long: at its end the plug is pulled out of your hand.
	var pull := at - cord_from
	if pull.length() > CORD:
		if plug.holder:
			app.grabber.release(plug.holder)
		at = cord_from + pull.normalized() * CORD
		plug.body.global_position = at
		plug.body.linear_velocity -= pull.normalized() * maxf(plug.body.linear_velocity.dot(pull.normalized()), 0.0)
	var away := at.distance_to(socket)
	if not plugged and away > PLUG_CLEAR:
		_plug_clear = true
	elif not plugged and _plug_clear and away < PLUG_IN:
		if plug.holder:
			Hands.buzz(plug.holder, 0.8, 0.08)
			app.grabber.release(plug.holder)
		plug.tidy()
		plugged = true
		click.play()
		print("TV plugged in")
	if at.is_equal_approx(_cord_to):
		return
	_cord_to = at
	# The cord hangs in a curve between the set and the plug: the more slack, the deeper.
	var sag := sqrt(maxf(CORD * CORD - pull.length_squared(), 0.0)) * 0.5
	var points := []
	for i in CORD_BITS + 1:
		var t := float(i) / CORD_BITS
		var p := cord_from.lerp(at, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		p.y = maxf(p.y, 0.012)   # it lies on the floor
		points.append(p)
	for i in CORD_BITS:
		var along: Vector3 = points[i + 1] - points[i]
		if along.length() < 0.001:
			continue
		cord[i].global_transform = Transform3D(Basis(Quaternion(Vector3.UP, along.normalized())).scaled_local(Vector3(1, along.length(), 1)), (points[i] + points[i + 1]) / 2.0)


func tidy() -> void:   # the plug has gone home with everything else
	plugged = true
	_plug_clear = false
