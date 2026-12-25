# --headless --xr-mode off --fixed-fps 72 --script res://tests/town/vehicle/heater.gd
# Real dashboard, hazard switch, desktop pointer and grabber. No town build.
extends SceneTree

const EYE := Vector3(-.42, 1.10, -.08)

class Rig extends Node3D:
	var prop := Node3D.new()
	var dashboard: RefCounted
	var _one: Node = self
	var wheel := {"others": []}
	var bodies: Array[CollisionObject3D] = []
	var grabber: Node
	var desktop_grip: RefCounted

var checks := 0
var errors := 0
var grip := false
var ticks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(what)


func _frames(n := 3) -> void:
	for i in n:
		await process_frame


func _fit(rig: Rig, hazard: Node3D) -> void:
	var dash := rig.dashboard
	var at: Vector3 = dash.heat.part.position
	var mesh: Mesh = rig.prop.get_node("dashboard and instruments").mesh
	var data := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var colours: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var meter := AABB(at,Vector3.ZERO)
	var bands := {}
	var symbols := [0,0,0,0,0]
	var near_rim := 1.0
	var far_rim := 0.0
	for i in vertices.size():
		var p := vertices[i]
		var offset: Vector3 = p - dash.mode.part.position
		if offset.z > .010 and offset.length() < .034 and uv[i].y > .9:
			var r := Vector2(offset.x, offset.y).length()
			near_rim = minf(near_rim, r)
			far_rim = maxf(far_rim, r)
			var sector: int = roundi(atan2(offset.x,offset.y)/dash.MODE_STEP) + dash.FLOOR
			if sector >= 0 and sector < symbols.size():
				symbols[sector] += 1
		if p.x > -.02 or p.y > .71 or p.y < .63 or p.z < -.474:
			continue
		meter = meter.expand(p)
		if absf(uv[i].y - .79) < .001:
			bands[colours[i]] = true
	_check(bands.size() == dash.HEAT_BANDS.size(), "all thirteen backlit colour sectors on the fixed scale")
	_check(meter.position.y > .636 and meter.end.y < .704 and meter.end.x < -.018, "scale clears trim and speaker")
	_check(meter.position.x > -.106 and meter.size.x > .063, "full size bezel clears hazard bay")
	_check(symbols.min() > 20, "all five airflow symbols are backlit on the fixed panel")
	_check(near_rim >= .0208 and far_rim <= .0304, "MODE ink fits its raised bezel: %.2f..%.2f mm" % [near_rim*1e3,far_rim*1e3])
	var space := rig.get_world_3d().direct_space_state
	for i in symbols.size():
		var dir := Vector3.UP.rotated(Vector3.FORWARD, (i-dash.FLOOR)*dash.MODE_STEP)
		var centre: Vector3 = dash.mode.part.position + dir*.0255 + Vector3.BACK*.01035
		var sight := PhysicsRayQueryParameters3D.create(rig.prop.to_global(EYE), rig.prop.to_global(centre))
		_check(space.intersect_ray(sight).is_empty(), "driver sees mode symbol %d past the cap" % i)
	for part: Node3D in [dash.heat.part, dash.mode.part, dash.vent.part, hazard]:
		for shift in [-.012, 0., .012]:
			var from := rig.prop.to_global(EYE + Vector3(shift,0,0))
			var ray := PhysicsRayQueryParameters3D.create(from, part.global_position)
			var hit := space.intersect_ray(ray)
			_check(not hit.is_empty() and hit.collider.get_parent() == part, "unobstructed driver click on " + part.name)


func _wheel(travel: Node, dial: Node, twist: float) -> void:
	var player: Node = travel._player
	var space: PhysicsDirectSpaceState3D = player.head.get_world_3d().direct_space_state
	player.head.look_at(dial.part.global_position)
	travel._pick = true
	travel._desktop(space)
	await _frames()
	_check(player.grabber.held(player.right) == dial, "desktop click selects " + dial.part.name)
	travel._wrist = twist
	travel._desktop(space)
	await _frames()
	travel._grab = false
	await _frames()
	travel._desktop(space)


func _exercise(sedan: bool) -> void:
	var rig := Rig.new()
	root.add_child(rig)
	rig.add_child(rig.prop)
	rig.prop.transform = Transform3D(Basis(Vector3.UP,.74), Vector3(7,-.34,15))
	var dash = load("res://lib/car_dashboard.gd").new(sedan)
	rig.dashboard = dash
	dash.build(rig.prop)
	var hazard = load("res://town/vehicle/hazards.gd").new()
	rig.add_child(hazard)
	hazard.set_physics_process(false)
	hazard.add_child(hazard._relay)
	hazard._car = rig
	hazard._switch()
	var heat = dash.heat
	var air = dash.vent
	var player = load("res://player.gd").new()
	var right := XRController3D.new()
	rig.add_child(right)
	player.right = right
	player.left = XRController3D.new()
	rig.add_child(player.left)
	player.head = XRCamera3D.new()
	rig.add_child(player.head)
	var grabber = load("res://lib/interact/grabber.gd").new()
	rig.add_child(grabber)
	grabber.hands.append(right)
	player.grabber = grabber
	var travel = load("res://town/travel/travel.gd").new()
	travel._player = player
	travel._keyboard = travel.Keyboard.new()
	travel._build_pointer()
	travel._driving = true
	grabber.squeeze = func(_c: XRController3D, _threshold: float) -> bool: return grip or travel._grab
	await physics_frame
	await physics_frame
	_fit(rig,hazard.button.part)
	_check(heat.part.position.is_equal_approx(Vector3(-.055,.67,-.461)) and heat.axis == Vector3.FORWARD, "HEAT centre and axis")
	_check(air.part.position.is_equal_approx(Vector3(.097,.67,-.461)), "AIR clears MODE on the right")
	_check(dash.mode.part.position.is_equal_approx(Vector3(.019,.67,-.461)) and dash.air_mode() == dash.FLOOR, "MODE starts at the footwells")
	_check(is_equal_approx(heat.angle,-1.05) and heat.share() < .2, "cool start")
	heat.turned.connect(func(_way: int) -> void: ticks += 1)
	ticks = 0
	right.global_transform = Transform3D(rig.prop.global_basis,heat.part.global_position)
	grip = true
	await _frames()
	_check(grabber.held(right) == heat, "right hand takes HEAT")
	for i in 12:
		right.global_basis = rig.prop.global_basis * Basis(Vector3.FORWARD,.15*(i+1))
		await _frames(1)
	grip = false
	await _frames()
	_check(is_equal_approx(heat.angle,1.6) and heat.share() == 1. and ticks > 6, "one wrist turn reaches hot and stays there")
	_check(heat.part.basis.y.x > .99 and is_zero_approx(air.angle), "index points to red, AIR untouched")
	player.head.global_position = rig.prop.to_global(EYE)
	for dial in [air, heat, dash.mode]:
		await _wheel(travel, dial, -.9 if dial == heat else .9)    # two wheel notches
	_check(is_equal_approx(heat.angle,.25) and is_equal_approx(air.angle,1.35) and dash._louvers.rotation.x > .1, "mouse wrist turns both controls independently")
	_check(dash.air_mode() == dash.DEFROST and dash.screen_share() == 1.0, "two wheel notches select full defrost")
	for step in [dash.MIX, dash.FLOOR, dash.BI_LEVEL, dash.PANEL]:
		await _wheel(travel, dash.mode, -.45)
		_check(dash.air_mode() == step and is_equal_approx(dash.mode.angle, (step-dash.FLOOR)*dash.MODE_STEP), "one wheel notch selects mode %d" % step)
		_check(dash.screen_share() == (.5 if step == dash.MIX else 0.0), "glass air share in mode %d" % step)
	dash.tidy()
	_check(is_equal_approx(heat.angle,-1.05) and heat.part.basis.y.x < -.8 and is_zero_approx(dash._louvers.rotation.x), "Tidy restores cool and levels vents")
	_check(dash.air_mode() == dash.FLOOR and is_zero_approx(dash.mode.angle), "Tidy resets MODE")
	travel._keyboard.free()
	travel.free()
	player.free()
	rig.free()


# Test the existing palm-first approach with the player's full collision
# hand. An open index can be closer to the next control than the palm.
func _cabin_grip() -> void:
	var rig := Rig.new()
	root.add_child(rig)
	rig.add_child(rig.prop)
	rig.transform = Transform3D(Basis(Vector3.UP,.74), Vector3(7,-.34,15))
	rig.prop.position.z = -.0635
	var dash = load("res://lib/car_dashboard.gd").new(true)
	rig.dashboard = dash
	dash.build(rig.prop)
	rig.wheel.part = rig.prop
	rig.set_meta("town_driver", rig)
	rig.set_meta("hazards", rig)
	rig.desktop_grip = load("res://town/vehicle/desktop_grip.gd").new()
	var player = load("res://player.gd").new()
	var grab = load("res://lib/interact/grabber.gd").new()
	rig.grabber = grab
	var ink := ShaderMaterial.new()
	ink.shader = load("res://shaders/ink.gdshader")
	player.build(ink, grab)
	rig.add_child(player)
	player.body.enabled = false
	grab.hands = player.hands
	rig.add_child(grab)
	var play = load("res://tests/town/santa_play.gd").new()
	rig.add_child(play)
	play._app = rig
	play._car = rig
	play._head = player.head
	play._right = player.right
	play._left = player.left
	player.head.position = EYE
	player.right.position = Vector3(-.27,.86,-.39)
	player.left.position = Vector3(-.57,.86,-.39)
	grab.squeeze = func(c: XRController3D, _threshold: float) -> bool: return play._down.get(c,false)
	var cabin = play.Cabin.new(play)
	cabin._eye = player.head.global_position
	for dial in [dash.mode, dash.heat]:
		dial.taken.connect(dash.hold_heat.bind(grab))
	await _frames()
	await cabin.turn(dash.vent, 1.32, "vent direction")
	_check(absf(dash.vent.angle-1.32) < .05 and is_zero_approx(dash.mode.angle), "the palm on AIR does not move MODE")
	await cabin.turn(dash.mode, dash.mode.high, "defrost")
	_check(dash.air_mode() == dash.DEFROST and is_equal_approx(dash.heat.angle, dash.COOL), "the palm on MODE does not move HEAT")
	_check(cabin._errors == 0, "both real-hand turns took the intended knob")
	rig.free()


func _run() -> void:
	await _exercise(true)
	await _exercise(false)
	await _cabin_grip()
	print("HEATER checks=", checks, " failures=", errors)
	quit(1 if errors else 0)
