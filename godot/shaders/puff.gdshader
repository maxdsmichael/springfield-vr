// A puff of cartoon smoke, steam or flame for the PC (lib/pc_shapes/smoke.gd): flat tones by the light from above and a soft
// rim. The mesh is only a plain ball round it. Its lobes are worked out here, for each point of the picture. So their edges
// have no corners, and the puff thins out only where it really is thin: never in a fold between two lobes.
shader_type spatial;
// No depth_prepass_alpha: two puffs would cut each other where their balls meet, in a hard line.
render_mode specular_disabled, shadows_disabled;

uniform vec4 lobes[11];         // where each one is, and its size
uniform float lasts[11];        // and how long it lasts, from 0 to 1: some go early
uniform vec4 dye : source_color = vec4(1.0);     // its alpha: how much a fresh puff hides
uniform float flame = 0.0;      // 1: it shines by itself, 0: it takes the light that is there
varying flat float wear;
varying flat float near;
varying vec3 at;

void vertex() {
	// The script flattens a puff as it wears out. So its shape tells its age, and no puff needs a value of its own.
	wear = clamp(5.0 * (1.0 - length(MODEL_MATRIX[1].xyz) / length(MODEL_MATRIX[0].xyz)), 0.0, 1.0);
	// Before your eyes are in it, it is gone.
	near = smoothstep(0.65, 1.0, length(MODELVIEW_MATRIX[3].xyz) / length(MODEL_MATRIX[0].xyz));
	at = VERTEX;
	if (near == 0.0) {
		VERTEX = vec3(0.0);      // and costs nothing
	}
}

void fragment() {
	mat3 own = mat3(MODEL_MATRIX);
	vec3 way = -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz * own;   // from your eye, in the puff's own frame
	way = normalize(way / vec3(dot(own[0], own[0]), dot(own[1], own[1]), dot(own[2], own[2])));
	float gone = 0.7 * wear - 0.35;
	float thick = 0.0;
	float all = 0.0001;
	float far = 0.0;             // from here to the smoke: to the nearest lobe, and at its rim softly on to the one behind it
	vec4 now[11];
	for (int i = 0; i < 11; i++) {
		float left = smoothstep(gone, gone + 0.35, lasts[i]);
		float swells = 1.0 + wear * 0.35 * (lasts[i] - 0.6);
		vec3 to = lobes[i].xyz * swells - at;
		float size = lobes[i].w * swells;
		now[i] = vec4(to, left);
		float along = dot(to, way);
		float deep = 1.0 - (dot(to, to) - along * along) / (size * size);     // 1 through its middle, 0 at its rim
		if (deep > 0.0) {
			thick += left * deep * deep;
			float there = along - size * sqrt(deep);
			float counts = left * smoothstep(0.0, 0.7, deep) * exp(-10.0 * there);
			all += counts;
			far += counts * there;
		}
	}
	if (thick == 0.0) {
		discard;                 // beside the lobes
	}
	// Which way it faces there: away from all the lobes near it, not only from its own. So no light or shade ends in a corner.
	vec3 round = 0.008 * (at + way * far / all);
	for (int i = 0; i < 11; i++) {
		vec3 out_of = way * far / all - now[i].xyz;
		round += now[i].w * out_of * exp(-dot(out_of, out_of) / 0.032);
	}
	vec3 normal = normalize(own * round);
	NORMAL = (VIEW_MATRIX * vec4(normal, 0.0)).xyz;
	float up = dot(normal, vec3(0.24, 0.95, 0.20));
	float soft = 0.07 + 0.6 * wear + fwidth(up);     // in thin smoke the tones melt together
	vec3 belly = dye.rgb * mix(vec3(0.68, 0.73, 0.86), vec3(1.0, 0.42, 0.25), flame);
	// A puff of flame gets a little of the yellow from the heart of the flames. With more, or a paler one, a spark looks like popcorn.
	vec3 crown = mix(dye.rgb, mix(vec3(1.0), vec3(1.0, 0.79, 0.04), flame), mix(0.12, 0.3, flame));
	vec3 tone = mix(belly, dye.rgb, smoothstep(-soft, soft, up + 0.25));
	tone = mix(tone, crown, smoothstep(-soft, soft, up - 0.5));
	ALBEDO = tone * (1.0 - flame);
	EMISSION = tone * flame;
	ROUGHNESS = 1.0;
	// The older, the softer: with a clear rim round each lobe a thin puff would look like soap bubbles.
	ALPHA = dye.a * near * smoothstep(0.0, mix(0.2, 1.6, sqrt(wear)), sqrt(thick)) * (1.0 - smoothstep(0.2, 0.95, wear));
}

// Light goes round in smoke, so no side of it is dark. Only the strongest light counts, and a fire close by does not bleach it.
void light() {
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, min(0.8 * ATTENUATION * LIGHT_COLOR / PI, vec3(0.72)));
}
