extends RefCounted
## Local fittings for the three additional winter portraits. Positions are
## in the creator's frame, with the head origin level with the eyes.
const Pattern := preload("res://character/modelling.gd")
const Fit := preload("res://character/fitting.gd")
const SKIN := Color("ffda21")
const DARK := Color("29151a")
const IVORY := Color("fff2cf")
const HAIR := {"ned":"82422d", "lovejoy":"3b1914", "lenny":"8c5c30"}


func dress(shop: SceneTree, actor: Node3D, who: String) -> void:
	var ned := who == "ned"
	var lenny := who == "lenny"
	var priest := who == "lovejoy"
	actor.apply({"style":"sweep","outfit":"work","palette":"pine","skin":"ffda21",
			"hair":HAIR[who],"build":"classic"},Fit.neutral())
	actor._body.scale = Vector3(1.03,.99,1.05) if ned else (Vector3(.86,1.067,.9) if lenny else Vector3(.94,1,.91))
	actor._head.position = Vector3(0,1.56 if ned else (1.64 if lenny else 1.575),.037 if not lenny else .064)
	actor._paint.set_shader_parameter("sheet",true)
	actor._ink.set_shader_parameter("ink",.00119)
	actor._body.get_node("Neck").scale = Vector3(.9 if lenny else 1.,1.,.93)
	var tint := Color({"ned":"427952","lenny":"456e2a","lovejoy":"f7f2e9"}[who])
	var edge := Color({"ned":"204a39","lenny":"322346","lovejoy":"fff0bc"}[who])
	for arm: MeshInstance3D in actor._sleeves:
		var elbow: MeshInstance3D = arm.get_node("Forearm")
		var hand: MeshInstance3D = elbow.get_node("Hand")
		var side: float = actor._sleeves[arm]
		var r := .096 if priest else (.076 if lenny else .091)
		arm.position.x = (.205 if priest else .19) * side
		arm.rotation.z = side * (.33 if priest else .244)
		arm.mesh = shop._sleeve(-elbow.position.y,r,tint)
		elbow.mesh = shop._sleeve(-hand.position.y,r,tint,edge,1.16 if priest else .87)
		if not priest:
			hand.mesh = shop._mitten(side,edge)
	var coat := Pattern.new()
	if priest:
		_robe(coat)
	else:
		_jacket(coat,tint,edge,lenny)
	actor.coat.mesh = coat.mesh(null)
	actor._trousers.mesh = _legs(Color("8f9499") if lenny else (Color("234a53") if priest else Color("545471")))
	var face := Pattern.new()
	var eyes := Pattern.new()
	var hair := Pattern.new()
	var marks := Pattern.new()
	_portrait(face, eyes, hair, marks, who)
	actor._face.mesh = face.mesh(null)
	actor.hair.mesh = hair.mesh(null)
	actor._eyes.position = Vector3.ZERO
	actor._eyes.mesh = eyes.mesh(null)
	actor._eyes.material_override.set_shader_parameter("sheet",true)
	actor._eyes.material_override.set_shader_parameter("complexion",Vector3(.997,.855,.135))
	actor._smile.position = Vector3.ZERO
	actor._smile.mesh = marks.mesh(null)


func _legs(tint: Color) -> Mesh:
	var p := Pattern.new()
	p.oval(Vector3(0,.721,0),Vector3(.199,.106,.143),tint)
	for s: float in [-1,1]:
		p.frame = Transform3D(Basis(Vector3.UP, s*.19), Vector3(s*.108,0,0))
		p.round_shell([[.089,0,0],[.113,.093,.103],[.155,.09,.103],
				[.34,.088,.1,.018],[.632,.104,.116,0,-s*.006],[.723,.115,.12,0,-s*.015],
				[.777,0,0]],tint,18,2)
		p.shell([[.023,.106,.165,.052],[.04,.106,.168,.053],[.048,.104,.166,.052]], Color("3b3037"),20)
		p.round_shell([[.015,0,0],[.021,.104,.163,.054],[.052,.105,.17,.054],
				[.09,.097,.142,.033],[.133,.088,.093],[.145,0,0]],Color("211d27"),20,2)
	return p.mesh(null)


func _jacket(p: RefCounted, green: Color, hem: Color, braces: bool) -> void:
	var front := .188 if braces else .219
	p.round_shell([[.664,0,0],[.668,.207,front-.02,.012],[.73,.217,front-.01,.012],
			[.87,.229,front,.016],[1.07,.226,.173],[1.18,.216,.156],
			[1.253,.178,.124],[1.282,.091,.085],[1.281,0,0]],green,28,3)
	p.shell([[.663,.209,front-.01,.012],[.707,.219,front-.003,.012]],hem)
	p.round_shell([[1.21,.16,.14],[1.247,.158,.141],[1.292,.124,.119],
			[1.323,.117,.112],[1.321,.08,.074]],green.lightened(.08),24,2)
	if braces:
		for s: float in [-1.,1.]:
			var stripes := []
			for row: Array in [[.692,.095,.183],[.864,.101,.197],[1.066,.104,.165],
					[1.173,.12,.134],[1.238,.125,.09],[1.253,.117,.022],[1.246,.12,-.069],
					[1.14,.097,-.158],[.882,.067,-.171],[.692,.064,-.175]]:
				var ring := []
				for i in 12:
					var a := TAU*i/12.
					ring.append(Vector3(s*row[1]+cos(a)*.027,row[0],row[2]+sin(a)*.014))
				stripes.append(ring)
			p.loft(stripes,Color("36215a"),3)
			p.box(Vector3(s*.095,.724,.185),Vector3(.056,.021,.014),Color("a98760"))
	else:
		p.stroke([Vector3(0,.682,.229),Vector3(0,.86,.239),Vector3(0,1.066,.176),
				Vector3(0,1.179,.158),Vector3(0,1.246,.14)],[.003,.004,.004,.004,.003],hem)
		for v: Vector2 in [Vector2(.786,.235),Vector2(.945,.223),Vector2(1.1,.175)]:
			p.oval(Vector3(.014,v.x,v.y),Vector3(.012,.012,.007),IVORY,0,12,7)
		var scarf := Color("bf3348")
		p.stroke([Vector3(.086,1.01,.2),Vector3(.085,1.151,.159),Vector3(.084,1.246,.118),
				Vector3(0,1.285,.111)],[.052,.052,.055,.035],scarf)
		p.oval(Vector3(.086,1.01,.20),Vector3(.052,.014,.052),scarf,0,16,7)
		p.round_shell([[1.22,.113,.137],[1.243,.17,.158],[1.275,.168,.149],
				[1.307,.152,.141],[1.328,.136,.13],[1.314,.08,.09]],scarf)
		p.shell([[1.272,.169,.152],[1.282,.167,.151]],IVORY)


func _robe(p: RefCounted) -> void:
	# The pale facings continue into the collar so the pink shirt and blue
	# tie still show when the warm robe is wrapped around the shoulders.
	p.round_shell([[.335,0,0],[.342,.273,.202],[.41,.276,.205],[.77,.259,.21],
			[.96,.246,.191],[1.14,.221,.162],[1.224,.224,.148],[1.286,.123,.119],
			[1.284,0,0]],Color("f7f2e9"),32)
	var collar := Color("ed8184")
	p.round_shell([[1.069,.018,.016,.174],[1.19,.117,.105,.086],[1.263,.123,.109,.049],
			[1.308,.102,.096,.013],[1.305,0,0]],collar,20)
	p.round_shell([[1.078,0,0,.205],[1.104,.036,.015,.203],[1.204,.018,.014,.193],
			[1.238,.027,.02,.186],[1.26,.012,.014,.164]],Color("52839e"),14,2)
	for s: float in [-1,1]:
		p.stroke([Vector3(s*.016,1.245,.169),Vector3(s*.051,1.216,.186),
				Vector3(s*.09,1.266,.137),Vector3(s*.076,1.309,.081)],
				[.009,.021,.024,.009],collar.lightened(.16),3,10)
		p.stroke([Vector3(s*.019,.348,.205), Vector3(s*.019,.757,.216),
				Vector3(s*.02,.948,.205),Vector3(s*.035,1.065,.2), Vector3(s*.115,1.213,.141),
				Vector3(s*.131,1.263,.036), Vector3(s*.059,1.299,-.086)],
				[.018,.018,.019,.029,.039,.04,.038],Color("fff0bc"),4,12)
		p.stroke([Vector3(s*.038,.349,.206),Vector3(s*.039,.77,.214),Vector3(s*.04,.946,.197),
				Vector3(s*.061,1.056,.202),Vector3(s*.144,1.193,.14)],
				[.002,.002,.002,.002,.001],Color("ae8a61"))


func _portrait(face: RefCounted, eyes: RefCounted, hair: RefCounted, marks: RefCounted, who: String) -> void:
	var ned := who == "ned"
	var lenny := who == "lenny"
	var priest := who == "lovejoy"
	var brown := Color(HAIR[who])
	var r := .06 if ned else (.056 if lenny else .053)
	var at := .112 if ned else .106
	var jaw := .127 if ned else (.086 if lenny else .101)
	var temple := .143 if ned else .126
	face.round_shell([[-.205,0,0,.03],[-.197,.061,.067,.054],[-.173,jaw,.109,.033],
			[-.139,jaw+.003,.136,.013],[-.091,temple-.005,.124],[-.046,temple,.132],
			[.013,temple,.134],[.084,temple-.008,.128,-.011],[.132,.103,.092,-.012],
			[.156,.047,.061,-.009],[.16,0,0]],SKIN,36,3)
	# Projecting upper lip, narrow chin and a cheek crease at the smile.
	if not ned:
		var lip := Color("d6aa6f") if lenny else SKIN
		# The mouth is a seam in the loft. Trace the very same ring with ink
		# so that a smirk can't vanish into the cheek seen in three-quarter.
		var tip := .268 if lenny else .206
		var width := .092 if lenny else .097
		var lower := .137 if lenny else .124
		var rows := [[-.203,0.,0.,.115],[-.194,.038,.045,.119],[-.17,.058,.063,.104],
				[-.156,.076,.069,.101],[-.145,width-.009,.077,.103],
				[-.139,width,(tip-.048)/2.,(tip+.048)/2.],[-.126,width+.003,(tip-.074)/2.,(tip+.04)/2.],
				[-.105,width,.071,lower],[-.071,.075,.058,.115],[-.055,.048,.051,.11],[-.05,0.,0.,.095]]
		var rings := []
		var smirk := []
		var widths := []
		for j in rows.size():
			var row: Array = rows[j]
			var ring := []
			for i in 40:
				var a := TAU*i/40.
				var x: float = -row[1]*sin(a)
				var y: float = row[0]
				var z: float = row[3]+row[2]*cos(a)
				# Lenny's narrow upper lip reaches past his nose. Lovejoy's
				# mouth turns down just at the corners.
				if lenny:
					x *= 1. - .39*smoothstep(.172,tip,z)
				var side := -sin(a)
				var bend := .019*side*side + .007*side if lenny else -.007*side*side
				y += bend * clampf(1.-absf(j-5.)/3.,0.,1.)
				ring.append(Vector3(x,y,z))
			rings.append(ring)
		face.loft(rings, lip, 3)
		for i in range(-9,10):
			var point: Vector3 = rings[5][i]
			smirk.append(point + Vector3(.0011*signf(point.x),-.0011,.0015))
			widths.append(.0031)
		marks.cord(smirk,widths,DARK)
		for s: int in [-1, 1]:
			var end: Vector3 = rings[5][-s*9]
			marks.stroke([end + Vector3(.003*s,.012,.007), end + Vector3(.003*s,0,.001),
					end + Vector3(.001*s,-.009,-.009)], [.001,.003,.001], DARK)
	else:
		marks.stroke([Vector3(-.056,-.152,.137),Vector3(0,-.163,.144),
				Vector3(.058,-.15,.137)],[.002,.003,.002],DARK)
	for s: float in [-1.,1.]:
		var cx := s*(r-.0009)
		var ear := Vector3(s*temple,-.067 if not lenny else -.058,-.004)
		face.oval(ear,Vector3(.033,.041,.027),SKIN,-s*.22)
		marks.stroke([ear + Vector3(-s*.012,-.007,.026),ear + Vector3(0,.011,.029),
				ear + Vector3(s*.013,.006,.024)],[.001,.003,.001],DARK)
		var first: int = eyes._p.size()
		eyes.frame = Transform3D(Basis.IDENTITY,Vector3(cx,0,at))
		eyes.oval(Vector3.ZERO,Vector3.ONE*r,Color(1,1,1,.7),0,32,20)
		for j in range(first, eyes._p.size()):
			eyes._uv[j] = Vector2(.04*s,-.035 if ned else -.146)
		eyes.frame = Transform3D.IDENTITY
		if ned:
			var wire := []
			var widths := []
			for j in 33:
				var a := TAU*j/32.
				wire.append(Vector3(cx*1.095+.064*cos(a),.061*sin(a),.162-.018*s*cos(a)))
				widths.append(.0041)
			marks.cord(wire,widths,Color("4a3332"))
			marks.stroke([Vector3(.129*s,.011,.141), Vector3(.144*s,.005,.053),
					ear+Vector3(s*.001,.032,.004)],[.004,.004,.005],DARK)
			hair.stroke([Vector3(0,-.084,.175),Vector3(.037*s,-.085,.172),
					Vector3(.084*s,-.095,.154),Vector3(.116*s,-.108,.097)],
					[.032,.04,.036,.017],brown,4,16)
			marks.stroke([Vector3(.008*s,-.098,.214),Vector3(.057*s,-.096,.207),
					Vector3(.093*s,-.105,.182)],[.0008,.0017,.0008],brown.darkened(.36))
		else:
			var brow := .048 if lenny else .062
			marks.stroke([Vector3(.009*s,brow,.142),Vector3(.019*s,brow+.019,.137),
					Vector3(.061*s,brow+.029,.127),Vector3(.107*s,brow+.004,.083)],
					[.001,.0035,.0036,.001],DARK,4)
	# The three profiles have very different noses, especially from the side.
	var length := .252 if lenny else (.222 if priest else .211)
	var drop := -.062 if priest else (-.038 if ned else -.047)
	face.stroke([Vector3(0,-.039,.102),Vector3(0,-.034,.149),Vector3(0,drop,length-.028),
			Vector3(0,drop-.001,length-.007),Vector3(0,drop,length)],
			[.028,.035,.031,.019,.001],SKIN,4,18)
	hair.round_shell([[-.111,0,0,-.098],[-.09,.085,.055,-.086],[-.039,temple,.091,-.062],
			[.044,temple+.011,.116,-.047],[.097,temple+.003,.136,-.021],
			[.139,.127,.149,-.014],[.17,.095,.118,-.014],[.182,0,0,-.029]],brown,30,3)
	if lenny:
		for s: float in [-1,1]:
			for i in 3:
				var y := .127-.055*i
				hair.stroke([Vector3(s*.084,y,-.024),Vector3(s*.129,y-.038,-.102),
						Vector3(s*(.15+.005*i),y-.100,-.202+.022*i)],
						[.048,.037,.001],brown,4,12)
		hair.oval(Vector3(.031,.155,.079),Vector3(.094,.066,.085),brown,.28)
		for i in 2:
			var x := .021+.04*i
			marks.stroke([Vector3(x-.021,.21,.124),Vector3(x,.189,.155),
					Vector3(x+.02,.133,.146)],[.001,.003,.001],DARK)
	elif priest:
		hair.oval(Vector3(-.036,.146,.101),Vector3(.147,.051,.096),brown,-.12)
		hair.oval(Vector3(-.113,.16,.126),Vector3(.075,.057,.075),brown,-.11)
		for s: float in [-1.,1.]:
			hair.stroke([Vector3(s*.101,.114,.022),Vector3(s*.111,.04,.039),
					Vector3(s*.125,-.012,.051),Vector3(s*.111,-.044,.071)],
					[.038,.029,.024,.009],brown,3,12)
	else:
		hair.oval(Vector3(-.024,.142,.08),Vector3(.148,.073,.108),brown,-.18)
		hair.oval(Vector3(-.1,.127,.111),Vector3(.066,.061,.072),brown,-.14)
		marks.stroke([Vector3(-.142,.154,.164),Vector3(-.08,.174,.188),
				Vector3(.012,.175,.179),Vector3(.112,.132,.129)],
				[.001,.002,.003,.001],brown.darkened(.44))
