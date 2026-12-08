# Tactile waveforms for the controllers' voice-coil motors (Quest 3 TruTouch and PC VR).
#
# OpenXR lets each pulse ask for a frequency as well as a strength. Low frequencies (60 to 95 Hz) feel heavy
# and woody, like a drawer meeting its stop or a coil spring ringing; high ones (220 to 300 Hz) feel crisp
# and small, like a switch's detent or a ratchet tooth. Sequencing a few short steps at the 72 Hz physics
# tick lets a spring-loaded television knob wind up with rising tension, snap past its catch, and ring for a
# moment in your fingers.
#
# It costs nothing while nothing is buzzing: one small node runs on the physics step only while a multi-step
# waveform is playing, then switches itself off again.
class_name Haptics
extends Node

# Each step of a waveform is [frequency_hz, strength_0_to_1, seconds].
const SPRING_SNAP := [
	[275.0, 1.00, 0.015],   # the catch gives way: sharp metal click
	[92.0,  0.58, 0.015],   # the torsion spring rebounds...
	[96.0,  0.20, 0.014],   # ...dips...
	[90.0,  0.34, 0.015],   # ...rings back...
	[88.0,  0.14, 0.015],   # ...and settles
	[85.0,  0.05, 0.015],
]

static var recording := false          # tests switch this on to inspect the pulses sent
static var recorded: Array[Dictionary] = []
static var _runner: Haptics
static var _rub_until := {}            # hand -> engine msec when the next glide grain may fire

var _queues := {}                      # XRController3D -> Array of [freq, strength, seconds_left]


static func clear_recorded() -> void:
	recorded.clear()


# One pulse right now. Everything tactile goes through here so tests can watch it and frequencies are never dropped.
static func pulse(c: XRController3D, strength: float, seconds: float, frequency := 170.0) -> void:
	if c == null:
		return
	var amp := clampf(strength, 0.0, 1.0)
	if amp <= 0.001 or seconds <= 0.0:
		return
	if recording:
		recorded.append({"hand": c, "frequency": frequency, "strength": amp, "seconds": seconds})
	c.trigger_haptic_pulse("haptic", maxf(frequency, 0.0), amp, seconds, 0.0)


# A small, crisp detent: reaching something, a volume tick, a ratchet tooth.
static func tick(c: XRController3D, strength := 0.22, frequency := 255.0) -> void:
	pulse(c, strength, 0.014, frequency)


# A button or switch clicking home: a bright snap followed by a brief mechanical body settle.
static func clack(c: XRController3D, strength := 0.65) -> void:
	var s := clampf(strength, 0.1, 1.0)
	play(c, [
		[245.0, s, 0.015],
		[110.0, s * 0.42, 0.016],
	])


# A woody or heavy stop: a drawer reaching the end of its runners, a locked door, a bumped table.
static func thud(c: XRController3D, strength := 0.7) -> void:
	var s := clampf(strength, 0.1, 1.0)
	play(c, [
		[72.0, s, 0.020],
		[58.0, s * 0.48, 0.024],
		[52.0, s * 0.16, 0.020],
	])


# Winding a spring-loaded knob toward its catch: `step` climbs from 1 to 4 as tension builds.
static func spring_strain(c: XRController3D, step: int, of_steps := 4) -> void:
	var share := clampf(float(step) / maxf(float(of_steps), 1.0), 0.0, 1.0)
	pulse(c, lerpf(0.08, 0.30, share), 0.014, lerpf(78.0, 190.0, share))


# The spring-loaded knob's catch giving way, with the coil spring ringing after it.
static func spring_snap(c: XRController3D) -> void:
	play(c, SPRING_SNAP)


# Letting go of a strained spring-loaded knob before it clicks over: it snaps back to rest.
static func spring_back(c: XRController3D, share: float) -> void:
	var s := clampf(share, 0.15, 1.0)
	play(c, [
		[135.0, 0.38 * s, 0.015],
		[88.0,  0.18 * s, 0.016],
	])


# Continuous soft surface grain while sliding a drawer or swinging a stiff hinge in the hand.
static func rub(c: XRController3D, speed: float, full_speed := 1.0, strength := 0.14, frequency := 105.0) -> void:
	if c == null or speed < full_speed * 0.12:
		return
	var now := Time.get_ticks_msec()
	if now < _rub_until.get(c, 0):
		return
	var share := clampf(speed / maxf(full_speed, 0.01), 0.0, 1.0)
	_rub_until[c] = now + int(lerpf(55.0, 24.0, share))
	pulse(c, strength * share, 0.014, lerpf(frequency * 0.85, frequency * 1.25, share))


# Plays a multi-step waveform [[freq, strength, seconds], ...] on `c`, replacing any unfinished one on that hand.
static func play(c: XRController3D, steps: Array) -> void:
	if c == null or steps.is_empty():
		return
	var first: Array = steps[0]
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
		Haptics.pulse(c, float(next[1]), float(next[2]), float(next[0]))
		if steps.is_empty():
			_queues.erase(c)
		else:
			q.wait = float(next[2])
	if _queues.is_empty():
		set_physics_process(false)
