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


func draw(site: String, litres: float) -> float:
	return _grid.draw_water(_sites[site], litres)


func dry(site: String) -> bool:
	return _grid.pressure(_sites[site]) <= .00001


func receive(id: StringName, kind: StringName, litres: float) -> void:
	var storm := kind in [&"storm_runoff", &"roof_runoff", &"sump"] or id == &"basement/laundry sump"
	var site: int = _sites.moes if kind == &"urinal" else _sites.home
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
