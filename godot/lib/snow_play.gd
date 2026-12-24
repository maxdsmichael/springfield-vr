# Snowballs, the blower and falling snow use the same contact and sound
# paths. Sweep each short flight segment so thin glass can't be skipped.
extends Node3D

const BALL := 0
const BLOWER := 1
const CASCADE := 2
const LOOSE := 3
const LIMIT := 88
# Litres of water per cubic metre of snow. Pressing a ball squeezes air out.
const PACKED := 320.0
const POWDER := 90.0
const MELT_STEP := .08
const MELT_LITRES := .008
const MELT_LIMIT := 12
const HOUSEHOLD_FIRES := ["fireplace", "barbecue", "candlestick", "stove", "furnace"]
const MASK := Layers.HAND_WORLD | Layers.HINGED | Layers.MOVING | Layers.DOORS | Layers.ITEMS | Layers.WORLD | Layers.BRANCHES
var drive: Node
var trees := preload("res://lib/branch_snow.gd").new()
var marks := preload("res://lib/snow_marks.gd").new()
var palms: Array[Holdable] = []
var active := false
var _ray := PhysicsRayQueryParameters3D.new()
var _spray_ray := PhysicsRayQueryParameters3D.new()
var _air := MultiMesh.new()
var _limit := 144 if Settings.pc_detail else LIMIT
var _pieces: Array[Clump] = []
var _count := 0
var _thud := 0.0
var _brush := 0.0
var _shake := 0.0
var _paint := StandardMaterial3D.new()
var _grabber: HandGrabber
var _fires: Array[Node] = []
var _fixed_flames := {}
var _melts: Array[Melt] = []
var _melting := 0
var _sight := PhysicsRayQueryParameters3D.new()

class Clump:
	var at: Vector3
	var velocity: Vector3
	var radius: float
	var kind: int
	var age: float


class Melt:
	var source: Node
	var at: Vector3
	var radius: float
	var litres: float
	var wait: float
	var drawn: int


func setup(app: Node) -> void:
	drive = app.weather.fall.drive
	_grabber = app.grabber
	trees.setup(app.house)
	_ray.collision_mask = MASK
	_spray_ray.collision_mask = MASK
	_sight.collision_mask = MASK
	for prop in app.house.behaviours:
		if prop.has_method("_eject") and "thrower" in prop:
			_spray_ray.exclude = [prop.thrower.body.get_rid()]
		if Settings.pc_detail and prop.is_in_group(Fire.GROUP) and String(prop.name).get_slice(" ", 0) in HOUSEHOLD_FIRES:
			_fires.append(prop)
			# Only the cooker and furnace have fixed rows of flames.
			if "burner_roots" in prop or "flame_roots" in prop:
				var roots: Array = prop.burner_roots if "burner_roots" in prop else prop.flame_roots
				if roots:
					var bounds := AABB(roots[0].global_position, Vector3.ZERO)
					for root: Node3D in roots:
						bounds = bounds.expand(root.global_position)
					_fixed_flames[prop] = bounds.grow(0.04)
	if Settings.pc_detail:
		for i in MELT_LIMIT:
			_melts.append(Melt.new())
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
	_air.instance_count = _limit + _melts.size()
	_air.visible_instance_count = 0
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = _air
	batch.set_meta("no_ink", true)
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	for i in _limit:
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
		tidy(true)
	else:
		trees.level = drive.level
	set_physics_process(active or _melting > 0)


func tidy(keep_melting := false) -> void:
	if not drive:
		return
	for palm in palms:
		palm.tidy()
	_count = 0
	if not keep_melting:
		clear_melts()
	_air.visible_instance_count = 0
	trees.change(drive.level)
	marks.tidy()
	_thud = 0
	_brush = 0
	_shake = 0


func launch(p: Vector3, speed: Vector3, radius: float, kind: int) -> void:
	if not active or (_count >= _limit - 4 and kind != BALL):
		return
	var clump := _pieces[mini(_count, _limit - 1)]
	clump.at = p
	clump.velocity = speed
	clump.radius = radius
	clump.kind = kind
	clump.age = 0
	_count = mini(_limit, _count + 1)


func brush(p: Vector3, velocity: Vector3) -> void:
	if _brush > 0:
		return
	_brush = .065
	var top: float = drive.ground_at(p) + drive.depth(p)
	for i in (6 if Settings.pc_detail else 3):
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
	if kind == BALL or (kind == BLOWER and _shake <= 0):
		var leaves: Variant = FoliageTouch.pierced(before, p)
		if leaves != null:
			FoliageTouch.knock(leaves, velocity * (.4 if kind == BLOWER else 1.0))
			if kind == BALL:
				# Twigs break a ball up. Its powder sifts on through the hedge.
				Sounds.play("snow_scoop", leaves, -7, randf_range(.9, 1.05))
				for i in 9:
					var v := velocity * randf_range(.05, .3) + Vector3(randf_range(-.8, .8), randf_range(-.2, 1.2), randf_range(-.8, .8))
					launch(leaves, v, randf_range(.012, .028), LOOSE)
				return true
			_shake = .38
	var ray := _spray_ray if kind == BLOWER else _ray
	ray.from = before
	ray.to = p + velocity.normalized() * radius
	var result := get_world_3d().direct_space_state.intersect_ray(ray)
	if Settings.pc_detail and kind != LOOSE:
		var litres := (4.0 * PI / 3.0) * radius * radius * radius * (PACKED if kind == BALL else POWDER)
		if melt_at_fire(before, result.position if result else p, radius, litres):
			return true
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


# A piece of ice can use the same path, passing its actual water content.
# Take ownership only on a hit. The caller stops its sweep at the first solid.
func melt_at_fire(before: Vector3, end: Vector3, radius: float, litres: float, ignore: Array[RID] = []) -> bool:
	if not Settings.pc_detail or litres <= 0 or radius <= 0:
		return false
	var reach := radius + .045
	var sweep := AABB(before, Vector3.ZERO).expand(end).grow(reach)
	var source: Node
	var at := Vector3.ZERO
	var first := INF
	# A snow flurry or a tossed block need only check nearby household
	# flames. Mobile coals and wicks move with the prop that holds them.
	for fire in _fires:
		if _fixed_flames.has(fire):
			if not sweep.intersects(_fixed_flames[fire]):
				continue
		elif not fire.lit:
			continue
		elif fire.has_method("wick_world"):
			if not sweep.grow(.02).has_point(fire.wick_world()):
				continue
		elif not sweep.grow(.18).has_point(fire.coals_world()):
			continue
		for point: Vector3 in fire.flame_points():
			var nearest := before if before == end else Geometry3D.get_closest_point_to_segment(point, before, end)
			var distance := before.distance_squared_to(point)
			if distance >= first or point.distance_squared_to(nearest) > reach * reach:
				continue
			# A lid or pane can be thinner than the ball.
			_sight.from = before
			_sight.to = point
			_sight.exclude = ignore
			if distance > 0 and not get_world_3d().direct_space_state.intersect_ray(_sight).is_empty():
				continue
			source = fire
			first = distance
			at = point
	if not source:
		return false
	# A steady spray on one flame melts together. Reuse the flying snow's batch.
	for i in _melting:
		var m := _melts[i]
		if m.source == source and m.at.distance_squared_to(at) < .0025:
			m.radius = pow(m.radius ** 3 + radius ** 3, 1.0 / 3.0)
			m.litres += litres
			m.drawn = -1
			return true
	if _melting == _melts.size():
		return false
	var melt := _melts[_melting]
	melt.source = source
	melt.at = at
	melt.radius = radius
	melt.litres = litres
	melt.wait = 0
	melt.drawn = -1
	_melting += 1
	set_physics_process(true)
	return true


func melting_litres() -> float:
	var total := 0.0
	for i in _melting:
		total += _melts[i].litres
	return total


func clear_melts() -> void:
	WaterDrain.record_wiped(melting_litres())
	_melting = 0
	set_physics_process(active)
	_air.visible_instance_count = _count


func _thaw(dt: float) -> void:
	for i in range(_melting - 1, -1, -1):
		var m := _melts[i]
		m.wait -= dt
		if m.wait > 0:
			continue
		m.wait += MELT_STEP
		var hot := false
		if is_instance_valid(m.source):
			for point: Vector3 in m.source.flame_points():
				if point.distance_squared_to(m.at) < .0025:
					hot = true
					break
		if hot:
			var steam := minf(m.litres, MELT_LITRES)
			var out := Fire.douse(get_tree(), m.at, .045, steam, m.source)
			WaterDrain.record_evaporation(steam)
			m.radius *= pow(1.0 - steam / m.litres, 1.0 / 3.0)
			m.litres -= steam
			m.drawn = -1
			if not out and m.litres > 0:
				continue
		# As soon as the heat goes away, the rest runs down as ordinary water.
		if m.litres > 0:
			Water.splash(get_world_3d(), get_tree().current_scene, m.at, m.litres)
		_melting -= 1
		_melts[i] = _melts[_melting]
		_melts[_melting] = m
		m.source = null


func _impact(body: Node3D, at: Vector3, normal: Vector3, velocity: Vector3, kind: int, radius: float) -> void:
	var glass: bool = body.get_meta("surface", "") == "glass" or body.has_meta("sash")
	var speed := maxf(velocity.length() * .3, -normal.dot(velocity))
	if body.get_parent().has_meta("pc_canopy"):
		speed = velocity.length()   # a bough takes the whole blow, whichever way one leaf faces
	if not glass and (_shake <= 0 or kind == BALL):
		if trees.shake(at, speed * (.22 if kind == BLOWER else 1.0), self):
			_shake = .38
	var spread := radius * clampf(1.24 + .20 * speed, 1.4, 3.1)
	marks.stamp(body, at, normal, spread, glass)
	if kind == BALL or _thud <= 0:
		var gain := clampf(-10 + speed * 1.55, -9, 2) - (6 if kind == BLOWER else 0)
		Sounds.play("snow_glass" if glass else "snow_wall", at, gain, randf_range(.90, 1.07))
		_thud = .125
		for i in ((14 if Settings.pc_detail else 7) if kind == BALL else 2):
			var v := velocity.bounce(normal) * .14 + Vector3(randf_range(-.95,.95),randf_range(-.3,1.7),randf_range(-.95,.95))
			launch(at + normal * .035, v, randf_range(.009,.024), LOOSE)


func _land(p: Vector3, radius: float, kind: int) -> void:
	drive.deposit(p, minf(.045, radius * .39))
	if kind == BALL:
		Sounds.play("snow_scoop", p, -4, .91)


func _physics_process(dt: float) -> void:
	if active:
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
		if not done and (c.kind == BALL or (Settings.pc_detail and c.kind == CASCADE)):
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
	if _melting:
		_thaw(dt)
		for i in _melting:
			var m := _melts[i]
			if m.drawn == _count + i:
				continue
			var squash := Vector3(1.2, .7, 1.2) * m.radius
			m.drawn = _count + i
			_air.set_instance_transform(m.drawn, Transform3D(Basis.from_scale(squash), m.at - Vector3.UP * .025))
		if not active and not _melting:
			set_physics_process(false)
	if _air.visible_instance_count != _count + _melting:
		_air.visible_instance_count = _count + _melting
