// Every flame in the house in one draw, and the broad ones in a second (lib/blaze_view.gd). A copy is one
// tongue, or a bunch of them. A tongue is four flat sheets, like the cels of a cartoon: core, body, rim and ink.
//
// The core lies in front and the ink behind, a step apart. So where flames stand close their cores run
// together and the ink goes only round the outside: a burning heap is one fire, not a row of cones.
// Nothing here is see-through and nothing is left out, so it needs no sorting.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;

uniform float ink = 0.0035;
uniform float clock = 0.0;    // from script: it stops when the game does
uniform vec3 film = vec3(1.0);   // what brings its colours back where a film curve pales them (Forward+ only)
uniform vec3 line_colour : source_color = vec3(0.102, 0.063, 0.063);
uniform vec3 core : source_color = vec3(1.0, 0.910, 0.341);
uniform vec3 body : source_color = vec3(1.0, 0.561, 0.110);
uniform vec3 rim : source_color = vec3(0.961, 0.298, 0.051);
uniform vec3 gas_core : source_color = vec3(0.780, 0.941, 1.0);
uniform vec3 gas_body : source_color = vec3(0.200, 0.620, 1.0);
uniform vec3 gas_rim : source_color = vec3(0.122, 0.341, 0.902);

varying flat vec3 low;     // its colour up to where the gas burns blue
varying flat vec3 high;    // and above that
varying flat float blue;
varying float up;

// INSTANCE_CUSTOM: seed, heat (0 dying, 1 burning, 2 in the middle of a fire), gas, how lively it is.
// COLOR: the way the surface it burns on faces, as long as the flame stands off it (0: it burns on nothing),
// and how fast it flickers.
void vertex() {
	float shell = UV.x;
	up = UV.y;
	float wide = length(MODEL_MATRIX[0].xyz);
	float beat = clock * COLOR.a + INSTANCE_CUSTOM.x * 40.0 + dot(UV2, vec2(23.0, 31.0));
	float heat = INSTANCE_CUSTOM.y;
	float live = INSTANCE_CUSTOM.w;

	// A cooling flame loses its core first. In the middle of a fire the cores swell until they are one.
	float amid = max(0.0, heat - 1.0);
	float fat = shell < 0.5 ? smoothstep(0.1, 0.6, heat) * (1.0 + 0.45 * amid)
			: (shell < 1.5 ? mix(0.6, 1.0, min(heat, 1.0)) * (1.0 + 0.2 * amid) : 1.0);
	// Bulges run up it, and it sways more towards its tip.
	fat *= 1.0 + 0.17 * live * sin(beat * 1.3 - up * 8.0) * smoothstep(0.0, 0.35, up);
	float high_as = 1.0 + (0.09 * sin(beat * 0.9) + 0.05 * sin(beat * 2.3)) * live;
	vec2 sway = vec2(sin(beat - up * 4.6), cos(beat * 0.83 - up * 3.9)) * 0.24 * live * up * up;

	// It always turns its flat side to the eye, so its outline is the drawn curve from everywhere. Whoever
	// bends over a fire would look along it and see a lump: there it leans until its curve is seen.
	float tall = length(MODELVIEW_MATRIX[1].xyz);
	vec3 axis = MODELVIEW_MATRIX[1].xyz / tall;
	vec3 look = normalize(MODELVIEW_MATRIX[3].xyz + MODELVIEW_MATRIX[1].xyz * 0.5);   // from between the eyes, so that they agree
	float along = dot(axis, look);
	if (abs(along) > 0.6) {
		vec3 over = axis - along * look + vec3(0.0, 0.2 * (abs(along) - 0.6), 0.0);
		axis = sign(along) * 0.6 * look + 0.8 * normalize(over - dot(over, look) * look);
	}
	vec3 m = MODELVIEW_MATRIX[3].xyz + mat3(MODELVIEW_MATRIX) * vec3(UV2.x + sway.x, 0.0, UV2.y + sway.y) + axis * tall * VERTEX.y * high_as;
	float far = length(m - EYE_OFFSET);
	wide = min(wide, 0.8 * far);   // right at the eye it is thin: it must not close round it
	vec3 side = normalize(cross(axis, normalize(EYE_OFFSET - m)) + vec3(1e-4, 0.0, 0.0));
	vec3 p = m + side * VERTEX.x * wide * fat;
	if (shell > 2.5) {
		fat = min(ink * clamp(-p.z, 0.5, 4.0), 0.08 * wide);
		p = ink > 0.0 ? p + (side * NORMAL.x + axis * NORMAL.y) * fat : m;   // off: no shell at all
	}

	// Each shell a step behind the last, from the front of the flame on, and all of them on their side of the
	// surface they burn on. The wick of a candle stands before its flame.
	vec3 ray = normalize(p - EYE_OFFSET);
	float least = max(0.0008, far * 0.0003);
	float gap = min(0.45 * wide, live > 0.9 ? 0.3 : 0.012);   // small in a hearth: a log hides all of a flame there, or none of it
	float front = live > 0.9 ? -min(min(0.5 * wide, 0.4), 0.5 * far) : 0.0;
	float off = length(COLOR.rgb);
	if (off > 0.0) {
		vec3 face = mat3(VIEW_MATRIX) * COLOR.rgb / off;
		float into = -dot(ray, face);
		if (abs(into) > 0.02) {
			float room = (dot(EYE_OFFSET + ray * far - MODELVIEW_MATRIX[3].xyz, face) + off) / into;   // as far behind it as that surface is
			room = clamp(room, -1.5 * wide, 1.5 * wide);   // seen along that surface it would be moved past the eye
			if (into > 0.0) {
				gap = clamp((room - least - front) / 3.0, least, gap);
				front = min(front, room - least - 3.0 * gap);
			} else {
				front = max(front, room + least);
			}
		}
	}
	VERTEX = EYE_OFFSET + ray * (far + front + shell * gap);

	low = shell > 2.5 ? line_colour : (shell > 1.5 ? gas_rim : (shell > 0.5 ? gas_body : gas_core));
	high = shell > 2.5 ? line_colour : (shell > 1.5 ? rim : (shell > 0.5 ? body : core)) * (OUTPUT_IS_SRGB ? vec3(1.0) : film);
	blue = INSTANCE_CUSTOM.z;
}

void fragment() {
	ALBEDO = up < blue ? low : high;
}
