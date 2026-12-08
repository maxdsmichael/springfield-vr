# The fridge: two doors that swing open, the fridge below and the freezer above.
#
# Parts it expects in the prop (split off in the room's spec.json):
#   "moving fridge door", "moving freezer door"   each door with its handle and whatever is stuck on it
#   "fridge front"                                 the game's solid wall behind the doors, which is hidden
#
# The doors swing on hinges given in the spec (lib/interact/hinge.gd): this script never touches the
# hands. It adds what is the fridge's own: a pale liner with shelves inside, drawn in ink like the
# rest of the house, the cabinet's front face round the two openings (so nothing shows through the gaps
# round the shut doors), and the click as a door shuts. Nothing in there can be picked up yet.
extends Node3D

const WALL := 0.035                  # thickness of the cabinet around the liner
const LINER := Color(0.87, 0.93, 0.9)
const SHELF := Color(0.72, 0.86, 0.9)

var app: Node
var fridge: Node3D
var click: AudioStreamPlayer3D


func setup(prop: Node3D, main: Node) -> void:
	app = main
	fridge = prop
	assert(fridge.global_basis.is_equal_approx(Basis.IDENTITY), "fridge: must not be rotated for now (it faces west)")
	var front := fridge.find_child("fridge front", true, false) as Node3D
	if front:
		front.visible = false
	var cabinet: AABB = fridge.global_transform * (fridge as MeshInstance3D).mesh.get_aabb()
	var face: AABB = front.global_transform * (front as MeshInstance3D).mesh.get_aabb()
	var openings := []
	click = AudioStreamPlayer3D.new()
	click.stream = load("res://sounds/knob_click.wav")
	add_child(click)
	for spec in [["moving fridge door", 2], ["moving freezer door", 1]]:
		var node := fridge.find_child(spec[0], true, false) as MeshInstance3D
		assert(node != null, "fridge: the prop has no part called \"%s\"" % spec[0])
		var box: AABB = node.global_transform * node.mesh.get_aabb()
		face = face.merge(box.grow(-0.004))
		openings.append(_inside(box, cabinet, spec[1]))
		var hinge: Hinge = node.find_children("*", "Hinge", false, false)[0]
		hinge.shut.connect(click.play)
		if FileAccess.file_exists(Media.QUEST_DIR + "fridge_open"):   # test hook, like the TV's autostart: both doors start open
			hinge.set_angle(deg_to_rad(80.0))
	click.global_position = fridge.global_position + Vector3(0, 1.0, 0)
	face = face.grow(-0.002)   # just inside the cabinet's own sides: level with them, the two would flicker
	# The front face: bands across, under, between and over the openings, and a strip down each side of each.
	var x: float = openings[0][0].x
	var up := face.position.y
	for opening in openings + [[Vector3(0, face.end.y, 0)]]:
		_slab(Vector3(x, up, face.position.z), Vector3(x, opening[0].y, face.end.z))
		if opening.size() == 2:
			_slab(Vector3(x, opening[0].y, face.position.z), Vector3(x, opening[1].y, opening[0].z))
			_slab(Vector3(x, opening[0].y, opening[1].z), Vector3(x, opening[1].y, face.end.z))
			up = opening[1].y


func _slab(low: Vector3, high: Vector3) -> void:
	var slab := MeshInstance3D.new()
	slab.mesh = BoxMesh.new()
	slab.mesh.size = high - low + Vector3(0.004, 0, 0)
	slab.material_override = _paint(LINER)
	add_child(slab)
	slab.global_position = (low + high) / 2.0 + Vector3(0.003, 0, 0)   # clear of the backs of the doors, or the two flicker


# The compartment behind a door: a pale box seen from inside, with shelves. Returns its low and high corners.
func _inside(door: AABB, cabinet: AABB, shelves: int) -> Array:
	var low := Vector3(door.end.x + 0.002, door.position.y + WALL, door.position.z + WALL + 0.02)
	var high := Vector3(cabinet.end.x - WALL, door.end.y - WALL, door.end.z - WALL)
	var liner := MeshInstance3D.new()
	liner.mesh = BoxMesh.new()
	liner.mesh.size = high - low
	liner.mesh.flip_faces = true   # you look at it from inside
	liner.material_override = _paint(LINER)
	add_child(liner)
	liner.global_position = (low + high) / 2.0
	app.house.box_lines(liner, AABB(-liner.mesh.size / 2.0, liner.mesh.size))
	for i in shelves:
		var shelf := MeshInstance3D.new()
		shelf.mesh = BoxMesh.new()
		shelf.mesh.size = Vector3(high.x - low.x - 0.03, 0.015, high.z - low.z)
		shelf.material_override = _paint(SHELF)
		add_child(shelf)
		shelf.global_position = Vector3((low.x + high.x) / 2.0 + 0.015, lerpf(low.y, high.y, (i + 1.0) / (shelves + 1.0)), (low.z + high.z) / 2.0)
		app.house.outline(shelf)
		app.house.box_lines(shelf, AABB(-shelf.mesh.size / 2.0, shelf.mesh.size))
	return [low, high]


func _paint(colour: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 1.0
	mat.albedo_color = colour
	return mat
