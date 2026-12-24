# PC town, --xr-mode off --fixed-fps 72 -- --run-shot-script res://tests/town/civic.gd
extends Node
## Can a visitor get to the doors of Town Hall and of the court house, and does every holiday piece hang on
## or stand on something that is really drawn there?

const Civic := preload("res://town/opening/civic.gd")
const Mounts := preload("res://town/seasons/festivals/mounts.gd")
const Ornaments := preload("res://town/seasons/festivals/ornaments.gd")

var town: Node
var checks := 0
var failures := 0
var _drawn := []    # [box in the world, the mesh, its triangles once somebody asks]


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("CIVIC FAIL ", label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func run(app: Node) -> void:
	town = app
	app.seasons.choose("clear")
	await _frames(20)
	_gather(app)
	for id: String in Civic.BAYS:
		var lot: Dictionary = app.lots[app.index[id]]
		_in_sight(id, lot)
		await _to_the_door(id, lot)
	_held()
	app.festivals.set_holiday("newyear")
	await _frames(2)
	_check(_blocked(Mounts.SQUARE + Vector3(2.95, .3, -10.4)), "the stage of a glass is solid while it stands there")
	app.festivals.set_holiday("none")
	await _frames(2)
	_check(not _blocked(Mounts.SQUARE + Vector3(2.95, .45, -10.4)), "and gone with the holiday")
	print("CIVIC ", checks, " checks, ", failures, " failures")
	get_tree().quit(1 if failures else 0)


func _gather(n: Node) -> void:
	if n is MeshInstance3D and n.mesh and n.is_visible_in_tree():
		_drawn.append([n.global_transform * n.mesh.get_aabb(), n, null])
	for child in n.get_children():
		if child != town.festivals and not child is CharacterBody3D:
			_gather(child)


# How far the first drawn face is from here, whichever way it looks.
func _ahead(from: Vector3, way: Vector3, reach: float) -> float:
	var near := reach
	for one: Array in _drawn:
		var box: AABB = one[0]
		if not box.grow(.02).intersects_segment(from, from + way * near):
			continue
		var item: MeshInstance3D = one[1]
		if one[2] == null:
			one[2] = item.mesh.generate_triangle_mesh()
		if one[2] == null:
			continue
		var back := item.global_transform.affine_inverse()
		var hit: Dictionary = one[2].intersect_segment(back * from, back * (from + way * near))
		if not hit.is_empty():
			near = (item.global_transform * hit.position).distance_to(from)
	return near


func _blocked(at: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = at
	q.collision_mask = Layers.WORLD
	return not get_viewport().world_3d.direct_space_state.intersect_point(q).is_empty()


# From the walk one sees both leaves of the door from side to side, with nothing before them.
func _in_sight(id: String, lot: Dictionary) -> void:
	var clear := true
	for x: float in [-1.4, -.8, -.3, .3, .8, 1.4]:
		for y: float in [1.3, 2.2, 3.4]:
			var from: Vector3 = lot.entry + Vector3(x, y, 2.5)
			clear = clear and _ahead(from, Vector3.FORWARD, 6.0) > 2.5 + 2.1
	_check(clear, "nothing stands in front of the doors of " + id)
	for x in Civic.columns(Civic.BAYS[id]):
		_check(absf(x) - .54 > 1.81, "the column at %.2f of %s stands beside the door case" % [x, id])


# With the usual body, up the steps and down again.
func _to_the_door(id: String, lot: Dictionary) -> void:
	var foot: Vector3 = lot.entry + Vector3(.4, 0, 2.2)
	town.player.spawn(foot, 0.0)
	await _frames(20)
	await _walk(lot.entry + Vector3(.4, 0, -1.9))
	var feet: Vector3 = town.player.body.global_position - lot.entry
	_check(absf(feet.y - Civic.PORCH) < .04 and feet.z < -1.7, "up the steps to the doors of %s: %s" % [id, feet])
	await _walk(lot.entry + Vector3(.4, 0, -4.0), 1.2)
	feet = town.player.body.global_position - lot.entry
	_check(feet.z > -2.4, "the doors of %s are shut: %s" % [id, feet])
	await _walk(foot)
	feet = town.player.body.global_position - lot.entry
	_check(absf(feet.y) < .06 and feet.z > 2.0, "and down again from %s: %s" % [id, feet])


func _walk(to: Vector3, limit := 4.0) -> void:
	var body: Node3D = town.player.body
	for i in roundi(limit * Engine.physics_ticks_per_second):
		var delta := to - body.global_position
		delta.y = 0
		if delta.length() < .08:
			break
		var local: Vector3 = town.player.head.global_basis.inverse() * delta
		town.travel._keyboard.push = Vector2(local.x, -local.z).normalized() * minf(2.5, delta.length() * 6.0)
		await get_tree().physics_frame
	town.travel._keyboard.push = Vector2.ZERO
	await _frames(12)


# The same places serve every holiday, so one look at the list covers them all.
func _held() -> void:
	var mounts := Mounts.new()
	mounts.plan(town)
	var stages := {}
	for cell: Vector2i in mounts.groups.Plinth:
		for site: Array in mounts.groups.Plinth[cell][0] + mounts.groups.Plinth[cell][1]:
			stages[site[0].origin] = true
	_check(stages.size() == 4, "four stages in the square")
	var count := 0
	for shape: String in ["Display", "Badge"]:
		for cell: Vector2i in mounts.groups[shape]:
			for site: Array in mounts.groups[shape][cell][0] + mounts.groups[shape][cell][1]:
				var pose: Transform3D = site[0]
				var out := pose.basis.z.normalized()
				# A display stands on something. A badge has something close behind it.
				var way := Vector3.DOWN if shape == "Display" else -out
				var gap := _ahead(pose.origin - way * .25, way, 3.0) - .25
				var most := .06
				if shape == "Badge":
					most = .2
				elif stages.has(pose.origin):
					most = Ornaments.STAGE + .02
				_check(gap < most, "%s at %s hangs %.2f m from the next thing" % [shape, pose.origin, gap])
				count += 1
	print("CIVIC ", count, " displays and badges looked at")
