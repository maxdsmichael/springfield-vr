extends RefCounted
## Place the casting relative to the stone plinth.
const Batch = preload("res://town/exteriors/batch.gd")
const INK := Color("392d2b")
const DARK := Color("564032")
const BRONZE := Color("996839")
const LIGHT := Color("bf9054")
const COAT := Color("88603a")
const PATINA := Color("5d7459")
const FUR := Color("6c5138")

var _b: Batch


func cast(batch: Batch, height: float) -> void:
	_b = batch
	var saved := _b.frame
	_b.frame = saved.translated_local(Vector3(0,height,0))
	_bear()
	_founder()
	_b.frame = saved
	_b = null


func _ball(p: Vector3, r: Vector3, tint: Color, n := 12, bands := 8) -> void:
	for j in bands:
		var lo := PI*(float(j)/bands-.5)
		var hi := PI*(float(j+1)/bands-.5)
		var a := p+r*Vector3(cos(lo),sin(lo),0)
		var b := p+r*Vector3(cos(hi),sin(hi),0)
		for i in range(1,n+1):
			var t := TAU*i/n
			var c := p+r*Vector3(cos(hi)*cos(t),sin(hi),cos(hi)*sin(t))
			var d := p+r*Vector3(cos(lo)*cos(t),sin(lo),cos(lo)*sin(t))
			if j==0:
				_b.face(p-Vector3.UP*r.y,b,c,tint)
			elif j==bands-1:
				_b.face(a,p+Vector3.UP*r.y,d,tint)
			else:
				_b.face(a,b,c,tint,d)
			a = d
			b = c


func _stem(a: Vector3, b: Vector3, r: float, top: float, tint: Color, count := 12) -> void:
	var axis := a.direction_to(b)
	var right := axis.cross(Vector3.BACK if absf(axis.z)<.95 else Vector3.RIGHT).normalized()
	var u := right
	for i in range(1,count+1):
		var v := right.rotated(axis,TAU*i/count)
		_b.face(a+u*r,a+v*r,b+v*top,tint,b+u*top)
		_b.face(a,a+v*r,a+u*r,tint)
		_b.face(b,b+u*top,b+v*top,tint)
		u = v


func _bear() -> void:
	# The haunches turn back towards the planted boot. The head and one
	# forepaw rest over the front corner, seen in profile from the east path.
	_ball(Vector3(.542,.495,.289),Vector3(.741,.593,.674),FUR,18,12)
	_ball(Vector3(.029,.39,.466),Vector3(.685,.453,.481),COAT,18,10)
	_ball(Vector3(.829,.36,.635),Vector3(.42,.343,.377),FUR)
	_ball(Vector3(-.481,.305,.687),Vector3(.555,.358,.421),COAT,18,10)
	_ball(Vector3(-.899,.188,.836),Vector3(.353,.195,.263),BRONZE)
	_ball(Vector3(-1.211,.231,.884),Vector3(.103,.101,.164),INK)
	_ball(Vector3(-.417,.488,1.012),Vector3(.125,.128,.071),FUR)
	_ball(Vector3(-.423,.486,1.073),Vector3(.074,.072,.032),DARK)
	_stem(Vector3(-.894,.344,.986),Vector3(-.712,.321,1.067),.019,.022,INK,7)
	_stem(Vector3(-1.186,.132,1.013),Vector3(-.84,.156,1.083),.011,.018,DARK,7)
	for i in 3:
		var p := Vector3(.393+i*.104,.102,1.012)
		_ball(p,Vector3(.079,.089,.154),BRONZE)
		_stem(p+Vector3.BACK*.13,p+Vector3(.0,-.045,.206),.033,.004,LIGHT,7)
	_ball(Vector3(.624,.168,.897),Vector3(.371,.194,.232),FUR)


func _founder() -> void:
	# Lean onto the rear leg, with the other knee brought forward.
	_boot(Vector3(.349,.035,-.492),.22)
	_boot(Vector3(-.532,.631,.582),-.35)
	_stem(Vector3(.339,.345,-.478),Vector3(.424,1.339,-.233),.204,.255,DARK)
	_stem(Vector3(.424,1.241,-.22),Vector3(.268,1.879,-.126),.249,.331,COAT)
	_stem(Vector3(-.515,.929,.555),Vector3(-.58,1.643,.514),.196,.249,DARK)
	_ball(Vector3(-.569,1.688,.491),Vector3(.276,.293,.292),COAT)
	_stem(Vector3(-.572,1.706,.475),Vector3(-.177,1.873,-.105),.28,.338,COAT)
	_ball(Vector3(0,1.904,-.113),Vector3(.594,.413,.414),COAT)
	_stem(Vector3(0,1.967,-.1),Vector3(0,2.177,-.1),.573,.568,DARK,18)
	_stem(Vector3(0,2.112,-.095),Vector3(0,2.877,-.059),.554,.619,BRONZE,20)
	_ball(Vector3(0,2.981,-.059),Vector3(.722,.442,.649),BRONZE,20,12)
	_stem(Vector3(0,3.17,-.052),Vector3(0,3.54,-.026),.322,.306,COAT)
	_arm(Vector3(-.525,3.052,-.055), Vector3(-1.024,3.307,-.025), Vector3(-1.247,4.021,.108))
	_arm(Vector3(.549,3.038,-.07), Vector3(1.021,2.596,-.184), Vector3(.606,2.182,-.308))
	_ball(Vector3(.576,2.116,-.291),Vector3(.19,.212,.169),BRONZE)
	_ball(Vector3(-1.312,4.068,.123),Vector3(.216,.092,.199),LIGHT)
	_ball(Vector3(0,3.786,.031),Vector3(.408,.491,.366),BRONZE,18,12)
	_ball(Vector3(0,4.129,-.04),Vector3(.497,.337,.486),FUR,18,10)
	_ball(Vector3(.009,3.714,.431),Vector3(.134,.134,.156),LIGHT)
	_portrait()
	_coat_detail()
	_palm()


func _boot(foot: Vector3, yaw: float) -> void:
	var saved := _b.frame
	_b.frame = saved*Transform3D(Basis(Vector3.UP,yaw),foot)
	_ball(Vector3(0,.083,.141),Vector3(.224,.136,.416),DARK)
	_ball(Vector3(0,.18,.139),Vector3(.223,.164,.404),COAT)
	_stem(Vector3(0,.154,0),Vector3(0,.452,0),.211,.223,COAT)
	_stem(Vector3(0,.386,0),Vector3(0,.49,0),.252,.245,BRONZE)
	_b.frame = saved


func _arm(shoulder: Vector3, elbow: Vector3, wrist: Vector3) -> void:
	_stem(shoulder,elbow,.311,.233,BRONZE)
	_ball(elbow,Vector3(.237,.243,.232),BRONZE)
	_stem(elbow,wrist,.231,.139,BRONZE)
	var axis := elbow.direction_to(wrist)
	_stem(wrist-axis*.093,wrist+axis*.009,.162,.163,DARK)
	_stem(wrist-axis*.087,wrist-axis*.065,.167,.169,LIGHT)
	for i in 9:
		var t := i/5.0
		var outer := Vector3(signf(elbow.x)*.19,-.131,0)
		var p := shoulder.lerp(elbow,t)+Vector3(0,-.227+.051*t,0)
		if i>4:
			p = elbow.lerp(wrist,(i-5)*.176)+outer*(1-.049*(i-5))
		_stem(p,p+Vector3(.019*sin(i),-.193-.05*cos(i),.02),.048,.014,COAT,7)


func _portrait() -> void:
	# Rounded cheek planes, high brows, inset eyes and a broad drooping
	# moustache. Keep the nose and the cap distinct against the sky.
	_ball(Vector3(0,3.573,.204),Vector3(.339,.262,.247),BRONZE,16,10)
	_ball(Vector3(0,3.502,.328),Vector3(.197,.113,.145),LIGHT,12,8)
	_stem(Vector3(-.119,3.568,.459),Vector3(.104,3.568,.459),.014,.015,DARK,8)
	for s: int in [-1,1]:
		_ball(Vector3(s*.385,3.734,.025),Vector3(.09,.134,.103),BRONZE)
		_ball(Vector3(s*.436,3.74,.074),Vector3(.034,.071,.049),DARK,9,6)
		_ball(Vector3(s*.222,3.726,.292),Vector3(.133,.109,.099),BRONZE)
		_ball(Vector3(s*.146,3.856,.358),Vector3(.136,.11,.062),DARK)
		_ball(Vector3(s*.148,3.853,.385),Vector3(.103,.075,.051),LIGHT)
		_ball(Vector3(s*.127,3.86,.426),Vector3(.033,.044,.018),INK,10,6)
		_stem(Vector3(s*.031,3.946,.397),Vector3(s*.215,3.962,.354),.049,.041,FUR)
		_stem(Vector3(s*.214,3.962,.354),Vector3(s*.305,3.925,.278),.041,.014,FUR)
		var old := Vector3(.011*s,3.686,.469)
		for j in range(1,10):
			var t := float(j)/9
			var at := Vector3(s*(.011+.262*sin(1.96*t)),3.686-.262*t*t,.468-.12*t)
			var r := .081-.041*t*t
			_stem(old,at,r+.004,r,FUR,9)
			_ball(at,Vector3.ONE*r,FUR,8,4)
			old = at
		_ball(Vector3(s*.071,3.702,.547),Vector3(.033,.019,.026),DARK,8,4)
	# Long hair and the knotted cap tail break the outline at the back.
	for i in 11:
		var angle := (i-5)*.292
		var p := Vector3(.344*sin(angle),3.786,-.314*cos(angle))
		_ball(p,Vector3(.098,.312,.121),FUR,9,6)
	for j in 17:
		var angle := TAU*j/17
		var p := Vector3(.399*sin(angle),4.084+.023*sin(j*1.98),-.041+.407*cos(angle))
		_ball(p,Vector3(.109,.116,.099),COAT if j%3 else FUR,9,5)
	for j in 7:
		var p := Vector3(.111+.104*sin(j*.73),4.028-j*.147,-.44-.059*j)
		_ball(p,Vector3(.164,.227,.161),DARK if j%3==1 else FUR,10,7)


func _coat_detail() -> void:
	# The lacing follows the chest forward over the waist.
	var old := Vector3(0,2.558,.519)
	for i in range(1,8):
		var y := 2.558+.109*i
		var chest := -.059+.649*sqrt(1.0-pow((y-2.981)/.442,2.0))
		var front := maxf(chest,.459+(y-2.112)*.132) if y<2.877 else chest
		var at := Vector3(0,y,front+.002)
		_stem(old,at,.016,.016,DARK,6)
		if i in [3,4]:
			for s: int in [-1,1]:
				_stem(at+Vector3(-.071,.029*s,-.005),at+Vector3(.071,-.029*s,-.005),.014,.014,INK,6)
		old = at
	# Belt and hand-cut buckskin fringe.
	_stem(Vector3(0,2.042,-.098),Vector3(0,2.109,-.098),.592,.586,PATINA,24)
	_b.box(Vector3(0,2.076,.498),Vector3(.212,.132,.046),DARK)
	_b.box(Vector3(0,2.076,.529),Vector3(.173,.094,.033),LIGHT)
	for i in 24:
		var v := Vector3.BACK.rotated(Vector3.UP,i*TAU/24)
		var p := Vector3(0,2.02,-.097)+v*.561
		_stem(p,p+v*.037-Vector3.UP*(.103+.061*absf(sin(i*2.4))),.063,.021,COAT if i%4 else PATINA,7)
	# Gathered trouser cuffs.
	for i in 2:
		var a := Vector3(.342,.562,-.415) if i==0 else Vector3(-.529,1.183,.551)
		var axis := Vector3(.079,1,.253) if i==0 else Vector3(-.066,1,-.057)
		_stem(a,a+axis*.196,.238,.239,COAT)
		_stem(a+axis*.159,a+axis*.212,.239,.261,LIGHT)
	for j in 4:
		var start := Vector3(.49+.057*j,2.14+.052*j,-.377)
		_stem(start,start+Vector3(.032,-.138,-.042),.036,.029,COAT,8)


func _palm() -> void:
	for i in 4:
		var p := Vector3(-1.393,4.072,-.008+i*.078)
		var q := p+Vector3(-.137-.017*sin(i),.053,.013*i-.024)
		var r := q+Vector3(-.062,.095-.012*i,.013*i-.019)
		_stem(p,q,.052,.048,BRONZE,9)
		_ball(q,Vector3.ONE*.048,BRONZE,8,6)
		_stem(q,r,.048,.034,LIGHT,9)
		_ball(r,Vector3.ONE*.035,LIGHT,8,6)
	_stem(Vector3(-1.23,4.091,.231),Vector3(-1.147,4.221,.263),.067,.041,BRONZE)
	_ball(Vector3(-1.147,4.221,.263),Vector3.ONE*.042,LIGHT,8,6)
