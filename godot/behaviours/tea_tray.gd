# What stands on a tray (the pot and cups, a milk carton) uses models of its own. Seat it just like the
# loose parts of a single prop: it rides on the tray, comes away in the hand and goes back where the tray is now.
extends Node3D


func setup(prop: Node3D, _app: Node) -> void:
	var tray: Carried = prop.get_meta("carried")
	var room: Node = get_meta("room")
	var into := tray.body.global_transform.affine_inverse()
	for mesh: Node in room.find_children("*", "MeshInstance3D", true, false):
		var piece: Carried = mesh.get_meta("carried") if mesh.has_meta("carried") else null
		if piece == null or piece == tray or piece.seat != null:
			continue
		var foot := piece.box.position + piece.box.size * Vector3(0.5, 0, 0.5)
		if not tray.box.has_point(into * (piece.body.global_transform * foot)):
			continue
		piece.has_place = true
		piece.sit_on(tray)
		# At the rim a fingertip can brush the pot while the palm is on the tray.
		# Let distance decide, as it does for the dishes on the table.
		piece.priority = tray.priority
