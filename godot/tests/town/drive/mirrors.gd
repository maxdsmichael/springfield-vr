# The mirrors of the two family cars (town/vehicle/rear_view.gd). What stands behind the car is in them on its own side and
# upright, they take one picture a frame at the most and in turns, only of what you can see, and in the light of the hour.
# Nobody in the car, or "Picture detail" on Low: none at all.
# --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/drive/mirrors.gd
# In a window it reads what the glass shows, and counts the draw calls of the pictures, too.
extends "res://tests/town/drive/trip.gd"

const NAMES := ["inside", "left", "right"]
const LEFT := Color(1, 0, 1)
const RIGHT := Color(0, 0, 1)
const LOW := Color(1, 0, 0)

var mirrors: Node3D
var _marks: Array[MeshInstance3D] = []


func run(the_app: Node) -> void:
	await _ready_all(the_app)
	mirrors = app.mirrors
	_check(await _pictures(20) == [0, 0, 0] and _asleep(), "nobody in a car: no picture and no work")
	for colour: Color in [LEFT, RIGHT, LOW]:
		_marks.append(_mark(colour))
	for car: Node3D in [sedan, wagon]:
		await _in_and_awake(car)
		_stand_at(car, Vector3(70, 0, land.zs[3] + LANE), -PI / 2)
		await _frames(12)
		await _turns(car)
		await _sides(car)
		if DisplayServer.get_name() != "headless":
			await _on_the_glass(car)
			_draws(car)
		await _steps(car)
		await _out_home(car)
		_check(await _pictures(20) == [0, 0, 0] and _asleep(), "%s: out of it they sleep again" % _title(car))
	await _done()


func _mark(colour: Color) -> MeshInstance3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.disable_fog = true
	paint.albedo_color = colour
	var mark := MeshInstance3D.new()
	mark.mesh = BoxMesh.new()
	mark.material_override = paint
	add_child(mark)
	return mark


func _asleep() -> bool:
	return not mirrors.is_processing() and mirrors._glasses.all(func(glass: MeshInstance3D) -> bool: return not glass.is_visible_in_tree())


# How many each of the three takes in so many frames. More than one in a frame counts as a hundred.
func _pictures(frames: int) -> Array:
	var got := [0, 0, 0]
	for k in frames:
		var before: PackedInt32Array = mirrors.taken.duplicate()
		await get_tree().process_frame
		var now := range(3).filter(func(i: int) -> bool: return mirrors.taken[i] != before[i])
		for i: int in now:
			got[i] += 1 if now.size() == 1 else 100
	return got


# On a screen the head is a camera that the mouse turns.
func _look(aside: float) -> void:
	player.head.rotation = Vector3(0, aside, 0)
	await _frames(3)


func _turns(car: Node3D) -> void:
	await _look(0.0)
	_check(await _pictures(24) == [12, 12, 0], "%s: ahead you see two of them, and they take turns" % _title(car))
	await _look(-.8)
	_check(await _pictures(24) == [12, 0, 12], "%s: to the right it is the other one" % _title(car))
	await _look(PI)
	_check(await _pictures(24) == [0, 0, 0], "%s: with your back to them there is none" % _title(car))
	await _look(0.0)


# What the small cameras can see, in the measures of the car.
func _sides(car: Node3D) -> void:
	var sees := func(i: int, at: Vector3) -> bool: return mirrors._lenses[i].is_position_in_frustum(car.prop.global_transform * at)
	await _look(-.4)
	_check(sees.call(0, Vector3(0, 1, 12)) and not sees.call(0, Vector3(0, 1, -4)), "%s: the one inside looks out through the back" % _title(car))
	_check(sees.call(1, Vector3(-2.2, .9, 9)) and not sees.call(1, Vector3(2.2, .9, 9)), "%s: the left one sees what is behind on the left" % _title(car))
	_check(sees.call(2, Vector3(2.2, .9, 9)) and not sees.call(2, Vector3(-2.2, .9, 9)), "%s: and the right one what is on the right" % _title(car))
	_check(sees.call(1, Vector3(-.93, .75, 1.9)) and sees.call(2, Vector3(.93, .75, 1.9)), "%s: each with a little of the car's own flank" % _title(car))
	await _look(0.0)


func _on_the_glass(car: Node3D) -> void:
	var put := func(k: int, at: Vector3, size: float) -> void:
		_marks[k].global_transform = car.prop.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * size), at)
	put.call(0, Vector3(-1.3, 1.6, 16), .8)
	put.call(1, Vector3(1.3, 1.6, 16), .8)
	put.call(2, Vector3(-1.3, .5, 16), .8)
	await _look(0.0)
	var seen := await _read(0)
	_check(seen[0] and seen[1] and seen[2] and seen[0].x < seen[1].x and seen[0].y < seen[2].y,
			"%s: in the one inside left is left, right is right and up is up %s" % [_title(car), seen])
	put.call(0, Vector3(-2.6, 1.4, 10), .8)
	put.call(1, Vector3(2.6, 1.4, 10), .8)
	put.call(2, Vector3(-2.6, .4, 10), .8)
	seen = await _read(1)
	_check(seen[0] and seen[2] and not seen[1] and seen[0].y < seen[2].y, "%s: the left one shows what is on the left, upright %s" % [_title(car), seen])
	await _look(-.8)
	seen = await _read(2)
	_check(seen[1] and not seen[0] and not seen[2], "%s: the right one what is on the right %s" % [_title(car), seen])
	await _look(0.0)
	for mark in _marks:
		mark.global_position = Vector3(0, -50, 0)


# Where each mark is in the picture of this glass on your screen, or null.
func _read(i: int) -> Array:
	await _frames(4)
	await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	var glass: MeshInstance3D = mirrors._glasses[i]
	var eye := get_viewport().get_camera_3d()
	var box := glass.get_aabb()
	var on := Rect2(eye.unproject_position(glass.to_global(box.position)), Vector2.ZERO)
	for corner in 8:
		on = on.expand(eye.unproject_position(glass.to_global(box.get_endpoint(corner))))
	var sums := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var counts := [0, 0, 0]
	on = on.intersection(Rect2(Vector2.ZERO, picture.get_size()))
	for y in range(int(on.position.y), int(on.end.y)):
		for x in range(int(on.position.x), int(on.end.x)):
			var c := picture.get_pixel(x, y)
			for k in 3:
				var want: Color = [LEFT, RIGHT, LOW][k]
				if absf(c.r - want.r) < .35 and absf(c.g - want.g) < .35 and absf(c.b - want.b) < .35:
					sums[k] += Vector2(x, y)
					counts[k] += 1
	return range(3).map(func(k: int) -> Variant: return (sums[k] / counts[k]).round() if counts[k] > 3 else null)


# Not a part of the car's own draw calls (drive/town.gd): they are drawn into their own small picture, one in a frame. What
# it costs goes by its triangles. Measured with 3 million of them: .7 ms of an RTX 5070 Ti.
func _draws(car: Node3D) -> void:
	var calls := []
	var most := 0
	for i in 3:
		var asked := func(what: int) -> int: return RenderingServer.viewport_get_render_info(mirrors._pictures[i].get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, what)
		calls.append(asked.call(RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		most = maxi(most, asked.call(RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
	_check(most > 0 and most < 3500000, "%s: %.1f million triangles at most in a picture on Main Street. Draw calls inside, left and right %s" % [_title(car), most / 1e6, calls])


func _steps(car: Node3D) -> void:
	app.house.set_time_of_day("night")
	await _frames(4)
	_check(mirrors._air.fog_light_color == app._env.fog_light_color and mirrors._sun.light_energy == app.sun.light_energy, "%s: they have the light of the night" % _title(car))
	app.house.set_time_of_day("day")
	await _frames(4)
	_check(mirrors._air.fog_light_color == app._env.fog_light_color and mirrors._sun.light_energy == app.sun.light_energy
			and mirrors._sun.light_energy > 0.0 and not mirrors._sun.shadow_enabled, "%s: and of the day, without its shadow maps" % _title(car))
	var eye := get_viewport().get_camera_3d()
	_check(app.sun.layers & eye.cull_mask and not mirrors._sun.layers & eye.cull_mask and not mirrors._lenses.any(func(lens: Camera3D) -> bool: return app.sun.layers & lens.cull_mask),
			"%s: you see one sun, and the mirrors the other" % _title(car))
	mirrors.use("medium")
	await _frames(3)
	_check(await _pictures(24) == [6, 6, 0], "%s: on Medium half as many" % _title(car))
	mirrors.use("low")
	_check(await _pictures(24) == [0, 0, 0] and _asleep(), "%s: on Low none, and the still glass" % _title(car))
	mirrors.use("high")
	await _frames(3)
	_check(await _pictures(24) == [12, 12, 0] and mirrors._glasses[0].is_visible_in_tree(), "%s: on High they are back" % _title(car))
