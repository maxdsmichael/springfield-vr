# A hurricane can roll a toy across the lawn. Only loose yard toys and the
# dog's plastic bowl catch the wind. Rain in a bowl adds real weight.
extends Node3D

const LOOSE := ["sand bucket", "chew bone", "dog bowl",
	"wooden block red", "wooden block yellow", "wooden block green"]
const STEP := 0.1   # seconds between pushes on the same toy
const MAX_SPEED := 1.65   # m/s from wind alone
const MAX_MASS := 0.6   # kg, including any water

var _weather: Node
var _items: Array[Carried] = []
var _yards: Array[AABB] = []
var _ray := PhysicsRayQueryParameters3D.new()
var _elapsed := 0.0
var _next := 0


func setup(app: Node, weather: Node) -> void:
	set_physics_process(false)
	_weather = weather
	var yard: Node = app.house.get_node_or_null("back-yard")
	if not yard:
		return
	for label: String in LOOSE:
		var prop := yard.get_node_or_null(NodePath(label))
		if prop and prop.has_meta("carried"):
			_items.append(prop.get_meta("carried"))
	for room: String in app.house.layout.get("yards", {}):
		if app.house.view.rooms.has(room):
			_yards.append(app.house.view.rooms[room])
	_ray.collision_mask = Layers.HAND_WORLD | Layers.WORLD | Layers.HINGED | Layers.MOVING
	app.house.tidying.connect(_tidy)


func change(active: bool) -> void:
	_elapsed = 0.0
	_next = 0
	set_physics_process(active and not _items.is_empty())


func _tidy() -> void:
	# Carried restores the home poses. Give them two seconds before the next gust.
	_elapsed = -2.0
	_next = 0


func _physics_process(dt: float) -> void:
	# Alternate halves so even in a squall at most three toys need checking at once.
	_elapsed += dt
	if _elapsed < STEP * 0.5:
		return
	_elapsed = fmod(_elapsed, STEP * 0.5)
	var wind: Vector2 = _weather.wind
	var speed := wind.length()
	if speed < 6.0:
		return
	var direction := Vector3(wind.x, 0.0, wind.y) / speed
	for i in range(_next, _items.size(), 2):
		_blow(_items[i], direction, speed)
	_next = 1 - _next


func _blow(item: Carried, direction: Vector3, speed: float) -> void:
	if not item.enabled or item.holder or item.second_holder or item.seat or item.has_place or item.broken:
		return
	var body := item.body
	if body.mass > MAX_MASS:
		return
	# Air pressure (half the air density times speed squared) acts on the
	# exposed face. Limit only the change in speed, preserving throws and falls.
	var box := body.global_transform * item.box
	var area := box.size.y * (absf(direction.z) * box.size.x + absf(direction.x) * box.size.z)
	var push := 0.6 * speed * speed * area * STEP / body.mass
	push = minf(push, minf(0.75, MAX_SPEED - body.linear_velocity.length()))
	if push < 0.15:
		return
	var center := box.get_center()
	if not _outside(center) or _weather.cover.in_rain_shadow(center):
		return
	# A low fence can block the gust even in open sky. Stop pushing against
	# obstacles, so the toy can go back to sleep when it reaches the fence.
	_ray.from = center
	_ray.to = center - direction * 2.8 + Vector3.UP * 0.55
	var space := get_world_3d().direct_space_state
	if not space.intersect_ray(_ray).is_empty():
		return
	_ray.to = center + direction * (0.5 * box.size.dot(direction.abs()) + 0.04)
	if not space.intersect_ray(_ray).is_empty():
		return
	if body.freeze or body.sleeping:
		item.knock_free()
		# Waking a body by hand doesn't signal RoomView to follow it.
		body.sleeping_state_changed.emit()
	body.apply_central_impulse(direction * push * body.mass)


func _outside(point: Vector3) -> bool:
	for yard in _yards:
		if yard.has_point(point):
			return true
	return false
