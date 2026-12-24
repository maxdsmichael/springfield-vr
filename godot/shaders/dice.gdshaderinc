#ifndef DICE
#define DICE
// Three dice for every whole-numbered cell: numbers from 0 to 1 that have nothing to do with each other or
// with the neighbours'. Anything that should lie about at random takes a die of its own for each question:
// is it there, where, how large. A number used twice, or a cheaper one, puts things in rows.
vec3 dice(vec2 cell) {
	vec3 v = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yxz + 33.33);
	return fract((v.xxy + v.yzz) * v.zyx);
}
#endif
