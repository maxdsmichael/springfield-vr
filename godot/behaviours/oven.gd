# Behaviour "oven": the inside of the kitchen stove's oven (the room's "oven" prop, models/oven.glb).
#
# The spec builds it: a hollow cavity, an element ("oven element") and two wire racks on slides
# ("moving oven rack 1" and "... 2"). The oven door is the stove's ("moving oven door"), and the heat is
# the stove's too (behaviours/stove.gd lights the element).
#
# This keeps the racks and the fold-down door out of each other, the way the real things do it:
#   - A rack can be taken only while the door lies wide open (or the rack is already out).
#   - While a rack is out, the door stops against it. It can be lifted only as far as the rack's
#     nearest corner lets its inner face go, which is hardly at all with a rack right out. Push the
#     rack in and the door lifts further; pull a rack out under a part-lifted door and it presses the
#     door down flat.
# The dishwasher has the same door and racks, and uses this for them: `watch`.
extends Node3D

const WIDE := deg_to_rad(10.0)    # the door lies within this of fully open before a rack will come out
const SLACK := deg_to_rad(0.5)    # the door is put back on its stop once it is this far past it

var door: Hinge
var racks: Array[Slide] = []

var _pivot: Vector3      # a point on the door's hinge line, in the world
var _axis: Vector3       # along the hinge line: the door opens counter-clockwise about it
var _inward: Vector3     # out of the shut door's inner face, toward the racks
var _inner := 0.0        # how far that face stands from the hinge line, along _inward
var _corners := []       # for each rack, the eight corners of its box when it is in, in the world
var _outs: Array[Vector3] = []   # for each rack, the way it comes out, in the world


func setup(prop: Node3D, main: Node) -> void:
	var slides: Array[Slide] = []
	for part in prop.find_children("moving oven rack*", "", true, false):
		slides.append_array(part.find_children("*", "Slide", false, false))
	var door_part := prop.get_parent().find_child("moving oven door", true, false)
	if door_part:
		watch(door_part.find_children("*", "Hinge", false, false)[0], slides, main.house)


# Keep this door and these racks out of each other. Call it once, with the door shut and the racks in.
func watch(the_door: Hinge, the_racks: Array[Slide], house: Node) -> void:
	door = the_door
	racks = the_racks
	_measure()
	if Settings.pc_detail:   # the PC's finer models come in last, and their racks and liners reach a little further
		house.finished_loading.connect(_measure, CONNECT_ONE_SHOT)
	for rack in racks:
		rack.enabled = false   # behind a shut door
		rack.taken.connect(func(_hand): set_physics_process(true))
		rack.body.sleeping_state_changed.connect(_stirred.bind(rack.body))
	door.opened.connect(func(): set_physics_process(true))
	door.taken.connect(func(_hand): set_physics_process(true))
	door.body.sleeping_state_changed.connect(_stirred.bind(door.body))   # moved by anything else: a push, a thrown thing
	set_physics_process(false)


# Where the door's inner face and the racks' corners are, from the meshes as they are now.
func _measure() -> void:
	_corners.clear()
	_outs.clear()
	_inner = 0.0
	var mesh := door.part as MeshInstance3D
	var h: Array = House.extras(mesh).hinge   # two points on the hinge line: the part's frame, Blender's axes (z up)
	_pivot = mesh.global_transform * Vector3(h[0], h[2], -h[1])
	_axis = (mesh.global_transform * Vector3(h[3], h[5], -h[4]) - _pivot).normalized()
	for rack in racks:
		var s: Array = House.extras(rack.part).slide
		var out := (rack.part.global_basis * Vector3(s[0], s[2], -s[1])).normalized()
		_outs.append(out)
		_inward = (-out - _axis * (-out).dot(_axis)).normalized()
		var box := (rack.part as MeshInstance3D).mesh.get_aabb()
		var corners: Array[Vector3] = []
		for i in 8:
			corners.append(rack.part.global_transform * box.get_endpoint(i))
		_corners.append(corners)
	var door_box := mesh.mesh.get_aabb()
	for i in 8:
		_inner = maxf(_inner, (mesh.global_transform * door_box.get_endpoint(i) - _pivot).dot(_inward))


func _stirred(body: RigidBody3D) -> void:
	if not body.sleeping:
		set_physics_process(true)


# How far open the door must stay, in radians, for its inner face to clear every rack that is out.
# Open by `a`, that face looks along _inward turned by `a` about the hinge. A rack's corner, seen
# along the hinge line, is `reach` from the line at the angle `turn`: it is clear of the face while
# reach * cos(a - turn) is at least _inner, so from turn - acos(_inner / reach) on.
func stop() -> float:
	var least := 0.0
	var across := _axis.cross(_inward)
	for i in racks.size():
		if racks[i].offset() <= Slide.LATCHED:
			continue
		for corner: Vector3 in _corners[i]:
			var v := corner + _outs[i] * racks[i].offset() - _pivot
			var reach := Vector2(v.dot(_inward), v.dot(across)).length()
			if reach <= _inner:
				return door.high   # right by the hinge: only the door lying wide open clears it
			least = maxf(least, atan2(v.dot(across), v.dot(_inward)) - acos(_inner / reach))
	return clampf(least, 0.0, door.high)


func _physics_process(_dt: float) -> void:
	var a := door.angle()
	door.low = stop()
	if a < door.low - SLACK:   # a rack pulled out under it, or the door let fall on one
		door.set_angle(door.low)
	var busy := door.holder != null or not (door.body.freeze or door.body.sleeping)
	for rack in racks:
		rack.enabled = a > door.high - WIDE or rack.offset() > Slide.LATCHED
		busy = busy or rack.holder != null or not (rack.body.freeze or rack.body.sleeping)
	if not busy:
		set_physics_process(false)


func tidy() -> void:
	for rack in racks:
		rack.set_offset(0.0)
		rack.enabled = false
	if door:
		door.low = 0.0
