# You: the headset, two hands and a body, built from Godot XR Tools.
#
# Left stick walks, right stick turns. Walking around your real room is tracked as it is. The hands
# are XR Tools' collision hands: the hand you see stops at walls and furniture while your real hand
# carries on. Furniture only blocks the body while you walk with the stick, so you can lean over things.
class_name Player
extends XROrigin3D

signal floor_countdown(seconds: int)
signal floor_found(message: String, measured: bool)
signal placed                # you were put somewhere else at once: spawn, sit, stand, reseat. In the black, where there is one

const XRT := "res://addons/godot-xr-tools/"
const HAND_COLOR := Color(1.0, 0.85, 0.06)   # cartoon yellow
const HAND_INK_SCALE := 3.0                  # hands' outlines are drawn heavier: at arm's length the room's width vanishes
const HAND_SNAP := 0.25                      # a seen hand left this far behind its real hand is stuck: it jumps to it
const THROUGH_DOOR := 0.6                    # ...but not through a shut door it is pressed on, unless the real hand is further off than this
const EYE_HEIGHT := 1.6                       # metres: a standing eye, before the headset tracks one
const CONTROLLER_REST := 0.03                # a Quest controller lying on the floor tracks about 3 cm above it
const SIT_FADE := 0.3                        # seconds the view takes to fade out as you sit or stand, and again to fade in
const QUICK_FADE := 0.1                      # and when you recentred the headset in a seat
const STAND_STICK := 0.5                     # sitting, the stick pushed this far stands you up
const STAND_WALKED := 0.65                   # sitting, your head this far (across the floor) from where you sat: you walked off, so you stand
const RESEAT_DROP := 0.25                    # sitting, your eyes this much lower or higher than the seat's...
const RESEAT_NEAR := 0.3                     # ...with your head no further than this across the floor from them (not leaning out to reach)...
const GROUP := &"house_player"
const RESEAT_STILL := 1.5                    # ...and held at one height this long (seconds): you sat down or got up for real, so the view is set again
const STILL := 0.04                          # metres: a head that moves up or down less than this is held still

var grabber: HandGrabber:
	set(value):
		grabber = value
		if climber != null:
			climber.grabber = value
var climber: ClimbMovement
var _swipe_start: Dictionary[XRController3D, Transform3D] = {}
var _surface_knocks := {}   # one contact and release history per hand
var head: XRCamera3D
var left: XRController3D
var right: XRController3D
var hands: Array[XRController3D]
var body: XRToolsPlayerBody
var walker: XRToolsMovementDirect
var turner: XRToolsMovementTurn
var pointer: XRToolsFunctionPointer
var hand_ink: ShaderMaterial
var hand_skins := {}          # XRController3D -> ShaderMaterial (hand_skin.gdshader)
var hand_shadows := {}        # XRController3D -> HandShadow proximity contact shadow decal
var hand_singe := {}          # XRController3D -> 0..1 charcoal soot level
var _hand_heat := {}          # XRController3D -> seconds spent in a flame before singeing starts
var _hand_in_flame := {}      # XRController3D -> true on any physics step where a flame heated this hand
var _hand_hold := {}          # XRController3D -> seconds soot lingers before fading back to yellow
var _hand_smoke_cd := {}      # XRController3D -> cooldown between finger smoke wisps
var _hand_sizzle_cd := {}     # XRController3D -> cooldown between sizzle SFX & buzz pulses
var _hand_prev_pos := {}      # XRController3D -> previous world position (waving clears soot faster)

var stick: Callable = func() -> Vector2: return left.get_vector2("primary")   # the walking stick. Tests swap in a fake
var thumb: Callable = func(hand: XRController3D) -> Vector2: return hand.get_vector2("primary")
var _reserved := {}   # hand -> true while in use, false until the stick returns to centre
static var moved_at := -100   # the physics step you were last moved by the house, not your legs (spawn, sit, stand, a ladder): what you hold comes along, walls or none (Carried)
var seated := false           # sitting on a seat (sit()): the body is switched off and your view is lowered
var seat_eye := Vector3.INF   # where your eyes went when you sat
var seat_yaw := 0.0           # which way the seat faces
var ride_on := false          # the seat is moving: leaning away or a changed head height does nothing now
static var carrier: Node      # the car you sit in: a thing you let go there is offered to its keep(thing), and its wheel knows that you ride along (Turner)
static var ride_speed := Vector3.ZERO   # how fast you were carried in the step rode_at: ask carried_speed()
static var rode_at := -10
var _view: Transform3D        # the frame you ride in, as it was in the last step
var _in: Transform3D          # your origin in that frame
var _left_at: Transform3D     # where ride() put the origin
var _seat_stand: Vector3      # where you stand up to
var _stand_height := 0.0      # how far you were above the floor under your feet, standing, before you sat
var _changing := false        # fading to sit or stand
var _fade := 0.0              # how dark the view is, 0 to 1
var _fading: Tween
var _turn := 0                # counts sits, stands and resets: a fade that finds it changed gives up
var _held_y := 0.0            # sitting: the height your head is being held at (in your real room), and...
var _held_for := 0.0          # ...for how long, while it is far from the seat's eyes (RESEAT_DROP)

var _find_floor_left := 0.0   # seconds left of "Find my floor"
var _lowest_controller := INF
var _feeler: PhysicsShapeQueryParameters3D   # the sphere round each hand you see that finds doors near it
var _ground: XRToolsGroundPhysicsSettings   # how the body takes the ground: its "stop on slope" is on only while the stick is pushed


func build(ink: ShaderMaterial, the_grabber: HandGrabber = null) -> void:
	if the_grabber != null:
		grabber = the_grabber
	add_to_group(GROUP)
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
	_ground = XRToolsGroundPhysicsSettings.new()   # XR Tools' own values, but ours to change: see _hold_on_stairs
	body.physics = _ground
	climber = ClimbMovement.new()
	climber.grabber = grabber
	climber.add_to_group("movement_providers")
	add_child(climber)
	add_child(body)
	head.add_child(load(XRT + "effects/fade.tscn").instantiate())   # sitting down and standing up fade the view (XRToolsFade)

	hand_ink = ink.duplicate()
	var skin_shader: Shader = load("res://shaders/pc_hand.gdshader" if Settings.pc_detail else "res://shaders/hand_skin.gdshader")
	for c in hands:   # added after the body so the hands follow it
		var skin := ShaderMaterial.new()
		skin.shader = skin_shader
		skin.set_shader_parameter("skin_color", HAND_COLOR)
		skin.set_shader_parameter("singe", 0.0)
		skin.next_pass = hand_ink
		hand_skins[c] = skin
		hand_singe[c] = 0.0
		_surface_knocks[c] = SurfaceKnocks.new()
		_hand_heat[c] = 0.0
		_hand_hold[c] = 0.0
		_hand_smoke_cd[c] = 0.0
		_hand_sizzle_cd[c] = 0.0
		_hand_prev_pos[c] = Vector3.ZERO
		var solid: XRToolsCollisionHand = load(XRT + "hands/scenes/collision/collision_hand_%s.tscn" % Hands.side(c)).instantiate()
		solid.set_script(SeenHand)   # the same hand, asking the physics world less each step (lib/seen_hand.gd)
		solid.collision_mask = Layers.HAND_WORLD | Layers.MOVING   # drawers and wheels stop the hand, and it pushes them. Not doors: they turn out of its way (Hinge)
		c.add_child(solid)
		var hand: XRToolsHand = load(XRT + "hands/scenes/lowpoly/%s_hand_low.tscn" % Hands.side(c)).instantiate()
		hand.hand_material_override = skin
		solid.add_child(hand)
		solid.hand_skeleton = hand.find_child("Skeleton3D", true, false)   # every finger joint gets its own shape
		solid.hand_skeleton.add_child(FourFingers.new())
		var wrap := FingerWrap.new()   # the fingers close round what the hand holds
		wrap.hand = c
		solid.hand_skeleton.add_child(wrap)
		var thumb := Thumb.new()   # it lifts when yours does
		thumb.hand = c
		thumb.wrap = wrap
		solid.hand_skeleton.add_child(thumb)
		FingerTips.add(solid, solid.hand_skeleton)   # fingertips stop at walls too
		var index := Hands.bone_index(solid.hand_skeleton, "Index_Tip")
		if index >= 0:
			_surface_knocks[c].finger = solid.get_node_or_null(NodePath(solid.hand_skeleton.get_bone_name(index)))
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


func reserve_stick(hand: XRController3D, active: bool) -> void:
	if active:
		_reserved[hand] = true
	elif thumb.call(hand).length() > .22:
		_reserved[hand] = false
	else:
		_reserved.erase(hand)
	refresh_sticks()


func refresh_sticks() -> void:
	walker.enabled = not pointer.enabled and not _reserved.has(left)
	turner.enabled = not pointer.enabled and not _reserved.has(right)


func apply(settings: Settings, ink_width: float) -> void:
	walker.max_speed = float(settings.value("speed"))
	var mode: String = settings.value("turn")
	turner.turn_mode = XRToolsMovementTurn.TurnMode.SMOOTH if mode == "smooth" else XRToolsMovementTurn.TurnMode.SNAP
	turner.step_turn_angle = 45.0 if mode == "snap45" else 30.0
	turner.smooth_turn_speed = deg_to_rad(float(settings.value("turn_speed")))
	# XR Tools' height offset shortens (or lengthens) the body and moves your eyes with it, so what you
	# see and what you bump into agree.
	var next_offset := settings.height_offset()
	if seated:
		_stand_height += next_offset - body.player_height_offset
	body.player_height_offset = next_offset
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
		# The body was off and stayed behind, and teleport keeps the way from it to the origin. So it
		# goes under your head first, with you as high above its feet as before you sat.
		body.global_transform = global_transform * under_head(_stand_height)
	climber.stop()
	body.teleport(Transform3D(Basis(Vector3.UP, yaw), at))
	moved_at = Engine.get_physics_frames()
	placed.emit()


# Where your body stands in your real room now, as XR Tools has it: under your head and facing its way, a little behind
# your eyes. `high`: metres from its feet up to your origin.
func under_head(high: float) -> Transform3D:
	var ahead := -head.basis.z
	var facing := Basis(Vector3.UP, atan2(-ahead.x, -ahead.z))
	var at := head.position + facing.z * body.eye_forward_offset * body.player_radius
	return Transform3D(facing, Vector3(at.x, -high, at.z))


# Sitting down (a couch: behaviours/couch.gd), decision R8. The view fades out, and fades in with your
# eyes at `eye`, facing `yaw` (radians, counter-clockwise from north). Your eyes go there however you
# are really holding your head: standing in your real room, or sitting on a real chair. It is measured
# as you sit, from how high the headset is: the seat lowers a standing player's view, and hardly moves
# a sitting one's. If you then sit down (or get up) for real, your head ends up well below (or above)
# the seat's eyes and stays there: after RESEAT_STILL seconds of that, with your head still over the
# seat, the view fades and is set again (reseat). Leaning out to the arm or a table doesn't count, nor
# does a quick duck. While you sit, the body is switched off, so the seat and the furniture round it
# can't push you about; your real head still moves the view, so you can lean to a side table. Push the
# stick, or walk away from the seat in your real room, and you stand up at `stand_at`, on the floor.
func sit(eye: Vector3, yaw: float, stand_at: Vector3) -> void:
	if _changing or eye.is_equal_approx(seat_eye):
		return
	if not seated:
		_stand_height = global_position.y - body.global_position.y   # the height setting, and how you were tracked
	_changing = true
	var mine := _turn
	await _fade_to(1.0)
	if mine != _turn:
		return
	seated = true
	seat_eye = eye
	seat_yaw = yaw
	_seat_stand = stand_at
	_held_for = 0.0
	body.enabled = false
	_face_seat()
	moved_at = Engine.get_physics_frames()
	placed.emit()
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
	global_position.y = _floor_under(_seat_stand) + _stand_height   # the ground may not be level with where you sat down
	moved_at = Engine.get_physics_frames()
	placed.emit()
	body.velocity = Vector3.ZERO
	body.enabled = true
	await _fade_to(0.0)
	if mine != _turn:
		return
	_changing = false
	Media.detail("STAND at %s" % global_position)


func _floor_under(at: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN, Layers.WORLD | Layers.STEPS)
	return get_world_3d().direct_space_state.intersect_ray(ray).get("position", at).y


# Where stand() puts your feet, when the seat has gone somewhere else since you sat down.
func stand_where(at: Vector3) -> void:
	_seat_stand = at


# Your eyes at the seat's, facing its way, however you hold your head in your real room.
func _face_seat() -> void:
	var ahead := -head.transform.basis.z   # which way your head faces in your real room
	var turn := Basis(Vector3.UP, seat_yaw - atan2(-ahead.x, -ahead.z))
	global_transform = Transform3D(turn, seat_eye - turn * head.position)


# A seat that moves (a car's), or a board under your feet. Whoever moves you calls ride_from once, when
# the ride begins, and ride() in each physics step after that: where his frame and the seat's eye are
# now. Your origin is worked out from the frame, never added up, so 10,000 steps do not drift.
func ride_from(view: Transform3D) -> void:
	_view = view
	_left_at = global_transform
	_in = view.affine_inverse() * global_transform


func ride(view: Transform3D, eye: Vector3) -> void:
	if not global_transform.is_equal_approx(_left_at):   # a reseat came between
		_in = _view.affine_inverse() * global_transform
	var d := view * _view.affine_inverse()
	var was := global_position
	_view = view
	_left_at = view * _in
	global_transform = _left_at
	body.global_transform = (d * body.global_transform).orthonormalized()   # this one is added up, so it may not grow
	seat_eye = eye
	seat_yaw = view.basis.get_euler().y
	for c in hands:   # the hands you see too, or an empty one sticks to what it lies on
		var seen := Hands.collision_hand(c)
		seen.global_transform = d * seen.global_transform
		seen.force_update_transform()
	carry_held(d, (global_position - was) * Engine.physics_ticks_per_second)


# What you hold comes along, by the move `d`, at `speed` metres a second. For a board this is all there
# is to do: XR Tools moves the origin and the hands itself.
func carry_held(d: Transform3D, speed: Vector3) -> void:
	moved_at = Engine.get_physics_frames()
	rode_at = moved_at
	ride_speed = speed
	for c in hands:
		var thing := grabber.held(c) as Carried
		if thing and thing.holder == c:   # in two hands: once
			thing.ride(d)


# How fast you are carried now. moved_at cannot tell: a ladder and a chair write that too.
static func carried_speed() -> Vector3:
	return ride_speed if Engine.get_physics_frames() - rode_at <= 1 else Vector3.ZERO


func _fade_to(level: float, whole := SIT_FADE) -> void:
	if _fading:
		_fading.kill()
	_fading = create_tween()
	_fading.tween_method(_set_fade, _fade, level, maxf(whole * absf(level - _fade), 0.01))
	await _fading.finished


func _set_fade(level: float) -> void:
	_fade = level
	XRToolsFade.set_fade(self, Color(0, 0, 0, level))


# Sitting: the stick, or walking away from the seat in your real room, stands you up. Your head held
# well above or below the seat's eyes, right over the seat, sets the view again.
func _seated_step(dt: float) -> void:
	if _changing or ride_on:
		return
	var head_at := global_transform * head.position
	var across := Vector2(head_at.x - seat_eye.x, head_at.z - seat_eye.z).length()
	if (walker.enabled and stick.call().length() > STAND_STICK) or across > STAND_WALKED:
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
		reseat(false, false)


# Sitting, the view fades, and in again with your eyes back at the seat's. You recentred the headset
# (`quick`): facing the seat's way too. You sat down or got up for real: facing the way you face.
func reseat(quick := false, face := true) -> void:
	if not seated:
		return
	_turn += 1   # a sit or stand still fading gives up
	_changing = true
	_held_for = 0.0
	var mine := _turn
	var whole := QUICK_FADE if quick else SIT_FADE
	await _fade_to(1.0, whole)
	if mine != _turn:
		return
	if face:
		_face_seat()
	else:
		global_position += seat_eye - global_transform * head.position
	moved_at = Engine.get_physics_frames()
	placed.emit()
	await _fade_to(0.0, whole)
	if mine != _turn:
		return
	_changing = false
	Media.detail("RESEAT eye=%s head_now=%.2f" % [seat_eye, head.position.y])


# "Find my floor": for a few seconds, remember the lowest point either controller reaches. Resting on the
# real floor, that is where the floor truly is, whatever the headset believes.
func start_finding_floor() -> void:
	_find_floor_left = Settings.FIND_FLOOR_SECONDS
	_lowest_controller = INF
	floor_countdown.emit(ceili(_find_floor_left))


func cancel_finding_floor() -> void:
	if _find_floor_left > 0.0:
		_find_floor_left = 0.0
		floor_countdown.emit(0)


func find_floor(dt: float, settings: Settings) -> void:
	if _find_floor_left <= 0.0:
		return
	# Sample every tick, but only redraw for a new number. Only a successful
	# measurement should apply and save a height correction.
	var last := ceili(_find_floor_left)
	_find_floor_left = maxf(0.0, _find_floor_left - dt)
	if ceili(_find_floor_left) != last:
		floor_countdown.emit(ceili(_find_floor_left))
	for c in hands:
		if c.get_has_tracking_data():
			_lowest_controller = minf(_lowest_controller, c.position.y)
	if _find_floor_left > 0.0:
		return
	var correction := -(_lowest_controller - CONTROLLER_REST)   # floor 65 cm too low -> controller reads 0.65 -> lower you 65 cm
	if absf(correction) > Settings.FLOOR_LIMIT:   # nothing tracked, or nonsense: change nothing
		floor_found.emit("Couldn't see a controller. Try again.", false)
		return
	settings.floor_measured = correction
	settings.reset("floor")
	settings.reset("floor_fine")
	floor_found.emit("Floor found. Height correction of %+d cm. Use Fine tune for small changes." % roundi(correction * 100.0), true)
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


# Sweep the visible palm and fingers in tracking space. Walking and snap turns
# should never launch a toy, nor should the hand snapping back after release.
func _swipe_blocks(c: XRController3D, seen: Node3D, dt: float) -> void:
	var pose := global_transform.affine_inverse() * seen.global_transform
	var last: Transform3D = _swipe_start.get(c, pose)
	_swipe_start[c] = pose
	var delta := pose.origin - last.origin
	var across := Vector2(delta.x, delta.z).length()
	if delta.length() > 0.17 or across < 0.65 * dt or delta.y > across:
		return
	var velocity := global_basis * delta / dt
	for block: Carried in get_tree().get_nodes_in_group(Carried.SWATTABLE):
		if block.holder or block.seat or block.broken or not block.near_to(seen.global_position, 0.25):
			continue
		var local := block.body.global_transform.affine_inverse()
		var box := block.box.grow(0.026)
		for offset: Vector3 in [Hands.KNUCKLES, Hands.PALM, Hands.FINGERS]:
			var start := local * (global_transform * (last * offset))
			if box.has_point(start):
				continue
			var contact: Variant = box.intersects_segment(start, local * (seen.global_transform * offset))
			if contact != null:
				var at := block.body.to_global((contact as Vector3).clamp(block.box.position, block.box.end))
				block.swat(c, at, velocity)
				Haptics.tap(c, 0.32)
				break


# Leaning: furniture blocks the body only while the stick is walking you. Moving your real body (leaning
# over the TV, bending down to a shelf) goes through it. Walls always block. If you start walking while
# leaning inside something, it stays passable until you are clear, so nothing shoves you out.
func _physics_process(dt: float) -> void:
	if body == null:
		return
	var space := get_world_3d().direct_space_state
	for c in hands:   # a hand wedged in a shelf or behind an edge would otherwise crawl or hang there
		if not _reserved.is_empty() and not _reserved.get(c, true) and thumb.call(c).length() <= .22:
			_reserved.erase(c)
			refresh_sticks()
		var seen := Hands.collision_hand(c)
		if seen == null:
			continue
		Hands.sync_pointing_colliders(c, seen)
		var off := seen.global_position.distance_to(c.global_position)
		if seen.mode == XRToolsCollisionHand.CollisionHandMode.COLLIDE and off > HAND_SNAP and not _pressed_on_door(space, seen, c, off):
			seen.global_transform = c.global_transform
			_swipe_start.erase(c)
		var knocks: SurfaceKnocks = _surface_knocks[c]
		var busy := grabber != null and (grabber.holding.has(c) or c in grabber.resting)
		var free := not busy and off < 0.18 and seen.mode == XRToolsCollisionHand.CollisionHandMode.COLLIDE
		if free and (c.get_has_tracking_data() or c.position.length_squared() > 0.0001):
			_swipe_blocks(c, seen, dt)
		else:
			_swipe_start.erase(c)
		if free and c.get_has_tracking_data():
			var tip := knocks.finger.position if knocks.finger else Hands.FINGERS
			knocks.step(space, global_transform, c.transform * Hands.KNUCKLES, dt, c.transform * Hands.PALM, c.transform * tip, c)
		else:
			knocks.reset()
		_feel_hinges(space, seen)
		_step_hand_singe(c, seen, dt)
	if seated:
		_seated_step(dt)
		return
	_hold_on_stairs()
	var walking: bool = walker.enabled and stick.call().length() > 0.1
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


# No stair escalator. With the stick let go on the slope over a flight (decision R7), you stay exactly
# where you are. XR Tools' "stop on slope" pulls a standing body into the slope instead of straight
# down, and the body's slide turns the sideways part of that pull into walking: it carried you up a
# flight at 1.2 m/s, hands off. So that pull is on only while the stick is pushed (the glide up is as
# it was). Let go, gravity is straight down, which Godot's own floor_stop_on_slope holds still, and
# what speed you had on the slope is dropped at once, so you neither coast on up nor slip back.
func _hold_on_stairs() -> void:
	var pushed := body.ground_control_velocity.length() >= 0.1   # what the stick gave the body this step, as XR Tools reads it
	_ground.stop_on_slope = pushed
	if not pushed and body.on_ground and body.ground_angle > 1.0:
		body.velocity = Vector3.ZERO


# Called by stove burners, fireplaces or BBQs while `c` is held inside a live flame (`intensity` 0..1).
func singe_hand(c: XRController3D, dt: float, intensity := 1.0) -> void:
	if c == null:
		return
	if not hand_singe.has(c):
		hand_singe[c] = 0.0
	_hand_in_flame[c] = true
	var heat: float = float(_hand_heat.get(c, 0.0)) + dt * maxf(intensity, 0.65)
	_hand_heat[c] = minf(heat, 2.5)
	if heat < 0.20:   # passing a hand quickly over a burner doesn't char it
		return
	var next := clampf(float(hand_singe[c]) + dt * 1.15 * maxf(intensity, 0.4), 0.0, 1.0)
	hand_singe[c] = next
	_hand_hold[c] = 1.6   # soot lingers for a few beats after pulling out, then fades clean
	if hand_skins.has(c):
		(hand_skins[c] as ShaderMaterial).set_shader_parameter("singe", next)
	if float(_hand_sizzle_cd.get(c, 0.0)) <= 0.0:
		_hand_sizzle_cd[c] = 0.38
		var tip := Hands.fingertip(c)
		Sounds.play("hand_sizzle", tip, -4.0, randf_range(0.94, 1.08))
		Haptics.pulse(c, 0.68, 0.045, 165.0)
	if float(_hand_smoke_cd.get(c, 0.0)) <= 0.0:
		_hand_smoke_cd[c] = 0.14
		var smoke_at := Hands.fingertip(c) + Vector3(randf_range(-0.02, 0.02), 0.015, randf_range(-0.02, 0.02))
		Fire.spawn_puff(get_parent(), smoke_at, Color(0.32, 0.31, 0.33), 0.024, 0.34, 0.95)


func wash_hand(c: XRController3D, dt: float) -> void:
	if not hand_singe.has(c) or float(hand_singe[c]) <= 0.0:
		return
	var next := maxf(0.0, float(hand_singe[c]) - dt * 1.8)
	hand_singe[c] = next
	_hand_heat[c] = 0.0
	_hand_hold[c] = 0.0
	if hand_skins.has(c):
		(hand_skins[c] as ShaderMaterial).set_shader_parameter("singe", next)


func singe_level(c: XRController3D) -> float:
	return float(hand_singe.get(c, 0.0))


func clear_singe() -> void:
	for c in hands:
		hand_singe[c] = 0.0
		_surface_knocks[c].reset()   # not a new one, which would not know the finger that knocks
		_hand_heat[c] = 0.0
		_hand_hold[c] = 0.0
		if hand_skins.has(c):
			(hand_skins[c] as ShaderMaterial).set_shader_parameter("singe", 0.0)


func _step_hand_singe(c: XRController3D, seen: Node3D, dt: float) -> void:
	if _hand_sizzle_cd.get(c, 0.0) > 0.0:
		_hand_sizzle_cd[c] = maxf(0.0, float(_hand_sizzle_cd[c]) - dt)
	if _hand_smoke_cd.get(c, 0.0) > 0.0:
		_hand_smoke_cd[c] = maxf(0.0, float(_hand_smoke_cd[c]) - dt)
	var cur_pos := seen.global_position
	var prev_pos: Vector3 = _hand_prev_pos.get(c, cur_pos)
	var speed := cur_pos.distance_to(prev_pos) / maxf(dt, 0.001)
	_hand_prev_pos[c] = cur_pos
	var in_flame := bool(_hand_in_flame.get(c, false))
	_hand_in_flame[c] = false
	var level := float(hand_singe.get(c, 0.0))
	var hold := float(_hand_hold.get(c, 0.0))
	if in_flame:
		return
	if hold > 0.0:
		# Waving a singed hand rapidly shakes off the linger faster and puffs a tiny wisp of smoke.
		var wave_boost := 2.4 if speed > 1.35 else 1.0
		_hand_hold[c] = maxf(0.0, hold - dt * wave_boost)
		if level > 0.35 and float(_hand_smoke_cd.get(c, 0.0)) <= 0.0 and randf() < 0.25:
			_hand_smoke_cd[c] = 0.32
			Fire.spawn_puff(get_parent(), Hands.fingertip(c) + Vector3(0, 0.01, 0), Color(0.45, 0.44, 0.46), 0.018, 0.26, 0.75)
	elif level > 0.0:
		_hand_heat[c] = maxf(0.0, float(_hand_heat.get(c, 0.0)) - dt * 1.5)
		var fade_rate := 0.32 * (2.0 if speed > 1.35 else 1.0)   # fades cleanly over ~3.1 s after the 1.6 s linger
		var next := maxf(0.0, level - dt * fade_rate)
		hand_singe[c] = next
		(hand_skins[c] as ShaderMaterial).set_shader_parameter("singe", next)
	elif float(_hand_heat.get(c, 0.0)) > 0.0:
		_hand_heat[c] = maxf(0.0, float(_hand_heat[c]) - dt * 1.2)
