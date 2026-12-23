extends RefCounted
## In the entry frame, the shop is north (-z) and the screen is beyond its back wall.
## Reuse both batches and the hand collision of the store's exterior fixtures.

const DECK := 3.634
const UP := Vector3.UP
const PINK := Color("ec396d")
const CREAM := Color("fff0b6")
const BARK := Color("87414a")
const GREEN := Color("34724b")
const TIN := Color("79829b")
const INK := Color("25233d")

# What the colours are painted on (docs/materials.md): in the cooler, on the roof and in the yards. Leaves stay plain.
const MADE_COLD := {INK: "painted_metal", TIN: "steel", Color("a32136"): "card", Color("5395bd"): "card", Color("d4ad49"): "card",
	BARK: "glass", Color("475798"): "enamel", Color("bbc1d7"): "chrome"}
const MADE_DECK := {Color("9d7d79"): "concrete", Color("af88ac"): "stone", Color("4a5694"): "painted_metal", CREAM: "stone",
	TIN: "galvanised", Color("ffdead"): "timber", Color("eecba1"): "timber", BARK: "timber", Color("bc7954"): "timber"}
const MADE_PALM := {BARK: "clay", Color("b85539"): "clay", Color("ae6a61"): "bark/y"}
const MADE_YARD := {Color("827f82"): "concrete", TIN: "galvanised", INK: "iron", Color("35584d"): "painted_metal",
	Color("233448"): "painted_metal", Color("343792"): "plastic"}
const MADE_DRIVE_IN := {TIN: "galvanised", INK: "painted_metal", Color("748999"): "painted_metal", Color("ae3826"): "painted_metal",
	Color("715e54"): "soil"}

var lot: Node
var b: RefCounted
var trim: RefCounted


func build(site: Node, glass: Node) -> void:
	lot = site
	b = lot._mesh
	trim = lot._fine
	b.made = MADE_COLD
	_chiller(glass)
	b.made = MADE_DECK
	_deck()
	b.made = MADE_YARD
	trim.made = MADE_YARD      # the slats of the crates
	_yard()
	trim.made = {}
	b.made = MADE_DRIVE_IN
	_drive_in()
	b.made = {}
	lot = null


func _chiller(glass: Node) -> void:
	# East cooler, local +X points towards the front of the store.
	var frame := Transform3D(Basis(UP, -PI/2), Vector3(6.085,0,-7.015))
	b.frame = frame
	trim.frame = frame
	var panes := preload("res://town/exteriors/batch.gd").new()
	panes.frame = frame
	for col in 3:
		var cx := 1.296 * (col-1)
		var label: String = ["DUFF", "NON ALCOHOLIC BEER", "LITE"][col]
		trim.lettering(label, Vector3(cx,2.425,.031), 1.14, .144, CREAM)
		b.box(Vector3(cx,1.24,-.63),Vector3(1.278,2.07,.049),INK)
		for row in 5:
			var h := .276 + row*.39
			b.box(Vector3(cx,h,-.315),Vector3(1.242,.048,.52),TIN)
			for pack in 5:
				if (pack + 7*row + 3*col) % 13 == 0:
					continue
				var x := cx + (pack-2)*.236
				var tint: Color = [Color("a32136"), Color("5395bd"), Color("d4ad49")][col]
				b.box(Vector3(x,h+.153,-.25),Vector3(.216,.258,.245),tint)
				for j in 2:
					b.box(Vector3(x+.094*(j-.5),h+.29,-.21),Vector3(.053,.041,.06),BARK)
				trim.panel(x,h+.159,-.122,.19,.093,CREAM)
				trim.lettering("ZERO" if col == 1 else "BEER", Vector3(x,h+.159,-.118),.165,.045,INK)
		# A solid blue sliding compartment interrupts the glass, just over one metre wide.
		if col == 1:
			b.box(Vector3(0,1.24,-.01),Vector3(1.229,2.067,.05),Color("475798"))
			trim.panel(0,1.77,.019,.97,.21,Color("cbdcff"))
			trim.lettering("PRIVATE", Vector3(0,1.77,.024),.8,.143,INK)
		else:
			panes.panel(cx,1.238,.006,1.227,2.064,glass.CLEAR)
		b.box(Vector3(cx-.6,1.22,.045),Vector3(.049,.46,.081),Color("bbc1d7"))
	for i in 4:
		b.box(Vector3(1.296*(i-1.5),1.24,-.312),Vector3(.063,2.08,.704),TIN)
	panes.bake(lot._body, "Drinks", glass.glazing, 52)
	b.frame = Transform3D.IDENTITY
	trim.frame = Transform3D.IDENTITY


func _deck() -> void:
	lot._solid(Vector3(0,DECK-.09,-5.5),Vector3(13.8,.18,10.85))
	for i in 12:
		for j in 9:
			b.box(Vector3((i-5.5)*1.12,DECK-.012,-.835-j*1.16),Vector3(1.112,.024,1.151),
					Color("9d7d79").lightened(.026*((i*7+j*3)%5)))
	for side: float in [-1,1]:
		lot._box(Vector3(6.79*side,DECK+.38,-5.5),Vector3(.14,.76,10.6),Color("765875"))
		lot._box(Vector3(0,DECK+.389,-5.5+5.26*side),Vector3(13.47,.778,.15),Color("795572"))
		b.box(Vector3(0,DECK+.813,-5.5+5.26*side),Vector3(13.55,.081,.217),Color("af88ac"))
	# Rooftop vent and the hooded access stair.
	lot._solid(Vector3(3.5,DECK+.5,-7.26),Vector3(2,1,1.52))
	lot._box(Vector3(5.7,DECK+1.15,-4.2),Vector3(1.94,2.3,2.54),Color("994c54"))
	b.box(Vector3(5.71,DECK+2.34,-4.2),Vector3(2.16,.14,2.8),Color("613852"))
	b.box(Vector3(4.716,DECK+1.04,-4.14),Vector3(.065,2.08,1.16),Color("4a5694"))
	b.made = {CREAM: "painted_metal"}    # the handle. The other cream things up here are stone
	b.box(Vector3(4.655,DECK+1,-4.56),Vector3(.067,.33,.072),CREAM)
	b.made = MADE_DECK
	var pipe := Vector3(-4.02,DECK,-3.1)
	_turbine(pipe)
	var bowl := Vector3(-1.19,DECK,-7.937)
	lot._rod(bowl,bowl+UP*.17,.55,CREAM,.68)
	lot._rod(bowl+UP*.16,bowl+UP*1.04,.235,CREAM,.63)
	lot._rod(bowl+UP*.98,bowl+UP*1.38,.17,CREAM,4.6,24)
	lot._rod(bowl+UP*1.376,bowl+UP*1.396,.71,Color("83d9ee"),1.,24)
	lot._solid(bowl+UP*.68,Vector3(1.3,1.36,1.3))
	for k in 5:
		var a := Vector3(-6.08,DECK,-7.16+k*.32)
		b.box(a+UP*.47,Vector3(.58,.08,.296),Color("ffdead"))
		b.box(a+Vector3(-.27,.91,0),Vector3(.081,.59,.296),Color("eecba1"))
		if k==0 or k==4:
			b.box(a+UP*.22,Vector3(.5,.44,.098),BARK)
	lot._solid(Vector3(-6.08,DECK+.53,-6.52),Vector3(.61,1.06,1.58))
	# The two existing skylights are raised above the deck. Keep their glass exposed.
	for z: float in [-1.54,-6.14]:
		var p := Vector3(-3.08,DECK+.23,z)
		for s: int in [-1,1]:
			b.box(p+Vector3(1.919*s,-.018,0),Vector3(.116,.133,1.594),TIN.darkened(.28))
			b.box(p+Vector3(0,-.015,.741*s),Vector3(3.744,.121,.098),TIN.darkened(.2))
		for j in range(-2,3):
			b.box(p+Vector3(j*.621,.013,0),Vector3(.037,.049,1.425),TIN)
		b.box(p,Vector3(3.76,.031,.04),TIN)
		lot._solid(p-UP*.111,Vector3(3.92,.239,1.57))
	for pos: Vector2 in [Vector2(-5.52,-8.64),Vector2(5.33,-9.16),Vector2(-5.89,-1.49)]:
		_palm(Vector3(pos.x,DECK,pos.y))
	# Leave a clear route from the stair to the bench and around the fountain.
	var plants := [Vector2(-4.32,-9.66),Vector2(-3.55,-9.04),Vector2(-2.96,-9.89),
		Vector2(-1.94,-9.57),Vector2(-.08,-9.96),Vector2(.91,-9.41),Vector2(1.93,-9.85),
		Vector2(3.81,-9.53),Vector2(4.46,-8.85),Vector2(5.98,-7.93),
		Vector2(-.44,-1.54),Vector2(.29,-.98),Vector2(1.26,-1.42),Vector2(2.26,-1.16),
		Vector2(2.98,-1.81),Vector2(4.42,-1.49),Vector2(-6.01,-3.74),Vector2(-5.72,-4.87)]
	for i in plants.size():
		var p: Vector2 = plants[i]
		_flowers(Vector3(p.x,DECK,p.y),i)
	_trellis(Vector3(1.61,DECK,-.531),Vector3.RIGHT)
	_trellis(Vector3(-6.504,DECK,-4.14),Vector3.BACK)


func _turbine(pipe: Vector3) -> void:
	lot._rod(pipe,pipe+UP*.986,.307,TIN)
	for y: float in [.04,.163,.925]:
		lot._rod(pipe+UP*y,pipe+UP*(y+.051),.352,TIN.darkened(.19))
	var hub := pipe+UP*1.299
	# Bent vanes sweep around the mushroom. The narrow seams follow the profile.
	for i in 18:
		for j in 6:
			var a := TAU*i/18.
			var p := _rib(hub,a,j)
			var q := _rib(hub,a+.319,j)
			var u := _rib(hub,a+.319,j+1)
			var v := _rib(hub,a,j+1)
			b.face(p,q,u,TIN.lightened(.061*j),v)
			b.face(q,_rib(hub,a+TAU/18.,j),_rib(hub,a+TAU/18.,j+1),INK,u)
	lot._rod(hub+UP*.349,hub+UP*.402,.263,TIN.lightened(.33),.77,18)
	lot._solid(pipe+UP*.816,Vector3(.845,1.632,.845))


func _rib(center: Vector3,a: float,j: int) -> Vector3:
	var angle := (j-3)*.361
	return center+Vector3.BACK.rotated(UP,a+j*.087)*(.503*cos(angle))+UP*(.407*sin(angle))


func _leaf(root: Vector3,u: Vector3,length: float,width: float,lift: float,fall: float,color: Color) -> void:
	var n := u.cross(UP)*width
	var bend := root+u*length*.46+UP*lift
	var tip := root+u*length+UP*(lift-fall)
	var ridge := bend+UP*width*.26
	for s: int in [-1,1]:
		var edge := bend+n*s
		var shade := color if s>0 else color.darkened(.19)
		b.face(root,ridge,edge,shade)
		b.face(root,edge,ridge,shade)
		b.face(ridge,tip,edge,shade)
		b.face(ridge,edge,tip,shade)


func _tuft(root: Vector3,seed: int,size: float) -> void:
	for i in 15:
		var u := Vector3.BACK.rotated(UP,i*2.4+seed)
		var color := GREEN.lightened(.043*((i+seed)%5))
		if seed%3 == 1 and i>6:
			color = Color("cb2349").lerp(Color("ff6547"),sin(i)*.36+.4)
		var t := i/15.
		_leaf(root,u,size*(.81-.42*t),size*(.12+.083*sin(3*t)),size*(.18+.75*t),size*(.48-.56*t),color)


func _trellis(p: Vector3,axis: Vector3) -> void:
	var across := Vector3(absf(axis.x),0,absf(axis.z))
	for j in range(-3,4):
		b.box(p+axis*(j*.437)+UP*1.082,Vector3(.061,2.164,.061),BARK)
	for j in 5:
		b.box(p+UP*(.778+.334*j),across*2.792+Vector3(.072,.057,.072),Color("bc7954"))
	lot._solid(p+UP*1.081,across*2.637+Vector3(.076,2.162,.076))
	for i in 10:
		var root := p+axis*(i*.282-1.274)+UP*2.123
		var out := UP.cross(axis)
		var count := 4+(i*7)%6
		for j in count:
			var tip := root+out*(.086 if j==0 else .012)-UP*.137+axis*(.051*sin(i+j))
			lot._rod(root,tip,.013,GREEN,.89,4)
			_leaf(tip,(out+axis*(1.8 if j%2 else -1.8)).normalized(),.247,.091,.039,.117,GREEN.lightened(.044*(j%5)))
			if j==count-2 and i%2:
				_bloom(tip+out*.064,out,PINK if i%3 else CREAM,.122)
			root=tip


func _bloom(h: Vector3,out: Vector3,color: Color,size: float) -> void:
	for k in 7:
		var u := UP.rotated(out,k*TAU/7.)
		var n := out.cross(u)*.224*size
		var mid := h+u*size*.623
		var tip := h+u*size-out*.041
		trim.face(h,mid-n,tip,color,mid+n)
		trim.face(h,mid+n,tip,color,mid-n)
	lot._bud(h,Vector3(.054,.054,.054),Color("ffb927"),6)


func _palm(a: Vector3) -> void:
	b.made = MADE_PALM
	lot._rod(a,a+UP*.65,.35,BARK,1.53)
	lot._rod(a+UP*.6,a+UP*.69,.55,Color("b85539"))
	lot._solid(a+UP*.54,Vector3(.91,1.08,.91))
	_tuft(a+UP*.684,4,.938)
	var top := a+Vector3(.61*sin(a.z*2.1),3.296+.334*cos(a.x+a.z),-.367)
	lot._rod(a+UP*.67,top,.185,Color("ae6a61"),.62)
	for i in 13:
		var u := Vector3.RIGHT.rotated(UP,i*2.4)
		var n := u.cross(UP)
		var tint := GREEN.lightened(.066*(i%4))
		var p := top
		for j in 7:
			var t := (j+1)/7.
			var q := top + u*(1.91*t) + UP*(sin(t*PI)*.52-t*t*(.361+i%3*.437))
			lot._rod(p,q,.035,tint,.68,5)
			for side: int in [-1,1]:
				var tip := q + (.58-.21*t)*n*side + u*.28-UP*.313
				var edge := tip-u*.163-UP*.086
				b.face(p,q,tip,tint,edge)
				b.face(edge,tip,q,tint.darkened(.19),p)
			p=q
	b.made = MADE_DECK


func _flowers(a: Vector3, i: int) -> void:
	var height := .416+.097*sin(i*1.68)
	var pot := BARK.lerp(Color("cf5a37"),.24*(i%5))
	var rim := a+UP*height
	b.made = {pot: "clay", Color("492237"): "soil"}
	lot._rod(a,rim,.228,pot,1.454)
	lot._rod(rim-UP*.035,rim+UP*.042,.35,pot.lightened(.175))
	lot._rod(rim+UP*.039,rim+UP*.051,.299,Color("492237"))
	b.made = MADE_DECK
	lot._solid(a+UP*height*.5,Vector3(.612,height,.612))
	_tuft(rim+UP*.052,i,.653+.172*cos(i))
	if i%3 == 1:
		return
	for j in 4:
		var u := Vector3.RIGHT.rotated(UP, j*2.4+i)
		var h := rim+u*.298+UP*(.789+.186*sin(i+j))
		lot._rod(rim,h,.016,GREEN,.853,5)
		_bloom(h,Vector3.BACK.rotated(UP,.6*sin(j)+(.0 if a.z < -5 else PI)),
				[PINK,CREAM,Color("ffb428"),Color("ef432b")][i%4],.181)


func _yard() -> void:
	# Self-contained delivery bays outside the front glazing, drains and parking stops.
	for side: int in [-1,1]:
		var x := 8.07*side
		var p := Vector3(x,0,-.293)
		lot._box(p+Vector3(0,.008,-1.907),Vector3(1.874,.016,3.919),Color("827f82"))
		for post in [-1,1]:
			lot._rod(p+Vector3(post*.894,0,0),p+Vector3(post*.894,1.787,0),.048,TIN)
		for y: float in [.097,1.712]:
			b.box(p+UP*y,Vector3(1.773,.056,.067),TIN)
		lot._solid(p+UP*.858,Vector3(1.885,1.716,.078))
		lot._rod(p+Vector3(.894*side,0,-3.758),p+Vector3(.894*side,1.761,-3.758),.045,TIN)
		lot._solid(p+Vector3(.894*side,.857,-1.877),Vector3(.092,1.714,3.763))
		for y: float in [.093,.879,1.704]:
			b.box(p+Vector3(.894*side,y,-1.879),Vector3(.056,.047,3.764),TIN)
		for i in 11:
			b.box(p+Vector3(.894*side,.9,-.313*(1+i)),Vector3(.02,1.611,.019),TIN)
		if side>0:
			b.box(p+UP*.901,Vector3(1.729,1.583,.051),TIN)
		for s: int in [-1,1]:
			lot._rod(p+Vector3(.857*s,.111,.042),p+Vector3(-.857*s,1.696,.042),.021,INK,1.,5)
			if side<0:
				for i in range(-7,8):
					var offset := i*.212
					var foot := maxf(-.79,offset-.86)
					var head := minf(.79,offset+.86)
					lot._rod(p+Vector3((foot-offset)*s,.9+foot,.011*s),
							p+Vector3((head-offset)*s,.9+head,.011*s),.007,TIN,1.,4)
		var bin_pos := p+Vector3(.26*side,.016,-1.292)
		lot._rod(bin_pos,bin_pos+UP*.878,.317,Color("35584d"),1.168,24)
		lot._rod(bin_pos+UP*.87,bin_pos+UP*.967,.395,Color("233448"),.89,24)
		b.box(bin_pos+UP*.991,Vector3(.27,.063,.099),TIN)
		lot._solid(bin_pos+UP*.49,Vector3(.714,.98,.714))
	for i in 3:
		var p := Vector3(-7.364-(i%2)*.536,.005+.361*floorf(i*.5),.452)
		_crate(p)
	lot._solid(Vector3(-7.364,.377,.452),Vector3(.504,.741,.468))
	lot._solid(Vector3(-7.9,.194,.452),Vector3(.506,.371,.468))


func _crate(p: Vector3) -> void:
	var blue := Color("343792")
	b.box(p+UP*.023,Vector3(.496,.046,.467),blue)
	for s: int in [-1,1]:
		for t: int in [-1,1]:
			b.box(p+Vector3(.226*s,.179,.207*t),Vector3(.043,.354,.052),blue)
		for y: float in [.111,.231,.327]:
			b.box(p+Vector3(0,y,.223*s),Vector3(.498,.063,.035),blue.lightened(.114))
			b.box(p+Vector3(.234*s,y,0),Vector3(.039,.068,.439),blue)
		for i in range(-2,3):
			trim.box(p+Vector3(i*.079,.177,.214*s),Vector3(.025,.318,.026),blue)
			trim.box(p+Vector3(.232*s,.178,i*.072),Vector3(.026,.319,.023),blue)


func _drive_in() -> void:
	# The marquee and screen sit at opposite ends of a fenced, stepped parking field.
	lot._box(Vector3(-2,5.69,-39),Vector3(17,9.38,.34),INK)
	b.panel(-2,5.69,-38.809,16.56,8.98,Color("ebdfda"))
	for side: int in [-1,1]:
		lot._box(Vector3(-2+side*6.1,2.9,-39.33),Vector3(.46,5.8,.46),TIN)
		lot._box(Vector3(9+side*2.47,3.48,-17.9),Vector3(.32,6.96,.32),TIN)
		lot._box(Vector3(12.4*side,.76,-26.4),Vector3(.16,1.52,23),Color("748999"))
		for i in 24:
			b.box(Vector3(12.4*side,.82,-37.56+i*.97),Vector3(.192,1.64,.075),TIN)
	b.box(Vector3(9,7.62,-17.91),Vector3(8.7,3.32,.42),Color("ae3826"))
	b.panel(9,7.62,-17.69,8.06,2.71,CREAM)
	for i in 3:
		trim.lettering(["SPRINGFIELD DRIVE IN","I SPIT ON YOUR GRAVE","I THUMB THROUGH YOUR MAGAZINES"][i],
				Vector3(9,8.42-i*.8,-17.67),7.56,.47,INK)
	for i in 21:
		for s: int in [-1,1]:
			lot._bud(Vector3(5+i*.4,7.62+s*1.51,-17.68),Vector3(.066,.066,.066),CREAM,6)
	b.box(Vector3(0,.008,-26.46),Vector3(24.48,.014,22.7),Color("715e54"))
	for i in 3:
		for j in 7:
			var p := Vector3(-9.3+j*3.1,0,-32+i*5.6)
			lot._rod(p,p+UP*1.08,.04,TIN)
			lot._box(p+UP,Vector3(.33,.3,.17),INK)
			b.box(p+Vector3(0,.022,2.4),Vector3(.069,.012,4.43),Color("d0b789"))
