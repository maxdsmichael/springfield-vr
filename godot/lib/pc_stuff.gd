# Shows what things are made of on the PC: wood, clay, steel, cloth (docs/materials.md).
#
# A part keeps its plain paint, which the rest of the game reads, tints and copies: mirrors, crumbs, scorch
# marks, lamps. Only the renderer is handed the paint with the grain. When a behaviour gives a part another
# paint, that one simply shows.
class_name Stuff
extends RefCounted

const FOLDER := "res://generated/pc_detail/"
const Soft := preload("res://lib/soft_shapes.gd")
const CLOSED := preload("res://shaders/pc_stuff.gdshader")
const OPEN := preload("res://shaders/pc_stuff_open.gdshader")
const CUSTOM := Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT

static var _tiles: TextureLayered
static var _looks: ImageTexture
static var _names: PackedStringArray
static var _numbers: PackedFloat32Array
static var _versions := {}


static func ready() -> bool:
	if _looks:
		return true
	if not FileAccess.file_exists(FOLDER + "stuff.json") or not ResourceLoader.exists(FOLDER + "stuff.png"):
		return false
	_tiles = load(FOLDER + "stuff.png")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "stuff.json"))
	_names = PackedStringArray(data.names)
	_numbers = PackedFloat32Array(data.looks)
	_looks = ImageTexture.create_from_image(Image.create_from_data(4, _names.size(), false, Image.FORMAT_RGBAF, _numbers.to_byte_array()))
	return true


# The room as built for the PC, if it is there.
static func model(room: String) -> String:
	var file := FOLDER + "rooms/" + room + ".glb"
	return file if on() and ResourceLoader.exists(file) else ""


# Hand this on with the arrays when a mesh is made again from another one's, or its stuff is lost.
static func kept(mesh: Mesh, surface: int) -> int:
	return mesh.surface_get_format(surface) & CUSTOM if mesh is ArrayMesh else 0


static func give(paint: ShaderMaterial) -> void:
	if not ready():
		return
	paint.set_shader_parameter("tiles", _tiles)
	paint.set_shader_parameter("looks", _looks)


static func kind(name: String) -> float:
	return float(_names.find(name))


# A shader that others use as it is, in the version that knows its stuff (its #ifdef STUFF lines).
static func version(of: Shader) -> Shader:
	if not on() or not "#ifdef STUFF" in of.code:
		return of
	if not _versions.has(of):
		var made := Shader.new()
		made.code = of.code.replace("shader_type spatial;", "shader_type spatial;\n#define STUFF")
		_versions[of] = made
	return _versions[of]


static func warm() -> Array[Material]:
	var out: Array[Material] = []
	if ready():
		for shader: Shader in [CLOSED, OPEN]:
			var paint := ShaderMaterial.new()
			paint.shader = shader
			give(paint)
			out.append(paint)
	return out


static func on() -> bool:
	return Settings.pc_detail and ready()


static func dress(root: Node) -> void:
	if not on():
		return
	var count := 0
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if part.mesh is ArrayMesh and not part.material_override and not part.get_meta("batched", false):
			for i in part.mesh.get_surface_count():
				if show(part, i):
					count += 1
	for part: MultiMeshInstance3D in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mesh := part.multimesh.mesh if part.multimesh else null
		if mesh and not part.material_override:
			for i in mesh.get_surface_count():
				var paint := _over(mesh.surface_get_material(i) as BaseMaterial3D) if kept(mesh, i) else null
				if paint:                   # copies have no paint of their own to change, only their mesh has
					RenderingServer.mesh_surface_set_material(mesh.get_rid(), i, paint.get_rid())
					count += 1
	print("PC STUFF %d paints" % count)


# Hands the renderer the paint with the grain in place of the plain one.
static func show(part: MeshInstance3D, surface: int) -> bool:
	if not kept(part.mesh, surface):
		return false
	var paint := _over(part.get_active_material(surface) as BaseMaterial3D)
	if paint:
		RenderingServer.instance_set_surface_override_material(part.get_instance(), surface, paint.get_rid())
	return paint != null


# For a mesh made in code: all of it is this stuff, as "oak" or "oak/y" (the grain runs along its own y). Call it
# when the part has its mesh and its paint.
static func whole(part: MeshInstance3D, stuff: String) -> void:
	if not on():
		return
	part.mesh = Soft.of(part.mesh, part.get_active_material(0))
	var number := kind(stuff.get_slice("/", 0))
	var way := maxi("xyz".find(stuff.get_slice("/", 1)), 0) if "/" in stuff else 0
	if part.material_override:
		var paint := _over(part.material_override as BaseMaterial3D)
		if paint:
			paint.set_shader_parameter("whole", number)
			paint.set_shader_parameter("turned", way)
			RenderingServer.instance_geometry_set_material_override(part.get_instance(), paint.get_rid())
		return
	# Other parts of the room wear these paints too, and the room may be drawn as one mesh: so the corners say it.
	var mesh := ArrayMesh.new()
	var worn: Array[Material] = []
	for i in part.mesh.get_surface_count():
		var arrays := part.mesh.surface_get_arrays(i)
		var own := PackedFloat32Array()
		mark(own, arrays[Mesh.ARRAY_VERTEX], 0, arrays[Mesh.ARRAY_VERTEX].size(), number, Basis.IDENTITY, Basis.IDENTITY[way], Vector3.ZERO, true)
		arrays[Mesh.ARRAY_CUSTOM0] = own
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		if part.mesh is ArrayMesh:
			mesh.surface_set_name(i, part.mesh.surface_get_name(i))
		mesh.surface_set_material(i, part.mesh.surface_get_material(i))
		worn.append(part.get_surface_override_material(i))
	part.mesh = mesh
	for i in worn.size():
		part.set_surface_override_material(i, worn[i])


# For shapes made in code out of painted corners (town/exteriors/batch.gd, town/streetscape/mesh_builder.gd).
# `made` says what every colour is painted on: {OAK: "oak", BRASS: "brass"}. A darker or a lighter shade of one
# of them counts as that colour. Answers the word, "" for a colour that is not in it.
static func find(made: Dictionary, colour: Color) -> String:
	var c := Vector3(colour.r, colour.g, colour.b)
	for exact: bool in [true, false]:
		for known: Color in made:
			var k := Vector3(known.r, known.g, known.b)
			if c.is_equal_approx(k) if exact else _shade(c, k) or _shade(Vector3.ONE - c, Vector3.ONE - k):
				return made[known]
	return ""


static func _shade(c: Vector3, of: Vector3) -> bool:
	var size := c.length() / maxf(of.length(), .0001)
	return size > .15 and size < 1.1 and c.cross(of).length() < .0005 * of.length()


# The corners from `first` to `end` are one piece of a stuff. Writes where in the piece each is, as tools/stuff.py
# does for the models: metres, with `along` as x. `frame`: the axes it was made in. `middle`: what counts as its
# middle. `stays`: it is a face of something bigger, so it takes no other grain than the faces beside it.
static func mark(own: PackedFloat32Array, points: PackedVector3Array, first: int, end: int, number: float,
		frame: Basis, along: Vector3, middle: Vector3, stays: bool) -> void:
	var x := (frame * along).normalized()
	var y := frame * Vector3(along.z, along.x, along.y)    # the next axis, so a box's faces stay square to all three
	y -= x * x.dot(y)
	if y.length_squared() < 1e-9 * frame.x.length_squared():
		y = x.cross(Vector3.UP if absf(x.y) < .9 else Vector3.RIGHT)
	y = y.normalized()
	var board := _numbers[int(number) * 16 + 13]
	var low := 0.0
	if board:                    # separate boards lie side by side the wide way
		var from := Vector2.INF
		var to := -Vector2.INF
		for p in points.slice(first, end):
			var at := Vector2(y.dot(p), x.cross(y).dot(p))
			from = from.min(at)
			to = to.max(at)
		low = from.x
		if to.y - from.y > to.x - from.x:
			y = x.cross(y)
			low = from.y
	var lay := Transform3D(Basis(x, y, x.cross(y)).transposed(), Vector3.ZERO)
	var w := number + .5
	if not stays:
		var dice := hash(middle)
		lay.origin = Vector3(dice % 97, dice / 97 % 89, dice / 8633 % 83) * .031
		w = number + .02 + .96 * (dice % 1021) / 1020.0
		if board:                # and the first one is whole
			lay.origin.y = board * (dice % 97) + y.dot(middle) - low
	lay.origin -= lay.basis * middle
	own.resize(end * 4)          # whatever came before and is nothing special reads as zeros
	var i := first * 4
	for p in lay * points.slice(first, end):
		own[i] = p.x
		own[i + 1] = p.y
		own[i + 2] = p.z
		own[i + 3] = w
		i += 4


# When a paint gets another colour during play: the grain follows.
static func follow(plain: BaseMaterial3D, colour: Color) -> void:
	if plain.has_meta("stuff"):
		plain.get_meta("stuff").set_shader_parameter("colour", colour)


# After a part gets a copy of its paint (scorched, soaked): the copy gets a grain of its own.
static func again(part: MeshInstance3D, surface: int) -> void:
	var plain := part.get_surface_override_material(surface) as BaseMaterial3D
	if plain and plain.has_meta("stuff"):
		plain.remove_meta("stuff")
		show(part, surface)


# The same for a part that wears one paint all over (whole(), above). Call it too when the old paint comes back.
static func again_whole(part: MeshInstance3D, copy := true) -> void:
	var plain := part.material_override as BaseMaterial3D
	if plain and plain.has_meta("stuff"):
		if copy:
			plain.set_meta("stuff", plain.get_meta("stuff").duplicate())
		RenderingServer.instance_geometry_set_material_override(part.get_instance(), plain.get_meta("stuff").get_rid())


static func _over(plain: BaseMaterial3D) -> ShaderMaterial:
	if plain == null or plain.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or plain.emission_enabled \
			or plain.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
		return null
	if plain.has_meta("stuff"):
		return plain.get_meta("stuff")
	var paint := ShaderMaterial.new()
	paint.shader = CLOSED if plain.cull_mode == BaseMaterial3D.CULL_BACK else OPEN
	give(paint)
	paint.set_shader_parameter("colour", plain.get_meta("lit", plain.albedo_color))
	paint.set_shader_parameter("tint", Color.WHITE)
	paint.set_shader_parameter("corners", 0 if not plain.vertex_color_use_as_albedo else 2 if plain.vertex_color_is_srgb else 1)
	if plain.albedo_texture:
		paint.set_shader_parameter("pictured", 1)
		paint.set_shader_parameter("picture", plain.albedo_texture)
		if plain.albedo_texture.get_width() <= 64:
			paint.set_shader_parameter("swatches", float(plain.albedo_texture.get_width()))
	plain.set_meta("stuff", paint)    # and keeps it alive
	return paint
