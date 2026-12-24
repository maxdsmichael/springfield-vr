# Exercise the same patch with footsteps, a swept edge and an air stream.
extends RefCounted

const Leaves := preload("res://lib/autumn_leaves.gd")


func run(t: Node) -> void:
	var w: Node = t.app.weather
	var leaves: Leaves = w.leaves
	var mode: String = w.mode
	var season: String = w.season
	var camera := Camera3D.new()
	t.add_child(camera)
	camera.make_current()
	camera.position = Vector3(.73, 1.32, 9.90)
	w.configure("clear", "summer")
	leaves.tidy()
	await t._frames(4)
	t.check("the leaf field is asleep all summer", not leaves.visible and not leaves.is_processing()
			and leaves._timer.is_stopped() and leaves.count_near(Vector3(1, -.34, 10), 4.0) == 0)
	w.configure("clear", "autumn")
	leaves._timer.stop()
	leaves.tidy()
	var start := leaves.amount
	t.check("five real tree crowns change colour without colouring the hedges",
			leaves._trees.size() == 5 and leaves.art._ranges.size() + leaves.art._paints.size() == 15)
	_canopies(t, t.app.house)
	var view: RoomView = t.app.house.view
	var batches := leaves.find_children("*", "MultiMeshInstance3D", false, false)
	var shared := 0
	for draw in batches:
		var n: int = draw.get_meta("room_view", -1)
		if n in view._groups["room front-porch"] and n in view._groups["room back-yard"]:
			shared += 1
	t.check("either yard draws the same five batches", shared == 5)
	t.check("both yards have a scatter and leaves to spare in the crown",
			start > 1400 and start < leaves._leaves.size() and _accounted(leaves))
	var grass := Vector3(3.7, -.34, 9.3)
	var ramp := Vector3(13.5, -.165, 7.73)
	t.check("the drive slopes gently toward the sidewalk", is_equal_approx(leaves.ground.height(ramp), -.165)
			and absf(leaves.ground.normal(ramp).z - .044) < .001 and is_equal_approx(leaves.ground.height(grass), -.34))
	t.check("leaves stop at porch, indoor walls, shrubs, sandbox and trunk",
			leaves.ground.height(Vector3(5.6, 0, 6.3)) == Leaves.Ground.OUT
			and leaves.ground.height(Vector3(3.5, 0, 3.0)) == Leaves.Ground.OUT
			and leaves.ground.height(Vector3(5.1, 0, -11.2)) == Leaves.Ground.OUT
			and leaves.ground.height(Vector3(-.53, 0, 7.64)) == Leaves.Ground.OUT
			and leaves.ground.slide(Vector3(9.55, -.34, 10.1), Vector3.RIGHT * 2).x < 9.91)
	var trunk := Vector3(-.53, -.34, 7.64)
	var corner := trunk + Vector3(.22, 0, .22)
	var brush := leaves.ground.slide(trunk + Vector3(-.42, 0, .195), Vector3.RIGHT * .74)
	t.check("leaves round the trunk without hitting square corners", leaves.ground.height(corner) != Leaves.Ground.OUT
			and brush.x > trunk.x and brush.z > trunk.z + .23)
	t.check("the rounded end of a shrub is open beside its base", leaves.ground.height(Vector3(4.26, -.34, 6.94)) != Leaves.Ground.OUT
			and leaves.ground.height(Vector3(3.96, -.34, 6.64)) == Leaves.Ground.OUT)
	t.check("only the mailbox post and the birdbath foot block ground strokes",
			leaves.ground.height(Vector3(6.68, -.34, 11.5)) == Leaves.Ground.OUT
			and leaves.ground.height(Vector3(6.76, -.34, 11.5)) != Leaves.Ground.OUT
			and leaves.ground.height(Vector3(8.45, -.34, 9.03)) == Leaves.Ground.OUT
			and leaves.ground.height(Vector3(8.65, -.34, 9.03)) != Leaves.Ground.OUT)
	var place := trunk + Vector3(.92, 0, 1.42)
	t.check("the west tree drops leaves beside the path", leaves.count_near(place, .54) > 8)
	t.check("an overhead stroke and a teleport move nothing", leaves.sweep(place + Vector3.UP, place + Vector3(1, 1, 0), .3) == 0
			and leaves.sweep(place, place + Vector3.RIGHT * 4.5, .3) == 0)
	var before := leaves.count_near(place, .37)
	var moved := 0
	for j in 4:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, j * PI / 2)
		for i in 24:
			var p := place - dir * (1.12 - i * .032)
			moved += leaves.sweep(p, p + dir * .032, .36)
	var heap := leaves.count_near(place, .37)
	t.check("four strokes gather a pile (%d to %d), preserving every leaf" % [before, heap],
			moved > 0 and heap > before and leaves.amount == start and _accounted(leaves))
	t.check("the dry rustle is a 3D recording at the stroke", leaves._takes.size() == 6
			and leaves._voices[0].stream != null and leaves._voices[0].global_position.distance_to(place) < 1.4)
	w.configure("rain", "autumn")
	t.check("rain preserves the pile", leaves.count_near(place, .37) == heap)
	for i in 55:
		leaves._pulse()
	t.check("rain damps the leaves", leaves._damp > .95)
	w.configure("snow", "winter")
	t.check("winter stops movement, sound and interaction", not leaves.visible and not leaves.is_processing()
			and not leaves._voices[0].playing and leaves.blow(place, Vector3.RIGHT, 2.0, 1.0, .014) == 0)
	w.configure("clear", "autumn")
	leaves._timer.stop()
	t.check("the pile survives a visit to another season", leaves.count_near(place, .37) == heap)
	leaves._until_drop = 100
	leaves._until_gust = 100
	for i in 220:
		leaves._pulse()
	t.check("the leaves dry out", leaves._damp == 0.0)
	var total := leaves.amount
	var nozzle := place + Vector3(0, .15, .74)
	t.check("a stream from inside a trunk cannot move the scatter",
			leaves.blow(trunk + Vector3.UP * .06, Vector3.BACK, 4.0, 1.0, .014) == 0)
	var hits := 0
	for i in 24:
		hits += leaves.blow(nozzle, Vector3(0, -.16, -1), 2.75, .9, 1.0 / 72.0)
		leaves._process(1.0 / 72.0)
	t.check("a bounded air stream scatters the pile without losing leaves",
			hits > 0 and leaves.flying.size() <= Leaves.AIR_LIMIT and leaves.count_near(place, .37) < heap
			and leaves.amount == total and _accounted(leaves))
	var bounded := not leaves.flying.is_empty()
	for tree in leaves._trees:
		bounded = bounded and tree.reach.has_volume() and tree.batch.custom_aabb == tree.reach
	for leaf in leaves.flying:
		bounded = bounded and leaf.tree.reach.has_point(leaf.point)
	t.check("each batch has fixed bounds, and they hold its flying leaves", bounded)
	for i in 320:
		if not leaves.is_processing():
			break
		leaves._process(.04)
	t.check("the last leaf down puts the frame update to sleep",
			leaves.flying.is_empty() and not leaves.is_processing() and _accounted(leaves))
	leaves.tidy()
	leaves._step_at(place - Vector3.RIGHT * 3.0)
	leaves._step_at(place - Vector3.RIGHT * .28)
	t.check("no kick across a teleport", leaves.flying.is_empty())
	leaves._step_at(place)
	t.check("walking through the scatter kicks a few leaves", not leaves.flying.is_empty() and leaves.flying.size() <= 6)
	# Through main.gd's tidy(), as the menu's Tidy the room and the benchmark's levels do: that is the path a
	# player takes, and the leaves must be on it, not only reachable by calling leaves.tidy() directly.
	t.app.tidy()
	t.check("Tidy the room returns the same patch to the same walk", leaves.count_near(place, .37) == before
			and leaves.amount == start and _accounted(leaves) and leaves._moved.is_empty())
	var tree := leaves._trees[0]
	var released := leaves._shed(tree)
	t.check("a falling leaf starts inside its crown", released and tree.crown.has_point(leaves.flying[0].point)
			and leaves.amount == start + 1 and _accounted(leaves))
	leaves.tidy()
	t.check("tidying returns falling leaves to their branches", leaves.amount == start
			and _accounted(leaves) and leaves._spare_bins.size() + leaves._bins.size() == leaves._leaves.size())
	_fire(t, leaves, place, start)
	_heaps(t, leaves, place, start)
	_can(t, leaves, place, start)
	_beside_a_fence(t, leaves, start)
	w.configure("clear", "summer")
	w.configure(mode, season)
	camera.queue_free()
	t.app.head.make_current()


# Lets what burns burn on, as fast as it goes. Nothing else in the house moves.
func _burn(leaves: Leaves, seconds: float, until := Callable()) -> float:
	var gone := 0.0
	while gone < seconds and not (until.is_valid() and until.call()):
		Fire.blaze._physics_process(1.0 / 72.0)
		if leaves.fires.is_processing():
			leaves.fires._process(1.0 / 72.0)
		gone += 1.0 / 72.0
	return gone


# The names of what burns. Not the furnace, behind its door.
func _burning() -> PackedStringArray:
	var names := PackedStringArray()
	for f in Fire.blaze.flames:
		if f.shut:
			continue
		var on: Object = f.cell.skin.body if f.cell else f.feed
		var its := String(on.get_meta(&"prop").name if on and on.has_meta(&"prop") else on.name if on is Node else "leaves")
		if not names.has(its):
			names.append(its)
	return names


func _crackles(leaves: Leaves) -> bool:
	return leaves.fires._voices.any(func(v: Object) -> bool: return v.player.playing)


# So many leaves lie in a heap at a place now, or in a row east and west of it, taken from round about.
func _heap(leaves: Leaves, at: Vector3, count: int, wide: float, long := 0.0) -> void:
	var keys := leaves._bins.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a * Leaves.CELL).distance_squared_to(Vector2(at.x, at.z)) < Vector2(b * Leaves.CELL).distance_squared_to(Vector2(at.x, at.z)))
	var some: Array[Leaves.Leaf] = []
	for key: Vector2i in keys:
		some.append_array(leaves._bins[key])
		if some.size() >= count:
			break
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for leaf in some.slice(0, count):
		var p := at + Vector3(dice.randf_range(-1.0, 1.0) * maxf(wide, long), 0.0, dice.randf_range(-wide, wide)) * .5
		p.y = leaves.ground.height(p)
		if p.y == Leaves.Ground.OUT:
			p = at
		leaves._lift(leaf)
		leaves._settle(leaf, p)


# A flame as big as a lighter's, held at the foot of a heap.
func _touch(at: Vector3) -> Fire.Flame:
	var f := Fire.Flame.new()
	f.at = at
	f.tall = 0.042
	f.wide = 0.017
	f.power = 0.1
	f.sears = 0.0
	Fire.light(f)
	return f


func _fire(t: Node, leaves: Leaves, place: Vector3, start: int) -> void:
	var fire := leaves.fires
	var lighter: Node = t._behaviour("grill_lighter", "back-yard")
	var bottle: Node = t._behaviour("lighter_fluid", "back-yard")
	var leaf := leaves.nearest(place, .5)
	if not leaf or not lighter or not bottle:
		t.check("the patch, the patio lighter and the bottle are available", false)
		return
	t.app.weather.runoff.stopped = -1000000   # the shower further up has dried
	var p := leaf.point
	var top := p + Vector3.UP * Leaves._depth(leaf.layer)
	var home: Transform3D = lighter.prop.global_transform
	lighter.prop.global_position += top + Vector3.UP * .01 - lighter.tip_world()
	lighter.set_lit(true)
	var took := _burn(leaves, 12.0, func() -> bool: return fire.burnt > 0)
	lighter.set_lit(false)
	lighter.prop.global_transform = home
	print("  the lighter has burnt a leaf after %.1f s" % took)
	t.check("an actual lighter starts a weak crackling fire", fire.burnt > 0 and took < 9.0 and _crackles(leaves)
			and fire._ash.visible_instance_count == fire.burnt and leaves.amount == start - fire.burnt and _accounted(leaves))
	for i in 72:
		Fire.blaze._physics_process(1.0 / 72.0)
		Fire.blaze.view._process(1.0 / 72.0)
	t.check("and it smokes", not Fire.blaze.view.puffs_near(p, 1.0).is_empty())
	t.check("water douses leaf fire through the shared fire system", Fire.douse(t.get_tree(), p, .4, .05) > 0 and fire._piles(false).burning == 0)
	_burn(leaves, 3.0)
	t.check("and it is quiet then, and asleep", not _crackles(leaves) and not fire.is_processing())
	leaves.tidy()
	t.check("tidying brings the burnt leaf back", fire.burnt == 0 and leaves.amount == start and _accounted(leaves))
	# One leaf by itself is ash before the next one is hot.
	var lone := Vector2i.MAX
	for key: Vector2i in leaves._bins:
		if leaves._bins[key].size() == 1 and leaves._bins.has(key + Vector2i.RIGHT) and leaves._bins[key + Vector2i.RIGHT].size() < 4:
			lone = key
			break
	leaves.fires.ignite(leaves._bins[lone][0].point)
	_burn(leaves, 12.0)
	t.check("a leaf by itself is ash in a few seconds and lights nothing (%d burnt)" % fire.burnt, fire.burnt == 1 and fire._piles(false).burning == 0)
	leaves.tidy()
	# Fluid.
	fire.ignite(p)
	_burn(leaves, 2.0)
	var pile: Object = fire._pile_of(leaves.nearest(p, .2))
	var dry: float = pile.flame.power if pile.flame else 0.0
	leaves.tidy()
	var exclude: Array[RID] = []
	bottle._land({"position": top, "normal": Vector3.UP}, .025, null, exclude, null)
	fire.ignite(top)
	_burn(leaves, 2.0)
	pile = fire._pile_of(leaves.nearest(p, .2))
	t.check("fluid on the lawn gives a stronger burn (%.1f kW, dry %.1f)" % [pile.flame.power if pile.flame else 0.0, dry], dry > 0.0 and pile.flame and pile.flame.power > dry * 1.8)
	leaves.tidy()


# Leaves raked together: they burn from one square to the next until all are gone. Damp or wet they do not
# catch from the same flame, and raking a fire carries it along.
func _heaps(t: Node, leaves: Leaves, place: Vector3, start: int) -> void:
	var fire := leaves.fires
	_heap(leaves, place, 160, .7)
	var heap := leaves.count_near(place, .5)
	var flame := _touch(place + Vector3(.0, Leaves._depth(leaves.nearest(place, .3).layer) + .01, .0))
	var catches := _burn(leaves, 10.0, func() -> bool: return fire._piles(false).burning > 0)
	Fire.put_out(flame)
	var tall := 0.0
	var most := 0
	for i in 60:
		_burn(leaves, 2.0)
		most = maxi(most, fire._piles(false).burning)
		for one in Fire.blaze.flames:
			tall = maxf(tall, one.rises)
		if fire._piles(false).burning == 0:
			break
	var left := leaves.count_near(place, .5)
	print("  a heap of %d leaves catches in %.1f s, burns in %d squares at once, %.2f m high, and leaves %d" % [heap, catches, most, tall, left])
	t.check("a heap burns from square to square until it is ash (%d of %d left)" % [left, heap], catches < 5.0 and most >= 6 and left < heap * .1 and _accounted(leaves))
	leaves.tidy()
	for wet: String in ["damp from the rain", "hosed"]:
		_heap(leaves, place, 160, .7)
		var top := place + Vector3(.0, Leaves._depth(leaves.nearest(place, .3).layer), .0)
		var ground: Dictionary = leaves.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, place + Vector3.DOWN * .3, Layers.HAND_WORLD))
		var before := WaterDrain.soaked_litres
		if wet == "hosed":
			Fire.wet(top, Vector3.UP, .4, .5, ground.collider, ground.shape)
			t.check("the hosed leaves hold a film of it (%.3f L)" % (WaterDrain.soaked_litres - before), WaterDrain.soaked_litres > before + .05)
		else:
			leaves._damp = 1.0
		flame = _touch(top + Vector3.UP * .01)
		_burn(leaves, catches * 3.0)
		Fire.put_out(flame)
		t.check("a heap %s does not catch in three times that" % wet, fire._piles(false).burning == 0 and fire.burnt == 0)
		leaves._damp = 0.0
		leaves.tidy()
		Fire.blaze.clear()
		t.check("and its water is wiped up", absf(WaterDrain.soaked_litres - before) < .00001)
	# A row of them with a wet stretch in the middle: the fire ends there.
	_heap(leaves, place, 400, .5, 2.8)
	var half := func(side: float) -> int:
		return leaves._bins.values().reduce(func(sum: int, some: Array) -> int: return sum + some.filter(func(l: Leaves.Leaf) -> bool:
			return absf(l.point.z - place.z) < .3 and absf(l.point.x - place.x - side * .9) < .5).size(), 0)
	var west: int = half.call(-1.0)
	var east: int = half.call(1.0)
	var under: Dictionary = leaves.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(place + Vector3.UP, place + Vector3.DOWN * .3, Layers.HAND_WORLD))
	Fire.wet(place + Vector3.UP * .05, Vector3.UP, .34, .6, under.collider, under.shape)
	flame = _touch(place + Vector3(-1.2, Leaves._depth(leaves.nearest(place + Vector3.LEFT * 1.2, .3).layer) + .01, .0))
	_burn(leaves, 8.0, func() -> bool: return fire._piles(false).burning > 0)
	Fire.put_out(flame)
	var took := _burn(leaves, 180.0, func() -> bool: return fire._piles(false).burning == 0)
	print("  a row burns for %.0f s: %d of %d left west of the wet stretch, %d of %d east of it" % [took, half.call(-1.0), west, half.call(1.0), east])
	t.check("a wet stretch in a row of leaves stops the fire", half.call(-1.0) < west * .15 and half.call(1.0) > east * .95)
	leaves.tidy()
	Fire.blaze.clear()
	# Raked away to a clear patch while it burns.
	_heap(leaves, place, 160, .5)
	fire.ignite(place + Vector3.UP * Leaves._depth(leaves.nearest(place, .3).layer))
	_burn(leaves, 5.0)
	for i in 30:
		var from := place + Vector3(-.4 + i * .06, .0, .0)
		leaves.sweep(from, from + Vector3.RIGHT * .06, .3)
	var far := 0
	for pile in fire._piles(false).cells.values():
		if pile.flame and pile.place.x > place.x + .8:
			far += 1
	t.check("raking a fire carries it along (%d squares alight beyond)" % far, far > 0 and _accounted(leaves))
	leaves.tidy()
	Fire.blaze.clear()
	t.check("tidying puts all of it out (%s)" % ", ".join(_burning()), _burning().is_empty() and leaves.amount == start and _accounted(leaves))


func _can(t: Node, leaves: Leaves, place: Vector3, start: int) -> void:
	var fire := leaves.fires
	var bottle: Node = t._behaviour("lighter_fluid", "back-yard")
	var leaf := leaves.nearest(place, .5)
	var p := leaf.point
	var exclude: Array[RID] = []
	if not t.app.house.has_node("garage"):
		return
	t.check("the garage metal can accepts leaves", leaves.can != null)
	if not leaves.can:
		return
	var can_home := leaves.can.global_transform
	leaves.can.global_transform = Transform3D(Basis(Vector3.RIGHT, PI/2), p + Vector3(0,.185,-.56))
	leaves._scoop()
	t.check("a sideways rim gathers leaves without deleting any", not leaves.contents.is_empty()
			and leaves.amount == start and _accounted(leaves))
	leaves.can.global_transform = Transform3D(Basis.IDENTITY, p + Vector3.RIGHT)
	var rim := leaves.can.to_global(Vector3.UP * .56)
	var board := StaticBody3D.new()
	var wall := leaves.can.global_basis.x
	var low := leaves.can.to_global(Vector3.UP * .1)
	t.check("fire gets at the leaves in the can from inside, and not through its wall or a board on top of it",
			fire.struck(leaves.can, low + wall * .19, -wall) != null and fire.struck(leaves.can, low + wall * .2, wall) == null
			and fire.struck(board, rim, Vector3.UP) == null)
	board.free()
	t.check("water on the inside of the can wets the leaves in it, and on the outside it does not",
			fire.within(low + wall * .16, .1, leaves.can).size() == 1 and fire.within(low + wall * .23, .1, leaves.can).is_empty())
	var tray := RigidBody3D.new()
	var lying: Vector3 = leaves._leaves.filter(func(l: Leaves.Leaf) -> bool: return not l.stored and l.point.distance_to(rim) > 1.5)[0].point
	t.check("a tray laid over leaves on the grass keeps fire and water off them", fire.lies_at(lying) != null and fire.lies_at(lying, tray) == null
			and not fire.within(lying, .1, null).is_empty() and fire.within(lying, .1, tray).is_empty())
	tray.free()
	var side := leaves.can.global_position + Vector3.UP * .11
	var grazed := leaves._brush_can(side + Vector3.RIGHT * .21, side + Vector3(.16, 0, .08))
	t.check("a leaf brushes past the steel wall without going through it",
			grazed.x > side.x + .19 and grazed.z > side.z + .07)
	t.check("a falling leaf fits through the open top but misses past the rim",
			leaves._enter_can(rim + Vector3.UP * .05, rim - Vector3.UP * .06)
			and not leaves._enter_can(rim + Vector3(.27,.05,0), rim + Vector3(.27,-.06,0)))
	var hit: Dictionary = bottle._meet(null, rim + Vector3.UP * .2, leaves.can.global_position, exclude, null)
	t.check("the pour lands inside the can before it reaches the lawn", not hit.is_empty() and hit.position.is_equal_approx(leaves.can_surface()))
	if not hit.is_empty():
		bottle._land(hit, .02, null, exclude, null)
		fire.ignite(hit.position)
		_burn(leaves, 1.0)
		leaves.can.global_position += Vector3.RIGHT * .32
		_burn(leaves, .3)
		var bed: Object = fire._piles(true).cells.get(Vector3i.ZERO)
		t.check("the burning bed, ash and sound travel with the can", bed and bed.flame and bed.flame.spot.distance_to(leaves.can_surface()) < .01
				and fire._voices.any(func(v: Object) -> bool: return v.player.playing and v.player.global_position.distance_to(leaves.can_surface()) < .01)
				and fire._can_ash.visible)
		t.check("what lies on the lawn round the can does not burn", fire._alight().all(func(s: Object) -> bool: return s.in_can or s.burning == 0))
		var took := _burn(leaves, 90.0, func() -> bool: return leaves.contents.is_empty())
		_burn(leaves, 3.0)
		print("  the can has burnt out after %.0f s" % took)
		t.check("only ash remains and the last crackle stops", leaves.contents.is_empty() and not fire.is_processing()
				and not _crackles(leaves) and fire.burnt + leaves.amount == start and _accounted(leaves))
	leaves.tidy()
	t.app.weather.runoff.stopped = -1000000   # the showers further up have dried
	leaves.can.global_transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), p + Vector3(0,.185,-.56))
	leaves._scoop()
	Fire.blaze.heat_at(leaves.can, -1, leaves.can.to_global(Vector3(.185, .3, 0)), -leaves.can.global_basis.x.normalized(), 130.0, 1.0, .1)
	var on_side: Object = fire._piles(true).cells.get(Vector3i.ZERO)
	t.check("a jet into the can on its side lights the leaves in it", on_side != null and on_side.flame != null)
	Fire.blaze.clear()
	leaves.tidy()
	leaves.can.global_transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), p + Vector3(0,.185,-.56))
	leaves._scoop()
	leaves.can.global_transform = Transform3D(Basis(Vector3.RIGHT, PI), p + Vector3.UP * .94)
	leaves._scoop()
	t.check("tipping the can returns its leaves to flight", not leaves.flying.is_empty()
			and leaves.amount == start and _accounted(leaves))
	leaves.can.global_transform = can_home
	leaves.tidy()
	Fire.blaze.clear()
	t.check("tidying removes ash, fluid and fire and restores the whole scatter", fire.burnt == 0
			and not fire._can_ash.visible and leaf.fuel == 0 and leaves.amount == start and _accounted(leaves))


# A heap against the back fence lights the boards, and they burn on without it. Three leaves do not.
func _beside_a_fence(t: Node, leaves: Leaves, start: int) -> void:
	t.app.weather.runoff.stopped = -1000000   # the showers further up have dried
	var at := Vector3(8.5, .0, -17.36)   # between the hedges, where it is bare
	while leaves.ground.height(at) == Leaves.Ground.OUT and at.z < -16.6:
		at.z += .02
	at.y = leaves.ground.height(at)
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, .25, 0), at + Vector3(0, .25, -.8), Layers.HAND_WORLD | Layers.FUEL)
	var fence: Dictionary = leaves.get_world_3d().direct_space_state.intersect_ray(ray)
	t.check("a fence stands behind the leaves", not fence.is_empty())
	if fence.is_empty():
		return
	print("  the heap lies %.2f m from %s" % [at.z - fence.position.z, fence.collider.get_meta("prop").name if fence.collider.has_meta("prop") else fence.collider.name])
	for count: int in [3, 150]:
		_heap(leaves, at, count, .2 if count == 3 else .7)
		leaves.fires.ignite(at + Vector3.UP * Leaves._depth(leaves.nearest(at, .3).layer))
		var alight := func() -> bool:
			var skin: Object = Fire.blaze.skins.get(fence.collider.get_instance_id())
			return skin != null and skin.burning > 0
		var took := _burn(leaves, 45.0, alight)
		if count == 3:
			t.check("three leaves only scorch it", not alight.call())
		else:
			print("  a heap lights it after %.1f s" % took)
			t.check("a heap lights it", alight.call())
			_burn(leaves, 40.0)
			Fire.blaze.drop(leaves.fires._piles(false))
			var skin: Object = Fire.blaze.skins.get(fence.collider.get_instance_id())
			var before: int = skin.burning
			_burn(leaves, 10.0)
			print("  the fence burns in %d places, 10 s later %d" % [before, skin.burning])
			t.check("it burns on without them", skin.burning > 0)
		leaves.tidy()
		Fire.blaze.clear()
	t.check("and all is as it was", leaves.amount == start and _accounted(leaves) and leaves.fires.burnt == 0)


func _canopies(t: Node, house: House) -> void:
	for room in ["front-porch", "back-yard"]:
		var yard := house.get_node(room)
		var batch := yard.get_node("StaticBatch") as MeshInstance3D
		var plants := 0
		var vertices := 0
		for part: MeshInstance3D in yard.find_children("*", "MeshInstance3D", true, false):
			if not part.get_meta("pc_canopy", false):
				continue
			plants += 1
			for i in part.mesh.get_surface_count():
				vertices += part.mesh.surface_get_array_len(i)
		if not Settings.pc_detail:
			t.check(room + " keeps the original garden on standalone", plants == 0 and house.crown_materials.is_empty())
			continue
		var surfaces: Array = batch.mesh.get_meta("crowns", [])
		t.check(room + " has one wind surface for trees and shrubs", surfaces.size() == 1 and plants > 3)
		if surfaces.size() != 1:
			continue
		var index: int = surfaces[0][0]
		var swatches := 0
		var trees_only := true
		for span: Array in surfaces[0][1]:
			trees_only = trees_only and yard.has_node(span[0] + " trunk")
			swatches += span[3]
		t.check(room + " batches every new leaf and keeps the hedges green in autumn",
				batch.get_surface_override_material(index) in house.crown_materials
				and batch.mesh.surface_get_array_len(index) == vertices and vertices > swatches
				and trees_only and swatches > 0)


func _accounted(leaves: Leaves) -> bool:
	var seen := {}
	for key: Vector2i in leaves._bins:
		var pile: Array = leaves._bins[key]
		for i in pile.size():
			var leaf: Leaves.Leaf = pile[i]
			if seen.has(leaf) or leaf.layer != i or Leaves._key(leaf.point) != key:
				return false
			if absf(leaf.point.y - leaves.ground.height(leaf.point)) > .001:
				return false
			seen[leaf] = true
	for leaf in leaves.flying:
		if seen.has(leaf):
			return false
		seen[leaf] = true
	for leaf in leaves.contents:
		if seen.has(leaf) or not leaf.stored or leaf.spent:
			return false
		seen[leaf] = true
	return seen.size() == leaves.amount
