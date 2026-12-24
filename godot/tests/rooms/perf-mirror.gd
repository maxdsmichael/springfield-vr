# Not a room: what the mirrors cost, run by tests/test_house.gd (see README.md here). Lines starting
# PERF MIRROR give the script time a mirror takes each frame while it reflects, and what the lipstick and
# the steam take. Its checks: a mirror reflects while you look at its glass, and costs nothing while the
# glass is behind you or off to your side. Run it alone:
#   godot --headless --xr-mode off --path godot res://tests/test_house.tscn -- --media <full path>/godot/tests/media --room perf-mirror
extends RefCounted

const RUNS := 200   # calls timed for each number, averaged


func run(t: Node) -> void:
	var mirrors: Array = t.get_tree().get_nodes_in_group("mirrors").filter(func(m: Node) -> bool: return m.glass_mesh != null)
	t.check("the house has its mirrors (%d)" % mirrors.size(), not mirrors.is_empty())
	var origin: Node3D = t.app.player.head.get_parent()
	var origin_was := origin.global_transform   # put back at the end: the body stays put while it is off
	t.app.player.body.enabled = false   # the head goes where it is put, as on the benchmark tour
	for m: Node in mirrors:
		var room: String = m._my_room_name
		var glass: Vector3 = m._mirror_origin
		var out: Vector3 = m._mirror_normal
		var eye := glass + Vector3(out.x, 0.0, out.z).normalized() * 0.9
		await _look(t, origin, eye, glass)
		t.check("looking at the %s mirror from 0.9 m, it reflects" % room, m.active_reflection)
		var clones: int = m._refl_room_root.get_child_count()
		var blank := _blank(m)
		t.check("the %s mirror shows every part in its own colour (white blocks: %s)" % [room, ", ".join(blank)], blank.is_empty())
		var wrong := _layers(m)
		t.check("the %s mirror is drawn in its layers (%s)" % [room, ", ".join(wrong)], wrong.is_empty())
		if Settings.pc_detail:
			var gone := _made_beside(t, m)
			t.check("the %s mirror shows what the room's behaviours made (left out: %s)" % [room, ", ".join(gone)], gone.is_empty())
		var t0 := Time.get_ticks_usec()
		for i in RUNS:
			m._sync_reflection_poses()
		var sync_us := float(Time.get_ticks_usec() - t0) / RUNS
		var culled := 0
		var cloth_culled := 0   # a soft body's mesh box stays where it hung, so cloth must never be left out
		for i in m._pair_src.size():
			culled += 1 - m._pair_seen[i]
			if is_instance_valid(m._pair_src[i]) and m._pair_src[i] is SoftBody3D:
				cloth_culled += 1 - m._pair_seen[i]
		t.check("the %s mirror never leaves out its room's cloth (%d left out)" % [room, cloth_culled], cloth_culled == 0)
		# Where it is in house coordinates (x east, y north, z up), for a --shot of it.
		t.check("the %s mirror leaves out what can't be seen through its glass (%d of %d)" % [room, culled, m._pair_src.size()], culled > 0)
		print("PERF MIRROR %s sync_us=%.1f clones=%d culled=%d glass=%.2f,%.2f,%.2f eye=%.2f,%.2f,%.2f" % [room, sync_us, clones,
				culled, glass.x, -glass.z, glass.y, eye.x, -eye.z, eye.y])

		await _follows_the_light(t, m)

		# At 9 cm the old nose, smile and pupils passed through the glass.
		# Check the actual mesh bounds against the reflected eye.
		await _look(t, origin, glass + out * 0.09, glass)
		var nearest := INF
		for part: MeshInstance3D in m._refl_head.get_children():
			var bounds := part.global_transform * part.get_aabb()
			nearest = minf(nearest, (glass - bounds.get_support(out)).dot(out))
		t.check("the %s mirror keeps the whole face at eye depth when leaning close (%.3f m)" % [room, nearest],
				m.active_reflection and absf(nearest - 0.09) < 0.001)

		var side := Vector3(out.z, 0.0, -out.x).normalized()   # along the wall
		await _look(t, origin, eye, eye + side)
		await t._frames(30)
		t.check("looking along the wall, the %s mirror's glass out of view, it does not reflect" % room, not m.active_reflection)
		await _look(t, origin, eye, eye + out)
		await t._frames(30)
		t.check("with its glass behind you, the %s mirror does not reflect" % room, not m.active_reflection)

	# The lipstick: a long scribble on one mirror, timed per point once it is long.
	var mirror: Node = mirrors[0] if not mirrors.is_empty() else null
	if mirror:
		var u: Vector3 = mirror._mirror_u
		var v: Vector3 = mirror._mirror_v
		var half: Vector2 = mirror.half_size * 0.8
		var n := 0
		var t_last := 0
		for i in 1200:
			var a := float(i) * 0.05
			var r := 0.2 + 0.8 * fposmod(float(i) / 400.0, 1.0)
			var at: Vector3 = mirror._mirror_origin + mirror._mirror_normal * 0.01 + u * (cos(a) * r * half.x) + v * (sin(a) * r * half.y)
			var t1 := Time.get_ticks_usec()
			if mirror.add_lipstick_point(at, 1 + i / 400):
				n += 1
			if i >= 1100:
				t_last += Time.get_ticks_usec() - t1
		print("PERF MIRROR lipstick points=%d last_point_us=%.1f" % [n, float(t_last) / 100.0])
		t.check("a long scribble stays on the glass (%d points)" % mirror.stroke_points_count, mirror.stroke_points_count == n and n > 900)
		var wiped: bool = mirror.wipe_at(mirror._mirror_origin + mirror._mirror_normal * 0.01, 0.075)
		t.check("a hand wipes some of it off", wiped and mirror.stroke_points_count < n)
		mirror.tidy()
		t.check("tidying the room clears it", mirror.stroke_points_count == 0)

		# The steam: wiped once, so each step works on every point of it.
		mirror._fill_fog_uniformly(0.6)
		mirror.wipe_at(mirror._mirror_origin + mirror._mirror_normal * 0.01, 0.075)
		var steam_before: float = mirror.steam_level
		var t2 := Time.get_ticks_usec()
		for i in 20:
			mirror._fill_fog_uniformly(-0.002)
		print("PERF MIRROR steam_step_us=%.1f" % (float(Time.get_ticks_usec() - t2) / 20.0))
		t.check("the steam clears a little (%.3f to %.3f)" % [steam_before, mirror.steam_level], mirror.steam_level < steam_before and mirror.steam_level > 0.3)
		mirror.tidy()

	# The origin back over the body before it is switched on: a teleport keeps the origin's offset from
	# the body, so otherwise the next room's test would stand a floor up (the bathroom is upstairs).
	origin.global_transform = origin_was
	t.app.player.body.enabled = true
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	await t._frames(4)


# The parts whose paint is a shader (the PC's furniture, a lamp) and that the mirror shows plain white: it could not read them.
func _blank(m: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for i in m._pair_src.size():
		var part: Variant = m._pair_src[i]
		if not is_instance_valid(part) or part.has_meta("reflection_colour"):
			continue
		for s in part.mesh.get_surface_count():
			var shown: ShaderMaterial = m._pair_dst[i].get_active_material(s)
			if part.get_active_material(s) is ShaderMaterial and shown.get_shader_parameter("use_vcol") == 0.0 \
					and m._plain.get(shown, Color.GRAY) == Color.WHITE:
				out.append(String(part.name))
	for pair: Array in m._apart:   # copies of many of a kind, the same: steam and spray are left out
		var shown: ShaderMaterial = pair[0].material_override
		if pair[0] is MultiMeshInstance3D and shown.get_shader_parameter("use_vcol") == 0.0 and m._plain.get(shown, Color.GRAY) == Color.WHITE:
			out.append(String(pair[1].name))
	return out


# On the PC the glass is marked, opened to its depth, filled with the reflected room and shut again (GLASS_SHADER in
# behaviours/mirror.gd). Then thin things keep their order in it as they do in the room. A run without a window draws nothing,
# so this checks that each paint has its place in that order; tests/town/mirror_steps.gd looks at the pictures.
func _layers(m: Node) -> PackedStringArray:
	var out := PackedStringArray()
	if not Settings.pc_detail:
		if m._window or m._refl_head.get_node("Face").material_override.render_priority != 0:
			out.append("the light look has no layers")
		return out
	var order := []
	var paint: ShaderMaterial = m._window.material_override
	while paint:
		order.append([paint.shader.code.get_slice("#define ", 1).get_slice("\n", 0), paint.render_priority])
		paint = paint.next_pass
	var first: int = m._layer
	if order != [["MARK", first], ["OPEN", first + 1], ["SHUT", first + 3]] or first + 3 >= -2:   # before all else that is see-through
		out.append("the glass has %s from %d" % [order, first])
	if not m._refl_root.is_ancestor_of(m._window) or m._window.mesh.size != m.half_size * 2.0 \
			or not m._window.global_transform.is_equal_approx(Transform3D(Basis(m._mirror_u, m._mirror_v, m._mirror_normal), m._mirror_origin)):
		out.append("they are not on the glass")
	for other: Node in m.get_tree().get_nodes_in_group("mirrors"):
		if other != m and other.glass_mesh and other._layer == first:
			out.append("another mirror has the same")
	for copy: GeometryInstance3D in m._refl_root.find_children("*", "GeometryInstance3D", true, false):
		if copy == m._window:
			continue
		var worn: Array[Material] = [copy.material_override]
		if copy is MeshInstance3D and copy.mesh and not worn[0]:
			worn.assign(range(copy.mesh.get_surface_count()).map(copy.get_active_material))
		for one in worn:
			while one:
				if one.render_priority != first + 2 or not "stencil_mode read" in (one as ShaderMaterial).shader.code:
					out.append(String(copy.name))
				one = one.next_pass
	return out.slice(0, 6)


# What a behaviour made stands under the behaviour, not under its room: a cord, the paper on its roll. Those of plain
# paint that the mirror does not have.
func _made_beside(t: Node, m: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for b: Node in t.app.house.behaviours:
		if b.get_meta("room") != m._room or b.is_in_group("mirrors"):
			continue
		for part: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
			if part.is_visible_in_tree() and part.mesh and part.get_active_material(0) is BaseMaterial3D and part.skin == null \
					and not m._is_auxiliary_visual(part) and not m._belongs_to_carried(part) and not part in m._pair_src:
				out.append(String(part.name))
	return out


# At night, with the lights off or half down, the room in the glass wears the same colours as the room itself.
# You keep yours, so you find your face and hands in the dark.
func _follows_the_light(t: Node, m: Node) -> void:
	var house: House = t.app.house
	var hour: String = house.time_of_day
	var face: ShaderMaterial = m._refl_head.get_node("Face").material_override
	var skin: Color = face.get_shader_parameter("base_color")
	house.set_time_of_day("night")
	for level: float in [1.0, 0.4, 0.0]:
		house.dim(m._room, level)
		house._refresh_room_light(m._room)   # a lamp that was just put out wears its older paint until the next one
		await t._frames(3)
		var wrong := PackedStringArray()
		var compared := 0
		for i in m._pair_src.size():
			var part: Variant = m._pair_src[i]
			if not is_instance_valid(part) or part.has_meta("reflection_colour"):
				continue
			for s in part.mesh.get_surface_count():
				var paint: BaseMaterial3D = part.get_active_material(s) as BaseMaterial3D
				if paint == null or paint.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or not paint.has_meta("lit"):
					continue
				compared += 1
				if not (m._pair_dst[i].get_active_material(s).get_shader_parameter("base_color") as Color).is_equal_approx(paint.albedo_color):
					wrong.append(String(part.name))
		t.check("at night with its lights at %.1f, the %s mirror shows the room's own colours (%d compared, wrong: %s)" % [level,
				m._my_room_name, compared, ", ".join(wrong)], compared > 0 and wrong.is_empty())
	t.check("your face in the %s mirror keeps its colour in the dark" % m._my_room_name, face.get_shader_parameter("base_color") == skin
			and (not Settings.pc_detail or face.get_shader_parameter("fill") > 0.2))
	if Settings.pc_detail:
		var dark := _lamplight(m)
		house.light(m._room, true)
		await t._frames(3)
		t.check("on the PC the lamps of its room light the %s mirror's picture (%.2f, off %.2f)" % [m._my_room_name, _lamplight(m), dark],
				_lamplight(m) > dark + 0.5)
	house.light(m._room, true)
	house.set_time_of_day(hour)
	await t._frames(3)


func _lamplight(m: Node) -> float:
	var sum := 0.0
	for lamp: Vector4 in (m._all_mats[-1] as ShaderMaterial).get_shader_parameter("lamp_light"):
		sum += lamp.x + lamp.y + lamp.z
	return sum


# Puts the head at `eye`, turned to face `look` (level, as bench.gd does), and lets a few frames go by.
func _look(t: Node, origin: Node3D, eye: Vector3, look: Vector3) -> void:
	var head: Node3D = t.app.player.head
	for i in 3:
		var fwd := -head.global_basis.z
		fwd.y = 0.0
		var want := look - eye
		want.y = 0.0
		if fwd.length() > 0.01 and want.length() > 0.01:
			var pivot := head.global_position
			origin.global_transform = origin.global_transform.translated(-pivot).rotated(Vector3.UP, fwd.signed_angle_to(want, Vector3.UP)).translated(pivot)
		origin.global_position += eye - head.global_position
		await t._frames(2)
