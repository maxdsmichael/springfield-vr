# Behaviour "spirit_level": a working carpenter's bubble level with three live acrylic spirit vials
# (centre horizontal level, left vertical plumb, right 45-degree mitre).
#
# Each vial has a glowing yellow-green liquid cylinder, two crisp black centre hairlines, and a buoyant
# golden-white air bubble that floats toward whichever end of the vial is tilted higher. At rest on a
# hook or floor, once the bubbles settle, it stops processing and costs nothing per frame.
extends Node3D

const FULL_TILT := deg_to_rad(14.0)   # tilt angle that pins the air bubble against the end of its vial
const VISCOSITY := 11.0               # how smoothly the bubble glides through the spirit fluid
const SETTLED := 0.0004               # normalized offset difference small enough to sleep

# The three windows in make_hero_models.build_spirit_level, before fitting the model.
# [centre, axis, length seated into both bezels, radius, bubble travel to either end]
const VIALS := [
	[Vector3(0, 0.043, 0), Vector3.RIGHT, 0.080, 0.0058, 0.030],
	[Vector3(-0.149, 0.028, 0), Vector3.UP, 0.030, 0.0046, 0.0085],
	[Vector3(0.149, 0.028, 0), Vector3(1, 1, 0), 0.039, 0.0044, 0.010],
]

var app: Node
var prop: Node3D
var carried: Carried
var offsets: Array[float] = [0.0, 0.0, 0.0]   # normalized bubble position in each vial, -1 to +1
var _vials: Array[Transform3D] = []
var _bubbles: MultiMesh


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	carried = prop.get_meta("carried", null)
	_build_vials()
	_snap_bubbles()
	if carried:
		carried.taken.connect(func(_hand): set_process(true))
		carried.released.connect(func(_hand): set_process(true))
		carried.hit.connect(func(_by, _at, _speed): set_process(true))
		if carried.body:
			carried.body.sleeping_state_changed.connect(func():
				if not carried.body.sleeping:
					set_process(true))
	set_process(false)


# All three tubes draw together, as do the six hairlines and the moving bubbles.
func _batch(label: String, shape: PrimitiveMesh, count: int, colour: Color) -> MultiMesh:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if colour.a < 1.0:
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = colour
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = shape
	copies.instance_count = count
	var part := MultiMeshInstance3D.new()
	part.name = label
	part.multimesh = copies
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	prop.add_child(part)
	return copies


func _build_vials() -> void:
	var fit: Array = House.extras(prop).get("level_frame", [1.0, 1.0, 1.0, 0.0])
	var frame := Basis(Vector3.UP, fit[3]) * Basis.from_scale(Vector3(fit[0], fit[1], fit[2]))
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 12
	tube.rings = 0
	# Open bands let the bubble pass behind the ink without cutting it in two.
	tube.cap_top = false
	tube.cap_bottom = false
	var drawn := Settings.pc_detail
	var tubes := _batch("Tubes", tube, VIALS.size(), Color(0.74, 0.96, 0.18, 0.68)) if not drawn else null
	var marks := _batch("Hairlines", tube, VIALS.size() * 2, Color(0.08, 0.08, 0.09)) if not drawn else null
	var bubble := CapsuleMesh.new()
	bubble.radius = 0.74
	bubble.height = 2.15
	bubble.radial_segments = 24 if drawn else 10
	bubble.rings = 8 if drawn else 4
	_bubbles = _batch("Bubbles", bubble, VIALS.size(), Color(1.0, 0.99, 0.88))

	for i in VIALS.size():
		var spec: Array = VIALS[i]
		var up := (spec[1] as Vector3).normalized()
		var radius: float = spec[3]
		# Local Y runs along the tube. The very same axis drives gravity below.
		var axes := Basis(up.cross(Vector3.BACK), up, Vector3.BACK)
		var vial := Transform3D(frame * axes, frame * (spec[0] as Vector3))
		_vials.append(vial)
		if drawn:
			continue
		tubes.set_instance_transform(i, tube_transform(i))
		for j in 2:
			var mark := vial.translated_local(Vector3.UP * (2 * j - 1) * radius * 1.15)
			marks.set_instance_transform(2 * i + j, mark.scaled_local(Vector3(radius * 1.04, 0.001, radius * 1.04)))
	if drawn:
		load("res://lib/pc_shapes/toolbox.gd").vials(prop, _vials, VIALS, prop.get_node("Bubbles"))


# Pose of the unit cylinder in the housing. Keep it available to geometry checks
# without reading the renderer's MultiMesh back (the headless driver returns identity).
func tube_transform(i: int) -> Transform3D:
	var radius: float = VIALS[i][3]
	return _vials[i].scaled_local(Vector3(radius, VIALS[i][2], radius))


func _move_bubble(i: int) -> void:
	var vial := _vials[i].translated_local(Vector3.UP * offsets[i] * float(VIALS[i][4]))
	_bubbles.set_instance_transform(i, vial.scaled_local(Vector3.ONE * float(VIALS[i][3])))


func _target_offset(i: int) -> float:
	# The carried mesh follows its body. On Tidy the body is home a frame before the mesh.
	var pose := carried.body.global_basis if carried else prop.global_basis
	var world_axis := (pose * _vials[i].basis.y).normalized()
	var slope := clampf(world_axis.dot(Vector3.UP), -1.0, 1.0)
	return clampf(asin(slope) / FULL_TILT, -1.0, 1.0)


func _snap_bubbles() -> void:
	for i in VIALS.size():
		offsets[i] = _target_offset(i)
		_move_bubble(i)


func bubble_offset(vial_index := 0) -> float:
	return offsets[clampi(vial_index, 0, offsets.size() - 1)]


func is_level() -> bool:
	return absf(offsets[0]) < 0.18


func is_plumb() -> bool:
	return absf(offsets[1]) < 0.18


func _process(dt: float) -> void:
	var blend := 1.0 - exp(-VISCOSITY * dt)
	var all_settled := true
	for i in VIALS.size():
		var want := _target_offset(i)
		offsets[i] = lerpf(offsets[i], want, blend)
		if absf(offsets[i] - want) > SETTLED:
			all_settled = false
		_move_bubble(i)
	if all_settled and (carried == null or carried.lies_still()):
		_snap_bubbles()
		set_process(false)


func tidy() -> void:
	_snap_bubbles()
	set_process(false)
