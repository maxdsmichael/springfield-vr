# Behaviour "piano": an upright piano whose keys play notes, under a lid that lifts and falls shut.
#
# How it feels: lift the lid over the keys (the fallboard) and push it back past upright: it rests open.
# Let go of it lower and it falls shut with a thud and a hum from the strings. With it open, press a key
# with a fingertip: it goes down and its note sounds, softer for a gentle press. Each hand plays with its
# index finger, which points by itself over the keys. Something thrown onto the keys plays the one it lands on.
#
# What the spec gives the prop (rooms/living-room/spec.json):
#   - "piano keys": a box where the keys are, which hands rest on. It is hidden, and this draws 52 white
#     and 36 black keys over it (A0 to C8, low notes on the left as you face the piano).
#   - "moving piano lid": the lid over the keys, a part with a "hinge" that lifts its front edge.
#
# Why its own keys: a key is about 2.5 cm wide and long, and a push button is round and can't be that
# narrow. The keys are one mesh, so they cost one draw, and a key that goes down moves only its own corners.
# Each frame it only asks how far the two hands are from the piano: unless one is within a metre of the
# keys, it does nothing more.
#
# The notes are a real grand piano, the Salamander Grand Piano (sounds/CREDITS.md): every third key is
# recorded, and a key plays the nearest, pitched a semitone up or down at most, so it still sounds natural.
# No sustain pedal: a note rings while its key is held, and dies away when the key comes up. The Salamander
# recordings already carry natural studio decay, and SoundWalls muffles them between rooms, so the bus plays
# dry with only the top brightness softened to match a living-room upright's wooden cabinet.
#
# A local roll moves the keys and lets your hands join in. Without one the desk still
# plays the original episode clips. A key only interrupts that older, audio-only playback.
extends "res://lib/interact/keybed.gd"

const Roll := preload("res://lib/piano_roll.gd")
var roll: Roll
const ShowVoice := preload("res://lib/show_voice.gd")

const WHITE := 52
const FIRST := 21                 # the lowest key, A0, as a MIDI note number
const NEAR := 0.35                # metres: a fingertip further from the keys than this is ignored
const AWAKE := 1.0                # metres: with no hand this near the keys, the piano does no work
const OPEN_ENOUGH := deg_to_rad(60.0)   # the lid must be open this far for the keys to play
const BALANCE := deg_to_rad(82.0)       # let go below this, the lid falls shut
const START := deg_to_rad(92.0)         # the lid stands open at the start and after "Tidy the room"
const FALL := 30.0                # radians a second, each second: how fast the falling lid speeds up
# The recorded notes, as MIDI note numbers: A0 to C8, every third key (tools/salamander_notes.py makes them).
# Each is sounds/piano_<name><octave>.ogg: piano_c4 is middle C, piano_ds4 the D sharp above it.
const LOWEST_NOTE := 21
const HIGHEST_NOTE := 108
const NOTE_STEP := 3
const NOTE_NAMES := ["c", "cs", "d", "ds", "e", "f", "fs", "g", "gs", "a", "as", "b"]
const RESTRIKE_FADE := 0.08       # seconds: a key struck again while its note rings fades the old note out this fast
const DAMP := 0.3                 # seconds: a key let up has its damper fall on the string, and its note dies away this fast
const BUS := "Piano room"
const SOFT_SPEED := 0.05          # metres per second into a key
const HARD_SPEED := 1.4

var prop: Node3D
var _centre := Vector3()
var _held := {}                  # a fingertip (its hand, or a test's tip) -> the key it holds down
var _previous_tips := {}
var lid: Hinge
var keys_part: MeshInstance3D
var last_note := -1              # the MIDI note last played, for the room's test
var _ringing := {}                # key -> the player still sounding its last note
var _falling := false
var _fall_speed := 0.0
var _slam := 0.0                  # how fast the lid was falling when it shut
var _folio: MeshInstance3D
var _leaf: MeshInstance3D
var _leaf_grip: Holdable
var _leaf_rest: Transform3D
var _leaf_edge: Vector3
var _leaf_pivot: Vector3
var _leaf_angle := 0.0
var _leaf_offset := 0.0
const FOLIO_AXIS := Vector3(-0.119145, 0.992877, 0.0)
const FOLIO_SHUT := deg_to_rad(167.0)
var _folio_shut := false
var _song: ShowVoice              # the piano's own voice, from behind the music desk


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	keys_part = prop.find_child("piano keys", false, false) as MeshInstance3D
	var lid_part := prop.find_child("moving piano lid", false, false)
	if lid_part:
		lid = lid_part.find_children("*", "Hinge", false, false)[0]
		lid.released.connect(func(_hand): _watch_lid())
		lid.hit.connect(func(_by, _at, _speed): _watch_lid())
		lid.taken.connect(func(_hand): _falling = false)
		lid.shut.connect(_on_lid_shut)
		if lid_part is MeshInstance3D and (lid_part as MeshInstance3D).mesh:
			var lbox := (lid_part as MeshInstance3D).mesh.get_aabb()
			var piv_local := (lid_part as Node3D).to_local(lid._pivot)
			var free_hi := absf(lbox.end.x - piv_local.x) >= absf(lbox.position.x - piv_local.x)
			var lip_x0 := maxf(lbox.position.x, lbox.end.x - 0.045) if free_hi else lbox.position.x
			var lip_x1 := lbox.end.x if free_hi else minf(lbox.end.x, lbox.position.x + 0.045)
			lid.measure = func(point: Vector3) -> float:
				var lp := (lid.part as Node3D).to_local(point)
				var cl := Vector3(
					clampf(lp.x, lip_x0, lip_x1),
					clampf(lp.y, lbox.position.y, lbox.end.y),
					clampf(lp.z, lbox.position.z, lbox.end.z)
				)
				return point.distance_to((lid.part as Node3D).to_global(cl))
		lid.set_angle(START)
	if keys_part == null:
		push_error("piano: no \"piano keys\" part")
		return
	keys_part.set_meta("voices_contact", true)
	_build_keys()
	_seal_piano_collision()
	_folio_setup()
	roll = Roll.new()
	if not roll.setup(self):
		roll = null
		_apply_local_sheet_music()
	print("PIANO %s: %d keys, %.2f m long, lid %s" % [prop.name, midi.size(), length, "found" if lid else "missing"])


# Optional local user override: if the player drops their own sheet_music.png into Media.QUEST_DIR or
# user://, lay it onto the cream paper pages of the piano's sheet music folio.
func _folio_setup() -> void:
	_folio = prop.get_parent().find_child("sheet music", true, false) as MeshInstance3D
	if _folio == null:
		return
	_leaf = _folio.find_child("moving folio front", false, false) as MeshInstance3D
	if _leaf == null:
		return
	var carried := _folio.get_meta("carried") as Carried
	_leaf_rest = _leaf.transform
	_leaf_pivot = Vector3(-0.003, 0.085, 0.0)
	var edge := _leaf.mesh.get_aabb()
	_leaf_edge = Vector3(edge.get_center().x, edge.get_center().y, edge.end.z)
	_leaf_grip = Holdable.new()
	_leaf_grip.within = 0.038
	_leaf_grip.priority = 2
	_leaf_grip.measure = func(point: Vector3) -> float: return point.distance_to(_leaf.to_global(_leaf_edge))
	_leaf_grip.allowed = func(hand: XRController3D) -> bool:
		return carried.holder != hand and (carried.holder != null or carried.body.freeze)
	_leaf_grip.taken.connect(func(hand: XRController3D): _leaf_offset = _folio_hand(hand) - _leaf_angle)
	_leaf.add_child(_leaf_grip)
	_song = ShowVoice.on(prop, "living-room/piano", prop.to_local(_folio.global_position))
	carried.taken.connect(func(_hand): _song.stop())


func _folio_hand(hand: XRController3D) -> float:
	var line := _folio.to_local(hand.global_position) - _leaf_pivot
	return atan2(line.x, line.z)


func _fold_folio(angle_value: float) -> void:
	_leaf_angle = angle_value
	var turn := Basis(FOLIO_AXIS, _leaf_angle)
	_leaf.transform = Transform3D(turn, _leaf_pivot - turn * _leaf_pivot) * _leaf_rest
	# Not at the very middle, where a hand that wavers would open and shut it many times.
	if _folio_shut and _leaf_angle < FOLIO_SHUT * 0.45:
		_folio_shut = false
		_leaf_sound()
		if (_folio.get_meta("carried") as Carried).body.freeze:   # it stands on the desk
			if roll:
				if not roll.active:
					roll.toggle()
			else:
				_song.say(0.7)
	elif not _folio_shut and _leaf_angle > FOLIO_SHUT * 0.55:
		_folio_shut = true
		_leaf_sound()
		_song.stop()
		if roll:
			roll.stop()


func _leaf_sound() -> void:
	Sounds.play("paper_rustle", _leaf.to_global(_leaf_edge), -8.0, randf_range(0.8, 0.95))


func _apply_local_sheet_music() -> void:
	if _folio == null:
		return
	for candidate: String in [Media.QUEST_DIR + "sheet_music.png", "user://sheet_music.png"]:
		if FileAccess.file_exists(candidate):
			var img := Image.load_from_file(candidate)
			if img and not img.is_empty():
				var tex := ImageTexture.create_from_image(img)
				for page: MeshInstance3D in [_folio, _leaf]:
					if page == null:
						continue
					for s in page.mesh.get_surface_count():
						var base := page.mesh.surface_get_material(s)
						if base is BaseMaterial3D and (base as BaseMaterial3D).albedo_color.v > 0.8:
							var mat := (base as BaseMaterial3D).duplicate() as StandardMaterial3D
							mat.albedo_texture = tex
							mat.albedo_color = Color.WHITE
							page.set_surface_override_material(s, mat)
			return


# The keyboard's frame from the box of "piano keys": its long side runs along the keyboard, and its
# front is the side away from the piano's middle.
func _build_keys() -> void:
	var box := keys_part.mesh.get_aabb()
	var t := keys_part.global_transform
	var middle := t * box.get_center()
	var up := t.basis.y.normalized()
	var x_long := box.size.x * t.basis.x.length() > box.size.z * t.basis.z.length()
	length = box.size.x * t.basis.x.length() if x_long else box.size.z * t.basis.z.length()
	depth = box.size.z * t.basis.z.length() if x_long else box.size.x * t.basis.x.length()
	high = box.size.y * t.basis.y.length()
	var front := (t.basis.z if x_long else t.basis.x).normalized()
	var body := prop.global_transform * (prop as MeshInstance3D).mesh.get_aabb().get_center() if prop is MeshInstance3D else prop.global_position
	if front.dot(middle - body) < 0.0:
		front = -front
	var along := up.cross(front).normalized()   # facing the piano, to your right: low notes on the left
	_frame = Transform3D(Basis(along, up, front), middle - along * length / 2.0 + up * high / 2.0 + front * depth / 2.0)
	_centre = _frame * Vector3(length / 2.0, 0, -depth / 2.0)
	keys_part.visible = false
	key_pressed.connect(play)
	key_released.connect(_damp)
	build_action(FIRST, WHITE)


# Replaces the ripped, hollow PS3 keybed ConcavePolygonShape3D (backface_collision = true, which could
# trap finger colliders inside the cut-out key trough) with two solid convex boxes: the upright case
# behind the keys, and a smooth keybed stop plane at bottom-of-key-stroke (-DIP) so a pointing finger
# follows depressed keys down and glides across all 88 keys without snagging.
func _seal_piano_collision() -> void:
	if app == null or app.get("house") == null or app.house.get("_solids") == null or not (prop is MeshInstance3D):
		return
	var solids: Node3D = app.house._solids
	var prop_body: StaticBody3D = null
	for child in solids.get_children():
		if child is StaticBody3D and (child as StaticBody3D).collision_layer == Layers.HAND_WORLD:
			var who = child.get_meta("prop", null)
			if who == prop:
				prop_body = child as StaticBody3D
			elif who == keys_part:
				child.queue_free()
	if prop_body == null:
		return
	for c in prop_body.get_children():
		c.queue_free()
	var pbox := (prop as MeshInstance3D).mesh.get_aabb()
	var to_frame := _frame.affine_inverse() * prop.global_transform
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for i in 8:
		var corner := pbox.position + pbox.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1)
		var fc := to_frame * corner
		lo = lo.min(fc)
		hi = hi.max(fc)
	prop_body.global_transform = _frame

	var back_z0 := minf(lo.z, -depth - 0.08)
	var back_z1 := -depth - 0.002
	if back_z1 > back_z0 + 0.01:
		var back_shape := CollisionShape3D.new()
		var back_box := BoxShape3D.new()
		back_box.size = Vector3(maxf(hi.x - lo.x, length), maxf(hi.y - lo.y, 0.5), back_z1 - back_z0)
		back_shape.shape = back_box
		back_shape.position = Vector3((lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5, (back_z0 + back_z1) * 0.5)
		prop_body.add_child(back_shape)

	var bed_y0 := minf(lo.y, -0.70)
	var bed_y1 := -DIP
	var bed_z0 := back_z1
	var bed_z1 := maxf(hi.z, 0.004)
	if bed_y1 > bed_y0 + 0.01 and bed_z1 > bed_z0 + 0.01:
		var bed_shape := CollisionShape3D.new()
		var bed_box := BoxShape3D.new()
		bed_box.size = Vector3(maxf(hi.x - lo.x, length), bed_y1 - bed_y0, bed_z1 - bed_z0)
		bed_shape.shape = bed_box
		bed_shape.position = Vector3((lo.x + hi.x) * 0.5, (bed_y0 + bed_y1) * 0.5, (bed_z0 + bed_z1) * 0.5)
		prop_body.add_child(bed_shape)


func lid_open() -> bool:
	return lid == null or lid.angle() > OPEN_ENOUGH


# The recorded note for a MIDI note, and how many semitones to pitch it: [sound name, semitones].
static func sample_for(note: int) -> Array:
	var root := clampi(LOWEST_NOTE + NOTE_STEP * roundi((note - LOWEST_NOTE) / float(NOTE_STEP)), LOWEST_NOTE, HIGHEST_NOTE)
	return ["piano_%s%d" % [NOTE_NAMES[root % 12], int(root / 12.0) - 1], note - root]


# The note for a key: the nearest recorded one, pitched to it. It rings while the key is down (_let_go
# damps it). The same key struck again strikes the same string: its old note fades out quickly under the
# new one, so quick repeats don't pile up into a roar.
func play(k: int, speed := 0.25) -> void:
	if _song:
		_song.stop()
	var note := midi[k]
	var sample := sample_for(note)
	var force := clampf(inverse_lerp(SOFT_SPEED, HARD_SPEED, speed), 0.0, 1.0)
	var loud := lerpf(-14.0, -0.5, force)
	last_note = note
	var old = _ringing.get(k)
	if is_instance_valid(old) and old.playing:
		var fade := (old as Node).create_tween()
		fade.tween_property(old, "volume_db", old.volume_db - 30.0, RESTRIKE_FADE)
		fade.tween_callback(old.queue_free)
	var x := (spans[k].x + spans[k].y) / 2.0
	var pitch := pow(2.0, float(sample[1]) / 12.0)
	var player := Sounds.play(sample[0], _frame * Vector3(x, 0, -depth / 2.0), loud, pitch, _room())
	if player:
		player.unit_size = 3.0   # quieter across the room than at the keys
	_ringing[k] = player


# Dry living-room upright voicing of the Salamander Grand Piano (ScoreMux): subtle top-end cabinet warmth,
# chord headroom, and a safety peak limiter — zero artificial reverb so SoundWalls handles the house naturally.
static func _room() -> StringName:
	if AudioServer.get_bus_index(BUS) >= 0:
		return BUS
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, &"Master")
	var warm := AudioEffectLowPassFilter.new()
	warm.cutoff_hz = 6800.0
	warm.db = AudioEffectFilter.FILTER_6DB
	AudioServer.add_bus_effect(i, warm)
	var trim := AudioEffectAmplify.new()
	trim.volume_db = -3.5
	AudioServer.add_bus_effect(i, trim)
	var limit := AudioEffectHardLimiter.new()
	limit.ceiling_db = -5.0
	AudioServer.add_bus_effect(i, limit)
	return BUS


# The key's damper falls back on its string: its note dies away.
func _damp(k: int) -> void:
	var old = _ringing.get(k)
	_ringing.erase(k)
	if is_instance_valid(old) and old.playing:
		var fade := (old as Node).create_tween()
		fade.tween_property(old, "volume_db", old.volume_db - 40.0, DAMP)
		fade.tween_callback(old.queue_free)


# Where each fingertip is: the tracked hands', and a test's (PushButton.fake_tips, which buttons read too).
func _tips() -> Array:
	var tips := []
	for c: XRController3D in app.hands:
		if c.get_has_tracking_data():
			tips.append([c, Hands.fingertip(c)])
	for i in PushButton.fake_tips.size():
		tips.append(["test %d" % i, PushButton.fake_tips[i][0]])
	tips.append_array(PushButton.things_on_keys(_frame, length, depth, WHITE))
	return tips


func _unhandled_key_input(event: InputEvent) -> void:
	if not roll or get_viewport().use_xr or not event is InputEventKey:
		return
	if not event.pressed or event.echo or event.get_modifiers_mask() != 0:
		return
	var eye := get_viewport().get_camera_3d()
	if not eye or eye.global_position.distance_squared_to(_centre) > 2.25:
		return
	if eye.is_position_in_frustum(_folio.global_position) and roll.shortcut(event.keycode):
		get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if _leaf_grip and _leaf_grip.holder:
		var target := wrapf(_folio_hand(_leaf_grip.holder) - _leaf_offset, -PI * 0.25, PI * 1.75)
		_fold_folio(clampf(target, 0.0, FOLIO_SHUT))
	if roll and roll.active:
		roll.tick(dt)
	if keys == null or not _awake():
		_previous_tips.clear()
		return
	if roll:
		roll.poll()
	var centre := _centre
	var still := {}
	var positions := {}
	var playing := lid_open()
	for tip: Array in _tips():
		var who = tip[0]
		var at: Vector3 = tip[1]
		if at.distance_to(centre) > length / 2.0 + NEAR:
			continue
		var p := _frame.affine_inverse() * at
		positions[who] = p.y
		var found := contact(p) if playing else Vector2(-1.,0.)
		var k := int(found.x)
		var below := found.y
		var held: int = _held.get(who, -1)
		if held >= 0:   # it holds a key down until it lifts off it, or slides off it
			if k == held and below > LIFT:
				still[who] = held
				continue
			_let_go(held)
			_held.erase(who)
		if k >= 0 and below > PRESS:
			var before: float = _previous_tips.get(who, p.y)
			var speed := maxf((before - p.y) / maxf(dt, 0.001), 0.0)
			if who is XRController3D:
				Haptics.clack(who, clampf(0.18 + (below - PRESS) * 22.0, 0.18, 0.44))
			_press(k, speed)
			_held[who] = k
			still[who] = k
	for who in _held.keys():   # a fingertip that went away lets its key up
		if not still.has(who):
			_let_go(_held[who])
			_held.erase(who)
	_previous_tips = positions
	_point_fingers()


# Is there anything to do? Only while a hand is near (a test's fingertip counts), a key is held down,
# a finger still points, or a loose thing on the move is near. A few distances a frame, from where the
# hands are, not their finger bones: something carried in another room doesn't wake it.
func _awake() -> bool:
	if not PushButton.fake_tips.is_empty() or not _held.is_empty() or _pointing.values().has(true):
		return true
	for c: XRController3D in app.hands:
		if c.global_position.distance_to(_centre) < length / 2.0 + AWAKE:
			return true
	for thing: Carried in Carried.astir:
		if thing.near_to(_centre, length / 2.0 + AWAKE):
			return true
	return false


# Something thrown onto the keys plays the one it lands on: the key goes down and comes back up.
func hit(_by: Node3D, at: Vector3, speed: float) -> void:
	if keys == null or not lid_open():
		return
	var p := _frame.affine_inverse() * at
	p.y = minf(p.y, 0.0) - PRESS * 2.0
	var k := int(contact(p).x)
	if k < 0:
		return
	_press(k, speed)
	get_tree().create_timer(0.15).timeout.connect(func(): _let_go(k, false))   # the key bobs back up...
	get_tree().create_timer(0.5).timeout.connect(func(): if down[k] == 0: _damp(k))   # ...and its note rings a moment


# Let go, or knocked: below upright it falls shut, faster and faster.
func _watch_lid() -> void:
	if lid.holder == null and not _falling and lid.angle() > lid.shut_within and lid.angle() < BALANCE:
		_falling = true
		_fall_speed = 0.0
		set_physics_process(true)


func _physics_process(dt: float) -> void:
	if not _falling:
		set_physics_process(false)
		return
	var a := lid.angle()
	if lid.holder or a <= lid.shut_within:   # taken again, or nearly shut: the hinge pulls it home and latches
		_slam = _fall_speed
		_falling = false
		return
	_fall_speed += FALL * maxf(cos(a), 0.2) * dt
	lid.body.sleeping = false
	lid.body.angular_velocity = lid._axis * -_fall_speed


func _on_lid_shut() -> void:
	if roll:
		roll.stop()
	var loud := linear_to_db(clampf(_slam / 6.0, 0.2, 1.0))
	_slam = 0.0
	Sounds.play("piano_lid_shut", lid.part.global_position, loud)
	for who in _held.keys():
		_let_go(_held[who])
	_held.clear()


func tidy() -> void:
	_falling = false
	if roll:
		roll.stop()
		roll.book.choose(-roll.book.index)
		roll.duet = roll.book.current.recording != null
	if _leaf:
		_folio_shut = false   # opened by nobody: it stays silent
		_fold_folio(0.0)
		_song.tidy()
	for who in _held.keys():
		_let_go(_held[who])
	_held.clear()
	if lid:
		lid.set_angle(START)
