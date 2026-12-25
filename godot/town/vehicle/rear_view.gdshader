// A mirror of the family car, with the small picture that rear_view.gd has taken for it. Each eye's look is thrown back
// by the glass, and where it ends, REACH metres on, it is found in that picture. So the picture lies far behind the
// glass for both eyes, and stays there when a head moves before the next one is taken.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

const float REACH = 12.0;                    // rear_view.gd has it, too

uniform sampler2D picture : filter_linear, repeat_disable;
uniform vec3 tilt = vec3(0.0, 0.0, 1.0);     // which way the glass is turned, in its own shell,
uniform float rounded = 0.0;                 // and how much more so for each metre from its middle
uniform mat4 shot;                           // from the glass into the picture
varying vec3 glass;
varying vec3 eye;

void vertex() {
	glass = VERTEX;
	eye = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(EYE_OFFSET, 1.0)).xyz;
}

void fragment() {
	vec3 back = reflect(normalize(glass - eye), normalize(tilt + rounded * glass));
	vec4 seen = shot * vec4(glass + back * REACH, 1.0);
	vec2 at = seen.xy / seen.w * vec2(0.5, -0.5) + 0.5;
	ALBEDO = texture(picture, at).rgb * vec3(0.90, 0.92, 0.92);
}
