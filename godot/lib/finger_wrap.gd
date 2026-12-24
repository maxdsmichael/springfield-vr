# The fingers of a hand that takes hold of something close round it. Each finger shuts until it
# touches the thing: tight round a thin handle, loose round a wide glass.
#
# It is worked out once, when the hand takes hold (Hands.hold_on). The hand is locked onto the thing
# from then on, so it stays right. It runs after the hand's pose is applied, like lib/four_fingers.gd.
#
# The outside of the actual hand model is fitted to a loose object's solid shape (grip_fit.gd), and to the
# drawing of a fixture or a tool's shaft (grip_drawn.gd). What says itself where a hand goes, and hands
# without a mesh, can still give us a touches callback and use the joint tests below.
#
# A finger that lies along the thing already, open (a flat hand on a box, or on a big ball), stays
# open: shutting would push it in. A finger that finds nothing to shut on (it shuts on air) does as
# the others do. If none finds anything, the hand keeps the pose it had: Hands.HOLDING.
class_name FingerWrap
extends SkeletonModifier3D

const OPEN := "Grip 5"    # XR Tools' open hand and its fist: the same two an empty hand moves between
const SHUT := "Grip"
const NIP := ["Cup", "Grip 1", "Pinch Tight"]   # a pinch: open, and shut (the fingers, the thumb)
const FINGERS := ["Thumb", "Index", "Middle", "Ring"]   # the little finger is not seen (lib/four_fingers.gd)
const STEPS := 16         # how finely a finger's closing is tried
const THICK := 0.008      # metres: half a finger's thickness
const SPEED := 10.0       # the fingers close in a tenth of a second, and open in one
const SLIDE := 18.0       # and the hand you see is in its hold in an eighteenth: four pictures,
const GLIDE := 10.0       # and out of it, back where your real hand is, in a tenth
const HANGS := 0.06       # metres: a hand that let go and is still this far behind the real one hangs on something
const CLEAR := 0.15       # metres: until it is this far from where it let go
const FAR_OFF := 0.8      # metres: this far behind, you were moved by a step or a turn, and XR Tools brings the hand after you at once
const INSIDE := 0.002     # metres: an open finger's joint whose middle is in the thing, or this near it, starts inside it
const TURNS := [20, -20, 40, -40, 60, -60, 80, -80, 100, -100, 120, -120]   # degrees: the turns about the palm that are tried, least first
const THUMB_BACK := -12   # steps: the thumb starts this far further open than the open hand (as far back as it goes), so it comes onto the near side of a thing the open thumb would be inside
const TRIES := 6          # how many of those turns may be closed on in full: the rest are passed over, so taking hold never stalls
const GripFit := preload("res://lib/grip_fit.gd")
const GripDrawn := preload("res://lib/grip_drawn.gd")

var hand: XRController3D
var mitten: MeshInstance3D
var curl := {}            # finger -> how far shut, 0 to 1. Empty when it holds nothing
var _poses := {}          # finger -> [[bone, how it is turned open, in a fist, in an open pinch and in a shut one], ...]
var _joints := {}         # finger -> its bones past the knuckle: the ones that touch. The knuckle is in the palm, which is on the thing already
var _closed := 0.0        # how far the closing has got, 0 to 1
var _was := {}            # bone -> how it was turned as the hand let go. The fingers open from there:
var _opens := 0.0         # so much of that is left, 1 to 0
var _slides := 0.0        # and what you see of the hand slides into its hold: so much of its way is left, 1 to 0.
var _slides_fast := SLIDE            # It goes this much of the way in a second.
var _slides_from := Transform3D()   # It began there, in the controller's frame,
var _slides_round := Vector3.ZERO   # and swings out so far on the way, in the same frame: round what it held
var _slides_after := 0    # and the hand itself is in its hold one step of the physics after this one
var _hangs := false       # it has let go, and is not yet clear of where it did:
var _hangs_at := Vector3.ZERO   # here,
var _hangs_on: Node3D           # on this, if it is something fixed: a drawer slides on after it was let go, and the place with it
var _fitted := Transform3D()   # the placing the fingers were last tried on (clear_of), and what they found there,
var _fit := {}                 # so close_round does not work it out a second time
var _surface := GripFit.new()
var _drawn := GripDrawn.new()
var _around := false
var _thumb_base := -1
var _thumb_axis := Vector3.ZERO


func _ready() -> void:
	var skeleton := get_skeleton()
	var open: Animation = load(Hands.POSES % [Hands.side(hand), OPEN])
	var shut: Animation = load(Hands.POSES % [Hands.side(hand), SHUT])
	var nips := NIP.map(func(pose: String) -> Animation: return load(Hands.POSES % [Hands.side(hand), pose]))
	for track in open.get_track_count():
		var path := open.track_get_path(track)
		var bone := skeleton.find_bone(path.get_subname(0))
		var finger := String(path.get_subname(0)).get_slice("_", 0)
		var other := shut.find_track(path, Animation.TYPE_ROTATION_3D)
		if bone >= 0 and other >= 0 and finger in FINGERS and open.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			var turns := [bone, open.track_get_key_value(track, 0), shut.track_get_key_value(other, 0)]
			for nip: Animation in [nips[0], nips[2] if finger == "Thumb" else nips[1]]:
				var same := nip.find_track(path, Animation.TYPE_ROTATION_3D)
				turns.append(nip.track_get_key_value(same, 0) if same >= 0 else turns[1])
			_poses.get_or_add(finger, []).append(turns)
	for bone in skeleton.get_bone_count():
		var named := skeleton.get_bone_name(bone).split("_")
		if named[0] in _poses and named[1] in ["Intermediate", "Distal", "Tip"]:
			_joints.get_or_add(named[0], []).append(bone)
		if named[0] == "Thumb" and named[1] == "Metacarpal":
			_thumb_base = bone
	var solid := Hands.collision_hand(hand)
	if solid and _thumb_base >= 0:
		var local := solid.global_transform.affine_inverse() * skeleton.global_transform
		var base := local * skeleton.get_bone_global_pose(skeleton.get_bone_parent(_thumb_base))
		var side := 1.0 if Hands.side(hand) == "right" else -1.0
		_thumb_axis = base.basis.orthonormalized().inverse() * Vector3.UP * side
		_around = true
		_surface.prepare(self, local, side)
		_drawn.learn(_surface)
		_around = false


# Fit only the hand you see. The point that drives the object, its weight and its throw
# stay where the controller actually took it. The anchor keeps this fit as the object turns.
func fit_carried(thing: Carried, reach: Transform3D) -> Transform3D:
	_around = false
	_fit = {}
	if not _surface.available(thing):
		return clear_of(thing.touches, thing.grip_at(reach))
	_around = true
	_surface.pinch = false
	_fitted = _surface.place(thing, reach, _fit)
	return _fitted


# Where the hand you see sits on whatever it takes. Something loose is fitted to its solid shape, something fixed and a
# tool's shaft to what is drawn (grip_drawn.gd), unless it says itself where a hand goes (a steering wheel). Then call
# close_round.
func fit(thing: Holdable, reach: Transform3D) -> Transform3D:
	_around = false
	_fit = {}
	_drawn.what = ""
	var own := reach if thing is Carried else thing.grip_at(reach)
	if own == reach or thing is Hinge:
		var at := _drawn.hold_loose(thing, reach, _fit) if thing is Carried else _drawn.hold(thing, reach, hand.global_transform, _fit)
		if not _fit.is_empty():
			_around = true
			_fitted = at
			return at
	return fit_carried(thing, reach) if thing is Carried else own


# Where the hand you see should sit on a thing so that its fingers go round it: `seen` (where it was
# going to sit) if no open finger starts inside the thing there. Otherwise `seen` turned about its palm,
# which stays where it is on the thing: the least turn at which no finger is inside the thing and two
# or more shut onto it or lie along it. Three ways of turning are tried, in this order: about the line
# of the knuckles (the fingers swing out of a glass), about the fingers' own line (a hand that met a
# box edge-on rolls flat onto it), and about the line through the palm. If no turn does, `seen` as it
# was. `touches` as for close_round.
func clear_of(touches: Callable, seen: Transform3D) -> Transform3D:
	if _open_inside(touches, seen) == 0:
		return seen
	var palm := seen * Hands.GRIP
	var tries := 0
	for about: Vector3 in [seen.basis.y, seen.basis.z, seen.basis.x]:
		for degrees: int in TURNS:
			var turned_basis := Basis(about.normalized(), deg_to_rad(degrees)) * seen.basis
			var turned := Transform3D(turned_basis, palm - turned_basis * Hands.GRIP)
			if _open_inside(touches, turned) > 0:
				continue
			if _shut_on(touches, turned).size() >= 2:   # fewer: clear of it, but shutting on air, the back of the hand to the thing
				return turned
			tries += 1
			if tries >= TRIES:
				return seen
	return seen


# How open a finger is before it starts to shut, in steps: the thumb starts drawn right back.
func _first(finger: String) -> int:
	return THUMB_BACK if finger == "Thumb" else 0


# Whether a finger bent `step` steps shut has a joint within `near` of the thing.
func _on_thing(touches: Callable, to_world: Transform3D, finger: String, step: int, near: float) -> bool:
	var skeleton := get_skeleton()
	_bend(finger, float(step) / STEPS, 1.0)
	for bone: int in _joints[finger]:   # a plain loop: a hand taking a thing asks this a few hundred times in one frame
		if touches.call(to_world * skeleton.get_bone_global_pose(bone).origin, near):
			return true
	return false


func _pose_of(finger: String) -> Array:   # how its bones are turned now, to put back after trying (_put_back)
	var skeleton := get_skeleton()
	return _poses[finger].map(func(pose: Array) -> Quaternion: return skeleton.get_bone_pose_rotation(pose[0]))


func _put_back(finger: String, was: Array) -> void:
	for i in was.size():
		get_skeleton().set_bone_pose_rotation(_poses[finger][i][0], was[i])


# How many fingers would start inside the thing, as open as they go, with the hand you see placed at
# `seen`. The thumb counts too, drawn right back.
func _open_inside(touches: Callable, seen: Transform3D) -> int:
	var to_world := seen * Hands.collision_hand(hand).global_transform.affine_inverse() * get_skeleton().global_transform
	var inside := 0
	for finger: String in _poses:
		var was := _pose_of(finger)
		if _on_thing(touches, to_world, finger, _first(finger), INSIDE):
			inside += 1
		_put_back(finger, was)
	return inside


# How far each finger shuts before it touches the thing, 0 to 1, with the hand you see placed at `seen`.
# The thumb lies across the palm's side of the thing even on an open hand, so it starts drawn right
# back (less than 0) and comes in. A finger that touches the thing while still open, and still does a
# little further shut, lies along it or is in it: it stays open. One that touches it open and then
# leaves it has its back to it: it is looked at as it goes on shutting. A finger that shuts on air is
# left out.
func _shut_on(touches: Callable, seen: Transform3D) -> Dictionary:
	if seen.is_equal_approx(_fitted) and not _fit.is_empty():
		return _fit
	var to_world := seen * Hands.collision_hand(hand).global_transform.affine_inverse() * get_skeleton().global_transform
	var found := {}
	for finger: String in _poses:
		var was := _pose_of(finger)
		var first := _first(finger)
		var from := first + 1
		if _on_thing(touches, to_world, finger, first, THICK):
			if _on_thing(touches, to_world, finger, first + 2, THICK):
				found[finger] = float(first) / STEPS
				from = STEPS + 1
			else:
				from = first + 3
		for step in range(from, STEPS + 1):
			if _on_thing(touches, to_world, finger, step, THICK):
				found[finger] = float(step) / STEPS
				break
		_put_back(finger, was)
	_fitted = seen
	_fit = found
	return found


# `touches` takes a point in the world and how near counts, and says whether the thing is there.
# `seen` is where the hand you see is going to sit on the thing.
func close_round(touches: Callable, seen: Transform3D) -> void:
	var found := _fit if _around else _shut_on(touches, seen)
	if not _around:
		_fit = {}   # the thing may have moved by the next time
	curl.clear()
	_closed = 0.0
	if found.is_empty():
		return
	# A finger on air does as the others do: the mean of how far they shut. The thumb's drawing back is
	# its own, and counts as open there, or the others would bend backwards.
	var mean: float = found.values().reduce(func(sum: float, shut: float) -> float: return sum + maxf(shut, 0.0), 0.0) / found.size()
	for finger: String in _poses:
		curl[finger] = found.get(finger, mean)


# The same as fit_carried for a round handle that is fixed to something. Then call close_round.
func fit_handle(frame: Transform3D, radius: float, low: float, high: float, reach: Transform3D) -> Transform3D:
	_around = true
	_fit = {}
	_surface.pinch = false
	_fitted = _surface.handle(frame, radius, low, high, reach, _fit)
	return _fitted


func fit_ball(radius: float, bends: Dictionary) -> Vector3:
	return _surface.ball(radius, bends)


func cup(bends: Dictionary) -> void:
	_around = true
	_surface.flat = false
	_surface.pinch = false
	_closed = 0.0
	curl.assign(bends)


# The hand lets go. Its fingers open from where you see them now, and it may take hold again meanwhile.
func open() -> void:
	_from_here()
	curl.clear()
	_fit = {}
	_around = false


# From where you see them now, the fingers go on to what comes next, in a tenth of a second.
func _from_here() -> void:
	for finger: String in _poses:
		for pose: Array in _poses[finger]:
			var now := get_skeleton().get_bone_pose_rotation(pose[0])
			if curl.has(finger):
				now = _turned(finger, pose, curl[finger] * _closed) if _around else now.slerp(_turned(finger, pose, curl[finger]), _closed)
			_was[pose[0]] = now.slerp(_was.get(pose[0], now), _opens)
	_opens = 1.0


# The hand is about to be put into its hold (Hands.hold_on). It is there at once, and so is all that it feels.
# Only what you see of it slides there, from where you see it now, and so do its fingers.
func slide() -> void:
	_from_here()
	_slides_from = hand.global_transform.affine_inverse() * _seen_at()
	_slides = 1.0
	_slides_fast = SLIDE
	_slides_round = Vector3.ZERO
	_slides_after = Engine.get_physics_frames()


# The hand is about to let go of `thing` (Hands.let_go), and goes back to where the controller is, by way of `clear`.
# That again happens at once, and what you see of it glides there. The way it still has to go belongs to the
# controller, not to the place it left, so it never trails a hand that moves fast. Straight on it might go through the
# bar it was shut round: then it goes round it.
func glide(thing: Node3D, clear: Transform3D) -> void:
	slide()
	_slides_fast = GLIDE
	_slides_after = -1       # the hand itself is there already
	_hangs = true
	_hangs_on = null if thing is RigidBody3D else thing
	_hangs_at = _hangs_on.to_local(clear.origin) if _hangs_on else clear.origin
	_slides_round = _drawn.way_out(thing, _seen_at(), clear, hand.global_basis)


# A hand that let go may be caught where it was: its open fingers under a lid, or in a rack. It stays there while your
# real hand goes off, and would jump after it from a metre away. So as soon as it is behind and there is room for it at
# the real hand, it is there, and what you see of it glides after it. But not through a shut door, a lid or a wall: a hand
# that you push on into one stays on your side of it, as an empty hand does.
func _come_loose() -> void:
	var solid := Hands.collision_hand(hand)
	var behind := solid.global_position.distance_to(hand.global_position)
	var place := _hangs_on.to_global(_hangs_at) if is_instance_valid(_hangs_on) else _hangs_at
	if solid.mode != XRToolsCollisionHand.CollisionHandMode.COLLIDE or behind > FAR_OFF or solid.global_position.distance_to(place) > CLEAR:
		_hangs = false
	elif behind > HANGS and not _shut_off(solid, place) and not solid.test_move(hand.global_transform, Vector3.ZERO, null, .001, true):
		_slides_from = hand.global_transform.affine_inverse() * _seen_at()
		_slides = 1.0
		_slides_fast = GLIDE
		_slides_round = Vector3.ZERO
		_slides_after = -1
		Hands.put(hand, hand.global_transform)


# Whether something stands between the place where it let go and your real hand. Not from where the hand is now: for a
# moment a door that was let go is not solid to it, and it may be halfway in. And as far as your real fingers: they go
# through a thin door first.
func _shut_off(solid: XRToolsCollisionHand, place: Vector3) -> bool:
	var way := PhysicsRayQueryParameters3D.create(place, hand.global_transform * Hands.FINGERS, solid.collision_mask | Layers.HINGED)
	return not solid.get_world_3d().direct_space_state.intersect_ray(way).is_empty()


func _seen_at() -> Transform3D:
	var at := Hands.collision_hand(hand).global_transform
	if _slides <= 0.0:
		return at
	var still := smoothstep(0.0, 1.0, _slides)
	at = at.interpolate_with(hand.global_transform * _slides_from, still)
	at.origin += hand.global_basis * _slides_round * sin(PI * still)
	return at


func _turned(finger: String, pose: Array, shut: float) -> Quaternion:
	if _around and _surface.pinch:
		return pose[3].slerp(pose[4], shut)
	if finger != "Thumb" or not _around:
		return pose[1].slerp(pose[2], shut)
	if _surface.flat:
		return pose[1].slerp(pose[2], lerpf(-0.625, 1.0, shut))
	# Open the web between the thumb and index. In the stock fist the
	# thumb travels through the grip before arriving on top of it.
	var to: Quaternion = pose[1].slerp(pose[2], lerpf(0.34, 1.0, shut))
	return Quaternion(_thumb_axis, deg_to_rad(66.0) * (1.0 - shut)) * to if pose[0] == _thumb_base else to


func _bend(finger: String, shut: float, weight: float) -> void:
	var skeleton := get_skeleton()
	for pose: Array in _poses[finger]:
		skeleton.set_bone_pose_rotation(pose[0], skeleton.get_bone_pose_rotation(pose[0]).slerp(_turned(finger, pose, shut), weight))


func _process_modification() -> void:
	if _hangs:
		_come_loose()
	if not curl.is_empty():
		_closed = move_toward(_closed, 1.0, get_process_delta_time() * SPEED)
		for finger: String in curl:
			if _around:
				_bend(finger, curl[finger] * _closed, 1.0)
			else:
				_bend(finger, curl[finger], _closed)
	if _opens > 0.0:
		_opens = move_toward(_opens, 0.0, get_process_delta_time() * SPEED)
		var skeleton := get_skeleton()
		for bone: int in _was:
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(_was[bone], _opens))
		if _opens == 0.0:
			_was.clear()
	if _slides > 0.0 and Engine.get_physics_frames() > _slides_after:
		_slides = move_toward(_slides, 0.0, get_process_delta_time() * _slides_fast)
		var bones := get_skeleton().global_transform
		var by := bones.affine_inverse() * _seen_at() * Hands.collision_hand(hand).global_transform.affine_inverse() * bones if _slides > 0.0 else Transform3D()
		for skin in get_skeleton().get_children():   # the hand, and its mitten
			if skin is MeshInstance3D:
				skin.transform = by
