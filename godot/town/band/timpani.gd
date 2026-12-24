# Each drum has one tension, even between notes. The gauge, the sound of
# the orchestra and a visitor's stroke all follow the same balance pedal.
extends RefCounted

signal changed(bowl: int, ratio: float)
const Shop := preload("res://town/band/workshop.gd")
const Parts := preload("res://town/band/parts.gd")
const S := Shop.S
# Player faces +Z. Low on the left. The diameters are 29, 26 and 23 inches.
const CENTRES := [Vector3(.641, .835, -.246), Vector3(-.018, .835, .211), Vector3(-.613, .835, -.203)]
const RADII := [.3683, .3302, .2921]
const PLAYER := Vector3(0., 0., -.616)
const LOW := Vector3i(41, 45, 48)
const REST := Vector3i(42, 47, 51)
const NAMES := [&"kettle0", &"kettle1", &"kettle2"]
const STEP := .066  # Eight semitones of travel, toe down to raise pitch.
const TICK := .016
const SETTLE := .055
var pedals: Array[MeshInstance3D] = []
var indices: Array[MeshInstance3D] = []
var links: Array[MeshInstance3D] = []
const CRANK := Vector3(0, -.003, .127)
var ratio := Vector3.ONE
var initial := REST
var changes: Array[Vector4] = []  # start, end, previous pitch, next pitch
var bowls := PackedInt32Array()
var cursor := 0
var points := PackedVector3Array()
var outputs := Vector3i.ZERO


func build(parent: Node3D, shop: Shop, line: Array, at: Transform3D) -> void:
	shop.part(parent, "Concert timpani", _set_mesh)
	for i in 3:
		points.append(at * CENTRES[i])
		var pivot := Node3D.new()
		parent.add_child(pivot)
		pivot.transform = _pivot(i)
		pedals.append(shop.part(pivot, "Balance pedal", _shoe))
		links.append(shop.part(pivot, "Pedal linkage", _link))
		var dial := Node3D.new()
		parent.add_child(dial)
		dial.transform = _dial(i)
		indices.append(shop.part(dial, "Tuning needle", _needle))
	var last := Vector3i.ZERO
	var quiet := Vector3.ZERO
	var previous: Parts.Note
	for n: Parts.Note in line:
		if n.kind != 7:
			continue
		var i := 0 if n.key < 46 else (1 if n.key < 50 else 2)
		n.bowl = i
		# Take the first notes as the player's preset. Wait for the
		# previous sound on this head to die before changing tension.
		if not last[i]:
			initial[i] = n.key
		elif last[i] != n.key:
			var stop := n.start - SETTLE
			var span := .28 + .051 * absi(n.key - last[i])
			var start := maxf(minf(quiet[i], stop), stop - span)
			bowls.append(i)
			changes.append(Vector4(start, stop, last[i], n.key))
		last[i] = n.key
		quiet[i] = n.gate + n.release
		# Preserve each recorded attack and its dynamics. Normalise the
		# sample to the centre of this drum's range only once, at boot.
		n.rate = centre_hz(i) / recorded_hz(n.take, n.key)
		n.lane = 1 if i == 0 else 0
		if previous:
			if i == previous.bowl and n.start - previous.start < .55:
				n.lane = previous.lane ^ 1
			elif i == 1 and previous.bowl == 2:
				n.lane = 1
		n.contact = spot(i, n.lane)
		previous = n
	reset()


static func spot(i: int, lane: int) -> Vector3:
	var axis := _pivot(i).basis
	# Play on the near side, just under a third of the radius in.
	return CENTRES[i] + axis * Vector3((lane - .5) * .093, 0, -.705 * RADII[i])


static func centre_hz(i: int) -> float:
	return 440. * pow(2., (LOW[i] + 4 - 69) / 12.)


func reset() -> void:
	cursor = 0
	for i in 3:
		tune(i, initial[i])


func advance(time: float) -> void:
	while cursor < changes.size():
		var mark := changes[cursor]
		if time < mark.x:
			return
		if time < mark.y:
			tune(bowls[cursor], lerpf(mark.z, mark.w, smoothstep(mark.x, mark.y, time)))
			return
		tune(bowls[cursor], mark.w)
		cursor += 1


func pitch(i: int) -> float:
	return LOW[i] + 4. + pedals[i].rotation.x / STEP


func tune(i: int, key: float) -> void:
	var travel := clampf(key - LOW[i] - 4., -4., 4.)
	pedals[i].rotation.x = STEP * travel
	var pin := pedals[i].basis * CRANK
	var rod := Vector3(0, .203, RADII[i] + .046) - pin
	var axis := Basis.looking_at(-rod).scaled_local(Vector3(1, 1, rod.length()))
	links[i].transform = Transform3D(axis, pin)
	var offset := pitch(i) - LOW[i] - 4.
	indices[i].position.x = TICK * offset
	ratio[i] = pow(2., offset / 12.)
	changed.emit(i, ratio[i])


# A kettledrum's strongest partial need not be its pitch. Search only
# near the written frequency, after the noisy mallet transient. Analyse
# a short Hann window at 4 kHz with a Goertzel bin every hertz.
static func recorded_hz(clip: AudioStreamWAV, key: int) -> float:
	var nominal := 440. * pow(2., (key - 69) / 12.)
	if not clip or clip.mix_rate != 32000 or clip.stereo or clip.format != AudioStreamWAV.FORMAT_16_BITS:
		return nominal
	var bytes := clip.data
	var samples := PackedFloat32Array()
	var count := mini(1448, (bytes.size() - 4992) >> 4)
	if count < 720:
		return nominal
	samples.resize(count)
	for i in count:
		samples[i] = bytes.decode_s16(4992 + 16 * i) * (.5 - .5 * cos(TAU * i / (count - 1)))
	var power := PackedFloat64Array()
	var first := floori(nominal * .97)
	var peak := 0
	for hz in range(first, ceili(nominal * 1.03) + 1):
		var k := 2. * cos(TAU * hz / 4000.)
		var a := 0.
		var b := 0.
		for sample in samples:
			var value := sample + k * a - b
			b = a
			a = value
		power.append(a * a + b * b - k * a * b)
		if power[-1] > power[peak]:
			peak = power.size() - 1
	if peak == 0 or peak == power.size() - 1:
		return nominal
	var slope := power[peak + 1] - power[peak - 1]
	var bend := 2. * power[peak] - power[peak - 1] - power[peak + 1]
	return first + peak + .5 * slope / bend if bend > 0. else nominal


static func _pivot(i: int) -> Transform3D:
	var p: Vector3 = CENTRES[i]
	p.y = 0.
	var dir := p.direction_to(PLAYER)
	return Transform3D(Basis.looking_at(dir), p + dir * (RADII[i] + .046) + Vector3.UP * .079)


static func _dial(i: int) -> Transform3D:
	var axis := _pivot(i).basis.rotated(Vector3.UP, .51 if i == 1 else .61)
	var where: Vector3 = CENTRES[i] - axis.z * (RADII[i] + .047) - Vector3.UP * .026
	return Transform3D(axis * Basis(Vector3.UP, PI) * Basis(Vector3.LEFT, .93), where)


static func _needle() -> S:
	var b := S.new()
	b.box(Vector3(0, -.012, .007), Vector3(.005, .022, .004), Color("ff4121"))
	b.ball(Vector3(0, -.020, .008), Vector3(.006, .005, .003), Shop.L, 10, 5)
	return b


static func _link() -> S:
	var b := S.new()
	b.rod(Vector3.ZERO, Vector3.BACK, .009, Shop.M, 9)
	return b


static func _shoe() -> S:
	var b := S.new()
	b.rod(Vector3(-.065, 0, 0), Vector3(.065, 0, 0), .012, Shop.M, 12)
	b.box(Vector3(0, .012, 0), Vector3(.087, .014, .219), Shop.T)
	b.box(Vector3(0, .021, 0), Vector3(.081, .006, .212), Shop.I)
	for j in 11:
		b.box(Vector3(0, .025, .0185 * (j - 5)), Vector3(.069, .003, .005), Shop.M)
	b.box(Vector3(0, .024, -.107), Vector3(.086, .014, .008), Shop.M)
	for side: float in [-1., 1.]:
		b.rod(Vector3(.022 * side, .004, .081), Vector3(.022 * side, -.003, .127), .009, Shop.T, 8)
	b.rod(Vector3(-.034, -.003, .127), Vector3(.034, -.003, .127), .009, Shop.G, 9)
	return b


static func _gauge(b: S, i: int) -> void:
	b.frame = _dial(i)
	b.box(Vector3.ZERO, Vector3(.157, .056, .009), Shop.M)
	b.box(Vector3(0, 0, .004), Vector3(.15, .05, .003), Shop.I)
	b.box(Vector3(0, -.02, .006), Vector3(.139, .002, .001), Shop.G)
	const LETTERS := ["C", "", "D", "", "E", "F", "", "G", "", "A", "", "B"]
	for j in 9:
		var x := (j - 4) * TICK
		var mark: String = LETTERS[(LOW[i] + j) % 12]
		var length := .006 if mark.is_empty() else .011
		b.box(Vector3(x, -.008 + .5 * length, .006), Vector3(.0016, length, .001), Shop.P)
		if not mark.is_empty():
			b.lettering(mark, Vector3(x, .014, .0065), .010, .012, Shop.P)
	for x: float in [-.053, .053]:
		b.rod(Vector3(x, 0, -.004), Vector3(x, .025, -.061), .006, Shop.T, 8)
	b.frame = Transform3D.IDENTITY


static func _set_mesh() -> S:
	var b := S.new()
	for i in 3:
		var p: Vector3 = CENTRES[i]
		var r: float = RADII[i]
		b.turn(p, Vector3.DOWN, [Color("f9f1dc"), Vector2.ZERO, Vector2(r - .012, 0),
				Color("e5d6b9"), Vector2(r, 0), Shop.T, Vector2(r + .005, -.007),
				Vector2(r + .005, .014), Shop.G, Vector2(r - .009, .033),
				Color("dd904e"), Vector2(.92 * r, .12), Color("df914c"),
				Vector2(.82 * r, .227), Vector2(.63 * r, .30),
				Vector2(.30 * r, .35), Vector2(.018, .366), Shop.I, Vector2(0, .366)], 56)
		b.hoop(p - Vector3.UP * .012, Vector3.UP, r + .006, .004, Shop.M, 56, 6)
		b.hoop(p - Vector3.UP * .039, Vector3.UP, r - .011, .003, Shop.G, 56, 5)
		# Keep the spider rods outside the copper, then turn in below the bowl.
		var hub := p - Vector3.UP * .553
		b.hoop(hub, Vector3.UP, .094, .013, Shop.T, 32, 7)
		b.rod(hub + Vector3.UP * .025, Vector3(p.x, .034, p.z), .033, Shop.T, 12)
		for j in 8:
			var v := _pivot(i).basis * Vector3.BACK.rotated(Vector3.UP, (j + .5) * TAU / 8.)
			var post := p + v * (r + .012)
			var knee := p + v * (.84 * r + .016) + Vector3.DOWN * .25
			b.box(post - v * .009 + Vector3.DOWN * .018, Vector3(.029, .019, .029), Shop.T)
			b.rod(post + Vector3.UP * .006, post + Vector3.DOWN * .066, .006, Shop.M)
			b.rod(post - Vector3.UP * .041, post - Vector3.UP * .075, .011, Shop.G, 8)
			b.pipe(S.bend([post + Vector3.DOWN * .059, knee, hub + v * .094], .061),
					.009, .009, Shop.T, 8)
			if j % 2 == 0:
				b.rod(hub, hub + v * .094, .011, Shop.M)
		for j in 2:
			var v := _pivot(i).basis * Vector3.BACK.rotated(Vector3.UP, (-1. if j == 0 else 1.) * .92)
			var foot := Vector3(p.x, .046, p.z) + v * (r - .014)
			b.rod(hub - Vector3.UP * .16, foot, .02, Shop.T, 9)
			b.rod(foot, foot - Vector3.UP * .021, .014, Shop.M, 8)
			b.rod(foot - Vector3.UP * .021 - v * .016, foot - Vector3.UP * .021 + v * .016, .025, Shop.I, 12)
		_gauge(b, i)
		b.frame = _pivot(i)
		b.box(Vector3(0, -.063, .016), Vector3(.143, .022, .26), Shop.T)
		b.box(Vector3(0, -.076, 0), Vector3(.139, .006, .224), Shop.I)
		b.box(Vector3(0, -.044, .125), Vector3(.066, .024, .045), Shop.T)
		for j in 2:
			b.rod(Vector3(.052 * (j * 2 - 1), -.053, -.081),
					Vector3(.052 * (j * 2 - 1), -.049, -.081), .007, Shop.M, 6)
		for side: float in [-1., 1.]:
			var pin := Vector3(side * .053, 0, 0)
			b.rod(pin - Vector3.UP * .062, pin, .013, Shop.T, 8)
			b.rod(pin - Vector3.UP * .055, pin - Vector3.UP * .045, .017, Shop.M, 8)
			b.rod(pin, pin + Vector3.RIGHT * side * .016, .016, Shop.G, 10)
		b.rod(Vector3(0, -.044, .123), Vector3(0, -.005, r + .046), .023, Shop.T, 10)
		b.frame = Transform3D.IDENTITY
	return b
