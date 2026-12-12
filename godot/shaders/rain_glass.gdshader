// Tiny beads and the occasional long runnel, on the plane of the real glass.
// Wind pressure drives both these marks and the recorded taps on that pane.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec2 wind;
uniform float gust;
uniform float light = 1.0;
varying vec2 metres;
varying float pressure;
varying float across;

void vertex() {
	vec3 n = MODEL_MATRIX[2].xyz;
	across = dot(wind, MODEL_MATRIX[0].xz);
	float against = max(0.0, -dot(wind, n.xz));
	pressure = min(1.0, 0.13 + 0.24 * gust + 0.29 * against);
	metres = VERTEX.xy + MODEL_MATRIX[3].xy + MODEL_MATRIX[3].zz;
}

void fragment() {
	vec2 cell = metres * vec2(11.0, 4.4);
	vec2 tile = floor(cell);
	float h = fract(52.982 * fract(dot(tile, vec2(0.06711, 0.00584))));
	float phase = fract(TIME * (0.29 + 0.22 * h) + 17.0 * h);
	float run = smoothstep(0.23, 0.84, phase);
	vec2 d = fract(cell) - vec2(0.19 + 0.62 * fract(h * 29.3), 0.78 - 0.59 * run);
	d.x += d.y * across * 0.055;
	d.y *= 2.5;
	float radius = 0.030 + 0.055 * fract(11.7 * h);
	float r = length(d);
	float bead = 1.0 - smoothstep(radius * 0.6, radius + 0.012, r);
	float trail = (1.0 - smoothstep(0.0, radius * 0.67, abs(d.x))) * step(0.0, d.y) * (1.0 - smoothstep(0.0, run * 1.45 + 0.01, d.y));
	float shine = smoothstep(-0.03, 0.04, d.y - d.x);
	ALBEDO = mix(vec3(0.15, 0.28, 0.40), vec3(0.93, 0.98, 1.0), max(shine, trail)) * light;
	ALPHA = max(bead * 0.72, trail * 0.33) * smoothstep(0.0, 0.04, phase) * (1.0 - smoothstep(0.8, 1.0, phase)) * smoothstep(h - 0.12, h + 0.10, pressure);
}
