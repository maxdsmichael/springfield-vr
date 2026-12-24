# Behaviour "record_player": a record player on a shelf, and a gatefold album of your own music.
#
# The prop needs these split parts (see the stereo shelf in rooms/tv-room/spec.json):
#   "moving record lid"   hinged at its back edge
#   "moving tone arm"     turns about its pivot
# The positions below (platter, hinge, pivot, ...) are measured on that model in the prop's own frame;
# a different record player model needs its own numbers. The prop must not be rotated (rot 0) for now.
# Music plays from props called "speaker left" and "speaker right" in the same room, if there are any.
#
# Hands: nothing here reads the squeeze. Everything a hand can take is a shared Holdable, and the Grabber
# decides which one a squeeze takes (docs/interactions.md): the lid is a Hinge from the spec, the album,
# sleeves and discs are each a Carried, and the tone arm, the album's opening edge and things in pockets
# are plain Holdables with this script's own reach and rules. This script only says what each does.
#
# Everything is done by hand, with grip or trigger, the way a real gatefold album works:
#   - the album stands on the "now playing" stand beside the player: take it off
#   - it has two pockets, in the front cover (disc one) and the back (disc two), open at the edge opposite
#     the spine. Hold the album and take that edge with the other hand: pull outward and a sleeve slides
#     out (from the side your hand is on), lift and the cover swings open like a book. Open, the two
#     pockets are at the two outer edges: left is disc one, right is disc two.
#   - things in pockets only slide; they come free most of the way out, and stay peeking out if let go
#     earlier. A disc comes out of its sleeve the same way. Line a thing up with an empty pocket's
#     opening and the pocket takes it back.
#   - lift the lid, let a disc go over the platter, take the tone arm and let it go over the record.
#     Where the needle lands picks the track (outer edge = first); the arm creeps inward as it plays.
#   - the eight round knobs on the front are the game's own. The four on the right are push buttons:
#     previous track, play / pause, stop, next track. Of the four on the left, the one nearest the
#     buttons ("moving record knob volume", a knob with "turns" in the spec) is the volume: clockwise is
#     louder, right round anticlockwise is silent. A dark line on its face shows where it points. The
#     other three do nothing.
#   - a "now playing" stand on the shelf top: let a thing go near it and it is propped there
#
# Music: the first album folder (by name) in your music folder (lib/media.gd), put there by
# tools/media.py. Its audio files play in name order. Two discs: either subfolders (one per disc), or
# file names starting "1-" and "2-". Otherwise everything is on disc one. Optional pictures in the album
# folder, as .jpg or .png: front, back, inside-left, inside-right, sleeve1-a, sleeve1-b, sleeve2-a,
# sleeve2-b, and disc1 / disc2 (round labels, transparent outside the circle). Missing pictures are
# drawn in plain colours. A file named "autostart" in the music folder puts disc one on and plays it.
# With no album of your own, it has the one in godot/music (CC BY, credited there).
#
# With songs cut from your episodes (clips/tv-room/record) there is one more record, on a stand of its own on
# the right speaker: 1 to 6 on its first side, 7 to 12 on the second. Turn it over in your hand and it lies on
# the platter with the other side up. Everything else is as with your own records.
#
# Recordings are read on a worker thread: the first when a disc lands on the platter, the one below the
# needle while a hand still holds the arm, and the next while one plays.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const ReadAhead := preload("res://lib/read_ahead.gd")
const ShowArt := preload("res://lib/show_record_art.gd")

# Measured on the game's record player, in the shelf prop's own frame (Godot axes: y up, -z north).
# The middles of the faces of the four right-hand knobs, left to right.
const BUTTONS := {"previous": Vector3(-0.089, 0.823, 0.181), "play": Vector3(-0.034, 0.823, 0.181), "stop": Vector3(0.0215, 0.823, 0.181), "next": Vector3(0.079, 0.823, 0.181)}
const PLATTER := Vector3(-0.1643, 0.914, -0.0055)   # where a disc sits
const HINGE := Vector3(-0.1298, 0.8955, -0.1723)    # the lid's back edge
const PIVOT := Vector3(0.0681, 0.915, -0.1113)      # the tone arm turns about this
const STYLUS := Vector3(0.0289, 0.915, 0.1072)      # the needle, with the arm at rest
const DECK := Vector3(-0.1315, 0.898, -0.0045)      # the game's player is hollow under its lid: a deck goes here
const DECK_SIZE := Vector2(0.49, 0.34)
const BODY_HEIGHT := 0.098   # the player's body, shelf top to deck
const DISPLAY := Vector3(-0.0075, 0.863, 0.1693)     # the middle of the window in the front panel, a hair in front of the panel
const DISPLAY_SIZE := Vector2(0.183, 0.024)
const STAND := Vector3(0.35, 0.799, -0.06)          # the "now playing" stand, middle of its base
const DEFAULT_ALBUM := "res://music/Blues Sampler"   # what you have with no album of your own (its CREDITS.md)

const GRAB := 0.09                  # how near a hand must be to take something
const LID_OPEN := deg_to_rad(40.0)  # the lid must be up this far to reach the platter
const LID_CLEAR := 0.28             # how solid the smoked acrylic dust cover looks: crystal-clear enough to watch the record spin
const RPM := 33.33
const RECORD_EDGE := 0.145          # needle this far from the spindle: start of the record
const RECORD_LABEL := 0.062         # and this far: the label
const JACKET := 0.315               # the album's side
const SLEEVE := 0.305
const DISC := 0.302
const PANEL := 0.003                # thickness of one panel of the gatefold
const DECIDE := 0.02                # how far a hand on the album's edge moves before it is a pull or a lift
const FREE_AT := 0.85               # how far out of its pocket a thing is when it comes free
const PEEKS := 0.1                  # the share of a sleeve that shows out of the album (3 cm), so you can see which pocket it is in and take it
const SOLID_TO := Layers.HAND_WORLD | Layers.ITEMS | Layers.WORLD   # what a loose record, sleeve or album lands on
const TAKE_AT := 0.75               # how far in a lined-up thing is when a pocket takes it
const COVER_COLOUR := Color(0.95, 0.8, 0.2)
const SLEEVE_COLOUR := Color(0.93, 0.91, 0.86)
const VINYL_COLOUR := Color(0.06, 0.06, 0.07)
const LABEL_COLOURS := [Color(0.95, 0.85, 0.1), Color(0.95, 0.5, 0.65)]
const TURNED := Basis(Vector3.RIGHT, Vector3.DOWN, Vector3.FORWARD)   # a disc with its second side up
const STAND_WIDTH := 0.34
const SHOW_STAND_WIDTH := 0.28      # the speaker is narrower than the shelf
const SHOW_LABEL := 0.1
const SONGS_A_SIDE := 6
const LEAD_IN := 0.5                # seconds from the needle's landing to the first song of the show's record...
const BETWEEN := 1.0                # ...and from one song to the next. Your own files have their own silence
const SHOW_LOUD := -4.0              # decibels: from two big speakers it would be louder than the TV
const SHOW_TITLES := ["The villain's theme", "The wardrobe song", "Ape musical: opening", "Ape musical: finale",
		"The clinic musical", "The house with the red light", "The garbage men", "Mambo for a mean boss",
		"The studio's first tune", "Kids against old folks", "The nanny's song", "The family says good night"]

var app: Node
var shelf: Node3D
var players := []            # what plays the record: one player, heard through the speakers (lib/speaker_feed.gd)
var feed: SpeakerFeed
var readout: Readout         # the track's name, on the front of the player
var click: AudioStreamPlayer3D
var items := []              # {body, kind, half, pocket, slide, pockets, tracks, sides, turned}; containers before their contents
var album: Dictionary
var sleeves := []
var discs := []
var show_album := {}         # the show's record. Empty without its songs
var show_disc := {}
var cover: Node3D            # the album's front panel, hinged on the spine
var cover_open := 0.0        # 0 = shut, PI = lying open flat
var lid: Node3D
var lid_hinge: Hinge
var arm: Node3D
var arm_rest: Transform3D
var swing := 0.0             # how far the arm has swung in toward the record, radians
var swing_first := 0.0       # needle at the start of the record
var swing_last := 0.0        # needle at the label
var on_platter = null        # the disc on the platter
var needle := false          # down on the record
var paused := false
var track := 0               # within the disc on the platter
var stands := []             # the "now playing" stand and the show record's: {body, at, width, props}. The props are back to front
var held := {}               # controller -> {kind: "item" / "slide" / "edge" / "cover" / "arm", ...}: what its hand is doing here
var _lead := 0.0             # a head start for the next thing taken out of a pocket, metres
var _lid_mount: Vector3
var _stop_fade: Tween
var _powered := true
var volume_knob: Knob        # null for a player without one
var _ahead := ReadAhead.new() # the track that is wanted next
var _waiting := false        # the needle is down, and its track hasn't begun yet
var _due := 0.0              # seconds of groove before it may
var _readouts_seen := -1     # the menu's readouts choice, as last looked at


func setup(prop: Node3D, main: Node) -> void:
	app = main
	shelf = prop
	assert(shelf.global_basis.is_equal_approx(Basis.IDENTITY), "record_player: the shelf must not be rotated for now")
	lid = _part("moving record lid")
	lid_hinge = lid.find_children("*", "Hinge", false, false)[0]
	_lid_mount = lid_hinge.body.to_local(_at(HINGE))
	# The lid is a dust cover of smoked clear acrylic: each 5 mm box pane uses CULL_BACK (not double-sided
	# CULL_DISABLED, which would double-stack alpha across both faces of the 5 mm sheet) so you clearly see
	# the record platter, label and tone arm turning underneath.
	var panels: Array[Node] = [lid]
	panels.append_array(lid.find_children("record lid * pane", "MeshInstance3D", false, false))
	for panel: MeshInstance3D in panels:
		for i in panel.mesh.get_surface_count():
			var smoked: BaseMaterial3D = panel.get_active_material(i).duplicate()
			smoked.cull_mode = BaseMaterial3D.CULL_BACK
			smoked.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			smoked.albedo_color = Color(0.46, 0.48, 0.55, LID_CLEAR)
			panel.set_surface_override_material(i, smoked)
	arm = _part("moving tone arm")
	arm_rest = arm.global_transform
	for key: String in BUTTONS:
		PushButton.on(_part("moving record button " + key)).pressed.connect(func(_hand): _pressed(key))
	_speakers()
	_volume_knob()
	click = AudioStreamPlayer3D.new()
	click.stream = load("res://sounds/knob_click.wav")
	add_child(click)
	click.global_position = _at(BUTTONS.play)
	_button_symbols()
	_deck()
	_stand(_at(STAND), STAND_WIDTH)
	_measure_arm()
	var folder := _album_folder()
	_make_album(folder, _discs(folder))
	if Settings.pc_detail:
		load("res://lib/pc_shapes/records.gd").player(self)
	_make_show_album(ShowVoice.find("tv-room/record"))
	_holdables()
	tidy()
	if Settings.pc_detail:
		supply_changed(app.house.appliances_on)
	if FileAccess.file_exists(Media.folder("music") + "/autostart") and not discs.is_empty():
		_leave(discs[0])
		_put_on_platter(discs[0])
		lid_hinge.set_angle(lid_hinge.high)
		swing = swing_first
		_drop_needle()
		_leave(sleeves[0])
		_prop(sleeves[0], stands[0])
		_prop(album, stands[0])


func _at(local: Vector3) -> Vector3:
	return shelf.global_transform * local


func _part(part_name: String) -> Node3D:
	var n := shelf.find_child(part_name, true, false) as Node3D
	assert(n != null, "record_player: the prop has no part called \"%s\"" % part_name)
	return n


func _speakers() -> void:
	var room := shelf.get_parent()
	var spots := []
	for speaker_name in ["speaker left", "speaker right"]:
		var s := room.find_child(speaker_name, true, false) as MeshInstance3D
		if s:
			spots.append(s.global_transform * s.mesh.get_aabb().get_center())
	if spots.is_empty():
		spots.append(_at(PLATTER))
	# Left channel from the left speaker, right from the right. Room-filling: still clear from across the room.
	feed = SpeakerFeed.new("Records", spots, 3.0)
	add_child(feed)
	var p := AudioStreamPlayer.new()
	p.bus = feed.bus
	add_child(p)
	players.append(p)
	players[0].finished.connect(_track_ended)
	feed.source = p
	# The track's name glows in the window of the front panel, over the four buttons: in the panel, not in front of it.
	readout = Readout.new(DISPLAY_SIZE, 18)
	add_child(readout)
	readout.global_position = _at(DISPLAY)
	readout.global_basis = shelf.global_basis


# The volume: the speakers follow the knob smoothly (SpeakerFeed.volume_from). The game's knob is a
# plain disc, so a line on its face shows which way it points (up, as the room starts); the line turns with it.
func _volume_knob() -> void:
	var part := shelf.find_child("moving record knob volume", true, false) as MeshInstance3D
	if part == null:
		return
	volume_knob = part.find_children("*", "Knob", false, false)[0]
	volume_knob.within = 0.045   # it sits just under the lid's front edge: a hand right on it takes it, not the lid (3, _holdables)...
	volume_knob.priority = 4     # ...and a hand a little higher still takes the lid
	volume_knob.turned.connect(func(_way: int): feed.loudness(SpeakerFeed.volume_from(volume_knob)))
	var box := part.mesh.get_aabb()   # its face looks south, +z: the line runs from its middle up to its rim
	var line := MeshInstance3D.new()
	line.mesh = BoxMesh.new()
	line.mesh.size = Vector3(0.0022, box.size.y * 0.42, 0.001)
	line.material_override = _paint(Color(0.16, 0.1, 0.3), null)   # dark, as the buttons' symbols
	part.add_child(line)
	line.position = Vector3(0, box.size.y * 0.24, box.end.z + 0.0004)


# The game's player is an open box. The deck is a slab that sits over its rim like a lid on a tin, a
# touch wider than the box, so there is no slit to see inside through. The whole body is solid to hands.
func _deck() -> void:
	var deck := MeshInstance3D.new()
	deck.name = "record deck"
	deck.mesh = BoxMesh.new()
	deck.mesh.size = Vector3(DECK_SIZE.x + 0.009, 0.008, DECK_SIZE.y + 0.011)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.09, 0.27, 0.31)
	paint.roughness = 1.0
	deck.material_override = paint
	Stuff.whole(deck, "dull_plastic")
	add_child(deck)
	deck.global_position = _at(DECK) - Vector3(0, 0.004, 0)
	app.house.outline(deck)
	var floor_of_deck := StaticBody3D.new()   # so neither a record nor a hand can get inside the player
	floor_of_deck.set_meta("surface", "plastic")
	floor_of_deck.collision_layer = Layers.HAND_WORLD
	floor_of_deck.collision_mask = 0
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	slab.shape.size = Vector3(DECK_SIZE.x + 0.005, BODY_HEIGHT, DECK_SIZE.y + 0.007)
	floor_of_deck.add_child(slab)
	add_child(floor_of_deck)
	floor_of_deck.global_position = _at(DECK) - Vector3(0, BODY_HEIGHT / 2, 0)


# Small dark symbols on the faces of the four working knobs, so you can tell them apart.
func _button_symbols() -> void:
	var dark := _paint(Color(0.16, 0.1, 0.3), null)
	var right := Basis(Vector3.BACK, -PI / 2)   # a triangle pointing right, seen from the room
	var left := Basis(Vector3.BACK, PI / 2)
	# triangles [x, which way], bars [x, width]
	var symbols := {"previous": [[[0.002, left]], [[-0.005, 0.002]]],
			"play": [[[-0.004, right]], [[0.003, 0.002], [0.007, 0.002]]],
			"stop": [[], [[0.0, 0.009]]],
			"next": [[[-0.002, right]], [[0.005, 0.002]]]}
	for key: String in symbols:
		var face := Node3D.new()
		face.name = "sign"
		_part("moving record button " + key).add_child(face)   # it goes in with its button
		face.global_position = _at(BUTTONS[key]) + Vector3(0, 0, 0.0006)
		for tri in symbols[key][0]:
			var arrow := MeshInstance3D.new()
			arrow.mesh = PrismMesh.new()
			arrow.mesh.size = Vector3(0.008, 0.007, 0.001)
			arrow.transform = Transform3D(tri[1], Vector3(tri[0], 0, 0))
			arrow.material_override = dark
			face.add_child(arrow)
		for bar in symbols[key][1]:
			var stroke := MeshInstance3D.new()
			stroke.mesh = BoxMesh.new()
			stroke.mesh.size = Vector3(bar[1], 0.009 if bar[1] > 0.005 else 0.008, 0.001)
			stroke.position.x = bar[0]
			stroke.material_override = dark
			face.add_child(stroke)


# A "now playing" stand: a base, a back to lean on and a lip at the front. Solid, like the room.
func _stand(at: Vector3, width: float) -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.2, 0.5)
	wood.roughness = 1.0
	var stand := StaticBody3D.new()
	stand.set_meta("surface", "wood")
	stand.collision_layer = Layers.HAND_WORLD
	stand.collision_mask = 0
	add_child(stand)
	stand.global_position = at
	stands.append({"body": stand, "at": at, "width": width, "props": []})
	for board in [[Vector3(width, 0.015, 0.11), Vector3(0, 0.0075, 0), 0.0],     # base
				  [Vector3(width, 0.13, 0.008), Vector3(0, 0.075, -0.045), -0.26],  # back, leaning
				  [Vector3(width, 0.03, 0.008), Vector3(0, 0.015, 0.051), 0.0]]:    # lip
		var mesh := MeshInstance3D.new()
		mesh.mesh = BoxMesh.new()
		mesh.mesh.size = board[0]
		mesh.position = board[1]
		mesh.rotation.x = board[2]
		mesh.material_override = wood
		Stuff.whole(mesh, "painted_wood")
		stand.add_child(mesh)
		app.house.outline(mesh)
		var solid := CollisionShape3D.new()
		solid.shape = BoxShape3D.new()
		solid.shape.size = board[0]
		solid.transform = mesh.transform
		stand.add_child(solid)


# Where the arm must be for the needle to sit at the record's edge and at its label.
func _measure_arm() -> void:
	var centre := _flat(_at(PLATTER))
	for i in 500:
		var d := _flat(_stylus(i * 0.002)).distance_to(centre)
		if swing_first == 0.0 and d < RECORD_EDGE:
			swing_first = i * 0.002
		if swing_last == 0.0 and d < RECORD_LABEL:
			swing_last = i * 0.002


# ---------- your music ----------

func _album_folder() -> String:
	var music := Media.folder("music")
	var albums := Array(DirAccess.get_directories_at(music)) if DirAccess.dir_exists_absolute(music) else []
	albums.sort()
	return music + "/" + albums[0] if not albums.is_empty() else DEFAULT_ALBUM


# The tracks of each disc, at most two.
func _discs(folder: String) -> Array:
	var result := []
	var subfolders := Array(DirAccess.get_directories_at(folder))
	subfolders.sort()
	for sub: String in subfolders:
		var tracks := _audio_files(folder + "/" + sub)
		if not tracks.is_empty():
			result.append(tracks)
	if result.is_empty():
		var by_disc := {}
		var numbered := RegEx.create_from_string("^(\\d)-")
		for path: String in _audio_files(folder):
			var m := numbered.search(path.get_file())
			var disc := int(m.get_string(1)) if m else 1
			if not by_disc.has(disc):
				by_disc[disc] = []
			by_disc[disc].append(path)
		var keys := by_disc.keys()
		keys.sort()
		for k in keys:
			result.append(by_disc[k])
	if result.size() > 2:
		push_warning("RECORDS the album has %d discs; the gatefold holds two" % result.size())
		result.resize(2)
	Media.detail("RECORDS %s: %s tracks" % [folder.get_file(), "+".join(result.map(func(t): return str(t.size())))])
	return result


func _audio_files(folder: String) -> Array:
	# In an exported app the default album's tracks are imported resources, which only ResourceLoader lists by name.
	var files := Array(ResourceLoader.list_directory(folder) if folder.begins_with("res://") else DirAccess.get_files_at(folder)).filter(func(f): return f.get_extension().to_lower() in Media.AUDIO_EXTENSIONS)
	files.sort()
	return files.map(func(f): return folder + "/" + f)


func _picture(folder: String, picture_name: String) -> Texture2D:
	for extension in ["jpg", "jpeg", "png", "webp"]:
		var texture := Media.picture("%s/%s.%s" % [folder, picture_name, extension])
		if texture:
			return texture
	return null


# ---------- the album, sleeves and discs ----------

func _make_album(folder: String, disc_tracks: Array) -> void:
	# Its body is the back panel; the front cover is a second panel hinged on the spine (the -x edge).
	album = _item("album", "jacket", JACKET, PANEL, [_picture(folder, "inside-right"), _picture(folder, "back")], COVER_COLOUR)
	cover = Node3D.new()
	cover.position = Vector3(-JACKET / 2.0, PANEL / 2.0 + 0.0002, 0)
	album.body.add_child(cover)
	_slab(cover, "jacket", JACKET, PANEL, [_picture(folder, "front"), _picture(folder, "inside-left")], COVER_COLOUR,
			Vector3(JACKET / 2.0, PANEL / 2.0, 0))
	album.pockets = [_pocket(album, cover, Vector3(JACKET / 2.0, PANEL / 2.0, 0), "sleeve", PEEKS), _pocket(album, album.body, Vector3.ZERO, "sleeve", PEEKS)]
	for i in disc_tracks.size():
		var n := i + 1
		var sleeve := _item("sleeve %d" % n, "sleeve", SLEEVE, 0.002,
				[_picture(folder, "sleeve%d-a" % n), _picture(folder, "sleeve%d-b" % n)], SLEEVE_COLOUR)
		sleeve.pockets = [_pocket(sleeve, sleeve.body, Vector3.ZERO, "disc")]
		sleeves.append(sleeve)
		var label := _picture(folder, "disc%d" % n)
		var disc := _item("disc %d" % n, "disc", DISC, 0.0012, [label, label], LABEL_COLOURS[i])
		disc.tracks = disc_tracks[i]
		discs.append(disc)


# The show's record in its sleeve, on a stand on top of the right speaker. `songs` is number -> path.
func _make_show_album(songs: Dictionary) -> void:
	if songs.is_empty():
		return
	var sides := [[], []]
	for number: int in songs:
		sides[0 if number <= SONGS_A_SIDE else 1].append(songs[number])
	for i in 2:
		if sides[i].is_empty():   # cut from too few episodes: both sides are the same
			sides[i] = sides[1 - i]
	show_album = _item("show tunes", "jacket", JACKET, PANEL, [ShowArt.front(), ShowArt.back()], ShowArt.GROUND)
	show_album.pockets = [_pocket(show_album, show_album.body, Vector3.ZERO, "disc", PEEKS)]
	show_disc = _item("show tunes disc", "disc", DISC, 0.0012, [ShowArt.label(1), ShowArt.label(2)], ShowArt.PAPER)
	for face: MeshInstance3D in show_disc.body.find_children("*", "MeshInstance3D", false, false):
		if face.mesh is PlaneMesh:   # these pictures are of the label alone
			face.mesh.size = Vector2.ONE * SHOW_LABEL
	show_disc.sides = sides
	show_disc.tracks = sides[0]
	var speaker := shelf.get_parent().find_child("speaker right", true, false) as MeshInstance3D
	if speaker:
		var box := speaker.global_transform * speaker.mesh.get_aabb()
		_stand(Vector3(box.get_center().x, box.end.y, box.get_center().z), SHOW_STAND_WIDTH)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/records.gd").show_album(self)


# One flat thing you can hold: a square jacket or sleeve, or a round disc, lying in its own x-z plane.
func _item(item_name: String, kind: String, size: float, thick: float, pictures: Array, colour: Color) -> Dictionary:
	var body := RigidBody3D.new()
	body.name = item_name
	body.collision_mask = SOLID_TO
	body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	body.freeze = true
	body.continuous_cd = true
	body.mass = 0.15
	var shape := CollisionShape3D.new()
	if kind == "disc":
		shape.shape = CylinderShape3D.new()
		shape.shape.radius = size / 2.0
		shape.shape.height = 0.006
	else:
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(size, 0.006, size)
	body.add_child(shape)
	_slab(body, kind, size, thick, pictures, colour, Vector3.ZERO)
	add_child(body)
	var carried := Carried.new()
	carried.kind = Matter.KINDS.plastic if kind == "disc" else Matter.KINDS.paper
	carried.box = AABB(Vector3(-size / 2.0, -0.003, -size / 2.0), Vector3(size, 0.006, size))
	carried.within = GRAB
	body.add_child(carried)
	body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC   # in a pocket or on the stand it is moved by this script
	var item := {"body": body, "kind": kind, "half": size / 2.0, "pocket": null, "slide": 0.0, "pockets": [], "tracks": [], "sides": [], "turned": false, "carried": carried, "slider": null, "window": false}
	items.append(item)
	_item_holdables(item)
	return item


# The look of a flat thing: an ink outline, and a picture (or plain colour) on each side.
func _slab(parent: Node3D, kind: String, size: float, thick: float, pictures: Array, colour: Color, at: Vector3) -> void:
	var hull := MeshInstance3D.new()
	if kind == "disc":
		hull.mesh = _cylinder(size / 2.0, thick)
	else:
		hull.mesh = BoxMesh.new()
		hull.mesh.size = Vector3(size, thick, size)
	hull.position = at
	parent.add_child(hull)
	app.house.outline(hull)
	hull.material_override = _paint(VINYL_COLOUR if kind == "disc" else colour, null)
	for i in 2:
		var height := thick / 2.0 + 0.0002 if i == 0 else -thick / 2.0 - 0.0002
		var face := MeshInstance3D.new()
		if kind == "disc" and pictures[i] == null:   # no label picture: a plain round label
			face.mesh = _cylinder(0.05, 0.0002)
		else:
			face.mesh = PlaneMesh.new()
			face.mesh.size = Vector2(size, size)
			face.rotation.z = 0.0 if i == 0 else PI
		face.position = at + Vector3(0, height, 0)
		face.material_override = _paint(colour, pictures[i], kind == "disc")
		parent.add_child(face)


func _cylinder(radius: float, height: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 48
	c.rings = 1
	return c


func _paint(colour: Color, picture: Texture2D, see_through := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 1.0
	if picture:
		mat.albedo_texture = picture
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if see_through:   # a disc label is transparent outside its circle
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold = 0.5
	else:
		mat.albedo_color = colour
	return mat


# A pocket holds one thing of a kind. The thing lies at `rest` in the frame's space and slides out along +x.
# `peek` is the share of it that shows when it is all the way in.
func _pocket(owner_item: Dictionary, frame: Node3D, rest: Vector3, takes: String, peek := 0.0) -> Dictionary:
	return {"owner": owner_item, "frame": frame, "rest": rest, "takes": takes, "peek": peek, "item": null}


# Everything back where it started: discs in their sleeves, sleeves in the album, album on the shelf, lid shut.
func tidy() -> void:
	if volume_knob:   # the volume back where it was
		volume_knob.turn_to(0.0)
		feed.loudness(0.0)
	_lift_needle()
	held.clear()
	on_platter = null
	for stand: Dictionary in stands:
		stand.props.clear()
	swing = 0.0
	cover_open = 0.0
	for it: Dictionary in items:
		_leave(it)
		it.body.gravity_scale = 1.0
		it.turned = false
	album.body.freeze = true   # its place is on the stand, at hand height: down in the shelf it was hard to reach and to take
	stands[0].props.append(album)
	for i in discs.size():
		_enter(sleeves[i], album.pockets[i], PEEKS)
		_enter(discs[i], sleeves[i].pockets[0], 0.0)
	if show_album:
		show_album.body.freeze = true
		stands[-1].props.append(show_album)
		_enter(show_disc, show_album.pockets[0], PEEKS)
	_restack()
	_place_parts()


func _enter(it: Dictionary, pocket: Dictionary, slide: float) -> void:
	it.pocket = pocket
	pocket.item = it
	it.slide = slide
	it.body.freeze = true
	it.body.collision_layer = 0
	it.body.collision_mask = 0   # in a pocket it touches nothing: where it peeks out, it would block the very album it is in


func _leave(it: Dictionary) -> void:   # out of its pocket, loose where it is
	if it.pocket != null:
		it.pocket.item = null
	it.pocket = null
	it.body.visible = true
	it.body.collision_layer = Layers.ITEMS
	it.body.collision_mask = SOLID_TO


# Prop a thing on a stand, leaning back, in front of whatever is there already.
func _prop(it: Dictionary, stand: Dictionary) -> void:
	_off_stand(it)
	stand.props.append(it)
	it.body.freeze = true
	if is_same(it, album):
		cover_open = 0.0
	_restack()
	click.play()


func _off_stand(it: Dictionary) -> void:
	for stand: Dictionary in stands:
		stand.props = stand.props.filter(func(o): return not is_same(o, it))


func _restack() -> void:
	var lean := Basis(Vector3.RIGHT, Vector3(0, sin(0.26), cos(0.26)), Vector3(0, -cos(0.26), sin(0.26)))   # picture toward the room, top leaning back
	for stand: Dictionary in stands:
		var z := -0.022   # clear of the board behind, for a thin sleeve too
		for it: Dictionary in stand.props:
			var thick := 0.012 if is_same(it, album) else 0.004
			z += thick / 2.0
			it.body.global_transform = Transform3D(lean, stand.at + Vector3(0, 0.016, z) - lean.z * it.half)
			z += thick / 2.0


func _put_on_platter(disc: Dictionary) -> void:
	on_platter = disc
	disc.turned = disc.body.global_basis.y.y < 0.0
	if disc.sides:
		disc.tracks = disc.sides[1 if disc.turned else 0]
	if disc.tracks:
		_ahead.want(disc.tracks[0])
	disc.carried.priority = 5      # it is taken before the arm above it, but only from right on it
	disc.carried.within = 0.035
	disc.body.collision_layer = 0   # nothing bumps it there: the lid's shell closes over it
	disc.body.freeze = true
	disc.body.global_transform = Transform3D(TURNED if disc.turned else Basis.IDENTITY, _at(PLATTER))
	click.play()


# ---------- the needle and the music ----------

# The needle stays in its groove. Even a brief interruption needs another press
# of Play, which resumes the same recording without opening the file again.
func supply_changed(powered: bool) -> void:
	_powered = powered
	if powered:
		return
	readout.text = ""
	if needle:
		paused = true
		for p: AudioStreamPlayer in players:
			p.stream_paused = true
	elif _stop_fade and _stop_fade.is_running():
		_stop_fade.kill()
		_stop_players()


func _stylus(s: float) -> Vector3:
	return _at(PIVOT) + Basis(Vector3.UP, -s) * (STYLUS - PIVOT)


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _drop_needle() -> void:
	if on_platter == null or on_platter.tracks.is_empty():
		return
	needle = true
	Sounds.play("needle_drop", _stylus(swing), -9.0)
	swing = clampf(swing, swing_first, swing_last)
	track = _track_below()
	if _powered:
		_play()
	else:
		paused = true   # a hand can still lower the arm onto a stationary disc


func _track_below() -> int:   # the track that the needle is over
	var count: int = on_platter.tracks.size()
	return clampi(int((swing - swing_first) / (swing_last - swing_first) * count), 0, count - 1)


func _lift_needle() -> void:
	if needle:
		print("RECORDS needle up")
	needle = false
	paused = false
	_waiting = false
	readout.text = ""
	if _stop_fade and _stop_fade.is_running():
		return
	_stop_fade = null
	for p: AudioStreamPlayer in players:
		if p.playing and not p.stream_paused:
			if _stop_fade == null:
				_stop_fade = create_tween().set_parallel()
			_stop_fade.tween_property(p, "volume_db", -60.0, 0.045)
		else:
			p.stop()
	if _stop_fade:
		_stop_fade.chain().tween_callback(_stop_players)


func _stop_players() -> void:
	for p: AudioStreamPlayer in players:
		p.stop()


# The track below the needle, after so many seconds of empty groove on the show's record.
func _play(groove := LEAD_IN) -> void:
	paused = false
	if _stop_fade:
		_stop_fade.kill()
	_stop_players()
	_ahead.want(on_platter.tracks[track])
	_due = groove if is_same(on_platter, show_disc) else 0.0
	_waiting = true
	_show_title()
	_start(0.0)


# It begins as soon as it is read, and not before the groove has gone by.
func _start(dt: float) -> void:
	_due -= dt
	if _due > 0.0 or not _ahead.done():
		return
	_waiting = false
	if _ahead.stream == null:   # a broken file: on to the next one
		_track_ended()
		return
	for p: AudioStreamPlayer in players:
		p.volume_db = SHOW_LOUD if is_same(on_platter, show_disc) else 0.0
		p.stream = _ahead.stream
		p.stream_paused = false
		p.play()
	feed.wake()
	if is_same(on_platter, show_disc):
		ShowVoice.hush(_at(PLATTER))   # the telephone doesn't talk on through its first words
	Media.detail("RECORDS playing %s" % on_platter.tracks[track].get_file())
	if track + 1 < on_platter.tracks.size():
		_ahead.want(on_platter.tracks[track + 1])


func _show_title() -> void:
	var path: String = on_platter.tracks[track]
	# "1-first.mp3", "03 Second Song.ogg": the display drops the numbering and says which track it is.
	var title := RegEx.create_from_string("^[\\d\\s._-]*").sub(path.get_file().get_basename(), "").replace("_", " ")
	var number := int(path.get_file())
	if is_same(on_platter, show_disc) and number <= SHOW_TITLES.size():   # its files are only numbered
		title = SHOW_TITLES[number - 1]
	readout.text = "%d %s" % [track + 1, title]


func _exit_tree() -> void:
	_ahead.let_go()


func _track_ended() -> void:   # the next track, or the end of the disc
	if not needle or paused or not _powered:
		return
	track += 1
	if track >= on_platter.tracks.size():
		_lift_needle()
	else:
		_play(BETWEEN)


# ---------- hands ----------

func _reach(it: Dictionary, p: Vector3) -> float:   # how far a point is from a flat item
	var local: Vector3 = it.body.global_transform.affine_inverse() * p
	var on := Vector3(clampf(local.x, -it.half, it.half), 0.0, clampf(local.z, -it.half, it.half))
	return local.distance_to(on)


# How far a point is from the part of a thing that shows out of its pocket (it slides out along its own +x).
func _showing_reach(it: Dictionary, p: Vector3) -> float:
	var shows: float = maxf(it.slide * it.half * 2.0 - (it.pocket.owner.half - it.half), 0.0)
	var local: Vector3 = it.body.global_transform.affine_inverse() * p
	var on := Vector3(clampf(local.x, it.half - shows, it.half), 0.0, clampf(local.z, -it.half, it.half))
	return local.distance_to(on)


func _to_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
	return p.distance_to(a + (b - a) * clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0))


func _to_edge(frame: Node3D, x: float, p: Vector3) -> float:   # how far a point is from a panel's edge at local x
	var f := frame.global_transform
	return _to_segment(p, f * Vector3(x, 0, -JACKET / 2.0), f * Vector3(x, 0, JACKET / 2.0))


func _in_hand(kind: String, item = null) -> bool:
	return held.values().any(func(h): return h.kind == kind and (item == null or is_same(h.item, item)))


func _along(pocket: Dictionary, c: XRController3D) -> float:   # where the hand is along a pocket's slide
	return (pocket.frame.global_transform.affine_inverse() * c.global_position).x


func _lid_up() -> bool:
	return lid_hinge.angle() > LID_OPEN


# Everything a hand can take here. Where several are in reach, the Grabber takes the highest priority:
# the disc on the platter, the tone arm, the lid, things in pockets and the album's opening edge, then
# whatever loose thing is nearest.
func _holdables() -> void:
	lid_hinge.priority = 3
	lid_hinge.within = GRAB
	lid_hinge.shut_within = deg_to_rad(10.0)
	lid_hinge.shut.connect(func(): Sounds.play("record_lid_down", lid.global_position, -7.0))
	var arm_grip := _grip(arm, 4, _arm_reach, func(c: XRController3D) -> bool:
		return _lid_up() and Hands.reach(c, _arm_reach) <= 0.02)
	arm_grip.taken.connect(func(c: XRController3D):
		_lift_needle()
		held[c] = {"kind": "arm", "offset": _arm_hand(c) + swing})
	# The front cover's free edge, while the other hand holds the album or it lies open.
	var edge := _grip(cover, 2, func(p: Vector3) -> float: return _to_edge(cover, JACKET, p),
			func(_c: XRController3D) -> bool: return (_in_hand("item", album) or cover_open > 0.5) and not _in_hand("edge") and not _in_hand("cover"))
	edge.taken.connect(_edge_taken)


func _arm_reach(p: Vector3) -> float:
	return _to_segment(p, _at(PIVOT), _stylus(swing))


func _item_holdables(it: Dictionary) -> void:
	var carried: Carried = it.carried
	# Give the arm priority only directly on it. The rest of the exposed rim is grabbable.
	carried.allowed = func(c: XRController3D) -> bool:
		return it.pocket == null and (not is_same(it, on_platter) or (_lid_up() and Hands.reach(c, _arm_reach) > 0.02))
	carried.taken.connect(_item_taken.bind(it))
	carried.released.connect(_item_released.bind(it))
	carried.hit.connect(func(_by: Node3D, _where: Vector3, _how_fast: float): _off_stand(it))   # something thrown knocked it off
	it.slider = _grip(it.body, 2, _slider_reach.bind(it),
			func(_c: XRController3D) -> bool: return it.pocket != null and it.pocket.owner.body.visible and not _in_hand("slide", it))
	it.slider.taken.connect(_slider_taken.bind(it))


# A plain Holdable on `part`, with this script's own reach and rule.
func _grip(part: Node3D, priority: int, reach: Callable, allowed: Callable) -> Holdable:
	var grip := Holdable.new()
	grip.part = part
	grip.priority = priority
	grip.within = GRAB
	grip.measure = reach
	grip.allowed = allowed
	part.add_child(grip)
	grip.released.connect(_grip_released)
	return grip


# Where a thing in a pocket can be taken: where it peeks out, and at the pocket's opening when that
# is offered (the back pocket of the album lying open, or a sleeve the other hand holds).
func _slider_reach(p: Vector3, it: Dictionary) -> float:
	if it.pocket == null:
		return INF
	var owner: Dictionary = it.pocket.owner
	# A sleeve at rest peeks out of the album. With the album in the other hand, that edge is the cover's
	# (pull it or lift it); standing on its stand, the sleeve can be taken by what shows.
	var peeks := 0.05 + (PEEKS if is_same(owner, album) and _in_hand("item", album) else 0.0)
	var d := _showing_reach(it, p) if it.body.visible and it.slide > peeks else INF
	if is_same(owner, album):
		if is_same(it.pocket, album.pockets[1]) and cover_open > 0.5:
			d = minf(d, _to_edge(album.body, JACKET / 2.0, p))
	elif _in_hand("item", owner):
		d = minf(d, _to_edge(owner.body, owner.half, p))
	return d


func _slider_taken(c: XRController3D, it: Dictionary) -> void:
	held[c] = {"kind": "slide", "item": it, "ref": _along(it.pocket, c) - it.slide * it.half * 2.0 - _lead}
	_lead = 0.0
	Hands.buzz(c, 0.3, 0.04)


# The cover's edge: which sleeve would a pull take out? Shut, both pockets open here, and the side of
# the album the hand is on picks one. Lying open, this edge is the front pocket's.
func _edge_taken(c: XRController3D) -> void:
	var choice = album.pockets[0].item
	if cover_open <= 0.5:
		var above: bool = (album.body.global_transform.affine_inverse() * c.global_position).y > PANEL
		choice = album.pockets[0 if above else 1].item
		if choice == null:
			choice = album.pockets[1 if above else 0].item
	held[c] = {"kind": "edge", "start": cover.global_transform.affine_inverse() * c.global_position, "choice": choice}


# A loose thing is in the hand (lib/interact/carried.gd carries it). It passes only through a sleeve
# or album with an empty pocket for it.
func _item_taken(c: XRController3D, it: Dictionary) -> void:
	var clear_of_platter := true
	for other: XRController3D in held.keys():   # passed from the other hand
		if held[other].kind == "item" and is_same(held[other].item, it):
			clear_of_platter = held[other].clear_of_platter
			held.erase(other)
	var from_platter := is_same(it, on_platter)
	if from_platter:
		_lift_needle()
		on_platter = null
		print("RECORDS disc taken off the platter")
	it.carried.priority = 0
	it.carried.within = GRAB
	it.body.collision_layer = Layers.ITEMS
	for stand: Dictionary in stands:
		it.body.add_collision_exception_with(stand.body)   # in the hand it is going onto the stand or coming off it: it never catches on its lip
		if stand.props.any(func(o): return is_same(o, it)):
			_off_stand(it)
			_restack()
	for other: Dictionary in items:
		if is_same(other, it):
			continue
		if other.pockets.any(func(k): return k.item == null and k.takes == it.kind):
			it.body.add_collision_exception_with(other.body)
		else:
			it.body.remove_collision_exception_with(other.body)
	held[c] = {"kind": "item", "item": it, "clear_of_platter": clear_of_platter and not from_platter}


func _item_released(c: XRController3D, it: Dictionary) -> void:
	held.erase(c)
	if it.pocket != null:   # a pocket took it
		return
	var at: Vector3 = it.body.global_position
	var platter := _at(PLATTER)
	if it.kind == "disc" and on_platter == null and _lid_up() and _flat(at - platter).length() < 0.09 and absf(at.y - platter.y) < 0.12:
		_put_on_platter(it)
		return
	for stand: Dictionary in stands:
		if at.distance_to(stand.at + Vector3(0, 0.17, 0)) < 0.2:   # let go at a stand: propped on it
			_prop(it, stand)
			return
	for stand: Dictionary in stands:
		it.body.remove_collision_exception_with(stand.body)
	for other: Dictionary in items:   # dropped or tossed: it keeps the speed and spin the hand gave it
		it.body.remove_collision_exception_with(other.body)


func _grip_released(c: XRController3D) -> void:
	if not held.has(c):
		return
	var h: Dictionary = held[c]
	held.erase(c)
	match h.kind:
		"arm":
			if swing > swing_first - 0.04:
				_drop_needle()
		"cover":   # nearly shut or nearly flat: all the way
			if cover_open < 0.3 or cover_open > PI - 0.3:
				cover_open = 0.0 if cover_open < 0.3 else PI
				click.play()
		"slide":
			if h.item.slide < PEEKS + 0.05:   # as good as in: all the way in
				h.item.slide = h.item.pocket.peek
				click.play()


func _arm_hand(c: XRController3D) -> float:   # the hand's angle about the arm's pivot
	var pivot := _at(PIVOT)
	return atan2(c.global_position.x - pivot.x, c.global_position.z - pivot.z)


func _cover_hand(c: XRController3D) -> float:   # the hand's angle about the album's spine
	var l: Vector3 = album.body.global_transform.affine_inverse() * c.global_position
	return atan2(l.y - cover.position.y, l.x - cover.position.x)


# A loose thing lined up with an empty pocket's opening (flat to it, level with it, part-way in) is
# taken by the pocket: from then on it slides.
func _offer(c: XRController3D, it: Dictionary) -> void:
	for box: Dictionary in items:
		if is_same(box, it) or box.pocket != null or not box.body.visible:
			continue
		for pocket: Dictionary in box.pockets:
			if pocket.item != null or pocket.takes != it.kind:
				continue
			var frame: Transform3D = pocket.frame.global_transform
			var l: Vector3 = frame.affine_inverse() * it.body.global_position - pocket.rest
			var out: float = l.x / (it.half * 2.0)
			if out > 0.3 and out < TAKE_AT and absf(l.y) < 0.04 and absf(l.z) < 0.05 and absf(frame.basis.y.dot(it.body.global_basis.y)) > 0.8:
				it.turned = frame.basis.y.dot(it.body.global_basis.y) < 0.0
				_enter(it, pocket, out)
				app.grabber.take(c, it.slider)
				return


# Each part is moved only if it is not where it should be already: moving a body, even to where it is,
# tells the physics and every part on it, and most frames nothing here moves at all.
func _place_parts() -> void:
	var pivot := _at(PIVOT)
	var lift := Vector3(0, 0.0 if needle else 0.006 * minf(swing / 0.05, 1.0), 0)   # off the record the arm rides a little higher
	var arm_at := Transform3D(Basis(Vector3.UP, -swing), pivot + lift) * Transform3D(Basis.IDENTITY, -pivot) * arm_rest
	if not arm.global_transform.is_equal_approx(arm_at):
		arm.global_transform = arm_at
	if cover.rotation.z != cover_open:
		cover.rotation.z = cover_open
	for it: Dictionary in items:   # things in pockets follow their pocket; containers come first in the list
		if it.pocket != null:
			var bag: Dictionary = it.pocket.owner   # on the PC a sleeve has a window: a disc shows there once its sleeve is out of the album
			it.body.visible = bag.body.visible and (it.slide > 0.01 or bag.window and (bag.pocket == null or bag.slide > 0.3))
			var at: Transform3D = it.pocket.frame.global_transform * Transform3D(TURNED if it.turned else Basis.IDENTITY, it.pocket.rest + Vector3(it.slide * it.half * 2.0, 0, 0))
			if not it.body.global_transform.is_equal_approx(at):
				it.body.global_transform = at


func _process(dt: float) -> void:
	for c: XRController3D in held.keys():
		if held.has(c):
			_handle(c, held[c])
	if _waiting and not paused:
		_start(dt)
	if needle and not paused:
		var length: float = 0.0 if _waiting else players[0].stream.get_length()
		var done: float = track + (players[0].get_playback_position() / length if length > 0.0 else 0.0)
		swing = lerpf(swing_first, swing_last, done / on_platter.tracks.size())
		on_platter.body.rotate_y(-dt * TAU * RPM / 60.0)
	elif not needle and not _in_hand("arm"):
		swing = move_toward(swing, 0.0, dt * 1.5)   # let go off the record: back to its rest
	_place_parts()
	if players[0].playing and not players[0].stream_paused:
		feed.wake()   # wake does nothing while it is awake
	var chosen: int = app.settings.chosen.get("readouts", -1)   # by its place in the menu's list: finding it by name every frame cost more
	if chosen != _readouts_seen:
		_readouts_seen = chosen
		readout.shown = app.settings.value("readouts") in ["both", "records"]


func _physics_process(_dt: float) -> void:
	# Correct only appreciable joint drift after a hard pull. Preserve the angle and its angular momentum.
	var body := lid_hinge.body
	var correction := _at(HINGE) - body.to_global(_lid_mount)
	if correction.length_squared() > 0.000064:
		body.global_position += correction


# One of the four buttons on the front was pushed home (lib/interact/push_button.gd).
func _pressed(key: String) -> void:
	click.play()
	if not _powered:
		return
	match key:
		"play":   # playing: pause or carry on. Not playing: the arm goes to the start of the record by itself
			if needle and paused and not players[0].stream_paused:
				_play()   # the needle was lowered by hand while the power was out
			elif needle:
				paused = not paused
				for p: AudioStreamPlayer in players:
					p.stream_paused = paused
				if not paused:
					feed.wake()
					if readout.text.is_empty():
						_show_title()
			elif on_platter and not _in_hand("arm"):
				swing = swing_first
				_drop_needle()
		"stop":
			if needle:
				_lift_needle()
		_:
			if needle:
				track = clampi(track + (-1 if key == "previous" else 1), 0, on_platter.tracks.size() - 1)
				_play()


# What a hand that holds something here does this frame.
func _handle(c: XRController3D, h: Dictionary) -> void:
	match h.kind:
		"item":
			var loose: Dictionary = h.item
			var at: Vector3 = loose.body.global_position
			var platter := _at(PLATTER)
			if not h.clear_of_platter and at.distance_to(platter) > 0.085:
				h.clear_of_platter = true
			# After lifting a disc, let it leave the spindle before it can snap back on. Otherwise
			# the same squeeze can pick it up and immediately drop it every frame.
			if loose.kind == "disc" and h.clear_of_platter and on_platter == null and _lid_up() and _flat(at - platter).length() < 0.03 and absf(at.y - platter.y) < 0.05 and absf(loose.body.global_basis.y.y) > 0.9:
				Hands.buzz(c, 0.5, 0.06)
				app.grabber.release(c)
			else:
				_offer(c, loose)
		"slide":
			var it: Dictionary = h.item
			it.slide = clampf((_along(it.pocket, c) - h.ref) / (it.half * 2.0), 0.0, 1.0)
			if it.slide > FREE_AT:   # clear of the pocket: it is in your hand
				_place_parts()
				_leave(it)
				app.grabber.take(c, it.carried)
		"edge":   # which way is the hand going: out along the cover (a sleeve) or up off it (the cover)?
			var d: Vector3 = cover.global_transform.affine_inverse() * c.global_position - h.start
			if h.choice != null and d.x > DECIDE and d.x > absf(d.y):
				_lead = DECIDE
				app.grabber.take(c, h.choice.slider)
			elif absf(d.y) > DECIDE or d.x < -DECIDE:
				held[c] = {"kind": "cover", "offset": _cover_hand(c) - cover_open}
		"cover":
			cover_open = clampf(_cover_hand(c) - h.offset, 0.0, PI)
		"arm":
			swing = clampf(h.offset - _arm_hand(c), 0.0, swing_last + 0.05)
			if on_platter and on_platter.tracks and swing > swing_first:
				_ahead.want(on_platter.tracks[_track_below()])
