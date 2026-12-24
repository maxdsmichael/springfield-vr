# Only the shared WaterDrain ledger crosses this boundary. A basin and a
# storm grate each report once, even when both have local observers.
extends Node

var _grid: Node
var _sites := {}
var _waiting := {}
var _retry := Timer.new()
var unaccepted_litres := 0.0


func setup(grid: Node, sites: Dictionary) -> void:
	_grid = grid
	_sites = sites
	_retry.wait_time = .2
	_retry.timeout.connect(_drain)
	add_child(_retry)
	WaterDrain.municipal = self


func _exit_tree() -> void:
	if WaterDrain.municipal == self:
		WaterDrain.municipal = null


func draw(room: String, litres: float) -> float:
	if room.begins_with("hydrant/"):
		return _grid.draw_hydrant(room.get_slice("/", 1), litres)
	return _grid.draw_water(site_of(room), litres)


func dry(room: String) -> bool:
	return _grid.pressure(site_of(room)) <= .00001


# The meter of the building a room is in: its own name, or the first word of it (moes-men).
# The rooms of 742 have no lot of their own.
func site_of(room: String) -> int:
	return _sites.get(room, _sites.get(room.get_slice("-", 0), _sites.home))


# The storm drain that takes what runs off out of doors: the one of the nearest lot. 742's is its yard's.
func storm_at(at: Vector3) -> StringName:
	var site: int = get_parent().nearest_site(at)
	return &"yard/storm_runoff" if site == _sites.home else StringName(get_parent().lots[site].id + "/storm_runoff")


# Let the water already in the connecting pipe through first. A full
# stack then holds up both openings of a sink until the main clears.
func drain_basin(id: StringName, litres: float) -> float:
	var site := site_of(String(id).get_slice("/", 0))
	return 0.0 if _waiting.has(site) else _grid.sewer(site, litres)


func receive(id: StringName, kind: StringName, litres: float) -> void:
	var storm := kind in [&"storm_runoff", &"roof_runoff", &"sump"] or id == &"basement/laundry sump"
	var site := site_of(String(id).get_slice("/", 0))
	var key := -site-1 if storm else site
	var held := litres - _offer(key,litres)
	if held > 0:
		_waiting[key] = float(_waiting.get(key,0.0)) + held
		unaccepted_litres += held
		if _retry.is_stopped():
			_retry.start()


func _offer(key: int, litres: float) -> float:
	return _grid.storm(-key-1,litres) if key < 0 else _grid.sewer(key,litres)


func _drain() -> void:
	# This is the water in the short connecting pipe before the municipal
	# inlet. The local drain has already accepted it. Keep any excess here.
	for key: int in _waiting.keys():
		var held: float = _waiting[key]
		var used := _offer(key,held)
		unaccepted_litres -= used
		if used >= held:
			_waiting.erase(key)
		else:
			_waiting[key] = held-used
	if _waiting.is_empty():
		unaccepted_litres = 0.0
		_retry.stop()
