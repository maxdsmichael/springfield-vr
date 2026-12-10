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

# [name, local centre in prop frame, local vial axis, tube length, tube radius, max bubble travel]
const VIALS := [
	["level", Vector3(0.0, 0.043, 0.0), Vector3(1, 0, 0), 0.072, 0.0058, 0.023],
	["plumb", Vector3(-0.150, 0.0285, 0.0), Vector3(0, 1, 0), 0.028, 0.0046, 0.0085],
	["mitre", Vector3(0.150, 0.0285, 0.0), Vector3(0.707107, 0.707107, 0.0), 0.026, 0.0044, 0.0078],
]

var app: Node
var prop: Node3D
var carried: Carried
var offsets: Array[float] = [0.0, 0.0, 0.0]   # normalized bubble position in each vial, -1 to +1
var _bubbles: Array[MeshInstance3D] = []


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	carried = prop.get_meta("carried", null)
	_build_vials()
	_snap_bubbles()
	if carried:
		carried.has_place = true
		carried.taken.connect(func(_hand): set_process(true))
		carried.released.connect(func(_hand): set_process(true))
		carried.hit.connect(func(_by, _at, _speed): set_process(true))
		if carried.body:
			carried.body.sleeping_state_changed.connect(func():
				if not carried.body.sleeping:
					set_process(true))
	set_process(false)


func _build_vials() -> void:
	var vial_mat := StandardMaterial3D.new()
	vial_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vial_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vial_mat.albedo_color = Color(0.74, 0.96, 0.18, 0.78)

	var bubble_mat := StandardMaterial3D.new()
	bubble_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bubble_mat.albedo_color = Color(1.0, 0.99, 0.88, 1.0)

	var mark_mat := StandardMaterial3D.new()
	mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mark_mat.albedo_color = Color(0.08, 0.08, 0.09, 1.0)

	for i in VIALS.size():
		var spec: Array = VIALS[i]
		var centre: Vector3 = spec[1]
		var axis: Vector3 = (spec[2] as Vector3).normalized()
		var length: float = spec[3]
		var radius: float = spec[4]

		var holder_node := Node3D.new()
		holder_node.name = "vial_" + String(spec[0])
		prop.add_child(holder_node)
		# CylinderMesh height runs along local +Y; align local +Y with `axis`.
		var up := axis
		var side := Vector3.BACK if absf(up.dot(Vector3.BACK)) < 0.9 else Vector3.RIGHT
		var ortho_x := up.cross(side).normalized()
		var ortho_z := ortho_x.cross(up).normalized()
		holder_node.transform = Transform3D(Basis(ortho_x, up, ortho_z), centre)

		var tube := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius
		cyl.height = length
		cyl.radial_segments = 12
		tube.mesh = cyl
		tube.material_override = vial_mat
		holder_node.add_child(tube)

		# Two crisp black centre hairlines straddling the zero point.
		var mark_gap := radius * 1.15
		for s in [-1.0, 1.0]:
			var ring := MeshInstance3D.new()
			var r_mesh := CylinderMesh.new()
			r_mesh.top_radius = radius * 1.04
			r_mesh.bottom_radius = radius * 1.04
			r_mesh.height = 0.0011
			r_mesh.radial_segments = 12
			ring.mesh = r_mesh
			ring.material_override = mark_mat
			ring.position.y = s * mark_gap
			holder_node.add_child(ring)

		var bubble := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = radius * 0.74
		cap.height = radius * 2.15
		cap.radial_segments = 10
		cap.rings = 4
		bubble.mesh = cap
		bubble.material_override = bubble_mat
		holder_node.add_child(bubble)
		_bubbles.append(bubble)


func _target_offset(i: int) -> float:
	var axis: Vector3 = (VIALS[i][2] as Vector3).normalized()
	var world_axis := (prop.global_basis * axis).normalized()
	var slope := clampf(world_axis.dot(Vector3.UP), -1.0, 1.0)
	return clampf(asin(slope) / FULL_TILT, -1.0, 1.0)


func _snap_bubbles() -> void:
	for i in VIALS.size():
		offsets[i] = _target_offset(i)
		_bubbles[i].position.y = offsets[i] * float(VIALS[i][5])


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
		_bubbles[i].position.y = offsets[i] * float(VIALS[i][5])
	if all_settled and (carried == null or carried.lies_still()):
		_snap_bubbles()
		set_process(false)


func tidy() -> void:
	_snap_bubbles()
	set_process(false)
