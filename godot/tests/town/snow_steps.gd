# --headless --xr-mode off --fixed-fps 72 --script res://tests/town/snow_steps.gd
# Exercise the real track buffer and physics timer without loading the town.
extends SceneTree

class Ground extends RefCounted:
	const G := 0.
	const LIMITS := Rect2(-100, -100, 200, 200)
	var xs := PackedFloat32Array([0.])
	var zs := PackedFloat32Array([0.])
	func ground(x: float, _z: float) -> float:
		return maxf(x - 30., 0.) * .045
	func on_road(_x: float, z: float) -> bool:
		return absf(z) < 3.
	static func _nearest(_array: PackedFloat32Array, _at: float) -> int:
		return 0

class Body extends Node3D:
	signal placed
	var body := self
	var head := self
	var seated := false
	var _changing := false
	var enabled := true
	var on_ground := true

class Town extends Node3D:
	signal climate_changed
	signal cloud_cover_changed
	signal tidying
	signal cut(where: Vector3, radius: float)
	signal fell(depth: float)
	var player := Body.new()
	var menu := Node3D.new()
	var terrain := Ground.new()
	var board_ride := self
	var riding := false
	var opening := self
	var active := false
	var weather := self
	var cover := self
	var fall := self
	var drive := self
	var house := self
	var landscape := self
	var ground := self
	var bounds := AABB(Vector3(50, -5, -10), Vector3(10, 10, 20))
	var paint := ShaderMaterial.new()
	var layout := {}
	var painted := []
	var _noise := Image.create(8, 8, false, Image.FORMAT_L8)
	var snow := 0.
	var mode := "clear"
	var easing := false
	var dug := false
	const DEPTH := [.06]
	var level := 0
	var total := .06
	func under_roof(p: Vector3) -> bool:
		return p.x > 16. and p.x < 23.
	static func _look_up(image: Image, _at: Vector2, _wrap: bool) -> float:
		return image.get_pixel(0, 0).r
	func left(_p: Vector3) -> float:
		return 0. if dug else 1.
	func heap(_p: Vector3) -> float:
		return 0.
	func share(_p: Vector3) -> float:
		return 0.
	func ground_at(p: Vector3) -> float:
		return terrain.ground(p.x, p.z)

var town := Town.new()
var marks: Node3D
var steps: Timer
var checks := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(good: bool, what: String) -> void:
	checks += 1
	if not good:
		failed += 1
		printerr("FAIL Snow steps ", what)


func _walk(x: float, count: int, z := 5., pace := .16) -> int:
	var before: int = marks.laid
	for i in count:
		var at := x + i * pace
		town.player.position = Vector3(at, town.terrain.ground(at, z) + (0. if town.player.enabled else 1.6), z)
		steps._sample()
	return marks.laid - before


func _run() -> void:
	root.add_child(town)
	town.add_child(town.player)
	town.add_child(town.menu)
	town.menu.hide()
	var ceiling := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(6., .1, 6.)
	slab.shape = shape
	ceiling.add_child(slab)
	ceiling.position = Vector3(-9, 3, 5)
	town.add_child(ceiling)
	town.paint.shader = load("res://town/home/snow.gdshader")
	marks = load("res://lib/wheel_marks.gd").new()
	town.add_child(marks)
	marks.setup(town)
	marks._pools = town._noise
	steps = marks.get_node("Snow steps")
	_check(steps.is_stopped(), "asleep on bare ground")
	town.mode = "snow"
	town.snow = .72
	town.cloud_cover_changed.emit()
	town.climate_changed.emit()
	_check(not steps.is_stopped(), "a snow forecast wakes the timer")
	for i in 36:
		town.player.position = Vector3(i * .021, 0, 5)
		await physics_frame
	_check(marks.laid == 1, "walking at 1.5 m/s through the physics timer")
	town.tidying.emit()
	var first := _walk(0., 4)
	var foot: float = steps._side
	_check(first == 1 and _walk(.64, 4) == 1 and foot == -steps._side, "alternate feet")
	_check(marks._tracks.visible and not marks._spray.visible, "one batch, no spray")
	for i in 48:
		_walk(1.12 + .03 * sin(i), 1)
	_check(marks.laid == 2, "no prints from standing sway")
	_check(_walk(12., 1) == 0, "no trail through a jump")
	town.player.placed.emit()
	_check(_walk(12.65, 1) == 0, "even a short teleport breaks the stride")
	_check(_walk(16.1, 42) == 0 and _walk(23.1, 7) >= 1, "shelter ends at the doorstep")
	_check(_walk(-11., 24) == 0, "a real indoor ceiling blocks prints even without a roof map")
	town.active = true
	_check(_walk(0., 20) == 0, "the opening cannot mark the player's snow")
	town.active = false
	town.player.seated = true
	_check(_walk(0., 20) == 0, "seated")
	town.player.seated = false
	town.set_meta("town_driving", true)
	_check(_walk(0., 20) == 0, "driving")
	town.set_meta("town_driving", false)
	town.riding = true
	_check(_walk(0., 20) == 0, "skating")
	town.riding = false
	town.player.on_ground = false
	_check(_walk(0., 20) == 0, "airborne")
	town.player.on_ground = true
	_check(_walk(32., 20) >= 4, "sloping pavement")
	town.player.enabled = false
	_check(_walk(4., 20) >= 4, "walking with a simulated head")
	town.player.enabled = true
	town.snow = .26
	town._noise.fill(Color.WHITE)
	_check(_walk(0., 20) == 0 and _walk(3., 20, 0.) == 0, "bare patches on walks and road")
	town._noise.fill(Color.BLACK)
	_check(_walk(0., 20) > 0 and _walk(3., 20, 0.) > 0, "flurries leave enough snow in the hollows")
	_check(_walk(51., 20) > 0 and not marks._cells.is_empty(), "shovel can find the prints at home")
	town.cut.emit(Vector3(52, 0, 5), 4.)
	town.dug = true
	_check(marks._cells.is_empty() and _walk(51., 20) == 0, "clear the walk")
	for i in 80:
		_walk(-94., 116, 5., .41)
	_check(marks.laid > 1600 and marks._top >= marks.laid and marks._tracks.multimesh.instance_count == 1600, "bounded shared batch")
	town.tidying.emit()
	_check(marks.laid == 0 and not marks._tracks.visible, "tidy")
	town.mode = "clear"
	town.cloud_cover_changed.emit()
	town.climate_changed.emit()
	town.snow = 0.
	steps._sample()
	_check(steps.is_stopped(), "sleep after thaw")
	print("Snow steps ", checks, " checks, ", failed, " failures")
	town.queue_free()
	await process_frame
	quit(1 if failed else 0)
