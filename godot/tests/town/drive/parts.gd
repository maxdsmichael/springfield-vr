# What moves in the two family cars: every part is there by its name and in its place, whoever drew it. Who draws a new
# body or a new cabin runs this too. Then the wheels that were cut out of the body, their paint and their dirt, the
# horn under a fingertip while its wheel is turned, a hand on the rim, and a door taken from inside.
# --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/drive/parts.gd
extends "res://tests/town/drive/hands.gd"

const CarWash := preload("res://lib/car_wash.gd")
# Metres in the car's own frame (x right, y up, -z ahead). None: only the name counts.
const PLACES := {
	"steering wheel": Vector3(-.42, .813, -.381),
	"steering column": null,
	"steering wheel/moving car horn": null,
	"gear lever": null,
	"speed needle": null,
	"gear pointer": null,
	"gas pedal": null,
	"brake pedal": null,
	"road wheel front left": Vector3(-.834, .322, -1.427),
	"road wheel front right": Vector3(.834, .322, -1.427),
	"road wheel rear left": Vector3(-.834, .322, 1.554),
	"road wheel rear right": Vector3(.834, .322, 1.554),
	"road wheel front left/tyre": null,
	"road wheel front right/tyre": null,
	"road wheel rear left/tyre": null,
	"road wheel rear right/tyre": null,
}
const PULLS := {"front left": Vector3(-.817, .755, -.498), "front right": Vector3(.817, .755, -.498),
		"rear left": Vector3(-.817, .755, .5038), "rear right": Vector3(.817, .755, .5038)}
const FEWEST := 200       # triangles of a tyre
const MOST := 5000        # those drawn for the PC have about 4,500


func run(the_app: Node) -> void:
	await _begin(the_app)
	_check(app.family.size() == 2, "the town has two family cars")
	var spent := 0
	for car: Node3D in app.family:
		spent += car.spent
		_names(car)
		_wheels(car)
		_paints(car)
	print("LOAD both cars %.1f ms" % (spent / 1000.0))
	if OS.get_name() == "macOS":        # where such numbers are measured. A busy PC takes twice as long
		var most := 200 if Stuff.on() else 60      # the bodies drawn for the PC are 60,000 triangles each. Once, at the start
		_check(spent <= most * 1000, "both cars take %.1f ms more to load, at most %d" % [spent / 1000.0, most])
	await _trackers()
	await _light()
	for car: Node3D in app.family:
		await _spray(car)
		await _horn(car)
		await _steer(car)
		await _from_inside(car)
	await _done()


func _names(car: Node3D) -> void:
	for path: String in PLACES:
		var part := car.prop.get_node_or_null(NodePath(path)) as Node3D
		var wanted: Variant = PLACES[path]
		if part == null:
			_check(false, "%s: no part called %s%s" % [car.prop.name, path, " at %s" % wanted if wanted else ""])
		elif wanted:
			_check(part.position.distance_to(wanted) < .002, "%s: %s stands at %s" % [car.prop.name, path, part.position])
	for corner: String in PULLS:
		var door := _door(car, corner)
		var pull := door.part.find_child("inner pull", true, false) as Node3D if door else null
		_check(pull != null, "%s: the %s door has an inner pull" % [car.prop.name, corner])
		if pull:
			var at: Vector3 = car.prop.global_transform.affine_inverse() * pull.global_position
			_check(at.distance_to(PULLS[corner]) < .002 and pull in door.knobs and not pull is VisualInstance3D, "at %s, a hand finds it and nothing is drawn" % at)
	for base: String in ["Car base sedan", "Car base wagon"]:
		_check(app.house._solids.has_node(NodePath(base)), "Solids has " + base)


func _door(car: Node3D, corner: String) -> Door:
	for door: Door in car._one.doors:
		if corner in String(door.part.name):
			return door
	return null


# The body as it was drawn, wheels and all: by the PC's own drawing (lib/pc_detail.gd), or as the room has it.
func _drawn(car: Node3D) -> Mesh:
	var room := String(car._one.get_meta("room").name)
	var title := String(car.prop.name)
	var file := Stuff.model(room) if Stuff.model(room) else "res://generated/%s/room.glb" % room
	var names: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/pc_detail/detail.json")).edges.get(room, {})
	if names.find_key(title):
		title = names.find_key(title)
		file = Stuff.model(room + "-edges") if Stuff.model(room + "-edges") else "res://generated/pc_detail/%s.glb" % room
	var root: Node = load(file).instantiate()
	var mesh := (root.find_child(title, true, false) as MeshInstance3D).mesh
	root.free()
	return mesh


func _wheels(car: Node3D) -> void:
	var title: String = car.prop.name
	var sum := 0
	for tyre: MeshInstance3D in car.tyres:
		var count := tyre.mesh.get_faces().size() / 3
		sum += count
		_check(count >= FEWEST and count <= MOST, "%s: %s has %d triangles" % [title, tyre.get_parent().name, count])
		var box := tyre.mesh.get_aabb()
		var middle := box.get_center()
		_check(Vector2(middle.y, middle.z).length() < .003 and absf(box.size.y - .644) < .006, "and is round about its axle (%.4f, %.4f, %.3f m high)" % [middle.y, middle.z, box.size.y])
		_check(tyre.has_node("InkHull") or tyre.find_children("*", "MeshInstance3D", false, false).size() > 0, "and has its outline")
	if not car.prop.mesh.has_meta("from"):
		return                          # the drawing has them apart already
	var before := _drawn(car).get_faces().size() / 3
	var left_over: PackedVector3Array = car.prop.mesh.get_faces()
	_check(before - left_over.size() / 3 == sum, "%s: the body lost just these: %d of %d triangles, %d are left" % [title, sum, before, left_over.size() / 3])
	var inside := 0
	for i in range(0, left_over.size(), 3):
		for at: Vector3 in [PLACES["road wheel front right"], PLACES["road wheel rear right"]]:
			var all := true
			for k in 3:
				var p := left_over[i + k]
				# The rod of an axle goes from one side to the other. It stays, and ends inside the tyres.
				all = all and Vector2(p.y - at.y, p.z - at.z).length() < .32 and absf(p.x) > .70 and absf(p.x) < .97 and p.x * left_over[i].x > 0
			inside += int(all)
	_check(inside == 0, "and nothing of a wheel stayed in it (%d triangles)" % inside)


# Every surface of the body, the doors and the lids can be dirty and washed, whoever drew it, and a tyre reads the body's own dirt.
func _paints(car: Node3D) -> void:
	var title: String = car.prop.name
	var wash: Node = car._one.wash
	wash._masks_ready()
	for part: MeshInstance3D in wash._coats:
		var panes: Array = part.get_meta("glass_surfaces", [])
		var worn := []
		for i in part.mesh.get_surface_count():
			var paint := part.get_surface_override_material(i) as ShaderMaterial
			_check(_washes(paint, wash._coats[part], CarWash.GLASS_PAINT if i in panes else CarWash.PAINT) and not paint in worn,
					"%s: surface %d of %s wears a paint of its own that shows the dirt" % [title, i, part.name])
			worn.append(paint)
		if Stuff.on():
			_check(part.mesh.get_surface_count() - panes.size() == 1, "%s: %s is one draw beside its glass" % [title, part.name])
		var winds := "door front" in String(part.name)      # that glass is a part of its own, in the door's paint
		_check(panes.size() == int(part == car.prop or "door rear" in String(part.name) or "liftgate" in String(part.name)), "and %d of them is glass" % panes.size())
		if winds:
			var pane := part.get_node_or_null("window glass") as MeshInstance3D
			_check(pane != null and pane.mesh.get_surface_count() == 1 and _washes(pane.get_surface_override_material(0) as ShaderMaterial, wash._coats[part], CarWash.GLASS_PAINT), "%s: the window of %s wears the door's dirt" % [title, part.name])
	for tyre: MeshInstance3D in car.tyres:
		for i in tyre.mesh.get_surface_count():
			_check(_washes(tyre.get_surface_override_material(i) as ShaderMaterial, wash._coats[car.prop], CarWash.PAINT),
					"%s: %s wears the body's dirt" % [title, tyre.get_parent().name])
	var printed: MeshInstance3D = car.prop.get_node("printed words")
	var words: Array = (car.prop.find_children("*", "Label3D", false, false) + car._one.radio.find_children("*", "Label3D", false, false)).filter(
			func(label: Label3D) -> bool: return not label.visible)
	_check(words.size() >= 14 and printed.mesh.get_surface_count() == 1, "%s: the %d words on its dash are one draw" % [title, words.size()])


func _washes(paint: ShaderMaterial, coat: RefCounted, shader: Shader) -> bool:
	return paint != null and paint in coat.materials and paint.get_shader_parameter("dirt") == coat.texture \
			and paint.shader in [shader, Stuff.version(shader)]


# The lacquer mirrors the sky. A parked car rests, but the hour reaches it, its wheels too, and the roof it stands under.
func _light() -> void:
	var paints: Array[ShaderMaterial] = []
	for car: Node3D in app.family:
		paints.append(car.prop.get_surface_override_material(0))
		paints.append(car.tyres[2].get_surface_override_material(0))
		_check(paints.back().get_shader_parameter("open_air") == (2.0 if car._one.sedan else 0.0), "%s mirrors %s" % [car.prop.name, "the street" if car._one.sedan else "its garage"])
	for hour: Array in [["night", 0.0], ["day", 1.0]]:
		app.house.set_time_of_day(hour[0])
		await _frames(2)
		var seen := paints.map(func(paint: ShaderMaterial) -> float: return paint.get_shader_parameter("daylight"))
		_check(seen.all(func(light: float) -> bool: return absf(light - hour[1]) < .1) and app.family.all(func(car: Node3D) -> bool: return not car._one.is_processing()),
				"by %s both cars rest, and their paint has this much daylight: %s" % [hour[0], seen])


# The wagon has walls round it: from close beside each car, with the car's own solid shape only.
func _spray(car: Node3D) -> void:
	var title: String = car.prop.name
	var wash: Node = car._one.wash
	wash.reset()
	var coat = wash._coats[car.prop]
	var tyre: MeshInstance3D = car.tyres[1]
	var ask := PhysicsRayQueryParameters3D.create(car.prop.to_global(Vector3(-1.25, .52, -1.427)), car.prop.to_global(Vector3(-.5, .52, -1.427)), Layers.HAND_WORLD | Layers.HINGED)
	var hit := car.get_world_3d().direct_space_state.intersect_ray(ask)
	_check(hit.has("collider") and hit.collider.has_meta(&"car_wash"), "%s: the jet meets a washable tyre" % title)
	if not hit:
		return
	var before: float = wash.remaining_at(hit.collider, hit.position)
	for i in 36:
		wash.spray(hit.collider, hit.position, hit.normal, 2.0, 1.0 / 72)
		await get_tree().physics_frame
	var after: float = wash.remaining_at(hit.collider, hit.position)
	_check(before > .9 and after < .05, "%s: the sprayed tyre comes clean (%.2f to %.2f)" % [title, before, after])
	var paint := tyre.get_surface_override_material(0) as ShaderMaterial
	if paint == null:
		_check(false, "and it wears a paint that shows the dirt")
		return
	var cell: Vector3 = ((paint.get_shader_parameter("rest_pose") as Transform3D) * tyre.to_local(hit.position) - paint.get_shader_parameter("grid_origin")) * paint.get_shader_parameter("density")
	_check(cell.distance_to(wash._grid_point(coat, hit.position)) < .01, "and its own paint reads that same cell %s" % cell)
	wash.reset()


# It hangs in the wheel, so it turns with it, and a finger finds it wherever it is.
func _horn(car: Node3D) -> void:
	player.spawn(car.prop.global_transform * Vector3(-1.75, 0, -.3), car.prop.global_rotation.y)
	left.position = Vector3(-.2, 1.1, -.2)       # no finger of the car before
	right.position = Vector3(.2, 1.1, -.2)
	await _frames(20)
	var button: PushButton = car._one.horn_button
	var pressed := [0]
	var count := func(_hand: XRController3D) -> void: pressed[0] += 1
	button.pressed.connect(count)
	for degrees: float in [0.0, 90.0, -150.0]:
		car.wheel.show_at(deg_to_rad(degrees))
		var hub := button.part.global_position
		pressed[0] = 0
		await _press(button)
		await _frames(20)
		_check(pressed[0] == 1 and button.part.global_position.distance_to(hub) < .0005, "%s: the horn answers a finger with the wheel at %.0f (%d times)" % [car.prop.name, degrees, pressed[0]])
	car.wheel.show_at(0.0)
	button.pressed.disconnect(count)


func _steer(car: Node3D) -> void:
	var title: String = car.prop.name
	var rim: Node3D = car.wheel.part
	var still := rim.global_transform
	var stood := car.global_transform
	var on := func(degrees: float) -> Vector3: return still * Vector3(cos(deg_to_rad(degrees)) * .159, sin(deg_to_rad(degrees)) * .159, 0)
	await _go(right, on.call(0.0))
	await _grip(right, true)
	_check(app.grabber.held(right) == car.wheel, "%s: a hand takes the rim" % title)
	for i in 90:
		right.global_position = on.call(-float(i + 1))
		await get_tree().physics_frame
	var turned := rad_to_deg(car.wheel.angle)
	_check(car.global_transform == stood and rim.name == "steering wheel", "%s: the rim turns, and nothing else" % title)
	var front := rad_to_deg(car.axles[0].rotation.y)
	_check(absf(turned + 90) < 4 and car._steer > .55 and front < -8 and absf(car.axles[0].rotation.y - car.axles[1].rotation.y) < .0001 and car.axles[2].rotation.y == 0,
			"%s: turned %.0f degrees, the front wheels stand at %.1f, the rear ones straight" % [title, turned, front])
	await _grip(right, false)
	car.wheel.show_at(-car.WHEEL_LOCK)
	car._steer = 1.0
	car._show(0)
	front = absf(rad_to_deg(car.axles[0].rotation.y))
	_check(absf(front - 31.5) < .1, "%s: at its stop the front wheels stand at %.1f degrees, at most 31.5" % [title, front])
	# Under an open hood they would stick up through the engine bay.
	car._hood.set_angle(car._hood.high if car._hood.high > -car._hood.low else car._hood.low)
	car._hood.opened.emit()
	await _frames(3)
	_check(absf(car.axles[0].rotation.y) > deg_to_rad(20), "%s: under an opening hood they do not jump" % title)
	await _frames(30)
	_check(absf(car.axles[0].rotation.y) < .001, "%s: they stand straight under it" % title)
	car._hood.set_angle(0)
	car._hood.shut.emit()
	await _frames(40)
	_check(absf(absf(rad_to_deg(car.axles[0].rotation.y)) - 31.5) < .1, "%s: and as they were when it is shut" % title)
	car.go_home()
	_check(car.wheel.angle == 0.0 and car.axles[0].rotation.y == 0.0, "%s: sent home, all is straight" % title)


# The driver pulls the door shut. The recordings are there.
func _from_inside(car: Node3D) -> void:
	var title: String = car.prop.name
	var door := _door(car, "front left")
	var pull := door.part.find_child("inner pull", true, false) as Node3D
	var at: Transform3D = car.prop.global_transform
	await player.sit(at * car._one.DRIVER_EYE_LOCAL, car.prop.global_rotation.y, at * car._one.DRIVER_STAND_LOCAL)
	await _go(left, pull.global_position + at.basis.x * .12)
	await _go(left, pull.global_position + at.basis.x * .015)
	await _grip(left, true)
	_check(door.holder == left, "%s: from the seat a hand has the door by its inner lever" % title)
	var out := 1.0 if door.high > -door.low else -1.0
	await _swing(left, door, left.global_position, 35.0 * out)
	var opened := rad_to_deg(door.angle())
	_check(absf(opened) > 25 and door.holder == left, "%s: and pushes it open (%.0f degrees)" % [title, opened])
	await _swing(left, door, left.global_position, -opened)
	await _grip(left, false)
	await _frames(40)
	_check(door.body.freeze and door.angle() == 0.0, "%s: and pulls it shut (%.2f degrees)" % [title, rad_to_deg(door.angle())])
	await player.stand()
	for take: String in ["car_door_open", "car_door_shut_1", "car_door_shut_2", "car_door_shut_3", "car_hood_open", "car_hood_shut", "car_trunk_open", "car_trunk_shut"]:
		_check(Sounds.stream(take) != null, "the recording %s is there" % take)
