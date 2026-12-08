# Behaviour "phone": the TV room's desk phone, which plays show clips cut from your own episodes.
#
# The prop needs these split parts (see rooms/tv-room/spec.json):
#   "moving phone handset"   the handset in its cradle
#   "phone keypad"           the panel the keys are drawn on (textures/phone_keypad.png, made by
#                            tools/draw_keypad.py). It faces west in the prop's frame, tilted up.
#
# How it feels: lift the handset and you hear the next clip in turn, from the handset, or a dial tone if
# you have no clips. It is faint until the handset is at your ear. A curly cord joins the handset to
# the phone and stretches as far as you carry it. Press a key and you hear that clip instead: 1 is the first, 0 the tenth. Put the
# handset back on its cradle to hang up. Pressing a key also picks up, like a speakerphone.
# The handset is a loose part (lib/interact/carried.gd): dropped on the floor, the call goes on.
#
# Clips are clips/tv-room/phone/<slot>.ogg in your media folder (lib/media.gd), cut by
# "python tools/media.py clips" from the cues in rooms/tv-room/clips.json. A slot you don't have gives the
# dial tone. A file named "autostart" in that folder picks up at launch, for testing without the headset.
extends Node3D

const CLIPS := "clips/tv-room/phone"
const KEYS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "star", "0", "hash"]   # as laid out, row by row
# The keypad panel, measured in the prop's own frame (metres): its top corners as you face it, a bottom
# corner, and the way the keys face. The picture's 3 by 4 grid fills this exactly.
const TOP_LEFT := Vector3(-0.1159, 0.5703, 0.0365)
const TOP_RIGHT := Vector3(-0.1159, 0.5703, 0.1223)
const BOTTOM_LEFT := Vector3(-0.1995, 0.5087, 0.0365)
const FACING := Vector3(-0.592, 0.806, 0.0)
const KEY_RADIUS := 0.012                 # keys are 2.6 to 2.9 cm apart
const DIAL_DELAY := 0.4                   # seconds between a key's tone and its clip
const EAR := 0.12                         # metres from the middle of your head: the voice is at full loudness this near,
                                          # a quarter as loud at twice as far, and next to nothing at arm's length
# The cord's two ends, in the prop's own frame: the free end of the stub of cord the game's phone has,
# and the end of the handset over it.
const CORD_STUB := Vector3(-0.036, 0.492, 0.200)
const CORD_HANDSET := Vector3(-0.050, 0.535, 0.205)

var app: Node
var handset: Node3D
var keys: TouchPoints
var slots := {}                           # slot number -> clip file
var next_slot := 0                        # index into the sorted slot numbers, for picking up
var off_hook := false
var voice: AudioStreamPlayer3D            # clips and the dial tone, from the handset
var beep: AudioStreamPlayer3D             # key tones and the cradle's clunk


func setup(prop: Node3D, main: Node) -> void:
	app = main
	handset = _part(prop, "moving phone handset")
	var keypad := _part(prop, "phone keypad") as MeshInstance3D
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_texture = load("res://textures/phone_keypad.png")
	# The build lays a picture over the whole part as seen from the side, and this part is a slab: its
	# lower end would get the bottom row of keys. Stretched by this much, the picture ends where the
	# slab's sloping top does, and the end shows the picture's dark edge.
	var whole := keypad.mesh.get_aabb().size.y / (TOP_LEFT.y - BOTTOM_LEFT.y)
	paint.uv1_scale = Vector3(-1, whole, 1)   # -1: pictures are laid as seen from the east; this one is seen from the west
	paint.uv1_offset = Vector3(1, 0, 0)
	paint.texture_repeat = false
	keypad.material_override = paint
	var spots := {}
	for i in KEYS.size():
		var across := (i % 3 + 0.5) / 3.0
		var down := (floori(i / 3.0) + 0.5) / 4.0
		var local := TOP_LEFT + (TOP_RIGHT - TOP_LEFT) * across + (BOTTOM_LEFT - TOP_LEFT) * down
		spots[KEYS[i]] = prop.to_global(local + FACING * 0.004)
	keys = TouchPoints.new(spots, KEY_RADIUS)
	var loose: Carried = handset.get_meta("carried")
	loose.taken.connect(func(_hand):
		if not off_hook:
			_pick_up())
	loose.put_back.connect(_hang_up)
	voice = _player()
	voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
	voice.unit_size = EAR
	voice.max_db = 0.0
	beep = _player()
	var cord := Cord.new()
	add_child(cord)
	cord.join(prop, CORD_STUB, handset, handset.to_local(prop.to_global(CORD_HANDSET)), Matter.colour_of(handset as MeshInstance3D).darkened(0.55))
	app.house.outline(cord)
	_scan(Media.folder(CLIPS))
	if FileAccess.file_exists(Media.folder(CLIPS) + "/autostart"):
		_pick_up()


func _part(prop: Node3D, part_name: String) -> Node3D:
	var n := prop.find_child(part_name, true, false) as Node3D
	assert(n != null, "phone: the prop has no part called \"%s\"" % part_name)
	return n


func _player() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	handset.add_child(p)
	return p


func _scan(folder: String) -> void:
	if DirAccess.dir_exists_absolute(folder):
		for f in DirAccess.get_files_at(folder):
			if f.get_extension() == "ogg" and f.get_basename().is_valid_int():
				slots[int(f.get_basename())] = folder + "/" + f
	Media.detail("PHONE found %d clips in %s" % [slots.size(), folder])


func _process(_delta: float) -> void:
	for key: String in keys.poll(app.hands):
		_press(key)


func _pick_up() -> void:
	off_hook = true
	_clunk()
	var numbers := slots.keys()
	numbers.sort()
	if numbers.is_empty():
		_play(0)
		return
	_play(numbers[next_slot % numbers.size()])
	next_slot += 1


func _hang_up() -> void:
	off_hook = false
	voice.stop()
	_clunk()


func _press(key: String) -> void:
	beep.stream = load("res://sounds/key_%s.wav" % key)
	beep.play()
	off_hook = true
	if key.is_valid_int():
		var slot := 10 if key == "0" else int(key)
		voice.stop()
		get_tree().create_timer(DIAL_DELAY).timeout.connect(_dialled.bind(slot))


func _dialled(slot: int) -> void:
	if off_hook:
		_play(slot)


# A clip by slot number, or the dial tone if there's no such clip.
func _play(slot: int) -> void:
	if slots.has(slot):
		voice.stream = Media.audio(slots[slot])
		print("PHONE playing slot %d" % slot)
	else:
		var tone: AudioStreamWAV = load("res://sounds/dial_tone.wav")
		tone.loop_mode = AudioStreamWAV.LOOP_FORWARD
		tone.loop_end = int(tone.get_length() * tone.mix_rate)
		voice.stream = tone
		print("PHONE dial tone")
	voice.play()


func _clunk() -> void:
	beep.stream = load("res://sounds/knob_chunk.wav")
	beep.play()


# "Tidy the room" in the settings: hang up.
func tidy() -> void:
	if off_hook:
		_hang_up()
