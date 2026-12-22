# A local hot shower clouds its own glass. A towel works at the point
# pinched by the hand, even when its hanging centre is below the mirror.
extends RefCounted

const ROOM := "parents-bathroom"


func run(t: Node) -> void:
	var cabinet: Node
	var other: Node
	var tap: Node
	for b: Node in t.app.house.behaviours:
		if not b.has_meta("room"):
			continue
		var room: String = b.get_meta("room").name
		if b.get_script().resource_path.ends_with("/mirror_cabinet.gd"):
			if room == ROOM:
				cabinet = b
			elif room == "bathroom":
				other = b
		elif room == ROOM and "diverter" in b and b.diverter:
			tap = b
	t.check("the two cabinets and overhead shower are installed", cabinet and other and tap)
	if not cabinet or not other or not tap:
		return
	var glass: Node = cabinet.mirror
	var next: Node = other.mirror
	var hz := Engine.physics_ticks_per_second
	var hot: Knob = t._holdable("moving tap hot", ROOM)
	if not Settings.pc_detail:
		hot.turn_to(hot.high)
		hot.turned.emit(1)
		await t._frames(hz / 2)
		t.check("the standard mirror still steams up with a hot tap (%.3f)" % glass.steam_level,
				not glass._bath_steam and glass.steam_level > .05)
		tap.run(false)
		return
	t.check("both dry mirrors start with the condensation clocks stopped", glass._bath_steam and next._bath_steam
			and not glass.is_physics_processing() and not next.is_physics_processing())
	var cold: Knob = t._holdable("moving tap cold", ROOM)
	cold.turn_to(cold.high)
	cold.turned.emit(1)
	tap.diverter.set_offset(tap.diverter.high)
	tap._sync_shower(false)
	await t._frames(hz * 3)
	t.check("a cold shower leaves the glass clear", tap.showering() and tap.water.flow > .9
			and is_zero_approx(glass.steam_level) and not glass._fog_quad.visible)
	tap.run(false)
	hot.turn_to(hot.high)
	hot.turned.emit(1)
	tap.diverter.set_offset(tap.diverter.high)
	tap._sync_shower(false)
	await t._frames(hz / 3)
	t.check("the first cold water in the hot line gives no instant steam", glass.steam_level < .01)
	await t._frames(hz * 7)
	print("MIRROR TEST shower=%.3f humidity=%.3f glass=%.3f" % [tap.steam_output(), glass._humidity, glass.steam_level])
	t.check("warm spray mists the glass (%.3f)" % glass.steam_level,
			tap.showering() and glass.steam_level > .18 and glass._fog_quad.visible)
	t.check("the other bathroom stays dry and asleep", next.steam_level == 0.0 and not next.is_physics_processing())

	var centre: Vector3 = glass._mirror_origin
	var normal: Vector3 = glass._mirror_normal
	var beside: Vector3 = glass._mirror_u * .15
	glass.add_lipstick_point(centre + beside, 7)
	glass.add_lipstick_point(centre, 7)
	glass.add_lipstick_point(centre - beside, 7)
	t.check("a wipe from behind the cabinet cannot clear a mark", not glass.wipe_at(centre - normal * .05))
	await t._carry(t.left, centre + normal * .28 - Hands.PALM)
	await t._go(t.left, centre + normal * .035 - Hands.PALM, 18)
	await t._frames(6)
	var wiped := _middle(glass)
	t.check("the bare palm clears a patch (%.3f) and breaks the lipstick line into two" % wiped,
			wiped < .11 and glass.stroke_points_count == 2 and glass._strokes.size() == 2)
	await t._go(t.left, centre + normal * .3, 10)
	await t._frames(hz)
	t.check("steam fills in a wiped patch while the shower runs", _middle(glass) > wiped + .08)
	tap.run(false)
	await t._frames(hz / 2)
	t.check("damp air lingers after shutoff", glass._humidity > .15 and glass._fog_quad.visible)

	# Empty the bath and let the longer cooling interval pass off the clock.
	tap.basins[0].tidy()
	tap.tidy()
	await t._frames(hz / 2)
	for i in 60:
		glass._physics_process(1.0)
	t.check("the glass clears and sleeps without losing the remaining lipstick",
			glass.steam_level == 0.0 and not glass._fog_quad.visible and glass.stroke_points_count == 2
			and not glass.is_physics_processing())
	var camera := Camera3D.new()
	t.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(centre + normal * .8, centre)
	await t._go(t.left, centre + beside + normal * .035 - Hands.PALM)
	await t._frames(8)
	t.check("the remaining lipstick can be wiped off dry glass without waking the steam clock",
			glass.active_reflection and glass.stroke_points_count == 1 and not glass.is_physics_processing())
	await t._go(t.left, centre + normal * .3)
	t.app.head.make_current()
	camera.queue_free()
	glass.tidy()
	glass.add_mist_patch(centre)
	await t._frames(5)
	t.check("a spray patch also wakes a dry mirror", glass.steam_level > 0.01 and glass._fog_quad.visible)
	glass.tidy()
	await t._go(t.left, Vector3(2, 1.5, -2), 10)
	glass._fill_fog_uniformly(.84)
	var wet := await _wipe_with(t, glass, "moving coral towel", true)
	var dry := await _wipe_with(t, glass, "moving lilac towel", false)
	print("MIRROR TEST hand=%.3f wet=%.3f dry=%.3f" % [wiped, wet, dry])
	t.check("a damp towel leaves a haze (%.3f) and a dry one clears it (%.3f)" % [wet, dry],
			wet > .12 and wet < .54 and dry < .05)
	glass.wipe_at(centre, .08, .34)
	t.check("a damp pass cannot put haze back on a clear patch", _middle(glass) <= dry)
	await _folded_wipe(t, glass)
	t.app.house.tidy()
	await t._frames(8)
	t.check("Tidy leaves no lingering steam, uploads, strokes or active clock", glass.steam_level == 0.0
			and glass._humidity == 0.0 and not glass._fog_dirty and not glass._fog_quad.visible
			and glass.stroke_points_count == 0 and not glass.is_physics_processing())

	var basin: Knob = t._holdable("moving tap vanity hot", ROOM)
	basin.turn_to(basin.high)
	basin.turned.emit(1)
	await t._frames(hz * 7)
	print("MIRROR TEST sink humidity=%.3f glass=%.3f" % [glass._humidity, glass.steam_level])
	t.check("a hot basin mists the mirror much more slowly than the shower",
			glass._humidity > .2 and glass._humidity < .4 and glass.steam_level > .04 and glass.steam_level < .3)
	t.app.house.tidy()
	await t._frames(10)


func _middle(glass: Node) -> float:
	var edge: int = glass.FOG_RES
	return glass._fog_px[(edge / 2) * edge + edge / 2]


func _folded_wipe(t: Node, glass: Node) -> void:
	var stack: Carried = t._holdable("Loose clean washcloths", ROOM)
	var centre: Vector3 = glass._mirror_origin
	var normal: Vector3 = glass._mirror_normal
	var start := centre + normal * .37
	await t._carry(t.left, start)
	stack.body.freeze = true
	stack.body.global_transform = Transform3D(Basis.IDENTITY, start - stack.box.get_center())
	await t._grip(t.left, true)
	glass._fill_fog_uniformly(.86)
	await t._go(t.left, centre + normal * (stack.box.size.x * .5 + .026), 24)
	await t._frames(5)
	var gap := (stack.body.global_transform * stack.box.get_center() - centre).dot(normal)
	print("MIRROR TEST stack held=%s gap=%.3f half=%.3f fog=%.3f" % [stack.holder == t.left, gap, stack.box.size.x * .5, _middle(glass)])
	t.check("the front of the washcloth stack wipes while its centre is clear",
			stack.holder == t.left and gap > .075 and _middle(glass) < .08)
	await t._go(t.left, start)
	await t._grip(t.left, false)


func _wipe_with(t: Node, glass: Node, name: String, soaked: bool) -> float:
	var towel: Cloth = t._holdable(name, ROOM)
	var hem: Vector3 = towel.soft.get_point_transform(towel._foot)
	await t._go(t.right, hem + Vector3.RIGHT * .35)
	await t._go(t.right, hem + Vector3(.02, .05, 0))
	await t._grip(t.right, true)
	t.check("the hand lifts the " + name, towel.holder == t.right and towel.loose)
	if towel.holder != t.right:
		await t._grip(t.right, false)
		return -1.0
	if soaked:
		towel.dampen(.20)
	var target: Vector3 = glass._mirror_origin - t.right.global_basis * towel._in_hand
	var normal: Vector3 = glass._mirror_normal
	await t._go(t.right, target + normal * .3, 50)
	await t._go(t.right, target + normal * .034, 14)
	await t._frames(6)
	var result := _middle(glass)
	await t._go(t.right, target + normal * .35, 15)
	await t._grip(t.right, false)
	return result
