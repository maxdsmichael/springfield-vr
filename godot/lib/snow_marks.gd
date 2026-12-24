# A bounded batch of flattened clumps. Glass is transparent, so the
# middle of the impact straddles the real pane and shows from both sides.
extends MultiMeshInstance3D

const LIMIT := 64
var spots: Array[Spot] = []
var count := 0
var _elapsed := 0.0
var _oldest := 0

class Spot:
	var at: Vector3
	var face: Basis
	var radius: float
	var age: float
	var life: float
	var fixture: Node3D
	var sash: Holdable
	var lift: float
	var glass: bool


func setup(paint: Material) -> void:
	# One central pat and its spray of small fragments, all in one mesh.
	var piece := SphereMesh.new()
	piece.radius = 1
	piece.height = 2
	piece.radial_segments = 7
	piece.rings = 3
	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	shape.append_from(piece, 0, Transform3D(Basis.from_scale(Vector3(.88, 1, .24)), Vector3.ZERO))
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	for i in 14:
		# Seven lumps round the rim, seven crumbs thrown further. Each lies anywhere in its share of the circle.
		var angle := TAU * (i + rng.randf()) / 7
		var ray := Vector3(cos(angle), sin(angle), 0)
		var distance := rng.randf_range(.72, .92) if i < 7 else rng.randf_range(.93, 1.93)
		var scale := rng.randf_range(.07, .29) if i < 7 else rng.randf_range(.021, .095)
		shape.append_from(piece, 0, Transform3D(Basis.from_scale(Vector3(scale, scale, scale * .73)), ray * distance))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = shape.commit()
	multimesh.instance_count = LIMIT
	multimesh.visible_instance_count = 0
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in LIMIT:
		spots.append(Spot.new())
	hide()


func stamp(body: Node3D, at: Vector3, normal: Vector3, radius: float, glass: bool) -> void:
	var i := count
	if count == LIMIT:
		i = _oldest
		_oldest = (_oldest + 1) % LIMIT
	else:
		count += 1
	var spot := spots[i]
	spot.fixture = body
	spot.sash = body.get_meta("sash", null) if body.has_meta("sash") else null
	spot.lift = spot.sash.rise if spot.sash and at.y < spot.sash._sill + spot.sash._size * .5 + spot.sash.rise else -1.0
	var up := Vector3.UP if absf(normal.y) < .94 else Vector3.RIGHT
	spot.face = body.global_basis.inverse() * Basis.looking_at(-normal, up).rotated(normal, randf_range(-PI, PI))
	spot.at = body.to_local(at - normal * (.007 if glass else .002))
	spot.radius = radius
	spot.glass = glass
	spot.age = 0
	spot.life = randf_range(13, 24) if glass else randf_range(23, 38)
	_draw(i)
	multimesh.visible_instance_count = count
	show()


func _draw(i: int) -> void:
	var s := spots[i]
	var f := s.age / s.life
	var size := s.radius * (1 - smoothstep(.55, 1, f))
	var at := s.fixture.to_global(s.at)
	if s.lift >= 0 and is_instance_valid(s.sash):
		at.y += s.sash.rise - s.lift
		var bottom: float = s.sash._sill + s.sash.rise
		at.y = maxf(bottom, at.y - f * f * .18)
		if at.y > s.sash._sill + s.sash._size:
			s.age = s.life
	elif s.glass:
		at.y -= f * f * .08
	var axis := s.fixture.global_basis * s.face
	multimesh.set_instance_transform(i, Transform3D(axis.scaled_local(Vector3(size, size, maxf(.015, size))), at))


func advance(dt: float) -> void:
	if count == 0:
		return
	_elapsed += dt
	if _elapsed < .05:
		return
	for i in range(count - 1, -1, -1):
		var s := spots[i]
		s.age += _elapsed
		if s.age >= s.life or not is_instance_valid(s.fixture):
			count -= 1
			spots[i] = spots[count]
			spots[count] = s
			if i != count:
				_draw(i)
		else:
			_draw(i)
	if multimesh.visible_instance_count != count:
		multimesh.visible_instance_count = count
		visible = count > 0
	_elapsed = 0


func tidy() -> void:
	count = 0
	_oldest = 0
	multimesh.visible_instance_count = 0
	hide()
