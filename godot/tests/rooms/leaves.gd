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
	_fire_and_can(t, leaves, place, start)
	w.configure("clear", "summer")
	w.configure(mode, season)
	camera.queue_free()
	t.app.head.make_current()


func _fire_and_can(t: Node, leaves: Leaves, place: Vector3, start: int) -> void:
	var fire := leaves.fires
	var lighter: Node = t._behaviour("grill_lighter", "back-yard")
	var bottle: Node = t._behaviour("lighter_fluid", "back-yard")
	var leaf := leaves.nearest(place, .5)
	if not leaf or not lighter or not bottle:
		t.check("the patch, the patio lighter and the bottle are available", false)
		return
	var p := leaf.point
	var home: Transform3D = lighter.prop.global_transform
	lighter.prop.global_position += p - lighter.tip_world()
	lighter.set_lit(true)
	fire.probe()
	lighter.set_lit(false)
	lighter.prop.global_transform = home
	fire._process(.1)
	var dry := fire.beds[fire.LIMIT - 1]
	t.check("an actual lighter starts a weak crackling fire and a smoke plume", fire.burnt == 1
			and dry.going and dry.hot == 0 and dry.voice.playing and fire._smoke.visible_instance_count > 0
			and fire._ash.visible_instance_count == 1 and leaves.amount == start - 1 and _accounted(leaves))
	t.check("water douses leaf fire through the shared fire system", Fire.douse(t.get_tree(), p, .21, .08) > 0 and not dry.voice.playing)
	leaves.tidy()
	var exclude: Array[RID] = []
	bottle._land({"position": p, "normal": Vector3.UP}, .025, null, exclude, null)
	fire.ignite(p)
	fire._process(.125)
	t.check("fluid on the lawn gives a stronger burn", dry.hot > 1 and dry.voice.volume_db > -6)
	leaves.tidy()
	if not t.app.house.has_node("garage"):
		return
	t.check("the garage metal can accepts leaves", leaves.can != null)
	if not leaves.can:
		return
	t.check("its lid keeps leaves out", leaves.can_shut()
			and not leaves._enter_can(leaves.can.to_global(Vector3.UP * .61), leaves.can.to_global(Vector3.UP * .5)))
	for lid: Carried in (Holdable.of(leaves.can) as Carried).riders.duplicate():
		lid._leave_seat()
	var can_home := leaves.can.global_transform
	leaves.can.global_transform = Transform3D(Basis(Vector3.RIGHT, PI/2), p + Vector3(0,.185,-.56))
	leaves._scoop()
	t.check("a sideways rim gathers leaves without deleting any", not leaves.contents.is_empty()
			and leaves.amount == start and _accounted(leaves))
	leaves.can.global_transform = Transform3D(Basis.IDENTITY, p + Vector3.RIGHT)
	var rim := leaves.can.to_global(Vector3.UP * .56)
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
		leaves.can.global_position += Vector3.RIGHT * .32
		fire._process(.08)
		t.check("the burning bed, ash and sound travel with the can", dry.in_can and dry.hot > .1
				and dry.voice.global_position.distance_to(leaves.can_surface()) < .01 and fire._can_ash.visible)
		for i in 520:
			fire._process(.12)
		t.check("only ash remains and the last crackle stops", leaves.contents.is_empty() and not fire.is_processing()
				and not dry.voice.playing and fire.burnt + leaves.amount == start and _accounted(leaves))
	leaves.tidy()
	leaves.can.global_transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), p + Vector3(0,.185,-.56))
	leaves._scoop()
	leaves.can.global_transform = Transform3D(Basis(Vector3.RIGHT, PI), p + Vector3.UP * .94)
	leaves._scoop()
	t.check("tipping the can returns its leaves to flight", not leaves.flying.is_empty()
			and leaves.amount == start and _accounted(leaves))
	leaves.can.global_transform = can_home
	leaves.tidy()
	t.check("tidying removes ash, fluid and fire and restores the whole scatter", fire.burnt == 0
			and not fire._can_ash.visible and leaf.fuel == 0 and leaves.amount == start and _accounted(leaves))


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
