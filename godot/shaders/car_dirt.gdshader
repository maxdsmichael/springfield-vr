// The car keeps its palette and lighting. One higher-resolution 3D RG8 wash mask (R = remaining
// grime, G = fresh pressurized wet sheen & suds frontier) and one seamless detail texture render
// crisp PowerWash-style stripping, soapy foam edge feedback, and wet-paint gleam in a single pass.
//
// The bodies drawn for the PC (tools/blender/pc_props) wear the STUFF version (lib/pc_stuff.gd): lacquer over the colour,
// chrome that mirrors, rubber and steel. There the road dust is a thin even film that lies low and takes the shine away.
shader_type spatial;
#ifdef STUFF
#include "res://shaders/pc_stuff.gdshaderinc"
uniform vec4 colour : source_color = vec4(1.0);
#else
render_mode cull_disabled, specular_disabled;
#endif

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

void vertex() {
	car_point = (rest_pose * vec4(VERTEX, 1.0)).xyz;
	car_normal = mat3(rest_pose) * NORMAL;
#ifdef STUFF
	own = place(VERTEX, CUSTOM0);
#endif
}

vec2 mask_pixel(vec3 p, float slice) {
	return vec2(mod(slice, columns) * cells.x + p.x, floor(slice / columns) * cells.z + p.z) + vec2(0.5);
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
	vec2 sky = weather * exposure(car_point);
	float wet = max(sky.x, state.g * wetness);

	vec3 n = abs(normalize(car_normal));
	vec2 panel = car_point.zy;
	if (n.y > n.x && n.y > n.z) {
		panel = car_point.xz;
	} else if (n.z > n.x) {
		panel = car_point.xy;
	}
	vec3 marks = texture(grain, panel * vec2(0.85, -0.85)).rgb;
	vec3 fine = texture(grain, panel * vec2(2.35, 2.15) + vec2(0.37, 0.19)).rgb;
	float low = 1.0 - smoothstep(0.28, 1.28, car_point.y);
	float arch = 1.0 - smoothstep(0.26, 0.96, abs(abs(car_point.z) - 1.38));
	// A broad wash of road dust below the belt line and a few darker spatters
	// at the wheels. The upper paint stays a single readable cartoon colour.
	float mud_density = 0.09 + low * (0.09 + 0.16 * arch)
		+ marks.r * 0.05 + low * low * (marks.g * 0.18 + fine.g * 0.06);
	vec3 paint = COLOR.rgb;
#ifdef STUFF
	paint *= colour.rgb;
	mud_density = 0.09 + low * low * (0.16 + 0.20 * arch) + low * low * low * (fine.g * 0.16 + marks.r * 0.10);
	vec3 normal = NORMAL;
	vec3 grained = paint;
	Feel feel = stuff(grained, normal, VERTEX, VIEW, mat3(INV_VIEW_MATRIX));
	float metal = min(feel.metal * 1.8, 1.0);
	vec3 plain = paint;
	if (metal < 0.01) {
		paint = grained;
	}
#endif

	// Crisp PowerWash stripping threshold so partial brush edges read as sharp clean vs. caked mud:
	float caked = smoothstep(0.04, 0.62, residual) * mud_density * (outside ? 0.48 : 0.66);
	vec3 dry_soil = mix(vec3(0.14, 0.095, 0.062), vec3(0.46, 0.34, 0.20), clamp(marks.r * 0.46 + 0.2, 0.0, 1.0));
	vec3 wet_soil = dry_soil * 0.64;
	vec3 soil = mix(dry_soil, wet_soil, wet * 0.75);

	// Clean paint gleams slightly brighter while freshly wet, plus a brief white cel flash on panel completion:
	vec3 clean_paint = mix(paint, min(paint * 1.10 + vec3(0.05, 0.06, 0.08), vec3(1.0)), wet * (1.0 - smoothstep(0.0, 0.25, residual)) * 0.65);
	vec3 surface_col = mix(clean_paint, soil, caked);

	// Frothy white cel suds bead right along the active pressurized wash frontier:
	float frontier = smoothstep(0.03, 0.16, residual) * (1.0 - smoothstep(0.26, 0.58, residual));
	float suds_speck = step(0.36, fine.b * 0.6 + marks.g * 0.5);
	float suds = wet * frontier * (0.45 + 0.55 * suds_speck);
	float snow = sky.y * smoothstep(0.3, 0.74, car_normal.y + 0.38 * (marks.r - 0.5)) * residual;
	surface_col = mix(surface_col, vec3(0.83, 0.91, 1.0), snow);
	surface_col = mix(surface_col, vec3(0.95, 0.98, 1.0), clamp(suds * 0.72 + polish(car_point, zone, gleam), 0.0, 0.91));

#ifdef STUFF
	// What lies on the paint does not shine: soil, snow and suds.
	float bare = clamp(1.0 - 1.9 * caked, 0.0, 1.0) * (1.0 - snow) * (1.0 - clamp(suds, 0.0, 1.0));
	// Rain wets the paint: it is darker and shines more. Drops stand on what lies flat, and run down the sides.
	float film = sky.x * (1.0 - snow) * (1.0 - metal) * step(0.01, feel.coat);
	float drop = 0.0;
	if (film > 0.01) {
		vec3 lie = normalize(car_normal);
		float top = smoothstep(0.45, 0.8, lie.y);
		vec3 lean = vec3(0.0);
		if (top > 0.01) {
			vec3 one = beads(car_point.xz * 58.0, 0.70 * film * top);
			vec3 two = beads(car_point.xz * 25.0 + 7.3, 0.26 * film * top * top);
			lean = (two.z > one.z ? two : one) * vec3(1.0, 1.0, top);
			lean = vec3(lean.x, 0.0, lean.y) * lean.z;
			drop = length(lean) > 0.0 ? max(one.z, two.z) * top : 0.0;
		} else if (abs(lie.y) < 0.6) {
			bool sideways = abs(lie.x) > abs(lie.z);
			vec3 one = runs(vec2(sideways ? car_point.z : car_point.x, car_point.y), 0.7 * film);
			lean = vec3(sideways ? 0.0 : one.x, -one.y, sideways ? one.x : 0.0) * one.z;
			drop = one.z;
		}
		if (drop > 0.0) {
			mat3 to_eye = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * transpose(mat3(rest_pose));
			normal = normalize(normal + to_eye * lean * 0.75);
			bare = max(bare, drop * (1.0 - snow));
		}
		surface_col *= 1.0 - 0.20 * film - 0.12 * drop;
	}
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, normal);
	float along = pow(1.0 - clamp(dot(normal, VIEW), 0.0, 1.0), 5.0);
	// Lacquer sees the street softly: a sharp line of roofs in it reads as a fold in the metal. Chrome sees it as it is.
	vec3 seen = around(ray, mix(0.55, feel.rough * 0.5, metal), car_point);
	float lacquer = feel.coat * (1.0 - metal);
	vec3 mirrored = seen * lacquer * (0.05 + 0.62 * along) * (1.0 + 1.3 * film) + mix(vec3(dot(seen, vec3(0.3, 0.55, 0.15))), seen, 0.55) * plain * metal * (0.80 + 0.35 * along);
	// Paint gives up what the lacquer over it mirrors. Metal has no colour of its own but a dull rest.
	surface_col = mix(surface_col, surface_col * mix(1.0 - 0.35 * along * lacquer, 0.22, metal), bare);
	NORMAL = normal;
	ALBEDO = surface_col * tint;
	mirrored += street(ray, 0.05) * drop * 0.15;      // a drop is round, so it sees the whole sky, small and sharp
	EMISSION = mirrored * bare * tint;
	ROUGHNESS = mix(0.92, mix(feel.rough, 0.12, wet * 0.6), bare);
	SPECULAR = feel.specular * bare;
	METALLIC = feel.metal * 0.4 * bare;
	CLEARCOAT = feel.coat * bare;
	CLEARCOAT_ROUGHNESS = 0.10;
#else
	ALBEDO = surface_col * tint;
	ROUGHNESS = mix(1.0, 0.35, wet * (1.0 - caked));
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
#endif
}
