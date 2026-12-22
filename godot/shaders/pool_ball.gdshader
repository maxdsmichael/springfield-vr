shader_type spatial;
render_mode unshaded;

uniform sampler2D spots : source_color, filter_linear, repeat_disable;
uniform vec3 swatches[8] : source_color;

varying vec3 local;
varying flat int number;

void vertex() {
	local = NORMAL;
	number = INSTANCE_ID;
}

void fragment() {
	vec3 n = normalize(local);
	vec3 white = vec3(1.0, 0.96, 0.84);
	vec3 paint = white;
	if (number > 0) {
		paint = swatches[(number - 1) % 8];
		if (number > 8 && abs(n.x) > 0.56) {
			paint = white;
		}
		if (abs(n.y) > 0.879) {
			vec2 spot = vec2(n.x * sign(n.y), n.z) * 0.98 + 0.5;
			vec2 cell = vec2(float(number % 4), float(number / 4));
			paint = mix(white, vec3(0.042, 0.018, 0.023), texture(spots, (cell + spot) * 0.25).a);
		}
	}
	vec3 up = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0));
	float soft = dot(NORMAL, up);
	float rim = dot(NORMAL, VIEW);
	vec3 half_light = normalize(VIEW + up + vec3(-0.23, 0.0, 0.0));
	float shine = smoothstep(0.972, 0.990, dot(NORMAL, half_light));
	vec3 surface = paint * (0.73 + 0.27 * soft) + 0.13 * pow(1.0 - max(0.0, rim), 3.0);
	surface += vec3(0.045, 0.11, 0.08) * max(-soft, 0.0);
	ALBEDO = mix(vec3(0.075, 0.038, 0.054), surface + shine * 0.58, smoothstep(0.1, 0.25, rim));
}
