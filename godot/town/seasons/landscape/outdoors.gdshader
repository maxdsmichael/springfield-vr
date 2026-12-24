// Opaque vertex paint. The spare alpha byte labels a planted surface,
// so a painted green gate never turns red with the trees.
shader_type spatial;
#include "res://shaders/film_clock.gdshaderinc"
#include "res://town/seasons/landscape/lamps.gdshaderinc"
#include "res://shaders/rain_cover.gdshaderinc"
#include "res://town/terrain/ground.gdshaderinc"
#include "res://town/weather/weathering.gdshaderinc"

uniform bool roof_only = false;
uniform int season = 0; // summer, spring, autumn, winter
uniform vec2 wind = vec2(0.0);
// For props that brought a plain material of their own (landscape.gd).
uniform bool linear_paint = false;
uniform float finish = 1.0;
uniform sampler2D slabs : filter_linear, repeat_disable;     // where the ground is paved
uniform vec2 streets[16];
uniform int street_count = 0;

#include "res://town/seasons/landscape/grain.gdshaderinc"
#ifdef STUFF
// The things in it know what they are made of (lib/pc_stuff.gd). What does not keeps the grain of masonry.
#include "res://shaders/pc_stuff.gdshaderinc"
uniform float turf = 0.0;       // which of them a lawn is
uniform float slab = 0.0;       // and a path

// Lawns and paths are one sheet over the whole town: where a spot lies in the world is where it lies in the pattern.
vec3 sown(vec3 paint, inout vec3 normal, vec2 at, vec2 dx, vec2 dy, float kind, mat3 to_eye) {
	vec4 a = texelFetch(looks, ivec2(0, int(kind)), 0);
	vec4 b = texelFetch(looks, ivec2(1, int(kind)), 0);
	vec4 d = texelFetch(looks, ivec2(3, int(kind)), 0);
	vec4 t = tile(floor(a.x), at, dx, dy, a.zw);
	normal = normalize(normal - to_eye * vec3(t.x, 0., t.y) * STEEP * b.x);
	float tone = t.z * b.y;
	vec3 hue = paint / max(max(paint.r, max(paint.g, paint.b)), .02);
	return paint * max(1. + tone, .05) * mix(vec3(1.), hue, clamp(-tone * d.z, 0., .8));
}
#endif

varying vec3 world;
varying vec3 facing;
varying float exposed;
varying float tall;    // metres above the lawn or street below, whatever the hill
varying flat vec2 crossing;

vec3 autumn(float swatch) {
	vec3 red = vec3(.79, .19, .14);
	vec3 orange = vec3(.94, .40, .12);
	vec3 yellow = vec3(.99, .75, .20);
	return mix(mix(red, orange, smoothstep(.10, .43, swatch)),
			yellow, smoothstep(.48, .87, swatch));
}

void vertex() {
#ifdef STUFF
	own = place(VERTEX, CUSTOM0);
#endif
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tall = world.y - ground_under(world.xz);
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	float up = facing.y;
	float tag = COLOR.a;
	exposed = smoothstep(.1, .63, up);
	crossing = vec2(10000.);
	if ((snow > 0. || wet > 0.) && !roof_only) {
		for (int i = 0; i < street_count; i++) {
			crossing = mix(crossing, streets[i], step(abs(world.xz - streets[i]), abs(world.xz - crossing)));
		}
	}
	if (!roof_only && tag < .84) {
		float swatch = fract(tag * 4.0);
		if (season == 1 && tag < .75) {
			vec3 fresh = mix(vec3(.52, .82, .21), vec3(.72, .91, .36), swatch);
			if (tag > .5) {
				fresh = mix(vec3(.99, .48, .68), vec3(1., .85, .90), swatch);
			}
			COLOR.rgb = mix(COLOR.rgb, fresh * (.84 + .17 * up), tag > .5 ? .89 : .76);
		} else if (season == 2 && tag < .75) {
			COLOR.rgb = autumn(swatch) * (.83 + .15 * up) + .09 * COLOR.rgb;
		} else if (season == 3 && tag < .81) {
			COLOR.rgb = mix(COLOR.rgb, vec3(.27, .43, .49) * (.86 + .17 * up), .69);
		}
		// Drop a linden or birch's leafy lobes, leaving the actual
		// forked wood. Each complete lobe shares the same tag.
		if (season == 3 && tag > .25 && tag < .50) {
			VERTEX = vec3(0.);
		} else if (dot(wind, wind) > .04 && tall > .25) {
			float phase = film_seconds() * 2.7 - world.y * .63 + world.x * .42 + world.z * .35;
			float bend = smoothstep(.25, 6.0, tall);
			vec2 sway = wind * (.020 + .009 * sin(phase) + .003 * sin(2.7 * phase));
			sway += vec2(-wind.y, wind.x) * (.004 * sin(phase * 1.57));
			VERTEX.xz += bend * sway;
			VERTEX.y -= bend * dot(sway, sway) * .36;
		}
	} else if (!roof_only && tag < .9) {
		if (season == 1) {
			COLOR.rgb = mix(COLOR.rgb, vec3(.56, .81, .25), .5);
		} else if (season == 2) {
			COLOR.rgb = mix(COLOR.rgb, vec3(.75, .67, .28), .55);
		} else if (season == 3) {
			COLOR.rgb = mix(COLOR.rgb, vec3(.62, .64, .56), .83);
		}
	}
	if (!OUTPUT_IS_SRGB && !linear_paint) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)), step(.04045, COLOR.rgb));
	}
}

// The roof map says what stands over a point. Under a porch, an awning or a whole building it is dry,
// and no snow settles. It knows a building by its walls, so a sill or a sign that reaches past them is
// tested at its own edges: snow lies along the outer hand's breadth and stops at the wall.
float open_sky(vec3 p, bool ledge) {
	if (!under_roof(p)) { return 1.0; }
	if (!ledge) { return 0.0; }
	return under_roof(p + vec3(.17, 0., 0.)) && under_roof(p - vec3(.17, 0., 0.))
			&& under_roof(p + vec3(0., 0., .17)) && under_roof(p - vec3(0., 0., .17)) ? 0.0 : 1.0;
}

// Does this wall go down into an open stairwell? The map of roofs holds the floor of one (rain_cover.gd).
bool in_pit(vec3 p, vec3 up) {
	float bottom = textureLod(heights, (p.xz + up.xz * .1 - field.xy) * field.z, 0.).r;
	return bottom > -50. && bottom < p.y;
}

void fragment() {
#ifdef STUFF
	vec3 paint = COLOR.rgb;
	vec3 smoothed = NORMAL;
	Feel feel = Feel(vec3(0.), finish, .32, 0., 0., vec3(0.), 0.);
	float tagged = COLOR.a;
	vec2 dx = dFdx(world.xz);
	vec2 dy = dFdy(world.xz);
	if (own.w < 1.0 && !roof_only && facing.y > .6 && tagged > .84 && (tagged < .925 || tagged > .97)) {
		vec3 normal = NORMAL;
		paint = sown(paint, normal, world.xz, dx, dy, tagged < .9 ? turf : slab, mat3(VIEW_MATRIX));
		NORMAL = normal;
		// No lawn is the same green all over.
		paint *= 1. + (tagged < .9 ? .26 : .07) * (texture(drifts, world.xz * vec2(.31, .27)).r - .5);
	} else if (own.w < 1.0) {
		paint = surface_grain(COLOR.rgb, world, facing, COLOR.a, roof_only, length(CAMERA_POSITION_WORLD - world));
	} else {
		vec3 normal = NORMAL;
		feel = stuff(paint, normal, VERTEX, VIEW, mat3(INV_VIEW_MATRIX));
		NORMAL = normal;
		paint += feel.shine;
	}
	float rough = feel.rough;
#else
	vec3 paint = surface_grain(COLOR.rgb, world, facing, COLOR.a, roof_only, length(CAMERA_POSITION_WORLD - world));
	float rough = finish;
#endif
	vec3 light = vec3(0.);
	float tag = COLOR.a;
	bool plant = !roof_only && tag < .84;
	bool lawn = !roof_only && tag > .84 && tag < .9;
	float sheen = 0.;
	if (season == 2 && lawn) {
		float dry = texture(drifts, world.xz * vec2(.037, .029)).r;
		paint *= mix(vec3(.78, .98, .88), vec3(1.18, .94, .81), dry);
	}
	if (lawn) {
		paint *= 1. + .20 * gust_crest(world.xz);
	}
	if (wet > 0. || snow > 0.) {
		vec3 up = normalize(facing);
		float over = tall + .34;       // above the common grade: walks and lawns are at zero
		float dist = distance(CAMERA_POSITION_WORLD, world);
		float px = max(length(fwidth(world)) * .7, .0005);
		bool ground = up.y > .9 && over < .09;
		// A wall under the eaves or the hood of a bay gets wet all the same. Under a porch it stays dry.
		// A deck with a roof of its own (.92) is dry to its very edge, where the squares of the roof map would show.
		float open = plant || lawn || (roof_only && tag > .9 && tag < .97) ? 1.
				: !roof_only && tag > .9 && tag < .925 ? 0.      // not .93, the mark of a roof and of a coping
				: open_sky(world + up * mix(.75, .14, step(.45, abs(up.y))) + vec3(0., .05, 0.), up.y > .5 && !ground);
		bool sheltered = open == 0.;
		if (sheltered && ground && !roof_only && tag > .97) {
			// Wind blows some of it in over the paving under a roof. Without that the dry patch is a ruled box.
			// Never on the floor of a shop, which has walls round it, and it never brings in a puddle.
			vec2 gust = vec2(texture(blobs, world.xz * .61).r, texture(blobs, world.zx * .67 + .3).r) - .5;
			open = open_sky(world + vec3(gust.x, .05, gust.y) * 2.6, false);
		}
		float drift = texture(drifts, world.xz * vec2(.057, .081)).r;
		float detail = texture(drifts, world.xz * vec2(.25, .48)).r;
		// Far hills get patches the size of a field. Small ones would only shimmer there.
		float grain = mix(drift * .78 + detail * .22, texture(blobs, world.xz * .0045).r, smoothstep(90., 170., dist));
		float slope = length(up.xz) / max(up.y, .1);
		float water = 0.;
		// How far this wall turns towards the weather side.
		float windward = smoothstep(.1, .6, dot(up.xz, WEATHER_SIDE));
		float wall = (plant ? 0. : 1.) * (1. - smoothstep(.2, .45, abs(up.y))) * open;
		float along = world.x + world.z;      // unbroken round a corner, and round the sides of a post
		// How far this spot is from the middle of its street. Kerbs turn a corner on a curve about a point
		// 6.2 m from both centre lines (terrain.gd), and so do the puddles and the trodden path.
		vec2 offset = abs(world.xz - crossing);
		float across = 6.2 - length(max(6.2 - offset, 0.));
		bool pit = wall > 0. && over < 0. && in_pit(world, up);     // the lawn above is not the foot of such a wall
		if (wet > 0. && open > 0.) {
			if (ground) {
				float damp = lawn ? wet : damp_at(world.xz, slope);
				vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world);
				// Turf drinks the rain. Only the hollows of a lawn stay under water, and what runs over from a
				// walk. At the edge both are equally wet, so a puddle never stops along a ruled line.
				float thirst = .06;
				if (lawn && pool > 0.) {
					float hollow = smoothstep(.02, .10, hollow_at(world.xz));
					float paved = finely(slabs, world.xz).r;
					thirst = mix(.30 - .24 * hollow, .06, smoothstep(0., .45, paved));
				}
				// The slope is the land's. Turf and walks are cut into triangles that lean a little, and by their
				// slope a puddle would end along the side of a triangle. A real ramp of paving still counts.
				float lean = slope_at(world.xz);
				lean += lawn ? 0. : max(slope - lean - .03, 0.);
				float depth = puddle_at(world.xz, lean, thirst);
				// The kerb is a step. Water on the walk stops short of it and never bridges to the road.
				// A corner drains down its two ramps, so nothing stands there at all.
				float corner = 1. - smoothstep(6.2, 8.2, max(offset.x, offset.y));
				depth -= max(.60 * corner, .30 - .30 * smoothstep(3.55, 4.15, across));
				depth -= step(tag, .97) * float(!lawn);      // iron lids and flower beds stand a little proud
				vec4 pond = water_on(world, to_eye, depth, px, dist);
				water = sheltered ? 0. : pond.a * step(.02, damp);
				float shore = smoothstep(-.034, -.028, depth);
				paint *= 1. - damp * (lawn ? .13 : .30) - .20 * damp * shore * (1. - water);
				float graze = pow(1. - clamp(to_eye.y, 0., 1.), 6.);
				if (!lawn) {
					light += sky_low * graze * damp * .22;
					// Bare earth (.96) drinks the shine as well.
					light += tag > .95 && tag < .97 ? vec3(0.) : lamps_in(world, to_eye, water, 1.) * damp * .8;
				}
				light = mix(light, pond.rgb, water);
				paint *= 1. - water * murk();
				sheen = lawn ? 0. : damp * .4;
			} else {
				// Roofs, car bonnets and benches: darker, with bright runs down the slope.
				float top = exposed * (plant ? .55 : 1.);
				paint *= 1. - wet * top * .20;
				sheen = plant ? 0. : top * wet * .7;
				if (roof_only && slope > .15 && slope < 6. && dist < 90.) {
					vec2 down = normalize(up.xz);
					float across = dot(world.xz, vec2(-down.y, down.x));
					float run = texture(blobs, vec2(across * .47, dot(world.xz, down) * .043 - film_seconds() * 72. / 3600.)).r;
					light += sky_low * .13 * rain * smoothstep(.60, .60 + .02 + px * .4, run) * (1. - smoothstep(40., 90., dist));
				}
			}
			if (wall > 0.) {
				// Splashes soak the foot of a wall. What the wind drives at it runs down from the top.
				// The roof map says where the top is.
				float edge = texture(blobs, vec2(along * .13, .31)).r;
				float foot = pit ? wet : 1. - smoothstep(0., .02 + px, over - (.10 + .46 * edge) * wet);
				float below = textureLod(heights, (world.xz - up.xz * .25 - field.xy) * field.z, 0.).r - world.y;
				float soaked = max(foot, runs_down(up, along, world.y, below, px)) * wall;
				paint *= 1. - .21 * soaked;      // only where water is: an even shade would end in a line beside a porch
				sheen = max(sheen, soaked * .35);
			}
		}
		if (snow > 0. && open > 0.) {
			float cover = smoothstep(0., .045 + px * .05, snow * 1.32 - .10 - grain * .84);
			// Caps end in one drawn edge, lower down as the snow gets deeper.
			float brim = up.y + (texture(blobs, world.xz * .43 + world.y * .19).r - .5) * (roof_only && tag > .9 && tag < .97 ? .1 : .45)
					- mix(.62, .22, snow);      // a steep roof keeps its snow in one sheet
			cover *= ground || slope < .05 ? exposed : smoothstep(0., .03 + px * .2, brim);
			float trodden = 0.;
			if (ground && !lawn && tag > .97) {
				// People keep one wavy path open along the middle of a walk. Beside a street that is
				// 1.2 m in from the kerb. Elsewhere only trails of footprints cross the paving.
				bool east = offset.y < offset.x;
				float straight = smoothstep(6.2, 9., max(offset.x, offset.y));     // round a corner nobody weaves
				float way = east ? world.x : world.z;
				bool walk = across > 3.4 && across < 6.2;
				float centre = 4.75 + straight * (.16 * sin(way * .41) + .07 * sin(way * 1.13));
				float lane = walk ? 1. - smoothstep(.30, .36 + px, abs(across - centre) + .16 * (grain - .5)) : 0.;
				// Two rows of prints, left and right in turn, at a walking pace.
				vec2 step_at = walk ? vec2(across - centre, way) : world.xz;
				float n = floor(step_at.y / .36);
				float side = mod(n, 2.) * 2. - 1.;
				float busy = step(.01, straight);
				if (!walk) {
					// A few wandering trails, not a carpet of them.
					step_at.x += .7 * sin(way * .23) + .3 * sin(way * .61 + 1.7);
					busy = step(hash_cell(vec2(floor(step_at.x / 1.4), 7.)), .22);
					step_at.x = mod(step_at.x, 1.4) - .7;
				}
				vec2 print = vec2(step_at.x - side * .12, mod(step_at.y, .36) - .18);
				float boot = 1. - smoothstep(.9, 1.05, length(print / vec2(.055, .13)));
				boot *= busy * (1. - smoothstep(.02, .06, px));
				trodden = max(lane * .72, boot * (walk ? .9 : .6)) * (1. - smoothstep(.90, 1., snow) * .8);
			}
			vec3 powder = mix(vec3(.62, .74, .90), vec3(.96, .98, 1.), smoothstep(.40, .43 + px * .1, grain));
			powder = mix(powder, vec3(.55, .60, .72), .55 * trodden);
			powder = mix(powder, vec3(.45, .47, .55), slush * (ground ? .55 : .12));
			cover *= 1. - .5 * trodden;
			if (wall > 0.) {
				// Snow banks up against the foot of a wall, deepest on the weather side.
				float edge = texture(blobs, vec2(along * .061, .57)).r;
				float bank = snow * (.05 + (.16 + .24 * windward) * edge) * smoothstep(.2, .5, snow);
				float banked = (1. - smoothstep(0., .015 + px, over - bank)) * step(-.6, over) * float(!pit);      // not down in the river or a pipe
				cover = max(cover, banked * wall);
				// A kerb or a stepping stone lies under it altogether. There it is lit like the snow on either side.
				float buried = banked * wall * (1. - smoothstep(.04, .07, over));
				powder = mix(powder, vec3(.80, .87, .97), banked * (1. - buried));
				NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0., 1., 0., 0.)).xyz, buried));
			}
			cover *= 1. - water * .9;
			// The iron lids (.94) in a street are warm from below: steam rises from them in the cold (life.gd).
			cover *= 1. - .9 * float(ground && min(offset.x, offset.y) < 3.1 && abs(tag - .94) < .005);
			paint = mix(paint, powder, cover);
#ifdef STUFF
			NORMAL = normalize(mix(NORMAL, smoothed, cover));
			feel.metal *= 1. - cover;
			feel.coat *= 1. - cover;
#endif
			light *= 1. - cover;
			sheen *= 1. - cover;
		}
	}
	ALBEDO = paint * cloud_light(world.xz);
	EMISSION = light;
	ROUGHNESS = max(rough - .62 * sheen, .1);
	if (lamplight > 0.0 && !roof_only && tall < -0.12 && exposed > 0.0) {
		EMISSION += exposed * street_light(world, CAMERA_POSITION_WORLD, ALBEDO);
	}
#ifdef STUFF
	SPECULAR = feel.specular + .3 * sheen;
	METALLIC = feel.metal * .5;
	CLEARCOAT = feel.coat;
	CLEARCOAT_ROUGHNESS = .12;
#else
	SPECULAR = .32 + .3 * sheen;
#endif
}
