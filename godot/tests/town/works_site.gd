# --headless --xr-mode off --script res://tests/town/works_site.gd
# Street data, collision and valley surface only. No town boot.
extends SceneTree

const Site := preload("res://town/works/site.gd")
var errors := 0
var checks := 0

class Plan extends Node3D:
	var lots: Array
	var terrain: RefCounted
	var landscape := {"painted":[]}


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(message)


func _initialize() -> void:
	_run.call_deferred()


# Test the vertices sent to the renderer, independently of the level survey.
func _check_floor_clearance(survey: Plan, shape: RefCounted, lots: Dictionary) -> void:
	var rim = load("res://town/valley/valley.gd").new()
	survey.add_child(rim)
	rim.add_child(rim._body)
	rim._town = survey
	rim._g = survey.terrain.G
	rim.shape = shape
	rim._plan()
	var samples := PackedVector3Array()
	for i in rim._columns.size():
		var column = rim._columns[i]
		if column.way == Vector2.UP and Site.YARD.has_point(column.edge + Vector2.UP):
			rim._measure(i)
			samples.append_array(column.points)
	for id: String in Site.ROOMS:
		var high := -INF
		for p in samples:
			if lots[id].rect.has_point(Vector2(p.x, p.z)):
				high = maxf(p.y, high)
		_check(is_finite(high) and high < rim._g - .025, "landscape stays under the floor of " + id)


# Build an actual ribbon of offices. Both daytime paint and powered panes
# have to fit between the centres of the uprights that hide their edges.
func _check_window_bays(survey: Plan, lot: Dictionary) -> void:
	var lights = load("res://town/lights/windows.gd").new()
	survey.add_child(lights)
	lights.setup()
	lights.lot(lot)
	var front = load("res://town/fronts/station.gd").new()
	var shell = front.Solids.new()
	front._grid(shell, shell, lights, -12., 12., 6.4, 8.7, 12, PackedFloat32Array())
	for layer in [lights._lining, lights._batch]:
		var count := 0
		var widest := 0.
		for i in range(0, layer._points.size(), 4):
			var a: Vector3 = layer._points[i]
			var b: Vector3 = layer._points[i + 1]
			if a.z < -.65 and b.z < -.65 and b.x > a.x:
				count += 1
				widest = maxf(widest, b.x - a.x)
		_check(count > 0 and widest < 1.99, "adjacent office walls never share a strip, width %.3f" % widest)


func _run() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/house.json")).town
	Site.place(plan)
	var lots := {}
	for lot: Dictionary in plan.lots:
		var r: Array = lot.rect
		lot.rect = Rect2(r[0],r[1],r[2],r[3])
		for key: String in ["entry", "outlet", "grate"]:
			var a: Array = lot[key]
			lot[key] = Vector3(a[0],a[1],a[2])
		lots[lot.id] = lot
	_check(lots.size() == plan.lots.size(), "unique addresses")
	_check(lots.plant.entry.is_equal_approx(Site.ENTRY) and lots.plant.street == plan.roads.zs[0], "7G faces Summit")
	for id: String in Site.ROOMS:
		var box: Array = plan.layout.rooms[id]
		var rect: Rect2 = lots[id].rect
		_check(Vector2(box[0][0],box[0][2]).is_equal_approx(rect.position) and
				Vector2(box[1][0],box[1][2]).is_equal_approx(rect.end), "indoor and street bounds agree at " + id)
		_check(plan.layout.shifts[id][2] == Site.SHIFT.z, "room mesh placement " + id)
		for window: Dictionary in plan.layout.windows:
			if window.room == id:
				for corner: Array in window.box:
					_check(rect.grow(.065).has_point(Vector2(corner[0],corner[2])), "window travels with " + id)
	var door: Array = plan.layout.portals.filter(func(p: Dictionary) -> bool: return "plant" in p.rooms)[0].box
	_check(is_equal_approx(door[0][2], lots["plant-office"].entry.z) and is_equal_approx(door[1][2], lots.plant.rect.position.y),
			"both doors meet at the same portal")
	var land = load("res://town/terrain/terrain.gd").new()
	land.build(plan.roads, plan.lots)
	var drains = load("res://town/runoff/drains.gd").of(land, plan.lots)
	var survey := Plan.new()
	survey.lots = plan.lots
	survey.terrain = land
	root.add_child(survey)
	var gutters = load("res://tests/town/drains.gd").new()
	_check(gutters._downhill(drains) == 0, "no uphill reaches")
	_check(gutters._inlets(survey, drains) == 0, "drainage at the new and old sites")
	_check(gutters._crossings(survey, drains) == 0, "lowered crossing at the gate")
	gutters.free()
	var steepest := 0.0
	for x in range(62,304):
		steepest = maxf(steepest, absf(land.along_avenue(0,x+1)-land.along_avenue(0,x)))
	for i in [5,6]:
		for z in range(-154,17):
			steepest = maxf(steepest, absf(land.along_street(i,z+1)-land.along_street(i,z)))
	_check(steepest < .09, "grade of the approaches %.4f" % steepest)
	for id: String in Site.ROOMS:
		var pipe: Dictionary = drains.spouts[plan.lots.find(lots[id])]
		_check(pipe.has("cell") and is_equal_approx(pipe.at.y, Site.ROAD - land.KERB), "roof drains into north gutter " + id)
	var off := 0.
	var uphill := []
	for lot: Dictionary in plan.lots:
		var r: Rect2 = lot.rect
		for p: Vector2 in [r.position,r.end,Vector2(r.position.x,r.end.y),Vector2(r.end.x,r.position.y)]:
			off = maxf(off, absf(land.height(p.x, p.y) - lot.pad))
		if lot.id != "home" and land.ground(lot.grate.x, lot.grate.z) > lot.pad + .02:
			uphill.append(lot.id)
	_check(off < .04, "all buildings have level footing, worst %.3f" % off)
	_check(uphill.is_empty(), "downhill runoff from every lot " + str(uphill))
	var shape = load("res://town/valley/shape.gd").new(land)
	for rect: Rect2 in [Site.YARD, Site.CAMPUS]:
		var peak := 0.
		for i in 17:
			for j in 17:
				var pos := rect.position + rect.size * Vector2(i,j)/16.
				peak = maxf(peak, absf(shape.height(pos)))
		_check(peak < .001, "campus at grade %.4f" % peak)
	_check_floor_clearance(survey, shape, lots)
	_check_window_bays(survey, lots.plant)
	_check(shape.shore(Vector2(345,173)).x < -8., "river still runs under the bridge")
	var road = load("res://town/roads.gd").new()
	root.add_child(road)
	road.add_child(road._solid)
	road._works_apron(plan.lots)
	land.lift_children(road._solid)
	road._perimeter()
	var grounds = load("res://town/grounds/grounds.gd").new()
	root.add_child(grounds)
	grounds._solid = StaticBody3D.new()
	grounds.add_child(grounds._solid)
	grounds._solid.position = Site.SHIFT + Vector3.UP*Site.ENTRY.y
	grounds._mesh = grounds.Batch.new()
	grounds._glass = grounds.Batch.new()
	grounds._works(lots.plant.outlet.x)
	var cars := load("res://town/parked/parked.gd").new() as Node3D
	survey.add_child(cars)
	cars.setup(survey, plan.roads, [lots.plant])
	var row := cars.get_node("plant parked cars/East row")
	var near: MeshInstance3D = row.get_node("Coachwork")
	var far: MeshInstance3D = row.get_node("Far coachwork")
	var parked := near.global_transform * near.mesh.get_aabb()
	_check(parked.position.x > 202. and parked.end.x < 209.4, "employee parking clears the drive and fence")
	_check(is_equal_approx(near.visibility_range_end,far.visibility_range_begin)
			and near.visibility_range_end < parked.get_center().distance_to(Site.ENTRY + Vector3.BACK*8.),
			"distant cars at the gate with a single change to close detail")
	await physics_frame
	await physics_frame
	var space: PhysicsDirectSpaceState3D = road.get_world_3d().direct_space_state
	for x in [176.,177.,178.]:
		var from := Vector3(x,.6,Site.ROAD-5)
		var through := PhysicsRayQueryParameters3D.create(from, Vector3(x,.6,Site.ENTRY.z))
		_check(space.intersect_ray(through).is_empty(), "street to gate to entrance is clear")
	for x in [197.5, 201.]:
		var lane := PhysicsRayQueryParameters3D.create(Vector3(x,.2,Site.ROAD-5), Vector3(x,.2,-216.))
		_check(space.intersect_ray(lane).is_empty(), "clear drive between the office and the employee cars")
	for at: Vector3 in [Site.ENTRY+Vector3.BACK*6, Site.ENTRY, lots["plant-office"].entry]:
		var floor_ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.25, at+Vector3.DOWN*.25)
		var hit := space.intersect_ray(floor_ray)
		_check(not hit.is_empty() and absf(hit.position.y-at.y) < .001, "solid ground at " + str(at))
	for x in [141., 157., 177., 214.]:
		var edge := PhysicsRayQueryParameters3D.create(Vector3(x,1.,-159.), Vector3(x,1.,-230.))
		_check(not space.intersect_ray(edge).is_empty(), "sealed outer boundary")
	var valley = load("res://tests/town/valley.gd").new()
	survey.add_child(valley)
	_check(await valley._walls(survey) == 0, "fence seals the full perimeter")
	print("WORKS SITE checks=",checks," failures=",errors)
	survey.free()
	road.free()
	grounds.free()
	quit(1 if errors else 0)
