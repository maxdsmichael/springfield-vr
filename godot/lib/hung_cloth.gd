# Cuts the still cloth that shaders/hung_cloth.gdshader moves: washing, a flag.
# Everything cut with one of these is one mesh and one draw call.
class_name HungCloth
extends RefCounted

const LIP := 0.005   # metres the turned hem stands proud on each side

var _st := SurfaceTool.new()
var _flies := false


static func paint(flies := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/hung_cloth.gdshader")
	material.set_shader_parameter("flies", flies)
	material.set_shader_parameter("tint", Color.WHITE)
	return material


func _init(flies := false) -> void:
	_flies = flies
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


# One piece of cloth. `drops` are the rows, in metres from the held edge. `edge`
# gives a row's two ends along that edge, and `rest` where a point of it hangs
# in still air. `dye` colours the patch between two rows and two columns. `fall`
# says how far below the held edge a point is, for rows that don't run along it.
func sheet(drops: PackedFloat32Array, columns: int, edge: Callable, rest: Callable, dye: Callable, give := 1.0, fall := Callable()) -> void:
	var points: Array[PackedVector3Array] = []
	var along: Array[PackedFloat32Array] = []
	for s in drops:
		var ends: Vector2 = edge.call(s)
		var row := PackedVector3Array()
		var places := PackedFloat32Array()
		for i in columns + 1:
			var a := lerpf(ends.x, ends.y, float(i) / columns)
			places.append(a)
			row.append(rest.call(s, a))
		points.append(row)
		along.append(places)
	var normals: Array[PackedVector3Array] = []
	for r in points.size():
		var row := PackedVector3Array()
		for i in columns + 1:
			var a := points[r][mini(i + 1, columns)] - points[r][maxi(i - 1, 0)]
			var s := points[mini(r + 1, points.size() - 1)][i] - points[maxi(r - 1, 0)][i]
			var n := s.cross(a).normalized()
			row.append(n if n.z > 0.0 else -n)
		normals.append(row)
	for r in points.size() - 1:
		for i in columns:
			var tint: Color = dye.call((drops[r] + drops[r + 1]) * 0.5, (along[r][i] + along[r + 1][i + 1]) * 0.5)
			var ring := [[r, i], [r, i + 1], [r + 1, i + 1], [r + 1, i]]
			var at: Array[Vector3] = []
			var turn: Array[Vector3] = []
			var held: Array[Vector2] = []
			for c: Array in ring:
				at.append(points[c[0]][c[1]])
				turn.append(normals[c[0]][c[1]])
				var a := along[c[0]][c[1]]
				held.append(Vector2(fall.call(drops[c[0]], a) if fall.is_valid() else drops[c[0]], a))
			_quad(at, turn, held, tint, give)
			# Its cut edges are turned over and sewn, so they have a thickness.
			for side in 4:
				if [r == 0, i == columns - 1, r == points.size() - 2, i == 0][side]:
					var j := (side + 1) % 4
					var lip := Vector3(0, 0, LIP)
					var out := (at[j] - at[side]).cross(Vector3.BACK).normalized()
					_quad([at[side] - lip, at[j] - lip, at[j] + lip, at[side] + lip], [out, out, out, out],
							[held[side], held[j], held[j], held[side]], tint.darkened(0.3), give)


# A still thing in the same mesh: a run of line, a peg, a toggle.
func rod(from: Vector3, to: Vector3, wide: float, tint: Color, sides := 6) -> void:
	var way := (to - from).normalized()
	var across := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized() * wide * 0.5
	var turn := func(i: int) -> Vector3: return across.rotated(way, TAU * i / sides)
	for i in sides:
		var a: Vector3 = turn.call(i)
		var b: Vector3 = turn.call(i + 1)
		_quad([from + a, from + b, to + b, to + a], [a.normalized(), b.normalized(), b.normalized(), a.normalized()],
				[Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], tint, 0.0)
		for end: Vector3 in [from, to]:
			var face := way if end == to else -way
			_quad([end, end + a, end + b, end], [face, face, face, face],
					[Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], tint, 0.0)


# `room` is how far the wind can carry it, for culling and the shadow.
func build(material: ShaderMaterial, room: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	_st.index()
	_st.set_material(material)
	node.mesh = _st.commit()
	node.extra_cull_margin = room
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	node.set_meta("no_ink", true)   # an outline would stay behind when the cloth moves
	return node


# The engine turns a normal round when it sees the back of a face, so each one
# has to be wound to match the normals it is given.
func _quad(at: Array, turn: Array, held: Array, tint: Color, give: float) -> void:
	var order := [0, 1, 2, 0, 2, 3]
	var face: Vector3 = (at[1] - at[0]).cross(at[2] - at[0]) + (at[2] - at[0]).cross(at[3] - at[0])
	if face.dot(turn[0]) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for k: int in order:
		_st.set_color(tint)
		_st.set_normal(turn[k])
		_st.set_uv(held[k])
		_st.set_uv2(Vector2(give, 0.0))
		_st.add_vertex(at[k])
