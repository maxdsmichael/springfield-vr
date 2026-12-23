extends Node
## The right creatures for the season, the hour and the weather, a bounded number of them, none inside
## a building, and nothing running when nobody is out.

const MOST := {butterflies = 400, bees = 400, motes = 100, fireflies = 150, sparrows = 400, flocks = 40, smoke = 200, steam = 100, petals = 1500, leaves = 2000, sprinklers = 60}
const OUTDOORS := ["butterflies", "bees", "petals", "leaves", "steam", "sprinklers"]

var _app: Node
var _life: Node
var _count := 0
var _failures := 0


func _check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failures += 1
		print("FAIL Life ", what)


func _stands(node: Node) -> Array:
	var out: Array = node.get_meta(&"places", []).duplicate()
	for child in node.get_children():
		out.append_array(_stands(child))
	return out


func _places(node: Node) -> Array:
	return _stands(node).map(func(stand: Transform3D) -> Vector3: return stand.origin)


func _make(mode: String, season: String, hour: String) -> void:
	_app.house.set_time_of_day(hour)
	_app.weather.configure(mode, season)
	for i in 8:
		await get_tree().process_frame
	# Rain soaks in and shoos them for a while. Ask as if it had been falling for long enough.
	_life.look_out()


func _out(who: String) -> bool:
	return _life._out[who].amount > 0.0


func _expect(mode: String, season: String, hour: String, here: Array, gone: Array) -> void:
	await _make(mode, season, hour)
	for who: String in here:
		_check(_out(who), "%s are out in %s, %s, at %s" % [who, season, mode, hour])
	for who: String in gone:
		_check(not _out(who), "%s are not out in %s, %s, at %s" % [who, season, mode, hour])


func _inside(at: Vector3) -> bool:
	return _app.lots.any(func(lot: Dictionary) -> bool:
		return lot.rect.grow(-.05).has_point(Vector2(at.x, at.z)) and at.y < lot.floor + lot.height)


# A branch can move when the nursery merges oak variants or a yard stretches
# a tree to fit. Check the finished canopy, including the private lawn at 742.
func _snagged(at: Vector3) -> bool:
	for grove: MeshInstance3D in _app.find_children("Plain *", "MeshInstance3D", true, false):
		var local := grove.to_local(at)
		if not grove.get_aabb().grow(.12).has_point(local):
			continue
		var leaves: PackedVector3Array = grove.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for vertex in leaves:
			if vertex.distance_squared_to(local) < .12 * .12:
				return true
	return false


func run(app: Node) -> void:
	_app = app
	_life = app.get_node("Signs of life")
	var pigeons: Node3D = app.get_node("Pigeons")
	_app.seasons.choose("clear")
	await _expect("clear", "summer", "day", ["butterflies", "bees", "motes", "sparrows", "flocks"], ["fireflies", "petals", "leaves", "steam", "sprinklers"])
	_check(pigeons._here and _life.squirrel._on and _life._dry, "pigeons, the squirrel and the washing are out on a fine day")
	await _expect("clear", "summer", "7.5", ["sprinklers", "smoke", "sparrows"], ["fireflies", "steam"])
	_check(not _life._tap.is_stopped(), "the lawns are metered while they are watered")
	var before: Dictionary = _app.grid.summary()
	_life._water()
	var after: Dictionary = _app.grid.summary()
	var used: float = before.reservoir_litres + before.block_tanks_litres - after.reservoir_litres - after.block_tanks_litres
	_check(used > 0.0 and absf(used - after.lawn_litres + before.lawn_litres) < .001, "every litre from the sprinklers is written down: %.3f" % used)
	await _expect("clear", "summer", "night", ["fireflies"], ["butterflies", "bees", "motes", "sparrows", "flocks", "sprinklers", "steam"])
	_check(_life._tap.is_stopped() and not pigeons._here and not _life.squirrel._on and not _life._dry, "all four have gone in for the night")
	await _expect("clear", "spring", "day", ["petals", "butterflies", "motes"], ["leaves", "fireflies"])
	await _expect("clear", "autumn", "day", ["leaves", "sparrows"], ["petals", "butterflies", "bees", "motes", "fireflies"])
	await _expect("snow", "winter", "day", ["smoke", "steam", "sparrows"], ["butterflies", "bees", "motes", "petals", "leaves", "fireflies", "sprinklers"])
	_check(not _life._dry, "no washing in the snow")
	_check(_life.crowd("spring", "clear", 12.0, 1.0, .6).ducks == 0.0 and _life.crowd("spring", "clear", 12.0, 1.0, .1).ducks == 1.0, "the ducks wait until the ice has melted")
	await _expect("storm", "summer", "day", [], ["butterflies", "bees", "motes", "sparrows", "flocks", "fireflies", "sprinklers"])
	_check(not pigeons._here and not _life.squirrel._on and not _life._dry, "a storm sends the pigeons, the squirrel and the washing in")

	# The storm has cleared the town: everything that could tick must stop.
	await get_tree().create_timer(7.0).timeout
	for who: String in _life._out:
		if not _out(who):
			_check(not _life._out[who].node.visible, who + " are not drawn once they have left")
			_check(_life._out[who].tween == null or not _life._out[who].tween.is_running(), who + " have stopped fading")
	_check(not _life.is_processing() and _life._tap.is_stopped() and not _life.squirrel.is_processing(), "nothing ticks in a storm")
	_check(not pigeons.is_processing(), "the pigeons do not tick at roost")

	for who: String in MOST:
		var many := _places(_life._out[who].node).size()
		_check(many > 0 and many <= MOST[who], "%d %s, at most %d" % [many, who, MOST[who]])
	var home: Dictionary = _app.lots[0]
	_check(_inside(Vector3(home.rect.get_center().x, home.floor + 1.0, home.rect.get_center().y)), "the building test finds a building")
	for who: String in OUTDOORS:
		var bad := _places(_life._out[who].node).filter(_inside)
		_check(bad.is_empty(), "%d %s inside a building, first %s" % [bad.size(), who, bad.front() if bad else "none"])
	var valley: Node = _app.get_node("Valley")
	for flock: Transform3D in _stands(_life._out.ducks.node):
		var at := flock.origin
		if flock.basis.y.length() == 0.0:
			continue    # a pond, which does not rise in a storm
		var wet := range(8).all(func(k: int) -> bool:
			var p := Vector2(at.x, at.z) + Vector2.from_angle(TAU * k / 8.0) * flock.basis.x.length()
			return valley.shape.shore(p).x < 0.0)
		_check(wet and absf(at.y - _app.terrain.G - valley.shape.WATER) < .02, "ducks at %s swim in the river" % at)
	var street := _places(_life._out.leaves.node).filter(func(at: Vector3) -> bool: return absf(at.z - 16.98) < 4.0 and at.x > -8.0 and at.x < 24.0)
	_check(not street.is_empty(), "leaves gather in the gutter outside 742 too")
	var clogged := _places(_life._out.leaves.node).filter(func(at: Vector3) -> bool:
		return _app.get_node("Roads")._plan.inlets.any(func(inlet: RefCounted) -> bool: return inlet.at.distance_to(Vector2(at.x, at.z)) < 2.5))
	_check(clogged.is_empty(), "%d leaf rows lie over a storm inlet" % clogged.size())
	for from: Transform3D in _stands(_life._out.sprinklers.node):
		for reach: Vector3 in [Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(0, 0, 1.95), Vector3(0, 0, -1.95)]:
			var at := from * reach
			var dry: bool = _inside(at) or Array(_app.terrain.xs).any(func(x: float) -> bool: return absf(at.x - x) < 5.6) \
					or Array(_app.terrain.zs).any(func(z: float) -> bool: return absf(at.z - z) < 5.6)
			_check(not dry, "a sprinkler at %s waters a wall or the pavement at %s" % [from.origin, at])
	var pond: Vector2 = _app.get_node("Parks").ways["Rose Gardens"][0] + _life.Roses.POND
	for duck: Transform3D in _stands(_life._out.ducks.node):
		var at := Vector2(duck.origin.x, duck.origin.z)
		var round_it := duck.basis.x.length()
		_check(_app.get_node("Valley").shape.shore(at).x < -round_it or at.distance_to(pond) + round_it < 2.2, "the ducks at %s swim on water, clear of the lilies" % duck.origin)
	for line: Node3D in _life.washing:
		_check(not _inside(line.global_position), "washing at %s hangs outdoors" % line.global_position)
	_check(_life._caught.size() == 4, "two kites and two balloons")
	for i in _life._caught.size():
		var toy: MeshInstance3D = _life._caught[i]
		var centre := toy.to_global(Vector3.UP * .20) if i % 2 else toy.global_position
		_check(_snagged(centre), "toy %d touches leaves at %s" % [i, centre])
	var squirrel: Node3D = _life.squirrel
	for oak: Array in squirrel._oaks:
		for spot: Vector3 in squirrel._yard(oak):
			_check(not _inside(spot), "a squirrel at %s is outdoors" % spot)

	# Chase it: up the trunk, and round to the far side.
	await _make("clear", "summer", "day")
	squirrel._move_house(app.head.global_position)
	_check(squirrel.visible, "a squirrel lives near the player")
	if squirrel.visible:
		var at := squirrel.global_position
		app.player.spawn(Vector3(at.x + 1.5, app.roads.floor + app.terrain.ground(at.x + 1.5, at.z), at.z), 0.0)
		squirrel._look.start()
		for i in 1200:
			await get_tree().process_frame
			if squirrel.state == squirrel.HIDE:
				break
		_check(squirrel.state == squirrel.HIDE and squirrel.global_position.y > squirrel.tree[0].y + 1.2, "it climbs when you come close")
	print("LIFE ", _count, " checks, ", _failures, " failures")
	get_tree().quit(1 if _failures else 0)
