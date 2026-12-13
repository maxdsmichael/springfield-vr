// A curved tongue, a rolling puff or a flake of ash. The same material
// serves all four fires. Opaque bands stay in order in both eyes.
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform int kind = 0;
varying float height;

void vertex() {
	height = VERTEX.y + 0.5;
	if (kind == 1) {
		float phase = TIME * 8.0 + float(INSTANCE_ID) * 2.4;
		float wave = phase - height * 6.4;
		VERTEX.xz *= 0.92 + 0.32 * sin(height * 5.8);
		VERTEX.xz += height * vec2(0.15 * sin(wave), 0.12 * cos(wave));
	} else if (kind == 2) {
		// Small folded lobes on the silhouette, rolling as they rise.
		float drift = float(INSTANCE_ID) * 3.7 + TIME * 2.0;
		VERTEX *= 1.0 + 0.12 * sin(drift + dot(VERTEX, vec3(9.0, 12.0, -7.0)));
	}
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), VIEW));
	vec3 tint = COLOR.rgb;
	if (kind == 1) {
		float core = step(0.15 + height * 0.92, facing);
		tint = mix(vec3(1.0, 0.23, 0.045), tint, core);
		if (height < 0.38 && facing > 0.66) {
			tint = vec3(1.0, 0.92, 0.45);
		}
	} else if (kind == 2) {
		tint *= 0.88 + step(0.46, facing) * 0.12 + step(0.68, height) * 0.09;
	}
	ALBEDO = tint;
}
