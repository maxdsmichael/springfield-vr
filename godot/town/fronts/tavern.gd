# The tavern and the music shop on Walnut Street. Local +Z faces the curb.
extends RefCounted

const Batch := preload("res://town/exteriors/batch.gd")
const WOOD := Color("723958")
const EDGE := Color("371e3c")
const STONE := Color("deb989")
const MORTAR := Color("b98878")
const RED := Color("ed2d34")
const COPPER := Color("db7032")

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
	wall.box(Vector3(west + run/2, 1.81, -0.025), Vector3(run,3.62,.12), MORTAR)
	wall.box(Vector3(west + run/2, 3.61, .033), Vector3(run,.18,.24),WOOD)
	for s: float in [-1,1]:
		var end := 4.76 if s < 0 else east
		wall.box(Vector3(s*(end+1)/2,1.35,-.025),Vector3(end-1,2.7,.12),STONE)
		wall.box(Vector3(s*(end+1)/2,.12,.044),Vector3(end-1,.24,.065),MORTAR)
		_diamonds(s*2.88,1.53,2.38,1.37)
		for y in [.63,2.37]:
			_bricks(s*(2.05 if y < 1 else 2.53), y, s)
	wall.box(Vector3(0,2.50,-.025),Vector3(2,.40,.12),STONE)
	wall.box(Vector3(.052,3.52,.027),Vector3(9.625,1.67,.32),STONE)
	wall.box(Vector3(.052,4.37,.07),Vector3(9.68,.115,.36),WOOD)
	wall.box(Vector3(.052,2.79,.17),Vector3(9.66,.167,.205),WOOD)
	trim.box(Vector3(.052,2.856,.277),Vector3(9.67,.035,.018),Color("af6470"))
	for j in 4:
		var mid := -3.54 + 2.38*j
		var root := wall.frame
		for sign_x: float in [-1,1]:
			var angle := sign_x * (1 if j % 2 == 0 else -1) * atan2(.72,1.19)
			wall.frame = root * Transform3D(Basis(Vector3.BACK,angle),
					Vector3(mid+sign_x*.595, 3.60,.226))
			wall.box(Vector3.ZERO,Vector3(1.49,.18,.14),WOOD)
		wall.frame = root
		wall.box(Vector3(mid+1.19,3.6,.208),Vector3(.15,1.5,.19),WOOD)
	wall.box(Vector3(-4.73,3.6,.208),Vector3(.15,1.5,.19),WOOD)
	wall.box(Vector3(0,2.867,.315),Vector3(2.63,1.01,.22),EDGE)
	wall.panel(0,2.867,.432,2.52,.90,WOOD)
	trim.panel(0,2.867,.442,2.42,.8,Color("a26372"))
	_sign(0,2.867,.46,2.12,.615)
	var bay := west + run/2 + .22
	wall.lettering("MOE'S TAVERN", Vector3(bay,2.57,.067),run-.86,.48,EDGE)
	wall.panel(bay-.15,2.20,.064,run-1.16,.082,EDGE)
	wall.face(Vector3(bay+1.54,2.03,.066),Vector3(bay+1.99,2.20,.066),
			Vector3(bay+1.54,2.37,.066),EDGE)
	_diamonds(bay,1.56,run-1.11,.96)
	for x in [-.873,.873]:
		wall.box(Vector3(x,1.15,.01),Vector3(.254,2.30,.165),EDGE)
		trim.box(Vector3(x,1.15,.082),Vector3(.217,2.30,.074),WOOD)
	wall.box(Vector3(0,2.31,.06),Vector3(2.025,.098,.17),EDGE)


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
		var sy := y + .128*j
		trim.panel(sx,sy,.059,.408,.13,EDGE)
		trim.panel(sx,sy,.067,.367,.096,WOOD)


func _diamonds(x: float,y: float,w: float,h: float) -> void:
	wall.box(Vector3(x,y,.067),Vector3(w+.20,h+.17,.124),EDGE)
	wall.panel(x,y,.137,w+.131,h+.09,WOOD)
	wall.panel(x,y,.145,w,h,EDGE)
	trim.box(Vector3(x,y-h/2-.058,.133),Vector3(w+.26,.105,.19),WOOD)
	for s: float in [-1,1]:
		trim.box(Vector3(x+s*(w/2+.028),y,.141),Vector3(.055,h+.04,.07),WOOD)
	var cols := roundi(w/.46)
	var rows := roundi(h/.46)
	var dx := w/cols
	var dy := h/rows
	var o := Vector3(x-w/2,y-h/2,.155)
	var right := Vector3.RIGHT*dx
	var up := Vector3.UP*dy
	# Every pane gets its own lead border, including the half diamonds at the sill.
	for j in rows:
		for i in cols:
			var p := o + right*i + up*j
			for tint in [Color("db7223"), Color("8cbb36")]:
				var bright := Color("ff992e") if tint.r > .8 else Color("adf54f")
				if tint.r > .8:
					var a := p+Vector3(.009,.009,0)
					var b := p+right+up-Vector3(.009,.009,0)
					trim.face(a,a+right*.42,a+up*.42,tint)
					trim.face(b,b-right*.42,b-up*.42,tint)
					var c := p+right+Vector3(-.009,.009,0)
					var d := p+up+Vector3(.009,-.009,0)
					trim.face(c,c+up*.42,c-right*.42,tint)
					trim.face(d,d-up*.42,d+right*.42,tint)
					lamps.pane(trim.frame,p+Vector3(.006,.006,-.005),right*.976,up*.976,bright)
				else:
					var mid := p+(right+up)*.5
					var a := mid-up*.462
					var b := mid+right*.462
					var c := mid+up*.462
					var d := mid-right*.462
					trim.face(a,b,c,tint,d)
					lamps.diamond(trim.frame,mid+Vector3.BACK*.013,right*.45,up*.45,bright)
					trim.face(c+Vector3.BACK*.006,d+Vector3.BACK*.006,mid+Vector3.BACK*.006,tint.lightened(.16))


func _music(w: float) -> void:
	wall.box(Vector3(0,2.5,-.04),Vector3(w,5,.08),COPPER)
	wall.box(Vector3(0,3.03,.079),Vector3(w,.136,.21),Color("8b3931"))
	wall.box(Vector3(0,4.92,.096),Vector3(w,.16,.23),Color("ffc04f"))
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
