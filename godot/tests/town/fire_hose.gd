# The hydrant in front of Town Hall: taking the nozzle, reaching the roof, where the water goes, how far the
# hose goes, and getting the nozzle back.
# PC town, --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/fire_hose.gd
extends Node

const STAND := Vector3(-58.95, -0.34, 86.25)
const PEAK := Vector3(-55.0, 13.23, 55.77)
const EAVES := [Vector3(-60.64, 11.17, 55.77), Vector3(-49.36, 11.17, 55.77)]
const HALL := "C3-s2/storm_runoff"

var _app: Node
var _hose: Node3D
var _nozzle: Carried
var _down := {}
var _pulled := {}
var _checks := 0
var _failures := 0


func run(app: Node) -> void:
	_app = app
	_hose = app.get_node("Fire hose")
	_nozzle = _hose.nozzle
	var grabber: Node = app.grabber
	var real := [grabber.squeeze, grabber.trigger]
	grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return _down.get(c, false)
	grabber.trigger = func(c: XRController3D) -> bool: return _pulled.get(c, false)
	app.player.spawn(STAND, 0.0)
	await _frames(30)
	_at_rest("before anybody comes")

	await app.player.sit(STAND + Vector3.UP * 1.15, 0.0, STAND)
	await _take(app.player.left, "seated, left hand")
	await _reaches_the_roof(app.player.left, Vector3(-59.05, 0.70, 85.75), "seated")
	await _half_open(app.player.left)
	await _comes_back(app.player.left)
	await app.player.stand()

	await _take(app.player.right, "standing, right hand")
	await _reaches_the_roof(app.player.right, Vector3(-58.80, 1.05, 85.85), "standing")
	await _water(app.player.right)
	await _hung_up(app.player.right)
	await _end_of_the_hose(app.player.right)

	grabber.squeeze = real[0]
	grabber.trigger = real[1]
	await _desktop()
	print("FIRE HOSE ", "ok" if _failures == 0 else "%d failures," % _failures, " ", _checks, " checks")
	get_tree().quit(1 if _failures else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("FIRE HOSE FAIL " + what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _at_rest(when: String) -> void:
	var away: float = _nozzle.body.global_position.distance_to(_hose.HANGS)
	_check(away < 0.001 and _nozzle.body.freeze and _nozzle.holder == null, "%s: on its post, %.3f m away" % [when, away])
	_check(not _hose.is_physics_processing() and not _nozzle.is_physics_processing() and not _hose.water.is_physics_processing()
			and not _hose._roar.playing and not _hose._stream.visible, when + ": nothing runs")


func _take(hand: XRController3D, how: String) -> void:
	# The near end of it, from where the shoulder is.
	var grip: Vector3 = _nozzle.body.to_global(Vector3(0, 0, 0.10))
	var shoulder: Vector3 = _app.head.global_position + Vector3(0.18 if hand == _app.player.right else -0.18, -0.22, 0.0)
	_check(shoulder.distance_to(grip) < 0.75, "%s: %.2f m to reach" % [how, shoulder.distance_to(grip)])
	hand.global_transform = Transform3D(_nozzle.body.global_basis, grip)
	await _frames(6)
	_down[hand] = true
	await _frames(12)
	_check(_app.grabber.held(hand) == _nozzle, how + ": the hand takes it")
	hand.global_transform = Transform3D(Basis.looking_at(Vector3(-0.3, 0.2, -1.0)), grip)
	await _frames(12)
	var off: float = (_nozzle.body.global_basis * _hose._tip).angle_to(-hand.global_basis.z)
	_check(off < deg_to_rad(1.0), "%s: the tip points along the hand, %.1f degrees off" % [how, rad_to_deg(off)])


# The hand at `at`, turned so that the flat arc from the nozzle's tip goes through `to`.
func _aim(hand: XRController3D, at: Vector3, to: Vector3) -> void:
	var from := at
	for i in 4:
		var v: float = _hose.jet_speed[1]
		var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
		var x := flat.length()
		var g: float = _hose.JET_GRAVITY
		var rise := (v * v - sqrt(maxf(v ** 4 - g * (g * x * x + 2.0 * (to.y - from.y) * v * v), 0.0))) / (g * x)
		hand.global_transform = Transform3D(Basis.looking_at(flat / x + Vector3.UP * rise), at)
		from = hand.global_transform * _nozzle._grip * _hose._mouth


func _pull(hand: XRController3D, on: bool) -> void:
	_pulled[hand] = on
	await _frames(3)


func _passes(target: Vector3) -> float:
	var nearest := INF
	for i in _hose.jet.size() - 1:
		nearest = minf(nearest, target.distance_to(Geometry3D.get_closest_point_to_segment(target, _hose.jet[i], _hose.jet[i + 1])))
	return nearest


func _reaches_the_roof(hand: XRController3D, at: Vector3, how: String) -> void:
	for target: Vector3 in [PEAK] + EAVES:
		_aim(hand, at, target)
		await _frames(10)
		await _pull(hand, true)
		_check(_hose.spraying and _passes(target) < 0.5, "%s: the stream passes %.2f m from %s" % [how, _passes(target), target])
		await _pull(hand, false)
		_check(not _hose.spraying and not _hose._stream.visible and _hose.water.flow == 0.0, how + ": letting go shuts it")


func _billed() -> float:
	var hydrant: RefCounted = _app.grid._hydrants.get("C3")
	return hydrant.water_meter_litres if hydrant else 0.0


# Half a trigger lets out half the water, not so far.
func _half_open(hand: XRController3D) -> void:
	var tracker := XRControllerTracker.new()
	tracker.name = hand.tracker
	XRServer.add_tracker(tracker)
	tracker.set_pose(hand.pose, hand.transform, Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	tracker.set_input("trigger", 0.5)
	var before := _billed()
	await _frames(72)
	var litres := _billed() - before
	_check(absf(litres - 1.5) < 0.1, "half a trigger: %.2f litres in a second" % litres)
	_check(_hose.spraying and _hose.jet[-1].z > 60.0, "half a trigger: it falls short of the Hall")
	tracker.set_input("trigger", 0.0)
	XRServer.remove_tracker(tracker)
	await _frames(3)


func _comes_back(hand: XRController3D) -> void:
	hand.global_position = Vector3(-60.4, 0.9, 84.2)
	await _frames(40)
	_down[hand] = false
	await _frames(36)
	_check(_nozzle.holder == null and _nozzle.body.global_position.distance_to(_hose.HANGS) > 0.8, "let go: it falls where it is")
	await _frames(int((_hose.LIES + _hose.SWING) * 72.0))
	_at_rest("let go")


func _lying() -> float:
	var litres := 0.0
	for pool in Water._puddles:
		litres += pool.water
	return litres


func _ledger() -> Dictionary:
	var all := WaterDrain.summary(get_tree())
	return {"billed": _billed(), "found": all.active_surface_litres + all.falling_litres + all.drained_litres
			+ all.evaporated_litres + all.wiped_litres, "drains": all.drains.duplicate(true)}


# Every litre out of the hydrant is lying somewhere or written down, for a drain of this street. The pools
# stay small and few, and don't outlast the spray by long.
func _water(hand: XRController3D) -> void:
	var at := Vector3(-58.80, 0.85, 85.85)
	var most := 0
	var litres := 0.0
	get_tree().call_group(Water.PUDDLES, "queue_free")
	await _frames(3)
	# The roof beside the gable: over the middle of it the stream meets the gable itself. By the kerb the pool
	# is still spreading as the valve shuts, and spills into the gutter after that.
	for where: Array in [["roof", Vector3(-62.5, 12.46, 52)], ["wall", Vector3(-60, 6, 55.5)], ["lawn", Vector3(-60, -0.34, 70)],
			["bench", Vector3(-60.3, 0.11, 74.2)], ["street", Vector3(-52, -0.44, 95)], ["kerb", Vector3(-55, -0.34, 90.9)],
			["snow", Vector3(-60, -0.34, 77)], ["sweep", Vector3.ZERO]]:
		if where[0] == "snow":
			_app.seasons._scene("night", "winter", "snow")
		var was := _ledger()
		_aim(hand, at, where[1] if where[0] != "sweep" else Vector3(-66, -0.34, 72))
		await _frames(10)
		_pulled[hand] = true
		for i in 72 * 4:
			if where[0] == "sweep":
				_aim(hand, at, Vector3(-56 + 10.0 * sin(i * 0.09), -0.34, 74 + 7.0 * cos(i * 0.031)))
			await get_tree().physics_frame
			most = maxi(most, Water._puddles.size())
			litres = maxf(litres, _lying())
		if where[0] == "roof":
			var street: RefCounted = _app.grid.streets
			var spout: float = street.flows[2 * (street.plan.cell_count + street._next.size() + _app.index["C3-s2"])]
			_check(spout > 2.0 and _app.channels.is_processing(), "roof: %.1f L/s come out at the Hall's own kerb, and are drawn" % spout)
		await _pull(hand, false)
		await _frames(30)          # what is still falling lands
		var now := _ledger()
		var billed: float = now.billed - was.billed
		_check(billed > 11.9 and absf(now.found - was.found - billed) < 0.001,
				"%s: %.4f litres out, %.4f found again" % [where[0], billed, now.found - was.found])
		for drain: StringName in now.drains:
			var took: float = now.drains[drain].litres - (was.drains[drain].litres if was.drains.has(drain) else 0.0)
			_check(took < 0.001 or String(drain).begins_with("C3-"), "%s: %.2f litres to %s" % [where[0], took, drain])
			if drain == HALL and where[0] == "roof":
				_check(absf(took - billed) < 0.001, "roof: %.3f of %.3f litres to the Hall's own drain" % [took, billed])
	_app.seasons.choose("clear")
	_check(most <= _hose.POOLS and litres < 16.0, "%d pools and %.1f litres at the most" % [most, litres])
	await _frames(72 * 15)
	var left := Water._puddles.filter(func(pool: Node) -> bool: return pool is Water.WaterSheet)
	_check(left.is_empty(), "%d pools with %.3f litres still lie on the ground 15 seconds later" % [left.size(), _lying()])


# Hung up while it sprays, it loses nothing: what was let out last still lands.
func _hung_up(hand: XRController3D) -> void:
	var was := _ledger()
	hand.global_transform = _nozzle._home * _nozzle._grip.affine_inverse()
	await _frames(20)
	_pulled[hand] = true
	await _frames(30)
	_down[hand] = false
	await _frames(4)
	_check(_nozzle.holder == null and not _hose.spraying, "hung up in full spray: the water stops")
	await _pull(hand, false)
	await _frames(int(_hose.SWING * 72.0))
	var now := _ledger()
	_check(now.billed > was.billed and absf(now.found - was.found - now.billed + was.billed) < 0.001,
			"hung up in full spray: %.4f litres out, %.4f found again" % [now.billed - was.billed, now.found - was.found])
	_at_rest("hung up")
	await _take(hand, "from the post again")


# The hose holds the nozzle back at its end, in one piece. Walk on, and it slips out of your hand and goes home.
func _end_of_the_hose(hand: XRController3D) -> void:
	var tap: Vector3 = _hose.line[_hose.JOINTS]
	var long: float = _hose._joint * _hose.JOINTS
	var far := 0.0
	var stretched := 0.0
	var from := hand.global_position
	var walked := 0.0
	while _app.grabber.held(hand) and walked < 14.0:
		walked += 1.4 / 72.0
		hand.global_transform = Transform3D(Basis.looking_at(Vector3(0, 0.1, -1)), from + Vector3(0, 0, -walked))
		await get_tree().physics_frame
		far = maxf(far, _nozzle.body.to_global(_hose._back).distance_to(tap))
		var now := 0.0
		for i in _hose.JOINTS:
			now += _hose.line[i].distance_to(_hose.line[i + 1])
		stretched = maxf(stretched, now)
	_check(far > long * 0.9 and far < long + 0.05, "%.2f m out on a hose of %.2f m" % [far, long])
	_check(stretched < long * 1.05, "it is drawn no longer than it is, %.2f m of %.2f" % [stretched, long])
	_check(_app.grabber.held(hand) == null, "it slips out of a hand that walks on, after %.1f m" % walked)
	_down[hand] = false
	await _frames(int((_hose.LIES + _hose.SWING + 0.5) * 72.0))
	_at_rest("after the end of the hose")


func _mouse(on: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = on
	_app.travel._input(event)


func _key_f(on: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F
	event.pressed = on
	_app.travel._input(event)


# With the mouse: the left button takes it, F sprays, and it aims where you look. Then Tidy, in full spray.
func _desktop() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_app.player.spawn(STAND, 0.0)
	await _frames(20)
	var head: Camera3D = _app.head
	head.look_at(_nozzle.body.global_position)
	await _frames(3)
	_mouse(true)
	await _frames(20)
	_check(_app.grabber.held(_app.player.right) == _nozzle, "desktop: the left button takes it")
	head.look_at(head.global_position + Vector3(4.0, 24.0, -30.5))
	await _frames(20)
	_key_f(true)
	await _frames(20)
	var off: float = (_hose.jet[1] - _hose.jet[0]).angle_to(-head.global_basis.z) if _hose.spraying else INF
	_check(off < deg_to_rad(2.0), "desktop: F sprays where you look, %.1f degrees off" % rad_to_deg(off))
	_check(_hose.spraying and _hose.jet[-1].z < 56.0, "desktop: the stream reaches the Hall")
	_key_f(false)
	await _frames(3)
	_check(not _hose.spraying, "desktop: letting go of F shuts it")
	_key_f(true)
	await _frames(20)
	_app.house.tidy()
	_mouse(false)
	_key_f(false)
	await _frames(10)
	_at_rest("after Tidy")
	_check(_hose.line == _hose._rest, "after Tidy: the hose lies in its folds")
