# Checks the Grabber with fake hands, without a headset. Run by tools/test_godot.py, or by hand:
#   godot --headless --xr-mode off --path godot res://tests/test_interact.tscn
# A fake hand is a bare controller node that the test moves; `squeezing` says which hands are shut.
extends Node3D

const Turner := preload("res://lib/interact/turner.gd")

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
	right_hand = right
	_squeeze(left, Vector3(2, 1, 0), false)
	await _hinge_checks(0.0)
	await _hinge_checks(PI / 2)   # the same door on a prop turned a quarter: nothing may depend on which way it faces

	await _carried_checks()
	await _landing_checks()
	await _cloth_checks()
	await _button_checks()
	await _press_rule_checks()
	await _remote_checks()
	await _lamp_checks()
	await _seat_checks()
	await _wrap_checks()
	await _point_checks()
	await _door_checks()
	await _slide_checks(0.0)
	await _slide_checks(PI / 2)   # on a turned prop too
	await _spin_checks(0.0)
	await _spin_checks(PI / 2)   # stood on its edge, facing sideways
	_grip_checks()
	await _latch_and_trigger_hold_checks()
	_knob_checks()
	await _ride_checks()
	_turner_checks()
	await _cargo_checks()
	await _rumpus_prop_checks()
	await _pour_checks()
	await _water_accounting_and_flow_checks()

	var hung := Cord.coil(Vector3.ZERO, Vector3(0.5, 0, 0), 0.6, 60)
	check("a slack cord runs from one end to the other and hangs between", hung[0].is_zero_approx() and hung[60].is_equal_approx(Vector3(0.5, 0, 0)) and hung[30].y < -0.05)
	hung = Cord.coil(Vector3.ZERO, Vector3(0.5, 0, 0), 0.1, 60)
	check("stretched, it still sags a little", hung[30].y < -0.01 and hung[30].y > -0.1)
	for file in DirAccess.get_files_at("res://sounds"):   # a recording that will not load is silent, so nobody would notice
		if file.get_extension() in ["ogg", "wav"]:
			check("the sound %s loads" % file, Sounds.stream(file.get_basename()) != null)
	check("running water is a recording that loops", Sounds.stream("water_run") is AudioStreamOggVorbis)
	var e4 := Sounds.note("piano_c4", Vector3.ZERO, 4)
	var c5 := Sounds.note("note_music_box", Vector3.ZERO, -12)
	check("one piano note plays as another: four semitones up (pitch %.3f)" % (e4.pitch_scale if e4 else 0.0), e4 != null and e4.playing and absf(e4.pitch_scale - 1.26) < 0.001)
	check("and the music box an octave down", c5 != null and is_equal_approx(c5.pitch_scale, 0.5))
	check("a note with no sound is silent, not an error", Sounds.note("no_such_note", Vector3.ZERO, 2) == null)
	var metal := Sounds.takes("land_sheet_metal")
	check("a saucepan uses the three lid recordings and skips the large sheet",
			metal.size() == 4 and Sounds.takes("pan_clang") == metal.slice(0, 3))
	for take: AudioStream in Sounds.takes("pan_clang"):
		check("the saucepan clip ends before the recorded lid bounces", take.get_length() < .32)
	# A sound with takes (door_latch, door_latch_take2, ...): each play picks one, and over many plays all are heard.
	var latches := Sounds.takes("door_latch")
	var heard := {}
	for i in 60:
		var latch := Sounds.play("door_latch", Vector3.ZERO, -80.0)
		if latch:
			heard[latch.stream.resource_path] = true
			latch.stop()
			latch.queue_free()
	check("a door's latch has several takes (%d), and playing it picks among them (%d heard)" % [latches.size(), heard.size()],
		latches.size() >= 2 and heard.size() == latches.size() and Sounds.stream("door_latch") == latches[0])
	check("a sound with one take has just that one", Sounds.takes("knob_click").size() == 1 and Sounds.takes("no_such_sound").is_empty())
	# The last water fixtures and notes can still be sounding. Give the
	# mixer time to retire their playbacks before the audio server quits.
	for player in find_children("*", "AudioStreamPlayer3D", true, false):
		player.stop()
	await get_tree().create_timer(0.6).timeout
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
	var cues := []                        # [what it said, degrees it stood at]
	hinge.lead = 0.05
	hinge.unlatched.connect(func(): cues.append(["unlatched", rad_to_deg(hinge.angle())]))
	hinge.shutting.connect(func(): cues.append(["shutting", rad_to_deg(hinge.angle())]))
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
	# Let go it closes at 1.5 radians a second: that is 4.3 degrees in its lead of 0.05 s.
	check("it said when it left its latch, and before it was home: %s" % [cues] + label, cues[0][0] == "unlatched"
			and cues.back()[0] == "shutting" and absf(cues.back()[1] - 3.4) < 1.6 and cues.size() == 2 * heard.count("shut"))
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
	# The hand goes on until it is 50 cm past the wall's far side, much further behind than LEFT_BEHIND.
	# It used to jump to the hand, through the wall (a mop down the basement stairs).
	for i in 15:
		await _hold(origin + Vector3(0.6 + 0.03 * (i + 1), 0.3, -0.3), true, 1)
	await _frames(20)
	check("the hand 50 cm through the wall, it stays on this side, still held (x %.2f)" % (cube.global_position.x - origin.x),
		cube.global_position.x - origin.x < 0.42 and thing.holder == left_hand)
	await _hold(origin + Vector3(0, 0.3, -0.3), true, 30)
	check("drawn back, it comes with the hand again", cube.global_position.distance_to(origin + Vector3(0, 0.3, -0.3)) < 0.03)
	for i in 45:   # through the wall again and on, until the hand is more than LETS_GO from where it holds it
		await _hold(origin + Vector3(0.03 * (i + 1), 0.3, -0.3), true, 1)
	await _frames(5)
	check("further on, the wall has it: the hand lets go, and it falls on this side (x %.2f)" % (cube.global_position.x - origin.x),
		thing.holder == null and cube.global_position.x - origin.x < 0.42)
	await _hold(origin + Vector3(0, 0.3, -0.3), false, 2)
	thing.tidy()
	await _hold(origin, true, 2)
	await _hold(origin + Vector3(0, 0.3, -0.3), true, 30)
	# Moved by the house rather than by the hand (sat down, sent back to the start), it comes along, walls or none.
	Player.moved_at = Engine.get_physics_frames()
	await _hold(origin + Vector3(1.05, 0.3, -0.3), true, 3)
	check("moved by the house (Player.moved_at), it comes along through the wall (x %.2f)" % (cube.global_position.x - origin.x),
		cube.global_position.x - origin.x > 0.95 and thing.holder == left_hand)
	Player.moved_at = Engine.get_physics_frames()
	await _hold(origin + Vector3(0, 0.3, -0.3), true, 30)
	check("and back", cube.global_position.distance_to(origin + Vector3(0, 0.3, -0.3)) < 0.03)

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

	# Pushed into another loose thing that is wedged fast for a moment and then comes free (a broom pulled
	# out of a closet past the mop in front of it): the held thing shoves it no faster than the hand moves.
	# Held back while the hand went on, it used to chase the hand at up to 12 m/s and fling the other.
	var pushed_at := Vector3(-5, 1, -9)
	var under := _fixed_box(pushed_at + Vector3(0, -0.1, -0.3), Vector3(0.6, 0.1, 1.2), Layers.HAND_WORLD)   # a floor under both
	var pusher := _loose_cube(pushed_at)
	var wedged := _loose_cube(pushed_at + Vector3(0, 0, -0.12))
	await _hold(pushed_at + Vector3(0, 0.5, 0), false, 2)
	await _hold(pushed_at, true, 2)
	check("a hand takes the cube that will push", (pusher.get_meta("holdable") as Carried).holder == left_hand)
	var fastest := 0.0
	for i in 24:   # the hand goes on toward the other, 2 cm a frame (about 1.4 metres a second)
		wedged.freeze = i < 8   # wedged fast for the first frames, as the mop was, then free
		await _hold(pushed_at + Vector3(0, 0, -0.02 * (i + 1)), true, 1)
		fastest = maxf(fastest, wedged.linear_velocity.length())
	await _hold(pushed_at + Vector3(0, 0, -0.48), false, 2)
	check("a held thing pushes a loose one no faster than the hand moves (%.1f m/s at most)" % fastest, fastest < 2.5 and not wedged.freeze)
	pusher.free()
	wedged.free()
	under.free()

	# A heavy bench (11 kg, 80 cm wide): lags behind one fast hand, takes a second hand on the other end
	# to share the weight and tilt between both hands, and promotes the second hand cleanly if the first lets go.
	var bench_pos := Vector3(-8, 1, -5)
	var bench := RigidBody3D.new()
	bench.mass = 11.0
	var bench_shape := CollisionShape3D.new()
	bench_shape.shape = BoxShape3D.new()
	(bench_shape.shape as BoxShape3D).size = Vector3(0.8, 0.45, 0.35)
	bench.add_child(bench_shape)
	add_child(bench)
	bench.global_position = bench_pos
	var bench_c := Carried.new()
	bench_c.box = AABB(Vector3(-0.4, -0.225, -0.175), Vector3(0.8, 0.45, 0.35))
	bench.add_child(bench_c)
	await _frames(2)

	var left_end := bench_pos + Vector3(-0.36, 0, 0)
	var right_end := bench_pos + Vector3(0.36, 0, 0)
	_squeeze(left_hand, left_end, true, 0.02)
	await _frames(2)
	check("one hand takes one end of a heavy bench", bench_c.holder == left_hand and bench_c.second_holder == null)
	_squeeze(left_hand, left_end + Vector3(0, 0.38, 0), true, 0.02)
	await _frames(8)
	var one_hand_gain := bench.global_position.y - bench_pos.y
	var one_hand_lag := (bench_pos.y + 0.38) - bench.global_position.y
	check("an 11 kg bench visibly lags behind one fast hand without snapping (gain %.2f m, lag %.2f m)" % [one_hand_gain, one_hand_lag],
			one_hand_gain > 0.04 and one_hand_lag > 0.08)

	_squeeze(left_hand, left_end, false, 0.02)
	bench_c.tidy()
	await _frames(2)
	_squeeze(left_hand, left_end, true, 0.02)
	_squeeze(right_hand, right_end, true, 0.02)
	await _frames(2)
	check("the second hand grabs the other end instead of stealing it", bench_c.holder == left_hand and bench_c.second_holder == right_hand)
	_squeeze(left_hand, left_end + Vector3(0, 0.38, 0), true, 0.02)
	_squeeze(right_hand, right_end + Vector3(0, 0.38, 0), true, 0.02)
	await _frames(8)
	var two_hand_gain := bench.global_position.y - bench_pos.y
	check("lifting with two hands reduces weight lag (%.2f m vs %.2f m one-handed)" % [two_hand_gain, one_hand_gain],
			two_hand_gain > one_hand_gain * 1.45)
	_squeeze(right_hand, right_end + Vector3(0, 0.65, 0), true, 0.02)
	await _frames(18)
	check("raising one hand tilts the two-handed prop between both hands (tilt %.2f)" % bench.global_basis.x.y,
			bench.global_basis.x.y > 0.15)
	_squeeze(left_hand, Vector3(2, 1, 0), false, 0.02)
	check("letting go with the first hand leaves the second hand holding it", bench_c.holder == right_hand and bench_c.second_holder == null)
	_squeeze(right_hand, Vector3(2, 1, 0), false, 0.02)
	check("letting go with the remaining hand releases it", bench_c.holder == null)
	bench.free()


# A little grill, a steel foot with a rubber wheel 3 cm beside it, lands. The physics names its touches in any
# order and leaves some out, so they are named here by hand, each way round: what is heard must be the same.
func _landing_checks() -> void:
	var patio := Vector3(-45, 2, -45)
	var stone := _ground(patio, 0.0, "concrete")
	var lawn := _ground(patio, -0.013, "grass")   # goes on under the patio, as the town's does
	var rug := _ground(patio, 0.006, "cloth", Vector3(0, 0, -0.7), Vector2(0.6, 0.5))
	var garden := _ground(patio, 0.0, "grass", Vector3(3, 0, 0))
	var grill := RigidBody3D.new()
	var wheel := Node3D.new()
	wheel.set_meta("extras", {"surface": "rubber"})
	grill.add_child(wheel)
	for x: float in [0.0, 0.03]:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(0.02, 0.2, 0.02)
		shape.position = Vector3(x, 0.1, 0)
		grill.add_child(shape)
	grill.get_child(2).set_meta("prop", wheel)
	add_child(grill)
	var thing := Carried.new()
	thing.kind = Matter.KINDS.sheet_metal
	thing.box = AABB(Vector3(-0.01, 0, -0.01), Vector3(0.05, 0.2, 0.02))
	grill.add_child(thing)
	await _frames(2)

	# Up in the air it has nothing down beside the touch it is told of: only the touches themselves count.
	var beside := patio + Vector3(0.03, 0, 0)
	grill.global_position = patio + Vector3.UP
	await _frames(2)
	for order: Array in [[[stone, beside, 1], [stone, patio, 0]], [[stone, patio, 0], [stone, beside, 1]]]:
		var heard := _touch(thing, order)
		check("a steel foot and a rubber wheel on the patio give one clang, %s first (heard %s)" % ["wheel" if order[0][2] == 1 else "foot", heard], heard == ["land_sheet_metal"])
	for on: Array in [[lawn, 1], [lawn, 0], [garden, 1]]:
		var soft: Vector3 = patio + Vector3(3, 0, 0) if on[0] == garden else patio + Vector3.DOWN * 0.013
		var heard := _touch(thing, [[on[0], soft, on[1]]])
		check("%s is heard for what it is (heard %s)" % ["the lawn under the patio" if on[0] == lawn else "a wheel on the grass", heard],
				heard == ["land_sheet_metal" if on == [lawn, 0] else "land_soft"])
	var on_rug := patio + Vector3(0, 0.006, -0.7)
	for order: Array in [[[rug, on_rug, 0], [stone, on_rug + Vector3.DOWN * 0.006, 0]], [[stone, on_rug + Vector3.DOWN * 0.006, 0], [rug, on_rug, 0]]]:
		var heard := _touch(thing, order)
		check("a rug hushes the stone under it, whichever is named first (heard %s)" % [heard], heard == ["knock_cloth"])
	var heard := _touch(thing, [[stone, patio, 0], [stone, patio + Vector3(0.5, 0, 0), 0], [stone, patio, 0]])
	check("two feet that come down together ring once (heard %s)" % [heard], heard == ["land_sheet_metal"])
	var far_foot := patio + Vector3(0.5, 0, 0)
	heard = _touch(thing, [[stone, beside, 1], [stone, far_foot, 0], [stone, patio, 0], [stone, beside, 1]])
	check("and leave no thud of the first one's wheel (heard %s)" % [heard], heard == ["land_sheet_metal"])
	heard = _touch(thing, [[stone, beside, 1], [stone, patio, 0]], [2.0, 0.7])
	check("a faint clink does not take the place of a heavy thud (heard %s)" % [heard], heard == ["land_soft"])

	# The foot is named up to two steps after the wheel: still one hit. After that it is a new one.
	for steps: int in [1, 2, 3]:
		heard = _touch(thing, [[stone, beside, 1]], [], false)
		await _frames(steps)
		heard = _touch(thing, [[stone, patio, 0]])
		check("a foot named %d steps after the wheel is heard (%s)" % [steps, heard], heard == (["land_sheet_metal"] if steps < 3 else ["land_soft", "land_sheet_metal"]))

	# It stands on the patio, and only the wheel is named: the foot beside it is asked for.
	grill.global_position = patio
	await _frames(2)
	for on: StaticBody3D in [stone, lawn]:
		heard = _touch(thing, [[on, beside + (Vector3.DOWN * 0.013 if on == lawn else Vector3.ZERO), 1]])
		check("a foot that the physics leaves out is heard too (heard %s)" % [heard], heard == ["land_sheet_metal"])
	# A touch is named before it is one: the wheel's while the foot is still well over the patio.
	grill.global_position = patio + Vector3.UP * 0.027
	await _frames(2)
	heard = _touch(thing, [[stone, beside, 1]])
	check("a foot still 27 mm up is heard with its wheel (heard %s)" % [heard], heard == ["land_sheet_metal"])
	grill.global_position = patio + Vector3(3, 0, 0)
	await _frames(2)
	heard = _touch(thing, [[garden, grill.global_position + Vector3(0.03, 0, 0), 1], [garden, grill.global_position, 0]])
	check("on the grass foot and wheel land softly, once (heard %s)" % [heard], heard == ["land_soft"])

	# What does not ring keeps the sound of the touch named first.
	thing.kind = Matter.KINDS.wood
	heard = _touch(thing, [[stone, beside, 1], [stone, patio, 0], [stone, beside, 1]])
	check("a wooden thing on a rubber wheel sounds as before (heard %s)" % [heard], heard == ["land_soft"])
	heard = _touch(thing, [[stone, patio, 0], [stone, patio + Vector3(0.5, 0, 0), 0], [stone, patio, 0]])
	check("and its two ends sound once each (heard %s)" % [heard], heard == ["knock_concrete", "knock_concrete"])
	for gone: Node in [grill, stone, lawn, rug, garden]:
		gone.free()


# Ground whose top is `high` over `at`.
func _ground(at: Vector3, high: float, surface: String, aside := Vector3.ZERO, across := Vector2(2, 2)) -> StaticBody3D:
	var thick := 0.006 if surface == "cloth" else 0.1
	var ground := _fixed_box(at + aside + Vector3.UP * (high - thick * 0.5), Vector3(across.x, thick, across.y), Layers.HAND_WORLD)
	ground.set_meta("surface", surface)
	return ground


# Tells a loose thing of touches, [[what it touched, where, which of its shapes], ...], all in this step, at 2 metres a
# second or at `speeds`. Gives what is then heard of it, but not what was cut off. `done`: that hit is over.
func _touch(thing: Carried, touches: Array, speeds := [], done := true) -> Array:
	for i in touches.size():
		thing.sound_impact(touches[i][0], touches[i][1], speeds[i] if speeds else 2.0, 0, touches[i][2])
	var heard := []
	var take := RegEx.create_from_string("_(?:take)?\\d+$")
	for node in get_children():
		if node is AudioStreamPlayer3D and not node.is_queued_for_deletion() and node.global_position.distance_to(touches[0][1]) < 1.0:
			heard.append(take.sub(node.stream.resource_path.get_file().get_basename(), ""))
			if done:
				node.queue_free()
	if done:
		thing._hits.clear()
	return heard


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
	carried.box = AABB(Vector3(-0.035, -0.10, -0.035), Vector3(0.07, 0.20, 0.07))   # a tall narrow glass or bottle
	var steep := Transform3D(Basis.looking_at(Vector3(0.2, -1.0, 0.0).normalized(), Vector3.FORWARD), Vector3(8.05, 1, 0) - Hands.GRIP)
	var wrapped := carried.grip_at(steep)
	check("on a narrow upright cylinder, a steeply angled hand turns so fingers wrap across it",
			absf((-wrapped.basis.z).normalized().dot(Vector3.UP)) < 0.2)
	carried.box = AABB(Vector3(-0.25, -0.025, -0.025), Vector3(0.50, 0.05, 0.05))   # a horizontal tool handle or level
	var upright_hand := Transform3D(Basis.IDENTITY, Vector3(8.0, 1.03, 0) - Hands.GRIP)
	var wrapped_bar := carried.grip_at(upright_hand)
	check("on a horizontal tool shaft, the fist aligns along the bar so fingers curl round it",
			absf(wrapped_bar.basis.y.normalized().dot(Vector3.RIGHT)) > 0.98)
	carried.box = AABB(Vector3(-0.16, -0.12, -0.006), Vector3(0.32, 0.24, 0.012))   # a flat folio or sheet music
	var stabbing := Transform3D(Basis.IDENTITY, Vector3(8.0, 1.0, 0.02) - Hands.GRIP)   # fingers (-Z) stabbing straight through thin Z face
	var pinched := carried.grip_at(stabbing)
	check("on a thin flat sheet, perpendicular fingers tilt into an edge pinch",
			absf((-pinched.basis.z).normalized().dot(Vector3.BACK)) < 0.6)
	cup.free()


func _latch_and_trigger_hold_checks() -> void:
	var saved_squeeze := grabber.squeeze
	var saved_grip := grabber.grip
	var saved_trig_hold := grabber.trigger_hold
	var saved_trigger := grabber.trigger
	var g_val := {}
	var t_val := {}
	grabber.squeeze = Hands.squeezing   # enable real dual-input (grip vs trigger_hold) path
	grabber.grip = func(c: XRController3D, th: float) -> bool: return float(g_val.get(c, 0.0)) > th
	grabber.trigger_hold = func(c: XRController3D, th: float) -> bool: return float(t_val.get(c, 0.0)) > th
	grabber.trigger = func(c: XRController3D) -> bool: return float(t_val.get(c, 0.0)) > 0.6
	grabber.set_grip_mode("grip_latch")

	var spot := Vector3(12, 1.2, 0)
	var mug_body := _loose_cube(spot)
	mug_body.gravity_scale = 0.0
	var mug: Carried = mug_body.get_meta("holdable")
	var wall_part := Node3D.new()
	add_child(wall_part)
	wall_part.global_position = Vector3(12.6, 1.2, 0)
	var wall_knob := Knob.new()
	wall_part.add_child(wall_knob)

	var step_dual := func(dt := 0.02) -> void:
		grabber._process(dt)

	left_hand.global_position = spot
	right_hand.global_position = Vector3(15, 1.2, 0)
	step_dual.call(0.02)

	# 1. Trigger = temporary hold: releasing trigger drops immediately, and tool trigger stays suppressed while pinching by trigger.
	t_val[left_hand] = 1.0
	step_dual.call(0.02)
	check("pulling trigger on a portable item takes a temporary (unlatched) hold",
			mug.holder == left_hand and not grabber.is_latched(left_hand) and grabber.holding_by_trigger(left_hand))
	check("while held purely by a temporary trigger pinch, tool trigger actions stay suppressed",
			not grabber.pulling_trigger(left_hand) and is_zero_approx(grabber.trigger_analog(left_hand)))
	t_val[left_hand] = 0.0
	step_dual.call(0.02)
	check("releasing trigger lets go of the temporary hold immediately", mug.holder == null)

	# 2. Grip = latch hold: relaxing grip keeps the item held hands-free, trigger operates tools without dropping, second grip click unlatches.
	mug_body.global_position = spot
	left_hand.global_position = spot
	g_val[left_hand] = 1.0
	step_dual.call(0.02)
	check("clicking grip on a portable item latches it onto the hand",
			mug.holder == left_hand and grabber.is_latched(left_hand))
	g_val[left_hand] = 0.0
	step_dual.call(0.02)
	check("relaxing grip leaves the item securely latched hands-free",
			mug.holder == left_hand and grabber.is_latched(left_hand))
	t_val[left_hand] = 1.0
	step_dual.call(0.02)
	var tool_fired := grabber.pulling_trigger(left_hand) and grabber.trigger_analog(left_hand) > 0.9
	t_val[left_hand] = 0.0
	step_dual.call(0.02)
	check("while grip-latched, pulling and releasing trigger works tool actions without dropping the item",
			tool_fired and mug.holder == left_hand and grabber.is_latched(left_hand))

	# Fast swing of an ALREADY latched tool/bat never drops it:
	for i in 5:
		left_hand.global_position += Vector3(0.08, 0.0, 0.0)   # 4.0 m/s swing with relaxed fingers
		step_dual.call(0.02)
	check("swinging an already-latched bat or tool fast with relaxed fingers keeps it latched",
			mug.holder == left_hand and grabber.is_latched(left_hand))

	# Opening the settings menu (`resting`) keeps a latched item safe in hand while suppressing tool trigger clicks:
	grabber.resting.append(left_hand)
	t_val[left_hand] = 1.0
	step_dual.call(0.02)
	check("opening the menu does not drop a grip-latched item and blocks tool trigger fire",
			mug.holder == left_hand and not grabber.pulling_trigger(left_hand))
	t_val[left_hand] = 0.0
	grabber.resting.erase(left_hand)
	step_dual.call(0.02)

	# Clicking grip a second time unlatches immediately and does not re-grab while still held down:
	mug_body.global_position = left_hand.global_position
	g_val[left_hand] = 1.0
	step_dual.call(0.02)
	check("clicking grip a second time unlatches and releases the item", mug.holder == null)
	step_dual.call(0.02)
	check("holding that unlatch grip press down does not re-grab the dropped item", mug.holder == null)
	g_val[left_hand] = 0.0
	step_dual.call(0.02)

	# 3. Mid-hold upgrade: temporary trigger hold + grip click upgrades into a hands-free latch!
	mug_body.global_position = spot
	left_hand.global_position = spot
	step_dual.call(0.02)
	t_val[left_hand] = 1.0
	step_dual.call(0.02)
	g_val[left_hand] = 1.0
	step_dual.call(0.02)
	g_val[left_hand] = 0.0
	t_val[left_hand] = 0.0
	step_dual.call(0.02)
	check("clicking grip while holding an item temporarily with trigger upgrades it into a latch",
			mug.holder == left_hand and grabber.is_latched(left_hand))

	# 4. Hand-to-hand pass: taking a latched item out of left hand with right hand's trigger transfers cleanly to temporary hold!
	mug_body.global_position = spot
	right_hand.global_position = spot
	t_val[right_hand] = 1.0
	step_dual.call(0.02)
	check("taking a latched item with the other hand's trigger clears the first hand's latch and holds temporarily",
			mug.holder == right_hand and not grabber.holding.has(left_hand) and not grabber.is_latched(right_hand))
	t_val[right_hand] = 0.0
	step_dual.call(0.02)
	check("releasing the second hand's trigger drops the passed item", mug.holder == null)
	right_hand.global_position = Vector3(15, 1.2, 0)

	# 5. Hybrid instinctive throw: continuous initial grip squeeze + high-speed whip release lets go mid-throw!
	mug_body.global_position = spot
	left_hand.global_position = spot
	step_dual.call(0.02)
	g_val[left_hand] = 1.0
	step_dual.call(0.02)
	for i in 8:
		left_hand.global_position += Vector3(0.065, 0.0, 0.0)   # 3.25 m/s continuous whip for 0.16 s
		step_dual.call(0.02)
	g_val[left_hand] = 0.0
	step_dual.call(0.02)
	check("releasing an unbroken initial grip squeeze mid-whip throws the item naturally", mug.holder == null)

	# 6. World-anchored fixtures (knobs, doors, drawers, curtains) never latch on grip:
	left_hand.global_position = wall_part.global_position
	step_dual.call(0.02)
	g_val[left_hand] = 1.0
	step_dual.call(0.02)
	var took_knob := wall_knob.holder == left_hand and not grabber.is_latched(left_hand)
	g_val[left_hand] = 0.0
	step_dual.call(0.02)
	check("world-anchored fixtures like knobs and doors hold momentarily on grip and never latch your hand to the wall",
			took_knob and wall_knob.holder == null)

	# 7. Switching grip_mode to "hold_both" releases hands-free latches and makes grip momentary:
	mug_body.global_position = spot
	left_hand.global_position = spot
	step_dual.call(0.02)
	g_val[left_hand] = 1.0
	step_dual.call(0.02)
	g_val[left_hand] = 0.0
	step_dual.call(0.02)
	grabber.set_grip_mode("hold_both")
	check("switching Holding to Hold both releases an open-handed latch cleanly", mug.holder == null)

	await _frames(1)
	wall_part.free()
	mug_body.free()
	grabber.set_grip_mode("grip_latch")
	grabber.grip = saved_grip
	grabber.trigger_hold = saved_trig_hold
	grabber.trigger = saved_trigger
	grabber.squeeze = saved_squeeze
	left_hand.global_position = Vector3(2, 1, 0)
	right_hand.global_position = Vector3(2, 1, 0)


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
	var before: int = clicks[0]
	button.push_to_release = true
	await tip.call(face - out * 0.02)
	await tip.call(face - out * 0.002)
	await tip.call(face - out * 0.02)
	check("easing pressure on a latched switch doesn't click twice", clicks[0] == before + 1)
	await tip.call(face + out * 0.05)
	check("a push-to-release switch rests halfway in until pressed again",
			not button.down and is_equal_approx(button.depth, button.travel * PushButton.SWITCH_IN))
	await tip.call(face - out * 0.02)
	check("a fresh push reaches the catch", clicks[0] == before + 2)
	PushButton.fake_tips = []
	prop.free()

	# A long-travel lever (like the toaster's 4 cm carriage): forgives sideways finger drift once moving,
	# and can also be pinched and pulled down as a Holdable without grabbing the appliance behind it.
	var toaster := Node3D.new()
	toaster.position = Vector3(5, 2, 0)
	add_child(toaster)
	var lever_mesh := MeshInstance3D.new()
	lever_mesh.mesh = BoxMesh.new()
	(lever_mesh.mesh as BoxMesh).size = Vector3(0.05, 0.025, 0.03)
	toaster.add_child(lever_mesh)
	var lever := PushButton.new()
	lever_mesh.add_child(lever)
	lever.build(Vector3(0, -1, 0), 0.04)
	var lever_clicks := [0]
	lever.pressed.connect(func(_h): lever_clicks[0] += 1)
	var top_face := toaster.global_position + Vector3(0, 0.0125, 0)
	PushButton.fake_tips = [[top_face - Vector3(0, 0.01, 0), top_face - Vector3(0, 0.01, 0)]]
	await _frames(2)
	PushButton.fake_tips = [[top_face - Vector3(-0.045, 0.038, 0), top_face - Vector3(-0.045, 0.038, 0)]]   # drifted 4.5 cm sideways mid-push
	await _frames(2)
	check("a long lever keeps tracking a finger that drifts a little sideways mid-stroke", lever_clicks[0] == 1 and lever.depth > 0.032)
	PushButton.fake_tips = []
	await _frames(6)
	check("let go, the lever springs smoothly back out", is_zero_approx(lever.depth) and not lever.down)
	_squeeze(left_hand, toaster.global_position, true)
	check("squeezing right on a long lever pinches the lever itself", lever.grip != null and lever.grip.holder == left_hand)
	_squeeze(left_hand, toaster.global_position + Vector3(0, -0.04, 0), true)
	await _frames(2)
	check("pulling a pinched lever down presses it home", lever_clicks[0] == 2 and is_equal_approx(lever.depth, 0.04))
	_squeeze(left_hand, toaster.global_position + Vector3(0, 0.5, 0), false)
	toaster.free()


# The rule for everything pressable (review card 13): a press comes at the face from in front, and the
# real shape of a loose thing presses as a fingertip does. A 4 cm button faces up, on a solid block.
func _press_rule_checks() -> void:
	var origin := Vector3(11, 1, 0)
	var block := _fixed_box(origin + Vector3(0, -0.05, 0), Vector3(0.3, 0.1, 0.3), Layers.HAND_WORLD)   # its top is level with the button's face: the button is solid to things
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	(part.mesh as BoxMesh).size = Vector3(0.04, 0.02, 0.04)
	block.add_child(part)
	part.global_position = origin + Vector3(0, -0.01, 0)   # the button's face is at `origin`
	var button := PushButton.new()
	part.add_child(button)
	button.build(Vector3.DOWN)
	var clicks := [0]
	button.pressed.connect(func(_hand): clicks[0] += 1)
	var tip := func(at: Vector3, frames := 3) -> void:
		PushButton.fake_tips = [[at, at]]
		await _frames(frames)

	await tip.call(origin + Vector3(0.06, -0.008, 0))   # beside it, and already lower than its face
	await tip.call(origin + Vector3(0.03, -0.008, 0), 1)
	await tip.call(origin + Vector3(0, -0.02, 0))
	check("a fingertip that slides onto a button from the side, past its face, doesn't press it", clicks[0] == 0 and is_zero_approx(button.depth))
	await tip.call(origin + Vector3(0, 0.03, 0))
	await tip.call(origin + Vector3(0, -0.02, 0))
	check("lifted out in front of it and pushed, it does", clicks[0] == 1)
	PushButton.fake_tips = []
	await _frames(8)
	await tip.call(origin + Vector3(0, -0.15, 0))   # first seen far behind its face, inside the block
	for i in 14:
		await tip.call(origin + Vector3(0, -0.15 + 0.01 * (i + 1), 0), 1)   # and coming up through it
	check("nor does one that comes up at it from behind (%d clicks)" % clicks[0], clicks[0] == 1)
	PushButton.fake_tips = []
	await _frames(8)

	# A 10 cm cube in the hand: its flat underside, far wider than the button, comes down onto it. The
	# cube is stopped by the block the button is on; the button goes in as far as the hand pushes on.
	var cube := _loose_cube(origin + Vector3(0, 0.3, 0))
	var thing: Carried = cube.get_meta("holdable")
	await _hold(origin + Vector3(0, 0.3, 0), true, 2)
	check("a cube is taken, and counts as on the move", thing.holder == left_hand and Carried.astir.has(thing))
	for i in 50:   # down half a centimetre a frame until the cube's underside is on the button's face
		await _hold(origin + Vector3(0, 0.3 - 0.005 * (i + 1), 0), true, 1)
	await _frames(5)
	check("a thing resting on a button, not pushed, doesn't click it (%d, in %.4f m)" % [clicks[0], button.depth], clicks[0] == 1 and button.depth < button.travel * 0.5)
	await _hold(origin + Vector3(0, 0.035, 0), true, 6)   # the hand pushes on 1.5 cm: the cube can't follow
	check("pushed on, the thing's own shape presses the button home (%d clicks, in %.4f m, cube at %.3f)" % [clicks[0], button.depth, cube.global_position.y - origin.y],
			clicks[0] == 2 and is_equal_approx(button.depth, button.travel))
	await _hold(origin + Vector3(0, 0.035, 0), true, 10)
	check("held there, it clicks once", clicks[0] == 2)
	await _hold(origin + Vector3(0, 0.3, 0), true, 20)
	check("lifted off, the button comes back out", is_zero_approx(button.depth) and not button.down)
	await _hold(origin + Vector3(0.2, 0.3, 0), true, 15)
	for i in 54:
		await _hold(origin + Vector3(0.2, 0.3 - 0.005 * (i + 1), 0), true, 1)   # pushed down beside the button, 2 cm into the block
	await _frames(5)
	check("a thing pushed down beside the button presses nothing", clicks[0] == 2 and is_zero_approx(button.depth))

	# Dropped on it from half a metre: it strikes the block, and the button under it is knocked home.
	await _hold(origin + Vector3(0, 0.55, 0), true, 30)
	await _hold(origin + Vector3(0, 0.55, 0), false, 1)
	var went_in := 0.0
	for i in 45:
		await _frames(1)
		went_in = maxf(went_in, button.depth)
	check("a thing dropped onto a button knocks it home once, and it is seen to go in (%d clicks, %.4f m)" % [clicks[0], went_in], clicks[0] == 3 and went_in > button.travel * 0.7)
	await _frames(40)
	check("and it comes back out, with the thing lying on it at rest", is_zero_approx(button.depth) and not button.down)
	check("a thing at rest is no longer on the move", not Carried.astir.has(thing))

	# A wide garage plate and its button can hear the same tumbling body.
	button.bounce_seconds = 0.5
	button.knock(cube)
	await get_tree().create_timer(0.3).timeout
	check("the plate spring returns before the bounce guard ends", clicks[0] == 4 and not button.down)
	PushButton.struck(cube, origin)
	check("the same body coming down on the face cannot stop the motor", clicks[0] == 4 and not button.down)
	button.knock(block)
	check("a different object can immediately press the plate", clicks[0] == 5)
	button.reset_knock()
	button.bounce_seconds = 0.0

	# A row of keys that are not buttons (the piano's) asks the same rule where things press on it: the
	# block's top is the keys' tops, 2.5 cm a key, 12 keys from its west edge, the front at its south edge.
	var keys_top := Transform3D(Basis.IDENTITY, origin + Vector3(-0.15, 0, 0.15))
	await _hold(cube.global_position, true, 2)
	await _hold(origin + Vector3(0.05, 0.3, 0), true, 30)
	check("a thing held well above a row of keys presses none", PushButton.things_on_keys(keys_top, 0.3, 0.3, 12).is_empty())
	for i in 50:
		await _hold(origin + Vector3(0.05, 0.3 - 0.005 * (i + 1), 0), true, 1)
	await _hold(origin + Vector3(0.05, 0.04, 0), true, 6)   # resting on the keys, the hand pushes on 1 cm
	var on_keys := PushButton.things_on_keys(keys_top, 0.3, 0.3, 12)
	var which := {}
	var lowest := 0.0
	for under: Array in on_keys:
		which[int((under[1].x - keys_top.origin.x) / 0.025)] = true
		lowest = minf(lowest, under[1].y - origin.y)
	var pressed_keys := which.keys()
	pressed_keys.sort()
	check("a thing pushed down onto a row of keys presses the keys under its own shape, and no others (%s, %.3f m down)" % [pressed_keys, lowest],
			pressed_keys == [6, 7, 8, 9] and lowest < -0.006 and lowest > -0.02)
	await _hold(origin + Vector3(0.05, 0.3, 0), true, 20)

	# A touch point (a light switch, a keypad key) follows the same rule. It is set up as a wall switch is:
	# the point is the middle of a plate 5.4 cm deep whose face is level with a wall (here a block's top),
	# so a thing lying on the plate is 2.7 cm from the point. The wall's prop hears hits, as a switch does:
	# a switch flips on a touch and on a hit, so one push must be one or the other, never both.
	var wall := _fixed_box(origin + Vector3(0.6, -0.05, 0), Vector3(0.3, 0.1, 0.3), Layers.HAND_WORLD)
	var listener := HitListener.new()
	var prop := Node3D.new()
	add_child(prop)
	prop.set_meta("behaviour", listener)
	wall.set_meta("prop", prop)
	var at_switch := origin + Vector3(0.6, 0, 0)
	var points := TouchPoints.new({"switch": at_switch + Vector3.DOWN * 0.027}, 0.045)
	var touches := [0]
	var watch := func(at: Vector3, frames: int) -> void:   # the hand holds the cube at `at` while the switch looks, each frame
		for i in frames:
			_squeeze(left_hand, at, true)
			await _frames(1)
			touches[0] += points.poll([]).size()
	var push := func(a_step: float) -> void:   # down onto the switch, `a_step` metres a frame, 3 cm on past where the cube stops, held there, and lifted off
		for i in int(0.38 / a_step):
			await watch.call(at_switch + Vector3.UP * (0.4 - a_step * (i + 1)), 1)
		await watch.call(at_switch + Vector3.UP * 0.02, 30)
		for i in 19:
			await watch.call(at_switch + Vector3.UP * (0.02 + 0.02 * (i + 1)), 1)
	await _hold(cube.global_position, true, 2)
	await watch.call(at_switch + Vector3.UP * 0.4, 30)
	check("a thing held well off a touch point doesn't touch it", touches[0] == 0 and listener.hits.is_empty())
	await push.call(0.005)   # a third of a metre a second
	check("a thing brought slowly onto a switch, held there and taken off again, presses it once (%d touches, %d hits)" % [touches[0], listener.hits.size()],
			touches[0] + listener.hits.size() == 1)
	await watch.call(at_switch + Vector3.UP * 0.4, 30)
	await push.call(0.015)   # over a metre a second: it strikes the wall, and rattles on it while the hand pushes on
	check("pushed onto it hard, it presses it once too: its knock on the wall is not a second press (%d touches, %d hits)" % [touches[0], listener.hits.size()],
			touches[0] + listener.hits.size() == 2)
	# Left lying on a point (a handset by its keys), then lifted and carried about just over it: it presses
	# nothing, however near it passes. Only pushed down onto it does it press.
	await watch.call(at_switch + Vector3.UP * 0.4, 30)
	for i in 70:
		await _hold(at_switch + Vector3.UP * (0.4 - 0.005 * (i + 1)), true, 1)
	await _hold(at_switch + Vector3.UP * 0.05, false, 1)
	for i in 120:
		if not Carried.astir.has(thing):
			break
		await _frames(1)
	var keys := TouchPoints.new({"key": cube.global_position + Vector3.DOWN * 0.07}, 0.045)   # a key right under where it lies
	var typed := []
	var carry := func(to: Vector3, frames: int) -> void:   # the hand takes the cube there in a straight line, while the keys look
		var from := left_hand.global_position
		for i in frames:
			_squeeze(left_hand, from.lerp(to, float(i + 1) / frames), true)
			await _frames(1)
			typed.append_array(keys.poll([]))
	await _hold(cube.global_position, true, 1)
	check("premise: the thing came to rest on the point, and is taken from there", thing.holder == left_hand and Carried.astir.has(thing))
	await carry.call(cube.global_position + Vector3.UP * 0.01, 10)
	await carry.call(at_switch + Vector3(0.3, 0.06, 0), 25)    # lifted a centimetre and carried off sideways, quickly
	await carry.call(at_switch + Vector3(-0.3, 0.06, 0), 50)   # and back across, a centimetre over the point
	await carry.call(at_switch + Vector3(0, 0.06, 0), 25)
	check("a thing lifted off a point and carried to and fro just over it doesn't press it (%s)" % [typed], typed.is_empty())
	await carry.call(at_switch + Vector3(0, 0.03, 0), 12)   # set down, and the hand pushes on 2 cm
	await carry.call(at_switch + Vector3(0, 0.03, 0), 10)
	check("pushed down onto it, it does, once (%s)" % [typed], typed == ["key"])
	await _hold(at_switch + Vector3(0, 0.5, 0), false, 2)
	wall.free()
	prop.free()
	listener.free()
	cube.free()
	block.free()


# Buttons on a thing you carry (review card 18): the hand that holds it presses none of them, the other
# hand's fingertip does, and taking it or passing it from hand to hand presses nothing.
func _remote_checks() -> void:
	var app := FakeApp.new()
	add_child(app)
	var origin := Vector3(14, 1, 0)
	var body := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.17, 0.02, 0.05)
	body.add_child(shape)
	add_child(body)
	body.global_position = origin
	var carried := Carried.new()
	carried.box = AABB(Vector3(-0.085, -0.01, -0.025), Vector3(0.17, 0.02, 0.05))
	body.add_child(carried)
	var remote := RemoteControl.make(carried, [["power", Color.RED, Vector2(-0.06, 0)], ["channel up", Color.WHITE, Vector2(-0.03, 0)]], app.house)
	var keys := []
	remote.pressed.connect(func(key: String): keys.append(key))
	var pulled := {}
	var real_trigger := grabber.trigger
	grabber.trigger = func(c: XRController3D) -> bool: return pulled.get(c, false)
	PushButton.grabber = grabber
	await _frames(2)
	var power: PushButton = remote.buttons["power"]
	check("a remote's buttons know the thing they ride on, and are no wider than themselves", power.thing == carried and power.radius <= 0.008)

	_squeeze(left_hand, origin + Vector3(0.05, 0, 0), false)
	_squeeze(left_hand, origin + Vector3(0.05, 0, 0), true)
	pulled[left_hand] = true   # the hand closes on it: grip, then trigger a blink later
	await _frames(6)
	check("taking it presses nothing, though the trigger shuts as the hand closes", carried.holder == left_hand and keys.is_empty())
	pulled[left_hand] = false
	await _frames(3)
	var face := func(button: PushButton) -> Vector3: return button._out_at() + Vector3.UP * button._face
	var push := func(button: PushButton, hand = null) -> void:
		var above: Vector3 = face.call(button) + Vector3.UP * 0.02
		var home: Vector3 = face.call(button) + Vector3.DOWN * 0.004
		PushButton.fake_tips = [[above, above, hand]] if hand else [[above, above]]
		await _frames(2)
		PushButton.fake_tips = [[home, home, hand]] if hand else [[home, home]]
		await _frames(3)
		PushButton.fake_tips = []
		await _frames(4)
	await push.call(power, left_hand)
	check("the hand that holds it doesn't press its buttons", keys.is_empty())
	await push.call(power, right_hand)
	check("the other hand's fingertip does", keys == ["power"])
	var beside: Vector3 = face.call(power) + Vector3(0, -0.003, 0.03)
	PushButton.fake_tips = [[beside, beside, right_hand]]
	await _frames(2)
	for i in 6:   # a finger drawn across the top of the remote, just under the buttons' faces
		beside.z -= 0.01
		PushButton.fake_tips = [[beside, beside, right_hand]]
		await _frames(1)
	PushButton.fake_tips = []
	await _frames(3)
	check("a finger sliding across it presses nothing", keys == ["power"])

	# The holding hand's fingertip lies on a button, pushed in, while the other hand takes the remote from it.
	var tip_on := func(button: PushButton, hand: XRController3D, frames: int) -> void:   # it rides along with the remote
		for i in frames:
			var on: Vector3 = face.call(button) + Vector3.DOWN * 0.004
			PushButton.fake_tips = [[on, on, hand]]
			await _frames(1)
	await tip_on.call(power, left_hand, 4)
	_squeeze(right_hand, body.global_position + Vector3(-0.05, 0, 0), false)
	_squeeze(right_hand, body.global_position + Vector3(-0.05, 0, 0), true)
	await tip_on.call(power, left_hand, 14)
	check("taken out of a hand whose fingertip lies on a button, it presses nothing (%s)" % [keys], carried.holder == right_hand and keys == ["power"])
	PushButton.fake_tips = []
	_squeeze(left_hand, origin + Vector3(1, 0, 0), false)
	await _frames(4)
	# The left hand comes back for it: its fingertip lands on a button, and then the hand closes on the remote.
	var up: PushButton = remote.buttons["channel up"]
	var over: Vector3 = face.call(up) + Vector3.UP * 0.02
	PushButton.fake_tips = [[over, over, left_hand]]
	await _frames(2)
	over = face.call(up) + Vector3.DOWN * 0.004
	PushButton.fake_tips = [[over, over, left_hand]]
	await get_tree().process_frame
	await get_tree().process_frame
	check("premise: the fingertip has clicked the button in, and the click waits", up.down and up._waiting >= 0.0)
	_squeeze(left_hand, body.global_position + Vector3(0.05, 0, 0), false)
	_squeeze(left_hand, body.global_position + Vector3(0.05, 0, 0), true)
	await tip_on.call(up, left_hand, 14)
	check("a fingertip that lands on a button as its hand takes the remote presses nothing (%s, held by left %s right %s second %s)" % [keys, carried.holder == left_hand, carried.holder == right_hand, carried.second_holder], carried.holder == left_hand and keys == ["power"])
	PushButton.fake_tips = []
	await _frames(4)
	_squeeze(right_hand, origin + Vector3(1, 0, 0), false)
	var tap: Vector3 = face.call(up) + Vector3.UP * 0.02
	PushButton.fake_tips = [[tap, tap, right_hand]]
	await _frames(2)
	for i in 14:   # pressed and held, longer than the wait
		tap = face.call(up) + Vector3.DOWN * 0.004
		PushButton.fake_tips = [[tap, tap, right_hand]]
		await _frames(1)
	check("a fingertip of the other hand, which is not taking it, presses the button it is held on (%s)" % [keys], keys == ["power", "channel up"])
	PushButton.fake_tips = []
	await _frames(4)
	keys.remove_at(1)

	# Passed to the other hand, which closes grip then trigger: nothing. Then a real pull of the trigger: power.
	_squeeze(right_hand, body.global_position + Vector3(-0.05, 0, 0), false)
	_squeeze(right_hand, body.global_position + Vector3(-0.05, 0, 0), true)
	check("it passes to the other hand", carried.holder == right_hand)
	await _frames(2)
	pulled[right_hand] = true
	await _frames(6)
	check("passing it from hand to hand presses nothing", keys == ["power"])
	_squeeze(left_hand, origin + Vector3(1, 0, 0), false)
	pulled[right_hand] = false
	await get_tree().create_timer(RemoteControl.SETTLE + 0.1).timeout
	pulled[right_hand] = true
	await _frames(4)
	check("held a moment, a pull of that hand's trigger presses power, once (%s)" % [keys], keys == ["power", "power"])
	pulled[right_hand] = false
	_squeeze(right_hand, origin + Vector3(1, 0, 0), false)
	await _frames(2)
	grabber.trigger = real_trigger
	PushButton.grabber = null
	body.free()
	app.house.free()
	app.free()


# A seat takes what is set down on it (review card 48): a pot let go on a burner, tipped as the hand
# had it, is stood level on the grate and stays. Elsewhere, or tipped right over, it falls as always.
func _seat_checks() -> void:
	var origin := Vector3(17, 1, 0)
	var hob := _fixed_box(origin + Vector3(0, -0.05, 0), Vector3(0.6, 0.1, 0.6), Layers.HAND_WORLD)   # its top is at `origin`
	var ridge := _fixed_box(origin + Vector3(0.03, 0.006, 0), Vector3(0.012, 0.012, 0.2), Layers.HAND_WORLD)   # one bar of a grate, off-centre: a pot rocks on it
	var before := Carried.seats.size()
	Carried.add_seat(hob, Vector3(0, 0.05, 0), 0.11)
	var pot := _loose_cube(origin + Vector3(0, 0.4, 0))
	var thing: Carried = pot.get_meta("holdable")
	var set_down := func(at: Vector3, tilt: float) -> void:
		left_hand.global_basis = Basis.IDENTITY
		await _hold(pot.global_position, true, 2)
		await _hold(at + Vector3(0, 0.3, 0), true, 25)
		left_hand.global_basis = Basis(Vector3.BACK, tilt)
		await _hold(at + Vector3(0, 0.3, 0), true, 10)
		await _hold(at, true, 25)
		await _hold(at, false, 2)
		left_hand.global_basis = Basis.IDENTITY

	await set_down.call(origin + Vector3(0.02, 0.07, 0), deg_to_rad(20))
	var lean := rad_to_deg(acos(clampf(pot.global_basis.y.normalized().y, -1.0, 1.0)))
	var under := pot.global_position.y - 0.05 - origin.y
	check("a pot set down tipped on a burner is stood level and stays (leaning %.1f degrees, its underside %.3f m above the hob, frozen %s)" % [lean, under, pot.freeze],
			pot.freeze and lean < 0.5 and under > 0.005 and under < 0.03)
	var where := pot.global_transform
	await _frames(60)
	check("a second later it has not moved", pot.global_transform.is_equal_approx(where))
	await _hold(pot.global_position, true, 3)
	check("a hand takes it off again", thing.holder == left_hand and not pot.freeze)
	await set_down.call(origin + Vector3(0.02, 0.07, 0), deg_to_rad(70))
	check("tipped right over, it is being poured out, not put down: it isn't stood up", not pot.freeze)
	await _frames(30)
	await set_down.call(origin + Vector3(0.2, 0.07, 0), deg_to_rad(20))
	check("set down beside the burner, it lies as it falls", not pot.freeze)

	# The stove's own burners are seats: the behaviour says so for each.
	var app := FakeApp.new()
	add_child(app)
	var range_prop := Node3D.new()
	add_child(range_prop)
	range_prop.global_position = origin + Vector3(3, -1, 0)
	var stove: Node3D = load("res://behaviours/stove.gd").new()
	add_child(stove)
	stove.setup(range_prop, app)
	var burners := Carried.seats.filter(func(seat: Array) -> bool: return seat[0] == range_prop)
	check("each of a stove's four burners is a seat (%d)" % burners.size(), burners.size() == 4 and burners[0][1] == stove.BURNER_OFFSETS[0])
	stove.free()
	range_prop.free()
	Carried.add_seat(hob, Vector3.ZERO, 0.0)   # drops the stove's seats, now that it is gone...
	Carried.seats = Carried.seats.filter(func(seat: Array) -> bool: return seat[0] != hob)   # ...and the test's own
	check("seats on a thing that has gone are forgotten", Carried.seats.size() == before)
	pot.free()
	ridge.free()
	hob.free()
	app.house.free()
	app.free()


# Fingers go round a round thing, never into it (review card 32). A real hand model, as the player has,
# takes a glass with its fingers pointing straight at the middle of the glass.
func _wrap_checks() -> void:
	var origin := Vector3(20, 1, -8)
	var c := XRController3D.new()
	c.tracker = "left_hand"
	add_child(c)
	var solid: XRToolsCollisionHand = load(Player.XRT + "hands/scenes/collision/collision_hand_left.tscn").instantiate()
	solid.collision_mask = 0
	c.add_child(solid)
	var hand: XRToolsHand = load(Player.XRT + "hands/scenes/lowpoly/left_hand_low.tscn").instantiate()
	solid.add_child(hand)
	var skeleton: Skeleton3D = hand.find_child("Skeleton3D", true, false)
	var wrap := FingerWrap.new()
	wrap.hand = c
	skeleton.add_child(wrap)
	var glass := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CylinderShape3D.new()
	shape.shape.radius = 0.035
	shape.shape.height = 0.12
	glass.add_child(shape)
	add_child(glass)
	glass.global_position = origin
	var carried := Carried.new()
	carried.box = AABB(Vector3(-0.035, -0.06, -0.035), Vector3(0.07, 0.12, 0.07))
	glass.add_child(carried)
	await _frames(3)
	# The palm is on the glass's east side; the fingers (the hand's -z) point west, at its middle.
	var stabbing := Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO)
	stabbing.origin = origin + Vector3(0.035, 0, 0) - stabbing.basis * Hands.GRIP
	# Every joint of every finger, in the world, as the hand you see would hold the glass placed at `seen`.
	var deepest := func(seen: Transform3D) -> float:   # how far the deepest finger joint is inside the glass, metres (0: none is)
		wrap.close_round(carried.touches, seen)
		var to_world := seen * solid.global_transform.affine_inverse() * skeleton.global_transform
		var worst := 0.0
		for finger: String in wrap._poses:
			var was: Array = wrap._poses[finger].map(func(pose: Array) -> Quaternion: return skeleton.get_bone_pose_rotation(pose[0]))
			if not wrap.curl.is_empty():
				wrap._bend(finger, wrap.curl[finger], 1.0)
			for bone: int in wrap._joints[finger]:
				var p: Vector3 = to_world * skeleton.get_bone_global_pose(bone).origin - origin
				if absf(p.y) < 0.06:
					worst = maxf(worst, 0.035 - Vector2(p.x, p.z).length())
			for i in was.size():
				skeleton.set_bone_pose_rotation(wrap._poses[finger][i][0], was[i])
		return worst
	var before: float = deepest.call(stabbing)
	check("premise: taken head-on, the fingers would be inside the glass (%.3f m deep)" % before, before > 0.01 and wrap._open_inside(carried.touches, stabbing) > 0)
	var placed := wrap.clear_of(carried.touches, stabbing)
	var after: float = deepest.call(placed)
	check("the hand is turned about its palm so the fingers go round the glass (deepest joint %.3f m inside, %d fingers shut on it)" % [after, wrap.curl.size()],
			after < 0.002 and wrap.curl.size() >= 3 and not placed.is_equal_approx(stabbing) and (placed * Hands.GRIP).is_equal_approx(stabbing * Hands.GRIP))
	check("and the fingers have shut onto it or lie along it, not into a fist (%s)" % [wrap.curl], ["Index", "Middle", "Ring"].all(func(finger: String) -> bool: return wrap.curl[finger] >= 0.0 and wrap.curl[finger] < 1.0)
			and ["Index", "Middle", "Ring"].filter(func(finger: String) -> bool: return wrap.curl[finger] > 0.05).size() >= 2)
	print("WRAP a 7 cm glass taken head-on: hand turned %.0f degrees, fingers shut %s" % [rad_to_deg(stabbing.basis.get_rotation_quaternion().angle_to(placed.basis.get_rotation_quaternion())), wrap.curl])
	var good := wrap.clear_of(carried.touches, placed)
	check("a hand already round the glass is left as it is", good.is_equal_approx(placed))
	# The same through the Grabber, which is where a hand takes hold.
	c.global_transform = stabbing
	solid.global_transform = stabbing
	grabber.take(c, carried)
	var anchor: Node3D = grabber.anchor_of(c)
	check("the Grabber puts the hand you see on the glass that way round", anchor != null and deepest.call(anchor.global_transform) < 0.002)
	grabber.release(c)
	glass.free()
	await _wrap_sweep(wrap, solid, skeleton, origin)
	await _let_go_checks(c, wrap, solid, skeleton, stabbing)
	c.free()


# A hand that comes to a button puts its index finger out. The add-on refuses a pose from the wrong kind of owner
# with no more than a line in the log, so this looks at the finger of a real hand model. A fake tracker stands in for
# the controller: a hand without one never points.
func _point_checks() -> void:
	var c := XRController3D.new()
	c.tracker = "left_hand"
	c.pose = "default"
	add_child(c)
	var hand: XRToolsHand = load(Player.XRT + "hands/scenes/lowpoly/left_hand_low.tscn").instantiate()
	c.add_child(hand)
	var tracker := XRControllerTracker.new()
	tracker.name = "left_hand"
	XRServer.add_tracker(tracker)
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	(part.mesh as BoxMesh).size = Vector3.ONE * 0.04
	add_child(part)
	part.global_position = Vector3(26, 1, 5)
	var button := PushButton.new()
	part.add_child(button)
	button.build(Vector3.FORWARD)
	var clicks := [0]
	button.pressed.connect(func(_hand: XRController3D) -> void: clicks[0] += 1)
	var was := PushButton.hands
	PushButton.hands = [c]
	# How far the index fingertip is ahead of the middle one, in the hand's own frame.
	var out := func() -> float:
		var skeleton := Hands.skeleton(c)
		var at := func(bone: String) -> Vector3: return skeleton.global_transform * skeleton.get_bone_global_pose(Hands.bone_index(skeleton, bone)).origin
		return (c.global_basis.inverse() * (at.call("Middle_Tip") - at.call("Index_Tip"))).z
	var stand := func(at: Vector3, shut := 0.0) -> void:
		tracker.set_input("grip", shut)
		tracker.set_input("trigger", shut)
		tracker.set_pose("default", Transform3D(Basis.IDENTITY, at), Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
		await _frames(30)
	var away := part.global_position + Vector3(0, 0, 1)
	await stand.call(away)
	check("premise: a real hand is tracked, and open (its index finger %.3f m ahead)" % out.call(), c.get_has_tracking_data() and Hands.model(c) == hand and out.call() < 0.02 and hand._pose_overrides.is_empty())
	await stand.call(away, 1.0)
	check("premise: shut, it has no finger out (%.3f m)" % out.call(), out.call() < 0.02)
	await stand.call(part.global_position + Vector3(0, 0, 0.12))
	check("near a button the index finger comes out and the others stay in (%.3f m ahead)" % out.call(), out.call() > 0.04 and hand._pose_overrides.size() == 1)
	for ahead: float in [0.05, 0.0]:   # it comes at the face from in front
		await stand.call(c.global_position + part.global_position + Vector3(0, 0, ahead) - Hands.fingertip(c))
	check("the finger that is out pushes the button", clicks[0] == 1)
	await stand.call(away)
	check("away from it the hand is its own again (%.3f m)" % out.call(), out.call() < 0.02 and hand._pose_overrides.is_empty() and c.get_meta("pointing_owners", {}).is_empty())
	PushButton.hands = was
	XRServer.remove_tracker(tracker)
	part.free()
	c.free()


# The same for other shapes, big and small, round and flat, with the hand coming at each from every side
# and turned every way (288 ways a shape): wherever the hand is put (Carried.grip_at, FingerWrap.clear_of)
# and shut (close_round), no joint of a finger or of the thumb ends inside the thing, and no finger is
# bent back past open.
func _wrap_sweep(wrap: FingerWrap, solid: Node3D, skeleton: Skeleton3D, origin: Vector3) -> void:
	var ways := []
	for yaw in 4:
		for pitch: int in [-90, 0, 90]:
			for roll in 4:
				ways.append(Basis(Vector3.UP, yaw * PI / 2) * Basis(Vector3.RIGHT, deg_to_rad(pitch)) * Basis(Vector3.BACK, roll * PI / 2))
	for shape: Array in [["a 7 cm glass", 0.035, 0.12], ["a 9 cm mug", 0.045, 0.10], ["a 20 cm ball", 0.10], ["a cereal box", Vector3(0.19, 0.28, 0.06)]]:
		var body := RigidBody3D.new()
		body.gravity_scale = 0.0
		var solid_shape := CollisionShape3D.new()
		var half := Vector3.ZERO
		if shape.size() == 3:
			solid_shape.shape = CylinderShape3D.new()
			solid_shape.shape.radius = shape[1]
			solid_shape.shape.height = shape[2]
			half = Vector3(shape[1], shape[2] * 0.5, shape[1])
		elif shape[1] is float:
			solid_shape.shape = SphereShape3D.new()
			solid_shape.shape.radius = shape[1]
			half = Vector3.ONE * shape[1]
		else:
			solid_shape.shape = BoxShape3D.new()
			solid_shape.shape.size = shape[1]
			half = shape[1] * 0.5
		body.add_child(solid_shape)
		add_child(body)
		body.global_position = origin
		var carried := Carried.new()
		carried.box = AABB(-half, half * 2.0)
		body.add_child(carried)
		await _frames(3)
		var inside := func(p: Vector3) -> float:   # how deep a point is in the shape, metres (less than 0: outside)
			if shape.size() == 3:
				return minf(half.x - Vector2(p.x, p.z).length(), half.y - absf(p.y))
			if shape[1] is float:
				return half.x - p.length()
			var q := half - p.abs()
			return minf(q.x, minf(q.y, q.z))
		var stabbing := 0
		var in_finger := 0
		var in_thumb := 0
		var bent_back := 0
		var open_hands := 0
		var deepest := 0.0
		for way: Basis in ways:
			for from: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
				var hand := Transform3D(way, Vector3.ZERO)
				hand.origin = body.global_position + from * ((from.abs() * half).length() + 0.02) - way * Hands.GRIP
				var at := carried.grip_at(hand)
				if wrap._open_inside(carried.touches, at) > 0:
					stabbing += 1
				var placed := wrap.clear_of(carried.touches, at)
				wrap.close_round(carried.touches, placed)
				if wrap.curl.is_empty():
					open_hands += 1
				var to_world := placed * solid.global_transform.affine_inverse() * skeleton.global_transform
				for finger: String in wrap._poses:
					var was := wrap._pose_of(finger)
					if not wrap.curl.is_empty():
						wrap._bend(finger, wrap.curl[finger], 1.0)
						if finger != "Thumb" and wrap.curl[finger] < 0.0:
							bent_back += 1
					var deep := 0.0
					for bone: int in wrap._joints[finger]:
						deep = maxf(deep, inside.call(to_world * skeleton.get_bone_global_pose(bone).origin - body.global_position))
					wrap._put_back(finger, was)
					deepest = maxf(deepest, deep)
					if deep > 0.003:
						if finger == "Thumb":
							in_thumb += 1
						else:
							in_finger += 1
		wrap.open()
		print("WRAP %s: %d of %d ways had a finger starting inside it; after: %d fingers and %d thumbs inside, deepest %.4f m, %d bent back, %d hands left unshut" % [shape[0], stabbing, ways.size() * 6, in_finger, in_thumb, deepest, bent_back, open_hands])
		check("premise: taken any old way, fingers would often start inside %s (%d ways)" % [shape[0], stabbing], stabbing >= 40)
		check("however a hand takes %s, no finger ends inside it (%d do, deepest %.3f m)" % [shape[0], in_finger, deepest], in_finger == 0)
		check("nor does the thumb (%d)" % in_thumb, in_thumb == 0)
		check("and no finger is bent back past open (%d)" % bent_back, bent_back == 0)
		body.free()


# What you see of a hand as it lets go and takes hold: its fingers open as softly as they close, and it slides into its
# hold. The hold itself is there at once, and always the same. Of a thing that locks the hand, and of one that does not.
func _let_go_checks(c: XRController3D, wrap: FingerWrap, solid: Node3D, skeleton: Skeleton3D, reach: Transform3D) -> void:
	var skin: MeshInstance3D = skeleton.find_children("*", "MeshInstance3D", false)[0]
	var rest := _rest_of(c, skeleton)      # so what is seen is read from the skin alone, wherever the hand's body is just then
	var bones := []
	for finger: String in wrap._poses:
		bones.append_array(wrap._poses[finger].map(func(pose: Array) -> int: return pose[0]))
	var pose := {}       # as it is drawn: bone -> how it is turned,
	var pictures := []   # and in each picture: [how far shut the fingers are, how far the hand is from its hold]
	var now := {"open": {}, "shut": {}, "hold": Transform3D()}
	var off := func(a: Dictionary, b: Dictionary) -> float:
		return bones.reduce(func(sum: float, bone: int) -> float: return sum + a[bone].angle_to(b[bone]), 0.0) if a and b else 0.0
	var same := func(a: Dictionary, b: Dictionary) -> bool:
		return bones.all(func(bone: int) -> bool: return a[bone].is_equal_approx(b[bone]))
	var draw := func() -> void:
		for bone: int in bones:
			pose[bone] = skeleton.get_bone_pose_rotation(bone)
		var seen: Transform3D = skin.global_transform * rest
		pictures.append([off.call(pose, now.open), seen.origin.distance_to(now.hold.origin)])
	skeleton.skeleton_updated.connect(draw)
	Engine.max_fps = 60
	var wait := func(seconds: float) -> void:
		await get_tree().create_timer(seconds).timeout
	# How far that is still to go in each picture, 1 to 0.
	var left := func(which: int, whole: float) -> Array:
		return pictures.map(func(one: Array) -> float: return one[which] / whole).filter(func(part: float) -> bool: return part > .003 and part < .999)
	# So many pictures on the way, and in none of them a leap.
	var soft := func(line: Array, least: int, most: int, leap: float) -> bool:
		var all := [1.0] + line + [0.0]
		return line.size() >= least and line.size() <= most and range(1, all.size()).all(func(i: int) -> bool: return all[i - 1] - all[i] < leap and all[i] <= all[i - 1])
	for locks: bool in [true, false]:
		var body := RigidBody3D.new()
		body.gravity_scale = 0.0
		var shape := CollisionShape3D.new()
		shape.shape = CylinderShape3D.new()
		shape.shape.radius = .035
		shape.shape.height = .12
		body.add_child(shape)
		add_child(body)
		var thing := Carried.new()
		thing.box = AABB(Vector3(-.035, -.06, -.035), Vector3(.07, .12, .07))
		thing.locks_hand = locks
		body.add_child(thing)
		var at := reach * Hands.GRIP - Vector3(.035, 0, 0)
		var take := func() -> void:
			c.global_transform = reach
			solid.global_transform = reach
			body.global_transform = Transform3D(Basis.IDENTITY, at)
			body.linear_velocity = Vector3.ZERO
			body.angular_velocity = Vector3.ZERO
			thing.holder = null
			grabber.take(c, thing)
		var what := "a glass" if locks else "a thing that does not lock the hand"
		await wait.call(.3)
		now.open = pose.duplicate()
		take.call()
		var curl: Dictionary = wrap.curl.duplicate()
		var anchor: Node3D = grabber.anchor_of(c)
		now.hold = anchor.global_transform if anchor else solid.global_transform
		pictures.clear()
		await get_tree().physics_frame
		await get_tree().physics_frame
		check("the hand itself is in its hold of %s at once" % what, solid.global_transform.is_equal_approx(now.hold if anchor else reach))
		await wait.call(.3)
		now.shut = pose.duplicate()
		if locks:
			var way := reach.origin.distance_to(now.hold.origin)
			var slides: Array = left.call(1, way)
			check("premise: its hold is %.3f m from where the hand was, and its fingers are shut on it" % way, way > .01 and curl.size() == 4)
			check("and what you see of it slides there in 3 or 4 pictures (%s)" % [slides], soft.call(slides, 2, 4, .65))
		check("then it is drawn just where the hand is", skin.transform.is_equal_approx(Transform3D.IDENTITY))
		pictures.clear()
		var held: Transform3D = now.hold
		now.hold = solid.global_transform if not locks else reach      # from here on: how far it is from the real hand
		grabber.release(c)
		await wait.call(.3)
		if locks:
			var back: Array = left.call(1, reach.origin.distance_to(held.origin))
			check("let go, what you see of it glides back to the real hand in 5 or 6 pictures (%s)" % [back], soft.call(back, 4, 6, .55))
		now.hold = held
		var whole: float = off.call(now.shut, now.open)
		var opens: Array = left.call(0, whole)
		check("it lets go of %s: the fingers open in a tenth of a second (%s)" % [what, opens], whole > .5 and soft.call(opens, 4, 8, .4))
		check("and hold nothing", wrap.curl.is_empty() and same.call(pose, now.open))
		take.call()
		await wait.call(.3)
		check("the next hold is the same", same.call(pose, now.shut) and wrap.curl == curl)
		grabber.release(c)
		await wait.call(.04)
		var half: float = off.call(pose, now.open) / off.call(now.shut, now.open)
		take.call()
		check("a hand that is still opening takes hold at once", grabber.holding.has(c) and wrap.curl == curl and (not locks or grabber.anchor_of(c).global_transform.is_equal_approx(now.hold)))
		await wait.call(.3)
		check("with its fingers %.2f shut, and shuts them on it as ever" % half, half > .2 and half < .95 and same.call(pose, now.shut))
		grabber.release(c)
		await wait.call(.3)
		check("and nothing is left to move", wrap.get("_opens") == 0.0 and wrap.get("_slides") == 0.0)
		if locks:       # a hand that lets go and is gone at 3 m/s: what you see of it is not left behind
			take.call()
			await wait.call(.3)
			grabber.release(c)
			var way := held.origin.distance_to(reach.origin)
			var lags := []
			for i in 14:
				c.global_position += reach.basis.z * .05
				await get_tree().process_frame
				lags.append((skin.global_transform * rest).origin.distance_to(c.global_position))
			check("pulled away at 3 m/s it is never further behind than it was from its hold, and one step (%.3f m, then %.3f)" % [lags.max(), lags.back()],
					lags.max() < way + .12 and lags.slice(8).max() < .11)
			await wait.call(.1)
		body.free()
	await _glide_checks(c, wrap, reach)
	Engine.max_fps = 0
	skeleton.skeleton_updated.disconnect(draw)


# From the skin of a hand to the hand itself, with nothing sliding: how XR Tools hangs the model on it.
func _rest_of(c: XRController3D, skeleton: Skeleton3D) -> Transform3D:
	var model := Hands.model(c)
	return (model._transform * model.global_transform.affine_inverse() * skeleton.global_transform).affine_inverse()


# A hand that was shut round a bar or on a knob glides round it as it lets go, if its open fingers would go through it.
func _glide_checks(c: XRController3D, wrap: FingerWrap, reach: Transform3D) -> void:
	var bar := MeshInstance3D.new()
	bar.mesh = CylinderMesh.new()
	bar.mesh.top_radius = .012
	bar.mesh.bottom_radius = .012
	bar.mesh.height = .2
	add_child(bar)
	bar.global_position = reach * Vector3(0, 0, -.06)
	var drawn: RefCounted = wrap.get("_drawn")
	var hold := Holdable.new()
	hold.part = bar
	bar.add_child(hold)
	c.global_transform = reach
	Hands.collision_hand(c).global_transform = reach
	var at := wrap.fit(hold, reach)
	check("a hand shuts round what is drawn of a bar (%s, %s)" % [drawn.what, wrap._fit], drawn.what == "wrap" and wrap._fit.size() == 4)
	var past: Vector3 = drawn.way_out(bar, at, reach, reach.basis)
	check("its way back goes off the back of the hand, not through the bar (%s)" % past, past != Vector3.ZERO)
	var off := reach.translated(reach.basis.z * .1)
	check("a straight way back is taken if it is clear", drawn.way_out(bar, off, reach.translated(reach.basis.z * .15), reach.basis) == Vector3.ZERO)
	bar.mesh.top_radius = .02          # and now a knob, whose stem comes toward the hand
	bar.mesh.bottom_radius = .02
	bar.mesh.height = .026
	bar.global_transform = reach * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, -.03, -.16))
	at = wrap.fit(hold, reach)
	past = drawn.way_out(bar, at, reach, reach.basis)
	check("it pinches a knob (%s), and its way back goes past it (%s)" % [drawn.what, past], drawn.what == "pinch" and past != Vector3.ZERO)
	wrap.open()
	# Taken and let go in earnest. The hand's body goes back at once, in the middle of a picture: that picture still shows the
	# hand at its hold, and each one after it a little nearer to the real hand.
	var skeleton := wrap.get_skeleton()
	var skin: MeshInstance3D = skeleton.find_children("*", "MeshInstance3D", false)[0]
	var rest := _rest_of(c, skeleton)
	var ways := []
	var draw := func() -> void: ways.append((skin.global_transform * rest).origin)
	await get_tree().create_timer(.2).timeout
	grabber.take(c, hold)
	await get_tree().create_timer(.3).timeout
	var from := (skin.global_transform * rest).origin
	var far := from.distance_to(reach.origin)
	await get_tree().process_frame      # as in play: before the picture is made, and after the step of the physics
	skeleton.skeleton_updated.connect(draw)
	grabber.release(c)
	await get_tree().create_timer(.3).timeout
	skeleton.skeleton_updated.disconnect(draw)
	var first: float = from.distance_to(ways[0]) if ways else INF
	check("premise: its hold on the knob is %.3f m from the real hand" % far, far > .02)
	check("let go of something fixed, the first picture still shows the hand at its hold (%.3f m off), and at the end it is with the real one" % first,
			first < far * .4 and ways[-1].distance_to(reach.origin) < .001)
	bar.free()


# What a lamp's behaviour reads from the app: the house, for House.light.
class FakeApp extends Node:
	var house := House.new()

	# These fixtures skip House.build(). Give its two room helpers their
	# normal owner so freeing the house also frees the view and sound walls.
	func _init() -> void:
		house.add_child(house.view)
		house.add_child(house.walls)


# A box mesh in a colour, as the house paints what it loads.
func _painted(parent: Node, part_name: String, size: Vector3, at: Vector3, colour: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = BoxMesh.new()
	(mi.mesh as BoxMesh).size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = colour
	mi.set_surface_override_material(0, paint)
	parent.add_child(mi)
	mi.position = at
	return mi


# Behaviour "lamp", on two lamps built as a room's spec would make them: a ceiling lamp with a pull chain,
# and a floor lamp with a push button and a shade. Fingertips are fake, as in the button checks.
func _lamp_checks() -> void:
	var app := FakeApp.new()
	add_child(app)
	var room := Node3D.new()
	room.position = Vector3(8, 0, 0)
	add_child(room)
	var wall := _painted(room, "wall", Vector3(3, 2.4, 0.1), Vector3(0, 1.2, -2), Color(0.7, 0.6, 0.9))
	var lit_wall := (wall.get_surface_override_material(0) as BaseMaterial3D).albedo_color

	var ceiling := _painted(room, "ceiling lamp", Vector3(0.4, 0.14, 0.4), Vector3(0, 2.37, 0), Color(0.8, 0.8, 0.8))
	var ball := _painted(ceiling, "moving pull chain", Vector3.ONE * 0.025, Vector3(0, -0.41, 0), Color(0.8, 0.65, 0.2))
	var cord := _painted(ceiling, "moving pull chain cord", Vector3(0.003, 0.33, 0.003), Vector3(0, -0.23, 0), Color(0.8, 0.65, 0.2))
	var chain := PushButton.new()
	ball.add_child(chain)
	chain.build(Vector3.DOWN, 0.045)
	var lamp: Node3D = load("res://behaviours/lamp.gd").new()
	lamp.set_meta("room", room)
	add_child(lamp)
	lamp.setup(ceiling, app)
	check("a ceiling lamp starts on, and glows", lamp.on and lamp.lights_room and ceiling.material_override is ShaderMaterial)
	check("its cord rides on the chain's ball", cord.get_parent() == ball)

	# The chain is pulled by a hand that takes its ball, and by nothing else (review card 14).
	var top := ball.global_position + Vector3.UP * 0.0125   # the top of the ball
	var at_ball := ball.global_position
	var away := at_ball + Vector3(0.6, 0, 0)
	var cord_was := cord.global_position
	var pulls := [0]
	chain.pressed.connect(func(_hand): pulls[0] += 1)
	check("a lamp's chain is worked only by a hand that takes it", chain.by_grab and chain.grip != null and chain.grip.small())
	PushButton.fake_tips = [[top + Vector3.UP * 0.03, top + Vector3.UP * 0.03]]
	await _frames(3)
	PushButton.fake_tips = [[top + Vector3.DOWN * 0.045, top + Vector3.DOWN * 0.045]]
	await _frames(3)
	check("a fingertip coming down over the chain's ball doesn't pull it", lamp.on and is_zero_approx(chain.depth) and pulls[0] == 0)
	PushButton.fake_tips = []
	_squeeze(left_hand, away, false)
	_squeeze(left_hand, away, true)
	_squeeze(left_hand, at_ball, true, 0.3)   # shut for a third of a second, then swept onto the ball
	await _frames(2)
	check("a hand already shut, brushing past the ball, doesn't take it", chain.grip.holder == null and pulls[0] == 0)
	_squeeze(left_hand, away, false)
	_squeeze(left_hand, away, true)
	_squeeze(left_hand, at_ball, true, 0.2)   # the ordinary reach: the hand shuts as it arrives
	check("a hand that shuts a fifth of a second before it is on the ball takes it", chain.grip.holder == left_hand and pulls[0] == 0)
	_squeeze(left_hand, at_ball, false)
	var big := _loose_cube(at_ball + Vector3(0.6, 0.5, 0))   # a 10 cm cube: not small
	_squeeze(left_hand, away, false)
	_squeeze(left_hand, away, true)
	_squeeze(left_hand, big.global_position, true, 0.3)
	check("the same shut hand still takes a thing as big as a hand", (big.get_meta("holdable") as Carried).holder == left_hand)
	_squeeze(left_hand, away, false)
	big.free()
	_squeeze(left_hand, at_ball, false)
	_squeeze(left_hand, at_ball, true)
	check("a squeeze begun on the ball takes it", chain.grip.holder == left_hand)
	_squeeze(left_hand, at_ball + Vector3.DOWN * 0.045, true)
	await _frames(3)
	var dark := (wall.get_surface_override_material(0) as BaseMaterial3D).albedo_color
	check("pulled down, the chain switches the lamp off and darkens the room", not lamp.on and ceiling.material_override == null and dark.v < lit_wall.v * 0.7)
	if Settings.pc_detail:
		var half := (cord as MeshInstance3D).get_aabb().size.y * .5
		var anchor: Vector3 = cord.to_global(Vector3.UP * half)
		var end: Vector3 = cord.to_global(Vector3.DOWN * half)
		check("the socket stays fixed while the pull feeds out 45 mm",
				anchor.distance_to(cord_was + Vector3.UP * half) < .001
				and end.distance_to(cord_was + Vector3.DOWN * (half + .045)) < .001
				and ball.global_position.distance_to(at_ball + Vector3.DOWN * .045) < .001)
	else:
		check("and the chain goes down, cord and all (%.3f m)" % (cord_was.y - cord.global_position.y), cord_was.y - cord.global_position.y > 0.035)
	_squeeze(left_hand, at_ball + Vector3.DOWN * 0.045, false)   # let go at the bottom of the pull
	await _frames(6)
	check("let go, it springs back up", is_zero_approx(chain.depth) and cord.global_position.is_equal_approx(cord_was) and not lamp.on)
	# The hand that pulled is now under the ball, and goes back up past it: its fingers must not pull it again.
	for i in 12:
		var tip := at_ball + Vector3.DOWN * (0.06 - 0.01 * i)
		PushButton.fake_tips = [[tip, tip]]
		await _frames(1)
	PushButton.fake_tips = []
	await _frames(3)
	check("one pull is one click: the hand going back up past the ball pulls nothing (%d)" % pulls[0], pulls[0] == 1 and not lamp.on)
	_squeeze(left_hand, at_ball, false)
	_squeeze(left_hand, at_ball, true)
	_squeeze(left_hand, at_ball + chain._into * chain.travel, true)
	await _frames(3)
	_squeeze(left_hand, at_ball + chain._into * chain.travel, false)
	await _frames(6)
	check("pulled again, the lamp and the room light up", pulls[0] == 2 and lamp.on and (wall.get_surface_override_material(0) as BaseMaterial3D).albedo_color.is_equal_approx(lit_wall))
	_squeeze(left_hand, away, false)
	app.house.light(room, false)   # as the room's light switch does
	check("the room's lights switched off elsewhere put the ceiling lamp out too", not lamp.on and ceiling.material_override == null)
	app.house.light(room, true)
	check("and switched on, light it again", lamp.on and ceiling.material_override is ShaderMaterial)
	lamp.hit(null, ceiling.global_position + Vector3(0.15, 0, 0), 3.0)
	check("a thing thrown at the shade doesn't switch it", lamp.on)
	lamp.hit(null, cord.global_position + Vector3(0.01, 0.1, 0), 3.0)
	await _frames(3)
	check("one thrown at the chain pulls it (%.3f m down)" % chain.depth, not lamp.on and chain.depth > 0.03)
	lamp.hit(null, cord.global_position, 3.0)
	check("and the same throw striking again doesn't pull it twice", not lamp.on)
	await get_tree().create_timer(lamp.PULLED + 0.1).timeout
	check("and the chain comes back up", is_zero_approx(chain.depth))
	lamp.tidy()
	check("tidied, the lamp is on and the room lit again", lamp.on and (wall.get_surface_override_material(0) as BaseMaterial3D).albedo_color.is_equal_approx(lit_wall))

	var floor_lamp := _painted(room, "floor lamp", Vector3(0.05, 1.4, 0.05), Vector3(1, 0.7, 0), Color(0.4, 0.2, 0.4))
	var shade := _painted(floor_lamp, "lamp shade", Vector3(0.4, 0.3, 0.4), Vector3(0, 0.6, 0), Color(0.6, 0.2, 0.1))
	var knob := _painted(floor_lamp, "moving lamp button", Vector3(0.014, 0.024, 0.024), Vector3(0.032, 0.3, 0), Color(0.9, 0.3, 0.2))
	var button := PushButton.new()
	knob.add_child(button)
	button.build(Vector3.LEFT, 0.008)
	var other: Node3D = load("res://behaviours/lamp.gd").new()
	other.set_meta("room", room)
	add_child(other)
	other.setup(floor_lamp, app)
	check("a floor lamp starts off, and its shade is what glows", not other.on and other.glows == [shade])
	var face := knob.global_position + Vector3.RIGHT * 0.007
	PushButton.fake_tips = [[face + Vector3.LEFT * 0.008, face + Vector3.LEFT * 0.008]]
	await _frames(3)
	check("its button pressed, the shade glows and the stem doesn't", other.on and shade.material_override is ShaderMaterial and floor_lamp.material_override == null)
	check("and the room's lights are left alone", lamp.on and (wall.get_surface_override_material(0) as BaseMaterial3D).albedo_color.is_equal_approx(lit_wall))
	app.house.light(room, false)
	check("the room going dark leaves a floor lamp lit", other.on and shade.material_override is ShaderMaterial)
	var dim: Variant = (shade.material_override as ShaderMaterial).get_shader_parameter("tint")
	check("and its shade still takes the dark room's light, as the wall does (%s)" % [dim], dim is Color and (dim as Color).v < 0.8)
	app.house.light(room, true)
	var glow := shade.material_override as ShaderMaterial
	check("it glows in its own colour pushed toward lamplight", (glow.get_shader_parameter("colour") as Color).is_equal_approx(Color(0.6, 0.2, 0.1)))
	# Playtest: a red shade lit went "from this red looking lamp to pure white". Lamplight through red cloth is red.
	var through: Variant = glow.get_shader_parameter("light")
	check("the light through a red shade is a warm red, not white (%s)" % [through],
			through is Color and (through as Color).r > 0.9 and (through as Color).g < 0.6 and (through as Color).b < (through as Color).g)
	PushButton.fake_tips = []
	await _frames(3)
	check("let go, it stays on", other.on)
	other.tidy()
	check("tidied, it is off again", not other.on and shade.material_override == null)
	room.free()
	lamp.free()
	other.free()
	app.house.free()
	app.free()


# A door in a doorway, as the build makes it: the gym's, loaded from the built gym (tools/build.py gym)
# well away from everything else. A hand opens it by its knob, it latches when pushed shut, a shut door
# stops a walking body and an open one lets it through, and its lock keeps it shut.
func _door_checks() -> void:
	if not ResourceLoader.exists("res://generated/gym/room.glb"):
		print("DOOR checks skipped: the gym isn't built (python tools/build.py gym)")
		return
	var app := FakeApp.new()
	add_child(app)
	var house := app.house
	house.position = Vector3(20, 0, 20)
	add_child(house)
	house._solids = Node3D.new()
	house.add_child(house._solids)
	house._load_room("gym", app)
	await _frames(2)
	var door: Door = null
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Door:
			door = h
	check("the gym has a door with two knobs and a lock", door != null and door.knobs.size() == 2 and door.lock != null)
	if door == null or door.lock == null:
		return
	check("it stops the body, thrown things swing it, and hands don't bump it (it turns out of their way)", door.body.collision_layer & Layers.DOORS != 0 and door.body.collision_layer & Layers.HINGED != 0 and door.body.collision_mask & Layers.HANDS == 0)
	check("it starts shut and latched, and costs nothing standing so", absf(door.angle()) < 0.001 and door.body.freeze and not door.is_physics_processing())
	var knob: Node3D = door.knobs.filter(func(k: Node3D) -> bool: return String(k.name).ends_with("knob"))[0]
	var at: Vector3 = knob.global_position
	var heard := []
	door.shut.connect(func(): heard.append("shut"))
	var round_to := func(degrees: float) -> Vector3:   # where the hand on the knob is with the door open that far
		return door._pivot + Basis(door._axis, deg_to_rad(degrees)) * (at - door._pivot)

	await _knock_checks(door, at)

	var cues: Array[String] = []
	var listen := func(node: Node) -> void:
		if node is AudioStreamPlayer3D and node.stream:
			var cue: String = node.stream.resource_path.get_file().get_basename()
			if cue.begins_with("door_"):
				cues.append(cue.get_slice("_take", 0))
	get_tree().node_added.connect(listen)

	await _hold(at + Vector3(0, 0.3, 0), false, 2)
	await _hold(at + Vector3(0, 0, -0.2), false, 2)
	check("a hand beside the shut door, off its knob, doesn't take it", door.reach(at + Vector3(-0.3, 0, -0.05)) > door.within)
	await _hold(at, true, 2)
	check("a hand takes the door by its knob", door.holder == left_hand)
	for i in 30:
		await _hold(round_to.call(2.0 * (i + 1)), true, 1)
	await _frames(15)
	check("the handle turns once and the hinge stays quiet throughout the swing", cues == ["door_unlatch"])
	check("the door swings open with the hand, to %.0f degrees" % rad_to_deg(door.angle()), absf(rad_to_deg(door.angle()) - 60) < 5)
	await _hold(round_to.call(170), true, 40)
	check("it opens no further than its stop, is at %.0f" % rad_to_deg(door.angle()), rad_to_deg(door.angle()) < 103 and rad_to_deg(door.angle()) > 95)
	await _hold(round_to.call(3), true, 50)
	await _hold(round_to.call(3), false, 60)
	check("a gentle close plays one wooden latch", cues == ["door_unlatch", "door_latch"])
	door.closing_speed = Door.SLAM_SPEED + 1.0
	door._on_door_shut()
	check("a hard close plays a slam without a second latch", cues == ["door_unlatch", "door_latch", "door_slam"])
	check("pushed nearly shut and let go, it latches, is at %.1f" % rad_to_deg(door.angle()), absf(door.angle()) < 0.001 and door.body.freeze and heard == ["shut"])
	await _hold(at + Vector3(0, 0, -0.4), false, 2)

	# A body walking south at the doorway: the shut door stops it; open, it walks on into the alcove.
	var walker := CharacterBody3D.new()
	walker.collision_layer = 1 << 19   # the player's body, as XR Tools has it
	walker.collision_mask = 1023
	var capsule := CollisionShape3D.new()
	capsule.shape = CapsuleShape3D.new()
	capsule.shape.radius = 0.12
	capsule.shape.height = 1.6
	walker.add_child(capsule)
	add_child(walker)
	var start := Vector3(at.x - 0.3, 0.85, at.z - 0.6)
	var walk := func(frames: int) -> void:
		for i in frames:
			await get_tree().physics_frame
			walker.velocity = Vector3(0, 0, 1.2)
			walker.move_and_slide()
	walker.global_position = start
	await walk.call(80)
	var face := door.body.global_position.z   # the door's face toward the gym... and its hinge
	check("a shut door stops the walking body (it is %.2f m short of the doorway's far side)" % (at.z + 0.1 - walker.global_position.z), walker.global_position.z < at.z + 0.05)
	door.set_angle(deg_to_rad(95.0))
	walker.global_position = start
	await walk.call(80)
	check("through an open one it walks on (%.2f m past the door)" % (walker.global_position.z - face), walker.global_position.z > face + 0.5)
	walker.queue_free()

	# The lock: a thumb-turn above the knob. Turned, it keeps the shut door shut; turned back, it opens.
	door.set_angle(0.0)
	await _frames(2)
	var lock := door.lock
	var turn_axis: Vector3 = ((lock.part.get_parent() as Node3D).global_basis * (lock._rest * lock.axis)).normalized()
	var twist := func(degrees: float) -> void:
		left_hand.global_basis = Basis.IDENTITY
		await _hold(lock.part.global_position, true, 3)
		left_hand.global_basis = Basis(turn_axis, deg_to_rad(degrees))
		await _frames(3)
		await _hold(lock.part.global_position, false, 2)
		left_hand.global_basis = Basis.IDENTITY
	left_hand.global_position = lock.part.global_position
	check("a hand at the thumb-turn takes the thumb-turn, not the door", grabber.nearest(left_hand) == lock)
	await twist.call(70)
	check("the thumb-turn turns to locked (%.0f degrees)" % rad_to_deg(lock.angle), door.locked() and is_equal_approx(lock.angle, lock.high))
	await _hold(at, true, 2)
	get_tree().node_added.disconnect(listen)
	check("the locked knob gives a rattle", not cues.is_empty() and cues.back() == "door_rattle")
	check("the locked door's knob is still taken", door.holder == left_hand)
	for i in 30:
		await _hold(round_to.call(2.0 * (i + 1)), true, 1)
	check("but the door stays shut (%.1f degrees)" % rad_to_deg(door.angle()), absf(door.angle()) < 0.001 and door.body.freeze)
	await _hold(round_to.call(60), false, 2)
	await _hold(at + Vector3(0, 0, -0.4), false, 2)
	await twist.call(-70)
	check("turned back, it is unlocked (%.0f degrees)" % rad_to_deg(lock.angle), not door.locked())
	await _hold(at, true, 2)
	for i in 20:
		await _hold(round_to.call(2.0 * (i + 1)), true, 1)
	await _frames(10)
	check("and the door opens again (%.0f degrees)" % rad_to_deg(door.angle()), rad_to_deg(door.angle()) > 30)
	await _hold(round_to.call(40), false, 2)
	await _frames(200)   # let go swinging, it slows, and once still for half a second its body sleeps
	check("left standing open, at rest, it does no work each frame (asleep %s, working %s, %d hands passing, turning %.4f)" % [door.body.sleeping, door.is_physics_processing(), door._passing.size(), door.body.angular_velocity.length()],
			door.body.sleeping and not door.is_physics_processing())
	var resting := door.angle()
	door.body.apply_torque_impulse(door._axis * 0.3)   # a push
	await _frames(5)
	check("a push wakes it and it swings on (%.0f to %.0f degrees)" % [rad_to_deg(resting), rad_to_deg(door.angle())],
			door.is_physics_processing() and door.angle() > resting + 0.02)
	await twist.call(0)
	lock.turn_to(lock.high)
	door.tidy()
	check("tidying shuts it and unlocks it", absf(door.angle()) < 0.001 and not door.locked())

	# As a car's door has it on the road: shut fast with no lock turned, and with sounds of its own.
	cues.clear()
	get_tree().node_added.connect(listen)
	door.bolted = true
	door.cues.rattle = "door_latch"   # any other recording of a door, so `listen` hears it
	await _hold(at, true, 2)
	for i in 20:
		await _hold(round_to.call(2.0 * (i + 1)), true, 1)
	get_tree().node_added.disconnect(listen)
	check("a bolted door stays shut, and rattles with its own sound %s" % [cues], door.locked() and absf(door.angle()) < 0.001 and cues == ["door_latch"])
	await _hold(round_to.call(40), false, 2)
	await _hold(at + Vector3(0, 0, -0.4), false, 2)
	door.bolted = false
	check("and is free again", not door.locked())
	await _drawer_checks(house)
	await _wheel_checks()
	house.queue_free()
	app.queue_free()

# Knocking (review card 1): a rap on a shut door knocks, louder for a harder rap, with a tick in the hand.
# The door stays latched. A slow touch, or a hand going to the knob, is no knock. `knob`: where a knob is.
# The fake hand gets one ball, as a real hand has three (Hands.add_pusher); the test tells the door a hand
# is near each physics step, as Player does.
func _knock_checks(door: Door, knob: Vector3) -> void:
	var seen := Node3D.new()
	left_hand.add_child(seen)
	var ball := Node3D.new()
	ball.add_to_group(Hands.PUSHERS)
	seen.add_child(ball)
	var knocks := []
	door.knocked.connect(func(how_hard: float): knocks.append(how_hard))
	var out: Vector3 = door._face * (1.0 if door._out_of_face(knob, 0.0) > 0.0 else -1.0)   # out of the door, on the knob's side
	var panel := door._middle() + Vector3(0, 0.35, 0)   # the middle of the door, above the knob
	# The hand comes straight at the face from 30 cm off, `a_step` metres each physics step, goes on `past`
	# metres beyond the door's middle (your real hand goes through a shut door), and is drawn back out.
	var rap := func(on: Vector3, a_step: float, past := 0.04) -> void:
		left_hand.global_position = on + out * 0.3
		for way: float in [-1.0, 1.0]:
			for i in int((0.3 + past) / a_step):
				await _frames(1)
				left_hand.global_position += out * a_step * way
				door.feel()
		await _frames(1)
	Haptics.clear_recorded()
	Haptics.recording = true
	await rap.call(panel, 0.004)   # a quarter of a metre a second
	check("a hand that comes slowly to a door doesn't knock", knocks.is_empty())
	await rap.call(panel, 0.02)   # 1.2 metres a second
	check("a rap on a shut door knocks, once: drawing the hand back is no second knock (%s)" % [knocks], knocks.size() == 1 and knocks[0] > 0.1 and knocks[0] < 0.6)
	check("with a tick in the hand that rapped", Haptics.recorded.any(func(pulse: Dictionary) -> bool: return pulse.hand == left_hand))
	check("and the door stays shut and latched", absf(door.angle()) < 0.001 and door.body.freeze)
	await _frames(10)
	await rap.call(panel, 0.05)   # 3 metres a second
	check("a harder rap is a louder knock (%s)" % [knocks], knocks.size() == 2 and knocks[1] > knocks[0] + 0.3)
	await _frames(10)
	for i in 3:
		await rap.call(panel, 0.02, 0.0)
	check("knock, knock, knock is three knocks (%d)" % (knocks.size() - 2), knocks.size() == 5)
	await _frames(10)
	await rap.call(panel, 0.02, 0.15)   # the hand goes right through the door and out the far side, and comes back
	check("a hand that goes right through and comes back knocks once (%d)" % (knocks.size() - 5), knocks.size() == 6)
	await _frames(10)
	left_hand.global_position = panel + out * 0.3
	await _frames(1)
	door.feel()
	left_hand.global_position = panel - out * 0.3   # in one step: a snap turn, not a rap
	await _frames(1)
	door.feel()
	left_hand.global_position = panel - out * 0.25
	await _frames(1)
	door.feel()
	check("a hand that jumps across the door doesn't knock", knocks.size() == 6)
	await _frames(10)
	await rap.call(knob, 0.02)
	check("a hand going to the knob as fast doesn't knock", knocks.size() == 6)
	await _frames(10)
	var cube := _loose_cube(panel + out * 2.0)
	door.hit.emit(cube, panel, 2.0)   # as a thing in the hand, or thrown, strikes it (Holdable.strike)
	check("a thing rapped on the door knocks too", knocks.size() == 7 and absf(door.angle()) < 0.001 and door.body.freeze)
	Haptics.recording = false
	cube.free()
	seen.free()
	left_hand.global_position = knob + Vector3(0, 0.3, 0)


# The gym's chest of drawers, as the build makes it, with a block lying in its top drawer. A hand pulls
# the drawer out by its front: the block rides along, and the drawer stops at its end. The block taken
# out and dropped back in lies in it again, and the drawer pushed nearly shut closes and stays shut.
func _drawer_checks(house: House) -> void:
	var drawer: Slide = null
	var block: Carried = null
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Slide and h.part.name == "chest drawer 1":
			drawer = h
		elif h is Carried and h.looks and h.looks.name == "drawer block":
			block = h
	check("the gym has a chest of drawers with a block in the top one", drawer != null and block != null and block.seat == drawer)
	if drawer == null or block == null:
		return
	check("a drawer starts shut and costs nothing standing so", absf(drawer.offset()) < 0.001 and drawer.body.freeze and not drawer.is_physics_processing())
	check("it runs out most of the chest's depth (%.2f m)" % drawer.high, drawer.high > 0.25 and drawer.high < 0.4)
	var heard := []
	drawer.opened.connect(func(): heard.append("opened"))
	drawer.shut.connect(func(): heard.append("shut"))
	var axis: Vector3 = drawer._axis
	var pull: Vector3 = drawer.part.global_position + axis * 0.03   # on its pull
	var home := block.body.global_position
	check("the block cannot be taken through a shut drawer", not block.takeable(left_hand))
	check("a hand on the chest's top, back from the drawer's front, doesn't take it", drawer.reach(pull - axis * 0.15 + Vector3(0, 0.12, 0)) > drawer.within)

	await _hold(pull, true, 2)
	check("a hand takes the drawer by its front", drawer.holder == left_hand)
	for i in 20:
		await _hold(pull + axis * 0.01 * (i + 1), true, 1)
	await _frames(15)
	check("the drawer follows the hand out, to %.2f m" % drawer.offset(), absf(drawer.offset() - 0.2) < 0.02)
	check("the block in it rode along (%.2f m)" % (block.body.global_position - home).dot(axis), (block.body.global_position - home).distance_to(axis * drawer.offset()) < 0.01)
	for i in 10:
		await _hold(pull + axis * (0.2 + 0.05 * (i + 1)), true, 1)
	await _frames(15)
	check("it stops at its end, at %.3f m" % drawer.offset(), absf(drawer.offset() - drawer.high) < 0.01)
	check("the block is within reach once the drawer exposes it", block.takeable(left_hand))
	check("and knocked there", drawer._knocked)
	check("the block is still in it", (block.body.global_position - home).distance_to(axis * drawer.offset()) < 0.01 and block.body.freeze)
	await _hold(pull + axis * 0.7, false, 2)
	check("opened was sent", heard == ["opened"])
	await _frames(60)
	check("left standing open, at rest, it does no work each frame (asleep %s, working %s, moving %.4f)" % [drawer.body.sleeping, drawer.is_physics_processing(), drawer.body.linear_velocity.length()],
			drawer.body.sleeping and not drawer.is_physics_processing())

	# Taken out of the drawer, and dropped back in: it lies in the drawer and rides along again.
	var block_at := block.body.global_position
	left_hand.global_position = block_at
	check("a hand on the block takes the block, not the drawer", grabber.nearest(left_hand) == block)
	await _hold(block_at, true, 2)
	await _hold(block_at + Vector3(0, 0.15, 0), true, 20)
	check("the block comes out of the drawer", block.seat == null and block.body.global_position.y > block_at.y + 0.1)
	await _hold(block_at + Vector3(0, 0.1, 0), false, 60)
	check("dropped back in, it lies in the drawer (%.3f m above where it was)" % (block.body.global_position.y - block_at.y), block.seat == drawer and absf(block.body.global_position.y - block_at.y) < 0.02)
	var in_drawer := block.body.global_position - drawer.body.global_position
	await _hold(pull + axis * drawer.offset() + Vector3(0, 0.3, 0), false, 2)

	var front: Vector3 = drawer.part.global_position + axis * 0.03
	await _hold(front, true, 2)
	check("a hand takes the open drawer", drawer.holder == left_hand)
	for i in 15:
		await _hold(front - axis * (drawer.high - 0.01) * (i + 1) / 15.0, true, 1)
	await _frames(20)
	await _hold(front - axis * (drawer.high - 0.01), false, 60)
	check("pushed nearly shut and let go, it shuts and stays (%.3f m)" % drawer.offset(), absf(drawer.offset()) < 0.001 and drawer.body.freeze and heard.back() == "shut")
	check("the block went in with it, without jamming", (block.body.global_position - drawer.body.global_position).distance_to(in_drawer) < 0.01)
	check("shut, it does no work each frame", not drawer.is_physics_processing())
	drawer.set_offset(0.2)
	get_tree().call_group(Holdable.GROUP, "tidy")
	await _frames(2)
	check("tidying shuts it and puts the block back", absf(drawer.offset()) < 0.001 and block.body.global_position.distance_to(home) < 0.001 and block.seat == drawer)
	await _hold(pull + Vector3(0, 0.5, 0), false, 2)


# A sliding panel 60 cm wide, as a closet door: it runs 50 cm sideways, on a prop turned by `turn`.
func _slide_checks(turn: float) -> void:
	var prop := Node3D.new()
	add_child(prop)
	prop.global_transform = Transform3D(Basis(Vector3.UP, turn), Vector3(-8, 1, 8))
	var panel := MeshInstance3D.new()
	panel.mesh = BoxMesh.new()
	panel.mesh.size = Vector3(0.6, 1.0, 0.03)
	prop.add_child(panel)
	var slide := Slide.new()
	panel.add_child(slide)
	slide.build(Vector3.RIGHT, 0.5, 0.0, [], self)
	var side: Vector3 = prop.global_basis * Vector3.RIGHT
	var at := prop.global_position + prop.global_basis * Vector3(0, 0, 0.03)   # on its face
	var label := " (prop turned %d)" % roundi(rad_to_deg(turn))
	await _hold(at, true, 2)
	check("a hand takes a sliding door anywhere on its face" + label, slide.holder == left_hand)
	await _hold(at + side * 0.3 + prop.global_basis * Vector3(0, 0.2, 0.2), true, 40)   # off its line: only the part along it counts
	check("it follows the hand along its line only, to %.2f m" % slide.offset() + label,
			absf(slide.offset() - 0.3) < 0.02 and slide.body.global_position.distance_to(prop.global_position + side * slide.offset()) < 0.005)
	check("the part you see went with it" + label, panel.global_position.distance_to(slide.body.global_position) < 0.005)
	await _hold(at + side * 0.9, true, 40)
	check("it runs no further than its end, is at %.3f" % slide.offset() + label, absf(slide.offset() - 0.5) < 0.01)
	await _hold(at - side * 0.4, true, 40)
	check("nor back past shut, is at %.3f" % slide.offset() + label, slide.offset() > -0.005)
	await _hold(at + side * 0.25, true, 40)
	for i in 4:   # a push at about 0.7 m/s, and let go: it runs on a little
		await _hold(at + side * (0.25 + 0.01 * (i + 1)), true, 1)
	await _hold(at + side * 0.29, false, 60)
	check("let go moving, it runs on a little and stops, at %.2f" % slide.offset() + label, slide.offset() > 0.31 and slide.offset() < 0.45 and slide.body.linear_velocity.length() < 0.01)
	slide.set_offset(0.02)
	await _frames(40)
	check("left nearly shut, it closes itself and stays" + label, absf(slide.offset()) < 0.001 and slide.body.freeze)
	prop.queue_free()


# A fan's blade 40 cm long that turns freely about its middle, on a prop turned by `turn`: lying flat
# like a ceiling fan's, or stood on its edge like a wheel on a wall. A hand turns it, lets go, and it
# spins on, slows and stops, and then does no work. A thrown thing sets it spinning again.
func _spin_checks(turn: float) -> void:
	var prop := Node3D.new()
	add_child(prop)
	prop.global_transform = Transform3D(Basis(Vector3.RIGHT, turn), Vector3(-8, 1.5, -8))
	var wheel := MeshInstance3D.new()
	wheel.mesh = BoxMesh.new()
	wheel.mesh.size = Vector3(0.4, 0.03, 0.08)
	prop.add_child(wheel)
	var spin := Spin.new()
	spin.drag = 2.0   # a stiff one, so the test is short
	wheel.add_child(spin)
	spin.build(Vector3.UP, Vector3.ZERO, self)
	var heard := []
	spin.spun.connect(func(how_fast: float): heard.append("spun %+.0f" % how_fast))
	spin.stopped.connect(func(): heard.append("stopped"))
	var label := " (prop turned %d)" % roundi(rad_to_deg(turn))
	# A point near its end, `degrees` round counter-clockwise, a little in front of its face.
	var rim := func(degrees: float) -> Vector3:
		return prop.global_transform * (Basis(Vector3.UP, deg_to_rad(degrees)) * Vector3(0.18, 0.03, 0))
	await _frames(10)   # adding its joint may wake it: a few still steps and it sleeps again
	check("a still blade sleeps and does no work" + label, spin.body.sleeping and not spin.is_physics_processing())

	await _hold(rim.call(0), true, 2)
	check("a hand takes the blade by its end" + label, spin.holder == left_hand)
	for i in 30:
		await _hold(rim.call(3.0 * (i + 1)), true, 1)
	await _frames(10)
	check("it turns with the hand, to %.0f degrees" % rad_to_deg(spin.angle()) + label, absf(rad_to_deg(spin.angle()) - 90) < 5)
	check("the part you see turned with it" + label, wheel.global_basis.is_equal_approx(prop.global_basis * Basis(Vector3.UP, spin.angle())) or
			(wheel.global_basis * Vector3.RIGHT).distance_to(prop.global_basis * Basis(Vector3.UP, spin.angle()) * Vector3.RIGHT) < 0.02)
	check("and turning it sent spun" + label, heard.size() == 1 and heard[0].begins_with("spun +"))
	for i in 20:   # a quick turn, ten degrees a step (about 12 radians a second), and let go
		await _hold(rim.call(90.0 + 10.0 * (i + 1)), true, 1)
	await _hold(rim.call(290.0), false, 1)
	check("let go turning, it spins on at the hand's speed (%.1f radians a second)" % spin.speed() + label, spin.speed() > 8.0 and spin.speed() < 16.0)
	check("and sends spun with it: %s" % [heard] + label, heard.size() == 2 and heard[1].begins_with("spun +"))
	_squeeze(left_hand, rim.call(0) + Vector3(0, 2, 0), false)   # the hand goes away
	var was := spin.angle()
	await _frames(36)
	check("half a second later it is still turning, slower (%.1f)" % spin.speed() + label, spin.speed() > 1.0 and spin.speed() < 8.0 and spin.angle() > was + 1.0)
	check("counting whole turns: %.1f turns so far" % (spin.angle() / TAU) + label, spin.angle() > TAU)
	await _frames(200)
	check("it comes to a stop: %s" % [heard] + label, heard.back() == "stopped" and absf(spin.speed()) < 0.01)
	check("stopped, it sleeps and does no work each frame" + label, spin.body.sleeping and not spin.is_physics_processing())
	spin.tidy()
	check("tidying puts it back as it was built" + label, spin.angle() == 0.0 and not spin.is_physics_processing() and
			(spin.body.global_basis * Vector3.RIGHT).distance_to(prop.global_basis * Vector3.RIGHT) < 0.001)

	# A ball thrown at the side of the blade pushes it round.
	var ball := RigidBody3D.new()
	ball.collision_layer = Layers.ITEMS
	ball.collision_mask = Layers.MOVING
	ball.gravity_scale = 0.0
	ball.mass = 1.0
	ball.continuous_cd = true
	var round_shape := CollisionShape3D.new()
	round_shape.shape = SphereShape3D.new()
	round_shape.shape.radius = 0.04
	ball.add_child(round_shape)
	add_child(ball)
	var on_rim: Vector3 = prop.global_transform * Vector3(0.17, 0, 0)
	var across: Vector3 = prop.global_basis * Vector3(0, 0, -1)   # the way its end goes counter-clockwise
	ball.global_position = on_rim - across * 0.3
	ball.linear_velocity = across * 4.0
	was = spin.angle()
	heard.clear()
	await _frames(20)
	check("a thrown thing sets it spinning (%.1f radians a second): %s" % [spin.speed(), heard] + label, spin.speed() > 0.5 and heard.size() == 1 and heard[0].begins_with("spun +"))
	ball.queue_free()
	await _frames(20)
	check("the way it was pushed (%.0f degrees on)" % rad_to_deg(spin.angle() - was) + label, spin.angle() > was + 0.2)
	spin.tidy()
	prop.queue_free()


# The gym's wheel on the west wall, as the build makes it: it ticks as it turns.
func _wheel_checks() -> void:
	var spin: Spin = null
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Spin and h.part.name == "moving wheel":
			spin = h
	check("the gym has a wheel that spins, with a ratchet's click", spin != null and spin.click == "spin_click")
	if spin == null:
		return
	await _frames(3)
	check("it starts still, and costs nothing standing so", spin.body.sleeping and not spin.is_physics_processing())
	var middle: Vector3 = spin.part.global_position
	var axis: Vector3 = spin._axis
	check("it turns about the line out of the wall", axis.is_equal_approx(Vector3.RIGHT))
	var rim := func(degrees: float) -> Vector3:   # a point on its rim, a little in front of it
		return middle + Basis(axis, deg_to_rad(degrees)) * Vector3(0, 0.18, 0) + axis * 0.03
	await _hold(rim.call(0), true, 2)
	check("a hand takes it by its rim", spin.holder == left_hand)
	var clicks := spin._click_at
	for i in 30:
		await _hold(rim.call(-4.0 * (i + 1)), true, 1)
	await _frames(10)
	check("it turns with the hand, to %.0f degrees" % rad_to_deg(spin.angle()), absf(rad_to_deg(spin.angle()) + 120) < 6)
	check("ticking past its teeth (%d)" % (clicks - spin._click_at), clicks - spin._click_at >= 3)
	await _hold(rim.call(-120), false, 2)
	await _hold(middle + Vector3(1, 0, 0), false, 2)
	spin.tidy()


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
	Haptics.recording = true
	Haptics.clear_recorded()
	_squeeze(left_hand, at, true)
	check("a hand takes a knob", knob.holder == left_hand)
	Haptics.clear_recorded()
	roll.call(10)
	check("a small twist strains it without a click", clicks == [] and absf(part.rotation.x - deg_to_rad(3.5)) < 0.01)
	var strain_pulses := Haptics.recorded.duplicate()
	check("straining a spring knob sends tension grain pulses", strain_pulses.size() >= 1 and strain_pulses[0].frequency >= 70.0)
	Haptics.clear_recorded()
	roll.call(25)
	check("a full twist clicks it one position on", clicks == [1] and absf(part.rotation.x - deg_to_rad(30)) < 0.01)
	check("clicking a spring knob fires a strong Quest-resonant spring snap",
			Haptics.recorded.size() >= 1 and Haptics.recorded[0].frequency >= 165.0 and Haptics.recorded[0].frequency <= 225.0
			and Haptics.recorded[0].strength >= 0.75 and Haptics.recorded[0].seconds >= 0.035)
	Haptics.recording = false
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


# What driving asks of the shared parts: a knob in a bend, a thing let go at speed, and what the Grabber has
# for a steering wheel. Being carried yourself, and a car's doors and lids on a base that moves, are in
# tests/town/drive/shared.gd. Keep this short: tools/test_godot.py ends the whole test after 20,000 frames.
func _ride_checks() -> void:
	_knob_in_a_bend_checks()
	await _let_go_at_speed_checks()
	_wheel_grip_checks()

	var file := Settings.file
	Settings.file = "user://ride-checks.cfg"
	var settings := Settings.new()
	check("nobody is driven gently who did not ask", not settings.gentle)
	settings.gentle = true
	settings.save()
	check("gentle survives a restart", Settings.new().gentle)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.file))
	Settings.file = file


# A dashboard and the hand on its knob go round a bend together. Then the hand really turns.
func _knob_in_a_bend_checks() -> void:
	for stops: bool in [false, true]:
		var dash := Node3D.new()
		add_child(dash)
		dash.global_transform = Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, -0.35), Vector3(-9, 1, 9))
		var part := Node3D.new()
		dash.add_child(part)
		part.rotation.y = 0.2
		var rest := part.basis
		var knob := Knob.new()
		knob.axis = Vector3.BACK
		part.add_child(knob)
		if stops:
			knob.low = 0.0
			knob.high = deg_to_rad(270)
			knob.turn_to(deg_to_rad(90))
			rest = part.basis
		var said := []
		knob.turned.connect(func(way: int): said.append(way))
		_squeeze(left_hand, part.global_position, true)
		var hand := dash.global_transform.affine_inverse() * left_hand.global_transform
		var most := 0.0
		for i in 45:
			dash.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(1)) * dash.global_basis, dash.global_position + Vector3(0.1, 0, 0))
			left_hand.global_transform = dash.global_transform * hand
			grabber._process(0.0)
			knob._process(0.0)
			most = maxf(most, rest.get_rotation_quaternion().angle_to(part.basis.get_rotation_quaternion()))
		check("a knob %s in a still hand does not turn with a bend of 45 degrees (%.2f)" % ["between stops" if stops else "with clicks", rad_to_deg(most)],
				knob.holder == left_hand and rad_to_deg(most) < 0.5 and said.is_empty())
		left_hand.global_basis = Basis(dash.global_basis * rest * Vector3.BACK, deg_to_rad(30)) * left_hand.global_basis
		grabber._process(0.0)
		knob._process(0.0)
		check("and then it still turns with the wrist", said == [1])
		_squeeze(left_hand, part.global_position, false)
		left_hand.global_basis = Basis.IDENTITY
		dash.free()


# Where a car keeps what is let go in it: it takes everything offered.
class Keeper extends Node:
	var kept := []
	func keep(thing: Carried) -> bool:
		kept.append(thing)
		return true


func _let_go_at_speed_checks() -> void:
	var at := Vector3(-30, 5, -30)
	var speed := Vector3(8, 0, -4)
	var cube := _loose_cube(at)
	var thing: Carried = cube.get_meta("holdable")
	await _hold(at, true, 3)
	var gripped := left_hand.global_transform.affine_inverse() * cube.global_transform
	var off := 0.0
	for i in 36:   # carried as Player.ride does it
		var d := Transform3D(Basis.IDENTITY, speed / 72)
		left_hand.global_position += speed / 72
		thing.ride(d)
		Player.rode_at = Engine.get_physics_frames()
		Player.ride_speed = speed
		off = maxf(off, cube.global_position.distance_to((left_hand.global_transform * gripped).origin))
		await _frames(1)
	check("carried along at 9 m/s, a thing stays in the hand (%.4f m off at most)" % off, off < 0.002 and thing.holder == left_hand)
	var from := cube.global_position
	Player.rode_at = Engine.get_physics_frames()
	await _hold(left_hand.global_position, false, 36)
	var went := (cube.global_position - from) / 0.5
	check("let go, it flies on as fast as you went (%.1f, %.1f of 8, -4)" % [went.x, went.z], absf(went.x - 8) < 0.7 and absf(went.z + 4) < 0.7 and cube.global_position.y < from.y - 0.5)

	await _hold(cube.global_position, true, 3)
	await _hold(at, true, 20)
	Player.rode_at = Engine.get_physics_frames() - 72   # the ride was a second ago,
	Player.moved_at = Engine.get_physics_frames()       # and this is what a ladder writes
	from = cube.global_position
	await _hold(at, false, 36)
	check("let go a second after the ride, it falls straight down", Vector2(cube.global_position.x - from.x, cube.global_position.z - from.z).length() < 0.01 and cube.global_position.y < from.y - 0.5)

	await _hold(cube.global_position, true, 3)
	await _hold(at, true, 15)
	var keeper := Keeper.new()
	add_child(keeper)
	Player.carrier = keeper
	Player.rode_at = Engine.get_physics_frames()
	_squeeze(left_hand, at, false)
	check("what you ride in is offered what you let go, and keeps it as it is", keeper.kept == [thing] and cube.linear_velocity.length() < 1.0)
	Player.carrier = null
	Player.rode_at = -10
	keeper.free()
	cube.free()


# A steering wheel, as far as the Grabber knows it: it rests in the hand after a tap, and hands over to a lever.
class Rim extends Holdable:
	var lever: Holdable
	func keeps_latched(held_for: float) -> bool:
		return held_for < 0.35
	func yields_to(_c: XRController3D) -> Holdable:
		return lever


func _wheel_grip_checks() -> void:
	var saved := [grabber.squeeze, grabber.grip, grabber.trigger_hold, grabber.trigger]
	var g_val := {}
	var t_val := {}
	grabber.squeeze = Hands.squeezing
	grabber.grip = func(c: XRController3D, th: float) -> bool: return float(g_val.get(c, 0.0)) > th
	grabber.trigger_hold = func(c: XRController3D, th: float) -> bool: return float(t_val.get(c, 0.0)) > th
	grabber.trigger = func(c: XRController3D) -> bool: return float(t_val.get(c, 0.0)) > 0.6
	grabber.set_grip_mode("grip_latch")
	var at := Vector3(-14, 1.2, 0)
	var radio := _thing("radio knob", at + Vector3(0, 0, -0.03))   # just behind the rim
	var lever := _thing("lever", at + Vector3(2, 0, 0))
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = Vector3(0.1, 0.1, 0.02)
	add_child(mesh)
	mesh.global_position = at
	var rim := Rim.new()
	rim.grip_only = true
	rim.latchable = true
	rim.priority = 1
	mesh.add_child(rim)
	left_hand.global_position = at
	var run := func(seconds: float) -> void:
		for i in roundi(seconds / 0.02):
			grabber._process(0.02)

	run.call(0.04)
	t_val[left_hand] = 1.0
	run.call(0.7)
	check("the trigger alone takes nothing at the rim, also not the knob behind it", grabber.held(left_hand) == null and radio.holder == null)
	check("a hand pulling a trigger is no fist", not grabber.closed_on_nothing(left_hand))
	g_val[left_hand] = 1.0
	run.call(0.04)
	check("the trigger first and then the grip: the grip has it, and the trigger is free for a pedal",
			rim.holder == left_hand and grabber.holding[left_hand].source == "grip" and grabber.trigger_analog(left_hand) > 0.0)
	t_val[left_hand] = 0.0
	run.call(0.56)
	g_val[left_hand] = 0.0
	run.call(0.04)
	check("a squeeze of 0.6 s lets go when it opens", rim.holder == null)
	g_val[left_hand] = 1.0
	run.call(0.2)
	g_val[left_hand] = 0.0
	run.call(1.0)
	check("a tap of 0.2 s rests on it", rim.holder == left_hand and grabber.is_latched(left_hand))
	g_val[left_hand] = 1.0
	run.call(0.7)
	check("the next click frees the hand, and does not take it again", rim.holder == null)
	check("shut on nothing, it is a fist", grabber.closed_on_nothing(left_hand))
	grabber.resting.append(left_hand)
	check("but not while it points at the menu", not grabber.closed_on_nothing(left_hand))
	grabber.resting.clear()
	g_val[left_hand] = 0.0
	run.call(0.04)
	check("nor when it is open", not grabber.closed_on_nothing(left_hand))
	g_val[left_hand] = 1.0
	run.call(0.2)
	g_val[left_hand] = 0.0
	run.call(0.1)
	rim.lever = lever
	left_hand.global_position = lever.part.global_position
	g_val[left_hand] = 1.0
	run.call(0.04)
	check("resting on the rim and squeezed at the lever, the hand has the lever with that one squeeze",
			rim.holder == null and lever.holder == left_hand and grabber.holding[left_hand].source == "grip")
	g_val[left_hand] = 0.0
	run.call(0.04)
	check("and lets it go as it opens", lever.holder == null)

	# A still hand in a car at 12 m/s is no throw.
	var cart := Node3D.new()
	add_child(cart)
	cart.global_position = Vector3(-14, 1.2, 5)
	var hand := XRController3D.new()
	cart.add_child(hand)
	grabber.hands.append(hand)
	var cube := _loose_cube(cart.global_position)
	g_val[hand] = 1.0
	grabber._process(0.02)
	for i in 20:
		cart.global_position.x += 12 * 0.02
		grabber._process(0.02)
	g_val[hand] = 0.0
	grabber._process(0.02)
	var mug: Carried = cube.get_meta("holdable")
	check("a grip that opens at 12 m/s does not throw what it holds", mug.holder == hand and grabber.is_latched(hand))
	grabber.release(hand)
	grabber.hands.erase(hand)

	# The fake squeeze of the other tests knows a fist too.
	grabber.squeeze = saved[0]
	_squeeze(left_hand, at + Vector3(0, 5, 0), true)
	check("a hand that has just shut may still take something", not grabber.closed_on_nothing(left_hand))
	_squeeze(left_hand, at + Vector3(0, 5, 0), true, 1.0)
	check("a second later it is a fist", grabber.closed_on_nothing(left_hand))
	_squeeze(left_hand, at + Vector3(0, 5, 0), false)
	grabber.grip = saved[1]
	grabber.trigger_hold = saved[2]
	grabber.trigger = saved[3]
	for node: Node in [cart, cube, mesh, radio.part, lever.part]:
		node.free()
	left_hand.global_position = Vector3(2, 1, 0)


# The steering wheel itself, raked in a cabin that stands askew, with two real grips. No frame passes here.
func _turner_checks() -> void:
	var saved := [grabber.squeeze, grabber.grip, grabber.trigger_hold]
	var shut := {}
	grabber.squeeze = Hands.squeezing
	grabber.grip = func(c: XRController3D, _threshold: float) -> bool: return shut.get(c, false)
	grabber.trigger_hold = func(_c: XRController3D, _threshold: float) -> bool: return false
	grabber.set_grip_mode("grip_latch")
	var cabin := Node3D.new()
	add_child(cabin)
	cabin.global_transform = Transform3D(Basis(Vector3.UP, 0.4), Vector3(-20, 1, 14))
	var raked := Transform3D(Basis(Vector3.RIGHT, -0.33), Vector3(-0.4, 0, -0.3))
	var rim := Node3D.new()
	rim.transform = raked
	cabin.add_child(rim)
	var wheel := Turner.new()
	rim.add_child(wheel)
	wheel.make_wheel(0.17, grabber)
	wheel.low = -2.38
	wheel.high = 2.38
	# A place `degrees` round the rim from its right side, `out` metres off it and `near` metres towards the driver.
	var at := func(degrees: float, out := 0.0, near := 0.0) -> Vector3:
		return cabin.global_transform * raked * Vector3(cos(deg_to_rad(degrees)) * (0.17 + out), sin(deg_to_rad(degrees)) * (0.17 + out), near)
	var run := func(steps := 1) -> void:
		for i in steps:
			grabber._process(0.02)
			if wheel.is_physics_processing():
				wheel._physics_process(0.02)
	var tap := func(c: XRController3D) -> void:
		shut[c] = true
		run.call(4)
		shut[c] = false
		run.call(4)

	left_hand.global_position = at.call(180)
	right_hand.global_position = at.call(0)
	shut[right_hand] = true
	run.call(3)
	check("one hand has the wheel", wheel.held_by(right_hand) and not wheel.held_by(left_hand) and wheel.hands_on() == 1)
	shut[left_hand] = true
	run.call(3)
	check("the second hand has it too, and takes it from nobody", wheel.held_by(right_hand) and wheel.held_by(left_hand) and wheel.hands_on() == 2)
	for i in 90:
		cabin.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(0.5)) * cabin.global_basis, cabin.global_position + Vector3(0.1, 0, 0))
		left_hand.global_position = at.call(181 + i)
		right_hand.global_position = at.call(1 + i)
		run.call()
	check("two hands turn it by 90 degrees in a cabin that turns by 45 (%.2f)" % rad_to_deg(wheel.angle), absf(rad_to_deg(wheel.angle) - 90) < 0.5)
	check("and that is what you see", rim.basis.is_equal_approx(raked.basis * Basis(Vector3.BACK, wheel.angle)) and rim.position.is_equal_approx(raked.origin))
	for i in 20:
		left_hand.global_position = at.call(270 - i)
		run.call()
	check("with one of two hands it goes half as far (%.2f)" % rad_to_deg(wheel.angle), absf(rad_to_deg(wheel.angle) - 80) < 0.5)
	shut[right_hand] = false
	run.call(3)
	check("the first lets go: the second keeps it, and nothing jumps (%.2f)" % rad_to_deg(wheel.angle),
			wheel.held_by(left_hand) and wheel.hands_on() == 1 and absf(rad_to_deg(wheel.angle) - 80) < 0.5)
	left_hand.global_position = at.call(120)   # 130 degrees away in one step
	run.call()
	check("a hand the headset had lost and finds elsewhere is no turn", absf(rad_to_deg(wheel.angle) - 80) < 0.5 and wheel.held_by(left_hand))

	# Hand over hand from the left stop: six strokes of 70 degrees. The other hand takes hold before the first lets go.
	shut[left_hand] = false
	run.call(3)
	check("nobody has it, and it costs nothing", wheel.hands_on() == 0 and not wheel.is_physics_processing())
	wheel.show_at(-9.0)
	check("nothing turns it past its stop", is_equal_approx(wheel.angle, wheel.low))
	var most := 0.0
	var free := left_hand
	var busy := right_hand
	Haptics.recording = true
	Haptics.clear_recorded()
	for stroke in 6:
		busy.global_position = at.call(20)
		shut[busy] = true
		run.call(3)
		shut[free] = false
		run.call(3)
		for i in 35:
			var was: float = wheel.angle
			busy.global_position = at.call(20 + 2 * (i + 1))
			run.call()
			most = maxf(most, absf(wheel.angle - was))
		var passed := busy
		busy = free
		free = passed
	var thuds := Haptics.recorded.filter(func(pulse: Dictionary) -> bool: return pulse.frequency == 142.0)
	Haptics.recording = false
	check("hand over hand, 420 degrees of the arms, it goes %.2f in a step at most" % rad_to_deg(most), rad_to_deg(most) <= 2.01 and rad_to_deg(most) > 1.9)
	check("it stops at its lock, with one thud (%d)" % thuds.size(), is_equal_approx(wheel.angle, wheel.high) and thuds.size() == 1 and wheel.held_by(free))
	free.global_position = at.call(85)
	run.call()
	check("and the way back answers at once (%.2f)" % rad_to_deg(wheel.high - wheel.angle), absf(rad_to_deg(wheel.high - wheel.angle) - 5) < 0.1)

	free.global_position = at.call(85, 0.29)
	run.call(3)
	check("0.29 m off the rim a squeezing hand still has it", wheel.held_by(free))
	free.global_position = at.call(85, 0.31)
	run.call(3)
	check("at 0.31 m it has slipped off", wheel.hands_on() == 0 and grabber.held(free) == null)
	for c: XRController3D in [left_hand, right_hand]:
		shut[c] = false
		c.global_position = Vector3(2, 3, 0)
	run.call(3)

	# A resting hand goes from the rim to a handle on the dashboard, out and away from the driver.
	wheel.show_at(0.0)
	for far: float in [0.05, 0.12, 0.27]:
		var radio := _thing("radio", at.call(0, far * 0.5, -far * 0.8))
		wheel.others.assign([radio.part])
		right_hand.global_position = at.call(0)
		tap.call(right_hand)
		check("a tap rests the hand on the wheel", wheel.held_by(right_hand) and grabber.is_latched(right_hand))
		for i in 20:
			right_hand.global_position = (at.call(0) as Vector3).lerp(radio.part.global_position, (i + 1) / 20.0)
			run.call()
		var gone: bool = wheel.hands_on() == 0
		shut[right_hand] = true
		run.call()
		check("and %.2f m away one squeeze takes the other handle%s. The wheel turned by %.2f degrees" % [far, ", the wheel had let go before" if gone else "", rad_to_deg(wheel.angle)],
				radio.holder == right_hand and wheel.hands_on() == 0 and absf(rad_to_deg(wheel.angle)) < 3 and gone == (far > 0.1))
		shut[right_hand] = false
		run.call(2)
		wheel.others.clear()
		radio.part.free()
	right_hand.global_position = at.call(0)
	tap.call(right_hand)
	for i in 30:
		right_hand.global_position = at.call(i, 0, -0.06)
		run.call()
	check("a resting hand that is off the wheel's plane turns nothing (%.2f)" % rad_to_deg(wheel.angle), absf(rad_to_deg(wheel.angle)) < 1.1 and wheel.held_by(right_hand))
	shut[right_hand] = true
	run.call()
	check("and the next click frees it", wheel.hands_on() == 0)
	shut[right_hand] = false
	run.call(2)
	right_hand.global_position = at.call(0)
	shut[right_hand] = true
	run.call(4)
	for i in 15:
		right_hand.global_position = at.call(i + 1)
		run.call()
	shut[right_hand] = false
	run.call()
	check("a short squeeze that turned it by 15 degrees is no tap", wheel.hands_on() == 0 and absf(rad_to_deg(wheel.angle) - 15) < 1.2)

	# A car carries you and noses up by 10 degrees. You stay level, and the resting hand still beside you.
	right_hand.global_position = Vector3(2, 3, 0)
	wheel.show_at(0.0)
	Player.carrier = cabin
	right_hand.global_position = at.call(0)
	tap.call(right_hand)
	var eye := cabin.global_transform * Vector3(-0.4, 0.3, 0.05)
	for i in 50:
		var tip := Basis(cabin.global_basis.x, deg_to_rad(0.2))
		cabin.global_transform = Transform3D(tip * cabin.global_basis, eye + tip * (cabin.global_position - eye))
		run.call()
	var lies: Vector3 = (cabin.global_transform * raked).affine_inverse() * right_hand.global_position
	check("a cabin that tips by 10 degrees moves the hand by %.3f m in it, and turns nothing (%.2f)" % [lies.distance_to(Vector3(0.17, 0, 0)), rad_to_deg(wheel.angle)],
			lies.distance_to(Vector3(0.17, 0, 0)) > 0.07 and absf(rad_to_deg(wheel.angle)) < 0.1 and wheel.held_by(right_hand))
	for i in 30:
		right_hand.global_position = cabin.global_transform * raked * (Basis(Vector3.BACK, deg_to_rad(i + 1)) * lies)
		run.call()
	check("and there it still turns the wheel as far as it goes (%.2f)" % rad_to_deg(wheel.angle), absf(rad_to_deg(wheel.angle) - 30) < 0.5)
	shut[right_hand] = true
	run.call()
	shut[right_hand] = false
	run.call(2)
	Player.carrier = null

	# A lever: another axis, three teeth.
	var stick := MeshInstance3D.new()
	stick.mesh = BoxMesh.new()
	stick.mesh.size = Vector3(0.03, 0.4, 0.03)
	cabin.add_child(stick)
	stick.position = Vector3(0.3, 0, 0)
	var lever := Turner.new()
	lever.axis = Vector3.RIGHT
	lever.stops = PackedFloat32Array([0.0, 0.5, 1.0])
	lever.low = 0.0
	lever.high = 1.0
	stick.add_child(lever)
	var said := []
	lever.settled.connect(func(tooth: int) -> void: said.append(tooth))
	var knob := func(angle: float) -> Vector3: return cabin.global_transform * (Vector3(0.3, 0, 0) + Basis(Vector3.RIGHT, angle) * Vector3(0, 0.18, 0))
	right_hand.global_position = knob.call(0.0)
	shut[right_hand] = true
	run.call(2)
	for i in 30:
		right_hand.global_position = knob.call(0.02 * (i + 1))
		grabber._process(0.02)
		lever._physics_process(0.02)
	check("a lever goes with the hand (%.2f)" % lever.angle, lever.holder == right_hand and absf(lever.angle - 0.6) < 0.01)
	shut[right_hand] = false
	run.call()
	check("and drops into the nearest tooth when it is let go", said == [1] and is_equal_approx(lever.angle, 0.5) and stick.basis.is_equal_approx(Basis(Vector3.RIGHT, 0.5)))

	grabber.squeeze = saved[0]
	grabber.grip = saved[1]
	grabber.trigger_hold = saved[2]
	cabin.free()
	left_hand.global_position = Vector3(2, 1, 0)
	right_hand.global_position = Vector3(2, 1, 0)


# As much of a car as its cargo asks for: a floor, and room for things on it.
class Van extends Node3D:
	var prop := self
	var bodies: Array[CollisionObject3D] = []
	var size := Vector3(2, 2, 2)
	var center := Vector3(0, 1, 0)
	var rolling := true
	var passes := 0
	var cargo: Node

	func ignore(_rid: RID, on: bool) -> void:
		passes += 1 if on else -1

	func draw_with(_thing: Carried, _rides := true) -> void:
		pass

	func keep(thing: Carried) -> bool:
		return cargo.keep(thing)


# What rides in a car, by hand and with few frames. In the real ones it is tried in tests/town/drive/cargo.gd.
func _cargo_checks() -> void:
	var at := Vector3(-40, 5, -40)
	var van := Van.new()
	add_child(van)
	van.global_position = at
	var ground := _fixed_box(at + Vector3.DOWN * 0.05, Vector3(2, 0.1, 2), Layers.WORLD)
	ground.reparent(van)
	van.bodies.append(ground)
	var cargo: Node = preload("res://lib/interact/cargo.gd").new()
	van.add_child(cargo)
	van.cargo = cargo
	cargo.setup(van, [AABB(Vector3(-0.9, 0, -0.9), Vector3(1.8, 1, 1.8))] as Array[AABB])

	# On the floor, on that, slow, falling, put there for good, and on the roof.
	var things: Array[Carried] = []
	for spot: Vector3 in [Vector3(0, 0.05, 0), Vector3(0, 0.15, 0), Vector3(0.4, 0.052, 0), Vector3(-0.4, 0.5, 0), Vector3(0, 0.05, 0.4), Vector3(0, 1.5, 0)]:
		var cube := _loose_cube(at + spot)
		cube.collision_layer = Layers.ITEMS
		cube.freeze = true
		things.append(cube.get_meta("holdable"))
	for i in 80:   # a bowl is made of many shapes. They must not use up the search
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3.ONE * 0.1
		things[4].body.add_child(shape)
	await _frames(2)
	for i in 4:
		things[i].body.freeze = false
		things[i].body.sleeping = i < 2
	things[2].body.linear_velocity = Vector3.DOWN * 0.03
	things[3].body.linear_velocity = Vector3.DOWN
	var lay: Array[Transform3D] = []
	for thing in things:
		lay.append(van.global_transform.affine_inverse() * thing.body.global_transform)
	cargo.gather()
	check("a car that sets off takes along all that lies in it, things on things too (%d)" % cargo.riders.size(),
			cargo.riders.size() == 5 and cargo.riders.all(func(t: Carried) -> bool: return t.body.freeze) and van.passes == 6)
	check("what lies on its roof stays behind", not things[5] in cargo.riders and not things[5].body.freeze)
	things[5].body.freeze = true
	var ride := func() -> void:
		van.global_transform = Transform3D(Basis(Vector3.UP, 0.02) * van.global_basis, van.global_position + Vector3(0.1, 0.01, 0))
		cargo.go(1.0 / 72)
	for i in 36:
		ride.call()
	var off := 0.0
	for i: int in [0, 1, 2, 4]:
		off = maxf(off, (van.global_transform.affine_inverse() * things[i].body.global_transform).origin.distance_to(lay[i].origin))
	check("and there they stay in a bend (%.5f m off)" % off, off < 0.0001)
	var sunk: Vector3 = van.global_transform.affine_inverse() * things[3].body.global_position
	check("what was falling has sunk to the floor, %s" % sunk, absf(sunk.y - 0.05) < 0.003 and absf(sunk.x + 0.4) < 0.001)

	# A hand takes the lower one of two, and lets go.
	await _frames(1)
	left_hand.global_position = things[0].body.global_position
	grabber.take(left_hand, things[0])
	var on_it := things[0].body.global_transform.affine_inverse() * things[1].body.global_transform
	ride.call()
	check("a hand takes a thing on the way, and what lies on it goes with it", things[0].holder == left_hand and things[1].seat == things[0] and cargo.riders.size() == 3)
	things[0].body.global_position += Vector3.UP * 0.2
	things[1]._physics_process(1.0 / 72)
	check("lifted, it is where it was on it", (things[0].body.global_transform.affine_inverse() * things[1].body.global_transform).is_equal_approx(on_it))
	grabber.release(left_hand)
	check("let go outside a car it knows, it is not kept", not things[0] in cargo.riders)
	await _frames(1)                                # the physics hears of a move at the end of a step
	cargo.keep(things[0])
	for i in 36:
		ride.call()
	things[1]._physics_process(1.0 / 72)
	sunk = van.global_transform.affine_inverse() * things[1].body.global_position
	check("let go in it, both sink down again, %s" % sunk, absf(sunk.y - 0.15) < 0.004)

	# Pressed into the floor, a cast would not see it.
	var place: Transform3D = van.global_transform * Transform3D(Basis(), Vector3(-0.4, 0.047, -0.5))
	things[5].body.global_transform = place
	await _frames(2)
	cargo.keep(things[5])
	for i in 36:
		ride.call()
	sunk = van.global_transform.affine_inverse() * things[5].body.global_position
	check("let go pressed into the floor, it does not sink through, %s" % sunk, absf(sunk.y - 0.05) < 0.003)

	cargo.let_out()
	check("the car stands: what was loose is loose again and sleeps, what was put there for good stays so",
			[0, 1, 2, 3].all(func(i: int) -> bool: return not things[i].body.freeze and things[i].body.sleeping) and things[4].body.freeze and van.passes == 0 and cargo.riders.is_empty())
	check("and nothing is left of the one on the other", things[1].seat == null and things[1].body.get_collision_exceptions().is_empty())

	# From outside: it touches the car, while that drives and while it stands.
	things[3].body.sleeping = false
	van.rolling = false
	check("a thing that touches a car that stands is just a thing", not things[3]._lie_in(ground))
	van.rolling = true
	check("one that lands in a car that drives", things[3]._lie_in(ground) and not things[3].body.freeze)
	await get_tree().process_frame
	check("rides along from the end of the step on", things[3] in cargo.riders and things[3].body.freeze)
	cargo.let_out()
	for thing in things:
		thing.body.free()
	van.free()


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


# Checks the Rumpus Room kit behaviours (`beanbag`, `bop_bag` on standing `"swings": "up"` joints, and
# `soda_can` pop-tab + `Vessel`) in isolation without altering `rooms/rumpus-room/spec.json` yet.
func _rumpus_prop_checks() -> void:
	var root := Node3D.new()
	root.position = Vector3(-25, 0, -25)
	add_child(root)
	var solids := Node3D.new()
	root.add_child(solids)

	# 1. Beanbag chair: detects seat scoop, squashes + plops when patted, and returns to rest when idle.
	var bag_mi := MeshInstance3D.new()
	bag_mi.name = "beanbag chair"
	var bag_box := BoxMesh.new()
	bag_box.size = Vector3(0.88, 0.68, 0.88)
	bag_mi.mesh = bag_box
	root.add_child(bag_mi)
	bag_mi.position = Vector3(0.0, 0.34, 0.0)
	var beanbag_b: Node = (load("res://behaviours/beanbag.gd") as GDScript).new()
	root.add_child(beanbag_b)
	beanbag_b.setup(bag_mi, null)
	check("beanbag chair registers a lounging seat holdable in the seats group", beanbag_b.seat != null and beanbag_b.seats.size() == 1)
	beanbag_b.plop(bag_mi.global_position, 2.5)
	await _frames(3)
	check("patting or sitting in the beanbag chair squashes it and plays beanbag_plop", beanbag_b.plops == 1 and bag_mi.scale.y < 0.96)
	beanbag_b.tidy()
	check("tidying restores the beanbag chair's rest shape and puts it to sleep", bag_mi.scale.is_equal_approx(Vector3.ONE) and not beanbag_b.is_physics_processing())

	# 2. Standing self-righting roly-poly clown bop-bag & spring-pole reflex bag (`Swinging.make(..., true)`):
	for kind_name: String in ["clown bop bag", "reflex bag"]:
		var bop_mi := MeshInstance3D.new()
		bop_mi.name = kind_name
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.16
		cyl.bottom_radius = 0.18
		cyl.height = 0.92
		bop_mi.mesh = cyl
		root.add_child(bop_mi)
		bop_mi.position = Vector3(1.5 if "clown" in kind_name else 3.0, 0.46, 0.0)
		var sw := Swinging.make(bop_mi, solids, true, {"span": 55.0})
		bop_mi.set_meta("swinging", sw)
		var bop_b: Node = (load("res://behaviours/bop_bag.gd") as GDScript).new()
		root.add_child(bop_b)
		bop_b.setup(bop_mi, null)
		await _frames(3)
		sw.hit.emit(root, bop_mi.global_position + Vector3(0.0, 0.35, 0.0), 3.4)
		sw.body.apply_torque_impulse(Vector3(0.0, 0.0, -0.75 * sw.body.mass))
		await _frames(8)
		var tilted := bop_mi.global_basis.y.x > 0.05
		var swung_back := false
		for _step_i in 120:
			await get_tree().physics_frame
			if bop_mi.global_basis.y.x < 0.02:
				swung_back = true
				break
		await _frames(160)
		var righted := bop_mi.global_basis.y.y > 0.985
		check("%s tilts when struck, swings back across vertical, and self-rights upright on its standing joint (hits=%d, tilted=%s, swung_back=%s, righted=%s)" % [
				kind_name, bop_b.hits, tilted, swung_back, righted], bop_b.hits == 1 and tilted and swung_back and righted)

	# 3. Crimson pop-top soda can (`soda_can.gd`): starts sealed at 0.355 L, pops open into an unsealed Vessel, and tidies shut.
	var can_mi := MeshInstance3D.new()
	can_mi.name = "soda can"
	var can_cyl := CylinderMesh.new()
	can_cyl.top_radius = 0.033
	can_cyl.bottom_radius = 0.033
	can_cyl.height = 0.122
	can_mi.mesh = can_cyl
	root.add_child(can_mi)
	can_mi.position = Vector3(4.5, 0.5, 0.0)
	var can_c := Carried.make(can_mi, solids, {"tag": "grabbable", "kind": "prop", "material": "metal", "mass": 0.38})
	can_mi.set_meta("carried", can_c)
	var can_b: Node = (load("res://behaviours/soda_can.gd") as GDScript).new()
	root.add_child(can_b)
	can_b.setup(can_mi, null)
	check("a soda can starts sealed and full of 0.355 L amber beverage", can_b.sealed and can_b.vessel != null and can_b.vessel.sealed and is_equal_approx(can_b.vessel.water, 0.355))
	check("a shut soda can does nothing in a frame", not can_b.vessel.is_processing())
	can_b.open_can()
	check("popping the soda can tab unseals its Vessel and reveals the drink opening", not can_b.sealed and not can_b.vessel.sealed and can_b.vessel.is_processing())
	can_b.tidy()
	check("tidying reseals and refills the soda can", can_b.sealed and can_b.vessel.sealed and is_equal_approx(can_b.vessel.water, 0.355))

	root.queue_free()
	await _frames(2)


func _pour_checks() -> void:
	var bottle := Vessel.new()
	bottle.holds = 0.35
	bottle.bottom = Vector2.ONE * 0.031
	bottle.mouth = Vector2.ONE * 0.013
	bottle.deep = 0.19
	var pan := Vessel.new()
	pan.holds = 1.5
	pan.bottom = Vector2.ONE * 0.082
	pan.mouth = pan.bottom
	pan.deep = 0.075
	for v in [bottle, pan]:
		v.water = v.holds
		var ticks := 0
		while v.water > 0.0 and ticks < 500:
			v.water = maxf(v.water - v.discharge_rate(v.water) / 72.0, 0.0)
			ticks += 1
		if v == bottle:
			check("a narrow 350 ml bottle takes a few seconds to empty", ticks >= 144 and ticks < 288)
		else:
			check("the whole open pan dumps in less than half a second", ticks > 0 and ticks < 36)
		v.free()
	check("wet carpet, soil, stone and metal have separate recordings",
			Water.impact_cue("carpet") == "water_cloth" and Water.impact_cue("dirt") == "water_soil"
			and Water.impact_cue("stone") == "water_stone" and Water.impact_cue("metal") == "water_run")

	var centre := Vector3(130.0, 0.8, 130.0)
	var table := _fixed_box(centre - Vector3.UP * 0.05, Vector3(1.2, 0.1, 1.0), Layers.WORLD)
	var floor_slab := _fixed_box(centre - Vector3.UP * 0.85, Vector3(5.0, 0.1, 5.0), Layers.WORLD)
	await _frames(2)
	var at_edge := centre + Vector3.RIGHT * 0.55
	var local := true
	var ran := false
	for i in 18:
		var pool := Water.place_puddle(self, at_edge, 0.002, Water.AMBER, table)
		await _frames(4)
		for stream in pool._falls:
			if stream:
				ran = true
				local = local and stream.global_position.x > centre.x + 0.59 and absf(stream.global_position.z - centre.z) < 0.05
	check("a trickle beside one lip runs over that edge alone", ran and local)
	var flood := Water.place_puddle(self, centre, 2.5, Water.AMBER, table)
	var all_sides := false
	for i in 36:
		await get_tree().physics_frame
		all_sides = all_sides or flood._falls.count(null) == 0
	check("a sudden pour reaches all four sides of the same table", all_sides)
	await _frames(72)
	var litres := 0.0
	for patch in get_tree().get_nodes_in_group(Water.PUDDLES):
		if patch.global_position.distance_to(centre) < 4.0:
			litres += patch.water
			patch.free()
	check("the table and floor retain all the spilled beer (%.6f L)" % litres, absf(litres - 2.536) < 0.00002)
	table.queue_free()
	floor_slab.queue_free()


func _water_accounting_and_flow_checks() -> void:
	check("ground water shaders declare ALPHA and depth_draw_never for true translucency",
			"ALPHA" in Water.SHEET_SHADER and "depth_draw_never" in Water.SHEET_SHADER
			and "ALPHA" in Water.PUDDLE_SHADER and "depth_draw_never" in Water.PUDDLE_SHADER)
	var grid := Water.WaterSheet.new()
	check("surface resolution preserves area, volume and nominal wave travel",
			grid.grid_n == (288 if Settings.pc_detail else 192)
			and is_equal_approx(grid.cell_m * grid.grid_n, 9.6)
			and is_equal_approx(grid.cell_full_l * grid.grid_n * grid.grid_n, .011 * 192 * 192)
			and is_equal_approx(grid.cell_m / grid.step_interval, 1.0))
	grid.free()

	# Clean slate for isolated water checks:
	for p_old in get_tree().get_nodes_in_group(Water.PUDDLES):
		if is_instance_valid(p_old):
			p_old.free()
	WaterDrain.reset_ledger()
	await _frames(2)

	var base := Vector3(80.0, 0.0, 80.0)
	var upper_slab := _fixed_box(base + Vector3(0.0, 0.80, 0.0), Vector3(2.2, 0.1, 2.2), Layers.WORLD)
	var lower_slab := _fixed_box(base + Vector3(2.4, -0.05, 0.0), Vector3(3.2, 0.1, 3.2), Layers.WORLD)
	var drain := WaterDrain.new()
	drain.drain_id = &"test/lower_grate"
	drain.capture_radius = 0.30
	drain.slope_radius = 4.2
	add_child(drain)
	drain.global_position = base + Vector3(1.65, 0.0, 0.0)
	await _frames(2)

	# 1. Premultiplied RGBA8 check with dark coffee on the lower slab: zero white RGB in dry texels.
	var lower_sheet := Water.place_puddle(self, base + Vector3(2.4, 0.0, 0.5), 0.12, Water.COFFEE, lower_slab)
	check("elevated or lower broad slabs >= 1.6 m spawn a WaterSheet", lower_sheet is Water.WaterSheet)
	if lower_sheet is Water.WaterSheet:
		var ws := lower_sheet as Water.WaterSheet
		var c := ws._world_to_cell(base + Vector3(2.4, 0.0, 0.5))
		var wet_px: Color = ws._image.get_pixel(c.x, c.y)
		var dry_px: Color = ws._image.get_pixel(mini(c.x + 8, ws.grid_n - 1), c.y)
		check("WaterSheet stores premultiplied wet pixels and zero-RGB dry texels",
				wet_px.a > 0.01 and wet_px.r <= wet_px.a + 0.02 and dry_px == Color(0.0, 0.0, 0.0, 0.0))
	for p_old in get_tree().get_nodes_in_group(Water.PUDDLES):
		if is_instance_valid(p_old):
			p_old.free()
	WaterDrain.reset_ledger()
	await _frames(2)

	# 2. Multi-height cascade (y=0.85 upper platform -> waterfall off east lip -> y=0.0 floor -> drain) & mass balance:
	var upper_hit := Water.place_puddle(self, base + Vector3(1.00, 0.85, 0.0), 0.45, Water.COLOUR, upper_slab)
	check("high elevated broad platform (>= 1.6 m) also uses WaterSheet",
			upper_hit is Water.WaterSheet and absf((upper_hit as Water.WaterSheet).sheet_y - 0.85) < 0.02)
	await _frames(200)
	var sum := WaterDrain.summary(get_tree())
	var accounted := float(sum["active_surface_litres"]) + float(sum["falling_litres"]) + float(sum["drained_litres"]) + float(sum["evaporated_litres"]) + float(sum["wiped_litres"])
	check("elevated sheet cascades down to the lower slab and reaches the open drain (drained=%.3f L)" % drain.drained_litres,
			drain.drained_litres > 0.04)
	check("the ledger has every litre of a cascade, the falling ones too (%.6f of 0.450000 L)" % accounted,
			absf(accounted - 0.45) < 0.00002)

	# 3. Closed/clogged drain backs water up on the floor, then drains once reopened:
	for p_old in get_tree().get_nodes_in_group(Water.PUDDLES):
		if is_instance_valid(p_old):
			p_old.free()
	await _frames(2)
	drain.open = false
	var before_closed := drain.drained_litres
	Water.place_puddle(self, drain.global_position, 0.20, Water.COLOUR, lower_slab)
	await _frames(25)
	var closed_sum := WaterDrain.summary(get_tree())
	check("a closed drain swallows 0 L and lets water pool above the grate",
			is_equal_approx(drain.drained_litres, before_closed) and float(closed_sum["active_surface_litres"]) > 0.12)
	drain.open = true
	await _frames(45)
	check("reopening the drain clears the backed-up pool into the drain (drained=%.3f L)" % (drain.drained_litres - before_closed),
			drain.drained_litres > before_closed + 0.04)

	# 4. A sheet that has come to rest sleeps (it only dries), and every litre is still accounted for:
	#    beyond the drain's slope the floor is flat, so the water spreads, stops, and lies there drying slowly.
	for p_old in get_tree().get_nodes_in_group(Water.PUDDLES):
		if is_instance_valid(p_old):
			p_old.free()
	drain.slope_radius = 0.5
	WaterDrain.reset_ledger()
	await _frames(2)
	var rest_at := drain.global_position + Vector3(1.2, 0.0, 0.6)
	Water.set_auto_dry(true)
	var resting := Water.place_puddle(self, rest_at, 0.05, Water.COLOUR, lower_slab) as Water.WaterSheet
	var slept_after := -1
	for i in 600:
		await get_tree().physics_frame
		if resting != null and is_instance_valid(resting) and resting._asleep:
			slept_after = i
			break
	var rest_sum := WaterDrain.summary(get_tree())
	var rest_accounted := float(rest_sum["active_surface_litres"]) + float(rest_sum["drained_litres"]) + float(rest_sum["evaporated_litres"]) + float(rest_sum["wiped_litres"])
	check("a spilt sheet that stops moving goes to sleep (after %d ticks)" % slept_after, slept_after >= 72)
	check("a sleeping sheet still accounts for every litre (%.5f of 0.05000 L)" % rest_accounted, absf(rest_accounted - 0.05) < 0.0002)
	await _frames(90)
	var dried_sum := WaterDrain.summary(get_tree())
	var dried_accounted := float(dried_sum["active_surface_litres"]) + float(dried_sum["drained_litres"]) + float(dried_sum["evaporated_litres"]) + float(dried_sum["wiped_litres"])
	check("a sleeping sheet keeps drying and writes it down (dried %.5f L, %.5f of 0.05000 L)" % [float(dried_sum["evaporated_litres"]), dried_accounted],
			float(dried_sum["evaporated_litres"]) > float(rest_sum["evaporated_litres"]) and absf(dried_accounted - 0.05) < 0.0002)
	if resting != null and is_instance_valid(resting):
		Water.place_puddle(self, rest_at, 0.01, Water.COLOUR, lower_slab)
		check("water poured on a sleeping sheet wakes it at once", not resting._asleep)
	await _frames(30)
	var woke_sum := WaterDrain.summary(get_tree())
	var woke_accounted := float(woke_sum["active_surface_litres"]) + float(woke_sum["drained_litres"]) + float(woke_sum["evaporated_litres"]) + float(woke_sum["wiped_litres"])
	check("after waking, every litre is still accounted for (%.5f of 0.06000 L)" % woke_accounted, absf(woke_accounted - 0.06) < 0.0002)
	drain.slope_radius = 4.2

	# 5. Nothing is lost on the way down. A puddle on a little table runs over the edge and falls to the
	#    floor. (The waterfall it makes does not run in the tick it is made: that tick's water was lost.)
	for p_old in get_tree().get_nodes_in_group(Water.PUDDLES):
		if is_instance_valid(p_old):
			p_old.free()
	WaterDrain.reset_ledger()
	var table := _fixed_box(base + Vector3(2.4, 0.75, -0.8), Vector3(0.5, 0.1, 0.5), Layers.WORLD)
	await _frames(2)
	var had := _water_accounted()
	var on_table := Water.place_puddle(self, base + Vector3(2.5, 0.80, -0.8), 0.3, Water.COLOUR, table)
	check("a little table top takes a small puddle, not a sheet", on_table != null and not on_table is Water.WaterSheet)
	var worst := 0.0
	var fell := false
	for i in 72 * 40:
		await get_tree().physics_frame
		worst = maxf(worst, absf(_water_accounted() - had - 0.3))
		fell = fell or (is_instance_valid(on_table) and on_table._waterfall != null and on_table._waterfall.flow > 0.0)
		if get_tree().get_nodes_in_group(Water.PUDDLES).is_empty():
			break
	check("a puddle that runs off a table loses nothing on the way down (at worst %.6f L out, of 0.3 L)" % worst,
			fell and worst < 0.00002)
	table.queue_free()
	Water.set_auto_dry(false)

	# 6. A stream with nothing under it as far as it falls is written down as run off.
	WaterDrain.reset_ledger()
	var spout := Water.new()
	add_child(spout)
	spout.global_position = base + Vector3(40.0, 1.5, 0.0)
	await _frames(2)
	had = _water_accounted()
	spout.flow = 1.0
	await _frames(72)
	spout.flow = 0.0
	await _frames(2)
	check("a stream that lands on nothing is written down as run off (%.4f of %.4f L)" % [_water_accounted() - had, Water.FULL],
			absf(_water_accounted() - had - Water.FULL) < 0.0001)
	spout.queue_free()

	# 7. Four half-litre bottles fill a two-litre one: each physics tick a vessel gives its stream just what
	#    it loses in that tick. (Told a rate once a frame, the stream carried a little more or less.)
	var big := Vessel.new()
	big.holds = 2.0
	big.deep = 0.30
	big.bottom = Vector2(0.05, 0.05)
	big.mouth = Vector2(0.05, 0.05)
	add_child(big)
	big.global_position = base + Vector3(60.0, 0.0, 0.0)
	for k in 4:
		var small := Vessel.new()
		small.holds = 0.5
		small.deep = 0.20
		small.bottom = Vector2(0.03, 0.03)
		small.mouth = Vector2(0.015, 0.015)
		small.water = 0.5
		add_child(small)
		# Tipped well over, the low side of its rim above the big one's mouth.
		small.global_transform = Transform3D(Basis(Vector3.FORWARD, deg_to_rad(120.0)), big.global_position + Vector3(-0.19, 0.62, 0.0))
		for i in 72 * 8:
			await get_tree().physics_frame
			if small.water <= 0.0 and small._pour.flow == 0.0:
				break
		await _frames(4)
		small.free()
	check("four half-litre bottles fill a two-litre bottle (%.6f L)" % big.water, absf(big.water - 2.0) < 0.00001)
	big.free()

	# 8. A vessel's water leaves the world only through the ledger: what a full cup can't hold runs over,
	#    a broken cup spills, a hidden one keeps its water, and tidying, washing and drinking are written down.
	var away := base + Vector3(64.0, 0.0, 0.0)   # nothing under it: what runs over is written down as run off
	var brim := _test_vessel(away, 0.5)
	brim.water = 0.5
	had = _water_accounted()
	brim.add(1.0)   # a litre into a full half-litre cup
	for i in 72 * 6:
		await get_tree().physics_frame
		if brim.water <= brim.holds and brim._pour.flow == 0.0:
			break
	check("what a full cup can't hold runs over its brim, and none of it is lost (%.6f of 1.000000 L more, %.4f L left)" % [_water_accounted() - had, brim.water],
			absf(_water_accounted() - had - 1.0) < 0.00001 and brim.water <= brim.holds + 0.00001)
	brim.free()

	var bath := _test_vessel(away, 2.0)
	bath.gain = 50.0   # each litre that falls in counts 50: what runs over is only a fiftieth as much water
	bath.water = 2.0
	had = _water_accounted()
	bath.add(0.005)
	for i in 72 * 4:
		await get_tree().physics_frame
		if bath.water <= bath.holds and bath._pour.flow == 0.0:
			break
	check("a bath whose water counts for more spills only the water that fell in (%.6f of 0.005000 L more)" % (_water_accounted() - had),
			absf(_water_accounted() - had - 0.005) < 0.00001)
	bath.free()

	var hider := Node3D.new()
	add_child(hider)
	var hidden := _test_vessel(away, 0.5, hider)
	hidden.water = 0.2
	hider.visible = false
	await _frames(4)
	check("a hidden vessel keeps its water (%.4f of 0.2000 L)" % hidden.water, is_equal_approx(hidden.water, 0.2))
	hidden.water = 0.3
	had = _water_accounted()
	hidden.tidy()
	check("tidying a vessel writes its water down (%.6f L out)" % (_water_accounted() - had), hidden.water == 0.0 and absf(_water_accounted() - had) < 0.00001)
	hider.free()

	var solids := Node3D.new()
	add_child(solids)
	var cup := _test_cup(solids, base + Vector3(3.2, 0.5, -1.0), "glass")   # over the lower slab
	cup.water = 0.3
	await _frames(2)
	had = _water_accounted()
	(cup.get_parent().get_meta("carried") as Carried).shatter()
	await _frames(6)
	check("a broken cup spills its water rather than losing it (%.6f L out, %.4f L left in it)" % [_water_accounted() - had, cup.water],
			cup.water == 0.0 and absf(_water_accounted() - had) < 0.00001)

	var washer: Node3D = (load("res://behaviours/dishwasher.gd") as GDScript).new()
	add_child(washer)
	washer.set_physics_process(false)   # no door or racks: only its wash is tried
	washer.prop = washer
	washer.global_position = away + Vector3(0.0, 0.0, 3.0)
	var dirty := _test_cup(solids, washer.to_global(washer.TUB.get_center()), "ceramic")
	dirty.water = 0.2
	await _frames(2)
	had = _water_accounted()
	washer._wash_contents()
	check("a dishwasher washes a cup's water down its drain, and says so (%.6f L out)" % (_water_accounted() - had),
			washer.cleaned_items == 1 and dirty.water == 0.0 and absf(_water_accounted() - had) < 0.00001)
	washer.free()

	var can_mi := MeshInstance3D.new()
	can_mi.mesh = CylinderMesh.new()
	(can_mi.mesh as CylinderMesh).top_radius = 0.033
	(can_mi.mesh as CylinderMesh).bottom_radius = 0.033
	(can_mi.mesh as CylinderMesh).height = 0.122
	add_child(can_mi)
	can_mi.global_position = away + Vector3(0.0, 1.0, 6.0)
	var can_c := Carried.make(can_mi, solids, {"tag": "grabbable", "kind": "prop", "material": "metal", "mass": 0.38})
	can_mi.set_meta("carried", can_c)
	var can: Node = (load("res://behaviours/soda_can.gd") as GDScript).new()
	add_child(can)
	can.setup(can_mi, null)
	can.open_can()
	var drinker := Drinker.new()
	add_child(drinker)
	drinker.head = Node3D.new()
	drinker.add_child(drinker.head)
	drinker.head.global_position = can.rim_world() + Vector3(0.0, 0.07, 0.0)
	can.app = drinker
	can_c.holder = left_hand
	had = _water_accounted()
	can._physics_process(0.5)   # half a second's sip
	can_c.holder = null
	check("drinking from a can writes down what was drunk (%.4f L drunk, %.6f L out)" % [0.355 - can.vessel.water, _water_accounted() - had],
			can.vessel.water < 0.355 - 0.04 and absf(_water_accounted() - had) < 0.00001)
	can.free()
	drinker.free()
	for mi: Node in [cup.get_parent(), dirty.get_parent(), can_mi]:
		mi.free()
	solids.free()

	for p_old in get_tree().get_nodes_in_group(Water.PUDDLES):
		if is_instance_valid(p_old):
			p_old.free()
	drain.queue_free()
	upper_slab.queue_free()
	lower_slab.queue_free()
	WaterDrain.reset_ledger()
	await _frames(2)


# Every litre there is: lying, in a vessel, on its way down, or written down as gone.
func _water_accounted() -> float:
	var s := WaterDrain.summary(get_tree())
	return float(s["active_surface_litres"]) + float(s["active_vessel_litres"]) + float(s["falling_litres"]) \
			+ float(s["drained_litres"]) + float(s["evaporated_litres"]) + float(s["wiped_litres"])


# An upright open vessel at `at`, holding `holds` litres, under `parent` (this test, by default).
func _test_vessel(at: Vector3, holds: float, parent: Node = self) -> Vessel:
	var v := Vessel.new()
	v.holds = holds
	v.deep = 0.10
	v.bottom = Vector2(0.04, 0.04)
	v.mouth = Vector2(0.04, 0.04)
	parent.add_child(v)
	v.global_position = at
	return v


# A loose cup of `material` at `at`, with its vessel, as a room's grabbable cup is made.
func _test_cup(solids: Node3D, at: Vector3, material: String) -> Vessel:
	var mi := MeshInstance3D.new()
	mi.mesh = CylinderMesh.new()
	(mi.mesh as CylinderMesh).top_radius = 0.04
	(mi.mesh as CylinderMesh).bottom_radius = 0.035
	(mi.mesh as CylinderMesh).height = 0.10
	add_child(mi)
	mi.global_position = at
	mi.set_meta("carried", Carried.make(mi, solids, {"tag": "grabbable", "kind": "prop", "material": material, "mass": 0.3}))
	return Vessel.of(mi, Vector3.UP)


# Stands in for the app where a behaviour wants only its head: the player's mouth.
class Drinker extends Node:
	var head: Node3D
	var grabber = null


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
var right_hand: XRController3D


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
