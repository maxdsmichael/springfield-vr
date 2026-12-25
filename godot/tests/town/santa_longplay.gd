extends "res://tests/town/santa_play.gd"

## Extended desktop rehearsal. Follow the visitor route through the plant,
## clear the actual snow on the car and check the glass outside the school.
## Use the same arguments as santa_play.gd, including the fixed 36 fps clock.

func _console() -> void:
	last_eye = Vector3(175.41,1.312,-164.902)
	# Let the detour to the console use real time without spending the entire accelerated sunset in the lobby.
	var clock_was_live: bool = _event.evening._active
	_event.evening._active=false
	var aim := Vector3(177.32,6.37,-171.49)
	_place(last_eye, aim, 64.)
	tour_lens = _head.basis.get_euler()
	tour_lens.z = _head.fov
	await _frames(15)
	await _curtain(false)
	await _trail([
		[2.4, Vector3(176.95,1.3,-165.47), Vector3(177.55,6.29,-171.61), 66., "windows"],
		[1.87, Vector3(177.36,1.29,-166.87), Vector3(177.26,2.12,-171.86), 65.],
		[1.47, Vector3(177.09,1.285,-168.83), Vector3(176.82,0.02,-174.89), 59., "lobby"],
		[1.91, Vector3(176.96,1.31,-171.31), Vector3(177.18,0.71,-178.73), 64.],
		[1.24, Vector3(177.35,1.27,-172.58), Vector3(179.71,1.13,-175.94), 64.],
		[1.52, Vector3(178.55,1.25,-173.02), Vector3(181.41,0.94,-174.31), 61.],
		[1.32, Vector3(179.1,1.24,-173.04), Vector3(181.41,0.84,-174.31), 57.],
		[1.67, Vector3(178.43,1.31,-173.39), Vector3(177.03,1.36,-179.7), 67.],
		[1.49, Vector3(176.64,1.3,-173.83), Vector3(171.21,1.24,-174.85), 61.],
		[1.82, Vector3(174.18,1.306,-174.25), Vector3(171.26,1.16,-174.48), 61.],
		[1.36, Vector3(173.41,1.295,-174.36), Vector3(171.19,1.2,-174.27), 52.],
		[1.86, Vector3(173.84,1.3,-175.48), Vector3(175.08,1.21,-185.9), 67.],
		[2.37, Vector3(176.2,1.296,-179.18), Vector3(174.6,1.65,-190.21), 68., "tanks"],
		[2.23, Vector3(176.48,1.276,-183.18), Vector3(172.35,2.17,-192.22), 67.],
		[1.44, Vector3(175.7,1.28,-185.38), Vector3(167.94,1.92,-189.77), 66.],
		[1.88, Vector3(172.31,1.27,-185.73), Vector3(165.95,2.18,-187.91), 67.],
		[1.61, Vector3(169.73,1.294,-185.76), Vector3(166.74,1.39,-189.18), 64.],
		[1.46, Vector3(168.28,1.314,-186.97), Vector3(169.08,1.82,-194.31), 61., "booth"],
		[1.77, Vector3(167.682,1.28,-189.13), Vector3(168.94,1.84,-194.59), 61.],
		[1.18, Vector3(167.753,1.295,-190.06), Vector3(168.86,1.7,-194.57), 60.],
		[2.01, Vector3(168.32,1.3,-192.62), Vector3(169.06,1.53,-196.3), 68.],
		[1.48, Vector3(168.76,1.315,-194.29), Vector3(169.03,1.788,-198.02), 72.],
		[1.36, Vector3(168.996,1.31,-194.93), Vector3(169.01,1.893,-198.01), 72.],
		[1.24, Vector3(168.82,1.29,-195.04), Vector3(169.01,2.269,-197.83), 60.],
		[1.62, Vector3(168.55,1.23,-195.22), Vector3(167.1,1.121,-197.12), 65., "console"],
		[1.18, Vector3(168.39,1.24,-195.82), Vector3(166.47,0.81,-197.345), 62.],
		[1.66, Vector3(168.27,1.258,-196.297), Vector3(168.51,1.03,-198), 63.],
		[1.42, Vector3(168.33,1.272,-196.606), Vector3(170.7,1.07,-198.07), 60.],
		[1.51, Vector3(168.33,1.29,-196.687), Vector3(170.344,0.93,-198.19), 57.],
		[1.53, Vector3(168.352,1.237,-197.186), Vector3(168.222,1.029,-198.018), 66., "dials"]
	])
	_event.evening._last=Engine.get_physics_frames()
	_event.evening._active=clock_was_live
	await _lunch_shift()
	await _trail([
		[1.14, Vector3(169.417,1.282,-196.997), Vector3(171.23,1.902,-198.3), 67.],
		[1.17, Vector3(169.415,1.277,-196.95), Vector3(171.19,1.996,-198.03), 58.],
		[2.3, Vector3(168.36,1.29,-197.04), Vector3(169.085,2.245,-197.41), 72.],
		[1.61, Vector3(168.186,1.298,-195.84), Vector3(169.064,2.138,-197.4), 72.],
		[1.99, Vector3(168.391,1.294,-195.07), Vector3(171.7,0.96,-196.723), 67., "aisle"],
		[1.55, Vector3(168.754,1.282,-194.94), Vector3(171.55,0.809,-193.6), 67.],
		[1.59, Vector3(168.622,1.29,-194.11), Vector3(169.84,1.52,-188.97), 68.],
		[1.72, Vector3(168.115,1.3,-191.617), Vector3(167.523,1.14,-185.68), 66.],
		[2.33, Vector3(168.155,1.29,-187.59), Vector3(170.857,1.15,-184.09), 66.],
		[1.64, Vector3(169.336,1.28,-185.88), Vector3(174.806,1.29,-185.35), 65.],
		[1.84, Vector3(172.729,1.29,-185.786), Vector3(181.59,1.7,-186.075), 66.],
		[1.85, Vector3(175.923,1.29,-186.505), Vector3(180.697,1.979,-194.257), 67.],
		[2.21, Vector3(177.141,1.308,-190.445), Vector3(177.664,1.21,-200.69), 62., "landing"],
		[1.83, Vector3(177.674,1.28,-193.1), Vector3(178.127,1.04,-200.551), 57.],
		[1.9, Vector3(180.77,1.292,-193.42), Vector3(184.557,1.51,-200.749), 63.],
		[1.93, Vector3(184.205,1.303,-193.558), Vector3(184.985,1.608,-200.894), 62.],
		[1.73, Vector3(185.053,1.294,-195.694), Vector3(185.022,1.645,-200.738), 57.],
		[1.53, Vector3(185.08,1.272,-197.915), Vector3(184.986,1.78,-200.936), 61.],
		[1.75, Vector3(184.986,1.292,-200.22), Vector3(184.85,1.231,-206.697), 67.],
		[1.62, Vector3(185.03,1.309,-202.26), Vector3(184.83,1.37,-209.845), 66., "office"],
		[1.28, Vector3(185.07,1.29,-203.28), Vector3(183.516,1.1,-205.78), 66.],
		[1.76, Vector3(185.023,1.32,-205.376), Vector3(184.982,0.82,-208.749), 64.],
		[1.6, Vector3(185.006,1.308,-206.113), Vector3(184.992,1.175,-209.799), 59.],
		[1.48, Vector3(185.106,1.293,-206.783), Vector3(185.088,1.125,-209.498), 57.],
		[1.83, Vector3(185.919,1.264,-207.504), Vector3(185.671,0.641,-209.019), 62., "desk"],
		[1.76, Vector3(186.064,1.202,-207.785), Vector3(185.018,1.126,-209.802), 59.],
		[1.68, Vector3(185.12,1.226,-207.73), Vector3(184.21,0.606,-208.897), 61.],
		[1.63, Vector3(184.499,1.283,-207.069), Vector3(184.711,0.743,-209.291), 63.],
		[1.73, Vector3(184.157,1.287,-206.114), Vector3(179.487,1.826,-206.213), 67., "library"],
		[1.39, Vector3(183.059,1.302,-205.981), Vector3(179.574,2.057,-206.324), 63.],
		[1.48, Vector3(181.993,1.398,-206.033), Vector3(179.437,2.17,-206.119), 66.],
		[1.88, Vector3(181.696,1.413,-206.07), Vector3(179.43,2.083,-206.047), 62.],
		[1.23, Vector3(181.749,1.38,-206.62), Vector3(179.413,1.886,-206.936), 64.],
		[1.69, Vector3(181.723,1.312,-207.976), Vector3(181.346,1.474,-210.267), 66.],
		[1.62, Vector3(182.034,1.286,-209.588), Vector3(184.852,1.2,-210.307), 68., "chair"],
		[1.57, Vector3(183.214,1.255,-209.975), Vector3(184.952,0.947,-209.691), 65.],
		[1.57, Vector3(183.738,1.177,-209.937), Vector3(184.22,0.541,-208.91), 65.],
		[1.68, Vector3(183.81,1.214,-209.973), Vector3(184.281,0.644,-208.844), 56.],
		[1.9, Vector3(183.989,1.37,-210.084), Vector3(185.389,1.354,-203.483), 68.],
		[2.16, Vector3(184.031,1.342,-210.147), Vector3(185.417,1.332,-203.173), 66.]
	])

var gait := 0.
var clock := 0.
var last_eye := Vector3.ZERO
var tour_lens := Vector3.ZERO

func _scene(name: String) -> void:
	print("VISTA ", name, " ", Engine.get_process_frames())

# Smooth, monotone interpolation prevents the head swinging past the corner
# of a wall or the edge of a column on the inside of a turn.
static func _slope(diff: Vector3, other: Vector3) -> Vector3:
	var grad := Vector3.ZERO
	for i in 3:
		if diff[i] * other[i] > 0:
			grad[i] = 2. * diff[i] * other[i] / (diff[i] + other[i])
	return grad


func _trail(points: Array) -> void:
	var eyes: Array[Vector3] = [last_eye]
	var turns: Array[Vector3] = [tour_lens]
	var times: Array[float] = [1.]
	for p: Array in points:
		var dir := Basis.looking_at(p[2] - p[1]).get_euler()
		dir.y = turns[-1].y + angle_difference(turns[-1].y, dir.y)
		times.append(float(p[0]))
		eyes.append(p[1])
		turns.append(Vector3(dir.x, dir.y, p[3]))
	for i in range(1, eyes.size()):
		var a: Vector3 = eyes[i-1]
		var b: Vector3 = eyes[i]
		var c: Vector3 = turns[i-1]
		var d: Vector3 = turns[i]
		var seconds := times[i]
		var v := (b-a)/seconds
		var w := (d-c)/seconds
		var tail := i == eyes.size() - 1
		var v0 := _slope(v,(a-eyes[i-2])/times[i-1]) if i > 1 else Vector3.ZERO
		var v1 := _slope(v,(eyes[i+1]-b)/times[i+1]) if not tail else Vector3.ZERO
		var w0 := _slope(w,(c-turns[i-2])/times[i-1]) if i > 1 else Vector3.ZERO
		var w1 := _slope(w,(turns[i+1]-d)/times[i+1]) if not tail else Vector3.ZERO
		var frames := roundi(seconds * FPS)
		var key: Array = points[i-1]
		if key.size() > 4:
			_scene(key[4])
		var prev := a
		var effort := 0.
		for j in frames:
			var u := float(j+1)/frames
			var t := u*u*(3.-2.*u)
			var s0 := u*(1.-u)*(1.-u)*seconds
			var s1 := (u-1.)*u*u*seconds
			var eye := a.lerp(b,t) + v0*s0 + v1*s1
			var gaze := c.lerp(d,t) + w0*s0 + w1*s1
			clock += 1./FPS
			var stride := (eye-prev).length()
			prev = eye
			gait += stride*4.47
			effort = lerpf(effort, clampf(stride*FPS*.54,0.,1.), .22)
			var still := (1.-smoothstep(.85,1.,u)) if tail else 1.
			var sway := (.0138*sin(gait)+.0031*sin(gait*1.73))*effort*still
			eye.x += sway*cos(gaze.y)
			eye.z -= sway*sin(gaze.y)
			eye.y += still*(.012*sin(2.*gait+.6)*effort + .0032*sin(2.05*clock))
			var yaw := gaze.y + (.0021*sin(1.53*clock)+.0006*sin(3.28*clock))*still
			var pitch := gaze.x + (.0021*sin(1.9*clock)+.0012*sin(gait+.2)*effort)*still
			var lean := -.146*sway + .0025*sin(1.37*clock)*still
			_body(eye, Basis.from_euler(Vector3(pitch,yaw,lean)), gaze.z)
			_left.global_transform = _rest(-1.)
			_right.global_transform = _rest(1.)
			await get_tree().process_frame
	last_eye = eyes[-1]
	tour_lens = turns[-1]

# Let the real Grabber, detents and comparison panel decide the outcome.
func _rotate_control(column: int, twist: float, hand: XRController3D) -> void:
	var dial: Knob = _app.console._dials[column]
	var axis := (dial.part.global_basis * dial.axis).normalized()
	var start := dial.part.global_position
	var home := hand.global_transform
	# Set the controller's approach. GripDrawn fits the fingers to the real cap.
	var side := -1. if hand == _left else 1.
	var grip := Hands.dial_grip(hand == _left, 2.76 * side - dial.angle, .016)
	grip.origin.x -= side * .005
	var pose := dial.part.global_transform * grip
	var wrist := pose.basis
	var near := pose.origin + Vector3.BACK*.117
	await _reach(near,wrist,.60,hand,Vector3.UP*.105)
	await _reach(pose.origin,wrist,.29,hand)
	await _grip(true,hand)
	var held := dial.holder == hand
	var cuff := Hands.collision_hand(hand).get_node("Santa cuff") as Node3D
	_check(cuff.is_visible_in_tree(), "cuff stays on gripping hand")
	_check(held, "grip dial %d in Sector 7G" % column)
	var turn := Basis(axis,twist)
	await _reach(start + turn * (pose.origin-start),turn*wrist,.57,hand)
	var out := dial.part.global_transform * grip
	await _grip(false,hand)
	await _reach(out.origin+Vector3.BACK*.13,out.basis,.29,hand)
	await _reach(home.origin,home.basis,.53,hand,Vector3.UP*.089)
	print("DIAL ", column, " held=", held, " angle=", dial.angle, " picks=", _app.console.picks, " start=", start, " ", Engine.get_process_frames())

func _start_button() -> void:
	var button: PushButton
	for candidate in get_tree().get_nodes_in_group(PushButton.GROUP):
		if candidate is PushButton and candidate.part and candidate.part.name == &"moving start button":
			button = candidate
			break
	if not _check(button != null, "7G start"):
		return
	var at := button._out_at()
	var into := ((button.part.get_parent() as Node3D).global_basis * button._push).normalized()
	var touch := at - into * (button._face - button.travel - .003)
	var before := touch - into * .082
	var wrist := Basis.looking_at(into)
	var home := _right.global_transform
	Hands.set_pose(_right,self,"Sign 1")
	await _frames(5)
	var tip := wrist * _right.to_local(Hands.fingertip(_right))
	await _reach(before-tip,wrist,.68,_right,Vector3.UP*.104)
	# Desktop uses a tracked index tip while the controller points.
	for i in 10:
		var p := before.lerp(touch,smoothstep(0.,1.,(i+1.)/10.))
		_right.global_transform = Transform3D(wrist,p-tip)
		PushButton.fake_tips = [[p,p,_right]]
		await get_tree().process_frame
	await _frames(6)
	PushButton.fake_tips = []
	await _reach(before-tip,wrist,.26)
	Hands.clear_pose(_right,self)
	await _reach(home.origin,home.basis,.68,_right,Vector3.UP*.094)
	print("START ",_app.console.picks," won=",_app.console.won," ", Engine.get_process_frames())
	_check(_app.console.won, "three grips and a fingertip on START win the shift")

func _lunch_shift() -> void:
	await _rotate_control(0,.539,_left)
	await _trail([[.76,Vector3(168.386,1.207,-197.27),Vector3(168.657,1.054,-198.052),66.]])
	await _rotate_control(1,-.537,_right)
	await _trail([[.75,Vector3(168.445,1.239,-197.23),Vector3(168.365,.871,-198.04),67.]])
	await _rotate_control(2,.70,_left)
	await _trail([[1.35,Vector3(169.274,1.234,-197.19),Vector3(169.62,1.06,-198.03),65.]])
	await _start_button()

func _climate() -> void:
	var shell = _car._one.shell
	var cabin = _car._one.cabin
	var screen = shell.tops[shell.SCREEN]
	var front = _app.weather.climate.sky
	print("WINTER ", Engine.get_process_frames(), " hour ", snappedf(_app.house.solar_hour,.01),
			" air ", snappedf(front.temp,.1), " hidden ", snappedf(cabin.hidden(),.001),
			" upper_mm ", snappedf(screen.bulk*1000,.01), " wet ", snappedf(screen.water,.001),
			" lower_mm ", snappedf(shell.tops[shell.SCREEN_LOW].bulk*1000,.01),
			" screen_share ", _car._one.dashboard.screen_share(), " house ", snappedf(_app.weather.fall.frost,.001))

func _mark(title: String) -> void:
	super._mark(title)
	_climate()

func _drive(key: String) -> void:
	if key == "kwik": await _snow_glass()
	await super._drive(key)
	if key == "school" and not _fault:
		print("STORM VIEW ",Engine.get_process_frames()," ",_head.global_position)
		_climate()
		var here := _head.global_position
		var screen := _car.to_global(Vector3(-.25,1.11,-.74))
		await _move(1.28,_car.to_global(Vector3(-1.55,1.63,-1.47)),screen,65.)
		await _move(1.35,_car.to_global(Vector3(-1.32,1.72,-1.74)),screen,52.)
		await _pause(.89)
		await _move(1.53,here,_car.to_global(Vector3(-.23,1.14,.63)),67.)

# Position a tracked hand over the actual swept mesh. Leave snow removal to the brush.
var br
var local_car: Transform3D
var wrist_home: Transform3D
var old_brush: Transform3D

func _brush_point(x: float, z: float, above: float) -> Transform3D:
	# The sedan has a straight rack and a rolled rubber seal at the top.
	var y := .899 + .87 * (z+.952) + .067 * smoothstep(-.55,-.495,z)
	var root := Vector3(x, y, z)
	root.y += above
	var slope := Vector3(0., .74, -.673).normalized()
	var fwd := Vector3(1. if x < 0. else -1., 0., 0.)
	var axes := Basis(slope.cross(fwd),slope,fwd)
	return local_car*Transform3D(axes,root-axes*Vector3(0,-.062,.19))

func _brush_pose(x: float,z: float,above: float) -> Transform3D:
	return _brush_point(x,z,above)*wrist_home

func _snow_glass() -> void:
	br = _car._one.brush
	local_car = _car._one.prop.global_transform
	old_brush = br.tool.body.global_transform
	var shell = _car._one.shell
	var initial: float = shell.tops[shell.SCREEN].bulk
	wrist_home=Transform3D(Basis(Vector3.UP, PI)*Basis(Vector3.RIGHT,-.48)*Basis(Vector3.BACK,-.8),Vector3(0,.02,-.136))
	_right.global_transform = old_brush*wrist_home
	_down[_right]=true
	_app.grabber.take(_right,br.tool)
	var eye: Vector3
	for side: float in [-1.,1.]:
		eye=local_car*Vector3(side*1.105,1.59,-.77)
		var aim: Vector3=local_car*Vector3(side*.31,1.12,-.70)
		_place(eye,aim,68.)
		_right.global_transform = _brush_pose(side*.46,-.93,.23)
		await _frames(24)
		_check(br.tool.holder == _right, "keep the snowbrush in hand")
		await _curtain(false)
		await _frames(9)
		for band: float in [.115,.315,.524,.665]:
			var lift := _brush_pose(side*band,-.48,.12)
			var offset: Vector3 = _app.player.global_position - (eye - _head.position)
			var pose := _right.global_transform
			for j in 23:
				var t := smoothstep(0.,1.,(j+1.)/23.)
				_app.player.global_position = eye - _head.position + offset*(1.-t)
				var up := pose.interpolate_with(lift,t)
				up.origin.y += .088*sin(PI*t)
				_right.global_transform = up
				_head.global_basis = _head.global_basis.slerp(Basis.looking_at(aim+Vector3.UP*.08-eye),.075)
				await get_tree().process_frame
			for j in 33:
				var t := (j+1.)/33.
				var z := lerpf(-.48,-.985,smoothstep(0.,1.,t))
				var x := side*(band+.043*t)
				_right.global_transform = _brush_pose(x,z,.025 + .095*(1.-smoothstep(0.,.23,t)))
				_app.player.global_position = eye - _head.position + local_car.basis*Vector3(-side*.033*sin(t*PI),-.061*t,-.055*t)
				var aim2: Vector3 = local_car*Vector3(side*(.26+.16*band),1.13+.044*cos(t*PI),-.71+.035*cos(t*PI))
				_head.global_basis = _head.global_basis.slerp(Basis.looking_at(aim2-eye),.08)
				await get_tree().process_frame
		var away := _brush_pose(side*.57,-.94,.244)
		await _reach(away.origin,away.basis,.56)
		await _frames(15)
		await _curtain(true)
	_right.global_transform = old_brush*wrist_home
	await _frames(25)
	await _grip(false)
	_check(shell.tops[shell.SCREEN].bulk < maxf(.001, initial), "sweep the glass")
	_climate()
