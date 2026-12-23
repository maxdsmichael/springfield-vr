# A puff for the PC (Fire.spawn_puff): a small cloud of round lobes. It swells, rolls, thins out and tears apart, where the
# Quest's ball only shrinks. The paint draws the lobes, inside a plain ball. All puffs share one mesh, and all of one colour a paint.
extends "res://lib/fire.gd"._Puff

const WEARS := 0.35             # the share of its life after which it begins to thin out

static var _lobes := PackedVector4Array()     # the middle and the size of each,
static var _lasts := PackedFloat32Array()     # and how long it lasts, from 0 to 1


func _init() -> void:
	cast_shadow = SHADOW_CASTING_SETTING_OFF


func _process(dt: float) -> void:
	super(dt)                   # it rises and drifts as the ball does
	var t := age / life
	if t >= 1.0:
		return
	var wear := maxf(0.0, (t - WEARS) / (1.0 - WEARS))
	var size := max_radius * 2.0 * (1.2 - 0.85 * (1.0 - t) * (1.0 - t))
	basis = Basis.from_euler(Vector3(phase * 3.0 + age * 0.8, phase * 7.0, age * 0.5)) \
			* Basis.from_scale(Vector3(size, size * (1.0 - 0.2 * wear), size))
	if hull != null and hull.visible:      # the line goes in under the cloud before that opens
		hull.scale = Vector3.ONE * lerpf(1.0, 0.8, smoothstep(0.6 * WEARS, WEARS, t))
		hull.visible = wear == 0.0


# What a puff of this colour hides: you see through steam, but not where an ink line lies behind it.
static func body(colour: Color, lined: bool) -> Color:
	return Color(colour, 0.6 if colour.v > 0.8 and colour.s < 0.2 and not lined else 1.0)


static func paint(colour: Color) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = preload("res://shaders/puff.gdshader")
	_make_lobes()
	made.set_shader_parameter("lobes", _lobes)
	made.set_shader_parameter("lasts", _lasts)
	made.set_shader_parameter("dye", colour)
	made.set_shader_parameter("flame", float(colour.s > 0.5))
	return made


# Ten round one in the middle, half a metre from there to the furthest point.
static func _make_lobes() -> void:
	if _lobes:
		return
	var luck := RandomNumberGenerator.new()
	luck.seed = 11
	_lobes.append(Vector4(0, 0, 0, 0.30))
	_lasts.append(0.6)
	var furthest := 0.0
	for i in 10:
		var y := 1.0 - (i + 0.5) / 5.0
		var middle := Vector3(cos(i * 2.4) * sqrt(1.0 - y * y), y, sin(i * 2.4) * sqrt(1.0 - y * y)) * luck.randf_range(0.20, 0.29)
		var size := luck.randf_range(0.17, 0.26)
		_lobes.append(Vector4(middle.x, middle.y, middle.z, size))
		_lasts.append(0.15 + 0.85 * luck.randf())
		furthest = maxf(furthest, middle.length() + size)
	for i in _lobes.size():
		_lobes[i] *= 0.5 / furthest


# What the paint is put on: as large as the lobes ever get, and nothing of it is seen. It is laid out as the warm-up's quad,
# so it draws with the same program.
static func ball() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 0.6
	mesh.height = 1.2
	mesh.radial_segments = 24
	mesh.rings = 12
	return mesh


# The lobes as a mesh, for the ink line round them.
static func cloud() -> ArrayMesh:
	_make_lobes()
	var round_one := SphereMesh.new()
	round_one.radial_segments = 56
	round_one.rings = 28
	var arrays := round_one.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in points.size():
		var way := points[i].normalized()
		var share := 0.0
		var reach := 0.0
		var normal := Vector3.ZERO
		for lobe in _lobes:
			var middle := Vector3(lobe.x, lobe.y, lobe.z)
			var along := middle.dot(way)
			var inside := lobe.w * lobe.w - middle.length_squared() + along * along
			if inside <= 0.0:
				continue
			var far := along + sqrt(inside)
			var pull := exp(32.0 * far)
			share += pull
			reach += pull * far
			normal += pull * (way * far - middle) / lobe.w
		points[i] = way * reach / share
		normals[i] = normal.normalized()
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
