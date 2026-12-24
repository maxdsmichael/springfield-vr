// Every spark and flying ember in one draw (lib/blaze_view.gd). Its whole flight is worked out here, the
// same as Blaze.flight works it out to see where it lands.
//   x: birth, life, half its width   y: speed   z: the wind it rides   origin: birthplace
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;
uniform float clock = 0.0;
uniform vec3 young : source_color = vec3(1.0, 0.859, 0.400);
uniform vec3 glowing : source_color = vec3(1.0, 0.549, 0.102);
uniform vec3 old : source_color = vec3(0.859, 0.239, 0.039);
uniform vec3 dying : source_color = vec3(0.451, 0.090, 0.039);
varying flat vec3 tone;

vec3 flight(vec3 from, vec3 go, vec3 wind, float t) {
	float slip = (1.0 - exp(-0.6 * t)) / 0.6;
	return from + go * slip + wind * (t - slip) - vec3(0.0, 1.7 * t * t, 0.0);
}

void vertex() {
	vec3 born = MODEL_MATRIX[0].xyz;
	float age = clock - born.x;
	float t = age / max(born.y, 0.01);
	if (t <= 0.0 || t >= 1.0) {
		VERTEX = vec3(0.0, 0.0, 10.0);   // behind the eye
	} else {
		vec3 from = MODEL_MATRIX[3].xyz;
		vec3 go = MODEL_MATRIX[1].xyz;
		vec3 wind = MODEL_MATRIX[2].xyz;
		vec3 p = (VIEW_MATRIX * vec4(flight(from, go, wind, age), 1.0)).xyz;
		vec3 back = p - (VIEW_MATRIX * vec4(flight(from, go, wind, age + 0.01), 1.0)).xyz;
		vec3 side = normalize(cross(back, p) + vec3(1e-6));
		p += normalize(back + vec3(1e-6)) * UV.y * min(length(back) * 5.0, min(0.12, -0.15 * p.z));   // its tail
		float width = (min(born.z, -0.02 * p.z) - p.z * 0.0014) * (1.0 - 0.6 * t * t) * (1.0 - UV.y);
		VERTEX = p + side * UV.x * width;
	}
	tone = t < 0.3 ? young : (t < 0.6 ? glowing : (t < 0.85 ? old : dying));
}

void fragment() {
	ALBEDO = tone;
}
