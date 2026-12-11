# Not a room: what the shared interaction parts cost a frame, timed in the real house with the player's
# hands. Run alone with `--room perf-interact`. It prints PERF INTERACT lines (microseconds on this
# machine; the headset is about four times slower) and checks only that each case was set up:
#   - grab look:  what the Grabber does each frame for two empty hands (_nearby, then nearest for each),
#                 in the kitchen; by the parents' duck, the fingertip in the shower curtain; at the kids'
#                 tub's cold tap under its curtain; and in the kitchen again with every coat lying loose
#   - buttons:    one frame of every button that is awake, with no fingertip near
#   - take:       the fingers going round the kitchen's glass, from the side and from above (clear_of
#                 and close_round, as a hand taking it does)
#   - strike:     a loose thing striking something, told to every button in the house
# It also checks that the quick ways give the slow ways' answers: cloth's one-pass reach, the shower
# curtain's rule, the awake holdables, a mesh's corner count, and a breakable thing's colour (also with
# a room's light off, and after the house is tidied, which paints some things afresh).
extends RefCounted

const ROUNDS := 200   # each timed case runs this many times; the lower quarter is printed

var t: Node


func run(tt: Node) -> void:
	t = tt
	for room: String in ["kitchen", "bathroom", "parents-bathroom", "front-hall"]:
		if not t.app.house.has_node(room):
			print("PERF INTERACT skipped: %s is not built" % room)
			return
	var grabber: HandGrabber = t.app.grabber
	# In the kitchen, hands over the floor between the counters: nothing in reach.
	var cup: Carried = t._holdable("Loose cup", "kitchen")
	t.check("perf: the kitchen has its glass", cup != null)
	if cup == null:
		return
	var middle := cup.body.global_position + Vector3(0, 0.1, 0.9)
	await t._go(t.left, middle + Vector3(-0.3, 0, 0), 20)
	await t._go(t.right, middle + Vector3(0.3, 0, 0), 20)
	await t._frames(10)
	_say("grab look kitchen", _time(func(): _look(grabber)))
	_say("buttons kitchen", _time(_buttons))
	_say("strike kitchen", _time(func(): PushButton.struck(cup.body, cup.body.global_position)))
	await _take(cup)
	_same_as_before()

	# The parents' duck on the tub's rim, a fingertip in the curtain.
	var held: Carried = t._holdable("Loose rubber duck", "parents-bathroom")
	var curtain: Cloth = t._holdable("moving shower curtain", "parents-bathroom")
	t.check("perf: the parents' bathroom has its duck and curtain", held != null and curtain != null)
	if held and curtain:
		curtain.tidy()
		var at := held.body.global_position
		t.right.global_basis = Basis.IDENTITY
		await t._go(t.right, at + Vector3(0, 0.3, 0.3), 20)
		await t._go(t.right, at, 10)
		await t._go(t.left, at + Vector3(0.25, 0.25, 0.3), 10)
		await t._frames(10)
		t.check("perf: by the duck, the right hand would take the duck", grabber.nearest(t.right, grabber._nearby()) == held)
		_same_reach(curtain, "the parents' curtain by the duck")
		_same_rule(curtain, "by the duck")
		_say("grab look duck by curtain", _time(func(): _look(grabber)))
		await t._go(t.right, at + Vector3(0, 0.3, 0.3), 10)

	# The kids' tub: a hand on the cold tap, under the curtain.
	var cold: Knob = t._holdable("moving tap bath cold", "bathroom")
	var kids: Cloth = t._holdable("moving shower curtain", "bathroom")
	t.check("perf: the kids' bathroom has its tub tap and curtain", cold != null and kids != null)
	if cold and kids:
		kids.tidy()
		var tap := cold.part.global_position
		await t._go(t.right, tap + kids._out * 0.3, 20)
		await t._go(t.right, tap, 10)
		await t._go(t.left, tap + kids._out * 0.25 + Vector3(0, 0.2, 0), 10)
		await t._frames(10)
		_same_reach(kids, "the kids' curtain by the tap")
		_same_rule(kids, "by the tap")
		_say("grab look tub tap", _time(func(): _look(grabber)))
		await t._go(t.right, tap + kids._out * 0.4, 10)

	# Every coat off its peg, lying asleep on the floor; the hands back in the kitchen.
	var coats: Array[Cloth] = []
	for jacket in ["moving jacket brown", "moving coat green", "moving jacket red"]:
		var rag: Cloth = t._holdable(jacket, "front-hall")
		if rag:
			rag._come_off()
			coats.append(rag)
	# Stand in the front hall, as whoever took them down would: a room you are not near rests, and a
	# coat in a resting room never falls, so never sleeps. Run after another room's test (garage), the
	# head is wherever that test left it.
	var origin: Node3D = t.app.player.head.get_parent()
	var origin_was := origin.global_transform
	if coats.size() > 0:
		var mid := Vector3.ZERO
		for rag in coats:
			mid += rag._sheet_mid / coats.size()
		origin.global_position += mid + coats[0]._out * 0.8 - t.app.player.head.global_position
	await t._frames(72 * 5)
	t.check("perf: the coats lie loose and asleep (%d)" % coats.filter(func(c: Cloth) -> bool: return c._sleeping_loose).size(),
			coats.size() == 3 and coats.all(func(c: Cloth) -> bool: return c.loose and c._sleeping_loose))
	await t._go(t.left, middle + Vector3(-0.3, 0, 0), 20)
	await t._go(t.right, middle + Vector3(0.3, 0, 0), 20)
	await t._frames(10)
	for rag in coats:   # a hand right on a coat lying asleep, and one a little off it
		var on: Vector3 = rag._pt(rag._columns * rag._total / 2)
		var points := [on, on + Vector3(0.05, 0, 0)]
		t.check("perf: a hand on a coat asleep on the floor is near it, and measured as before", not rag.far_from(on, 0.0) and rag.reach_from(points) == Hands.reach(t.right, rag.distance, points))
	_say("grab look kitchen, coats loose", _time(func(): _look(grabber)))
	for rag in coats:
		rag.tidy()
	origin.global_transform = origin_was
	await t._frames(10)
	await _drawn_where_points_are()
	await _swinging_kept_awake()
	await _kept_through_repaints(cup)


# With a window (not --headless), each cloth asleep is drawn where its points are: its mesh as last
# drawn, read back from the graphics, is where the physics has it. Its curtains were pushed above.
func _drawn_where_points_are() -> void:
	if DisplayServer.get_name() == "headless":
		return
	await t._frames(72 * 10)
	var asleep := 0
	var off := []
	for cloth in t.get_tree().get_nodes_in_group(Holdable.GROUP).filter(func(h) -> bool: return h is Cloth):
		var soft: SoftBody3D = cloth.soft
		if not cloth._drawn_asleep or not PhysicsServer3D.soft_body_get_state(soft.get_physics_rid(), PhysicsServer3D.BODY_STATE_SLEEPING):
			continue
		asleep += 1
		var drawn: PackedVector3Array = soft.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var worst := 0.0
		for i in drawn.size():
			worst = maxf(worst, drawn[i].distance_to(soft.get_point_transform(i)))
		if worst > 0.0001:
			off.append("%s %.4f" % [cloth.part.name, worst])
	t.check("perf: %d cloths asleep are drawn where their points are %s" % [asleep, off], asleep > 0 and off.is_empty())
	print("PERF INTERACT cloths asleep and drawn where their points are: %d" % asleep)


# How many swinging things (a hanging lamp, a plant's leaves) the physics puts to sleep only for them to
# be woken again, over five seconds with no hand near: each such wake costs physics steps.
func _swinging_kept_awake() -> void:
	var wakes := {}
	var counters := {}
	var swings := t.get_tree().get_nodes_in_group(Holdable.GROUP).filter(func(h) -> bool: return h is Swinging)
	for s: Swinging in swings:
		wakes[s] = 0
		counters[s] = func(): if not s.body.sleeping: wakes[s] += 1
		s.body.sleeping_state_changed.connect(counters[s])
	await t._frames(72 * 5)
	for s: Swinging in swings:
		s.body.sleeping_state_changed.disconnect(counters[s])
	var looping := wakes.keys().filter(func(s: Swinging) -> bool: return wakes[s] >= 2)
	print("PERF INTERACT swinging things woken again and again: %d of %d %s" % [looping.size(), swings.size(), looping.map(func(s: Swinging) -> String: return "%s %d" % [s.part.name, wakes[s]])])


# What the Grabber looks at each frame for two empty, open hands.
func _look(grabber: HandGrabber) -> void:
	var nearby := grabber._nearby()
	grabber.nearest(t.left, nearby, true, grabber._points.get(t.left, []))
	grabber.nearest(t.right, nearby, true, grabber._points.get(t.right, []))


# A cloth's one pass over its points gives what measuring each reach point on its own gives.
func _same_reach(cloth: Cloth, where: String) -> void:
	for c: XRController3D in [t.left, t.right]:
		var points := Hands.reach_points(c)
		var one_pass := cloth.reach_from(points)
		var each := Hands.reach(c, cloth.distance, points)
		t.check("perf: %s, %s hand: one pass %.6f = each point %.6f" % [where, Hands.side(c), one_pass, each], one_pass == each)


# The shower curtain's rule gives what it gave when it measured every holdable in the house.
func _same_rule(cloth: Cloth, where: String) -> void:
	for c: XRController3D in [t.left, t.right]:
		var was := true
		if Hands.reach(c, cloth.distance) < cloth.within:
			for thing: Holdable in t.get_tree().get_nodes_in_group(Holdable.GROUP):
				if thing is Carried and thing.takeable(c) and Hands.reach(c, thing.distance) < thing.within:
					was = false
		t.check("perf: the curtain's rule %s, %s hand: %s as before" % [where, Hands.side(c), was], cloth.allowed.call(c) == was)


# The awake holdables, a loose thing's corner count, and a breakable thing's colour, worked out the
# quick way, are what the slow way gives.
func _same_as_before() -> void:
	var group := t.get_tree().get_nodes_in_group(Holdable.GROUP)
	var awake := group.filter(func(h: Holdable) -> bool: return h.can_process() or (is_instance_valid(h._carrier) and h._carrier.can_process()))   # one on a loose thing awake may be anywhere
	t.check("perf: the awake holdables are those not resting, in order (%d of %d)" % [awake.size(), group.size()], Holdable.awake() == awake and awake.size() < group.size())
	var wrong := []
	for h in group:
		if h is Carried and (h as Carried).looks is MeshInstance3D:
			var looks := (h as Carried).looks as MeshInstance3D
			if Carried._corners(looks.mesh) != looks.mesh.get_faces().size():
				wrong.append(looks.name)
	t.check("perf: corner counts kept as before %s" % [wrong], wrong.is_empty())
	_colours_kept("")
	var drawn := 0
	for cloth in group.filter(func(h) -> bool: return h is Cloth):
		if cloth._draw.is_valid() and not RenderingServer.frame_pre_draw.is_connected(cloth._draw) and RenderingServer.frame_pre_draw.is_connected(cloth._draw_if_moved):
			drawn += 1
	t.check("perf: every cloth's mesh is updated by the cloth, only while it moves (%d)" % drawn, drawn > 0)


# Every thing that breaks has its pictures' colours kept (Carried._remember_colour), so a break reads
# nothing back from the graphics, and the colour worked out from them is the one Matter.colour_of gives
# reading everything afresh. Run after another room's test, the house has been tidied once already.
func _colours_kept(when: String) -> void:
	var wrong := []
	var things := 0
	var pictured := 0
	for h in t.get_tree().get_nodes_in_group(Holdable.GROUP):
		if not h is Carried or not (h as Carried).kind.has("breaks") or not (h as Carried).looks is MeshInstance3D:
			continue
		var c := h as Carried
		var looks := c.looks as MeshInstance3D
		things += 1
		var kept := true
		for surface in looks.mesh.get_surface_count():
			var picture := Matter.picture_on(looks, surface)
			if picture:
				pictured += 1
				kept = kept and c._pictures.has([looks.mesh, surface, picture])
		if not kept:
			wrong.append("not kept " + looks.name)
		elif Matter.colour_of(looks, c._pictures) != Matter.colour_of(looks):
			wrong.append("wrong " + looks.name)
	t.check("perf: the colour a break uses is kept and right for %d breakable things (%d pictured surfaces)%s %s" % [things, pictured, when, wrong],
			wrong.is_empty() and things > 0)


# The colour a break uses follows the paint, with nothing read back from the graphics as it breaks:
# with the kitchen's light off, and after a tidy, which gives each malt bottle its glass back. A picture
# painted on a glass before a tidy is read as the house is tidied, and its pieces are that colour.
func _kept_through_repaints(cup: Carried) -> void:
	var house: Node = t.app.house
	var breakables := t.get_tree().get_nodes_in_group(Holdable.GROUP).filter(func(h) -> bool: return h is Carried and (h as Carried).kind.has("breaks") and (h as Carried).looks is MeshInstance3D)
	var kept_way := func():
		for c: Carried in breakables:
			Matter.colour_of(c.looks as MeshInstance3D, c._pictures)
	var slow_way := func():
		for c: Carried in breakables:
			Matter.colour_of(c.looks as MeshInstance3D)
	_say("break colours of %d things, from what was kept" % breakables.size(), _time(kept_way, 20))
	_say("break colours of %d things, all read back" % breakables.size(), _time(slow_way, 20))
	var kitchen: Node3D = house.get_node("kitchen")
	house.light(kitchen, false)
	_colours_kept(" with the kitchen's light off")
	var bottles := t.get_tree().get_nodes_in_group(Holdable.GROUP).filter(func(h) -> bool: return h is Carried and (h as Carried).looks != null and String((h as Carried).looks.name).begins_with("malt bottle"))
	t.check("perf: the fridge has its four malt bottles (%d)" % bottles.size(), bottles.size() == 4)
	var looks := cup.looks as MeshInstance3D
	var was := looks.material_override
	var red := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	red.fill(Color.RED)
	var painted := StandardMaterial3D.new()
	painted.albedo_texture = ImageTexture.create_from_image(red)
	looks.material_override = painted
	house.tidy()   # puts the kitchen's light back on too
	await t._frames(2)
	_colours_kept(" after a tidy")
	var uvs := Matter.picture_on(looks, 0) != null
	t.check("perf: a glass given a red picture before a tidy has it read by the tidy, and breaks red (%s)" % uvs,
			not uvs or (cup._pictures.has([looks.mesh, 0, painted.albedo_texture]) and Matter.colour_of(looks, cup._pictures) == Color.RED))
	looks.material_override = was
	house.tidy()
	await t._frames(2)
	_colours_kept(" after a second tidy")


# One frame of every button that is awake.
func _buttons() -> void:
	PushButton._fingers_frame = -1
	for b: PushButton in t.get_tree().get_nodes_in_group(PushButton.GROUP):
		if b.can_process():
			b._process(1.0 / 72.0)


# A hand taking the glass: from the side, fingers level, and from above, fingers down into it.
func _take(cup: Carried) -> void:
	var wrap := Hands.fingers(t.left)
	var seen := Hands.collision_hand(t.left)
	t.check("perf: the left hand has fingers that close round things", wrap != null and seen != null)
	if wrap == null or seen == null:
		return
	var middle := cup.body.global_transform * cup.box.get_center()
	for way: Array in [["side", Basis.from_euler(Vector3(0, deg_to_rad(90), 0)), Vector3(0.05, 0, 0)], ["above", Basis.from_euler(Vector3(deg_to_rad(-90), 0, 0)), Vector3(0, 0.06, 0)]]:
		var hand := Transform3D(way[1], middle + way[2])
		var at := cup.grip_at(hand)
		var us := _time(func():
			var fit := wrap.clear_of(cup.touches, at)
			wrap.close_round(cup.touches, fit)
			wrap.open(), 20)
		_say("take glass from the %s" % way[0], us)
	await t._frames(2)


# The lower quarter of `rounds` timings of `work`, in microseconds.
func _time(work: Callable, rounds := ROUNDS) -> float:
	var times := PackedInt64Array()
	for i in rounds:
		var began := Time.get_ticks_usec()
		work.call()
		times.append(Time.get_ticks_usec() - began)
	times.sort()
	return float(times[rounds / 4])


func _say(what: String, us: float) -> void:
	print("PERF INTERACT %s: %.1f us" % [what, us])
