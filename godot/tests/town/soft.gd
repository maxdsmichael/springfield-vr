# The sofa's cushions, the lamp shade, the picture and the beds' pillows give and come to rest.
# --pc-detail --run-shot-script res://tests/town/soft.gd [--views <folder outside the repo>]
extends Node

const SOFA := Vector3(2.4, 0, -1.75)
const BED := Vector3(1.6, 2.74, 2.4)
var _app: Node
var _hand: XRController3D
var _camera: Camera3D
var _folder := ""
var _down := false
var _checks := 0
var _failed := 0


func run(app: Node) -> void:
	_app = app
	_hand = app.player.right
	var args := OS.get_cmdline_user_args()
	if "--views" in args:
		_folder = args[args.find("--views") + 1]
		_camera = Camera3D.new()
		_camera.fov = 55
		_camera.near = .03
		add_child(_camera)
	var saved: Callable = app.grabber.squeeze
	app.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return _down and c == _hand
	_film()
	await _sofa()
	await _lamp()
	await _pillow("parents-bedroom", "pillow north", BED, 2)
	await _pillow("lisas-room", "pillow", Vector3(4.6, 2.74, -3.4), 1)
	app.grabber.squeeze = saved
	print("SOFT TOTAL ", "FAIL" if _failed else "PASS", " checks=", _checks, " failures=", _failed)
	if _failed:
		push_error("SOFT FAIL %d checks" % _failed)
		get_tree().quit(1)
		await _frames(2)


# Every pose comes from the clock, and leaving the film leaves the room as it was.
func _film() -> void:
	var pilot: Node = _app.get_node("Opening")
	var room: Node = _app.house.get_node("tv-room")
	var couch: MeshInstance3D = room.get_node("couch")
	var picture: MeshInstance3D = room.get_node("sailboat picture")
	var shade: MeshInstance3D = room.find_child("lamp shade", true, false)
	var detail := couch.lod_bias
	var before := [couch.transform, picture.global_transform, shade.transform]
	pilot.begin(true)
	pilot.pose(1700)
	_check(picture.global_transform.basis.get_euler().length() > .05, "the picture hangs crooked before the landing")
	_check(couch.scale.is_equal_approx(Vector3.ONE) and _dent(couch, 4) == 0., "the cushions are plump until then")
	var deepest := 0.
	var wobble := 0.
	for f in range(1720, 1726):
		pilot.pose(f)
		deepest = maxf(deepest, _dent(couch, 4))
		wobble = maxf(wobble, shade.transform.basis.get_rotation_quaternion().angle_to(before[2].basis.get_rotation_quaternion()))
	_check(deepest > _dent(couch, 4) + .01 and _dent(couch, 4) > .02, "they sink %.3f and settle at %.3f" % [deepest, _dent(couch, 4)])
	_check(wobble > .03, "the shade shivers by %.1f degrees" % rad_to_deg(wobble))
	_check(picture.global_basis.get_rotation_quaternion().angle_to(before[1].basis.get_rotation_quaternion()) < .012, "the thump leaves the picture level")
	pilot.pose(1721)
	var once := [couch.transform, picture.transform, shade.transform, _dent(couch, 2), pilot._cues._group[1].transform]
	pilot.pose(1640)
	pilot.pose(1721)
	_check(once == [couch.transform, picture.transform, shade.transform, _dent(couch, 2), pilot._cues._group[1].transform], "a seek gives the same frame")
	pilot.finish()
	_check(couch.transform.is_equal_approx(before[0]) and picture.global_transform.is_equal_approx(before[1])
			and shade.transform.is_equal_approx(before[2]) and _dent(couch, 4) == 0. and couch.lod_bias == detail, "the film leaves the room as it was")


func _sofa() -> void:
	_app.player.spawn(SOFA, -PI / 2)
	await _frames(20)
	var couch: MeshInstance3D = _app.house.get_node("tv-room/couch")
	var behaviour: Node = couch.get_meta("behaviour")
	_check(not behaviour.is_physics_processing(), "an untouched sofa costs nothing")
	await _sit(behaviour.seats[1])
	_check(_deepest(couch) > .05, "the seat you take sinks by %.3f" % _deepest(couch))
	_check(not behaviour.is_physics_processing(), "and stops working while you sit")
	await _see("sofa-sat", Vector3(2.75, .85, -1.3), Vector3(3.7, .2, -1.75))
	_app.player.stand()
	await _seconds(2.5)
	_check(_deepest(couch) == 0. and not behaviour.is_physics_processing(), "it plumps up after you stand, and stops")
	# Something thrown on it.
	var remote: Carried = _app.house.get_node("tv-room/tv remote").get_meta("carried")
	remote.body.global_transform.origin = Vector3(3.65, 1.0, -1.75)
	remote.body.freeze = false
	var deep := 0.
	for i in 90:
		await _frames(1)
		deep = maxf(deep, _deepest(couch))
	_check(deep > .004, "a remote dropped on it dents it by %.3f" % deep)
	await _seconds(1.5)
	_check(_deepest(couch) == 0. and not behaviour.is_physics_processing(), "and that goes too")
	remote.tidy()


func _lamp() -> void:
	var prop: Node3D = _app.house.get_node("tv-room/floor lamp")
	var lamp: Node = prop.get_meta("behaviour")
	var shade: MeshInstance3D = lamp._shade
	var home := shade.transform
	await _seconds(1.)
	_check(shade.transform.is_equal_approx(home) and not lamp.is_physics_processing(), "a lamp at rest costs nothing")
	var item: Carried = prop.get_meta("carried")
	await _carry(item, item.body.to_global(item.box.get_center()), Vector3(-.5, .15, .3), 14)
	var most := 0.
	for i in 30:
		await _frames(1)
		most = maxf(most, lamp._tip.length())
		if i == 2:
			await _see("lamp-carried", Vector3(1.6, 1.3, -1.3), shade.global_position)
	_check(most > .02, "its shade lags and swings by %.1f degrees when it is carried" % rad_to_deg(most))
	_down = false
	await _seconds(5.)
	_check(lamp._tip == Vector3.ZERO and not lamp.is_physics_processing(), "then hangs still, and stops")
	item.tidy()
	lamp.tidy()
	await _seconds(1.)
	# Only its arm this time, the lamp standing where it is.
	var arm: Hinge = lamp._arms[0]
	var from := shade.to_global(lamp._fitting)
	var grip := from + Vector3.UP * .12
	_hand.global_position = grip
	await _frames(6)
	_down = true
	await _frames(6)
	_check(arm.holder == _hand and item.holder == null, "a hand takes just its arm")
	most = 0.
	for i in 40:
		_hand.global_position = grip + Vector3(-.015, 0, -.012) * i
		await _frames(1)
		most = maxf(most, lamp._tip.length())
		if i == 12:
			await _see("arm-swung", shade.global_position + Vector3(-1.1, .1, .9), shade.global_position)
	_check(shade.to_global(lamp._fitting).distance_to(from) > .1 and most > .02, "its shade lags by %.1f degrees behind a swung arm" % rad_to_deg(most))
	_down = false
	await _seconds(4.)
	_check(lamp._tip == Vector3.ZERO and not lamp.is_physics_processing(), "then it stops again")
	arm.tidy()
	lamp.tidy()
	await _seconds(1.)
	lamp.switch()
	await _frames(4)
	_check(lamp._tip.length() > .003, "a tug on the chain shakes it")
	await _seconds(4.)
	_check(shade.transform.is_equal_approx(home), "and it comes back straight")
	lamp.switch()


func _pillow(room: String, label: String, stand: Vector3, seats: int) -> void:
	_app.player.spawn(stand, -PI / 2)
	await _frames(20)
	var level: Node = _app.house.get_node(room)
	var bed: MeshInstance3D = level.get_node("bed")
	var sides: Array = bed.get_meta("behaviour").seats
	_check(sides.size() == seats, "%s: %d sides of the bed to sit on" % [room, sides.size()])
	var look: MeshInstance3D = level.find_child(label, true, false)
	var item: Carried = look.get_meta("carried")
	var give: Node = item.body.get_node_or_null("PillowGive")
	_check(give != null and not give.is_physics_processing(), "its pillow is loose, and rests")
	if give == null:
		return
	var at := look.global_position
	var out := Vector3(-1, 0, 0) if room == "parents-bedroom" else Vector3(-.4, 0, 1)
	await _see(room + "-made", at + out * 1.9 + Vector3(0, 1., .2), at + out * .5 + Vector3.DOWN * .15)
	await _carry(item, at + Vector3(0, .1, 0), out * .55 + Vector3(0, .4, 0), 16)
	_check(give._trail.length() > .02, "it droops from the hand, by %.3f" % give._trail.length())
	await _see(room + "-held", look.global_position + out * 1. + Vector3(.3, .3, .3), look.global_position)
	_down = false
	var most := 0.
	for i in 60:
		await _frames(1)
		if give._flat > most:
			most = give._flat
			if most > .2 and most < .3:
				await _see(room + "-lands", look.global_position + out * 1. + Vector3(.3, .5, .3), look.global_position)
	_check(most > .12, "it flattens on landing, by %.2f" % most)
	await _seconds(4.)
	_check(not give.is_physics_processing() and give._flat == 0., "it plumps up and stops")
	await _see(room + "-dropped", at + out * 1.9 + Vector3(0, 1., .2), at + out * .5 + Vector3.DOWN * .15)
	item.tidy()
	await _frames(3)
	_check(look.global_position.is_equal_approx(at), "tidying puts it back")
	# A small thing thrown on the bed lies on what you see of it.
	var remote: Carried = _app.house.get_node("tv-room/tv remote").get_meta("carried")
	var middle := bed.global_transform * bed.get_aabb().get_center()
	remote.body.global_transform.origin = middle + Vector3.UP
	remote.body.freeze = false
	remote.body.sleeping = false
	await _seconds(3.)
	var lies := remote.body.to_global(remote.box.get_center())
	var over: float = lies.y - bed.get_meta("behaviour")._height(bed.mesh.generate_triangle_mesh(), lies)
	_check(over > 0. and over < .04 and remote.lies_still(), "a remote dropped on it lies on the quilt, its middle %.3f over it" % over)
	await _see(room + "-remote", lies + out * .6 + Vector3(0, .5, .2), lies)
	remote.tidy()
	await _sit(sides[0])
	_check(_deepest(bed) > .05, "the edge of the bed sinks under you by %.3f" % _deepest(bed))
	var edge: Vector3 = sides[0].cushion.get_center()
	await _see(room + "-sat", edge + sides[0].forward * 1.1 + Vector3(-.5, .75, 0), edge)
	_app.player.stand()
	await _seconds(2.5)
	_check(_deepest(bed) == 0. and not _app.player.seated, "and comes back up")


func _sit(seat: Dictionary) -> void:
	_app.grabber.take(_app.player.left, seat.holdable)
	_app.grabber.release(_app.player.left)
	await _seconds(2.5)
	_check(_app.player.seated, "you sit down")


func _carry(item: Carried, at: Vector3, by: Vector3, steps: int) -> void:
	_down = false
	_hand.global_position = at
	await _frames(6)
	_down = true
	await _frames(6)
	_check(item.holder == _hand, "a hand takes the " + item.looks.name)
	for i in steps:
		_hand.global_position = at + by * (i + 1) / float(steps)
		await _frames(1)


func _dent(couch: MeshInstance3D, slot: int) -> float:
	var now: Variant = couch.get_instance_shader_parameter(StringName("dent_%d" % slot))
	return now.w if now is Vector4 else 0.


func _deepest(couch: MeshInstance3D) -> float:
	return range(5).map(func(i: int) -> float: return _dent(couch, i)).max()


func _see(title: String, eye: Vector3, target: Vector3) -> void:
	if _folder.is_empty():
		return
	var old := get_viewport().get_camera_3d()
	_camera.make_current()
	_camera.global_position = eye
	_camera.look_at(target)
	_app.house.view.look(_camera)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_folder.path_join(title + ".png"))
	old.make_current()


func _seconds(time: float) -> void:
	await get_tree().create_timer(time).timeout


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
	print("SOFT ", "PASS " if ok else "FAIL ", label)
