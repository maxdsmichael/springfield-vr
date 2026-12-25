// Tiny beads and the occasional long runnel, on the plane of the real glass.
// Wind pressure drives both these marks and the recorded taps on that pane.
// Laid on with premultiplied alpha: a bead dims a little of what is behind it on its dark side and adds
// light of its own where it shines. So it reads as water on any glass, whatever is behind it: a lit
// window glowing warm at night (a bead drawn in its own flat colour there was darker than the glow, a
// speck of dirt), the dark yard seen from inside, or a bright daytime sky.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha;
#include "res://shaders/film_clock.gdshaderinc"
uniform vec2 wind;
uniform float gust;
uniform float light = 1.0;
uniform bool wet = false;   // rain is falling: beads on the outside
// What the room behind each window has left on the inside of its glass, each 0 to 1: mist in the middle,
// mist at the rim, frost in the middle, frost at the rim (lib/climate/house_air.gd). One texel a window.
// A sheet says which window it is on in the red of its corners (lib/precipitation.gd).
uniform sampler2D films : filter_nearest, repeat_disable, hint_default_transparent;
varying flat vec4 film;
uniform bool detailed = false;
uniform sampler2D crystals : filter_linear_mipmap, repeat_enable;
varying vec2 metres;
varying vec2 half_size;
varying float pressure;
varying float across;
varying float detail;

void vertex() {
	film = texture(films, vec2((floor(COLOR.r * 255.0 + .5) + .5) / float(textureSize(films, 0).x), .5));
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
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
	if (wet) {
		vec2 cell = metres * vec2(11.0, 4.4);
		vec2 tile = floor(cell);
		float h = fract(52.982 * fract(dot(tile, vec2(0.06711, 0.00584))));
		float phase = fract(film_seconds() * (0.29 + 0.22 * h) + 17.0 * h);
		float run = smoothstep(0.23, 0.84, phase);
		vec2 d = fract(cell) - vec2(0.19 + 0.62 * fract(h * 29.3), 0.78 - 0.59 * run);
		d.x += d.y * across * 0.055;
		d.y *= 2.5;
		float radius = 0.030 + 0.055 * fract(11.7 * h);
		float r = length(d);
		float bead = 1.0 - smoothstep(radius * 0.6, radius + 0.012, r);
		float trail = (1.0 - smoothstep(0.0, radius * 0.67, abs(d.x))) * step(0.0, d.y) * (1.0 - smoothstep(0.0, run * 1.45 + 0.01, d.y));
		float shine = max(smoothstep(-0.03, 0.04, d.y - d.x), trail);
		float cover = max(bead * 0.72, trail * 0.33) * smoothstep(0.0, 0.04, phase) * (1.0 - smoothstep(0.8, 1.0, phase)) * smoothstep(h - 0.12, h + 0.10, pressure);
		// The dark side hides 45% of what is behind and tints it cool; the shining side hides 25% and adds pale light.
		vec3 own = mix(vec3(0.15, 0.28, 0.40) * 0.45, vec3(0.93, 0.98, 1.0) * 0.8, shine) * light;
		if (detailed && detail > .01) {
			// Small drops hang until their weight breaks the meniscus.
			// A wet windward pane also gathers longer meandering streams.
			vec2 fine = metres * vec2(36.0, 27.0);
			float id = fract(31.87 * fract(dot(floor(fine), vec2(.1259, .0763))));
			float age = fract(film_seconds() * (.23 + .39 * id) + id * 17.0);
			vec2 pin = fract(fine) - vec2(.19 + .62 * fract(id * 41.2), .74 - .52 * smoothstep(.58, .94, age));
			pin.x += pin.y * across * .085;
			pin.y *= 1.26;
			float age_weight = smoothstep(.01, .16, age) * (1.0 - smoothstep(.89, 1.0, age));
			float beadlet = (1.0 - smoothstep(.038, .092, length(pin))) * age_weight * smoothstep(id, id + .16, pressure);
			float route = metres.x + .009 * sin(metres.y * 29.0 + 1.6 * sin(metres.x * 8.0));
			float line = abs(fract(route * 5.7 + .35) - .5);
			float head = fract(metres.y * 1.7 + film_seconds() * .56 + fract(floor(route * 5.7 + .35) * .291));
			float runnel = (1.0 - smoothstep(.006, .024, line)) * smoothstep(.0, .03, head)
					* (1.0 - smoothstep(.05, .64, head)) * smoothstep(.45, .97, pressure);
			if (beadlet > cover || runnel > cover) {
				shine = smoothstep(-.055, .055, pin.y - pin.x);
				own = mix(vec3(.07,.13,.17), vec3(.75,.86,.91), shine) * light;
				cover = max(cover, max(.65 * beadlet, .48 * runnel)) * (1.0 - smoothstep(.24,.68, fwidth(fine.y)));
			}
		}
		cover *= detail;
		ALBEDO = own * cover;
		ALPHA = cover * mix(0.45, 0.25, shine);
	}
	if (film != vec4(0.0)) {
		// Distance in metres keeps the film the same size on a narrow pane and a picture window. Cold
		// air lies against the foot of the glass, so the rim reaches further up from the sill.
		vec2 d = (1.0 - abs(UV * 2.0 - 1.0)) * half_size;
		float edge = min(d.x, d.y * (UV.y > .5 ? .67 : 1.0));
		float cloud = texture(crystals, metres * .88).r;
		float grain = texture(crystals, metres * vec2(6.3, 4.9)).r;
		float rim = 1.0 - smoothstep(.02, .09 + .16 * cloud, edge);
		vec2 here = mix(film.xz, film.yw, rim);   // mist, frost
		// Mist is an even veil. Frost grows as crystals out of the grain of the glass until they meet.
		// The film values are already how much of the view each hides.
		float fog = here.x * (.72 + .16 * cloud);
		float grown = smoothstep(1.0 - 1.25 * here.y, 1.22 - 1.25 * here.y, .6 * cloud + .4 * grain);
		float ridge = 1.0 - smoothstep(.012, .08, abs(grain - .5));
		float ice = here.y * .12 + grown * (.62 + .22 * ridge) * min(1.0, here.y * 4.0);
		// Unlike the beads, a frosted window shows from across the street.
		float veil = clamp(fog + ice * (1.0 - fog), 0.0, .92);
		// Frost and mist scatter light more than they stop it. So they take less from what is behind
		// than they add of their own, and at night they are never black against a lit room.
		float lit = max(light, .4);
		// Over the beads: they are on the far side of the glass.
		ALBEDO = ALBEDO * (1.0 - veil) + vec3(.80, .91, 1.0) * lit * veil;
		ALPHA += .85 * veil * (1.0 - ALPHA);
	}
}
