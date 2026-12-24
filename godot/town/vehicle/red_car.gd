# The red car as the PC draws it: lacquer, chrome and glass like the family cars, lamps with a bowl and a bulb, dark gaps, and
# a dashboard of red enamel with ivory dials. Its size, its seats and everything a hand holds are those of coachwork.gd,
# which draws the light one.
extends "res://town/vehicle/coachwork.gd"

const SKIN := preload("res://town/vehicle/red_car.gdshader")
const GLAZING := preload("res://town/vehicle/red_car_glass.gdshader")
const RED := "d2505a"        # under lacquer the light car's red would look pale
const IVORY := "fbeccb"
const OXBLOOD := "5a2e34"
const AMBER := "ff9a1f"
const RUBY := "e0201c"
const PRINTED := "2c2a33"
const POINTER := "e8412a"
const DOORS := [[Vector2(-.955, -1.060), Vector2(-.2545, -.2545)], [Vector2(-.2455, -.2455), Vector2(.764, .764)]]
const LAMP := Vector3(.632, .660, -2.150)     # the middle between the two lamps of the right side
const DIAL := Vector3(-.40, .996, -.516)      # the face of the speedometer
const SMALL := Vector3(.142, -.022, -.004)    # and from there to the fuel on its left and the heat on its right

var _inside := ShaderMaterial.new()
var _glass := ShaderMaterial.new()
var _arms: Node3D        # the wipers at rest. While it rains the windscreen draws them (town/seasons/motoring.gd)


# The base car, with panels whose edges are rolled round, and go down into the dark.
class Body extends "res://town/vehicle/coachwork.gd".Hull:
	# Each row round a panel: how much of the roll is behind it, how deep it is, and how dark.
	const HEM := [[.29, .0014, 1.], [0., .0048, .82], [0., .0195, .05]]
	const ROLL := .0048

	func _init() -> void:
		hems = HEM.size()
		slit = .0086
		rip = .0043
		bends = 9
		arcs = 30

	func press(rows: Array[PackedVector3Array], tint: Color, foot_turns := true, head_turns := true) -> void:
		var lean := _lean(rows)
		var last := Vector2i(rows[0].size() - 1, rows.size() - 1)
		var steel: Array[PackedVector3Array] = []
		var shades := PackedFloat32Array()
		for j in range(-hems if foot_turns else 0, last.y + 1 + (hems if head_turns else 0)):
			var row := PackedVector3Array()
			for i in range(-hems, last.x + 1 + hems):
				var u := clampi(i, 0, last.x)
				var v := clampi(j, 0, last.y)
				var off := maxi(absi(i - u), absi(j - v))
				var rim := rows[v][u]
				var p := rim
				# Every point but those of the last rows lies inside the edge, by what is left of the roll.
				var left: float = HEM[off - 1][0] if off else 1.
				var beside := rows[v][clampi(u, 1, last.x - 1)]
				var over := rows[clampi(v, 1 if foot_turns else 0, last.y - (1 if head_turns else 0))][u]
				for next: Vector3 in [beside, over]:
					p += (next - rim) * minf(.4, ROLL / maxf(next.distance_to(rim), .0001)) * left
				if off:
					p -= lean[v * (last.x + 1) + u].normalized() * HEM[off - 1][1]
				row.push_back(p)
				shades.push_back(HEM[off - 1][2] if off else 1.)
			steel.push_back(row)
		var first := _colors.size()
		cover(steel, tint)
		for i in shades.size():
			if shades[i] < 1:
				_colors[first + i] = Color(tint.r * shades[i], tint.g * shades[i], tint.b * shades[i], tint.a)

	# A last layer that all but meets in the middle closes the block, or a hair of what lies behind it would show.
	func slab(size: Vector2, radius: float, layers: Array, steps := 3, runs := 0) -> void:
		var half := size[size.min_axis_index()] * .5
		if layers[-1].x > half * .93:
			layers = layers.slice(0, -1) + [Vector2(half, layers[-1].y)]
		super(size, radius, layers, steps, runs)

	# The floor of a gap lies deeper than on the light car, and nothing there shines.
	func gap(side: int, low: float, high: float) -> void:
		var rows: Array[PackedVector3Array] = []
		for y: float in [sill if absf(low) < long - corner else foot, .42, knee, lerpf(knee, belt, .5), belt - .018, belt - .006]:
			var row := PackedVector3Array()
			for step: int in [-1, 1]:
				var s := lerpf(low, high, clampf((y - sill) / (knee - sill), 0, 1)) + step * .02
				row.push_back(at(side, s, y) - (Vector3(side * .018, 0, 0) if absf(s) < long - corner else Vector3(0, 0, -.018 * signf(s))))
			if side < 0:
				row.reverse()
			rows.push_back(row)
		cover(rows, dark)

	# A round face with marks: `count` of them from one end of the scale to the other, every `long_ones`th one longer.
	func scale(at: Vector3, r: float, ends: float, count: int, long_ones: int, tint: Color, wide := .0030) -> void:
		var home := frame
		for i in count:
			var main := i % long_ones == 0
			frame = home * Transform3D(Basis(Vector3.FORWARD, lerpf(-ends, ends, i / (count - 1.))), at)
			dash(Vector3(0, r - (.0070 if main else .0045), 0), Vector2(wide if main else wide * .55, .014 if main else .009), tint)
		frame = home


func finishes() -> Array[ShaderMaterial]:
	for paint: ShaderMaterial in [_material, _inside, _tyres]:
		paint.shader = SKIN
	_inside.set_shader_parameter("indoors", true)
	_tyres.set_shader_parameter("tyre", true)
	_glass.shader = GLAZING
	return [_material, _inside, _tyres, _glass]


# The lamps and the dials glow, and the wipers run. town/seasons/motoring.gd knows when.
func running(lamps: bool, wipers: bool) -> void:
	for paint: ShaderMaterial in [_material, _inside, _glass]:
		paint.set_shader_parameter("lit", 1. if lamps else 0.)
	_glass.set_shader_parameter("wiping", wipers)
	_arms.visible = not wipers


func build(parent: Node3D) -> void:
	finishes()
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	sprung = Node3D.new()
	sprung.name = "Sprung"
	parent.add_child(sprung)
	var b: Body = _paints(Body.new())
	_shell(b)
	_greenhouse(b)
	_face(b)
	_finish(sprung, "Coachwork", _material, b)
	var inside: Body = _paints(Body.new())
	_cabin(inside)
	_mats(inside)
	_instruments(inside)
	_finish(sprung, "Cabin", _inside, inside).visibility_range_end = 70
	_windows(sprung)
	_wipers(sprung)
	_controls(sprung)
	for z: float in [-1.39, 1.39]:
		for side: int in [-1, 1]:
			_wheel(parent, side, z)


# A colour, and what it is: see the numbers in red_car.gdshader.
func _as(colour: String, stuff: float) -> Color:
	return Color(Color(colour).srgb_to_linear(), stuff)


func _paints(b: Hull) -> Hull:
	b.coat = _tint(RED)
	b.sunk = _as("5c1f2b", 1.)
	b.dark = _as("17151d", .95)
	b.bright = _tint(STEEL)
	b.rubber = _as("2a2830", .80)
	return b


func _shell(b: Hull) -> void:
	# What lies under the panels: the floor, and the dark behind every gap. Narrow at the axles, or a tyre would touch it.
	for part: Array in [[Vector3(0, .285, 0), Vector3(1.29, .20, 4.08)], [Vector3(0, .317, 0), Vector3(1.70, .05, 1.95)], [Vector3(0, .862, -.965), Vector3(1.54, .012, .10)]]:
		b.box(part[0], part[1], b.dark)
	for end: int in [-1, 1]:
		b.box(Vector3(0, .55, end * .985), Vector3(1.58, .58, .06), b.dark)
		b.box(Vector3(0, .848, end * 1.53), Vector3(1.60, .008, 1.04), b.dark)
		b.box(Vector3(end * .32, .168, 0), Vector3(.097, .071, 3.45), b.dark)
	b.shell(DOORS, .632)
	b.deck([-1.075, -1.15, -1.3, -1.5, -1.7, -1.88, -2.0, -2.033, -2.045, -2.053, -2.057], .008)
	b.deck([-.985, -1.02, -1.067])
	b.deck([2.057, 2.053, 2.045, 2.033, 1.98, 1.85, 1.7, 1.607])
	b.deck([1.599, 1.55, 1.50])
	var cream := _tint(CREAM)
	for side: int in [-1, 1]:
		var out := Vector3(side, 1, 1)
		for run: Array in [[-1.985, -1.067], [-1.053, -.259], [-.241, .757], [.778, 1.985]]:
			# A cream line between two thin chrome beads.
			b.strip(side, run[0], run[1], .700, Vector2(.0215, .0085), cream)
			for up: float in [-.0135, .0135]:
				b.strip(side, run[0], run[1], .700 + up, Vector2(.0100, .0110), b.bright)
		b.strip(side, -.985, .985, .2805, Vector2(.0200, .0090), b.bright)     # over the sill
		b.handle(side, -.10, .774)
		b.handle(side, -.89, .774)
		_mirror(b, out)
	# The flap over the filler cap, in a gap of its own.
	b.turn(b.at(1, -1.72, .786) - Vector3(.005, 0, 0), Vector3(1, .13, 0), [b.dark, Vector2(.0550, .0050), Vector2(.0500, .0058), b.coat,
			Vector2(.0480, .0035), Vector2(.0474, .0085), Vector2(.0455, .0110), Vector2(.0420, .0122), Vector2(0, .0130)], 32)
	for i in 7:                 # slots that let air into the cabin
		for side: int in [-1, 1]:
			var x := .20 + i * .052
			b.put(TO_SKY, Vector3(side * x, b.crown(x / .79, -1.041), -1.041 * (1 - .012 * pow(x / b.half, 2))))
			b.slab(Vector2(.038, .028), .014, [b.coat, Vector2(0, -.0020), Vector2(.0018, .0026), Vector2(.0046, .0012), b.dark,
					Vector2(.014, .0008)], 3)
	b.put()


# A chrome mirror on its arm.
func _mirror(b: Hull, out: Vector3) -> void:
	var arm := Sheet.flow([Vector3(.842, .872, -.690) * out, Vector3(.885, .912, -.690) * out, Vector3(.950, .965, -.690) * out], 4)
	b.sweep(arm, [b.bright, Vector2(.026, .004), Vector2(.018, .028), Vector2(.0130, Sheet.length(arm))], 12, Vector2(1, .7), Vector3.BACK)
	b.put(Basis.IDENTITY, Vector3(out.x * 1.0, .990, -.688))
	b.slab(Vector2(.187, .108), .050, [b.bright, Vector2(.054, -.0415), Vector2(.044, -.0412), Vector2(.031, -.0390), Vector2(.014, -.0300), Vector2(.003, -.0140),
			Vector2(0, .004), Vector2(0, .026), Vector2(.0020, .0315), Vector2(.0045, .0335), b.dark, Vector2(.0062, .0325), Vector2(.0075, .0300),
			Color(_tint("c4dbe2"), .05), Vector2(.0078, .0304), Vector2(.054, .0304)], 7)
	b.put()


# Nose and tail: lamps, grille, plates, bumpers, exhausts.
func _face(b: Hull) -> void:
	for side: int in [-1, 1]:
		_head_lamps(b, side)
		_tail_lamps(b, side)
		b.turn(Vector3(side * .56, .230, 1.84), Vector3.BACK, [b.bright, Vector2(.036, 0), Vector2(.036, .368), Vector2(.0385, .374), Vector2(.0395, .382),
				Vector2(.0380, .388), Vector2(.0345, .389), Vector2(.0325, .384), b.dark, Vector2(.0320, .300), Vector2(0, .300)], 20)
	_grille(b)
	# The boot opens by its lock, under a lamp for the plate.
	b.put()
	b.turn(Vector3(0, .795, 2.118), Vector3(0, .14, 1), [b.bright, Vector2(.0225, 0), Vector2(.0225, .0080), Vector2(.0205, .0125), Vector2(.0165, .0140),
			Vector2(.0135, .0115), Vector2(.0110, .0120), Vector2(0, .0128)], 20)
	b.box(Vector3(0, .797, 2.1312), Vector3(.0030, .0120, .0010), b.dark)
	b.put(Basis.IDENTITY, Vector3(0, .632, 2.130))
	b.slab(Vector2(.300, .030), .014, [b.bright, Vector2(0, -.02), Vector2(0, .0290), Vector2(.0016, .0345), Vector2(.0060, .0385), Vector2(.0150, .0400)], 5)
	for end: int in [-1, 1]:
		_bumper(b, end)
		b.put(TO_NOSE if end < 0 else Basis.IDENTITY, Vector3(0, .533, end * 2.160))
		b.number_plate(Vector2(.380, .118), _as("f6e7b6", .50), _tint("2f4f86"), [])
		b.lettering("KB 4417", Vector3(0, -.006, .0118), .270, .058, _as("2f4f86", .50))
		b.dash(Vector3(0, .040, .0117), Vector2(.250, .0050), _as("d8603f", .50))
	b.put()


# Two round lamps share one bright housing. Each has a ring, a bowl as deep as the housing, and a bulb. The glass over them
# is with the windows.
func _head_lamps(b: Hull, side: int) -> void:
	var first := b._points.size()
	b.put(TO_NOSE, LAMP * Vector3(side, 1, 1))
	b.slab(Vector2(.404, .204), .100, [b.bright, Vector2(0, -.03), Vector2(0, .040), Vector2(.0012, .0465), Vector2(.0050, .0505), Vector2(.0095, .0512), Vector2(.0140, .0492),
			Vector2(.0170, .0430), b.dark, Vector2(.0175, .0330), Vector2(.0185, .0085), Vector2(.102, .0085)], 12, 3)
	var mirror := _as("dfe6e8", .60)
	for dx: float in [-.09, .09]:
		b.turn(Vector3(dx, 0, 0), Vector3.BACK, [b.bright, Vector2(.0862, .008), Vector2(.0862, .0440), Vector2(.0852, .0500), Vector2(.0825, .0535),
				Vector2(.0795, .0538), Vector2(.0770, .0515), Vector2(.0757, .0470), mirror, Vector2(.0750, .0460), Vector2(.0728, .0350), Vector2(.0668, .0258),
				Vector2(.0565, .0186), Vector2(.0420, .0136), Vector2(.0240, .0110), Vector2(0, .0100)], 36)
		b.turn(Vector3(dx, 0, 0), Vector3.BACK, [mirror, Vector2(.0190, .0100), Vector2(.0185, .0140), Vector2(.0150, .0170), _as("fff0c4", .60),
				Vector2(.0145, .0172), Vector2(.0165, .0230), Vector2(.0155, .0300), Vector2(.0100, .0360), Vector2(0, .0380)], 16)
		for k in 3:            # the screws that hold the ring
			var way := Vector2.from_angle(.6 + k * TAU / 3)
			b.turn(Vector3(dx + way.x * .0810, way.y * .0810, .0525), Vector3.BACK, [b.dark, Vector2(.0036, 0), Vector2(.0034, .0016), b.bright, Vector2(.0030, .0020), Vector2(0, .0026)], 8)
	b.wrap(first)
	# The indicator under them.
	b.put(Basis(Vector3.UP, side * -.40) * TO_NOSE, Vector3(side * .775, .511, -2.128))
	b.slab(Vector2(.150, .052), .020, [b.bright, Vector2(0, -.05), Vector2(0, .013), Vector2(.0016, .0165), Vector2(.0045, .0175), Vector2(.0066, .0155), _as(AMBER, .70), Vector2(.0070, .0130),
			Vector2(.0078, .0185), Vector2(.0120, .0222), Vector2(.0180, .0232), Vector2(.026, .0235)], 6)
	b.put()


# Three cells of fluted glass in one bright frame: amber at the corner of the car, and two red ones.
func _tail_lamps(b: Hull, side: int) -> void:
	var first := b._points.size()
	b.put(Basis.IDENTITY, Vector3(side * .633, .667, 2.120))
	b.slab(Vector2(.418, .166), .042, [b.bright, Vector2(0, -.02), Vector2(0, .0560), Vector2(.0014, .0625), Vector2(.0050, .0662), Vector2(.0095, .0668), Vector2(.0140, .0645),
			b.dark, Vector2(.0165, .0560), Vector2(.0175, .0500), Vector2(.0830, .0500)], 8, 3)
	for i in 3:
		b.put(Basis.IDENTITY, Vector3(side * .633 + (i - 1) * .1275, .667, 2.120))
		b.slab(Vector2(.1235, .126), .024, [_as(AMBER if i - 1 == side else RUBY, .70), Vector2(0, .0490), Vector2(0, .0640), Vector2(.0022, .0710), Vector2(.0075, .0765),
				Vector2(.0180, .0800), Vector2(.0360, .0818), Vector2(.0610, .0822)], 6, 1)
	b.wrap(first)
	b.put()


# Four bars in a bright frame, thin dark blades behind them, and a round badge of red enamel.
func _grille(b: Hull) -> void:
	b.put(TO_NOSE, Vector3(0, .681, -2.150))
	b.slab(Vector2(.800, .176), .040, [b.bright, Vector2(0, -.02), Vector2(0, .0400), Vector2(.0014, .0465), Vector2(.0050, .0503), Vector2(.0095, .0508), Vector2(.0138, .0485),
			b.dark, Vector2(.0165, .0400), Vector2(.0175, .0080), Vector2(.088, .0080)], 8)
	for i in 29:
		b.box(Vector3((i - 14) * .0262, 0, .0155), Vector3(.0035, .148, .0150), Color(b.dark * 2.2, b.dark.a))
	for i in 4:
		var y := (i - 1.5) * .0375
		b.sweep(PackedVector3Array([Vector3(-.386, y, .031), Vector3(.386, y, .031)]), [b.bright, Vector2(.0092, 0), Vector2(.0092, .772)], 12, Vector2(1, 1.25), Vector3.UP)
	var badge := Vector3(0, .002, .020)
	b.turn(badge, Vector3.BACK, [b.bright, Vector2(.0490, 0), Vector2(.0490, .0250), Vector2(.0478, .0300), Vector2(.0445, .0325), Vector2(.0405, .0312), Vector2(.0385, .0285),
			b.coat, Vector2(.0380, .0285), Vector2(.0300, .0312), Vector2(.0160, .0330), Vector2(0, .0336)], 40)
	_sparrow(b, badge + Vector3(0, 0, .0342), .052)
	b.put()


# The badge of this car: a small bird on the wing. Three bent feathers on each side of a body.
func _sparrow(b: Hull, at: Vector3, wide: float) -> void:
	var home := b.frame
	b.frame = home * Transform3D(Basis.from_scale(Vector3.ONE * wide), at)
	for side: int in [-1, 1]:
		for k in 3:
			var root := Vector3(side * .05, .05 - k * .11, 0)
			var tip := Vector3(side * (.50 - k * .13), .26 - k * .17, 0)
			var path := Sheet.flow([root, root.lerp(tip, .5) + Vector3(0, -.05, .015), tip], 3)
			b.sweep(path, [b.bright, Vector2(.050, 0), Vector2(.056, Sheet.length(path) * .5), Vector2(.012, Sheet.length(path))], 6, Vector2(1, .5), Vector3.UP)
	b.sweep(PackedVector3Array([Vector3(0, .24, .01), Vector3(0, -.36, .01)]), [b.bright, Vector2(0, 0), Vector2(.060, .10), Vector2(.078, .26), Vector2(.030, .48), Vector2(.055, .60)], 8, Vector2(1, .6), Vector3.RIGHT)
	b.frame = home


func _bumper(b: Hull, end: int) -> void:
	b.put()
	b.bar(b.bow(end, .380, Vector2(.8850, 2.2150), 1.905, .115, 12), Sheet.plate(Vector2(.128, .062), .024, 5), Vector3.UP, .026, b.bright)
	# Rubber let into the bumper all the way round.
	b.bar(b.bow(end, .380, Vector2(.9130, 2.2430), 1.960, .143, 12), PackedVector2Array([Vector2(.023, -.010), Vector2(.0215, .0075), Vector2(.018, .010), Vector2(-.018, .010),
			Vector2(-.0215, .0075), Vector2(-.023, -.010)]), Vector3.UP, .010, b.rubber)
	# Two upright guards with a rubber face.
	for side: int in [-1, 1]:
		b.put(TO_NOSE if end < 0 else Basis.IDENTITY, Vector3(side * .335, .383, end * 2.2125))
		b.slab(Vector2(.050, .164), .022, [b.bright, Vector2(0, -.040), Vector2(0, .0300), Vector2(.0020, .0385), Vector2(.0065, .0430), Vector2(.0095, .0440),
				b.rubber, Vector2(.0100, .0440), Vector2(.0108, .0480), Vector2(.0140, .0505), Vector2(.025, .0510)], 5)


# Rubber mats with ribs lie before the front seats, and a chrome strip on each sill.
func _mats(b: Hull) -> void:
	for side: int in [-1, 1]:
		b.put(TO_SKY, Vector3(side * .435, .382, -.375))
		b.slab(Vector2(.430, .420), .035, [b.rubber, Vector2(0, -.004), Vector2(0, .0040), Vector2(.003, .0065), Vector2(.012, .0065), Vector2(.015, .0040), Vector2(.21, .0040)], 4)
		for i in 9:
			b.box(Vector3(0, (i - 4) * .036, .0050), Vector3(.350, .010, .0045), b.rubber)
	b.put()


# ---------- what the driver sees ----------

func _instruments(b: Hull) -> void:
	var hide := _as(OXBLOOD, .20)
	var chrome := b.bright
	var ink := _as("201e27", .95)
	# The body of the dash is a panel of red enamel between two bright beads. A pad lies over it, and one under it.
	b.put(Basis.IDENTITY, Vector3(0, .888, -.7443))
	b.cushion(Vector3(1.524, .152, .3480), .030, hide, 2, true)
	b.put(TO_SKY, Vector3(0, .962, -.734))
	b.cushion(Vector3(1.527, .372, .040), .018, hide, 5)
	for i in 66:                 # a line of stitches along its edge
		b.dash(Vector3((i - 32.5) * .0228, -.160, .0216), Vector2(.0135, .0022), _as(TAN, .50))
	b.put(Basis.IDENTITY, Vector3(0, .881, -.5665))
	b.slab(Vector2(1.506, .118), .016, [ink, Vector2(-.004, -.012), Vector2(-.003, .0010), b.coat, Vector2(0, .0010), Vector2(.0010, .0045), Vector2(.0040, .0070), Vector2(.0100, .0084),
			Vector2(.030, .0098), Vector2(.0585, .0104)], 5, 5)
	b.put()
	for y: float in [.9365, .8255]:
		b.rod(Vector3(-.752, y, -.5575), Vector3(.752, y, -.5575), .0042, chrome, 10)
	b.put(Basis.IDENTITY, Vector3(0, .797, -.6015))
	b.cushion(Vector3(1.516, .050, .090), .020, hide, 4, true)
	_dials(b as Body)
	_radio(b)
	_vent(b, -.690)
	_vent(b, .690)
	# Two ivory knobs: the lamps and the wipers.
	for knob: Array in [[-.560, "LIGHTS"], [-.245, "WIPERS"]]:
		_knob(b, Vector3(knob[0], .884, -.5561), .0135)
		b.lettering(knob[1], Vector3(knob[0], .857, -.5553), .036, .0066, _as(CREAM, .50))
	_glove_box(b)
	_column(b)
	_mirror_inside(b)
	_pedals(b)


# Three ivory dials under one hood: the fuel, the speed and the heat.
func _dials(b: Body) -> void:
	var hide := _as(OXBLOOD, .20)
	var ink := _as("201e27", .95)
	var face := _as(IVORY, .50)
	var print := _as(PRINTED, .50)
	var hand := _as(POINTER, .50)
	b.put(TO_SKY, Vector3(DIAL.x, .985, -.655))
	b.cushion(Vector3(.440, .215, .074), .034, hide, 5)
	b.put()
	for i: int in [0, -1, 1]:
		var at := DIAL + SMALL * Vector3(i, absi(i), absi(i))
		var r := .0835 if i == 0 else .0480
		var deep := .165 if i == 0 else .120
		# The hood over a dial stands out further above than below.
		b.turn(at + Vector3.FORWARD * deep, Vector3.BACK, [hide, Vector2(0, 0), Vector2(r * .8, .004), Vector2(r + .0100, .045), Vector2(r + .0105, deep + .012), Vector2(r + .0095, deep + .0165),
				Vector2(r + .0065, deep + .0185), b.bright, Vector2(r + .0055, deep + .0180), Vector2(r + .0040, deep + .0195), Vector2(r + .0010, deep + .0190), Vector2(r - .0010, deep + .0150),
				Vector2(r - .0018, deep + .0060), ink, Vector2(r - .0022, deep + .0050), Vector2(r - .0030, deep)], 48 if i == 0 else 32)
		b.turn(at + Vector3.BACK * -.0004, Vector3.BACK, [face, Vector2(r, 0), Vector2(0, .0002)], 48 if i == 0 else 32)
		if i == 0:
			b.scale(at + Vector3.BACK * .0006, r - .006, 2.15, 21, 5, print, .0036)
			for k in 5:
				var way := Vector2.UP.rotated(-2.15 + k * 4.3 / 4) * Vector2(1, -1)
				b.lettering(str(k * 20), at + Vector3(way.x, way.y, 0) * (r - .0315) + Vector3(0, .004 if k in [0, 4] else 0., .0006), .030, .0125, print)
			b.lettering("MPH", at + Vector3(0, .0230, .0006), .022, .0062, hand)
			b.put(Basis.IDENTITY, at + Vector3(0, -.0400, 0))
			b.slab(Vector2(.048, .0135), .003, [b.bright, Vector2(0, 0), Vector2(.0010, .0014), ink, Vector2(.0018, .0008), Vector2(.0066, .0008)], 2)
			b.lettering("07426", Vector3(0, 0, .0013), .038, .0078, face)
			b.put()
			continue
		b.scale(at + Vector3.BACK * .0006, r - .004, 1.05, 9, 4, print, .0030)
		for k: int in [-1, 1]:
			b.lettering(["E", "F"][(k + 1) / 2] if i < 0 else ["C", "H"][(k + 1) / 2], at + Vector3(k * .0275, -.0030, .0006), .010, .0095, hand if (i < 0) == (k < 0) else print)
		b.lettering("FUEL" if i < 0 else "TEMP", at + Vector3(0, -.0240, .0006), .022, .0062, print)
		var way := Vector3.UP.rotated(Vector3.FORWARD, .55 if i < 0 else -.18)
		b.sweep(PackedVector3Array([at + Vector3.BACK * .004 - way * .010, at + Vector3.BACK * .004 + way * (r - .013)]), [hand, Vector2(0, 0), Vector2(.0024, .001), Vector2(.0009, r - .004),
				Vector2(0, r - .003)], 6, Vector2(1, .5), Vector3.RIGHT)
		b.turn(at, Vector3.BACK, [ink, Vector2(.0075, 0), Vector2(.0075, .0045), Vector2(.0055, .0065), Vector2(0, .0070)], 16)


# Ivory with a bright collar, and a hollow in its face.
func _knob(b: Hull, at: Vector3, r: float) -> void:
	b.turn(at, Vector3.BACK, [b.bright, Vector2(r * 1.45, 0), Vector2(r * 1.40, .0024), Vector2(r * 1.15, .0036), b.dark, Vector2(r * .62, .0036), Vector2(r * .62, .0070), _as(IVORY, .30),
			Vector2(r * .90, .0070), Vector2(r, .0095), Vector2(r, .0165), Vector2(r * .88, .0195), Vector2(r * .62, .0198), Vector2(0, .0178)], 24)


# The radio in the middle of the dash: a green window with a scale, two knobs and five ivory keys. The heater is under it.
func _radio(b: Hull) -> void:
	var ink := _as("201e27", .95)
	var ivory := _as(IVORY, .30)
	var at := Vector3(0, .882, -.5561)
	b.put(Basis.IDENTITY, at)
	b.slab(Vector2(.318, .102), .012, [b.bright, Vector2(0, -.010), Vector2(0, .0080), Vector2(.0012, .0112), Vector2(.0040, .0126), Vector2(.0066, .0112), ink, Vector2(.0074, .0080),
			Vector2(.0500, .0080)], 4, 1)
	b.put(Basis.IDENTITY, at + Vector3(0, .0175, 0))
	b.slab(Vector2(.186, .044), .006, [b.bright, Vector2(0, .0070), Vector2(.0004, .0118), Vector2(.0024, .0128), Vector2(.0040, .0112), _as("1d4a45", .50), Vector2(.0044, .0096), Vector2(.022, .0096)], 3)
	for i in 23:
		b.dash(Vector3((i - 11) * .0070, .0110 - (0. if i % 4 else .0014), .0102), Vector2(.0010, .0058 if i % 4 else .0086), _as(CREAM, .50))
	for i in 5:
		b.lettering(["55", "70", "90", "120", "160"][i], Vector3((i - 2) * .0330, -.0070, .0102), .017, .0080, _as(CREAM, .50))
	b.box(Vector3(.022, .0010, .0108), Vector3(.0018, .0310, .0012), _as(POINTER, .50))
	b.edge = .0016
	for i in 5:
		b.put(Basis(Vector3.RIGHT, .10), at + Vector3((i - 2) * .0372, -.0270, .0130))
		b.box(Vector3.ZERO, Vector3(.0340, .0200, .0140), ivory)
	b.edge = 0
	b.put()
	for side: int in [-1, 1]:
		_knob(b, at + Vector3(side * .1262, .006, .0080), .0140)
		b.lettering("VOL" if side < 0 else "TUNE", at + Vector3(side * .1262, -.0245, .0084), .024, .0060, _as(CREAM, .50))
	# The heater: three levers in slots, on a small panel that hangs under the dash.
	b.put(Basis(Vector3.RIGHT, -.12), Vector3(0, .7560, -.5560))
	b.slab(Vector2(.256, .070), .012, [b.bright, Vector2(0, -.050), Vector2(0, .0040), Vector2(.0012, .0066), Vector2(.0036, .0074), Vector2(.0056, .0062), ink, Vector2(.0060, .0046), Vector2(.0340, .0046)], 4, 1)
	for i in 3:
		var x: float = [-.030, .018, -.008][i]
		b.dash(Vector3(.012, (1 - i) * .0185, .0049), Vector2(.150, .0040), Color(0, 0, 0, .95))
		b.box(Vector3(.012 + x, (1 - i) * .0185, .0090), Vector3(.0030, .0030, .0110), b.bright)
		b.edge = .0014
		b.box(Vector3(.012 + x, (1 - i) * .0185, .0155), Vector3(.0165, .0105, .0055), ivory)
		b.edge = 0
		b.lettering(["AIR", "HEAT", "FAN"][i], Vector3(-.0920, (1 - i) * .0185, .0049), .028, .0070, _as(CREAM, .50))
	b.put()


# A round vent with four blades.
func _vent(b: Hull, x: float) -> void:
	b.put(Basis.IDENTITY, Vector3(x, .881, -.5561))
	b.turn(Vector3.ZERO, Vector3.BACK, [b.bright, Vector2(.0465, 0), Vector2(.0460, .0060), Vector2(.0435, .0100), Vector2(.0400, .0110), Vector2(.0370, .0090), b.dark, Vector2(.0362, .0060),
			Vector2(.0355, .0010), Vector2(0, .0010)], 36)
	for i in 5:
		var y := (i - 2) * .0135
		b.put(Basis(Vector3.RIGHT, .5), Vector3(x, .881 + y, -.5505))
		b.box(Vector3.ZERO, Vector3(sqrt(.0355 * .0355 - y * y) * 2, .0016, .0105), b.bright if i == 2 else _as("4a4650", .95))
	b.put()


# Its lid is of the same red enamel, with a gap round it and a bright catch.
func _glove_box(b: Hull) -> void:
	b.put(Basis.IDENTITY, Vector3(.418, .881, -.5561))
	b.slab(Vector2(.372, .092), .016, [b.dark, Vector2(-.0028, -.004), Vector2(-.0028, .0006), Vector2(.001, .0006), b.coat, Vector2(.0004, .0006), Vector2(.0012, .0042), Vector2(.0044, .0062), Vector2(.0100, .0072),
			Vector2(.0455, .0084)], 5, 3)
	b.slab(Vector2(.086, .0215), .0105, [b.bright, Vector2(0, .006), Vector2(0, .0130), Vector2(.0012, .0158), Vector2(.0040, .0176), Vector2(.0105, .0184)], 5)
	b.turn(Vector3(0, .0300, .0076), Vector3.BACK, [b.bright, Vector2(.0072, 0), Vector2(.0068, .0022), Vector2(.0040, .0030), Vector2(0, .0030)], 16)
	b.box(Vector3(0, .0300, .0108), Vector3(.0014, .0070, .0006), b.dark)
	b.put()


# The column behind the wheel, with the lever for the indicators and the key.
func _column(b: Hull) -> void:
	var ink := _as("201e27", .95)
	b.pipe(PackedVector3Array([Vector3(-.40, .790, -.584), Vector3(-.40, .836, -.450)]), .040, .034, ink, 24)
	b.pipe(Sheet.flow([Vector3(-.43, .835, -.462), Vector3(-.500, .862, -.448), Vector3(-.585, .892, -.430)], 4), .0045, .0040, b.bright, 10)
	b.ball(Vector3(-.592, .8945, -.4285), Vector3(.0170, .0110, .0110), _as(IVORY, .30), 14, 8)
	b.turn(Vector3(-.366, .822, -.505), Vector3(.75, .1, .66), [b.bright, Vector2(.0130, 0), Vector2(.0130, .0130), Vector2(.0105, .0155), b.dark, Vector2(.0060, .0150), Vector2(0, .0150)], 18)
	b.put(Basis(Vector3(.75, .1, .66).normalized().cross(Vector3.UP).normalized(), Vector3.UP, Vector3(.75, .1, .66).normalized()).orthonormalized(), Vector3(-.366, .822, -.505) + Vector3(.75, .1, .66).normalized() * .0290)
	b.edge = .0011
	b.box(Vector3(0, 0, .0045), Vector3(.0210, .0028, .0170), b.bright)
	b.edge = 0
	b.box(Vector3(0, 0, -.0070), Vector3(.0060, .0022, .0160), b.bright)
	b.put()


# The mirror between the sun visors.
func _mirror_inside(b: Hull) -> void:
	b.rod(Vector3(0, 1.396, -.560), Vector3(0, 1.312, -.594), .0070, b.bright, 12)
	b.turn(Vector3(0, 1.400, -.558), Vector3(0, -.92, -.37), [b.bright, Vector2(.0220, 0), Vector2(.0215, .0040), Vector2(.0150, .0075), Vector2(.0080, .0085)], 20)
	b.put(Basis.IDENTITY, Vector3(0, 1.292, -.592))
	b.slab(Vector2(.264, .074), .030, [b.bright, Vector2(.034, -.0190), Vector2(.022, -.0180), Vector2(.010, -.0130), Vector2(.002, -.0040), Vector2(0, .0060), Vector2(0, .0200), Vector2(.0014, .0242),
			Vector2(.0040, .0262), Vector2(.0062, .0252), Color(_tint("c4dbe2"), .05), Vector2(.0064, .0246), Vector2(.036, .0246)], 7, 1)
	b.put()


# Pedals with ribs in a bright edge, and the lever for the gears in its rubber boot.
func _pedals(b: Hull) -> void:
	for pedal: Array in [[Vector3(-.337, .463, -.577), Vector2(.058, .132)], [Vector3(-.514, .470, -.567), Vector2(.112, .067)]]:
		b.put(Basis(Vector3.RIGHT, -.27), pedal[0])
		b.slab(pedal[1] + Vector2(.008, .008), .013, [b.bright, Vector2(0, -.010), Vector2(0, .0085), Vector2(.0012, .0110), Vector2(.0034, .0118), b.rubber, Vector2(.0044, .0112), Vector2(.0052, .0125),
				Vector2(pedal[1].x * .5, .0125)], 3)
		for i in 5:
			b.box(Vector3(0, (i - 2) * pedal[1].y * .165, .0140), Vector3(pedal[1].x * .74, .0048, .0050), b.rubber)
	b.put(TO_SKY, Vector3(0, .540, .140))
	b.cushion(Vector3(.172, .370, .092), .030, _tint(TAN), 5)
	b.put()
	b.turn(Vector3(0, .538, -.108), Vector3(0, 1, .24), [b.bright, Vector2(.0590, -.008), Vector2(.0580, .0065), Vector2(.0550, .0085), Vector2(.0515, .0070), b.rubber, Vector2(.0500, .008), Vector2(.0480, .0135), Vector2(.0340, .016),
			Vector2(.0385, .0215), Vector2(.0380, .0255), Vector2(.0255, .0290), Vector2(.0300, .0350), Vector2(.0290, .0400), Vector2(.0170, .0440), Vector2(.0120, .0540)], 24)
	b.strut(Vector3(0, .575, -.099), Vector3(0, .700, -.069), .0075, b.bright, 14)
	b.turn(Vector3(0, .692, -.0708), Vector3(0, .9724, .2333), [b.bright, Vector2(.0125, 0), Vector2(.0125, .0040), _as(IVORY, .30), Vector2(.0140, .0050), Vector2(.0215, .0130), Vector2(.0258, .0240),
			Vector2(.0250, .0350), Vector2(.0195, .0440), Vector2(.0110, .0480), Vector2(0, .0490)], 24)


# ---------- glass ----------

# A pane between four corners, counterclockwise from outside.
func _pane(b: Sheet, a: Vector3, c: Vector3, d: Vector3, e: Vector3) -> void:
	b.face(a, c, d, Color(_tint("0c2a33"), 1.), e)


func _windows(parent: Node3D) -> void:
	var b := Body.new()
	for i in 2:
		var c := _corners(b, i, .012)
		_pane(b, c[0], c[1], c[2], c[3])
	b.put()
	for side: int in [-1, 1]:
		var out := Vector3(side, 1, 1)
		for pane: Array in [[.215, -.965, -.565, .215], [1.50, .295, .295, 1.09]]:
			var line := [Vector3(.810, .885, pane[0]) * out, Vector3(.810, .885, pane[1]) * out, Vector3(.805, 1.425, pane[2]) * out, Vector3(.805, 1.425, pane[3]) * out]
			if side < 0:
				line = [line[1], line[0], line[3], line[2]]
			_pane(b, line[0], line[1], line[2], line[3])
		for dx: float in [-.09, .09]:
			_lens(b, side, dx)
	var part := _finish(parent, "Glass", _glass, b)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# The glass of a head lamp: a dome with upright ribs in it.
func _lens(b: Body, side: int, dx: float) -> void:
	var first := b._points.size()
	b.put(TO_NOSE, LAMP * Vector3(side, 1, 1))
	var r := .0765
	var ribs := 27
	var rows: Array[PackedVector3Array] = []
	for k: float in [-1, -.94, -.78, -.45, 0, .45, .78, .94, 1]:
		var row := PackedVector3Array()
		for i in ribs + 1:
			var x := lerpf(-r, r, float(i) / ribs)
			var y := k * sqrt(maxf(r * r - x * x, .00001))
			var far := minf(Vector2(x, y).length() / r, 1)
			row.push_back(Vector3(dx + x, y, .0478 + .0200 * sqrt(1 - far * far) + (0. if i % 3 == 0 else .0016) * (1 - pow(far, 6))))
		rows.push_back(row)
	b.cover(rows, Color(_tint("cfe6ea"), .5))
	b.wrap(first)
	b.put()


# The wipers at rest, along the foot of the windscreen: two arms on their pins, and a blade on each.
func _wipers(parent: Node3D) -> void:
	var b: Body = _paints(Body.new())
	b.put(Basis(Vector3.RIGHT, SCREENS[0][1]) * Basis.IDENTITY, SCREENS[0][0])     # x to the right, y up the glass, -z out of it
	for i in 2:
		var pin := Vector3(-.672 + i * .737, -.338, -.004)
		var way := Vector3(cos(.055), sin(.055), 0)
		var off := Vector3(0, 0, -.017)
		b.turn(pin, Vector3.FORWARD, [b.bright, Vector2(.0145, -.006), Vector2(.0145, .0120), Vector2(.0120, .0170), Vector2(.0060, .0190), Vector2(0, .0192)], 16)
		var arm := PackedVector3Array([pin + off, pin + off + way * .16, pin + off * .9 + way * .36])
		b.sweep(arm, [b.bright, Vector2(0, 0), Vector2(.0072, .001), Vector2(.0056, .10), Vector2(.0036, .355), Vector2(0, .3595)], 8, Vector2(1, .5), Vector3.UP)
		var mid := pin + way * .385
		b.box(mid - way * .01 + Vector3(0, 0, -.0140), Vector3(.050, .0085, .0060), b.bright)
		b.strut(mid - way * .255 + Vector3(0, 0, -.0085), mid + way * .255 + Vector3(0, 0, -.0085), .0033, b.bright, 6)
		b.box(mid + Vector3(0, 0, -.0045), Vector3(.520, .0042, .0060), b.rubber)
	b.put()
	_arms = _finish(parent, "Wiper arms", _material, b)


# ---------- what turns ----------

func _controls(parent: Node3D) -> void:
	var ink := _as("201e27", .95)
	var hand := _as(POINTER, .50)
	var ivory := _as(IVORY, .30)
	var b := _paints(Body.new())
	b.sweep(PackedVector3Array([Vector3(0, -.016, 0), Vector3(0, .066, 0)]), [hand, Vector2(0, 0), Vector2(.0042, .002), Vector2(.0032, .016), Vector2(.0012, .078), Vector2(0, .082)], 6, Vector2(1, .5), Vector3.RIGHT)
	b.turn(Vector3.ZERO, Vector3.BACK, [ink, Vector2(.0115, -.006), Vector2(.0115, .0030), Vector2(.0100, .0050), b.bright, Vector2(.0085, .0052), Vector2(.0060, .0066), Vector2(0, .0070)], 20)
	needle = _finish(parent, "Speed", _inside, b)
	needle.position = Vector3(DIAL.x, DIAL.y, -.508)
	needle.rotation.z = 2.15
	var still := _paints(Body.new())
	still.turn(Vector3.ZERO, Vector3.BACK, [ink, Vector2(.030, -.105), Vector2(.034, -.040)], 28)
	var column := _finish(parent, "Column", _inside, still)
	b = _paints(Body.new())
	b.hoop(Vector3.ZERO, Vector3.BACK, .171, .0170, ivory, 56, 12)
	# Two pairs of bright spokes and one down, and the ring of the horn.
	for way: Vector3 in [Vector3(-1, -.12, 0).normalized(), Vector3(1, -.12, 0).normalized(), Vector3.DOWN]:
		var aside := way.cross(Vector3.BACK)
		for k: int in [-1, 1]:
			b.sweep(Sheet.flow([way * .040 + aside * k * .0060 + Vector3.BACK * .004, way * .105 + aside * k * .0085 + Vector3.FORWARD * .006, way * .162 + aside * k * .0125], 4),
					[b.bright, Vector2(.0052, 0), Vector2(.0046, .06), Vector2(.0056, .121)], 10, Vector2(1, .75), aside)
		b.sweep(PackedVector3Array([way * .150 + Vector3.FORWARD * .001, way * .163]), [ivory, Vector2(.0200, 0), Vector2(.0235, .006), Vector2(.0225, .013)], 12, Vector2(1, .55), aside)
	b.hoop(Vector3.BACK * .010, Vector3.BACK, .1030, .0036, b.bright, 56, 8)
	b.turn(Vector3.ZERO, Vector3.BACK, [ink, Vector2(.034, -.040), Vector2(.052, -.026), Vector2(.0580, -.012), ivory, Vector2(.0610, -.0100), Vector2(.0640, .0000), Vector2(.0620, .0120), Vector2(.0550, .0210),
			Vector2(.0480, .0248), b.bright, Vector2(.0470, .0250), Vector2(.0455, .0290), Vector2(.0425, .0310), Vector2(.0390, .0300), Vector2(.0375, .0278), b.coat, Vector2(.0370, .0278), Vector2(.0280, .0312),
			Vector2(.0150, .0332), Vector2(0, .0338)], 40)
	_sparrow(b, Vector3(0, .001, .0350), .046)
	steering = _finish(parent, "Steering", _inside, b)
	for part: Node3D in [column, steering]:
		part.position = Vector3(-.4, .87, -.35)
		part.rotation.x = -.33


# Its outside towards +x: a tyre with cuts across its shoulders and a white wall, and a red steel wheel under a bright cover.
func _wheel_mesh(side: int) -> ArrayMesh:
	var b := _paints(Body.new())
	var tyre := _as("2a2830", .80)
	var groove := _as("0d0c11", .95)
	b.put(Basis(Vector3.UP, 0. if side > 0 else PI))
	b.turn(Vector3.ZERO, Vector3.RIGHT, [groove, Vector2(0, -.085), Vector2(.262, -.0890), tyre, Vector2(.2700, -.0955), Vector2(.3000, -.0900), Vector2(.3165, -.0780), Vector2(.3165, -.0520)], 28)
	_tread(b, tyre, groove)
	b.turn(Vector3.ZERO, Vector3.RIGHT, [tyre, Vector2(.3000, .0900), Vector2(.2860, .0958), Vector2(.2670, .0994), Vector2(.2620, .1022), Vector2(.2550, .1012), Vector2(.2360, .1022),
			_as(CREAM, .80), Vector2(.2310, .1046), Vector2(.2120, .1062), Vector2(.1900, .1040), b.bright, Vector2(.1885, .1110), Vector2(.1850, .1146),
			Vector2(.1800, .1150), Vector2(.1755, .1118), Vector2(.1690, .0990), b.coat, Vector2(.1685, .0985), Vector2(.1650, .0830), Vector2(.1560, .0810)], 48)
	# The steel wheel: a red dish with eight round holes. Each has a rolled edge, and it is dark behind them.
	b.turn(Vector3.ZERO, Vector3.RIGHT, [groove, Vector2(.1600, .0560), Vector2(0, .0560)], 32)
	_dish(b)
	b.turn(Vector3.ZERO, Vector3.RIGHT, [b.bright, Vector2(.0960, .0880), Vector2(.0958, .0935), Vector2(.0940, .0975), Vector2(.0900, .0992), Vector2(.0860, .0985), Vector2(.0830, .0990), Vector2(.0760, .1060), Vector2(.0620, .1140),
			Vector2(.0440, .1190), Vector2(.0380, .1196), b.dark, Vector2(.0370, .1196), Vector2(.0362, .1180), b.coat, Vector2(.0358, .1180), Vector2(.0340, .1210), Vector2(.0220, .1240), Vector2(0, .1250)], 28)
	return b.mesh_with(null)


# The tread: three grooves round it, and in the outer shoulder a cut every ten degrees that is as deep as a finger nail.
func _tread(b: Hull, tyre: Color, groove: Color) -> void:
	b.turn(Vector3.ZERO, Vector3.RIGHT, [tyre, Vector2(.3160, -.0520), Vector2(.3220, -.0390), groove, Vector2(.3140, -.0365), Vector2(.3140, -.0315), tyre, Vector2(.3215, -.0295),
			Vector2(.3222, -.0040), groove, Vector2(.3145, -.0020), Vector2(.3145, .0020), tyre, Vector2(.3218, .0035), Vector2(.3222, .0290),
			groove, Vector2(.3140, .0315), Vector2(.3140, .0365), tyre, Vector2(.3215, .0385), Vector2(.3220, .0490), Vector2(.3160, .0520)], 40)
	const COUNT := 36
	# From the groove to the wall.
	var rows: Array[PackedVector3Array] = []
	var shades := PackedColorArray()
	for level: Array in [[.3165, .0500, 0.], [.3215, .0515, .0072], [.3140, .0830, .0072], [.3000, .0900, 0.]]:
		var row := PackedVector3Array()
		for k in COUNT * 4 + 1:
			var into: int = k % 4
			var angle: float = TAU / COUNT * (k / 4 + [0., .10, .20, .30][into])
			var r: float = level[0] - (level[2] if into in [1, 2] else 0.)
			row.push_back(Vector3(level[1], cos(angle) * r, sin(angle) * r))
			shades.push_back(groove if into in [1, 2] and level[2] > 0 else tyre)
		rows.push_back(row)
	var first := b._colors.size()
	b.cover(rows, tyre)
	for i in shades.size():
		b._colors[first + i] = shades[i]


# A round plate about x with eight holes. Rings of points follow the plate's rim, the holes and its middle.
func _dish(b: Hull) -> void:
	const HOLES := 8
	const STEPS := 16            # points round a hole. The corners of a field are among them
	for i in HOLES:
		var hub := Basis(Vector3.RIGHT, i * TAU / HOLES)
		var rings: Array[PackedVector3Array] = []
		var ring := PackedVector3Array()
		# The field of one hole: a piece of the plate, from its inner edge to its outer one.
		var outline := PackedVector2Array()
		for k in STEPS:
			var a := TAU * k / STEPS
			var d := Vector2.from_angle(a)
			var half := PI / HOLES
			# Points of the hole's circle are pushed out to the edge of the field.
			var side := clampf(d.x * 1.45, -1, 1)
			var up := clampf(d.y * 1.45, -1, 1)
			var r := lerpf(.0930, .1575, up * .5 + .5)
			outline.push_back(Vector2(sin(side * half), cos(side * half)) * r)
		for p in outline:
			ring.push_back(hub * Vector3(_depth(p.length()), p.y, -p.x))
		rings.push_back(ring)
		for step: Array in [[.0245, .0010], [.0225, .0022], [.0205, .0012], [.0195, -.0040], [.0195, -.0150]]:
			ring = PackedVector3Array()
			for k in STEPS:
				var q: Vector2 = Vector2(0, .1290) + Vector2.from_angle(TAU * k / STEPS) * step[0]
				ring.push_back(hub * Vector3(_depth(q.length()) + step[1], q.y, -q.x))
			rings.push_back(ring)
		var tints := PackedColorArray()
		for k in rings.size():
			tints.push_back(b.coat if k < 5 else b.dark)
		b.skin(rings, tints)


# How far out the steel wheel stands at this radius.
func _depth(r: float) -> float:
	return .0885 - .0085 * smoothstep(.100, .158, r) + .004 * sin(clampf((r - .093) / .065, 0, 1) * PI)


func _wheel(parent: Node3D, side: int, z: float) -> void:
	super(parent, side, z)
	(wheels[-1].get_child(0) as MeshInstance3D).material_override = _tyres
