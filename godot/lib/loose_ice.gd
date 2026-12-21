# A frozen drink can be lifted out by its top. Until it clears the rim the
# vessel owns it. Afterwards one of these reusable bodies owns those litres.
extends Node3D

const LIMIT := 8
const MIN_LITRES := 0.006
const STEP := 0.25
var grabber: HandGrabber
var weather: Node
var snow: Node
var fridge: Node
var stove: Node
var pieces: Array[Piece] = []
var drops := preload("res://lib/ice_drops.gd").new()
var _clearance := PhysicsShapeQueryParameters3D.new()


func setup(app: Node) -> void:
	grabber = app.grabber
	weather = app.weather
	snow = weather.snow_play
	add_child(drops)
	# At most four beads in flight per block for a four metre fall.
	drops.setup(LIMIT * 4, snow)
	add_to_group("loose_ice")
	app.house.tidying.connect(tidy)
	for prop in app.house.behaviours:
		if prop.has_method("in_oven"):
			stove = prop
		elif prop.has_method("cooling") and "_freezer_box" in prop:
			fridge = prop
	_clearance.collision_mask = Layers.WORLD | Layers.HAND_WORLD | Layers.ITEMS | Layers.HINGED | Layers.DOORS
	for i in LIMIT:
		var piece := Piece.new()
		pieces.append(piece)
		piece.name = "Block of ice %d" % (i + 1)
		piece.pool = self
		add_child(piece)
		weather.climate_changed.connect(piece.wake)
		app.house.appliance_power_changed.connect(piece.wake.unbind(1))
		if fridge:
			for door: Hinge in [fridge._freezer_hinge, fridge._fridge_hinge]:
				door.opened.connect(piece.wake)
				door.shut.connect(piece.wake)
	for cup in Water.vessels:
		if not cup.ice or not cup.body is RigidBody3D:
			continue
		cup.ice.breaking.connect(_broken.bind(cup))
		# A block the shape of a bottle cannot pass through its neck.
		if cup.mouth.x < cup.bottom.x or cup.mouth.y < cup.bottom.y:
			continue
		var lift := Lift.new()
		lift.name = "Lift ice"
		lift.pool = self
		lift.cup = cup
		cup.add_child(lift)


func total() -> float:
	var litres := 0.0
	for piece in pieces:
		litres += piece.litres
	return litres


func tidy() -> void:
	drops.tidy()
	for piece in pieces:
		if piece.litres > 0.0:
			WaterDrain.record_wiped(piece.litres)
			piece.park()
	snow.clear_melts()


func available() -> Piece:
	for piece in pieces:
		if piece.litres == 0.0:
			return piece
	return null


func shut(at: Vector3) -> bool:
	if not fridge:
		return false
	if fridge._freezer_box.has_point(at):
		return absf(fridge._freezer_hinge.angle()) <= fridge._freezer_hinge.shut_within
	return fridge._cooler_box.has_point(at) and absf(fridge._fridge_hinge.angle()) <= fridge._fridge_hinge.shut_within


func _broken(cup: Vessel) -> void:
	# A broken vessel spills the liquid separately. If all bodies are in
	# use its normal spill still accounts for the entire volume.
	var piece := available()
	if piece:
		piece.fill(cup)
		piece.grip.knock_free()
		piece.linear_velocity = (cup.body as RigidBody3D).linear_velocity


func lift_out(cup: Vessel, hand: XRController3D) -> void:
	var piece := available()
	if piece:
		var block := cup.ice.block
		piece.size_to(block.scale)
		_clearance.shape = piece.shape
		_clearance.transform = block.global_transform.orthonormalized()
		_clearance.exclude = [cup.body.get_rid()]
		if get_world_3d().direct_space_state.intersect_shape(_clearance, 1).is_empty():
			piece.fill(cup)
			grabber.take(hand, piece.grip)
			return
	grabber.finish_action(hand)


class Lift extends Holdable:
	var cup: Vessel
	var pool: Node
	var _start: float

	func _ready() -> void:
		within = clampf(cup.mouth.x * 0.7, 0.022, 0.05)
		priority = 1
		locks_hand = false
		taken.connect(_begin)
		released.connect(_rest)
		set_physics_process(false)

	func _reach_box() -> AABB:
		return AABB(Vector3.UP * cup.deep, Vector3.ZERO)

	func far_from(point: Vector3, spread: float) -> bool:
		return not cup.ice.block.visible or super(point, spread)

	func reach(point: Vector3) -> float:
		return point.distance_to(cup.to_global(Vector3.UP * cup.deep))

	func can_take(hand: XRController3D) -> bool:
		return not holder and not cup.sealed and cup.is_visible_in_tree() and cup.ice.litres >= MIN_LITRES \
				and cup.free_water() < maxf(.02, cup.ice.litres * .2) and cup.to_local(hand.global_position).y >= cup.deep - .02 \
				and not pool.shut(cup.ice.block.global_position) and pool.available() != null

	func _begin(hand: XRController3D) -> void:
		_start = cup.to_local(hand.global_position).y
		set_physics_process(true)

	func _rest(_hand: XRController3D) -> void:
		var block := cup.ice.block
		block.position.y = cup.section(0.0).y + block.scale.y * .5
		set_physics_process(false)

	func _physics_process(_dt: float) -> void:
		var fingers := cup.to_local(holder.global_position)
		if cup.sealed or not cup.is_visible_in_tree() or cup.ice.litres <= 0.0 or pool.shut(cup.global_position) \
				or Vector2(fingers.x, fingers.z).length() > cup.mouth.x + .085:
			pool.grabber.finish_action(holder)
			return
		var foot := cup.section(0.0).y
		var clear := cup.deep + .008
		var bottom := clampf(foot + fingers.y - _start, foot, clear)
		var block := cup.ice.block
		block.position.y = bottom + block.scale.y * .5
		if bottom >= clear:
			pool.lift_out(cup, holder)


class Piece extends RigidBody3D:
	var pool: Node
	var grip := Carried.new()
	var drawing := MeshInstance3D.new()
	var shape := CylinderShape3D.new()
	var clock := Timer.new()
	var litres := 0.0
	var _full := 0.0
	var _size: Vector3
	var _before: Vector3
	var _water: Vessel
	var _ignore: Array[RID] = []

	func _ready() -> void:
		process_mode = PROCESS_MODE_DISABLED
		hide()
		set_physics_process(false)
		var solid := CollisionShape3D.new()
		solid.shape = shape
		add_child(solid)
		physics_material_override = PhysicsMaterial.new()
		physics_material_override.friction = .09
		physics_material_override.bounce = .13
		set_meta("surface", "ice")
		drawing.set_meta("no_ink", true)
		drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drawing.material_override = VesselIce.paint()
		add_child(drawing)
		# The drawing is a child of the body. Carried.seen() can use the
		# body itself even while its changeable mesh is parked and empty.
		grip.kind = {"sound": "glass"}
		grip.enabled = false
		grip.allowed = func(_hand): return not pool.shut(global_position)
		grip.within = .045
		add_child(grip)
		grip.taken.connect(_moving.unbind(1))
		grip.released.connect(_moving.unbind(1))
		sleeping_state_changed.connect(_moving)
		_ignore.append(get_rid())
		clock.wait_time = STEP
		clock.process_callback = Timer.TIMER_PROCESS_PHYSICS
		clock.timeout.connect(advance.bind(STEP))
		add_child(clock)

	func fill(cup: Vessel) -> void:
		var block := cup.ice.block
		global_transform = block.global_transform.orthonormalized()
		drawing.mesh = block.mesh
		for key in [&"widths", &"bow", &"angle", &"square"]:
			drawing.set_instance_shader_parameter(key, block.get_instance_shader_parameter(key))
		_size = block.scale
		size_to(_size)
		litres = cup.ice.detach()
		_full = litres
		mass = maxf(.002, litres)
		process_mode = PROCESS_MODE_INHERIT
		grip.enabled = true
		show()
		sleeping = false
		_moving()

	func size_to(extent: Vector3) -> void:
		drawing.scale = extent
		shape.radius = maxf(.002, maxf(extent.x, extent.z))
		shape.height = maxf(.002, extent.y)
		var span := Vector3(shape.radius * 2, shape.height, shape.radius * 2)
		grip.box = AABB(-span * .5, span)
		grip._radius = -1.0

	func park() -> void:
		litres = 0.0
		_water = null
		clock.stop()
		if grip.second_holder:
			pool.grabber.finish_action(grip.second_holder)
		if grip.holder:
			pool.grabber.finish_action(grip.holder)
		grip.tidy()
		grip.enabled = false
		hide()
		set_physics_process(false)
		process_mode = PROCESS_MODE_DISABLED

	func wake() -> void:
		if litres > 0.0 and clock.is_stopped():
			clock.start()

	func _moving() -> void:
		_before = global_position
		var active := litres > 0.0 and (not sleeping or grip.holder != null)
		set_physics_process(active)
		grip.set_physics_process(active or grip.seat != null)
		wake()

	func _physics_process(_dt: float) -> void:
		# Ignore a teleport across rooms. The actual landing still counts.
		var at := global_position
		if _before.distance_squared_to(at) > .4 * .4:
			_before = at
		if _fire(_before, at):
			return
		if _water:
			_float_on_water(at)
		_before = at
		if (sleeping or freeze) and not grip.holder:
			set_physics_process(false)
			grip.set_physics_process(grip.seat != null)

	func _half_height() -> float:
		var up := absf(global_basis.y.y)
		return up * shape.height * .5 + sqrt(maxf(0.0, 1.0 - up * up)) * shape.radius

	func _float_on_water(at: Vector3) -> void:
		if grip.holder or freeze or _water.free_water() <= 0.0 or _water.catches(at) == -INF:
			_water = null
			return
		# Ice rides low, with about nine tenths under the surface.
		# Drag damps the bob without pinning the piece to a moving pan.
		var half := _half_height()
		var under := _water.surface().y - at.y + half
		if under <= 0.0:
			return
		var lift := Vessel.GRAVITY * minf(under / (1.8 * half), 1.12)
		var drag := linear_velocity * Vector3(3.0, 8.0, 3.0)
		apply_central_force((Vector3.UP * lift - drag) * mass)

	func _fire(start: Vector3, end: Vector3) -> bool:
		if pool.snow.melt_at_fire(start, end, maxf(shape.radius, shape.height * .5), litres, _ignore):
			park()
			return true
		return false

	func advance(seconds: float) -> void:
		if litres <= 0.0:
			return
		var at := global_position
		if not is_physics_processing() and _fire(at, at):
			return
		var cold: float = pool.fridge.cooling(at, at) if pool.fridge else 0.0
		_water = null
		var rate := .009 if grip.holder else .004
		if pool.stove and pool.stove.in_oven(at):
			rate += pool.stove.oven_heat * .08
		elif not grip.holder:
			if cold > 0.0 or (cold == 0.0 and pool.weather.season == "winter" and not pool.weather.cover.under_roof(at)):
				if sleeping or freeze:
					clock.stop()
				return
			if cold < 0.0:
				rate *= -cold
		var hit: Dictionary = pool.drops.below(at)
		var into: Vessel = pool.drops.receiver(at, hit)
		var half_height := _half_height()
		if into and into.free_water() > 0.0 and at.y - half_height <= into.surface().y + .01:
			rate += .007 + .08 * float(into.get_meta("water_temp", 0.0))
			if not grip.holder and not freeze:
				_water = into
				if sleeping:
					sleeping = false
					_moving()
		var drop := minf(litres, rate * seconds)
		grip.mark_wet(at)
		if grip.holder:
			grip.holder.set_meta("wet_until_ms", Time.get_ticks_msec() + Water.DAMP_MS)
		if grip.second_holder:
			grip.second_holder.set_meta("wet_until_ms", Time.get_ticks_msec() + Water.DAMP_MS)
		pool.drops.release(at + Vector3.DOWN * half_height, drop, hit, into)
		litres -= drop
		if litres <= 0.0:
			park()
		else:
			mass = maxf(.002, litres)
			size_to(_size * pow(litres / _full, 1.0 / 3.0))
