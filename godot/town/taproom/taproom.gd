# Local details for the PC town's Classic tavern. All scenery is static.
extends Node3D

const Solids := preload("res://town/exteriors/solids.gd")
const Tavern := preload("res://town/fronts/tavern.gd")
const GLASS := [Color("268968"), Color("384779"), Color("86a544"), Color("206885"), Color("a35237")]
const PAPER := [Color("ffde95"), Color("98d8cd"), Color("aad4ed"), Color("e79b76")]
const TRIM := Color("74332d")
const LIP := Color("af5736")
const CORK := Color("212335")
const PALE := Color("efd5ad")
const RED := Color("d13a31")
const GOLD := Color("edae50")
const WIRE := Color("a19bb7")
const MADE := {
	TRIM: "oak", LIP: "oak", Color("75392d"): "oak", Color("552523"): "oak", Color("9b4830"): "oak",
	# GLASS, PAPER and the caps of the bottles.
	Color("268968"): "glass", Color("384779"): "glass", Color("86a544"): "glass", Color("206885"): "glass",
	Color("a35237"): "glass",
	Color("ffde95"): "paper", Color("98d8cd"): "paper", Color("aad4ed"): "paper", Color("e79b76"): "paper",
	Color("cc6842"): "painted_metal", Color("e8ad73"): "painted_metal",
	# The dart board.
	CORK: "cork", PALE: "cork", RED: "cork", Color("27855c"): "cork", GOLD: "cork", WIRE: "steel",
	# The piping and the buttons of the booths.
	Color("e49a89"): "linen", Color("ee7783"): "linen", Color("952549"): "linen",
	# The floor, like the rooms behind it. The grout stays plain.
	Color("536c91"): "lino", Color("4a6387"): "lino"
}

# Sections of the mouldings, as in tavern.gd: (out from the opening or up, towards the room). The inner edge of a
# window casing laps over the edge of the wall, right up to the glass.
const CASING := [Vector2(.072, -.004), Vector2(.072, .076), Vector2(.069, .085), Vector2(.061, .091), Vector2(.044, .092),
		Vector2(.006, .092), Vector2(.002, .089), Vector2(0, .083), Vector2(0, .030), Vector2(-.006, .017),
		Vector2(-.014, .010), Vector2(-.024, .008), Vector2(-.024, .001)]
const BEAD := [Vector2(.037, .088), Vector2(.037, .104), Vector2(.033, .111), Vector2(.026, .1145), Vector2(.020, .1145),
		Vector2(.013, .111), Vector2(.009, .104), Vector2(.009, .088)]
const SILL := [Vector2(0, -.004), Vector2(.084, -.004), Vector2(.084, .149), Vector2(.080, .156), Vector2(.008, .156), Vector2(.002, .153), Vector2(0, .146)]
const NOSE := [Vector2(.046, .150), Vector2(.074, .150), Vector2(.074, .166), Vector2(.070, .175), Vector2(.063, .180),
		Vector2(.057, .180), Vector2(.050, .175), Vector2(.046, .166)]
const STOP := [Vector2(0, -.002), Vector2(.026, -.002), Vector2(.026, .007), Vector2(.014, .011), Vector2(.005, .019), Vector2(0, .030)]
const JAMB := [Vector2(.068, -.004), Vector2(.068, .120), Vector2(.064, .130), Vector2(.055, .135), Vector2(.040, .136),
		Vector2(.031, .132), Vector2(.026, .123), Vector2(.020, .116), Vector2(.010, .112), Vector2(.003, .108), Vector2(0, .100), Vector2(0, -.004)]
const SKIRTING := [Vector2(0, -.002), Vector2(.120, -.002), Vector2(.120, .040), Vector2(.115, .051), Vector2(.105, .057),
		Vector2(.097, .064), Vector2(.088, .070), Vector2(.076, .072), Vector2(0, .072)]
const RAIL := [Vector2(0, -.002), Vector2(.070, -.002), Vector2(.070, .058), Vector2(.067, .069), Vector2(.059, .075), Vector2(.048, .077),
		Vector2(.037, .075), Vector2(.029, .069), Vector2(.026, .060), Vector2(.018, .053), Vector2(.008, .048), Vector2(0, .046)]
const FRAME := [Vector2(.036, -.002), Vector2(.036, .108), Vector2(.033, .118), Vector2(.026, .124), Vector2(.016, .125),
		Vector2(.008, .121), Vector2(.004, .114), Vector2(0, .110), Vector2(0, .100)]
const DRIP := [Vector2(0, -.002), Vector2(.024, -.002), Vector2(.024, .100), Vector2(.018, .096), Vector2(.012, .087), Vector2(.007, .078), Vector2(0, .074)]
const NOSING := [Vector2(-.008, -.004), Vector2(.008, -.004), Vector2(.008, .002), Vector2(.0065, .0065), Vector2(.003, .009),
		Vector2(-.003, .009), Vector2(-.0065, .0065), Vector2(-.008, .002)]
# Where the body of a bottle runs into its neck, in parts of its radius and its height: round shoulders, a long
# slope, or square shoulders.
const SHOULDERS := [
	[Vector3(1, .545, 0), Vector3(.982, .588, 0), Vector3(.89, .635, 0), Vector3(.71, .670, 0), Vector3(.52, .694, 0), Vector3(.42, .722, 0), Vector3(.39, .765, 0)],
	[Vector3(1, .530, 0), Vector3(.965, .587, 0), Vector3(.85, .642, 0), Vector3(.68, .694, 0), Vector3(.52, .746, 0), Vector3(.42, .800, 0), Vector3(.39, .860, 0)],
	[Vector3(1, .592, 0), Vector3(.980, .622, 0), Vector3(.89, .645, 0), Vector3(.71, .659, 0), Vector3(.52, .669, 0), Vector3(.42, .688, 0), Vector3(.39, .722, 0)]]


func setup(app: Node, lots: Array) -> void:
	for lot: Dictionary in lots:
		if lot.id != "moes":
			continue
		global_transform = app.house.get_node("moes").global_transform
		var b := Solids.new()
		b.made = MADE
		_cabinet(b, 2.787, 0)
		_cabinet(b, 6.813, 2)
		_booths(b)
		_tile(b)
		# From here on +Z points into the room.
		b.frame = Transform3D(Basis(Vector3.UP, PI), Vector3(4.8, 0, 0))
		_windows(b, [-2.06, 0.0, 2.06])
		b.frame = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(9.6, 0, -3.8))
		_windows(b, [-1.95])
		_windows(b, [1.95])
		_doorway(b)
		b.frame = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0, -3.8))
		_rear_wall(b)
		_dart_board(b, Vector3(-2.95, 1.648, 0))
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = .86
		b.bake(self, "Bar joinery and tile", paint, 24.0)
		if Settings.pc_detail:
			# The mirror behind the bar draws what is in the room (behaviours/mirror.gd). It is told of what is not:
			# this joinery, the front door, and the leaded lights, which are part of the street.
			var door: MeshInstance3D = app.get_node("Tavern entrance").leaf.get_child(0)
			app.house.get_node("moes").set_meta("mirrored", [[(get_child(-1) as MeshInstance3D).mesh, global_transform],
					[door.mesh, door], [Tavern.leaded_lights(app.shells.lights), Transform3D.IDENTITY]])
		return


# This is the landmark straight ahead from the street.
func _rear_wall(b: Solids) -> void:
	# Carry the wainscot behind the narrow beads, up to the door casing.
	for s: float in [-1, 1]:
		var x := s*2.19
		for i in 16:    # upright boards
			b.panel(x + (i - 7.5)*.19875, .49, .034, .19875, .98, Color("75392d"))
		Tavern.run(b, Vector3(x - 1.59, 0, 0), Vector3(x + 1.59, 0, 0), SKIRTING, Color("552523"), .003)
		Tavern.run(b, Vector3(x - 1.59, .945, 0), Vector3(x + 1.59, .945, 0), RAIL, Color("9b4830"), .003)
	# Its lower edge also covers the small sign of the study.
	Tavern.moulding(b, Rect2(-.594, 2.2, 1.188, .27), FRAME, TRIM)
	Tavern.run(b, Vector3(-.634, 2.146, 0), Vector3(.634, 2.146, 0), DRIP, TRIM, .003)
	b.panel(0, 2.335, .108, 1.19, .272, Color("ffdd9d"))
	var base := b.frame
	b.frame = base.translated_local(Vector3(0, 2.335, .108))
	Tavern.letters(b, "REST ROOMS", 1.094, .205, [Color("441e28"), Vector2(0, -.001), Vector2(0, .005), Vector2(.002, .008)])
	b.frame = base


# The study has a plain board here, and this one fits over it: a deep rim, the numbers, and a wire on every line.
func _dart_board(b: Solids, at: Vector3) -> void:
	b.turn(at, Vector3.BACK, [CORK, Vector2(.345, 0), Vector2(.345, .140), Vector2(.341, .149), Vector2(.333, .153), Vector2(.326, .152),
			Vector2(.321, .149), Vector2(.272, .1505)], 64)
	var face := at + Vector3.BACK*.151
	for i in 60:    # three to a sector
		var a := Vector3.UP.rotated(Vector3.BACK, (i - 1.5)*TAU/60)
		var c := Vector3.UP.rotated(Vector3.BACK, (i - .5)*TAU/60)
		var dark := i%6 < 3
		var start := .047
		for radius: float in [.147, .168, .25, .273]:
			var scores := radius == .168 or radius == .273
			var tint := (RED if dark else Color("27855c")) if scores else (CORK if dark else PALE)
			b.face(face + a*start, face + a*radius, face + c*radius, tint, face + c*start)
			start = radius
	b.turn(face, Vector3.BACK, [GOLD, Vector2(.049, -.002), Vector2(.049, .001), Vector2(.046, .002), Vector2(.0235, .002),
			RED, Vector2(.0235, .003), Vector2(.020, .004), Vector2(0, .0045)], 32)
	var base := b.frame
	b.frame = base * Transform3D(Basis(Vector3.BACK, TAU/120), face + Vector3.BACK*.0004)    # corner on corner with the fields
	for radius: float in [.049, .147, .168, .25, .273, .3205]:    # the last one carries the numbers
		b.hoop(Vector3.ZERO, Vector3.BACK, radius, .0012, WIRE, 60, 4)
	b.frame = base
	for i in 20:
		var line := Vector3.UP.rotated(Vector3.BACK, (i + .5)*TAU/20)
		b.strut(face + line*.049 + Vector3.BACK*.0004, face + line*.286 + Vector3.BACK*.0004, .0012, WIRE, 4)
		b.frame = base.translated_local(face + Vector3.UP.rotated(Vector3.BACK, -i*TAU/20)*.299)
		var worth: int = [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5][i]
		Tavern.letters(b, str(worth), .036, .027, [PALE, Vector2.ZERO], Vector2.ONE, 4.0)
		b.frame = base


# Leave the glass to the street mesh: a single sheet is visible both ways. The casings of a row stand on one
# sill. They stop below the signs and above the upholstered booth caps.
func _windows(b: Solids, row: Array) -> void:
	var from := Vector3(row[0] - 1.025, 1.130, 0)
	var to := Vector3(row[-1] + 1.025, 1.130, 0)
	Tavern.run(b, from, to, SILL, TRIM)
	Tavern.run(b, from, to, NOSE, LIP)
	for x: float in row:
		var hole := Rect2(x - .94, 1.21, 1.88, 1.04)
		Tavern.moulding(b, hole, CASING, TRIM, true)
		Tavern.moulding(b, hole, BEAD, LIP, true)
		Tavern.run(b, Vector3(x - .94, 1.213, 0), Vector3(x + .94, 1.213, 0), STOP, TRIM, .001)
		if x != row[0]:    # a strip closes the joint with the last one
			b.edge = .003
			b.box(Vector3(x - 1.03, 1.767, .035), Vector3(.042, 1.108, .072), TRIM)
			b.edge = 0


# Inside the front door: a casing, a board along its outer side and a block at its foot.
func _doorway(b: Solids) -> void:
	Tavern.moulding(b, Rect2(-.75, 0, 1.5, 2.3), JAMB, TRIM, true)
	b.edge = .005
	for s: float in [-1, 1]:
		b.box(Vector3(s*.833, 1.184, .046), Vector3(.034, 2.368, .100), TRIM)
		b.box(Vector3(s*.800, .1, .069), Vector3(.104, .2, .146), TRIM)
	b.edge = 0


# Each display sits against a frosted panel inside its existing frame.
# The bottom shelf stops short of the worktop edge.
func _cabinet(b: Solids, x: float, offset: int) -> void:
	b.panel(x, 1.695, -7.135, .504, 1.362, Color("271b2d"))
	b.edge = .003
	for side: float in [-1, 1]:
		b.box(Vector3(x+side*.246, 1.695, -7.077), Vector3(.012, 1.362, .12), TRIM)
	for row in 3:
		var y := 1.056 + row*.448
		b.box(Vector3(x, y-.021, -7.077), Vector3(.48, .042, .12), TRIM)
		Tavern.run(b, Vector3(x-.241, y-.009, -7.018), Vector3(x+.241, y-.009, -7.018), NOSING, LIP, .002)
		for slot in 4:
			var k := offset + row*4 + slot
			var height := .285 + .021*((k*3)%5)
			var radius := .042 if k%3 else .049
			var foot := Vector3(x+(slot-1.5)*.113, y, -7.076)
			_bottle(b, foot, k%3, radius, height, GLASS[k%5], PAPER[(k+row)%4])
	b.edge = 0


func _bottle(b: Solids, foot: Vector3, kind: int, r: float, h: float, glass: Color, label: Color) -> void:
	var shape := [glass, Vector2(.88, 0), Vector2(.97, .009), Vector2(1, .028), Vector2(1, .140), label, Vector2(1.016, .140), Vector2(1.016, .500), glass]
	for p in Solids.flow(SHOULDERS[kind], 2):
		shape.push_back(Vector2(p.x, p.y))
	shape.append_array([Vector2(.39, .900), label, Vector2(.41, .900), Vector2(.41, .932), Color("cc6842"), Vector2(.47, .932), Vector2(.48, .940),
			Vector2(.48, .985), Vector2(.45, .998), Color("e8ad73"), Vector2(.42, 1), Vector2(0, 1)])
	for i in shape.size():
		if shape[i] is Vector2:
			shape[i] *= Vector2(r, h)
	b.turn(foot, Vector3.UP, shape, 20)
	# The print bends round with the label, in the colour of the glass: a line round each edge, a bar, and a disc, a
	# diamond or a star. The lines are (how many of the 20 sides they reach left and right, height, width).
	b.made = {}
	var first := b._points.size()
	for line: Vector3 in [Vector3(10, .162, .009), Vector3(2, .215, .019), Vector3(10, .478, .009)]:
		for i in range(-int(line.x), int(line.x)):
			var a := i*TAU/20
			var c := (i+1)*TAU/20
			var low := (line.y - line.z*.5)*h
			var high := (line.y + line.z*.5)*h
			var paper := r*1.016 + .0004
			b.face(_wrap(foot, paper, a, low), _wrap(foot, paper, c, low), _wrap(foot, paper, c, high), glass, _wrap(foot, paper, a, high))
	r = r*1.016 + .0012    # the straight sides of a star cut across the bend
	var corners: int = [24, 8, 10][kind]
	var size := .062*h
	for i in corners:
		var a := Vector2.from_angle(PI*.5 + TAU*i/corners)*size
		var c := Vector2.from_angle(PI*.5 + TAU*(i+1)/corners)*size
		if kind:
			var inner: float = [1.0, .707, .45][kind]
			if i%2:
				a *= inner
			else:
				c *= inner
		var middle := .345*h
		var p := [_wrap(foot, r, a.x/r, middle+a.y), _wrap(foot, r, c.x/r, middle+c.y), _wrap(foot, r, a.x*.5/r, middle+a.y*.5), _wrap(foot, r, c.x*.5/r, middle+c.y*.5)]
		b.face(p[2], p[0], p[1], glass, p[3])
		b.face(_wrap(foot, r, 0, middle), p[2], p[3], glass)
	for i in range(first, b._points.size()):    # as round in the light as the label
		b._normals[i] = (b._points[i] - b.frame * foot).slide(b.frame.basis.y).normalized()
	b.made = MADE


# A point on a bottle's label, by its angle from the front.
static func _wrap(foot: Vector3, r: float, angle: float, y: float) -> Vector3:
	return foot + Vector3(sin(angle)*r, y, cos(angle)*r)


# Piping and cloth-covered buttons on the six channelled backrests.
func _booths(b: Solids) -> void:
	var back := Solids.new()
	back.made = MADE
	# The pads stand 41 mm proud of the seams between them, and the cord follows them down.
	var line := [Vector3(-.026, 1.024, .487)]
	for channel in 5:
		var z := .4 - channel*.2
		if channel > 0:
			line.push_back(Vector3(-.038, 1.024, z + .1))
		line.push_back(Vector3(.002, 1.024, z + .0585))
		line.push_back(Vector3(.002, 1.024, z - .0585))
		back.turn(Vector3(.001, .805, z), Vector3.RIGHT, [Color("952549"), Vector2(.0185, -.003), Vector2(.0180, .001), Vector2(.0155, .0035),
				Color("ee7783"), Vector2(.0145, .003), Vector2(.0135, .0075), Vector2(.0095, .0108), Vector2(.0045, .0122), Vector2(0, .0124)], 16)
	line.push_back(Vector3(-.026, 1.024, -.487))
	var cord := Solids.bend(line, .014)
	var far := Solids.length(cord)
	back.sweep(cord, [Color("e49a89"), Vector2.ZERO, Vector2(.0045, .0012), Vector2(.0065, .005), Vector2(.0065, far - .005),
			Vector2(.0045, far - .0012), Vector2(0, far)], 8, Vector2.ONE, Vector3.UP)
	for x: float in [1.931, 3.55, 3.991, 5.609, 6.051, 7.67]:
		var turned := 0.0 if x in [1.931, 3.991, 6.051] else PI
		back.stamp(b, Transform3D(Basis(Vector3.UP, turned), Vector3(x, 0, -.582)))


# Dark blue ceramic with a narrow grout reveal. Leave the threshold bare.
func _tile(b: Solids) -> void:
	b.frame = Transform3D(Basis(Vector3.RIGHT, -PI*.5), Vector3(0, .002, 0))
	b.panel(4.8, 3.8, 0, 9.54, 7.54, Color("142440"))
	var tiles: Array[Solids] = []
	for tint: Color in [Color("536c91"), Color("4a6387")]:
		var tile := Solids.new()
		tile.made = MADE
		var half := Vector2(.589, .569)*.5
		Tavern.rise(tile, PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]),
				[tint.lightened(.12), Vector2.ZERO, Vector2(.005, .0025), tint])    # a worn edge
		tiles.push_back(tile)
	for column in 16:
		for row in 13:
			tiles[0 if (column*3+row)%7 == 0 else 1].stamp(b, Transform3D(Basis.IDENTITY, Vector3(.3+column*.6, .32+row*.58, 0)))
