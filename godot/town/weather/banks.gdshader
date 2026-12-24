// Snow that stands up: ploughed banks (UV2.x = 0) and icicles (UV2.x = 1).
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/film_clock.gdshaderinc"
#include "res://town/terrain/ground.gdshaderinc"
#include "res://town/weather/weathering.gdshaderinc"

varying vec3 world;
varying float rise;
varying flat float ice;
varying vec3 turned;

void vertex() {
	ice = UV2.x;
	if (ice > 0.5) {
		// Eleven to a metre and a half of gutter, each anywhere in its stretch. A few are long and most are short.
		vec3 own = dice(3.0 * MODEL_MATRIX[3].xz + UV2.y);
		float tall = 0.09 + 0.38 * pow(own.x, 1.8);
		float thick = 0.014 + 0.052 * tall;
		// They grow once a good layer lies on the roof.
		VERTEX *= vec3(thick, tall * smoothstep(0.30, 0.78, snow), thick);
		VERTEX.x += (UV2.y + own.y) * 0.1364 - 0.75;
		rise = 1.0 + VERTEX.y;
		world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	} else {
		vec3 foot = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, 0.0, 1.0)).xyz;
		// Lumps come from the street, not from the copy, so neighbours meet without a step.
		float lump = two_ways(blobs, foot.xz * 0.083) * 0.7 + textureLod(blobs, foot.zx * 0.27, 0.0).r * 0.3;
		float deep = smoothstep(0.30, 0.95, snow);
		// A run of bank tapers off at a crossing or a drive. Ended short, it was a ball of snow.
		float nose = 1.0;
		if (INSTANCE_CUSTOM.x > 0.5) { nose = min(nose, smoothstep(0.0, 0.9, VERTEX.x + 0.5)); }
		if (INSTANCE_CUSTOM.y > 0.5) { nose = min(nose, smoothstep(0.0, 0.9, 0.5 - VERTEX.x)); }
		rise = VERTEX.y;
		// Long swells on top of the lumps: here a heap, there almost nothing. An even bank looks like a pipe.
		float heap = smoothstep(0.36, 0.66, two_ways(blobs, foot.xz * 0.052 + 0.4));
		float high = (0.05 + deep * (0.02 + 0.40 * heap + 0.20 * lump)) * nose * smoothstep(0.30, 0.45, snow) * (1.0 - 0.25 * slush);
		float wide = (0.55 + 0.35 * deep) * (0.60 + 0.55 * heap) * (0.4 + 0.6 * nose);
		VERTEX.y = VERTEX.y * high - 0.02;
		VERTEX.z *= wide;
		if (INSTANCE_CUSTOM.z < 0.0) {      // the heap on a corner is lumps the blade dropped, not one smooth dome
			float clod = textureLod(blobs, foot.xz * 0.61 + VERTEX.z * 0.35, 0.0).r;
			VERTEX.y *= 0.55 + 0.9 * clod;
			VERTEX.z *= 0.75 + 0.5 * clod;
		}
		VERTEX.x *= 1.0 + VERTEX.z * INSTANCE_CUSTOM.z;      // round a corner
		// Mirrored copies turn their faces inside out, so the light needs the true outward side.
		turned = normalize(mat3(MODEL_MATRIX) * vec3(0.0, NORMAL.y / max(high, 0.05), NORMAL.z / wide));
		world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
}

void fragment() {
	if (ice > 0.5) {
		vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world);
		float edge = 1.0 - abs(dot(normalize(NORMAL), VIEW));
		ALBEDO = mix(vec3(0.62, 0.80, 0.93), vec3(0.95, 0.99, 1.0), smoothstep(0.5, 0.62, edge));
		ROUGHNESS = 0.25;
		SPECULAR = 0.6;
	} else {
		float field = texture(blobs, world.xz * 0.31).r;
		vec3 powder = mix(vec3(0.66, 0.77, 0.92), vec3(0.96, 0.98, 1.0), smoothstep(0.50, 0.54, normalize(turned).y + (field - 0.5) * 0.4));
		// Road grit along the foot, more as it thaws.
		float grit = 1.0 - smoothstep(0.10, 0.16, rise + (field - 0.5) * 0.22 - 0.30 * slush);
		powder = mix(powder, vec3(0.44, 0.46, 0.56), grit * (0.45 + 0.4 * slush));
		NORMAL = normalize((VIEW_MATRIX * vec4(turned, 0.0)).xyz);
		ALBEDO = powder * cloud_light(world.xz);
		ROUGHNESS = 1.0;
		SPECULAR = 0.2;
	}
}
