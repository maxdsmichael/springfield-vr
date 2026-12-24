// Every puff of smoke and steam in one draw (lib/blaze_view.gd). A copy's transform is not a place: it
// says where and when the puff was born, and the rest is worked out here. Nothing is sent again.
//   x: birth, life, radius   origin: birthplace   y: speed
//   z: how it wobbles, its shade (0 soot, .5 smoke, 1 steam, 2 what COLOR says), how much ink
//   COLOR: a tint, and at which part of its life it is largest
// A puff is a few balls that always turn their round side to the eye. The ink lies behind them by most of
// a puff, so puffs that touch hide each other's and a cloud has one outline.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;

uniform float ink = 0.0035;
uniform float clock = 0.0;
// As they are written, not made linear: half way from smoke to steam is then the same grey in both renderers.
uniform vec3 line_colour = vec3(0.102, 0.063, 0.063);
uniform vec3 soot = vec3(0.133, 0.118, 0.129);
uniform vec3 smoke = vec3(0.298, 0.278, 0.310);
uniform vec3 steam = vec3(0.949, 0.969, 1.0);
varying flat vec3 tone;
varying float lit;      // above 0 on the side the light falls on

vec3 linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	vec3 born = MODEL_MATRIX[0].xyz;
	vec3 look = MODEL_MATRIX[2].xyz;
	float age = clock - born.x;
	float t = age / max(born.y, 0.01);
	lit = 1.0;
	if (t <= 0.0 || t >= 1.0) {
		VERTEX = vec3(0.0, 0.0, 10.0);   // behind the eye
	} else {
		float peak = COLOR.a;
		float size = born.z * (t < peak ? mix(0.5, 1.0, sin(t / peak * 1.571)) : 1.0 - pow((t - peak) / (1.0 - peak), 1.4));
		float turn = look.x * 6.3 + age * (look.x - 0.5);
		vec3 ball = vec3(UV2.x * cos(turn) - UV.y * sin(turn), UV2.y, UV2.x * sin(turn) + UV.y * cos(turn));
		vec3 at = MODEL_MATRIX[3].xyz + MODEL_MATRIX[1].xyz * age * (1.0 - 0.175 * t)
				+ vec3(sin(age * 4.5 + look.x * 6.3), 0.0, cos(age * 4.1 + look.x * 6.3)) * (0.008 + 0.12 * size);
		size = min(size, 0.3 * length((VIEW_MATRIX * vec4(at, 1.0)).xyz));   // none is ever all that is seen
		vec3 c = (VIEW_MATRIX * vec4(at + ball * size, 1.0)).xyz;
		vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		vec3 back = normalize(EYE_OFFSET - c);
		vec3 side = normalize(cross(up, back) + vec3(1e-4, 0.0, 0.0));
		vec3 over = cross(back, side);
		vec3 out_way = side * NORMAL.x + over * NORMAL.y + back * NORMAL.z;
		vec3 p = c + (side * VERTEX.x + over * VERTEX.y + back * VERTEX.z) * size;
		if (UV.x > 0.5) {
			float grow = look.z * min(ink * clamp(-c.z, 0.5, 4.0), 0.12 * size);
			p += (side * VERTEX.x + over * VERTEX.y) / 0.5 * grow;
			p += normalize(p - EYE_OFFSET) * (grow + 0.7 * size);
			p = grow > 0.0 ? p : vec3(0.0, 0.0, 10.0);
		} else {
			lit = dot(out_way, up) * 0.8 + dot(out_way, side) * 0.3 + 0.35;
		}
		VERTEX = p;
	}
	tone = line_colour;
	if (UV.x < 0.5) {
		tone = COLOR.rgb * (look.y > 1.5 ? vec3(1.0) : (look.y < 0.5 ? mix(soot, smoke, look.y * 2.0) : mix(smoke, steam, look.y * 2.0 - 1.0)));
	}
	tone = OUTPUT_IS_SRGB ? tone : linear(tone);
}

void fragment() {
	ALBEDO = lit > 0.0 ? tone : tone * (OUTPUT_IS_SRGB ? 0.84 : 0.68);
}
