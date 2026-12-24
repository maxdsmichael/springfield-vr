// Transparent washable automotive window glass for Marge's station wagon:
// Dusty/mud-splattered when unwashed, stripping cleanly with a soapy suds frontier into crystal-clear
// see-through tinted glass as the player power-washes the windshield, side doors, and tailgate glass.
// On a body drawn for the PC (the STUFF version, lib/pc_stuff.gd) the pane also mirrors the sky.
shader_type spatial;
#ifdef STUFF
render_mode cull_disabled;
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
// The standard profile keeps its original sweep and broad spray.
uniform vec4 washer_motion = vec4(-1.0, 0.0, 0.0, 0.0);
uniform float previous_clean = 0.0;

void vertex() {
	car_point = (rest_pose * vec4(VERTEX, 1.0)).xyz;
	car_normal = mat3(rest_pose) * NORMAL;
}

vec2 mask_pixel(vec3 p, float slice) {
	return vec2(mod(slice, columns) * cells.x + p.x, floor(slice / columns) * cells.z + p.z) + vec2(0.5);
}

// Time since this bit of the screen was last crossed. Both strokes take
// 1.2 seconds out and back. Rain returns first where the blade left first.
float rain_return(float angle, float age, float rain) {
	// Invert the same cosine that drives the two physical blades.
	float up = acos(clamp(1.0 - 2.0 * angle / 1.49, -1.0, 1.0)) * (0.6 / PI);
	float phase = age - 1.2 * step(1.2, age);
	float crossing = phase < up ? -up : up;
	if (phase >= 1.2 - up) {
		crossing = 1.2 - up;
	}
	return smoothstep(0.13, mix(1.85, 0.86, rain), phase - crossing);
}

// Each jet lands 25.2 cm left and 22.7 cm up from its own pivot. Keep the
// little streams in glass space so both eyes see them in the same place.
vec2 washer_hit(vec2 arm, float age, float grain_value) {
	vec2 offset = arm - vec2(0.252, 0.227);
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
	float water = max(wet, sky.x);
	if (car_point.z < -0.48 && n.z > n.x) {
		float pivot = car_point.x < -0.08 ? -0.116 : 0.496;
		vec2 arm = vec2(pivot - car_point.x, (car_point.y - 0.852) / 0.657);
		float theta = atan(arm.y, arm.x);
		float age = washer_motion.x;
		if (age < 0.0) {
			spray = spritz;
			clear = step(0.055, theta) * step(theta, swept + 0.055) * step(0.12,length(arm)) * step(length(arm),0.47);
			water = max(water, spray) * (1.0 - clear * max(spray, 0.95 - sky.x));
		} else {
			// Only the strip of rubber touches the pane. The hinge and
			// the short arm at its base leave the original dirt intact.
			float radius = length(arm);
			float angle = theta - 0.055;
			float path = step(0.0, angle) * smoothstep(0.124, 0.133, radius) * (1.0 - smoothstep(0.462, 0.47, radius));
			float passed = path * step(angle, swept);
			float lifted = mix(previous_clean, washer_motion.w, step(angle, swept));
			clear = path * step(angle, washer_motion.z) * lifted;
			if (spritz > 0.0 && passed < 1.0 && abs(arm.x - 0.252) < 0.23) {
				vec2 hit = washer_hit(arm, age, fine.r) * (1.0 - passed);
				spray = hit.x;
				crest = hit.y;
			}
			float rain = sky.x;
			if (rain > 0.0 && age < 4.4 && passed > 0.0) {
				rain *= mix(1.0, rain_return(angle, age, sky.x), passed);
			}
			// A later garden hose pass can wet the clean arcs again.
			float film = wet * mix(1.0, smoothstep(2.4, 3.8, age), passed);
			water = max(max(film, rain), spray);
			if (age < 2.4) {
				float gap = abs(angle - washer_motion.y) * radius;
				float pushed = max(spritz * smoothstep(0.07, 0.2, age), max(wet, sky.x));
				crest += path * (1.0 - smoothstep(0.006, 0.019, gap)) * pushed * 0.76;
			}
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
	float frost = sky.y * (1.0 - clear) * residual * smoothstep(.22,.63, marks.r + (1.0-car_point.y));
	float stripe = 1.0 - smoothstep(.014, .019, abs(fract(panel.x - panel.y * .63) - .53));
#ifdef STUFF
	stripe = 0.0;                // it mirrors the real sky here, and needs no painted sign for glass
	drops = 0.0;                 // and its drops are real ones, below
#endif
	float white = clamp(frontier*.65 + drops*.92 + shine + frost + stripe*.34 + crest, 0.0, 1.0);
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
