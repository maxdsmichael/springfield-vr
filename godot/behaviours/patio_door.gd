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

	# The porthole's glass ([3.262..3.638, 1.235..1.728]): one window glass pane, with its cartoon glints and
	# the light on both sides as every window has (house.gd _paint_one, House.window_light). It is a little
	# bigger than the oval hole, so its rectangle's lit rim lies hidden in the wood and only the oval shows.
	# A pale pane under a smaller glints card drew a light rectangle in the oval, with a darker band round it.
	var lbox := leaf.mesh.get_aabb()
	var room_node: Node3D = get_meta("room", prop.get_parent())
	var world_win_center := room_node.to_global(Vector3(3.45, 1.482, -4.538))
	var at := leaf.global_transform.affine_inverse() * world_win_center
	at.z = lbox.get_center().z
	if not leaf.mesh.generate_triangle_mesh().intersect_segment(at - Vector3(0, 0, 0.08), at + Vector3(0, 0, 0.08)).is_empty():
		return   # no hole cut through the door in this build: no glass to see
	var pane := MeshInstance3D.new()
	pane.name = "patio door glass"
	pane.set_meta("no_ink", true)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.48, 0.60)
	pane.mesh = quad
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/window_glass.gdshader")
	sm.set_shader_parameter("tint", Color.WHITE)   # set, so the room's light is painted on it
	sm.set_shader_parameter("pane_size", quad.size)
	sm.set_shader_parameter("pane_center", world_win_center)
	sm.set_shader_parameter("pane_outward", Vector3(0.0, 0.0, -1.0))
	sm.set_shader_parameter("draw_streaks", 1.0)
	sm.set_shader_parameter("streak_seed", 4.1)
	sm.set_shader_parameter("has_interior", 0.0)
	pane.material_override = sm
	pane.position = at
	leaf.add_child(pane)
