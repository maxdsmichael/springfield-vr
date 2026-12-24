# The tavern on Walnut Street. Local +Z faces the curb.
extends RefCounted

const Batch := preload("res://town/exteriors/batch.gd")
const WOOD := Color("723b77")
const EDGE := Color("361e40")
const STONE := Color("e2ae99")
const MORTAR := Color("b17a68")
const LETTER := Color("231728")
const MADE := {"EDGE": "wood"}

var wall: Batch
var trim: Batch
var lamps: Node


func build(shell: Batch, detail: Batch, lights: Node, w: float, h: float,
		cuts: Array[Rect2], door: float) -> void:
	wall = shell
	trim = detail
	lamps = lights
	for pane in cuts:
		_diamonds(pane.get_center().x, pane.get_center().y, pane.size.x, pane.size.y)
	cuts.append(Rect2(door-.75, 0, 1.5, 2.3))
	wall.pierced(0, h/2, 0, w, h, STONE, cuts)
	wall.pierced(0, .12, .02, w, .24, MORTAR, cuts)
	for s in [-1,1]:
		wall.box(Vector3(door+s*.846,1.15,.01),Vector3(.192,2.30,.165),EDGE)
		trim.box(Vector3(door+s*.846,1.15,.082),Vector3(.153,2.30,.074),WOOD)
		_bricks(s*2.52,.57,s)
		_bricks(s*(1.62 if s < 0 else 2.94),2.68,s)
	wall.box(Vector3(door,2.343,.06),Vector3(1.89,.086,.17),EDGE)
	# Three timber posts divide the gable. Rafters meet over each post.
	wall.box(Vector3(0,h+.085,.055),Vector3(w,.19,.4),WOOD)
	wall.box(Vector3(0,3.11,.087),Vector3(w,.184,.19),WOOD)
	trim.box(Vector3(0,3.174,.19),Vector3(w,.028,.018),Color("b16b93"))
	var start := Vector3(-w/2+.025,h-.095,.225)
	for i in 3:
		var joint := Vector3((i-1)*w*.25,3.225,.225)
		var end := Vector3(w/2-.025 if i == 2 else joint.x+w*.125,h-.095,.225)
		_brace(start,joint)
		_brace(joint,end)
		wall.box(Vector3(joint.x,3.69,.08),Vector3(.19,.98,.165),WOOD)
		start = end
	wall.box(Vector3(0,2.984,.275),Vector3(2.56,1.136,.18),EDGE)
	wall.panel(0,2.984,.37,2.48,1.056,WOOD)
	wall.panel(0,2.984,.375,2.38,.956,Color("d69ac3"))
	_sign(0,2.975,.39,2.01,.8)


func _brace(a: Vector3,b: Vector3) -> void:
	var up := Vector3.UP*.094
	var back := Vector3.FORWARD*.228
	wall.face(a-up,b-up,b+up,WOOD,a+up)
	wall.face(a+up,b+up,b+up+back,WOOD,a+up+back)
	wall.face(a-up+back,b-up+back,b-up,EDGE,a-up)


# A small crooked sign built from individual strokes, with the painted returns
# left visible behind the luminous face of each character.
func _sign(x: float,y: float,z: float,w: float,h: float) -> void:
	var glyphs := ["M","O","E","'","S"]
	var root := trim.frame
	for i in glyphs.size():
		var size := h if i != 3 else h*.45
		var dx: float = [-.805,-.282,.17,.435,.73][i]
		var angle: float = [.058,-.056,.041,-.28,-.08][i]
		var center := Vector3(x+dx*w/2,y+(.18 if i==3 else 0),z)
		trim.frame = root * Transform3D(Basis(Vector3.BACK,angle).scaled_local(Vector3(.65,1,1)),center)
		for offset in [Vector3(-.017,.02,0),Vector3(.027,-.022,.002)]:
			trim.lettering(glyphs[i],offset,.67,size,EDGE)
		trim.lettering(glyphs[i],Vector3.BACK*.015,.67,size,LETTER)
		lamps.luminous(trim.frame,glyphs[i],Vector3.BACK*.026,.67,size,Color("ff4945"))
	trim.frame = root


func _bricks(x: float,y: float,s: float) -> void:
	for j in 2:
		var sx := x + .372*s*j
		var sy := y + .14*j
		trim.panel(sx,sy,.059,.408,.13,Color("814338"))
		trim.panel(sx,sy,.067,.367,.096,Color("c07843"))


# Each frame surrounds a real hole. The rails finish at the sides of the
# stiles, so no two front faces overlap in the corners.
func _frame(x: float, y: float, w: float, h: float, rim: float,
		back: float, front: float, paint: Color) -> void:
	var z := (front + back) * 0.5
	for s: float in [-1, 1]:
		wall.box(Vector3(x + s * (w + rim) / 2, y, z), Vector3(rim, h, front - back), paint)
		wall.box(Vector3(x, y + s * (h + rim) / 2, z), Vector3(w + rim * 2, rim, front - back), paint)


func side_light(shell: Batch, detail: Batch, lights: Node, hole: Rect2) -> void:
	wall = shell
	trim = detail
	lamps = lights
	_diamonds(hole.get_center().x, hole.get_center().y, hole.size.x, hole.size.y)


func _diamonds(x: float, y: float, w: float, h: float) -> void:
	_frame(x, y, w, h, .087, -.005, .129, EDGE)
	_frame(x, y, w + .05, h + .05, .056, .129, .162, WOOD)
	trim.box(Vector3(x, y - h/2 - .079, .197), Vector3(w + .174, .076, .07), WOOD)
	# Local zero sits 65 mm outside the room. Place the glass halfway
	# through the 60 mm wall, in the same plane as the generated collider.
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
			lamps.facet(wall.frame, mid - up*.88, mid + right*.88, mid + up*.88, green, mid - right*.88)
			# Four ruby corners, a lead border and one green centre tile
			# partition each cell. No stacked glass or night overlay.
			for k in 4:
				var a: Vector3 = corners[k]
				var b: Vector3 = corners[(k + 1) % 4]
				var red := Color("ed5031") if (i + j + k) % 2 else Color("e9412c")
				red.a = .64
				lamps.facet(wall.frame, mid+a, mid+a+b, mid+b, red)
				var p := mid + a
				var q := mid + b
				var r := mid + b*.88
				var t := mid + a*.88
				var lip := Vector3.BACK * .006
				wall.face(p+lip, q+lip, r+lip, EDGE, t+lip)
				wall.face(t-lip, r-lip, q-lip, EDGE, p-lip)
				wall.face(p-lip, q-lip, q+lip, EDGE, p+lip)
				wall.face(r-lip, t-lip, t+lip, Color("70405a"), r+lip)
