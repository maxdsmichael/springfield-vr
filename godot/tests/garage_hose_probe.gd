extends Node

# A scripted thumbstick drives the same floor traction, body collisions and room visibility as normal play.
class WalkInput extends XRToolsMovementProvider:
	var target := Vector2.ZERO
	var facing := Vector2.UP
	var moving := false

	func physics_movement(dt: float, body: XRToolsPlayerBody, _disabled: bool):
		if not moving:
			return
		var at := Vector2(body.global_position.x, body.global_position.z)
		var delta := target - at
		var forward := -body.camera_node.global_basis.z
		var right := body.camera_node.global_basis.x
		var look := Vector2(forward.x, forward.z).normalized()
		var angle := look.angle_to(facing)
		body.rotate_player(clampf(angle, -1.8 * dt, 1.8 * dt))
		var motion := delta.normalized() * minf(1.15, delta.length() * 5.0)
		body.ground_control_velocity = Vector2(motion.dot(Vector2(right.x, right.z).normalized()), motion.dot(look))

var squeezed := {}
var pull := false
var action_frames := PackedFloat64Array()
var last_frame := 0


func begin_action() -> void:
	action_frames.clear()
	last_frame = Time.get_ticks_usec()


func report_action(label: String) -> void:
	action_frames.sort()
	print("GARAGE ACTION ", label, " p95_ms=", action_frames[ceili(action_frames.size() * 0.95) - 1], " worst_ms=", action_frames[-1])
	last_frame = 0

func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
		if last_frame:
			var now := Time.get_ticks_usec()
			action_frames.append((now - last_frame) / 1000.0)
			last_frame = now


func twist(hand: XRController3D, knob: Knob, opening: bool) -> bool:
	begin_action()
	hand.global_transform = Transform3D(Basis.IDENTITY, knob.part.global_position)
	await frames(5)
	squeezed[hand] = true
	await frames(5)
	if knob.holder != hand:
		return false
	var from := hand.global_basis
	for i in 30:
		hand.global_basis = Basis(Vector3.UP, deg_to_rad(124.0 if opening else -124.0) * (i+1)/30.0) * from
		await frames(1)
	squeezed[hand] = false
	await frames(4)
	report_action("open" if opening else "close")
	return true

# Run with -- --run-shot-script res://tests/garage_hose_probe.gd on standalone Quest.
func run(app: Node) -> void:
	var hose: Node
	var car: Node
	for b: Node in app.house.behaviours:
		if b.has_method("spigot_flow"):
			hose = b
		if b.get_meta("room").name == &"garage" and b.has_method("_build_controls"):
			car = b
	if not hose or not car or not get_viewport().use_xr:
		print("WALKFAIL missing garage or XR")
		return
	XRServer.center_on_hmd(XRServer.RESET_FULL_ROTATION,false)
	await frames(32)
	app.player.spawn(Vector3(15.12,0,2.32), PI / 2)
	await frames(40)
	app.player.body.player_height_offset = 1.6 - app.head.position.y
	var hand: XRController3D = app.player.right
	var other: XRController3D = app.player.left
	hand.top_level = true
	other.top_level = true
	hand.tracker = &"garage_probe_right"
	other.tracker = &"garage_probe_left"
	app.grabber.squeeze = func(c: XRController3D, _t: float) -> bool: return squeezed.get(c,false)
	app.grabber.trigger = func(c: XRController3D) -> bool: return c == hand and pull
	await frames(60)
	for i in 18:
		hand.global_transform = Transform3D(Basis.IDENTITY,hose.nozzle.body.global_position)
		await frames(1)
	begin_action()
	squeezed[hand] = true
	await frames(10)
	report_action("grab")
	if hose.nozzle.holder != hand:
		print("WALKFAIL nozzle grab ",app.grabber.holding," controller=",hand.global_position," nozzle=",hose.nozzle.body.global_position," enabled=",hose.nozzle.enabled," distance=",hose.nozzle.distance(hand.global_position)," resting=",hand in app.grabber.resting," can=",hose.nozzle.can_process())
		return
	var driver := WalkInput.new()
	app.player.add_child(driver)
	app.player.body._movement_providers.append(driver)
	app.player.stick = func() -> Vector2: return Vector2.UP if driver.moving else Vector2.ZERO
	var rows := PackedStringArray(["mode,ms,body_x,body_z,nozzle_x,nozzle_z,paid,spraying,held,draws"])
	var failed := false
	var wet_contacts := 0
	var remaining := 1.0
	for mode in ["dry","spray","dry_again"]:
		if mode != "dry":
			var ok := await twist(other,hose.spigot_knob,mode=="spray")
			print("GARAGE TURN ",mode," held=",ok," flow=",hose.spigot_flow())
			if not ok:
				print("WALKFAIL knob grab")
				return
			if (hose.spigot_flow() > 0.9) != (mode=="spray"):
				failed=true
		pull = mode=="spray"
		other.global_position = app.player.body.global_position + Vector3(0.05,0.9,-0.23)
		driver.facing = Vector2.LEFT
		driver.moving = true
		var before := Time.get_ticks_usec()
		for goal in [Vector2(14.72,2.1),Vector2(14.58,-0.35),Vector2(14.72,2.1),Vector2(15.12,2.32)]:
			driver.target = goal
			var start := Time.get_ticks_msec()
			while true:
				var pos: Vector3 = app.player.body.global_position
				var aim := Vector3(13.22,0.80+0.25*sin(pos.z*3.0),pos.z)
				var wrist := Vector3(pos.x-0.27,1.18+0.16*sin(pos.z*3.0),pos.z)
				hand.global_transform = Transform3D(Basis.looking_at(aim-wrist),wrist)
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				rows.append("%s,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%d,%d,%d" % [mode,(now-before)/1000.0,pos.x,pos.z,hose.nozzle.body.global_position.x,hose.nozzle.body.global_position.z,hose.paid,int(hose.spraying),int(hose.nozzle.holder==hand),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
				if mode == "spray" and rows.size() % 12 == 0 and hose.jet.size() > 2:
					var tip: Vector3 = hose.jet[-1]
					var ray_dir: Vector3 = (tip - Vector3(hose.jet[-2])).normalized()
					var ray := PhysicsRayQueryParameters3D.create(tip - ray_dir * 0.09,tip + ray_dir * 0.09, Layers.HAND_WORLD | Layers.HINGED)
					var hit := app.get_world_3d().direct_space_state.intersect_ray(ray) as Dictionary
					if hit and hit.collider.has_meta(&"car_wash"):
						wet_contacts += 1
						remaining = minf(remaining, car.wash.remaining_at(hit.collider,hit.position))
				before=now
				if Vector2(pos.x,pos.z).distance_to(goal)<0.09:
					break
				if Time.get_ticks_msec()-start > 9000:
					print("WALKFAIL blocked ",pos," ",goal)
					return
		driver.moving=false
		print("GARAGE LAP ",mode," paid=",hose.paid," spray=",hose.spraying)
	begin_action()
	squeezed[hand] = false
	await frames(6)
	report_action("release")
	print("GARAGE CLEAN sampled hits=",wet_contacts," least dirt=",remaining)
	if failed or wet_contacts == 0 or remaining >= 0.99 or hose.nozzle.holder != null:
		print("WALKFAIL turn or release")
		return
	var f := FileAccess.open("user://water_route.csv",FileAccess.WRITE)
	f.store_string("\n".join(rows))
	f.close()
	print("WALKDONE garage_after frames=", rows.size() - 1)
