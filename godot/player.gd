# You: the headset, two hands and a body, built from Godot XR Tools.
#
# Left stick walks, right stick turns. Walking around your real room is tracked as it is. The hands
# are XR Tools' collision hands: the hand you see stops at walls and furniture while your real hand
# carries on. Furniture only blocks the body while you walk with the stick, so you can lean over things.
class_name Player
extends XROrigin3D

signal floor_found(message: String)

const XRT := "res://addons/godot-xr-tools/"
const HAND_COLOR := Color(1.0, 0.85, 0.06)   # cartoon yellow
const HAND_INK_SCALE := 3.0                  # hands' outlines are drawn heavier: at arm's length the room's width vanishes
const FIND_FLOOR_SECONDS := 6.0
const HAND_SNAP := 0.25                      # a seen hand left this far behind its real hand is stuck: it jumps to it
const THROUGH_DOOR := 0.6                    # ...but not through a shut door it is pressed on, unless the real hand is further off than this
const EYE_HEIGHT := 1.6                       # metres: a standing eye, before the headset tracks one
const CONTROLLER_REST := 0.03                # a Quest controller lying on the floor tracks about 3 cm above it
const SIT_FADE := 0.3                        # seconds the view takes to fade out as you sit or stand, and again to fade in
const STAND_STICK := 0.5                     # sitting, the stick pushed this far stands you up
const STAND_WALKED := 0.65                   # sitting, your head this far (across the floor) from where you sat: you walked off, so you stand
const RESEAT_DROP := 0.25                    # sitting, your eyes this much lower or higher than the seat's...
const RESEAT_NEAR := 0.3                     # ...with your head no further than this across the floor from them (not leaning out to reach)...
const RESEAT_STILL := 1.5                    # ...and held at one height this long (seconds): you sat down or got up for real, so the view is set again
const STILL := 0.04                          # metres: a head that moves up or down less than this is held still

var head: XRCamera3D
var left: XRController3D
var right: XRController3D
var hands: Array[XRController3D]
var body: XRToolsPlayerBody
var walker: XRToolsMovementDirect
var turner: XRToolsMovementTurn
var pointer: XRToolsFunctionPointer
var hand_ink: ShaderMaterial

var stick: Callable = func() -> Vector2: return left.get_vector2("primary")   # the walking stick. Tests swap in a fake
var seated := false           # sitting on a seat (sit()): the body is switched off and your view is lowered
var seat_eye := Vector3.INF   # where your eyes went when you sat
var _seat_stand: Vector3      # where you stand up to
var _stand_height := 0.0      # the height you were at, standing, before you sat
var _changing := false        # fading to sit or stand
var _fade := 0.0              # how dark the view is, 0 to 1
var _fading: Tween
var _turn := 0                # counts sits, stands and resets: a fade that finds it changed gives up
var _held_y := 0.0            # sitting: the height your head is being held at (in your real room), and...
var _held_for := 0.0          # ...for how long, while it is far from the seat's eyes (RESEAT_DROP)

var _find_floor_left := 0.0   # seconds left of "Find my floor"
var _lowest_controller := INF
var _feeler: PhysicsShapeQueryParameters3D   # the sphere round each hand you see that finds doors near it


func build(ink: ShaderMaterial) -> void:
	name = "XROrigin3D"
	head = XRCamera3D.new()
	head.name = "Camera"   # XR Tools finds these nodes by name
	head.position.y = EYE_HEIGHT
	add_child(head)
	left = _controller("LeftHand", "left_hand")
	right = _controller("RightHand", "right_hand")
	hands = [left, right]

	walker = load(XRT + "functions/movement_direct.tscn").instantiate()
	walker.strafe = true
	left.add_child(walker)
	turner = load(XRT + "functions/movement_turn.tscn").instantiate()
	right.add_child(turner)
	pointer = load(XRT + "functions/function_pointer.tscn").instantiate()
	pointer.enabled = false   # only while the settings panel is open
	# The laser stops where it meets the panel, and is drawn over it like the panel is drawn over the
	# room (main.gd), so you see it reach the spot you point at: yellow. Pointed away from the panel it
	# is ink-dark and long, and walls and furniture hide it as they hide anything, so it never shows
	# through them. The pointer only hits the panel (its collision mask), so the yellow one always ends there.
	pointer.laser_length = XRToolsFunctionPointer.LaserLength.COLLIDE
	pointer.laser_material = _laser(Color("1a1010"), false)
	pointer.laser_hit_material = _laser(Color("fed90f"), true)
	right.add_child(pointer)

	body = load(XRT + "player/player_body.tscn").instantiate()
	body.player_calibrate_height = false   # the body follows your tracked height, sitting or standing
	body.body_forward_mix = 0.0            # facing comes from the head alone; hands cross over when handling things
	body.player_radius = 0.12              # how near a wall your eyes can get
	body.head_behavior_mode = 2            # no fade or push when your head goes into a wall
	add_child(body)
	head.add_child(load(XRT + "effects/fade.tscn").instantiate())   # sitting down and standing up fade the view (XRToolsFade)

	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.albedo_color = HAND_COLOR
	hand_ink = ink.duplicate()
	skin.next_pass = hand_ink
	for c in hands:   # added after the body so the hands follow it
		var solid: XRToolsCollisionHand = load(XRT + "hands/scenes/collision/collision_hand_%s.tscn" % Hands.side(c)).instantiate()
		solid.collision_mask = Layers.HAND_WORLD | Layers.MOVING   # drawers and wheels stop the hand, and it pushes them. Not doors: they turn out of its way (Hinge)
		c.add_child(solid)
		var hand: XRToolsHand = load(XRT + "hands/scenes/lowpoly/%s_hand_low.tscn" % Hands.side(c)).instantiate()
		hand.hand_material_override = skin
		solid.add_child(hand)
		solid.hand_skeleton = hand.find_child("Skeleton3D", true, false)   # every finger joint gets its own shape
		solid.hand_skeleton.add_child(FourFingers.new())
		var wrap := FingerWrap.new()   # the fingers close round what the hand holds
		wrap.hand = c
		solid.hand_skeleton.add_child(wrap)   # before the thumb, which still lifts when yours does
		var thumb := Thumb.new()   # it lifts when yours does
		thumb.hand = c
		solid.hand_skeleton.add_child(thumb)
		FingerTips.add(solid, solid.hand_skeleton)   # fingertips stop at walls too
		Hands.add_pusher(solid, solid.hand_skeleton)


# `over_all`: drawn over everything, as the panel is. Otherwise the room hides it where it is behind a
# wall, but it is still drawn after the panel (transparent, one priority above), so a laser passing in
# front of the panel isn't covered by it.
static func _laser(colour: Color, over_all: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = colour
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA   # drawn with the panel, after the room
	m.no_depth_test = over_all
	m.render_priority = 11   # one above the settings panel
	return m


func _controller(node_name: String, tracker_name: String) -> XRController3D:
	var c := XRController3D.new()
	c.name = node_name
	c.tracker = tracker_name
	add_child(c)
	return c


func apply(settings: Settings, ink_width: float) -> void:
	walker.max_speed = float(settings.value("speed"))
	var mode: String = settings.value("turn")
	turner.turn_mode = XRToolsMovementTurn.TurnMode.SMOOTH if mode == "smooth" else XRToolsMovementTurn.TurnMode.SNAP
	turner.step_turn_angle = 45.0 if mode == "snap45" else 30.0
	turner.smooth_turn_speed = deg_to_rad(float(settings.value("turn_speed")))
	# XR Tools' height offset shortens (or lengthens) the body and moves your eyes with it, so what you
	# see and what you bump into agree.
	body.player_height_offset = settings.height_offset()
	hand_ink.set_shader_parameter("ink", ink_width * HAND_INK_SCALE)


# Feet at `at`, facing `yaw` (radians, counter-clockwise from north), wherever you stand in your real room.
func spawn(at: Vector3, yaw: float) -> void:
	if seated or _changing:   # back to the start: up off the seat at once, no fade
		_turn += 1   # a sit or stand still fading gives up
		_changing = false
		seated = false
		seat_eye = Vector3.INF
		body.enabled = true
		if _fading:
			_fading.kill()
		_set_fade(0.0)
	body.teleport(Transform3D(Basis(Vector3.UP, yaw), at))


# Sitting down (a couch: behaviours/couch.gd), decision R8. The view fades out, and fades in with your
# eyes at `eye`, facing `yaw` (radians, counter-clockwise from north). Your eyes go there however you
# are really holding your head: standing in your real room, or sitting on a real chair. It is measured
# as you sit, from how high the headset is: the seat lowers a standing player's view, and hardly moves
# a sitting one's. If you then sit down (or get up) for real, your head ends up well below (or above)
# the seat's eyes and stays there: after RESEAT_STILL seconds of that, with your head still over the
# seat, the view fades and is set again (_reseat). Leaning out to the arm or a table doesn't count, nor
# does a quick duck. While you sit, the body is switched off, so the seat and the furniture round it
# can't push you about; your real head still moves the view, so you can lean to a side table. Push the
# stick, or walk away from the seat in your real room, and you stand up at `stand_at`, on the floor.
func sit(eye: Vector3, yaw: float, stand_at: Vector3) -> void:
	if _changing or eye.is_equal_approx(seat_eye):
		return
	if not seated:
		_stand_height = global_position.y   # standing, the body keeps this at the floor plus the height setting
	_changing = true
	var mine := _turn
	await _fade_to(1.0)
	if mine != _turn:
		return
	seated = true
	seat_eye = eye
	_seat_stand = stand_at
	_held_for = 0.0
	body.enabled = false
	var ahead := -head.transform.basis.z   # which way your head faces in your real room
	var turn := yaw - atan2(-ahead.x, -ahead.z)
	global_transform = Transform3D(Basis(Vector3.UP, turn), eye - Basis(Vector3.UP, turn) * head.position)
	await _fade_to(0.0)
	if mine != _turn:
		return
	_changing = false
	Media.detail("SIT eye=%s yaw=%.0f head_was=%.2f" % [eye, rad_to_deg(yaw), head.position.y])


# Up off the seat: the view fades out, and in again with you standing on the floor at the place the
# seat gave, facing the way you faced.
func stand() -> void:
	if _changing or not seated:
		return
	_changing = true
	var mine := _turn
	await _fade_to(1.0)
	if mine != _turn:
		return
	seated = false
	seat_eye = Vector3.INF
	var head_at := global_transform * head.position
	global_position += Vector3(_seat_stand.x - head_at.x, 0.0, _seat_stand.z - head_at.z)
	global_position.y = _stand_height
	body.velocity = Vector3.ZERO
	body.enabled = true
	await _fade_to(0.0)
	if mine != _turn:
		return
	_changing = false
	Media.detail("STAND at %s" % global_position)


func _fade_to(level: float) -> void:
	if _fading:
		_fading.kill()
	_fading = create_tween()
	_fading.tween_method(_set_fade, _fade, level, maxf(SIT_FADE * absf(level - _fade), 0.01))
	await _fading.finished


func _set_fade(level: float) -> void:
	_fade = level
	XRToolsFade.set_fade(self, Color(0, 0, 0, level))


# Sitting: the stick, or walking away from the seat in your real room, stands you up. Your head held
# well above or below the seat's eyes, right over the seat, sets the view again.
func _seated_step(dt: float) -> void:
	if _changing:
		return
	var head_at := global_transform * head.position
	var across := Vector2(head_at.x - seat_eye.x, head_at.z - seat_eye.z).length()
	if stick.call().length() > STAND_STICK or across > STAND_WALKED:
		stand()
		return
	if absf(head_at.y - seat_eye.y) < RESEAT_DROP or across > RESEAT_NEAR:
		_held_for = 0.0
		return
	if absf(head.position.y - _held_y) > STILL:
		_held_y = head.position.y
		_held_for = 0.0
		return
	_held_for += dt
	if _held_for >= RESEAT_STILL:
		_reseat()


# Sitting, you sat down or got up for real: the view fades, and in again with your eyes back at the
# seat's, facing the way you face.
func _reseat() -> void:
	_changing = true
	_held_for = 0.0
	var mine := _turn
	await _fade_to(1.0)
	if mine != _turn:
		return
	global_position += seat_eye - global_transform * head.position
	await _fade_to(0.0)
	if mine != _turn:
		return
	_changing = false
	Media.detail("RESEAT eye=%s head_now=%.2f" % [seat_eye, head.position.y])


# "Find my floor": for a few seconds, remember the lowest point either controller reaches. Resting on the
# real floor, that is where the floor truly is, whatever the headset believes.
func start_finding_floor() -> void:
	_find_floor_left = FIND_FLOOR_SECONDS
	_lowest_controller = INF


func find_floor(dt: float, settings: Settings) -> void:
	if _find_floor_left <= 0.0:
		return
	_find_floor_left -= dt
	for c in hands:
		if c.get_has_tracking_data():
			_lowest_controller = minf(_lowest_controller, c.position.y)
	if _find_floor_left > 0.0:
		floor_found.emit("Rest a controller on the floor...  %d" % ceili(_find_floor_left))
		return
	var correction := -(_lowest_controller - CONTROLLER_REST)   # floor 65 cm too low -> controller reads 0.65 -> lower you 65 cm
	if absf(correction) > Settings.FLOOR_LIMIT:   # nothing tracked, or nonsense: change nothing
		floor_found.emit("Couldn't see a controller. Try again.")
		return
	settings.floor_measured = correction
	settings.reset("floor")
	settings.reset("floor_fine")
	floor_found.emit("Floor found: moved you %+d cm. Fine tune it under Your height if needed." % roundi(correction * 100.0))
	Media.detail("FLOOR lowest_controller=%.3f correction=%.3f" % [_lowest_controller, correction])


# A real hand pushed through a shut door: the hand you see stays on your side of it, against it, until
# your hand comes back. (Further off than an arm reaches through a door, it is just stuck: it jumps.)
func _pressed_on_door(space: PhysicsDirectSpaceState3D, seen: Node3D, c: Node3D, off: float) -> bool:
	if off > THROUGH_DOOR:
		return false
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(seen.global_position, c.global_position, Layers.HINGED))
	return not hit.is_empty() and seen.global_position.distance_to(hit.position) < 0.15


# Doors and lids near the hand you see wake and watch its balls, so a door at rest costs nothing until
# a hand comes near (Hinge.feel).
func _feel_hinges(space: PhysicsDirectSpaceState3D, seen: Node3D) -> void:
	if _feeler == null:
		_feeler = PhysicsShapeQueryParameters3D.new()
		_feeler.shape = SphereShape3D.new()
		_feeler.shape.radius = Hinge.NEAR
		_feeler.collision_mask = Layers.HINGED
	_feeler.transform = Transform3D(Basis.IDENTITY, seen.global_position)
	for hit in space.intersect_shape(_feeler, 8):
		var hinge: Variant = hit.collider.get_meta("holdable") if hit.collider and hit.collider.has_meta("holdable") else null
		if hinge is Hinge:
			hinge.feel()


# Leaning: furniture blocks the body only while the stick is walking you. Moving your real body (leaning
# over the TV, bending down to a shelf) goes through it. Walls always block. If you start walking while
# leaning inside something, it stays passable until you are clear, so nothing shoves you out.
func _physics_process(dt: float) -> void:
	if body == null:
		return
	var space := get_world_3d().direct_space_state
	for c in hands:   # a hand wedged in a shelf or behind an edge would otherwise crawl or hang there
		var seen := Hands.collision_hand(c)
		if seen == null:
			continue
		var off := seen.global_position.distance_to(c.global_position)
		if seen.mode == XRToolsCollisionHand.CollisionHandMode.COLLIDE and off > HAND_SNAP and not _pressed_on_door(space, seen, c, off):
			seen.global_transform = c.global_transform
		_feel_hinges(space, seen)
	if seated:
		_seated_step(dt)
		return
	var walking: bool = stick.call().length() > 0.1
	if not walking:
		body.collision_mask &= ~Layers.FURNITURE
		return
	if body.collision_mask & Layers.FURNITURE:
		return
	var capsule: CollisionShape3D = null   # XR Tools adds it as an internal child
	for n in body.get_children(true):
		if n is CollisionShape3D:
			capsule = n
	if capsule == null:
		return
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule.shape
	query.transform = capsule.global_transform
	query.collision_mask = Layers.FURNITURE
	if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		body.collision_mask |= Layers.FURNITURE
