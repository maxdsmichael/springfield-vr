extends Node3D
## This node marks the person. Its one real box starts in the car, travels
## in either hand, then rests on the recipient's palm for the rest of the round.

signal offered(id: String, hand: XRController3D)
signal lifted(id: String)

const Wrapping := preload("res://town/christmas/parcels/wrapping.gd")
const SIZE := Vector3(.304, .208, .238)

var gift := Carried.new()
var palm: Transform3D
var done := false
var _id: String
var _grabber: HandGrabber
var _settle: Tween


func setup(app: Node, stop: Dictionary, receive: Transform3D) -> void:
	_id = stop.id
	_grabber = app.grabber
	palm = receive
	var body := RigidBody3D.new()
	body.name = "Wrapped parcel"
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = SIZE
	collider.shape = shape
	body.add_child(collider)
	var look := MeshInstance3D.new()
	look.mesh = Wrapping.present(stop.color, stop.to, app.shells.paint)
	body.add_child(look)
	gift.looks = look
	gift.box = AABB(-SIZE * .5, SIZE)
	gift.kind = Matter.KINDS.paper
	gift.secured = true
	if app.has_meta("town_travel"):
		var travel: Node = app.get_meta("town_travel")
		if travel._flat:
			body.set_meta(&"desktop_lean", true)
			gift.allowed = _pointed_at.bind(travel)
	Matter.apply(body, gift.box, {"mass": .42, "material": "paper"})
	body.set_meta("surface", "paper")
	add_child(body)
	body.add_child(gift)
	gift.taken.connect(_lift)
	gift.released.connect(_release)
	_rest(global_transform, false, false)


# A mouse press can precede Travel's first reach. Even once the controller
# reaches the target, the visible hand can still touch the box to its right.
# Use the same first hit as the desktop pointer for the duration of a click.
func _pointed_at(hand: XRController3D, travel: Node) -> bool:
	if hand != travel._player.right or not travel._grab:
		return true
	if not travel._reaching:
		return false
	var eye: Transform3D = travel._player.head.global_transform
	var hit: Dictionary = travel.desktop_hit(get_world_3d().direct_space_state, eye)
	return hit.get("collider") == gift.body


func _rest(at: Transform3D, shown: bool, available: bool, cargo := false) -> void:
	gift.enabled = available
	gift.body.visible = shown
	# While shut, leave the frozen bodies in the sedan's cargo query. The
	# grabber still needs an open lid.
	gift.body.collision_layer = Layers.ITEMS if available or cargo else 0
	gift.body.process_mode = PROCESS_MODE_INHERIT if available or cargo else PROCESS_MODE_DISABLED
	gift._home = at
	gift.tidy()
	gift.set_physics_process(false)


func pack(at: Transform3D, shown: bool, available: bool, cargo := false) -> void:
	# Walking away closes the lid behind you, even holding two different gifts.
	if not done and not gift.holder:
		_rest(at, shown, available, cargo)


func reset() -> void:
	if _settle:
		_settle.kill()
	gift.enabled = false
	if gift.second_holder:
		_grabber.finish_action(gift.second_holder)
	if gift.holder:
		_grabber.finish_action(gift.holder)
	done = false
	gift.looks.transform = Transform3D.IDENTITY
	_rest(global_transform, false, false)


func in_reach(eye: Vector3, at: Vector3) -> bool:
	var viewer := to_local(eye)
	var offset := palm.affine_inverse() * at
	# A tall player can offer from just above a child's hand. Check the
	# actual parcel as well as the player, not a ray or a quest radius.
	return viewer.z > -.08 and Vector2(viewer.x,viewer.z).length() < 1.85 \
		and Vector2(offset.x,offset.z).length() <= .30 and offset.y >= -.19 and offset.y <= .34


func receive(animate: bool) -> void:
	done = true
	var from := gift.body.global_transform
	_rest(palm, true, false)
	if animate:
		# Ease the last few centimetres into the palm. The rigid body is
		# already asleep, so a tidy or reload cannot drop it or give it twice.
		gift.looks.transform = palm.affine_inverse() * from
		_settle = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_settle.tween_property(gift.looks, "transform", Transform3D.IDENTITY, .23)


func _lift(_hand: XRController3D) -> void:
	if not gift.is_physics_processing():
		# The ribbon is tied. Taking the box does not tear the wrapping.
		gift.set_physics_process(true)
		lifted.emit(_id)


func _release(hand: XRController3D) -> void:
	if gift.enabled:
		offered.emit(_id, hand)
