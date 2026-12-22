// What a shovel does to the snow at number 742. Untouched snow is painted on the ground here as it is all
// over town (outdoors.gdshader), so this sheet leaves it alone: no edge can show at the lot line.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D scrapes : filter_nearest, repeat_disable;
uniform sampler2D drifts : filter_linear_mipmap, repeat_enable;
uniform float fallen;
uniform float ceiling;
uniform bool snowed_in;
uniform float share = 1.0;     // how much of the snowfall has not melted yet
varying float cleared;         // 0 untouched, 1 down to the ground
varying float heap;            // metres of snow drawn above the ground
varying vec2 ground;
varying float inside;        // 0 on the public walk and at the lot line, 1 well within the lot

void vertex() {
	ground = VERTEX.xz;
	inside = UV2.y;
	vec2 track = textureLod(scrapes, UV, 0.0).rg;
	float whole = min(fallen, ceiling);
	float left = clamp(fallen - track.r, 0.0, ceiling);
	cleared = whole > 0.0 && UV2.x != 0.0 ? 1.0 - left / whole : 0.0;
	// UV2: how open the spot is to the sky, and how far it is inside the lot.
	float deep = snowed_in ? left * abs(UV2.x) * UV2.y : 0.0;
	heap = (deep + track.g) * share;
	float wind = textureLod(drifts, ground * vec2(.057, .081), 0.0).r;
	VERTEX.y += .004 + heap + min(heap, .15) * (wind - .5) * .24;
	NORMAL = vec3(0.0, 1.0, 0.0);
	if (COLOR.a < .9) {        // a lawn in winter, as outdoors.gdshader has it
		COLOR.rgb = mix(COLOR.rgb, vec3(.62, .64, .56), .83);
	}
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)), step(.04045, COLOR.rgb));
	}
}

void fragment() {
	float field = texture(drifts, ground * vec2(.057, .081)).r * .78 + texture(drifts, ground * vec2(.25, .48)).r * .22;
	// The town sweeps its walks. Here the drift thins out before the pavement, and the swept end of the walk
	// would show as a bare patch with a torn edge. Snowed in, 742's own walk is white until someone digs.
	bool buried = snowed_in && inside > .0001 && COLOR.a > .9 && cleared < .5;
	bool snowy = buried || heap > mix(.006, .021, smoothstep(.35, .83, field));
	if (!snowy && cleared < .5) { discard; }
	vec3 paint = COLOR.rgb;
	if (snowy) {
		float slope = fwidth(heap) / max(length(fwidth(ground)), .001);
		paint = mix(vec3(.65, .77, .89), vec3(.96, .98, 1.0), field) * (1.0 - .22 * smoothstep(.045, .45, slope));
	} else if (cleared < .68) {
		paint = vec3(.52, .62, .78);     // the cut edge of the snow, in its own shade
	}
	ALBEDO = paint;
	ROUGHNESS = 1.0;
	SPECULAR = .32;
}
