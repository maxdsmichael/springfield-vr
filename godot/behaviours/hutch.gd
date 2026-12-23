# Both china cabinets use the same glass-fronted doors. The spec gives each
# frame a solid back and its own pull. The hinge already carries both shapes.
extends Node3D

var prop: Node3D
static var _glass: StandardMaterial3D


func setup(the_prop: Node3D, _main: Node) -> void:
	prop = the_prop
	var room: Node3D = get_meta("room")
	for hinge: Hinge in prop.find_children("*", "Hinge", true, false):
		var frame := hinge.part as MeshInstance3D
		hinge.set_pull(frame.find_child("* pull *", false, false))
		_fit_door_glass(frame)
		_sounds(hinge, "hutch_glass_shut")
	for door in room.find_children("hutch base door *", "MeshInstance3D", true, false):
		for hinge: Hinge in door.find_children("*", "Hinge", false, false):
			_sounds(hinge, "hutch_door_shut")


func _sounds(hinge: Hinge, shut: String) -> void:
	hinge.shut.connect(func(): Sounds.play(shut, hinge.part.global_position))
	hinge.opened.connect(func(): Sounds.play("knob_click", hinge.part.global_position, -16.0, 0.8))


func _fit_door_glass(frame: MeshInstance3D) -> void:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		_glass.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_glass.albedo_color = Color(0.76, 0.89, 0.96, 0.18)
	# The cabinets face opposite ways and have different proportions. Measure
	# the opening between the inner edges of the rails, in the frame's space.
	var box := frame.mesh.get_aabb()
	var mid := box.get_center()
	var low := box.position
	var high := box.end
	for vertex in frame.mesh.get_faces():
		for axis in 2:
			if vertex[axis] < mid[axis]:
				low[axis] = maxf(low[axis], vertex[axis])
			elif vertex[axis] > mid[axis]:
				high[axis] = minf(high[axis], vertex[axis])
	var pane := MeshInstance3D.new()
	pane.name = "hutch door glass"
	pane.set_meta("no_ink", true)
	pane.set_meta("surface", "glass")
	var sheet := QuadMesh.new()
	sheet.size = Vector2(high.x - low.x, high.y - low.y) + Vector2.ONE * 0.004
	pane.mesh = sheet
	pane.position = (low + high) * 0.5
	pane.material_override = _glass
	frame.add_child(pane)
