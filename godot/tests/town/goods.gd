# The market's loose goods, its racks and the opening's sacks.
# --pc-detail --run-shot-script res://tests/town/goods.gd
extends Node

const Sack := preload("res://town/grocer/sack.gd")
const Rack := preload("res://town/grocer/rack.gd")
const INSIDE := Vector3(98.4, -.34, 81.9)
const STREET := Vector3(99, -.34, 96)
var _app: Node
var _hand: XRController3D
var _down := false
var _checks := 0
var _failed := 0


func run(app: Node) -> void:
	_app = app
	_hand = app.player.right
	var goods: Node3D = app.get_node("Groceries/Market goods")
	var saved: Callable = app.grabber.squeeze
	app.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return _down and c == _hand
	app.player.spawn(STREET, 0)
	await _frames(20)
	_check(goods.items.all(func(i: Carried) -> bool: return i.body.process_mode == PROCESS_MODE_DISABLED),
			"%d goods rest while nobody is in the shop" % goods.items.size())
	app.player.spawn(INSIDE, 0)
	await _frames(20)
	_check(goods.items.all(func(i: Carried) -> bool: return i.can_process() and i.body.freeze), "they wake in place")
	for item: Carried in goods.items:
		var give := _give(item)
		if give:
			_check(not give.is_physics_processing(), "an untouched sack costs nothing")
			_check(_floored(item.looks.mesh), "a sack has a bottom inside")

	var sack := _find(goods, "Market sack 1")
	var look := sack.looks as MeshInstance3D
	var home := look.transform
	await _carry(sack, Vector3(.25, .35, .75))
	_check(sack.body.global_position.distance_to(goods.to_global(home.origin)) > .4, "a sack leaves the counter in a hand")
	var fell := 0.
	_down = false
	for i in 90:
		await _frames(1)
		fell = maxf(fell, look.get_blend_shape_value(Sack.SETTLE))
	_check(sack.holder == null and fell > .3, "it gives as it lands, by %.2f" % fell)
	await _frames(400)
	_check(not _give(sack).is_physics_processing() and is_zero_approx(look.get_blend_shape_value(Sack.SETTLE)),
			"the paper comes to rest and stops working")

	var fruit := _find(goods, "Orange")
	var crate := fruit.body.global_position
	app.player.spawn(Vector3(105.1, -.34, crate.z), -PI / 2)
	await _frames(10)
	await _carry(fruit, Vector3(-.3, .3, 0))
	_check(fruit.body.global_position.distance_to(crate) > .3, "fruit comes off its pile")
	_down = false
	await _frames(120)

	# Tipped out on its head, nothing in it may go through the floor.
	sack.body.global_transform = Transform3D(Basis(Vector3.BACK, PI), INSIDE + Vector3(.8, .7, 0))
	sack.body.sleeping = false
	await _frames(300)
	var low := INF
	for p: Vector3 in look.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		low = minf(low, sack.body.to_global(p).y)
	_check(low > INSIDE.y - .012, "its groceries stay above the floor, by %.3f" % (low - INSIDE.y))
	var pop := _find(goods, "Pop bottle")
	pop.shatter()
	await _frames(60)

	await _racks(goods)

	# The film lays the counter out again without touching the player's things.
	var where := sack.body.global_transform
	var pilot: Node = app.get_node("Opening")
	pilot.begin(true)
	pilot.pose(700)
	await _frames(3)
	_check(pilot.active, "the film starts")
	_check(not look.visible and goods._doubles.any(func(d: Node3D) -> bool: return d.visible and d.transform.is_equal_approx(home)),
			"a double stands at the till")
	_check(not pop._shards.visible, "broken glass stays out of the shot")
	_trolley(pilot)
	_passing(pilot, goods)
	pilot.finish()
	await _frames(3)
	_check(look.visible and goods._doubles.is_empty() and sack.body.global_transform.is_equal_approx(where),
			"the player's sack is still where it fell")
	_check(pop._shards.visible and not pop.looks.visible, "the broken bottle is still broken")
	app.house.tidy()
	await _frames(30)
	_check(look.transform.is_equal_approx(home) and fruit.body.global_position.is_equal_approx(crate) and sack.body.freeze,
			"tidying puts them back")
	_check(goods.items.all(func(i: Carried) -> bool: return not i.has_place or not _shadowed(i)), "and the racks are back in shade")
	app.player.spawn(STREET, 0)
	await _frames(20)
	_check(goods.items.all(func(i: Carried) -> bool: return i.body.process_mode == PROCESS_MODE_DISABLED), "and they rest again")
	app.grabber.squeeze = saved
	print("GOODS TOTAL ", "FAIL" if _failed else "PASS", " checks=", _checks, " failures=", _failed)
	if _failed:
		push_error("GOODS FAIL %d checks" % _failed)
		get_tree().quit(1)
		await get_tree().create_timer(60.).timeout


func _racks(goods: Node) -> void:
	_app.player.spawn(Vector3(94., -.34, 82.1), 0)
	await _frames(10)
	var row: Node = goods.get_node("Pegs 0")
	_check(not row.is_physics_processing(), "hanging packets cost nothing at rest")
	var bag := _find(goods, "Packet 2")
	var hook := bag.body.global_transform
	# Slowly through the row, below the speed that knocks a thing down.
	var most := 0.
	_down = false
	for i in 90:
		_hand.global_position = hook.origin + Vector3(-.45 + i * .01, -.16, .03)
		await _frames(1)
		most = maxf(most, bag.looks.global_basis.y.angle_to(hook.basis.y))
	_check(most > .02 and most < .5, "a hand sets a packet swinging, by %.1f degrees" % rad_to_deg(most))
	_hand.global_position = hook.origin + Vector3(1.2, -.5, .9)
	await _frames(420)
	_check(not row.is_physics_processing() and bag.looks.global_transform.is_equal_approx(hook), "it hangs still again and stops working")
	await _carry(bag, Vector3(.1, -.1, .5))
	_check(bag.body.global_position.distance_to(hook.origin) > .3, "a packet comes off its peg")
	_check(_shadowed(bag), "and casts a shadow in the hand")
	var out := _hand.global_position
	for i in 40:
		_hand.global_position = out - Vector3(.1, -.1, .5) * (i + 1) / 40.
		await _frames(1)
	await _frames(6)
	_down = false
	await _frames(240)
	_check(bag.body.freeze and bag.body.global_transform.is_equal_approx(hook) and not _shadowed(bag), "and goes back on it, into the rack's shade")
	_welded()
	var copy := _find(goods, "Magazine 1")
	var tray := copy.body.global_position
	await _carry(copy, Vector3(0, .3, .5))
	_check(copy.body.global_position.distance_to(tray) > .4, "a magazine lifts out of the tray")
	_down = false
	await _frames(120)


# Looking down on a bag, there is no gap between its strip and its front.
func _welded() -> void:
	for line in Rack.PEGS:
		var b := Rack.new()
		b.packet_of(line)
		var thick := 0.
		for p in b._points:
			if p.y > -.037 or p.y < -.036 - [.196, .176, .186][line % 3]:
				thick = maxf(thick, absf(p.z))
		_check(thick < .002, "packet %d is pressed flat at both ends, to %.1f mm" % [line, thick * 2000])


func _shadowed(item: Carried) -> bool:
	return item.looks.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# The packets swing by the clock alone, a degree or two, and nothing but the clock moves them.
func _passing(pilot: Node, goods: Node) -> void:
	var row: Node = goods.get_node("Pegs 0")
	var most := 0.
	for frame in range(647, 747):
		pilot.pose(frame)
		for i in row.shown.size():
			most = maxf(most, row.shown[i].transform.basis.y.angle_to(row._home(i).basis.y))
	_check(most > deg_to_rad(.8) and most < deg_to_rad(3.5), "packets stir as the camera passes, by %.1f degrees" % rad_to_deg(most))
	pilot.pose(690)
	var once: Transform3D = row.shown[3].transform
	pilot.pose(730)
	pilot.pose(690)
	_check(once == row.shown[3].transform, "and look the same after a seek")


# Blend the corners as the graphics do. No paper may cross the wire, its
# neighbour or the shelf, and any frame must look the same on a second visit.
func _trolley(pilot: Node) -> void:
	var bags: Array[MeshInstance3D] = [pilot._cart.get_node("Trolley"), pilot._cart.get_node("Second bag")]
	var rest := []
	for bag in bags:
		var data := bag.mesh.surface_get_arrays(0)
		var targets := (bag.mesh as ArrayMesh).surface_get_blend_shape_arrays(0)
		rest.append([data[Mesh.ARRAY_VERTEX], data[Mesh.ARRAY_COLOR], targets.map(func(t: Array): return t[Mesh.ARRAY_VERTEX])])
	var clear := true
	var landed := true
	var deepest := 0.
	for frame in range(747, 839):
		pilot.pose(frame)
		var edge := [-INF, INF]
		for k in 2:
			var weights := range(4).map(func(s: int): return bags[k].get_blend_shape_value(s))
			var points: PackedVector3Array = rest[k][0]
			var colors: PackedColorArray = rest[k][1]
			var low := INF
			for i in range(0, points.size(), 2):
				if colors[i].a > .5:
					continue
				var p := points[i] + bags[k].position
				for s in 4:
					p += (rest[k][2][s][i] - points[i]) * weights[s]
				low = minf(low, p.y)
				if p.y < 1.01:
					clear = clear and absf(p.x) < .477 and absf(p.z) < .335
				edge[k] = maxf(edge[0], p.x) if k == 0 else minf(edge[1], p.x)
			if k == 0 or frame >= 774:
				landed = landed and absf(low - .524) < .004
		clear = clear and edge[0] < edge[1]
		deepest = maxf(deepest, bags[1].get_blend_shape_value(Sack.SETTLE))
	_check(clear, "neither sack touches the wire or the other")
	_check(landed, "both stand on the shelf")
	_check(deepest > .6, "the second sack folds on impact, by %.2f" % deepest)
	pilot.pose(777)
	var once := bags[1].get_blend_shape_value(Sack.HOP)
	pilot.pose(830)
	pilot.pose(777)
	_check(once == bags[1].get_blend_shape_value(Sack.HOP), "a seek gives the same frame")


# The highest sheet under the middle of the mouth that faces up at whoever looks in.
func _floored(mesh: Mesh) -> bool:
	var faces := mesh.get_faces()
	for i in range(0, faces.size(), 3):
		var flat := maxf(maxf(faces[i].y, faces[i + 1].y), faces[i + 2].y) < .03
		if flat and (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).y > 1e-5:
			return true
	return false


func _give(item: Carried) -> Node:
	for child in item.body.get_children():
		if child is Sack.Give:
			return child
	return null


func _find(goods: Node, label: String) -> Carried:
	for item: Carried in goods.items:
		if item.looks.name.begins_with(label):
			return item
	return null


func _carry(item: Carried, by: Vector3) -> void:
	_down = false
	var at := item.body.to_global(item.box.get_center() + Vector3.UP * item.box.size.y * .3)
	_hand.global_position = at + Vector3.UP * .25
	await _frames(6)
	for i in 12:
		_hand.global_position = at + Vector3.UP * .25 * (1 - i / 11.)
		await _frames(1)
	_down = true
	await _frames(6)
	_check(item.holder == _hand, "hand takes " + item.looks.name)
	for i in 30:
		_hand.global_position = at + by * (i + 1) / 30.
		await _frames(1)
	await _frames(4)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
	print("GOODS ", "PASS " if ok else "FAIL ", label)
