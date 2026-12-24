# The one place that decides what each hand holds (docs/interactions.md, decision I1).
#
# Two distinct ways to hold portable things (Carried props, loose rags/garments, tape-measure blade):
#   - Trigger = temporary hold: squeeze the trigger to take hold, let go of the trigger to drop or throw.
#     While a thing is held solely by this temporary trigger pinch, pulling_trigger() and trigger_analog()
#     stay false/0 so moving a drill, remote, spray bottle or revolver by its trigger never fires it.
#   - Grip = latch hold: click the side grip on the same hold area and the thing latches onto your hand so
#     you can relax your fingers completely, carry it anywhere, and pull the trigger freely to work tools.
#     Click grip a second time to unlatch and let go (or whip your arm fast while releasing an unbroken
#     initial grip squeeze to throw naturally). Clicking grip while holding temporarily by trigger upgrades
#     the hold into a latch.
# World-anchored fixtures (doors, cupboards, drawers, knobs, curtains, pull chains, slingshot pouch) never
# latch: both grip and trigger hold them momentarily so your hand is never left tethered to a wall.
#
# How grabbing feels is tuned here and nowhere else:
#   - reach is measured from your real hand and from the hand you see (Hands.reach): if it looks like it
#     touches, it touches
#   - squeezing a moment before the hand arrives still takes hold, for WINDOW seconds. After that a shut
#     hand takes nothing, so walking into a door with a fist doesn't grab it
#   - a thing smaller than a hand (Holdable.small: a pull chain's ball, a lever, a lipstick) is taken only
#     by a squeeze begun on it, or SMALL_WINDOW before: a shut hand sweeping past doesn't catch it
#   - the fingers of the hand you see go round a loose thing, never into it (FingerWrap.clear_of)
#   - an open, empty hand feels a small tick when something comes within reach
#
# Behaviours never read the squeeze themselves. They listen to a Holdable's `taken` and `released`, or
# call take() and release() to pass a hand from one thing to another. A held thing that answers the
# trigger asks pulling_trigger() or trigger_analog().
class_name HandGrabber   # XR Tools already has a class called Grabber
extends Node

const TAKE := 0.6            # squeeze this hard to take something (or click to unlatch)...
const KEEP := 0.4            # ...and stay above this to keep an unlatched hold without edge flutter
const WINDOW := 0.5          # seconds a press keeps trying to take something
const SMALL_WINDOW := 0.25   # and a thing smaller than a hand: the press must begin on it, or this long before
const THROW_UNLATCH_SPEED := 2.15   # m/s: releasing a continuous initial grip squeeze mid-whip throws naturally
const THROW_MIN_HOLD := 0.12        # seconds of continuous initial grip hold before whip-release counts as a throw

# What one hand holds, and how it took it.
class Hold:
	var thing: Holdable
	var anchor: Node3D           # the hand you see, fixed on the thing. Null where the hand stays your own (cloth)
	var source := "grip"         # the squeeze that took it: "grip", "trigger", or "squeeze" from a fake hand
	var latched := false         # it stays in the hand with the fingers relaxed
	var latch_armed := false     # the squeeze that latched it has been let go, so the next click unlatches
	var taken_at := 0.0          # when, on _clock


var hands: Array[XRController3D] = []
var holding: Dictionary[XRController3D, Hold] = {}   # hand -> what it holds
var grip_mode := "grip_latch"                 # "grip_latch" (default), "hold_both", or "both_latch"
var grip: Callable = Hands.gripping           # (hand, threshold) -> bool: side grip button
var trigger_hold: Callable = Hands.trigger_holding   # (hand, threshold) -> bool: index trigger as temporary grab
var squeeze: Callable = Hands.squeezing       # (hand, threshold) -> bool: legacy combined hook used by fake-hand tests
var trigger: Callable = Hands.trigger_pulled  # (hand) -> bool: tool trigger action
var thumb: Callable = Hands.thumb_pressed     # (hand) -> bool: top thumb button (A/X/B) for one-handed tool switches
var _was := {}                                # hand -> was legacy squeeze active last frame
var _grip_was := {}                           # hand -> was side grip active last frame
var _trig_was := {}                           # hand -> was trigger hold active last frame
var _pending_source := {}                     # hand -> "grip" | "trigger" | "squeeze" for an active grab window
var _last_source := {}                        # hand -> most recent grab source (preserved across deferred take() handoffs)
var _until := {}                              # hand -> when its press stops trying to take something (on _clock)
var _prev_pos := {}                           # hand -> where the controller last was beside you, for throw-release speed
var _speeds := {}                             # hand -> smoothed controller speed in m/s
var _clock := 0.0
var resting: Array[XRController3D] = []       # hands busy with the menu's laser pointer: they start no new grabs
var _near := {}                               # hand -> the thing an open hand is within reach of
var _points := {}                             # empty hand -> where it reaches from this frame (Hands.reach_points), worked out once (_nearby)


func set_grip_mode(mode: String) -> void:
	if grip_mode == mode:
		return
	grip_mode = mode
	if grip_mode == "hold_both":
		for c: XRController3D in holding.keys():
			var h: Hold = holding[c]
			if h.latched:
				h.latched = false
				h.latch_armed = false
				if not _input_active_for_source(c, h.source):
					release(c)


func _source_latches(source: String) -> bool:
	match grip_mode:
		"grip_latch":
			return source == "grip"
		"both_latch":
			return source == "grip" or source == "trigger"
		_:
			return false


func _input_active_for_source(c: XRController3D, source: String) -> bool:
	if squeeze != Hands.squeezing:
		return bool(squeeze.call(c, KEEP))
	match source:
		"grip":
			return bool(_grip_was.get(c, false))
		"trigger":
			return bool(_trig_was.get(c, false))
		_:
			return bool(_grip_was.get(c, false)) or bool(_trig_was.get(c, false))


func _update_hand_speed(c: XRController3D, dt: float) -> void:
	var pos := c.position   # beside you, not in the world: in a moving car a still hand throws nothing
	if _prev_pos.has(c) and dt > 0.0001:
		var inst := pos.distance_to(_prev_pos[c]) / dt
		# Keep recent peak throw speed across ~80 ms of finger-opening travel so wrist deceleration
		# during the final 1–3 frames of opening grip never swallows a real throw.
		var decayed := float(_speeds.get(c, 0.0)) * exp(-dt * 11.0)
		_speeds[c] = maxf(inst, decayed)
	_prev_pos[c] = pos


func is_latched(c: XRController3D) -> bool:
	return holding.has(c) and holding[c].latched


func holding_by_trigger(c: XRController3D) -> bool:
	return holding.has(c) and not holding[c].latched and holding[c].source == "trigger"


# What this hand holds, or null. A behaviour asks this and anchor_of(): the Hold itself is the Grabber's own.
func held(c: XRController3D) -> Holdable:
	var h: Hold = holding.get(c)
	return h.thing if h and is_instance_valid(h.thing) else null


# The hand you see, fixed on what this hand holds. Null for an empty hand, and for one that stays your own.
func anchor_of(c: XRController3D) -> Node3D:
	var h: Hold = holding.get(c)
	return h.anchor if h else null


func _process(dt: float) -> void:
	_clock += dt
	var nearby := _nearby()
	var legacy_squeeze := squeeze != Hands.squeezing
	for c in hands:
		_update_hand_speed(c, dt)
		if holding.has(c) and not is_instance_valid(holding[c].thing):   # the thing was removed while held
			holding.erase(c)
		elif holding.has(c) and not holding[c].thing.enabled:   # it was switched off in the hand: a glass that broke
			release(c)

		if legacy_squeeze:
			var on: bool = bool(squeeze.call(c, KEEP if holding.has(c) else TAKE)) and not c in resting
			if on and not _was.get(c, false):
				_until[c] = _clock + WINDOW
				_pending_source[c] = "squeeze"
				_last_source[c] = "squeeze"
			if on and not holding.has(c) and _clock < _until.get(c, 0.0):
				_take_with_source(c, nearest(c, nearby, _clock < _until[c] - WINDOW + SMALL_WINDOW, _points.get(c, [])), "squeeze")
			elif not on and holding.has(c):
				release(c)
			_was[c] = on
			if not on and not holding.has(c):
				_hover_haptic(c, nearby)
			continue

		var grip_prev: bool = bool(_grip_was.get(c, false))
		var trig_prev: bool = bool(_trig_was.get(c, false))
		var grip_now: bool = bool(grip.call(c, KEEP if grip_prev else TAKE))
		var trig_now: bool = bool(trigger_hold.call(c, KEEP if trig_prev else TAKE))
		var grip_just_pressed := grip_now and not grip_prev
		var trig_just_pressed := trig_now and not trig_prev
		_grip_was[c] = grip_now
		_trig_was[c] = trig_now

		if c in resting:
			_until.erase(c)
			if holding.has(c) and not holding[c].latched:
				release(c)
			continue

		if holding.has(c):
			var h: Hold = holding[c]
			var thing: Holdable = h.thing
			var src: String = h.source
			if h.latched:
				var latch_down := grip_now if src == "grip" else trig_now
				var unlatch_clicked := grip_just_pressed or (grip_mode == "both_latch" and src == "trigger" and trig_just_pressed)
				if not h.latch_armed:
					if not latch_down:
						# Opening grip mid-whip on the initial continuous squeeze throws naturally;
						# relaxing at normal speed arms the latch so the item stays held hands-free.
						if thing is Carried and (_clock - h.taken_at) >= THROW_MIN_HOLD and float(_speeds.get(c, 0.0)) >= THROW_UNLATCH_SPEED:
							release(c)
						elif not thing.keeps_latched(_clock - h.taken_at):
							release(c)
						else:
							h.latch_armed = true
				elif unlatch_clicked:
					var next := thing.yields_to(c)
					release(c)
					_until.erase(c)   # this click unlatched; don't re-grab until released and clicked again
					if next:
						_take_with_source(c, next, "grip" if grip_just_pressed else "trigger")
			else:
				# Temporary hold (or non-latchable fixture): clicking grip mid-hold on a portable item upgrades to a latch!
				if src == "trigger" and grip_just_pressed and thing.can_latch() and _source_latches("grip"):
					h.source = "grip"
					h.latched = true
					h.latch_armed = false
					h.taken_at = _clock
					_last_source[c] = "grip"
					if Hands.collision_hand(c):
						Haptics.tick(c, 0.22, 215.0)
				else:
					var still_held := grip_now if src == "grip" else (trig_now if src == "trigger" else (grip_now or trig_now))
					if not still_held:
						release(c)
			continue

		# Empty hand: open or refresh grab reach window on a fresh grip or trigger press.
		if grip_just_pressed:
			_until[c] = _clock + WINDOW
			_pending_source[c] = "grip"
			_last_source[c] = "grip"
		elif trig_just_pressed:
			_until[c] = _clock + WINDOW
			_pending_source[c] = "trigger"
			_last_source[c] = "trigger"

		var p_src: String = String(_pending_source.get(c, ""))
		var p_active := (p_src == "grip" and grip_now) or (p_src == "trigger" and trig_now)
		if p_active and _clock < float(_until.get(c, 0.0)):
			var found := nearest(c, nearby, _clock < float(_until[c]) - WINDOW + SMALL_WINDOW, _points.get(c, []))
			if found and found.grip_only and p_src == "trigger":   # this pull is spent: it takes nothing behind it either
				_until.erase(c)
				found = null
			if found != null:
				_take_with_source(c, found, p_src)

		if not grip_now and not trig_now and not holding.has(c):
			_hover_haptic(c, nearby)


func _hover_haptic(c: XRController3D, nearby: Array) -> void:
	var in_reach := nearest(c, nearby, true, _points.get(c, []))
	if in_reach and in_reach != _near.get(c) and Hands.collision_hand(c):
		Haptics.tick(c, 0.14, 240.0)
	_near[c] = in_reach


# Whether this hand's trigger is pulled for a tool's action while held (drill, remote, spray bottle,
# saxophone, lighter, revolver). While the hand is holding the item purely by a temporary trigger hold
# (or pointing at the settings menu), the trigger is busy holding/clicking and does not fire the tool.
func pulling_trigger(c: XRController3D) -> bool:
	if c == null or c in resting or holding_by_trigger(c):
		return false
	return bool(trigger.call(c))


# Analog 0..1 trigger pull for variable-speed tools (cordless drill, garden hose nozzle). Returns 0 while
# the trigger is acting as a temporary grab hold or menu laser click.
func trigger_analog(c: XRController3D) -> float:
	if c == null or c in resting or holding_by_trigger(c):
		return 0.0
	var val := Hands.trigger_amount(c)
	if val > 0.02:
		return val
	return 1.0 if bool(trigger.call(c)) else 0.0


# Whether this hand's top thumb button (A/X, or B on right hand) is pressed: lets a hand holding a tool
# click its thumb lock or direction switch with one hand.
func pressing_thumb(c: XRController3D) -> bool:
	return thumb.call(c)


# Whether this hand is taking `thing`, for a button that rides on it (PushButton): it holds the thing, or
# it has just shut and is still trying to take hold of something. A hand shut long ago (pointing with
# its grip held) is not.
func taking(c: XRController3D, thing: Holdable) -> bool:
	if holding.has(c):
		return holding[c].thing == thing
	if _clock >= float(_until.get(c, 0.0)):
		return false
	if squeeze != Hands.squeezing:
		return bool(_was.get(c, false))
	var p_src: String = String(_pending_source.get(c, ""))
	return (p_src == "grip" and bool(_grip_was.get(c, false))) or (p_src == "trigger" and bool(_trig_was.get(c, false)))


# Whether this hand is shut on nothing: a fist. Its grip is closed, it holds nothing, and its press no
# longer tries to take something.
func closed_on_nothing(c: XRController3D) -> bool:
	if holding.has(c) or c in resting or _clock < float(_until.get(c, 0.0)):
		return false
	return bool((_was if squeeze != Hands.squeezing else _grip_was).get(c, false))


# What this hand would take: of the things within reach, the highest priority, then the nearest.
# It runs for each open hand every frame, so it is kept cheap: the hand's reach points are worked out
# once, and a quick test (Holdable.far_from) passes over anything clearly out of reach before the exact
# measure. That test never skips a thing a hand could take.
# `among`: the things to look at, if the caller has already narrowed them down (_nearby).
# `fresh`: the squeeze has only just begun. A squeeze begun a while ago passes over small things.
# `points`: the hand's reach points, if the caller has them already (this frame's, from _nearby).
func nearest(c: XRController3D, among = null, fresh := true, points := []) -> Holdable:
	var best: Holdable = null
	var best_distance := INF
	if points.is_empty():
		points = Hands.reach_points(c)
	var middle: Vector3 = points[0]
	var spread := 0.0   # every reach point is within this of `middle`
	for p: Vector3 in points:
		spread = maxf(spread, p.distance_to(middle))
	for thing: Holdable in among if among != null else get_tree().get_nodes_in_group(Holdable.GROUP):
		if (best and thing.priority < best.priority) or thing.far_from(middle, spread) or (not fresh and thing.small()):
			continue
		var d := thing.reach_from(points)   # Hands.reach(c, thing.distance, points), which cloth does in one pass
		if d >= thing.within or (best and thing.priority == best.priority and d >= best_distance):
			continue
		if not thing.takeable(c):
			continue
		best_distance = d
		best = thing
	return best


# The holdables any empty hand might reach this frame: one quick test for both hands together, so
# each hand then looks at a handful of things instead of the whole house. Only the awake ones are
# looked at: a holdable in a resting room is never near a hand (lib/room_view.gd wakes the room a hand
# is in and every room next to it), but one on a loose thing may be (Holdable._find_carrier). Each
# empty hand's reach points are kept for nearest.
func _nearby() -> Array:
	_points.clear()
	var points := []
	for c in hands:
		if not holding.has(c):
			_points[c] = Hands.reach_points(c)
			points.append_array(_points[c])
	if points.is_empty():
		return []
	var middle := Vector3.ZERO
	for p: Vector3 in points:
		middle += p
	middle /= points.size()
	var spread := 0.0
	for p: Vector3 in points:
		spread = maxf(spread, p.distance_to(middle))
	var found := []
	for thing: Holdable in Holdable.awake():
		if not thing.far_from(middle, spread):
			found.append(thing)
	return found


func take(c: XRController3D, thing: Holdable) -> void:
	var inherited_source := ""
	if holding.has(c):
		inherited_source = holding[c].source
	elif squeeze != Hands.squeezing:
		inherited_source = "squeeze"
	elif bool(_grip_was.get(c, false)):
		inherited_source = "grip"
	elif bool(_trig_was.get(c, false)):
		inherited_source = "trigger"
	else:
		inherited_source = String(_last_source.get(c, "grip"))
	_take_with_source(c, thing, inherited_source)


func _take_with_source(c: XRController3D, thing: Holdable, source: String) -> void:
	if thing == null:
		return
	release(c)
	var second_hand := thing is Carried and thing.holder != null and thing.holder != c and (thing as Carried).allows_two_hands(c)
	if thing.holder and not second_hand:   # passed from the other hand: it was never let go, so no `released`
		_until.erase(thing.holder)   # that hand's squeeze is spent: still shut, it doesn't snatch the thing straight back
		_unlock(thing.holder)
	var anchor: Node3D = null
	var hand := Hands.collision_hand(c)   # no hand model in headless tests
	if hand:
		if thing.locks_hand:
			var reach := hand.global_transform
			var wrap: FingerWrap = Hands.fingers(c) if thing is Carried else null   # a search of the hand: once
			if thing is Carried and thing.grip_pose != Transform3D.IDENTITY:
				reach = thing.part.global_transform * thing.grip_pose.affine_inverse()
			var at := wrap.fit_carried(thing, reach) if wrap else thing.grip_at(reach)
			anchor = Hands.hold_on(c, thing.part, self, at, thing.touches)
		else:   # the hand stays your own, shut on the thing
			Hands.set_pose(c, self, Hands.HOLDING)
	_pickup_feedback(c, thing, hand != null)
	var use_latch := (squeeze == Hands.squeezing) and thing.can_latch() and _source_latches(source)
	var btn_currently_down := (source == "grip" and bool(_grip_was.get(c, false))) or (source == "trigger" and bool(_trig_was.get(c, false)))
	var h := Hold.new()
	h.thing = thing
	h.anchor = anchor
	h.source = source
	h.latched = use_latch
	h.latch_armed = use_latch and not btn_currently_down
	h.taken_at = _clock
	holding[c] = h
	_last_source[c] = source
	if second_hand:
		(thing as Carried).take_second(c)
		return
	thing.holder = c
	thing.taken.emit(c)


# One pulse per new grip. Keep the weight in its strength, and give ice
# a short snap and a warm case or hot liquid a longer low buzz.
func _pickup_feedback(c: XRController3D, thing: Holdable, has_hand: bool) -> void:
	var body := (thing as Carried).body if thing is Carried else null
	var heavy := body != null and body.mass > 1.2
	var strength := clampf(0.28 + body.mass * 0.06, 0.28, 0.6) if heavy else 0.28
	if Settings.pc_detail and body:
		var cup := Vessel.on_body(body)
		var state := cup.thermal_state() if cup else 0
		if state < 0 or body.get_meta(&"surface", "") == "ice":
			Haptics.pulse(c, strength + 0.07, 0.036, 210.0)
			return
		if state > 0 or body.get_meta(&"warm_case", false):
			Haptics.pulse(c, strength + 0.12, 0.076, 136.0)
			return
	if has_hand:
		Haptics.pulse(c, strength, 0.032 if heavy else 0.024, 95.0 if heavy else 195.0)


func release(c: XRController3D) -> void:
	if not holding.has(c):
		return
	var thing: Holdable = _unlock(c)
	if thing is Carried:
		var carried := thing as Carried
		if c == carried.second_holder:
			carried.release_second(c)
			return
		if c == carried.holder and carried.second_holder != null:
			carried.promote_second()
			return
	thing.holder = null
	thing.released.emit(c)


# A one-shot action such as pulling off a cap uses up the press. Otherwise
# the still-closed hand can take the bottle on the next frame.
func finish_action(c: XRController3D) -> void:
	_until.erase(c)
	release(c)


func release_all() -> void:
	for c in holding.keys():
		release(c)


# The hand you see goes back to following the real one.
func _unlock(c: XRController3D) -> Holdable:
	var h: Hold = holding[c]
	holding.erase(c)
	if h.anchor:
		Hands.let_go(c, h.anchor, self)
	elif Hands.collision_hand(c):
		Hands.clear_pose(c, self)
		if Hands.fingers(c):
			Hands.fingers(c).open()
	return h.thing
