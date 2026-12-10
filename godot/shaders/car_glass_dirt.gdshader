// Transparent washable automotive window glass for Marge's station wagon:
// Dusty/mud-splattered when unwashed, stripping cleanly with a soapy suds frontier into crystal-clear
// see-through tinted glass as the player power-washes the windshield, side doors, and tailgate glass.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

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
	vec2 panel = (n.z > n.x) ? car_point.xy : car_point.zy;
	vec3 marks = texture(grain, panel * vec2(0.9, -0.9)).rgb;
	vec3 fine = texture(grain, panel * vec2(2.4, 2.2) + vec2(0.21, 0.43)).rgb;

	float dust = smoothstep(0.05, 0.65, residual) * clamp(0.28 + marks.r * 0.42 + fine.g * 0.22, 0.0, 0.90);
	vec3 glass_rgb = mix(base_color.rgb, vec3(0.88, 0.97, 1.0), wet * 0.30 + gleam * 0.45);
	vec3 soil = mix(vec3(0.24, 0.19, 0.14), vec3(0.52, 0.43, 0.30), marks.r) * mix(1.0, 0.72, wet);

	float frontier = wet * smoothstep(0.03, 0.16, residual) * (1.0 - smoothstep(0.26, 0.56, residual));
	vec3 col = mix(glass_rgb, soil, dust);
	col = mix(col, vec3(0.96, 0.99, 1.0), frontier * 0.65);

	ALBEDO = col * tint;
	ALPHA = clamp(mix(base_color.a + wet * 0.05, 0.74, dust) + frontier * 0.24, 0.16, 0.88);
	ROUGHNESS = mix(0.15, 0.95, dust);
}
