// One picture on the glass, including the station ID and the closing copy.
// The two cues share a background so the code stays still through the cut.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

uniform sampler2D artwork : source_color, filter_linear_mipmap, repeat_disable;
uniform bool closing = false;

const vec2 SHEET = vec2(1554.0, 1720.0);

vec3 overlay(vec3 base, vec2 p, float cell) {
	vec2 offset = vec2(cell * 777.0, 1260.0);
	vec2 inside = clamp(p, vec2(6.0), vec2(771.0, 454.0));
	vec4 ink = texture(artwork, (offset + inside) / SHEET);
	return mix(base, ink.rgb, ink.a);
}

void fragment() {
	vec2 face = UV * 2.0 - 1.0;
	vec2 corners = pow(abs(face), vec2(5.88));
	float rim = corners.x + corners.y;
	// A little pincushion compensation at the edges of the tube. Keep
	// the raster stationary and the finder squares close to square.
	vec2 beam = face * (0.966 + 0.027 * dot(face, face));
	vec2 p = (beam * 0.5 + 0.5) * vec2(1554.0, 1260.0);
	vec3 picture = texture(artwork, clamp(p, vec2(6.0), vec2(1548.0, 1254.0)) / SHEET).rgb;
	picture = overlay(picture, p - vec2(37.0, closing ? 165.0 : 393.0), 0.0);
	if (closing) {
		picture = overlay(picture, p - vec2(50.0, 590.0), 1.0);
	}

	// Suppress scan lines below the resolved pitch to avoid moire as
	// the picture gets smaller in a headset or a comparison recording.
	float line = p.y * (240.0 / 1260.0);
	float contrast = 1.0 - smoothstep(0.23, 0.49, fwidth(line));
	picture *= 0.975 + 0.048 * cos(line * TAU) * contrast;
	picture *= 1.0 - 0.22 * smoothstep(0.18, 0.96, rim);
	float glare = 1.0 - smoothstep(0.0, 0.54, length((face + vec2(0.66, 0.83)) * vec2(0.84, 1.65)));
	picture += vec3(0.066, 0.087, 0.12) * glare * glare;
	float bevel = smoothstep(0.57, 0.78, rim) * (1.0 - smoothstep(0.78, 0.85, rim));
	picture += vec3(0.033, 0.043, 0.079) * bevel * (1.0 - face.y);

	// Opaque return around the glass. Avoid a second transparent surface.
	vec3 rubber = vec3(0.008, 0.005, 0.021);
	ALBEDO = mix(picture, rubber, smoothstep(0.81, 0.89, rim));
}
