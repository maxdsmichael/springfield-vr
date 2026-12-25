// The snow that lies on a car: one sheet over all of it that faces the sky (lib/car_snow.gd). Each
// point stands as high as the snow is deep on that part of the car, less what a brush has cleared there.
// Along the edge of a surface the snow thins to nothing in a rounded rim.
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/speck.gdshaderinc"

// R: how much snow had come down, in all, when this patch was last cleared.
uniform sampler2D cuts : filter_nearest, repeat_disable;
uniform sampler2D blade_passes : filter_nearest, repeat_disable;
uniform vec4 blades;        // pivots across the car, then the rubber's heel and tip
uniform vec2 arc;           // parked angle and travel
uniform vec4 glass;         // foot (y, z), then direction up the pane
uniform float lip;
uniform vec4 bank;          // angle, direction, loose powder being pushed along the two parts of the pane
uniform float ends[5];        // where along the car one part ends and the next begins
uniform vec2 lying[6];        // for each part: metres deep where nobody cleared it, metres come down in all
uniform vec3 cell;            // one patch of that picture, across and along it, and its size in metres
varying float lies_here;      // metres of snow on this part of the car
varying float rim;
varying float keen;           // how much narrower the snow's shoulder is here than its widest
varying vec2 at;
varying vec3 contact;

// Soft noise, 0 to 1: the patches that a first dusting lies in.
float patches(vec2 p) {
	vec2 corner = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(speck(corner), speck(corner + vec2(1.0, 0.0)), f.x),
			mix(speck(corner + vec2(0.0, 1.0)), speck(corner + vec2(1.0, 1.0)), f.x), f.y);
}

// How much of its depth the snow has, by how much of the neighbourhood holds snow (the sheet's points
// say: one half along the snow's edge, 1 from 12 cm inside it). It comes up in a rounded shoulder.
// Deep snow takes all of that width. Thin snow is at its full depth sooner, `narrow` times sooner: a
// dusting that thinned over 12 cm would let every fold of the body show through it.
// Past the edge the answer is as far below nothing: there the sheet goes under the paint.
float shoulder(float share, float narrow) {
	float t = clamp(abs(share - 0.5) * 2.0 * narrow, 0.0, 1.0);
	return sign(share - 0.5) * (1.0 - (1.0 - t) * (1.0 - t));
}

// Metres of snow on one patch of the car.
float lies(vec2 place, vec2 snow) {
	return clamp(snow.y - textureLod(cuts, place, 0.0).r, 0.0, snow.x);
}

void vertex() {
	at = VERTEX.xz;
	int part = 0;
	for (int i = 0; i < 5; i++) {
		if (UV2.y > ends[i]) { part = i + 1; }
	}
	vec2 snow = lying[part];
	float depth = lies(UV, snow);
	rim = UV2.x;
	// Snow lies in soft heaps, not as a board: a centimetre or two up and down, however deep it is.
	float heap = 1.0 + 0.3 * (patches(at * 5.0) - 0.5) * smoothstep(0.01, 0.05, depth) * min(1.0, 0.06 / max(depth, 0.001));
	// At its edge the snow thins to nothing. A point past the edge goes as far under the paint as its
	// neighbour stands over it, so the sheet meets the paint along the edge.
	lies_here = depth * heap;
	keen = clamp(0.06 / max(lies_here, 0.001), 1.0, 3.0);
	float rise = shoulder(rim, keen);
	// The half centimetre keeps the sheet clear of creases in the body that are finer than its points.
	VERTEX.y += 0.005 + lies_here * rise;
	// From the seat we see the underside. Project the sight line onto the rubber's
	// plane, or a thick layer seen at an angle leaves daylight beyond the tip.
	vec3 eye = transpose(mat3(MODELVIEW_MATRIX)) * (-MODELVIEW_MATRIX[3].xyz);
	vec3 ray = VERTEX - eye;
	vec2 normal = vec2(glass.w, -glass.z);
	float across = dot(ray.yz, normal);
	float above = dot(VERTEX.yz - glass.xy, normal);
	contact = vec3(VERTEX.xz * across - ray.xz * above, across);
	// The snow's own slope, for the light: down its shoulder, and down into a patch that a brush cleared.
	vec2 swept = vec2(lies(UV + vec2(cell.x, 0.0), snow) - lies(UV - vec2(cell.x, 0.0), snow),
			lies(UV + vec2(0.0, cell.y), snow) - lies(UV - vec2(0.0, cell.y), snow)) / (2.0 * cell.z);
	float steepens = 4.0 * keen * (1.0 - clamp(abs(rim - 0.5) * 2.0 * keen, 0.0, 1.0));      // how fast the shoulder rises
	vec2 slope = lies_here * steepens * CUSTOM0.xy + heap * max(rise, 0.0) * swept;
	NORMAL = normalize(NORMAL / max(NORMAL.y, 0.3) - vec3(slope.x, 0.0, slope.y));
	// Thin snow lies a few millimetres over the glass. The sun's shadow map cannot tell so small a gap
	// from none, so where the sun only skims a screen, the glass's own shadow showed on the snow in
	// stripes. The snow is drawn where it is, but its light is worked out 5 cm off its face. The top of
	// a car bulges outward, so that point is in the car's shade only where the snow's own lie to the sun
	// has made it dark already. The shade of a house, a tree or the garage roof still falls on it.
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	VERTEX += NORMAL * 0.05;
}

// R is the last contact. G is the small roll of displaced snow in front of the
// rubber and along the outer rim. Neither the arm nor the axle sweeps the glass.
vec2 blade_cut(vec2 arm, float row, float load, float grain) {
	float radius = length(arm);
	if (radius < blades.z || radius > blades.w + lip) { return vec2(0.0); }
	float angle = atan(arm.y, arm.x) - arc.x;
	if (angle < 0.0 || angle > arc.y) { return vec2(0.0); }
	vec2 mark = textureLod(blade_passes, vec2(angle / arc.y, row), 0.0).rg;
	float reach = blades.w + 0.004 * (grain - 0.5);
	if (radius > reach) {
		return vec2(0.0, mark.g * (1.0 - smoothstep(0.0, lip, radius - reach)));
	}
	float ahead = (angle - bank.x) * bank.y * radius;
	float pushed = ahead > 0.0 ? load * (1.0 - smoothstep(0.0, lip, ahead)) : 0.0;
	return vec2(mark.r, pushed);
}

void fragment() {
	float broad = patches(at * 9.0);
	float fine = patches(at * 37.0);
	// Metres of snow at this point. It is nothing at the edge of the snow and past it.
	float stands = lies_here * max(shoulder(rim, keen), 0.0);
	// Cut at the rubber between the 5 cm vertices of the brush mesh. Retain
	// the untouched depth outside the sweep and any snow fallen since contact.
	float ridge = 0.0;
	if (arc.y > 0.0 && at.y > ends[0] && at.y < ends[2]) {
		vec2 point = !FRONT_FACING && contact.z > 0.01 ? contact.xy / contact.z : at;
		float up = (point.y - glass.y) / glass.w;
		bool low = point.y < ends[1];
		float row = low ? 0.25 : 0.75;
		float load = low ? bank.z : bank.w;
		vec2 mark = max(blade_cut(vec2(blades.x - point.x, up), row, load, fine),
				blade_cut(vec2(blades.y - point.x, up), row, load, fine));
		stands = min(stands, max(0.0, (low ? lying[1].y : lying[2].y) - mark.r));
		ridge = min(stands, mark.g) * (0.6 + 0.8 * fine);
		stands += ridge;
	}
	// The first millimetres lie in patches, and the paint shows between them. So does the last of the
	// rim: the snow's edge is a little ragged, as snow is.
	if (stands < mix(0.0004, 0.006, broad * 0.7 + fine * 0.3)) { discard; }
	float thick = smoothstep(0.0, 0.05, stands);
	vec3 powder = mix(vec3(0.74, 0.84, 0.95), vec3(0.95, 0.98, 1.0), 0.45 * broad + 0.55 * thick);
	ALBEDO = powder;
	ROUGHNESS = 1.0;
	// Seen from below, through the glass, it is a lid that the day shines through: bright where the
	// snow is thin and grey where it is deep. So it takes the light that falls on its top.
	if (!FRONT_FACING) {
		// Eye height crosses a tilted windscreen halfway up. The entire inside is the back face.
		ALBEDO = powder * mix(0.97, 0.38, smoothstep(0.0, 0.06, stands));
		ALBEDO *= 0.94 + 0.12 * fine - 0.26 * smoothstep(0.0, 0.007, ridge);
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	}
}
