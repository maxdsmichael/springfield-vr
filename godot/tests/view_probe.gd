# What RoomView costs a frame, part by part, on the benchmark tour's walks (tests/bench.gd): through
# every doorway and arch with every door open, up and down the stairs, and a teleport into each room.
# Run with: godot --headless --xr-mode off --path godot -- --run-shot-script res://tests/view_probe.gd
# Each walk starts with the eye standing at its start for a moment, unmeasured, since getting there is a
# jump. Each walk prints one line, in microseconds: the look (the portal walk), the draw (switching layers), the
# rest (waking and resting rooms), as the mean and the worst frame, and the worst whole RoomView frame.
#   VIEWPROBE <walk> look=avg/max draw=avg/max rest=avg/max all_max=.. frames=..
# It is a probe, not a test: it checks nothing. Compare its numbers before and after a change.
extends Node

const WALK_SPEED := 1.3
const EYE := 1.6
const HZ := 72.0

var app: Node
var view: RoomView


func run(main: Node) -> void:
	app = main
	view = app.house.view
	for i in 72:
		await get_tree().process_frame
	if "doorways" in app:
		app.doorways.set_all(true, true)
	app.player.body.enabled = false
	view.set_process(false)   # the probe runs RoomView's frame itself, to time its parts
	var layout: Dictionary = app.house.layout if "layout" in app.house else {}
	if layout.is_empty():
		var f := FileAccess.open("res://generated/house.json", FileAccess.READ)
		layout = JSON.parse_string(f.get_as_text()).get("layout", {}) if f else {}
	var total := {"look": 0, "draw": 0, "rest": 0, "frames": 0, "worst": 0}
	for p in layout.get("portals", []):
		var box := _box(p["box"])
		var thin := 0 if box.size.x < box.size.z else 2
		if box.size.y < 0.5 or box.size[thin] > 0.6:
			continue
		var c := box.get_center()
		c.y = box.position.y + EYE
		var across := Vector3.ZERO
		across[thin] = 1.5
		await _walk("walk_%s>%s" % p["rooms"], [c - across, c + across], total)
	var up: Array[Vector3] = [Vector3(5.04, 1.65, 1.09), Vector3(5.5, 1.65, 4.2), Vector3(4.69, 4.34, 3.91), Vector3(6.24, 4.34, 1.36), Vector3(8.5, 4.34, 0.6)]
	await _walk("walk_stairs_up", up, total)
	var down := up.duplicate()
	down.reverse()
	await _walk("walk_stairs_down", down, total)
	# Teleports, as the tour's views do: the first frames in a room.
	for v in [["tv-room", [3.4, 1.15, -1.75], [0.3, 0.8, -2.3]], ["kitchen", [8.54, 1.6, -0.75], [5.94, 1.1, -4.6]],
			["front-hall", [4.94, 1.6, 4.99], [6.36, 1.0, 1.24]], ["upstairs-hall", [6.24, 4.34, 0.79], [10.28, 3.74, 0.14]],
			["parents-bedroom", [3.3, 4.34, -0.01], [1.0, 3.64, 4.54]], ["kitchen", [8.54, 1.6, -0.75], [5.94, 1.1, -4.6]]]:
		await _view("view_" + v[0], _v(v[1]), _v(v[2]), total)
	print("VIEWPROBE total look=%.1f draw=%.1f rest=%.1f worst=%d frames=%d" % [
		float(total.look) / total.frames, float(total.draw) / total.frames, float(total.rest) / total.frames, total.worst, total.frames])
	view.set_process(true)


func _walk(name: String, path: Array, total: Dictionary) -> void:
	var length := 0.0
	for k in path.size() - 1:
		length += (path[k] as Vector3).distance_to(path[k + 1])
	var frames := int(length / WALK_SPEED * HZ)
	var s := _stats()
	for f in 40:   # stand at the start first, unmeasured: the move there is a jump, not a walk
		_place(path[0], path[1])
		await get_tree().process_frame
		_frame(_stats())
	for f in frames + 1:
		var along := float(f) / frames * (path.size() - 1)
		var k := mini(int(along), path.size() - 2)
		var eye: Vector3 = (path[k] as Vector3).lerp(path[k + 1], along - k)
		_place(eye, eye + ((path[k + 1] as Vector3) - (path[k] as Vector3)))
		await get_tree().process_frame
		_frame(s)
	_report(name, s, total)


func _view(name: String, eye: Vector3, look: Vector3, total: Dictionary) -> void:
	var s := _stats()
	for f in 36:
		_place(eye, look)
		await get_tree().process_frame
		_frame(s)
	_report(name, s, total)


func _stats() -> Dictionary:
	return {"look": 0, "draw": 0, "rest": 0, "look_max": 0, "draw_max": 0, "rest_max": 0, "all_max": 0, "frames": 0}


# One RoomView frame, as its _process runs it, timed part by part.
func _frame(s: Dictionary) -> void:
	var camera := get_viewport().get_camera_3d()
	var t0 := Time.get_ticks_usec()
	if not view.has_method("_moved") or view._moved(camera):   # as RoomView's own frame does
		view.look(camera)
		if view.has_method("_look_ahead") and Engine.get_process_frames() >= view._ahead_at:
			view._look_ahead()
	var on_before := view._shown.count(1)
	var t1 := Time.get_ticks_usec()
	view._draw()
	var t2 := Time.get_ticks_usec()
	if t2 - t1 > s.draw_max:   # what the slowest draw did: how many things it switched on, over how many groups
		var walked := 0
		var groups := 0
		for g: String in view.get("_changed") if "_changed" in view else []:
			if view.drawn.has(g):
				groups += 1
				walked += view._groups[g].size()
		s["worst_draw"] = "on=%d walked=%d groups=%d" % [view._shown.count(1) - on_before, walked, groups]
	view._settle_flying()
	view._rest(camera)
	var t3 := Time.get_ticks_usec()
	s.frames += 1
	for part: Array in [["look", t1 - t0], ["draw", t2 - t1], ["rest", t3 - t2]]:
		s[part[0]] += part[1]
		s[part[0] + "_max"] = maxi(s[part[0] + "_max"], part[1])
	s.all_max = maxi(s.all_max, t3 - t0)


func _report(name: String, s: Dictionary, total: Dictionary) -> void:
	var n := maxi(s.frames, 1)
	print("VIEWPROBE %s look=%.0f/%d draw=%.0f/%d rest=%.0f/%d all_max=%d frames=%d (worst draw: %s)" % [name,
		float(s.look) / n, s.look_max, float(s.draw) / n, s.draw_max, float(s.rest) / n, s.rest_max, s.all_max, s.frames, s.get("worst_draw", "")])
	for part in ["look", "draw", "rest"]:
		total[part] += s[part]
	total.frames += s.frames
	total.worst = maxi(total.worst, s.all_max)


# The head at `eye`, looking toward `look` (level), as the tour puts it.
func _place(eye: Vector3, look: Vector3) -> void:
	var head: Node3D = app.player.head
	var origin: Node3D = head.get_parent()
	var fwd := -head.global_basis.z
	fwd.y = 0.0
	var want := look - eye
	want.y = 0.0
	if fwd.length() > 0.01 and want.length() > 0.01:
		var pivot := head.global_position
		origin.global_transform = origin.global_transform.translated(-pivot).rotated(Vector3.UP, fwd.signed_angle_to(want, Vector3.UP)).translated(pivot)
	origin.global_position += eye - head.global_position


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func _box(b: Array) -> AABB:
	return AABB(_v(b[0]), _v(b[1]) - _v(b[0]))
