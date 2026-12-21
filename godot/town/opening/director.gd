extends Node3D
## Frame-accurate desktop location tour. No media files or XR camera overrides.
## The same poses serve real-time playback, single frames and the review reel.

const RATE := 24000.0 / 1001
const FRAMES := 1885
const CUTS := [0,160,219,266,312,362,452,483,503,533,647,747,839,935,996,1045,1142,
		1168,1196,1211,1233,1254,1297,1438,1454,1629,1726,1810]
const Batch := preload("res://town/exteriors/batch.gd")
var camera := Camera3D.new()
var _drive := preload("res://town/opening/drive.gd").new()
var _lesson := preload("res://town/opening/lesson.gd").new()
var _cards := preload("res://town/opening/titles.gd").new()
var _cart := Node3D.new()
var _rod := Node3D.new()
var _board := Node3D.new()
var _app: Node
var _time := 0.0
var _previous := -1
var _car_visible := false
var _travel_awake := false
var _show_hud := true
var _return_camera: Camera3D
var active := false


func setup(app: Node) -> void:
	_app = app
	set_process(false)
	hide()
	camera.far = 1700
	camera.near = .035
	add_child(camera)
	add_child(_drive)
	_drive.setup(app)
	add_child(_lesson)
	_lesson.setup(app)
	add_child(_cards)
	_cards.setup()
	add_child(_board)
	_skateboard()
	add_child(_rod)
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = .039
	cylinder.bottom_radius = .039
	cylinder.height = .315
	var lime := StandardMaterial3D.new()
	lime.albedo_color = Color("9bf908")
	lime.emission_enabled = true
	lime.emission = Color("60ff06")
	lime.emission_energy_multiplier = 1.3
	cylinder.material = lime
	var fuel := MeshInstance3D.new()
	fuel.mesh = cylinder
	_rod.add_child(fuel)
	var glow := OmniLight3D.new()
	glow.light_color = Color("93ff11")
	glow.light_energy = .57
	glow.omni_range = .94
	_rod.add_child(glow)
	add_child(_cart)
	_basket()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F9:
			if active:
				finish()
			else:
				begin()
			get_viewport().set_input_as_handled()
			return
		if active and event.keycode == KEY_ESCAPE:
			finish()
			get_viewport().set_input_as_handled()
			return
	if active:
		get_viewport().set_input_as_handled()


func begin(manual := false) -> void:
	if active or get_viewport().use_xr or _app.travel._blocked() or _app.player.seated:
		return
	if not _app.player.grabber.holding.is_empty() or _app.menu.visible:
		return
	_travel_awake = _app.travel.is_physics_processing()
	_app.travel._cancel()
	_app.travel.set_physics_process(false)
	_return_camera = get_viewport().get_camera_3d()
	_show_hud = _app.travel._hud.visible
	_app.travel._hud.hide()
	_car_visible = _app.car.visible
	_app.car.hide()
	_time = 0
	_previous = -1
	active = true
	show()
	camera.make_current()
	pose(0)
	set_process(not manual)


func finish() -> void:
	if not active:
		return
	active = false
	set_process(false)
	hide()
	_return_camera.make_current()
	_app.car.visible = _car_visible
	_app.travel._hud.visible = _show_hud
	_app.travel.set_physics_process(_travel_awake)
	_app.house.view.settle()


func _process(dt: float) -> void:
	_time += dt
	if _time*RATE >= FRAMES:
		finish()
	else:
		pose(_time*RATE)


func _view(eye: Vector3, target: Vector3, angle: float) -> void:
	camera.global_position = eye
	camera.look_at(target)
	camera.fov = angle


func _move(eye: Vector3, end: Vector3, target: Vector3, stop: Vector3, angle: float, to: float, u: float) -> void:
	_view(eye.lerp(end,u),target.lerp(stop,u),lerpf(angle,to,u))


func pose(frame: float) -> void:
	var shot := CUTS.bsearch(floori(frame), false) - 1
	var start: int = CUTS[shot]
	var end: int = CUTS[shot+1] if shot+1<CUTS.size() else FRAMES
	var u := clampf((frame-start)/(end-start),0,1)
	var v := smoothstep(0,1,u)
	var t := frame/RATE
	_drive.visible = start in [1045,1297,1454]
	_cards.visible = start in [0,1726,1810]
	_lesson.visible = start in [312,362,452,533]
	_cart.visible = start == 747
	if _cart.visible:
		_cart.position = Vector3(96.35+.66*v,-.335,82.13)
		_cart.rotation.y = -.14-.11*u
	_board.visible = start in [483,503,1168,1196,1211,1233,1254]
	if start in [312,452]:
		_lesson.pose(camera,15.10 if start==312 else 18.85)
	if _drive.visible:
		_drive.pose(camera,t)
	elif _cards.visible:
		_cards.pose(camera,t)
	elif start in [362,533]:
		_lesson.pose(camera,t)
	else:
		match start:
			160:
				_move(Vector3(164,59,210),Vector3(173,44,144),Vector3(175,13,120),
						Vector3(160,8,41),47,54,u)
			219:
				_move(Vector3(-128,4.17,47),Vector3(-128,2.97,12.95),Vector3(-128,3.32,5),
						Vector3(-128,2.59,5),54,51,u)
			266:
				_move(Vector3(-128,2.97,12.95),Vector3(-122.33,1.36,6.94),Vector3(-128,2.59,5),
						Vector3(-122.33,1.36,5),51,46,u)
			312:
				_move(Vector3(-122.33,1.36,6.94),Vector3(-121.19,1.29,-4.27),Vector3(-122.33,1.36,5),
						Vector3(-119.26,1.12,-6.42),46,36,u)
			452:
				_move(Vector3(-118.78,1.42,-4.59),Vector3(-113.87,1.49,-4.57),
						Vector3(-121,1.42,-4.58),Vector3(-120,1.3,-4.6),52,56,u)
			483:
				_move(Vector3(-123,1.83,9.15),Vector3(-127,.98,8.98),
						Vector3(-128,1.03,5),Vector3(-128,.18,7.1),63,68,u)
			503:
				_move(Vector3(-126.83,.71,9.04),Vector3(-126.83,.63,15.65),
						Vector3(-128,.17,7.56),Vector3(-128,0,12.5),62,53,u)
			647:
				_move(Vector3(93.17,.88,82.04),Vector3(95.79,.94,82.49),
						Vector3(93.26,1,80.75),Vector3(95.87,.95,80.75),40,41,smoothstep(.12,.86,u))
			747:
				_move(Vector3(95.61,.17,83.05),Vector3(96.57,.24,83.13),
						Vector3(96.49,.69,82.12),Vector3(97.14,.88,82.13),68,67,v)
			839:
				_move(Vector3(-149.78,1.39,1.68),Vector3(-152.12,1.2,-.01),
						Vector3(-149.69,1.08,-3.83),Vector3(-153.44,1.04,-1.46),65,56,v)
			935:
				_move(Vector3(-150.73,1.33,1.56),Vector3(-150.31,1.24,1.13),
						Vector3(-148.73,.94,-2.31),Vector3(-148.73,1.21,-2.31),64,56,v)
			996:
				_move(Vector3(-149.56,1.04,2.34),Vector3(-150.75,1.25,2.59),
						Vector3(-154.63,1.14,2.74),Vector3(-155.25,1.18,2.95),61,53,u)
			1142:
				_view(Vector3(-17.31,-.203,85.423), Vector3(-14,.657,84.15),51)
				camera.rotate_object_local(Vector3.FORWARD, .354-.159*u)
			1168,1196,1211,1233:
				var x := lerpf(-14,-11,u) if start==1168 else lerpf(-11,-5,u)
				if start == 1211:
					x = lerpf(-4,10.64,u)
				elif start == 1233:
					x = lerpf(36.5,44.5,u)
				_view(Vector3(x,1.01,90.6),Vector3(x,1.27,85.1),49)
			1254:
				_move(Vector3(-54.2,1.14,86.52),Vector3(-55.1,1.02,79.52),Vector3(-55,1.87,69.45),
						Vector3(-55.07,3.09,69.88),50,54,v)
			1438:
				var x := lerpf(113,87,u)
				_view(Vector3(x,1.69,16.03), Vector3(x,2.17,30.4),43)
				camera.rotate_object_local(Vector3.FORWARD,.32)
			1629:
				_move(Vector3(.97,1.18,-1.75),Vector3(1.16,1.11,-1.75),Vector3(4.23,.98,-1.75),
						Vector3(4.23,.96,-1.75),52,49,u)
	# The discarded capsule briefly crosses the camera before it rolls
	# under the shop window. It is a prop only, parked outside live play.
	_rod.visible = (t >= 45.55 and t < 46.48) or start == 1142
	if _rod.visible:
		if start == 1045:
			# Lift by the driver's wheel and leave through the open side window.
			var lift := smoothstep(45.55,45.94,t)
			var toss := smoothstep(46.04,46.39,t)
			var point := Vector3(-.098-.09*lift-1.32*toss,.681+.531*lift+.071*sin(toss*PI),-.162)
			_rod.global_position = _drive._saloon.body.to_global(point)
			_rod.rotation = Vector3(.26-.42*lift,0,PI*(toss*1.37-.09))
		else:
			# The second parabola begins at pavement level after the first impact.
			var q := (frame-1142.)/26.
			var flight := maxf(0.,q-.462)
			var y := 1.948-9.85*q*q if q < .462 else -.155+flight*(6.36-11.83*flight)
			_rod.position = Vector3(-14.53-.64*q,y,82.63+3.49*q)
			_rod.rotation = Vector3(PI*(q*2.88-.3),.14,0)
	if _board.visible:
		if frame < 533:
			var progress := clampf((frame-483.)/50.,0,1)
			_board.position = Vector3(-128,-.205+sin(progress*PI)*1.14,5.72+progress*7.1)
			_board.rotation = Vector3(.45*cos(progress*PI),-PI/2,0)
		elif frame < 1254:
			_board.position = Vector3(camera.position.x,-.202,86.43)
			_board.rotation = Vector3.ZERO
		else:
			_board.position = Vector3(-55,-.22,83.48-u*9)
			_board.rotation = Vector3(0,PI/2,0)
	if _previous != shot:
		_previous = shot
		_app.house.view.settle()


func _skateboard() -> void:
	var b := Batch.new()
	b.box(Vector3.ZERO, Vector3(.675,.041,.217), Color("9dde27"))
	for side: int in [-1,1]:
		b.frame = Transform3D(Basis(Vector3.BACK,.26*side),Vector3(.413*side,.02,0))
		b.box(Vector3.ZERO,Vector3(.174,.041,.214),Color("98cf2e"))
		b.frame = Transform3D.IDENTITY
		b.box(Vector3(.253*side,-.052,0),Vector3(.036,.074,.179),Color("414257"))
		for j: int in [-1,1]:
			var wheel := CylinderMesh.new()
			wheel.top_radius = .054
			wheel.bottom_radius = .054
			wheel.height = .067
			var paint := StandardMaterial3D.new()
			paint.albedo_color = Color("a7499c")
			wheel.material = paint
			var part := MeshInstance3D.new()
			part.mesh = wheel
			part.rotation.x = PI/2
			part.position = Vector3(.253*side,-.073,.096*j)
			_board.add_child(part)
	b.bake(_board,"Deck",_app.shells.paint,0)


# A wire trolley passes the scanner, seen from the floor.
func _basket() -> void:
	var b := Batch.new()
	var rail := Color("8890bb")
	# Keep the overhead fill and face shading. The sun through the window
	# grid otherwise throws a crawling shadow map across this close-up.
	var finish := preload("res://town/opening/cart.tres")
	for i in 2:
		var side := 1 if i else -1
		b.box(Vector3(.497*side,.99,0),Vector3(.034,.038,.725),Color("cb4a3a"))
		b.box(Vector3(.49*side,.27,0),Vector3(.041,.036,.56),rail)
		for j in 8:
			b.box(Vector3(.483*side,.756,(j-3.5)*.088),Vector3(.012,.46,.012),rail)
		b.box(Vector3(0,.993,.35*side),Vector3(1.01,.046,.041),Color("3a64a0"))
		b.box(Vector3(0,.273,.265*side),Vector3(1.01,.047,.052),rail)
		b.box(Vector3(0,.51,.35*side),Vector3(1.01,.032,.031),rail)
		for j in 12:
			b.box(Vector3((j-5.5)*.086,.756,.35*side),Vector3(.012,.46,.012),rail)
		for j in 3:
			b.box(Vector3(0,.605+j*.148,.36*side),Vector3(.98,.011,.014),rail)
			b.box(Vector3(.493*side,.605+j*.148,0),Vector3(.011,.011,.724),rail)
		for x: float in [-.42,.42]:
			b.box(Vector3(x,.372,.27*side),Vector3(.032,.28,.033),rail)
			b.box(Vector3(x,.194,.27*side),Vector3(.032,.16,.03),rail)
			b.box(Vector3(x,.091,.27*side),Vector3(.134,.153,.066),Color("291838"))
	for k in 13:
		b.box(Vector3((k-6)*.08,.513,0),Vector3(.016,.018,.69),rail)
	# The individual wires are narrower than shadow texels. Only the
	# solid basket contents should cast onto the floor.
	b.bake(_cart,"Wire basket",finish,0)
	(_cart.get_node("Wire basket") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b = Batch.new()
	for j in 2:
		var x := -.24+j*.49
		# The folded lip breaks the straight edge of the kraft paper.
		var top := 1.163 + .016*j
		b.box(Vector3(x,(top+.524)*.5,0),Vector3(.435,top-.524,.507),Color("b97c40"))
		b.box(Vector3(x,top-.008,0),Vector3(.442,.032,.514),Color("d09755"))
		b.box(Vector3(x,top-.029,0),Vector3(.438,.009,.511),Color("985c32"))
		b.panel(x,.87,.257,.383,.33,Color("edd381"))
		b.lettering("SPRINGFIELD",Vector3(x,.935,.261),.329,.066,Color("902d3d"))
		b.lettering("MALL",Vector3(x,.82,.261),.24,.116,Color("902d3d"))
		for i in 3:
			b.box(Vector3(x+(i-1)*.12,1.2,i*.078),Vector3(.097,.16+i*.036,.1),Color("708e3d") if i else Color("e17d26"))
	b.bake(_cart,"Trolley",finish,0)
