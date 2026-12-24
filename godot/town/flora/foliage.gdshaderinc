// Leaves, bark, petals and yard timber. Flat paint in three steps, a drawn edge round every lobe,
// and a breeze that never quite stops. See growth.gd for what each corner carries.
#include "res://shaders/film_clock.gdshaderinc"

uniform bool merged = false;    // the plain copies: many plants in one mesh, seen far off and in shadows
uniform float detail = 48.0;    // where a plant changes to its plain copy, in metres
uniform int season = 0;         // summer, spring, autumn, winter
uniform float snow = 0.0;
uniform float rain = 0.0;
uniform vec2 wind = vec2(0.0);

varying vec3 up;                // the normal in the world
varying vec3 world;
varying flat float part;
varying flat float swatch;
varying flat float mine;        // this plant's own number
varying float near;
varying flat float shed;        // the share of its snow that somebody shook off
varying float skyward;          // how far above itself a leaf asks for the sun
varying vec2 weave;             // UV2, except that a lobe's lightness may shift
#ifdef BURNT
uniform vec4 own;               // what the copies of a plant that is whole carry in INSTANCE_CUSTOM
varying vec4 burnt;             // see burn_at
varying vec3 there;             // the place in the plant's own frame, before the wind takes it
#else
#define own INSTANCE_CUSTOM
#endif

const vec3 GOLD = vec3(1.0, .796, .286);
const vec3 ORANGE = vec3(.929, .447, .20);
const vec3 RED = vec3(.847, .275, .176);
const vec3 RUSSET = vec3(.725, .396, .180);

vec3 autumn(float s) {
	return s < .22 ? RUSSET : s < .47 ? RED : s < .74 ? ORANGE : GOLD;
}

// HOOK for hands and passing bodies: how far a leaf at this world point is pushed aside, in metres.
// Nothing pushes yet. The caller adds the answer to every leaf, stem and twig, but never to a fence.
vec3 foliage_touched(vec3 at) {
	return vec3(0.0);
}

// The six colours of flora.gd's dyed(). Late flowers are the colours of the leaves around them.
vec3 dye(float s) {
	int k = int(min(s * 6.0, 5.9));
	vec3 fresh[6] = { vec3(.86, .17, .27), vec3(.97, .54, .68), vec3(1.0, .94, .82), vec3(1.0, .79, .22), vec3(.61, .44, .84), vec3(.97, .47, .29) };
	vec3 late[6] = { vec3(.62, .17, .22), vec3(.80, .38, .22), vec3(.95, .82, .54), vec3(.93, .64, .16), vec3(.50, .29, .53), vec3(.74, .41, .16) };
	return season == 2 ? late[k] : fresh[k];
}

void vertex() {
	vec3 root = merged ? vec3(CUSTOM0.x, 0.0, CUSTOM0.y) : MODEL_MATRIX[3].xyz;
	bool early = merged ? CUSTOM0.w >= 1.0 : own.z > .1 && own.z < .5;    // Stock.EARLY
	float reach = early ? detail * .5 : detail;
	mine = merged ? fract(CUSTOM0.w) : own.x;
	swatch = merged ? CUSTOM0.z : own.y;
	part = COLOR.a;
	float high = merged ? UV2.y : UV2.y * length(MODEL_MATRIX[1].xyz);
	float away = distance(MAIN_CAM_INV_VIEW_MATRIX[3].xz, root.xz);
	// Z selects a detail range for flowers and grass. Only W changes when snow slides off.
	shed = merged ? 0.0 : own.w;
	near = 1.0 - smoothstep(reach * .54, reach, away);
	weave = UV2;
	skyward = mix(.3, 4.5, smoothstep(1.0, 2.6, high));
#ifdef BURNT
	bool gone = false;          // the only one there is of it, far and near
	there = (burn_to * inverse(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	// Fire has hold of a crown from outside. A leaf in the middle goes with the ones that hid it.
	vec3 middle = burn_from + burn_cell * burn_grid * .5;
	vec3 out_way = (there - middle) / (burn_cell * burn_grid * .5);
	vec3 rim = middle + (there - middle) / max(max(abs(out_way.x), max(abs(out_way.y), abs(out_way.z))), .05);
	burnt = vec4(0.0);
	for (int i = 0; i < 5; i++) {
		burnt = max(burnt, burn_at(mix(there, rim, float(i) * .25), vec3(0.0)));
	}
#else
	// Above 1.5 this one has caught fire, and is drawn by itself (burnt_foliage.gdshader).
	bool gone = merged ? (away < reach && !IN_SHADOW_PASS) : away >= reach || own.w > 1.5;
#endif
	bool wood = part > .7 && part < .9;
	if (wood && UV.x < -.5 && UV.x > -1.5 && COLOR.b < .6) {
		// Every household stained its fence in a different year. White pickets are repainted.
		float stain = fract(mine * 7.7);
		COLOR.rgb *= stain < .35 ? vec3(1.0) : stain < .6 ? vec3(.86, 1.08, 1.55)
				: stain < .82 ? vec3(.80, .66, .72) : vec3(.62, .68, .80);
	}
	if (wood && UV.x < -.5) {
		gone = false;           // fences and sheds have only the one copy
#ifdef BURNT
	} else if (wood && UV2.x < .01 && season != 3 && burnt.b < .4) {
#else
	} else if (wood && UV2.x < .01 && season != 3) {
#endif
		gone = true;            // twigs would only poke out between the leaves
	}
	// Bare in winter. Blooms are over by autumn, and a raked pile belongs to autumn alone.
	gone = gone || part < .1 && season == 3 || part > .5 && part < .7 && (season > (part > .63 ? 2 : 1) || merged && snow > .1) || part > .9 && season != 2;
	if (gone) {
		VERTEX = root;
	} else {
		if (part < .1) {
			float s = clamp(swatch + (UV.x - .5) * .16, 0.0, 1.0);
			if (season == 1) {
				COLOR.rgb = part > .03 ? mix(vec3(.96, .54, .70), vec3(.98, .80, .87), swatch)
						: mix(COLOR.rgb, vec3(.56, .79, .25), .55);
			} else if (season == 2) {
				// Some lobes turn a little ahead of the rest. A whole lobe in another colour looks pasted on.
				COLOR.rgb = mix(autumn(swatch), autumn(s), .38);
			}
		} else if (part > .9) {
			COLOR.rgb = autumn(fract(UV2.x * 1.7 + UV.x));
		} else if (part > .3 && part < .5) {
			COLOR.rgb = season == 2 ? mix(COLOR.rgb, vec3(.72, .66, .30), .5)
					: season == 3 ? mix(COLOR.rgb, vec3(.66, .64, .50), .7) : COLOR.rgb;
		} else if (part > .63 && part < .7) {
			COLOR.rgb *= dye(swatch);
		}
		if (part < .3) {
			// No two neighbours quite the same green.
			float hue = fract(mine * 7.13) - .5;
			COLOR.rgb *= part < .1 && (season == 2 || season == 1 && part > .03) ? vec3(1.0) : vec3(1.0 + .30 * hue, 1.0 + .10 * hue, 1.0 - .26 * hue);
		}
		// A long slow swell crosses the town, each plant answers it in its own time and each lobe
		// trembles on top of that. Wind adds to all three.
		float t = film_seconds();
		float force = length(wind);
		vec2 way = force > .1 ? wind / force : vec2(.86, .51);
		float swell = .5 + .5 * sin(t * .55 - dot(root.xz, way) * .055 + mine);
		float beat = t * (1.15 + .5 * mine) + mine * 6.28;
		float bend = high * high / (high + 5.0);
		vec2 sway = way * bend * (.012 * sin(beat) + .010 * swell);
		sway += way * bend * min(force, 14.0) * (.0085 + .004 * sin(beat * 2.1) + .006 * swell);
		sway += vec2(-way.y, way.x) * bend * (.007 + .0012 * force) * sin(beat * .73 + 1.7);
		if (part < .7) {
			float when = UV.x * 6.28 + mine * 9.0;
			float shiver = UV.y * (.016 + .0045 * min(force, 14.0));
			sway += shiver * vec2(sin(t * (2.1 + UV.x) + when), cos(t * (1.7 + UV.x) + when * 1.3));
			VERTEX.y += shiver * .7 * sin(t * (2.6 + UV.x) + when * .7);
			// Wet leaves hang, and hang more the looser they are. Snow weighs them down too.
			VERTEX.y -= min(UV.y, 2.0) * (part < .3 ? .05 : .0) * (rain + snow);
		}
		VERTEX.xz += sway;
		VERTEX += UV.x > -.5 ? foliage_touched(VERTEX) : vec3(0.0);
		VERTEX.y -= dot(sway, sway) * .12;
		if (part > .5 && part < .7 && !merged) {
			// Snow can melt into the spring. The blooms wait for it down in the leaves, or it would lie on flower
			// heads that hang in the air.
			VERTEX = mix(VERTEX, root, smoothstep(.02, .20, snow));
		}
		if (!merged && own.z > .5) {
			// Flowers and grass grow up out of the lawn as you come near, instead of popping in.
			VERTEX = mix(root, VERTEX, 1.0 - .999 * smoothstep(27.0, 35.0, away));
		}
	}
	up = NORMAL;
	world = VERTEX;
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)), step(.04045, COLOR.rgb));
	}
}

// A hard step that is still smooth on the screen.
float cut(float at, float value) {
	float soft = max(fwidth(value), .004);
	return smoothstep(at - soft, at + soft, value);
}

void fragment() {
	vec3 n = normalize(up);
	vec3 paint = COLOR.rgb;
	float edge = 1.0 - cut(.23, abs(dot(NORMAL, VIEW)));
	if (part < .3 || part > .9) {
		// Three flat tones: the shaded belly, the leaf, and the tops that catch the sky.
		float tone = weave.x + .32 * n.y + .10 * n.x;
		vec3 shade = paint * vec3(.50, .58, .66);
		vec3 bright = min(paint * vec3(1.32, 1.24, 1.05) + vec3(.012, .012, .0), vec3(1.0));
		paint = mix(shade, paint, cut(.22, tone));
		paint = mix(paint, bright, cut(.80, tone));
		paint = mix(paint, shade * .72, edge * near * .85);
	} else if (part > .7 && UV.x > -.5) {
		paint *= mix(.80, 1.0, cut(.05, dot(n, normalize(vec3(.6, .35, .5)))));
		if (COLOR.b > .5) {
			// Birch: short dark dashes, each row turned from the one below.
			float row = floor(UV.y * 7.0);
			float turn = fract(UV.x + fract(sin(row * 12.99 + mine * 3.0) * 437.5));
			float dash = step(turn, .16 + .15 * fract(row * .618)) * step(fract(UV.y * 7.0), .30);
			paint = mix(paint, vec3(.055, .05, .06), dash * .9);
		}
	} else if (part > .3 && part < .7) {
		paint *= part < .5 ? mix(.62, 1.1, weave.x) : mix(.78, 1.08, cut(.1, n.y));
	}
	// Snow sits on whatever faces up, with a scalloped blue rim below it.
	float laid = snow * (1.0 - shed);
	if (part > .3 && part < .5 && abs(UV.x - .5) < .001) {
		// A blade stands up through it. White to the tip, a reed would leave its head hanging in the air.
		laid *= 1.0 - smoothstep(.15, .5, weave.y);
	}
	if (laid > 0.0) {
		float ripple = .16 * sin(world.x * 5.1 + world.z * 3.3) * sin(world.z * 4.7 - world.y * 3.0);
		// On a steep trunk it would lay a lone leaf of snow. A bough faces up and keeps its cap.
		float lie = n.y + (part > .7 && part < .9 ? ripple * max(n.y, 0.0) : ripple);
		// The last of it draws back from the tops too. Without that every level petal stays white to the end.
		float line = 1.02 - .74 * laid + .3 * (1.0 - smoothstep(0.0, .2, laid));
		paint = mix(paint, vec3(.45, .62, .84), cut(line - .12, lie));
		paint = mix(paint, vec3(.86, .93, 1.0), cut(line + .06, lie));
	}
#ifdef BURNT
	vec3 glow = vec3(0.0);
	bool bark = part > .7 && part < .9;
	if (!burn_away(vec4(burnt.rg, bark ? 0.0 : burnt.b, burnt.a), there * .25, vec3(1.0), paint, glow)) {
		discard;
	}
	EMISSION = glow;
#endif
	ALBEDO = paint * (1.0 - .30 * rain);
	if (part < .3) {
		// Ask for the sun above the crown, toward the side it crosses. A tree then takes the shade of a
		// house, but not the ragged corners of its own plain copy. Its dark side is drawn, not cast.
		LIGHT_VERTEX = VERTEX + mat3(VIEW_MATRIX) * vec3(0.0, .87, .49) * skyward;
	}
	ROUGHNESS = 1.0;
}

// Two steps of sunlight. A crown keeps its own drawn shading, so the sun only separates its two sides.
void light() {
	float lit = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		lit = part > .3 && part < .7 ? .8 : mix(.46, .94, smoothstep(-.04, .04, lit));
	} else {
		lit = clamp(lit * .5 + .5, 0.0, 1.0);
	}
	// Shade under a tree is a darker green, never black.
	DIFFUSE_LIGHT += lit * (LIGHT_IS_DIRECTIONAL ? mix(.24, 1.0, ATTENUATION) : ATTENUATION) * LIGHT_COLOR / PI;
}
