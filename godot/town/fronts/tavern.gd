# The tavern on Walnut Street. Local +Z faces the curb. The parts at the end of this file, mouldings, beams and
# solid letters, also serve the music store next door (king_toots.gd) and the bar inside (taproom.gd).
extends RefCounted

const Batch := preload("res://town/exteriors/batch.gd")
const Solids := preload("res://town/exteriors/solids.gd")
const WOOD := Color("723b77")
const EDGE := Color("361e40")
const STONE := Color("e2ae99")
const MORTAR := Color("b17a68")
const LETTER := Color("231728")
const PINK := Color("b16b93")
const BRICK := Color("c07843")
const BED := Color("814338")    # the mortar round the bricks
# What the colours are painted on (docs/materials.md): the timber front and the bricks behind the plaster. The wall,
# the name and its board stay plain: a gloss would turn black letters grey in the sun.
const MADE := {WOOD: "painted_wood", EDGE: "painted_wood", PINK: "painted_wood", BRICK: "brick"}

# Sections of the mouldings. Those round an opening are (out from its edge, towards the street), the others
# (left of the way they run, towards the street).
const BOX := [Vector2(.087, -.005), Vector2(.087, .121), Vector2(.080, .129), Vector2(.008, .129), Vector2(0, .121), Vector2(0, -.005)]
const CASING := [Vector2(.081, .124), Vector2(.081, .149), Vector2(.078, .157), Vector2(.071, .162), Vector2(.052, .162),
		Vector2(.047, .160), Vector2(.044, .155), Vector2(.037, .153), Vector2(.030, .149), Vector2(.026, .142), Vector2(.025, .124)]
const GLAZING := [Vector2(0, -.0655), Vector2(0, .006), Vector2(-.007, .004), Vector2(-.014, -.002), Vector2(-.019, -.011),
		Vector2(-.021, -.022), Vector2(-.021, -.048), Vector2(-.019, -.057), Vector2(-.014, -.063), Vector2(-.007, -.0655)]
const SILL := [Vector2(-.117, .118), Vector2(-.041, .118), Vector2(-.041, .165), Vector2(-.049, .213), Vector2(-.054, .225),
		Vector2(-.063, .231), Vector2(-.074, .233), Vector2(-.098, .233), Vector2(-.109, .230), Vector2(-.115, .223), Vector2(-.117, .213)]
const BRACKET := [Vector2(-.310, -.01), Vector2(-.110, -.01), Vector2(-.110, .186), Vector2(-.139, .186), Vector2(-.143, .182),
		Vector2(-.144, .168), Vector2(-.151, .146), Vector2(-.165, .123), Vector2(-.184, .103), Vector2(-.207, .089),
		Vector2(-.231, .081), Vector2(-.254, .077), Vector2(-.274, .070), Vector2(-.291, .058), Vector2(-.303, .041), Vector2(-.309, .020)]
const PLINTH := [Vector2(0, -.01), Vector2(.240, -.01), Vector2(.240, .006), Vector2(.234, .020), Vector2(.222, .031),
		Vector2(.205, .037), Vector2(.186, .040), Vector2(0, .040)]
const FLUTES := [Vector2(-.0765, .080), Vector2(.0765, .080), Vector2(.0765, .111), Vector2(.0735, .117), Vector2(.0675, .119),
		Vector2(.057, .119), Vector2(.052, .1115), Vector2(.043, .109), Vector2(.034, .1115), Vector2(.029, .119),
		Vector2(.014, .119), Vector2(.009, .1115), Vector2(0, .109), Vector2(-.009, .1115), Vector2(-.014, .119),
		Vector2(-.029, .119), Vector2(-.034, .1115), Vector2(-.043, .109), Vector2(-.052, .1115), Vector2(-.057, .119),
		Vector2(-.0675, .119), Vector2(-.0735, .117), Vector2(-.0765, .111)]
const HOOD := [Vector2(-.030, .13), Vector2(.036, .13), Vector2(.036, .160), Vector2(.032, .167), Vector2(.024, .170),
		Vector2(.014, .169), Vector2(.006, .163), Vector2(-.002, .156), Vector2(-.014, .152), Vector2(-.026, .150), Vector2(-.030, .146)]
const BEAD := [Vector2(-.014, -.01), Vector2(.014, -.01), Vector2(.0135, .004), Vector2(.0095, .010), Vector2(.0035, .0135),
		Vector2(-.0035, .0135), Vector2(-.0095, .010), Vector2(-.0135, .004)]
# The sign: a raised frame round the board, and a thin line inside it.
const RAISED := [Vector2(.051, .355), Vector2(.051, .379), Vector2(.047, .388), Vector2(.038, .392), Vector2(.022, .392),
		Vector2(.015, .389), Vector2(.012, .383), Vector2(.006, .380), Vector2(0, .377), Vector2(0, .355)]
const LINE := [Vector2(-.026, .37), Vector2(-.026, .3745), Vector2(-.029, .3775), Vector2(-.035, .3775), Vector2(-.038, .3745), Vector2(-.038, .37)]
# Where the plaster has come off round two bricks, counterclockwise.
const BROKEN := [Vector2(-.217, -.034), Vector2(-.196, -.067), Vector2(-.150, -.080), Vector2(-.070, -.074), Vector2(.030, -.086),
		Vector2(.110, -.079), Vector2(.165, -.075), Vector2(.204, -.057), Vector2(.226, -.022), Vector2(.246, .019), Vector2(.276, .048),
		Vector2(.325, .060), Vector2(.390, .060), Vector2(.460, .050), Vector2(.532, .055), Vector2(.576, .080), Vector2(.593, .121),
		Vector2(.585, .172), Vector2(.556, .208), Vector2(.510, .219), Vector2(.440, .213), Vector2(.360, .227), Vector2(.270, .216),
		Vector2(.207, .209), Vector2(.171, .189), Vector2(.150, .155), Vector2(.131, .118), Vector2(.102, .092), Vector2(.050, .081),
		Vector2(-.070, .088), Vector2(-.163, .077), Vector2(-.204, .048), Vector2(-.222, .008)]

var wall: Batch
var trim: Batch
var lamps: Node
static var _frames := {}    # one finished window for each size: all five are alike
static var _hung: Array[Array] = []    # and where they hang: the frame of the wall, the hole


func build(shell: Batch, detail: Batch, lights: Node, w: float, h: float,
		cuts: Array[Rect2], door: float) -> void:
	wall = shell
	trim = detail
	lamps = lights
	for pane in cuts:
		_window(pane)
	cuts.append(Rect2(door-.75, 0, 1.5, 2.3))
	wall.pierced(0, h/2, 0, w, h, STONE, cuts)
	var front := Solids.new()    # throws shadows
	var fine := Solids.new()     # too small for that
	front.made = MADE
	fine.made = MADE
	_casing(front, fine, door)
	for s: float in [-1, 1]:
		var ends := [-w/2, door-.945] if s < 0 else [door+.945, w/2]
		run(front, Vector3(ends[0],0,0), Vector3(ends[1],0,0), PLINTH, MORTAR, .012)
		var patch := _patch(s)
		patch.stamp(wall, Transform3D(Basis.IDENTITY, Vector3(s*2.52,.57,0)))
		# The same patch, turned upside down.
		patch.stamp(wall, Transform3D(Basis(Vector3.BACK,PI), Vector3(s*(1.62 if s < 0 else 2.94)+s*.372,2.82,0)))
	_timber(front, fine, w, h)
	_board(front, fine)
	front.stamp(wall)
	fine.stamp(trim)


# A dark post on each side, with a fluted board between a foot and a turned boss. A hood keeps the rain off the door.
# A thin lining covers the end of the room's wall in the doorway.
func _casing(front: Solids, fine: Solids, door: float) -> void:
	front.box(Vector3(door,2.30,.01), Vector3(1.5,.006,.15), EDGE)
	for s: float in [-1, 1]:
		var x := door+s*.846
		front.edge = 0
		front.box(Vector3(door+s*.75,1.15,.01), Vector3(.006,2.30,.15), EDGE)
		front.edge = .012
		front.box(Vector3(x,1.15,.016), Vector3(.192,2.30,.153), EDGE)
		front.box(Vector3(x,.12,.078), Vector3(.178,.24,.108), WOOD)
		front.box(Vector3(x,2.225,.078), Vector3(.172,.15,.100), WOOD)
		run(front, Vector3(x,2.16,0), Vector3(x,.23,0), FLUTES, WOOD, .003)
		fine.turn(Vector3(x,2.225,.126), Vector3.BACK, [WOOD, Vector2(.052,-.004), Vector2(.052,.005), Vector2(.048,.010),
				Vector2(.041,.011), Vector2(.036,.007), Vector2(.029,.005), Vector2(.024,.009), Vector2(.014,.014), Vector2(0,.0155)], 24)
	front.box(Vector3(door,2.343,.06), Vector3(1.89,.086,.17), EDGE)
	run(front, Vector3(door-.956,2.35,0), Vector3(door+.956,2.35,0), HOOD, WOOD, .005)
	front.edge = 0


# Three timber posts divide the gable. The braces run in behind them and behind the beams, and pegs hold the joints.
func _timber(front: Solids, fine: Solids, w: float, h: float) -> void:
	# Snow lies on what the wall's own boxes turn up under the roof.
	wall.made = MADE
	wall.edge = .016
	wall.box(Vector3(0,h+.085,.055), Vector3(w,.19,.4), WOOD)
	wall.edge = 0
	wall.made = {}    # the next building draws into the same two batches
	front.edge = .014
	front.box(Vector3(0,3.11,.087), Vector3(w,.184,.19), WOOD)
	run(fine, Vector3(-w/2+.004,3.170,.181), Vector3(w/2-.004,3.170,.181), BEAD, PINK, .004)
	var high := h-.095
	var start := Vector2(-w/2+.025,high)
	for i in 3:
		var joint := Vector2((i-1)*w*.25,3.225)
		var end := Vector2(w/2-.025 if i == 2 else joint.x+w*.125,high)
		_brace(front, start, joint)
		_brace(front, joint, end)
		front.box(Vector3(joint.x,3.69,.085), Vector3(.19,.98,.17), WOOD)
		for s: float in [-1, 1]:
			_peg(fine, Vector3(joint.x+s*.046,h+.075,.255))
			_peg(fine, Vector3(joint.x,4.115+s*.030,.170))
			if i != 1:                # the sign hides the middle joint
				_peg(fine, Vector3(joint.x+s*.046,3.090,.182))
		if i < 2:
			_peg(fine, Vector3(end.x,h+.075,.255))
			for s: float in [-1, 1]:
				_peg(fine, Vector3(end.x+s*.11,high-.090,.150))
		start = end
	front.edge = 0


static func _brace(b: Solids, a: Vector2, c: Vector2) -> void:
	var up := Vector2(0,.094)
	var way := a.direction_to(c)
	rise(b, PackedVector2Array([a-up,c-up,c+up,a+up]), [WOOD, Vector2(0,-.003), Vector2(0,.137), Vector2(.004,.146),
			Vector2(.013,.150)], true, Vector3(way.x,way.y,0))


static func _peg(b: Solids, at: Vector3) -> void:
	b.turn(at, Vector3.BACK, [EDGE, Vector2(.017,-.003), Vector2(.017,.004), Vector2(.0145,.0085), Vector2(.008,.0115),
			Vector2(0,.0125)], 12)


# A deep box, a raised frame, and crooked letters that stand on the board. After dark their faces glow.
func _board(front: Solids, fine: Solids) -> void:
	front.edge = .022
	front.box(Vector3(0,2.984,.275), Vector3(2.56,1.136,.18), EDGE)
	front.edge = 0
	var pane := Rect2(-1.19,2.984-.478,2.38,.956)
	moulding(front, pane, RAISED, WOOD)
	moulding(fine, pane, LINE, PINK)
	front.panel(0,2.984,.372,2.38,.956,Color("d69ac3"))
	for i in 4:
		fine.turn(Vector3((1.215 if i % 2 else -1.215),2.984+(.503 if i < 2 else -.503),.391), Vector3.BACK, [EDGE,
				Vector2(.013,-.003), Vector2(.013,.003), Vector2(.011,.0065), Vector2(.006,.0085), Vector2(0,.009)], 12)
	var glyphs := ["M","O","E","'","S"]
	for i in glyphs.size():
		var size := .8 if i != 3 else .36
		var dx: float = [-.805,-.282,.17,.435,.73][i]
		var angle: float = [.058,-.056,.041,-.28,-.08][i]
		var pose := Transform3D(Basis(Vector3.BACK,angle), Vector3(dx*1.005,2.975+(.18 if i == 3 else 0.),.372))
		front.frame = pose
		letters(front, glyphs[i], .67, size, [EDGE, Vector2(-.014,-.002), Vector2(-.014,.013), Vector2(-.010,.018), Vector2(.001,.019),
				LETTER, Vector2(.001,.040), LETTER.lightened(.16), Vector2(.005,.048), Vector2(.013,.052), LETTER], Vector2(.65,1))
		pose = wall.frame * pose
		pose.basis = pose.basis.scaled_local(Vector3(.65,1,1))
		lamps.luminous(pose, glyphs[i], Vector3.BACK*.055, .67, size, Color("ff4945"))
	front.frame = Transform3D.IDENTITY


# The plaster has come away here. Its broken edge swells a little, and two bricks lie behind it in their mortar.
static func _patch(s: float) -> Solids:
	var b := Solids.new()
	b.made = MADE
	var rim := PackedVector2Array()
	var n := BROKEN.size()
	for i in n:
		for j in 3:
			var p: Vector2 = BROKEN[i]
			rim.push_back(p.cubic_interpolate(BROKEN[(i+1)%n], BROKEN[i-1], BROKEN[(i+2)%n], j/3.0) * Vector2(s,1))
	if s < 0:
		rim.reverse()
	rise(b, rim, [STONE, Vector2(-.052,.0003), Vector2(-.036,.0022), Vector2(-.021,.0084), Vector2(-.010,.0155), Vector2(-.003,.0185),
			Vector2(.002,.0168), Vector2(.0045,.0110), Vector2(.0045,.0010)], false)
	fill(b, rim, .003, BED)
	for j in 2:
		var tilt := .014 if j else -.011
		var brick := PackedVector2Array()
		for p in Solids.plate(Vector2(.367,.096), .013, 3):
			# No brick is quite square.
			brick.push_back((p + Vector2(p.y*tilt*4,p.x*tilt)).rotated(tilt) + Vector2(.372*s,.14)*j)
		rise(b, brick, [BRICK if j else BRICK.darkened(.07), Vector2(0,.001), Vector2(0,.0085), Vector2(.0035,.0140), Vector2(.0105,.0165)])
	return b


func side_light(shell: Batch, detail: Batch, lights: Node, hole: Rect2) -> void:
	wall = shell
	trim = detail
	lamps = lights
	_window(hole)


# The windows once more, glass and lead in one mesh: the mirror behind the bar shows them (behaviours/mirror.gd), and
# cannot take them out of the street's meshes. `lights`: town/lights/windows.gd, done with its own glass.
static func leaded_lights(lights: Node) -> ArrayMesh:
	var all := Solids.new()
	var again := new()
	again.wall = all
	again.trim = all
	again.lamps = lights
	lights._glass = all
	for window in _hung:
		all.frame = window[0]
		again._fill(window[1])
	lights._glass = null
	_hung.clear()
	return all.mesh_with(null)


func _window(hole: Rect2) -> void:
	_hung.append([wall.frame, hole])
	_fill(hole)


func _fill(hole: Rect2) -> void:
	var size := Vector2i((hole.size*1000.0).round())
	if not _frames.has(size):
		_frames[size] = _leaded(hole.size.x, hole.size.y)
	var middle := hole.get_center()
	var at := Transform3D(Basis.IDENTITY, Vector3(middle.x,middle.y,0))
	var parts: Array = _frames[size]
	(parts[0] as Solids).stamp(wall, at)
	(parts[1] as Solids).stamp(trim, at)
	_panes(middle.x, middle.y, hole.size.x, hole.size.y)


# Local zero sits 65 mm outside the room. The glass stands halfway through the 60 mm wall, in the same plane as
# the generated collider. Ruby and green tiles partition the hole: no stacked glass and no night overlay.
func _panes(x: float, y: float, w: float, h: float) -> void:
	var dx := w / 4
	var dy := h / 2
	var right := Vector3.RIGHT * dx * .5
	var up := Vector3.UP * dy * .5
	var corners := [right, up, -right, -up]
	for j in 2:
		for i in 4:
			var mid := Vector3(x - w/2 + dx*(i+.5), y - h/2 + dy*(j+.5), -.035)
			var green := Color("73b842") if (i + 2*j) % 3 else Color("8ed455")
			green.a = .72
			lamps.facet(wall.frame, mid - up*.84, mid + right*.84, mid + up*.84, green, mid - right*.84)
			for k in 4:
				var a: Vector3 = corners[k]
				var b: Vector3 = corners[(k + 1) % 4]
				var red := Color("ed5031") if (i + j + k) % 2 else Color("e9412c")
				red.a = .64
				lamps.facet(wall.frame, mid+a, mid+a+b, mid+b, red)
				# Each green tile has a cut edge, light where it looks up. The lead covers its rim.
				var light: float = [.16, .30, -.08, -.20][k]
				var cut := green.lightened(light) if light > 0 else green.darkened(-light)
				lamps.facet(wall.frame, mid + a*.84, mid + a*.97, mid + b*.97, cut, mid + b*.84)


# One leaded light without its glass: a box in the wall, a casing on it, a sill on two brackets, a bead that holds
# the glass, and the lead. The first batch throws shadows.
static func _leaded(w: float, h: float) -> Array:
	var body := Solids.new()
	var fine := Solids.new()
	body.made = MADE
	var hole := Rect2(-w/2, -h/2, w, h)
	moulding(body, hole, BOX, EDGE)
	moulding(body, hole, CASING, WOOD)
	moulding(body, hole, GLAZING, WOOD)
	var low := Vector3(0, -h/2, 0)
	run(body, low - Vector3(w/2 + .087,0,0), low + Vector3(w/2 + .087,0,0), SILL, WOOD, .009)
	for s: float in [-1, 1]:
		run(body, low + Vector3(s*.70 - .034,0,0), low + Vector3(s*.70 + .034,0,0), BRACKET, WOOD, .005)
	# The lead. Twelve strips cross the whole window behind the bead, with a drop of solder where they meet.
	body.made = {EDGE: "iron"}
	fine.made = {EDGE: "iron"}
	var cell := Vector2(w/4, h/2)
	for k in 6:
		for s: float in [-1, 1]:
			# In tiles from the lower left corner: u goes to the right, and v rises or falls with it.
			var c := k - 1.5 if s > 0 else k + .5
			var from := maxf(c if s > 0 else c - 2.0, 0.0)
			var to := minf(c + 2.0 if s > 0 else c, 4.0)
			var a := Vector3((from - 2.0)*cell.x, ((from - c)*s - 1.0)*cell.y, -.035)
			var b := Vector3((to - 2.0)*cell.x, ((to - c)*s - 1.0)*cell.y, -.035)
			body.sweep(PackedVector3Array([a, b]), [EDGE.lightened(.08), Vector2(1, 0), Vector2(1, a.distance_to(b))], 10,
					Vector2(.0115, .0090), Vector3.BACK.cross(b - a))
	for i in 4:
		for j in 3:
			if i < 3 and j < 2:
				fine.ball(Vector3((i - 1)*cell.x, (j - .5)*cell.y, -.035), Vector3(.021, .021, .0125), EDGE.lightened(.08), 12, 4)
			if j == 1:
				fine.ball(Vector3((i - 1.5)*cell.x, 0, -.035), Vector3(.021, .021, .0125), EDGE.lightened(.08), 12, 4)
	return [body, fine]


# From here on: parts for all three scripts.

# Raise a flat outline into a body with soft edges. The outline runs counterclockwise and repeats no point. Where
# it turns sharply, the body keeps the corner. Each layer is (how far the edge has moved in, height), from the back
# to the front, and a Color changes the paint from there on. Lids close both ends: that needs an outline that its
# middle can see all of. `lie` answers how high the ground is at a point. Returns the outline of the last layer.
static func rise(b: Solids, outline: PackedVector2Array, layers: Array, lids := true, grain := Vector3.RIGHT,
		lie := Callable()) -> PackedVector2Array:
	var n := outline.size()
	var ways := PackedVector2Array()    # how a corner moves when its two sides move out by one
	for i in n:
		var a := outline[i - 1].direction_to(outline[i])
		var c := outline[i].direction_to(outline[(i + 1) % n])
		ways.push_back((a.orthogonal() + c.orthogonal()) / maxf(1.0 + a.dot(c), .3))
	var spots := _corners(outline)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var heights := PackedFloat32Array()
	var tint := Color.WHITE
	var edge := outline.duplicate()
	for item: Variant in layers:
		if item is Color:
			tint = item
			continue
		var layer: Vector2 = item
		for i in n:
			edge[i] = outline[i] - ways[i] * layer.x
		var ring := PackedVector3Array()
		for i in spots:
			var ground: float = lie.call(edge[i].x, edge[i].y) if lie.is_valid() else 0.0
			ring.push_back(Vector3(edge[i].x, edge[i].y, layer.y + ground))
		rings.push_back(ring)
		tints.push_back(tint)
		heights.push_back(layer.y)
	if lids:
		var middle := Vector2.ZERO    # of its area
		var area := 0.0
		for i in n:
			var part := outline[i - 1].cross(outline[i])
			middle += (outline[i - 1] + outline[i]) * part
			area += part
		middle /= 3.0 * area
		var ground: float = lie.call(middle.x, middle.y) if lie.is_valid() else 0.0
		var lid := PackedVector3Array()
		lid.resize(spots.size())
		lid.fill(Vector3(middle.x, middle.y, heights[0] + ground))
		rings.push_front(lid)
		tints.insert(0, tints[0])
		lid = lid.duplicate()
		lid.fill(Vector3(middle.x, middle.y, heights[-1] + ground))
		rings.push_back(lid)
		tints.push_back(tint)
	b.skin(rings, tints, grain)
	return edge


# The numbers of the points, with every sharp corner twice: that is how Solids.skin keeps an edge.
static func _corners(outline: PackedVector2Array) -> PackedInt32Array:
	var spots := PackedInt32Array()
	for i in outline.size():
		spots.push_back(i)
		var a := outline[i - 1].direction_to(outline[i])
		if a.dot(outline[i].direction_to(outline[(i + 1) % outline.size()])) < Solids.CREASE:
			spots.push_back(i)
	return spots


# Close a flat outline of any shape at this height, towards the front or towards the back.
static func fill(b: Solids, outline: PackedVector2Array, high: float, tint: Color, back := false) -> void:
	var at := Geometry2D.triangulate_polygon(outline)
	for i in range(0, at.size(), 3):
		var p := outline[at[i]]
		var q := outline[at[i + 1]]
		var r := outline[at[i + 2]]
		if ((q - p).cross(r - p) < 0) != back:
			p = outline[at[i + 1]]
			q = outline[at[i]]
		b.face(Vector3(p.x, p.y, high), Vector3(q.x, q.y, high), Vector3(r.x, r.y, high), tint)


# A length of timber or moulding from a to c, soft at both ends.
static func run(b: Solids, a: Vector3, c: Vector3, section: Array, tint: Color, soft := .006) -> void:
	var base := b.frame
	var along := a.direction_to(c)
	var far := a.distance_to(c)
	b.frame = base * Transform3D(Basis(Vector3.BACK.cross(along), Vector3.BACK, along), a)
	var end := rise(b, PackedVector2Array(section), [tint, Vector2(soft,0), Vector2(0,soft), Vector2(0,far - soft), Vector2(soft,far)],
			false, Vector3.BACK)
	fill(b, end, 0, tint, true)
	fill(b, end, far, tint)
	b.frame = base


# A moulding round an opening, mitred at its corners. Round a doorway it stands on the ground.
static func moulding(b: Solids, hole: Rect2, section: Array, tint: Color, doorway := false) -> void:
	var at := [Vector2(hole.position.x, hole.end.y), hole.end, Vector2(hole.end.x, hole.position.y), hole.position]
	var spots := _corners(PackedVector2Array(section))
	for i in 4:
		if doorway and i == 2:
			continue
		var a: Vector2 = at[i]
		var c: Vector2 = at[(i + 1) % 4]
		var along := a.direction_to(c)
		var out := -along.orthogonal()
		var rings: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
		for k in spots:
			var p: Vector2 = section[k]
			var q := a + (out if doorway and i == 3 else out - along) * p.x
			rings[0].push_back(Vector3(q.x, q.y, p.y))
			q = c + (out if doorway and i == 1 else out + along) * p.x
			rings[1].push_back(Vector3(q.x, q.y, p.y))
		b.skin(rings, PackedColorArray([tint, tint]), Vector3(along.x, along.y, 0))


# Words as solid letters, in the size that Batch.lettering gives them and with their middle at zero. The layers are
# those of rise(). `squeeze` changes the shape of the letters afterwards.
static func letters(b: Solids, words: String, width: float, height: float, layers: Array, squeeze := Vector2.ONE,
		step := 1.5) -> void:
	var text := TextMesh.new()
	text.font = ThemeDB.fallback_font
	text.font_size = 64
	text.curve_step = step
	text.depth = 0
	text.text = words
	var bounds := text.get_aabb()
	var middle := bounds.get_center()
	var size := squeeze * minf(width / bounds.size.x, height / bounds.size.y)
	var places := PackedVector2Array()
	var corners := PackedInt32Array()    # three for each triangle
	var known := {}
	for p in text.get_faces():
		var key := Vector2i((Vector2(p.x, p.y) * 10000.0).round())
		if not known.has(key):
			known[key] = places.size()
			places.push_back(Vector2(p.x - middle.x, p.y - middle.y) * size)
		corners.push_back(known[key])
	# TextMesh winds its triangles the other way round. A side that only one of them has belongs to an outline.
	var sides := {}
	for i in range(0, corners.size(), 3):
		for k in 3:
			sides[Vector2i(corners[i + (3 - k) % 3], corners[i + 2 - k])] = true
	var next := {}
	for side: Vector2i in sides:
		if not sides.has(Vector2i(side.y, side.x)):
			next[side.x] = side.y
	while not next.is_empty():
		var loop := PackedInt32Array()
		var outline := PackedVector2Array()
		var i: int = next.keys()[0]
		while next.has(i):
			loop.push_back(i)
			outline.push_back(places[i])
			var on: int = next[i]
			next.erase(i)
			i = on
		var front := rise(b, outline, layers, false)
		for k in loop.size():
			places[loop[k]] = front[k]
	var tint := Color.WHITE
	var high := 0.0
	for item: Variant in layers:
		if item is Color:
			tint = item
		else:
			high = item.y
	for i in range(0, corners.size(), 3):
		var p := places[corners[i]]
		var q := places[corners[i + 2]]
		var r := places[corners[i + 1]]
		b.face(Vector3(p.x, p.y, high), Vector3(q.x, q.y, high), Vector3(r.x, r.y, high), tint)
