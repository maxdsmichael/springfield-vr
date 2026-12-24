# One shared low-poly mesh for the two plumes. The tower shells live in
# the industrial block. Wind and rise are evaluated in the vertex shader.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const PLUME := preload("res://town/sky/vapour.gdshader")
const INK := Color("443554")
const GOLD := Color("f4bd60")
var steam := ShaderMaterial.new()


func setup(lot: Dictionary) -> void:
	var rect: Rect2 = lot.rect
	position = Vector3(rect.get_center().x, lot.floor, rect.get_center().y)
	var shell := Batch.new()
	for x: float in [-11, 20]:
		_mark(shell, Vector3(x, 29.65, -36))
	# A squat red containment roof to the right of the upper fan house.
	var orange := Color("db512a")
	var base := Vector3(8.8, 9.27, -.6)
	var rim := [Vector2(5.2, 0), Vector2(5.2, 2.42), Vector2(5.32, 2.43),
			Vector2(5.32, 2.66), Vector2(5.15, 2.68), Vector2(4.91, 3.83),
			Vector2(4.29, 5.02), Vector2(3.27, 6.14), Vector2(1.8, 6.84), Vector2(0, 7.05)]
	_stack(shell, base, rim, [Color("ae3932"), INK, INK, INK, orange, orange, orange, orange, orange])
	var chimney := Vector3(-12.2, 9.275, 2.61)
	var sand := Color("e7bd81")
	_stack(shell, chimney, [Vector2(1.21, 0), Vector2(1.17, 3.8), Vector2(.68, 4.45),
			Vector2(.41, 12.6), Vector2(.59, 12.6), Vector2(.59, 13.04), Vector2(.36, 13.04),
			Vector2(.32, 12.01)], [sand, GOLD, sand, INK, GOLD, INK, INK])
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = .94
	shell.bake(self, "Plant skyline", paint, 0)
	var puff := SphereMesh.new()
	puff.radius = 1.
	puff.height = 2.
	puff.radial_segments = 9
	puff.rings = 5
	steam.shader = PLUME
	puff.material = steam
	var pieces := MultiMesh.new()
	pieces.transform_format = MultiMesh.TRANSFORM_3D
	pieces.use_custom_data = true
	pieces.mesh = puff
	pieces.instance_count = 32
	var rng := RandomNumberGenerator.new()
	rng.seed = 32
	for i in pieces.instance_count:
		var t := rng.randf() * TAU
		var x := -11.0 if i < 16 else 20.0
		var center := Vector3(x + sin(t) * 2.34, 36.6, -36 + cos(t) * 2.42)
		pieces.set_instance_transform(i, Transform3D(Basis.IDENTITY, center))
		# When it rises, that it leans the way it started, how it turns, how large it is. No clump keeps the beat of
		# the last one, or the two towers would puff like one machine.
		pieces.set_instance_custom_data(i, Color((i % 16 + rng.randf()) / 16.0, .5 + .5 * cos(t), rng.randf(), rng.randf()))
	# Hurricane winds can carry the steam to either side of the towers.
	pieces.custom_aabb = AABB(Vector3(-50, 28, -76), Vector3(109, 36, 80))
	var plume := MultiMeshInstance3D.new()
	plume.multimesh = pieces
	plume.name = "Steam"
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plume)


func _stack(b: Batch, base: Vector3, profile: Array, colors: Array) -> void:
	for i in 28:
		var p := Vector3.BACK.rotated(Vector3.UP, TAU * i / 28)
		var q := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / 28)
		for r in colors.size():
			var lower: Vector2 = profile[r]
			var upper: Vector2 = profile[r + 1]
			var a := base + Vector3.UP * lower.y
			var c := base + Vector3.UP * upper.y
			var last := c + p * upper.x if upper.x > 0 else Vector3.INF
			b.face(a + p * lower.x, a + q * lower.x, c + q * upper.x, colors[r], last)


# Follow the flare of the concrete wall so the painted orbits do not
# disappear at a grazing angle.
func _arc(center: Vector3, p: Vector2, lift: float) -> Vector3:
	var r := 6.055 + p.y * .094 + lift
	return center + Vector3(r * sin(p.x / 6.), p.y, r * cos(p.x / 6.))


func _mark(b: Batch, center: Vector3) -> void:
	for orbit in 3:
		for j in 32:
			var p := Vector2.from_angle(TAU * j / 32)
			var q := Vector2.from_angle(TAU * (j + 1) / 32)
			var points := []
			for ray: Vector2 in [p, q]:
				for offset: float in [-.113, .113]:
					var xy := (ray * Vector2(3.05 + offset, 1.06 + offset)).rotated(PI * orbit / 3)
					points.append(_arc(center, xy, orbit * .014))
			b.face(points[0], points[1], points[3], INK, points[2])
	for j in 16:
		var p := Vector2.from_angle(TAU * j / 16) * .535
		var q := Vector2.from_angle(TAU * (j + 1) / 16) * .535
		b.face(_arc(center, Vector2.ZERO, .036), _arc(center, p, .036), _arc(center, q, .036), GOLD)
