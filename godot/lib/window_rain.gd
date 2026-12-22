# A gust carries a fraction of the rain past the bottom rail. The first
# few centimetres drain back over the lip of the sill. Inside, the water
# can land in a cup, on a hand, in the sink or on the floor.
extends MultiMeshInstance3D

const Cover := preload("res://lib/rain_cover.gd")
const BayWindow := preload("res://lib/bay_window.gd")
const MAX_SPRAY := 34
const THROUGH := .42
var openings: Array[Holdable] = []
var _cover: Cover
var _stream := Water.new()
var _phase := 0


static func material() -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/rain_sash.gdshader")
	return paint


func setup(house: Node, cover: Cover) -> void:
	_cover = cover
	var spray := MultiMesh.new()
	spray.transform_format = MultiMesh.TRANSFORM_3D
	spray.use_custom_data = true
	spray.instance_count = house.openable_windows.size() * MAX_SPRAY
	spray.mesh = QuadMesh.new()
	spray.visible_instance_count = 0
	multimesh = spray
	material_override = material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 1.4
	for sash: Holdable in house.openable_windows:
		sash.opening_changed.connect(_opening.bind(sash))
		_opening(sash)
	_stream.runoff = true
	_stream.windblown = true
	add_child(_stream)


func _opening(sash: Holdable) -> void:
	if sash.vent_fraction() > 0.0:
		openings.append(sash)
	else:
		openings.erase(sash)
		# No drops floating on the room side of a lowered window.
		clear()


func clear() -> void:
	if multimesh.visible_instance_count:
		multimesh.visible_instance_count = 0


func advance(depth: float, dt: float) -> void:
	if openings.is_empty():
		return
	var used := 0
	for sash in openings:
		var pane: MeshInstance3D = sash.panes[0]
		var casement := sash as BayWindow.Casement
		var plane: Transform3D = casement._rest if casement else pane.global_transform
		var facing := plane.basis.z
		var along := plane.basis.x
		var into := _cover.upstream.dot(facing)
		if into <= .08:
			continue
		var width: float = pane.mesh.size.x - .09
		var gap: float
		var center := plane.origin
		if casement:
			# Project the free stile back onto the opening along the
			# incoming wind. Only the exposed strip admits rain.
			var angle := clampf(casement.angle(), 0.0, casement.high)
			var slope := _cover.upstream.dot(along) * casement.free_side / into
			width = casement.width * clampf(1.0 - cos(angle) + slope * sin(angle), 0.0, 1.0)
			if width < .01:
				continue
			center += along * (casement.free_side * (casement.width - width) * .5)
			gap = casement.height - .04
		else:
			gap = sash.rise - .02
			center.y = sash._sill + .02 + gap * .55
		# The roof map includes the wall itself. Start the test beyond
		# its eaves, along the direction the rain is coming from.
		if _cover.in_rain_shadow(center + _cover.upstream * .72) or _cover.shelter(center) > 0.0:
			continue
		var area := width * gap * minf(into, 1.6)
		var litres := depth * area * THROUGH
		var reach := minf(.51, gap * .75 * into)
		var offset := sin(float(_phase) * 2.4) * width * .28
		_stream.global_position = center + along * offset - facing * (.14 + reach * .75)
		_stream.incoming_dir = -_cover.upstream.normalized()
		_stream.flow = litres / (dt * Water.FULL)
		_stream.advance(dt)
		_stream.flow = 0.0
		WaterDrain.window_rain_litres += litres
		# A single preallocated batch draws the short paths at the sill.
		# Skip far windows visually. Their water still reaches the floor.
		var camera := get_viewport().get_camera_3d()
		if not camera or center.distance_squared_to(camera.global_position) > 81.0:
			continue
		var count := clampi(roundi(litres * 15500.0), 1, MAX_SPRAY)
		var basis := Basis(along, Vector3.UP, facing)
		for i in count:
			var x := fposmod(.5 + i * .61803, 1.0) - .5
			var y := fposmod(.5 + i * .41421, 1.0) - .5
			var origin := center + along * x * width + Vector3.UP * y * gap * .85
			multimesh.set_instance_transform(used, Transform3D(basis, origin))
			multimesh.set_instance_custom_data(used, Color(reach + .12, gap, fposmod(i * .2679, 1.0), _cover.upstream.dot(along)))
			used += 1
	_phase = (_phase + 1) % 1024
	multimesh.visible_instance_count = used
