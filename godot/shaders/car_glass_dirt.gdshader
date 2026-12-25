// Transparent washable automotive window glass for Marge's station wagon:
// Dusty/mud-splattered when unwashed, stripping cleanly with a soapy suds frontier into crystal-clear
// see-through tinted glass as the player power-washes the windshield, side doors, and tailgate glass.
// On a body drawn for the PC (the STUFF version, lib/pc_stuff.gd) the pane also mirrors the sky.
shader_type spatial;
#ifdef STUFF
render_mode cull_disabled;
// One small picture of the player for both eyes. xy points from the
// player towards the car in xz, z is the centre below eye level, w the span.
uniform sampler2D player_picture : source_color, filter_linear, repeat_disable;
uniform vec4 player_plane = vec4(0.0);
#else
render_mode cull_disabled, specular_disabled;
#endif

uniform vec4 base_color : source_color = vec4(0.72, 0.92, 0.94, 0.22);
uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt : repeat_disable, filter_linear;
uniform mat4 rest_pose;
uniform vec3 grid_origin;
uniform vec3 cells;
uniform float density;
uniform float columns;
uniform float gleam = 0.0;
varying vec3 car_point;
varying vec3 car_normal;
#include "res://shaders/car_finish.gdshaderinc"
uniform float spritz = 0.0;
uniform float swept = 0.0;
// Seconds since WASH, actual blade angle, wet sweep and how much dirt it lifted.
// The standard profile keeps its broad spray.
uniform vec4 washer_motion = vec4(-1.0, 0.0, 0.0, 0.0);
uniform float previous_clean = 0.0;
// What the cabin's own air has left on the inside of the glass, each 0 to 1 (lib/climate/cabin.gd).
// A pane's rim sits in cold steel: mist and frost start there and last there.
uniform vec4 inside_film = vec4(0.0);   // this part's pane: mist in the middle, mist at the rim, frost in the middle, frost at the rim
uniform vec2 inside_low = vec2(0.0);    // the windscreen's lower part, where the defrost slots blow: mist, frost
uniform vec4 inside_rear = vec4(0.0);   // the body's fixed glass behind the seats, as inside_film
// A pane's box in the car's frame, to find its rim: low corner, high corner. Along the car and up for
// glass in the sides, across and up for glass that faces back.
uniform vec4 own_pane = vec4(0.0);
uniform vec4 rear_pane = vec4(0.0);
uniform vec2 winter = vec2(0.0);  // powder, meltwater
// Hard ice and hoar frost on the outside, 0 to 1 (lib/climate/car_shell.gd): the lower screen, the rest of
// the screen, the body's glass behind the seats, and a door's own pane. A scraper clears a patch by writing
// down how much ice had formed by then (lib/car_snow.gd): `patches` holds that in G, for the glass that faces up.
uniform vec4 outside_ice = vec4(0.0);
uniform vec4 ice_formed = vec4(0.0);
// A brush clears a patch of snow the same way: `patches` holds in R how much snow had come down by then.
uniform vec4 snow_fell = vec4(0.0);       // m of snow come down in all: the lower screen, the rest of it, the back glass
uniform sampler2D patches : filter_nearest, repeat_disable;
uniform sampler2D blade_passes : filter_nearest, repeat_disable;
uniform vec4 patch_frame = vec4(0.0);     // the corner of that picture on the car, then one over its size
const float SLOTS_END = -0.80;            // m along the car: where the lower screen ends (lib/car_snow.gd, `ends`)
uniform vec4 blades;              // two pivots, rubber heel and tip
uniform vec2 arc;                 // parked angle, travel
uniform vec4 stroke_clock;        // period, count, pause since prior pass, prior period

void vertex() {
	car_point = (rest_pose * vec4(VERTEX, 1.0)).xyz;
	car_normal = mat3(rest_pose) * NORMAL;
}

vec2 mask_pixel(vec3 p, float slice) {
	return vec2(mod(slice, columns) * cells.x + p.x, floor(slice / columns) * cells.z + p.z) + vec2(0.5);
}

// Invert the motor's cosine to find when the rubber last crossed this
// point. Until it comes back, keep the trail from the preceding sweep.
float since_blade(float angle, float age) {
	float turn = acos(clamp(1.0 - 2.0 * angle / arc.y, -1.0, 1.0)) / TAU;
	float period = stroke_clock.x;
	float pass = min(floor(age / period), stroke_clock.y - 1.0);
	float phase = age - period * pass;
	if (phase < period * turn) {
		return phase + (pass == 0.0 ? stroke_clock.z + stroke_clock.w * turn : period * turn);
	}
	return phase - period * (phase >= period * (1.0 - turn) ? 1.0 - turn : turn);
}

// The nozzles in car_washer.gd stay put even when a pivot moves.
vec2 washer_hit(vec2 offset, float age, float grain_value) {
	float force = sqrt(spritz);
	float spread = (0.38 + 0.62 * force) * smoothstep(0.03, 0.21, age);
	float distance_to_hit = length(offset * vec2(5.6, 8.2)) + (grain_value - 0.5) * 0.28;
	float bloom = 1.0 - smoothstep(spread * 0.54, spread + 0.03, distance_to_hit);
	float rim = 1.0 - smoothstep(0.025, 0.10, abs(distance_to_hit - spread));
	float splash = smoothstep(0.03, 0.08, age) * (1.0 - smoothstep(0.24, 0.67, age));
	// Uneven downward trails extend from the lower edge of the splash.
	float lane = offset.x * 39.0 + step(0.0, car_point.x) * 7.4;
	float seed = fract(sin(floor(lane) * 31.7) * 148.31);
	float length_down = min(0.26, max(age - 0.07, 0.0) * (0.12 + seed * 0.69));
	float trail = 1.0 - smoothstep(0.025, 0.12, abs(fract(lane) - 0.5));
	trail *= smoothstep(0.0, 0.06, -offset.y) * (1.0 - smoothstep(length_down, length_down + 0.012, -offset.y));
	trail *= 1.0 - smoothstep(0.06 * spread, 0.17 * spread + 0.003, abs(offset.x));
	return force * vec2(bloom + trail * 0.45, splash * (rim * 0.78 + bloom * 0.33) + trail * 0.72);
}

void fragment() {
	vec3 p = clamp((car_point - grid_origin) * density, vec3(0.0), cells - 1.0);
	float y = floor(p.y);
	vec2 pixel_size = 1.0 / vec2(textureSize(dirt, 0));
	vec2 slice_a = texture(dirt, mask_pixel(p, y) * pixel_size).rg;
	vec2 slice_b = texture(dirt, mask_pixel(p, min(y + 1.0, cells.y - 1.0)) * pixel_size).rg;
	vec2 state = mix(slice_a, slice_b, fract(p.y));
	int zone = section_of(car_point);
	float residual = (finished & (1 << zone)) != 0 ? 0.0 : state.r;
	float wet = state.g * wetness;
	float shine = polish(car_point, zone, gleam);

	vec3 n = abs(normalize(car_normal));
	vec2 panel = (n.z > n.x) ? car_point.xy : car_point.zy;
	vec3 marks = texture(grain, panel * vec2(0.9, -0.9)).rgb;
	vec3 fine = texture(grain, panel * vec2(2.4, 2.2) + vec2(0.21, 0.43)).rgb;

	vec2 sky = weather * exposure(car_point);
	float clear = 0.0;
	float spray = 0.0;
	float crest = 0.0;
	float powder = 0.0;
	float water = max(wet, sky.x);
	bool screen = bodywork && car_point.z > -1.12 && car_point.z < -0.48 && n.z > n.x;
	if (screen) {
		// Measure up the tilted pane. The inboard edge of the driver sweep
		// leans past vertical, so a fixed split down the middle cuts it off.
		float up = dot(car_point.yz - vec2(0.846, -1.009), vec2(0.657, 0.754));
		float stop = arc.x + arc.y;
		float pivot = (car_point.x - blades.x) * sin(stop) <= -up * cos(stop) ? blades.x : blades.y;
		vec2 arm = vec2(pivot - car_point.x, up);
		float radius = length(arm);
		float angle = atan(arm.y, arm.x) - arc.x;
		float path = step(0.0, angle) * step(angle, arc.y);
		path *= smoothstep(blades.z, blades.z + 0.004, radius) * (1.0 - smoothstep(blades.w - 0.004, blades.w, radius));
		float passed = path * step(angle, swept);
		float age = washer_motion.x;
		float snow = winter.x;
		if (age < 0.0) {
			spray = spritz;
			clear = passed;
			snow *= 1.0 - passed;
			water = max(water, spray) * (1.0 - clear * max(spray, 0.95 - sky.x));
		} else {
			float lifted = mix(previous_clean, washer_motion.w, step(angle, swept));
			clear = path * step(angle, washer_motion.z) * lifted;
			if (spritz > 0.0 && passed < 1.0) {
				vec2 jet = vec2(car_point.x < -0.062 ? -0.368 : 0.244, 0.227);
				vec2 hit = washer_hit(vec2(car_point.x, up) - jet, age, fine.r) * (1.0 - passed);
				spray = hit.x;
				crest = hit.y;
			}
			water = max(water, winter.y);
			float load = max(water, spritz * smoothstep(0.07, 0.2, age));
			if (path > 0.0 && age < 5.5 && max(load, snow) > 0.0) {
				float last = since_blade(angle, age);
				float trail = path * (1.0 - smoothstep(0.08, mix(1.85, 0.86, sky.x), last));
				snow *= 1.0 - path * (1.0 - smoothstep(0.24, mix(3.0, 1.18, snow), last));
				// An uneven arc of moisture lingers behind the blade. The
				// original grain supplies the little gaps in the streaks.
				float smear = smoothstep(0.58, 0.99, sin(radius * 341.0 + fine.g * 1.3));
				crest += trail * load * (0.015 + 0.075 * smear * marks.r);
				water *= 1.0 - trail * (0.98 - 0.09 * smear);
				if (age < stroke_clock.x * stroke_clock.y) {
					float gap = abs(angle - washer_motion.y) * radius;
					crest += path * (1.0 - smoothstep(0.005, 0.015, gap)) * max(load, winter.x) * 0.58;
				}
			}
			water = max(water, spray);
		}
		if (snow > 0.0 && patch_frame.z > 0.0) {
			// Nothing where a brush or a glove has cleared it since the last snow fell on it.
			float fell = car_point.z < SLOTS_END ? snow_fell.x : snow_fell.y;
			float cut = texture(patches, (car_point.xz - patch_frame.xy) * patch_frame.zw).r;
			if (path > 0.0) {
				// Even after the wet streak has dried the dusting only returns with new snow.
				float row = car_point.z < SLOTS_END ? 0.25 : 0.75;
				cut = max(cut, textureLod(blade_passes, vec2(angle / arc.y, row), 0.0).r);
			}
			if (cut > 0.0) { snow *= smoothstep(0.0, 0.001, fell - cut); }
		}
		if (snow > 0.0) {
			float edge = 1.0 - smoothstep(0.0, 0.16, min(up, 0.80 - 0.208 * up - abs(car_point.x)));
			float specks = smoothstep(0.49, 0.74, fine.g * 0.65 + marks.r * 0.35);
			powder = snow * (0.035 + edge * 0.22 + specks * 0.23);
		}
	}
	float dust = (1.0 - clear * 0.95) * smoothstep(0.05, 0.65, residual) * clamp(0.055 + marks.r * 0.20 + fine.g * 0.07, 0.0, 0.70);
	vec3 glass_rgb = mix(base_color.rgb, vec3(0.88, 0.97, 1.0), wet * 0.30 + shine * 0.45);
	vec3 soil = mix(vec3(0.24, 0.19, 0.14), vec3(0.52, 0.43, 0.30), marks.r) * mix(1.0, 0.72, wet);

	float frontier = wet * smoothstep(0.03, 0.16, residual) * (1.0 - smoothstep(0.26, 0.56, residual));
	vec3 col = mix(glass_rgb, soil, dust);
	// Beads slide down in uneven columns. The two wiper arcs interrupt the spray.
	float drops = 0.0;
	if (water > 0.01) {
		vec2 cell = panel * vec2(35.0, 9.0);
		float phase = fract(sin(floor(cell.x) * 17.31) * 4375.1);
		cell.y += phase * 7.0 + TIME * (phase * phase + 0.13);
		vec2 bead = (fract(cell) - 0.5) * vec2(1.0, 2.4);
		drops = water * (1.0 - smoothstep(0.09, 0.2, length(bead))) * step(0.25, phase);
	}
	float frost = powder + sky.y * (1.0 - clear) * residual * smoothstep(.22,.63, marks.r + (1.0-car_point.y));
	// The wipers cannot reach the inside. All glass above the doors' sills is the cabin's.
	float veil = 0.0;
	if (car_point.y > 0.83) {
		vec4 film = inside_film;
		float gap;                 // metres to this pane's nearest edge
		if (screen) {
			// The sloping pillars and the roof. The lower part is the defrost slots' own, below.
			float side = 0.800 - 0.316 * (car_point.y - 0.846) - abs(car_point.x);
			gap = min(side, 1.276 - car_point.y);
		} else {
			vec4 box = own_pane;
			if (bodywork) {
				film = inside_rear;
				box = rear_pane;
			}
			vec2 at = n.z > n.x ? car_point.xy : car_point.zy;
			vec2 near = min(at - box.xy, box.zw - at);
			gap = min(near.x, near.y);
		}
		float rim = 1.0 - smoothstep(0.015, 0.10 + 0.06 * marks.r, gap);
		vec2 here = mix(film.xz, film.yw, rim);      // mist, frost
		if (screen) {
			// Warm air comes up from the slots, so the screen clears from the bottom.
			float rise = dot(car_point.yz - vec2(0.846, -1.009), vec2(0.657, 0.754));
			here = mix(inside_low, here, smoothstep(0.17, 0.33, rise + 0.05 * (fine.g - 0.5)));
		}
		if (here.x + here.y > 0.0) {
			// Mist is an even veil of drops too fine to see one by one.
			veil = here.x * (0.50 + 0.14 * fine.g);
			// Frost grows as crystals out of the grain of the glass: a few at first, until they meet.
			float seed = 0.55 * marks.r + 0.45 * fine.g;
			float grown = smoothstep(1.0 - 1.25 * here.y, 1.22 - 1.25 * here.y, seed);
			frost += here.y * 0.20 + grown * (0.40 + 0.38 * fine.b) * min(1.0, here.y * 4.0);
		}
		// Ice and hoar frost on the outside. No wiper moves them: only warm glass, or a scraper.
		float ice = outside_ice.w;
		float formed = 0.0;
		if (screen) {
			float low = 1.0 - smoothstep(0.17, 0.33, dot(car_point.yz - vec2(0.846, -1.009), vec2(0.657, 0.754)));
			ice = mix(outside_ice.y, outside_ice.x, low);
			formed = car_point.z < SLOTS_END ? ice_formed.x : ice_formed.y;
		} else if (bodywork) {
			ice = outside_ice.z;
			formed = ice_formed.z;
		}
		if (ice > 0.0) {
			if (formed > 0.0 && patch_frame.z > 0.0
					&& texture(patches, (car_point.xz - patch_frame.xy) * patch_frame.zw).g >= formed - 0.0005) {
				ice = 0.0;       // scraped here since the last of it formed
			}
			float crystal = 0.5 * marks.g + 0.5 * fine.r;
			float set = smoothstep(1.0 - 1.3 * ice, 1.25 - 1.3 * ice, crystal);
			frost += ice * 0.25 + set * (0.42 + 0.30 * fine.b) * min(1.0, ice * 4.0);
		}
	}
	float stripe = 1.0 - smoothstep(.014, .019, abs(fract(panel.x - panel.y * .63) - .53));
#ifdef STUFF
	stripe = 0.0;                // it mirrors the real sky here, and needs no painted sign for glass
	drops = 0.0;                 // and its drops are real ones, below
#endif
	float white = clamp(frontier*.65 + drops*.92 + shine + frost + stripe*.34 + crest + veil, 0.0, 1.0);
	col = mix(col, vec3(0.96, 0.99, 1.0), white);

	ALBEDO = col * tint;
	ALPHA = clamp(mix(base_color.a * 0.72 + wet * 0.05, 0.71, dust) + white * 0.72, 0.13, 0.9);
	ROUGHNESS = mix(0.15, 0.95, dust);
#ifdef STUFF
	vec3 normal = NORMAL;        // cull_disabled: it looks at you already, from either side of the pane
	float flat_look = 1.0 - clamp(dot(normal, VIEW), 0.0, 1.0);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, normal);
	// The ribs of a head lamp would cut a sharp horizon into teeth.
	bool lamp = bodywork && car_point.z < -2.15;
	float mirror = (0.045 + 0.85 * pow(flat_look, 4.0)) * (1.0 - dust) * (1.0 - white);      // weak from the front, strong along the car
	vec3 seen = around(ray, lamp ? 0.6 : 0.0, car_point);
	if (FRONT_FACING) {
		// From outside a clean dry pane is clear: a thin dark tint, and one sees the seats sharply. The glass of a lamp has
		// hardly any, so its bowl and its bulb show. What lies on the glass comes on top of that, each layer with its own
		// colour: road dust, the film of water, and then suds, frost and the flash of a finished pane.
		vec3 shade = vec3(0.020, 0.045, 0.055);
		float thick = lamp ? 0.05 : 0.20;
		if (lamp) {
			// An upright rib is a small lens: one of its sides gathers the light, and the other one is darker.
			float side = normalize(car_normal).x;
			mirror += 0.18 * smoothstep(0.10, 0.62, side) * (1.0 - dust);
			thick += 0.30 * smoothstep(0.10, 0.62, -side);
		}
		vec4 film = vec4(shade * thick, thick);                      // how much of each colour, and how much it hides
		film = film * (1.0 - 0.60 * dust) + vec4(mix(soil, vec3(0.60, 0.56, 0.49), 0.45), 1.0) * 0.60 * dust;
		film = film * (1.0 - 0.05 * wet) + vec4(0.88, 0.97, 1.0, 1.0) * 0.05 * wet;
		film = film * (1.0 - 0.72 * white) + vec4(0.96, 0.99, 1.0, 1.0) * 0.72 * white;
		ALPHA = clamp(film.a, 0.02, 0.9);
		ALBEDO = film.rgb / max(film.a, 0.001) * tint;
	} else {                     // from a seat: a little of the dark cabin lies in the pane, and one looks through it
		mirror = (0.025 + 0.35 * pow(flat_look, 5.0)) * (1.0 - dust) * (1.0 - white);
		seen = mix(vec3(0.045, 0.038, 0.042), vec3(0.17, 0.15, 0.15), smoothstep(-0.2, 0.9, ray.y)) * mix(0.10, 1.0, daylight);
	}
	if (FRONT_FACING && !lamp && player_plane.w > 0.0) {
		// Each eye follows its own ray off the curved glass. Keep the picture
		// centred on the tracked head between updates, even during a turn.
		vec3 towards = vec3(player_plane.x, 0.0, player_plane.y);
		vec3 across = vec3(towards.z, 0.0, -towards.x);
		vec3 offset = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
		float back = -dot(ray, towards);
		float gap = dot(offset, towards);
		if (back > 0.1 && gap > 0.0) {
			vec3 hit = offset + ray * (gap / back);
			vec2 uv = 0.5 + vec2(dot(hit, across), player_plane.z - hit.y) / player_plane.w;
			vec2 edge = abs(uv - 0.5);
			float fade = (1.0 - smoothstep(0.43, 0.5, max(edge.x, edge.y))) * (1.0 - smoothstep(1.7, 2.25, gap));
			if (fade > 0.0) {
				vec4 player = textureLod(player_picture, uv, 0.0);
				float image = player.a * fade;
				seen = mix(seen, player.rgb * mix(vec3(0.14, 0.17, 0.27), vec3(0.92), daylight), image);
				mirror += image * 0.30 * (1.0 - pow(flat_look, 5.0)) * (1.0 - dust) * (1.0 - white);
			}
		}
	}
	// The image lies over what is behind the pane: it counts by how much of it there is, not by the tint of the glass.
	float whole = ALPHA + mirror * (1.0 - ALPHA);
	EMISSION = seen * mirror / whole * tint;
	ALBEDO *= ALPHA * (1.0 - mirror) / whole;
	ALPHA = whole;
	if (water > 0.01 && !lamp) {
		// Every drop is a small lens: it turns the sky to its foot, and is dark above.
		vec2 pane = n.z > n.x ? vec2(car_point.x, car_point.y * (n.y > 0.4 ? 1.35 : 1.0)) : car_point.zy;
		vec3 lens = beads(pane * 74.0, 0.62 * water);
		vec3 more = beads(pane * 31.0 + 3.7, 0.36 * water);
		vec3 run = runs(pane, 0.62 * water);
		lens = more.z > lens.z ? more : lens;
		lens = run.z > lens.z ? run : lens;
		float foot = smoothstep(-0.35, 0.75, -lens.y + 0.25 * lens.x);
		vec3 sees = street(vec3(0.0, 0.62, 0.78), 0.2) * mix(0.16, 1.05, foot) + vec3(0.02) * foot;
		float cover = lens.z * mix(0.42, 0.72, foot);
		float both = ALPHA + cover * (1.0 - ALPHA);
		EMISSION = (EMISSION * ALPHA * (1.0 - cover) + sees * cover * tint) / both;
		ALBEDO *= ALPHA * (1.0 - cover) / both;
		ALPHA = both;
	}
	SPECULAR = FRONT_FACING ? 0.5 : 0.05;
	ROUGHNESS = mix(0.06, 0.95, dust);
	NORMAL = normal;
#endif
}
