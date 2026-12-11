// The car keeps its palette and lighting. One higher-resolution 3D RG8 wash mask (R = remaining
// grime, G = fresh pressurized wet sheen & suds frontier) and one seamless detail texture render
// crisp PowerWash-style stripping, soapy foam edge feedback, and wet-paint gleam in a single pass.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D base_picture : source_color, hint_default_white, filter_nearest;
uniform vec4 base_color : source_color = vec4(1.0);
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

void vertex() {
	car_point = (rest_pose * vec4(VERTEX, 1.0)).xyz;
	car_normal = mat3(rest_pose) * NORMAL;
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
	float residual = state.r;
	float wet = state.g;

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
	float mud_density = clamp(0.18 + marks.r * 0.34 + fine.g * 0.16 + low * (0.20 + 0.28 * arch)
		+ marks.g * (0.22 + low * 0.18) + marks.b * n.x * 0.20, 0.0, 0.96);

	// No cut-out here: see-through and cut-out surfaces get car_glass_dirt (car_wash.gd), and the
	// opaque materials this replaces drew every pixel whatever its alpha. A discard would also stop
	// the GPU skipping hidden pixels early over the whole car.
	vec3 paint = texture(base_picture, UV).rgb * base_color.rgb;

	// Crisp PowerWash stripping threshold so partial brush edges read as sharp clean vs. caked mud:
	float caked = smoothstep(0.04, 0.62, residual) * mud_density;
	vec3 dry_soil = mix(vec3(0.14, 0.095, 0.062), vec3(0.46, 0.34, 0.20), clamp(marks.r * 0.75 + fine.r * 0.35, 0.0, 1.0));
	vec3 wet_soil = dry_soil * 0.64;
	vec3 soil = mix(dry_soil, wet_soil, wet * 0.75);

	// Clean paint gleams slightly brighter while freshly wet, plus a brief white cel flash on panel completion:
	vec3 clean_paint = mix(paint, min(paint * 1.10 + vec3(0.05, 0.06, 0.08), vec3(1.0)), wet * (1.0 - smoothstep(0.0, 0.25, residual)) * 0.65);
	vec3 surface_col = mix(clean_paint, soil, caked);

	// Frothy white cel suds bead right along the active pressurized wash frontier:
	float frontier = smoothstep(0.03, 0.16, residual) * (1.0 - smoothstep(0.26, 0.58, residual));
	float suds_speck = step(0.36, fine.b * 0.6 + marks.g * 0.5);
	float suds = wet * frontier * (0.45 + 0.55 * suds_speck);
	surface_col = mix(surface_col, vec3(0.95, 0.98, 1.0), clamp(suds * 0.72 + gleam * 0.55, 0.0, 0.85));

	ALBEDO = surface_col * tint;
	ROUGHNESS = mix(1.0, 0.35, wet * (1.0 - caked));
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
