// A loose pillow (lib/pillow.gd). It hangs from where it is held, its far ends trailing, and a knock
// squashes it flat along one direction while the stuffing goes out round the sides.
instance uniform vec3 flop_from = vec3(0.0);   // the point that stays put, in its own frame
instance uniform vec3 flop = vec3(0.0);        // where a point 30 cm from there has gone
instance uniform vec4 squash = vec4(0.0);      // the way it is flattened, and by what share
instance uniform float squash_from = 0.0;      // how far along that way the face lies that stays where it is

const float SPAN = 0.09;   // 30 cm, squared

void soften(inout vec3 at, inout vec3 normal) {
	if (squash.w != 0.0) {
		float deep = dot(at, squash.xyz);
		float up = dot(normal, squash.xyz);
		float out_ = 1.0 + squash.w * 0.35;
		at = (at - squash.xyz * deep) * out_ + squash.xyz * mix(deep, squash_from, squash.w);
		normal = normalize((normal - squash.xyz * up) / out_ + squash.xyz * up / (1.0 - squash.w));
	}
	vec3 away = at - flop_from;
	vec3 bend = away * (2.0 / SPAN);
	normal = normalize(normal - bend * dot(flop, normal) / max(1.0 + dot(bend, flop), 0.4));
	at += flop * min(dot(away, away) / SPAN, 3.0);
}
