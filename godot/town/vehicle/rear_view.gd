# The three mirrors of the family car you sit in, on the PC look. A small camera looks back for each of them, from where
# the mirror has your eye: as far behind the glass as you are before it. The shader (rear_view.gdshader) lays its picture
# on the glass, for each eye along its own way, as something flat and far away. So left and right are swapped by
# themselves, both eyes agree, and the picture keeps still when you move your head between two of them.
#
# One picture a frame at the most, and in turns, of those you can see. On Medium every second frame, on Low none.
# Nobody in such a car: no picture and no work, and what you see is the still glass of the car itself.
extends Node3D

const SHADER := preload("res://town/vehicle/rear_view.gdshader")
const Cues := preload("res://town/opening/cues.gd")
# Where the glass is in the car (its front in pc_shapes/cabins.gd), its size and the radius of its corners. What the driver
# sees in the middle of it: no real one is square to the car as its shell is here, so the way it is turned is only in what
# it shows. How many times as much it shows as a flat glass would, as those at the doors do. And its picture, in pixels.
const GLASSES := [
	{at = Vector3(0, 1.153, -.4368), size = Vector2(.224, .060), corner = .027, shows = Vector3(0, -.03, 1), wide = 1.15, pixels = Vector2i(640, 176)},
	{at = Vector3(-.975, .900, -.6217), size = Vector2(.139, .078), corner = .0355, shows = Vector3(-.075, -.025, 1), wide = 1.7, pixels = Vector2i(384, 216)},
	{at = Vector3(.975, .900, -.6217), size = Vector2(.139, .078), corner = .0355, shows = Vector3(.06, -.02, 1), wide = 2.6, pixels = Vector2i(384, 216)},
]
const REACH := 12.0       # metres: so far behind the glass the picture seems to be. rear_view.gdshader has it, too
const NEAR := .05         # metres behind the middle of the glass, where its picture begins: past its shell
const IN_VIEW := .47      # the cosine from the middle of your view to a glass that you may see
const EYES := .034        # metres from the middle of your head to an eye,
const STIRS := .008       # and what a head moves until the next picture
const EVERY := {"high": 1, "medium": 2, "low": 0}      # frames to a picture. None on Low
const SIZE := {"high": 1.0, "medium": .7, "low": .7}
# What the hour and the weather change in the air of the town.
const AIR: Array[StringName] = [&"fog_light_color", &"fog_light_energy", &"fog_density", &"ambient_light_energy", &"ambient_light_color"]
const SUN: Array[StringName] = [&"visible", &"light_color", &"light_energy", &"light_cull_mask", &"global_transform"]
# Seen by your own eyes only: this layer is in every camera's mask but these three.
const OWN_EYES := Cues.CABIN
# What a mirror leaves out, because in there it is too small to miss: a third of all the triangles behind you, and they are
# what a picture costs, not its pixels. This it never shows,
const TOO_SMALL: Array[String] = ["Sparrows", "Wares *", "Instruments and fittings", "Street signs", "drift *", "daisy *"]
# and this only up to so many metres, by whole blocks,
const SMALL_FAR_OFF := {"Trim *": 95.0, "Yard props": 95.0, "StreetscapeBatch": 125.0, "Fences and beds": 125.0}
const SLACK := 10.0       # and so much further, once it is there

var taken := PackedInt32Array([0, 0, 0])       # the frame of each one's last picture
var _app: Node
var _car: Node3D
var _every := 1
var _apart := STIRS                 # metres from the middle of your head that a picture must still be good for
var _frame := 0
var _air := Environment.new()
var _sun := DirectionalLight3D.new()
var _glasses: Array[MeshInstance3D] = []
var _paints: Array[ShaderMaterial] = []
var _pictures: Array[SubViewport] = []
var _lenses: Array[Camera3D] = []
var _tilts := PackedVector3Array()     # which way each glass is turned,
var _rounds := PackedFloat32Array()    # and how much more so for each metre from its middle
var _blocks: Array[VisualInstance3D] = []      # of SMALL_FAR_OFF,
var _middles := PackedVector3Array()   # where,
var _ends := PackedFloat32Array()      # and up to where


# When the town stands and has its light.
func setup(app: Node, eye: Vector3) -> void:
	_app = app
	process_priority = 100               # after the car, your head and the weather
	if get_viewport().use_xr:
		_apart += EYES
	set_process(false)
	_air = app._env.duplicate()
	_air.ssao_enabled = false
	_air.glow_enabled = false
	_air.adjustment_enabled = false      # all this is done once, when your own picture is finished
	_air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_air.tonemap_exposure = 1.0
	# The sun's shadow maps are drawn anew for each camera, and a picture would cost a third more. So the mirrors have a sun
	# of their own without any, on a layer that your eyes leave out.
	app.sun.layers = OWN_EYES
	_sun.name = "Sun in the mirrors"
	_sun.layers = House.YARD_SURFACE
	_sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(_sun)
	for title in TOO_SMALL:
		for thing: VisualInstance3D in app.find_children(title, "GeometryInstance3D", true, false):
			thing.layers = OWN_EYES
	for title: String in SMALL_FAR_OFF:
		for thing: VisualInstance3D in app.find_children(title, "GeometryInstance3D", true, false):
			if thing.layers == 1:
				_blocks.append(thing)
				_middles.append(thing.global_transform * thing.get_aabb().get_center())
				_ends.append(SMALL_FAR_OFF[title])
	for row: Dictionary in GLASSES:
		var way: Vector3 = row.at - eye
		_tilts.append((row.shows.normalized() - way.normalized()).normalized())
		_rounds.append((row.wide - 1.0) / (2.0 * way.length()))
		_make(row)
	_same_air()
	_prime()


func _make(row: Dictionary) -> void:
	var picture := SubViewport.new()
	picture.size = row.pixels
	picture.msaa_3d = get_viewport().msaa_3d
	picture.use_hdr_2d = true            # lamps stay as bright as they are, and glow in your own picture
	picture.positional_shadow_atlas_size = 0
	picture.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(picture)
	var lens := Camera3D.new()
	lens.environment = _air
	lens.far = 1700.0
	lens.cull_mask = 0xFFFFF & ~(RoomView.PARKED | OWN_EYES)
	picture.add_child(lens)
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter("picture", picture.get_texture())
	paint.set_shader_parameter("tilt", _tilts[-1])
	paint.set_shader_parameter("rounded", _rounds[-1])
	var glass := MeshInstance3D.new()
	glass.name = "live mirror"
	glass.set_meta(&"no_ink", true)
	glass.mesh = _cut(row.size, row.corner)
	glass.material_override = paint
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.hide()
	add_child(glass)
	_pictures.append(picture)
	_lenses.append(lens)
	_paints.append(paint)
	_glasses.append(glass)


# A pane with round corners, facing +z.
func _cut(size: Vector2, corner: float) -> ArrayMesh:
	var points := PackedVector3Array()
	for i in 4:
		var middle := (size * .5 - Vector2.ONE * corner) * Vector2(1 if i in [0, 3] else -1, 1 if i < 2 else -1)
		for k in 7:
			var p := middle + Vector2.from_angle((i + k / 6.0) * PI / 2) * corner
			points.append(Vector3(p.x, p.y, 0))
	var order := PackedInt32Array()
	for i in range(2, points.size()):
		order.append_array([0, i, i - 1])
	var lists := []
	lists.resize(Mesh.ARRAY_MAX)
	lists[Mesh.ARRAY_VERTEX] = points
	lists[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lists)
	return mesh


# The first picture of a camera without a second eye makes the engine prepare much. Once at load, along the street.
func _prime() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_lenses[0].look_at_from_position(Vector3(26, 1.1, 15), Vector3(-26, .8, 15))
	_pictures[0].render_target_update_mode = SubViewport.UPDATE_ONCE


# Settings, "Picture detail" (picture_detail.gd).
func use(step: String) -> void:
	_every = EVERY[step]
	for i in GLASSES.size():
		_pictures[i].size = Vector2i(GLASSES[i].pixels * SIZE[step])
	if _car:
		sit(_car)


func sit(car: Node3D) -> void:
	_car = car
	for glass in _glasses:
		glass.hide()                     # until it has a picture of this car
	set_process(_every > 0)
	if _every == 0:
		return
	var sides := {}
	for door in car._one.doors:
		if not "rear" in String(door.part.name):
			sides["left" if String(door.part.name).ends_with("left") else "right"] = door.part.find_child("wagon inner door trim*", false, false)
	for i in GLASSES.size():
		_glasses[i].reparent([car.prop, sides.left, sides.right][i], false)
		_glasses[i].position = GLASSES[i].at       # a door's lining has the car's own measures
		_glasses[i].rotation = Vector3.ZERO


func leave() -> void:
	_car = null
	set_process(false)
	for glass in _glasses:
		glass.hide()
		glass.reparent(self, false)


func _process(_dt: float) -> void:
	_frame += 1
	_look_far()
	if _frame % _every:
		return
	var eye := get_viewport().get_camera_3d()
	var next := -1
	for i in _glasses.size():
		if (next < 0 or taken[i] < taken[next]) and in_view(i, eye):
			next = i
	if next >= 0:
		taken[next] = _frame
		_same_air()
		_take(next, eye)


# One block in each frame. That is all of them in two seconds.
func _look_far() -> void:
	if _blocks:
		var i := _frame % _blocks.size()
		var far := _middles[i].distance_to(_car.global_position)
		if far < _ends[i]:
			_blocks[i].layers = 1
		elif far > _ends[i] + SLACK:
			_blocks[i].layers = OWN_EYES


func in_view(i: int, eye: Camera3D) -> bool:
	return -eye.global_basis.z.dot(eye.global_position.direction_to(_glasses[i].global_position)) > IN_VIEW


func _same_air() -> void:
	for what in AIR:
		var now: Variant = _app._env.get(what)
		if _air.get(what) != now:
			_air.set(what, now)
	for what in SUN:
		var now: Variant = _app.sun.get(what)
		if _sun.get(what) != now:
			_sun.set(what, now)


func _take(i: int, eye: Camera3D) -> void:
	var here := _glasses[i].global_transform
	var tilt := _tilts[i]
	var bend := _rounds[i]
	var from := here.affine_inverse() * eye.global_position
	var lens := _lenses[i]
	# In a round glass everything is smaller, and so your eye behind it is nearer.
	var behind := from.bounce(tilt) / (1.0 + 2.0 * bend * from.length())
	var to := Transform3D(Basis(), behind).looking_at(Vector3.ZERO)
	# As wide as both eyes need it, from corner to corner.
	var aside: Vector3 = here.basis.inverse() * eye.global_basis.x * _apart
	var into := to.affine_inverse()
	var most := Vector2.ZERO
	var half: Vector2 = GLASSES[i].size * .5
	for x: float in [-half.x, half.x]:
		for y: float in [-half.y, half.y]:
			var corner := Vector3(x, y, 0)
			for one: Vector3 in [from - aside, from + aside]:
				var p := into * (corner + (corner - one).normalized().bounce((tilt + bend * corner).normalized()) * REACH)
				most = most.max(Vector2(absf(p.x), absf(p.y)) / -p.z)
	var size := Vector2(_pictures[i].size)
	lens.set_perspective(rad_to_deg(2.0 * atan(maxf(most.y, most.x * size.y / size.x))), behind.length() + NEAR, lens.far)
	lens.global_transform = here * to
	_paints[i].set_shader_parameter("shot", lens.get_camera_projection() * Projection(into))
	_pictures[i].render_target_update_mode = SubViewport.UPDATE_ONCE
	_glasses[i].show()
