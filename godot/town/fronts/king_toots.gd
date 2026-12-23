# The display on Walnut Street is the actual instrument window. Its single
# pane sits inside the wall between the blue deck and the gilded surround.
extends RefCounted

const Batch := preload("res://town/exteriors/batch.gd")
const Solids := preload("res://town/exteriors/solids.gd")
const Tavern := preload("res://town/fronts/tavern.gd")
const COPPER := Color("be522b")
const CORAL := Color("f28a77")
const BORDER := Color("703136")
const INK := Color("281939")
const GOLD := Color("ffcb4f")
const BLUE := Color("208695")
const ORANGE := Color("db7547")
const CREAM := Color("ffc184")
const BRONZE := Color("c37528")
const RED := Color("d44637")
# What the colours are painted on (docs/materials.md): painted timber, gilding, and coloured inlay in the mask.
# The walls, the fascia and the dark letters stay plain: a gloss would turn the letters grey in the sun.
const MADE := {BORDER: "painted_wood", ORANGE: "painted_wood", CREAM: "painted_wood",
		GOLD: "brass", BRONZE: "brass", BLUE: "painted_metal", RED: "enamel"}

# Sections of the mouldings, as in tavern.gd: (out from the opening or up, towards the street).
const FRAME := [Vector2(.204, -.034), Vector2(.204, .117), Vector2(.200, .128), Vector2(.191, .134), Vector2(.182, .134),
		Vector2(.177, .130), Vector2(.175, .119), Vector2(.029, .119), Vector2(.027, .130), Vector2(.022, .134),
		Vector2(.011, .134), Vector2(.003, .128), Vector2(0, .117), Vector2(0, -.034)]
const FILLET := [Vector2(.040, .118), Vector2(.040, .1235), Vector2(.0375, .127), Vector2(.0325, .127), Vector2(.030, .1235), Vector2(.030, .118)]
const CASING := [Vector2(.172, -.057), Vector2(.172, .110), Vector2(.167, .121), Vector2(.157, .127), Vector2(.122, .127),
		Vector2(.115, .124), Vector2(.110, .118), Vector2(.016, .118), Vector2(.011, .123), Vector2(.005, .122), Vector2(0, .114), Vector2(0, -.057)]
const REEDS := [Vector2(.104, .115), Vector2(.104, .130), Vector2(.100, .139), Vector2(.091, .1445), Vector2(.080, .1445),
		Vector2(.070, .140), Vector2(.056, .140), Vector2(.046, .1445), Vector2(.035, .1445), Vector2(.026, .139), Vector2(.022, .130), Vector2(.022, .115)]
const CAP := [Vector2(0, -.05), Vector2(.026, -.05), Vector2(.026, .140), Vector2(.022, .148), Vector2(.013, .151), Vector2(.004, .148), Vector2(0, .140)]
const FOOT := [Vector2(0, -.01), Vector2(.186, -.01), Vector2(.186, .128), Vector2(.182, .140), Vector2(.172, .148), Vector2(.158, .151), Vector2(0, .151)]
const PLINTH := [Vector2(0, -.01), Vector2(.186, -.01), Vector2(.186, .014), Vector2(.181, .027), Vector2(.170, .035), Vector2(.155, .038), Vector2(0, .038)]
const COVE := [Vector2(0, -.01), Vector2(.104, -.01), Vector2(.104, .070), Vector2(.097, .054), Vector2(.084, .038),
		Vector2(.064, .023), Vector2(.036, .010), Vector2(0, .003)]
const ROLL := [Vector2(-.013, -.005), Vector2(.013, -.005), Vector2(.013, .004), Vector2(.0105, .010), Vector2(.0055, .0135),
		Vector2(0, .0145), Vector2(-.0055, .0135), Vector2(-.0105, .010), Vector2(-.013, .004)]
const STRIP := .0228    # the key: five strips and gaps fill its bed
const RAIL := [Vector2(-.0114, -.001), Vector2(.0114, -.001), Vector2(.0114, .0065), Vector2(.0080, .0105), Vector2(-.0080, .0105), Vector2(-.0114, .0065)]

# The mask, in metres from the middle of its disc. Where the headdress leaves the face and where it ends, from the
# top of the head down the right side.
const BROW := [Vector2(0, .300), Vector2(.075, .298), Vector2(.150, .290), Vector2(.213, .268), Vector2(.256, .228),
		Vector2(.276, .165), Vector2(.280, .085), Vector2(.272, 0), Vector2(.252, -.095)]
const HEM := [Vector2(0, .545), Vector2(.125, .533), Vector2(.240, .490), Vector2(.335, .412), Vector2(.402, .305),
		Vector2(.446, .180), Vector2(.478, .045), Vector2(.502, -.090), Vector2(.505, -.200)]
# The lines round the right eye, and its brow: (x, y, half the width of the line).
const UPPER := [Vector3(.046, .049, .0025), Vector3(.082, .077, .0065), Vector3(.121, .088, .0080), Vector3(.160, .078, .0075),
		Vector3(.196, .058, .0065), Vector3(.224, .049, .0045), Vector3(.250, .047, .0010)]
const LOWER := [Vector3(.046, .049, .0025), Vector3(.082, .036, .0045), Vector3(.121, .030, .0050), Vector3(.160, .038, .0050), Vector3(.196, .058, .0040)]
const LID := [Vector3(.055, .054, .0020), Vector3(.086, .069, .0075), Vector3(.121, .076, .0095), Vector3(.158, .069, .0080), Vector3(.189, .057, .0020)]
const EYEBROW := [Vector3(.030, .120, .0080), Vector3(.078, .141, .0115), Vector3(.128, .148, .0115), Vector3(.180, .137, .0095), Vector3(.238, .106, .0025)]
# The hood of the cobra, up its right side.
const HOOD := [Vector3(.012, 0, 0), Vector3(.018, .030, 0), Vector3(.032, .058, 0), Vector3(.045, .090, 0), Vector3(.047, .120, 0),
		Vector3(.038, .148, 0), Vector3(.024, .168, 0), Vector3(.012, .180, 0)]


func build(wall: Batch, trim: Batch, lights: Node, w: float, h: float,
		cuts: Array[Rect2], door: float) -> void:
	var front := Solids.new()    # throws shadows
	var fine := Solids.new()     # too small for that
	front.made = MADE
	fine.made = MADE
	var left := -w/2
	for pane in cuts:
		var p := pane.get_center()
		lights.clear(wall.frame, p.x, p.y, pane.size.x, pane.size.y, -.035)
		_surround(front, fine, pane)
		# The frame stands on a step of its own, between two lengths of plinth.
		var step := [pane.position.x-.224, pane.end.x+.224]
		Tavern.run(front, Vector3(step[0],0,0), Vector3(step[1],0,0), FOOT, BORDER, .010)
		Tavern.run(front, Vector3(left,0,0), Vector3(step[0]+.02,0,0), PLINTH, BORDER)
		left = step[1]-.02
	Tavern.run(front, Vector3(left,0,0), Vector3(door-1.05,0,0), PLINTH, BORDER)
	Tavern.run(front, Vector3(door+1.05,0,0), Vector3(w/2,0,0), PLINTH, BORDER)
	var way := Rect2(door-.9, 0, 1.8, 2.3)
	Tavern.moulding(front, way, CASING, BORDER, true)
	Tavern.moulding(front, way, REEDS, ORANGE, true)
	Tavern.run(front, Vector3(door-1.092,2.468,0), Vector3(door+1.092,2.468,0), CAP, BORDER)
	front.edge = .010
	for s: float in [-1, 1]:
		front.box(Vector3(door+s*.986,.125,.047), Vector3(.194,.25,.212), BORDER)
	front.edge = 0
	cuts.append(way)
	wall.pierced(0, 1.445, .006, w, 2.89, COPPER, cuts)
	var mid := (h+2.89)*.5
	wall.box(Vector3(0,mid,.024), Vector3(w,h-2.89,.208), CORAL)
	# A roll and a hollow under the top, as over an Egyptian gate. Snow lies on what the wall's own boxes turn up there.
	Tavern.run(front, Vector3(-w/2,h-.104,.128), Vector3(w/2,h-.104,.128), COVE, CORAL, .001)
	Tavern.run(fine, Vector3(-w/2+.004,h-.116,.128), Vector3(w/2-.004,h-.116,.128), ROLL, BORDER, .004)
	wall.made = MADE
	wall.edge = .014
	wall.box(Vector3(0,h+.057,.052), Vector3(w,.114,.31), BORDER)
	wall.box(Vector3(0,2.904,.099), Vector3(w,.099,.214), BORDER)
	wall.edge = 0
	wall.made = {}    # the next building draws into the same two batches
	Tavern.run(fine, Vector3(-w/2+.004,2.941,.205), Vector3(w/2-.004,2.941,.205), ROLL, CREAM, .004)
	_mask().stamp(wall, Transform3D(Basis.IDENTITY, Vector3(-3.09,mid,.128)))
	for line: Array in [["KING TOOT'S",.229,5.79,.497], ["MUSIC STORE",-.267,5.68,.398]]:
		front.frame = Transform3D(Basis.IDENTITY, Vector3(.83,mid+line[1]*1.27,.128))
		Tavern.letters(front, line[0], line[2], line[3], [INK, Vector2(0,-.002), Vector2(0,.021), INK.lightened(.20), Vector2(.0035,.028),
				Vector2(.011,.032), INK], Vector2(1,1.27), 2.0)
	front.frame = Transform3D.IDENTITY
	front.stamp(wall)
	fine.stamp(trim)


# The frame of the display: a bed between two raised edges, and in it a gilded key with a rosette at each corner.
func _surround(front: Solids, fine: Solids, pane: Rect2) -> void:
	Tavern.moulding(front, pane, FRAME, BORDER)
	Tavern.moulding(front, pane, Tavern.GLAZING, BORDER)
	Tavern.moulding(fine, pane, FILLET, GOLD)
	Tavern.moulding(fine, pane, FILLET.map(func(p: Vector2) -> Vector2: return p + Vector2(.134,0)), GOLD)
	var rosette := Solids.new()
	rosette.made = MADE
	Tavern.rise(rosette, Solids.plate(Vector2(.114,.114),.011,2), [GOLD, Vector2(0,-.001), Vector2(0,.009), Vector2(.003,.0125), Vector2(.008,.014)])
	rosette.turn(Vector3.ZERO, Vector3.BACK, [BORDER, Vector2(.043,.012), Vector2(.043,.016), Vector2(.040,.0185), Vector2(.034,.0185), GOLD,
			Vector2(.029,.0175), Vector2(.028,.022), Vector2(.022,.028), Vector2(.012,.0315), Vector2(0,.0325)], 24)
	for i in 4:
		var length := pane.size.x if i%2 == 0 else pane.size.y
		var height := pane.size.y if i%2 == 0 else pane.size.x
		var p := pane.get_center()
		var pose := Transform3D(Basis(Vector3.BACK,i*PI/2), Vector3(p.x,p.y,.119))
		var y := height/2+.045+STRIP/2
		var n := roundi(length/.196)
		var hook := _hook(length/n)
		for j in n:
			hook.stamp(fine, pose * Transform3D(Basis.IDENTITY, Vector3(-length/2 + j*length/n,y,0)))
		rosette.stamp(fine, pose * Transform3D(Basis.IDENTITY, Vector3(length/2+.102,height/2+.102,0)))
		fine.frame = pose
		Tavern.run(fine, Vector3(-length/2-.030,y,0), Vector3(length/2+.030,y,0), RAIL, GOLD, .003)
		fine.frame = Transform3D.IDENTITY


# One hook of the key, from the rail to its tip. Eight strips and gaps make a step.
static func _hook(step: float) -> Solids:
	var b := Solids.new()
	b.made = MADE
	var path := PackedVector2Array()
	for p: Vector2 in [Vector2(1,0), Vector2(1,4), Vector2(7,4), Vector2(7,2), Vector2(2.5,2)]:
		path.push_back(p * Vector2(step/8,STRIP))
	var last := path.size()-1
	var outline := path.duplicate()    # up the right side of the path and back down the left
	outline.append_array(path)
	for i in path.size():
		var before := path[maxi(i-1,0)].direction_to(path[maxi(i,1)])
		var after := path[mini(i,last-1)].direction_to(path[mini(i+1,last)])
		var aside := (before.orthogonal() + after.orthogonal()) / (1.0 + before.dot(after)) * STRIP/2
		outline[i] = path[i] + aside
		outline[-1-i] = path[i] - aside
	Tavern.fill(b, Tavern.rise(b, outline, [GOLD, Vector2(0,-.001), Vector2(0,.0065), Vector2(.0034,.0105)], false), .0105, GOLD)
	return b


# A gilded king with a striped headcloth on a sun disc. Zero is the middle of the disc, flat on the fascia.
func _mask() -> Solids:
	var b := Solids.new()
	b.made = MADE
	b.turn(Vector3.ZERO, Vector3.BACK, [INK, Vector2(.662,-.004), Vector2(.662,.018), Vector2(.657,.026), Vector2(.648,.030), Vector2(.634,.030),
			GOLD, Vector2(.631,.033), Vector2(.626,.038), Vector2(.620,.0395), Vector2(.614,.038), Vector2(.609,.033), BLUE, Vector2(.607,.026), Vector2(.20,.026)], 64)
	for i in 12:
		b.frame = Transform3D(Basis(Vector3.BACK,i*TAU/12), Vector3.ZERO)
		var ray := PackedVector2Array([Vector2(-.034,.30), Vector2(.034,.30)])
		for k in 4:
			ray.push_back(Vector2.from_angle(PI/2 - deg_to_rad(6.6 - k*4.4))*.600)
		Tavern.rise(b, ray, [GOLD, Vector2(0,.024), Vector2(0,.031), Vector2(.005,.037)], true, Vector3.UP)
	b.frame = Transform3D.IDENTITY
	# A broad collar, of which the lower half shows.
	b.turn(Vector3(0,-.35,0), Vector3.BACK, [GOLD, Vector2(.232,.015), Vector2(.232,.034), Vector2(.226,.043), Vector2(.214,.045), BLUE,
			Vector2(.210,.043), Vector2(.198,.048), Vector2(.185,.047), RED, Vector2(.182,.047), Vector2(.172,.052), Vector2(.162,.051), BLUE,
			Vector2(.159,.051), Vector2(.146,.056), Vector2(.132,.055), GOLD, Vector2(.129,.055), Vector2(.090,.060)], 48)
	_headcloth(b)
	_features(b)
	return b


# Fifteen padded stripes fan out from the brow, with a cord round their edge. Two plaits of ten hang down in front.
func _headcloth(b: Solids) -> void:
	for k in range(-7,8):
		var rings: Array[PackedVector3Array] = []
		for f: float in [-.06, 0., .3, .55, .75, .9, 1.0]:
			var a := _cloth(k-.5,f)
			var c := _cloth(k+.5,f)
			var ring := PackedVector3Array()
			for p: Vector2 in [Vector2(0,0), Vector2(.12,.007), Vector2(.30,.0115), Vector2(.5,.013), Vector2(.70,.0115), Vector2(.88,.007), Vector2(1,0)]:
				ring.push_back(a.lerp(c,p.x) + Vector3.BACK*p.y)
			ring.append_array([c, Vector3(c.x,c.y,0), Vector3(a.x,a.y,0), a])
			rings.push_back(ring)
		var tints := PackedColorArray()
		tints.resize(rings.size())
		tints.fill(BLUE if k%2 else GOLD)
		var way := _cloth(k,1) - _cloth(k,0)
		b.skin(rings, tints, Vector3(way.x,way.y,0))
	var cord := []
	for f: float in [.1, .3, .55, .75, .9]:
		cord.push_back(_cloth(-7.5,f))
	for k in range(-15,16):
		cord.push_back(_cloth(k*.5,1) + Vector3.BACK*.010)
	for f: float in [.9, .75, .55, .3, .1]:
		cord.push_back(_cloth(7.5,f))
	var turns := []    # it bends round the two lower corners
	turns.resize(cord.size() - 2)
	turns.fill(0.0)
	turns[4] = .022
	turns[-5] = .022
	b.pipe(Solids.bend(cord, turns), .0115, .0115, GOLD, 8)
	for s: float in [-1, 1]:
		var rings: Array[PackedVector3Array] = []
		var tints := PackedColorArray()
		for j in 23:
			var t := minf(j/20.0,1.0)
			var plump := 1.0 if j%2 else .94
			if j > 20:
				plump = .80 if j == 21 else 0.0
			var ring := PackedVector3Array()
			for i in 18:
				# Between a circle and a square.
				var side := Vector2.from_angle(TAU*i/18)
				side = side.sign() * Vector2(pow(absf(side.x),.55), pow(absf(side.y),.62))
				ring.push_back(Vector3(s*lerpf(.352,.322,t) + side.x*lerpf(.088,.074,t)*lerpf(plump,1.0,.0 if j > 20 else .6),
						lerpf(-.085,-.612,t) - (.010 if j > 20 else 0.), .046 + side.y*.052*plump))
			rings.push_back(ring)
			tints.push_back(BLUE if j < 21 and (j-1)/2%2 else GOLD)
		b.skin(rings, tints, Vector3.UP)


# A point on the headcloth: along its seams from the middle to the right, and from the brow (0) to the edge (1).
static func _cloth(seam: float, f: float) -> Vector3:
	var i := mini(int(absf(seam)),7)
	var ends := PackedVector2Array()
	for line: Array in [BROW, HEM]:
		var p: Vector2 = line[i]
		ends.push_back(p.cubic_interpolate(line[i+1], line[maxi(i-1,0)], line[mini(i+2,8)], absf(seam)-i))
	var at := ends[0].lerp(ends[1],f)
	return Vector3(at.x*signf(seam), at.y, .024 + .101*sqrt(1.0 - pow(maxf(f,0),2.6)))


# How far the face stands out from the disc at a point: a dome with a broad forehead that narrows to the chin, with
# hollows for the eyes.
static func _relief(x: float, y: float) -> float:
	var up := (y+.04)/(.40 if y > -.04 else .37)
	var bow := 2.6 if up > 0 else 2.0
	var edge := minf(pow(pow(absf(x)/(.272*(1.0 + .35*minf(up,0))),bow) + pow(absf(up),bow),1.0/bow),1.0)
	return .072 + .105*pow(1.0-pow(edge,2.4),.55) - .013*exp(-pow((absf(x)-.120)/.064,2)-pow((y-.056)/.044,2)) \
			+ .010*exp(-pow((absf(x)-.135)/.062,2)-pow((y+.085)/.060,2))


# The face, with the ball of each eye.
static func _eyeball(x: float, y: float) -> float:
	return _relief(x,y) + .012*maxf(1.0 - pow((absf(x)-.121)/.075,2) - pow((y-.056)/.032,2),0)


# A line that lies on the face. The points are those of its right half.
static func _line(b: Solids, points: Array, s: float, lift: float, tint: Color) -> void:
	var path := PackedVector3Array()
	var profile := [tint]
	var far := 0.0
	for p in Solids.flow(points,3):
		path.push_back(Vector3(s*p.x,p.y,_relief(p.x,p.y)+lift))
		if path.size() > 1:
			far += path[-2].distance_to(path[-1])
		profile.push_back(Vector2(p.z,far))
	b.sweep(path, profile, 7, Vector2(1,.6), Vector3.UP)


func _features(b: Solids) -> void:
	b.made = MADE.merged({GOLD: "painted_metal"}, true)    # the street mirrored in the face would hide its shape
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for s: float in [1.0, 1.0, .985, .95, .90, .83, .74, .64, .53, .41, .29, .17, 0.]:
		var ring := PackedVector3Array()
		for i in 56:
			var way := Vector2.from_angle(TAU*i/56)
			if way.y > 0:
				way = Vector2(signf(way.x)*pow(absf(way.x),2/2.6),pow(way.y,2/2.6))
			var x := s*way.x*.272*(1.0 + .35*minf(s*way.y,0))
			var y := -.04 + s*way.y*(.40 if way.y > 0 else .37)
			ring.push_back(Vector3(x,y,_relief(x,y) if rings else .02))
		rings.push_back(ring)
		tints.push_back(GOLD)
	b.skin(rings, tints)
	# The nose: (height, half its width, how far it stands out).
	rings = []
	for p: Vector3 in [Vector3(.130,.009,.004), Vector3(.095,.014,.015), Vector3(.040,.017,.027), Vector3(-.015,.021,.039),
			Vector3(-.060,.030,.051), Vector3(-.090,.041,.056), Vector3(-.112,.043,.044), Vector3(-.126,.034,.018), Vector3(-.130,.020,.002)]:
		var ring := PackedVector3Array()
		for i in 14:
			var side := Vector2.from_angle(TAU*i/14)
			ring.push_back(Vector3(side.x*p.y,p.x,_relief(0,p.x)-.006+side.y*p.z))
		rings.push_back(ring)
	b.skin(rings, tints.slice(0,rings.size()))
	for s: float in [-1, 1]:
		# The eye fills the space between its two lines, under a heavy lid.
		var eye := PackedVector2Array()
		for p in Solids.flow(LOWER,4):
			eye.push_back(Vector2(s*p.x,p.y))
		var over := Solids.flow(UPPER.slice(0,5),4)
		for i in range(over.size()-2,0,-1):
			eye.push_back(Vector2(s*over[i].x,over[i].y))
		if s < 0:
			eye.reverse()
		Tavern.rise(b, eye, [CREAM.lightened(.4), Vector2(0,-.004), Vector2(0,.002), Vector2(.004,.0045)], true, Vector3.RIGHT, _eyeball)
		_line(b, LOWER, s, .003, INK)
		_line(b, UPPER, s, .004, INK)
		_line(b, LID, s, .012, GOLD)
		_line(b, EYEBROW, s, .002, INK)
		var pupil := Vector3(s*.121,.055,_eyeball(.121,.055)+.004)
		b.turn(pupil, Vector3.BACK, [INK, Vector2(.0195,-.006), Vector2(.0195,.0005), Vector2(.013,.0025), Vector2(0,.0035)], 18)
		b.ball(pupil + Vector3(.007,.006,.002), Vector3(.0045,.0045,.003), CREAM.lightened(.4), 8, 4)
		b.ball(Vector3(s*.290,.030,.130), Vector3(.030,.064,.028), GOLD, 16, 8)
		b.ball(Vector3(s*.297,.032,.149), Vector3(.014,.042,.013), BRONZE, 14, 8)
		b.ball(Vector3(s*.025,-.2235,_relief(.025,-.2235)+.003), Vector3(.041,.0145,.017), BRONZE, 14, 6)
	b.ball(Vector3(0,-.2375,_relief(0,-.2375)+.004), Vector3(.065,.0060,.0175), BORDER, 14, 4)
	b.ball(Vector3(0,-.2530,_relief(0,-.2530)+.005), Vector3(.049,.0165,.0195), BRONZE, 16, 6)
	b.made = MADE
	# The band round the brow, with its line of blue, and the cobra that rises from it.
	var band := PackedVector3Array()
	for i in 17:
		var x := lerpf(-.318,.318,i/16.0)
		band.push_back(Vector3(x,.272-.55*x*x,.080+.075*sqrt(1.0-pow(x/.335,2))))
	var far := Solids.length(band)
	b.sweep(band, [GOLD, Vector2(1,0), Vector2(1,far)], 16, Vector2(.037,.020), Vector3.UP)
	b.sweep(band, [BLUE, Vector2(1,0), Vector2(1,far)], 10, Vector2(.014,.0232), Vector3.UP)
	b.frame = Transform3D(Basis(Vector3.RIGHT,.16), Vector3(0,.262,.166))
	var hood := PackedVector2Array()
	for p in Solids.flow(HOOD,2):
		hood.push_back(Vector2(p.x,p.y))
	for i in range(hood.size()-1,-1,-1):
		hood.push_back(hood[i]*Vector2(-1,1))
	Tavern.rise(b, hood, [GOLD, Vector2(0,-.014), Vector2(0,.002), Vector2(.003,.006), Vector2(.0075,.007), INK, Vector2(.0085,.0050)])
	b.ball(Vector3(0,.112,.006), Vector3(.017,.032,.008), RED, 14, 6)
	b.ball(Vector3(0,.176,.018), Vector3(.021,.015,.036), GOLD, 14, 8)
	for s: float in [-1, 1]:
		b.ball(Vector3(s*.014,.181,.036), Vector3(.005,.005,.005), INK, 6, 3)
	b.frame = Transform3D.IDENTITY
	# The false beard, plaited, and turned up at its end.
	var plait := [GOLD, Vector2(0,0)]
	for i in 5:
		var r := .035 + i*.0030
		plait.append_array([GOLD, Vector2(r,i*.046), Vector2(r+.006,i*.046+.010), Vector2(r+.007,i*.046+.022), Vector2(r+.005,i*.046+.034),
				Vector2(r,i*.046+.040), INK, Vector2(r+.002,i*.046+.046)])
	plait.append_array([GOLD, Vector2(.050,.232), Vector2(.046,.243), Vector2(.030,.249), Vector2(0,.250)])
	b.sweep(PackedVector3Array([Vector3(0,-.390,.104), Vector3(0,-.500,.112), Vector3(0,-.636,.140)]), plait, 18, Vector2(1,.78), Vector3.RIGHT)
