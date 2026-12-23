extends RefCounted
## The founder in bronze, one boot on the bear. The origin is the middle of the plinth's top, +z is the front.
##
## Every part is a stack of rings under one smooth skin. Before the skin goes on, a few strokes press the rings in or
## pull them out, like a thumb in wax, and cloth is laid over the limbs beneath it.

const Batch = preload("res://town/exteriors/batch.gd")
const Solids := preload("res://town/exteriors/solids.gd")

const INK := Color("392d2b")
const DARK := Color("564032")
const BRONZE := Color("996839")
const LIGHT := Color("bf9054")
const COAT := Color("88603a")
const PATINA := Color("5d7459")
const FUR := Color("6c5138")
# All of it is one bronze casting. Weathered bronze is dull and rough like cast iron. Brass and copper shine
# like new.
const MADE := {
	INK: "iron", DARK: "iron", BRONZE: "iron", LIGHT: "iron", COAT: "iron", PATINA: "iron", FUR: "iron"
}
# The shirt from the belt to the neck, and the cape on it: [height, half width, middle, reach to the front, to the back].
const CHEST := [[2.05, .565, -.095, .565, .565], [2.20, .575, -.095, .585, .575], [2.45, .61, -.085, .625, .60], [2.72, .665, -.07, .665, .62],
		[2.93, .71, -.06, .665, .63], [3.10, .70, -.06, .60, .60], [3.25, .56, -.055, .47, .50]]
const CAPE := [[2.80, .765, -.05, .725, .71], [2.90, .77, -.05, .72, .705], [3.02, .745, -.05, .69, .68], [3.15, .68, -.05, .62, .625],
		[3.27, .585, -.05, .53, .54], [3.37, .46, -.045, .425, .435], [3.46, .35, -.04, .335, .34]]

# Shoulder, elbow and wrist of both arms.
const ARMS := [[Vector3(-.48, 3.08, -.055), Vector3(-1.044, 3.30, -.025), Vector3(-1.247, 4.021, .108)],
		[Vector3(.48, 3.03, -.07), Vector3(1.09, 2.66, -.18), Vector3(.86, 2.23, -.33)]]

var _s: Solids
var _under := []      # the limbs that cloth lies on: [from, to, thickness]


func cast(batch: Batch, height: float) -> void:
	_s = Solids.new()
	_s.made = MADE
	_bear()
	_legs()
	_coat()
	_arms()
	_head()
	_cap()
	_rifle()
	_horn()
	_s.stamp(batch, Transform3D(Basis.IDENTITY, Vector3.UP * height))
	_s = null


# --- tools ------------------------------------------------------------------------------------------

# A body along a smooth line. A stop is [middle, half width, half height]; the width lies along `across`. An end
# without a width is a dome.
func _limb(stops: Array, across: Vector3, sides := 14, steps := 3) -> Array[PackedVector3Array]:
	var line := []
	for stop: Array in stops:
		line.append(stop[0])
	var path := Solids.flow(line, steps)
	var poses := Solids._frames(path, across)
	var rings: Array[PackedVector3Array] = []
	for j in path.size():
		var k := mini(j / steps, stops.size() - 2)
		var t := float(j) / steps - k
		var ring := Solids._ring(path[j], poses[j], Vector2(_between(stops, k, t, 1), _between(stops, k, t, 2)), sides)
		if j:
			# On the inside of a bend the rings would cross. There they meet in a crease.
			for i in sides:
				if (ring[i] - rings[-1][i]).dot(poses[j].z) < 0.0:
					ring[i] = rings[-1][i]
		rings.append(ring)
	return rings


# Level rings from the bottom to the top. A stop is [height, half width, middle, reach to the front, reach to the back].
# `front`: how much closer the points stand in front, where the face is.
func _stack(stops: Array, sides := 24, steps := 3, front := 0.0) -> Array[PackedVector3Array]:
	var rings: Array[PackedVector3Array] = []
	for j in (stops.size() - 1) * steps + 1:
		var k := mini(j / steps, stops.size() - 2)
		var t := float(j) / steps - k
		var ring := PackedVector3Array()
		for i in sides:
			var a := TAU * i / sides
			ring.append(_spot(stops, k, t, a - front * cos(a)))
		rings.append(ring)
	return rings


# A point of such a stack. The angle runs from the left hand over the back to the right.
static func _spot(stops: Array, k: int, t: float, a: float) -> Vector3:
	return Vector3(cos(a) * _between(stops, k, t, 1), lerpf(stops[k][0], stops[k + 1][0], t),
			lerpf(stops[k][2], stops[k + 1][2], t) - sin(a) * _between(stops, k, t, 4 if sin(a) > 0.0 else 3))


# One number of the stops, smooth from stop to stop.
static func _between(stops: Array, k: int, t: float, of: int) -> float:
	var a: float = stops[k][of]
	var b: float = stops[k + 1][of]
	if a == 0.0 and k == 0:
		return b * sqrt(t * (2.0 - t))
	if b == 0.0 and k == stops.size() - 2:
		return a * sqrt(1.0 - t * t)
	var before: float = stops[k - 1][of] if k > 0 else a
	var after: float = stops[k + 2][of] if k + 2 < stops.size() else b
	return maxf(cubic_interpolate(a, b, before, after, t), 0.0)


# A stroke: whatever is within reach of a point moves with it.
static func _press(rings: Array[PackedVector3Array], at: Vector3, reach: Vector3, by: Vector3) -> void:
	for ring in rings:
		for i in ring.size():
			var near := 1.0 - ((ring[i] - at) / reach).length_squared()
			if near > 0.0:
				ring[i] += by * near * near


func _skin(rings: Array[PackedVector3Array], tint: Color, grain := Vector3.UP) -> void:
	var tints := PackedColorArray()
	tints.resize(rings.size())
	tints.fill(tint)
	_s.skin(rings, tints, grain)


# A lock of fur that grows out of a body and lifts its point.
func _tuft(root: Vector3, way: Vector3, off: Vector3, wide: float, tint: Color) -> void:
	_skin(_limb([[root - off * wide * .55, wide * .5, wide * .3], [root + way * .45 - off * wide * .06, wide * .6, wide * .34],
			[root + way * .78 + off * wide * .10, wide * .36, wide * .2], [root + way + off * wide * .26, 0.0, 0.0]], way.cross(off).normalized(), 6, 1), tint)


# Cloth falls over an arm or a thigh like a tent. `far`: how much of its length slides on along the limb.
func _hang(p: Vector3, gap: float, far: float) -> Vector3:
	for limb: Array in _under:
		var from: Vector3 = limb[0]
		var along: Vector3 = limb[1] - from
		var flat := along * Vector3(1, 0, 1)
		for lift: bool in [false, true]:
			var on := from + along * clampf((p - from).dot(flat) / flat.length_squared(), 0.0, 1.0)
			var r: float = limb[2]
			var aside := Vector2(p.x - on.x, p.z - on.z).length() / r
			var top := on.y + gap + r * (1.0 - .62 * aside * aside)
			if top > p.y and lift:
				p.y = top
			elif top > p.y:
				p += flat.normalized() * (top - p.y) * far
	return p


# A row of cut strips along a hem. They hang, or lie on what is under them.
func _fringe(hem: PackedVector3Array, middle: Vector3, count: int, long: float) -> void:
	for n in count:
		var at := float(n) / count * hem.size()
		var i := int(at)
		var side := hem[(i + 1) % hem.size()] - hem[i]
		var p := hem[i] + side * (at - i)
		var out := ((p - middle) * Vector3(1, 0, 1)).normalized()
		var fall := Vector3.DOWN + out * .15
		for limb: Array in _under:
			var on := Geometry3D.get_closest_point_to_segment(p, limb[0], limb[1])
			if on.distance_to(p) < limb[2] + .10:
				fall = (fall + (limb[0] as Vector3).direction_to(limb[1]) * .6).slide(on.direction_to(p))
		_strip(p, fall.normalized() * long * (1.0 + .16 * sin(n * 2.4)), side.normalized() * .046)


# A strip of buckskin, cut to a point.
func _strip(root: Vector3, fall: Vector3, half: Vector3) -> void:
	var off := half.cross(fall).normalized() * .016
	var rings: Array[PackedVector3Array] = []
	for stop: Vector2 in [Vector2(-.12, .9), Vector2(.72, 1.0), Vector2(1.0, 0.0)]:
		var at := root + fall * stop.x
		rings.append(PackedVector3Array([at + half * stop.y, at - off * stop.y, at - half * stop.y, at + off * stop.y]))
	_skin(rings, LIGHT)


# --- the bear ---------------------------------------------------------------------------------------

func _bear() -> void:
	# It sleeps flat on its belly, with its chin and one paw over the corner of the plinth.
	var body := _limb([[Vector3(1.29, .42, .2), 0.0, 0.0], [Vector3(1.02, .47, .24), .56, .50], [Vector3(.76, .495, .28), .65, .585],
			[Vector3(.44, .475, .33), .645, .575], [Vector3(.12, .42, .39), .56, .49], [Vector3(-.16, .38, .46), .52, .46],
			[Vector3(-.42, .31, .55), .48, .32], [Vector3(-.66, .28, .68), .36, .24]], Vector3.BACK, 24, 2)
	_press(body, Vector3(.80, .34, .85), Vector3(.52, .46, .42), Vector3(0, 0, .16))     # the thigh of the folded leg
	_press(body, Vector3(.28, .30, .98), Vector3(.24, .40, .36), Vector3(0, 0, -.10))
	_press(body, Vector3(-.16, .30, .95), Vector3(.30, .42, .36), Vector3(0, 0, .10))    # the shoulder
	_skin(body, FUR, Vector3.RIGHT)
	var skull := _limb([[Vector3(-.42, .34, .63), .34, .28], [Vector3(-.54, .35, .70), .42, .335], [Vector3(-.70, .33, .77), .42, .33],
			[Vector3(-.85, .26, .825), .32, .27], [Vector3(-.98, .185, .865), .23, .185], [Vector3(-1.10, .15, .89), .19, .14],
			[Vector3(-1.20, .14, .91), .155, .11], [Vector3(-1.27, .13, .925), 0.0, 0.0]], Vector3.BACK, 24, 2)
	_press(skull, Vector3(-.70, .16, 1.16), Vector3(.30, .30, .30), Vector3(.03, -.05, .10))    # cheeks
	_press(skull, Vector3(-.92, .02, .55), Vector3(.30, .30, .30), Vector3(.03, -.05, -.10))
	_press(skull, Vector3(-.88, .42, 1.02), Vector3(.17, .14, .15), Vector3(-.03, .05, .04))    # brows
	_press(skull, Vector3(-.98, .42, .74), Vector3(.17, .14, .15), Vector3(-.03, .05, -.02))
	_press(skull, Vector3(-.97, .40, .87), Vector3(.10, .16, .10), Vector3(.03, -.05, 0))
	_skin(skull, COAT, Vector3.RIGHT)
	# The jaw rests on the cornice. The mouth is where the muzzle lies on it.
	var jaw := _limb([[Vector3(-.72, .06, .78), .33, .16], [Vector3(-.92, .02, .84), .225, .12], [Vector3(-1.10, .0, .885), .145, .10],
			[Vector3(-1.21, -.01, .905), 0.0, 0.0]], Vector3.BACK, 14, 2)
	_skin(jaw, COAT.darkened(.12), Vector3.RIGHT)
	_skin(_limb([[Vector3(-1.18, .20, .905), 0.0, 0.0], [Vector3(-1.225, .195, .914), .085, .062], [Vector3(-1.275, .18, .925), .088, .066],
			[Vector3(-1.315, .165, .932), 0.0, 0.0]], Vector3.BACK, 14, 2), INK)
	for side: float in [-1.0, 1.0]:
		# A shut eye, and a round ear with a hollow.
		var eye := Vector3(-.865, .30, .83) + Vector3(.035, 0, .30) * side
		_skin(_limb([[eye + Vector3(-.10, .055, -.035 * side), 0.0, 0.0], [eye + Vector3(-.055, .005, .0), .014, .016], [eye, .016, .018],
				[eye + Vector3(.06, .02, .02 * side), .014, .016], [eye + Vector3(.10, .065, .02 * side), 0.0, 0.0]], Vector3.UP, 6, 2), INK)
	_round_ear(Vector3(-.44, .56, 1.0), Vector3(-.75, .25, .62))
	_round_ear(Vector3(-.62, .62, .52), Vector3(-.85, .35, -.12))
	# The forepaw hangs over the edge.
	_paw(Vector3(-.12, .24, .82), Vector3(-.28, .13, 1.02), Vector3(-.36, -.02, 1.16), .17)
	_paw(Vector3(.88, .20, .78), Vector3(.58, .11, .97), Vector3(.42, .07, 1.05), .16)
	_paw(Vector3(.70, .16, -.18), Vector3(.98, .13, -.38), Vector3(1.12, .10, -.44), .16)
	_s.ball(Vector3(1.27, .52, .20), Vector3(.10, .11, .11), FUR, 12, 6)
	for lock: Array in [[Vector3(-.60, .33, 1.12), Vector3(.38, -.10, .02)], [Vector3(-.58, .46, 1.02), Vector3(.36, .03, .03)], [Vector3(-.66, .20, 1.12), Vector3(.33, -.20, .02)],
			[Vector3(.0, .32, .99), Vector3(.32, -.16, .02)], [Vector3(-.04, .21, 1.02), Vector3(.28, -.17, .02)]]:
		_tuft(lock[0], lock[1], (lock[0] - Vector3(lock[0].x, .3, .4)).normalized(), .17, FUR)


func _round_ear(at: Vector3, face: Vector3) -> void:
	var saved := _s.frame
	_s.frame = saved * Transform3D(Basis.looking_at(-face, Vector3.UP), at)
	var outline := PackedVector2Array()
	for i in 12:
		outline.append(Vector2.from_angle(TAU * i / 12 - PI * .5) * Vector2(.13, .125))
	_s.raise(outline, Vector2(0, 0), [FUR, Vector2(.5, -.07), Vector2(.06, -.03), Vector2(0, .005), Vector2(.10, .032), Vector2(.28, .03), DARK, Vector2(.45, .002), Vector2(1, -.008)])
	_s.frame = saved


# From the elbow over the wrist to the toes, with four claws.
func _paw(elbow: Vector3, wrist: Vector3, toes: Vector3, thick: float) -> void:
	var way := wrist.direction_to(toes)
	var across := way.cross(Vector3.UP).normalized()
	_skin(_limb([[elbow + wrist.direction_to(elbow) * thick, 0.0, 0.0], [elbow, thick * 1.12, thick], [wrist, thick, thick * .78], [toes, thick * 1.05, thick * .62],
			[toes + way * thick * .5, 0.0, 0.0]], across, 12, 2), FUR)
	for i in 4:
		var toe := toes + across * (i - 1.5) * thick * .55 + way * thick * (.28 - .10 * absf(i - 1.5)) + Vector3.UP * .005
		_skin(_limb([[toe - way * .07, 0.0, 0.0], [toe - way * .01, .052, .05], [toe + way * .035, .040, .038], [toe + way * .062, 0.0, 0.0]], across, 7, 1), COAT)
		var claw := (way + Vector3.DOWN * .9).normalized()
		_skin(_limb([[toe + way * .03 + Vector3.UP * .014, .02, .022], [toe + way * .075 + claw * .01, .018, .018],
				[toe + way * .085 + claw * .07, 0.0, 0.0]], across, 5, 1), LIGHT)


# --- the man ----------------------------------------------------------------------------------------

func _legs() -> void:
	_boot(Vector3(.349, 0, -.492), .22)
	_boot(Vector3(-.532, .585, .582), -.35)
	# Trousers: full over the boot, tight under the knee.
	_skin(_limb([[Vector3(.345, .46, -.475), .20, .20], [Vector3(.353, .62, -.445), .245, .245], [Vector3(.378, .92, -.35), .235, .24],
			[Vector3(.424, 1.30, -.233), .262, .27], [Vector3(.36, 1.60, -.18), .30, .31], [Vector3(.28, 1.86, -.13), .33, .34]], Vector3.RIGHT, 18, 2), COAT)
	_skin(_limb([[Vector3(-.527, 1.04, .57), .20, .20], [Vector3(-.535, 1.19, .56), .245, .245], [Vector3(-.553, 1.44, .565), .24, .245],
			[Vector3(-.572, 1.69, .53), .27, .27], [Vector3(-.50, 1.83, .32), .295, .285], [Vector3(-.36, 1.85, .10), .31, .31],
			[Vector3(-.20, 1.873, -.08), .33, .33], [Vector3(-.06, 1.88, -.36), 0.0, 0.0]], Vector3.RIGHT, 18, 2), COAT)
	_under = [[Vector3(-.177, 1.80, -.105), Vector3(-.572, 1.72, .50), .30]]


# Welted sole, a round toe cap, and a cuff turned down over the laces.
func _boot(foot: Vector3, yaw: float) -> void:
	var saved := _s.frame
	_s.frame = saved * Transform3D(Basis(Vector3.UP, yaw), foot)
	var tread := _stack([[0.0, 0.0, .16, 0.0, 0.0], [0.0, .20, .16, .38, .375], [.012, .215, .16, .395, .39], [.05, .222, .16, .405, .395], [.063, .20, .16, .385, .375]], 22, 1)
	for ring in tread:
		for i in ring.size():
			# Narrow at the instep.
			ring[i].x *= 1.0 - .16 * exp(-pow((ring[i].z - .06) / .13, 2.0))
	_skin(tread, DARK, Vector3.BACK)
	var heel := _stack([[-.034, .15, -.13, .11, .11], [-.028, .162, -.13, .12, .12], [.02, .17, -.13, .125, .125]], 18, 1)
	_skin(heel, DARK, Vector3.BACK)
	_skin(_stack([[.055, .195, .16, .37, .365], [.10, .212, .16, .385, .37], [.16, .212, .15, .36, .36], [.215, .200, .10, .295, .31],
			[.265, .19, .04, .25, .26], [.33, .19, 0.0, .205, .22], [.45, .20, 0.0, .20, .205]], 20, 1), COAT)
	for y: float in [.255, .315]:
		_skin(_limb([[Vector3(-.17, y - .01, .09), .02, .014], [Vector3(-.09, y + .015, .24 - y * .1), .02, .014], [Vector3(.09, y + .015, .24 - y * .1), .02, .014], [Vector3(.17, y - .01, .09), .02, .014]],
				Vector3.UP, 5, 1), LIGHT)
	_s.turn(Vector3.UP * .385, Vector3.UP, [BRONZE, Vector2(.19, .02), Vector2(.265, 0), Vector2(.276, .018), Vector2(.266, .125), Vector2(.243, .157), Vector2(.18, .13)], 18)
	_s.frame = saved


# A hunting shirt: a skirt that lies over the raised thigh, a belt, a broad chest and a cape on the shoulders.
func _coat() -> void:
	var skirt := _stack([[1.62, .69, -.10, .70, .70], [1.74, .66, -.10, .68, .68], [1.90, .615, -.10, .63, .63], [2.03, .575, -.10, .58, .58]], 34, 2)
	for ring in skirt:
		for i in ring.size():
			# Soft folds that open towards the hem.
			var a := TAU * i / ring.size()
			ring[i] += Vector3(cos(a), 0, -sin(a)) * .022 * sin(a * 6.0) * clampf((2.05 - ring[i].y) / .4, 0.0, 1.0)
			ring[i] = _hang(ring[i], .03, .55)
	_fringe(skirt[0], Vector3(0, 0, -.1), 26, .19)
	_line(skirt, .05, Vector3(0, 1.95, -.1))
	_skin(skirt, COAT)
	_skin(_stack(CHEST, 30, 1), BRONZE)
	_s.turn(Vector3(0, 2.02, -.095), Vector3.UP, [PATINA, Vector2(.55, .01), Vector2(.605, .0), Vector2(.618, .014), Vector2(.610, .112), Vector2(.55, .118)], 32)
	# Buckle, and the laces at the throat.
	var saved := _s.frame
	_s.frame = saved * Transform3D(Basis(Vector3.RIGHT, .05), Vector3(0, 2.078, .505))
	var rings: Array[PackedVector3Array] = []
	for stop: Vector2 in [Vector2(0, -.04), Vector2(0, .036), Vector2(-.010, .046), Vector2(-.030, .046), Vector2(-.040, .036), Vector2(-.040, -.04)]:
		var ring := PackedVector3Array()
		for p in Solids.plate(Vector2(.27, .19) + Vector2.ONE * 2.0 * stop.x, .05 + stop.x, 2):
			ring.append(Vector3(p.x, p.y, stop.y))
		rings.append(ring)
	_skin(rings, LIGHT)
	_s.rod(Vector3(-.11, 0, .036), Vector3(.03, 0, .040), .013, LIGHT, 8)
	_s.frame = saved
	var slit := []
	for i in 5:
		var y := 2.62 + .15 * i
		slit.append(_shirt(0.0, y, .0))
		if i in [1, 2, 3]:
			for s: float in [-1.0, 1.0]:
				_s.rod(_shirt(-.075, y - .04 * s, .012), _shirt(.075, y + .04 * s, .012), .013, INK, 6)
	_skin(_limb([[slit[0] + Vector3.DOWN * .02, 0.0, 0.0], [slit[0], .012, .012], [slit[1], .014, .012], [slit[2], .014, .012], [slit[3], .014, .012], [slit[4], .012, .012]], Vector3.RIGHT, 6, 1), INK)
	_under = [[ARMS[0][0], ARMS[0][1], .31], [ARMS[1][0], ARMS[1][1], .31]]
	var cape := _stack(CAPE, 38, 1)
	# It is open in front, from the throat down.
	for i in 38:
		var top := cape.size() - 1
		var shut := clampf(.32 + absf(wrapf(TAU * i / 38 + PI * .5, -PI, PI)) * 1.25, 0.0, 1.0)
		var line := []
		for ring in cape:
			line.append(ring[i])
		for j in cape.size():
			var at := top - (top - j) * shut
			cape[j][i] = _hang(line[floori(at)].lerp(line[ceili(at)], at - floorf(at)), .03, .22)
	_fringe(cape[0], Vector3(0, 0, -.05), 30, .20)
	_line(cape, .035, Vector3(0, 3.0, -.05))
	_skin(cape, COAT)


# A point on the front of the shirt.
func _shirt(x: float, y: float, off: float) -> Vector3:
	var k := 0
	while k < CHEST.size() - 2 and CHEST[k + 1][0] < y:
		k += 1
	var t := inverse_lerp(CHEST[k][0], CHEST[k + 1][0], y)
	return _spot(CHEST, k, t, -acos(x / _between(CHEST, k, t, 1))) + Vector3.BACK * off


# Turn a hem in: the cloth is `thick`, and its lining runs up to `hub`.
func _line(rings: Array[PackedVector3Array], thick: float, hub: Vector3) -> void:
	var edge := PackedVector3Array()
	var lining := PackedVector3Array()
	for p in rings[0]:
		edge.append(p + p.direction_to(hub) * thick)
		lining.append(hub)
	rings.push_front(edge)
	rings.push_front(lining)


func _arms() -> void:
	for arm: Array in ARMS:
		var elbow: Vector3 = arm[1]
		var wrist: Vector3 = arm[2]
		var on: Vector3 = elbow.direction_to(wrist)
		_skin(_limb([[arm[0], .29, .30], [elbow.lerp(arm[0], .45), .265, .27], [elbow, .245, .25], [elbow.lerp(wrist, .45), .205, .205],
				[wrist - on * .06, .15, .15]], Vector3.BACK, 16, 3), BRONZE)
		_s.turn(wrist - on * .165, on, [LIGHT, Vector2(.14, .012), Vector2(.186, 0), Vector2(.197, .016), Vector2(.183, .148), Vector2(.165, .16), Vector2(0, .13)], 16)
		# Buckskin along the seam at the back of the sleeve.
		for i in 9:
			var t := i / 4.0
			var p: Vector3 = arm[0].lerp(elbow, .30 + t * .6) if i < 5 else elbow.lerp(wrist, (i - 4) * .17)
			var r := .275 - .015 * i if i < 5 else .23 - .014 * (i - 4)
			var out := (Vector3.DOWN + Vector3(signf(elbow.x) * (0.0 if i < 5 else 1.2), 0, -.35)).slide((arm[0] as Vector3).direction_to(elbow) if i < 5 else on).normalized()
			_strip(p + out * (r - .02), Vector3(signf(elbow.x) * .02, -.19 - .02 * sin(i * 2.4), 0), ((arm[0] as Vector3).direction_to(elbow) if i < 5 else on) * .034)
	_hand(Transform3D(_aim(Vector3(-.50, .84, .10), Vector3(.10, .0, 1)), ARMS[0][2]), 1.0, .22)
	_hand(Transform3D(_aim(Vector3(-.95, -.35, .15), Vector3(.35, -.95, 0)), ARMS[1][2]), -1.0, .62)


# A pose whose y points along `way` and whose z looks towards `face`.
static func _aim(way: Vector3, face: Vector3) -> Basis:
	var y := way.normalized()
	var x := y.cross(face).normalized()
	return Basis(x, y, x.cross(y))


# Three fingers and a thumb, as everywhere in town. The palm looks along z, the thumb is on the side `thumb`.
func _hand(pose: Transform3D, thumb: float, curl: float) -> void:
	var saved := _s.frame
	_s.frame = saved * pose
	_skin(_limb([[Vector3(0, -.09, 0), 0.0, 0.0], [Vector3(0, .02, 0), .13, .10], [Vector3(0, .14, 0), .168, .095], [Vector3(0, .24, .005), .16, .08],
			[Vector3(0, .29, .01), 0.0, 0.0]], Vector3.RIGHT, 14, 2), BRONZE)
	for i in 3:
		var x := (i - 1) * .108
		var long: float = [.125, .145, .125][i]
		var p := Vector3(x, .20, 0)
		var lean := 0.0
		var stops := [[p, .056, .058]]
		for j in 3:
			lean += curl
			p += Vector3(x * .9 * (.75 - curl), cos(lean), sin(lean)) * long * [.8, .8, .55][j]
			stops.append([p, .054 - .004 * j, .056 - .005 * j])
		p += Vector3(0, cos(lean), sin(lean)) * .048
		stops.append([p, 0.0, 0.0])
		_skin(_limb(stops, Vector3.RIGHT, 8, 2), BRONZE)
	_skin(_limb([[Vector3(thumb * .07, .03, .01), .07, .065], [Vector3(thumb * .165, .08, .045), .062, .062], [Vector3(thumb * .225, .165, .07), .056, .058],
			[Vector3(thumb * .25, .24, .075), .05, .052], [Vector3(thumb * .255, .285, .07), 0.0, 0.0]], Vector3.BACK, 8, 2), BRONZE)
	_s.frame = saved


func _head() -> void:
	var face := _stack([[3.385, .15, .15, .19, .18], [3.44, .25, .12, .30, .28], [3.54, .325, .08, .37, .35], [3.66, .365, .05, .385, .37],
			[3.80, .39, .03, .37, .375], [3.92, .40, .02, .355, .38], [4.03, .39, .01, .35, .37]], 28, 2, .45)
	_press(face, Vector3(0, 3.45, .47), Vector3(.17, .13, .20), Vector3(0, -.015, .085))      # chin
	for s: float in [-1.0, 1.0]:
		_press(face, Vector3(s * .25, 3.70, .30), Vector3(.17, .15, .20), Vector3(s * .035, 0, .06))      # cheek
		_press(face, Vector3(s * .15, 3.86, .38), Vector3(.13, .10, .14), Vector3(0, 0, -.09))            # socket
		_press(face, Vector3(s * .16, 3.985, .36), Vector3(.2, .07, .16), Vector3(0, .01, .05))           # brow
	_press(face, Vector3(0, 3.83, .40), Vector3(.08, .16, .16), Vector3(0, 0, .07))           # bridge of the nose
	_skin(face, BRONZE)
	_skin(_stack([[3.37, .345, -.035, .32, .335], [3.47, .385, -.02, .37, .375], [3.485, .375, -.02, .36, .365], [3.47, .34, -.02, .325, .33], [3.36, .28, -.03, .28, .28]], 26, 1), COAT)
	_s.ball(Vector3(0, 3.725, .50), Vector3(.125, .112, .135), LIGHT, 16, 7)
	for s: float in [-1.0, 1.0]:
		_s.ball(Vector3(s * .10, 3.70, .455), Vector3(.062, .056, .07), LIGHT, 10, 5)
		_s.ball(Vector3(s * .148, 3.865, .325), Vector3(.095, .095, .085), LIGHT, 14, 6)
		_s.ball(Vector3(s * .137, 3.868, .397), Vector3(.034, .040, .020), INK, 10, 4)
		# Eyelid, brow, moustache and ear.
		_skin(_limb([[Vector3(s * .045, 3.885, .385), 0.0, 0.0], [Vector3(s * .09, 3.915, .405), .03, .03], [Vector3(s * .15, 3.93, .402), .034, .034],
				[Vector3(s * .21, 3.91, .375), .03, .03], [Vector3(s * .25, 3.87, .33), 0.0, 0.0]], Vector3.UP, 7, 2), BRONZE)
		_skin(_limb([[Vector3(s * .035, 3.945, .42), 0.0, 0.0], [Vector3(s * .075, 3.965, .43), .042, .04], [Vector3(s * .17, 3.995, .41), .05, .05],
				[Vector3(s * .27, 3.975, .345), .04, .04], [Vector3(s * .345, 3.92, .25), 0.0, 0.0]], Vector3.UP, 10, 2), FUR)
		_skin(_limb([[Vector3(s * -.01, 3.66, .52), .055, .06], [Vector3(s * .09, 3.635, .535), .082, .08], [Vector3(s * .20, 3.565, .49), .085, .078],
				[Vector3(s * .295, 3.46, .41), .062, .056], [Vector3(s * .35, 3.40, .345), .035, .032], [Vector3(s * .41, 3.415, .30), 0.0, 0.0]], Vector3.UP, 12, 2), FUR)
		_ear(s)
	_s.ball(Vector3(0, 3.525, .47), Vector3(.10, .04, .05), LIGHT, 12, 6)       # lower lip
	# Hair down to the collar.
	for i in 6:
		var a := (i - 2.5) * .52
		var out := Vector3(sin(a), 0, -cos(a))
		var root := Vector3(0, 4.0, 0) + out * .37
		_skin(_limb([[root, .13, .06], [root + Vector3(0, -.24, 0) + out * .04, .14, .08], [root + Vector3(0, -.44, 0) + out * .025, .105, .06],
				[root + Vector3(.03 * (i - 2.5), -.62 + .05 * (i % 2), 0) + out * .11, 0.0, 0.0]], Vector3(cos(a), 0, sin(a)), 8, 1), FUR)


func _ear(s: float) -> void:
	var outline := PackedVector2Array([Vector2(-.02, -.125), Vector2(.03, -.105), Vector2(.05, -.05), Vector2(.075, .0), Vector2(.09, .055), Vector2(.075, .105),
			Vector2(.03, .135), Vector2(-.025, .13), Vector2(-.06, .09), Vector2(-.065, .02), Vector2(-.055, -.06), Vector2(-.045, -.10)])
	if s < 0.0:
		for i in outline.size():
			outline[i].x = -outline[i].x
		outline.reverse()
	var saved := _s.frame
	_s.frame = saved * Transform3D(Basis(Vector3.UP, s * (PI * .5 - .75)), Vector3(s * .425, 3.765, .03))
	_s.raise(outline, Vector2(-.04, .05), [BRONZE, Vector2(.5, -.07), Vector2(.05, -.02), Vector2(0, .005), Vector2(.12, .028), Vector2(.28, .018), Vector2(.42, -.012), Vector2(1, -.02)])
	_s.frame = saved


# Coonskin: a full round cap, locks of fur over the brow, and the ringed tail behind.
func _cap() -> void:
	var crown := _stack([[4.12, .47, -.04, .44, .46], [4.24, .475, -.04, .445, .465], [4.35, .41, -.04, .385, .40], [4.43, .26, -.04, .245, .255], [4.47, 0.0, -.04, 0.0, 0.0]], 32, 1)
	var brim := _stack([[4.03, .36, -.02, .33, .36], [3.955, .47, -.03, .435, .455], [3.97, .53, -.035, .49, .515], [4.06, .565, -.04, .525, .55], [4.15, .54, -.04, .505, .53], [4.19, .45, -.04, .42, .44]], 32, 1)
	for j in crown.size() + brim.size():
		var ring := crown[j] if j < crown.size() else brim[j - crown.size()]
		for i in ring.size():
			# Every second line of points is the ridge of a lock. The locks lean, and their ends hang out of the brim.
			var ridge := 1.0 if i % 2 else -1.0
			var p := (ring[i] + Vector3(0, 0, .04)) * Vector3(1.0 + .022 * ridge, 1.0, 1.0 + .022 * ridge)
			p.y += .07 * p.z - (.032 * ridge if j in [crown.size() + 1, crown.size() + 2] else 0.0)
			ring[i] = p.rotated(Vector3.UP, -.05 * j) - Vector3(0, 0, .04)
	_skin(crown, FUR)
	_skin(brim, COAT)
	# The tail is a string of bells, dark and light.
	var path := Solids.flow([Vector3(.08, 4.05, -.46), Vector3(.17, 3.92, -.60), Vector3(.20, 3.70, -.68), Vector3(.17, 3.45, -.72), Vector3(.10, 3.20, -.77), Vector3(.03, 3.0, -.86), Vector3(-.02, 2.88, -.95)], 2)
	var poses := Solids._frames(path, Vector3.RIGHT)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for j in path.size():
		var r: float = [.06, .10, .135, .155, .165, .17, .17, .165, .155, .14, .115, .075, .0][j]
		for lip in 1 if j == 0 or j == 12 or j % 2 else 2:
			var ring := Solids._ring(path[j], poses[j], Vector2.ONE * r * [1.07, .84][lip], 12)
			for i in 12:
				# The lower edge of every bell is ragged.
				ring[i] += poses[j].z * (.022 if i % 2 else -.012) * (1 if j and j < 12 and j % 2 == 0 and lip == 0 else 0)
			rings.append(ring)
			tints.append(DARK if (j + 1 - lip) / 2 % 2 else FUR)
	_s.skin(rings, tints, Vector3.UP)


# It stands beside him, and his hand rests on the muzzle.
func _rifle() -> void:
	var saved := _s.frame
	var butt := Vector3(.80, 0, -.56)
	var muzzle := Vector3(.775, 2.06, -.345)
	_s.frame = saved * Transform3D(_aim(muzzle - butt, Vector3(.35, 0, 1)), butt)
	_skin(_limb([[Vector3(0, .03, .075), .05, .165], [Vector3(0, .12, .07), .052, .145], [Vector3(0, .27, .05), .048, .10], [Vector3(0, .40, .028), .04, .065],
			[Vector3(0, .54, .012), .046, .068], [Vector3(0, .70, .006), .05, .07], [Vector3(0, .84, .008), .045, .058], [Vector3(0, 1.80, .004), .036, .044]], Vector3.RIGHT, 12, 1), DARK)
	_s.turn(Vector3(0, .64, -.028), Vector3.UP, [INK, Vector2(0, 0), Vector2(.05, 0), Vector2(.043, 1.36), Vector2(.050, 1.365), Vector2(.050, 1.40), Vector2(.042, 1.405),
			Vector2(.022, 1.405), Vector2(0, 1.37)], 8)
	for y: float in [1.18, 1.50, 1.80]:
		_skin(_stack([[y - .03, .03, -.002, .05, .05], [y - .03, .056, -.002, .078, .078], [y + .03, .056, -.002, .078, .078], [y + .03, .03, -.002, .05, .05]], 10, 1), LIGHT)
	_s.rod(Vector3(0, .86, .068), Vector3(0, 1.98, .060), .016, LIGHT, 6)
	# Butt plate, lock, hammer, trigger and its guard.
	_skin(_stack([[.0, .05, .075, .165, .165], [.006, .057, .075, .176, .176], [.034, .057, .075, .176, .176], [.04, .045, .075, .15, .15]], 16, 1), LIGHT)
	_s.ball(Vector3(-.046, .66, .0), Vector3(.02, .115, .045), LIGHT, 12, 6)
	_skin(_limb([[Vector3(-.062, .62, -.005), .018, .024], [Vector3(-.075, .665, -.04), .018, .02], [Vector3(-.072, .72, -.062), .016, .018],
			[Vector3(-.066, .755, -.05), .024, .03], [Vector3(-.064, .79, -.045), 0.0, 0.0]], Vector3.RIGHT, 8, 1), LIGHT)
	_s.pipe(Solids.bend([Vector3(0, .42, .07), Vector3(0, .45, .15), Vector3(0, .66, .155), Vector3(0, .70, .06)], .05, .7), .014, .014, LIGHT, 6)
	_s.strut(Vector3(0, .57, .07), Vector3(0, .56, .125), .010, LIGHT, 6)
	_s.ball(Vector3(-.05, .17, .075), Vector3(.010, .075, .05), LIGHT, 12, 4)
	_s.frame = saved


# A powder horn on the belt.
func _horn() -> void:
	var line := [Vector3(-.60, 1.88, -.44), Vector3(-.70, 1.80, -.26), Vector3(-.76, 1.82, -.04), Vector3(-.745, 1.94, .14), Vector3(-.70, 2.09, .23)]
	_skin(_limb([[line[0], .105, .105], [line[1], .098, .098], [line[2], .078, .078], [line[3], .05, .05], [line[4], .028, .028]], Vector3.UP, 12, 2), LIGHT)
	_s.turn(line[0], line[0] - line[1], [DARK, Vector2(.108, -.03), Vector2(.114, -.02), Vector2(.114, .008), Vector2(.09, .02), Vector2(0, .03)], 14)
	_s.turn(line[4], line[4] - line[3], [DARK, Vector2(.034, -.03), Vector2(.036, .0), Vector2(.018, .005), Vector2(.018, .04), Vector2(0, .04)], 10)
