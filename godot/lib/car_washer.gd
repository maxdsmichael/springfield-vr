# The passenger-side bottle ahead of the coolant tank. The filler belongs
# to the same water system as a cup. Its gauge, cap and jets are drawn once.
extends Vessel

const BASE := Vector3(.489, .413, -1.803)
const CENTRE := Vector3(0, 0, -.021)
const ARM := Vector3(0, 0, -.076)
const EMPTY_MARK := .034
const SHOT := .060
const JET_TIME := .39
const BEADS := 24
const DRIP := .005

var cap: Knob
var gauge: MeshInstance3D
var low_lamp: MeshInstance3D
var jets: MultiMeshInstance3D
var _car: Node
var _hood: Hinge
var _flight := 0.0
var _age := 0.0
var _drip_at := 0.0
var _tint := Water.COLOUR
var _overflow := 0.0
var _spill_colour := Water.COLOUR
var _spill_in := 0.0
var _wet := 0.0
var _was_open := false


func _ready() -> void:
	add_to_group(GROUP)
	set_process(false)
	set_physics_process(false)


func fit(car: Node, drawings: Dictionary, paint: Material) -> void:
	_car = car
	for lid: Hinge in car.lids:
		if lid.part.name == &"moving car hood":
			_hood = lid
	if not _hood:
		free()
		return
	car.washer_tank = self
	name = "Washer reservoir"
	deep = .222
	mouth = Vector2(.043, .043)
	bottom = mouth
	holds = .60
	position = BASE + CENTRE
	car.frame.add_child(self)
	_part("washer bottle", drawings["washer-tank"], paint, -CENTRE)
	gauge = _part("washer level", drawings["washer-level"], paint, Vector3.UP * EMPTY_MARK - CENTRE)
	var shell := BoxShape3D.new()
	shell.size = Vector3(.184, .186, .225)
	_solid(self, shell, Vector3.UP * .095 - CENTRE)
	var neck := CylinderShape3D.new()
	neck.height = .028
	neck.radius = .056
	_solid(self, neck, Vector3.UP * .202)

	# The cap turns aside on a captive pin. Grab its round end even after
	# it has swung clear. The switch and cap both use the ordinary hands.
	var lid := _part("moving washer cap", drawings["washer-cap"], paint, Vector3.UP * .223 - ARM)
	lid.set_meta("extras", {"tag": "moves", "surface": "plastic"})
	var top := CylinderShape3D.new()
	top.height = .023
	top.radius = .063
	_solid(lid, top, ARM + Vector3.UP * .011)
	cap = Knob.new()
	cap.axis = Vector3.UP
	cap.low = 0.0
	cap.high = deg_to_rad(108.0)
	cap.allowed = _can_open
	cap.measure = _reach
	lid.add_child(cap)
	cap.within = .094
	cap.turned.connect(_turn)
	cap.released.connect(_settle)

	_surface = MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2(2, 2)
	_surface.mesh = disc
	_surface_mat = Water.surface_paint(liquid, true)
	_surface.material_override = _surface_mat
	_surface.scale = Vector3(.043, 1, .043)
	_surface.set_meta("no_ink", true)
	add_child(_surface)
	low_lamp = car.dashboard.warning(car.frame)
	_build_jets()
	tidy()


func _part(title: String, shape: Mesh, paint: Material, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.name = title
	node.position = at
	node.material_override = paint
	add_child(node)
	return node


func _solid(parent: Node3D, shape: Shape3D, at: Vector3) -> void:
	var shell := StaticBody3D.new()
	shell.collision_layer = Layers.HAND_WORLD | Layers.WORLD
	shell.collision_mask = 0
	shell.set_meta("surface", "plastic")
	shell.set_meta("car_wash", _car.wash)
	var block := CollisionShape3D.new()
	block.shape = shape
	block.position = at
	shell.add_child(block)
	parent.add_child(shell)


func _reach(point: Vector3) -> float:
	return point.distance_to(cap.part.to_global(ARM + Vector3.UP * .011))


func _can_open(_hand: XRController3D) -> bool:
	return _hood.angle() > deg_to_rad(30)


func _turn(_way: int) -> void:
	sealed = cap.share() < .80


func _settle(hand: XRController3D) -> void:
	var opened := cap.share() >= .5
	cap.turn_to(cap.high if opened else 0.0)
	sealed = not opened
	if opened != _was_open:
		_was_open = opened
		Haptics.tick(hand, .39)
		Sounds.play("knob_click", cap.part.global_position, -12, 1.12 if opened else .91)


func catches(from: Vector3) -> float:
	if not _can_open(null):
		return -INF
	return super(from)


# The two sight strips start at the empty mark. Read their span from the
# drawing so the view down the open filler meets the exact same waterline.
func _height() -> float:
	return EMPTY_MARK + gauge.get_aabb().end.y * clampf(water / holds, 0.0, 1.0)


func surface() -> Vector3:
	return to_global(Vector3.UP * _height())


func _level() -> void:
	var share := clampf(water / holds, 0.0, 1.0)
	gauge.visible = share > .0001
	gauge.scale.y = maxf(.001, share)
	_surface.position.y = _height()
	_surface.visible = share > .0001
	# The shared water shader is unlit. Shade the liquid farther down the
	# blue sleeve, keeping its actual mixture for the spray and runoff.
	var tint := liquid * Color.WHITE.lerp(Color(.32, .81, .96), smoothstep(0.0, .23, liquid.b - liquid.r))
	_surface_mat.set_shader_parameter("water", tint.darkened(.35 - .27 * share))
	low_lamp.visible = water <= SHOT + .00001


func add(litres: float, colour := Water.COLOUR, warmth := 0.0) -> void:
	if litres <= 0.0:
		return
	if sealed or not _can_open(null):
		_runoff(litres, colour)
		return
	var kept := minf(litres, maxf(0.0, holds - water))
	super(kept, colour, warmth)
	var excess := litres - kept
	if excess > 0.0:
		_overflow += excess
		_spill_colour = _spill_colour.lerp(colour, excess / _overflow)
	_level()
	_wet = .4
	set_physics_process(true)


func pump(hand: XRController3D) -> float:
	if water <= 0.0:
		Haptics.pulse(hand, .22, .042, 119.0)
		return 0.0
	var dose := water if water <= SHOT + .000001 else SHOT
	water -= dose
	_flight += dose
	_tint = liquid
	_age = 0.0
	_drip_at = 1.18   # first return stroke
	_level()
	set_physics_process(true)
	Haptics.tap(hand, .36)
	Sounds.play("spray_mist", _car.frame.to_global(Vector3(0, .856, -1.024)), -9.0, 1.08)
	return minf(dose / SHOT, 1.0)


func falling() -> float:
	return _flight + _overflow


func _runoff(litres: float, colour: Color) -> void:
	# Reuse the car's actual sill and the existing falling-drop pool. A
	# container can catch the runoff, even if moved there during the fall.
	var start: Vector3 = _car.wash.shed_point(global_position, Vector3.UP)
	var drops: Node = _car.app.weather.loose_ice.drops
	var hit: Dictionary = drops.below(start)
	drops.release(start, litres, hit, drops.receiver(start, hit), colour)


func _build_jets() -> void:
	jets = MultiMeshInstance3D.new()
	jets.name = "Windshield fans"
	jets.set_meta("no_ink", true)
	jets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bead := SphereMesh.new()
	bead.radius = .0033
	bead.height = .015
	bead.rings = 3
	bead.radial_segments = 7
	bead.material = Water.paint()
	jets.multimesh = MultiMesh.new()
	jets.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	jets.multimesh.mesh = bead
	jets.multimesh.instance_count = BEADS * 2
	_car.frame.add_child(jets)


func _spray() -> void:
	var n := 0
	var dose := minf(_flight / SHOT, 1.0)
	var count := ceili(BEADS * dose)
	for side in 2:
		var x := -.368 + .612 * side
		var start := Vector3(x, .868, -1.041)
		for i in count:
			# Three dice for each drop: when it leaves, to which side it goes and how high it lands. Counted
			# off instead, the drops flew in three straight rows, the same from both nozzles.
			var own := hash(Vector2i(i, side))
			var t := (_age - .22 * (i + (own & 1023) / 1023.0) / BEADS) / (JET_TIME - .22)
			if t < 0.0 or t >= 1.0:
				continue
			var fan := .156 * ((own >> 10 & 1023) / 1023.0 - .5)
			var end: Vector3 = _car._screen(x + fan, .227 + .054 * ((own >> 20 & 1023) / 1023.0 - .5))
			var point := start.lerp(end, t) + Vector3.UP * (.17 * t * (1.0 - t))
			var axis := (end - start + Vector3.UP * (.17 - .34 * t)).normalized()
			var basis := Basis(axis.cross(Vector3.UP).normalized(), axis, Vector3.ZERO)
			basis.z = basis.x.cross(axis)
			jets.multimesh.set_instance_transform(n, Transform3D(basis, point))
			n += 1
	jets.multimesh.visible_instance_count = n


func _physics_process(dt: float) -> void:
	if _flight > 0.0:
		_age += dt
		if _age <= JET_TIME:
			_spray()
		elif jets.multimesh.visible_instance_count > 0:
			jets.multimesh.visible_instance_count = 0
		if _age >= _drip_at:
			# A cup or paper towel slipped under the sill partway through
			# the trickle gets only the drops that reach it from then on.
			var drop := _flight if _flight < DRIP + .000001 else DRIP
			_runoff(drop, _tint)
			_flight -= drop
			_drip_at += .047
	if _overflow > 0.0:
		_spill_in -= dt
		if _spill_in <= 0.0:
			_runoff(_overflow, _spill_colour)
			_overflow = 0.0
			_spill_in = .09
	if _wet > 0.0:
		_wet = maxf(_wet - dt, 0.0)
		_surface_mat.set_shader_parameter("ripple", _wet * 2.5)
	if _flight == 0.0 and _overflow == 0.0 and _wet == 0.0:
		set_physics_process(false)


func tidy() -> void:
	set_physics_process(false)
	_wet = 0.0
	_flight = 0.0
	_overflow = 0.0
	_spill_in = 0.0
	_age = 0.0
	_was_open = false
	_surface_mat.set_shader_parameter("ripple", 0.0)
	jets.multimesh.visible_instance_count = 0
	cap.turn_to(0.0)
	sealed = true
	water = 3.0 * SHOT
	set_liquid(Water.COLOUR)
	set_meta("water_temp", 0.0)
	_level()
