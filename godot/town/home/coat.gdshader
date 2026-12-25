// Rain and snow over whatever paint a thing has: the roofs, doors and yard things of number 742 and the
// car in its drive. They keep their own materials, which the house app shares, and this film lies on top.
// The marks are the ones that landscape/outdoors.gdshader draws on every other house and car in town, so
// whoever tunes one there has to tune it here. landscape.gd takes the film off when all is dry.
// Its other version, BEHIND, is the snow on a pane as one sees it through that pane (landscape.gd, behind).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
#include "res://shaders/film_clock.gdshaderinc"
#include "res://shaders/rain_cover.gdshaderinc"
#include "res://town/terrain/ground.gdshaderinc"
#include "res://town/weather/weathering.gdshaderinc"

uniform bool car = false;     // the marks stay on the panels when it drives off
uniform bool snow_only = false;   // the paint under it shows its own rain: a car as the PC draws it
// A family car's snow is its own weather's work, and a brush clears it (lib/climate/car_shell.gd). This film draws none.
uniform bool own_snow = false;
uniform mat4 closed_pose = mat4(1.0);  // panel coordinates in the car with the lids closed
uniform int glass_kind = -1;
uniform float belt = -10.0;   // nothing on a car lies open below this: wheel arches, sills, bumpers
uniform float heaped = 1.0;   // how high snow blows up against it. A wall stops a drift, a barbecue's leg does not
uniform vec4 cabin = vec4(0.0);    // and nothing in here: half its width, its front, its back, the roof lining
uniform vec2 bowl = vec2(0.0);     // nor under the bowl of a barbecue: how wide that is, and how high over the ground

varying vec3 world;
varying vec3 facing;
varying vec3 marks;           // where the patterns are looked up
varying float tall;

void vertex() {
	// The washer already draws frost and droplets on the glazing. Collapse
	// that entire surface in this pass, including both sloping windscreens.
	if (glass_kind >= 0 && int(CUSTOM0.w) == glass_kind) {
		VERTEX = vec3(0.0);
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	marks = car ? (closed_pose * vec4(VERTEX, 1.0)).xyz : world;
	tall = world.y - ground_under(world.xz) + 0.34;
}

float open_sky(vec3 p, bool ledge) {
	if (!under_roof(p)) { return 1.0; }
	if (!ledge) { return 0.0; }
	return under_roof(p + vec3(0.17, 0.0, 0.0)) && under_roof(p - vec3(0.17, 0.0, 0.0))
			&& under_roof(p + vec3(0.0, 0.0, 0.17)) && under_roof(p - vec3(0.0, 0.0, 0.17)) ? 0.0 : 1.0;
}

void fragment() {
	vec3 up = normalize(facing);
	float dist = distance(CAMERA_POSITION_WORLD, world);
	float px = max(length(fwidth(world)) * 0.7, 0.0005);
	float slope = length(up.xz) / max(up.y, 0.1);
	float open = open_sky(world + up * mix(0.75, 0.14, step(0.45, abs(up.y))) + vec3(0.0, 0.05, 0.0), up.y > 0.2);
	if (car && (marks.y < belt || abs(marks.x) < cabin.x && marks.z > cabin.y && marks.z < cabin.z && marks.y < cabin.w)) {
		open = 0.0;
	}
	if (tall < bowl.y && distance(world.xz, MODEL_MATRIX[3].xz) < bowl.x) {
		open = 0.0;
	}
	float exposed = smoothstep(0.1, 0.63, up.y);
	float windward = smoothstep(0.1, 0.6, dot(up.xz, WEATHER_SIDE));
	float wall = car ? 0.0 : (1.0 - smoothstep(0.2, 0.45, abs(up.y))) * open;
	float along = world.x + world.z;
	float dark = 0.0;
	vec3 light = vec3(0.0);
	if (wet > 0.0 && open > 0.0 && !snow_only) {
		dark = wet * exposed * 0.20;
		if (slope > 0.15 && slope < 6.0 && dist < 90.0) {
			vec2 down = normalize(up.xz);
			float across = dot(marks.xz, vec2(-down.y, down.x));
			float run = texture(blobs, vec2(across * 0.47, dot(marks.xz, down) * 0.043 - film_seconds() * 72.0 / 3600.0)).r;
			light = sky_low * 0.13 * rain * smoothstep(0.60, 0.62 + px * 0.4, run) * (1.0 - smoothstep(40.0, 90.0, dist));
		}
		if (wall > 0.0) {
			float edge = texture(blobs, vec2(along * 0.13, 0.31)).r;
			float foot = 1.0 - smoothstep(0.0, 0.02 + px, tall - (0.10 + 0.46 * edge) * wet);
			float below = textureLod(heights, (world.xz - up.xz * 0.25 - field.xy) * field.z, 0.0).r - world.y;
			float soaked = max(foot, runs_down(up, along, world.y, below, px)) * wall;
			dark += 0.21 * soaked;      // only where water is: an even shade would end in a line beside a porch
		}
	}
	float cover = 0.0;
	vec3 powder = vec3(1.0);
	if (snow > 0.0 && open > 0.0 && !own_snow) {
		float drift = texture(drifts, marks.xz * vec2(0.057, 0.081)).r;
		float detail = texture(drifts, marks.xz * vec2(0.25, 0.48)).r;
		float grain = drift * 0.78 + detail * 0.22;
		cover = smoothstep(0.0, 0.045 + px * 0.05, snow * 1.32 - 0.10 - grain * 0.84);
		float brim = up.y + (texture(blobs, marks.xz * 0.43 + marks.y * 0.19).r - 0.5) * 0.45 - mix(0.62, 0.22, snow);
		cover *= slope < 0.05 ? exposed : smoothstep(0.0, 0.03 + px * 0.2, brim);
		powder = mix(vec3(0.62, 0.74, 0.90), vec3(0.96, 0.98, 1.0), smoothstep(0.40, 0.43 + px * 0.1, grain));
		powder = mix(powder, vec3(0.45, 0.47, 0.55), slush * 0.12);
		if (wall > 0.0) {
			float edge = texture(blobs, vec2(along * 0.061, 0.57)).r;
			float bank = heaped * snow * (0.05 + (0.16 + 0.24 * windward) * edge) * smoothstep(0.2, 0.5, snow);
			float banked = 1.0 - smoothstep(0.0, 0.015 + px, tall - bank);
			cover = max(cover, banked * wall);
			powder = mix(powder, vec3(0.80, 0.87, 0.97), banked);
		}
	}
	// One film for three things. The snow hides the wet, and both only cover what they have to.
	light *= 1.0 - cover;
	float lit = max(light.r, max(light.g, light.b));
	float film = max(1.0 - (1.0 - dark) * (1.0 - cover), min(lit, 1.0));
	ALBEDO = powder * cover / max(film, 0.001) * cloud_light(world.xz);
	EMISSION = light / max(film, 0.001);
	ALPHA = film;
	ROUGHNESS = 1.0;
	SPECULAR = 0.32 * cover;
#ifdef BEHIND
	NORMAL = normalize(mat3(VIEW_MATRIX) * up);   // the sky lights its other side, and some of that comes through
	ALBEDO *= 0.80;
	ALPHA *= 0.86;
#endif
}
