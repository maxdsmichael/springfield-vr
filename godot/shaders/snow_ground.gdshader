// Both lawns, their paths, the sloping drive and the distant ground
// share one depth field and one continuous wind pattern in world space.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D scrapes : filter_nearest, repeat_disable;
uniform sampler2D drifts : filter_linear_mipmap, repeat_enable;
uniform float fallen;
uniform float ceiling;
uniform bool snowed_in;
uniform float light = 1.0;
varying float depth;
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
	vec2 track = textureLod(scrapes, UV, 0.0).rg;
	float exposure = snowed_in ? abs(UV2.x) : max(0.0, UV2.x);
	depth = clamp(fallen - track.r, 0.0, ceiling) * exposure + track.g;
	// Let a drift slump over the lip of the slope. The ground beneath
	// still has its true height when a tool cuts through.
	float bank = UV2.y * smoothstep(0.0, 0.038, depth);
	float wind = textureLod(drifts, ground * vec2(0.057, 0.081), 0.0).r;
	VERTEX.y += 0.0025 + depth + min(depth, 0.15) * (wind - 0.5) * 0.24 + bank;
}

void fragment() {
	float broad = texture(drifts, ground * vec2(0.057, 0.081)).r;
	float fine = texture(drifts, ground * vec2(0.25, 0.48)).r;
	float wind = broad * 0.78 + fine * 0.22;
	float slope = fwidth(depth) / max(length(fwidth(ground)), 0.001);
	// Shallow snow first settles in patches. Their edges recede together
	// wherever the sunken tracks of a blade fill in again.
	if (depth < mix(0.002, 0.021, smoothstep(0.35, 0.83, wind))) { discard; }
	float thick = smoothstep(0.0, 0.066, depth);
	float shade = smoothstep(0.26, 0.56, wind) * 0.44 + thick * 0.56;
	vec3 powder = mix(vec3(0.67, 0.80, 0.93), vec3(0.94, 0.98, 1.0), shade);
	ALBEDO = powder * light * (1.0 - 0.14 * smoothstep(0.045, 0.32, slope));
}
