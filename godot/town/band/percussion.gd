# The score cues a stroke. Only a downward crossing of the playing surface
# can ring it. Keep the target and the striker in separate frames so a
# displaced stand really does cause a miss, even across a late frame.
extends RefCounted

const Shop := preload("res://town/band/workshop.gd")
const Parts := preload("res://town/band/parts.gd")
const Players := preload("res://town/band/players.gd")
const BLACK := [false, true, false, true, false, false, true, false, true, false, true, false]
const LOW := 53
const HIGH := 89
const SPACING := .058
const DROP := .12
const REBOUND := .145

class Stroke:
	var stick: Node3D
	var line: Array[Parts.Note] = []
	var next := 0
	var rest: Vector3
	var tip: Vector3
	var side: float
	var radius: float

var head := Node3D.new()
var stage := Node3D.new()
var sticks: Array[Stroke] = []
var bars := PackedVector3Array()
var ride: MeshInstance3D
var seat: int
var hits := 0
var misses := 0
var _last := -1.
var _peak: int
var _marimba: bool
var low := LOW


func build(parent: Node3D, shop: Shop, score: Parts, index: int, at: Transform3D) -> Vector3:
	seat = index
	_peak = score.peak
	_marimba = score.marimba
	low = 60 if score.orchestra else LOW
	parent.add_child(stage)
	stage.transform = at
	stage.add_child(head)
	var middle := Vector3.ZERO
	match seat:
		Parts.SNARE:
			shop.part(head, "Field drum", _snare)
			middle.y = .723
		Parts.RIDE:
			shop.part(head, "Tripod", _stand)
			ride = shop.part(head, "Ride", _cymbal)
			ride.position.y = 1.03
			middle = Vector3(.0, 1.040, -.134)
		Parts.BARS:
			shop.part(head, "Marimba" if _marimba else "Xylophone", _keyboard)
			middle.y = .93
	for i in (1 if seat == Parts.RIDE else 2):
		var s := Stroke.new()
		s.side = -1. if i == 0 else 1.
		s.radius = (.024 if _marimba else .019) if seat == Parts.BARS else .006
		s.rest = middle + Vector3((.16 if seat == Parts.BARS else .057) * s.side, 0, 0)
		if seat == Parts.BARS:
			s.stick = shop.part(stage, "Mallet", _mallet.bind(s.radius))
		else:
			s.stick = shop.part(stage, "Stick", _stick)
		sticks.append(s)
	var line := score.lines[seat]
	for i in line.size():
		var n: Parts.Note = line[i]
		var hand := i % sticks.size()
		if seat == Parts.BARS:
			# Put the higher bar of each pair on the player's right (-X).
			if (i ^ 1) < line.size() and line[i ^ 1].key != n.key:
				hand = int(n.key < line[i ^ 1].key)
			n.contact = bars[n.key - low]
		else:
			n.contact = sticks[hand].rest
			if seat == Parts.SNARE:
				n.contact.x *= 1. - .52 * n.velocity / _peak
				n.contact.z = .021 * sin(i * 3.81)
		n.lane = hand
		sticks[hand].line.append(n)
	reset()
	return at * middle


func _keyboard() -> Shop.S:
	var b := Shop.S.new()
	var wood := Color("924337") if _marimba else Color("be692f")
	for side: float in [-1., 1.]:
		var foot := Vector3(side * .601, .075, 0)
		b.rod(foot, foot + Vector3.UP * .767, .026, Shop.T, 8)
		b.rod(foot + Vector3.FORWARD * .255, foot + Vector3.BACK * .255, .023, Shop.M)
		b.box(Vector3(foot.x, .856, 0), Vector3(.084, .084, .537), Shop.Band.DARK)
		for end: float in [-.223, .223]:
			b.turn(Vector3(foot.x - .018, .048, end), Vector3.RIGHT, [Shop.I, Vector2(0, 0),
					Vector2(.048, 0), Vector2(.048, .036), Shop.M, Vector2(.018, .037), Vector2(0, .037)], 10)
		b.box(Vector3(0, .837, .197 * side), Vector3(1.206, .040, .033), Shop.T)
	b.rod(Vector3(-.60, .25, 0), Vector3(.60, .25, 0), .014, Shop.M)
	b.box(Vector3(0, .835, 0), Vector3(1.206, .026, .408), Shop.I)
	# Two staggered manuals. The accidentals stand proud of the naturals.
	var white := 0
	for key in range(low, low + HIGH - LOW + 1):
		var sharp: bool = BLACK[key % 12]
		var x := (10.5 - white + (.5 if sharp else .0)) * SPACING
		var p := Vector3(x, .964 if sharp else .914, .103 if sharp else -.103)
		bars.append(p)
		if not sharp:
			white += 1
		var length := (.335 if _marimba else .292) - .0036 * (key - low)
		var centre := p - Vector3.UP * .015
		# Narrow bevels catch the light independently of the playing face.
		var colour := Shop.Band.DARK if sharp else wood
		b.frame = Transform3D(Basis(Vector3.RIGHT, -PI * .5), centre)
		b.raise(Shop.S.plate(Vector2(.053, length), .004), Vector2(-length, length) * .47,
				[colour.darkened(.21), Vector2(1, -.015), Vector2(0, -.015),
				colour, Vector2(0, .012), colour.lightened(.10), Vector2(.066, .015),
				colour, Vector2(1, .015)])
		b.frame = Transform3D.IDENTITY
		for end: float in [-1., 1.]:
			var support := Vector3(x, .836, p.z + end * .284 * length)
			b.rod(support, centre + Vector3.BACK * end * .284 * length, .005, Shop.I)
			b.rod(support + Vector3(-.029, centre.y - .836, 0),
					support + Vector3(.029, centre.y - .836, 0), .0019, Shop.D.MAPLE)
		var depth := (.52 if _marimba else .34) * pow(2., (low - key) / 16.)
		b.turn(Vector3(x, .851, p.z), Vector3.UP, [Shop.R, Vector2(.020, -.016),
				Shop.L, Vector2(.023, -.008), Vector2(.023, .001), Shop.I, Vector2(.018, .001),
				Vector2(0, 0)], 18)
		b.turn(Vector3(x, .835, p.z), Vector3.DOWN, [Shop.G, Vector2(.021, 0),
				Vector2(.021, depth - .016), Shop.L, Vector2(.022, depth - .014),
				Shop.R, Vector2(.022, depth - .004), Shop.G, Vector2(.021, depth),
				Vector2(0, depth + .003)], 12)
	return b


static func _snare() -> Shop.S:
	var b := Shop.D.snare(false)
	# Tension rods and badge. The strainer moves independently.
	for i in 8:
		var v := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + .5) / 8)
		var at := v * .184 + Vector3.UP * .725
		b.turn(at, Vector3.UP, [Shop.T, Vector2(.008, 0), Shop.M, Vector2(.008, .004),
				Vector2(.005, .005), Vector2(.005, .010), Vector2(0, .010)], 6)
	b.turn(Vector3(0, .656, .176), Vector3.BACK, [Shop.G, Vector2(.018, 0),
			Vector2(.018, .006), Shop.I, Vector2(.015, .007), Vector2(0, .007)], 12)
	b.lettering("S", Vector3(0, .656, .184), .015, .019, Shop.L)
	for i in 3:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 3.)
		b.ball(out * .191 + Vector3.UP * .596, Vector3(.011, .013, .011), Shop.I, 9, 5)
	return b


static func _cymbal() -> Shop.S:
	var b := Shop.D.cymbal(false)
	for i in 9:
		var r := .065 + i * .015
		var y := .0165 - (r - .054) * (.08 if r <= .12 else .102)
		if r > .12:
			y = .0105 - (r - .128) * .139
		b.hoop(Vector3.UP * y, Vector3.UP, r, .00056, Color("be7225"), 52, 4)
	b.turn(Vector3.UP * .043, Vector3.UP, [Shop.I, Vector2(.012, -.012), Vector2(.019, 0), Vector2(.017, .012),
			Shop.M, Vector2(.011, .013), Vector2(.011, .018), Vector2(0, .019)], 12)
	b.rod(Vector3(-.019, .070, 0), Vector3(.019, .070, 0), .003, Shop.T)
	b.rod(Vector3.UP * .057, Vector3.UP * .072, .006, Shop.M)
	return b


static func _stand() -> Shop.S:
	var b := Shop.S.new()
	b.rod(Vector3.UP * .15, Vector3.UP * 1.079, .009, Shop.M)
	for i in 3:
		var foot := Vector3.BACK.rotated(Vector3.UP, TAU * i / 3.) * .207
		b.rod(foot, Vector3.UP * .324, .009, Shop.T)
		b.rod(foot.lerp(Vector3.UP * .324, .15), Vector3.UP * .154, .006, Shop.T)
		b.ball(foot + Vector3.UP * .01, Vector3.ONE * .014, Shop.I, 6, 4)
	b.rod(Vector3.UP * 1.018, Vector3.UP * 1.065, .016, Shop.I)
	return b


static func _stick() -> Shop.S:
	var b := Shop.S.new()
	Shop.D._stick(b, Vector3.FORWARD * .385, Vector3.ZERO)
	return b


static func _mallet(radius: float) -> Shop.S:
	var b := Shop.S.new()
	b.rod(Vector3.FORWARD * .367, Vector3.ZERO, .0068, Shop.D.MAPLE, 8)
	# Brass glockenspiel heads, hard xylophone heads and soft
	# wound marimba and timpani beaters have different profiles.
	var material := Shop.L if radius < .014 else Shop.I
	if radius > .020:
		material = Color("6c6965") if radius > .025 else Shop.Band.PLUM
	b.ball(Vector3.ZERO, Vector3.ONE * radius, material, 16, 10)
	b.rod(Vector3.FORWARD * (radius + .011), Vector3.FORWARD * radius, .0076, Shop.M, 10)
	for i in range(-3, 4) if radius > .020 else []:
		var z: float = i * .19 * radius
		b.hoop(Vector3.BACK * z, Vector3.BACK, sqrt(radius * radius - z * z) - .00058,
				.00061, Shop.V if not i else Shop.Band.DARK, 18, 4)
	b.rod(Vector3.FORWARD * .364, Vector3.FORWARD * .278, .0074, Shop.Band.NAVY, 9)
	b.rod(Vector3.FORWARD * .279, Vector3.FORWARD * .272, .0078, Shop.M, 10)
	return b


func reset(clear_count := true) -> void:
	_last = -1.
	if clear_count:
		hits = 0
		misses = 0
	for s in sticks:
		s.next = 0
		_pose(s, s.rest, .077)
	if ride:
		ride.rotation.x = 0.


func _pose(s: Stroke, target: Vector3, height: float) -> void:
	var angle := .21 + height * 2.7
	# The glockenspiel and bongos share a player. Keep their two
	# pairs almost parallel so the handles clear one another.
	var spread := .20 if seat == Parts.BARS else (.13 if seat == 31 else .49)
	var yaw := -spread * s.side
	if seat == 31 and s.radius < .014:
		yaw = -.23 * s.side
	s.tip = target + Vector3.UP * height
	s.stick.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, angle),
			s.tip + Vector3.UP * s.radius)


func _touch(from: Vector3, to: Vector3, note: Parts.Note) -> bool:
	var inverse := head.transform.affine_inverse()
	var a := inverse * from
	var b := inverse * to
	var surface := bars[note.key - low] if seat == Parts.BARS else note.contact
	if a.y <= b.y or a.y <= surface.y or b.y > surface.y + .00001:
		return false
	var p := a.lerp(b, (a.y - surface.y) / (a.y - b.y))
	if seat == Parts.BARS:
		return absf(p.x - surface.x) < .0265 and absf(p.z - surface.z) < .076
	var r := Vector2(p.x, p.z).length()
	return r < .170 if seat == Parts.SNARE else (r > .06 and r < .198)


func move(time: float, players: Players, attention := 0.) -> void:
	for s in sticks:
		var landed := false
		while s.next < s.line.size() and time >= s.line[s.next].start:
			var n := s.line[s.next]
			# Visit the bottom of the arc even when a frame spans it.
			# A long frame can include the rebound and the next descent,
			# especially when moving up to a row of raised accidentals.
			if s.tip.y <= n.contact.y:
				_pose(s, n.contact, .077)
			var previous := s.tip
			_pose(s, n.contact, 0.)
			if _touch(previous, s.tip, n):
				players.play(n)
				hits += 1
				_last = n.start
			else:
				misses += 1
			landed = true
			s.next += 1
		if landed:
			continue
		var prev: Parts.Note = s.line[s.next - 1] if s.next else null
		var next: Parts.Note = s.line[s.next] if s.next < s.line.size() else null
		var rebound := time - prev.start if prev else 2.
		var until := next.start - time if next else 2.
		if rebound > .45 and until > .45:
			var rest := .077 + maxf(-.064, attention * .72)
			if not is_equal_approx(s.tip.y, s.rest.y + rest):
				_pose(s, s.rest, rest)
			continue
		if seat == Parts.RIDE and prev and prev.bowl >= 0 and next:
			# A wide timpani arc needs one continuous trip. Returning to
			# the ready position mid-figure would make the wrists jump.
			var gap := next.start - prev.start
			var u := smoothstep(0., minf(.31, gap), rebound)
			var v := smoothstep(minf(.31, gap), .055, until)
			var point := prev.contact.lerp(next.contact, smoothstep(.04, gap - .055, rebound))
			if gap >= .90 or (gap >= .62 and prev.bowl != next.bowl):
				point = prev.contact.lerp(s.rest, u).lerp(next.contact, v)
			var height := .077 * (1. - pow(1. - minf(1., rebound / REBOUND), 3.))
			height += .032 * sin(PI * minf(1., rebound / REBOUND))
			height += .095 * next.velocity / _peak * smoothstep(.231, DROP, until)
			height += maxf(-.064, attention * .72) * smoothstep(0., .20, minf(rebound, until))
			if until < DROP:
				height *= maxf(.001, 1. - pow(1. - until / DROP, 2.))
			_pose(s, point, height)
			continue
		var p := prev.contact if prev else s.rest
		var height := .077
		if rebound < .45:
			var u := minf(1., rebound / REBOUND)
			height = .077 * (1. - pow(1. - u, 3.)) + .042 * sin(u * PI)
		else:
			p = s.rest
		if next and until < .24:
			var travel := minf(.24, until + rebound)
			p = p.lerp(next.contact, smoothstep(0., 1., 1. - until / travel))
			var down := minf(DROP, travel * .55)
			var draw := smoothstep(down + .10, down, until)
			height += draw * .095 * next.velocity / _peak
			if until < down:
				height *= maxf(.001, 1. - pow(1. - until / down, 2.))
		elif rebound > REBOUND:
			p = p.lerp(s.rest, smoothstep(REBOUND, .44, rebound))
		# The extra backswing dies away before contact, including
		# when a mallet is crossing to the raised row.
		height += maxf(-.064, attention * .72) * smoothstep(0., .20, minf(rebound, until))
		_pose(s, p, height)
	if seat == Parts.BARS:
		_uncross(time)
	if ride and _last >= 0. and time - _last < 1.4:
		var age := time - _last
		ride.rotation.x = .087 * sin(age * 43.) * exp(-age * 5.)


# When a fast descending figure passes the other mallet, clear a path
# with the free wrist. Never displace the one making contact.
func _uncross(time: float, first := 0, spacing := .075) -> void:
	var gap := sticks[first + 1].tip.x - sticks[first].tip.x
	if gap >= spacing:
		return
	var a := _freedom(sticks[first], time)
	var b := _freedom(sticks[first + 1], time)
	if a + b > 0.:
		var space := (spacing - gap) / (a + b)
		sticks[first].stick.position.x -= a * space
		sticks[first + 1].stick.position.x += b * space
		sticks[first].tip.x -= a * space
		sticks[first + 1].tip.x += b * space


func _freedom(s: Stroke, time: float) -> float:
	var since := time - s.line[s.next - 1].start if s.next else 1.
	var until := s.line[s.next].start - time if s.next < s.line.size() else 1.
	return smoothstep(.019, .102, minf(since, until))
