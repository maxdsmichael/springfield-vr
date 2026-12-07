# Checks the Grabber with fake hands, without a headset. Run by tools/test_godot.py, or by hand:
#   godot --headless --xr-mode off --path godot res://tests/test_interact.tscn
# A fake hand is a bare controller node that the test moves; `squeezing` says which hands are shut.
extends Node3D

var failed := 0
var grabber: HandGrabber
var squeezing := {}
var events := []


func _ready() -> void:
	grabber = HandGrabber.new()
	grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return squeezing.get(c, false)
	add_child(grabber)
	var left := _hand()
	var right := _hand()
	var near := _thing("near", Vector3(0, 1, 0))
	var far := _thing("far", Vector3(0.06, 1, 0))

	_squeeze(left, Vector3(2, 1, 0), true)
	check("a squeeze in mid-air takes nothing", near.holder == null and far.holder == null)
	_squeeze(left, Vector3(0, 1, 0.08), true, 1.0)   # the fingertip is 8 cm ahead of the palm, so it is on "near"
	check("a hand shut for a second doesn't grab what it moves into", near.holder == null)
	_squeeze(left, Vector3(2, 1, 0), false)
	_squeeze(left, Vector3(2, 1, 0), true)
	_squeeze(left, Vector3(0, 1, 0.08), true, 0.1)
	check("squeezing a moment early still takes, and the nearer of two things", near.holder == left and far.holder == null)
	check("taken is sent", events == ["near taken"])

	_squeeze(right, Vector3(0, 1, 0.08), true)
	check("a held thing can't be taken by the other hand, which takes the next nearest", near.holder == left and far.holder == right)
	_squeeze(right, Vector3(0, 1, 0.08), false)
	check("letting go frees it", far.holder == null and events.back() == "far released")

	_squeeze(left, Vector3(2, 1, 0), true)
	check("a held thing stays held however far the hand goes", near.holder == left)
	_squeeze(left, Vector3(2, 1, 0), false)
	near.enabled = false
	_squeeze(left, Vector3(0, 1, 0.08), true)
	check("a switched-off thing is passed over", near.holder == null and far.holder == left)

	far.free()   # removed while held: the hand is simply empty again
	_squeeze(left, Vector3(0, 1, 0.08), true)
	check("a removed thing leaves the hand empty", not grabber.holding.has(left))

	left_hand = left
	_squeeze(left, Vector3(2, 1, 0), false)
	await _hinge_checks(0.0)
	await _hinge_checks(PI / 2)   # the same door on a prop turned a quarter: nothing may depend on which way it faces

	await _carried_checks()
	await _cloth_checks()
	await _button_checks()
	_grip_checks()
	_knob_checks()

	var hung := Cord.coil(Vector3.ZERO, Vector3(0.5, 0, 0), 0.6, 60)
	check("a slack cord runs from one end to the other and hangs between", hung[0].is_zero_approx() and hung[60].is_equal_approx(Vector3(0.5, 0, 0)) and hung[30].y < -0.05)
	hung = Cord.coil(Vector3.ZERO, Vector3(0.5, 0, 0), 0.1, 60)
	check("stretched, it still sags a little", hung[30].y < -0.01 and hung[30].y > -0.1)
	for file in DirAccess.get_files_at("res://sounds"):   # a recording that will not load is silent, so nobody would notice
		if file.get_extension() in ["ogg", "wav"]:
			check("the sound %s loads" % file, Sounds.stream(file.get_basename()) != null)
	check("running water is a recording that loops", Sounds.stream("water_run") is AudioStreamOggVorbis)
	print("INTERACT %s" % ("ok" if failed == 0 else "%d FAILED" % failed))
	get_tree().quit(1 if failed else 0)


# A door 40 cm wide hinged on its left edge, swinging 0 to 110 degrees, on a prop turned by `turn`.
func _hinge_checks(turn: float) -> void:
	var prop := Node3D.new()
	add_child(prop)
	prop.global_transform = Transform3D(Basis(Vector3.UP, turn), Vector3(5, 1, 5))
	var door := MeshInstance3D.new()
	door.mesh = BoxMesh.new()
	door.mesh.size = Vector3(0.4, 0.6, 0.02)
	prop.add_child(door)
	var hinge := Hinge.new()
	door.add_child(hinge)
	hinge.build(Vector3(-0.2, -0.3, 0), Vector3(-0.2, 0.3, 0), [0, 110], self)
	var heard := []
	hinge.opened.connect(func(): heard.append("opened"))
	hinge.shut.connect(func(): heard.append("shut"))
	var pivot := prop.global_transform * Vector3(-0.2, 0, 0)
	# Where a hand holding the door's free edge is, with the door open by `degrees`.
	var at := func(degrees: float) -> Vector3:
		return pivot + prop.global_basis * Basis(Vector3.UP, deg_to_rad(degrees)) * Vector3(0.38, 0, 0.05)
	var label := " (prop turned %d)" % roundi(rad_to_deg(turn))

	await _hold(at.call(0), true, 2)
	check("a hand takes a latched door" + label, hinge.holder == left_hand)
	await _hold(at.call(60), true, 40)
	check("the door follows the hand to 60 degrees, is at %.0f" % rad_to_deg(hinge.angle()) + label, absf(rad_to_deg(hinge.angle()) - 60) < 4)
	check("the part you see moved with it" + label, door.global_position.distance_to(pivot + prop.global_basis * Basis(Vector3.UP, hinge.angle()) * Vector3(0.2, 0, 0)) < 0.02)
	await _hold(at.call(170), true, 40)
	check("it stops fully open, is at %.0f" % rad_to_deg(hinge.angle()) + label, rad_to_deg(hinge.angle()) < 113 and rad_to_deg(hinge.angle()) > 100)
	await _hold(at.call(45), true, 40)
	await _hold(at.call(45), false, 30)
	check("let go, it stays where it was left, is at %.0f" % rad_to_deg(hinge.angle()) + label, absf(rad_to_deg(hinge.angle()) - 45) < 5)

	# Something thrown at the open door swings it. Joints must not let it go past shut either.
	var ball := RigidBody3D.new()
	ball.collision_layer = Layers.ITEMS
	ball.collision_mask = Layers.MOVING
	ball.gravity_scale = 0.0
	ball.mass = 1.0
	ball.continuous_cd = true
	var round_shape := CollisionShape3D.new()
	round_shape.shape = SphereShape3D.new()
	round_shape.shape.radius = 0.05
	ball.add_child(round_shape)
	add_child(ball)
	var before := hinge.angle()
	var target: Vector3 = at.call(rad_to_deg(before))
	var push: Vector3 = prop.global_basis * Basis(Vector3.UP, before) * Vector3(0, 0, 1)   # from the front, shutting it
	ball.global_position = target - push * 0.4
	ball.linear_velocity = push * 4.0
	await _frames(40)
	check("a thrown thing swings the door, from %.0f to %.0f" % [rad_to_deg(before), rad_to_deg(hinge.angle())] + label, hinge.angle() < before - deg_to_rad(5))
	check("and it never goes past shut" + label, hinge.angle() > deg_to_rad(-2))
	ball.queue_free()

	await _hold(at.call(rad_to_deg(hinge.angle())), true, 3)
	await _hold(at.call(3), true, 40)
	await _hold(at.call(3), false, 60)
	check("let go nearly shut, it closes and latches, is at %.1f" % rad_to_deg(hinge.angle()) + label, absf(hinge.angle()) < 0.001 and hinge.body.freeze)
	# The thrown thing may have slammed it shut already, so "shut" can come more than once.
	check("opened was sent first and shut last: %s" % [heard] + label, heard.count("opened") == 1 and heard[0] == "opened" and heard.back() == "shut")
	hinge.set_angle(1.0)
	get_tree().call_group(Holdable.GROUP, "tidy")
	check("tidying shuts it" + label, absf(hinge.angle()) < 0.001)
	prop.queue_free()


# A cube to carry, a wall to stop it, a second cube to knock loose, and a fixed prop that hears a hit.
func _carried_checks() -> void:
	var origin := Vector3(-5, 1, -5)
	var cube := _loose_cube(origin)
	var thing: Carried = cube.get_meta("holdable")
	var wall := _fixed_box(origin + Vector3(0.5, 0, 0), Vector3(0.1, 2, 2), Layers.HAND_WORLD)
	await _frames(20)
	check("a loose thing stays put until touched, though nothing is under it", cube.global_position.distance_to(origin) < 0.001)

	await _hold(origin, true, 2)
	check("a hand takes it", thing.holder == left_hand)
	await _hold(origin + Vector3(0, 0.3, -0.3), true, 30)
	check("it is carried to where the hand goes", cube.global_position.distance_to(origin + Vector3(0, 0.3, -0.3)) < 0.03)
	for i in 20:   # the hand goes on, 3 cm a frame, until it is 20 cm through the wall
		await _hold(origin + Vector3(0.03 * (i + 1), 0.3, -0.3), true, 1)
	await _frames(20)
	check("a wall stops it, at x %.2f" % (cube.global_position.x - origin.x), cube.global_position.x - origin.x < 0.42)
	await _hold(origin + Vector3(0, 0.3, -0.3), true, 30)

	# Thrown at a second cube, which is still frozen, and at a fixed prop behind that.
	var second := _loose_cube(origin + Vector3(0, 0.25, -1.2))
	var heard := []
	(second.get_meta("holdable") as Carried).hit.connect(func(_by, _at, how_fast: float): heard.append(how_fast))
	for i in 8:   # the hand sweeps toward it, 6 cm a frame (about 4 metres a second), and lets go
		await _hold(origin + Vector3(0, 0.3, -0.3 - 0.06 * i), true, 1)
	await _hold(origin + Vector3(0, 0.3, -0.8), false, 40)
	check("let go while moving, it flies on and falls", cube.global_position.y < origin.y + 0.25 and cube.global_position.z < origin.z - 0.75)
	check("what it struck was told: %s" % [heard], heard.size() >= 1 and heard[0] > 1.0)
	check("and was knocked loose", not second.freeze and second.global_position.distance_to(origin + Vector3(0, 0.25, -1.2)) > 0.02)

	var listener := HitListener.new()
	var prop := Node3D.new()
	add_child(prop)
	prop.set_meta("behaviour", listener)
	var part := Node3D.new()   # a part passes a hit up to its prop
	prop.add_child(part)
	wall.set_meta("prop", part)
	Holdable.strike(wall, cube, Vector3.ZERO, 3.0)
	check("a fixed prop's behaviour hears a hit on one of its parts", listener.hits == [3.0])

	get_tree().call_group(Holdable.GROUP, "tidy")
	await _frames(3)
	check("tidying puts it back", cube.global_position.distance_to(origin) < 0.001 and cube.freeze)
	listener.free()


# A curtain 0.5 m wide and 1.2 m long, facing +z, with a wall 10 cm behind it.
# The hand you see takes hold of a small thing from outside it.
func _grip_checks() -> void:
	var cup := _loose_cube(Vector3(8, 1, 0))   # a 10 cm cube
	var carried: Carried = cup.get_meta("holdable")
	var hand := Transform3D(Basis.IDENTITY, Vector3(8.03, 1, 0) - Hands.GRIP)   # its palm is 2 cm inside the cube's east face
	var placed := carried.grip_at(hand)
	var palm := placed * Hands.GRIP - cup.global_position
	check("a hand reaching into a cup holds it from outside (palm %.3f m from its middle)" % palm.length(),
			maxf(absf(palm.x), maxf(absf(palm.y), absf(palm.z))) > 0.049 and placed.origin.distance_to(hand.origin) < 0.08)
	var off := Transform3D(Basis.IDENTITY, Vector3(8.09, 1.02, 0) - Hands.GRIP)   # 4 cm off that face: held back by a shelf
	check("a hand a little off it is put on it", (carried.grip_at(off) * Hands.GRIP).is_equal_approx(Vector3(8.05, 1.02, 0)))
	var far := Transform3D(Basis.IDENTITY, Vector3(8.3, 1, 0))
	check("a hand not in it is left where it is", carried.grip_at(far) == far)
	cup.free()


func _go_to(thing: Node3D, to: Vector3, frames: int) -> void:
	var from := thing.global_position
	for i in frames:
		thing.global_position = from.lerp(to, float(i + 1) / frames)
		await _frames(1)


func _cloth_checks() -> void:
	var origin := Vector3(10, 2, 10)
	var pattern := MeshInstance3D.new()
	pattern.mesh = BoxMesh.new()
	pattern.mesh.size = Vector3(0.5, 1.2, 0.08)   # the cloth hangs 5 cm in front of its back (Cloth.HANGS_OFF), and may go back that far
	add_child(pattern)
	pattern.global_position = origin + Vector3(0, 0, -0.04)
	var cloth := Cloth.make(pattern, "curtain")
	await _frames(72)
	var hem := func() -> Vector3: return cloth.soft.get_point_transform(cloth._foot)
	var rest: Vector3 = hem.call()
	check("a curtain hangs still (hem %.3f m from straight down)" % cloth.out_of_place(), cloth.out_of_place() < 0.05)

	# A hand comes at it from the front, at knee height, and pushes it back. It is the balls a hand you
	# see carries (Hands.add_pusher), on a stand-in for that hand.
	var palm := Node3D.new()
	add_child(palm)
	Hands.add_pusher(palm)
	var low := origin + Vector3(0, -0.5, 0) - Hands.FINGERS
	var hung := []
	for i in cloth._columns * cloth._rows:
		hung.append(cloth.soft.get_point_transform(i))
	var moved := func() -> Array:   # how far back the point furthest back has gone, and how far forward the one furthest forward
		var back := 0.0
		var forward := 0.0
		for i in hung.size():
			var by: float = cloth.soft.get_point_transform(i).z - hung[i].z
			back = minf(back, by)
			forward = maxf(forward, by)
		return [back, forward]
	var through := func() -> int:   # points of the cloth in front of the fingers' ball, where that ball is
		var ball := palm.global_position + Hands.FINGERS
		var count := 0
		for i in hung.size():
			var at: Vector3 = cloth.soft.get_point_transform(i)
			if at.z > ball.z and Vector2(at.x - ball.x, at.y - ball.y).length() < 0.04:
				count += 1
		return count
	for i in 22:   # 1 cm a frame, from 20 cm in front to 2 cm behind where the cloth hangs: as far as a hand on a wall gets
		palm.global_position = low + Vector3(0, 0, 0.2 - 0.01 * (i + 1))
		await _frames(1)
	await _frames(20)
	var pressed: Array = moved.call()
	check("a hand pressed on a curtain pushes it back to what it hangs in front of (%.3f m)" % pressed[0], pressed[0] < -0.02 and pressed[0] > -0.06)
	check("and the cloth stays behind the hand (%d points in front of it)" % through.call(), through.call() == 0)
	# A fast hand, 6 cm a frame, takes it along just the same.
	palm.global_position = low + Vector3(0, 0, 0.34)
	await _frames(60)
	for i in 6:
		palm.global_position = low + Vector3(0, 0, 0.34 - 0.06 * (i + 1))
		await _frames(1)
	await _frames(20)
	check("a fast hand does not go through it either (%d points in front of it)" % through.call(), through.call() == 0 and moved.call()[0] < -0.02)
	# Out through the window behind it, the hand leaves the curtain hanging where it was.
	for i in 20:
		palm.global_position = low + Vector3(0, 0, -0.02 - 0.01 * (i + 1))
		await _frames(1)
	await _frames(144)
	pressed = moved.call()
	check("a hand gone through the wall behind it leaves the curtain there (%.3f m back, %.3f m forward)" % pressed, pressed[0] > -0.07 and pressed[1] < 0.08)
	# And back in through it, the hand comes out in front of the curtain: there is no room behind one for a hand.
	for i in 40:
		palm.global_position = low + Vector3(0, 0, -0.22 + 0.01 * (i + 1))
		await _frames(1)
	await _frames(40)
	pressed = moved.call()
	check("a hand come back in through the wall does not whip the curtain out (%.3f m forward)" % pressed[1], pressed[1] < 0.08)
	palm.queue_free()
	var swing := []
	var furthest_back := 0.0
	for i in 72 * 3:
		await _frames(1)
		swing.append(hem.call().distance_to(rest))
		for point in cloth._columns * cloth._rows:
			furthest_back = minf(furthest_back, cloth.soft.get_point_transform(point).z - origin.z)
	check("swinging back, no point goes through what it hangs in front of (%.2f m)" % furthest_back, furthest_back > -0.10)
	var late: float = swing.slice(72 * 2).max() - swing.slice(72 * 2).min()   # it may come to rest a little creased: what counts is that it has stopped
	print("CLOTH hem from rest after 0.5 s %.3f, 1 s %.3f, 2 s %.3f; it moves %.3f in the third second" % [swing[36], swing[72], swing[143], late])
	check("let go, it is still again within two seconds (moves %.3f m after)" % late, late < 0.01)
	cloth.soft.queue_free()
	pattern.queue_free()

	# A curtain on a thin pattern, as the house has them. A hand laid on it and swept along the wall
	# takes the curtain with it, as a hand rubbing cloth does.
	var thin := MeshInstance3D.new()
	thin.mesh = BoxMesh.new()
	thin.mesh.size = Vector3(0.5, 1.2, 0.02)
	add_child(thin)
	thin.global_position = origin + Vector3(3, 0, -0.01)
	cloth = Cloth.make(thin, "curtain")
	await _frames(144)
	var edge := (cloth._rows - 1) * cloth._columns   # the corner of the hem on the side the hand comes from
	var edge_was := cloth.soft.get_point_transform(edge)
	palm = Node3D.new()
	add_child(palm)
	palm.global_transform = Transform3D(Basis(Vector3.UP, -PI / 2.0), edge_was + Vector3(-0.3, 0.1, 0.5))   # its fingers point along the wall
	Hands.add_pusher(palm)
	await _go_to(palm, edge_was + Vector3(-0.3, 0.3, 0.02), 40)   # down onto the wall beside the curtain: 2 cm off the cloth
	await _go_to(palm, edge_was + Vector3(0.1, 0.3, 0.02), 40)    # and along it
	await _frames(10)
	var out := 0.0
	for i in cloth._columns * cloth._rows:
		out = maxf(out, cloth.soft.get_point_transform(i).z - origin.z)
	check("a hand run along the wall into a curtain gathers it, in folds by the wall (%.3f m out)" % out, out < 0.12)
	await _go_to(palm, edge_was + Vector3(0.1, 0.3, 0.6), 20)   # and away
	await _frames(144)
	var aside := cloth.soft.get_point_transform(edge).x - edge_was.x
	check("and takes it along: left there, its edge stays aside (%.2f m), its rings gathered (%.2f m)" % [aside, cloth._rings[0]], aside > 0.1 and cloth._rings[0] > 0.1)
	palm.queue_free()
	cloth.soft.queue_free()
	thin.queue_free()


# A knob facing +x, twisted by rolling the hand about that axis.
# A button on the front of a prop turned a third of a turn, pushed in along the prop's own -z.
func _button_checks() -> void:
	var prop := Node3D.new()
	prop.position = Vector3(5, 1, 0)
	prop.rotation.y = TAU / 3
	add_child(prop)
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	(part.mesh as BoxMesh).size = Vector3.ONE * 0.04
	prop.add_child(part)
	var button := PushButton.new()
	part.add_child(button)
	button.build(Vector3(0, 0, -1))
	var clicks := [0, 0]
	button.pressed.connect(func(_hand): clicks[0] += 1)
	button.let_up.connect(func(): clicks[1] += 1)
	var out := prop.global_basis.z          # the way out of the button, in the world
	var face := prop.global_position + out * 0.02
	var tip := func(at: Vector3) -> void:
		PushButton.fake_tips = [[at, at]]
		await _frames(3)

	await tip.call(face + out * 0.05)
	check("a finger near a button doesn't move it", clicks[0] == 0 and is_zero_approx(button.depth))
	await tip.call(face + out * 0.001)
	check("a finger brushing a button moves it a little and doesn't click", clicks[0] == 0 and button.depth > 0.001 and button.depth < 0.008)
	await tip.call(face - out * 0.02)
	check("pushed home, it clicks once and stops at the end of its travel", clicks[0] == 1 and is_equal_approx(button.depth, button.travel))
	check("the part itself went in", part.global_position.distance_to(prop.global_position - out * button.travel) < 0.0005)
	await tip.call(face - out * 0.002)
	await tip.call(face - out * 0.02)
	check("half let out and pushed again, it doesn't click twice", clicks[0] == 1 and clicks[1] == 0)
	await tip.call(face + out * 0.05)
	check("let out, it comes back and says so", clicks[1] == 1 and is_zero_approx(button.depth))
	await tip.call(face - out * 0.02)
	check("and can be clicked again", clicks[0] == 2)
	await tip.call(face - out * 0.02 + Vector3.UP * 0.05)
	check("a finger beside it does nothing", is_zero_approx(button.depth))
	await tip.call(face - out * 0.2)
	check("nor does a hand reaching through from behind", is_zero_approx(button.depth))
	button.stays = true
	await tip.call(face + out * 0.05)
	check("a button told to stay in, stays in", button.depth > button.travel * 0.8)
	PushButton.fake_tips = []
	prop.free()


func _knob_checks() -> void:
	var at := Vector3(9, 1, 9)
	var part := Node3D.new()
	add_child(part)
	part.global_position = at
	var knob := Knob.new()
	part.add_child(knob)
	var clicks := []
	knob.turned.connect(func(steps: int): clicks.append(steps))
	var roll := func(degrees: float) -> void:
		left_hand.global_basis = Basis(Vector3.RIGHT, deg_to_rad(degrees))
		grabber._process(0.0)
		knob._process(0.0)
	_squeeze(left_hand, at, true)
	check("a hand takes a knob", knob.holder == left_hand)
	roll.call(10)
	check("a small twist strains it without a click", clicks == [] and absf(part.rotation.x - deg_to_rad(3.5)) < 0.01)
	roll.call(25)
	check("a full twist clicks it one position on", clicks == [1] and absf(part.rotation.x - deg_to_rad(30)) < 0.01)
	roll.call(35)
	check("the next click needs a fresh twist", clicks == [1])
	roll.call(0)
	check("twisting back clicks it back", clicks == [1, -1] and absf(part.rotation.x) < 0.01)
	roll.call(10)
	_squeeze(left_hand, at, false)
	check("let go early, it springs back", absf(part.rotation.x) < 0.01)
	knob.high = deg_to_rad(90)   # a tap: between two stops it turns with the hand, half as far again
	knob.low = 0.0
	left_hand.global_basis = Basis.IDENTITY
	_squeeze(left_hand, at, true)
	roll.call(-25)
	check("a knob at its stop stays", clicks == [1, -1] and knob.angle == 0.0)
	roll.call(20)
	check("between its stops a knob turns with the hand", absf(knob.angle - deg_to_rad(30)) < 0.01 and clicks.back() == 1)
	roll.call(80)
	check("it turns as far as its other stop and no further", is_equal_approx(knob.angle, knob.high))
	roll.call(40)
	check("and back the way it came", absf(knob.angle - deg_to_rad(60)) < 0.01 and clicks.back() == -1)
	_squeeze(left_hand, at, false)
	check("it stays where it is left", absf(part.rotation.x - deg_to_rad(60)) < 0.01)
	left_hand.global_basis = Basis.IDENTITY
	part.queue_free()

	# An upright tap handle, taken with a level hand. The hand's own up is along the handle's axis,
	# so only the turn of the whole hand can say how far it has turned.
	var handle := Node3D.new()
	add_child(handle)
	handle.global_position = at + Vector3(0, 0, 1)   # clear of the knob above, which is still there this frame
	var tap := Knob.new()
	tap.axis = Vector3.UP
	tap.low = 0.0
	tap.high = deg_to_rad(90)
	handle.add_child(tap)
	_squeeze(left_hand, handle.global_position, true)
	check("a hand takes the handle", tap.holder == left_hand)
	for degrees in [40, 0]:
		left_hand.global_basis = Basis(Vector3.UP, deg_to_rad(degrees))
		tap._process(0.0)
		check("an upright handle under a level hand turns to %d" % (degrees * 1.5), absf(tap.angle - deg_to_rad(degrees * 1.5)) < 0.01)
	_squeeze(left_hand, handle.global_position, false)
	left_hand.global_basis = Basis.IDENTITY
	handle.queue_free()


class HitListener extends Node:
	var hits := []
	func hit(_by: Node3D, _at: Vector3, how_fast: float) -> void:
		hits.append(how_fast)


func _loose_cube(at: Vector3) -> RigidBody3D:
	var b := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3.ONE * 0.1
	b.add_child(shape)
	add_child(b)
	b.global_position = at
	var carried := Carried.new()
	carried.box = AABB(Vector3.ONE * -0.05, Vector3.ONE * 0.1)
	b.add_child(carried)
	return b


func _fixed_box(at: Vector3, size: Vector3, layer: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	b.add_child(shape)
	add_child(b)
	b.global_position = at
	return b


var left_hand: XRController3D


# The left hand goes to `at`, shut or open, and stays there for some physics frames.
func _hold(at: Vector3, on: bool, frames: int) -> void:
	_squeeze(left_hand, at, on)
	await _frames(frames)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func check(what: String, ok: bool) -> void:
	if not ok:
		failed += 1
		print("FAILED: ", what)


func _hand() -> XRController3D:
	var c := XRController3D.new()
	add_child(c)
	grabber.hands.append(c)
	return c


# A 2 cm cube with a Holdable on it.
func _thing(thing_name: String, at: Vector3) -> Holdable:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = Vector3.ONE * 0.02
	add_child(mesh)
	mesh.global_position = at
	var thing := Holdable.new()
	mesh.add_child(thing)
	thing.taken.connect(func(_hand): events.append(thing_name + " taken"))
	thing.released.connect(func(_hand): events.append(thing_name + " released"))
	return thing


# One frame, `dt` seconds after the last: the hand is at `at`, shut or open.
func _squeeze(c: XRController3D, at: Vector3, on: bool, dt := 0.0) -> void:
	c.global_position = at
	squeezing[c] = on
	grabber._process(dt)
