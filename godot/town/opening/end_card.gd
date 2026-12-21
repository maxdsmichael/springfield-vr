extends MeshInstance3D
## A still video frame on the opening set. The house TV material handles the glass.

const HALF := Vector2(2.49, 2.0)
const RINGS := 12
const SLICES := 144


class Caption extends Control:
	const CODE := preload("res://town/opening/project_qr.svg")
	const YELLOW := Color("ffdc4b")
	var closing: bool

	func _line(words: String, baseline: int, pixels: int) -> void:
		draw_string(ThemeDB.fallback_font, Vector2(0, baseline), words,
				HORIZONTAL_ALIGNMENT_CENTER, 1280, pixels, YELLOW)

	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1280, 960), Color("496de3"))
		_line("SPRINGFIELD VR", 181, 102)
		draw_texture(CODE, Vector2(640, 451) - CODE.get_size() * .5)
		_line("A free VR experience.", 765, 65)
		if closing:
			_line("Available now on GitHub", 845, 65)


func setup(tube: ArrayMesh, last: bool) -> void:
	# Draw once at startup. The text and the code travel through a single
	# video input and stay fixed on the glass when the last line appears.
	var frame := SubViewport.new()
	frame.size = Vector2i(1280, 960)
	frame.disable_3d = true
	frame.gui_disable_input = true
	frame.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(frame)
	var caption := Caption.new()
	caption.closing = last
	frame.add_child(caption)
	var picture := ShaderMaterial.new()
	picture.shader = preload("res://shaders/tv_screen.gdshader")
	picture.set_shader_parameter(&"tex", frame.get_texture())
	picture.set_shader_parameter(&"mode", 1)
	picture.set_shader_parameter(&"polished", Settings.pc_detail)
	mesh = tube
	material_override = picture
	position = Vector3(-.49, -.18, .01)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_meta(&"no_ink", true)


# Match the round mask in tv.gd. The opening cabinet is a little taller
# than the living room set. Allow for the video shader's 0.94 vertical
# crop so the projected picture uses square pixels before the glass bows.
static func glass() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_uv(Vector2(.5, .5))
	surface.set_normal(Vector3.BACK)
	surface.add_vertex(Vector3(0, 0, .29))
	for ring in range(1, RINGS + 1):
		for i in SLICES:
			var ray := Vector2.from_angle(i * TAU / SLICES)
			var radius := pow(absf(ray.x) ** 5 + absf(ray.y) ** 5, -.2)
			var p := ray * radius * HALF * (float(ring) / RINGS)
			var depth := .29 - .03 * p.x * p.x - .034 * p.y * p.y
			surface.set_uv(Vector2(.5, .5) + p * Vector2(.94 * 3.0 / 4.0, -1) / (2 * HALF.y))
			surface.set_normal(Vector3(.06 * p.x, .068 * p.y, 1).normalized())
			surface.add_vertex(Vector3(p.x, p.y, depth))
			var a := 1 + (ring - 1) * SLICES + i
			var b := 1 + (ring - 1) * SLICES + (i + 1) % SLICES
			surface.add_index(0 if ring == 1 else a - SLICES)
			surface.add_index(b)
			surface.add_index(a)
			if ring > 1:
				surface.add_index(a - SLICES)
				surface.add_index(b - SLICES)
				surface.add_index(b)
	return surface.commit()
