// A trail is a thin ribbon in world space. Every point follows the same
// trajectory at successively earlier times. Buildings can hide the show.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://shaders/film_clock.gdshaderinc"

// Left alone, the show repeats every eight seconds. A show that runs once
// says here how many seconds have gone by. A film stops the town, so it hides it.
uniform float show_clock = -1.0;

varying float brightness;

void vertex() {
	// XY of UV is the edge and distance back from the head. UV2 holds
	// the firing delay and speed. A negative speed is the launch flare.
	// Alpha below one makes a slower spark with a longer tail.
	float clock = show_clock < 0.0 ? mod(film_seconds() + UV2.x, 8.0)
			: (town_film_time < 0.0 ? show_clock + UV2.x : -1.0);
	bool rocket = UV2.y < 0.0;
	float age = rocket ? clock : (clock - 1.35) * COLOR.a;
	float fade = rocket ? 1.35 : 1.9 + 0.42 * NORMAL.y;
	brightness = 0.0;
	if (age > 0.0 && age < fade && UV2.y != 0.0) {
		float tail = UV.y;
		float t = max(0.0, age - tail * (rocket ? 0.32 : 0.40 / (COLOR.a * COLOR.a)));
		vec3 p = VERTEX;
		vec3 v;
		if (rocket) {
			float h = 1.0 - t / 1.35;
			p.y -= h * (h + 1.0) * 0.5 * (p.y - 6.0);
			v = vec3(0.0, 1.0, 0.0);
		} else {
			// An expanding shell slows in the air while its sparks fall.
			float drag = exp(-1.75 * t);
			p += NORMAL * (UV2.y * (1.0 - drag));
			p.y -= 3.6 * t * t;
			v = NORMAL * (UV2.y * 1.75 * drag) - vec3(0.0, 7.2 * t, 0.0);
		}
		vec3 view = INV_VIEW_MATRIX[3].xyz - p;
		vec3 side = normalize(cross(v, view) + vec3(0.0001));
		float width = clamp(length(view) * 0.00142, 0.095, 0.35);
		VERTEX = p + side * UV.x * width * (1.0 - tail * 0.95);
		brightness = (1.0 - tail) * (1.0 - smoothstep(fade * 0.45, fade, age));
	} else {
		// Collapsed geometry spends no fill rate between volleys.
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	// July overexposes every colour here. Gold would come out lemon and mint would come out blue.
	float bright = show_clock < 0.0 ? 2.2 : 1.3;
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(COLOR.rgb) * bright : COLOR.rgb * 5.0;
	ALPHA = brightness;
}
