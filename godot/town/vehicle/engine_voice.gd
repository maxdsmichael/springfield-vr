# The voice of an old V8 with a three-speed automatic. A car makes one, tells it what the driver does, and hears it.
#
#   var voice := EngineVoice.new()           # const EngineVoice := preload("res://town/vehicle/engine_voice.gd")
#   prop.add_child(voice)
#   voice.setup()                            # at load. Missing recordings: it is silent, and still knows its speed
#   voice.start()                            # the key reaches ON. `running` is true from the moment the engine fires
#   voice.step(speed, gas, lever, dt)        # once a physics step while `awake`: metres a second, 0 to 1, R P or D
#   voice.stop()                             # the key reaches OFF
#   voice.shut = 1.0                         # you sit in it with all shut. 0: outside, or a window is open
#
# `rpm` is the engine's speed and `load` how hard it works: for a needle, or a body that shakes.
#
# Why it is not one loop, played faster. An exhaust pipe rings at its own pitch, whatever the engine does. Speed up a
# recording by a third, and its pipe gets shorter by a third too: you hear a knob, not a car. So there is a loop for
# each tenth of speed, and none is played more than about 7 % off its own. Two rows of them come from the tailpipe, a foot
# that hardly touches the gas and an open throttle, and one row from the engine itself. All begin at the same place of the
# crank, and one that takes over starts where the other one is. So they add up, and do not work against each other. After
# a second or three a loop also takes over from itself, at another of its cycles: a steady engine never comes round again.
#
# What the engine does in one go stays in one piece: the throttle torn open, and the fall back to idle. While such a
# piece plays, the engine has the speed that it had in the recording. The files and the tables below come from
# tools/sounds/recordings/engine.py.
extends Node3D

enum {R = -1, P = 0, D = 1}              # the lever. N is as P
const NONE := AudioStreamPlaybackPolyphonic.INVALID_ID

# ---------- the recordings ----------

# Turns a minute of each loop. ALIKE: how alike it is to the next one, 1 the same, 0 as two strangers. SELF: the same for
# two places of its own. Two that are alike get louder together, so they are turned down a little where they cross.
# LEVEL: how loud it is in the file, dB. Between two of them the voice gets louder with the speed, not in steps.
const COAST := [690, 738, 830, 910, 1000, 1110, 1245, 1355, 1480, 1610, 1780, 1995, 2140, 2350]
const COAST_ALIKE := [.55, .42, .64, .61, .2, .7, .27, .62, .16, .43, .43, .7, .66, .0]
const COAST_SELF := [.87, .93, .68, .57, .52, .7, .71, .87, .79, .47, .44, .83, .66, .7]
const COAST_LEVEL := [-28.4, -28.9, -29.2, -29.1, -28.6, -27.8, -26.6, -25.6, -24.4, -23.4, -22.1, -20.8, -20.1, -19.4]
const GAS := [910, 1000, 1110, 1245, 1355, 1480, 1610, 1780, 1960, 2140, 2340]
const GAS_ALIKE := [.3, .17, .44, .28, .44, .19, .44, .52, .64, .68, .0]
const GAS_SELF := [.58, .4, .55, .5, .55, .5, .54, .43, .67, .62, .87]
const GAS_LEVEL := [-18.6, -18.0, -17.3, -16.6, -16.0, -15.5, -14.9, -14.3, -13.6, -13.1, -12.5]
const MOTOR_ALIKE := [.0, .0, .27, .08, .01, .25, .02, .07, .03, .0, .0, .1, .29, .0]
const MOTOR_SELF := [.29, .36, .23, .16, .16, .17, .17, .25, .04, .16, .09, .29, .36, .52]
const MOTOR_LEVEL := [-34.5, -34.2, -33.5, -33.0, -32.5, -31.9, -31.2, -30.8, -30.3, -29.8, -29.2, -28.6, -28.2, -27.7]
const ROWS_ALIKE := .6                   # the one row and the other, at the same speed
const SPARE := 64                        # samples behind each loop's end, the same as its first ones. See `Row`
const CROSS := .012                      # so far past the middle between two loops the next one takes over,
const TAKES_OVER := .07                  # seconds
const STAYS := [1.0, 3.0]                # seconds: after so long a loop goes on at another of its cycles

# The whole pieces: at which second each cycle of the engine begins. A cycle is two turns.
const RISES := [
	[0.0, .1355, .2646, .3798, .4885, .5903, .6746, .7447, .8101, .8726, .9333, .9924, 1.0502, 1.1071, 1.1634, 1.2188,
		1.2733, 1.3271, 1.3796, 1.4311, 1.4824],
	[0.0, .1249, .2286, .3179, .3994, .4701, .5327, .593, .6507, .7062, .7601, .8132, .866, .9189, .9713],
	[0.0, .0817, .1587, .2307, .2972, .3591, .4175, .4737, .5282, .581, .6326, .6838, .7346, .7841],
]
const FALLS := [
	[0.0, .0515, .1035, .1557, .2077, .2622, .3175, .3738, .4322, .4926, .5545, .6212, .6908, .764, .8434, .9407, 1.048,
		1.1605, 1.279, 1.3993, 1.5215, 1.648, 1.7808, 1.9194, 2.0599],
	[0.0, .0536, .1074, .162, .2172, .273, .3298, .3879, .447, .5065, .5675, .6295, .693, .758, .8244, .8924, .9623,
		1.0338, 1.1067, 1.1812, 1.2577, 1.3359, 1.4172, 1.5014, 1.5885, 1.6797],
	[0.0, .0611, .1228, .1848, .2472, .3098, .3728, .4367, .5015, .5674, .6344, .7018, .7699, .8391, .9089, .9795,
		1.0521, 1.1268, 1.2037, 1.2829, 1.3646, 1.4497, 1.5391, 1.6356, 1.7372, 1.8442, 1.9545, 2.0676, 2.1939, 2.336,
		2.4848, 2.6339, 2.7803, 2.9238],
]
const OPENS := [3, 2, 0]                 # the cycle in which the throttle opens. Before it there is only idle

const START_FIRES := .818                # seconds into drive_start
const START_FADES := 3.46                # from here to its end it fades out by itself
const START_ENDS := 4.26
const START_CYCLE := 3.6640              # here one of its cycles begins, and after that it turns at
const START_RPM := 689.0
const START_LINE := [0.0, 0.0, .05, 170.0, .80, 190.0, .93, 1500.0, 1.15, 1250.0, 1.35, 1350.0, 2.0, 1050.0, 2.5, 780.0, 3.0, 700.0, 4.3, 689.0]
const STOP_FROM := .445                  # its last even stroke
const STOP_PITCH := .93                  # it was switched off a little above our idle

# ---------- the car ----------

const IDLE := 692.0
const IDLE_IN_GEAR := 645.0              # the gearbox drags on it
const TOP := 2430.0                      # the recording knows no more
# The gearbox slips, so the engine runs up before the car does. This is how far it is ahead of the wheels at the lower end of
# each gear, flat out. Up to the next shift that melts away. So it climbs all the way, and never stands at one speed.
const AHEAD := [1280.0, 220.0, 190.0]
const TOP_SPEED := 12.0                  # metres a second
const RATIOS := [330.0, 190.0, 120.0]    # turns a minute for each metre a second. Lower than a real car's: ours are slow
const UP := [[3.4, 6.6], [6.4, 10.6]]    # metres a second where it shifts up: with little gas, and flat out
const DOWN := [[2.0, 4.6], [4.4, 8.2]]   # and back down
const SHIFT := .38                       # seconds
const HOLD := .9                         # seconds: it stays in a gear at least so long

const LOUD := -5.0                       # dB: how the recordings stand among the town's other sounds
const NEAR := 5.0                        # metres: as loud as that here. Half as loud at twice as far
const CLEAR := 25.0                      # metres: farther off the air takes the hiss
const LEAD_IN := .05                     # seconds: a piece takes over from the loops
const LEAD_OUT := .16                    # and gives back to them,
const START_OUT := .6                    # and so does the starter's recording, which fades out by itself
const LET_GO := .07                      # one piece takes over from another: the foot comes off the gas

var awake := false                       # it makes a sound, or is about to: only then `step` does anything
var running := false                     # the engine has fired
var rpm := 0.0
var load := 0.0                          # 0 the throttle is shut, 1 it is wide open and the engine works
var gear := 1
var shut := 0.0: set = _set_shut
var volume := 0.0                        # dB, all of it
var tail := Vector3(-.45, .30, 2.45)     # where the tailpipe ends, and the engine is
var nose := Vector3(0, .70, -1.75)

var _clock := AudioStreamPlayer.new()    # plays along unheard. It alone knows how far the loops are
var _bus := &""
var _dull: AudioEffectLowPassFilter
var _coast: Row
var _gas: Row
var _mech: Row
var _pieces: Array[Piece] = []           # rises, then falls
var _pairs := []                         # two voices for a piece, and two for the one before it
var _voices: Array[Voice] = []           # every one there is
var _starter: AudioStreamPlayer3D        # the starter and the first shots
var _one: Piece                          # the one that leads
var _last: Piece                         # the one before it, on its way out
var _lead := 0.0                         # 0 the loops, 1 the piece
var _back := LEAD_OUT                    # seconds: how fast the loops come back
var _since := 0                          # the beat at which the piece began
var _beat := 0                           # goes up each time that sound was mixed,
var _heard := 0.0                        # which moves the clock on from here
var _starting := -1.0                    # seconds since the key, -1 when the loops run
var _throttle := 0.0
var _shifting := 0.0                     # seconds left of a shift
var _held := 0.0                         # seconds in this gear
var _from := 0                           # the gear before
var _life := 0.0                         # seconds, for the breathing of the idle
var _turn := 0                           # which rise comes next
var _off_at := 0
var _alone := false                      # one voice looks for the walls, for all of them
var _pipe_loud := 1.0                    # factors: what of it reaches your ear
var _motor_loud := 1.0


# One sound that can grow and fade without a click. Godot moves the loudness of a player in a smooth line, and that of a
# voice inside a polyphonic player in one step. But only such a voice begins exactly with the next block of sound, and in
# step with the engine. So each voice has a player to itself: the voice keeps time, and the player gets louder.
class Voice:
	var player: AudioStreamPlayer3D
	var out: AudioStreamPlaybackPolyphonic
	var loop := 0
	var _id := NONE

	func play(stream: AudioStream, from: float, pitch: float) -> void:
		end()
		if out and stream:
			_id = out.play_stream(stream, from, 0.0, pitch)

	func loud(gain: float, pitch: float) -> void:
		if out == null:
			return
		player.volume_db = linear_to_db(maxf(gain, .0001))
		if _id != NONE and out.is_stream_playing(_id):
			out.set_stream_pitch_scale(_id, pitch)

	func end() -> void:
		if out and _id != NONE:
			out.stop_stream(_id)
		_id = NONE
		player.volume_db = -80.0


# One row of loops. One of them plays. When the engine leaves its share of the speeds, the nearest one takes over within
# a moment, in step with it. So a steady engine is never two loops at once.
class Row:
	var own := PackedFloat32Array()
	var alike := PackedFloat32Array()
	var alone := PackedFloat32Array()    # alike to itself
	var level := PackedFloat32Array()
	var loops: Array[AudioStream] = []
	var cycles := PackedInt32Array()
	var _here: Voice
	var _other: Voice                    # the one that it takes over from
	var _sings := false
	var _fade := 1.0
	var _since := 0                      # the beat at which it began
	var _stays := 0.0                    # seconds until it goes on at another cycle

	func _init(speeds: Array, likeness: Array, itself: Array, levels: Array, start: String, one: Voice, two: Voice) -> void:
		own = PackedFloat32Array(speeds)
		alike = PackedFloat32Array(likeness)
		alone = PackedFloat32Array(itself)
		level = PackedFloat32Array(levels)
		_here = one
		_other = two
		for speed: int in speeds:
			var loop := Sounds.looping("%s_%d" % [start, speed]) as AudioStreamWAV
			if loop:                         # Godot reads one sample past the end: there it finds the right one, not a click
				loop.loop_end = roundi(loop.get_length() * loop.mix_rate) - SPARE
			loops.append(loop)
			cycles.append(roundi(loop.get_length() * speed / 120.0) if loop else 1)

	func hush() -> void:
		if _sings:
			_here.end()
			_other.end()
		_sings = false

	# `gain` is a factor, `phase` where in its cycle the engine is, 0 to 1. At a gain of 0 it stops. A row that may be
	# needed soon runs along unheard instead: to begin takes a moment, and there would be a hole.
	func sing(rpm: float, gain: float, phase: float, beat: int, dt: float) -> void:
		if gain <= 0.0:
			hush()
			return
		if not _sings:
			_sings = true
			_other.end()
			_begin(_here, _nearest(rpm, 0), rpm, phase, beat)
		elif _fade >= 1.0:
			_stays -= dt
			var next := _nearest(rpm, _here.loop)
			if next == _here.loop and _stays < 0.0 and gain > UNHEARD * 2.0 \
					or next != _here.loop and absf(log(rpm / sqrt(own[next] * own[_here.loop]))) > CROSS:
				var before := _here
				_here = _other
				_other = before
				_begin(_here, next, rpm, phase, beat)
		var line := _line(rpm)
		var b := 1.0
		if _fade < 1.0:
			if beat > _since:
				_fade = minf(_fade + dt / TAKES_OVER, 1.0)
			b = sin(_fade * PI / 2)
			if _other._id != NONE:
				var a := cos(_fade * PI / 2)
				var same := .2
				if _here.loop == _other.loop:
					same = alone[_here.loop]
				elif absi(_here.loop - _other.loop) == 1:
					same = alike[mini(_here.loop, _other.loop)]
				var less := 1.0 / sqrt(1.0 + same * a * b)
				b *= less
				if _fade < 1.0:
					_other.loud(a * less * gain * db_to_linear(line - level[_other.loop]), rpm / own[_other.loop])
				else:
					_other.end()
		_here.loud(b * gain * db_to_linear(line - level[_here.loop]), rpm / own[_here.loop])

	# How loud this row is at this speed, dB.
	func _line(rpm: float) -> float:
		var k := _here.loop
		if k > 0 and (rpm < own[k] or k == own.size() - 1):
			k -= 1
		return lerpf(level[k], level[k + 1], clampf(log(rpm / own[k]) / log(own[k + 1] / own[k]), -1.0, 2.0))

	func _nearest(rpm: float, from: int) -> int:
		while from < own.size() - 1 and rpm * rpm > own[from] * own[from + 1]:
			from += 1
		while from > 0 and rpm * rpm < own[from] * own[from - 1]:
			from -= 1
		return from

	func _begin(voice: Voice, which: int, rpm: float, phase: float, beat: int) -> void:
		_fade = 0.0
		_since = beat
		_stays = randf_range(STAYS[0], STAYS[1])
		voice.loop = which
		voice.play(loops[which], (phase + randi() % cycles[which]) * 120.0 / own[which], rpm / own[which])


# A rev-up or a fall, whole. It sounds from the pipe and from the engine.
class Piece:
	var marks: PackedFloat32Array
	var pipe: AudioStream
	var motor: AudioStream
	var at := 0.0                        # seconds into it
	var pair: Array                      # the voices that it has now

	func _init(name: String, times: Array) -> void:
		marks = PackedFloat32Array(times)
		pipe = Sounds.stream("drive_exhaust_" + name)
		motor = Sounds.stream("drive_motor_" + name)

	func cycle() -> int:
		return clampi(marks.bsearch(at, false) - 1, 0, marks.size() - 2)

	# How fast the engine was at that moment. The marks are a cycle apart, so between two middles it is a straight line.
	func speed() -> float:
		var c := cycle()
		var here := marks[c + 1] - marks[c]
		var t := (at - marks[c]) / here - .5
		var other := clampi(c + (1 if t > 0 else -1), 0, marks.size() - 2)
		return lerpf(120.0 / here, 120.0 / (marks[other + 1] - marks[other]), absf(t))

	func phase() -> float:
		var c := cycle()
		return clampf((at - marks[c]) / (marks[c + 1] - marks[c]), 0.0, 1.0)

	# From this cycle on, as far into it as the engine is now.
	func begin(c: int, how_far: float) -> void:
		at = lerpf(marks[c], marks[c + 1], how_far)

	func play(voices: Array) -> void:
		pair = voices
		(pair[0] as Voice).play(pipe, at, 1.0)
		(pair[1] as Voice).play(motor, at, 1.0)

	func loud(from_pipe: float, from_motor: float, pitch: float) -> void:
		(pair[0] as Voice).loud(from_pipe, pitch)
		(pair[1] as Voice).loud(from_motor, pitch)

	func end() -> void:
		(pair[0] as Voice).end()
		(pair[1] as Voice).end()


# ---------- for the car ----------

# At load. It makes everything it will ever need: its players, a clock and a bus.
func setup(tail_end := tail, engine := nose) -> void:
	tail = tail_end
	nose = engine
	_bus = StringName("Engine %d" % get_instance_id())
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, _bus)
	_dull = AudioEffectLowPassFilter.new()
	_dull.db = AudioEffectFilter.FILTER_6DB
	AudioServer.add_bus_effect(i, _dull)
	_clock.name = "engine clock"
	_clock.volume_db = -80.0
	add_child(_clock)
	_coast = Row.new(COAST, COAST_ALIKE, COAST_SELF, COAST_LEVEL, "drive_exhaust", _voice(tail), _voice(tail))
	_gas = Row.new(GAS, GAS_ALIKE, GAS_SELF, GAS_LEVEL, "drive_exhaust_gas", _voice(tail), _voice(tail))
	_mech = Row.new(COAST, MOTOR_ALIKE, MOTOR_SELF, MOTOR_LEVEL, "drive_motor", _voice(nose), _voice(nose))
	for k in RISES.size():
		_pieces.append(Piece.new("rise_%d" % (k + 1), RISES[k]))
	for k in FALLS.size():
		_pieces.append(Piece.new("fall_%d" % (k + 1), FALLS[k]))
	_pairs = [[_voice(tail), _voice(nose)], [_voice(tail), _voice(nose)]]
	_starter = AudioStreamPlayer3D.new()
	_starter.unit_size = NEAR
	_starter.max_db = 0.0
	_starter.attenuation_filter_db = 0.0     # else Godot takes its hiss, and that comes back all at once with the loops
	_starter.position = nose
	_starter.bus = _bus
	add_child(_starter)
	_set_shut(shut)
	_follow_walls.call_deferred()            # after the wall sound has seen them. Is the house still loading, _listen does it


func _voice(at: Vector3) -> Voice:
	var many := AudioStreamPolyphonic.new()
	many.polyphony = 4
	var v := Voice.new()
	v.player = AudioStreamPlayer3D.new()
	v.player.stream = many
	# How far away you are is reckoned here, for all voices alike. Godot has a loudest level for each player, and with that
	# one voice could not make room for the other, near the pipe.
	v.player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	v.player.attenuation_filter_db = 0.0
	v.player.max_db = 6.0
	v.player.volume_db = -80.0
	v.player.position = at
	v.player.bus = _bus
	add_child(v.player)
	_voices.append(v)
	return v


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _bus != &"":
		var i := AudioServer.get_bus_index(_bus)
		if i > 0:
			AudioServer.remove_bus(i)


# The key reaches ON. `from`: so many seconds into the recording.
func start(from := 0.0) -> void:
	_wake()
	running = false
	_starting = from
	gear = 1
	_throttle = 0.0
	var take := Sounds.decoded(Sounds.stream("drive_start"))
	if take and is_inside_tree():
		_starter.stream = take
		_starter.volume_db = LOUD - 8.0 * shut + volume
		_starter.play(from)


# It runs already, as the car comes to you. No starter.
func run_on() -> void:
	_wake()
	running = true
	_starting = -1.0
	rpm = IDLE
	_tick(0.0)


# The key reaches OFF. The last strokes are a recording of their own.
func stop(from := STOP_FROM) -> void:
	if not awake:
		return
	var fired := running
	_quiet()
	awake = false
	running = false
	rpm = 0.0
	load = 0.0
	var take := Sounds.decoded(Sounds.stream("drive_stop"))
	var voice: Voice = _pairs[0][1] if _pairs else null
	if fired and take and voice and voice.out:       # a voice that waits: it begins in the block in which the loops end
		voice.play(take, from, STOP_PITCH)
		voice.loud(_motor_loud, STOP_PITCH)
		_off_at += 1
		get_tree().create_timer(take.get_length() / STOP_PITCH).timeout.connect(_sleep.bind(_off_at))
	else:
		_sleep(_off_at)


# At once and without a sound: the car goes home, or the town ends.
func silence() -> void:
	_quiet()
	awake = false
	running = false
	rpm = 0.0
	load = 0.0
	_sleep(_off_at)


# ---------- what the engine does ----------

func step(speed: float, gas: float, lever: int, dt: float) -> void:
	if not awake:
		return
	if _starting >= 0.0:
		_start_step(gas, dt)
		if _starting >= 0.0:
			return
	_life += dt
	var phase := _phase()
	# The foot moves the throttle: soon open, sooner shut.
	_throttle = move_toward(_throttle, clampf(gas, 0.0, 1.0), dt * (7.0 if gas > _throttle else 14.0))
	var want := _wanted(absf(speed), lever, dt)
	var free := lever == P
	if _one:
		_follow(want, free, dt)
	else:
		_run(want, free, dt)
	_work(want, free, dt)
	_choose(want, free, phase)
	_sound(phase, dt)


# The speed it would settle at.
func _wanted(speed: float, lever: int, dt: float) -> float:
	# It breathes: two slow waves that never fall together again, and a weak one of a single cylinder.
	var breath := (1.0 - _throttle) * (4.5 * sin(_life * 1.31) + 3.5 * sin(_life * 3.77) + 2.0 * sin(_life * 9.1))
	if lever == P:
		gear = 1
		return IDLE + breath + (TOP - IDLE) * pow(_throttle, .8)
	_held += dt
	_shifting = maxf(_shifting - dt, 0.0)
	if lever == R:
		gear = 1
	elif _shifting == 0.0 and _held > HOLD:
		if gear < 3 and speed > lerpf(UP[gear - 1][0], UP[gear - 1][1], _throttle):
			_shift(gear + 1)
		elif gear > 1 and speed < lerpf(DOWN[gear - 2][0], DOWN[gear - 2][1], smoothstep(.5, 1.0, _throttle)):
			_shift(gear - 1)
	if speed < 1.0 and gear > 1:
		gear = 1
	var driven := _driven(gear, speed)
	if _shifting > 0.0:                      # one clutch takes over from the other
		driven = lerpf(driven, _driven(_from, speed), smoothstep(.15, 1.0, _shifting / SHIFT))
	return minf(pow(pow(driven, 6.0) + pow(IDLE_IN_GEAR + breath, 6.0), 1.0 / 6.0), TOP)


# How fast the wheels and the foot want the engine to turn in this gear.
func _driven(g: int, speed: float) -> float:
	var low := 0.0 if g == 1 else lerpf(UP[g - 2][0], UP[g - 2][1], _throttle)
	var high := TOP_SPEED if g == 3 else lerpf(UP[g - 1][0], UP[g - 1][1], _throttle)
	var left := 1.0 - clampf((speed - low) / (high - low), 0.0, 1.0)
	return speed * RATIOS[g - 1] * (1.0 + .025 * _throttle) + AHEAD[g - 1] * sqrt(_throttle) * left


func _shift(to: int) -> void:
	_from = gear
	gear = to
	_shifting = SHIFT
	_held = 0.0


# The flywheel: it runs up quicker than it falls.
func _run(want: float, free: bool, dt: float) -> void:
	var by := want - rpm
	if by > 0.0:
		by = minf(by * 7.0, 500.0 + (2300.0 if free else 1900.0) * _throttle)
	elif free:
		by = maxf(by * 2.4, -820.0)
	else:
		by = maxf(by * 6.0, -1900.0)     # the gearbox pulls it down
	rpm = clampf(rpm + by * dt, 400.0, TOP + 40.0)


# How far the throttle works. Free of the wheels, it takes hardly any gas to stay at a speed, and all to get there.
func _work(want: float, free: bool, dt: float) -> void:
	var hard := _throttle
	if free:
		hard *= lerpf(.35, 1.0, clampf((want - rpm) / 350.0, 0.0, 1.0))
	elif _shifting > 0.0:
		hard *= 1.0 - .55 * sin(PI * _shifting / SHIFT)
	var soon := .045 if hard > load else .025
	if free and hard < load and _throttle > load * .8:       # it is as fast as it goes, and the foot is still down
		soon = .4
	load = lerpf(load, hard, 1.0 - exp(-dt / soon))


# ---------- the whole pieces ----------

# A piece leads: the engine has the speed that it had there.
func _follow(want: float, free: bool, dt: float) -> void:
	var pitch := lerpf(rpm / _one.speed(), 1.0, 1.0 - exp(-dt * 9.0))
	pitch = clampf(pitch, .93, 1.07)
	_one.at += dt * pitch
	rpm = _one.speed() * pitch
	var rising := _pieces.find(_one) < RISES.size()
	if rising and _throttle < .12:           # the foot comes off: from the one piece into the other
		var phase := _phase()
		_one.at = minf(_one.at, _one.marks[-1])
		if _last == null and not (free and _fall(phase)):
			_give_back()
	elif rising and (rpm > want or _one.at > _one.marks[-1] - LEAD_OUT) \
			or not rising and (_throttle > .2 or not free or _one.at > _one.marks[-1] - .35 or rpm < IDLE + 40.0):
		_give_back()


func _choose(want: float, free: bool, phase: float) -> void:
	if _one:
		return
	if _last:                                # one at a time: a voice is quiet before it takes the next piece
		if free and _throttle < .1:
			_back = minf(_back, LET_GO)
		return
	# In gear the car holds the engine back, and it never tears up as these did: there the loops climb.
	if free and _throttle > .55 and load > .4 and rpm < 1650.0 and want > rpm + 200.0:
		_rise(phase)
	elif free and _throttle < .1 and rpm > 1500.0:
		_fall(phase)


# It takes the piece whose throttle opens at the speed that the engine has now.
func _rise(phase: float) -> void:
	for n in RISES.size():
		var k := (_turn + n) % RISES.size()
		var piece := _pieces[k]
		var c: int = OPENS[k]
		var opens := 120.0 / (piece.marks[c + 1] - piece.marks[c])
		if absf(rpm / opens - 1.0) < .07:
			_turn = k + 1
			_begin(piece, c, phase)
			return


func _fall(phase: float) -> bool:
	var best: Piece = null
	var at := 0
	var off := .08
	for k in FALLS.size():
		var piece := _pieces[RISES.size() + (k + _turn) % FALLS.size()]
		for c in piece.marks.size() - 8:
			var by := absf(rpm * (piece.marks[c + 1] - piece.marks[c]) / 120.0 - 1.0)
			if by < off - .015:
				off = by
				at = c
				best = piece
	if best == null:
		return false
	_begin(best, at, phase)
	return true


func _begin(piece: Piece, c: int, phase: float) -> void:
	_last = _one
	_one = piece
	_lead = 0.0
	_since = _beat
	piece.begin(c, phase)
	piece.play(_pairs[1] if _last and _last.pair == _pairs[0] else _pairs[0])
	_set_clock(piece.pipe, 1.0, piece.at)


func _give_back() -> void:
	if _last:
		_last.end()
	var phase := _phase()
	_last = _one
	_one = null
	_back = LEAD_OUT
	_tick(phase)


# ---------- the sound ----------

func _sound(phase: float, dt: float) -> void:
	var mixed := _clock.get_playback_position()
	if mixed != _heard:
		_heard = mixed
		_beat += 1
	if _beat < 2:                            # the players have just begun, and do not run beside the clock yet
		return
	_listen()
	if _one:
		if _beat > _since:
			_lead = move_toward(_lead, 1.0, dt / (LET_GO if _last else LEAD_IN))
	else:
		_lead = move_toward(_lead, 0.0, dt / _back)
	var piece := sin(_lead * PI / 2)
	var loops := cos(_lead * PI / 2)
	if _one:
		_one.loud(piece * _pipe_loud, piece * _motor_loud, clampf(rpm / _one.speed(), .9, 1.1))
	if _last:
		var left := loops if _one else piece
		_last.at += dt
		if left < .002:
			_last.end()
			_last = null
		else:
			_last.loud(left * _pipe_loud, left * _motor_loud, clampf(rpm / _last.speed(), .9, 1.1))
			if _one:
				loops = 0.0                  # from piece to piece: the loops stay out of it
	if not _one:
		_clock.pitch_scale = rpm / CLOCK
	else:
		_clock.pitch_scale = clampf(rpm / _one.speed(), .9, 1.1)
	# Below the slowest loop with an open throttle there is only the other row, louder. The engine is past that in a moment.
	var open := smoothstep(.12, .8, load) * smoothstep(780.0, 940.0, rpm)
	var a := cos(open * PI / 2)
	var b := sin(open * PI / 2)
	var less := 1.0 / sqrt(1.0 + 2.0 * ROWS_ALIKE * a * b)
	# With a shut throttle the car pushes the engine: hardly any breath in the pipe. At idle it breathes by itself.
	var pushed := (1.0 - smoothstep(0.0, .12, load)) * smoothstep(760.0, 1100.0, rpm)
	var coast := db_to_linear(-1.5 * pushed + 4.0 * load)
	_coast.sing(rpm, maxf(_pipe_loud * loops * a * less * coast, UNHEARD), phase, _beat, dt)
	_gas.sing(rpm, maxf(_pipe_loud * loops * b * less * db_to_linear(-3.0 * (1.0 - load)), UNHEARD if rpm > 760.0 else 0.0), phase, _beat, dt)
	_mech.sing(rpm, maxf(_motor_loud * loops * db_to_linear(-1.5 * pushed + 3.0 * load), UNHEARD), phase, _beat, dt)


# The wall sound (lib/sound_walls.gd) looks for the room of each player that moves, and a car moves all of these at once. But
# they share a bus, and the walls hang on the bus. So the first voice looks, and the others follow it.
func _follow_walls() -> void:
	var first := _voices[0].player
	if not _alone and first.get_child_count() > 0:
		_alone = true
		for v in _voices:
			if v.player != first:
				for watch in v.player.get_children():
					watch.free()
		for watch in _starter.get_children():
			watch.free()
	if _alone:
		for v in _voices:
			if v.player.bus != first.bus:
				v.player.bus = first.bus


# How much of it reaches you from here.
func _listen() -> void:
	_follow_walls()
	var ear := get_viewport().get_camera_3d()
	var from := ear.global_position if ear else global_position
	var far := from.distance_to(to_global(tail))
	_pipe_loud = minf(NEAR / maxf(far, .1) * db_to_linear(LOUD - 4.0 * shut), 1.0) * db_to_linear(volume)
	_motor_loud = minf(NEAR / maxf(from.distance_to(to_global(nose)), .1) * db_to_linear(LOUD - 8.0 * shut), 1.0) * db_to_linear(volume)
	var clear := 20000.0 * pow(700.0 / 20000.0, shut) * minf(CLEAR / maxf(far, 1.0), 1.0)
	if absf(clear / _dull.cutoff_hz - 1.0) > .03:
		_dull.cutoff_hz = clear


const UNHEARD := .0001
const CLOCK := 1355.0                    # the loop that the clock plays


func _tick(phase: float) -> void:
	_set_clock(Sounds.looping("drive_exhaust_%d" % int(CLOCK)), maxf(rpm, 300.0) / CLOCK, phase * 120.0 / CLOCK)


func _set_clock(stream: AudioStream, pitch: float, from: float) -> void:
	if stream == null or not _clock.is_inside_tree():
		return
	_clock.stream = stream
	_clock.pitch_scale = pitch
	_clock.play(from)
	_heard = _clock.get_playback_position()


# Where in its cycle the engine is, 0 to 1, for a loop that starts with the next block of sound.
func _phase() -> float:
	if _starting >= 0.0:                     # that player began a little after the clock: ask it, not the clock
		return fposmod((_starter.get_playback_position() - START_CYCLE) * START_RPM / 120.0, 1.0)
	if not _clock.playing:
		return 0.0
	var at := _clock.get_playback_position()
	if _one:
		_one.at = clampf(at, 0.0, _one.marks[-1])
		return _one.phase()
	return fposmod(at * CLOCK / 120.0, 1.0)


# The starter, the first shots and the settling are one recording. The loops come in under its end.
func _start_step(gas: float, dt: float) -> void:
	_starting += dt
	for k in range(2, START_LINE.size(), 2):
		if _starting < START_LINE[k]:
			rpm = lerpf(START_LINE[k - 1], START_LINE[k + 1], inverse_lerp(START_LINE[k - 2], START_LINE[k], _starting))
			break
	running = _starting >= START_FIRES
	load = 0.0
	var early := gas > .15 and _starting > START_FIRES + .7      # gas already: the driver does not wait for the recording
	if _starting >= START_FADES or early:
		var phase := _phase()
		_starting = -1.0
		_life = 0.0
		_lead = 1.0
		_back = START_OUT
		_one = null
		_tick(phase)
		_beat = 2                            # the players have run beside each other since the key
		if early:
			_back = LEAD_OUT
			create_tween().tween_property(_starter, "volume_db", -80.0, .4)


func _wake() -> void:
	_off_at += 1
	_quiet()
	awake = true
	_lead = 0.0
	_beat = 0
	if _coast.loops[0] == null or not is_inside_tree():
		return
	for v in _voices:
		if not v.player.playing:
			v.player.play()
		v.out = v.player.get_stream_playback() as AudioStreamPlaybackPolyphonic


func _quiet() -> void:
	if _coast == null:
		return
	for v in _voices:
		v.end()
	for row: Row in [_coast, _gas, _mech]:
		row.hush()
	_one = null
	_last = null
	_starter.stop()
	_starting = -1.0
	_clock.stop()


# The last sound is over: the players rest too, and an engine that is off costs nothing.
func _sleep(turn: int) -> void:
	if awake or turn != _off_at:
		return
	_starter.stop()
	for v in _voices:
		v.player.stop()
		v.out = null


# In the shut car the fire wall and the glass take the hiss, and the boom of the pipe comes through the floor. The curve
# brings our idle to that of a recording made inside a car of 1979 (Freesound 635989).
func _set_shut(share: float) -> void:
	shut = clampf(share, 0.0, 1.0)
	if _dull == null:
		return
	_dull.cutoff_hz = 20000.0 * pow(700.0 / 20000.0, shut)
	_starter.volume_db = LOUD - 8.0 * shut + volume
