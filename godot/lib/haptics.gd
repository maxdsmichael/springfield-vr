# Tactile waveforms for the controllers' voice-coil motors (Quest 3 TruTouch and PC VR).
#
# Quest 3 Touch Plus VCMs deliver peak physical force around 145..185 Hz (with warm bass body at 110..135 Hz
# and crisp detent snap at 185..210 Hz), and need >= 30..65 ms per pulse so the coil mass reaches full stroke
# before the next step. Brief silence steps (strength = 0) prevent a follow-up pulse from cancelling the peak
# excursion of the snap ahead of it, so a spring-loaded TV knob genuinely snaps hard and rings in your fingers.
class_name Haptics
extends Node

# Each step of a waveform is [frequency_hz, strength_0_to_1, seconds]. A 0-strength step is a clean gap
# during which the previous pulse finishes ringing without being overwritten mid-stroke.
const SPRING_SNAP := [
	[165.0, 0.98, 0.052],   # main catch breakaway at peak VCM resonance: heavy, sharp mechanical snap
	[0.0,   0.00, 0.022],   # let the coil complete full excursion without cancellation
	[124.0, 0.66, 0.036],   # first torsion-spring rebound
	[0.0,   0.00, 0.018],
	[114.0, 0.34, 0.030],   # second spring ringdown
]

static var recording := false          # tests switch this on to inspect the pulses sent
static var recorded: Array[Dictionary] = []
static var _runner: Haptics
static var _rub_until := {}            # hand -> engine msec when the next glide grain may fire

var _queues := {}                      # XRController3D -> {"wait": float, "steps": Array}


static func clear_recorded() -> void:
	recorded.clear()


# One pulse right now. Everything tactile goes through here so tests can watch it and frequencies are never dropped.
static func pulse(c: XRController3D, strength: float, seconds: float, frequency := 165.0) -> void:
	if c == null:
		return
	var amp := clampf(strength, 0.0, 1.0)
	if amp <= 0.001 or seconds <= 0.0:
		return
	if recording:
		recorded.append({"hand": c, "frequency": frequency, "strength": amp, "seconds": seconds})
	c.trigger_haptic_pulse("haptic", maxf(frequency, 0.0), amp, seconds, 0.0)


# A crisp detent tick: reaching something, a volume tick, a ratchet tooth.
static func tick(c: XRController3D, strength := 0.36, frequency := 195.0) -> void:
	pulse(c, strength, 0.024, frequency)


# A light tactile tap: button press, atomizer pump, marble load, tissue pull.
static func tap(c: XRController3D, strength := 0.45) -> void:
	pulse(c, strength, 0.030, 182.0)


# A sharp solid mechanical kick: revolver recoil, baseball bat crack, slingshot release.
static func hard_stop(c: XRController3D, strength := 0.90) -> void:
	thud(c, strength)


# A button or latch clicking home: a sharp snap followed after a clean gap by a mechanical body settle.
static func clack(c: XRController3D, strength := 0.78) -> void:
	var s := clampf(strength, 0.12, 1.0)
	play(c, [
		[182.0, s, 0.036],
		[0.0,   0.0, 0.014],
		[122.0, s * 0.52, 0.028],
	])


# A woody or heavy stop: a drawer reaching its stop, a tape measure tang chunking home, a bumped table.
static func thud(c: XRController3D, strength := 0.85) -> void:
	var s := clampf(strength, 0.15, 1.0)
	play(c, [
		[142.0, s, 0.056],
		[0.0,   0.0, 0.016],
		[108.0, s * 0.58, 0.038],
	])


# Short sharp impact thump (ignition whoosh, bottle pop, recoil).
static func thump(c: XRController3D, strength := 0.82) -> void:
	var s := clampf(strength, 0.15, 1.0)
	pulse(c, s, 0.048, 150.0)


# Winding a spring-loaded knob toward its catch: `step` climbs from 1 to 4 as leaf-spring tension builds.
static func spring_strain(c: XRController3D, step: int, of_steps := 4) -> void:
	var share := clampf(float(step) / maxf(float(of_steps), 1.0), 0.0, 1.0)
	pulse(c, lerpf(0.28, 0.74, share), 0.026, lerpf(128.0, 178.0, share))


# The spring-loaded knob's catch giving way, with the coil spring ringing after it.
static func spring_snap(c: XRController3D) -> void:
	play(c, SPRING_SNAP)


# Letting go of a strained spring-loaded knob before it clicks over: it snaps back to rest.
static func spring_back(c: XRController3D, share: float) -> void:
	var s := clampf(share, 0.25, 1.0)
	play(c, [
		[156.0, 0.72 * s, 0.038],
		[0.0,   0.0, 0.014],
		[116.0, 0.36 * s, 0.026],
	])


# Continuous tactile grain while sliding a drawer, retracting steel tape, or swinging a heavy hinge.
static func rub(c: XRController3D, speed: float, full_speed := 1.0, strength := 0.28, frequency := 145.0) -> void:
	if c == null or speed < full_speed * 0.10:
		return
	var now := Time.get_ticks_msec()
	if now < _rub_until.get(c, 0):
		return
	var share := clampf(speed / maxf(full_speed, 0.01), 0.0, 1.0)
	_rub_until[c] = now + int(lerpf(58.0, 30.0, share))
	pulse(c, clampf(strength * lerpf(0.35, 1.0, share), 0.06, 0.95), 0.026, lerpf(frequency * 0.88, frequency * 1.22, share))


# Plays a multi-step waveform [[freq, strength, seconds], ...] on `c`, replacing any unfinished one on that hand.
static func play(c: XRController3D, steps: Array) -> void:
	if c == null or steps.is_empty():
		return
	var first: Array = steps[0]
	if float(first[1]) > 0.001:
		pulse(c, float(first[1]), float(first[2]), float(first[0]))
	if steps.size() == 1:
		return
	var host := _ensure_runner(c)
	if host == null:
		return
	var rest := []
	for i in range(1, steps.size()):
		var st: Array = steps[i]
		rest.append([float(st[0]), float(st[1]), float(st[2])])
	host._queues[c] = {"wait": float(first[2]), "steps": rest}
	host.set_physics_process(true)


static func _ensure_runner(near: Node) -> Haptics:
	if is_instance_valid(_runner) and _runner.is_inside_tree():
		return _runner
	var tree := near.get_tree() if near and near.is_inside_tree() else (Engine.get_main_loop() as SceneTree)
	if tree == null or tree.current_scene == null:
		return null
	_runner = Haptics.new()
	_runner.name = "Haptics"
	tree.current_scene.add_child(_runner)
	return _runner


func _physics_process(dt: float) -> void:
	if _queues.is_empty():
		set_physics_process(false)
		return
	for c in _queues.keys():
		if not is_instance_valid(c):
			_queues.erase(c)
			continue
		var q: Dictionary = _queues[c]
		q.wait -= dt
		if q.wait > 0.0:
			continue
		var steps: Array = q.steps
		if steps.is_empty():
			_queues.erase(c)
			continue
		var next: Array = steps.pop_front()
		if float(next[1]) > 0.001:
			Haptics.pulse(c, float(next[1]), float(next[2]), float(next[0]))
		if steps.is_empty():
			_queues.erase(c)
		else:
			q.wait = float(next[2])
	if _queues.is_empty():
		set_physics_process(false)
