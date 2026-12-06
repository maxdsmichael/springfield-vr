# Behaviour "tv": a television that plays your own episodes.
#
# The prop needs these split parts (see rooms/tv-room/spec.json):
#   "tv screen"               the picture tube; the picture is drawn on it
#   "moving tv knob top"      season selector
#   "moving tv knob bottom"   episode selector
#   "moving tv button left"   ON, a push button that stays in while the set is on
#   "moving tv button right"  OFF
# The set faces east in its own frame (+x), and its knobs turn about that axis.
#
# How it feels: buttons are pushed with a fingertip; a hand coming near them points its index finger by
# itself. Knobs are spring-loaded: hold grip or trigger at a knob and twist your wrist; the knob strains
# against you, then gives way with a chunk to the next position. Clockwise goes forward. Turning on plays a
# random episode, and another starts when one ends.
#
# Episodes are Ogg Theora files named like S03E02.ogv in your episodes folder (lib/media.gd), put there
# by tools/media.py. A file named "autostart" in that folder switches the set on at launch, for testing
# without wearing the headset.
extends Node3D

const REACH := 0.10                     # how near a hand must be to take hold of a knob
const DETENT := deg_to_rad(30.0)        # one position of a knob
const GIVE := deg_to_rad(22.0)          # how far the wrist twists before the spring gives way
const STRAIN := 0.35                    # how much of that twist the knob shows while it resists
const PRESS_TRAVEL := 0.012             # metres a button goes in
const POINT_START := 0.17               # knuckle this near a button: the finger starts to come out
const POINT_FULL := 0.11                # and this near: fully pointing
const POINT_SPEED := 5.0                # how fast the finger comes out (full pose in a fifth of a second)
const PRESS_RADIUS := 0.03              # how near a button's middle the fingertip must be
const SKIP_INTRO := 90.0                # seconds: episodes start after the opening titles
const STATIC_SECONDS := 0.45
const STATIC_VOLUME := -14.0            # dB
const EPISODE := "(?i)S(\\d+)E(\\d+).*\\.ogv$"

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
var buttons := []            # {node, rest, down, gap}: rest is its position out; gap is how far the seen fingertip rests from its face
var knobs := {}              # "season" / "episode" -> knob node
var pointing := {}           # controller -> how far its finger has come out to point, 0 to 1
var holds := {}              # controller -> {knob, wrist, angle, anchor}, or {knob: ""} for a squeeze in mid-air
var static_left := 0.0


func setup(prop: Node3D, main: Node) -> void:
	app = main
	tv = prop
	assert(tv.global_basis.is_equal_approx(Basis.IDENTITY), "tv: the set must face east (rot 0) for now")
	screen = _part("tv screen")
	knobs = {"season": _part("moving tv knob top"), "episode": _part("moving tv knob bottom")}
	for part_name in ["moving tv button left", "moving tv button right"]:
		var b := _part(part_name) as MeshInstance3D
		buttons.append({"node": b, "rest": b.global_position, "down": false, "gap": 0.004})
	_scan(Media.folder("episodes"))
	video = VideoStreamPlayer.new()
	video.finished.connect(_random_episode)
	add_child(video)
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
	var tube := (screen as MeshInstance3D).mesh.get_aabb()   # the tube faces +x; its edge is its lowest x
	var mid := tube.get_center()
	var half := Vector2(tube.size.z, tube.size.y) / 2.0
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
				st.add_vertex(Vector3(tube.position.x + band[2], mid.y + p.y, mid.z + p.x))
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
	on = not on
	if on and not seasons.is_empty():
		_random_episode()
		return
	video.stop()
	static_left = 0.0
	hiss.stop()
	picture.set_shader_parameter("mode", 3 if on else 0)   # on with nothing to play: snow
	print("TV off" if not on else "TV on, but no episodes on this device")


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
	hiss.play()
	picture.set_shader_parameter("mode", 3)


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


# ---------- buttons ----------

# The left button is ON: it goes in and stays in while the set is on. The right one is OFF: pressing it
# switches off and pops ON back out. Buttons are solid to the hand you see, so its finger rests on a
# button's face; the button goes in by however far your real finger pushes past that.
func _push_buttons(dt: float) -> void:
	for c: XRController3D in app.hands:
		_point_finger(c, dt)
	for i in buttons.size():
		var b: Dictionary = buttons[i]
		var held_in := i == 0 and on
		var pushed_now: float = b.rest.x - b.node.global_position.x
		var face: float = b.rest.x + b.node.mesh.get_aabb().end.x - pushed_now
		var depth := 0.0
		var presser: XRController3D
		for c: XRController3D in app.hands:
			if not c.get_has_tracking_data():
				continue
			var tip := Hands.fingertip(c)
			var seen := Hands.seen_bone(c, "Index_Tip")
			var off: Vector3 = tip - b.rest
			if Vector2(off.y, off.z).length() > PRESS_RADIUS:
				continue
			if seen.x - tip.x > 0.002:   # the seen hand is held back by the button: learn how far its fingertip rests from the face
				b.gap = lerpf(b.gap, clampf(seen.x - face, 0.0, 0.02), 0.3)
			var d: float = face + pushed_now - tip.x + b.gap
			if d > depth and d < 0.07:   # not from behind or inside the set
				depth = d
				presser = c
		depth = minf(depth, PRESS_TRAVEL)
		b.node.global_position = b.rest - Vector3(maxf(depth, PRESS_TRAVEL * 0.85 if held_in else 0.0), 0, 0)
		if depth >= PRESS_TRAVEL * 0.8 and not b.down:
			b.down = true
			Hands.buzz(presser, 0.6, 0.05)
			if (i == 0) != on:   # ON while off, or OFF while on; other presses do nothing
				_power()
		elif depth < PRESS_TRAVEL * 0.3:
			b.down = false


# The finger comes out the way a real one does: starting when the knuckle is near a button, fully
# pointing a little nearer, blending from the hand's own shape, never faster than a real finger moves.
func _point_finger(c: XRController3D, dt: float) -> void:
	var want := 0.0
	if c.get_has_tracking_data() and holds.get(c, {}).get("knob", "") == "":
		var knuckle := Hands.real_bone(c, "Index_Proximal")
		var d := minf(knuckle.distance_to(buttons[0].rest), knuckle.distance_to(buttons[1].rest))
		want = clampf((POINT_START - d) / (POINT_START - POINT_FULL), 0.0, 1.0)
	var was: float = pointing.get(c, 0.0)
	var now := move_toward(was, want, dt * POINT_SPEED)
	pointing[c] = now
	if now > 0.0 and was == 0.0:
		Hands.set_pose(c, video, "Sign 1", "Grip 5")
	if now > 0.0:
		Hands.model(c).force_grip_trigger(maxf(c.get_float("grip"), now), 0.0)
	elif was > 0.0:
		Hands.model(c).force_grip_trigger()
		Hands.clear_pose(c, video)


# ---------- knobs ----------

# Squeeze at a knob and the hand you see takes hold of it where it is. The twist of your wrist about the
# knob's axis (east, out of the set) winds it against its spring: the knob shows a third of the twist
# until the twist reaches GIVE, then lands on the next position. Letting go early lets it spring back.
func _turn_knobs() -> void:
	for c: XRController3D in app.hands:
		var up := c.global_basis.y
		var wrist := atan2(up.z, up.y)
		if not Hands.squeezing(c):
			if holds.get(c, {}).get("knob", "") != "":
				knobs[holds[c].knob].rotation.x = holds[c].angle
				Hands.let_go(c, holds[c].anchor, self)
			holds.erase(c)
			continue
		if not holds.has(c):
			holds[c] = _take_knob(c, wrist)
		var h: Dictionary = holds[c]
		if h.knob == "":
			continue
		var twist := wrapf(wrist - h.wrist, -PI, PI)
		if absf(twist) < GIVE:
			knobs[h.knob].rotation.x = h.angle + twist * STRAIN
			continue
		h.angle += signf(twist) * DETENT
		h.wrist = wrist   # the next position needs a fresh twist
		knobs[h.knob].rotation.x = h.angle
		Hands.buzz(c, 1.0, 0.09)
		chunk.play()
		if not on:
			_power()
		elif not seasons.is_empty():
			_step(h.knob, -int(signf(twist)))   # seen from the front, clockwise is a negative turn about the axis


func _take_knob(c: XRController3D, wrist: float) -> Dictionary:
	for knob_name: String in knobs:
		var knob: Node3D = knobs[knob_name]
		var near := minf(c.global_position.distance_to(knob.global_position), Hands.fingertip(c).distance_to(knob.global_position))
		var taken := holds.values().any(func(h): return h.knob == knob_name)
		if near < REACH and not taken:
			return {"knob": knob_name, "wrist": wrist, "angle": snappedf(knob.rotation.x, DETENT), "anchor": Hands.hold_on(c, knob, self)}
	return {"knob": ""}   # squeezed in mid-air: walking into a knob while squeezing doesn't grab it


func _process(dt: float) -> void:
	if static_left > 0.0:
		static_left -= dt
		if static_left <= 0.0:
			hiss.stop()
			_start_episode()
	# Godot's video sound isn't positional, so it fades with distance from the set instead.
	var distance: float = app.head.global_position.distance_to(screen.global_position)
	video.volume_db = linear_to_db(clampf(1.5 / maxf(distance, 0.1), 0.05, 1.0))
	_push_buttons(dt)
	_turn_knobs()
