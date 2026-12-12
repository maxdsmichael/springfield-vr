# Behaviour "phone": TV-room desk phone & kitchen wall phone, playing curated show clips from
# clips/<room>/phone/*.ogg cut via `python tools/media.py clips`.
# Supports dynamic keypad orientation with a pixel-crisp QuadMesh overlay + aligned TouchPoints,
# dynamic handset coiled cord attachment, and >10 clip banks paged via '*' and '#'.
extends Node3D

const KEYS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "star", "0", "hash"]   # as laid out, row by row
# Exact TV-room desk phone keypad corners (side table with lamp and phone), in prop's local space:
const TV_TOP_LEFT := Vector3(-0.1159, 0.5703, 0.0365)
const TV_TOP_RIGHT := Vector3(-0.1159, 0.5703, 0.1223)
const TV_BOTTOM_LEFT := Vector3(-0.1995, 0.5087, 0.0365)
const TV_FACING := Vector3(-0.592, 0.806, 0.0)
const TV_CORD_STUB := Vector3(-0.036, 0.492, 0.200)
const TV_CORD_HANDSET := Vector3(-0.050, 0.535, 0.205)

const KEY_RADIUS := 0.012                 # keys are ~2.6 cm apart
const DIAL_DELAY := 0.4                   # seconds between a key's tone and its clip
const EAR := 0.12                         # inverse-square attenuation reference distance
const WAKE := 1.0                         # metres: with no hand or loose thing on the move this near the keypad, its keys aren't looked at

var app: Node
var room: Node3D
var handset: Node3D
var keys: TouchPoints
var slots := {}                           # slot number -> clip file
var next_slot := 0                        # index into the sorted slot numbers, for picking up
var bank := 0                             # page of 10 slots when slots.size() > 10 (* / # step banks)
var off_hook := false
var voice: AudioStreamPlayer3D            # clips and the dial tone, from the handset
var beep: AudioStreamPlayer3D             # key tones and the cradle's clunk
var _clips_dir := "clips/tv-room/phone"
var _keypad := Vector3.ZERO               # the middle of the keys, in the world
var _ahead: Media.Ahead                   # the clip wanted next, read on a worker thread so it plays with no wait for the disk
var _tips_were := false                   # a test's fingertips were here last frame
var _own: Array[StaticBody3D] = []        # the phone's own solid shape, which its handset passes through in a hand (_through_phone)


func setup(prop: Node3D, main: Node) -> void:
	app = main
	room = get_meta("room") if has_meta("room") else prop.get_parent()
	var rname := String(room.name) if room != null else "tv-room"
	_clips_dir = "clips/%s/phone" % rname

	handset = _part(prop, "moving phone handset")
	var keypad := _part(prop, "phone keypad") as MeshInstance3D
	var geom := _keypad_geometry(prop, keypad)
	var top_left: Vector3 = geom.top_left
	var top_right: Vector3 = geom.top_right
	var bottom_left: Vector3 = geom.bottom_left
	var facing: Vector3 = geom.facing

	# Paint the solid keypad slab cleanly and mount a crisp UV-locked QuadMesh decal over its front face
	# so tilted/vertical keypads never suffer projection-axis striping:
	var slab_mat := StandardMaterial3D.new()
	slab_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	slab_mat.roughness = 1.0
	slab_mat.albedo_color = Color("#8FB8D8")
	keypad.material_override = slab_mat

	var quad := MeshInstance3D.new()
	quad.name = "KeypadFace"
	quad.set_meta("no_ink", true)
	var qm := QuadMesh.new()
	var right_vec := top_right - top_left
	var down_vec := bottom_left - top_left
	qm.size = Vector2(right_vec.length(), down_vec.length())
	quad.mesh = qm
	var face_mat := StandardMaterial3D.new()
	face_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	face_mat.albedo_texture = load("res://textures/phone_keypad.png")
	face_mat.texture_repeat = false
	quad.material_override = face_mat
	var q_center := (top_left + top_right + bottom_left + (bottom_left + right_vec)) * 0.25 + facing * 0.0008
	var x_ax := right_vec.normalized()
	var y_ax := (-down_vec).normalized()
	var z_ax := x_ax.cross(y_ax).normalized()
	prop.add_child(quad)
	quad.global_transform = prop.global_transform * Transform3D(Basis(x_ax, y_ax, z_ax), q_center)

	var spots := {}
	for i in KEYS.size():
		var across := (i % 3 + 0.5) / 3.0
		var down := (floori(i / 3.0) + 0.5) / 4.0
		var local := top_left + right_vec * across + down_vec * down
		spots[KEYS[i]] = prop.to_global(local + facing * 0.004)
	keys = TouchPoints.new(spots, KEY_RADIUS)
	for at: Vector3 in spots.values():
		_keypad += at / spots.size()

	var loose: Carried = handset.get_meta("carried")
	for solid: Node in app.house._solids.get_children():   # the phone's own exact shape, keypad and all
		if solid is StaticBody3D and solid.has_meta("prop") and (solid.get_meta("prop") == prop or prop.is_ancestor_of(solid.get_meta("prop"))):
			_own.append(solid)
	loose.taken.connect(func(_hand):
		_through_phone(loose, true)
		if not off_hook:
			_pick_up())
	loose.released.connect(func(_hand): _through_phone(loose, _in_phone(loose)))
	loose.put_back.connect(_hang_up)

	voice = _player()
	voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
	voice.unit_size = EAR
	voice.max_db = 0.0
	beep = _player()

	var anchors := _cord_anchors(prop)
	var cord := Cord.new()
	add_child(cord)
	cord.join(prop, anchors[0], handset, handset.to_local(prop.to_global(anchors[1])), Matter.colour_of(handset as MeshInstance3D).darkened(0.55))
	app.house.outline(cord)

	_scan(Media.folder(_clips_dir))
	var numbers := slots.keys()
	numbers.sort()
	if not numbers.is_empty():
		_read_ahead(numbers[0])   # the clip picking up plays first
	if FileAccess.file_exists(Media.folder(_clips_dir) + "/autostart"):
		_pick_up()


func _keypad_geometry(prop: Node3D, keypad: MeshInstance3D) -> Dictionary:
	if "side table" in String(prop.name).to_lower():
		return {
			"top_left": TV_TOP_LEFT,
			"top_right": TV_TOP_RIGHT,
			"bottom_left": TV_BOTTOM_LEFT,
			"facing": TV_FACING,
		}
	var kbox := keypad.mesh.get_aabb()
	var to_prop := prop.global_transform.affine_inverse() * keypad.global_transform
	var thin := kbox.size.min_axis_index()
	var axes: Array[int] = [0, 1, 2]
	axes.erase(thin)
	# Identify vertical vs horizontal axis in prop space:
	var vert_idx: int = axes[0] if absf((to_prop.basis[axes[0]]).normalized().y) >= absf((to_prop.basis[axes[1]]).normalized().y) else axes[1]
	var horiz_idx: int = axes[1] if vert_idx == axes[0] else axes[0]
	var prop_box := (prop as MeshInstance3D).mesh.get_aabb() if prop is MeshInstance3D and (prop as MeshInstance3D).mesh != null else AABB()
	var facing_dir := (to_prop.basis[thin]).normalized()
	var k_mid := to_prop * kbox.get_center()
	if facing_dir.dot(k_mid - prop_box.get_center()) < 0.0:
		facing_dir = -facing_dir
	var up_dir := (to_prop.basis[vert_idx]).normalized()
	if up_dir.y < 0.0:
		up_dir = -up_dir
	var right_dir := (-facing_dir).cross(up_dir).normalized()
	var half_w := kbox.size[horiz_idx] * 0.48
	var half_h := kbox.size[vert_idx] * 0.48
	var front_off := kbox.size[thin] * 0.5
	var center := k_mid + facing_dir * front_off
	return {
		"top_left": center - right_dir * half_w + up_dir * half_h,
		"top_right": center + right_dir * half_w + up_dir * half_h,
		"bottom_left": center - right_dir * half_w - up_dir * half_h,
		"facing": facing_dir,
	}


func _cord_anchors(prop: Node3D) -> Array[Vector3]:
	if "side table" in String(prop.name).to_lower():
		return [TV_CORD_STUB, TV_CORD_HANDSET]
	var pbox := (prop as MeshInstance3D).mesh.get_aabb() if prop is MeshInstance3D and (prop as MeshInstance3D).mesh != null else AABB()
	var hbox := (handset as MeshInstance3D).mesh.get_aabb() if handset is MeshInstance3D and (handset as MeshInstance3D).mesh != null else AABB()
	var h_to_p := prop.global_transform.affine_inverse() * handset.global_transform
	var h_bot := h_to_p * Vector3(hbox.get_center().x, hbox.position.y + 0.015, hbox.get_center().z)
	var stub := Vector3(lerpf(pbox.position.x, pbox.end.x, 0.25), pbox.position.y + 0.01, lerpf(pbox.position.z, pbox.end.z, 0.5))
	return [stub, h_bot]


# The handset's hull lies deep in its cradle: they are one prop's mesh, and the hull fills the curve
# the cradle's hooks rise into. Solid to each other, a hand taking the handset would have physics push
# it out of the cradle every step while the hand pulls it back in: it thrashed about. So in a hand it
# passes through its own phone, as a record does its stand (record_player.gd). Let go still inside the
# phone, it goes on passing through and falls clear, rather than being flung out.
func _through_phone(loose: Carried, through: bool) -> void:
	for solid: StaticBody3D in _own:
		if through:
			loose.body.add_collision_exception_with(solid)
		else:
			loose.body.remove_collision_exception_with(solid)


func _in_phone(loose: Carried) -> bool:
	if loose.body.freeze:   # hung up: it lies in its cradle, and moves only when taken again
		return false
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.collision_mask = Layers.HAND_WORLD
	for shape: Node in loose.body.get_children():
		if shape is CollisionShape3D:
			ask.shape = (shape as CollisionShape3D).shape
			ask.transform = (shape as CollisionShape3D).global_transform
			for found: Dictionary in loose.body.get_world_3d().direct_space_state.intersect_shape(ask, 8):
				if found.collider in _own:
					return true
	return false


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
	if not _near():
		return
	for key: String in keys.poll(app.hands):
		_press(key)


# Could anything press a key this frame? A hand or a loose thing on the move near the keypad, a test's
# fingertip, or a strike waiting to be told. Far from it, nothing can, and the keys aren't looked at.
# The keys are looked at once more after a test's fingertips go: that look lets them go (TouchPoints.poll),
# or a new fingertip on the same key would count as still resting there and not press it.
func _near() -> bool:
	var tips := not PushButton.fake_tips.is_empty()
	var tips_were := _tips_were
	_tips_were = tips
	if tips or tips_were or not keys._struck.is_empty():
		return true
	for c: XRController3D in app.hands:
		if c.global_position.distance_to(_keypad) < WAKE:
			return true
	for thing: Carried in Carried.astir:
		if thing.near_to(_keypad, WAKE):
			return true
	return false


func _exit_tree() -> void:
	if _ahead:   # a worker's task is always waited for, even when the house goes
		_ahead.take()
		_ahead = null


func _read_ahead(slot: int) -> void:
	if not slots.has(slot) or (_ahead and _ahead.path == slots[slot]):
		return
	if _ahead:
		_ahead.take()   # every worker's task is waited for; this one finished long ago
	_ahead = Media.Ahead.new(slots[slot])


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
	_read_ahead(numbers[next_slot % numbers.size()])


func _hang_up() -> void:
	off_hook = false
	voice.stop()
	_clunk()


func _press(key: String) -> void:
	beep.stream = load("res://sounds/key_%s.wav" % key)
	beep.play()
	off_hook = true
	var max_slot := 10
	for k: int in slots.keys():
		max_slot = maxi(max_slot, k)
	var total_banks := maxi(1, ceili(float(max_slot) / 10.0))
	if key == "hash":
		bank = (bank + 1) % total_banks
		return
	if key == "star":
		bank = posmod(bank - 1, total_banks)
		return
	if key.is_valid_int():
		var base := 10 if key == "0" else int(key)
		var slot := bank * 10 + base
		if not slots.has(slot) and slots.has(base):
			slot = base
		voice.stop()
		_read_ahead(slot)   # read while the key's tone sounds
		get_tree().create_timer(DIAL_DELAY).timeout.connect(_dialled.bind(slot))


func _dialled(slot: int) -> void:
	if off_hook:
		_play(slot)


# A clip by slot number, or the dial tone if there's no such clip.
func _play(slot: int) -> void:
	if slots.has(slot):
		if _ahead and _ahead.path == slots[slot]:
			voice.stream = _ahead.take()
			_ahead = null
		else:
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
	bank = 0
	if off_hook:
		_hang_up()
