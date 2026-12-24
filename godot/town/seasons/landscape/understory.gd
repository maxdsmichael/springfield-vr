extends Node3D
## Use the final tree locations, including the small detours around front
## walks, grates and utility poles. No ground litter inside the home yard,
## where each leaf belongs to the rake and blower simulation.

const Leaf := preload("res://lib/leaf_art.gd")
const CELL := 64.0
var paint := ShaderMaterial.new()
var flowers := Node3D.new()
var leaves := Node3D.new()
var _sites := {}
var land: RefCounted    # the hills. Callers give every spot at the common grade


func plant(at: Vector3, canopy: float) -> void:
	# The street grade is six millimetres higher than its turf.
	at.y -= .006
	if land:
		at.y += land.height(at.x, at.z)
	var key := Vector2i((Vector2(at.x, at.z) / CELL).floor())
	if not _sites.has(key):
		_sites[key] = PackedVector4Array()
	_sites[key].append(Vector4(at.x, at.y, at.z, canopy))


func setup() -> void:
	paint.shader = preload("res://town/seasons/landscape/understory.gdshader")
	flowers.name = "Crocuses"
	leaves.name = "Maples"
	add_child(flowers)
	add_child(leaves)
	var bulbs := _crocuses()
	var maple := _maples()
	for key: Vector2i in _sites:
		_batch(flowers, bulbs, key, _sites[key])
		_batch(leaves, maple, key, _sites[key])
	_sites.clear()


func set_climate(season: String, rain: float) -> void:
	flowers.visible = season == "spring"
	leaves.visible = season == "autumn"
	paint.set_shader_parameter("rain", rain)


func _batch(parent: Node3D, mesh: Mesh, key: Vector2i, sites: PackedVector4Array) -> void:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_custom_data = true
	copies.mesh = mesh
	copies.instance_count = sites.size()
	for i in sites.size():
		var p := sites[i]
		var variation := float(hash(p) % 8191) / 8191.0
		var rotation := Basis(Vector3.UP, TAU * variation)
		copies.set_instance_transform(i, Transform3D(rotation, Vector3(p.x, p.y, p.z)))
		copies.set_instance_custom_data(i, Color(variation, p.w, 0., 1.))
	var patch := MultiMeshInstance3D.new()
	patch.name = "%d %d" % [key.x, key.y]
	patch.multimesh = copies
	patch.material_override = paint
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.visibility_range_end = CELL * .71 + 38.
	patch.visibility_range_end_margin = 4.
	patch.extra_cull_margin = 7.0  # include the top of the falling leaves
	parent.add_child(patch)


# Curled maple outline from the home yard. Each scattering includes a
# few still drifting down, with a different phase marked in colour alpha.
func _maples() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var rng := RandomNumberGenerator.new()
	rng.seed = 418
	for i in 31:
		var at := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(.37, 1.22)
		at.y = rng.randf_range(.001, .005)
		var basis := Basis(Vector3.UP, rng.randf_range(-PI, PI)).scaled(Vector3.ONE * rng.randf_range(.1, .195))
		var tint: Color = Leaf.PALETTE[i % Leaf.PALETTE.size()][i % 3]
		if i < 5:
			tint.a = .04 + .168 * (i + rng.randf())      # or they would come down at one even beat
		st.set_uv(Vector2(at.x, at.z))
		for side: float in [-1., 1.]:
			st.set_color(tint if side > 0 else tint.darkened(.14))
			for k in Leaf.EDGE.size() - 1:
				st.add_vertex(at)
				# Reversing the mirrored half keeps both faces sunlit.
				for j in ([k, k + 1] if side > 0 else [k + 1, k]):
					var p: Vector3 = Leaf.EDGE[j]
					p.x *= side
					st.add_vertex(at + basis * p)
		st.set_color(Color(.41, .19, .07, tint.a))
		st.add_vertex(at + basis * Vector3(-.032, .016, .22))
		st.add_vertex(at + basis * Vector3(.032, .016, .22))
		st.add_vertex(at + basis * Vector3(.06, .04, .54))
	st.index()
	return st.commit()


# Small cups of petals among upright blades. Bind the blades at their
# base so their tips can bend together in the same wind as the canopy.
func _crocuses() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for i in 13:
		# Each has its share of the ring round the trunk and comes up anywhere in it.
		var root := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + rng.randf()) / 13.0) * rng.randf_range(.41, .69)
		st.set_uv(Vector2(root.x, root.z))
		var top := root + Vector3.UP * rng.randf_range(.105, .161)
		var flower: Color = [Color("cc94ef"), Color("fdf1ff"), Color("ffc752")][rng.randi() % 3]
		for j in 5:
			var angle := TAU * j / 5. + i
			var spoke := Vector3.RIGHT.rotated(Vector3.UP, angle)
			var tangent := Vector3.UP.cross(spoke)
			st.set_color(Color("579843") if j % 2 else Color("82c04f"))
			st.add_vertex(root + tangent * .025)
			st.add_vertex(root - tangent * .025)
			st.add_vertex(top + spoke * .09)
			var tip := top + spoke * .051 + Vector3.UP * .066
			var shoulder := top + spoke * .037 + Vector3.UP * .045
			st.set_color(flower.darkened(.07 * (j % 2)))
			st.add_vertex(top)
			st.add_vertex(shoulder + tangent * .027)
			st.add_vertex(tip)
			st.add_vertex(top)
			st.add_vertex(tip)
			st.add_vertex(shoulder - tangent * .027)
			st.set_color(Color("f59c26"))
			st.add_vertex(top + tangent * .007)
			st.add_vertex(top - tangent * .007)
			st.add_vertex(top + spoke * .012 + Vector3.UP * .049)
		st.set_color(Color("426e38"))
		st.add_vertex(root - Vector3.RIGHT * .009)
		st.add_vertex(root + Vector3.RIGHT * .009)
		st.add_vertex(top)
	st.index()
	return st.commit()
