# The Grabber takes the ring. The two keys and the fob are small rigid bodies
# with ball joints at the rim. Each can fall, turn and come to rest on its own.
extends Node3D

var carried: Carried
var links: Array[RigidBody3D] = []
var _homes: Array[Transform3D] = []
var _last_clink := 0
var _quiet := 0.0
var _pieces: Array[MeshInstance3D] = []


func setup(prop: Node3D, _main: Node) -> void:
	carried = prop.get_meta("carried")
	var ring := carried.body
	var mesh := prop as MeshInstance3D
	_pieces.append(mesh)
	set_physics_process(false)
	var rim := mesh.get_aabb()
	# Carried initially treats fixed pieces as welded to their parent. Give each
	# its own shape instead so a dangling key cannot hold the ring above a table.
	var shapes := ring.find_children("*", "CollisionShape3D", false, false)
	ring.mass = 0.026
	for shape: CollisionShape3D in shapes:
		if not shape.has_meta("prop"):
			shape.shape = _thin_shape(mesh)
			continue
		var part := shape.get_meta("prop") as MeshInstance3D
		ring.remove_child(shape)
		shape.free()
		var link := RigidBody3D.new()
		link.name = part.name
		link.mass = 0.023
		link.freeze = true
		link.continuous_cd = true
		link.angular_damp = 2.2
		link.collision_layer = ring.collision_layer
		link.collision_mask = ring.collision_mask
		link.physics_material_override = ring.physics_material_override
		link.set_meta("surface", "metal")
		var solid := CollisionShape3D.new()
		solid.shape = _thin_shape(part)
		link.add_child(solid)
		add_child(link)
		link.global_transform = part.global_transform
		_homes.append(link.global_transform)
		links.append(link)
		_pieces.append(part)
		# Keep the part in the ring's visibility group as it travels through doors.
		part.top_level = true
		var follow := RemoteTransform3D.new()
		link.add_child(follow)
		follow.remote_path = follow.get_path_to(part)
		var centre := ring.to_global(rim.get_center())
		var radial := ring.to_local(link.to_global(part.get_aabb().get_center())) - rim.get_center()
		radial.y = 0.0
		var joint := PinJoint3D.new()
		add_child(joint)
		joint.global_position = centre + ring.global_basis * radial.normalized() * (rim.size.x * 0.45)
		joint.node_a = joint.get_path_to(ring)
		joint.node_b = joint.get_path_to(link)
		link.contact_monitor = true
		link.max_contacts_reported = 3
		link.body_entered.connect(_clink.bind(link))
	carried.taken.connect(func(_hand: XRController3D) -> void: _free_links())
	carried.released.connect(func(_hand: XRController3D) -> void: set_physics_process(true))
	carried.hit.connect(func(_by: Node3D, _at: Vector3, _speed: float) -> void: _free_links.call_deferred())


# A small contact allowance on both faces of thin metal. Keep the actual outline
# of the teeth and the head instead of making a box across the empty space.
static func _thin_shape(piece: MeshInstance3D) -> ConvexPolygonShape3D:
	var hull := piece.mesh.create_convex_shape(true, false)
	var points := PackedVector3Array()
	for p in hull.points:
		points.append(p + Vector3.UP * 0.0015)
		points.append(p - Vector3.UP * 0.0015)
	hull.points = points
	hull.margin = 0.0005
	return hull


func _free_links() -> void:
	_quiet = 0.0
	set_physics_process(carried.holder == null)
	for link in links:
		link.freeze = false
		link.sleeping = false


func _clink(other: Node, link: RigidBody3D) -> void:
	if link.freeze or other == carried.body:
		return
	var now := Time.get_ticks_msec()
	var speed := link.linear_velocity.length()
	if now - _last_clink < 85 or speed < 0.16:
		return
	_last_clink = now
	Sounds.play("knock_metal", link.global_position, clampf(linear_to_db(speed) - 15.0, -30.0, -9.0), 1.55 + links.find(link) * 0.15)


# Jolt's allowed penetration is comparable to the thickness of a key. Once
# still on a fixed horizontal surface, lift the entire assembly by the measured
# penetration. Moving all four together preserves the actual joint anchors.
func _physics_process(dt: float) -> void:
	var ring := carried.body
	if carried.holder or ring.freeze:
		set_physics_process(false)
		return
	for body: RigidBody3D in [ring] + links:
		if body.linear_velocity.length_squared() > 0.0064 or body.angular_velocity.length_squared() > 4.0:
			_quiet = 0.0
			return
	_quiet += dt
	if _quiet < 0.18 and not ring.sleeping:
		return
	set_physics_process(false)
	var bottom := Vector3(0.0, INF, 0.0)
	for piece in _pieces:
		var xf := piece.global_transform
		for point: Vector3 in piece.mesh.get_faces():
			var world := xf * point
			if world.y < bottom.y:
				bottom = world
	var ray := PhysicsRayQueryParameters3D.create(bottom + Vector3.UP * 0.018,
			bottom + Vector3.DOWN * 0.004, Layers.HAND_WORLD | Layers.WORLD | Layers.PAVING)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.y < 0.995:
		return
	var lift: float = hit.position.y - bottom.y + 0.0005
	if lift <= 0.0:
		return
	for body: RigidBody3D in [ring] + links:
		body.freeze = true
		body.global_position += Vector3.UP * lift
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		body.sleeping = true
	Carried.astir.erase(carried)


func tidy() -> void:
	set_physics_process(false)
	for i in links.size():
		var link := links[i]
		link.freeze = true
		link.global_transform = _homes[i]
		link.linear_velocity = Vector3.ZERO
		link.angular_velocity = Vector3.ZERO
