# One action shared by the upright and the church manuals. The instrument
# owns its sound, case and wake-up policy. Hands, ink and key travel agree.
extends Node3D

signal key_pressed(key: int, speed: float)
signal key_released(key: int)

const GAP := 0.0016               # metres between two white keys
const DIP := 0.009                # how far a white key's front lip pivots down
const BLACK_DIP := 0.0072         # how far a black key's front nose pivots down
const KEYBED_CLEAR := 0.010       # recessed felt key-dip clearance above the wooden keybed rail
const BLACK_WIDE := 0.55          # a black key's width, as a share of a white key's
const BLACK_LONG := 0.1           # metres of a black key, from the back
const BLACK_HIGH := 0.0135        # how far a black key stands above the white ones
const PRESS := 0.004              # a fingertip this far below a key's top presses it...
const LIFT := 0.0015              # ...and must come back up to this far below it to let it go
const POINT_NEAR := 0.14          # controller knuckles this near the keys enter index-pointing mode...
const POINT_LEAVE := 0.175        # ...and must move past this hysteresis margin to leave it (no pose thrashing)

var white_count: int
var app: Node
var keys: MeshInstance3D          # the drawn keys
var length := 0.0                 # metres, along the keyboard
var depth := 0.0                  # metres, a white key from front to back
var high := 0.0                   # metres, a white key's thickness
var white_wide := 0.0
var midi: Array[int] = []         # each key's note, whites first then blacks
var spans: Array[Vector2] = []    # each key's left and right, along the keyboard
var black := []                   # black key index by the white key boundary it sits on, or -1
var down: Array[int] = []         # how many fingertips hold each key down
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
var _keys_moved := false          # a key went up or down this frame: the meshes go up once, at its end
var _pointing := {}               # hand -> true while its finger points over the keys
var _fine: GDScript               # draws the keys on the PC...
var _fine_starts: PackedInt32Array   # ...and where each key's corners start in its mesh


func build_action(first: int, whites: int) -> void:
	white_count = whites
	white_wide = length / white_count
	var note := first
	var blacks := []   # [boundary, note]
	black.resize(white_count + 1)
	black.fill(-1)
	for i in white_count:
		midi.append(note)
		spans.append(Vector2(i * white_wide + GAP / 2.0, (i + 1) * white_wide - GAP / 2.0))
		var sharp := note % 12 != 4 and note % 12 != 11
		if i < white_count - 1 and sharp:
			blacks.append([i + 1, note + 1])
		note += 2 if sharp else 1
	for b in blacks:
		black[b[0]] = midi.size()
		midi.append(b[1])
		spans.append(Vector2((b[0] - BLACK_WIDE / 2.0) * white_wide, (b[0] + BLACK_WIDE / 2.0) * white_wide))
	down.resize(midi.size())
	down.fill(0)

	var lip_high := maxf(high - KEYBED_CLEAR, 0.012)
	for k in midi.size():
		var white := k < white_count
		var s := spans[k]
		var lo := Vector3(s.x, -lip_high, -depth) if white else Vector3(s.x, 0.0, -depth)
		var hi := Vector3(s.y, 0.0, 0.0) if white else Vector3(s.y, BLACK_HIGH, -depth + BLACK_LONG)
		_box(lo, hi, Color(0.96, 0.95, 0.9) if white else Color(0.20, 0.18, 0.23))
		_line_starts.append(_line_verts.size())
		_edges(lo, hi, Vector2(0.0022, 0.0085) if Settings.pc_detail and not white else Vector2.ZERO)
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
	if Settings.pc_detail:
		_fine = load("res://lib/pc_shapes/records.gd")
		_fine_starts = _fine.keys(self)
	_commit()


# Twelve triangles of one key, 36 corners, so a key's corners are a run of 36 that move together.
func _box(lo: Vector3, hi: Vector3, colour: Color) -> void:
	var faces := [[Vector3.RIGHT, [1, 3, 7, 5]], [Vector3.LEFT, [0, 4, 6, 2]], [Vector3.UP, [2, 6, 7, 3]],
			[Vector3.DOWN, [0, 1, 5, 4]], [Vector3.BACK, [4, 5, 7, 6]], [Vector3.FORWARD, [0, 2, 3, 1]]]
	for f in faces:
		var c := []
		for i: int in f[1]:
			c.append(Vector3(hi.x if i & 1 else lo.x, hi.y if i & 2 else lo.y, hi.z if i & 4 else lo.z))
		# Godot fronts are clockwise. On a double-sided material a backwards
		# winding flips the normal and lights the gaps instead of the ivory.
		for i in [0, 2, 1, 0, 3, 2]:
			_verts.append(c[i])
			_normals.append(f[0])
			_colours.append(colour)


# All nine visible edges of a key (top perimeter, front vertical corners, front bottom lip, and left/right
# bottom edges), as quads the line shader widens on screen, so both white and black keys carry complete
# moving ink borders that pivot with the key. `slope`: how far its top is drawn in at the sides and the front.
func _edges(lo: Vector3, hi: Vector3, slope: Vector2) -> void:
	var corner := func(i: int) -> Vector3:
		var in_by := slope if i & 2 else Vector2.ZERO
		return Vector3(hi.x - in_by.x if i & 1 else lo.x + in_by.x, hi.y if i & 2 else lo.y, hi.z - in_by.y if i & 4 else lo.z)
	for e in [[2, 3], [6, 7], [2, 6], [3, 7], [4, 6], [5, 7], [4, 5], [0, 4], [1, 5]]:
		var a: Vector3 = corner.call(e[0])
		var b: Vector3 = corner.call(e[1])
		for c in [[a, b, 1.0], [a, b, -1.0], [b, a, -1.0], [b, a, 1.0]]:
			_line_verts.append(c[0])
			_line_other.append_array([c[1].x, c[1].y, c[1].z, c[2]])


func _commit() -> void:
	if _fine == null:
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
	var white := k < white_count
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
	if _fine:
		_fine.move_key(keys, _fine_starts[k], _fine_starts[k + 1], xf)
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
	var top := 0.0 if k < white_count else BLACK_HIGH
	var z := -depth * 0.4 if k < white_count else -depth + BLACK_LONG * 0.5
	return _frame * Vector3(x, top - below, z)


# Measure from the top of the key at rest so it stays down as it pivots
# away from the finger. Return the key and depth without allocating a pair.
func contact(p: Vector3) -> Vector2:
	if p.x < 0.0 or p.x > length or p.z > 0.01 or p.z < -depth - 0.01 or p.y > 0.03 or p.y < -0.04:
		return Vector2(-1.,0.)
	if p.z < -depth + BLACK_LONG:   # at the back, where the black keys are
		var b := clampi(roundi(p.x / white_wide), 0, white_count)
		var k: int = black[b]
		if k >= 0 and p.x >= spans[k].x - 0.002 and p.x <= spans[k].y + 0.002:
			return Vector2(k, BLACK_HIGH - p.y)
	return Vector2(clampi(int(p.x / white_wide), 0, white_count - 1), -p.y)


func _press(k: int, speed: float) -> void:
	down[k] += 1
	if down[k] == 1:
		_show_key(k, true)
		key_pressed.emit(k, speed)


func _let_go(k: int, damp := true) -> void:
	down[k] -= 1
	if down[k] == 0:
		_show_key(k, false)
		if damp:
			key_released.emit(k)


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
