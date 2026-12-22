# Nobody should be able to point at the ground and say where number 742 begins. Look at both sides of
# every old join. The mesh says what lies on top there: the same paint, the same colour, the same level.
# With a screen it also photographs each join from above in four kinds of weather and compares the halves.
#   headless:  test it like the other town tests
#   pictures:  the same without --headless, and --pictures <folder> to keep them
extends Node

# What it is, the join, and which way is out of the lot.
const JOINS := [
	["road, west", Vector2(-1, 16), Vector2(-1, 0)], ["road, east", Vector2(18, 16), Vector2(1, 0)],
	["road, west, far lane", Vector2(-1, 19), Vector2(-1, 0)], ["road, east, far lane", Vector2(18, 19), Vector2(1, 0)],
	["walk, west", Vector2(-1, 12.2), Vector2(-1, 0)], ["walk, east", Vector2(18, 12.2), Vector2(1, 0)],
	["walk, west end of the lawn", Vector2(-2.5, 12.2), Vector2(-1, 0)],
	["lawn, east", Vector2(17.6, 0), Vector2(1, 0)], ["lawn, north-east", Vector2(17.0, -10), Vector2(1, 0)],
	["lawn, old edge by the drive", Vector2(17.6, 6), Vector2(1, 0)],
	["lawn, north-west", Vector2(3, -18), Vector2(0, -1)], ["lawn, north", Vector2(12, -18), Vector2(0, -1)],
]
const APART := .01
const TINT := .055      # squares of concrete differ by this much anywhere in town
const LEVEL := .008
const SEEN := .06
const WEATHER := [["clear", "summer"], ["storm", "summer"], ["snow", "winter"], ["clear", "autumn"]]

var _faces: Array = []    # [vertices, colours, indices, paint]
var _bad := 0


func run(app: Node) -> void:
	await get_tree().process_frame
	for mesh: MeshInstance3D in app.get_node("Roads").find_children("*", "MeshInstance3D", true, false):
		var arrays := mesh.mesh.surface_get_arrays(0)
		_faces.append([arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_COLOR], arrays[Mesh.ARRAY_INDEX], mesh.mesh.surface_get_material(0)])
	for join: Array in JOINS:
		var inside := _top(join[1] - join[2] * APART)
		var outside := _top(join[1] + join[2] * APART)
		if inside.is_empty() or outside.is_empty():
			_tell(false, "%s: nothing of the town's on top (%s | %s)" % [join[0], inside, outside])
			continue
		_tell(inside.paint == outside.paint and _far(inside.tint, outside.tint) < TINT
				and absf(inside.tint.a - outside.tint.a) < .02 and absf(inside.y - outside.y) < LEVEL,
				"%s: %s at %.3f, next door %s at %.3f" % [join[0], inside.tint.to_html(), inside.y, outside.tint.to_html(), outside.y])
	# None of the house app's own street or lawn may show, and no second film of rain may end at the lot line.
	for thing: String in ["ground", "street", "kerb", "sidewalk", "driveway slope", "street storm drain"]:
		var own := app.house.get_node_or_null("front-porch/" + thing) as MeshInstance3D
		_tell(own != null and not own.is_visible_in_tree(), "742's own %s is out of sight" % thing)
	_tell(app.weather.fall.patches.is_empty(), "no puddle sheet of its own")
	await _snow(app)
	if DisplayServer.get_name() != "headless":
		await _pictures(app)
	print("HOME SEAM: ", "%d wrong" % _bad if _bad else "all the same")
	if _bad:
		get_tree().quit(1)
		await get_tree().create_timer(60).timeout   # the shot runner would quit with 0 once this returns
	get_tree().quit()


# The blanket of snow at 742 leaves untouched ground alone and knows a shovel's cut.
func _snow(app: Node) -> void:
	app.weather.configure("snow", "winter")
	await get_tree().process_frame
	var drive: MeshInstance3D = app.weather.fall.drive
	var on_drive := Vector3(12.2, 0, 10.2)     # clear of the parked car
	on_drive.y = drive.ground_at(on_drive)
	var deep: float = drive.depth(on_drive)
	drive.clear_at(on_drive, .2)
	_tell(deep > .02 and drive.depth(on_drive) < .005, "a shovel clears the drive (%.3f m of snow)" % deep)
	_tell(drive.depth(Vector3(7, -.33, 17)) == 0.0 and drive.depth(Vector3(-6, -.34, 9)) == 0.0,
			"no private snow on the street or next door")
	drive.tidy()
	app.weather.configure("clear", "summer")


func _pictures(app: Node) -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[args.find("--pictures") + 1] if "--pictures" in args else ""
	app.sun.shadow_enabled = false      # trees and gables throw shadows over the joins
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.2
	app.travel._hud.hide()
	add_child(camera)
	camera.make_current()
	for sky: Array in WEATHER:
		app.weather.configure(sky[0], sky[1])
		for join: Array in JOINS:
			camera.position = Vector3(join[1].x, 1.4, join[1].y)
			camera.look_at_from_position(camera.position, camera.position + Vector3.DOWN, Vector3(join[2].x, 0, join[2].y))
			app.player.spawn(Vector3(join[1].x, -.34, join[1].y + 3.0), 0.0)
			app.house.view.look(camera)
			app.house.view.settle()
			for frame in 6:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var picture := get_viewport().get_texture().get_image()
			var tall := picture.get_height()
			var band := Rect2i(picture.get_width() / 2 - tall / 3, int(tall * .14), tall * 2 / 3, int(tall * .32))
			var out := _mean(picture, band)
			band.position.y = int(tall * .54)
			var home := _mean(picture, band)
			if folder:
				picture.save_png(folder.path_join("%s %s %s.png" % [sky[1], sky[0], join[0]]))
			_tell(_far(out, home) < SEEN, "%s %s, %s: %s and %s, %.3f apart" % [sky[1], sky[0], join[0],
					home.to_html(false), out.to_html(false), _far(out, home)])


func _mean(picture: Image, band: Rect2i) -> Color:
	var part := picture.get_region(band)
	var sum := Color(0, 0, 0)
	var n := 0
	for y in range(0, band.size.y, 5):
		for x in range(0, band.size.x, 5):
			sum += part.get_pixel(x, y)
			n += 1
	return sum / n


static func _far(a: Color, b: Color) -> float:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))


# The highest face of the town's paving and lawns over a point near the ground.
func _top(at: Vector2) -> Dictionary:
	var best := {}
	for part: Array in _faces:
		var points: PackedVector3Array = part[0]
		var order: PackedInt32Array = part[2]
		for i in range(0, order.size(), 3):
			var a := points[order[i]]
			if absf(a.x - at.x) > 60.0 or absf(a.z - at.y) > 60.0 or a.y > .6:
				continue
			var b := points[order[i + 1]]
			var c := points[order[i + 2]]
			if minf(a.x, minf(b.x, c.x)) > at.x or maxf(a.x, maxf(b.x, c.x)) < at.x \
					or minf(a.z, minf(b.z, c.z)) > at.y or maxf(a.z, maxf(b.z, c.z)) < at.y:
				continue
			var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(at.x, 2, at.y), Vector3.DOWN, a, b, c)
			if hit != null and (best.is_empty() or hit.y > best.y):
				best = {"y": hit.y, "tint": part[1][order[i]], "paint": part[3]}
	return best


func _tell(good: bool, what: String) -> void:
	print("SEAM ok   " if good else "SEAM BAD  ", what)
	if not good:
		_bad += 1
