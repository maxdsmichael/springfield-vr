# The mouth stays put while a player takes a breath. Cups close against
# the tone holes. Pistons travel down their own casings, including the
# slanted bank on the tuba.
extends RefCounted
const Shop := preload("res://town/band/workshop.gd")
const Parts := preload("res://town/band/parts.gd")
const S := Shop.S
const W := Shop.W
const FLUTE := 0
const PICCOLO := 1
const OBOE := 2
const CLARINET := 3
const BASSOON := 4
const TRUMPET := 5
const TUBA := 6
const NAMES := ["Flute", "Piccolo", "Oboe", "Clarinet", "Bassoon", "Trumpet", "Tuba"]
const SILVER := Color("d6d7e1")
const GRENADILLA := Color("34293a")
const MAPLE := Color("a44327")
const Fingers := preload("res://town/band/fingers.gd")
const Keywork := preload("res://town/band/keywork.gd")
const Mutes := preload("res://town/band/mutes.gd")
var action: Keywork
var third: MeshInstance3D
var body := Node3D.new()
var keys: Array[MeshInstance3D] = []
var mutes := []
var seat: int
var kind: int
var line: Array
var current := -1
var _anchor := Vector3.ZERO
var _mouth := Vector3(0, 1.235, .05)
var _axis := Vector3.UP
var _pose := Basis.IDENTITY
var _press := .0048
var _travel := 0.


func build(parent: Node3D, shop: Shop, score: Parts, index: int, at: Transform3D) -> Vector3:
	seat = index
	line = score.lines[seat]
	var root := Node3D.new()
	root.transform = at
	parent.add_child(root)
	root.add_child(body)
	match seat:
		4: kind = FLUTE
		9: kind = PICCOLO
		11, 14: kind = OBOE
		22, 23: kind = CLARINET
		24, 25: kind = BASSOON
		29: kind = TUBA
		_: kind = TRUMPET
	body.name = score.titles[seat]
	var bell := Vector3(0, -.58, 0)
	if kind >= TRUMPET:
		var big := kind == TUBA
		shop.part(body, NAMES[kind], W.tuba.bind(true) if big else W.trumpet.bind(true))
		_anchor = Vector3(-.070, .772, -.16) if big else Vector3(-.022, .044, -.305)
		bell = Vector3(.192, 1., .055) if big else Vector3(.021, .048, .281)
		_axis = Basis(Vector3.BACK, -.16).y if big else Vector3.UP
		_press = .021 if big else .0135
		for j in 3:
			var cap := shop.part(body, NAMES[kind] + " piston", _piston)
			cap.basis = Basis(Vector3.BACK, -.16) if big else Basis.IDENTITY
			keys.append(cap)
		if not big:
			third = shop.part(body, "Third valve slide", Shop.third_slide)
			mutes = Mutes.prepare(root, shop, line, bell, false)
		else:
			_mouth = Vector3(-.124, 1.357, .05)
	else:
		action = Keywork.new()
		action.setup(kind)
		shop.part(body, NAMES[kind], _instrument)
		_axis = Vector3.BACK
		if kind <= PICCOLO:
			_pose = Basis(Vector3.BACK, -1.41) * Basis(Vector3.DOWN, .09)
			# The head joint lies beside the lip, projecting to the right.
			_pose = Basis(Vector3.UP, .24) * _pose
			_mouth.z = .118
			_anchor = Vector3.FORWARD * .017
			bell.y = -.326 if kind == PICCOLO else -.602
		elif kind == BASSOON:
			_pose = Basis(Vector3.BACK, -.185) * Basis(Vector3.RIGHT, -.078)
			bell = Vector3(.068, .391, .19)
		else:
			_pose = Basis(Vector3.RIGHT, -.71 if kind == OBOE else -.54)
			if kind == OBOE:
				_anchor = Vector3.UP * .0155
		action.build(shop, body, NAMES[kind], keys)
	reset()
	return at * (_mouth + _pose * (bell - _anchor))


func _piston() -> S:
	var b := S.new()
	var h := .222 if kind == TUBA else .167
	var r := .021 if kind == TUBA else .0135
	b.turn(Vector3.UP * h, Vector3.UP, [SILVER, Vector2(.34 * r, -.002), Vector2(.34 * r, 1.45 * r),
			Shop.G, Vector2(r, 1.55 * r), Vector2(r, 1.87 * r), Shop.P, Vector2(.84 * r, 1.91 * r),
			Vector2(0, 1.98 * r)], 16)
	return b


func _instrument() -> S:
	var b := S.new()
	if kind <= PICCOLO:
		var len := .326 if kind == PICCOLO else .602
		var metal := GRENADILLA if kind == PICCOLO else SILVER
		var crown := -.044 if kind == PICCOLO else -.068
		b.turn(Vector3.ZERO, Vector3.DOWN, [Shop.M, Vector2(0, crown), Vector2(.014, crown),
				Vector2(.014, crown + .006), SILVER, Vector2(.011, crown + .007), Vector2(.011, .112), metal,
				Vector2(.011, .115), Vector2(.011, len), SILVER, Vector2(.013, len),
				Vector2(.013, len + .005), Shop.I, Vector2(.009, len + .005), Vector2(0, len - .018)], 18)
		b.ball(Vector3.FORWARD * .010, Vector3(.019, .015, .006), SILVER, 14, 6)
		b.ball(Vector3.FORWARD * .015, Vector3(.007, .005, .002), Shop.I, 16, 6)
		for end: float in [crown + .009, .098, .108, len - .013]:
			b.hoop(Vector3.DOWN * end, Vector3.UP, .011, .0013, Shop.M, 20)
		for i in 18:
			var point := Vector3.BACK.rotated(Vector3.UP, TAU * i / 18.) * .014
			b.rod(point + Vector3.DOWN * crown, point + Vector3.DOWN * (crown + .006), .0006, SILVER)
		for ratio: float in [.185, .208, .807, .929]:
			b.hoop(Vector3.DOWN * len * ratio, Vector3.UP, .011, .002, Shop.M, 14, 5)
	elif kind == BASSOON:
		b.turn(Vector3(.068, -.829, .19), Vector3.UP, [Shop.M, Vector2(0, 0), Vector2(.035, .006),
				MAPLE, Vector2(.034, .022), Vector2(.031, .51), Vector2(.039, 1.167),
				Shop.P, Vector2(.043, 1.211), Vector2(.043, 1.22), GRENADILLA,
				Vector2(.032, 1.22), Vector2(.022, 1.116), Vector2(0, 1.1)], 22)
		b.turn(Vector3(0, -.824, .19), Vector3.UP, [MAPLE, Vector2(.035, 0), Vector2(.028, .541),
				Vector2(.021, .835), SILVER, Vector2(.023, .851), Vector2(.023, .867), Vector2(0, .868)], 16)
		b.box(Vector3(.034, -.678, .19), Vector3(.069, .305, .061), MAPLE)
		b.turn(Vector3(.034, -.838, .19), Vector3.UP, [SILVER, Vector2(0, 0),
				Vector2(.036, 0), Vector2(.037, .011), Vector2(.036, .031),
				Vector2(.034, .033)], 20)
		for x: float in [.0, .068]:
			b.turn(Vector3(x, -.836, .19), Vector3.UP, [Shop.M, Vector2(0, 0),
					Vector2(.032, 0), SILVER, Vector2(.036, .005), Vector2(.036, .032),
					Shop.T, Vector2(.034, .033)], 18)
		b.box(Vector3(.034, -.819, .19), Vector3(.066, .032, .071), SILVER)
		b.pipe(S.flow([Vector3(0, .04, .19), Vector3(0, .111, .182), Vector3(0, .131, .125),
				Vector3(0, .039, .07), Vector3(0, .01, .031)], 4), .008, .004, SILVER, 9)
		b.ball(Vector3(0, .006, .018), Vector3(.007, .004, .024), Shop.L, 14, 5)
		b.rod(Vector3(0, .007, .022), Vector3(0, .010, .034), .0058, Shop.V, 12)
		# Flattened cane blades, brass wire and the binding at the butt.
		for side: int in [-1, 1]:
			b.ball(Vector3(0, .003 + side * .0013, .006), Vector3(.0074, .0011, .012), Shop.L, 14, 6)
		for z: float in [.014, .018, .030]:
			b.hoop(Vector3(0, .005 + z * .12, z), Vector3.BACK, .0052, .0007, Shop.G, 12, 5)
		for y: float in [-.53, -.245, .217]:
			b.hoop(Vector3(.068, y, .19), Vector3.UP, .036, .004, SILVER, 16, 6)
	else:
		var oboe := kind == OBOE
		var r := .034 if oboe else .049
		b.turn(Vector3.ZERO, Vector3.DOWN, [Shop.L if oboe else Shop.I, Vector2(.003, 0),
				Vector2(.005 if oboe else .013, .042), Shop.G, Vector2(.007 if oboe else .014, .053),
				Vector2(.008 if oboe else .015, .069), GRENADILLA, Vector2(.016, .073),
				Vector2(.016, .416), Vector2(.020, .54), Vector2(.024, .588),
				Vector2(r * .66 + .006, .623), Vector2(r, .643),
				SILVER, Vector2(r + .001, .649), Vector2(r, .653), Shop.I,
				Vector2(r - .005, .653), Vector2(.016, .591), Vector2(0, .564)], 20)
		for y: float in [.076, .105, .31, .542, .559]:
			b.hoop(Vector3.DOWN * y, Vector3.UP, .016 if y < .4 else .021, .0026, SILVER, 16, 6)
		if oboe:
			b.rod(Vector3.DOWN * .021, Vector3.DOWN * .041, .0055, Shop.V, 12)
			for side: int in [-1, 1]:
				b.ball(Vector3(0, .0035, side * .0009), Vector3(.0037, .012, .0008), Shop.L, 12, 5)
			for turn in 6:
				b.hoop(Vector3.DOWN * (.022 + turn * .003), Vector3.UP, .0054, .0007, Shop.V, 12, 5)
			b.hoop(Vector3.DOWN * .042, Vector3.UP, .0051, .0011, Shop.G, 12, 6)
		else:
			# Flatted beak, cane reed and the two ligature screws.
			b.box(Vector3(0, -.033, -.009), Vector3(.012, .061, .002), Shop.L)
			for h: float in [.044, .059]:
				b.hoop(Vector3.DOWN * h, Vector3.UP, .014, .0018, Shop.G, 18)
				b.rod(Vector3(-.009, -h, -.015), Vector3(.011, -h, -.015), .0019, Shop.M)
				b.ball(Vector3(.012, -h, -.015), Vector3(.004, .003, .003), Shop.G)
			b.turn(Vector3.DOWN * .070, Vector3.DOWN, [GRENADILLA, Vector2(.016, 0),
					Vector2(.019, .018), Vector2(.018, .048), Vector2(.016, .058)], 18)
	action.hardware(b)
	return b


func fingering(k: int) -> int:
	match kind:
		FLUTE: return Fingers.flute(k)
		PICCOLO: return Fingers.flute(k - 12)
		OBOE: return Fingers.oboe(k)
		CLARINET: return Fingers.clarinet(k + 2)
		BASSOON: return Fingers.bassoon(k)
		TUBA: return Fingers.piston(k + 26)
		_: return Fingers.piston(k + 2)


# Concert B3 and C4 are the low written C sharp and D on a B-flat trumpet.
# Amounts vary with player and horn. Use the ring only in this register.
static func third_pull(key: int) -> float:
	return .023 if key == 59 else (.013 if key == 60 else 0.)


func _third_at(time: float) -> float:
	# Fingers prepare just before the attack. The heavier slide starts
	# earlier, stays out on repeats and lands even on a short video frame.
	var i := current
	if i >= 0 and time < line[i].start:
		i -= 1
	var last: Parts.Note = line[i] if i >= 0 else null
	var coming: Parts.Note = line[i + 1] if i + 1 < line.size() else null
	var here := third_pull(last.key) if last else 0.
	if here > 0. and (not coming or coming.start - last.end > .30):
		here *= 1. - smoothstep(last.end + .056, last.end + .158, time)
	if not coming or coming.start - time > .084:
		return here
	var travel := .084
	if last:
		travel = minf(travel, (coming.start - last.start) * .48)
	if travel <= 0.:
		return here
	return lerpf(here, third_pull(coming.key), smoothstep(coming.start - travel, coming.start, time))


func reset() -> void:
	current = -1
	_travel = 0.
	move(-1., 1., 0., 0.)


func move(time: float, dt: float, lift: float, attention: float) -> void:
	while current + 1 < line.size() and line[current + 1].start <= time + .019:
		current += 1
	var n: Parts.Note = line[current] if current >= 0 else null
	var playing := n and time <= n.end
	var attack := 0.
	var held := n and time < n.end + .32
	var mask := fingering(n.key) if held else 0
	var shake := 0.
	var whinny := false
	if playing:
		var age := maxf(0., time - n.start)
		attack = exp(-age * 13.)
		if n.style == 6:
			# Match the two recorded whole-tone trills, including
			# the sustained resolution on the long one.
			var long := n.end - n.start > 1.
			var phase := age * 54. - 1.2 if long else age * 53. - .7
			if sin(phase) > 0. and (not long or age < 2.08):
				mask = fingering(n.key + 2)
		if kind == BASSOON and n.key >= 57 and n.key <= 60 and age < .064:
			mask |= Fingers.B_FLICK
		if n.style == 5:
			whinny = true
			shake = sin((13.6 + age * 6.7) * PI * age) * .031
	if action:
		action.move(keys, mask, dt)
	else:
		for j in keys.size():
			var base := Vector3(0, -.087, W.VALVES[j])
			if kind == TUBA:
				base = Vector3((j - 1) * .060, .345 + (1 - j) * .009, .098)
			var press := float((mask >> j) & 1)
			if whinny:
				press = .54 + shake * (6. if j == 1 else -3.)
			var target := base - _axis * (_press * press)
			keys[j].position = keys[j].position.move_toward(target, dt * 1.24)
		if third:
			third.position.z = _third_at(time)
	_travel = move_toward(_travel, attack, dt * 17.)
	var nod := .026 * _travel + attention + shake
	var drop := (1. - lift) * (.052 if kind == TUBA else (.092 if kind == BASSOON else .18))
	var pose := Basis(Vector3.RIGHT, drop - nod) * _pose
	if kind <= PICCOLO:
		pose = Basis(Vector3.BACK, drop + nod) * pose
	body.transform = Transform3D(pose, _mouth + Vector3.UP * (.34 * attention - drop) - pose * _anchor)
	for mute: Mutes in mutes:
		mute.move(time, body.transform)
