# Behaviour "phone": the TV room's desk phone, the kitchen's wall phone and the bedside phone in the
# parents' bedroom, playing curated show clips from clips/<room>/phone/*.ogg cut via
# `python tools/media.py clips`. The bedroom has calls of its own, and uses the downstairs calls only when
# those are not there. 911 on any phone reaches the police (clips/kitchen/emergency). With no clips, you
# hear a dial tone.
# Supports dynamic keypad orientation with a pixel-crisp QuadMesh overlay + aligned TouchPoints,
# dynamic handset coiled cord attachment, and >10 clip banks paged via '*' and '#'.
extends Node3D

const KEYS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "star", "0", "hash"]   # as laid out, row by row
# The TV room's phone is part of the game's side table, whose keypad is too rough a shape to measure,
# so its corners were measured by hand, in the prop's own frame. They belong to that one prop: matched
# by its whole name, as "side table" alone is also in "bedside table".
const TV_PROP := "side table with lamp and phone"
const TV_TOP_LEFT := Vector3(-0.1159, 0.5703, 0.0365)
const TV_TOP_RIGHT := Vector3(-0.1159, 0.5703, 0.1223)
const TV_BOTTOM_LEFT := Vector3(-0.1995, 0.5087, 0.0365)
const TV_FACING := Vector3(-0.592, 0.806, 0.0)
const TV_CORD_STUB := Vector3(-0.036, 0.492, 0.200)
const TV_CORD_HANDSET := Vector3(-0.050, 0.535, 0.205)

const ShowVoice := preload("res://lib/show_voice.gd")
const EMERGENCY := "911"
const KEY_RADIUS := 0.012                 # keys are ~2.6 cm apart
const LEVEL := -18.0                      # decibels: how loud the calls are (Media.loudness). They were cut at many times...
const QUIETER := -9.0                     # ...and are turned down or up to it, by this much at most
const LOUDER := 6.0
const KEYED := -8.0                       # decibels: the key tones are files at full level, and this makes them as loud at the ear as a call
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
var beep: AudioStreamPlayer3D             # keypad tones, from the handset too
var cord := Cord.new()
var emergency: ShowVoice                  # the police, from the handset
static var _next_emergency := 1           # whose turn it is there: all the phones share it
var _number := ""                         # the last three keys
var _call := 0                            # the calls placed so far: a later key calls off one on its way
var _clips_dir := "clips/tv-room/phone"
var _keypad := Vector3.ZERO               # the middle of the keys, in the world
var _ahead: Media.Ahead                   # the clip wanted next, read on a worker thread so it plays with no wait for the disk
var _unwanted: Array[Media.Ahead] = []    # readers still busy with a clip nobody wants now
var _tips_were := false                   # a test's fingertips were here last frame
var _own: Array[StaticBody3D] = []        # the phone's own solid shape, which its handset passes through in a hand (_through_phone)
var _loose: Carried                       # the handset's loose body
var _passing := false                     # the handset passes through _own now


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
	face_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	face_mat.roughness = .9
	face_mat.albedo_texture = load("res://textures/phone_keypad.png")
	face_mat.texture_repeat = false
	quad.material_override = face_mat
	var q_center := (top_left + top_right + bottom_left + (bottom_left + right_vec)) * 0.25 + facing * 0.0008
	var x_ax := right_vec.normalized()
	var y_ax := (-down_vec).normalized()
	var z_ax := x_ax.cross(y_ax).normalized()
	prop.add_child(quad)
	quad.global_transform = prop.global_transform * Transform3D(Basis(x_ax, y_ax, z_ax), q_center)
	if Settings.pc_detail:   # keys of their own instead of a picture of them
		load("res://lib/pc_shapes/records.gd").keypad(quad, keypad, qm.size, Matter.colour_of(handset as MeshInstance3D), self)

	var spots := {}
	for i in KEYS.size():
		var across := (i % 3 + 0.5) / 3.0
		var down := (floori(i / 3.0) + 0.5) / 4.0
		var local := top_left + right_vec * across + down_vec * down
		spots[KEYS[i]] = prop.to_global(local + facing * 0.004)
	keys = TouchPoints.new(spots, KEY_RADIUS)
	for at: Vector3 in spots.values():
		_keypad += at / spots.size()

	_loose = handset.get_meta("carried")
	_loose.place_sound = "phone_seat"
	for solid: Node in app.house._solids.get_children():   # the phone's own exact shape, keypad and all
		if solid is StaticBody3D and solid.has_meta("prop") and (solid.get_meta("prop") == prop or prop.is_ancestor_of(solid.get_meta("prop"))):
			_own.append(solid)
	_loose.taken.connect(func(_hand):   # also when passed from one hand to the other, with no let go between
		_through_phone(true)
		if not off_hook:
			# The hook moves at the base. Only the voice travels to your ear.
			Sounds.play("phone_lift", _loose._place().origin, -12.0)
			_pick_up())
	_loose.released.connect(_let_go)
	_loose.put_back.connect(_hang_up)

	voice = _earpiece()
	emergency = ShowVoice.through(_earpiece(), "kitchen/emergency")
	beep = _earpiece()
	beep.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE   # it fades less, for a finger that dials with the handset still down
	beep.volume_db = KEYED
	beep.max_db = KEYED

	var anchors := _cord_anchors(prop)
	add_to_group(RoomView.RESTS)
	cord.process_mode = PROCESS_MODE_PAUSABLE   # the handset may be carried off to another room
	add_child(cord)
	cord.join(prop, anchors[0], handset, handset.to_local(prop.to_global(anchors[1])), Matter.colour_of(handset as MeshInstance3D).darkened(0.55))
	if Settings.pc_detail:
		load("res://lib/pc_shapes/records.gd").call_deferred("lay", cord, facing, String(prop.name) == TV_PROP)
	app.house.outline(cord)

	_scan(Media.folder(_clips_dir))
	# The two downstairs clip lists are identical. A bedroom-only set still takes
	# priority, and an autostart marker belongs to just the phone it was put on.
	if rname == "parents-bedroom":
		for source in ["tv-room", "kitchen"]:
			if not slots.is_empty():
				break
			_scan(Media.folder("clips/%s/phone" % source))
	var numbers := slots.keys()
	numbers.sort()
	if not numbers.is_empty():
		_read_ahead(numbers[0])   # the clip picking up plays first
	if FileAccess.file_exists(Media.folder(_clips_dir) + "/autostart"):
		_pick_up()


# The keypad's face, in the prop's frame: its corners and the way it faces. The face is the keypad's
# biggest flat side that looks away from the middle of the phone, so a keypad standing upright on a
# wall phone and one sloping up the front of a desk phone are both found, keys laid on the slope. Its
# top is the edge nearest the ceiling, or for a keypad lying flat, the edge furthest from you.
func _keypad_geometry(prop: Node3D, keypad: MeshInstance3D) -> Dictionary:
	if String(prop.name) == TV_PROP:
		return {
			"top_left": TV_TOP_LEFT,
			"top_right": TV_TOP_RIGHT,
			"bottom_left": TV_BOTTOM_LEFT,
			"facing": TV_FACING,
		}
	var to_prop := prop.global_transform.affine_inverse() * keypad.global_transform
	var prop_box := (prop as MeshInstance3D).mesh.get_aabb() if prop is MeshInstance3D and (prop as MeshInstance3D).mesh != null else AABB()
	var k_mid := to_prop * keypad.mesh.get_aabb().get_center()
	var out := (k_mid - prop_box.get_center()).normalized()
	# The keypad's triangles, grouped by the line they face along: [normal, area, corners]. A triangle's
	# own winding may face it either way (Godot's front faces wind clockwise), so each normal is turned to
	# look away from the phone's middle, and a slab's front and back share a group.
	var sides: Array = []
	var tri := keypad.mesh.get_faces()
	for i in range(0, tri.size(), 3):
		var a := to_prop * tri[i]
		var b := to_prop * tri[i + 1]
		var c := to_prop * tri[i + 2]
		var n := (b - a).cross(c - a)
		var area := n.length() * 0.5
		if area < 1e-8:
			continue
		n = n.normalized()
		if n.dot(out) < 0.0:
			n = -n
		var side = null
		for s: Array in sides:
			if (s[0] as Vector3).dot(n) > 0.99:
				side = s
				break
		if side == null:
			side = [n, 0.0, []]
			sides.append(side)
		side[1] += area
		side[2].append_array([a, b, c])
	var face: Array = sides[0]
	for s: Array in sides:   # the biggest sides that look out from the phone, not across it
		if (s[0] as Vector3).dot(out) > 0.2 and (face[0].dot(out) <= 0.2 or s[1] > face[1]):
			face = s
	var facing: Vector3 = face[0]
	var front := -INF   # of those, the one in front: its corners furthest out
	for p: Vector3 in face[2]:
		front = maxf(front, p.dot(facing))
	var corners: Array = (face[2] as Array).filter(func(p: Vector3) -> bool: return p.dot(facing) > front - 0.001)
	var up_dir := Vector3.UP - facing * facing.dot(Vector3.UP)   # up the face
	if up_dir.length() < 0.3:   # lying flat: its top is the edge away from you
		up_dir = -out - facing * facing.dot(-out)
	up_dir = up_dir.normalized()
	var right_dir := (-facing).cross(up_dir).normalized()
	var mid := Vector3.ZERO
	for p in corners:
		mid += p / corners.size()
	var r := Vector2(INF, -INF)
	var u := Vector2(INF, -INF)
	for p in corners:
		r = Vector2(minf(r.x, (p - mid).dot(right_dir)), maxf(r.y, (p - mid).dot(right_dir)))
		u = Vector2(minf(u.x, (p - mid).dot(up_dir)), maxf(u.y, (p - mid).dot(up_dir)))
	var center := mid + right_dir * (r.x + r.y) * 0.5 + up_dir * (u.x + u.y) * 0.5
	var half_w := (r.y - r.x) * 0.48
	var half_h := (u.y - u.x) * 0.48
	return {
		"top_left": center - right_dir * half_w + up_dir * half_h,
		"top_right": center + right_dir * half_w + up_dir * half_h,
		"bottom_left": center - right_dir * half_w - up_dir * half_h,
		"facing": facing,
	}


# Where the curly cord joins the phone and the handset, each in the prop's frame. On the handset it is
# near the end of its length: the lower end of an upright handset (a wall phone's), or for one lying
# in its cradle (a desk phone's), the end nearer the cord's place on the phone.
func _cord_anchors(prop: Node3D) -> Array[Vector3]:
	if String(prop.name) == TV_PROP:
		return [TV_CORD_STUB, TV_CORD_HANDSET]
	var pbox := (prop as MeshInstance3D).mesh.get_aabb() if prop is MeshInstance3D and (prop as MeshInstance3D).mesh != null else AABB()
	var hbox := (handset as MeshInstance3D).mesh.get_aabb() if handset is MeshInstance3D and (handset as MeshInstance3D).mesh != null else AABB()
	var h_to_p := prop.global_transform.affine_inverse() * handset.global_transform
	var stub := Vector3(lerpf(pbox.position.x, pbox.end.x, 0.25), pbox.position.y + 0.01, lerpf(pbox.position.z, pbox.end.z, 0.5))
	var long := hbox.size.max_axis_index()
	var ends: Array[Vector3] = []
	for way in [-1.0, 1.0]:
		var end := hbox.get_center()
		end[long] += way * (hbox.size[long] * 0.5 - 0.015)
		ends.append(h_to_p * end)
	var pick := ends[0]
	if absf(ends[0].y - ends[1].y) > 0.02:
		pick = ends[0] if ends[0].y < ends[1].y else ends[1]
	elif ends[1].distance_to(stub) < ends[0].distance_to(stub):
		pick = ends[1]
	return [stub, pick]


# The handset's hull lies deep in its cradle: they are one prop's mesh, and the hull fills the curve
# the cradle's hooks rise into. Solid to each other, a hand taking the handset would have physics push
# it out of the cradle every step while the hand pulls it back in: it thrashed about. So in a hand it
# passes through its own phone, as a record does its stand (record_player.gd).
# Only once: Jolt keeps a copy of an exception each time it is added, and a removal takes away one
# copy. Added again as it passes from hand to hand, a copy would stay after it is let go, and the
# handset would fall through its phone from then on.
func _through_phone(through: bool) -> void:
	if through == _passing:
		return
	_passing = through
	for solid: StaticBody3D in _own:
		if through:
			_loose.body.add_collision_exception_with(solid)
		else:
			_loose.body.remove_collision_exception_with(solid)


# Let go, the handset is solid to its phone again. Let go still inside the phone, though further from
# the cradle than Carried.PLACE_NEAR, it goes back into the cradle and the phone hangs up: you put it
# down on the phone. Left passing through, it would fall on through the phone, and come to rest inside
# it on whatever the phone stands on, if that is not part of the phone (the bedroom's table). Made solid
# where it is, physics would fling it out.
func _let_go(hand: XRController3D) -> void:
	if _loose.seat == null and _in_phone():   # not already back in its cradle, or lying in a drawer
		_loose.go_back(hand)
	_through_phone(false)


func _in_phone() -> bool:
	if _loose.body.freeze:   # hung up: it lies in its cradle, and moves only when taken again
		return false
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.collision_mask = Layers.HAND_WORLD
	for shape: Node in _loose.body.get_children():
		if shape is CollisionShape3D:
			ask.shape = (shape as CollisionShape3D).shape
			ask.transform = (shape as CollisionShape3D).global_transform
			for found: Dictionary in _loose.body.get_world_3d().direct_space_state.intersect_shape(ask, 8):
				if found.collider in _own:
					return true
	return false


func _part(prop: Node3D, part_name: String) -> Node3D:
	var n := prop.find_child(part_name, true, false) as Node3D
	assert(n != null, "phone: the prop has no part called \"%s\"" % part_name)
	return n


func _earpiece() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	handset.add_child(p)
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
	p.unit_size = EAR
	p.max_db = 0.0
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
	if _ahead:
		_unwanted.append(_ahead)
		_ahead = null
	for reader in _unwanted:   # a worker's task is always waited for, even when the house goes
		reader.take()
	_unwanted.clear()


func _read_ahead(slot: int) -> void:
	if not slots.has(slot) or (_ahead and _ahead.path == slots[slot]):
		return
	if _ahead:
		_unwanted.append(_ahead)
	_ahead = Media.Ahead.new(slots[slot], true)
	for reader: Media.Ahead in _unwanted.duplicate():   # each is taken once, but nobody waits for it in play
		if reader.done():
			reader.take()
			_unwanted.erase(reader)


func _pick_up() -> void:
	off_hook = true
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
	_number = ""
	voice.stop()
	emergency.stop()
	beep.stop()
	if not slots.is_empty():   # after dialling, the next pickup's call is not the one read
		var numbers := slots.keys()
		numbers.sort()
		_read_ahead(numbers[next_slot % numbers.size()])


func _press(key: String) -> void:
	beep.stream = load("res://sounds/key_%s.wav" % key)
	beep.play()
	off_hook = true
	var max_slot := 10
	for k: int in slots.keys():
		max_slot = maxi(max_slot, k)
	var total_banks := maxi(1, ceili(float(max_slot) / 10.0))
	_number = (_number + key).right(3) if key.is_valid_int() else ""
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
		emergency.stop()
		_call += 1
		if _number == EMERGENCY and _police():
			return
		_read_ahead(slot)   # read while the key's tone sounds
		get_tree().create_timer(DIAL_DELAY).timeout.connect(_dialled.bind(slot, _call))


func _dialled(slot: int, call: int) -> void:
	if not off_hook or call != _call:
		return
	if _ahead and not _ahead.done():   # a slow worker: the next moment will do
		get_tree().create_timer(0.1).timeout.connect(_dialled.bind(slot, call))
		return
	_play(slot)


# The next emergency call, after the last key's tone. None without the clips: then 911 is three keys like
# any others.
func _police() -> bool:
	if not emergency.say(DIAL_DELAY, _next_emergency):
		_next_emergency = 1
		if not emergency.say(DIAL_DELAY, _next_emergency):
			return false
	_next_emergency += 1
	return true


# A clip by slot number, or the dial tone if there's no such clip.
func _play(slot: int) -> void:
	voice.volume_db = 0.0
	if slots.has(slot):
		ShowVoice.hush(handset.global_position)   # the clock radio falls silent for a call
		_read_ahead(slot)
		voice.stream = _ahead.take()
		voice.volume_db = clampf(LEVEL - _ahead.loudness(LEVEL), QUIETER, LOUDER)
		_ahead = null
		print("PHONE playing slot %d" % slot)
	else:
		var tone: AudioStreamWAV = load("res://sounds/dial_tone.wav")
		tone.loop_mode = AudioStreamWAV.LOOP_FORWARD
		tone.loop_end = int(tone.get_length() * tone.mix_rate) - 1   # as Sounds.looping has it, or it ticks once a round
		voice.stream = tone
		print("PHONE dial tone")
	voice.max_db = voice.volume_db   # or a call turned down would be loud again right at the ear
	voice.play()


# "Tidy the room" in the settings: hang up. The handset is back in its cradle (Carried.tidy), solid to
# its phone again unless a hand still holds it.
func tidy() -> void:
	bank = 0
	if _loose.holder == null:
		_through_phone(false)
	if off_hook:
		_hang_up()
	cord.wake()
	_next_emergency = 1
