# The fridge: two doors that swing open, the fridge below and the freezer above.
#
# Parts it expects in the prop (split off in the room's spec.json):
#   "moving fridge door", "moving freezer door"   each door with its handle and whatever is stuck on it
#   "fridge front"                                 the game's solid wall behind the doors, which is hidden
#
# How it feels: take a door anywhere (grip or trigger) and swing it. It turns on its hinge, on the side
# away from the handle, and stays where you leave it. Nearly shut, it pulls itself closed with a click.
# Inside is a pale liner with shelves. Nothing in there can be picked up yet.
extends Node3D

const GRAB := 0.07                   # how near the hand must be to a door to take it
const OPEN_MAX := deg_to_rad(115.0)
const PULLS_SHUT := deg_to_rad(6.0)  # let go inside this angle and the door closes itself
const WALL := 0.035                  # thickness of the cabinet around the liner
const LINER := Color(0.87, 0.93, 0.9)
const SHELF := Color(0.72, 0.86, 0.9)

var app: Node
var fridge: Node3D
var doors := []          # {node, rest, hinge, angle, box}
var held := {}           # controller -> {door, offset, anchor}
var was_squeezing := {}
var grab_window := {}    # see Hands.wants_to_grab
var click: AudioStreamPlayer3D


func setup(prop: Node3D, main: Node) -> void:
	app = main
	fridge = prop
	assert(fridge.global_basis.is_equal_approx(Basis.IDENTITY), "fridge: must not be rotated for now (it faces west)")
	var front := fridge.find_child("fridge front", true, false) as Node3D
	if front:
		front.visible = false
	var cabinet: AABB = fridge.global_transform * (fridge as MeshInstance3D).mesh.get_aabb()
	click = AudioStreamPlayer3D.new()
	click.stream = load("res://sounds/knob_click.wav")
	add_child(click)
	for spec in [["moving fridge door", 2], ["moving freezer door", 1]]:
		var node := fridge.find_child(spec[0], true, false) as MeshInstance3D
		assert(node != null, "fridge: the prop has no part called \"%s\"" % spec[0])
		var box: AABB = node.global_transform * node.mesh.get_aabb()
		# The hinge is the door's inner edge on the south side (+z); the handle is on the north side.
		var hinge := Vector3(box.end.x, box.position.y, box.end.z)
		doors.append({"node": node, "rest": node.global_transform, "hinge": hinge, "angle": 0.0, "box": node.mesh.get_aabb()})
		_inside(box, cabinet, spec[1])
	click.global_position = doors[0].hinge
	if FileAccess.file_exists(Media.QUEST_DIR + "fridge_open"):   # test hook, like the TV's autostart: both doors start open
		for d: Dictionary in doors:
			d.angle = deg_to_rad(80.0)


# The compartment behind a door: a pale box seen from inside, with shelves.
func _inside(door: AABB, cabinet: AABB, shelves: int) -> void:
	var low := Vector3(door.end.x + 0.002, door.position.y + WALL, door.position.z + WALL + 0.02)
	var high := Vector3(cabinet.end.x - WALL, door.end.y - WALL, door.end.z - WALL)
	var liner := MeshInstance3D.new()
	liner.mesh = BoxMesh.new()
	liner.mesh.size = high - low
	liner.mesh.flip_faces = true   # you look at it from inside
	liner.material_override = _paint(LINER)
	add_child(liner)
	liner.global_position = (low + high) / 2.0
	for i in shelves:
		var shelf := MeshInstance3D.new()
		shelf.mesh = BoxMesh.new()
		shelf.mesh.size = Vector3(high.x - low.x - 0.03, 0.015, high.z - low.z)
		shelf.material_override = _paint(SHELF)
		add_child(shelf)
		shelf.global_position = Vector3((low.x + high.x) / 2.0 + 0.015, lerpf(low.y, high.y, (i + 1.0) / (shelves + 1.0)), (low.z + high.z) / 2.0)
		var outline := MeshInstance3D.new()
		outline.mesh = shelf.mesh
		outline.material_override = app.house.ink_material
		shelf.add_child(outline)
		app.house.ink_nodes.append(outline)


func _paint(colour: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 1.0
	mat.albedo_color = colour
	return mat


func tidy() -> void:   # "Tidy the room": doors shut
	for d: Dictionary in doors:
		d.angle = 0.0
	_place()


# The hand's angle about a door's hinge, seen from above: 0 along the shut door, growing as it opens.
func _hand_angle(c: XRController3D, d: Dictionary) -> float:
	var from_hinge: Vector3 = c.global_position - d.hinge
	return atan2(-from_hinge.x, -from_hinge.z)


func _place() -> void:
	for d: Dictionary in doors:
		d.node.global_transform = Transform3D(Basis(Vector3.UP, d.angle), d.hinge) * Transform3D(Basis.IDENTITY, -d.hinge) * d.rest


func _process(_dt: float) -> void:
	for c: XRController3D in app.hands:
		var squeeze := Hands.squeezing(c, 0.4 if held.has(c) else 0.6)
		if not held.has(c) and Hands.wants_to_grab(c, squeeze, was_squeezing.get(c, false), grab_window):
			_grab(c)
		elif not squeeze and held.has(c):
			_release(c)
		was_squeezing[c] = squeeze
		if held.has(c):
			var h: Dictionary = held[c]
			h.door.angle = clampf(_hand_angle(c, h.door) - h.offset, 0.0, OPEN_MAX)
	_place()


func _grab(c: XRController3D) -> void:
	for d: Dictionary in doors:
		if held.values().any(func(h): return h.door == d):
			continue
		var nearest := Hands.reach(c, func(p: Vector3) -> float:
			var local: Vector3 = d.node.global_transform.affine_inverse() * p
			return local.distance_to(local.clamp(d.box.position, d.box.end)))
		if nearest < GRAB:
			held[c] = {"door": d, "offset": _hand_angle(c, d) - d.angle, "anchor": Hands.hold_on(c, d.node, self)}
			Hands.buzz(c, 0.3, 0.04)
			return


func _release(c: XRController3D) -> void:
	var h: Dictionary = held[c]
	Hands.let_go(c, h.anchor, self)
	held.erase(c)
	if h.door.angle > 0.0 and h.door.angle < PULLS_SHUT:
		h.door.angle = 0.0
		click.play()
		Hands.buzz(c, 0.5, 0.05)
