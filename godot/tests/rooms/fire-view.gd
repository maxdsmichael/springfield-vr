# Not a room: what is seen of a fire (lib/blaze_view.gd). Its copies, lamps and voices are made at boot, and
# there are never more of them. A fire burns the same however much of it is drawn, and Tidy takes all of it
# away. The front door is burnt for it, from the hall. Run it alone with `--room fire-view`.
extends RefCounted

const STEP := 1.0 / 72.0
const SECONDS := 16
var t: Node
var house: Node
var blaze: Node
var view: Node
var _drawn := 0    # the most copies of flames that were seen at once, and the most lamps that shone
var _shone := 0


func run(tests: Node) -> void:
	t = tests
	house = t.app.house
	blaze = Fire.blaze
	view = blaze.view
	t.check("with nothing alight the fire's view sleeps and draws nothing", _asleep())
	var camera := Camera3D.new()
	t.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(Vector3(5.6, 1.6, 2.4), Vector3(5.6, 0.8, 5.2))
	await t._frames(3)
	house.view.settle()
	t.check("the front hall is drawn", house.view.drawn.has("room front-hall"))
	await _candle()
	await _puff()
	await _unseen(camera)
	await _pools()
	await _dries()
	await _smoulders()
	await _glow()
	t.app.head.make_current()
	camera.queue_free()
	await t._frames(2)


func _asleep() -> bool:
	return not view.is_processing() and view._nodes.all(func(n: Node3D) -> bool: return not n.visible) \
			and view._lamps.all(func(l: Object) -> bool: return not l.light.visible) and view._voices.all(func(v: Object) -> bool: return not v.player.playing)


func _copies() -> int:
	return view._used[0].count(1) + view._used[1].count(1)


func _candle() -> void:
	var f := Fire.Flame.new()
	f.at = Vector3(5.6, 1.2, 3.6)
	f.tall = 0.03
	f.wide = 0.012
	f.gas = 0.35
	Fire.light(f)
	await t._frames(8)
	t.check("a candle that is lit wakes it, and has one flame", view.is_processing() and _copies() == 1 and view._nodes[0].visible)
	Fire.put_out(f)
	await t._frames(72)
	t.check("a second after it is blown out the view sleeps again", _asleep())


func _puff() -> void:
	var at := Vector3(5.6, 1.4, 3.4)
	Fire.spawn_puff(t.app, at, Color(0.92, 0.95, 0.98), 0.05, 0.3, 0.5)
	await t._frames(3)
	var near: Array = view.puffs_near(at, 0.2)
	t.check("a puff that something asks for is in the air, in its colour and size",
			near.size() == 1 and near[0].colour.is_equal_approx(Color(0.92, 0.95, 0.98)) and is_equal_approx(near[0].radius, 0.05))
	await t._frames(60)
	t.check("and is over in its time", view.puffs_near(at, 1.0).is_empty() and _asleep())


# Lights the front door at its foot and lets it burn, with that many copies to draw it by. Only the fire
# and its view move meanwhile, and the Blaze's dice fall the same way each time. Returns how many patches
# burnt and what was left of them all, second by second.
func _burn_door(tongues: int, bunches: int, seconds := SECONDS) -> Array:
	view.most[0] = tongues
	view.most[1] = bunches
	blaze._dice.seed = 1
	for turn: String in ["now", "_muster_began", "_mustered", "_next", "_next_cooling", "_next_group"]:   # whose turn it is
		blaze.set(turn, 0)
	var ray := PhysicsRayQueryParameters3D.create(Vector3(5.65, 0.4, 4.9), Vector3(5.65, 0.4, 5.6))
	var hit: Dictionary = t.get_viewport().find_world_3d().direct_space_state.intersect_ray(ray)
	blaze.strike(hit.position, hit.normal, 0.3, 1600.0, 0.4, hit.collider, hit.shape)
	_drawn = 0
	_shone = 0
	var story := []
	for second in seconds:
		for i in 72:
			blaze._physics_process(STEP)
			view._process(STEP)
			_drawn = maxi(_drawn, _copies())
			_shone = maxi(_shone, view._lamps.filter(func(l: Object) -> bool: return l.light.visible).size())
		var left := 0.0
		for skin: Object in blaze.all_skins():
			for cell: Object in skin.cells.values():
				left += cell.fuel
		story.append([blaze.flames.size(), left])
	return story


# A room that is not drawn has its things on no layer. What burns in it then, with the door shut and nobody
# looking, is black all the same for whoever comes in.
func _unseen(camera: Camera3D) -> void:
	var stood := camera.global_transform
	camera.look_at_from_position(Vector3(5.6, 1.6, 8.0), Vector3(5.6, 1.6, 20.0))   # out on the porch
	await t._frames(3)
	house.view.settle()
	var hidden: bool = not house.view.drawn.has("room front-hall")
	_burn_door(view.most[0], view.most[1], 4)
	camera.global_transform = stood
	await t._frames(3)
	house.view.settle()
	var black := house.get_node("front-hall").find_children("Burn", "MeshInstance3D", true, false)
	t.check("what burns while its room is not drawn is black when one comes in (%d things)" % black.size(),
			hidden and not black.is_empty() and black.all(func(m: MeshInstance3D) -> bool: return m.layers & 0x7ffff != 0))
	var lists: Array = house.view._groups.values()
	t.check("and is drawn from then on wherever the thing itself is", black.all(func(m: MeshInstance3D) -> bool:
		var under: int = m.get_parent().get_meta("room_view", -1)   # what the room draws in one piece is in no list
		var its := lists.filter(func(list: Variant) -> bool: return under in list)
		return m.has_meta("room_view") and (its.is_empty() or its == lists.filter(func(list: Variant) -> bool: return m.get_meta("room_view") in list))))
	house.tidy()
	await t._frames(4)


func _pools() -> void:
	var most: PackedInt32Array = view.most.duplicate()
	var nodes := t.get_tree().get_node_count()
	var charred: int = house.find_children("Burn", "MeshInstance3D", true, false).size()
	var whole := _burn_door(most[0], most[1])
	charred = house.find_children("Burn", "MeshInstance3D", true, false).size() - charred
	t.check("the front door burns (%d patches after %d s, %d copies)" % [whole[-1][0], SECONDS, _drawn], whole[-1][0] > 8 and _drawn > 4)
	t.check("a fire makes no node but the black on what it burns (%d)" % charred, t.get_tree().get_node_count() == nodes + charred)
	t.check("no more lamps shine than there are (%d)" % _shone, _shone > 0 and _shone <= view._lamps.size())
	t.check("it smokes", not view.puffs_near(Vector3(5.65, 1.4, 5.0), 1.5).is_empty())
	house.tidy()
	t.check("Tidy takes away the flames, the smoke, the light and the black at once",
			blaze.only_shut() and _copies() == 0 and view.puffs_near(Vector3(5.65, 1.4, 5.0), 4.0).is_empty()
			and view._lamps.all(func(l: Object) -> bool: return not l.light.visible) and blaze.skins.is_empty())
	await t._frames(4)
	t.check("and then the view sleeps", _asleep())
	nodes = t.get_tree().get_node_count()
	var few := _burn_door(2, 2)
	t.check("with four copies no more than four are drawn (%d)" % _drawn, _drawn > 0 and _drawn <= 4)
	t.check("and the door burns exactly as before (%s, %s)" % [whole[-1], few[-1]], few == whole)
	t.check("a second fire makes no node at all", t.get_tree().get_node_count() == nodes)
	t.check("and smokes like the first", not view.puffs_near(Vector3(5.65, 1.4, 5.0), 1.5).is_empty())
	view.most = most
	house.tidy()
	await t._frames(4)


# Wood stays wet for many minutes. There is nothing to see of that, so nothing is looked at.
func _dries() -> void:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(5.65, 0.8, 4.9), Vector3(5.65, 0.8, 5.6))
	var hit: Dictionary = t.get_viewport().find_world_3d().direct_space_state.intersect_ray(ray)
	var took := Fire.wet(hit.position, hit.normal, 0.3, 0.1, hit.collider, hit.shape)
	await t._frames(100)
	t.check("while the wet door dries the view sleeps (%.4f L)" % took, took > 0.0 and not blaze.cooling.is_empty() and _asleep())
	house.tidy()
	await t._frames(4)


# Heat without a flame: it smokes before it burns. Cold again, all of it sleeps, by itself.
func _smoulders() -> void:
	var at := Vector3(5.65, 0.8, 4.9)
	var hit: Dictionary = t.get_viewport().find_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.BACK * 0.7))
	var smokes := func() -> bool: return not view.puffs_near(hit.position, 1.0).is_empty()
	t.check("no smoke there yet", not smokes.call())
	for i in 72 * 40:
		Fire.heat(hit, 25.0, STEP, 0.3)
		blaze._physics_process(STEP)
		view._process(STEP)
		if smokes.call():
			break
	t.check("wood in the heat smokes before there is a flame", smokes.call() and blaze.only_shut())
	for i in 72 * 900:
		if not blaze.is_physics_processing():
			break
		blaze._physics_process(STEP)
	for i in 72 * 20:   # the last of the smoke
		view._process(STEP)
	await t._frames(4)
	t.check("left alone it cools, and then the fire and its view sleep", not blaze.is_physics_processing() and _asleep())
	house.tidy()
	await t._frames(4)


# With its lamps off the hall is painted in the light of the fire, and as it was when the fire is out.
func _glow() -> void:
	var hall: Node3D = house.get_node("front-hall")
	var paint := (hall.find_child("wall*", true, false) as MeshInstance3D).get_surface_override_material(0) as BaseMaterial3D
	house.light(hall, false)
	var dark := paint.albedo_color
	_burn_door(view.most[0], view.most[1], 6)
	var lit := paint.albedo_color
	t.check("in a dark hall the fire lights the walls (%.2f to %.2f)" % [dark.v, lit.v], lit.r > dark.r + 0.02 and view._glows.has("front-hall"))
	for f: Fire.Flame in blaze.flames.duplicate():
		blaze.put_out(f)
	for i in 72 * 3:
		blaze._physics_process(STEP)
		view._process(STEP)
	t.check("and with the fire out they are as dark as before", paint.albedo_color.is_equal_approx(dark) and view._glows.is_empty()
			and not house._room_glows.get(hall, {}).has("fire"))
	house.light(hall, true)
	house.tidy()
	await t._frames(4)
	t.check("nothing of it is left", _asleep() and blaze.only_shut())
