# What a picture costs: on the lawn, on the way from home to the tavern at 12 m/s, along the same streets with the same eyes
# but on foot, and standing there. At noon, and on a snowy night. Only a window draws pictures:
# --windowed --rendering-method forward_plus --disable-vsync --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/drive/bench.gd
extends "res://tests/town/drive/trip.gd"

const MORE := 2.0                    # ms: what the drive may cost over the walk

var _at := PackedInt64Array()        # when each picture was done, us
var _seen: Array[Transform3D] = []   # and where you were


func run(the_app: Node) -> void:
	if DisplayServer.get_name() == "headless":
		push_error("The bench needs a window.")
		get_tree().quit(1)
		return
	await _ready_all(the_app)
	# As many pixels as both eyes have, as in the frame check of views.gd. One wide picture cannot time a headset.
	var root := get_tree().root
	root.msaa_3d = Viewport.MSAA_2X
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(4032, 2112)
	player.head.fov = 96.0
	RenderingServer.frame_post_draw.connect(func() -> void:
		_at.append(Time.get_ticks_usec())
		_seen.append(player.global_transform))
	for light: Array in [["noon", "day", "clear", "summer"], ["snowy night", "night", "snow", "winter"]]:
		app.house.set_time_of_day(light[1])
		app.weather.configure(light[2], light[3])
		player.spawn(app.destinations.home, PI)
		await _frames(120)
		await _count(300)
		_tell(light[0], "on the lawn")
		await _there()
		_tell(light[0], "the first drive")
		var way := _seen.duplicate()
		await _out_home(sedan)
		var walk := await _on_foot(way)
		_tell(light[0], "the same way on foot")
		await _count(300)
		var stands := _tell(light[0], "standing there on foot")
		player.body.enabled = true
		player.spawn(app.destinations.home, PI)
		await _frames(60)
		var fast := await _there()
		var drive := _tell(light[0], "the drive, up to %.1f m/s" % fast)
		await _count(300)
		var sits := _tell(light[0], "standing there in the car")
		await _out_home(sedan)
		_check(fast > 11.5 and drive - walk <= MORE, "%s: the drive costs %.2f ms more than the walk" % [light[0], drive - walk])
		_check(sits - stands <= MORE, "%s: the car that stands costs %.2f ms more than no car" % [light[0], sits - stands])
	await _done()


# From home to the tavern's street, the fastest it was. The pictures count from the street on.
func _there() -> float:
	await _beside(sedan)
	await _in(sedan)
	await _back_out(sedan)
	var street: float = land.zs[2]
	var tavern: float = land.zs[3]
	var side: float = land.xs[3]
	var way := _way([Vector2(sedan.global_position.x, sedan.global_position.z), Vector2(4, street + LANE), Vector2(-6, street - LANE),
			Vector2(side - LANE, street - LANE), Vector2(side - LANE, tavern + LANE), Vector2(0, tavern + LANE)], [3, 3, CORNER, CORNER])
	var fastest := [0.0]
	var look := func() -> void: fastest[0] = maxf(fastest[0], sedan.speed)
	get_tree().physics_frame.connect(look)
	_start()
	await _follow(sedan, way)
	get_tree().physics_frame.disconnect(look)
	return fastest[0]


# The same eyes in the same places, and no car.
func _on_foot(way: Array[Transform3D]) -> float:
	player.body.enabled = false
	player.global_transform = way[0]
	await _frames(60)
	_start()
	for eyes in way:
		player.global_transform = eyes
		await get_tree().process_frame
	return _median()


func _start() -> void:
	_at.clear()
	_seen.clear()


func _count(pictures: int) -> void:
	await _frames(30)
	_start()
	for i in pictures:
		await get_tree().process_frame


func _sorted() -> PackedInt64Array:
	var each := PackedInt64Array()
	for i in range(1, _at.size()):
		each.append(_at[i] - _at[i - 1])
	each.sort()
	return each


func _median() -> float:
	var each := _sorted()
	return each[each.size() / 2] / 1000.0


func _tell(light: String, what: String) -> float:
	var each := _sorted()
	print("BENCH %-12s %-28s median %6.2f ms, 99 in a hundred under %6.2f ms, %d pictures" % [light, what, _median(), each[each.size() * 99 / 100] / 1000.0, each.size()])
	return _median()
