# What the scripts of the kitchen machines build themselves: the plate, the keys and the catch of the microwave, gas
# burners, the drink in the blender, lamps and buttons. Their cases are models (tools/blender/pc_props). A rim here lies
# just inside the rim of the new case, so it only shows on the old one. All measures are millimetres.
const Drawn := preload("res://lib/pc_shapes/drawn.gd")
const DARK := Color("38363e")
const CREAM := Color("ece8dc")
const CHROME := Color("c9ced3")
const WEST := Basis(Vector3.UP, -PI * .5)       # turns a drawing to -x, where the microwave looks
const DOWN := Basis(Vector3.RIGHT, PI * .5)


# In a drawing z comes out of the face, and y is up.
static func _start(made: Dictionary, turned := Basis.IDENTITY) -> Drawn:
	var d := Drawn.new()
	d.frame = Transform3D(turned * .001, Vector3.ZERO)
	d.made = made
	return d


# A paint of its own lets the part follow the light of its room (House._paint).
static func _wear(d: Drawn, part: MeshInstance3D) -> void:
	d.dress(part)
	part.set_surface_override_material(0, Drawn.paint().duplicate())
	Stuff.again(part, 0)


# A frame around an opening. Each layer is [height, size, radius of the corners]: up the outside, then down the inside.
static func _frame(d: Drawn, tint: Color, layers: Array) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for layer: Array in layers:
		var ring := PackedVector3Array()
		for p in Drawn.plate(layer[1], layer[2], 4):
			ring.push_back(Vector3(p.x, p.y, layer[0]))
		rings.push_back(ring)
		tints.push_back(tint)
	d.skin(rings, tints)


# A flat tray with a rolled rim.
static func _tray(d: Drawn, at: Vector3, size: Vector2, r: float, inside: Vector2, high: float, low: float, ground: Color) -> void:
	var one := Vector2.ONE
	d.body(at, Vector3.BACK, Vector3.UP, [DARK, [-1.0, size, r], [high - .8, size, r], [high - .2, size - one * .9, r - .4],
			[high, size - one * 2.0, r - 1.0], [high - .1, inside + one * 1.2, 3.6], [high - .7, inside + one * .2, 3.1], ground, [low, inside, 3.0]])


# Colours the corners by their place, in metres on the part.
static func _shade(d: Drawn, how: Callable) -> void:
	for i in d._points.size():
		d._colors[i] = how.call(d._points[i])


# A glass plate with a rolled rim on a ring with three wheels. The petals in the middle show that it turns.
static func turntable(disc: MeshInstance3D, glass: Color) -> void:
	var d := _start({glass: "glass", CREAM: "plastic"})
	var line := [glass, Vector2(0, 1.4), Vector2(66, 1.4), Vector2(73, 1.8), Vector2(79, 3.4), Vector2(82.8, 6.0), Vector2(84, 7.8), Vector2(83.9, 8.8),
			Vector2(83, 9.3), Vector2(81.6, 9.1), Vector2(79, 7.7), Vector2(76, 6.0), Vector2(73, 5.1), Vector2(70, 4.9)]
	for r: float in [57.0, 31.0]:
		line.append_array([Vector2(r + 3, 4.9), Vector2(r, 5.7), Vector2(r - 3, 4.9)])
	d.turn(Vector3.ZERO, Vector3.UP, line + [Vector2(0, 4.9)], 48)
	d.hoop(Vector3(0, -3.7, 0), Vector3.UP, 57, 2.3, CREAM, 36, 6)
	for k in 3:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 3)
		d.turn(out * 59 + Vector3(0, -3.6, 0), out, [CREAM, Vector2(0, 0), Vector2(3.6, 0), Vector2(4.6, .5), Vector2(5, 1.4), Vector2(5, 4.6),
				Vector2(4.6, 5.5), Vector2(3.6, 6), Vector2(0, 6)], 12)
		var flat := d.frame
		d.frame = flat * Transform3D(Basis(Vector3.UP, TAU * k / 3), Vector3.ZERO)
		d.ball(Vector3(14, 4.9, 0), Vector3(9, 1.1, 3.6), glass, 12, 4)
		d.frame = flat
	_wear(d, disc)


# Soft keys in a dark case, with a sunk window for the time and a place for the bar below. START is a key of its own.
static func keypad(part: MeshInstance3D, words: Array) -> void:
	var red := _paint_of("stop")
	var d := _start({DARK: "dull_plastic", CREAM: "plastic", red: "plastic"}, WEST)
	_tray(d, Vector3(0, 1.4, 0), Vector2(93, 175), 8, Vector2(87, 169), 2.7, .9, DARK)
	_tray(d, Vector3(0, -100.3, 0), Vector2(93, 28.4), 7, Vector2(81.4, 23.6), 2.7, .6, DARK.darkened(.3))
	_tray(d, Vector3(0, 64.8, 0), Vector2(78.4, 31), 4.4, Vector2(73, 25.6), 2.5, 1.4, Color(.03, .06, .07))
	d.lettering("TOUCH TIME • +5s START", Vector3(0, 46, 1.1), 57, 3.4, Color("c8c4bc"))
	for i in words.size():
		if words[i] != "start":
			_key(d, Vector3(25.08 * (i % 3 - 1), 26.1 - 29.4 * (i / 3), 0), words[i])
	_wear(d, part)


static func start_key(part: MeshInstance3D) -> void:
	var d := _start({_paint_of("start"): "plastic"}, WEST)
	_key(d, Vector3(0, 0, -2.4), "start")
	_wear(d, part)


static func _paint_of(word: String) -> Color:
	return {"stop": Color("da483e"), "start": Color("3eb260")}.get(word, CREAM)


static func _key(d: Drawn, at: Vector3, word: String) -> void:
	d.body(at, Vector3.BACK, Vector3.UP, [_paint_of(word), [.5, Vector2(22.4, 26.4), 3.6], [2.2, Vector2(22.2, 26.2), 3.6], [2.95, Vector2(21.2, 25.2), 3.3],
			[3.3, Vector2(19.4, 23.4), 2.9], [3.3, Vector2(18.4, 22.4), 2.7], [3.1, Vector2(15.6, 19.6), 2.7], [2.96, Vector2(11, 15), 2.6], [2.9, Vector2(5, 9), 2]], 3)
	var one := word.length() == 1
	d.lettering(word.to_upper(), at + Vector3(0, 0, 3.2), 14.8, 8.6 if one else 3.5, Color("201c20") if one else Color.WHITE)


# The light around a key while somebody touches it. It keeps its paint.
static func key_light(part: MeshInstance3D) -> void:
	var d := _start({})
	_frame(d, Color.WHITE, [[.2, Vector2(25, 29), 4.8], [1.0, Vector2(24.6, 28.6), 4.6], [1.5, Vector2(23.4, 27.4), 4.1],
			[1.5, Vector2(21.8, 25.8), 3.5], [.6, Vector2(20.8, 24.8), 3.1]])
	part.mesh = d.mesh_with(null)


# The bar that opens the door, with a hollow for a finger.
static func door_bar(part: MeshInstance3D, colour: Color) -> void:
	var d := _start({colour: "plastic"}, WEST)
	d.body(Vector3.ZERO, Vector3.BACK, Vector3.UP, [colour, [-4.0, Vector2(76.4, 19), 3.8], [-3.4, Vector2(77.4, 20), 4.2], [1.9, Vector2(77.4, 20), 4.2],
			[3.2, Vector2(76.2, 18.8), 3.8], [3.9, Vector2(74, 16.6), 3.4], [4, Vector2(71.6, 14.4), 4.2], [3.8, Vector2(69.4, 12.4), 5],
			[3.2, Vector2(65.4, 9.4), 4.6], [2.7, Vector2(60, 6), 2.9], [2.5, Vector2(54, 2.6), 1.2]], 5)
	_wear(d, part)


# The catch on the door: a hook with a slanted nose, on a plate with two screws.
static func door_catch(part: MeshInstance3D, colour: Color) -> void:
	var d := _start({colour: "plastic", CHROME: "steel"})
	var nose := PackedVector2Array()
	for p in Drawn.bend([Vector3(-6, -10, 0), Vector3(-1, -10, 0), Vector3(7, -1, 0), Vector3(7, 3, 0), Vector3(3.6, 10, 0), Vector3(1.2, 10, 0),
			Vector3(1.2, 4, 0), Vector3(-1.4, 2.6, 0), Vector3(-6, 2.6, 0)], [3.0, 2.4, 2.4, 1.6, 1.0, 1.2, 1.2], .4):
		nose.push_back(Vector2(p.x, p.y))
	d.raise(nose, Vector2(-6, 0), [colour, Vector2(1, -2.5), Vector2(.12, -2.5), Vector2(0, -1.8), Vector2(0, 1.8), Vector2(.12, 2.5), Vector2(1, 2.5)])
	d.body(Vector3(-7, -2, 0), Vector3.RIGHT, Vector3.UP, [CHROME, [0, Vector2(10, 37), 3.4], [1.8, Vector2(10, 37), 3.4], [2.4, Vector2(8.8, 35.8), 2.9]])
	for y: float in [-16.0, 12.0]:
		d.turn(Vector3(-4.7, y, 0), Vector3.RIGHT, [CHROME.darkened(.25), Vector2(2.6, 0), Vector2(2.5, .6), Vector2(1.6, 1.1), Vector2(0, 1.2)], 12)
	_wear(d, part)


# Sparks of metal in the microwave: bright drops with a thin tail, that fly head first.
static func sparks(flight: CPUParticles3D) -> void:
	var d := _start({})
	d.turn(Vector3(0, -10, 0), Vector3.UP, [Color.WHITE, Vector2(0, 0), Vector2(.8, 8), Vector2(1.7, 14), Vector2(1.9, 16), Vector2(1.4, 17.6), Vector2(0, 18.4)], 8)
	flight.mesh = d.mesh_with((flight.mesh as BoxMesh).material)
	flight.particle_flag_align_y = true


# Gas burners: a cast head with ten ports, a loose iron cap, and the white pin that lights the gas. One flame of stove.gd
# starts over each port.
static func burners(part: MeshInstance3D, places: Array) -> void:
	var head := Color("aeb3b8")
	var cap := Color(.16, .16, .18)
	var pin := Color("f1eee6")
	var one := _start({head: "steel", cap: "iron", pin: "china"}, Basis(Vector3.UP, deg_to_rad(4.5)))
	one.turn(Vector3.ZERO, Vector3.UP, [head, Vector2(29, -48), Vector2(29, -32.6), Vector2(30, -31), Vector2(43.6, -20.6), Vector2(45.6, -18.4),
			Vector2(46, -16.4), Vector2(46, -9.6), Vector2(45.4, -8.2), Vector2(41.2, -3.8), Vector2(40.4, -3.6), Vector2(39.8, -4.2), Vector2(38, -7)], 40)
	one.turn(Vector3.ZERO, Vector3.UP, [cap, Vector2(36, -6), Vector2(38.4, -5.4), Vector2(39.2, -4.4), Vector2(39.2, -2.4), Vector2(38.2, -.8),
			Vector2(35.6, .2), Vector2(31.4, .5), Vector2(30, .1), Vector2(28.4, .1), Vector2(27, .6), Vector2(14, .9), Vector2(0, 1)], 40)
	one.frame = Transform3D(Basis.IDENTITY * .001, Vector3.ZERO)
	for k in 10:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 10)
		var side := Vector3.UP.cross(out) * 1.5
		var low := out * 45.4 + Vector3.UP * -7.9        # a little in front of the slope of the head
		var high := out * 41.6 + Vector3.UP * -3.9
		one.face(low - side, low + side, high + side, DARK.darkened(.6), high - side)
	var by := Vector3.RIGHT.rotated(Vector3.UP, TAU / 20) * 50.5
	one.turn(by + Vector3(0, -60, 0), Vector3.UP, [pin, Vector2(3.4, 0), Vector2(3.4, 24), Vector2(2.4, 26), Vector2(2.4, 41.6), Vector2(1.8, 42.4), Vector2(.9, 42.6),
			head, Vector2(.9, 49), Vector2(0, 49.6)], 12)
	var d := Drawn.new()
	for place: Vector3 in places:
		one.stamp(d, Transform3D(Basis.IDENTITY, place))
	_wear(d, part)


# What the blender mixes. It climbs up the glass, and falls back into a funnel in the middle. Three bands of cream wind
# around it: when it turns, they seem to run up the glass and down into the funnel.
static func drink(part: MeshInstance3D, colour: Color, cream: Color) -> void:
	var d := _start({})
	var line := Drawn.flow([Vector3(30, -109, 0), Vector3(38, -106, 0), Vector3(41.4, -98, 0), Vector3(47, -66, 0), Vector3(52.5, -34, 0), Vector3(58, -2, 0),
			Vector3(63, 26, 0), Vector3(65.4, 39, 0), Vector3(64, 46, 0), Vector3(58.6, 47.4, 0), Vector3(50, 41, 0), Vector3(38, 26, 0), Vector3(27, 5, 0),
			Vector3(18, -18, 0), Vector3(10.6, -42, 0), Vector3(5, -62, 0), Vector3(1, -70, 0)], 3)
	line.insert(0, Vector3(0, -109, 0))
	var last := line.size() - 1
	# Loops of 42 points from the bottom to the funnel, and each is turned a little further than the one below: so the edge
	# of a band is one smooth line. In each third of a loop nine points are the drink and five the cream; where the two
	# meet, a point stands twice. This is point k of loop n, `out` above the skin.
	var on := func(k: int, n: int, out: float) -> Vector3:
		var step := 12 - k % 14 if k % 14 < 9 else 13 - k % 14
		var wide := lerpf(1.6, 8.0, smoothstep(3.0, 24.0, n)) * lerpf(1.0, .1, smoothstep(26.0, float(last), n))
		var side := minf(wide / maxf(line[n].x, 1.0), .9)
		if step < 5:
			side *= [-1.0, -.6, 0.0, .6, 1.0][step]
			out += wide * [0.0, .11, .17, .11, 0.0][step]
		else:
			side = lerpf(side, TAU / 3 - side, (step - 4) / 8.0)
		var turn := side - TAU * (k / 14) / 3 + 5.6 * n / last
		var way := (line[mini(n + 1, last)] - line[maxi(n - 1, 0)]).normalized()
		var wave := cos(3.0 * side) * smoothstep(-100.0, 20.0, line[n].y)
		var r := line[n].x + way.y * out + wave * minf(1.4, line[n].x * .14)
		return Vector3(cos(turn) * r, line[n].y - way.x * out + wave * 3.2 * smoothstep(24.0, 44.0, line[n].y), sin(turn) * r)
	for foam: bool in [false, true]:
		var loops: Array[PackedVector3Array] = []
		for n in range(21, 32) if foam else range(last + 1):
			var loop := PackedVector3Array()
			for k in 42:
				loop.push_back(on.call(k, n, lerpf(-1.2, 2.4, pow(sin(PI * (n - 21) / 10.0), .7)) if foam else 0.0))
			loops.push_back(loop)
		var tints := PackedColorArray()
		tints.resize(loops.size())
		tints.fill(cream)
		d.skin(loops, tints)
		if not foam:
			for i in d._colors.size():
				if i % 14 < 9:
					d._colors[i] = colour
	for k in 7:
		var big: float = [5.0, 3.4, 4.4, 2.8, 5.4, 3.8, 3.0][k]
		d.ball(on.call(k * 13 / 2, 25 + k % 4, 1.6), Vector3.ONE * big, cream, 12, 6)
	part.mesh = d.mesh_with(null)
	var paint: StandardMaterial3D = Drawn.paint().duplicate()
	paint.albedo_color = Color(1.9, 1.9, 1.9)   # the blue glass in front of it takes two thirds of its light away
	paint.roughness = .35
	part.material_override = paint


# The red button of the blender. The dark rim around it stays where it is, and has a red floor: a pressed button sinks
# behind the round face of the base, and the floor shows in its place.
static func blender_button(part: MeshInstance3D, colour: Color) -> void:
	var d := _start({colour: "plastic"})
	d.body(Vector3.ZERO, Vector3.BACK, Vector3.UP, [colour, [-7.0, Vector2(35, 21), 3.8], [-6.2, Vector2(36, 22), 4.2], [4.6, Vector2(36, 22), 4.2],
			[6.0, Vector2(35, 21), 3.9], [6.8, Vector2(33, 19), 3.4], [7.0, Vector2(31, 17), 3.0], [6.6, Vector2(28, 14), 4.2], [5.8, Vector2(22, 9), 4.2], [5.4, Vector2(15, 4), 1.9]])
	_wear(d, part)
	var rim := MeshInstance3D.new()
	rim.name = "blender button rim"
	rim.position = part.position
	part.get_parent().add_child(rim)
	var r := _start({DARK: "dull_plastic", colour: "plastic"})
	_frame(r, DARK, [[-13, Vector2(46, 30), 7], [6.6, Vector2(46, 30), 7], [8.0, Vector2(44.8, 28.8), 6.4], [8.6, Vector2(42.8, 26.8), 5.6],
			[8.4, Vector2(40, 26), 5.0], [7.6, Vector2(38.6, 24.6), 4.6], [5.2, Vector2(38.6, 24.6), 4.6], [5.2, Vector2(35.4, 21.4), 4]])
	r.body(Vector3.ZERO, Vector3.BACK, Vector3.UP, [colour, [4, Vector2(35.4, 21.4), 4], [5.2, Vector2(35.4, 21.4), 4], [4.9, Vector2(22, 9), 4]])
	_wear(r, rim)


# The glass of the lamp under the hood, ribbed and brightest over its tube. It keeps the paint that the script lights.
static func hood_lamp(part: MeshInstance3D) -> void:
	const RIBS := 16
	var d := _start({}, DOWN)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for x in range(-230, 231, 46):
		var ring := PackedVector3Array()
		for i in RIBS * 4 + 1:
			ring.push_back(Vector3(x, 110 - 220.0 * i / (RIBS * 4), 4.4 + 1.6 * absf(sin(PI * i / 4))))
		ring.push_back(Vector3(x, -110, -6))
		ring.push_back(Vector3(x, 110, -6))
		rings.push_back(ring)
		tints.push_back(Color.WHITE)
	d.skin(rings, tints)
	_shade(d, func(p: Vector3) -> Color:
		var tube := exp(-pow(p.z / .055, 2.0)) * (1.0 - pow(absf(p.x) / .235, 4.0))
		var valley := clampf((p.y + .006) / .0016, 0.0, 1.0)
		return Color(1, .97, .9).lerp(Color.WHITE, tube) * lerpf(.78, 1.0, tube) * lerpf(1.0, .9, valley))
	part.mesh = d.mesh_with(null)
	var paint := part.material_override as BaseMaterial3D
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	var frame := MeshInstance3D.new()
	frame.name = "hood lamp frame"
	part.add_child(frame)
	var sheet := Color("888216")
	var f := _start({CHROME: "chrome", sheet: "painted_metal"}, DOWN)
	_frame(f, sheet, [[-46, Vector2(490, 250), 15], [5, Vector2(490, 250), 15]])
	_frame(f, CHROME, [[4, Vector2(484, 244), 13], [5.6, Vector2(484, 244), 13], [6.8, Vector2(481.6, 241.6), 12], [7, Vector2(478, 238), 11],
			[6.8, Vector2(460, 220), 9], [5.6, Vector2(457, 217), 7.6], [3, Vector2(456, 216), 7]])
	_wear(f, frame)


# The lamp of the dishwasher: a lens in a chrome ring. It keeps the paint that the script lights.
static func pilot_lamp(part: MeshInstance3D) -> void:
	var d := _start({})
	d.turn(Vector3.ZERO, Vector3.BACK, [Color.WHITE, Vector2(5.4, -1), Vector2(5.4, 1), Vector2(5, 2.2), Vector2(4, 3.3), Vector2(2.4, 4), Vector2(1.1, 4.3), Vector2(0, 4.35)], 32)
	_shade(d, func(p: Vector3) -> Color:
		var shine := smoothstep(.0026, .0008, Vector2(p.x + .0014, p.y - .0016).length())
		return Color.WHITE * lerpf(lerpf(.9, .5, smoothstep(.001, .0054, Vector2(p.x, p.y).length())), 1.0, shine))
	part.mesh = d.mesh_with(null)
	var paint := part.material_override as BaseMaterial3D
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	var ring := MeshInstance3D.new()
	ring.name = "lamp ring"
	part.add_child(ring)
	var r := _start({CHROME: "chrome"})
	r.turn(Vector3.ZERO, Vector3.BACK, [CHROME, Vector2(8.4, -1), Vector2(8.4, .8), Vector2(8, 1.8), Vector2(7.2, 2.3), Vector2(6.4, 2.2), Vector2(5.7, 1.5), Vector2(5.3, .2)], 32)
	_wear(r, ring)


# The new case takes the place of the old one after the scripts have built their parts, and its front may be nearer.
static func seat(part: MeshInstance3D, case: MeshInstance3D) -> void:
	var hit := case.mesh.generate_triangle_mesh().intersect_ray(Vector3(part.position.x, part.position.y, 1), Vector3.FORWARD)
	if hit:
		part.position.z = hit.position.z
