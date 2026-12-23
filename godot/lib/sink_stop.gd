# A spring-loaded cap on the strainer of an oval washbasin. It can be
# pressed with a fingertip, or clicked with the same grip as the tub plug.
extends Node3D

const LIFT := .013
const WASH_STEP := .05
static var _cap_mesh: ArrayMesh
static var _slot_mesh: ArrayMesh

var closed := false
var grip := Holdable.new()
var button := PushButton.new()
var _spring := Node3D.new()
var _basin: Vessel
var _app: Node
var _rate: float
var _near: Array[XRToolsCollisionHand] = []
var _last_wet := {}
var _elapsed := 0.0


func fit(basin: Vessel, app: Node, spout: Vector3) -> void:
	_basin = basin
	_app = app
	_rate = basin.drains
	# The spec gives the enclosing box. Only the oval inside holds water.
	basin.holds = PI * basin.mouth.x * basin.mouth.y * basin.deep * 1000.0
	basin.overflow_at = basin.holds * .86
	# Keep the stopper and a dropped bar of soap visible under the water.
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		basin._surface.transparency = .29
	_fit_slot(spout)
	position = basin._outlet
	add_child(_spring)
	var cap := MeshInstance3D.new()
	cap.name = "moving basin stopper"
	cap.set_meta("extras", {"tag": "moves"})
	if not _cap_mesh:
		_cap_mesh = _make_cap()
	cap.mesh = _cap_mesh
	_spring.add_child(cap)
	grip.within = .038
	grip.locks_hand = false
	grip.priority = -1   # a loose bar of soap sitting on the cap wins
	cap.add_child(grip)
	cap.add_child(button)
	button.build(Vector3.DOWN, .007)
	grip.taken.connect(_click)
	button.pressed.connect(_push)
	# An empty basin or a full one left alone needs no hand checks.
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = Layers.HANDS
	area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0 * basin.mouth.x, basin.deep + .08, 2.0 * basin.mouth.y)
	shape.shape = box
	area.add_child(shape)
	area.position.y = basin.deep * .5
	area.body_entered.connect(_enter)
	area.body_exited.connect(_exit)
	basin.add_child(area)
	basin.level_changed.connect(_wake)
	tidy()


# Fit a recessed dark slot just above the high water mark. The vanity
# curves back under the rim, unlike the straight pedestal sinks.
func _fit_slot(spout: Vector3) -> void:
	var prop := _basin.get_parent() as MeshInstance3D
	if not prop or prop.has_meta("user_model"):
		return
	var toward := ((spout - _basin.position) * Vector3(1, 0, 1)).normalized()
	var at := _basin.position + Vector3.UP * (_basin.deep * _basin.overflow_at / _basin.holds + .005)
	var shell := TriangleMesh.new()
	var faces := prop.mesh.get_faces()
	for part in ["basin", "basin ledge"]:
		var wall := prop.get_node_or_null(NodePath(part)) as MeshInstance3D
		if wall:
			faces.append_array(wall.transform * wall.mesh.get_faces())
	shell.create_from_faces(faces)
	var reach := _basin.mouth.length()
	var hit := shell.intersect_segment(at, at + toward * reach)
	if hit.is_empty():
		return
	# The catch area is inset from the china. Extend the drawing out to
	# the visible oval, without changing capacity or scaling the grate.
	var front := shell.intersect_segment(at, at - toward * reach)
	var side := shell.intersect_segment(at, at + toward.cross(Vector3.UP) * reach)
	if not front.is_empty() and not side.is_empty():
		var rim := Vector2(at.distance_to(front.position), at.distance_to(side.position)) + Vector2.ONE * .004
		if absf(toward.z) > absf(toward.x):
			rim = Vector2(rim.y, rim.x)
		var sheet := PlaneMesh.new()
		sheet.size = rim * 2.0 / _basin.mouth
		_basin._surface.mesh = sheet
		_basin._surface_mat.set_shader_parameter("bowl", rim)
	var normal: Vector3 = (hit.normal as Vector3).slide(toward.cross(Vector3.UP)).normalized()
	var across := normal.cross(Vector3.UP).normalized()
	if not _slot_mesh:
		_slot_mesh = _turn(PackedVector2Array([
			Vector2(.007, -.003), Vector2(.007, .002), Vector2(.006, .003),
			Vector2(.005, .003), Vector2(.005, .001), Vector2(0, .001)]),
			PackedColorArray([Color("#758AA1"), Color("#CAD7E3"), Color("#F4F9FF"),
					Color("#526276"), Color("#2B2B3C")]))
	var slot := MeshInstance3D.new()
	slot.name = "Basin overflow"
	slot.mesh = _slot_mesh
	slot.set_meta("no_ink", true)
	slot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slot.transform = Transform3D(Basis(across * 2.6, normal, across.cross(normal)), hit.position - _basin.position)
	_basin.add_child(slot)


func _push(_hand: XRController3D) -> void:
	if not grip.holder:
		_toggle()


func _click(hand: XRController3D) -> void:
	if not button.down:
		_toggle()
		Haptics.clack(hand, .30)


func _toggle() -> void:
	closed = not closed
	_basin.drains = 0.0 if closed else _rate
	_basin._surface_mat.set_shader_parameter("sink", not closed and not _basin.backed_up)
	Sounds.play("drain_lever", global_position, -7.0, 1.26 if closed else 1.15)
	if _basin.water > 0.0:
		# A stopped pool may have gone to sleep minutes before this click.
		_basin.stir_ripples_at(global_position)
		if not closed and not _basin.backed_up and _basin.water >= .65:
			Sounds.play("drain_gurgle", global_position, -8.0, 1.16)
	set_process(true)


func _process(dt: float) -> void:
	var target := 0.0 if closed else LIFT
	_spring.position.y = move_toward(_spring.position.y, target, dt * .13)
	if is_equal_approx(_spring.position.y, target):
		set_process(false)


func _enter(body: Node3D) -> void:
	if body is XRToolsCollisionHand and body.get_parent() is XRController3D:
		_near.append(body)
		_wake()


func _exit(body: Node3D) -> void:
	if body is XRToolsCollisionHand:
		_near.erase(body)
		_last_wet.erase(body)
		_wake()


func _wake() -> void:
	set_physics_process(not _near.is_empty() and _basin.water > 0.0)
	if not is_physics_processing():
		_last_wet.clear()
		_elapsed = 0.0


func _physics_process(dt: float) -> void:
	_elapsed += dt
	if _elapsed < WASH_STEP:
		return
	var height := _basin.surface().y
	for seen in _near:
		var hand := seen.get_parent() as XRController3D
		var at := seen.global_transform * Hands.PALM
		if at.y > height or _basin.catches(at) == -INF:
			at = Hands.seen_bone(hand, "Index_Tip")
			if at.y > height or _basin.catches(at) == -INF:
				_last_wet.erase(seen)
				continue
		if not _last_wet.has(seen):
			Haptics.tick(hand, .16, 115.0)
		if not _last_wet.has(seen) or at.distance_squared_to(_last_wet[seen]) > .024 * .024:
			_basin.stir_ripples_at(at)
			_last_wet[seen] = at
		hand.set_meta("wet_until_ms", Time.get_ticks_msec() + Water.DAMP_MS)
		_app.player.wash_hand(hand, _elapsed)
	_elapsed = 0.0


func tidy() -> void:
	closed = false
	_basin.drains = _rate
	_basin._surface_mat.set_shader_parameter("sink", true)
	_spring.position.y = LIFT
	set_process(false)
	_wake()


# The stem, dark gasket, bevels and bright lip are rings on a single
# shared mesh. House warms its vertex colours along with the room.
static func _make_cap() -> ArrayMesh:
	var rings := PackedVector2Array([
		Vector2(.005, -LIFT), Vector2(.005, 0), Vector2(.021, 0),
		Vector2(.024, .001), Vector2(.024, .003), Vector2(.026, .003),
		Vector2(.026, .006), Vector2(.024, .008), Vector2(.018, .009),
		Vector2(.000, .01)])
	var colours := PackedColorArray([
		Color("#768C9A"), Color("#404553"), Color("#242536"), Color("#242536"),
		Color("#8197A6"), Color("#BBCBD6"), Color("#F0F9FE"), Color("#D7E7ED"), Color("#AEBDC7")])
	return _turn(rings, colours)


static func _turn(rings: PackedVector2Array, colours: PackedColorArray) -> ArrayMesh:
	const STEPS := 32
	const BAND := [0, 1, 2, 0, 2, 3]
	const CROWN := [0, 1, 2]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := Water.paint(Color.WHITE)
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	surface.set_material(paint)
	for i in STEPS:
		var a := Vector2.from_angle(TAU * i / STEPS)
		var b := Vector2.from_angle(TAU * (i + 1) / STEPS)
		for j in colours.size():
			var line := (rings[j + 1] - rings[j]).normalized()
			for corner in (CROWN if j == colours.size() - 1 else BAND):
				var direction := a if corner == 0 or corner == 3 else b
				var ring := rings[j + 1] if corner >= 2 else rings[j]
				surface.set_normal(Vector3(direction.x * line.y, -line.x, direction.y * line.y))
				surface.set_color(colours[j])
				surface.add_vertex(Vector3(direction.x * ring.x, ring.y, direction.y * ring.x))
	surface.index()
	return surface.commit()
