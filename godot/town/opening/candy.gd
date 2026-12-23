# Opposite corners on the approach to the school. Every shop elevation is
# built in its own frame, with local +Z out towards the pavement.
extends RefCounted

const Flora := preload("res://town/flora/flora.gd")

const INK := Color("411f45")
const SEAM := Color("a75a42")
const HONEY := Color("ffcc6a")
const AMBER := Color("dd8942")
const PINK := Color("f54b97")
const ROSE := Color("be385e")
const BLUSH := Color("ffb5b8")
const LILAC := Color("b24eac")
const GRAPE := Color("722371")
const NAVY := Color("263762")
const BLUE := Color("5c91da")
const AQUA := Color("42c1bd")
const TEAL := Color("145360")
const MINT := Color("a8e7cd")
const CREAM := Color("fff3bd")
const SUGAR := [ROSE, HONEY, BLUE, GRAPE, PINK, TEAL]     # the jars and the scoops, from left to right
# What the colours are painted on (docs/materials.md). Walls, roofs, the signs and the thin lines on the wall stay plain.
const MADE := {
	TEAL: "painted_wood", AQUA: "painted_wood", AMBER: "painted_wood", ROSE: "painted_wood",
	PINK: "painted_wood", GRAPE: "painted_wood"
}
const MADE_DOOR := {
	INK: "painted_wood/y", BLUE: "painted_wood/y", TEAL: "painted_wood/y", NAVY: "painted_wood", LILAC: "painted_metal"
}
const MADE_PANES := {BLUE: "glass"}
# In a shop window: the back, the lining and the counter, and then what stands on it.
const MADE_WINDOW := {MINT: "painted_wood", TEAL: "painted_wood", AQUA: "laminate", BLUSH: "laminate", CREAM: "paper"}
const MADE_TUBE := {TEAL: "painted_metal", CREAM: "glass"}
const MADE_LID := {GRAPE: "enamel", CREAM: "rubber"}
const MADE_BOILED := {
	ROSE: "china", HONEY: "china", BLUE: "china", PINK: "china", TEAL: "china", CREAM: "china"
}
const MADE_WRAPPED := {HONEY: "plastic", AMBER: "plastic"}
const MADE_SUGARED := {GRAPE: "food", LILAC: "food"}
const MADE_STAND := {GRAPE: "painted_wood", LILAC: "painted_wood", CREAM: "paper", ROSE: "linen"}
const MADE_ICES := {
	AMBER: "food", ROSE: "food", HONEY: "food", BLUE: "food", GRAPE: "food", PINK: "food", TEAL: "food", CREAM: "food"
}
const MADE_HOLDER := {CREAM: "china"}
const MADE_CHERRY := {ROSE: "china", INK: "bark"}
const MADE_POT := {GRAPE: "china", LILAC: "china", INK: "soil", SEAM: "bark/y"}
# The cloth, and the turned posts under it.
const MADE_AWNING := {
	PINK: "linen", Color("e53078"): "linen", CREAM: "linen", ROSE: "linen",
	GRAPE: "painted_wood", LILAC: "painted_wood"
}
const MADE_POST := {GRAPE: "painted_wood/y", LILAC: "painted_wood/y"}

const REACH := 60.0      # metres. The sweets in the windows go sooner than the trim around them
const STRIPES := 29      # of the awning
const STRIPE := 6.78 / STRIPES
const GORES := 12        # of the dome

var _b: RefCounted
var _d: RefCounted
var _goods := Piece.new()      # what stands in the windows, one mesh for the shop
var _glass := Piece.new()      # and the jars round it
var _green: RefCounted
var _lights: Node
var _id := ""
var _holes: Array[Rect2] = []
var _drawn := {}               # name -> the finished piece


# Fittings, and a tool for whatever changes its paint from side to side: stripes that wind, gores, the wafer of a cone.
class Piece extends "res://town/exteriors/fittings.gd":
	func _init(table := {}) -> void:
		made = table

	# A soft sheet through a net of points. The rows go from left to right as one looks at it, the points of a row from
	# the foot up. With `led` the first and the last row are not drawn: they say how the sheet goes on.
	func sheet(rows: Array[PackedVector3Array], tint: Color, led := false) -> void:
		var first := _points.size()
		var n := rows[0].size()
		var skip := 1 if led else 0
		for i in range(skip, rows.size() - skip):
			var left := rows[maxi(i - 1, 0)]
			var row := rows[i]
			var right := rows[mini(i + 1, rows.size() - 1)]
			for j in n:
				var out := (right[j] - left[j]).cross(row[mini(j + 1, n - 1)] - row[maxi(j - 1, 0)])
				if out.length_squared() < 1e-15:      # where all rows meet, the next point knows the way, or the next row
					var k := 1 if j == 0 else j - 1
					out = (right[k] - left[k]).cross(row[mini(k + 1, n - 1)] - row[maxi(k - 1, 0)])
					if out.length_squared() < 1e-15:
						out = (right[j] - left[j]).cross(right[mini(j + 1, n - 1)] - right[maxi(j - 1, 0)])
				_points.push_back(frame * row[j])
				_normals.push_back((frame.basis * out).normalized())
				_colors.push_back(tint)
		for i in rows.size() - 2 * skip - 1:
			for j in n - 1:
				var a := first + i * n + j
				_triangle(a, a + n, a + n + 1)
				_triangle(a, a + n + 1, a + 1)
		if made:
			_piece(first, Vector3.UP)

	# Rectangles one inside the other, from the wall out: [where, how far off the wall]. A Color paints what follows.
	func nest(stops: Array) -> void:
		var rings: Array[PackedVector3Array] = []
		var tints := PackedColorArray()
		var tint := Color.WHITE
		for stop: Variant in stops:
			if stop is Color:
				tint = stop
				continue
			var r: Rect2 = stop[0]
			var ring := PackedVector3Array()
			for p: Vector2 in [Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]:
				ring.push_back(Vector3(p.x, p.y, stop[1]))
				ring.push_back(ring[-1])
			rings.push_back(ring)
			tints.push_back(tint)
		skin(rings, tints, Vector3.UP)

	# Barley sugar: four fat ropes with a thin one in every groove, once round in `pitch` metres.
	func twist(foot: Vector3, tall: float, r: float, pitch: float, fat: Color, thin: Color, steps: int) -> void:
		for k in 8:
			var bold := k % 2 == 0
			var from := TAU / 4 * (k / 2 + (0.0 if bold else .70))
			var wide := TAU / 4 * (.70 if bold else .30)
			var sides := 4 if bold else 2
			var rows: Array[PackedVector3Array] = []
			for i in sides + 1:
				var t := float(i) / sides
				var reach := r * lerpf(.74, 1.0 if bold else .87, sqrt(1.0 - pow(2.0 * t - 1.0, 2.0)))
				var row := PackedVector3Array()
				for j in steps + 1:
					var y := tall * j / steps
					var a := from + wide * t + TAU * y / pitch
					row.push_back(foot + Vector3(sin(a) * reach, y, cos(a) * reach))
				rows.push_back(row)
			sheet(rows, fat if bold else thin)

	# A tongue of a valance with a band sewn round its edge. `place` says where the cloth hangs: metres from its left
	# end, metres down, metres off its middle.
	func tongue(place: Callable, wide: float, deep: float, tint: Color, band: Color) -> void:
		const STEPS := 12
		var rim: Array[PackedVector3Array] = []
		var front: Array[PackedVector3Array] = []
		var back: Array[PackedVector3Array] = []
		for i in STEPS + 1:
			var way := Vector2(-cos(PI * i / STEPS), sin(PI * i / STEPS))
			var row := PackedVector3Array()
			for stop: Vector2 in [Vector2(.0125, -.002), Vector2(.0095, -.005), Vector2(.0015, -.005), Vector2(0, 0), Vector2(.0015, .005),
					Vector2(.0095, .005), Vector2(.0125, .002)]:
				var p := way * (Vector2(wide / 2, deep) - Vector2.ONE * stop.x)
				row.push_back(place.call(wide / 2 + p.x, p.y, stop.y))
			rim.push_back(row)
			var q := way * (Vector2(wide / 2, deep) - Vector2.ONE * .011) + Vector2(wide / 2, 0)
			front.push_back(PackedVector3Array([place.call(q.x, q.y, .0025), place.call(q.x, -.006, .0025)]))
			back.push_front(PackedVector3Array([place.call(q.x, q.y, -.0025), place.call(q.x, -.006, -.0025)]))
		sheet(rim, band)
		sheet(front, tint)
		sheet(back, tint.darkened(.24))


func build(shell: RefCounted, detail: RefCounted, lights: Node, lot: Dictionary) -> void:
	_b = shell
	_d = detail
	_lights = lights
	_green = Flora.Planter.new()
	_id = str(lot.id)
	var sweet := _id == "B3-n2"
	var front: Transform3D = shell.frame
	var previous: Transform3D = detail.frame
	var size: Vector2 = lot.rect.size
	var height: float = lot.height
	var inward := -1.0 if sweet else 1.0
	_made(MADE)
	for i in 4:
		var normal := Vector3.BACK.rotated(Vector3.UP, inward * i * PI * .5)
		var span := size.x if i%2 == 0 else size.y
		var depth := size.y if i%2 == 0 else size.x
		var base := Vector3.FORWARD*size.y*.5 + normal*depth*.5
		_b.frame = front * Transform3D(Basis(Vector3.UP.cross(normal),Vector3.UP,normal),base)
		_d.frame = _b.frame
		_goods.frame = _b.frame
		_glass.frame = _b.frame
		_holes.clear()
		_elevation(span,height,sweet,i<2)
	_b.frame = front
	_d.frame = front
	_made({})      # the roof stays plain, and the next building draws into the same two batches
	_box(0,height-.16,-size.y*.5,size.x,.19,size.y,GRAPE if sweet else ROSE)
	for side: float in [-1,1]:
		_box(side*size.x*.247,height+.14,-size.y*.56,1.36,.415,1.59,TEAL)
		_box(side*size.x*.247,height+.372,-size.y*.56,1.431,.061,1.66,MINT)
	shell.frame = front
	detail.frame = previous
	_finish()


# The sweets are indoors, where no rain or snow may touch them, so they wear a paint of their own.
func _finish() -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 1
	paint.albedo_color = Color(.99, .99, .99)      # the seasons take pure white for a paint that is out in the snow
	var windows: Node = _lights.get_parent().get_node("Windows")
	_goods.bake(windows, "Sweets " + _id, paint, REACH)
	_glass.bake(windows, "Sweet jars " + _id, _lights.glazing, REACH)
	if _green.count:
		_green.finish(_lights.get_parent(), "Trees in pots", 0.0)


func _made(table: Dictionary) -> void:
	_b.made = table
	_d.made = table


# Draws a piece the first time somebody wants it. The other side of the shop gets a stamped copy.
func _put(target: RefCounted, piece: String, draw: Callable, at: Vector3, yaw := 0.0) -> void:
	if not _drawn.has(piece):
		_drawn[piece] = draw.call()
	(_drawn[piece] as Piece).stamp(target, Transform3D(Basis(Vector3.UP, yaw), at))


# Between 0 and 1, and always the same for the same two numbers.
static func _odd(i: int, k: int) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)


# Stops for a round bead on a turned piece: from `inner` out to `out` and back, `half` to either side of `y`.
static func _bead(y: float, inner: float, out: float, half: float, steps: int) -> Array:
	return range(steps + 1).map(func(i: int) -> Vector2:
		var a := PI * i / steps - PI / 2
		return Vector2(lerpf(inner, out, cos(a)), y + half * sin(a)))


func _box(x: float, y: float, z: float, w: float, h: float, depth: float, color: Color) -> void:
	_b.box(Vector3(x,y,z),Vector3(w,h,depth),color)


# For what stands free of the wall.
func _soft_box(x: float, y: float, z: float, w: float, h: float, depth: float, color: Color) -> void:
	_b.edge = .009
	_box(x, y, z, w, h, depth, color)
	_b.edge = 0.0


func _trim(x: float, y: float, w: float, h: float, t: float, color: Color) -> void:
	_b.casing(Rect2(x - w / 2, y - h / 2, w, h), [color, Vector2(t, 0), Vector2(t, .070), Vector2(t - .008, .078),
			Vector2(.007, .078), Vector2(0, .071), Vector2(0, -.004)])


# A bar across a window.
func _bar(hole: Rect2, half: float, out: float, color: Color) -> void:
	_b.casing(hole, [color, Vector2(half, .024), Vector2(half, out - .008), Vector2(half - .007, out), Vector2(0, out)])


func _elevation(span: float, h: float, sweet: bool, public_face: bool) -> void:
	var wall := HONEY if sweet else BLUSH
	var accent := AMBER if sweet else ROSE
	var cap := SEAM if sweet else GRAPE
	var edge := span*.5
	var count := 4 if sweet else 3
	var step := (span-1.36)/count
	for i in count:
		var x := step*(i+.5-count*.5)
		var width := 1.24 if sweet else 2.19
		var y := 4.752
		var ht := 1.48 if sweet else 1.81
		_holes.append(Rect2(x-width*.5,y-ht*.5,width,ht))
		_lights.recess(_b.frame,x,y,width,ht,.024,.83)
		_trim(x,y,width,ht,.071,TEAL if sweet else ROSE)
		if sweet:
			_bar(Rect2(x-width*.5,y,width,0),.0325,.0895,TEAL)
		else:
			_bar(Rect2(x,y-ht*.5,0,ht),.0405,.092,TEAL)
		_soft_box(x,y-ht*.5-.109,.068,width+.248,.075,.145,accent)
	_box(0,6.143,.057,span,.076,.114,cap)
	_box(0,6.296,.063,span,.225,.126,accent)
	_box(0,3.263,.047,span,.053,.094,cap)
	_box(0,.151,.034,span,.302,.068,TEAL if sweet else AQUA)
	if sweet:
		for i in ceili(span/.428):
			_d.panel(-edge+.124+i*.428,6.294,.13,.018,.216,SEAM)
		for k in 4:
			var x := (edge-1.04)*(1 if k%2 else -1)
			var y := 3.625 if k<2 else 5.891
			for j in 4:
				_d.panel(x+.179*sin(k*2.1+j*3.4),y-.089*j,.006,.77-.083*((k+j)%4),.019,SEAM)
	else:
		for i in 4:
			_put(_b, "pilaster", _pilaster, Vector3(step*(i-1.5), .302, 0))
	if public_face:
		if sweet:
			_confectionery(span)
		else:
			_ice_cream(span)
	else:
		for i in count:
			var x := step*(i+.5-count*.5)
			_holes.append(Rect2(x-.65,.98,1.3,1.53))
			_lights.recess(_b.frame,x,1.745,1.3,1.53,.023,.75)
			_trim(x,1.745,1.3,1.53,.077,TEAL)
			_bar(Rect2(x-.65,1.745,1.3,0),.024,.090,TEAL)
	_b.pierced(0,h*.5,0,span,h,wall,_holes)


# A base, a shaft with a raised strip in the lighter pink, and a cap under the cornice.
func _pilaster() -> Piece:
	var p := Piece.new(MADE)
	p.post(Vector3.ZERO, [ROSE, Vector3(.176, 0, .006), Vector3(.176, .150, .006), Vector3(.169, .164, .006), Vector3(.160, .168, .006),
			Vector3(.160, .196, .006), Vector3(.150, .212, .006), Vector3(.150, 5.68, .006), Vector3(.164, 5.70, .006),
			Vector3(.164, 5.81, .006)], .004)
	p.casing(Rect2(-.092, .275, .184, 5.33), [PINK, Vector2(0, .148), Vector2(0, .162), Vector2(-.008, .170), Vector2(-INF, .170)], .03)
	return p


# --- the doors --------------------------------------------------------------------------------------

func _door(x: float, color: Color) -> void:
	_put(_d, "door", _door_leaves.bind(color), Vector3(x, 0, 0))
	# The trim ends down the street and throws no shadow. This does both for it.
	_b.made = {}
	_box(x, 1.36, .026, 1.62, 2.70, .052, INK)
	_box(x, 1.45, .056, 1.18, 2.30, .012, BLUE.darkened(.12))
	_made(MADE)


# Two leaves in a moulded case. The glass lies behind a bead, and barley-sugar bars pull them open.
func _door_leaves(color: Color) -> Piece:
	var p := Piece.new(MADE_DOOR)
	for side: float in [-1.0, 1.0]:
		p.post(Vector3(side * .7875, 0, .050), [INK, Vector3(.070, 0, .005), Vector3(.070, .175, .005), Vector3(.062, .190, .007),
				Vector3(.062, 2.67, .007)], -.0275)
	p.moulding(Vector3(-.835, 2.650, 0), 1.67, [Vector2(0, .078), Vector2(.128, .075), Vector2(.138, .068), Vector2(.141, .056),
			Vector2(.136, .045), Vector2(.122, .038), Vector2(.114, .022), Vector2(.112, 0), Vector2(0, 0)], INK)
	p.moulding(Vector3(-.752, -.02, 0), 1.504, [Vector2(0, .042), Vector2(.122, .038), Vector2(.146, .030), Vector2(.152, .018),
			Vector2(.152, 0), Vector2(0, 0)], INK, 1)
	var panes := Piece.new(MADE_PANES)
	for side: float in [-1.0, 1.0]:
		var leaf := Rect2(minf(side * .751, side * .002), .026, .749, 2.632)
		var hole := Rect2(side * .327 - .273, .3255, .546, 2.277)
		p.nest([color, [leaf, .050], [leaf, .084], [leaf.grow(-.006), .090], [hole.grow(.036), .090],
				NAVY, [hole.grow(.033), .099], [hole.grow(.026), .104], [hole.grow(.015), .104],
				[hole.grow(.007), .099], [hole.grow(.003), .090], [hole, .071]])
		panes.panel(side * .327, 1.464, .072, .546, 2.277, BLUE)
		# Two slanted lights, as one draws glass.
		for glint: Vector2 in [Vector2(.52, .20), Vector2(.93, .055)]:
			var low := Vector3(hole.position.x + .004, .85 + glint.x, .0726)
			var lift := Vector3(.538, .62, 0)
			panes.face(low, low + lift, low + lift + Vector3.UP * glint.y, BLUE.lightened(.30), low + Vector3.UP * glint.y)
		p.casing(Rect2(side * .3765 - .295, .088, .59, .128), [LILAC, Vector2(0, .088), Vector2(0, .0935), Vector2(-.003, .0965),
				Vector2(-INF, .0965)], .014)
		for k in 4:
			p.turn(Vector3(side * .3765 + (.270 if k % 2 else -.270), .112 if k < 2 else .192, .096), Vector3.BACK, [LILAC.darkened(.12),
					Vector2(.0075, 0), Vector2(.006, .0025), Vector2(0, .0035)], 10)
		for y: float in [.40, 1.42, 2.36]:
			p.turn(Vector3(side * .7535, y, .098), Vector3.UP, [LILAC, Vector2(0, -.010), Vector2(.006, -.007), Vector2(.0105, 0),
					Vector2(.0105, .105), Vector2(.006, .112), Vector2(0, .115)], 10)
		_pull(p, Vector3(side * .073, 1.103, .090))
	p.edge = .004
	p.box(Vector3(0, 1.342, .0905), Vector3(.024, 2.63, .014), color)
	panes.stamp(p)
	return p


# A bar on two feet.
func _pull(p: Piece, at: Vector3) -> void:
	var out := Vector3.BACK * .062
	for side: float in [-1.0, 1.0]:
		var foot := at + Vector3.UP * side * .135
		p.turn(foot, Vector3.BACK, [LILAC, Vector2(.024, 0), Vector2(.024, .003), Vector2(.020, .0065), Vector2(.012, .008),
				Vector2(.0095, .013), Vector2(.0095, .055)], 16)
		p.turn(at + out + Vector3.UP * side * .158, Vector3.UP * side, [LILAC, Vector2(.0125, -.040), Vector2(.0165, -.036), Vector2(.0165, -.008),
				Vector2(.0125, -.004), Vector2(.011, .001), Vector2(.0155, .006), Vector2(.0175, .013), Vector2(.0155, .021),
				Vector2(.009, .0265), Vector2(0, .028)], 14)
	p.twist(at + out - Vector3.UP * .122, .244, .0150, .24, LILAC, LILAC.lightened(.25), 16)


# --- the two fronts ---------------------------------------------------------------------------------

func _confectionery(span: float) -> void:
	var x := span*.5-4.58
	_door(x-4.26,BLUE)
	_holes.append(Rect2(x-3.08,.535,6.16,2.29))
	_lights.clear(_b.frame,x,1.68,6.16,2.29,.025)
	_window(x,1.68,6.16,2.29,.097)
	_b.moulding(Vector3(x-3.245,.3045,0),6.49,[Vector2(0,.140),Vector2(.142,.128),Vector2(.158,.122),Vector2(.166,.110),
			Vector2(.166,.086),Vector2(.158,.074),Vector2(.140,.068),Vector2(.128,.050),Vector2(.122,.020),Vector2(.112,.004),
			Vector2(0,.004)],TEAL)
	for s: float in [-1,1]:
		_bar(Rect2(x+s*1.789,.535,0,2.29),.033,.092,TEAL)
	_display(x,1.68,6.16,2.29,true)
	# Painted on the glass, with a shade behind every letter.
	for line: Array in [["CANDY",2.133,3.372,.625],["MOST",1.652,1.271,.22],["DANDY",1.182,3.38,.613]]:
		_d.lettering(line[0],Vector3(x+.016,line[1]-.016,.0268),line[2],line[3],AQUA)
		_d.lettering(line[0],Vector3(x,line[1],.0284),line[2],line[3],TEAL)
	_awning(x)
	_dome(x-4.26)


# The moulded frame of a shop window.
func _window(x: float, y: float, w: float, h: float, t: float) -> void:
	_b.casing(Rect2(x - w / 2, y - h / 2, w, h), [TEAL, Vector2(t, 0), Vector2(t, .064), Vector2(t - .012, .078), Vector2(.040, .078),
			Vector2(.032, .070), Vector2(.018, .070), Vector2(.012, .064), Vector2(0, .064), Vector2(0, -.004)])


func _ice_cream(span: float) -> void:
	var step := (span-1.36)/3
	_door(0,TEAL)
	for s: float in [-1,1]:
		var x := step*s
		var w := step-.68
		_holes.append(Rect2(x-.5*w,.69,w,1.898))
		_lights.clear(_b.frame,x,1.639,w,1.898,.022)
		_window(x,1.639,w,1.898,.08)
		_display(x,1.639,w,1.898,false)
		_box(x,.446,.073,w+.157,.288,.146,AQUA)
		_b.moulding(Vector3(x-w*.5-.095,.588,0),w+.19,[Vector2(0,.026),Vector2(.158,.022),Vector2(.172,.016),Vector2(.176,.006),
				Vector2(.172,-.004),Vector2(.158,-.010),Vector2(0,-.010)],TEAL)
		for k in 3:
			_field(Rect2(x+(k-1.5)*w/3+.05,.344,w/3-.10,.186),.146,AQUA)
		_tree(s*(span*.5-1.03))
		var board := step*.5-1.084
		_box(s*(step*.25+.33),1.468,.046,board,2.32,.092,AQUA)
		_field(Rect2(s*(step*.25+.33)-board*.5+.10,.42,board-.20,2.10),.092,AQUA)
	_put(_b, "sign", _sign, Vector3(0,2.91,0))
	_b.lettering("SCOOPS",Vector3(0,2.91,.2905),3.124,.405,ROSE)
	_put(_d, "words", _words, Vector3(0,2.91,.306))


# A sunk field with a bead round it.
func _field(hole: Rect2, out: float, tint: Color) -> void:
	_d.casing(hole, [tint, Vector2(.016, out), Vector2(.012, out + .010), Vector2(.004, out + .010), Vector2(-.006, out + .001),
			tint.darkened(.13), Vector2(-INF, out + .001)])


func _sign() -> Piece:
	var p := Piece.new(MADE)
	p.edge = .016
	p.box(Vector3(0, 0, .163), Vector3(3.437, .61, .202), GRAPE)
	p.made = {}
	p.casing(Rect2(-1.658, -.2545, 3.316, .509), [CREAM, Vector2(0, .255), Vector2(0, .282), Vector2(-.007, .289), Vector2(-INF, .289)], .03)
	return p


# Cut from a thick board. From afar one sees the flat ones behind them.
func _words() -> Piece:
	var p := Piece.new()
	p.letters("SCOOPS",3.124,.405,ROSE)
	return p


# --- what stands in the windows ---------------------------------------------------------------------


func _display(x: float, y: float, w: float, h: float, sweet: bool) -> void:
	var low := y-h*.5
	_made(MADE_WINDOW)
	_box(x,y,-.953,w+.016,h+.012,.035,MINT)
	# Wide stripes on the back wall, a shade lighter than the paint between them.
	var bands := roundi(w / .56)
	for i in bands:
		_d.panel(x + (i + .5 - bands * .5) * w / bands, y, -.9325, w / bands * .5, h, MINT.lightened(.22))
	for side: float in [-1,1]:
		_box(x+side*(w*.5+.014),y,-.468,.028,h,.936,AQUA)
		_box(x,y+side*(h*.5+.014),-.468,w,.028,.936,TEAL)
	# The counter one sees is indoors with the sweets, so no snow lies on it. A plain one stands in it for the far end of the street.
	var tint := AQUA if sweet else BLUSH
	_box(x,low+.115,-.565,w-.09,.23,.62,tint)
	_put(_goods, "counter %.3f" % w, _counter.bind(w-.061, tint), Vector3(x, low, 0))
	_made(MADE)
	_tube(x, y+h*.5, w-.30)
	var count := 11 if sweet else 7
	for i in count:
		var at := Vector3(x+(i+.5-count*.5)*(w-.08)/count,low+.24,-.505)
		var kind := i % 6
		if sweet:
			var tall := .247+.113*(i%3)
			_put(_goods, "jar %d" % kind, _jar.bind(kind), at, .22 * sin(i * 2.7))
			_put(_glass, "glass %d" % (i % 3), _jar_glass.bind(tall), at)
		else:
			_put(_goods, "cone %d" % kind, _cone.bind(kind), at, .35 * sin(i * 2.7))
	if sweet:
		for side: float in [-1.0, 1.0]:
			_put(_goods, "lollipops", _lollipops, Vector3(x + side * 2.487, low + .24, -.765), side * .12)


# A counter with a round nose, and shelf paper with a scalloped edge. In front of it lies the floor of the window.
func _counter(w: float, tint: Color) -> Piece:
	var p := Piece.new(MADE_WINDOW)
	p.box(Vector3(0, .0015, -.121), Vector3(w + .06, .003, .238), TEAL)
	p.moulding(Vector3(-w / 2, 0, -.881), w, [Vector2(0, .24), Vector2(.632, .24), Vector2(.644, .236), Vector2(.650, .227),
			Vector2(.650, .217), Vector2(.644, .208), Vector2(.634, .204), Vector2(.630, .198), Vector2(.630, 0), Vector2(0, 0)], tint, 1)
	var count := roundi(w / .094)
	var wide := w / count
	for i in count:
		var hub := Vector3((i + .5) * wide - w / 2, .172, -.2475)
		p.panel(hub.x, .191, hub.z, wide, .038, CREAM)
		var before := hub + Vector3.LEFT * wide / 2
		for k in range(1, 9):
			var after := hub + Vector3(-cos(PI * k / 8) * wide / 2, -sin(PI * k / 8) * .040, 0)
			p.face(hub, before, after, CREAM)
			before = after
		# A hole is punched in every scallop.
		var dot := hub + Vector3(0, -.012, .0006)
		for k in 8:
			p.face(dot, dot + Vector3(cos(TAU * k / 8), sin(TAU * k / 8), 0) * .0095,
					dot + Vector3(cos(TAU * (k + 1) / 8), sin(TAU * (k + 1) / 8), 0) * .0095, tint.darkened(.35))
	return p


# A tube light under the ceiling of the window. At night it burns and throws a warm patch on the pavement, as in the other shops.
func _tube(x: float, top: float, w: float) -> void:
	var p := Piece.new(MADE_TUBE)
	p.edge = .004
	p.box(Vector3(0, -.011, 0), Vector3(w, .022, .058), TEAL)
	for side: float in [-1.0, 1.0]:
		p.box(Vector3(side * (w / 2 - .012), -.034, 0), Vector3(.024, .046, .034), TEAL)
	p.strut(Vector3(.024 - w / 2, -.043, 0), Vector3(w / 2 - .024, -.043, 0), .013, CREAM, 14)
	var at := Vector3(x, top, -.115)
	p.stamp(_goods, Transform3D(Basis.IDENTITY, at))
	var run := Vector3.RIGHT * (w - .05)
	for k in 5:
		var line: Array[Vector3] = []
		for turn: float in [-2.4 + .6 * k, -1.8 + .6 * k]:
			line.append(at + Vector3(.025 - w / 2, -.043 + .0136 * sin(turn), .0136 * cos(turn)))
		_lights.highlight(_b.frame, line[0], line[0] + run, line[1] + run, line[1], Color("ffe9b0"))
	for side: float in ([-1.0, 1.0] if w > 4.0 else [0.0]):
		_lights.spills.append([_b.frame * Vector3(x + side * w / 4, top - .62, .62), _id, w / (2.0 if side else 1.0)])


# --- sweets -----------------------------------------------------------------------------------------

# A jar stands on the origin. The sweets lie against the glass in front. What shows between them is a plain drum in
# their colour, for nobody looks at a shop window from inside.
func _jar(kind: int) -> Piece:
	var tall := .247 + .113 * (kind % 3)
	var tint: Color = SUGAR[kind]
	var p := Piece.new([MADE_BOILED, MADE_WRAPPED, MADE_BOILED, MADE_SUGARED, MADE_BOILED, MADE_BOILED][kind])
	var full: float = tall - [.045, .050, .110, .050, .035, .060][kind]
	p.turn(Vector3.ZERO, Vector3.UP, [tint.darkened(.12), Vector2(.106, .006), Vector2(.106, full - .050), Vector2(.080, full - .012), Vector2(0, full)], 14)
	match kind:
		0:      # gumballs
			var balls: Array[Piece] = []
			for shade: Color in [ROSE, ROSE.lightened(.24), PINK, ROSE.darkened(.18), CREAM]:
				balls.append(_gumball(shade))
			for row in 3:
				for i in 5 + row % 2:
					var way := _out(deg_to_rad(-84 + 42 * i - 21 * (row % 2)))
					balls[[0, 1, 2, 0, 3, 4, 1, 0, 2, 3][(row * 7 + i * 3) % 10]].stamp(p,
							Transform3D(_facing(way * .5 + Vector3(0, .35, .7)), way * .116 + Vector3.UP * (.046 + .0725 * row)))
			for i in 4:
				balls[i].stamp(p, Transform3D(_facing(Vector3(0, 1, .6)), _out(TAU * i / 4 + .4) * .064 + Vector3.UP * .228))
		1:      # toffees in twists of paper
			var toffees: Array[Piece] = [_toffee(HONEY), _toffee(HONEY.lightened(.35)), _toffee(AMBER)]
			for row in 5:
				for i in 4 - row % 2:
					var n := row * 4 + i
					var way := _out(deg_to_rad(-84 + 54 * i + 27 * (row % 2) + 8 * _odd(n, 1)))
					var lift := .044 + .0755 * row + .012 * _odd(n, 2)
					var tip := .9 * (_odd(n, 3) - .5) + (.35 if n % 2 else -.35)
					toffees[[0, 1, 0, 2, 0][n % 5]].stamp(p, Transform3D(_facing(way + Vector3(0, .25 if row < 4 else .9, .25)) * Basis(Vector3.BACK, tip),
							way * (.122 if row < 4 else .085) + Vector3.UP * lift))
		2:      # sticks
			for i in 9:
				var way := _out(deg_to_rad(-106 + 26.5 * i))
				var lean := Basis(Vector3.BACK, .05 * (_odd(i, 4) - .5))
				_stick(BLUE if i % 3 != 1 else BLUE.lightened(.38), .385 + .06 * _odd(i, 5)).stamp(p,
						Transform3D(lean * Basis(Vector3.UP, .45 * way.x), way * .127 + Vector3.UP * .008))
		3:      # gumdrops
			var drops: Array[Piece] = [_gumdrop(GRAPE.lightened(.16)), _gumdrop(LILAC), _gumdrop(LILAC.lightened(.28))]
			for row in 3:
				for i in 5 + row % 2:
					var n := row * 6 + i
					var way := _out(deg_to_rad(-84 + 42 * i - 21 * (row % 2)))
					var top := way * .8 + Vector3(1.3 * (_odd(n, 6) - .5), 1.5 * _odd(n, 7) - .1, .3)
					drops[[0, 1, 2, 1, 0, 1, 2][n % 7]].stamp(p, Transform3D(_facing(top), way * .121 + Vector3.UP * (.042 + .071 * row)
							- top.normalized() * .027))
			for i in 4:
				drops[i % 3].stamp(p, Transform3D(_facing(Vector3(.4 * sin(i * 2.0), 1, .3)), _out(TAU * i / 4 + .5) * .066 + Vector3.UP * .197))
		4:      # mints with a swirl
			var mint := _mint()
			for row in 4:
				for i in 5 - row % 2:
					var n := row * 5 + i
					var way := _out(deg_to_rad(-94 + 47 * i + 23.5 * (row % 2)))
					mint.stamp(p, Transform3D(_facing(way + Vector3(.7 * (_odd(n, 8) - .5), .7 * _odd(n, 9) - .15 + .8 * (row / 3), .2)) * Basis(Vector3.BACK, n * 1.3),
							way * (.128 if row < 3 else .105) + Vector3.UP * (.060 + .092 * row)))
		5:      # striped balls
			var humbug := _humbug()
			for row in 4:
				for i in (4 if row % 2 else 3):
					var n := row * 5 + i
					var way := _out(deg_to_rad((-117 if row % 2 else -78) + 78 * i))
					humbug.stamp(p, Transform3D(_facing(way * .7 + Vector3(1.1 * (_odd(n, 10) - .5), .9 * _odd(n, 11) - .2, .7)),
							way * .0985 + Vector3.UP * (.070 + .109 * row)))
	_deepen(p, tall)
	_lid().stamp(p, Transform3D(Basis.IDENTITY, Vector3.UP * (tall + .052)))
	return p


static func _out(turn: float) -> Vector3:
	return Vector3(sin(turn), 0, cos(turn))


# +Z looks this way.
static func _facing(way: Vector3) -> Basis:
	return Basis.looking_at(way.normalized(), Vector3.UP if absf(way.normalized().y) < .98 else Vector3.BACK, true)


# The light falls off between the sweets.
func _deepen(p: Piece, tall: float) -> void:
	for i in p._points.size():
		var at := p._points[i]
		var open := maxf(smoothstep(.088, .150, Vector2(at.x, at.z).length()), smoothstep(tall - .055, tall + .005, at.y))
		p._colors[i] = p._colors[i].darkened(.58 * (1.0 - open))


func _gumball(tint: Color) -> Piece:
	var p := Piece.new(MADE_BOILED)
	p.turn(Vector3.ZERO, Vector3.BACK, [tint, Vector2(.0375, -.0190), Vector2(.0412, .0082), Vector2(.0262, .0328),
			Vector2(0, .0420)], 12)
	return p


# Its body lies along x, with a fan of pleats at either end.
func _toffee(tint: Color) -> Piece:
	var p := Piece.new(MADE_WRAPPED)
	var rows: Array[PackedVector3Array] = []
	for stop: Vector2 in [Vector2(-.044, .010), Vector2(-.034, .029), Vector2(-.016, .0345), Vector2(.016, .0345), Vector2(.034, .029),
			Vector2(.044, .010)]:
		var row := PackedVector3Array()
		for k in 7:
			var a := deg_to_rad(-102 + 34 * k)
			row.push_back(Vector3(stop.x, sin(a) * stop.y, cos(a) * stop.y))
		rows.push_back(row)
	p.sheet(rows, tint)
	for side: float in [-1.0, 1.0]:
		var near := PackedVector3Array()
		var far := PackedVector3Array()
		for k in 7:
			var v := k / 3.0 - 1.0
			near.push_back(Vector3(side * .043, v * .009, .004 if k % 2 else -.002))
			far.push_back(Vector3(side * (.078 - .010 * v * v), v * .034, .009 if k % 2 else -.004))
		for k in 6:
			var shade := tint.lightened(.25) if k % 2 else tint
			if side > 0:
				p.face(near[k], far[k], far[k + 1], shade, near[k + 1])
			else:
				p.face(far[k], near[k], near[k + 1], shade, far[k + 1])
	return p


# Only its front is there. The stripes follow the diagonals of a net, so their edges are clean.
func _stick(tint: Color, tall: float) -> Piece:
	const R := .029
	const ACROSS := 6
	var p := Piece.new(MADE_BOILED)
	var up := roundi(tall / .031)
	for j in ACROSS:
		for k in up:
			var corner := []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var way := _out(PI / 6 * (j + c.x - ACROSS * .5))
				corner.append([way * R + Vector3.UP * (k + c.y) * tall / up, way])
			for half in 2:
				var shade := CREAM if (j + k + half) / 2 % 2 else tint
				for c: int in ([0, 1, 3] if half == 0 else [1, 2, 3]):
					p._points.push_back(corner[c][0])
					p._normals.push_back(corner[c][1])
					p._colors.push_back(shade)
				var n := p._points.size()
				p._indices.append_array([n - 3, n - 1, n - 2])
	if p.made:
		p._piece(0, Vector3.UP)
	p.turn(Vector3.UP * tall, Vector3.UP, [CREAM, Vector2(R, 0), Vector2(R * .72, .0095), Vector2(0, .0145)], 12)
	return p


func _gumdrop(tint: Color) -> Piece:
	var p := Piece.new(MADE_SUGARED)
	p.turn(Vector3.ZERO, Vector3.BACK, [tint, Vector2(.0340, 0), Vector2(.0385, .007), Vector2(.0330, .036), Vector2(.0215, .053), Vector2(0, .059)], 12)
	return p


# A disc of boiled sugar with a pinwheel in it.
func _mint() -> Piece:
	const SECTORS := 14
	var p := Piece.new(MADE_BOILED)
	for k in SECTORS:
		var rows: Array[PackedVector3Array] = []
		for i in range(-1, 3):
			var row := PackedVector3Array()
			for stop: Vector3 in [Vector3(.054, -.010, .62), Vector3(.0565, .002, .62), Vector3(.050, .0115, .50), Vector3(.028, .0145, .20), Vector3(0, .0145, 0)]:
				var a := TAU * (k + i) / SECTORS + stop.z
				row.push_back(Vector3(cos(a) * stop.x, sin(a) * stop.x, stop.y))
			rows.push_back(row)
		p.sheet(rows, CREAM if k % 2 else PINK, true)
	return p


# A round one with stripes from pole to pole.
func _humbug() -> Piece:
	const SECTORS := 16
	const R := .0665
	var p := Piece.new(MADE_BOILED)
	for k in SECTORS:
		var rows: Array[PackedVector3Array] = []
		for i in range(-1, 3):
			var row := PackedVector3Array()
			for tilt: float in [118.0, 88.0, 58.0, 29.0, 0.0]:
				var a := TAU * (k + i) / SECTORS + .006 * tilt
				var t := deg_to_rad(tilt)
				row.push_back(Vector3(cos(a) * sin(t), sin(a) * sin(t), cos(t)) * R)
			rows.push_back(row)
		p.sheet(rows, CREAM if k % 2 else TEAL.lightened(.12), true)
	return p


# It lies on the glass with a cream seal under it, and has a round knob.
func _lid() -> Piece:
	if not _drawn.has("lid"):
		var p := Piece.new(MADE_LID)
		p.turn(Vector3.ZERO, Vector3.UP, [CREAM, Vector2(.1170, -.0085), Vector2(.1190, 0), GRAPE] + _bead(.0105, .1190, .1310, .0095, 5)
				+ [Vector2(.1130, .0275), Vector2(.0920, .0365), Vector2(.0600, .0435), Vector2(.0120, .0470)], 24)
		p.turn(Vector3.UP * .046, Vector3.UP, [GRAPE, Vector2(.0125, 0), Vector2(.0115, .006)] + _bead(.0240, .0080, .0252, .0165, 6), 14)
		_drawn["lid"] = p
	return _drawn["lid"]


# Real glass, with a pale foot where it is thick and two lights down the front.
func _jar_glass(tall: float) -> Piece:
	const CLEAR := Color(.55, .79, .9, .12)      # as the panes of lights/windows.gd
	var p := Piece.new()
	p.turn(Vector3.ZERO, Vector3.UP, [CLEAR, Vector2(.150, .003), Vector2(.1655, .008), Vector2(.1680, .018), Vector2(.1680, tall - .014),
			Vector2(.1640, tall + .008), Vector2(.1500, tall + .026), Vector2(.1290, tall + .039), Vector2(.1140, tall + .046)], 24)
	p.turn(Vector3.ZERO, Vector3.UP, [Color(.80, .95, .97, .40), Vector2(.1645, .0055), Vector2(.1684, .0165), Vector2(.1684, .0205)], 24)
	# Each: where, half its width, from, to, how bright. The short ones are the ends of a long one that breaks off.
	for light: Array in [[-.74, .062, .105, tall - .022, .42], [-.74, .062, .050, .078, .42], [.92, .034, .060, tall - .040, .22]]:
		var half: float = light[1]
		var rows: Array[PackedVector3Array] = []
		for i in 3:
			var row := PackedVector3Array()
			for j in 8:      # both ends are round
				var bow := deg_to_rad(-90 + 30 * j if j < 4 else -120 + 30 * j)
				var up: float = (light[2] + half * .168 if j < 4 else light[3] - half * .168) + half * .168 * sin(bow)
				row.push_back(_out(light[0] + half * (i - 1) * cos(bow)) * .1688 + Vector3.UP * up)
			rows.push_back(row)
		p.sheet(rows, Color(1, 1, 1, light[4]))
	return p


# Three giant ones in a turned block, tied with a bow.
func _lollipops() -> Piece:
	var p := Piece.new(MADE_STAND)
	p.turn(Vector3.ZERO, Vector3.UP, [GRAPE, Vector2(.084, 0), Vector2(.088, .004), Vector2(.088, .016), Vector2(.082, .022), Vector2(.072, .026),
			Vector2(.069, .034), LILAC, Vector2(.075, .038), Vector2(.075, .050), Vector2(.069, .054),
			GRAPE, Vector2(.071, .078), Vector2(.066, .088), Vector2(.050, .094), Vector2(0, .097)], 24)
	var boiled := Piece.new(MADE_BOILED)
	for one: Array in [[0.0, .80, .160, PINK, CREAM], [-.235, .575, .128, BLUE, CREAM], [.225, .64, .128, HONEY, ROSE]]:
		var foot := Vector3(one[0] * .12, .080, .012 * signf(.1 - absf(one[0])))
		var head := Vector3(one[0], one[1], .02 if one[0] == 0.0 else -.012)
		p.strut(foot, head, .0085, CREAM, 10)
		var way := (head - foot).normalized()
		_swirl(one[3], one[4]).stamp(boiled, Transform3D(Basis(Vector3.BACK, -atan2(way.x, way.y)) * Basis.from_scale(Vector3.ONE * one[2] / .16),
				head + Vector3.BACK * .004))
	_bow(p, Vector3(0, .80 - .160 - .030, .022))
	boiled.stamp(p)
	return p


# Two ropes of sugar rolled up together. The last round thins out, so the outline is a true circle.
func _swirl(one: Color, other: Color) -> Piece:
	const R := .16
	const PITCH := .072      # between two rounds of the same rope
	const STEP := PI / 12
	var p := Piece.new(MADE_BOILED)
	p.turn(Vector3.ZERO, Vector3.BACK, [one.darkened(.1), Vector2(.146, -.013), Vector2(.157, -.009), Vector2(.1605, -.001), Vector2(.1595, .005)], 36)
	p.turn(Vector3.BACK * .008, Vector3.BACK, [one, Vector2(.0085, 0), Vector2(.0060, .0068), Vector2(0, .0088)], 12)
	var rounds := ceili((TAU * R / PITCH + PI) / STEP)
	for arm in 2:
		var rows: Array[PackedVector3Array] = []
		for j in 5:      # from the inner side of the rope over its back to the outer side
			var row := PackedVector3Array()
			for i in range(1, rounds + 1):
				var far := minf(PITCH * STEP * i / TAU, R)
				var near := clampf(PITCH * (STEP * i - PI) / TAU, 0.0, R)
				var a := STEP * i + PI * arm
				var reach := lerpf(near, far, (1.0 - cos(PI * j / 4)) / 2)
				var lift := .004 + .0165 * sin(PI * j / 4) * sqrt((far - near) / (PITCH / 2))
				row.push_back(Vector3(cos(a) * reach, sin(a) * reach, lift))
			rows.push_back(row)
		p.sheet(rows, one if arm == 0 else other)
	return p


func _bow(p: Piece, at: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		var loop := Piece.flow([Vector3.ZERO, Vector3(side * .022, .016, .006), Vector3(side * .050, .024, .004), Vector3(side * .062, .006, 0),
				Vector3(side * .048, -.012, .002), Vector3(side * .020, -.007, .005), Vector3.ZERO], 3)
		var tail := Piece.flow([Vector3.ZERO, Vector3(side * .012, -.026, .006), Vector3(side * .026, -.058, .002)], 3)
		for path: PackedVector3Array in [loop, tail]:
			var rings: Array[PackedVector3Array] = []
			var tints := PackedColorArray()
			for i in path.size():
				var on := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
				var up := on.cross(Vector3.BACK).normalized()
				rings.push_back(Piece._slice(at + path[i], up, Vector3.BACK, Vector2(.0016, .0095), .0008))
				tints.push_back(ROSE)
			p.skin(rings, tints)
	p.ball(at + Vector3.BACK * .004, Vector3(.0105, .0095, .0105), ROSE, 12, 6)


# --- ice creams -------------------------------------------------------------------------------------

# A cone stands with its tip on the origin.
func _cone(kind: int) -> Piece:
	var p := Piece.new(MADE_ICES)
	_wafer(p)
	var tint: Color = SUGAR[kind]
	# What the second ball hides of the first is not drawn.
	_scoop(p, Vector3.UP * .411, Vector3(.184, .172, .184), .050, tint, kind * 1.7, 90 if kind % 2 else 56)
	for k in 2:
		_drip(p, -.55 + 1.15 * k + .2 * sin(kind * 2.0), .060 + .035 * _odd(kind, k), tint)
	if kind % 2 == 0:
		_scoop(p, Vector3.UP * .629, Vector3(.164, .156, .164), .088, CREAM, kind * 2.3 + 1.0)
		_cherry().stamp(p, Transform3D(Basis(Vector3.UP, kind * 1.1), Vector3(.012, .629 + .150, .01)))
	else:
		_sprinkle(p, Vector3.UP * .411, Vector3(.184, .172, .184), kind)
	var holder := Piece.new(MADE_HOLDER)
	holder.turn(Vector3.ZERO, Vector3.UP, [CREAM, Vector2(.088, 0), Vector2(.092, .005), Vector2(.087, .014), Vector2(.062, .022), Vector2(.052, .038),
			Vector2(.060, .057), Vector2(.061, .066), Vector2(.051, .066)], 20)
	holder.stamp(p)
	return p


# A waffle cone: ribs wind up both ways round it and leave the diamonds between them. The back stays smooth.
func _wafer(p: Piece) -> void:
	const RIBS := 9
	const STEPS := 11
	p.turn(Vector3.ZERO, Vector3.UP, [AMBER.darkened(.16), Vector2(.0235, 0), Vector2(.1660, .355)], 28)
	var slope := Vector2(.9275, -.3737)      # straight out of the side of the cone, as (outwards, up)
	for hand: float in [-1.0, 1.0]:
		for k in RIBS:
			var line := []      # [where, straight out]
			for i in STEPS + 1:
				var s := float(i) / STEPS
				var r := .0265 * exp(s * 1.838)
				var a := TAU * k / RIBS + hand * s * deg_to_rad(220)
				if cos(a) > -.62:
					line.append([_out(a) * r + Vector3.UP * (r - .025) / .4028, _out(a) * slope.x + Vector3.UP * slope.y, r])
				if (cos(a) <= -.62 or i == STEPS) and line:
					_rib(p, line)
					line = []
	p.turn(Vector3.ZERO, Vector3.UP, [AMBER, Vector2(.1520, .325), Vector2(.1725, .327), Vector2(.1805, .336), Vector2(.1805, .350),
			Vector2(.1725, .359)], 28)


func _rib(p: Piece, line: Array) -> void:
	if line.size() < 2:
		return
	var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for i in line.size():
		var on: Vector3 = (line[mini(i + 1, line.size() - 1)][0] - line[maxi(i - 1, 0)][0]).normalized()
		var side: Vector3 = on.cross(line[i][1]) * (.0040 + .030 * line[i][2])
		var foot: Vector3 = line[i][0] - line[i][1] * (.001 + .030 * line[i][2])      # in the wafer, or light shines through under it
		rows[0].push_back(foot - side)
		rows[1].push_back(line[i][0] + line[i][1] * (.003 + .022 * line[i][2]))
		rows[2].push_back(foot + side)
	p.sheet(rows, AMBER.lightened(.10))


# One ball of ice cream, with the ragged foot that the scoop leaves. `foot`: how far under its middle that is.
# `top`: where the drawing ends, in degrees over the middle.
func _scoop(p: Piece, at: Vector3, size: Vector3, foot: float, tint: Color, turn: float, top := 90.0) -> void:
	const SIDES := 30
	var r := size.x * sqrt(1.0 - pow(foot / size.y, 2.0))
	var stops := [Vector3(r - .034, -foot - .002, 0), Vector3(r + .003, -foot - .010, 1), Vector3(r + .018, -foot - .002, 1),
			Vector3(r + .0185, -foot + .012, .8), Vector3(r + .009, -foot + .024, .45)]      # (out, up, how ragged)
	var low := asin((.030 - foot) / size.y)
	var steps := ceili((deg_to_rad(top) - low) / .215)
	for j in steps + 1:
		var tilt := lerpf(low, deg_to_rad(top), float(j) / steps)
		stops.append(Vector3(cos(tilt) * size.x, sin(tilt) * size.y, 0))
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for stop: Vector3 in stops:
		var ring := PackedVector3Array()
		for i in SIDES:
			var a := TAU * i / SIDES
			var wave := .5 * sin(5 * a + turn) + .35 * sin(8 * a + 2 * turn) + .3 * sin(3 * a - turn)
			# The ball itself is not quite round either.
			var out := stop.x * (1.0 + .016 * sin(3 * a + turn + 14 * stop.y) * minf(1.0, stop.x / size.x * 1.4)) + .009 * wave * stop.z
			ring.push_back(at + Vector3(cos(a) * out, stop.y - .011 * wave * stop.z, -sin(a) * out))
		rings.push_back(ring)
		tints.push_back(tint)
	p.skin(rings, tints)


# What has begun to melt runs down over the rim.
func _drip(p: Piece, turn: float, long: float, tint: Color) -> void:
	var out := _out(turn)
	var low := .345 - long
	var line := Piece.flow([out * .186 + Vector3.UP * .372, out * .189 + Vector3.UP * .343, out * .176 + Vector3.UP * .318,
			out * (.035 + .4028 * low) + Vector3.UP * low], 2)
	var run := Piece.length(line)
	p.sweep(line, [tint, Vector2(.013, 0), Vector2(.0125, run * .35), Vector2(.0135, run * .62), Vector2(.0175, run * .82), Vector2(.0140, run * .95),
			Vector2(0, run + .004)], 9, Vector2(1, .8), out.cross(Vector3.UP))


func _cherry() -> Piece:
	if not _drawn.has("cherry"):
		var p := Piece.new(MADE_CHERRY)
		p.turn(Vector3.ZERO, Vector3.UP, [ROSE, Vector2(.0140, .0015), Vector2(.0275, .0065), Vector2(.0355, .0180), Vector2(.0372, .0300),
				Vector2(.0330, .0435), Vector2(.0230, .0545), Vector2(.0100, .0585), Vector2(0, .0555)], 16)
		p.pipe(Piece.flow([Vector3(0, .052, 0), Vector3(.005, .080, 0), Vector3(.017, .102, .003), Vector3(.034, .116, .006)], 2), .0028, .0040, INK, 6)
		_drawn["cherry"] = p
	return _drawn["cherry"]


# Sugar straws on a single scoop.
func _sprinkle(p: Piece, at: Vector3, size: Vector3, kind: int) -> void:
	var tints := [CREAM, PINK, BLUE, ROSE, HONEY]
	tints.erase(SUGAR[kind])
	for i in 13:
		var up := 1.0 - .56 * (i + .5) / 13
		var a := i * 2.4 + kind
		var out := Vector3(cos(a) * sqrt(1.0 - up * up), up, sin(a) * sqrt(1.0 - up * up))
		var way := out.cross(Vector3.UP.rotated(Vector3.RIGHT, i * 1.9)).normalized() * .0135
		var middle := at + size * out * 1.012
		p.turn(middle - way, way, [tints[i % 4], Vector2(0, -.001), Vector2(.0052, .002), Vector2(.0052, .025), Vector2(0, .028)], 6)


# --- the trees in their pots ------------------------------------------------------------------------

func _tree(x: float) -> void:
	var at := Vector3(x,0,.72)
	_put(_d, "pot", _pot, at)
	_b.made = {}
	_b.turn(at, Vector3.UP, [GRAPE, Vector2(.190, .02), Vector2(.235, .56), SEAM, Vector2(.055, .565), Vector2(.050, 1.90)], 10)
	_b.made = MADE
	# Three bushes on one stem, each smaller than the last, like soft ice. The planter grows them.
	for tier: Array in [[1.43, 1.0, 14], [1.96, .80, 15], [2.44, .56, 14]]:
		_green.add(&"shrub", _b.frame * (at + Vector3.UP * tier[0]), x + tier[0] * 2.4, tier[1], tier[2])


# Pleated like the paper case of a cake, with a rolled rim.
func _pot() -> Piece:
	const PLEATS := 26
	var p := Piece.new(MADE_POT)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for stop: Vector3 in [Vector3(.206, .022, 0), Vector3(.2205, .032, .5), Vector3(.2255, .060, 1), Vector3(.2430, .27, 1), Vector3(.2620, .49, 1), Vector3(.2630, .512, .4)]:
		var ring := PackedVector3Array()
		for i in PLEATS * 2:
			var a := TAU * i / (PLEATS * 2)
			var r := stop.x + (.0055 if i % 2 else -.0055) * stop.z
			ring.push_back(Vector3(cos(a) * r, stop.y, -sin(a) * r))
		rings.push_back(ring)
		tints.push_back(GRAPE)
	p.skin(rings, tints, Vector3.UP)
	p.turn(Vector3.ZERO, Vector3.UP, [GRAPE, Vector2(.205, 0), Vector2(.213, .004), Vector2(.213, .018), Vector2(.206, .023)], 32)
	p.turn(Vector3.ZERO, Vector3.UP, [LILAC, Vector2(.258, .502), Vector2(.272, .504), Vector2(.284, .511), Vector2(.290, .524), Vector2(.290, .586),
			Vector2(.286, .601), Vector2(.276, .610), Vector2(.264, .610), Vector2(.255, .602), Vector2(.252, .588), Vector2(.250, .560)], 36)
	p.turn(Vector3.ZERO, Vector3.UP, [INK, Vector2(.252, .578), Vector2(.190, .590), Vector2(.100, .604), Vector2(0, .612)], 24)
	for i in 14:      # clods
		var out := _out(i * 2.4) * (.115 + .11 * _odd(i, 12))
		p.ball(out + Vector3.UP * (.598 - .09 * maxf(out.length() - .14, 0)), Vector3(.022, .012, .018) * (.7 + .7 * _odd(i, 13)), INK.lightened(.06 * (i % 3)), 8, 4)
	# The trunk spreads at the foot and is not quite straight.
	rings = []
	tints = PackedColorArray()
	for j in 9:
		var y: float = [.575, .600, .635, .72, .95, 1.20, 1.50, 1.75, 1.95][j]
		var r: float = [.125, .108, .093, .083, .076, .071, .066, .063, .060][j]
		var ring := PackedVector3Array()
		for i in 16:
			var a := TAU * i / 16
			var root := r * (1.0 + (.16 * maxf(0.0, 1.0 - j / 3.0) + .035) * sin(5 * a + .6 * y))
			ring.push_back(Vector3(cos(a) * root + .014 * sin(4.2 * (y - .575)), y, -sin(a) * root + .010 * sin(3.1 * (y - .575))))
		rings.push_back(ring)
		tints.push_back(SEAM)
	p.skin(rings, tints, Vector3.UP)
	return p


# --- the awning and its posts -----------------------------------------------------------------------

func _awning(x: float) -> void:
	var at := Vector3(x, 0, 0)
	_put(_b, "awning", _awning_cloth, at)
	_put(_d, "awning trim", _awning_trim, at)
	for side: float in [-1,1]:
		_put(_d, "post", _post, at + Vector3(side * 2.94, 0, 1.14))
	_put(_b, "awning far", _awning_far, at)


# The line of the cloth, from the front of the drop over the bar and up to the wall. `under`: along its lower side.
static func _drape(under := false) -> PackedVector3Array:
	var bar := Vector3(0, 2.500, 1.296)
	var up := Vector3(0, .9033, .4290)
	var r := .0185 if under else .0235
	var line := PackedVector3Array([Vector3(0, 2.371, bar.z + r)])
	for i in 5:
		line.push_back(bar + Vector3.BACK.slerp(up, i / 4.0) * r)
	var top := Vector3(0, 3.13, .012) - (up * .005 if under else Vector3.ZERO)
	for t: float in [.33, .67]:
		line.push_back(line[5].lerp(top, t) - up * .012 * sin(PI * t))      # it sags a little
	line.push_back(top)
	return line


func _awning_cloth() -> Piece:
	var p := Piece.new(MADE_AWNING)
	var over := _drape()
	var under := _drape(true)
	for j in STRIPES:
		var left := Vector3.RIGHT * (j * STRIPE - 3.39)
		var right := left + Vector3.RIGHT * STRIPE
		var tint := PINK if j%2==0 else CREAM
		var rows: Array[PackedVector3Array] = [_moved(over, left), _moved(over, right)]
		p.sheet(rows, tint)
		rows = [_moved(under, right), _moved(under, left)]
		p.sheet(rows, tint.darkened(.24))
	# The two ends. The dome over the door stands in the left one, so there the cloth is cut out round it.
	for side: float in [-1.0, 1.0]:
		for skin_side in 2:
			var line := _moved(over, Vector3.RIGHT * side * (3.39 - .005 * skin_side))
			var inner := PackedVector3Array()
			for i in line.size():
				var a := lerpf(.26, PI / 2, clampf((i - 1) / 6.0, 0, 1))
				inner.push_back(Vector3(line[0].x, 2.497, .012) if side > 0
						else Vector3(line[0].x, 2.423 + sin(a) * .298, .104 + cos(a) * .371 if i < line.size() - 1 else .012))
			var tint := PINK.darkened(.24) if skin_side else PINK
			for i in range(1, line.size() - 1):
				if (side > 0) != (skin_side == 1):
					p.face(line[i + 1], line[i], inner[i], tint, inner[i + 1])
				else:
					p.face(line[i], line[i + 1], inner[i + 1], tint, inner[i])
	return p


static func _moved(line: PackedVector3Array, by: Vector3) -> PackedVector3Array:
	return Transform3D(Basis.IDENTITY, by) * line


# The tongues, the piping along the ends, the bar in front, and the rafters that carry it all.
func _awning_trim() -> Piece:
	var p := Piece.new(MADE_AWNING)
	for j in STRIPES:
		var from := j * STRIPE - 3.39
		var tilt := .07 + .05 * sin(1.9 * j)      # no two of them hang alike
		var place := func(along: float, down: float, off: float) -> Vector3:
			return Vector3(from + along, 2.371 - down * cos(tilt) + off * sin(tilt), 1.317 + off * cos(tilt) + down * sin(tilt))
		p.tongue(place, STRIPE, .091, PINK if j%2==0 else CREAM, ROSE)
	# On the left the side drop begins in front of the dome.
	for side: float in [-1.0, 1.0]:
		var count := 3 if side < 0 else 5
		var deep := 1.317 - (.49 if side < 0 else .055)
		for j in count:
			var tint := CREAM if j%2==0 else PINK
			var wide := deep / count
			var place := func(along: float, down: float, off: float) -> Vector3:
				var z: float = 1.317 - (j * wide + along) if side > 0 else 1.317 - (j + 1) * wide + along
				return Vector3(side * (3.3875 + off + down * .06), 2.371 - down, z)
			p.tongue(place, wide, .091, tint, ROSE)
			p.face(place.call(0.0, .001, .0025), place.call(wide, .001, .0025), place.call(wide, -.129, .0025), tint, place.call(0.0, -.129, .0025))
			p.face(place.call(wide, .001, -.0025), place.call(0.0, .001, -.0025), place.call(0.0, -.129, -.0025), tint.darkened(.24), place.call(wide, -.129, -.0025))
		_cord(p, _moved(_drape(), Vector3.RIGHT * side * 3.389), .0085, ROSE)
		p.ball(Vector3(side * 3.389, 2.371, 1.3195), Vector3.ONE * .0087, ROSE, 8, 4)
		_cord(p, PackedVector3Array([Vector3(side * 3.386, 2.499, 1.318 - deep), Vector3(side * 3.386, 2.499, 1.318)]), .0085, ROSE)
		p.turn(Vector3(side * 3.385, 2.500, 1.296), Vector3.RIGHT * side, [GRAPE, Vector2(.017, -.01), Vector2(.017, .016), LILAC,
				Vector2(.025, .018), Vector2(.027, .023), Vector2(.025, .028), Vector2(.017, .032)] + _bead(.058, .006, .033, .025, 8), 18)
	p.edge = .006
	p.box(Vector3(0, 3.122, .017), Vector3(6.80, .058, .034), GRAPE)
	for k in 5:
		var at := 1.655 * (k - 2)
		p.strut(Vector3(at, 3.085, .02), Vector3(at, 2.556, 1.133), .017, GRAPE, 10)
	p.strut(Vector3(-3.36, 2.484, 1.194), Vector3(3.36, 2.484, 1.194), .011, LILAC, 10)
	return p


# The beam, and as much of the posts as one sees from the other end of the street. They cast the shadow.
func _awning_far() -> Piece:
	var p := Piece.new(MADE_AWNING)
	p.edge = .009
	p.box(Vector3(0, 2.516, 1.133), Vector3(6.73, .071, .13), GRAPE)
	p.edge = 0.0
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 2.94, 0, 1.14)
		p.box(at + Vector3.UP * .18, Vector3(.24, .36, .24), GRAPE)
		p.turn(at, Vector3.UP, [LILAC, Vector2(.095, .36), Vector2(.050, .60), GRAPE, Vector2(.050, 2.26),
				LILAC, Vector2(.130, 2.47)], 10)
	return p


# A turned post: a square foot with a button on every side, a vase, two lengths of barley sugar and a knob between them.
func _post() -> Piece:
	var p := Piece.new(MADE_POST)
	p.post(Vector3.ZERO, [GRAPE, Vector3(.140, 0, .007), Vector3(.140, .048, .007), Vector3(.134, .060, .007), Vector3(.125, .064, .007),
			Vector3(.125, .302, .007), Vector3(.134, .306, .007), Vector3(.140, .317, .007), Vector3(.140, .350, .007),
			Vector3(.132, .364, .007), Vector3(.095, .372, .007)])
	for k in 4:
		p.frame = Transform3D(Basis(Vector3.UP, PI / 2 * k), Vector3.ZERO)
		p.casing(Rect2(-.078, .108, .156, .150), [LILAC, Vector2(.009, .124), Vector2(.006, .130), Vector2(.001, .130), Vector2(-.002, .124)], .02)
		p.turn(Vector3(0, .183, .124), Vector3.BACK, [LILAC, Vector2(.048, 0), Vector2(.048, .004), Vector2(.041, .012), Vector2(.026, .019),
				Vector2(0, .022)], 14)
	p.frame = Transform3D.IDENTITY
	# Every ring closes in on the shaft, so nobody looks down into the post.
	p.turn(Vector3.ZERO, Vector3.UP, [LILAC] + _bead(.386, .104, .123, .017, 6) + [Vector2(.098, .428), Vector2(.086, .488), Vector2(.075, .555)]
			+ _bead(.641, .073, .1075, .036, 7) + _bead(.719, .077, .0995, .025, 6) + [Vector2(.079, .762), Vector2(.044, .772)], 20)
	p.twist(Vector3.UP * .755, .53, .0705, .42, GRAPE, LILAC, 22)
	_knob(p, 1.397)
	p.twist(Vector3.UP * 1.510, .60, .0680, .42, GRAPE, LILAC, 25)
	p.turn(Vector3.ZERO, Vector3.UP, [LILAC, Vector2(.044, 2.070), Vector2(.077, 2.080)] + _bead(2.118, .077, .0995, .025, 6)
			+ _bead(2.221, .075, .107, .034, 7) + [Vector2(.077, 2.295), Vector2(.087, 2.342), Vector2(.105, 2.390), Vector2(.138, 2.432),
			Vector2(.156, 2.446)], 20)
	p.post(Vector3.ZERO, [GRAPE, Vector3(.10, 2.444, .007), Vector3(.150, 2.444, .007), Vector3(.156, 2.450, .007), Vector3(.156, 2.472, .007),
			Vector3(.150, 2.4806, .007), Vector3(0, 2.4806, 0)])
	return p


# Cut like a boiled sweet, between two beads.
func _knob(p: Piece, y: float) -> void:
	for side: float in [-1.0, 1.0]:
		p.turn(Vector3.UP * (y + side * .150), Vector3.UP, [LILAC, Vector2(.044, -.030)] + _bead(0, .072, .1075, .034, 7) + [Vector2(.044, .030)], 20)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for j in 8:
		var tilt := deg_to_rad(-68 + 19.43 * j)
		var ring := PackedVector3Array()
		for i in 32:
			var a := TAU * i / 32
			var r := .128 * cos(tilt) * (1.0 - .085 * pow(absf(cos(4.0 * a)), 3.0))
			ring.push_back(Vector3(cos(a) * r, y + sin(tilt) * .132, -sin(a) * r))
		rings.push_back(ring)
		tints.push_back(GRAPE)
	p.skin(rings, tints, Vector3.UP)


# A round line with open ends: piping, a rib, a rail.
static func _cord(p: Piece, line: PackedVector3Array, r: float, tint: Color) -> void:
	p.sweep(line, [tint, Vector2(r, 0), Vector2(r, Piece.length(line))], 8)


# --- the dome over the door -------------------------------------------------------------------------

func _dome(x: float) -> void:
	_put(_b, "dome", _dome_cloth, Vector3(x, 0, 0))
	_put(_d, "dome trim", _dome_trim, Vector3(x, 0, 0))


# A point of the cloth: 0 to GORES from left to right, 0 at the rim to 1 at the top (under 0 it hangs), and how far off it.
# Between two ribs the cloth swells a little.
static func _dome_at(gore: float, lift: float, off := 0.0, swell := .022) -> Vector3:
	var a := PI * (1.0 - gore / GORES)
	var t := PI / 2 * (1.0 - maxf(lift, 0.0))
	var full := sin(t) * (1.0 + swell * sin(PI * fposmod(gore, 1.0)))
	var out := Vector3(cos(a) * sin(t), cos(t), sin(a) * sin(t))
	return Vector3(cos(a) * full * .945, 2.423 + cos(t) * .796 + minf(lift, 0.0), .104 + sin(a) * full * .986) + out * off


func _dome_cloth() -> Piece:
	var p := Piece.new(MADE_AWNING)
	for j in GORES:
		var tint := Color("e53078") if j % 2 else PINK
		var rows: Array[PackedVector3Array] = []
		var lining: Array[PackedVector3Array] = []
		for i in 5:
			var row := PackedVector3Array([_dome_at(j + i / 4.0, -.030)])
			for k in 10:
				row.push_back(_dome_at(j + i / 4.0, k / 9.0))
			rows.push_back(row)
			if i % 2 == 0:
				row = PackedVector3Array()
				for lift: float in [-.030, 0.0, .25, .5, .75, 1.0]:
					row.push_back(_dome_at(j + i / 4.0, lift, -.006))
				lining.push_front(row)
		p.sheet(rows, tint)
		p.sheet(lining, ROSE.darkened(.2))
	# From the last ribs the cloth runs straight back to the wall.
	for side in 2:
		var rib := PackedVector3Array()
		for lift: float in [-.030, 0.0, .1, .2, .3, .4, .5, .6, .7, .8, .9, 1.0]:
			rib.push_back(_dome_at(GORES * side, lift))
		var wall := rib.duplicate()
		for i in wall.size():
			wall[i].z = .004
		var rows: Array[PackedVector3Array] = [wall, rib]
		if side:
			rows.reverse()
		p.sheet(rows, Color("e53078") if side else PINK)
		rows.reverse()
		p.sheet(rows, ROSE.darkened(.2))
	return p


# Piping on the seams, the drop with its tongues, the ribs inside, a rail on the wall and a knob on the top.
func _dome_trim() -> Piece:
	var p := Piece.new(MADE_AWNING)
	for j in GORES + 1:
		var line := []
		for k in 10:
			line.append(_dome_at(j, k / 9.0, .001))
		_cord(p, PackedVector3Array([_dome_at(j, -.030, .001)] + line), .0085, ROSE)
	for j in GORES:
		var place := func(along: float, down: float, off: float) -> Vector3:
			return _dome_at(j + along / .25, -.030 - down, off - .003)
		p.tongue(place, .25, .070, Color("e53078") if j % 2 else PINK, ROSE)
	var rim := []
	for i in 49:
		rim.append(_dome_at(GORES * i / 48.0, 0, -.018, 0.0))
	_cord(p, PackedVector3Array(rim), .0115, GRAPE)
	for j: int in [2, 4, 6, 8, 10]:
		var rib := []
		for k in 8:
			rib.append(_dome_at(j, k / 7.0, -.018, 0.0))
		_cord(p, PackedVector3Array(rib), .0095, GRAPE)
	var rail := []
	for i in 25:
		var a := PI * (1.0 - i / 24.0)
		rail.append(Vector3(cos(a) * .955, 2.423 + sin(a) * .806, .012))
	_cord(p, PackedVector3Array([Vector3(-.955, 2.393, .012)] + rail + [Vector3(.955, 2.393, .012)]), .021, GRAPE)
	p.turn(Vector3(0, 3.208, .118), Vector3.UP, [LILAC, Vector2(.052, 0), Vector2(.050, .010), Vector2(.036, .017), Vector2(.016, .020), Vector2(.014, .026),
			Vector2(.024, .033), Vector2(.028, .045), Vector2(.024, .058), Vector2(.013, .066), Vector2(0, .068)], 18)
	return p
