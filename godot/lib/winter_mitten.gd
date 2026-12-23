# One knitted shell per hand. Bind it in the open pose so XR Tools can still
# point, make a fist and wrap a handle. The rail reuses the unposed mesh.
extends RefCounted

const STITCHES := 24
const RED := Color("#DB3046")
const RIB := Color("#982640")
const CREAM := Color("#FFF1C7")
# One quarter of the eight-point star. Mirror the stitches at each axis.
const FLAKE := [
	"##########",
	"##..#..#..",
	"#.##.##...",
	"#.##..#...",
	"##..##....",
	"#.#.###...",
	"#.##.###..",
	"##....###.",
	"#......##.",
	"#.........",
]
var _cloth := SurfaceTool.new()
var _hand: Skeleton3D
var _side: float
var _count := 0
var _cap := true


static func wool(ink: Material) -> StandardMaterial3D:
	if Settings.pc_detail:
		return load("res://lib/pc_shapes/toolbox.gd").wool(ink)
	var knit := Image.create(64, 64, false, Image.FORMAT_RGB8)
	knit.fill(RED)
	for y in range(-9, 10):
		for x in range(-9, 10):
			if FLAKE[absi(y)][absi(x)] == "#":
				knit.set_pixel(32 + x, 32 + y, CREAM)
	for x in range(4, 64, 8):
		for y in [18, 46]:
			knit.fill_rect(Rect2i(x - 1, y, 3, 1), CREAM)
			knit.fill_rect(Rect2i(x, y - 1, 1, 3), CREAM)
	knit.set_pixel(0, 0, Color.WHITE)   # the ribbing gets its colour from the yarn
	knit.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(knit)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.next_pass = ink
	return mat


func sew(wrap: FingerWrap, material: Material) -> MeshInstance3D:
	_hand = wrap.get_skeleton()
	_side = 1 if Hands.side(wrap.hand) == "right" else -1
	var saved := {}
	for finger: String in wrap._poses:
		saved[finger] = wrap._pose_of(finger)
		wrap._bend(finger, 0, 1)
	var skin := Skin.new()
	var local := Hands.collision_hand(wrap.hand).global_transform.affine_inverse() * _hand.global_transform
	for bone in _hand.get_bone_count():
		skin.add_bind(bone, (local * _hand.get_bone_global_pose(bone)).affine_inverse())
	for finger: String in saved:
		wrap._put_back(finger, saved[finger])

	var mitten := MeshInstance3D.new()
	mitten.mesh = load("res://lib/pc_shapes/toolbox.gd").mitten(_hand, _side, material) if Settings.pc_detail else _shell(material)
	mitten.skin = skin
	mitten.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mitten


func _shell(material: Material) -> ArrayMesh:
	_cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cloth.set_material(material)
	# Sizes here are millimetres in the collision hand's frame. Each row
	# runs round the hand from the palm, across the back and round again.
	_row(Vector3(10, 0, 94), 0, 0, "Wrist", Color("#42172E"))
	_row(Vector3(10, 0, 103), 33, 43, "Wrist", RIB)
	_row(Vector3(10, 0, 99), 37, 47, "Wrist", CREAM)
	_row(Vector3(10, 0, 91), 38, 48, "Wrist", CREAM)
	_row(Vector3(10, 0, 89), 37, 47, "Wrist", RIB)
	_row(Vector3(10, 0, 69), 37, 47, "Wrist", RIB)
	_row(Vector3(10, 0, 67), 38, 48, "Wrist", CREAM)
	_row(Vector3(10, 0, 58), 38, 48, "Wrist", CREAM)
	_row(Vector3(10, 0, 55), 31, 42, "Wrist", RIB)
	_row(Vector3(10, 0, 51), 29, 42, "Wrist")
	_row(Vector3(12, 0, 17), 27, 48, "Wrist")
	_row(Vector3(15, 0, -26), 24, 51, "Wrist")
	_row(Vector3(15, 0, -49), 22, 52, "Proximal", RED, .15)
	_row(Vector3(8, 0, -74), 20, 52, "Intermediate", RED, .54)
	_row(Vector3(-8, 0, -94), 19, 49, "Distal", RED, .95)
	_row(Vector3(-27, 0, -104), 16, 43, "Distal", RED, 1.27)
	_row(Vector3(-39, 0, -108), 11, 33, "Distal", RED, 1.32)
	_row(Vector3(-46, 0, -110), 0, 0, "Distal", RED, 1.36)
	# A separate thumb gusset moves with the three thumb joints.
	_row(Vector3(2, 24, 37), 0, 0, "Thumb_Metacarpal")
	_row(Vector3(0, 32, 30), 23, 24, "Thumb_Metacarpal")
	_row(Vector3(-4, 47, 14), 22, 22, "Thumb_Proximal", RED, .38)
	_row(Vector3(-18, 65, -19), 21, 20, "Thumb_Distal", RED, .43)
	_row(Vector3(-29, 76, -44), 18, 17, "Thumb_Distal", RED, .43)
	_row(Vector3(-33, 80, -52), 12, 12, "Thumb_Distal", RED, .43)
	_row(Vector3(-36, 82, -58), 0, 0, "Thumb_Distal", RED, .43)
	_cloth.generate_normals()
	return _cloth.commit()


func _row(centre: Vector3, depth: float, width: float, joint: String, yarn := RED, tilt := 0.0) -> void:
	var thumb := joint.begins_with("Thumb")
	var fixed := thumb or joint == "Wrist"
	# All three fingers share one pocket. Follow the index as it reaches
	# for a button, or the other fingers pull the fabric back into a spike.
	var base := Hands.bone_index(_hand, joint if fixed else "Index_" + joint)
	_cloth.set_bones(PackedInt32Array([base, 0, 0, 0]))
	_cloth.set_weights(PackedFloat32Array([1, 0, 0, 0]))
	var across := Vector3(cos(tilt), 0, -sin(tilt))
	for i in STITCHES + 1:
		var u := float(i) / STITCHES
		var angle := TAU * (u - .5)
		var side := sin(angle)
		var p := centre + across * cos(angle) * depth + Vector3.UP * side * width
		p.x *= _side
		var motif := not thumb and yarn == RED
		var shade := .78 + .22 * maxf(0, cos(angle)) + .06 * side
		if yarn == RIB and i % 2 == 0 and width > 0:
			shade *= .8
		_cloth.set_color((Color.WHITE if motif else yarn) * Color(shade, shade, shade))
		_cloth.set_uv(Vector2(u, clampf(.51 - p.z / 192, .03, .97)) if motif else Vector2(.0078, .0078))
		_cloth.add_vertex(p * .001)
		if i > 0:
			var a := _count - STITCHES - 2
			var b := _count - 1
			if not _cap:
				_triangle(a, a + 1, b)
			if width > 0:
				_triangle(b, a + 1, b + 1)
		_count += 1
	_cap = width == 0


func _triangle(a: int, b: int, c: int) -> void:
	_cloth.add_index(a)
	_cloth.add_index(b if _side > 0 else c)
	_cloth.add_index(c if _side > 0 else b)
