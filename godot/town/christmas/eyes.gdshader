// Creator eyes are spheres with ink on the surface. Use the same gaze for
// both eyes in stereo. UV stores the convergence and height of each pupil.
shader_type spatial;
render_mode unshaded;
uniform vec3 complexion = vec3(1., .855, .129);
uniform vec2 glance;
uniform float blink;
uniform float lid = 1.15;
varying vec3 sphere;
varying float eye;

void vertex() {
	sphere = NORMAL;
	int part = int(round(COLOR.a * 10.0));
	eye = float(part == 7);
	if (part == 1) COLOR.rgb *= complexion;
}

void fragment() {
	vec3 ink = vec3(.097, .056, .061);
	vec3 paint = COLOR.rgb;
	if (eye > .5) {
		vec3 n = normalize(sphere);
		vec3 aim = normalize(vec3(glance.x - UV.x, glance.y + UV.y, 1.0));
		float edge = dot(normalize(NORMAL), VIEW);
		float pupil = smoothstep(.985, .993, dot(n, aim));
		float crease = mix(lid, -.96, blink);
		float cut = n.y - crease;
		paint = mix(vec3(.99, .985, .96), ink, pupil);
		paint = mix(paint, complexion, smoothstep(-.015, .015, cut));
		paint = mix(ink, paint, smoothstep(.019,.055,abs(cut)));
		paint = mix(ink, paint, smoothstep(.18,.275,edge));
	}
	ALBEDO = OUTPUT_IS_SRGB ? paint : mix(paint / 12.92, pow((paint + .055) / 1.055, vec3(2.4)), step(.04045,paint));
}
