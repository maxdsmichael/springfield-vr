extends "res://town/exteriors/solids.gd"
## Plain groceries for the market, the sacks and the opening. Each stands on the
## origin of the current frame, so one drawing serves a shelf, a hand and a bag.

const CRUST := Color("d18a3c")
const CRUMB := Color("f3cb85")
const CREAM := Color("fff2c4")
const LEAF := Color("5f9a35")
const STALK := Color("d5e39a")
const WOOD := Color("73403d")
const FRUIT := ["apple", "apple", "orange", "plum", "pear", "lemon"]
const RIPE := [Color("97bd43"), Color("d8382f"), Color("fc903a"), Color("85344d"), Color("a9bb48"), Color("ffc845")]


# A pressed-card box. The small bevel catches light along every edge.
func packet(size: Vector3, tint: Color, r := .006) -> void:
	var was := frame
	frame = was * Transform3D(Basis.IDENTITY, Vector3.UP * size.y * .5)
	var half := size * .5
	var run := maxf(0, half.y - half.x)
	var cut := r / half.x
	raise(plate(Vector2(size.x, size.y), r, 1), Vector2(-run, run), [tint,
			Vector2(1, -half.z), Vector2(cut, -half.z), Vector2(0, r - half.z),
			Vector2(0, half.z - r), Vector2(cut, half.z), Vector2(1, half.z)])
	frame = was


# Folded gable, crimped along the top.
func carton(size: Vector3, tint: Color, top := CREAM) -> void:
	var shoulder := size.y * .73
	packet(Vector3(size.x, shoulder, size.z), tint, .004)
	var x := size.x * .485
	var z := size.z * .485
	var a := Vector3(0, shoulder - .002, 0)
	var b := Vector3(0, size.y * .93, 0)
	var ridge := Vector3(x, 0, .003)
	for s: int in [-1, 1]:
		var right := Vector3(s, 1, s)
		face(a + Vector3(-x, 0, z) * right, a + Vector3(x, 0, z) * right,
				b + ridge * right, top, b + Vector3(-ridge.x, 0, ridge.z) * right)
		# The ends tuck in under the roof.
		var tuck := b + Vector3(s * x * .55, -.012, 0)
		face(a + Vector3(s * x, 0, s * z), a + Vector3(s * x, 0, -s * z), tuck, tint.darkened(.25))
	box(Vector3(0, size.y * .955, 0), Vector3(size.x * .97, size.y * .09, .007), top)
	panel(0, shoulder * .5, size.z * .5 + .001, size.x * .72, shoulder * .46, top)
	panel(0, shoulder * .5, size.z * .5 + .002, size.x * .46, shoulder * .1, tint)


# Lies along +Y, baked a little crooked, with the slashes opened by the oven.
func loaf(length_: float, r: float) -> void:
	var path := flow([Vector3.ZERO, Vector3(r * .22, length_ * .5, 0), Vector3(0, length_, 0)], 4)
	var run := length(path)
	sweep(path, [CRUST, Vector2(0, 0), Vector2(r * .52, r * .12), Vector2(r * .86, r * .6), Vector2(r, r * 1.7),
			Vector2(r, run - r * 1.7), Vector2(r * .86, run - r * .6), Vector2(r * .52, run - r * .12), Vector2(0, run)],
			12, Vector2(1, .86))
	var was := frame
	var slashes := maxi(3, roundi(length_ / (r * 1.7)))
	for i in slashes:
		var y := lerpf(r * 1.3, run - r * 1.3, float(i) / (slashes - 1))
		frame = was * Transform3D(Basis(Vector3.BACK, .85), Vector3(r * .2 * sin(PI * y / run), y, r * .74))
		ball(Vector3.ZERO, Vector3(r * .82, r * .19, r * .2), CRUMB, 8, 4)
	frame = was


# Loose leaves about a pale heart. The edge ruffles between the ribs.
func greens(height: float, spread: float, leaves := 9, tint := LEAF) -> void:
	for i in leaves:
		var inner := i % 3 == 0
		var turned := TAU * i / leaves + .35 * sin(i * 2.7)
		var out := Vector3.BACK.rotated(Vector3.UP, turned)
		var side := Vector3.UP.cross(out)
		var tall := height * (1.0 if inner else .82 + .13 * sin(i * 1.9))
		var fall := spread * (.3 if inner else 1.0)
		var paint := tint.lightened(.18) if inner else tint.darkened(.1 * (i % 2))
		var left := []
		var mid := []
		var right := []
		for j in 7:
			var s := j / 6.0
			var at := out * (.012 + fall * s * s) + Vector3.UP * tall * (s - .2 * s * s * s)
			var wide := spread * (.13 + .62 * sin(PI * minf(s * .84 + .02, 1)))
			var ruffle := out * spread * .17 * (1 if j % 2 else -1) * s
			mid.append(at)
			left.append(at - side * wide + out * wide * .34 + ruffle)
			right.append(at + side * wide + out * wide * .34 - ruffle)
		for j in 6:
			var shade_ := STALK.lerp(paint, minf(j * .42, 1)).lightened(.035 * (j % 2))
			for half: Array in [[left, mid], [mid, right]]:
				face(half[0][j], half[1][j], half[1][j + 1], shade_, half[0][j + 1])
				face(half[1][j], half[0][j], half[0][j + 1], shade_.darkened(.16), half[1][j + 1])


func jar(r: float, h: float, tint: Color, lid: Color, sides := 18) -> void:
	turn(Vector3.ZERO, Vector3.UP, [tint, Vector2(0, 0), Vector2(r * .86, 0), Vector2(r, r * .14),
			Vector2(r, h * .7), Vector2(r * .8, h * .82), Vector2(r * .8, h * .84), lid,
			Vector2(r * .9, h * .84), Vector2(r * .9, h * .98), Vector2(r * .82, h), Vector2(0, h)], sides)


# A tub with a rolled rim, narrower at its foot. The lid is foil or card.
func tub(r: float, h: float, tint: Color, lid: Color, sides := 12) -> void:
	turn(Vector3.ZERO, Vector3.UP, [tint, Vector2(0, 0), Vector2(r * .8, 0), Vector2(r * .96, h * .9), lid,
			Vector2(r, h * .9), Vector2(r, h * .98), Vector2(r * .9, h), Vector2(0, h)], sides)


func tin(r: float, h: float, tint: Color, sides := 10) -> void:
	var steel := Color("b8c6d8")
	turn(Vector3.ZERO, Vector3.UP, [steel, Vector2(0, 0), Vector2(r, 0), Vector2(r, h * .07), tint,
			Vector2(r * .97, h * .07), Vector2(r * .97, h * .93), steel, Vector2(r, h * .93),
			Vector2(r, h), Vector2(r * .9, h), Vector2(r * .9, h * .96), Vector2(0, h * .96)], sides)


func bottle(r: float, h: float, tint: Color, cap: Color, sides := 18) -> void:
	turn(Vector3.ZERO, Vector3.UP, [tint, Vector2(0, 0), Vector2(r * .84, 0), Vector2(r, r * .16),
			Vector2(r, h * .54), Vector2(r * .93, h * .61), Vector2(r * .7, h * .69), Vector2(r * .45, h * .76),
			Vector2(r * .37, h * .83), Vector2(r * .37, h * .92), cap, Vector2(r * .46, h * .92),
			Vector2(r * .46, h * .99), Vector2(r * .4, h), Vector2(0, h)], sides)


# Printing goes round a bottle with its glass, not across it like a card.
func wrapped(words: String, y: float, r: float, width: float, height: float, tint: Color) -> void:
	var was := frame
	var first := _points.size()
	frame = Transform3D.IDENTITY
	lettering(words, Vector3(0, y, 0), width, height, tint)
	frame = was
	for i in range(first, _points.size()):
		var p := _points[i]
		var out := Vector3.BACK.rotated(Vector3.UP, p.x / r)
		_points[i] = was * (out * r + Vector3.UP * p.y)
		_normals[i] = was.basis * out


func band(y: float, h: float, r: float, tint: Color, sides := 18) -> void:
	turn(Vector3.UP * y, Vector3.UP, [tint, Vector2(r, 0), Vector2(r, h)], sides)


# r is half the width. A piece of fruit rests on the origin.
func fruit(kind: int, r := .041, sides := 10) -> void:
	var tint: Color = RIPE[kind]
	var tip := r * 1.55
	match FRUIT[kind]:
		"apple":
			turn(Vector3.ZERO, Vector3.UP, [tint.lightened(.12), Vector2(0, r * .1), Vector2(r * .42, 0), tint,
					Vector2(r * .82, r * .34), Vector2(r, r * .95), Vector2(r * .9, r * 1.42), Vector2(r * .56, r * 1.72),
					tint.darkened(.2), Vector2(r * .22, r * 1.66), Vector2(0, r * 1.46)], sides)
		"pear":
			tip = r * 2.35
			turn(Vector3.ZERO, Vector3.UP, [tint, Vector2(0, 0), Vector2(r * .5, r * .04), Vector2(r * .95, r * .5),
					Vector2(r * .97, r * .95), Vector2(r * .7, r * 1.5), Vector2(r * .48, r * 1.95),
					Vector2(r * .3, r * 2.25), Vector2(0, r * 2.35)], sides)
		"lemon":
			turn(Vector3(-r * 1.3, r * .9, 0), Vector3.RIGHT, [tint, Vector2(0, 0), Vector2(r * .2, r * .06),
					Vector2(r * .3, r * .25), Vector2(r * .75, r * .62), Vector2(r * .9, r * 1.3), Vector2(r * .75, r * 1.98),
					Vector2(r * .3, r * 2.35), Vector2(r * .17, r * 2.55), Vector2(0, r * 2.6)], sides)
			return
		_:
			ball(Vector3.UP * r, Vector3.ONE * r, tint, sides, 7)
			tip = r * 1.98
			if FRUIT[kind] == "orange":
				turn(Vector3.UP * r * 1.94, Vector3.UP, [LEAF, Vector2(r * .2, 0), Vector2(0, r * .1)], 5)
				return
	rod(Vector3.UP * (tip - r * .12), Vector3(r * .12, tip + r * .42, 0), r * .07, WOOD, 4)
