# Plants stand on the hill, clear of walls and front walks, and follow the weather. Run it in a window: a
# headless engine keeps no copies to look at, so it skips where they stand. A window also prints what
# they cost to draw from a few places, by hiding them and counting again.
extends Node

const Stock := preload("res://town/flora/stock.gd")
const Growth := preload("res://town/flora/growth.gd")
const Garden := preload("res://town/home/garden.gd")
# Where the park walks meet the pavement (roads.gd, _park_connectors).
const MOUTHS: Array[Rect2] = [Rect2(-16.1, 53.9, 3.1, 4.2), Rect2(51, 53.9, 5.1, 4.2),
	Rect2(-82.1, 132.1, 2.1, 3.8), Rect2(-30, 132.1, 2.1, 3.8), Rect2(-56.9, 100.9, 3.8, 2.1), Rect2(-56.9, 165, 3.8, 2.1),
	Rect2(223.9, 211.5, 2.1, 3), Rect2(296, 211.5, 2.1, 3), Rect2(259.5, 178.9, 3, 2.1), Rect2(259.5, 245, 3, 2.1)]
const TREES: Array[StringName] = [&"oak", &"maple", &"poplar", &"birch", &"pine", &"blossom", &"willow", &"cypress"]
const PLACES := {
	evergreen = [Vector3(14, 1.35, 20), Vector3(-60, 1.5, 17)], square = [Vector3(-34, 1.35, 92), Vector3(-62, 1.6, 70)],
	main = [Vector3(62, 1.5, 100), Vector3(62, 2.5, 150)], estates = [Vector3(-166, 1.5, 50), Vector3(-166, 2, -60)],
	lane = [Vector3(-210, 2.6, -112), Vector3(-180, 2, -112)], aerial = [Vector3(-200, 95, 300), Vector3(20, 0, 60)],
	corner = [Vector3(-26, 1.35, 21), Vector3(-19, -0.3, 12)], school = [Vector3(-60, 1.35, 22), Vector3(-45, 2, 0)],
}


func run(app: Node) -> void:
	await get_tree().process_frame
	var bad := 0
	var seen := DisplayServer.get_name() != "headless"
	var hollow := _inside_out()
	bad += _check(hollow.is_empty(), "every plant is right side out " + str(hollow))
	bad += _check(_hedge_joined(), "neighbouring hedge shadows meet at the foot and crown")
	var sawn := _sawn_off(app)
	bad += _check(sawn.is_empty(), "the leaves close over every limb " + str(sawn))
	var roots := [app.get_node("Street furniture/Town plants"), app.get_node("Grounds/Formal planting")]
	var land: RefCounted = app.terrain
	var trees := 0
	var plants := 0
	var floating := []
	var inside := []
	var blocking := []
	for root: Node3D in roots:
		bad += _check(not root.is_processing() and root.get_child_count() > 0, root.name + " is planted and idle")
		for patch in root.get_children():
			if not patch is MultiMeshInstance3D:
				continue
			var kind := StringName(str(patch.name).split(" ")[0])
			var copies: MultiMesh = patch.multimesh
			plants += copies.instance_count
			if kind not in TREES:
				continue
			trees += copies.instance_count
			if not seen:
				continue
			for i in copies.instance_count:
				var at := copies.get_instance_transform(i).origin
				var p := Vector2(at.x, at.z)
				if absf(at.y - land.G - land.height(p.x, p.y)) > 0.05:
					floating.append("%s %.1v" % [kind, at])
				for mouth in MOUTHS:
					if mouth.grow(0.4).has_point(p):
						blocking.append("%s in a park gate %.1v" % [kind, at])
				for lot: Dictionary in app.lots:
					if lot.rect.has_point(p):
						inside.append("%s in %s" % [kind, lot.id])
					var walk := Rect2(lot.entry.x - 1.3, minf(lot.entry.z, lot.street), 2.6, absf(lot.street - lot.entry.z))
					if walk.has_point(p):
						blocking.append("%s at %s" % [kind, lot.id])
	print("FLORA %d plants, %d of them trees" % [plants, trees])
	bad += _check(trees > 900, "a leafy town")
	if seen:
		bad += _check(floating.is_empty(), "every tree stands on the ground " + str(floating.slice(0, 5)))
		bad += _check(inside.is_empty(), "no tree grows in a building " + str(inside.slice(0, 5)))
		bad += _check(blocking.is_empty(), "front walks are clear " + str(blocking.slice(0, 5)))
	else:
		print("  skip  where the trees stand (needs a window)")
	app.weather.configure("snow", "winter")
	bad += _check(Stock.close.get_shader_parameter("season") == 3 and Stock.afar.get_shader_parameter("snow") > 0.5, "winter reaches both paints")
	app.weather.configure("clear", "summer")
	bad += _check(Stock.close.get_shader_parameter("season") == 0 and Stock.afar.get_shader_parameter("snow") == 0.0, "summer again")
	if seen:
		await _count(app, roots)
	print("FLORA ", "ok" if bad == 0 else "FAILED %d" % bad)
	get_tree().quit(1 if bad else 0)


# Godot draws the side of a triangle whose corners turn clockwise. Wood wound the other way still looks
# like a trunk from afar, but close up it is an open trough.
func _inside_out() -> Array:
	var bad := []
	Growth.prepare()
	for kind: String in Stock.VARIANTS:
		for fine: bool in [true, false]:
			var grown := Growth.new()
			grown.grow(StringName(kind), 0, fine)
			var wrong := {}
			var all := {}
			for f in range(0, grown.index.size(), 3):
				var a := grown.index[f]
				var way := (grown.points[grown.index[f + 2]] - grown.points[a]).cross(grown.points[grown.index[f + 1]] - grown.points[a])
				var part := snappedf(grown.paints[a].a, 0.1)
				if part > Growth.NEEDLE and part != Growth.BARK:
					continue      # blades and petals have two sides
				all[part] = all.get(part, 0) + 1
				if way.dot(grown.normals[a]) < 0.0:
					wrong[part] = wrong.get(part, 0) + 1
			for part: float in wrong:
				if wrong[part] > all[part] * 0.15:      # a few coarse hems lean past their own shading
					bad.append([kind, "fine" if fine else "plain", part, wrong[part], all[part]])
	return bad


# A limb that runs straight into a big smooth lobe looks sawn off. Follow the edges of its bark: wherever one goes in, a puff
# has to sit there and stand out of the leaves, or there is only a dot on the lobe.
func _sawn_off(app: Node) -> Array:
	var bad := []
	Growth.prepare()
	for kind: StringName in TREES + ([&"magnolia"] as Array[StringName]):
		if kind == &"pine" or kind == &"cypress":
			continue      # needles hang down over the one, and the other is clipped
		for variant: int in Stock.VARIANTS[kind]:
			var grown := Growth.new()
			grown._rng.seed = hash([kind, variant])
			grown.call("_" + kind, variant)
			grown._close_over()
			bad.append_array(_cut_limbs(grown, "%s %d" % [kind, variant]))
	for label: String in Garden.KEPT_TREES:      # 742's own, on their old limbs
		var yard: Node = app.house.get_node("back-yard")
		var grown: Growth = Garden._regrow(StringName(label), yard.get_node(label), yard.get_node(label + " trunk"), Garden.KEPT_TREES[label])
		bad.append_array(_cut_limbs(grown, label))
	return bad


func _cut_limbs(grown: Growth, label: String) -> Array:
	var crown := grown._lobes.filter(func(lobe: Array) -> bool: return lobe[2] != Growth.DEEP and lobe[3].a < 0.3)
	var puffs := []      # where, how big, and how far the side of it that shows most stands out of the leaves
	for lobe: Array in grown._lobes:
		if lobe[2] == Growth.DEEP:
			var shape: Transform3D = lobe[0]
			var out := 0.0
			for p: Vector3 in Growth._balls[Vector2i(1, lobe[1])][0]:
				out = maxf(out, _clear(crown, shape * p, out))
			puffs.append([shape.origin, shape.basis.x.length(), out])
	var ends := 0
	var cut := 0
	for e in grown._along.size() / 2:
		var a := grown.points[grown._along[e * 2]]
		var b := grown.points[grown._along[e * 2 + 1]]
		var steps := ceili(a.distance_to(b) / 0.02)
		var open := false
		for k in steps + 1:
			var p := a.lerp(b, float(k) / steps)
			var free := _clear(crown, p, 0.0) > 0.0
			if open and not free:
				ends += 1
				cut += int(not puffs.any(func(puff: Array) -> bool: return puff[2] > 0.05 and puff[0].distance_to(p) < puff[1] * 1.3))
			open = free
	print("  limbs of %s: %d edges go in, %d of them bare, %d puffs" % [label, ends, cut, puffs.size()])
	return [[label, cut, ends]] if ends < 9 or cut > ends * 0.1 else []


# How far a point lies outside the leaves, or something below `least` if it is nearer than that.
func _clear(crown: Array, at: Vector3, least: float) -> float:
	var free := INF
	for lobe: Array in crown:
		var shape: Transform3D = lobe[0]
		if shape.origin.distance_to(at) > Growth._reach(shape) * 1.04 + minf(free, 0.5):
			continue
		var way := shape.affine_inverse() * at
		free = minf(free, (way.length() - Growth._bulge(lobe[1], way.normalized())) * Growth._least(shape))
		if free <= least:
			return least
	return minf(free, 0.5)


# The plain copy casts shadows even close up. Probe both ends of a one-metre
# section where they meet the next, just above the ground and near the top.
func _hedge_joined() -> bool:
	var hedge := Growth.new()
	hedge.grow(&"hedge", 0, false)
	for x: float in [-0.5, 0.5]:
		for y: float in [0.01, 0.8]:
			var hit := false
			for i in range(0, hedge.index.size(), 3):
				var a := hedge.points[hedge.index[i]]
				var b := hedge.points[hedge.index[i + 1]]
				var c := hedge.points[hedge.index[i + 2]]
				if Geometry3D.ray_intersects_triangle(Vector3(x, y, 1), Vector3.FORWARD, a, b, c) != null:
					hit = true
					break
			if not hit:
				return false
	return true


func _count(app: Node, roots: Array) -> void:
	var camera := Camera3D.new()
	camera.far = 1700
	add_child(camera)
	camera.make_current()
	for place: String in PLACES:
		var eye: Vector3 = PLACES[place][0]
		var look: Vector3 = PLACES[place][1]
		eye.y += app.terrain.height(eye.x, eye.z)
		look.y += app.terrain.height(look.x, look.z)
		camera.look_at_from_position(eye, look)
		app.player.spawn(Vector3(eye.x, app.roads.floor + app.terrain.height(eye.x, eye.z), eye.z), 0.0)
		app.house.view.look(camera)
		app.house.view.settle()
		var counts := []
		for state in ["all", "no small", "no close", "no shadow", "none"]:
			for root: Node3D in roots:
				root.visible = state != "none"
				for patch: GeometryInstance3D in root.get_children():
					var small := StringName(str(patch.name).split(" ")[0]) in Stock.SMALL
					if patch is MultiMeshInstance3D:
						patch.visible = state == "all" or state == "no small" and not small
					else:
						patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if state == "no shadow" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			for i in 6:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			counts.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		for root: Node3D in roots:
			root.visible = true
			for patch: GeometryInstance3D in root.get_children():
				patch.visible = true
				if patch is MeshInstance3D:
					patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		print("DRAWS %s: with plants %d, no small ones %d, no close ones %d, no shadows %d, without %d" % ([place] + counts))


func _check(ok: bool, what: String) -> int:
	print("  ", "ok   " if ok else "FAIL ", what)
	return 0 if ok else 1
