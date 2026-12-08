# Behaviour "furnace": the upright gas furnace on the basement's north wall.
#
# Swing open the hinged sheet-metal burner access door ("moving furnace burner door") to inspect the
# dark firebox and four roaring blue-and-orange cel gas burner ribbons inside (registered in Fire.GROUP).
extends Node3D

var app: Node
var prop: Node3D
var door: Hinge
var flame_roots: Array[Node3D] = []


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop
	var door_part := prop.find_child("moving furnace burner door", true, false)
	if door_part:
		var hinges := door_part.find_children("*", "Hinge", false, false)
		if not hinges.is_empty():
			door = hinges[0]
			door.opened.connect(func(): Sounds.play("mirror_cabinet_open", door.part.global_position, -2.0, 0.78))
			door.shut.connect(func(): Sounds.play("laundry_shut", door.part.global_position, -3.0, 0.88))

	var box := (prop as MeshInstance3D).mesh.get_aabb()
	var base_y := box.position.y
	# Dark recessed combustion chamber behind the hinged lower burner door:
	var chamber := MeshInstance3D.new()
	chamber.name = "furnace firebox"
	var cm := BoxMesh.new()
	cm.size = Vector3(0.52, 0.46, 0.36)
	chamber.mesh = cm
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cmat.albedo_color = Color(0.07, 0.06, 0.08)
	chamber.material_override = cmat
	# Furnace faces south (+Z_godot); its front face is at local z ≈ +0.34:
	chamber.position = Vector3(0.0, base_y + 0.37, 0.14)
	prop.add_child(chamber)

	var pipe_mat := StandardMaterial3D.new()
	pipe_mat.albedo_color = Color("#3D4449")
	var pipe_mesh := CylinderMesh.new()
	pipe_mesh.top_radius = 0.012
	pipe_mesh.bottom_radius = 0.012
	pipe_mesh.height = 0.30
	pipe_mesh.radial_segments = 8

	var blue_mat := StandardMaterial3D.new()
	blue_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blue_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	blue_mat.albedo_color = Color(0.24, 0.68, 1.0)
	var tip_mat := StandardMaterial3D.new()
	tip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tip_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tip_mat.albedo_color = Color(1.0, 0.62, 0.16)
	var cone_mesh := PrismMesh.new()
	cone_mesh.size = Vector3(0.038, 0.088, 0.024)
	var core_mesh := PrismMesh.new()
	core_mesh.size = Vector3(0.024, 0.056, 0.028)

	for i in 4:
		var x_off := -0.15 + float(i) * 0.10
		var tube := MeshInstance3D.new()
		tube.mesh = pipe_mesh
		tube.material_override = pipe_mat
		tube.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x_off, base_y + 0.21, 0.16))
		prop.add_child(tube)

		var f_root := Node3D.new()
		f_root.name = "burner flame %d" % (i + 1)
		f_root.position = Vector3(x_off, base_y + 0.25, 0.24)
		var outer := MeshInstance3D.new()
		outer.mesh = cone_mesh
		outer.material_override = tip_mat
		f_root.add_child(outer)
		var inner := MeshInstance3D.new()
		inner.mesh = core_mesh
		inner.material_override = blue_mat
		f_root.add_child(inner)
		prop.add_child(f_root)
		flame_roots.append(f_root)
	add_to_group(Fire.GROUP)
	set_physics_process(false)


func flame_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for r in flame_roots:
		pts.append(r.global_position)
	return pts


func tidy() -> void:
	if door:
		door.set_angle(0.0)
