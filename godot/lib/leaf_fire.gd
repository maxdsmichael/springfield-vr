# A few active beds share their flame, smoke and ash draws. Idle piles
# are just the settled leaves in autumn_leaves, with no fire bodies.
extends Node3D

const LIMIT := 4
const ASH := 96
const PUFFS := 12
const STEP := 1.0 / 30.0
const Ground := preload("res://lib/leaf_ground.gd")


class Bed:
	var point: Vector3
	var anchor: Vector3
	var in_can := false
	var voice := AudioStreamPlayer3D.new()
	var hot := 0.0
	var next := 0.0
	var quiet := 0.0
	var age := 0.0
	var going := false
	var water := 0.0


var field: Node
var sources: Array[Node] = []
var beds: Array[Bed] = []
var burnt := 0
var _heat_time := 0.0
var _house: House
var _flames: MultiMesh
var _smoke: MultiMesh
var _ash: MultiMesh
var _can_ash: MeshInstance3D
var _elapsed := 0.0
var _points: Array[Vector3] = []
var _ash_count := 0
var _has_can_ash := false


func _ready() -> void:
	set_physics_process(false)


func setup(leaves: Node, house: House) -> void:
	set_process(false)
	field = leaves
	_house = house
	add_to_group(Fire.GROUP)
	for i in LIMIT:
		var bed := Bed.new()
		bed.voice.stream = Sounds.looping("leaf_burn")
		bed.voice.unit_size = 1.1   # it is all treble, and that carries: as loud as ever where you stand to light it...
		bed.voice.max_distance = 9   # ...and gone across the yard
		add_child(bed.voice)
		beds.append(bed)
	var tongue := CylinderMesh.new()
	tongue.top_radius = .025
	tongue.bottom_radius = .5
	tongue.height = 1
	tongue.radial_segments = 6
	tongue.rings = 5
	var ball := SphereMesh.new()
	ball.radial_segments = 36 if Settings.pc_detail else 7      # the shader folds small lobes into the puffs
	ball.rings = 18 if Settings.pc_detail else 3
	_flames = _batch(tongue, LIMIT * 7, 1)
	_smoke = _batch(ball, LIMIT * PUFFS, 2)
	_ash = _batch(ball, ASH, 0)
	if field.can:
		_can_ash = MeshInstance3D.new()
		_can_ash.set_meta("no_ink", true)
		_can_ash.mesh = ball
		var grey := StandardMaterial3D.new()
		grey.albedo_color = Color("#645960")
		grey.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_can_ash.material_override = grey
		_can_ash.position = Vector3.UP * .043
		_can_ash.scale = Vector3(.326,.046,.326)
		_can_ash.hide()
		field.can.add_child(_can_ash)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/fires.gd").leaf_fire(get_child(-3), get_child(-1), _can_ash)


static func paint(kind: int) -> ShaderMaterial:
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/leaf_fire.gdshader")
	ink.set_shader_parameter("kind", kind)
	return ink


func _batch(mesh: Mesh, size: int, kind: int) -> MultiMesh:
	var draw := MultiMeshInstance3D.new()
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true
	copies.mesh = mesh
	copies.instance_count = size
	copies.visible_instance_count = 0
	draw.multimesh = copies
	draw.material_override = paint(kind)
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(draw)
	return copies


func stop() -> void:
	set_process(false)
	set_physics_process(false)
	_heat_time = 0.0
	for bed in beds:
		bed.going = false
		bed.voice.stop()
	if _flames:
		_flames.visible_instance_count = 0
		_smoke.visible_instance_count = 0
	if _can_ash:
		_can_ash.hide()
	Fire.changed()


func tidy() -> void:
	stop()
	burnt = 0
	_ash_count = 0
	_has_can_ash = false
	if _ash:
		_ash.visible_instance_count = 0
	if _can_ash:
		_can_ash.hide()


func probe() -> void:
	if _has_can_ash and not _can_ash.visible:
		_can_ash.show()
	for source in sources:
		if source != self and is_instance_valid(source):
			for point: Vector3 in source.flame_points():
				ignite(point)


func ignite(point: Vector3) -> bool:
	if not field.visible:
		return false
	var in_can: bool = field.at_can(point)
	if not in_can and (point.y > .55 or field.ground.height(point) == Ground.OUT):
		return false
	var free: Bed
	for bed in beds:
		if not bed.going:
			free = bed
		elif bed.in_can == in_can and (in_can or bed.point.distance_squared_to(point) < .16):
			return false
	if not free:
		return false
	var leaf = field.contents.back() if in_can else field.nearest(point, .105)
	if not leaf or (field._damp > .65 and leaf.fuel == 0.0):
		return false
	free.in_can = in_can
	free.anchor = field.can_surface() if in_can else leaf.point
	free.point = free.anchor
	free.hot = 0.0
	free.age = 0.0
	free.next = 0.0
	free.quiet = 0.0
	free.water = 0.0
	free.going = true
	free.voice.global_position = free.point
	free.voice.volume_db = -17
	_house.walls.place(free.voice)
	if free.voice.stream:
		# Starting at the beginning avoids a seek in a long Ogg at ignition.
		free.voice.play()
	_eat(free, leaf)
	set_process(true)
	set_physics_process(true)
	Fire.changed()
	return true


# A pile leaves its own ash. Check only for things held above active
# flames, and leave the can itself out when the leaves burn inside it.
func _physics_process(dt: float) -> void:
	_heat_time += dt
	if _heat_time < 0.20:
		return
	var active := false
	for bed in beds:
		if bed.going and bed.quiet == 0.0:
			active = true
			var can := Holdable.of(field.can) as Carried if bed.in_can else null
			var hot := bed.hot > 0
			Fire.scorch_above(get_world_3d(), bed.point, 0.17 if hot else 0.11, 0.36 if hot else 0.19, _heat_time, can)
	_heat_time = 0.0
	if not active:
		set_physics_process(false)


func flame_points() -> Array[Vector3]:
	_points.clear()
	for bed in beds:
		if bed.going and bed.quiet <= 0.0:
			_points.append(bed.point + Vector3.UP * .055)
	return _points


func douse_at(at: Vector3, radius: float, litres: float) -> bool:
	var hit := false
	for bed in beds:
		if not bed.going or bed.point.distance_to(at) > radius + .17:
			continue
		bed.water += litres
		if bed.water > .007:
			bed.going = false
			bed.voice.stop()
			Sounds.play("hand_sizzle", bed.point, -7.0)
			Fire.changed()
			hit = true
	return hit


func _eat(bed: Bed, leaf) -> void:
	if leaf.fuel > 0.0:
		if bed.hot <= 0:
			Sounds.play("fluid_ignite", bed.point, -5.0)
		bed.hot = minf(5.0, bed.hot + .8 + leaf.fuel * 150.0)
	if not bed.in_can:
		bed.point = leaf.point + Vector3.UP * field._depth(leaf.layer)
	field.consume(leaf)
	if bed.in_can:
		_has_can_ash = true
		_can_ash.show()
	else:
		var slot := _ash_count % ASH
		_ash_count += 1
		var pose := Basis(Vector3.UP, leaf.yaw).scaled(Vector3(.16, .023, .12))
		_ash.set_instance_transform(slot, Transform3D(pose, leaf.point + Vector3.UP * .008))
		_ash.set_instance_color(slot, Color("#443940") if burnt % 2 else Color("#867A77"))
		_ash.visible_instance_count = mini(ASH, _ash.visible_instance_count + 1)
	burnt += 1
	bed.next = .096 if bed.hot > 0 else .38


func _process(dt: float) -> void:
	_elapsed += dt
	if _elapsed < STEP:
		return
	dt = minf(.15, _elapsed)
	_elapsed = 0.0
	var fire_count := 0
	var cloud_count := 0
	var active := false
	for bed in beds:
		if not bed.going:
			continue
		bed.age += dt
		bed.hot = maxf(0.0, bed.hot - dt)
		bed.next -= dt
		if bed.in_can:
			bed.point = field.can_surface()
			bed.voice.global_position = bed.point
		if bed.next <= 0.0 and bed.quiet == 0.0:
			var leaf
			if bed.in_can:
				if not field.contents.is_empty():
					leaf = field.contents.back()
			else:
				leaf = field.nearest(bed.anchor, .34)
			if leaf:
				_eat(bed, leaf)
			else:
				bed.quiet = .001
				Fire.changed()
		if bed.quiet > 0.0:
			bed.quiet += dt
			if bed.quiet > 2.2:
				bed.going = false
				bed.voice.stop()
				continue
		active = true
		var heat := smoothstep(0.0, .38, bed.hot)
		var fade := 1.0 - smoothstep(.0, .9, bed.quiet)
		bed.voice.volume_db = -15.5 + 13.5 * heat - 42.0 * (1.0 - fade)
		bed.voice.pitch_scale = .93 + heat * .13
		if fade > .01:
			fire_count = _flicker(bed, fire_count, heat, fade)
		cloud_count = _drift(bed, cloud_count, heat)
	_flames.visible_instance_count = fire_count
	_smoke.visible_instance_count = cloud_count
	if not active:
		set_process(false)


func _flicker(bed: Bed, index: int, heat: float, fade: float) -> int:
	var time := bed.age * 13.0
	var spread := .058 + heat * .052
	var h := (.155 + heat * .41) * fade
	for i in 1 if Settings.pc_detail else 7:      # there the first one is the whole fire
		var a := i * 2.4
		var high := h * (.81 + .19 * sin(time + i * 1.56)) * (1.0 if i == 0 else .72)
		var width := spread * (1.6 if i == 0 else 1.04) * fade
		var pos := bed.point + Vector3.UP * high * .45
		if i > 0:
			pos += Vector3(sin(a), 0, cos(a)) * spread * .77
		var shape := Basis.from_scale(Vector3(width, high, width))
		shape.y.x = high * .19 * sin(a + time * .58)
		shape.y.z = high * .09 * cos(time + a)
		_flames.set_instance_transform(index, Transform3D(shape, pos))
		_flames.set_instance_color(index, Color("#FFF391") if i % 3 == 0 else Color("#FF892A") if i % 2 else Color("#F35020"))
		index += 1
	return index


# Overlapping low-poly lobes swell, lean into the breeze and thin out.
# Use the same small batch for all the beds, even as the last one dies.
func _drift(bed: Bed, index: int, heat: float) -> int:
	var plume := bed.point
	if bed.in_can:
		plume.y = maxf(plume.y, field.can.to_global(Vector3.UP * .49).y)
	for i in PUFFS:
		var age := fposmod(bed.age - i * .18, 2.16)
		if age > bed.age or age < bed.quiet:
			continue
		var t := age / 2.16
		var width := (.19 + heat * .09) * (.32 + sin(PI * t)) * (1.0 - smoothstep(.68, 1.0, t))
		var p := plume + Vector3.UP * (.09 + heat * .21 + age * (.61 + heat * .31))
		p += field._wind * (.17 * age * age)
		p.x += .069 * sin(i * 4.3 + age * 3.5)
		p.z += .056 * cos(i * 1.7 + age * 2.4)
		var colour := Color("#857C7C") if i % 2 else Color("#9B918E")
		colour = colour.lerp(Color("#DCD6D3"), t)
		_smoke.set_instance_color(index, colour)
		_smoke.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3(1.17,.95,1.0) * width), p))
		index += 1
	return index
