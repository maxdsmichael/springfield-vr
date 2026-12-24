# Behaviour "alarm_clock": a bedside clock radio with red figures that show the house's time, and a snooze
# bar on top.
#
# How it feels: the figures glow red on the clock's dark face, the house's one time (house.gd time_dict), as
# "7:05". Push the bar on top and it clicks, the clock beeps and the figures
# flash. Push it again while it rings and it snoozes: it goes quiet, the face says "ZZZ" for a moment,
# and a minute later it rings again, as a snoozed alarm does. Left ringing, it gives up by itself after a
# while. Anything thrown at the bar pushes it too. The knob on its side sets the alarm, five minutes a
# click. Turned while the bar is held in, it sets the time instead, on this clock and on every other clock
# in the house (house.gd set_time), and the alarm the bar set off goes quiet.
#
# With the player's own episodes it is a clock radio: one ring, and a piece of a morning programme comes on,
# the next one each time. The ring is over when the piece is. If something else in the room begins to talk, the
# radio makes way and the clock rings on. The first snooze also gets an answer from the pillow. The pieces are
# clips/parents-bedroom/clock-radio and snooze (docs/audio-and-clips.md).
#
# What the spec gives the prop (rooms/parents-bedroom/spec.json):
#   "alarm clock face"            a thin dark part on the front: the figures are drawn on it
#   "alarm clock body"            the box behind the face, so the clock knows which way the face looks
#   "moving alarm clock button"   a part with a "button": the snooze bar
# Between times it does no work: a timer looks at the house's time once a second, and only while it
# rings does it flash and beep.
extends Node3D

const RING_FOR := 20.0   # seconds it rings before it gives up by itself
const SNOOZE := 60.0     # seconds a snooze lasts, before it rings again
const FLASH := 0.5       # seconds the figures are lit, then dark, while it rings
const RED := Color(1.0, 0.18, 0.12)
const ShowVoice := preload("res://lib/show_voice.gd")
const RADIO_AFTER := 1.3   # seconds, after the two beeps and a short pause
const SNOW_DAY := 5        # the piece about what the snow has closed: only while it snows
const COLD_MORNING := 6    # the piece about the cold: only in winter
const PILLOW := Vector3(0.1, 0.1, 0.55)   # metres from the clock to the pillow beside it, in the house's own axes
const LEAVE_ME := 300.0    # seconds before a snooze is answered again: a snoozed alarm rings every minute

var app: Node
var prop: Node3D
var button: PushButton
var set_knob: Knob
var readout: Readout
var ringing := false
var snoozed := false     # snoozing: it will ring again when the snooze is over
var alarm_minutes := -1  # >= 0 when user dialled an alarm time (minutes since midnight, 0..1439)
var _last_alarm_fired := -1
var rings := 0           # how many times it has gone off, and been snoozed: for the room's test
var snoozes := 0
var radio: ShowVoice     # the morning programme, from the clock
var sleeper: ShowVoice   # whoever wants to sleep on
var _beeps: AudioStreamPlayer3D
var _second := Timer.new()   # looks at the clock once a second
var _ring := Timer.new()     # how long it rings, or how long a snooze lasts
var _flash := Timer.new()    # the figures flash while it rings
var _lit := true
var _note_until := 0.0       # until when the face shows a word ("ZZZ") in place of the time
var _finger_on_bar := false  # the bar was last pushed by a hand: held in, the knob sets the time


func setup(p: Node3D, main: Node) -> void:
	app = main
	prop = p
	var face := prop.find_child("alarm clock face", false, false) as MeshInstance3D
	var body := prop.find_child("alarm clock body", false, false) as MeshInstance3D
	button = PushButton.on(prop.find_child("moving alarm clock button", false, false))
	var dial_part := prop.find_child("moving alarm set knob", false, false)
	if dial_part:
		var knobs := dial_part.find_children("*", "Knob", false, false)
		if not knobs.is_empty():
			set_knob = knobs[0]
			set_knob.turned.connect(_on_alarm_dial)
	if face == null or body == null:
		push_error("alarm_clock: %s needs an alarm clock face and body" % prop.name)
		return
	# The face is a thin box: its thin side looks out of it, away from the body behind it.
	var box := face.mesh.get_aabb()
	var thin := 0
	for i in 3:
		if box.size[i] < box.size[thin]:
			thin = i
	var middle := face.global_transform * box.get_center()
	var out := face.global_basis[thin].normalized()
	if out.dot(middle - body.global_transform * body.mesh.get_aabb().get_center()) < 0.0:
		out = -out
	var size := Vector2.ZERO   # the face's width and height, seen from in front
	var up := Vector3.UP
	var across := up.cross(out).normalized()
	for i in 8:
		var corner := face.global_basis * (box.get_endpoint(i) - box.get_center())
		size.x = maxf(size.x, absf(corner.dot(across)) * 2.0)
		size.y = maxf(size.y, absf(corner.dot(up)) * 2.0)
	readout = Readout.new(size * 0.92, 5, RED)
	add_child(readout)
	readout.global_transform = Transform3D(Basis(across, up, out), middle + out * (box.size[thin] / 2.0 + 0.0004))
	_beeps = AudioStreamPlayer3D.new()
	_beeps.stream = Sounds.stream("alarm_clock_buzz")
	_beeps.unit_size = 1.5
	_beeps.max_db = 0.0   # no boost when leaning over the clock
	_beeps.max_distance = 12.0
	add_child(_beeps)
	_beeps.global_position = middle
	_beeps.finished.connect(func(): if ringing and not radio.talking(): _beeps.play())   # round and round while it rings
	radio = ShowVoice.on(self, "parents-bedroom/clock-radio")
	radio.player.global_position = middle
	radio.player.max_db = -4.0   # leave room for the louder radio stings at the bedside
	radio.fits = _suits_the_day
	radio.ended.connect(_radio_over)
	sleeper = ShowVoice.on(self, "parents-bedroom/snooze")
	sleeper.player.global_position = middle + PILLOW
	sleeper.pause = LEAVE_ME
	for timer in [_second, _ring, _flash]:
		timer.one_shot = timer != _second and timer != _flash
		add_child(timer)
	_second.process_mode = Node.PROCESS_MODE_ALWAYS
	_second.wait_time = 0.2
	_second.timeout.connect(_show_time)
	_second.start()
	_flash.wait_time = FLASH
	_flash.timeout.connect(_blink)
	_ring.timeout.connect(_ring_over)
	button.pressed.connect(func(hand: XRController3D) -> void:
		_finger_on_bar = hand != null   # not a thing thrown at it
		push())
	app.house.time_set.connect(_show_time)   # another clock was set: this one shows it at once
	_show_time()


# A time as a bedside clock shows it: "7:05", "12:30".
static func time_text(time: Dictionary) -> String:
	return House.time_text(time)


func supply_changed(powered: bool) -> void:
	_second.paused = not powered
	if not powered:
		_ring.stop()
		snoozed = false
		_note_until = 0.0
		_stop()
	else:
		_show_time()


func _show_time() -> void:
	if not app.house.appliances_on:
		readout.text = ""
		return
	var sys: Dictionary = app.house.time_dict()
	var now_min := int(sys.hour) * 60 + int(sys.minute)
	if alarm_minutes >= 0 and now_min == alarm_minutes and _last_alarm_fired != now_min and not ringing and not snoozed:
		_last_alarm_fired = now_min
		ring()
	elif now_min != alarm_minutes:
		_last_alarm_fired = -1
	if Time.get_ticks_msec() / 1000.0 < _note_until:
		return
	readout.text = time_text(sys) if _lit else ""


func _on_alarm_dial(steps: int) -> void:
	if not app.house.appliances_on:
		return
	if button.down and _finger_on_bar:   # the bar held in: the knob sets the time, to the five minutes
		if ringing:
			_stop()
		_ring.stop()
		snoozed = false
		_note_until = 0.0
		var now: Dictionary = app.house.time_dict()
		var minutes := posmod((int(now.hour) * 60 + int(now.minute)) / 5 * 5 + steps * 5, 1440)
		Sounds.play("knob_click", set_knob.part.global_position)
		app.house.set_time(minutes / 60, minutes % 60)
		return
	if alarm_minutes < 0:
		var sys: Dictionary = app.house.time_dict()
		alarm_minutes = ((int(sys.hour) * 60 + int(sys.minute)) / 5) * 5
	alarm_minutes = posmod(alarm_minutes + steps * 5, 1440)
	_last_alarm_fired = -1
	Sounds.play("knob_click", set_knob.part.global_position if set_knob else prop.global_position)
	_note_until = Time.get_ticks_msec() / 1000.0 + 2.0
	readout.text = time_text({"hour": alarm_minutes / 60, "minute": alarm_minutes % 60})


# The snooze bar is pushed: quiet, it sets the alarm off; ringing, it snoozes.
func push() -> void:
	var click := Sounds.play("alarm_clock_click", button.part.global_position, -8.0)
	if click:
		click.max_db = -8.0
	if ringing:
		snooze()
	else:
		ring()


func ring() -> void:
	if not app.house.appliances_on:
		return
	ringing = true
	snoozed = false
	rings += 1
	_beeps.play()
	_flash.start()
	if radio.say(RADIO_AFTER):
		_ring.stop()   # the piece ends the ring itself, however long it is
	else:
		_ring.start(RING_FOR)
	print("ALARM CLOCK ringing")


func snooze() -> void:
	if not app.house.appliances_on:
		return
	_stop()
	snoozed = true
	snoozes += 1
	_ring.start(SNOOZE)
	_note_until = Time.get_ticks_msec() / 1000.0 + 2.0
	readout.text = "ZZZ"
	sleeper.say(0.6)
	print("ALARM CLOCK snoozed")


# With the end of its piece the ring is over. Cut short by another voice, it is not: only the bar, the timer or
# a power cut ends an alarm.
func _radio_over(whole: bool) -> void:
	if ringing and whole:
		_stop()
	elif ringing:
		_beeps.play()
		_ring.start(RING_FOR)


# The ring timer ran out: ringing, it gives up; snoozing, it rings again.
func _ring_over() -> void:
	if ringing:
		_stop()
	elif snoozed:
		ring()


func _stop() -> void:
	ringing = false
	_beeps.stop()
	radio.stop()
	_flash.stop()
	_lit = true
	_show_time()


func _suits_the_day(piece: int) -> bool:
	if piece != SNOW_DAY and piece != COLD_MORNING:
		return true
	if not "weather" in app or app.weather == null:
		return false
	return app.weather.mode in Settings.SNOW_LEVELS if piece == SNOW_DAY else app.weather.season == "winter"


func _blink() -> void:
	_lit = not _lit
	_show_time()


# A thrown thing that strikes the snooze bar pushes it: the bar is seen to go down, and comes back up.
func hit(_by: Node3D, at: Vector3, _speed: float) -> void:
	var mi := button.part as MeshInstance3D
	if button.down or not (mi.global_transform * mi.mesh.get_aabb()).grow(0.03).has_point(at):
		return
	button.stays = true
	button.press()
	await get_tree().create_timer(0.2).timeout
	button.stays = false


# "Tidy the room": quiet, no snooze waiting, and the bar up.
func tidy() -> void:
	button.stays = false
	_stop()
	radio.tidy()
	sleeper.tidy()
	snoozed = false
	alarm_minutes = -1
	_last_alarm_fired = -1
	_ring.stop()
	_note_until = 0.0
	_show_time()
