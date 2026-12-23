# The pole is a Carried prop. Its grip, folded cover and spring all travel with the same body.
extends Node3D

const RADIUS := 0.58
const CROWN := 0.896     # pole heights from the heel of the handle
const DROP := 0.23       # crown to rib tip when open
const LENGTH := 0.656    # crown to hem when folded
const STROKE := 0.2      # the latch in the recording clicks home here
const RIBS := 8
const BANDS := [0.0, 0.28, 0.55, 0.78, 0.92, 0.97, 1.0]

var carried: Carried
var _grabber: HandGrabber
var _folds: MeshInstance3D
var _dome: MeshInstance3D
var _cover: CollisionShape3D
var _folded_shape: Shape3D
var _clearance := PhysicsShapeQueryParameters3D.new()
var _stops_walking := 0   # the FURNITURE layer Carried gave it, or 0 (_walk_through)
var _pressed := false
var _opening := false
var _stroke := 0.0


func setup(prop: Node3D, app: Node) -> void:
	carried = prop.get_meta("carried")
	_grabber = app.grabber
	_folds = prop.find_child("moving umbrella folds", false, false)
	_dome = MeshInstance3D.new()
	_dome.name = "Open umbrella"
	_dome.position.y = CROWN
	prop.add_child(_dome)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/toolbox.gd").umbrella(_dome, _cloth)
	else:
		_dome.mesh = _sew()
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_dome.material_override = paint
	app.house.outline(_dome)

	# A single rigid hull for the moving fabric, separate from the narrow grip.
	_cover = CollisionShape3D.new()
	_folded_shape = _folds.mesh.create_convex_shape(true, false)
	carried.body.add_child(_cover)
	var points := PackedVector3Array([Vector3.UP * CROWN])
	for i in RIBS:
		for u: float in [0.55, 1.0]:
			points.append(Vector3.UP * CROWN + _cloth(i * 4, u))
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	_clearance.shape = hull
	_clearance.collision_mask = carried.body.collision_mask
	_clearance.exclude = [carried.body.get_rid()]
	_stops_walking = carried.body.collision_layer & Layers.FURNITURE
	carried.taken.connect(func(hand: XRController3D):
		_pressed = _grabber.pulling_trigger(hand)
		_walk_through(true)
		set_physics_process(true))
	carried.released.connect(func(_hand: XRController3D): _walk_through(false))
	carried.put_back.connect(tidy)
	add_to_group("rain_umbrella")
	tidy()


# The same rim follows the canopy in both the rain shader and shelter tests.
func canopy() -> Transform3D:
	var frame := carried.body.global_transform.orthonormalized()
	return frame.translated_local(Vector3.UP * (CROWN - DROP * _dome.scale.y))


func radius() -> float:
	return _dome.scale.x * RADIUS if _dome.visible else 0.0


# A point on the fabric in the moving rim's frame. The sound of a hit
# stays on that panel as the pole turns and the ribs rise or fold.
func rain_point(facet: int, reach: float) -> Vector3:
	return (_cloth(facet, reach) + Vector3.UP * DROP) * _dome.scale


func tidy() -> void:
	_walk_through(carried.holder != null)
	_opening = false
	_stroke = 0.0
	_set_cover(false)
	set_physics_process(false)


# On its shelf or lying where it fell, it stops the walking body like any loose thing as tall (Carried.BIG,
# its own height). In a hand it mustn't: held over your head, the open cover sits right round the walking
# body, and on a probe walk it held you to 1.9 m where you'd otherwise go 3.4. Folded and held close in
# front, it pushed you aside. So it lets the body through while it is held, and stops it again let go.
func _walk_through(held: bool) -> void:
	var layer := carried.body.collision_layer & ~Layers.FURNITURE
	carried.body.collision_layer = layer if held else layer | _stops_walking


func _set_cover(open: bool) -> void:
	_folds.visible = not open
	_dome.visible = open
	_cover.transform = Transform3D.IDENTITY if open else _folds.transform
	_cover.shape = _clearance.shape if open else _folded_shape


func _toggle(hand: XRController3D) -> void:
	if not _opening:
		# Don't let the spring force the canopy through the door frame.
		_clearance.transform = carried.body.global_transform
		if not get_world_3d().direct_space_state.intersect_shape(_clearance, 1).is_empty():
			Haptics.tick(hand, 0.2)
			return
		_set_cover(true)
	_opening = not _opening
	Haptics.tap(hand, 0.25)
	Sounds.play("umbrella_open" if _opening else "umbrella_close", carried.body.to_global(Vector3.UP * 0.55), -5.0)


func _physics_process(dt: float) -> void:
	var hand := carried.holder
	if hand:
		var pressed := _grabber.pulling_trigger(hand)
		if pressed and not _pressed:
			_toggle(hand)
		_pressed = pressed
	var end := 1.0 if _opening else 0.0
	if _stroke != end:
		_stroke = move_toward(_stroke, end, dt / STROKE)
		# The rib tips swing out and rise round the crown, which stays on the pole.
		var arc := lerpf(0.08, acos(DROP / LENGTH), smoothstep(0.0, 1.0, _stroke))
		var width := sin(arc) / sin(acos(DROP / LENGTH))
		_dome.scale = Vector3(width, cos(arc) * LENGTH / DROP, width)
		if _stroke == end:
			if not _opening:
				_set_cover(false)
			if hand:
				Haptics.clack(hand, 0.44)
	if not hand and _stroke == end:
		set_physics_process(false)


# Four facets per panel, `i` counts them. The cloth pulls up a little between the rib tips.
static func _cloth(i: float, u: float) -> Vector3:
	var a := TAU * i / (4 * RIBS)
	var scallop := sin(PI * fmod(i, 4.0) / 4.0)
	var r := u * (RADIUS - 0.028 * scallop * u)
	return Vector3(r * cos(a), -DROP * u * u + 0.035 * scallop * pow(u, 5.0), r * sin(a))


# Both faces of the fabric, hem, ribs, runner and braces share one surface. Made once at boot.
static func _sew() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hem := Vector3.DOWN * 0.004
	for i in 4 * RIBS:
		var red := Color("#E6433D") if (i / 4) % 2 == 0 else Color("#C53241")
		for j in range(1, BANDS.size()):
			var a := _cloth(i, BANDS[j - 1])
			var b := _cloth(i, BANDS[j])
			var c := _cloth(i + 1, BANDS[j])
			var d := _cloth(i + 1, BANDS[j - 1])
			var paint := Color("#FFE9AD") if j == 5 else red
			_quad(st, paint, a, b, c, d)
			_quad(st, paint.darkened(0.16), d + hem, c + hem, b + hem, a + hem)
			if j == BANDS.size() - 1:
				_quad(st, Color("#832432"), b, b + hem, c + hem, c)
			if i % 4 == 0:
				# Centre the rib in the hem so its dark seam is clear on both faces.
				_rod(st, a + hem * 0.5, b + hem * 0.5, 0.005, Color("#422D48"))
		if i % 4 == 0:
			_rod(st, Vector3.DOWN * 0.224, _cloth(i, 0.55) + hem, 0.004, Color("#91A2B6"))
			var tip := _cloth(i, 1.0) + hem * 0.5
			var along := (tip - _cloth(i, 0.97)).normalized()
			_rod(st, tip - along * 0.008, tip + along * 0.008, 0.007, Color("#EBB84C"))
	_rod(st, Vector3.DOWN * 0.25, Vector3.DOWN * 0.20, 0.018, Color("#EBB84C"))
	st.generate_normals()
	st.index()
	return st.commit()


static func _quad(st: SurfaceTool, paint: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.set_color(paint)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	if a != d:
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(d)


static func _rod(st: SurfaceTool, a: Vector3, b: Vector3, r: float, paint: Color) -> void:
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP).normalized() * r if along.y != 1.0 else Vector3.RIGHT * r
	for i in 6:
		var next := side.rotated(along, TAU / 6.0)
		_quad(st, paint, a + side, b + side, b + next, a + next)
		_quad(st, paint, a, a + side, a + next, a)
		_quad(st, paint, b, b + next, b + side, b)
		side = next
