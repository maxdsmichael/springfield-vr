# The shrubs and trees share their summer colours. Change only the trees.
extends RefCounted

const PALETTE := [
	[Color("#E5912E"), Color("#FFCB49"), Color("#BF5A27")],
	[Color("#D8462D"), Color("#F37933"), Color("#A82E30")],
	[Color("#C57329"), Color("#EEA943"), Color("#97512C")],
	[Color("#ED7233"), Color("#FFAC39"), Color("#C64328")],
	[Color("#C44D28"), Color("#F69728"), Color("#98372A")],
]
# One half of the silhouette, tip to heel. Each lobe has its own little curl.
const EDGE := [
	Vector3(0, .037, -.53), Vector3(.105, .074, -.32), Vector3(.19, .082, -.375),
	Vector3(.145, .065, -.115), Vector3(.36, .095, -.265), Vector3(.346, .066, -.14),
	Vector3(.51, .11, -.116), Vector3(.29, .06, .085), Vector3(.405, .09, .178),
	Vector3(.12, .045, .235), Vector3(.165, .054, .31), Vector3(0, .022, .274)
]
var mesh := ArrayMesh.new()
var paint := ShaderMaterial.new()
var _paints: Array[BaseMaterial3D] = []
var _green: Array[Color] = []
var _autumn: Array[Color] = []
var _ranges := []
var _house: House
var _season := "summer"


static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/autumn_leaf.gdshader")
	return m


func setup(house: House) -> void:
	_house = house
	paint = material()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		for i in EDGE.size() - 1:
			_corner(st, Vector3(0, 0, .035), 0.0)
			for j in [i, i + 1]:
				var p: Vector3 = EDGE[j]
				p.x *= side
				_corner(st, p, 1.0)
	# A tapered brown stalk also marks the base when the leaf tumbles.
	var stem := [Vector3(-.025, .02, .225), Vector3(.024, .02, .225),
			Vector3(.048, .04, .49), Vector3(.027, .04, .49)]
	for index in [0, 1, 2, 0, 2, 3]:
		_corner(st, stem[index], 1.0)
	st.index()
	mesh = st.commit()
	sunlight(house.solar_hour)


func _corner(st: SurfaceTool, p: Vector3, edge: float) -> void:
	st.set_uv(Vector2(edge, 0))
	var round_x := signf(p.x) * (0.215 + 0.20 * absf(p.x)) * sqrt(maxf(0.0, 1.0 - pow((p.z + 0.13) / .41, 2.0)))
	st.set_uv2(Vector2(round_x if p.z < .21 else p.x, p.z))
	st.add_vertex(p)


func batch(parent: Node, size: int) -> MultiMesh:
	var draw := MultiMeshInstance3D.new()
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_custom_data = true
	copies.mesh = mesh
	copies.instance_count = size
	copies.visible_instance_count = 0
	draw.multimesh = copies
	draw.material_override = paint
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(draw)
	_house.view.add_yard_visual(draw)
	return copies


func crown(room: String, tree: String, palette: int) -> void:
	var root := _house.get_node_or_null(room)
	if not root:
		return
	var crown_mesh := root.find_child(tree, true, false) as MeshInstance3D
	if not crown_mesh:
		return
	if crown_mesh.get_meta("batched", false):
		var batch := root.get_node("StaticBatch") as MeshInstance3D
		# In the untextured batch only RGBA8 colours live in the attribute
		# buffer. Pack the colours once so a season change needs no rebuild.
		# One [surface, spans] entry for each batch surface that holds crowns.
		for surface: Array in batch.mesh.get_meta("crowns", []):
			for span: Array in surface[1]:
				if span[0] == tree:
					var autumn: Color = PALETTE[palette][span[1] % 3]
					var row := [batch.mesh, surface[0], span[2] * 4,
							_swatch(span[3], span[4]), _swatch(span[3], autumn)]
					if Settings.pc_detail:
						row.append(_swatch(span[3], _foliage(span[4], "spring")))
						row.append(_swatch(span[3], _foliage(span[4], "winter")))
					_ranges.append(row)
		return
	for i in crown_mesh.get_surface_override_material_count():
		var shared := crown_mesh.get_surface_override_material(i) as BaseMaterial3D
		if shared == null:
			continue
		var own := shared.duplicate() as BaseMaterial3D
		_green.append(shared.get_meta("lit", shared.albedo_color))
		_autumn.append(PALETTE[palette][i % 3])
		_paints.append(own)
		crown_mesh.set_surface_override_material(i, own)


func _swatch(count: int, colour: Color) -> PackedByteArray:
	var pixels := PackedInt32Array()
	pixels.resize(count)
	pixels.fill(colour.to_abgr32())
	return pixels.to_byte_array()


func _foliage(base: Color, season_name: String) -> Color:
	# Keep the painted light and shade. New growth leans yellow-green
	# while winter takes a little of the colour out of the canopy.
	if season_name == "spring":
		return base.lerp(Color("#C6E958"), .31)
	if season_name == "winter":
		return base.lerp(Color("#658A99"), .45)
	return base


func season(chosen: String) -> void:
	if not Settings.pc_detail and chosen != "autumn":
		chosen = "summer"
	if chosen == _season:
		return
	_season = chosen
	var index := 4 if chosen == "autumn" else 5 if chosen == "spring" else 6 if chosen == "winter" else 3
	for span: Array in _ranges:
		var batch: ArrayMesh = span[0]
		batch.surface_update_attribute_region(span[1], span[2], span[index])
	var tint: Color = _house._palette_for_hour(_house.solar_hour).yard
	for i in _paints.size():
		var base := _autumn[i] if chosen == "autumn" else _foliage(_green[i], chosen)
		_paints[i].set_meta("lit", base)
		_paints[i].albedo_color = base * tint
		Stuff.follow(_paints[i], base)


func sunlight(hour: float) -> void:
	var yard: Color = _house._palette_for_hour(hour).yard
	paint.set_shader_parameter("daylight", Vector3(yard.r, yard.g, yard.b))
