# Does every wheel, and every loose thing, stand on the ground that you see? The town draws its street 7 millimetres over
# the solid land, its pavement 12 and some slabs 16, so what stands on the land alone is that deep in them.
# `--only NAME,NAME` runs some parts. In a window, `--views DIR` with a private folder saves pictures at tyre height.
# --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/on_ground.gd
extends "res://tests/town/drive/hands.gd"

const NEAR := 1.0        # millimetres
const PATCH := 2.1       # a patch or a painted line lies so thick on the asphalt, and no wheel climbs it
const SHADES := ["464457", "211f2e"]   # parked.gd paints these round a tyre, 4 mm over its foot
const TYRE := .328       # the radius of a parked one,
const FILM_TYRE := .322  # and of the driven ones
const LANE := preload("res://town/roads.gd").LANE
const THINGS := ["malt bottle 1", "toy ball", "box small"]

var land: RefCounted
var _seen := []          # the meshes near _seen_at: [mesh, its box in the world]
var _seen_at := Vector3.INF
var _shapes := {}        # mesh -> its triangles
var _skips: Array[Node] = []   # what is no ground, however low it hangs
var _folder := ""
var _camera := Camera3D.new()


func run(the_app: Node) -> void:
	await _begin(the_app)
	land = app.terrain
	_skips = [player, app.opening, app.house.wheel_marks, app.car]
	for b: Node in app.house.behaviours:
		if b.get("sedan") != null:
			_skips.append(b.prop)
	for mesh: Node in app.get_node("Parking").find_children("*", "MeshInstance3D", true, false):
		if not "Pads" in mesh.name:
			_skips.append(mesh)
	var args := OS.get_cmdline_user_args()
	if "--views" in args:
		_folder = args[args.find("--views") + 1]
	add_child(_camera)
	var only := args[args.find("--only") + 1] if "--only" in args else ""
	for part: String in ["start", "parked", "film", "driven", "loose", "small", "shards", "rolls"]:
		if only.is_empty() or part in only.split(","):
			print("-- ", part)
			await call("_" + part)
	await _done()


# ---------- the ground you see ----------

# How high the ground is drawn under a point, and which way it faces: the highest triangle from 6 cm over it to 12 cm
# under it. (As in drive/board.gd.)
func _drawn(at: Vector3) -> Dictionary:
	if at.distance_to(_seen_at) > 4.0:
		_seen_at = at
		_seen.clear()
		for mesh: MeshInstance3D in app.find_children("*", "MeshInstance3D", true, false):
			if not mesh.mesh is ArrayMesh or not mesh.is_visible_in_tree() or _skips.any(func(n: Node) -> bool: return n == mesh or n.is_ancestor_of(mesh)):
				continue
			var box: AABB = mesh.global_transform * mesh.get_aabb()
			if box.grow(6.0).has_point(at):
				_seen.append([mesh, box.grow(.13)])
	var found := {}
	for one: Array in _seen:
		if not one[1].has_point(at):
			continue
		var mesh: MeshInstance3D = one[0]
		if not _shapes.has(mesh.mesh):
			_shapes[mesh.mesh] = _without_shades(mesh.mesh) if "Pads" in mesh.name else mesh.mesh.generate_triangle_mesh()
		if _shapes[mesh.mesh] == null:
			continue
		var into := mesh.global_transform.affine_inverse()
		var met: Dictionary = _shapes[mesh.mesh].intersect_segment(into * (at + Vector3.UP * .06), into * (at + Vector3.DOWN * .12))
		if met:
			var y: float = (mesh.global_transform * (met.position as Vector3)).y
			if found.is_empty() or y > found.y:
				found = {"y": y, "up": (mesh.global_basis * (met.normal as Vector3)).normalized(), "on": mesh}
	return found


func _without_shades(mesh: Mesh) -> TriangleMesh:
	var faces := PackedVector3Array()
	var arrays := mesh.surface_get_arrays(0)
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		if not (arrays[Mesh.ARRAY_COLOR][i] as Color).to_html(false) in SHADES:
			faces.append(arrays[Mesh.ARRAY_VERTEX][i])
	var shape := TriangleMesh.new()
	return shape if faces and shape.create_from_faces(faces) else null


# How far a wheel is over the ground you see, in millimetres. Below nought it is in it.
func _gap(hub: Vector3, radius: float) -> float:
	var ground := _drawn(hub + Vector3.DOWN * radius)
	return ((hub.y - ground.y) * absf(ground.up.y) - radius) * 1000.0 if ground else NAN


# From a step beside it, as low as the hub of a wheel.
func _picture(title: String, foot: Vector3, out: Vector3) -> void:
	if _folder.is_empty():
		return
	var before := get_viewport().get_camera_3d()
	_camera.look_at_from_position(foot + out * 1.4 + Vector3.UP * .3, foot + Vector3.UP * .12)
	_camera.make_current()
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(_folder.path_join(title + ".jpg"), .92)
	before.make_current()


func _told(gaps: Array) -> String:
	return ", ".join(gaps.map(func(gap: float) -> String: return "%.1f" % gap))


func _furthest(gaps: Array) -> float:
	return gaps.reduce(func(most: float, gap: float) -> float: return gap if absf(gap) > absf(most) or is_nan(gap) else most, 0.0)


# ---------- parked for good ----------

# In a run without a window the drawn wheels cannot be asked. Each solid one has the same middle.
func _parked() -> void:
	for lot: Node in app.get_node("Parking").get_children():
		var hubs := lot.find_children("*", "CollisionShape3D", true, false).filter(
				func(solid: Node) -> bool: return solid.shape is BoxShape3D and is_equal_approx(solid.shape.size.x, .224)).map(
				func(solid: Node) -> Vector3: return solid.global_position)
		var gaps := hubs.map(func(hub: Vector3) -> float: return _gap(hub, TYRE))
		_check(gaps.size() >= 4 and absf(_furthest(gaps)) < NEAR, "%s: the wheels are %s mm over what you see" % [lot.name, _told(gaps)])
		# The body gives way to its far copy in one step, and the bumpers go with it.
		var body: GeometryInstance3D = lot.get_node("Coachwork")
		var bright: GeometryInstance3D = lot.get_node("Brightwork")
		_check(is_equal_approx(bright.visibility_range_end, body.visibility_range_end) and bright.visibility_range_end_margin == 0.0
				and bright.visibility_range_fade_mode == body.visibility_range_fade_mode, "%s: the bumpers stay as long as the body" % lot.name)
		for i in range(0, hubs.size(), 4):   # the first two wheels are on one side of it
			await _picture("%s %d" % [lot.name, i / 4], hubs[i] + Vector3.DOWN * TYRE, (hubs[i] - hubs[i + 2]).normalized())


# ---------- the two cars of the film ----------

# Every picture with one of them in it. On the asphalt, on our drive and in the garage each wheel counts. Past the asphalt nothing
# lifts a wheel onto the flat rim of the gutter, 2 mm higher, or lets it dip into the 14 cm beyond: that is only told.
func _film() -> void:
	var film: Node3D = app.opening
	var cars: Node3D = film._drive
	film.show()
	cars.show()
	for start: int in [1045, 1297, 1454]:
		var lows := {}
		var highs := {}
		var bad := {}
		var gutter := {}
		for frame in range(start, film.CUTS[film.CUTS.bsearch(start) + 1]):
			cars.pose(film.camera, frame / film.RATE)
			for car in [cars._saloon, cars._wagon]:
				if not car.body.visible:
					continue
				var label: String = car.body.name
				for wheel: Node3D in car.wheels:
					var at := wheel.global_position
					var gap := _gap(at, FILM_TYRE)
					var street := absf(at.z - 17.0) < LANE
					if not street and at.z > 13.4:
						gutter[label] = gutter.get(label, []) + [gap]
						continue
					lows[label] = minf(lows.get(label, INF), gap)
					highs[label] = maxf(highs.get(label, -INF), gap)
					if is_nan(gap) or gap > NEAR or gap < -(PATCH if street else NEAR):
						bad[label] = bad.get(label, []) + [frame]
		for label: String in lows:
			_check(not bad.has(label), "the film from picture %d, %s: its wheels are %.1f to %.1f mm over what you see%s" % [start, label, lows[label], highs[label],
					". Off %d times in the pictures %d to %d" % [bad[label].size(), bad[label][0], bad[label][-1]] if bad.has(label) else ""])
			if gutter.has(label):
				var past: Array = gutter[label]
				print("known: %d times a wheel of it is past the asphalt, %.1f to %.1f mm over what you see, and %d of them more than 1 mm in it" % [past.size(),
						past.min(), past.max(), past.filter(func(gap: float) -> bool: return gap < -NEAR).size()])
	cars._stage(false)
	cars.hide()
	film.hide()


# ---------- the cars you drive ----------

# They stand on the solid land. Until each wheel looks for the paving under it this is told and not judged.
func _driven() -> void:
	var car: Node3D = app.car
	var was := car.global_transform
	for place: Array in [["on the street", was.origin], ["half on the pavement", Vector3(26, was.origin.y, 13.8)]]:
		car.global_position = place[1]
		var hubs: Array = car._model.wheels.map(func(wheel: Node3D) -> Vector3: return wheel.global_position)
		print("known: the red car %s, %s mm" % [place[0], _told(hubs.map(func(hub: Vector3) -> float: return _gap(hub, FILM_TYRE)))])
		for side: float in [-1.0, 1.0]:
			var foot: Vector3 = hubs.filter(func(hub: Vector3) -> bool: return (hub - car.global_position).dot(car.global_basis.x) * side > 0.0)[0]
			await _picture("red car %s %d" % [place[0], side], foot + Vector3.DOWN * FILM_TYRE, car.global_basis.x * side)
	car.global_transform = was
	for b: Node in app.house.behaviours:
		if b.get("sedan") == null:
			continue
		# These are drawn in one piece: the lowest corner of each quarter is the foot of a tyre.
		var feet := {}
		for i: int in b.prop.mesh.get_surface_count():
			for p: Vector3 in b.prop.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				var quarter := Vector2(signf(p.x), signf(p.z))
				if p.y < feet.get(quarter, Vector3.INF).y:
					feet[quarter] = p
		var gaps := []
		for foot: Vector3 in feet.values():
			var at: Vector3 = b.prop.global_transform * foot
			if absf(foot.x) > .5 and absf(foot.z) > .5:
				gaps.append((at.y - _drawn(at).get("y", NAN)) * 1000.0)
		print("known: %s at home, %s mm" % [b.prop.name, _told(gaps)])


# ---------- loose things ----------

func _loose_ones() -> Array:
	return get_tree().get_nodes_in_group(Holdable.GROUP).filter(func(h: Node) -> bool: return h is Carried and h.body and h.looks is MeshInstance3D)


func _thing(called: String) -> Carried:
	return _loose_ones().filter(func(h: Carried) -> bool: return h.looks.name == called)[0]


func _solid_at(x: float, z: float) -> Vector3:
	return Vector3(x, land.G + land.ground(x, z), z)


# Each with paving of another thickness, all level. Then our drive, which falls 1 in 23.
func _places() -> Array:
	return [["the street", _solid_at(26, 17.6)], ["the pavement", _solid_at(30, land.zs[3] - 4.75)], ["our front walk", _solid_at(5.7, 9.5)],
			["the forecourt of the shop", _solid_at(100.0, 6.4)], ["a path in the park", _path()], ["the garage floor", Vector3(14.6, 0, 2.2)],
			["our drive", Vector3(15.6, -.177, 8.0)], ["the foot of our drive", Vector3(14.2, -.3, 10.7)]]


func _paving_at(at: Vector3) -> float:   # millimetres over the solid land, or NAN
	var met: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * .04, at + Vector3.DOWN * .01, Layers.PAVING))
	return (met.position.y - at.y) * 1000.0 if met else NAN


# The thickest slabs, 16 mm, where the land under them is level for a metre.
func _path() -> Vector3:
	for x in range(-90, 120):
		for z in range(50, 72):
			var at := _solid_at(x, z)
			if [Vector2.ZERO, Vector2(.7, 0), Vector2(-.7, 0), Vector2(0, .3), Vector2(0, -.3)].all(func(by: Vector2) -> bool:
					var there := _solid_at(x + by.x, z + by.y)
					return absf(there.y - at.y) < .003 and absf(_paving_at(there) - 16.0) < .5):
				return at
	return Vector3.INF


func _put(thing: Carried, foot: Vector3) -> void:   # upright, its lowest point there
	thing.knock_free()
	thing.body.sleeping_state_changed.emit()   # the house notes that it left its room
	thing.body.global_transform = Transform3D(Basis.IDENTITY, foot + Vector3.DOWN * thing.box.position.y)
	thing.body.force_update_transform()
	thing.body.linear_velocity = Vector3.ZERO
	thing.body.angular_velocity = Vector3.ZERO


# How far the lowest corner of what you see of it is over the ground you see, in millimetres.
func _over(thing: Carried) -> float:
	return _mesh_over(thing.looks)


func _mesh_over(looks: MeshInstance3D) -> float:
	if not looks in _skips:
		_skips.append(looks)
		_seen_at = Vector3.INF
	var low := Vector3.INF
	for i in looks.mesh.get_surface_count():
		for p: Vector3 in looks.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			var at := looks.global_transform * p
			if at.y < low.y:
				low = at
	return (low.y - _drawn(low).get("y", NAN)) * 1000.0


# Let go 10 cm over the ground it falls and lies on what you see. Not at the foot of our drive: there the solid slope of the house
# app, a straight one, stands up to 16 mm over the drive that the town draws. Until that slope bends too this is told and not judged.
func _loose() -> void:
	var things := THINGS.map(_thing)
	things[0].looks.show()   # the shut fridge hides what is in it
	for place: Array in _places():
		var at: Vector3 = place[1]
		player.spawn(at + Vector3(0, 0, 1.6), 0)
		await _frames(4)
		for i in things.size():
			_put(things[i], at + Vector3((i - 1) * .5, .10, 0))
		await _frames(180)
		await get_tree().process_frame
		var gaps := things.map(_over)
		var told := "dropped on %s, a bottle, a ball and a box lie %s mm over what you see" % [place[0], _told(gaps)]
		if "foot" in place[0]:
			print("known: ", told)
		else:
			_check(absf(_furthest(gaps)) < NEAR, "%s (its paving is %.1f mm over the land)" % [told, _paving_at(at)])
		await _picture("dropped on " + place[0], at, Vector3.BACK)


# What sets its own collision mask: a marble taken out of the slingshot and one that was shot, the cap of a bottle, and the house keys,
# which look for the floor under them themselves.
func _small() -> void:
	var sling: Node = app.house.behaviours.filter(func(b: Node) -> bool: return b.get_script().resource_path.ends_with("/slingshot.gd"))[0]
	var bottle: Node = app.house.behaviours.filter(func(b: Node) -> bool: return b.get_script().resource_path.ends_with("/bottle.gd"))[0]
	var keys: Node = app.house.behaviours.filter(func(b: Node) -> bool: return b.get_script().resource_path.ends_with("/house_keys.gd"))[0]
	for place: Array in _places().slice(0, 2):
		var at: Vector3 = place[1]
		player.spawn(at + Vector3(0, 0, 1.6), 0)
		await _frames(4)
		var out: Carried = sling.spawn_marble()
		sling._release_unfired_ammo()
		var shot: Carried = sling.spawn_marble()
		sling._fire(Vector3.DOWN, 0.0)
		_put(out, at + Vector3(-.4, .10, 0))
		_put(shot, at + Vector3(.4, .10, 0))
		bottle._spawn_flying_cap(at + Vector3(0, .05, -.4))
		var cap: RigidBody3D = bottle._loose_cap
		cap.global_transform = Transform3D(Basis.IDENTITY, at + Vector3(0, .05, -.4))
		cap.linear_velocity = Vector3.ZERO
		cap.angular_velocity = Vector3.ZERO
		var ring: RigidBody3D = keys.carried.body
		var by: Vector3 = at + Vector3(0, .10, 0) - ring.global_position
		keys.carried.knock_free()
		keys._free_links()
		for part: RigidBody3D in [ring] + keys.links:
			part.global_position += by
			part.force_update_transform()
			part.linear_velocity = Vector3.ZERO
			part.angular_velocity = Vector3.ZERO
		await _frames(288)
		await get_tree().process_frame
		var meshes := [out, shot].map(func(marble: Carried) -> Node: return marble.body.find_children("*", "MeshInstance3D", false, false)[0])
		meshes.append(cap.find_children("*", "MeshInstance3D", true, false)[0])
		var gaps := meshes.map(_mesh_over)
		var bunch: Array = keys._pieces.map(_mesh_over)      # one key can lie on another, but the lowest lies on the ground
		_check(absf(_furthest(gaps)) < NEAR and absf(bunch.min()) < NEAR,
				"on %s, a marble taken out, one that was shot and a bottle cap lie %s mm over what you see, the house keys %s" % [place[0], _told(gaps), _told(bunch)])
		await _picture("small on " + place[0], at, Vector3.BACK)
		_skips.erase(meshes[-1])
		_seen_at = Vector3.INF
		cap.queue_free()
	keys.tidy()
	sling.tidy()


# The paving is there before the physics takes its first step: what lies in the yard and the street from the start stays where it
# is, also when something wakes it. And what somehow lies on the solid land, so in the paving, is not thrown out of it.
func _start() -> void:
	var lie := _loose_ones().filter(func(thing: Carried) -> bool:
		var foot := thing.body.global_transform * (thing.box.get_center() - Vector3.UP * thing.box.size.y * .5)
		return thing != app.board_ride.board.carried and thing.seat == null and thing.holder == null and absf(foot.y - land.G - land.ground(foot.x, foot.z)) < .03 and not is_nan(_paving_at(Vector3(foot.x, foot.y - .015, foot.z))))
	var were := {}
	for thing: Carried in lie:
		were[thing] = thing.body.global_position
		_check(thing.body.global_position.distance_to(thing._home.origin) < .001, "%s lies where the room put it, %.1f mm over what you see" % [thing.looks.name, _over(thing)])
		thing.knock_free()
		thing.body.sleeping = false
	var fast := {}
	for i in 72:
		await get_tree().physics_frame
		for thing: Carried in lie:
			fast[thing] = maxf(fast.get(thing, 0.0), thing.body.linear_velocity.y)
	for thing: Carried in lie:
		var went: Vector3 = thing.body.global_position - were[thing]
		_check(not thing.body.freeze and went.length() < .01 and fast[thing] < .15, "%s, woken: in a second it moves %.1f mm, %.1f of them up, at %.2f m/s" % [thing.looks.name, went.length() * 1000.0, went.y * 1000.0, fast[thing]])
	for place: Array in _places().slice(0, 5):
		var at: Vector3 = place[1]
		player.spawn(at + Vector3(0, 0, 1.6), 0)
		await _frames(4)
		var things := THINGS.map(_thing)
		for i in things.size():
			_put(things[i], at + Vector3((i - 1) * .5, 0, 0))
		var up := 0.0
		var high := 0.0
		for i in 72:
			await get_tree().physics_frame
			for thing: Carried in things:
				up = maxf(up, thing.body.linear_velocity.y)
				high = maxf(high, thing.body.global_position.y + thing.box.position.y - at.y)
		_check(up < .3 and high < .025, "put on the solid land under %s: it comes up %.1f mm at the most, at %.2f m/s" % [place[0], high * 1000.0, up])


# A piece is 4 mm thick. Under the paths of the park the drawn ground goes on, 6 mm lower, and is solid too: a piece this thin comes
# to rest on that. Until the board's paving leaves it out this is told and not judged.
func _shards() -> void:
	for place: Array in _places().slice(0, 5):
		player.spawn(place[1] + Vector3(0, 0, 1.6), 0)
		await _frames(4)
		var shards := Shards.burst(app.house, Transform3D(Basis.IDENTITY, place[1] + Vector3.UP * .1), AABB(Vector3.ONE * -.04, Vector3.ONE * .08), Color.WHITE, Vector3.ZERO)
		_skips.append(shards)
		_seen_at = Vector3.INF
		await _frames(216)
		var gaps := []
		for chip: RigidBody3D in shards.get_children():
			var solid := chip.get_child(1) as CollisionShape3D
			var box := AABB(-solid.shape.size * .5, solid.shape.size)
			var low := Vector3.INF
			for i in 8:
				var corner := solid.global_transform * box.get_endpoint(i)
				if corner.y < low.y:
					low = corner
			gaps.append((low.y - _drawn(low).get("y", NAN)) * 1000.0)
		var told := "the pieces of a glass on %s lie %s mm over what you see" % [place[0], _told(gaps)]
		if "park" in place[0]:
			print("known: ", told)
		else:
			_check(absf(_furthest(gaps)) < 2.5, told)
		_skips.erase(shards)
		shards.queue_free()


# A ball rolls over what is drawn, and does not leap at its joints.
func _rolls() -> void:
	var ball := _thing("toy ball")
	var radius: float = ball.box.size.y * .5
	for way: Array in [["along the street", _solid_at(20, 17.6), Vector3.RIGHT], ["along the pavement", _solid_at(26, land.zs[3] - 4.75), Vector3.RIGHT]]:
		player.spawn(way[1] + Vector3(0, 0, 1.6), 0)
		await _frames(4)
		_put(ball, way[1] + Vector3.UP * .02)
		await _frames(72)
		ball.body.linear_velocity = way[2] * 2.0
		ball.body.angular_velocity = Vector3.UP.cross(way[2]) * 2.0 / radius
		var from := ball.body.global_position
		var leap := 0.0
		for i in 100:
			await get_tree().physics_frame
			leap = maxf(leap, ball.body.linear_velocity.y)
		var went := ball.body.global_position - from
		_check(leap < .25 and went.dot(way[2]) > 1.0, "a ball %s: %.2f m in 1.4 s, %.2f m to the side, and leaps at %.2f m/s at the most" % [way[0], went.dot(way[2]), went.cross(way[2]).length(), leap])
