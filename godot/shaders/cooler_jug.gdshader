// The jug is one closed mesh. Follow each eye's ray through the plastic
// to the water surface and the rising air pocket, all in jug space.
shader_type spatial;
instance uniform vec4 plane = vec4(0.0, 1.0, 0.0, 0.135);
instance uniform vec4 pocket = vec4(0.0);
instance uniform float wave = -1.0;
varying vec3 local;
varying vec3 eye;

void vertex() {
	local = VERTEX;
	eye = transpose(mat3(MODELVIEW_MATRIX)) * -MODELVIEW_MATRIX[3].xyz;
}

void fragment() {
	vec3 ray = normalize(local - eye);
	float depth = plane.w - dot(plane.xyz, local);
	float wet = smoothstep(0.0, 0.002, depth);
	float surface = 0.0;
	float stop = 10.0;
	float slope = dot(plane.xyz, ray);
	if (abs(slope) > 0.001) {
		float t = depth / slope;
		vec3 hit = local + ray * t;
		float r = length(hit.xz);
		float span = mix(0.051, 0.141, smoothstep(-0.19, -0.13, hit.y));
		span -= 0.020 * smoothstep(0.177, 0.200, hit.y);
		if (t > 0.0 && r < span && hit.y >= -0.186 && hit.y <= 0.200) {
			stop = t;
			surface = 1.0;
			if (wave >= 0.0) {
				float ring = abs(r - wave * 0.44);
				surface += (1.0 - smoothstep(0.002, 0.009, ring)) * (1.0 - wave / 0.35);
			}
		}
	}
	vec3 water = mix(vec3(0.045, 0.28, 0.57), vec3(0.08, 0.51, 0.80), dot(plane.xyz, local) + 0.42);
	vec3 body = mix(vec3(0.52, 0.81, 0.90), water, wet);
	body = mix(body, vec3(0.20, 0.69, 0.91), min(1.0, surface));
	body += vec3(0.48) * max(0.0, surface - 1.0);
	body += vec3(0.24) * (1.0 - smoothstep(0.001, 0.004, abs(depth)));

	// Squash and stretch at constant volume. Clip the air to the water
	// when it breaks the surface, including when seen from above.
	if (pocket.w > 0.0005) {
		float squash = 0.76 + 0.10 * sin(64.0 * pocket.y);
		vec3 axes = vec3(sqrt(squash), 1.0 / squash, sqrt(squash));
		vec3 off = (local - pocket.xyz) * axes;
		vec3 dir = ray * axes;
		float a = dot(dir, dir);
		float b = dot(off, dir);
		float disc = b * b - a * (dot(off, off) - pocket.w * pocket.w);
		if (disc > 0.0) {
			float t = (-b - sqrt(disc)) / a;
			float y = local.y + t * ray.y;
			if (t > 0.0 && y <= plane.w && y > -0.19 && (t < stop || ray.y < 0.0)) {
				vec3 normal = normalize((off + dir * t) * axes);
				float edge = abs(dot(normal, ray));
				float glint = smoothstep(0.88, 0.97, dot(normal, normalize(-ray + vec3(0.38, 0.84, 0.18))));
				vec3 inside = mix(vec3(0.93, 1.0, 1.0), water * 1.22, smoothstep(0.28, 0.86, edge));
				body = mix(vec3(0.015, 0.14, 0.34), inside, smoothstep(0.12, 0.35, edge));
				body = mix(body, vec3(1.0), glint);
			}
		}
	}
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	ALBEDO = mix(body, vec3(0.80, 0.96, 1.0), 0.68 * pow(rim, 4.0));
	ROUGHNESS = 0.26;
}
