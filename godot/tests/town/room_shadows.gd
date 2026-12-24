extends Node
## The things in the rooms of the town cast a shadow only while the eye is near (lib/room_view.gd). From the street corner
## beside the school the sun drew each of them four times more, unseen. Whoever comes near finds every shadow back.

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


# The sun's shadow starts a few centimetres late. A lid above each ceiling keeps it off the tops of the walls.
func _lids() -> void:
	var lids := app.house.get_node_or_null("Sun lids") as MeshInstance3D
	if not Settings.pc_detail:
		_check(lids == null, "the light look has no lids to draw")
		return
	var sheet := lids.mesh.generate_triangle_mesh()
	var ceilings := 0
	var bare := []
	for part: MeshInstance3D in app.house.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or House.extras(part).get("kind", "") != "ceiling":
			continue
		ceilings += 1
		var box := part.global_transform * part.get_aabb()
		for i in 4:
			var corner := box.position + Vector3(box.size.x * (i % 2), .04, box.size.z * (i / 2))
			if sheet.intersect_segment(corner, corner + Vector3.UP * .2).is_empty():
				bare.append("%s/%s" % [part.owner.name if part.owner else &"?", part.name])
	_check(ceilings > 20 and bare.is_empty(), "each of the %d ceilings has a lid up to its corners: %s" % [ceilings, bare])

func run(the_app: Node) -> void:
	app = the_app
	view = app.house.view
	add_child(camera)
	camera.make_current()
	_lids()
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

	print("ROOM SHADOWS: %d checks, %d fail" % [checks, failures])
	get_tree().quit(1 if failures else 0)
	await get_tree().create_timer(60).timeout
