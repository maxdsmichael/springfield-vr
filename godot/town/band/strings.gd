# The nut and bridge are the two ends of the speaking length. The
# invisible player's finger stops a string against the board. Pizzicato
# draws the string sideways, arco brings the hair down at that string.
extends RefCounted

const Parts := preload("res://town/band/parts.gd")
const Shop := preload("res://town/band/workshop.gd")
const Model := Shop.Band.Strings
const TILT := [.32, .10, -.10, -.32]
const VIOLIN := [55, 62, 69, 76]
const VIOLA := [48, 55, 62, 69]
const CELLO := [36, 43, 50, 57]
const BASS := [28, 33, 38, 43]
var tuning: Array
var bow: MeshInstance3D
var wire := MultiMesh.new()
var bridges := PackedVector3Array()
var nuts := PackedVector3Array()
var stopped := -1
var second := -1
var _other := Vector3.ZERO
var _large := false
var _along := .36
var _from := .36
var _travel := .0
var _prepare := .36
var _slope := 0.
var _lift := .11
var _contact := Vector3.ZERO
var _note: Parts.Note
var _joined := false
var _sounding := Vector3.ZERO
var _bow_scale := 1.


func build(parent: Node3D, shop: Shop, seat: int) -> void:
	tuning = BASS if seat == 8 else (CELLO if seat == 6 else (VIOLA if seat == 5 else VIOLIN))
	_large = seat == 8
	var name := "Bass" if _large else ("Cello" if seat == 6 else ("Viola" if seat == 5 else "Violin"))
	shop.part(parent, name, _carve.bind(seat))
	bow = shop.part(parent, "Bow", _frog)
	# Keep a hand-sized bow on the larger bodies.
	_bow_scale = .495 if seat == 6 else (.89 if seat == 5 else (.936 if _large else 1.))
	var unit := Shop.S.new()
	unit.strut(Vector3.ZERO, Vector3.UP, .0032 if _large else .0012, Shop.P, 4)
	wire.transform_format = MultiMesh.TRANSFORM_3D
	wire.mesh = unit.mesh_with(shop.paint)
	wire.instance_count = 16
	var rack := MultiMeshInstance3D.new()
	rack.multimesh = wire
	parent.add_child(rack)
	for i in 4:
		var x := (i - 1.5) / 1.5
		var tail := Vector3(x * .0125, .100, .0285)
		var bridge := Vector3(x * .0145, .358 * .418, .04817 - absf(x) * .003)
		var nut := Vector3(x * .0075, .4935, .0245)
		if _large:
			tail = Vector3(x * .034, .399, .100)
			bridge = Vector3(x * .049, .115 + 1.04 * .418, .17336 - absf(x) * .012)
			nut = Vector3(x * .0185, 1.627, .0705)
		bridges.append(bridge)
		nuts.append(nut)
		_segment(i * 4, tail, bridge)
		_string(i, tuning[i], 0.)
	_contact = bridges[1].lerp(nuts[1], .1)


func _carve(seat: int) -> Shop.S:
	var b := Model.double_bass(false) if _large else Model.violin(false, seat == 6)
	var size := 1.04 if _large else .358
	var offset := Model.SPIKE if _large else 0.
	b.frame = Transform3D.IDENTITY
	var front := Model.PINE if _large else Model.OAK
	var maple := Color("b6582e") if seat == 5 else (Color("ab4a28") if seat == 6 else Color("bf672c"))
	if _large:
		maple = Color("a1512e")
	for i in b._colors.size():
		if b._colors[i] == front:
			b._colors[i] = maple
		elif b._colors[i] == Model.RIB or b._colors[i] == Model.SEAT:
			b._colors[i] = maple.darkened(.26)
	# Purfling follows the carved edge and its rise, including the waist.
	var profile := Model._curve(Model.DOUBLE_BASS if _large else Model.VIOLIN, size)
	for side: float in [-1., 1.]:
		var line := PackedVector3Array()
		for p in profile:
			var v := p.lerp(Vector2(0, clampf(p.y, .20, .80)), .047)
			var point := Vector3(v.x * side * size, v.y * size + offset, size * .003)
			if line.is_empty() or line[-1].distance_to(point) > .0001:
				line.append(point)
		b.pipe(line, .0024 * size, .0024 * size, Shop.I, 5)
	for j in 4:
		var x := (j - 1.5) / 1.5
		var foot := Vector3(x * .034, .389, .10) if _large else Vector3(x * .0125, .092, .029)
		# Wound ends from the nut into the peg box and coloured silk
		# between the tailpiece and bridge.
		var nut := Vector3(x * .0185, 1.627, .0705) if _large else Vector3(x * .0075, .4935, .0245)
		var peg := Vector3(x * .012, .508 + j * .0135, .009 - j * .005)
		if _large:
			var high := j == 1 or j == 2
			peg = Vector3(signf(x) * (.0115 if high else .0195), 1.7596 if high else 1.6864,
					-.020 if high else .0)
		var silk: Color = [Shop.V, Shop.Band.NAVY, Shop.G, Shop.M][j]
		var bridge := Vector3(x * .049, .55, .167) if _large else Vector3(x * .0145, .15, .046)
		var root := Vector3(x * .034, .399, .100) if _large else Vector3(x * .0125, .100, .0285)
		b.rod(nut, peg, .0015 if _large else .00055, Shop.M, 6)
		b.rod(root, root.lerp(bridge, .18), .0025 if _large else .0011, silk, 7)
		var r := .005 if _large else .0021
		b.turn(foot, Vector3.BACK, [Shop.T, Vector2(r * .58, -r), Vector2(r * .58, r),
				Shop.M, Vector2(r, r * 1.1), Vector2(r, r * 1.5), Vector2(0, r * 1.6)], 9)
	return b


static func _frog() -> Shop.S:
	var b := Model.bow()
	for side: float in [-1., 1.]:
		b.turn(Vector3(.0058 * side, .03, -.013), Vector3.RIGHT * side, [
				Shop.M, Vector2(.004, -.001), Vector2(.004, .0008), Shop.P,
				Vector2(.003, .0009), Vector2(0, .0009)], 10)
	b.box(Vector3(0, .052, -.015), Vector3(.0125, .009, .0148), Shop.M)
	for i in 8:
		b.hoop(Vector3(0, .074 + i * .003, -.001), Vector3.UP, .0049, .0012, Shop.M, 10, 4)
	return b


func _segment(i: int, a: Vector3, b: Vector3) -> void:
	var axis := a.direction_to(b)
	var normal := Vector3.RIGHT.cross(axis).normalized()
	wire.set_instance_transform(i, Transform3D(Basis(axis.cross(normal), b - a, normal), a))


func _string(i: int, key: int, pull: float) -> void:
	var bridge := bridges[i]
	var nut := nuts[i]
	var fraction := pow(2., (tuning[i] - key) / 12.)
	var finger := bridge.lerp(nut, minf(.997, fraction))
	if key > tuning[i]:
		var board := remap(finger.y, .755, 1.62, .118, .066) if _large else remap(
				finger.y, .206, .49, .029, .0235)
		finger.z = minf(finger.z, board + (.0032 if _large else .0012))
	if i == stopped:
		_sounding = bridge.lerp(finger, minf(.55, .095 / fraction))
	elif i == second:
		_other = bridge.lerp(finger, minf(.55, .095 / fraction))
	var pluck := bridge.lerp(finger, .32) + Vector3.RIGHT * pull
	_segment(i * 4 + 1, bridge, pluck)
	_segment(i * 4 + 2, pluck, finger)
	_segment(i * 4 + 3, finger, nut)


func _release() -> void:
	if stopped >= 0:
		_string(stopped, tuning[stopped], 0.)
	if second >= 0:
		_string(second, tuning[second], 0.)
	stopped = -1
	second = -1


func reset() -> void:
	_release()
	_note = null
	_joined = false
	_along = .36
	_slope = 0.
	_prepare = .36
	_lift = .11
	_contact = bridges[1].lerp(nuts[1], .1)


func move(n: Parts.Note, time: float, dt: float, lift: float, lower: Parts.Note = null) -> void:
	if n != _note:
		_release()
		_joined = n != null and _note != null and n.program != 45 and _note.program != 45 \
				and n.start - _note.end < .080 and n.bow != _note.bow
		_note = n
		_from = _along
		if n:
			stopped = 3
			while stopped > 0 and n.key < tuning[stopped]:
				stopped -= 1
			# Use adjacent strings. For a close interval both stops may
			# have to shift up the neck to make room for the lower note.
			if lower:
				while stopped > 1 and lower.key < tuning[stopped - 1]:
					stopped -= 1
				if stopped > 0 and lower.key >= tuning[stopped - 1]:
					second = stopped - 1
					_string(second, lower.key, 0.)
			_string(stopped, n.key, 0.)
			if n.program != 45:
				_travel = n.bow * minf(.552, .061 + (n.end - n.start) * .53)
				_prepare = .36 - .5 * _travel
				if _joined:
					# Reverse where the preceding stroke ended, even when
					# the next note has a different duration.
					_prepare = _from
					_travel = clampf(_from + _travel, .076, .662) - _from
	if n and time > n.end and stopped >= 0:
		_release()
	var plucked := n and n.program == 45
	var up := .105
	if n and not plucked and time < n.end + .32:
		up = .018
	if stopped >= 0:
		var age := time - n.start
		var f := 1. - exp(-dt * 53.)
		var angle: float = TILT[stopped]
		var contact := _sounding
		if second >= 0:
			angle = atan2(_sounding.z - _other.z, _sounding.x - _other.x)
			contact = _sounding.lerp(_other, .5)
		_slope = lerpf(_slope, angle, f)
		_contact = _contact.lerp(contact, f)
		if plucked:
			var pull := smoothstep(-.056, 0., age) if age < 0. else cos(148. * age) * exp(-age * 29.)
			var force := clampf(n.velocity / 100., .38, 1.15)
			var bend := pull * force * (.014 if _large else .005)
			_string(stopped, n.key, bend)
			if second >= 0:
				_string(second, lower.key, bend)
		else:
			var length := maxf(.04, n.end - n.start)
			var stroke := clampf(age / length, 0., 1.)
			var take := smoothstep(-.115, -.005, age)
			_along = lerpf(_from, _prepare, take) + stroke * _travel
			up = .0 if length > .18 else .010 * pow(2. * stroke - 1., 2.)
			if not _joined:
				up += (1. - take) * .033
	_lift = move_toward(_lift, up, dt * 1.15)
	var scale := _bow_scale
	# Keep the frog in the player's right hand. The upright instruments
	# face the audience, the ones at the shoulder face upward.
	var upright := _large or tuning == CELLO
	var side := Vector3.DOWN if upright else Vector3.UP
	var normal := Vector3(-sin(_slope), 0, cos(_slope))
	var along := normal.cross(side)
	var at := _contact - along * (_along * scale) + normal * (.0203 * scale + _lift)
	# The frog drops to the player's side between bowed passages.
	var rest := Vector3(-.21, .72, .26) if _large else Vector3(-.117, .19, .096)
	var frame := Basis(side, along, normal)
	var parked := smoothstep(.015, .104, _lift)
	var idle := Basis.IDENTITY
	if not upright:
		rest = Vector3(.135, .048, .105)
		idle = Basis(Vector3.RIGHT, .66) * Basis(Vector3.BACK, -.34) * Basis(Vector3.UP, PI)
	bow.transform = Transform3D(frame.slerp(idle, parked).scaled_local(Vector3.ONE * scale),
			at.lerp(rest, parked) + Vector3.BACK * (1. - lift) * .04)
