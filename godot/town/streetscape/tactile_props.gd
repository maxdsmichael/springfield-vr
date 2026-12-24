# Zero-idle-cost interactive tactile streetscape props built on Springfield VR's
# shared Holdable / HandGrabber / Player.sit architecture (docs/interactions.md):
#   1. BenchSeatHoldable: sit on any sidewalk bench or bus shelter waiting bench (Decision R8).
#   2. PivotPartHoldable: hinged curbside mailbox door (revealing hollow interior & letter),
#      pivoting red mailbox signal flag, spring-return corner postal drop-box chute, and
#      hinged galvanized curbside trash can lid.
#   3. SpinDrumHoldable: free-spinning 3-sided Transit Route Map Prism inside every bus shelter.
#
# None of these read controller squeeze directly (HandGrabber owns grabbing, Decision I1),
# none add physics bodies, and all keep `_process` / `_physics_process` disabled at rest.
extends RefCounted

const MeshBuilder := preload("res://town/streetscape/mesh_builder.gd")
const StreetProps := preload("res://town/streetscape/street_props.gd")


# Shared Holdable for sitting on a two-seat sidewalk bench or bus shelter waiting bench.
class BenchSeatHoldable extends Holdable:
	var _app: Node
	var _seat_box := AABB(Vector3(-0.74, -0.04, -0.24), Vector3(1.48, 0.28, 0.48))
	var _bench_node: Node3D
	var _eye_y := 1.15
	var _eye_z := -0.04
	var _stand_z := 0.59
	var _seat_half_x := 0.36

	func _init() -> void:
		locks_hand = false
		priority = -1
		within = 0.08
		set_process(false)
		set_physics_process(false)

	func configure(app: Node, bench_anchor: Node3D, is_shelter: bool) -> void:
		_app = app
		_bench_node = bench_anchor
		if is_shelter:
			_seat_box = AABB(Vector3(-0.90, -0.04, -0.22), Vector3(1.80, 0.28, 0.44))
			_eye_z = -0.24
			_stand_z = 0.42
			_seat_half_x = 0.44
		else:
			_seat_box = AABB(Vector3(-0.74, -0.04, -0.24), Vector3(1.48, 0.28, 0.48))
			_eye_z = -0.04
			_stand_z = 0.59
			_seat_half_x = 0.36
		taken.connect(_on_taken)

	func _reach_box() -> AABB:
		return _seat_box

	func reach(point: Vector3) -> float:
		if part == null:
			return INF
		var local := part.global_transform.affine_inverse() * point
		return local.distance_to(local.clamp(_seat_box.position, _seat_box.end))

	func _player() -> Node:
		if _app != null and "player" in _app and is_instance_valid(_app.player):
			return _app.player
		return null

	func can_take(_hand: XRController3D) -> bool:
		return holder == null and _player() != null

	func _on_taken(hand: XRController3D) -> void:
		var pl := _player()
		if pl == null or _bench_node == null or not pl.has_method("sit"):
			return
		var b_xf := _bench_node.global_transform
		var hand_local := b_xf.affine_inverse() * hand.global_position if hand != null else Vector3.ZERO
		var side_x := -_seat_half_x if hand_local.x < 0.0 else _seat_half_x
		var eye_world := b_xf * Vector3(side_x, _eye_y, _eye_z)
		if "seat_eye" in pl and (pl.seat_eye as Vector3).is_equal_approx(eye_world):
			return
		var stand_world := b_xf * Vector3(side_x, 0.0, _stand_z)
		var fwd := (b_xf.basis * Vector3(0.0, 0.0, 1.0)).normalized()
		var yaw := atan2(-fwd.x, -fwd.z)
		pl.sit(eye_world, yaw, stand_world)


# Lightweight hinged part holdable rotating around local +X in parent frame without feedback jitter.
class PivotPartHoldable extends Holdable:
	var _mode := "latch_door"   # "latch_door" | "detent_flag" | "spring_chute" | "propped_lid"
	var _dir_sign := 1.0        # +1 rotates +Y toward +Z (down/out); -1 rotates +Z toward +Y (up)
	var _max_rad := deg_to_rad(105.0)
	var _rest_rad := 0.0
	var _angle := 0.0
	var _vel := 0.0
	var _grab_offset := 0.0
	var _pivot_in_parent := Vector3.ZERO
	var _falls: Tween

	func _init() -> void:
		locks_hand = true
		within = 0.08
		set_process(false)
		set_physics_process(false)

	func configure(mode_name: String, dir_sign: float, max_deg: float, start_deg := 0.0, prio := 0) -> void:
		_mode = mode_name
		_dir_sign = dir_sign
		_max_rad = deg_to_rad(max_deg)
		_rest_rad = deg_to_rad(start_deg)
		_angle = _rest_rad
		priority = prio
		if mode_name == "detent_flag":
			within = 0.075
		taken.connect(_on_taken)
		released.connect(_on_released)

	func sync_initial_pose() -> void:
		if part != null:
			_pivot_in_parent = part.position
			part.rotation.x = _angle * _dir_sign

	func _hand_angle(c: XRController3D) -> float:
		var parent_n := part.get_parent() as Node3D
		if parent_n == null or c == null:
			return _angle
		var rel := parent_n.global_transform.affine_inverse() * c.global_position - _pivot_in_parent
		var yz := Vector2(rel.y, rel.z)
		if yz.length_squared() < 0.0004:
			return _angle
		# Map hand vector in parent YZ plane to positive opening angle [0..max_rad].
		if _mode == "latch_door" or _mode == "spring_chute":
			# At angle 0 part points +Y (atan2(z, y) = 0); opening toward +Z increases atan2(z, y).
			return atan2(rel.z, rel.y)
		elif _mode == "detent_flag":
			# At angle 0 flag points +Z (atan2(y, z) = 0); lifting toward +Y increases atan2(y, z).
			return atan2(rel.y, rel.z)
		else:
			# Propped trash lid: hinge at rear (-Z), lid extends +Z (atan2(y, z) = 0); lifting increases atan2(y, z).
			return atan2(rel.y, maxf(rel.z, -0.08))

	func _on_taken(c: XRController3D) -> void:
		if part == null:
			return
		_pivot_in_parent = part.position
		_grab_offset = wrapf(_hand_angle(c) - _angle, -PI, PI)
		_vel = 0.0
		if _mode == "latch_door" and _angle < 0.05:
			Sounds.play("door_unlatch", part.global_position, -5.0)
		elif _mode == "spring_chute" and _angle < 0.05:
			Sounds.play("door_unlatch", part.global_position, -4.0)
		set_process(true)

	func _on_released(c: XRController3D) -> void:
		if _mode == "detent_flag":
			var snap_to := _max_rad if _angle >= _max_rad * 0.5 else 0.0
			_angle = snap_to
			if part != null:
				part.rotation.x = _angle * _dir_sign
				Sounds.play("knob_click", part.global_position, -3.0)
			if c != null:
				Haptics.tick(c, 0.42, 195.0)
			set_process(false)
			return
		set_process(true)

	func _process(dt: float) -> void:
		if part == null:
			set_process(false)
			return
		if holder != null:
			var raw_target := _angle + wrapf(_hand_angle(holder) - _grab_offset - _angle, -PI, PI)
			var want := clampf(raw_target, 0.0, _max_rad)
			var prev := _angle
			_angle = lerpf(_angle, want, clampf(dt * 20.0, 0.0, 1.0))
			_vel = (_angle - prev) / maxf(dt, 0.001)
			part.rotation.x = _angle * _dir_sign
			Haptics.rub(holder, absf(_vel), 3.0, 0.10, 130.0)
			return

		# Released behavior by prop kind.
		if _mode == "latch_door":
			if _angle < deg_to_rad(9.0):
				_angle = move_toward(_angle, 0.0, dt * 3.2)
				part.rotation.x = _angle * _dir_sign
				if _angle <= 0.001:
					_angle = 0.0
					part.rotation.x = 0.0
					Sounds.play("door_latch", part.global_position, -5.0)
					set_process(false)
			else:
				set_process(false)
		elif _mode == "spring_chute":
			_angle = move_toward(_angle, 0.0, dt * 3.6)
			part.rotation.x = _angle * _dir_sign
			if _angle <= 0.001:
				_angle = 0.0
				part.rotation.x = 0.0
				Sounds.play("door_latch", part.global_position, -4.0)
				set_process(false)
		elif _mode == "propped_lid":
			if _angle >= deg_to_rad(66.0):
				_angle = move_toward(_angle, deg_to_rad(75.0), dt * 2.4)
				part.rotation.x = _angle * _dir_sign
				if absf(_angle - deg_to_rad(75.0)) <= 0.002:
					set_process(false)
			else:
				_vel += 14.0 * dt
				_angle = maxf(_angle - _vel * dt, 0.0)
				part.rotation.x = _angle * _dir_sign
				if _angle <= 0.001:
					_angle = 0.0
					_vel = 0.0
					part.rotation.x = 0.0
					Sounds.play("land_sheet_metal", part.global_position, -7.0)
					set_process(false)
		else:
			set_process(false)

	func tidy() -> void:
		if _falls:
			_falls.kill()
		_angle = _rest_rad
		_vel = 0.0
		if part != null:
			part.rotation.x = _angle * _dir_sign
		set_process(false)

	# Something has knocked against its post: the latch jumps, the door falls open by its own weight and
	# bounces once on its stop. A hand may catch it on the way.
	func clap() -> void:
		if holder or _angle > _max_rad * 0.5:
			return
		set_process(false)
		Sounds.play("door_unlatch", part.global_position, -5.0)
		if _falls:
			_falls.kill()
		_falls = create_tween().set_trans(Tween.TRANS_QUAD)
		var swing := func(to: float) -> void:
			if holder:
				_falls.kill()
				return
			_angle = to
			part.rotation.x = _angle * _dir_sign
		_falls.tween_method(swing, _angle, _max_rad, 0.34).set_ease(Tween.EASE_IN)
		_falls.tween_method(swing, _max_rad, _max_rad - 0.16, 0.08).set_ease(Tween.EASE_OUT)
		_falls.tween_method(swing, _max_rad - 0.16, _max_rad, 0.08).set_ease(Tween.EASE_IN)


# Free-spinning 3-sided Transit Route Map Prism Holdable inside every bus shelter.
class SpinDrumHoldable extends Holdable:
	const TEETH := 12
	const DRAG := 2.6
	const MAX_SPEED := 15.0

	var _angle := 0.0
	var _vel := 0.0
	var _last_hand_ang := 0.0
	var _grab_offset := 0.0
	var _tooth := 0
	var _pivot_in_parent := Vector3.ZERO

	func _init() -> void:
		locks_hand = true
		within = 0.085
		set_process(false)
		set_physics_process(false)

	func configure() -> void:
		taken.connect(_on_taken)
		released.connect(_on_released)

	func sync_initial_pose() -> void:
		if part != null:
			_pivot_in_parent = part.position
			_tooth = int(floorf(_angle / (TAU / float(TEETH))))

	func _hand_azimuth(c: XRController3D) -> float:
		var parent_n := part.get_parent() as Node3D
		if parent_n == null or c == null:
			return _angle
		var rel := parent_n.global_transform.affine_inverse() * c.global_position - _pivot_in_parent
		if Vector2(rel.x, rel.z).length_squared() < 0.0003:
			return _last_hand_ang
		return atan2(rel.x, rel.z)

	func _on_taken(c: XRController3D) -> void:
		if part == null:
			return
		_pivot_in_parent = part.position
		_last_hand_ang = _hand_azimuth(c)
		_grab_offset = wrapf(_last_hand_ang - _angle, -PI, PI)
		_vel = 0.0
		set_process(true)

	func _on_released(_c: XRController3D) -> void:
		_vel = clampf(_vel, -MAX_SPEED, MAX_SPEED)
		set_process(true)

	func _process(dt: float) -> void:
		if part == null:
			set_process(false)
			return
		if holder != null:
			var h_ang := _hand_azimuth(holder)
			var d_hand := wrapf(h_ang - _last_hand_ang, -PI, PI)
			_last_hand_ang = h_ang
			var target := _angle + wrapf(h_ang - _grab_offset - _angle, -PI, PI)
			var prev := _angle
			_angle = lerpf(_angle, target, clampf(dt * 22.0, 0.0, 1.0))
			_vel = lerpf(_vel, d_hand / maxf(dt, 0.001), 0.45)
			part.rotation.y = _angle
			_check_ratchet_tick(holder)
			if absf(_angle - prev) > 0.0001:
				Haptics.rub(holder, absf(_vel), 6.0, 0.08, 150.0)
			return

		# Coasting after release, with gentle 120-degree face detent when nearly still.
		_angle += _vel * dt
		_vel *= exp(-DRAG * dt)
		if absf(_vel) < 0.55:
			var face_step := TAU / 3.0
			var nearest_face := roundf(_angle / face_step) * face_step
			_angle = move_toward(_angle, nearest_face, dt * 1.35)
			if absf(_vel) < 0.05 and absf(_angle - nearest_face) < 0.002:
				_angle = nearest_face
				_vel = 0.0
				part.rotation.y = _angle
				set_process(false)
				return
		part.rotation.y = _angle
		_check_ratchet_tick(null)

	func _check_ratchet_tick(c: XRController3D) -> void:
		var now_tooth := int(floorf(_angle / (TAU / float(TEETH))))
		if now_tooth != _tooth:
			_tooth = now_tooth
			Sounds.play("spin_click", part.global_position, -5.0)
			if c != null:
				Haptics.tick(c, 0.24, 195.0)

	func tidy() -> void:
		_angle = 0.0
		_vel = 0.0
		_tooth = 0
		if part != null:
			part.rotation.y = 0.0
		set_process(false)


# Spawns a zero-mesh seat Holdable anchor onto `parent` for any sidewalk or bus shelter bench.
static func attach_bench_seat(
	parent: Node3D, app: Node, bench_xf: Transform3D, is_shelter: bool, label: String
) -> Node3D:
	var root := Node3D.new()
	root.name = label
	root.transform = bench_xf
	parent.add_child(root)

	var spot := Node3D.new()
	spot.name = "BenchSeat"
	spot.position = Vector3(0.0, 0.45, -0.24 if is_shelter else 0.02)
	root.add_child(spot)

	var seat := BenchSeatHoldable.new()
	seat.part = spot
	seat.configure(app, root, is_shelter)
	spot.add_child(seat)
	return root


# Builds the articulated parts ("moving mailbox door" & "moving mailbox flag") of a hero tactile
# curbside mailbox while merging its post, cross-brace, and hollow interior shell into `block_mb`.
static func add_tactile_mailbox(
	parent: Node3D, block_mb: RefCounted, xf: Transform3D,
	box_color: Color, flag_up: bool, opaque_mat: Material, label: String
) -> Node3D:
	StreetProps.add_rural_mailbox_body(block_mb, xf, box_color, true)

	var root := Node3D.new()
	root.name = label
	root.transform = xf
	parent.add_child(root)

	# Hinged front door at mailbox-local (0.0, 1.01, +0.24).
	var door_mb := MeshBuilder.new()
	StreetProps.append_mailbox_door_geometry(door_mb, Transform3D.IDENTITY, box_color)
	var door_mi := MeshInstance3D.new()
	door_mi.name = "moving mailbox door"
	door_mi.position = Vector3(0.0, 1.01, 0.24)
	door_mi.mesh = door_mb.commit(opaque_mat)
	door_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(door_mi)

	var door_hold := PivotPartHoldable.new()
	door_hold.part = door_mi
	door_hold.configure("latch_door", 1.0, 105.0, 0.0, 0)
	door_mi.add_child(door_hold)
	door_hold.sync_initial_pose()

	# Pivoting red signal flag at mailbox-local (+0.118, 1.11, +0.12).
	var flag_mb := MeshBuilder.new()
	StreetProps.append_mailbox_flag_geometry(flag_mb, Transform3D.IDENTITY)
	var flag_mi := MeshInstance3D.new()
	flag_mi.name = "moving mailbox flag"
	flag_mi.position = Vector3(0.118, 1.11, 0.12)
	flag_mi.mesh = flag_mb.commit(opaque_mat)
	flag_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flag_mi)

	var flag_hold := PivotPartHoldable.new()
	flag_hold.part = flag_mi
	flag_hold.configure("detent_flag", -1.0, 90.0, 90.0 if flag_up else 0.0, 1)
	flag_mi.add_child(flag_hold)
	flag_hold.sync_initial_pose()

	return root


# Builds the spring-return letter hopper ("moving dropbox chute") of a hero corner postal drop-box.
static func add_tactile_dropbox(
	parent: Node3D, block_mb: RefCounted, xf: Transform3D,
	opaque_mat: Material, label: String
) -> Node3D:
	StreetProps.add_postal_dropbox(block_mb, xf, false)

	var root := Node3D.new()
	root.name = label
	root.transform = xf
	parent.add_child(root)

	var chute_mb := MeshBuilder.new()
	StreetProps.append_dropbox_chute_geometry(chute_mb, Transform3D.IDENTITY)
	var chute_mi := MeshInstance3D.new()
	chute_mi.name = "moving dropbox chute"
	chute_mi.position = Vector3(0.0, 0.85, 0.255)
	chute_mi.mesh = chute_mb.commit(opaque_mat)
	chute_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(chute_mi)

	var chute_hold := PivotPartHoldable.new()
	chute_hold.part = chute_mi
	chute_hold.configure("spring_chute", 1.0, 52.0, 0.0, 0)
	chute_mi.add_child(chute_hold)
	chute_hold.sync_initial_pose()

	return root


# Builds the hinged conical metal lid ("moving trash lid") on a hollow galvanized curbside trash can.
static func add_tactile_trash_can(
	parent: Node3D, block_mb: RefCounted, xf: Transform3D,
	opaque_mat: Material, label: String
) -> Node3D:
	StreetProps.add_refuse_can(block_mb, xf, 1, false)

	var root := Node3D.new()
	root.name = label
	root.transform = xf
	parent.add_child(root)

	var lid_mb := MeshBuilder.new()
	StreetProps.append_trash_lid_geometry(lid_mb, Transform3D.IDENTITY)
	var lid_mi := MeshInstance3D.new()
	lid_mi.name = "moving trash lid"
	lid_mi.position = Vector3(0.0, 0.72, -0.225)
	lid_mi.mesh = lid_mb.commit(opaque_mat)
	lid_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lid_mi)

	var lid_hold := PivotPartHoldable.new()
	lid_hold.part = lid_mi
	lid_hold.configure("propped_lid", -1.0, 78.0, 0.0, 0)
	lid_mi.add_child(lid_hold)
	lid_hold.sync_initial_pose()

	return root


# Builds a complete bus shelter into `block_mb` and attaches its sit-able bench Holdable
# plus its rotating 3-sided Transit Route Map Prism ("moving timetable drum")!
static func add_tactile_bus_shelter(
	parent: Node3D, app: Node, block_mb: RefCounted, xf: Transform3D,
	opaque_mat: Material, label: String
) -> Node3D:
	StreetProps.add_bus_shelter(block_mb, xf, false)
	var under := xf * AABB(Vector3(-1.56, 0, -0.60), Vector3(3.12, 2.26, 1.20))      # it keeps the rain off
	app.weather.cover.shade(Rect2(under.position.x, under.position.z, under.size.x, under.size.z), under.end.y)

	var root := attach_bench_seat(parent, app, xf, true, label)

	var drum_mb := MeshBuilder.new()
	StreetProps.append_timetable_drum_geometry(drum_mb, Transform3D.IDENTITY)
	var drum_mi := MeshInstance3D.new()
	drum_mi.name = "moving timetable drum"
	drum_mi.position = Vector3(1.32, 1.36, 0.02)
	drum_mi.mesh = drum_mb.commit(opaque_mat)
	drum_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(drum_mi)

	var spin_hold := SpinDrumHoldable.new()
	spin_hold.part = drum_mi
	spin_hold.configure()
	drum_mi.add_child(spin_hold)
	spin_hold.sync_initial_pose()

	return root
