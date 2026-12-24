# The two family cars stand on ten places of the town, one after the other. Nobody drives: a script puts them there.
# Wherever it is, all that belongs to a car is with it, each door and lid opens by hand and shuts again, its handles
# wake when you come near and rest when you go, and all of it is drawn. Its lamps light the garage only from in there.
# The film hides both, to the last bit. Then Tidy: it stands at home to the millimetre, on its tyres.
# --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/drive/move.gd
extends "res://tests/town/drive/hands.gd"

const AWAY := 0.01        # metres: a part this far from where the car says is lost
const FAR := Vector3(240, 0, 16.98)
const STEPS := 2000

var _rest := {}           # body or part -> where it hangs in its car, all shut


func run(the_app: Node) -> void:
	await _begin(the_app)
	for car: Node3D in app.family:
		_wheels_down(car, "in the morning")
		_lamps(car)
		for one: Node3D in car.bodies + car.leaves.map(func(l: Hinge) -> Node3D: return l.part):
			_rest[one] = car.prop.global_transform.affine_inverse() * one.global_transform
	_filmed()
	for n in 2:
		var car: Node3D = app.family[n]
		_put(app.family[1 - n], FAR + Vector3(12, 0, 0), -PI / 2)      # out of the way
		var places := _places()
		for place: String in places:
			var at: Transform3D = places[place]
			if place == "garage":        # there is no room to feel for the floor between the shelves
				car.go(app.family[1].home * car.SEAT.affine_inverse())
			else:
				_put(car, at.origin, at.basis.get_euler().y)
			await _stands(car, place)
		_cost(car)
		_shade(car)
		await _open_and_away(car)
	await _tidied()
	await _done()


# By x and z, facing along the street.
func _places() -> Dictionary:
	var land: RefCounted = app.terrain
	var east := Basis(Vector3.UP, -PI / 2)
	var terrace: float = land.zs[2]
	var out := {
		"drive": Transform3D(Basis(), Vector3(13.25, 0, 7.48)),
		"garage": Transform3D(),
		"street": Transform3D(east, Vector3(-2, 0, terrace + 1.6)),
		"kerb": Transform3D(east, Vector3(0, 0, terrace + land.KERB)),      # two wheels up
	}
	for id: String in ["moes", "school", "kwik", "plant"]:
		var lot: Dictionary = app.lots[app.index[id]]
		out[id] = Transform3D(east, Vector3(lot.entry.x, 0, land.zs[land._nearest(land.zs, lot.street)] + 1.6))
	var steepest := 0.0
	for z: float in land.zs:
		for x in range(int(land.xs[0]) + 6, int(land.xs[-1]) - 6):
			var rise := absf(land.height(x + 1.5, z) - land.height(x - 1.5, z)) / 3.0
			if rise > steepest:
				steepest = rise
				out["steepest hill"] = Transform3D(east, Vector3(x, 0, z))
	for x: float in land.xs:
		for z in range(int(land.zs[0]) + 6, int(land.zs[-1]) - 6):
			var rise := absf(land.height(x, z + 1.5) - land.height(x, z - 1.5)) / 3.0
			if rise > steepest:
				steepest = rise
				out["steepest hill"] = Transform3D(Basis(), Vector3(x, 0, z))
	out["200 m away"] = Transform3D(east, FAR)
	print("the steepest street rises %.1f in 100, at %s" % [steepest * 100, out["steepest hill"].origin])
	return out


func _put(car: Node3D, at: Vector3, yaw: float) -> void:
	var flat := Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, 0, at.z))
	car._feel(at.x, at.z, flat.basis, car._heights)
	var pose: Transform3D = car._ride(flat)
	_check(pose.is_finite(), "%s finds the ground at %.0f, %.0f" % [car.prop.name, at.x, at.z])
	if pose.is_finite():
		car.go(pose)
		car._show(0)


# The worst of what belongs to it, metres, and which. Asked of the physics itself, and of what is drawn.
func _lost(car: Node3D) -> Array:
	var worst := [0.0, ""]
	var says: Transform3D = car.global_transform * car.SEAT
	for one: Node3D in _rest:
		if not (one is CollisionObject3D and one in car.bodies or car.leaves.any(func(l: Hinge) -> bool: return l.part == one)):
			continue
		var wanted: Transform3D = says * _rest[one]
		var stands: Transform3D = one.global_transform
		if one is CollisionObject3D and one != car.base:   # what the base carries is asked. It touches nothing itself, and goes in the physics' own step
			stands = PhysicsServer3D.body_get_state(one.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM)
		for corner: Vector3 in [Vector3.ZERO, Vector3(1, 0, 0), Vector3(0, 0, 1)]:
			var off := (stands * corner).distance_to(wanted * corner)
			if off > worst[0]:
				worst = [off, String(one.name) + " of " + String(one.get_parent().name)]
	return worst


func _stands(car: Node3D, place: String) -> void:
	var title := "%s, %s" % [car.prop.name, place]
	var now := _lost(car)
	_check(now[0] < AWAY, "%s: in the same step all is there (%.4f m, %s)" % [title, now[0], now[1]])
	await _frames(4)
	now = _lost(car)
	_check(now[0] < AWAY, "%s: and stays (%.4f m, %s)" % [title, now[0], now[1]])
	if place != "garage" and place != "drive":
		_wheels_down(car, place)
	var behind: Vector3 = car._box.end.z * Vector3.BACK
	for metres: float in [3.0, 6.0]:
		var at: Vector3 = car.prop.global_transform * (behind + Vector3.BACK * metres)
		at.y = app.terrain.G + app.terrain.ground(at.x, at.z) if not car.HOME.has_point(Vector2(at.x, at.z)) else car._ground(at.x, at.z)
		player.spawn(at, car.prop.global_rotation.y)
		right.position = Vector3(.2, 1.1, -.2)
		left.position = Vector3(-.2, 1.1, -.2)
		await _frames(90)
		var up: bool = app.house.view.awake.has(car._room)
		var working := 0
		for w: Node in app.house.view._workers[car._room]:
			working += int(w.process_mode != Node.PROCESS_MODE_DISABLED)
		_check(up == (metres == 3.0) and working == (app.house.view._workers[car._room].size() if up else 0),
				"%s: %.0f m behind it %d of %d handles are awake" % [title, metres, working, app.house.view._workers[car._room].size()])
		if car.away:
			_drawn(car, "%s: from %.0f m" % [title, metres])
	player.spawn(car.prop.global_transform * Vector3(0, .1, car._box.end.z + 2.0), car.prop.global_rotation.y)
	await _frames(10)
	for leaf: Hinge in car.leaves:
		var most := rad_to_deg(leaf.high if leaf.high > -leaf.low else leaf.low)
		var up := await _by_hand(leaf, most * 1.05)
		var down := await _by_hand(leaf, 0.0)
		_check(absf(up.x - most) < 4.0 and leaf.body.freeze and absf(down.y) < .001, "%s: %s opens to %.1f of %.0f and latches (%.6f)" % [title, leaf.part.name, up.x, most, down.y])
	now = _lost(car)
	_check(now[0] < AWAY, "%s: all shut again, nothing is lost (%.4f m, %s)" % [title, now[0], now[1]])


# A hand takes a leaf by the edge, goes round to `degrees` and lets go. Its angle in the hand, and after.
func _by_hand(leaf: Hinge, degrees: float) -> Vector2:
	var edge := _edge(leaf)
	right.global_position = edge
	await _frames(3)
	squeezing[right] = true
	app.grabber.take(right, leaf)
	await _swing(right, leaf, edge, degrees - rad_to_deg(leaf.angle()), 30)
	var held := rad_to_deg(leaf.angle()) if leaf.holder else NAN
	await _grip(right, false)
	right.global_position += Vector3.UP
	await _frames(65)
	return Vector2(held, rad_to_deg(leaf.angle()))


# On its tyres: how far the lowest corner of each is off the ground under it.
func _wheels_down(car: Node3D, when: String) -> void:
	var line := ""
	var worst := 0.0
	var home: bool = not car.away
	for tyre: MeshInstance3D in car.tyres:
		var low := Vector3(0, INF, 0)
		var to := tyre.global_transform
		for p in tyre.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			var at := to * p
			if at.y < low.y:
				low = at
		var floor: float = car._ground(low.x, low.z)
		if home and car._one.sedan:
			floor = app.weather.fall.drive.floor_at(low.z)
		line += " %.4f" % (low.y - floor)
		worst = maxf(worst, absf(low.y - floor))
	_check(worst < (.001 if home else .03), "%s, %s: its tyres stand on the ground:%s" % [car.prop.name, when, line])


func _drawn(car: Node3D, title: String) -> void:
	var view: Node = app.house.view
	var off := ""
	for n: int in view._looks_of[car._room]:
		var node: Variant = view._nodes[n]
		if is_instance_valid(node) and (view._shown[n] == 0 or node.layers != view._layers[n]):
			off += " " + String(node.name)
	_check(off == "", "%s all %d drawings are on%s" % [title, view._looks_of[car._room].size(), off])


# Its lamps light the garage from in there only.
func _lamps(car: Node3D) -> void:
	var one: Node = car._one
	var room: Node3D = one.get_meta("room")
	var glow := func() -> Color: return app.house._room_glows.get(room, {}).get("car_headlights", Color.BLACK)
	one.toggle_headlights()
	var lit: Color = glow.call()
	_put(car, FAR, 0.0)
	var gone: Color = glow.call()
	car.go_home()
	var back: Color = glow.call()
	one.toggle_headlights()
	_check(lit != Color.BLACK and gone == Color.BLACK and back == lit and glow.call() == Color.BLACK,
			"%s: its lamps light its room at home %s, not from far away %s, and at home again %s" % [car.prop.name, lit, gone, back])


# The film has a sedan and a wagon of its own and hides these two. Nothing of them stays on the empty drive or on the
# garage floor, not even the shade that lay under them. After it they are back.
func _filmed() -> void:
	var before: Array = app.family.map(_seen)
	app.opening.pose(1486)               # the garage door goes up
	for n in 2:
		var left_over: Array = _seen(app.family[n]).map(func(part: Node) -> String: return String(part.name))
		_check(not before[n].is_empty() and left_over.is_empty(), "%s: in the film all %d drawings of it are gone %s" % [app.family[n].prop.name, before[n].size(), left_over])
	app.opening.hide()
	_check(app.family.map(_seen) == before, "after the film both cars are back")


# What is drawn of it, wherever it hangs.
func _seen(car: Node3D) -> Array:
	return ([car.prop] + car.prop.find_children("*", "VisualInstance3D", true, false) + car._one.find_children("*", "VisualInstance3D", true, false)).filter(
			func(part: Node3D) -> bool: return part.is_visible_in_tree())


# The shade lies on the road, as that is drawn, while the body leans over it.
func _shade(car: Node3D) -> void:
	car._lean(Vector3(.03, 0, .04))
	car.go(car.global_transform)
	var road: Transform3D = car.global_transform * (car.SEAT as Transform3D).translated(Vector3.UP * car._drawn_over(car.global_position.x, car.global_position.z))
	var off := 0.0
	var leans := INF
	for corner: Vector3 in [Vector3(1, 0, 2), Vector3(-1, 0, 2)]:
		off = maxf(off, (car.prop.get_node("shade under car").global_transform * corner).distance_to(road * corner))
		leans = minf(leans, (car.prop.global_transform * corner).distance_to(road * corner))
	_check(off < .001 and leans > .01, "%s: the body leans (%.3f m), the shade under it lies flat (%.4f m off)" % [car.prop.name, leans, off])
	car._lean(Vector3.ZERO)
	car.go(car.global_transform)


# A step of go(), all shut: a car that drives.
func _cost(car: Node3D) -> void:
	var poses: Array[Transform3D] = [car.global_transform, car.global_transform.translated_local(Vector3(0, 0, -.11))]
	var times := PackedInt64Array()
	for i in STEPS:
		var pose := poses[i % 2]
		var began := Time.get_ticks_usec()
		car.go(pose)
		times.append(Time.get_ticks_usec() - began)
	times.sort()
	print("GO %s median %d us, 95 of 100 under %d us, %d bodies" % [car.prop.name, times[STEPS / 2], times[STEPS * 95 / 100], car.bodies.size()])
	if OS.get_name() == "macOS":
		_check(times[STEPS / 2] <= 60, "%s: a step of go() takes %d us, at most 60" % [car.prop.name, times[STEPS / 2]])


# Put somewhere else with a door and the hood open: they are shut there, not flung round their hinges.
func _open_and_away(car: Node3D) -> void:
	var door: Hinge = car.leaves[0]
	for leaf: Hinge in [door, car._hood]:
		await _by_hand(leaf, 35.0 * signf(leaf.high + leaf.low))
	var open := [door.angle(), car._hood.angle(), car._straight]
	_put(car, Vector3(120, 0, FAR.z), -PI / 2)
	await _frames(30)
	var now := _lost(car)
	_check(absf(open[0]) > .5 and absf(open[1]) > .5 and open[2] == 1.0 and now[0] < AWAY and door.body.freeze and car._straight == 0.0,
			"%s: jumped away with a door and the hood open, all is shut there (%.4f m, %s)" % [car.prop.name, now[0], now[1]])


func _tidied() -> void:
	for car: Node3D in app.family:
		for leaf: Hinge in car.leaves:
			await _by_hand(leaf, 30.0 * signf(leaf.high + leaf.low))
		car.wheel.show_at(1.0)
		car._steer = -.4
		car.speed = 3.0
		car._lean(Vector3(.02, 0, .03))
		car.go(car.global_transform)
		car._show(.4)
	app.house.tidy()
	await _frames(10)
	for car: Node3D in app.family:
		var off: float = car.prop.global_position.distance_to(car.home.origin) + car.prop.global_basis.x.distance_to(car.home.basis.x) + car.prop.global_basis.z.distance_to(car.home.basis.z)
		_check(off < .001 and not car.away and car.speed == 0 and car.wheel.angle == 0, "%s is home again (%.5f m off)" % [car.prop.name, off])
		var now := _lost(car)
		_check(now[0] < .001, "with all that belongs to it, shut (%.4f m, %s)" % [now[0], now[1]])
		_wheels_down(car, "sent home")
