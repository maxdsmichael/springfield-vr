# Key centres measured along the bore in millimetres, then azimuth
# around it. The six main touches are followed by each instrument's
# thumb, accidentals, foot keys, vents and mechanically linked pads.
extends RefCounted
const Shop := preload("res://town/band/workshop.gd")
const S := Shop.S
const Fingers := preload("res://town/band/fingers.gd")
const SILVER := Color("d6d7e1")
const FLUTE := 0
const PICCOLO := 1
const OBOE := 2
const CLARINET := 3
const BASSOON := 4
const LAYOUT := [
		[[215, 0], [272, 0], [303, -13], [392, 0], [425, 0], [460, 0],
		[246, 124], [493, -82], [332, -68], [530, 0], [568, 0], [180, 82],
		[244, 0], [359, 0]],
		[[112, 0], [150, 0], [172, -12], [218, 0], [240, 0], [261, 0],
		[133, 124], [279, -86], [189, -68], [295, 0], [312, 0], [91, 82],
		[131, 0], [198, 0]],
		[[175, 0], [212, 0], [250, 0], [332, 0], [371, 0], [413, 0],
		[142, 180], [456, -76], [289, 53], [492, -32], [535, 0],
		[394, -43], [122, 61]],
		[[184, 0], [226, 0], [267, 0], [341, 0], [385, 0], [430, 0],
		[192, 180], [150, 180], [139, 42], [155, 0], [535, -54], [505, 8],
		[482, 52], [451, -65], [295, 48], [247, -58], [405, -44]],
		[[128, 0], [197, 0], [272, 0], [425, 0], [488, 0], [552, 0],
		[196, 194], [309, 177], [205, 227], [354, 46], [310, 50],
		[486, 174], [638, -12], [555, 170], [595, -31], [426, 172],
		[241, 147], [131, -146]]
]
const NAMES := [
		["B thumb", "D sharp", "G sharp", "C sharp", "Low C", "Trill", "B flat bridge", "F sharp bridge"],
		["B thumb", "D sharp", "G sharp", "C sharp", "Low C", "Trill", "B flat bridge", "F sharp bridge"],
		["First octave", "E flat", "G sharp", "C sharp", "Low C", "F touch", "Second octave"],
		["Thumb hole", "Register", "G sharp", "A throat", "E B", "F C", "F sharp C sharp",
				"A flat E flat", "C sharp G sharp", "Side E flat", "Fork B"],
		["Whisper", "Low D", "Low C", "C sharp", "E flat", "E", "F", "F sharp",
				"G sharp", "B flat", "C sharp vent", "Speaker"]
]
const HANDS := ["Left index", "Left middle", "Left ring", "Right index", "Right middle", "Right ring"]
var kind: int
var pins := PackedVector3Array()
var closed := PackedByteArray()
var opening := PackedFloat32Array()


func _axis(j: int) -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP, deg_to_rad(LAYOUT[kind][j][1]))


func _radius(j: int) -> float:
	if kind == PICCOLO:
		return .0068
	if kind == BASSOON:
		return .012 if j >= 6 else .010
	if kind == FLUTE:
		return .010
	return .009 if j < 6 else .0078


func _surface(j: int) -> Vector3:
	var h: float = .001 * LAYOUT[kind][j][0]
	var r := .011
	var center := Vector3.DOWN * h
	if kind == BASSOON:
		center.z = .19
		if j in [7, 8]:
			center.x = .068
			r = .033
		else:
			r = clampf(.022 + h * .017, .022, .034)
	elif kind >= OBOE:
		r = .016 + maxf(0., h - .416) * .032
	return center + _axis(j) * r


# The long low-C rod runs down the opposite side of the foot
# from C sharp. The two rollers close independently.
func _handed(j: int) -> float:
	return -1. if kind <= OBOE and j == 10 else 1.


func setup(which: int) -> void:
	kind = which
	for j in LAYOUT[kind].size():
		var r := _radius(j)
		var out := _axis(j)
		var side := Vector3.UP.cross(out) * _handed(j)
		var width := r * 1.63
		var pin := _surface(j) - side * width + out * (r * .34)
		pins.append(pin)
		# Spring-closed accidentals open when the player presses the
		# far end of a rocking lever. The six main touches close down.
		var shut: bool
		match kind:
			FLUTE, PICCOLO: shut = j in [7, 8, 11]
			OBOE: shut = j >= 6 and j != 10
			CLARINET: shut = j in [7, 8, 9, 13, 14, 15, 16]
			BASSOON: shut = j in [9, 10, 13, 14, 15, 16, 17]
		closed.append(int(shut))
		opening.append(0.)


func build(shop: Shop, parent: Node3D, title: String, keys: Array[MeshInstance3D]) -> void:
	for j in pins.size():
		var label: String = HANDS[j] if j < 6 else NAMES[kind][j - 6]
		keys.append(shop.part(parent, title + " " + label, _touch.bind(j)))


func hardware(b: S) -> void:
	var small := kind == PICCOLO
	for j in pins.size():
		var out := _axis(j)
		var at := _surface(j)
		var r := _radius(j)
		var pin := pins[j]
		if kind == BASSOON and j == 6:
			b.rod(Vector3(0, .134, .146), WHISPER_SEAT, .002, SILVER, 10)
			b.rod(WHISPER_SEAT - WHISPER_OUT * .002, WHISPER_SEAT, .0031, Shop.M, 10)
			var brace := Vector3(pin.x, .015, pin.z)
			b.rod(Vector3(0, .015, .19), brace, .0033, Shop.M)
			b.ball(brace, Vector3.ONE * .004, SILVER)
		else:
			b.turn(at, out, [Shop.M, Vector2(.79 * r, -.003), Vector2(.79 * r, .001),
					Shop.I, Vector2(.68 * r, .0012), Vector2(0, .0012)], 12)
		for direction: int in [-1, 1]:
			var end := pin + Vector3.UP * (direction * r * .89)
			b.rod(at.lerp(pin, .46) - out * .006 + Vector3.UP * direction * r * .89, end,
					r * .20, Shop.M, 7)
			b.ball(end, Vector3.ONE * (r * .3), SILVER, 8, 4)
		b.rod(pin - Vector3.UP * r, pin + Vector3.UP * r, r * .15, SILVER)
	# Long hinge stacks and the bridge across the body joint.
	for j in [0, 1, 3, 4]:
		b.rod(pins[j], pins[j + 1], .00135 if small else .0019, SILVER, 8)
	for sign_x: float in [-1., 1.]:
		var offset := Vector3(sign_x * (.014 if small else .020), 0, -.006)
		if kind == BASSOON:
			offset = Vector3(sign_x * .033, 0, .183)
		var top := offset + Vector3.UP * (_surface(0).y + .013)
		var foot := offset + Vector3.UP * (_surface(5).y - .031)
		b.rod(top, foot, .0012 if small else .0018, SILVER, 8)
		for u: float in [0., .31, .61, 1.]:
			var p := top.lerp(foot, u)
			b.rod(p, p - Vector3.RIGHT * sign_x * .013, .0022, Shop.M)
			b.ball(p, Vector3.ONE * .0031, SILVER, 8, 4)
	if kind == BASSOON:
		var crutch := Vector3(-.049, -.49, .17)
		b.rod(Vector3(0, -.49, .19), crutch, .006, SILVER)
		b.ball(crutch, Vector3(.011, .036, .014), Shop.I)
	elif kind >= OBOE:
		b.rod(Vector3(0, -.359, -.015), Vector3(0, -.359, -.033), .005, SILVER, 9)
		b.ball(Vector3(0, -.36, -.031), Vector3(.014, .004, .009), Shop.M)


# The whisper pad lands on the small nipple in the bocal, well
# above the thumb. The long rod and thumb spoon share one spindle.
const WHISPER_SEAT := Vector3(.009, .134, .137)
const WHISPER_OUT := Vector3(.7071, 0, -.7071)


func _whisper(b: S, pin: Vector3, at: Vector3) -> void:
	var top := Vector3(pin.x, WHISPER_SEAT.y, pin.z)
	b.rod(pin, top, .0025, SILVER, 9)
	b.rod(top, WHISPER_SEAT + WHISPER_OUT * .003, .0024, Shop.M, 9)
	b.turn(WHISPER_SEAT, WHISPER_OUT, [Shop.I, Vector2(0, 0), Vector2(.0054, 0),
			SILVER, Vector2(.0064, .001), Vector2(.0064, .0038), Vector2(0, .005)], 12)
	var thumb := at + Vector3.FORWARD * .006
	b.rod(pin, thumb, .003, Shop.M, 8)
	b.ball(thumb, Vector3(.011, .017, .004), SILVER, 12, 6)


func _touch(j: int) -> S:
	var b := S.new()
	var r := _radius(j)
	var out := _axis(j)
	var side := Vector3.UP.cross(out) * _handed(j)
	var p := _surface(j)
	var pin := pins[j]
	if kind == BASSOON and j == 6:
		_whisper(b, pin, p)
		return b
	var metal := Color("a9acbd") if kind <= PICCOLO else Shop.M
	var ring := j < 6 and (kind == CLARINET or kind == BASSOON)
	var cap := [Shop.I, Vector2(.80 * r, .0012), metal, Vector2(r, .002),
			Vector2(r, .004), SILVER, Vector2(.87 * r, .005)]
	if kind == OBOE and j == 0:
		# The little vent in the index plate is visible when rolled off.
		cap.append_array([Vector2(r * .28, .005), Shop.I, Vector2(r * .22, .004), Vector2(0, .004)])
	elif ring:
		cap.append_array([Vector2(r * .62, .005), Shop.I, Vector2(r * .58, .002)])
	else:
		cap.append_array([Vector2(.65 * r, .0055), metal, Vector2(.52 * r, .0048), Vector2(0, .0048)])
	b.turn(p, out, cap, 16)
	b.rod(p + out * .0035 - side * (.78 * r), pin, .0019, SILVER, 8)
	b.rod(pin - Vector3.UP * .005, pin + Vector3.UP * .005, r * .25, metal, 9)
	if kind == BASSOON and j in [7, 8]:
		var end := Vector3(pin.x, -.157 if j == 7 else -.112, pin.z)
		var spoon := end + side * (.027 if j == 7 else .021) + out * .008
		b.rod(pin, end, .0025, SILVER, 9)
		b.rod(end, spoon, .003, Shop.M)
		b.ball(spoon, Vector3(.012, .018, .004), SILVER, 12, 6)
	# Carry a low-joint pad right up to the little finger. Its rod
	# lies on the pin axis, so the pad and touch move together.
	if (kind == CLARINET and j in [10, 11, 12]) or (kind == OBOE and j in [9, 10]):
		var level := -.475 if j == 9 else (-.473 if kind == CLARINET and j == 10 else -.455 - .014 * (j - 10))
		var reach := Vector3(pin.x, level, pin.z)
		var touch := reach + side * (.014 if not closed[j] else -.014) + out * .008
		b.rod(pin, reach, .0019, Shop.M, 8)
		b.rod(reach, touch, .002, SILVER, 8)
		b.ball(touch, Vector3(.008, .007, .003), SILVER, 12, 5)
		return b
	# A short spoon opposite a closed pad, or a long foot roller.
	if closed[j] or (kind <= PICCOLO and j in [9, 10]):
		var end := pin - side * r * 1.3 + out * .004
		if kind <= PICCOLO and j == 11:
			# The C/D trill holes are at the head, operated from
			# between the fingers of the right hand.
			var tail := pin + Vector3.DOWN * (.137 if kind == PICCOLO else .229)
			b.rod(pin, tail, .0016, SILVER, 8)
			end = tail - side * .009 + out * .008
			b.ball(end, Vector3(.006, .005, .006), SILVER, 9, 5)
			b.rod(tail, end, .002, SILVER, 8)
			return b
		if kind <= PICCOLO and j in [9, 10]:
			# Both rollers are on the pad side of the pivot. Pushing
			# either one down must bring the corresponding cup down.
			var foot := Vector3(pin.x, -.504 if kind == FLUTE else -.282, pin.z)
			b.rod(pin, foot, r * .17, SILVER, 8)
			end = foot + side * (r * .99) + out * .009
			b.rod(foot, end, .0019, SILVER, 8)
			b.rod(end - Vector3.UP * r, end + Vector3.UP * r, r * .48, SILVER, 12)
			return b
		else:
			b.ball(end, Vector3(.006, r * .95, .005), SILVER, 10, 5)
		b.rod(pin, end, .0018, SILVER, 8)
	return b


func move(keys: Array[MeshInstance3D], mask: int, dt: float) -> void:
	for j in keys.size():
		var press := (mask >> j) & 1
		var target := .0 if press != closed[j] else -.29
		if j == 0 and mask & Fingers.HALF:
			target = -.133
		var next := move_toward(opening[j], target, dt * 18.)
		if next != opening[j]:
			opening[j] = next
			var rot := Basis(Vector3.UP, next * _handed(j))
			keys[j].transform = Transform3D(rot, pins[j] - rot * pins[j])
