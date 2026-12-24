// Tiny beads and the occasional long runnel, on the plane of the real glass.
// Wind pressure drives both these marks and the recorded taps on that pane.
// Laid on with premultiplied alpha: a bead dims a little of what is behind it on its dark side and adds
// light of its own where it shines. So it reads as water on any glass, whatever is behind it: a lit
// window glowing warm at night (a bead drawn in its own flat colour there was darker than the glow, a
// speck of dirt), the dark yard seen from inside, or a bright daytime sky.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha;
#include "res://shaders/film_clock.gdshaderinc"
#include "res://shaders/weather_marks.gdshaderinc"
uniform vec2 wind;
uniform float gust;
uniform float light = 1.0;
uniform float frost = 0.0;
uniform bool detailed = false;
uniform sampler2D crystals : filter_linear_mipmap, repeat_enable;
varying vec2 metres;
varying vec2 half_size;
varying float pressure;
varying float across;
varying float detail;

void vertex() {
	vec3 n = MODEL_MATRIX[2].xyz;
	detail = 1.0 - smoothstep(8.0, 14.0, distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz));
	across = dot(wind, MODEL_MATRIX[0].xz);
	float against = max(0.0, -dot(wind, n.xz));
	pressure = min(1.0, 0.13 + 0.24 * gust + 0.29 * against);
	metres = VERTEX.xy + MODEL_MATRIX[3].xy + MODEL_MATRIX[3].zz;
	half_size = abs(VERTEX.xy);
	if (detailed) {
		// Raising the sash shortens the wet pane. Size the beads and
		// the frost in real metres even while the rail moves.
		metres.y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
		half_size.y *= length(MODEL_MATRIX[1].xyz);
		across = clamp(across, -6.0, 6.0);
	}
}

void fragment() {
	if (frost > 0.0) {
		// Distance in metres keeps the frost the same size on a narrow
		// pane and a picture window. Moisture pools over the sill.
		vec2 d = (1.0 - abs(UV * 2.0 - 1.0)) * half_size;
		float edge = min(d.x, d.y * (UV.y > .5 ? .67 : 1.0));
		float cloud = texture(crystals, metres * .88).r;
		float grain = two_ways(crystals, metres * vec2(6.3, 4.9));
		float front = frost * (.035 + .18 * cloud + .058 * grain);
		float fog = 1.0 - smoothstep(0.0, front * 1.9, edge);
		float ice = 1.0 - smoothstep(front * .45, front, edge);
		float ridge = 1.0 - smoothstep(.012, .08, abs(grain - .5));
		float alpha = detail * (fog * .22 + ice * (.27 + .21 * ridge));
		ALBEDO = vec3(.76, .90, 1.0) * light * alpha;
		ALPHA = alpha;
	} else {
		// Each column starts at a height of its own, or the drops would hang in level rows.
		vec2 cell = metres * vec2(11.0, 4.4);
		cell.y += fract(floor(cell.x) * floor(cell.x) * 0.618);
		vec2 tile = floor(cell);
		vec3 kind = dice(tile);
		float cycle = film_seconds() * (0.29 + 0.22 * kind.x) + 17.0 * kind.y;
		float phase = fract(cycle);
		float run = smoothstep(0.23, 0.84, phase);
		// The next drop in a cell gathers somewhere else, or not at all. None runs down the same path twice.
		vec3 drop = dice(tile + vec2(0.0, 31.0 * mod(floor(cycle), 1009.0)));
		float top = 0.42 + 0.52 * drop.y;
		vec2 d = fract(cell) - vec2(0.13 + 0.74 * drop.x, mix(top, 0.08, run));
		d.x += d.y * across * 0.055;
		d.y *= 2.5;
		float radius = 0.030 + 0.055 * kind.z;
		float r = length(d);
		float bead = 1.0 - smoothstep(radius * 0.6, radius + 0.012, r);
		float trail = (1.0 - smoothstep(0.0, radius * 0.67, abs(d.x))) * step(0.0, d.y) * (1.0 - smoothstep(0.0, run * (top - 0.08) * 2.45 + 0.01, d.y));
		float shine = max(smoothstep(-0.03, 0.04, d.y - d.x), trail);
		float cover = max(bead * 0.72, trail * 0.33) * smoothstep(0.0, 0.04, phase) * (1.0 - smoothstep(0.8, 1.0, phase)) * smoothstep(drop.z - 0.12, drop.z + 0.10, pressure);
		// The dark side hides 45% of what is behind and tints it cool; the shining side hides 25% and adds pale light.
		vec3 own = mix(vec3(0.15, 0.28, 0.40) * 0.45, vec3(0.93, 0.98, 1.0) * 0.8, shine) * light;
		if (detailed && detail > .01) {
			// Small drops hang until their weight breaks the meniscus.
			// A wet windward pane also gathers longer meandering streams.
			vec2 fine = metres * vec2(36.0, 27.0);
			fine.y += dice(vec2(floor(fine.x), 9.0)).x;
			tile = floor(fine) + vec2(5000.0, 0.0);
			kind = dice(tile);
			cycle = film_seconds() * (.23 + .39 * kind.x) + 17.0 * kind.y;
			float age = fract(cycle);
			drop = dice(tile + vec2(0.0, 31.0 * mod(floor(cycle), 1009.0)));
			top = .10 + .80 * drop.y;
			vec2 pin = fract(fine) - vec2(.10 + .80 * drop.x, top - min(.52, top - .08) * smoothstep(.58, .94, age));
			pin.x += pin.y * across * .085;
			pin.y *= 1.26;
			float age_weight = smoothstep(.01, .16, age) * (1.0 - smoothstep(.89, 1.0, age));
			float beadlet = (1.0 - smoothstep(.038, .092, length(pin))) * age_weight * smoothstep(drop.z, drop.z + .16, pressure);
			// One stream after another comes down each strip of glass, on a line and at a pace of its own.
			float strip = metres.x * 5.7;
			vec3 flow = dice(vec2(floor(strip), 13.0));
			float head = metres.y * 1.7 + film_seconds() * (.42 + .28 * flow.x) + 10.0 * flow.y;
			vec3 route = dice(vec2(floor(strip), 20.0 + floor(head)));
			head = fract(head);
			float line = abs(fract(strip) - .15 - .70 * route.x + .051 * sin(metres.y * 29.0 + 1.6 * sin(metres.x * 8.0) + TAU * route.y));
			float runnel = (1.0 - smoothstep(.006, .024, line)) * smoothstep(.0, .03, head)
					* (1.0 - smoothstep(.05, .64, head)) * smoothstep(.45, .97, pressure);
			if (beadlet > cover || runnel > cover) {
				shine = smoothstep(-.055, .055, pin.y - pin.x);
				own = mix(vec3(.07,.13,.17), vec3(.75,.86,.91), shine) * light;
				cover = max(cover, max(.65 * beadlet, .48 * runnel)) * (1.0 - smoothstep(.24,.68, fwidth(metres.y) * 27.0));
			}
		}
		cover *= detail;
		ALBEDO = own * cover;
		ALPHA = cover * mix(0.45, 0.25, shine);
	}
}
