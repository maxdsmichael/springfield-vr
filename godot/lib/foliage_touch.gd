# Leaves part round whatever comes into them, then swing back. The moving is
# done in shaders/foliage_sway.gdshaderinc. This only says where and when,
# for a second or two, and sleeps while nothing is near a plant.
class_name FoliageTouch
extends Node3D

const SLOTS := 4
const RING := 1.7   # seconds until the last swing is too small to see
const STILL := 0.7   # seconds a thrown thing lies quiet before the leaves close over it
const PLAYER := 1 << 19   # XR Tools puts the body here itself
const GLANCE := 0.1   # seconds between looks at someone standing still in a plant
const STRIDE := 0.42   # metres through the leaves for each rustle

const PUSH: Array[StringName] = [&"foliage_push_0", &"foliage_push_1", &"foliage_push_2", &"foliage_push_3"]
const LEAN: Array[StringName] = [&"foliage_lean_0", &"foliage_lean_1", &"foliage_lean_2", &"foliage_lean_3"]

static var _here: FoliageTouch

var _slots: Array[Slot] = []
var _swishes: Array[AudioStream] = []
var _last_rustle := -1000
var _shrubs: Array[AABB] = []
var _glance := Timer.new()


class Slot:
	var body: Node3D
	var inside: Array[Area3D] = []
	var at: Vector3
	var lean: Vector3
	var reach := 0.0
	var opened := 0.0   # 0 to 1, so a sudden arrival is a quick push and not a jump
	var age := RING
	var quiet := 0.0
	var travel := 0.0


func _init() -> void:
	name = "FoliageTouch"
	set_process(false)
	for i in SLOTS:
		_slots.append(Slot.new())
	_glance.wait_time = GLANCE
	_glance.timeout.connect(_look)
	add_child(_glance)


func _enter_tree() -> void:
	_here = self


func _exit_tree() -> void:
	for i in SLOTS:
		RenderingServer.global_shader_parameter_set(PUSH[i], Vector4.ZERO)
	if _here == self:
		_here = null


func _ready() -> void:
	# The odd takes are leaves brushing past. The others crackle underfoot,
	# which is wrong for a green hedge.
	var takes := Sounds.takes("leaf_rustle")
	for i in range(0, takes.size(), 2):
		_swishes.append(takes[i])


func watch(plant: MeshInstance3D, crown: bool) -> void:
	var box := plant.global_transform * plant.mesh.get_aabb()
	if not crown:
		_shrubs.append(box.grow(-0.07))   # past the outermost tips
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	# The corners of a round crown are empty air.
	shape.shape.size = box.size * (0.8 if crown else 0.96)
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = PLAYER | Layers.HANDS | Layers.ITEMS
	area.monitorable = false
	area.add_child(shape)
	add_child(area)
	area.global_position = box.get_center()
	area.body_entered.connect(_enter.bind(area))
	area.body_exited.connect(_leave.bind(area))


# Something without a body of its own hit a plant, such as a snowball.
static func knock(at: Vector3, blow: Vector3) -> void:
	if not _here:
		return
	var slot := _here._free_slot()
	if slot:
		_here._open(slot, null, at, 0.5)
		slot.lean = (blow * 0.02).limit_length(0.12)
		_here._rustle(at, blow.length())


# Where a small flying thing goes into a shrub or hedge, or null. Trees have
# real branches to hit (branch_snow.gd). One already inside, thrown by
# somebody standing in the hedge, is let out.
static func pierced(from: Vector3, to: Vector3) -> Variant:
	if _here:
		for box in _here._shrubs:
			if not box.has_point(from):
				var at: Variant = box.intersects_segment(from, to)
				if at != null:
					return at
	return null


func _free_slot() -> Slot:
	var best: Slot = null
	for slot in _slots:
		if not slot.body and (not best or slot.age > best.age):
			best = slot
	return best


func _open(slot: Slot, body: Node3D, at: Vector3, reach: float) -> void:
	slot.body = body
	slot.inside.clear()
	slot.at = at
	slot.lean = Vector3.ZERO
	slot.reach = reach
	slot.opened = 0.0
	slot.age = 0.0
	slot.quiet = 0.0
	slot.travel = STRIDE   # the first touch is heard
	set_process(true)


func _enter(body: Node3D, area: Area3D) -> void:
	for slot in _slots:
		if slot.body == body:
			slot.inside.append(area)
			return
	# A prop put away in its home is not a visitor.
	if body is RigidBody3D and body.freeze and body.freeze_mode == RigidBody3D.FREEZE_MODE_STATIC:
		return
	var slot := _free_slot()
	if slot:
		var reach := 0.62 if _is_player(body) else 0.30 if body is RigidBody3D else 0.26
		_open(slot, body, _middle(body), reach)
		slot.inside.append(area)


func _leave(body: Node3D, area: Area3D) -> void:
	for slot in _slots:
		if slot.body == body:
			slot.inside.erase(area)
			if slot.inside.is_empty():
				slot.body = null
				set_process(true)   # it may have left between two glances
			return


static func _is_player(body: Node3D) -> bool:
	return body is CharacterBody3D


static func _middle(body: Node3D) -> Vector3:
	# A walker's body starts at the feet. The leaves meet the shins and hips.
	return body.global_position + (Vector3.UP * 0.45 if _is_player(body) else Vector3.ZERO)


# Someone resting in a plant holds it open. Nothing needs writing until they stir.
func _look() -> void:
	for slot in _slots:
		if slot.body and _middle(slot.body).distance_squared_to(slot.at) > 0.0004:
			set_process(true)
			return


func _process(dt: float) -> void:
	var busy := false
	var held := false
	for i in SLOTS:
		var slot := _slots[i]
		if slot.age >= RING:
			continue
		if slot.body and not is_instance_valid(slot.body):
			slot.body = null
		if slot.body:
			_follow(slot, dt)
			if slot.body and slot.quiet > STILL:
				held = true
				continue
		else:
			slot.age += dt
		slot.opened = minf(slot.opened + dt * 11.0, 1.0)
		var reach := slot.reach * smoothstep(0.0, 1.0, slot.opened) if slot.age < RING else 0.0
		busy = busy or slot.age < RING
		RenderingServer.global_shader_parameter_set(PUSH[i], Vector4(slot.at.x, slot.at.y, slot.at.z, reach))
		RenderingServer.global_shader_parameter_set(LEAN[i], Vector4(slot.lean.x, slot.lean.y, slot.lean.z, slot.age))
	set_process(busy)
	if busy or not held:
		_glance.stop()
	else:
		_glance.start()


func _follow(slot: Slot, dt: float) -> void:
	var now := _middle(slot.body)
	var step := now - slot.at
	slot.at = now
	var speed := step.length() / maxf(dt, 0.001)
	var drag := (step / maxf(dt, 0.001) * 0.045).limit_length(0.13)
	slot.lean = slot.lean.lerp(drag, 1.0 - exp(-9.0 * dt))
	slot.travel += step.length()
	if slot.travel >= STRIDE and speed > 0.25:
		slot.travel = 0.0
		_rustle(now, speed)
	slot.quiet = 0.0 if speed > 0.05 else slot.quiet + dt
	if slot.quiet > STILL and slot.body is RigidBody3D:
		slot.body = null   # let the leaves close over it


func _rustle(at: Vector3, speed: float) -> void:
	var now := Time.get_ticks_msec()
	if _swishes.is_empty() or now - _last_rustle < 140:
		return
	_last_rustle = now
	Sounds.play_stream(Sounds.decoded(_swishes.pick_random()), at,
			lerpf(-17.0, -6.0, clampf(speed / 4.0, 0.0, 1.0)), randf_range(0.88, 1.05))
