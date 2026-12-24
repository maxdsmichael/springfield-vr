extends Node
## Things on hooks, the trash can's lid and the mailbox at 742.
## godot --headless --xr-mode off --path godot res://town/main.tscn -- --pc-detail --run-shot-script res://tests/town/hung.gd
## Pass --hung-shots with a private directory, in a window, to keep pictures.

var _checks := 0
var _failures := 0
var _app: Node
var _yard: Node
var _hand: XRController3D
var _down := false
var _folder := ""
var _camera: Camera3D


func run(app: Node) -> void:
	_app = app
	_hand = app.player.right
	var args := OS.get_cmdline_user_args()
	if "--hung-shots" in args:
		_folder = args[args.find("--hung-shots") + 1]
		_camera = Camera3D.new()
		add_child(_camera)
		_camera.make_current()
	app.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return _down and c == _hand
	for behaviour: Node in app.house.behaviours:
		if behaviour.name.begins_with("yard_tools"):
			_yard = behaviour
	app.player.spawn(Vector3(13.2, 0, 1.2), PI / 2)
	await _frames(30)
	_at_rest()
	await _touched()
	await _brushed_by_hand()
	await _thrown()
	await _knocked_off()
	await _lid()
	await _mailbox()
	print("HUNG ", "PASS" if not _failures else "FAIL", " checks=", _checks, " failures=", _failures)
	get_tree().quit(1 if _failures else 0)
	# main.gd quits with 0 as soon as this returns, which would hide a failure.
	await get_tree().process_frame
	await get_tree().process_frame


func _at_rest() -> void:
	_check(_yard.hung.size() == 10, "ten things hang in the garage (%d)" % _yard.hung.size())
	var leans := {}
	for label: String in _yard.hung:
		var item: Hung = _yard.hung[label]
		_check(item.hangs() and not item.is_physics_processing(), label + " hangs still and costs nothing")
		var lean := rad_to_deg(item.carried.body.global_basis.y.angle_to(Vector3.UP))
		_check(lean > 0.5 and lean < 3.0, "%s rests %.1f degrees off plumb" % [label, lean])
		leans[snappedf(lean, 0.05)] = true
	_check(leans.size() >= 8, "and no two alike")
	_clear_on_board()
	# Neighbours swinging at each other must not pass through.
	var last := -INF
	for label in ["leaf rake", "garden rake", "yard broom", "shovel"]:
		var item: Hung = _yard.hung[label]
		var low := INF
		var high := -INF
		for side in [-1.0, 1.0]:
			item.angle = Vector2(side * item.most, 0)
			var at := item._turned(item.angle)
			for p in (item.carried.looks as MeshInstance3D).mesh.get_faces():
				p = at * p
				if p.y > 1.5:   # the heads: the shafts are far apart
					low = minf(low, -p.z)
					high = maxf(high, -p.z)
		item.angle = Vector2.ZERO
		_check(low > last, "%s clears its neighbour at full swing (%.3f m)" % [label, low - last])
		last = high


# Seen from the front, nothing on the pegboard may cover its neighbour, however both of them swing.
func _clear_on_board() -> void:
	var level: Carried = _app.house.get_node("garage").find_child("level", true, false).get_meta("carried")
	var shapes := {"level": [_outline(level, level.body.global_transform)]}
	for label in ["small saw", "big saw", "wrench", "tape measure", "hammer"]:
		var item: Hung = _yard.hung[label]
		shapes[label] = [-1.0, 0.0, 1.0].map(func(side: float) -> PackedVector2Array:
			return _outline(item.carried, item._turned(Vector2(side * item.most, 0))))
	var labels := shapes.keys()
	for i in labels.size():
		for j in i:
			var apart: bool = shapes[labels[i]].all(func(a: PackedVector2Array) -> bool:
				return shapes[labels[j]].all(func(b: PackedVector2Array) -> bool:
					return Geometry2D.intersect_polygons(a, b).is_empty()))
			_check(apart, "%s clears the %s at full swing" % [labels[i], labels[j]])


func _outline(thing: Carried, at: Transform3D) -> PackedVector2Array:
	var points := PackedVector2Array()
	for p in (thing.looks as MeshInstance3D).mesh.get_faces():
		p = at * p
		points.append(Vector2(p.x, p.y))
	return Geometry2D.convex_hull(points)


func _touched() -> void:
	for label: String in _yard.hung:
		var item: Hung = _yard.hung[label]
		var body := item.carried.body
		var rest := body.global_transform
		var hook := rest * item.hook
		var end := Vector3(item.hook.x, item.carried.box.position.y, item.hook.z)
		var low := rest * end
		item.carried.hit.emit(null, low, 1.0)
		var far := 0.0
		var slip := 0.0
		var steps := 0
		while item.is_physics_processing() and steps < 2200:
			await get_tree().physics_frame
			steps += 1
			far = maxf(far, low.distance_to(body.global_transform * end))
			slip = maxf(slip, hook.distance_to(body.global_transform * item.hook))
			if _folder and label in ["leaf rake", "extension coil"] and steps in [8, 24, 48, 90]:
				await _picture("%s-%03d" % [label.replace(" ", "-"), steps], hook + item.out * 1.7, hook + Vector3.DOWN * 0.35)
		var seconds := float(steps) / Engine.physics_ticks_per_second
		print("HUNG %s: %.0f mm at the end, %d knocks, still after %.1f s" % [label, far * 1000, item.knocks, seconds])
		_check(far > item._reach * 0.04 and item.hangs(), label + " swings at a light touch and stays on its hook")
		_check(slip < 0.001, label + " turns about its hook")
		_check(seconds > 0.4 and seconds < 14.0 and body.global_transform.is_equal_approx(rest), label + " settles where it was")
	_check(_yard.hung.values().any(func(item: Hung) -> bool: return item.knocks > 0), "something knocked on the wall")


func _brushed_by_hand() -> void:
	var item: Hung = _yard.hung["yard broom"]
	var low := item.carried.body.global_transform * Vector3(item.hook.x, item.carried.box.position.y + 0.3, item.hook.z)
	_hand.global_position = low + Vector3(0.02, 0, 0.5)
	await _frames(20)
	_check(not item.is_physics_processing(), "a hand half a metre off moves nothing")
	var far := 0.0
	for i in 50:
		_hand.global_position = low + Vector3(0.02, 0, 0.5 - i * 0.012)
		await _frames(1)
		far = maxf(far, absf(item.angle.x))
	_check(far > 0.01, "a hand passing the shaft sets it swinging (%.3f)" % far)
	for i in 60:   # back out into the room, clear of the other shafts
		_hand.global_position += Vector3(0.02, 0, 0)
		await _frames(1)
	await _frames(1000)
	_check(item.hangs() and not item.is_physics_processing(), "and it sleeps again")


func _thrown() -> void:
	var item: Hung = _yard.hung["leaf rake"]
	var tin: Carried = _app.house.get_node("garage").find_child("touch up paint", true, false).get_meta("carried")
	var shaft := item.carried.body.global_transform * (item.hook + Vector3.DOWN * 0.7)
	tin.body.freeze = false
	tin.body.gravity_scale = 0.0
	tin.body.global_position = shaft + Vector3(0.02, -0.07, -0.25)
	tin.body.linear_velocity = Vector3(0, 0, 1.4)
	var far := Vector2.ZERO
	for i in 60:
		await _frames(1)
		if absf(item.angle.x) > absf(far.x):
			far = item.angle
	tin.body.gravity_scale = 1.0
	tin.tidy()
	_check(far.x < -0.01 and item.hangs(), "a tossed tin pushes the rake along the way it was going (%.3f)" % far.x)
	await _toss("screwdriver", 3.0, true)
	await _toss("touch up paint", 2.5, true)
	await _toss("touch up paint", 5.5, false)


# Thrown straight at the shovel. What it weighs counts as much as how fast it flies.
func _toss(label: String, how_fast: float, stays: bool) -> void:
	var item: Hung = _yard.hung["shovel"]
	var thing: Carried = _app.house.get_node("garage").find_child(label, true, false).get_meta("carried")
	thing.body.freeze = false
	thing.body.gravity_scale = 0.0
	thing.body.global_position = item.carried.body.global_transform * (item.hook + Vector3.DOWN * 0.5) + Vector3(0.4, -0.02, 0)
	thing.body.linear_velocity = Vector3(-how_fast, 0, 0)
	var far := 0.0
	for i in 60:
		await _frames(1)
		far = maxf(far, item.angle.length())
	thing.body.gravity_scale = 1.0
	_check(item.hangs() == stays and (far > 0.008 or not stays), "%s at %.1f m/s %s the shovel (%.3f)" % [
			label, how_fast, "swings" if stays else "knocks down", far])
	_app.house.tidy()
	await _frames(20)


func _knocked_off() -> void:
	var item: Hung = _yard.hung["wrench"]
	var body := item.carried.body
	var rest := body.global_transform
	body.global_transform = item._turned(Vector2(0.1, 0))   # and put straight back while it is off
	item.carried.tidy()
	_check(body.global_transform.is_equal_approx(rest), "tidying straightens it")
	item.carried.hit.emit(null, body.global_position, 4.0)
	await _frames(90)
	_check(not item.hangs() and body.global_position.y < rest.origin.y - 0.3, "a hard hit takes the wrench off its hook")
	_check(not item.is_physics_processing(), "and nothing pulls it back")
	_app.house.tidy()
	await _frames(3)
	_check(item.hangs() and body.global_transform.is_equal_approx(rest), "Tidy hangs it up again, at the same lean")


func _lid() -> void:
	var can: Carried = _yard.can
	var lid: Carried = _yard.lid
	_app.player.spawn(Vector3(12.4, 0, 1.76), PI / 2)
	await _frames(20)
	_check(lid.seat == can and can.body.freeze and not _yard.is_physics_processing(), "the lid sits on the can, and both are still")
	var home := lid.body.global_transform
	await _picture("can-shut", home.origin + Vector3(1.1, 0.7, 0.3), home.origin + Vector3.DOWN * 0.2)
	var top := lid.body.to_global(lid.box.get_center())
	_hand.global_position = top + Vector3.UP * 0.3
	await _frames(10)
	for i in 12:
		_hand.global_position = top + Vector3.UP * (0.3 - 0.27 * i / 11.0)
		await _frames(1)
	_down = true
	await _frames(6)
	_check(lid.holder == _hand, "a hand on the lid takes the lid, not the can")
	for i in 40:
		_hand.global_position += Vector3(0.012, 0.008, 0)
		await _frames(1)
	_check(lid.seat == null and lid.body.global_position.distance_to(home.origin) > 0.4 and can.body.freeze,
			"it comes off and leaves the can standing")
	await _picture("can-open", home.origin + Vector3(1.0, 0.9, 0.5), home.origin + Vector3.DOWN * 0.1)
	for i in 40:
		_hand.global_position -= Vector3(0.012, 0.008, 0)
		await _frames(1)
	_down = false
	await _frames(10)
	_check(lid.seat == can and lid.body.global_position.distance_to(home.origin) < 0.02, "let go over the rim, it sits down on it")

	can.hit.emit(null, can.body.global_position, 2.0)   # wakes the can
	await _frames(2)
	_check(lid.seat == can, "a nudge leaves it on")
	can.body.apply_impulse(Vector3(2.2, 0.2, -0.8) * can.body.mass, Vector3(0, 0.5, 0))
	var slid := false
	for i in 160:
		await _frames(1)
		slid = slid or lid.seat == null
		if i in [30, 50, 80]:
			await _picture("can-tips-%03d" % i, home.origin + Vector3(0.7, 0.9, -1.6), home.origin + Vector3(0.3, -0.35, 0))
	_check(slid and lid.body.global_position.distance_to(home.origin) > 0.2, "the can goes over and the lid comes off")
	_check(lid.body.global_position.y > -0.05, "the lid lies on the floor, not under it")
	_app.house.tidy()
	await _frames(10)
	_check(lid.seat == can and lid.body.global_transform.is_equal_approx(home), "Tidy puts the lid back")


func _mailbox() -> void:
	_app.player.spawn(Vector3(7.6, -0.34, 12.6), 0)
	await _frames(20)
	var room: Node3D = _app.house.get_node("front-porch")
	var hinges := {}
	for hinge: Hinge in room.find_children("*", "Hinge", true, false):
		hinges[String(hinge.part.name)] = hinge
	var door: Hinge = hinges.get("moving mailbox door")
	var flag: Hinge = hinges.get("moving mailbox flag")
	_check(door != null and flag != null, "the mailbox has its door and flag")
	if not door or not flag:
		return
	var at := door.part.global_position
	var shut := door.part.global_transform * (door.part as MeshInstance3D).get_aabb()
	_check(shut.position.z < at.z - 0.005, "the shut door's lip is inside the mouth")
	await _picture("mailbox-shut", at + Vector3(0.75, 0.3, 0.8), at + Vector3(0, 0, -0.2))
	door.set_angle(door.high)
	flag.set_angle(flag.high)
	await _frames(6)
	var leaf := (door.part.global_transform * (door.part as MeshInstance3D).get_aabb())
	_check(leaf.size.y < 0.08 and leaf.end.z > at.z + 0.15, "the door folds down flat, toward the street")
	var arm := flag.part.global_transform * (flag.part as MeshInstance3D).get_aabb()
	_check(arm.size.z > arm.size.y, "the flag turns on its rivet")
	await _picture("mailbox-open", at + Vector3(0.6, 0.35, 0.9), at + Vector3(0, 0, -0.1))
	_app.house.tidy()


func _picture(label: String, eye: Vector3, look: Vector3) -> void:
	if not _folder:
		return
	_camera.global_position = eye
	_camera.look_at(look)
	_app.travel._hud.hide()
	_app.house.view.look(_camera)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_folder.path_join(label + ".png"))


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("HUNG " + what)
