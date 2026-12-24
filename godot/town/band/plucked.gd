# Concert harp. Every string responds independently, including rolled chords.
extends RefCounted
const Shop := preload("res://town/band/workshop.gd")
const Parts := preload("res://town/band/parts.gd")
const NATURAL := [0, 2, 4, 5, 7, 9, 11]
const PEDALS := [1, 0, 6, 2, 3, 4, 5]  # D C B | E F G A
const STRINGS := 47
var discs := MultiMesh.new()
var axles := PackedVector3Array()
var feet: Array[MeshInstance3D] = []
var detents := PackedInt32Array()
var changes: Array[Vector3] = []
var change := 0
var root: Node3D
var parts := MultiMesh.new()
var anchors := PackedVector3Array()
var lengths := PackedFloat32Array()
var last := PackedFloat32Array()
var line: Array
var cursor := 0


func build(parent: Node3D, shop: Shop, score: Parts, seat: int, at: Transform3D) -> Vector3:
	root = Node3D.new()
	parent.add_child(root)
	root.transform = at
	line = score.lines[seat]
	_harp(shop)
	var rack := MultiMeshInstance3D.new()
	rack.multimesh = parts
	root.add_child(rack)
	last.resize(anchors.size())
	var last_setting := PackedInt32Array([0, 0, 0, 0, 0, 0, 0])
	for n: Parts.Note in line:
		# Concert harp, C1 to G7. Use the upper string in flat
		# position for an accidental. All octaves share one pedal.
		var pitch := n.key % 12
		var degree := 0
		while degree < 6 and pitch > NATURAL[degree]:
			degree += 1
		n.lane = clampi((n.key - 24) / 12 * 7 + degree, 0, STRINGS - 1)
		var setting: int = pitch - NATURAL[degree]
		if last_setting[degree] != setting:
			changes.append(Vector3(n.start, PEDALS.find(degree), setting))
			last_setting[degree] = setting
	reset()
	return at * Vector3(.08, 1., 0)


static func _neck(t: float) -> Vector3:
	return Vector3(-.441 + .924 * t, 1.762 - .36 * t - .155 * sin(t * TAU), 0)


static func _pedal() -> Shop.S:
	var b := Shop.S.new()
	b.rod(Vector3.ZERO, Vector3.RIGHT * .127, .0065, Shop.G, 9)
	b.ball(Vector3.RIGHT * .116, Vector3(.042, .006, .016), Shop.L, 12, 6)
	for i in 5:
		b.rod(Vector3(.102 + i * .008, .006, -.011), Vector3(.102 + i * .008, .006, .011), .0012, Shop.R)
	return b


func _harp(shop: Shop) -> void:
	var b := Shop.S.new()
	b.box(Vector3(-.294, .061, 0), Vector3(.547, .122, .412), Shop.Band.DARK)
	b.box(Vector3(-.294, .128, 0), Vector3(.512, .03, .396), Shop.G)
	b.turn(Vector3(-.466, .14, 0), Vector3.UP, [Shop.R, Vector2(.087, 0),
			Shop.G, Vector2(.064, .116), Vector2(.046, 1.49), Shop.R, Vector2(.08, 1.57),
			Shop.L, Vector2(.08, 1.67), Vector2(.021, 1.70), Vector2(0, 1.73)], 16)
	# Carved pillar, flutes, collars and the crown above the neck.
	for j in 12:
		var out := Vector3.RIGHT.rotated(Vector3.UP, j * PI / 6.)
		b.pipe(PackedVector3Array([Vector3(-.466, .297, 0) + out * .064,
				Vector3(-.466, 1.63, 0) + out * .046]), .0052, .0042, Shop.L, 7)
	for y: float in [.249, .284, 1.66, 1.687, 1.80]:
		b.turn(Vector3(-.466, y, 0), Vector3.UP, [Shop.R, Vector2(.059, -.009),
				Shop.L, Vector2(.084, -.004), Vector2(.084, .004), Shop.R, Vector2(.060, .009)], 24)
	for j in 10:
		var out := Vector3.BACK.rotated(Vector3.UP, j * PI / 5.)
		b.ball(Vector3(-.466, 1.748, 0) + out * .080, Vector3(.013, .034, .013), Shop.G, 10, 7)
	var base := Vector3(-.298, .122, 0)
	var edge := _neck(1.)
	var length := base.distance_to(edge)
	b.turn(base, edge - base, [Shop.Band.DARK, Vector2(.155, 0), Shop.B, Vector2(.141, .120),
			Vector2(.062, length), Shop.G, Vector2(0, length + .016)], 15)
	for side: float in [-1., 1.]:
		var trim := Vector3.BACK * side
		b.rod(base + trim * .147, edge + trim * .059, .005, Shop.G)
		for j in 5:
			var t := .16 + .146 * j
			var spot := base.lerp(edge, t) + trim * lerpf(.143, .062, t)
			b.ball(spot, Vector3(.023, .030, .004), Shop.Band.DARK, 10, 6)
	for i in 7:
		var lever := shop.part(root, "Harp pedal", _pedal)
		lever.position = Vector3(-.017, .068, (i - 3) * .051 + (-.011 if i < 3 else .011))
		b.box(lever.position - Vector3.RIGHT * .004, Vector3(.005, .084, .024), Shop.I)
		feet.append(lever)
		detents.append(0)
	for i in 32:
		var t := i / 32.
		b.rod(_neck(t), _neck(t + 1. / 32), .045, Shop.R, 10)
		b.rod(_neck(t) + Vector3.UP * .025, _neck(t + 1. / 32) + Vector3.UP * .025, .035, Shop.G, 10)
	var wire := Shop.S.new()
	wire.rod(Vector3.ZERO, Vector3.UP, .00135, Color.WHITE, 5)
	parts.transform_format = MultiMesh.TRANSFORM_3D
	parts.use_colors = true
	parts.mesh = wire.mesh_with(shop.paint)
	parts.instance_count = 2 * STRINGS
	# Each pedal acts on one letter across the whole instrument.
	# The two prongs of each disc catch opposite sides of the string.
	var fork := Shop.S.new()
	fork.rod(Vector3.FORWARD * .003, Vector3.ZERO, .0071, Shop.G, 12)
	for sign_pin: float in [-1., 1.]:
		var pin := Vector3(.004, .003, 0) * sign_pin
		fork.rod(pin, pin + Vector3.BACK * .006, .0016, Shop.T, 7)
	discs.transform_format = MultiMesh.TRANSFORM_3D
	discs.mesh = fork.mesh_with(shop.paint)
	discs.instance_count = 2 * STRINGS
	var action := MultiMeshInstance3D.new()
	action.multimesh = discs
	action.set_meta(&"no_ink", true)
	root.add_child(action)
	var rail := (edge - base).normalized()
	for i in STRINGS:
		var t := .064 + i * .884 / (STRINGS - 1)
		var top := _neck(t)
		# Find the front skin of the taper at this string, rather
		# than anchoring the winding inside the soundbox.
		var along := (top.x - base.x) / rail.x
		var radius := .0
		for step in 5:
			var depth := lerpf(.141, .062, clampf((along - .12) / (length - .12), 0., 1.))
			if along < .12:
				depth = lerpf(.155, .141, clampf(along / .12, 0., 1.))
			radius = sqrt(depth * depth - .048 * .048) * .984
			along = (top.x - base.x + rail.y * radius) / rail.x
		var end := Vector3(top.x, base.y + rail.y * along + rail.x * radius, .048)
		var colour := Shop.V if i % 7 == 0 else (Shop.Band.NAVY if i % 7 == 3 else Shop.P)
		b.rod(top - Vector3.BACK * .055, top + Vector3.BACK * .056, .007, Shop.M, 9)
		b.rod(top + Vector3.BACK * .050, top + Vector3.BACK * .059, .007, Shop.L, 6)
		for h: float in [.017, .034]:
			var disc := top + Vector3(0, -h, .045)
			b.rod(disc - Vector3.BACK * .026, disc, .0036, Shop.M, 8)
			axles.append(disc)
		b.ball(end, Vector3.ONE * .006, Shop.M, 8, 4)
		anchors.append(end)
		lengths.append(top.y - end.y)
		parts.set_instance_color(i * 2, colour)
		parts.set_instance_color(i * 2 + 1, colour)
	shop.part(root, "Concert harp", func(): return b)


func _bend(i: int, amplitude: float) -> void:
	# Both ends stay fixed while the middle springs back.
	var first := Vector3(0, lengths[i] * .5, amplitude * .014)
	var second := Vector3(0, first.y, -first.z)
	parts.set_instance_transform(2 * i, Transform3D(Basis(Vector3.RIGHT, first, Vector3.BACK), anchors[i]))
	parts.set_instance_transform(2 * i + 1, Transform3D(Basis(Vector3.RIGHT, second, Vector3.BACK), anchors[i] + first))


func _set_pedal(i: int, value: float) -> void:
	feet[i].rotation.z = -.25 * value
	for j in 2:
		var turn := clampf(1. + value - j, 0., 1.)
		# At engagement the gap between the prongs is the wire diameter.
		var rotation := Basis(Vector3.BACK, turn * .298)
		for lane in range(PEDALS[i], STRINGS, 7):
			var k := 2 * lane + j
			discs.set_instance_transform(k, Transform3D(rotation, axles[k]))


func reset() -> void:
	change = 0
	detents.fill(0)
	for i in feet.size():
		_set_pedal(i, 0.)
	last.fill(-10.)
	cursor = 0
	for i in anchors.size():
		_bend(i, 0.)


func move(time: float, emphasis := 1.) -> void:
	if line.is_empty() or time < line[0].start - .35 or time > line.back().end + .65:
		return
	while change < changes.size() and changes[change].x <= time:
		var mark := changes[change]
		var i := int(mark.y)
		detents[i] = int(mark.z)
		_set_pedal(i, mark.z)
		change += 1
	var upcoming := change
	while upcoming < changes.size() and changes[upcoming].x < time + .116:
		var mark := changes[upcoming]
		var i := int(mark.y)
		var travel := smoothstep(mark.x - .116, mark.x, time)
		_set_pedal(i, lerpf(detents[i], mark.z, travel))
		upcoming += 1
	while cursor < line.size() and line[cursor].start < time + .06:
		var n: Parts.Note = line[cursor]
		last[n.lane] = n.start
		cursor += 1
	for i in anchors.size():
		if last[i] < 0.:
			continue
		var age := time - last[i]
		if age > .5:
			last[i] = -10.
			_bend(i, 0.)
			continue
		var pull := smoothstep(-.06, 0., age) if age < 0 else cos(age * 122.) * exp(-age * 17.)
		_bend(i, emphasis * pull)
