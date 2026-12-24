extends MeshInstance3D
## Four launch sites. The same show can be watched from a back yard, the
## street or the other side of town. No timers or per-spark scene objects.

const SITES := [
	Vector3(-157, 47, -69), Vector3(-54, 53, 130),
	Vector3(104, 49, -64), Vector3(252, 56, 214),
]
const COLOURS := [Color("ff3833"), Color("ffdc77"), Color("5299ff"), Color("fffbef")]
const SPARKS := 54
var _vertex_count := 0


func build() -> void:
	name = "Fourth of July fireworks"
	var sparks := SurfaceTool.new()
	sparks.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1776
	for site in SITES.size():
		for burst in 4:
			var at: Vector3 = SITES[site] + Vector3((burst - 1.5) * 15.0, rng.randf_range(-6, 9), 0)
			var delay := burst * 2.0 + site * .73 + rng.randf_range(-.5, .5)
			var radius := rng.randf_range(13, 22)
			var style := (burst + site) % 4
			_spark(sparks, at, delay, Vector3.UP, -1, COLOURS[1])
			for i in SPARKS:
				var dir: Vector3
				var speed := radius * rng.randf_range(.71, 1.0)
				var colour: Color = COLOURS[style] if i % 5 else COLOURS[3]
				# In every fourth shell, a blue hoop opens around a
				# smaller burst of white stars.
				if style == 2 and i >= 18:
					dir = Vector3.UP.rotated(Vector3.BACK, TAU * i / 36)
					dir = dir.rotated(Vector3.UP, .34 * sin(site + 1.0))
					speed = radius
				else:
					# Cover a sphere by stepping the golden angle.
					var y := 1.0 - 2.0 * (i + .5) / (18 if style == 2 else SPARKS)
					var reach := sqrt(1.0 - y * y)
					dir = Vector3(cos(i * 2.39996) * reach, y, sin(i * 2.39996) * reach)
					if style == 2:
						speed *= .55
						colour = COLOURS[3]
				_spark(sparks, at, delay, dir, speed, colour)
	_finish(sparks)


func _finish(sparks: SurfaceTool) -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_meta("no_ink", true)
	mesh = sparks.commit()
	custom_aabb = mesh.get_aabb().grow(31.0).expand(Vector3.ZERO)
	var material := ShaderMaterial.new()
	material.shader = preload("res://town/seasons/festivals/fireworks.gdshader")
	material_override = material


func _spark(sparks: SurfaceTool, at: Vector3, delay: float, dir: Vector3, speed: float, colour: Color,
		steps := [0, .090, .38, 1]) -> void:
	sparks.set_normal(dir)
	sparks.set_color(colour.srgb_to_linear())
	sparks.set_uv2(Vector2(delay, speed))
	# Extra vertices near the head keep the tip sharp as it arcs down.
	var first := _vertex_count
	for t: float in steps:
		for edge: float in [-1, 1]:
			sparks.set_uv(Vector2(edge, t))
			sparks.add_vertex(at)
			_vertex_count += 1
	for segment in steps.size() - 1:
		var offset := first + segment * 2
		for index: int in [0, 2, 1, 1, 2, 3]:
			sparks.add_index(offset + index)
