// Upholstery that gives. Each dent is where a weight presses into the top of a cushion, in the mesh's
// own frame: x, z, how far across, how deep (behaviours/couch.gd). They are per instance, so furniture
// that shares a room's one material still dents by itself.
instance uniform vec4 dent_0 = vec4(0.0);
instance uniform vec4 dent_1 = vec4(0.0);
instance uniform vec4 dent_2 = vec4(0.0);
instance uniform vec4 dent_3 = vec4(0.0);
instance uniform vec4 dent_4 = vec4(0.0);
instance uniform float dent_top = 0.0;   // how high the seat is

const float CUSHION = 0.095;   // metres of stuffing: it gives at the top and stands still at the bottom

// The stuffing pushed out of the middle comes up again round the rim.
float dent_lift(vec2 p, vec4 d) {
	float r = distance(p, d.xy) / max(d.z, 0.001);
	float rim = smoothstep(0.75, 1.2, r) * (1.0 - smoothstep(1.2, 1.9, r));
	return d.w * (0.24 * rim + smoothstep(0.25, 1.15, r) - 1.0);
}

float dent_height(vec2 p) {
	float h = dent_lift(p, dent_0) + dent_lift(p, dent_1) + dent_lift(p, dent_2) + dent_lift(p, dent_3) + dent_lift(p, dent_4);
	return clamp(h, -0.078, 0.03);
}

// And some of it comes out of the sides.
vec2 dent_side(vec2 p, vec4 d) {
	vec2 away = p - d.xy;
	float far = max(length(away), 0.001);
	float r = far / max(d.z, 0.001);
	return away / far * d.w * 0.35 * smoothstep(0.4, 1.1, r) * (1.0 - smoothstep(1.2, 2.1, r));
}

void dent(inout vec3 at, inout vec3 normal) {
	vec4 deep = abs(vec4(dent_0.w, dent_1.w, dent_2.w, dent_3.w));
	float share = (at.y - dent_top) / CUSHION + 1.0;
	if (deep.x + deep.y + deep.z + deep.w + abs(dent_4.w) == 0.0 || share <= 0.0 || at.y > dent_top + 0.10) {
		return;
	}
	// The back and the arms stand over the seat. Fade out before reaching what shows of them, but
	// not before the top of a quilt, or the mattress would come up through it.
	float give = min(share, 1.0) * (1.0 - smoothstep(dent_top + 0.06, dent_top + 0.10, at.y));
	vec2 p = at.xz;
	float h = dent_height(p);
	const float STEP = 0.004;
	vec3 slope = vec3((dent_height(p + vec2(STEP, 0.0)) - h) / STEP * give, share < 1.0 ? h / CUSHION : 0.0,
			(dent_height(p + vec2(0.0, STEP)) - h) / STEP * give);
	normal = normalize(normal - slope * (normal.y / (1.0 + slope.y)));
	at.y += h * give;
	float belly = share < 1.0 ? 4.0 * share * (1.0 - share) : 0.0;
	at.xz += belly * (dent_side(p, dent_0) + dent_side(p, dent_1) + dent_side(p, dent_2) + dent_side(p, dent_3) + dent_side(p, dent_4));
}
