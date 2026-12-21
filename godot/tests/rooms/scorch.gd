# Not a room: a live flame held to a solid thing leaves a small scorch mark on it (lib/fire.gd
# scorch_mark). Checked here: no flame lit, nothing is asked of the physics; the mark lies on the thing,
# facing the flame; held still it grows, moved along it leaves a trail; never on water; on a door it
# goes with the door; there are never more than Fire.MARKS; the living room's lighter, lit in a hand,
# makes them; and "Tidy the room" wipes them. Run it alone with `--room scorch`.
extends RefCounted


func run(t: Node) -> void:
	var house: House = t.app.house
	var lighter: Node = null
	for b: Node in house.behaviours:
		if String(b.name).begins_with("grill_lighter") and (lighter == null or String(b.get_meta("room").name) == "living-room"):
			lighter = b
	t.check("the house has a lighter", lighter != null)
	if lighter == null:
		return
	var space := house.get_world_3d().direct_space_state

	# Nothing burns: nothing looks.
	Fire.clear_marks()
	var looks := Fire.mark_looks
	await t._frames(20)
	t.check("with no flame lit, nothing looks for things to scorch (%d looks in 20 frames) and the lighter sleeps" % (Fire.mark_looks - looks),
			Fire.mark_looks == looks and not lighter.is_physics_processing() and Fire.marks.is_empty())

	# A solid thing near the lighter: whatever is west of a point a metre out into its room.
	var from: Vector3 = lighter.prop.global_position + Vector3(1.0, 0.25, 0.0)
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(-3, 0, 0), Layers.HAND_WORLD))
	t.check("there is something solid by the lighter to scorch", not wall.is_empty() and wall.collider.has_meta("prop"))
	if wall.is_empty():
		return
	var flame: Vector3 = wall.position + wall.normal * 0.02
	t.check("a flame 10 cm from it leaves no mark", Fire.scorch_mark(house.get_world_3d(), wall.position + wall.normal * 0.1) == null and Fire.marks.is_empty())
	var mark := Fire.scorch_mark(house.get_world_3d(), flame)
	t.check("a flame 2 cm from it leaves one", mark != null and Fire.marks.size() == 1)
	if mark == null:
		return
	var off: Vector3 = mark.global_position - wall.position
	t.check("the mark lies on the thing (%.1f mm off its face, %.1f mm from where the flame was held), facing the flame, and is hung on it" % [off.dot(wall.normal) * 1000.0, off.length() * 1000.0],
			absf(off.dot(wall.normal)) < 0.003 and off.length() < 0.005 and mark.global_basis.z.normalized().dot(wall.normal) > 0.95 and mark.get_parent() == wall.collider.get_meta("prop"))
	var small := mark.radius
	for i in 60:
		Fire.scorch_mark(house.get_world_3d(), flame, null, 1.0 / 72.0)
	t.check("held still, the one mark grows from %.1f to %.1f mm across and deepens" % [small * 2000.0, mark.radius * 2000.0],
			small < Fire.MARK_SIZE * 0.25 and is_equal_approx(mark.radius * 2.0, Fire.MARK_SIZE) and mark.heat > 0.5 and Fire.marks.size() == 1)

	# The same contact can be widened by a jet. Returning with the lighter
	# must not shrink it or fit another mesh every frame.
	var wide := Fire.scorch_hit(wall, flame, wall.position - wall.normal * 0.03, 0.19, 0.25, 3.6)
	var fitted := mark.mesh
	Fire.scorch_mark(house.get_world_3d(), flame)
	t.check("a jet spreads an existing singe across the wall in place and it stays wide",
			wide == mark and mark.radius > 0.18 and mark.mesh == fitted and Fire.marks.size() == 1)

	# Moved along, a trail; and never more than MARKS, the oldest going first.
	var along := (wall.normal as Vector3).cross(Vector3.UP).normalized()
	var made := {mark: true}
	for row in 4:
		for k in 25:
			var m := Fire.scorch_mark(house.get_world_3d(), flame + along * (0.025 * (k + 1)) + Vector3.UP * (0.025 * row))
			if m != null:
				made[m] = true
	var most := 1 + 4 * 25
	t.check("moved along, the flame leaves a trail of marks, and the house keeps the newest %d (%d kept of the %d places it was held)" % [Fire.MARKS, Fire.marks.size(), most],
			Fire.marks.size() == Fire.MARKS and made.size() == Fire.MARKS)
	t.check("the first mark, the oldest, was used again elsewhere", mark.global_position.distance_to(wall.position) > 0.01)

	# Never on water: a puddle on the floor, and the water a vessel holds.
	Fire.clear_marks()
	await t._frames(2)
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, Layers.HAND_WORLD))
	if not floor_hit.is_empty() and floor_hit.normal.y > 0.9:
		var over: Vector3 = floor_hit.position + Vector3.UP * 0.02
		var puddle := Water.place_puddle(house, floor_hit.position, 0.4, Water.COLOUR, floor_hit.collider)
		t.check("a flame held over a puddle leaves no mark", Fire.scorch_mark(house.get_world_3d(), over) == null and Fire.marks.is_empty())
		puddle.free()
		var dry_mark := Fire.scorch_mark(house.get_world_3d(), over)
		t.check("the puddle gone, the same flame marks the floor", dry_mark != null)
		if dry_mark:
			var heat := dry_mark.heat
			puddle = Water.place_puddle(house, floor_hit.position, 0.4, Water.COLOUR, floor_hit.collider)
			Fire.scorch_hit(floor_hit, over, over + Vector3.DOWN * 0.05, 0.22, 1.0, 3.6)
			t.check("water protects an existing mark from more heat", dry_mark.heat == heat and dry_mark.limit < 0.02)
			puddle.free()
		await _trail(t, floor_hit.position)
	else:
		t.check("there is floor under the test's point", false)
	var vessel: Vessel = null
	for v: Vessel in t.get_tree().get_nodes_in_group(Vessel.GROUP):
		if vessel == null or v.holds > vessel.holds:
			vessel = v
	if vessel != null:
		var before := vessel.water
		vessel.water = vessel.holds * 0.5
		var wet := Fire._on_water(t.get_tree(), vessel.surface() - Vector3.UP * 0.003)
		vessel.water = 0.0
		var dry := Fire._on_water(t.get_tree(), vessel.surface() - Vector3.UP * 0.003)
		vessel.water = before
		t.check("the water in a vessel counts as water, and an empty vessel does not", wet and not dry)

	_curved(t)

	# On a door, the mark goes with the door.
	var door: Hinge = null
	for h in t.get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Door and t._in_room(h.part, "living-room"):
			door = h
	if door == null:
		for h in t.get_tree().get_nodes_in_group(Holdable.GROUP):
			if h is Door:
				door = h
	if door != null:
		var leaf := door.part as MeshInstance3D
		var box := leaf.mesh.get_aabb()
		var thin := box.size.min_axis_index()
		var face := Vector3.ZERO
		face[thin] = box.size[thin] / 2.0 + 0.02
		var m := Fire.scorch_mark(house.get_world_3d(), leaf.global_transform * (box.get_center() + face))
		t.check("a flame held to a door marks the door (%s)" % leaf.name, m != null and m.get_parent() == leaf)
		if m != null:
			var was := m.global_position
			var shut := door.angle()
			door.set_angle(shut + deg_to_rad(40.0) if door.high - shut > deg_to_rad(40.0) else shut - deg_to_rad(40.0))
			await t._frames(20)
			t.check("the door swung, its mark went with it (%.2f m) and is still on what is drawn of it (%.1f mm off)" % [m.global_position.distance_to(was), _off(m, m.global_position) * 1000.0],
					m.global_position.distance_to(was) > 0.05 and _off(m, m.global_position) < 0.003)
			door.set_angle(shut)
			await t._frames(20)
	else:
		t.check("the house has a door to scorch", false)

	# Everywhere in the house: a mark is on what is SEEN of a thing, not on its shape for the physics (a box
	# round a door and its knob, a hull round a chair), and its rim does not stick out past the thing into
	# the air. A flame is held 2 cm outside and 8 mm inside each face of the box of every few solid things.
	Fire.clear_marks()
	await t._frames(2)
	var bodies := house.find_children("*", "CollisionObject3D", true, false).filter(func(b: CollisionObject3D) -> bool:
		return (b.has_meta("prop") or b.has_meta("holdable")) and b.collision_layer & (Layers.HAND_WORLD | Layers.ITEMS | Layers.MOVING | Layers.HINGED) != 0)
	var held := 0
	var made_here := 0
	var on_moving := 0
	var bad := []
	for i in range(0, bodies.size(), maxi(1, bodies.size() / 400)):
		var b: CollisionObject3D = bodies[i]
		var seen := ((b.get_meta("holdable") as Holdable).seen() if b.has_meta("holdable") else b.get_meta("prop")) as MeshInstance3D
		if seen == null or seen.mesh == null:
			continue
		var shape := seen.mesh.get_aabb()
		for axis in 3:
			for way: float in [-1.0, 1.0]:
				for gap: float in [0.02, -0.008]:
					var local := shape.get_center()
					local[axis] += way * shape.size[axis] / 2.0
					var p: Vector3 = seen.global_transform * local + seen.global_basis[axis].normalized() * way * gap
					Fire.clear_marks()
					held += 1
					var m := Fire.scorch_mark(house.get_world_3d(), p)
					if m == null:
						continue
					made_here += 1
					on_moving += int(not b is StaticBody3D)
					for k in 40:   # to its full size
						Fire.scorch_mark(house.get_world_3d(), p)
					var rim := 0.0
					# Sample the fitted footprint independently against the visible triangles.
					var verts: PackedVector3Array = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
					for a in range(0, verts.size(), maxi(1, verts.size() / 8)):
						rim = maxf(rim, _off(m, m.to_global(verts[a])))
					var centre := _off(m, m.global_position)
					if not m.is_visible_in_tree() or centre > 0.003 or rim > 0.004 or p.distance_to(m.global_position) > Fire.MARK_REACH + 0.003:
						bad.append("%s / %s: %s, its middle %.0f mm and its rim %.0f mm off what is drawn, %.0f mm from the flame" % [house.get_path_to(seen).get_name(0),
								m.get_parent().name, "seen" if m.is_visible_in_tree() else "NOT SEEN", centre * 1000.0, rim * 1000.0, p.distance_to(m.global_position) * 1000.0])
		if i % 40 == 0:
			await t._frames(1)
	for line: String in bad:
		print("SCORCH FLOATS ", line)
	print("SCORCH %d flames held to %d solid things: %d marks (%d on things that move), %d not on what is drawn" % [held, bodies.size(), made_here, on_moving, bad.size()])
	t.check("all over the house, every mark lies on what is seen of the thing, rim and all, within reach of the flame (%d marks of %d flames; %d do not: see SCORCH FLOATS above)" % [made_here, held, bad.size()],
			bad.is_empty() and made_here > 100 and on_moving > 20)

	# The lighter itself, lit in a hand and held to the wall.
	Fire.clear_marks()
	await t._frames(2)
	var body: RigidBody3D = lighter.carried.body
	await t._go(t.left, body.global_transform * lighter.carried.box.get_center())
	await t._grip(t.left, true)
	t.check("a hand takes the lighter, not the hand of the clock above it", lighter.carried.holder == t.left)
	await t._go(t.left, t.left.global_position + from - lighter.tip_world(), 20)   # out into the room, clear of the wall
	# Its wand turned to the wall, as a person would hold it. Off its hook it may point anywhere, even back
	# into the room, and what a hand holds stops at a wall (Carried._walled_off): taken in handle first, the
	# handle meets the wall and holds the tip 20 cm off it.
	await _point(t, lighter, -wall.normal)
	await t._frames(10)
	t.check("unlit, it marks nothing, however near", Fire.marks.is_empty())
	t.triggering[t.left] = true
	await t._frames(5)
	t.check("the trigger lights it, away from everything: still no mark", lighter.lit and Fire.marks.is_empty())
	var aim: Vector3 = flame - Vector3.UP * 0.015   # the flame stands 15 mm over the tip (grill_lighter.gd flame_points)
	await t._go(t.left, t.left.global_position + aim - lighter.tip_world(), 30)
	# Then aimed again where it has settled. What a hand holds lags the hand and turns a little in it as it
	# stops, so one move leaves the tip off by however the physics turned out this time. Each try moves by
	# what is left, and the mark is still looked for where the tip ends up.
	for _try in 3:
		await t._frames(10)
		if lighter.tip_world().distance_to(aim) < 0.005:
			break
		await t._go(t.left, t.left.global_position + aim - lighter.tip_world(), 10)
	await t._frames(30)
	var nearest := INF
	for m in Fire.marks:
		nearest = minf(nearest, m.global_position.distance_to(lighter.tip_world()))
	t.check("its flame held to the wall leaves a mark there (%d marks, the nearest %.0f mm from its tip, which is %.0f mm from where it was aimed), and none on the lighter itself" % [Fire.marks.size(), nearest * 1000.0, lighter.tip_world().distance_to(aim) * 1000.0],
			not Fire.marks.is_empty() and nearest < 0.06 and Fire.marks.all(func(m: Node) -> bool: return m.get_parent() != lighter.prop))
	t.triggering[t.left] = false
	await t._frames(5)
	looks = Fire.mark_looks
	await t._frames(10)
	t.check("the trigger let go, the flame is out and it stops looking", not lighter.lit and Fire.mark_looks == looks)
	await t._grip(t.left, false)
	t.left.global_basis = Basis.IDENTITY   # unturned (_point), as the tests after this one take it

	# Tidy wipes them.
	var kept := Fire.marks.duplicate()
	house.tidy()
	await t._frames(5)
	t.check("tidying wipes every scorch mark (%d there were)" % kept.size(),
			Fire.marks.is_empty() and not kept.is_empty() and kept.all(func(m: Variant) -> bool: return not is_instance_valid(m)))

	await _thrown_lighter(t, lighter)


func _trail(t: Node, at: Vector3) -> void:
	var trail := FluidTrail.for_house(t.app.house, t.app)
	Fire.clear_marks()
	trail.deposit(at, Vector3.UP, 0.01)
	await t._frames(20)
	t.check("cold lighter fluid alone does not scorch", Fire.marks.is_empty())
	trail.deposit(at, Vector3.UP, 0.01, true)
	await t._frames(30)
	var singe: bool = Fire.marks.size() == 1 and Fire.marks[0].heat < 0.5
	await t._frames(64)
	t.check("burning fluid singes the floor, then blackens the same patch",
			singe and Fire.marks.size() == 1 and Fire.marks[0].heat > 0.9 and Fire.marks[0].radius > Fire.MARK_SIZE)
	trail.tidy()
	Fire.clear_marks()


# Check triangle interiors as well as the rim. A flat chord on a round
# object has its ends on the surface but can disappear into the middle.
func _curved(t: Node) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 24
	cylinder.height = 0.32
	cylinder.top_radius = 0.06
	cylinder.bottom_radius = 0.06
	var cup := MeshInstance3D.new()
	cup.mesh = cylinder
	cup.position = Vector3(0, 20, 0)
	t.add_child(cup)
	var mark := Fire.Patch.new()
	mark.start(cup, cup.to_global(Vector3.BACK * 0.06), Vector3.BACK, 0.18, "metal", 0.27)
	mark.expose(0.18, 0.4, 3.6)
	var sides := AABB()
	var worst := 0.0
	var verts := mark.mesh.get_faces()
	for i in range(0, verts.size(), 3):
		var mid := mark.to_global((verts[i] + verts[i + 1] + verts[i + 2]) / 3.0)
		worst = maxf(worst, _off(mark, mid))
		sides = sides.expand(cup.to_local(mid))
	t.check("a broad burn follows both sides of the curve, stays off the back and has no sunken triangles",
			sides.size.x > 0.11 and sides.position.z >= -0.001 and worst < 0.0002)
	cup.free()


func _thrown_lighter(t: Node, lighter: Node) -> void:
	var fp: Node = t._behaviour("fireplace", "living-room")
	fp.add_lighter_fluid(0.02)
	# Latch the flame, then let the flying body carry it to the hearth.
	var body: RigidBody3D = lighter.carried.body
	var start: Vector3 = fp.coals_world() + Vector3(0.86, 0.17, 0)
	body.global_position = start
	await t._go(t.right, start, 6)
	await t._grip(t.right, true)
	t.thumbing[t.right] = true
	await t._frames(3)
	t.thumbing[t.right] = false
	await t._grip(t.right, false)
	t.check("the thumb latch keeps the released lighter alight", lighter.lit and lighter.latched and not fp.lit)
	body.linear_velocity = Vector3.LEFT * 7.5
	var crossed := false
	var before: Vector3 = lighter.flame_points().front()
	for i in 14:
		await t.get_tree().physics_frame
		var now: Vector3 = lighter.flame_points().front()
		if before.distance_to(now) > 0.04:
			var halfway := before.lerp(now, 0.5)
			if Fire.any_flame_near(t.get_tree(), halfway, 0.015, null, &"hearth_lighters"):
				crossed = true
		before = now
	t.check("a wick crossed between two frames also sees the flame", crossed)
	t.check("the flying flame lights the prepared hearth and consumes the starter fuel", fp.lit and fp.fluid_litres == 0.0)
	t.app.house.tidy()
	await t._frames(3)


# The hand turned, a little each frame, until the lighter's wand (from the middle of it to its tip) points
# `way`, level: about the vertical first, so it swings round rather than rolling over, then up or down.
# What a hand holds turns with it, about the hand.
static func _point(t: Node, lighter: Node, way: Vector3) -> void:
	var body: RigidBody3D = lighter.carried.body
	var wand: Vector3 = (lighter.tip_world() - body.global_transform * lighter.carried.box.get_center()).normalized()
	var flat := Vector3(wand.x, 0.0, wand.z)
	var turn := Quaternion.IDENTITY
	if flat.length() > 0.1:   # pointing straight up or down, it has no heading to swing round from
		turn = Quaternion(Vector3.UP, flat.signed_angle_to(Vector3(way.x, 0.0, way.z), Vector3.UP))
	var tilt := (turn * wand).cross(way)
	if tilt.length() > 0.001:
		turn = Quaternion(tilt.normalized(), (turn * wand).angle_to(way)) * turn
	var from := Quaternion(t.left.global_basis.orthonormalized())
	for i in 20:
		t.left.global_basis = Basis(from.slerp(turn * from, (i + 1) / 20.0))
		await t.get_tree().physics_frame


# How far a point is from what is drawn of the thing a mark is on: from the nearest triangle of that
# mesh, each one looked at (not the way lib/fire.gd finds the face).
static func _off(mark: MeshInstance3D, point: Vector3) -> float:
	var on := mark.get_parent() as MeshInstance3D
	var p := on.global_transform.affine_inverse() * point
	var faces := on.mesh.get_faces()
	var best := INF
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var n := (faces[i + 1] - a).cross(faces[i + 2] - a)
		if n.length_squared() < 1e-14:
			continue
		var flat := p - n * (n.dot(p - a) / n.length_squared())   # on the triangle's plane
		var near := flat
		if not Geometry3D.ray_intersects_triangle(p + n.normalized(), -n.normalized(), a, faces[i + 1], faces[i + 2]) is Vector3:   # beside it: its nearest edge
			near = Vector3.INF
			for e in 3:
				var q := Geometry3D.get_closest_point_to_segment(p, faces[i + e], faces[i + (e + 1) % 3])
				if p.distance_squared_to(q) < p.distance_squared_to(near):
					near = q
		best = minf(best, (on.global_basis * (p - near)).length())
	return best
