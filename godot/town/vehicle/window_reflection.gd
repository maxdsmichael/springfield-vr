extends Node
## One transparent portrait shared by the nearest car's windows. Each eye
## projects it through the actual glass. The portrait never draws the town.

const Mirror := preload("res://behaviours/mirror.gd")
const GLASS := preload("res://shaders/car_glass_dirt.gdshader")
const SPAN := 1.50
const PERIOD := 1.0 / 18.0

var _town: Node
var _window: Dictionary[MeshInstance3D, Array] = {}
var _doors: Dictionary[MeshInstance3D, Transform3D] = {}
var _nearest: MeshInstance3D
var _view: SubViewport
var _camera: Camera3D
var _head: Node3D
var _torso: Node3D
var _arms: Node3D
var _copies: Dictionary[MeshInstance3D, MeshInstance3D] = {}
var _gifts: Dictionary[Carried, MeshInstance3D] = {}
var _hems: Dictionary[MeshInstance3D, float] = {}
var _paint := StandardMaterial3D.new()
var _next := 0.0
var _plane := Vector4.ZERO


func setup(town: Node, parcels: Array) -> void:
	set_process(false)
	_town = town
	for car: Node3D in town.family:
		var body: MeshInstance3D = car.prop
		var panes: Array[ShaderMaterial] = []
		for panel: MeshInstance3D in [body] + body.find_children("moving car *", "MeshInstance3D", false, false):
			for i: int in panel.get_meta("glass_surfaces", []):
				var glass := panel.get_active_material(i) as ShaderMaterial
				if glass and glass.shader == Stuff.version(GLASS):
					panes.append(glass)
					if panel.name.begins_with("moving car door"):
						_measure(panel, i)
		if not panes.is_empty():
			_window[body] = panes
	if _window.is_empty():
		return
	for mirror: Node in get_tree().get_nodes_in_group(Mirror.GROUP):
		if mirror.app == town and mirror.glass_mesh:
			_build(mirror, parcels)
			return


func _build(mirror: Node, parcels: Array) -> void:
	_view = SubViewport.new()
	_view.world_3d = World3D.new()
	_view.size = Vector2i(256, 256)
	_view.transparent_bg = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.positional_shadow_atlas_size = 0
	_view.gui_disable_input = true
	add_child(_view)
	_camera = Camera3D.new()
	_view.add_child(_camera)
	for car: MeshInstance3D in _window:
		for glass: ShaderMaterial in _window[car]:
			glass.set_shader_parameter("player_picture", _view.get_texture())

	# Borrow meshes and paint from one mirror, including the optional local
	# head. The mirror stays asleep. No room props, outlines or collision.
	_head = mirror._refl_head
	_torso = mirror._refl_torso
	for child: Node in _head.get_children() + _torso.get_children():
		var source := child as MeshInstance3D
		if source:
			var dye := source.material_override.duplicate() as ShaderMaterial
			dye.next_pass = null
			dye.set_shader_parameter("portrait", true)
			_copies[source] = _copy(source, dye)
			if source.get_parent() == _torso:
				_hems[source] = (source.transform * source.get_aabb()).position.y
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.albedo_color = Player.HAND_COLOR
	for pair: Dictionary in mirror._refl_hands:
		_hand(pair.source, pair.controller, skin)
		var fingers := Hands.fingers(pair.controller)
		if fingers and fingers.mitten:
			var wool := _paint.duplicate() as StandardMaterial3D
			wool.albedo_texture = fingers.mitten.get_active_material(0).albedo_texture
			_hand(fingers.mitten, pair.controller, wool)
		var wrist := Hands.collision_hand(pair.controller)
		if wrist and wrist.has_node("Santa cuff"):
			var cuff := wrist.get_node("Santa cuff") as MeshInstance3D
			_copies[cuff] = _copy(cuff, _paint)
	_arms = _town.player.get_node_or_null("Santa sleeves")
	if _arms:
		for sleeve: MeshInstance3D in _arms.get_children():
			_copies[sleeve] = _copy(sleeve, _paint)
	for stop: Node in parcels:
		_gifts[stop.gift] = _copy(stop.gift.looks, _paint)

	# Looking up two parked cars five times a second is enough to wake the
	# portrait. Only then do we sample the pose, after the sleeves settle.
	process_priority = 2
	var scan := Timer.new()
	scan.wait_time = .2
	scan.timeout.connect(_look)
	add_child(scan)
	scan.start()


func _copy(source: MeshInstance3D, paint: Material) -> MeshInstance3D:
	var copy := MeshInstance3D.new()
	copy.mesh = source.mesh
	copy.material_override = paint
	copy.set_meta("no_ink", true)
	copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	copy.hide()
	_view.add_child(copy)
	return copy


func _hand(source: MeshInstance3D, controller: XRController3D, paint: Material) -> void:
	var copy := _copy(source, paint)
	_copies[source] = copy
	copy.skin = source.skin
	copy.skeleton = copy.get_path_to(Hands.skeleton(controller))
	source.tree_exiting.connect(_detach.bind(copy), CONNECT_ONE_SHOT)


func _detach(copy: MeshInstance3D) -> void:
	if is_instance_valid(copy) and copy.is_inside_tree():
		copy.skeleton = NodePath()
		copy.skin = null


# Use the broad face of each pane, ignoring the thin bevel around it.
# Store this in the moving leaf's frame, once when fitting the car.
func _measure(panel: MeshInstance3D, surface: int) -> void:
	var arrays := panel.mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if points.is_empty():
		return
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var bounds := AABB(points[0], Vector3.ZERO)
	for p in points:
		bounds = bounds.expand(p)
	var face := Vector3.ZERO
	var count := indices.size() if indices else points.size()
	for i in range(0, count - 2, 3):
		var a := points[indices[i] if indices else i]
		var b := points[indices[i+1] if indices else i+1]
		var c := points[indices[i+2] if indices else i+2]
		var normal := (b-a).cross(c-a)
		if normal.length_squared() > face.length_squared():
			face = normal
	if face.length_squared() > .000001 and absf(face.normalized().y) < .95:
		_doors[panel] = Transform3D(Basis.looking_at(face.normalized()), bounds.get_center())


# Each eye still traces its own ray through the glass. Draw the one shared
# portrait from the other side of the nearest door, so a hand down on the
# handle appears below the window rather than floating in front of the belt.
# The off-centre frustum keeps the same picture plane as the glass shader.
func _project(eye: Vector3, local: Transform3D) -> bool:
	var camera := Vector3(0,0,3.)
	var best := INF
	for door: MeshInstance3D in _doors:
		if door.get_parent() != _nearest:
			continue
		var pane := door.global_transform * _doors[door]
		var delta := eye - pane.origin
		if delta.length_squared() >= best:
			continue
		var normal := pane.basis.z.normalized()
		var behind := local * (eye - 2. * normal * normal.dot(delta))
		if behind.z < .12:
			continue
		var side := absf(delta.dot(pane.basis.x.normalized()))
		behind.z = maxf(1.05, behind.z)
		camera = behind.lerp(Vector3(0,0,3.), smoothstep(.52,.95,side))
		best = delta.length_squared()
	if _camera.position.is_equal_approx(camera):
		return false
	_camera.position = camera
	var near := .03
	_camera.set_frustum(SPAN * near / camera.z, -Vector2(camera.x, camera.y) * near / camera.z, near, 8.)
	return true


# Use the nearest part of the cabin so a walk past the centre pillar
# doesn't turn the portrait first one way, then the other.
static func _towards(body: MeshInstance3D, eye: Vector3) -> Vector3:
	var at := body.to_local(eye)
	var near := Vector3(clampf(at.x, -.70, .70), at.y, clampf(at.z, -.74, 1.14))
	var to := body.global_basis * (near - at)
	to.y = 0.
	return to


func _look() -> void:
	var closest: MeshInstance3D
	var eye: Transform3D = _town.head.global_transform
	var best := 2.48
	if not _town.opening.active and not _town.player.seated and get_viewport().get_camera_3d() == _town.head:
		for body: MeshInstance3D in _window:
			if not body.is_visible_in_tree() or absf(body.to_local(eye.origin).y - 1.1) > 1.3:
				continue
			var to := _towards(body, eye.origin)
			var d := to.length()
			if d > .08 and d < best and -eye.basis.z.dot(to) > -.15:
				best = d - (.2 if body == _nearest else 0.)
				closest = body
	if _nearest == closest:
		return
	if _nearest:
		_publish(Vector4.ZERO)
	_nearest = closest
	_next = 0.
	set_process(_nearest != null)
	if not _nearest:
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _publish(plane: Vector4) -> void:
	if _plane.is_equal_approx(plane):
		return
	_plane = plane
	for glass: ShaderMaterial in _window[_nearest]:
		glass.set_shader_parameter("player_plane", plane)


func _process(dt: float) -> void:
	_next -= dt
	if _next > 0.:
		return
	_next = maxf(0., _next + PERIOD)
	var eye: Transform3D = _town.head.global_transform
	var to := _towards(_nearest, eye.origin)
	if to.length_squared() < .0064 or _town.player.seated or _town.opening.active:
		_look()
		return
	to = to.normalized()
	var head := Mirror.head_pose(eye)
	var torso := Mirror.torso_pose(head)
	# Put the bottom of the shirt or coat in the soft lower edge of the
	# portrait. A tall player can see all the way down to it at a side window.
	var hem := 0.
	for shirt: MeshInstance3D in _hems:
		if shirt.visible:
			hem = minf(hem, _hems[shirt])
	var centre := torso.origin.y - eye.origin.y + hem + SPAN * .5
	var frame := Transform3D(Basis.looking_at(-to), eye.origin + Vector3.UP * centre)
	var local := frame.inverse()
	var changed := _project(eye.origin, local) or _plane == Vector4.ZERO
	for source: MeshInstance3D in _copies:
		var copy := _copies[source]
		var parent := source.get_parent()
		var shown := source.visible if parent == _head or parent == _torso else source.is_visible_in_tree()
		if _arms and (parent == _arms or source.name == &"Santa cuff"):
			shown = _arms.is_visible_in_tree()
		if copy.visible != shown:
			changed = true
			copy.visible = shown
		if not shown:
			continue
		var pose := source.global_transform
		if parent == _head:
			pose = head * source.transform
			if source.name == &"Santa beard" and copy.get_blend_shape_count():
				copy.set_blend_shape_value(0, clampf(head.basis.z.y / sin(.58), 0., 1.))
		elif parent == _torso:
			pose = _arms.global_transform if _arms and source.name == &"Santa coat" else torso * source.transform
		elif parent == _arms:
			var bend := source.get_blend_shape_value(0)
			if not is_equal_approx(bend, copy.get_blend_shape_value(0)):
				copy.set_blend_shape_value(0, bend)
				changed = true
		changed = _move(copy, local * pose) or changed
	for gift: Carried in _gifts:
		var box := _gifts[gift]
		if box.visible != (gift.holder != null):
			box.visible = gift.holder != null
			changed = true
		if box.visible:
			changed = _move(box, local * gift.looks.global_transform) or changed
	if changed:
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_publish(Vector4(to.x, to.z, centre, SPAN))


static func _move(copy: MeshInstance3D, pose: Transform3D) -> bool:
	if copy.transform.is_equal_approx(pose):
		return false
	copy.transform = pose
	return true
