# Does every wheel stand on the ground that you see? The town draws its street 7 millimetres over the solid land, its
# pavement 12 and some slabs 16, so what stands on the land alone is that deep in them.
# `--only NAME,NAME` runs some parts. In a window, `--views DIR` with a private folder saves pictures at tyre height.
# --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/on_ground.gd
extends "res://tests/town/drive/hands.gd"

const NEAR := 1.0        # millimetres
const PATCH := 2.1       # a patch or a painted line lies so thick on the asphalt, and no wheel climbs it
const SHADES := ["464457", "211f2e"]   # parked.gd paints these round a tyre, 4 mm over its foot
const TYRE := .328       # the radius of a parked one,
const FILM_TYRE := .322  # and of the driven ones
const LANE := preload("res://town/roads.gd").LANE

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
	for part: String in ["parked", "film", "driven"]:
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
		for i in range(0, hubs.size(), 4):   # the first two wheels are on one side of it
			await _picture("%s %d" % [lot.name, i / 4], hubs[i] + Vector3.DOWN * TYRE, (hubs[i] - hubs[i + 2]).normalized())


# ---------- the two cars of the film ----------

# Every picture with one of them in it. On the asphalt, on our drive and in the garage each wheel counts. The gutters are 14 cm deep,
# and a wheel goes over them without dipping in: that is only told.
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
						gutter[label] = gutter.get(label, 0) + 1
						continue
					lows[label] = minf(lows.get(label, INF), gap)
					highs[label] = maxf(highs.get(label, -INF), gap)
					if is_nan(gap) or gap > NEAR or gap < -(PATCH if street else NEAR):
						bad[label] = bad.get(label, []) + [frame]
		for label: String in lows:
			_check(not bad.has(label), "the film from picture %d, %s: its wheels are %.1f to %.1f mm over what you see%s" % [start, label, lows[label], highs[label],
					". Off %d times in the pictures %d to %d" % [bad[label].size(), bad[label][0], bad[label][-1]] if bad.has(label) else ""])
			if gutter.has(label):
				print("known: %d times a wheel of it is over a gutter or past it" % gutter[label])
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
