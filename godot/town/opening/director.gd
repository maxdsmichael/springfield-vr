extends Node3D
## The opening's shots, as poses of a film camera and its props at any frame. No clock and no media.
## The same poses serve Play Intro (playback.gd), single frames and the review reel.

signal camera_active(on: bool)

const MUSIC := preload("res://town/opening/music.gd").ROOM
const KICK_EYE := Vector3(-126.83,.71,9.04)
const KICK_AIM := Vector3(-128.46,.17,7.56)
const RATE := 24000.0 / 1001
const FRAMES := 1885
# The driveway sees through several windows at once. Start with the garage
# so even a late seek into the preceding pan gets its tools ready first.
const DRIVEWAY_ROOMS := ["garage","living-room","dining-room","front-porch","parents-bedroom",
		"maggies-room","bathroom","stairwell","flanders","milhouse"]
const CUTS := [0,160,219,266,312,362,452,483,503,533,647,747,839,935,996,1045,1142,
		1168,1196,1211,1233,1254,1297,1438,1454,1629,1726,1810]
const Batch := preload("res://town/exteriors/batch.gd")
var camera := Camera3D.new()
var _drive := preload("res://town/opening/drive.gd").new()
var _lesson := preload("res://town/opening/lesson.gd").new()
var _cards := preload("res://town/opening/titles.gd").new()
var _cart := Node3D.new()
var _bag: MeshInstance3D
var _cues := preload("res://town/opening/cues.gd").new()
var _rod := Node3D.new()
var _board := Node3D.new()
var _app: Node
var _previous := -1
var _doors: Array[Hinge] = []
var _staging_doors := false
var _entry: Node3D
var _staging_entry := false
var _car_visible := false
var _travel_awake := false
var _show_hud := true
var _return_camera: Camera3D
var playback := preload("res://town/opening/playback.gd").new()
var active := false


func setup(app: Node) -> void:
	_app = app
	process_mode = PROCESS_MODE_ALWAYS   # the film runs while the town is paused
	hide()
	camera.far = 1700
	camera.near = .035
	# Match RoomView before the first fade, including when the first play is in a headset.
	camera.cull_mask &= ~app.house.view.camera_exclusions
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
	add_child(_cues)
	_cues.setup(_board,_rod,_bag,app.shells.paint)
	_entry = app.get_node("Entrances/school")
	for name_: String in ["north","south"]:
		var leaf: Node = app.house.get_node("school/music room doors/moving music door " + name_)
		for child in leaf.get_children():
			if child is Hinge:
				_doors.append(child)
	add_child(playback)
	playback.setup(app, self)


func _input(event: InputEvent) -> void:
	if playback.key(event) or (active and not playback.running()):
		get_viewport().set_input_as_handled()


# What stands in the way of the film, in words for the player. Empty when nothing does.
func refusal() -> String:
	if _app.get_meta("town_driving", false):
		return "Park the car and get out first."
	if _app.player._changing:
		return "Finish sitting down or standing up first."
	if not _app.player.grabber.holding.is_empty():
		return "Put down what you are holding first."
	return ""


# manual: stay on the frame that pose() was last given, for captures and tests.
func begin(manual := false) -> void:
	if not manual:
		playback.start()
	elif not active and not get_viewport().use_xr and not _app.menu.visible and not _app.player.seated and refusal().is_empty():
		open()
		camera.make_current()
		pose(0)


# Clear the stage. The caller chooses who looks through the film camera.
func open() -> void:
	_travel_awake = _app.travel.is_physics_processing()
	_app.travel._cancel()
	_app.travel.set_physics_process(false)
	_return_camera = get_viewport().get_camera_3d()
	if _app.travel._hud:   # a headset has none
		_show_hud = _app.travel._hud.visible
		_app.travel._hud.hide()
	_car_visible = _app.car.visible
	_app.car.hide()
	_previous = -1
	active = true
	camera_active.emit(true)


# At once, whatever is running.
func finish() -> void:
	if playback.running():
		playback.stop()
	elif active:
		close()


func close() -> void:
	active = false
	camera_active.emit(false)
	_app.shells.lights.glazing.set_shader_parameter("camera_pass", false)
	_school_entry(false, 0.)
	_music_doors(false, 0.)
	hide()
	_cards._fade.hide()
	_return_camera.make_current()
	_app.car.visible = _car_visible
	if _app.travel._hud:
		_app.travel._hud.visible = _show_hud
	_app.travel.set_physics_process(_travel_awake)
	_app.house.view.settle()


func _view(eye: Vector3, target: Vector3, angle: float) -> void:
	camera.global_position = eye
	camera.look_at(target)
	camera.fov = angle


func _move(eye: Vector3, end: Vector3, target: Vector3, stop: Vector3, angle: float, to: float, u: float) -> void:
	_view(eye.lerp(end,u),target.lerp(stop,u),lerpf(angle,to,u))


func _school_entry(on: bool, frame: float) -> void:
	if not on and not _staging_entry:
		return
	_staging_entry = on
	# Only pose the frame and glass relative to the live hinges. The
	# player's proximity sensor and any paused door tween keep their state.
	var swing := smoothstep(464.,475.,frame) - smoothstep(490.,508.,frame)
	for i in 2:
		var leaf: Node3D = _entry.get_child(i)
		var angle := (1-2*i) * deg_to_rad(82.) * swing
		var offset := angle - leaf.rotation.y if on else 0.
		leaf.get_node("Joinery").rotation.y = offset
		leaf.get_node("Glass").rotation.y = offset


func _music_doors(on: bool, t: float) -> void:
	if not on and not _staging_doors:
		return
	# Only the visible leaves perform the exit. Leave the player's hinges
	# and colliders where they were, even when skipping or cancelling a shot.
	_staging_doors = on
	for leaf in _doors:
		if not on:
			leaf.part.global_transform = leaf.body.global_transform
			continue
		var swing := 0.
		if leaf.part.name == "moving music door south":
			swing = deg_to_rad(86.) * smoothstep(42.93,43.18,t)
		var turn := Transform3D(Basis(leaf._axis, swing),leaf._pivot)
		leaf.part.global_transform = turn * Transform3D(Basis.IDENTITY,-leaf._pivot) * leaf._rest


func pose(frame: float) -> void:
	show()
	var shot := CUTS.bsearch(floori(frame), false) - 1
	var start: int = CUTS[shot]
	var end: int = CUTS[shot+1] if shot+1<CUTS.size() else FRAMES
	var u := clampf((frame-start)/(end-start),0,1)
	var v := smoothstep(0,1,u)
	var t := frame/RATE
	_drive.visible = start in [1045,1297,1454]
	var card := start in [0,1726,1810]
	var parting := start == 160 and frame < _cards.CLEAR
	_cards.visible = card or parting
	_lesson.visible = start in [219,266,312,362,452,533]
	_cart.visible = start == 747
	if _cart.visible:
		_cart.position = Vector3(96.35+.66*v,-.335,82.13)
		_cart.rotation.y = -.14-.11*u
		# The second bag drops to the wire shelf on the dull impact.
		var age := t-32.25
		var drop := 4.905*(.80*.80-pow(maxf(0.,age+.80),2))
		var bounce := sin(PI*clampf(age/.225,0,1))
		_bag.position.y = maxf(0.,drop)+.052*bounce
		_cart.position.y -= .029*sin(PI*clampf(age/.19,0,1))
	# The camera reaches the doors before the kick. Let the board roll
	# through from the hall along the same path, including on a seek.
	_board.visible = start in [452,483,503,1168,1196,1211,1233,1254]
	if start in [219,266,312,452]:
		# Set the board while it is still behind glass, before the push in.
		_lesson.pose(camera,t)
	if _drive.visible:
		_drive.pose(camera,t)
	elif card:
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
						Vector3(-121.9,1.32,5),51,46,u)
			312:
				_move(Vector3(-122.33,1.36,6.94),_lesson.START,Vector3(-121.9,1.32,5),
						_lesson.AIM,46,_lesson.FOV,u)
			452:
				# Out through the same window, then along the wall to the doors.
				_move(Vector3(-122.33,1.36,7.05),Vector3(-123,1.83,9.15),
						Vector3(-121.75,1.3,5),Vector3(-128,1.03,5),46,63,v)
			483:
				# The sidestep and the backward track are one camera move.
				_move(Vector3(-123,1.83,9.15),KICK_EYE,Vector3(-128,1.03,5),KICK_AIM,63,62,v)
			503:
				_move(KICK_EYE,Vector3(-126.83,.63,15.65),KICK_AIM,Vector3(-128,0,12.5),62,53,u)
			647:
				_move(Vector3(93.17,.88,82.04),Vector3(95.80,.95,82.21),
						Vector3(93.26,1,80.75),Vector3(95.82,.926,80.75),40,38,smoothstep(.12,.845,u))
			747:
				_move(Vector3(95.53,.17,83.13),Vector3(96.57,.24,83.13),
						Vector3(96.30,.69,82.12),Vector3(97.14,.88,82.13),68,67,v)
			839:
				_move(MUSIC*Vector3(.22,1.73,-3.32),MUSIC*Vector3(-1.95,1.54,-5.01),
						MUSIC*Vector3(.31,1.42,-8.83),MUSIC*Vector3(-3.04,1.38,-6.46),65,56,v)
			935:
				_move(MUSIC*Vector3(-.73,1.67,-3.44),MUSIC*Vector3(-.31,1.58,-3.87),
						MUSIC*Vector3(1.17,1.28,-7.31),MUSIC*Vector3(1.17,1.55,-7.31),64,56,v)
			996:
				# Start close enough to the passage that its returns frame both
				# edges, even on ultrawide. Track just left of the moving horn.
				_move(MUSIC*Vector3(-.62,1.34,-2.43),MUSIC*Vector3(-1.90,1.37,-2.68),
						MUSIC*Vector3(-2.65,1.31,-2.54),MUSIC*Vector3(-5.14,1.29,-2.95),55,47,u)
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
				_move(Vector3(.97,1.18,-1.75),Vector3(1.16,1.06,-1.75),Vector3(4.23,.92,-1.75),
						Vector3(4.23,.79,-1.75),52,49,u)
	if parting:
		_cards.part(camera,frame)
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
			var fall := clampf((t-47.63)/.638,0,1)
			var flight := clampf((t-48.268)/.477,0,1)
			var y := 2.6-2.755*fall*fall+2.67*flight*(1.-flight)
			_rod.position = Vector3(-14.53-.64*q,y,82.63+3.24*q)
			_rod.rotation = Vector3(PI*(q*2.88-.3),.14,0)
	if _board.visible:
		if frame < 533:
			# Kick the tail against the doorstep, clear the low camera
			# and touch down with a short wheel rebound on the cymbal.
			var travel := (frame-483.)/50.
			var jump := clampf((t-20.45)/1.202,0,1)
			var land := sin(PI*clampf((t-21.652)/.186,0,1))
			var kick := smoothstep(20.15,20.25,t)-smoothstep(20.25,20.62,t)
			_board.position = Vector3(-128,-.205+3.46*jump*(1.-jump)+.054*land+.122*kick,5.72+travel*7.1)
			_board.rotation = Vector3(-.39*kick-.28*sin(TAU*jump)+.077*land,-PI/2,0)
		elif frame < 1254:
			var landing := sin(PI*clampf((t-48.715)/.352,0,1))
			var hop := sin(PI*clampf((t-51.67)/.366,0,1))
			var rattle := .009*sin(TAU*8.*t)
			_board.position = Vector3(camera.position.x,-.202+.125*landing+.181*hop+absf(rattle),86.43)
			_board.rotation = Vector3(0,0,rattle+.357*hop-.15*landing)
		else:
			_board.position = Vector3(-55,-.22,83.48-u*9)
			_board.rotation = Vector3(0,PI/2,0)
	if start == 1454 and t < 63.97:
		# Two knocks, first on the roof, then on the driveway.
		var age := t-62.595
		var arc := clampf(age/.53,0.,1.)
		var y := 1.645 + 1.04*arc*(1.-arc) - 1.612*arc*arc
		var z := 6.39 + 2.18*absf(age)
		if age < 0:
			# Roll in from beyond the right edge, then launch. The
			# parabola reaches the roof at the original impact time.
			var flight := clampf(age+.815,0.,.815)
			y = -.205 + (1.85/.815 + 4.905*.815)*flight - 4.905*flight*flight
		elif age > .53:
			y -= (age-.53)*.103
		_board.visible = true
		_board.position = Vector3(15.09-6.24*age,y,z)
		var heading := lerpf(-.337,.337,smoothstep(-.16,.07,age))
		_board.rotation = Vector3(0,heading,.18*sin(TAU*arc))
	_school_entry(start in [452,483,503], frame)
	_music_doors(start == 996, t)
	_cues.pose(frame,t,start,_cart,_drive._wagon.body)
	if _previous != shot:
		_app.shells.lights.glazing.set_shader_parameter("camera_pass", start == 312)
		_previous = shot
		_app.house.view.settle()
	if start == 1438:
		_app.house.view.prepare_rooms(DRIVEWAY_ROOMS)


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
		b.bake(_cart,"Trolley" if j == 0 else "Second bag",finish,0)
		if j == 0:
			b = Batch.new()
	_bag = _cart.get_node("Second bag")
