# Share the xylophone's swept strike and rebound with the kettle drums,
# suspended cymbals and drum kit. The kick has a real pedal arc in Z.
extends "res://town/band/percussion.gd"
const S := Shop.S
const Timpani := preload("res://town/band/timpani.gd")
const RED := Color("a83540")
const SKIN := Color("f4e7cb")
const BONGO := [Vector3(.165, .94, -.05), Vector3(.412, .94, -.05)]
const BONGO_RADIUS := [.092, .1095]
const BONGO_DEPTH := [.183, .193]
const WOOD_TIP := .0068
const ROLL_TIP := .019
const KICK := Vector3(0, .277, .017)
const PIVOT := Vector3(0, .062, -.048)
const TARGETS := [Vector3.ZERO, Vector3(.199, .723, -.16), Vector3(-.460, 1.04, .042),
		KICK, Vector3(-.105, .821, .223), Vector3(-.302, .659, -.163), Vector3(.434, 1.04, .238)]
var pedal: MeshInstance3D
var heel: MeshInstance3D
var hammer: Stroke
var shaker: MeshInstance3D
var whistle: MeshInstance3D
var air: Array[Parts.Note] = []
var cue := 0
var wood: Array[MeshInstance3D] = []
var soft: Array[MeshInstance3D] = []
var stick_changes := PackedFloat32Array()
var next_change := 0
var cymbals: Array[MeshInstance3D] = []
var ringing := PackedFloat32Array()
var roll: Parts.Note
var timpani: Timpani


func build(parent: Node3D, shop: Shop, score: Parts, index: int, at: Transform3D) -> Vector3:
	seat = index
	_peak = score.peak
	parent.add_child(stage)
	stage.transform = at
	stage.add_child(head)
	stage.name = score.titles[seat] + " instruments"
	if seat == 7:
		shop.part(head, "Kit", _kit)
		shop.part(head, "Field drum", _snare).position = Vector3(.199, 0, -.16)
		_plate(shop, TARGETS[2])
		_plate(shop, TARGETS[6])
		_striker(shop, TARGETS[5], .006)
		_striker(shop, TARGETS[1], .006)
		hammer = Stroke.new()
		hammer.rest = KICK
		pedal = shop.part(stage, "Bass beater", _beater)
		heel = shop.part(stage, "Footboard", _pedal)
		heel.position.z = -.27
		hammer.stick = pedal
		sticks.append(hammer)
	elif seat == 18:
		timpani = Timpani.new()
		timpani.build(head, shop, score.lines[seat], at)
		_striker(shop, Timpani.spot(1, 0), .026)
		_striker(shop, Timpani.spot(0, 1), .026)
	else:
		shop.part(head, "Bongos", _bongos)
		_plate(shop, Vector3(.26, 1.04, .264))
		_striker(shop, BONGO[0], ROLL_TIP)
		_striker(shop, BONGO[1], ROLL_TIP)
		if seat == 31:
			shop.part(head, "Glockenspiel", _glock)
			_striker(shop, _bar(99), .012)
			_striker(shop, _bar(90), .012)
		else:
			shaker = shop.part(stage, "Tambourine", _tambourine)
			whistle = shop.part(stage, "Whistle", _whistle)
	var hand := 0
	var rides := {}
	for n: Parts.Note in score.lines[seat]:
		if n.kind == 2:
			rides[n.start] = true
	var bongo_hand := 0
	var last_drum := -10.
	var snare_hand := 1
	for n: Parts.Note in score.lines[seat]:
		if stick_changes.size() % 2 == 1 and n.kind not in [8, 9]:
			stick_changes.append(maxf(last_drum, n.start - .45))
		match n.kind:
			1, 2, 3, 4, 5, 6:
				n.contact = TARGETS[n.kind]
				n.lane = 2 if n.kind == 3 else int(n.kind in [1, 6])
				if n.kind == 1:
					n.lane = 1 if rides.has(n.start) else snare_hand
					snare_hand = n.lane ^ 1
					n.contact.x += (n.lane - .5) * .081
			7:
				pass  # The timpani plan already chose the hand and striking point.
			8, 9:
				# Both hands alternate on each drum. Keep the grips apart
				# through a run and give each tip its own patch of hide.
				if n.start - last_drum > .5:
					bongo_hand = n.kind - 8
				n.lane = bongo_hand
				bongo_hand ^= 1
				n.contact = BONGO[n.kind - 8] + Vector3((n.lane - .5) * .054, 0, -.021)
				last_drum = n.end
				if stick_changes.size() % 2 == 0:
					stick_changes.append(n.start - .45)
			10:
				n.contact = _bar(n.key)
				n.lane = 2 + hand
				hand ^= 1
			11, 12, 13:
				n.contact = Vector3(.26, 1.04, .264)
				n.lane = hand
				hand ^= 1
			14, 15:
				air.append(n)
				continue
		sticks[n.lane].line.append(n)
	reset()
	return at * Vector3.UP * .89


func _plate(shop: Shop, at: Vector3) -> void:
	var centre := at + Vector3(0, -.010, .134)
	shop.part(head, "Tripod", _stand).position = centre - Vector3.UP * 1.03
	var plate := shop.part(head, "Ride", _cymbal)
	plate.position = centre
	cymbals.append(plate)
	ringing.append(-10.)


func _striker(shop: Shop, where: Vector3, radius: float) -> void:
	var stick := Stroke.new()
	stick.side = -1. if sticks.size() % 2 == 0 else 1.
	stick.rest = where
	stick.radius = radius
	if seat == 7:
		stick.stick = shop.part(stage, "Stick", _stick)
	elif radius == ROLL_TIP:
		# Keep each implement attached to its own mesh throughout the
		# performance. The common grip controls pose and visibility.
		stick.stick = Node3D.new()
		stage.add_child(stick.stick)
		wood.append(shop.part(stick.stick, "Stick", _stick))
		soft.append(shop.part(stick.stick, "Felt " + str(radius), _mallet.bind(radius)))
	else:
		stick.stick = shop.part(stage, "Felt " + str(radius), _mallet.bind(radius))
	sticks.append(stick)


# Change implements between phrases. Both meshes already exist at boot.
func _implements(use_wood: bool) -> void:
	for i in 2:
		wood[i].visible = use_wood
		soft[i].visible = not use_wood
		sticks[i].radius = WOOD_TIP if use_wood else ROLL_TIP


func reset(clear_count := true) -> void:
	next_change = 0
	if not wood.is_empty():
		_implements(false)
	super.reset(clear_count)
	cue = 0
	roll = null
	if timpani:
		timpani.reset()
	ringing.fill(-10.)
	for plate in cymbals:
		plate.rotation.x = 0.
	if shaker:
		_shake(-1., 0.)


func _pose(s: Stroke, target: Vector3, height: float) -> void:
	if s == hammer:
		var angle := -height * 4.1
		var rotation := Basis(Vector3.RIGHT, angle)
		s.tip = PIVOT + rotation * (KICK - PIVOT)
		pedal.transform = Transform3D(rotation, PIVOT)
		heel.rotation.x = angle * .46 - .103
	elif timpani:
		# Aim the handle at the corresponding wrist, even on the outer drums.
		s.tip = target + Vector3.UP * height
		var wrist := Timpani.PLAYER + Vector3(.159 * s.side, target.y, 0.)
		var yaw := Basis.looking_at(target.direction_to(wrist))
		var tilt := Basis(Vector3.RIGHT, .175 + height * 2.24)
		s.stick.transform = Transform3D(yaw * tilt, s.tip + Vector3.UP * s.radius)
	else:
		super._pose(s, target, height)


func _touch(from: Vector3, to: Vector3, note: Parts.Note) -> bool:
	var inverse := head.transform.affine_inverse()
	var a := inverse * from
	var b := inverse * to
	var p := note.contact
	if note.kind == 3:
		return a.z < p.z and b.z >= p.z - .00001 and b.distance_squared_to(p) < .035
	if a.y <= p.y or b.y > p.y + .00001 or a.y <= b.y:
		return false
	var impact := a.lerp(b, (a.y - p.y) / (a.y - b.y))
	if note.kind == 10:
		return absf(impact.x - p.x) < .013 and absf(impact.z - p.z) < .055
	if impact.distance_squared_to(p) > .0064:
		return false
	if note.kind in [2, 6, 11, 12, 13]:
		ringing[int(note.kind == 6)] = note.start
		roll = note if note.kind == 13 else null
	return true


func move(time: float, players: Players, attention := 0.) -> void:
	while next_change < stick_changes.size() and time >= stick_changes[next_change]:
		_implements(next_change % 2 == 0)
		next_change += 1
	if timpani:
		timpani.advance(time)
	super.move(time, players, attention)
	if next_change % 2 == 1:
		_uncross(time, 0, .043)
	if seat == 18:
		_uncross(time)
	elif seat == 31:
		_uncross(time, 2, .046)
	# Each roll is one recorded crescendo. Keep alternating the two
	# soft sticks at the rim without retriggering the whole recording.
	if roll and time > roll.start and time < roll.end:
		var age := time - roll.start
		var mix := smoothstep(0., .08, age) * smoothstep(0., .09, roll.end - time)
		for i in 2:
			var s := sticks[i]
			var spot := roll.contact + Vector3(.071 * s.side, 0, .02)
			var height := .061 * (.5 + .5 * cos(52. * age + PI * i))
			_pose(s, s.tip.lerp(spot, mix), height * mix)
		ringing[0] = time - .053 + .021 * sin(age * 39.)
	for i in cymbals.size():
		var age := time - ringing[i]
		if age < 1.55:
			cymbals[i].rotation.x = .133 * sin(age * 42.) * exp(-age * 4.6)
	if shaker:
		while cue < air.size() and air[cue].start <= time:
			players.play(air[cue])
			hits += 1
			cue += 1
		_shake(time, attention)


func _shake(time: float, attention: float) -> void:
	var n := air[cue - 1] if cue else null
	var age := time - n.start if n else 5.
	var blow := 0.
	var shake := 0.
	if n and n.kind == 15:
		blow = 1. - smoothstep(n.end, n.end + .23, time)
	elif n:
		shake = cos(age * 39.) * exp(-age * 11.)
	if cue < air.size() and air[cue].kind == 15:
		blow = maxf(blow, smoothstep(air[cue].start - .28, air[cue].start, time))
	whistle.position = Vector3(-.194, 1.056, .02).lerp(Vector3(.0, 1.57, -.214), blow)
	whistle.rotation.x = .67 * (1. - blow)
	shaker.position = Vector3(-.278 + shake * .051, 1.024 + .082 * shake + attention, .12)
	shaker.rotation = Vector3(-.43, .41, .14 + .45 * shake)


static func _shell(b: S, p: Vector3, r: float, depth: float, finish: Color) -> void:
	b.turn(p, Vector3.DOWN, [SKIN, Vector2(0, 0), Vector2(r, 0), Shop.M, Vector2(r + .006, -.005),
			Vector2(r + .006, .013), finish, Vector2(r, .019), Vector2(.87 * r, depth - .019),
			Shop.M, Vector2(.89 * r, depth - .014), Vector2(.89 * r, depth), Shop.I, Vector2(0, depth)], 28)
	for i in 8:
		var v := Vector3.BACK.rotated(Vector3.UP, i * TAU / 8.)
		b.rod(p + v * (r + .003) + Vector3.DOWN * depth * .28,
				p + v * (.927 * r) + Vector3.DOWN * depth * .66, .007, Shop.M, 9)
		b.rod(p + v * (r + .004), p + v * (r * .88 + .004) + Vector3.DOWN * depth, .004, Shop.M)
		b.ball(p + v * (r + .005), Vector3(.008, .008, .008), Shop.T, 7, 4)


static func _kit() -> S:
	var b := S.new()
	b.frame = Transform3D(Basis(Vector3.LEFT, PI / 2), KICK)
	_shell(b, Vector3.ZERO, .265, .393, RED)
	b.frame = Transform3D.IDENTITY
	b.turn(KICK + Vector3.BACK * .392, Vector3.BACK, [Shop.I, Vector2(0, 0), Vector2(.226, 0),
			Shop.M, Vector2(.239, .002), Vector2(.237, .009), SKIN, Vector2(.228, .009), Vector2(0, .009)], 30)
	b.lettering("S", KICK + Vector3.BACK * .4012, .14, .156, Shop.Band.NAVY)
	for i in [4, 5]:
		var p: Vector3 = TARGETS[i]
		_shell(b, p, .139 if i == 4 else .164, .211, RED)
		if i == 4:
			b.rod(p + Vector3.DOWN * .205, Vector3(p.x, .454, p.z), .012, Shop.M)
		else:
			for leg in 3:
				var dir := Vector3.RIGHT.rotated(Vector3.UP, TAU * leg / 3.)
				var clamp_at := p + dir * .152 + Vector3.DOWN * .151
				var foot := Vector3(p.x, .016, p.z) + dir * .188
				b.ball(clamp_at, Vector3(.017, .025, .017), Shop.T)
				b.rod(clamp_at, foot, .008, Shop.M)
				b.ball(foot, Vector3.ONE * .015, Shop.I)
	for side: float in [-1., 1.]:
		b.rod(Vector3(.221 * side, .26, .36), Vector3(.31 * side, .01, .42), .011, Shop.T)
	b.box(Vector3(0, .012, -.143), Vector3(.088, .019, .33), Shop.I)
	b.rod(Vector3(.026, 0, -.048), PIVOT, .009, Shop.T)
	return b


static func _beater() -> S:
	var b := S.new()
	var felt := KICK - PIVOT - Vector3.BACK * .022
	b.rod(Vector3.ZERO, felt, .005, Shop.M)
	b.ball(felt, Vector3(.025, .029, .022), SKIN, 12, 8)
	return b


static func _pedal() -> S:
	var b := S.new()
	b.box(Vector3(0, .016, .12), Vector3(.073, .009, .238), Shop.T)
	for i in 6:
		b.box(Vector3(0, .023, .052 + i * .024), Vector3(.059, .003, .006), Shop.M)
	return b


static func _bongos() -> S:
	var b := S.new()
	for i in 2:
		_bongo(b, BONGO[i], BONGO_RADIUS[i], BONGO_DEPTH[i])
	# Both shells clamp to one hardwood bridge, with a socket underneath.
	var bridge := Vector3(.28, .835, -.05)
	b.box(bridge, Vector3(.117, .064, .067), Color("9b502e"))
	b.box(bridge, Vector3(.032, .068, .071), Shop.T)
	for side: float in [-1., 1.]:
		var end := bridge + Vector3.BACK * side * .035
		b.rod(end, end + Vector3.BACK * side * .006, .009, Shop.M, 6)
	var foot := Vector3(bridge.x, .014, bridge.z)
	b.turn(foot, Vector3.UP, [Shop.T, Vector2(.017, .094), Vector2(.017, .348),
			Shop.M, Vector2(.019, .351), Vector2(.019, .367), Shop.T, Vector2(.012, .369),
			Shop.M, Vector2(.012, .749), Shop.I, Vector2(.021, .76),
			Vector2(.021, .795)], 12)
	for j in 3:
		var tip := foot + Vector3.RIGHT.rotated(Vector3.UP, j * TAU / 3.) * .186
		b.rod(foot + Vector3.UP * .32, tip, .011, Shop.M)
		b.rod(foot + Vector3.UP * .103, tip.lerp(foot + Vector3.UP * .32, .26), .007, Shop.T)
		b.ball(tip, Vector3(.019, .014, .019), Shop.I)
	return b


static func _bongo(b: S, p: Vector3, r: float, depth: float) -> void:
	# The hide wraps over the bearing edge. The hoop and the four hooked
	# lugs sit below the playing surface. The bottom is an open throat.
	var throat := r * .71
	var wood := Color("ba662b")
	var dark := Color("75351e")
	b.turn(p, Vector3.DOWN, [Color("f1d39d"), Vector2.ZERO, Vector2(.70 * r, 0),
			Color("eac48d"), Vector2(r - .005, 0), Color("e2b679"),
			Vector2(r, .003), Vector2(r + .002, .008), Vector2(r + .002, .020),
			Shop.I, Vector2(r + .008, .020), Shop.M, Vector2(r + .011, .023),
			Vector2(r + .011, .036), Shop.T, Vector2(r + .007, .04),
			Shop.I, Vector2(r, .041), dark, Vector2(r - .001, .049),
			wood, Vector2(r - .004, .067), Vector2(.83 * r, .119),
			Vector2(throat, depth - .04), dark, Vector2(throat, depth - .024),
			Shop.I, Vector2(throat + .008, depth - .023), Shop.M,
			Vector2(throat + .011, depth - .019), Vector2(throat + .011, depth - .004),
			Shop.T, Vector2(throat + .006, depth), Vector2(throat - .009, depth),
			dark, Vector2(throat - .012, depth - .004), Shop.I,
			Vector2(throat - .012, depth - .056), Vector2(r - .014, .008),
			Color("bc8850"), Vector2(0, .008)], 36)
	b.hoop(p + Vector3.DOWN * .022, Vector3.UP, r + .009, .0029, Shop.M, 36, 5)
	b.hoop(p + Vector3.DOWN * .039, Vector3.UP, r + .007, .0023, Shop.T, 36, 5)
	b.hoop(p + Vector3.DOWN * .058, Vector3.UP, r - .002, .0015, Color("f5be60"), 36, 5)
	b.hoop(p + Vector3.DOWN * (depth - .033), Vector3.UP, throat, .0016, Color("f5be60"), 36, 5)
	for j in 4:
		var v := Vector3.BACK.rotated(Vector3.UP, (j + .5) * PI / 2.)
		var lip := p + v * (r + .008) + Vector3.DOWN * .023
		var lug := p + v * (throat + .019) + Vector3.DOWN * (depth - .011)
		b.pipe(S.bend([lip + Vector3.DOWN * .006, lip + Vector3.UP * .008,
				lip + v * .012 + Vector3.UP * .008, lip + v * .011 + Vector3.DOWN * .018,
				lug], .005), .004, .004, Shop.M, 8)
		b.rod(lug - v * .014, lug, .009, Shop.T, 8)
		b.turn(lug, Vector3.DOWN, [Shop.M, Vector2(.004, -.01), Vector2(.011, -.008),
				Vector2(.011, .008), Shop.I, Vector2(.009, .010),
				Shop.M, Vector2(.009, .025), Shop.T, Vector2(.004, .026),
				Vector2(.004, .033), Vector2(0, .033)], 6)



static func _bar(k: int) -> Vector3:
	var naturals := 0
	for j in range(84, k):
		naturals += int(not BLACK[j % 12])
	var sharp: bool = BLACK[k % 12]
	return Vector3(-.042 - .032 * (naturals - .5 * int(sharp)), .960 if sharp else .924, .11 if sharp else -.068)


static func _glock() -> S:
	var b := S.new()
	b.box(Vector3(-.269, .884, .02), Vector3(.544, .048, .387), Shop.Band.NAVY)
	for side: float in [-1., 1.]:
		b.rod(Vector3(-.269 + .214 * side, .861, .02), Vector3(-.269 - .194 * side, .026, .02), .017, Shop.T)
		b.rod(Vector3(-.269 - .194 * side, .026, -.159), Vector3(-.269 - .194 * side, .026, .199), .016, Shop.M)
	for k in range(84, 109):
		var p := _bar(k)
		var len := .184 - (k - 84) * .003
		b.box(p - Vector3.UP * .007, Vector3(.028, .014, len), Shop.M if BLACK[k % 12] else Color("dcddea"))
		for end: float in [-1., 1.]:
			var pin := p + Vector3.BACK * end * len * .34
			b.rod(pin - Vector3.UP * .058, pin + Vector3.UP * .003, .0025, Shop.I, 6)
			b.ball(pin + Vector3.UP * .003, Vector3(.0038, .0014, .0038), Shop.T)
	return b


static func _tambourine() -> S:
	var b := S.new()
	b.turn(Vector3.ZERO, Vector3.BACK, [Shop.Band.DARK, Vector2(.117, -.024),
			Vector2(.127, -.024), Vector2(.127, .023), Shop.P, Vector2(.12, .024), Vector2(0, .024)], 30)
	b.hoop(Vector3.BACK * .024, Vector3.BACK, .124, .003, Shop.G, 36, 6)
	for j in 10:
		var p := Vector3.UP.rotated(Vector3.BACK, TAU * j / 10.) * .13
		b.rod(p - Vector3.BACK * .018, p + Vector3.BACK * .018, .003, Shop.G)
		for side: float in [-1., 1.]:
			b.turn(p, Vector3.BACK * side, [Shop.M, Vector2(0, 0), Vector2(.022, .006), Vector2(.022, .009), Vector2(0, .007)], 14)
	return b


static func _whistle() -> S:
	var b := S.new()
	b.turn(Vector3.LEFT * .019, Vector3.RIGHT, [Shop.T, Vector2(0, 0), Shop.M,
			Vector2(.023, 0), Vector2(.023, .038), Shop.T, Vector2(0, .038)], 16)
	b.box(Vector3(0, .009, -.034), Vector3(.028, .017, .052), Shop.M)
	b.box(Vector3(0, .022, -.009), Vector3(.015, .001, .009), Shop.I)
	b.hoop(Vector3(0, 0, .028), Vector3.RIGHT, .009, .002, Shop.G, 10, 4)
	return b
