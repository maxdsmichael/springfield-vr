# Behaviour "dimmer": a round knob on the wall that turns a room's lights down in steps.
#
# How it feels: take the knob and twist it anticlockwise. It turns with the hand between two stops,
# and each time it passes a step it ticks and the room gets a little darker (House.dim). Right round to
# its stop, the lights are off; back clockwise, they come up again. A ceiling lamp in the room (the
# dining room's chandelier) goes out at the off step and lights again at the first step up.
#
# What the spec gives the prop: one part with a "knob" that has "turns", [0, <degrees>]. At 0, where it
# starts, the lights are full. The turn between the stops is shared out into STEPS steps.
extends Node3D

const STEPS := 4   # full, three dimmer steps, then off at the far stop: five positions

var app: Node
var prop: Node3D
var room: Node3D
var knob: Knob
var step := 0      # 0 is full, STEPS is off


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	room = get_meta("room")
	var knobs := prop.find_children("*", "Knob", true, false)
	if knobs.is_empty():
		push_error("dimmer %s: no knob" % prop.name)
		return
	knob = knobs[0]
	knob.turned.connect(func(_way: int): _follow())
	print("DIMMER %s: %d steps" % [prop.name, STEPS])


# How bright the room is now: 1 full, 0 off.
func level() -> float:
	return 1.0 - float(step) / STEPS


# The knob moved: if it has passed into another step, the room follows.
func _follow() -> void:
	var span := knob.high - knob.low
	var now := clampi(roundi((knob.angle - knob.low) / span * STEPS), 0, STEPS)
	if now == step:
		return
	step = now
	Sounds.play("dimmer_click", knob.part.global_position, -14.0, 1.0 + 0.06 * (STEPS - step))   # a tick, a little higher the brighter it is
	if knob.holder:
		Hands.buzz(knob.holder, 0.4, 0.04)
	app.house.dim(room, level())
	print("DIMMER %s step %d of %d" % [prop.name, step, STEPS])


# "Lights: all off / all on" in the settings (main.gd): the knob turns to its off stop, or back to full,
# without its ticks. A knob in a hand is left where the hand has it.
func set_lights(want: bool) -> void:
	if knob == null or knob.holder:
		return
	knob.turn_to(knob.low if want else knob.high)
	var to := 0 if want else STEPS
	if step != to:
		step = to
		app.house.dim(room, level())


# "Tidy the room": the knob back at its start, the lights full.
func tidy() -> void:
	if knob == null:
		return
	knob.turn_to(knob.low)
	if step != 0:
		step = 0
		app.house.dim(room, 1.0)
