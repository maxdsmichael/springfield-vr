extends SceneTree
## Check the working panel and the volume left for a hand by its new trim.
## interact.gd tests the real tools and dials on the assembled town.

class Supply extends Node:
	signal power_changed(block, on)
	signal tidying
	var index := {"plant":0}
	var grid := self
	var house := self

	func has_power(_lot: int) -> bool:
		return true


var _errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr("7G FAIL ", message)
		_errors += 1


func _run() -> void:
	var supply := Supply.new()
	root.add_child(supply)
	var desk: Node3D = load("res://town/console/console.gd").new()
	supply.add_child(desk)
	# The cap is fitted after the room's own dial is in the scene.
	for label in desk.DIALS:
		var disc := MeshInstance3D.new()
		disc.name = label
		var plate := BoxMesh.new()
		plate.size = Vector3(.24,.24,.06)
		disc.mesh = plate
		supply.add_child(disc)
		var dial = load("res://lib/interact/knob.gd").new()
		dial.axis = Vector3.BACK
		disc.add_child(dial)
	desk.setup(supply, {"rect":Rect2(0,-30,32,30), "floor":0., "block":"NW"})
	_check(load("res://lib/pc_stuff.gd").on() == ("--pc-detail" in OS.get_cmdline_user_args()), "requested material set available")
	# A finger approaching along the shaft meets the cap before the disc.
	var grip = load("res://lib/grip_drawn.gd").new()
	for dial in desk._dials:
		_check(dial != null, "selector connected")
		if dial:
			dial.turn_to(PI / 3.)
			grip._look(dial.part, AABB(Vector3.ONE * -.15, Vector3.ONE * .3))
			_check(grip.ray(Vector3(.005,0,.08), Vector3(.005,0,.04)) < 1., "raised selector belongs to the moving grip")
	var frames := {}
	var states := 0
	for n in desk.ROUNDS.size():
		desk.round_number = n
		for i in 27:
			desk.picks = Vector3i(i % 3, (i / 3) % 3, i / 9)
			for mode in 4:
				desk._show(mode)
				for j in 5:
					_check(desk._screens[j].visible == (j == mode or j == 4), "readout on the right, scope on the left")
				for j in 6:
					var pattern: Vector3i = desk.ROUNDS[n] if j >= 3 else desk.picks
					_check(is_equal_approx(desk._lamps[j].position.y, -.28 * pattern[j % 3]), "lit window follows dial row")
				frames[desk._screens[4].transform] = true
				states += 1
	_check(frames.size() == 27, "scope responds to each dial")
	supply.power_changed.emit("NW", false)
	for part in desk._lamps + desk._screens + [desk._overhead]:
		_check(not part.visible, "all instruments dark in an outage")
	supply.power_changed.emit("NW", true)
	_check(desk._screens[4].visible and desk._overhead.visible, "both sets of tubes relight")
	await physics_frame
	await physics_frame
	var world := desk.get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.collision_mask = Layers.HAND_WORLD
	var palm := SphereShape3D.new()
	palm.radius = .06
	probe.shape = palm
	var samples := 0
	# Centre x, height, and distance round the rim of each dial or push button.
	for rim: Vector3 in [Vector3(7.17,1.54,.125), Vector3(7.62,1.54,.125), Vector3(7.24,1.18,.107),
			Vector3(8.66,1.5,.066), Vector3(8.9,1.5,.066), Vector3(9.06,1.7,.087), Vector3(8.77,1.17,.057)]:
		for spoke in 16:
			var offset := Vector2.from_angle(TAU * spoke / 16.) * rim.z
			for j in 11:
				var p := Vector3(rim.x + offset.x, rim.y + offset.y, -26.99 + .075 * j)
				probe.transform = Transform3D(Basis.IDENTITY, p)
				_check(world.intersect_shape(probe, 1).is_empty(), "rim blocked at " + str(p))
				samples += 1
	var box := BoxShape3D.new()
	probe.shape = box
	# Travel of the drawer fronts and the room's three loose objects.
	for item in [[Vector3(5.996,.357,-26.47), Vector3(1.20,.714,.88)], [Vector3(8,.35,-25.3), Vector3(.68,.7,.68)],
			[Vector3(9.875,.921,-26.73), Vector3(.46,.302,.296)], [Vector3(9.05,.9,-26.80), Vector3(.22,.24,.22)]]:
		box.size = item[1]
		probe.transform = Transform3D(Basis.IDENTITY, item[0])
		_check(world.intersect_shape(probe, 1).is_empty(), "trim in the way at " + str(item[0]))
	print("7G ", states, " panel states, ", samples, " hand positions, ", _errors, " failures")
	supply.free()
	quit(int(_errors > 0))
