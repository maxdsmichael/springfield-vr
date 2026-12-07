# Behaviour "tap": turn a handle and water runs from the spout, into whatever is under it: a cup, the
# basin, the floor. The basin drains by itself. For a sink, a bath, a garden tap.
#
# The prop needs, in the room spec (rooms/kitchen/spec.json has one):
#   "tap": {"spout": [x,y,z], "basins": [[[x,y,z],[x,y,z]], ...]}   where the water comes out, and the hollows that catch it
#                                                                   ("round": true as well, and the hollows are oval: a washbasin)
#   one or more parts named "moving tap ..." with a "knob" that has "turns": [0, degrees]: the handles
#   optionally a part named "moving spout" with a "hinge": the water comes from wherever it is swung to
# A bath (rooms/parents-bathroom/spec.json) has two things more:
#   "litres" in its "tap": how many litres a second it runs full on (a basin's tap runs Water.FULL)
#   a part named "moving drain ..." with a "knob" that has "turns": the drain lever. Shut, the basins keep
#   their water, so the bath fills; turned past halfway, they drain, a "drain" share of it each second
# The water itself is lib/water.gd, the basins are lib/vessel.gd.
extends Node3D

const DRAINS := 1.0   # the share of a basin's water that runs away each second, with nothing to stop it

var water: Water
var handles: Array[Knob] = []
var basins: Array[Vessel] = []
var drain: Knob          # a bath's drain lever, or null: a basin that always drains
var _drains := DRAINS    # how fast its basins drain while they drain


func setup(prop: Node3D, _main: Node) -> void:
	var info: Dictionary = House.extras(prop)
	var t: Array = info.tap   # the spout, then each basin's two corners: the prop's frame, Blender's axes (z up)
	water = Water.new()
	water.litres = info.get("tap_litres", Water.FULL)
	_drains = info.get("tap_drain", DRAINS)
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
		basins.append(Vessel.basin(prop, AABB(low, Vector3(t[i + 3], t[i + 5], -t[i + 1]) - low), info.get("tap_round", false)))
	for part in prop.find_children("moving tap*", "", true, false):
		var knob: Knob = part.find_children("*", "Knob", false, false)[0]
		handles.append(knob)
		knob.turned.connect(func(_steps: int): _set_flow())
	var lever := prop.find_child("moving drain*", true, false)
	if lever:
		drain = lever.find_children("*", "Knob", false, false)[0]
		drain.turned.connect(func(_steps: int): _set_drain(true))
	_set_drain(false)


# Each handle full on gives a full stream; two half on, the same.
func _set_flow() -> void:
	var open := 0.0
	for knob in handles:
		open += knob.angle / knob.high
	water.flow = clampf(open, 0.0, 1.0)


func draining() -> bool:
	return drain == null or drain.angle > drain.high / 2.0


# The basins drain, or keep their water, as the drain lever says. Turned over by a hand: a clunk, and
# a gurgle if there is water to go.
func _set_drain(sound: bool) -> void:
	var was := basins[0].drains > 0.0 if basins.size() > 0 else true
	var now := draining()
	for basin in basins:
		basin.drains = _drains if now else 0.0
	if sound and now != was and drain:
		Sounds.play("drain_lever", drain.part.global_position)
		if now and basins.size() > 0 and basins[0].water > 1.0:
			Sounds.play("drain_gurgle", basins[0].global_position)


# Without a hand: the first handle full on, or every handle shut. For tests and dev shots.
func run(on: bool) -> void:
	for knob in handles:
		knob.turn_to(knob.high if on and knob == handles[0] else 0.0)
	_set_flow()


# "Tidy the room": the tap is shut, and so is a bath's drain (its water is gone: every vessel empties).
func tidy() -> void:
	run(false)
	if drain:
		drain.turn_to(0.0)
	_set_drain(false)
