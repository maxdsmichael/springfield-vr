# Riding the skateboard, with fake hands: where it waits, on, pushes, steering, brakes, kerbs, everything that
# must stop it, every way off, a ride through half the town, and what all that does to your eyes.
# `--only NAME` runs one part, `--only NAME,NAME` some.
# --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/drive/board.gd
extends "res://tests/town/drive/hands.gd"

const Ride := preload("res://lib/interact/board_ride.gd")
const EASY := {"tilt": .01, "turn": .5, "up": 3.0, "side": 3.1, "gas": 4.2, "brake": 3.6, "hands": .002}
const MIX := .0058   # the mixer takes sounds up 512 samples at a time: half of that, on average
const WAITS := Vector3(6.0, -.34, 8.6)   # the front walk, where the board lies on the first day
const CALM := {"tilt": .01, "turn": .5, "up": 3.0, "side": 1.4, "gas": 2.6, "brake": 2.6, "hands": .002}

var ride: Ride
var board: Node          # its behaviour
var body: RigidBody3D
var land: RefCounted
var _room: Transform3D   # your real room as the deck was pinned,
var _pin := Vector3.INF  # and where you stand easy in it: the deck turns about that spot
var _mark: Vector3       # the same spot, on the deck
var _off := 0.0          # the most those two were apart
var _touched := ""       # the first thing the deck was in
var _begun := []         # sounds begun since it was cleared: [recording, step, pitch, decibels]
var _swishes := []       # and how the board went through grass: [recording, first step, last step, pitch, decibels]


func run(the_app: Node) -> void:
	Settings.file = "user://board-check-%d.cfg" % OS.get_process_id()   # a ride is saved, and not in your own settings
	await _begin(the_app)
	await _trackers()
	player.stick = func() -> Vector2: return left.get_vector2("primary")   # the keys have it on a screen
	land = app.terrain
	for b: Node in app.house.behaviours:
		if b.get_script() == preload("res://behaviours/skateboard.gd"):
			board = b
	body = board.body
	ride = app.board_ride
	Haptics.recording = true
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is AudioStreamPlayer3D and n.stream:
			_begun.append([n.stream, Engine.get_physics_frames(), n.pitch_scale, n.volume_db]))
	var args := OS.get_cmdline_user_args()
	var only := args[args.find("--only") + 1] if "--only" in args else ""
	for part: String in ["waits", "label", "film", "key", "town", "still", "pushes", "arms", "steer", "stance", "balance", "looks", "ground", "kerb", "by_kerb", "clicks", "tail", "put_down", "contact", "grass", "stays", "lies", "holds", "slap", "claps", "by_hand", "doors", "stops", "ways_off", "things", "gentle", "steps", "banks", "cost"]:
		if only.is_empty() or part in only.split(","):
			print("-- ", part)
			await call("_" + part)
	Haptics.recording = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.file))
	await _done()


# ---------- helpers ----------

func _on_land(x: float, z: float) -> Vector3:
	return Vector3(x, land.G + land.ground(x, z), z)


func _way(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


# The board under your head at `at`, nose toward `yaw`, and you facing that way. Hands at your sides.
func _stand(at: Vector3, yaw: float) -> void:
	ride.step_off(false)
	for c in player.hands:
		app.grabber.release(c)
		c.position = Vector3(-.25 if c == left else .25, 1.15, -.1)
	player.head.transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
	player.body.velocity = Vector3.ZERO
	player.spawn(at + Vector3.UP * 3.0, yaw)   # off the deck first: it does not take you twice
	await _frames(2)
	player.body.velocity = Vector3.ZERO
	player.spawn(at, yaw)
	await _frames(12)
	var under := player.head.global_position
	_lay(Vector3(under.x, player.body.global_position.y, under.z), yaw)
	_pin = Vector3.INF
	_off = 0.0
	_touched = ""


func _lay(at: Vector3, yaw: float) -> void:
	var along := _way(yaw)
	board.carried.knock_free()
	body.sleeping_state_changed.emit()   # the house notes that it left its room
	body.global_transform = Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), at + Vector3.UP * .002) * Transform3D(Basis.IDENTITY, -ride._foot())
	body.force_update_transform()
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	board.set_physics_process(true)


func _mount(at: Vector3, yaw: float) -> bool:
	await _stand(at, yaw)
	for i in 2 * Engine.physics_ticks_per_second:
		if ride.riding:
			break
		await _tick()
	if not ride.riding:
		_check(false, "you get on at %s" % at)
	return ride.riding


# The middle of the deck where its wheels are on the ground. On its tail it is counted as if it lay flat.
func _deck() -> Vector3:
	return body.global_transform * (ride._foot() + (ride._bent.affine_inverse().origin if ride.riding else Vector3.ZERO))


# The sounds of that name begun since _begun was cleared.
func _begun_of(sound: String) -> Array:
	return _begun.filter(func(one: Array) -> bool: return one[0].resource_path.contains(sound))


# The moment such a sound is loudest, in seconds of steps: it starts with the step after the one that begins it.
func _heard_at(one: Array, within := .02) -> float:
	return (one[1] + 1.0) / Engine.physics_ticks_per_second + MIX + _loudest_in(one[0], within) / one[2]


# The board has one player for grass, so each step looks at that.
func _hear_grass() -> void:
	var grass: AudioStreamPlayer3D = board.get("_grass") if board else null
	if grass == null or not grass.playing:
		return
	var now := Engine.get_physics_frames()
	if _swishes.is_empty() or _swishes[-1][2] < now - 1:
		_swishes.append([_file_of(grass.stream), now, now, grass.pitch_scale, grass.volume_db])
	_swishes[-1][2] = now


# The name of a recording. One that was decoded has none: then it is the one of the lawn's that is as long.
func _file_of(stream: AudioStream) -> String:
	if stream.resource_path:
		return stream.resource_path.get_file().get_basename()
	for take in Sounds.takes("skateboard_grass"):
		if absf(take.get_length() - stream.get_length()) < .03:
			return take.resource_path.get_file().get_basename()
	return "?"


# One step, and what must hold in each: the spot of the deck you stand on stays under you, and it is in nothing solid.
func _tick(count := 1) -> void:
	for i in count:
		await get_tree().physics_frame
		_hear_grass()
		if not ride.riding:
			_pin = Vector3.INF
			continue
		var room := player.global_transform
		var long := body.global_basis.x
		var deck := Transform3D(Basis(Vector3.UP, atan2(-long.x, -long.z)), _deck())
		if not _pin.is_finite() or not room.basis.is_equal_approx(_room.basis):
			_pin = ride._even
			_mark = deck.affine_inverse() * (room * _pin)
			_room = room
		var now := room.affine_inverse() * (deck * _mark)
		_off = maxf(_off, Vector2(now.x - _pin.x, now.z - _pin.z).length())
		if _touched.is_empty():
			var box := PhysicsShapeQueryParameters3D.new()
			box.shape = BoxShape3D.new()
			box.shape.size = Vector3(.8, .3, .2)
			box.transform = ride._box_at(_deck(), ride._way())
			box.collision_mask = Ride.SOLID
			for hit in player.get_world_3d().direct_space_state.intersect_shape(box, 1):
				_touched = "%s at %s" % [hit.collider.get_path(), _deck().snappedf(.01)]


# Until the deck has gone `metres`, or `seconds` are over. `each` is asked for in every step.
func _go_far(metres: float, seconds: float, each := Callable()) -> float:
	var from := _deck()
	var gone := 0.0
	for i in int(seconds * Engine.physics_ticks_per_second):
		gone = Vector2(_deck().x - from.x, _deck().z - from.z).length()
		if gone >= metres or not ride.riding:
			break
		if each.is_valid():
			each.call(i)
		await _tick()
	return gone


# One arm, or both, from before you to behind you and back again. The board goes the way you face.
func _swing_arms(which: Array, back := .30, after := 24) -> void:
	var hz := Engine.physics_ticks_per_second / 72
	for part: Array in [[-.1, -.38, 18], [-.38, back, 20], [back, back, 3]]:
		for i in int(part[2]) * hz:
			for c: XRController3D in which:
				c.position.z = lerpf(part[0], part[1], (i + 1.0) / (int(part[2]) * hz))
			await _tick()
	for i in after * hz:
		for c: XRController3D in which:
			c.position.z = lerpf(back, -.1, (i + 1.0) / (after * hz))
		await _tick()


func _hold(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _stopped(seconds := 6.0) -> float:
	var most := 0.0
	for i in int(seconds * Engine.physics_ticks_per_second):
		most = maxf(most, ride.speed)
		if ride.speed < .01 and i > 20:
			break
		await _tick()
	return most


func _held() -> bool:
	return _off < .0005 and _touched.is_empty()


func _fine() -> String:
	return "the deck %.4f m off its pin%s" % [_off, "" if _touched.is_empty() else ", IT WAS IN " + _touched]


# ---------- where it waits, and how you learn it ----------

# As on the first day, at your real size, with the board where the town laid it.
func _first_day(at: Vector3, yaw: float) -> void:
	await _stand(at, yaw)
	board.carried.go_back(left)   # frozen again, as at the start
	ride.lay(Vector3(6.6, -.34, 8.6), PI - .26)
	app.settings.boarded = false
	ride._told = false
	ride._ridden = 0.0
	ride._tip.hide()
	await _frames(20)


func _waits() -> void:
	var lies := _deck()
	_check(player.body._movement_providers.count(ride) == 1 and ride.board == board, "the town makes one ride, for the board of Bart's room")
	await _first_day(app.house.spawn_at, 0.0)
	_check(lies.distance_to(_deck()) < .001 and body.global_basis.y.y > .9999, "it waits on the front walk (%s), on its wheels" % lies.snappedf(.01))
	var worst := 0.0
	for wheel in body.get_node("Wheels").wheels:
		var hub: Vector3 = body.global_transform * wheel.rest.origin
		worst = maxf(worst, absf(ride._floor(hub, .1) - (hub.y - wheel.radius)))
	_check(worst < .003 and ride._fits(_deck(), body.global_basis.x), "all four on the paving (%.4f m off at most), and clear of everything" % worst)
	var ahead := PhysicsShapeQueryParameters3D.new()
	ahead.shape = BoxShape3D.new()
	ahead.shape.size = Vector3(.4, 1.4, .4)
	ahead.transform.origin = _deck() + Vector3.UP * .95
	ahead.motion = body.global_basis.x * 4.0
	ahead.collision_mask = Ride.SOLID
	ahead.exclude = [player.body.get_rid(), body.get_rid()]
	_check(player.get_world_3d().direct_space_state.cast_motion(ahead)[0] == 1.0, "and nothing is in its way for the first four metres")
	_check(board.carried.looks.layers != app.house.view.hidden_layer, "you see it")
	# The label.
	var tip: Label3D = ride._tip
	_check(not tip.visible, "from the door no label")
	player.spawn(Vector3(5.7, -.34, 9.5), PI)   # 1.3 m away, your back to it
	await _tick(40)
	_check(not tip.visible, "none behind your back")
	player.spawn(Vector3(5.7, -.34, 9.5), -.8)
	await _tick(40)
	var facing := rad_to_deg(tip.global_basis.z.angle_to((player.head.global_position - tip.global_position) * Vector3(1, 0, 1)))
	_check(tip.visible and tip.transparency == 0.0 and tip.text == Ride.TIP and facing < 1.0 and tip.global_basis.y.y > .9999,
			"1.3 m away, looking at it: the label is there, upright and turned to you (%.1f degrees)" % facing)
	_check(Vector2(tip.global_position.x - _deck().x, tip.global_position.z - _deck().z).length() < .05, "over the board")
	await _tick(5 * 72)
	_check(tip.visible, "for six seconds")
	await _tick(2 * 72)
	_check(not tip.visible, "and then no more")
	player.spawn(_on_land(9.5, 12.2), PI)
	await _tick(40)
	player.spawn(Vector3(5.7, -.34, 9.5), -.8)
	await _tick(80)
	_check(not tip.visible, "not each time you come by")
	# A thousand frames beside it.
	await _tick(1000)
	var none := _time_of(1000)
	_check(not board.is_physics_processing() and not body.get_node("Wheels").is_physics_processing() and body.freeze and not ride.is_active and none < 5.0,
			"a thousand frames beside it: no work but one distance (%.1f us)" % none)


# What hides a letter of the label from you, or "".
func _hidden(tip: Label3D) -> String:
	var box := tip.get_aabb()
	for i in 63:
		var at := tip.global_transform * (box.position + box.size * Vector3((i % 21) / 20.0, (i / 21) * .5, .5))
		var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(player.head.global_position, at, Ride.SOLID))
		if hit:
			return str(hit.collider.get_path()).right(60)
	return ""


# As you ride nothing hides it, and it does not come along in your hand.
func _label() -> void:
	var tip: Label3D = ride._tip
	# From the street you get on facing the house. There a post of the porch stands in the way.
	for yaw: float in [0.0, PI]:
		await _first_day(WAITS, yaw)
		for i in 144:
			if ride.riding:
				break
			await _tick()
		await _tick(50)
		var hidden := _hidden(tip)
		var far := tip.global_position.distance_to(player.head.global_position)
		_check(ride.riding and tip.visible and tip.transparency == 0.0 and hidden.is_empty() and far > .55 and far < 1.6,
				"on it, facing the %s: you can read the whole label, %.2f m away %s" % ["street" if yaw else "house", far, hidden])
		if yaw:
			_check(_ahead(tip.global_position) > 1.35, "and with nothing in the way it stands %.2f m before the middle of the deck" % _ahead(tip.global_position))
	# A post that you roll past pushes it back to you for a moment, and never in a jerk.
	if await _mount(_on_land(26, 17.6), -PI / 2):
		var post := StaticBody3D.new()
		var block := CollisionShape3D.new()
		block.shape = BoxShape3D.new()
		block.shape.size = Vector3(.1, 3, .1)
		post.add_child(block)
		post.collision_layer = Layers.WORLD
		add_child(post)
		post.global_position = _on_land(28.6, 17.8)   # just beside your way: it does not stop you
		ride._tell_how()
		await _tick(40)
		var hidden := 0
		var jerk := 0.0
		var last := tip.global_position - player.head.global_position
		for i in 100:
			ride.speed = 2.0
			await _tick()
			hidden += int(not _hidden(tip).is_empty())
			var now := tip.global_position - player.head.global_position
			jerk = maxf(jerk, now.distance_to(last))
			last = now
		_check(tip.visible and hidden < 12 and jerk < .065, "past a post at 2 m/s: hidden in %d of 100 steps, and it moves %.3f m a step at most" % [hidden, jerk])
		post.free()
	ride.step_off(false)
	# A hand takes the waiting board.
	await _first_day(Vector3(5.7, -.34, 9.5), -.8)
	await _tick(40)
	var shown := tip.visible
	right.global_position = body.global_position + Vector3.UP * .05
	await _tick(4)
	await _control(right, "grip", 1.0)
	await _tick(20)
	_check(shown and board.carried.holder == right and not tip.visible, "a hand takes the waiting board, and the label goes")
	await _control(right, "grip", 0.0)
	await _first_day(Vector3(5.7, -.34, 9.5), -.8)
	ride._hide_tip()
	await _tick(20)
	ride._tell_how()
	await _tick(4)
	ride._hide_tip()   # it was about to come
	await _tick(40)
	_check(not tip.visible, "sent away before it is there, it does not come")


# The film looks at our front lawn, and it has a skateboard of its own.
func _film() -> void:
	await _first_day(Vector3(5.7, -.34, 9.5), -.8)
	await _tick(40)
	var looks: Node3D = board.carried.looks
	var shown := looks.is_visible_in_tree() and ride._tip.is_visible_in_tree()
	var lies := body.global_transform
	app.opening.begin(true)
	var film: Camera3D = app.opening.camera
	var there := 0
	var seen := 0
	for f in range(0, app.opening.FRAMES, 3):
		app.opening.pose(f)
		if film.is_position_in_frustum(_deck()) and film.global_position.distance_to(_deck()) < 60.0:
			there += 1
			seen += int(looks.is_visible_in_tree() or ride._tip.is_visible_in_tree())
	_check(shown and app.opening.active and there > 0 and seen == 0, "the film looks where it waits in %d of its pictures, and shows neither it nor its label (%d)" % [there, seen])
	app.opening.finish()
	await _tick(4)
	_check(looks.is_visible_in_tree() and body.global_transform.is_equal_approx(lies), "after the film it is there again, where it lay")


# On a screen: no hand is tracked, and there are only keys.
func _key() -> void:
	for c: XRController3D in trackers:
		XRServer.remove_tracker(trackers[c])
	await _first_day(Vector3(5.7, -.34, 9.5), -.8)
	await _tick(60)
	_check(ride._tip.visible and ride._tip.text == Ride.TIP_KEY, "on a screen the label names the key")
	var eye := player.head.global_position
	var last := eye
	var before := 0.0
	var fastest := 0.0
	var hardest := 0.0
	var steps := 0
	await _press_e()
	while not ride.riding and steps < 72:
		await get_tree().physics_frame
		var pace := player.head.global_position.distance_to(last) * 72.0
		last = player.head.global_position
		fastest = maxf(fastest, pace)
		hardest = maxf(hardest, absf(pace - before))
		before = pace
		steps += 1
	var over := player.head.global_position - _deck()
	_check(ride.riding and steps < 45 and Vector2(over.x, over.z).length() < .01 and absf(player.body.global_position.y - _deck().y) < .002,
			"E from %.1f m away has you on it in %.2f s, over its middle (%.3f m off)" % [Vector2(eye.x - _deck().x, eye.z - _deck().z).length(), steps / 72.0, Vector2(over.x, over.z).length()])
	_check(fastest < 5.0 and hardest < .6, "in one soft move (%.1f m/s at most, %.2f more from step to step)" % [fastest, hardest])
	_check(not app.car.driving, "and the car did not hear it")
	await _tick(30)
	_check(not ride._tip.visible and app.travel._hint.text == Ride.HINT and app.travel._hint.is_visible_in_tree(), "the label is gone, and the line at the bottom has the keys")
	player.head.rotation.y += PI + .8 - .26   # toward the street: behind it is the porch
	await _tick(4)
	_hold(KEY_W, true)
	await _tick(80)
	_hold(KEY_W, false)
	var pushed := ride.speed
	_hold(KEY_S, true)
	await _tick(144)
	_hold(KEY_S, false)
	_check(pushed > .7 and ride.speed == 0.0, "W pushes (%.1f m/s), S brakes" % pushed)
	await _press_e()
	await _tick(20)
	_check(not ride.riding and absf(player.body.global_position.y - player._floor_under(player.body.global_position)) < .02 and app.travel._hint.text != Ride.HINT, "E again: off, on your feet, and the line is the walking one")
	# Thirty steps for half a second: the last one must not divide by nothing.
	Engine.physics_ticks_per_second = 60
	await _first_day(Vector3(5.7, -.34, 9.5), -.8)
	ride._hop = 0.0
	ride._hop_time = .5
	await _tick(40)
	_check(player.global_position.is_finite() and player.body.global_position.is_finite() and ride.riding, "in a hop of half a second at 60 steps a second you arrive (%s)" % player.body.global_position.snappedf(.01))
	Engine.physics_ticks_per_second = 72
	if not player.global_position.is_finite():
		player.global_transform = Transform3D.IDENTITY
		player.body.global_transform = Transform3D.IDENTITY
	ride.step_off(false)
	# Off the lowest step of the porch.
	await _first_day(Vector3(6.4, 0, 7.2), PI)
	await _press_e()
	await _tick(60)
	_check(ride.riding and absf(player.body.global_position.y - _deck().y) < .002, "from the edge of the porch too, down the steps")
	await _press_e()
	await _tick(20)
	# Not from afar, not through something, not in a film.
	await _first_day(Vector3(4.6, -.34, 9.8), PI)
	await _press_e()
	await _tick(60)
	_check(not ride.riding, "not from %.1f m" % Vector2(4.6 - WAITS.x, 9.8 - WAITS.z).length())
	var wall := StaticBody3D.new()
	var block := CollisionShape3D.new()
	block.shape = BoxShape3D.new()
	block.shape.size = Vector3(2, 2, .1)
	wall.add_child(block)
	wall.collision_layer = Layers.WORLD
	add_child(wall)
	wall.global_position = Vector3(6.0, .6, 9.2)
	await _first_day(Vector3(5.9, -.34, 9.6), PI)
	await _press_e()
	await _tick(60)
	_check(not ride.riding and player.body.global_position.z > 9.4, "not through a wall")
	wall.free()
	# In a film the film itself takes the key. So the ride is told of it here, and what it says without a film is the proof.
	var e := InputEventKey.new()
	e.keycode = KEY_E
	e.pressed = true
	for film: bool in [true, false]:
		await _first_day(Vector3(5.7, -.34, 9.5), -.8)
		app.opening.active = film
		ride._input(e)
		await _tick(60)
		app.opening.active = false
		_check(ride.riding != film, "not in a film" if film else "and the same key without one does it")
		ride.step_off(false)
	# The red car beside it: the nearer one answers, and only one.
	var red: Transform3D = app.car.global_transform
	var door := red * Vector3(-1.6, 0, 0)
	for near: bool in [false, true]:   # the board is nearer, then the car
		await _stand(_on_land(door.x, door.z), PI)
		_lay(_on_land(door.x + .3, door.z) if not near else Vector3(door.x, door.y, door.z) + red.basis.x * -1.1, PI / 2)
		await _tick(20)
		await _press_e()
		await _tick(72)
		_check(ride.riding != near and app.car.driving == near, "beside the red car, %s is nearer: it alone answers" % ("the car" if near else "the board"))
		if ride.riding or app.car.driving:
			await _press_e()
			await _tick(72)
		_check(not ride.riding and not app.car.driving, "and E ends it")
	# Beside its nose the car is nearer, but it lets nobody in there, so it does not count.
	for spot: Array in [[Vector3(-1.5, 0, -2.0), -1.0], [Vector3(1.5, 0, 2.0), 1.0]]:
		var me: Vector3 = red * spot[0]
		var lies: Vector3 = me + red.basis.x * spot[1]
		await _stand(_on_land(me.x, me.z), 0.0)
		_lay(_on_land(lies.x, lies.z), 0.0)
		await _tick(40)
		var asked := ride._car_nearer()
		await _press_e()
		await _tick(72)
		_check(not asked and ride.riding and not app.car.driving, "beside its %s the car is nearer but has no way in: E takes you onto the board" % ("nose" if spot[1] < 0 else "tail"))
		ride.step_off(false)
	for c: XRController3D in trackers:
		XRServer.add_tracker(trackers[c])
	await _tick(4)


func _press_e() -> void:
	_hold(KEY_E, true)
	_hold(KEY_E, false)


# ---------- the whole way ----------

# From the front door on foot to the board, on, round the red car, along the pavement and the street to the
# school, and off: with a fist and by leaning, as you would.
func _town() -> void:
	await _first_day(app.house.spawn_at, PI - .26)
	var under := _deck()
	await _walk([Vector3(5.7, 0, 7.0), Vector3(5.6, -.34, 8.3), under])
	Haptics.clear_recorded()
	for i in 2 * 72:
		if ride.riding:
			break
		await _tick()
	_check(ride.riding, "from the front door you walk onto it, and stand")
	if not ride.riding:
		return
	_touched = ""
	_off = 0.0
	await _tick(40)
	_check(ride._tip.visible and ride._tip_ahead and ride._tip.text == Ride.TIP and _ahead(ride._tip.global_position) > 1.0, "now the label stands before the nose")
	# x, z and how fast you like to go there: slowly round the car, and over the kerb where no grass lies before it. In that
	# he stood now and then for good: 3 of 5 rides that began a few centimetres beside each other did.
	var way := [Vector3(5.3, 11.0, 1.2), Vector3(2.0, 12.4, 1.4), Vector3(-3.5, 12.6, 1.4), Vector3(-5.5, 15.0, 1.4), Vector3(-3.5, 17.6, 1.4), Vector3(2.0, 18.6, 2.0), Vector3(14.0, 18.6, 2.0),
			Vector3(18.5, 17.4, 1.4), Vector3(20.0, 14.8, 1.4), Vector3(17.5, 12.4, 1.4), Vector3(8.6, 12.2, 1.6), Vector3(4, 12.2, 1.6), Vector3(-14, 12.2, 2.8), Vector3(-60, 12.2, 2.8), Vector3(-68, 15.0, 2.8), Vector3(-74, 16.0, 2.8), Vector3(-116, 16.0, 2.8),
			Vector3(-123, 13.6, 1.4), Vector3(-129, 12.6, 1.4)]
	var stood := _under()
	meter_start()
	var began := Engine.get_physics_frames()
	var went: float = await _tour(way)
	var over := meter_stop({"tilt": .01, "turn": .5, "up": 3.0, "side": 3.1, "gas": 4.2, "brake": 3.6})
	print("TOUR ", _worst)
	_check(ride.riding and went > 160.0 and over.is_empty() and _touched.is_empty(), "round the red car, along the pavement and the street to the school: %.0f m in %.0f s %s %s" % [went, (Engine.get_physics_frames() - began) / 72.0, _touched, over])
	_check(not ride._tip.visible, "the label has gone on the way")
	await _control(right, "grip", 0.0)
	await _control(left, "primary", Vector2(0, -1))
	await _stopped()
	await _control(left, "primary", Vector2.ZERO)
	# The ride goes on learning where he stands easy (SETTLE): that is worth 3 cm over so many bends.
	_check(_under().distance_to(stood) < .04, "and you stand where you stood on it (%.3f m off)" % _under().distance_to(stood))
	var at := _deck()
	for i in 24:   # a real step off it
		player.head.position += player.global_basis.inverse() * ride._way().cross(Vector3.UP) * .02
		await _tick()
	await _off_by("a real step off at the school", false, 0.0)
	_check(Vector2(at.x + 128.0, at.z - 12.6).length() < 6.0, "at the school's kerb (%s)" % at.snappedf(.1))
	_check(app.settings.boarded and Settings.new().boarded, "you know it now: it is saved, and the label does not come again")
	# Tidied, it lies in its bedroom: its true place.
	app.tidy()
	await _tick(40)
	_check(body.global_transform.is_equal_approx(board.carried._home) and app.house.view.rooms["barts-room"].has_point(body.global_position) and body.freeze and not ride._tip.visible, "tidied, it lies in its bedroom")


func _ahead(at: Vector3) -> float:
	return (at - _deck()).dot(ride._way())


# Rides along the lines between these points: leans toward a place 6 metres ahead on them, for beside the pavement is grass, and swings a fist back whenever it is slower than that. Your
# arms and your eyes go with the way you roll. Gives back the metres.
func _tour(points: Array) -> float:
	await _control(right, "grip", 1.0)
	var went := 0.0
	var last := _deck()
	var lean := 0.0          # metres to the right, and how fast that changes
	var pull := 0.0
	var swing := 99
	var looks := ride.heading
	var neck := player.head.position + Vector3(0, -.075, .08)
	var begins := Vector2(last.x, last.z)
	for goal: Vector3 in points:
		var line := Vector2(goal.x, goal.y) - begins
		for i in 60 * 72:
			var deck := _deck()
			went += deck.distance_to(last)
			last = deck
			var to := Vector2(goal.x - deck.x, goal.y - deck.z)
			if to.length() < 1.2 or not ride.riding:
				begins = Vector2(goal.x, goal.y)
				break
			var gone := (Vector2(deck.x, deck.z) - begins).dot(line.normalized())
			to = begins + line.normalized() * minf(gone + 6.0, line.length()) - Vector2(deck.x, deck.z)
			var off := angle_difference(atan2(-to.x, -to.y), ride.heading)   # the next point is this much to the right
			var want := signf(off) * (Ride.LEAN_DEAD + minf(absf(off) * .22, .13)) if absf(off) > .02 else 0.0
			pull += ((want - lean) * 12.0 - pull * 7.0) / 72.0   # nobody leans in a jerk
			lean += pull / 72.0
			looks = lerp_angle(looks, ride.heading, .05)
			var room := player.global_basis.inverse()
			var ahead := room * ride._way()
			var aside := ahead.cross(Vector3.UP)
			var at := neck + aside * lean
			var turn := room * Basis(Vector3.UP, looks)
			player.head.transform = Transform3D(turn, at + turn * Vector3(0, .075, -.08))
			if swing > 70 and ride.speed < goal.z - .4:
				swing = 0
			swing += 1
			var reach := .1
			if swing <= 18:
				reach = lerpf(.1, .38, swing / 18.0)
			elif swing <= 41:
				reach = lerpf(.38, -.3, minf((swing - 18) / 20.0, 1.0))
			elif swing <= 65:
				reach = lerpf(-.3, .1, (swing - 41) / 24.0)
			right.position = player.head.position + ahead * reach + aside * .25 + Vector3.DOWN * .45
			await _tick()
		if not ride.riding:
			print("INFO off the board at ", last, " on the way to ", goal)
			break
	for i in 72:   # and stands up straight
		pull += (-lean * 12.0 - pull * 7.0) / 72.0
		lean += pull / 72.0
		player.head.position = neck + player.global_basis.inverse() * ride._way().cross(Vector3.UP) * lean + player.head.basis * Vector3(0, .075, -.08)
		await _tick()
	return went


# ---------- on ----------

func _still() -> void:
	# In its bedroom nobody rides it, and nothing works.
	board.carried.tidy()
	board.tidy()
	await _frames(60)
	_check(not board.is_physics_processing() and not body.get_node("Wheels").is_physics_processing(), "not ridden, the board does no work")
	await _stand(_on_land(26, 17.6), -PI / 2)
	await _tick(100)
	var eye := player.head.global_position
	_check(ride.riding, "on the deck, still for half a second: you ride")
	ride.step_off(false)
	await _tick(80)
	_check(not ride.riding, "stepped off it, it does not take you again at once")
	await _stand(_on_land(26, 17.6), -PI / 2)
	Haptics.clear_recorded()
	await _tick(20)
	eye = player.head.global_position
	var lies: Vector3 = board.carried.looks.global_position   # as you see it
	for i in 60:
		if ride.riding:
			break
		await _tick()
	await _tick(72)
	var gone: float = board.carried.looks.global_position.distance_to(lies)
	var buzzed := {}
	for pulse in Haptics.recorded:
		buzzed[pulse.hand] = true
	_check(ride.riding and player.head.global_position.distance_to(eye) < .002 and gone < .004 and buzzed.size() == 2,
			"getting on moves nothing (you %.4f m, the board %.4f), and both hands feel it" % [player.head.global_position.distance_to(eye), gone])
	_check(app.get_meta("town_driving", false) and body.freeze, "while you ride the town knows it")
	# Beside it, on its edge, walking over it, while a car drives: nothing.
	await _stand(_on_land(26, 17.6), -PI / 2)
	player.global_position.z += .3
	await _tick(80)
	_check(not ride.riding, "beside it nothing happens")
	await _stand(_on_land(26, 17.6), -PI / 2)
	body.rotate_x(PI)
	body.global_position.y += .1
	await _tick(80)
	_check(not ride.riding, "upside down it takes nobody")
	await _stand(_on_land(26, 17.6), -PI / 2)
	app.set_meta("town_driving", true)
	await _tick(80)
	_check(not ride.riding, "while a car drives it takes nobody")
	ride.step_on()
	_check(not ride.riding, "not by the key either")
	app.set_meta("town_driving", false)


# ---------- pushes ----------

func _pushes() -> void:
	var from := _on_land(26, 17.6)
	for how: String in ["strokes", "clicks", "the stick", "the keys"]:
		if not await _mount(from, -PI / 2):
			continue
		meter_start()
		var went := 0.0
		var began := Engine.get_physics_frames()
		var top := 0.0
		match how:
			"strokes":
				await _control(right, "grip", 1.0)
				await _tick(30)
				while went < 50.0 and Engine.get_physics_frames() - began < 3000:
					var was := _deck()
					await _swing_arms([right])
					went += _deck().distance_to(was)
					top = maxf(top, ride.speed)
				await _control(right, "grip", 0.0)
			"clicks":
				went = await _go_far(50.0, 40.0, func(i: int) -> void:
					if i % 90 == 10:
						left.button_pressed.emit("primary_click"))
				top = ride.speed
			"the stick":
				await _control(left, "primary", Vector2(0, 1))
				went = await _go_far(50.0, 40.0)
				top = ride.speed
				await _control(left, "primary", Vector2.ZERO)
			"the keys":
				_hold(KEY_W, true)
				went = await _go_far(50.0, 40.0)
				top = ride.speed
				_hold(KEY_W, false)
		var over := meter_stop(EASY)
		_check(went >= 50.0 and over.is_empty() and _held(), "by %s: %.0f m in %.1f s, %.2f m/s at the end, %s %s" % [how, went, (Engine.get_physics_frames() - began) / 72.0, top, _fine(), over])
		_check(top <= Ride.TOP + .001 and (top > 2.9 and top < 3.05 if how == "the stick" else top > 3.5), "and no faster than it should be")
	ride.step_off(false)


func _arms() -> void:
	var from := _on_land(26, 17.6)
	if not await _mount(from, -PI / 2):
		return
	# Open hands.
	for i in 4:
		await _swing_arms([right] if i % 2 else [left])
	await _swing_arms([left, right])
	_check(ride.speed == 0.0, "arms that swing with open hands do nothing (%.2f m/s)" % ride.speed)
	await _control(left, "grip", 1.0)
	await _control(right, "grip", 1.0)
	await _tick(30)
	# Fists that go slowly, or forward, or only shake.
	for i in 90:
		right.position.z = -.38 + .68 * i / 89.0
		await _tick()
	for i in 20:
		right.position.z = .3 - .68 * i / 19.0
		await _tick()
	for i in 72:
		left.position.z = -.1 + .05 * sin(i * TAU / 12.0)
		await _tick()
	_check(ride.speed == 0.0, "nor does a slow fist, one that goes forward, or one that shakes (%.2f m/s)" % ride.speed)
	Haptics.clear_recorded()
	await _swing_arms([right])
	var one := ride.speed
	_check(absf(one - Ride.STROKE) < .08 and not Haptics.recorded.is_empty() and Haptics.recorded[0].hand == right, "one fist swung back: %.2f m/s, felt in that hand" % one)
	_check(not Sounds.takes("skateboard_push").is_empty() and not ride._voices.is_empty(), "and heard")
	var was := ride.speed
	await _swing_arms([left, right])
	_check(absf(ride.speed - was - Ride.STROKE) < .15, "both at once are one push (%.2f m/s more)" % (ride.speed - was))
	was = ride.speed
	await _tick(8)
	_check(ride.speed > was - .05, "and no brake")
	for i in 5:
		await _swing_arms([left, right], .3)
	was = ride.speed
	meter_start()
	Haptics.clear_recorded()
	for c in player.hands:
		c.position = Vector3(c.position.x, .8, .05)
	var steps := 0
	var heard := 0
	var felt := 0
	while ride.speed > 0.0 and steps < 400:
		await _tick()
		steps += 1
		if not heard and ride._voices.any(func(one: Variant) -> bool: return is_instance_valid(one) and one.stream.resource_path.contains("skateboard_tail")):
			heard = steps
		if not felt and Haptics.recorded.any(func(p: Dictionary) -> bool: return p.frequency == 142.0):
			felt = steps
	var over := meter_stop(EASY)
	_check(was > 3.0 and steps < 400 and over.is_empty() and _worst.brake < 2.4, "both fists down: from %.2f m/s it stands after %.1f s, braking with %.2f m/s2 at most %s" % [was, steps / 72.0, _worst.brake, over])
	var knocks := Haptics.recorded.filter(func(p: Dictionary) -> bool: return p.frequency == 142.0)
	_check(knocks.size() == 2 and not Sounds.takes("skateboard_scrape").is_empty(), "the tail goes down once, felt in both hands (%d)" % knocks.size())
	var knock := _loudest("skateboard_tail")
	var late := (felt - heard - 1) / 72.0 - MIX - knock   # its recording starts one step after it is begun
	_check(heard > 0 and absf(late) < .015, "and felt when it is heard (%.3f s later)" % late)
	var whole := 0
	for c in player.hands:
		var mine := Haptics.recorded.filter(func(p: Dictionary) -> bool: return p.hand == c).map(func(p: Dictionary) -> float: return p.frequency)
		whole += int(mine.find(142.0) >= 0 and mine.size() > mine.find(142.0) + 2 and mine[mine.find(142.0) + 1] == 108.0)
	_check(whole == 2, "the scrape in your hands waits until the knock is over, and then comes (%d hands)" % whole)
	await _control(left, "grip", 0.0)
	await _control(right, "grip", 0.0)
	# Forward is where you look as you push.
	player.head.rotation.y = PI
	await _tick(15)   # the deck comes down from its tail first
	var stood := _deck()
	ride.stroke()
	await _tick(72)
	_check(_deck().x < stood.x - .4 and _held(), "looking back, the push goes back (%.2f m), %s" % [_deck().x - stood.x, _fine()])
	ride.step_off(false)


# Seconds from the beginning of a recording to its loudest moment.
func _loudest(sound: String) -> float:
	return _loudest_in(Sounds.takes(sound)[0])


# `within`: only so many seconds of it are looked at. A landing has a second knock for the other axle.
func _loudest_in(take: AudioStream, within := INF) -> float:
	var samples: AudioStreamWAV = take if take is AudioStreamWAV else Sounds._as_samples(take)
	var data := samples.data
	var most := 0
	var at := 0
	for i in int(minf(data.size() / 2, within * samples.mix_rate)):
		var level := absi(data.decode_s16(i * 2))
		if level > most:
			most = level
			at = i
	return at / float(samples.mix_rate)


# ---------- steering ----------

func _steer() -> void:
	for lean: float in [.03, .11, .20]:
		if not await _mount(_on_land(26, 17.6), -PI / 2):
			return
		ride.speed = 3.0
		await _tick(20)
		var yaw := ride.heading
		for i in 20:
			player.head.position.x = lean * (i + 1) / 20.0
			await _tick()
		meter_start()   # now: your own way to the side is no pull
		await _tick(52)
		var over := meter_stop(EASY)
		var turned := rad_to_deg(angle_difference(ride.heading, yaw))   # to the right
		var most := rad_to_deg(Ride.TURN)
		_check((turned == 0.0 if lean < .04 else turned > 8.0 and turned < most) and over.is_empty() and _held(),
				"leaning %.2f m to the right at 3 m/s turns the board %.1f degrees in a second and you not at all, %.2f m/s2 to the side, %s %s" % [lean, turned, _worst.side, _fine(), over])
		player.head.position.x = 0.0
	if not await _mount(_on_land(26, 17.6), -PI / 2):
		return
	ride.speed = 4.5
	await _control(left, "primary", Vector2(-1, 0))
	meter_start()
	await _tick(60)
	var over := meter_stop(EASY)
	_check(angle_difference(-PI / 2, ride.heading) > .4 and over.is_empty() and _held(), "the stick to the left turns it left, at 4.5 m/s with %.2f m/s2 to the side, %s %s" % [_worst.side, _fine(), over])
	await _control(left, "primary", Vector2.ZERO)
	# A snap turn in mid ride.
	if not await _mount(_on_land(26, 17.6), -PI / 2):
		return
	ride.speed = 3.0
	await _tick(30)
	var room := player.global_basis
	var before := _deck()
	var line := before.z
	player.turner.step_turn_angle = 30.0
	await _control(right, "primary", Vector2(1, 0))
	await _control(right, "primary", Vector2.ZERO)
	await _tick(20)
	var turned := rad_to_deg(room.x.angle_to(player.global_basis.x))
	_check(absf(turned - 30.0) < .5 and absf(angle_difference(ride.heading, -PI / 2)) < .0001 and absf(_deck().z - line) < .002 and _deck().x > before.x + .5 and _held(),
			"a snap turn turns you (%.1f degrees) and not the board (%.4f), which stays on its line (%.4f m), %s" % [turned, rad_to_deg(angle_difference(ride.heading, -PI / 2)), _deck().z - line, _fine()])
	# On the screen: A.
	_hold(KEY_A, true)
	await _tick(40)
	_hold(KEY_A, false)
	_check(angle_difference(-PI / 2, ride.heading) > .2, "A turns it left")
	ride.step_off(false)


# ---------- where you stand, and where you look ----------

# Your head, turned to the left and up, on a neck that stays where it is: as you look aside your eyes go aside
# with it. `back` and `under`: from your eyes to the joint. `lean`: the neck itself, from where _stand has it.
func _look(yaw := 0.0, pitch := 0.0, lean := Vector3.ZERO, back := .08, under := .075) -> void:
	var turn := Basis.from_euler(Vector3(pitch, yaw, 0))
	player.head.transform = Transform3D(turn, Vector3(0, 1.525, .08) + lean + turn * Vector3(0, under, -back))


# On the deck, your eyes `fore` metres nearer its nose than its middle and `aside` to the right.
func _mount_off(at: Vector3, yaw: float, fore: float, aside: float) -> bool:
	await _stand(at, yaw)
	player.global_position += _way(yaw) * fore + _way(yaw).cross(Vector3.UP) * aside
	for i in 2 * Engine.physics_ticks_per_second:
		if ride.riding:
			break
		await _tick()
	if not ride.riding:
		_check(false, "you get on %.2f m toward the nose and %.2f to the right" % [fore, aside])
	return ride.riding


# What lies under your neck, as your feet do: metres from the deck's middle to its nose, and to the right.
func _under() -> Vector2:
	var to := player.global_transform * ride._neck() - _deck()
	return Vector2(to.dot(ride._way()), to.dot(ride._way().cross(Vector3.UP)))


# Degrees the board has turned to the right since it had this heading.
func _turned(from: float) -> float:
	return rad_to_deg(angle_difference(ride.heading, from))


# To a corner of two streets by pushes, round it to the right with the stick, hands off. Gives back the
# seconds it took to turn, and how far it goes on turning by itself in the next four.
func _corner(from: float, x: float) -> Vector2:
	for i in 1500:
		if _deck().x > x - 2.6 or not ride.riding:
			break
		if ride.speed < 1.6:
			ride.stroke()
		await _tick()
	await _control(left, "primary", Vector2(1, 0))
	var steps := 0
	while ride.riding and _turned(from) < 80.0 and steps < 600:
		await _tick()
		steps += 1
	await _control(left, "primary", Vector2.ZERO)
	await _tick(10)
	var after := ride.heading
	await _tick(4 * 72)
	return Vector2(steps / 72.0, _turned(after))


func _stance() -> void:
	var z: float = land.zs[3]
	var x: float = land.xs[4]
	var middle := 0.0
	for fore: float in [0.0, -.2, -.3, -.34, .3]:
		if not await _mount_off(_on_land(x - 14.0, z), -PI / 2, fore, 0.0):
			continue
		var stood := _under()
		var went: Vector2 = await _corner(-PI / 2, x)
		if fore == 0.0:
			middle = went.x
		_check(ride.riding and absf(went.x - middle) < .1 and absf(went.y) < 1.5 and _touched.is_empty(),
				"standing %.2f m from the middle of the deck, a corner takes %.1f s, and after it the board goes straight (%.1f degrees)" % [fore, went.x, went.y])
		_check(_under().distance_to(stood) < .005, "and you still stand on the same spot of it (%.3f m off)" % _under().distance_to(stood))
		var both: Array = await _both_ways()
		_check(ride.riding and both[0] > 5.0 and absf(both[0] - both[1]) < 2.0, "there a lean of .11 m turns it %.1f degrees to the right and %.1f to the left in half a second" % both)
		ride.step_off(false)
	# You go along the deck as it rolls.
	if await _mount(_on_land(x - 14.0, z), -PI / 2):
		ride.stroke()
		await _tick(72)
		for i in 72:
			_look(0.0, 0.0, Vector3(0, 0, .28) * (i + 1) / 72.0)
			await _tick()
		var went: Vector2 = await _corner(-PI / 2, x)
		_check(ride.riding and absf(went.x - middle) < .15 and absf(went.y) < 1.5, "gone to the tail in mid ride, a corner takes %.1f s, and after it the board goes straight (%.1f degrees)" % [went.x, went.y])
	# Beside its line, and you push at once.
	for aside: float in [.06, .12, -.12, .145]:
		if not await _mount_off(_on_land(26, 17.6), -PI / 2, 0.0, aside):
			continue
		var line := _deck().z
		ride.stroke()
		await _tick(40)
		ride.stroke()
		await _tick(248)
		_check(ride.riding and absf(_turned(-PI / 2)) < .5 and absf(_deck().z - line) < .02, "%.3f m beside the line and pushed at once, it goes straight (%.1f degrees, %.2f m off)" % [aside, _turned(-PI / 2), _deck().z - line])
		var yaw := ride.heading
		_look(0.0, 0.0, Vector3(signf(aside) * Ride.LEAN_FULL, 0, 0))
		await _tick(72)
		_check(ride.riding and absf(_turned(yaw)) > 25.0, "and a full lean from there keeps you on (%.1f degrees)" % _turned(yaw))
	# On it you may still shift your feet.
	if await _mount(_on_land(26, 17.6), -PI / 2):
		_look(0.0, 0.0, Vector3(.1, 0, 0))
		await _tick(72)
		ride.stroke()
		await _tick(3 * 72)
		_check(absf(_turned(-PI / 2)) < 1.0, "a tenth of a metre aside after you got on, and a push a second later: straight (%.1f degrees)" % _turned(-PI / 2))
	# Beside it with your eyes over it.
	await _stand(_on_land(26, 17.6), -PI / 2)
	player.global_position.z += .25
	_look(PI / 2, -.9)
	await _tick(100)
	_check(not ride.riding and absf(_under_eyes()) < .15, "standing beside it and looking down at it (your eyes %.2f m from its line) does not get you on" % _under_eyes())
	_look()
	ride.step_off(false)


# How far it turns in half a second when you lean to the right, and then to the left. `at`: your neck, before and after.
func _both_ways(at := Vector3.ZERO, by := .11) -> Array:
	var both := []
	for lean: float in [by, -by]:
		var yaw := ride.heading
		_look(0.0, 0.0, at + player.global_basis.inverse() * ride._way().cross(Vector3.UP) * lean)
		for i in 36:
			ride.speed = 2.0
			await _tick()
		both.append(_turned(yaw) * signf(lean))
		_look(0.0, 0.0, at)
		await _tick(40)
	return both


func _under_eyes() -> float:
	return (player.head.global_position - _deck()).dot(body.global_basis.z)


# Your neck goes aside in a quarter of a second, from so many metres to the right of where _stand has it to so many.
func _sway(from: float, to: float) -> void:
	for i in 18:
		_look(0.0, 0.0, Vector3(lerpf(from, to, smoothstep(0.0, 1.0, (i + 1) / 18.0)), 0, 0))
		await _tick()


# Pushes three times. `late` seconds after the first one you stand up straight, from `lean` to `to`. Gives back the most
# that the board turned meanwhile, in six seconds, and which way.
func _push_and_straighten(lean: float, late: float, to := 0.0) -> float:
	var yaw := ride.heading
	var worst := [0.0]
	var watch := func(_i: int) -> void:
		if absf(_turned(yaw)) > absf(worst[0]):
			worst[0] = _turned(yaw)
	ride.stroke()
	await _go_far(INF, late + .1, watch)
	await _sway(lean, to)
	for i in 2:
		ride.stroke()
		await _go_far(INF, 1.0, watch)
	await _go_far(INF, 4.0, watch)
	return worst[0]


# You look for your balance on the standing board, push, and stand up straight: that was no steering.
func _balance() -> void:
	var from := _on_land(26, 17.6)
	for one: Array in [[.06, 1.0, 0.0], [.10, .5, 0.0], [.10, 1.0, 0.0], [.10, 1.0, 1.0], [-.10, 2.5, .5], [.14, .5, 0.0], [.14, 1.0, 0.0], [-.14, 1.0, 1.5]]:
		if not await _mount(from, -PI / 2):
			continue
		await _tick(10)
		await _sway(0.0, one[0])
		await _tick(int(one[1] * 72))
		var worst: float = await _push_and_straighten(one[0], one[2])
		_check(ride.riding and absf(worst) < 1.5, "leant %.2f m for %.1f s as it stood, straight again %.1f s after the push: it goes straight (%.1f degrees)" % [one[0], one[1], one[2], worst])
		var both: Array = await _both_ways()
		_check(ride.riding and both[0] > 5.0 and both[1] > 5.0, "and then a lean steers to both sides (%.1f and %.1f degrees)" % both)
	# You leant as it took you.
	for lean: float in [.10, -.14]:
		if not await _mount_off(from, -PI / 2, 0.0, lean):
			continue
		await _tick(36 if lean > 0.0 else 0)
		var worst: float = await _push_and_straighten(0.0, 0.0, -lean)
		_check(ride.riding and absf(worst) < 1.5, "leant %.2f m as you got on, and straight with the first push: it goes straight (%.1f degrees)" % [lean, worst])
	# You do stand beside its line.
	if await _mount_off(from, -PI / 2, 0.0, .12):
		ride.stroke()
		for i in 3 * 72:
			await _tick()
		var both: Array = await _both_ways()
		_check(ride.riding and both[0] > 5.0 and both[1] > 5.0, "standing .12 m beside its line, a lean steers to both sides (%.1f and %.1f degrees)" % both)
	# You swayed, and stood straight again before the push.
	if await _mount(from, -PI / 2):
		await _sway(0.0, .1)
		await _sway(.1, -.1)
		await _sway(-.1, 0.0)
		await _tick(20)
		var yaw := ride.heading
		ride.stroke()
		await _tick(3 * 72)
		var straight := _turned(yaw)
		var both: Array = await _both_ways()
		_check(ride.riding and absf(straight) < .5 and both[0] > 5.0 and both[1] > 5.0, "swayed to both sides before the push: straight (%.1f degrees), and then a lean steers (%.1f and %.1f)" % ([straight] + both))
	# You stopped in a bend.
	if await _mount(from, -PI / 2):
		ride.speed = 2.0
		await _sway(0.0, .11)
		await _control(left, "primary", Vector2(0, -1))
		await _stopped()
		await _control(left, "primary", Vector2.ZERO)
		await _tick(72)
		var worst: float = await _push_and_straighten(.11, 0.0)
		_check(ride.riding and absf(worst) < 1.5, "stopped in a lean, pushed on and straight again: it goes straight (%.1f degrees)" % worst)
	# You moved your feet, and there you stay.
	if await _mount(from, -PI / 2):
		await _sway(0.0, .10)
		await _tick(72)
		var yaw := ride.heading
		ride.stroke()
		await _tick(20)
		var straight := _turned(yaw)
		var early: Array = await _both_ways(Vector3(.1, 0, 0), .2)
		_check(ride.riding and absf(straight) < .5 and early[0] > 5.0 and early[1] > 5.0, "moved your feet .10 m instead: straight (%.1f degrees), and at once a good lean steers to both sides (%.1f and %.1f)" % ([straight] + early))
		for i in 12 * 72:
			ride.speed = maxf(ride.speed, 1.0)
			await _tick()
		var both: Array = await _both_ways(Vector3(.1, 0, 0))
		_check(ride.riding and both[0] > 4.0 and both[1] > 4.0, "and in a while a small one does (%.1f and %.1f degrees)" % both)
	_look()
	ride.step_off(false)


func _looks() -> void:
	# Straight on, whatever you look at, and whoever you are: necks differ.
	for neck: Vector2 in [Vector2(.08, .075), Vector2(.1, .1), Vector2(.06, .05)]:
		if not await _mount(_on_land(26, 16.98), -PI / 2):
			return
		_look(0.0, 0.0, Vector3.ZERO, neck.x, neck.y)
		await _tick(3 * 72)
		var worst := 0.0
		var line := _deck().z
		var looked := Vector2.ZERO
		for to: Vector2 in [Vector2(45, 0), Vector2(90, -20), Vector2(-60, 10), Vector2(-90, 0), Vector2(20, -70), Vector2(0, 0)]:
			for i in 29 + 72:
				var now := looked.lerp(to, smoothstep(0.0, 1.0, minf((i + 1) / 29.0, 1.0)))
				_look(deg_to_rad(now.x), deg_to_rad(now.y), Vector3.ZERO, neck.x, neck.y)
				ride.speed = 3.0
				await _tick()
				worst = maxf(worst, absf(_turned(-PI / 2)))
			looked = to
		_check(ride.riding and worst < .5 and absf(_deck().z - line) < .02, "looking all about at 3 m/s, eyes %.2f m before the neck, turns the board %.2f degrees, %.3f m off its line" % [neck.x, worst, _deck().z - line])
	# In a lean you look into the bend, or out of it.
	var turns := []
	for yaw: float in [0.0, -60.0, 60.0]:
		if not await _mount(_on_land(26, 16.98), -PI / 2):
			return
		await _tick(20)
		for i in 72:
			ride.speed = 3.0
			_look(deg_to_rad(yaw), 0.0, Vector3(.11, 0, 0))
			await _tick()
		turns.append(_turned(-PI / 2))
	_check(turns[0] > 8.0 and absf(turns[1] - turns[0]) < .5 and absf(turns[2] - turns[0]) < .5, "in a lean the bend stays the same wherever you look (%.1f, %.1f and %.1f degrees)" % turns)
	# Across the board, as one stands on a real one: down at your feet as you get on, then ahead over your shoulder.
	await _stand(_on_land(26, 17.6), -PI / 2)
	player.global_position.x += .08
	_look(-PI / 2, -1.0)
	for i in 144:
		if ride.riding:
			break
		await _tick()
	for i in 20:
		_look(-PI / 2 * (1.0 - (i + 1) / 20.0), 0.0)
		await _tick()
	ride.stroke()
	await _tick(3 * 72)
	_check(ride.riding and ride.speed > .4 and absf(_turned(-PI / 2)) < .5, "got on sideways, then a look ahead and a push: it goes straight (%.1f degrees)" % _turned(-PI / 2))
	# A turn of your own by the stick does not count either, with your eyes a hand's breadth before your neck.
	if await _mount(_on_land(26, 17.6), -PI / 2):
		for k in 3:
			player.turner.step_turn_angle = 45.0
			await _control(right, "primary", Vector2(1, 0))
			await _control(right, "primary", Vector2.ZERO)
			for i in 40:
				ride.speed = 3.0
				await _tick()
		_check(absf(_turned(-PI / 2)) < .1 and _held(), "three snap turns in mid ride, and it goes straight (%.2f degrees), %s" % [_turned(-PI / 2), _fine()])
		player.turner.step_turn_angle = 30.0
	# On a screen your eyes turn on the spot.
	if await _mount(_on_land(26, 17.6), -PI / 2):
		ride.step_off(false)
		for c: XRController3D in trackers:
			XRServer.remove_tracker(trackers[c])
		await _tick(2)
		ride.step_on()
		for i in 144:
			ride.speed = 3.0
			player.head.rotation.y = -PI / 2 * minf(i / 30.0, 1.0)
			await _tick()
		_check(ride.riding and absf(_turned(-PI / 2)) < .1, "on a screen a look aside turns nothing (%.2f degrees)" % _turned(-PI / 2))
		for c: XRController3D in trackers:
			XRServer.add_tracker(trackers[c])
		await _tick(4)
	player.head.rotation = Vector3.ZERO
	ride.step_off(false)


# ---------- the ground ----------

# Rides from one point toward another, pushed to `speed` until something stops it, and says how far it came.
func _along(from: Vector3, to: Vector3, speed: float) -> float:
	var way := to - from
	if not await _mount(from, atan2(-way.x, -way.z)):
		return 0.0
	Haptics.clear_recorded()
	meter_start()
	var long := Vector2(way.x, way.z).length()
	var free := [true]
	return await _go_far(long, long / speed + 3.0, func(_i: int) -> void:
		free[0] = free[0] and not ride._halted
		if free[0]:
			ride.speed = maxf(ride.speed, minf(ride.speed + 2.5 / Engine.physics_ticks_per_second, speed)))


func _open_entrances() -> void:
	for h: Node in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Door and h.entrance:
			if h.lock:
				h.lock.turn_to(h.lock.low)
			h.set_angle(h.high)


func _ground() -> void:
	_open_entrances()
	for b: Node in app.house.behaviours:
		if b.get_script() == preload("res://behaviours/garage_door.gd"):
			b.seconds = .5
			b.press()
	await _frames(120)
	var z: float = land.zs[3]
	var routes := {
		"up a kerb": [_on_land(30, z - 2.0), _on_land(30, z + 5.4)],   # behind the pavement is lawn
		"down a kerb": [_on_land(30, z + 5.4), _on_land(30, z - 2.0)],
		"from the garage over the drive into the street": [Vector3(15.2, 0, 1.2), _on_land(15.2, 17.4)],
		"from the street up the drive into the garage": [_on_land(15.2, 17.4), Vector3(15.2, 0, 1.4)],
	}
	for title: String in routes:
		for speed: float in [1.0, 3.0]:
			var went: float = await _along(routes[title][0], routes[title][1], speed)
			var over := meter_stop(EASY)
			var long := Vector2(routes[title][1].x - routes[title][0].x, routes[title][1].z - routes[title][0].z).length()
			var seen: bool = board.carried.looks.get_child(0).layers != app.house.view.hidden_layer and board.carried.looks.layers != app.house.view.hidden_layer
			_check(seen, "you still see the board under you")
			_check(went > long - .05 and over.is_empty() and _held(), "%s at %.0f m/s: %.1f of %.1f m, your eyes change speed by %.2f m/s2 up or down, %s %s" % [title, speed, went, long, _worst.up, _fine(), over])
			if "kerb" in title and speed == 3.0:
				_check(Haptics.recorded.size() >= 4 and Sounds.takes("skateboard_land").size() == 3, "and both axles are felt (%d pulses)" % Haptics.recorded.size())
			ride.step_off(false)
	# The joints of the pavement.
	var squares := []
	if await _mount(_on_land(36, 12.2), -PI / 2):
		ride.speed = 2.0
		await _go_far(8.0, 6.0, func(_i: int) -> void:
			if squares.is_empty() or squares.back()[0] != ride._square[0]:
				squares.append([ride._square[0], _deck().x + Ride.TRUCK]))
		var gaps := []
		for i in range(3, squares.size()):   # the first is where it began
			gaps.append(snappedf(squares[i][1] - squares[i - 1][1], .01))
		_check(gaps.size() >= 2 and gaps.all(func(g: float) -> bool: return absf(g - 1.96) < .15), "on the pavement a joint every %s m" % [gaps])
	ride.step_off(false)


const IN_IT := .005   # metres: what lies deeper in a stone or in the street than this is seen to

# The underside of the board as it is drawn, in the frame of its drawing: the lowest point of the deck and the trucks in each
# little square. The wheels are not in it: they turn.
func _outline() -> PackedVector3Array:
	var looks: MeshInstance3D = board.carried.looks
	var low := {}
	for i in looks.mesh.get_surface_count():
		for at: Vector3 in looks.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			var square := Vector2i(roundi(at.x * 100.0), roundi(at.z * 60.0))
			if not low.has(square) or at.y < low[square].y:
				low[square] = at
	return PackedVector3Array(low.values())


# The deepest that the board is in a kerbstone or in the street now, in metres, as both are drawn: [how deep, which part]. The stone's face is
# at z `stone`, and north of it is the street.
func _depth(outline: PackedVector3Array, stone: float) -> Array:
	var deepest := 0.0
	var part := "nothing"
	var looks: MeshInstance3D = board.carried.looks
	var middle: float = board.carried.box.get_center().x
	for at in outline:
		var deep := _in_stone(looks.global_transform * at, stone)
		if deep > deepest:
			deepest = deep
			var along: float = (at.x - middle) * ride._fore
			part = "the nose" if along > .27 else "the tail" if along < -.27 else "the belly" if absf(along) < .16 else "a truck"
	for wheel in body.get_node("Wheels").wheels:
		var low := _low_of(wheel)
		var hub: Vector3 = wheel.part.global_position
		var ahead := (low - hub).normalized()
		ahead = Vector3(ride._way().x, 0, ride._way().z)
		for k in range(-5, 6):
			var deep := _in_stone(hub + (low - hub).rotated(ahead.cross(Vector3.UP), k * .25), stone, .07)
			if deep > deepest:
				deepest = deep
				part = "a wheel"
	return [deepest, part]


# Of one point: the shortest way out of it, up or to the side. A wheel that rolls down from the stone onto the pavement behind it, 6 mm lower, is no matter of the stone: `within`.
func _in_stone(at: Vector3, stone: float, within := 9.0) -> float:
	var past := at.z - stone
	if past > 0.0 and past < within:
		var top := _on_land(at.x, stone + .3).y + .02
		if at.y > top:
			return 0.0
		return clampf(_drawn(Vector3(at.x, top, at.z)) - at.y, 0.0, past)
	if past < 0.0 and at.y < _on_land(at.x, stone - .5).y + .015:
		return maxf(_drawn(at) - at.y, 0.0)
	return 0.0


# How high each axle is over the ground: the front one, the back one. Of its two wheels the lower one counts. The kerbstone
# stands 6 mm over the pavement, and a wheel leans on its edge until its middle is 2 cm past it: that is still on the ground.
func _axles_over() -> Vector2:
	var over := Vector2.INF
	var side := ride._way().cross(Vector3.UP)
	for i in 4:
		var axle := i / 2
		var at := ride._at + ride._way() * (Ride.TRUCK if axle == 0 else -Ride.TRUCK) + side * (.0825 if i % 2 else -.0825)
		var ground := ride._floor(Vector3(at.x, ride._truck[axle], at.z), .3, true, ride._stone)
		at -= ride._way() * .02
		var behind := ride._floor(Vector3(at.x, ride._truck[axle], at.z), .3, true, ride._stone)
		over[axle] = minf(over[axle], ride._truck[axle] - (behind if behind > ground and behind < ground + .007 else ground))
	return over


# Over a kerb as a skater goes: each axle is lifted just before the stone and lands on it, or falls behind it no faster than the deck
# clears it. Nothing of the board is ever in what is drawn, no wheel is in the air for long, and it is heard as it lands.
func _kerb() -> void:
	var stone: float = land.zs[3] + land.KERB
	var outline := _outline()
	for up: bool in [true, false]:
		for ask: Array in [[0.0, 1.0, false], [0.0, 2.0, false], [0.0, 3.0, true], [0.0, 4.5, false], [40.0, 1.0, false], [-40.0, 2.0, true], [20.0, 3.0, false], [40.0, 4.5, false]]:
			var yaw := (PI if up else 0.0) + deg_to_rad(ask[0])
			var way := _way(yaw)
			if not await _mount(_on_land(30, stone + (-2.0 if up else 1.9)), yaw + (PI if ask[2] else 0.0)):
				return
			if ask[2]:   # the other end of the board first
				player.head.rotation.y = PI
				await _tick(4)
			await _over_kerb(outline, stone, way, ask[1], "%s a kerb at %.1f m/s, %.0f degrees aslant%s" % ["up" if up else "down", ask[1], ask[0], ", its nose behind" if ask[2] else ""])
			player.head.rotation = Vector3.ZERO
	await _kerb_halts(outline, stone)
	await _along_kerb(outline, stone)


func _over_kerb(outline: PackedVector3Array, stone: float, way: Vector3, speed: float, says: String) -> void:
	var hz := float(Engine.physics_ticks_per_second)
	_begun.clear()
	ride.speed = speed
	await _tick(8)
	meter_start()
	var worst := [0.0, "nothing"]
	var where := 0.0
	var steps := 0
	var jerk := 0.0
	var aloft := Vector2.ZERO    # steps that each axle is in the air
	var was := Vector2.ZERO
	var peak := Vector2.ZERO
	var line := []               # how high the axles are, step by step
	var landed := []
	var softest := 1.0
	var leap := 0.0
	var part := 1.0
	for i in 400:
		if not ride.riding or (ride._at.z - stone) * signf(way.z) > .75:
			break
		ride.speed = speed
		await _tick()
		var over := _axles_over()
		for k in 2:
			aloft[k] += float(over[k] > .002)
			peak[k] = maxf(peak[k], over[k])
			if was[k] > .002 and over[k] <= .002 and peak[k] > .02:   # the pavement lies 6 mm under the stone: that is no landing
				peak[k] = 0.0
				landed.append((Engine.get_physics_frames() - 2.0 + (was[k] - .002) / (was[k] - over[k])) / hz)
		was = over
		line.append(Vector2(ride._truck[0], ride._truck[1]))
		if line.size() > 2:
			var bent: Vector2 = line[-1] - line[-2] * 2.0 + line[-3]
			jerk = maxf(jerk, maxf(absf(bent.x), absf(bent.y)))
		var rolls: float = lerpf(1.0, board.ON_TAIL, board.lifted)
		leap = maxf(leap, absf(linear_to_db(rolls) - linear_to_db(part)))
		part = rolls
		softest = minf(softest, rolls)
		await get_tree().process_frame   # as it is drawn
		var now := _depth(outline, stone)
		steps += int(now[0] > IN_IT)
		if now[0] > worst[0]:
			worst = now
			where = (ride._at.z - stone) * signf(way.z)
	var over_eyes := meter_stop(EASY)
	await _tick(8)
	part = lerpf(1.0, board.ON_TAIL, board.lifted - ride._raised)   # it may brake for a hedge by now
	var late := []
	var knocks: Array = _begun_of("skateboard_land").map(_heard_at)
	for i in mini(landed.size(), knocks.size()):
		late.append(roundi((knocks[i] - landed[i]) * 1000.0))
	_check(worst[0] <= IN_IT, says + ": nothing of it is in the stone or the street (%.0f mm of %s, its middle %.2f m past the stone, %d steps)" % [worst[0] * 1000.0, worst[1], where, steps])
	var most := maxf(.38, .14 * speed) + speed / hz
	_check(aloft.x > 0 and aloft.y > 0 and maxf(aloft.x, aloft.y) * speed / hz <= most, says + ": its front wheels are off the ground for %.0f cm and %.0f ms, the back ones for %.0f and %.0f" % [aloft.x * speed / hz * 100.0, aloft.x / hz * 1000.0, aloft.y * speed / hz * 100.0, aloft.y / hz * 1000.0])
	_check(jerk < .016, says + ": no jerk from one step to the next (%.0f mm)" % (jerk * 1000.0))
	_check(landed.size() == 2 and knocks.size() == 2 and late.all(func(ms: int) -> bool: return absi(ms) <= 16), says + ": %d knocks, %s ms after its wheels land" % [knocks.size(), late])
	_check(softest < .75 and leap < 1.5 and part > .99, says + ": in the air it rolls softer (%.1f dB), never by a leap (%.1f dB in a step), and then as before (%.1f dB)" % [linear_to_db(softest), leap, linear_to_db(part)])
	_check(over_eyes.is_empty() and _held(), says + ": your eyes rise and sink softly, by %.2f m/s2 at most, %s %s" % [_worst.up, _fine(), over_eyes])
	ride.step_off(false)


# Whoever stops at a kerb or turns away from it stands on all four wheels.
func _kerb_halts(outline: PackedVector3Array, stone: float) -> void:
	# The brake is pressed at so many metres before the stone, and let go as the board stands.
	for up: bool in [true, false]:
		for far: float in [1.2, .9, .7, .5, .3, .1, -.1]:
			if not await _mount(_on_land(30, stone + (-2.0 if up else 1.9)), PI if up else 0.0):
				return
			var toward := 1.0 if up else -1.0
			var worst := [0.0, "nothing"]
			while (stone - ride._at.z) * toward > far:
				ride.speed = 1.6
				await _tick()
			await _control(left, "primary", Vector2(0, -1))
			var i := 0
			while i < 400 and ride.speed > .01:
				i += 1
				await _tick()
				await get_tree().process_frame
				var now := _depth(outline, stone)
				worst = now if now[0] > worst[0] else worst
			await _control(left, "primary", Vector2.ZERO)
			await _tick(40)
			await get_tree().process_frame
			var now := _depth(outline, stone)
			worst = now if now[0] > worst[0] else worst
			var over := _axles_over()
			_check(ride.speed < .01 and maxf(over.x, over.y) < .002 and worst[0] <= IN_IT, "%s a kerb, the brake pressed %.1f m before it: it stands on its wheels (%.0f and %.0f mm over the ground), its middle %.2f m before the stone, %.0f mm of %s in it" % ["up" if up else "down", far, over.x * 1000.0, over.y * 1000.0, (stone - ride._at.z) * toward, worst[0] * 1000.0, worst[1]])
			# And from there one push takes it over.
			for k in 3:
				ride.stroke()
				await _tick(40)
			_check((ride._at.z - stone) * toward > .3 and ride.riding, "and from there you push on over it (%.2f m past it)" % ((ride._at.z - stone) * toward))
			ride.step_off(false)
	# So slow that it could not climb: it stands before the stone.
	if await _mount(_on_land(30, stone - 1.0), PI):
		ride.speed = .45
		var over := Vector2.ZERO
		for i in 900:
			await _tick()
			over = over.max(_axles_over())
			if ride.speed < .01:
				break
		await _tick(30)
		_check(ride.speed < .02 and maxf(_axles_over().x, _axles_over().y) < .002, "rolling out before a kerb it stands on its wheels, %.2f m before the stone (lifted by %.0f mm at most)" % [stone - ride._at.z, maxf(over.x, over.y) * 1000.0])
		# Looked round, and pushed back the way it came.
		player.head.rotation.y = PI
		await _tick(4)
		ride.stroke()
		over = Vector2.ZERO
		for i in 72:
			await _tick()
			over = over.max(_axles_over())
		_check(ride._at.z < stone - .8 and maxf(over.x, over.y) < .002, "rolled back from there, to %.2f m before the stone, no wheel leaves the ground (%.1f mm)" % [stone - ride._at.z, maxf(over.x, over.y) * 1000.0])
		player.head.rotation = Vector3.ZERO
		ride.step_off(false)
	# Nearly along the kerb, and away from it at the last moment.
	for off: float in [.6, .5, .4, .3]:
		var yaw := PI + deg_to_rad(65.0)
		var way := _way(yaw)
		if not await _mount(_on_land(24, stone - off) - way * 1.2, yaw):
			return
		var worst := [0.0, "nothing"]
		var lifted := 0.0
		var turned := false
		for i in 200:
			ride.speed = 1.5
			if not turned and stone - ride._at.z < off:
				turned = true
				(trackers[left] as XRControllerTracker).set_input("primary", Vector2(-1.0 if way.x > 0.0 else 1.0, 0))
			await _tick()
			await get_tree().process_frame
			lifted = maxf(lifted, maxf(_axles_over().x, _axles_over().y))
			var now := _depth(outline, stone)
			worst = now if now[0] > worst[0] else worst
			if ride._way().z < -.3:
				break
		await _control(left, "primary", Vector2.ZERO)
		await _tick(20)
		var over := _axles_over()
		# Along the gutter, which slopes across, a wheel is 4.4 mm in it already: an axle feels the ground in its middle only.
		_check(worst[0] <= .0055 and maxf(over.x, over.y) < .002, "turned away %.2f m before a kerb: %.1f mm of %s in it, its wheels were %.0f mm up and are %.0f and %.0f now" % [off, worst[0] * 1000.0, worst[1], lifted * 1000.0, over.x * 1000.0, over.y * 1000.0])
		ride.step_off(false)


# Along a kerb in long bends, on the street and on the pavement: it looks over the stone again and again, and never hops. And
# nearly along it over it: the stone is where the board believes it to be, or it would be in it.
# (6 mm: with one axle in the gutter and the other on the stone no wheel can lie quite flat.)
func _along_kerb(outline: PackedVector3Array, stone: float) -> void:
	for up: bool in [true, false]:
		var yaw := PI / 2 + deg_to_rad(12.0 if up else -12.0)
		if not await _mount(_on_land(40, stone + (-.5 if up else .6)), yaw):
			return
		var worst := [0.0, "nothing"]
		var askew := 0.0
		for i in 230:
			ride.speed = 1.5
			await _tick()
			await get_tree().process_frame
			var now := _depth(outline, stone)
			worst = now if now[0] > worst[0] else worst
			for edge in ride._edges:
				if edge.on and edge.tries == 0:
					askew = maxf(askew, absf(edge.along.z))
		_check((ride._at.z - stone) * (1.0 if up else -1.0) > .3 and worst[0] <= .006 and askew < .03, "nearly along a kerb %s it: %.0f mm of %s in it, and the board knows how the stone lies to %.1f degrees" % ["up" if up else "down", worst[0] * 1000.0, worst[1], rad_to_deg(asin(askew))])
		ride.step_off(false)
	for off: float in [-.7, .7]:
		if not await _mount(_on_land(40, stone + off), PI / 2):
			return
		var most := 0.0
		var nearest := INF
		var saw := 0
		for i in 660:
			ride.speed = 1.0
			(trackers[left] as XRControllerTracker).set_input("primary", Vector2(signf(off) * (-1.0 if ((i + 55) / 110) % 2 else 1.0), 0))
			await _tick()
			most = maxf(most, maxf(_axles_over().x, _axles_over().y))
			nearest = minf(nearest, absf(ride._at.z - stone))
			saw += int(ride._edges.any(func(edge: Object) -> bool: return edge.on))
		await _control(left, "primary", Vector2.ZERO)
		_check(saw > 40 and most < .002 and ride.riding, "in bends along a kerb, %s, %.2f m from the stone at least: it sees it in %d steps and no wheel leaves the ground (%.1f mm)" % ["on the street" if off < 0.0 else "on the pavement", nearest, saw, most * 1000.0])
		ride.step_off(false)


# A board that you stand on stays where it is, the wheels run along a kerbstone and not into it, a low narrow thing is hopped over
# like a kerb, and a storm drain is iron and no lawn.
func _by_kerb() -> void:
	var stone: float = land.zs[3] + land.KERB
	var outline := _outline()
	await _at_rest(outline, stone)
	await _nearly_along(outline, stone)
	await _over_blocks(outline)
	await _over_drains()


# It lies with its nose or its tail at the stone, as after it rolled there alone. You stand on it, and do nothing.
func _at_rest(outline: PackedVector3Array, stone: float) -> void:
	for ask: Array in [[0.0, false], [10.0, false], [20.0, false], [35.0, false], [20.0, true], [30.0, true]]:
		var way := _way(PI + deg_to_rad(ask[0]))
		var far := (Ride.HALF + .005) * cos(deg_to_rad(ask[0])) + .05 * sin(deg_to_rad(ask[0]))
		var at := _on_land(30, stone - far)
		if not await _mount(at, PI + deg_to_rad(ask[0]) + (PI if ask[1] else 0.0)):
			return
		await _tick(2)
		var from := ride._at
		var fast := 0.0
		var over := Vector2.ZERO
		for i in 180:
			await _tick()
			fast = maxf(fast, ride.speed)
			over = over.max(_axles_over())
		var says := "%s at the stone, %.0f degrees aslant" % ["your back to it, its tail" if ask[1] else "its nose", ask[0]]
		from.y = ride._at.y   # the gutter has tipped it
		_check(ride._at.distance_to(from) < .002 and fast < .005 and maxf(over.x, over.y) < .002, says + ": you only stand on it, and it stands (%.2f m in %.1f s, %.2f m/s at most, its wheels %.0f mm up)" % [ride._at.distance_to(from), 2.5, fast, maxf(over.x, over.y) * 1000.0])
		# Then one push. A board that is dropped there alone rolls down the gutter, and its own solid nose leans on the land's, which is
		# a slope under the stone: it may lie some way in it. From that it comes out, and gets no deeper.
		var worst := _depth(outline, stone)
		var may := maxf(worst[0], IN_IT)
		ride.stroke()
		over = Vector2.ZERO
		for i in 200:
			await _tick()
			await get_tree().process_frame
			over = over.max(_axles_over())
			var now := _depth(outline, stone)
			worst = now if now[0] > worst[0] else worst
			if absf(ride._at.z - stone) > .9:
				break
		if ask[1]:
			_check(ride._at.z < stone - .7 and worst[0] <= may and maxf(over.x, over.y) < .002, says + ": pushed off, it rolls away on its wheels (%.0f mm up), %.0f mm of %s in the stone" % [maxf(over.x, over.y) * 1000.0, worst[0] * 1000.0, worst[1]])
		else:
			_check(ride._at.z > stone + .4 and worst[0] <= may, says + ": one push takes it over the kerb, %.0f mm of %s in the stone, at most %.0f as it lay (%.2f m past it)" % [worst[0] * 1000.0, worst[1], may * 1000.0, ride._at.z - stone])
		ride.step_off(false)


# From the street and from the pavement, with the kerb nearly along the way.
func _nearly_along(outline: PackedVector3Array, stone: float) -> void:
	var hz := float(Engine.physics_ticks_per_second)
	for up: bool in [true, false]:
		var toward := 1.0 if up else -1.0
		for ask: Array in [[15.0, 3.0], [11.0, 1.5], [8.0, 1.0], [8.0, 3.0], [6.0, 1.5], [6.0, 4.5], [3.0, 2.0]]:   # degrees between the way and the stone, metres a second
			var aside := deg_to_rad(ask[0])
			var off := .16 + .3 * sin(aside) + minf(ask[1] * .45, 1.3) * sin(aside)
			if not await _mount(_on_land(30, stone - toward * off), PI / 2 + aside * toward):
				return
			ride.speed = ask[1]
			await _tick(8)
			meter_start()
			var most := .0
			var worst := [0.0, "nothing"]
			var turned := 0.0
			var line := []
			var rate := 0.0
			for i in int(8.0 * hz):
				ride.speed = ask[1]
				await _tick()
				await get_tree().process_frame
				line.append(_tilt_now())
				if line.size() > 2:
					rate = maxf(rate, absf(line[-1] - 2.0 * line[-2] + line[-3]))
				var now := _depth(outline, stone)
				worst = now if now[0] > worst[0] else worst
				most = maxf(most, maxf(_axles_over().x, _axles_over().y))
				if (ride._at.z - stone) * toward > .55 or ride._at.x < 15.0:
					break
			var over_eyes := meter_stop(EASY)
			turned = rad_to_deg(asin(absf(ride._way().z)))
			var says := "%s, %.0f degrees off the kerb's line at %.1f m/s" % ["on the street" if up else "on the pavement", ask[0], ask[1]]
			_check(worst[0] <= .007 and rate < 6.0, says + ": %.1f mm of %s in the stone, its tilt changes by %.1f degrees from step to step at most" % [worst[0] * 1000.0, worst[1], rate])
			_check(over_eyes.is_empty() and _held(), says + ": your eyes go to the side by %.1f m/s2 at most, %s %s" % [_worst.side, _fine(), over_eyes])
			if up and ask[0] < 9.0:
				_check(most < .002 and turned < 1.0 and stone - ride._at.z < .16, says + ": the stone turns it, and it runs along it on its wheels (%.1f mm up, %.1f degrees off it, its middle %.3f m from the stone)" % [most * 1000.0, turned, stone - ride._at.z])
			else:
				_check((ride._at.z - stone) * toward > .3, says + ": it goes over (%.2f m past the stone)" % ((ride._at.z - stone) * toward))
			ride.step_off(false)
	# Beside the stone, swaying a little, and then away from it. The kerbstones stand 6 mm over the walk, and a wheel may be on both.
	for off: float in [.15, .17, .20, -.12, -.17]:
		if not await _mount(_on_land(24, stone - off), -PI / 2 if off < 0.0 else PI / 2):
			return
		var most := 0.0
		var worst := [0.0, "nothing"]
		var right := ride._way().cross(Vector3.UP).z * signf(off)   # 1: to its right is the stone
		for i in 260:
			ride.speed = 2.0
			var lean: float = .3 * sin(i * TAU / 72.0) if i < 170 else -right
			(trackers[left] as XRControllerTracker).set_input("primary", Vector2(lean, 0))
			await _tick()
			await get_tree().process_frame
			most = maxf(most, maxf(_axles_over().x, _axles_over().y))
			var now := _depth(outline, stone)
			worst = now if now[0] > worst[0] else worst
			if absf(ride._at.z - stone) > .8:
				break
		await _control(left, "primary", Vector2.ZERO)
		_check(worst[0] <= IN_IT and most < .007 and absf(ride._at.z - stone) > .5, "along the stone, %.2f m beside it %s, to and fro, and then away: %.1f mm of %s in it, its wheels %.1f mm up, %.2f m away" % [absf(off), "on the street" if off > 0.0 else "on the pavement", worst[0] * 1000.0, worst[1], most * 1000.0, absf(ride._at.z - stone)])
		ride.step_off(false)


func _tilt_now() -> float:   # of the drawn deck, in degrees
	return rad_to_deg(asin(clampf(body.global_basis.x.y, -1.0, 1.0)))


# A concrete stop of a parking space is 15 cm high and 22 long. And wider ones.
func _over_blocks(outline: PackedVector3Array) -> void:
	var x := 22.0
	for long: float in [.22, .32, .5]:
		_slab(x, .15, long)
		for ask: Array in [[1.0, 0.0], [2.0, 0.0], [3.0, 0.0], [4.5, 0.0], [2.0, 25.0]]:
			var way := Vector3.LEFT.rotated(Vector3.UP, deg_to_rad(ask[1]))
			var from := _on_land(x - long * .5, 17.6) - way * 1.9
			if not await _mount(_on_land(from.x, from.z), atan2(-way.x, -way.z)):
				return
			var worst := 0.0
			var rate := 0.0
			var line := []
			while ride.riding and (ride._at - from).dot(way) < 2.9 and line.size() < 400:
				ride.speed = ask[0]
				await _tick()
				await get_tree().process_frame
				worst = maxf(worst, _depth_in_block(outline, x, long, .15))
				line.append(_tilt_now())
				if line.size() > 2:
					rate = maxf(rate, absf(line[-1] - 2.0 * line[-2] + line[-3]))
			_check(ride.riding and (ride._at - from).dot(way) > 2.8 and worst <= IN_IT and rate < 9.0, "over a block 15 cm high and %.0f long at %.1f m/s, %.0f degrees aslant: %.0f mm in it, its tilt changes by %.1f degrees from step to step at most" % [long * 100.0, ask[0], ask[1], worst * 1000.0, rate])
			ride.step_off(false)
		get_tree().call_group("slabs", "free")
		await _frames(3)


# The deepest that the board is in a block that _slab() laid there.
func _depth_in_block(outline: PackedVector3Array, x: float, long: float, high: float) -> float:
	var top := _on_land(x, 17.6).y + high
	var most := 0.0
	var looks: Transform3D = board.carried.looks.global_transform
	for at in outline:
		most = maxf(most, _in_box(looks * at, x, long, top))
	for wheel in body.get_node("Wheels").wheels:
		var low := _low_of(wheel)
		var hub: Vector3 = wheel.part.global_position
		for k in range(-5, 6):
			most = maxf(most, _in_box(hub + (low - hub).rotated(ride._way().cross(Vector3.UP), k * .25), x, long, top))
	return most


func _in_box(at: Vector3, x: float, long: float, top: float) -> float:
	return maxf(minf(top - at.y, minf(x - at.x, at.x - x + long)), 0.0)


# The grate in the gutter and the iron hood over the mouth in the kerb. An axle feels the ground in its middle only, and the ribs of
# the hood and the rim of the round lid behind it are 6 mm high: so far a wheel may be in them.
func _over_drains() -> void:
	var done := 0
	for inlet: Object in land.get_meta(&"drains").get_ref().inlets:
		if absf(inlet.out.y) < .9 or done == 3 or absf(inlet.at.x) > 100.0:
			continue
		var way := Vector3(-inlet.out.x, 0, -inlet.out.y)
		var stone := Vector3(inlet.at.x, 0, inlet.at.y)
		if not ride._fits(_on_land(stone.x + way.x * 1.2, stone.z + way.z * 1.2), way):
			continue
		done += 1
		for up: bool in [true, false]:
			var from := stone - way * (1.6 if up else -1.2)
			if not await _mount(_on_land(from.x, from.z), atan2(-way.x, -way.z) + (0.0 if up else PI)):
				return
			var swishes := _swishes.size()
			_begun.clear()
			var soft := 0
			var blades := 0
			var deep := 0.0
			var where := ""
			for i in 300:
				ride.speed = 1.5
				await _tick()
				await get_tree().process_frame
				var past := (ride._at - stone).dot(way)
				if (past > .7 if up else past < -1.0) or not ride.riding:
					break
				soft += int(board.held > 0.0)
				blades += int(board._tufts.any(func(tuft: Node3D) -> bool: return tuft.visible))
				for wheel in body.get_node("Wheels").wheels:
					var low := _low_of(wheel)
					var sunk := _drawn(low) - low.y
					if sunk > deep:
						deep = sunk
						where = "%.2f m past the stone" % (low - stone).dot(way)
			_check(soft == 0 and blades == 0 and _swishes.size() == swishes and _begun_of("land_soft").is_empty(), "%s a kerb over a storm drain at x %.0f: it is no lawn (%d steps on grass, %d with blades round a wheel, %d sounds of grass)" % ["up" if up else "down", stone.x, soft, blades, _swishes.size() - swishes + _begun_of("land_soft").size()])
			_check(deep <= .007, "and no wheel sinks into its iron (%.1f mm, %s)" % [deep * 1000.0, where])
			ride.step_off(false)
	_check(done > 0, "%d storm drains were ridden over" % done)


# A block that lies on the street, from x westward for so many metres, so high.
func _slab(x: float, high: float, long := 2.4) -> void:
	var slab := StaticBody3D.new()
	var block := CollisionShape3D.new()
	block.shape = BoxShape3D.new()
	block.shape.size = Vector3(long, 1.0, 2.0)
	slab.add_child(block)
	slab.collision_layer = Layers.WORLD
	slab.add_to_group("slabs")
	add_child(slab)
	slab.global_position = _on_land(x, 17.6) + Vector3(-long * .5, high - .5, 0)


# Rolls at one speed. Gives back how long after its moment each click or knock was heard, in seconds, and how many moments there were.
# A landing is for an upright edge on the way, up or down: the moment when an axle's wheels are on the ground again.
func _late(sound: String, from: Vector3, to: Vector3, speed: float) -> Array:
	var way := (Vector3(to.x, 0, to.z) - Vector3(from.x, 0, from.z)).normalized()
	if not await _mount(from, atan2(-way.x, -way.z)):
		return [[], 0]
	var hz := float(Engine.physics_ticks_per_second)
	var moments := []
	_begun.clear()
	ride.speed = speed
	var last := ride._at
	var high := Vector2.ZERO
	var peak := Vector2.ZERO
	while (ride._at - from).dot(way) < Vector2(to.x - from.x, to.z - from.z).length() and ride.riding:
		ride.speed = speed
		await _tick()
		var step := Engine.get_physics_frames() - 1
		var over := _axles_over()
		for k in 2:
			var axle: float = Ride.TRUCK if k == 0 else -Ride.TRUCK
			var was := last + way * axle
			var now := ride._at + way * axle
			var part := -1.0
			if sound == "skateboard_land":
				peak[k] = maxf(peak[k], over[k])
				if high[k] > .002 and over[k] <= .002 and peak[k] > .02:
					part = (high[k] - .002) / (high[k] - over[k])
					peak[k] = 0.0
			elif ride._square_at(was) != ride._square_at(now) and ride._square_at(was) >= 0 and ride._square_at(now) >= 0:
				part = 1.0
				for i in 12:   # where in this step it was on the line
					part += (-1.0 if ride._square_at(was.lerp(now, part)) == ride._square_at(now) else 1.0) * pow(.5, i + 1)
			if part >= 0.0:
				moments.append((step - 1.0 + part) / hz)
		last = ride._at
		high = over
	await _tick(4)
	var late := []
	for one: Array in _begun_of(sound):
		var heard := _heard_at(one)
		var least := INF
		for moment: float in moments:
			if absf(heard - moment) < absf(least):
				least = heard - moment
		late.append(least)
	ride.step_off(false)
	return [late, moments.size()]


# The clicks of the joints and the knocks at a kerb are heard as the wheel is there, however few steps a second there are.
func _clicks() -> void:
	var z: float = land.zs[3]
	for hz: int in [60, 72, 90, 144]:
		Engine.physics_ticks_per_second = hz
		Engine.max_physics_steps_per_frame = 8
		var ways := [
				["the joints of the pavement", "skateboard_joint", _on_land(36, 12.2), _on_land(25, 12.2), 2.9, 8],
				["up a kerb", "skateboard_land", _on_land(30, z + 1.5), _on_land(30, z + 5.0), 3.4, 2],
				["down a kerb", "skateboard_land", _on_land(30, z - 5.0), _on_land(30, z - 1.5), 2.2, 2]]
		if hz in [60, 144]:   # an upright edge, with room before and behind it
			for high: float in [.05, .15, .20]:
				var x := 24.0 + high * 200.0
				_slab(x, high)
				var on := _on_land(x, 17.6) + Vector3(-1.4, high, 0)
				var under := _on_land(x + 2.0, 17.6)
				ways.append(["down a step of %.2f m" % high, "skateboard_land", on, under, 2.4 if high > .1 else 4.0, 2])
				if high < .2:
					ways.append(["up it", "skateboard_land", under, on, 2.0, 2])
		if hz == 72:   # a kerb crossed at a slant
			for turn: Array in [[35, 2.2], [45, 2.2], [45, 4.4], [55, 3.0]]:
				var aside := tan(deg_to_rad(turn[0])) * 3.5
				ways.append(["up a kerb at %d degrees" % turn[0], "skateboard_land", _on_land(30, z + 1.5), _on_land(30 + aside, z + 5.0), turn[1], 2])
				ways.append(["down a kerb at %d degrees" % turn[0], "skateboard_land", _on_land(30, z - 5.0), _on_land(30 + aside, z - 1.5), turn[1], 2])
		for ask: Array in ways:
			var found: Array = await _late(ask[1], ask[2], ask[3], ask[4])
			var ms: Array = found[0].map(func(s: float) -> int: return roundi(s * 1000.0))
			_check(found[1] >= ask[5] and ms.size() == found[1] and ms.all(func(m: int) -> bool: return absi(m) <= 16),
					"%d steps a second, %s: %d wheels, heard %s ms late" % [hz, ask[0], found[1], ms])
		get_tree().call_group("slabs", "free")
	Engine.physics_ticks_per_second = 72
	Engine.max_physics_steps_per_frame = 2


# ---------- the tail stop ----------

# The end of the deck that is behind, as points in the frame of the wheels' lower side.
func _tail_points() -> PackedVector3Array:
	var looks: MeshInstance3D = board.carried.looks
	var to: Transform3D = Transform3D(Basis.IDENTITY, -ride._foot()) * body.global_transform.affine_inverse() * looks.global_transform
	var found := PackedVector3Array()
	for i in looks.mesh.get_surface_count():
		for at: Vector3 in looks.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			at = to * at
			if -at.x * ride._fore > .37 and absf(at.z) < .03 and not found.has(at):
				found.append(at)
	return found


# How loud a sound is at your ears just now, in decibels: as its recording is on average, and as the game plays it.
func _at_ears(one: AudioStreamPlayer3D, within: float) -> float:
	if not is_instance_valid(one) or not one.playing:
		return -80.0
	if not _means.has(one.stream):
		var playback := one.stream.instantiate_playback()
		playback.start(0.0)
		var samples := playback.mix_audio(1.0, int(within * AudioServer.get_mix_rate()))
		var sum := 0.0
		for sample in samples:
			sum += sample.x * sample.x
		_means[one.stream] = 10.0 * log(sum / samples.size()) / log(10.0)
	return _means[one.stream] + minf(one.volume_db + linear_to_db(one.unit_size / one.global_position.distance_to(player.head.global_position)), one.max_db)

var _means := {}


# The tail scrapes over the wheels all the way, and neither of them comes or goes with a leap.
func _scrape_over_wheels() -> void:
	ride.speed = 4.2
	await _tick(20)
	var rolled := _at_ears(board._tar, 1.0)
	await _control(left, "primary", Vector2(0, -1))
	var least := INF
	var most := -INF
	var leap := 0.0
	var steps := 0
	var softer := 0.0
	var was := rolled
	for i in 400:
		await _tick()
		var wheels := _at_ears(board._tar, 1.0)
		if absf(wheels - was) < 40.0:
			leap = maxf(leap, absf(wheels - was) if ride.speed > .5 else 0.0)
		was = wheels
		if i == 8:
			softer = rolled - wheels
		if ride._raised == 1.0 and ride.speed > .4 and is_instance_valid(ride._scrape) and ride._scrape.get_playback_position() > .06:
			var over := _at_ears(ride._scrape, .5) - wheels
			least = minf(least, over)
			most = maxf(most, over)
			steps += 1
		if ride.speed < .01:
			break
	await _control(left, "primary", Vector2.ZERO)
	_check(steps > 60 and least > 1.5 and most < 6.5, "the tail scrapes %.1f to %.1f dB over the wheels all the way (%d steps)" % [least, most, steps])
	_check(softer > 3.5 and softer < 5.5 and leap < 1.5, "on two wheels they roll %.1f dB softer, and change by %.1f dB at most in a step" % [softer, leap])
	await _tick(30)
	ride.step_off(false)


# How high its lowest point is over the ground there.
func _tail_over(points: PackedVector3Array) -> float:
	var least := INF
	for q in points:
		var at := body.global_transform * (ride._foot() + q)
		least = minf(least, at.y - ride._floor(at, .3, false, ride._stone))
	return least


# How far each axle's wheels are over the ground: the front one, the back one.
func _wheels_over() -> Vector2:
	var over := Vector2.ZERO
	for wheel in body.get_node("Wheels").wheels:
		var hub: Vector3 = wheel.part.global_position
		var high: float = hub.y - wheel.radius - ride._floor(hub, .3, false, ride._stone)
		if (hub - ride._at).dot(ride._way()) > 0.0:
			over.x = high
		else:
			over.y = high
	return over


func _spin(front: bool) -> float:
	for wheel in body.get_node("Wheels").wheels:
		if ((wheel.part.global_position - ride._at).dot(ride._way()) > 0.0) == front:
			return absf(wheel.spin)
	return 0.0


# A street that goes up from the first point to the second.
func _hill() -> Array:
	var most := 0.0
	var found := []
	for along_x: bool in [true, false]:
		for line: float in (land.zs if along_x else land.xs):
			for i in range(-60, 60):
				var a := _on_land(i * 6.0, line + 1.6) if along_x else _on_land(line + 1.6, i * 6.0)
				var b := _on_land(i * 6.0 + 14.0, line + 1.6) if along_x else _on_land(line + 1.6, i * 6.0 + 14.0)
				var high := absf(a.y - b.y)
				var middle := _on_land((a.x + b.x) * .5, (a.z + b.z) * .5)
				if high > most and high < 1.4 and absf(middle.y - (a.y + b.y) * .5) < .04 and land.on_road(a.x, a.z) and land.on_road(b.x, b.z):
					most = high
					found = [a, b] if b.y > a.y else [b, a]
	return found


func _tail() -> void:
	# On the street, the brake held until it stands, and then let go.
	if not await _mount(_on_land(26, 17.6), -PI / 2):
		return
	await _scrape_over_wheels()
	if not await _mount(_on_land(26, 17.6), -PI / 2):
		return
	var points := _tail_points()
	ride._tell_how()
	ride.speed = 3.5
	await _tick(30)
	var label := ride._tip.global_position.y
	var tossed := 0.0
	var eye := player.head.global_position.y
	var spun := _spin(true)
	_begun.clear()
	Haptics.clear_recorded()
	meter_start()
	await _control(left, "primary", Vector2(0, -1))
	var down := 0
	var high := INF
	var moved := 0.0
	var flat := _tail_over(points)
	for i in 30:
		await _tick()
		var over := _tail_over(points)
		high = minf(high, over)
		moved = maxf(moved, absf(player.head.global_position.y - eye))
		tossed = maxf(tossed, absf(ride._tip.global_position.y - label))
		if not down and over < .002:
			down = Engine.get_physics_frames() - 1
	var knock: Array = _begun_of("skateboard_tail")
	var late: float = down / 72.0 - _heard_at(knock[0], .1) if knock else INF
	_check(flat > .06 and high > -.002 and high < .002, "a tail stop: the tail comes down from %.3f m until it is on the street (%.4f m)" % [flat, high])
	_check(knock.size() == 1 and absf(late) < .015, "and is there as its one knock is heard (%.3f s later)" % late)
	var over := _wheels_over()
	_check(over.x > .15 and absf(over.y) < .002, "its front wheels are %.2f m up, the back ones on the street (%.4f m)" % [over.x, over.y])
	_check(ride._tip.visible and tossed < .005, "the label before you does not hop with the deck (%.3f m)" % tossed)
	_check(_spin(true) > spun * .4 and _spin(true) < spun * .97 and absf(_spin(false) - ride.speed / ride._radius) < 6.0, "the front wheels spin out (%.0f of %.0f radians a second), the back ones roll with the ground (%.0f)" % [_spin(true), spun, _spin(false)])
	await _stopped()
	await _tick(20)
	_check(ride.speed < .01 and absf(_tail_over(points)) < .002 and _begun_of("skateboard_joint").is_empty(), "the brake still held as it stands, it stays on its tail")
	_begun.clear()
	await _control(left, "primary", Vector2.ZERO)
	var home := 0
	for i in 40:
		await _tick()
		moved = maxf(moved, absf(player.head.global_position.y - eye))
		if not home and _wheels_over().x < .004:
			home = Engine.get_physics_frames() - 1
	var over_eyes := meter_stop(EASY)
	knock = _begun_of("skateboard_land")
	late = home / 72.0 - _heard_at(knock[0]) if knock else INF
	_check(knock.size() == 1 and absf(late) < .015 and knock[0][3] < -6.0, "let go, its front wheels come down with one small knock of their own (%.3f s after it)" % late)
	_check(moved < .001 and over_eyes.is_empty() and _held(), "your eyes go neither up nor down by it (%.4f m) and your feet keep their place, %s %s" % [moved, _fine(), over_eyes])
	ride.step_off(false)
	# It stops by itself: the same, and it is flat again as it stands.
	var red: Vector3 = app.car.global_position
	_begun.clear()
	var tipped := 0.0
	if await _mount(_on_land(red.x + 9.0, red.z), PI / 2):
		ride.speed = 3.0
		for i in 400:
			await _tick()
			tipped = maxf(tipped, _wheels_over().x)
			if ride.speed < .01:
				break
		await _tick(30)
		_check(tipped > .15 and _wheels_over().x < .001 and _begun_of("skateboard_tail").size() == 1, "before the red car it does so by itself, and stands flat again (%.2f m up)" % tipped)
	ride.step_off(false)
	# On a hill, over a kerb, and with the other end of the board first.
	var hill := _hill()
	var z: float = land.zs[3]
	for ask: Array in [["up a hill", hill[0], hill[1], 3.5, 2.0], ["down a hill", hill[1], hill[0], 3.5, 2.0],
			["up a kerb", _on_land(30, z + 1.0), _on_land(30, z + 6.0), 2.4, 1.35], ["down a kerb", _on_land(30, z - 5.4), _on_land(30, z), 2.4, 1.2],
			["with its nose behind", _on_land(26, 17.6), _on_land(16, 17.6), 3.0, 2.0]]:
		var way: Vector3 = ask[2] - ask[1]
		if not await _mount(ask[1], atan2(-way.x, -way.z)):
			continue
		if ask[0] == "with its nose behind":
			player.head.rotation.y = PI
			await _tick(4)
		points = _tail_points()
		await _go_far(ask[4], 4.0, func(_i: int) -> void: ride.speed = ask[3])
		await _control(left, "primary", Vector2(0, -1))
		var least := INF
		var most := -INF
		var back := 0.0
		for i in 200:
			await _tick()
			# In the hop of its back wheels the tail goes along, and for .42 m the stone is between both.
			var past: float = ride._at.z - Ride.TRUCK - (z + land.KERB * (1.0 if ask[0] == "up a kerb" else -1.0))
			if i > 8 and not ("kerb" in ask[0] and past > (-.36 if ask[0] == "up a kerb" else -.01) and past < .42):
				var tail := _tail_over(points)
				least = minf(least, tail)
				most = maxf(most, tail)
				back = maxf(back, absf(_wheels_over().y))
			if ride.speed < .01:
				break
		await _control(left, "primary", Vector2.ZERO)
		var within := .015 if "kerb" in ask[0] else .012   # the kerbstone stands 6 mm over the pavement
		_check(least > -within and most < within and back < .012 and _held(), "%s: the tail follows the ground (%.3f to %.3f m over it), the back wheels too (%.3f), %s" % [ask[0], least, most, back, _fine()])
		ride.step_off(false)
	# Let go for a moment and pressed again: the tail turns on from where it is, and knocks as softly as it falls short.
	for wait: int in [2, 5, 8]:
		if not await _mount(_on_land(26, 17.6), -PI / 2):
			continue
		var line := PackedFloat32Array()
		for i in 60:
			ride.speed = 3.0
			(trackers[left] as XRControllerTracker).set_input("primary", Vector2(0, -1 if i < 20 or i >= 20 + wait else 0))
			if i == 20:
				_begun.clear()
			await _tick()
			line.append(ride._raised)
		var hangs := 0
		var jump := 0.0
		var least := 1.0
		var back := false   # up again after it has begun to go down
		for i in range(20, 59):
			var more := line[i + 1] - line[i]
			back = back or (more < -.001 and line[i] > least + .001)
			least = minf(least, line[i + 1])
			jump = maxf(jump, absf(more))
			hangs += int(line[i] < .98 and absf(more) < .001)
		var again: Array = _begun_of("skateboard_tail")
		_check(not back and least < 1.0 and hangs <= 1 and line[-1] == 1.0 and jump < .4 and again.size() == int(least < .9) and _begun_of("skateboard_land").is_empty(),
				"the brake let go for %d steps: the deck comes up to %.2f and goes down again without a stop (%d steps), %d knocks" % [wait, least, hangs, again.size()])
		_check(again.is_empty() or again[0][3] < linear_to_db(1.0 - least) - 2.9, "and no louder than it falls (%s dB)" % [again.map(func(one: Array) -> float: return snappedf(one[3], .1))])
		await _control(left, "primary", Vector2.ZERO)
	# A thumb that trembles where the brake begins, and in the middle of it.
	for ask: Array in [[-.30, .015, 6], [-.30, .015, 3], [-.24, .015, 6], [-.5, .1, 6]]:
		if not await _mount(_on_land(26, 17.6), -PI / 2):
			continue
		_begun.clear()
		var up := 0
		for i in 144:
			ride.speed = 2.0
			(trackers[left] as XRControllerTracker).set_input("primary", Vector2(0, ask[0] + ask[1] * (1 if (i / int(ask[2])) % 2 else -1)))
			await _tick()
			up += int(i > 24 and ride._raised < 1.0 and ride._raised > 0.0)
		_check(_begun_of("skateboard_tail").size() == int(ask[0] < -.29) and up == 0 and _begun_of("skateboard_land").is_empty(), "the stick trembles about %.2f: %d knocks in two seconds, and the deck lies still" % [ask[0], _begun_of("skateboard_tail").size()])
		await _control(left, "primary", Vector2.ZERO)
	# Off it as it stands on its tail.
	if await _mount(_on_land(26, 17.6), -PI / 2):
		ride.speed = 2.0
		await _control(left, "primary", Vector2(0, -1))
		await _stopped()
		await _tick(20)
		_begun.clear()
		ride.step_off(false)
		var leap := 0.0
		for i in 72:
			await _tick()
			leap = maxf(leap, body.linear_velocity.y)
		var lies := rad_to_deg(body.global_basis.y.angle_to(Vector3.UP))
		_check(lies < 1.0 and leap < .3 and _begun_of("skateboard_land").size() == 1, "you step off as it stands on its tail: its front falls down and knocks once (%.1f degrees, %d)" % [lies, _begun_of("skateboard_land").size()])
		await _control(left, "primary", Vector2.ZERO)


# ---------- put down, or dropped ----------

func _put_down() -> void:
	var at := _on_land(26, 17.6)
	# Dropped from low, on the street and on the lawn.
	var loud := []
	for high: float in [.003, .02, .08, .30]:
		await _drop(at, high)
		var found := _begun_of("skateboard_land")
		if high < .01:
			_check(_begun.is_empty(), "set down from %.0f mm it makes no sound" % (high * 1000.0))
			continue
		_check(found.size() == 1 and _begun_of("knock").is_empty(), "dropped from %.0f cm its wheels land once (%d)" % [high * 100.0, found.size()])
		loud.append(found[0][3] if found else INF)
	_check(loud[0] < loud[1] - 2.0 and loud[1] < loud[2] - 2.0, "the higher, the louder (%s dB)" % [loud.map(func(db: float) -> float: return snappedf(db, .1))])
	await _drop(_on_land(6.6, 9.4), .08)
	_check(_begun_of("skateboard_land").is_empty() and _begun_of("land_soft").size() == 1, "on the lawn it is one soft thud")
	# In a hand, down onto the street and held there, gently and not.
	for fast: float in [.12, .7]:
		await _stand(at, -PI / 2)
		ride.step_off(false)
		player.spawn(at + Vector3(0, 0, .55), 0)
		await _tick(20)
		right.global_position = body.global_position + Vector3.UP * .03
		await _tick(4)
		await _control(right, "grip", 1.0)
		await _tick(10)
		var from := right.global_position
		for i in 40:
			right.global_position.y = from.y + .25 * smoothstep(0.0, 1.0, (i + 1) / 40.0)
			await _tick()
		await _tick(20)
		var held: bool = board.carried.holder == right
		var level := body.global_basis.y.y
		_begun.clear()
		for i in 200:
			if right.global_position.y <= from.y - .01:
				break
			right.global_position.y -= fast / 72.0
			await _tick()
		await _tick(30)
		var found := _begun_of("skateboard_land").size()
		_check(held and level > .9 and found == int(fast > .3), "a hand puts it down at %.2f m/s: %s (%d)" % [fast, "heard once" if fast > .3 else "silent", found])
		await _control(right, "grip", 0.0)
		await _tick(40)
		_check(_begun_of("skateboard_land").size() <= int(fast > .3), "and letting go of it there is no landing")
	# In a hand, against the flank of the red car and down along it: nothing carries it there. Nor just over the street.
	var car: Node3D = app.car
	var side := car.global_basis.x.normalized() * signf((at - car.global_position).dot(car.global_basis.x))
	for off: float in [1.0, .8, 0.0]:
		var beside: Vector3 = car.global_position + side * 1.9
		await _stand(_on_land(beside.x, beside.z), -PI / 2)
		ride.step_off(false)
		player.spawn(_on_land(beside.x, beside.z) + Vector3(0, 0, .55), 0)
		await _tick(24)
		right.global_position = body.global_position + Vector3.UP * .03
		await _tick(4)
		await _control(right, "grip", 1.0)
		await _tick(12)
		var low := right.global_position.y
		for i in 40:
			right.global_position.y = low + (.7 if off else .25) * smoothstep(0.0, 1.0, (i + 1) / 40.0)
			await _tick()
		await _tick(20)
		if off:
			var to := car.global_position + side * off
			for i in 36:
				right.global_position.x = lerpf(right.global_position.x, to.x, .1)
				right.global_position.z = lerpf(right.global_position.z, to.z, .1)
				await _tick()
		var held: bool = board.carried.holder == right
		var touches := not body.get_colliding_bodies().is_empty()
		var gap := body.global_position.y - _on_land(body.global_position.x, body.global_position.z).y
		_begun.clear()
		if off:
			for i in 18:
				right.global_position.y -= .8 / 72.0
				await _tick()
		else:   # and stops 4 cm over it
			while right.global_position.y > low + .0401:
				right.global_position.y = maxf(right.global_position.y - .8 / 72.0, low + .04)
				await _tick()
		await _tick(24)
		_check(held and touches == (off > 0.0) and _begun_of("skateboard_land").is_empty(), "held %s and moved down it does not land (%.2f m up, %d)" % ["against the red car's side" if off else "over the street", gap, _begun_of("skateboard_land").size()])
		await _control(right, "grip", 0.0)
		await _tick(40)
	# Getting off a board that rolls is none, nor is what it rolls over then.
	if await _mount(at, -PI / 2):
		ride.speed = 2.0
		await _tick(40)
		_begun.clear()
		ride.step_off()
		await _tick(72)
		_check(_begun_of("skateboard_land").is_empty(), "nor is getting off it as it rolls")


# Let go in the air, level, over that spot. What is heard then is in _begun.
func _drop(at: Vector3, high: float) -> void:
	ride.step_off(false)
	player.spawn(at + Vector3(1.2, 0, 0), 0)
	_lay(at + Vector3.UP * .5, -PI / 2)
	body.freeze = true   # so the physics forgets what it lay on
	await _tick(4)
	_lay(at + Vector3.UP * high, -PI / 2)
	body.linear_velocity.y = -.04
	_begun.clear()
	await _tick(60)


# Kept apart: a shut front door from inside.
func _doors() -> void:
	for h: Node in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Door and h.entrance:
			h.set_angle(0.0)
	await _frames(30)
	await _meets("the shut front door", Vector3(5.04, 0, 1.6), Vector3(5.04, 0, 6.0), false)


# ---------- what stops it ----------

# Rides at it from `from` at 3 m/s and must stand before it. An edge is measured on the ground, all else with the deck.
func _meets(what: String, from: Vector3, to: Vector3, edge: bool, speed := 3.0) -> void:
	await _along(from, to, speed)
	await _stopped()
	var limits := EASY.duplicate()
	limits.erase("hands")   # beside a wall a seen hand stays at it
	var over := meter_stop(limits)
	var free := _free_ahead(edge)
	var knocks := Haptics.recorded.filter(func(p: Dictionary) -> bool: return p.frequency == 142.0)
	_check(ride.riding and ride.speed < .02 and free > .005 and free < .25 and over.is_empty() and _held(),
			"%s stops it at %.1f m/s: the nose stands %.2f m before it, braked with %.2f m/s2, %s %s" % [what, speed, free, _worst.brake, _fine(), over])
	_check(knocks.size() == 2, "one knock, in both hands (%d)" % (knocks.size() / 2))
	# Pushing on does nothing, and you can turn back.
	var stood := _deck()
	ride.stroke()
	await _tick(60)
	_check(_deck().distance_to(stood) < .06 and _free_ahead(edge) > .0, "another push does not take it further (%.3f m)" % _deck().distance_to(stood))
	ride.step_off(false)


# From the nose to what is ahead of it.
func _free_ahead(edge: bool) -> float:
	var space := player.get_world_3d().direct_space_state
	var deck := _deck()
	if edge:
		for i in 60:
			var at := deck + ride._way() * i * .02
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * .5, at + Vector3.DOWN * 2.0, Ride.GROUND))
			if hit.is_empty() or absf(hit.position.y - deck.y) > .05:
				return i * .02 - .4
		return 1.0
	var least := 1.0
	for piece: Array in [[Vector3(.8, .3, .2), deck + Vector3.UP * .35], [Vector3(.24, .9, .24), player.body.global_position + Vector3.UP * 1.0]]:
		var box := PhysicsShapeQueryParameters3D.new()
		box.shape = BoxShape3D.new()
		box.shape.size = piece[0]
		box.transform = Transform3D(ride._box_at(deck, ride._way()).basis, piece[1])
		box.motion = ride._way()
		box.collision_mask = Ride.SOLID
		least = minf(least, space.cast_motion(box)[0])
	return least


func _find_in(room: String, prop: String) -> AABB:
	var part: Node3D = app.house.get_node(room).find_child(prop, true, false)
	var box := AABB()
	for m: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false) + ([part] if part is MeshInstance3D else []):
		var b := m.global_transform * m.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	return box


func _stops() -> void:
	app.doorways.set_all(true, true)
	await _frames(60)
	_open_entrances()
	await _meets("the foot of the stairs", Vector3(5.6, 0, 6.5), Vector3(5.95, 0, 3.9), true, 2.0)
	for speed: float in [1.0, 3.0]:
		await _meets("the top of the stairs", Vector3(5.9, 2.74, -1.4), Vector3(5.9, 2.74, 3.0), true, speed)
	var couch := _find_in("tv-room", "couch").get_center()
	var tv := _find_in("tv-room", "tv").get_center()
	var middle := (couch + tv) * .5
	await _meets("the sofa", Vector3(middle.x, 0, middle.z), Vector3(couch.x, 0, couch.z), false, 1.5)
	await _meets("the television", Vector3(middle.x, 0, middle.z), Vector3(tv.x, 0, tv.z), false, 1.5)
	await _meets("the edge of the porch", Vector3(5.6, 0, 5.95), Vector3(5.6, 0, 9.0), true, 1.0)
	for speed: float in [3.0, 4.5]:
		var red: Vector3 = app.car.global_position
		await _meets("the red car", _on_land(red.x + 12.0, red.z), red, false, speed)


# ---------- off ----------

# After it: you stand on the ground, nobody rides, and the board does what it should.
func _off_by(what: String, rolls: bool, speed: float) -> void:
	await _tick(4)
	var at := body.global_position
	var riding := ride.riding
	await _tick(20)
	var went := Vector2(body.global_position.x - at.x, body.global_position.z - at.z).length() / (20.0 / 72.0)
	await _tick(100)
	var feet := player.body.global_position
	var ground := player._floor_under(feet)
	_check(not riding and not ride.riding and absf(feet.y - ground) < .02 and player.body.velocity.length() < .1 and not app.get_meta("town_driving", false),
			"%s: you are off, on your feet (%.3f m over the ground)" % [what, feet.y - ground])
	_check(absf(player.global_basis.y.angle_to(Vector3.UP)) < .001 and player.climber.is_active == false, "and upright")
	if rolls:
		_check(went > speed * .55 and went < speed * 1.05, "the board rolls on by itself (%.2f m/s of %.1f)" % [went, speed])


func _ways_off() -> void:
	var from := _on_land(26, 17.6)
	# A real step aside.
	if await _mount(from, -PI / 2):
		ride.speed = 2.0
		await _tick(20)
		for i in 24:
			player.head.position.x = .5 * (i + 1) / 24.0
			await _tick()
		await _off_by("a real step aside at 2 m/s", true, 2.0)
	# The stick to one side, standing. A stick still held from steering does nothing.
	if await _mount(from, -PI / 2):
		ride.speed = .5
		await _control(left, "primary", Vector2(1, 0))
		await _tick(300)
		_check(ride.riding and ride.speed < .1, "a stick still held over as it comes to rest takes you nowhere")
		await _control(left, "primary", Vector2.ZERO)
		await _tick(5)
		await _control(left, "primary", Vector2(1, 0))
		_check(not ride.riding, "pushed over anew, it does")
		await _tick(20)
		await _control(left, "primary", Vector2.ZERO)
		await _off_by("the stick aside, standing", false, 0.0)
	# Put somewhere else.
	if await _mount(from, -PI / 2):
		ride.speed = 2.0
		await _tick(20)
		player.spawn(_on_land(40, 17.6), 0)
		var there := player.body.global_position
		await _off_by("put somewhere else at 2 m/s", true, 2.0)
		_check(player.body.global_position.distance_to(there) < .02, "and you stay there")
	# A rung in a hand.
	if await _mount(from, -PI / 2):
		ride.speed = 2.0
		await _tick(10)
		var rung := MeshInstance3D.new()
		rung.mesh = BoxMesh.new()
		rung.mesh.size = Vector3(.4, .04, .04)
		add_child(rung)
		ClimbMovement.add_rung(rung)
		await _tick()
		rung.global_position = right.global_position + ride._way() * .35 + Vector3.UP * .5
		right.global_position = rung.global_position - ride._way() * .06
		await _control(right, "grip", 1.0)
		await _tick(3)
		_check(app.grabber.held(right) != null and not ride.riding, "a rung in the hand ends the ride")
		await _tick(30)
		await _control(right, "grip", 0.0)
		await _off_by("let go of the rung", false, 0.0)
		# The same just after a step off, while you still run.
		if await _mount(from, -PI / 2):
			ride.speed = 3.0
			await _tick(10)
			_look(0.0, 0.0, Vector3(.5, 0, 0))
			await _tick(3)
			var ran := ride._run.length()
			rung.global_position = right.global_position + ride._way() * .1
			await _control(right, "grip", 1.0)
			await _tick(72)
			var hung: bool = app.grabber.held(right) != null
			await _control(right, "grip", 0.0)
			await _tick(4)
			var aside := Vector2(player.body.velocity.x, player.body.velocity.z).length()
			_check(ran > 2.0 and hung and aside < .1 and not ride.is_active, "stepped off at %.1f m/s, a second on a rung, let go: you do not run on (%.2f m/s)" % [ran, aside])
		rung.free()
	# The board in a hand.
	if await _mount(from, -PI / 2):
		ride.speed = 1.0
		await _tick(10)
		right.global_position = body.global_transform * (board.carried.box.get_center() + Vector3(.2, .05, 0))
		await _control(right, "grip", 1.0)
		for i in 10:
			right.global_position = right.global_position.lerp(body.global_transform * (board.carried.box.get_center() + Vector3(.2, .03, 0)), .5) if ride.riding else right.global_position
			await _tick()
		_check(board.carried.holder == right and not ride.riding, "the board taken in the hand ends the ride")
		right.position = Vector3(.25, 1.0, -.3)
		await _off_by("the board in the hand", false, 0.0)
		_check(board.carried.holder == right and body.global_position.distance_to(right.global_position) < .6, "and it is in the hand")
		await _control(right, "grip", 0.0)
	# No ground.
	if await _mount(from, -PI / 2):
		ride.speed = 2.0
		await _tick(10)
		player.global_position.y += 2.0
		ride._height += 2.0
		ride._eased.fill(ride._at.y + 2.0)
		await _tick(2)
		_check(not ride.riding, "no ground under it: the ride ends")
		await _off_by("fallen", false, 0.0)
	# The menu.
	if await _mount(from, -PI / 2):
		ride.speed = 3.0
		await _tick(10)
		meter_start()
		player.pointer.enabled = true
		var steps := 0
		while ride.riding and steps < 300:
			await _tick()
			steps += 1
		var over := meter_stop(EASY)
		player.pointer.enabled = false
		_check(steps > 72 and steps < 240 and over.is_empty() and _worst.brake < 2.4, "the menu opens: it brakes first (%.1f s, %.2f m/s2) %s" % [steps / 72.0, _worst.brake, over])
		await _off_by("the menu", false, 0.0)
	# Tidied away.
	if await _mount(from, -PI / 2):
		ride.speed = 2.0
		await _tick(10)
		board.carried.tidy()
		board.tidy()
		await _off_by("the board tidied away", false, 0.0)
		_check(body.global_position.distance_to(from) > 5.0 and body.linear_velocity.length() < .05, "and it lies in its room")
	# Getting into a car from the board, the red one and the pink one, and out again.
	var driver: Node = app.get_meta("town_driver")
	for car: Node3D in [app.car, driver._pink]:
		var door: Vector3 = car.global_transform * (Vector3(-1.6, 0, 0) if car == app.car else car.DOOR + Vector3(-.5, 0, 0))
		if await _mount(_on_land(door.x, door.z), PI):
			driver.request(&"door")
			await _tick(72)
			_check(not ride.riding and Player.carrier == car and app.get_meta("town_driving", false), "%s takes you off the board and keeps its word" % car.name)
			driver.request(&"door")
			await _tick(144)
			_check(not ride.riding and Player.carrier == null and not app.get_meta("town_driving", false), "and out of it nobody drives")
	# X as you roll by: you sit in the car, and the board rolls on alone. In there no board takes you on.
	var pink: Node3D = driver._pink
	var parked := Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(26, 0, 17.76))
	pink._feel(26, 17.76, parked.basis, pink._heights)
	pink.go(pink._ride(parked))
	pink._show(0)
	for car: Node3D in [app.car, pink]:
		var ahead: Vector3 = -car.global_basis.z
		var door: Vector3 = car.global_transform * (Vector3(-1.6, 0, 0) if car == app.car else car.DOOR + Vector3(-.7, 0, 0))
		var start := door - ahead * 1.6
		if await _mount(_on_land(start.x, start.z), car.global_rotation.y):
			ride.speed = 2.0
			while ride.riding and (_deck() - door).dot(ahead) < -.4:
				await _tick()
			var rolls := ride.speed
			await _control(left, "ax_button", true)
			await _control(left, "ax_button", false)
			var rolled_from := _deck()
			for i in 72:
				if not ride.riding and Player.carrier == car:
					break
				rolled_from = _deck()
				await _tick()
			var leaves := Vector2(body.linear_velocity.x, body.linear_velocity.z).length()
			await _tick(36)
			_check(rolls > 1.5 and not ride.riding and Player.carrier == car and leaves > .8 and (_deck() - rolled_from).dot(ahead) > .3 and body.global_basis.y.y > .99,
					"X at %.1f m/s beside %s: you sit in it, and the board rolls on at %.1f m/s, %.2f m in half a second" % [rolls, car.name, leaves, (_deck() - rolled_from).dot(ahead)])
			await _tick(144)
			ride.step_on()
			await _tick(20)
			_check(not ride._may() and not ride.riding and Player.carrier == car, "and none takes you on in there")
			driver.request(&"door")
			await _tick(144)
	pink.go_home()
	ride.step_off(false)


# ---------- things in the hand ----------

func _things() -> void:
	if not await _mount(_on_land(26, 17.6), -PI / 2):
		return
	var can := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(.06, .12, .06)
	can.add_child(shape)
	add_child(can)
	var thing := Carried.new()
	thing.box = AABB(Vector3(-.03, -.06, -.03), Vector3(.06, .12, .06))
	can.add_child(thing)
	can.global_transform = left.global_transform
	await _tick(3)
	await _control(left, "grip", 1.0)
	await _tick(10)
	ride.speed = 3.0
	await _tick(30)
	var place := left.global_transform.affine_inverse() * can.global_position
	var off := 0.0
	for i in 72:
		ride.speed = 3.0
		await _tick()
		off = maxf(off, (left.global_transform.affine_inverse() * can.global_position).distance_to(place))
	_check(thing.holder == left and off < .005, "a can in the hand comes along at 3 m/s, %.4f m off" % off)
	await _control(left, "grip", 0.0)
	await _control(left, "grip", 1.0)   # it rested in the hand: the click that frees it
	for i in 60:
		if thing.holder == null:
			break
		if i == 20:
			await _control(left, "grip", 0.0)
		await _tick()
	await _tick(4)
	var slip := can.linear_velocity - ride._way() * 3.0
	_check(thing.holder == null and Vector2(slip.x, slip.z).length() < .4, "let go at 3 m/s it has the board's speed (%.2f m/s off)" % Vector2(slip.x, slip.z).length())
	await _control(left, "grip", 0.0)
	# On a ladder a second later: nothing of that is left.
	ride.step_off()
	left.position = Vector3(-.25, 1.0, -.1)
	await _tick(72)
	var rung := MeshInstance3D.new()
	rung.mesh = BoxMesh.new()
	rung.mesh.size = Vector3(.4, .04, .04)
	add_child(rung)
	ClimbMovement.add_rung(rung)
	rung.global_position = right.global_position
	can.linear_velocity = Vector3.ZERO
	can.global_transform = left.global_transform
	thing.knock_free()
	await _control(right, "grip", 1.0)
	await _control(left, "grip", 1.0)
	await _tick(20)
	var held := thing.holder == left and app.grabber.held(right) != null
	for i in 20:
		right.position.y -= .01
		await _tick()
	await _control(left, "grip", 0.0)
	if thing.holder:
		await _control(left, "grip", 1.0)
		await _control(left, "grip", 0.0)
	await _tick(4)
	_check(held and thing.holder == null and Vector2(can.linear_velocity.x, can.linear_velocity.z).length() < .1, "let go on a ladder a second after the ride it just falls (%.2f m/s aside)" % Vector2(can.linear_velocity.x, can.linear_velocity.z).length())
	await _control(right, "grip", 0.0)
	rung.free()
	can.free()
	await _tick(30)


# ---------- gentle ----------

func _gentle() -> void:
	app.settings.gentle = true
	if await _mount(_on_land(26, 17.6), -PI / 2):
		meter_start()
		await _go_far(30.0, 25.0, func(i: int) -> void:
			if i % 90 == 10:
				ride.stroke())
		var top := ride.speed
		await _control(left, "primary", Vector2(1, 0))
		await _tick(50)
		await _control(left, "primary", Vector2(-1, 0))
		await _tick(50)
		await _control(left, "primary", Vector2(0, -1))
		await _stopped()
		await _control(left, "primary", Vector2.ZERO)
		var over := meter_stop(CALM)
		_check(top > 2.0 and top <= Ride.TOP_GENTLE + .001 and over.is_empty() and _held(), "gentle: %.2f m/s, %.2f m/s2 to the side, %.2f to go, %.2f to brake, %s %s" % [top, _worst.side, _worst.gas, _worst.brake, _fine(), over])
	ride.step_off(false)
	app.settings.gentle = false


# ---------- a headset on a PC ----------

# Two and more steps to a picture.
func _steps() -> void:
	var z: float = land.zs[3]
	for hz: int in [144, 180]:
		Engine.physics_ticks_per_second = hz
		Engine.max_physics_steps_per_frame = 8
		var went: float = await _along(_on_land(30, z - 2.0), _on_land(30, z + 5.4), 3.0)
		var over := meter_stop(EASY)
		_check(went > 7.3 and _worst.up < 3.0 and _held(), "%d steps a second: up a kerb with %.2f m/s2, %s %s" % [hz, _worst.up, _fine(), over])
		if await _mount(_on_land(26, 17.6), -PI / 2):
			await _control(right, "grip", 1.0)
			await _tick(80)
			await _swing_arms([right], .3, 1)
			await _tick(hz / 5)
			_check(absf(ride.speed - Ride.STROKE) < .1, "one push: %.2f m/s" % ride.speed)
			await _control(right, "grip", 0.0)
			ride.speed = 3.0
			player.head.position.x = .2
			var yaw := ride.heading
			await _tick(hz)
			var turned := rad_to_deg(angle_difference(ride.heading, yaw))
			_check(turned > 30.0 and turned < rad_to_deg(Ride.TURN) and _held(), "a second of leaning: %.1f degrees, %s" % [turned, _fine()])
		ride.step_off(false)
	Engine.physics_ticks_per_second = 72
	Engine.max_physics_steps_per_frame = 2


# ---------- the wheels and the ground that you see ----------

var _seen := []             # the meshes near _seen_at: [mesh, its box in the world]
var _seen_at := Vector3.INF
var _shapes := {}           # mesh -> its triangles
var _worst_gap := 0.0       # the furthest any wheel was off since this was cleared,
var _worst_at := ""         # and where that was, and over what


# How high the ground is drawn under a point: the highest triangle from 6 cm over it to 12 cm under it. NAN: none.
func _drawn(at: Vector3) -> float:
	if at.distance_to(_seen_at) > 4.0:
		_seen_at = at
		_seen.clear()
		for mesh: MeshInstance3D in app.find_children("*", "MeshInstance3D", true, false):
			if not mesh.mesh is ArrayMesh or not mesh.is_visible_in_tree() or body.is_ancestor_of(mesh) or player.is_ancestor_of(mesh) \
					or board.carried.looks.is_ancestor_of(mesh) or mesh == board.carried.looks or mesh.get_parent() == app.house.wheel_marks \
					or mesh in (board.get("_tufts") if board.get("_tufts") else []):   # the blades round its wheels are no ground
				continue
			var box: AABB = mesh.global_transform * mesh.get_aabb()
			if box.grow(6.0).has_point(at):
				_seen.append([mesh, box.grow(.13)])
	var high := NAN
	for one: Array in _seen:
		if not one[1].has_point(at):
			continue
		var mesh: MeshInstance3D = one[0]
		if not _shapes.has(mesh.mesh):
			_shapes[mesh.mesh] = mesh.mesh.generate_triangle_mesh()
		if _shapes[mesh.mesh] == null:
			continue
		var into := mesh.global_transform.affine_inverse()
		var met: Dictionary = _shapes[mesh.mesh].intersect_segment(into * (at + Vector3.UP * .06), into * (at + Vector3.DOWN * .12))
		if met:
			var y: float = (mesh.global_transform * (met.position as Vector3)).y
			if is_nan(high) or y > high:
				high = y
	return high


# The lowest point of a wheel.
func _low_of(wheel) -> Vector3:
	var axle: Vector3 = (body.global_basis * body.get_node("Wheels").level.basis * wheel.axle).normalized()
	return wheel.part.global_position + (Vector3.DOWN - axle * Vector3.DOWN.dot(axle)).normalized() * wheel.radius


# How far the lowest point of each wheel you see is over the ground you see, in millimetres: the least and the most of the four.
func _gaps() -> Vector2:
	var found := Vector2(INF, -INF)
	for wheel in body.get_node("Wheels").wheels:
		var low := _low_of(wheel)
		var gap := (low.y - _drawn(low)) * 1000.0
		found = Vector2(minf(found.x, gap), maxf(found.y, gap))
		if absf(gap) > absf(_worst_gap) or _worst_at.is_empty():
			var on := _under_wheel(low)
			_worst_gap = gap

			_worst_at = "%.1f at %s, %s" % [gap, low.snappedf(.001), "%s %s %.4f" % [on.collider.name, (on.collider as Node).get_meta("prop", ""), on.position.y] if on else "nothing"]
	return found


func _wider(a: Vector2, b: Vector2) -> Vector2:
	return Vector2(minf(a.x, b.x), maxf(a.y, b.y))


func _touch(gap: Vector2, within := 1.0) -> bool:   # of all four wheels, to a millimetre
	return gap.x > -within and gap.y < within


# The loops of its wheels that sound just now.
func _loops() -> Array:
	return [board._rumble, board._tar, board._planks, board._pile].filter(func(one: AudioStreamPlayer3D) -> bool: return one.playing)


# Alone and with you on it, standing and rolling: every wheel is on the ground that is drawn, not in it and not over it. And on
# a shop's wooden floor it sounds of planks, on the carpet of the hallway and on rugs it is dull, and on concrete neither.
func _contact() -> void:
	app.doorways.set_all(true, true)
	_open_entrances()
	await _frames(60)
	var hill := _hill()
	var up: Vector3 = hill[1] - hill[0]
	var slope := atan2(-up.x, -up.z)
	var z: float = land.zs[3]
	var x: float = land.xs[4]
	var home: Vector3 = board.carried._home.origin
	var places := [["the street", _on_land(26, 17.6), -PI / 2], ["the pavement", _on_land(30, z - 4.75), -PI / 2], ["a crossing", _on_land(x + 1.6, z + 1.4), .4],
			["the round of a corner", _on_land(x - 4.6, z - 4.6), .8], ["up a hill", hill[0], slope], ["down a hill", hill[1], slope + PI],
			["across a hill", (hill[0] + hill[1]) * .5, slope + PI / 2], ["aslant on a hill", (hill[0] + hill[1]) * .5, slope + .7],
			["our own drive", Vector3(15.3, -.2, 9.6), 0.0], ["the front walk", Vector3(5.7, -.34, 9.5), PI],
			["the garage floor", Vector3(14.6, 0, 2.2), 0.0], ["the hallway's floor", Vector3(9.98, 0, -2.4), 0.0],
			["the music shop's floor", Vector3(15.57, -.34, 79.5), 0.0]]
	for rug: Array in [["tv-room", "rug"], ["dining-room", "rug"], ["front-hall", "hall runner"]]:
		var box := _find_in(rug[0], rug[1])
		places.append(["the %s of the %s" % [rug[1], rug[0]], Vector3(box.get_center().x, 0, box.get_center().z), 0.0 if box.size.z > box.size.x else -PI / 2])
	for place: Array in places:
		var on_rug: bool = "rug" in place[0] or "runner" in place[0]
		var fast := .8 if on_rug or "floor" in place[0] else 2.5
		var within := 1.5 if on_rug else 1.0   # its pile is drawn 2 mm high and low
		_worst_at = ""
		# Alone.
		ride.step_off(false)
		player.spawn(place[1] + _way(place[2]).cross(Vector3.UP) * 1.2, place[2])
		await _tick(4)
		_lay(place[1] + Vector3.UP * .03, place[2])
		await _tick(90)
		var stands := _gaps()
		var tipped := rad_to_deg(body.global_basis.y.angle_to(Vector3.UP))
		board.carried.hit.emit(null, body.global_position, 1.0)
		await _tick()
		body.sleeping = false
		body.linear_velocity = body.global_basis.x * fast
		await _tick(3)
		var rolls := Vector2(INF, -INF)
		for i in 24:
			await _tick()
			await get_tree().process_frame   # as it is drawn
			rolls = _wider(rolls, _gaps())
		var sounds: Array = [board._pile if on_rug or place[0] == "the hallway's floor" else board._planks if "shop" in place[0] else board._tar if place[0] == "the street" else board._rumble]
		var indoors: bool = on_rug or "floor" in place[0]
		if indoors or place[0] == "the street":
			_check(_loops() == sounds, "%s, alone: it is heard rolling on that" % place[0])
		_check(_touch(stands, within) and _touch(rolls, within), "%s, alone: its wheels are %.1f to %.1f mm over what you see, rolling %.1f to %.1f (%.1f degrees). The most: %s" % [place[0], stands.x, stands.y, rolls.x, rolls.y, tipped, _worst_at])
		if "dining" in place[0]:   # you do not fit under the table
			continue
		# With you.
		if not await _mount(place[1], place[2]):
			continue
		await _tick(10)
		_worst_at = ""
		stands = _gaps()
		rolls = Vector2(INF, -INF)
		for i in 30:
			ride.speed = fast
			await _tick()
			await get_tree().process_frame
			rolls = _wider(rolls, _gaps())
		if indoors or place[0] == "the street":
			_check(_loops() == sounds, "%s, ridden: and so with you" % place[0])
		_check(_touch(stands, within) and _touch(rolls, within) and _held(), "%s, ridden: %.1f to %.1f mm, rolling %.1f to %.1f, %s. The most: %s" % [place[0], stands.x, stands.y, rolls.x, rolls.y, _fine(), _worst_at])
		if place[0] in ["the street", "the pavement", "up a hill", "down a hill"]:
			var points := _tail_points()
			await _control(left, "primary", Vector2(0, -1))
			await _tick(14)
			var least := INF
			for q in points:
				var at := body.global_transform * (ride._foot() + q)
				least = minf(least, (at.y - _drawn(at)) * 1000.0)
			var down: bool = ride._raised == 1.0
			await _control(left, "primary", Vector2.ZERO)
			_check(down and absf(least) < 2.0, "%s: in a tail stop the tail is on what you see too (%.1f mm)" % [place[0], least])
		ride.step_off(false)
	# Over a lid in the street, alone: it goes on, and does not leap.
	var lid: Vector2 = app.get_node("Roads").manholes[0]
	player.spawn(_on_land(lid.x + 1.5, lid.y + 1.5), 0)
	await _tick(4)
	_lay(_on_land(lid.x - 1.2, lid.y) + Vector3.UP * .03, -PI / 2)
	await _tick(60)
	board.carried.hit.emit(null, body.global_position, 1.0)
	await _tick()
	body.sleeping = false
	body.linear_velocity = body.global_basis.x * 2.5
	var leaps := 0.0
	var from := _deck()
	for i in 72:
		await _tick()
		leaps = maxf(leaps, rad_to_deg(body.global_basis.y.angle_to(Vector3.UP)))
	_check(leaps < 3.0 and _deck().distance_to(from) > 1.8, "over a lid in the street, alone: it rolls %.1f m in a second and tips %.1f degrees" % [_deck().distance_to(from), leaps])


# ---------- grass ----------

func _under_wheel(at: Vector3) -> Dictionary:
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * .4, at + Vector3.DOWN * .4, Layers.WORLD | Layers.STEPS | 1 << 24, [body.get_rid(), player.body.get_rid()]))


# A place on a pavement from which it is lawn and nothing else for four metres to the north: [the place, where the lawn begins].
func _by_lawn() -> Array:
	for k in land.zs.size():
		var z: float = land.zs[k] - 4.75
		for x in range(-60, 120, 3):
			var at := _on_land(x, z)
			var firm := true
			var edge := 0.0
			for i in 60:
				var p := _on_land(x, z - i * .1)
				var lawn := _in_the_lawn(p)
				if lawn and edge == 0.0:
					edge = z - i * .1
				if (edge != 0.0 and not lawn) or not ride._fits(p, Vector3.FORWARD):
					firm = false
					break
			if firm and edge != 0.0 and edge < z - .3 and edge > z - 2.0:
				return [at, edge]
	return []


func _in_the_lawn(at: Vector3) -> bool:
	return _under_wheel(at).get("rid", RID()) == land.solid[0] and not land.on_road(at.x, at.z) and _green(at)


# What is drawn there is a lawn: no path, no bed, no worn earth.
func _green(at: Vector3) -> bool:
	return absf(_drawn_near(at) - at.y) < .0065


func _drawn_near(at: Vector3) -> float:
	if at.distance_to(_seen_at) > 3.0:
		player.spawn(at + Vector3(2.0, 0, 0), 0)
	return _drawn(at)


# Alone in it.
func _send(at: Vector3, yaw: float, fast: float) -> Dictionary:
	ride.step_off(false)
	player.spawn(at + _way(yaw).cross(Vector3.UP) * 1.6, yaw)
	_lay(at + Vector3.UP * .01, yaw)
	await _tick(40)
	board.carried.hit.emit(null, body.global_position, 1.0)
	await _tick()
	_begun.clear()
	_swishes.clear()
	body.sleeping = false
	body.linear_velocity = body.global_basis.x * fast
	var from := _deck()
	var out := {"steps": 0, "tips": 0.0, "nose": 0.0, "turns": 0.0, "loud": 0.0, "quiet": 0.0}
	for i in 5 * 72:
		await _tick()
		var pitch := rad_to_deg(asin(clampf(body.global_basis.x.y, -1.0, 1.0)))
		out.tips = minf(out.tips, pitch)
		out.nose = maxf(out.nose, pitch)
		out.turns = maxf(out.turns, rad_to_deg(absf(angle_difference(atan2(-body.global_basis.x.x, -body.global_basis.x.z), yaw))))
		if _loops():
			out.quiet = 0.0
			out.loud = _deck().distance_to(from)
		if body.sleeping:
			break
		out.steps += 1
	out.gone = Vector2(_deck().x - from.x, _deck().z - from.z).length()
	out.sleeps = body.sleeping
	out.stood = Engine.get_physics_frames()
	await _tick(14)
	return out


# It went through grass once, in this take, and that was over as it stood.
func _swished(take: String, stood: int) -> bool:
	return _swishes.size() == 1 and _swishes[0][0] == take and _swishes[0][2] <= stood + 9


func _swish_says(stood: int) -> String:
	return ", ".join(_swishes.map(func(one: Array) -> String: return "%s %.1f dB for %.2f s, %.2f s after it began it stood" % [one[0], one[4], (one[2] - one[1]) / 72.0, (stood - one[1]) / 72.0]))


func _grass() -> void:
	var by := _by_lawn()
	if by.is_empty():
		_check(false, "there is a lawn beside a pavement")
		return
	var walk: Vector3 = by[0]
	var edge: float = by[1]
	var lawn := _on_land(walk.x, edge - .7)
	print("the lawn: ", walk.snappedf(.01), " edge ", snappedf(edge, .01))
	for fast: float in [2.0, 4.0]:
		var went := await _send(lawn, 0.0, fast)
		var gaps := _gaps()
		_check(went.sleeps and went.gone > .15 and went.gone < fast * fast / 9.0, "alone on a lawn at %.0f m/s it stops after %.2f m, in %.2f s" % [fast, went.gone, went.steps / 72.0])
		_check(gaps.x > -4.5 and gaps.y < -1.5, "and stands with its wheels %.1f to %.1f mm deep in it" % [-gaps.y, -gaps.x])
	# From the pavement into it, straight and aslant.
	var loud := []
	for one: Array in [[0.0, 2.5, "skateboard_grass_1"], [0.0, 3.0, "skateboard_grass_1"], [.6, 3.0, "skateboard_grass_1"], [0.0, 4.5, "skateboard_grass_2"]]:
		var yaw: float = one[0]
		var start := Vector3(walk.x + tan(yaw) * .55, walk.y, minf(edge + .55, walk.z + .4))
		var went := await _send(start, yaw, one[1])
		var inside := edge - _deck().z
		_check(went.sleeps and inside > .1 and inside < (1.6 if one[1] < 4.0 else 2.4) and went.gone < 3.0, "alone from the pavement at %.1f m/s, %.0f degrees aslant: it stops %.2f m into the lawn" % [one[1], rad_to_deg(yaw), inside])
		_check(went.tips < -.8 and went.tips > -12.0, "its front dips by %.1f degrees" % -went.tips)
		_check(went.turns < 2.0 if yaw == 0.0 else went.turns > 2.0 and went.turns < 60.0, "and it turns by %.1f degrees" % went.turns)
		_check(went.loud < went.gone - .1, "it is heard rolling for the first %.2f of %.2f m" % [went.loud, went.gone])
		_check(_swished(one[2], went.stood) and _begun.is_empty(), "then the grass, and it ends with the board (%s%s)" % [_swish_says(went.stood), _all_begun()])
		loud.append(_swishes[0][4] if _swishes else NAN)
	_check(loud[0] < loud[1] and loud[1] < loud[3], "the faster, the louder: %s dB" % [loud])
	# At every speed it dips, or runs on level. Now and then the physics threw its nose up where the lawn begins.
	for hz: int in [72, 144]:
		Engine.physics_ticks_per_second = hz
		var thrown := []
		for i in 28:
			var went := await _send(Vector3(walk.x, walk.y, walk.z + .1), 0.0, 1.8 + i * .1)
			if went.nose > 9.0:
				thrown.append("%.0f degrees at %.1f m/s" % [went.nose, 1.8 + i * .1])
		_check(thrown.is_empty(), "%d steps a second: in 28 rolls from the pavement into it nothing throws its nose up %s" % [hz, thrown])
	Engine.physics_ticks_per_second = 72
	# Taken off it in full swing.
	await _send(Vector3(walk.x, walk.y, minf(edge + .55, walk.z + .4)), 0.0, 0.0)
	board.carried.hit.emit(null, body.global_position, 1.0)
	body.sleeping = false
	body.linear_velocity = body.global_basis.x * 4.5
	for i in 72:
		await _tick()
		if _swishes:
			break
	await _tick(8)
	body.global_position += Vector3.UP * 1.5
	var up := Engine.get_physics_frames()
	await _tick(30)
	_check(_swishes.size() == 1 and _swishes[0][2] > up and _swishes[0][2] <= up + 21, "lifted out of it, it is silent %.2f s later" % [(_swishes[0][2] - up) / 72.0 if _swishes else NAN])
	# The blades round its wheels, alone and with you on it.
	var ends := edge   # exactly here
	for i in range(1, 8):
		ends += .1 * pow(.5, i) * (1.0 if _in_the_lawn(_on_land(walk.x, ends)) else -1.0)
	for one: Array in [[false, 2.0], [false, 4.5], [true, 2.5]]:
		if one[0]:
			if not await _mount(Vector3(walk.x, walk.y, edge + .45), 0.0):
				continue
			ride.speed = one[1]
		else:
			await _send(Vector3(walk.x, walk.y, edge + .45), 0.0, 0.0)
			board.carried.hit.emit(null, body.global_position, 1.0)
			body.sleeping = false
			body.linear_velocity = body.global_basis.x * one[1]
		var out := 0.0       # so many metres outside the lawn a blade stood at most,
		var leap := 0.0      # the most by which one grew in a step,
		var ups := [0, 0, 0, 0]   # and in how many steps each tuft grew
		var was := [0.0, 0.0, 0.0, 0.0]
		var points: PackedVector3Array = board._tufts[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if board._tufts else PackedVector3Array()
		for i in 60:
			await _tick()
			await get_tree().process_frame   # as it is drawn
			for k in board._tufts.size():
				var tuft: MeshInstance3D = board._tufts[k]
				var high := tuft.global_basis.y.length() if tuft.visible else 0.0
				leap = maxf(leap, high - was[k])
				ups[k] += int(high > was[k] + .001)
				was[k] = high
				if tuft.visible:
					for j in range(0, points.size(), 3):
						out = maxf(out, (tuft.global_transform * ((points[j] + points[j + 1]) * .5)).z - ends)
		var says: String = "%s at %.1f m/s: " % ["you roll into the lawn" if one[0] else "alone into the lawn", one[1]]
		_check(out < .003, says + "no blade stands on the pavement (%.0f mm)" % (out * 1000.0))
		_check(was == [1.0, 1.0, 1.0, 1.0] and leap < .25 and ups.all(func(steps: int) -> bool: return steps >= 5 and steps <= 8), says + "they grow up in %s steps, by %.2f at most in one" % [ups, leap])
		ride.step_off(false)
	# With you.
	for one: Array in [[3.0, false, "skateboard_grass_2"], [4.5, false, "skateboard_grass_3"], [2.5, true, "skateboard_grass_3"]]:
		app.settings.gentle = one[1]
		if not await _mount(Vector3(walk.x, walk.y, edge + .45), 0.0):
			continue
		_begun.clear()
		_swishes.clear()
		ride.speed = one[0]
		meter_start()
		var fast := []
		for i in 4 * 72:
			fast.append(ride.speed)
			await _tick()
			if ride.speed == 0.0 or not ride.riding:
				break
		var stood := Engine.get_physics_frames()
		await _tick(14)
		var inside: float = edge - _deck().z
		var limits := (CALM if one[1] else EASY).duplicate()
		if not one[1]:   # as hard as the red car may brake. Gentle, it stays as gentle as any ride
			limits.brake = 5.0
		var over := meter_stop(limits)
		var most := 0.0    # the hardest pull, and how long it took to come
		var begins := -1
		var full := 0
		for i in range(1, fast.size()):
			var pull: float = (fast[i - 1] - fast[i]) * 72.0
			if pull > .6 and begins < 0:
				begins = i
			if pull > most + .05:
				most = pull
				full = i
		_check(ride.riding and _held() and inside > .3 and inside < (1.7 if one[0] == 3.0 else 3.2) and over.is_empty(), "you roll onto the lawn at %.1f m/s%s: %.2f m into it you stand, %s %s" % [one[0], ", gentle" if one[1] else "", inside, _fine(), over])
		_check((full - begins) / 72.0 > .15 and most < (CALM.brake if one[1] else 5.0), "it pulls by %.1f m/s2 at most, and that comes over %.2f s" % [most, (full - begins) / 72.0])
		_check(not board._rumble.playing and not board._tar.playing and _swished(one[2], stood) and _begun.is_empty(), "nothing rolls, and the grass ends with the board (%s%s)" % [_swish_says(stood), _all_begun()])
		if one[0] == 3.0:
			ride._stroke = 1.0
			ride.stroke()
			var top := 0.0
			for i in 72:
				await _tick()
				top = maxf(top, ride.speed)
			_check(top < .3, "a push on it: %.2f m/s, no more" % top)
			await _control(left, "primary", Vector2(0, 1))
			top = 0.0
			for i in 144:
				await _tick()
				top = maxf(top, ride.speed)
			await _control(left, "primary", Vector2.ZERO)
			_check(top > .15 and top < .5, "with the stick you creep, at %.2f m/s" % top)
			await _stopped()
		await _eyes_stay("on the lawn")
	app.settings.gentle = false
	# The street and the pavement are as free as ever.
	for place: Array in [["street", _on_land(36, 17.6)], ["pavement", _on_land(36, 12.2)]]:
		if await _mount(place[1], -PI / 2):
			ride.speed = 3.0
			await _tick(72)
			_check(absf(3.0 - ride.speed - Ride.DRAG - Ride.DRAG_SPEED * 3.0) < .03, "on the %s one second takes %.2f m/s" % [place[0], 3.0 - ride.speed])
		ride.step_off(false)
	# Gravel or worn earth: the biggest piece there is.
	var grit: Node3D = board.get("grit")
	var best := Vector3.INF
	var area := 0.0
	if grit:
		var faces: PackedVector3Array = grit.get_child(0).shape.get_faces()
		for i in range(0, faces.size(), 3):
			var size := (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).length()
			var middle := (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
			if size > area and ride._fits(middle, Vector3.FORWARD):
				area = size
				best = middle
	if best.is_finite():
		var went := await _send(best, 0.0, 1.5)
		_check(went.sleeps and went.gone < .6, "on gravel at 1.5 m/s it stops after %.2f m" % went.gone)
		_check(_swishes.is_empty() and _begun.is_empty(), "and that is no grass: silent (%s)" % _all_begun())
	else:
		_check(false, "there is gravel")


# You step off, and your eyes go neither up nor down by it: not in one step, nor in half a second.
func _eyes_stay(where: String) -> void:
	var eye := player.head.global_position.y
	var last := eye
	var hop := 0.0
	var most := 0.0
	ride.step_off(false)
	for i in 36:
		await _tick()
		hop = maxf(hop, absf(player.head.global_position.y - last))
		most = maxf(most, absf(player.head.global_position.y - eye))
		last = player.head.global_position.y
	_check(hop < .003 and most < .004, "stepping off %s your eyes go up or down by %.1f mm, %.1f in one step" % [where, most * 1000.0, hop * 1000.0])


# Which way it goes down there, and how steeply, in degrees.
func _downhill(at: Vector3) -> Array:
	var way := Vector3(land.ground(at.x - .4, at.z) - land.ground(at.x + .4, at.z), 0, land.ground(at.x, at.z - .4) - land.ground(at.x, at.z + .4)) / .8
	return [way.normalized(), rad_to_deg(atan(way.length()))]


# It rolls out across a slope and stands. And on a lawn it stands in what you see of it, wherever that is.
func _stays() -> void:
	var hill := _hill()
	var steep := _on_land(-3, 141)
	for one: Array in [["the street's hill", (hill[0] + hill[1]) * .5, 1.0], ["a steep lawn", steep, 1.0], ["a steep lawn, faster", steep, 3.0]]:
		var down: Array = _downhill(one[1])
		var way: Vector3 = down[0].cross(Vector3.UP)
		var went := await _send(one[1], atan2(-way.x, -way.z), one[2])
		var stood := _deck()
		await _tick(3 * 72)
		var slid: float = (stood - one[1]).dot(down[0])
		_check(went.sleeps and absf(slid) < .04 and _deck().distance_to(stood) < .001,
				"rolled out across %s (%.1f degrees): it sleeps after %.1f s, %.0f mm further down (and %.1f mm in the next 3 s)" % [one[0], down[1], went.steps / 72.0, slid * 1000.0, _deck().distance_to(stood) * 1000.0])
	for spot: Vector2 in [Vector2(-9, 129), Vector2(-60, 117), Vector2(-3, 141), Vector2(106, 245)]:
		await _send(_on_land(spot.x, spot.y) + Vector3.UP * .09, .3, .8)   # from over it: laid flat on a steep one it would begin with two wheels under it
		_worst_at = ""
		var gaps := _gaps()
		_check(gaps.x > -5.0 and gaps.y < -1.0, "on the lawn at %s each wheel is %.1f to %.1f mm in the grass that you see. %s" % [spot, -gaps.y, -gaps.x, _worst_at])
		var tufts: Variant = board.get("_tufts")
		_check(tufts and tufts.all(func(t: MeshInstance3D) -> bool: return t.visible), "and blades stand round all four")
	# Half in it.
	var by := _by_lawn()
	for off: float in [.0, .06]:   # beside the edge, and over it
		await _send(Vector3(by[0].x, by[0].y, by[1] + off), PI / 2, 0.0)
		var worst := 0.0
		var in_it := 0
		for wheel in body.get_node("Wheels").wheels:
			var hub: Vector3 = wheel.part.global_position
			var low: Vector3 = hub + Vector3.DOWN * wheel.radius
			var soft: bool = low.z < by[1] - .02
			in_it += int(soft)
			if absf(low.z - by[1]) > .03:
				worst = maxf(worst, absf((low.y - _drawn(low)) * 1000.0 + (3.0 if soft else 0.0)))
		_check(worst < 2.0, "with %d wheels in the grass and the others on the paving, each stands on what is under it (%.1f mm off at most)" % [in_it, worst])


# Thrown on its back it lies on what you see, on the street and in the grass.
func _lies() -> void:
	var by := _by_lawn()
	for one: Array in [["the street", _on_land(26, 17.6), 2.5], ["the lawn", _on_land(by[0].x, by[1] - .8), 4.5], ["the lawn at (-9, 129)", _on_land(-9, 129), 5.0]]:
		ride.step_off(false)
		player.spawn(one[1] + Vector3(1.4, 0, 0), 0)
		_lay(one[1], -PI / 2)
		body.global_transform = Transform3D(body.global_basis * Basis(Vector3.RIGHT, PI), one[1] + Vector3.UP * .1)
		body.force_update_transform()
		for i in 5 * 72:
			await _tick()
			if body.sleeping and i > 40:
				break
		await _tick(4)
		var looks: MeshInstance3D = board.carried.looks
		var ends := [INF, INF]
		for i in looks.mesh.get_surface_count():
			for p: Vector3 in looks.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				if absf(p.x) > .3:
					var at := looks.global_transform * p
					ends[int(p.x > 0.0)] = minf(ends[int(p.x > 0.0)], (at.y - _drawn(at)) * 1000.0 if at.y - one[1].y < .012 else INF)
		_check(body.sleeping and body.global_basis.y.y < -.9 and ends.max() < 1.5 and ends.min() > -one[2], "on its back on %s its tail and its nose are %.1f and %.1f mm over what you see" % ([one[0]] + ends))


# ---------- in the hand ----------

# A finger as it is drawn, in the board's own frame: how far in over the edge it reaches, on which side of the deck, and how near
# it comes to that. The bones do not tell: they have the pose of the controller, before the fit bends them.
func _finger_on(finger: String, deck: TriangleMesh) -> Array:
	var wrap := Hands.fingers(right)
	var steps: Array = wrap._surface._flat_thumb if finger == "Thumb" and wrap._surface.flat else wrap._surface._digits[finger]
	var to := body.global_transform.affine_inverse() * Hands.collision_hand(right).global_transform
	var most := -INF
	var over := 0
	var near := INF
	for p: Vector3 in steps[roundi(wrap.curl[finger] * 32)]:
		p = to * p
		var inside := .1 - Vector2(maxf(absf(p.x) - .3, 0.0), p.z).length()
		most = maxf(most, inside)
		var met := deck.intersect_segment(Vector3(p.x, .3, p.z), Vector3(p.x, -.02, p.z))
		if inside < .004 or met.is_empty():
			continue
		var high: float = p.y - met.position.y + .006   # over its middle: it is 12 mm thick
		over += signi(int(high * 1e6))
		near = minf(near, absf(high) - .006)
	return [most, over > 0, near]


# The hand you see holds it by the edge: the fingers on one side of the deck, the thumb on the other, and both on it.
func _holds() -> void:
	var top: float = board.carried.box.end.y
	var ways := {"palm down": Basis(Vector3.BACK, PI / 2), "on edge": Basis.IDENTITY, "palm up": Basis(Vector3.BACK, -PI / 2)}
	var spots := {"the rail": [Vector3(0, top - .01, .105), Basis.IDENTITY], "the nose": [Vector3(.39, top + .025, 0), Basis(Vector3.UP, PI / 2)],
			"the tail": [Vector3(-.36, top + .01, .08), Basis(Vector3.UP, -PI / 5)], "beside a wheel": [Vector3(.22, top - .01, .105), Basis.IDENTITY]}
	var deck: TriangleMesh = board.carried.looks.mesh.generate_triangle_mesh()
	player.spawn(_on_land(26, 17.6), 0)
	for spot: String in spots:
		for way: String in ways:
			for c in player.hands:
				await _control(c, "grip", 0.0)
				app.grabber.release(c)
			body.freeze = true
			body.global_transform = Transform3D(Basis.IDENTITY, _on_land(26, 17.0) + Vector3(0, 1.2, 0))
			body.force_update_transform()
			await _tick(4)
			right.global_basis = spots[spot][1] * ways[way]
			right.global_position += body.global_transform * (spots[spot][0] as Vector3) - right.global_transform * Hands.GRIP
			await _tick(4)
			await _control(right, "grip", 1.0)
			app.grabber.take(right, board.carried)
			await _tick(24)
			var says := ""
			var fine: bool = board.carried.holder == right
			var sides := {}
			for finger: String in ["Thumb", "Index", "Middle", "Ring"]:
				var on := _finger_on(finger, deck)
				sides[finger] = on[1]
				fine = fine and on[0] > (.01 if finger == "Thumb" else .025) and on[2] > -.007 and on[2] < .025
				says += " %s %.0f in, %.0f %s" % [finger, on[0] * 1000.0, on[2] * 1000.0, "over" if on[1] else "under"]
			_check(fine and sides.Index == sides.Middle and sides.Middle == sides.Ring and sides.Thumb != sides.Middle, "%s, %s: the hand is round the edge (mm:%s)" % [spot, way, says])
	await _control(right, "grip", 0.0)
	app.grabber.release(right)
	body.freeze = false


# ---------- struck by hand ----------

# A hand takes the lying board at a spot of it (in its own frame), the other hand too if there is a second one.
func _seize(at: Vector3, spot: Vector3, other := Vector3.INF) -> bool:
	ride.step_off(false)
	for c in player.hands:
		await _control(c, "grip", 0.0)
		app.grabber.release(c)   # one squeeze takes it for good
		c.transform = Transform3D(Basis.IDENTITY, Vector3(-.25 if c == left else .25, 1.15, -.1))
	player.spawn(at + Vector3(0, 0, .55), 0)
	_lay(at, -PI / 2)
	await _tick(20)
	right.global_position = body.global_transform * spot
	if other.is_finite():
		left.global_position = body.global_transform * other
	await _tick(4)
	await _control(right, "grip", 1.0)
	if other.is_finite():
		await _control(left, "grip", 1.0)
	await _tick(12)
	return board.carried.holder == right


# The hand goes where the board would be at `pose`, if nothing were in its way.
func _wield(pose: Transform3D) -> void:
	right.global_transform = pose * board.carried._grip.affine_inverse()


func _wield_to(pose: Transform3D, steps: int) -> void:
	var from := body.global_transform
	for i in steps:
		_wield(from.interpolate_with(pose, smoothstep(0.0, 1.0, (i + 1.0) / steps)))
		await _tick()


# How the board stands with that lowest point of it (in its own frame) at `at`: `nose` is the way its nose points, `top` its top.
func _pose_at(spot: Vector3, at: Vector3, nose: Vector3, top: Vector3) -> Transform3D:
	var across := nose.cross(top).normalized()
	var basis := Basis(nose.normalized(), across.cross(nose.normalized()), across)
	return Transform3D(basis, at - basis * spot)


# The point of the deck that is furthest that way, in the board's own frame.
func _furthest(way: Vector3) -> Vector3:
	var looks: MeshInstance3D = board.carried.looks
	var best := Vector3.ZERO
	for i in looks.mesh.get_surface_count():
		for p: Vector3 in looks.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			if p.dot(way) > best.dot(way) or best == Vector3.ZERO:
				best = p
	return best


# From .2 m off, at `fast`, into what lies at `at`, and back. What was heard is in _begun, what was felt in Haptics.recorded.
func _hit_it(spot: Vector3, at: Vector3, nose: Vector3, top: Vector3, into: Vector3, fast: float) -> Dictionary:
	var pose := func(off: float) -> Transform3D: return _pose_at(spot, at - into * off, nose, top)
	await _wield_to(pose.call(.25), 40)
	await _tick(12)
	_begun.clear()
	Haptics.clear_recorded()
	var off := .25
	var deep := -INF
	var speed := 0.0
	while off > -.06:   # it gathers speed, as an arm does
		speed = minf(speed + 40.0 / 72.0, fast)
		off -= speed / 72.0
		_wield(pose.call(off))
		await _tick()
		deep = maxf(deep, (body.global_transform * spot - at).dot(into))
	for i in 4:
		await _tick()
		deep = maxf(deep, (body.global_transform * spot - at).dot(into))
	for i in 18:
		off += .25 / 18.0
		_wield(pose.call(off))
		await _tick()
	await _tick(16)
	var felt := 0.0
	for one: Dictionary in Haptics.recorded:
		if one.hand == right:
			felt = maxf(felt, one.strength)
	return {"deep": deep * 1000.0, "felt": felt}


func _all_begun() -> String:
	return ", ".join(_begun.map(func(one: Array) -> String: return "%s %.1f dB" % [one[0].resource_path.get_file().get_basename(), one[3]]))


func _slap() -> void:
	var at := _on_land(26, 17.6)
	var up := Vector3.UP
	at.y = _under_wheel(at).position.y
	var east := Vector3.RIGHT
	var lawn: Vector3 = _by_lawn()[0]
	lawn = _on_land(lawn.x, _by_lawn()[1] - .7)
	# A wall that a hand can reach: the front of the house. And the back of the car in the drive.
	var wall := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(3.5, .6, 9), Vector3(3.5, .6, 3), Layers.WORLD))
	var car := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(14, .5, 13), Vector3(14, .5, 5), body.collision_mask))
	var tail := _furthest(Vector3(-.6, -.8, 0))   # the lowest of it as it is held here
	var nose := _furthest(Vector3(1, 0, 0))
	var by_rail := Vector3(.1, board.carried.box.end.y - .04, .10)
	var ways := {
		"the tail on the street": [at, tail, at, Vector3(.8, .6, 0), Vector3(-.6, .8, 0), Vector3.DOWN],
		"the nose against a wall": [_on_land(wall.position.x, wall.position.z + 1.2), nose, wall.position, -wall.normal, up, -wall.normal],
		"the nose against a car": [_on_land(car.position.x, car.position.z + 1.2), nose, car.position, -car.normal, up, -car.normal],
		"the tail on a lawn": [lawn, tail, lawn, Vector3(.8, .6, 0), Vector3(-.6, .8, 0), Vector3.DOWN],
	}
	for title: String in ways:
		var way: Array = ways[title]
		var loud := []
		var takes := []
		var felt := []
		for fast: float in [1.0, 2.0, 4.0]:
			if not await _seize(way[0], by_rail):
				_check(false, "a hand takes the board by its rail")
				return
			var hit := await _hit_it(way[1], way[2], way[3], way[4], way[5], fast)
			var slaps := _begun_of("skateboard_slap")
			var thuds := _begun_of("land_soft")
			var one: Array = thuds if "lawn" in title else _begun_of("knock_metal") if "car" in title else slaps
			_check(one.size() == 1 and _begun.size() == 1, "%s at %.0f m/s: one %s, and nothing else (%s)" % [title, fast, "soft thud" if "lawn" in title else "slap", _all_begun()])
			_check(hit.deep < (12.0 if fast < 3.0 else 25.0) and hit.felt > .1, "it stops there (%.1f mm further at most), and the hand feels %.2f" % [hit.deep, hit.felt])
			loud.append(one[0][3] if one else NAN)
			takes.append(one[0][0].resource_path if one else "")
			felt.append(hit.felt)
		_check(loud[0] < loud[1] and loud[1] < loud[2] and loud[2] - loud[0] > 3.0, "the harder, the louder: %s dB" % [loud.map(func(db: float) -> float: return snappedf(db, .1))])
		_check(felt[0] < felt[1] and felt[1] < felt[2], "and the more is felt: %s" % [felt.map(func(f: float) -> float: return snappedf(f, .01))])
		if "street" in title or "wall" in title:
			_check(takes[0] != takes[2], "a light one and a hard one are two recordings")
	# When it is heard: the step it is there, or the next.
	await _seize(at, by_rail)
	var stands := func(off: float) -> Transform3D: return _pose_at(tail, at + up * off, Vector3(.8, .6, 0), Vector3(-.6, .8, 0))
	await _wield_to(stands.call(.2), 40)
	await _tick(12)
	# Applause: ten in two and a half seconds.
	_begun.clear()
	Haptics.clear_recorded()
	var late := []
	var under := false
	for i in 180:
		_wield(stands.call(.05 + .09 * cos(TAU * 4.0 * i / 72.0)))
		await _tick()
		var is_under: bool = (body.global_transform * tail).y - at.y < .003
		if is_under and not under:
			late.append(Engine.get_physics_frames())
		under = is_under
	await _wield_to(stands.call(.2), 20)
	var claps := _begun_of("skateboard_slap")
	_check(claps.size() == 10 and _begun.size() == 10, "ten slaps in two and a half seconds are ten sounds (%d of %d)" % [claps.size(), _begun.size()])
	var worst := 0
	for i in mini(late.size(), claps.size()):
		worst = maxi(worst, absi(claps[i][1] - late[i]))
	_check(late.size() == claps.size() and worst <= 2, "each within two steps of the touch (%d, %d touches)" % [worst, late.size()])
	var pitches := {}
	for one: Array in claps:
		pitches[one[2]] = true
	_check(pitches.size() >= 8, "no two of them alike")
	var twice := 0
	for i in range(1, claps.size()):
		twice += int(claps[i][0] == claps[i - 1][0])
	_check(twice == 0, "and never the same recording twice running (%d times)" % twice)
	# In the air nothing, however it is shaken.
	_begun.clear()
	Haptics.clear_recorded()
	for i in 144:
		_wield(stands.call(.35 + .12 * cos(TAU * 4.0 * i / 72.0)))
		await _tick()
	_check(_begun.is_empty(), "shaken in the air: silent (%s)" % _all_begun())
	# It leans on its tail, and the hand trembles.
	await _wield_to(stands.call(.05), 20)
	for i in 30:
		_wield(stands.call(.05 - .002 * i))
		await _tick()
	_begun.clear()
	Haptics.clear_recorded()
	for i in 216:
		_wield(stands.call(-.008 + .003 * sin(TAU * 7.0 * i / 72.0)))
		await _tick()
	_check(_begun.is_empty(), "it only leans there, in a hand that trembles: silent for three seconds (%s)" % _all_begun())
	# Pulled along on its tail.
	_begun.clear()
	Haptics.clear_recorded()
	for i in 90:
		_wield(stands.call(-.008).translated(east * i / 72.0))
		await _tick()
	var scrapes := _begun_of("skateboard_scrape").size()
	var rubs := Haptics.recorded.size()
	_check(scrapes >= 1 and scrapes <= 3 and _begun_of("skateboard_slap").is_empty() and rubs > 1, "pulled along on its tail at 1 m/s it scrapes (%s), and the hand feels it (%d)" % [_all_begun(), rubs])
	await _tick(12)
	_begun.clear()
	await _tick(72)
	_check(_begun.is_empty() and not is_instance_valid(board.get("_scrape")), "and stops with it")
	# Its wheels, and in two hands.
	await _seize(at, by_rail)
	var flat := board.carried.box.get_center() as Vector3
	flat.y = board.carried.box.position.y
	var hit := await _hit_it(flat, at, east, up, Vector3.DOWN, 2.0)
	_check(_begun_of("skateboard_land").size() == 1 and _begun.size() == 1 and hit.felt > .1, "all four wheels down hard: a landing (%s), felt %.2f" % [_all_begun(), hit.felt])
	if await _seize(at, by_rail, Vector3(-.15, by_rail.y, .10)):
		Haptics.clear_recorded()
		var gap: Vector3 = left.global_position - right.global_position
		_begun.clear()
		var was := right.global_position
		for i in 60:   # up, and down again on its wheels
			var high := .2 * sin(PI * i / 59.0) if i < 59 else 0.0
			right.global_position = was + up * (high - .02)
			left.global_position = right.global_position + gap
			await _tick()
		await _tick(10)
		var both := {}
		for one: Dictionary in Haptics.recorded:
			both[one.hand] = true
		_check(board.carried.second_holder == left and both.size() == 2 and _begun.size() == 1, "in two hands both feel it (%d), and it is one sound (%s)" % [both.size(), _all_begun()])
	for c in player.hands:
		await _control(c, "grip", 0.0)
	await _tick(60)


# The hand by the nose, and the tail swung down by the wrist: the wheels are there with the tail, or just before it.
func _claps() -> void:
	var at := _on_land(26, 17.6)
	at.y = _under_wheel(at).position.y
	var hold := Vector3(.36, board.carried.box.end.y - .03, 0)
	var pose := func(deg: float) -> Transform3D:
		var a := deg_to_rad(deg)
		return _pose_at(hold, at + Vector3.UP * .35, Vector3(cos(a), sin(a), 0), Vector3(-sin(a), cos(a), 0))
	for w: float in [2.0, 4.0, 7.0, 11.0, 15.0]:
		await _seize(at, hold)
		await _wield_to(pose.call(-15.0), 40)
		await _tick(12)
		_begun.clear()
		var deg := -15.0
		var fast := 0.0
		while deg < 42.0:
			fast = minf(fast + w * 6.0 / 72.0, w)
			deg += rad_to_deg(fast) / 72.0
			_wield(pose.call(minf(deg, 42.0)))
			await _tick()
		await _tick(20)
		_check(_begun_of("skateboard_slap").size() == 1 and _begun_of("skateboard_land").is_empty(), "the tail swung down at %.1f m/s is one slap (%s)" % [w * .7, _all_begun()])
	for hz: float in [3.0, 5.0, 7.0]:
		await _seize(at, hold)
		await _wield_to(pose.call(12.0), 40)
		await _tick(12)
		_begun.clear()
		for i in 144:
			_wield(pose.call(22.0 - 14.0 * cos(TAU * hz * i / 72.0)))
			await _tick()
		_check(_begun_of("skateboard_slap").size() == _begun.size() and absi(_begun.size() - int(hz * 2)) <= 1, "clapped %.0f times a second for two seconds: %d slaps and %d sounds" % [hz, _begun_of("skateboard_slap").size(), _begun.size()])
		await _tick(30)
	await _control(right, "grip", 0.0)
	app.grabber.release(right)


# On its wheels, pushed to and fro by a hand.
func _by_hand() -> void:
	var by := _by_lawn()
	var by_rail := Vector3(.1, board.carried.box.end.y - .04, .10)
	var loud := {}
	for one: Array in [["on the street", _on_land(26, 17.6), 0.0], ["in the air", _on_land(26, 17.6), .1], ["on the lawn", _on_land(by[0].x, by[1] - .8), 0.0]]:
		if not await _seize(one[1], by_rail):
			_check(false, "a hand takes it by its rail")
			return
		var from: Vector3 = right.global_position + Vector3.UP * (one[2] - (0.0 if one[2] else .012))
		for i in 20:
			right.global_position.y = lerpf(right.global_position.y, from.y, .3)
			await _tick()
		_begun.clear()
		Haptics.clear_recorded()
		var heard := 0
		var most := -INF
		var wrong := 0   # steps in which the street sounds like a pavement
		board._on_tar = 0.0   # as it comes from a pavement, or has not rolled yet
		for i in 216:
			right.global_position = from + Vector3.RIGHT * .2 * sin(TAU * i / 72.0)
			await _tick()
			wrong += int(board._rumble.playing)
			if board._tar.playing or board._rumble.playing:
				var now := maxf(board._tar.volume_db if board._tar.playing else -INF, board._rumble.volume_db if board._rumble.playing else -INF)
				heard += int(now > -40.0)
				most = maxf(most, now)
		loud[one[0]] = most
		var rolls: bool = one[0] == "on the street"
		# 165 steps are fast enough to be heard. At a turn the wheels may leave the ground for six steps, and there are six turns.
		_check((heard > 125 if rolls else heard == 0) and _begun_of("skateboard").is_empty(), "to and fro in a hand %s it is %s (%d of 216 steps, %.1f dB; %s)" % [one[0], "heard rolling" if rolls else "silent", heard, most, _all_begun()])
		_check(wrong == 0, "and from its first push it sounds like %s (%d steps like a pavement)" % ["the street" if rolls else "nothing", wrong])
		_check(Haptics.recorded.is_empty() != rolls, "and %s in the hand (%d)" % ["felt" if rolls else "nothing is felt", Haptics.recorded.size()])
		await _control(right, "grip", 0.0)
		await _tick(30)
	if await _mount(_on_land(26, 17.6), -PI / 2):
		var most := -INF
		for i in 40:
			ride.speed = 1.25
			await _tick()
			most = maxf(most, board._tar.volume_db if board._tar.playing else -INF)
		_check(loud["on the street"] < most - 3.0, "softer than with you on it (%.1f and %.1f dB)" % [loud["on the street"], most])
	ride.step_off(false)


# ---------- ploughed snow banks ----------

# Deepest point of the board deck below the drawn snow bank (where snow stands above the ground).
func _under_bank(outline: PackedVector3Array) -> float:
	var winter: Node = app.landscape.winter
	var looks: Transform3D = board.carried.looks.global_transform
	var deepest := 0.0
	for p in outline:
		var at := looks * p
		var top: float = winter.bank_top_at(at.x, at.z)
		if is_finite(top) and top > _on_land(at.x, at.z).y + .02:
			deepest = maxf(deepest, top - at.y)
	return deepest


# Find a straight kerb stretch on Evergreen Terrace where the snow bank is high and both sides are clear.
func _find_bank_spot(z_line: float, side: float) -> Dictionary:
	var winter: Node = app.landscape.winter
	var best_x := NAN
	var best_h := 0.0
	var bank_z: float = z_line + side * winter.OFF
	for x_i in range(22, 62):
		var x := float(x_i)
		var g := _on_land(x, bank_z)
		var h: float = winter.bank_at(g)
		if h > best_h and ride._fits(_on_land(x, z_line + side * (winter.OFF + 2.8)), Vector3(0, 0, -side)) \
				and ride._fits(_on_land(x, z_line - side * .5), Vector3(0, 0, side)):
			best_h = h
			best_x = x
	return {"x": best_x, "z": bank_z, "h": best_h}


# Find a midblock zebra crossing gap where the snow bank is completely open across the kerb.
func _find_crossing_gap() -> Vector2:
	var winter: Node = app.landscape.winter
	for z_pt: Vector2 in land.midblock:
		var clear := true
		for dz in [-4.0, -3.32, -2.8, 2.8, 3.32, 4.0]:
			var p := _on_land(z_pt.x, z_pt.y + dz)
			if winter.bank_at(p) > .001:
				clear = false
				break
		if clear and ride._fits(_on_land(z_pt.x, z_pt.y + 4.8), Vector3.BACK) and ride._fits(_on_land(z_pt.x, z_pt.y + 1.5), Vector3.BACK):
			return z_pt
	return Vector2.INF


func _banks() -> void:
	var winter: Node = app.landscape.winter
	var outline := _outline()
	var z_line: float = land.zs[3]
	var Home := preload("res://town/home/home.gd")

	# 1. Clear and flurries: no ploughed banks.
	app.seasons.choose("clear")
	await _frames(4)
	_check(not winter.visible and winter.bank_at(_on_land(30, z_line + winter.OFF)) == 0.0, "clear weather: no snow bank")
	app.seasons.choose("holidays")
	await _frames(4)
	_check(not winter.visible and winter.bank_at(_on_land(30, z_line + winter.OFF)) == 0.0, "flurries (depth .26 < .30): no snow bank")

	var gap := _find_crossing_gap()
	_check(gap.is_finite(), "found an open zebra crossing gap at %s" % gap)

	for mode: String in ["winter", "blizzard"]:
		app.seasons.choose(mode)
		await _frames(6)
		var spot := _find_bank_spot(z_line, 1.0)
		var min_h := .25 if mode == "winter" else .40
		_check(winter.visible and is_finite(spot.x) and spot.h > min_h, "%s: kerb bank stands %.2f m high at (%.0f, %.2f)" % [mode, spot.h, spot.x, spot.z])
		if not is_finite(spot.x):
			continue
		# Open in 742's driveway (Evergreen Terrace, land.zs[2]) and at the crossing gap.
		var drive_x: float = (Home.DRIVE.x + Home.DRIVE.y) * .5
		_check(winter.bank_at(_on_land(drive_x, land.zs[2] - winter.OFF)) == 0.0, "%s: 742 driveway is open" % mode)
		if gap.is_finite():
			_check(winter.bank_at(_on_land(gap.x, gap.y + winter.OFF)) == 0.0, "%s: zebra crossing gap is open" % mode)
			# Tapered end next to a crossing gap is lower than the middle of the same run.
			var mid_h := 0.0
			var edge_h := INF
			var prev_h := 0.0
			for dx_i in range(0, 120):
				var tx: float = gap.x + 1.5 + dx_i * .25
				var th: float = winter.bank_at(_on_land(tx, gap.y + winter.OFF))
				if th > 0.0 and prev_h == 0.0:
					edge_h = th
				if th > mid_h:
					mid_h = th
				prev_h = th
			_check(edge_h < mid_h * .6, "%s: bank tapers at crossing edge (%.3f m vs peak %.3f m)" % [mode, edge_h, mid_h])

		var bx: float = spot.x
		var bz: float = spot.z
		var street_y := _on_land(bx, z_line + 1.0).y

		# Measure riding step cost in winter/blizzard.
		if await _mount(_on_land(bx - 6.0, z_line + 1.0), -PI / 2):
			var sum_us := 0.0
			for i in 72:
				ride.speed = 3.0
				var t0 := Time.get_ticks_usec()
				ride.physics_movement(1.0 / 72.0, player.body, false)
				sum_us += Time.get_ticks_usec() - t0
				await _tick()
			print("SNOW COST %s: %.0f us avg riding at 3.0 m/s" % [mode, sum_us / 72.0])
			ride.step_off(false)

		# 2. Ridden from the street into the snow bank (normal 3.0 & 4.5, gentle 2.5).
		for run: Array in [[3.0, false], [4.5, false], [2.5, true]]:
			var spd: float = run[0]
			var gentle: bool = run[1]
			var start_z := z_line - .9 if spd > 3.5 else z_line + .2
			app.settings.gentle = gentle
			if not await _mount(_on_land(bx, start_z), PI):
				continue
			ride.speed = spd
			meter_start()
			var max_under := 0.0
			for i in 5 * 72:
				await _tick()
				await get_tree().process_frame
				max_under = maxf(max_under, _under_bank(outline))
				if ride.speed < .01 and i > 20:
					break
			var limits := CALM if gentle else EASY
			var over := meter_stop(limits)
			_check(ride.riding and ride.speed < .02 and _deck().z < bz + .35 and over.is_empty() and _held(),
					"%s ridden from street at %.1f m/s%s: stops at z=%.2f (bank %.2f), %s %s" % [mode, spd, ", gentle" if gentle else "", _deck().z, bz, _fine(), over])
			_check(max_under <= .002, "%s ridden from street at %.1f m/s%s: deck never under drawn snow (%.1f mm)" % [mode, spd, ", gentle" if gentle else "", max_under * 1000.0])
			if not gentle and spd == 3.0:
				var before := _deck()
				ride._stroke = 1.0
				ride.stroke()
				var push_under := 0.0
				for i in 72:
					await _tick()
					push_under = maxf(push_under, _under_bank(outline))
				_check(_deck().distance_to(before) < .08 and push_under <= .002, "%s: pushing into bank moves %.3f m (%.1f mm under)" % [mode, _deck().distance_to(before), push_under * 1000.0])
				await _eyes_stay("at the %s bank" % mode)
			ride.step_off(false)
		app.settings.gentle = false

		# 3. Ridden from the pavement into the snow bank.
		if await _mount(_on_land(bx, bz + 2.8), 0.0):
			ride.speed = 3.0
			meter_start()
			var max_under := 0.0
			for i in 5 * 72:
				await _tick()
				await get_tree().process_frame
				max_under = maxf(max_under, _under_bank(outline))
				if ride.speed < .01 and i > 20:
					break
			var over := meter_stop(EASY)
			_check(ride.riding and ride.speed < .02 and _deck().z > bz - .35 and over.is_empty() and _held(),
					"%s ridden from pavement at 3.0 m/s: stops at z=%.2f (bank %.2f), %s %s" % [mode, _deck().z, bz, _fine(), over])
			_check(max_under <= .002, "%s ridden from pavement: deck never under drawn snow (%.1f mm)" % [mode, max_under * 1000.0])
			ride.step_off(false)

		# 4. Through the open zebra crossing gap: rides freely from street to pavement.
		if gap.is_finite():
			if await _mount(_on_land(gap.x, gap.y + 1.5), PI):
				ride.speed = 2.5
				meter_start()
				var max_under := 0.0
				for i in 4 * 72:
					ride.speed = 2.5
					await _tick()
					await get_tree().process_frame
					max_under = maxf(max_under, _under_bank(outline))
					if _deck().z > gap.y + 4.4:
						break
				var over := meter_stop(EASY)
				_check(ride.riding and _deck().z > gap.y + 4.3 and over.is_empty() and max_under <= .002,
						"%s through crossing gap: reaches z=%.2f (%.1f mm under) %s" % [mode, _deck().z, max_under * 1000.0, over])
				ride.step_off(false)

		# 5. Board alone, rolling into the snow bank.
		for spd: float in [3.0, 4.5]:
			ride.step_off(false)
			player.spawn(_on_land(bx + 1.8, z_line + 1.5), 0.0)
			_lay(_on_land(bx, bz - 1.8), PI)
			await _tick(30)
			board.carried.hit.emit(null, body.global_position, 1.0)
			await _tick()
			body.sleeping = false
			body.linear_velocity = body.global_basis.x * spd
			var max_under := 0.0
			for i in 5 * 72:
				await _tick()
				max_under = maxf(max_under, _under_bank(outline))
				if body.sleeping and i > 20:
					break
			max_under = maxf(max_under, _under_bank(outline))
			_check(body.sleeping and _deck().z < bz + .6 and max_under <= .005,
					"%s alone rolling at %.1f m/s: sleeps at z=%.2f (bank %.2f), %.1f mm under" % [mode, spd, _deck().z, bz, max_under * 1000.0])

		# 6. Board alone, thrown onto the top of the snow bank (upright and upside-down).
		for flipped: bool in [false, true]:
			ride.step_off(false)
			player.spawn(_on_land(bx + 1.8, bz - 1.2), 0.0)
			var drop_at := Vector3(bx, street_y + spot.h + .45, bz)
			_lay(drop_at, -PI / 2)
			if flipped:
				body.global_transform = Transform3D(body.global_basis * Basis(Vector3.RIGHT, PI), drop_at)
				body.force_update_transform()
			body.sleeping = false
			body.linear_velocity = Vector3(0, -.5, 1.2)
			var max_under := 0.0
			for i in 4 * 72:
				await _tick()
				if i > 15:
					max_under = maxf(max_under, _under_bank(outline))
				if body.sleeping and i > 30:
					break
			max_under = maxf(max_under, _under_bank(outline))
			_check(body.sleeping and body.global_position.y > street_y + .15 and max_under <= .008,
					"%s thrown %s onto bank: sleeps at y=%.3f (street %.3f, bank +%.2f), %.1f mm under" % [mode, "flipped" if flipped else "upright", body.global_position.y, street_y, spot.h, max_under * 1000.0])

	app.settings.gentle = false
	ride.step_off(false)
	app.seasons.choose("clear")
	await _frames(6)


# ---------- what it costs ----------

func _cost() -> void:
	await _stand(_on_land(26, 17.6), -PI / 2)
	player.spawn(_on_land(26, 20.0), 0)
	await _frames(90)
	_check(not board.is_physics_processing() and not body.get_node("Wheels").is_physics_processing(), "beside it on the street: the board does no work")
	var none := _time_of(100)
	if not await _mount(_on_land(26, 17.6), -PI / 2):
		return
	# Every third step looks ahead, and that is most of the work. So they are measured apart.
	var looks := PackedFloat32Array()
	var others := PackedFloat32Array()
	var sum := 0.0
	for i in 144:
		ride.speed = 4.5
		var from := Time.get_ticks_usec()
		ride.physics_movement(1.0 / 72.0, player.body, false)
		var took := float(Time.get_ticks_usec() - from)
		sum += took
		if ride._look == Ride.LOOK_EVERY:
			looks.append(took)
		else:
			others.append(took)
		await _tick()
	looks.sort()
	others.sort()
	_check(none < 5.0 and looks.size() > 40 and looks[looks.size() / 2] < 800.0 and sum / 144.0 < 400.0,
			"a step costs %.1f us standing beside it. Riding at 4.5 m/s %.0f, and %.0f in the %d of 144 that look ahead (%.0f at most): %.0f on average"
			% [none, others[others.size() / 2], looks[looks.size() / 2], looks.size(), looks[-1], sum / 144.0])
	ride.step_off(false)
	# Up a kerb, from where it sees it until it is over.
	var stone: float = land.zs[3] + land.KERB
	if not await _mount(_on_land(30, stone - 2.0), PI):
		return
	var most := 0.0
	var flat := 0.0
	var flats := 0
	sum = 0.0
	var steps := 0
	while ride._at.z < stone + .5 and steps < 400:
		ride.speed = 2.0
		var from := Time.get_ticks_usec()
		ride.physics_movement(1.0 / 72.0, player.body, false)
		var took := float(Time.get_ticks_usec() - from)
		await _tick()
		if ride._at.z < stone - 1.2:
			flat += took
			flats += 1
			continue
		steps += 1
		sum += took
		most = maxf(most, took)
	_check(sum / steps < 400.0, "over a kerb at 2 m/s a step costs %.0f us on average (%d of them), %.0f at most, on the street before it %.0f" % [sum / steps, steps, most, flat / flats])
	ride.step_off(false)
	player.spawn(_on_land(26, 20.0), 0)
	_lay(_on_land(26, 17.6), -PI / 2)
	await _tick(20)
	board.carried.hit.emit(null, body.global_position, 1.0)
	body.sleeping = false
	body.linear_velocity = body.global_basis.x * 4.0
	await _tick(4)
	var alone := 0.0
	for i in 72:
		var from := Time.get_ticks_usec()
		board._physics_process(1.0 / 72.0)
		alone += Time.get_ticks_usec() - from
		await _tick()
	_check(board.on_wheels() and alone / 72.0 < 200.0, "rolling by itself a step of it costs %.0f us" % (alone / 72.0))
	var lists := _lists_in_a_step()
	_check(lists.is_empty(), "and a step makes no list, dictionary or function of its own %s" % lists)


# Lines of the riding step that make one: a bracket that does not pick something out of a list.
func _lists_in_a_step() -> PackedStringArray:
	var found := PackedStringArray()
	var made := RegEx.create_from_string("(?<![\\w\\])])\\[|\\{|\\bfunc\\(")
	var step := ["physics_movement", "_settle", "_forget", "_pushed", "_keys", "_keyed", "_face", "_swing", "_roll", "_steer", "_ground", "_come_down", "_floor", "_fits", "_box_at",
			"_room_ahead", "_look_past", "_mind", "_indoors", "_square_at", "_turn_tip", "_pose", "_sound", "_way", "_come_to", "_over_edges", "_look_out", "_look_beside", "_lies", "_run_along", "_turn", "_beside_edge", "_held_off", "_height_at", "_upright", "_step_near", "_note_edge", "_measure", "_edge_behind", "_most", "_free_way", "_in_air", "_knock", "_lead", "_raise_front", "_tail_down", "_tail_angle", "_turn_to", "_foot", "_neck", "_worn", "_tracked"]
	var seen := 0
	for part in (Ride as GDScript).source_code.split("\nfunc "):
		if part.get_slice("(", 0) in step:
			seen += 1
			for line in part.split("\n").slice(1):
				if made.search(line.get_slice("#", 0)):
					found.append(line.strip_edges())
	if seen != step.size():
		found.append("only %d of %d functions were there to read" % [seen, step.size()])
	return found


func _time_of(count: int) -> float:
	var from := Time.get_ticks_usec()
	for i in count:
		ride.physics_movement(0.0, player.body, false)
	return (Time.get_ticks_usec() - from) / float(count)
