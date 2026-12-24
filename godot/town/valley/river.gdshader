// The river and the reservoir: flat paint, a mirror of the sky in two or three tones, and thin lines that
// drift with the current. It is one opaque sheet. The banks cut its edge, and the paint only has to know how
// far the shore is.
//
// UV: metres along the water and across it, the town's side positive. UV2: metres to the shore, below zero in
// the water, and how open the water is: one in the middle of the reservoir, where nothing flows. Weather and sky come from landscape.gd like those of every other paint.
shader_type spatial;
render_mode specular_disabled;
#include "res://shaders/film_clock.gdshaderinc"
#include "res://town/terrain/ground.gdshaderinc"
#include "res://town/weather/weathering.gdshaderinc"
#include "res://shaders/dice.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.19, 0.49, 0.71);
uniform vec3 shoal : source_color = vec3(0.45, 0.72, 0.78);
uniform vec3 mud : source_color = vec3(0.47, 0.42, 0.33);
uniform vec3 foam : source_color = vec3(0.90, 0.96, 0.98);

const float RISE = 0.40;       // how much higher it runs in a storm. spill.gdshader rises with it

varying vec3 world;

void vertex() {
	VERTEX.y += RISE * pool;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float cut(float at, float value) {
	float soft = max(fwidth(value), 0.0005);
	return smoothstep(at - soft, at + soft, value);
}

// Where a smooth pattern crosses its middle, as a line a few centimetres wide. Broken by a second pattern,
// because one that closes on itself looks like the contour of a map.
float thread(vec2 p, vec2 across, float wide, float px) {
	float n = texture(blobs, p).r - 0.5;
	float line = 1.0 - smoothstep(wide, wide + px * 1.3, abs(n) * px / max(fwidth(n), 0.00001));
	float gap = texture(blobs, across).r;
	return line * smoothstep(0.50, 0.56, gap);
}

// All drift is whole tiles an hour, because the clock starts again each hour.
float currents(vec2 at, float hours, float hurry, float px) {
	float a = thread(vec2(at.x * 0.006 - hours * 11.0 * hurry, at.y * 0.060),
			vec2(at.x * 0.017 - hours * 27.0 * hurry, at.y * 0.047 + 0.3), 0.055, px);
	float b = thread(vec2(at.x * 0.012 - hours * 18.0 * hurry, at.y * 0.110 + 0.5),
			vec2(at.x * 0.013 - hours * 18.0 * hurry, at.y * 0.083 + 0.7), 0.035, px);
	return max(a, b * 0.8);
}

void fragment() {
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world);
	float dist = distance(CAMERA_POSITION_WORLD, world);
	float px = max(length(fwidth(world.xz)) * 0.7, 0.002);
	float now = film_seconds();
	float hours = now / 3600.0;
	float inside = RISE * 7.0 * pool - UV2.x;      // metres from the shore, now that it has moved
	float storm = pool * pool;
	float fine = 1.0 - smoothstep(0.10, 0.55, px);

	// Everything that is read along the river goes a little across the noise too. Straight along it, the same
	// bay and the same tree would come back every twenty or thirty metres.
	// The bed shows through beside the shore, in two flat steps.
	float ragged = 1.6 * (texture(blobs, vec2(UV.x * 0.035, UV.y * 0.05 + UV.x * 0.0134)).r - 0.5);
	vec3 water = mix(shoal, deep, cut(2.3 + ragged, inside) * 0.55 + cut(5.4 + 2.2 * ragged, inside) * 0.45);
	water = mix(water, mud * mix(1.12, 0.86, cut(5.0 + 2.0 * ragged, inside)), 0.80 * storm);

	// Slow swells bend the picture of the sky a little.
	float swell = texture(blobs, world.xz * 0.031 - vec2(hours * 40.0, 0.0)).r - 0.5;
	vec3 sky = mirror_at(world + vec3(swell * 26.0, 0.0, swell * 17.0), to_eye);
	// The far bank and its trees stand in the water upside down, with a torn edge.
	float tear = texture(blobs, vec2(UV.x * 0.043, inside * 0.021 + UV.x * 0.0164 - hours * 9.0)).r;
	float teeth = texture(blobs, vec2(UV.x * 0.27, inside * 0.35 + UV.x * 0.103 - hours * 60.0)).r;
	float tall = (UV.y < 0.0 ? 3.0 + 11.0 * tear : 1.2 + 2.0 * tear) + 1.6 * (teeth - 0.5);
	float bank = (1.0 - cut(tall, inside)) * (1.0 - 0.6 * storm);
	sky *= mix(vec3(1.0), vec3(0.42, 0.62, 0.50), bank);
	float graze = pow(1.0 - clamp(to_eye.y, 0.0, 1.0), 3.0);
	float mirror = mix(0.30, 0.78, graze) * (1.0 - 0.45 * storm);

	// Flat glints lie across the current like strokes of a brush.
	float glint = two_ways(blobs, vec2(UV.x * 0.055, UV.y * 0.21 + 0.2), vec2(31.0, 0.0), hours)
			* 0.72 + 0.28 * texture(blobs, vec2(UV.x * 0.21 - hours * 70.0, UV.y * 0.6)).r;
	// On open water they are wide and level. Far off they run together into plain sky.
	float open = UV2.y;
	float wide_glint = two_ways(blobs, world.xz * vec2(0.011, 0.034), vec2(6.0, 0.0), hours);
	glint = mix(glint, wide_glint, max(open, 0.55 * smoothstep(0.15, 0.6, px)));
	float lit = cut(0.665, glint) * (1.0 - bank);
	sky = mix(sky, sky_low * 1.45 + 0.02, lit * mix(0.35, 0.75, graze) * (1.0 - storm) * (1.0 - 0.55 * smoothstep(60.0, 260.0, dist)));

	// The lines gather in places and leave calm water between.
	float run = smoothstep(0.50, 0.60, texture(blobs, vec2(UV.x * 0.0065 - hours * 5.0, UV.y * 0.018 + 0.1)).r);
	fine *= mix(run, 1.0, storm) * (1.0 - open) * (1.0 - smoothstep(45.0, 110.0, dist));
	float line = mix(currents(UV, hours, 1.0, px), currents(UV * vec2(1.0, 1.4) + 7.0, hours, 4.0, px), step(0.4, storm)) * fine;
	// The edge laps in and out.
	float bend = texture(blobs, UV.x * vec2(0.06, 0.0229)).r;
	float lap = 0.16 + 0.13 * sin(now * 0.9 + UV.x * 0.31 + 9.0 * bend) + 0.5 * max(0.0, bend - 0.45);
	float rim = 1.0 - smoothstep(lap, lap + px, inside);
	float second = (1.0 - smoothstep(0.045, 0.045 + px, abs(inside - 0.75 - 1.6 * lap))) * fine * 0.6
			* step(0.5, texture(blobs, vec2(UV.x * 0.05, 0.3 + UV.x * 0.0191 + hours * 40.0)).r);
	float white = max(max(rim * 0.85, second), line * mix(0.42, 0.62, storm));

	if (rain > 0.0) {
		float drops = max(water_ring(world.xz * 1.1, px * 1.1, now), 0.8 * water_ring(world.xz * 1.7 + 9.4, px * 1.7, now + 1.3));
		white = max(white, drops * 0.5 * (1.0 - smoothstep(24.0, 52.0, dist)));
		// Beyond the rings a hard rain only takes the shine off.
		sky *= 1.0 - 0.18 * rain * smoothstep(20.0, 60.0, dist);
	}

	vec3 paint = mix(water, foam, white);
	mirror *= 1.0 - white;
	if (snow > 0.0) {
		// Ice grows out from the shore and carries snow, and loose pans of it ride down the middle.
		float grow = texture(blobs, UV.x * vec2(0.021, 0.008) + 0.4).r * 0.6 + texture(blobs, world.xz * 0.045).r * 0.4 + 0.045;
		float shelf = snow * (1.0 + 13.0 * grow * grow) - inside;
		vec2 tile = vec2(UV.x * 0.16 - floor(hours * 3600.0 * 0.06) - fract(hours * 3600.0 * 0.06), UV.y * 0.16);
		float pan = -1.0;
		// A pan floats anywhere in its cell, or they would ride down in rows. So the four nearest cells are asked.
		for (int i = 0; i < 4; i++) {
			vec2 cell = floor(tile - 0.5) + vec2(float(i % 2), float(i / 2));
			vec3 own = dice(cell);
			float h = own.z;
			vec2 off = tile - cell - own.xy;
			float turn = atan(off.y, off.x);
			float size = 0.10 + 0.20 * fract(h * 31.0) + 0.025 * sin(turn * 3.0 + h * 40.0) + 0.018 * sin(turn * 5.0 + h * 9.0);
			pan = max(pan, (size - length(off)) * 6.2 * step(1.0 - 0.75 * snow, h));
		}
		float ice = max(shelf, pan);
		float cover = smoothstep(0.0, px, ice);
		float crust = smoothstep(0.35, 0.35 + px, ice - 0.5 * texture(blobs, world.xz * 0.21).r);
		vec3 sheet = mix(vec3(0.42, 0.62, 0.76), vec3(0.80, 0.88, 0.97), crust);
		paint = mix(paint, sheet, cover);
		mirror *= 1.0 - cover * mix(0.7, 1.0, crust);
	}
	ALBEDO = paint * (1.0 - mirror) * cloud_light(world.xz);
	EMISSION = sky * mirror + lamps_in(world, to_eye, 0.0, 0.35) * 0.8 * (1.0 - storm * 0.5);
	ROUGHNESS = 1.0;
}
