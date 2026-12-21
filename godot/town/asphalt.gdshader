shader_type spatial;
render_mode cull_disabled;
uniform float rain = 0.0;
uniform float snow = 0.0;
varying vec2 meters;

float seed(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx + 31.32);
	return fract((v.x + v.y) * v.z);
}

void vertex() {
	meters = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

void fragment() {
	vec2 p = meters * 1.5;
	vec2 cell = floor(p);
	float spot = seed(cell);
	float fine = seed(floor(meters * 45.0)) - 0.5;
	float near = 1.0 - smoothstep(6.0,20.0,length(VERTEX));
	vec3 base = vec3(0.155,0.158,0.227) + fine * 0.05 * near;
	float ring = 0.0;
	if (rain > 0.0 && near > 0.0) {
		float age = fract(TIME * (1.7+spot) + 7.0 * spot);
		vec2 center = vec2(spot,seed(cell+vec2(2.2))) * .58 + .21;
		float arc = length(fract(p) - center) - age * 0.21;
		ring = (1.0-smoothstep(.001,.016,abs(arc))) * (1.0-age) * near;
	}
	ALBEDO = mix(base * (1.0 - rain * .34) + ring * rain * .23, vec3(.79,.83,.97), snow);
	ROUGHNESS = mix(.95,.24,rain);
	SPECULAR = .3 + .4*rain;
}
