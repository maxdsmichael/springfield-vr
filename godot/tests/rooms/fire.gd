# Not a room: how fire travels (lib/blaze.gd). A lighter lights a sheet of paper, the paper is carried
# through a doorway and lights a coat, and with the paper out the coat burns on. Then the same with wet
# paper, and with something solid in the way. Nothing here is told what may burn. Run it alone with
# `--room fire`.
extends RefCounted

const Fuel := preload("res://lib/fuel.gd")
const STEP := 1.0 / 72.0
var t: Node
var blaze: Node


func run(tests: Node) -> void:
	t = tests
	blaze = Fire.blaze
	check("the house has one place where everything burns, asleep while nothing does", blaze != null and not blaze.is_physics_processing())
	if blaze == null:
		return
	await _through_a_doorway()
	await _wet_paper()
	await _barriers()
	await _thin_barriers()
	await _loose_ends()
	await _through_a_hedge()
	await _made_by_scripts()


func check(what: String, ok: bool) -> void:
	print("  %s: %s" % ["ok" if ok else "no", what])
	t.check(what, ok)


# Runs the fire on by itself, as fast as it goes: nothing else in the house moves.
func _burn(seconds: float, until := Callable()) -> float:
	var gone := 0.0
	while gone < seconds and not (until.is_valid() and until.call()):
		blaze._physics_process(STEP)
		gone += STEP
	return gone


# The next fire burns exactly as the last one did: the dice fall the same way, and it is the same one's turn.
func _anew() -> void:
	blaze._dice.seed = 1
	for turn: String in ["now", "_muster_began", "_mustered", "_next", "_next_cooling", "_next_group"]:
		blaze.set(turn, 0)


func _skin(body: Node) -> Object:
	return blaze.skins.get(body.get_instance_id())


func _burns(body: Node) -> bool:
	var skin := _skin(body)
	return skin != null and skin.burning > 0


# A lighter's flame, with no hand and no lighter to it.
func _flame(at: Vector3) -> Fire.Flame:
	var f := Fire.Flame.new()
	f.at = at
	f.tall = 0.042
	f.wide = 0.017
	f.power = 0.1
	f.sears = 0.0
	return f


func _through_a_doorway() -> void:
	var lighter: Node = t._behaviour("grill_lighter", "living-room")
	var paper := t._holdable("Loose sheet music", "living-room") as Carried
	var coat := t._holdable("moving coat green", "front-hall") as Cloth
	check("a lighter, sheet music and a coat in the hall", lighter != null and paper != null and coat != null)
	if lighter == null or paper == null or coat == null:
		return
	await t._go(t.left, paper.body.global_transform * paper.box.get_center())
	await t._grip(t.left, true)
	check("one hand takes the sheet music", paper.holder == t.left)
	await t._go(t.right, lighter.prop.global_transform * lighter.prop.mesh.get_aabb().get_center())
	await t._grip(t.right, true)
	check("the other takes the lighter", lighter.carried.holder == t.right)
	# Out into the middle of the room, away from the piano.
	var here := Vector3(2.6, 1.25, 3.1)
	await t._go(t.left, here, 30)
	await t._go(t.right, here + Vector3(-0.5, 0.0, 0.1), 30)
	t.triggering[t.right] = true
	await t._frames(4)
	check("a pull of the trigger lights it, and the fire wakes", lighter.lit and blaze.is_physics_processing() and blaze.flames.size() - blaze._shut == 1)
	for i in 3:
		await t._go(t.right, t.right.global_position + (_under(paper) + Vector3.DOWN * 0.025 - lighter.tip_world()), 12)
	var waited := 0
	while not _burns(paper.body) and waited < 72 * 6:
		await t.get_tree().physics_frame
		waited += 1
	check("held to the paper, it catches (after %.1f s)" % (waited / 72.0), _burns(paper.body))
	t.triggering[t.right] = false
	await t._go(t.right, here + Vector3(-0.7, 0.0, 0.1), 12)
	check("the lighter is out and the paper burns on", not lighter.lit and _burns(paper.body))
	# Through the doorway into the hall, and under the hem of the coat.
	await t._go(t.left, Vector3(3.9, 1.2, 3.1), 30)
	await t._go(t.left, Vector3(5.0, 1.2, 3.1), 30)
	var hem: Vector3 = coat.where()
	for x in coat._columns:
		var p: Vector3 = coat._pt((coat._total - 1) * coat._columns + x)
		if p.y < hem.y:
			hem = p
	await t._go(t.left, t.left.global_position + (hem + Vector3(0.0, -0.12, 0.0) - paper.body.global_position), 40)
	waited = 0
	while not _burns(coat.soft) and waited < 72 * 8 and _burns(paper.body):
		await t.get_tree().physics_frame
		waited += 1
	check("under the coat, the burning paper lights it (after %.1f s)" % (waited / 72.0), _burns(coat.soft))
	# The first fire is put out, by water, and taken away.
	var left_of_paper: float = paper.box.size.y
	await t._go(t.left, Vector3(5.6, 1.1, 1.2), 20)
	for f: Fire.Flame in _skin(paper.body).cells.values().map(func(c): return c.flame):
		if f:
			Fire.douse(t.get_tree(), f.spot, 0.12, 0.03)
	await t._frames(3)
	var burnt := _skin(coat.soft).spent as int
	check("water puts the paper out, and the coat burns on by itself", not _burns(paper.body) and _burns(coat.soft))
	await t._grip(t.left, false)
	var fuel: float = _left(_skin(coat.soft))
	_burn(4.0)
	check("four seconds later the coat has used up more of itself (%.2f to %.2f), and the paper has stayed out" % [fuel, _left(_skin(coat.soft))],
			_burns(coat.soft) and _left(_skin(coat.soft)) < fuel and not _burns(paper.body))
	await t._grip(t.right, false)
	t.app.house.tidy()
	await t._frames(3)
	check("Tidy puts it all out and makes it whole, and the fire sleeps",
			blaze.flames.size() == blaze._shut and coat.gone.is_empty() and not paper.broken and is_equal_approx(paper.box.size.y, paper._whole[0].size.y if not paper._whole.is_empty() else paper.box.size.y) and not blaze.is_physics_processing())


# The middle of the lowest edge of a loose thing.
func _under(thing: Carried) -> Vector3:
	var lowest := thing.body.global_transform * thing.box.get_center()
	for i in 8:
		var corner := thing.body.global_transform * thing.box.get_endpoint(i)
		if corner.y < lowest.y:
			lowest = corner
	return lowest.lerp(thing.body.global_transform * thing.box.get_center(), 0.3)


# How much of a skin's patches is left, on average.
func _left(skin: Object) -> float:
	var sum := 0.0
	for cell in skin.cells.values():
		sum += cell.fuel
	return sum / maxf(skin.cells.size(), 1.0)


# The comic book laid in the air in the middle of the living room, flat, by itself.
func _sheet(room := "barts-room", part := "Loose comic book") -> Carried:
	var paper := t._holdable(part, room) as Carried
	paper.body.freeze = true
	paper.body.global_transform = Transform3D(Basis.IDENTITY, Vector3(2.4, 1.3, 2.6))
	return paper


func _wet_paper() -> void:
	var paper := _sheet()
	await t._frames(2)
	var edge := paper.body.global_transform * Vector3(paper.box.get_center().x, paper.box.position.y - 0.025, paper.box.get_center().z)
	var flame := _flame(edge)
	Fire.light(flame)
	var dry := _burn(10.0, _burns.bind(paper.body))
	check("a flame under a dry comic lights it in %.1f s" % dry, _burns(paper.body))
	Fire.put_out(flame)
	blaze.clear()
	# The same page after a splash.
	WaterDrain.reset_ledger()
	var took := Fire.wet(edge + Vector3.UP * 0.02, Vector3.DOWN, 0.16, 0.05, paper.body)
	check("a splash wets it, and what it takes is in the ledger (%.4f L)" % took, took > 0.003 and took < 0.05 and absf(WaterDrain.soaked_litres - took) < 1e-6)
	Fire.light(flame)
	_burn(dry * 3.0)
	check("wet, the same flame held three times as long does not light it", not _burns(paper.body))
	var longer := _burn(90.0, _burns.bind(paper.body))
	var gone: Dictionary = WaterDrain.summary(t.get_tree())
	check("it boils dry first, and lights after %.0f s more" % longer, _burns(paper.body))
	check("every drop it held is still there or went off as steam", absf(gone.soaked_litres + gone.evaporated_litres - took) < 1e-5)
	Fire.put_out(flame)
	blaze.clear()
	check("wiped, it holds nothing", absf(WaterDrain.soaked_litres) < 1e-7)
	paper.tidy()


func _barriers() -> void:
	var paper := _sheet()
	# A flame a hand's width under the page, and a sheet of metal between them.
	var under := paper.body.global_position + Vector3.DOWN * 0.05
	var flame := _flame(under)
	flame.tall = 0.1
	flame.wide = 0.05
	flame.power = 1.0
	var plate := _plate(Vector3(0.5, 0.004, 0.5), paper.body.global_position + Vector3.DOWN * 0.03)
	await t._frames(2)
	Fire.light(flame)
	_burn(20.0)
	check("a metal plate between them keeps the flame off the page for 20 s", not _burns(paper.body) and (_skin(paper.body) == null or _hottest(paper.body) < 40.0))
	check("the plate has soot on it, and does not burn", _skin(plate) != null and not _burns(plate) and _black(plate) > 0.1)
	plate.queue_free()
	await t._frames(2)
	var open := _burn(20.0, _burns.bind(paper.body))
	check("with the plate away it lights in %.1f s" % open, _burns(paper.body))
	Fire.put_out(flame)
	blaze.clear()
	paper.tidy()
	await _shut_door()


# A sheet of steel.
func _plate(size: Vector3, at: Vector3) -> StaticBody3D:
	var plate := StaticBody3D.new()
	plate.collision_layer = Layers.HAND_WORLD
	plate.set_meta("surface", "metal")
	var form := CollisionShape3D.new()
	form.shape = BoxShape3D.new()
	form.shape.size = size
	plate.add_child(form)
	t.app.add_child(plate)
	plate.global_position = at
	return plate


# The page lies on the plate, and the flame is right under it. And a coat hangs right behind one.
func _thin_barriers() -> void:
	_anew()
	var paper := _sheet()
	var below: float = (paper.body.global_transform * paper.box).position.y
	var middle := paper.body.global_transform * paper.box.get_center()
	var plate := _plate(Vector3(0.5, 0.004, 0.5), Vector3(middle.x, below - 0.0025, middle.z))
	await t._frames(2)
	for size: Array in [["a lighter", 0.042, 0.017, 0.1, 0.010], ["a bigger flame", 0.1, 0.05, 1.0, 0.02]]:
		var flame := _flame(Vector3(middle.x, below - 0.0045 - float(size[4]), middle.z))
		flame.tall = size[1]
		flame.wide = size[2]
		flame.power = size[3]
		Fire.light(flame)
		_burn(20.0)
		check("%s under the steel that a page lies on leaves the page cold" % size[0], not _burns(paper.body) and (_skin(paper.body) == null or _hottest(paper.body) < 1.0))
		Fire.put_out(flame)
	plate.queue_free()
	blaze.clear()
	paper.tidy()
	var coat := t._holdable("moving coat green", "front-hall") as Cloth
	if coat == null:
		return
	await t._frames(2)
	blaze._look()
	var there: Vector3 = coat.where()
	var way := Vector3.ZERO
	for to: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var hit: Dictionary = blaze._look_along(there + to * 0.6, there - to * 0.15, [] as Array[RID])
		if not hit.is_empty() and hit.collider == coat.soft:
			way = hit.normal if absf(hit.normal.y) < 0.5 else to
			way = Vector3(way.x, 0.0, way.z).normalized()
			there = hit.position
			break
	check("a side of the coat to stand at", way != Vector3.ZERO)
	var fire := _flame(there + way * 0.16 + Vector3.DOWN * 0.1)
	fire.tall = 0.3
	fire.wide = 0.15
	fire.power = 10.0
	plate = _plate(Vector3(1.6, 1.6, 0.004), there + way * 0.05)
	plate.look_at(plate.global_position + way)
	await t._frames(2)
	Fire.light(fire)
	_burn(10.0)
	check("a coat right behind a sheet of steel stays cold", not _burns(coat.soft) and (_skin(coat.soft) == null or _hottest(coat.soft) < 1.0))
	plate.queue_free()
	await t._frames(2)
	var open := _burn(20.0, _burns.bind(coat.soft))
	check("and without it the same fire lights the coat in %.1f s" % open, _burns(coat.soft))
	Fire.put_out(fire)
	t.app.house.tidy()
	await t._frames(3)


# Water on what is put back, on what burns away, and on lighter fluid that nobody has lit.
func _loose_ends() -> void:
	_anew()
	WaterDrain.reset_ledger()
	var paper := _sheet()
	await t._frames(2)
	var middle := paper.body.global_transform * paper.box.get_center()
	blaze.now = 500.0
	var took := Fire.wet(middle, Vector3.UP, 0.2, 0.05, paper.body)
	blaze.mend(paper.body)
	_burn(0.5)
	check("mended for the next show, a wet page is still wet (%.4f of %.4f L)" % [WaterDrain.soaked_litres, took], took > 0.003 and WaterDrain.soaked_litres > took * 0.9)
	blaze.clear()
	WaterDrain.reset_ledger()
	# One corner is wet, and the fire begins at the other.
	var box := paper.body.global_transform * paper.box
	took = Fire.wet(box.position + Vector3(0.03, box.size.y, 0.03), Vector3.UP, 0.02, 0.002, paper.body)
	var flame := _flame(Vector3(box.end.x - 0.02, box.position.y - 0.02, box.end.z - 0.02))
	Fire.light(flame)
	_burn(20.0, _burns.bind(paper.body))
	Fire.put_out(flame)
	var lasts := _burn(90.0, func() -> bool: return paper.body.process_mode == Node.PROCESS_MODE_DISABLED)
	_burn(1.0)
	var gone: Dictionary = WaterDrain.summary(t.get_tree())
	check("a page with a wet corner burns up in %.0f s, and the water it held went with the smoke (%.5f of %.5f L)" % [lasts, gone.evaporated_litres, took],
			paper.body.process_mode == Node.PROCESS_MODE_DISABLED and took > 0.0 and absf(gone.soaked_litres) < 1e-7 and absf(gone.evaporated_litres - took) < 1e-6)
	t.app.house.tidy()
	await t._frames(3)
	var trail := FluidTrail.for_house(t.app.house, t.app)
	var on_floor: Dictionary = blaze._look_along(Vector3(2.6, 1.0, 3.6), Vector3(2.6, -0.5, 3.6), [] as Array[RID])
	trail.deposit(on_floor.position, Vector3.UP, 0.004)
	check("lighter fluid on the floor, not lit", trail.nodes.size() == 1 and Fire.waiting(trail))
	Fire.wet(on_floor.position, Vector3.UP, 0.15, 0.2, on_floor.collider)
	check("water washes it away", trail.nodes.is_empty())
	t.app.house.tidy()
	await t._frames(3)


# A hedge stops no stream, but it takes some of it, and is no fuel while it is wet.
func _through_a_hedge() -> void:
	_anew()
	WaterDrain.reset_ledger()
	var at := Vector3(2.4, 1.3, 2.6)
	var hedge := _plate(Vector3(0.6, 0.6, 0.1), at)
	hedge.collision_layer = Layers.FUEL
	hedge.set_meta("burns", "foliage")
	await t._frames(2)
	var took := Fire.wet_along(at + Vector3.BACK * 0.8, at + Vector3.FORWARD * 0.8, 0.12, 0.05)
	check("a stream through a hedge leaves some of its water there (%.4f L), all in the ledger" % took,
			took > 0.0 and took < 0.05 and absf(WaterDrain.soaked_litres - took) < 1e-7)
	var fire := _flame(at + Vector3(0.0, 0.0, 0.1))
	fire.tall = 0.2
	fire.wide = 0.1
	fire.power = 5.0
	Fire.light(fire)
	var wet := _burn(60.0, _burns.bind(hedge))
	blaze.drop(_skin(hedge))
	var dry := _burn(60.0, _burns.bind(hedge))
	check("wet it catches after %.1f s, dry after %.1f s" % [wet, dry], _burns(hedge) and dry < 10.0 and wet > dry * 1.3)
	Fire.put_out(fire)
	blaze.clear()
	hedge.queue_free()
	await t._frames(2)


# What a script makes while one plays burns as what it is: a tissue, a cover and not the record in it.
func _made_by_scripts() -> void:
	_anew()
	var box: Node = t._behaviour("tissue_box")
	if box:
		var tissue: Carried = box.pull_tissue()
		tissue.body.freeze = true
		tissue.body.global_transform = Transform3D(Basis.IDENTITY, Vector3(2.4, 1.3, 2.6))
		await t._frames(2)
		var flame := _flame(tissue.body.global_position + Vector3(0.0, -0.1, 0.0))
		Fire.light(flame)
		var caught := _burn(10.0, _burns.bind(tissue.body))
		Fire.put_out(flame)
		var lasts := _burn(60.0, func() -> bool: return tissue.broken)
		check("a tissue out of its box catches in %.1f s and is gone %.0f s later" % [caught, lasts], caught < 10.0 and tissue.broken)
		t.app.house.tidy()
		await t._frames(3)
	var player: Node = t._behaviour("record_player")
	if player == null or player.album.is_empty() or player.discs.is_empty():
		return
	var album: Dictionary = player.album
	check("an album's cover is paper and a record is plastic", Fuel.name_on(album.body) == "paper" and Fuel.name_on(player.discs[0].body) == "plastic")
	var inside: Dictionary = album.pockets[0].item
	album.carried.burn_up()
	await t._frames(2)
	check("when the cover has burnt, the sleeve in it drops out and nothing holds its edge", inside.pocket == null and not inside.body.freeze and not player._edge.enabled)
	for burns: Dictionary in [inside, album]:   # and with a hand that has the sleeve half out
		t.app.house.tidy()
		await t._frames(3)
		t.left.global_position = inside.body.global_position
		t.squeezing[t.left] = true
		t.app.grabber.take(t.left, inside.slider)
		await t._frames(2)
		check("a hand has the sleeve by its edge", inside.slider.holder == t.left and player.held[t.left].kind == "slide")
		burns.carried.burn_up()
		await t._frames(2)
		check("the %s burns, and the hand has %s" % [burns.kind, "nothing" if burns == inside else "the sleeve"], inside.pocket == null and inside.slider.holder == null
				and (not player.held.has(t.left) if is_same(burns, inside) else inside.carried.holder == t.left))
		t.squeezing[t.left] = false
		await t._frames(2)
	t.app.house.tidy()
	await t._frames(3)
	t.squeezing[t.left] = true   # and with a hand on the cover's edge, about to pull one out
	t.app.grabber.take(t.left, player._edge)
	var about: Dictionary = player.held[t.left].choice
	about.carried.burn_up()
	check("a sleeve burns, and the hand on the cover's edge has nothing to pull out any more", about.pocket == null and player.held[t.left].choice == null)
	album.carried.burn_up()
	check("the cover burns too, and the hand is empty", not player.held.has(t.left) and not t.app.grabber.holding.has(t.left))
	t.squeezing[t.left] = false
	await t._frames(2)
	t.app.house.tidy()
	await t._frames(3)
	check("Tidy puts the sleeve back in a whole cover", is_same(inside.pocket, album.pockets[0]) and album.body.visible and not album.carried.broken and player._edge.enabled)


func _hottest(body: Node) -> float:
	var hot := 0.0
	for cell in _skin(body).cells.values():
		hot = maxf(hot, cell.hot)
	return hot


func _black(body: Node) -> float:
	var most := 0.0
	for cell in _skin(body).cells.values():
		most = maxf(most, cell.char)
	return most


# A fire just inside the front door and a page just outside: through the open doorway it lights the page,
# and through the shut door it does not.
func _shut_door() -> void:
	var door: Door = null
	for h in t.get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Door and t._in_room(h.part, "front-hall") and "front" in String(h.part.name):
			door = h
	check("the front door", door != null)
	if door == null:
		return
	var paper := _sheet()
	paper.body.global_transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(5.64, 0.8, 5.75))
	await t._frames(2)
	var fire := Fire.Flame.new()
	fire.at = Vector3(5.64, 0.2, 4.95)
	fire.tall = 1.2
	fire.wide = 0.5
	fire.power = 120.0
	fire.sears = 0.0
	Fire.light(fire)
	_burn(20.0, _burns.bind(paper.body))
	check("through the shut front door the page on the porch stays cool", not _burns(paper.body) and (_skin(paper.body) == null or _hottest(paper.body) < 30.0))
	door.set_angle(deg_to_rad(85.0))
	await t._frames(2)
	var open := _burn(30.0, _burns.bind(paper.body))
	check("and through the open doorway the glow lights it in %.1f s" % open, _burns(paper.body))
	Fire.put_out(fire)
	blaze.clear()
	paper.tidy()
	t.app.house.tidy()
	await t._frames(2)
