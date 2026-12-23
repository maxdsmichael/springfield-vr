# PC cistern. Two real vessels share the existing toilet animation.
# Each flush spends the tank's actual contents. The float and supply
# valve decide when more water can come in.
extends Vessel

const FULL := 6.0
const PIPE := 6.55
const TRAP := 1.80
const LOW := .25
const LOW_MARK := .60
const MAIN := (FULL + TRAP - LOW) / 3.5
const SIPHON := 2.0    # litres needed to start a strong flush
const RISE := .265
const DROP := .038
const HANDLE := Vector3(-.21, -.166, .123)

var bowl := Bowl.new()
var valve: Knob
var bob: Holdable
var cover: Carried
var clogged := false
var supplied := 0.0
var spilt := 0.0
var _wc: Node
var _tank_surface: MeshInstance3D
var _rim: Water
var _port: Area3D
var _paper: Array[Carried] = []
var _start_l := 0.0
var _start_pool := 0.0
var _bowl_refill := 0.0
var _float_offset := 0.0
var _float_held := false
var _rush := 0.0
var _sound: AudioStreamPlayer3D
var _filling := false
var _last_level := TRAP
var _sent_l := 0.0
var _drain: StringName
var _room := ""   # whose meter the refill is on


# Keep the toilet's oval and the whirlpool drawn by its own behaviour.
# Both vessels use the ordinary stream catcher and water ledger.
class Bowl extends Vessel:
	var cistern: Node
	var lift := .116

	func _ready() -> void:
		add_to_group(GROUP)
		set_process(false)
		set_physics_process(false)

	func catches(from: Vector3) -> float:
		if cistern._wc.lid.angle() < .20 and from.y > global_position.y + deep:
			return -INF
		return super(from)

	func add(litres: float, colour := Water.COLOUR, warmth := 0.0) -> void:
		super(litres, colour, warmth)
		cistern.wake()

	func surface() -> Vector3:
		var high := clampf((water - TRAP) / (holds - TRAP), 0.0, 1.0)
		var low := clampf((TRAP - water) / (TRAP - LOW), 0.0, 1.0)
		return global_position + Vector3.UP * (deep - lift + lift * high - DROP * low)

	func tidy() -> void:
		water = TRAP
		set_liquid(Water.COLOUR)
		set_meta("water_temp", 0.0)


func _ready() -> void:
	add_to_group(GROUP)
	set_process(false)
	set_physics_process(false)


func fit(wc: Node, tank: MeshInstance3D, cap: MeshInstance3D, drawings: Dictionary, paint: Material, home: House) -> void:
	_wc = wc
	_wc.plumbing = self
	_wc.show_submerged_items()
	name = "Cistern"
	_open_seat(wc.seat)
	var china := tank.get_parent() as MeshInstance3D
	var floor_box := china.global_transform * china.mesh.get_aabb()
	var pool: AABB = wc.water.global_transform * wc.water.mesh.get_aabb()
	var base := tank.global_transform
	var front := base.basis.z
	_room = String(wc.get_meta("room").name)
	_drain = StringName(_room + "/toilet")
	# The opening begins above the glazed base, beneath the waterline.
	mouth = Vector2(.233, .073)
	bottom = mouth
	round = false
	deep = .355
	holds = deep * FULL / RISE
	china.add_child(self)
	global_transform = base.translated_local(Vector3.UP * .015)
	bowl.name = "Toilet bowl"
	bowl.cistern = self
	bowl.holds = TRAP + 5.35
	bowl.lift = floor_box.end.y - pool.end.y
	bowl.deep = bowl.lift + .071
	bowl.mouth = Vector2(.145, .187)
	bowl.bottom = Vector2(.10, .13)
	china.add_child(bowl)
	bowl.global_transform = Transform3D(base.basis, Vector3(pool.get_center().x, pool.end.y - .071, pool.get_center().z))
	cover = Carried.make(cap, home._solids, {"material": "ceramic", "mass": 1.7, "has_place": true, "solid": false})
	cover.within = .04
	cap.set_meta("carried", cover)
	# Reuse the room's hand collision for the hollow tank. Leave the
	# cavity open when the player removes the loose porcelain cover.
	var fixed := home._static_body(tank, Layers.HAND_WORLD, true)
	_wall(fixed, Vector3(0, .007, 0), Vector3(.50, .014, .18))
	for side in [-1.0, 1.0]:
		_wall(fixed, Vector3(.242 * side, .19, 0), Vector3(.016, .36, .18))
		_wall(fixed, Vector3(0, .19, .082 * side), Vector3(.47, .36, .016))
	var feed := _part(tank, "Supply pipe", drawings.cistern_feed, paint, Vector3(HANDLE.x, HANDLE.y, 0))
	_wall(fixed, feed.position, Vector3(.022, .023, .22))
	var grip := _part(tank, "moving toilet shutoff", drawings.cistern_key, paint, HANDLE)
	valve = Knob.new()
	valve.axis = Vector3.BACK
	valve.low = -PI * .5
	valve.high = 0.0
	valve.ticks = 4
	grip.add_child(valve)
	valve.within = .067
	valve.turned.connect(_turn)
	var float_part := _part(tank, "moving toilet float", drawings.cistern_float, paint, Vector3(-.15, .28, 0))
	bob = Holdable.new()
	bob.within = .032
	bob.allowed = func(_hand: XRController3D) -> bool: return not _covered(bob.part.global_position)
	bob.taken.connect(_take_float)
	bob.released.connect(_release_float)
	float_part.add_child(bob)
	# The handle lifts the chain of the rubber flap.
	var arm := _part(tank, "moving toilet trip arm", null, null, Vector3(-.205, .315, .06))
	var chain := _part(tank, "moving toilet chain", null, null, Vector3(.117, .043, .014))
	load("res://lib/pc_shapes/waterworks.gd").trip_arm(arm, chain)
	# The flap is part of the tank and stays shut. So the chain keeps its foot there, and only its top follows the arm.
	wc.handle.stroke_changed.connect(func() -> void:
		arm.rotation.z = deg_to_rad(3.0) * wc.handle.depth / wc.handle.travel
		chain.scale.y = 1.0 + .322 * sin(arm.rotation.z) / .274)
	_tank_surface = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(.468, .15)
	_tank_surface.mesh = plane
	_tank_surface.name = "moving water in cistern"
	_surface_mat = Water.surface_paint(Water.COLOUR, false)
	_tank_surface.material_override = _surface_mat
	_tank_surface.set_meta("no_ink", true)
	_tank_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tank_surface)
	_rim = Water.new()
	_rim.runoff = true
	china.add_child(_rim)
	_rim.global_position = Vector3(pool.get_center().x, floor_box.end.y, pool.get_center().z) + front * (floor_box.size.dot(front.abs()) * .5 + .025)
	_port = Area3D.new()
	_port.collision_layer = 0
	_port.collision_mask = Layers.ITEMS
	_port.monitorable = false
	_wall(_port, Vector3.UP * .087, Vector3(.171, .152, .204))
	bowl.add_child(_port)
	_port.body_entered.connect(_in_bowl)
	# Exit also fires during scene teardown. Defer until the overlap
	# list is current and the house can safely play the drain sound.
	_port.body_exited.connect(_check_trap.unbind(1), CONNECT_DEFERRED)
	tidy()


# A hinge normally spans its leaf with one box. Leave the .64 opening
# in the seat clear so a hand or a piece of paper can reach the bowl.
func _open_seat(seat: Hinge) -> void:
	var bounds: AABB = seat.part.mesh.get_aabb()
	var solid := seat.body.get_child(0) as CollisionShape3D
	if not solid or not solid.shape is BoxShape3D or bounds.size.min_axis_index() != 1:
		return
	solid.free()
	const PIECES := 16
	for i in PIECES:
		var points := PackedVector3Array()
		for end: int in [i, i + 1]:
			var angle := TAU * end / PIECES
			for side: float in [.64, 1.0]:
				for y: float in [-1.0, 1.0]:
					var edge := Vector3(cos(angle) * side, y, sin(angle) * side)
					points.append(edge * bounds.size * .5)
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		var piece := CollisionShape3D.new()
		piece.position = bounds.get_center()
		piece.shape = shape
		seat.body.add_child(piece)


func _wall(on: CollisionObject3D, at: Vector3, size: Vector3) -> void:
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	collision.position = at
	on.add_child(collision)


func _part(parent: Node3D, label: String, mesh: Mesh, paint: Material, at: Vector3) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = mesh
	piece.material_override = paint
	piece.position = at
	if label.begins_with("moving "):
		piece.set_meta("extras", {"tag": "moves"})
	parent.add_child(piece)
	return piece


func surface() -> Vector3:
	return global_position + Vector3.UP * minf(water / FULL * RISE, deep)


func _covered(point: Vector3) -> bool:
	var top := global_position.y + deep
	var at := cover.body.to_local(Vector3(point.x, top, point.z))
	return absf(at.y) < .09 and absf(at.x) < .26 and absf(at.z) < .10


func catches(from: Vector3) -> float:
	if from.y > global_position.y + deep and _covered(from):
		return -INF
	return super(from)


func add(litres: float, colour := Water.COLOUR, warmth := 0.0) -> void:
	super(litres, colour, warmth)
	wake()


func wake() -> void:
	set_physics_process(true)


func _turn(_way: int) -> void:
	if is_zero_approx(valve.share()):
		_hiss(false)
	wake()


func _take_float(hand: XRController3D) -> void:
	_float_offset = bob.part.global_position.y - hand.global_position.y
	_float_held = true
	wake()


func _release_float(_hand: XRController3D) -> void:
	_float_held = false
	wake()

# Only items inside this trap can obstruct it. A hand taking an item
# back out opens the drain immediately, even between flushes.
func _in_bowl(body_in: Node3D) -> void:
	var item := Holdable.of(body_in) as Carried
	if item and item != cover:
		item.mark_wet(bowl.surface())
		_check_trap()


func _check_trap() -> void:
	var solid := false
	var length := 0.0
	_paper.clear()
	for other in _port.get_overlapping_bodies():
		var item := Holdable.of(other) as Carried
		if not item or item == cover or item.broken or other.is_queued_for_deletion():
			continue
		if not item is PaperTowel and other.get_parent().has_method("flush_sheet"):
			_paper.append(item)
			length += item.box.size.y
		elif item.box.size.length() > .043:
			solid = true
	var was := clogged
	clogged = solid or _paper.size() >= 3 or length > .65
	if was != clogged:
		wake()
	if was and not clogged and bowl.water > TRAP:
		Sounds.play("drain_gurgle", bowl.global_position, -4.0)


func _clear_paper() -> void:
	for piece in _paper:
		if is_instance_valid(piece) and not piece.holder and is_instance_valid(piece.body):
			piece.body.get_parent().flush_sheet(piece)
	_paper.clear()


func begin(hand: XRController3D) -> bool:
	if water < LOW_MARK:
		Sounds.play("knob_click", _wc.handle.part.global_position, -16.0)
		if hand:
			Haptics.tick(hand, .22, 115.0)
		return false
	_check_trap()
	_hiss(false)
	_start_l = water
	_start_pool = bowl.water
	_sent_l = 0.0
	_bowl_refill = 0.0
	wake()
	return true


func _hiss(on: bool) -> void:
	if on == _filling:
		return
	_filling = on
	_surface_mat.set_shader_parameter("ripple", .6 if on else 0.0)
	if is_instance_valid(_sound):
		_sound.stop()
		_sound.queue_free()
		_sound = null
	if on:
		_sound = Sounds.play("toilet_refill", surface(), -1.0, lerpf(.83, 1.0, valve.share()))


func _empty_tank(dt: float) -> void:
	var before: float = _wc._t
	_wc._t += dt
	var down := smoothstep(0.0, _wc.SWIRL, _wc._t)
	var sent := minf(water, maxf(0.0, _start_l * down - _sent_l))
	water -= sent
	_sent_l += sent
	bowl.add(sent, liquid, float(get_meta("water_temp", 0.0)))
	_rush = smoothstep(0.0, .32, _wc._t) * clampf(_start_l / SIPHON, .1, 1.0)
	if clogged:
		_rush *= .32
	else:
		var remaining := lerpf(_start_pool, LOW, down) if _start_l >= SIPHON else TRAP
		_waste(bowl.water - remaining)
		if _start_l >= SIPHON and before < 1.3 and _wc._t >= 1.3:
			_clear_paper()
	_wc._phase += lerpf(2.5, _wc.FASTEST, down) * _wc.spin_dir * dt * .46 * _rush
	if _wc._t >= _wc.SWIRL:
		_bowl_refill = maxf(0.0, TRAP - bowl.water)


func _feed(dt: float) -> void:
	var held_down := _float_held and bob.part.position.y < .261
	var held_up := _float_held and not held_down
	_bowl_refill = minf(_bowl_refill, maxf(0.0, TRAP - bowl.water))
	var missing := maxf(FULL - water, 0.0) + _bowl_refill
	var incoming := 0.0 if held_up else MAIN * valve.share() * dt
	if not held_down:
		incoming = minf(incoming, missing)
	incoming = WaterDrain.supply(incoming, _room)
	_hiss(incoming > .0000001)
	if incoming > 0.0:
		var into_bowl := minf(_bowl_refill, incoming * _bowl_refill / maxf(.000001, missing))
		if into_bowl > 0:
			bowl.add(into_bowl)
			_bowl_refill -= into_bowl
		if incoming > into_bowl:
			super.add(incoming - into_bowl)
		supplied += incoming
		WaterDrain.cistern_supply_litres += incoming
	if _wc._t >= 0.0:
		_wc._t += dt
		_rush = move_toward(_rush, 0.0, dt * 1.6)
		_wc._phase += _wc.spin_dir * 4.0 * _rush * dt
		if (missing - incoming < .000001 or not _filling) and _rush == 0.0:
			_wc._t = -1.0


func _waste(amount: float) -> void:
	if amount <= 0.0:
		return
	amount = minf(amount, bowl.water)
	WaterDrain.record_drain(_drain, amount, bowl.liquid, &"toilet")
	bowl.water -= amount


func _show_level() -> void:
	_tank_surface.visible = water > .002
	_tank_surface.position.y = minf(deep, RISE * water / FULL)
	if not _float_held:
		bob.part.position.y = clampf(.015 + _tank_surface.position.y, .053, .28)
	var low := clampf((TRAP - bowl.water) / (TRAP - LOW), 0.0, 1.0)
	var high := clampf((bowl.water - TRAP) / (bowl.holds - TRAP), 0.0, 1.0)
	var still: bool = not clogged and _wc._t < 0.0 and absf(bowl.water - TRAP) < .00001
	_wc.water.visible = still
	_wc.whirl.visible = not still
	if not still:
		_wc._shape_pool(low, _rush, high * bowl.lift)
	if absf(_last_level - bowl.water) >= .11:
		_last_level = bowl.water
		bowl.level_changed.emit()


func _physics_process(dt: float) -> void:
	if _float_held and bob.holder:
		bob.part.position.y = clampf(bob.holder.global_position.y + _float_offset - global_position.y + .015, .053, .28)
	if _wc._t >= 0.0 and _wc._t < _wc.SWIRL:
		_empty_tank(dt)
	else:
		_feed(dt)
		if not clogged:
			_waste(minf(bowl.water - TRAP, dt * 3.6))
	# The standpipe returns extra fill water to the bowl. If that bowl
	# is obstructed the same water can subsequently flow over the rim.
	if water > PIPE:
		var excess := water - PIPE
		water -= excess
		bowl.add(excess, liquid, float(get_meta("water_temp", 0.0)))
	if bowl.water > bowl.holds:
		var overflow := bowl.water - bowl.holds
		_rim.set_liquid(bowl.liquid)
		_rim.flow = overflow / (dt * Water.FULL)
		_rim.poured = 0.0
		_rim.advance(dt)
		bowl.water -= _rim.poured
		spilt += _rim.poured
	elif _rim.flow > 0.0:
		_rim.flow = 0.0
	_show_level()
	if _wc._t < 0.0 and not _float_held and not _filling and _rim.flow == 0.0 and (clogged or bowl.water <= TRAP + .000001):
		set_physics_process(false)


func tidy() -> void:
	if not _wc:
		return
	set_physics_process(false)
	_hiss(false)
	water = FULL
	set_liquid(Water.COLOUR)
	set_meta("water_temp", 0.0)
	bowl.tidy()
	valve.turn_to(valve.high)
	_float_held = false
	_bowl_refill = 0.0
	_rush = 0.0
	_wc._t = -1.0
	_wc._phase = 0.0
	_rim.flow = 0.0
	_paper.clear()
	clogged = false
	supplied = 0.0
	spilt = 0.0
	_show_level()
