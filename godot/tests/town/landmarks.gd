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
	var sun: DirectionalLight3D = app.sun
	var reach := sun.directional_shadow_max_distance
	_check(sun.shadow_enabled and sun.shadow_opacity == 1.0 and reach >= 62.0,
		"the approach keeps full-strength sunlight shadows across the street")
	if RenderingServer.get_current_rendering_method() == "forward_plus" and app.settings.value("detail") == "high":
		_check(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			and sun.directional_shadow_blend_splits, "shadow detail blends through all four ranges")
		_check(sun.directional_shadow_split_1 * reach < 6.0 and sun.directional_shadow_split_2 * reach < 15.0
			and sun.directional_shadow_split_3 * reach < 33.0, "fine shadows cover the doorway and school approach")


# Test the curved instrument itself. A single point at its origin misses
# both the neck against the fixed leaf and the bell against the swinging one.
func _solo_clearance(pilot: Node) -> void:
	var sax: MeshInstance3D = pilot._cues._sax.get_node("Solo")
	var vertices: PackedVector3Array = sax.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var clear := true
	var framed := true
	for frame in range(996, 1045):
		pilot.pose(frame)
		var camera: Camera3D = pilot.camera
		var inverse := camera.global_transform.affine_inverse()
		var slope := tan(deg_to_rad(camera.fov) * .5)
		# At the cut the edges of a 3440x1440 image should land inside
		# the passage mouth, without revealing the other sax on its chair.
		if frame == 996:
			for side in [-1, 1]:
				var ray := camera.global_basis * Vector3(side * slope * 3440. / 1440., 0, -1)
				var eye := camera.global_position
				var z := eye.z + (-133.44 - eye.x) * ray.z / ray.x
				_check(z > -8.60 and z < -6.50, "wide solo shot framed by the passage")
		var points := sax.global_transform * vertices
		for point in points:
			var p := inverse * point
			framed = framed and maxf(absf(p.x) * .75, absf(p.y)) < -p.z * slope
			if point.x < -130.20:
				clear = clear and point.z > -8.60 and point.z < -6.50
		if frame >= 1030:
			for leaf: Hinge in pilot._doors:
				var panel := leaf.part as MeshInstance3D
				var box := panel.get_aabb().grow(.01)
				var local := panel.global_transform.affine_inverse()
				for point in points:
					clear = clear and not box.has_point(local * point)
	_check(framed and not vertices.is_empty(), "whole horn stays in the shot from 4:3 up")
	_check(clear, "bell and neck clear the passage and both door leaves")


# Exercise discontinuous seeks too. A cut must not depend on whether
# the player saw the previous shot or arrived here from a later one.
func _opening_cues(pilot: Node) -> void:
	var cues: Node3D = pilot._cues
	pilot.pose(306.)
	_check(pilot._lesson.is_visible_in_tree(), "lesson already in place through the window")
	var glass_paint: ShaderMaterial = pilot._app.shells.lights.glazing
	pilot.pose(319.)
	_check(glass_paint.get_shader_parameter("camera_pass") == true, "ease glass as the lens crosses it")
	pilot.pose(415.)
	_check(glass_paint.get_shader_parameter("camera_pass") == false, "restore normal glass on cut")
	var resting: float = pilot._lesson._hammer.rotation.z
	pilot.pose(416.)
	_check(pilot._lesson._hammer.rotation.z > resting, "hammer strikes on the school bell")
	# Check the narrower 4:3 picture even on the square headless viewport.
	var camera: Camera3D = pilot.camera
	var slope := tan(deg_to_rad(camera.fov) * .5)
	for part: Node3D in [pilot._lesson._hammer, pilot._lesson._minute]:
		var p := camera.to_local(part.global_position)
		_check(maxf((absf(p.x) + .27) * .75, absf(p.y) + .27) < -p.z * slope,
				"hall bell and clock framed at the strike")
	var entry: Node3D = pilot._entry.get_child(0)
	var live_angle := entry.rotation.y
	pilot.pose(476.)
	var glass: Node3D = entry.get_node("Glass")
	_check(is_zero_approx(entry.rotation.y - live_angle) and
		absf(glass.rotation.y + live_angle) > deg_to_rad(75.) and
		is_equal_approx(glass.rotation.y, entry.get_node("Joinery").rotation.y),
		"street doors open together ahead of the board without moving the live hinge")
	pilot.pose(482.)
	var approach: Vector3 = pilot._board.position
	_check(pilot._board.is_visible_in_tree(), "skateboard already rolling out through the doors")
	pilot.pose(483.)
	_check(absf(pilot._board.position.z - approach.z - .142) < .001, "continuous roll into the kick")
	pilot.pose(502.99)
	var eye: Vector3 = pilot.camera.position
	var lens: float = pilot.camera.fov
	pilot.pose(503.)
	_check(eye.distance_to(pilot.camera.position) < .01 and absf(lens-pilot.camera.fov) < .01,
		"continuous camera and lens across the skateboard jump")
	pilot.pose(519.)
	_check(absf(pilot._board.position.y+.205)<.05, "wheels return to the pavement")
	pilot.pose(735.)
	_check(is_zero_approx(glass.rotation.y) and is_zero_approx(entry.get_node("Joinery").rotation.y),
		"cut restores street doors")
	_check(cues._display.visible and cues._beam.visible and not cues._gag.visible,
		"first scan leaves the ordinary display in frame")
	pilot.pose(741.)
	_check(cues._gag.visible and cues._beam.visible and not cues._display.visible,
		"second scan replaces the subtotal")
	var pose_on_belt: Transform3D = cues._pacifier.transform
	pilot.pose(746.)
	_check(not cues._display.visible and not cues._gag.visible, "total before the cart cut")
	pilot.pose(747.)
	_check(pilot._bag.position.y > 2.0, "the second bag has not landed")
	pilot.pose(774.)
	_check(pilot._bag.position.y < .056, "paper bag touches down on the wire shelf")
	_solo_clearance(pilot)
	pilot.pose(1011.)
	_check(cues._sax.visible and not cues._baton.visible, "sax exits after the downbeat")
	var sax: Vector3 = cues._sax.global_position
	_check(Rect2(-133.44, -8.60, 3.12, 2.10).has_point(Vector2(sax.x, sax.z)),
		"the solo goes between the music room's real passage walls")
	_check(pilot._doors.size() == 2, "pair of working music doors")
	for door: Hinge in pilot._doors:
		_check(door.part.global_transform.is_equal_approx(door._rest), "exit begins with both leaves shut")
	pilot.pose(1040.)
	for door: Hinge in pilot._doors:
		var south := door.part.name == "moving music door south"
		_check(door.part.global_transform.is_equal_approx(door._rest) != south, "right leaf opens for the solo")
		_check((door.angle() < .02) == south, "tour never moves the physical door")
	_check(cues._sax.global_position.x > -130.2, "solo reaches the locker hall")
	var view: RoomView = pilot._app.house.view
	var opening: float = pilot._drive._opener.opening
	pilot.pose(1438.)
	_check(view._held.has("room garage") and view.staged_shutter == null,
		"garage is queued during the pan without operating the shutter")
	pilot.pose(1484.)
	_check(not view._early.has("room garage"), "a direct seek finishes the garage before drawing")
	_check(view.drawn.has("room garage"), "garage is furnished before the shutter reveals it")
	_check(pilot._board.visible and pilot._board.position.y > -.21, "driveway approach before lift-off")
	pilot.pose(62.595*pilot.RATE)
	_check(pilot._board.position.is_equal_approx(Vector3(15.09,1.645,6.39)), "roof strike on cue")
	pilot.pose(63.125*pilot.RATE)
	_check(absf(pilot._board.position.y+.027) < .001, "driveway strike on cue")
	pilot.pose(1501.)
	_check(not pilot.camera.is_position_in_frustum(cues._sax.global_position), "the bicycle is still out of the picture")
	for door: Hinge in pilot._doors:
		_check(door.part.global_transform.is_equal_approx(door.body.global_transform), "live leaf restored on cut")
	_check(pilot._board.visible and pilot._board.position.y >= 1.5, "board on the car roof")
	pilot.pose(1542.)
	_check(cues._cycle.visible, "music ride crosses the drive")
	pilot.pose(1594.)
	_check(view.drawn.has("room garage") and pilot._drive._opener.opening == opening,
		"the hood camera sees the tools before crossing without moving the motor")
	pilot.pose(1721.)
	_check(view.staged_shutter == null, "couch cut restores ordinary shutter visibility")
	_check(cues._board.visible and cues._sax.visible and cues._bundle.visible and
		cues._rod.visible and cues._pacifier.visible, "five objects land for the couch gag")
	var garden: Hinge = pilot._patio
	var turned := (garden.part.global_basis * garden._rest.basis.inverse()).get_rotation_quaternion().get_angle()
	_check(absf(turned - absf(garden.high)) < .01, "the back door is open for the props")
	pilot.pose(741.)
	_check(cues._pacifier.transform.is_equal_approx(pose_on_belt) and not cues._sax.visible
		and not cues._cycle.visible and not pilot._drive._driveway, "seeking back resets staged props")
	pilot.pose(1726.)
	_check(not cues._gag.visible and not cues._pacifier.visible, "no overlays during credits")
	_check(garden.part.global_transform.is_equal_approx(garden.body.global_transform), "the back door is given back at the cut")
	var ident: MeshInstance3D = pilot._cards._credit[0]
	var closing: MeshInstance3D = pilot._cards._credit[1]
	var ident_paint: ShaderMaterial = ident.material_override
	var closing_paint: ShaderMaterial = closing.material_override
	_check(ident.mesh == closing.mesh and ident.transform == closing.transform and
		ident.mesh.get_aabb().size.z > .2, "both cues share one convex picture tube")
	for picture: ShaderMaterial in [ident_paint, closing_paint]:
		var video := picture.get_shader_parameter(&"tex") as ViewportTexture
		_check(picture.shader == preload("res://shaders/tv_screen.gdshader") and
			picture.get_shader_parameter(&"mode") == 1 and video != null and
			video.get_size() == Vector2(1280, 960), "credit is a 4:3 frame on the house TV material")
	_check(ident_paint.get_shader_parameter(&"tex") != closing_paint.get_shader_parameter(&"tex"),
		"the final line has its own still frame")
	var tv_pose: Transform3D = pilot.camera.global_transform
	for frame in [1726, 1809, 1810, 1884, 1726]:
		pilot.pose(frame)
		var last: bool = frame >= 1810
		_check(pilot.camera.global_transform.is_equal_approx(tv_pose) and
			ident.is_visible_in_tree() != last and closing.is_visible_in_tree() == last,
			"television holds still and shows one cue at frame %d" % frame)


func _music_prints(shells: Node3D) -> void:
	var sheets := shells.get_node_or_null("Music room prints") as MeshInstance3D
	_check(sheets != null and sheets.mesh != null and sheets.mesh.get_surface_count() == 1,
		"music prints share one surface")
	if not sheets or not sheets.mesh:
		return
	var paint := sheets.get_active_material(0) as StandardMaterial3D
	_check(paint != null and paint.albedo_texture != null and
		paint.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
		"printed notes stay readable at grazing angles")
	# The south and north walls of the music passage face each other.
	# Each sheet is two triangles, including its letters, border and notes.
	var points := sheets.mesh.get_faces()
	var stand := preload("res://town/opening/music.gd").ROOM * Transform3D(
		Basis(Vector3.RIGHT,-1.083), Vector3(0,1.154,-4.33))
	var local := stand.affine_inverse()
	var score := 0
	for point in points:
		var p: Vector3 = local * point
		if absf(p.x) < .52 and absf(p.y) < .29 and absf(p.z-.0045) < .0001:
			score += 1
	_check(score == 12, "two flat pages on the conductor's stand")
	for wall: float in [-6.50, -8.60]:
		var into_hall := 1.0 if wall == -8.60 else -1.0
		var count := 0
		var flush := true
		for point in points:
			if absf(point.z - wall) < .1:
				count += 1
				flush = flush and absf(point.z - wall - into_hall*.0015) < .0001
		_check(count == (18 if wall == -6.50 else 12) and flush,
			"one flat print per sheet on the wall at " + str(wall))


func _grocery_lights(app: Node) -> void:
	var circuit: Node3D = app.accents.get_node_or_null("Grocery fluorescents")
	_check(circuit != null, "grocery light circuit")
	if not circuit:
		return
	var panels := circuit.get_node_or_null("Diffusers") as MeshInstance3D
	_check(panels != null and panels.mesh.get_faces().size() == 18*6, "three rows of six diffusers")
	var centers := preload("res://town/opening/grocery.gd").fixtures()
	var count := 0
	for source in circuit.get_children():
		if source is SpotLight3D:
			var at: Vector3 = source.position + Vector3.UP*.08
			if (centers.has(at) and source.light_energy > 0 and source.spot_range > at.y
					and -source.basis.z.dot(Vector3.DOWN) > .999):
				centers.remove_at(centers.find(at))
				count += 1
	_check(count == 18 and centers.is_empty(), "each housing lights the floor from below its louvres")
	var lot: Dictionary = app.lots[app.index["E3-s2"]]
	_check(circuit.global_position.is_equal_approx(Vector3(lot.rect.get_center().x,lot.floor,lot.rect.end.y)),
		"light bank aligned with the south-facing shop")
	for powered: bool in [false, true]:
		app.grid.set_power(lot.block, powered)
		var matched := true
		for child in circuit.get_children():
			matched = matched and child.is_visible_in_tree() == powered
		_check(matched, "grocery lights and diffusers follow district power " + str(powered))


# The bell in the school's hall rings once, soon after you come in, as long as the block has power.
func _hall_bell(app: Node, lesson: Node) -> void:
	var block: String = app.lots[app.index.school].block
	var hammer: Node3D = lesson._hammer
	var resting := hammer.rotation.z
	var come := func() -> void:
		app.player.spawn(Vector3(-128, -.34, 12), 0)
		await _frames(20)
		app.player.spawn(Vector3(-128, -.34, 1), 0)
		await _frames(ceili(72 * lesson.COMING) + 30)
	app.grid.set_power(block, false)
	await come.call()
	_check(not lesson._gong.playing, "without power the hall bell is still")
	app.grid.set_power(block, true)
	await come.call()
	_check(lesson._gong.playing and hammer.rotation.z > .3, "the hall bell rings for whoever comes in")
	app.grid.set_power(block, false)
	_check(not lesson._gong.playing and hammer.rotation.z == resting, "a power cut stops it")
	app.grid.set_power(block, true)
	await come.call()
	_check(not lesson._gong.playing, "then it keeps its peace for a while")


func run(app: Node) -> void:
	await _frames(12)
	await _hall_bell(app, app.get_node("Opening")._lesson)
	_music_prints(app.shells)
	_grocery_lights(app)
	var places: Dictionary = app.destinations
	var eye: Camera3D = app.player.head
	_detail(app.house)
	var pilot: Node = app.get_node("Opening")
	var body: CharacterBody3D = app.player.body
	var footprint: Rect2 = app.lots[app.index.school].rect
	_check(footprint.has_point(Vector2(places.music.x,places.music.z)), "music room is inside Elementary")
	# Every instrument, chair and stand shares one draw, and this is its budget.
	var band: ArrayMesh = (app.shells.get_node("School band") as MeshInstance3D).mesh
	_check(band.get_surface_count() == 1 and band.surface_get_array_index_len(0) < 65000 * 3,
		"the school band is one mesh within its triangle budget")
	# An aisle parts the steps. A foot reaching over it would hang in the air.
	var astray := 0
	for p: Vector3 in band.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		astray += int(absf(p.x + 134.66) < .62 and p.z > -4.43)
	_check(astray == 0, "no foot of the band stands past the edge of its step")
	# The front wall of the church is 17 cm thick. The porch leans on it from outside and must end inside it, or it hangs
	# in the nave. Only the frame of the doors, below it, shows on both sides.
	var into_nave: Transform3D = (app.get_node("Entrances/row-03") as Node3D).global_transform.affine_inverse()
	var front := into_nave.affine_inverse() * AABB(Vector3(-2.5,3.9,-.4),Vector3(5,2,.8))
	var through := 0
	for mesh: MeshInstance3D in app.shells.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh and front.intersects(mesh.global_transform * mesh.get_aabb()):
			var points := into_nave * mesh.global_transform * mesh.mesh.get_faces()
			for i in range(0,points.size(),3):
				var near := minf(points[i].z,minf(points[i+1].z,points[i+2].z))
				var far := maxf(points[i].z,maxf(points[i+1].z,points[i+2].z))
				through += int(near < -.18 and far > .03 and near > -3. and points[i].y > 3.9 and points[i].y < 5.9 and absf(points[i].x) < 2.5)
	_check(through == 0, "the porch stays out of the church (%d)" % through)
	_check(not places.has("row-02"), "old street destination retired")
	for pair: Array in [[KEY_9,"square"],[KEY_0,"row-03"],[KEY_BRACKETLEFT,"music"],
			[KEY_BRACKETRIGHT,"E3-s2"],[KEY_5,"kwik"]]:
		_press(app.travel,pair[0])
		await _frames(41)
		print("ARRIVAL ",pair[1]," ",body.global_position)
		_check(body.global_position.distance_to(places[pair[1]])<.2,pair[1])
		if pair[1] == "music":
			_check(eye.global_basis.z.z < -.9, "music arrival faces the risers")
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
	# From the middle seat the back wall and corridor wall must be solid at both heights.
	for height in [.59, 2.2]:
		for across: PackedVector3Array in [
				PackedVector3Array([Vector3(-117.6,height,-.74), Vector3(-116.7,height,-.74)]),
				PackedVector3Array([Vector3(-123.9,height,-6.2), Vector3(-123.9,height,-6.9)])]:
			var ray := PhysicsRayQueryParameters3D.create(across[0], across[1], Layers.WORLD | Layers.FURNITURE)
			_check(not space.intersect_ray(ray).is_empty(), "solid classroom wall at " + str(across[0]))
	# The oak pair to the cubby corridor starts shut. Open it for its walk.
	var oak: Array[Hinge] = []
	for side: String in ["south", "north"]:
		for child in app.house.get_node("school/corridor doors/moving corridor door " + side).get_children():
			if child is Hinge:
				oak.append(child)
	sweep.transform.origin = Vector3(-125.82,.593,-8.27)
	_check(oak.size() == 2 and not space.intersect_shape(sweep,1).is_empty(), "shut corridor doors stop a walker")
	for door in oak:
		door.set_angle(door.high)
	await _frames(2)
	for path: PackedVector2Array in [
			PackedVector2Array([Vector2(99,85),Vector2(99,82.4),Vector2(91.85,82.4),
					Vector2(91.85,79.46),Vector2(99,79.46),Vector2(99,76.11),Vector2(102.42,76.11),
					Vector2(102.42,82.2),Vector2(105.03,82.2),Vector2(105.03,76.11)]),
			PackedVector2Array([Vector2(-128,4.35),Vector2(-128,-8.07),Vector2(-134.91,-8.07),
					Vector2(-134.91,-6.32),Vector2(-135.65,-6.32),Vector2(-135.65,-4.9),
					Vector2(-134.66,-4.9),Vector2(-134.66,.25)]),
			PackedVector2Array([Vector2(-128,2.34),Vector2(-131.7,2.34),Vector2(-134.5,2.0),
					Vector2(-135.9,2.0),Vector2(-135.9,4.1)]),
			# Turn from the cubby corridor through the working classroom door and walk the right aisle.
			PackedVector2Array([Vector2(-128,-8.27), Vector2(-125.04,-8.27), Vector2(-125.04,-5.1),
					Vector2(-118.15,-5.1)]),
			PackedVector2Array([Vector2(-128,-8.27),Vector2(-117.55,-8.3)]),
			# In past the till, then right round the drinks island.
			PackedVector2Array([Vector2(100,6),Vector2(100,1.57),Vector2(100,-.75),
					Vector2(104.66,-.75),Vector2(105.12,-3),Vector2(104.66,-4.1),
					Vector2(100,-4.1),Vector2(100,-.75)]),
			PackedVector2Array([Vector2(-72.0,8.6),Vector2(-72.0,4.35)]),
			PackedVector2Array([Vector2(-72.0,4.35),Vector2(-72.0,-5.9)]),
			PackedVector2Array([Vector2(-128,43),Vector2(-128,23.3)])]:
		for j in range(1,path.size()):
			var start := path[j-1]
			var end := path[j]
			var n := ceili(start.distance_to(end)/.137)
			for i in n+1:
				var point := start.lerp(end,i/float(n))
				var church := point.x == -72.0
				sweep.transform.origin = Vector3(point.x,.681 if church else .593,point.y)
				var obstacles := space.intersect_shape(sweep,1)
				if not obstacles.is_empty():
					_check(false,"obstructed at %s by %s" % [point,obstacles[0].collider.name])
					break
			_count += 1
	for door in oak:
		door.set_angle(0.)
	# The horn's solid shape is wider than its brass. Its cradle must hold it up when physics wakes it.
	var horn: Carried = app.house.get_node("school/music saxophone").get_meta("carried")
	horn.body.freeze = false
	await _frames(72)
	_check(horn.body.global_basis.y.angle_to(Vector3.UP) < .1, "music saxophone stands in its cradle")
	horn.tidy()
	app.player.spawn(Vector3(-72.0,-.34,6.36),0)
	await _frames(42)
	_check(app.get_node("Entrances").opened["row-03"],"church opens")
	app.player.spawn(Vector3(-72.0,-.26,-4.5),0)
	await _frames(100)
	_check(not app.get_node("Entrances").opened["row-03"],"church closes behind player")
	var start_position := body.global_position
	var play: Node = pilot.playback
	var left := Hands.model(app.player.left)
	var right := Hands.model(app.player.right)
	var was_visible := left.visible
	left.hide()
	var right_visible := right.visible
	pilot.begin(true)
	_check(not left.visible and not right.visible, "desktop film hides the stationary hands")
	_check(pilot._app.house.view.window_tiers == "film", "the house shows its real rooms from across the street")
	pilot.pose(741.)
	await _frames(2)
	_check(pilot.active and not pilot.is_processing() and pilot._cues._gag.visible,
		"manual capture stays on its requested frame")
	_check(not play._music.playing and not play.running(), "manual capture is silent")
	pilot.pose(478.)
	pilot.finish()
	_check(not left.visible and right.visible == right_visible, "film restores only the hands it hid")
	left.visible = was_visible
	_check(pilot._app.house.view.window_tiers == "street", "and only for the film")
	for i in 2:
		var leaf: Node3D = pilot._entry.get_child(i)
		_check(is_zero_approx(leaf.get_node("Joinery").rotation.y) and
			is_zero_approx(leaf.get_node("Glass").rotation.y), "stopping during the exit releases both doors")
	pilot.begin(true)
	pilot.pose(319.)
	pilot.finish()
	_check(app.shells.lights.glazing.get_shader_parameter("camera_pass") == false,
		"stopping at the window restores the player's reflections")
	var recording: Media.Ahead = play._find_track()
	var with_sound := recording != null
	if recording:
		recording.take()
	_press(pilot,KEY_F9)
	_check(pilot.active and pilot.camera.is_current() and get_tree().paused,"F9 starts")
	_check(pilot._cards._fade.is_visible_in_tree(),"desktop fade starts black")
	# By the clock: a fast computer draws hundreds of frames before the lights are down.
	var patience := Time.get_ticks_msec() + 5000
	while play.seconds <= .05 and Time.get_ticks_msec() < patience:
		await get_tree().process_frame
	_check(play.seconds > 0. and play._music.playing == with_sound,
		"real time uses the private track when present and advances without it")
	if with_sound and not AudioServer.is_bus_mute(0):
		_check(AudioServer.is_bus_solo(play._mix), "town sounds leave the opening mix clear")
	_press(pilot,KEY_ESCAPE)
	patience = Time.get_ticks_msec() + 5000
	while play._phase != play.Phase.REST and Time.get_ticks_msec() < patience:
		await get_tree().process_frame
	_check(not play._music.playing and not get_tree().paused, "escape stops the track and resumes the town")
	_check(not pilot._cards._fade.is_visible_in_tree(),"abort during title clears matte")
	_press(pilot,KEY_F9)
	_check(pilot.active and play.seconds == 0., "restart returns to the first frame")
	_press(pilot,KEY_F9)
	_check(not pilot.active and not play._music.playing,
		"second F9 stops both picture and sound")
	_check(not AudioServer.is_bus_solo(play._mix), "normal game audio returns")
	_press(pilot,KEY_F9)
	pilot.pose(36.)
	_check(pilot._cards._fade.color.a < .001,"title fade clear at 36")
	_approach(app, pilot)
	_opening_cues(pilot)
	pilot.pose(1103.)
	_check(pilot._rod.visible,"capsule appears before toss")
	pilot.pose(1154.)
	_check(pilot._rod.visible and pilot._rod.position.y > -.34, "capsule touches down over grate")
	for frame: int in pilot.CUTS:
		pilot.pose(frame)
		_check(pilot.camera.global_transform.is_finite(),"camera at "+str(frame))
		if frame in [839,935,996]:
			var camera_at: Vector3 = pilot.camera.global_position
			_check(footprint.has_point(Vector2(camera_at.x,camera_at.z)) and camera_at.x < -130.3,
				"rehearsal camera stays in the school west wing")
		if frame == 1297:
			_check(pilot.camera.position.x>120,"wheel on the first cut frame")
		if frame == 1454:
			_check(pilot.camera.position.x<10,"house on the first cut frame")
	pilot.pose(1039.)
	_press(pilot,KEY_ESCAPE)
	for door: Hinge in pilot._doors:
		_check(door.part.global_transform.is_equal_approx(door.body.global_transform), "abort restores doors")
	await _frames(5)
	_check(not pilot.active and eye.is_current(),"escape restores player camera")
	_check(body.global_position.distance_to(start_position)<.05,"tour leaves feet in place")
	_press(app.travel, KEY_9)
	await _frames(41)
	_check(body.global_position.distance_to(places.square)<.2 and app.car.visible, "travel after tour")
	for id: String in ["flanders","milhouse","row-02"]:
		var door: Vector3 = app.lots[app.index[id]].entry
		_check(app.weather.cover.under_roof(door+Vector3(0,1.7,1.)),"the porch keeps rain off at "+id)
		_check(not app.weather.cover.under_roof(door+Vector3(0,1.7,3.)),"rain falls on the walk at "+id)
	print("LANDMARK CHECKS ",_count," failures ",_errors)
	if _errors:
		get_tree().quit(1)
