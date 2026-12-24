# A loose thing you can pick up, carry, drop and throw.
#
# It is not glued to the hand (decision R5): every physics step it is pushed toward where the real hand
# has it, so it stops at a shelf or a wall, and the hand you see stays on it. Let go and it keeps the
# speed and spin the hand gave it. Whatever it strikes on the way gets a `hit`.
#
# Until something first takes or strikes it, it is frozen where the room put it: a kitchen full of
# loose things costs nothing, and nothing slides off a shelf by itself.
#
# What it is made of sets its weight, bounce and grip, how it sounds when it lands, and whether it
# breaks (lib/matter.gd). A heavy thing lags behind the hand; a light one keeps up. Glass and china that
# land too hard, or are struck too hard, shatter: the thing is gone and its pieces lie there until the
# room is tidied.
#
# A loose thing can sit on another (a pot in its coffee maker), or lie in a drawer (a Slide): it rides
# along until a hand takes it or its seat strikes something. Let go into a drawer, or landing in one,
# it lies there and rides along too.
#
# A loose part of a prop has a place: the pot in its maker, a handset on its cradle, a plate in the
# rack. Let go within a few centimetres of that place, it goes back into it and says `put_back`.
#
# A seat is a spot that takes whatever is set down on it: a stove's burner (add_seat). A thing let go
# there, the right way up or nearly, is stood level on what is under it and stays, as on its shelf:
# a pot on a burner's grate doesn't rock or tip. It stays until a hand takes it or something knocks it.
#
# A prop tagged "grabbable" in a room spec gets one from House. A behaviour that makes its own loose
# things (records) adds a Carried as a child of each RigidBody3D.
class_name Carried
extends Holdable

signal put_back              # let go at its place, it went back into it
signal broke                 # it shattered

const SWATTABLE := &"swattable_blocks"
const PLACE_NEAR := 0.07     # metres: a loose part let go this near its place goes back into it
const TOP_SPEED := 12.0      # metres a second: the fastest it chases the hand
const TOP_SPIN := 30.0       # radians a second
const LEFT_BEHIND := 0.25    # caught on something, this far behind the hand, it comes to the hand
const LETS_GO := 0.8         # metres: held back by a wall while your real hand went on through, this far from where you hold it, it is let go (_physics_process)
const JUST_MOVED := 2        # physics steps: this soon after you were moved (Player.moved_at), it comes to the hand through walls too
const NUDGES := 0.5          # metres a second: up against another loose thing, it goes no faster than the hand plus this (_physics_process)
const HIT_SPEED := 0.6       # metres a second: slower touches are not a hit
const PUSHING := 0.3         # metres a second: a hand slower than this, with the thing it holds stopped short of it, is pushing the thing on (pushed_toward)
const THROWS_OFF := 1.5     # metres a second: striking something this fast, it loses what sits on it
const KEEPS_UP := 1.5        # kilograms: up to this it follows the hand at once; heavier things lag
const TWO_HAND_SIZE := 0.30  # metres: long tools and wide boxes can be held with both hands at once
const TWO_HAND_MASS := 2.5   # kilograms: heavy things can be lifted with both hands to halve the weight lag
const HEAVY := 20.0          # kilograms in one hand: at this and over, it hangs SAG low and is slowest to follow and to turn
const SAG := 0.10            # metres: how far below the hand the heaviest one-handed lift hangs
const PALM_OUT := 0.08      # metres: a palm this far from the outside of a thing or less is put on it. Further inside, it is a big hollow thing (a chair)
const BIG := 0.4             # metres: taller loose things stop the walking body. Smaller ones would trip it
const SEAT_TILT := 0.75      # set down on a seat tipped further than this (the cosine: about 40 degrees), it is being poured or dropped, not put down
const SEAT_ABOVE := 0.1      # metres: let go with its underside this far above a seat or less (or a little into it), it is put down on it
const SEAT_SPEED := 1.0      # metres a second: let go moving faster than this, it is thrown, not put down
const SAME_HIT := 2          # physics steps: touches this soon after one another
const SAME_SPOT := 0.18      # metres: and this near one another are one hit, with one sound (sound_impact)

static var astir := {}       # the loose things in a hand or on the move, as keys: what can press a button now (PushButton)
static var seats := []       # [[what it is on, where on that, how far across], ...] (add_seat)

var has_place := false       # it goes back into its place when let go near it: loose parts of a prop
var secured := false         # locked into a socket until lifted by hand, even if something strikes it
var place_sound := ""        # a recorded fit, e.g. a receiver landing in its cradle
var collide_when_lifted := false   # the barbecue lid must meet the rim again on the way down
var seat = null              # the loose thing (a Carried) or the drawer (a Slide) it rides on, until taken or knocked
var riders: Array[Carried] = []
var _on_seat: Transform3D    # where it is on its seat
var _seat_was := Transform3D()   # where its seat was, and where it was, when last put on it: neither moved, nothing to do
var _sat_was := Transform3D()
var _sat := false                # it has been put on this seat at least once
var _pictures := {}              # a thing that breaks: its pictures' colours, read back while loading (_remember_colour)
var _seat_home = null        # the seat the room put it on, and where on it: it goes back there
var _home_on_seat: Transform3D

var body: RigidBody3D
var grip_pose := Transform3D.IDENTITY   # optional fixed handle in controller space
var box := AABB()            # its size in its own frame, for measuring reach
var kind: Dictionary = Matter.KINDS.wood   # what it is made of (lib/matter.gd)
var looks: Node3D            # what is seen of it, where that is not under its body: a room's mesh
var broken := false
var on_break: Callable       # optional (holder, speed) -> bool: custom break (a held bottle keeps its jagged neck)
var needs_two_hands := false
var second_holder: XRController3D   # optional second hand helping carry or steer a heavy or long prop
var _shards: Shards
var _grip: Transform3D       # where it sits in the first hand, before it hangs any lower (_held_pose)
var _second_grip: Transform3D
var _in_hand := false        # a hand has it: taken and not yet let go. Passed to the other hand it never is let go (Grabber), so it still hangs low (_on_taken)
var _grip_p1_local := Vector3.ZERO
var _grip_p2_local := Vector3.ZERO
var _home: Transform3D
var _spin_before_hit := Vector3.ZERO
var _hits: Array[Dictionary] = []   # the last touches heard: where, in which step, how fast, whether soft or ringing, and its player (sound_impact)
var _grip_shapes := Vector2i(-1, -1)
var _wet_spot := Vector3.ZERO
var _wet_until_ms := 0
var _moving := Vector3.ZERO  # last step's speed, since a collision has already slowed it when we hear of it
var _wanted: Vector3         # where the hand had it last step
var _hand_speed := 0.0       # metres a second: how fast the hand that holds it is moving it
var _hand_speed_was := 0.0   # and the step before: two physics steps can share one hand pose, so one step may read 0
var _strain_clock := 0.0     # throttles low-frequency weight-strain haptics on heavy lifts
static var _probe := PhysicsShapeQueryParameters3D.new()   # a ball that asks the physics what is at a point (touches)
static var _balls := {}                                     # its sizes: radius -> a ball kept, not resized each ask (that rebuilds it in the physics)
static var _spot: CylinderShape3D                           # a flat disc, asked the same way: what is down on the ground round a point (_ringing_part)


func _init() -> void:
	latchable = true


# For a prop from a room: a body the shape of its mesh, which the mesh then follows.
# `info` is the part's extras: "material", "mass", "solid".
static func make(mesh: MeshInstance3D, solids: Node3D, info := {}) -> Carried:
	var b := RigidBody3D.new()
	b.name = "Loose " + mesh.name
	var size := mesh.mesh.get_aabb()
	if _is_open_container(mesh, info):
		_add_hollow_container_shapes(b, mesh, size, info)
	elif Settings.pc_detail and info.get("has_place", false) and mesh.name in [&"flat screwdriver", &"cross screwdriver"]:
		_driver_shapes(b, size)
	else:
		var shape := CollisionShape3D.new()
		shape.shape = mesh.mesh.create_convex_shape(true, false) if _corners(mesh.mesh) > 360 else mesh.mesh.create_convex_shape()
		b.add_child(shape)
	for part: Node in mesh.get_children():   # its plain parts are fixed to it (a decanter's stopper): a hand takes it by them too
		if part is MeshInstance3D and part.get_meta("extras", {}).get("tag", "") == "fixed":
			var pm := (part as MeshInstance3D).mesh
			var more := CollisionShape3D.new()
			more.shape = pm.create_convex_shape(true, false) if _corners(pm) > 360 else pm.create_convex_shape()
			more.transform = part.transform
			more.set_meta("prop", part)
			b.add_child(more)
			size = size.merge(part.transform * pm.get_aabb())
	Matter.apply(b, size, info)
	solids.add_child(b)
	b.global_transform = mesh.global_transform
	var follow := RemoteTransform3D.new()
	follow.update_scale = false
	b.add_child(follow)
	follow.remote_path = follow.get_path_to(mesh)
	var carried := Carried.new()
	carried.box = size
	carried.kind = Matter.of(info)
	carried.looks = mesh
	carried.has_place = info.get("kind", "prop") == "part" or info.get("has_place", false)
	b.add_child(carried)
	if info.get("swattable", false):
		carried.add_to_group(SWATTABLE)
	if info.get("solid", true) and size.size.y > BIG:   # a chair still stops the body while it walks, like other furniture
		b.collision_layer |= Layers.FURNITURE
	if carried.kind.has("breaks"):   # once the room is done painting it
		carried._remember_colour.call_deferred()
	return carried


# On the pegboard only the slim shaft fits through the fork. A single
# convex hull carries the width of the grip between the pins, kicking
# the tool sideways into its neighbour as the hand lifts it out.
static func _driver_shapes(on: RigidBody3D, size: AABB) -> void:
	# Dimensions from the two bench tools in make_basement.driver.
	var scale := size.size.y / .233
	var centre := size.get_center()
	for span: Vector3 in [Vector3(0, .13, .0035), Vector3(.13, .233, .017)]:
		var cylinder := CylinderShape3D.new()
		cylinder.radius = span.z * scale
		cylinder.height = (span.y - span.x) * scale
		var shape := CollisionShape3D.new()
		shape.shape = cylinder
		shape.position = Vector3(centre.x, size.position.y + (span.y + span.x) * scale * .5, centre.z)
		on.add_child(shape)


# How many corners its triangles have: what get_faces().size() gives. An ArrayMesh (any mesh from a
# room) keeps its counts, so this needn't read the whole mesh back from the graphics as get_faces does.
static func _corners(mesh: Mesh) -> int:
	if not mesh is ArrayMesh:
		return mesh.get_faces().size()
	var corners := 0
	for i in mesh.get_surface_count():
		var count: int = mesh.surface_get_array_index_len(i) if mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_INDEX else mesh.surface_get_array_len(i)
		match mesh.surface_get_primitive_type(i):   # as Mesh.generate_triangle_mesh counts them
			Mesh.PRIMITIVE_TRIANGLES:
				if count % 3 == 0:
					corners += count
			Mesh.PRIMITIVE_TRIANGLE_STRIP:
				if count >= 3:
					corners += (count - 2) * 3
	return corners


# The colour its pieces are when it breaks (Matter.colour_of) needs its pictures read back from the
# graphics: a stall. They are read while loading instead, and kept. Its paint can change after that
# (a room's light goes off, the house is tidied and a malt bottle gets its glass back), and the colour
# is still worked out from what was read, as it breaks, with nothing read back: only colours changed.
# A picture painted on since is read as the house is tidied (tidy), not as it breaks.
func _remember_colour() -> void:
	if is_instance_valid(looks) and looks is MeshInstance3D:
		_pictures = Matter.pictures_of(looks, _pictures)


# A spot on `on` (in its own frame, at the height things stand at) that takes what is set down within
# `across` metres of its middle: a burner. Seats on a thing that has gone are forgotten.
static func add_seat(on: Node3D, at: Vector3, across: float) -> void:
	seats = seats.filter(func(seat: Array) -> bool: return is_instance_valid(seat[0]))
	seats.append([on, at, across])


# Let go over a seat, the right way up or nearly: it is stood level on what is under it, and stays.
# Tipped further (poured out, or dropped on its side) it is left to fall as it will.
func _sit_down() -> bool:
	var upward := body.global_basis.y.normalized()   # its own way up, as the room built it
	if upward.y < SEAT_TILT or _hand_speed > SEAT_SPEED:
		return false
	var middle := body.global_transform * box.get_center()
	var bowl_pos := middle
	if looks != null:
		for child in looks.get_children():
			if child is Vessel:
				bowl_pos = (child as Vessel).global_position
				break
	var under := middle.y - box.size.y * 0.5 * body.global_basis.y.length()
	for seat: Array in seats:
		if not is_instance_valid(seat[0]) or not (seat[0] as Node3D).is_inside_tree():
			continue
		var spot: Vector3 = (seat[0] as Node3D).global_transform * seat[1]
		var across: float = float(seat[2])
		var near_box: bool = Vector2(middle.x - spot.x, middle.z - spot.z).length() <= across
		var near_bowl: bool = Vector2(bowl_pos.x - spot.x, bowl_pos.z - spot.z).length() <= across
		if (not near_box and not near_bowl) or under - spot.y > SEAT_ABOVE or under - spot.y < -SEAT_ABOVE * 0.5:
			continue
		# Stood level, turned about its own middle, then lowered from a little above onto whatever is there.
		var level := Transform3D(Basis(Quaternion(upward, Vector3.UP)) * body.global_basis, Vector3.ZERO)
		level.origin = middle + Vector3.UP * 0.03 - level.basis * box.get_center()
		var met := KinematicCollision3D.new()
		var fall := Vector3.DOWN * (SEAT_ABOVE + 0.06)
		var landed := body.test_move(level, fall, met)
		if landed:
			level.origin += met.get_travel()
		else:
			level.origin.y = spot.y + (level.origin.y - 0.03 - under)   # nothing solid there: at the seat's own height
		body.freeze = true
		body.global_transform = level
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		var support: Node = met.get_collider() if landed else seat[0]
		var landing := Matter.contact_cue(Matter.surface(support, met.get_collider_shape_index() if landed else -1), Matter.surface(body))
		Sounds.play(landing if landing else "land_" + kind.sound, level.origin, -10.0)
		return true
	return false


# It rides on `other`, a Carried or a Slide, from where it is now. `home`: the room put it there, so
# it goes back there when tidied or put back.
func sit_on(other, home := true) -> void:
	priority = 1   # a hand on the pot takes the pot, not the coffee maker round it
	within = 0.04  # but only a hand right on it: anywhere else takes the coffee maker
	_take_seat(other, other.body.global_transform.affine_inverse() * body.global_transform)
	if home:
		_seat_home = other
		_home_on_seat = _on_seat
	if not self in other.riders:
		other.riders.append(self)


# Most loose parts must pass through their cradle to go back in. Drawers, open supports and
# what it only came to lie in (a box in a car) are solid again as soon as the rider comes free.
func _take_seat(other, where: Transform3D) -> void:
	seat = other
	_on_seat = where
	_sat = false
	body.add_collision_exception_with(other.body)


# The support itself can slide inside its carrier, as the toaster rack does.
func move_seat(where: Transform3D) -> void:
	_on_seat = where
	_sat = false


func _leave_seat() -> void:
	if seat != null and (seat is Slide or collide_when_lifted or seat != _seat_home):
		body.remove_collision_exception_with(seat.body)
	seat = null


# Free it before applying an impulse, or the next step puts it back on its carrier.
func knock_free() -> void:
	if seat != null:
		body.linear_velocity = seat.body.linear_velocity
		_leave_seat()
	body.freeze = false
	body.sleeping = false
	astir[self] = true


# A second resting place on its carrier, distinct from the part's home (go_back).
func settle_on(other: Carried, pose: Transform3D, hand: XRController3D) -> void:
	if seat != null or holder or broken or maxf(_hand_speed, _hand_speed_was) > SEAT_SPEED:
		return
	# Contact with the rim is expected. A utensil sticking out of the bowl
	# or a shelf just above it must still stop the lid.
	var check := PhysicsTestMotionParameters3D.new()
	check.from = pose
	check.recovery_as_collision = true
	check.exclude_bodies = [other.body.get_rid()]
	if PhysicsServer3D.body_test_motion(body.get_rid(), check):
		return
	body.freeze = true
	body.global_transform = pose
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	sit_on(other, false)
	Sounds.play(Matter.contact_cue(Matter.surface(other.body), Matter.surface(body)), pose.origin, -12.0)
	Haptics.clack(hand, 0.24)


# Let go into a drawer, or landing in one, it lies there and rides along: frozen, so shutting the
# drawer can't jam it against the furniture. A car that drives has its own places (cargo.gd).
func _lie_in(other: Node) -> bool:
	if other == null or holder or seat != null or broken:
		return false
	if other.has_meta(&"cargo"):
		return other.get_meta(&"cargo").catches(self)
	var slide = other.get_meta("holdable") if other.has_meta("holdable") else null
	if not slide is Slide or not slide.holds(body.global_transform * box.get_center()):
		return false
	sit_on(slide, false)
	body.set_deferred("freeze", true)   # deferred: this may be inside the physics step
	body.set_deferred("linear_velocity", Vector3.ZERO)
	body.set_deferred("angular_velocity", Vector3.ZERO)
	return true


func _enter_tree() -> void:
	super()
	body = part as RigidBody3D
	var item_name := String(body.name).to_lower()
	if "mop" in item_name or "towel" in item_name or "tissue" in item_name or "loose paper" in item_name or " rag" in item_name:
		Water.register_wiper(self)
	if body.has_meta("holdable"):   # leaving and re-entering the tree
		return
	body.set_meta("holdable", self)
	body.collision_layer = (body.collision_layer & ~Layers.WORLD) | Layers.ITEMS   # not WORLD: the body would climb a cup on the floor
	body.collision_mask = Layers.WORLD | Layers.HAND_WORLD | Layers.ITEMS | Layers.MOVING | Layers.HINGED | Layers.CLOTH_SOUND | Layers.PAVING
	body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	body.freeze = true
	body.continuous_cd = true
	body.contact_monitor = true
	body.max_contacts_reported = 8 if Settings.pc_detail else 4
	body.body_entered.connect(_on_touch)
	body.body_shape_entered.connect(_sound_contact)
	body.sleeping_state_changed.connect(func():   # nudged awake by something else: it can press things again
		if not body.sleeping and not body.freeze:
			astir[self] = true
		elif lies_still():
			astir.erase(self))
	taken.connect(_on_taken)
	released.connect(_on_released)
	hit.connect(_on_hit)
	_home = body.global_transform


func _ready() -> void:
	_home = body.global_transform


func _exit_tree() -> void:
	astir.erase(self)


# How fast it was going one physics step ago: when it strikes something, that is the speed it struck at,
# since by the time anyone hears of the strike, the physics has already slowed it (a squeaky toy landing).
func moving() -> Vector3:
	return _moving


# How fast it is going when it meets something. In a hand it lands no harder than the hand moves:
# caught on a rack and coming free, it flies to catch up.
func landing_speed() -> float:
	return minf(_moving.length(), _hand_speed) if holder else _moving.length()


# Where a point of it would be in your real hand. Held against something it stops there (R5) while
# your hand goes on: a button under it goes in by as far as your hand pushes on (PushButton).
func real(point: Vector3) -> Vector3:
	return _wanted_pose() * (body.global_transform.affine_inverse() * point) if holder else point


# How far the hand pushes it on toward a point in the world, in metres: in a hand and up against
# something, the hand has gone on this far past where the thing stopped (R5), measured the way from the
# thing to the point. A touch point under it is pressed by that (lib/touch_points.gd). 0 or less when it
# is in no hand, touches nothing, is being drawn away from the point, or the hand is still on its way
# (faster than PUSHING): a thing that drags behind a moving hand as it slides over something is not
# being pushed onto it. The hand's speed is asked, not the thing's: a thing held hard against a wall
# never lies quite still.
func pushed_toward(point: Vector3) -> float:
	if holder == null or _hand_speed > PUSHING or body.get_colliding_bodies().is_empty():
		return 0.0
	var local := body.global_transform.affine_inverse() * point
	var way := point - body.global_transform * local.clamp(box.position, box.end)   # from the nearest of its box
	if way.length() < 0.001:   # the point is in its box: from its middle
		way = point - body.global_transform * box.get_center()
	return (_wanted - body.global_position).dot(way.normalized())


# A moving empty hand can strike a building block. Wake any frozen blocks
# resting on it too, or removing the bottom of a tower leaves the top in midair.
func swat(hand: XRController3D, at: Vector3, velocity: Vector3) -> void:
	var stack: Array[Carried] = [self]
	var blocks := get_tree().get_nodes_in_group(SWATTABLE)
	var index := 0
	while index < stack.size():
		var base := stack[index]
		index += 1
		var bounds := base.body.global_transform * base.box
		for other: Carried in blocks:
			if other in stack or other.holder or other.seat or not other.body.freeze:
				continue
			var above := other.body.global_transform * other.box
			if absf(above.position.y - bounds.end.y) < 0.004 and bounds.grow(0.002).intersects(above):
				stack.append(other)
	for block in stack:
		block.body.freeze = false
		block.body.sleeping = false
		astir[block] = true
	hit.emit(hand, at, velocity.length())
	var impulse := velocity.limit_length(3.8) * (body.mass * 0.68)
	body.apply_impulse(impulse, at - body.global_position)


# Whether any of it could be within `near` metres of a point: a quick test, to a ball round its box.
func near_to(point: Vector3, near: float) -> bool:
	return point.distance_to(body.global_transform * box.get_center()) < box.size.length() * 0.5 * body.global_basis.x.length() + near


func reach(point: Vector3) -> float:
	var local := body.global_transform.affine_inverse() * point
	return local.distance_to(local.clamp(box.position, box.end))


func _reach_frame() -> Node3D:   # what reach() measures to, for the Grabber's quick first test (Holdable.far_from)
	return body


func _reach_box() -> AABB:
	return box


func roams() -> bool:   # it can be carried anywhere (Holdable.roams)
	return true


func seen() -> Node3D:   # its body lives outside its room; a room's mesh follows it
	return looks if looks else body


func where() -> Vector3:
	return body.global_position


func heading(seconds: float) -> Vector3:
	return body.global_position + body.linear_velocity * seconds


func lies_still() -> bool:   # frozen where it was put, or its body asleep, or in pieces
	return holder == null and second_holder == null and (body.freeze or body.sleeping or broken)


func can_take(hand: XRController3D) -> bool:   # also out of the other hand, or as a second hand on a big/heavy prop
	if seat is Slide and not seat.exposes(body.global_transform * box):
		return false
	return hand != holder and hand != second_holder


# Small, light items pass from hand to hand; long tools, wide boxes, and heavy furniture let the second
# hand grab on too so both hands steer and share the weight.
func allows_two_hands(hand: XRController3D) -> bool:
	if holder == null or second_holder != null or hand == holder:
		return false
	if box.get_longest_axis_size() >= TWO_HAND_SIZE or (body and body.mass >= TWO_HAND_MASS):
		return true
	return hand.global_position.distance_to(holder.global_position) >= 0.22


func take_second(c: XRController3D) -> void:
	var held := _held_pose()   # before the second hand changes how low it hangs
	second_holder = c
	if needs_two_hands:
		body.gravity_scale = 0.0
	_grip = holder.global_transform.affine_inverse() * held
	_second_grip = c.global_transform.affine_inverse() * held
	var to_held := held.affine_inverse()
	_grip_p1_local = to_held * holder.global_position
	_grip_p2_local = to_held * c.global_position
	_wanted = _wanted_pose().origin


func release_second(_c: XRController3D) -> void:
	var held := _held_pose()   # before the weight goes back onto one hand
	second_holder = null
	if needs_two_hands:
		body.gravity_scale = 1.0
	if holder != null:
		_grip = holder.global_transform.affine_inverse() * held
		_wanted = _wanted_pose().origin   # with the sag, as each step measures it: else the hand seems to jump the sag in one step (_hand_speed)


func promote_second() -> void:
	var held := _held_pose()   # before the weight goes onto the hand that stays
	holder = second_holder
	if needs_two_hands:
		body.gravity_scale = 1.0
	second_holder = null
	if holder != null:
		_grip = holder.global_transform.affine_inverse() * held
		_wanted = _wanted_pose().origin


# Its real shape, not its box: fingers go round a glass.
# ponytail: that shape is the hull of its mesh, so a chair is solid between its legs. A hand in there keeps the plain holding pose.
func touches(point: Vector3, near: float) -> bool:
	var ball: SphereShape3D = _balls.get(near)   # a hand asks this a few hundred times as it takes a thing, at two sizes
	if ball == null:
		ball = SphereShape3D.new()
		ball.radius = near
		_balls[near] = ball
	_probe.shape = ball
	_probe.transform.origin = point
	_probe.collision_mask = body.collision_layer
	for found: Dictionary in body.get_world_3d().direct_space_state.intersect_shape(_probe):
		if found.collider == body:
			return true
	return false


# The palm goes onto the outside of the thing. From inside it, it comes out on the side the hand came
# from: a cup is held round its side, not with the fingers inside it. From a little off it, it closes
# the gap: the hand you see may have been held back by the rack the cup stands in.
# Shape-aware wrist alignment:
#   - On any narrow shaft, cylinder, cup, bottle, tool handle, or broomstick (upright or lying flat),
#     the closed fist's grip tunnel (hand +Y) aligns with the shaft so the fingers wrap cleanly across it.
#   - On a thin flat sheet, plate, record, or folio, fingers stabbing straight into the broad face tilt
#     toward an edge pinch rather than piercing perpendicular through the sheet.
func grip_at(hand: Transform3D) -> Transform3D:
	var to_body := body.global_transform.affine_inverse()
	var palm := to_body * (hand * Hands.GRIP) - box.get_center()
	var half := box.size / 2.0
	var on := palm.clamp(-half, half)   # the nearest point of the thing to the palm
	var shift := on - palm
	if on == palm:   # inside it
		var wrist := to_body * (hand * Hands.PALM) - box.get_center()
		var side := (wrist.abs() / half.max(Vector3.ONE * 0.001)).max_axis_index()   # the face the hand is nearest
		shift = Vector3.ZERO
		shift[side] = (half[side] - absf(palm[side])) * (1.0 if wrist[side] >= 0.0 else -1.0)
	if shift.length() > PALM_OUT:
		return hand
	var placed := hand.translated(body.global_basis * shift)
	var axes := [0, 1, 2]
	axes.sort_custom(func(a: int, b: int) -> bool: return box.size[a] < box.size[b])
	var d_min: float = box.size[axes[0]]
	var d_mid: float = box.size[axes[1]]
	var d_max: float = box.size[axes[2]]
	var flat := d_min < 0.042 and d_mid > maxf(0.065, d_min * 2.5)
	if not flat and d_max > d_mid * 1.28 and d_mid > 0.012 and (d_mid < 0.16 or (d_max > 0.55 and d_min < 0.12)):
		var shaft := body.global_basis[axes[2]].normalized()
		var fist_axis := placed.basis.y.normalized()
		var target_shaft := shaft if fist_axis.dot(shaft) >= 0.0 else -shaft
		if fist_axis.dot(target_shaft) < 0.96:
			var spin := Quaternion(fist_axis, target_shaft)
			var grip_world := placed * Hands.GRIP
			var turned := Basis(spin) * placed.basis.orthonormalized()
			placed = Transform3D(turned, grip_world - turned * Hands.GRIP)
	elif flat:
		var face_n := body.global_basis[axes[0]].normalized()
		var fingers := -placed.basis.z.normalized()
		if absf(fingers.dot(face_n)) > 0.72:
			var in_plane := fingers - face_n * fingers.dot(face_n)
			if in_plane.length() < 0.05:
				in_plane = -(body.global_basis * on)
				in_plane -= face_n * in_plane.dot(face_n)
			if in_plane.length() < 0.02:
				in_plane = placed.basis.y - face_n * placed.basis.y.dot(face_n)
			if in_plane.length() > 0.02:
				var pinch_dir := (in_plane.normalized() * 0.88 + face_n * signf(fingers.dot(face_n)) * 0.47).normalized()
				var spin := Quaternion(fingers, pinch_dir)
				var grip_world := placed * Hands.GRIP
				var turned := Basis(spin) * placed.basis.orthonormalized()
				placed = Transform3D(turned, grip_world - turned * Hands.GRIP)
	return placed


func tidy() -> void:
	_wet_until_ms = 0
	if kind.has("breaks"):   # once every behaviour has tidied too: a picture one painted on is read now, not as it breaks
		_remember_colour.call_deferred()
	if not broken and holder == null and second_holder == null and body.freeze and seat == _seat_home and body.global_transform.is_equal_approx(_home):
		return
	if broken:   # whole again
		broken = false
		enabled = true
		body.process_mode = Node.PROCESS_MODE_INHERIT
		(looks if looks else body).visible = true
		if is_instance_valid(_shards):
			_shards.queue_free()
	_leave_seat()
	if _seat_home:
		_take_seat(_seat_home, _home_on_seat)
	body.freeze = true
	body.global_transform = _home
	# Physics can report the last floor contact after the reset. The old spin
	# about a point now metres away would shatter a bottle back on its shelf.
	_moving = Vector3.ZERO
	_spin_before_hit = Vector3.ZERO
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	astir.erase(self)


func _on_taken(c: XRController3D) -> void:
	second_holder = null
	# From your real hand: taken, it stays just where it is, however far the hand you see was held back.
	# Taken up from where it lies, that is where the hand holds it, and a heavy thing stays down until the
	# hand has lifted it by its sag. Passed from the other hand, it already hangs that low: the grip is
	# taken from above it, by as much, so it hangs from this hand just as it did from that one.
	_grip = c.global_transform.affine_inverse() * (_held_pose() if _in_hand else body.global_transform)
	if grip_pose != Transform3D.IDENTITY:
		_grip = grip_pose
	_in_hand = true
	_wanted = _wanted_pose().origin
	if seat is Slide:
		# The grip pose can put a knuckle below the drawer floor for a frame.
		# Until that hand clears the box, only the lifted object can push it.
		seat.let_pass(c, seat.body)
		seat.set_physics_process(true)
	_leave_seat()
	body.freeze = false
	body.gravity_scale = 1.0 if needs_two_hands else 0.0
	astir[self] = true


func _on_released(c: XRController3D) -> void:
	second_holder = null
	_in_hand = false
	body.gravity_scale = 1.0
	if broken:
		return
	# Measured to where your real hand has it: the thing itself may be held off by the very cradle it sits in.
	if has_place and (c.global_transform * _grip).origin.distance_to(_place().origin) < PLACE_NEAR:
		go_back(c)
		return
	for other in body.get_colliding_bodies():   # let go lying in a drawer
		if _lie_in(other):
			return
	if _sit_down():   # or set down on a seat: a pot on a burner
		return
	if Player.carrier and Player.carrier.keep(self):   # or let go in the car you ride in: it has its places
		return
	body.linear_velocity += Player.carried_speed()   # thrown off a board or out of a window, it goes as fast as you did
	# Prevent a vertical thin rod (like a screwdriver) dropped with synthetic zero angular velocity from balancing on its point.
	if box.size.y > maxf(box.size.x, box.size.z) * 3.5 and absf(body.global_basis.y.normalized().y) > 0.92 and body.angular_velocity.length_squared() < 0.04:
		body.angular_velocity += Vector3(0.35, 0.0, 0.22)


# You are carried along (Player.ride), and it comes with you: moved by `d`, not pulled there by the hand.
# Unless something holds it back, as a hose does at its end. Then your hand lets go, as at a wall.
func ride(d: Transform3D) -> void:
	body.global_transform = d * body.global_transform
	_wanted = d * _wanted
	if holder and _let_go_if_far():
		body.linear_velocity = Vector3.ZERO   # it was held back: it does not fly on as you do


# Into its place, as if let go there: it lies in it, still, with the sound of it going in, and says
# `put_back`. A behaviour may send it there when it knows better than PLACE_NEAR where the part was
# put (phone.gd: a handset let go anywhere inside its phone).
func go_back(c: XRController3D) -> void:
	var place := _place()
	if _seat_home:
		_take_seat(_seat_home, _home_on_seat)
	body.freeze = true
	body.global_transform = place
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	var cue := place_sound
	if cue.is_empty() and _seat_home:
		cue = Matter.contact_cue(Matter.surface(_seat_home.body), Matter.surface(body))
	Sounds.play(cue if cue else "land_" + kind.sound, place.origin, -12.0, 1.0)
	Haptics.clack(c, 0.24)
	put_back.emit()


func _place() -> Transform3D:   # on its seat, wherever that has gone
	return _seat_home.body.global_transform * _home_on_seat if _seat_home else _home


func _on_hit(_by: Node3D, _at: Vector3, how_fast: float) -> void:
	if secured:
		return
	body.set_deferred("freeze", false)   # knocked loose: from here physics carries it (deferred: we are inside the physics step)
	if kind.has("impact") and how_fast > HIT_SPEED and not Holdable.of(_by) is Carried:
		Sounds.play(kind.impact, _at, linear_to_db(clampf(how_fast / 4.0, 0.1, 1.0)))
	astir[self] = true
	if seat != null:
		body.set_deferred("linear_velocity", seat.body.linear_velocity)
		_leave_seat()
	if how_fast > kind.get("breaks", INF):
		if on_break.is_valid() and on_break.call(holder, how_fast):
			return
		shatter.call_deferred()


func _on_touch(other: Node) -> void:
	if _lie_in(other):
		return
	var at := _met(other)
	if not at.is_finite():
		return
	var speed := impact_speed(at)
	if speed <= HIT_SPEED:
		return
	var hit_share := clampf(speed / 4.0, 0.1, 1.0)
	if holder:
		var strength := 0.18 + hit_share * 0.55
		if Settings.pc_detail:
			_grip_impact(other, at, strength)
		else:
			Haptics.thud(holder, strength)
	Holdable.strike(other, body, at, speed)
	for rider in riders:   # what sat on it is thrown off by a hard knock, not by being put down
		if rider.seat == self and speed > THROWS_OFF:
			rider.hit.emit(body, body.global_position, speed)
	if speed > kind.get("breaks", INF):
		shatter.call_deferred()   # deferred: we are inside the physics step


# Both ends matter. Bristles hitting tile and a handle hitting a cushion
# should both feel softer than a wooden handle hitting the same tile.
func _grip_impact(other: Node, at: Vector3, strength: float) -> void:
	var target := Matter.surface(other, _grip_shapes.x, at)
	var tip := Matter.surface(body, _grip_shapes.y, at)
	if Matter.cushioned(Matter.contact_cue(target, tip)):
		Haptics.pulse(holder, strength * 0.42, 0.047, 109.0)
	elif Water.spilled_at(at) or wet_at(at):
		Haptics.pulse(holder, strength * 0.75, 0.058, 126.0)
	else:
		Haptics.thud(holder, strength)


# A fast swing can move the tip of a long prop while its centre barely moves.
func impact_speed(at: Vector3) -> float:
	var spin := _spin_before_hit.cross(at - body.global_position)
	var speed := (_moving + spin).length()
	return minf(speed, _hand_speed + spin.length()) if holder else speed


func _sound_contact(_rid: RID, other: Node, other_shape: int, local_shape: int) -> void:
	var at := _met(other, other_shape, local_shape)
	if not at.is_finite():
		return
	var speed := impact_speed(at)
	if speed <= HIT_SPEED:
		return
	# The break recording contains its own first hit. Avoid a second intact
	# landing over it when _on_touch schedules the shards this step.
	if speed > kind.get("breaks", INF):
		return
	var target := Holdable.of(other) as Carried
	if target:
		var theirs := target.impact_speed(at)
		if theirs > speed or (is_equal_approx(theirs, speed) and target.get_instance_id() < get_instance_id()):
			return
	sound_impact(other, at, speed, other_shape, local_shape)


# A rinsed end travels with the prop. A dry handle still sounds dry.
func mark_wet(at: Vector3) -> void:
	_wet_spot = body.to_local(at)
	_wet_until_ms = Time.get_ticks_msec() + Water.DAMP_MS


func wet_at(at: Vector3) -> bool:
	return _wet_until_ms > Time.get_ticks_msec() and body.to_local(at).distance_squared_to(_wet_spot) < 0.12 * 0.12


# One hit has one sound, that of the touch named first. But steel or glass on something hard is not lost under
# the thud of a soft touch named just before it: it takes the place of that thud, unless the soft touch was much
# the harder one. And a thing rings as a whole: feet that come down in the same step give one ring.
# The physics names only a few of a body's touches (max_contacts_reported), in no fixed order, and names
# what is up to 2 cm off as well. So for a thing that rings, the touch it names is only where to look: the
# sound comes from what is there. Else a grill on the patio would thud or clang by chance.
func sound_impact(other: Node, at: Vector3, speed: float, other_shape := -1, local_shape := -1) -> void:
	var can_ring: bool = kind.get("rings", false)
	var step := Engine.get_physics_frames()
	var rang := false   # in this step, anywhere on it
	for i in range(_hits.size() - 1, -1, -1):
		var hit := _hits[i]
		if step - hit.step > SAME_HIT:
			_hits.remove_at(i)
		elif at.distance_to(hit.at) < SAME_SPOT and not (can_ring and hit.soft):
			return   # heard already, and nothing takes the place of that sound: the physics is asked nothing more
		elif hit.rings and hit.step == step:
			rang = true
	var slab := other.has_meta("safety_ground")
	var top := {}
	if slab or can_ring:
		# The safety slab coincides with the ground floor. Find the real floor or rug over it.
		# Glass is not heard on the boards below a rug, nor steel on the lawn below the paving.
		var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.04, at + Vector3.DOWN * 0.04, Layers.HAND_WORLD | (Layers.PAVING if can_ring else 0))
		top = body.get_world_3d().direct_space_state.intersect_ray(query)
		if top and (slab or top.position.y > at.y + 0.001):
			other = top.collider
			other_shape = top.shape
	var striker := Matter.surface(body, local_shape, at)
	var cue := Matter.knock_on(other, other_shape, striker, at)
	if can_ring and top and top.normal.y > 0.7 and Matter.cushioned(cue) and not Matter.rings(striker):
		var ringing := _ringing_part(top.position, top.normal)   # the steel leg beside the rubber wheel
		if ringing:
			striker = ringing
			cue = Matter.knock_on(other, other_shape, striker, at)
	if striker == "glass" and cue == "land_glass" and speed >= 1.8:
		cue = "drop_glass"
	if cue.is_empty():
		return
	var soft := Matter.cushioned(cue)
	var rings := can_ring and not soft and Matter.rings(striker)
	for i in range(_hits.size() - 1, -1, -1):
		var thud := _hits[i]   # what is left near it is soft
		if at.distance_to(thud.at) < SAME_SPOT:
			if not rings or speed <= thud.speed * 0.5:
				return
			if is_instance_valid(thud.player):
				thud.player.queue_free()
			_hits.remove_at(i)
	var hit := {"at": at, "step": step, "speed": speed, "soft": soft, "rings": rings, "player": null}
	_hits.append(hit)
	if rings and rang:
		return
	# Contact points can be a fraction below the kitchen tile, which sends
	# the whole hit through the basement bus. Stay on the incoming side.
	var source := at.move_toward(body.global_transform * box.get_center(), 0.015)
	hit.player = Matter.play_contact(cue, other, self, at, source, linear_to_db(clampf(speed / 4.0, 0.07, 1.0)), striker)


# What rings among its parts that are down at this spot too, "" when none does. `up` is away from the ground.
func _ringing_part(at: Vector3, up: Vector3) -> String:
	if _spot == null:
		_spot = CylinderShape3D.new()
		_spot.radius = SAME_SPOT
		_spot.height = 0.08   # 4 cm up: a touch is named from 2 cm off, and a tipped thing has its next foot higher still
	_probe.shape = _spot
	_probe.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), at)
	_probe.collision_mask = body.collision_layer
	for found: Dictionary in body.get_world_3d().direct_space_state.intersect_shape(_probe):
		var surface := Matter.surface(body, found.shape, at) if found.collider == body else ""
		if Matter.rings(surface):
			return surface
	return ""


# Where it met `other`: the point of its own shape that touched, so a key or a button under that
# point is the one struck, however big the thing. Its middle, if the physics no longer says.
func _met(other: Node, other_shape := -1, local_shape := -1) -> Vector3:
	# A bottle drawn from its pocket can pass a neighbour 14 mm away.
	# Jolt reports these speculative contacts even with zero impulse. They
	# must not sound a hit or knock the next bottle out of its seat.
	var lifting := false
	if holder and _seat_home is Carried:
		var target := Holdable.of(other) as Carried
		lifting = target == _seat_home or (target != null and target.seat == _seat_home)
	var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
	for i in state.get_contact_count() if state else 0:
		if state.get_contact_collider_object(i) != other:
			continue
		if other_shape >= 0 and (state.get_contact_collider_shape(i) != other_shape or state.get_contact_local_shape(i) != local_shape):
			continue
		var at := state.get_contact_collider_position(i)
		if lifting and state.get_contact_impulse(i).is_zero_approx():
			var gap := (state.get_contact_local_position(i) - at).dot(state.get_contact_local_normal(i))
			if gap > 0.002:
				continue
		if holder and other_shape < 0 and Settings.pc_detail:
			_grip_shapes = Vector2i(state.get_contact_collider_shape(i), state.get_contact_local_shape(i))
		return at
	_grip_shapes = Vector2i(-1, -1)
	return Vector3.INF if lifting else body.global_position


# It breaks: it is gone from the hand and the room, and its pieces lie where they fall.
func shatter() -> void:
	if broken:
		return
	if on_break.is_valid() and on_break.call(holder, maxf(_moving.length(), _hand_speed)):
		return
	broken = true
	enabled = false   # the Grabber lets go of it
	_leave_seat()
	for rider in riders:   # what sat on it falls
		if rider.seat == self:
			rider.hit.emit(body, body.global_position, 0.0)
	Sounds.play(kind.get("break_cue", "break_" + kind.sound), body.global_position)
	var colour := Matter.colour_of(looks as MeshInstance3D, _pictures)   # quick: its pictures were read while loading
	_shards = Shards.burst(body.get_parent(), body.global_transform, box, colour, _moving)
	(looks if looks else body).visible = false
	body.process_mode = Node.PROCESS_MODE_DISABLED   # out of the physics world, until the room is tidied
	broke.emit()


# Where the hands want it. A heavy thing hangs lower than the hands hold it, as an arm gives under the
# weight: by mass, up to SAG at HEAVY. The hand you see stays on the thing, so it hangs with it.
func _wanted_pose() -> Transform3D:
	var pose := _hand_pose()
	pose.origin.y -= _sag()
	return pose


# How far below where the hands hold it it hangs now, in metres. Nothing while no hand holds it up: in no
# hand, or a thing that needs two hands in only one (it is not carried then, and lies or falls as it will).
func _sag() -> float:
	if holder == null or (needs_two_hands and second_holder == null):
		return 0.0
	return SAG * _heft()


# Where the hands hold it, without the sag: the body, lifted by as much as it hangs now. A new grip (a
# second hand, one let go, a pass to the other hand) is taken from this, never from the body itself. The
# body already hangs the sag low, and _wanted_pose lowers it by the sag again on top of the grip, so a
# grip taken from the body would add the sag at every change of hands: a second hand would lower the
# grill instead of lifting it, and it would sink further each time a hand let go and took hold again.
func _held_pose() -> Transform3D:
	return body.global_transform.translated(Vector3.UP * _sag())


# How heavy it is for the hands holding it: 0 up to KEEPS_UP (it feels exactly as it always did), 1 at
# HEAVY in one hand. Two hands share the weight, as they do for the lag, so they lift it higher and quicker.
func _heft() -> float:
	var eff_mass := body.mass * (0.42 if second_holder != null else 1.0)
	return clampf((eff_mass - KEEPS_UP) / (HEAVY - KEEPS_UP), 0.0, 1.0)


func _hand_pose() -> Transform3D:
	if second_holder == null or not is_instance_valid(second_holder):
		return holder.global_transform * _grip
	var q1 := (holder.global_basis * _grip.basis).orthonormalized().get_rotation_quaternion()
	var q2 := (second_holder.global_basis * _second_grip.basis).orthonormalized().get_rotation_quaternion()
	var avg_basis := Basis(q1.slerp(q2, 0.5)).orthonormalized()
	var span_body := avg_basis * (_grip_p2_local - _grip_p1_local)
	var span_world := second_holder.global_position - holder.global_position
	var want_basis := avg_basis
	if span_body.length() > 0.08 and span_world.length() > 0.08:
		var swing := Quaternion(span_body.normalized(), span_world.normalized())
		want_basis = (Basis(swing) * avg_basis).orthonormalized()
	var mid_local := (_grip_p1_local + _grip_p2_local) * 0.5
	var want_origin := (holder.global_position + second_holder.global_position) * 0.5 - want_basis * mid_local
	return Transform3D(want_basis, want_origin)


func _physics_process(dt: float) -> void:
	if body.freeze and seat == null and holder == null:
		_moving = Vector3.ZERO
		_spin_before_hit = Vector3.ZERO
		return
	_spin_before_hit = body.angular_velocity
	_moving = body.linear_velocity
	if not body.freeze and not body.sleeping and _moving.length_squared() > 0.0004:
		astir[self] = true
	elif astir.has(self) and lies_still():   # come to rest: it presses nothing more
		astir.erase(self)
	if seat != null:
		# Riding: put where it is on its seat. A seat at rest (most, most steps) and a rider still where it
		# was put need nothing: setting the same place again moves nothing, but costs every node under it.
		var at: Transform3D = seat.body.global_transform
		if not _sat or at != _seat_was or body.global_transform != _sat_was:
			body.global_transform = at * _on_seat
			_seat_was = at
			_sat_was = body.global_transform
			_sat = true
	if holder == null or (needs_two_hands and second_holder == null):
		return
	var want := _wanted_pose()
	_hand_speed_was = _hand_speed
	_hand_speed = want.origin.distance_to(_wanted) / dt
	_wanted = want.origin
	var eff_mass := body.mass * (0.42 if second_holder != null else 1.0)
	var weight_share := clampf(KEEPS_UP / maxf(eff_mass, 0.01), 0.0, 1.0)
	var snap_dist := LEFT_BEHIND if eff_mass <= KEEPS_UP else lerpf(0.65, LEFT_BEHIND, weight_share)
	var lag := want.origin.distance_to(body.global_position)
	# Up against another loose thing it pushes that thing no faster than the hand moves. Chasing the
	# hand, a held thing goes as fast as it must to close the gap in one step (up to TOP_SPEED), so one
	# held back by a loose thing (a broom pulled out past the mop in front of it) would shove that
	# thing at many times the hand's speed, and fling it down the hall as soon as it came free.
	var nudging := _touching_loose()
	# Nor does it jump to the hand into a loose thing: the two would be left inside each other, and the
	# physics would shoot them apart. Jumping clear of one it is caught on (a level hung on the pegboard
	# against the tape measure) is fine: that is how it comes away.
	if lag > snap_dist and not (nudging and _loose_at(want.orthonormalized())):
		# Nor through a wall, a floor or furniture (R5): your real hand went on into it, and the thing stays
		# on this side, the hand you see on it. Past LETS_GO the wall has it, and your hand lets go. But
		# when you were moved (sat down, stood up, sent back to the start, pulled up a ladder) the hand did
		# not go through anything: what you hold comes along.
		if Engine.get_physics_frames() - Player.moved_at > JUST_MOVED and _walled_off(want.orthonormalized()):
			if _let_go_if_far():
				return
		elif not needs_two_hands:
			body.global_transform = want.orthonormalized()
			body.linear_velocity = Vector3.ZERO
			body.angular_velocity = Vector3.ZERO
			return
	var keen := 1.0 if eff_mass <= KEEPS_UP else clampf(weight_share, 0.075, 1.0)
	var max_speed := TOP_SPEED if eff_mass <= KEEPS_UP else lerpf(2.4, TOP_SPEED, weight_share)
	var heft := _heft()   # heavier still: slower to follow, to speed up and to turn (0 for light things)
	keen *= 1.0 - 0.6 * heft
	max_speed *= 1.0 - 0.5 * heft
	if nudging:
		max_speed = minf(max_speed, maxf(_hand_speed, _hand_speed_was) + NUDGES)
	var max_spin := TOP_SPIN if eff_mass <= KEEPS_UP else lerpf(3.5, TOP_SPIN, weight_share)
	max_spin *= 1.0 - 0.6 * heft
	if body.mass >= 4.5 and lag > 0.06 and _hand_speed > 0.25:
		_strain_clock -= dt
		if _strain_clock <= 0.0:
			_strain_clock = 0.045
			var strain := clampf(lag * 1.6, 0.14, 0.48) * (0.6 if second_holder != null else 1.0)
			Haptics.pulse(holder, strain, 0.028, 118.0)
			if second_holder != null:
				Haptics.pulse(second_holder, strain, 0.028, 118.0)
	body.linear_velocity = body.linear_velocity.lerp(((want.origin - body.global_position) / dt).limit_length(max_speed), keen)
	var turn := (want.basis.orthonormalized() * body.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	var angle := turn.get_angle()
	if angle > PI:
		angle -= TAU
	body.angular_velocity = body.angular_velocity.lerp((turn.get_axis() * angle / dt).limit_length(max_spin) if absf(angle) > 0.001 else Vector3.ZERO, keen)


# Whether a wall, a floor or fixed furniture lies between it and where the hand has it: the straight way
# from its middle there goes into one. Only asked when it would jump to the hand. A face it starts behind
# (a remote resting a little into the couch's arm) doesn't count.
func _walled_off(want: Transform3D) -> bool:
	var ask := PhysicsRayQueryParameters3D.create(body.global_transform * box.get_center(), want * box.get_center(), Layers.WORLD | Layers.HAND_WORLD, [body.get_rid()])
	ask.hit_back_faces = false
	return not body.get_world_3d().direct_space_state.intersect_ray(ask).is_empty()


# Walled off from your real hand, or held back as you ride on: once it is LETS_GO from where you hold the
# thing, the hand lets go, and the thing falls on this side. Measured at your grip, not its middle: a mop
# caught by its head while your wrist turns is still in your hand. Any hand that holds it lets go. Whether
# it was let go.
func _let_go_if_far() -> bool:
	var gripped_at := body.global_transform * _grip.affine_inverse().origin
	# A heavy thing hangs up to SAG below the hand even with no wall in the way (_wanted_pose): that is the
	# arm giving under it, not the wall holding it back. So the reach is measured from where the hand wants
	# your grip to be, and a heavy thing is let go no sooner than a light one.
	var hand_wants := holder.global_position + Vector3.DOWN * _sag()
	var grabber = holder.get_parent().get("grabber")   # the Player's, or a test's
	if hand_wants.distance_to(gripped_at) <= LETS_GO or not grabber is HandGrabber:
		return false
	if second_holder:
		grabber.release(second_holder)
	grabber.release(holder)
	return true


# Whether it touches another loose thing now: one a hand could take, frozen where its room put it or not.
# Only a thing in a hand asks, and contact_monitor already keeps the list.
func _touching_loose() -> bool:
	for other: Node in body.get_colliding_bodies():
		if Holdable.of(other) is Carried:
			return true
	return false


# Whether it would be inside another loose thing, put at `pose`. Its riders ride along, so they don't count.
func _loose_at(pose: Transform3D) -> bool:
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.collision_mask = Layers.ITEMS
	var skip: Array[RID] = [body.get_rid()]
	for rider in riders:
		if is_instance_valid(rider) and rider.seat == self:
			skip.append(rider.body.get_rid())
	ask.exclude = skip
	var space := body.get_world_3d().direct_space_state
	for shape: Node in body.get_children():
		if not shape is CollisionShape3D or (shape as CollisionShape3D).disabled or (shape as CollisionShape3D).shape == null:
			continue
		ask.shape = (shape as CollisionShape3D).shape
		ask.transform = pose * (shape as CollisionShape3D).transform
		for found: Dictionary in space.intersect_shape(ask, 4):
			if Holdable.of(found.collider) is Carried:
				return true
	return false


static func _is_open_container(mesh: MeshInstance3D, info: Dictionary) -> bool:
	if bool(info.get("hollow", false)):
		return true
	var nm := String(mesh.name).to_lower()
	# Match the whole word so a bowling ball and its pins keep their solid shapes.
	if ("barbecue" in nm and not "lid" in nm) or "trash can" in nm or "bowl" in nm.split(" ") or "saucepan" in nm:
		return true
	return false


# Measures the geometric horizontal center (x, z) of the circular kettle barbecue bowl from its
# mid-hemisphere vertices (y in 0.58..0.70, above the tripod legs and below the side handles), so
# physics colliders and charcoal briquettes align to < 1 mm regardless of model origin or hooked lid.
static func kettle_bowl_center(m: Mesh) -> Vector2:
	if m == null:
		return Vector2.ZERO
	var lo_x := INF
	var hi_x := -INF
	var lo_z := INF
	var hi_z := -INF
	var found := 0
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		if arr.size() <= Mesh.ARRAY_VERTEX:
			continue
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for v in verts:
			if v.y >= 0.58 and v.y <= 0.70 and absf(v.x) < 0.40:
				lo_x = minf(lo_x, v.x)
				hi_x = maxf(hi_x, v.x)
				lo_z = minf(lo_z, v.z)
				hi_z = maxf(hi_z, v.z)
				found += 1
	if found < 8:
		var box := m.get_aabb()
		return Vector2(box.get_center().x, box.get_center().z)
	return Vector2((lo_x + hi_x) * 0.5, (lo_z + hi_z) * 0.5)


# Builds a real physical hollow interior (thick leak-proof floor + overlapping radial wall panels)
# instead of a solid convex hull, so players can toss props directly inside the kettle barbecue, trash
# can, bowls and pots without hitting an invisible drumhead lid across the rim or clipping out the bottom.
static func _add_hollow_container_shapes(b: RigidBody3D, mesh: MeshInstance3D, size: AABB, _info: Dictionary) -> void:
	var nm := String(mesh.name).to_lower()
	if "barbecue" in nm and not "lid" in nm:
		var bowl_xz := kettle_bowl_center(mesh.mesh)
		# Leg base so the grill stands level on the floor, driveway or back patio:
		var base_cs := CollisionShape3D.new()
		var base_box := BoxShape3D.new()
		base_box.size = Vector3(0.52, 0.44, 0.54)
		base_cs.shape = base_box
		base_cs.position = Vector3(bowl_xz.x, 0.22, bowl_xz.y)
		b.add_child(base_cs)

		# Deep cylindrical bowl bottom & charcoal bed (top at y = 0.565, 24.5 cm thick and reaching
		# out to r = 0.405 m past the wall ring so zero perimeter gaps exist and fast throws never tunnel):
		var grate_cs := CollisionShape3D.new()
		var grate_cyl := CylinderShape3D.new()
		grate_cyl.radius = 0.405
		grate_cyl.height = 0.245
		grate_cs.shape = grate_cyl
		grate_cs.position = Vector3(bowl_xz.x, 0.4425, bowl_xz.y)
		b.add_child(grate_cs)

		# 12 overlapping circular kettle rim walls extending from well inside the floor cylinder (y = 0.45)
		# up to the rim (y = 0.81), sealing every corner seam:
		var wall_n := 12
		# Keep the same inner radius but leave room for the lid to lift off its hook.
		var wall_r := 0.355
		var wall_thick := 0.046
		var wall_h := 0.36
		var chord := 2.0 * (wall_r + wall_thick * 0.5) * tan(PI / float(wall_n)) + 0.04
		for i in wall_n:
			var ang := TAU * float(i) / float(wall_n)
			var wcs := CollisionShape3D.new()
			var wbox := BoxShape3D.new()
			wbox.size = Vector3(wall_thick, wall_h, chord)
			wcs.shape = wbox
			wcs.transform = Transform3D(Basis(Vector3.UP, -ang), Vector3(bowl_xz.x + cos(ang) * wall_r, 0.630, bowl_xz.y + sin(ang) * wall_r))
			b.add_child(wcs)
		return

	var mid := size.get_center()
	var rx := size.size.x * 0.45
	var rz := size.size.z * 0.45
	var r := minf(rx, rz)
	var thick := clampf(r * 0.18, 0.016, 0.042)
	var floor_h := clampf(size.size.y * 0.15, 0.024, 0.065)

	var floor_cs := CollisionShape3D.new()
	var floor_cyl := CylinderShape3D.new()
	floor_cyl.radius = r
	floor_cyl.height = floor_h
	floor_cs.shape = floor_cyl
	floor_cs.position = Vector3(mid.x, size.position.y + floor_h * 0.5, mid.z)
	b.add_child(floor_cs)

	var wall_n := 12
	var wall_bottom := size.position.y + floor_h * 0.25
	var wall_h := maxf(size.end.y - wall_bottom, 0.03)
	var wall_y := wall_bottom + wall_h * 0.5
	var wall_r := maxf(r - thick * 0.35, 0.01)
	var chord := 2.0 * (wall_r + thick * 0.5) * tan(PI / float(wall_n)) + thick * 0.5
	for i in wall_n:
		var ang := TAU * float(i) / float(wall_n)
		var wcs := CollisionShape3D.new()
		var wbox := BoxShape3D.new()
		wbox.size = Vector3(thick, wall_h, chord)
		wcs.shape = wbox
		wcs.transform = Transform3D(Basis(Vector3.UP, -ang), Vector3(mid.x + cos(ang) * wall_r, wall_y, mid.z + sin(ang) * wall_r))
		b.add_child(wcs)
