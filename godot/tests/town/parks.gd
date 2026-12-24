# Can you walk through every park, and do the parks follow the hour, the power and the weather?
extends Node

const Layers := preload("res://lib/layers.gd")
const Lively := preload("res://town/parks/lively.gd")
# The ways across, as x and z in the world. The first and last points are where the streets come in.
const WALKS := {
	"market, east to west": [[-13, 56], [6, 56], [16, 56], [22, 56], [32, 56], [36.5, 52.2], [41, 51.9], [45.4, 56], [51, 56]],
	"market, from the terrace": [[6, 22], [6, 32], [3.2, 36], [6, 41], [5.3, 49], [6, 56], [5, 60.2], [2.6, 63.6], [-0.5, 66.8], [-0.5, 70], [-2, 76], [-2, 85]],
	"market, round the bandstand": [[8.4, 37.6], [21, 42.3], [30, 42.5], [37, 46.4], [41, 51.6]],
	"roses, north to south": [[-55, 103], [-55, 122], [-55, 129.8], [-52.1, 131.1], [-50.8, 134], [-52.1, 136.9], [-55, 138.2], [-55, 150], [-55, 165]],
	"roses, west to east": [[-80, 134], [-66, 134], [-59.2, 134], [-57.9, 131.1], [-55, 129.8], [-52.1, 131.1], [-50.8, 134], [-40, 134], [-30, 134]],
	"roses, past the pond": [[-46.4, 126], [-45.6, 121], [-46.6, 114], [-43.7, 107.6], [-37, 107.2], [-31.8, 113], [-33, 124], [-36, 129.5]],
	"foundry, west to east": [[226, 213], [247, 213.4], [258.8, 213], [261, 215.2], [263.2, 213], [273, 212.2], [296, 213]],
	"foundry, north to south": [[261, 181], [262.2, 201], [261.6, 210.4], [263.2, 213], [261, 215.4], [259.6, 224], [260.4, 235], [261, 245]],
	"foundry, over the rain garden": [[266, 229.2], [269, 228.8], [274, 228.4], [278, 228], [283, 227.6], [288.6, 227.1]],
}
var _bad := 0


func run(app: Node) -> void:
	var parks: Node = app.get_node("Parks")
	app.seasons.choose("clear")
	app.weather.configure("clear", "summer")
	app.house.set_time_of_day("day")
	for i in 4:
		await get_tree().physics_frame
	_walks(app)

	# What has a roof keeps the rain and the snow off.
	var cover: RefCounted = app.weather.cover
	_check(cover.under_roof(Vector3(22, app.terrain.G + 1.7, 56)) and not cover.under_roof(Vector3(27.5, app.terrain.G + 1.7, 56)), "it is dry on the bandstand, and only there")
	_check(not app.streets.shelters.is_empty(), "there are bus shelters")
	for at: Vector3 in app.streets.shelters:
		_check(cover.under_roof(at + Vector3.UP * 1.7), "the bus shelter at %s keeps the rain off" % at)

	# A lamp and its reflection go out together.
	var scene: Node = app.landscape
	var middles: Array = parks.ways.values().map(func(plan: Array) -> Vector2: return plan[0])
	var stray := []
	for at: Vector3 in parks.lanterns:
		var far := middles.map(func(middle: Vector2) -> float: return middle.distance_to(Vector2(at.x, at.z)))
		if app.lots[scene._feeds[scene._lamps.find(at)]].block != parks._blocks[far.find(far.min())]:
			stray.append(at)
	_check(stray.is_empty(), "%d park lamps are mirrored while their own block has power, but for %s" % [parks.lanterns.size(), stray])
	for at: Vector2 in [Vector2(7.3, 67.5), Vector2(-7, 40), Vector2(24, 40)]:
		_check(not app.get_node("Gardens").pads.any(func(pad: Rect2) -> bool: return pad.has_point(at)), "no concrete under the flowers at %s" % at)

	# The tavern must not show from the front door of 742. The bed between them is about 1.1 m to each side.
	var from: Vector3 = app.destinations.get("home", app.lots[0].entry)
	var to: Vector3 = app.lots[app.grid.index_of("moes")].entry
	print("  door ", from, " tavern ", to)
	var bed := Vector2(6, 36)
	var near := Geometry2D.get_closest_point_to_segment(bed, Vector2(from.x, from.z), Vector2(to.x, to.z))
	_check(near.distance_to(bed) < 1.1, "the blossom bed stands between 742 and the tavern: %.2f m off the line" % near.distance_to(bed))

	var lamps: Array[Node] = parks.get_children().filter(func(n: Node) -> bool: return n is OmniLight3D)
	var lit := func() -> int: return lamps.filter(func(n: Node) -> bool: return n.visible).size()
	_check(lamps.size() > 30 and lit.call() == 0, "%d park lamps are off by day" % lamps.size())
	_check(parks.get_node("Picnic").visible, "a fine day brings the picnic out")
	app.house.set_time_of_day("night")
	await get_tree().process_frame
	_check(lit.call() == lamps.size(), "and all on at night: %d" % lit.call())
	_check(not parks.get_node("Picnic").visible, "nobody picnics in the dark")
	var block: String = app.grid.block_of(app.nearest_site(Vector3(261, 0, 213)))
	app.grid.set_power(block, false)
	var left: int = lit.call()
	_check(left < lamps.size() and Lively.material().get_shader_parameter("lit").z == 0.0, "a power cut darkens Foundry Park: %d left" % left)
	app.grid.set_power(block, true)
	_check(lit.call() == lamps.size(), "and they come back")
	# A lamp and its reflection on the wet path hang on the same breaker.
	var land: Node = app.landscape
	var mirrored := 0
	var strays := PackedStringArray()
	for i in parks._lights.size():
		for lamp: OmniLight3D in parks._lights[i]:
			var k: int = land._lamps.find(lamp.position)
			if k >= 0:
				mirrored += 1
				if app.lots[land._feeds[k]].block != parks._blocks[i]:
					strays.append("%s by %s" % [lamp.position, app.lots[land._feeds[k]].block])
	_check(mirrored == parks.lanterns.size() and strays.is_empty(), "%d lanterns mirrored, on the wrong district: %s" % [mirrored, strays])

	# People come back when the grass has dried.
	app.house.set_time_of_day("day")
	for spell: Array in [["summer", "storm"], ["winter", "snow"]]:
		app.seasons.forecast(spell[0], spell[1])
		land.pass_time(60.0)
		app.seasons.forecast("summer", "clear")
		_check(not parks.get_node("Picnic").visible, "no picnic right after a " + spell[1])
		land.pass_time(300.0)
		land.pass_time(300.0)
		_check(parks.get_node("Picnic").visible, "the picnic is back once the town has dried after a " + spell[1])

	# The fountain and the ponds freeze by the same number that whitens the lawns.
	app.weather.configure("snow", "winter")
	for i in 900:
		await get_tree().process_frame
	var snow: Variant = Lively.material().get_shader_parameter("snow")
	_check(snow != null and snow > 0.4, "the water has frozen: snow %s" % snow)
	print("PARKS ", "ok" if _bad == 0 else "FAILED %d" % _bad)
	get_tree().quit(1 if _bad else 0)


func _edging(path: PackedVector3Array) -> void:
	var edges := preload("res://town/parks/garden.gd").sides(path, .13)
	for i in range(1, path.size()):
		var step := path[i] - path[i - 1]
		for edge in edges:
			if Vector2(step.x, step.y).dot(edge[i] - edge[i - 1]) <= 0:
				_check(false, "path edge doubles back at %s" % path[i])
				return


# A person walks each way at 20 cm steps, held clear of the ground by a kerb's height.
func _walks(app: Node) -> void:
	var space: PhysicsDirectSpaceState3D = app.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.3
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = Layers.WORLD
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = Layers.WORLD
	var all := WALKS.duplicate()
	# And everything that is laid out as a walk, down the middle and along both sides.
	for park: String in app.get_node("Parks").ways:
		var plan: Array = app.get_node("Parks").ways[park]
		for i in plan[1].size():
			if plan[1][i][0].z >= 1.5:
				_edging(plan[1][i])
			for side: float in [-1.0, 0.0, 1.0]:
				var path: PackedVector3Array = plan[1][i]
				var pieces := [[]]
				for k in path.size():
					var way := path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]
					var at := Vector2(path[k].x, path[k].y) + Vector2(-way.y, way.x).normalized() * side * maxf(path[k].z * 0.5 - 0.45, 0.0)
					# You walk round what stands in the middle of a round place.
					if plan[2].any(func(r: Vector3) -> bool: return at.distance_to(Vector2(r.x, r.y)) < r.z - 0.4):
						pieces.append([])
					else:
						pieces[-1].append([plan[0].x + at.x, plan[0].y + at.y])
				for k in pieces.size():
					if pieces[k].size() > 1:
						all["%s, walk %d %+d part %d" % [park, i, side, k]] = pieces[k]
	for name: String in all:
		var hits := {}
		var last := INF
		for i in all[name].size() - 1:
			var a := Vector2(all[name][i][0], all[name][i][1])
			var b := Vector2(all[name][i + 1][0], all[name][i + 1][1])
			for k in ceili(a.distance_to(b) / 0.2):
				var at := a.lerp(b, k / a.distance_to(b) * 0.2)
				# What the feet stand on, which is a deck at the rain garden.
				ray.from = Vector3(at.x, app.terrain.G + app.terrain.height(at.x, at.y) + 1.6, at.y)
				ray.to = ray.from + Vector3.DOWN * 3.5
				var foot := space.intersect_ray(ray)
				if foot.is_empty():      # exactly on the seam of two triangles
					ray.from += Vector3(0.013, 0, 0.011)
					ray.to += Vector3(0.013, 0, 0.011)
					foot = space.intersect_ray(ray)
				if foot.is_empty():
					hits["no floor"] = at
					continue
				if last != INF and absf(foot.position.y - last) > 0.3:
					hits["a step of %.2f" % (foot.position.y - last)] = at
				last = foot.position.y
				query.transform.origin = foot.position + Vector3.UP * (0.3 + 0.65)
				for hit in space.intersect_shape(query, 4):
					hits[str(hit.collider.get_parent().name, "/", hit.collider.name)] = at
		_check(hits.is_empty(), "%s is clear %s" % [name, hits if hits else ""])


func _check(ok: bool, what: String) -> void:
	print("  ", "ok   " if ok else "FAIL ", what)
	_bad += int(not ok)
