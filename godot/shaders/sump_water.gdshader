// A thin film over the laundry concrete. Keep the grate visible beneath the
// water. The outline and highlights follow the same wet cells a hand touches.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D grid_tex : filter_linear, repeat_disable;
uniform float sheet_span = 9.6;
uniform vec4 quad_uv_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 drain_uv = vec2(-10.0);
uniform vec2 sump_xz;
uniform vec4 tint : source_color = vec4(1.0);
varying vec2 sheet_uv;
varying vec2 slab;
#include "res://shaders/contact_ripple.gdshaderinc"

void vertex() {
	sheet_uv = quad_uv_rect.xy + (VERTEX.xz + 0.5) * quad_uv_rect.zw;
	slab = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 px = 1.0 / vec2(textureSize(grid_tex, 0));
	vec4 here = texture(grid_tex, sheet_uv);
	vec4 l = texture(grid_tex, sheet_uv - vec2(px.x, 0.0));
	vec4 r = texture(grid_tex, sheet_uv + vec2(px.x, 0.0));
	vec4 t = texture(grid_tex, sheet_uv - vec2(0.0, px.y));
	vec4 b = texture(grid_tex, sheet_uv + vec2(0.0, px.y));
	vec4 cell = here * 0.52 + (l + r + t + b) * 0.12;
	float edge = (cell.a - 0.025) / max(fwidth(cell.a), 0.003);
	if (edge < -0.5) {
		discard;
	}
	vec3 liquid = clamp(cell.rgb / max(cell.a, 0.004), vec3(0.0), vec3(1.0));
	float mud = smoothstep(0.12, 0.5, liquid.r - liquid.b);
	vec2 delta = vec2(r.a - l.a, b.a - t.a);
	vec2 eye = (mat3(INV_VIEW_MATRIX) * VIEW).xz;
	vec2 point = slab - sump_xz;
	bool draining = drain_uv.x > -1.0;
	vec2 rel = draining ? (sheet_uv - drain_uv) * sheet_span : point;
	float rad = length(rel);
	float angle = atan(rel.y, rel.x + 0.00001);
	float chop = sin(slab.x * 23.0 + slab.y * 7.0 + TIME * 1.4) + sin(slab.y * 18.0 - TIME * 1.1);

	// Ripples travel out from a blocked inlet and draw in along a spiral
	// when it clears. Only part of each crest catches the light.
	float phase = rad * 39.0 + 0.46 * chop;
	phase += draining ? TIME * 7.2 + angle * 3.0 : -TIME * 5.6;
	float wave = smoothstep(0.958, 0.996, sin(phase));
	float broken = smoothstep(-0.3, 0.84, cos(angle * 3.0 + rad * 17.0 + chop * 0.4));
	float crest = wave * broken * smoothstep(0.04, 0.17, rad) * (1.0 - smoothstep(0.22, 0.72, rad));
	float reflection = dot(point + eye * 0.42 + delta * 0.12, vec2(1.0, 0.55)) + chop * 0.018;
	float stripe = 1.0 - smoothstep(0.027, 0.034, abs(reflection));
	stripe += 1.0 - smoothstep(0.006, 0.012, abs(reflection - 0.061));
	float lip = smoothstep(0.09, 0.32, dot(delta, vec2(0.68, 0.76)));
	lip *= 1.0 - smoothstep(0.10, 0.23, cell.a);
	vec2 pulse = contact_crest(slab);
	float shine = clamp(max(lip * 0.57, crest * 0.67) + stripe * 0.16 + pulse.x * 1.18, 0.0, 1.0);
	float ink = 1.0 - smoothstep(1.35, 2.65, edge);
	vec3 base = mix(liquid * vec3(0.086, 0.267, 0.47), liquid * 0.65, mud);
	base *= 1.0 - 0.47 * pulse.y;
	vec3 body = mix(base, vec3(0.74, 0.94, 1.0), shine);
	ALBEDO = mix(body, vec3(0.013, 0.010, 0.026), ink) * tint.rgb;
	float alpha = 0.17 + 0.135 * smoothstep(0.02, 0.85, cell.a) + dot(eye, eye) * 0.095;
	ALPHA = smoothstep(-0.5, 0.5, edge) * min(0.89, alpha + 0.48 * shine + 0.28 * mud + 0.38 * ink);
}
