# One per stream. Litres in a physics tick are a dose, not a flow rate.
# A falling drop, on the other hand, arrives all at once.
extends RefCounted

const DRIBBLE := 0.012   # litres per second
var point := Vector3.INF
var speed := 0.0
var rate := 0.0
var strength := 0.0
var lift := 0.0
var scatter := 0.48
var pitch := 1.0
var gain_db := 0.0
var depth_mm := 0.0
var cue := ""
var _credit := 0.0
var _ring_in := 0.0
var _dose := 0.0
var _next_drop := 0.0
var _onset := true


func reset() -> void:
	point = Vector3.INF
	speed = 0.0
	rate = 0.0
	cue = ""
	_credit = 0.0
	_ring_in = 0.0
	_dose = 0.0
	_next_drop = 0.0
	_onset = true


func measure(start: Vector3, hit: Dictionary, litres_per_second: float, direction := Vector3.DOWN, entry_speed := 0.0) -> void:
	point = hit.position
	rate = litres_per_second
	depth_mm = 0.0
	# Only motion into the surface drives the crown. A hose already
	# brings the velocity at the end of its arc to the last short fall.
	var height := maxf(start.y - point.y, 0.0)
	speed = sqrt(entry_speed * entry_speed + 19.62 * height) * maxf(0.0, -direction.dot(hit.normal))
	# A litre of water weighs about a kilogram. Compress the arriving
	# watts so even a pressure jet fits the spray budget and sound mix.
	var watts := 0.5 * rate * speed * speed
	strength = sqrt(watts / (watts + 2.0))
	var fullness := sqrt(rate / (rate + 0.35))
	lift = minf(2.35, speed * (0.16 + 0.25 * fullness))
	scatter = 0.10 + 0.72 * strength
	pitch = 0.86 + 0.36 * speed / (speed + 2.0) - 0.18 * fullness * fullness
	gain_db = linear_to_db(maxf(0.001, 1.42 * strength * (0.65 + 0.6 * fullness)))


func drip_cue() -> String:
	if depth_mm >= 1.2:
		return "drip_pool"
	if cue == "water_stone":
		return "drip_stone"
	if cue == "water_wood":
		return "rain_drip"
	return ""


func present(wakes: Node, spill: Node3D, litres: float, dt: float, audible: bool, trim_db: float) -> void:
	# dt = 0 for an isolated spill. Continuous jets earn fractional
	# beads across ticks, so changing the physics rate doesn't add spray.
	var burst := dt == 0.0
	var drop := litres < 0.012 if burst else rate < DRIBBLE
	var count: int
	if burst:
		count = ceili(32.0 * strength * sqrt(litres / (litres + 0.045)))
	elif drop:
		# Wait for a drop's worth, then start the ring, bead and sound
		# together. The floor has already received every fraction.
		_dose += litres
		_next_drop -= dt
		if _dose < 0.00065 or _next_drop > 0.0:
			return
		_dose = 0.0
		_next_drop = 0.115
		count = 1
	else:
		_credit += dt * strength * (22.0 + 106.0 * rate / (rate + 0.32))
		count = floori(_credit)
		_credit -= count
		_ring_in -= dt
		_next_drop -= dt
		if _onset:
			_dose += litres
	if strength > 0.0 and (burst or drop or _ring_in <= 0.0) and spill is Water.Puddle:   # a roof keeps none to ripple
		spill.disturb(point, strength, null, false)
		_ring_in = 0.26 - 0.15 * strength
	if count > 0 and lift > 0.08:
		wakes.splash(spill, point, strength, Vector2.ZERO, null, count, lift)
	if not audible or speed < 0.15:
		return
	if drop:
		var take := drip_cue()
		if not take.is_empty():
			var level := linear_to_db((0.12 + 0.88 * speed / (speed + 2.5)) * sqrt(rate / (rate + 0.008)))
			wakes.play_hit(take, point, level - 6.0 + trim_db, pitch)
	elif burst or (_onset and _dose >= 0.042):
		# Give a sustained pour a single attack once enough has landed.
		_onset = false
		_dose = 0.0
		if burst or strength > 0.32:
			var take := "puddle_splash_1" if strength < 0.52 else ("puddle_splash_2" if strength < 0.83 else "puddle_splash_3")
			wakes.play_hit(take, point, gain_db + trim_db - (9.0 if burst else 14.0), pitch)
