# A thing that swings when something touches it. It hangs from its top (a ceiling lamp, a hanging
# basket), or stands on its foot and springs back upright (the leaves of a plant).
#
# It is a real physics body on a joint (decision I3), so a hand, an elbow or a thrown bottle all set it
# going, and it settles by itself, back where it was. It swings any way but does not spin. It is not
# something you hold.
#
# A room spec switches one on with "swings": "down" or "up", on a prop or on a moving part
# (docs/room-spec.md). There it can also say where it turns ("pivot"), how far ("span"), and that it
# grows on another swinging part ("on": a leaf on a stem that sways itself).
class_name Swinging
extends Node

const GROUP := "swinging"
const SETTLES := 3.0   # how quickly it comes to rest: higher is sooner
const FAR := 70.0      # degrees: as far as it swings from rest, unless the spec says
const LEVER := 0.15    # metres: its weight sits at least this far from the joint, or a flat leaf would only drift back

var body: RigidBody3D
var _rest: Transform3D


# `up`: it stands on its foot. Otherwise it hangs from its top. `solids` is a node that never moves.
# `info` is the part's extras ("pivot", "span"). `on` is the swinging body it is fixed to, if not the room.
static func make(mesh: MeshInstance3D, solids: Node3D, up: bool, info := {}, on: RigidBody3D = null) -> Swinging:
	var swinging := Swinging.new()
	var b := RigidBody3D.new()
	b.name = "Swinging " + mesh.name
	b.collision_layer = Layers.MOVING
	b.collision_mask = Layers.ITEMS | Layers.HANDS
	b.mass = 0.2 if on else 1.0   # a leaf barely moves its stem
	b.gravity_scale = -1.0 if up else 1.0   # a standing thing is a hanging thing upside down: "gravity" pulls it upright
	b.angular_damp = SETTLES
	b.can_sleep = false   # or it dozes off at the top of a slow swing and hangs there, crooked
	# Its shape and size are its own mesh and those of the parts split off it (a lamp's shade).
	var box := mesh.mesh.get_aabb()
	for piece: MeshInstance3D in [mesh] + mesh.find_children("*", "MeshInstance3D", false, false):
		if piece.mesh.get_surface_count() == 0 or piece.material_override is ShaderMaterial:   # not its outlines
			continue
		var shape := CollisionShape3D.new()
		shape.shape = piece.mesh.create_convex_shape(true, true)
		if piece != mesh:
			shape.transform = piece.transform
			box = box.merge(piece.transform * piece.mesh.get_aabb())
		b.add_child(shape)
	solids.add_child(b)
	b.global_transform = mesh.global_transform
	var follow := RemoteTransform3D.new()
	follow.update_scale = false
	b.add_child(follow)
	follow.remote_path = follow.get_path_to(mesh)
	var pivot := Vector3(box.get_center().x, box.position.y if up else box.end.y, box.get_center().z)
	if info.has("pivot"):   # written by the build in Blender's axes, z up
		pivot = Vector3(info.pivot[0], info.pivot[2], -info.pivot[1])
	# Its weight is put straight over (or under) the joint, so it rests just as the room was built.
	b.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	b.center_of_mass = pivot + Vector3.UP * maxf(box.size.y / 2.0, LEVER) * (1.0 if up else -1.0)
	var joint := ConeTwistJoint3D.new()   # it turns about its own x: that points straight up, and is the way it may not spin
	solids.add_child(joint)
	joint.global_transform = Transform3D(Basis(Vector3.BACK, PI / 2.0), mesh.global_transform * pivot)
	joint.node_a = joint.get_path_to(b)
	if on:
		joint.node_b = joint.get_path_to(on)
	joint.swing_span = deg_to_rad(info.get("span", FAR))
	joint.twist_span = 0.0
	swinging.body = b
	swinging._rest = b.global_transform
	b.add_child(swinging)
	swinging.add_to_group(GROUP)
	return swinging


func tidy() -> void:
	body.global_transform = _rest
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
