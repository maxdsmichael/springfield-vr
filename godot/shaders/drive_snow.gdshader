shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D scrapes : filter_linear, repeat_disable;
uniform float fallen;
uniform float ceiling;
uniform float light = 1.0;
varying float depth;

void vertex() {
	depth = clamp(fallen - textureLod(scrapes, UV, 0.0).r, 0.0, ceiling);
	VERTEX.y += depth;
}

void fragment() {
	if (depth < .003) { discard; }
	float lip = smoothstep(.11, .23, length(vec2(dFdx(depth), dFdy(depth))) / max(fwidth(VERTEX.x) + fwidth(VERTEX.y) + fwidth(VERTEX.z), .001));
	vec3 powder = mix(vec3(.68,.82,.96), vec3(.91,.97,1.0), smoothstep(.006,.055,depth));
	ALBEDO = powder * light * (1.0 - .19 * lip);
}
