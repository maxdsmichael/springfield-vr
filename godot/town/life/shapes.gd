## Draws the creatures and small things of the town: rounded parts with smooth normals, and flat cut-outs.
##   COLOR   paint, and in alpha which part this is (a tenth for each), so a shader can move it
##   UV      where on the part: across, and how far from its joint
extends RefCounted

var tag := 0.0
var frame := Transform3D.IDENTITY
var _p := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _i := PackedInt32Array()


func part(number: int) -> void:
	tag = number / 10.0


func point(at: Vector3, normal: Vector3, tint: Color, uv := Vector2.ZERO) -> int:
	_p.push_back(frame * at)
	_n.push_back((frame.basis * normal).normalized())
	_c.push_back(Color(tint, tag))
	_uv.push_back(uv)
	return _p.size() - 1


func face(a: int, b: int, c: int) -> void:
	_i.append_array([a, c, b])


# A ball squeezed to `radii`. `belly` paints the lower part, up to `line` of its height.
func ball(at: Vector3, radii: Vector3, tint: Color, turn := Basis.IDENTITY, belly := Color.TRANSPARENT,
		line := 0.0, sides := 10, rings := 6) -> void:
	var first := _p.size()
	for j in rings + 1:
		var low := PI * j / rings
		for i in sides + 1:
			var way := Vector3(sin(low) * cos(TAU * i / sides), -cos(low), sin(low) * sin(TAU * i / sides))
			point(at + turn * (way * radii), turn * (way / radii), belly if belly.a > 0.0 and way.y < line else tint,
					Vector2(way.x, way.z))
	for j in rings:
		for i in sides:
			var a := first + j * (sides + 1) + i
			face(a, a + sides + 1, a + 1)
			face(a + 1, a + sides + 1, a + sides + 2)


# Rings along a bent line. The ends are closed to a point by a zero radius.
func tube(line: Array, radii: Array, tint: Color, sides := 6, flat := 1.0) -> void:
	var side := Vector3.RIGHT if absf((line[1] - line[0]).normalized().x) < .9 else Vector3.BACK
	var long := 0.0
	for k in line.size():
		var along: Vector3 = (line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]).normalized()
		side = (side - along * side.dot(along)).normalized()
		var back := side.cross(along)
		if k:
			long += line[k].distance_to(line[k - 1])
		for i in sides + 1:
			var out := side * cos(TAU * i / sides) * flat + back * sin(TAU * i / sides)
			var at := point(line[k] + out * radii[k], out, tint, Vector2(float(i) / sides, long))
			if k and i:
				face(at - sides - 2, at - sides - 1, at)
				face(at - sides - 2, at, at - 1)


# A flat shape cut from a card, seen from both sides. `rim` draws its ink edge that much further out.
func card(outline: Array, tint: Color, normal := Vector3.UP, ink := Color.TRANSPARENT, rim := 0.0, root := Vector3.ZERO) -> void:
	var heart := Vector3.ZERO
	for v: Vector3 in outline:
		heart += v / outline.size()
	for pass_ in (2 if ink.a > 0.0 else 1):
		var edge: bool = ink.a > 0.0 and pass_ == 0
		var lift := normal * (-.0008 if edge else 0.0)
		var hub := point(heart + lift, normal, ink if edge else tint, Vector2(0, heart.distance_to(root)))
		for v: Vector3 in outline:
			var at := v + (v - heart).normalized() * rim if edge else v
			point(at + lift, normal, ink if edge else tint, Vector2(1, at.distance_to(root)))
		for k in outline.size():
			face(hub, hub + 1 + k, hub + 1 + (k + 1) % outline.size())
			if edge:    # the underside of the ink, or the card would be plain from below
				face(hub, hub + 1 + (k + 1) % outline.size(), hub + 1 + k)


func box(at: Vector3, size: Vector3, tint: Color) -> void:
	for axis in 3:
		for way: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = way
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := out.cross(u)
			var k := _p.size()
			for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				point(at + (out + u * s.x + v * s.y) * size * .5, out, tint, s)
			face(k, k + 1, k + 2)
			face(k, k + 2, k + 3)


func mesh(paint: Material) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _p
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_INDEX] = _i
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	made.surface_set_material(0, paint)
	return made
