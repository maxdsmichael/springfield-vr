# PC town, --xr-mode off --fixed-fps 72 -- --run-shot-script res://tests/town/rakes.gd
extends Node

const Spoken := preload("res://tests/spoken.gd")
var _bad := 0
var _knocks := 0
var _grip := false


func _check(ok: bool, label: String) -> void:
	if not ok:
		_bad += 1
		print("RAKES FAIL ", label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _heard(node: Node) -> void:
	if node is AudioStreamPlayer3D and node.stream and "land_wood" in node.stream.resource_path:
		_knocks += 1


func run(app: Node) -> void:
	var yard: Node = app.house.get_node("yard_tools (garden tool rack)")
	var patch: Node3D = app.get_node("Parks/Rake return")
	var rig: Player = app.player
	var rakes: Array[Carried] = []
	for child in patch.get_children():
		if child is RigidBody3D:
			rakes.append(child.get_meta("holdable"))
	var home := patch.global_position
	var path: Vector3 = app._on_ground(home + Vector3.BACK * 4.5) + Vector3.UP * 0.02
	_check(rakes.size() == 17 and yard.tools.size() == 6, "the park has its own tools")
	yard.groan.lend([])
	app.travel.set_physics_process(false)
	rig.spawn(path, 0.0)
	await _frames(12)
	get_tree().node_added.connect(_heard)
	for rake in rakes:
		_check(rake.body.freeze and not rake.is_physics_processing(), "resting " + rake.body.name)
		_check(rake.body.global_basis.x.y > 0.98, "teeth up")
	_check(_knocks == 0 and not yard.is_physics_processing(), "quiet on the walk")

	# A regular desktop stride must catch more than one. It must also be possible to walk away.
	app.travel._keyboard.push = Vector2(0, 2.1)
	var moved := false
	for i in 300:
		await get_tree().physics_frame
		if rig.body.global_position.z < home.z - 2.0:
			break
		var sprung: Carried = yard._sprung
		if sprung:
			var drawing: Node3D = sprung.looks
			# The dummy renderer does not keep instance transforms. Check the drawing itself
			# there and the actual instance buffer when run with a window.
			var pose := drawing.global_transform
			if DisplayServer.get_name() != "headless":
				pose = drawing.batches[0].get_instance_transform(drawing.index)
			moved = moved or pose.basis.y.y < -0.65
	app.travel._keyboard.push = Vector2.ZERO
	await _frames(30)
	print("RAKES crossing ", _knocks, " knocks, feet ", rig.body.global_position - home)
	_check(moved, "the visible handle follows its body")
	_check(_knocks >= 3 and not yard.groan.talking(), "consecutive knocks without episodes")
	_check(rig.body.global_position.z < home.z - 2.0, "no invisible fence")
	rig.spawn(path, 0.0)
	rig.body.velocity = Vector3.ZERO
	await _frames(12)
	app.house.tidy()
	await _frames(10)
	for rake in rakes:
		_check(rake.body.freeze and rake.body.global_transform.is_equal_approx(rake._home), "back in place")

	# The same recording pool as the garage. Standing on one head must not keep setting it off.
	var first := rakes[0]
	yard.groan.lend([Spoken.CLIP])
	var before := _knocks
	rig.spawn(app._on_ground(yard._tines(first)) + Vector3.UP * 0.02, 0.0)
	_check(await Spoken.begins(self, yard.groan, 1), "a clip follows the knock")
	await _frames(145)
	_check(_knocks == before + 1 and not yard._sprung and not yard.is_physics_processing(), "once per step")

	# Take one by its handle and lift it clear. A picked-up rake cannot spring.
	var last := rakes[-1]
	var hand := rig.right
	var grip: Vector3 = yard._handle(last).lerp(yard._tines(last), 0.17)
	rig.spawn(app._on_ground(grip) + Vector3(0, 0.04, 0.32), 0.0)
	await _frames(10)
	app.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return c == hand and _grip
	hand.global_transform = Transform3D(Basis.IDENTITY, grip)
	await _frames(6)
	_grip = true
	await _frames(6)
	for i in 28:
		hand.global_position += Vector3.UP * 0.022
		await _frames(1)
	_check(last.holder == hand and yard._handle(last).y > grip.y + 0.4 and not yard._sprung, "lift by the handle")
	rig.spawn(app.destinations.home, 0.0)
	await _frames(10)
	_check(last.holder == hand and last.looks.is_visible_in_tree()
			and last.body.global_position.distance_to(hand.global_position) < 1.0, "still in hand across town")
	_grip = false
	await _frames(8)
	_check(not last.holder and not last.body.freeze, "drop the rake")
	# Start an upright tool just in front of a fork, take it there and let go.
	var hook: Transform3D = patch.hooks[2]
	var on_hook := hook.translated_local(Vector3.DOWN * last.collar)
	rig.spawn(app._on_ground(hook.origin + Vector3.BACK * 0.64) + Vector3.UP * 0.02, 0.0)
	await _frames(8)
	last.tidy()
	last.body.global_transform = on_hook.translated(Vector3.BACK * 0.08)
	hand.global_position = last.body.global_position
	await _frames(8)
	_grip = true
	await _frames(8)
	_check(last.holder == hand, "take an upright rake")
	_grip = false
	await _frames(8)
	_check(last.body.freeze and last.body.global_transform.is_equal_approx(on_hook)
			and patch.occupied.get(2) == last, "the empty hooks take a rake")
	hand.global_position = on_hook.origin
	await _frames(4)
	_grip = true
	await _frames(8)
	_check(last.holder == hand and patch.occupied.is_empty(), "take it back off")
	_grip = false
	await _frames(5)
	app.house.tidy()
	await _frames(8)
	_check(patch.occupied.is_empty() and last.body.global_transform.is_equal_approx(last._home)
			and not last.is_physics_processing(), "tidy clears the rack and sleeps")
	get_tree().node_added.disconnect(_heard)
	print("RAKES ", "ok" if _bad == 0 else "FAILED %d" % _bad)
	get_tree().quit(1 if _bad else 0)
