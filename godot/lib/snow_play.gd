# Snowballs, the blower and falling snow use the same contact and sound
# paths. Sweep each short flight segment so thin glass can't be skipped.
extends Node3D

const BALL := 0
const BLOWER := 1
const CASCADE := 2
const LOOSE := 3
const LIMIT := 88
const MASK := Layers.HAND_WORLD | Layers.HINGED | Layers.MOVING | Layers.DOORS | Layers.ITEMS | Layers.WORLD | Layers.BRANCHES
var drive: Node
var trees := preload("res://lib/branch_snow.gd").new()
var marks := preload("res://lib/snow_marks.gd").new()
var palms: Array[Holdable] = []
var active := false
var _ray := PhysicsRayQueryParameters3D.new()
var _spray_ray := PhysicsRayQueryParameters3D.new()
var _air := MultiMesh.new()
var _pieces: Array[Clump] = []
var _count := 0
var _thud := 0.0
var _brush := 0.0
var _shake := 0.0
var _paint := StandardMaterial3D.new()
var _grabber: HandGrabber

class Clump:
	var at: Vector3
	var velocity: Vector3
	var radius: float
	var kind: int
	var age: float


func setup(app: Node) -> void:
	drive = app.weather.fall.drive
	_grabber = app.grabber
	trees.setup(app.house)
	_ray.collision_mask = MASK
	_spray_ray.collision_mask = MASK
	for prop in app.house.behaviours:
		if prop.has_method("_eject") and "thrower" in prop:
			_spray_ray.exclude = [prop.thrower.body.get_rid()]
	_paint.albedo_color = Color("#E4F6FF")
	var sphere := SphereMesh.new()
	sphere.radius = 1
	sphere.height = 2
	sphere.radial_segments = 12
	sphere.rings = 6
	sphere.material = _paint
	add_child(marks)
	marks.setup(_paint)
	_air.transform_format = MultiMesh.TRANSFORM_3D
	_air.mesh = sphere
	_air.instance_count = LIMIT
	_air.visible_instance_count = 0
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = _air
	batch.set_meta("no_ink", true)
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	for i in LIMIT:
		_pieces.append(Clump.new())
	var packed := _packed_ball()
	for controller in _grabber.hands:
		var ball := MeshInstance3D.new()
		ball.mesh = packed
		ball.set_meta("no_ink", true)
		# Follow the hand that stops at a wall, even between physics ticks.
		var seen := Hands.collision_hand(controller)
		if seen:
			seen.add_child(ball)
		else:
			add_child(ball)
		var palm := preload("res://lib/snow_hand.gd").new()
		ball.add_child(palm)
		palm.setup(self, _grabber, controller)
		palms.append(palm)
	app.house.daylight_changed.connect(_light)
	_light(app.house.solar_hour)
	set_physics_process(false)


# Dents where the palms pressed it and little flecks of ice. Keep the
# airborne batch simple. Only the two close-ups share this denser mesh.
func _packed_ball() -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = 1
	ball.height = 2
	ball.radial_segments = 28
	ball.rings = 17
	var data := ball.get_mesh_arrays()
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	for i in points.size():
		var p := points[i]
		var grain := sin(p.x * 37 + p.z * 11) * cos(p.y * 49 - p.x * 8)
		var dent := sin(p.y * 9 + p.z * 3) * cos(p.x * 8 - p.y * 4)
		points[i] *= .987 + .024 * dent + .012 * grain
		colors.append(Color("#A9D1EE").lerp(Color.WHITE, clampf(.79 + dent * .19 + grain * .32, 0, 1)))
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	var snow := StandardMaterial3D.new()
	snow.vertex_color_use_as_albedo = true
	mesh.surface_set_material(0, snow)
	return mesh


func _light(hour: float) -> void:
	var light := .52 + .48 * smoothstep(4.8, 7.5, hour) * (1 - smoothstep(17.5, 20.0, hour))
	trees.sunlight(light * light)


func change() -> void:
	var was := active
	active = drive.level > 0
	if not active or not was:
		tidy()
	else:
		trees.level = drive.level
	set_physics_process(active)


func tidy() -> void:
	if not drive:
		return
	for palm in palms:
		palm.tidy()
	_count = 0
	_air.visible_instance_count = 0
	trees.change(drive.level)
	marks.tidy()
	_thud = 0
	_brush = 0
	_shake = 0


func launch(p: Vector3, speed: Vector3, radius: float, kind: int) -> void:
	if not active or (_count >= LIMIT - 4 and kind != BALL):
		return
	var clump := _pieces[mini(_count, LIMIT - 1)]
	clump.at = p
	clump.velocity = speed
	clump.radius = radius
	clump.kind = kind
	clump.age = 0
	_count = mini(LIMIT, _count + 1)


func brush(p: Vector3, velocity: Vector3) -> void:
	if _brush > 0:
		return
	_brush = .065
	var top: float = drive.ground_at(p) + drive.depth(p)
	for i in 3:
		var v := velocity.limit_length(2.3) * .58 + Vector3(randf_range(-.35,.35),randf_range(.55,1.12),randf_range(-.35,.35))
		launch(Vector3(p.x,maxf(top,p.y)+.02,p.z), v, randf_range(.016,.037), LOOSE)


# Test the real bark only for a swing within a tree's footprint.
func knock(before: Vector3, p: Vector3, velocity: Vector3) -> bool:
	for tree in trees.trees:
		if tree.load <= .05 or not tree.wood.grow(.16).has_point(p):
			continue
		_ray.from = before
		_ray.to = p + velocity.normalized() * .118
		var result := get_world_3d().direct_space_state.intersect_ray(_ray)
		if result and trees.shake(result.position, velocity.length() * 1.55, self):
			return true
	return false


func contact(before: Vector3, p: Vector3, velocity: Vector3, kind: int, radius: float) -> bool:
	var ray := _spray_ray if kind == BLOWER else _ray
	ray.from = before
	ray.to = p + velocity.normalized() * radius
	var result := get_world_3d().direct_space_state.intersect_ray(ray)
	if result:
		var body: Node3D = result.collider
		var at: Vector3 = result.position
		var normal: Vector3 = result.normal
		if normal.y > .6 and absf(at.y - drive.ground_at(at)) < .12:
			_land(at, radius, kind)
		else:
			_impact(body, at, normal, velocity, kind, radius)
		return true
	return false


func _impact(body: Node3D, at: Vector3, normal: Vector3, velocity: Vector3, kind: int, radius: float) -> void:
	var glass: bool = body.get_meta("surface", "") == "glass" or body.has_meta("sash")
	var speed := maxf(velocity.length() * .3, -normal.dot(velocity))
	if not glass and (_shake <= 0 or kind == BALL):
		if trees.shake(at, speed * (.22 if kind == BLOWER else 1.0), self):
			_shake = .38
	var spread := radius * clampf(1.24 + .20 * speed, 1.4, 3.1)
	marks.stamp(body, at, normal, spread, glass)
	if kind == BALL or _thud <= 0:
		var gain := clampf(-10 + speed * 1.55, -9, 2) - (6 if kind == BLOWER else 0)
		Sounds.play("snow_glass" if glass else "snow_wall", at, gain, randf_range(.90, 1.07))
		_thud = .125
		for i in (7 if kind == BALL else 2):
			var v := velocity.bounce(normal) * .14 + Vector3(randf_range(-.95,.95),randf_range(-.3,1.7),randf_range(-.95,.95))
			launch(at + normal * .035, v, randf_range(.009,.024), LOOSE)


func _land(p: Vector3, radius: float, kind: int) -> void:
	drive.deposit(p, minf(.045, radius * .39))
	if kind == BALL:
		Sounds.play("snow_scoop", p, -4, .91)


func _physics_process(dt: float) -> void:
	_thud -= dt
	_shake -= dt
	_brush -= dt
	trees.advance(dt)
	marks.advance(dt)
	for palm in palms:
		palm.advance(dt)
	for i in range(_count - 1, -1, -1):
		var c := _pieces[i]
		var before := c.at
		c.age += dt
		c.velocity.y -= 9.8 * dt
		c.at += c.velocity * dt
		var done := c.age > 3.5 or c.at.y < -.9
		if not done and c.kind == BALL:
			done = contact(before, c.at, c.velocity, c.kind, c.radius)
		if not done and c.velocity.y <= 0 and c.at.y < 1.9:
			var ground: float = drive.ground_at(c.at)
			var depth: float = drive.depth(c.at)
			if depth > .001 and c.at.y - c.radius <= ground + depth:
				_land(c.at, c.radius, c.kind)
				done = true
			elif c.at.y < ground and c.kind != BALL:
				done = true
		if done:
			_count -= 1
			_pieces[i] = _pieces[_count]
			_pieces[_count] = c
	# A hit can add a spray during the sweep. Publish the final compact
	# list once so a new clump never shows up at an old clump's position.
	for i in _count:
		var c := _pieces[i]
		var size := Vector3.ONE * c.radius
		if c.kind == CASCADE:
			size *= Vector3(1.3, .81, 1.1)
		_air.set_instance_transform(i, Transform3D(Basis.from_scale(size), c.at))
	if _air.visible_instance_count != _count:
		_air.visible_instance_count = _count
