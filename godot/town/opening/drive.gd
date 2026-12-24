# Two picture cars for the opening. No controllers, physics bodies or runtime simulation.
extends Node3D

class PictureCar extends "res://town/vehicle/coachwork.gd":
	var body := Node3D.new()
	var toy: Node3D
	var door := Node3D.new()
	var paint: String
	var seam: String
	var _when := 0.0
	var _where := Vector3.ZERO

	func assemble(parent: Node3D, wagon: bool) -> void:
		body.name = "Estate" if wagon else "Saloon"
		parent.add_child(body)
		paint = "f34421" if wagon else "ef81b6"
		seam = "9e2924" if wagon else "983766"
		_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		finishes()
		_material.set_shader_parameter("cabin_end", 2.0 if wagon else 1.5)
		_bodywork(wagon)
		_finish(body, "Panels", _material)
		# Keep the bodywork lit by the street but fill the dark cabin for the
		# wheel close-ups. Reuse the same finish on seats, controls and booster.
		var paintwork := _material
		_material = paintwork.duplicate()
		_material.set_shader_parameter("fill", 1.0)
		_cabin()
		if wagon:
			_booster()
		_finish(body, "Upholstery", _material)
		_controls(body)
		steering.position = Vector3(-.4, 1.055, -.35)
		if wagon:
			_little_wheel()
		_material = paintwork
		for z: float in [-1.39, 1.39]:
			for side: int in [-1, 1]:
				_wheel(body, side, z)
		var glass := StandardMaterial3D.new()
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color = Color(.46, .73, .92, .042)
		_box(0, 1.162, -.79, 1.56, .719, .005, BLUE, .68)
		if wagon:
			_box(0, 1.17, 2.018, 1.55, .55, .005, BLUE, -.12)
		else:
			_box(0, 1.16, 1.31, 1.56, .7, .005, BLUE, -.68)
		for s: int in [-1, 1]:
			_box(s*.81, 1.16, .661, .004, .55, .823, BLUE)
			if wagon:
				_box(s*.81, 1.16, 1.54, .004, .55, .87, BLUE)
		_side_glass(1)
		_finish(body, "Glazing", glass).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		door.name = "Driver door"
		body.add_child(door)
		door.position = Vector3(-.84, 0, -.768)
		_door(-1)
		_finish(door, "Enamel", _material).position = -door.position
		if wagon:
			_side_glass(-1)
			var pane := _finish(door, "Window", glass)
			pane.position = -door.position
			pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func _side_glass(s: int) -> void:
		_box(.81*s, 1.16, -.154, .004, .55, .758, BLUE)
		# Quarter light beside the sloping windscreen.
		var a := Vector3(.81*s, .89, -.535)
		var b := Vector3(.81*s, .89, -.984)
		var c := Vector3(.81*s, 1.432, -.535)
		_tri(a,b,c)
		_tri(a,c,b)

	func _tri(a: Vector3, b: Vector3, c: Vector3) -> void:
		_batch.set_normal((c-a).cross(b-a).normalized())
		_batch.add_vertex(a)
		_batch.add_vertex(b)
		_batch.add_vertex(c)

	# A chamfer around all four corners keeps a continuous highlight across the bonnet.
	func _ring(w: float, y: float, front: float, back: float, r: float) -> PackedVector3Array:
		return PackedVector3Array([
			Vector3(r-w,y,front), Vector3(w-r,y,front), Vector3(w,y,front+r), Vector3(w,y,back-r),
			Vector3(w-r,y,back), Vector3(r-w,y,back), Vector3(-w,y,back-r), Vector3(-w,y,front+r)])

	func _band(low: PackedVector3Array, high: PackedVector3Array, colour: String) -> void:
		_batch.set_color(Color(colour).srgb_to_linear())
		for i in 8:
			var j := (i+1)%8
			_tri(low[i],low[j],high[j])
			_tri(low[i],high[j],high[i])
		for i in range(1,7):
			_tri(high[0],high[i],high[i+1])
			_tri(low[0],low[i+1],low[i])

	func _bodywork(wagon: bool) -> void:
		_box(0,.292,0,1.30,.23,4.18,INK)
		_box(0,.29,0,1.77,.102,2.02,seam)
		_band(_ring(.9,.66,-2.18,-.97,.09), _ring(.868,.872,-2.11,-.966,.095), paint)
		_band(_ring(.9,.658,.963,2.18,.09), _ring(.868,.875,.968,2.116,.095), paint)
		var end := 2.075 if wagon else 1.165
		_band(_ring(.85,1.426,-.631,end,.082), _ring(.797,1.515,-.548,end-.072,.124), paint)
		_box(0,1.409,(end-.638)*.5,1.57,.03,end+.49,"7c2452" if wagon else VINYL)
		for s: int in [-1,1]:
			_box(0,.55,s*.982,1.58,.59,.061,INK)
			_box(0,.463,s*1.957,1.754,.408,.376,paint)
			_box(0,.361,s*2.174,1.822,.141,.168,STEEL)
			_box(0,.347,s*2.26,1.742,.026,.01,INK)
			_box(0,.537,s*2.158,.334,.131,.036,INK)
			_box(0,.536,s*2.178,.309,.11,.01,CREAM)
			for i in 6:
				_box((i-2.5)*.043,.538,s*2.185,.022,.061,.008,"556a8c")
			_box(s*.847,.54,.637,.092,.51,.738,paint)
			_box(s*.847,.548,-.893,.092,.535,.238,paint)
			_box(s*.811,1.16,-.79,.072,.757,.069,paint,.68)
			_box(s*.812,1.16,.254,.073,.574,.082,seam)
			_box(s*.831,.837,.628,.105,.086,.755,paint)
			_box(s*.898,.683,1.118,.015,.031,1.748,STEEL)
			_box(s*.898,.683,-1.384,.015,.031,1.209,STEEL)
			_box(s*.903,.772,.847,.039,.038,.17,STEEL)
			_box(s*.894,.523,.998,.008,.423,.013,seam)
			_box(s*.891,.52,.252,.016,.485,.021,seam)
			_box(s*.878,.853,1.48,.029,.041,1.01,seam)
			if wagon:
				_box(s*.812,1.17,1.088,.075,.563,.079,paint)
				_box(s*.806,1.16,2.018,.098,.616,.119,paint,-.12)
				_box(s*.644,1.61,.83,.039,.041,2.14,STEEL)
				for z: float in [-.117,1.77]:
					_box(s*.644,1.56,z,.06,.102,.089,INK)
			else:
				_box(s*.812,1.16,1.31,.104,.75,.129,paint,-.68)
			_disc(Vector3(s*.656,.664,-2.163),.157,.089,seam)
			_disc(Vector3(s*.656,.664,-2.209),.139,.038,STEEL)
			_disc(Vector3(s*.656,.664,-2.23),.116,.021,"fff0ac")
			_disc(Vector3(s*.626,.721,-2.243),.033,.006,"ffffee")
			_disc(Vector3(s*.692,.593,2.158),.112,.063,seam)
			_disc(Vector3(s*.692,.593,2.194),.083,.021,"ff392a")
			_box(s*.382,.62,2.176,.112,.031,.021,STEEL)
			_box(s*.313,.175,0,.097,.07,3.46,INK)
			_disc(Vector3(s*.56,.234,2.041),.036,.391,STEEL)
			_disc(Vector3(s*.56,.234,2.24),.028,.015,INK)
		_door(1)
		if wagon:
			for z: float in [-.115,.844,1.77]:
				_box(0,1.588,z,1.275,.023,.044,STEEL)
			_box(0,.928,2.055,1.618,.102,.04,paint)
			_box(0,.93,2.082,.255,.041,.04,STEEL)
			_box(0,.912,-2.013,.028,.087,.031,STEEL)
			_disc(Vector3(0,.962,-2.013),.041,.02,STEEL)
			_disc(Vector3(0,.962,-2.013),.025,.023,INK)
		_box(0,.662,-2.186,.958,.221,.055,STEEL)
		_box(0,.662,-2.218,.922,.185,.014,INK)
		for i in 15:
			_box((i-7)*.061,.662,-2.231,.038,.182,.018,STEEL)

	func _door(s: int) -> void:
		_box(s*.847,.551,-.262,.09,.521,1.012,paint)
		_box(s*.831,.84,-.316,.104,.081,1.116,paint)
		_box(s*.898,.684,-.26,.017,.029,1.016,STEEL)
		_box(s*.894,.534,-.769,.011,.49,.016,seam)
		_box(s*.903,.773,.102,.039,.037,.168,STEEL)
		_box(s*.912,.924,-.687,.196,.043,.049,INK)
		_box(s*1.007,.959,-.69,.183,.103,.065,paint)
		_box(s*1.007,.963,-.653,.158,.084,.012,BLUE)

	func _booster() -> void:
		# The toy is mounted on a separate pedestal with a padded lap bar.
		soft += ["c7569e", "891958", "be3584", "8d1559", "aa2372"]
		_box(.4,.672,-.03,.571,.174,.458,"5a1744")
		_box(.4,.766,-.037,.477,.069,.403,"c7569e")
		_box(.4,1.011,.134,.516,.634,.107,"891958",-.114)
		for i in 5:
			_box(.4+(i-2)*.082,1.041,.068,.079,.553,.056,"be3584",-.114)
		for s: int in [-1,1]:
			_box(.4+s*.241,1.04,.027,.094,.607,.213,"8d1559",-.147,s*-.046)
			_box(.4+s*.239,.831,-.098,.084,.12,.323,"aa2372")
			_box(.4+s*.101,.994,.003,.042,.392,.026,"482044",-.144,s*-.217)
			_box(.4+s*.122,1.136,.015,.052,.041,.034,"fda14f",-.144,s*-.217)
		_box(.4,.837,-.219,.487,.062,.071,"532354")
		_box(.4,.897,-.22,.073,.18,.073,"201b42")
		_disc(Vector3(.4,.969,-.244),.031,.124,"191b35")

	func _little_wheel() -> void:
		var rim := TorusMesh.new()
		rim.inner_radius = .108
		rim.outer_radius = .146
		rim.rings = 40
		rim.ring_segments = 10
		_part(rim,Vector3.ZERO,"32378f",Vector3(PI/2,0,0))
		for i in 3:
			var a := i*TAU/3 + PI
			_box(.068*sin(a),.068*cos(a),0,.031,.119,.021,"373f9c",0,-a)
		_disc(Vector3.ZERO,.047,.033,"20256b")
		_disc(Vector3(0,0,-.021),.036,.021,"ffb039")
		_disc(Vector3(0,0,-.033),.025,.009,"ff7137")
		_box(0,.128,0,.023,.039,.036,CREAM)
		toy = _finish(body,"Practice wheel",_material)
		toy.position = Vector3(.4,.97,-.299)

	func run(at: Vector3, yaw: float, distance: float, turn: float, pitch := 0.0) -> void:
		body.transform = Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch), at)
		steering.basis = Basis(Vector3.RIGHT,-.33)*Basis(Vector3.BACK,turn)
		needle.rotation.z = -.55 + .17*sin(distance*.27)
		if toy:
			toy.basis = Basis(Vector3.RIGHT,-.17)*Basis(Vector3.BACK,turn*1.61)
		for axle in wheels:
			var steer := turn*.18 if axle.position.z < 0 else 0.0
			axle.basis = Basis(Vector3.UP,steer)*Basis(Vector3.RIGHT,-distance/.322)

	func travelling(marks: Node, seconds: float, slip: float) -> void:
		var dt := seconds-_when
		mark(body.transform, marks, body.position.distance_to(_where)/dt if dt > 0 else 0.0, slip, true)
		_when = seconds
		_where = body.position


var _saloon := PictureCar.new()
var _wagon := PictureCar.new()
var _parked: Array[Node3D] = []
var _panels: Array[Node3D] = []
var _panel_rest: Array[Transform3D] = []
var _parked_state: Array[bool] = []
var _opener: Node
var _rooms: RoomView
var _driveway := false


func setup(app: Node) -> void:
	_rooms = app.house.view
	_saloon.assemble(self, false)
	_wagon.assemble(self, true)
	for car in [_saloon, _wagon]:
		app.landscape.painted.append_array(car.finishes())
	for item: Node in app.house.behaviours:
		if item.get_script() in [preload("res://behaviours/homers_car.gd"), preload("res://behaviours/marges_car.gd")]:
			_parked.append(item.prop)
		elif item.get_script() == preload("res://behaviours/garage_door.gd"):
			_opener = item
			_panels.assign(item.sections)
	visibility_changed.connect(_visibility)


func _visibility() -> void:
	if not is_visible_in_tree():
		_stage(false)


func _stage(on: bool) -> void:
	if on == _driveway:
		return
	_driveway = on
	# Open the sightline on the cut. The panels still hide the tools until
	# they roll up. The real motor, collisions and saved opening stay put.
	_rooms.staged_shutter = _opener if on else null
	if on:
		for car in _parked:
			_parked_state.append(car.visible)
			car.hide()
		for panel in _panels:
			_panel_rest.append(panel.transform)
	else:
		for i in _parked.size():
			_parked[i].visible = _parked_state[i]
		_parked_state.clear()
		for i in _panels.size():
			_panels[i].transform = _panel_rest[i]
		_panel_rest.clear()


func _lift(fraction: float) -> void:
	# Use the existing roller path without operating the motor or moving its collider.
	if not _opener or _panels.is_empty():
		return
	var feet: Array[Vector3] = _opener._feet
	var height: float = _opener._height
	var run := (height + PI*.1)*fraction
	for i in _panels.size():
		var base := feet[i].y-feet[0].y
		var top := feet[i+1].y-feet[0].y if i+1 < feet.size() else height
		var low: Vector2 = _opener._track(run+base)
		var high: Vector2 = _opener._track(run+top)
		var tip := atan2(high.x-low.x,high.y-low.y)
		var foot := feet[0] + Vector3(0,low.y,-low.x)
		_panels[i].transform = Transform3D(Basis(Vector3.RIGHT,-tip),foot) * Transform3D(Basis(),-feet[i]) * _opener._shut[i]


func _view(camera: Camera3D, eye: Vector3, aim: Vector3, angle: float) -> void:
	camera.fov = angle
	camera.global_transform = Transform3D(Basis.looking_at(aim-eye),eye)


func pose(camera: Camera3D, seconds: float) -> void:
	_stage(seconds >= 60.643907)
	_saloon.body.visible = seconds < 54.095698 or _driveway
	_wagon.body.visible = seconds >= 54.095698
	_saloon.door.rotation.y = 0
	if _driveway:
		_home(camera,seconds)
	elif seconds < 54.095698:
		_sedan(camera,seconds)
	else:
		_steering(camera,seconds)


func _sedan(camera: Camera3D, t: float) -> void:
	var travel := (t-43.585)*12.5
	var swerve := smoothstep(46.41,47.29,t)
	var at := Vector3(-74+travel,-.337,18.31+1.16*swerve)
	var yaw := -PI/2 - .204*sin(PI*swerve)
	_saloon.run(at,yaw,travel,-1.2*sin(PI*swerve)+.08*sin(travel*.56))
	if t < 46.504782:
		var push := smoothstep(43.585,44.233,t)
		var tilt := .014*sin(t*14)
		var eye := Vector3(4.44,1.33,-8.62).lerp(Vector3(.241,1.123+tilt,-2.726),push)
		var aim := Vector3(0,.82,0).lerp(Vector3(-.123,1.091,-.137),push)
		_view(camera,_saloon.body.global_transform * eye,_saloon.body.global_transform * aim,lerpf(32,22,push))
	else:
		_view(camera,Vector3(-29.6,.002,18.381),Vector3(-36,.397,19.45),40)


# Put the wheels where they are at this moment and let them mark the road. The director runs the whole
# drive through this once, before the film starts.
func roll(marks: Node, camera: Camera3D, seconds: float) -> void:
	pose(camera, seconds)
	# The sedan slides as it cuts between the lanes.
	var slip := smoothstep(46.41,46.72,seconds)-smoothstep(47.24,47.63,seconds) if not _driveway else 0.0
	for car in [_saloon, _wagon]:
		if car.body.visible:
			car.travelling(marks, seconds, slip)


func _steering(camera: Camera3D, t: float) -> void:
	# Intercut the wheel and long lens shots. The road always moves past the seats.
	var left := smoothstep(53.9,54.24,t)-smoothstep(54.28,54.79,t)
	var right := smoothstep(54.86,55.19,t)-smoothstep(55.34,55.84,t)
	var skid := smoothstep(56.01,56.48,t)-smoothstep(56.63,57.09,t)
	var turn := 1.21*(left-right+skid)+.21*sin((t-54.1)*5.46)
	var distance := (t-54.095698)*16.5
	var at := Vector3(128.0-distance,-.337,15.17+.33*sin(distance*.2))
	_wagon.run(at,PI/2+.16*turn,distance,turn)
	# The two short honks have separate attacks. Depress the toy hub
	# and let the wheel spring back between them.
	var beep := smoothstep(59.325,59.394,t)-smoothstep(59.55,59.68,t)
	beep += smoothstep(59.787,59.86,t)-smoothstep(60.01,60.17,t)
	_wagon.toy.position.z = -.299+.037*beep
	_wagon.toy.scale = Vector3.ONE*(1.-.146*beep)
	if t >= 54.846448 and t < 55.346948:
		_view(camera,Vector3(105.71,3.61,20.52),Vector3(110.49,.301,15.33),43)
	elif t >= 56.05599 and t < 56.639907:
		_view(camera,Vector3(83.892,-.121,13.73),Vector3(93,.551,15.19),39)
	else:
		var reveal := smoothstep(56.639907,57.31,t)
		var x := lerpf(.4,0,reveal)
		var eye := Vector3(x,1.161+.008*sin(t*19),lerpf(-.73,-1.366,reveal))
		var aim := Vector3(x,1.058+.092*reveal,-.108)
		_view(camera,_wagon.body.global_transform * eye,_wagon.body.global_transform * aim,lerpf(48,43,reveal))
		camera.rotate_object_local(Vector3.FORWARD,.058*turn+.032*beep)


func _drive(car: PictureCar, x: float, z: float, turn: float) -> void:
	# The garage is at house floor level, .34 m above the street.
	var rise := clampf((11.48-z)/7.5,0,1)
	var pitch := .044*smoothstep(2.59,5.37,z)*(1-smoothstep(10.09,12.87,z))
	car.run(Vector3(x, -.33+.33*rise, z),0,16-z,turn,pitch)


func _home(camera: Camera3D, t: float) -> void:
	var brake := clampf((t-60.975)/1.267,0,1)
	var z := 6.612 + 10.66*pow(1-brake,1.65)
	if t < 60.975:
		# In from the street, as the wagon does below. A wide picture shows it.
		var back := 13.88*(60.975-t)
		var bend := minf(back/2.6,PI/2)
		_saloon.run(Vector3(15.085+2.6*(1-cos(bend))+maxf(0,back-2.6*PI/2),-.33,17.272+2.6*sin(bend)),
				bend,-1.272-back,.12-1.1*sin(2*bend))
	else:
		_drive(_saloon,15.085,z,.12*(1-brake))
	_lift(smoothstep(61.718,62.595,t))
	_saloon.door.rotation.y = -.87*(smoothstep(62.91,63.15,t)-smoothstep(64.18,64.40,t))
	# Let the impacts read through the suspension, with no impulses
	# applied to the player's parked car.
	var roof := sin(PI*clampf((t-62.56)/.27,0,1))
	var jolt := sin(PI*clampf((t-64.25)/.35,0,1))
	_saloon.body.position.y -= .058*roof
	_saloon.body.rotate_object_local(Vector3.BACK,.046*jolt)
	_wagon.toy.scale = Vector3.ONE
	_wagon.toy.position.z = -.299
	if t < 65.37:
		# Along the street and round into the drive. From the side you see it come.
		var back := 11.4*(65.37-t)
		var bend := minf(back/2.6,PI/2)
		_wagon.run(Vector3(12.748+2.6*(1-cos(bend))+maxf(0,back-2.6*PI/2),-.33,16.692+2.6*sin(bend)),
				bend,-.692-back,-1.1*sin(2*bend))
	else:
		var u := clampf((t-65.37)/1.96,0,1)
		var stop := 1.062 + 15.63*pow(1-u,1.43)
		var align := smoothstep(2.44,5.96,stop)
		_drive(_wagon,13.288-.54*align,stop,.13*sin(PI*align))
	if t < 66.274532:
		var settle := smoothstep(60.643907,62.066,t)
		var eye := Vector3(7.786,3.166,20.47).lerp(Vector3(9.65,3.312,13.774),settle)
		var aim := Vector3(9.681,1.927,3.451).lerp(Vector3(14.124,1.095,5.268),settle)
		# Follow the bicycle through the foreground without losing its wheels.
		var dip := smoothstep(63.04,64.09,t)-smoothstep(64.96,66.17,t)
		aim += Vector3(-.64,-.83,.94)*dip
		_view(camera,eye,aim,lerpf(47,37,settle)+6.3*dip)
	else:
		# The kitchen entrance is on the west wall in this house.
		var pan := smoothstep(66.274532,67.507,t)
		# Ride ahead of the windscreen posts even at the outside of the pan.
		var eye := _wagon.body.global_transform * Vector3(-.57*pan,1.27,-1.22)
		var aim := Vector3(12.771,1.092,-1.642).lerp(Vector3(11.132,1.08,-1.048),pan)
		_view(camera,eye,aim,lerpf(56,53,pan))
