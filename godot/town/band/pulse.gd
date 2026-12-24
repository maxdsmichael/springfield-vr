# The wrist marks corners, not button presses. Work in metres in the
# conductor's plane, mirrored for a left hand. All times here exclude pauses.
extends RefCounted

enum { RAISE, READY, PREP, PLAY, CUT, BOW, LOST }
const FAST := .25
const SLOW := .86
const STILL := .26
const IN := 1
const OUT := 2
const UP := 3
# The tip returns to the same horizontal plane on every beat. After
# three it travels a little further out, rounds the corner, then comes
# back in for four. The biggest lift is BETWEEN four and the next one.
const POINTS := [0., -.20, .24, .13]
const LEAVE := [.018, -.30, .375, .04]
const ARRIVE := [-.042, -.015, .343, -.009]
const HEIGHT := [.14, .118, .135, .365]
var state := RAISE
var lift := 0.
var period := .5
var phase := 0.  # quarter notes, including the opening rests in the printed book
var confidence := 1.
var accent := 0.
var energy := 0.
var accepted := 0
var age := 0.
var _home := Vector2.INF
var _top := Vector2.ZERO
var _point := Vector2.INF
var _corner := Vector2.ZERO
var _far := Vector2.ZERO
var _speed := 0.
var _peak := 0.
var _slow := 0.
var _time := 0.
var _beat := 0
var _previous := 0.
var _marked := 0.
var _last := 0.
var _end := 0.
var _apex_time := 0.
var _level := false
var _landing := Vector2.ZERO
var _crest := 0.
var _low := Vector2.INF
var _low_time := 0.
var suspended := false
var _patterns := PackedInt32Array()
var _periods := PackedFloat32Array()


static func four(beat: float) -> Vector2:
	var i := posmod(floori(beat), 4)
	var t := fposmod(beat, 1.)
	var x := bezier_interpolate(POINTS[i], LEAVE[i], ARRIVE[i], POINTS[(i + 1) % 4], t)
	return Vector2(x, HEIGHT[i] * sin(PI * t))


static func trace(beat: float, patterns: PackedInt32Array) -> Vector2:
	var tick := floori(beat)
	if tick < 0 or tick >= patterns.size():
		return four(beat)
	var i := patterns[tick]
	var t := fposmod(beat, 1.)
	if i == 0 and tick + 1 < patterns.size() and patterns[tick + 1] == OUT:
		return Vector2(bezier_interpolate(0., .026, .225, .24, t), HEIGHT[0] * sin(PI * t))
	return four(i + t)


func direction(tick: int) -> int:
	if tick >= 0 and tick < _patterns.size():
		return _patterns[tick]
	return posmod(tick - _patterns.size(), 4)


func setup(first: float, last: float, end: float, patterns := PackedInt32Array(),
		periods := PackedFloat32Array()) -> void:
	_patterns = patterns
	_periods = periods
	# Count complete empty bars silently before the invitation. Keep pickups.
	_beat = floori(first + .02)
	while _beat > 0 and direction(_beat) != 0:
		_beat -= 1
	phase = float(_beat)
	_last = last
	_end = end


func _change(next: int) -> void:
	state = next
	age = 0.


func rebase() -> void:
	# A menu pointer or a hand change mustn't write a stroke across the room.
	_point = Vector2.INF
	_home = Vector2.INF
	_low = Vector2.INF
	_crest = -INF
	if state == PREP:
		_change(READY)


func _anchor(at: Vector2) -> void:
	_corner = at
	_far = at
	_slow = 0.
	_speed = 0.
	_peak = _time


func sample(tip: Vector2, dt: float) -> void:
	# The lowest point may fall on the last frame before a pause.
	# Preserve that pending beat if the hand hasn't moved away.
	if suspended:
		suspended = false
		if _point.distance_to(tip) > .065:
			rebase()
	age += dt
	_time += dt
	accent = move_toward(accent, 0., dt * 5.)
	if state == LOST:
		lift = move_toward(lift, 0., dt * 2.8)
		return
	if state == BOW:
		lift = 1. - smoothstep(.42, 1.16, age)
		phase = minf(_end + 2., phase + dt / period)
		return
	if not _point.is_finite() or tip.distance_to(_point) > .64:
		_point = tip
		_anchor(tip)
		if state == CUT:
			_top = tip
	var before := _point
	_point = _point.lerp(tip, 1. - exp(-dt * 84.))
	if state < PLAY:
		_prepare(dt)
		if state != PREP:
			return
	if state == CUT:
		# Keep the last chord alive for a little breath, then let the
		# conductor close it. A missed release gets a ragged ending.
		if _point.y > _top.y:
			_top = _point
		var close := _point - _top
		if age > .06 and (close.y < -.109 or absf(close.x) > .175):
			phase = _end
			_change(BOW)
		elif age > maxf(1.25, 2.4 * period):
			_change(LOST)
		return
	if state != PLAY or not _rebound():
		_stroke(before, dt)
	if state != PLAY:
		return
	# Predict the subdivisions between gestures. Pay off small phase errors
	# continuously. Never jump back or seek a voice that's already playing.
	var gap := (_time - _marked) / period
	var error := _beat + gap - phase
	# A rounded rebound can turn early on two and four. Let the
	# preceding strong beat carry more of the subdivision in between.
	if not _level and _previous > 0. and direction(_beat) % 2 == 1:
		error += .80 * ((_marked - _previous) / period - 1.)
	var rate := clampf(1. + 1.9 * error, .58, 1.48)
	if gap > 1.45:
		confidence = maxf(0., confidence - .187 * dt / period)
		rate *= lerpf(.72, 1., confidence)
	if confidence <= .001:
		_change(LOST)
		return
	phase += dt * rate / period
	# Always hear the last attack before asking for a cutoff.
	var hold := _end - minf(.30, (_end - _last) * .55)
	if phase >= hold:
		phase = hold
		# A closing stroke may already be on its way from the upbeat.
		_top = _corner if gap < 1.22 and _corner.y > _point.y else _point
		_change(CUT)


# Gather on the final upbeat, early enough to see the request to close.
func final_breath() -> float:
	return smoothstep(_last - .84, _last, phase) if state == PLAY or state == CUT else 0.


func _prepare(dt: float) -> void:
	if state == RAISE:
		if _point.y < -.14 or _home.distance_to(_point) > .063:
			_home = _point
			age = 0.
		lift = move_toward(lift, smoothstep(0., STILL, age), 3.8 * dt)
		if age >= STILL:
			_change(READY)
			_home = _point
		return
	lift = move_toward(lift, 1., dt * 4.)
	if state == READY:
		if _point.y < _home.y:
			_home = _point
		if _point.y - _home.y > .079:
			_change(PREP)
			_top = _point
			_apex_time = _time
			_anchor(_point)
		return
	if _point.y > _top.y + .002:
		_top = _point
		_apex_time = _time
		_anchor(_point)
	elif _time - _apex_time > 1.6:
		_home = _point
		_change(READY)


# In a level pattern the ictus is the bottom of each arc. Listen for
# two landing inward on the same plane as one before switching over.
# A crest (particularly the big one after four) is never another beat.
func _rebound() -> bool:
	if not _level and direction(_beat) != 0:
		return false
	_crest = maxf(_crest, _point.y)
	if _time - _marked > period * 1.6:
		if not _level:
			return false
		# After a hesitation the lift is preparation. Hand the falling
		# stroke back to the directional detector at the crest.
		if _crest - _point.y < .035:
			return true
		_anchor(Vector2(_point.x, _crest))
		_level = false
		return false
	if _crest - _point.y > .034 and _point.y < _low.y:
		_low = _point
		_low_time = _time
	if _point.y - _low.y > .0025:
		var v := _low - _landing
		var height := _crest - _landing.y
		var good := false
		match direction(_beat + 1):
			IN: good = v.x < -.064
			OUT: good = v.x > .115
			UP: good = v.x < -.032
			_: good = height > .103 and absf(v.x) < .32
		if good and height > .052 and absf(v.y) < (.092 if _level else .066):
			_far = _low
			_peak = _low_time
			_hit(v, true)
			return true
		_low = Vector2.INF
		_crest = _point.y
	# Don't let the horizontal turn claim two a frame before its
	# rebound, especially when a small gesture is sampled at high Hz.
	return _level or (_low.is_finite() and _low.x < _landing.x - .064
			and absf(_low.y - _landing.y) < .066 and _crest - _landing.y > .052)


func _stroke(before: Vector2, dt: float) -> void:
	var delta := _point - before
	var travel := _point - _corner
	var reach := _far - _corner
	var speed := delta.length() / maxf(dt, .001)
	_speed = maxf(_speed, speed)
	# A slight retreat into tracking noise can still be a quiet stop.
	# Remember the furthest point even when the hand settles behind it.
	if travel.length_squared() > reach.length_squared():
		_far = _point
		_peak = _time
		reach = travel
	_slow = _slow + dt if speed < maxf(.055, _speed * .16) else 0.
	if reach.length_squared() < .061 * .061:
		return
	var turned := speed > .12 and reach.normalized().dot(delta.normalized()) < .23
	if turned or _slow >= .026 or _far.distance_squared_to(_point) > .005 * .005:
		_hit(reach)


static func _shape(v: Vector2, count: int) -> bool:
	match posmod(count, 4):
		IN: return -v.x > .054 and -v.x > absf(v.y) * .50
		OUT: return v.x > .074 and v.x > absf(v.y) * .68
		UP: return v.y > .052 and v.y > absf(v.x) * .42
		_: return -v.y > .082 and -v.y > absf(v.x) * .61


func _hit(v: Vector2, level := false) -> void:
	var stamp := _peak
	_anchor(_far)
	if state == PREP:
		if v.y > -.137 or not _shape(v, 0):
			return
		period = clampf(stamp - _apex_time, FAST, SLOW)
		_change(PLAY)
	else:
		var interval := stamp - _marked
		if interval < maxf(.177, .42 * period):
			return
		var gap := interval / period
		var step := 1
		if not level and (gap > 1.68 or not _shape(v, direction(_beat + 1))):
			# After a missed beat, use the direction nearest the audible
			# count. An unambiguous downbeat can bring a whole bar back.
			step = maxi(1, roundi(phase - _beat))
			if not _shape(v, direction(_beat + step)):
				if _shape(v, direction(_beat + step + 1)) and gap > 1.32:
					step += 1
				elif step > 1 and _shape(v, direction(_beat + step - 1)):
					step -= 1
				else:
					return
		if step == 1:
			var uneven := smoothstep(.16, .53, absf(gap - 1.))
			confidence = clampf(confidence + lerpf(.14, -.115, uneven), 0., 1.)
			# Settle quickly after the breath. Measuring two strokes
			# together cancels alternating short and long rebounds.
			var span := (stamp - _previous) * .5 if _previous > 0. else interval
			var response := .77 if accepted < 3 else .52
			if level:
				# With every arrival on the same plane we can follow
				# a change of tempo more closely, even into the cutoff.
				span = lerpf(span, interval, .38)
				response = .82
			period = lerpf(period, clampf(span, FAST, SLOW), response)
			_previous = _marked
		else:
			# A skipped pair costs more than one missed corner. Repeating
			# just up and down should eventually lose the other players.
			_previous = 0.
			# Give a clear returning downbeat the benefit of the doubt.
			var cost := .075 if direction(_beat + step) == 0 else minf(.20, .075 * (step - 1))
			confidence = maxf(.03, confidence - cost)
		# The interval just completed belongs to the old tempo. Carry
		# the player's relative pace into the new bar and forget the
		# old two-stroke average before measuring the next interval.
		if _beat + step < _periods.size() and _periods[_beat + step] != _periods[_beat]:
			period = clampf(period * _periods[_beat + step] / _periods[_beat], FAST, SLOW)
			_previous = 0.
		_beat += step
	_level = level
	_landing = _corner
	_crest = _landing.y
	_low = Vector2.INF
	_marked = stamp
	accepted += 1
	accent = 1. if direction(_beat) == 0 else .52
	energy = lerpf(energy, clampf((v.length() - .24) * 13., -2.1, 2.3), .42)
