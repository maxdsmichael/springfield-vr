# Keys and strings have independent releases, including piano chords
# under the sustained choir registration at the start of the book.
extends RefCounted
const Shop := preload("res://town/band/workshop.gd")
const Parts := preload("res://town/band/parts.gd")
const Black := preload("res://town/band/percussion.gd").BLACK
const S := Shop.S
const CASE := Color("462833")
const EDGE := Color("844033")
const CREAM := Color("fff4d2")
const OPEN := [28, 33, 38, 43]
const BRIDGE := -.206
const LENGTH := .864
var keys: Array[MultiMesh] = []
var shapes := PackedInt32Array()
var indices := PackedInt32Array()
var centres := PackedVector3Array()
var dampers := PackedFloat32Array()
var depressed := PackedInt32Array()
var console := Node3D.new()
var voice: MeshInstance3D
var wires: Array[MeshInstance3D] = []
var bass := Node3D.new()
var piano: Array
var strings: Array
var current := 0
var pluck := 0
var release_keys: Array[int] = []
var returns := PackedFloat32Array()
var last: Array[Parts.Note] = []


func build(parent: Node3D, shop: Shop, score: Parts, upright: Transform3D, guitar: Transform3D) -> void:
	piano = score.lines[21]
	strings = score.lines[32]
	console.transform = upright
	parent.add_child(console)
	shop.part(console, "Studio piano", _case)
	voice = shop.part(console, "Choir stop", _registration)
	for kind in 2:
		var bank := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _key(kind == 1).mesh_with(shop.paint)
		mm.instance_count = 52 if kind == 0 else 36
		bank.multimesh = mm
		bank.set_meta(&"no_ink", true)
		console.add_child(bank)
		keys.append(mm)
	var count: Array[int] = [0, 0]
	for pitch in range(21, 109):
		var dark := int(Black[pitch % 12])
		var x := (25.5 - count[0] + dark * .5) * .0235
		centres.append(Vector3(x, .748 + dark * .014, .012))
		shapes.append(dark)
		indices.append(count[dark])
		count[dark] += 1
		dampers.append(-1.)
		returns.append(-1.)
		_set_key(pitch - 21, 0.)
	parent.add_child(bass)
	bass.transform = guitar
	var wood := shop.part(bass, "Electric bass", _electric)
	for j in 4:
		for section in 3:
			wires.append(shop.part(wood, "Bass wire " + str(j), _wire.bind(j)))
		last.append(null)
	reset()


static func _key(dark: bool) -> S:
	var b := S.new()
	var tint := Shop.I if dark else CREAM
	var depth := .091 if dark else .151
	b.box(Vector3(0, -.006, -depth * .5), Vector3(.012 if dark else .0227, .012, depth), tint)
	b.box(Vector3(0, -.012, .003 - depth), Vector3(.011 if dark else .022, .014, .006), tint.darkened(.13))
	return b


static func _case() -> S:
	var b := S.new()
	b.box(Vector3(0, .526, .135), Vector3(1.332, 1.01, .202), CASE)
	# Soundboard and back posts are the side the conductor sees.
	b.box(Vector3(0, .53, .238), Vector3(1.241, .874, .012), Color("a26139"))
	for j in 6:
		var x := (j - 2.5) * .237
		b.box(Vector3(x, .537, .264), Vector3(.056, .899, .049), EDGE)
		for h: float in [.138, .929]:
			b.rod(Vector3(x, h, .288), Vector3(x, h, .294), .006, Shop.G, 7)
	for h: float in [.088, .977]:
		b.box(Vector3(0, h, .259), Vector3(1.269, .045, .051), CASE)
	b.box(Vector3(0, .375, .03), Vector3(1.24, .54, .025), EDGE)
	b.box(Vector3(0, .717, -.061), Vector3(1.334, .032, .245), CASE)
	b.box(Vector3(0, .76, .020), Vector3(1.235, .010, .012), Shop.V)
	b.box(Vector3(0, .903, .022), Vector3(1.25, .225, .031), EDGE)
	b.box(Vector3(0, 1.024, .12), Vector3(1.36, .037, .267), CASE)
	b.box(Vector3(0, .866, .006), Vector3(.204, .042, .0045), CASE)
	b.frame = Transform3D(Basis(Vector3.UP, PI), Vector3(0, .866, .0036))
	b.lettering("SCHOOL", Vector3.ZERO, .174, .024, Shop.G)
	b.frame = Transform3D.IDENTITY
	for side: float in [-1., 1.]:
		b.box(Vector3(.641 * side, .75, -.041), Vector3(.054, .088, .294), EDGE)
		b.box(Vector3(.635 * side, .071, .015), Vector3(.062, .083, .401), CASE)
		b.turn(Vector3(side * .639, .054, -.126), Vector3.UP, [Shop.G, Vector2(.027, 0),
				Vector2(.037, .063), EDGE, Vector2(.034, .081), Vector2(.021, .20),
				Vector2(.03, .55), Shop.G, Vector2(.037, .56), CASE, Vector2(.043, .66)], 14)
	b.box(Vector3(0, .074, .031), Vector3(.224, .063, .038), CASE)
	b.rod(Vector3(-.090, .087, .018), Vector3(.090, .087, .018), .006, Shop.T, 10)
	for i in 3:
		b.rod(Vector3((i - 1) * .056, .087, .02), Vector3((i - 1) * .056, .06, -.088), .007, Shop.G)
		b.ball(Vector3((i - 1) * .056, .06, -.088), Vector3(.018, .009, .037), Shop.L, 10, 6)
	return b


static func _registration() -> S:
	var b := S.new()
	b.box(Vector3(-.55, .837, -.004), Vector3(.085, .018, .017), Shop.G)
	b.box(Vector3(-.55, .837, -.014), Vector3(.049, .008, .003), Color("95ffd9"))
	return b


static func _electric() -> S:
	var b := S.new()
	# Contoured waist, unequal horns and an inset parchment pickguard.
	var edge := PackedVector2Array([Vector2(-.285, .005), Vector2(-.27, .096),
			Vector2(-.217, .15), Vector2(-.126, .158), Vector2(-.03, .123),
			Vector2(.034, .111), Vector2(.159, .143), Vector2(.216, .127),
			Vector2(.219, .099), Vector2(.147, .091), Vector2(.077, .04),
			Vector2(.09, -.04), Vector2(.13, -.082), Vector2(.164, -.091),
			Vector2(.157, -.118), Vector2(.096, -.13), Vector2(.036, -.111),
			Vector2(-.04, -.118), Vector2(-.132, -.16), Vector2(-.234, -.139), Vector2(-.277, -.081)])
	edge.reverse()
	b.raise(edge, Vector2(-.04, .04), [Shop.I, Vector2(1, -.028), Vector2(.04, -.028),
			Color("812537"), Vector2(0, -.019), Vector2(0, .018), Shop.V, Vector2(.045, .028),
			Color("cc4534"), Vector2(1, .028)])
	b.ball(Vector3(-.033, .007, .027), Vector3(.134, .096, .005), CREAM, 18, 6)
	b.box(Vector3(.349, 0, .018), Vector3(.66, .065, .032), Shop.D.MAPLE)
	b.box(Vector3(.337, 0, .039), Vector3(.65, .064, .011), CASE)
	b.box(Vector3(.728, .009, .019), Vector3(.147, .078, .027), Shop.D.MAPLE)
	b.box(Vector3(BRIDGE, 0, .0375), Vector3(.044, .088, .024), Shop.M)
	b.box(Vector3(BRIDGE + LENGTH, 0, .047), Vector3(.007, .063, .008), CREAM)
	for x: float in [-.12, -.032]:
		b.box(Vector3(x, 0, .034), Vector3(.031, .090, .028), Shop.I)
		for sign_y: float in [-1., 1.]:
			b.rod(Vector3(x, sign_y * .038, .024), Vector3(x, sign_y * .038, .049), .0027, Shop.M, 8)
		for j in 4:
			b.ball(Vector3(x, (1.5 - j) * .014, .048), Vector3.ONE * .0034, Shop.M, 8, 4)
	for fret in range(1, 22):
		var x := BRIDGE + LENGTH * pow(2., -fret / 12.)
		b.rod(Vector3(x, -.032, .045), Vector3(x, .032, .045), .0014, Shop.M)
		if fret in [3, 5, 7, 9, 12, 15, 17, 19, 21]:
			var mid := BRIDGE + LENGTH * pow(2., (.5 - fret) / 12.)
			var spots := 2 if fret == 12 else 1
			for dot in spots:
				var y := 0. if spots == 1 else (.013 if dot == 0 else -.013)
				b.ball(Vector3(mid, y, .045), Vector3(.004, .004, .001), CREAM, 8, 4)
	for j in 4:
		var slot := Vector3(BRIDGE, (1.5 - j) * .014, .050)
		b.rod(slot - Vector3.UP * .005, slot + Vector3.UP * .005, .003, Shop.T, 9)
		b.rod(slot, slot + Vector3.LEFT * .021, .0014, Shop.M, 7)
		var at := Vector3(.677 + j * .033, .023, .041)
		b.rod(at + Vector3.FORWARD * .021, at + Vector3.BACK * .012, .007, Shop.T)
		b.rod(at - Vector3.BACK * .022, at + Vector3.UP * .043 - Vector3.BACK * .022, .004, Shop.T)
		b.ball(at + Vector3.UP * .045 - Vector3.BACK * .022, Vector3(.013, .009, .005), Shop.M, 8, 4)
		b.rod(Vector3(.659, (1.5 - j) * .014, .052), at, .001, Shop.M)
	for j in 3:
		b.rod(Vector3(-.185 + j * .049, -.099, .024), Vector3(-.185 + j * .049, -.099, .052), .012, Shop.G)
	return b


static func _wire(j: int) -> S:
	var b := S.new()
	var r := .0016 - .00022 * j
	b.rod(Vector3.ZERO, Vector3.RIGHT * LENGTH, r, Shop.M, 6)
	return b


func _span(i: int, a: Vector3, b: Vector3) -> void:
	var delta := b - a
	wires[i].visible = delta.length_squared() > .0000001
	if not wires[i].visible:
		return
	var along := delta.normalized()
	var y := Vector3.BACK.cross(along).normalized()
	wires[i].transform = Transform3D(Basis(delta / LENGTH, y, along.cross(y)), a)


func _set_key(i: int, depth: float) -> void:
	keys[shapes[i]].set_instance_transform(indices[i], Transform3D(Basis(Vector3.RIGHT, -depth), centres[i]))


func reset() -> void:
	current = 0
	pluck = 0
	last.fill(null)
	for i in shapes.size():
		_set_key(i, 0.)
	depressed.clear()
	release_keys.clear()
	returns.fill(-1.)
	dampers.fill(-1.)
	voice.hide()
	move(-1., 0., 0.)


func move(time: float, lift: float, attention: float) -> void:
	while current < piano.size() and piano[current].start <= time:
		var n: Parts.Note = piano[current]
		var i := n.key - 21
		if dampers[i] < 0.:
			depressed.append(i)
		dampers[i] = maxf(dampers[i], n.gate if n.gate >= n.start else n.end)
		_set_key(i, .115 if shapes[i] else .073)
		voice.visible = n.style == 7
		current += 1
	for j in range(depressed.size() - 1, -1, -1):
		var i := depressed[j]
		if time >= dampers[i]:
			release_keys.append(i)
			returns[i] = dampers[i]
			dampers[i] = -1.
			depressed.remove_at(j)
	for j in range(release_keys.size() - 1, -1, -1):
		var i := release_keys[j]
		var rise := smoothstep(returns[i], returns[i] + .053, time)
		if dampers[i] < 0.:
			_set_key(i, (1. - rise) * (.115 if shapes[i] else .073))
		if rise >= 1. or dampers[i] >= 0.:
			release_keys.remove_at(j)
	# A key travels before the hammer reaches the string. All members
	# of a chord follow the same clock, including repeated black keys.
	var k := current
	while k < piano.size() and piano[k].start < time + .032:
		var i: int = piano[k].key - 21
		if dampers[i] < 0.:
			var pressed := smoothstep(piano[k].start - .032, piano[k].start, time)
			_set_key(i, pressed * (.115 if shapes[i] else .073))
		k += 1
	while pluck < strings.size() and strings[pluck].start <= time:
		var n: Parts.Note = strings[pluck]
		last[clampi((n.key - 28) / 5, 0, 3)] = n
		pluck += 1
	var accent := 0.
	for j in 4:
		var n := last[j]
		var age := time - n.start if n else 1.
		var amp := exp(-age * 9.) if n and time < n.end else 0.
		accent = maxf(accent, amp)
		var bridge := Vector3(BRIDGE, (1.5 - j) * .014, .052)
		var nut := bridge + Vector3.RIGHT * LENGTH
		var ratio := pow(2., (OPEN[j] - n.key) / 12.) if n and time < n.end else 1.
		var finger := bridge.lerp(nut, ratio)
		if ratio < 1.:
			finger.z = .047
		var pick := bridge.lerp(finger, .26)
		pick.y += .004 * sin(117. * age) * amp
		_span(j * 3, bridge, pick)
		_span(j * 3 + 1, pick, finger)
		_span(j * 3 + 2, finger, nut)
	var wood := bass.get_child(0) as Node3D
	wood.position = Vector3(-.155, .83 + .19 * lift + .022 * accent, .043)
	wood.rotation = Vector3(-.14, .17, .38 + .235 * lift + attention + .026 * accent)
