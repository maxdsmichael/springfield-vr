// What the open air sheds on a surface, by the way it faces: blue from overhead, the colour of the
// horizon from the side, and light off the lawns and the road from below. Nobody sees this sky. The
// engine blurs it into the town's ambient light and into what a car or a wet roof mirrors.
shader_type sky;

uniform vec3 above;
uniform vec3 beside;
uniform vec3 below;
uniform vec3 glow;       // added on the side the sun or the moon stands
uniform vec2 glow_side = vec2(0.0, 1.0);

void sky() {
	vec3 d = EYEDIR;
	vec3 air = mix(beside, d.y > 0.0 ? above : below, smoothstep(0.05, 0.80, abs(d.y)));
	float toward = max(0.0, dot(d.xz, glow_side));
	COLOR = air + glow * toward * toward;
}
