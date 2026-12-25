# --headless --xr-mode off --fixed-fps 60 --script res://tests/town/vehicle/hazards.gd
# Use the real PC body and lamp drawings, without loading the whole town.
# To save ten views remove --headless and append -- --switch-previews <existing folder>.
extends SceneTree

class Rig extends Node3D:
	signal tidying
	var sedan: bool
	var driven := true
	var _steer := 0.
	var prop: MeshInstance3D
	var dashboard: RefCounted
	var wheel: Node
	var bodies: Array[CollisionObject3D] = []
	var _head_lenses: MeshInstance3D
	var _tail_lenses: MeshInstance3D
	var _one: Node = self
	var app: Node = self
	var house: Node = self
	var car: Node = self
	var frame: Node3D


var errors := 0
var completed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, action: String) -> void:
	if not ok:
		errors += 1
		push_error(action)


func _press(button: Node) -> void:
	var buttons = load("res://lib/interact/push_button.gd")
	for distance: float in [.05, -.012, .05]:
		var point: Vector3 = button._out_at() + button.part.global_basis.z * (button._face + distance)
		buttons.fake_tips = [[point, point]]
		for i in 3:
			await process_frame
	buttons.fake_tips = []


# Use the actual neighbouring controls including their collision shapes.
func _dashboard(rig: Rig, family: Script) -> Node:
	var dash := rig.dashboard
	rig.frame = rig.prop
	dash.build(rig.prop)
	dash.wheel(rig.prop, Vector3(-.42, .813, -.381), Basis(Vector3.RIGHT, deg_to_rad(-11.)))
	for body in rig.prop.get_node("steering wheel").find_children("*", "StaticBody3D", false, false):
		body.free()
	dash.washer(rig.prop)
	dash.headlights(rig.prop)
	var radio = load("res://lib/car_radio.gd").new()
	radio.position = Vector3(-.03, .797, -.485)
	rig.prop.add_child(radio)
	for node in [radio.programme, radio.hiss, radio._hush]:
		radio.add_child(node)
	var trim = load("res://lib/car_trim.gd")
	dash.radio_face(radio)
	for i in radio.CALLS.size():
		trim.solid(dash.station_key(radio, radio.CALLS[i], i))
	trim.solid(dash.radio_dial(radio, "volume", -.141))
	trim.solid(dash.radio_dial(radio, "tuning", .141))
	var dash_car = family.new()
	dash_car._one = rig
	dash_car.prop = rig.prop
	for child: Node in [dash_car.base, dash_car.cargo, dash_car._rests]:
		dash_car.add_child(child)
	dash_car._make_key()
	rig.add_child(dash_car)
	var wipers = load("res://town/vehicle/wiper_switch.gd").new()
	return wipers.install(rig)


func _fit(rig: Rig, signals: Node, wipers: Node) -> void:
	var eye := Vector3(-.42, 1.10, -.08)
	var key: Node3D = signals.button.part
	var socket: Node3D = key.get_parent()
	var shape: MeshInstance3D = socket.get_node("Hazard socket")
	var box: AABB = shape.transform * shape.get_aabb()
	var moving: AABB = key.transform * key.get_aabb()
	_check(moving.position.z - signals.button.travel > .002, "bottom of stroke clears the fixed plate")
	_check(moving.size.x <= .062 and moving.size.y <= .046, "at least a millimetre of clearance in the 64 by 48 mm sleeve")
	_check(moving.end.z - box.end.z < .003, "face lies within 3 mm of bezel at rest")
	_check(box.end.x + socket.position.x < -.106 and box.end.y + socket.position.y < .704, "clear speaker and upper trim")
	_check(box.position.x + socket.position.x > -.197 and box.position.y + socket.position.y > .636, "inside lower trim")
	# The wheel's collision is removed for the hands. Check the driver's
	# view of every word against the real rim and dashboard triangles.
	var drawings: Array[StaticBody3D] = []
	for title: String in ["dashboard and instruments", "steering wheel", "moving washer", "moving wiper switch"]:
		var part := rig.prop.find_child(title, true, false) as MeshInstance3D
		var body := StaticBody3D.new()
		body.collision_layer = 1 << 28
		body.collision_mask = 0
		var skin := CollisionShape3D.new()
		skin.shape = part.mesh.create_trimesh_shape()
		body.add_child(skin)
		part.add_child(body)
		drawings.append(body)
	await physics_frame
	await physics_frame
	var space := rig.get_world_3d().direct_space_state
	var plate: Node3D = wipers.part.get_parent()
	for word: Vector3 in [Vector3(-38,18,9),Vector3(-13,31,12),Vector3(12,31,9),Vector3(37,17,12),Vector3(0,-30,18)]:
		for side in [-1,0,1]:
			for shift in [-.032, .032]:
				for edge in [-3.,3.]:
					var at := plate.to_global(Vector3(word.x + side*word.z, word.y+edge, 5.5) * .001)
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye + Vector3.RIGHT*shift, at, 1 << 28))
					_check(hit.is_empty(), "wiper label visible at %s, blocked by %s" % [at, "" if hit.is_empty() else hit.collider.get_parent().name])
	for body in drawings:
		body.free()
	for control: Node in [signals.button, wipers]:
		var face: Node3D = control.part
		var start := face.transform
		control.set_process(false)
		for end in 2:
			if control == wipers:
				control.turn_to(control.low if end == 0 else control.high)
			else:
				face.transform = start.translated_local(Vector3.FORWARD * control.travel * end)
			face.force_update_transform()
			await physics_frame
			await physics_frame
			for offset: Vector2 in [Vector2.ZERO, Vector2(-.016, .010), Vector2(.016, .010), Vector2(0, -.011)]:
				var target := Vector3(offset.x, offset.y, 0.)
				if control == wipers:
					target = target.limit_length(.015) + Vector3.BACK*.012
				var spot := face.to_global(target)
				var query := PhysicsRayQueryParameters3D.create(eye, spot + (spot - eye).normalized() * .05)
				var hit := space.intersect_ray(query)
				var part = hit.collider.get_meta("prop", null) if not hit.is_empty() and hit.collider.has_meta("prop") else null
				_check(part == face, "driver can click %s at %s, stop %d" % [face.name, offset, end])
		face.transform = start
		if control == wipers:
			control.turn_to(control.low)
		else:
			control.set_process(true)
	var args := OS.get_cmdline_user_args()
	var index := args.find("--switch-previews")
	if rig.sedan and DisplayServer.get_name() != "headless" and index >= 0 and index + 1 < args.size():
		await _views(rig, signals, wipers, args[index + 1])


func _views(rig: Rig, signals: Node, wipers: Node, path: String) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-36., -32., 0.)
	sun.light_energy = .76
	rig.add_child(sun)
	var eye := Camera3D.new()
	eye.near = .005
	eye.environment = Environment.new()
	eye.environment.background_mode = Environment.BG_COLOR
	eye.environment.background_color = Color("#B4CFD8")
	eye.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	eye.environment.ambient_light_color = Color("#D9DCF3")
	eye.environment.ambient_light_energy = .83
	rig.add_child(eye)
	eye.make_current()
	var face: Node3D = signals.button.part
	var at := face.global_position
	var start := face.transform
	signals.button.set_process(false)
	wipers.set_process(false)
	for view: Array in [["seat", Vector3(-.42, 1.1, -.08), at, 28.],
			["front", at + Vector3(0, .012, .28), at, 25.],
			["left", at + Vector3(-.11, .100, .18), at, 31.],
			["right", at + Vector3(.21, -.045, .16), at, 24.],
			["wiper", Vector3(-.57, .77, -.17), wipers.part.global_position, 35.]]:
		eye.global_position = view[1]
		eye.look_at(view[2])
		eye.fov = view[3]
		for down: int in 2:
			face.transform = start.translated_local(Vector3.FORWARD * signals.button.travel * down)
			wipers.turn_to(wipers.low if down == 0 else wipers.high)
			signals._cap.set_shader_parameter("powered", down == 1)
			await process_frame
			await RenderingServer.frame_post_draw
			var file := path.path_join("%s-%d.png" % [view[0], down])
			_check(root.get_texture().get_image().save_png(file) == OK, "save " + file)
	face.transform = start
	wipers.turn_to(wipers.low)
	signals._cap.set_shader_parameter("powered", false)
	signals.button.set_process(true)


func _exercise(sedan: bool) -> void:
	var kind := "front-porch" if sedan else "garage"
	var parts = load("res://generated/pc_detail/%s.glb" % kind).instantiate()
	var rig := Rig.new()
	rig.sedan = sedan
	root.add_child(rig)
	rig.dashboard = load("res://lib/car_dashboard.gd").new(sedan)
	rig.wheel = load("res://lib/interact/turner.gd").new()
	rig.add_child(rig.wheel)
	rig.prop = MeshInstance3D.new()
	rig.add_child(rig.prop)
	var cut = load("res://town/vehicle/wheel_cut.gd")
	var family = load("res://town/vehicle/family_car.gd")
	rig.prop.mesh = cut.cut(parts.get_node("drawn_0004").mesh, family.PLACES)[0]
	rig._head_lenses = MeshInstance3D.new()
	rig._tail_lenses = MeshInstance3D.new()
	rig.prop.add_child(rig._head_lenses)
	rig.prop.add_child(rig._tail_lenses)
	rig._head_lenses.mesh = parts.get_node("drawn_0005").mesh
	rig._tail_lenses.mesh = parts.get_node("drawn_0006").mesh
	rig._head_lenses.position = Vector3(0, .594, -2.3025 if sedan else -2.3765)
	rig._tail_lenses.position = Vector3(0, .59, 2.264) if sedan else Vector3(0, .338, 2.457)
	parts.free()
	var wipers := _dashboard(rig, family)
	var signals = load("res://town/vehicle/hazards.gd").new()
	rig.add_child(signals)
	signals.setup(rig)
	await _fit(rig, signals, wipers)
	_check(not signals.is_physics_processing() and signals._relay.is_stopped(), "relay sleeps")
	for side: int in [-1, 1]:
		var lens: MeshInstance3D = signals._sides[side].get_node("Flashing lenses")
		var glass: PackedVector3Array = lens.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var front := 0
		var rear := 0
		var flank := 0
		for p in glass:
			_check(p.x * side > 0., "right side of car")
			if p.z < -2.20:
				front += 1
			elif p.z > 2.18:
				rear += 1
			else:
				flank += 1
		print(kind, " side ", side, " lens vertices ", [front, flank, rear])
		_check(front > 0 and rear > 0 and flank > 0, "lit front, side and rear glass")
	_check(rig.wheel.others.has(signals.button.part) and rig.bodies.size() == 1, "switch is reachable")
	rig.prop.transform = Transform3D(Basis(Vector3.UP, 1.6), Vector3(68, 1, 37))
	await _press(signals.button)
	_check(signals.active and signals.button.stays and signals.lit, "finger latches both sides")
	_check(signals._cap.get_shader_parameter("powered") == true, "switch backlight")
	signals.signal_turn(1)
	_check(signals._sides[-1].visible and signals._sides[1].visible and signals.turn == 0, "hazards override a turn")
	rig.driven = false
	await signals._relay.timeout
	_check(not signals.lit and not signals._sides[-1].visible and not signals._sides[1].visible, "both sides go dark")
	_check(signals._cap.get_shader_parameter("powered") == false, "backlight follows the relay")
	await signals._relay.timeout
	_check(signals.lit and signals.active and signals._sides[-1].visible and signals._sides[1].visible, "still flashing after exit")
	rig.driven = true
	await _press(signals.button)
	_check(not signals.active and not signals.button.stays and signals._relay.is_stopped(), "second press releases")
	for side: int in [-1, 1]:
		signals.signal_turn(side)
		_check(signals._sides[side].visible and not signals._sides[-side].visible, "signal one side")
		for angle: float in [-.5, 0., .2, 0., .45, .1]:
			rig._steer = angle * side
			await physics_frame
			await physics_frame
			_check(signals.turn == side, "ignore opposite turns and small corrections")
		rig._steer = .06 * side
		await physics_frame
		await physics_frame
		_check(not signals.lit and signals.turn == 0 and signals._relay.is_stopped(), "cancel after the turn")
	signals.signal_turn(1)
	rig.driven = false
	await physics_frame
	await physics_frame
	_check(signals.turn == 0, "turn signal cancelled on exit")
	signals.toggle()
	rig.tidying.emit()
	_check(not signals.active and not signals.lit and not signals.button.stays and signals._relay.is_stopped(), "tidy clears hazards")
	rig.free()
	completed += 1


func _run() -> void:
	await _exercise(true)
	await _exercise(false)
	_check(completed == 2, "both cars completed the test")
	print("Hazard failures: ", errors)
	quit(1 if errors else 0)
