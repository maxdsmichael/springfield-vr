# PC surface motion. A crest, trough and the flecks of its spray are
# pictures of water still in the spill. No litres leave the flow solver.
extends MultiMeshInstance3D

const LIMIT := 80
const MOVERS := 12
const RATE := 30
const FINGERS := ["Index_Tip", "Middle_Tip", "Ring_Tip", "Thumb_Tip"]

class Touch:
	var who := 0
	var frame := -1
	var previous := Vector3.INF
	var wet := 0
	var last_hit := -100.0
	var last_flick := -100.0

class Bead:
	var spill: int
	var cup: Vessel
	var outside: float
	var start: Vector3
	var velocity: Vector3
	var size: float
	var age: float

var _touches: Array[Touch] = []
var _drops: Array[Bead] = []
var _count := 0
var _last_frame := -100
var _follow := 0.0
var _now := 0.0
var _wash := AudioStreamPlayer3D.new()
var _volume := 0.0
var _target := 0.0
var _wash_at := Vector3.ZERO
var _shots: Array[AudioStreamPlayer3D] = []
var _last_drop: AudioStream
var _take := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 24
	set_meta("no_ink", true)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pearl := SphereMesh.new()
	pearl.radius = 1.0
	pearl.height = 2.0
	pearl.radial_segments = 8
	pearl.rings = 4
	pearl.material = Water.spray_paint()
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = pearl
	multimesh.instance_count = LIMIT
	multimesh.visible_instance_count = 0
	for i in LIMIT:
		_drops.append(Bead.new())
	for i in MOVERS:
		_touches.append(Touch.new())
	_wash.unit_size = 1.2
	_wash.stream = Water._loops.water_stone
	add_child(_wash)
	for cue in ["drip_pool", "drip_stone", "rain_drip", "puddle_splash_1", "puddle_splash_2", "puddle_splash_3"]:
		Sounds.takes(cue)
	for i in 6:
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 1.3
		_shots.append(voice)
		add_child(voice)
	set_physics_process(false)


func forget(spill: Node) -> void:
	var id := spill.get_instance_id()
	for i in range(_count - 1, -1, -1):
		if _drops[i].spill == id:
			_remove(i)
	multimesh.visible_instance_count = _count
	if Water._puddles.is_empty():
		for touch in _touches:
			touch.who = 0
		_follow = 0.0
		_volume = 0.0
		_target = 0.0
		_wash.stop()
		for voice in _shots:
			voice.stop()
		set_physics_process(false)


func _remove(i: int) -> void:
	_count -= 1
	var retired := _drops[i]
	retired.cup = null
	_drops[i] = _drops[_count]
	_drops[_count] = retired


func splash(spill: Node3D, at: Vector3, strength: float, along := Vector2.ZERO, cup: Vessel = null, beads := -1, lift := -1.0) -> void:
	var crown := along.is_zero_approx()
	var count := beads
	if count < 0:
		count = ceili(strength * 16.0) + 3 if crown else ceili(strength * 5.0)
	var side := along.orthogonal()
	# The wave starts at the contact, but spray escapes around the bowl.
	# Measure it in the vessel's frame so a long handle never shifts the fan.
	var origin := Vector3(at.x, spill.global_position.y, at.z)
	var outside := 0.0
	var upright := cup != null and cup.global_basis.y.y >= 0.99
	if cup:
		outside = maxf(cup.bottom.x, cup.mouth.x) / Vessel.WALL
		if upright:
			origin.x = cup.global_position.x
			origin.z = cup.global_position.z
	count = mini(count, LIMIT - _count)
	var turn := _rng.randf()
	for i in count:
		# Each bead has its share of the crown and leaves anywhere in it, with a speed, a height and a size of its
		# own. Dealt out by one steady angle, every splash was the same neat wheel.
		var own := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
		var ray := Vector2.from_angle(TAU * (turn + (i + _rng.randf()) / count)) if crown \
				else side * (1.0 if i % 2 == 0 else -1.0) + along * (0.35 + own.x * 0.36)
		var fan := Vector3(ray.x, 0.0, ray.y)
		var start := origin + (fan.normalized() * (outside + 0.014) if upright else fan * 0.014)
		if cup and not spill.wet_at(start):
			continue
		var drop := _drops[_count]
		_count += 1
		drop.cup = cup
		drop.outside = outside
		drop.spill = spill.get_instance_id()
		drop.start = start
		if lift >= 0.0:
			var rise := lift * (0.78 + 0.22 * own.y)
			drop.velocity = fan * lift * (0.52 + 0.23 * own.x) + Vector3.UP * rise
			drop.size = 0.0016 + strength * (0.003 + own.z * 0.0012)
		else:
			var rise := (0.39 + strength * 1.42) * (0.79 + own.y * 0.21)
			drop.velocity = fan * (0.23 + strength * 0.84) * (1.0 + own.x * 0.2) + Vector3.UP * rise * (1.0 if crown else 0.63)
			drop.size = 0.003 + strength * (0.0042 + own.z * 0.002)
		drop.age = 0.0
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	_follow -= dt
	sample()
	# Hold the measured speed until the next sample, then ease out.
	# Decaying between samples would chop a slow swipe into clicks.
	_volume = move_toward(_volume, _target, dt * (9.0 if _target > _volume else 3.6))
	if _volume > 0.0:
		# A small wash still needs to clear the room ambience. Reserve
		# the strongest accent for a landing, even on a fast crossing.
		_wash.volume_db = linear_to_db(_volume / (0.43 + 0.57 * _volume)) - 6.0
		_wash.pitch_scale = 0.78 + _volume * 0.36
		_wash.global_position = _wash_at + Vector3.UP * 0.02
		if not _wash.playing:
			_play(_wash)
	elif _wash.playing:
		_wash.stop()
	var i := 0
	while i < _count:
		var bead := _drops[i]
		bead.age += dt
		var t := bead.age
		var delta := bead.velocity * t - Vector3.UP * (4.905 * t * t)
		if delta.y <= 0.0:
			_remove(i)
			continue
		var speed := bead.velocity - Vector3.UP * (9.81 * t)
		var scale_y := 1.0 + speed.length() * 0.86
		var point := bead.start + delta
		# The pan can overtake its own spray on a quick turn. Retire a
		# fleck on contact with the moving wall, including its drawn size.
		if is_instance_valid(bead.cup):
			var local := bead.cup.to_local(point)
			var pad := bead.size * scale_y
			var reach := bead.outside + pad
			if local.y >= -pad and local.y <= bead.cup.deep + pad and local.x * local.x + local.z * local.z < reach * reach:
				_remove(i)
				continue
		var spin := Basis(Quaternion(Vector3.UP, speed.normalized()))
		var axes := spin.scaled_local(Vector3(1.0, scale_y, 1.0) * bead.size)
		multimesh.set_instance_transform(i, Transform3D(axes, point))
		i += 1
	multimesh.visible_instance_count = _count
	if _count == 0 and _follow <= 0.0 and _volume <= 0.0:
		set_physics_process(false)


func play_hit(cue: String, at: Vector3, db: float, pitch: float) -> void:
	var voice := _shots[_take]
	_take = (_take + 1) % _shots.size()
	var takes := Sounds.takes(cue)
	if takes.is_empty():
		return
	var take := randi_range(0, takes.size() - 1)
	if takes.size() > 1 and Sounds.decoded(takes[take]) == _last_drop:
		take = (take + 1) % takes.size()
	voice.stream = Sounds.decoded(takes[take])
	_last_drop = voice.stream
	voice.global_position = at + Vector3.UP * 0.02
	voice.pitch_scale = pitch
	voice.volume_db = db
	_play(voice)


func _play(voice: AudioStreamPlayer3D) -> void:
	var walls := get_tree().get_first_node_in_group(SoundWalls.GROUP) as SoundWalls
	if walls:
		walls.place(voice)
	voice.play()


func sample() -> void:
	var frame := Engine.get_physics_frames()
	var hz := float(Engine.physics_ticks_per_second)
	if frame - _last_frame < roundi(hz / RATE):
		return
	_now = frame / hz
	var dt := minf(0.12, (frame - _last_frame) / hz)
	_last_frame = frame
	_target = 0.0
	var slot := 0
	for hand in PushButton.hands:
		if not is_instance_valid(hand) or slot >= 2:
			continue
		var touch := _touches[slot]
		slot += 1
		if get_viewport().use_xr and not hand.get_has_tracking_data():
			touch.who = 0
			continue
		# A snapped grip may put the fingers on the other side of a
		# handle in one frame. The held prop has its own contact below.
		if PushButton.grabber and PushButton.grabber.held(hand) is Carried:
			touch.who = 0
			continue
		# The visible fingers stop at the counter. Never use a controller
		# pushed through the counter as the point of contact.
		var seen := Hands.collision_hand(hand)
		var pose := seen.global_transform if seen else hand.global_transform
		var palm := pose * Hands.PALM - Vector3.UP * 0.014
		var tip := pose * Hands.FINGER
		if seen and seen.hand_skeleton:
			var bones := seen.hand_skeleton
			var xf := bones.global_transform
			tip = Vector3.INF
			for name_of_tip: String in FINGERS:
				var point := Water._bone_at(bones, xf, name_of_tip)
				if point.y < tip.y:
					tip = point
		tip.y -= 0.009
		var finger := tip.y < palm.y
		_move(touch, hand, tip if finger else palm, 0.016 if finger else 0.039, dt, frame)
	# Carried already keeps the held, rolling and airborne set. Look at
	# actual support contacts, so a rotating wheel won't bob on its box.
	for item: Carried in Carried.astir:
		if not is_instance_valid(item) or item.broken or item.body.freeze or item.body.sleeping:
			continue
		var body := item.body
		if not item.holder and body.linear_velocity.length_squared() < 0.0016 and body.angular_velocity.length_squared() < 0.09:
			continue
		var touch := _track(item.get_instance_id(), frame)
		if not touch:
			break
		var cup := Vessel.on_body(body)
		var foot := _foot(item, cup)
		var size := item.box.size
		var width := size.x + size.y + size.z - item.box.get_longest_axis_size() - item.box.get_shortest_axis_size()
		var radius := clampf(width * 0.34, 0.014, 0.105)
		_move(touch, item, foot, radius, dt, frame, cup)


func _track(who: int, frame: int) -> Touch:
	var spare: Touch
	for i in range(2, MOVERS):
		var touch := _touches[i]
		if touch.who == who:
			return touch
		if touch.frame != frame and (not spare or touch.frame < spare.frame):
			spare = touch
	return spare


func _foot(item: Carried, cup: Vessel) -> Vector3:
	var body := item.body
	var xf := body.global_transform
	# Several points of a flat pan can rest on the floor. The first
	# contact switches between them, even when it isn't moving.
	if cup and cup.global_basis.y.y >= 0.99:
		var base := cup.global_position
		base.y = (xf * item.box).position.y
		return base
	var centre := xf * item.box.get_center()
	var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
	if state:
		for i in mini(state.get_contact_count(), 6):
			if state.get_contact_local_normal(i).y > 0.6:
				return state.get_contact_collider_position(i)
	# While carried just above a film there may be no floor contact yet.
	# A tilted long tool reaches the water with its low end first.
	var half := item.box.size * 0.5
	var down := xf.basis.transposed() * Vector3.DOWN
	var end := Vector3.ZERO
	for axis in 3:
		if absf(down[axis]) > 0.04:
			end[axis] = signf(down[axis]) * half[axis]
	return centre + xf.basis * end


func _move(touch: Touch, source: Node, at: Vector3, radius: float, dt: float, frame: int, cup: Vessel = null) -> void:
	var id := source.get_instance_id()
	var before := touch.previous
	if touch.who != id or frame - touch.frame > Engine.physics_ticks_per_second * 0.2:
		touch.who = id
		touch.wet = 0
		touch.last_hit = -100.0
		touch.last_flick = -100.0
		before = at - source.body.linear_velocity * dt if source is Carried else at
	touch.previous = at
	touch.frame = frame
	var travel := at - before
	var span := travel.length()
	if span < 0.002 or span < 0.045 * dt:
		return
	if span > maxf(0.26, dt * 7.5):   # teleport, reset or tracking recovery
		touch.wet = 0
		return
	var lateral := Vector2(travel.x, travel.z)
	var down := maxf(-travel.y / dt, 0.0)
	var speed := lateral.length() / dt
	# Check a short sweep, including its ends. Fast rolling things can
	# cross a thin puddle between two checks of a sleeping spill.
	var steps := clampi(ceili(span / 0.034), 1, 9)
	for spill in Water._puddles:
		if spill.water <= 0.0 or spill.is_queued_for_deletion():
			continue
		var centre := spill.global_position
		var reach := span + 0.08
		if absf(at.y - centre.y) > reach or absf(at.x - centre.x) > spill.scale.x + reach or absf(at.z - centre.z) > spill.scale.z + reach:
			continue
		_follow = 0.14
		set_physics_process(true)
		var first := Vector3.INF
		var last := Vector3.INF
		var still_wet := false
		for j in steps + 1:
			var test := before.lerp(at, float(j) / steps)
			var height := test.y - centre.y
			test.y = centre.y
			if height < -0.052 or height > 0.035 or not spill.wet_at(test):
				continue
			if spill.surface_bounds.has_area() and not spill.surface_bounds.has_point(Vector2(test.x, test.z)):
				continue
			if height > 0.008 + minf(spill.millimetres(test) * 0.001, 0.027):
				continue
			if not first.is_finite():
				first = test
			last = test
			still_wet = j == steps
		if not first.is_finite():
			continue
		var entering := touch.wet != spill.get_instance_id()
		touch.wet = spill.get_instance_id() if still_wet else 0
		var strength := clampf(0.28 + maxf(down, speed) * 0.36 + radius * 1.55, 0.25, 1.0)
		strength *= clampf(0.69 + spill.millimetres(last) * 0.11, 0.70, 1.0)
		var hand := source as XRController3D
		if hand:
			hand.set_meta("wet_until_ms", Time.get_ticks_msec() + Water.DAMP_MS)
		elif source is Carried:
			source.mark_wet(last)
		# Matter already played the impact and threw up a crown when a
		# solid struck the floor. A swipe can start without such a knock.
		var ring := spill._wave
		var landing := ring.w > 0.0 and ring.z < 0.16 and Vector2(first.x - ring.x, first.z - ring.y).length_squared() < 0.0256
		if entering and (hand or not landing) and maxf(down, speed) > 0.19 and _now - touch.last_hit > 0.28:
			touch.last_hit = _now
			if not landing:
				spill.disturb(first, strength, cup)
			var cue := "puddle_splash_1" if strength < .52 else ("puddle_splash_2" if strength < .83 else "puddle_splash_3")
			play_hit(cue, first, -10.0 + strength * 5.0, 1.16 - strength * 0.24)
			if hand:
				Haptics.pulse(hand, 0.14 + strength * 0.26, 0.042, 152.0)
		if speed >= 0.06 and first.distance_squared_to(last) > 0.000004:
			spill.stroke(id, first, last, radius, strength)
			if speed > 0.26 and _now - touch.last_flick > 0.072:
				touch.last_flick = _now
				splash(spill, last, strength, lateral.normalized(), cup)
			var volume := minf(1.0, speed * 0.92) * strength
			if volume > _target:
				_target = volume
				_wash_at = last
		return
	touch.wet = 0
