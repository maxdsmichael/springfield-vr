extends Node
## Exercise the actual keypad jumps, rear passage, shop doors, and tour handoff.
var _errors := 0
var _count := 0


func _check(good: bool, what: String) -> void:
	_count += 1
	if not good:
		_errors += 1
		push_error("LANDMARK FAIL " + what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _press(target: Node, code: int) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = true
	target._input(key)


# Exercise the settings path as well as the defaults. At unlimited range
# both the outline and the mesh must stay visible.
func _detail(house: Node) -> void:
	var saved: float = house.distance_lod
	var mesh: GeometryInstance3D
	var stroke: GeometryInstance3D
	var tier := 0.
	for pair: Array in house._distance_lod:
		var item := pair[0] as GeometryInstance3D
		if item.material_override == house.ink_material or item.material_override == house.line_material:
			stroke = item
			tier = pair[1]
		elif item is MeshInstance3D and item.mesh and item.mesh.get_surface_count() == 1:
			mesh = item
		if mesh and stroke:
			break
	_check(mesh != null and stroke != null, "small objects and strokes use distance settings")
	if not mesh or not stroke:
		return
	house.set_distance_lod(.8)
	_check(mesh.visibility_range_end >= 20.8, "small objects stay through a long hallway")
	_check(stroke.visibility_range_end >= 8.79, "strokes stay past the old hard cut")
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		_check(mesh.visibility_range_end_margin > 0 and
			mesh.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF,
			"Forward+ fades props before culling")
	_check(house._ink_ranges.size() <= 3 and house._ink_ranges.has(tier), "shared outline materials")
	for paint: ShaderMaterial in house._ink_ranges[tier]:
		_check(is_equal_approx(paint.get_shader_parameter("ink_end"), stroke.visibility_range_end),
			"ink tapers to its cull distance")
	# The cover and printed pages occupy the same silhouette through
	# the small ground-floor window just east of the entrance.
	var book := house.get_node("school/lesson book") as MeshInstance3D
	_check(book.mesh.get_surface_count() > 1, "lesson book has distinct pages and cover")
	_check(book.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED,
		"opaque cover hides the pages throughout the approach")
	house.set_distance_lod(0.)
	_check(book.visibility_range_end == 0 and book.visibility_range_end_margin == 0,
		"unlimited range resets the book cutoff and hysteresis")
	_check(mesh.visibility_range_end == 0 and stroke.visibility_range_end == 0, "unlimited detail")
	for paint: ShaderMaterial in house._ink_ranges[tier]:
		_check(paint.get_shader_parameter("ink_end") == 0., "no taper at unlimited range")
	house.set_distance_lod(saved)
	var nearest_cut := book.visibility_range_end - book.visibility_range_end_margin
	var center := book.global_transform * book.get_aabb().get_center()
	for eye: Vector3 in [Vector3(-128,1.38,47), Vector3(-127.7,1.46,54)]:
		_check(nearest_cut > eye.distance_to(center), "book stays solid for both directions of the walk")


func _approach(app: Node, pilot: Node) -> void:
	var view: Node = app.house.view
	var school := app.house.get_node("school/StaticBatch") as MeshInstance3D
	_check((school.layers & pilot.camera.cull_mask) != 0, "fixed school interior stays behind glass at distance")
	var block := app.shells.get_node("Windows/Furnishings B2") as MeshInstance3D
	var edge := block.visibility_range_end - block.visibility_range_end_margin - block.mesh.get_aabb().size.length()*.5
	_check(edge >= 68.99, "furniture survives 69 m from the nearest edge")
	for frame: int in [219, 239, 241, 243, 244, 255]:
		pilot.pose(frame)
		view.settle()
		_check(view.drawn.has("room school"), "school interior in view at frame " + str(frame))
		if frame == 219:
			_check(not view.awake.has("school"), "distant school interactions rest")
	pilot.pose(781)
	var wire := pilot._cart.get_node("Wire basket") as MeshInstance3D
	var paper := pilot._cart.get_node("Trolley") as MeshInstance3D
	_check(wire.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "wire grid skips shadow map")
	_check(paper.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "solid groceries still cast")
	_check(paper.get_active_material(0) == preload("res://town/opening/cart.tres"),
		"paper and lettering use the cart's soft rail shadow")
	_check(not app.shells.paint.disable_receive_shadows, "street still receives shadows")


func run(app: Node) -> void:
	await _frames(12)
	var places: Dictionary = app.destinations
	var eye: Camera3D = app.player.head
	_detail(app.house)
	var pilot: Node = app.get_node("Opening")
	var body: CharacterBody3D = app.player.body
	for pair: Array in [[KEY_9,"square"],[KEY_0,"row-03"],[KEY_BRACKETLEFT,"row-02"],
			[KEY_BRACKETRIGHT,"E3-s2"],[KEY_5,"kwik"]]:
		_press(app.travel,pair[0])
		await _frames(41)
		print("ARRIVAL ",pair[1]," ",body.global_position)
		_check(body.global_position.distance_to(places[pair[1]])<.2,pair[1])
	_press(app.travel,KEY_G)
	_check(app.travel._jump<0,"passage only opens at cooler")
	app.travel.jump_to(app.travel.KEYS.find("roof"))
	_check(app.travel._jump<0,"stale VR selection away from cooler")
	app.player.spawn(places.cooler,0)
	await _frames(12)
	app.travel.jump_to(app.travel.KEYS.find("cooler"))
	_check(app.travel._jump<0,"passage direction follows current floor")
	for landing: String in ["roof","cooler"]:
		_press(app.travel,KEY_G)
		await _frames(43)
		print("PASSAGE ",landing," ",body.global_position)
		_check(body.global_position.distance_to(places[landing])<.2,landing)
	var space := body.get_world_3d().direct_space_state
	var sweep := PhysicsShapeQueryParameters3D.new()
	sweep.collision_mask = Layers.WORLD | Layers.FURNITURE | Layers.STEPS | Layers.DOORS
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.74
	capsule.radius = .207
	sweep.shape = capsule
	for path: PackedVector2Array in [
			PackedVector2Array([Vector2(99,85),Vector2(99,82.4),Vector2(91.85,82.4),
					Vector2(91.85,79.46),Vector2(99,79.46),Vector2(99,76.11),Vector2(102.42,76.11),
					Vector2(102.42,82.2),Vector2(105.03,82.2),Vector2(105.03,76.11)]),
			PackedVector2Array([Vector2(-150,7),Vector2(-150,3.095),Vector2(-156,3.095)]),
			PackedVector2Array([Vector2(100,6),Vector2(100,1.57),Vector2(100,-2.21),
					Vector2(104.66,-2.21),Vector2(105.12,-3)]),
			PackedVector2Array([Vector2(-104.5,8.6),Vector2(-104.5,4.35)]),
			PackedVector2Array([Vector2(-104.5,4.35),Vector2(-104.5,-5.9)]),
			PackedVector2Array([Vector2(-128,43),Vector2(-128,23.3)])]:
		for j in range(1,path.size()):
			var start := path[j-1]
			var end := path[j]
			var n := ceili(start.distance_to(end)/.137)
			for i in n+1:
				var point := start.lerp(end,i/float(n))
				var church := point.x == -104.5
				sweep.transform.origin = Vector3(point.x,.681 if church else .593,point.y)
				var obstacles := space.intersect_shape(sweep,1)
				if not obstacles.is_empty():
					_check(false,"obstructed at %s by %s" % [point,obstacles[0].collider.name])
					break
			_count += 1
	app.player.spawn(Vector3(-104.5,-.34,6.36),0)
	await _frames(42)
	_check(app.get_node("Entrances").opened["row-03"],"church opens")
	app.player.spawn(Vector3(-104.5,-.26,-4.5),0)
	await _frames(100)
	_check(not app.get_node("Entrances").opened["row-03"],"church closes behind player")
	var start_position := body.global_position
	_press(pilot,KEY_F9)
	await _frames(4)
	_check(pilot.active and pilot.camera.is_current(),"F9 starts")
	_check(pilot._cards._fade.is_visible_in_tree(),"desktop fade starts black")
	_press(pilot,KEY_ESCAPE)
	_check(not pilot._cards._fade.is_visible_in_tree(),"abort during title clears matte")
	_press(pilot,KEY_F9)
	pilot.pose(36.)
	_check(pilot._cards._fade.color.a < .001,"title fade clear at 36")
	_approach(app, pilot)
	pilot.pose(1103.)
	_check(pilot._rod.visible,"capsule appears before toss")
	pilot.pose(1154.)
	_check(pilot._rod.visible and pilot._rod.position.y > -.34, "capsule touches down over grate")
	for frame: int in pilot.CUTS:
		pilot.pose(frame)
		_check(pilot.camera.global_transform.is_finite(),"camera at "+str(frame))
		if frame == 1297:
			_check(pilot.camera.position.x>120,"wheel on the first cut frame")
		if frame == 1454:
			_check(pilot.camera.position.x<10,"house on the first cut frame")
	_press(pilot,KEY_ESCAPE)
	await _frames(5)
	_check(not pilot.active and eye.is_current(),"escape restores player camera")
	_check(body.global_position.distance_to(start_position)<.05,"tour leaves feet in place")
	_press(app.travel, KEY_9)
	await _frames(41)
	_check(body.global_position.distance_to(places.square)<.2 and app.car.visible, "travel after tour")
	print("LANDMARK CHECKS ",_count," failures ",_errors)
	if _errors:
		get_tree().quit(1)
