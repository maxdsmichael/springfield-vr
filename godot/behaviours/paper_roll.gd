# Behaviour "paper_roll": a toilet roll on its holder. A strip of paper hangs from the roll. Spin the
# roll and more unrolls, or rolls back up. Take the end of the strip and pull: it comes off the roll
# with your hand, turning it. A sharp tug tears it: your hand is left holding a loose piece of paper,
# and a short end hangs from the roll again.
#
# The prop needs one part, in its room spec (rooms/half-bath/spec.json has one):
#   "moving paper roll"   the roll, with a "spin" whose axis runs along it (the shared Spin turns it)
# The strip and the torn pieces are drawn here. The strip hangs on the side of the roll facing into
# the room, over the top, as a roll should hang.
extends Node3D

const END := 0.05        # metres of paper hanging when the room starts, and after a tear
const HANGS := 0.55      # metres: spun out further than this, the rest piles on the floor out of sight
const LONGEST := 1.0     # metres: pulled out further than this, it tears by itself
const TUG := 1.0         # metres a second: pulled out faster than this, it tears
const WIDE := 0.1        # metres across
const THIN := 0.002      # metres thick, as drawn
const RUSTLE := 0.08     # metres unrolled between rustles
const KEEP := 8          # torn pieces left lying about at most: the oldest goes
const PAPER := Color(0.96, 0.95, 0.9)

var app: Node
var roll: Spin
var wide := WIDE                   # metres across: wider for a kitchen paper towel than a toilet roll
var length := END                  # metres of paper off the roll
var pieces: Array[Carried] = []    # torn off, newest last
var strip: MeshInstance3D          # the paper hanging from the roll
var end: Holdable                  # its free end, for a hand to take
var _centre: Vector3               # the middle of the roll, in the world
var _axis: Vector3                 # along the roll
var _front: Vector3                # from the roll's middle toward the room, level
var _radius := 0.05
var _unrolls := 1.0                # +1 or -1: which way the roll turns as paper comes off it
var _last_angle := 0.0
var _grip: Vector3                 # where the hand holds the strip's end, in the hand's frame
var _pulled := 0.0                 # how far it reached last step while held
var _speed := 0.0                  # how fast the hand has been pulling it out lately, metres a second
var _rustled := 0.0                # length at the last rustle
var _tearing := false


func setup(prop: Node3D, main: Node) -> void:
	app = main
	var part := prop.find_child("moving paper roll", true, false) as MeshInstance3D
	roll = part.find_children("*", "Spin", false, false)[0]
	var s: Array = House.extras(part).spin   # its axis, in Blender's axes (z up)
	_axis = Vector3(s[0], s[2], -s[1]).normalized()
	var box := part.global_transform * part.mesh.get_aabb()
	_centre = box.get_center()
	wide = clampf(box.size.dot(_axis.abs()), 0.09, 0.28)
	if wide > 0.2:
		PaperTowel.folded_mesh()
	var across := box.size - box.size * _axis.abs()   # its size square to the axle
	_radius = maxf(across.x, maxf(across.y, across.z)) / 2.0
	# Into the room: level and square to the axle, on the side where the room's floor mostly lies.
	_front = _axis.cross(Vector3.UP).normalized()
	if _front.dot(_floor_middle(prop) - _centre) < 0.0:
		_front = -_front
	_unrolls = signf(_axis.cross(Vector3.UP).dot(_front))   # turning so its top goes toward the room lets paper off
	strip = MeshInstance3D.new()
	strip.name = "paper strip"
	var sheet := BoxMesh.new()
	sheet.size = Vector3(1.0, 1.0, 1.0)
	strip.mesh = sheet
	var paint := StandardMaterial3D.new()
	paint.albedo_color = PAPER
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	strip.material_override = paint
	add_child(strip)
	var drawn: GDScript = load("res://lib/pc_shapes/bottles.gd") if Settings.pc_detail else null
	if drawn:
		drawn.strip(strip, wide, -_unrolls)
	# Its ink: the box's edges as screen-width lines. A silhouette hull would be stretched as thin as the
	# strip itself is, and not show.
	app.house.box_lines(strip, AABB(-Vector3.ONE / 2.0, Vector3.ONE))
	var tail := Node3D.new()   # the strip's free end, which the hand takes
	tail.name = "paper end"
	add_child(tail)
	if drawn:
		drawn.hem(tail, paint, wide, -_unrolls)
	end = Holdable.new()
	end.priority = 1   # a hand at the paper takes the paper, not the roll behind it
	end.measure = _reach
	tail.add_child(end)
	end.taken.connect(_on_taken)
	end.released.connect(_on_released)
	roll.taken.connect(func(_hand): set_physics_process(true))
	roll.spun.connect(func(_speed): set_physics_process(true))
	roll.stopped.connect(func(): set_physics_process(end.holder != null))
	_hang(_top() + Vector3.DOWN * length)
	set_physics_process(false)


static func _floor_middle(prop: Node3D) -> Vector3:
	var room: Node = prop
	while room.get_parent() and room.get_parent().name != "House":
		room = room.get_parent()
	for mi: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		if House.extras(mi).get("kind", "") == "floor":
			return (mi.global_transform * mi.mesh.get_aabb()).get_center()
	return prop.global_position


# Where the paper leaves the roll: its side facing the room, halfway up.
func _top() -> Vector3:
	return _centre + _front * (_radius + THIN)


# The strip, drawn straight from the roll to its end.
func _hang(tip: Vector3) -> void:
	var top := _top()
	var down := tip - top
	var long := maxf(down.length(), 0.005)
	var along := down / long
	var side := _axis - along * _axis.dot(along)
	side = side.normalized() if side.length() > 0.01 else _front.cross(along).normalized()
	strip.global_transform = Transform3D(Basis(side * wide, along * long, side.cross(along) * THIN), top + down / 2.0)
	end.part.global_transform = Transform3D(Basis(side, along, side.cross(along)), tip)


# A hand anywhere on the lowest few centimetres of the strip is on its end. Measured to the strip as it
# is, a flat band as wide as the paper, so a hand on the roll above it takes the roll and spins it.
func _reach(point: Vector3) -> float:
	var tip := end.part.global_position
	var top := _top()
	var up := (top - tip).limit_length(0.08)
	var t := clampf((point - tip).dot(up) / maxf(up.length_squared(), 0.0001), 0.0, 1.0)
	var off := point - (tip + up * t)
	var sideways := off.dot(_axis)
	return Vector2(maxf(absf(sideways) - wide / 2.0, 0.0), (off - _axis * sideways).length()).length()


func _on_taken(hand: XRController3D) -> void:
	_grip = hand.global_transform.affine_inverse() * end.part.global_position
	_pulled = (hand.global_transform * _grip).distance_to(_top())
	_speed = 0.0
	_last_angle = roll.angle()
	set_physics_process(true)


func _on_released(_hand: XRController3D) -> void:
	if _tearing:
		return
	_hang(_top() + Vector3.DOWN * minf(length, HANGS))


# While the roll turns or a hand holds the paper: the strip follows. On the physics clock, as hands are
# moved, so how fast a hand pulls is measured steadily.
func _physics_process(dt: float) -> void:
	var turned := roll.angle() - _last_angle
	_last_angle = roll.angle()
	if end.holder:
		var hand := end.holder.global_transform * _grip
		var reach := hand.distance_to(_top())
		var more := reach - _pulled
		_pulled = reach
		_speed = lerpf(_speed, more / dt, 0.5)
		if more > 0.0:   # pulled out: the roll turns to let it go
			length = maxf(length, reach)
			roll.spin_at(clampf(_unrolls * more / dt / _radius, -Spin.TOP_SPEED, Spin.TOP_SPEED))
			_last_angle = roll.angle()
		if reach > LONGEST or _speed > TUG:
			_tear(end.holder, hand)
			return
		_hang(hand)
	else:
		length = clampf(length + _unrolls * turned * _radius, END, LONGEST)
		_hang(_top() + Vector3.DOWN * minf(length, HANGS))
		if roll.holder == null and roll.speed() == 0.0 and absf(turned) < 0.0001:
			set_physics_process(false)
	if absf(length - _rustled) > RUSTLE:
		_rustled = length
		Sounds.play("paper_rustle", _top(), -6.0, randf_range(0.9, 1.15))


# It tears where it leaves the roll's short end: the rest is a loose piece, in the hand that pulled it.
func _tear(hand: XRController3D, tip: Vector3) -> void:
	var top := _top() + (tip - _top()).normalized() * END
	var piece := _piece(top, tip)
	roll.spin_at(0.0)   # what tore it is the roll not turning fast enough: it doesn't run on
	length = END
	_rustled = END
	_tearing = true
	app.grabber.take(hand, piece)
	_tearing = false
	_hang(_top() + Vector3.DOWN * END)
	Sounds.play("paper_tear", top)
	set_physics_process(false)


# A wide kitchen sheet bunches up under the hand as it comes free.
func _piece(top: Vector3, tip: Vector3) -> Carried:
	var carried: Carried
	if wide > 0.2:
		var pose := Transform3D(Basis(_axis, Vector3.UP, _axis.cross(Vector3.UP)), tip - Vector3.UP * 0.025)
		carried = PaperTowel.make_folded(self, pose)
	else:
		carried = _strip_piece(top, tip)
	pieces.append(carried)
	if pieces.size() > KEEP:
		_throw_away(pieces.pop_front())
	return carried


func _strip_piece(top: Vector3, tip: Vector3) -> Carried:
	var long := maxf(top.distance_to(tip), 0.03)
	var size := Vector3(wide, long, THIN * 2.0)
	var body := RigidBody3D.new()
	body.name = "Loose paper"
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(wide, long, 0.006)   # a little thicker than it looks, so it lies on things
	body.add_child(shape)
	var looks := MeshInstance3D.new()
	looks.mesh = BoxMesh.new()
	looks.mesh.size = size
	looks.material_override = strip.material_override
	if Settings.pc_detail:
		load("res://lib/pc_shapes/bottles.gd").torn(looks, size)
	body.add_child(looks)
	app.house.box_lines(body, AABB(-size / 2.0, size))
	var box := AABB(-size / 2.0, size)
	Matter.apply(body, box, {"material": "paper"})
	add_child(body)
	var along := (tip - top) / long
	var side := (_axis - along * _axis.dot(along)).normalized()
	body.global_transform = Transform3D(Basis(side, along, side.cross(along)), (top + tip) / 2.0)
	var carried := Carried.new()
	carried.box = box
	carried.kind = Matter.of({"material": "paper"})
	body.add_child(carried)
	return carried


# Torn toilet tissue can leave with a strong flush. A kitchen towel
# stays in the bowl until lifted out, just like a solid obstruction.
func flush_sheet(piece: Carried) -> void:
	if wide > .2 or not piece in pieces or piece.holder:
		return
	pieces.erase(piece)
	_throw_away(piece)


# A torn piece gone for good. The house forgets its ink lines too, so the outline setting never
# reaches for a piece that isn't there.
func _throw_away(piece: Carried) -> void:
	if piece.holder:
		app.grabber.release(piece.holder)
	for lines in piece.body.find_children("*", "MeshInstance3D", true, false):
		app.house.line_nodes.erase(lines)
	piece.body.queue_free()


# "Tidy the room": the torn pieces are gone and a short end hangs from the roll again. The roll
# itself goes back as it was built (every Spin does).
func tidy() -> void:
	for piece in pieces:
		_throw_away(piece)
	pieces.clear()
	length = END
	_rustled = END
	_last_angle = 0.0
	if end.holder:
		app.grabber.release(end.holder)
	_hang(_top() + Vector3.DOWN * END)
	set_physics_process(false)
