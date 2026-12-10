# Behaviour "beanbag": Homer's plump burnt-orange rumpus-room beanbag lounge chair.
#
# - Automatically detects the sunken seat cushion side vs the tall puffed backrest at any rotation,
#   facing the room's TV (`screen_middle()`) if one is in front of the chair, or straight out of the
#   seat bowl otherwise.
# - Pat or squeeze the seat bowl to sink down into the beanbag at low lounging height (`EYE = 0.96 m`);
#   push the thumbstick to stand back up in front of it.
# - Squashes and bulges elastically with a soft vinyl-and-beads `beanbag_plop` sound whenever sat in,
#   patted, or struck by a thrown prop, and sleeps (`set_physics_process(false)`) when at rest.
extends Node3D

const EYE := 0.96
const STAND_OUT := 0.56
const PAT_ABOVE := 0.28

var app: Node
var prop: MeshInstance3D
var seat: Holdable
var seats: Array[Dictionary] = []
var plops := 0

var _rest_scale := Vector3.ONE
var _squash := 0.0
var _target_squash := 0.0
var _seated_here := false
var _eye_world := Vector3.ZERO
var _next_plop := 0.0


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	if prop == null or prop.mesh == null:
		return
	_rest_scale = prop.scale
	_build_seat()
	set_physics_process(false)


func _build_seat() -> void:
	var shape := prop.mesh.generate_triangle_mesh()
	var world_box := prop.global_transform * prop.mesh.get_aabb()
	var floor_y := world_box.position.y
	var center := world_box.get_center()

	# Probe 8 horizontal directions around the beanbag to find the tall backrest vs low front seat scoop:
	var best_back_dir := -prop.global_basis.x.normalized()
	var best_diff := -INF
	var radius := minf(world_box.size.x, world_box.size.z) * 0.28
	for i in 8:
		var ang := TAU * float(i) / 8.0
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var h_back := _sample_height(shape, center + dir * radius)
		var h_front := _sample_height(shape, center - dir * radius)
		if h_back > -INF and h_front > -INF and (h_back - h_front) > best_diff:
			best_diff = h_back - h_front
			best_back_dir = dir

	var forward := (-best_back_dir).normalized()
	var seat_mid := Vector3(center.x, floor_y + 0.34, center.z) + forward * (radius * 0.32)
	var h_mid := _sample_height(shape, seat_mid)
	if h_mid > -INF:
		seat_mid.y = h_mid

	_eye_world = Vector3(center.x, floor_y + EYE, center.z) + forward * 0.04
	var stand := Vector3(center.x, floor_y, center.z) + forward * STAND_OUT

	var spot := Node3D.new()
	spot.name = "beanbag seat"
	add_child(spot)
	spot.global_position = seat_mid

	var half_xz := Vector3(world_box.size.x * 0.36, 0.0, world_box.size.z * 0.36)
	var cushion := AABB(
		Vector3(center.x - half_xz.x, floor_y + 0.14, center.z - half_xz.z),
		Vector3(half_xz.x * 2.0, maxf(seat_mid.y - floor_y, 0.28) + PAT_ABOVE, half_xz.z * 2.0)
	)
	var seat_info := {"eye": _eye_world, "forward": forward, "stand": stand, "cushion": cushion}

	seat = Holdable.new()
	seat.locks_hand = false
	seat.priority = -1
	seat.within = 0.08
	seat.measure = func(p: Vector3) -> float:
		return p.distance_to(p.clamp(cushion.position, cushion.end))
	seat.allowed = func(_hand: XRController3D) -> bool:
		return app == null or not ("player" in app) or app.player == null or not _eye_world.is_equal_approx(app.player.seat_eye)
	seat.taken.connect(_on_seat_taken)
	seat.hit.connect(func(_by: Node3D, at: Vector3, speed: float): plop(at, speed))
	spot.add_child(seat)
	seat_info.holdable = seat
	spot.add_to_group("seats")
	spot.set_meta("seat", seat_info)
	seats.append(seat_info)


func _sample_height(shape: TriangleMesh, at: Vector3) -> float:
	var inv := prop.global_transform.affine_inverse()
	var hit := shape.intersect_ray(inv * Vector3(at.x, 10.0, at.z), (inv.basis * Vector3.DOWN).normalized())
	return (prop.global_transform * (hit.position as Vector3)).y if not hit.is_empty() else -INF


func _on_seat_taken(hand: XRController3D) -> void:
	plop(_eye_world - Vector3(0.0, 0.45, 0.0), 2.4)
	if hand != null:
		Haptics.pulse(hand, 0.34, 0.045, 78.0)
	if app != null and "player" in app and app.player != null and not seats.is_empty():
		var info: Dictionary = seats[0]
		app.player.sit(_eye_world, facing(info), info.stand)
		_seated_here = true
		_target_squash = 0.14
		set_physics_process(true)


func plop(at: Vector3, speed := 1.8) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now >= _next_plop:
		_next_plop = now + 0.22
		plops += 1
		Sounds.play("beanbag_plop", at, linear_to_db(clampf(speed / 3.2, 0.28, 1.0)), randf_range(0.94, 1.07))
	_squash = maxf(_squash, clampf(speed * 0.055, 0.06, 0.18))
	set_physics_process(true)


func facing(seat_info: Dictionary) -> float:
	var looking: Vector3 = seat_info.forward
	var screen := _room_tv_screen()
	if screen != Vector3.INF:
		var to_tv := screen - (seat_info.eye as Vector3)
		to_tv.y = 0.0
		if to_tv.dot(looking) > 0.0:
			looking = to_tv
	return atan2(-looking.x, -looking.z)


func _room_tv_screen() -> Vector3:
	if app == null or not ("house" in app) or app.house == null:
		return Vector3.INF
	var room: Node = get_meta("room") if has_meta("room") else prop.get_parent()
	for b: Node in app.house.behaviours:
		if b.get_meta("room", null) == room and b.has_method("screen_middle"):
			return b.screen_middle()
	return Vector3.INF


func _physics_process(dt: float) -> void:
	var still_seated := false
	if _seated_here and app != null and "player" in app and app.player != null:
		still_seated = bool(app.player.seated) and _eye_world.is_equal_approx(app.player.seat_eye)
	_seated_here = still_seated
	_target_squash = 0.13 if _seated_here else 0.0
	_squash = move_toward(_squash, _target_squash, dt * (0.65 if _squash < _target_squash else 0.42))
	if prop != null:
		var bulge := 1.0 + _squash * 0.48
		prop.scale = Vector3(_rest_scale.x * bulge, _rest_scale.y * (1.0 - _squash), _rest_scale.z * bulge)
	if not _seated_here and _squash <= 0.001:
		if prop != null:
			prop.scale = _rest_scale
		set_physics_process(false)


func tidy() -> void:
	_seated_here = false
	_squash = 0.0
	_target_squash = 0.0
	if prop != null:
		prop.scale = _rest_scale
	set_physics_process(false)
