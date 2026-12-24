# PC town, headless: --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/fire.gd
# How the town burns with no festival in it: a house, a fence, plants, an awning and what stands in the
# street and in the shops, all at once in different streets, with the player at home the whole time.
extends Node

const Fuel := preload("res://lib/fuel.gd")
const Paints := preload("res://town/exteriors/paints.gd")
const STEP := 1.0 / 72.0
var _app: Node
var _blaze: Node
var _kindling: Node
var _checks := 0
var _failures := 0
var _flames := {}       # what burns -> the flame held to it
var _spots := {}        # and where: [place, out, body]


func run(app: Node) -> void:
	_app = app
	_blaze = Fire.blaze
	_kindling = app.kindling
	app.weather.configure("clear", "autumn")
	await _frames(20)
	_check(app.new_year.state == "off" and _blaze.only_shut(), "nothing burns, and there is no festival (%s)" % app.new_year.state)
	_check(_kindling.pieces == 0, "nothing of the town is cut out for a fire yet")
	_many_in_one("school partitions", ["wood", "plaster", "glass"])
	_many_in_one("shut doors", ["wood", "metal"])
	var twins := _twins()
	_check(twins.size() == 2, "two houses are built alike")
	await _several_fires(twins)
	await _wet_first(twins[1])
	await _tidied(twins[0])
	await _candles()
	await _range()
	print("FIRE %d checks, %d failures" % [_checks, _failures])
	if _failures:
		get_tree().quit(1)
		await get_tree().create_timer(60.0).timeout


func _check(ok: bool, label: String) -> void:
	_checks += 1
	print("  %s: %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


# The fire runs on by itself, and now and then the town has a frame to put in what it is about to reach.
func _burn(seconds: float, until := Callable()) -> float:
	var steps := 0
	while steps * STEP < seconds and not (until.is_valid() and until.call()):
		_blaze._physics_process(STEP)
		steps += 1
		if steps % 24 == 0:
			await _frames(1)
	return steps * STEP


# The candles of the manor light what is held to them, go out in water, and are lit again by another flame. When
# nobody is in the hall they cost nothing, and which are out is kept.
func _candles() -> void:
	var candles: Node = _app.find_child("Candle flames", true, false)
	var mine := func() -> int: return _blaze.flames.filter(func(f: Object) -> bool: return f.feed == candles).size()
	_check(not candles.awake and mine.call() == 0, "from home the manor's candles are no part of the fire")
	var home: Vector3 = _app.destinations.home
	var one: Vector3 = candles.place(0)
	_app.player.spawn(Vector3(one.x, _app.destinations.mansion.y, one.z), 0.0)
	for i in 600:
		if candles.awake:
			break
		await _frames(1)
	var all: int = candles.lit.size()
	_check(candles.awake and mine.call() == all, "in the hall all %d burn" % all)
	await _burn(120.0)
	var hurt := _marks()
	_check(_blaze.flames.size() == all + _blaze._shut and hurt.is_empty(), "and two minutes later nothing round them has a mark (%d flames)%s" % [_blaze.flames.size(), hurt])
	var page := StaticBody3D.new()
	page.collision_layer = Layers.FUEL
	page.set_meta(&"burns", "paper")
	var form := CollisionShape3D.new()
	form.shape = BoxShape3D.new()
	form.shape.size = Vector3(0.2, 0.004, 0.2)
	page.add_child(form)
	_app.add_child(page)
	page.global_position = one + Vector3.UP * 0.25
	await _frames(2)
	var burns := func() -> bool:
		var skin: Object = _blaze.skins.get(page.get_instance_id())
		return skin != null and skin.burning > 0
	var took := await _burn(20.0, burns)
	_check(burns.call(), "one lights a page held over it in %.1f s" % took)
	if _blaze.skins.has(page.get_instance_id()):
		_blaze.drop(_blaze.skins[page.get_instance_id()])
	page.queue_free()
	await _frames(2)
	WaterDrain.reset_ledger()
	var water := Fire.wet(one, Vector3.UP, 0.05, 0.01)
	var out: int = candles.lit.count(0)
	_check(out > 0 and out < all and mine.call() == all - out and absf(water - out * candles.TAKES) < 1e-7
			and absf(WaterDrain.summary(get_tree()).evaporated_litres - water) < 1e-7, "a splash puts %d out, and its %.1f ml are in the ledger" % [out, water * 1000.0])
	_app.player.spawn(home, 0.0)
	for i in 600:
		if not candles.awake:
			break
		await _frames(1)
	_check(not candles.awake and mine.call() == 0, "out of the hall they rest again")
	_app.player.spawn(Vector3(one.x, _app.destinations.mansion.y, one.z), 0.0)
	for i in 600:
		if candles.awake:
			break
		await _frames(1)
	_check(candles.lit.count(0) == out and mine.call() == all - out, "and back in it the same ones are out")
	var f := Fire.Flame.new()
	f.at = one
	f.tall = 0.05
	f.wide = 0.02
	Fire.light(f)
	await _burn(0.5)
	Fire.put_out(f)
	_check(candles.lit[0] == 1, "a lighter lights one again")
	candles.tidy()
	_check(candles.lit.count(0) == 0, "and Tidy all of them")
	_app.player.spawn(home, 0.0)
	await _frames(4)


# A school's walls are drawn in one piece, and so are its shut doors. The fire asks what is at the place it
# touches: the panelling, the plaster, the pane, or the steel door between wooden ones.
func _many_in_one(called: String, of: Array) -> void:
	var part: MeshInstance3D = _app.house.find_child(called, true, false)
	var found := {}
	var right := 0
	for slot in part.mesh.get_surface_count():
		var drawn := part.mesh.surface_get_arrays(slot)
		var p: PackedVector3Array = drawn[Mesh.ARRAY_VERTEX]
		var i: PackedInt32Array = drawn[Mesh.ARRAY_INDEX]
		var said := Fuel.of_part(part, null, slot)
		found[said] = true
		for f in range(0, i.size(), 3):   # some of its faces are hidden in a neighbour's
			if Fuel._slot_at(part, part.to_global((p[i[f]] + p[i[f + 1]] + p[i[f + 2]]) / 3.0)) == slot:
				right += 1
				break
	_check(right == part.mesh.get_surface_count() and of.all(func(one: String) -> bool: return found.has(one)),
			"%s: fire finds each of the %d paints where it is, and they are %s" % [called, right, ", ".join(found.keys())])


# The range of the school's kitchen, with all its rings on: three minutes, and only they burn.
func _range() -> void:
	var stove: Node
	for b: Node in _app.house.behaviours:
		if b.get_script().resource_path.ends_with("/stove.gd") and _app.house.get_node("school-commons").is_ancestor_of(b.prop):
			stove = b
	_check(stove != null, "the school's kitchen has a range")
	if stove == null:
		return
	for i in stove.burner_roots.size():
		stove.set_burner(i, 1.0)
	await _frames(2)
	var on := func() -> int: return _blaze.flames.filter(func(f: Object) -> bool: return f.feed == stove).size()
	await _burn(180.0)
	var hurt := _marks()
	_check(on.call() == stove.burner_roots.size() and hurt.is_empty(), "its %d rings burn for three minutes and leave no mark%s" % [on.call(), hurt])
	_app.house.tidy()
	await _frames(4)


# Two wooden houses with the same faces in them, in different streets.
func _twins() -> Array:
	var like := {}
	for id: String in _kindling._lots:
		var lot = _kindling._lots[id]
		var wood := 0
		var all := 0
		for r: Array in lot.runs:
			all += r[3] - r[2]
			if r[4] == &"wood":
				wood += r[3] - r[2]
		if wood < all / 4 or wood == 0:
			continue
		var key := [wood, all]
		for other: Array in like.get(key, []):
			if other[1].place.get_center().distance_to(lot.place.get_center()) > 60.0 \
					and minf(_from_home(lot), _from_home(other[1])) > 100.0:
				return [other, [id, lot]]
		like.get_or_add(key, []).append([id, lot])
	return []


func _from_home(lot: RefCounted) -> float:
	var at: Vector2 = lot.place.get_center()
	return at.distance_to(Vector2(_app.head.global_position.x, _app.head.global_position.z))


# Everything there is cut out, so that a place on it can be picked.
func _open(at: Vector3) -> void:
	_blaze._look()
	_kindling.near(at, 6.0)
	await _frames(4)
	while _kindling.is_physics_processing():
		await _frames(1)


# The first few pieces of a lot that are made of `stuff`.
func _open_pieces(lot: RefCounted, stuff: StringName) -> void:
	await _open(_ground(lot.place.get_center()))
	for piece: RefCounted in lot.pieces.filter(func(p: RefCounted) -> bool: return p.stuff == stuff).slice(0, 3):
		await _open((lot.on.global_transform if lot.on else Transform3D.IDENTITY) * piece.box.get_center())


# A face of a lot that is made of `stuff`: a wall near the ground, or the underside of an awning.
func _face(lot: RefCounted, stuff: StringName, below := false) -> Array:
	var best := []
	var score := INF
	var in_the_way := {}
	for piece: RefCounted in lot.pieces:
		if piece.stuff != stuff or not piece.asked:
			continue
		var arrays: Array = piece.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var outs: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in range(0, points.size(), 3):
			var way := outs[i]
			if (way.y > -0.3) if below else (absf(way.y) > 0.3):
				continue
			var middle := (points[i] + points[i + 1] + points[i + 2]) / 3.0
			var big := (points[i + 1] - points[i]).cross(points[i + 2] - points[i]).length()
			var worth := absf(middle.y - _floor(lot, middle) - 0.6) - minf(big, 0.5) * 2.0
			if worth < score:
				var to: Transform3D = lot.on.global_transform if lot.on else Transform3D.IDENTITY
				for side: float in [0.3, -0.3] if lot.on else [0.3]:   # what stands behind a window is reached from within
					var hit: Dictionary = _blaze._look_along(to * (middle + way * side), to * (middle - way * side * 0.1), [] as Array[RID])
					var met := "nothing" if hit.is_empty() else Fuel.name_on(hit.collider, hit.shape, hit.position)
					if met == stuff:
						score = worth
						best = [hit.position, hit.normal, hit.collider]
					in_the_way[met if hit.is_empty() else "%s (%s)" % [met, hit.collider.name]] = middle
	if best.is_empty():
		print("  looking for %s met " % stuff, in_the_way)
	return best


func _floor(lot: RefCounted, at: Vector3) -> float:
	return _app.roads.floor + _app.terrain.height(at.x, at.z) if lot.on == null else at.y - 0.6


func _hold(what: String, spot: Array, size := 0.4, now := false) -> void:
	if spot.is_empty():
		_check(false, "%s: a place to hold a flame to" % what)
		return
	var f := Fire.Flame.new()
	f.tall = size * 1.5
	f.wide = size
	f.at = spot[0] + spot[1] * 0.04 - Vector3.UP * size * 0.4
	f.power = 60.0 * size
	f.sears = 0.0
	if now:
		Fire.light(f)
	_flames[what] = f
	_spots[what] = spot


# What has burnt or been scorched near a place: [patches alight, patches touched at all].
func _damage(at: Vector3, within := 8.0) -> Array:
	var lit := 0
	var hurt := 0
	for skin: RefCounted in _blaze.all_skins():
		if not skin.stands():
			continue
		for cell: RefCounted in skin.cells.values():
			if skin.place_of(cell).distance_to(at) < within:
				lit += int(cell.flame != null)
				hurt += int(cell.flame != null or cell.char > 0.02 or cell.fuel < 0.99)
	return [lit, hurt]


# What has a mark of a fire, though it can burn: [what it is, how black, where].
func _marks() -> Array:
	var found := []
	for skin: RefCounted in _blaze.all_skins():
		for cell: RefCounted in skin.cells.values():
			if cell.stuff.burns and (cell.flame or cell.char > 0.02 or cell.fuel < 1.0):
				found.append([skin.body.get_path(), cell.stuff.name, snappedf(cell.char, 0.01), skin.place_of(cell).snappedf(0.01)])
				break
	return found


func _several_fires(twins: Array) -> void:
	var house: RefCounted = twins[0][1]
	var other: RefCounted = twins[1][1]
	var hard := [&"brick", &"stone", &"metal", &"glass", &"concrete", &"plaster"]
	var shop := _nearest(func(lot: RefCounted) -> bool: return lot.runs.any(func(r: Array) -> bool: return r[4] == &"cloth"))
	var brick := _nearest(func(lot: RefCounted) -> bool: return lot.runs.size() > 0 and lot.runs.all(func(r: Array) -> bool: return r[4] in hard))
	for lot: RefCounted in [house, other]:
		await _open(_ground(lot.place.get_center()))
	_hold("a house", _face(house, &"wood"))
	for kind: StringName in [&"oak", &"hedge", &"shrub", &"leaves", &"picket"]:
		await _plant(kind)
	await _open_pieces(shop, &"cloth")
	_hold("an awning", _face(shop, &"cloth", true))
	for thing: Array in [["a bench", "Street furniture", &"wood"], ["a packet on a shelf", "Groceries", &"paper"],
			["a curtain behind a window", "Architecture", &"cloth"], ["a picture in a neighbour's room", "Neighborhood interiors", &"paper"]]:
		await _thing(thing[0], thing[1], thing[2])
	# The garden of 742 is planted again for the town. There the drawn fence burns, not the slab that it hides.
	var slab: MeshInstance3D = _app.house.get_node("back-yard/fence west")
	var at := (slab.global_transform * slab.get_aabb()).get_center()
	await _open(at)
	var hit: Dictionary = _blaze._look_along(at + Vector3.RIGHT, at + Vector3.LEFT, [] as Array[RID])
	_check(not hit.is_empty() and not (hit.collider.has_meta(&"prop") and hit.collider.get_meta(&"prop") == slab), "the slab behind the fence of 742 is no fuel%s" % ["" if hit.is_empty() else " (%s)" % hit.collider.get_path()])
	if not hit.is_empty():
		_hold("the fence of 742", [hit.position, hit.normal, hit.collider])
	if brick:
		await _open(_ground(brick.place.get_center()))
		_hold("a brick wall", _face(brick, &"plaster"))
	print("  %d pieces stand ready for %d fires" % [_kindling.pieces, _flames.size()])

	var began := {}
	var from: float = _blaze.now
	for what: String in _flames:
		Fire.light(_flames[what])
	var watch := func() -> bool:
		for what: String in _flames:
			if not began.has(what) and _alight(what):
				began[what] = _blaze.now - from
		return false
	await _burn(40.0, watch)
	for what: String in _flames:
		Fire.put_out(_flames[what])
	for what: String in _flames:
		if what == "a brick wall":
			_check(not _alight(what), what + " never burns")
		else:
			_check(began.has(what), "%s catches%s" % [what, " after %.1f s" % began[what] if began.has(what) else ""])
	at = _spots["a house"][0]
	var early := _damage(at, 30.0)
	_check(early[0] > 0 and early[0] < 60, "the house burns on by itself where the flame was, and only there (%d patches)" % early[0])
	var began_at: float = _blaze.now
	await _burn(80.0)
	var late := _damage(at, 30.0)
	_check(late[0] > early[0] * 2, "and spreads while nobody is within %d m: %d patches after %d s more" % [_from_home(house), late[0], _blaze.now - began_at])
	for what: String in ["an awning", "a packet on a shelf", "a curtain behind a window", "a raked pile"]:
		if _spots.has(what):
			var skin: RefCounted = _blaze.skins.get(_spots[what][2].get_instance_id())
			_check(skin != null and (skin.eaten or skin.leafy or what == "a packet on a shelf") and skin.cells.values().any(func(c: RefCounted) -> bool: return c.fuel <= 0.0), what + " is eaten away where it burned")
	_check(_damage(_ground(other.place.get_center()), maxf(other.place.size.x, other.place.size.y))[1] == 0,
			"the house built just like it, %d m away, has no mark" % house.place.get_center().distance_to(other.place.get_center()))
	_check(_blaze.flames.size() > _blaze.view.PC_POOL[0], "more burns (%d patches) than can be drawn at once" % _blaze.flames.size())


func _alight(what: String) -> bool:
	var skin: RefCounted = _blaze.skins.get(_spots[what][2].get_instance_id())
	return skin != null and skin.burning > 0


func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, _app.roads.floor + _app.terrain.height(at.x, at.y), at.y)


func _nearest(fits: Callable) -> RefCounted:
	var best: RefCounted
	for lot: RefCounted in _kindling._lots.values():
		if fits.call(lot) and _from_home(lot) > 60.0 and (best == null or _from_home(lot) < _from_home(best)):
			best = lot
	return best


func _plant(kind: StringName) -> void:
	var called: String = {&"oak": "a tree", &"hedge": "a hedge", &"shrub": "a bush", &"leaves": "a raked pile", &"picket": "a garden fence"}[kind]
	var best: Array
	for bed: Array in _kindling._beds.values():
		for plant: Array in bed:
			var from: float = plant[1][0].distance_to(_app.head.global_position)
			if plant[0] == kind and from > 60.0 and (best.is_empty() or from < best[0]):
				best = [from, plant]
	var foot: Vector3 = best[1][1][0]
	await _open(foot)
	var size: Vector3 = (best[1][1][3] as Basis).get_scale()
	var up: float = _kindling._forms[[kind, best[1][1][4]]].stem * size.y - 0.35 if kind == &"oak" else 0.25
	var to := foot + Vector3.UP * up
	for way: Vector3 in [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD]:
		var from: Vector3 = to + way * 3.0 if kind != &"oak" else to + way * 1.1
		var hit: Dictionary = _blaze._look_along(from, to if kind != &"oak" else from + Vector3.UP * 3.0, [] as Array[RID])
		if not hit.is_empty() and _kindling.is_ancestor_of(hit.collider) and hit.collider.position.distance_to(foot) < 0.5:
			_hold(called, [hit.position, hit.normal, hit.collider])
			return
	_check(false, called + ": a place to hold a flame to")


func _thing(called: String, by: String, stuff: StringName) -> void:
	var seen := {}
	for square: Array in _kindling._squares.values():
		for lot: RefCounted in square:
			if seen.has(lot) or lot.on == null or _kindling._top(lot.on).name != by or not lot.on.is_visible_in_tree() or not _has(lot, stuff):
				continue
			seen[lot] = true
			await _open(_ground(lot.place.get_center()))
			await _open_pieces(lot, stuff)
			var spot := _face(lot, stuff)
			if not spot.is_empty():
				_hold(called, spot, 0.2)
				return
			if seen.size() > 12:
				break
	_check(false, called + ": a place to hold a flame to")


# Whether anything of a thing is painted as `stuff`.
func _has(lot: RefCounted, stuff: StringName) -> bool:
	if lot.runs.is_empty() or lot.runs[0] == null:    # cut into pieces already
		return lot.pieces.any(func(p: RefCounted) -> bool: return p.stuff == stuff)
	var corners: PackedInt32Array = lot.runs[0][1]
	var colours: PackedColorArray = lot.runs[0][2]
	for c in range(0, corners.size(), 3):
		if Paints.stuff_of(colours[corners[c]], lot.paints, &"") == stuff:
			return true
	return false


# The same wall of the house built alike, hosed down first. A flame that lit the other in seconds does nothing.
func _wet_first(twin: Array) -> void:
	var spot := _face(twin[1], &"wood")
	if spot.is_empty():
		return
	var before := _balance()
	var kept: float = Fire.wet(spot[0], spot[1], 0.8, 3.0, spot[2])
	_check(kept > 0.0 and kept < 3.0, "the wall holds %.2f l of three, and the rest runs off" % kept)
	WaterDrain.record_drain(WaterDrain.storm_at(spot[0]), 3.0 - kept, Water.COLOUR, &"storm_runoff")
	_hold("a wet wall", spot, 0.4, true)
	await _burn(12.0)
	_check(not _alight("a wet wall"), "a wet wall does not burn after 12 s in the flame")
	var lit := await _burn(120.0, _alight.bind("a wet wall"))
	_check(_alight("a wet wall"), "and does once the flame has dried it, %.0f s later" % lit)
	Fire.put_out(_flames["a wet wall"])
	var mine: RefCounted = _blaze.skins[spot[2].get_instance_id()]
	var other: RefCounted = _blaze.skins[_spots["a house"][2].get_instance_id()]
	for skin: RefCounted in [mine, other]:
		skin.coat()
	_check(mine._map != other._map and mine._dressed[0][0] != other._dressed[0][0]
			and mine._dressed[0][0].material_override != other._dressed[0][0].material_override, "each of the two has its own picture of its burns")
	_check(absf(_balance() - before - 3.0) < 0.001, "all three litres are accounted for (%.5f)" % (_balance() - before))


func _balance() -> float:
	var s := WaterDrain.summary(get_tree())
	return s.active_surface_litres + s.active_vessel_litres + s.active_cloth_litres + s.loose_ice_litres \
			+ s.melting_litres + s.falling_litres + s.drained_litres + s.evaporated_litres + s.wiped_litres


# Tidy puts out everything, and everything is whole again.
func _tidied(twin: Array) -> void:
	var spot: Array = _spots["a house"]
	_app.house.tidy()
	await _frames(4)
	_check(_blaze.only_shut() and _blaze.all_skins().is_empty(), "Tidy puts out every fire, and nothing is burnt any more")
	_hold("the house again", spot, 0.4, true)
	await _burn(40.0, _alight.bind("the house again"))
	_check(_alight("the house again"), "so that the same wall can burn again")
	Fire.put_out(_flames["the house again"])
	_app.house.tidy()
