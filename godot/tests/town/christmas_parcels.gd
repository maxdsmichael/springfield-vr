extends Node3D
## The town sedan's actual mesh, mounted lid and cargo, both controllers
## and the desktop hand. Runs without the rest of town or a headset.

const Round := preload("res://town/christmas/round.gd")
const Stop := preload("res://town/christmas/parcels/stop.gd")
var car := preload("res://town/vehicle/family_car.gd").new()
var _lid := Hinge.new()
var _liner := preload("res://town/vehicle/trunk_liner.gd").new()
var travel := preload("res://town/travel/travel.gd").new()
var trunk := preload("res://town/christmas/parcels/trunk.gd").new()
var visitors := preload("res://town/christmas/neighbors.gd").new()
var player := Player.new()
var grabber := HandGrabber.new()
var shells := {"paint": StandardMaterial3D.new()}
var _left := XRController3D.new()
var _right := XRController3D.new()
var _closed := {}
var _events: Array[String] = []
var _parcels := {}
var _failed := 0
var _count := 0


func _check(ok: bool, label: String) -> void:
	_count += 1
	if not ok:
		_failed += 1
		printerr("PARCEL FAIL ", label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _reach(hand: XRController3D, point: Vector3, close: bool) -> void:
	hand.global_transform = Transform3D(car.global_basis, point + car.global_basis.z * .09)
	_closed[hand] = close
	await _frames(5)


func _lift(hand: XRController3D, gift: Carried) -> void:
	await _reach(hand, gift.where(), false)
	await _reach(hand, gift.where(), true)
	_check(grabber.held(hand) == gift and not gift.body.freeze, "pick up a tagged gift")


func _move(hand: XRController3D, to: Vector3) -> void:
	var from := hand.global_position - car.global_basis.z * .09
	for i in 52:
		var t := (i + 1.) / 52.
		hand.global_position = from.lerp(to,t) + Vector3.UP * (.45 * sin(PI*t)) + car.global_basis.z*.09
		await _frames(1)
	await _frames(6)


func _offer(id: String, _hand: XRController3D) -> void:
	var parcel: Stop = _parcels[id]
	if parcel.in_reach(player.head.global_position, parcel.gift.where()):
		_events.append(id)
		parcel.receive(true)
	else:
		trunk.stow(Round.STOPS.keys().find(id))


func _sedan() -> void:
	var porch: Node3D = load("res://generated/town-front-porch/room.glb").instantiate()
	car.prop = porch.find_child("homers car", true, false)
	car.prop.get_parent().remove_child(car.prop)
	porch.free()
	add_child(car)
	car.transform = Transform3D(Basis(Vector3.UP,.28),Vector3(-1,0,3))
	car.add_child(car.prop)
	car.prop.transform = car.SEAT
	car.add_child(car.base)
	car.base.transform = car.SEAT
	car.base.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	car.base.freeze = true
	car.base.collision_layer = 0
	car.base.collision_mask = 0
	car.add_child(car._rests)
	car._view = RoomView.new()
	car.add_child(car._view)
	var panel := car.prop.get_node("moving car trunk") as MeshInstance3D
	var info: Dictionary = panel.get_meta("extras")
	var h: Array = info.hinge
	panel.add_child(_lid)
	_lid.build(Vector3(h[0],h[2],-h[1]), Vector3(h[3],h[5],-h[4]), info.swing, self)
	_lid.stay_open_within = deg_to_rad(5.)
	var skin := _lid.body.get_child(0) as CollisionShape3D
	skin.shape = panel.mesh.create_convex_shape()
	skin.position = Vector3.ZERO
	_lid.mount_on(car.base)
	_liner.fit(car.prop, _lid)
	car.leaves.append(_lid)
	car.bodies.append(_lid.body)
	car.add_child(car.cargo)
	car.size = Vector3(2.12,1.2,car.prop.mesh.get_aabb().size.z)
	car.center = Vector3(0,.85,-.0635)
	car.cargo.setup(car,[car.TRUNK])


func _ready() -> void:
	shells.paint.vertex_color_use_as_albedo = true
	shells.paint.vertex_color_is_srgb = true
	add_child(grabber)
	for hand in [_left, _right]:
		add_child(hand)
		grabber.hands.append(hand)
	grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return _closed.get(c, false)
	player.left = _left
	player.right = _right
	player.head = XRCamera3D.new()
	player.grabber = grabber
	add_child(player.head)
	travel._player = player
	travel._keyboard = travel.Keyboard.new()
	travel._flat = true
	travel._build_pointer()
	add_child(travel)
	travel.set_process_input(false)  # the fixture supplies its own mouse and hands
	travel.set_physics_process(false)
	set_meta("town_travel",travel)
	_sedan()
	add_child(visitors)
	visitors.setup()
	for id: String in Round.STOPS:
		var stop: Dictionary = Round.STOPS[id].duplicate()
		stop.id = id
		var parcel := Stop.new()
		add_child(parcel)
		parcel.position = Vector3(1.45 + 1.82*_parcels.size(), 0, 4.25)
		parcel.setup(self,stop,visitors.visit(stop,parcel.position,shells.paint))
		visitors.show_guest(id,1.)
		parcel.offered.connect(_offer)
		_parcels[id] = parcel
	car.prop.add_child(trunk)
	trunk.transform = car.SEAT.affine_inverse()
	trunk.setup(self,_parcels.values(),car)
	await _frames(3)
	_check(not trunk.latch.enabled, "no activity before acceptance")
	trunk.set_active(true)
	var first: Stop = _parcels.flanders
	var box := first.gift
	_check(not box.enabled and not box.body.visible, "no grabbing through a shut lid")
	await _frames(3)
	car.cargo.gather()
	_check(car.cargo.riders.size() == 6, "all six parcels are actual cargo")
	# Bounds of the built sedan's carpet, seat wall, tail panel and underside of the lid.
	var well := AABB(Vector3(-.623,.473,1.592),Vector3(1.246,.300,.575))
	var boxes: Array[AABB] = []
	for parcel: Stop in _parcels.values():
		var at := car.prop.global_transform.affine_inverse() * parcel.gift.body.global_transform
		var packed := at * parcel.gift.box
		var wrapping := at * (parcel.gift.looks as MeshInstance3D).get_aabb()
		_check(is_equal_approx(wrapping.position.y, well.position.y) and is_equal_approx(packed.position.y, well.position.y), "paper and collider rest on the carpet")
		_check(car.TRUNK.encloses(packed) and well.encloses(packed) and well.encloses(wrapping), "gift and bow clear the carpet, walls and underside of lid")
		_check(not boxes.any(func(other: AABB) -> bool: return wrapping.intersects(other)), "name tags clear adjacent gifts")
		boxes.append(wrapping)
	_check_trim(boxes)
	car.cargo.let_out()
	await _open()
	var args := OS.get_cmdline_user_args()
	if "--views" in args:
		await _views(args[args.find("--views") + 1])
		player.free()
		get_tree().quit()
		return
	for parcel: Stop in _parcels.values():
		var gift := parcel.gift
		_check(gift.enabled and gift.body.visible and gift.body.freeze and not gift.is_physics_processing(), "ready, asleep")
		_check(parcel.in_reach(parcel.to_global(Vector3(0,1.62,1.12)),parcel.palm.origin), "palm in reach")
		_check(not parcel.in_reach(parcel.to_global(Vector3(0,1.62,2.6)),parcel.palm.origin), "no remote handoffs")
		_check(not parcel.in_reach(parcel.to_global(Vector3(0,1.62,1.12)),parcel.palm.origin + Vector3.RIGHT), "no vicinity trigger")
	await _desktop(false)
	var home := box.where()
	await _lift(_left,box)
	await _move(_left,home + Vector3.UP*.34)
	_closed.clear()
	await _frames(5)
	_check(box.where().is_equal_approx(home) and _events.is_empty(), "dropped gift returns to its slot")
	await _lift(_right,box)
	await _reach(_left,box.where() + car.global_basis.x*.12,true)
	_check(box.second_holder == _left, "second hand helps")
	first.reset()
	await _frames(3)
	_check(grabber.holding.is_empty() and _events.is_empty(), "retire while carried in both hands")
	_closed.clear()
	trunk.stow(0)
	await _frames(4)
	await _lift(_left,box)
	var wrong: Stop = _parcels["row-03"]
	player.head.global_position = wrong.to_global(Vector3(0,1.6,1.04))
	await _move(_left,wrong.palm.origin)
	_closed.clear()
	await _frames(5)
	_check(_events.is_empty() and box.where().is_equal_approx(home), "wrong person cannot accept")
	await _lift(_right,box)
	await _move(_right,home + Vector3.UP*.3)
	player.head.global_position = first.to_global(Vector3(0,1.6,1.04))
	trunk.check_distance(player.head.global_position)
	await _frames(20)
	_check(_lid.angle() > .2 and _parcels.school.gift.body.visible, "packed gifts stay visible until the panel closes")
	await _move(_right,first.palm.origin)
	_check(_events.is_empty() and grabber.held(_right) == box, "lid closes behind the held gift")
	_check(not _parcels.school.gift.enabled, "other gifts stay inside the car")
	_closed.clear()
	await _frames(25)
	_check(_events == ["flanders"] and not box.enabled, "release into the intended open hand")
	_check(box.where().is_equal_approx(first.palm.origin) and box.body.freeze, "settles on receiving hand")
	_check(not Carried.astir.has(box) and not box.is_physics_processing(), "delivered gift sleeps")
	_check(not _liner.visible and not _liner._fixed.visible and not _liner._light.visible, "walking away closes the compartment and turns off the luggage lamp")
	get_tree().call_group(Holdable.GROUP, "tidy")
	await _frames(3)
	_check(box.where().is_equal_approx(first.palm.origin), "tidying keeps the delivered gift")
	_check(_lid.body.freeze and absf(_lid.angle()) < Hinge.LATCHED, "actual sedan lid shut after walking away")
	var school: Carried = _parcels.school.gift
	var packed := car.prop.to_local(school.where())
	car.driven = true
	await _frames(2)
	_check(not trunk.opened and not trunk.latch.enabled, "shut while driving")
	car.cargo.gather()
	_check(car.cargo.riders.size() == 5 and not box in car.cargo.riders, "five gifts ride, the delivered gift stays behind")
	car.global_position += Vector3(-2,0,0)
	car.rotation.y -= .45
	_lid.sync_mount()
	car.cargo.go(0.)
	_check(car.prop.to_local(school.where()).distance_to(packed) < .0001, "the real cargo moved with the car")
	car.cargo.let_out()
	car.driven = false
	await _frames(4)
	_check(trunk.latch.enabled, "latch available when parked")
	await _desktop()
	_check(not box.enabled and box.where().is_equal_approx(first.palm.origin), "delivered gift stays with its owner")
	car.driven = true
	await _frames(70)
	_check(not trunk.opened and not trunk.latch.enabled and absf(_lid.angle()) < Hinge.LATCHED, "a driver climbing in closes the real lid")
	car.driven = false
	await _frames(3)
	await _by_hand()
	first.reset()
	trunk.stow(0)
	await _play_grips()
	trunk.set_active(false)
	await _frames(3)
	car.cargo.gather()
	_check(car.cargo.riders.is_empty() and _lid.enabled, "a retired route leaves the trunk available for ordinary cargo")
	car.cargo.let_out()
	for sample in find_children("*", "AudioStreamPlayer3D", true, false):
		sample.stop()
	# The audio thread runs on wall time even when fixed-fps physics
	# finishes a whole walk in milliseconds. Let it drain the last rustle.
	for i in 16:
		if DisplayServer.get_name() == "headless":
			OS.delay_msec(14)
		await get_tree().process_frame
	player.free()
	print("CHRISTMAS PARCELS checks=", _count, " failures=", _failed)
	get_tree().quit(1 if _failed else 0)


func _check_trim(boxes: Array[AABB]) -> void:
	# The lid starts shut, so every triangle is in car coordinates. Include
	# the free space above the nearest row for the sleeve on the player's wrist.
	var hand := AABB(Vector3(-.623,.681,1.64), Vector3(1.246,.131,.527))
	var safe := true
	for piece: MeshInstance3D in [_liner._fixed, _liner.get_node("Lid lining"), _liner._light.get_node("Luggage lamp")]:
		var points: PackedVector3Array = (car.prop.global_transform.affine_inverse() * piece.global_transform) * piece.mesh.get_faces()
		for i in range(0, points.size(), 3):
			var face := AABB(points[i],Vector3.ZERO).expand(points[i+1]).expand(points[i+2]).grow(.0001)
			if piece == _liner._fixed and face.intersects(hand):
				safe = false
			for box in boxes:
				if face.intersects(box):
					safe = false
	_check(safe, "lining, lamp and latch clear the parcels and leave the wrist opening free")


func _open() -> void:
	_check(not _liner.visible and not _liner._light.visible, "closed trunk trim and lamp sleep")
	var rests: Array[Transform3D] = []
	for parcel: Stop in _parcels.values():
		rests.append(parcel.gift.body.global_transform)
	await _reach(_left,trunk.to_global(trunk.LATCH),false)
	await _reach(_left,trunk.to_global(trunk.LATCH),true)
	_closed.clear()
	var steady := true
	for step in ceili(Engine.physics_ticks_per_second*.82):
		await _frames(1)
		var i := 0
		for parcel: Stop in _parcels.values():
			steady = steady and parcel.gift.body.global_transform.is_equal_approx(rests[i])
			i += 1
	_check(steady, "opening the lid never lifts, slides or tilts a gift")
	_check(trunk.opened and trunk.ready_to_take and grabber.holding.is_empty(), "release the gold catch")
	_check(_lid.body.freeze and absf(_lid.angle() - _lid.high) < .001, "real lid stands at its actual stop")
	_check(_liner.visible and _liner._fixed.visible and _liner._light.visible, "the gold catch opens the lined compartment and lights the lamp")
	_check(trunk._handle.global_position.y > car.global_position.y + 1.45, "the gold grip rides up with the real lid")


func _by_hand() -> void:
	var lip := trunk.to_global(trunk.LATCH + Vector3.RIGHT*.42)
	await _reach(_left,lip,false)
	await _reach(_left,lip,true)
	_check(_lid.holder == _left, "grip the rolled lip away from the catch")
	var from := _left.global_position - _lid._pivot
	for i in 48:
		_left.global_position = _lid._pivot + Basis(_lid._axis,_lid.high*(i+1.)/48.) * from
		await _frames(1)
	await _frames(20)
	_closed.clear()
	await _frames(40)
	_check(trunk.ready_to_take and _lid.body.freeze, "raising the panel by hand also permits pickup")
	_check(_liner._light.is_visible_in_tree(), "manual opening lights the luggage lamp")
	_lid.tidy()
	await _frames(4)
	_check(not _liner.visible and not _liner._fixed.visible and not _liner._light.visible, "Tidy extinguishes the luggage lamp")
	_check(not trunk.ready_to_take and not trunk.opened and not _parcels.school.gift.enabled, "Tidy puts everything away")


# The wrist and reach used in the Santa longplay, including the back row.
func _play_grips() -> void:
	const Play := preload("res://tests/town/santa_play.gd")
	var cuff := preload("res://town/christmas/costume/tailor.gd").new().cuff().get_faces()
	var wrist := car.global_basis * Play.WRIST
	_right.global_transform = Transform3D(wrist, trunk.to_global(trunk.LATCH + Vector3(.04,.033,.09)))
	await _frames(3)
	_closed[_right] = true
	await _frames(7)
	_closed.clear()
	await _frames(60)
	_check(trunk.ready_to_take, "longplay wrist releases catch")
	for parcel: Stop in _parcels.values():
		if parcel.done:
			continue
		_right.global_transform = Transform3D(car.global_basis * Play.CARRY, parcel.gift.where() + car.global_basis * Play.GRIP)
		var relative := car.prop.global_transform.affine_inverse() * _right.global_transform
		var clear := true
		for point: Vector3 in cuff:
			var p := relative * (point + Vector3.RIGHT * .009)
			if p.y < .812 and (p.z > 2.167 or absf(p.x) > .623 or p.y < .681):
				clear = false
				break
		_check(clear, "cuff clears the rear panel, sides and adjacent paper")
		await _frames(3)
		_closed[_right] = true
		await _frames(7)
		_check(parcel.gift.holder == _right, "longplay wrist takes correct parcel")
		_closed.clear()
		await _frames(5)


func _desktop(pop := true) -> void:
	var space := get_world_3d().direct_space_state
	for i in range(-1 if pop else 0, 6):
		var parcel: Stop = _parcels.values()[i]
		if i >= 0 and parcel.done:
			continue
		var at: Vector3 = parcel.gift.where() if i >= 0 else trunk.to_global(trunk.LATCH)
		var x := car.to_local(at).x
		player.head.global_position = car.to_global(Vector3(x,Player.EYE_HEIGHT,2.59))
		player.head.look_at(at)
		# The desktop mouse press may arrive a frame before Travel moves
		# the hand from the player's right side to the ray hit.
		travel._rest()
		_right.global_transform = car.global_transform * Transform3D(Basis(),Vector3(x+.29,.94,2.49))
		await _frames(2)
		if i == 3:
			var eye := player.head.global_transform
			var hit: Dictionary = travel.desktop_hit(space, eye)
			_check(hit.get("collider") == parcel.gift.body and eye.origin.distance_to(hit.position) > travel.ARM, "back row needs a desktop lean")
			parcel.gift.body.remove_meta(&"desktop_lean")
			_check(travel.desktop_hit(space, eye).is_empty(), "ordinary items stay out of reach at the same distance")
			parcel.gift.body.set_meta(&"desktop_lean", true)
		travel._grab = true
		_closed[_right] = true
		await _frames(1)
		for j in 7:
			travel._desktop(space)
			if j == 0 and i >= 0:
				# Travel moved the controller. The visible hand can still
				# touch a neighbour, which must not win the grab.
				var eligible := _parcels.values().filter(func(p: Stop) -> bool: return p.gift.takeable(_right))
				_check(eligible == [parcel], "only the parcel under the mouse is eligible in slot %d" % i)
			await _frames(1)
		if i >= 0:
			_check(grabber.held(_right) == parcel.gift, "desktop reaches slot %d from behind bumper" % i)
			_check(_right.global_position.distance_to(player.head.global_position) > .76, "carry reach changes gradually after pickup")
			for j in ceili(Engine.physics_ticks_per_second * .4):
				travel._desktop(space)
				await _frames(1)
			var reach := _right.global_position.distance_to(player.head.global_position)
			_check(reach >= .72 and reach <= .76, "desktop grip returns to carrying distance for slot %d" % i)
			travel._distance += .06
			travel._desktop(space)
			_check(is_equal_approx(_right.global_position.distance_to(player.head.global_position), reach + .06), "can adjust reach while holding the parcel")
		travel._grab = false
		_closed.clear()
		await _frames(5 if i >= 0 else ceili(Engine.physics_ticks_per_second*.81))
		_check(trunk.ready_to_take, "desktop click opens latch")


func _views(folder: String) -> void:
	var eye := Camera3D.new()
	eye.fov = 53
	add_child(eye)
	eye.make_current()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52,-30,0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 8
	add_child(sun)
	var snow := MeshInstance3D.new()
	var ground := PlaneMesh.new()
	ground.size = Vector2(40,40)
	snow.mesh = ground
	add_child(snow)
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("819fc2")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("dbe6ff")
	sky.ambient_light_energy = .47
	sun.light_energy = .63
	eye.environment = sky
	for view in [["trunk", car.to_global(Vector3(.18,1.68,3.17)), car.to_global(Vector3(0,1.,1.97))],
			["angle", car.to_global(Vector3(-1.69,1.53,4.19)), car.to_global(Vector3(0,.83,1.32))]]:
		eye.global_position = view[1]
		eye.look_at(view[2])
		await _snapshot(eye,folder,view[0])
	for id: String in _parcels:
		var parcel: Stop = _parcels[id]
		parcel.receive(false)
		eye.global_position = parcel.to_global(Vector3(-.11,1.58,1.46 if id == "school" else 2.25))
		eye.look_at(parcel.to_global(Vector3(0,.66 if id == "school" else .98,.08)))
		await _snapshot(eye,folder,id)


func _snapshot(eye: Camera3D, folder: String, title: String) -> void:
	await _frames(5)
	await RenderingServer.frame_post_draw
	eye.get_viewport().get_texture().get_image().save_png(folder.path_join(title + ".png"))
