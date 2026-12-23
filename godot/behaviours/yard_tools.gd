# The tools use the house's normal grips. Only a moving tool head or a running motor moves debris.
# The hung things in the garage and the trash can's lid are set up here too.
extends Node3D

const Trim := preload("res://lib/car_trim.gd")
const COUNT := 32
const PALETTE := ["#C45329", "#F79725", "#D98634", "#DAAB34", "#904730"]
# On the pegboard: the peg each hangs on, how far off plumb it rests (degrees), how far it swings.
const PEGGED := {
	"small saw": ["small saw peg", -1.7, .14],
	"big saw": ["big saw peg", 1.3, .12],
	"wrench": ["wrench peg left", -2.4, .13],   # its jaw stops short of the level
	"tape measure": ["tape hook shank", -2.6, .2],
}
const LEANS := [1.3, -1.8, .9, -1.2]   # the rack's four, in degrees
const BORDER := .02    # metres of paint showing round a tool, both sides together
const LID_BRIM := .026   # the lid's skirt reaches this far below the rim it rests on
const LID_SLIPS := .8    # the cosine of the tilt at which it slides off

var prop: Node3D
var app: Node
var blower: Carried
var thrower: Carried
var auger: Node3D
var chute := Chute.new()
var _snow_play: Node
var tools: Array[Carried] = []
var hung := {}   # name -> Hung
var can: Carried
var lid: Carried
var _lid_at: Transform3D   # its place on the can
var _last := {}
var _motors := {}
var _rev := {}
var _buzz := 0.0
var _snow := false
var _opening := 0.0
var _pile := MultiMesh.new()
var _at := PackedVector3Array()
var _speed := PackedVector3Array()
var _turn := PackedFloat32Array()
var _outdoor_leaves: Node
var _drive: Node
var _starter := AudioStreamPlayer3D.new()
var _load_time := 0.0
var _spray := 0
var _leaf_mesh: Mesh
var _clump: Mesh


class Chute extends Knob:
	var tube: MeshInstance3D
	var solid: CollisionShape3D

	func _reach_box() -> AABB:
		return tube.transform * tube.mesh.get_aabb()

	func reach(point: Vector3) -> float:
		var p := tube.to_local(point)
		var bounds := tube.mesh.get_aabb()
		return p.distance_to(p.clamp(bounds.position, bounds.end))

	func _show(radians: float) -> void:
		super._show(radians)
		solid.transform = part.transform * tube.transform


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	if "weather" in app and app.weather and "leaves" in app.weather:
		_outdoor_leaves = app.weather.leaves
		_drive = app.weather.fall.drive
		_snow_play = app.weather.snow_play
	var room: Node3D = get_meta("room")
	# Room coordinates from the rail's mounting point. Debris stays in place when a tool travels.
	global_position = prop.to_global(Vector3(-.075, -.35, 2.75))
	for label in ["leaf rake", "garden rake", "yard broom", "shovel", "leaf blower", "snow blower"]:
		var tool: Carried = room.find_child(label, true, false).get_meta("carried")
		tool.taken.connect(_start.bind(tool))
		tools.append(tool)
	_hang_up(room)
	_seat_lid(room)
	blower = tools[4]
	thrower = tools[5]
	auger = thrower.looks.find_child("snow auger", true, false)
	# The tube turns around the collar, not its bounding-box centre.
	var tube := thrower.looks.find_child("snow chute", true, false) as MeshInstance3D
	if tube:
		var pivot := Node3D.new()
		thrower.looks.add_child(pivot)
		pivot.position = Vector3(0, .53, tube.position.z)
		tube.reparent(pivot)
		chute.axis = Vector3.UP
		chute.low = -.16
		chute.high = PI + .16
		chute.ticks = 14
		chute.priority = 2
		chute.tube = tube
		for child in thrower.body.get_children():
			if child is CollisionShape3D and child.has_meta("prop") and child.get_meta("prop") == tube:
				chute.solid = child
		if not chute.solid:
			chute.solid = CollisionShape3D.new()
			chute.solid.shape = tube.mesh.create_convex_shape()
			chute.solid.transform = pivot.transform * tube.transform
			thrower.body.add_child(chute.solid)
		# The blower can leave the garage. Its knob must travel with
		# the body even when the switches in that room are asleep.
		chute.part = pivot
		thrower.body.add_child(chute)
		chute.within = .14
	for side in [-1.0, 1.0]:
		var sign_3d := Trim.letter(thrower.looks, "MR. PLOW", Vector3(side * .217, .342, -.034), .049)
		sign_3d.rotation.y = side * PI / 2
		sign_3d.outline_size = 5
		sign_3d.outline_modulate = Color("#562338")
	_starter.stream = Sounds.stream("snow_start")
	_starter.position = Vector3(0,.36,0)
	_starter.volume_db = -4
	thrower.body.add_child(_starter)
	for tool in [blower, thrower]:
		var motor := AudioStreamPlayer3D.new()
		motor.stream = Sounds.looping("leaf_blower" if tool == blower else "snow_engine")
		if tool == blower:
			motor.position = Vector3(-.31, .16, 0)
			motor.unit_size = 3.4
			motor.max_db = 0.0
		else:
			motor.position = Vector3(0, .34, 0)
		motor.max_distance = 14
		tool.body.add_child(motor)
		_motors[tool] = motor
		_rev[tool] = 0.0
	var tape := Trim.block(blower.looks, "masking tape", Vector3(-.334,.024,.091),
			Vector3(.142,.029,.002), "#FDE3AE")
	tape.rotation.z = -.035
	Trim.letter(tape, "N. FLANDERS", Vector3(0,0,.0015), .013, Color("#444665"))
	var drift := MultiMeshInstance3D.new()
	drift.name = "under the shutter"
	_pile.transform_format = MultiMesh.TRANSFORM_3D
	_pile.use_colors = true
	_pile.instance_count = COUNT
	drift.multimesh = _pile
	# The shutter belongs to both rooms, so snow on the driveway still shows from outside
	# when the rest of the garage goes to sleep behind a closed door.
	room.find_child("garage door opener", true, false).add_child(drift)
	drift.global_transform = global_transform
	var paper := StandardMaterial3D.new()
	paper.vertex_color_use_as_albedo = true
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	drift.material_override = paper
	_at.resize(COUNT)
	_speed.resize(COUNT)
	_turn.resize(COUNT)
	_leaf_mesh = _leaves()
	_clump = _powder()
	_pile.mesh = _leaf_mesh
	tidy()


func _hang_up(room: Node3D) -> void:
	for i in 4:
		# The saddles hold the shoulders of the head. The shaft hangs clear of the wall below them.
		var saddle := prop.to_global(Vector3(.016, 1.19, 0))
		saddle.z = _centre(tools[i]).z
		_hang(tools[i], saddle, Vector3.RIGHT, .066, LEANS[i], .075)
	if Settings.pc_detail:
		_paint_board(room)   # before anything leans, so the paint is square and the tools are not
	for label: String in PEGGED:
		var tool := _thing(room, label)
		var peg := room.find_child(PEGGED[label][0], true, false) as MeshInstance3D
		var at := peg.global_transform * peg.get_aabb().get_center()
		at.x = _centre(tool).x
		_hang(tool, at, Vector3.BACK, .005, PEGGED[label][1], PEGGED[label][2])
	var hammer := _thing(room, "hammer")
	# The board's own two hooks, just under the head.
	_hang(hammer, _centre(hammer) + Vector3.UP * (hammer.box.size.y * .5 - .095), Vector3.BACK, .006, -1.1, .1)
	var coil := _thing(room, "extension coil")
	_hang(coil, _centre(coil) + Vector3.UP * (coil.box.size.y * .5 - .016), Vector3.LEFT, .014, 1.6, .16)


func _hang(tool: Carried, at: Vector3, outward: Vector3, gap: float, lean: float, limit: float) -> void:
	hung[String(tool.looks.name)] = Hung.on(tool, tool.body.to_local(at), outward, gap, lean, limit)


func _thing(room: Node3D, label: String) -> Carried:
	return room.find_child(label, true, false).get_meta("carried")


func _centre(tool: Carried) -> Vector3:
	return tool.body.global_transform * tool.box.get_center()


# The shape of each tool painted on the pegboard behind it, so an empty hook says what belongs there.
# It is each tool's own mesh pressed flat, all in one draw. Only the faces turned to the room are kept:
# the backs would lie in the same plane, and flicker through.
func _paint_board(room: Node3D) -> void:
	var peg := room.find_child("small saw peg", true, false) as MeshInstance3D
	var face := (peg.global_transform * peg.get_aabb()).position.z + .003
	var points := PackedVector3Array()
	for label: String in PEGGED.keys() + ["hammer", "level"]:
		var tool := _thing(room, label)
		var middle := _centre(tool)
		var size := tool.body.global_basis * tool.box.size
		var grow := Vector3.ONE + Vector3(BORDER / absf(size.x), BORDER / absf(size.y), 0)
		var faces := (tool.looks as MeshInstance3D).mesh.get_faces()
		for i in faces.size():
			var at := middle + (tool.body.global_transform * faces[i] - middle) * grow
			faces[i] = Vector3(at.x, at.y, face)
		for i in range(0, faces.size(), 3):
			if (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).z > 1e-8:
				points.append_array(faces.slice(i, i + 3))
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(Vector3.BACK)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("#D8B384")
	paint.roughness = 1.0
	paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var shapes := MeshInstance3D.new()
	shapes.name = "tool shapes"
	shapes.mesh = mesh
	shapes.material_override = paint
	shapes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	peg.get_parent().add_child(shapes)
	shapes.global_transform = Transform3D.IDENTITY


func _seat_lid(room: Node3D) -> void:
	can = _thing(room, "trash can")
	lid = _thing(room, "trash lid")
	# The skirt goes round the rim, but its collision is one solid lump: cut that off level with the
	# rim, or lifting the lid would start inside the can.
	for shape in lid.body.get_children():
		if shape is CollisionShape3D and shape.shape is ConvexPolygonShape3D:
			var points: PackedVector3Array = shape.shape.points
			for i in points.size():
				points[i].y = maxf(points[i].y, lid.box.position.y + LID_BRIM)
			shape.shape.points = points
	lid.collide_when_lifted = true
	lid.sit_on(can)
	_lid_at = lid._home_on_seat
	lid.released.connect(_place_lid)
	can.taken.connect(func(_hand: XRController3D) -> void: set_physics_process(true))
	can.body.sleeping_state_changed.connect(func() -> void:
		if not can.body.sleeping:
			set_physics_process(true))


# Let go over the rim, it drops onto it, turned as the hand left it.
func _place_lid(hand: XRController3D) -> void:
	if lid.seat != null or can.body.global_basis.y.y < .97:
		return
	var at := can.body.global_transform.affine_inverse() * lid.body.global_transform
	var off := at.origin - _lid_at.origin
	if at.basis.y.y < .85 or Vector2(off.x, off.z).length() > .11 or off.y < -.05 or off.y > .12:
		return
	var level := Basis(Quaternion(at.basis.y.normalized(), Vector3.UP)) * at.basis
	lid.settle_on(can, can.body.global_transform * Transform3D(level.orthonormalized(), _lid_at.origin), hand)


# A loose lid slides off once the can leans far enough. True while the can may still tip.
func _mind_lid() -> bool:
	if lid.seat != can or can.lies_still():
		return false
	var up := can.body.global_basis.y
	if up.y > LID_SLIPS:
		return true
	lid.knock_free()
	# Off the low side, turning over as its far edge catches the rim.
	var downhill := Vector3(up.x, 0, up.z).normalized()
	lid.body.linear_velocity += up * .55 + downhill * .35
	lid.body.angular_velocity += Vector3.UP.cross(downhill) * 2.2
	return false


func _powder() -> Mesh:
	# Fine powder follows the larger clumps. Group the flecks in the
	# same mesh so a stream still takes one draw and one sweep per clump.
	var grain := SphereMesh.new()
	grain.radial_segments = 6
	grain.rings = 3
	grain.radius = .056
	grain.height = .071
	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	shape.append_from(grain, 0, Transform3D.IDENTITY)
	for i in 6:
		var angle := 2.4 * i
		var offset := Vector3(sin(angle), sin(i * 3.9) * .84, cos(angle)) * (.054 + i * .023)
		var size := .39 - i * .048
		shape.append_from(grain, 0, Transform3D(Basis.from_scale(Vector3.ONE * size), offset))
	return shape.commit()


func _leaves() -> Mesh:
	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	# One shallow fold down the vein, pointed lobes and a stem.
	for side in [-1, 1]:
		var last := Vector3(0,0,-.078)
		for p in [Vector2(.025,-.018), Vector2(.052,-.035), Vector2(.04,.006),
				Vector2(.06,.02), Vector2(.003,.04), Vector2(.002,.075), Vector2(0,.075)]:
			var tip := Vector3(p.x * side, 0, p.y)
			shape.add_vertex(last)
			shape.add_vertex(tip)
			shape.add_vertex(Vector3(0,.014,0))
			last = tip
	shape.generate_normals()
	return shape.commit()


func set_snow(snow: bool, opening: float) -> void:
	_opening = opening
	if snow == _snow:
		return
	_snow = snow
	_pile.mesh = _clump if snow else _leaf_mesh
	_scatter()


func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 742
	for i in COUNT:
		var x := rng.randf_range(3.42, 4.83)
		var depth := rng.randf_range(.12, 1.13) * (.5 if i % 2 else 1.0)
		_at[i] = Vector3(x, .007, (depth + .09) if _snow else -depth)
		var floor_y := _floor(_at[i])
		_at[i].y = floor_y
		_turn[i] = rng.randf_range(0, TAU)
		_speed[i] = Vector3.ZERO
		_pile.set_instance_color(i, Color("#E0F5FF") if _snow else Color(PALETTE[i%5]))
		_draw_piece(i, floor_y)


func _floor(p: Vector3) -> float:
	var clearance := .021 if _snow else .007
	if _drive and not _drive.slabs.is_empty() and (p.z > 0 or _snow):
		# A leaf swept out under the shutter meets the same apron as
		# the snow. Keep the indoor floor level up to the threshold.
		var world := to_global(p)
		if _snow or world.z >= _drive.slabs[-1].position.z:
			return _drive.ground_at(world) - global_position.y + clearance
	return clearance


func _draw_piece(i: int, floor_y: float) -> void:
	var size := .73 + .08 * (i % 7)
	if not _snow:
		size *= clampf((2.3 - _at[i].z) * 2, 0.0, 1.0)
	var roll := minf(1.3, _at[i].y - floor_y) * sin(4 * _turn[i])
	var turn := Basis(Vector3.UP, _turn[i]) * Basis(Vector3.RIGHT, roll)
	_pile.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * size), _at[i]))


func _start(_hand: XRController3D, tool: Carried) -> void:
	_last.erase(tool)
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	var awake := _mind_lid()
	_buzz -= dt
	_load_time = maxf(_load_time - dt, 0.0)
	for tool in tools:
		if tool in _motors:
			_motor(tool, dt)
			if _rev[tool] > 0:
				awake = true
		if not tool.holder:
			continue
		awake = true
		if tool not in _motors:
			var tip := to_local(tool.body.to_global(Vector3(0,tool.box.end.y - .04,0)))
			var from: Vector3 = _last.get(tool, tip)
			_last[tool] = tip
			var digging: bool = _snow and tool == tools[3] and _drive and _drive.level == _drive.DEEP
			if tip.distance_to(from) < .24 and (digging or minf(from.y,tip.y) < .34):
				_sweep(tool, from, tip, dt)
	if _buzz <= 0:
		_buzz = .09
	for i in COUNT:
		if _speed[i] != Vector3.ZERO:
			_advance(i, dt)
			awake = true
	set_physics_process(awake)


func _motor(tool: Carried, dt: float) -> void:
	var thrust: float = app.grabber.trigger_analog(tool.holder) if tool.holder else 0.0
	var prior: float = _rev[tool]
	var rpm := move_toward(prior, thrust, dt * 3.6)
	_rev[tool] = rpm
	var sound: AudioStreamPlayer3D = _motors[tool]
	if rpm <= .01:
		sound.stop()
		if tool == thrower:
			_starter.stop()
		return
	var loaded := tool == thrower and _load_time > 0
	if tool == blower:
		# The recording is already at full speed. Keep its low motor tone
		# and fade below the 3D player's near-field cap on the way down.
		sound.pitch_scale = lerpf(.53, 1.0, rpm)
		sound.volume_db = -4.0 + 2.0 * linear_to_db(rpm)
	else:
		sound.pitch_scale = .64 + rpm * .39 - (.08 if loaded else 0.0)
		sound.volume_db = -8.0 + linear_to_db(rpm)
		if prior <= .01 and _starter.stream:
			_starter.play()
		# Let the pull cord speak before the running engine takes over.
		if _starter.playing:
			sound.volume_db -= 18.0 * (1.0 - smoothstep(.3, 1.25, _starter.get_playback_position()))
		if loaded:
			sound.volume_db += 2.0
	if not sound.playing and sound.stream:
		sound.play()
	if tool == thrower:
		auger.rotate_x(-dt * 17 * rpm)
	if not tool.holder:
		return
	if _buzz <= 0:
		Haptics.pulse(tool.holder, rpm * (.41 if loaded else .26), .08, 86 + rpm * 64)
	if tool == blower:
		_blow(dt, rpm)
	else:
		_throw(rpm)


func _blow(dt: float, rpm := 1.0) -> void:
	var power := dt * rpm
	var start := blower.body.to_global(Vector3(.454,.132,0))
	var axis := blower.body.global_basis.x.normalized()
	var ray := PhysicsRayQueryParameters3D.create(start, start + axis * 2.7,
			Layers.HAND_WORLD | Layers.HINGED | Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var distance := 2.7
	if hit:
		distance = start.distance_to(hit.position)
		if hit.collider.has_meta(&"car_wash"):
			hit.collider.get_meta(&"car_wash").dry(hit.collider, power)
	if _outdoor_leaves:
		_outdoor_leaves.blow(start, axis, distance, rpm, dt)
	for i in COUNT:
		var delta := to_global(_at[i]) - start
		var along := delta.dot(axis)
		if along < 0 or along > distance + .08 or (delta-axis*along).length() > .13+along*.18:
			continue
		var push := Vector3(axis.x, .28, axis.z)
		_speed[i] = (_speed[i] + push * power * (9 if _snow else 26)).limit_length(4)


func _throw(rpm: float) -> void:
	if _snow and _drive and rpm > .2:
		var lip := thrower.body.to_global(Vector3(0,.035,.437))
		var bites: int = _drive.clear_at(lip, .29, .27)
		if bites > 0:
			_load_time = .27
			# At a fast walk through deep snow, let each clump finish
			# its arc before reusing its slot for another mouthful.
			var remaining := mini(bites, 5)
			for n in COUNT:
				var slot := _spray
				_spray = (_spray + 1) % COUNT
				if _speed[slot] == Vector3.ZERO:
					_eject(slot, rpm)
					remaining -= 1
					if remaining == 0:
						break
	for i in COUNT:
		var p := thrower.body.to_local(to_global(_at[i]))
		if absf(p.x) < .294 and p.z > .28 and p.z < .6 and p.y > -.06 and p.y < .3:
			_eject(i, rpm)


func _eject(i: int, rpm: float) -> void:
	var axis := Basis(Vector3.UP, chute.angle)
	var mouth := Vector3(0, .67, .26) + axis * Vector3(-.185, 0, 0)
	_at[i] = to_local(thrower.body.to_global(mouth))
	var spray := Vector3(-5.26 - .18 * (i % 5), 3.96 + .31 * (i % 4), -.42 + .16 * (i % 6))
	_speed[i] = thrower.body.global_basis * axis * spray * rpm
	_load_time = .27


func _sweep(tool: Carried, from: Vector3, tip: Vector3, dt: float) -> void:
	var velocity := ((tip - from) / dt).limit_length(3.6)
	if velocity.length_squared() < .006:
		return
	var reach := .23 if tool == tools[0] else .185
	if _outdoor_leaves:
		_outdoor_leaves.sweep(to_global(from), to_global(tip), reach)
	if _snow and _drive and tool == tools[3]:
		if _drive.clear_at(to_global(tip), reach, .21) > 0:
			_snow_play.brush(to_global(tip), velocity)
			if _buzz <= 0:
				Sounds.play("snow_scoop", to_global(tip), -5, .89)
				Haptics.pulse(tool.holder, .24, .06)
				_buzz = .18
	for i in COUNT:
		var nearest := Geometry3D.get_closest_point_to_segment(_at[i], from, tip)
		if _at[i].distance_to(nearest) < reach:
			_speed[i] = velocity * 1.24
			_speed[i].y = maxf(.28, _speed[i].y)
			if _buzz <= 0:
				Haptics.pulse(tool.holder, .15, .045)
				_buzz = .09


func _advance(i: int, dt: float) -> void:
	var p := _at[i] + _speed[i] * dt
	var v := _speed[i] - Vector3.UP * dt * (9.8 if _snow else 6.0)
	# Snow can travel round the whole house. Its swept path finds the
	# actual shutter, including when only half open.
	if _snow and _snow_play and _snow_play.active:
		if _snow_play.contact(to_global(_at[i]), to_global(p), v, _snow_play.BLOWER, .035):
			_speed[i] = Vector3.ZERO
			_at[i].y = -2
			_draw_piece(i, -2)
			return
	elif _opening * 2.13 < p.y + .06 and absf(p.z) < .1:
		p.z = -.1 if _at[i].z < 0 else .1
		v.z = 0
	var floor_y := _floor(p)
	if _snow and _snow_play and _snow_play.active and v.y < 0 and p.y <= floor_y + _drive.depth(to_global(p)):
		_drive.deposit(to_global(p), .014)
		p.y = -2
		v = Vector3.ZERO
		floor_y = -2
	if p.y <= floor_y:
		p.y = floor_y
		v.y = 0
		v = v.move_toward(Vector3.ZERO, dt * 6.2)
	if _snow:
		# The plume follows the moving chute across the whole slope.
		# Spent particles disappear into the bank where they land.
		if v == Vector3.ZERO:
			p.y = -2.0
	elif p.z >= 2.3:
		p = Vector3(p.x, -1, 2.31)
		v = Vector3.ZERO
	_turn[i] += dt * (3 + i%7)
	_speed[i] = v
	_at[i] = p
	_draw_piece(i, floor_y)


func tidy() -> void:
	_last.clear()
	_load_time = 0.0
	_spray = 0
	_starter.stop()
	for tool in _motors:
		_motors[tool].stop()
		_rev[tool] = 0.0
	auger.rotation = Vector3.ZERO
	if chute.part:
		chute.turn_to(0)
	_scatter()
	set_physics_process(false)
