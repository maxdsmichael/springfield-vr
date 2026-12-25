# PC town only. Run with --xr-mode off -- --run-shot-script res://tests/town/travel/route.gd
extends Node

const STOPS := ["home", "flanders", "milhouse", "school", "kwik", "moes", "plant", "mansion"]
const XS := [-244, -166, -88, -22, 62, 136, 218, 304]
const ZS := [-154, -68, 16.98, 95, 173, 253, 332]
const GRADE := -0.34
# Hall, playground, commons, cubby corridor, and out by the garden doors. The corridor's own
# double doors start shut, so the walk turns round in front of them.
const SCHOOL_LOOP := {"hall": Vector2(-128, -7.6), "playground": Vector2(-128, -13), "yard path": Vector2(-107.9, -17),
	"commons": Vector2(-107.9, -8.3), "cubby corridor": Vector2(-124.4, -8.25), "commons again": Vector2(-107.9, -8.2),
	"garden doors": Vector2(-107.9, -.6)}
var travel
var player
var places: Dictionary
var land: RefCounted      # the streets climb: every point between two stops is set on the ground
var body: CharacterBody3D
var head: Camera3D
var sweep := PhysicsShapeQueryParameters3D.new()
var floor_ray := PhysicsRayQueryParameters3D.new()
var why := ""
var checks := 0
var failures := 0
var metres := 0.0


func run(app: Node) -> void:
	var start := Time.get_ticks_msec()
	player = app.get("player")
	travel = app.get("travel")
	places = app.get("destinations")
	land = app.get("terrain")
	body = player.body
	head = player.head
	if not travel or not travel._flat:
		push_error("ROUTE FAIL requires PC town flat mode")
		return
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.12
	capsule.height = 1.76
	sweep.shape = capsule
	sweep.collision_mask = Layers.WORLD | Layers.FURNITURE | Layers.STEPS | Layers.DOORS
	floor_ray.collision_mask = Layers.WORLD
	var jumps: bool = travel.jumps_enabled
	await _frames(12)
	print("ROUTE porch start ", body.global_position)
	for i in STOPS.size():
		var name_id: String = STOPS[i]
		var before := Time.get_ticks_msec()
		var bad := failures
		if not places.has(name_id):
			_record(name_id, "destination", false, "marker missing")
			continue
		var at: Vector3 = places[name_id]
		head.rotation = Vector3.ZERO
		await _frames(2)
		travel.jumps_enabled = true
		_key(KEY_1 + i, true)
		_key(KEY_1 + i, false)
		var arrived := await _arrival(at)
		_record(name_id, "jump", arrived, why)
		travel.jumps_enabled = false
		if i > 0:
			var route := _roads(at)
			var clear := _trace(route)
			_record(name_id, "road out", clear, why)
			route.reverse()
			clear = _trace(route)
			_record(name_id, "road back", clear, why)
		if arrived:
			var inside := at + Vector3.FORWARD * 4.55
			if i == 0:
				# Exit west of the parked sedan, then rejoin Evergreen Terrace.
				inside = Vector3(4.0, GRADE, 16.98)
			var walked := await _cross(at, inside, i == 0)
			_record(name_id, "walk in" if i else "curb out", walked, why)
			if i > 0:
				var opened: bool = app.get_node("Tavern entrance").open if name_id == "moes" else app.get_node("Entrances").opened.get(name_id,false)
				_record(name_id, "door opens on approach", opened, "open=%s" % opened)
			var returned := await _cross(inside, at, i == 0)
			_record(name_id, "walk back", returned and walked, why if walked else "outbound incomplete")
			if i > 0:
				if not returned:
					player.spawn(at, 0)
					await _frames(8)
				var hopped := await _aim(inside)
				_record(name_id, "aim in", hopped, why)
				if hopped:
					var back := await _aim(at)
					_record(name_id, "aim back", back, why)
				else:
					_record(name_id, "aim back", false, "outbound incomplete")
			if name_id == "moes" and "--route-pool" in OS.get_cmdline_user_args():
				var shot := await _pool()
				_record(name_id, "desktop cue", shot, why)
		else:
			print("ROUTE ", name_id, " traversal skipped after failed jump")
		print("ROUTE STOP ", name_id, " ", "PASS" if failures == bad else "FAIL",
				" elapsed_ms=", Time.get_ticks_msec() - before)
	await _walnut(app)
	var loop := SCHOOL_LOOP.keys()
	player.spawn(Vector3(SCHOOL_LOOP.hall.x, GRADE, SCHOOL_LOOP.hall.y), 0)
	await _frames(12)
	for key: String in loop.slice(1):
		var walked := await _walk(Vector3(SCHOOL_LOOP[key].x, GRADE, SCHOOL_LOOP[key].y))
		_record("school loop", key, walked, why)
		if not walked:
			break
	travel.jumps_enabled = jumps
	head.rotation = Vector3.ZERO
	app.call("_spawn")
	print("ROUTE TOTAL ", "PASS" if failures == 0 else "FAIL", " checks=", checks,
			" failures=", failures, " swept_m=", snappedf(metres, 0.1),
			" elapsed_ms=", Time.get_ticks_msec() - start)
	if failures:
		push_error("ROUTE FAIL %d checks" % failures)


# Walk from the bar to the rear door and back, then along the same
# sidewalk and through the recessed shop entrance to the saxophone.
func _walnut(app: Node) -> void:
	head.rotation = Vector3.ZERO
	player.spawn(places.moes, 0)
	await _frames(12)
	var shop: Vector3 = places["king-toots"]
	var aisle := Vector3(15.225, GRADE, 80.88)
	var waypoints := [Vector3(6.23, GRADE, 76.28), places.moes, shop,
			Vector3(shop.x, GRADE, 82.68), aisle, Vector3(shop.x, GRADE, 82.68), shop]
	for i in waypoints.size():
		var walked := await _walk(waypoints[i])
		_record("Walnut", "walk %d" % i, walked, why)
		if not walked:
			break
		if i == 3:
			_record("king-toots", "door opens", app.get_node("Entrances").opened.get("king-toots",false), why)


func _record(place: String, leg: String, ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("ROUTE ", "PASS " if ok else "FAIL ", place, " ", leg, " ", detail)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _key(code: int, pressed: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = pressed
	travel._input(key)


func _arrival(at: Vector3) -> bool:
	var dark := false
	for i in Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		if travel._fade >= 0.99:
			dark = true
		if travel._fade == 0 and travel._jump < 0 and not travel._aiming:
			break
	await _frames(5)
	why = "target=%s feet=%s blackout=%s" % [at, body.global_position, dark]
	return dark and travel._fade == 0 and body.global_position.distance_to(at) < 0.2


func _cross(start: Vector3, finish: Vector3, curb: bool) -> bool:
	if curb:
		var clear := await _walk(Vector3(4, GRADE, 12.6))
		if not clear:
			return false
	var ok := await _walk(finish)
	why = "start=%s " % start + why
	return ok


func _walk(to: Vector3) -> bool:
	var start := body.global_position
	var budget := ceili((start.distance_to(to) / 2.0 + 1.6) * Engine.physics_ticks_per_second)
	var reached := false
	var blocked := ""
	for i in budget:
		var delta := to - body.global_position
		if absf(delta.y) > 0.24 and delta.length() < 0.5:
			blocked = "grade changed"
			break
		delta.y = 0
		if delta.length() < 0.09:
			reached = true
			break
		var local := head.global_basis.inverse() * delta
		# Same provider and stick callback that WASD feeds. Leave collision
		# masks, traction, gravity and all position updates to the player.
		travel._keyboard.push = Vector2(local.x, -local.z).normalized() * minf(3.2, delta.length() * 6.0)
		await get_tree().physics_frame
	travel._keyboard.push = Vector2.ZERO
	if not reached and body.get_slide_collision_count():
		var hit := body.get_last_slide_collision()
		blocked += " collision=%s" % hit.get_collider()
	await _frames(10)
	why = "from=%s to=%s feet=%s %s" % [start, to, body.global_position, blocked]
	return reached and body.global_position.distance_to(to) < 0.24


func _aim(to: Vector3) -> bool:
	head.look_at(to, Vector3.UP)
	await _frames(3)
	head.look_at(to, Vector3.UP)
	_key(KEY_SPACE, true)
	await _frames(3)
	var preview: Vector3 = travel._target
	var valid: bool = travel._aiming and travel._ring.visible and preview.distance_to(to) < 0.22
	_key(KEY_SPACE, false)
	var arrived := await _arrival(to)
	why += " preview=%s valid=%s" % [preview, valid]
	return valid and arrived


# Evergreen to the nearest north/south road, then along the first street
# south of the target. Home joins at x=4 to leave the parked car clear.
func _roads(at: Vector3) -> Array[Vector3]:
	var x := float(XS[0])
	for avenue: float in XS:
		if absf(avenue - at.x) < absf(x - at.x):
			x = avenue
	var z := float(ZS[-1])
	for street: float in ZS:
		if street >= at.z:
			z = street
			break
	var route: Array[Vector3] = [Vector3(4, GRADE, 16.98), Vector3(x, GRADE, 16.98),
			Vector3(x, GRADE, z), Vector3(at.x, GRADE, z), at]
	return route


func _trace(path: Array[Vector3]) -> bool:
	var space := body.get_world_3d().direct_space_state
	var at: Vector3 = path[0] if path[0].x != 4 else path[-1]
	var length_m := 0.0
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		var count := maxi(1, ceili(a.distance_to(b) / 1.5))
		for j in count + 1:
			var p := a.lerp(b, float(j) / count)
			var then := a.lerp(b, float(j + 1) / count)
			if p != at:   # the last point is a doorstep, already at its own height
				p.y = land.G + land.ground(p.x, p.z)
			if then != at:
				then.y = land.G + land.ground(then.x, then.z)
			floor_ray.from = p + Vector3.UP * 0.08
			floor_ray.to = p - Vector3.UP * 0.08
			var hit := space.intersect_ray(floor_ray)
			if hit.is_empty() or hit.normal.y < 0.95:
				why = "no level support at %s" % p
				return false
			sweep.transform.origin = p + Vector3.UP * 0.92
			sweep.motion = Vector3.ZERO
			var overlap := space.intersect_shape(sweep, 1)
			if not overlap.is_empty():
				why = "occupied at %s by %s" % [p, overlap[0].collider]
				return false
			if j == count or a == b:
				continue
			sweep.motion = then - p
			var result := space.cast_motion(sweep)
			if result[0] < 1.0:
				why = "blocked on %s to %s near %s" % [a, b, p + sweep.motion * result[0]]
				return false
			metres += sweep.motion.length()
			length_m += sweep.motion.length()
	why = "%.1f m clear" % length_m
	return true


# Optional --route-pool. Find the live table once, then exercise the PC
# controls. Neither the cue nor the game is told to take a shot.
func _pool() -> bool:
	var pool
	for grip in get_tree().get_nodes_in_group(Holdable.GROUP):
		var parent := grip.get_parent()
		if parent and parent.has_method("_near_white") and parent.has_method("strike"):
			pool = parent
			break
	if not pool:
		why = "no live pool bridge"
		return false
	var at: Vector3 = pool.to_global(Vector3(-1.58, 0, 0))
	at.y = GRADE
	head.rotation = Vector3.ZERO
	player.spawn(at, -PI * 0.5)
	await _frames(12)
	head.look_at(pool.to_global(Vector3(-0.82, 0, 0)), Vector3.UP)
	await _frames(3)
	var rest: Vector3 = player.left.position
	_key(KEY_C, true)
	await _frames(12)
	var reaching: bool = not pool.bridge.holder and player.left.position.distance_to(rest) > .12
	await _frames(22)
	var front: bool = pool.bridge.holder == player.left
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var previous := Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	travel._input(click)
	await _frames(12)
	var rear: bool = pool.butt.holder == player.right
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(0, 90)
	travel._input(motion)
	await _frames(6)
	var locked: bool = pool.cue.locked
	motion.relative = Vector2(0, -140)
	travel._input(motion)
	await _frames(5)
	var fired: bool = pool._busy
	click.pressed = false
	travel._input(click)
	_key(KEY_C, false)
	Input.mouse_mode = previous
	await _frames(6)
	var lifting: bool = player.left.position.distance_to(rest) > .12
	await _frames(26)
	var free: bool = player.left.position.is_equal_approx(rest)
	why = "reaching=%s bridge=%s rear=%s locked=%s fired=%s lifting=%s free=%s" % [reaching, front, rear, locked, fired, lifting, free]
	return reaching and front and rear and locked and fired and lifting and free
