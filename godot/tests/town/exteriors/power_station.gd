extends SceneTree
## An isolated industrial lot. No house build, town boot or graphics device needed.

const Station := preload("res://town/exteriors/power_station.gd")
const Cooling := preload("res://town/sky/cooling.gd")
const Windows := preload("res://town/lights/windows.gd")
var _checks := 0
var _failures := 0


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("POWER STATION FAIL ", label)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# A raised lot away from the origin catches hard-coded world coordinates.
	var lot := {"id":"plant", "kind":"plant", "block":"works", "floor":1.25, "rect":Rect2(161,-201,32,30)}
	var anchor := Vector3(177,1.25,-186)
	var parent := Node3D.new()
	root.add_child(parent)
	var lights := Windows.new()
	parent.add_child(lights)
	lights.setup()
	lights.lot(lot)
	var paint := StandardMaterial3D.new()
	Station.new().build(parent, lot, paint, lights)
	lights.finish(paint)
	var yard := parent.get_node("Power station")
	_check(yard.get_child_count() == 3, "shell, nearby details and safety lamps are each batched")
	var bases := [0, 0]
	var rims := [0, 0]
	var crowns: Array[float] = [0., 0.]
	var triangles := 0
	for mesh: MeshInstance3D in yard.get_children():
		var box := mesh.mesh.get_aabb()
		var low := box.position - anchor
		var footprint := Rect2(low.x, low.z, box.size.x, box.size.z)
		_check(Station.COURT.grow(.01).encloses(footprint), mesh.name + " stays inside the industrial yard")
		var arrays := mesh.mesh.surface_get_arrays(0)
		triangles += arrays[Mesh.ARRAY_INDEX].size() / 3
		for p: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			var v := p - anchor
			for i in Station.BLOCKS.size():
				var local := (Vector2(v.x,v.z) - Station.BLOCKS[i].get_center()).abs()
				if local.x < .01 and absf(local.y - .5*Station.REACTOR.y) < .21:
					crowns[i] = maxf(crowns[i], v.y)
			for i in Station.TOWERS.size():
				var distance := Vector2(v.x,v.z).distance_to(Station.TOWERS[i])
				if v.y < 1. and absf(distance - Station.RADIUS) < .01:
					bases[i] += 1
				if absf(v.y - Station.HEIGHT) < .01 and absf(distance - Station.RIM) < .2:
					rims[i] += 1
	_check(yard.get_node("Switchyard fittings").visibility_range_end > 0., "close details drop out at a distance")
	for i in Station.BLOCKS.size():
		var block := Station.BLOCKS[i]
		_check(Station.COURT.encloses(block) and crowns[i] > 40., "arched reactor %d matches the map" % i)
		_check(not block.has_point(Vector2(0.,block.get_center().y)), "clear drive past reactor %d" % i)
	for i in Station.TOWERS.size():
		_check(bases[i] >= 32 and rims[i] >= 32, "mapped tower %d matches both its footing and rim" % i)
		var setback: float = Station.COURT.end.y - Station.TOWERS[i].y - Station.RADIUS
		_check(setback >= 45., "tower %d is well inside the service gate" % i)
		var foot := Rect2(Station.TOWERS[i], Vector2.ZERO).grow(Station.RADIUS)
		for block: Rect2 in Station.BLOCKS:
			_check(not foot.intersects(block), "tower %d clears the reactor block" % i)
	var snow: Node3D = load("res://town/weather/winter.gd").new()
	parent.add_child(snow)
	snow._tower_ice(lot)
	var caps: MultiMesh = snow.get_node("Tower rims").multimesh
	var bounds := caps.mesh.get_aabb()
	_check(caps.instance_count == 2 and bounds.end.x > Station.RIM and bounds.position.y < 0.,
			"one shared ice lip overhangs both towers")
	_check(triangles + caps.mesh.get_faces().size()/3 * caps.instance_count <= 32817,
			"even in snow the yard stays within its previous triangle count")
	snow.show_snow(.72)
	_check(snow.visible, "heavy snow shows the ice")
	snow.show_snow(0.)
	_check(not snow.visible, "thaw hides the ice")
	var steam := Cooling.new()
	parent.add_child(steam)
	steam.setup(lot)
	var puffs: MultiMesh = steam.get_node("Steam").multimesh
	_check(steam.position == anchor and puffs.mesh.material == steam.steam, "shared wind material follows the site")
	_check(puffs.instance_count == 2 * Cooling.CLUMPS, "one mesh feeds both towers")
	# The headless rendering server discards the transform of each instance.
	if DisplayServer.get_name() != "headless":
		var counts := [0,0]
		for i in Station.TOWERS.size():
			var at := caps.get_instance_transform(i).origin - anchor
			_check(Vector2(at.x, at.z).is_equal_approx(Station.TOWERS[i]) and absf(at.y-Station.HEIGHT)<.03,
					"rim %d follows the raised site" % i)
		for i in puffs.instance_count:
			var point := puffs.get_instance_transform(i).origin
			for j in Station.TOWERS.size():
				var radius := Vector2(point.x, point.z).distance_to(Station.TOWERS[j])
				if absf(point.y - Station.HEIGHT) < .01 and radius < Station.RIM - 8.:
					counts[j] += 1
		_check(counts == [Cooling.CLUMPS,Cooling.CLUMPS], "every clump rises from inside one aperture")
	for foot: Vector2 in Station.TOWERS:
		var reach := AABB(Vector3(foot.x - 95., Station.HEIGHT - 10., foot.y - 95.), Vector3(190.,75.,190.))
		_check(puffs.custom_aabb.encloses(reach), "high wind cannot carry a plume past its culling bounds")
	lights.set_hour(12.)
	_check(not lights.visible, "daylight switches the window lamps off")
	lights.set_hour(22.)
	var night: MeshInstance3D = lights.get_node("Night works")
	_check(lights.visible and night.visible, "the shift stays visible at night")
	lights.set_power("works", false)
	_check(not night.visible and yard.get_node("Airway beacons").visible, "the obstruction lights survive a district outage")
	parent.free()
	print("POWER STATION checks=", _checks, " failures=", _failures, " triangles=", triangles)
	quit(1 if _failures else 0)
