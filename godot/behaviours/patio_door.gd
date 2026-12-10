# Behaviour "patio_door": the glazed wooden back door in the TV room opening onto the back yard patio.
#
# Fits a clear see-through glass pane inside `moving patio door`'s upper window opening and binds both
# the indoor and outdoor brass doorknobs to the shared `Door` so it opens from either side.
extends Node3D

var app: Node
var prop: Node3D
var door: Door


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop
	var leaf := prop.find_child("moving patio door", true, false) as MeshInstance3D
	if leaf == null:
		return
	var doors := leaf.find_children("*", "Door", false, false)
	if not doors.is_empty():
		door = doors[0] as Door
		for k_name in ["doorknob", "doorknob outside"]:
			var knob_mi := leaf.find_child(k_name, false, false) as Node3D
			if knob_mi != null and not (knob_mi in door.knobs):
				door.knobs.append(knob_mi)

	# Fit genuine see-through window glass across the oval porthole ([3.262..3.638, 1.235..1.728]):
	var lbox := leaf.mesh.get_aabb()
	var pane := MeshInstance3D.new()
	pane.name = "patio door glass"
	pane.set_meta("no_ink", true)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.380, 0.496, 0.004)
	pane.mesh = bm
	var gmat := StandardMaterial3D.new()
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gmat.roughness = 0.2
	gmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	gmat.albedo_color = Color(0.76, 0.90, 0.96, 0.18)
	pane.material_override = gmat
	var to_leaf := leaf.global_transform.affine_inverse()
	var room_node: Node3D = get_meta("room", prop.get_parent())
	var world_win_center := room_node.to_global(Vector3(3.45, 1.482, -4.538))
	pane.position = to_leaf * world_win_center
	pane.position.z = lbox.get_center().z
	leaf.add_child(pane)

	# Simpsons cartoon diagonal glass streaks sized cleanly inside the oval porthole cutout.
	if ResourceLoader.exists("res://shaders/window_glass.gdshader") and leaf.mesh != null:
		var tri_mesh := leaf.mesh.generate_triangle_mesh()
		var blocked := not tri_mesh.intersect_segment(pane.position - Vector3(0, 0, 0.08), pane.position + Vector3(0, 0, 0.08)).is_empty()
		if not blocked:
			var streaks := MeshInstance3D.new()
			streaks.name = "pane_surface"
			streaks.set_meta("no_ink", true)
			var qm := QuadMesh.new()
			qm.size = Vector2(0.26, 0.34)
			streaks.mesh = qm
			var sm := ShaderMaterial.new()
			sm.shader = load("res://shaders/window_glass.gdshader")
			sm.set_shader_parameter("pane_size", Vector2(0.26, 0.34))
			sm.set_shader_parameter("pane_center", world_win_center)
			sm.set_shader_parameter("pane_outward", Vector3(0.0, 0.0, -1.0))
			sm.set_shader_parameter("draw_streaks", 1.0)
			sm.set_shader_parameter("streak_seed", 4.1)
			sm.set_shader_parameter("has_interior", 0.0)
			streaks.material_override = sm
			streaks.position.z = 0.0025
			pane.add_child(streaks)
