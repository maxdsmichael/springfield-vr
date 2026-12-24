# Fires: the coals of the barbecue and of the hearth, the burners of the furnace, the wick of a candle, and their flames.
const Drawn := preload("res://lib/pc_shapes/drawn.gd")
const STEEL := Color(.38, .41, .44)      # of the barbecue's grate
const ASH := Color(.55, .53, .52)
const IRON := Color("3d4449")            # of the furnace's burners
const PLATE := Color("8b949b")
const BRASS := Color("c79a45")
const COPPER := Color("b8693f")
const KNOB := Color("a3352c")
const SOOT := Color("17151b")
const WAXED := Color("e6d9b4")
const CHAR := Color(.14, .12, .12)
# Where each briquette came to rest: east, up and south of the middle of the grate in millimetres, and how it is turned
# in degrees. The heap was shaken down once, so that none floats and none sticks in another.
const HEAP := [
	[5, 20, 11, -2, -168, 0], [76, 21, 11, 2, 105, 0], [27, 19, 71, -2, 11, 0], [-48, 20, 59, -2, -70, 0], [-76, 21, -15, 2, 28, 0],
	[-26, 19, -67, 2, -133, 0], [51, 21, -64, -2, -61, 0], [144, 21, 15, -2, -79, 0], [94, 19, 95, 2, -178, 0], [33, 21, 147, -2, 54, 0],
	[-37, 20, 131, 2, 143, 0], [-103, 19, 93, -2, -66, 0], [-128, 21, 33, -2, -153, 0], [-137, 20, -50, -2, 136, 0], [-111, 43, -75, -14, -12, -13],
	[-24, 21, -136, 2, -86, 0], [40, 20, -131, -2, 0, 0], [119, 19, -74, 2, -150, 0], [147, 41, -42, 14, 12, -10], [36, 46, 34, -8, -78, -5],
	[-41, 44, 18, 10, -155, 8], [5, 42, -40, 11, 16, -5], [100, 42, 47, 20, 17, -4], [-13, 43, 100, 15, 123, -5], [-84, 50, 66, -12, 136, 3],
	[-102, 49, -5, 21, -52, 6], [-52, 42, -84, 21, -85, 19], [40, 50, -100, -2, -26, 0], [83, 44, -39, -10, -165, 22]]
# How wide a flame is on its way up: (how wide, how far up). One on a wick has a round foot, one between coals a wide one.
const DROP := [Vector3(0, 0, 0), Vector3(.5, .035, 0), Vector3(.84, .11, 0), Vector3(1, .24, 0), Vector3(.9, .41, 0), Vector3(.62, .6, 0),
		Vector3(.3, .79, 0), Vector3(.1, .92, 0), Vector3(0, 1, 0)]
const TONGUE := [Vector3(.84, 0, 0), Vector3(1, .12, 0), Vector3(.95, .24, 0), Vector3(.76, .4, 0), Vector3(.5, .57, 0), Vector3(.27, .74, 0),
		Vector3(.1, .89, 0), Vector3(0, 1, 0)]
const SOFT_TONGUE := [Vector3(.84, 0, 0), Vector3(1, .12, 0), Vector3(.95, .24, 0), Vector3(.78, .4, 0), Vector3(.55, .57, 0), Vector3(.34, .74, 0),
		Vector3(.19, .87, 0), Vector3(.08, .955, 0), Vector3(0, 1, 0)]
# The middle of a fire is the hottest from wherever you look, its outline and its tips the coolest. UV.y is how high in the
# fire a point is, UV2 how far from the middle, 1 at the skin of the main tongue, UV.x the number of the fire. It sways by itself.
const FLAME := """
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_prepass_alpha;

uniform vec4 edge : source_color;
uniform vec4 heart : source_color;
uniform vec4 foot : source_color;
uniform vec4 tip : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform float foot_high = 0.1;    // how far up the colour of the foot reaches
uniform float fade = 0.1;         // how far up it is no longer see-through
uniform float sway = 0.01;        // metres at the tip
uniform float shine = 1.3;
uniform float opacity = 1.0;
varying flat mat3 turn;           // how this fire stands. fragment() knows only the turn of a whole MultiMesh, not of one copy in it

void vertex() {
	turn = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	float own = MODEL_MATRIX[3].x * 31.0 + MODEL_MATRIX[3].z * 47.0 + UV.x * 2.4;
	float up = UV.y;
	VERTEX.x += sway * up * up * (sin(TIME * 5.3 - up * 4.6 + own) + 0.45 * sin(TIME * 9.1 - up * 8.0 + own * 1.7));
	VERTEX.z += sway * up * up * (cos(TIME * 4.7 - up * 4.2 + own * 1.3) + 0.45 * cos(TIME * 8.3 - up * 7.0 + own * 2.1));
}

void fragment() {
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz * turn);
	vec2 to = eye.xz / max(length(eye.xz), 0.001);
	float level = min(1.0, 1.6 * length(eye.xz));      // 0 when you look down on it
	float off = length(UV2 - to * dot(UV2, to) * level);
	float up = UV.y;
	float hot = smoothstep(0.08, 0.62, 1.0 - length(vec2(off * 1.2, (up - 0.25) * 1.9)));
	vec3 c = mix(edge.rgb, mix(edge.rgb, heart.rgb, 0.45), smoothstep(0.12, 0.34, 1.0 - off - 0.9 * up * up * up));
	c = mix(c, heart.rgb, hot);
	c = mix(foot.rgb * mix(0.75, 1.15, 1.0 - off), c, smoothstep(foot_high * 0.45, foot_high, up));
	if (tip.a > 0.0) {
		c = mix(c, tip.rgb, tip.a * smoothstep(0.72, 0.94, up));
	}
	float rim_alpha = mix(smoothstep(1.05, 0.25, off * 0.75), 1.0, step(0.99, opacity));
	ALBEDO = c * mix(1.0, shine, hot);
	ALPHA = smoothstep(fade * 0.3 - 0.001, fade, up) * opacity * mix(0.55, 1.0, rim_alpha);
}
"""
# Lighter fluid on the coals: a clear film that spreads from the middle and mirrors the light from above.
const FILM := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, shadows_disabled;

uniform float soak : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float round = atan(p.y, p.x);
	float edge = soak * (1.0 + 0.10 * sin(round * 5.0) + 0.05 * sin(round * 11.0));
	float wet = 1.0 - smoothstep(edge - 0.10, edge, length(p));
	vec3 to = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float spot = smoothstep(0.84, 1.0, dot(to, normalize(vec3(-0.35, 0.86, 0.10 + 0.04 * sin(TIME * 0.9 + p.x * 7.0)))));
	ALBEDO = (vec3(0.42, 0.52, 0.72) * smoothstep(0.1, 1.0, to.y) * (0.07 + 0.5 * rim) + vec3(0.80, 0.86, 0.95) * spot * spot * 0.7) * wet;
}
"""
# Embers under the logs, as shaders/hearth_embers.gdshader has them, but with ash and light on them where they do not glow.
const EMBERS := """
shader_type spatial;

uniform float heat : hint_range(0.0, 1.0) = 0.0;

varying vec3 at;
varying float top;

void vertex() {
	at = VERTEX;
	top = NORMAL.y;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float bed = step(1.5, UV.x);
	float own = fract(UV.x) * 6.283;
	// Two maps that run down the sides in different ways, so neither draws streaks.
	float grain = 0.5 * noise((at.xz + at.y * vec2(0.9, -0.5)) * 170.0 + own) + 0.5 * noise((at.zy + at.x * vec2(-0.6, 0.8)) * 210.0) - 0.5;
	float drift = noise(at.xz * 17.0 + vec2(TIME * 0.17, -TIME * 0.11)) - 0.5 + 0.10 * sin(TIME * (0.7 + fract(UV.x) * 0.8) + own);
	// A lump glows from below and in its cracks, the ash from the middle out.
	float lump = 0.56 - 0.60 * top + 0.34 * UV.y + 0.40 * drift + 0.80 * grain;
	float ground = 0.04 + 0.70 * UV.y + 0.45 * drift + 0.30 * grain;
	float glow = heat * mix(lump, ground, bed);
	vec3 cold = mix(vec3(0.050, 0.040, 0.038), vec3(0.32, 0.29, 0.28), max(bed, 0.55 * smoothstep(0.35, 1.0, top + 0.5 * grain)));
	ALBEDO = cold * (1.0 + 0.5 * grain) * (1.0 - mix(0.9, 0.82, bed) * heat);      // the light of the flames would bleach it
	vec3 c = mix(vec3(0.0), vec3(0.17, 0.010, 0.002), smoothstep(0.06, 0.24, glow));
	c = mix(c, vec3(0.72, 0.055, 0.004), smoothstep(0.24, 0.46, glow));
	c = mix(c, vec3(1.0, 0.28, 0.018), smoothstep(0.46, 0.72, glow));
	c = mix(c, vec3(1.0, 0.60, 0.11), smoothstep(0.80, 1.15, glow));
	EMISSION = c * 1.2;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
"""


# The wire grate that lies in the bowl: a hoop, bars across it, and two stronger bars that carry them.
static func grate(part: MeshInstance3D) -> void:
	var d := Drawn.new()
	d.made = {STEEL: "steel"}
	var reach := .1875
	d.hoop(Vector3.ZERO, Vector3.UP, reach, .0042, STEEL, 48, 8)
	for k in range(-8, 9):
		var z := k * .0212
		var half := sqrt(reach * reach - z * z)
		d.strut(Vector3(-half, 0, z), Vector3(half, 0, z), .0028, STEEL, 8)
	for x: float in [-.088, .088]:
		var half := sqrt(reach * reach - x * x)
		d.pipe(Drawn.bend([Vector3(x, 0, -half), Vector3(x, -.0062, -half + .012), Vector3(x, -.0062, half - .012), Vector3(x, 0, half)], .008), .0034, .0034, STEEL, 8)
	d.dress(part)


# What the last fire left at the bottom of the bowl. Its edge runs unevenly up the wall.
static func ash(part: MeshInstance3D) -> void:
	var d := Drawn.new()
	d.made = {ASH: "soil"}
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for j in 7:
		var ring := PackedVector3Array()
		for i in 40:
			var a := TAU * i / 40
			var reach := .176 + .007 * sin(a * 3.0 + .6) + .005 * sin(a * 5.0 + 2.0)
			var r := reach * (1.0 - j / 6.0)
			var wall := -.0025 + (reach - .172) * .5
			var bump := .003 * sin(a * 3.0 + r * 31.0) + .002 * sin(a * 6.0 - r * 47.0)
			ring.push_back(Vector3(cos(a) * r, lerpf(wall, -.0045 + bump, smoothstep(0, .3, j / 6.0)), -sin(a) * r))
		rings.push_back(ring)
		tints.push_back(ASH)
	d.skin(rings, tints)
	d.dress(part)


# Pillow briquettes with a belt where the two halves of their mould met, and ash on their upper side: much on some, a
# little on most. The script paints the two and makes them glow. The corners only say how dark a spot is, and in UV.x how
# hot: a coal glows underneath and between its neighbours.
static func coals(part: MeshInstance3D, black: StandardMaterial3D, grey: StandardMaterial3D) -> void:
	var shapes: Array[Drawn] = [_pillow(.015, 0.0), _pillow(.019, .0), _pillow(.015, .009)]
	var mesh := ArrayMesh.new()
	for ashen in 2:
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var heats := PackedVector2Array()
		var indices := PackedInt32Array()
		for n in HEAP.size():
			var c: Array = HEAP[n]
			var shape := shapes[n % 3 if n % 4 else 0]
			var pose := Transform3D(Basis.from_euler(Vector3(c[3], c[4], c[5]) * (PI / 180.0)).scaled(Vector3.ONE * (1.0 + .06 * sin(n * 2.17))), Vector3(c[0], c[1], c[2]) * .001)
			var dust := 1.0 if n % 3 == 0 else .62 + .14 * sin(n * 1.9)
			var first := points.size()
			for i in shape._points.size():
				var at := pose * shape._points[i]
				var out := (pose.basis * shape._normals[i]).normalized()
				var deep := 1.0 - smoothstep(.004, .062, at.y)
				var top := smoothstep(-.1, .8, out.y)
				var spot := sin(at.x * 160.0 + n) * cos(at.z * 170.0)
				var tone := lerpf(.72, 1.0, top) * lerpf(1.0, .8, deep)
				if ashen:      # the grey starts as dark as the black that it lies on
					tone *= lerpf(.41, dust, smoothstep(.5, .95, shape._points[i].y / .0165 + .07 * spot))
				points.push_back(at)
				normals.push_back(out)
				colors.push_back(Color(tone, tone, tone))
				heats.push_back(Vector2(clampf(.66 - .60 * top + .42 * deep + .12 * sin(n * 5.1) + .10 * spot, .02, .99), .5))
			for i in range(0, shape._indices.size(), 3):
				var low := INF
				for k in 3:
					low = minf(low, shape._points[shape._indices[i + k]].y)
				if (low > .0165 * .4) == (ashen == 1):
					for k in 3:
						indices.push_back(first + shape._indices[i + k])
		_surface(mesh, points, normals, heats, indices, colors)
	var glow := GradientTexture1D.new()
	glow.width = 64
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([.1, .36, .66, .96])
	glow.gradient.colors = PackedColorArray([Color(.09, .03, .02), Color(.40, .14, .08), Color(.8, .64, .5), Color.WHITE])
	for paint: StandardMaterial3D in [black, grey]:
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		paint.emission_texture = glow
		paint.emission_energy_multiplier = 2.0
	mesh.surface_set_material(0, black)
	mesh.surface_set_material(1, grey)
	part.mesh = mesh


# A lump of 62 x 33 x 58 mm with round corners. `chip`: so much is knocked off one of them.
static func _pillow(corner: float, chip: float) -> Drawn:
	var d := Drawn.new()
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for level: Vector2 in [Vector2(0, -1), Vector2(.74, -.78), Vector2(1, -.12), Vector2(1, .12), Vector2(.94, .44), Vector2(.78, .74), Vector2(.52, .93), Vector2(.26, .99), Vector2(0, 1)]:
		var ring := PackedVector3Array()
		for p in Drawn.plate(Vector2(.062, .058), lerpf(corner, .0285, smoothstep(.3, .93, level.y))):      # its top is round, so a gleam is round too
			p -= p.normalized() * chip * maxf(p.normalized().dot(Vector2(.73, .68)) - .86, 0.0) / .14
			ring.push_back(Vector3(p.x * level.x, level.y * .0165, -p.y * level.x))
		rings.push_back(ring)
		tints.push_back(Color.WHITE)
	d.skin(rings, tints)
	return d


# The film lies on the coals themselves, a little above their skin.
static func film(part: MeshInstance3D, heap: MeshInstance3D, paint: ShaderMaterial) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var places := PackedVector2Array()
	var indices := PackedInt32Array()
	for s in heap.mesh.get_surface_count():
		var coal := heap.mesh.surface_get_arrays(s)
		var first := points.size()
		for i in coal[Mesh.ARRAY_VERTEX].size():
			var at: Vector3 = coal[Mesh.ARRAY_VERTEX][i]
			var out: Vector3 = coal[Mesh.ARRAY_NORMAL][i]
			points.push_back(at + out * .0006)
			normals.push_back(out)
			places.push_back(Vector2(at.x, at.z) / .40 + Vector2(.5, .5))
		for i: int in coal[Mesh.ARRAY_INDEX]:
			indices.push_back(first + i)
	part.mesh = _surface(ArrayMesh.new(), points, normals, places, indices)
	part.position = Vector3.ZERO
	paint.shader = _shader(FILM)


# Ash with charred lumps on it: a ring of them, and a few more on top. UV.x is the number of a lump, 2 for the ash, and UV.y
# how near the middle it is.
static func embers(part: MeshInstance3D, paint: ShaderMaterial, reach: Vector2) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var places := PackedVector2Array()
	var indices := PackedInt32Array()
	var bed := Drawn.new()
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for j in 8:
		var ring := PackedVector3Array()
		var s := 1.0 - j / 7.0
		for i in 44:
			var a := TAU * i / 44
			var way := Vector2(cos(a), sin(a))
			way = way.sign() * Vector2(pow(absf(way.x), .72), pow(absf(way.y), .72))      # fuller than an oval: the outer flames stand on it too
			var rim := (1.0 + .06 * sin(a * 3.0 + 1.0) + .04 * sin(a * 7.0) + .025 * sin(a * 12.0 + 2.0)) * s
			var high := .012 * smoothstep(0, .55, 1.0 - s) + .0025 * sin(a * 5.0 + s * 9.0) * s * smoothstep(0, .2, 1.0 - s)
			ring.push_back(Vector3(way.x * reach.x * rim, high, -way.y * reach.y * rim))
		rings.push_back(ring)
		tints.push_back(Color(1.0 - s, 0, 0))
	bed.skin(rings, tints)
	points = bed._points
	normals = bed._normals
	indices = bed._indices
	for c in bed._colors:
		places.push_back(Vector2(2, c.r))
	var shapes: Array[Drawn] = [_pillow(.019, 0.0), _pillow(.019, .013), _pillow(.013, .016)]
	for n in 25:
		var over := n >= 19      # these lie on the others
		var far := .20 + .10 * (n % 2) if over else .80 * sqrt((n + .5) / 19.0)
		var way := n * 2.4 + (.6 if over else 0.0)
		var size := lerpf(.80, .56, far) * (1.0 + .16 * sin(n * 4.3)) * (.8 if over else 1.0)
		var pose := Basis.from_euler(Vector3(.5 * sin(n * 2.9), n * 1.9, .5 * sin(n * 1.7))) * Basis.from_scale(Vector3(size, size * (1.05 + .25 * sin(n * 3.1)), size * (.8 + .25 * cos(n * 2.3))))
		var at := Vector3(cos(way) * reach.x * far, .028 if over else .006 + .006 * (1.0 - far), sin(way) * reach.y * far)
		var first := points.size()
		var shape := shapes[n % 3]
		for i in shape._points.size():
			points.push_back(at + pose * shape._points[i])
			normals.push_back((pose.inverse().transposed() * shape._normals[i]).normalized())
			places.push_back(Vector2(fposmod(n * .37, 1.0), 1.0 - far))
		for i in shape._indices:
			indices.push_back(first + i)
	part.mesh = _surface(ArrayMesh.new(), points, normals, places, indices)
	paint.shader = _shader(EMBERS)


# The cotton is waxed below and charred where it burnt, and its tip bends over. It starts in the hollow of the candle.
static func wick(part: MeshInstance3D) -> void:
	var d := Drawn.new()
	d.made = {WAXED: "linen", CHAR: "soil"}
	d.pipe(PackedVector3Array([Vector3(0, -.0105, 0), Vector3(0, -.0035, 0)]), .0013, .0012, WAXED, 8)
	d.pipe(Drawn.flow([Vector3(0, -.0040, 0), Vector3(0, .0005, 0), Vector3(.0005, .0040, .0002), Vector3(.0019, .0062, .0007)], 3), .0013, .0011, CHAR, 8)
	d.dress(part)


# The fluid in the window of the can: a rounded column, one metre high, that the script makes as high as the fluid stands.
# It fills the channel of the sight strip and does not stick out of it.
static func gauge(part: MeshInstance3D) -> void:
	var d := Drawn.new()
	d.body(Vector3.ZERO, Vector3.UP, Vector3.RIGHT, [[-.5, Vector2(.0036, .0008), .0004], [-.494, Vector2(.0060, .0018), .0009], [-.482, Vector2(.0068, .0022), .0011],
			[.482, Vector2(.0068, .0022), .0011], [.494, Vector2(.0060, .0018), .0009], [.5, Vector2(.0036, .0008), .0004]])
	d.dress(part, "glass")
	var paint := part.material_override as StandardMaterial3D
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	paint.roughness = .12
	paint.emission_enabled = true      # light falls through the fluid
	paint.emission = paint.albedo_color * .42


# --- flames ---


# A fire of several tongues for each holder of the barbecue. The second shape was its bright middle: now the paint has that.
static func grill_flames(holders: Array[Node3D]) -> void:
	var paint := _flame_paint(Color(1, .5, .1), Color(1, .9, .2), Color(1, .26, .03), .012)
	var mesh := _fire([[Vector3(0, -.022, 0), .19, .037, Vector2(.006, .002)], [Vector3(.013, .010, .008), .108, .020, Vector2(.028, .012)],
			[Vector3(-.012, .006, -.010), .082, .018, Vector2(-.026, -.014)]], TONGUE)
	for i in holders.size():
		_burn(holders[i].get_child(0) as MeshInstance3D, mesh, paint)
		(holders[i].get_child(0) as Node3D).rotation.y = i * 2.2
		(holders[i].get_child(1) as Node3D).hide()


# These rise from the embers: small ones lick at the front log, and two big ones stand behind the logs.
static func hearth_flames(parts: Array[MeshInstance3D], light: OmniLight3D) -> void:
	var paint := _flame_paint(Color(1, .46, .08), Color(1, .90, .22), Color(1, .24, .02), .014)
	paint.set_shader_parameter("fade", .24)
	paint.set_shader_parameter("foot_high", .34)
	var low := _fire([[Vector3(-.014, 0, 0), .215, .038, Vector2(.020, -.012)], [Vector3(-.006, .058, .014), .125, .020, Vector2(.016, .034)],
			[Vector3(-.008, .055, -.014), .080, .018, Vector2(.014, -.028)]], SOFT_TONGUE, 16, 2, false, .72)
	var middle := _fire([[Vector3(-.014, 0, 0), .265, .043, Vector2(.022, .010)], [Vector3(-.006, .078, -.016), .135, .022, Vector2(.016, -.034)],
			[Vector3(-.008, .068, .016), .085, .019, Vector2(.014, .034)]], SOFT_TONGUE, 16, 2, false, .72)
	var high := _fire([[Vector3.ZERO, .45, .054, Vector2(.022, -.012)], [Vector3(.004, .030, .056), .310, .038, Vector2(.010, .026)],
			[Vector3(0, .110, -.026), .190, .027, Vector2(.010, -.045)]], SOFT_TONGUE, 16, 2, false, .72)
	var beside := _fire([[Vector3.ZERO, .37, .052, Vector2(.018, .022)], [Vector3(.002, .090, .028), .215, .030, Vector2(.012, .050)],
			[Vector3(.003, .110, -.020), .165, .026, Vector2(.010, -.036)]], SOFT_TONGUE, 16, 2, false, .72)
	for i in parts.size():
		_burn(parts[i], [low, high, middle, beside, low][i % 5], paint)
		parts[i].position = Vector3(-.088 if i % 2 else .048, -.065, -.13 + i * .065)      # a dying fire shrinks down to the embers
		parts[i].rotation.y = -.45 if i == 4 else 0.0
	light.omni_attenuation = .7       # it hangs just in front of the logs and would bleach them


# A flame on a wick or on the mouth of a lighter: blue at its foot, where the wick shows through.
static func small_flame(part: MeshInstance3D, core: MeshInstance3D, foot: Vector3, high: float, edge: Color, blue: Color) -> void:
	var paint := _flame_paint(edge, Color(1, .92, .42), blue, .0011)
	paint.set_shader_parameter("foot_high", .34)
	paint.set_shader_parameter("fade", .42)
	_burn(part, _fire([[Vector3.ZERO, high, .0085, Vector2.ZERO]], DROP), paint)
	part.position = foot
	core.hide()


# Burning leaves: one fire of six tongues in the place of seven cones, a ragged grey scrap for each leaf that is gone, and the
# ash in the can. The script sizes, bends and tints every copy, so they are one unit wide and high.
static func leaf_fire(flames: MultiMeshInstance3D, scraps: MultiMeshInstance3D, in_can: MeshInstance3D) -> void:
	var tongues := [[Vector3(0, -.5, 0), 1.0, .5, Vector2(.06, .03)]]
	for k in 5:
		var way := Vector2.from_angle(k * 2.4 + .5)
		tongues.append([Vector3(way.x * .34, -.5, way.y * .34), .74 - .075 * k, .30 - .015 * k, way * .24])
	flames.multimesh.mesh = _fire(tongues, TONGUE, 14)
	flames.material_override = _flame_paint(Color(1, .48, .09), Color(1, .9, .2), Color(.95, .22, .02), .10)
	var d := Drawn.new()
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for layer: Array in [[1.0, -.42, .84], [.80, -.27, .90], [.56, -.17, .97], [.30, -.12, 1.0], [0.0, -.10, 1.0]]:
		var ring := PackedVector3Array()
		for i in 40:
			var a := TAU * i / 40
			var r: float = (.44 + .045 * sin(a * 2.0 + 1.0) + .035 * sin(a * 3.0) + .022 * sin(a * 5.0 + 2.0)) * layer[0]
			ring.push_back(Vector3(cos(a) * r, layer[1] + .05 * sin(a * 4.0 + r * 14.0) * smoothstep(0, .36, r), -sin(a) * r))
		rings.push_back(ring)
		tints.push_back(Color.WHITE * float(layer[2]))
	d.skin(rings, tints)
	for i in d._normals.size():      # a copy is squeezed to a sixth of its height, and the engine turns the normals the wrong way for that
		d._normals[i] = (d._normals[i] * Vector3(.027, 1, .027)).normalized()
	scraps.multimesh.mesh = d.mesh_with(Drawn.paint())
	scraps.material_override = null
	if in_can:
		ash(in_can)
		in_can.scale = Vector3(.87, 1, .87)
		in_can.position.y = .055


static var _trail_mesh: ArrayMesh
static var _trail_paint: ShaderMaterial
static var _gas_meshes := {}
static var _gas_paint: ShaderMaterial


static func warm() -> Array[Material]:
	return [trail_paint(), gas_paint()]


static func trail_paint() -> ShaderMaterial:
	if _trail_paint == null:
		_trail_paint = _flame_paint(Color(1.0, .48, .08), Color(1.0, .92, .24), Color(.96, .24, .03), .013)
		_trail_paint.set_shader_parameter("fade", .11)
		_trail_paint.set_shader_parameter("foot_high", .16)
	return _trail_paint


# Burning lighter fluid on the ground: one main tongue and two wide low ones that bridge SPACING (.088 m) so
# neighbouring spots melt into a single band of fire, over a soft translucent glowing mound that joins it to the grass.
static func trail_flames(flames: MultiMeshInstance3D) -> void:
	if _trail_mesh == null:
		var tongues := [
			[Vector3(0, -.005, 0), .215, .042, Vector2(.007, .003)],
			[Vector3(.022, -.005, .008), .118, .045, Vector2(.018, .008)],
			[Vector3(-.022, -.005, -.007), .104, .045, Vector2(-.016, -.008)],
		]
		var mesh := _fire(tongues, TONGUE, 12, 2, false, .65)
		var arrays := mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var places: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var offs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		# A shallow mound (not a flat disc) avoids coplanar z-fighting where neighbouring spots overlap.
		var dome_sides := 16
		var rings := [[0.0, .008, .066, 0.0], [.036, .004, .050, .55], [.068, .0012, 0.0, 1.15]]
		var base := points.size()
		for ring: Array in rings:
			var rad: float = ring[0]
			var h: float = ring[1]
			var up_uv: float = ring[2]
			var off_r: float = ring[3]
			for i in dome_sides + 1:
				var side := Vector2.from_angle(-TAU * i / dome_sides)
				points.push_back(Vector3(side.x * rad, h, side.y * rad))
				normals.push_back(Vector3(side.x * .25, 1.0, side.y * .25).normalized())
				places.push_back(Vector2(0.0, up_uv))
				offs.push_back(side * off_r)
		for j in rings.size() - 1:
			var r0 := base + j * (dome_sides + 1)
			var r1 := r0 + dome_sides + 1
			for i in dome_sides:
				indices.append_array([r0 + i, r0 + i + 1, r1 + i, r0 + i + 1, r1 + i + 1, r1 + i])
		_trail_mesh = _surface(ArrayMesh.new(), points, normals, places, indices, PackedColorArray(), offs)
	flames.multimesh.mesh = _trail_mesh
	flames.material_override = trail_paint()


static func gas_paint() -> ShaderMaterial:
	if _gas_paint == null:
		_gas_paint = _flame_paint(Color(.10, .36, .98), Color(.62, .90, 1.0), Color(.08, .20, .72), .0018)
		_gas_paint.set_shader_parameter("tip", Color(1.0, .64, .18, .90))
		_gas_paint.set_shader_parameter("opacity", .76)
		_gas_paint.set_shader_parameter("fade", .14)
		_gas_paint.set_shader_parameter("foot_high", .22)
		_gas_paint.set_shader_parameter("shine", 1.25)
	return _gas_paint


# One ring of drop-shaped blue gas jets seated inside the burner head's ports, leaning gently outward with a thin warm tip.
static func stove_crown(flames: MeshInstance3D, petals := 10) -> void:
	if not _gas_meshes.has(petals):
		var row := []
		for k in petals:
			var ang := TAU * float(k) / float(petals)
			var radial := Vector2(cos(ang), sin(ang))
			row.append([Vector3(radial.x * .043, -.0055, radial.y * .043), .032, .0068, radial * .017])
		_gas_meshes[petals] = _fire(row, DROP, 8, 1, true)
	flames.mesh = _gas_meshes[petals]
	flames.material_override = gas_paint()
	flames.set_meta("no_ink", true)
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _burn(part: MeshInstance3D, mesh: ArrayMesh, paint: ShaderMaterial) -> void:
	part.mesh = mesh
	part.material_override = paint


static func _flame_paint(edge: Color, heart: Color, foot: Color, sway: float) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = _shader(FLAME)
	paint.set_shader_parameter("edge", edge)
	paint.set_shader_parameter("heart", heart)
	paint.set_shader_parameter("foot", foot)
	paint.set_shader_parameter("sway", sway)
	return paint


static var _shaders := {}
static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		_shaders[code] = Shader.new()
		_shaders[code].code = code
	return _shaders[code]


# The first tongue is the main one, the others lick out of it. Each is [its foot, height, half its width, how far its tip leans
# east and south]. Every corner knows its place in the main one, so the colours run on over the seams. `row`: each one is a
# fire of its own. `own_heart`: gives low side tongues their own small warm core instead of inheriting the main tongue's rim.
static func _fire(tongues: Array, shape: Array, sides := 16, steps := 2, row := false, own_heart := 0.0) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var places := PackedVector2Array()
	var offs := PackedVector2Array()
	var indices := PackedInt32Array()
	var line := Drawn.flow(shape, steps)
	for n in tongues.size():
		var main: Array = tongues[n if row else 0]
		for j in line.size():
			for i in sides + 1:
				var side := Vector2.from_angle(-TAU * i / sides)
				var local_side := side
				var at := _axis(tongues[n], line[j].y, not row) + Vector3(side.x, 0, side.y) * line[j].x * float(tongues[n][2])
				points.push_back(at)
				normals.push_back(Vector3(side.x, .3, side.y).normalized())
				var up := clampf((at.y - main[0].y) / main[1], 0, 1)
				if n and not row:
					var k := 1
					while k < line.size() - 1 and line[k].y < up:
						k += 1
					var wide := lerpf(line[k - 1].x, line[k].x, inverse_lerp(line[k - 1].y, line[k].y, up)) * float(main[2])
					var from := at - _axis(main, up, true)
					side = (Vector2(from.x, from.z) / maxf(wide, .002)).limit_length(3)
					if own_heart > 0.0:
						var own_off := local_side / own_heart
						if own_off.length() < side.length():
							side = own_off
						up = lerpf(up, line[j].y, .55 * own_heart)
				places.push_back(Vector2(n if row else 0, up))
				offs.push_back(side)
			if j:
				var at := points.size() - 2 * (sides + 1)
				for i in sides:
					indices.append_array([at + i, at + i + sides + 2, at + i + 1, at + i, at + i + sides + 1, at + i + sides + 2])
	return _surface(ArrayMesh.new(), points, normals, places, indices, PackedColorArray(), offs)


# The middle of a tongue at a share of its height: it leans, and winds a little (skipped for radially symmetric gas rings).
static func _axis(tongue: Array, up: float, wind := true) -> Vector3:
	var foot: Vector3 = tongue[0]
	var high: float = tongue[1]
	var lean: Vector2 = tongue[3]
	var bend := Vector3(.060, 0, .036) * high * sin(up * 5.2) * up if wind else Vector3.ZERO
	return foot + Vector3(lean.x * up * up, high * up, lean.y * up * up) + bend


static func _surface(mesh: ArrayMesh, points: PackedVector3Array, normals: PackedVector3Array, places: PackedVector2Array, indices: PackedInt32Array,
		colors := PackedColorArray(), offs := PackedVector2Array()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = places
	arrays[Mesh.ARRAY_INDEX] = indices
	if colors:
		arrays[Mesh.ARRAY_COLOR] = colors
	if offs:
		arrays[Mesh.ARRAY_TEX_UV2] = offs
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# --- the furnace: all measures are metres in the frame of its cabinet, whose front is at z = .34 ---


static func furnace(cabinet: Node3D, chamber: MeshInstance3D, tubes: Array[MeshInstance3D], roots: Array[Node3D], house: Node) -> void:
	_burner(tubes[0])
	for tube in tubes.slice(1):
		tube.mesh = tubes[0].mesh
		tube.material_override = null
		Stuff.show(tube, 0)
	var line := MeshInstance3D.new()
	line.name = "furnace gas line"
	line.set_meta("no_ink", true)
	_gas_line().dress(line)
	cabinet.add_child(line)
	_chamber(chamber)
	var row := []
	for k in 10:
		row.append([Vector3(.0012 * sin(k * 4.0), -.0225, -.196 + k * .0195), .070 + .010 * sin(k * 2.3), .0098, Vector2(.002 * sin(k * 1.7), .003)])
	var ribbon := _fire(row, DROP, 8, 1, true)
	var paint := _flame_paint(Color(1, .62, .16), Color(1, .88, .45), Color(.24, .68, 1), .0035)
	paint.set_shader_parameter("foot_high", .72)
	paint.set_shader_parameter("fade", .16)
	var glow := _glow()
	for root in roots:
		_burn(root.get_child(0) as MeshInstance3D, ribbon, paint)
		(root.get_child(1) as MeshInstance3D).mesh = glow      # the light of this burner on the walls: it goes out with it
		(root.get_child(1) as MeshInstance3D).material_override = null
	var pilot := MeshInstance3D.new()
	pilot.set_meta("no_ink", true)
	pilot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_burn(pilot, _fire([[Vector3(.05, -.024, .010), .030, .0045, Vector2.ZERO]], DROP, 10, 1), paint)
	roots[1].add_child(pilot)
	house.finished_loading.connect(_open_front.bind(cabinet), CONNECT_ONE_SHOT)      # after the cabinet has its shape for the PC


# A bell that draws air, a pinched throat, and a tube with a ribbon of slots on top.
static func _burner(tube: MeshInstance3D) -> void:
	var d := Drawn.new()
	d.frame = tube.transform.affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(tube.position.x, tube.position.y, 0))
	d.made = {IRON: "iron", PLATE: "galvanised", SOOT: "iron"}
	d.turn(Vector3.ZERO, Vector3.BACK, [IRON, Vector2(0, .014), Vector2(.0095, .014), Vector2(.0135, .018), Vector2(.0145, .026), Vector2(.0145, .222),
			Vector2(.0128, .238), Vector2(.0104, .254), Vector2(.0104, .264), Vector2(.0135, .280), Vector2(.0185, .2915), Vector2(.0202, .2955),
			Vector2(.0204, .2980), Vector2(.0192, .2992), Vector2(.0176, .2975), SOOT, Vector2(.0125, .284), Vector2(.0088, .268), Vector2(0, .262)], 20)
	d.turn(Vector3.ZERO, Vector3.BACK, [PLATE, Vector2(.0095, .2495), Vector2(.0142, .2498), Vector2(.0150, .2508), Vector2(.0150, .2592), Vector2(.0142, .2602), Vector2(.0095, .2605)], 20)
	d.turn(Vector3(0, .0145, .255), Vector3.UP, [PLATE, Vector2(.0032, 0), Vector2(.0032, .0050), Vector2(.0024, .0058), Vector2(0, .0058)], 8)
	d.edge = .0012
	d.box(Vector3(0, .0152, .132), Vector3(.0125, .0066, .200), IRON.lightened(.12))
	d.edge = 0.0
	for k in 14:
		d.box(Vector3(0, .0186, .041 + k * .0140), Vector3(.0086, .0006, .0052), SOOT)
	d.dress(tube)


# The pipe that feeds the four burners through brass jets, its valve with a red knob, the pilot with its copper line, two bars
# that carry the burners, and the flame shield above them.
static func _gas_line() -> Drawn:
	var d := Drawn.new()
	d.made = {PLATE: "galvanised", IRON: "iron", BRASS: "brass", COPPER: "copper", KNOB: "plastic", SOOT: "iron"}
	d.turn(Vector3(0, .21, .3225), Vector3.RIGHT, [IRON, Vector2(0, -.202), Vector2(.0110, -.202), Vector2(.0126, -.200), Vector2(.0126, -.185), Vector2(.0112, -.183),
			Vector2(.0095, -.183), Vector2(.0095, .176), Vector2(.0112, .176), Vector2(.0126, .178), Vector2(.0126, .194), Vector2(0, .194)], 16)
	for k in 4:
		d.turn(Vector3(-.15 + k * .1, .21, .3225), Vector3.FORWARD, [BRASS, Vector2(.0074, .0060), Vector2(.0080, .0085), Vector2(.0080, .0145), Vector2(.0068, .0158),
				Vector2(.0040, .0160), Vector2(.0034, .0260), Vector2(.0016, .0264), Vector2(0, .0250)], 6)
	# the valve
	d.body(Vector3(.2215, .213, .276), Vector3.BACK, Vector3.UP, [PLATE, [0.0, Vector2(.050, .064), .006], [.0020, Vector2(.054, .068), .008], [.0440, Vector2(.054, .068), .008],
			[.0470, Vector2(.049, .063), .006]])
	d.turn(Vector3(.2215, .222, .323), Vector3.BACK, [KNOB, Vector2(.0165, 0), Vector2(.0170, .0012), Vector2(.0166, .0055), Vector2(.0150, .0074), Vector2(0, .0078)], 20)
	d.edge = .0014
	d.box(Vector3(.2215, .222, .3318), Vector3(.0062, .0290, .0080), KNOB)
	d.turn(Vector3(.2215, .247, .300), Vector3.UP, [IRON, Vector2(.0135, 0), Vector2(.0142, .0012), Vector2(.0142, .0110), Vector2(.0130, .0124), Vector2(.0085, .0126)], 6)
	d.pipe(Drawn.bend([Vector3(.2215, .256, .300), Vector3(.2215, .318, .300), Vector3(.264, .318, .300)], .022, .26), .0085, .0085, IRON, 14)
	d.turn(Vector3(.2590, .318, .300), Vector3.LEFT, [PLATE, Vector2(.0190, 0), Vector2(.0186, .0012), Vector2(.0095, .0030)], 18)
	# the pilot: a small head, a bent sheet that throws its flame aside, and the copper line
	d.pipe(Drawn.bend([Vector3(.206, .182, .306), Vector3(.206, .166, .306), Vector3(.0, .166, .300), Vector3(.0, .166, .252), Vector3(.0, .206, .252)], .012, .3), .0022, .0022, COPPER, 8)
	d.turn(Vector3(0, .200, .252), Vector3.UP, [BRASS, Vector2(.0032, 0), Vector2(.0060, .0012), Vector2(.0060, .0140), Vector2(.0046, .0158), Vector2(.0030, .0158), Vector2(0, .0140)], 12)
	d.edge = .0005
	d.box(Vector3(0, .2150, .2400), Vector3(.0190, .0460, .0014), PLATE)
	d.box(Vector3(0, .2376, .2475), Vector3(.0190, .0014, .0160), PLATE)
	# the bars under the burners
	d.edge = .0016
	for z: float in [.034, .222]:
		d.box(Vector3(0, .1925, z), Vector3(.5180, .0060, .0180), PLATE.darkened(.25))
	# the shield: a sheet with a rolled lip, pressed louvres and two screws
	d.frame = Transform3D(Basis(Vector3.RIGHT, .16), Vector3(0, .524, .283))
	d.body(Vector3.ZERO, Vector3.BACK, Vector3.UP, [PLATE, [0.0, Vector2(.4988, .1088), .0094], [.0006, Vector2(.5, .11), .010], [.0016, Vector2(.5, .11), .010],
			[.0022, Vector2(.4988, .1088), .0094]])
	d.rod(Vector3(-.244, -.0545, -.0008), Vector3(.244, -.0545, -.0008), .0044, PLATE, 12)
	d.edge = 0.0
	for k in 8:
		var at := Vector3(-.150 + k % 4 * .1, .012 if k < 4 else -.024, .0020)
		d.body(at, Vector3.BACK, Vector3.UP, [PLATE, [0.0, Vector2(.078, .0170), .0084], [.0020, Vector2(.0766, .0154), .0076], [.0040, Vector2(.0725, .0112), .0055],
				[.0050, Vector2(.0660, .0050), .0024]])
		d.box(at + Vector3(0, -.0088, .0004), Vector3(.070, .0026, .0014), SOOT)
	for x: float in [-.232, .232]:
		d.turn(Vector3(x, .040, .0020), Vector3.BACK, [BRASS, Vector2(.0066, 0), Vector2(.0062, .0014), Vector2(.0040, .0032), Vector2(0, .0040)], 14)
	# the mouths of the heat exchanger, one above each burner
	d.frame = Transform3D.IDENTITY
	for k in 4:
		var rings: Array[PackedVector3Array] = []
		var tints := PackedColorArray()
		for layer: Array in [[IRON, .084, .026, 0], [IRON, .084, .026, .006], [IRON, .080, .024, .009], [IRON, .070, .019, .009], [IRON, .064, .016, .005], [SOOT, .063, .016, .001], [SOOT, .0, .0, .001]]:
			var ring := PackedVector3Array()
			for q in Drawn.plate(Vector2(layer[1], layer[1] * 1.1), layer[2], 4):
				ring.push_back(Vector3(-.15 + k * .1 + q.x, .372 + q.y, -.036 + layer[3]))
			rings.push_back(ring)
			tints.push_back(layer[0])
		d.skin(rings, tints)
	return d


# A box without a front, dark towards the back. It keeps the plain, unlit paint of the old one.
static func _chamber(part: MeshInstance3D) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var places := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var from := Vector3(-.2585, .1415, -.036)
	var size := Vector3(.517, .457, .356)
	for wall: Array in [[from, Vector3(size.x, 0, 0), Vector3(0, size.y, 0)], [from, Vector3(0, 0, size.z), Vector3(size.x, 0, 0)],
			[from + Vector3(0, size.y, 0), Vector3(size.x, 0, 0), Vector3(0, 0, size.z)],
			[from, Vector3(0, size.y, 0), Vector3(0, 0, size.z)], [from + Vector3(size.x, 0, 0), Vector3(0, 0, size.z), Vector3(0, size.y, 0)]]:
		_sheet(points, indices, wall[0], wall[1], wall[2], 8, 8)
	for i in points.size():
		var tone := lerpf(.13, .24, smoothstep(-.036, .32, points[i].z)) * lerpf(1.0, .7, smoothstep(.3, .6, points[i].y))
		colors.push_back(Color(tone, tone * .94, tone * 1.10))
		points[i] = part.transform.affine_inverse() * points[i]
		normals.push_back(Vector3.UP)
		places.push_back(Vector2.ZERO)
	part.mesh = _surface(ArrayMesh.new(), points, normals, places, indices, colors)
	var paint := part.material_override as StandardMaterial3D
	paint.albedo_color = Color.WHITE
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true


# What the flames of one burner throw on the back wall and on the floor, in the frame of its flames.
static func _glow() -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var places := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	_sheet(points, indices, Vector3(-.108, -.107, -.2745), Vector3(.216, 0, 0), Vector3(0, .400, 0), 10, 16)
	_sheet(points, indices, Vector3(-.108, -.107, -.2745), Vector3(0, 0, .350), Vector3(.216, 0, 0), 14, 10)
	for p in points:
		var far := Vector3(p.x, (p.y - .05) * .62, maxf(absf(p.z + .10) - .10, 0)).length()
		var tone := exp(-far * far / .0045) * smoothstep(.108, .06, absf(p.x))
		colors.push_back(Color(tone * .74, tone * .36, tone * .15))
		normals.push_back(Vector3.UP)
		places.push_back(Vector2.ZERO)
	var mesh := _surface(ArrayMesh.new(), points, normals, places, indices, colors)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	mesh.surface_set_material(0, paint)
	return mesh


# A flat piece in small squares, so that its corners can carry a soft change of colour.
static func _sheet(points: PackedVector3Array, indices: PackedInt32Array, from: Vector3, u: Vector3, v: Vector3, across: int, down: int) -> void:
	var first := points.size()
	for j in down + 1:
		for i in across + 1:
			points.push_back(from + u * i / across + v * j / down)
	for j in down:
		for i in across:
			var a := first + j * (across + 1) + i
			indices.append_array([a, a + 1, a + across + 2, a, a + across + 2, a + across + 1])


# The plain cabinet is shut behind its burner door. Cut the hole that the door covers, and fold the edge of the sheet inwards.
static func _open_front(cabinet: MeshInstance3D) -> void:
	if cabinet.has_meta("user_model"):
		return
	const FRONT := .34
	var hole := Rect2(-.26, .14, .52, .46)
	var rest := [Rect2(-9, -9, 9 + hole.position.x, 18), Rect2(hole.end.x, -9, 9, 18), Rect2(hole.position.x, -9, hole.size.x, 9 + hole.position.y),
			Rect2(hole.position.x, hole.end.y, hole.size.x, 9)]
	var open := ArrayMesh.new()
	for s in cabinet.mesh.get_surface_count():
		var arrays := cabinet.mesh.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var old: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		var cut: Array[PackedInt32Array] = []      # the triangles that lose a piece
		for i in range(0, old.size(), 3):
			var corners := old.slice(i, i + 3)
			var flat := PackedVector2Array()
			for k in corners:
				if absf(points[k].z - FRONT) < .012:
					flat.push_back(Vector2(points[k].x, points[k].y))
			if flat.size() < 3 or Geometry2D.intersect_polygons(flat, _outline(hole)).is_empty():
				kept.append_array(corners)
				continue
			cut.append(corners)
			for part: Rect2 in rest:
				for shape in Geometry2D.intersect_polygons(flat, _outline(part)):
					var made := PackedInt32Array()
					for q in shape:
						made.push_back(_blend(arrays, Vector3(q.x, q.y, FRONT), corners))
					for k in range(2, made.size()):
						_front(arrays, kept, made[0], made[k - 1], made[k])
		if cut:
			var before := PackedInt32Array()
			for layer: Array in [[-.012, .008, -.0004, 0.0], [.014, .022, -.0004, 0.0], [.0176, .0205, -.0010, .7], [.0190, .0195, -.0028, 1.0], [.0190, .0195, -.0220, 1.0]]:
				var ring := PackedInt32Array()
				for p in Drawn.plate(hole.size - Vector2.ONE * layer[0], layer[1], 5):
					var at := hole.get_center() + p
					var sheet := cut[0]      # the piece that was here: the fold has its paint
					for corners in cut:
						if _inside(points, corners, at) > _inside(points, sheet, at):
							sheet = corners
					var k := _blend(arrays, Vector3(at.x, at.y, FRONT), sheet)
					var hub := p.clamp(-hole.size * .5 + Vector2.ONE * .03, hole.size * .5 - Vector2.ONE * .03)
					arrays[Mesh.ARRAY_VERTEX][k] = Vector3(at.x, at.y, points[sheet[0]].z + layer[2])
					arrays[Mesh.ARRAY_NORMAL][k] = Vector3((hub.x - p.x) * layer[3], (hub.y - p.y) * layer[3], .03 * (1.0 - layer[3])).normalized()
					ring.push_back(k)
				for i in ring.size() if before else 0:
					var j := (i + 1) % ring.size()
					_front(arrays, kept, before[i], ring[i], ring[j])
					_front(arrays, kept, before[i], ring[j], before[j])
				before = ring
		arrays[Mesh.ARRAY_INDEX] = kept
		open.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Stuff.kept(cabinet.mesh, s))
		open.surface_set_material(s, cabinet.mesh.surface_get_material(s))
	var worn: Array[Material] = []
	for s in cabinet.mesh.get_surface_count():
		worn.append(cabinet.get_surface_override_material(s))
	cabinet.mesh = open
	for s in worn.size():
		cabinet.set_surface_override_material(s, worn[s])
		Stuff.show(cabinet, s)


static func _outline(area: Rect2) -> PackedVector2Array:
	return PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])


# How far inside a triangle of the front a point is: below 0 it is outside.
static func _inside(points: PackedVector3Array, corners: PackedInt32Array, at: Vector2) -> float:
	var share := Geometry3D.get_triangle_barycentric_coords(Vector3(at.x, at.y, points[corners[0]].z), points[corners[0]], points[corners[1]], points[corners[2]])
	return minf(share.x, minf(share.y, share.z))


# A new corner on the plane of a triangle: everything but its place comes from there.
static func _blend(arrays: Array, at: Vector3, corners: PackedInt32Array) -> int:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var count := points.size()
	var share := Geometry3D.get_triangle_barycentric_coords(at, points[corners[0]], points[corners[1]], points[corners[2]])
	for k in Mesh.ARRAY_INDEX:
		if arrays[k] == null:
			continue
		var data: Variant = arrays[k]
		var each: int = data.size() / count
		for j in each:
			data.push_back(data[corners[0] * each + j] * share.x + data[corners[1] * each + j] * share.y + data[corners[2] * each + j] * share.z)
		arrays[k] = data
	return count


# A triangle that shows its face to the side that its normals look to.
static func _front(arrays: Array, indices: PackedInt32Array, a: int, b: int, c: int) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var over := (points[b] - points[a]).cross(points[c] - points[a]).dot(normals[a] + normals[b] + normals[c])
	indices.append_array([a, c, b] if over > 0.0 else [a, b, c])
