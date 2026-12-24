# Behaviour "slingshot": Bart's wooden Y-fork slingshot in his toy box.
#
# How it feels in VR:
#   - Hold the wooden Y-frame in one hand.
#   - Tap the holding hand's top thumb button to pop a glossy bouncy marble right into the leather pouch
#     one-handed—or bring any small loose prop (Bart's yellow rubber ball, Maggie's blocks, etc.) near the
#     pouch with your off-hand to seat it as ammunition.
#   - Pinch the leather pouch with your off-hand, draw back up to half a metre against progressive rubber
#     stretch ticks in both hands, sight through the wooden Y-fork, and release to launch! (Pulling and
#     snapping an empty pouch automatically launches a pocket marble so every draw fires cleanly.)
#   - Sleeps at zero CPU cost whenever resting in the toy box or on the floor.
#
# The bands and the pouch hang on the slingshot itself (the game model's own stiff band is left out by the
# room spec), so they go wherever it goes, dropped, knocked or tidied, with nothing to update while it lies
# still. The marbles are made at load and taken in turn: the eleventh shot fires the first marble again.
extends Node3D

const FORK_L := Vector3(-0.036, 0.218, 0.0)
const FORK_R := Vector3(0.036, 0.218, 0.0)
const POUCH_REST := Vector3(0.0, 0.198, 0.0)
const MIN_FIRE_DRAW := 0.11
const MAX_DRAW := 0.54
const MAX_LAUNCH_SPEED := 16.5
const MAX_AMMO_SIZE := 0.24
const MAX_MARBLES := 10
const BAND_COLOUR := Color("#E2A83C")
const POUCH_COLOUR := Color("#6B3E24")
const MARBLE_COLOUR := Color("#3B9AE8")

var app: Node
var prop: MeshInstance3D
var carried: Carried
var pouch_grip: Holdable
var loaded_item: Carried
var shots := 0
var marbles: Array[Carried] = []   # marbles in play, the one fired longest ago first
var _spare: Array[Carried] = []    # marbles put away: made at load, so a shot makes nothing new

var _pouch_node: Node3D
var _pouch_mesh: MeshInstance3D
var _band_l: MeshInstance3D
var _band_r: MeshInstance3D
var _folded: MeshInstance3D        # on the PC: the pouch bent round a marble. At rest it hangs flat
var _slack := Vector3.ZERO         # where the right band ends, seen from the pouch: at rest,
var _ear := Vector3.ZERO           # and from the bent pouch. The left band ends on its other side
var _rest_basis := Basis.IDENTITY
var _fork_l_local := FORK_L
var _fork_r_local := FORK_R
var _pouch_rest_local := POUCH_REST
var _handle_local := Vector3(0.0, -0.05, 0.0)
var _fork_right_local := Vector3.RIGHT
var _draw_dist := 0.0
var _last_tick_dist := 0.0
var _thumb_was := false
var _fire_cooldown := 0.0
var _ammo_query: PhysicsShapeQueryParameters3D


class PouchGrip extends Holdable:
	var owner_slingshot: Node

	func _init(s: Node) -> void:
		owner_slingshot = s
		priority = 3
		within = 0.085
		locks_hand = true

	func can_take(hand: XRController3D) -> bool:
		return owner_slingshot != null and owner_slingshot.carried != null \
				and owner_slingshot.carried.holder != null \
				and hand != owner_slingshot.carried.holder and hand != holder

	func reach(point: Vector3) -> float:
		return point.distance_to((owner_slingshot._pouch_node as Node3D).global_position)

	func _reach_frame() -> Node3D:
		return owner_slingshot._pouch_node

	func _reach_box() -> AABB:
		return AABB(Vector3(-0.03, -0.03, -0.03), Vector3(0.06, 0.06, 0.06))

	func where() -> Vector3:
		return (owner_slingshot._pouch_node as Node3D).global_position

	func grip_at(hand: Transform3D) -> Transform3D:
		var palm := hand * Hands.GRIP
		return hand.translated((owner_slingshot._pouch_node as Node3D).global_position - palm)


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	carried = prop.get_meta("carried", null)
	if carried == null:
		set_physics_process(false)
		return
	_measure_forks()

	# On the slingshot itself, so they go where it goes. Standing on their own in the room, they stayed with
	# their outlines where it was let go, and on the floor when tidying took it home.
	_pouch_node = Node3D.new()
	_pouch_node.name = "slingshot pouch"
	prop.add_child(_pouch_node)

	_pouch_mesh = MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.044, 0.026, 0.016)
	_pouch_mesh.mesh = pm
	_pouch_mesh.material_override = _flat_mat(POUCH_COLOUR)
	Stuff.whole(_pouch_mesh, "leather")
	_pouch_node.add_child(_pouch_mesh)
	if not Settings.pc_detail:
		app.house.box_lines(_pouch_mesh, AABB(-pm.size * 0.5, pm.size))

	var band_cyl := CylinderMesh.new()
	band_cyl.top_radius = 0.0038
	band_cyl.bottom_radius = 0.0038
	band_cyl.height = 1.0
	band_cyl.radial_segments = 6
	band_cyl.rings = 0
	var band_mat := _flat_mat(BAND_COLOUR)
	_band_l = _make_band(band_cyl, band_mat, "band left")
	_band_r = _make_band(band_cyl, band_mat, "band right")
	if Settings.pc_detail:
		var drawn: GDScript = load("res://lib/pc_shapes/toolbox.gd")
		_folded = drawn.pouch(_pouch_mesh)
		drawn.ties(prop, _fork_l_local, _fork_r_local)
		app.house.outline(_pouch_mesh)
		app.house.outline(_folded)
		_slack = Vector3(0.0, 0.0, 0.0044)
		_ear = Vector3(0.0207, 0.0, -0.0035)
		var right := ((_fork_r_local - _fork_l_local) * Vector3(1, 0, 1)).normalized()   # it hangs in line with the fork
		_rest_basis = Basis(right, Vector3.UP, right.cross(Vector3.UP))

	pouch_grip = PouchGrip.new(self)
	_pouch_node.add_child(pouch_grip)
	pouch_grip.taken.connect(_on_pouch_taken)
	pouch_grip.released.connect(_on_pouch_released)

	carried.taken.connect(func(c: XRController3D):
		_thumb_was = false
		_seat_upright_grip(c)
		set_physics_process(true))
	carried.released.connect(func(_c: XRController3D):
		if pouch_grip.holder != null:
			app.grabber.release(pouch_grip.holder)
		_release_unfired_ammo()
		_rest_pose()
		set_physics_process(false))

	var marble_mat := _flat_mat(MARBLE_COLOUR)
	for i in MAX_MARBLES:
		_spare.append(_make_marble(marble_mat, i + 1))
	_rest_pose()
	set_physics_process(false)


func _flat_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.9
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


func _make_band(mesh: CylinderMesh, mat: StandardMaterial3D, band_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = band_name
	mi.mesh = mesh
	mi.material_override = mat
	prop.add_child(mi)
	Stuff.whole(mi, "rubber")
	return mi


func _measure_forks() -> void:
	if prop.mesh == null:
		return
	var box := prop.mesh.get_aabb()
	var mid := box.get_center()
	_handle_local = Vector3(mid.x, box.position.y + box.size.y * 0.17, mid.z)
	if prop.mesh.get_surface_count() == 0:
		_fork_l_local = Vector3(mid.x - box.size.x * 0.38, box.position.y + box.size.y * 0.62, mid.z)
		_fork_r_local = Vector3(mid.x + box.size.x * 0.38, box.position.y + box.size.y * 0.62, mid.z)
		_pouch_rest_local = (_fork_l_local + _fork_r_local) * 0.5 - Vector3(0.0, box.size.y * 0.05, 0.0)
		return
	var all_verts := PackedVector3Array()
	for s in prop.mesh.get_surface_count():
		var sv: PackedVector3Array = prop.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		all_verts.append_array(sv)
	var axis := 0 if box.size.x >= box.size.z else 2
	_fork_right_local = Vector3.RIGHT if axis == 0 else Vector3.BACK
	# Find the height band (42%..96% of height) where the two wooden Y-fork tips reach maximum spread:
	var best_span := -1.0
	var best_slice_verts: Array[Vector3] = []
	var best_split := mid[axis]
	for band in 8:
		var t0 := 0.42 + 0.54 * (float(band) / 8.0)
		var t1 := t0 + 0.10
		var y0 := box.position.y + box.size.y * t0
		var y1 := box.position.y + box.size.y * t1
		var lo := INF
		var hi := -INF
		var slice_v: Array[Vector3] = []
		for v in all_verts:
			if v.y >= y0 and v.y <= y1:
				slice_v.append(v)
				lo = minf(lo, v[axis])
				hi = maxf(hi, v[axis])
		if slice_v.size() >= 4 and (hi - lo) > best_span:
			best_span = hi - lo
			best_slice_verts = slice_v
			best_split = (lo + hi) * 0.5
	var sum_l := Vector3.ZERO
	var n_l := 0
	var sum_r := Vector3.ZERO
	var n_r := 0
	for v in best_slice_verts:
		if v[axis] <= best_split:
			sum_l += v
			n_l += 1
		else:
			sum_r += v
			n_r += 1
	if n_l > 0 and n_r > 0:
		_fork_l_local = sum_l / float(n_l)
		_fork_r_local = sum_r / float(n_r)
	else:
		_fork_l_local = Vector3(mid.x - box.size.x * 0.38, box.position.y + box.size.y * 0.62, mid.z)
		_fork_r_local = Vector3(mid.x + box.size.x * 0.38, box.position.y + box.size.y * 0.62, mid.z)
	_pouch_rest_local = (_fork_l_local + _fork_r_local) * 0.5 - Vector3(0.0, box.size.y * 0.05, 0.0)
	# The fist closes a third of the way up from the foot to the fork tips: by the tips, not the whole height,
	# which counted the game's stiff band (left out now) and would move the grip if it ever came back.
	_handle_local.y = box.position.y + ((_fork_l_local.y + _fork_r_local.y) * 0.5 - box.position.y) * 0.33


func _seat_upright_grip(hand: XRController3D) -> void:
	# Right-handed frame (det = +1): X = fork_r, Y = UP, Z = fork_r x UP, so wooden Y-fork stands upright in the fist!
	var fork_r := _fork_right_local.normalized()
	var fork_back := fork_r.cross(Vector3.UP).normalized()
	var sling_frame := Basis(fork_r, Vector3.UP, fork_back).orthonormalized()
	var grip_basis := sling_frame.inverse()
	var grip_origin := Hands.GRIP - grip_basis * _handle_local
	carried._grip = Transform3D(grip_basis, grip_origin)
	carried._wanted = (hand.global_transform * carried._grip).origin
	var anchor: Node3D = app.grabber.anchor_of(hand)
	if is_instance_valid(anchor):
		anchor.transform = carried._grip.affine_inverse()
		if Hands.fingers(hand):
			Hands.fingers(hand).close_round(carried.touches, anchor.global_transform)


func _fork_mid_world() -> Vector3:
	return prop.to_global((_fork_l_local + _fork_r_local) * 0.5)


# The pouch back between the fork tips, the bands slack. In the slingshot's own frame, so it stays put on it.
func _rest_pose() -> void:
	_pouch_node.transform = Transform3D(_rest_basis, _pouch_rest_local)
	_place_bands(1.0)


# Both bands, from the fork to the pouch where it is now.
func _place_bands(thin_scale: float) -> void:
	var to := _slack
	if _folded:
		_folded.visible = loaded_item != null or pouch_grip.holder != null
		_pouch_mesh.visible = not _folded.visible
		if _folded.visible:
			to = _ear
	_place_band(_band_l, _fork_l_local, _pouch_node.transform * (to * Vector3(-1, 1, 1)), thin_scale)
	_place_band(_band_r, _fork_r_local, _pouch_node.transform * to, thin_scale)


# A band from `a` to `b`, both in the slingshot's own frame.
func _place_band(mi: MeshInstance3D, a: Vector3, b: Vector3, thin_scale: float) -> void:
	var seg := b - a
	var len_m := maxf(seg.length(), 0.004)
	var dir := seg / len_m
	var basis := Basis(Quaternion(Vector3.UP, dir)).scaled_local(Vector3(thin_scale, len_m, thin_scale))
	mi.transform = Transform3D(basis, (a + b) * 0.5)


func _on_pouch_taken(hand: XRController3D) -> void:
	_last_tick_dist = 0.0
	Haptics.tap(hand, 0.35)
	_try_capture_nearby_ammo()
	set_physics_process(true)


func _on_pouch_released(hand: XRController3D) -> void:
	var fork_mid := _fork_mid_world()
	var pull_vec := fork_mid - _pouch_node.global_position
	var dist := pull_vec.length()
	if dist >= MIN_FIRE_DRAW and carried.holder != null:
		_fire(pull_vec / dist, clampf(dist / MAX_DRAW, 0.0, 1.0), hand)
	else:
		_release_unfired_ammo()
	_draw_dist = 0.0
	_rest_pose()


func load_ammo(item: Carried) -> bool:
	if item == null or item == carried or item.broken:
		return false
	if item.box.get_longest_axis_size() > MAX_AMMO_SIZE:
		return false
	if item.holder != null:
		app.grabber.release(item.holder)
	loaded_item = item
	loaded_item.body.freeze = false
	loaded_item.body.gravity_scale = 0.0
	loaded_item.body.collision_layer = 0
	loaded_item.body.collision_mask = 0
	loaded_item.body.linear_velocity = Vector3.ZERO
	loaded_item.body.angular_velocity = Vector3.ZERO
	if carried.holder:
		Haptics.tick(carried.holder, 0.42)
	if pouch_grip.holder == null:
		_rest_pose()
	return true


# A marble in the pouch: a spare one, or once all are in play, the one fired longest ago, gone from where
# it lay. Nothing is made or freed here; the marbles and their outlines were all made at load.
func spawn_marble() -> Carried:
	if loaded_item != null and is_instance_valid(loaded_item.body):
		return loaded_item
	var c: Carried = _spare.pop_back() if not _spare.is_empty() else marbles.pop_front()
	_put_away(c)
	marbles.append(c)
	c.enabled = true
	c.body.visible = true
	load_ammo(c)
	return c


# One marble, with its outline, put away until a shot takes it. They share one material.
func _make_marble(mat: Material, number: int) -> Carried:
	var body := RigidBody3D.new()
	body.name = "Loose slingshot marble %d" % number
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.017
	col.shape = sph
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.017
	sm.height = 0.034
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = mat
	body.add_child(mi)
	app.house.outline(mi)
	var box := AABB(Vector3.ONE * -0.017, Vector3.ONE * 0.034)
	Matter.apply(body, box, {"material": "rubber", "mass": 0.045})
	add_child(body)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/toolbox.gd").marble(mi)
	body.global_transform = Transform3D(Basis.IDENTITY, prop.to_global(_pouch_rest_local))
	var c := Carried.new()
	c.box = box
	c.kind = Matter.of({"material": "rubber"})
	body.add_child(c)
	_put_away(c)
	return c


# Out of play: still, hidden with its outline, and out of reach of hands and of everything that flies.
# It waits in the slingshot's pouch, measured from the slingshot's body, which tidying has already moved
# (what is seen of the slingshot follows its body a moment later).
func _put_away(c: Carried) -> void:
	if c.holder:
		app.grabber.release(c.holder)
	if c == loaded_item:
		loaded_item = null
	c.enabled = false
	c.body.freeze = true
	c.body.collision_layer = 0
	c.body.collision_mask = 0
	c.body.linear_velocity = Vector3.ZERO
	c.body.angular_velocity = Vector3.ZERO
	c.body.visible = false
	c.body.global_position = carried.body.global_transform * _pouch_rest_local


func _try_capture_nearby_ammo() -> void:
	if _fire_cooldown > 0.0:
		return
	if loaded_item != null and is_instance_valid(loaded_item.body):
		return
	# Physics finds what is near the pouch: quicker than looking through every holdable in the house each
	# tick. Its ball holds the whole of any thing small enough to load whose middle is in reach.
	if _ammo_query == null:
		var ball := SphereShape3D.new()
		ball.radius = 0.11 + MAX_AMMO_SIZE * sqrt(3.0) * 0.5
		_ammo_query = PhysicsShapeQueryParameters3D.new()
		_ammo_query.shape = ball
		_ammo_query.collision_mask = Layers.ITEMS
	_ammo_query.transform = Transform3D(Basis.IDENTITY, _pouch_node.global_position)
	var best: Carried = null
	var best_d := 0.11
	for found: Dictionary in get_world_3d().direct_space_state.intersect_shape(_ammo_query, 128):
		var h := Holdable.of(found.collider)
		if h is Carried and h != carried and not (h as Carried).broken:
			var c := h as Carried
			if c.holder == carried.holder:
				continue
			if c in marbles and c.holder == null:
				continue
			if not c.body.freeze and c.body.linear_velocity.length() > 0.75:
				continue
			if c.box.get_longest_axis_size() > MAX_AMMO_SIZE:
				continue
			var d := (c.body.global_transform * c.box.get_center()).distance_to(_pouch_node.global_position)
			if d < best_d:
				best_d = d
				best = c
	if best != null:
		load_ammo(best)


func _release_unfired_ammo() -> void:
	if loaded_item != null and is_instance_valid(loaded_item.body):
		loaded_item.body.freeze = false
		loaded_item.body.gravity_scale = 1.0
		loaded_item.body.collision_layer = Layers.ITEMS
		loaded_item.body.collision_mask = Layers.WORLD | Layers.HAND_WORLD | Layers.ITEMS | Layers.MOVING | Layers.HINGED | Layers.PAVING
	loaded_item = null


func _fire(aim_dir: Vector3, power: float, release_hand: XRController3D = null) -> void:
	if loaded_item == null or not is_instance_valid(loaded_item.body):
		spawn_marble()
	var projectile := loaded_item
	loaded_item = null
	if projectile == null or not is_instance_valid(projectile.body):
		return
	var fork_mid := _fork_mid_world()
	var launch_speed := lerpf(4.5, MAX_LAUNCH_SPEED, power)
	var ignore_bodies: Array[PhysicsBody3D] = [carried.body]
	for h_ctrl in [carried.holder, release_hand]:
		if h_ctrl != null:
			var seen_hand := Hands.collision_hand(h_ctrl) as PhysicsBody3D
			if seen_hand != null and not seen_hand in ignore_bodies:
				ignore_bodies.append(seen_hand)
	for ib in ignore_bodies:
		projectile.body.add_collision_exception_with(ib)
	projectile.body.freeze = false
	projectile.body.gravity_scale = 1.0
	projectile.body.collision_layer = Layers.ITEMS
	projectile.body.collision_mask = Layers.WORLD | Layers.HAND_WORLD | Layers.ITEMS | Layers.MOVING | Layers.HINGED | Layers.PAVING
	projectile.body.global_position = fork_mid + aim_dir * 0.065
	projectile.body.sleeping = false
	projectile.body.linear_velocity = aim_dir * launch_speed
	projectile.body.angular_velocity = Vector3.ZERO
	_fire_cooldown = 0.30
	shots += 1
	Sounds.play("slingshot_twang", fork_mid, linear_to_db(lerpf(0.55, 1.0, power)), lerpf(0.92, 1.12, power))
	if carried.holder:
		Haptics.hard_stop(carried.holder, lerpf(0.55, 0.95, power))
	if release_hand:
		Haptics.clack(release_hand, lerpf(0.45, 0.85, power))
	get_tree().create_timer(0.25).timeout.connect(func():
		if is_instance_valid(projectile) and is_instance_valid(projectile.body):
			for ib in ignore_bodies:
				if is_instance_valid(ib):
					projectile.body.remove_collision_exception_with(ib))


func _physics_process(dt: float) -> void:
	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(0.0, _fire_cooldown - dt)
	if carried == null or (carried.holder == null and pouch_grip.holder == null):
		_rest_pose()
		set_physics_process(false)
		return

	# One-handed top thumb button pops a bouncy marble straight into the pouch!
	if carried.holder != null:
		var thumb_now: bool = app.grabber.pressing_thumb(carried.holder)
		if thumb_now and not _thumb_was:
			spawn_marble()
			Sounds.play("knob_click", _pouch_node.global_position, -16.0, 1.25)
		_thumb_was = thumb_now

	var fork_l := prop.to_global(_fork_l_local)
	var fork_r := prop.to_global(_fork_r_local)
	var fork_mid := (fork_l + fork_r) * 0.5

	if pouch_grip.holder != null:
		var raw_target: Vector3 = pouch_grip.holder.global_transform * Hands.GRIP
		var pull := raw_target - fork_mid
		_draw_dist = minf(pull.length(), MAX_DRAW)
		var pouch_at := fork_mid + (pull.normalized() * _draw_dist if pull.length() > 0.001 else Vector3.ZERO)
		var forward := (fork_mid - pouch_at).normalized() if _draw_dist > 0.01 else -prop.global_basis.z
		var right := (fork_r - fork_l).normalized()
		var up := right.cross(forward).normalized()
		if up.length_squared() < 0.01:
			up = Vector3.UP
		if _folded:   # it lies square to the pull, for the bands to lie along both of its ears
			right = forward.cross(up)
		_pouch_node.global_transform = Transform3D(Basis(right, up, -forward).orthonormalized(), pouch_at)
		var thin := lerpf(1.0, 0.62, clampf(_draw_dist / MAX_DRAW, 0.0, 1.0))
		_place_bands(thin)
		if absf(_draw_dist - _last_tick_dist) >= 0.065:
			_last_tick_dist = _draw_dist
			var strain := clampf(_draw_dist / MAX_DRAW, 0.15, 1.0)
			Haptics.pulse(pouch_grip.holder, lerpf(0.18, 0.52, strain), 0.026, lerpf(125.0, 185.0, strain))
			if carried.holder:
				Haptics.pulse(carried.holder, lerpf(0.14, 0.40, strain), 0.022, lerpf(120.0, 175.0, strain))
	else:   # at rest on the slingshot, where _rest_pose left it: nothing to move
		_draw_dist = 0.0
		_try_capture_nearby_ammo()

	if loaded_item != null:
		if not is_instance_valid(loaded_item.body) or loaded_item.holder != null:
			loaded_item = null
			if pouch_grip.holder == null:
				_rest_pose()
		else:
			var pouch_at := _pouch_node.global_position
			var aim := (fork_mid - pouch_at).normalized() if _draw_dist > 0.015 else prop.global_basis.z
			if _folded:   # always inside the bent leather
				aim = -_pouch_node.global_basis.z
			var center_off := loaded_item.box.get_center()
			loaded_item.body.global_transform = Transform3D(_pouch_node.global_basis, pouch_at + aim * 0.018 - _pouch_node.global_basis * center_off)


func tidy() -> void:
	if pouch_grip and pouch_grip.holder:
		app.grabber.release(pouch_grip.holder)
	if loaded_item and not loaded_item in marbles:
		loaded_item.tidy()
	loaded_item = null
	for m in marbles:
		_put_away(m)
	_spare.append_array(marbles)
	marbles.clear()
	_draw_dist = 0.0
	_rest_pose()
	set_physics_process(false)
