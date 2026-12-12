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
#include "res://shaders/car_finish.gdshaderinc"
uniform float spritz = 0.0;
uniform float swept = 0.0;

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
	if (car_point.z < -0.48 && n.z > n.x) {
		spray = spritz;
		float pivot = car_point.x < -0.08 ? -0.116 : 0.496;
		vec2 arm = vec2(pivot - car_point.x, (car_point.y - (outside ? 0.852 : 0.864)) / (outside ? 0.659 : 0.603));
		float theta = atan(arm.y, arm.x);
		clear = step(0.055, theta) * step(theta, swept + 0.055) * step(0.12,length(arm)) * step(length(arm),0.47);
	}
	float dust = (1.0 - clear * 0.95) * smoothstep(0.05, 0.65, residual) * clamp(0.11 + marks.r * 0.38 + fine.g * 0.19, 0.0, 0.70);
	vec3 glass_rgb = mix(base_color.rgb, vec3(0.88, 0.97, 1.0), wet * 0.30 + shine * 0.45);
	vec3 soil = mix(vec3(0.24, 0.19, 0.14), vec3(0.52, 0.43, 0.30), marks.r) * mix(1.0, 0.72, wet);

	float frontier = wet * smoothstep(0.03, 0.16, residual) * (1.0 - smoothstep(0.26, 0.56, residual));
	vec3 col = mix(glass_rgb, soil, dust);
	// Beads slide down in uneven columns. The two wiper arcs interrupt the spray.
	float water = max(wet, max(sky.x, spray)) * (1.0 - clear * max(spray, 0.95 - sky.x));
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
	float white = clamp(frontier*.65 + drops*.92 + shine + frost + stripe*.34, 0.0, 1.0);
	col = mix(col, vec3(0.96, 0.99, 1.0), white);

	ALBEDO = col * tint;
	ALPHA = clamp(mix(base_color.a * 0.72 + wet * 0.05, 0.71, dust) + white * 0.72, 0.13, 0.9);
	ROUGHNESS = mix(0.15, 0.95, dust);
}
