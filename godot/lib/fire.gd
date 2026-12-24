# The front door to everything that burns, smokes, steams or scorches. What burns and what that does to
# the things round it is one simulation for the whole world (lib/blaze.gd). An appliance hands its
# flames to it with light() and takes them back with put_out(); water comes in through wet() and
# douse(); and the small black mark a wick leaves is made here (scorch_mark).
class_name Fire
extends RefCounted

const Flame := preload("res://lib/flame.gd")
static var blaze: Node          # everything that burns (lib/blaze.gd), made with the house (here)

const GROUP := "fire_sources"   # the appliances that burn. Each has `flame_points() -> Array[Vector3]`, and `douse_at` for water
const SCORCHED_META := "fire_oven_paints"
const FLAMMABLE_KINDS := ["paper", "wood", "picture_frame", "cloth"]
const MARK_REACH := 0.035       # metres: a flame held this near a solid thing leaves a scorch mark on it
const MARKS := 40               # the most scorch marks in the house: after that the oldest is used again
const MARK_SIZE := 0.032        # metres across, once the flame has been held there a moment
const MARK_APART := 0.012       # centre spacing along a lighter stroke
const MARK_GROWS := 0.72        # seconds per unit of wick exposure
const Patch := preload("res://lib/scorch_patch.gd")
const DIRECTIONS := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]

static var hood_suction_at := Vector3.INF   # set by range_hood.gd while its exhaust fan runs
static var marks := []          # the scorch marks (MeshInstance3D), oldest first. One may have gone with what it was on
static var _marks_made := 0
static var _singed_cloth := []
static var mark_looks := 0     # how often the physics has been asked what a flame is near: no flame lit, it stands still
static var _last_owner := RID()
static var _mark_probe: PhysicsShapeQueryParameters3D
static var _steam_sound_ms := 0
static var _steam_tick := -1000

# A fire's bed, round its coals_world(): the logs on the fireplace's andirons, the barbecue's coals. Fluid
# squirted into it soaks the fire; fluid touching it while it burns catches (burning_at), not just fluid
# near one of its few flame points.
const BED := AABB(Vector3(-0.22, -0.10, -0.22), Vector3(0.44, 0.36, 0.44))

static var _bursts: Array = []          # [place, msec, strength] of the steam bursts just made (spawn_steam_burst)

static var _heat_probe: PhysicsShapeQueryParameters3D
static var _heat_box: BoxShape3D


# Made once, as the house is built (House.build), with what draws it.
static func here(app: Node) -> void:
	blaze = load("res://lib/blaze.gd").new()
	blaze.app = app
	blaze.view = load("res://lib/blaze_view.gd").new()
	blaze.view.app = app
	blaze.view.blaze = blaze
	app.add_child(blaze)
	app.add_child(blaze.view)


# A flame is lit: from now on it heats what it touches and what hangs over it, lights what waits to be
# lit, singes hands, and is drawn. Safe to call for one that is lit already.
static func light(flame: Flame) -> void:
	if is_instance_valid(blaze):
		blaze.light(flame)


static func put_out(flame: Flame) -> void:
	if is_instance_valid(blaze):
		blaze.put_out(flame)


# A door between a flame and the room: shut in, it burns on and reaches nothing.
static func shut_in(flame: Flame, on: bool) -> void:
	if is_instance_valid(blaze):
		blaze.shut(flame, on)


# This waits to be lit: a wick, soaked coals, leaves. While it waits, each flame that takes its turn is
# handed to its kindle(flame), which says whether that flame is anywhere near.
static func waits(thing: Node, yes: bool) -> void:
	if is_instance_valid(blaze):
		blaze.wait_for(thing, yes)


static func waiting(thing: Node) -> bool:
	return is_instance_valid(blaze) and blaze.waiting.has(thing)


# It has just got fluid on it, or just come here: does a flame light it now? `reach` metres round `at`.
static func ask(thing: Node, at: Vector3, reach: float) -> bool:
	return is_instance_valid(blaze) and blaze.ask(thing, at, reach)


# Whether a flame can get at a place: near enough, and nothing between them. `but`: the bodies of what
# asks, which are not in its own way.
static func reaches(flame: Flame, at: Vector3, within: float, but: Array[RID] = []) -> bool:
	return blaze.reaches(flame, at, within, but)


# Whether a flame lights lighter fluid at a place: it gets at it, or the fluid is in the bed of the fire
# it belongs to.
static func licks(flame: Flame, at: Vector3, within: float) -> bool:
	return not flame.shut and flame.feed and flame.feed.has_method(&"coals_world") and _bed(flame.feed).grow(within).has_point(at) or reaches(flame, at, within)


# All the room in which a flame may light fluid.
static func room_of(flame: Flame) -> AABB:
	return flame.box().merge(_bed(flame.feed)) if flame.feed and flame.feed.has_method(&"coals_world") else flame.box()


static func _bed(fire: Node) -> AABB:
	return AABB(fire.coals_world() + BED.position, BED.size)


# Heat on what a ray has met: `flux` kilowatts a square metre for some seconds, on a spot `across` metres in
# radius. For heat without a flame of its own: an oven, a toaster, what a jet strikes. `spread`: it falls on
# a wider space than one patch.
static func heat(hit: Dictionary, flux: float, seconds: float, across: float, spread := false) -> void:
	if is_instance_valid(blaze) and is_instance_valid(hit.collider):
		hit = blaze.real(hit)
		if not hit.is_empty():
			blaze.heat_at(hit.collider, hit.shape, hit.position, hit.normal, flux, seconds, across, spread)


# The bodies an appliance is made of: its own flames do not burn it. Asked once, as it is set up.
static func own_bodies(house: Node, prop: Node3D) -> Array[RID]:
	var own: Array[RID] = []
	for body: CollisionObject3D in prop.find_children("*", "CollisionObject3D", true, false):
		own.append(body.get_rid())
	for body in house._solids.get_children() if house._solids else []:
		if body is CollisionObject3D and body.has_meta(&"prop") and (body.get_meta(&"prop") == prop or prop.is_ancestor_of(body.get_meta(&"prop"))):
			own.append(body.get_rid())
	return own


# Water lands on a disc of a surface: `litres` of it, on `solid`. What burns there, is hot, or can hold
# water takes its share, each drop once. Returns the litres it took; the rest is still the caller's.
# `film`: false where the rest stays and lies there as a puddle.
static func wet(at: Vector3, out: Vector3, radius: float, litres: float, solid: Object = null, shape := -1, film := true) -> float:
	return blaze.wet(at, out, radius, litres, solid, shape, film) if is_instance_valid(blaze) and litres > 0.0 else 0.0


# The small black mark a flame leaves where it licks at a thing, finer than the patches the simulation
# keeps. `at` and `out` are what the physics met; the mark lies on the nearest face that is drawn.
static func leave_mark(body: Object, flame: Vector3, at: Vector3, out: Vector3, radius: float, dt: float, strength: float) -> void:
	if body is SoftBody3D:
		_singe(body, at, radius, dt * strength / MARK_GROWS)
		return
	var solid := body as CollisionObject3D
	var thing := _receiver(solid)
	if thing == null:
		return
	var face := _drawn(thing, at + out * 0.03, at - out * 0.03)
	if face.is_empty():
		face = _drawn(thing, flame, flame + (at - flame) * 1.5)
	_expose(solid, face, radius, dt, strength / MARK_GROWS)


# A round puff of smoke or steam that rises, wobbles, swells, and shrinks to nothing (lib/blaze_view.gd).
# `parent` only says that whoever asks is still in the world.
static func spawn_puff(parent: Node, at: Vector3, colour: Color, radius := 0.032, rise := 0.36, life := 1.0, outlined := true) -> void:
	if parent and parent.is_inside_tree() and is_instance_valid(blaze):
		blaze.view.puff(at, colour, radius, rise, life, outlined)


# Whether a lit flame is within `within` metres of a place. `sources`: only flames of things in that group.
static func any_flame_near(_tree: SceneTree, at: Vector3, within := 0.11, ignore: Node = null, sources := GROUP) -> bool:
	return is_instance_valid(blaze) and blaze.any_near(at, within, ignore, &"" if sources == GROUP else StringName(sources))


# Whether fire is at `at`, for lighter fluid: a flame within `within` of it, or a lit fire's bed (BED).
static func burning_at(tree: SceneTree, at: Vector3, within := 0.11, ignore: Node = null) -> bool:
	if any_flame_near(tree, at, within, ignore):
		return true
	for source: Object in blaze.fed if is_instance_valid(blaze) else {}:
		if source != ignore and source.has_method(&"coals_world") and _bed(source).grow(within).has_point(at):
			return true
	return false


# Whether `at` is in the bed of the fire whose coals are at `coals`.
static func in_bed(coals: Vector3, at: Vector3) -> bool:
	return BED.has_point(at - coals)


# Where a segment from `from` to `to` first meets the faces drawn of `meshes`: {position, normal, on}, in
# the world, the normal toward `from`, `on` the mesh it meets; empty if it misses them all. For lighter
# fluid, which lands on what you see of a fire's bed where its shape for the physics is coarser, or missing
# (a behaviour's fluid_hit).
static func seen_hit(meshes: Array[MeshInstance3D], from: Vector3, to: Vector3) -> Dictionary:
	var best := {}
	var best_d := INF
	var span := AABB(from, Vector3.ZERO).expand(to)
	for mi in meshes:
		if not span.intersects(mi.global_transform * mi.mesh.get_aabb()):
			continue
		var to_mesh := mi.global_transform.affine_inverse()
		var hit := mi.mesh.generate_triangle_mesh().intersect_segment(to_mesh * from, to_mesh * to)   # the mesh keeps it: made once
		if hit.is_empty():
			continue
		var at: Vector3 = mi.global_transform * (hit.position as Vector3)
		if from.distance_squared_to(at) < best_d:
			best_d = from.distance_squared_to(at)
			var out := (to_mesh.basis.transposed() * (hit.normal as Vector3)).normalized()
			best = {"position": at, "normal": out if out.dot(from - at) >= 0.0 else -out, "on": mi}
	return best


# Emits a sizzle hiss and rising white cel-shaded steam cloud where water meets a live flame.
static func spawn_steam_burst(parent: Node, at: Vector3, strength := 0.6) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var s := clampf(strength, 0.15, 1.0)
	var now := Time.get_ticks_msec()
	# A packed snowball thaws a few millilitres at a time. Let the first
	# recorded hiss play out even when several drops land together.
	if Settings.pc_detail:
		var tick := Engine.get_physics_frames()
		if tick - _steam_tick >= ceili(.75 * Engine.physics_ticks_per_second):
			_steam_tick = tick
			Sounds.play("hand_sizzle", at, lerpf(-17., -7., s), randf_range(.97, 1.04))
	elif now - _steam_sound_ms >= 130:
		_steam_sound_ms = now
		Sounds.play("hand_sizzle", at, lerpf(-10.0, -1.5, s), randf_range(0.86, 1.08))
	# Water on coals douses them every tick, and each burst used to add its puffs on top of the last
	# tick's: hundreds alive, two draws each. A burst within 3 cm of one at least as strong, made under
	# 80 ms ago, adds none: the cloud there has barely risen (its puffs rise about 4 cm in that time and
	# are 6 to 17 cm across), so it looks the same. Bursts elsewhere still puff: along a burning trail, and
	# the big one as coals go out, 4 cm above the sizzle just before it (a thrown pot makes both at full strength).
	var k := _bursts.size() - 1
	while k >= 0:
		if now - int(_bursts[k][1]) >= 80:
			_bursts.remove_at(k)
		elif (_bursts[k][0] as Vector3).distance_to(at) < 0.03 and float(_bursts[k][2]) >= s:
			return
		k -= 1
	_bursts.append([at, now, s])
	var count := 1 if s < 0.45 else (2 if s < 0.8 else 3)
	for i in count:
		var jitter := Vector3(randf_range(-0.04, 0.04), float(i) * 0.03, randf_range(-0.04, 0.04)) * (0.5 + s)
		spawn_puff(parent, at + jitter, Color(0.95, 0.97, 1.0), lerpf(0.022, 0.085, s), lerpf(0.32, 0.72, s), lerpf(0.65, 1.15, s), s >= 0.45)


# Water nobody counts, or whose litres the caller writes down itself: a mist, melting snow, rain on one
# appliance (`directly_hit`). It cools what it reaches and is gone. Returns how many flames went out.
static func douse(_tree: SceneTree, at: Vector3, radius := 0.16, litres := 0.02, directly_hit: Node = null) -> int:
	return blaze.douse(at, radius, litres, directly_hit) if is_instance_valid(blaze) and litres > 0.0002 else 0


# Water runs through the air from `a` to `b`. Returns the litres that what burns beside it took.
static func wet_along(a: Vector3, b: Vector3, radius: float, litres: float) -> float:
	return blaze.wet_along(a, b, radius, litres) if is_instance_valid(blaze) and litres > 0.0 else 0.0


# Whether a flame burns beside a line.
static func beside(a: Vector3, b: Vector3, reach: float) -> bool:
	return is_instance_valid(blaze) and not blaze.beside(a, b, reach).is_empty()


# What burns in a sheet of water that fills `box`: x and z of each flame and bed, and in y how far from it
# a cell of the sheet, `cell` metres round, still reaches it.
static func in_water(box: AABB, cell: float) -> PackedVector3Array:
	return blaze.in_water(box, cell) if is_instance_valid(blaze) else PackedVector3Array()


# Water thrown over a place. Returns the litres it took; the rest falls on.
static func splash(at: Vector3, litres: float, ignore: Array[RID] = []) -> float:
	return blaze.splash(at, litres, ignore) if is_instance_valid(blaze) and litres > 0.0 else 0.0


# A hot appliance samples just its cooking space a few times a second.
# A pan with a handle can have several shapes on the same physics body.
static func over_heat(world: World3D, centre: Vector3, half: Vector3) -> Array[Carried]:
	if _heat_probe == null:
		_heat_probe = PhysicsShapeQueryParameters3D.new()
		_heat_probe.collision_mask = Layers.ITEMS
		_heat_box = BoxShape3D.new()
		_heat_probe.shape = _heat_box
	_heat_box.size = half * 2.0
	_heat_probe.transform = Transform3D(Basis.IDENTITY, centre)
	var nearby: Array[Carried] = []
	for hit in world.direct_space_state.intersect_shape(_heat_probe, 16):
		var thing := Holdable.of(hit.collider) as Carried
		if thing and not thing.broken and not nearby.has(thing):
			nearby.append(thing)
	return nearby


# An oven toasts the whole item. Keep its paint separate from other things
# made from the same material. Tidy and a completed wash put the originals back.
static func scorch_carried(carried: Carried, delta_amount: float) -> float:
	if not carried or not carried.looks:
		return 0.0
	var cur := float(carried.get_meta("scorch_level", 0.0))
	var next := clampf(cur + delta_amount, 0.0, 1.0)
	if next == cur:
		return next
	carried.set_meta("scorch_level", next)
	if not carried.has_meta(SCORCHED_META):
		var copies := []
		for mi: MeshInstance3D in [carried.looks] + carried.looks.find_children("*", "MeshInstance3D", true, false):
			if String(mi.name).begins_with("Ink") or not mi.mesh or mi is Patch:
				continue
			if mi.material_override:
				if mi.material_override is BaseMaterial3D:
					var paint := mi.material_override.duplicate() as BaseMaterial3D
					copies.append([mi, -1, mi.material_override, paint, mi.material_override])
					mi.material_override = paint
				continue
			for i in mi.mesh.get_surface_count():
				var active := mi.get_active_material(i) as BaseMaterial3D
				if active:
					var paint := active.duplicate() as BaseMaterial3D
					copies.append([mi, i, mi.get_surface_override_material(i), paint, active])
					mi.set_surface_override_material(i, paint)
		carried.set_meta(SCORCHED_META, copies)
	var tint := Color.WHITE.lerp(Color(0.24, 0.17, 0.13), next)
	for entry in carried.get_meta(SCORCHED_META):
		var mi := entry[0] as MeshInstance3D
		if not is_instance_valid(mi):
			continue
		if next == 0.0:
			if entry[1] < 0:
				mi.material_override = entry[2]
			else:
				mi.set_surface_override_material(entry[1], entry[2])
		else:
			var paint := entry[3] as BaseMaterial3D
			var original := entry[4] as BaseMaterial3D
			paint.albedo_color = original.albedo_color * tint
			paint.set_meta("lit", (original.get_meta("lit", original.albedo_color) as Color) * tint)
	if next == 0.0:
		carried.remove_meta(SCORCHED_META)
	return next


# A wick heats only the nearest solid within reach. A hull can enclose empty
# space, so finish the query against the visible triangle mesh.
static func scorch_mark(world: World3D, flame: Vector3, own: CollisionObject3D = null, dt := 1.0 / 72.0) -> Patch:
	if _mark_probe == null:
		_mark_probe = PhysicsShapeQueryParameters3D.new()
		_mark_probe.shape = SphereShape3D.new()
		_mark_probe.shape.radius = MARK_REACH
		_mark_probe.collision_mask = Layers.HAND_WORLD | Layers.ITEMS | Layers.MOVING | Layers.HINGED | Layers.CLOTH_SOUND
	_mark_probe.transform = Transform3D(Basis.IDENTITY, flame)
	var exclude := own.get_rid() if own else RID()
	if exclude != _last_owner:
		_last_owner = exclude
		_mark_probe.exclude = [exclude] if own else []
	mark_looks += 1
	var touch := world.direct_space_state.get_rest_info(_mark_probe)
	if touch.is_empty():
		return null
	var target := instance_from_id(touch.collider_id)
	if target is SoftBody3D:
		_singe(target, touch.point, MARK_SIZE * 0.5, dt / MARK_GROWS)
		return null
	var solid := target as CollisionObject3D
	var thing := _receiver(solid)
	if not thing:
		return null
	var way := (touch.point as Vector3) - flame
	var face := _drawn(thing, flame, flame + way.normalized() * MARK_REACH)
	if face.is_empty():
		face = _drawn(thing, flame, flame - (touch.normal as Vector3) * MARK_REACH)
	if face.is_empty():
		# Inside the collision hull of a curved prop, the physics normal
		# sometimes points away from the nearest visible face.
		for axis: Vector3 in DIRECTIONS:
			var found := _drawn(thing, flame, flame + axis * MARK_REACH)
			if not found.is_empty() and (face.is_empty() or found.distance < face.distance):
				face = found
	return _expose(solid, face, MARK_SIZE * 0.5, dt, 1.0 / MARK_GROWS)


# Use the body the flame actually struck. A second sphere query here could
# select a different object or the other side of a thin door.
static func scorch_hit(hit: Dictionary, from: Vector3, to: Vector3, radius: float, dt: float, strength: float) -> Patch:
	if hit.is_empty():
		return null
	if hit.collider is SoftBody3D:
		_singe(hit.collider, hit.position, radius, dt * strength)
		return null
	var solid := hit.collider as CollisionObject3D
	var thing := _receiver(solid)
	if not thing:
		return null
	return _expose(solid, _drawn(thing, from, to), radius, dt, strength)


static func _singe(sheet: SoftBody3D, at: Vector3, radius: float, dose: float) -> void:
	var cloth := Holdable.of(sheet) as Cloth
	if cloth and not _on_water(sheet.get_tree(), at):
		cloth.scorch(at, radius, dose)
		if not _singed_cloth.has(cloth):
			_singed_cloth.append(cloth)


static func _receiver(body: CollisionObject3D) -> Node3D:
	if body == null:
		return null
	var h := Holdable.of(body)
	if h is Cloth or (h is Carried and h.broken):
		return null
	if h:
		return h.seen()
	return body.get_meta("prop") if body.has_meta("prop") else null


# Only descend through the struck prop. Skip ink and previously deposited
# soot, even when several marks on one mesh have been renamed by Godot.
static func _drawn(thing: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	var face := {}
	_trace(thing, from, to, AABB(from, Vector3.ZERO).expand(to).grow(0.0001), face)
	return face


static func _trace(node: Node3D, from: Vector3, to: Vector3, span: AABB, face: Dictionary) -> void:
	if not node.visible or node is Patch or node is SoftBody3D or node is Vessel:
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.name == &"Lines" or mi.name == &"Burn" or String(mi.name).begins_with("Ink"):
			return
		if mi.mesh and mi.is_visible_in_tree() and span.intersects(mi.global_transform * mi.mesh.get_aabb()):
			var faces := mi.mesh.generate_triangle_mesh()
			if faces:
				var xf := mi.global_transform.affine_inverse()
				var hit := faces.intersect_segment(xf * from, xf * to)
				if not hit.is_empty():
					var pos: Vector3 = mi.global_transform * (hit.position as Vector3)
					var distance := from.distance_squared_to(pos)
					if distance < face.get("distance", INF):
						var n := (xf.basis.transposed() * (hit.normal as Vector3)).normalized()
						face.on = mi
						face.at = pos
						face.out = n if n.dot(from - pos) >= 0.0 else -n
						face.distance = distance
	for i in node.get_child_count():
		var child := node.get_child(i)
		if child is Node3D and not child.has_meta("carried") and not child is CollisionObject3D:
			_trace(child, from, to, span, face)


# Takes the marks off one mesh.
static func unmark(on: MeshInstance3D) -> void:
	for i in range(marks.size() - 1, -1, -1):
		if is_instance_valid(marks[i]) and marks[i].get_parent() == on:
			marks[i].queue_free()
			marks.remove_at(i)


static func _expose(solid: CollisionObject3D, face: Dictionary, radius: float, dt: float, strength: float) -> Patch:
	if face.is_empty() or dt <= 0.0 or radius <= 0.0:
		return null
	var on: MeshInstance3D = face.on
	var at: Vector3 = face.at
	var normal: Vector3 = face.out
	if on.has_meta(&"burnt") or _on_water(on.get_tree(), at):   # burnt paper shows it all by itself
		return null
	var nearest: Patch
	var distance := INF
	for old in marks:
		if not is_instance_valid(old) or old.get_parent() != on:
			continue
		var delta: Vector3 = at - old.global_position
		var d := delta.length()
		var apart := maxf(MARK_APART, minf(radius, old.limit) * 0.54)
		if d >= minf(apart, distance) or absf(delta.dot(normal)) > 0.001 + apart * 0.2:
			continue
		if old.global_basis.z.normalized().dot(normal) > 0.8:
			nearest = old
			distance = d
	if nearest == null:
		if marks.size() >= MARKS:
			nearest = marks.pop_front()
			if is_instance_valid(nearest):
				nearest.get_parent().remove_child(nearest)
		if not is_instance_valid(nearest):
			nearest = Patch.new()
		var material := Matter.surface(solid, -1, at)
		if on.has_meta("surface"):
			material = on.get_meta("surface")
		_marks_made += 1
		nearest.start(on, at, normal, radius, material, fmod(_marks_made * 0.618034, 1.0))
		marks.append(nearest)
	nearest.expose(radius, dt, strength)
	if nearest.mesh == null:
		marks.erase(nearest)
		nearest.queue_free()
		return null
	return nearest


# Whether a point is on water, by what water shows of itself: a puddle or spreading sheet (lib/water.gd,
# group PUDDLES) lying there, or the water a vessel holds (lib/vessel.gd), at or under its surface.
static func on_water(tree: SceneTree, at: Vector3) -> bool:
	return _on_water(tree, at)


static func _on_water(tree: SceneTree, at: Vector3) -> bool:
	if tree == null:
		return false
	if Water.spilled_at(at):
		return true
	for vessel in Water.vessels:
		if vessel.water <= 0.0:
			continue
		var away := at - vessel.surface()
		if away.y < 0.008 and away.y > -vessel.deep and Vector2(away.x, away.z).length() < maxf(vessel.mouth.x, vessel.mouth.y):
			return true
	return false


static func clear_marks(only_on: Node = null) -> void:
	if not only_on:
		for cloth in _singed_cloth:
			if is_instance_valid(cloth):
				cloth.clear_scorch()
		_singed_cloth.clear()
	for i in range(marks.size() - 1, -1, -1):
		var mark = marks[i]
		if is_instance_valid(mark):
			if only_on and not only_on.is_ancestor_of(mark):
				continue
			mark.queue_free()
		marks.remove_at(i)
	if only_on is Node3D and is_instance_valid(blaze):
		blaze.clean(only_on)


static func restore_all_scorched(tree: SceneTree) -> void:
	if is_instance_valid(blaze):
		blaze.clear()
	clear_marks()
	for h in tree.get_nodes_in_group(Holdable.GROUP):
		if h is Carried and h.has_meta(SCORCHED_META):
			scorch_carried(h, -1.0)
	for v in tree.get_nodes_in_group(Vessel.GROUP):
		if v.has_meta("water_temp"):
			v.set_meta("water_temp", 0.0)
