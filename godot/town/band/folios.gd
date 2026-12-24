# Printed once at setup. A single mesh per stand holds both open pages
# and a flexible leaf with different printing on the front and back.
extends RefCounted
const Parts := preload("res://town/band/parts.gd")
const Notation := preload("res://town/band/notation.gd")
var _full := Notation.CONDUCTOR
const PAPER := """
shader_type spatial;
render_mode cull_disabled, unshaded;
uniform sampler2DArray music : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float ink = 1.0;
uniform float first = 0.0;
uniform float turn = -1.0;
varying float number;
varying float fold;
varying float side;
void vertex() {
	float part = UV2.x;
	float t = max(turn, 0.0);
	float u = UV.x;
	float width = abs(VERTEX.x);
	float z = 0.0025 * sin(3.14159 * u);
	fold = 1.0;
	side = 0.0;
	if (part > 1.5) {
		if (turn < 0.0) {
			VERTEX = vec3(0.0);
		} else {
			float a = 3.14159 * t + sin(3.14159*t) * (0.54 - 0.81*u + 0.19*(0.5-UV.y));
			VERTEX.x = width * cos(a);
			VERTEX.z = 0.001 + width * sin(a) + z;
			side = 1.0;
			fold = 0.87 + 0.13 * cos(2.0 * a - 1.3*u);
		}
		number = first + 1.0;
	} else {
		VERTEX.z = z;
		number = first + part + ((turn >= 0.0 && part > 0.5) ? 2.0 : 0.0);
		if (part < 0.5) UV.x = 1.0 - u;
		fold -= (1.0-smoothstep(0.0,0.14,u))*0.17;
		if (turn >= 0.0) {
			float towards = (part > 0.5) ? t : (1.0-t);
			fold -= .16*(1.0-smoothstep(0.0, .46, towards + .22*u));
		}
	}
}
void fragment() {
	vec2 pos = UV;
	float layer = number;
	if (side > 0.5 && !FRONT_FACING) {
		layer += 1.0;
		pos.x = 1.0-pos.x;
	}
	float tone = texture(music, vec3(pos,layer)).r;
	// Preserve hairlines when an entire orchestral system lands on
	// only a few screen pixels. Leave the paper and full blacks intact.
	tone = pow(tone, ink);
	float edge = smoothstep(0.0,0.006,min(min(pos.x,1.0-pos.x),min(pos.y,1.0-pos.y)));
	vec3 sheet = vec3(0.984,0.916,0.741) * mix(0.81, 1.0, edge) * (1.0-pos.y*0.04);
	ALBEDO = mix(vec3(.012,.010,.024),sheet,tone)*fold;
}
"""
static var _shader: Shader
var books: Array[MeshInstance3D] = []
var leaves: Array[ShaderMaterial] = []
var _offset := PackedInt32Array()
var _turn := PackedFloat32Array()
var spreads: Array[PackedFloat32Array] = []


static func _book(size: Vector2) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		for k in 32:
			# Clockwise from the printed face, viewed from +Z.
			for p: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE,
					Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
				var u := (k + p.x) / 32.
				surface.set_uv(Vector2(u, p.y))
				surface.set_uv2(Vector2(i, 0.))
				surface.add_vertex(Vector3(size.x * u * (-1 if i == 0 else 1), size.y * (.5 - p.y), 0))
	return surface.commit()


func build(parent: Node3D, score: Parts, desks: Dictionary) -> void:
	# A very long rest in a small MIDI can otherwise request thousands
	# of texture layers. Keep playback available even without printing.
	if score.measures > 512:
		push_warning("The school prints up to 512 bars. Playing without printed parts.")
		return
	if _shader == null:
		_shader = Shader.new()
		_shader.code = PAPER
	var part := _book(Vector2(.23, .302))
	var full := _book(Vector2(.34 if score.orchestra else .428, .479))
	var notation := Notation.new()
	_full = score.lines.size()
	if score.orchestra:
		spreads = score.turns
	else:
		notation.read(score)
		spreads = notation.spreads
	for i in _full + 1:
		var title := score.titles[i] if score.orchestra else notation.title(i)
		var count := 2 * spreads[i].size()
		var music := Texture2DArray.new()
		var images: Array[Image] = []
		# Keep a similarly sized library for longer local arrangements.
		var resolution := clampi(floori(10. * sqrt(64. / score.measures)), 4, 10)
		for page in count:
			if score.orchestra:
				var sheet := Image.load_from_file(score.page_file(i, page))
				if sheet == null or sheet.is_empty():
					push_error("Unreadable page for " + title)
					return
				sheet.convert(Image.FORMAT_R8)
				sheet.generate_mipmaps()
				images.append(sheet)
			else:
				images.append(notation.sheet(i, page, resolution))
		if music.create_from_images(images) != OK:
			push_error("Could not bind the music for " + title)
		var material := ShaderMaterial.new()
		material.shader = _shader
		if score.orchestra:
			material.set_shader_parameter(&"ink", 3.45 if i == _full else 1.72)
		material.set_shader_parameter(&"music", music)
		leaves.append(material)
		_offset.append(-1)
		_turn.append(-1.)
		var book := MeshInstance3D.new()
		book.mesh = full if i == _full else part
		book.name = title
		book.material_override = material
		book.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		book.set_meta(&"no_ink", true)
		book.extra_cull_margin = .43
		book.transform = desks[i].translated_local(Vector3(0, .006, .011))
		parent.add_child(book)
		books.append(book)
	show_beat(0.)


func show_beat(beat: float) -> void:
	for i in books.size():
		# The page lands just ahead of the new downbeat. Stagger the
		# desks a little, as players don't all turn at the same instant.
		var q := maxf(0., beat + (.08 if i == _full else .09 * (i % 5)))
		var index := maxi(0, _offset[i] / 2)
		if q < spreads[i][index]:
			index = 0
		while index + 1 < spreads[i].size() and q >= spreads[i][index + 1]:
			index += 1
		var first := index * 2
		if first != _offset[i]:
			leaves[i].set_shader_parameter(&"first", float(first))
			_offset[i] = first
		var turn := -1.
		if index + 1 < spreads[i].size():
			var left := spreads[i][index + 1] - q
			if left < 1.36:
				turn = 1. - smoothstep(0., 1.36, left)
		if _turn[i] != turn:
			leaves[i].set_shader_parameter(&"turn", turn)
			_turn[i] = turn
