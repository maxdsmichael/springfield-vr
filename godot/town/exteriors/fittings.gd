extends "res://town/exteriors/solids.gd"
## What is fixed to every ordinary house and shop: windows, doors, lamps, porch posts, signs, awnings, downpipes and
## what stands on a flat roof.
##
## All of it is drawn in the frame of a facade: x to the right, y up, z out of the wall. exteriors.gd draws a piece once
## for every size and colour, and stamps it wherever one hangs.

const Grammar := preload("res://town/exteriors/grammar.gd")

const INK := Color("#301d30")
const CREAM := Color("#ffedca")
const METAL := Color("#647286")
const GOLD := Color("#f4b347")
const TIMBER := Color("#8a6148")
const BRICK := Color("#ad5745")
const HOLLOW := Color("#17141f")
const PANE := Color("#93c9d8")

# Sections for moulding(), from the wall over the top and back to the wall, as (off the wall, height).
const CROWN := [Vector2(0, 0), Vector2(.112, 0), Vector2(.121, -.008), Vector2(.121, -.022), Vector2(.110, -.036),
		Vector2(.094, -.048), Vector2(.084, -.064), Vector2(.080, -.082), Vector2(.070, -.088), Vector2(.066, -.102), Vector2(0, -.102)]
const COVE := [Vector2(0, 0), Vector2(.050, 0), Vector2(.050, -.012), Vector2(.032, -.028), Vector2(.018, -.048),
		Vector2(.012, -.060), Vector2(0, -.060)]
const SILL := [Vector2(0, .046), Vector2(.146, .031), Vector2(.158, .024), Vector2(.163, .012), Vector2(.163, -.022),
		Vector2(.157, -.032), Vector2(.145, -.037), Vector2(0, -.037)]
const TROUGH := [Vector2(-.085, .052), Vector2(.082, .052), Vector2(.087, .046), Vector2(.087, .010), Vector2(.079, -.032),
		Vector2(.058, -.066), Vector2(.026, -.088), Vector2(-.012, -.095), Vector2(-.085, -.095)]


# --- shapes -----------------------------------------------------------------------------------------

# A frame round an opening, with mitred corners. Every stop is (how far out from the opening, how far off the wall),
# from the wall outside to the glass. A Color paints what follows. A stop at -INF closes the middle: then it is a
# plate. A hole without a width makes a bar. `steps`: how many a round corner takes.
func casing(hole: Rect2, stops: Array, radius := 0.0, steps := 3) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	var middle := hole.get_center()
	var last := 0.0
	for stop: Variant in stops:
		if stop is Color:
			tint = stop
			continue
		# A ring just inside the edge keeps the roundness of the edge out of the flat of a plate.
		var outs := [stop.x]
		if stop.x == -INF and rings:
			outs = [last - .003, -INF]
		elif last == -INF:
			outs = [stop.x - .003, stop.x]
		for out: float in outs:
			var ring := PackedVector3Array()
			for p in plate(hole.size + Vector2.ONE * 2.0 * maxf(out, -1.0), maxf(radius + out, 0.0) if radius > 0.0 else 0.0,
					steps if radius > 0.0 else 1):
				ring.append(Vector3(middle.x, middle.y, stop.y) if out == -INF else Vector3(middle.x + p.x, middle.y + p.y, stop.y))
			rings.append(ring)
			tints.append(tint)
		last = stop.x
	skin(rings, tints, Vector3.RIGHT if hole.size.x > hole.size.y else Vector3.UP)


# A moulding along the wall. A turn of more than fifty degrees in its section stays an edge. `ends`: 2 soft, 1 plain,
# 0 open and cut at 45 degrees, to meet its neighbour round the corner of a building.
func moulding(left: Vector3, width: float, section: Array, tint: Color, ends := 2) -> void:
	var hub := Vector2.ZERO
	var line := PackedVector2Array()
	for i in section.size():
		var p: Vector2 = section[i]
		var next: Vector2 = section[(i + 1) % section.size()]
		hub += p / section.size()
		line.append(p)
		if section[i - 1].direction_to(p).dot(p.direction_to(next)) < CREASE:
			line.append(p)     # twice, so that a sharp turn keeps its edge
	var cuts := [[0.0, 1.0], [width, 1.0]]     # (along, how much of the section)
	if ends == 1:
		cuts = [[0.0, 0.0], [0.0, 1.0], [width, 1.0], [width, 0.0]]
	elif ends == 2:
		cuts = [[0.0, 0.0], [0.0, .92], [.005, 1.0], [width - .005, 1.0], [width, .92], [width, 0.0]]
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for cut: Array in cuts:
		var ring := PackedVector3Array()
		for p in line:
			var q := hub.lerp(p, cut[1])
			var x: float = cut[0]
			if ends == 0:
				x += q.x if x > 0.0 else -q.x
			ring.append(left + Vector3(x, q.y, q.x))
		rings.append(ring)
		tints.append(tint)
	skin(rings, tints)


# A squared post with its corners taken off. Every stop is (half its depth, height, how much is off the corners).
# `wider`: how much more half its width is.
func post(foot: Vector3, stops: Array, wider := 0.0) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	for stop: Variant in stops:
		if stop is Color:
			tint = stop
			continue
		var half := Vector2(stop.x, stop.x + wider if stop.x > 0.0 else 0.0)
		rings.append(_slice(foot + Vector3.UP * stop.y, Vector3.BACK, Vector3.RIGHT, half, stop.z))
		tints.append(tint)
	skin(rings, tints, Vector3.UP)


# One slice of a squared timber, counterclockwise about u x v.
static func _slice(at: Vector3, u: Vector3, v: Vector3, half: Vector2, cut: float) -> PackedVector3Array:
	var a := maxf(half.x - cut, 0.0)
	var b := maxf(half.y - cut, 0.0)
	var ring := PackedVector3Array()
	for p: Vector2 in [Vector2(a, -half.y), Vector2(half.x, -b), Vector2(half.x, b), Vector2(a, half.y),
			Vector2(-a, half.y), Vector2(-half.x, b), Vector2(-half.x, -b), Vector2(-a, -half.y)]:
		ring.append(at + u * p.x + v * p.y)
	return ring


# Snow lies on whatever looks up (outdoors.gdshader). On small ledges it is torn into dashes, and a shop's canopy does
# not keep it off, for the map of the roofs only knows houses. What has to stay dry looks straight out instead, and a
# lighter paint stands in for the light from above. `below`: only what is lower than this.
func dry(below := INF) -> void:
	for i in _points.size():
		var up := _normals[i].y
		if up > 0.0 and _points[i].y < below:
			_normals[i] = Vector3(_normals[i].x, 0, maxf(_normals[i].z, .2)).normalized()
			_colors[i] = _colors[i].lightened(.16 * up)


# --- windows ----------------------------------------------------------------------------------------

# The casing on the wall, the sash inside it, the sill and the bars. `near`: one can stand beside it. The six thousand
# on the upper floors keep their shape, but not the small rounded edges.
func window(size: Vector2, border: float, rim: Color, sash: Color, ledge: Color, near: bool, real_room: bool) -> void:
	# On a house the sill stops short of the shutters.
	var width := size.x + (2 * border + .026 if border < .1 else .35)
	var low := -size.y / 2 - .088
	if near:
		casing(Rect2(-size / 2, size), [rim, Vector2(border, 0), Vector2(border, .041), Vector2(border - .008, .049),
				Vector2(.067, .049), Vector2(.061, .041), sash, Vector2(.055, .047), Vector2(.005, .047), Vector2(0, .042), Vector2(0, .027)])
		moulding(Vector3(-width / 2, low, 0), width, SILL, ledge)
		moulding(Vector3(.05 - width / 2, low - .037, 0), width - .1, [Vector2(0, 0), Vector2(.036, 0),
				Vector2(.036, -.044), Vector2(.026, -.054), Vector2(0, -.054)], ledge, 1)
	else:
		casing(Rect2(-size / 2, size), [rim, Vector2(border, 0), Vector2(border, .049), Vector2(.064, .049), sash, Vector2(.058, .045),
				Vector2(0, .045), Vector2(0, .027)])
		moulding(Vector3(-width / 2, low, 0), width, [Vector2(0, .046), Vector2(.152, .030), Vector2(.163, .018), Vector2(.163, -.037),
				Vector2(0, -.037)], ledge, 1)
	if real_room:
		# The office, homes and classroom own their interior mullions.
		return
	# The ends of the bars are inside the sash.
	casing(Rect2(0, -size.y / 2, 0, size.y), [rim, Vector2(.023, .026), Vector2(.014, .041), Vector2(0, .041)])
	casing(Rect2(-size.x / 2, size.y * .16, size.x, 0), [rim, Vector2(.023, .026), Vector2(.014, .039), Vector2(0, .039)])


# A shutter that stands open: a frame, a rail across the middle, and thick slats with a dark gap between them. Snow lies
# on the top rail only.
func blind(h: float, tint: Color) -> void:
	var half := h / 2 - .036
	casing(Rect2(-.104, -half, .208, 2 * half), [tint, Vector2(.036, 0), Vector2(.036, .044), Vector2(.030, .051),
			Vector2(.004, .051), Vector2(0, .047), Vector2(0, .018)])
	casing(Rect2(-.104, 0, .208, 0), [tint, Vector2(.030, .018), Vector2(.030, .045), Vector2(.026, .049), Vector2(0, .049)])
	panel(0, 0, .018, .208, 2 * half, HOLLOW)     # plain and dull: paint would shine in the gaps
	var pitch := (half - .03) / 5
	for i in 10:
		var low := (.03 + (i - 5) * pitch if i > 4 else -half + i * pitch) + .009
		var high := low + pitch - .025
		panel(0, (low + high) / 2, .038, .208, high - low, tint)
		face(Vector3(-.104, high, .038), Vector3(.104, high, .038), Vector3(.104, high + .012, .024),
				tint, Vector3(-.104, high + .012, .024))
		face(Vector3(-.104, low, .018), Vector3(.104, low, .018), Vector3(.104, low, .038), tint, Vector3(-.104, low, .038))
	dry(half)


func transom() -> void:
	casing(Rect2(-.58, -.18, 1.16, .36), [CREAM, Vector2(.07, 0), Vector2(.07, .040), Vector2(.064, .047),
			Vector2(.005, .047), Vector2(0, .042), Vector2(0, .028)])
	casing(Rect2(0, -.18, 0, .36), [INK, Vector2(.025, .027), Vector2(.016, .042), Vector2(0, .042)])


# --- doors ------------------------------------------------------------------------------------------

# Two jambs on plinths, and over the head a cap that throws off the rain. `sheltered`: a porch, an awning or a canopy
# hangs over it.
func case(half: float, wide: float, tall: float, head: float, cap: bool, tint: Color, sheltered: bool) -> void:
	for side: float in [-1.0, 1.0]:
		post(Vector3(side * (half + wide / 2), 0, .059), [tint, Vector3(.073, 0, .006), Vector3(.073, .17, .006),
				Vector3(.065, .185, .007), Vector3(.065, tall + .01, .007)], wide / 2 - .065)
		if wide > .1:
			# Two raised beads break the width of a shop's jamb. They end inside the plinth and the head.
			var from := _points.size()
			casing(Rect2(side * (half + wide / 2) - .030, .14, .060, tall - .10), [tint.darkened(.25), Vector2(.008, .121),
					Vector2(.004, .131), tint, Vector2(-.004, .131), tint.darkened(.25), Vector2(-.008, .121)])
			# Snow banks up higher against a side than against a front. On sides this narrow it would be a white scratch,
			# so they look ahead, and the darker paint shows them.
			for i in range(from, _points.size()):
				_normals[i] = Vector3(_normals[i].x * .3, 0, 1).normalized()
	if cap:
		var reach := half + wide + .055
		moulding(Vector3(-reach, tall + head, 0), 2 * reach, [Vector2(0, .038), Vector2(.150, .033), Vector2(.165, .026),
				Vector2(.170, .016), Vector2(.166, .006), Vector2(.150, 0), Vector2(0, 0)], tint)
	if sheltered:
		dry()


# A pane to look through, sunk panels, a slot for the post, a round knob and a lock above it. The flat of the leaf and
# its holes are in the wall already.
func door(half: float, tall: float, pane: Rect2, fields: Array, leaf: Color, sunk: Color, sheltered: bool) -> void:
	casing(Rect2(-half + .025, .005, 2 * half - .05, tall - .03), [leaf, Vector2(0, .024), Vector2(0, .049),
			Vector2(-.006, .0545), Vector2(-.013, .0545)])
	casing(pane, [CREAM, Vector2(.052, .052), Vector2(.052, .071), Vector2(.044, .079), Vector2(.018, .079), Vector2(0, .062)])
	for field: Rect2 in fields:
		# The bevel is steep and starts twice, so that each of its four sides is flat. On a soft one the snow lies in rags.
		casing(field, [leaf, Vector2(.014, .053), Vector2(.009, .067), Vector2(.002, .067), Vector2(-.009, .034),
				sunk, Vector2(-.018, .034), Vector2(-.018, .034), Vector2(-.040, .057)])
		panel(field.get_center().x, field.get_center().y, .057, field.size.x - .08, field.size.y - .08, sunk)
	# This bar sheds the rain.
	moulding(Vector3(.045 - half, .03, .053), 2 * half - .09, [Vector2(0, .045), Vector2(.012, .043), Vector2(.026, .024),
			Vector2(.030, .008), Vector2(.024, 0), Vector2(0, 0)], leaf)
	var rail: float = (fields[0].end.y + pane.position.y) / 2 - .015
	casing(Rect2(-.12, rail - .033, .24, .066), [GOLD, Vector2(0, .052), Vector2(0, .057), Vector2(-.004, .061),
			Vector2(-INF, .061)], .012)
	casing(Rect2(-.088, rail - .017, .176, .032), [GOLD, Vector2(0, .060), Vector2(0, .064), Vector2(-.004, .068),
			Vector2(-INF, .068)], .005)
	rod(Vector3(-.088, rail + .017, .064), Vector3(.088, rail + .017, .064), .0045, GOLD, 8)
	for side: float in [-.104, .104]:
		turn(Vector3(side, rail, .061), Vector3.BACK, [GOLD, Vector2(.006, 0), Vector2(.004, .0025), Vector2(0, .003)], 8)
	var hand := Vector3(half - (.1 if fields.size() > 1 else .14), 1.05, .053)
	turn(hand, Vector3.BACK, [GOLD, Vector2(.042, 0), Vector2(.042, .003), Vector2(.038, .0075), Vector2(.029, .0095),
			Vector2(.019, .012), Vector2(.0145, .018), Vector2(.0145, .028), Vector2(.018, .034), Vector2(.028, .040),
			Vector2(.036, .049), Vector2(.039, .060), Vector2(.0365, .071), Vector2(.028, .080), Vector2(.015, .0855),
			Vector2(0, .087)], 20)
	turn(hand + Vector3.UP * .12, Vector3.BACK, [GOLD, Vector2(.025, 0), Vector2(.025, .004), Vector2(.021, .008),
			Vector2(.0145, .0085), Vector2(.013, .011), Vector2(0, .011)], 16)
	panel(hand.x, hand.y + .12, hand.z + .0115, .004, .014, INK)
	if fields.size() < 2:
		# Doors that are pushed all day wear a plate at the foot.
		casing(Rect2(.07 - half, .085, 2 * half - .14, .115), [GOLD, Vector2(0, .052), Vector2(0, .056),
				Vector2(-.003, .0585), Vector2(-INF, .0585)], .008)
	if sheltered:
		dry()
	# The sill lies on the ground, and so does its snow.
	moulding(Vector3(-half, 0, 0), 2 * half, [Vector2(0, .024), Vector2(.09, .021), Vector2(.122, .010), Vector2(.126, 0),
			Vector2(0, 0)], METAL, 1)


# A wall lantern round its own middle: a back plate, a tray, four bars round frosted glass and a pitched cap.
func lamp(iron: Color) -> void:
	casing(Rect2(-.06, -.155, .12, .31), [iron, Vector2(0, -.114), Vector2(0, -.106), Vector2(-.005, -.101),
			Vector2(-INF, -.101)], .03)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		post(Vector3(corner.x * .088, -.105, corner.y * .092), [iron, Vector3(.009, 0, .003), Vector3(.009, .21, .003)])
	post(Vector3.ZERO, [CREAM, Vector3(.090, -.1, .003), Vector3(.090, .1, .003)], -.007)
	post(Vector3.ZERO, [iron, Vector3(0, -.150, 0), Vector3(.040, -.150, .01), Vector3(.050, -.141, .01),
			Vector3(.090, -.129, .006), Vector3(.103, -.123, .006), Vector3(.108, -.117, .006), Vector3(.108, -.105, .006),
			Vector3(.103, -.100, .006), Vector3(0, -.100, 0)])
	post(Vector3.ZERO, [iron, Vector3(0, .100, 0), Vector3(.106, .100, .006), Vector3(.112, .105, .006),
			Vector3(.112, .113, .006), Vector3(.102, .121, .006), Vector3(.046, .163, .006), Vector3(.034, .167, .006),
			Vector3(.029, .172, .006), Vector3(.029, .181, .006), Vector3(.023, .187, .004), Vector3(0, .187, 0)])
	turn(Vector3.UP * .186, Vector3.UP, [iron, Vector2(.009, 0), Vector2(.009, .005), Vector2(.0155, .013),
			Vector2(.0155, .020), Vector2(.009, .028), Vector2(0, .030)], 10)
	turn(Vector3.DOWN * .149, Vector3.DOWN, [iron, Vector2(.013, 0), Vector2(.016, .008), Vector2(.012, .017),
			Vector2(.005, .024), Vector2(0, .025)], 10)


# Two posts with their edges planed off, a plinth, a collar and a cap to each, a bracket, and the beam they carry.
# Places and sizes come from grammar.gd: the colliders in roads.gd follow the same numbers.
func porch(xs: Array, tint: Color) -> void:
	var deep: float = Grammar.BEAM
	var top: float = Grammar.PORCH_UNDER - deep
	var r: float = Grammar.POST / 2
	for x: float in xs:
		post(Vector3(x, 0, 0), [tint, Vector3(r + .03, 0, .006), Vector3(r + .03, .088, .006), Vector3(r + .022, .100, .006),
				Vector3(r + .010, .104, .006), Vector3(r + .010, .122, .006), Vector3(r, .136, .006), Vector3(r, .30, .006),
				Vector3(r, .345, .022), Vector3(r, 1.90, .022), Vector3(r, 1.945, .006), Vector3(r, 2.225, .006),
				Vector3(r + .011, 2.236, .006), Vector3(r + .011, 2.262, .006), Vector3(r, 2.273, .006), Vector3(r, 2.31, .006),
				Vector3(r + .020, 2.342, .006), Vector3(r + .026, 2.350, .006), Vector3(r + .026, top + .002, .006)])
		frame = Transform3D(Basis(Vector3.UP, PI if x > 0 else 0.0), Vector3(x - signf(x) * r, top, 0))
		_bracket(.32, .064, tint)
		frame = Transform3D.IDENTITY
	edge = .009
	box(Vector3((xs[0] + xs[-1]) / 2, top + deep / 2, 0), Vector3(xs[-1] - xs[0] + 2 * Grammar.PORCH_END, deep, Grammar.POST), tint)


# A solid bracket in the corner between a post on its left and a beam above it, hollowed out in a quarter circle.
func _bracket(reach: float, deep: float, tint: Color) -> void:
	const TIP := .016
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for layer: Vector2 in [Vector2(-1, -1), Vector2(.012, -1), Vector2(.007, -1), Vector2(0, -.8),
			Vector2(0, .8), Vector2(.007, 1), Vector2(.012, 1), Vector2(-1, 1)]:
		var ring := PackedVector3Array([Vector3(-.01, .01, 0), Vector3(-.01, -reach + layer.x, 0)])
		for i in 9:
			var lean := PI - PI / 16 * i
			var p := Vector3(reach, -reach, 0) + Vector3(cos(lean), sin(lean), 0) * (reach - TIP + layer.x)
			ring.append(Vector3(minf(p.x, reach - layer.x), maxf(p.y, layer.x - reach), 0))
			if i in [0, 8]:
				ring.append(ring[-1])     # twice, so that the tips keep their edge
		ring.append(Vector3(reach - layer.x, .01, 0))
		for i in ring.size():
			ring[i] = Vector3(ring[0].x, ring[0].y, layer.y * deep / 2) if layer.x < 0 else ring[i] + Vector3.BACK * layer.y * deep / 2
		rings.append(ring)
		tints.append(tint)
	skin(rings, tints, Vector3.UP)


# --- shops ------------------------------------------------------------------------------------------

# Letters cut from a thick board, with their faces at z = 0. The ones that glow at night lie on them, so the size is
# worked out as in Batch.lettering().
func letters(words: String, width: float, height: float, tint: Color) -> void:
	var text := TextMesh.new()
	text.font = ThemeDB.fallback_font
	text.font_size = 64
	text.curve_step = 1.5
	text.depth = 0
	text.text = words
	var bounds := text.get_aabb()
	var size := minf(width / bounds.size.x, height / bounds.size.y)
	text.depth = .016 / size
	var corners := text.get_faces()
	var middle := bounds.get_center() + Vector3.BACK * text.depth / 2
	for i in range(0, corners.size(), 3):
		var a := (corners[i] - middle) * size
		var b := (corners[i + 2] - middle) * size
		var c := (corners[i + 1] - middle) * size
		if (b - a).cross(c - a).normalized().z > -.5:     # nobody sees the backs
			_face(a, b, c, tint, Vector3.INF)
	if made:
		_piece(0, Vector3.RIGHT, true)


# A flat pillar: a base, a panel with a raised edge and a cap.
func pilaster(tall: float, tint: Color) -> void:
	post(Vector3.ZERO, [tint, Vector3(.066, 0, .006), Vector3(.066, .27, .006), Vector3(.060, .285, .006), Vector3(.054, .29, .006),
			Vector3(.054, .32, .006), Vector3(.050, .335, .006), Vector3(.050, tall - .34, .006), Vector3(.057, tall - .33, .006),
			Vector3(.057, tall - .30, .006), Vector3(.050, tall - .29, .006), Vector3(.050, tall - .18, .006),
			Vector3(.064, tall - .14, .006), Vector3(.072, tall - .12, .006), Vector3(.072, tall - .02, .006),
			Vector3(.066, tall, .006), Vector3(0, tall, 0)], .12)
	casing(Rect2(-.095, .47, .19, tall - .96), [tint, Vector2(.020, .049), Vector2(.014, .060), Vector2(.006, .060), Vector2(-.002, .049)])


# One stripe of an awning: a ribbon that runs over the bar in front and ends in a tongue.
func stripe(wide: float, tint: Color) -> void:
	var path := [Vector3(0, 2.866, .02)]
	var up := [Vector3(0, .937, .348)]
	var half := [wide / 2]
	for i in 4:
		var way := Vector3(0, sin(PI * (.385 - .128 * i)), cos(PI * (.385 - .128 * i)))
		path.append(Vector3(0, 2.536, .862) + way * .021)
		up.append(way)
		half.append(wide / 2)
	var tip := minf(wide / 2, .105)
	for i in 7:
		var lean := PI / 12 * i
		path.append(Vector3(0, 2.395 + tip * (1 - sin(lean)), .884))
		up.append(Vector3.BACK)
		half.append(wide / 2 * cos(lean))
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for i in path.size():
		rings.append(_slice(path[i], Vector3.RIGHT, up[i], Vector2(half[i], .0025), 0))
		tints.append(tint)
	skin(rings, tints)


# What holds an awning out: a bracket on the wall, two bars and an elbow between them.
func arm() -> void:
	casing(Rect2(-.035, 2.70, .07, .13), [INK, Vector2(0, 0), Vector2(0, .010), Vector2(-.004, .014), Vector2(-INF, .014)], .012)
	var elbow := Vector3(.05, 2.66, .45)
	strut(Vector3(0, 2.775, .01), elbow, .014, INK, 10)
	strut(elbow, Vector3(0, 2.536, .862), .013, INK, 10)
	turn(elbow + Vector3.DOWN * .024, Vector3.UP, [INK, Vector2(0, 0), Vector2(.020, 0), Vector2(.024, .004), Vector2(.024, .044),
			Vector2(.020, .048), Vector2(0, .048)], 12)


# A steel tie from the fascia to the front of a canopy, with a plate at each end and a nut to pull it tight.
func tie() -> void:
	var a := Vector3(0, 3.56, .072)
	var b := Vector3(0, 2.97, .80)
	var way := (b - a).normalized()
	turn(Vector3(0, 3.56, .06), Vector3.BACK, [METAL, Vector2(.055, 0), Vector2(.055, .008), Vector2(.050, .013), Vector2(.022, .014),
			Vector2(.020, .030), Vector2(0, .032)], 20)
	strut(a, b, .012, METAL, 10)
	turn(a.lerp(b, .62) - way * .06, way, [METAL, Vector2(.012, -.03), Vector2(.0165, -.028), Vector2(.0165, 0), Vector2(.023, .004),
			Vector2(.023, .116), Vector2(.0165, .12), Vector2(.0165, .148), Vector2(.012, .15)], 12)
	box(b + Vector3.DOWN * .002, Vector3(.10, .012, .12), METAL)
	box(b + Vector3(0, .018, -.004), Vector3(.022, .045, .055), METAL)
	rod(b + Vector3(-.021, .024, 0), b + Vector3(.021, .024, 0), .010, METAL, 10)


# A bracket cut in the shape of an S. It hangs from the origin, under what it carries.
func corbel(size: Vector3, tint: Color) -> void:
	var section := []
	for p: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, -.17), Vector2(.88, -.36), Vector2(.57, -.54),
			Vector2(.45, -.76), Vector2(.32, -.95), Vector2(0, -1)]:
		section.append(Vector2(p.x * size.z, p.y * size.y))
	moulding(Vector3(-size.x / 2, 0, 0), size.x, section, tint, 1)


# A steel roller shutter: curved slats between two rails, the box they roll up in, a stiff bar at the foot, a lock and
# a handle.
func roller(w: float) -> void:
	var slats := []
	for i in 20:
		var top := 2.4 - i * .1165
		for p: Vector2 in [Vector2(.053, -.002), Vector2(.063, -.015), Vector2(.070, -.042), Vector2(.070, -.074),
				Vector2(.063, -.101), Vector2(.053, -.1145)]:
			slats.append(Vector2(p.x, top + p.y))
	moulding(Vector3(.115 - w / 2, 0, 0), w - .23, slats, METAL, 0)     # the ends are inside the rails
	for side: float in [-1.0, 1.0]:
		post(Vector3(side * (w / 2 - .033), 0, .044), [INK, Vector3(.046, 0, .006), Vector3(.046, 2.42, .006)], -.013)
	moulding(Vector3(-w / 2 - .012, 2.375, 0), w + .024, [Vector2(0, .165), Vector2(.088, .162), Vector2(.122, .148),
			Vector2(.142, .120), Vector2(.147, .050), Vector2(.140, .012), Vector2(.125, 0), Vector2(0, 0)], METAL.darkened(.22))
	moulding(Vector3(.068 - w / 2, 0, 0), w - .136, [Vector2(0, .082), Vector2(.076, .082), Vector2(.084, .074),
			Vector2(.084, .012), Vector2(.076, .004), Vector2(0, .004)], METAL.darkened(.18), 1)
	pipe(bend([Vector3(-.085, .044, .078), Vector3(-.085, .044, .124), Vector3(.085, .044, .124),
			Vector3(.085, .044, .078)], .022, .4), .009, .009, INK, 8)
	casing(Rect2(-.055, .905, .11, .072), [METAL.darkened(.22), Vector2(0, .062), Vector2(0, .073), Vector2(-.004, .077),
			Vector2(-INF, .077)])
	turn(Vector3(0, .941, .077), Vector3.BACK, [GOLD, Vector2(.018, 0), Vector2(.018, .004), Vector2(.015, .007),
			Vector2(0, .007)], 14)
	panel(0, .941, .0845, .004, .015, INK)


# A wordless sign at a right angle to the wall: an arm that ends in a curl with a knob, let into the ledge under the big
# sign, and a board on two links with the trade cut out on both sides. The iron is light: above it all is dark.
func blade(shop: int, trim: Color, ground: Color) -> void:
	turn(Vector3(0, 2.888, .07), Vector3.BACK, [METAL, Vector2(.037, 0), Vector2(.037, .052), Vector2(.034, .056),
			Vector2(.022, .058), Vector2(.019, .068), Vector2(.014, .070)], 16)
	var curl := bend([Vector3(0, 2.888, .10), Vector3(0, 2.888, .505), Vector3(0, 2.950, .505), Vector3(0, 2.950, .456)], .030, .26)
	pipe(curl, .014, .011, METAL, 12)
	ball(curl[-1], Vector3.ONE * .018, METAL, 12, 6)
	for z: float in [.17, .37]:
		hoop(Vector3(0, 2.884, z), Vector3.BACK, .021, .006, METAL, 16, 6)
		strut(Vector3(0, 2.786, z), Vector3(0, 2.866, z), .007, METAL, 10)
		turn(Vector3(0, 2.786, z), Vector3.UP, [METAL, Vector2(.016, 0), Vector2(.016, .010), Vector2(.013, .014), Vector2(.006, .014)], 12)
	for side: float in [1.0, -1.0]:
		frame = Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3(0, 2.56, .245))
		if side > 0:
			casing(Rect2(-.21, -.23, .42, .46), [trim, Vector2(-INF, -.025), Vector2(-.007, -.025), Vector2(0, -.018),
					Vector2(0, .018), Vector2(-.007, .025), Vector2(-INF, .025)], .05, 6)
		casing(Rect2(-.14, -.16, .28, .32), [ground, Vector2(0, .024), Vector2(0, .030), Vector2(-.005, .035),
				Vector2(-INF, .035)], .035, 6)
		_emblem(shop, trim)
	frame = Transform3D.IDENTITY


# What the shop sells, in a few round pieces.
func _emblem(shop: int, tint: Color) -> void:
	match shop:
		0:  # a bagel with seeds
			_coin(Vector2.ZERO, .088, .030, tint)
			for i in 6:
				_coin(Vector2.from_angle(TAU * (i + .3 * (i % 2)) / 6) * (.052 + .012 * (i % 2)), .007, 0, CREAM, .014)
		1:  # a wheel
			_coin(Vector2.ZERO, .092, .060, tint)
			_coin(Vector2.ZERO, .024, 0, tint)
			for i in 5:
				var out := Vector2.UP.rotated(TAU * i / 5)
				strut(Vector3(out.x * .015, out.y * .015, .038), Vector3(out.x * .068, out.y * .068, .038), .010, tint, 8)
		2:  # a record
			_coin(Vector2.ZERO, .092, 0, tint)
			_coin(Vector2.ZERO, .034, 0, CREAM, .012)
			_coin(Vector2.ZERO, .008, 0, tint, .014)
		3:  # three books, one of them leaning
			var base := frame
			for i in 3:
				frame = base * Transform3D(Basis(Vector3.BACK, -.21 * maxi(i - 1, 0)), Vector3(-.055 + .052 * i, -.085, 0))
				box(Vector3(0, [.075, .088, .077][i], .038), Vector3(.044, [.150, .176, .154][i], .016), tint)
				box(Vector3(0, .12, .042), Vector3(.046, .012, .014), CREAM)
			frame = base
		4:  # bubbles
			for at: Vector3 in [Vector3(-.025, -.03, .062), Vector3(.055, .045, .042), Vector3(-.045, .080, .027), Vector3(.070, -.055, .020)]:
				_coin(Vector2(at.x, at.y), at.z, at.z - .012, tint)
				_coin(Vector2(at.x, at.y) + Vector2(-.38, .38) * at.z, at.z * .17, 0, CREAM)
		5:  # a slice of pizza
			var rings: Array[PackedVector3Array] = []
			for stop: Vector2 in [Vector2(0, .034), Vector2(0, .041), Vector2(.05, .045), Vector2(1, .045)]:
				var ring := PackedVector3Array()
				for p: Vector2 in [Vector2(.004, -.112), Vector2(.074, .058), Vector2(-.074, .058), Vector2(-.004, -.112)]:
					var q := p.lerp(Vector2(0, .01), stop.x)
					ring.append(Vector3(q.x, q.y, stop.y))
					ring.append(ring[-1])
				rings.append(ring)
			skin(rings, PackedColorArray([CREAM, CREAM, CREAM, CREAM]))
			rod(Vector3(-.080, .064, .040), Vector3(.080, .064, .040), .016, tint, 10)
			for at: Vector2 in [Vector2(-.026, .020), Vector2(.028, .010), Vector2(-.002, -.042)]:
				_coin(at, .017, 0, tint, .015)
		6:  # a flower
			for i in 6:
				_coin(Vector2.UP.rotated(TAU * i / 6) * .055, .034, 0, tint)
			_coin(Vector2.ZERO, .028, 0, CREAM, .015)


# A round piece of a sign, with a hole or without.
func _coin(at: Vector2, r: float, hole: float, tint: Color, thick := .010) -> void:
	var stops := [tint, Vector2(r, 0), Vector2(r, thick - .003), Vector2(r - .003, thick)]
	if hole > 0.0:
		stops.append_array([Vector2(hole + .003, thick), Vector2(hole, thick - .003), Vector2(hole, 0)])
	else:
		stops.append(Vector2(0, thick))
	turn(Vector3(at.x, at.y, .034), Vector3.BACK, stops, 10 if r < .012 else 14 if r < .04 else 24)


# --- roofs ------------------------------------------------------------------------------------------

# A brick chimney that steps out twice under its cap, with two clay pots.
func stack() -> void:
	post(Vector3.ZERO, [METAL, Vector3(.30, 0, .01), Vector3(.262, .16, .01), BRICK, Vector3(.25, .16, .008),
			Vector3(.25, 1.07, .008), Vector3(.274, 1.075, .008), Vector3(.274, 1.15, .008), Vector3(.296, 1.155, .008),
			Vector3(.296, 1.25, .008), INK, Vector3(.322, 1.26, .012), Vector3(.322, 1.33, .012), Vector3(.30, 1.36, .012),
			Vector3(0, 1.40, 0)])
	for side: float in [-.12, .12]:
		turn(Vector3(side, 1.36, 0), Vector3.UP, [BRICK.lightened(.12), Vector2(.090, 0), Vector2(.074, .19), Vector2(.088, .205),
				Vector2(.086, .235), Vector2(.066, .24), HOLLOW, Vector2(.060, .15), Vector2(0, .15)], 12)
	_bricks(Vector2(.25, .25), .22, 1.04)


# The chimney of a house: brick that steps out twice, a slab that sheds the rain and the clay lining of the flue. The
# origin is the middle of the slab.
func chimney(slab: Color) -> void:
	post(Vector3.ZERO, [BRICK, Vector3(.37, -1.9, .006), Vector3(.37, -.32, .006), Vector3(.392, -.315, .006),
			Vector3(.392, -.215, .006), Vector3(.415, -.21, .006), Vector3(.415, -.085, .006)], .06)
	post(Vector3.ZERO, [slab, Vector3(.30, -.09, .012), Vector3(.445, -.09, .012), Vector3(.455, -.08, .012), Vector3(.455, .03, .012),
			Vector3(.442, .046, .012), Vector3(.14, .095, .012)], .045)
	post(Vector3.ZERO, [BRICK.lightened(.2), Vector3(.135, .07, .02), Vector3(.135, .19, .02), Vector3(.127, .20, .02),
			Vector3(.112, .20, .02), HOLLOW, Vector3(.108, .08, .02), Vector3(0, .08, 0)], .05)
	_bricks(Vector2(.43, .37), -1.0, -.36)


# Here and there a brick stands out. That says enough about the others. `half`: half the width and depth of the stack.
func _bricks(half: Vector2, low: float, high: float) -> void:
	edge = 0.0
	var rows := floori((high - low) / .078)
	for side in 4:
		var out := half.x if side % 2 else half.y
		var room := (half.y if side % 2 else half.x) - .125
		frame.basis = Basis(Vector3.UP, side * PI / 2)
		for i in 3:
			var spot: Vector2 = [Vector2(-.7, .15), Vector2(.3, .5), Vector2(-.35, .85), Vector2(.8, .7), Vector2(-.1, .3)][(side * 2 + i) % 5]
			box(Vector3(spot.x * room, low + (floori(spot.y * rows) + .5) * .078, out), Vector3(.2, .064, .016),
					BRICK.lightened(.14) if (side + i) % 3 == 0 else BRICK.darkened(.16))
	frame = Transform3D.IDENTITY


# A steel flue: a flashing at the foot, a pipe with a joint, and a hat on three legs.
func flue() -> void:
	turn(Vector3.ZERO, Vector3.UP, [METAL.darkened(.2), Vector2(.20, 0), Vector2(.19, .02), Vector2(.096, .20), METAL, Vector2(.08, .20),
			Vector2(.08, .56), Vector2(.088, .565), Vector2(.088, .61), Vector2(.08, .615), Vector2(.08, .87), HOLLOW, Vector2(.072, .87),
			Vector2(.068, .80), Vector2(0, .80)], 24)
	for i in 3:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 3) * .082
		strut(out + Vector3.UP * .82, out * 1.15 + Vector3.UP * .96, .008, METAL, 8)
	turn(Vector3.UP * .95, Vector3.UP, [INK, Vector2(0, .012), Vector2(.140, 0), Vector2(.148, .012), Vector2(.022, .080), Vector2(0, .10)], 28)


# The air handler of a flat roof: a steel cabinet on a curb with louvres in front, a door at the side and a fan under a
# guard. The origin is the middle of the cabinet.
func cooler() -> void:
	var light := METAL.lightened(.32)
	post(Vector3.ZERO, [METAL.darkened(.25), Vector3(.735, -.485, .01), Vector3(.735, -.36, .01), Vector3(.715, -.34, .01),
			METAL, Vector3(.70, -.34, .018), Vector3(.70, .44, .018)], .23)
	post(Vector3.UP * .5, [light, Vector3(.60, -.065, .012), Vector3(.757, -.065, .012), Vector3(.765, -.055, .012),
			Vector3(.765, .045, .012), Vector3(.755, .06, .012), Vector3(.735, .065, .012), Vector3(0, .075, 0)], .235)
	_louvres(Rect2(-.78, -.27, 1.56, .64), .70, 6, METAL)
	frame.basis = Basis(Vector3.UP, -PI / 2)
	casing(Rect2(-.50, -.27, 1.0, .64), [METAL, Vector2(0, .925), Vector2(0, .940), Vector2(-.006, .946), Vector2(-INF, .946)])
	pipe(bend([Vector3(.38, -.06, .94), Vector3(.38, -.06, .985), Vector3(.38, .14, .985), Vector3(.38, .14, .94)], .022, .8),
			.011, .011, light, 6)
	for y: float in [-.16, .26]:
		box(Vector3(-.50, y, .944), Vector3(.05, .09, .02), light)
	frame = Transform3D.IDENTITY
	turn(Vector3.UP * .565, Vector3.UP, [METAL, Vector2(.47, 0), Vector2(.47, .095), Vector2(.46, .108), Vector2(.435, .108),
			Vector2(.425, .095), HOLLOW, Vector2(.42, .012), Vector2(0, .012)], 40)
	edge = 0.0
	for i in 4:
		frame = Transform3D(Basis(Vector3.UP, TAU * i / 4 + .3) * Basis(Vector3.RIGHT, .4), Vector3.UP * .615)
		box(Vector3(.22, 0, 0), Vector3(.34, .010, .19), light)
	frame = Transform3D.IDENTITY
	turn(Vector3.UP * .575, Vector3.UP, [METAL, Vector2(.075, 0), Vector2(.075, .06), Vector2(.060, .075), Vector2(0, .08)], 18)
	for i in 3:
		var out := Vector3.RIGHT.rotated(Vector3.UP, PI * i / 3) * .445
		strut(out + Vector3.UP * .672, Vector3.UP * .672 - out, .008, METAL, 8)
	hoop(Vector3.UP * .672, Vector3.UP, .25, .008, METAL, 32, 5)


# Thick blades in a frame, in front of the dark. They lean so little that no snow stays on them and their ends make no
# saw teeth beside the frame. `z`: how far out the wall is.
func _louvres(hole: Rect2, z: float, rows: int, tint: Color) -> void:
	casing(hole, [tint, Vector2(.036, z - .012), Vector2(.036, z + .022), Vector2(.030, z + .028), Vector2(.005, z + .028),
			Vector2(0, z + .022), Vector2(0, z)])
	panel(hole.get_center().x, hole.get_center().y, z + .002, hole.size.x, hole.size.y, INK)
	var pitch := hole.size.y / rows
	for i in rows:
		var low := Vector3(hole.position.x, hole.position.y + (i + .16) * pitch, z + .022)
		var high := low + Vector3(0, pitch * .74, -.006)
		var back := Vector3(low.x, low.y, z + .002)
		var run := Vector3.RIGHT * hole.size.x
		face(low, low + run, high + run, tint.lightened(.1), high)
		face(back, back + run, low + run, tint, low)


# The louvres high in a gable, on the box that Grammar.vent() hangs there.
func vent(tint: Color) -> void:
	_louvres(Rect2(-.21, -.18, .42, .36), .060, 4, tint)


# Glass in a light frame with bars, on a steel curb. The origin is the middle of the curb.
func skylight(width: float) -> void:
	var light := METAL.lightened(.32)
	post(Vector3.ZERO, [METAL, Vector3(.785, -.115, .01), Vector3(.785, .075, .01), Vector3(.768, .095, .01), light, Vector3(.768, .095, .012),
			Vector3(.768, .165, .012), Vector3(.752, .184, .012), Vector3(.715, .19, .012), Vector3(.705, .18, .012),
			PANE, Vector3(.70, .176, .012), Vector3(0, .176, 0)], width / 2 - .785)
	var fields := maxi(2, roundi(width / .62))
	for i in range(1, fields):
		box(Vector3(lerpf(.08 - width / 2, width / 2 - .08, i / float(fields)), .182, 0), Vector3(.045, .03, 1.42), light)
	box(Vector3.UP * .180, Vector3(width - .16, .026, .036), light)


# The hut over the top of the stairs.
func stairs(wall: Color, roof: Color) -> void:
	var leaf := roof.lightened(.19)
	box(Vector3.UP, Vector3(1.4, 2.1, 2.2), wall)
	# The felt of the roof is turned up round the foot.
	post(Vector3.ZERO, [roof.darkened(.17), Vector3(1.125, 0, .01), Vector3(1.125, .17, .01), Vector3(1.10, .185, .01)], -.4)
	frame = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.48, -1.10))
	_louvres(Rect2(-.27, -.19, .54, .38), 0, 4, METAL)
	frame = Transform3D.IDENTITY
	post(Vector3.ZERO, [roof, Vector3(1.10, 2.045, .01), Vector3(1.155, 2.05, .01), Vector3(1.165, 2.06, .01), Vector3(1.165, 2.145, .01),
			Vector3(1.145, 2.17, .01), Vector3(0, 2.20, 0)], -.4)
	frame.origin = Vector3(0, .05, 1.10)
	for side: float in [-1.0, 1.0]:
		box(Vector3(side * .34, .90, .035), Vector3(.07, 1.80, .09), INK)
	box(Vector3(0, 1.84, .045), Vector3(.82, .08, .11), INK)
	box(Vector3(0, -.02, .055), Vector3(.82, .07, .13), METAL)     # the step
	var field := Rect2(-.21, 1.02, .42, .55)
	pierced(0, .90, .035, .62, 1.80, leaf, [field])
	casing(field, [leaf, Vector2(.012, .034), Vector2(.008, .044), Vector2(0, .044), Vector2(-.008, .028),
			leaf.darkened(.22), Vector2(-INF, .028)])
	turn(Vector3(.23, .93, .035), Vector3.BACK, [GOLD, Vector2(.036, 0), Vector2(.034, .008), Vector2(.014, .012), Vector2(.014, .03),
			Vector2(.030, .042), Vector2(.034, .056), Vector2(.026, .072), Vector2(0, .078)], 16)
	frame = Transform3D.IDENTITY


# A timber water tank on a steel stand under a shallow cone lid.
func tank(roof: Color) -> void:
	for x: float in [-.55, .55]:
		for z: float in [-.55, .55]:
			post(Vector3(x, 0, z), [METAL.darkened(.2), Vector3(.12, 0, .01), Vector3(.12, .03, .01), METAL, Vector3(.065, .032, .012),
					Vector3(.065, .87, .012)])
	edge = .012
	box(Vector3.UP * .92, Vector3(1.75, .1, 1.75), TIMBER.darkened(.3))
	# Flat staves with a groove between them, as a cooper sets them.
	var low := Vector3.UP * .96
	var high := Vector3.UP * 2.56
	for i in 24:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * (i + .06) / 24) * .92
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + .94) / 24) * .92
		var joint := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / 24) * .902
		var next := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1.06) / 24) * .92
		face(low + a, low + b, high + b, TIMBER.darkened(.07 * (i % 2)), high + a)
		face(low + b, low + joint, high + joint, TIMBER.darkened(.3), high + b)
		face(low + joint, low + next, high + next, TIMBER.darkened(.3), high + joint)
	turn(Vector3.UP * 2.5, Vector3.UP, [TIMBER.darkened(.4), Vector2(.91, .045), Vector2(1.03, .045), roof.darkened(.1),
			Vector2(1.045, .05), Vector2(1.052, .065), Vector2(1.04, .085), Vector2(.15, .465), Vector2(.13, .475), Vector2(.13, .51),
			Vector2(.10, .535), Vector2(0, .545)], 32)


# Its hoops, the seams of the lid, the braces, the ladder and the pipe down into the house.
func tank_iron(roof: Color) -> void:
	edge = 0.0     # the lugs are small, and nobody comes near them
	for y: float in [1.05, 1.42, 1.90, 2.34]:
		turn(Vector3.UP * y, Vector3.UP, [METAL, Vector2(.915, 0), Vector2(.938, .008), Vector2(.938, .056), Vector2(.915, .064)], 32)
		frame = Transform3D(Basis(Vector3.UP, .6), Vector3.ZERO)
		box(Vector3(0, y + .032, .945), Vector3(.13, .048, .035), METAL.darkened(.15))
		frame = Transform3D.IDENTITY
	for i in 8:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * (i + .5) / 8)
		strut(out * 1.035 + Vector3.UP * 2.588, out * .14 + Vector3.UP * 2.972, .013, roof.darkened(.2))
	for i in 4:
		var side := Vector3.BACK.rotated(Vector3.UP, TAU * i / 4) * .55
		var along := Vector3.UP.cross(side)
		strut(side - along + Vector3.UP * .06, side + along + Vector3.UP * .84, .014, METAL)
		strut(side + along + Vector3.UP * .06, side - along + Vector3.UP * .84, .014, METAL)
	strut(Vector3.ZERO, Vector3.UP * .88, .055, METAL, 14)
	for x: float in [-.19, .19]:
		pipe(bend([Vector3(x, 0, 1.10), Vector3(x, 2.92, 1.10), Vector3(x, 2.92, .80), Vector3(x, 2.68, .80)], .1, .4), .015, .015, METAL, 8)
	for i in 9:
		strut(Vector3(-.19, .24 + i * .29, 1.10), Vector3(.19, .24 + i * .29, 1.10), .012, METAL)


# --- downpipes --------------------------------------------------------------------------------------

# The rolled lip of a trough and the straps that hold it, in the frame of the fascia it hangs from.
func gutter(width: float, light: Color) -> void:
	rod(Vector3(-width / 2 - .005, .060, .083), Vector3(width / 2 + .005, .060, .083), .016, light, 10)
	var straps := maxi(2, roundi(width / 3.0))
	# A strap is a slice of the same trough, eight millimetres thicker. The outer two close its ends.
	var back := Vector2(-.085, -.0215)
	var section := TROUGH.map(func(p: Vector2) -> Vector2: return back + (p - back) * Vector2(1.05, 1.11))
	for i in straps + 1:
		moulding(Vector3(lerpf(-width / 2 - .004, width / 2 - .036, i / float(straps)), 0, 0), .04, section, light, 1)


# The line of a downpipe that ends .115 above the ground. Two bends bring the water back under the eave. `step`: the most
# a bend turns from one ring to the next.
static func fall(h: float, out: float, step := .26) -> PackedVector3Array:
	if out <= 0.0:
		return PackedVector3Array([Vector3(0, .115, 0), Vector3(0, h - .06, 0)])
	return bend([Vector3(0, .115, 0), Vector3(0, h - .44, 0), Vector3(0, h - .19, out), Vector3(0, h - .06, out)], .11, step)


# The pipe, with a bead at its mouth, a sleeve at each joint and a collar under the gutter.
func spout(h: float, out: float, tint: Color) -> void:
	var path := fall(h, out)
	var stops := [HOLLOW, Vector2.ZERO, Vector2(.052, 0), tint.lightened(.18), Vector2(.062, 0),
			Vector2(.070, .004), Vector2(.073, .012), Vector2(.070, .021), Vector2(.0615, .026), tint, Vector2(.0615, .026)]
	var joints := maxi(1, floori(h / 2.4))
	for i in joints:
		var y := (h - .5) * (i + .72) / joints
		stops.append_array([Vector2(.0615, y), Vector2(.068, y + .005), Vector2(.068, y + .07), Vector2(.0615, y + .076)])
	stops.append(Vector2(.0615, length(path)))
	sweep(path, stops, 16)
	turn(Vector3(0, h - .145, out), Vector3.UP, [tint, Vector2(.0615, 0), Vector2(.073, .008), Vector2(.077, .029),
			Vector2(.073, .050), Vector2(.0615, .058)], 16)


# A strap round the pipe, and the pin that holds it off the wall, which is `gap` behind. `near`: one can stand beside it,
# and sees the soft ears and the bolts that close it.
func strap(band: Color, pin: Color, near: bool, gap: float) -> void:
	turn(Vector3.DOWN * .022, Vector3.UP, [band, Vector2(.061, 0), Vector2(.070, .004), Vector2(.070, .040), Vector2(.061, .044)],
			24 if near else 16)
	strut(Vector3(0, 0, -.06), Vector3(0, 0, -gap), .013, pin, 8)
	turn(Vector3(0, 0, -gap), Vector3.BACK, [pin, Vector2(.036, 0), Vector2(.033, .012), Vector2(0, .014)], 14)
	edge = .004 if near else 0.0
	box(Vector3.ZERO, Vector3(.190, .036, .016), band)     # both ears. The rest is inside the pipe.
	if near:
		for side: float in [-1.0, 1.0]:
			turn(Vector3(side * .083, 0, .008), Vector3.BACK, [pin, Vector2(.0085, 0), Vector2(.0075, .004), Vector2(0, .006)], 8)


# A round iron collar in a splash ring. The hole is only a dark dish: any deeper and the lawn would show inside it.
func collar() -> void:
	turn(Vector3.ZERO, Vector3.UP, [Color("#a49fa8"), Vector2(.226, -.02), Vector2(.226, .010), Color("#c2bdc4"),
			Vector2(.222, .022), Vector2(.209, .031), Vector2(.156, .031), INK, Vector2(.147, .040),
			Color("#5d6073"), Vector2(.138, .047), Vector2(.098, .047), HOLLOW, Vector2(0, .010)], 28)
