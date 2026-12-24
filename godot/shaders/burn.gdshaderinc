// How burnt a point of a thing is, from the little picture its skin keeps (lib/burn_skin.gd): red how
// charred, green how hot it glows, blue how much of it is gone, alpha how wet. The skin is a box of
// patches round the thing, its layers laid one above the other in a flat picture. It is looked up by
// place, so a mesh needs no room for it, and the damage goes where the thing goes.
uniform sampler2D burn_map : filter_linear, repeat_disable;
uniform vec3 burn_from = vec3(0.0);     // the box's low corner, in the skin's frame
uniform vec3 burn_cell = vec3(0.1);     // the size of one patch
uniform vec3 burn_grid = vec3(1.0);     // how many patches each way
uniform vec3 burn_thin = vec3(0.0);     // 1 where the thing is thinner than a patch: its two faces are two layers
uniform mat4 burn_to = mat4(1.0);       // from this mesh's frame to the skin's

// The colours of burning, the same on everything (docs/style.md).
uniform vec3 singe : source_color = vec3(0.659, 0.361, 0.145);
uniform vec3 brown : source_color = vec3(0.349, 0.180, 0.090);
uniform vec3 coal : source_color = vec3(0.094, 0.067, 0.075);
uniform vec3 ash : source_color = vec3(0.310, 0.278, 0.298);
uniform vec3 ember : source_color = vec3(0.859, 0.239, 0.039);
uniform vec3 hot : source_color = vec3(1.0, 0.549, 0.102);

vec4 burn_at(vec3 p, vec3 n) {
	// The patch of a face is the bit of air in front of it, so the two sides of a door are two patches.
	vec3 q = (p + n * burn_cell * 0.5 - burn_from) / burn_cell;
	q = mix(q, step(vec3(0.0), n) + 0.5, burn_thin);
	q = clamp(q, vec3(0.5), burn_grid - 0.5);
	float layer = floor(q.z - 0.5);
	float rows = burn_grid.y * burn_grid.z;
	vec2 a = vec2(q.x / burn_grid.x, (layer * burn_grid.y + q.y) / rows);
	vec2 b = vec2(a.x, a.y + (min(layer + 1.0, burn_grid.z - 1.0) - layer) * burn_grid.y / rows);
	return mix(textureLod(burn_map, a, 0.0), textureLod(burn_map, b, 0.0), q.z - 0.5 - layer);
}

float burn_grain(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float burn_lump(vec3 p) {
	vec3 i = floor(p);
	vec3 t = fract(p);
	t *= t * (3.0 - 2.0 * t);
	return mix(mix(mix(burn_grain(i), burn_grain(i + vec3(1, 0, 0)), t.x),
			mix(burn_grain(i + vec3(0, 1, 0)), burn_grain(i + vec3(1, 1, 0)), t.x), t.y),
			mix(mix(burn_grain(i + vec3(0, 0, 1)), burn_grain(i + vec3(1, 0, 1)), t.x),
			mix(burn_grain(i + vec3(0, 1, 1)), burn_grain(i + vec3(1, 1, 1)), t.x), t.y), t.z);
}

// Whether paper or cloth is gone at a point, with a ragged edge: above .5 it is.
float burn_hole(float gone, vec3 p) {
	return gone + (0.34 * (burn_lump(p * 26.0) - 0.5) + 0.12 * (burn_lump(p * 90.0) - 0.5)) * smoothstep(0.0, 0.2, gone);
}

// Paper or cloth towards the fire: singed, brown, black, and then a thin edge that glows while it is hot.
// Returns whether there is any of it left at that point.
bool burn_away(vec4 burn, vec3 p, vec3 light, inout vec3 colour, inout vec3 glow) {
	float gone = burn_hole(burn.b, p);
	float dark = burn.r + 0.4 * (burn_lump(p * 22.0) - 0.5) * smoothstep(0.0, 0.25, burn.r);
	if (dark > 0.6 || gone > 0.3) {
		colour = coal * light;
	} else if (dark > 0.36) {
		colour = brown * light;
	} else if (dark > 0.15) {
		colour = mix(colour, singe * light, 0.7);
	}
	colour *= mix(vec3(1.0), vec3(0.58, 0.62, 0.69), smoothstep(0.05, 0.5, burn.a));   // wet
	float heat = smoothstep(0.08, 0.3, burn.g);
	if (gone > 0.5 - 0.10 * heat || dark > 1.65 - 0.5 * burn.g) {
		colour = vec3(0.0);
		glow = hot;
	} else if (gone > 0.5 - 0.17 * heat || dark > 1.6 - 0.5 * burn.g) {
		colour = vec3(0.0);
		glow = ember;
	}
	return gone < 0.5;
}
