// The car keeps its palette and lighting. One tiled 3D wash mask and one seamless
// detail texture add dirt in the same draw as the original paint.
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
	float residual = mix(texture(dirt, mask_pixel(p, y) * pixel_size).r,
		texture(dirt, mask_pixel(p, min(y + 1.0, cells.y - 1.0)) * pixel_size).r, fract(p.y));
	vec3 n = abs(normalize(car_normal));
	vec2 panel = car_point.zy;
	if (n.y > n.x && n.y > n.z) {
		panel = car_point.xz;
	} else if (n.z > n.x) {
		panel = car_point.xy;
	}
	vec3 marks = texture(grain, panel * vec2(0.77, -0.77)).rgb;
	float low = 1.0 - smoothstep(0.32, 1.30, car_point.y);
	float arch = 1.0 - smoothstep(0.30, 0.95, abs(abs(car_point.z) - 1.38));
	float mud = clamp(0.12 + marks.r * 0.36 + low * (0.18 + 0.25 * arch)
		+ marks.g * (0.24 + low * 0.20) + marks.b * n.x * 0.23, 0.0, 0.93);
	vec4 paint = texture(base_picture, UV) * base_color;
	if (paint.a < 0.5) {
		discard;
	}
	vec3 soil = mix(vec3(0.105, 0.067, 0.043), vec3(0.44, 0.32, 0.18), marks.r);
	ALBEDO = mix(paint.rgb, soil, residual * mud) * tint;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
