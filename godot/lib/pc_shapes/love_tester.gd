# The case of the love tester at Moe's, for the PC: enamel and brass in the round shapes of an old fairground machine.
# Everything is drawn in the frame of behaviours/love_tester.gd, which makes all that shines on it.
const Drawn := preload("res://lib/pc_shapes/drawn.gd")
const Pool := preload("res://lib/pc_shapes/poolroom.gd")          # the pool table stands in the same room, so they share a paint
const Tester := preload("res://behaviours/love_tester.gd")
const LACQUER := Color("#a32f42")
const CLOTH := Color("#4a1626")
const BRASS := Tester.BRASS
const INK := Tester.INK
const NAVY := Tester.NAVY
const BONE := Tester.BONE


static func draw(tester: Node3D, box: MeshInstance3D) -> void:
	for other: String in ["foot", "shelf", "head", "cap"]:        # still solid to the hands
		(box.get_parent().get_node("love tester " + other) as MeshInstance3D).hide()
	tester.get_node("love tester fittings").free()
	var d := Drawn.new()
	d.frame.origin = Tester.FLOOR
	d.made = {LACQUER: "enamel", BRASS: "brass", INK: "painted_metal", NAVY: "dull_plastic", CLOTH: "velvet"}
	_case(d)
	_front(d)
	_speaker(d)
	Pool._wear(box, d)
	d = Drawn.new()
	d.made = {BONE: "ivory", BRASS: "brass"}
	_handle(d)
	tester.grip.set_meta("no_batch", true)
	Pool._wear(tester.grip, d)
	var shine := OmniLight3D.new()                                # what the lamps throw on the hand and the face before them
	shine.position = Vector3(0, 1.30, .62)
	shine.omni_range = 1.5
	shine.omni_attenuation = 1.4
	shine.shadow_enabled = false
	shine.light_specular = .3
	shine.visible = false
	tester.add_child(shine)
	tester.shine = shine


static func _case(d: Drawn) -> void:
	var up := Vector3.UP
	var out := Vector3.BACK
	# The lower box on its plinth, with three brass bands round it.
	var layers := [INK, [0.0, Vector2(.530, .450), .040], [.004, Vector2(.540, .460), .045], [.086, Vector2(.540, .460), .045], [.092, Vector2(.530, .450), .040],
			LACQUER, [.092, Vector2(.580, .480), .044], [.096, Vector2(.592, .492), .048], [.102, Vector2(.600, .500), .050]]
	for y: float in [.150, .176, .202]:
		layers.append_array([[y, Vector2(.600, .500), .050], BRASS, [y, Vector2(.600, .500), .050], [y + .002, Vector2(.608, .508), .054],
				[y + .005, Vector2(.611, .511), .055], [y + .011, Vector2(.611, .511), .055], [y + .014, Vector2(.608, .508), .054],
				[y + .016, Vector2(.600, .500), .050], LACQUER, [y + .016, Vector2(.600, .500), .050]])
	layers.append_array([[.826, Vector2(.600, .500), .050], [.838, Vector2(.580, .480), .044]])
	d.body(Vector3(0, 0, .25), up, out, layers, 6)
	# The shelf you lean on.
	d.body(Vector3(0, 0, .28), up, out, [BRASS, [.838, Vector2(.612, .532), .056], [.842, Vector2(.624, .544), .062], [.850, Vector2(.628, .548), .064],
			[.854, Vector2(.628, .548), .064], LACQUER, [.854, Vector2(.634, .554), .066], [.858, Vector2(.640, .560), .070], [.886, Vector2(.640, .560), .070],
			[.894, Vector2(.634, .554), .067], [.899, Vector2(.622, .542), .060], [.900, Vector2(.606, .526), .052]], 6)
	# The head, with a brass reed down both of its corners.
	d.body(Vector3(0, 0, .155), up, out, [LACQUER, [.898, Vector2(.540, .310), .034], [1.832, Vector2(.540, .310), .034]], 6)
	for side: float in [-1, 1]:
		for reed: Vector2 in [Vector2(.2635, .3030), Vector2(.2520, .3115)]:
			d.strut(Vector3(side * reed.x, .898, reed.y), Vector3(side * reed.x, 1.832, reed.y), .0062, BRASS, 12)
	# The roof steps out over it.
	d.body(Vector3(0, 0, .18), up, out, [BRASS, [1.826, Vector2(.556, .330), .040], [1.830, Vector2(.568, .342), .046], [1.840, Vector2(.568, .342), .046],
			[1.844, Vector2(.560, .334), .042], LACQUER, [1.844, Vector2(.600, .348), .050], [1.848, Vector2(.614, .358), .056], [1.853, Vector2(.620, .360), .058],
			[1.876, Vector2(.620, .360), .058], [1.886, Vector2(.612, .352), .054], [1.893, Vector2(.590, .330), .046], [1.898, Vector2(.540, .280), .034]], 6)
	d.turn(Vector3(0, 1.896, Tester.BEACON.z), up, [BRASS, Vector2(.076, 0), Vector2(.078, .003), Vector2(.078, .009), Vector2(.074, .013), Vector2(.064, .015),
			Vector2(.061, .018), Vector2(.061, .026), Vector2(.058, .029), Vector2(.050, .029)], 28)


# A brass frame round a plate that lies deeper. Its back is open.
static func _frame(d: Drawn, at: Vector3, size: Vector2, plate: Color) -> void:
	Pool._tray(d, at, [BRASS, [-.003, size, .024], [.008, size, .024], [.0115, size - Vector2.ONE * .004, .022], [.0125, size - Vector2.ONE * .009, .020],
			[.0110, size - Vector2.ONE * .015, .017], [.0060, size - Vector2.ONE * .018, .016], plate, [.0060, size - Vector2.ONE * .018, .016]], 5, true)


static func _front(d: Drawn) -> void:
	_frame(d, Vector3(0, 1.275, .310), Vector2(.496, .541), NAVY)
	_frame(d, Vector3(0, Tester.MARQUEE.y, .310), Vector2(.496, .251), INK)
	for row in Tester.VERDICTS.size():                            # a collar round every bulb
		d.turn(Tester.ROW + Vector3(Tester.BULB, Tester.PITCH * row, -.006), Vector3.BACK, [BRASS, Vector2(.0285, 0), Vector2(.0285, .0060), Vector2(.0272, .0084),
				Vector2(.0248, .0092), Vector2(.0226, .0084), Vector2(.0214, .0060)], 20)
	for y: float in [1.275 - .2925, 1.5575, MARQUEE_TOP]:         # screws that hold the glass
		for side: float in [-1, 1]:
			d.turn(Vector3(side * .215, y, .310), Vector3.BACK, [BRASS, Vector2(.0052, 0), Vector2(.0048, .0014), Vector2(.0026, .0026), Vector2(0, .0029)], 10)
	d.turn(Vector3(0, .899, Tester.HANDLE.z), Vector3.UP, [BRASS, Vector2(.0440, 0), Vector2(.0450, .0025), Vector2(.0430, .0060), Vector2(.0330, .0085),
			Vector2(.0285, .0120), Vector2(.0270, .0180), Vector2(.0265, .0300), Vector2(.0280, .0330), Vector2(.0280, .0380), Vector2(.0262, .0402),
			Vector2(.0215, .0402), INK, Vector2(.0205, .0390), Vector2(.0205, .0260)], 28)
	var before := d.frame
	d.frame *= Tester.STRIP
	Pool._tray(d, Vector3.ZERO, [BRASS, [-.042, Vector2(.376, .056), .007], [-.0010, Vector2(.376, .056), .007], [.0022, Vector2(.373, .053), .006],
			[.0030, Vector2(.369, .049), .005], [.0022, Vector2(.363, .043), .004], [-.0004, Vector2(.361, .041), .004], INK, [-.0004, Vector2(.361, .041), .004]], 4, true)
	d.frame = before


const MARQUEE_TOP := 1.8265


# It talks through its heart: cloth behind brass hoops.
static func _speaker(d: Drawn) -> void:
	var before := d.frame
	d.frame = d.frame.translated_local(Tester.SPEAKER + Vector3.BACK * -.001)
	var layers := [BRASS, Vector2(0, 0), Vector2(0, .008), Vector2(.012, .0125), Vector2(.030, .0140), Vector2(.050, .0125), Vector2(.062, .0060)]
	for k in 4:
		var at := .062 + .21 * k
		layers.append_array([CLOTH, Vector2(at, .0040), Vector2(at + .17, .0050), BRASS, Vector2(at + .17, .0050), Vector2(at + .178, .0085),
				Vector2(at + .190, .0096), Vector2(at + .202, .0085), Vector2(at + .21, .0040)])
	layers.append_array([CLOTH, Vector2(.902, .0040), Vector2(1, .0050)])
	d.raise(Tester.heart(.30), Vector2.ZERO, layers)
	d.frame = before


# Turned from bone, with grooves for the fingers and a brass knob on top.
static func _handle(d: Drawn) -> void:
	var line := [BONE, Vector2(.0165, -.016), Vector2(.0165, .012), Vector2(.0200, .0145)]
	for k in 9:
		var y := .0165 + .0110 * k
		line.append_array([Vector2(.0208, y), Vector2(.0214, y + .0025), Vector2(.0214, y + .0060), Vector2(.0208, y + .0085), Vector2(.0194, y + .0097)])
	line.append_array([Vector2(.0195, .1160), BRASS, Vector2(.0195, .1160), Vector2(.0222, .1175), Vector2(.0228, .1200), Vector2(.0222, .1225), Vector2(.0150, .1240),
			Vector2(.0140, .1260), Vector2(.0172, .1290), Vector2(.0192, .1335), Vector2(.0195, .1385), Vector2(.0180, .1435), Vector2(.0140, .1475),
			Vector2(.0075, .1498), Vector2(0, .1505)])
	d.turn(Vector3.ZERO, Vector3.UP, line, 24)
