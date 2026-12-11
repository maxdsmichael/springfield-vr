# What the player's body and hands cost each physics step, measured on the desktop without a headset, to
# compare a change before and after. Run it with
#   godot --headless --xr-mode off --fixed-fps 72 --path godot -- --run-shot-script res://tests/hands_probe.gd
# It prints one line per walk (HANDS PROBE ...), in microseconds: the middle, the mean, the slowest tenth
# and the slowest step of:
#   body:  XR Tools' player body (priority -100), with anything it sets off (the hands' player_moved pass)
#   hands: the two hands you see moving to your real hands (priority -90)
#   step:  the whole physics step: every node's _physics_process and the physics itself
# The hands ride where walk-cost.gd holds them: out in front, a metre over the floor under you. Standing,
# the wrists turn a little, as real ones never stop doing; walking, they are held still.
extends Node

const HANDS_OUT := [Vector3(-0.2, 1.0, -0.35), Vector3(0.2, 1.0, -0.35)]

var app: Node
var _at := {}            # stamp -> usec, this step
var _rows: Array[PackedInt32Array] = []   # body, hands, step
var _measuring := false
var _head_motion := Callable()   # f(seconds) -> Transform3D of the head in your real room
var _hands_at: Array[Vector3] = []   # where each hand is held in your real room...
var _wrists := false                 # ...and whether its wrist is turning there
var _time := 0.0
var _far := 0            # shapes found more than 30 cm from their hand's middle
var _outside := 0        # shapes found further out than their hand's free-air test assumed
var _reach := 0.0        # the furthest any shape of a hand you see has been from its middle


class Stamp extends Node:
	var key: String
	var probe: Node

	func _physics_process(_dt: float) -> void:
		probe._stamp(key)


class Stick extends XRToolsMovementProvider:
	var push := Vector2.ZERO

	func physics_movement(_dt: float, body: XRToolsPlayerBody, _exclusive: bool) -> bool:
		body.ground_control_velocity = push
		return false


func run(a: Node) -> void:
	app = a
	for k: Array in [["start", -101], ["body", -95], ["hands", -89]]:
		var s := Stamp.new()
		s.key = k[0]
		s.probe = self
		s.process_physics_priority = k[1]
		add_child(s)
	get_tree().process_frame.connect(_on_frame)
	var body: XRToolsPlayerBody = app.player.body
	var stick := Stick.new()
	body._movement_providers.append(stick)
	var real_stick: Callable = app.player.stick
	app.player.stick = func() -> Vector2: return stick.push / maxf(app.player.walker.max_speed, 0.01)
	_hold_hands(HANDS_OUT, true)
	var view: RoomView = app.house.view
	var speed: float = app.player.walker.max_speed

	var f := FileAccess.open("res://generated/house.json", FileAccess.READ)
	var layout: Dictionary = JSON.parse_string(f.get_as_text()).get("layout", {}) if f else {}
	var crossings := 0
	var ticks := 0
	var tv: AABB = view.rooms["tv-room"]
	var mid := Vector3(tv.get_center().x, tv.position.y, tv.get_center().z)

	# Standing on open floor, turning your head from side to side and swaying: the body follows the head.
	if _want("open"):
		app.player.spawn(mid, 0.0)
		_head_motion = func(s: float) -> Transform3D:
			return Transform3D(Basis(Vector3.UP, 0.6 * sin(s * PI)), Vector3(0.03 * sin(s * 2.0), 1.6, 0.0))
		await _measure("open floor, turning your head", 360)

	# Hands pushed 10 cm into the TV room's north wall, the head swaying a little. They reach out to it
	# over a second from 40 cm short of it, so the hands you see come onto it and stop there.
	if _want("wall"):
		_head_motion = func(s: float) -> Transform3D:
			return Transform3D(Basis(Vector3.UP, 0.08 * sin(s * PI)), Vector3(0.02 * sin(s * 2.0), 1.6, 0.0))
		_hold_hands(HANDS_OUT, false)
		app.player.spawn(Vector3(mid.x, tv.position.y, tv.position.z + 0.75), 0.0)
		await _frames(20)
		for i in 73:
			_hold_hands(HANDS_OUT.map(func(at: Vector3) -> Vector3: return at + Vector3(0, 0, -0.5 * i / 72.0)), false)
			await get_tree().physics_frame
		_wrists = true
		await _measure("hands pressed on a wall", 360)
		_hold_hands(HANDS_OUT, false)
		_head_motion = func(_s: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))

	# The stick through every doorway the benchmark walks, 1.5 m before it to 1.5 m past it.
	if _want("doors"):
		for p: Dictionary in layout.get("portals", []):
			var lo := Vector3(p["box"][0][0], p["box"][0][1], p["box"][0][2])
			var box := AABB(lo, Vector3(p["box"][1][0], p["box"][1][1], p["box"][1][2]) - lo)
			var thin := 0 if box.size.x < box.size.z else 2
			if box.size.y < 0.5 or box.size[thin] > 0.6:
				continue
			var c := box.get_center()
			c.y = box.position.y
			var across := Vector3.ZERO
			across[thin] = 1.5
			app.player.spawn(c - across, atan2(-across.x, -across.z))
			await _frames(20)
			stick.push = Vector2(0, speed)
			_begin(crossings == 0)
			for i in 150:
				await get_tree().physics_frame
				if (body.global_position - (c - across)).dot(across) > 2.0 * across.length_squared():
					break
			stick.push = Vector2.ZERO
			_measuring = false
			crossings += 1
		_report("the stick through %d doorways" % crossings)

	# The stick up the front stairs to the upstairs hall, and back down.
	if _want("stairs"):
		app.player.spawn(Vector3(6.24, 0, 4.7), 0)
		await _frames(20)
		stick.push = Vector2(0, speed)
		_begin()
		for i in 700:
			await get_tree().physics_frame
			if body.global_position.z < 0.8:
				break
		_report("the stick up the front stairs")
		stick.push = Vector2(0, -speed)
		_begin()
		for i in 700:
			await get_tree().physics_frame
			if body.global_position.z > 4.6:
				break
		stick.push = Vector2.ZERO
		_report("and back down")

	# The benchmark's own walk up the stairs: the body is off and the view is carried along the path.
	if _want("bench"):
		body.enabled = false
		var up: Array[Vector3] = [Vector3(5.04, 1.65, 1.09), Vector3(5.5, 1.65, 4.2), Vector3(4.69, 4.34, 3.91), Vector3(6.24, 4.34, 1.36), Vector3(8.5, 4.34, 0.6)]
		_head_motion = Callable()
		_begin()
		ticks = 9 * 72
		for i in ticks:
			var along := float(i) / ticks * (up.size() - 1)
			var k := mini(int(along), up.size() - 2)
			var eye := up[k].lerp(up[k + 1], along - k)
			var look := up[k + 1] - up[k]
			look.y = 0.0
			app.player.global_transform = Transform3D(Basis(Vector3.UP, atan2(-look.x, -look.z)), eye - Vector3(0, 1.6, 0))
			await get_tree().physics_frame
		_report("the benchmark's stairs walk, body off")
		# And its doorway walks: the view carried through each at walking pace.
		crossings = 0
		for p: Dictionary in layout.get("portals", []):
			var lo := Vector3(p["box"][0][0], p["box"][0][1], p["box"][0][2])
			var box := AABB(lo, Vector3(p["box"][1][0], p["box"][1][1], p["box"][1][2]) - lo)
			var thin := 0 if box.size.x < box.size.z else 2
			if box.size.y < 0.5 or box.size[thin] > 0.6:
				continue
			var c := box.get_center()
			c.y = box.position.y
			var across := Vector3.ZERO
			across[thin] = 1.5
			var facing := Basis(Vector3.UP, atan2(-across.x, -across.z))
			app.player.global_transform = Transform3D(facing, c - across)
			await _frames(10)
			_begin(crossings == 0)
			ticks = int(3.0 / 1.3 * 72)
			for i in ticks:
				app.player.global_transform = Transform3D(facing, (c - across).lerp(c + across, float(i) / ticks))
				await get_tree().physics_frame
			_measuring = false
			crossings += 1
		_report("the benchmark's walks through %d doorways, body off" % crossings)
		body.enabled = true

	# Work done each frame outside the physics step, timed call by call: the fingers' shapes following the
	# fingers, finding the hand model, and the phone's cord redrawn as its handset moves.
	if _want("frame"):
		app.player.spawn(mid, 0.0)
		await _frames(20)
		var c: XRController3D = app.hands[1]
		var seen := Hands.collision_hand(c)
		var tips: Node = seen.get_meta("finger_tips")
		var calls := {"the fingers' shapes follow the fingers": func() -> void: seen._on_skeleton_updated(),
				"the fingertips' balls follow them": func() -> void: tips._follow(),
				"Hands.model": func() -> void: Hands.model(c),
				"the player's own physics step": func() -> void: app.player._physics_process(1.0 / 72.0)}
		for what: String in calls:
			var start := Time.get_ticks_usec()
			for i in 2000:
				calls[what].call()
			print("HANDS PROBE %s: %.2f us a call" % [what, (Time.get_ticks_usec() - start) / 2000.0])
		var cords: Array[Node] = app.house.find_children("*", "Cord", true, false)
		if not cords.is_empty():
			var cord: Node = cords[0]
			var handset: Node3D = cord._ends[1]
			var was := handset.global_position
			var start := Time.get_ticks_usec()
			for i in 200:
				handset.global_position = was + Vector3(0.001 * (i % 7), 0.002 * (i % 3), 0.0)
				cord._process(0.0)
			print("HANDS PROBE the phone's cord, its handset moving: %.1f us a frame" % ((Time.get_ticks_usec() - start) / 200.0))
			handset.global_position = was
			cord._process(0.0)

	body._movement_providers.erase(stick)
	stick.free()
	app.player.stick = real_stick
	app.player.spawn(app.house.spawn_at, app.house.spawn_yaw)
	print("HANDS PROBE the hands' shapes reached %.3f m from their middles, %d times beyond what the free-air test allowed" % [_reach, _outside])
	print("HANDS PROBE done")


# `-- --probe stairs,bench`: only those walks (open, wall, doors, stairs, bench, frame). All without it.
func _want(walk: String) -> bool:
	var args := OS.get_cmdline_user_args()
	return not "--probe" in args or walk in args[args.find("--probe") + 1].split(",")


func _measure(what: String, ticks: int) -> void:
	await _frames(20)
	_begin()
	await _frames(ticks)
	_report(what)


func _begin(fresh := true) -> void:
	if fresh:
		_rows = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	_at.clear()
	_measuring = true


func _report(what: String) -> void:
	_measuring = false
	var parts := []
	for r in 3:
		var row := _rows[r]
		var sorted := Array(row)
		sorted.sort()
		var total := 0
		for v in row:
			total += v
		var n := sorted.size()
		parts.append("%s %d/%d/%d/%d" % [["body", "hands", "step"][r], sorted[n / 2] if n else 0, total / maxi(n, 1), sorted[n * 9 / 10] if n else 0, sorted[-1] if n else 0])
	print("HANDS PROBE %s (%d steps): %s us (middle/mean/p90/max), far shapes %d" % [what, _rows[2].size(), ", ".join(parts), _far])
	_far = 0



func _stamp(key: String) -> void:
	_at[key] = Time.get_ticks_usec()
	if key != "start":
		return
	_time += 1.0 / Engine.physics_ticks_per_second
	if _head_motion.is_valid():
		app.player.head.transform = _head_motion.call(_time)
	if _wrists:
		for i in 2:
			var turn := Basis(Vector3.RIGHT, 0.2 * sin(TAU * 0.8 * _time + i)) * Basis(Vector3.UP, 0.15 * sin(PI * _time))
			app.hands[i].transform = Transform3D(turn, _hands_at[i])


func _hold_hands(at: Array, wrists: bool) -> void:
	_hands_at.assign(at)
	_wrists = wrists
	for i in 2:
		app.hands[i].transform = Transform3D(Basis.IDENTITY, _hands_at[i])


func _on_frame() -> void:
	if not _measuring or not _at.has("start") or not _at.has("hands"):
		return
	_rows[0].append(_at["body"] - _at["start"])
	_rows[1].append(_at["hands"] - _at["body"])
	_rows[2].append(Time.get_ticks_usec() - _at["start"])
	_at.clear()
	_measure_reach()


# After the step is timed, so it costs the step nothing. Every shape of a hand must lie within the
# reach its free-air test assumes (SeenHand._reach), or that test could miss something.
func _measure_reach() -> void:
	for c in app.hands:
		var seen := Hands.collision_hand(c)
		var reach: float = seen.get("_reach") if "_reach" in seen else INF
		for node in seen.get_children(true):
			var shape := node as CollisionShape3D
			if shape == null or shape.disabled:
				continue
			var extent := 0.0
			if shape.shape is BoxShape3D:
				extent = (shape.shape.size / 2.0).length()
			elif shape.shape is CapsuleShape3D:
				extent = shape.shape.height / 2.0
			elif shape.shape is SphereShape3D:
				extent = shape.shape.radius
			var d := shape.transform.origin.length() + extent
			_reach = maxf(_reach, d)
			if d > 0.3:
				_far += 1
			if d > reach:
				_outside += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
