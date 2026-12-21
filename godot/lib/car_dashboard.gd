# Both parked cars keep their mechanical instruments. The sedan has
# burgundy vinyl and nickel trim, the wagon has tan vinyl and brass trim.
extends "res://lib/car_panel.gd"

const Trim := preload("res://lib/car_trim.gd")
const SWITCH := Vector3(-674, 750, -492)
const WASH := Vector3(-674, 684, -492)
const LOW := Vector3(-619, 688, -492)
const WASH_LIGHT := Vector3(-498, 911, -468)
const BEAM_LIGHT := Vector3(-350, 911, -468)
const GLOVE_BOX := Vector3(443, 717, -443)
const FACE := Color("#27384A")
const MINT := Color("#A9F3E8")
const WATER := Color("#47C3FC")

var sedan: bool
var wood: Color
var pad: Color
var trim: Color
var enamel: Color
var vent: Knob
var glove_box: Hinge
var _louvers: MeshInstance3D
var radio_paint := material()


func _init(is_sedan: bool) -> void:
	super()
	sedan = is_sedan
	wood = Color("#B86748" if sedan else "#965039")
	pad = Color("#75445D" if sedan else "#AA6653")
	trim = Color("#E4CDD1" if sedan else "#F5C17C")
	enamel = Color("#326389" if sedan else "#286A73")


func build(frame: Node3D) -> void:
	panel(Vector3(0,750,-520), 1494,288,30,80, wood, 9)
	panel(Vector3(0,894,-505), 1492,44,20,195, pad, 12)
	panel(Vector3(0,874,-503), 1476,7,3,18, trim)
	panel(Vector3(0,619,-511), 1466,33,15,34, pad, 8)
	panel(Vector3(0,635,-510), 1461,5,2,16, trim)
	_woodgrain(Vector3(-401,709,-519), 298, 112)
	_woodgrain(Vector3(436,708,-519), 524, 128)
	_cluster(frame)
	_switch_plate(frame)
	_vent_socket(Vector3(-685,834,-505), 96)
	_passenger_side()
	_console()
	var body := finish(frame, "dashboard and instruments")
	# Keep hands out of the dashboard. Do not give each printed line
	# or the inside of each instrument a triangle in the physics world.
	var fixed := StaticBody3D.new()
	fixed.collision_layer = Layers.HAND_WORLD
	fixed.collision_mask = 0
	fixed.set_meta("surface", "plastic")
	body.add_child(fixed)
	_solid(fixed, Vector3(0,750,-552), Vector3(1478,278,65))
	_solid(fixed, Vector3(-425,867,-511), Vector3(400,166,72))
	_solid(fixed, Vector3(-661,716,-510), Vector3(136,140,24))
	_compartment(frame)
	_vents(frame)


func _solid(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size * .001
	collision.shape = box
	collision.position = at * .001
	body.add_child(collision)


func _woodgrain(at: Vector3, width: float, height: float) -> void:
	for i in 10:
		var start := at + Vector3(-width*.5, (i-4.5)*height/10.0, 0)
		var points := PackedVector2Array()
		for j in 12:
			points.append(Vector2(width * j/11.0, sin(i*.47 + j*.9)*2 + cos(i+j*1.3)))
		stroke(start, points, 1.8 if i % 3 == 0 else 1.0, wood.darkened(.12) if i % 2 else wood.lightened(.09))


func _cluster(frame: Node3D) -> void:
	var centre := Vector3(-424,868,-480)
	panel(centre, 410,189,39,122, pad, 13)
	panel(centre + Vector3.BACK*5, 398,176,35,13, trim, 4)
	panel(centre + Vector3.BACK*9, 389,167,30,9, INK, 4)
	panel(Vector3(-424,952,-465), 355,36,16,129, pad, 10)
	panel(Vector3(-424,941,-464), 351,8,3,14, INK, 2)
	for side in [-1,1]:
		screw(Vector3(-424+side*175,805,-469), side*.48)
		screw(Vector3(-424+side*175,921,-469), side*1.1)
	# Recess the three glass faces. The spokes pass just in front.
	_gauge(frame, Vector3(-424,866,-468), 71, 0)
	_gauge(frame, Vector3(-553,863,-468), 48, -1)
	_gauge(frame, Vector3(-295,863,-468), 48, 1)
	# The steering wheel can hide the switch lamp from the driver's seat.
	# Repeat its symbol between the dials without adding another draw.
	for light: Vector3 in [WASH_LIGHT, BEAM_LIGHT]:
		disc(light, 15, 4, SLATE)
		disc(light + Vector3.BACK, 13, 1, BLACK)
	_headlamp(BEAM_LIGHT + Vector3.BACK*2, Color("#5CAEAA"))
	var gear := Vector3(-424,830,-463)
	panel(gear, 76,13,3,3, BLACK)
	Trim.letter(frame, "P  R  N  D  2  1", (gear + Vector3.BACK)*.001, .008)
	panel(gear + Vector3(-29,-5,1), 8,2,.9,1, RED, .4, .8)


func _gauge(frame: Node3D, at: Vector3, r: float, side: int) -> void:
	disc(at, r+2, 7, BLACK)
	ring(at, r+1, r-3, trim, 4)
	ring(at + Vector3.BACK*4, r-3, r-5, EDGE)
	ring(at + Vector3.BACK*4, r-5, r-7, SLATE, -2)
	disc(at + Vector3.BACK*2, r-7, 0, FACE)
	at.z += 2.6
	var count := 40 if side == 0 else 12
	var start := 2.16 if side == 0 else 1.48
	for i in count+1:
		var major := i % (5 if side == 0 else 3) == 0
		var dir := Vector2(0,1).rotated(start - start * 2 * i / count)
		var danger := (side == 1 and i >= count - 2) or (side == -1 and i <= 2)
		line(at, dir * (r-10), dir * (r-(18 if major else 14)), 2.4 if major else 1.3, RED if danger else CREAM, .69)
		if side == 0 and i % 10 == 0:
			var number := at + Vector3(dir.x,dir.y,.02)*(r-27)
			if i == 0 or i == count:
				number.y += 8  # let the parked needle sit below the zero
			Trim.letter(frame, str(i*2), number*.001, .010)
	if side == 0:
		panel(at + Vector3(0,22,.4), 53,14,2,1, BLACK)
		panel(at + Vector3(21,22,.7), 9,13,1,1, RED, .4, .4)
		Trim.letter(frame, "0 7 4 2  6", (at + Vector3(0,22,1.4))*.001, .009)
		Trim.letter(frame, "MPH", (at + Vector3(0,-16,.5))*.001, .009)
	elif side == -1:
		Trim.letter(frame, "E           F", (at + Vector3(0,-9,.5))*.001, .011)
		var pump := at + Vector3(-2,-19,.6)
		panel(pump, 10,13,1,1, CREAM, .4, .54)
		panel(pump + Vector3(0,2,.4), 7,5,.8,0, FACE)
		stroke(pump, [Vector2(4,0),Vector2(7,0),Vector2(8,-5),Vector2(10,-5),Vector2(10,4),Vector2(7,7)], 1.8, CREAM, .56)
	else:
		Trim.letter(frame, "C           H", (at + Vector3(0,-9,.5))*.001, .011)
		var temp := at + Vector3(0,-18,.6)
		disc(temp, 3, 0, CREAM, .6)
		line(temp, Vector2.ZERO, Vector2(0,9), 2.6, CREAM, .6)
		for i in 2:
			line(temp, Vector2(0,4+4*i), Vector2(4,4+4*i), 1.4, CREAM, .6)
			var wave := temp + Vector3.DOWN*(5+3*i)
			stroke(wave, [Vector2(-9,0),Vector2(-4,1.4),Vector2(0,0),Vector2(4,1.4),Vector2(9,0)], 1.3, CREAM, .6)
	var angle := 2.16 if side == 0 else (-.44 if side == -1 else 1.14)
	var arrow := Vector2(0,1).rotated(angle)
	line(at + Vector3(1,-1,1.8), -arrow*10, arrow*(r-13), 4, BLACK)
	line(at + Vector3.BACK*2.5, -arrow*10, arrow*(r-13), 3.4, RED, .85)
	disc(at + Vector3.BACK*3, 7, 3, INK)
	disc(at + Vector3.BACK*4, 5.3, 1, trim)
	disc(at + Vector3.BACK*4.6, 3.6, .7, SLATE)


func _switch_plate(frame: Node3D) -> void:
	var at := Vector3(-663,717,-502)
	panel(at, 144,155,19,27, INK, 6)
	panel(at + Vector3.BACK*3, 136,147,15,6, trim, 3)
	panel(at + Vector3.BACK*6, 129,140,12,6, SLATE, 3)
	panel(at + Vector3.BACK*7, 120,131,9,5, INK, 2)
	for x in [-55,55]:
		for y in [-59,59]:
			screw(at + Vector3(x,y,8), .12*x + .09*y)
	# The switch surrounds are fixed. The finger moves each face and
	# everything printed on it, revealing the edges of the socket.
	panel(WASH - Vector3.BACK, 79,53,11,7, trim, 2)
	panel(WASH + Vector3.BACK, 75,49,9,4, BLACK)
	disc(SWITCH - Vector3.BACK, 29, 5, BLACK)
	ring(SWITCH - Vector3.BACK, 28,24, trim,3)
	ring(SWITCH + Vector3.BACK*2, 24,22, INK,-1)
	for i in 11:
		var dir := Vector2(0,1).rotated(-1.86+.372*i)
		line(SWITCH - Vector3.BACK*2, dir*30, dir*(35 if i % 5 == 0 else 33), 1.6, CREAM, .55)
	# A fluted amber lens still has a dark socket when the tank is full.
	disc(LOW, 13, 5, BLACK)
	ring(LOW, 12,10, trim, 2)
	disc(LOW + Vector3.BACK, 10, 1, Color("#784127"))
	ring(LOW + Vector3.BACK*1.2, 9.6,8.2, Color("#AB6240"), .8)
	Trim.letter(frame, "LOW", (LOW + Vector3(0,-19,2))*.001, .0075, trim)
	for i in 3:
		var p := SWITCH + Vector3(49,5-i*5,-2)
		line(p, Vector2(-10,0), Vector2(10,0), 2.4, MINT, .98)
	disc(SWITCH + Vector3(34,0,-2), 3.2, 1, MINT, 1.0)


func warning(frame: Node3D) -> MeshInstance3D:
	disc(Vector3.ZERO, 9.6, .8, Color("#FF8025"), .94)
	ring(Vector3.ZERO, 9.6,8, Color("#EA5216"), 1, .82)
	for i in 5:
		var x := (i-2) * 3.0
		var y := sqrt(63.0 - x*x)
		line(Vector3.BACK, Vector2(x,-y), Vector2(x,y), 1.1, Color("#FFCA52"), .86)
	disc(Vector3(-3,4,1.2), 1.9, 0, CREAM, .91)
	var origin := LOW + Vector3.BACK*2.4
	var at := WASH_LIGHT + Vector3.BACK*2 - origin
	var amber_ink := Color("#FFAD28")
	stroke(at, [Vector2(-7,-6),Vector2(-10,2),Vector2(0,4),Vector2(10,2),Vector2(7,-6),Vector2(0,-5),Vector2(-7,-6)], 1.8, amber_ink, .97)
	for side in [-1,0,1]:
		line(at, Vector2(2*side,5), Vector2(5*side,9), 1.7, amber_ink, .97)
	var part := finish(frame, "low washer warning", origin)
	var amber := material()
	amber.set_shader_parameter("powered", true)
	part.material_override = amber
	return part


func washer(frame: Node3D) -> MeshInstance3D:
	panel(Vector3(0,0,12), 69,43,7,23, BLACK, 3)
	panel(Vector3(0,0,16), 68,42,7,7, enamel, 3)
	panel(Vector3(0,0,17), 61,35,6,4, enamel.lightened(.07), 1)
	for x in [-1,1]:
		for i in 3:
			var grip := Vector3(x*24, 5-i*5, 18)
			panel(grip, 6,2,.9,1.5, WATER, .5)
	# Match the windscreen and three arcs embossed in the blue filler cap.
	var p := Vector3(0,3,17.5)
	stroke(p, [Vector2(-12,-5),Vector2(-17,4),Vector2(0,7),Vector2(17,4),Vector2(12,-5),Vector2(0,-3),Vector2(-12,-5)], 1.9, CREAM, .69)
	line(p, Vector2(0,-3),Vector2(-7,3), 2, CREAM, .69)
	for side in [-1,0,1]:
		line(p, Vector2(side*4,8), Vector2(side*8,11), 1.5, CREAM, .7)
		disc(p + Vector3(side*11,13,0), 1.1, 0, WATER, .75)
	var part := finish(frame, "moving washer", WASH)
	Trim.letter(part, "WASH", Vector3(0,-.0098,.0176), .0088)
	return part


func _knurled(r: float, colour: Color) -> void:
	disc(Vector3(0,0,11), r, 27, colour)
	for i in 36:
		var a := TAU*i/36
		var axis := Vector3(cos(a),sin(a),0)
		var edge := Vector3(-axis.y,axis.x,0)*.83
		var p := axis * (r+.3)
		_ink(colour.lightened(.21), 0.0, .52)
		_quad(p-edge-Vector3.BACK*10, p-edge+Vector3.BACK*10, p+edge+Vector3.BACK*10, p+edge-Vector3.BACK*10)
	ring(Vector3.BACK*11, r,r-2, trim,2)
	disc(Vector3.BACK*12, r-2, 1, BLACK)
	ring(Vector3.BACK*12, r-3,r-4, SLATE,1)


func headlights(frame: Node3D) -> MeshInstance3D:
	_knurled(20, SLATE)
	_headlamp(Vector3.BACK*13.2, MINT)
	return finish(frame, "moving car headlights", SWITCH + Vector3.BACK*5)


func _headlamp(p: Vector3, colour: Color) -> void:
	stroke(p, [Vector2(-1,-7),Vector2(-1,7),Vector2(5,6),Vector2(9,3),Vector2(9,-3),Vector2(5,-6),Vector2(-1,-7)], 2.1, colour, .96)
	for i in 3:
		line(p, Vector2(-4,4-4*i), Vector2(-11,2-4*i), 1.8, colour, .96)


func _vent_socket(at: Vector3, width: float) -> void:
	panel(at, width,60,10,22, pad.darkened(.46), 4)
	panel(at + Vector3.BACK*3, width-6,54,8,6, trim, 2)
	panel(at + Vector3.BACK*5, width-10,50,7,5, BLACK, 2)
	for i in 7:
		var x := (i-3) * (width-24)/6.0
		panel(at + Vector3(x,0,5.7), 2.5,43,1,2, SLATE)
	if width < 100:
		_slats(at + Vector3.BACK*8, width-17)


func _slats(at: Vector3, width: float) -> void:
	for i in 4:
		var centre := at + Vector3(0, 10*i-15, 0)
		panel(centre, width,5,2,7, SLATE.lightened(.12))
		line(centre + Vector3(0,1,.3), Vector2(4-width*.5,0), Vector2(width*.5-4,0), 1.1, STEEL)
	panel(at + Vector3(8,0,4), 10,33,3,6, trim, 1.6)
	for i in 4:
		line(at + Vector3(8,4*i-6,4.2), Vector2(-3,0), Vector2(3,0), 1, INK)


func _passenger_side() -> void:
	for i in [-1,0,1]:
		_vent_socket(Vector3(443+i*164,834,-505), 157)
	panel(GLOVE_BOX + Vector3(0,0,-73), 495,146,16,6, INK, 2)
	for side in [-1,1]:
		panel(GLOVE_BOX + Vector3(242*side,0,-8), 21,149,9,72, pad, 4)
		panel(GLOVE_BOX + Vector3(0,69*side,-8), 489,15,6,72, pad, 3)
		# The lower hinge straps overlap the sill and wrap the pivot line.
		panel(GLOVE_BOX + Vector3(141*side,-72,6), 69,11,4,25, pad.darkened(.36))
		panel(GLOVE_BOX + Vector3(141*side,-70,9), 54,8,3,12, STEEL)


func _compartment(frame: Node3D) -> void:
	# The back, shelf and returns leave a real pocket for small loose things.
	var shelf := StaticBody3D.new()
	shelf.collision_layer = Layers.HAND_WORLD | Layers.WORLD
	shelf.collision_mask = 0
	shelf.set_meta("surface", "plastic")
	frame.add_child(shelf)
	_solid(shelf, GLOVE_BOX + Vector3(0,0,-78), Vector3(495,146,10))
	for side in [-1,1]:
		_solid(shelf, GLOVE_BOX + Vector3(242*side,0,-43), Vector3(21,149,70))
		_solid(shelf, GLOVE_BOX + Vector3(0,69*side,-43), Vector3(489,15,70))

	var lid := Vector3.ZERO
	panel(lid, 483,138,14,8, INK, 3)
	panel(lid + Vector3.BACK*3, 479,135,13,7, trim, 2)
	panel(lid + Vector3.BACK*6, 471,127,12,8, wood, 4)
	_woodgrain(lid + Vector3.BACK*6.5, 447, 103)
	panel(lid + Vector3(0,31,9), 117,48,12,7, pad.darkened(.47), 4)
	panel(lid + Vector3(0,31,10), 99,36,10,4, INK)
	panel(lid + Vector3(0,40,19), 104,18,6,16, trim, 4)
	line(lid + Vector3(0,42,19.5), Vector2(-44,0), Vector2(44,0), 2, EDGE)
	disc(lid + Vector3(0,18,14), 8, 5, STEEL)
	disc(lid + Vector3(0,18,15), 6, 1, EDGE)
	panel(lid + Vector3(0,18,16), 2.6,9,1,2, BLACK)
	var door := finish(frame, "glove compartment lid", GLOVE_BOX)
	# A molded tray on the reverse comes to rest level when folded down.
	panel(Vector3.ZERO, 478,134,13,6, SLATE, 3)
	for side in [-1,1]:
		var cup := Vector3(146*side,0,1)
		disc(cup, 47, 1, INK)
		ring(cup, 47,43, trim, 2)
		ring(cup + Vector3.BACK*2, 43,39, pad.darkened(.3), -1.5)
		disc(cup + Vector3.BACK, 39, 1, BLACK)
		screw(Vector3(216*side,45,1))
	for i in 6:
		panel(Vector3(0,i*13-32.5,2), 141,5,2,3, INK)
	var tray := finish(door, "glove compartment tray", Vector3(0,0,-8))
	tray.rotation.y = PI
	glove_box = Hinge.new()
	door.add_child(glove_box)
	glove_box.build(Vector3(0,-.069,0), Vector3(.22,-.069,0), [0,90], frame)
	glove_box.stay_open_within = deg_to_rad(10)
	glove_box.body.set_meta("surface", "plastic")
	glove_box.opened.connect(func(): Sounds.play("knob_click", door.global_position, -12, .82))
	glove_box.shut.connect(func(): Sounds.play("knob_chunk", door.global_position, -9, .95))


func _console() -> void:
	panel(Vector3(-30,754,-493), 386,279,23,52, pad, 12)
	panel(Vector3(-30,751,-490), 375,266,19,10, trim, 3)
	panel(Vector3(-30,751,-487), 368,259,16,8, INK, 3)
	panel(Vector3(-30,670,-481), 345,78,10,9, SLATE, 4)
	panel(Vector3(-30,670,-478), 334,68,8,8, BLACK, 2)
	# Speaker grille and the mechanical thumb dial for the linked vents.
	for i in 11:
		for slot in 3:
			var p := Vector3(-140+slot*61,645+5*i,-477)
			line(p, Vector2(-27,0), Vector2(27,0), 2.5, SLATE)
	var dial := Vector3(69,670,-475)
	disc(dial, 31, 4, INK)
	for i in 9:
		var dir := Vector2(0,1).rotated(-1.95 + i*.4875)
		line(dial + Vector3.BACK, dir*24, dir*(30 if i%2 == 0 else 27), 2, CREAM, .62)
	for side in [-1,1]:
		var centre := dial + Vector3(45*side,-8,0)
		var y: float = side*6
		stroke(centre, [Vector2(-6,-y), Vector2(0,0), Vector2(6,-y)], 2, MINT, .65)


# All three passenger grilles share one linkage and one moving mesh.
# The knob turns a little beyond a quarter turn either way.
func _vents(frame: Node3D) -> void:
	for i in [-1,0,1]:
		_slats(Vector3(i*164,0,0), 138)
	_louvers = finish(frame, "vent vanes", Vector3(443,834,-491))
	_knurled(19, SLATE)
	line(Vector3.BACK*13, Vector2(0,6),Vector2(0,17), 3.2, MINT, .8)
	var dial := finish(frame, "moving air direction", Vector3(69,670,-461))
	Trim.solid(dial)
	Trim.letter(frame, "AIR", Vector3(.024,.686,-.473), .0085)
	vent = Knob.new()
	vent.axis = Vector3.FORWARD
	vent.low = -1.95
	vent.high = 1.95
	vent.ticks = 8
	dial.add_child(vent)
	vent.within = .047
	vent.turned.connect(_aim)


func _aim(_way: int) -> void:
	_louvers.rotation.x = vent.angle * .24


func tidy() -> void:
	vent.turn_to(0)
	_aim(0)
	glove_box.tidy()


func wheel(frame: Node3D, hub: Vector3, tilt: Basis) -> MeshInstance3D:
	# Build in the wheel's plane and tilt the entire assembly onto the
	# existing steering column. Both shoulders share a leather half-grip.
	disc(Vector3(0,0,-40), 24, 129, INK)
	disc(Vector3(0,0,-21), 43, 26, INK)
	disc(Vector3(0,0,-14), 51, 18, SLATE)
	disc(Vector3(0,0,7), 53, 22, INK)
	ring(Vector3(0,0,7), 53,48, trim, 4)
	for side in [-1,1]:
		if side == 1 and not sedan:
			continue
		var stalk := Vector3(109*side,12,-48)
		panel(stalk, 179,12,5,15, STEEL, 3)
		panel(stalk + Vector3(79*side,0,4), 55,25,9,23, INK, 5)
		for j in 3:
			panel(stalk + Vector3((92+4*j)*side,0,5), 2,18,.9,3, SLATE)
		stroke(stalk + Vector3(74*side,0,5), [Vector2(-3*side,5),Vector2(3*side,0),Vector2(-3*side,-5)], 2, CREAM)
	for side in [-1,1]:
		panel(Vector3(93*side,0,5), 131,35,12,22, pad.darkened(.36), 5)
		panel(Vector3(94*side,0,7), 98,21,8,6, trim, 3)
		for i in 3:
			var hole := Vector3((71+21*i)*side,0,8)
			disc(hole, 6.1, 1.4, EDGE)
			disc(hole + Vector3.BACK, 5.2, 1, INK)
	panel(Vector3(0,-101,5), 39,125,14,22, pad.darkened(.36), 6)
	panel(Vector3(0,-98,7), 15,93,7,6, trim, 3)
	for i in 3:
		disc(Vector3(0,-74-19*i,8), 4, 1.4, INK)
	var previous := PackedVector3Array()
	for i in 97:
		var a := TAU*i/96.0
		var radial := Vector3(cos(a),sin(a),0)
		var rim := PackedVector3Array()
		for j in 12:
			var t := TAU*j/12
			rim.append(radial*(159+15*cos(t)) + Vector3.BACK*(15*sin(t)))
		if i > 0:
			var grip := absf(radial.y) < .52
			var rubber := pad.darkened(.26) if grip else Color("#39283A")
			if grip and i % 3 == 0:
				rubber = rubber.darkened(.19)
			for j in 12:
				var k := (j+1)%12
				_ink(trim if j == 4 else rubber, 0, .33)
				_quad(previous[j], previous[k], rim[k], rim[j])
		previous = rim
	var wheel_part := finish(frame, "steering wheel")
	wheel_part.transform = Transform3D(tilt, hub)
	# A convex hull would put an invisible disc in front of the horn.
	# Match the fixed rim and spokes and leave the gaps open to fingers.
	var rim_body := StaticBody3D.new()
	rim_body.collision_layer = Layers.HAND_WORLD
	rim_body.collision_mask = 0
	rim_body.set_meta("surface", "plastic")
	var skin := wheel_part.mesh.create_trimesh_shape()
	skin.backface_collision = true
	var contact := CollisionShape3D.new()
	contact.shape = skin
	rim_body.add_child(contact)
	wheel_part.add_child(rim_body)

	disc(Vector3(0,0,6), 47, 21, INK)
	ring(Vector3(0,0,6), 47,42, trim,4)
	ring(Vector3(0,0,10), 42,38, SLATE,2)
	disc(Vector3(0,0,11), 38, 5, pad.darkened(.35))
	disc(Vector3(0,0,12), 24, 1, INK)
	ring(Vector3(0,0,12), 24,21, trim,2)
	disc(Vector3(0,0,13), 21, 1, enamel)
	# The four-point badge is raised metal, legible even at arm's length.
	for i in 4:
		var spoke := Vector3.RIGHT.rotated(Vector3.BACK, i*PI*.5)
		var across := Vector3(-spoke.y, spoke.x, 0)
		var at := Vector3.BACK*14
		_ink(EDGE if i == 1 or i == 2 else trim, 0.0, .65)
		_quad(at, at+spoke*5+across*5, at+spoke*18, at+spoke*5-across*5)
	var horn := finish(frame, "moving car horn")
	horn.transform = Transform3D(tilt, hub + tilt.z * .022)
	return horn


func radio_face(radio: Node3D) -> void:
	panel(Vector3(0,0,2), 365,151,14,51, BLACK, 4)
	panel(Vector3(0,0,6), 358,146,12,9, trim, 3)
	panel(Vector3(0,0,10), 349,137,9,8, SLATE, 3)
	panel(Vector3(0,0,12), 342,130,7,6, INK, 2)
	var display := Vector3(0,33,16)
	panel(display, 222,59,6,6, trim, 2)
	panel(display + Vector3.BACK, 217,54,5,4, BLACK)
	panel(display + Vector3.BACK*2, 207,49,4,2, Color("#20434D"), 1, .28)
	for i in range(41):
		var x: float = radio.TRACK * 1000 * (i/40.0 - .5)
		var tall := i%4 == 0
		line(Vector3.BACK*18.7, Vector2(x,17), Vector2(x,30 if tall else 24), 1.35, CREAM, .78)
	for f: float in radio.MHZ:
		panel(Vector3(radio._on_scale(f)*1000,13,19), 7,4,1,1, RED, .4, .84)
	for side in [-1,1]:
		disc(Vector3(side*141,7,14), 29, 3, BLACK)
		# The shaft spans the clearance between the rotating cap and dial face.
		disc(Vector3(side*141,7,19), 9, 6, STEEL)
		for i in 13:
			var dir := Vector2(0,1).rotated(-2.3 + i*4.6/12.0)
			line(Vector3(side*141,7,14.5), dir*26, dir*(32 if i%3 == 0 else 29), 1.5, trim, .62)
		for row in [-1,1]:
			screw(Vector3(side*161,row*56,14), -side*.6+row*.4)
	panel(Vector3(0,-11,15), 179,20,4,6, trim)
	panel(Vector3(0,-11,16), 175,16,3,4, BLACK)
	for x in [-76,76]:
		disc(Vector3(x,-11,16.8), 4, 1, SLATE)
	panel(Vector3(0,-44,17), 217,38,8,9, BLACK, 3)
	disc(Vector3(103,-11,14), 6, 3, trim)
	disc(Vector3(103,-11,15), 4.5, 1, BLACK)
	var bezel := finish(radio, "radio bezel and tape slot")
	bezel.material_override = radio_paint
	Trim.solid(bezel)
	Trim.letter(radio, "88   92   96   100   104   108", Vector3(0,.043,.0195), .0115)
	Trim.letter(radio, "VOL", Vector3(-.141,.05,.0155), .010)
	Trim.letter(radio, "TUNE", Vector3(.141,.05,.0155), .010)
	Trim.letter(radio, "TRACKSTAR   8" if sedan else "FM   STEREO", Vector3(0,-.011,.017), .009)
	panel(Vector3.ZERO, 3.1,44,1,1, RED, .6, .93)
	panel(Vector3(0,-21,1), 6,3,1,1, CREAM, .4, .92)
	radio.needle = finish(radio, "tuning needle", Vector3(0,33,21))
	radio.needle.material_override = radio_paint
	disc(Vector3.ZERO, 4.5, 1, MINT, 1.0)
	radio._lamp = finish(radio, "stereo light", Vector3(103,-11,16))
	radio._lamp.material_override = radio_paint


func station_key(radio: Node3D, title: String, i: int) -> MeshInstance3D:
	panel(Vector3(0,0,8), 64,29,5,20, pad.darkened(.28), 2)
	panel(Vector3(0,0,12), 63,28,5,9, trim, 3)
	panel(Vector3(0,0,13), 56,21,4,3, CREAM)
	var key := finish(radio, title, Vector3((i-1)*71,-44,24))
	Trim.letter(key, title, Vector3(0,0,.0138), .0118, INK)
	return key


func radio_dial(radio: Node3D, title: String, x: float) -> MeshInstance3D:
	_knurled(23, SLATE)
	disc(Vector3.BACK*13, 15, 1, enamel)
	var dir := Vector2(0,1).rotated(2.3)
	line(Vector3.BACK*13.6, dir*7, dir*21, 3.1, CREAM, .74)
	var dial := finish(radio, "moving radio " + title, Vector3(x*1000,7,33))
	dial.material_override = radio_paint
	return dial
