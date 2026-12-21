// Inside the amber glass, draw only the wet part of the bottle's inner wall.
// Where the near wall is dry, the wet far wall shows the top of the drink.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 tint : source_color = vec4(1.0);
instance uniform vec4 surface = vec4(0.0, 1.0, 0.0, 0.04);
instance uniform vec4 drink = vec4(1.0);
instance uniform float agitation = 0.0;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float depth = surface.w - dot(local, surface.xyz);
	float shake = min(1.0, 3.0 * agitation);
	if (shake > 0.0) {
		depth += shake * 0.0025 * sin(dot(local, vec3(126.0, 95.0, 64.0)) + TIME * 17.0);
	}
	if (depth < 0.0) {
		discard;
	}
	float edge = smoothstep(0.16, 0.56, abs(dot(VIEW, NORMAL)));
	vec3 body = drink.rgb * mix(vec3(0.46, 0.24, 0.20), vec3(0.94, 0.76, 0.64), edge);
	// A narrow pale meniscus swells briefly when the bottle is shaken.
	float head = 1.0 - smoothstep(0.001, 0.0026 + shake * 0.004, depth);
	vec3 top = mix(drink.rgb, vec3(1.0, 0.94, 0.72), 0.58 + shake * 0.36);
	// Tiny bubbles climb the wet wall towards the surface. Only agitated
	// beer needs them, and both eyes sample the same bottle-space positions.
	if (shake > 0.03 && FRONT_FACING && depth < 0.036 && drink.r > drink.b) {
		vec3 cell = local * 108.0;
		vec3 seed = fract(sin(floor(cell) * 7.1 + floor(cell.zxy) * 3.3) * 93.1);
		float age = fract(TIME * 2.3 + seed.x);
		vec3 centre = 0.35 + seed * 0.30 + surface.xyz * (age - 0.5) * 0.52;
		float d = length(fract(cell) - centre);
		float bubble = (1.0 - smoothstep(0.075, 0.155, d)) * (1.0 - smoothstep(0.012, 0.036, depth));
		head = max(head, bubble * shake * (4.0 * age * (1.0 - age)));
	}
	ALBEDO = tint.rgb * (FRONT_FACING ? mix(body, top, head) : top);
}
