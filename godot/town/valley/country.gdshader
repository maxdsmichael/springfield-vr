// The fields, woods and mountains across the river. They are never nearer than forty metres, so the paint
// draws what the ground carries: treetops on the hills, hedges round the fields and furrows in them.
// Near the river it is the same colour as outdoors.gdshader, so the two meadows meet without a line.
//
// COLOR.a: the turf tag of outdoors.gdshader, or one for bare rock. UV.x: how likely a wood is here.
// UV.y: across the furrows, zero where nothing is sown. UV2: metres to the two nearest edges of the field.
shader_type spatial;
render_mode specular_disabled, depth_draw_always;
#include "res://shaders/film_clock.gdshaderinc"
#include "res://town/terrain/ground.gdshaderinc"
#include "res://town/weather/weathering.gdshaderinc"
#include "res://shaders/dice.gdshaderinc"

uniform int season = 0;        // summer, spring, autumn, winter
uniform float flakes = 0.0;    // how thick the snow is falling now
uniform vec4 town = vec4(-254.0, -164.0, 314.0, 342.0);

varying vec3 world;
varying vec3 up;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (COLOR.a < 0.9) {
		COLOR.rgb = season == 1 ? mix(COLOR.rgb, vec3(0.56, 0.81, 0.25), 0.5)
				: season == 2 ? mix(COLOR.rgb, vec3(0.75, 0.67, 0.28), 0.55)
				: season == 3 ? mix(COLOR.rgb, vec3(0.62, 0.64, 0.56), 0.83) : COLOR.rgb;
	}
	COLOR.rgb = to_linear(COLOR.rgb);
}

float cut(float at, float value) {
	float soft = max(fwidth(value), 0.0005);
	return smoothstep(at - soft, at + soft, value);
}

// Round crowns, each in front of the ones behind it, so a wood is drawn as scallops. `back` points away from
// the town, the way the wood recedes. A tree stands anywhere in its cell, or the wood looks planted in rows.
// rgb is the finished paint, a is how much of a top it is.
vec4 crowns(vec2 p, vec2 back, float size, float evergreen, float px) {
	vec2 q = p / size;
	vec2 base = floor(q) - 1.0;
	float best = -1000.0;
	vec2 lean = vec2(0.0);
	float mine = 0.0;
	for (int i = 0; i < 9; i++) {
		vec2 cell = base + vec2(float(i % 3), float(i / 3));
		vec3 own = dice(cell);
		vec2 off = q - cell - own.xy;
		// Wide enough to close over the odd places, and never so wide that a cell farther off would matter.
		float r = 0.85 + 0.15 * fract(own.z * 5.3);
		// Of all the crowns over this spot, the nearest one is seen. Between them it is dark.
		float front = dot(off, off) < r * r ? dot(off, back) : -500.0 - dot(off, off);
		if (front > best) {
			best = front;
			lean = off / r;
			mine = own.z;
		}
	}
	bool gap = best < -400.0;
	float kind = fract(mine * 71.0);
	vec3 leaf = mix(vec3(0.052, 0.205, 0.075), vec3(0.105, 0.300, 0.075), fract(mine * 7.7));
	vec3 needle = vec3(0.030, 0.150, 0.095);
	if (season == 1) {
		leaf = mix(leaf, vec3(0.23, 0.55, 0.08), 0.5);
	} else if (season == 2) {
		float s = fract(mine * 7.7);
		leaf = s < 0.22 ? vec3(0.42, 0.13, 0.03) : s < 0.47 ? vec3(0.62, 0.07, 0.03) : s < 0.74 ? vec3(0.76, 0.17, 0.035) : vec3(0.86, 0.50, 0.07);
	} else if (season == 3) {
		leaf = mix(vec3(0.16, 0.115, 0.10), vec3(0.22, 0.17, 0.155), fract(mine * 7.7));
	}
	vec3 paint = mix(leaf, needle, step(kind, evergreen));
	// The top of each is lit and its foot is in shade, in three flat steps.
	float tone = gap ? -1.0 : dot(lean, back) + 0.35 * dot(lean, vec2(-back.y, back.x)) + 0.06;
	float soft = max(px / size * 1.4, 0.02);
	float seen = 1.0 - smoothstep(0.16, 0.42, px / size);
	float top = smoothstep(0.50 - soft, 0.50 + soft, tone);
	float belly = 1.0 - smoothstep(-0.22 - soft, -0.22 + soft, tone);
	paint *= mix(1.0, 1.0 + 0.34 * top - 0.42 * belly, seen);
	// Far off a wood is one colour with a little life in it.
	vec3 all = season == 1 ? vec3(0.14, 0.36, 0.08) : season == 2 ? vec3(0.42, 0.18, 0.045) : season == 3 ? vec3(0.13, 0.13, 0.115) : vec3(0.065, 0.235, 0.080);
	paint = mix(all * mix(0.9, 1.1, fract(mine * 3.1)), paint, mix(0.35, 0.85, seen));
	return vec4(paint, mix(0.4, top, seen));
}

void fragment() {
	vec3 paint = COLOR.rgb;
	float dist = distance(CAMERA_POSITION_WORLD, world);
	float px = max(length(fwidth(world.xz)) * 0.7, 0.002);
	float out_of_town = length(max(max(town.xy - world.xz, world.xz - town.zw), vec2(0.0)));
	vec3 n = normalize(up);
	bool turf = COLOR.a < 0.9;
	float top = 0.35;
	float trees = 0.0;
	if (turf) {
		if (season == 2) {
			paint *= mix(vec3(0.78, 0.98, 0.88), vec3(1.18, 0.94, 0.81), texture(drifts, world.xz * vec2(0.037, 0.029)).r);
		}
		paint *= 1.0 + 0.20 * gust_crest(world.xz);
		if (UV.y != 0.0) {
			float furrow = abs(fract(UV.y) - 0.5) * 2.0;
			float w = fwidth(UV.y) * 2.0;
			paint *= 1.0 - 0.13 * (smoothstep(0.5 - w, 0.5 + w, furrow) - 0.5) * (1.0 - smoothstep(0.35, 0.9, w));
		}
		// Woods end in a scalloped line, never along the edges of the mesh.
		// The height counts too, or the edge would run straight down a steep slope.
		vec2 along = world.xz + world.y * vec2(0.9, -0.7);
		float ragged = 0.34 * (texture(blobs, along * 0.0105).r - 0.5) + 0.16 * (texture(blobs, along * 0.043).r - 0.5);
		trees = cut(0.5, UV.x + ragged);
		float hedge = min(UV2.x, UV2.y) + 1.6 * (texture(blobs, world.xz * 0.09).r - 0.5);
		trees = max(trees, (1.0 - cut(1.5, hedge)) * step(0.18, texture(blobs, world.xz.yx * 0.011).r));
		if (trees > 0.0) {
			float high = smoothstep(18.0, 60.0, world.y);
			// On a steep slope the treetops are laid on from the side, or they would run down it like paint.
			bool flat_ground = n.y > 0.66;
			vec2 seat = flat_ground ? world.xz : abs(n.x) > abs(n.z) ? world.zy : world.xy;
			vec2 back = flat_ground ? normalize(world.xz - (town.xy + town.zw) * 0.5) : vec2(0.0, 1.0);
			px = max(length(fwidth(world)) * 0.6, 0.002);
			vec4 crown = crowns(seat, back, 8.0, 0.24 + 0.55 * high, px);
			paint = mix(paint, crown.rgb, trees);
			top = mix(top, crown.a, trees);
		}
	} else {
		// Beds of rock run round a mountain, a shade apart.
		float bed = world.y * 0.075 + 1.1 * (texture(blobs, world.xz * 0.0052).r - 0.5) + 0.35 * (texture(blobs, world.xz * 0.021).r - 0.5);
		float w = fwidth(bed);
		float band = smoothstep(0.62 - w, 0.62 + w, fract(bed)) * (1.0 - smoothstep(0.92 - w, 0.92 + w, fract(bed)));
		paint *= 1.0 - 0.13 * band * (1.0 - smoothstep(0.2, 0.6, w));
	}
	paint *= 1.0 - wet * (turf ? 0.13 : 0.22);
	if (snow > 0.0) {
		float grain = texture(blobs, world.xz * 0.0045).r;
		// High up it lies by height, and the snow line climbs as it melts. Patches there would look like a cow.
		float height = 0.8 - 0.6 * smoothstep(20.0, 110.0, world.y) + 0.2 * (grain - 0.5);
		float lie = snow * 1.32 - 0.10 - 0.84 * mix(grain, height, smoothstep(14.0, 40.0, world.y));
		float cover = smoothstep(0.0, 0.045 + px * 0.05, lie) * smoothstep(0.30, 0.62, n.y + 0.25 * snow);
		vec3 powder = mix(vec3(0.62, 0.74, 0.90), vec3(0.96, 0.98, 1.0), smoothstep(0.40, 0.44, grain));
		// A wood stays dark under its white tops.
		cover *= mix(1.0, 0.16 + 0.70 * top * snow, trees);
		paint = mix(paint, powder, cover);
	}
	// Clouds throw larger shadows the farther off the hills are. Small ones would look like camouflage.
	float shadow = 1.0;
	if (shade.x > 0.0) {
		vec2 drift = film_seconds() * vec2(12.0, 5.0) / 3600.0;
		float wide = smoothstep(0.58, 0.64, texture(blobs, world.xz * 0.00125 - drift * 0.5).r);
		shadow = mix(cloud_light(world.xz), 1.0 - shade.x * 0.8 * wide, smoothstep(30.0, 110.0, out_of_town));
	}
	ALBEDO = paint * shadow;
	ROUGHNESS = 1.0;
	// In rain and in falling snow the clouds come down over the mountains, lower the worse it gets. The trees
	// of banks.gd stand below the lowest. Above all peaks in fair weather, so nothing is ever half seen through.
	float base = mix(330.0, 34.0, sqrt(max(rain, flakes)));
	ALPHA = 1.0 - smoothstep(base, base + 46.0, world.y + 20.0 * (texture(blobs, world.xz * 0.0021).r - 0.5));
}
