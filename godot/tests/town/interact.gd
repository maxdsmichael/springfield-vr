# PC town only, --xr-mode off --fixed-fps 72 -- --run-shot-script res://tests/town/interact.gd
# Add --walk-plant for a continuous street-to-console-to-office walk.
extends Node

const Game := preload("res://lib/pool/game.gd")
const Hose := preload("res://behaviours/garden_hose.gd")
# Use mesh names so each inspection reaches beyond the front door.
const TARGETS := {
	"flanders": ["morning mail", "cocoa mug south", "kitchen counter mug"],
	"milhouse": ["mudroom mail", "lounge remote", "squeaky duck", "bowling pin 1"],
	"school": ["foyer mail", "chalk eraser", "teacher ruler"],
	"school-commons": ["corridor lunch box", "milk carton one", "play ball"],
	"kwik": ["counter snack box", "coffee station mug 1", "cooler soda can 1"],
	"king-toots": ["shop alto"],
	"plant": ["console mug", "lunch pail", "counter mug"],
	"plant-office": ["inbox letters", "coffee mug", "memo folder"],
	"mansion": ["mail", "tea cup south", "berry pie"],
}
const GRADE := -.34
var _app: Node
var _rig: Player
var _hand: XRController3D
var _down := false
var _checks := 0
var _failed := 0


func run(app: Node) -> void:
	_app = app
	_rig = app.player
	_hand = _rig.right
	if not app.travel._flat:
		push_error("INTERACT FAIL requires PC town flat mode")
		await _stop_failed()
		return
	await _frames(12)
	var saved: Callable = app.grabber.squeeze
	var rest := _hand.transform
	app.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool:
		return _down and c == _hand
	# Only inspect the group once. Loose bodies live outside their owning room,
	# but the mesh stays there and keeps its original name.
	var candidates := get_tree().get_nodes_in_group(Holdable.GROUP)
	for room: String in TARGETS:
		var root: Node = app.house.get_node_or_null(room)
		if root == null:
			_check(false, room + " room missing")
			continue
		for wanted: String in TARGETS[room]:
			var prop := _find(root, wanted, candidates)
			if prop == null:
				_check(false, room + " missing portable prop " + wanted)
				continue
			await _carry(room, prop)
			_hand.transform = rest
	await _pool()
	_hand.transform = rest
	await _street(candidates)
	_hand.transform = rest
	if "--walk-plant" in OS.get_cmdline_user_args():
		await _plant(candidates)
		_hand.transform = rest
	app.grabber.squeeze = saved
	await _vehicle()
	print("INTERACT TOTAL ", "PASS" if _failed == 0 else "FAIL",
			" checks=", _checks, " failures=", _failed)
	if _failed:
		push_error("INTERACT FAIL %d checks" % _failed)
		await _stop_failed()


func _stop_failed() -> void:
	# Keep the normal shot cleanup from replacing the nonzero exit status.
	get_tree().quit(1)
	await get_tree().create_timer(60.0).timeout


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
	print("INTERACT ", "PASS " if ok else "FAIL ", label)


func _find(root: Node, wanted: String, candidates: Array) -> Carried:
	for node in candidates:
		var item := node as Carried
		if item and item.looks and root.is_ancestor_of(item.looks) and item.looks.name == wanted:
			return item
	return null


func _centre(item: Carried) -> Vector3:
	return item.body.to_global(item.box.get_center())


func _reach(start: Vector3, finish: Vector3, frames: int) -> void:
	for i in frames:
		_hand.global_position = start.lerp(finish, float(i+1) / frames)
		await _frames(1)


func _open_drawer(drawer: Slide, item: Carried) -> void:
	var box: AABB = drawer.part.global_transform * drawer.part.mesh.get_aabb()
	# Stand on the teacher's side of the desk. Reach 1 cm inside the face and pull along its runners.
	var axis := drawer._axis
	_check(axis.dot(Vector3.LEFT) > .99, "teacher drawer opens towards the blackboard")
	var front := box.get_center() + axis * (box.size.dot(axis.abs()) * .5 - .01)
	_rig.head.rotation = Vector3.ZERO
	var feet := front + axis * .91
	_rig.spawn(Vector3(feet.x, GRADE, feet.z), atan2(axis.x, axis.z))
	await _frames(10)
	_rig.head.look_at(front)
	_app.house.view.look(_rig.head)
	_app.house.view.settle()
	var start := front + axis * .24
	_hand.global_position = start
	await _frames(8)
	await _reach(start, front, 16)
	_down = true
	await _frames(8)
	_check(drawer.holder == _hand, "teacher desk drawer grip")
	var was := _centre(item)
	await _reach(front, front + axis * drawer.high, 45)
	await _frames(12)
	_down = false
	await _frames(6)
	_check(drawer.offset() > .3 and _centre(item).distance_to(was) > .3,
			"ruler rides the teacher desk drawer")


func _stand(target: Vector3) -> Vector3:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = .17
	shape.height = 1.78
	query.shape = shape
	query.collision_mask = Layers.WORLD | Layers.DOORS | Layers.FURNITURE
	var space := _rig.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = Layers.WORLD | Layers.DOORS
	for radius: float in [.60,.76,.90]:
		for i in 12:
			var at := Vector3(target.x, GRADE, target.z) + Vector3.BACK.rotated(Vector3.UP, i*TAU/12)*radius
			query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP*.94)
			if not space.intersect_shape(query, 1).is_empty():
				continue
			ray.from = at + Vector3.UP * 1.48
			ray.to = target + Vector3.UP*.03
			if space.intersect_ray(ray).is_empty():
				return at
	return Vector3.INF


func _carry(room: String, item: Carried) -> void:
	var label := room + " / " + str(item.looks.name)
	if item.seat is Slide:
		await _open_drawer(item.seat, item)
	var target := _centre(item)
	var at := _stand(target)
	if not at.is_finite():
		_check(false, label + " no standing room near " + str(target))
		return
	_rig.head.rotation = Vector3.ZERO
	_rig.spawn(at, atan2(at.x-target.x, at.z-target.z))
	await _frames(10)
	_rig.head.look_at(target, Vector3.UP)
	_app.house.view.look(_rig.head)
	_app.house.view.settle()
	# Bring the duck out through the open face of the collector shelf.
	var shelf := item.looks.name == &"squeaky duck"
	var approach := Vector3.LEFT if shelf else Vector3.UP
	_hand.global_position = target + approach*.18
	await _frames(9)
	await _reach(target + approach*.18, target, 9)
	await _frames(4)
	var before := _centre(item)
	_down = true
	await _frames(8)
	var held: Holdable = _app.grabber.held(_hand)
	_check(held == item, label + " grab, received " + str(held.part.name if held else "nothing"))
	if held == item:
		var origin := target
		if shelf:
			target += Vector3.LEFT*.31 + Vector3.UP*.018
			await _reach(origin, target, 29)
			_check(_centre(item).x < origin.x-.25, label + " clears the shelf")
		for i in 22:
			_hand.global_position = target + Vector3.UP * (.011*(i+1))
			await _frames(1)
		await _frames(5)
		var rise := _centre(item).y - before.y
		_check(_app.grabber.held(_hand) == item and rise > .13, label + " lifted %.3f m" % rise)
		if room == "king-toots":
			await _try_alto(item)
		# Set down close to the support to avoid shattering a glass or mug.
		for i in 20:
			_hand.global_position = target + Vector3.UP * (.242 - .011*(i+1))
			await _frames(1)
		if shelf:
			await _reach(target + Vector3.UP*.022, origin + Vector3.UP*.013, 29)
		await _frames(4)
	_down = false
	await _frames(7)
	_check(_app.grabber.held(_hand) == null and item.holder == null, label + " released")


func _try_alto(item: Carried) -> void:
	var alto: Node = item.looks.get_meta("behaviour")
	var original: Callable = _app.grabber.trigger
	var start := _hand.global_position
	var count: int = alto.notes_played
	_app.grabber.trigger = func(c: XRController3D) -> bool: return c == _hand
	await _frames(4)
	_check(alto.notes_played == count, "shop alto silent away from mouth")
	_app.grabber.trigger = original
	for i in 3:
		var offset: Vector3 = _rig.head.global_transform * alto.MOUTH - alto.mouthpiece()
		await _reach(_hand.global_position, _hand.global_position + offset, 23)
		await _frames(6)
	_app.grabber.trigger = func(c: XRController3D) -> bool: return c == _hand
	await _frames(6)
	_check(alto.at_mouth() and (alto.notes_played > count or alto.solo != null),
			"shop alto plays at the mouth")
	_app.grabber.trigger = original
	await _frames(4)
	_check(not alto._blowing, "shop alto stops on release")
	await _reach(_hand.global_position, start, 29)


func _pool() -> void:
	# The white ball uses the tabletop placement behaviour, not a free rigid body.
	var bed: Node = _app.house.get_node_or_null("moes")
	if bed:
		bed = bed.find_child("pool bed", true, false)
	if not bed or not bed.has_meta("behaviour"):
		_check(false, "moes missing pool table")
		return
	var pool = bed.get_meta("behaviour")
	var at: Vector3 = pool.to_global(Vector3(-1.58,0,0))
	at.y = GRADE
	_rig.head.rotation = Vector3.ZERO
	_rig.spawn(at, -PI/2)
	await _frames(10)
	pool._start(Game.PRACTICE)
	var white: Vector2 = pool.table.pos[0]
	var point: Vector3 = pool.to_global(Vector3(white.x,.046,white.y))
	_rig.head.look_at(point, Vector3.UP)
	_hand.global_transform = Transform3D(Basis(Vector3.UP,-PI/2),point)
	await _frames(12)
	_down = true
	await _frames(6)
	_check(pool.balls.picked == 0, "moes selected cue ball")
	_hand.global_position = pool.to_global(Vector3(white.x+.14,.08,white.y))
	await _frames(6)
	_check(pool.table.pos[0].x > white.x+.10, "moes moved cue ball")
	_down = false
	await _frames(5)
	_check(pool.balls.picked < 0 and not _app.grabber.held(_hand), "moes released cue ball")
	pool.tidy()


func _street(candidates: Array) -> void:
	for node in candidates:
		var lid := node as Holdable
		if not lid or not lid.part or lid.part.name != &"moving trash lid":
			continue
		if not _app.streets or not _app.streets.is_ancestor_of(lid):
			continue
		# Trace the handle's arc around the rear hinge, then let gravity shut the lid.
		var closed := lid.part.global_transform
		var handle := Vector3(0,.132,.225)
		var target := closed * handle
		var feet := _stand(target)
		if not feet.is_finite():
			continue
		_rig.head.rotation = Vector3.ZERO
		_rig.spawn(feet, atan2(feet.x-target.x, feet.z-target.z))
		await _frames(10)
		_rig.head.look_at(target, Vector3.UP)
		_hand.global_position = target
		await _frames(12)
		_down = true
		await _frames(6)
		_check(lid.holder == _hand, "street trash lid grab at " + str(target))
		for i in 21:
			_hand.global_position = closed * handle.rotated(Vector3.RIGHT, -.039*(i+1))
			await _frames(1)
		await _frames(7)
		_check(lid.part.rotation.x < -.59 and lid.holder == _hand, "street trash lid lifted")
		_down = false
		await _frames(Engine.physics_ticks_per_second)
		_check(not lid.holder and absf(lid.part.rotation.x) < .01, "street trash lid fell shut")
		return
	_check(false, "no accessible street trash lid")


func _dial(candidates: Array) -> void:
	for node in candidates:
		var dial := node as Knob
		if not dial or dial.part.name != &"moving core dial":
			continue
		var center := dial.part.global_position
		var distance := _rig.head.global_position.distance_to(center)
		_check(distance < .95, "7G core dial within reach (%.2f m)" % distance)
		var initial := dial.angle
		var axis := (dial.part.global_basis * dial.axis).normalized()
		_hand.global_transform = Transform3D(Basis.IDENTITY, center)
		await _frames(10)
		_down = true
		await _frames(7)
		for i in 15:
			_hand.global_basis = Basis(axis, .048*(i+1))
			await _frames(1)
		_check(dial.holder == _hand and absf(initial-dial.angle) > .1, "7G turned core dial")
		_down = false
		await _frames(5)
		_check(not dial.holder, "7G released core dial")
		_check(_app.console.picks.x == 1, "7G dial advances lunch display")
		_lunch()
		return
	_check(false, "7G core dial missing")


func _lunch() -> void:
	var board = _app.console
	var buttons := {}
	for node in get_tree().get_nodes_in_group(PushButton.GROUP):
		if node is PushButton and node.part and node.part.name in board.BUTTONS:
			buttons[node.part.name] = node
	_check(buttons.size() == 4 and not board._dials.has(null), "7G controls connected")
	if buttons.size() != 4 or board._dials.has(null):
		return
	buttons[board.BUTTONS[0]].press()
	_check(not board.won and board._screens[1].visible, "7G wrong pattern")
	board._dials[1].turned.emit(-1)
	board._dials[2].turn_to(deg_to_rad(60))
	board._dials[2].turned.emit(1)
	buttons[board.BUTTONS[0]].press()
	_check(board.won and board._screens[2].visible, "7G matching pattern")
	_app.grid.set_power(board._district, false)
	buttons[board.BUTTONS[1]].press()
	_check(not board._lamps[0].visible and board.won, "7G power loss suspends game")
	_app.grid.set_power(board._district, true)
	buttons[board.BUTTONS[1]].press()
	_check(board.round_number == 1 and not board.won, "7G next challenge")
	buttons[board.BUTTONS[3]].press()
	_check(board._screens[3].visible, "7G hint")
	buttons[board.BUTTONS[2]].press()
	_check(board.picks == Vector3i.ZERO and board._dials[0].angle == 0, "7G reset")


func _plant(candidates: Array) -> void:
	_rig.head.rotation = Vector3.ZERO
	var lot: Dictionary = _app.lots[_app.index.plant]
	_rig.spawn(Vector3(lot.entry.x, lot.floor, lot.street-5.7), 0)
	await _frames(10)
	# From the kerb through security. The gap in the tank rail is
	# 14.75 m inside the entrance. Return through it to reach the office.
	var panel := Vector2(-8.83,-26.18)
	var desk := Vector2(8,-36.80)
	for p: Vector2 in [Vector2(0,2), Vector2(0,-14.75), Vector2(-8.83,-14.75), panel,
			Vector2(-8.83,-14.75), Vector2(0,-14.75), Vector2(0,-22.25),
			Vector2(8,-22.25), Vector2(8,-31.2), desk]:
		var goal: Vector3 = lot.entry + Vector3(p.x,0,p.y)
		var body := _rig.body
		var ticks := ceili((body.global_position.distance_to(goal)/2+1.4)*Engine.physics_ticks_per_second)
		for i in ticks:
			var delta := goal - body.global_position
			delta.y = 0
			if delta.length() < .105:
				break
			var local := _rig.head.global_basis.inverse()*delta
			_app.travel._keyboard.push = Vector2(local.x,-local.z).normalized()*minf(3.2,delta.length()*6)
			await _frames(1)
		_app.travel._keyboard.push = Vector2.ZERO
		await _frames(9)
		var ok := body.global_position.distance_to(goal) < .25
		_check(ok, "plant walk target=%s feet=%s" % [goal, body.global_position])
		if not ok:
			break
		if p == panel:
			var rest := _hand.transform
			await _dial(candidates)
			_hand.transform = rest
		elif p == desk:
			# The slab may be batched. Its loose folder remains in room coordinates.
			var folder := _find(_app.house.get_node("plant-office"), "memo folder", candidates)
			_check(folder != null and body.global_position.distance_to(_centre(folder)) < 1.7,
					"arrived at Burns's desk")


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _vehicle() -> void:
	var car = _app.car
	var start: Transform3D = car.global_transform
	_rig.head.rotation = Vector3.ZERO
	_rig.spawn(car.to_global(Vector3(-1.57,0,0)), PI)
	await _frames(12)
	_key(KEY_E,true)
	_key(KEY_E,false)
	await _frames(5)
	_check(car.driving and not _rig.body.enabled and _app.get_meta("town_driving"), "car entry")
	if not car.driving:
		return
	_key(KEY_W,true)
	await _frames(Engine.physics_ticks_per_second)
	_key(KEY_W,false)
	var speed: float = car.speed
	var moved: float = car.global_position.distance_to(start.origin)
	_check(speed > 1 and moved > .7, "car drove %.2f m at %.2f m/s" % [moved,speed])
	_check(_rig.head.global_position.distance_to(car.to_global(car.EYE)) < .04, "car moving cockpit")
	_key(KEY_S,true)
	for i in Engine.physics_ticks_per_second:
		if car.speed <= .09:
			break
		await _frames(1)
	_key(KEY_S,false)
	await _frames(8)
	_check(absf(car.speed) < .12, "car braked")
	_key(KEY_E,true)
	_key(KEY_E,false)
	await _frames(6)
	var eye: Vector3 = car.to_local(_rig.head.global_position)
	_check(not car.driving and _rig.body.enabled and absf(eye.x) > 1.22 and absf(eye.x) < 1.8,
			"car exit at " + str(eye))
	_key(KEY_R,true)
	_key(KEY_R,false)
	await _frames(5)
	_check(car.global_transform.is_equal_approx(start) and not car.driving, "car reset")
	await _full_hands(car)


# What is in a hand when you get into the red car, and what an open hand at its wheel costs.
func _full_hands(car: Node3D) -> void:
	var fake = load("res://tests/town/drive/hands.gd").new()
	add_child(fake)
	await fake._begin(_app)
	await fake._trackers()
	var left := _rig.left
	var hose: Node
	for one: Node in _app.house.behaviours:
		if one is Hose:
			hose = one
	await _hose_beside(car, fake, hose)
	await _tall_things(car, fake)
	await _hose_far(car, fake, hose)

	# A box in the left hand: it comes along, X is its own, and A held for .8 s is the way out.
	var box := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3.ONE * .1
	box.add_child(shape)
	_app.add_child(box)
	box.freeze = true
	box.global_position = left.global_position + Vector3(0, .4, 0)
	var thing := Carried.new()
	thing.box = AABB(Vector3.ONE * -.05, Vector3.ONE * .1)
	box.add_child(thing)
	await fake._go(left, box.global_position)
	await fake._grip(left, true)
	await fake._grip(left, false)
	_check(thing.holder == left, "a box in the left hand")
	_key(KEY_E,true)
	_key(KEY_E,false)
	await _frames(12)
	_check(car.driving and thing.holder == left and box.global_position.distance_to(left.global_position) < .05, "you get in with it")
	_key(KEY_W,true)
	var worst := 0.0
	for i in Engine.physics_ticks_per_second:
		await _frames(1)
		worst = maxf(worst, box.global_position.distance_to(left.global_position))
	_key(KEY_W,false)
	_check(thing.holder == left and worst < .05 and car.speed > 1, "it rides along at %.2f m/s, %.3f m from the hand at most" % [car.speed, worst])
	_key(KEY_SPACE,true)
	await _frames(Engine.physics_ticks_per_second)
	_key(KEY_SPACE,false)
	_check(car.speed == 0, "space brakes, and does not go back")
	await _press(fake, left)
	await _frames(4)
	_check(car.driving, "X with a thing in the left hand is not the way out")
	await fake._control(_rig.right, "ax_button", true)
	await _frames(int(.6 * Engine.physics_ticks_per_second))
	_check(car.driving, "nor is A at once")
	await _frames(int(.4 * Engine.physics_ticks_per_second))
	await fake._control(_rig.right, "ax_button", false)
	await _frames(12)
	_check(not car.driving and thing.holder == left and box.global_position.distance_to(left.global_position) < .1, "A held for .8 s is, and the box comes too")
	_app.grabber.release(left)
	box.queue_free()

	# An open hand at the rim, as a headset at 90 Hz has it: two steps in a frame.
	_key(KEY_E,true)
	_key(KEY_E,false)
	await _frames(12)
	_check(car.driving, "in again")
	var ticks := Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 180
	var lap := await _cost()
	for c: XRController3D in _rig.hands:
		c.global_position = car.wheel.part.global_transform * Vector3(.171 if c == _rig.right else -.171, 0, .01)
	var open := await _cost()
	_check(open < 2.5 and car.wheel.hands_on() == 0, "open hands at the wheel cost %.2f ms a frame, in the lap %.2f" % [open, lap])
	for c: XRController3D in _rig.hands:
		await fake._control(c, "grip", 1.0)
	var held := await _cost()
	_check(held < 2.5 and car.wheel.hands_on() == 2, "two hands that hold it cost %.2f ms" % held)
	Engine.physics_ticks_per_second = ticks
	_app.grabber.release_all()
	for c: XRController3D in fake.trackers:
		XRServer.remove_tracker(fake.trackers[c])
	fake.queue_free()


func _press(fake: Node, c: XRController3D) -> void:
	await fake._control(c, "ax_button", true)
	await _frames(3)
	await fake._control(c, "ax_button", false)


# X beside the car with the hose in the left hand turns its nozzle. With the hand empty it gets you in.
func _hose_beside(car: Node3D, fake: Node, hose: Node) -> void:
	var left := _rig.left
	_rig.spawn(car.to_global(Vector3(-1.57,0,0)), PI)
	await _frames(12)
	left.position = _rig.head.position + Vector3(-.2, -.4, -.3)
	await _frames(6)
	var nozzle: Carried = hose.nozzle
	nozzle.body.freeze = false
	nozzle.body.global_position = left.global_position
	_app.grabber.take(left, nozzle)
	await _frames(12)
	_check(nozzle.holder == left, "the hose is in the left hand beside the car")
	var open: bool = hose.nozzle_valve_open
	await _press(fake, left)
	await _frames(6)
	_check(hose.nozzle_valve_open != open and not car.driving, "X turns its nozzle, and nobody gets in")
	hose.tidy()
	await _frames(6)
	await _press(fake, left)
	await _frames(6)
	_check(nozzle.holder == null and car.driving, "X with an empty hand gets you in")
	await _press(fake, left)
	await _frames(6)
	_check(not car.driving, "and out")
	_rig.spawn(car.to_global(Vector3(-1.57,0,0)), PI)
	await _frames(12)


# Beside the red car, the right hand in front of you.
func _beside(car: Node3D) -> void:
	_rig.spawn(car.to_global(Vector3(-1.57,0,0)), PI)
	await _frames(12)
	_rig.right.position = _rig.head.position + Vector3(.2, -.25, -.35)
	await _frames(6)


# Into the right hand, latched by a click of the grip.
func _give(fake: Node, thing: Carried, pose: Transform3D) -> void:
	await fake._grip(_rig.right, true)
	thing.body.freeze = false
	thing.body.global_transform = pose
	_app.grabber.take(_rig.right, thing)
	await fake._grip(_rig.right, false)
	await _frames(6)


# Metres it goes in 2 s with W held.
func _ahead(car: Node3D) -> float:
	var from := car.global_position
	_key(KEY_W,true)
	await _frames(2 * Engine.physics_ticks_per_second)
	_key(KEY_W,false)
	return car.global_position.distance_to(from)


# Home and out of it, from wherever it is.
func _car_home(car: Node3D) -> void:
	car.request_reset()
	await _frames(4)
	car.request_toggle()
	await _frames(6)


# What is taller than .4 m is solid like furniture. In your hand, or let go in the seat, it is no wall to the car.
func _tall_things(car: Node3D, fake: Node) -> void:
	await _beside(car)
	await _press(fake, _rig.left)
	await _frames(6)
	var free := await _ahead(car)      # with nothing in it
	await _car_home(car)
	_check(free > 4.5, "with nothing in your hand it drives %.2f m in 2 s" % free)
	for title: String in ["poker", "broom", "saxophone"]:
		var body: RigidBody3D = _app.house.find_children("Loose " + title, "RigidBody3D", true, false)[0]
		var thing: Carried = body.get_meta("holdable")
		await _beside(car)
		await _give(fake, thing, Transform3D(thing._home.basis, _rig.right.global_position - thing._home.basis * thing.box.get_center()))
		await _press(fake, _rig.left)
		await _frames(6)
		_check(car.driving and thing.holder == _rig.right and body.collision_layer & Layers.FURNITURE, "you get in with the " + title)
		var went := await _ahead(car)
		_check(went > free - .1 and thing.holder == _rig.right, "with the %s in your hand it drives %.2f m in 2 s" % [title, went])
		# Back home it falls through the seat. Out and in again, it lies under the car.
		car.request_reset()
		await _frames(4)
		_app.grabber.release(_rig.right)
		await _frames(int(1.5 * Engine.physics_ticks_per_second))
		await _press(fake, _rig.left)
		await _frames(6)
		_check(not car.driving, "out again without the " + title)
		await _press(fake, _rig.left)
		await _frames(6)
		went = await _ahead(car)
		_check(car.driving and went > free - .1, "with the %s let go in the seat, and you out and in again, %.2f m" % [title, went])
		await _car_home(car)
		thing.tidy()


# The hose ends at 28 m. The nozzle stays there, and the hand you see comes with you.
func _hose_far(car: Node3D, fake: Node, hose: Node) -> void:
	var right := _rig.right
	var nozzle: Carried = hose.nozzle
	await _beside(car)
	await _give(fake, nozzle, Transform3D(nozzle.body.global_basis, right.global_position))
	await _press(fake, _rig.left)
	await _frames(6)
	_check(car.driving and nozzle.holder == right, "in the car with the hose in the right hand")
	car.go(Transform3D(Basis(Vector3.UP, PI/2), Vector3(car.position.x, car.position.y, _app.terrain.zs[2] - 1.76)))
	car._feel(car.position.x, car.position.z, car.basis, car._heights)
	var seen := Hands.collision_hand(right)
	var off := 0.0
	var far := 0.0
	var held := 0.0
	_key(KEY_W,true)
	for i in 9 * Engine.physics_ticks_per_second:
		await _frames(1)
		off = maxf(off, seen.global_position.distance_to(right.global_position))
		far = hose.prop.global_position.distance_to(car.global_position)
		if far > 38:
			break
		if nozzle.holder == right:
			held = far
	_key(KEY_W,false)
	var now := seen.global_position.distance_to(right.global_position)
	_check(far > 38 and held > 25 and held < 31, "the hose comes along to %.1f m from its tap, and is let go there" % held)
	_check(off < 1.0 and now < .05, "the hand you see was %.2f m off yours at most, and is %.3f m off %.0f m away" % [off, now, far])
	await _frames(Engine.physics_ticks_per_second)
	var end := nozzle.body.global_position
	var ground: float = _app.terrain.G + _app.terrain.ground(end.x, end.z)
	_check(absf(end.y - ground) < .1 and nozzle.body.linear_velocity.length() < .1, "and lies in the street, %.3f m above it" % (end.y - ground))
	hose.tidy()
	await _car_home(car)


# Milliseconds a frame, script and physics: the middle one of 60, the best of three times.
func _cost() -> float:
	var best := INF
	for round in 4:
		var times := PackedFloat64Array()
		var was := Time.get_ticks_usec()
		for i in 60:
			await get_tree().process_frame
			times.append((Time.get_ticks_usec() - was) / 1000.0)
			was = Time.get_ticks_usec()
		times.sort()
		if round > 0:   # the first is for settling
			best = minf(best, times[30])
	return best
