# The tavern and the music shop on Walnut Street. Local +Z faces the curb.
extends RefCounted

const Batch := preload("res://town/exteriors/batch.gd")
const WOOD := Color("723b77")
const EDGE := Color("361e40")
const STONE := Color("e2ae99")
const MORTAR := Color("b17a68")
const RED := Color("ed2d34")
const COPPER := Color("c65832")

var wall: Batch
var trim: Batch
var lamps: Node


func build(shell: Batch, detail: Batch, lights: Node, w: float, music: bool) -> void:
	wall = shell
	trim = detail
	lamps = lights
	if music:
		_music(w)
		return
	# The wider west end houses the existing office and bathroom.
	var east := 4.865
	var west := east - w
	var run := -4.76 - west
	_service_wall(west + run/2,run)
	for s: float in [-1,1]:
		var end := 4.76 if s < 0 else east
		# Wrap the reveal just past the indoor jamb so their ends never share a plane.
		wall.box(Vector3(s*(end+.994)/2,1.565,-.025),Vector3(end-.994,3.13,.12),STONE)
		wall.box(Vector3(s*(end+1)/2,.128,.044),Vector3(end-1,.232,.065),MORTAR)
		_diamonds(s*2.88,1.77,2.17,1.36)
		_bricks(s*2.72,.61,s)
		_bricks(s*(1.64 if s < 0 else 3.56),2.69,s)
	wall.box(Vector3(0,2.718,-.025),Vector3(1.988,.824,.12),STONE)
	_parapet()
	wall.box(Vector3(0,2.97,.315),Vector3(2.69,1.21,.22),EDGE)
	wall.panel(0,2.97,.432,2.59,1.11,WOOD)
	trim.panel(0,2.97,.442,2.48,1.0,Color("c18fba"))
	_sign(0,2.97,.46,2.12,.72)
	for x in [-.873,.873]:
		wall.box(Vector3(x,1.15,.01),Vector3(.254,2.30,.165),EDGE)
		trim.box(Vector3(x,1.15,.082),Vector3(.217,2.30,.074),WOOD)
	wall.box(Vector3(0,2.327,.06),Vector3(2.025,.074,.17),EDGE)


func _service_wall(x: float,w: float) -> void:
	# The extra room width ends behind the bottle crates. Treat this as
	# a low utility wing so only the entrance has a shopfront.
	wall.box(Vector3(x,1.64,-.035),Vector3(w,3.28,.116),MORTAR)
	wall.box(Vector3(x,3.27,.033),Vector3(w+.04,.16,.24),EDGE)
	wall.box(Vector3(x,.19,.055),Vector3(w-.02,.36,.10),Color("85545a"))
	var vent := x+1.26
	wall.box(Vector3(vent,2.19,.068),Vector3(1.31,.81,.12),EDGE)
	trim.panel(vent,2.19,.14,1.22,.73,Color("453245"))
	for i in 6:
		trim.box(Vector3(vent,1.885+.118*i,.153),Vector3(1.17,.071,.071),Color("796274"))
	_bricks(x-.85,1.72,-1)
	_bricks(x+.35,.85,1)


func _parapet() -> void:
	# The two outside rafters run all the way to the corners. Vertical
	# mitres keep adjacent boards from overlapping at each joint.
	wall.box(Vector3(.052,4.185,.027),Vector3(9.625,2.16,.32),STONE)
	wall.box(Vector3(.052,5.30,.07),Vector3(9.80,.205,.49),WOOD)
	wall.box(Vector3(.052,3.15,.17),Vector3(9.66,.204,.205),WOOD)
	trim.box(Vector3(.052,3.226,.277),Vector3(9.67,.035,.018),Color("b16b93"))
	var start := Vector3(-4.74,5.15,.292)
	for i in 3:
		var joint := Vector3((i-1)*2.70,3.31,.292)
		var end := Vector3(4.84 if i == 2 else joint.x+1.35,5.15,.292)
		_brace(start,joint)
		_brace(joint,end)
		wall.box(Vector3(joint.x,4.22,.208),Vector3(.23,2.05,.19),WOOD)
		start = end


func _brace(a: Vector3,b: Vector3) -> void:
	var up := Vector3.UP*.126
	var back := Vector3.FORWARD*.12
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
		trim.frame = root * Transform3D(Basis(Vector3.BACK,angle),center)
		for offset in [Vector3(-.017,.02,0),Vector3(.027,-.022,.002)]:
			trim.lettering(glyphs[i],offset,.545,size,EDGE)
		trim.lettering(glyphs[i],Vector3.BACK*.015,.545,size,RED)
		lamps.luminous(trim.frame,glyphs[i],Vector3.BACK*.026,.545,size,Color("ff4945"))
	trim.frame = root


func _bricks(x: float,y: float,s: float) -> void:
	for j in 2:
		var sx := x + .372*s*j
		var sy := y + .14*j
		trim.panel(sx,sy,.059,.408,.13,Color("814338"))
		trim.panel(sx,sy,.067,.367,.096,Color("c07843"))


func _diamonds(x: float,y: float,w: float,h: float) -> void:
	wall.box(Vector3(x,y,.067),Vector3(w+.36,h+.30,.124),EDGE)
	wall.panel(x,y,.137,w+.282,h+.22,WOOD)
	wall.panel(x,y,.145,w+.09,h+.09,EDGE)
	trim.box(Vector3(x,y-h/2-.058,.133),Vector3(w+.26,.105,.19),WOOD)
	for s: float in [-1,1]:
		trim.box(Vector3(x+s*(w/2+.028),y,.157),Vector3(.055,h+.04,.09),WOOD)
	# Red glass warms to amber at night. A single sheet behind the green
	# inserts keeps the diamonds continuous across each row.
	var cols := 5
	var rows := 4
	var dx := w/cols
	var dy := h/rows
	var left := x-w/2
	var bottom := y-h/2
	trim.panel(x,y,.154,w,h,Color("d7472c"))
	lamps.pane(trim.frame,Vector3(left,bottom,.162),Vector3.RIGHT*w,Vector3.UP*h,Color("ff9c2f"))
	var right := Vector3.RIGHT*dx*.5
	var up := Vector3.UP*dy*.5
	for j in rows:
		for i in cols:
			var mid := Vector3(left+dx*(i+.5),bottom+dy*(j+.5),.170)
			trim.face(mid-up,mid+right,mid+up,EDGE,mid-right)
			mid.z = .179
			var tint := Color("579636") if (i+2*j)%3 != 0 else Color("65ac41")
			trim.face(mid-up*.87,mid+right*.87,mid+up*.87,tint,mid-right*.87)
			mid.z = .187
			lamps.diamond(trim.frame,mid,right*.87,up*.87,Color("b2ec43"))
			# A narrow bevel catches the sky on the upper-left edge.
			mid.z = .194
			trim.face(mid+up*.83,mid-right*.83,mid-right*.66,Color("9ece57"),mid+up*.66)


func _music(w: float) -> void:
	# Let the front wrap slightly beyond the side panels facing the alley.
	# The top trim also clears the flat roof slab at 4.985 m.
	wall.box(Vector3(0,2.5,-.04),Vector3(w+.048,5,.08),COPPER)
	wall.box(Vector3(0,3.03,.079),Vector3(w+.09,.136,.21),Color("8b3931"))
	wall.box(Vector3(0,4.88,.096),Vector3(w+.12,.16,.23),Color("ffc04f"))
	wall.lettering("KING TOOT'S", Vector3(0,4.235,.06),7.8,.84,EDGE)
	wall.lettering("M U S I C   S T O R E", Vector3(0,3.506,.06),6.6,.39,EDGE)
	for s: float in [-1,1]:
		var x := s*3.29
		wall.box(Vector3(x,1.546,.034),Vector3(4.62,2.17,.15),Color("ffba52"))
		wall.panel(x,1.546,.119,4.47,2.014,EDGE)
		wall.panel(x,1.546,.126,4.36,1.9,Color("659b9e"))
		for i in 10:
			var rx := x+(i-4.5)*.428
			var cover := Color.from_hsv(fmod(.142*i+.69*s+1,1),.58,.88)
			trim.panel(rx,.865,.147,.42,.417,cover)
			trim.panel(rx,.931,.155,.33,.039,EDGE)
			trim.panel(rx,.868,.158,.27,.027,Color.WHITE)
		wall.box(Vector3(x,.664,.158),Vector3(4.43,.12,.18),EDGE)
		for i in 3:
			var cx := x+(i-1)*1.17
			_disc(Vector3(cx,1.77,.166),.489,EDGE)
			_disc(Vector3(cx,1.77,.174),.161,Color("ffd556") if i != 1 else RED)
			_disc(Vector3(cx,1.77,.181),.032,EDGE)
		var ex := s*4.88
		trim.box(Vector3(ex,4,.055),Vector3(1.39,1.22,.12),Color("f7b83e"))
		trim.panel(ex,4,.136,1.27,1.08,Color("9a3231"))
		_disc(Vector3(ex-.14,3.84,.161),.196,Color("ffe97f"))
		trim.panel(ex+.01,4.09,.168,.093,.56,Color("ffe97f"))
		trim.panel(ex+.15,4.34,.177,.3,.104,Color("ffe97f"))
	wall.box(Vector3(0,1.27,.089),Vector3(1.56,2.54,.18),EDGE)
	wall.panel(0,1.23,.184,1.37,2.43,Color("60929c"))
	wall.panel(0,1.58,.19,.84,.29,EDGE)
	trim.lettering("BACK IN 5",Vector3(0,1.58,.20),.74,.17,Color.WHITE)
	trim.box(Vector3(.53,1.14,.233),Vector3(.077,.54,.09),Color("f3cb59"))


func _disc(c: Vector3, r: float, color: Color) -> void:
	for i in 28:
		var a := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/28)
		var b := Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+1)/28)
		trim.face(c,c+a*r,c+b*r,color)
