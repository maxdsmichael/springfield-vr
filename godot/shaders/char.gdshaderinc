// Char, soot and embers over whatever a thing is painted with (lib/burn_skin.gd): a second skin that is
// left out where nothing has burnt. It is pulled a hair towards the eye, so it lies on the paint.
#include "burn.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0);   // the room's light (House.light)
uniform float soot = 0.0;                       // 1: it cannot burn, and has only soot on it

varying vec3 at;
varying vec3 out_way;
varying flat vec3 grain;

void vertex() {
	at = (burn_to * vec4(VERTEX, 1.0)).xyz;
	out_way = mat3(burn_to) * NORMAL;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz -= normalize(v.xyz - EYE_OFFSET) * max(0.0012, -v.z * 0.0006);
	POSITION = PROJECTION_MATRIX * v;
	// Wood is grained the long way of the thing.
	vec3 size = burn_grid * burn_cell;
	grain = size.x >= max(size.y, size.z) ? vec3(4.0, 40.0, 40.0) : (size.y >= size.z ? vec3(40.0, 4.0, 40.0) : vec3(40.0, 40.0, 4.0));
}

void fragment() {
	vec3 n = normalize(out_way);
	// The patches are square. Looked up a little astray, now this way and now that, the burn does not show it.
	vec3 astray = at / burn_cell;
	astray = burn_cell * 0.35 * sin(astray.yzx * 2.3 + 1.7 * sin(astray.zxy * 1.9));
	vec4 burn = burn_at(at + astray - n * dot(astray, n), n);
	if (burn.r < 0.03) {
		discard;
	}
	float lump = burn_lump(at * 13.0) - 0.5;
	float streak = (burn_lump(at * grain) - 0.5) * smoothstep(14.0, 4.0, -VERTEX.z);   // too fine to see from afar
	float dark = burn.r + mix(0.42 * lump + 0.34 * streak, 0.5 * lump, soot) * smoothstep(0.0, 0.3, burn.r);
	if (dark < 0.17) {
		discard;
	}
	vec3 paint = dark < 0.34 ? singe : (dark < 0.6 ? brown : coal);
	if (dark > 1.08 && burn.g < 0.5) {   // burnt right down
		paint = ash;
	}
	paint = mix(paint, dark < 0.5 ? ash : mix(ash, coal, 0.65), soot) * mix(vec3(0.35), vec3(1.0), tint);
	// The black splits, and here and there it glows in the cracks.
	float glow = burn.g * smoothstep(0.4, 0.8, burn.r) * (1.0 - soot);
	if (glow > 0.0) {
		float crack = abs(lump + 0.5 * streak);
		glow *= 2.0 * smoothstep(0.35, 0.8, burn_lump(at * 5.0));
		if (crack < 0.08 * glow) {
#ifdef SUNLIT
			EMISSION = crack < 0.035 * glow ? hot : ember;
			paint = vec3(0.0);
#else
			paint = crack < 0.035 * glow ? hot : ember;
#endif
		}
	}
	ALBEDO = paint;
}
