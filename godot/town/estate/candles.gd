# The candles of the manor, 52 of them on chandeliers and on the walls: real flames, like every other in
# the house (lib/flame.gd). They never burn down. Water puts out the ones it hits, and another flame lights
# them again. They are part of the fire only while the hall is in view, for nothing comes near them when
# nobody is there; which of them are out is kept all the same.
extends Node3D

const ROOM := "room mansion"
const TAKES := 0.0005          # litres to put one out
var lit := PackedByteArray()
var awake := false
var _town: Node
var _flames: Array[Fire.Flame] = []
var _lamps := []               # [light, how bright, its candles]


# `at`: the top of the wax of each.
func setup(town: Node, at: PackedVector3Array) -> void:
	_town = town
	lit.resize(at.size())
	for i in at.size():
		var f := Fire.Flame.new()
		f.feed = self
		f.on = self
		f.at = at[i] + Vector3.UP * 0.01
		f.tall = 0.24
		f.wide = 0.09
		f.gas = 0.1
		f.power = 0.25
		f.fierce = 0.53
		f.sears = 0.65
		f.spares = false
		_flames.append(f)
		_light(i, true)
	set_physics_process(false)
	town.house.view.changed.connect(_look)
	town.house.tidying.connect(tidy)


# The warm lamps that stand among these candles are their light (town/lights/fixtures.gd). Each candle has its
# share in the nearest. No power cut puts them out.
func lamps(accents: Node) -> void:
	for group: Dictionary in accents._groups.values():
		for item: Array in group.items.duplicate():
			if item[0] is OmniLight3D and item[0].light_color == accents.WARM and not item[1] \
					and range(_flames.size()).any(func(i: int) -> bool: return place(i).distance_to(item[0].global_position) < 1.5):
				group.items.erase(item)
				_lamps.append([item[0], item[0].light_energy, PackedInt32Array()])
	for i in _flames.size():
		var best: Array = _lamps[0]
		for lamp: Array in _lamps:
			if lamp[0].global_position.distance_to(place(i)) < best[0].global_position.distance_to(place(i)):
				best = lamp
		best[2].append(i)


func place(i: int) -> Vector3:
	return global_transform * _flames[i].at


func flame_points() -> Array[Vector3]:
	var all: Array[Vector3] = []
	for i in _flames.size():
		if lit[i]:
			all.append(place(i) + Vector3.UP * 0.1)
	return all


func _look() -> void:
	var seen: bool = not _town.house.view.on or _town.house.view.drawn.has(ROOM)
	if seen == awake:
		return
	awake = seen
	if seen:
		add_to_group(Fire.GROUP)
	else:
		remove_from_group(Fire.GROUP)
	for i in _flames.size():
		if lit[i]:
			_burn(i, seen)
	Fire.waits(self, seen and lit.has(0))


func _burn(i: int, on: bool) -> void:
	if on:
		Fire.light(_flames[i])
	else:
		Fire.put_out(_flames[i])


func _light(i: int, on: bool) -> void:
	lit[i] = int(on)
	if awake:
		_burn(i, on)
		Fire.waits(self, lit.has(0))
	for lamp: Array in _lamps:
		if i in lamp[2]:
			var share := 0.0
			for k: int in lamp[2]:
				share += lit[k]
			lamp[0].light_energy = lamp[1] * share / lamp[2].size()


# A flame has come near some that are out (lib/blaze.gd).
func kindle(by: Fire.Flame) -> bool:
	var near := false
	for i in _flames.size():
		if not lit[i] and Fire.reaches(by, place(i), 0.12):
			near = true
			_light(i, true)
	return near


# A few drops put out each one they fall on. Returns how much that took.
func douse_at(at: Vector3, radius: float, litres: float) -> float:
	var taken := 0.0
	for i in _flames.size():
		if lit[i] and taken + TAKES <= litres and place(i).distance_to(at) < radius + 0.15:
			taken += TAKES
			Fire.spawn_steam_burst(self, place(i), 0.3)
			_light(i, false)
	return taken


func tidy() -> void:
	for i in _flames.size():
		if not lit[i]:
			_light(i, true)
