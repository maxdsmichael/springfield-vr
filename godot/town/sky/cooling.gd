# The plumes share one volume mesh. The world and the home movie advance
# the same shader clock so the steam holds still when the film is paused.
extends Node3D

const Station := preload("res://town/exteriors/power_station.gd")
const PLUME := preload("res://town/sky/vapour.gdshader")
const CLUMPS := 32
var steam := ShaderMaterial.new()


func setup(lot: Dictionary) -> void:
	position = Station.origin(lot)
	var puff := SphereMesh.new()
	puff.radius = 1.
	puff.height = 2.
	puff.radial_segments = 12
	puff.rings = 6
	steam.shader = PLUME
	puff.material = steam
	var pieces := MultiMesh.new()
	pieces.transform_format = MultiMesh.TRANSFORM_3D
	pieces.use_custom_data = true
	pieces.mesh = puff
	pieces.instance_count = Station.TOWERS.size() * CLUMPS
	var bounds := AABB()
	for i in Station.TOWERS.size():
		var foot: Vector2 = Station.TOWERS[i]
		var rim := Vector3(foot.x, Station.HEIGHT, foot.y)
		# Either plume can bend downwind in a gale, in any direction.
		var reach := AABB(rim - Vector3(104, 15, 104), Vector3(208, 87, 208))
		bounds = reach if i == 0 else bounds.merge(reach)
		for j in CLUMPS:
			var k := i * CLUMPS + j
			var a := k * 2.39996
			var spread := 5.8 * sqrt(fposmod(j * .618 + .2, 1.))
			var at := rim + Vector3(sin(a), 0., cos(a)) * spread
			pieces.set_instance_transform(k, Transform3D(Basis.IDENTITY, at))
			pieces.set_instance_custom_data(k, Color(fposmod(j / float(CLUMPS) + i * .41, 1.),
					.5 + .5 * cos(a), fposmod(a, 1.), .5 + .5 * sin(a)))
	pieces.custom_aabb = bounds
	var plume := MultiMeshInstance3D.new()
	plume.multimesh = pieces
	plume.name = "Steam"
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plume)
