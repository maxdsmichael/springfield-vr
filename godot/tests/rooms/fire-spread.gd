# Not a room: how far a fire goes and what stops it (lib/blaze.gd). A poster burns off its wall. A fence
# burns both ways from where it was lit, stops at a wet stretch, goes out where water falls and burns on
# where none does. What is burnt stays burnt. A fire in a room nobody is in goes on, and several fires
# burn at once. Wind drives a fire along, rain puts it out, and what is wet of rain does not catch. Run it alone with `--room fire-spread`.
extends "res://tests/rooms/fire.gd"


func run(tests: Node) -> void:
	t = tests
	blaze = Fire.blaze
	await _poster()
	await _fence()
	await _wind_and_rain()
	await _asleep()
	await _several()


# Where a level look meets something, or {}.
func _look(from: Vector3, to: Vector3) -> Dictionary:
	return t.app.house.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Layers.HAND_WORLD))


# Bart's rocket is drawn in one piece with his room and outlined with it. It burns away all the same.
func _poster() -> void:
	var poster: MeshInstance3D = t.app.house.get_node("barts-room").find_child("rocket poster", true, false)
	check("a poster, drawn with its room", poster != null and poster.has_meta("batched"))
	if poster == null:
		return
	var box: AABB = poster.global_transform * poster.mesh.get_aabb()
	var middle := box.get_center()
	var into := Vector3.LEFT if t.app.house.view.rooms["barts-room"].has_point(middle + Vector3.LEFT * 0.4) else Vector3.RIGHT
	var before := _look(middle + into * 0.4, middle - into * 0.4)
	check("a hand meets it there", not before.is_empty() and before.collider.get_meta("prop") == poster)
	var flame := _flame(Vector3(middle.x, box.position.y + 0.03, middle.z) + into * (box.size.x * 0.5 + 0.015))
	Fire.light(flame)
	var took := _burn(10.0, _burns.bind(before.collider))
	Fire.put_out(flame)
	_burn(2.0)
	Fire.blaze.view._put_on(_skin(before.collider))
	check("a lighter at its lower edge lights it in %.1f s, and it leaves the room's own mesh" % took, _burns(before.collider) and not poster.has_meta("batched"))
	var view: Node = t.app.house.view
	check("it is still drawn while it burns, with its room", (poster.layers & 0x7ffff != 0) == (not view.on or view.drawn.has("room barts-room")))
	var lasts := _burn(60.0, func() -> bool: return not poster.visible)
	await t._frames(2)
	var after := _look(middle + into * 0.4, middle - into * 0.4)
	check("%.0f s later it is gone, and a hand meets the wall behind it" % lasts, not poster.visible and not after.is_empty() and after.collider != before.collider)
	check("the wall does not burn", not _burns(after.collider))
	t.app.house.tidy()
	await t._frames(2)
	after = _look(middle + into * 0.4, middle - into * 0.4)
	check("Tidy hangs it up again, as part of the room", poster.visible and poster.has_meta("batched") and after.collider == before.collider)


# A wood fire stands against something for a while.
func _bonfire(at: Vector3) -> Fire.Flame:
	var f := _flame(at)
	f.tall = 0.4
	f.wide = 0.3
	f.power = 20.0
	return f


# Twelve metres of boards and two rails at the west end of the yard, seen from the yard. South of the fire
# they are dry. North of it a stretch is wet.
func _fence() -> void:
	var there := Vector3(-2.38, 0.6, -10.5)
	var hit := _look(there + Vector3(0.6, 0.0, 0.0), there - Vector3(0.6, 0.0, 0.0))
	check("a wooden fence", not hit.is_empty() and "fence west" in String(hit.collider.get_meta("prop").name))
	if hit.is_empty():
		return
	var fire := _bonfire(hit.position + Vector3(0.05, -0.25, 0.0))
	Fire.light(fire)
	var took := _burn(60.0, _burns.bind(hit.collider))
	check("a wood fire against it lights it, after %.0f s" % took, _burns(hit.collider) and took > 4.0)
	WaterDrain.reset_ledger()
	var poured := _hose(-1.8, -0.7, true)
	check("a stretch of it takes %.2f L" % poured, poured > 0.2 and absf(WaterDrain.soaked_litres - poured) < 1e-4)
	_burn(20.0)
	Fire.put_out(fire)
	var ms := Time.get_ticks_msec()
	var went := _burn(300.0, func() -> bool: return _reach().x > 1.8)
	print("  %d ms for %.0f s with up to %d patches alight" % [Time.get_ticks_msec() - ms, went, _patches(false) + _patches(true)])
	var far := _reach()
	check("in %.0f s it has gone %.1f m along the dry boards, and %.1f m to the wet ones" % [went, far.x, far.y], far.x > 1.8 and far.y < 1.3)
	check("one patch after another: %d burn" % (_patches(false) + _patches(true)), _patches(true) > 15 and far.x < 2.6)
	# Water on the south half only.
	var north := _cells(false)
	var burnt := _burnt(north)
	for i in 4:
		if _patches(true) > 0:
			_hose(0.05, 2.6)
	check("a hose on the south half puts it out there (%d left)" % _patches(true), _patches(true) == 0)
	_burn(15.0)
	check("the north half burns on (%d), and the south half has stayed out (%d)" % [_patches(false), _patches(true)], _patches(false) > 5 and _patches(true) < 3 and _burnt(north) > burnt)
	# Until the first patch is burnt out: then no flame lights that again.
	var first: Object = _skin(hit.collider).cell_at(hit.position + Vector3(0.0, 0.2, -0.3), Vector3.RIGHT)
	_burn(700.0, func() -> bool: return first.fuel <= 0.0)
	check("what has burnt out is black and has no flame", first.fuel <= 0.0 and first.char == 1.0 and first.flame == null)
	fire.at.z -= 0.3
	Fire.light(fire)
	_burn(30.0)
	Fire.put_out(fire)
	check("and a new fire held to it does not light it again", first.flame == null)
	var gone: Dictionary = WaterDrain.summary(t.get_tree())
	print("  water: %.3f L soaked in, %.3f L gone as steam" % [gone.soaked_litres, gone.evaporated_litres])
	WaterDrain.reset_ledger()
	t.app.house.tidy()
	await t._frames(2)
	check("Tidy: the fence is whole", blaze.skins.is_empty())


# The same boards with the wind along them, then in the rain, and after it.
func _wind_and_rain() -> void:
	var weather: Node = t.app.weather
	var was := [weather.mode, weather.season]
	weather.configure("clear", "summer")
	await t._frames(2)
	var boards := _look(Vector3(-1.8, 0.6, -10.5), Vector3(-3.0, 0.6, -10.5))
	var door := _look(Vector3(5.65, 0.8, 6.4), Vector3(5.65, 0.8, 5.2))
	check("a fence under the sky, and a door under the porch", not boards.is_empty() and not door.is_empty()
			and weather.exposed(boards.position + boards.normal * 0.1) and not weather.exposed(door.position + door.normal * 0.1))
	if boards.is_empty() or door.is_empty():
		return
	_anew()
	weather.wind = Vector2(0.0, 4.0)
	blaze.strike(boards.position, boards.normal, 0.3, 1600.0, 0.4, boards.collider, boards.shape)
	_burn(100.0)
	weather.wind = Vector2.ZERO
	var went := _reach()
	check("the wind takes the fire %.1f m with it in 100 s, and %.1f m against it" % [went.x, went.y], went.x > went.y + 0.4)
	blaze.strike(door.position, door.normal, 0.3, 1600.0, 0.4, door.collider, door.shape)
	_burn(4.0)
	WaterDrain.reset_ledger()
	var burnt := _patches(true) + _patches(false)
	weather.configure("rain", "summer")
	await t._frames(30)
	print("  %.1f mm of rain an hour" % weather.runoff._rate)
	_burn(120.0)
	var rained := _patches(true) + _patches(false)
	check("in plain rain the fence burns on where it burns (%d patches), and the fire hardly goes further (%d after two minutes)" % [burnt, rained],
			rained > 0 and rained < burnt * 1.15)
	weather.configure("storm", "summer")
	await t._frames(30)
	print("  %.1f mm of rain an hour" % weather.runoff._rate)
	var took := _burn(120.0, func() -> bool: return _patches(true) + _patches(false) == 0)
	check("a storm puts the fence out in %.0f s, and the door burns on (%d patches)" % [took, _skin(door.collider).burning],
			took > 1.0 and _patches(true) + _patches(false) == 0 and _skin(door.collider).burning > 2)
	check("what it boiled away is in the ledger (%.2f L)" % WaterDrain.steam_rain_litres, WaterDrain.steam_rain_litres > 0.0
			and absf(WaterDrain.summary(t.get_tree()).evaporated_litres - WaterDrain.steam_rain_litres) < 1e-6)
	weather.configure("clear", "summer")
	await t._frames(30)
	_anew()
	# However heat comes to a board, it finds the rain that lies there, and one shower only once.
	var board := _look(Vector3(-1.8, 0.6, -5.0), Vector3(-3.0, 0.6, -5.0))
	var cell: Object = blaze.skin_of(board.collider, board.shape).cell_at(board.position, board.normal)
	blaze.warm(cell, 5.0, 0.1, 0.1)
	var lay: float = cell.film
	cell._dry(cell.film)
	cell.hot = 0.0
	cell.told = 0.0
	blaze.warm(cell, 5.0, 0.1, 0.1)
	check("a board after the rain holds %.2f L a square metre, and once dried stays dry (%.2f)" % [lay, cell.film], lay > 0.2 and cell.film == 0.0)
	_anew()
	var lasts := []
	for at: float in [-7.0, -14.0]:    # the second as if the rain had been long ago
		var fresh := _look(Vector3(-1.8, 0.6, at), Vector3(-3.0, 0.6, at))
		var fire := _bonfire(fresh.position + Vector3(0.05, -0.25, 0.0))
		Fire.light(fire)
		lasts.append(_burn(90.0, func() -> bool: return (_cells(true) + _cells(false)).any(func(c: Object) -> bool: return c.flame != null and absf(c.where().z - at) < 1.0)))
		Fire.put_out(fire)
		weather.runoff.stopped = -1000000
	check("just after the rain a wood fire needs %.0f s to light the boards, and %.0f s when they are dry" % lasts, lasts[0] > lasts[1] * 1.5 and lasts[1] < 30.0)
	WaterDrain.reset_ledger()
	weather.configure(was[0], was[1])
	t.app.house.tidy()
	await t._frames(2)


# A hose goes over the fence between two places along it, as high as it stands, from the yard or from all
# round. Returns what the wood took.
func _hose(from: float, to: float, all_round := false) -> float:
	var took := 0.0
	var z := -10.5 + from
	while z < -10.5 + to:
		for i in 35 if all_round else 17:
			var a := Vector3(-1.8, -0.02 + i * 0.11, z)
			var b := a + Vector3.LEFT * 1.2
			if i == 34:
				a = Vector3(-2.44, 2.4, z)
				b = a + Vector3.DOWN
			elif i > 16:
				a = Vector3(-3.0, -0.02 + (i - 17) * 0.11, z)
				b = a + Vector3.RIGHT
			var hit := _look(a, b)
			if not hit.is_empty() and hit.position.x > -2.6 and hit.position.x < -2.3:
				took += Fire.wet(hit.position, hit.normal, 0.12, 0.05, hit.collider, hit.shape)
		z += 0.15
	return took


# The patches of the fence and its rails, south or north of where the fire was lit.
func _cells(south: bool) -> Array:
	var some := []
	for skin in blaze.all_skins():
		if skin.body is StaticBody3D and skin.body.has_meta("prop") and String(skin.body.get_meta("prop").name).begins_with("fence west"):
			some.append_array(skin.cells.values().filter(func(c: Object) -> bool: return (c.where().z > -10.5) == south))
	return some


func _patches(south: bool) -> int:
	return _cells(south).filter(func(c: Object) -> bool: return c.flame != null).size()


# How much of these is gone, in patches.
func _burnt(some: Array) -> float:
	return some.reduce(func(sum: float, c: Object) -> float: return sum + 1.0 - c.fuel, 0.0)


# How far the fire has gone, south and north.
func _reach() -> Vector2:
	var far := Vector2.ZERO
	for south: bool in [true, false]:
		for cell in _cells(south):
			if cell.flame or cell.fuel < 0.9:
				far[0 if south else 1] = maxf(far[0 if south else 1], absf(cell.where().z + 10.5))
	return far


# A poster burns in Bart's room while the player stands downstairs. The room rests, and its fire does not.
func _asleep() -> void:
	var view: Node = t.app.house.view
	var poster: MeshInstance3D = t.app.house.get_node("barts-room").find_child("rad poster", true, false)
	var box: AABB = poster.global_transform * poster.mesh.get_aabb()
	var middle := box.get_center()
	var flame: Fire.Flame = null
	for into: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var hit := _look(middle + into * 0.3, middle - into * 0.3)
		if not hit.is_empty() and hit.collider.get_meta("prop") == poster:
			flame = _flame(Vector3(hit.position.x, box.position.y + 0.04, hit.position.z) + into * 0.015)
			break
	check("another poster in a room upstairs", flame != null)
	if flame == null:
		return
	await t._go(t.left, Vector3(2, 1.5, -2), 1)
	await t._go(t.right, Vector3(2.4, 1.5, -2), 1)
	view.settle()
	check("nobody is near: the room rests", not view.awake.has("barts-room"))
	Fire.light(flame)
	var waited := 0
	while waited < 72 * 6 and not blaze.all_skins().any(func(s: Object) -> bool: return s.burning > 0):
		await t.get_tree().physics_frame
		waited += 1
	Fire.put_out(flame)
	var skin: Object = null
	for some in blaze.all_skins():
		if some.burning > 0:
			skin = some
	check("its poster lights", skin != null)
	if skin == null:
		return
	var fuel := _left(skin)
	for i in 72 * 4:
		await t.get_tree().physics_frame
	check("four seconds on, with the room still at rest, more of it burns (%d patches) and more is gone" % skin.burning, not view.awake.has("barts-room") and skin.burning > 1 and _left(skin) < fuel)
	_burn(60.0, func() -> bool: return not poster.visible)
	check("and it burns away unseen", not poster.visible)
	t.app.house.tidy()
	await t._frames(2)


# Fires in five places at once. Each goes its own way, and to put one out changes nothing for the rest.
func _several() -> void:
	var bodies := {}
	var lighters: Array[Fire.Flame] = []
	for part: Array in [["Loose sheet music", "living-room"], ["Loose mail", "front-hall"], ["Loose comic book", "barts-room"], ["Loose morning newspaper", "front-porch"]]:
		var paper := t._holdable(part[0], part[1]) as Carried
		check("%s in the %s" % part, paper != null)
		if paper == null:
			continue
		bodies[part[0]] = paper.body
		var top := paper.body.global_transform * paper.box
		var flame := _flame(Vector3(top.get_center().x, top.end.y + 0.012, top.get_center().z))
		lighters.append(flame)
	var boards := _look(Vector3(-1.8, 0.6, -10.5), Vector3(-3.0, 0.6, -10.5))
	bodies["fence"] = boards.collider
	lighters.append(_bonfire(boards.position + Vector3(0.05, -0.25, 0.0)))
	for flame in lighters:
		Fire.light(flame)
	var took := _burn(40.0, func() -> bool: return bodies.values().all(_burns) or bodies.values().any(func(b: Node) -> bool: return _skin(b) != null and _skin(b).spent > 6))
	var alight := bodies.keys().filter(func(n: String) -> bool: return _burns(bodies[n]))
	check("after %.0f s it burns in %d places at once: %s" % [took, alight.size(), alight], alight.size() >= 4)
	for flame in lighters:
		Fire.put_out(flame)
	var out: String = alight[0]
	for cell in _skin(bodies[out]).cells.values().filter(func(c: Object) -> bool: return c.flame != null):
		Fire.wet(cell.where(), cell.facing(), 0.1, 0.05, bodies[out])
	check("water puts the %s out" % out, not _burns(bodies[out]))
	_burn(1.0)
	var rest := alight.filter(func(n: String) -> bool: return n != out and _burns(bodies[n]))
	check("and the other %d burn on" % rest.size(), rest.size() == alight.size() - 1 and not _burns(bodies[out]))
	WaterDrain.reset_ledger()
	t.app.house.tidy()
	await t._frames(3)
	check("Tidy ends them all", blaze.flames.size() == blaze._shut and not blaze.is_physics_processing())
