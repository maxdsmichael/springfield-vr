# A wind or string player facing the podium along local +Z.
extends RefCounted
const Parts := preload("res://town/band/parts.gd")
const Shop := preload("res://town/band/workshop.gd")
const Strings := preload("res://town/band/strings.gd")
const Horn := preload("res://town/band/horn.gd")
const SAX := 0
const HORN := 1
const TROMBONE := 2
const BOW := 3
# Concert E2 through F5. Use the fourth position G4 rather than
# treating the flat seventh partial as an in-tune first position.
const POSITIONS := [7, 6, 5, 4, 3, 2, 1, 7, 6, 5, 4, 3,
		2, 1, 5, 4, 3, 2, 1, 4, 3, 2, 1, 3, 2, 1, 5, 4,
		3, 2, 1, 4, 3, 2, 1, 3, 2, 1]
const SAX_HEIGHTS := [.646, .596, .544, .462, .406, .348]
# Written C through B. The six bits run down the two key stacks.
# The crook vent takes over from the body vent at written A5.
# Neck, palms, side E and B flat, G sharp, low E flat, body vent and thumb.
const SAX_THROW := [-.061, .142, .142, .142, .232, .232, .117, .143, .158, .177]
const NECK := 1 << 6
const PALM_D := 1 << 7
const PALM_EB := 1 << 8
const PALM_F := 1 << 9
const SIDE_E := 1 << 10
const SIDE_BB := 1 << 11
const G_SHARP := 1 << 12
const LOW_EB := 1 << 13
const PEARLS := [2, 0, 63, 63 | LOW_EB, 31, 15, 23, 7, 7 | G_SHARP, 3, 3 | SIDE_BB, 1]
# Written D6 through C7. Altissimo uses one of several possible tenor
# fingerings, depending on the horn and the player's voicing.
const HIGH := [PALM_D, PALM_D | PALM_EB, PALM_D | PALM_EB | SIDE_E,
		PALM_D | PALM_EB | PALM_F | SIDE_E, 13 | LOW_EB, 37, 5, 30, PALM_D | 6, 45, 62]
# Written C4 to G4 on F. From Ab4 the thumb selects the Bb side.
const F_SIDE := [0, 3, 1, 2, 0, 1, 2, 0]
const BB_SIDE := [0, 6, 3, 2, 0, 1, 2, 0, 6, 3, 1, 2]
const LOWER := [0, 7, 5, 6, 3, 1, 2, 0, 6, 3, 1, 2]
const Mutes := preload("res://town/band/mutes.gd")
var seat: int
var kind: int
var point: Vector3
var root := Node3D.new()
var body := Node3D.new()
var line: Array
var cursor := -1
var strings: Strings
var keys: Array[MeshInstance3D] = []
var cranks: Array[MeshInstance3D] = []
var rods: Array[MeshInstance3D] = []
var slide: MeshInstance3D
var triggers: Array[MeshInstance3D] = []
var _sax_angles := PackedFloat32Array()
var _sax_pins := PackedVector3Array()
var mutes := []
var _home: Transform3D
var _rest: Transform3D
var _pivot := Vector3.ZERO
var _attack := 0.
var _yaw := 0.
var _angle := Vector4.ZERO


func build(parent: Node3D, shop: Shop, score: Parts, index: int, at: Transform3D) -> void:
	seat = index
	line = score.lines[seat]
	root.transform = at
	parent.add_child(root)
	root.add_child(body)
	var mouth := Vector3(0, 1.216, .07)
	var pose := Basis.IDENTITY
	var scale := 1.
	var lower := Vector3(0, -.106, .054)
	var dip := .098
	var anchor := Vector3.ZERO
	var emitter := Vector3.ZERO
	if seat in Parts.SAXES:
		kind = SAX
		shop.part(body, "Tenor", shop.sax)
		for j in Shop.SAX_KEYS:
			keys.append(shop.part(body, "Key" + str(j), Callable()))
		for height: float in SAX_HEIGHTS:
			var axis := Shop.KEY_OUT.normalized()
			_sax_pins.append(Shop.W._rail(height, axis, Vector3(axis.z, 0, -axis.x)))
		_sax_pins.append(Shop.W.OCTAVE_PIN)
		for j in 3:
			_sax_pins.append(Shop.W.palm_pin(j))
		for j in 2:
			_sax_pins.append(Shop.W.side_pin(j))
		_sax_pins.append(Shop.W.G_PIN)
		var out := Shop.KEY_OUT.normalized()
		_sax_pins.append(Shop.W._rail(.284, out, Vector3.UP.cross(out)))
		_sax_pins.append(Shop.W.BODY_PIN)
		_sax_pins.append(Shop.W.THUMB_PIN)
		_sax_angles.resize(keys.size())
		anchor = Vector3(-.319, .825, 0)
		pose = Basis(Vector3.UP, -1.32) * Basis(Vector3.BACK, -.08)
		scale = .895
		emitter = Vector3(.24, .52, .085)
		lower = Vector3(0, -.018, -.014)
		mouth.z = .03
		dip = .038
	elif seat in Parts.HORNS:
		kind = HORN
		shop.part(body, "Double horn", Horn.body)
		for j in 4:
			keys.append(shop.part(body, "Thumb" if j == 3 else "Lever", Horn.key.bind(j == 3)))
			cranks.append(shop.part(body, "Rotor", Horn.crank))
			rods.append(shop.part(body, "Linkage", Horn.rod))
			_valve(j, 0.)
		anchor = Horn.MOUTH
		pose = Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT) * Basis(Vector3.BACK, -1.08)
		pose = Basis(Vector3.UP, -.36) * pose
		emitter = Horn.BELL
	else:
		if seat in Parts.SLIDES:
			kind = TROMBONE
			var bass_bone := seat == 15
			shop.part(body, "Bass trombone" if bass_bone else "Tenor trombone", Shop.trombone.bind(bass_bone))
			for j in (2 if bass_bone else 1):
				var trigger := shop.part(body, "Trigger" + str(j), Shop.trigger.bind(j))
				trigger.position = Shop.trigger_pivot(j)
				triggers.append(trigger)
			slide = shop.part(body, "Slide", Shop.slide)
			mouth = Vector3(0, 1.53, -.045)
			lower = Vector3.DOWN * .091
			dip = .087
			pose = Basis(Vector3.RIGHT, -.026)
			emitter = Vector3(.089, .088, .56)
			if score.orchestra:
				mutes = Mutes.prepare(root, shop, line, emitter, true)
		else:
			kind = BOW
			lower = Vector3(0, -.042, -.028)
			strings = Strings.new()
			strings.build(body, shop, seat)
			if seat == 8 or seat == 6:
				var bass := seat == 8
				mouth = Vector3(0, 0, .038) if bass else Vector3(0, .225, .313)
				if bass:
					anchor = Vector3(0, 0, -.0925)
				pose = Basis(Vector3.RIGHT, -.13 if bass else -.265)
				scale = 1. if bass else 2.05
				emitter = Vector3(0, .55, .16) if bass else Vector3(0, .15, .049)
				lower = Vector3.ZERO
				if not bass:
					shop.part(root, "Endpin", func():
						var pin := Shop.S.new()
						pin.rod(Vector3(0, 0, .309), Vector3(0, .235, .29), .008, Shop.T)
						pin.ball(Vector3(0, .01, .309), Vector3.ONE * .016, Shop.I, 7, 4)
						return pin)
			else:
				mouth = Vector3(.072, 1.113, .085)
				# On the four-seat riser, angle the violin and viola necks
				# left so a neighbour's frog clears the scroll on long bows.
				var yaw := .69 if score.orchestra else .54
				pose = Basis(Vector3.UP, yaw) * Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)
				pose *= Basis(Vector3.UP, .33)
				scale = 1.135 if seat == 5 else 1.
				emitter = Vector3(0, .15, .049)
	pose = pose.scaled_local(Vector3.ONE * scale)
	_home = Transform3D(pose, mouth - pose * anchor)
	_pivot = mouth
	var lowered := Basis(Vector3.RIGHT, dip if kind != BOW else .065) * pose
	_rest = Transform3D(lowered, mouth + lower - lowered * anchor)
	point = at * (_home * emitter)
	body.transform = _rest


# Each leg takes half the extra length. With F engaged the positions
# spread out. Engaging both bass rotors gives D in closed position.
static func extension(note: int) -> float:
	if note >= 40:
		var index: int = POSITIONS[mini(note - 40, POSITIONS.size() - 1)] - 1
		return 1.37 * (pow(2., index / 12.) - 1.)
	if note == 39:
		return 1.83 * (pow(2., 2. / 12.) - 1.)
	if note > 34:
		return 2.178 * (pow(2., (38 - note) / 12.) - 1.)
	return clampf(1.37 * (pow(2., (34 - note) / 12.) - 1.), 0., .568)


static func valves(note: int) -> int:
	if note < 35 or note >= 40:
		return 0
	return 1 if note == 39 else 3


static func _reach(n: Parts.Note, time: float) -> float:
	var home := extension(n.key)
	var age := time - n.start
	if n.style == 3:
		# Dip after the attack, return early and hold through the tie.
		var bend := smoothstep(.115, .238, age) - smoothstep(.238, .44, age)
		return (1.37 + home) * pow(2., 1.06 * bend / 12.) - 1.37
	if n.style == 4:
		# The fall spans partials. Change lip slot while bringing the
		# slide back from the long position to the destination.
		return lerpf(home, .548, smoothstep(.081, .278, age)) + (
				extension(n.key - 8) - .548) * smoothstep(.278, .38, age)
	return home


func _slide(time: float, n: Parts.Note) -> void:
	var reach := _reach(n, time) if n else 0.
	var valve := valves(n.key) if n else 0
	var amount := 0.
	var imminent := 0
	if cursor + 1 < line.size():
		var coming: Parts.Note = line[cursor + 1]
		var gap := coming.start - time
		if gap <= .22:
			var goal := extension(coming.key)
			var lead := .043 + absf(goal - reach) * .20
			if n:
				lead = minf(lead, (coming.start - n.start) * .54)
			if lead > 0.:
				reach = lerpf(reach, goal, 1. - smoothstep(0., lead, gap))
			imminent = valves(coming.key)
			amount = 1. - smoothstep(0., .030, gap)
	slide.position.z = reach
	for j in triggers.size():
		var pressed := lerpf(float((valve >> j) & 1), float((imminent >> j) & 1), amount)
		triggers[j].rotation.x = (.23 if j == 0 else -.12) * pressed


static func fingering(instrument: int, concert: int) -> int:
	if instrument == SAX:
		var written := concert + 14
		if written >= 86:
			return NECK | HIGH[mini(written - 86, HIGH.size() - 1)]
		return PEARLS[written % 12] | (NECK if written >= 81 else 0)
	var written := concert + 7
	if written >= 68:
		return 8 | BB_SIDE[written % 12]
	if written < 60:
		return LOWER[posmod(written, 12)]
	return F_SIDE[written - 60]


func move(time: float, dt: float, lift: float, attention := 0.) -> void:
	var lead := 0. if slide else (.128 if strings else .023)
	while cursor + 1 < line.size() and line[cursor + 1].start <= time + lead:
		if strings and cursor >= 0 and time < minf(line[cursor].end, line[cursor + 1].start) - .014:
			break
		cursor += 1
		# A simultaneous pair is one stroke. Prepare both strings during
		# the same lead-in rather than replacing one finger at the attack.
		if strings and cursor + 1 < line.size() and is_equal_approx(line[cursor].start, line[cursor + 1].start):
			cursor += 1
	var n: Parts.Note = line[cursor] if cursor >= 0 else null
	var playing := n and time <= n.end
	if strings:
		var lower: Parts.Note
		if cursor > 0 and is_equal_approx(line[cursor - 1].start, n.start):
			lower = line[cursor - 1]
			if lower.key > n.key:
				var swap := lower
				lower = n
				n = swap
		strings.move(n, time, dt, lift, lower)
	elif slide:
		_slide(time, n)
	else:
		var held := n and time < n.end + .36
		var mask := fingering(kind, n.key) if held else 0
		if kind == SAX and held and n.key + 14 >= 74:
			mask |= 1 << 15
			if (mask & NECK) == 0:
				mask |= 1 << 14
		for i in keys.size():
			var down := mask & (1 << i)
			if kind == SAX:
				_sax_key(i, down != 0, dt)
			else:
				var next := move_toward(_angle[i], Horn.TOUCH if down else 0., dt * 12.)
				if _angle[i] != next:
					_valve(i, next)
	var accent := .0
	if n and time >= n.start:
		accent = exp(-12. * (time - n.start)) * minf(1., n.velocity / 50.)
	_attack = move_toward(_attack, accent, dt * 19.)
	_yaw = move_toward(_yaw, .023 if playing else .0, dt * .18)
	var base := _rest.interpolate_with(_home, lift)
	var sway := Basis(Vector3.UP, sin(time * 3.3 + seat) * _yaw)
	var nod := Basis(Vector3.RIGHT, -_attack * (.013 if kind == BOW else .041) - attention)
	# Keep the bass and cello planted while the other players breathe.
	if seat != 6 and seat != 8:
		base.origin.y += attention * .44
	body.transform = Transform3D(sway * nod * base.basis, _pivot + sway * nod * (base.origin - _pivot))
	for mute: Mutes in mutes:
		mute.move(time, body.transform)


# The tone holes stay on the bore. Positive travel lifts a pad,
# except on the thumb and palm levers whose axes run across it.
func _sax_key(i: int, down: bool, dt: float) -> void:
	var open := not down if i < 6 else down
	var full: float = .18 if i < 6 else SAX_THROW[i - 6]
	var value := move_toward(_sax_angles[i], full if open else 0., dt * 12.)
	if value == _sax_angles[i]:
		return
	_sax_angles[i] = value
	var pin := _sax_pins[i]
	var axis := Vector3.UP
	if i == 6 or i == 14 or i == 15:
		axis = Vector3.BACK
	elif i in [7, 8, 9]:
		axis = Vector3.UP.cross(Shop.W.BACK).normalized()
	var turn := Basis(axis, value)
	keys[i].transform = Transform3D(turn, pin - turn * pin)


# The thumb acts from the other side. Each linkage is pinned to both
# moving ends so its ball joints remain seated over the whole stroke.
func _valve(i: int, angle: float) -> void:
	_angle[i] = angle
	var side := Horn.mount(i)
	keys[i].transform = Transform3D(side * Basis(Vector3.UP, angle), Horn.pivot(i))
	cranks[i].transform = Transform3D(side * Basis(Vector3.BACK, angle * 5.7), Horn.hub(i))
	var a := keys[i].transform * Horn.LINK
	var b := cranks[i].transform * Horn.PIN
	var z := Vector3.UP.cross(b - a).normalized()
	rods[i].transform = Transform3D(Basis(a.direction_to(b).cross(z), b - a, z), a)


func reset() -> void:
	cursor = -1
	if strings:
		strings.reset()
	_attack = 0.
	_yaw = 0.
	move(-1., 1., 0.)
