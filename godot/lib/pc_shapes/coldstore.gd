# The fridge from inside and what stands in it, drawn for the PC.
#
# Everything is drawn as you see it: x to the right, y up, z towards you. The cabinet looks west. Its doors look east while
# they are shut, so their inner side has a view of its own.
const Drawn := preload("res://lib/pc_shapes/drawn.gd")
const VIEW := Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)
const DOOR_VIEW := Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
const STANDING := Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP)   # z is up here: for things drawn from foot to top
const ROUND := .04                          # the corners of an opening
const LINING := Color("e9f2f1")
const TRIM := Color("b8dbe6")
const CHROME := Color("ccd3d8")
const SEAL := Color("8e9c9a")
const DARK := Color(.34, .40, .43)          # an opening in the lining, times its paint
const CLEAR := Color(.66, .87, .96, .28)
const CLEAR_EDGE := Color(.80, .94, .98, .70)
const LEAF := Color("5aa93c")
const BERRY := Color("d8323c")
const SEED := Color("f9d98a")
const SPECKS := Color("3a3f4a")

static var _own: StandardMaterial3D         # copies of the shared paints: the house darkens them with the lamps of the kitchen
static var _clear: StandardMaterial3D


# The front of the cabinet: one pressed sheet with a round-cornered hole for each compartment. openings: [low, high] corners.
static func front(part: MeshInstance3D, x: float, sheet: AABB, openings: Array) -> void:
	var d := Drawn.new()
	d.frame = Transform3D(VIEW, Vector3(x, 0, 0) - part.global_position)
	var foot := sheet.position.y
	for i in openings.size():
		var low: Vector3 = openings[i][0]
		var high: Vector3 = openings[i][1]
		var top: float = (high.y + openings[i + 1][0].y) * .5 if i + 1 < openings.size() else sheet.end.y
		var around := Vector2(sheet.get_center().z, (foot + top) * .5)
		var middle := Vector2(low.z + high.z, low.y + high.y) * .5
		var hole := Vector2(high.z - low.z, high.y - low.y) + Vector2.ONE * .008
		var rings: Array[PackedVector3Array] = []
		for z: float in [-.004, 0.0]:
			rings.push_back(_ring(around, Vector2(sheet.size.z, top - foot), .0006, z))
		for z: float in [0.0, -.014]:
			rings.push_back(_ring(middle, hole, ROUND + .004, z))
		d.skin(rings, PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]))
		foot = top
	d.dress(part, "enamel")


# The lining of a compartment is pressed from one sheet: a lip that rolls over the front, round corners, and ribs in the side
# walls that carry the shelves. The cold air comes out of a panel at the back. tops: heights of the floor and of the shelves,
# from the middle. cooler: the lower compartment, or else the freezer.
static func lining(part: MeshInstance3D, size: Vector3, tops: Array, cooler: bool) -> void:
	var paint: StandardMaterial3D = part.material_override
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	var wall := Color.WHITE
	if not cooler:                                 # rime makes it paler than its paint, and is white itself
		wall = Color(.84, .90, .94)
		paint.albedo_color = Color(1.02, 1.08, 1.10)
	var d := Drawn.new()
	var view := Transform3D(VIEW, Vector3(-size.x * .5, 0, 0))
	var back := -size.x
	d.frame = view
	_pressed(d, Vector2.ZERO, Vector2(size.z, size.y), ROUND, [wall] + _soft([Vector2(-.0125, -.0012), Vector2(-.0125, .0034),
			Vector2(0, .0034), Vector2(0, back), Vector2(.1, back)], [.0018, .0095, .036]), 9)
	var long := size.x - .11
	var pitch: float = (tops[2] - tops[1]) / 3.0 if cooler else .118
	for side: float in [-1.0, 1.0]:
		for k in range(0, 5) if cooler else range(-1, 2):
			d.frame = view * Transform3D(Basis(Vector3(0, side, 0), Vector3.FORWARD, Vector3(-side, 0, 0)),
					Vector3(side * size.z * .5, tops[1] + pitch * k - .0245, -.055 - long * .5))
			_pressed(d, Vector2.ZERO, Vector2(.019, long), .0072, [wall, Vector2(-.0026, -.0012), Vector2(-.0008, .0010), Vector2(.0008, .0032),
					Vector2(.0030, .0056), Vector2(.0060, .0068), Vector2(.0086, .0070)], 4)
	d.frame = view
	var panel := Vector2(.34, .27 if cooler else .17)
	var middle := Vector2(0, .025 if cooler else .115)
	_pressed(d, middle, panel, .03, [wall] + _soft([Vector2(-.004, back - .0005), Vector2(.003, back + .010), Vector2(.05, back + .010)], .006))
	for k in 9:
		_slot(d, middle + Vector2((k - 4) * .026, panel.y * .5 - .05), Vector2(.010, .046), back + .010, wall)
	if not cooler:
		_rime(d, Vector2(size.z, size.y), back)
	d.dress(part, "plastic" if cooler else "dull_plastic")


# Rime grows where the back of the freezer meets the other walls, most of all on its floor: a thick soft crust with a wavy edge.
static func _rime(d: Drawn, size: Vector2, back: float) -> void:
	var line := _around(size, .034, 24)
	var inner := size * .5 - Vector2.ONE * .09
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for k in 12:
		rings.push_back(PackedVector3Array())
		tints.push_back(Color.WHITE)
	for i in line.size():
		var a := TAU * i / line.size()
		var p := line[i]
		var low := clampf(.5 - p.y / size.y, 0.0, 1.0)            # 1 on the floor
		# how far it reaches on the back and on the other wall, and how thick it is
		var up := lerpf(.037, .064, low) + (.008 * sin(5.0 * a + .5) + .006 * sin(11.0 * a + 2.1)) * lerpf(.4, 1.0, low)
		var out := lerpf(.046, .084, low) + .010 * sin(6.0 * a + 1.9) + .006 * sin(13.0 * a)
		var thick := lerpf(.0115, .0165, low) * (1.0 + .18 * sin(9.0 * a + 1.0))
		var hollow := .33 * up
		var path: Array[Vector2] = [Vector2(0, out), Vector2(thick * .55, out * .975), Vector2(thick * .88, out * .90), Vector2(thick, out * .78)]
		for k in 4:
			path.push_back(Vector2.ONE * (thick + hollow) - Vector2.from_angle(PI * k / 6.0) * hollow)
		path.append_array([Vector2(up * .78, thick), Vector2(up * .90, thick * .88), Vector2(up * .975, thick * .55), Vector2(up, 0)] as Array[Vector2])
		for k in 12:
			var at := p + p.direction_to(p.clamp(-inner, inner)) * path[k].x
			rings[k].push_back(Vector3(at.x, at.y, back + path[k].y))
	d.skin(rings, tints)


# A pane of glass in a frame. The front edge is a round bar with a bright line in it. `runners`: drawers hang below.
static func shelf(part: MeshInstance3D, size: Vector3, runners := false) -> void:
	var d := Drawn.new()
	d.made = {TRIM: "plastic", CHROME: "chrome"}
	d.frame = Transform3D(VIEW, Vector3.ZERO)
	var x := size.z * .5
	var z := size.x * .5
	_bar(d, Vector3(.001 - x, -.0025, z - .009), Vector3(x - .001, -.0025, z - .009), Vector3.UP, Vector2(.018, .022), .008, TRIM, 5)
	_bar(d, Vector3(.018 - x, -.0030, z - .0013), Vector3(x - .018, -.0030, z - .0013), Vector3.UP, Vector2(.0050, .0056), .0022, CHROME)
	_bar(d, Vector3(.001 - x, .0035, .012 - z), Vector3(x - .001, .0035, .012 - z), Vector3.UP, Vector2(.012, .022), .005, TRIM, 2)
	for side: float in [-1.0, 1.0]:
		_bar(d, Vector3(side * (x - .0065), -.0005, .012 - z), Vector3(side * (x - .0065), -.0005, z - .009), Vector3.UP, Vector2(.013, .016), .004, TRIM, 2)
	if runners:
		_bar(d, Vector3(0, -.0195, .03 - z), Vector3(0, -.0195, z - .16), Vector3.UP, Vector2(.010, .026), .003, TRIM, 2)
		for at: float in [.008 - x, 0.0, x - .008]:       # the rims of the drawers slide on these feet
			_bar(d, Vector3(at, -.0335, .03 - z), Vector3(at, -.0335, z - .157), Vector3.UP, Vector2(.016 if at else .032, .006), .0025, TRIM, 2)
	_wear(d, part)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF     # or its thin bars draw lines on all that lies below
	var pane := Drawn.new()
	pane.frame = d.frame
	pane.box(Vector3(0, .0046, -.001), Vector3(size.z - .016, .0054, size.x - .022), CLEAR)
	_see_through(part, pane)


# Two clear drawers side by side, each with a rolled rim and a bar to pull it by. They stand in the middle of this box.
static func crisper(part: Node3D, size: Vector3) -> void:
	var d := Drawn.new()
	d.frame = Transform3D(STANDING, Vector3(0, -size.y * .5, 0))
	var bars := Drawn.new()
	bars.made = {TRIM: "plastic", CHROME: "chrome"}
	bars.frame = d.frame
	var wide := size.z * .5 - .034
	var high := size.y
	var middle := wide * .5 - .0006
	for side: float in [-1.0, 1.0]:
		var x := side * size.z * .25
		var walls: Array = [CLEAR]
		walls.append_array(_soft([Vector2(middle, 0), Vector2(.012, 0), Vector2(0, high - .014)], .016))
		walls.push_back(CLEAR_EDGE)
		walls.append_array(_soft([Vector2(0, high - .014), Vector2(-.009, high - .012), Vector2(-.009, high), Vector2(.003, high),
				Vector2(.0032, high - .012)], [.003, .004, .003]).slice(1))
		walls.push_back(CLEAR)
		walls.append_array(_soft([Vector2(.0032, high - .012), Vector2(.015, .003), Vector2(middle, .003)], .013).slice(1))
		_pressed(d, Vector2(x, 0), Vector2(wide, size.x), .034, walls, 6, false)
		var front := -size.x * .5 - .015
		_bar(bars, Vector3(x - wide * .5 + .02, front, high - .010), Vector3(x + wide * .5 - .02, front, high - .010), Vector3.BACK, Vector2(.018, .026), .008, TRIM, 4)
		_bar(bars, Vector3(x - wide * .5 + .034, front - .0077, high - .010), Vector3(x + wide * .5 - .034, front - .0077, high - .010), Vector3.BACK,
				Vector2(.0050, .0056), .0022, CHROME)
	_see_through(part, d)
	var handles := MeshInstance3D.new()
	part.add_child(handles)
	_wear(bars, handles)
	handles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# The lamp under the ceiling: a housing with the button that the shut door pushes in, and a milky cover. While the bulb is
# lit, a bright cover lies over the milky one.
static func lamp(part: MeshInstance3D, bulb: Node3D) -> void:
	var d := Drawn.new()
	d.made = {LINING: "plastic", TRIM: "plastic"}
	d.frame = Transform3D(Basis(Vector3.BACK, Vector3.LEFT, Vector3.DOWN), Vector3.ZERO)     # z hangs down, y looks out
	_pressed(d, Vector2.ZERO, Vector2(.32, .096), .030, [LINING] + _soft([Vector2(-.002, -.001), Vector2(.003, .026), Vector2(.045, .026)], .010))
	_pressed(d, Vector2.ZERO, Vector2(.224, .078), .016, [TRIM, Vector2(0, .025), Vector2(.0004, .0275), Vector2(.0016, .0288), Vector2(.0052, .0288),
			Vector2(.0064, .0275), Vector2(.0068, .025)], 4, false)
	_pressed(d, Vector2.ZERO, Vector2(.200, .058), .020, [TRIM] + _soft([Vector2(0, .024), Vector2(.001, .040), Vector2(.028, .040)], .010))
	d.turn(Vector3(-.128, .044, .013), Vector3.UP, [TRIM, Vector2(.0095, 0), Vector2(.0095, .0045), Vector2(.0085, .0055), Vector2(.0068, .0055), LINING,
			Vector2(.0062, .0045), Vector2(.0062, .0115), Vector2(.0052, .0132), Vector2(.0030, .0142), Vector2(0, .0144)], 18)
	_wear(d, part)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF     # the bulb is in it
	var glow := Drawn.new()
	glow.frame = d.frame
	var layers: Array = []
	for k in 44:                                   # eleven ribs run across it
		var rib: float = (float(k / 4) + [.06, .30, .70, .94][k % 4]) / 11.0
		var from_end := minf(rib, 1.0 - rib) * .204
		var less := .012 - sqrt(.000144 - pow(maxf(.012 - from_end, 0.0), 2.0)) - (.0011 if k % 4 in [1, 2] else 0.0)
		layers.push_back([Color(1, .66, .28), Color(1, .85, .52), Color(1, .96, .80), Color(1, .85, .52)][k % 4])
		layers.push_back([rib * .204, Vector2(.062, .036) - Vector2.ONE * 2.0 * less, .012 - less * .9])
	glow.body(Vector3(-.102, 0, .024), Vector3.RIGHT, Vector3.BACK, layers, 2)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.albedo_color = Color(1.25, 1.25, 1.25)
	var lit := MeshInstance3D.new()
	lit.mesh = glow.mesh_with(paint)
	lit.set_meta("no_ink", true)
	lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bulb.add_child(lit)
	lit.global_transform = part.global_transform


# The inner side of a door: the rubber seal with its folds, a lining with a raised border, and shelves in it. x: the back of
# the door. hollow: the compartment behind it, as the door sees it. The shelves leave room for what stands in there.
static func door(part: MeshInstance3D, x: float, hollow: AABB, cooler: bool) -> void:
	# height of the floor, how deep it is, height of the rail
	var shelves := [[-.399, .052, -.245], [-.104, .038, -.004], [.128, .110, .251]] if cooler else [[-.213, .085, -.104], [.047, .070, .137]]
	var d := Drawn.new()
	var fold := SEAL.darkened(.45)
	d.made = {SEAL: "rubber", LINING: "plastic", TRIM: "plastic", CHROME: "chrome"}
	d.frame = Transform3D(DOOR_VIEW, Vector3(x, 0, 0))
	var opening := Rect2(-hollow.end.z, hollow.position.y, hollow.size.z, hollow.size.y)
	var leaf := opening.grow_individual(.035, .035, .040, .035)
	_pressed(d, leaf.get_center(), leaf.size - Vector2.ONE * .010, .036, [SEAL, Vector2(.0024, -.0005), Vector2(.0006, .0014), Vector2(0, .0040),
			Vector2(.0007, .0066), Vector2(.0026, .0085), Vector2(.0050, .0091), Vector2(.0074, .0084), Vector2(.0090, .0064), Vector2(.0095, .0040), fold,
			Vector2(.0100, .0022), Vector2(.0116, .0022), SEAL, Vector2(.0121, .0040), Vector2(.0132, .0056), Vector2(.0150, .0062), Vector2(.0168, .0054),
			Vector2(.0178, .0034), Vector2(.0183, -.0005)], 8, false)
	_pressed(d, leaf.get_center(), leaf.size - Vector2.ONE * .043, .020, [LINING, Vector2(0, 0), Vector2(.0006, .0014), Vector2(.0040, .0014)])
	var middle := opening.get_center()
	var size := opening.size - Vector2.ONE * .026
	_pressed(d, middle, size, .045, [LINING] + _soft([Vector2(-.002, .0010), Vector2(.0035, .0205), Vector2(.0225, .0205),
			Vector2(.0285, .0065), Vector2(.06, .0065)], [.007, .006, .005]), 9)
	var left := middle.x - size.x * .5 + .029
	var right := middle.x + size.x * .5 - .029
	for step: Array in shelves:
		var foot: float = step[0]
		var deep: float = step[1]
		var rail: float = step[2]
		_bar(d, Vector3(left, foot - .006, .003 + deep * .5), Vector3(right, foot - .006, .003 + deep * .5), Vector3.UP, Vector2(deep, .012), .005, LINING, 2)
		_bar(d, Vector3(left, foot + .003, deep - .002), Vector3(right, foot + .003, deep - .002), Vector3.UP, Vector2(.010, .018), .0045, LINING)
		var side := Vector2(deep + .012, rail + .032 - foot)
		var r := minf(.030, side.x * .45)
		for end: float in [left, right]:
			d.body(Vector3(end - .006, foot - .012 + side.y * .5, deep * .5), Vector3.RIGHT, Vector3.UP, [LINING, [0.0, side - Vector2.ONE * .007, r - .0035],
					[.001, side - Vector2.ONE * .002, r - .001], [.003, side, r], [.009, side, r], [.011, side - Vector2.ONE * .002, r - .001],
					[.012, side - Vector2.ONE * .007, r - .0035]], 4)
		_bar(d, Vector3(left, rail, deep - .003), Vector3(right, rail, deep - .003), Vector3.UP, Vector2(.008, .028), .0035, TRIM)
		_bar(d, Vector3(left + .012, rail, deep - .0003), Vector3(right - .012, rail, deep - .0003), Vector3.UP, Vector2(.0050, .0056), .0022, CHROME)
	if cooler:
		d.frame = d.frame * Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(right - .147, shelves[2][0], .055))
		_egg_rack(d)
	_wear(d, part)


# One sheet with a cup for each of ten eggs. The rim of a cup is rolled, and its floor lies in the dark.
static func _egg_rack(d: Drawn) -> void:
	var cell := Vector2(.0505, .0425)
	for i in 10:
		var at := (Vector2(i % 5, i / 5) - Vector2(2.0, .5)) * cell
		var rings: Array[PackedVector3Array] = [_ring(at, cell, .0001, .015, 4)]
		for p: Vector2 in [Vector2(.0202, .0150), Vector2(.0191, .0162), Vector2(.0177, .0150), Vector2(.0150, .0040), Vector2(0, .0040)]:
			var ring := PackedVector3Array()
			for k in 20:
				var out := at + Vector2.from_angle(TAU * (k + .5) / 20.0 - PI * .5) * p.x
				ring.push_back(Vector3(out.x, out.y, p.y))
			rings.push_back(ring)
		d.skin(rings, PackedColorArray([TRIM, TRIM, TRIM, TRIM, TRIM.darkened(.16), TRIM.darkened(.42)]))
	_pressed(d, Vector2.ZERO, cell * Vector2(5, 2) + Vector2.ONE * .007, .008, [TRIM, Vector2(0, -.001), Vector2(0, .0145), Vector2(.0010, .0162),
			Vector2(.0024, .0162), Vector2(.0035, .0148)], 3, false)


# ---------- what stands in it ----------

# A carton with a folded top. Its ends are tucked in between the two slopes, and a pressed fin closes it. body, band and top
# are the parts of the plain carton. size: of the body. fruit: it shows a cut orange, or else a bottle of milk.
static func carton(body: MeshInstance3D, band: MeshInstance3D, top: MeshInstance3D, size: Vector3, card: Color, ink: Color, fruit: bool) -> void:
	var cards := {card: "card", ink: "card", LEAF: "card", SPECKS: "card"}
	var plan := Vector2(size.z, size.x)
	var half := size.y * .5
	var d := Drawn.new()
	d.made = cards
	d.frame = Transform3D(STANDING, Vector3.ZERO)
	_pressed(d, Vector2.ZERO, plan, .0014, [card, Vector2(plan.x * .5 - .0006, .0012 - half), Vector2(.004, .0012 - half), Vector2(.0022, -half),
			Vector2(.0010, -half), Vector2(0, .0010 - half), Vector2(0, half - .002)], 2, false)
	for side: float in [-1.0, 1.0]:                # small print, and the lines for the till
		d.frame = Transform3D(Basis(Vector3(side, 0, 0), Vector3.UP, Vector3(0, 0, side)), Vector3(0, 0, side * size.z * .5))
		for k in 5:
			var long: float = [.040, .044, .037, .043, .026][k]
			_printed(d, _block(Vector2(long * .5 - .022, half - .015 - .0055 * k), Vector2(long, .0018)), .0003, ink)
		for k in 9:
			_printed(d, _block(Vector2(-.0165 + .0041 * k, .021 - half), Vector2(.0009 + .0009 * (k * 5 % 3), .016)), .0003, SPECKS)
	_wear(d, body)

	d = Drawn.new()                                # the band runs around it in waves
	d.made = cards
	d.frame = Transform3D(STANDING, Vector3.ZERO)
	var line := _around(plan + Vector2.ONE * .0005, .0016, 20)
	var rings: Array[PackedVector3Array] = []
	for high: float in [-.19, .19]:
		var ring := PackedVector3Array()
		for p in line:
			var along := p.x / plan.x if absf(p.y) > absf(p.x) else p.y / plan.y
			ring.push_back(Vector3(p.x, p.y, size.y * high + .0035 * sin(TAU * 2.0 * along)))
		rings.push_back(ring)
	d.skin(rings, PackedColorArray([ink, ink]))
	for look: Basis in [VIEW, DOOR_VIEW]:
		d.frame = Transform3D(look, look.z * (size.x * .5))
		for drop: Vector3 in [Vector3(-.0190, .0505, .0030), Vector3(-.0085, .0590, .0042), Vector3(.0170, .0530, .0036)]:
			var line_of := PackedVector2Array()        # it splashes up from the band
			for k in 14:
				var a := TAU * k / 14.0
				line_of.push_back(Vector2(drop.x, drop.y) + Vector2(sin(a) * (.72 - .28 * cos(a)), -cos(a) * 1.15) * -drop.z)
			_printed(d, line_of, .0004, ink)
		if fruit:
			_orange(d, card, ink)
		else:
			_milk_bottle(d, card, ink)
	_wear(d, band)

	d = Drawn.new()
	d.made = cards
	d.frame = Transform3D(STANDING, Vector3(0, half - top.position.y, 0))
	var wide := size.z * .5 + .0003
	var steps := _soft([Vector2(size.x * .5 + .0003, -.003), Vector2(size.x * .5 + .0003, 0), Vector2(.0020, .0225), Vector2(.0020, .0250)], [.0022, .0012])
	steps.append_array([Vector2(.0020, .0275), Vector2(.0015, .0281), Vector2(.0015, .0292), Vector2(.0020, .0298), Vector2(.0020, .0312),
			Vector2(.0015, .0318), Vector2(.0015, .0329), Vector2(.0020, .0335), Vector2(.0020, .0358), Vector2(.0014, .0365), Vector2(0, .0365)])
	rings = []
	var tints := PackedColorArray()
	for p: Vector2 in steps:
		var tuck := .031 * clampf(p.y / .0225, 0.0, 1.0)
		var inner := maxf(p.x - .0014, 0.0)
		var ring := PackedVector3Array()
		for q: Vector2 in [Vector2(wide, -p.x), Vector2(wide, -inner), Vector2(wide - tuck, -inner), Vector2(wide - tuck, inner),
				Vector2(wide, inner), Vector2(wide, p.x), Vector2(-wide, p.x), Vector2(-wide, inner), Vector2(tuck - wide, inner),
				Vector2(tuck - wide, -inner), Vector2(-wide, -inner), Vector2(-wide, -p.x)]:
			for twice in 2:                        # a corner that is there twice stays sharp
				ring.push_back(Vector3(q.x, q.y, p.y))
		rings.push_back(ring)
		tints.push_back(ink if p.y < .0276 else card)
	d.skin(rings, tints)
	_wear(d, top)


static func _milk_bottle(d: Drawn, card: Color, ink: Color) -> void:
	_printed(d, _mirrored([Vector2(0, -.0300), Vector2(.0125, -.0300), Vector2(.0125, .0060), Vector2(.0062, .0165), Vector2(.0062, .0245),
			Vector2(.0080, .0245), Vector2(.0080, .0300), Vector2(0, .0300)], [.0045, .009, .005, .0004, .0012, .0012]), .0006, card)
	_printed(d, _mirrored([Vector2(0, -.0274), Vector2(.0100, -.0274), Vector2(.0100, .0010), Vector2(0, .0010)], [.003, .0006]), .0008, ink.lerp(Color.WHITE, .72))
	_printed(d, _block(Vector2(-.0060, -.0125), Vector2(.0026, .0200)), .0010, card)


static func _orange(d: Drawn, card: Color, ink: Color) -> void:
	_printed(d, _disc(.0300, 40), .0006, card)
	_printed(d, _disc(.0268, 36), .0008, ink)
	_printed(d, _disc(.0232, 36), .0010, card)
	for k in 8:
		var wedge := PackedVector2Array([Vector2.from_angle(TAU * k / 8.0) * .0036])
		for a: float in [-.31, -.26, -.13, 0.0, .13, .26, .31]:
			wedge.push_back(Vector2.from_angle(TAU * k / 8.0 + a) * (.0190 if absf(a) > .3 else .0209))
		_printed(d, wedge, .0012, ink)
	var leaf := PackedVector2Array()
	for k in 14:
		var a := TAU * k / 14.0
		leaf.push_back(Vector2(.0225, .0262) + Vector2(cos(a) * .0125, sin(a) * .0052 * (1.0 - .45 * cos(a))).rotated(.62))
	_printed(d, leaf, .0012, LEAF)


# A tub of strawberry ice cream. Its cream runs down in drops from under the lid. wide: the radius of its mouth.
static func tub(cup: MeshInstance3D, lid: MeshInstance3D, wide: float, high: float, pink: Color, cream: Color) -> void:
	var cards := {pink: "card", cream: "card", BERRY: "card", LEAF: "card", SEED: "card"}
	var half := high * .5
	var d := Drawn.new()
	d.made = cards
	d.frame = Transform3D(STANDING, Vector3.ZERO)
	var foot := wide * .86
	d.turn(Vector3.ZERO, Vector3.BACK, [pink, Vector2(0, -half), Vector2(foot - .0024, -half), Vector2(foot - .0005, .0006 - half),
			Vector2(foot, .0024 - half), Vector2(wide, half)], 36)
	var place := func(at: Vector2, lift: float) -> Vector3:      # along the wall from the middle of the front, and up
		var r := lerpf(foot, wide, (at.y + half) / high) + lift
		return Vector3(sin(at.x / wide) * r, -cos(at.x / wide) * r, at.y)
	var runs: Array[float] = [.016, .038, .022, .013, .034, .026]
	var pitch := TAU * wide / runs.size()
	var knots: Array[Vector3] = []
	for k in runs.size():
		for p: Vector2 in [Vector2(0, 0), Vector2(.20, .24), Vector2(.29, .72), Vector2(.50, 1), Vector2(.71, .72), Vector2(.80, .24)]:
			knots.push_back(Vector3((k + p.x - .5) * pitch - PI * wide, half - .020 - runs[k] * p.y, 0))
	knots.push_back(knots[0] + Vector3(TAU * wide, 0, 0))
	var edge := Drawn.flow(knots, 3)
	var rings: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0, 0), Vector2(.0011, .0013), Vector2(INF, .0014)]:
		var ring := PackedVector3Array()
		for k in edge.size() - 1:
			var on := edge[k + 1] - edge[k - 1 if k else -2] - (Vector3.ZERO if k else Vector3(TAU * wide, 0, 0))
			var at := Vector2(edge[k].x, edge[k].y) + Vector2(-on.y, on.x).normalized() * minf(step.x, 1.0)
			ring.push_back(place.call(Vector2(edge[k].x, half) if step.x > 1.0 else at, step.y))
		rings.push_back(ring)
	d.skin(rings, PackedColorArray([cream, cream, cream]))
	for turn: float in [0.0, PI]:
		_berry(d, func(at: Vector2, lift: float) -> Vector3: return place.call(at + Vector2(turn * wide, -.0190), lift), cream)
	_wear(d, cup)
	d = Drawn.new()
	d.made = cards
	d.frame = Transform3D(STANDING, Vector3.ZERO)
	var r := wide * 1.04
	d.turn(Vector3.ZERO, Vector3.BACK, [cream, Vector2(r - .0026, -.0074), Vector2(r + .0004, -.0066), Vector2(r + .0003, -.0048), Vector2(r - .0010, -.0036),
			Vector2(r - .0006, .0054), Vector2(r - .0024, .0071), Vector2(r - .0046, .0060), pink, Vector2(r - .0060, .0034), Vector2(0, .0034)], 36)
	_berry(d, func(at: Vector2, lift: float) -> Vector3: return Vector3(at.x * 1.6, at.y * 1.6, .0034 + lift), cream)
	_wear(d, lid)


# A strawberry in a round field, printed on a wall that may be bent. place: (right, up), height above the card -> where that is.
static func _berry(d: Drawn, place: Callable, field: Color) -> void:
	var rows: Array[Vector2] = []                  # half the width, height
	for k in 15:
		rows.push_back(Vector2.from_angle(PI * (k / 14.0 - .5)) * .0245)
	_rows(d, rows, func(p: Vector2, lift: float) -> Vector3: return place.call(Vector2(p.y, -p.x), lift), .0003, field, 1)     # upright strips: a wall bends sideways
	rows = []
	for p in Drawn.flow([Vector3(.0004, -.0185, 0), Vector3(.0046, -.0160, 0), Vector3(.0100, -.0080, 0), Vector3(.0142, .0010, 0), Vector3(.0148, .0070, 0),
			Vector3(.0112, .0108, 0), Vector3(.0050, .0112, 0), Vector3(.0004, .0098, 0)], 2):
		rows.push_back(Vector2(p.x, p.y))
	_rows(d, rows, place, .0008, BERRY, 2)
	for at: Vector2 in [Vector2(-.0088, .0040), Vector2(0, .0030), Vector2(.0088, .0040), Vector2(-.0046, -.0036), Vector2(.0046, -.0036), Vector2(0, -.0106)]:
		_rows(d, [Vector2(0, -.0018), Vector2(.0009, -.0007), Vector2(.0009, .0004), Vector2(0, .0018)], func(p: Vector2, lift: float) -> Vector3:
			return place.call(at + p, lift), .0011, SEED, 1)
	for k in 5:                                    # the leaves stand around the stalk
		var out := Vector2.from_angle((k - 2) * 1.05)     # to the right of it is up
		_rows(d, [Vector2(.0004, 0), Vector2(.0028, .0036), Vector2(.0024, .0076), Vector2(0, .0116)], func(p: Vector2, lift: float) -> Vector3:
			return place.call(Vector2(0, .0088) + Vector2(p.x * out.x + p.y * out.y, p.y * out.x - p.x * out.y), lift), .0011 + .0001 * absf(k - 2), LEAF, 1)


# A flat shape that is the same left and right, drawn in strips so that it can follow a bent wall. rows: half its width, height.
static func _rows(d: Drawn, rows: Array, place: Callable, lift: float, tint: Color, across := 4) -> void:
	for j in rows.size() - 1:
		var low: Vector2 = rows[j]
		var high: Vector2 = rows[j + 1]
		for i in across:
			var a := 2.0 * i / across - 1.0
			var b := a + 2.0 / across
			var from: Vector3 = place.call(Vector2(low.x * a, low.y), lift)
			var to: Vector3 = place.call(Vector2(high.x * b, high.y), lift)
			if low.x > .0001:                      # or else it starts, or ends, in a point
				d.face(from, place.call(Vector2(low.x * b, low.y), lift), to, tint)
			if high.x > .0001:
				d.face(from, to, place.call(Vector2(high.x * a, high.y), lift), tint)


# ---------- how it is drawn ----------

# A flat shape printed on a face that looks along z. The line runs counterclockwise.
static func _printed(d: Drawn, line: PackedVector2Array, lift: float, tint: Color) -> void:
	var cut := Geometry2D.triangulate_polygon(line)
	for i in range(0, cut.size(), 3):
		var a := line[cut[i]]
		var b := line[cut[i + 1]]
		var c := line[cut[i + 2]]
		if (b - a).cross(c - a) < 0.0:
			c = line[cut[i + 1]]
			b = line[cut[i + 2]]
		d.face(Vector3(a.x, a.y, lift), Vector3(b.x, b.y, lift), Vector3(c.x, c.y, lift), tint)


static func _block(middle: Vector2, size: Vector2) -> PackedVector2Array:
	var h := size * .5
	return PackedVector2Array([middle + Vector2(h.x, -h.y), middle + h, middle + Vector2(-h.x, h.y), middle - h])


static func _disc(r: float, sides: int) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in sides:
		line.push_back(Vector2.from_angle(TAU * i / sides) * r)
	return line


# A shape that is the same left and right. half: its right side from the bottom to the top, with a radius for each inner corner.
static func _mirrored(half: Array, radius: Array) -> PackedVector2Array:
	var line := PackedVector2Array(_soft(half, radius))
	for i in range(line.size() - 2, 0, -1):
		line.push_back(line[i] * Vector2(-1, 1))
	return line


# A round-cornered rectangle whose sides have points in between: for a line that runs around it in waves.
static func _around(size: Vector2, radius: float, cuts: int) -> PackedVector2Array:
	var corners := Drawn.plate(size, radius, 2)
	var line := PackedVector2Array()
	for i in corners.size():
		line.push_back(corners[i])
		if i % 3 == 2:
			for k in range(1, cuts):
				line.push_back(corners[i].lerp(corners[(i + 1) % corners.size()], float(k) / cuts))
	return line


# A shape that follows a round-cornered rectangle, as all that is pressed from a sheet does. The profile lists (in from the
# edge, height), and a Color changes the paint from there on. Drawn away from you, it is a hollow that you look into.
static func _pressed(d: Drawn, middle: Vector2, size: Vector2, radius: float, profile: Array, steps := 6, shut := true) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	for item: Variant in profile:
		if item is Color:
			tint = item
			continue
		rings.push_back(_ring(middle, size - Vector2.ONE * 2.0 * item.x, maxf(radius - item.x, .0004), item.y, steps))
		tints.push_back(tint)
	if shut:
		var point := PackedVector3Array()
		point.resize(rings[-1].size())
		point.fill(Vector3(middle.x, middle.y, rings[-1][0].z))
		rings.push_back(point)
		tints.push_back(tint)
	d.skin(rings, tints)


static func _ring(middle: Vector2, size: Vector2, radius: float, z: float, steps := 6) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for p in Drawn.plate(size, radius, steps):
		ring.push_back(Vector3(middle.x + p.x, middle.y + p.y, z))
	return ring


# A line of profile points with its inner corners rounded off: one radius for all, or one for each.
static func _soft(points: Array, radius: Variant) -> Array:
	var path := Drawn.bend(points.map(func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, 0)), radius, .4)
	return Array(path).map(func(p: Vector3) -> Vector2: return Vector2(p.x, p.y))


# A bar with round edges and round ends. size: across it, and along `up`. steps: how finely it is rounded.
static func _bar(d: Drawn, from: Vector3, to: Vector3, up: Vector3, size: Vector2, radius: float, tint: Color, steps := 3) -> void:
	var ends: Array[Vector2] = []           # how far from the end, and how much smaller there
	for k in steps:
		var a := PI * .5 * k / (steps - 1.0) if steps > 1 else PI * .5
		ends.push_back(Vector2(1.0 - cos(a) if steps > 1 else 0.0, 1.0 - sin(a)) * radius)
	var run := from.distance_to(to)
	var layers: Array = [tint]
	for end in 2:
		for p in ends:
			layers.push_back([run - p.x if end else p.x, size - Vector2.ONE * 2.0 * p.y, maxf(radius - p.y, .0002)])
		ends.reverse()
	d.body(from, to - from, up, layers, steps)


# A slot in a sheet that looks along z: a rolled rim, and the dark behind it.
static func _slot(d: Drawn, at: Vector2, size: Vector2, z: float, sheet: Color) -> void:
	_pressed(d, at, size, minf(size.x, size.y) * .5 - .0001, [sheet, Vector2(-.0022, z - .0002), Vector2(-.0006, z + .0011),
			Vector2(.0010, z + .0002), DARK, Vector2(.0016, z + .0002)], 3)


static func _wear(d: Drawn, part: MeshInstance3D) -> void:
	if _own == null:
		_own = Drawn.paint().duplicate()
	d.dress(part)
	part.set_surface_override_material(0, _own)
	Stuff.show(part, 0)


static func _see_through(parent: Node3D, d: Drawn) -> void:
	if _clear == null:
		_clear = StandardMaterial3D.new()
		_clear.vertex_color_use_as_albedo = true
		_clear.vertex_color_is_srgb = true
		_clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_clear.roughness = .14
		_clear.metallic_specular = .35
	var glass := MeshInstance3D.new()
	glass.mesh = d.mesh_with(_clear)
	glass.set_surface_override_material(0, _clear)
	glass.set_meta("no_ink", true)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(glass)
