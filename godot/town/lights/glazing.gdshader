// A single thin sheet. The reflected sky brightens towards grazing angles,
// leaving the room and its moving occupants visible from either side.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform float daylight = 1.0;
uniform vec3 sky_low = vec3(0.30, 0.58, 0.90);    // the sky of the hour, as the puddles have it
uniform vec3 sky_high = vec3(0.05, 0.24, 0.62);
uniform bool camera_pass = false;
instance uniform float supply = 1.0;    // the lamps behind coloured glass have power (windows.gd)
// What the air in each building has left on the inside of its windows: one texel a building, a row for
// each block (lib/climate/town_air.gd). Each 0 to 1: mist in the middle of a pane, mist at its rim, frost
// in the middle, frost at the rim. Nothing sets these but the heat and the damp indoors and the weather.
// A window pane says which texel is its building's in the red and green of its corners (windows.gd).
uniform sampler2D films : filter_nearest, repeat_disable, hint_default_transparent;
uniform vec2 films_size = vec2(1.0);
varying vec4 pane;      // a window pane: where in it, and its half size, in metres. Zero on other glass
varying vec2 metres;    // along the wall and up it, so that no two windows grow the same crystals

void vertex() {
	pane = CUSTOM0;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	metres = vec2(world.x + world.z, world.y);
}

float speck(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Soft blotches, one to each unit.
float blotch(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(speck(i), speck(i + vec2(1.0, 0.0)), f.x), mix(speck(i + vec2(0.0, 1.0)), speck(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float c = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float grazing = pow(1.0 - c, 5.0);
	vec3 bounce = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float sky = smoothstep(-0.21, 0.32, bounce.y);
	// Under the horizon the glass sees the street. Its shade is the sky's, darker.
	vec3 reflection = mix(sky_low * 0.36, mix(sky_low * 1.15, sky_high, smoothstep(0.25, 0.95, bounce.y)), sky);
	float stained = smoothstep(0.18, 0.30, COLOR.a);
	vec3 pigment = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = mix(reflection, pigment * mix(0.53 * mix(0.25, 1.0, supply), 1.0, daylight), stained * (1.0 - grazing));
	ALPHA = mix(mix(0.055 + sky * 0.039, COLOR.a, stained), mix(0.31, 0.58, stained), grazing);
	if (pane.z > 0.0) {
		vec4 film = texture(films, (floor(COLOR.rg * 255.0 + .5) + .5) / films_size);
		if (film != vec4(0.0)) {
			// As on the windows of the house (shaders/rain_glass.gdshader): the rim is a hand's width,
			// wider at the sill where the cold air lies, and frost grows as crystals until they meet.
			vec2 d = pane.zw - abs(pane.xy);
			float edge = min(d.x, d.y * (pane.y > 0.0 ? .67 : 1.0));
			float cloud = blotch(metres * 3.3);
			float grain = blotch(metres * 21.0);
			float rim = 1.0 - smoothstep(.02, .09 + .16 * cloud, edge);
			vec2 here = mix(film.xz, film.yw, rim);   // mist, frost
			float fog = here.x * (.72 + .16 * cloud);
			float grown = smoothstep(1.0 - 1.25 * here.y, 1.22 - 1.25 * here.y, .6 * cloud + .4 * grain);
			float ridge = 1.0 - smoothstep(.012, .08, abs(grain - .5));
			float ice = here.y * .12 + grown * (.62 + .22 * ridge) * min(1.0, here.y * 4.0);
			// The film is on the room side: behind the sky that the glass reflects, in front of the room.
			// It scatters more light than it stops, so a lit room still glows through it.
			float veil = .85 * clamp(fog + ice * (1.0 - fog), 0.0, .92);
			vec3 frost = vec3(.80, .91, 1.0) * max(daylight, .4);
			float both = ALPHA + veil * (1.0 - ALPHA);
			ALBEDO = (ALBEDO * ALPHA + frost * veil * (1.0 - ALPHA)) / max(both, .001);
			ALPHA = both;
		}
	}
	// The film camera flies through a classroom pane. Ease its reflection
	// out before the near plane slices it across the whole picture. Use
	// distance to the plane so the corners and centre clear together.
	if (camera_pass) {
		ALPHA *= smoothstep(0.09, 1.65, abs(dot(VERTEX, NORMAL)));
	}
}
