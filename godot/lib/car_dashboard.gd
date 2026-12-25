# Both family cars have mechanical instruments. The sedan has
# burgundy vinyl and nickel trim, the wagon has tan vinyl and brass trim.
# What moves when the car drives is a part of its own, with its origin where it turns.
extends "res://lib/car_panel.gd"

const Trim := preload("res://lib/car_trim.gd")
const SWITCH := Vector3(-674, 750, -492)
const WASH := Vector3(-674, 684, -492)
const LOW := Vector3(-619, 688, -492)
const HEAT := Vector3(-55, 670, -461)
const MODE := Vector3(19, 670, -461)
const AIR := Vector3(97, 670, -461)
enum { PANEL, BI_LEVEL, FLOOR, MIX, DEFROST }
const MODE_STEP := .45 * Knob.FOLLOW    # one wheel notch
# Where the cable sends the air: dash registers, footwells, windscreen.
const DUCTS := [Vector3.RIGHT, Vector3(.5,.5,0), Vector3.UP, Vector3(0,.5,.5), Vector3.BACK]
const COOL := -1.05
const HEAT_LIMIT := 1.6
const HEAT_BANDS := [
	Color("#123BCE"), Color("#0057F5"), Color("#007DFF"), Color("#00A6FF"),
	Color("#36CFFF"), Color("#99E9FF"), CREAM, Color("#FFD172"),
	Color("#FFAD30"), Color("#FF801D"), Color("#FF5619"), Color("#FF301A"), Color("#E51328")
]
const WASH_LIGHT := Vector3(-498, 911, -468)
const BEAM_LIGHT := Vector3(-350, 911, -468)
const GLOVE_BOX := Vector3(443, 717, -443)
const SPEED := Vector3(-424, 866, -468)
const GEARS := Vector3(-424, 830, -463)
const STALK := Vector3(34, 8, -50)     # where the right one comes out of the column, in the wheel's plane
# The driver's visor (lib/pc_shapes/cabins.gd), and the remote on its lower face, near the edge and tipped to your eyes.
const VISOR := Transform3D(Basis(Vector3.RIGHT, .1), Vector3(-.366, 1.233, -.337))
const REMOTE := Transform3D(Basis(Vector3.RIGHT, PI / 2 - .3), Vector3(.105, -.013, .046))
const MAP := Vector2(338, 138)         # the card behind the passenger's visor,
const MAP_SCALE := .46                 # its millimetres for a metre of the town,
const MAP_MIDDLE := Vector2(30, 35)    # what lies in its middle,
const MAP_NAMES := {"home": ["Home", Vector3(0,-11,0)], "school": ["School", Vector3(-4,11,0)], "kwik": ["", Vector3(44,11,0)], "moes": ["", Vector3(53,0,0)],
		"plant": ["Power plant", Vector3(-6,11,0)]}      # and the five places on it. Where nothing else is said, the name is that of the lot
# The four indicators, in the bumpers: their middle, how wide and high they are, and whether the car has them already.
const SIGNALS := {true: [[Vector3(430,342,-2362), Vector2(118,34), false], [Vector3(430,342,2362), Vector2(118,34), false]],
		false: [[Vector3(508,341.5,-2450), Vector2(134,40), true], [Vector3(528.5,338,2445), Vector2(54,46), false]]}
const AMBER := Color("#C98A2B")
const GREEN := Color("#36E066")
const FACE := Color("#27384A")
const MINT := Color("#A9F3E8")
const WATER := Color("#47C3FC")

var sedan: bool
var wood: Color
var pad: Color
var trim: Color
var enamel: Color
var vent: Knob
var heat: Knob
var mode: Knob
var glove_box: Hinge
var _louvers: MeshInstance3D
var _door_lamps: Array[MeshInstance3D] = []
var _shapes: GDScript = load("res://lib/pc_shapes/cabins.gd")
var radio_paint := material()


func _init(is_sedan: bool) -> void:
	super()
	sedan = is_sedan
	wood = Color("#B86748" if sedan else "#965039")
	pad = Color("#75445D" if sedan else "#AA6653")
	trim = Color("#E4CDD1" if sedan else "#F5C17C")
	enamel = Color("#326389" if sedan else "#286A73")
	made.merge({wood: "mahogany", pad: "vinyl", trim: "chrome" if sedan else "brass", enamel: "enamel", WATER: "plastic"})


func build(frame: Node3D) -> void:
	panel(Vector3(0,750,-520), 1494,288,30,80, wood, 9)
	take(_shapes.roll(made, pad))
	# The upper strip has two pieces, which end behind the dials and behind the radio.
	panel(Vector3(-662,874,-503), 124,7,3,18, trim)
	panel(Vector3(422,874,-503), 604,7,3,18, trim)
	panel(Vector3(0,619,-511), 1466,33,15,34, pad, 8)
	panel(Vector3(0,635,-510), 1432,5,2.4,16, trim)
	_cluster(frame)
	_switch_plate(frame)
	_vent_socket(Vector3(-685,834,-505), 96)
	_passenger_side()
	_console()
	var body := finish(frame, "dashboard and instruments")
	_pointers(frame)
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
	_heater(frame, fixed)


func _solid(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size * .001
	collision.shape = box
	collision.position = at * .001
	body.add_child(collision)


func _cluster(frame: Node3D) -> void:
	var centre := Vector3(-424,870.5,-480)
	take(_shapes.binnacle(made, pad))
	panel(centre + Vector3.BACK*4, 398,184,38,0, trim)
	panel(centre + Vector3.BACK*8, 381,167,30,8, INK, 3)
	for side in [-1,1]:
		screw(Vector3(-424+side*175,805,-469), side*.48)
		screw(Vector3(-424+side*175,921,-469), side*1.1)
	# Recess the three glass faces. The spokes pass just in front.
	_gauge(frame, SPEED, 71, 0)
	_gauge(frame, Vector3(-553,863,-468), 48, -1)
	_gauge(frame, Vector3(-295,863,-468), 48, 1)
	# The steering wheel can hide the switch lamp from the driver's seat.
	# Repeat its symbol between the dials without adding another draw.
	for light: Vector3 in [WASH_LIGHT, BEAM_LIGHT]:
		disc(light, 15, 4, SLATE)
		disc(light + Vector3.BACK, 13, 1, BLACK)
	_headlamp(BEAM_LIGHT + Vector3.BACK*2, Color("#5CAEAA"))
	panel(GEARS, 76,13,3,3, BLACK)
	Trim.letter(frame, "P  R  N  D  2  1", (GEARS + Vector3.BACK)*.001, .008)


func _gauge(frame: Node3D, at: Vector3, r: float, side: int) -> void:
	take(_shapes.bezel(made, trim, at, r))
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
	if side != 0:   # the speed has a needle that moves
		var arrow := Vector2(0,1).rotated(-.44 if side == -1 else 1.14)
		line(at + Vector3(1,-1,1.8), -arrow*10, arrow*(r-13), 4, BLACK)
		line(at + Vector3.BACK*2.5, -arrow*10, arrow*(r-13), 3.4, RED, .85)
	disc(at + Vector3.BACK*3, 7, 3, INK)
	disc(at + Vector3.BACK*4, 5.3, 1, trim)
	disc(at + Vector3.BACK*4.6, 3.6, .7, SLATE)


# The needle points up at 0 radians and to 0 miles at 2.16. The red bar stands under the P.
func _pointers(frame: Node3D) -> void:
	line(Vector3(-1.4,0,1.8), Vector2(0,-10), Vector2(0,58), 4, BLACK)
	line(Vector3.BACK*2.5, Vector2(0,-10), Vector2(0,58), 3.4, RED, .85)
	finish(frame, "speed needle", SPEED + Vector3.BACK*2.6).rotation.z = 2.16
	panel(Vector3.ZERO, 8,2,.9,1, RED, .4, .8)
	finish(frame, "gear pointer", GEARS + Vector3(-29,-5,1))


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


func headlights(frame: Node3D) -> MeshInstance3D:
	take(_shapes.knob(made, trim, 20))
	_headlamp(Vector3.BACK*12.3, MINT)
	return finish(frame, "moving car headlights", SWITCH + Vector3.BACK*5)


# The opener for the garage, under the driver's visor: a little door on a wide key.
func remote(frame: Node3D) -> MeshInstance3D:
	panel(Vector3(0,0,9), 68,50,8,19, SLATE, 2)
	panel(Vector3(0,0,10), 63,45,6,3, trim, 1)
	panel(Vector3(0,0,10.6), 59,41,5,2, INK, .6)
	var box := finish(frame, "garage remote")
	box.transform = VISOR * REMOTE
	panel(Vector3(0,0,4), 42,31,5,8, enamel, 1.5)
	panel(Vector3(0,0,4.5), 36,25,3.5,2, enamel.lightened(.2), .5)
	stroke(Vector3(0,-1,4.8), [Vector2(-11,-8),Vector2(-11,3),Vector2(0,9),Vector2(11,3),Vector2(11,-8)], 2, CREAM, .5)
	for i in 3:
		line(Vector3(0,-1,4.8), Vector2(-7.5,1-i*4), Vector2(7.5,1-i*4), 1.8, CREAM, .5)
	var button := finish(box, "garage button", Vector3(6,0,14))
	var glows := material()
	glows.set_shader_parameter("powered", true)
	for colour: Color in [RED, GREEN]:
		disc(Vector3.ZERO, 2.8, 1.5, colour, .95)
		disc(Vector3(-.8,.9,.1), .8, 0, CREAM, .9)
		var lamp := finish(box, "garage remote lamp", Vector3(-23,0,12))
		lamp.material_override = glows
		_door_lamps.append(lamp)
	door_moves(false)
	return button


# What the town makes besides (town/vehicle/cabin_toys.gd). It shines, or it is not seen.
func _shines(part: MeshInstance3D) -> MeshInstance3D:
	part.material_override = material()
	part.material_override.set_shader_parameter("powered", true)
	part.hide()
	return part


# Between the dials, under the speed: there the wheel hides neither.
func arrow(frame: Node3D, side: int) -> MeshInstance3D:
	line(Vector3.ZERO, Vector2(-11*side,0), Vector2(-4*side,0), 5.4, GREEN, .95)
	var head := PackedVector3Array()
	for i in 3:
		head.append(Vector3(1,0,0).rotated(Vector3.BACK, TAU*i/3 + PI*.5*(1-side)) * 9.2)
	_cap(head)
	return _shines(finish(frame, "indicator arrow", SPEED + Vector3(74*side,-44,2)))


# The glass in the roof, over the one that is drawn (lib/pc_shapes/cabins.gd, _lamp).
func cabin_lamp(frame: Node3D) -> MeshInstance3D:
	panel(Vector3.ZERO, 153,103,19,16, Color("#FFE3AE"), 8, .92)
	var lamp := _shines(finish(frame, "cabin lamp glass"))
	lamp.transform = Transform3D(Basis(Vector3.RIGHT, PI/2), Vector3(0,1.2312,.345))
	return lamp


# The indicators in both bumpers. Over those lies the lit glass of the left side, and that of the right side.
func signals(frame: Node3D) -> Array[MeshInstance3D]:
	var dull: RefCounted = _shapes._dash(made)
	var both: Array[MeshInstance3D] = []
	for side: int in [-1, 1]:
		var lit: RefCounted = _shapes._dash(made)
		for place: Array in SIGNALS[sedan]:
			var at: Vector3 = place[0] * Vector3(side,1,1)
			var way := Vector3(0,0,signf(at.z))
			var wide: Vector2 = place[1]
			if not place[2]:
				dull.body(at, way, Vector3.UP, [STEEL, [-12, wide + Vector2(10,10), 8], [5, wide + Vector2(10,10), 8], [7.5, wide + Vector2(5,5), 6], [5, wide, 4],
						AMBER, [5, wide, 4], [8, wide - Vector2(3,3), 4]], 3)
			lit.body(at, way, Vector3.UP, [AMBER, [4, wide + Vector2(2,2), 4], [9.5, wide - Vector2(2,2), 4]], 3)
		take(lit)
		both.append(finish(frame, "indicator glass"))
		both[-1].hide()
	take(dull)
	finish(frame, "indicators")
	return both


# A map of the town, for the back of a visor: the streets, and a name at each of five places. It does not say where you are.
# One draw for all that is not a name.
func town_map(on: Node3D, roads: Dictionary, lots: Array) -> MeshInstance3D:
	panel(Vector3.ZERO, MAP.x, MAP.y, 24, 1, CREAM, .6)
	var grass := Color("#A9CB8C")
	panel(Vector3.BACK * .2, MAP.x - 8, MAP.y - 8, 20, 0, grass, 0)
	var edge := (MAP - Vector2(8, 8)) * .5
	for street: Array in [[5.4, Color("#7C8F78"), .4], [3.8, CREAM, .6]]:      # a dark one, and a pale one on it
		for x: float in roads.xs:
			var at := _on_map(x, 0).x
			line(Vector3.BACK * street[2], Vector2(at, -edge.y), Vector2(at, edge.y), street[0], street[1])
		for z: float in roads.zs:
			var at := _on_map(0, z).y
			if absf(at) < edge.y - 3.0:
				line(Vector3.BACK * street[2], Vector2(-edge.x, at), Vector2(edge.x, at), street[0], street[1])
	var names := {}
	for lot: Dictionary in lots:
		if lot.id in MAP_NAMES:
			var at := _on_map(lot.entry.x, lot.entry.z)
			disc(Vector3(at.x, at.y, 1.0), 4.8, .3, INK)
			disc(Vector3(at.x, at.y, 1.3), 3.5, .3, RED if lot.id != "home" else Color("#3E86C8"))
			var title: String = MAP_NAMES[lot.id][0] if MAP_NAMES[lot.id][0] else lot.label
			names[title] = Vector3(at.x, at.y, 1.6) + MAP_NAMES[lot.id][1]
			# No street runs through a name.
			panel(names[title] + Vector3.FORWARD * .8, Menu.font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x * 12.5 / 30 + 5, 13, 2, 0, grass, 0)
	var part := finish(on, "town map")
	part.transform = Transform3D(VISOR.basis) * Transform3D(Basis(Vector3.RIGHT, -PI/2), Vector3(0,.0006,.079))
	for title: String in names:
		Trim.letter(part, title, names[title] * .001, .0125, INK).font = Menu.font()
	return part


func _on_map(x: float, z: float) -> Vector2:
	return Vector2(x - MAP_MIDDLE.x, MAP_MIDDLE.y - z) * MAP_SCALE


# The lamp of the remote: green while the garage door moves, else red.
func door_moves(on: bool) -> void:
	_door_lamps[0].visible = not on
	_door_lamps[1].visible = on


func _headlamp(p: Vector3, colour: Color) -> void:
	stroke(p, [Vector2(-1,-7),Vector2(-1,7),Vector2(5,6),Vector2(9,3),Vector2(9,-3),Vector2(5,-6),Vector2(-1,-7)], 2.1, colour, .96)
	for i in 3:
		line(p, Vector2(-4,4-4*i), Vector2(-11,2-4*i), 1.8, colour, .96)


func _vent_socket(at: Vector3, width: float) -> void:
	take(_shapes.vent(made, pad, trim, at, width))
	for i in 7:
		var x := (i-3) * (width-24)/6.0
		line(at + Vector3(x,0,5.7), Vector2(0,-21.5), Vector2(0,21.5), 2.5, SLATE)
	if width < 100:
		_slats(at + Vector3.BACK*14, width-14)


func _slats(at: Vector3, width: float) -> void:
	for i in 4:
		var centre := at + Vector3(0, 10*i-15, 0)
		panel(centre, width,5,1.5,7, SLATE.lightened(.12))
		line(centre + Vector3(0,1,.3), Vector2(6-width*.5,0), Vector2(width*.5-6,0), 1.1, STEEL)
	panel(at + Vector3(8,0,4), 10,33,3,6, trim, 1.6)
	for i in 4:
		line(at + Vector3(8,4*i-6,4.2), Vector2(-3,0), Vector2(3,0), 1, INK)


func _passenger_side() -> void:
	for i in [-1,0,1]:
		_vent_socket(Vector3(443+i*164,834,-505), 157)
	panel(GLOVE_BOX + Vector3(0,0,-73), 495,146,16,6, INK, 2)
	take(_shapes.glove_box(made, pad, GLOVE_BOX))
	for side in [-1,1]:
		# The lower hinge straps overlap the sill and wrap the pivot line.
		panel(GLOVE_BOX + Vector3(141*side,-72,6), 69,11,4,25, pad.darkened(.36))
		panel(GLOVE_BOX + Vector3(141*side,-70,12), 54,8,3,15, STEEL)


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
		take(_shapes.cup(made, pad, trim, Vector3(146*side,0,0)))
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
	glove_box.unlatched.connect(func(): Sounds.play("knob_click", door.global_position, -13, .82))
	glove_box.shut.connect(func(): Sounds.play("knob_chunk", door.global_position, -9, .95))


func _console() -> void:
	panel(Vector3(-30,747,-493), 386,265,23,52, pad, 12)
	panel(Vector3(-30,747.5,-490), 375,258,19,10, trim, 3)
	panel(Vector3(-30,747.5,-487), 368,251,16,8, INK, 3)
	panel(Vector3(-30,670,-481), 345,78,10,9, SLATE, 4)
	panel(Vector3(-30,670,-478), 334,68,8,8, BLACK, 2)
	# Leave the hazard bay (-187.5 to -110.5) clear. The speaker has a
	# narrow slatted opening just left of the three controls.
	panel(Vector3(-99,670,-476.5), 15,56,5,2, SLATE)
	panel(Vector3(-99,670,-476), 12,53,4,1, INK)
	for i in 10:
		var slot := Vector3(-99,647.5+5*i,-475)
		panel(slot, 9,3,1.4,2, BLACK)
		line(slot + Vector3(0,1.2,.2), Vector2(-3,0), Vector2(3,0), .8, SLATE)
	_heat_scale()
	_mode_scale()
	var dial := _bezel(AIR)
	for i in 9:
		var dir := Vector2(0,1).rotated(-1.95 + i*.4875)
		line(dial, dir*23, dir*(29 if i%2 == 0 else 27), 2, CREAM, .62)
	for side in [-1,1]:
		var centre := dial + Vector3(19*side,-17,0)
		var y: float = side*1.65
		stroke(centre, [Vector2(-3,-y), Vector2(0,y), Vector2(3,-y)], 1.5, MINT, .8)
	var text := dial + Vector3.DOWN*24.5
	stroke(text, [Vector2(-8,-2.8), Vector2(-5.7,2.8), Vector2(-3.4,-2.8)], 1.35, CREAM, .93)
	line(text, Vector2(-7,-.9), Vector2(-4.4,-.9), 1.2, CREAM, .93)
	line(text, Vector2(-1,-3.1), Vector2(-1,3.1), 1.25, CREAM, .93)
	stroke(text, [Vector2(2,-2.8), Vector2(2,2.5), Vector2(5.5,2.5), Vector2(6.6,1.3),
			Vector2(5.5,0), Vector2(2,0)], 1.25, CREAM, .93)
	line(text, Vector2(4.3,0), Vector2(7,-2.9), 1.25, CREAM, .93)


# Put the scale almost flush with the cap. Looking down from the driver's
# seat, a scale printed on the flat dash would disappear behind the knob.
func _bezel(at: Vector3) -> Vector3:
	var face := at + Vector3.BACK*10
	ring(face - Vector3.BACK*27, 32,32, SLATE, 25)
	ring(face - Vector3.BACK*2, 32,31.2, trim, 2)
	ring(face, 31.2,30.4, trim)
	ring(face, 30.4,20.8, BLACK)
	ring(face, 20.8,20.8, INK, -27)
	return face + Vector3.BACK*.35


func _mode_scale() -> void:
	var printed := _bezel(MODE)
	for i in DUCTS.size():
		var dir := Vector3.UP.rotated(Vector3.FORWARD, (i-FLOOR)*MODE_STEP)
		var icon := printed + dir*25.5
		if i == DEFROST:
			_windscreen(icon, HEAT_BANDS[7], 3)
		elif i == MIX:
			_windscreen(icon + Vector3(-2,1.6,0), CREAM, 1)
			_arrow(icon + Vector3(2.8,-2.2,0), Vector2(0,-1), MINT)
		else:
			# Seated passenger with arrows at the chest, the feet or both.
			disc(icon + Vector3(-2.35,2.5,0), 1.13, 0, CREAM, .94)
			stroke(icon, [Vector2(-2.9,1.1), Vector2(-2.2,-1.5),
					Vector2(-.4,-1.5), Vector2(.5,-3.5)], 1.35, CREAM, .94)
			if DUCTS[i].x > 0.0:
				_arrow(icon + Vector3(1.2,1.6,0), Vector2.LEFT, MINT)
			if DUCTS[i].y > 0.0:
				_arrow(icon + Vector3(2.35,-1.4,0), Vector2(0,-1), MINT)
	var text := printed + Vector3.DOWN*24.5
	stroke(text, [Vector2(-11.7,-2.8), Vector2(-11.7,2.5), Vector2(-9.5,-.5),
			Vector2(-7.3,2.5), Vector2(-7.3,-2.8)], 1.2, CREAM, .93)
	stroke(text, [Vector2(-4,2.5), Vector2(-2,2.5), Vector2(-1,1.5), Vector2(-1,-1.5),
			Vector2(-2,-2.5), Vector2(-4,-2.5), Vector2(-5,-1.5), Vector2(-5,1.5), Vector2(-4,2.5)], 1.2, CREAM, .93)
	stroke(text, [Vector2(1,2.5), Vector2(4,2.5), Vector2(5,1.5),
			Vector2(5,-1.5), Vector2(4,-2.5), Vector2(1,-2.5), Vector2(1,2.5)], 1.2, CREAM, .93)
	line(text, Vector2(7,-3.1), Vector2(7,3.1), 1.25, CREAM, .93)
	for y in [-2.5, 0., 2.5]:
		line(text, Vector2(7,y), Vector2(11,y), 1.2, CREAM, .93)


func _arrow(at: Vector3, dir: Vector2, colour: Color) -> void:
	var wing := dir.orthogonal()*1.15
	line(at, -dir*2, dir*1.65, 1.0, colour, .95)
	stroke(at, [-wing, dir*1.7, wing], 1.0, colour, .95)


func _windscreen(at: Vector3, colour: Color, streams: int) -> void:
	var w := 3.8 if streams == 3 else 2.6
	var h := 3.7 if streams == 3 else 2.8
	stroke(at, [Vector2(-w,h-1.1), Vector2(-w*.45,h), Vector2(w*.45,h), Vector2(w,h-1.1),
			Vector2(w*.7,-h), Vector2(0,-h+.6), Vector2(-w*.7,-h), Vector2(-w,h-1.1)], .85, colour, .95)
	for i in streams:
		var shaft := at + Vector3((i-(streams-1)*.5)*1.95,0,0)
		stroke(shaft, [Vector2(.1,-1.85), Vector2(.14,-.8), Vector2(-.14,.15), Vector2(0,1.62)], .7, colour, .95)
		stroke(shaft, [Vector2(-.59,.65), Vector2(0,1.65), Vector2(.59,.65)], .65, colour, .95)


func _heat_scale() -> void:
	var printed := _bezel(HEAT)
	# One illuminated sector per tactile step. Positive turns about
	# FORWARD go clockwise from cold on the left to hot on the right.
	var pitch := 2.0 * HEAT_LIMIT / (HEAT_BANDS.size() - 1)
	for i in HEAT_BANDS.size():
		var centre := -HEAT_LIMIT + i*pitch
		var start := centre - pitch*.43
		_ink(HEAT_BANDS[i], .79, .18)
		for j in 3:
			var a := Vector3.UP.rotated(Vector3.FORWARD, start + j*pitch*.86/3)
			var b := Vector3.UP.rotated(Vector3.FORWARD, start + (j+1)*pitch*.86/3)
			_quad(printed + a*21.5, printed + a*29.9, printed + b*29.9, printed + b*21.5)
	# The HEAT lettering and the snowflake and sun are printed in the
	# same light-transmitting paint as the instruments. No extra surface.
	var text := printed + Vector3.DOWN*24.5
	for x in [-11., -7., -4.4, 9.6]:
		line(text, Vector2(x,-3.1), Vector2(x,3.1), 1.25, CREAM, .93)
	line(text, Vector2(-11,0), Vector2(-7,0), 1.25, CREAM, .93)
	for y in [-2.5, 0., 2.5]:
		line(text, Vector2(-4.4,y), Vector2(-.8,y), 1.2, CREAM, .93)
	stroke(text, [Vector2(.6,-2.8), Vector2(3,2.8), Vector2(5.4,-2.8)], 1.35, CREAM, .93)
	line(text, Vector2(1.5,-.9), Vector2(4.5,-.9), 1.2, CREAM, .93)
	line(text, Vector2(7,2.5), Vector2(12.2,2.5), 1.25, CREAM, .93)
	var cold := printed + Vector3(-22,-13,0)
	var hot := printed + Vector3(22,-13,0)
	for i in 3:
		var spoke := Vector2(0,4.3).rotated(i*PI/3)
		line(cold, -spoke, spoke, 1.25, HEAT_BANDS[5], .9)
	disc(hot, 2.5, 0, HEAT_BANDS[8], .9)
	for i in 8:
		var ray := Vector2.RIGHT.rotated(i*TAU/8)
		line(hot, ray*3.2, ray*4.6, 1, HEAT_BANDS[8], .9)


# The scale sits only 3 mm below the cap. Pinch the two opposing edges
# of the nickel lip, with the other fingers folded back away from the panel.
# The fit lives on the rotating part. Real controller motion still drives Knob.
static func heater_grip(left: bool, dial_angle := NAN) -> Transform3D:
	var side := -1. if left else 1.
	# Come up from below the radio with the cuff in line with the forearm.
	# The wiper switch by the door has its own fixed approach.
	var angle := 1.74 * side if is_nan(dial_angle) else 2.76 * side - dial_angle
	return Hands.dial_grip(left, angle)


func hold_heat(hand: XRController3D, grabber: HandGrabber) -> void:
	# On a headset GripDrawn already fitted the pinch to the arriving hand.
	# Only the desktop driver approaches from a fixed wrist pose.
	if hand.get_has_tracking_data():
		return
	var anchor := grabber.anchor_of(hand)
	var fingers := Hands.fingers(hand)
	if not anchor or not fingers:
		return
	# The desktop pose uses curls measured from the open fingers. Clear
	# the previous fit so these are not read as fractions of a fitted pinch.
	# Release at this cap before gliding back to the simulated controller.
	fingers.open()
	anchor.set_meta("came", Transform3D.IDENTITY)
	# Each new pinch starts with a relaxed wrist, even at the hot stop.
	var left := Hands.side(hand) == "left"
	var dial := grabber.held(hand) as Knob
	if dial == heat or dial == mode:
		anchor.transform = heater_grip(left, dial.angle)
		fingers.curl.assign({"Thumb":.2163, "Index":.299, "Middle":.49, "Ring":.60})
	else:
		anchor.transform = heater_grip(left)
		fingers.curl.assign({"Thumb":.2163, "Index":.299, "Middle":.738, "Ring":.7965})


func _heater(frame: Node3D, fixed: StaticBody3D) -> void:
	heat = _dial(frame, fixed, HEAT, "moving heater", HEAT_LIMIT, HEAT_BANDS.size()-1)
	heat.turn_to(COOL)
	mode = _dial(frame, fixed, MODE, "moving air mode", 2*MODE_STEP, DEFROST)
	mode.released.connect(_snap_mode)
	for dial: Knob in [heat, mode, vent]:
		dial.allowed = _on_dial.bind(dial)


# An open index can brush the next knob while the palm is squarely
# over this one. Only a palm within normal reach and over a cap gets
# first choice. A pinch from farther back still uses fingertip contact.
func _on_dial(hand: XRController3D, wanted: Knob) -> bool:
	for dial: Knob in [heat, mode, vent]:
		var palm := dial.part.to_local(hand.global_position)
		if palm.z >= 0.0 and palm.length() < dial.within and Vector2(palm.x,palm.y).length() <= .019:
			return dial == wanted
	return true


func air_mode() -> int:
	return roundi(mode.share() * DEFROST)


func screen_share() -> float:
	return DUCTS[air_mode()].z


func _snap_mode(_hand: XRController3D) -> void:
	mode.turn_to((air_mode()-FLOOR)*MODE_STEP)


func _dial(frame: Node3D, fixed: StaticBody3D, at: Vector3, title: String, limit: float, steps: int) -> Knob:
	# A finger meets the bezel even where it misses the moving centre.
	var collar := CollisionShape3D.new()
	var barrel := CylinderShape3D.new()
	barrel.radius = .032
	barrel.height = .027
	collar.shape = barrel
	collar.rotation.x = PI/2
	collar.position = (at - Vector3.BACK*3.5)*.001
	fixed.add_child(collar)
	take(_shapes.knob(made, trim, 19))
	disc(Vector3.BACK*12, 14.5, .25, BLACK)
	# A thick ivory index with a dark keyline across the silver rim.
	line(Vector3.BACK*13.3, Vector2(0,-2), Vector2(0,17), 6, BLACK)
	line(Vector3.BACK*13.7, Vector2(0,-1), Vector2(0,16.5), 3.9, CREAM, .98)
	var dial := finish(frame, title, at)
	dial.mesh.generate_triangle_mesh()  # prepare the drawn grip at setup
	Trim.solid(dial)
	var knob := Knob.new()
	knob.axis = Vector3.FORWARD
	knob.low = -limit
	knob.high = limit
	knob.ticks = steps
	dial.add_child(knob)
	knob.within = .047
	return knob


# All three passenger grilles share one linkage and one moving mesh.
# The knob turns a little beyond a quarter turn either way.
func _vents(frame: Node3D) -> void:
	for i in [-1,0,1]:
		_slats(Vector3(i*164,0,0), 143)
	_louvers = finish(frame, "vent vanes", Vector3(443,834,-491))
	take(_shapes.knob(made, trim, 19))
	line(Vector3.BACK*12.4, Vector2(0,4),Vector2(0,14), 3.2, MINT, .8)
	var dial := finish(frame, "moving air direction", AIR)
	dial.mesh.generate_triangle_mesh()
	Trim.solid(dial)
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
	heat.turn_to(COOL)
	mode.turn_to(0)
	vent.turn_to(0)
	_aim(0)
	glove_box.tidy()


func wheel(frame: Node3D, hub: Vector3, tilt: Basis) -> MeshInstance3D:
	# Build in the wheel's plane and tilt the entire assembly onto the
	# existing steering column.
	var lies := Transform3D(tilt, hub)
	take(_shapes.column(made))
	var column := finish(frame, "steering column")
	column.transform = lies
	_touchable(column)
	_stalk(-1, Vector3.ZERO)
	var signals := finish(frame, "indicator lever")
	signals.transform = lies * Transform3D(Basis(), STALK * Vector3(-.001,.001,.001))
	_touchable(signals)
	if sedan:
		_stalk(1, Vector3.ZERO)
		var lever := finish(frame, "gear lever")
		lever.transform = lies * Transform3D(Basis(), STALK * .001)
		_touchable(lever)
	take(_shapes.wheel(made, pad, trim))
	var rim := finish(frame, "steering wheel")
	rim.transform = lies
	_touchable(rim)

	take(_shapes.horn(made, pad, trim, enamel))
	var horn := finish(rim, "moving car horn")
	horn.position.z = .022
	return horn


func _stalk(side: int, at: Vector3) -> void:
	take(_shapes.stalk(made, side, at))
	stroke(at + Vector3(147*side,4,18.4), [Vector2(-3*side,5),Vector2(3*side,0),Vector2(-3*side,-5)], 2, CREAM)


# A convex hull would put an invisible disc in front of the horn.
# Match the rim and spokes and leave the gaps open to fingers.
func _touchable(part: MeshInstance3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.HAND_WORLD
	body.collision_mask = 0
	body.set_meta("surface", "plastic")
	var skin := part.mesh.create_trimesh_shape()
	skin.backface_collision = true
	var contact := CollisionShape3D.new()
	contact.shape = skin
	body.add_child(contact)
	part.add_child(body)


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
		disc(Vector3(side*141,7,14), 29, 0, BLACK)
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
	take(_shapes.knob(made, trim, 23))
	disc(Vector3.BACK*13, 15, 1, enamel)
	var dir := Vector2(0,1).rotated(2.3)
	line(Vector3.BACK*13.6, dir*6, dir*17.6, 3.1, CREAM, .74)
	var dial := finish(radio, "moving radio " + title, Vector3(x*1000,7,33))
	dial.material_override = radio_paint
	return dial
