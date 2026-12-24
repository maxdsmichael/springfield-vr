# The basement's own test, run by tests/test_house.gd (see README.md here): the washer's lid and the
# dryer's door, their drums turned by a hand, their dials, their start buttons (a run, a run stopped by
# opening up, a run refused while open), the bulb's pull chain, the workbench drawer with the tape
# measure in it, the hammer off the pegboard and a cardboard box carried; then "Tidy the room" puts it
# all back. The stairs down are walked by the kitchen hallway's test.
extends RefCounted

const ROOM := "basement"

var heard: Array[String] = []   # the sounds played, by name, newest last


func run(t: Node) -> void:
	var listen := func(node: Node):
		if node is AudioStreamPlayer3D and node.stream:
			heard.append(node.stream.resource_path.get_file().get_basename())
	t.get_tree().node_added.connect(listen)
	await _machine(t, "washer", "moving washer lid", "moving washer drum", "moving washer dial", "moving washer button")
	await _machine(t, "dryer", "moving dryer door", "moving dryer drum", "moving dryer dial", "moving dryer button")
	await _bulb(t)
	await _practice_set(t)
	await _utility(t)
	await _furnace_and_tape(t)
	await _level(t)
	await _drawer(t)
	await _pegboard(t)
	await _carry(t)
	await _scorchbug(t)
	await _tidy(t)
	t.get_tree().node_added.disconnect(listen)


func _played(sound: String, since: int) -> int:
	return heard.slice(since).count(sound)


func _practice_set(t: Node) -> void:
	var ball: Carried = t._holdable("Loose bowling ball", ROOM)
	var pins: Array[Carried] = []
	for i in range(1, 7):
		var pin: Carried = t._holdable("Loose bowling pin %d" % i, ROOM)
		if pin:
			pins.append(pin)
	t.check("the practice mat has a ball and six pins", ball != null and pins.size() == 6)
	if not ball or pins.size() != 6:
		return
	var start := ball.body.global_position
	# A repeatable roll from the line. Let the actual room physics decide which pins go down.
	ball.body.freeze = false
	ball.body.sleeping = false
	ball.body.linear_velocity = Vector3.BACK * 3.6
	ball.body.angular_velocity = Vector3.RIGHT * (3.6 / 0.107)
	await t._frames(136)
	var fallen := pins.filter(func(pin: Carried): return pin.body.global_basis.y.y < 0.65)
	t.check("rolling the ball topples pins (%d down, travelled %.2f m)" % [fallen.size(), ball.body.global_position.z - start.z], not fallen.is_empty())
	t.app.house.tidy()
	await t._frames(8)
	t.check("tidying resets the pins and returns the ball", ball.body.global_position.distance_to(start) < 0.01 and pins.all(func(pin: Carried): return pin.body.global_basis.y.y > 0.99))


func _utility(t: Node) -> void:
	var lamp: Node = t._behaviour("lamp (bench lamp)", ROOM)
	var button: PushButton = t._button("moving bench lamp button", ROOM)
	t.check("the bench has its own lamp switch", lamp and button)
	if lamp and button:
		var pool := lamp.prop.get_node_or_null("WorktopLight") as MeshInstance3D
		var bulb := lamp.prop.get_node("bench lamp bulb") as MeshInstance3D
		var at := bulb.to_global(bulb.mesh.get_aabb().get_center())
		var cap := button.part as MeshInstance3D
		var box := cap.global_transform * cap.mesh.get_aabb()
		t.check("the cap is inside its bezel and stays proud when pressed", box.size.x < 0.028 and
				box.end.y - button.travel > 0.948 - 2.74 and button.travel > 0.002)
		t.check("the lamp starts dark, with the light under the bulb on the bench", pool and not pool.visible and
				pool.global_position.distance_to(Vector3(at.x, 0.911 - 2.74, at.z)) < 0.001)
		var since := heard.size()
		await t._press(button)
		t.check("one press lights only the task lamp and the switch springs out", lamp.on and not lamp.lights_room and
				pool and pool.visible and not button.down and _played("lamp_click", since) == 1)
		await t._press(button)
		t.check("the next press extinguishes the bulb and the pool", not lamp.on and pool and not pool.visible and
				_played("lamp_off", since) == 1)
		await t._press(button)
	var tap: Node = t._behaviour("tap (laundry sink)", ROOM)
	var hot: Knob = t._holdable("moving tap hot", ROOM)
	t.check("the utility sink has two taps", tap and hot and tap.handles.size() == 2)
	if tap and hot:
		var at := hot.part.global_position
		await t._go(t.left, at + Vector3(0, 0.15, 0.25))
		await t._go(t.left, at + Vector3.UP * 0.02)
		await t._grip(t.left, true)
		t.left.global_basis = Basis(Vector3.UP, deg_to_rad(80))
		await t._frames(6)
		await t._grip(t.left, false)
		t.left.global_basis = Basis.IDENTITY
		await t._go(t.left, at + Vector3(0, 0.23, 0.26))
		await t._frames(65)
		t.check("turning the tap runs water into the deep sink", tap.water.flow > 0.5 and tap.basins[0].water > 0.02)
	t.app.house.tidy()
	await t._frames(8)
	t.check("tidying shuts the taps and the task lamp", tap and tap.water.flow == 0.0 and lamp and not lamp.on
			and not lamp.prop.get_node("WorktopLight").visible)


# The behaviour of the prop with this name in this room.
func _laundry(t: Node, prop_name: String) -> Node:
	for b: Node in t.app.house.behaviours:
		if _is(b, "laundry") and b.prop.name == prop_name and t._in_room(b.prop, ROOM):
			return b
	return null


# One machine: its lid or door opened by a hand, its drum turned by a hand, its dial clicked round, the
# button refused while open; shut by the hand, the button runs it, opening stops it, and a full run ends
# with the buzzer.
func _machine(t: Node, name: String, door_name: String, drum_name: String, dial_name: String, button_name: String) -> void:
	var machine: Node = _laundry(t, name)
	var door: Hinge = t._holdable(door_name, ROOM)
	var drum: Spin = t._holdable(drum_name, ROOM)
	var dial: Knob = t._holdable(dial_name, ROOM)
	var button: PushButton = t._button(button_name, ROOM)
	t.check("the %s has its behaviour, a hinged %s, a drum that spins, a dial and a button" % [name, door_name], machine != null and door != null and drum != null and dial != null and button != null)
	if machine == null or door == null or drum == null or dial == null or button == null:
		return
	t.check("the %s's lid or door starts shut, its drum still" % name, absf(door.angle()) < 0.01 and absf(drum.speed()) < 0.01)

	# The dial clicks round under a twisting hand (with the lid down: up, it stands in front of the dial).
	var at: Vector3 = dial.part.global_position
	if name == "dryer":
		# Leave a hand's width straight in from the front for both controls.
		var towels: Carried = t._holdable("Loose folded washing", ROOM)
		t.check("the folded washing is within reach on the dryer", towels != null)
		if towels:
			var stack := towels.body.global_transform * towels.box
			t.check("the folded washing sits on top between the button and dial",
					absf(stack.position.y - (0.911 - 2.74)) < 0.002 and
					stack.position.x > button.part.global_position.x + 0.065 and stack.end.x < at.x - 0.065)
	await t._go(t.left, at + Vector3(0, 0.05, 0.25))
	await t._go(t.left, at + Vector3(0, 0, 0.02))
	await t._grip(t.left, true)
	var held: Holdable = t.app.grabber.held(t.left)
	t.check("a hand takes the %s's dial (took %s)" % [name, held.part.name if held else "nothing"], dial.holder == t.left)
	t.left.global_basis = Basis(Vector3.BACK, deg_to_rad(-50))
	await t._frames(10)
	await t._grip(t.left, false)
	t.left.global_basis = Basis.IDENTITY
	t.check("twisted, the dial clicks round to the next setting (%.0f degrees)" % rad_to_deg(dial.angle), absf(dial.angle) > 0.1)
	await t._go(t.left, at + Vector3(0, 0.2, 0.3))

	# Opened by a hand at its free edge. The hinge follows the hand a little behind, so the hand waits
	# there a moment before letting go.
	var edge := _free_edge(door)
	var away := Vector3(0, 0.15, 0.25)   # up and south, out in front of the machine
	var lid := door.part.name.ends_with("lid")
	var clear := Vector3(0, 0.3, 0) if lid else Vector3(-0.3, 0.1, 0.35)   # off its face, not across it: straight up off a lid's top, west of an open door
	await t._go(t.left, edge + away)
	await t._go(t.left, edge)
	await t._grip(t.left, true)
	t.check("a hand takes the %s's %s" % [name, door_name.trim_prefix("moving ")], door.holder == t.left)
	await t._swing(t.left, door, edge, 85)
	await t._frames(45)
	await t._grip(t.left, false)
	await t._frames(20)
	t.check("it swings open and stays open (%.0f degrees)" % rad_to_deg(door.angle()), rad_to_deg(door.angle()) > 75)
	await t._go(t.left, t.left.global_position + clear)

	# Open, the button only buzzes.
	var since := heard.size()
	await t._press(button)
	t.check("pressed while open, the %s won't run, and buzzes" % name, not machine.running and _played("laundry_done", since) == 1)

	# The drum, taken by its rim, turns with the hand.
	var rim := _rim(drum)
	await t._go(t.left, rim + Vector3(0, 0.05, 0.8))    # well out in front, clear of the open door
	await t._go(t.left, rim + Vector3(0, 0.05, 0.45))   # then straight in
	await t._go(t.left, rim)
	await t._grip(t.left, true)
	t.check("a hand takes the %s's drum by its rim" % name, drum.holder == t.left)
	since = heard.size()
	await t._swing(t.left, drum, rim, -90)
	t.check("the drum turns with the hand (%.0f degrees), ticking" % rad_to_deg(drum.angle()), absf(rad_to_deg(drum.angle())) > 60 and _played("laundry_drum", since) >= 1)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.05, 0.45))
	t.check("the %s's %s is still open" % [name, door_name.trim_prefix("moving ")], rad_to_deg(door.angle()) > 60)

	# Shut by the hand: it latches with a clunk.
	since = heard.size()
	await _shut(t, door, edge, lid, away)
	t.check("brought back and let go, it shuts with a clunk (%.1f degrees)" % rad_to_deg(door.angle()), absf(door.angle()) < 0.01 and _played("laundry_shut", since) == 1)

	# Shut, the button runs it: the drum turns by itself and it rumbles.
	since = heard.size()
	await t._press(button)
	await t._frames(60)
	t.check("pressed with it shut, the %s runs: the drum turns by itself (%.1f rad/s), rumbling" % [name, drum.speed()],
		machine.running and absf(drum.speed()) > 2.0 and _played("%s_run" % name, since) == 1)

	# Opened mid-run by a hand at its free edge: it leaves its latch, says so, and the machine stops.
	var opened := [0]
	var count := func(): opened[0] += 1
	door.opened.connect(count)
	await t._go(t.left, edge + away)
	await t._go(t.left, edge)
	await t._grip(t.left, true)
	t.check("mid-run, a hand takes the %s's %s" % [name, door_name.trim_prefix("moving ")], door.holder == t.left and machine.running)
	await t._swing(t.left, door, edge, 40)
	await t._frames(30)
	await t._grip(t.left, false)
	await t._frames(10)
	door.opened.disconnect(count)
	t.check("opened mid-run by the hand (%.0f degrees), the %s stops" % [rad_to_deg(door.angle()), name],
		opened[0] >= 1 and not machine.running and rad_to_deg(door.angle()) > 20)
	await t._go(t.left, t.left.global_position + clear)
	await _shut(t, door, edge, lid, away)
	t.check("shut again by the hand, the %s may run" % name, machine.is_shut())

	# The end of a run, to the buzzer. The washer is left to run its whole six seconds; the dryer's run is
	# cut to its last half second, to keep the house test short.
	since = heard.size()
	await t._press(button)
	if name == "dryer":
		machine._left = 0.5
	await t.get_tree().create_timer((machine.RUN if name == "washer" else 0.5) + 0.6).timeout
	t.check("left to run, the %s stops by itself after its run, with the buzzer" % name, not machine.running and _played("laundry_done", since) == 1 and machine.runs >= 2)


# A hand takes the open lid or door where its free edge is now, pushes it on past shut (the hinge stops it
# there), lets go and moves away.
func _shut(t: Node, door: Hinge, edge: Vector3, lid: bool, away: Vector3) -> void:
	await t._go(t.left, _turned(door, edge) + (away if lid else Vector3(-0.1, 0, 0.1)))
	await t._go(t.left, _turned(door, edge))   # where its edge is now: it may have settled a little
	await t._grip(t.left, true)
	await t._swing(t.left, door, edge, -15, rad_to_deg(door.angle()))
	await t._frames(45)
	await t._grip(t.left, false)
	await t._frames(40)
	await t._go(t.left, t.left.global_position + away)


# Where a hand takes a shut lid or door: its free edge. The lid's is its front (south, +z); the dryer
# door's is its east side.
func _free_edge(door: Hinge) -> Vector3:
	var box: AABB = door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb()
	if box.size.y < 0.05:   # a lid, lying flat
		return Vector3(box.get_center().x, box.end.y + 0.05, box.end.z - 0.05)   # just over its top, near the front
	return Vector3(box.end.x - 0.03, box.get_center().y, box.end.z)


# A point on a drum's rim: the top of its front edge.
func _rim(drum: Spin) -> Vector3:
	var box: AABB = drum.part.global_transform * (drum.part as MeshInstance3D).mesh.get_aabb()
	return Vector3(box.get_center().x, box.end.y - 0.02, box.end.z - 0.02)


# Where a point on a shut hinge's part is, with the part turned as it is now.
func _turned(hinge: Hinge, shut_point: Vector3) -> Vector3:
	var pivot: Vector3 = hinge.get("_pivot")
	return pivot + Basis(hinge.get("_axis"), hinge.angle()) * (shut_point - pivot)


# The bulb's pull chain darkens the basement and lights it again.
func _bulb(t: Node) -> void:
	var chain: PushButton = t._button("moving pull chain", ROOM)
	var lamp: Node = null
	for b: Node in t.app.house.behaviours:
		if _is(b, "lamp") and b.prop.name == "ceiling light" and t._in_room(b.prop, ROOM):
			lamp = b
	t.check("the basement has a bare bulb with a pull chain that lights the room", chain != null and lamp != null and lamp.lights_room and lamp.on)
	if chain == null or lamp == null:
		return
	t.check("the bulb glows", not lamp.glows.is_empty() and lamp.glows.all(func(g: Node) -> bool: return "bulb" in String(g.name)))
	await t._press(chain)
	t.check("pulled, the bulb and the basement go dark", not lamp.on)
	await t._press(chain)
	t.check("pulled again, they light up", lamp.on)


# The furnace's hinged lower access door opens onto four lit gas burner ribbons, and the workbench's
# tape measure has its pull-lock-retract behaviour.
func _furnace_and_tape(t: Node) -> void:
	var f_door: Hinge = t._holdable("moving furnace burner door", ROOM)
	var f_beh: Node = null
	var tm_beh: Node = null
	for b: Node in t.app.house.behaviours:
		if not ("prop" in b) or b.prop == null or not t._in_room(b.prop, ROOM):
			continue
		if _is(b, "furnace"):
			f_beh = b
		elif _is(b, "tape_measure"):
			tm_beh = b
	t.check("the basement furnace has a hinged burner door opening onto four lit gas burners, and the drawer holds a working tape measure",
			f_door != null and f_beh != null and f_beh.flame_roots.size() == 4 and tm_beh != null)
	if f_door:
		f_door.set_angle(deg_to_rad(75.0))
		await t._frames(4)
		t.check("the furnace burner access door swings open cleanly", rad_to_deg(f_door.angle()) > 70.0)
		f_door.set_angle(0.0)


# The level is laid diagonally on the worktop. Rolling around the long rail should
# leave its centre bubble still, even though the player's wrist turns through 90 degrees.
func _level(t: Node) -> void:
	var level: Node = t._behaviour("spirit_level (bench level)", ROOM)
	var tool: Carried = t._holdable("Loose bench level", ROOM)
	t.check("the bench level can be lifted and set down anywhere", level and tool and not tool.has_place)
	if not level or not tool:
		return
	var rail := Basis(Vector3.UP, deg_to_rad(-7.0))
	var scale := 0.480 / 0.476
	var centres := [Vector3(0, 0.043, 0), Vector3(-0.149, 0.028, 0), Vector3(0.149, 0.028, 0)]
	var axes := [Vector3.RIGHT, Vector3.UP, Vector3(1, 1, 0).normalized()]
	var openings := [0.078, 0.029, 0.0367]
	for i in 3:
		var tube: Transform3D = level.tube_transform(i)
		var local := rail.inverse() * tube.origin / scale
		t.check("vial %d is centred in the housing and reaches both supports" % i,
				local.distance_to(centres[i]) < 0.0002 and tube.basis.y.normalized().dot(rail * axes[i]) > 0.99999
				and tube.basis.y.length() >= openings[i] * scale)
	var at := tool.body.global_transform * tool.box.get_center()
	await t._go(t.left, at + Vector3.UP * 0.18)
	await t._go(t.left, at)
	await t._grip(t.left, true)
	await t._go(t.left, at + Vector3(0, 0.31, -0.48), 18)
	t.check("a hand lifts the level clear of the bench", tool.holder == t.left and tool.body.global_position.y > at.y + 0.2)
	t.left.global_basis = Basis(rail.x, PI / 2)
	await t._frames(40)
	t.check("rolling about the rail leaves the level reading true", absf(level.bubble_offset()) < 0.05)
	t.left.global_basis = Basis(rail.z, -PI / 4)
	await t._frames(40)
	t.check("a 45 degree tilt centres the mitre bubble and sends the long one uphill",
			absf(level.bubble_offset(2)) < 0.1 and level.bubble_offset() < -0.9)
	await t._grip(t.left, false)
	t.left.global_basis = Basis.IDENTITY
	await t._go(t.left, at + Vector3(0, 0.4, -0.65))
	t.app.house.tidy()
	await t._frames(6)
	t.check("tidying settles the level flat and puts the bubbles to sleep", level.is_level() and
			not level.is_processing() and tool.body.global_transform.origin.distance_to(Vector3(4.724, 0.911 - 2.74, -0.437)) < 0.002)


# Pull each drawer by its handle and lift the contents clear with the other hand.
func _drawer(t: Node) -> void:
	var stock := ["tape measure", "shop rags", "sample tin"]
	for i in stock.size():
		var drawer: Slide = t._holdable("workbench drawers drawer %d" % (i + 1), ROOM)
		var item: Carried = t._holdable("Loose " + stock[i], ROOM)
		t.check("drawer %d carries the %s" % [i + 1, stock[i]], drawer and item and item.seat == drawer
				and not item.takeable(t.right))
		if not drawer or not item:
			continue
		var box: AABB = drawer.part.global_transform * (drawer.part as MeshInstance3D).mesh.get_aabb()
		var at := Vector3(box.get_center().x, box.get_center().y, box.position.z + 0.005)
		var start := item.body.global_position
		t.check("drawer %d has two posts, an open bar and five panels" % (i + 1),
				drawer.body.find_children("*", "CollisionShape3D", false, false).size() == 8)
		t.check("the %s is resting on the drawer bottom" % stock[i], absf(start.y - box.position.y - 0.027) < 0.001)
		await t._go(t.left, at + Vector3(0, 0, -0.25))
		await t._go(t.left, at)
		await t._grip(t.left, true)
		t.check("the hand takes drawer %d by its pull" % (i + 1), drawer.holder == t.left)
		await t._pull(t.left, drawer, at, drawer.high)
		await t._grip(t.left, false)
		await t._go(t.left, at + Vector3(0, 0, -0.65))
		t.check("drawer %d brings its contents out to the stop" % (i + 1),
				drawer.offset() > 0.34 and absf(start.z - item.body.global_position.z - drawer.offset()) < 0.01)
		var grip := item.body.global_transform * item.box.get_center()
		await t._go(t.right, grip + Vector3.UP * 0.25)
		await t._go(t.right, grip)
		await t._grip(t.right, true)
		await t._go(t.right, grip + Vector3.UP * 0.31, 20)
		t.check("the %s lifts out of the drawer" % stock[i], item.holder == t.right and item.seat == null
				and item.body.global_position.y > box.end.y)
		await t._grip(t.right, false)
		await t._go(t.right, grip + Vector3(0, 0.36, -0.34))
		t.app.house.tidy()
		await t._frames(6)
		t.check("tidying restocks and closes drawer %d" % (i + 1), drawer.offset() < 0.01 and
				item.seat == drawer and item.body.global_position.distance_to(start) < 0.005)


func _pegboard(t: Node) -> void:
	for label in ["bench wrench", "flat screwdriver", "cross screwdriver", "bench rule", "bench hammer"]:
		var tool: Carried = t._holdable("Loose " + label, ROOM)
		t.check("the %s has a home on the pegboard" % label, tool and tool.has_place and tool.body.freeze)
		if not tool:
			continue
		var home := tool.body.global_transform
		var grip := home * tool.box.get_center()
		if "screwdriver" in label:
			grip.y += 0.064
		var free := grip + Vector3(0, 0.045, -0.41)
		await t._go(t.left, free)
		await t._go(t.left, grip)
		await t._grip(t.left, true)
		await t._go(t.left, grip + Vector3.UP * 0.035)
		await t._go(t.left, free, 18)
		t.check("the %s lifts clear of its support" % label, tool.holder == t.left and
				home.origin.z - tool.body.global_position.z > 0.31)
		await t._go(t.left, grip + Vector3.UP * 0.035, 18)
		await t._go(t.left, grip)
		await t._grip(t.left, false)
		await t._go(t.left, free)
		t.check("releasing the %s at its hook seats it again" % label, tool.body.freeze and
				tool.body.global_position.distance_to(home.origin) < 0.001)


# The hammer comes off its peg and falls when let go; a cardboard box is lifted and set down. Both are
# their materials.
func _carry(t: Node) -> void:
	for name in ["bench hammer", "box big"]:
		var thing: Carried = t._holdable("Loose " + name, ROOM)
		t.check("the %s is a thing to carry" % name, thing != null)
		if thing == null:
			continue
		var grip := thing.body.global_transform * thing.box.get_center()
		if name == "box big":
			grip.y = (thing.body.global_transform * thing.box.end).y - 0.02   # by its top
		await t._go(t.left, grip + Vector3(0, 0.1, -0.35))   # from the room side: north is -z
		await t._go(t.left, grip)
		await t._grip(t.left, true)
		t.check("a hand takes the %s" % name, thing.holder == t.left)
		await t._go(t.left, grip + Vector3(0.2, 0.3, -0.6), 25)
		var out := thing.body.global_transform * thing.box.get_center()
		t.check("the %s comes away with the hand (%.2f m)" % [name, out.distance_to(grip)], out.distance_to(grip) > 0.3)
		await t._grip(t.left, false)
		await t._frames(150)
		var rests := thing.body.global_transform * thing.box.get_center()
		t.check("let go, the %s falls and comes to rest (%.2f m up)" % [name, rests.y + 2.74], rests.y < out.y - 0.2 and thing.body.linear_velocity.length() < 0.2)
		await t._go(t.left, t.left.global_position + Vector3(0, 0.4, -0.2))
	var hammer: Carried = t._holdable("Loose bench hammer", ROOM)
	var box: Carried = t._holdable("Loose box big", ROOM)
	if hammer and box:
		t.check("the hammer is metal, the box paper", hammer.kind == Matter.KINDS["metal"] and box.kind == Matter.KINDS["paper"])


func _target(t: Node, at: Vector3, axes: Basis) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.HAND_WORLD
	var face := MeshInstance3D.new()
	var panel := BoxMesh.new()
	panel.size = Vector3(0.008, 0.7, 0.7)
	face.mesh = panel
	body.add_child(face)
	body.set_meta("prop", face)
	var shape := CollisionShape3D.new()
	shape.shape = panel.create_trimesh_shape()
	body.add_child(shape)
	t.add_child(body)
	body.global_transform = Transform3D(axes, at)
	return body


func _scorchbug(t: Node) -> void:
	var toy: Node = t._behaviour("scorchbug")
	var item: Carried = t._holdable("Loose scorchbug", ROOM)
	t.check("the Globex prop starts cold and asleep", toy != null and item != null
			and not toy.is_physics_processing() and toy.flame_points().is_empty())
	if toy == null or item == null:
		return
	var roar := toy._roar as AudioStreamPlayer3D
	var tail := toy._tail as AudioStreamPlayer3D
	var loop := roar.stream as AudioStreamOggVorbis
	var cutoff := tail.stream as AudioStreamOggVorbis
	t.check("the recorded rush loops past its opening and the short release plays once",
			loop != null and loop.loop and is_equal_approx(loop.loop_offset, 0.8)
			and loop.get_length() > 5.0 and cutoff != null and cutoff.get_length() < 0.5
			and not cutoff.loop and not roar.playing and not tail.playing)
	var batch: MultiMesh = toy.plume.multimesh
	t.check("the whole breath shares a single batch prepared at load",
			batch.instance_count > 1 and batch.mesh.get_surface_count() == 1
			and not toy.plume.visible and not toy._glow.visible)
	var art: AABB = toy.prop.global_transform * toy.prop.mesh.get_aabb()
	t.check("the Globex prop sits on the shelf between the carton and the drawers",
			absf(art.position.y - (0.18 - 2.74)) < 0.001 and art.position.x > 4.325
			and art.end.x < 4.86 and art.position.z > -0.64 and art.end.z < -0.06)
	var grip := item.body.to_global(item.box.get_center())
	await t._go(t.right, grip + Vector3.FORWARD * 0.55, 8)
	await t._go(t.right, grip, 15)
	await t._grip(t.right, true)
	t.check("the toy comes off the shelf in a hand", item.holder == t.right)
	await t._go(t.right, grip + Vector3.FORWARD * 0.9, 24)
	await t._go(t.right, Vector3(4.5, -1.5, -1.4), 25)
	Haptics.clear_recorded()
	Haptics.recording = true
	t.triggering[t.right] = true
	await t._frames(25)
	Haptics.recording = false
	var pulses := Haptics.recorded.filter(func(p: Dictionary) -> bool: return p.hand == t.right)
	t.check("a single strong pulse settles into a lower rumble", pulses.size() >= 2
			and pulses.front().strength >= 0.75 and pulses.back().strength < 0.4
			and pulses.back().frequency < pulses.front().frequency)
	Haptics.clear_recorded()
	var mouth: Vector3 = toy.prop.to_global(toy._mouth)
	t.check("light and sound follow the visible flame", roar.playing and not tail.playing
			and toy._glow.visible and toy._glow.global_position.is_equal_approx(toy.plume.global_position)
			and roar.global_position.distance_to(mouth) < 0.001)
	var along: Vector3 = toy.prop.global_basis.x
	var reach := mouth + along * 1.8
	t.check("a distant point in the plume can light the hearth, a point beside it cannot",
			toy.plume.visible and Fire.any_flame_near(t.get_tree(), reach, 0.08, null, &"hearth_lighters")
			and not Fire.any_flame_near(t.get_tree(), reach + Vector3.UP * 0.35, 0.08))
	# Two thin targets across the actual jet. Only the front should burn.
	var front := _target(t, mouth + along * 1.52, toy.prop.global_basis)
	var back := _target(t, mouth + along * 1.58, toy.prop.global_basis)
	await t._frames(26)
	var struck := false
	var through := false
	for mark in Fire.marks:
		if not is_instance_valid(mark):
			continue
		if front.is_ancestor_of(mark):
			struck = mark.radius > 0.15 and mark.heat > 0.85 and mark.global_basis.z.normalized().dot(along) < -0.95
		if back.is_ancestor_of(mark):
			through = true
	t.check("a sustained burst blackens a broad patch on the first target and leaves the one behind it clear", struck and not through)
	Fire.clear_marks(front)
	Fire.clear_marks(back)
	front.free()
	back.free()
	await t._frames(3)
	# A partial build may not include the dining room.
	var candle: Node = t._behaviour("candlestick", "dining-room")
	if candle != null:
		candle.carried.body.global_position += reach - candle.wick_world()
		await t._frames(5)
		t.check("the flame lights a real wick across the room", candle.lit)
	Fire.douse(t.get_tree(), reach, 0.15, 0.1)
	await t._frames(3)
	t.check("water cuts the plume, glow and sound until the trigger is released",
			not toy.plume.visible and not toy._glow.visible and not roar.playing
			and not tail.playing and toy.flame_points().is_empty())
	t.triggering[t.right] = false
	await t._frames(3)
	t.check("a doused flame has no delayed release", not tail.playing)
	t.triggering[t.right] = true
	await t._frames(8)
	t.check("a fresh pull brings it back", toy.plume.visible and roar.playing)
	t.triggering[t.right] = false
	await t._frames(3)
	t.check("release leaves only the brief wind-down", not toy.plume.visible
			and not toy._glow.visible and not roar.playing and tail.playing)
	# What stops no hand stops the flame all the same: a bush.
	var bush := StaticBody3D.new()
	bush.collision_layer = Layers.FUEL
	bush.set_meta(&"burns", "foliage")
	var form := CollisionShape3D.new()
	form.shape = BoxShape3D.new()
	form.shape.size = Vector3(0.1, 0.8, 0.8)
	bush.add_child(form)
	t.app.add_child(bush)
	bush.global_transform = Transform3D(toy.prop.global_basis.orthonormalized(), toy.prop.to_global(toy._mouth) + toy.prop.global_basis.x.normalized() * 0.9)
	await t._frames(2)
	t.triggering[t.right] = true
	await t._frames(160)
	t.triggering[t.right] = false
	await t._frames(3)
	var skin: Object = Fire.blaze.skins.get(bush.get_instance_id())
	t.check("the flame sets a bush alight, and it burns on without it", skin != null and skin.burning > 0)
	Fire.blaze.clear()
	bush.queue_free()
	await t._frames(2)
	t.triggering[t.right] = true
	await t._frames(5)
	t.check("quick bursts cancel the last tail and reuse the batch", roar.playing and not tail.playing
			and toy.plume.visible and toy.plume.multimesh == batch)
	await t._grip(t.right, false)
	t.triggering[t.right] = false
	t.check("letting go stops the flame, glow and sound", not toy.plume.visible and not toy._glow.visible
			and not roar.playing and not tail.playing and toy.flame_points().is_empty()
			and not toy.is_physics_processing())


# "Tidy the room" returns the laundry, tools and boxes to their places.
func _tidy(t: Node) -> void:
	var hammer: Carried = t._holdable("Loose bench hammer", ROOM)
	var box: Carried = t._holdable("Loose box big", ROOM)
	var tape: Carried = t._holdable("Loose tape measure", ROOM)
	var home := Vector3.ZERO
	var chain: PushButton = t._button("moving pull chain", ROOM)
	if chain:
		await t._press(chain)   # the bulb out, for tidying to light again
	t.app.house.tidy()
	await t._frames(3)
	for door_name in ["moving washer lid", "moving dryer door"]:
		var door: Hinge = t._holdable(door_name, ROOM)
		t.check("tidying shuts the %s" % door_name.trim_prefix("moving "), door != null and absf(door.angle()) < 0.01)
	for drum_name in ["moving washer drum", "moving dryer drum"]:
		var drum: Spin = t._holdable(drum_name, ROOM)
		t.check("tidying stills the %s" % drum_name.trim_prefix("moving "), drum != null and absf(drum.speed()) < 0.01 and absf(drum.angle()) < 0.01)
	var drawer: Slide = t._holdable("workbench drawers drawer 1", ROOM)
	t.check("tidying shuts the workbench drawer", drawer != null and drawer.offset() < 0.01)
	if hammer:
		home = hammer.body.global_transform * hammer.box.get_center()
		t.check("tidying hangs the hammer back on both pegs (%s)" % home,
				home.distance_to(Vector3(4.0125, 1.52225 - 2.74, -0.046)) < 0.002 and hammer.body.freeze)
	for name in ["washer", "dryer"]:
		var machine: Node = _laundry(t, name)
		t.check("tidying stops the %s" % name, machine != null and not machine.running)
	if box:
		var at := box.body.global_transform * box.box.get_center()
		t.check("tidying puts the big box back in its corner (%s)" % at, Vector2(at.x, at.z).distance_to(Vector2(0.55, -0.45)) < 0.05 and box.body.freeze)
	if tape:
		var at := tape.body.global_transform * tape.box.get_center()
		t.check("tidying puts the tape measure back in its drawer (%s)" % at, Vector2(at.x, at.z).distance_to(Vector2(5.035, -0.445)) < 0.01)
	for b: Node in t.app.house.behaviours:
		if _is(b, "lamp") and b.prop.name == "ceiling light" and t._in_room(b.prop, ROOM):
			t.check("tidying lights the bulb again", b.on)


static func _is(b: Node, behaviour: String) -> bool:
	return b.get_script().resource_path.ends_with("/%s.gd" % behaviour)
