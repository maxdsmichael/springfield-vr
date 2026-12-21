// One opaque batch for both eyes. Each copy starts as the same open tube.
// Collapse the ends into points, then bend its centre line into the flow.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform float clock = 0.0;
uniform vec3 impact = vec3(0.0); // world normal of the first obstruction
varying float heat;

void vertex() {
	float id = float(INSTANCE_ID);
	float seed = id * 2.39996;
	float u = 0.5 - VERTEX.y;
	float t = u;
	float arc = max(0.0, sin(u * PI));
	bool hit = dot(impact, impact) > 0.5;
	float wave = sin(u * 23.0 - clock * 19.0 + seed);
	// A spark travels as a whole. Bending it like a long fork would stretch
	// the little streak into a hoop when looking along the flame.
	float bend = INSTANCE_ID < 14 ? 0.52 * sin(seed + clock * 5.0 - u * 7.0) : 0.0;
	float angle = seed + bend;
	vec2 outwards = vec2(cos(angle), sin(angle));
	float radius;
	vec2 centre = vec2(0.0);

	if (INSTANCE_ID == 0) {
		// The pale centre stays connected even as the other flames peel away.
		radius = (0.026 + u * (0.245 + 0.033 * wave)) * (1.0 - smoothstep(hit ? 0.91 : 0.60, 1.0, u));
		heat = 1.24 - 0.90 * u + 0.11 * wave;
	} else if (INSTANCE_ID < 8) {
		// Long forks of unequal length. Their tips whip out and curl back.
		float tip = 0.74 + 0.19 * sin(seed * 3.0 + clock * 6.0);
		t = mix(0.06 + 0.15 * fract(id * 0.73), tip, u);
		centre = outwards * (0.38 * t + 0.042 * arc * wave);
		radius = arc * (0.059 + t * 0.065 + 0.020 * wave) * (1.3 - 0.66 * u);
		heat = 0.88 - 0.63 * u + 0.12 * wave;
	} else {
		float age = fract(clock * (1.08 + 0.42 * fract(id * 0.38)) + id * 0.618);
		float swell = sin(PI * age);
		if (INSTANCE_ID < 14) {
			// Rolling lobes grow from the core and trail off before the tip.
			t = 0.02 + age * 0.64 + u * 0.34;
			centre = outwards * t * (0.28 + 0.19 * u);
			radius = (0.063 + 0.072 * age) * arc * swell * (1.45 - u);
			heat = 0.77 - 0.48 * age - 0.16 * u + 0.14 * wave;
		} else {
			// Detached gold flecks follow shorter paths through the gaps.
			t = 0.09 + age * 0.85 + 0.06 * u;
			centre = outwards * (0.085 + t * 0.53);
			radius = (0.008 + 0.014 * fract(id * 0.47)) * arc * swell;
			heat = 1.17 - 0.73 * age;
		}
	}

	// Lift in world up, projected into the tube's cross-section. Short bursts
	// stay narrow. No vertex moves beyond the end of the visible plume.
	vec2 up = vec2(MODEL_MATRIX[0].y, MODEL_MATRIX[2].y);
	float spread = smoothstep(0.0, 2.7, length(MODEL_MATRIX[1].xyz));
	// At impact the tip flares over the mark. In open air it rises freely.
	float drift = hit ? 1.0 - smoothstep(0.46, 1.0, t) : 1.0;
	centre += drift * up * (0.29 * t * t + 0.052 * t * sin(t * 15.0 - clock * 11.0));
	centre += drift * t * 0.056 * vec2(sin(t * 19.0 - clock * 14.0), cos(t * 13.0 - clock * 10.0));
	VERTEX.xz = (centre + VERTEX.xz * radius) * (0.14 + 0.86 * spread);
	if (hit) {
		// At a glancing angle the near fork reaches the wall before the centre.
		vec3 side = MODEL_MATRIX[0].xyz * VERTEX.x + MODEL_MATRIX[2].xyz * VERTEX.z;
		float approach = max(0.001, dot(impact, MODEL_MATRIX[1].xyz));
		t = min(t, max(0.0, 1.0 + dot(impact, side) / approach));
	}
	VERTEX.y = 0.5 - t;
}

void fragment() {
	float h = heat + 0.34 * abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = h > 1.10 ? vec3(1.0, 0.99, 0.79) :
			(h > 0.87 ? vec3(1.0, 0.91, 0.22) :
			(h > 0.64 ? vec3(1.0, 0.65, 0.045) :
			(h > 0.41 ? vec3(1.0, 0.32, 0.025) : vec3(0.96, 0.12, 0.025))));
}
