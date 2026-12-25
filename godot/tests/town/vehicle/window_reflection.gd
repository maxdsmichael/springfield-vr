## Run in the practice lot with --fixed-fps 72 --script ... for ordinary
## glass, then add -- --pc-detail to exercise the reflected portrait.
## Add --driver-door for the generated sedan at 36 fps. Optional --sleeve-shots <prefix>.
extends SceneTree

class Car extends Node3D:
	var prop := MeshInstance3D.new()

class Yard extends Node3D:
	var player: Node3D
	var head: Camera3D
	var grabber: Node
	var opening := {"active": false}
	var family: Array[Node3D] = []
	var shells := {"paint": StandardMaterial3D.new()}

var checks := 0
var errors := 0
var _door: Node
var _detailed := "--pc-detail" in OS.get_cmdline_user_args()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _light_window(door: MeshInstance3D, surface: int, original: Material) -> void:
	var glass := door.get_active_material(surface)
	if _detailed:
		_check(glass is ShaderMaterial, "the PC drawing has washable glass")
		if glass is ShaderMaterial:
			glass.set_shader_parameter("daylight", 1.)
	else:
		_check(glass == original, "ordinary glass keeps its material")
		# A panel can identify its pane without using the portrait shader.
		door.set_meta("glass_surfaces", [surface])


func _car(yard: Yard, x: float) -> MeshInstance3D:
	var car := Car.new()
	yard.add_child(car)
	car.add_child(car.prop)
	car.position.x = x
	yard.family.append(car)
	var door := MeshInstance3D.new()
	door.name = "moving car door front left"
	car.prop.add_child(door)
	var pane := QuadMesh.new()
	pane.size = Vector2(1.1, .42)
	door.mesh = pane
	door.position = Vector3(-.78, 1.06, -.32)
	door.basis = Basis(Vector3.UP, -PI/2.) * Basis(Vector3.RIGHT, -.35)
	var wash = load("res://lib/car_wash.gd").new()
	car.add_child(wash)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("9cddea")
	pane.material = material
	door.set_meta("paints", [material])
	wash.setup(car.prop, [door], true)
	door.set_surface_override_material(0, door.get_meta("paints")[0])
	wash.dress_drawing()
	_light_window(door, 0, material)
	return car.prop


func _sedan(yard: Yard) -> MeshInstance3D:
	var room: Node = load("res://generated/town-front-porch/room.glb").instantiate()
	var car := Car.new()
	car.prop.free()
	car.prop = room.find_child("homers car", true, false)
	car.prop.get_parent().remove_child(car.prop)
	room.free()
	yard.add_child(car)
	yard.family.append(car)
	car.add_child(car.prop)
	car.prop.transform = load("res://town/vehicle/family_car.gd").SEAT
	var pane := car.prop.get_node("moving car door front left") as MeshInstance3D
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("9cddea")
	pane.set_meta("paints", [paint])
	var wash = load("res://lib/car_wash.gd").new()
	car.add_child(wash)
	wash.setup(car.prop, [pane], true)
	pane.set_surface_override_material(0, pane.mesh.surface_get_material(0))
	pane.set_surface_override_material(1, pane.get_meta("paints")[0])
	wash.dress_drawing()
	wash._masks_ready()
	var coat = wash._coats[pane]
	wash._fill(coat, Color.BLACK)
	coat.texture.update(wash._picture(coat))
	_light_window(pane, 1, paint)
	var extra: Dictionary = pane.get_meta("extras")
	var h: Array = extra.hinge
	_door = load("res://lib/interact/door.gd").new()
	pane.add_child(_door)
	_door.build(Vector3(h[0],h[2],-h[1]), Vector3(h[3],h[5],-h[4]), extra.swing, car)
	_door.setup(0.)
	return car.prop


func _shot(reflection: Node, label: String) -> void:
	await create_timer(0.).timeout  # after the sleeve and window process callbacks
	var live: Node3D = reflection._town.player.get_node("Santa sleeves")
	for j in live._wrists.size():
		var arm: MeshInstance3D = live._panels[2*j]
		var fore: MeshInstance3D = live._panels[2*j+1]
		var wrist: Vector3 = live._wrists[j].to_global(Vector3(0,0,.112))
		_check(arm.to_global(Vector3.BACK*.31).distance_to(fore.global_position) < .001, label + " at elbow")
		_check(fore.to_global(Vector3.BACK*.31).distance_to(wrist) < .001, label + " at cuff")
		_check(arm.basis.z.length() < 1.21 and fore.basis.z.length() < 1.21, label + " within reach")
	var args := OS.get_cmdline_user_args()
	if not "--sleeve-shots" in args or DisplayServer.get_name() == "headless":
		return
	var path := args[args.find("--sleeve-shots") + 1] + label
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(path + ".png") == OK, "save " + label)
	_check(reflection._view.get_texture().get_image().save_png(path + "-glass.png") == OK, "save portrait " + label)


func _open(yard: Yard, reflection: Node, suit: Node) -> void:
	var player := yard.player
	var hand: XRController3D = player.right
	var handle: Node3D = _door.knobs[0]
	suit.wear(true)
	player.global_transform = Transform3D(Basis(Vector3.UP,-PI/2.), Vector3(-1.60, 0., -.10))
	yard.head.look_at(handle.global_position + Vector3.UP * .198)
	yard.head.fov = 71.
	var yaw := Basis(Vector3.UP, yard.head.global_rotation.y)
	var play: Node = load("res://tests/town/santa_play.gd").new()
	yard.add_child(play)
	play._head = yard.head
	player.left.global_transform = play._rest(-1.)
	hand.global_transform = play._rest(1.)
	await _frames(17)
	await _shot(reflection, "rest")
	var live: Node3D = player.get_node("Santa sleeves")
	var facing := live.global_basis
	var fore: MeshInstance3D = live._panels[live._sides.find(1.)*2+1]
	var folded := fore.get_blend_shape_value(0)
	var reach := Transform3D(yaw * Basis(Vector3.RIGHT,-.72), handle.global_position - Vector3.RIGHT * .075)
	var rest := hand.global_transform
	for i in 25:
		var t := (i + 1.) / 25.
		var pose := rest.interpolate_with(reach, smoothstep(0.,1.,t + .066 * sin(PI * t)))
		pose.origin.y += .047 * sin(PI * t)
		hand.global_transform = pose
		await process_frame
		if i in [5, 10, 15, 20]:
			await _shot(reflection, "reach-%02d" % i)
	var hands = load("res://lib/hands.gd")
	hands.set_pose(hand, _door, hands.HOLDING)
	await _frames(6)
	await _shot(reflection, "handle")
	_check(facing.z.angle_to(live.global_basis.z) > .20, "reaching shoulder rolls forward")
	_check(fore.get_blend_shape_value(0) < folded - .10, "the inside folds ease out")
	var closed: Vector3 = reflection._camera.position
	_check(closed.y < -.25 and closed.z > 1., "oblique view from behind the sloping window")
	_door.stays = true  # hold each angle for the 18 Hz portrait
	for angle: int in [5, 12, 21, 30]:
		_door.set_angle(deg_to_rad(angle))
		await process_frame
		hand.global_position = handle.global_position - Vector3.RIGHT * .075
		await _frames(5)
		await _shot(reflection, "open-%02d" % angle)
		_check(absf(rad_to_deg(_door.angle()) - angle) < 1., "leaf reaches " + str(angle))
		_check(reflection._camera.position.distance_to(closed) > .05, "portrait follows the moving glass")
	hands.clear_pose(hand, _door)


func _compare(yard: Yard, mirror: Node, glass: Node, coat: MeshInstance3D) -> void:
	# The room mirror, the exterior glass and the live player should agree
	# even when the hands have a parcel and mitten on different sides.
	var live: Node3D = yard.player.get_node("Santa sleeves")
	var other: Node3D = mirror._refl_torso.get_node("Santa sleeves")
	var head: Transform3D = mirror.head_pose(yard.head.global_transform)
	var flip := Transform3D(Basis.FLIP_X, Vector3(-1.56,0,0))
	mirror._refl_head.global_transform = flip * head
	mirror._refl_torso.global_transform = flip * mirror.torso_pose(head)
	mirror._refl_root.show()
	await _frames(9)
	_check(coat.global_transform.is_equal_approx(flip * live.global_transform), "reflected coat follows the live shoulders")
	var jacket: Transform3D = glass._copies[coat].transform
	for i in live._panels.size():
		var sleeve: MeshInstance3D = live._panels[i]
		var copy: MeshInstance3D = glass._copies[sleeve]
		var reflected: MeshInstance3D = other._panels[i]
		_check(sleeve.get_blend_shape_count() == 1 and sleeve.mesh == copy.mesh and sleeve.mesh == reflected.mesh,
				"shared fitted sleeve " + str(i))
		_check(copy.visible and copy.transform.is_equal_approx(jacket * sleeve.transform), "same elbow in car " + str(i))
		_check(reflected.global_transform.is_equal_approx(flip * sleeve.global_transform), "same elbow in room " + str(i))
		var bend := sleeve.get_blend_shape_value(0)
		_check(is_equal_approx(copy.get_blend_shape_value(0),bend) and is_equal_approx(reflected.get_blend_shape_value(0),bend),
				"same cloth gathering " + str(i))
	mirror._refl_root.hide()
	_check(not other.is_processing(), "reflected sleeves stop with the mirror")


func _steer(lot: Node, suit: Node) -> void:
	# Use the practice wheel and collision hands, with the family sedan's
	# column tilt. Glance out the side window at full steering lock.
	var car: Node3D = lot.car
	var player: Node3D = lot.player
	var live: Node3D = player.get_node("Santa sleeves")
	var grip = load("res://town/vehicle/desktop_grip.gd").new()
	car.wheel.ring = load("res://town/vehicle/family_car.gd").RIM
	car.wheel._rest = Transform3D(Basis(Vector3.RIGHT,deg_to_rad(-11.)),Vector3(-.42,.813,-.381))
	var seat := Transform3D(car.global_basis, car.to_global(Vector3(-.42,1.10,-.08)))
	player.seat_eye = seat.origin
	player.seat_yaw = car.global_rotation.y
	player.seated = true
	player.global_transform = seat.translated_local(-player.head.position)
	suit.wear(true)
	grip.enter(car, player)
	for lock: float in [-1., 0., 1.]:
		player.head.rotation = Vector3(-.2, .98*lock, 0.)
		car._steer = lock
		for i in 12:
			grip.step(car, player)
			await process_frame
		await create_timer(0.).timeout
		_check(live.global_basis.is_equal_approx(seat.basis), "a glance keeps the shoulders in the seat")
		for i in live._wrists.size():
			var fore: MeshInstance3D = live._panels[2*i+1]
			var elbow := seat.inverse() * fore.global_position
			_check(live.above_seat(elbow).is_equal_approx(elbow), "the elbow stays above the seat")
			var cuff: Vector3 = live._wrists[i].to_global(Vector3(0,0,.112))
			_check(fore.to_global(Vector3.BACK*.31).distance_to(cuff) < .001, "the sleeve follows the rim grip")
	grip.leave(car, player)
	suit.wear(false)


func _hang(player: Node3D, live: Node3D) -> void:
	# Pass each wrist through the old down-and-out bend direction. The
	# elbow used to reverse sides on the very next frame.
	var last := PackedVector3Array()
	last.resize(2*live._wrists.size())
	var jump := 0.
	var roll := 0.
	player.head.rotation = Vector3.ZERO
	var palm := Basis(Vector3.RIGHT,-1.08)
	for step in 19:
		for side: float in [-1.,1.]:
			var hand: XRController3D = player.left if side < 0. else player.right
			var down := Vector3(side*(.54 + .026*(step-9)), -1., .53).normalized()
			var wrist := Vector3(side*.161,-.293,.135) + down*.42
			var at := wrist - palm * Vector3(side*.009,0,.112)
			hand.transform = Transform3D(palm, player.head.position + at)
		await _frames(2 if step else 12)
		for i in live._wrists.size():
			var fore: MeshInstance3D = live._panels[2*i+1]
			if step:
				jump = maxf(jump,last[2*i].distance_to(fore.position))
				roll = maxf(roll,last[2*i+1].angle_to(fore.basis.y))
			last[2*i] = fore.position
			last[2*i+1] = fore.basis.y
	_check(jump < .032 and roll < deg_to_rad(15.), "smooth hanging elbows and sleeves on both sides")


func _run() -> void:
	var lot = load("res://town/vehicle/sandbox.tscn").instantiate()
	root.add_child(lot)
	var yard := Yard.new()
	root.add_child(yard)
	yard.player = lot.player
	yard.grabber = lot.grabber
	yard.head = lot.player.head
	lot.player.body.enabled = false
	lot.car.go(Transform3D(Basis(Vector3.UP,.57), Vector3(-16,0,-9)))  # away from the two parked cars
	var first := _sedan(yard) if "--driver-door" in OS.get_cmdline_user_args() else _car(yard, 0.)
	var second := _car(yard, -8.)
	yard.shells.paint.vertex_color_use_as_albedo = true
	yard.shells.paint.vertex_color_is_srgb = true
	var mirror = load("res://behaviours/mirror.gd").new()
	yard.add_child(mirror)
	mirror.set_process(false)
	mirror.set_physics_process(false)
	mirror.app = yard
	mirror.glass_mesh = first
	mirror.add_to_group("mirrors")
	mirror._shader = mirror.shaders()[0]
	mirror._build_reflected_avatars()
	mirror._refl_root.hide()
	var left = mirror._refl_hands[0]
	var fingers = load("res://lib/hands.gd").fingers(left.controller)
	var pattern = load("res://lib/winter_mitten.gd").new()
	fingers.mitten = pattern.sew(fingers, yard.shells.paint)
	fingers.mitten.hide()
	left.source.get_parent().add_child(fingers.mitten)
	fingers.mitten.skeleton = left.source.skeleton
	var suit = load("res://town/christmas/costume/suit.gd").new()
	yard.add_child(suit)
	suit.setup(yard)
	var stop = load("res://town/christmas/parcels/stop.gd").new()
	yard.add_child(stop)
	stop.setup(yard, {"id":"test", "color":Color("df2340"), "to":"Delivery"}, Transform3D.IDENTITY)
	var reflection = load("res://town/vehicle/window_reflection.gd").new()
	yard.add_child(reflection)
	reflection.setup(yard, [stop])
	if not _detailed:
		# Stand close enough to wake the PC effect and change costume there.
		# The room mirror still dresses the player without a car viewport.
		lot.player.global_transform = Transform3D(Basis.IDENTITY, Vector3(-1.86, 0., -.32))
		yard.head.look_at(Vector3(-.78, 1.12, -.32))
		suit.wear(true)
		await _frames(20)
		_check(mirror._refl_head.has_node("Santa hat") and mirror._refl_head.get_node("Santa hat").visible,
				"room mirror still has the costume")
		_check(reflection._window.is_empty() and reflection._nearest == null, "ordinary glass never selects a portrait")
		_check(reflection._view == null and reflection._copies.is_empty() and reflection._gifts.is_empty(), "no avatar copies or viewport")
		_check(not reflection.is_processing() and reflection.get_child_count() == 0, "no window scan or update")
		suit.wear(false)
		print("STANDARD GLASS checks=", checks, " failures=", errors)
		quit(int(errors > 0))
		return
	_check(reflection._window.size() == 2 and reflection._view != null, "find both cars' glass")
	if not reflection._view:
		quit(1)
		return
	_check(reflection._view.world_3d != yard.get_world_3d() and reflection._view.size == Vector2i(256, 256), "only a small isolated portrait")
	_check(not reflection.is_processing(), "sleeps away from the windows")
	if _door:
		await _open(yard, reflection, suit)
		print("DRIVER DOOR checks=", checks, " failures=", errors)
		quit(int(errors > 0))
		return
	lot.player.global_transform = Transform3D(Basis.IDENTITY, Vector3(-1.86, 0., -.32))
	yard.head.look_at(Vector3(-.78, 1.12, -.32))
	var palm := Basis.looking_at(Vector3.RIGHT)
	lot.player.left.transform = Transform3D(palm, Vector3(.31, 1.2, -.27))
	lot.player.right.transform = Transform3D(palm, Vector3(.38, 1.22, .25))
	await _frames(20)
	_check(reflection._nearest == first and reflection._plane.w > 0., "wake by first window")
	_check(reflection._copies[mirror._refl_head.get_node("Face")].visible, "ordinary avatar")
	var shirt_centre: float = reflection._plane.z
	var hat: MeshInstance3D = mirror._refl_head.get_node("Santa hat")
	var coat: MeshInstance3D = mirror._refl_torso.get_node("Santa coat")
	_check(not reflection._copies[hat].visible and not reflection._gifts[stop.gift].visible, "no costume or free-floating gift")
	suit.wear(true)
	stop.pack(Transform3D(Basis.IDENTITY, lot.player.right.global_position + Vector3(.14, -.04, 0.)), true, true)
	yard.grabber.squeeze = func(hand: XRController3D, _threshold: float) -> bool: return hand == lot.player.right
	yard.grabber.take(lot.player.right, stop.gift)
	await _frames(12)
	_check(reflection._copies[hat].visible and reflection._copies[coat].visible, "hat and coat follow wardrobe")
	_check(reflection._plane.z < shirt_centre - .2, "show down to the hem of the longer coat")
	_check(reflection._gifts[stop.gift].visible and reflection._gifts[stop.gift].mesh == stop.gift.looks.mesh, "same parcel in hand and glass")
	var position: Vector3 = reflection._gifts[stop.gift].position
	_check(position.z > .15 and absf(position.x) < .6, "held parcel appears in front of the coat")
	_check(mirror._refl_hands.size() == 2 and not mirror._refl_root.visible, "both hands without waking a room mirror")
	for pair: Dictionary in mirror._refl_hands:
		var copy: MeshInstance3D = reflection._copies[pair.source]
		_check(copy.visible and copy.skin == pair.source.skin, "share the tracked hand skin")
	left.source.hide()
	fingers.mitten.show()
	await _frames(8)
	_check(reflection._copies[fingers.mitten].visible and not reflection._copies[left.source].visible, "a mitten replaces the bare hand")
	await _compare(yard, mirror, reflection, coat)
	yard.grabber.squeeze = func(_hand: XRController3D, _threshold: float) -> bool: return false
	yard.grabber.release(lot.player.right)
	suit.wear(false)
	await _frames(10)
	_check(not reflection._copies[hat].visible and not reflection._gifts[stop.gift].visible, "release and undress")
	var live: Node3D = yard.player.get_node("Santa sleeves")
	_check(not live.is_processing() and not reflection._copies[live._panels[0]].visible, "packed sleeves sleep in both views")
	lot.player.global_position.x -= 8.
	await _frames(20)
	_check(reflection._nearest == second and reflection._window[first][0].get_shader_parameter("player_plane") == Vector4.ZERO,
			"only the nearest car borrows the portrait")
	lot.player.global_position.x -= 3.
	await _frames(20)
	_check(not reflection.is_processing() and reflection._plane == Vector4.ZERO, "leave the car to sleep")
	lot.player.global_position.x += 3.
	await _frames(20)
	_check(reflection.is_processing() and reflection._nearest == second, "come back into range")
	yard.head.rotate_y(PI)
	await _frames(20)
	_check(not reflection.is_processing() and reflection._view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "look away to sleep")
	suit.wear(true)
	await _hang(lot.player, live)
	await _steer(lot, suit)
	print("CAR GLASS checks=", checks, " failures=", errors)
	quit(int(errors > 0))
