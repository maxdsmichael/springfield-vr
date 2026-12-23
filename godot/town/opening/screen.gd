extends Node3D
## The opening in a headset: a picture house under the night sky. The film never moves your view. Its
## camera draws the town once, for one flat picture, at the film's own rate. Your eyes draw only this
## layer: the screen, its controls, the ground and the sky, at the headset's full rate.

const LAYER := 1 << 18
const WIDTH := 4.4       # 60 degrees across from AWAY: close to the picture's own sharpness in the headset
const AWAY := 3.8        # metres. Far enough for eyes to rest on
const PICTURE := Vector2i(1600, 900)
const BAR_PIXEL := 3.2 / 1510   # metres
const Bar := preload("res://town/opening/bar.gd")
const Drive := preload("res://town/opening/drive.gd")
var picture: SubViewport
var bar := Bar.new()
var picker := preload("res://town/seasons/picker.gd").new()
var _choices := SubViewport.new()
var _panel: MeshInstance3D
var _surface: SubViewport
var _pressed: SubViewport
var _desk := SubViewport.new()
var _desk_quad: MeshInstance3D
var _night := Environment.new()
var _place: Node3D             # what stays put: the ground and the sky, under your feet
var _beam: MeshInstance3D
var _dot: MeshInstance3D
var _eye: Camera3D
var _fade: XRToolsFade
var _mask := 0
var _film_mask := 0
var _air: Environment
var _homes := {}                # what was lent to the picture -> where it belongs
var _at := Vector2(-1, -1)      # where on the bar the laser is


func setup(eye: Camera3D, sky_shader: Shader, calendar: Node, done: Callable) -> void:
	hide()
	_controls(eye, {&"pause": "A", &"seasons": "Y", &"explore": "Sticks", &"replay": "Point", &"recenter": "X", &"ride": "Point", &"skip": "B"}, calendar, done)
	_night.background_mode = Environment.BG_COLOR
	_night.background_color = Color("070a18")
	picture = SubViewport.new()
	picture.size = PICTURE
	picture.msaa_3d = Viewport.MSAA_2X
	picture.gui_disable_input = true
	picture.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(picture)
	prime_driveway(picture)
	var high := WIDTH * PICTURE.y / PICTURE.x
	_quad(self, Vector2(WIDTH + 0.17, high + 0.17), -0.02, _flat(Color("151b36")))
	_quad(self, Vector2(WIDTH + 0.05, high + 0.05), -0.01, _flat(Color("d9a441")))
	for side: float in [-1.0, 1.0]:   # the posts it stands on
		_quad(self, Vector2(0.13, 1.2), -0.03, _flat(Color("10152c"))).position += Vector3(side * WIDTH * 0.36, -high * 0.5 - 0.6, 0)
	var film := _flat(Color.WHITE)
	film.albedo_texture = picture.get_texture()
	_quad(self, Vector2(WIDTH, high), 0.0, film)
	_desk_quad.position = Vector3(0, -high * 0.5 - 0.33, 0.25)
	_desk_quad.rotation.x = -0.22
	_panel.position = Vector3(3.52, -.1, .84)
	_panel.rotation.y = -.79
	_ground(sky_shader)


# The bar, the seasons beside it and the laser that works them. The ride has the same.
func _controls(eye: Camera3D, keys: Dictionary, calendar: Node, done: Callable) -> void:
	_eye = eye
	_fade = eye.get_node("Fade")
	bar.position = Vector2(10, 8)
	_desk.add_child(bar)
	bar.setup(keys)
	_desk.size = Vector2i(bar.size) + Vector2i(20, 24)   # room for the ink shadow and the swell of a button
	_desk.transparent_bg = true
	_desk.disable_3d = true
	_desk.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_desk)
	var controls := _flat(Color.WHITE)
	controls.albedo_texture = _desk.get_texture()
	controls.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_desk_quad = _quad(self, Vector2(_desk.size) * BAR_PIXEL, 0.0, controls)
	_desk_quad.hide()   # nothing is drawn on it yet
	_choices.transparent_bg = true
	_choices.disable_3d = true
	_choices.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_choices)
	picker.setup(calendar, false, done)
	_choices.size = Vector2i(picker.custom_minimum_size) + Vector2i(24, 32)
	_choices.add_child(picker)
	picker.position = Vector2(12, 12)
	var paint := _flat(Color.WHITE)
	paint.albedo_texture = _choices.get_texture()
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_panel = _quad(self, Vector2(2.75, 2.75 * _choices.size.y / _choices.size.x), 0.0, paint)
	_panel.hide()
	_beam = _quad(self, Vector2(0.006, 1.0), 0.0, _flat(Menu.YELLOW))
	_beam.top_level = true
	var spot := _flat(Menu.INK)
	_dot = _quad(self, Vector2(0.026, 0.026), 0.004, spot)
	_dot.mesh = SphereMesh.new()
	_dot.mesh.radius = 0.011
	_dot.mesh.height = 0.022
	_dot.mesh.material = spot


func _flat(tint: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = tint
	return paint


func _quad(parent: Node3D, extent: Vector2, z: float, paint: Material) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = extent
	mesh.material = paint
	return _mesh(parent, mesh, Vector3(0, 0, z))


func _mesh(parent: Node3D, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = at
	item.layers = LAYER
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.set_meta(&"no_ink", true)
	parent.add_child(item)
	return item


# A still horizon and ground give the eye something steady while the film moves.
func _ground(sky_shader: Shader) -> void:
	_place = Node3D.new()
	add_child(_place)
	_place.top_level = true
	var sky := ShaderMaterial.new()
	sky.shader = sky_shader
	sky.set_shader_parameter("cloud_atlas", preload("res://textures/clouds.png"))
	sky.set_shader_parameter("hour", 23.0)
	sky.set_shader_parameter("overcast", 0.0)
	var dome := SphereMesh.new()
	dome.radius = 300
	dome.height = 600
	dome.material = sky
	_mesh(_place, dome, Vector3.ZERO)
	var light := Gradient.new()   # the screen's glow on the grass
	light.colors = PackedColorArray([Color("45608f"), Color("24355c"), Color("0c1228")])
	light.offsets = PackedFloat32Array([0.0, 0.016, 0.06])
	var glow := GradientTexture2D.new()
	glow.gradient = light
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.width = 512
	glow.height = 512
	var grass := _flat(Color.WHITE)
	grass.albedo_texture = glow
	var lawn := PlaneMesh.new()
	lawn.size = Vector2(560, 560)
	lawn.material = grass
	_mesh(_place, lawn, Vector3.ZERO)


# Desktop never builds the cinema and can use a different MSAA setting.
# Render a small copy at its own aspect and detail level, without borrowing
# the player's camera or keeping a second view alive during play.
static func prime_desktop(parent: Node) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var window := parent.get_viewport()
	var size := window.get_visible_rect().size
	var scale := minf(1.0, 360.0 / maxf(1.0, size.y))
	var preview := SubViewport.new()
	preview.size = Vector2i((size * scale).round()).maxi(2)
	preview.msaa_3d = window.msaa_3d
	preview.mesh_lod_threshold = window.mesh_lod_threshold * scale
	parent.add_child(preview)
	prime_driveway(preview)
	RenderingServer.frame_post_draw.connect(preview.queue_free, CONNECT_ONE_SHOT)


# The first sight of the garage needs its own shadow and material pipelines.
# Draw once at load, including parked geometry. Leave the shutter in place.
static func prime_driveway(target: SubViewport) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var lens := Camera3D.new()
	lens.near = .035
	lens.far = 1700.
	lens.fov = Drive.DRIVEWAY_FOV
	lens.cull_mask = (lens.cull_mask | RoomView.PARKED) & ~LAYER
	target.add_child(lens)
	lens.look_at_from_position(Drive.DRIVEWAY_EYE, Drive.DRIVEWAY_AIM)
	target.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.frame_post_draw.connect(lens.queue_free, CONNECT_ONE_SHOT)


# lend: the film's camera and the black that lies over its title.
func open(film_camera: Camera3D, lend: Array[Node]) -> void:
	for item: Node in lend:
		_homes[item] = item.get_parent()
		item.reparent(picture, false)
	_film_mask = film_camera.cull_mask
	film_camera.cull_mask &= ~(LAYER | _fade.layers)
	film_camera.make_current()
	recenter()
	show_bar(false)
	_mask = _eye.cull_mask
	_air = _eye.environment
	_eye.environment = _night
	_eye.cull_mask = LAYER | _fade.layers
	show()


func _let_go() -> void:
	show_picker(false)
	_dot.hide()
	_surface = null
	_pressed = null
	_at = Vector2(-1, -1)
	hide()


func close() -> void:
	_let_go()
	picture.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_eye.cull_mask = _mask
	_eye.environment = _air
	picture.get_camera_3d().cull_mask = _film_mask
	for item: Node in _homes:
		item.reparent(_homes[item], false)
	_homes.clear()
	_eye.make_current()   # the film's camera would stay in charge


# In front of you, wherever you look, but never tilted: the horizon stays level.
func recenter() -> void:
	var ahead := (-_eye.global_basis.z).slide(Vector3.UP)
	if ahead.length() < 0.1:   # looking straight up or down
		ahead = _eye.global_basis.y.slide(Vector3.UP)
	ahead = ahead.normalized()
	global_position = _eye.global_position + ahead * AWAY + Vector3.UP * 0.12
	look_at(global_position - ahead, Vector3.UP, true)
	_place.global_position = _eye.global_position + ahead * AWAY - Vector3.UP * 1.75


# The ride moves you here. This screen stays where it is.
func follow(_frame: float) -> void:
	pass


# The season, the hour or the weather is another one now.
func weathered() -> void:
	pass


func draw_frame() -> void:
	picture.render_target_update_mode = SubViewport.UPDATE_ONCE


func fade(level: float) -> void:
	_fade.set_fade_level(self, Color(0, 0, 0, level))


func show_bar(on: bool) -> void:
	_desk_quad.visible = on
	if not on:
		_beam.hide()
		_dot.hide()


func draw_bar() -> void:
	_desk.render_target_update_mode = SubViewport.UPDATE_ONCE


func show_picker(on: bool) -> void:
	_panel.visible = on
	if on:
		draw_picker()


func draw_picker() -> void:
	_choices.render_target_update_mode = SubViewport.UPDATE_ONCE


# The laser, worked out here: physics rests with the town. True while it is where the controls are, seen
# or not. A hand at rest often points at the film, so that alone brings nothing up.
func point(ray: Transform3D) -> bool:
	var from := ray.origin
	var way := -ray.basis.z.normalized()
	var face := _desk_quad
	var surface := _desk
	if _panel.visible and _inside(_panel, from, way):
		face = _panel
		surface = _choices
	var over: Variant = _hit(face, from, way)
	var at := Vector2(-1, -1)
	var stop := AWAY
	if over != null:
		var extent: Vector2 = (face.mesh as QuadMesh).size
		var share := Vector2(over.x / extent.x + 0.5, 0.5 - over.y / extent.y)
		if Rect2(0, 0, 1, 1).has_point(share):
			at = share * Vector2(surface.size)
			_dot.global_position = face.to_global(Vector3(over.x, over.y, 0.004))
			stop = from.distance_to(face.to_global(over))
	_dot.visible = at.x >= 0.0
	var middle := from + way * stop * 0.5
	var side := way.cross(_eye.global_position - middle)   # the ribbon turns its face to the eye
	_beam.visible = _desk_quad.visible and side.length() > 0.001
	if _beam.visible:
		side = side.normalized()
		_beam.global_transform = Transform3D(Basis(side, way * stop, side.cross(way)), middle)
	if surface != _surface or at != _at:
		if _surface and surface != _surface:
			var leave := InputEventMouseMotion.new()
			leave.position = Vector2(-1, -1)
			leave.global_position = leave.position
			_surface.push_input(leave, true)
			_surface.render_target_update_mode = SubViewport.UPDATE_ONCE
		_surface = surface
		var move := InputEventMouseMotion.new()
		move.position = at
		move.global_position = at
		move.relative = at - _at
		_at = at
		surface.push_input(move, true)
		surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	return at.x >= 0.0


func press(down: bool) -> void:
	if down:
		if _at.x < 0.0 or not _desk_quad.visible:
			return
		_pressed = _surface
	if not _pressed:
		return
	var target := _pressed
	if not down:
		_pressed = null
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = down
	click.position = _at if target == _surface else Vector2(-1, -1)
	click.global_position = click.position
	target.push_input(click, true)
	target.render_target_update_mode = SubViewport.UPDATE_ONCE


func _inside(face: MeshInstance3D, from: Vector3, way: Vector3) -> bool:
	var over: Variant = _hit(face, from, way)
	var extent: Vector2 = (face.mesh as QuadMesh).size * .5
	return over != null and absf(over.x) <= extent.x and absf(over.y) <= extent.y


# Where a ray meets a node's own flat face, in that node's measure. Null when it points away.
func _hit(face: Node3D, from: Vector3, way: Vector3) -> Variant:
	var there := face.global_transform.affine_inverse()
	var start := there * from
	var aim := there.basis * way
	if start.z <= 0.0 or aim.z >= -0.0001:
		return null
	return start - aim * (start.z / aim.z)
