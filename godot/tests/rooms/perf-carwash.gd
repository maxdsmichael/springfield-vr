# What washing Marge's car and carrying the garden hose cost the CPU. Not a room: run it alone,
#   godot --headless --xr-mode off --path godot res://tests/test_house.tscn -- --room perf-carwash
# It prints PERF lines (milliseconds per call, on this computer), so a change to lib/car_wash.gd or
# behaviours/garden_hose.gd can be measured before and after. It also checks that the wash still
# does what it did: the sprayed spot comes clean, paint beside it stays dirty, and every texel the
# paint shader reads round the spot was washed.
extends RefCounted

const CarWash := preload("res://lib/car_wash.gd")
const TICK := 1.0 / 72.0
const FULL := 2.0   # the hose's flow with the tap open all the way and the trigger in


func run(t: Node) -> void:
	var car: Node = t._behaviour("marges_car (marges car)")
	var hose: Node = t._behaviour("garden_hose (garden hose)")
	t.check("the garage has Marge's car and the garden hose", car != null and hose != null)
	if car == null or hose == null:
		return
	await t._frames(2)
	var wash: Node = car.wash
	var space: PhysicsDirectSpaceState3D = car.prop.get_world_3d().direct_space_state

	# Mask building is part of loading the house (on a worker thread, beside the rest of it).
	wash._masks_ready()
	var body_coat = wash._coats[car.prop]
	var copy = CarWash.Coat.new()
	copy.mesh = body_coat.mesh
	copy.rest = body_coat.rest
	copy.lower = body_coat.lower
	copy.cells = body_coat.cells
	var faces: PackedVector3Array = copy.mesh.mesh.get_faces()
	var start := Time.get_ticks_usec()
	CarWash._build_surface_mask(copy, faces)
	_say("mask_build", (Time.get_ticks_usec() - start) / 1000.0, 0.0)
	# On the PC a drawn body has taken the light one's place since then. It has nearly the same outside.
	var off := absi(copy.surface_total - body_coat.surface_total)
	t.check("the mask built again matches the one built at load (%d and %d cells of paint)" % [copy.surface_total, body_coat.surface_total],
			(off == 0 or Stuff.on() and off < body_coat.surface_total * .04) and copy.surface_total > 1000)

	# Paint comes from the vertex colours. Glass must be on a separate
	# surface so the opaque paint pass never draws over a window.
	var looked := 0
	var see_through := 0
	var panes := 0
	for coat in wash._coats.values():
		var mi: MeshInstance3D = coat.mesh
		if Stuff.on():      # the drawn body: one colour for each surface, and some of them are plain metal or rubber
			var skins := 0
			for s in mi.mesh.get_surface_count():
				var worn := mi.get_surface_override_material(s) as ShaderMaterial
				panes += int(worn != null and worn.shader == Stuff.version(CarWash.GLASS_PAINT))
				if worn != null and worn.shader == Stuff.version(CarWash.PAINT):
					skins += 1
					looked += 1
					see_through += int((worn.get_shader_parameter("colour") as Color).a < 1.0)
			t.check("%s has a washable paint surface" % mi.name, skins > 0)
			continue
		for s in mi.mesh.get_surface_count():
			var paint := mi.get_surface_override_material(s) as ShaderMaterial
			if mi.mesh.surface_get_name(s) == "car_glass":
				t.check("%s uses the glass shader for its window" % mi.name, paint != null and paint.shader == CarWash.GLASS_PAINT)
				panes += 1
				continue
			t.check("%s has a washable paint surface" % mi.name, paint != null and paint.shader == CarWash.PAINT)
			if paint == null or paint.shader != CarWash.PAINT:
				continue
			var data := mi.mesh.surface_get_arrays(s)
			var colours: PackedColorArray = data[Mesh.ARRAY_COLOR]
			t.check("%s has a swatch at every vertex" % mi.name, colours.size() == data[Mesh.ARRAY_VERTEX].size())
			for colour in colours:
				looked += 1
				if colour.a < 1.0:
					see_through += 1
	t.check("the body, four doors and liftgate have glass", panes == 6)
	t.check("the car's paint is opaque (%d of %d points see-through)" % [see_through, looked], looked > 0 and see_through == 0)

	# The side of the body behind the rear door, square on, at full pressure.
	wash.reset()
	var side := _hit(space, car.prop.to_global(Vector3(1.6, 0.72, 1.6)), car.prop.to_global(Vector3(0.3, 0.72, 1.6)))
	t.check("a ray finds the washable side of the car", side.get("collider") != null and side.collider.has_meta(&"car_wash"))
	if side.is_empty():
		return
	_time_spray(wash, "spray_side", side.collider, side.position, side.normal, Vector3.ZERO)
	t.check("the sprayed side comes clean", wash.remaining_at(side.collider, side.position) < 0.01)
	t.check("and the paint half a metre along stays dirty", wash.remaining_at(side.collider, side.position + car.prop.global_basis.z * 0.5) > 0.99)
	_check_reads(t, wash, side.collider, side.position, "side")

	# The hood, from waist height beside the fender: the grazing jet stretches the brush.
	wash.reset()
	var from: Vector3 = car.prop.to_global(Vector3(1.38, 1.03, -1.55))
	var aim: Vector3 = car.prop.to_global(Vector3(0.30, 0.87, -1.55))
	var hood := _hit(space, from, from + (aim - from) * 3.0)
	var lid: Hinge = car.prop.find_child("moving car hood", false, false).find_children("*", "Hinge", false, false)[0]
	t.check("a ray finds the washable hood", hood.get("collider") == lid.body and hood.collider.has_meta(&"car_wash") and hood.normal.y > 0.48)
	if not hood.is_empty():
		_time_spray(wash, "spray_hood", hood.collider, hood.position, hood.normal, (aim - from).normalized())
		t.check("the sprayed hood comes clean", wash.remaining_at(hood.collider, hood.position) < 0.01)
		_check_reads(t, wash, hood.collider, hood.position, "hood")
		var mark := lid.part.to_local(hood.position)
		lid.set_angle(lid.high)
		await t._frames(4)
		var raised := lid.part.to_global(mark)
		t.check("the washed spot moves with the hood", raised.distance_to(hood.position) > .25 and wash.remaining_at(lid.body, raised) < .01)
		lid.tidy()
	var tint := 0.0
	wash.reset()
	for i in 6:
		tint = maxf(tint, wash.spray(side.collider, side.position, side.normal, FULL, TICK))
	t.check("spraying dirty paint muddies the runoff (%.2f)" % tint, tint > 0.5)

	# The whole tick of a hose aimed at the car's side from two metres: jet, wash and the Water.
	wash.reset()
	var body: RigidBody3D = hose.nozzle.body
	var was_frozen := body.freeze
	body.freeze = true
	var muzzle_at: Vector3 = side.position + side.normal * 2.0 + Vector3.UP * 0.2
	_aim(hose, muzzle_at, (side.position - muzzle_at).normalized())
	_time_jet(hose, "jet_at_car")
	# Into open air high over the garage: nothing stops the stream for its whole flight.
	_aim(hose, car.prop.to_global(Vector3(0.0, 30.0, 0.0)), (car.prop.global_basis * Vector3(0.0, 0.3, -1.0)).normalized())
	_time_jet(hose, "jet_open_air")
	hose._stop_water()

	# Carrying the nozzle round the front of the car: the hose pays out, routes and hangs each tick.
	var path: Array[Vector3] = [hose.nozzle._home.origin, car.prop.to_global(Vector3(-1.5, 1.0, -0.5)),
			car.prop.to_global(Vector3(-1.5, 1.0, -3.0)), car.prop.to_global(Vector3(1.5, 1.0, -3.0)), car.prop.to_global(Vector3(1.5, 1.0, 0.5))]
	var times := PackedFloat64Array()
	for leg in path.size() - 1:
		var steps := ceili(path[leg].distance_to(path[leg + 1]) / 0.02)   # walking pace: 2 cm a tick
		for i in steps:
			body.global_position = path[leg].lerp(path[leg + 1], float(i + 1) / steps)
			start = Time.get_ticks_usec()
			hose._update_hose()
			times.append((Time.get_ticks_usec() - start) / 1000.0)
	_say_all("hose_carry", times)
	t.check("the hose paid out round the car (%.1f m)" % hose.paid, hose.paid > 3.0)
	times.clear()
	for i in 72:
		start = Time.get_ticks_usec()
		hose._update_hose()
		times.append((Time.get_ticks_usec() - start) / 1000.0)
	_say_all("hose_idle", times)

	hose.tidy()
	body.freeze = was_frozen
	wash.reset()


func _hit(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, Layers.HAND_WORLD | Layers.HINGED))


func _aim(hose: Node, muzzle: Vector3, way: Vector3) -> void:
	var turn := Basis(Quaternion((hose._tip as Vector3).normalized(), way))
	hose.nozzle.body.global_transform = Transform3D(turn, muzzle - turn * hose._mouth)


# A second of spraying one spot, a tick at a time; then the reading that has to see all of it.
func _time_spray(wash: Node, label: String, collider: Object, at: Vector3, normal: Vector3, jet: Vector3) -> void:
	var times := PackedFloat64Array()
	for i in 72:
		var start := Time.get_ticks_usec()
		wash.spray(collider, at, normal, FULL, TICK, jet)
		times.append((Time.get_ticks_usec() - start) / 1000.0)
	var start := Time.get_ticks_usec()
	wash.remaining_at(collider, at)
	times[times.size() - 1] += (Time.get_ticks_usec() - start) / 1000.0
	_say_all(label, times)


func _time_jet(hose: Node, label: String) -> void:
	var times := PackedFloat64Array()
	for i in 72:
		var start := Time.get_ticks_usec()
		hose._spray(FULL, null)
		times.append((Time.get_ticks_usec() - start) / 1000.0)
	_say_all(label, times)


# The paint shader reads, at each point of a panel, the eight mask cells round it (two slices, each
# filtered across x and z). Round the middle of a washed spot all of those must have come clean.
func _check_reads(t: Node, wash: Node, collider: Object, at: Vector3, label: String) -> void:
	var coat = wash._bodies[collider]
	var centre: Vector3 = wash._grid_point(coat, at)
	var faces: PackedVector3Array = coat.mesh.mesh.get_faces()
	var to_world: Transform3D = coat.mesh.global_transform * coat.rest.affine_inverse()
	var read := 0
	var dirty := 0
	var missing := 0
	for f in range(0, faces.size(), 3):
		var a: Vector3 = (coat.rest * faces[f] - coat.lower) * CarWash.DENSITY
		var b: Vector3 = (coat.rest * faces[f + 1] - coat.lower) * CarWash.DENSITY
		var c: Vector3 = (coat.rest * faces[f + 2] - coat.lower) * CarWash.DENSITY
		var near := 3.5   # cells: well inside the brush's flat core
		if Geometry3D.get_closest_point_to_segment(centre, a, b).distance_to(centre) > 12.0 and Geometry3D.get_closest_point_to_segment(centre, b, c).distance_to(centre) > 12.0 and (a + b + c).distance_to(centre * 3.0) > 36.0:
			continue
		var divs := clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.3), 1, 400)
		for iu in divs + 1:
			for iv in divs + 1 - iu:
				var s: Vector3 = a * maxf(0.0, 1.0 - float(iu + iv) / divs) + b * (float(iu) / divs) + c * (float(iv) / divs)
				if s.distance_to(centre) > near:
					continue
				var low := Vector3i(s.floor())
				for corner in 8:
					var cell := low + Vector3i(corner & 1, (corner >> 1) & 1, (corner >> 2) & 1)
					read += 1
					if not wash._in_shell(coat, coat.flat_index(cell.x, cell.y, cell.z)):
						missing += 1
					elif wash.remaining_at(collider, to_world * (coat.lower + Vector3(cell) / CarWash.DENSITY)) > 0.01:
						dirty += 1
	t.check("every mask cell the paint reads round the washed %s spot is painted (%d of %d missing) and came clean (%d dirty)" % [label, missing, read, dirty],
			read > 0 and missing == 0 and dirty == 0)


func _say_all(label: String, times: PackedFloat64Array) -> void:
	var total := 0.0
	var worst := 0.0
	for ms in times:
		total += ms
		worst = maxf(worst, ms)
	_say(label, total / maxi(times.size(), 1), worst)


func _say(label: String, avg_ms: float, worst_ms: float) -> void:
	print("PERF carwash %s avg_ms=%.3f worst_ms=%.3f" % [label, avg_ms, worst_ms])
