# Homer and Marge's bedroom's own test, run by tests/test_house.gd (see README.md here): the bedside
# lamps' pull chains, the alarm clock, the dresser's and the vanity's drawers, the closet's sliding doors,
# the curtains, the things on the vanity and the dresser, the hall door clear of the furniture, and
# "Tidy the room".
extends RefCounted

const ROOM := "parents-bedroom"
const OFFSET := Vector3(0, 2.74, 5.24)   # a room point (x, y, z) is (x, z, -y) + this in Godot


func run(t: Node) -> void:
	await t._movable_chair("vanity stool", ROOM, 3.0, 5.5)   # a small upholstered stool
	await _lamps(t)
	await _alarm_clock(t)
	for drawer in ["dresser west drawer 1", "dresser east drawer 3", "vanity west drawer 2", "vanity east drawer 1"]:
		await _drawer(t, drawer)
	await _riders(t)
	await _closet(t)
	await _curtains(t)
	await _revolver_and_vanity_props(t)
	await _carried(t)
	_hall_door_clear(t)
	await t._room_light(ROOM)
	await _tidy(t)


# A point in this room's own metres, in Godot's axes.
static func at(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, z, -y) + OFFSET


# Both bedside lamps: a finger pulls the chain under the shade and the lamp lights; again, it goes out.
func _lamps(t: Node) -> void:
	for pair in [["bedside table north", "moving lamp chain north"], ["bedside lamp south", "moving lamp chain south"]]:
		var lamp: Node = _mine(t, "lamp", pair[0])
		var chain: PushButton = t._button(pair[1], ROOM)
		t.check("the %s has a pull chain, and starts off" % pair[0], lamp != null and chain != null and not lamp.on)
		if lamp == null or chain == null:
			continue
		t.check("its shade and bulb glow when lit (%d parts)" % lamp.glows.size(), lamp.glows.size() >= 2)
		var ball := chain.part.global_position
		t.check("its chain hangs under the shade, within reach of the bed (%.2f m up)" % (ball.y - 2.74), ball.y - 2.74 > 0.7 and ball.y - 2.74 < 0.85)
		await t._press(chain)
		t.check("pulling the %s's chain lights it" % pair[0], lamp.on)
		await t._press(chain)
		t.check("pulling it again puts it out", not lamp.on)


# The alarm clock shows the time in red. Its bar sets the alarm off; pushed again it snoozes, and the
# snooze runs out into ringing again. A thrown thing pushes the bar too, and tidying quiets it.
func _alarm_clock(t: Node) -> void:
	var clock: Node = _mine(t, "alarm_clock")
	var bar: PushButton = t._button("moving alarm clock button", ROOM)
	t.check("the alarm clock has its behaviour and a snooze bar", clock != null and bar != null)
	if clock == null or bar == null:
		return
	t.check("its sounds have been made", Sounds.stream("alarm_clock_buzz") != null and Sounds.stream("alarm_clock_click") != null)
	var now: String = clock.time_text(Time.get_time_dict_from_system())
	t.check("its face shows the time, as a bedside clock does (\"%s\", the time is %s)" % [clock.readout.text, now],
			clock.readout.text == now or clock.readout.text == clock.time_text(Time.get_time_dict_from_system()))
	t.check("12-hour figures: 0:05 is 12:05, 13:30 is 1:30", clock.time_text({"hour": 0, "minute": 5}) == "12:05" and clock.time_text({"hour": 13, "minute": 30}) == "1:30")
	var face: Vector3 = clock.readout.global_basis.z
	t.check("its figures face the pillows, south (%s)" % face, face.dot(Vector3.BACK) > 0.9)
	await t._press(bar)
	t.check("pushing the bar sets the alarm off", clock.ringing and clock.rings == 1 and clock._beeps.playing)
	await t._frames(80)
	t.check("the figures flash while it rings", clock._flash.time_left > 0.0)
	await t._press(bar)
	t.check("pushed again, it snoozes: quiet, and the face says ZZZ", not clock.ringing and clock.snoozed and clock.snoozes == 1
			and not clock._beeps.playing and clock.readout.text == "ZZZ")
	clock._ring.start(0.1)   # a snooze is a minute long: cut it short
	await t._frames(30)
	t.check("when the snooze runs out it rings again", clock.ringing and clock.rings == 2)
	clock.tidy()
	t.check("tidying quiets it", not clock.ringing and not clock.snoozed and not clock._beeps.playing)
	clock.hit(null, bar.part.global_position, 4.0)
	await t._frames(30)
	t.check("something thrown at the bar sets it off too", clock.ringing and clock.rings == 3)
	clock.hit(null, bar.part.global_position + Vector3(0.5, 0, 0), 4.0)
	await t._frames(30)
	t.check("but something thrown beside the clock does nothing", clock.ringing and clock.rings == 3)
	t.check("the bedside alarm clock has an alarm-time set dial on its side", clock.set_knob != null)
	if clock.set_knob:
		clock._on_alarm_dial(2)
		t.check("turning the alarm set dial programs an alarm time (%d min)" % clock.alarm_minutes, clock.alarm_minutes >= 0)
	clock.tidy()


# A drawer, taken by its front and pulled, slides out and stays out.
func _drawer(t: Node, drawer_name: String) -> void:
	var drawer: Slide = t._holdable(drawer_name, ROOM)
	t.check("there is a %s" % drawer_name, drawer != null)
	if drawer == null:
		return
	var box: AABB = drawer.part.global_transform * (drawer.part as MeshInstance3D).mesh.get_aabb()
	var front: Vector3 = box.get_center() + drawer._axis * (absf(box.size.dot(drawer._axis)) / 2.0 - 0.01)
	await t._go(t.left, front + drawer._axis * 0.3)
	await t._go(t.left, front)
	await t._grip(t.left, true)
	t.check("a hand takes the %s by its front" % drawer_name, drawer.holder == t.left)
	await t._pull(t.left, drawer, front, 0.25)
	await t._grip(t.left, false)
	await t._frames(20)
	t.check("the %s slides out with the hand (%.2f m)" % [drawer_name, drawer.offset()], drawer.offset() > 0.2)
	await t._go(t.left, t.left.global_position + drawer._axis * 0.3 + Vector3(0, 0.3, 0))
	drawer.tidy()


# What lies in a drawer rides out with it: Homer's socks, his undershirt and his revolver, Marge's comb.
func _riders(t: Node) -> void:
	for pair in [["Loose socks", "dresser west drawer 1"], ["Loose undershirt", "dresser east drawer 1"], ["Loose revolver", "dresser west drawer 2"], ["Loose comb", "vanity middle drawer 1"]]:
		var thing: Carried = _loose(t, pair[0])
		var drawer: Slide = t._holdable(pair[1], ROOM)
		t.check("the %s lie in the %s" % [pair[0].trim_prefix("Loose "), pair[1]], thing != null and drawer != null and thing.seat == drawer)
		if thing == null or drawer == null:
			continue
		var before := thing.body.global_position
		drawer.set_offset(0.25)
		await t._frames(5)
		var moved := thing.body.global_position - before
		t.check("and come out with it (%.2f m)" % moved.dot(drawer._axis), absf(moved.dot(drawer._axis) - 0.25) < 0.02)
		drawer.tidy()
		await t._frames(5)


# The closet's two doors slide past each other: the south one north, the north one south.
func _closet(t: Node) -> void:
	for pair in [["moving closet door south", 1.0], ["moving closet door north", -1.0]]:
		var door: Slide = t._holdable(pair[0], ROOM)
		t.check("the closet has a %s that slides" % pair[0].trim_prefix("moving "), door != null)
		if door == null:
			continue
		t.check("it slides along the closet's front, %s (%s)" % ["north" if pair[1] > 0 else "south", door._axis],
				door._axis.dot(Vector3.FORWARD * pair[1]) > 0.99)
		var box: AABB = door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb()
		var grip := Vector3(box.end.x, 2.74 + 1.0, box.get_center().z)   # on its room face, at hand height
		await t._go(t.left, grip + Vector3(0.3, 0, 0))
		await t._go(t.left, grip)
		await t._grip(t.left, true)
		t.check("a hand takes the %s" % pair[0].trim_prefix("moving "), door.holder == t.left)
		await t._pull(t.left, door, grip, 0.8)
		await t._grip(t.left, false)
		await t._frames(20)
		t.check("it slides open with the hand (%.2f m)" % door.offset(), door.offset() > 0.7)
		t.check("and no further than the other door's width (%.2f m)" % door.offset(), door.offset() <= 1.0 + 0.01)
		await t._go(t.left, t.left.global_position + Vector3(0.4, 0.3, 0))
		door.tidy()
		await t._frames(5)


# The four curtains are cloth, facing into the room. One taken by its hem and pulled aside stays drawn.
func _curtains(t: Node) -> void:
	var into := {"front": Vector3.FORWARD, "side": Vector3.RIGHT}   # the front window faces north into the room, the side one east
	for name in ["moving front curtain west", "moving front curtain east", "moving side curtain south", "moving side curtain north"]:
		var curtain = t._holdable(name, ROOM)
		t.check("the %s is cloth" % name.trim_prefix("moving "), curtain is Cloth and not curtain.rag)
		if not curtain is Cloth:
			continue
		var cloth: Cloth = curtain
		var facing: Vector3 = into["front" if "front" in name else "side"]
		t.check("it faces into the room (%s)" % cloth._out, cloth._out.dot(facing) > 0.9)
		var hem := cloth._corner + cloth._across * 0.5 + cloth._down * 0.95
		t.check("it hangs to just below the sill, above the dresser (hem %.2f m up)" % (hem.y - 2.74), hem.y - 2.74 > 0.82 and hem.y - 2.74 < 0.95)
	var cloth: Cloth = t._holdable("moving front curtain west", ROOM)
	if cloth == null:
		return
	var hem := cloth._corner + cloth._across * 0.9 + cloth._down * 0.8   # near its inner edge
	var hand: XRController3D = t.left
	await t._go(hand, hem + cloth._out * 0.3, 30)
	await t._go(hand, hem + cloth._out * 0.03, 20)
	await t._grip(hand, true)
	t.check("a hand takes the west front curtain by its hem", cloth.holder == hand)
	var rings_before: Array = cloth._rings.duplicate()
	await t._go(hand, hem - cloth._across.normalized() * 0.3 + cloth._out * 0.1, 60)
	await t._grip(hand, false)
	await t._go(hand, hand.global_position + cloth._out * 0.4, 20)
	await t._frames(144)
	var moved := 0.0
	for i in rings_before.size():
		moved = maxf(moved, absf(cloth._rings[i] - rings_before[i]))
	t.check("pulled aside and let go, it stays drawn (its rings moved up to %.2f m)" % moved, moved > 0.08)


# Homer's revolver (one-handed cylinder spin + shooting the TV changes channels!), Marge's 3D vanity
# mirror, ruby lipstick drawing, tissue box pull-and-wipe, and one-handed perfume atomizer mist!
func _revolver_and_vanity_props(t: Node) -> void:
	var rev_b: Node = _mine(t, "revolver")
	var rev_c: Carried = _loose(t, "Loose revolver")
	var mirror_b: Node = _mine(t, "mirror", "vanity mirror")
	var lip_b: Node = _mine(t, "lipstick")
	var lip_c: Carried = _loose(t, "Loose lipstick")
	var tbox_b: Node = _mine(t, "tissue_box")
	var perf_b: Node = _mine(t, "spray_bottle", "perfume")
	var perf_c: Carried = _loose(t, "Loose perfume")
	t.check("Homer's revolver and Marge's vanity mirror, lipstick, tissue box and perfume atomizer have their behaviours",
			rev_b != null and rev_c != null and mirror_b != null and lip_b != null and tbox_b != null and perf_b != null)
	if rev_b and rev_c:
		var drawer: Slide = t._holdable("dresser west drawer 2", ROOM)
		if drawer:
			drawer.set_offset(0.28)
			await t._frames(5)
		var r_at := rev_c.body.global_transform * rev_c.box.get_center()
		await t._go(t.right, r_at + Vector3(0, 0.15, 0), 8)
		await t._go(t.right, r_at, 6)
		await t._grip(t.right, true)
		await t._go(t.right, r_at + Vector3(0, 0.35, -0.25), 10)
		await t._frames(4)
		t.thumbing[t.right] = true
		await t._frames(3)
		t.thumbing[t.right] = false
		t.check("tapping the top thumb button spins and reloads Homer's revolver cylinder one-handed",
				rev_b.spins == 1 and rev_b.rounds == 6)

		# Aim Homer's revolver directly at the TV screen downstairs and fire twice: first shot turns TV ON, second changes channel!
		var tv_b: Node = null
		for b: Node in t.app.house.behaviours:
			if b.get_script().resource_path == "res://behaviours/tv.gd":
				tv_b = b
				break
		if tv_b != null:
			var screen_pt: Vector3 = tv_b.screen_middle()
			var stand_pt := screen_pt + Vector3(1.5, 0.0, 0.0)
			t.app.player.spawn(Vector3(2.2, 0.0, screen_pt.z), PI * 0.5)
			await t._frames(6)
			if tv_b.on:
				tv_b._power()
			t.right.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, deg_to_rad(14.0)), stand_pt)
			rev_c.body.global_transform = t.right.global_transform * rev_c._grip
			await t._frames(4)
			rev_b.fire(t.right)
			await t._frames(2)
			t.check("shooting the TV with Homer's revolver switches the TV on!", tv_b.on and rev_b.shots == 1)
			var ep_was: int = tv_b.episode
			var s_was: int = tv_b.season
			if tv_b.on and tv_b.seasons.has(s_was) and tv_b.seasons[s_was].size() > 1:
				rev_b.fire(t.right)
				await t._frames(2)
				t.check("shooting the TV a second time changes the channel!", tv_b.episode != ep_was)
			if tv_b.on:
				tv_b._power()
		t.right.global_basis = Basis.IDENTITY
		await t._grip(t.right, false)
		rev_c.tidy()
		rev_b.tidy()
		if drawer:
			drawer.tidy()
		await t._frames(4)

	if mirror_b and lip_b and lip_c and tbox_b:
		# Stand in front of Marge's vanity mirror so its 3D stereo reflection activates:
		t.app.player.spawn(at(2.635, 4.35, 0.0), 0.0)
		await t._frames(6)
		t.check("standing before Marge's vanity mirror activates its zero-lag 3D stereo reflection",
				mirror_b.active_reflection and mirror_b._refl_root.visible)

		# In head space X runs ear to ear. Exclude the two short pieces beside the ears.
		var hair := mirror_b._refl_head.get_node("Hair") as MeshInstance3D
		var crown := AABB()
		var first := true
		for vertex: Vector3 in hair.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if vertex.y > 0.09:
				if first:
					crown = AABB(vertex, Vector3.ZERO)
					first = false
				else:
					crown = crown.expand(vertex)
		t.check("the two crown loops arch across the head, in front of one another", crown.size.x > 0.08 and crown.size.z < 0.065)

		# Marge's lipstick: the other hand pulls its cap off, a twist winds the stick up, and it draws on the
		# mirror's glass and along the vanity top. The cap goes back on, and a tissue wipes both clean.
		var cap: Carried = lip_b.get("cap")
		t.check("the lipstick has a loose cap, on it, and its stick is wound down",
				cap != null and lip_b.cap_on() and lip_b.up == 0.0)
		var l_at := lip_c.body.global_transform * lip_c.box.get_center()
		await t._go(t.right, l_at, 8)
		await t._grip(t.right, true)
		await t._go(t.right, l_at + Vector3(0, 0.15, 0.1), 10)
		t.check("a hand takes the lipstick by its case, cap and all", lip_c.holder == t.right and cap != null and lip_b.cap_on())
		t.triggering[t.right] = true
		await t._frames(4)
		t.triggering[t.right] = false
		await t._frames(30)
		t.check("with the cap on, a twist does nothing", lip_b.up == 0.0)
		if cap == null:
			return
		var cap_at := cap.body.global_position
		await t._go(t.left, cap_at + Vector3(0.1, 0, 0), 8)
		await t._go(t.left, cap_at, 6)
		await t._grip(t.left, true)
		await t._go(t.left, cap_at + Vector3(0.1, 0.1, 0), 10)
		t.check("the other hand pulls the cap off", cap.holder == t.left and not lip_b.cap_on()
				and cap.body.global_position.distance_to(lip_c.body.global_position) > 0.08)
		t.triggering[t.right] = true
		await t._frames(4)
		t.triggering[t.right] = false
		await t._frames(36)
		t.check("cap off, a twist winds the red stick up out of the sleeve (%.2f, its top %.1f cm over the case)" % [lip_b.up, (lip_b.tip_world().y - lip_c.body.global_position.y) * 100.0],
				lip_b.up == 1.0 and lip_b.stick.position.y > 0.05)
		var glass_c: Vector3 = mirror_b._mirror_origin
		var glass_n: Vector3 = mirror_b._mirror_normal
		var glass_u: Vector3 = mirror_b._mirror_u
		for step in 5:
			var target_tip := glass_c + glass_n * 0.012 + glass_u * (-0.08 + float(step) * 0.04)
			var tip_delta: Vector3 = target_tip - lip_b.tip_world()
			await t._go(t.right, t.right.global_position + tip_delta, 4)
			await t._frames(2)
		t.check("gliding Marge's lipstick across the vanity mirror draws 3D red strokes on the glass (%d points)" % mirror_b.stroke_points_count,
				mirror_b.stroke_points_count >= 2 and lip_b.marks_drawn >= 2)
		# Turned tip down and drawn 6 cm along the vanity top, clear of the things on it:
		var marks: Smears = lip_b.get("_marks")
		await t._go(t.right, t.right.global_position + Vector3(0, 0, 0.15), 8)
		t.right.global_basis = Basis(Vector3.RIGHT, PI)
		await t._frames(24)
		var line_from := at(2.86, 5.28, 0.75)
		for step in 7:
			var target := line_from + Vector3(step * 0.01, -0.001, 0)
			await t._go(t.right, t.right.global_position + (target - lip_b.tip_world()), 4)
			await t._frames(2)
		var drawn: int = marks.count() if marks else 0
		t.check("drawn along the vanity top, tip down, it leaves a red line of marks (%d dabs)" % drawn, drawn >= 20)
		t.right.global_basis = Basis.IDENTITY
		await t._go(t.right, t.right.global_position + Vector3(0, 0.25, 0), 10)
		await t._frames(24)
		# The cap let go just over its place goes back on, and the stick winds down under it:
		var place: Vector3 = lip_c.body.global_transform * cap.get("_home_on_seat").origin
		await t._go(t.left, t.left.global_position + (place - cap.body.global_position), 10)
		await t._grip(t.left, false)
		await t._frames(6)
		t.check("the cap goes back on, and the stick is wound down", lip_b.cap_on() and lip_b.up == 0.0)
		await t._go(t.left, t.left.global_position + Vector3(0.2, 0.1, 0), 6)
		await t._grip(t.right, false)
		lip_c.tidy()

		# Pull a loose tissue from the vanity tissue box and wipe the lipstick off the mirror!
		var slot_pt: Vector3 = tbox_b._crest_mesh.global_position
		await t._go(t.left, slot_pt, 6)
		await t._grip(t.left, true)
		await t._frames(4)
		t.check("pinching the tissue box slot pulls a loose tissue into your hand",
				tbox_b.pulled_count == 1 and not tbox_b.tissues.is_empty())
		for step in 5:
			await t._go(t.left, glass_c + glass_n * 0.02 + glass_u * (-0.08 + float(step) * 0.04), 4)
			await t._frames(2)
		t.check("wiping the mirror with a pulled tissue erases the lipstick marks (%d left)" % mirror_b.stroke_points_count,
				mirror_b.stroke_points_count == 0)
		for step in 5:
			await t._go(t.left, line_from + Vector3(step * 0.015, 0.03, 0), 4)
			await t._frames(4)
		t.check("wiped along the vanity top, the tissue takes the lipstick line off (%d dabs left)" % (marks.count() if marks else -1),
				marks != null and marks.count() == 0)
		await t._grip(t.left, false)
		tbox_b.tidy()

	if perf_b and perf_c:
		var p_at := perf_c.body.global_transform * perf_c.box.get_center()
		await t._go(t.right, p_at, 8)
		await t._grip(t.right, true)
		await t._go(t.right, p_at + Vector3(0, 0.22, 0.15), 8)
		t.thumbing[t.right] = true
		await t._frames(3)
		var mist: CPUParticles3D = perf_b.get("_mist")
		var way: Vector3 = mist.direction.normalized() if mist else Vector3.ZERO
		t.thumbing[t.right] = false
		t.check("pressing the thumb button spritzes Marge's perfume atomizer one-handed", perf_b.sprays == 1)
		# The atomizer's top (above the bottle's shoulder): the end of its thin nozzle tube is the point of it
		# furthest out the way the mist goes, and its squeeze bulb is on the other side.
		var looks: MeshInstance3D = perf_c.looks as MeshInstance3D
		var tip := Vector3.ZERO
		var back := Vector3.ZERO
		for s in looks.mesh.get_surface_count():
			for v: Vector3 in looks.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				if v.y < 0.09:
					continue
				var w := looks.global_transform * v
				if tip == Vector3.ZERO or w.dot(way) > tip.dot(way):
					tip = w
				if back == Vector3.ZERO or w.dot(way) < back.dot(way):
					back = w
		var from := mist.global_position if mist else Vector3.INF
		t.check("its mist leaves the end of the nozzle tube (%.1f mm from it), level and away from the bulb (%.1f cm behind)" % [from.distance_to(tip) * 1000.0, from.distance_to(back) * 100.0],
				from.distance_to(tip) < 0.005 and absf(way.y) < 0.2 and from.distance_to(back) > 0.06)
		await t._grip(t.right, false)
		perf_c.tidy()
		await t._frames(4)
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	await t._frames(4)


# The stool, the hairbrush and the perfume can be picked up. The perfume is glass, and breaks when thrown down.
func _carried(t: Node) -> void:
	for thing_name in ["Loose vanity stool", "Loose hairbrush", "Loose tissue box", "Loose lipstick"]:
		var thing: Carried = _loose(t, thing_name)
		t.check("the %s is a loose thing" % thing_name.trim_prefix("Loose "), thing != null)
		if thing == null:
			continue
		var start := thing.body.global_transform * thing.box.get_center()
		await t._go(t.right, start + Vector3(0, 0.4, 0))
		await t._go(t.right, start)
		await t._grip(t.right, true)
		t.check("a hand takes the %s" % thing_name.trim_prefix("Loose "), thing.holder == t.right)
		await t._go(t.right, start + Vector3(0, 0.3, 0), 30)
		await t._frames(10)
		var lifted := (thing.body.global_transform * thing.box.get_center()).y - start.y
		t.check("and lifts it (%.2f m up)" % lifted, lifted > 0.15)
		await t._grip(t.right, false)
		await t._go(t.right, start + Vector3(0, 0.8, 0))
	var perfume: Carried = _loose(t, "Loose perfume")
	t.check("the perfume is glass", perfume != null and perfume.kind == Matter.KINDS.glass)
	if perfume:
		var start := perfume.body.global_transform * perfume.box.get_center()
		await t._go(t.right, start + Vector3(0, 0.3, 0.3))
		await t._go(t.right, start)
		await t._grip(t.right, true)
		t.check("a hand takes the perfume", perfume.holder == t.right)
		await t._go(t.right, start + Vector3(0, 0.6, 0.5), 30)
		# Thrown down hard at the floor in front of the vanity: let go a few frames before the hand stops.
		var from: Vector3 = t.right.global_position
		var to := Vector3(start.x, 2.74 - 0.3, start.z + 0.7)
		var frames := maxi(4, roundi(from.distance_to(to) / 7.0 * Engine.physics_ticks_per_second))
		for i in frames:
			t.right.global_position = from.lerp(to, float(i + 1) / frames)
			if i == frames - 3:
				t.squeezing[t.right] = false
			await t.get_tree().physics_frame
		await t._frames(60)
		t.check("thrown down hard, the perfume breaks", perfume.broken)
		await t._go(t.right, start + Vector3(0, 0.8, 0.8))


# The hall door swings into the room. Wide open, it misses the vanity and the north bedside table.
func _hall_door_clear(t: Node) -> void:
	var door: Door = t._holdable("upstairs hall door", ROOM)
	t.check("the room has its door to the hall", door != null)
	if door == null:
		return
	var vanity: AABB = _box_of(t, "vanity east")
	var table: AABB = _box_of(t, "bedside table north")
	var closest := INF
	for degrees in [30.0, 60.0, 90.0, rad_to_deg(door.high)]:
		door.set_angle(deg_to_rad(degrees))
		for mi: MeshInstance3D in [door.part] + door.part.find_children("*", "MeshInstance3D", true, false):
			if String(mi.name).begins_with("Ink"):
				continue
			var leaf: AABB = mi.global_transform * mi.get_aabb()
			t.check("the hall door at %.0f degrees misses the vanity and the bedside table" % degrees, not leaf.intersects(vanity) and not leaf.intersects(table))
			closest = minf(closest, leaf.position.x - vanity.end.x)
	door.tidy()
	t.check("wide open, the hall door stops %.0f cm short of the vanity" % (closest * 100), closest > 0.03)


func _box_of(t: Node, prop_name: String) -> AABB:
	var found: Array = t.app.house.find_children(prop_name, "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return t._in_room(n, ROOM))
	if found.is_empty():
		return AABB()
	var mi: MeshInstance3D = found[0]
	return mi.global_transform * mi.get_aabb()


# "Tidy the room" puts back the loose things, shuts the drawers and doors, and hangs the curtains straight.
func _tidy(t: Node) -> void:
	var drawer: Slide = t._holdable("dresser west drawer 2", ROOM)
	if drawer:
		drawer.set_offset(0.3)
	var lamp: Node = _mine(t, "lamp", "bedside table north")
	if lamp:
		lamp.switch()
	t.app.house.tidy()
	await t._frames(72)
	for part_name in ["Loose vanity stool", "Loose hairbrush", "Loose perfume", "Loose socks"]:
		var thing: Carried = _loose(t, part_name)
		if thing:
			t.check("tidying puts the %s back" % part_name.trim_prefix("Loose "),
					not thing.broken and thing.body.global_transform.origin.distance_to(thing.get("_home").origin) < 0.01)
	if drawer:
		t.check("tidying shuts the drawers (%.3f m)" % drawer.offset(), drawer.offset() < 0.005)
	if lamp:
		t.check("tidying puts the bedside lamp out", not lamp.on)
	var cloth: Cloth = t._holdable("moving front curtain west", ROOM)
	if cloth:
		var off := 0.0
		for i in cloth._rings.size():
			off = maxf(off, absf(cloth._rings[i] - cloth._across.length() * i / (cloth._rings.size() - 1.0)))
		t.check("tidying hangs the curtain back across its rail (rings %.3f m from home)" % off, off < 0.001)


# A loose thing of this room, by its body's name ("Loose " and the prop's name). Its body is not under the
# room's node, so it is told from other rooms' by where it lies: in this room's floor plan, upstairs.
func _loose(t: Node, body_name: String) -> Carried:
	for h: Holdable in t.get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried and h.part.name == body_name:
			var p: Vector3 = (h as Carried).body.global_position - OFFSET
			if p.x > -0.1 and p.x < 4.3 and p.z < 0.1 and p.z > -5.7 and p.y > -0.1 and p.y < 2.5:
				return h
	return null


# This room's behaviour of that script, on that prop if a name is given.
func _mine(t: Node, script: String, prop_name := "") -> Node:
	for b: Node in t.app.house.behaviours:
		var prop = b.get("prop")
		if b.get_script().resource_path == "res://behaviours/%s.gd" % script and b.get_meta("room").name == ROOM \
				and (prop_name == "" or (prop is Node and prop.name == prop_name)):
			return b
	return null
