extends Node3D
## Two opening inserts, evaluated at absolute edit time. No physics, timers,
## or camera movement outside the director's shots.
const Batch := preload("res://town/exteriors/batch.gd")
const Signs := preload("res://town/wayfinding/wayfinding.gd")
const SLATE := Color("121416")
const CHALK := Color("fff1cb")
const RED := Color("cb352b")
const INK := Color("2c1b28")
const GOLD := Color("ffbe3d")
const METAL := Color("72758b")
const CLASS := Vector3(-121.4,1.22,-6.42)
## Where the push through the window ends and the lesson begins.
const START := Vector3(-121.5,1.33,-3.95)
const AIM := Vector3(-118.5,.83,-6.42)
const FOV := 40.
const BAY := Vector3(169,-.34,130)

var _school := Node3D.new()
var _plant := Node3D.new()
var _paint := StandardMaterial3D.new()
var _chalk := Node3D.new()
var _eraser := Node3D.new()
var _minute := Node3D.new()
var _hammer := Node3D.new()
var _track := PackedVector3Array()
var _marks: Array[Node3D] = []
var _hood := Node3D.new()
var _alarm := Node3D.new()
var _slide := Node3D.new()
var _ram: Node3D
var _grip := Node3D.new()
var _jaws: Array[Node3D] = []
var _rod := Node3D.new()


func setup(app: Node) -> void:
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_school.position = CLASS
	_plant.position = BAY
	add_child(_school)
	add_child(_plant)
	var school: Dictionary = app.lots[app.index.school]
	_classroom(Vector3(school.rect.position.x, school.floor, school.rect.end.y))
	_station()


func pose(camera: Camera3D, seconds: float) -> void:
	_school.visible = seconds < 22.2
	_plant.visible = not _school.visible
	if _school.visible:
		_class_pose(camera, seconds)
	else:
		_plant_pose(camera, seconds)


func _view(camera: Camera3D, eye: Vector3, focus: Vector3, degrees: float) -> void:
	if camera is XRCamera3D:
		return
	camera.fov = degrees
	camera.global_transform = Transform3D(Basis.looking_at(focus-eye),eye)


func _circle(b: Batch, center: Vector3, radius: float, color: Color, sides := 32) -> void:
	for i in sides:
		var a := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/sides)
		var c := Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+1)/sides)
		b.face(center,center+a*radius,center+c*radius,color)


func _tube(b: Batch, a: Vector3, c: Vector3, r: float, end: float, color: Color, n := 12) -> void:
	var axis := (c-a).normalized()
	var start := axis.cross(Vector3.RIGHT if absf(axis.x)<.94 else Vector3.UP).normalized()
	for i in n:
		var u := start.rotated(axis,TAU*i/n)
		var v := start.rotated(axis,TAU*(i+1)/n)
		b.face(a+u*r,a+v*r,c+v*end,color,c+u*end)
		b.face(a,a+v*r,a+u*r,color)
		b.face(c,c+u*end,c+v*end,color)


func _classroom(origin: Vector3) -> void:
	var b := Batch.new()
	b.box(Vector3(.4,-.12,-.006),Vector3(6.598,1.555,.012),SLATE)
	# Two columns of lines, one sentence to a line, down to the ledge. The
	# short pen strokes are drawn once, with the final word revealed from
	# the same stroke coordinates that guide the moving chalk.
	for col in 2:
		for row in 9:
			_write(b,"I WILL NOT LEAN ON VR TABLES.",-2.52+col*3.17,.555-row*.158,
					22 if col==1 and row==8 else -1)
		b.panel(-2.68+col*3.17,-.09,.007,.012,1.36,CHALK)
	for x: float in [2.196,2.737,2.902]:
		_tube(b,Vector3(x,-.884,.045),Vector3(x+.092,-.884,.062),.011,.011,CHALK,8)
	# Cover the clock on the yard side so its minute hand can reach the hour.
	var side := Basis(Vector3.UP,-PI*.5)
	var clock := Vector3.ZERO
	b.frame = Transform3D(side,Vector3(4.348,.69,.70))
	_tube(b,clock-Vector3.BACK*.03,clock+Vector3.BACK*.014,.262,.262,INK,48)
	_circle(b,clock+Vector3.BACK*.018,.254,RED,48)
	_circle(b,clock+Vector3.BACK*.022,.212,Color("ffd289"),48)
	for i in 12:
		var at := Vector3.UP.rotated(Vector3.FORWARD,TAU*i/12)
		b.lettering(str(12 if i==0 else i),clock+at*.172+Vector3.BACK*.026,.066,.046,INK)
	b.box(clock+Vector3(.055,0,.032),Vector3(.134,.024,.009),INK)
	_circle(b,clock+Vector3.BACK*.052,.024,RED,16)
	_school.add_child(_minute)
	_minute.transform = b.frame*Transform3D(Basis.IDENTITY,Vector3.BACK*.043)
	var hand := Batch.new()
	hand.box(Vector3(0,.071,0),Vector3(.017,.166,.009),INK)
	hand.bake(_minute,"Minute",_paint,0)
	# The gong stays in the school when the film ends. Only its striker moves.
	var bell := origin + Vector3(Signs.BELL.x, Signs.BELL.z, -Signs.BELL.y)
	_school.add_child(_hammer)
	_hammer.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), bell - CLASS)
	_hammer.translate_object_local(Vector3(.277,-.141,.124))
	var striker := Batch.new()
	striker.box(Vector3(0,.105,0),Vector3(.024,.221,.02),METAL)
	_circle(striker,Vector3(0,.216,.016),.049,INK,12)
	striker.bake(_hammer,"Bell striker",_paint,0)
	b.frame = Transform3D.IDENTITY
	b.bake(_school,"Detention",_paint,0)
	_school.add_child(_chalk)
	var stick := Batch.new()
	_tube(stick,Vector3.ZERO,Vector3(.027,.073,.154),.014,.019,CHALK)
	_tube(stick,Vector3(.023,.063,.133),Vector3(.027,.073,.155),.019,.02,Color("d4d2cc"))
	stick.bake(_chalk,"Chalk",_paint,0)
	_school.add_child(_eraser)
	var felt := Batch.new()
	felt.box(Vector3(0,.024,0),Vector3(.219,.048,.075),Color("442f37"))
	felt.box(Vector3(0,.064,0),Vector3(.223,.032,.08),Color("d59548"))
	felt.bake(_eraser,"Felt",_paint,0)


# Five by five pen grid, A at top left, Y at lower right. Each space
# separates pen lifts inside one letter. Small baseline shifts break the rows up.
const LETTERS := {
	"I":"AE CW UY", "W":"AUMYE", "L":"AUY", "N":"UAYE",
	"O":"BDJTXVPFB", "T":"AE CW", "E":"EAUY KO", "A":"UCY LN",
	"V":"AWE", "R":"UADJNK MY", "B":"UADJNK NTXU", "S":"EBFLOTXU",
	".":"RW"
}


func _write(board: Batch, text: String, x: float, y: float, animate: int) -> void:
	for i in text.length():
		if text[i] == " ":
			continue
		var strokes: String = LETTERS[text[i]]
		var last := Vector3.ZERO
		var lift := true
		for j in strokes.length():
			if strokes[j] == " ":
				lift = true
				continue
			var id := strokes.unicode_at(j)-65
			var row := floorf(id*.2)
			var point := Vector3(x+i*.1+(id%5)*.0168-row*.002,
					y+(.5-row*.25)*.106+.006*sin(i*1.7+x+y*4),.007)
			if not lift:
				var step := point-last
				var pose3 := Transform3D(Basis(Vector3.BACK,atan2(step.y,step.x)),last)
				var length := step.length()
				if animate>=0 and i>=animate:
					var mark := Node3D.new()
					_school.add_child(mark)
					mark.transform = pose3
					_track.append(last)
					_track.append(point)
					_marks.append(mark)
					var stroke := Batch.new()
					stroke.panel(length*.5,0,0,length+.004,.0095,CHALK)
					stroke.bake(mark,"Stroke",_paint,0)
				else:
					board.frame = pose3
					board.panel(length*.5,0,0,length+.004,.0095,CHALK)
			last = point
			lift = false
	board.frame = Transform3D.IDENTITY


func _class_pose(camera: Camera3D, seconds: float) -> void:
	# Pull back from the last word to see the hall bell and the clock
	# on opposite sides of the board before the chalk drops.
	var slide := smoothstep(16.08,17.42,seconds)
	var eye := START.lerp(Vector3(-121.38,1.40,2.3),slide)
	var focus := AIM.lerp(Vector3(-121.4,1.16,-6.4),slide)
	_view(camera,eye,focus,lerpf(FOV,53.,slide))
	var progress := clampf((seconds-15.055)/.98,0,1)*_marks.size()
	for i in _marks.size():
		_marks[i].visible = progress>i
		_marks[i].scale.x = clampf(progress-i,.002,1)
	var index := mini(int(progress),_marks.size()-1)
	var tip := _track[index*2].lerp(_track[index*2+1], progress-index)
	var ring := maxf(0,seconds-17.33)
	_minute.rotation.z = .105*(1-smoothstep(17.19,17.33,seconds))
	_hammer.rotation.z = .08 if ring == 0 else .32+.299*cos(ring*49.)
	_hammer.rotation.z *= 1.-smoothstep(21.42,21.8,seconds)
	var fall := smoothstep(17.33,17.53,seconds)
	_chalk.position = tip.lerp(Vector3(3.447,-.821,.056),fall*fall)
	var hop := clampf((seconds-17.525)/.406,0,1)
	_eraser.position = Vector3(3.416+.073*hop,-.90+.138*4*hop*(1-hop),.047)
	_eraser.rotation.z = -.43*sin(hop*TAU)
	if seconds>17.53:
		var u := clampf((seconds-17.53)/.954,0,1)
		_chalk.position = Vector3(3.447,-.821,.056).lerp(Vector3(4.04,-1.14,.32),u)
		_chalk.position.y += 3.38*u*(1-u)
		_chalk.position.z += .386*sin(PI*u)
		_chalk.rotation = Vector3(PI*3*u,0,TAU*2*u)
	else:
		_chalk.rotation = Vector3(0,0,-.38+.28*sin(progress*.84))


func _station() -> void:
	for piece: Node3D in [_hood,_grip,_slide,_rod]:
		_plant.add_child(piece)
	var b := Batch.new()
	# A bridge spans the existing console without replacing its controls.
	for side: float in [-1,1]:
		var x := side*1.58
		b.box(Vector3(x,1.448,-.374),Vector3(.138,2.896,.163),INK)
		b.box(Vector3(x,1.446,-.274),Vector3(.079,2.788,.048),GOLD)
		b.box(Vector3(x,.255,-.36),Vector3(.36,.506,.316),METAL)
		for j in 6:
			b.box(Vector3(x,.612+j*.318,-.239),Vector3(.123,.083,.023),INK)
	b.box(Vector3(0,2.885,-.392),Vector3(3.65,.303,.279),INK)
	b.box(Vector3(0,2.90,-.233),Vector3(3.55,.119,.045),METAL)
	b.box(Vector3(-.567,2.343,-.671),Vector3(2.296,.501,.089),INK)
	b.panel(-.567,2.343,-.617,2.236,.443,Color("ffe5b8"))
	b.lettering("CAUTION",Vector3(-.606,2.343,-.599),1.331,.312,Color("ad281d"))
	# Trefoil and the paired status lamps flank the lettering.
	var center := Vector3(-1.467,2.343,-.601)
	for i in 3:
		for j in 8:
			var a := Vector3.UP.rotated(Vector3.BACK,(i*2+.125*j-.5)*PI/3)
			var c := a.rotated(Vector3.BACK,PI/24)
			b.face(center+a*.069,center+a*.173,center+c*.173,Color("cd5b26"),center+c*.069)
	_circle(b,center,.042,INK,16)
	for i in 2:
		var lamp := Vector3(.324,2.443-i*.2,-.601)
		_circle(b,lamp,.089,INK,20)
		_circle(b,lamp+Vector3.BACK*.009,.066,RED if i else Color("41b679"),20)
	for x: float in [-1.33,.212]:
		b.box(Vector3(x,2.671,-.667),Vector3(.046,.211,.047),METAL)
	_plant.add_child(_alarm)
	var signal_lamp := Batch.new()
	_circle(signal_lamp,Vector3(.324,2.243,-.586),.077,Color("ff8340"))
	_circle(signal_lamp,Vector3(.324,2.243,-.581),.049,Color("ffff99"))
	signal_lamp.bake(_alarm,"Whistle light",_paint,0)
	# The red tray is open at the top. The rod can fall below its lip.
	b.box(Vector3(-.41,.703,-.033),Vector3(1.065,.654,.414),RED)
	b.box(Vector3(-.41,.978,-.038),Vector3(1.325,.18,.654),INK)
	b.box(Vector3(-.41,1.087,-.038),Vector3(1.316,.038,.641),Color("561f2a"))
	for side: float in [-1,1]:
		b.box(Vector3(-.41,1.096,-.038+.339*side),Vector3(1.49,.184,.078),RED)
		b.box(Vector3(-.41+.696*side,1.096,-.038),Vector3(.091,.184,.60),Color("a72127"))
	b.box(Vector3(-.41,1.174,.311),Vector3(1.497,.033,.079),Color("fd673f"))
	b.lettering("7G",Vector3(-.406,.811,.197),.351,.193,CHALK)
	b.bake(_plant,"Safety station",_paint,0)
	var mask := Batch.new()
	mask.box(Vector3.ZERO,Vector3(.852,.666,.209),Color("e8a939"))
	mask.box(Vector3(0,.012,.119),Vector3(.736,.521,.107),INK)
	mask.box(Vector3(0,.012,.18),Vector3(.695,.471,.032),METAL)
	mask.panel(0,.012,.203,.619,.408,Color("b6c7ea"))
	for x: float in [-.222,-.177,.116]:
		var p := Vector3(x-.068,-.146,.212)
		var d := Vector3(.251,.312,0)
		var w := Vector3.RIGHT*.012
		mask.face(p,p+w,p+w+d,Color("63799f"),p+d)
	for x: float in [-.381,.381]:
		_circle(mask,Vector3(x,0,.111),.019,INK,12)
		mask.box(Vector3(x,.486,-.041),Vector3(.048,.371,.078),METAL)
	mask.bake(_hood,"Face shield",_paint,0)
	var trolley := Batch.new()
	trolley.box(Vector3.ZERO,Vector3(.49,.31,.254),GOLD)
	trolley.box(Vector3(0,.014,.129),Vector3(.371,.185,.039),RED)
	for x: float in [-.139,.139]:
		_circle(trolley,Vector3(x,.014,.154),.047,INK,16)
	trolley.box(Vector3(0,-.148,-.048),Vector3(.188,.126,.161),METAL)
	trolley.bake(_slide,"Carriage",_paint,0)
	# A telescoping shaft extends from the line of travel to the fork pivot.
	var ram := Batch.new()
	ram.box(Vector3(0,-.5,0),Vector3(.119,1,.122),Color("c8cad8"))
	ram.bake(_slide,"Ram",_paint,0)
	_ram = _slide.get_child(-1) as Node3D
	var pivot := Batch.new()
	_tube(pivot,Vector3(0,0,-.309),Vector3(0,0,-.105),.124,.124,INK,20)
	_circle(pivot,Vector3(0,0,-.101),.098,GOLD,20)
	_circle(pivot,Vector3(0,0,-.097),.043,RED,16)
	pivot.bake(_grip,"Swivel",_paint,0)
	for side: float in [-1,1]:
		var jaw := Node3D.new()
		_grip.add_child(jaw)
		_jaws.append(jaw)
		var fork := Batch.new()
		var a := Vector3(side*.037,0,-.166)
		var c := Vector3(side*.288,.076,-.128)
		var d := Vector3(side*.246,.013,.034)
		var tip := Vector3(side*.107,.009,.031)
		_tube(fork,a,c,.056,.045,RED)
		_tube(fork,c,d,.045,.052,Color("ef6b29"))
		_tube(fork,d,tip,.047,.037,RED)
		fork.box(tip,Vector3(.054,.14,.141),INK)
		fork.box(tip+Vector3.BACK*.079,Vector3(.047,.092,.016),GOLD)
		fork.bake(jaw,"Tongs",_paint,0)
	var tube := Batch.new()
	var neon := Color("b6ff2e")
	_tube(tube,Vector3.DOWN*.192,Vector3.UP*.192,.079,.079,neon,24)
	for s: float in [-1,1]:
		_tube(tube,Vector3.UP*.191*s,Vector3.UP*.229*s,.079,.049,neon,24)
		_tube(tube,Vector3.UP*.228*s,Vector3.UP*.237*s,.049,.011,neon,24)
	tube.box(Vector3(-.025,0,.076),Vector3(.025,.368,.009),CHALK)
	tube.bake(_rod,"Luminous green",_paint,0)
	# Transparent, double-ended sheaths keep the glow attached to the
	# spinning prop even when the camera looks nearly down its axis.
	var halo := _paint.duplicate() as StandardMaterial3D
	halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.albedo_color = Color(1,1,1,.156)
	var haze := Batch.new()
	for i in 4:
		var r := .093 + i*.015
		var up := Vector3.UP*(.238+i*.011)
		_tube(haze,-up,up,r,r,Color("45ff08"),20)
	haze.bake(_rod,"Glow",halo,0)


func _plant_pose(camera: Camera3D, seconds: float) -> void:
	var pull := smoothstep(22.43,23.34,seconds)
	var eye := BAY + Vector3(-.097,1.663,1.533).lerp(Vector3(.068,1.414,2.405),pull)
	var focus := BAY + Vector3(0,1.608,.518).lerp(Vector3(-.124,1.689,-.162),pull)
	_view(camera,eye,focus,lerpf(39,52,pull))
	_hood.position = Vector3(0,1.616+2.253*smoothstep(22.55,23.15,seconds),.481)
	var lift := smoothstep(22.76,23.45,seconds)
	# The long whistle ends with the short metallic release.
	_alarm.visible = seconds >= 24.08 and seconds < 25.65
	var sweep := smoothstep(24.08,25.30,seconds)
	var recoil := smoothstep(25.68,26.19,seconds)
	var toss := smoothstep(25.37,25.71,seconds)
	var x := .647*lift-.992*sweep-.213*toss+.886*recoil
	var y := 1.576+.324*lift+.139*sin(sweep*PI)-.248*toss+.778*recoil
	_slide.position = Vector3(x,2.89,-.224)
	_ram.scale.y = 2.89-y
	_grip.position = Vector3(x,y,0)
	var roll := .68*lift+.831*sweep-.387*toss
	_grip.rotation.z = roll
	var release := smoothstep(25.48,25.67,seconds)
	for i in 2:
		_jaws[i].rotation.y = (i*2-1)*.851*release
	if seconds < 25.59:
		_rod.position = _grip.position
		_rod.rotation.z = roll
	else:
		# Release on the downbeat. Use a constant-gravity arc and let the
		# spent rod bounce once onto its side in the open receptacle.
		var t := seconds-25.59
		var time := minf(t,1.068)
		_rod.rotation.z = 1.132 + (2.5*PI-1.132)*time/1.068
		var height := 1.66 + 4.82*time - 4.91*time*time
		var end := 1.185+.158*absf(cos(_rod.rotation.z))
		if t >= 1.068:
			var bounce := clampf((t-1.068)/.21,0,1)
			height = 1.185+.284*bounce*(1-bounce)
		_rod.position = Vector3(-.553+.289*time,maxf(end,height),0)
