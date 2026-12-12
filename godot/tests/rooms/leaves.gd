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
	camera.position = Vector3(2.4, 1.32, 12.94)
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
	var view: RoomView = t.app.house.view
	var batches := leaves.find_children("*", "MultiMeshInstance3D", false, false)
	var shared := 0
	for draw in batches:
		var n: int = draw.get_meta("room_view", -1)
		if n in view._groups["room front-porch"] and n in view._groups["room back-yard"]:
			shared += 1
	t.check("either yard draws the same five batches", shared == 5)
	t.check("both yards have a scatter and leaves to spare in the crown",
			start > 1000 and start < leaves._leaves.size() and _accounted(leaves))
	var grass := Vector3(3.7, -.34, 9.3)
	var ramp := Vector3(13.5, -.17, 7.48)
	t.check("the drive slopes toward the sidewalk", is_equal_approx(leaves.ground.height(ramp), -.17)
			and leaves.ground.normal(ramp).z > .07 and is_equal_approx(leaves.ground.height(grass), -.34))
	t.check("leaves stop at porch, indoor walls, shrubs, sandbox and trunk",
			leaves.ground.height(Vector3(5.6, 0, 6.3)) == Leaves.Ground.OUT
			and leaves.ground.height(Vector3(3.5, 0, 3.0)) == Leaves.Ground.OUT
			and leaves.ground.height(Vector3(5.1, 0, -11.2)) == Leaves.Ground.OUT
			and leaves.ground.height(Vector3(1.14, 0, 10.68)) == Leaves.Ground.OUT
			and leaves.ground.slide(Vector3(9.55, -.34, 10.1), Vector3.RIGHT * 2).x < 9.91)
	var place := Vector3(2.06, -.33, 12.10)
	t.check("the west tree drops leaves on the walk", leaves.count_near(place, .54) > 8)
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
			leaves.blow(Vector3(1.14, -.28, 10.68), Vector3.BACK, 4.0, 1.0, .014) == 0)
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
	w.configure("clear", "summer")
	w.configure(mode, season)
	camera.queue_free()
	t.app.head.make_current()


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
	return seen.size() == leaves.amount
