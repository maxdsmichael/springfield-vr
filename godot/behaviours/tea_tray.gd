# The cups and pot use separate models. Seat them just like loose parts of a single prop
# so they ride on the tray, come away in the hand and go back where the tray is now.
extends Node3D


func setup(prop: Node3D, _app: Node) -> void:
	var tray: Carried = prop.get_meta("carried")
	var room: Node = get_meta("room")
	for item in ["teapot", "tea cup south", "tea cup north"]:
		var mesh := room.find_child(item, true, false)
		if mesh and mesh.has_meta("carried"):
			var piece: Carried = mesh.get_meta("carried")
			piece.has_place = true
			piece.sit_on(tray)
			# At the rim a fingertip can brush the pot while the palm is on the tray.
			# Let distance decide, as it does for the dishes on the table.
			piece.priority = tray.priority
