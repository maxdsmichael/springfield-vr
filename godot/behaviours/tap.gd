# Behaviour "tap": turn a handle and water runs from the spout, into whatever is under it: a cup, the
# basin, the floor. The basin drains by itself. For a sink, a bath, a garden tap.
#
# The prop needs, in the room spec (rooms/kitchen/spec.json has one):
#   "tap": {"spout": [x,y,z], "basins": [[[x,y,z],[x,y,z]], ...]}   where the water comes out, and the hollows that catch it
#                                                                   ("round": true as well, and the hollows are oval: a washbasin;
#                                                                   "fills": seconds, and they have a plug in: a bath)
#   one or more parts named "moving tap ..." with a "knob" that has "turns": [0, degrees]: the handles
#   optionally a part named "moving spout" with a "hinge": the water comes from wherever it is swung to
# The water itself is lib/water.gd, the basins are lib/vessel.gd.
extends Node3D

const BRIM := 0.85    # a bath full on settles at this share of full: its overflow keeps it from spilling
const NEARLY := 0.75  # ...and is this full after its "fills" seconds
const SEEPS := 0.001  # with its taps shut, a bath's plug lets this share of its water away each second: half in about 12 minutes

var water: Water
var handles: Array[Knob] = []
var basins: Array[Vessel] = []
var overflows := 0.0   # a bath full on: the share of its water its overflow takes away each second. 0: no plug


func setup(prop: Node3D, _main: Node) -> void:
	var t: Array = House.extras(prop).tap   # the spout, then each basin's two corners: the prop's frame, Blender's axes (z up)
	water = Water.new()
	prop.add_child(water)
	water.position = Vector3(t[0], t[2], -t[1])
	var spout := prop.find_child("moving spout*", true, false) as Node3D
	if spout:   # a spout that swings takes the water with it. It has no "shut", and it moves only in a hand: a knock doesn't swing it
		water.reparent(spout)
		var hinge: Hinge = spout.find_children("*", "Hinge", false, false)[0]
		hinge.shut_within = 0.0
		hinge.stays = true
	for i in range(3, t.size(), 6):
		var low := Vector3(t[i], t[i + 2], -t[i + 4])
		basins.append(Vessel.basin(prop, AABB(low, Vector3(t[i + 3], t[i + 5], -t[i + 1]) - low), House.extras(prop).get("tap_round", false)))
	var fills: float = House.extras(prop).get("tap_fills", 0.0)
	if fills > 0.0:
		for basin in basins:
			_plug(basin, fills)
	for part in prop.find_children("moving tap*", "", true, false):
		var knob: Knob = part.find_children("*", "Knob", false, false)[0]
		handles.append(knob)
		knob.turned.connect(func(_steps: int): _set_flow())


# A bath has a plug in, but a real tap would take half an hour to fill one. So the water that falls in
# counts for more, enough that a full stream brings it NEARLY full in `fills` seconds. While the taps
# run, its overflow takes away more the more there is, so it settles just under the brim instead of
# spilling: full on or half on, half on only fills it slower. Once the taps are shut the water stays,
# and the plug lets it away only very slowly (SEEPS).
func _plug(basin: Vessel, fills: float) -> void:
	overflows = -log(1.0 - NEARLY / BRIM) / fills
	basin.gain = BRIM * basin.holds * overflows / Water.FULL
	basin.drains = SEEPS


# Each handle full on gives a full stream; two half on, the same.
func _set_flow() -> void:
	var open := 0.0
	for knob in handles:
		open += knob.angle / knob.high
	water.flow = clampf(open, 0.0, 1.0)
	if overflows > 0.0:   # a bath: the overflow takes as much as runs in once it is near the brim
		for basin in basins:
			basin.drains = maxf(SEEPS, overflows * water.flow)


# Without a hand: the first handle full on, or every handle shut. For tests and dev shots.
func run(on: bool) -> void:
	for knob in handles:
		knob.turn_to(knob.high if on and knob == handles[0] else 0.0)
	_set_flow()


# "Tidy the room": the tap is shut.
func tidy() -> void:
	run(false)
