# Fingertip buttons: named points that fire once when a fingertip first touches them (not while it rests
# there). Each touch gives a small buzz. Used for simple buttons, like the record player's front.
#
# A press must not fire twice. A fingertip hovering at the edge of a point jitters in and out of it, and
# pulling the finger back crosses that edge again. So a point lets go only once the finger is well clear
# (RELEASE times the radius), and then stays quiet for a moment (QUIET).
#
# Fake hands (tests, and the app's --hand dev shot) aren't tracked: they set PushButton.fake_tips, and the
# points feel those fingertips too, as buttons do. A light switch is pressed by the same fake fingertip.
class_name TouchPoints
extends RefCounted

const RELEASE := 2.0     # the finger must back off to this many radii before the point can fire again
const QUIET := 0.35      # seconds a point ignores everything after it fires

var points: Dictionary   # name -> global position
var radius: float
var _resting := {}       # controller -> name of the point its finger is still on, or ""
var _fired := {}         # name -> when it last fired (seconds)


func _init(named_points: Dictionary, touch_radius := 0.06) -> void:
	points = named_points
	radius = touch_radius


# Names of the points touched for the first time this frame. A test's fingertips (PushButton.fake_tips,
# which push buttons read too) touch them as a tracked hand's do.
func poll(hands: Array) -> Array:
	var now := Time.get_ticks_msec() / 1000.0
	var hits := []
	var tips := []   # [who, fingertip]
	for who in _resting.keys():   # a test's fingertip that is gone has let go
		if who is String and int(who.get_slice(" ", 1)) >= PushButton.fake_tips.size():
			_resting.erase(who)
	for c: XRController3D in hands:
		if c.get_has_tracking_data():
			tips.append([c, Hands.fingertip(c)])
	for i in PushButton.fake_tips.size():
		tips.append(["test %d" % i, PushButton.fake_tips[i][0]])
	for t: Array in tips:
		var who = t[0]
		var tip: Vector3 = t[1]
		var on: String = _resting.get(who, "")
		if on != "":   # still on a button until well clear of it
			if tip.distance_to(points[on]) > radius * RELEASE:
				_resting[who] = ""
			continue
		for key: String in points:
			if tip.distance_to(points[key]) < radius and now - _fired.get(key, -1.0) > QUIET:
				_resting[who] = key
				_fired[key] = now
				if who is XRController3D:
					Hands.buzz(who, 0.4, 0.06)
				hits.append(key)
				break
	return hits

