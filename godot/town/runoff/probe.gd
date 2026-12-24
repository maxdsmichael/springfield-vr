# Local headless smoke test for the renderer, independent of house assets.
extends SceneTree

class Street extends Node3D:
	var head := Node3D.new()
	var queried := PackedInt32Array()

	func litres_per_second(index: int) -> float:
		queried.append(index)
		return 3.25


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	var app := Street.new()
	root.add_child(app)
	app.add_child(app.head)
	var runoff := preload("runoff.gd").new()
	app.add_child(runoff)
	var lots := [{"id": "home"}]
	for x in [0.0, 4.0, 200.0]:
		lots.append({"id": "store", "block": "test", "outlet": Vector3(x, -0.34, 0),
				"grate": Vector3(x, -0.34, -6 if x == 0.0 else 6)})
	runoff.setup(app, lots, app)
	var ok := not runoff.is_processing() and runoff.get_child_count() == 2
	runoff.set_rain(18.0)
	runoff._process(0.25)
	ok = ok and app.queried.has(1) and app.queried.has(2) and not app.queried.has(3)
	ok = ok and runoff._rates.get_pixel(1, 0).r == 3.25 and runoff._water.visible
	runoff.set_rain(0)
	runoff._process(5)
	ok = ok and not runoff.is_processing() and not runoff._water.visible
	print("Runoff renderer smoke test ", "passed" if ok else "failed")
	quit(0 if ok else 1)
