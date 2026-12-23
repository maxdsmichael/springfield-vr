extends RefCounted
## Burns's hilltop manor, street front. Replaces the default facade entirely.
## Palatial golden stone, slate-green and verdigris metal, dark iron glazing.
## x is right from the doorway centre, y up from the floor, +z toward the street.
## The doorway x -1..1 up to y 2.30 stays open; nothing below 2.30 projects
## past 0.55 m, and the centre walkway x -1.3..1.3 keeps its floor clear.
## course(), mould(), wedge() and rosette() cut the stone. The joinery of the rooms behind it uses them too
## (town/estate/estate.gd).

const Solids := preload("res://town/exteriors/solids.gd")
const STONE: Color = Color(0.906, 0.769, 0.471)
const STONE_LIGHT: Color = Color(0.965, 0.878, 0.639)
const STONE_SHADE: Color = Color(0.788, 0.627, 0.333)
const STONE_DEEP: Color = Color(0.620, 0.471, 0.243)
const PLINTH: Color = Color(0.729, 0.561, 0.302)
const SLATE: Color = Color(0.337, 0.494, 0.408)
const SLATE_DARK: Color = Color(0.255, 0.388, 0.318)
const VERDIGRIS: Color = Color(0.420, 0.712, 0.616)
const IRON: Color = Color(0.173, 0.161, 0.188)
const WALNUT := Color("522a31")      # the joinery of the rooms behind the front
const CLEAR := Color(.55,.79,.9,.12)
# The wall is 60 mm thick, with the shell 5 mm outside its outer face.
const PANE := -.035
const SET := -.045      # cut stone reaches this far into the wall and never into a room
const BAYS := [-6.9,-3.1,3.1,6.9]
const GOLD: Color = Color(0.949, 0.788, 0.298)
const CARTOUCHE: Color = Color(0.153, 0.271, 0.216)
# What the front is made of (docs/materials.md). Roofs, joints and the green shields stay plain.
# Green copper is dull like a casting.
const MADE := {
	STONE: "stone", STONE_LIGHT: "stone", STONE_SHADE: "stone", STONE_DEEP: "stone", PLINTH: "stone",
	IRON: "iron", VERDIGRIS: "iron", GOLD: "brass",
}
# The flat wall has the colour of the cut stone, but it looks like the other walls of the house. The corners over
# an arch lie in the same plane, so they go with it.
const MADE_WALL := {STONE_LIGHT: "stone", GOLD: "brass", WALNUT: "mahogany"}
# Every slate of a turret is a piece of its own. The pattern of the big roofs would run across them.
const MADE_SLATES := {SLATE: "slate", SLATE_DARK: "slate"}
# What carries the arches: it steps out twice on the way up. For course().
const IMPOST := [STONE_LIGHT, Vector2(0, 0), Vector2(0, .05), Vector2(.01, .056), Vector2(.013, .066), Vector2(.01, .076),
		Vector2(.002, .082), Vector2(.002, .118), Vector2(.012, .134), Vector2(.026, .15), Vector2(.03, .162), Vector2(.03, .2),
		Vector2(.024, .21)]
var _holes: Array[Rect2] = []
var _stone := Solids.new()     # what shows from afar and casts a shadow
var _trim := Solids.new()      # small parts, for a visitor who stands near


func build(shell: RefCounted, detail: RefCounted, lights: Node, w: float, h: float) -> void:
	var hw: float = w * 0.5
	shell.made = MADE
	detail.made = MADE
	for part: Solids in [_stone, _trim]:
		part.made = MADE
		part.eave = shell.eave - shell.frame.origin.y
	_stone.edge = .012
	_trim.edge = .006
	_base_wall(shell, detail, hw, h)
	_entrance(shell, lights)
	_portico(shell, lights)
	_windows(shell, lights)
	for cx: float in [-2.05, 2.05]:
		_oculus(shell, lights, cx)
	for cx: float in [-5.6, 5.6]:
		_relief(cx)
	_cornice(hw)
	_balustrade()
	_turrets()
	_quoins(hw)
	_stone.stamp(shell)
	_trim.stamp(detail)
	# The next building of the block draws into the same two batches.
	shell.made = {}
	detail.made = {}


## A block, a band or a drum of cut stone, from the bottom up. The profile lists (how far it reaches past `size`,
## height), and a colour changes the paint from there on. Without a size and a limit to `corner` it is round.
## Nothing goes behind the plane `back`.
static func course(s: Solids, at: Vector3, size: Vector2, profile: Array, corner := .012, steps := 1,
		back := -INF) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	var last := Vector2.INF
	for item: Variant in profile:
		if item is Color:
			tint = item
			continue
		var stop: Vector2 = item
		var half := size * .5 + Vector2.ONE * stop.x
		var ring := PackedVector3Array()
		for p in Solids.plate(half * 2.0, minf(corner, minf(half.x, half.y)), steps):
			ring.push_back(Vector3(at.x + p.x, at.y + stop.y, maxf(at.z - p.y, back)))
		if last == Vector2.INF:
			rings.push_back(_middle(ring))
			tints.push_back(tint)
		# Over the eave, what faces up is roof: snow lies on it.
		var top := last != Vector2.INF and at.y + stop.y >= s.eave \
				and last.x - stop.x > .3 * absf(stop.y - last.y)
		rings.push_back(ring)
		tints.push_back(Color(tint, .93) if top else tint)
		last = stop
	rings.push_back(_middle(rings[-1]))
	tints.push_back(Color(tint, .93) if at.y + last.y >= s.eave else tint)
	s.skin(rings, tints)


static func _middle(ring: PackedVector3Array) -> PackedVector3Array:
	var sum := Vector3.ZERO
	for p in ring:
		sum += p
	var point := PackedVector3Array()
	point.resize(ring.size())
	point.fill(sum / ring.size())
	return point


## A moulding or a bar along a path that lies flat in the plane across `out`. The section lists (to the left of
## the path, out), counterclockwise. It is cut to a mitre at a sharp corner, so the grain turns with it.
static func mould(s: Solids, path: PackedVector3Array, out: Vector3, section: PackedVector2Array, tint: Color) -> void:
	var last := path.size() - 1
	var loop := path[0].is_equal_approx(path[last])
	var rings: Array[PackedVector3Array] = []
	var begin := 0
	for i in last + 1:
		var on := path[i].direction_to(path[i + 1]) if i < last else path[0].direction_to(path[1])
		var into := path[i - 1].direction_to(path[i]) if i > 0 else path[last - 1].direction_to(path[last])
		if not loop and i == 0:
			into = on
		elif not loop and i == last:
			on = into
		var way := (into + on).normalized()
		var side := out.cross(way) / way.dot(into)      # wider across a mitre
		var ring := PackedVector3Array()
		for p in section:
			ring.push_back(path[i] + side * p.x + out * p.y)
		if i == 0 and not loop:
			rings.push_back(_middle(ring))
		rings.push_back(ring)
		if i == last and not loop:
			rings.push_back(_middle(ring))
		if i == last or i > 0 and into.dot(on) < .7:
			var tints := PackedColorArray()
			tints.resize(rings.size())
			tints.fill(tint)
			# A round frame ends where it began, so there the grain follows its first piece.
			var chord := path[i] - path[begin]
			s.skin(rings, tints, into if chord.is_zero_approx() else chord)
			rings = [ring]
			begin = i


## The section of a plain bar with soft edges, for mould().
static func strip(size: Vector2, at := Vector2.ZERO, corner := .006) -> PackedVector2Array:
	return Transform2D(0, at) * Solids.plate(size, minf(corner, minf(size.x, size.y) * .45), 1)


## Part of a circle in the plane of the front, from one angle to another.
static func arc(hub: Vector3, r: float, from: float, to: float, steps: int) -> PackedVector3Array:
	var path := PackedVector3Array()
	for i in steps + 1:
		var t := lerpf(from, to, float(i) / steps)
		path.push_back(hub + Vector3(cos(t), sin(t), 0) * r)
	return path


## A stone of an arch, between two radii and two angles. Its front edges are cut back, so that two of them meet
## in a groove.
static func wedge(s: Solids, hub: Vector3, r: Vector2, t: Vector2, z: Vector2, tint: Color, cut := .008) -> void:
	var rings: Array[PackedVector3Array] = []
	var steps := maxi(1, ceili((t.y - t.x) / .13))
	for layer: Vector2 in [Vector2(0, z.x), Vector2(0, z.y - cut), Vector2(cut, z.y)]:
		var ring := PackedVector3Array()
		for reach: float in [r.y - layer.x, r.x + layer.x]:
			var ends := Vector2(t.x + layer.x / reach, t.y - layer.x / reach)
			if ring:
				ends = Vector2(ends.y, ends.x)
			var edge := arc(hub + Vector3.BACK * layer.y, reach, ends.x, ends.y, steps)
			ring.push_back(edge[0])      # twice at a corner, so that it stays sharp
			ring.append_array(edge)
			ring.push_back(edge[steps])
		rings.push_back(ring)
	rings.push_back(_middle(rings[-1]))
	s.skin(rings, PackedColorArray([tint, tint, tint, tint]))


## A carved flower that looks out of the front. `deep`: how far it stands out, against a full round one.
static func rosette(s: Solids, at: Vector3, r: float, petals: int, tint: Color, deep := 1.0) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	# How wide, how far out, and how deep the notches between the petals are.
	for stop: Vector3 in [Vector3(1, -.1, .2), Vector3(1, .18, .2), Vector3(.86, .32, .2), Vector3(.44, .14, .06),
			Vector3(.36, .14, 0), Vector3(.34, .36, 0), Vector3(.22, .5, 0), Vector3(0, .55, 0)]:
		var ring := PackedVector3Array()
		for i in petals * 4:
			var t := TAU * i / (petals * 4)
			var reach := stop.x * (1.0 - stop.z * (1.0 - absf(cos(t * petals * .5))))
			ring.push_back(at + Vector3(cos(t) * reach, sin(t) * reach, stop.y * deep) * r)
		rings.push_back(ring)
		tints.push_back(tint)
	s.skin(rings, tints)


# The window cuts follow the spec. Both hall bays clear the partitions,
# and the outer pair clear the china rack and the library wall grille.
func _base_wall(shell: RefCounted, detail: RefCounted, hw: float, h: float) -> void:
	_holes = [Rect2(-1,0,2,2.3), Rect2(-.8,2.41,1.6,.8)]
	for x: float in BAYS:
		_holes.append(Rect2(x-.60,.56,1.20,2.94))
		_holes.append(Rect2(x-.42,3.90,.84,1.12))
	for x: float in [-2.05,2.05]:
		_holes.append(Rect2(x-.24,4.61,.48,.48))
	shell.made = MADE_WALL
	shell.pierced(0,h*.5,0,hw*2,h,STONE,_holes)
	shell.made = MADE
	# A plinth of cut blocks under a lighter cap, in bays between the French
	# windows so that it never crosses their glass.
	var bays: Array[float] = [1.39, 2.30, 3.90, 6.10, 7.70, hw]
	for b: int in 3:
		var long: float = bays[b * 2 + 1] - bays[b * 2]
		var n := maxi(1, roundi(long / .85))
		for s: float in [-1.0, 1.0]:
			var middle: float = s * (bays[b * 2] + long * .5)
			for row: int in 3:
				# Every other row starts and ends with half a block, so no joint runs on.
				var shift := .5 * (row % 2)
				for i: int in n + row % 2:
					var from := maxf(0.0, (i - shift) * long / n)
					var to := minf(long, (i + 1 - shift) * long / n)
					_stone.box(Vector3(middle - long * .5 + (from + to) * .5, .14 + .28 * row, .005),
							Vector3(to - from, .28, .09), PLINTH.darkened(.035 * ((i * 2 + row * 5 + b) % 3)))
			course(_stone, Vector3(middle, .84, 0), Vector2(long, .1), [STONE_LIGHT, Vector2(0, 0), Vector2(.022, .02),
					Vector2(.03, .032), Vector2(.03, .075), Vector2(.02, .09), Vector2(-.03, .11)], .012, 1, SET)
	for s: float in [-1.0, 1.0]:
		# Faint ashlar courses up the main wall keep the stone from reading flat. The lower lip of a joint is lit.
		var x0: float = minf(s * 1.4, s * (hw - 0.2))
		var x1: float = maxf(s * 1.4, s * (hw - 0.2))
		for j: int in 3:
			var jy: float = 1.45 + 0.80 * float(j)
			detail.pierced((x0+x1)*.5,jy+.0125,.008,x1-x0-.2,.025,STONE_SHADE,_holes)
			detail.pierced((x0+x1)*.5,jy-.005,.008,x1-x0-.2,.01,STONE_LIGHT,_holes)
	# String course dividing the storeys.
	course(_stone, Vector3(0, 3.55, 0), Vector2(hw * 2.0, .16), [STONE_LIGHT, Vector2(-.02, -.03), Vector2(-.02, 0),
			Vector2(.004, .012), Vector2(.018, .032), Vector2(.022, .05), Vector2(.036, .052), Vector2(.04, .062),
			Vector2(.04, .112), Vector2(.032, .126), Vector2(-.02, .15)], .012, 1, SET)


# Arched fanlight entrance: pilasters of cut blocks, an impost, a ring of
# wedge stones and an iron sunburst over clear glass. The opening stays empty.
func _entrance(shell: RefCounted, lights: Node) -> void:
	_arch(shell,lights,0,2.41,.8)
	for s: float in [-1.0, 1.0]:
		course(_stone, Vector3(s * 1.205, 0, .055), Vector2(.35, .13), [PLINTH, Vector2(.01, 0), Vector2(.01, .16),
				Vector2(0, .18), Vector2(0, .85), Vector2(.008, .868), Vector2(.01, .885), Vector2(.01, .925),
				Vector2(-.01, .95)])
		for i: int in 3:
			_stone.box(Vector3(s * 1.18, 1.158 + .416 * i, .045), Vector3(.32, .416, .13), STONE_LIGHT)
		course(_stone, Vector3(s * 1.19, 2.2, .055), Vector2(.32, .13), IMPOST, .008)
	_stone.box(Vector3(0, 2.36, .02), Vector3(2.0, .1, .12), STONE_LIGHT)
	_voussoirs(_stone, Vector3(0, 2.41, 0), Vector2(.78, 1.04), 5, .12, Vector3(.13, 1.15, .17))
	_glazing(_trim, 2.435, 2.435, .77, [], 6)


# Free-standing round-pedimented portico: fluted columns held within
# 0.55 m of the wall below head height, a dressed entablature, and the
# half-round crown carrying the gilded B cartouche.
func _portico(shell: RefCounted, lights: Node) -> void:
	var column := _column()
	for s: float in [-1.0, 1.0]:
		column.stamp(_stone, Transform3D(Basis.IDENTITY, Vector3(s * 1.62, 0, .32)))
	# Two bands, a frieze and a cornice that steps out over them.
	course(_stone, Vector3(0, 3.56, .30), Vector2(4.06, .58), [STONE_LIGHT, Vector2(-.008, 0), Vector2(0, .006),
			Vector2(0, .05), Vector2(.012, .052), Vector2(.012, .076), Vector2(.018, .084), Vector2(.012, .092),
			Vector2(0, .096), Vector2(0, .268), Vector2(.008, .272), Vector2(.022, .284), Vector2(.03, .3),
			STONE, Vector2(.066, .302), Vector2(.07, .308), Vector2(.07, .345), Vector2(.074, .352),
			Vector2(.086, .366), Vector2(.09, .38), Vector2(.09, .39), Vector2(.082, .4)], .012, 1, SET)
	for i: int in 5:
		rosette(_trim, Vector3(-1.6 + 0.8 * float(i), 3.74, .59), .08, 8, GOLD)
	# A half-round pediment with a moulded edge, and a cap of green copper on it.
	var bow := PackedVector3Array()
	for i in 33:
		bow.push_back(Vector3(cos(PI * i / 32) * 1.95, 3.96 + sin(PI * i / 32) * .84, 0))
	mould(_stone, bow, Vector3.BACK, PackedVector2Array([Vector2(0, SET), Vector2(0, SET), Vector2(.15, SET), Vector2(.15, SET),
			Vector2(.15, .5), Vector2(.15, .515), Vector2(.138, .53), Vector2(.122, .535), Vector2(.118, .55),
			Vector2(.1, .562), Vector2(.078, .58), Vector2(.068, .604), Vector2(.066, .628), Vector2(.058, .64),
			Vector2(.01, .64), Vector2(0, .632)]), STONE_LIGHT)
	for i in 32:
		_stone.face(Vector3(0, 3.96, .5), Vector3(bow[i].x, bow[i].y, .5), Vector3(bow[i + 1].x, bow[i + 1].y, .5), STONE)
	course(_stone, Vector3(0, 4.77, .28), Vector2(.60, .52), [VERDIGRIS, Vector2(-.02, 0), Vector2(.03, .02), Vector2(.04, .034),
			Vector2(.04, .056), Vector2(.03, .068), Vector2(-.06, .09), Vector2(-.13, .122)], .03, 2)
	_trim.turn(Vector3(0, 4.875, .28), Vector3.UP, [VERDIGRIS, Vector2(.09, 0), Vector2(.075, .014), Vector2(.048, .024),
			Vector2(.045, .034), Vector2(.075, .052), Vector2(.092, .08), Vector2(.088, .108), Vector2(.066, .13),
			Vector2(.036, .142), Vector2(.022, .152), Vector2(.012, .172), Vector2(0, .178)], 20)
	# The only sign: a stylised gilded B on a dark green cartouche.
	_stone.frame.origin = Vector3(0, 4.28, 0)
	var field := Solids.plate(Vector2(.87, .58), .1, 5)
	_stone.raise(field, Vector2.ZERO, [CARTOUCHE, Vector2(0, .45), Vector2(0, .655), Vector2(1, .655)])
	_stone.frame = Transform3D.IDENTITY
	var rim := PackedVector3Array()
	for p in field:
		rim.push_back(Vector3(p.x, p.y + 4.28, 0))
	rim.push_back(rim[0])
	mould(_trim, rim, Vector3.BACK, PackedVector2Array([Vector2(-.034, .5), Vector2(.03, .5), Vector2(.03, .664),
			Vector2(.026, .672), Vector2(.016, .674), Vector2(.012, .682), Vector2(0, .694), Vector2(-.014, .696),
			Vector2(-.028, .688), Vector2(-.034, .672)]), GOLD)
	shell.lettering("B", Vector3(0.0, 4.28, 0.666), 0.46, 0.50, GOLD)
	lights.luminous(shell.frame, "B", Vector3(0, 4.28, .671), .46, .50, GOLD)


# Turned base, fluted shaft that swells a little, and a plain round capital under a square slab.
func _column() -> Solids:
	var s := Solids.new()
	s.made = MADE
	course(s, Vector3.ZERO, Vector2(.4, .4), [PLINTH, Vector2(0, 0), Vector2(0, .108), Vector2(-.012, .12)])
	course(s, Vector3.ZERO, Vector2.ZERO, [STONE_LIGHT, Vector2(.168, .12), Vector2(.184, .126), Vector2(.193, .14),
			Vector2(.195, .156), Vector2(.191, .172), Vector2(.18, .185), Vector2(.166, .19), Vector2(.162, .192),
			Vector2(.162, .2), Vector2(.152, .206), Vector2(.147, .218), Vector2(.149, .231), Vector2(.157, .24),
			Vector2(.157, .247), Vector2(.166, .25), Vector2(.174, .26), Vector2(.174, .274), Vector2(.166, .285),
			Vector2(.156, .288), Vector2(.156, .3), Vector2(.146, .312)], INF, 8)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var flute := PackedFloat32Array([0.0, .3, .56, .86])
	# Height, radius, and how deep the flutes are there.
	for stop: Vector3 in [Vector3(.3, .145, 0), Vector3(.37, .145, 0), Vector3(.39, .145, .004), Vector3(.43, .1455, .0095),
			Vector3(1.3, .1465, .01), Vector3(2.2, .138, .0095), Vector3(2.98, .125, .0085), Vector3(3.02, .124, .0035),
			Vector3(3.04, .124, 0), Vector3(3.11, .123, 0)]:
		var ring := PackedVector3Array()
		for i in 64:
			# Four points a flute: one at each lip and two down in it.
			var t := TAU * (i / 4 + flute[i % 4]) / 16.0
			var reach := stop.y - (stop.z if i % 4 in [1, 2] else 0.0)
			ring.push_back(Vector3(cos(t) * reach, stop.x, -sin(t) * reach))
		rings.push_back(ring)
		tints.push_back(STONE_LIGHT)
	var first := s._points.size()
	s.skin(rings, tints, Vector3.UP)
	# The hollows are painted darker, so that the flutes show under a grey sky too.
	for i in range(first, s._points.size()):
		if (i - first) % 4 in [1, 2]:
			var y := s._points[i].y
			s._colors[i] = STONE_LIGHT.darkened(.2 * smoothstep(.38, .43, y) * smoothstep(3.03, 2.98, y))
	course(s, Vector3.ZERO, Vector2.ZERO, [STONE_LIGHT, Vector2(.124, 3.1), Vector2(.134, 3.104), Vector2(.139, 3.115),
			Vector2(.134, 3.128), Vector2(.122, 3.134), Vector2(.122, 3.24), Vector2(.13, 3.242), Vector2(.13, 3.256),
			Vector2(.138, 3.262), Vector2(.156, 3.29), Vector2(.168, 3.32), Vector2(.172, 3.35), Vector2(.17, 3.366),
			Vector2(.16, 3.37)], INF, 8)
	course(s, Vector3.ZERO, Vector2(.34, .34), [STONE_LIGHT, Vector2(0, 3.36), Vector2(.012, 3.372), Vector2(.012, 3.44),
			STONE, Vector2(.02, 3.45), Vector2(.034, 3.466), Vector2(.04, 3.484), Vector2(.04, 3.56)])
	return s


# Wedge stones on both sides of a keystone. Every other one is darker and stands a little proud.
# The key: half the angle it fills, how high it reaches, how far out it stands.
func _voussoirs(s: Solids, hub: Vector3, r: Vector2, each_side: int, out: float, key: Vector3) -> void:
	var step := (PI * .5 - key.x) / each_side
	for i: int in each_side:
		var dark := (each_side - i) % 2 == 1      # so the two beside the key are dark
		for from: float in [step * i, PI - step * (i + 1)]:
			wedge(s, hub, r, Vector2(from, from + step), Vector2(-.02, out + (.007 if dark else 0.0)), STONE if dark else STONE_LIGHT)
	wedge(s, hub, Vector2(r.x - .012, key.y), Vector2(PI * .5 - key.x, PI * .5 + key.x), Vector2(-.02, key.z), STONE_LIGHT, .014)


# An iron frame follows the opening. Its bars meet in a half round over the spring of the arch, and they hold the
# glass, so both sides of the wall show them.
func _glazing(iron: Solids, foot: float, spring: float, r: float, rails: Array, rays: int) -> void:
	var hub := Vector3(0, spring, PANE)
	var frame := arc(hub, r, PI, 0, 24)
	if foot < spring:
		frame.insert(0, Vector3(-r, foot, PANE))
		frame.push_back(Vector3(r, foot, PANE))
		_bar(iron, Vector3(0, foot, PANE), Vector3(0, spring, PANE), .042)
	frame.push_back(frame[0])
	mould(iron, frame, Vector3.BACK, strip(Vector2(.05, .054)), IRON)
	for y: float in rails:
		_bar(iron, Vector3(-r, y, PANE), Vector3(r, y, PANE), .038)
	mould(iron, arc(hub, r * .3, 0, PI, 12), Vector3.BACK, strip(Vector2(.034, .044)), IRON)
	for i in rays:
		var ray := Vector3.RIGHT.rotated(Vector3.BACK, PI * (i + 1) / (rays + 1))
		_bar(iron, hub + ray * r * .3, hub + ray * r, .032)


func _bar(s: Solids, a: Vector3, b: Vector3, width: float) -> void:
	mould(s, PackedVector3Array([a, b]), Vector3.BACK, strip(Vector2(width, .038)), IRON)


# Both storeys of the four bays. The stone and the iron are cut once and set four times. The glass is cut for each.
func _windows(shell: RefCounted, lights: Node) -> void:
	var stone := Solids.new()
	var iron := Solids.new()
	stone.made = MADE
	iron.made = MADE
	stone.edge = .012
	_french_window(stone, iron)
	_upper_window(stone, iron)
	for cx: float in BAYS:
		lights.clear(shell.frame,cx,1.73,1.20,2.34,PANE)
		_arch(shell,lights,cx,2.90,.60)
		lights.clear(shell.frame,cx,4.25,.84,.70,PANE)
		_arch(shell,lights,cx,4.60,.42)
		stone.stamp(_stone, Transform3D(Basis.IDENTITY, Vector3.RIGHT * cx))
		iron.stamp(_trim, Transform3D(Basis.IDENTITY, Vector3.RIGHT * cx))


# Two posts of stone with a rounded inner edge. One path goes up and the other comes down, so on both the
# rounded edge faces the opening.
func _jambs(stone: Solids, x: float, foot: float, top: float, w: float, out: float) -> void:
	var half := w * .5
	var section := PackedVector2Array([Vector2(-half, -.02), Vector2(-half, -.02), Vector2(half, -.02), Vector2(half, -.02),
			Vector2(half, out - .01), Vector2(half - .01, out), Vector2(.03 - half * .5, out), Vector2(.03 - half * .5, out),
			Vector2(.03 - half * .5, out - .02), Vector2(.03 - half * .5, out - .02), Vector2(.036 - half, out - .022),
			Vector2(.016 - half, out - .034), Vector2(.004 - half, out - .052), Vector2(-half, out - .072)])
	mould(stone, PackedVector3Array([Vector3(-x, foot, 0), Vector3(-x, top, 0)]), Vector3.BACK, section, STONE_LIGHT)
	mould(stone, PackedVector3Array([Vector3(x, top, 0), Vector3(x, foot, 0)]), Vector3.BACK, section, STONE_LIGHT)


# Deep arched French window: recessed glass, iron glazing bars, stone jambs,
# wedge stones with a keystone and a projecting sill.
func _french_window(stone: Solids, iron: Solids) -> void:
	_glazing(iron, .585, 2.90, .555, [1.35, 2.10, 2.90], 3)
	_jambs(stone, .68, .50, 2.72, .24, .10)
	for s: float in [-1.0, 1.0]:
		course(stone, Vector3(s * .68, 2.69, .04), Vector2(.22, .12), IMPOST, .008, 1, SET)
	_voussoirs(stone, Vector3(0, 2.90, 0), Vector2(.56, .84), 4, .13, Vector3(.155, .87, .175))
	# The sill laps over the room's .56 m reveal.
	course(stone, Vector3(0, .36, -.1), Vector2(1.50, .42), [STONE_LIGHT, Vector2(-.02, 0), Vector2(-.02, .02),
			Vector2(-.004, .034), Vector2(.012, .05), Vector2(.018, .066), Vector2(.03, .068), Vector2(.034, .08),
			Vector2(.034, .15), Vector2(.026, .166), Vector2(-.03, .208)], .012, 1, SET)
	# Solid apron carries the sill down to the ground between plinth bays.
	stone.box(Vector3(0, .18, .03), Vector3(1.60, .36, .12), PLINTH)
	stone.box(Vector3(0, .18, .085), Vector3(1.28, .19, .032), PLINTH.lightened(.06))


# Upper-storey arched window in the same language, smaller and higher,
# giving the second floor its rhythm under the cornice.
func _upper_window(stone: Solids, iron: Solids) -> void:
	_glazing(iron, 3.922, 4.60, .378, [4.26, 4.60], 3)
	_jambs(stone, .47, 3.88, 4.61, .18, .09)
	_voussoirs(stone, Vector3(0, 4.60, 0), Vector2(.38, .54), 3, .10, Vector3(.16, .66, .135))
	course(stone, Vector3(0, 3.76, -.1), Vector2(1.10, .38), [STONE_LIGHT, Vector2(-.02, 0), Vector2(-.004, .012),
			Vector2(.012, .026), Vector2(.018, .04), Vector2(.03, .042), Vector2(.032, .052), Vector2(.032, .104),
			Vector2(.024, .118), Vector2(-.02, .148)], .012, 1, SET)


# Round oeil-de-boeuf flanking the pediment: four keystones, four stones between them and an iron cross.
func _oculus(shell: RefCounted, lights: Node, cx: float) -> void:
	_arch(shell,lights,cx,4.85,.24)
	_arch(shell,lights,cx,4.85,.24,true)
	var hub := Vector3(cx, 4.85, 0)
	for i: int in 4:
		var t := PI * .5 * i
		wedge(_stone, hub, Vector2(.202, .41), Vector2(t - .2, t + .2), Vector2(-.02, .108), STONE_LIGHT, .01)
		wedge(_stone, hub, Vector2(.21, .38), Vector2(t + .2, t + PI * .5 - .2), Vector2(-.02, .088), STONE)
	hub.z = PANE
	mould(_trim, arc(hub, .206, 0, TAU, 28), Vector3.BACK, strip(Vector2(.036, .05)), IRON)
	for arm: Vector3 in [Vector3.RIGHT * .2, Vector3.UP * .2]:
		_bar(_trim, hub - arm, hub + arm, .032)
	_trim.turn(hub - Vector3.BACK * .03, Vector3.BACK, [IRON, Vector2(.024, 0), Vector2(.036, .008), Vector2(.036, .052),
			Vector2(.024, .06), Vector2(0, .064)], 14)


# Carved relief panel between the upper windows: recessed field, a stone cut
# to a point and a verdigris flower on it, framed in dressed stone.
func _relief(cx: float) -> void:
	_trim.panel(cx, 4.35, .012, .82, .74, STONE_DEEP)
	var frame := PackedVector3Array()
	for p: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
		frame.push_back(Vector3(cx + p.x * .435, 4.35 + p.y * .39, 0))
	mould(_trim, frame, Vector3.BACK, PackedVector2Array([Vector2(-.035, -.01), Vector2(-.035, -.01), Vector2(.038, -.01),
			Vector2(.038, .014), Vector2(.034, .024), Vector2(.022, .032), Vector2(.008, .036), Vector2(.006, .036),
			Vector2(.006, .05), Vector2(.006, .05), Vector2(-.03, .05), Vector2(-.035, .044)]), STONE_LIGHT)
	var diamond := PackedVector2Array()
	for i in 4:
		diamond.append_array([Vector2.from_angle(PI * .5 * i) * .283, Vector2.from_angle(PI * .5 * i) * .283])
	_trim.frame.origin = Vector3(cx, 4.35, 0)
	_trim.raise(diamond, Vector2.ZERO, [STONE, Vector2(0, 0), Vector2(0, .036), Vector2(.05, .046), Vector2(1, .046)])
	for i in 4:      # four flat faces, so that the point has sharp ridges
		var a := Vector2.from_angle(PI * .5 * i) * .235
		_trim.face(Vector3(a.x, a.y, .047), Vector3(-a.y, a.x, .047), Vector3(0, 0, .12), STONE)
	_trim.frame = Transform3D.IDENTITY
	rosette(_trim, Vector3(cx, 4.35, .095), .09, 8, VERDIGRIS)


# Crowning cornice that the balustrade stands on, over a row of brackets.
func _cornice(hw: float) -> void:
	course(_stone, Vector3(0, 5.26, 0), Vector2(hw * 2.0, .2), [STONE, Vector2(-.05, -.02), Vector2(-.05, 0), Vector2(-.004, .004),
			Vector2(0, .012), Vector2(0, .05), Vector2(.006, .062), Vector2(.02, .078), Vector2(.026, .096),
			STONE_LIGHT, Vector2(.036, .1), Vector2(.036, .19), Vector2(.044, .2), Vector2(.044, .212), Vector2(.048, .23),
			Vector2(.06, .262), Vector2(.068, .3), Vector2(.07, .32), Vector2(.07, .36)], .012, 1, SET)
	for i: int in 12:
		for s: float in [-1.0, 1.0]:
			var at := Vector3(s * (2.35 + 5.95 * i / 11.0), 5.21, 0)
			# The front swings back to the wall and ends in a small curl.
			mould(_trim, PackedVector3Array([at + Vector3.LEFT * .085, at + Vector3.RIGHT * .085]), Vector3.BACK,
					PackedVector2Array([Vector2(-.12, -.02), Vector2(.05, -.02), Vector2(.05, .088), Vector2(.05, .088),
					Vector2(.014, .088), Vector2(-.004, .082), Vector2(-.02, .066), Vector2(-.034, .05), Vector2(-.05, .04),
					Vector2(-.068, .038), Vector2(-.084, .042), Vector2(-.1, .038), Vector2(-.112, .026), Vector2(-.118, .008)]),
					STONE_LIGHT)


# Stone balustrade along the parapet between the turrets, broken by the
# portico pediment: pedestals, rails and turned balusters.
func _balustrade() -> void:
	var peds: Array[float] = [2.4, 4.55, 6.7, 8.35]
	var turned := _baluster()
	for s: float in [-1.0, 1.0]:
		course(_stone, Vector3(s * 5.375, 5.6, .05), Vector2(6.12, .19), [STONE_LIGHT, Vector2(.015, 0), Vector2(.015, .06),
				Vector2(.006, .072), Vector2(0, .09), Vector2(-.002, .118), Vector2(-.02, .14)])
		course(_stone, Vector3(s * 5.375, 6.06, .05), Vector2(6.3, .2), [STONE_LIGHT, Vector2(-.02, 0), Vector2(-.02, .014),
				Vector2(-.006, .022), Vector2(.012, .034), Vector2(.018, .046), Vector2(.026, .048), Vector2(.03, .056),
				Vector2(.03, .094), Vector2(.022, .112), Vector2(0, .128), Vector2(-.04, .14)])
		for px: float in peds:
			var foot := Vector3(s * px, 5.6, .066)
			course(_stone, foot, Vector2(.3, .24), [STONE, Vector2(.02, 0), Vector2(.02, .1), Vector2(.01, .116),
					Vector2(0, .13), Vector2(0, .5), STONE_LIGHT, Vector2(.008, .504), Vector2(.018, .52), Vector2(.022, .54),
					Vector2(.036, .544), Vector2(.04, .554), Vector2(.04, .6), Vector2(.03, .614), Vector2(-.04, .64)])
			_trim.box(foot + Vector3(0, .315, .12), Vector3(.2, .3, .024), STONE)
		for b: int in 3:
			for i: int in 4:
				var x := lerpf(peds[b] + .17, peds[b + 1] - .17, (i + .5) / 4.0)
				turned.stamp(_trim, Transform3D(Basis.IDENTITY, Vector3(s * x, 5.735, .05)))


# A square foot, a full belly low down, a slim neck with a ring, and a square cap.
func _baluster() -> Solids:
	var s := Solids.new()
	s.made = MADE
	course(s, Vector3.ZERO, Vector2(.14, .14), [STONE, Vector2(0, 0), Vector2(0, .03), Vector2(-.008, .036)], .006)
	s.turn(Vector3.ZERO, Vector3.UP, [STONE, Vector2(.056, .034), Vector2(.064, .04), Vector2(.066, .049), Vector2(.06, .058),
			Vector2(.044, .062), Vector2(.038, .07), Vector2(.044, .08), Vector2(.063, .094), Vector2(.077, .113),
			Vector2(.082, .135), Vector2(.078, .157), Vector2(.065, .181), Vector2(.049, .204), Vector2(.038, .225),
			Vector2(.034, .245), Vector2(.036, .252), Vector2(.045, .256), Vector2(.048, .263), Vector2(.043, .27),
			Vector2(.036, .273), Vector2(.038, .282), Vector2(.05, .291), Vector2(.06, .3)], 20)
	course(s, Vector3.UP * .298, Vector2(.14, .14), [STONE, Vector2(-.008, 0), Vector2(0, .006), Vector2(0, .032)], .006)
	return s


# Flanking turrets, cut once and set twice: a pier of blocks, corbels that grow into a round shaft with banded
# courses, a carved shield, and a cone of slates under a verdigris finial.
func _turrets() -> void:
	var stone := Solids.new()
	var trim := Solids.new()
	for part: Solids in [stone, trim]:
		part.made = MADE
		part.eave = _stone.eave
	stone.edge = .016
	for block: Vector2 in [Vector2(0, .32), Vector2(.32, 1.2), Vector2(1.2, 2.08)]:
		stone.box(Vector3(0, (block.x + block.y) * .5, .125), Vector3(1.21, block.y - block.x, .34), STONE)
		if block.x > 0:      # a raised field with sloping edges
			stone.frame.origin = Vector3(0, (block.x + block.y) * .5, .28)
			stone.raise(Solids.plate(Vector2(.9, .58), .012, 1), Vector2.ZERO, [STONE, Vector2(0, 0), Vector2(0, .022),
					Vector2(.09, .044), Vector2(1, .044)])
			stone.frame = Transform3D.IDENTITY
	course(stone, Vector3(0, 2.07, .12), Vector2(1.17, .28), [STONE_LIGHT, Vector2(.01, 0), Vector2(.024, .012), Vector2(.038, .03),
			Vector2(.04, .042), Vector2(.04, .08), Vector2(.03, .094), Vector2(0, .105)], .014, 1, SET)
	var hub := Vector3(0, 0, .05)
	course(stone, hub, Vector2.ZERO, [STONE_SHADE, Vector2(.2, 2.16), Vector2(.3, 2.182), Vector2(.375, 2.218),
			Vector2(.425, 2.265), Vector2(.446, 2.31), STONE_LIGHT, Vector2(.462, 2.312), Vector2(.486, 2.322), Vector2(.499, 2.342),
			Vector2(.503, 2.365), Vector2(.499, 2.388), Vector2(.486, 2.408), Vector2(.462, 2.418), STONE, Vector2(.462, 2.435),
			Vector2(.47, 2.462), Vector2(.495, 2.498), Vector2(.53, 2.535), Vector2(.552, 2.575), Vector2(.556, 2.6), Vector2(.556, 2.645),
			Vector2(.546, 2.665), Vector2(.504, 2.69), Vector2(.504, 3.29), STONE_LIGHT, Vector2(.52, 3.296), Vector2(.535, 3.312),
			Vector2(.54, 3.33), Vector2(.54, 3.41), Vector2(.533, 3.428), Vector2(.504, 3.45), STONE, Vector2(.504, 4.89),
			STONE_LIGHT, Vector2(.52, 4.896), Vector2(.535, 4.912), Vector2(.54, 4.93), Vector2(.54, 5.01), Vector2(.533, 5.028),
			Vector2(.504, 5.05), STONE, Vector2(.504, 5.62)], INF, 10, SET)
	# Clear of the room it may be round at the back too.
	course(stone, hub, Vector2.ZERO, [STONE, Vector2(.504, 5.62), Vector2(.504, 6.06), STONE_LIGHT, Vector2(.516, 6.064),
			Vector2(.522, 6.08), Vector2(.516, 6.096), Vector2(.512, 6.11), Vector2(.52, 6.14), Vector2(.545, 6.17),
			Vector2(.572, 6.195), Vector2(.58, 6.215), Vector2(.58, 6.265), SLATE_DARK, Vector2(.84, 6.243), Vector2(.868, 6.248),
			Vector2(.876, 6.26), Vector2(.866, 6.274), Vector2(.752, 6.41), Vector2(.65, 6.555), Vector2(.504, 6.77),
			Vector2(.371, 6.99), Vector2(.254, 7.21), Vector2(.151, 7.43), Vector2(.056, 7.65)], INF, 9)
	_slates(trim, hub)
	trim.turn(hub, Vector3.UP, [Color(VERDIGRIS, .93), Vector2(.216, 7.365), Vector2(.212, 7.385), Vector2(.14, 7.53), VERDIGRIS, Vector2(.07, 7.65),
			Vector2(.046, 7.7), Vector2(.046, 7.75), Vector2(.062, 7.758), Vector2(.068, 7.77), Vector2(.062, 7.782), Vector2(.042, 7.79),
			Vector2(.032, 7.83), Vector2(.03, 7.93), Vector2(.045, 7.945), Vector2(.075, 7.97), Vector2(.092, 8.005), Vector2(.094, 8.04),
			Vector2(.084, 8.075), Vector2(.058, 8.1), Vector2(.034, 8.11), Vector2(.026, 8.13), Vector2(.02, 8.2), Vector2(.008, 8.29),
			Vector2(0, 8.3)], 20)
	_shield(trim)
	for cx: float in [-9.3, 9.3]:
		stone.stamp(_stone, Transform3D(Basis.IDENTITY, Vector3.RIGHT * cx))
		trim.stamp(_trim, Transform3D(Basis.IDENTITY, Vector3.RIGHT * cx))


# Rows of round-ended slates. Each row lies on the one below it and is shifted by half a slate.
func _slates(s: Solids, hub: Vector3) -> void:
	s.made = MADE_SLATES
	# How far out and how high the cone is, from the eave (0) to the tip (1), and `lift` off its face.
	var cone := func(t: float, turned: float, lift: float) -> Vector3:
		var r := lerpf(.86, .03, t) - .07 * sin(PI * t) + lift
		return hub + Vector3(sin(turned) * r, lerpf(6.262, 7.72, t) + lift * .5, cos(turned) * r)
	for row: int in 10:
		var tint := SLATE_DARK if row in [2, 5, 8] else SLATE
		for i: int in 18:
			var middle := TAU * (i + .5 * (row % 2)) / 18
			var shade := Color(tint.lightened([.05, 0.0, .1][(i * 5 + row * 2) % 3]), .93)
			var foot := PackedVector3Array()
			var under := PackedVector3Array()
			var head := PackedVector3Array()
			for j in 7:
				var u := j / 3.0 - 1.0
				var t := (row + .5 * (1.0 - sqrt(1.0 - .97 * u * u))) / 12.0
				var turned := middle + u * PI / 18 * .97
				foot.push_back(cone.call(t, turned, .028))
				under.push_back(cone.call(t, turned, .004))
				head.push_back(cone.call((row + 1.7) / 12.0, turned, .008))
			for j in 6:
				s.face(foot[j], foot[j + 1], head[j + 1], shade, head[j])
				s.face(under[j], under[j + 1], foot[j + 1], tint.darkened(.3), foot[j])
	s.made = MADE


# A carved shield with a gilded rim. It stands clear of the round shaft.
func _shield(s: Solids) -> void:
	var outline := PackedVector2Array([Vector2(0, -.383)])      # twice where it has a corner
	for i in 10:
		var t := 1.0 - i / 9.0
		outline.push_back(Vector2(.195 * (1.0 - pow(t, 2.4)), lerpf(.06, -.383, t)))
	outline.push_back(Vector2(.195, .327))
	for i in 13:      # two scoops along the top
		outline.push_back(Vector2(.195 * (1.0 - i / 6.0), .327 - .03 * absf(sin(PI * i / 6.0))))
	outline.push_back(Vector2(-.195, .327))
	for i in 9:
		var t := i / 9.0
		outline.push_back(Vector2(-.195 * (1.0 - pow(t, 2.4)), lerpf(.06, -.383, t)))
	s.frame.origin = Vector3(0, 4.12, .495)
	s.raise(outline, Vector2(-.08, .1), [GOLD, Vector2(0, 0), Vector2(0, .066), Vector2(.03, .08), Vector2(.11, .082), Vector2(.15, .07),
			CARTOUCHE, Vector2(1, .07)])
	s.frame = Transform3D.IDENTITY
	s.lettering("B", Vector3(0, 4.12, .568), .237, .307, GOLD)


# Alternating quoin blocks up both outer corners of the front.
func _quoins(hw: float) -> void:
	_trim.edge = .014
	for s: float in [-1.0, 1.0]:
		for i: int in 10:
			var wd: float = 0.62 if i % 2 == 0 else 0.44
			var qx: float = s * (hw - wd * 0.5)
			_trim.box(Vector3(qx, 1.20 + 0.43 * float(i), 0.02), Vector3(wd, 0.38, 0.08), STONE_LIGHT if i % 2 == 0 else STONE)


# The builder cuts a rectangle. Fill just the two corners on both faces,
# connect them with a curved soffit and put a single sheet at the pane collider.
# From the room the corners are part of the walnut casing (estate.gd).
func _arch(shell: RefCounted, lights: Node, cx: float, cy: float, r: float, lower := false) -> void:
	var mid := Vector3(cx,cy,0)
	var back := Vector3.FORWARD*.067
	var pane := Vector3.BACK*PANE
	var edge := cy-r if lower else cy+r
	shell.made = MADE_WALL
	for i in 16:
		var t := (PI if lower else 0.0)+PI*i/16
		var a := mid+Vector3(cos(t),sin(t),0)*r
		var b := mid+Vector3(cos(t+PI/16),sin(t+PI/16),0)*r
		lights.facet(shell.frame,mid+pane,a+pane,b+pane,CLEAR)
		var u := Vector3(a.x,edge,0)
		var v := Vector3(b.x,edge,0)
		if i != 8:
			shell.face(a,u,v,STONE)
			shell.face(a+back,v+back,u+back,WALNUT)
		if i != 7:
			shell.face(a,v,b,STONE)
			shell.face(a+back,b+back,v+back,WALNUT)
		shell.face(a,b,b+back,STONE_LIGHT,a+back)
		# Gilded inner bead, visible to someone standing in the hall.
		var inset := Vector3.FORWARD*.084
		var ratio := (r-.026)/r
		var left := mid.lerp(a,ratio)
		var right := mid.lerp(b,ratio)
		shell.face(a+inset,left+inset,right+inset,GOLD,b+inset)
		shell.face(left+back,right+back,right+inset,GOLD,left+inset)
		shell.face(a+back,a+inset,b+inset,STONE_DEEP,b+back)
		shell.face(left+back,a+back,b+back,STONE_DEEP,right+back)
	shell.made = MADE
