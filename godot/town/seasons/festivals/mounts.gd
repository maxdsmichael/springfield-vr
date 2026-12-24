extends RefCounted
## The list is shared by every holiday. Local +Z faces the street, +Y is
## measured from the lot's own floor. These are fixture locations, not shots.

const SPAN := preload("res://town/seasons/festivals/ornaments.gd").SPAN
const SQUARE := preload("res://town/opening/square.gd").CENTER
const Grammar := preload("res://town/exteriors/grammar.gd")
const STAGE := preload("res://town/seasons/festivals/ornaments.gd").STAGE
var groups := {"Strand": {}, "Badge": {}, "Display": {}, "Plinth": {}}
var _base: Transform3D
var _block: String
var _blue: bool


func plan(town: Node) -> void:
	for lot: Dictionary in town.lots:
		var seed_value := hash(lot.id)
		_block = lot.block
		_blue = seed_value % 3 == 0
		var front := Vector3.BACK if lot.front == "south" else Vector3.FORWARD
		var base: Vector3 = lot.entry
		if lot.special:
			base += front * .065
		_base = Transform3D(Basis(Vector3.UP.cross(front), Vector3.UP, front), base)
		_front(lot, seed_value)
	# Use the same power district as the closest breaker on foot. Decorations
	# alternate down the avenue, on the actual posts after their clearance test.
	for i in town.streets.lamp_mounts.size():
		_base = town.streets.lamp_mounts[i]
		if i % 3 == 0:
			continue
		_blue = i % 3 == 1
		_block = town.lots[town.nearest_site(_base.origin)].block
		_badge(Vector3(0, 2.67, .048), .75)


func _place(shape: String, at: Vector3, size: Vector3, angle := 0.0) -> void:
	var frame := _base * Transform3D(Basis(Vector3.BACK, angle).scaled_local(size), at)
	# A cell holds a couple of blocks. A walk round a corner doesn't have
	# to draw all the bulbs on the far side of town.
	var cell := Vector2i((Vector2(frame.origin.x, frame.origin.z) / 144.0).floor())
	if not groups[shape].has(cell):
		groups[shape][cell] = [[], []]
	groups[shape][cell][int(_blue)].append([frame, _block])


func _badge(at: Vector3, size: float) -> void:
	_place("Badge", at, Vector3.ONE * size)


func _display(at: Vector3, size: float, depth := 1.0) -> void:
	_place("Display", at, Vector3(1, 1, depth) * size)


func _line(at: Vector3, width: float, angle := 0.0) -> void:
	var n := maxi(1, roundi(width / SPAN))
	var step := width / n
	var right := Vector3.RIGHT.rotated(Vector3.BACK, angle)
	for i in n:
		var p := at + right * ((i + .5) * step - width * .5)
		_place("Strand", p, Vector3(step / SPAN, 1, 1), angle)


func _front(lot: Dictionary, variant: int) -> void:
	var width: float = lot.rect.size.x
	var h: float = lot.height
	match lot.id:
		"home":
			_home(lot.floor)
		"flanders":
			_blue = false
			_line(Vector3(0, 5.41, .27), width)
			_line(Vector3(0, 3.09, .118), width)
			_display(Vector3(.10, 3.50, .21), .51, .38)
		"milhouse":
			_blue = true
			_line(Vector3(0, h + .01, .27), width)
			_display(_on_the_hip(h), .7, .5)
		"school":
			# Two student displays sit on the entry canopy. Leave the
			# classroom panes, clock face and sign visible between them.
			_line(Vector3(0, 3.20, 1.01), 4.96)
			for side: int in [-1, 1]:
				_blue = side > 0
				var x := side * (width * .25 + 1.91)
				_line(Vector3(x, h + 2.73, .13), width * .5 - 3.9)
				_line(Vector3(x, h - .52, .08), width * .5 - 4.64)
				_display(Vector3(side * 1.70, 3.289, .67), .63, .50)
		"kwik":
			_line(Vector3(0, 2.69, .96), width)
			for side: int in [-1, 1]:
				_blue = side < 0
				_display(Vector3(side * 2.31, 4.087, .651), .76, .46)
		"moes":
			_line(Vector3(0, 4.25, .259), width)
			for side: int in [-1, 1]:
				_line(Vector3(side * 2.52, 3.16, .235), 2.39)
				_badge(Vector3(side * 3.31, 2.45, .035), .66)
		"mansion":
			_line(Vector3(0, 3.92, .68), 4.18)
			for side: int in [-1, 1]:
				_line(Vector3(side * 5.33, 6.12, .18), 5.89)
				_display(Vector3(side * 4.55, 6.24, .074), 1.13, .35)
		"plant":
			_line(Vector3(0, 12.52, -1.09), 26.86)
			_line(Vector3(0, 9.70, -.36), 30.0)
			for side: int in [-1, 1]:
				_display(Vector3(side * 10, 12.55, -1.3), 2.1, .46)
		"C3-s2", "C3-s3":
			var hall: bool = lot.id == "C3-s2"
			_blue = not hall
			_line(Vector3(0, h - 2.32, .19), 10.8 if hall else 9.52)
			if hall:
				_square()
		"B3-n2", "B3-n3":
			_blue = lot.id == "B3-n2"
			_line(Vector3(0, 6.29, .126), width - .7)
		"E3-n2":
			_line(Vector3(0, 2.95, 1.118), width - .76)
			for side: int in [-1, 1]:
				_display(Vector3(side * 6.4, 3.019, .69), .94, .39)
		"E3-s2":
			_line(Vector3(0, 3.25, -.004), width - .49)
			for side: int in [-1, 1]:
				_badge(Vector3(side * 4.7, 3.875, -.031), .95)
		"row-15":
			_line(Vector3(0, 4.88, .17), width - .37)
			_badge(Vector3(-2.22, 4.034, 0), .82)
		"king-toots":
			_line(Vector3(lot.rect.get_center().x - lot.entry.x, 2.91, .218), width - .18)
		"row-17":
			_line(Vector3(0, 4.24, .182), width - .56)
			for side: int in [-1, 1]:
				_badge(Vector3(side * 5.62, 2.74, .169), .83)
		_:
			if lot.kind == "house":
				_house(lot.id, width, h, variant)
			elif lot.kind in ["shop", "office", "apartment"] and variant % 7 != 0:
				_line(Vector3(0, h + .46, .185), width - .44)
				if h < 8 and variant % 3 != 2:
					_display(Vector3(0, h + .517, 0), 1.06, .52)


func _house(id: String, width: float, h: float, variant: int) -> void:
	# Some houses only hang a small ornament. On low roofs the porch gable
	# interrupts the gutter, so the two strings stop short of it.
	if variant % 8 == 0:
		return
	if variant % 5 != 0:
		if h >= 4.0:
			_line(Vector3(0, h + .012, .335), width)
		else:
			for s: int in [-1, 1]:
				_line(Vector3(s * (width * .25 + .72), h + .012, .335), width * .5 - 1.44)
	if variant % 4 != 1:
		# In the gable of the porch, or on the edge of a porch roof that slopes towards the street.
		if Grammar.porch_style(id, h) == 0:
			_badge(Vector3(0, Grammar.PORCH_UNDER + .26, Grammar.PORCH_SHORT + .015), .61)
		else:
			_badge(Vector3(0, Grammar.PORCH_UNDER + .12, Grammar.PORCH_SHORT + Grammar.PORCH_EAVE + .005), .61)


# On the front slope of the roof over Milhouse's porch, a hand clear of the main gutter behind it.
func _on_the_hip(h: float) -> Vector3:
	var posts: Array = Grammar.porch_posts("milhouse")
	var over: float = Grammar.PORCH_END + Grammar.PORCH_EAVE
	var half: float = (posts[1] - posts[0]) * .5 + over
	var slope := Grammar.low_hip(half * 2.0, h)
	var out := .56
	var ridge: float = Grammar.PORCH_REACH + Grammar.PORCH_EAVE - half
	return Vector3((posts[0] + posts[1]) * .5,
			Grammar.PORCH_UNDER + Grammar.FASCIA + (half - (out - ridge)) * slope - .05, out)


# The original front yard is offset from its lot's door. Mount on the
# gutter lips and follow the garage rake on both sides of the loft light.
func _home(floor_y: float) -> void:
	_base = Transform3D(Basis.IDENTITY, Vector3.UP * floor_y)
	_blue = false
	_line(Vector3(5.74, 5.603, 5.984), 12.65)
	_line(Vector3(5.64, 2.821, 7.424), 2.46)
	_display(Vector3(5.64, 2.92, 7.00), .59, .60)
	var peak := Vector3(13.92, 4.805, 4.16)
	for side: int in [-1, 1]:
		var delta := Vector3(side, -1.8 / 3.38, 0) * (2.19 if side < 0 else 3.36)
		_line(peak + delta * .5, delta.length(), atan(delta.y / delta.x))
	_line(Vector3(13.92, 2.957, 3.88), 4.64)
	_badge(Vector3(15.41, 3.436, 3.88), .76)


func _square() -> void:
	_base = Transform3D(Basis.IDENTITY, SQUARE)
	for side: int in [-1, 1]:
		_blue = side > 0
		# In the flower beds on both sides of the north walk, clear of the walk itself.
		_stage(Vector3(side * 2.95, STAGE, -10.4), 1.35)
		for z: float in [-3.6, 3.6]:
			_badge(Vector3(side * 3.6, 2.37, z + .053), .88)
		_stage(Vector3(side * 6.66, STAGE, 3.25), 1.62)


# One can walk round these, so they are as deep as they are wide, and they stand on a stage on the ground.
func _stage(at: Vector3, size: float) -> void:
	_display(at, size)
	_place("Plinth", at, Vector3.ONE)
