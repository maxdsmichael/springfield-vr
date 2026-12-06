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
