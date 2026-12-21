// The town's drawn clouds. The sky dome and the opening title both paint with this, so a cloud
// looks the same in either. The drawings come from tools/draw_clouds.py: distances to the outline,
// to the lit part and to the pen strokes, eight clouds in two columns. One texture read is a cloud.
uniform sampler2D cloud_atlas : filter_linear_mipmap, repeat_disable;

const float CLOUD_RANGE = 0.1;   // the same number as RANGE in draw_clouds.py
const float CLOUD_TEXELS = 256.0; // the picture's pixels to one cloud unit

vec3 sky_weights(float h) {
	float daylight = smoothstep(5.55, 7.6, h) * (1.0 - smoothstep(17.3, 19.65, h));
	float twilight = smoothstep(4.8, 6.35, h) * (1.0 - smoothstep(6.35, 8.0, h))
			+ smoothstep(16.95, 18.55, h) * (1.0 - smoothstep(18.55, 20.35, h));
	return vec3(daylight, twilight, (1.0 - daylight) * (1.0 - twilight));
}

// Colours for the hour and the weather. weights: day, twilight, night. Call it for each vertex.
void cloud_palette(vec3 weights, float rain, out vec3 top, out vec3 low, out vec3 ink) {
	float dusk = weights.y;
	float night = weights.z;
	top = mix(vec3(1.34, 1.31, 1.23), vec3(1.19, 0.62, 0.32), dusk);
	top = mix(top, vec3(0.106, 0.137, 0.258), night);
	low = mix(vec3(0.50, 0.76, 1.12), vec3(0.62, 0.145, 0.25), dusk);
	low = mix(low, vec3(0.052, 0.065, 0.143), night);
	top = mix(top, vec3(0.150, 0.198, 0.272) * (1.0 - 0.79 * night), rain);
	low = mix(low, vec3(0.049, 0.064, 0.124) * (1.0 - 0.79 * night), rain);
	ink = mix(vec3(0.070, 0.180, 0.390), vec3(0.150, 0.030, 0.125), dusk);
	ink = mix(ink, vec3(0.014, 0.020, 0.052), max(rain, night));
}

// p runs from -1 to 1 across a cloud and -0.5 to 0.5 up. px is the size of a screen pixel in the
// same units. The level of detail is worked out from it, never from the texture coordinate, whose
// jump from one cloud to the next would draw a seam.
vec4 cloud_field(vec2 p, float which, float px) {
	vec2 at = clamp(vec2(p.x * 0.5 + 0.5, 0.5 - p.y), vec2(0.012, 0.024), vec2(0.988, 0.976));
	at = (at + vec2(mod(which, 2.0), floor(which * 0.5))) * vec2(0.5, 0.25);
	vec4 f = textureLod(cloud_atlas, at, clamp(log2(px * CLOUD_TEXELS), 0.0, 3.0));
	return vec4((f.rgb * 2.0 - 1.0) * CLOUD_RANGE, f.a);
}

// Colour, and how much of the pixel the cloud covers. The pen presses harder on the shaded side.
// nib is 1 for the drawing's own line. A cloud close to the lens needs a finer one.
vec4 cloud_paint(vec4 f, float px, float nib, vec3 top, vec3 low, vec3 ink) {
	float soft = max(px * 0.8, 0.0008);
	float lit = smoothstep(-soft - 0.0015, soft + 0.0015, f.g);
	vec3 shade = low * (1.05 - 0.17 * smoothstep(0.0, 0.085, -f.g));
	vec3 fill = mix(shade, top * (0.925 + 0.095 * f.a), lit);
	float pen = max(mix(0.0098, 0.0050, lit) * nib, px * 0.9);
	float line = max(1.0 - smoothstep(-soft, soft, f.r - pen), smoothstep(-soft, soft, f.b - 0.009 * (1.0 - nib)));
	return vec4(mix(fill, ink, line), smoothstep(-soft, soft, f.r));
}
