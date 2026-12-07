# Behaviour "tap": turn a handle and water runs from the spout, into whatever is under it: a cup, the
# basin, the floor. The basin drains by itself. For a sink, a bath, a garden tap.
#
# The prop needs, in the room spec (rooms/kitchen/spec.json has one):
#   "tap": {"spout": [x,y,z], "basins": [[[x,y,z],[x,y,z]], ...]}   where the water comes out, and the hollows that catch it
#                                                                   ("round": true as well, and the hollows are oval: a washbasin)
#   one or more parts named "moving tap ..." with a "knob" that has "turns": [0, degrees]: the handles
#   optionally a part named "moving spout" with a "hinge": the water comes from wherever it is swung to
# The water itself is lib/water.gd, the basins are lib/vessel.gd.
extends Node3D

var water: Water
var handles: Array[Knob] = []
var basins: Array[Vessel] = []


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
	for part in prop.find_children("moving tap*", "", true, false):
		var knob: Knob = part.find_children("*", "Knob", false, false)[0]
		handles.append(knob)
		knob.turned.connect(func(_steps: int): _set_flow())


# Each handle full on gives a full stream; two half on, the same.
func _set_flow() -> void:
	var open := 0.0
	for knob in handles:
		open += knob.angle / knob.high
	water.flow = clampf(open, 0.0, 1.0)


# Without a hand: the first handle full on, or every handle shut. For tests and dev shots.
func run(on: bool) -> void:
	for knob in handles:
		knob.turn_to(knob.high if on and knob == handles[0] else 0.0)
	_set_flow()


# "Tidy the room": the tap is shut.
func tidy() -> void:
	run(false)
