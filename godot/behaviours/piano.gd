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
extends Node3D

const Roll := preload("res://lib/piano_roll.gd")
var roll: Roll
var _folio_shut := false

const WHITE := 52
const FIRST := 21                 # the lowest key, A0, as a MIDI note number
const GAP := 0.0016               # metres between two white keys
const DIP := 0.009                # how far a white key's front lip pivots down
const BLACK_DIP := 0.0072         # how far a black key's front nose pivots down
const KEYBED_CLEAR := 0.010       # recessed felt key-dip clearance above the wooden keybed rail
const BLACK_WIDE := 0.55          # a black key's width, as a share of a white key's
const BLACK_LONG := 0.1           # metres of a black key, from the back
const BLACK_HIGH := 0.0135        # how far a black key stands above the white ones
const PRESS := 0.004              # a fingertip this far below a key's top presses it...
const LIFT := 0.0015              # ...and must come back up to this far below it to let it go
const NEAR := 0.35                # metres: a fingertip further from the keys than this is ignored
const AWAKE := 1.0                # metres: with no hand this near the keys, the piano does no work
const POINT_NEAR := 0.14          # controller knuckles this near the keys enter index-pointing mode...
const POINT_LEAVE := 0.175        # ...and must move past this hysteresis margin to leave it (no pose thrashing)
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

var app: Node
var prop: Node3D
var lid: Hinge
var keys_part: MeshInstance3D
var keys: MeshInstance3D          # the drawn keys
var length := 0.0                 # metres, along the keyboard
var depth := 0.0                  # metres, a white key from front to back
var high := 0.0                   # metres, a white key's thickness
var white_wide := 0.0
var midi: Array[int] = []         # each key's note, whites first then blacks
var spans: Array[Vector2] = []    # each key's left and right, along the keyboard
var black := []                   # black key index by the white key boundary it sits on, or -1
var down: Array[int] = []         # how many fingertips hold each key down
var _centre := Vector3()         # the middle of the keyboard's top, in the world
var _frame := Transform3D()       # the keyboard's frame: x along it (low to high), y up, z toward the player; origin at the front left of the white keys' tops
var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colours := PackedColorArray()
var _rest_verts := PackedVector3Array()
var _rest_normals := PackedVector3Array()
var _arrays := []
var lines: MeshInstance3D         # the keys' ink lines, which go down with them
var _line_verts := PackedVector3Array()
var _line_other := PackedFloat32Array()   # each corner's other end, and which side of the line it is
var _rest_line_verts := PackedVector3Array()
var _rest_line_other := PackedFloat32Array()
var _line_starts: Array[int] = [] # where each key's line corners start
var _line_arrays := []
var _held := {}                   # a fingertip (its hand, or a test's tip) -> the key it holds down
var _keys_moved := false          # a key went up or down this frame: the meshes go up once, at its end
var _previous_tips := {}
var _pointing := {}               # hand -> true while its finger points over the keys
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


func _folio_hand(hand: XRController3D) -> float:
	var line := _folio.to_local(hand.global_position) - _leaf_pivot
	return atan2(line.x, line.z)


func _fold_folio(angle_value: float) -> void:
	_leaf_angle = angle_value
	var turn := Basis(FOLIO_AXIS, _leaf_angle)
	_leaf.transform = Transform3D(turn, _leaf_pivot - turn * _leaf_pivot) * _leaf_rest
	if roll:
		if _folio_shut and _leaf_angle < FOLIO_SHUT * 0.45:
			_folio_shut = false
			if not roll.active:
				roll.toggle()
		elif not _folio_shut and _leaf_angle > FOLIO_SHUT * 0.55:
			_folio_shut = true
			roll.stop()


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

	white_wide = length / WHITE
	var steps := [2, 1, 2, 2, 1, 2, 2]   # A to B, B to C, C to D, ... G to A
	var names := "ABCDEFG"
	var note := FIRST
	var blacks := []   # [boundary, note]
	black.resize(WHITE + 1)
	black.fill(-1)
	for i in WHITE:
		midi.append(note)
		spans.append(Vector2(i * white_wide + GAP / 2.0, (i + 1) * white_wide - GAP / 2.0))
		var letter := names[i % 7]
		if i < WHITE - 1 and letter in "ACDFG":   # a black key follows A, C, D, F and G
			blacks.append([i + 1, note + 1])
		note += steps[i % 7]
	for b in blacks:
		black[b[0]] = midi.size()
		midi.append(b[1])
		spans.append(Vector2((b[0] - BLACK_WIDE / 2.0) * white_wide, (b[0] + BLACK_WIDE / 2.0) * white_wide))
	down.resize(midi.size())
	down.fill(0)

	var lip_high := maxf(high - KEYBED_CLEAR, 0.012)
	for k in midi.size():
		var white := k < WHITE
		var s := spans[k]
		var lo := Vector3(s.x, -lip_high, -depth) if white else Vector3(s.x, 0.0, -depth)
		var hi := Vector3(s.y, 0.0, 0.0) if white else Vector3(s.y, BLACK_HIGH, -depth + BLACK_LONG)
		_box(lo, hi, Color(0.96, 0.95, 0.9) if white else Color(0.20, 0.18, 0.23))
		_line_starts.append(_line_verts.size())
		_edges(lo, hi)
	_line_starts.append(_line_verts.size())
	_rest_verts = _verts.duplicate()
	_rest_normals = _normals.duplicate()
	_rest_line_verts = _line_verts.duplicate()
	_rest_line_other = _line_other.duplicate()
	_arrays.resize(Mesh.ARRAY_MAX)
	_arrays[Mesh.ARRAY_VERTEX] = _verts
	_arrays[Mesh.ARRAY_NORMAL] = _normals
	_arrays[Mesh.ARRAY_COLOR] = _colours
	keys = MeshInstance3D.new()
	keys.name = "piano keys drawn"
	keys.mesh = ArrayMesh.new()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	paint.roughness = 1.0
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	keys.material_override = paint
	add_child(keys)
	keys.global_transform = _frame

	# Dark recessed keybed felt well under the keys so depressed keys dip cleanly into the shadow slot
	# without ever clipping through the blue wooden keybed rail below.
	var felt := MeshInstance3D.new()
	felt.name = "piano keybed felt"
	felt.set_meta("no_ink", true)
	var felt_box := BoxMesh.new()
	var felt_depth := maxf(depth - 0.006, 0.02)
	felt_box.size = Vector3(length, maxf(KEYBED_CLEAR - 0.0005, 0.004), felt_depth)
	felt.mesh = felt_box
	var felt_mat := StandardMaterial3D.new()
	felt_mat.albedo_color = Color(0.11, 0.09, 0.14)
	felt_mat.roughness = 1.0
	felt_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	felt.material_override = felt_mat
	felt.position = Vector3(length * 0.5, -lip_high - felt_box.size.y * 0.5, -depth + felt_depth * 0.5)
	keys.add_child(felt)
	# Ink: lines round each key's top and down its front, as the build draws edges (bake_ink.py), in
	# one mesh. A silhouette round each key would be wider than the key and paint the keyboard black.
	_line_arrays.resize(Mesh.ARRAY_MAX)
	var idx := PackedInt32Array()
	for n in range(0, _line_verts.size(), 4):
		idx.append_array([n, n + 1, n + 2, n + 1, n + 3, n + 2])
	_line_arrays[Mesh.ARRAY_INDEX] = idx
	lines = MeshInstance3D.new()
	lines.name = "piano key lines"
	lines.mesh = ArrayMesh.new()
	lines.material_override = app.house.line_material
	# The line shader moves each corner at most 3 mm toward the eye, and keys going down rebuild the mesh
	# (and its box): a hair of margin covers it, as for every other line mesh (house.gd _line_mesh).
	lines.extra_cull_margin = 0.02
	keys.add_child(lines)
	app.house.line_nodes.append(lines)
	_commit()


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


# Twelve triangles of one key, 36 corners, so a key's corners are a run of 36 that move together.
func _box(lo: Vector3, hi: Vector3, colour: Color) -> void:
	var faces := [[Vector3.RIGHT, [1, 3, 7, 5]], [Vector3.LEFT, [0, 4, 6, 2]], [Vector3.UP, [2, 6, 7, 3]],
			[Vector3.DOWN, [0, 1, 5, 4]], [Vector3.BACK, [4, 5, 7, 6]], [Vector3.FORWARD, [0, 2, 3, 1]]]
	for f in faces:
		var c := []
		for i: int in f[1]:
			c.append(Vector3(hi.x if i & 1 else lo.x, hi.y if i & 2 else lo.y, hi.z if i & 4 else lo.z))
		for i in [0, 1, 2, 0, 2, 3]:
			_verts.append(c[i])
			_normals.append(f[0])
			_colours.append(colour)


# All nine visible edges of a key (top perimeter, front vertical corners, front bottom lip, and left/right
# bottom edges), as quads the line shader widens on screen, so both white and black keys carry complete
# moving ink borders that pivot with the key.
func _edges(lo: Vector3, hi: Vector3) -> void:
	var corner := func(i: int) -> Vector3: return Vector3(hi.x if i & 1 else lo.x, hi.y if i & 2 else lo.y, hi.z if i & 4 else lo.z)
	for e in [[2, 3], [6, 7], [2, 6], [3, 7], [4, 6], [5, 7], [4, 5], [0, 4], [1, 5]]:
		var a: Vector3 = corner.call(e[0])
		var b: Vector3 = corner.call(e[1])
		for c in [[a, b, 1.0], [a, b, -1.0], [b, a, -1.0], [b, a, 1.0]]:
			_line_verts.append(c[0])
			_line_other.append_array([c[1].x, c[1].y, c[1].z, c[2]])


func _commit() -> void:
	var mesh := keys.mesh as ArrayMesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays)
	_line_arrays[Mesh.ARRAY_VERTEX] = _line_verts
	_line_arrays[Mesh.ARRAY_CUSTOM0] = _line_other
	var line_mesh := lines.mesh as ArrayMesh
	line_mesh.clear_surfaces()
	line_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _line_arrays, [], {},
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)


func _key_xform(k: int, is_down: bool) -> Transform3D:
	if not is_down:
		return Transform3D.IDENTITY
	var white := k < WHITE
	var arm := maxf(depth if white else BLACK_LONG, 0.02)
	var drop := DIP if white else BLACK_DIP
	var turn := Basis(Vector3.RIGHT, atan2(drop, arm))
	var pivot := Vector3(0.0, 0.0, -depth)
	return Transform3D(turn, pivot - turn * pivot)


func _show_key(k: int, is_down: bool) -> void:
	var xf := _key_xform(k, is_down)
	var rot := xf.basis
	for i in range(k * 36, k * 36 + 36):
		_verts[i] = xf * _rest_verts[i]
		_normals[i] = rot * _rest_normals[i]
	_arrays[Mesh.ARRAY_VERTEX] = _verts
	_arrays[Mesh.ARRAY_NORMAL] = _normals
	for i in range(_line_starts[k], _line_starts[k + 1]):
		_line_verts[i] = xf * _rest_line_verts[i]
		var o := xf * Vector3(_rest_line_other[i * 4], _rest_line_other[i * 4 + 1], _rest_line_other[i * 4 + 2])
		_line_other[i * 4] = o.x
		_line_other[i * 4 + 1] = o.y
		_line_other[i * 4 + 2] = o.z
	if not _keys_moved:
		_keys_moved = true
		_commit_keys.call_deferred()


# Once a frame at most, after the frame's work: a chord, or a hand run along the keys, moves several keys
# in one frame, and each mesh is sent up whole.
func _commit_keys() -> void:
	if _keys_moved:
		_keys_moved = false
		_commit()


func key_is_down(k: int) -> bool:
	return down[k] > 0


# Where a fingertip pressing a key goes, in the world: `below` metres under the middle of its top.
func key_top(k: int, below := 0.0) -> Vector3:
	var x := (spans[k].x + spans[k].y) / 2.0
	var top := 0.0 if k < WHITE else BLACK_HIGH
	var z := -depth * 0.4 if k < WHITE else -depth + BLACK_LONG * 0.5
	return _frame * Vector3(x, top - below, z)


func lid_open() -> bool:
	return lid == null or lid.angle() > OPEN_ENOUGH


# The key under a point in the keyboard's frame, and how far below its top the point is (or -1, 0).
func _key_at(p: Vector3) -> Array:
	if p.x < 0.0 or p.x > length or p.z > 0.01 or p.z < -depth - 0.01 or p.y > 0.03 or p.y < -0.04:
		return [-1, 0.0]
	if p.z < -depth + BLACK_LONG:   # at the back, where the black keys are
		var b := clampi(roundi(p.x / white_wide), 0, WHITE)
		var k: int = black[b]
		if k >= 0 and p.x >= spans[k].x - 0.002 and p.x <= spans[k].y + 0.002:
			return [k, BLACK_HIGH - p.y]
	return [clampi(int(p.x / white_wide), 0, WHITE - 1), -p.y]


# The recorded note for a MIDI note, and how many semitones to pitch it: [sound name, semitones].
static func sample_for(note: int) -> Array:
	var root := clampi(LOWEST_NOTE + NOTE_STEP * roundi((note - LOWEST_NOTE) / float(NOTE_STEP)), LOWEST_NOTE, HIGHEST_NOTE)
	return ["piano_%s%d" % [NOTE_NAMES[root % 12], int(root / 12.0) - 1], note - root]


# The note for a key: the nearest recorded one, pitched to it. It rings while the key is down (_let_go
# damps it). The same key struck again strikes the same string: its old note fades out quickly under the
# new one, so quick repeats don't pile up into a roar.
func play(k: int, speed := 0.25) -> void:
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


func _press(k: int, speed: float) -> void:
	down[k] += 1
	if down[k] == 1:
		_show_key(k, true)
		play(k, speed)


func _let_go(k: int, damp := true) -> void:
	down[k] -= 1
	if down[k] == 0:
		_show_key(k, false)
		if damp:
			_damp(k)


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
		var found := _key_at(p) if playing else [-1, 0.0]
		var k: int = found[0]
		var below: float = found[1]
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


# A hand over the keys points its index finger, as at a button, so it plays with a fingertip.
# Measured from the pose-invariant controller knuckles with hysteresis so toggling the pose never shifts
# the measured bone across the threshold.
func _point_fingers() -> void:
	for c: XRController3D in app.hands:
		var already: bool = _pointing.get(c, false)
		var want := false
		if c.get_has_tracking_data() and Hands.model(c) and not app.grabber.holding.has(c):
			var margin := POINT_LEAVE if already else POINT_NEAR
			var y_low := -0.10 if already else -0.06
			var p := _frame.affine_inverse() * (c.global_transform * Hands.KNUCKLES)
			want = p.x > -margin and p.x < length + margin and p.z < margin and p.z > -depth - margin and p.y > y_low and p.y < margin
		if want != already:
			_pointing[c] = want
			if want:
				Hands.set_pose(c, self, "Sign 1", "Sign 1")
			else:
				Hands.clear_pose(c, self)


# Something thrown onto the keys plays the one it lands on: the key goes down and comes back up.
func hit(_by: Node3D, at: Vector3, speed: float) -> void:
	if keys == null or not lid_open():
		return
	var p := _frame.affine_inverse() * at
	p.y = minf(p.y, 0.0) - PRESS * 2.0
	var k: int = _key_at(p)[0]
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
	_folio_shut = false
	if roll:
		roll.stop()
		roll.book.choose(-roll.book.index)
		roll.duet = roll.book.current.recording != null
	if _leaf:
		_fold_folio(0.0)
	for who in _held.keys():
		_let_go(_held[who])
	_held.clear()
	if lid:
		lid.set_angle(START)
