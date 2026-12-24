# Nobody should be able to point at the ground and say where number 742 begins. Look at both sides of
# every old join. The mesh says what lies on top there: the same paint, the same colour, the same level.
# With a screen it also photographs each join from above in four kinds of weather and compares the halves.
#   headless:  test it like the other town tests
#   pictures:  the same without --headless, and --pictures <folder> to keep them
extends Node

const Home := preload("res://town/home/home.gd")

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
	for bay in app.house.bays:
		var glass: Vector3 = bay.center.global_position
		_tell(app.weather.cover.under_roof(glass) and not app.weather.cover.under_roof(glass + Vector3(0, 0, .29)), "the hood of the %s bay keeps the rain off, and only there" % bay.room)
	_garden(app)
	_barbecue(app)
	await _snow(app)
	if DisplayServer.get_name() != "headless":
		await _pictures(app)
	print("HOME SEAM: ", "%d wrong" % _bad if _bad else "all the same")
	if _bad:
		get_tree().quit(1)
		await get_tree().create_timer(60).timeout   # the shot runner would quit with 0 once this returns
	get_tree().quit()


# Its plants are the town's. The house's own stay as something to bump into and to throw snow at.
func _garden(app: Node) -> void:
	var beds: Node = app.landscape.get_node("Garden of 742")
	var paints := {}
	var hedges := 0
	for patch: MultiMeshInstance3D in beds.find_children("*", "MultiMeshInstance3D", false, false):
		paints[patch.material_override] = true
		if patch.name.begins_with("hedge"):
			hedges += patch.multimesh.instance_count
	_tell(paints.size() == 1 and paints.has(app.landscape.FLORA.material()) and hedges > 20, "742's garden wears the paint of its neighbours'")
	var garden: RefCounted = app.landscape.garden
	for label: String in garden.LAWN_TREES.keys() + garden.KEPT_TREES.keys() + garden.HEDGES:
		var old: Node3D = app.house.find_child(label, true, false)
		_tell(old != null and not old.is_visible_in_tree(), "%s: out of sight" % label)
		if old:
			var middle: Vector3 = old.global_transform * old.get_aabb().get_center()
			if not label in garden.HEDGES:
				middle = app.house.find_child(label + " trunk", true, false).global_position
			middle.y = .1
			var ray := PhysicsRayQueryParameters3D.create(middle + Vector3(1.2, 0, 1.2), middle)
			_tell(not get_viewport().world_3d.direct_space_state.intersect_ray(ray).is_empty(), "%s: still solid" % label)
	# The west hedge is wider than the gap to the house next door, and its hall has walls 2 cm thick.
	var hedge := app.house.get_node("front-porch/west side hedge") as MeshInstance3D
	var box := hedge.global_transform * hedge.get_aabb()
	var hall: Rect2 = app.lots[app.index["flanders"]].rect
	_tell(box.position.z > hall.end.y + .05 and box.end.z > 11.0, "the west hedge ends in front of the house next door (%.2f and %.2f)" % [box.position.z, hall.end.y])
	for label: String in garden.BUSHES:
		var bush := app.house.find_child(label, true, false) as MeshInstance3D
		_tell(bush != null and bush.is_visible_in_tree() and bush.get_active_material(0) == garden.paint, "%s: in the town's paint" % label)
		_tell(not app.landscape._coated.has(bush), "%s: no second film of rain on it" % label)


# The map of the roofs knows nothing as small as a barbecue. No snow falls on the pan under its bowl, and some on its coals.
func _barbecue(app: Node) -> void:
	var grill: MeshInstance3D = app.house.get_node("back-yard/barbecue")
	var dry: Vector2 = app.landscape._coated[grill].get_shader_parameter("bowl")
	var pan := 0
	for s in grill.mesh.get_surface_count():
		var arrays := grill.mesh.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in points.size():
			var p := grill.global_transform * points[i]
			p -= Vector3(grill.global_position.x, -.34, grill.global_position.z)
			if (grill.global_basis * normals[i]).normalized().y > .6 and p.y > .42 and p.y < dry.y and Vector2(p.x, p.z).length() < dry.x:
				pan += 1
	var coals: Node3D = grill.get_node("CharcoalBed/AshBed")
	_tell(pan > 200 and coals.global_position.y + .34 > dry.y, "the bowl of the barbecue keeps the snow off its pan (%d points)" % pan)
	for thing: String in Home.SHELTERED:
		var mesh: Node = app.house.find_child(thing, true, false)
		_tell(mesh != null and not app.landscape._coated.has(mesh), "no weather in there: " + thing)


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
	# Hit a tree on the lawn and its snow comes down, on the drawn tree as well.
	var branches: RefCounted = app.weather.snow_play.trees
	for tree: RefCounted in branches.trees:
		tree.show(branches.COVER[branches.level])
	branches.shake(branches.trees[0].leaves.get_center(), 6.0, app.weather.snow_play)
	var kind: StringName = app.landscape.garden.LAWN_TREES["west lawn tree"][0]
	var crown: MultiMeshInstance3D = app.landscape.get_node("Garden of 742").find_child("%s *" % kind, false, false)
	# Without a screen Godot forgets what a MultiMesh is told.
	if DisplayServer.get_name() != "headless":
		var traits := crown.multimesh.get_instance_custom_data(0)
		_tell(traits.a > .5 and is_zero_approx(traits.b), "snow comes off without shortening the west lawn tree's viewing distance")
	app.weather.configure("clear", "summer")


func _pictures(app: Node) -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[args.find("--pictures") + 1] if "--pictures" in args else ""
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
			# Sample immediately across the lot line. A puddle's edge or a snow
			# drift half a metre away says nothing about a break at the join.
			var strip := maxi(2, roundi(tall * APART / camera.size))
			var band := Rect2i(picture.get_width() / 2 - tall / 3, tall / 2 - strip, tall * 2 / 3, strip)
			var out := _mean(picture, band)
			band.position.y = tall / 2
			var home := _mean(picture, band)
			if folder:
				picture.save_png(folder.path_join("%s %s %s.png" % [sky[1], sky[0], join[0]]))
			_tell(_far(out, home) < SEEN, "%s %s, %s: %s and %s, %.3f apart" % [sky[1], sky[0], join[0],
					home.to_html(false), out.to_html(false), _far(out, home)])


func _mean(picture: Image, band: Rect2i) -> Color:
	var part := picture.get_region(band)
	var sum := Color(0, 0, 0)
	var n := 0
	for y in band.size.y:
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
