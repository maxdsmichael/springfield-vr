extends Node3D
## New Year at Town Hall. START winds the ball up, the town counts ten, nine, eight, and eight it stays:
## the ratchet is stuck. One tug on the red handle, or a latch that has had enough, and the ball comes
## down the mast and into the point of the roof at midnight.
##
## The show has a clock of its own, and this is it. Every part is asked how it looks at a moment of that
## clock, so a film or a power cut holds them all, and a replay is the same again. The clock only runs
## during a show.
##
## The fire is not here. The ball's crash and its hot splinters go to the roof, and what they light there
## burns by itself (roof.gd, lib/blaze.gd).

signal crashed(at: Vector3, normal: Vector3, speed: float)    # once, at the first contact with the roof
signal shard(at: Vector3, velocity: Vector3)                  # each hot splinter, as it is thrown
signal replayed                                               # reset() ran

const Ball := preload("res://town/seasons/newyear/ball.gd")
const Flaps := preload("res://town/seasons/newyear/flaps.gd")
const LOOK_UP := 3.0           # seconds between START and ten
const SEVEN := 3.0             # when seven is due, and does not come
const LONELY := 4.0            # one lamp shows it all the same...
const SORRY := 4.5             # ...and thinks better of it
const HANDLE := 5.0            # the red handle pops out
const ENOUGH := 10.0           # nobody pulled it. The latch gives way by itself
const QUICK := .25             # seven to one come this fast
const FIRST_SHELL := .40       # after the latch, so that it bursts at midnight
const ENCORE := 6.0            # after the latch too: the wreck lies still, and START works again under the last rockets
const SLACK := .001            # a tick may come out a hair before its second
const DOOR := Vector3(-55, .5, 56)                # where the light runs out from, over the streets
const ARRIVAL := Vector3(-57.2, -.34, 87.7)       # stop 9 while this is up. The usual one is under the bronze
# A recording, where it is heard, how loud in decibels, its pitch, and how many of it may overlap. They
# carry across the square and some way down the street, all but the desk's own.
const REACH := 14.0
const DESK := ["pop", "button"]
const VOICES := {
	"clack": ["toilet_clack", Vector3(-62.2, 7.6, 56.4), 9.0, .8, 4],
	"lone": ["toilet_clack", Vector3(-58.6, 3.83, 73.7), 4.0, 1.15, 2],
	"bell": ["doorbell_dong", Vector3(-55, 17.2, 51.4), 6.0, .5, 4],
	"horn": ["car_horn", Vector3(-116, .8, 97), 10.0, .94, 1],
	"notch": ["vice_grip", Vector3(-55, 22.8, 55.7), 5.0, .7, 4],
	"snag": ["garage_door_clunk", Vector3(-55, 22.8, 55.7), 1.0, .85, 2],
	"strain": ["toy_chest_creak", Vector3(-55, 22.8, 55.7), 14.0, .8, 2],
	"latch": ["slingshot_twang", Vector3(-55, 22.8, 55.7), 4.0, .6, 1],
	"glass": ["break_glass_1", Vector3(-55, 13.5, 55.8), 7.0, .9, 1],
	"metal": ["land_sheet_metal_4", Vector3(-55, 13.5, 55.8), 7.0, .75, 1],
	"bulbs": ["chandelier_jingle", Vector3(-55, 13.5, 55.8), 12.0, 1.0, 1],
	"water": ["pour_wide", Vector3(-57.2, 10.4, 56.4), 4.0, .9, 1],
	"pop": ["toaster_pop", Vector3(-57.7, .5, 85.7), -11.0, 1.0, 1],
	"button": ["knob_chunk", Vector3(-58.08, .7, 85.5), -12.0, 1.0, 1],
}

var state := "off"             # "off", "ready", "count", "stuck", "fall", "done"
var clock := -LOOK_UP          # 0 is when ten shows
var release := INF             # the moment on it when the latch gave way
var roof := preload("res://town/seasons/newyear/roof.gd").new()
var flaps := Flaps.new()
var ball := Ball.new()
var clocks := preload("res://town/seasons/newyear/clock.gd").new()
var banner := preload("res://town/seasons/newyear/banner.gd").new()
var stand := preload("res://town/seasons/newyear/stand.gd").new()
var shells: Node3D
var _town: Node
var _hall := ""                # the power block of Town Hall
var _powered := true
var _voices := {}
var _beats: Array[Array] = []  # [when, what], up to the moment the latch gives way
var _next := 0
var _number := 7               # what the quick count shows next
var _hit_at := INF
var _usual := Vector3.ZERO     # stop 9 without New Year
var _idle := 0.0               # seconds without current


func setup(town: Node) -> void:
	_town = town
	_hall = town.lots[town.index["C3-s2"]].block
	# Beside the show, not in it: a roof that burns must not go with the decorations.
	town._attach(roof, "Timber roof edge")
	roof.setup(town)
	visibility_changed.connect(func() -> void: roof.dress(visible))
	add_child(flaps)
	flaps.setup(town)
	var parts := {"Ball": ball, "Clocks": clocks, "Banner": banner, "Stand": stand}
	for label: String in parts:
		if parts[label]:
			parts[label].name = label
			add_child(parts[label])
			parts[label].setup(town)
	if ResourceLoader.exists("res://town/seasons/newyear/shells.gd"):
		shells = load("res://town/seasons/newyear/shells.gd").new()
		shells.name = "Shells"
		add_child(shells)
		shells.build()
	for label: String in VOICES:
		var cue: Array = VOICES[label]
		var voice := AudioStreamPlayer3D.new()
		voice.name = "Sound of " + label
		voice.stream = Sounds.stream(cue[0])
		voice.position = cue[1]
		voice.volume_db = cue[2]
		voice.pitch_scale = cue[3]
		voice.max_polyphony = cue[4]
		voice.unit_size = Sounds.REACH if label in DESK else REACH
		add_child(voice)
		_voices[label] = voice
	_plan()
	ball.crashed.connect(_crash)
	ball.shard.connect(shard.emit)
	crashed.connect(roof.struck)
	shard.connect(roof.splinter)
	replayed.connect(roof.mend)
	stand.started.connect(_press)
	stand.pulled.connect(pull)
	stand.bucket.connect(_tip)
	town.house.tidying.connect(reset)
	town.grid.power_changed.connect(_power)
	_rewind("off")
	process_mode = PROCESS_MODE_DISABLED
	hide()


# What happens when, in the order it happens.
func _plan() -> void:
	for i in 4:
		_beats.append([ball.WOUND[i], _say.bind("notch")])
	for i in 3:
		_beats.append([float(i), _count.bind(10 - i)])
	for second in range(int(SEVEN), int(ENOUGH)):
		_beats.append([float(second), _try_again.bind(second)])
		if second == int(LONELY):   # that second belongs to one lamp and one car horn
			continue
		_beats.append([second + .34, _say.bind("strain")])
		for click in 3:
			_beats.append([second + .36 + click * .16, _say.bind("notch")])
	_beats.append([SORRY, _sorry])
	_beats.append([ENOUGH, _let_go])
	_beats.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


# ---------- what others ask for ----------

func dress(on: bool) -> void:
	if on == (state != "off"):
		return
	_rewind("ready" if on else "off")
	process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
	visible = on
	if on:
		_usual = _town.destinations.square
	_town.destinations.square = ARRIVAL if on else _usual


# START, and Count down in Seasons. After a finished show, or over a burnt roof, it puts everything back first.
func start() -> void:
	if not _powered:
		return
	if _past() or state == "ready" and (roof.keep.call() or stand.burnt() or is_instance_valid(banner) and banner.spent()):
		reset()
	if state != "ready":
		return
	state = "count"
	for voice: AudioStreamPlayer3D in _voices.values():
		voice.stream = Sounds.decoded(voice.stream)    # it starts at once, with nothing left to unpack
	flaps.tell(Flaps.BLANK, clock)
	_say("clack")
	set_physics_process(true)
	_light_start()


# The red handle. The latch is a piece of iron and needs no power.
func pull() -> void:
	if state == "stuck" and clock >= HANDLE - SLACK:
		_let_go()


# As before the show, with a whole roof and banner. No other fire and no water is touched.
func reset() -> void:
	if state == "off":
		return
	_rewind("ready")
	replayed.emit()


func _rewind(to: String) -> void:
	state = to
	set_physics_process(false)
	clock = -LOOK_UP
	release = INF
	_next = 0
	_number = 7
	_hit_at = INF
	flaps.rest()
	ball.rest()
	clocks.show_time(-10.0)
	clocks.crack(0.0)
	stand.rest()
	_light_start()
	if is_instance_valid(banner):
		banner.rest()
	if shells:
		shells.stop()
	for voice: AudioStreamPlayer3D in _voices.values():
		voice.stop()


# Midnight is over. The sky may still be busy for a minute.
func _past() -> bool:
	return state == "done" or state == "fall" and clock > release + ENCORE


# ---------- the clock ----------

func _physics_process(dt: float) -> void:
	if not _powered and state != "fall":    # an electric clock waits for its current
		_idle += dt
		flaps.tick(clock + _idle)    # but a card that has begun to fall falls
		return
	_idle = 0.0
	clock += dt
	while state != "fall" and _next < _beats.size() and clock >= _beats[_next][0] - SLACK:
		_next += 1
		_beats[_next - 1][1].call()
	var busy := true
	if state == "fall":
		busy = _fall(clock - release, dt)
	else:
		ball.hang(clock)
		stand.pop(clock - HANDLE)
		clocks.show_time(_second_hand())
	busy = flaps.tick(clock) or busy
	if not busy:
		state = "done"
		set_physics_process(false)
		_light_start()


func _fall(since: float, dt: float) -> bool:
	if since > 0.0:    # not in the tick that let it go
		_run_down(since)
	var busy: bool = ball.fall(clock, since, dt)
	clocks.show_time(-7.0 + since / QUICK)
	clocks.crack(1.0 - pow(1.0 - clampf((clock - _hit_at) / .25, 0.0, 1.0), 2.0))
	if shells and since >= FIRST_SHELL - SLACK:
		shells.show_at(since - FIRST_SHELL)
		busy = busy or shells.visible
	_light_start()
	return busy or since < Ball.PLUNGE


# Where the second hand is: a tick each second, and a twitch and no more while the ball is stuck.
func _second_hand() -> float:
	if clock < 1.0:
		return -10.0
	var u := clock - floorf(clock)
	if clock < SEVEN:
		return -10.0 + floorf(clock) - exp(-18.0 * u) * cos(28.0 * u)
	return -8.0 + .75 * exp(-5.0 * u) * absf(sin(16.0 * u))


func _count(number: int) -> void:
	_tell(number)
	if _town.festivals.has_method("ripple"):
		_town.festivals.ripple(DOOR)


func _tell(number: int) -> void:
	flaps.tell(number, clock, Flaps.RUSH if state == "fall" else Flaps.TURN)
	_say("clack")
	_say("bell")


# Seven is due. The ratchet pulls, and every card in town starts to turn and lands on eight again. The
# second time only one of them believes in it, and nothing else may move then.
func _try_again(second: int) -> void:
	state = "stuck"
	_say("snag")
	if second == int(LONELY):
		flaps.lone(7, clock, Flaps.TURN)
		_say("lone")
		return
	flaps.tell(7, clock, Flaps.TRY)
	_say("clack")
	if second == int(HANDLE):
		_say("pop")


func _sorry() -> void:
	flaps.lone(8, clock, Flaps.BACK)
	_say("lone")
	_say("horn")


func _let_go() -> void:
	state = "fall"
	release = clock
	stand.pop(LOOK_UP)    # all the way, however early the tug came
	ball.let_go()
	_say("latch")
	_say("snag")
	_run_down(0.0)


# Seven to one at four a second, and midnight. Midnight is on the clock, whatever the ball does.
func _run_down(since: float) -> void:
	while _number > 0 and since >= (7 - _number) * QUICK - SLACK:
		_tell(_number)
		_number -= 1
	if _number == 0 and since >= Ball.PLUNGE - SLACK:
		_number = -1
		_tell(0)
		flaps.next_year(clock)


func _crash(at: Vector3, normal: Vector3, speed: float) -> void:
	_hit_at = clock
	for sound: String in ["glass", "metal", "bulbs"]:
		_say(sound)
	crashed.emit(at, normal, speed)


# ---------- the desk and the mains ----------

func _press() -> void:
	start()
	_say("button")    # after it, because a start puts back every sound


func _tip() -> void:
	if is_instance_valid(banner) and banner.tip():
		_say("water")


func _light_start() -> void:
	stand.lit(0.0 if not _powered else 1.7 if is_physics_processing() and not _past() else .7)


func _say(what: String) -> void:
	_voices[what].play()


func _power(block: String, on: bool) -> void:
	flaps.set_power(block, on)
	if block == _hall:
		_powered = on
		ball.set_power(on)
		clocks.set_power(on)
		_light_start()
	if not is_physics_processing():
		flaps.tick(INF)    # nobody asks the cards now, so they finish what they began
