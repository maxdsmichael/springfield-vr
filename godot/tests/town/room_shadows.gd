extends Node
## The things in the rooms of the town cast a shadow only while the eye is near (lib/room_view.gd). From the street corner
## beside the school the sun drew each of them four times more, unseen. Whoever comes near finds every shadow back.
## And what the sun cannot reach through any opening of its room is never drawn into the sun's shadow maps at all.

const FAR := Vector3(-88, 0, 17)          # that corner
const ROOM := "school-commons"
const CAST := GeometryInstance3D.SHADOW_CASTING_SETTING_ON

var app: Node
var view: Node
var camera := Camera3D.new()
var checks := 0
var failures := 0


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("  ok   " if ok else "  FAIL ", what)


func _go(at: Vector3) -> void:
	camera.position = Vector3(at.x, app.terrain.height(at.x, at.z) + 1.5, at.z)


func _stand(at: Vector3) -> void:
	_go(at)
	view.look(camera)
	view.settle()


# The things of a room that cast now.
func _casters(room: String) -> Array:
	return Array(view._groups["room " + room]).filter(func(n: int) -> bool:
		var thing := view._nodes[n] as GeometryInstance3D
		return thing != null and thing.cast_shadow == CAST)


# In the upstairs hall the rooms beside it are out of view, and the sun leaves those out. The shell of the house throws
# the shadow of their walls and floors, and of the outside of the house, or the evening sun would shine in through them.
func _shell() -> void:
	var shell := app.house.get_node_or_null("Sun shell") as MeshInstance3D
	if not Settings.pc_detail:
		_check(shell == null, "the light look has no shell to draw")
		return
	camera.look_at_from_position(Vector3(7.0, 4.2, .95), Vector3(7.5, 3.8, -.4))
	view.look(camera)
	view.settle()
	_check(not view.drawn.has("room parents-bedroom") and app.house.get_node("parents-bedroom/StaticBatch").layers == RoomView.PARKED
			and shell.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			and shell.layers & camera.cull_mask & app.sun.shadow_caster_mask != 0, "in the upstairs hall the bedroom is put away, and the shell still casts")
	var sheet := shell.mesh.generate_triangle_mesh()
	var parts := 0
	var open := []
	for part: MeshInstance3D in app.house.find_children("*", "MeshInstance3D", true, false):
		var room := String(app.house.get_path_to(part).get_name(0))
		if part.mesh == null or not part.visible or view._town_boxes.has(room) or not House.extras(part).get("kind", "") in ["wall", "floor"] \
				or view._yards.has(room) or part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		parts += 1
		var faces := part.global_transform * part.mesh.get_faces()
		var middle := Vector3.ZERO      # of its largest triangle
		var out := Vector3.ZERO
		for i in range(0, faces.size(), 3):
			var way := (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i])
			if way.length_squared() > out.length_squared():
				out = way
				middle = (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
		out = out.normalized() * .01
		if sheet.intersect_segment(middle - out, middle + out).is_empty():
			open.append("%s/%s" % [room, part.name])
	_check(parts > 100 and open.is_empty(), "it has all %d walls and floors of the house: %s" % [parts, open])
	for roof: String in ["front-porch/roof", "front-porch/garage roof", "front-porch/porch roof", "back-yard/house back roof", "back-yard/rumpus wing roof"]:
		var box: AABB = app.house.get_node(roof).global_transform * app.house.get_node(roof).get_aabb()
		var over := Vector3(box.get_center().x + .3, box.end.y + .1, box.get_center().z + .3)
		_check(not sheet.intersect_segment(over, over + Vector3.DOWN * (box.size.y + .2)).is_empty(), "and the %s" % roof.get_file())
	var door: MeshInstance3D = app.house.get_node("front-hall/front door")
	var shade: MeshInstance3D = app.house.get_node("Front door shade")
	var shut := door.transform
	door.rotate_y(1.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(shade.global_transform.is_equal_approx(door.global_transform) and not shut.is_equal_approx(door.transform)
			and shade.layers & camera.cull_mask & app.sun.shadow_caster_mask != 0, "the shade of the front door swings with it")
	door.transform = shut
	_lids(sheet)


# The sun's shadow starts a few centimetres late. A lid above each ceiling keeps it off the tops of the walls. In the
# house it reaches past the middle of the 24 cm walls: two rooms' lids leave no slot for a low sun.
func _lids(sheet: TriangleMesh) -> void:
	var ceilings := 0
	var bare := []
	for part: MeshInstance3D in app.house.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or House.extras(part).get("kind", "") != "ceiling":
			continue
		ceilings += 1
		var box := part.global_transform * part.get_aabb()
		if not view._town_boxes.has(String(app.house.get_path_to(part).get_name(0))):
			box = AABB(box.position - Vector3(.121, 0, .121), box.size + Vector3(.242, 0, .242))
		for i in 4:
			var corner := box.position + Vector3(box.size.x * (i % 2), .04, box.size.z * (i / 2))
			if sheet.intersect_segment(corner, corner + Vector3.UP * .2).is_empty():
				bare.append("%s/%s" % [part.owner.name if part.owner else &"?", part.name])
	_check(ceilings > 20 and bare.is_empty(), "each of the %d ceilings has a lid over its corners: %s" % [ceilings, bare])


# The garage door is thinner than the gap at which a shadow of the sun begins. Its inside stands on a layer of its own that
# the sun leaves out, also after it was out of view.
func _garage_door() -> void:
	var opener: Node = app.house.behaviours.filter(func(b: Node) -> bool: return b.get_script().resource_path.ends_with("/garage_door.gd"))[0]
	var sun: int = app.sun.light_cull_mask
	for at: Vector3 in [Vector3(7.0, 4.2, .95), Vector3(15.6, 1.5, -.6)]:      # upstairs, then in the garage
		camera.look_at_from_position(at, Vector3(14.0, 1.2, 3.6))
		view.look(camera)
		view.settle()
	var lit := []
	for section: MeshInstance3D in opener.sections:
		var middle := section.to_global(section.mesh.get_aabb().position).z
		if section.layers & sun == 0 or not section.has_node(^"Inside"):
			lit.append(section.name)
		for part: MeshInstance3D in section.find_children("*", "MeshInstance3D", true, false):
			if part.material_override == null and (part.layers & sun != 0 or part.layers & camera.cull_mask == 0) \
					and (part.global_transform * part.get_aabb()).position.z < middle:
				lit.append("%s/%s" % [section.name, part.name])
	_check(opener.sections.size() == 4 and lit.is_empty(), "no sun on the inside of the garage door, and it is drawn: %s" % [lit])


# The things of a room that the sun draws into its shadow maps now, by their numbers.
func _sunny(room: String) -> Array:
	return Array(view._groups["room " + room]).filter(func(n: int) -> bool: return view._layers[n] & app.sun.shadow_caster_mask)


func _shade() -> void:
	app.house.set_time_of_day("13.2")
	await get_tree().process_frame
	var here: Array = _sunny("tv-room")
	var shaded := Array(view._groups["room tv-room"]).filter(func(n: int) -> bool: return not n in here)
	var noon := _sunny("living-room")
	_check(shaded.size() > 20, "at noon the sun does not reach %d things in the TV room, so they cast none" % shaded.size())
	_check(not noon.is_empty(), "but what stands at the front window of the living room does: %d" % noon.size())
	var one: int = view._layers[shaded[0]]
	_check(one & camera.cull_mask and one & app.house.get_node("tv-room").find_children("WindowLight", "SpotLight3D", true, false)[0].shadow_caster_mask,
			"eyes and lamps still have them")
	app.house.set_time_of_day("17.5")
	await get_tree().process_frame
	_check(_sunny("living-room") != noon, "the late sun finds others")
	app.house.set_time_of_day("13.2")
	await get_tree().process_frame
	var walls := []
	for room: String in view.rooms:
		for part: VisualInstance3D in app.house.get_node(room).find_children("StaticBatch", "VisualInstance3D", true, false):
			if (view._layers[part.get_meta("room_view")] if part.has_meta("room_view") else part.layers) & 1 == 0:
				walls.append(room)
	_check(walls.is_empty(), "every wall casts at every hour: %s" % [walls])

	app.light.flash(1.0, Vector2(0, -1))
	_check(_sunny("tv-room").size() == here.size() + shaded.size(), "lightning comes from any side, so everything casts")
	app.light.flash(0.0, Vector2.ZERO)
	_check(_sunny("tv-room") == here, "and after it they rest again")

	var entry: Dictionary = view._loose.filter(func(e: Dictionary) -> bool:
		return e.home == "kitchen" and not e.nodes.is_empty() and view._layers[e.nodes[0]] & app.sun.shadow_caster_mask == 0)[0]
	view._carried_off(app.player.right, entry)
	_check(Array(entry.nodes).all(func(n: int) -> bool: return view._layers[n] == 1 and view._nodes[n].layers == 1),
			"what a hand takes out of the shade casts from then on: " + entry.thing.seen().name)


func run(the_app: Node) -> void:
	app = the_app
	view = app.house.view
	add_child(camera)
	camera.make_current()
	await _shell()
	_garage_door()
	var box: AABB = view.rooms[ROOM]
	var inside := box.get_center()

	_stand(inside)
	var all := _casters(ROOM)
	_check(all.size() > 100, "inside, the things of the school's commons cast: %d" % all.size())

	_stand(FAR)
	_check(_casters(ROOM).is_empty(), "from the street corner none of them does")
	var wrong := []
	for room: String in view._town_boxes:
		var here: AABB = view.rooms[room]
		var far := camera.position.distance_to(camera.position.clamp(here.position, here.end))
		if far > view.SHADE_FAR and not _casters(room).is_empty():
			wrong.append(room)
	_check(wrong.is_empty(), "nor do the things of any other room far away: %s" % [wrong])
	var shell := app.house.get_node(ROOM).find_child("StaticBatch", true, false) as GeometryInstance3D
	_check(shell != null and shell.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "the walls of the room still cast")

	# Between the two distances nothing changes, whichever way you come.
	var edge := Vector3(inside.x, 0, box.end.z)
	_stand(edge + Vector3(0, 0, (view.SHADE_NEAR + view.SHADE_FAR) * .5))
	_check(_casters(ROOM).is_empty(), "on the way in they wait until you are near")

	# Then they come back a few at a time, so that no frame is slow.
	_go(edge + Vector3(0, 0, view.SHADE_NEAR - 1.0))
	var before := 0
	var most := 0
	var frames := 0
	while before < all.size() and frames < 200:
		await get_tree().process_frame
		var now := _casters(ROOM).size()
		most = maxi(most, now - before)
		before = now
		frames += 1
	_check(before == all.size() and most <= view.SHADE_PER_FRAME, "near, all are back after %d frames, at most %d in one" % [frames, most])
	_check(_casters(ROOM) == all, "and they are the same ones")
	_stand(edge + Vector3(0, 0, (view.SHADE_NEAR + view.SHADE_FAR) * .5))
	_check(_casters(ROOM) == all, "on the way out they stay until you are far")
	for i in 3:
		await get_tree().process_frame
	_check(view._shading.is_empty(), "standing still leaves nothing to do")

	# Turning round halfway loses none.
	_go(FAR)
	for i in 3:
		await get_tree().process_frame
	_go(inside)
	for i in 60:
		await get_tree().process_frame
	_check(_casters(ROOM) == all, "nor does turning round halfway lose one")

	await _shade()

	print("ROOM SHADOWS: %d checks, %d fail" % [checks, failures])
	get_tree().quit(1 if failures else 0)
	await get_tree().create_timer(60).timeout
