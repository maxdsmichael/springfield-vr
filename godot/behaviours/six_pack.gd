# A folded six-pack. The carrier is one painted mesh with an open top and a real
# hand hole. Its bottles are ordinary Carried riders, each in a separate cell.
extends Node

const PITCH := 0.078
const FLOOR := 0.004
const CARD := 0.003
const MASS := 0.095
const GRIP_Y := 0.232
const RED := Color("#C93628")
const GOLD := Color("#F4B639")
const CREAM := Color("#FFF1C9")
const KRAFT := Color("#D9A46A")
const INK := Color("#431E24")

var carried: Carried
var _panels: Array[AABB] = []


func stock(app: Node, room: Node3D, solids: Node3D, base: Vector3) -> Array[Bottle]:
	var carton := MeshInstance3D.new()
	carton.name = "malt six-pack"
	carton.mesh = _carton()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	carton.material_override = paint
	room.add_child(carton)
	carton.global_position = base
	app.house.outline(carton)
	var info := {"tag": "grabbable", "kind": "prop", "material": "paper", "mass": MASS}
	carton.set_meta("extras", info)
	carried = Carried.make(carton, solids, info)
	carton.set_meta("carried", carried)
	# The convex hull would fill all six pockets. Reuse its shape node for the floor.
	for i in _panels.size():
		var part := carried.body.get_child(0) as CollisionShape3D if i == 0 else CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = _panels[i].size
		part.shape = box
		part.position = _panels[i].get_center()
		if i != 0:
			carried.body.add_child(part)
	_panels.clear()
	carried.priority = 2
	carried.within = 0.035
	carried.allowed = _on_card
	carried.taken.connect(func(_hand): set_physics_process(true))
	carried.hit.connect(func(_by, _at, _speed): _wake.call_deferred())
	carried.body.sleeping_state_changed.connect(_wake)
	var bottles: Array[Bottle] = []
	for i in 6:
		var bottle := Bottle.make_on_shelf(app, room, solids, "malt bottle %d" % (i + 1), base + _slot(i))
		bottles.append(bottle)
		var item := bottle.carried
		item.collide_when_lifted = true
		item.sit_on(carried)
		item.allowed = _in_pocket.bind(item)
		item.taken.connect(func(_hand): _weigh())
		item.released.connect(_replace.bind(bottle))
		item.hit.connect(func(_by, _at, _speed): _weigh.call_deferred())
		item.broke.connect(_weigh)
		bottle.vessel.level_changed.connect(_weigh)
	tidy()
	return bottles


func _slot(i: int) -> Vector3:
	return Vector3((-0.5 if i < 3 else 0.5) * PITCH, FLOOR + 0.105, (i % 3 - 1) * PITCH)


# The cardboard and the bottle necks overlap in the carrier's bounding box.
# Only prefer the carton at its actual handle, ends and low outer walls.
func _on_card(hand: XRController3D) -> bool:
	if not carried.looks.visible:
		return false
	var p := carried.body.to_local(hand.global_position)
	if p.y >= 0.161:
		return absf(p.x) < 0.023 and absf(p.z) < 0.092
	return p.y < 0.075 or absf(p.z) > 0.116


# A fingertip can reach the next neck over while the palm is already around
# this one. Constrain grips to their side of each divider only while seated.
func _in_pocket(hand: XRController3D, item: Carried) -> bool:
	if not item.looks.visible:
		return false
	if item.seat != carried:
		return true
	var p := carried.body.to_local(hand.global_position)
	var slot := carried.body.to_local(item.body.global_position)
	return p.x * slot.x >= 0.0 and absf(clampf(p.z, -PITCH, PITCH) - slot.z) <= PITCH * 0.5


func _weigh() -> void:
	var kg := MASS
	for item in carried.riders:
		if item.seat == carried:
			kg += item.body.mass
	if not is_equal_approx(carried.body.mass, kg):
		carried.body.mass = kg


func _replace(hand: XRController3D, bottle: Bottle) -> void:
	if bottle.jagged or bottle.carried.broken or carried.body.global_basis.y.y < Carried.SEAT_TILT:
		return
	var pose := carried.body.global_transform
	var local := pose.affine_inverse() * bottle.body.global_transform
	if local.basis.y.y < 0.94:
		return
	var foot := local * (Vector3.DOWN * 0.105)
	if foot.y < -0.005 or foot.y > FLOOR + Carried.SEAT_ABOVE:
		return
	for i in 6:
		var slot := _slot(i)
		if Vector2(slot.x - foot.x, slot.z - foot.z).length() > 0.03:
			continue
		var level := Basis(Quaternion(local.basis.y.normalized(), Vector3.UP)) * local.basis
		# settle_on rejects a throw or a slot already occupied by a bottle or another prop.
		bottle.carried.settle_on(carried, pose * Transform3D(level, slot), hand)
		_weigh()
		return


func _wake() -> void:
	set_physics_process(not carried.body.sleeping)


func _physics_process(_dt: float) -> void:
	if carried.body.freeze or carried.body.sleeping:
		set_physics_process(false)
	elif carried.body.global_basis.y.y < -0.1:
		# Gravity wins once the openings face down.
		for item in carried.riders:
			if item.seat == carried:
				item.knock_free()
		_weigh()
		set_physics_process(false)


func tidy() -> void:
	set_physics_process(false)
	_weigh()


# All folds and printed details share a single vertex-coloured surface. The bottom
# of the carton is the origin, so it rests directly on the measured shelf top.
func _carton() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := PITCH
	var z := 1.5 * PITCH
	_fold(st, Vector3(0, FLOOR * 0.5, 0), Vector3(2 * x, FLOOR, 2 * z), KRAFT)
	for side in [-1.0, 1.0]:
		_fold(st, Vector3((x - CARD * 0.5) * side, 0.041, 0), Vector3(CARD, 0.074, 2 * z), RED)
		_fold(st, Vector3(0, 0.047, (z - CARD * 0.5) * side), Vector3(2 * (x - CARD), 0.086, CARD), RED)
		_fold(st, Vector3(0, 0.035, side * PITCH * 0.5), Vector3(2 * (x - CARD), 0.062, CARD), KRAFT)
		# Raised central spine and the two ears on either side of the hand hole.
		_fold(st, Vector3(0, 0.201, 0.071 * side), Vector3(CARD * 2, 0.084, 0.026), RED)
		_print_side(st, side)
	_fold(st, Vector3(0, 0.0815, 0), Vector3(CARD, 0.155, 2 * (z - CARD)), KRAFT)
	_fold(st, Vector3(0, GRIP_Y, 0), Vector3(CARD * 2, 0.022, 0.116), RED)
	st.index()
	return st.commit()


func _fold(st: SurfaceTool, center: Vector3, size: Vector3, paint: Color) -> void:
	_panels.append(AABB(center - size * 0.5, size))
	var panel := BoxMesh.new()
	panel.size = size
	var data := panel.get_mesh_arrays()
	for i in data[Mesh.ARRAY_INDEX]:
		st.set_normal(data[Mesh.ARRAY_NORMAL][i])
		st.set_color(paint)
		st.add_vertex(center + data[Mesh.ARRAY_VERTEX][i])


# Cream racing stripes, gold rosette and a dark, round six on each long face.
func _print_side(st: SurfaceTool, side: float) -> void:
	var centre := Vector3(side * (PITCH + 0.0003), 0.041, 0)
	for y in [-0.026, 0.026]:
		_mark(st, centre + Vector3.UP * y, side, CREAM, [Vector2(-0.117, -0.003), Vector2(0.117, -0.003),
				Vector2(0.117, 0.003), Vector2(-0.117, 0.003)])
	for badge in [[0.034, INK], [0.031, GOLD], [0.026, CREAM]]:
		centre.x += side * 0.0002
		var rim := PackedVector2Array()
		for i in 24:
			rim.append(Vector2.from_angle(i * TAU / 24) * float(badge[0]))
		_mark(st, centre, side, badge[1], rim)
	centre.x += side * 0.0002
	_mark(st, centre, side, INK, [Vector2(-0.003, 0.002), Vector2(0.009, 0.019),
			Vector2(-0.002, 0.019), Vector2(-0.011, 0.006), Vector2(-0.013, -0.005)])
	for ring in [[0.013, INK], [0.005, CREAM]]:
		centre.x += side * 0.0002
		var edge := PackedVector2Array()
		for i in 16:
			edge.append(Vector2.from_angle(i * TAU / 16) * float(ring[0]))
		_mark(st, centre + Vector3.DOWN * 0.006, side, ring[1], edge)


func _mark(st: SurfaceTool, centre: Vector3, side: float, paint: Color, points: PackedVector2Array) -> void:
	for i in range(1, points.size() - 1):
		for j in [0, i + 1, i]:
			var p := points[j]
			st.set_normal(Vector3.RIGHT * side)
			st.set_color(paint)
			st.add_vertex(centre + Vector3(0, p.y, -side * p.x))
