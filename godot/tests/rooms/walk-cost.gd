# Not a room: what coming up to the piano costs (headset review card 9, "a lot of lag as I come up
# here, maybe it's because I'm clipping through that"). Run by tests/test_house.gd with the room tests,
# or alone with `--room walk-cost`. Add `--fixed-fps 72` before the scene for one physics step to each
# frame, as on the headset.
#
# Every frame is timed: the physics step (every node's _physics_process and the physics itself) and the
# rest of the frame (every _process; nothing is drawn without a screen). Four things are tried:
# - The stick walks the player's own body, hands held out in front, from the front hall through the arch
#   straight at the piano bench, pushes on against it for a second, and stands a second. The same to the
#   fireplace, and a walk as long through the TV room.
# - You walk in your real room (the head moves, the stick is let go, so furniture does not stop the
#   body): into the bench and stand in it, hands over the keys, as in the review video; on into the
#   piano's case and stand in that, hands in the case; and the same steps across the TV room's floor.
#   Standing in the bench, the stick is pushed for a second too.
# - The hands run along the piano's keys, pressed onto them, a fingertip playing every key it crosses,
#   turn about with the same run 40 cm above the keys.
# - What the room view has on to be drawn from where you stand in the bench: looking each way, and
#   leaning west over the piano as far as through the wall behind it.
# The numbers are printed (WALK COST ...), and the piano must cost about what the others do. Times are
# compared by their lower quarter, not their middle: another program taking the machine for a moment
# slows the slow frames, not the quick ones. What this can't see is the headset's graphics chip: how
# long the drawing itself takes.
extends RefCounted

const HANDS_OUT := [Vector3(-0.2, 1.0, -0.35), Vector3(0.2, 1.0, -0.35)]   # where the hands ride, from the floor under you
const PRESS_ON := 72     # frames the stick is held on, once you are there or stopped by something
const STAND := 72        # frames you then stand still
const REAL_PACE := 1.0   # metres a second you walk in your real room

var t: Node
var body: XRToolsPlayerBody
var view: RoomView
var stick: XRToolsMovementProvider
var _physics_began := 0
var _process_began := 0
var _physics_us := PackedInt32Array()   # this walk's frames: the physics step...
var _process_us := PackedInt32Array()   # ...and the rest of the frame
var _triangles := PackedInt32Array()    # how many each thing the room view switches has
var _loose: Array[Node] = []            # every body in the house that can move


func run(tt: Node) -> void:
	t = tt
	body = t.app.player.body
	view = t.app.house.view
	for room: String in ["living-room", "front-hall", "tv-room"]:
		if not t.app.house.has_node(room):
			print("WALK COST skipped: %s is not built" % room)
			return
	var bench: Carried = t._holdable("Loose piano bench", "living-room")
	var piano := t.app.house.get_node("living-room").find_child("piano", true, false) as Node3D
	var fireplace := t.app.house.get_node("living-room").find_child("fireplace", true, false) as Node3D
	t.check("the living room has its piano, its bench and its fireplace", bench != null and piano != null and fireplace != null)
	if bench == null or piano == null or fireplace == null:
		return
	for vi in view._nodes:
		var count := 0
		if not is_instance_valid(vi):   # an earlier slice in the same run freed it; it still needs its slot
			pass
		elif vi is MeshInstance3D and vi.mesh is ArrayMesh:
			for s in vi.mesh.get_surface_count():
				count += (vi.mesh.surface_get_array_index_len(s) if vi.mesh.surface_get_array_index_len(s) > 0 else vi.mesh.surface_get_array_len(s)) / 3
		elif vi is MeshInstance3D and vi.mesh:   # a box or a ball made in code
			count = vi.mesh.get_faces().size() / 3
		_triangles.append(count)
	_loose = t.app.house.find_children("*", "RigidBody3D", true, false)
	stick = t.Stick.new()
	body._movement_providers.append(stick)
	var pushing := [false]
	var real_stick: Callable = t.app.player.stick
	t.app.player.stick = func() -> Vector2: return Vector2(0, 1) if pushing[0] else Vector2.ZERO   # so furniture stops the body, as when you walk
	var on_physics := func() -> void: _physics_began = Time.get_ticks_usec()
	var on_process := func() -> void:
		var now := Time.get_ticks_usec()
		if _physics_began > _process_began:   # a physics step ran since the last frame
			_physics_us.append(now - _physics_began)
		if _process_began > 0:
			_process_us.append((_physics_began if _physics_began > _process_began else now) - _process_began)
		_process_began = now
	t.get_tree().physics_frame.connect(on_physics)
	t.get_tree().process_frame.connect(on_process)
	for i in 2:
		t.app.hands[i].position = HANDS_OUT[i]

	var bench_was := bench.body.global_position
	var seat: AABB = bench.body.global_transform * bench.box   # the bench, in the world
	var bench_mid := seat.get_center()
	var in_bench := Vector3(bench_mid.x, 0, bench_mid.z)
	var box: AABB = view.rooms["living-room"]
	var arch := Vector3(box.end.x + 1.0, 0, bench_mid.z - 0.8)   # in the front hall, a metre east of the living room's wall, in line with its arch
	var tv: AABB = view.rooms["tv-room"]

	# The stick: straight at the bench's east side, which stops you.
	var piano_walk := await _walk("to the piano bench", arch, in_bench, pushing)
	var bench_moved := bench.body.global_position.distance_to(bench_was)
	var short: float = piano_walk.stopped.x - seat.end.x   # how far the body's middle stopped from the bench's east face
	var fire_walk := await _walk("to the fireplace", arch, Vector3(fireplace.global_position.x + 0.9, 0, fireplace.global_position.z), pushing)
	var far := arch.distance_to(in_bench)
	var tv_from := Vector3(tv.get_center().x + minf(far, tv.size.x - 1.0) / 2, tv.position.y, tv.get_center().z)
	var tv_walk := await _walk("across the TV room", tv_from, tv_from - Vector3(minf(far, tv.size.x - 1.0), 0, 0), pushing)

	# Your real legs: through the bench, and on into the piano.
	var east_of_bench := in_bench + Vector3(1.0, 0, 0)
	var in_piano := Vector3(box.position.x + 0.3, 0, bench_mid.z)
	var real_bench := await _real_walk("into the piano bench", east_of_bench, in_bench, pushing)
	var real_piano := await _real_walk("through the bench into the piano's case", east_of_bench, in_piano)
	var tv_mid := Vector3(tv.get_center().x, tv.position.y, tv.get_center().z)
	var real_open := await _real_walk("across the TV room's open floor", tv_mid + Vector3(0.6, 0, 0), tv_mid - Vector3(0.6, 0, 0))

	# The hands on the keys, from where you stand in the bench.
	t.app.player.spawn(in_bench, PI / 2)   # facing west, at the keys
	var keys = t._behaviour("piano (piano)")
	var along: Vector3 = keys.key_top(keys.WHITE - 1) - keys.key_top(0)
	var hands := await _play(keys.key_top(0), along)
	var notes: int = keys.last_note

	# What is on to be drawn from there.
	var looking := []
	for turn in 8:
		looking.append(await _drawn("looking %d degrees round from north" % (turn * 45), in_bench, turn * PI / 4))
	var leaning := []
	for to_wall: float in [0.6, 0.4, 0.2, 0.05, -0.3]:   # how far the eye is from the wall behind the piano; the last is through it
		leaning.append(await _drawn("facing the piano, eye %.2f m from the wall behind it" % to_wall, in_bench, PI / 2, box.position.x + to_wall))
	var tv_drawn := await _drawn("from the middle of the TV room, facing west", tv_mid, PI / 2)

	t.get_tree().physics_frame.disconnect(on_physics)
	t.get_tree().process_frame.disconnect(on_process)
	t.app.player.stick = real_stick
	body._movement_providers.erase(stick)
	stick.free()
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)

	print("WALK COST the piano bench (%s to %s) moved %.4f m, and is %s. The stick walk stopped %.3f m from its east face, %.2f m along it." % [
			seat.position, seat.end, bench_moved, "at rest" if bench.body.freeze or bench.body.sleeping else "awake", short, piano_walk.stopped.z - seat.position.z])
	t.check("the stick walk to the piano ends against the bench's east side (the body's middle %.3f m from it, at %s)" % [short, piano_walk.stopped],
			short > 0.0 and short < body.player_radius + 0.08 and piano_walk.stopped.z > seat.position.z and piano_walk.stopped.z < seat.end.z)
	t.check("walking into the piano bench doesn't shove it (it moved %.3f m)" % bench_moved, bench_moved < 0.01)
	t.check("in your real room you walk into the bench (you stand at %s, its middle is %s) and into the piano (you stand at %s)" % [real_bench.stopped, in_bench, real_piano.stopped],
			_flat(real_bench.stopped, in_bench) < 0.1 and _flat(real_piano.stopped, in_piano) < 0.1)
	var others: float = maxf(fire_walk.physics_quiet, tv_walk.physics_quiet)
	t.check("the physics step costs about the same walking up to the piano as elsewhere (%d us, elsewhere %d us)" % [piano_walk.physics_quiet, others],
			piano_walk.physics_quiet < others * 2.0 + 300.0)
	others = maxf(fire_walk.process_quiet, tv_walk.process_quiet)
	t.check("and so does the rest of the frame (%d us, elsewhere %d us)" % [piano_walk.process_quiet, others],
			piano_walk.process_quiet < others * 2.0 + 300.0)
	# Standing in the bench or the piano: the body is not pushed about and costs what open floor costs.
	# (In the piano the hands are in its case too: they slide on its exact shape, as on the keys below.)
	t.check("standing in the bench costs a physics step about what open floor does (%d us, open floor %d us)" % [real_bench.physics_quiet, real_open.physics_quiet],
			real_bench.physics_quiet < real_open.physics_quiet * 2.0 + 300.0)
	t.check("and so does pushing the stick while you stand in the bench (%d us)" % real_bench.stick_quiet, real_bench.stick_quiet < real_open.physics_quiet * 2.0 + 300.0)
	t.check("standing in the piano, hands in its case, no more than 4 times (%d us)" % real_piano.physics_quiet,
			real_piano.physics_quiet < real_open.physics_quiet * 4.0 + 300.0)
	t.check("standing in the bench or the piano you are not pushed about (you drifted %.4f m and %.4f m in two seconds)" % [real_bench.drift, real_piano.drift],
			real_bench.drift < 0.001 and real_piano.drift < 0.001)
	var most_awake := maxi(fire_walk.awake, maxi(tv_walk.awake, real_open.awake))
	t.check("no more loose bodies are awake at the piano than elsewhere (walking up %d, in the bench %d, in the piano %d, hands on the keys %d; elsewhere %d)" % [
			piano_walk.awake, real_bench.awake, real_piano.awake, hands.awake, most_awake],
			maxi(maxi(piano_walk.awake, hands.awake), maxi(real_bench.awake, real_piano.awake)) <= most_awake + 2)
	t.check("the hands on the keys played them (the last note was %d)" % notes, notes >= 0)
	# Hands pressed on the piano cost more than hands in the air: each hand's 22 shapes slide on the piano's
	# exact shape, and each key that moves is drawn again. Measured 2.5 to 3 times the physics step and 1.7
	# times the rest of the frame (December 2026). These hold it there: no worse than 4 times, and 3 times.
	t.check("playing the piano costs a physics step no more than 4 times what hands over it do (%d us, over it %d us)" % [hands.on_physics, hands.off_physics],
			hands.on_physics < hands.off_physics * 4.0 + 300.0)
	t.check("and the rest of the frame no more than 3 times (%d us, over it %d us)" % [hands.on_process, hands.off_process],
			hands.on_process < hands.off_process * 3.0 + 300.0)
	t.check("nothing is made frame after frame at the piano (%d nodes more walking up, %d in the bench, %d in the piano)" % [piano_walk.nodes_made, real_bench.nodes_made, real_piano.nodes_made],
			maxi(piano_walk.nodes_made, maxi(real_bench.nodes_made, real_piano.nodes_made)) < 20)
	# The drawing: leaning over the piano draws no more than standing at it, until the eye is through the wall.
	var standing: Dictionary = leaning[0]
	var inside: Array = leaning.slice(0, 4)
	t.check("leaning over the piano draws no more than standing at it (%s things, standing %d)" % [inside.map(func(d: Dictionary) -> int: return d.things), standing.things],
			inside.all(func(d: Dictionary) -> bool: return d.things <= standing.things + 20))
	var most: Dictionary = looking[0]
	for d: Dictionary in looking:
		if d.triangles > most.triangles:
			most = d
	print("WALK COST drawing: from the bench the most is %d rooms, %d things, %d triangles (%s). Eye through the wall behind the piano: %d rooms, %d things, %d triangles. The middle of the TV room: %d rooms, %d things, %d triangles." % [
			most.rooms, most.things, most.triangles, most.what, leaning[-1].rooms, leaning[-1].things, leaning[-1].triangles, tv_drawn.rooms, tv_drawn.things, tv_drawn.triangles])


# The stick walks the body from `from` straight at `to` (feet, in the world) until it is there or gets
# no nearer (something stops it), holds on PRESS_ON frames more, and lets go for STAND frames. What it
# cost, printed and given back, with where the body was when it stopped (`stopped`).
func _walk(what: String, from: Vector3, to: Vector3, pushing: Array) -> Dictionary:
	var along := to - from
	t.app.player.spawn(from, atan2(-along.x, -along.z))
	await t._frames(40)
	var nodes_before := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	_physics_us.clear()
	_process_us.clear()
	var awake := 0
	var touched := 0
	var frames := 0
	var arrived := -1
	var stopped := Vector3.ZERO
	var nearest := INF      # the nearest the body has been to `to`...
	var nearer_at := 0      # ...and the frame it last got 2 cm nearer
	stick.push = Vector2(0, t.app.player.walker.max_speed)
	pushing[0] = true
	for i in 1500:
		await t.get_tree().physics_frame
		frames += 1
		if i % 6 == 0:
			awake = maxi(awake, _awake())
		touched = maxi(touched, body.get_slide_collision_count())
		var left := _flat(body.global_position, to)
		if left < nearest - 0.02:
			nearest = left
			nearer_at = i
		if arrived < 0 and (left < 0.15 or i - nearer_at > 20):
			arrived = i
			stopped = body.global_position
		if arrived >= 0 and i == arrived + PRESS_ON:
			stick.push = Vector2.ZERO
			pushing[0] = false
		if arrived >= 0 and i >= arrived + PRESS_ON + STAND:
			break
	var result := _cost(nodes_before, awake)
	result.stopped = stopped
	print("WALK COST the stick %s: %d frames, stopped at %s, %.2f m short of %s, ended at %s. %s The body touching %d things at most." % [
		what, frames, stopped, _flat(stopped, to), to, body.global_position, _line(result), touched])
	return result


# You walk in your real room from `from` to `to` (feet, in the world), the stick let go: the head and
# the hands move over the play space, the body follows the head, and furniture does not stop it. Then
# you stand there two seconds. What it cost, with where the body stood (`stopped`) and how far it
# drifted while standing (`drift`). With `pushing`, the stick is then pushed for a second from where you
# stand (inside the furniture, which stays passable until you are clear of it): `stick_quiet` is the
# lower quarter of those physics steps.
func _real_walk(what: String, from: Vector3, to: Vector3, pushing := []) -> Dictionary:
	var player: Player = t.app.player
	var along := to - from
	player.spawn(from, atan2(-along.x, -along.z))
	await t._frames(40)
	var head_was := player.head.position
	var nodes_before := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	_physics_us.clear()
	_process_us.clear()
	var awake := 0
	var steps := ceili(along.length() / REAL_PACE * 72.0)
	var step := player.global_basis.inverse() * along / steps   # in the play space
	for i in steps:
		player.head.position += step
		for c in t.app.hands:
			c.position += step
		await t.get_tree().physics_frame
		if i % 6 == 0:
			awake = maxi(awake, _awake())
	await t._frames(10)
	var stopped := body.global_position
	var drift := 0.0
	for i in STAND * 2:
		await t.get_tree().physics_frame
		drift = maxf(drift, body.global_position.distance_to(stopped))
		if i % 6 == 0:
			awake = maxi(awake, _awake())
	var result := _cost(nodes_before, awake)
	result.stopped = stopped
	result.drift = drift
	print("WALK COST your real legs %s: %d steps and %d standing, stood at %s (meant %s), drifted %.4f m. Furniture stops the body: %s. %s" % [
		what, steps, STAND * 2, stopped, to, drift, "yes" if body.collision_mask & Layers.FURNITURE else "no", _line(result)])
	if not pushing.is_empty():
		_physics_us.clear()
		_process_us.clear()
		stick.push = Vector2(0, player.walker.max_speed)
		pushing[0] = true
		await t._frames(PRESS_ON)
		stick.push = Vector2.ZERO
		pushing[0] = false
		result.stick_quiet = _at(_physics_us, 0.25)
		print("WALK COST then the stick pushed from there, %d frames: you went %.2f m, to %s. %s" % [PRESS_ON, _flat(body.global_position, stopped), body.global_position, _line(_cost(nodes_before, awake))])
		await t._frames(20)
	player.head.position = head_was
	for i in 2:
		t.app.hands[i].position = HANDS_OUT[i]
	await t._frames(3)   # the body comes back under the head before anything places it again
	return result


# The hands, where you stand: six seconds. They run along the line from `from` to `from + along`, a
# hand's width apart, a second each way: one way pushed 3 cm under it (onto the keys), a fingertip under
# the left hand pressing down along the line as a finger playing does; the way back the same 40 cm
# higher, in the air. Turn about, so both are timed under the same load.
func _play(from: Vector3, along: Vector3) -> Dictionary:
	await t._frames(20)
	var nodes_before := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var awake := 0
	var times := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]   # on the keys: physics, rest. Over them: physics, rest
	for i in 432:
		var on := (i / 72) % 2 == 0
		if i % 72 == 0:
			_physics_us.clear()
			_process_us.clear()
		var part := absf(fmod(i / 72.0, 2.0) - 1.0)
		var at := from + along * (0.1 + 0.6 * part) + Vector3(0, (-0.03 if i % 12 < 8 else 0.04) + (0.0 if on else 0.4), 0)   # down on a key, and up off it
		t.left.global_position = at + Vector3(0, 0.03, 0)
		t.right.global_position = at + along.normalized() * 0.2 + Vector3(0, 0.03, 0)
		PushButton.fake_tips = [[at, at]]
		await t.get_tree().physics_frame
		if i % 6 == 0:
			awake = maxi(awake, _awake())
		if i % 72 == 71:
			times[0 if on else 2].append_array(_physics_us)
			times[1 if on else 3].append_array(_process_us)
	PushButton.fake_tips = []
	for i in 2:
		t.app.hands[i].position = HANDS_OUT[i]
	await t._frames(10)
	var result := {
		on_physics = _at(times[0], 0.25), on_process = _at(times[1], 0.25), off_physics = _at(times[2], 0.25), off_process = _at(times[3], 0.25), awake = awake,
	}
	print("WALK COST hands on the piano's keys, playing, 216 frames. Physics step: lower quarter %d us, median %d us, 95th %d us, most %d us. Rest of the frame: lower quarter %d us, median %d us, 95th %d us, most %d us." % [
		result.on_physics, _at(times[0], 0.5), _at(times[0], 0.95), _at(times[0], 1.0), result.on_process, _at(times[1], 0.5), _at(times[1], 0.95), _at(times[1], 1.0)])
	print("WALK COST hands 40 cm over the keys, 216 frames, turn about with those. Physics step: lower quarter %d us, median %d us, 95th %d us, most %d us. Rest of the frame: lower quarter %d us, median %d us, 95th %d us, most %d us. %d loose bodies awake at most. %d nodes more at the end." % [
		result.off_physics, _at(times[2], 0.5), _at(times[2], 0.95), _at(times[2], 1.0), result.off_process, _at(times[3], 0.5), _at(times[3], 0.95), _at(times[3], 1.0),
		awake, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - nodes_before])
	return result


# What the room view has on to be drawn with your feet at `feet`, facing `yaw`. With `eye_x`, your head
# is leant east or west to there (walls stop the body, not the head).
func _drawn(what: String, feet: Vector3, yaw: float, eye_x := INF) -> Dictionary:
	var player: Player = t.app.player
	player.spawn(feet, yaw)
	var head_was := player.head.position
	if eye_x != INF:
		player.head.position += player.global_basis.inverse() * Vector3(eye_x - player.head.global_position.x, 0, 0)
	await t._frames(4)
	view.settle()
	var result := {what = what, rooms = view.drawn.keys().filter(func(k: String) -> bool: return k.begins_with("room ")).size(), things = 0, triangles = 0}
	for n in view._shown.size():
		if view._shown[n] == 1:
			result.things += 1
			result.triangles += _triangles[n]
	print("WALK COST drawn %s (eye at %s): %d rooms, %d things, %d triangles, %d rooms awake." % [what, player.head.global_position, result.rooms, result.things, result.triangles, view.awake.size()])
	player.head.position = head_was
	await t._frames(3)   # the body comes back under the head before anything places it again
	return result


# What the frames since the arrays were cleared cost. `physics_quiet` and `process_quiet` are the lower
# quarter: what the checks compare.
func _cost(nodes_before: int, awake: int) -> Dictionary:
	return {
		physics_quiet = _at(_physics_us, 0.25), process_quiet = _at(_process_us, 0.25), awake = awake,
		physics = [_at(_physics_us, 0.5), _at(_physics_us, 0.95), _at(_physics_us, 1.0)],
		process = [_at(_process_us, 0.5), _at(_process_us, 0.95), _at(_process_us, 1.0)],
		nodes_made = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - nodes_before,
	}


func _line(c: Dictionary) -> String:
	return "Physics step: lower quarter %d us, median %d us, 95th %d us, most %d us. Rest of the frame: lower quarter %d us, median %d us, 95th %d us, most %d us. %d loose bodies awake at most. %d nodes more at the end." % [
		c.physics_quiet, c.physics[0], c.physics[1], c.physics[2], c.process_quiet, c.process[0], c.process[1], c.process[2], c.awake, c.nodes_made]


# How far apart two points are across the floor.
func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# How many loose bodies the physics is working on now: not fixed in place, and not asleep.
func _awake() -> int:
	var count := 0
	for b: RigidBody3D in _loose:
		if is_instance_valid(b) and not b.freeze and not b.sleeping:
			count += 1
	return count


func _at(of: PackedInt32Array, part: float) -> int:
	if of.is_empty():
		return 0
	var sorted := of.duplicate()
	sorted.sort()
	return sorted[mini(int(sorted.size() * part), sorted.size() - 1)]
