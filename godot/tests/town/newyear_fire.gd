extends Node
## What the golden ball sets alight at New Year, and what it does not: the fire on the gable of Town Hall, dry
## and wet, half put out, with and without its banner, and what a replay, another holiday, a film and Tidy
## leave of it. Run in the PC town at 72 Hz.
const Fuel := preload("res://lib/fuel.gd")
const TICK := 1.0 / 72.0
const ZERO := 1.75            # seconds from the latch to the roof
const ENDS := 5.75            # metres from the point to where the boards end
const STAND := Vector3(-58.95, -.34, 86.25)
const HOLDS := Vector3(-58.80, 1.05, 85.85)    # where the hand is

var _town: Node
var _show: Node3D
var _blaze: Node
var _down := {}
var _pulled := {}
var _hits := []
var _failed := 0
var _count := 0


func _check(ok: bool, label: String) -> void:
	_count += 1
	_failed += int(not ok)
	print("  %s: %s" % ["ok" if ok else "FAIL", label])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _wait(seconds: float) -> void:
	await _frames(roundi(seconds / TICK))


func run(town: Node) -> void:
	_town = town
	_show = town.new_year
	_blaze = Fire.blaze
	_show.crashed.connect(func(at: Vector3, _n: Vector3, _v: float) -> void: _hits.append(at))
	town.seasons._scene("night", "winter", "flurries")
	_dress(true)
	await _frames(20)
	var args := OS.get_cmdline_user_args()    # "--part dry" runs one of them, which takes a minute
	var only := args.find("--part")
	for part: String in ["dry", "again", "half", "soaked", "bucket", "short", "bare"]:
		if only < 0 or args[only + 1] == part:
			await call("_" + part)
	print("NEW YEAR FIRE %d checks, %d failures" % [_count, _failed])
	get_tree().quit(1 if _failed else 0)
	await get_tree().create_timer(60.0).timeout


func _dress(on: bool) -> void:
	_town.seasons._set_event("newyear" if on else "none")
	_town.seasons._apply()


# A whole show up to the crash. `before` seconds earlier it stops for whoever wants to look.
func _drop() -> void:
	_hits.clear()
	_show.start()
	while _show.clock < 5.0:
		await _frames(1)
	_show.pull()
	while _show.clock < _show.release + ZERO - TICK * .5:
		await _frames(1)


# Where the boards burn, in metres east of the point.
func _burning(body: Object = null) -> PackedFloat32Array:
	var found := PackedFloat32Array()
	var on: Object = body if body else _show.roof.body
	for f: RefCounted in _blaze.flames:
		if f.cell and f.lit and f.cell.skin.body == on:
			found.append(f.spot.x + 55.0)
	found.sort()
	return found


func _say(t: float) -> void:
	var on := _burning()
	print("    %6.2f s: %3d patches, %5.2f .. %5.2f m, %d flames in all" % [t, on.size(), on[0] if on else 0.0, on[-1] if on else 0.0, _blaze.flames.size()])


# How wet a body is: litres a square metre, the most, the least and the mean, by the way its patches face.
func _wetness(label: String, body: Object) -> void:
	var skin: RefCounted = _blaze.skins.get(body.get_instance_id())
	var ways := {}
	for cell: RefCounted in skin.cells.values() if skin else []:
		cell.settle(_blaze.now)
		if OS.get_cmdline_user_args().has("--part") and cell.facing().y > .7:
			print("      ", cell.where(), " ", cell.film)
		var way := "up" if cell.facing().y > .7 else "front" if cell.facing().z > .7 else "else"
		ways.get_or_add(way, []).append(snappedf(cell.film, .01))
	for way: String in ways:
		ways[way].sort()
		var sum := 0.0
		for film: float in ways[way]:
			sum += film
		print("    %s, %s: %d patches hold %.2f .. %.2f, %.2f in the mean" % [label, way, ways[way].size(), ways[way][0], ways[way][-1], sum / ways[way].size()])


func _char() -> float:
	var most := 0.0
	var skin: RefCounted = _blaze.skins.get(_show.roof.body.get_instance_id())
	if skin:
		for cell: RefCounted in skin.cells.values():
			most = maxf(most, cell.char)
	return most


# ---------- dry ----------

func _dry() -> void:
	print("dry")
	await _drop()
	_check(_hits.size() == 1 and _burning().is_empty(), "nothing burns before the crash")
	var first := -1.0
	var where := 0.0
	var shares := {}
	for i in 73:
		await _frames(1)
		var on := _burning()
		if first < 0.0 and on:
			first = i * TICK
			where = on[0]
		for t: float in [.4, .6, .8, 1.0]:
			if absf(i * TICK - t) < TICK * .5:
				shares[t] = [on[0] if on else 0.0, on[-1] if on else 0.0]
				_say(t)
	_check(first > .15 and first < .38 and absf(where) < .5, "the first flame comes %.2f s after the crash, %.2f m from the point" % [first, where])
	_check(shares[.4][0] > -4.0 and shares[.4][1] < 4.0, "it runs down, it is not everywhere at once")
	_check(shares[1.0][0] < -4.4 and shares[1.0][1] > 4.4, "within a second it is almost at both ends")
	var banner: Node = _show.banner
	var caught := -1.0
	var gone := -1.0
	var early := _burning().size()
	for second in 240:
		await _wait(1.0)
		if second in [1, 4, 9, 19, 39, 59, 89, 119, 179, 239]:
			_say(second + 2)
		if caught < 0.0 and _burning(banner._sheet):
			caught = second + 2
		if gone < 0.0 and _eaten(banner._sheet) > .9:
			gone = second + 2
		if second == 39:
			_check(_burning().size() > early * 3 / 2, "ordinary fire goes on between the splinters: %d patches, %d after one second" % [_burning().size(), early])
			await _film()
			# Another holiday takes the ball, the wreck and the clock away. The fire stays.
			var was := _burning().size()
			_dress(false)
			await _frames(3)
			_check(not _show.visible and _show.roof.visible and _burning().size() >= was - 3, "without the wreck and the decorations it burns on (%d)" % _burning().size())
			_dress(true)
			await _frames(3)
			_check(_burning().size() >= was - 6 and _show.state == "ready", "and when they come back")
	var ends := _reached()
	_check(ends[0] < -ENDS + .3 and ends[1] > ENDS - .3, "it has burnt from one eave to the other (%.2f .. %.2f m)" % ends)
	print("    the banner caught after %.0f s and was gone after %.0f s" % [caught, gone])
	_check(caught > 0.0, "an ember from the roof lights the banner")
	_check(gone > 0.0 and banner.find_child("Enamel sign", true, false).is_visible_in_tree(), "and the old sign behind it comes out")


# How far from the point the boards have burnt, west and east.
func _reached() -> Array:
	var far := [0.0, 0.0]
	for cell: RefCounted in _blaze.skins[_show.roof.body.get_instance_id()].cells.values():
		if cell.fuel < .99:
			far = [minf(far[0], cell.where().x + 55.0), maxf(far[1], cell.where().x + 55.0)]
	return far


# How much of a sheet has burnt away.
func _eaten(sheet: Object) -> float:
	var skin: RefCounted = _blaze.skins.get(sheet.get_instance_id())
	if skin == null:
		return 0.0
	var gone := 0.0
	for cell: RefCounted in skin.cells.values():
		gone += cell.skin.patch * float(cell.fuel <= 0.0)
	return gone / (9.6 * 1.1)


# The film holds the town. No fire goes on in it, and none is lost.
func _film() -> void:
	var was := [_blaze.now, _blaze.flames.size(), _char()]
	_town.opening.playback.start()
	for i in 900:   # before that the menu changes the town itself
		if _town.seasons._filming:
			break
		await get_tree().process_frame
	_check(_town.seasons._filming, "the film runs")
	for change: Array in [["season", 1], ["weather", 1], ["holiday", 1], ["time", 1]]:   # the look of it, chosen in the film's own menu
		_town.seasons.step(change[0], change[1])
		await get_tree().process_frame
	_check(get_tree().paused and was == [_blaze.now, _blaze.flames.size(), _char()], "the fire waits for the film")
	_town.opening.playback.stop()
	await _frames(3)
	_check(absf(_blaze.flames.size() - was[1]) < 4, "and goes on after it")


# ---------- START makes the roof whole, and nothing else ----------

func _again() -> void:
	print("again")
	if _char() == 0.0:
		await _drop()
		await _wait(10.0)
	var hut := _hut()
	await _frames(3)
	_blaze._look()
	var hit: Dictionary = _blaze._look_along(Vector3(-70, 1.2, 80.0), Vector3(-70, .5, 80.0), [] as Array[RID])
	_blaze.strike(hit.position, hit.normal, .3, 1600.0, 1.0, hut)
	await _wait(2.0)
	var lit := _burning(hut).size()
	_check(lit > 0 and _char() > .5, "something else burns, and the roof is black")
	var desk: StaticBody3D = _show.stand._solid
	var top: Vector3 = desk.global_position + Vector3.UP * .5
	var side: Dictionary = _blaze._look_along(top + Vector3.LEFT * 1.4, top, [] as Array[RID])
	_blaze.strike(side.position, side.normal, .2, 1600.0, .5, desk)
	await _wait(2.0)
	_check(side.collider == desk and not _burning(desk).is_empty() and _show.stand.burnt(), "the desk burns as well")
	_dress(false)
	await _frames(3)
	_check(_burning(desk).is_empty(), "with the desk put away no fire hangs in the air")
	_dress(true)
	await _frames(3)
	var stood := {}
	for f: RefCounted in _blaze.flames:
		if f.cell and f.cell.skin.body == hut:
			stood[f] = true
	_show.start()
	await _frames(2)
	_check(_show.state == "count" and _burning().is_empty() and _char() == 0.0 and _burning(_show.banner._sheet).is_empty(), "START puts up new boards and a new banner")
	_check(_show.banner.paper.is_visible_in_tree() and not _show.stand.burnt(), "the banner hangs there again, over a new desk")
	var still: int = _blaze.flames.filter(func(f: RefCounted) -> bool: return stood.has(f)).size()
	_check(still == lit, "the other fire burns on (%d of %d)" % [still, lit])
	while _show.clock < 5.0:
		await _frames(1)
	_check(_burning().is_empty(), "no spark of the last show lights it")
	_show.pull()
	await _wait(ZERO + 3.0)
	_check(_burning().size() > 10, "and it burns again (%d)" % _burning().size())
	_town.house.tidy()
	await _frames(3)
	_check(_blaze.only_shut() and _char() == 0.0 and _show.state == "ready", "Tidy puts out everything")
	_dress(false)
	await _frames(3)
	_check(not _show.roof.visible, "and the boards can come down")
	_dress(true)
	hut.queue_free()
	await _frames(3)


# A plain wooden box on the square, that knows nothing of any holiday.
func _hut() -> StaticBody3D:
	var body := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2, 1, 2)
	var collider := CollisionShape3D.new()
	collider.shape = box
	body.add_child(collider)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = box.size
	mesh.set_meta("extras", {"kind": "part", "material": "wood"})
	mesh.add_child(body)
	body.set_meta("prop", mesh)
	body.collision_layer = Layers.WORLD | Layers.HAND_WORLD | Layers.FUEL
	mesh.position = Vector3(-70, .5, 80)
	_town.add_child(mesh)
	return body


# ---------- the hose ----------

func _take_the_hose() -> void:
	_town.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return _down.get(c, false)
	_town.grabber.trigger = func(c: XRController3D) -> bool: return _pulled.get(c, false)
	_town.player.spawn(STAND, 0.0)
	await _frames(20)
	var hose: Node = _town.get_node("Fire hose")
	var hand: XRController3D = _town.player.right
	hand.global_transform = Transform3D(hose.nozzle.body.global_basis, hose.nozzle.body.to_global(Vector3(0, 0, .10)))
	await _frames(6)
	_down[hand] = true
	await _frames(12)
	_check(_town.grabber.held(hand) == hose.nozzle, "the hose is in the hand")


func _drop_the_hose() -> void:
	_down.clear()
	_pulled.clear()
	await _wait(6.0)


# The hand turned so that the jet falls on a point of the roof.
func _aim(to: Vector3, at := HOLDS) -> void:
	var hose: Node = _town.get_node("Fire hose")
	var hand: XRController3D = _town.player.right
	var from := at
	for i in 4:
		var v: float = hose.jet_speed[1]
		var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
		var x := flat.length()
		var g: float = hose.JET_GRAVITY
		var rise := (v * v - sqrt(maxf(v ** 4 - g * (g * x * x + 2.0 * (to.y - from.y) * v * v), 0.0))) / (g * x)
		hand.global_transform = Transform3D(Basis.looking_at(flat / x + Vector3.UP * rise), at)
		from = hand.global_transform * hose.nozzle._grip * hose._mouth


# Along one slope and back, from `from` to `to` metres east of the point.
func _sweep(from: float, to: float, seconds: float, at := HOLDS) -> void:
	_pulled[_town.player.right] = true
	for i in roundi(seconds / TICK):
		var x := lerpf(from, to, pingpong(i * TICK / 2.5, 1.0))
		_aim(Vector3(-55.0 + x, 13.28 - absf(x) * .3657, 55.80), at)
		await _frames(1)
	_pulled.clear()


func _half() -> void:
	print("one slope put out")
	await _take_the_hose()
	await _drop()
	await _wait(12.0)
	var was := _burning()
	var west := was.duplicate() as Array
	print("    %d patches burn west of the point, %d east" % [west.filter(func(x: float) -> bool: return x < -.4).size(), west.filter(func(x: float) -> bool: return x > .4).size()])
	var used := 0.0
	var left := 1
	while left > 0 and used < 40.0:
		await _sweep(-.5, -5.6, 5.0)
		used += 5.0
		left = Array(_burning()).filter(func(x: float) -> bool: return x < -.7).size()
	_say(used)
	_check(left == 0, "the west slope is out after %d s with the hose (%d left)" % [used, left])
	await _wait(20.0)
	_say(used + 20.0)
	var on := Array(_burning())
	_check(on.filter(func(x: float) -> bool: return x < -1.5).is_empty(), "and stays out")
	_check(on.filter(func(x: float) -> bool: return x > .4).size() > 8, "while the east slope burns on (%d)" % on.size())


func _soaked() -> void:
	print("soaked")
	if _town.grabber.held(_town.player.right) == null:
		await _take_the_hose()
	_show.reset()
	var before := _sums()
	# The lamps and the bronze stand in the way of some of it. So a step to the side, and once more.
	await _sweep(-5.6, 5.6, 15.0)
	_wetness("the boards from one place", _show.roof.body)
	await _sweep(-5.6, 5.6, 15.0, HOLDS + Vector3(-1.6, 0, .4))
	_wetness("the boards", _show.roof.body)
	await _drop()
	var most := 0
	for i in 72 * 30:
		await _frames(1)
		most = maxi(most, _burning().size())
		if i == 72:
			_check(_hits.size() == 1 and _show.ball.hit and _show.flaps.shown[_show.flaps.YEAR + 3] == 7, "the ball breaks and midnight strikes all the same")
	_say(30.0)
	_check(_burning().is_empty(), "a soaked roof does not burn (%d patches at the most)" % most)
	await _drop_the_hose()
	var after := _sums()
	_check(absf(after - before) < .02, "all the water is accounted for (%.4f l)" % (after - before))


# What came in less what is somewhere: it must not change.
func _sums() -> float:
	var s := WaterDrain.summary(get_tree())
	var hydrant: RefCounted = _town.grid._hydrants.get("C3")
	return s.active_surface_litres + s.falling_litres + s.drained_litres + s.evaporated_litres + s.wiped_litres \
			- (hydrant.water_meter_litres if hydrant else 0.0) - s.get("steam_rain_litres", 0.0)


# ---------- the banner ----------

func _bucket() -> void:
	print("the blue bucket")
	await _wait(60.0)      # until the boards have dried
	_town.house.tidy()
	await _frames(3)
	await _drop()
	_show.stand.pail.pressed.emit(null)
	await _wait(5.0)
	for i in 15:
		_wetness("the banner after %d s" % (5 + i * 10), _show.banner._sheet)
		await _wait(10.0)
	_check(_burning().size() > 10 and _burning(_show.banner._sheet).is_empty() and _show.banner.paper.is_visible_in_tree(),
			"a wet banner hangs there still after 150 s under a burning roof (%d patches)" % _burning().size())
	_town.house.tidy()
	await _frames(3)


# ---------- no blow, no heat ----------

func _short() -> void:
	print("held short")
	_show.ball.hold_above = .6
	await _drop()
	await _wait(5.0)
	_check(_hits.is_empty() and _blaze.only_shut() and _char() == 0.0, "a ball that hangs above the roof lights nothing")
	_show.ball.hold_above = 0.0
	await _wait(2.0)
	_show.reset()


func _bare() -> void:
	print("without the banner")
	_show.banner.queue_free()
	_town.house.tidy()    # the boards are still wet from the hose
	await _frames(3)
	await _drop()
	await _wait(1.1)
	var on := _burning()
	_say(1.1)
	_check(on.size() > 5 and on[0] < -4.4 and on[-1] > 4.4, "the roof burns just as well")
