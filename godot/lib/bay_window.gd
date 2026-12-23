# A bay has one room opening and three real lights. Its glass belongs to
# the room for lighting, and stays visible with the porch from the street.
extends RefCounted

var room: String
var opening: Node3D
var center: MeshInstance3D
var leaves: Array[Casement] = []


# Match the three points exported by the porch to the room's opening.
# Without a porch (a single-room build) the ordinary pane stays in place.
static func lights_at(surface: MeshInstance3D, markers: Array[Node3D]) -> Array[Node3D]:
	var lights: Array[Node3D] = [null, null, null]
	for marker in markers:
		var at := surface.to_local(marker.global_position)
		if absf(at.y) < .01 and absf(at.x) < surface.mesh.size.x * .5 and at.z > 0.0 and at.z < .8:
			lights[int(marker.get_meta("extras").bay_light[2])] = marker
	if lights.has(null):
		return []
	return lights


func fit(surface: MeshInstance3D, markers: Array[Node3D], owner_room: String, house: Node, paints: Array) -> void:
	room = owner_room
	center = surface
	opening = center.get_parent()
	var span: Array = markers[1].get_meta("extras").bay_light
	var size := Vector2(span[0] - .060, span[1] - .064)
	center.global_transform = markers[1].global_transform
	center.mesh.size = size
	_glaze(center, opening.global_position)
	# Move the original glass body out to the fixed picture window.
	# The space over the deep sill must be completely clear.
	for node in opening.get_children():
		if node is StaticBody3D and node.get_meta("surface", "") == "glass":
			node.global_transform = center.global_transform
			(node.get_child(0).shape as BoxShape3D).size = Vector3(size.x, size.y, .012)
	for index in [0, 2]:
		var leaf := Casement.new()
		leaf.fit(markers[index], room, opening, center.material_override, house, 1.0 if index == 0 else -1.0)
		_glaze(leaf.panes[0], opening.global_position)
		leaves.append(leaf)
		paints.append(leaf.panes[0].material_override)


static func _glaze(surface: MeshInstance3D, anchor: Vector3) -> void:
	surface.set_meta("window_pane", true)
	surface.set_meta("window_anchor", anchor)
	surface.set_meta("no_ink", true)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := surface.material_override as ShaderMaterial
	paint.set_shader_parameter("pane_center", surface.global_position)
	paint.set_shader_parameter("pane_outward", surface.global_basis.z)
	paint.set_shader_parameter("pane_size", surface.mesh.size)


class Casement extends Hinge:
	signal opening_changed

	const Trim := preload("res://lib/car_trim.gd")
	const STILE := .036
	const CLEAR := .049   # 47 mm jamb plus 2 mm running clearance
	const THROW := 42.0
	var room: String
	var panes: Array[MeshInstance3D] = []
	var width: float
	var height: float
	var free_side: float
	var _yard: String
	var _walls: SoundWalls
	var _step := 0
	var _open_gap := false
	var _last_angle := 0.0


	func fit(marker: Node3D, owner_room: String, opening: Node3D, paint: ShaderMaterial, house: Node, end: float) -> void:
		room = owner_room
		_yard = marker.get_parent().name
		_walls = house.walls
		free_side = -end
		var span: Array = marker.get_meta("extras").bay_light
		width = span[0] - 2.0 * CLEAR
		height = span[1] - .012
		var wood := Color("#704025")
		var trim := Trim.new()
		for side in [-1.0, 1.0]:
			trim.bar(Vector3(side * (width - STILE) * .5, 0, 0), Vector3(STILE, height, .038), wood)
			trim.bar(Vector3(0, side * (height - STILE) * .5, 0), Vector3(width - 2.0 * STILE, STILE, .038), wood)
		for y in [-height * .34, height * .34]:
			trim.bar(Vector3(end * (width * .5 - .011), y, .021), Vector3(.022, .074, .008), Color("#BB843F"))
			trim.bar(Vector3(end * (width * .5 + .001), y, .023), Vector3(.008, .082, .009), Color("#DC9E45"))
		part = trim.finish(opening, "west casement" if end > 0 else "east casement")
		part.global_transform = marker.global_transform
		var pane := MeshInstance3D.new()
		pane.name = "pane_surface"
		pane.mesh = QuadMesh.new()
		pane.mesh.size = Vector2(width, height) - Vector2.ONE * (2.0 * STILE - .004)
		pane.material_override = paint.duplicate()
		part.add_child(pane)
		panes.append(pane)
		var grip := Trim.new()
		# Cranked feet leave a hand's width between the grip and the
		# jamb as the free edge sweeps around the corner of the wall.
		# Beyond 45 degrees the open grip tucks behind the jamb.
		var normal := marker.global_basis.z
		var crank := .12 if absf(normal.x) > absf(normal.z) else .065
		for y in [-.058, .058]:
			grip.bar(Vector3(-end * crank, y, .049), Vector3(.02, .022, .038), Color("#95632F"))
			grip.bar(Vector3(-end * crank * .5, y, .031), Vector3(crank + .02, .018, .016), Color("#BB843F"))
			grip.bar(Vector3(0, y, .016), Vector3(.019, .018, .027), Color("#BB843F"))
		grip.bar(Vector3.ZERO, Vector3(.019, .139, .022), Color("#E6AD54"))
		var pull := grip.finish(part, "brass pull")
		pull.position = Vector3(-end * ((width - STILE) * .5 - crank), -.16, -.085)
		for piece: MeshInstance3D in [part, pull]:
			piece.set_meta("no_ink", true)
			piece.set_meta("window_pane", true)
			piece.set_meta("window_anchor", opening.global_position)
		# Hang from the corner beside the picture window. The pull is
		# at the room end, within reach even with the leaf swung out.
		part.add_child(self)
		var pivot := Vector3(end * width * .5, 0, .021)
		build(pivot, pivot + Vector3.UP * end, [0.0, THROW], house._solids)
		set_pull(pull)
		_fit_glass()
		if Settings.pc_detail:
			load("res://lib/pc_shapes/housefittings.gd").casement(part, pull, Vector2(width, height), end, crank)
		body.set_meta("surface", "glass")
		body.angular_damp = 10.0
		stay_open_within = deg_to_rad(3.0)
		opened.connect(func(): Sounds.play("slide_knock", pull.global_position, -17, .9))
		shut.connect(func(): Sounds.play("slide_shut", pull.global_position, -12))


	# The hinge starts with a box around the deepest hardware. Recess
	# the glass between the rails so fingertips and snow reach its face.
	func _fit_glass() -> void:
		var glass := body.get_child(0) as CollisionShape3D
		glass.position = Vector3.ZERO
		(glass.shape as BoxShape3D).size = Vector3(width - 2.0 * STILE, height - 2.0 * STILE, .012)
		for side in [-1.0, 1.0]:
			_frame_box(Vector3(side * (width - STILE) * .5, 0, 0), Vector3(STILE, height, .038))
			_frame_box(Vector3(0, side * (height - STILE) * .5, 0), Vector3(width - 2.0 * STILE, STILE, .038))


	func _frame_box(at: Vector3, size: Vector3) -> void:
		var frame := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		frame.shape = box
		frame.position = at
		body.add_child(frame)


	func set_angle(radians: float) -> void:
		super.set_angle(radians)
		_sync()


	func _physics_process(dt: float) -> void:
		super._physics_process(dt)
		_sync()


	func vent_fraction() -> float:
		var gap := width * sin(clampf(angle(), 0.0, high))
		return clampf((gap - .02) / (width * sin(high) - .02), 0.0, 1.0)


	func _sync() -> void:
		var now := angle()
		if is_equal_approx(_last_angle, now):
			return
		_last_angle = now
		var paint := panes[0].material_override as ShaderMaterial
		paint.set_shader_parameter("pane_center", body.global_position)
		paint.set_shader_parameter("pane_outward", body.global_basis.z)
		var fraction := vent_fraction()
		var step := ceili(8.0 * fraction)
		if step != _step:
			_step = step
			_walls.set_window(self, room, _yard, step / 8.0)
		if _open_gap != (fraction > 0.0):
			_open_gap = fraction > 0.0
			opening_changed.emit()
