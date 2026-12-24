# Behaviour "garden_hose": the coiled hose on the garage wall is the hose.
#
# The game drew a tap on the wall, three loops of hose hung over it, and a tail running from the coil
# to a nozzle. Those are this prop's parts (rooms/garage/spec.json), and they are what works:
#   - The nozzle is a loose part. Take it and the hose pays out behind it: first the tail, then the
#     coil a loop at a time, the outer loop first. The loop being paid out is drawn here, as much of
#     it as is still on the hook, with the run from there to the nozzle. Hose never goes back on by
#     itself: what is out and not needed sags. Hang the nozzle up (let go of it at its place) and
#     it all winds back. Taken out through the garage's big door, it runs through the doorway, not
#     through the wall beside it, and it goes round what stands on the garage floor (the car, the
#     workbench), not through them: pulled tight it bends round their corners, and slack it drops
#     to the floor there.
#   - A lead joins the tap's spout to the coil, so the hose is plugged in.
#   - Water comes only while the tap's handle (the part "moving hose tap", a knob) is turned on.
#     The thumb button of the hand holding the nozzle shuts and opens the nozzle; its trigger
#     pushes the water further.
#   - The stream is one smooth tube along the path water really takes, as far as the first thing
#     it strikes. A Water (lib/water.gd) at that spot does the rest: puddles, filling, a hand in it.
#
# The hose that is paid out, the stream and the Water hang under the nozzle's body, not under this
# node: the nozzle leaves the garage, and what is under a room's own nodes is drawn only while that
# room is (lib/room_view.gd).
extends Node3D

# The hose on its hook, from the tap's end to the nozzle's. Named in full, so the build gives each
# an outline of its own, to hide with it (tools/blender/bake_ink.py).
const WRAPS := ["hose loop 3", "hose loop 2", "hose loop 1", "hose tail"]
const BINS := 24            # points found round one loop
const LEAD_JOINS := 20      # the lead from the spout meets the inner loop at this point of it, on its far shoulder
const HOSE_SIDES := 8
const HOSE_RUN := 96        # max subdivisions per straight span so long wraps stay smooth around corners
const SLACK := 1.03         # hose paid out for each metre the nozzle is from the coil
const MAX_EXTEND := 28.0    # telescopic snake/baton reach so the hose can wrap all 4 sides of Marge's car
const RETRACT_SPEED := 10.5 # metres a second: smooth baton collapse of extended hose as you walk back
const REWIND := 6.5         # metres a second, winding back onto the wall hook
const JET_SIDES := 6
const JET_POINTS := 48      # along the stream
const JET_STEP := 0.025     # fine ballistic step so high-pressure jets never tunnel across seams
const JET_FLIGHT := 2.4     # seconds: as long as a stream is followed
const JET_GRAVITY := 9.8

static var _tube_ring := {}
static var _tube_indices := {}
static var _tube_bands := {}

var app: Node
var prop: Node3D
var spigot_knob: Knob
var nozzle: Carried
var water: Water
var nozzle_valve_open := true
var spraying := false
var paid := 0.0                              # metres of hose off the hook
var length := 0.0                            # metres of hose on the hook when it is all there
var jet := PackedVector3Array()              # the stream's middle line, from the nozzle to where it lands

var _sides := 16 if Settings.pc_detail else HOSE_SIDES
var _jet_sides := 12 if Settings.pc_detail else JET_SIDES
var _shapes: GDScript                        # the PC's drawings. The Quest has none
var _wraps: Array[MeshInstance3D] = []
var _stored := PackedVector3Array()          # the hose's middle line on the hook, in the world, from the tap's end
var _along := PackedFloat32Array()           # metres along it to each point
var _starts := PackedInt32Array()            # where in it each wrap starts, and where the last ends
var _radius := 0.02
var _swatch := Vector2.ZERO                  # where on the game's palette the hose's colour is: what is drawn here is that colour too
var _tip := Vector3.FORWARD                  # in the nozzle's own frame: the way it sprays,
var _mouth := Vector3.ZERO                   # where the water leaves it,
var _back := Vector3.ZERO                    # and where the hose goes into it
var _hose: MeshInstance3D
var _stream: MeshInstance3D
var _rewinding := false
var _thumb_was := false
var _drawn_to := Vector3.INF
var _drawn_paid := -1.0
var _doorway := AABB()                       # the garage's big door, shut: the hole the hose goes out by
var _in_the_way: Array[Rect2] = []           # seen from above (x and z): the fixed things standing on this room's floor
var _over_roof := false
var _car_index := -1
var _car: Node3D
var _car_stood: Transform3D                  # where the car was when its box was read. In the town it drives away and comes back,
var _car_own := AABB()                       # and this is that box in its own frame
var _car_box := AABB()
var _roof_heights := {}   # sampled only where a paid-out hose crosses the car
var _door_panels: Array[MeshInstance3D] = []
var _door_indices: Array[int] = []
var _supports: Array[AABB] = []
var _room_box := AABB()                      # this room, if the house knows it: a corner to turn must be inside it
var _route_for := [Vector3.INF, Vector3.INF]   # the ends the last route was found for,
var _route_is := PackedVector3Array()        # and that route
var _haptic_cd := 0.0
var _runoff_tint := 0.0                      # 0 = clean water, 1 = muddy car-wash runoff


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop
	var handle := prop.find_child("moving hose tap", false, false)
	spigot_knob = handle.find_children("*", "Knob", false, false)[0]
	spigot_knob.turned.connect(func(_steps: int): set_physics_process(true))
	var nozzle_mesh := prop.find_child("hose nozzle", false, false) as MeshInstance3D
	nozzle = nozzle_mesh.get_meta("carried")
	for wrap: String in WRAPS:
		_wraps.append(prop.find_child(wrap, false, false) as MeshInstance3D)
	var uvs = _wraps[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	if uvs != null and uvs.size() > 0:
		_swatch = uvs[0]
	if Settings.pc_detail:   # a paint of its own, to look like rubber: other things in the garage wear the old one
		_shapes = load("res://lib/pc_shapes/toolbox.gd")
		var rubber := _wraps[0].get_active_material(0).duplicate() as BaseMaterial3D
		rubber.remove_meta("stuff")
		for wrap in _wraps:
			wrap.material_override = rubber
	_measure(nozzle_mesh)
	_hose = _drawn("hose paid out", _wraps[0].get_active_material(0), nozzle.body)
	app.house.outline(_hose)
	_add_lead()
	if _shapes:
		_draw_fittings(nozzle_mesh, handle)
	_add_water()
	nozzle.taken.connect(_on_nozzle_taken)
	nozzle.released.connect(func(_c: XRController3D): set_physics_process(true))
	nozzle.put_back.connect(_wind_back)
	_find_doorway.call_deferred()   # once every prop in the room has its behaviour
	set_physics_process(false)


func _find_doorway() -> void:
	var room: Node = get_meta("room", null)
	for b: Node in app.house.behaviours:
		if b != self and b.get_meta("room", null) == room and b.has_method("door_box"):
			_doorway = b.door_box()
	if room == null:
		return
	# What the hose goes round: every fixed prop of this room that stands on the floor and is big
	# enough to be in the way. Seen from above, a little bigger than it is, so the hose lies clear.
	_room_box = app.house.view.rooms.get(String(room.name), AABB())
	var ground := _floor_under(prop.global_position)
	for mi: Node in room.get_children():
		var info: Dictionary = app.house.extras(mi)
		if mi == prop or not mi is MeshInstance3D or info.get("kind", "") != "prop" or info.get("tag", "") != "fixed":
			continue
		var box: AABB = mi.global_transform * (mi as MeshInstance3D).mesh.get_aabb()
		if box.position.y > ground + 0.3 or box.size.y < 0.5 or minf(box.size.x, box.size.z) < 0.4:
			continue
		var is_car: bool = info.get("behaviour", "") == "marges_car"
		for part: MeshInstance3D in mi.find_children("*", "MeshInstance3D", true, false):
			if not part.mesh or not House.extras(part).has("kind"):
				continue
			if is_car and String(part.name).begins_with("moving car door"):
				_door_panels.append(part)
				continue
			box = box.merge(part.global_transform * part.mesh.get_aabb())
		if is_car:
			_car_index = _in_the_way.size()
			_car = mi
			_car_stood = mi.global_transform
			_car_own = _car_stood.affine_inverse() * box
			_car_box = box
		_add_obstacle(box)
	for door in _door_panels:
		_door_indices.append(_in_the_way.size())
		_add_obstacle(door.global_transform * door.get_aabb())


func _add_obstacle(box: AABB) -> void:
	_supports.append(box)
	_in_the_way.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(_radius + 0.04))


func _obstacle_moved(index: int, box: AABB) -> void:
	_supports[index] = box
	_in_the_way[index] = Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(_radius + 0.04)
	_route_for[0] = Vector3.INF
	_route_is.clear()
	_roof_heights.clear()
	_drawn_paid = -1.0


# A door can swing against slack hose even if the nozzle hasn't moved. And the car itself may stand somewhere else.
func _update_car() -> void:
	if _car and _car.global_transform != _car_stood:
		_car_stood = _car.global_transform
		_car_box = _car_stood * _car_own
		_obstacle_moved(_car_index, _car_box)
	for i in _door_panels.size():
		var panel := _door_panels[i]
		var box := panel.global_transform * panel.get_aabb()
		if not _supports[_door_indices[i]].is_equal_approx(box):
			_obstacle_moved(_door_indices[i], box)


# A mesh of this behaviour's own, drawn in the world's frame.
func _drawn(called: String, paint: Material, under: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = called
	mi.mesh = ArrayMesh.new()
	mi.material_override = paint
	mi.top_level = true
	mi.visible = false
	under.add_child(mi)
	mi.global_transform = Transform3D.IDENTITY
	return mi


# Where the game hung the hose: the middle line of each loop and of the tail, found from their own
# meshes, so the hose that is paid out leaves the hook along the hose that was drawn there.
func _measure(nozzle_mesh: MeshInstance3D) -> void:
	var ring: AABB = _wraps[0].global_transform * _wraps[0].mesh.get_aabb()
	var centre := ring.get_center()
	var flat := Vector3.ZERO   # the loops hang flat against the wall: this is the way out from it
	flat[ring.size.min_axis_index()] = 1.0
	_radius = ring.size[ring.size.min_axis_index()] / 2.0
	var side := flat.cross(Vector3.UP)
	var tail_bins := _bins(_wraps[3], centre, side)
	if not tail_bins.has(1) and tail_bins.has(BINS - 2):   # the tail runs round the other way: measure that way round
		side = -side
		tail_bins = _bins(_wraps[3], centre, side)
	for w in 3:
		var bins := _bins(_wraps[w], centre, side)
		var round_it := range(BINS).filter(func(i: int) -> bool: return bins.has(i))
		_starts.append(_stored.size())
		var top: Vector3 = (bins[round_it[0]] + bins[round_it[-1]]) / 2.0
		_stored.append(top)
		for i: int in round_it:
			_stored.append(bins[i])
		_stored.append(top)
	_starts.append(_stored.size())
	# The nozzle: the hose goes in at the end nearest the tail, and the water leaves at the other.
	var orig_tail_bins := tail_bins
	var orig_first := 0
	while orig_first < 4 and not orig_tail_bins.has(orig_first):
		orig_first += 1
	var orig_last := orig_first
	while orig_tail_bins.has(orig_last + 1):
		orig_last += 1
	var orig_tail_end: Vector3 = orig_tail_bins.get(orig_last, _stored[_stored.size() - 1])
	var to_local := nozzle_mesh.global_transform.affine_inverse()
	var faces := nozzle_mesh.mesh.get_faces()
	var far := 0.0
	var near_sum := Vector3.ZERO
	var near_count := 0
	for v: Vector3 in faces:
		var d := (to_local * orig_tail_end).distance_to(v)
		if d > far:
			far = d
			_mouth = v
		if d < _radius * 1.6:
			near_sum += v
			near_count += 1
	_back = near_sum / maxf(near_count, 1.0) if near_count > 0 else to_local * orig_tail_end
	_tip = (_mouth - _back).normalized()
	_mouth = _back + _tip * (_mouth - _back).dot(_tip)   # on the nozzle's middle line

	# Rest the tail and nozzle flat along the wall under gravity instead of protruding 32 cm horizontally
	# out from the wall: curve down the front side of the outer loop while tucking smoothly back to the
	# inner loop's wall plane, then drape straight downward with the brass nozzle hanging vertically.
	var inner_c: Vector3 = (_wraps[0].global_transform * _wraps[0].mesh.get_aabb()).get_center()
	var outer_c: Vector3 = (_wraps[2].global_transform * _wraps[2].mesh.get_aabb()).get_center()
	var wall_x_plane := inner_c.dot(flat)
	var outer_bins := _bins(_wraps[2], centre, side)
	var outer_top := _stored[_starts[3] - 1]
	var tail_pts := PackedVector3Array()
	tail_pts.append(outer_top)
	var last_loop_pt := outer_top
	for b_idx in range(1, 8):
		if outer_bins.has(b_idx):
			var p: Vector3 = outer_bins[b_idx]
			var tuck := clampf(float(b_idx) / 7.0, 0.0, 1.0)
			var cur_x := p.dot(flat)
			p += flat * ((wall_x_plane - cur_x) * tuck)
			tail_pts.append(p)
			last_loop_pt = p
	var hang_bottom := last_loop_pt + Vector3.DOWN * 0.24 + side * 0.025
	var p_ctrl1 := last_loop_pt + (Vector3.DOWN * 0.10 + side * 0.03)
	var p_ctrl2 := hang_bottom + Vector3.UP * 0.09
	for s_i in range(1, 9):
		var u := float(s_i) / 8.0
		tail_pts.append(last_loop_pt.bezier_interpolate(p_ctrl1, p_ctrl2, hang_bottom, u))

	for tp: Vector3 in tail_pts:
		_stored.append(tp)

	_redraw(_wraps[3], _shapes.smooth(tail_pts, false) if _shapes else tail_pts)

	# Hang the loose brass nozzle vertically at the bottom of the resting tail, flat against the wall:
	var wanted_tip := (Vector3.DOWN * 0.985 + side * 0.12).normalized()
	var rot_q := Quaternion(_tip, wanted_tip)
	var rest_basis := Basis(rot_q)
	var nozzle_local_in_body := nozzle.body.global_transform.affine_inverse() * nozzle_mesh.global_transform
	var back_in_body := nozzle_local_in_body * _back
	var new_body_basis := rest_basis * nozzle_local_in_body.basis.inverse()
	var new_body_origin := hang_bottom - new_body_basis * back_in_body
	var new_home := Transform3D(new_body_basis.orthonormalized(), new_body_origin)
	nozzle.body.global_transform = new_home
	nozzle._home = new_home

	_stored.append(nozzle_mesh.global_transform * _back)
	_starts.append(_stored.size() - 1)
	_along.resize(_stored.size())
	_along[0] = 0.0
	for i in range(1, _stored.size()):
		_along[i] = _along[i - 1] + _stored[i].distance_to(_stored[i - 1])
	length = _along[_along.size() - 1]


# A wrap on the hook drawn anew, along this line in the world. Its outline goes with it.
func _redraw(wrap: MeshInstance3D, line: PackedVector3Array) -> void:
	var mesh := ArrayMesh.new()
	tube(mesh, wrap.global_transform.affine_inverse() * line, _radius, _radius, _sides, _swatch)
	mesh.surface_set_material(0, _wraps[0].get_active_material(0))
	wrap.mesh = mesh
	for child in wrap.get_children():
		if child is MeshInstance3D and child.material_override == app.house.ink_material:
			child.mesh = mesh
		elif child is MeshInstance3D and child.material_override == app.house.line_material:
			child.mesh = ArrayMesh.new()


# On the PC the loops are as round as the rest of the hose, and the metal at its ends is drawn.
func _draw_fittings(nozzle_mesh: MeshInstance3D, handle: MeshInstance3D) -> void:
	for w in 3:
		_redraw(_wraps[w], _shapes.smooth(_stored.slice(_starts[w], _starts[w + 1] - 1), true))
	for part: MeshInstance3D in _wraps + [_hose, get_node("hose lead")]:
		Stuff.whole(part, "rubber")
	_shapes.nozzle(nozzle_mesh, _back, _mouth)
	_shapes.tap(prop, handle)


# The middle of a wrap's tube in each of BINS slices round the coil's centre, counted from the top.
func _bins(wrap: MeshInstance3D, centre: Vector3, side: Vector3) -> Dictionary:
	var sums := {}
	var counts := {}
	var faces := wrap.mesh.get_faces()
	for i in range(0, faces.size(), 3):   # by the middle of each face: that lies between two of the tube's rings, well inside a slice
		var p := wrap.global_transform * ((faces[i] + faces[i + 1] + faces[i + 2]) / 3.0)
		var d := p - centre
		var bin := int(wrapf(atan2(d.dot(side), d.y), 0.0, TAU) / TAU * BINS) % BINS
		sums[bin] = sums.get(bin, Vector3.ZERO) + p
		counts[bin] = counts.get(bin, 0) + 1
	for bin: int in sums:
		sums[bin] /= float(counts[bin])
	return sums


# The point `metres` along the hose on its hook, from the tap's end.
func _on_hook(metres: float) -> Vector3:
	var i := _index_at(metres)
	var span := _along[i + 1] - _along[i]
	return _stored[i].lerp(_stored[i + 1], clampf((metres - _along[i]) / span, 0.0, 1.0) if span > 0.0 else 0.0)


func _index_at(metres: float) -> int:
	var i := _along.bsearch(metres) - 1
	return clampi(i, 0, _stored.size() - 2)


# How many of the coil's three loops still hang whole on the hook.
func loops_on_hook() -> int:
	var kept := length - paid
	var whole := 0
	for w in 3:
		if kept >= _along[_starts[w + 1] - 1] - 0.001:
			whole += 1
	return whole


# The hose from the spout to the coil: tucks tightly back toward the wall right underneath the spigot
# pipe and up into the inner loop's crown so no diagonal bar cuts across the open middle of the coil.
func _add_lead() -> void:
	var tap := prop as MeshInstance3D
	var low := INF
	for v: Vector3 in tap.mesh.get_faces():
		low = minf(low, (tap.global_transform * v).y)
	var spout := Vector3.ZERO
	var count := 0
	for v: Vector3 in tap.mesh.get_faces():
		var p := tap.global_transform * v
		if p.y < low + 0.003:
			spout += p
			count += 1
	spout /= float(count)
	var top := _starts[1] - 1   # the inner loop's last point: its top crown right behind the spigot
	var meets := maxi(1, top - 2)
	var line := _stored
	if _shapes:   # into the middle of the loop that is drawn there
		line = _shapes.smooth(_stored.slice(0, top), true)
		top = line.size() - 4
		meets = top - 6
	var joins := line[meets]
	var points := PackedVector3Array()
	var c0 := spout + Vector3.UP * (_radius * 0.7)
	var c1 := spout + Vector3.DOWN * 0.042
	var c2 := Vector3(joins.x, minf(spout.y - 0.030, joins.y - 0.045), joins.z)
	if _shapes:
		c2 = joins - (line[meets + 1] - joins).normalized() * 0.06
	for i in 15:
		points.append(c0.bezier_interpolate(c1, c2, joins, float(i) / 14.0))
	for i in range(meets + 1, top + 1):
		points.append(line[i])
	var lead := _drawn("hose lead", _wraps[0].get_active_material(0))   # it stays in the garage
	tube(lead.mesh, points, _radius, _radius, _sides, _swatch)
	lead.visible = true
	app.house.outline(lead)


func _add_water() -> void:
	water = Water.new()
	water.name = "hose water"
	water.top_level = true
	nozzle.body.add_child(water)
	water.past = [nozzle.body.get_rid()]
	var streaks := ShaderMaterial.new()
	streaks.shader = Shader.new()
	streaks.shader.code = Water.STREAKS
	streaks.set_shader_parameter("water", Water.COLOUR)
	_stream = _drawn("hose stream", streaks, nozzle.body)


func _on_nozzle_taken(hand: XRController3D) -> void:
	_thumb_was = app.grabber.pressing_thumb(hand)
	_rewinding = false
	# It turns in the hand to spray the way the hand points, and lies in the fist.
	var turned := Basis(Quaternion(_tip, Vector3.FORWARD))
	nozzle._grip = Transform3D(turned, Hands.GRIP + Vector3(0, 0, -0.02) - turned * ((_back + _mouth) / 2.0))
	nozzle._wanted = (hand.global_transform * nozzle._grip).origin
	set_physics_process(true)
	var anchor: Node3D = app.grabber.anchor_of(hand)
	if is_instance_valid(anchor) and Hands.fingers(hand):   # the hand you see takes it again as it now lies
		nozzle.body.global_transform = hand.global_transform * nozzle._grip
		await get_tree().physics_frame
		await get_tree().physics_frame
		if is_instance_valid(anchor) and nozzle.holder == hand:
			var at := Hands.fingers(hand).fit_carried(nozzle, hand.global_transform)
			anchor.global_transform = at
			Hands.fingers(hand).close_round(nozzle.touches, at)


func spigot_flow() -> float:
	return clampf(spigot_knob.angle / deg_to_rad(180.0), 0.0, 1.0)


func spigot_power() -> float:
	var open := spigot_flow()
	return open * (0.48 + 1.02 * open * open)


func open_spigot(fraction := 1.0) -> void:
	spigot_knob.turn_to(clampf(fraction, 0.0, 1.0) * deg_to_rad(180.0))
	set_physics_process(true)


func run(on: bool) -> void:   # every tap in the house, for a picture (main.gd, --taps)
	open_spigot(1.0 if on else 0.0)


func _hung_up() -> bool:
	return nozzle.holder == null and nozzle.body.freeze and nozzle.body.global_position.distance_to(nozzle._home.origin) < 0.01


func _wind_back() -> void:
	_rewinding = true
	if paid > 0.5:
		Sounds.play("hose_rewind", prop.global_position, -6.0)
	set_physics_process(true)


# Pay out what the nozzle needs, or wind back; then draw the loops that are whole, and the rest.
func _update_hose() -> void:
	var dt := get_physics_process_delta_time()
	var end := nozzle.body.to_global(_back)
	if paid > 0.0 or not _hung_up():
		_update_car()
	if _rewinding:
		var rate := maxf(REWIND, RETRACT_SPEED) if paid > length else REWIND
		paid = move_toward(paid, 0.0, rate * dt)
		_rewinding = paid > 0.0
	elif not _hung_up():
		paid = maxf(paid, 0.02)
		# Pay out the three wall loops first, then telescope smoothly out of itself up to MAX_EXTEND
		# so the player can wrap all four sides of Marge's car without the nozzle ever pulling free;
		# walking back collapses any extended length right back into the hose like an extendable baton!
		var needed := 0.02
		for attempt in 4:
			var hook_kept := clampf(length - paid, 0.0, length)
			needed = minf(MAX_EXTEND, _run(_on_hook(hook_kept), end) * SLACK)
			if needed <= paid + 0.001:
				break
			paid = needed
		if paid > length and needed < paid - 0.01:
			paid = maxf(length, move_toward(paid, maxf(length, needed), RETRACT_SPEED * dt))
		var from := _on_hook(clampf(length - paid, 0.0, length))
		var over := _run(from, end) - paid
		if over > 0.05 and paid >= MAX_EXTEND - 0.01:   # beyond 28 m safety limit: hold nozzle without dropping grip
			var way := _route(from, end)
			var pull := (end - (way[way.size() - 1] if way.size() > 0 else from)).normalized()
			nozzle.body.global_position -= pull * over
			nozzle.body.linear_velocity -= pull * maxf(nozzle.body.linear_velocity.dot(pull), 0.0)
			end = nozzle.body.to_global(_back)
	if is_equal_approx(paid, _drawn_paid) and end.distance_to(_drawn_to) < 0.001:
		return
	_drawn_paid = paid
	_drawn_to = end
	var kept := length - paid
	var hook_kept_draw := clampf(kept, 0.0, length)
	for w in 4:
		_wraps[w].visible = paid <= 0.0 or kept >= _along[_starts[w + 1] - (1 if w < 3 else 0)] - 0.001
	_hose.visible = paid > 0.0
	if paid <= 0.0:
		return
	# As much of the wrap being paid out as is still on the hook...
	var at := _index_at(hook_kept_draw)
	var wrap := 3
	while wrap > 0 and _starts[wrap] > at:
		wrap -= 1
	var points := PackedVector3Array()
	if kept > 0.001:
		for i in range(_starts[wrap], at + 1):
			points.append(_stored[i])
	var leaves := _on_hook(hook_kept_draw)
	if points.is_empty() or points[points.size() - 1].distance_to(leaves) > 0.005:
		points.append(leaves)
	# ...and the run from there to the nozzle, hanging by as much as is out and not needed.
	var onward := (_stored[at + 1] - _stored[at]).normalized()
	var into := nozzle.body.global_basis * _tip
	# Each stretch between two turns gets its share of the hose that is out. Where it turns it hangs
	# as low as what is out and not needed lets it, down to the floor.
	var stops := PackedVector3Array([leaves]) + _route(leaves, end) + PackedVector3Array([end])
	var taut := _run(leaves, end)
	var droop := 0.53 * sqrt(maxf(paid * paid - taut * taut, 0.0))
	var whole := 0.0
	for i in range(1, stops.size()):
		if i < stops.size() - 1 and not _over_roof:
			stops[i].y = maxf(stops[i].y - droop, _floor_under(stops[i]) + _radius)
		whole += stops[i - 1].distance_to(stops[i])
	for i in range(1, stops.size()):
		var a_way := onward if i == 1 else (stops[i] - stops[i - 1]).normalized()
		var b_way := into if i == stops.size() - 1 else (stops[i] - stops[i - 1]).normalized()
		_hang(points, stops[i - 1], a_way, stops[i], b_way, paid * stops[i - 1].distance_to(stops[i]) / maxf(whole, 0.001))
	_clear_open_panels(points)
	if _shapes:
		_shapes.finer(points, into)
	tube(_hose.mesh, points, _radius, _radius, _sides, _swatch)


func _clear_open_panels(points: PackedVector3Array) -> void:
	# A swinging door cuts diagonally through its footprint. Check whole hose spans
	# in the door's own frame so a thin leaf cannot pass between two samples.
	for i in _door_panels.size():
		var footprint := _in_the_way[_door_indices[i]]
		if _in_the_way[_car_index].encloses(footprint):
			continue
		var panel := _door_panels[i]
		var to_local := panel.global_transform.affine_inverse()
		var solid := panel.get_aabb().grow(_radius + 0.012)
		var top := _supports[_door_indices[i]].end.y + _radius + 0.012
		for j in range(1, points.size()):
			if minf(points[j].y, points[j-1].y) >= top:
				continue
			var span := Rect2(Vector2(points[j].x, points[j].z), Vector2.ZERO).expand(Vector2(points[j-1].x, points[j-1].z))
			if not footprint.intersects(span, true):
				continue
			if solid.intersects_segment(to_local * points[j-1], to_local * points[j]) != null:
				if j > 1:
					points[j-1].y = maxf(points[j-1].y, top)
				if j < points.size() - 1:
					points[j].y = maxf(points[j].y, top)


# Adds to `points` a run of hose `long` metres long from `a`, leaving it the way `a_way`, to `b`,
# reaching it the way `b_way`. What is more than the gap needs hangs down, as far as the floor.
func _hang(points: PackedVector3Array, a: Vector3, a_way: Vector3, b: Vector3, b_way: Vector3, long: float) -> void:
	var gap := a.distance_to(b)
	var reach := minf(gap / 3.0, 0.3)
	var hang := Vector3.DOWN * 0.53 * sqrt(maxf(long * long - gap * gap, 0.0))
	var floor_a := _floor_under(a)
	var floor_b := _floor_under(b)
	var steps := clampi(ceili(gap / 0.10), 3, HOSE_RUN)
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var p := a.bezier_interpolate(a + a_way * reach + hang, b - b_way * reach + hang, b, t)
		p.y = maxf(p.y, minf(lerpf(floor_a, floor_b, t) + _radius, lerpf(a.y, b.y, t)))   # it lies on the floor, not under it
		# The route's straight spans are clear around corners. Don't let a curved
		# nozzle tangent cut across the panel a few centimetres before the end.
		var line := a.lerp(b, t)
		if _car_index >= 0 and _in_the_way[_car_index].grow(0.35).has_point(Vector2(line.x, line.z)):
			p.x = line.x
			p.z = line.z
		if i < steps and _over_roof:
			p.y = maxf(p.y, _support_height(p))
		points.append(p)


# Under slack spans riding on top, use the actual surface height. That distinguishes
# the hood from the roof, and the air beside an open door from the door itself.
func _support_height(point: Vector3) -> float:
	var flat := Vector2(point.x, point.z)
	if _car_index < 0:
		return -INF
	var near := _in_the_way[_car_index].has_point(flat)
	if not near:
		for index in _door_indices:
			if _in_the_way[index].has_point(flat):
				near = true
				break
	if not near:
		return -INF
	# Support the whole width of the tube across a roof crease. Adjacent samples
	# share corners, and revisiting the roof takes no new physics queries.
	const CELL := 0.045
	var cell := Vector2i((flat / CELL).floor())
	var highest := -INF
	for offset: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
		var key := cell + offset
		if not _roof_heights.has(key):
			var top := Vector3(key.x * CELL, _car_box.end.y + 0.20, key.y * CELL)
			var bottom := Vector3(top.x, _car_box.position.y, top.z)
			var ray := PhysicsRayQueryParameters3D.create(top, bottom, Layers.HAND_WORLD | Layers.HINGED)
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			_roof_heights[key] = float(hit.position.y) + _radius + 0.012 if hit else -INF
		highest = maxf(highest, _roof_heights[key])
	return highest


# Where a hose from `a` to `b` must go through the big doorway to miss the wall beside or over it;
# Vector3.INF if both are on one side of that wall, or the straight line goes through the hole.
func _through_doorway(a: Vector3, b: Vector3) -> Vector3:
	if _doorway.size == Vector3.ZERO:
		return Vector3.INF
	var wall := 0 if _doorway.size.x < _doorway.size.z else 2   # the axis that goes through the doorway
	var at := _doorway.get_center()[wall]
	if (a[wall] - at) * (b[wall] - at) >= 0.0:
		return Vector3.INF
	var crosses := a.lerp(b, (at - a[wall]) / (b[wall] - a[wall]))
	var hole := _doorway.grow(-_radius)
	var via := crosses.clamp(hole.position, hole.end)
	via[wall] = at
	return Vector3.INF if via.distance_to(crosses) < 0.001 else via


# Whether the straight line from `a` to `b`, seen from above, goes through one of the things in the way.
# A thing one of the ends is over or in does not count: the nozzle can lie on the car's roof.
func _blocked(a: Vector2, b: Vector2, skip: Array) -> bool:
	for i in _in_the_way.size():
		if skip.has(i):
			continue
		var interval := _crossing(a, b, _in_the_way[i].grow(-0.005))
		if interval.y > interval.x:
			return true
	return false


func _crossing(a: Vector2, b: Vector2, rect: Rect2) -> Vector2:
	var entry := 0.0
	var leave := 1.0
	for axis in 2:
		var d := b[axis] - a[axis]
		if absf(d) < 0.000001:
			if a[axis] <= rect.position[axis] or a[axis] >= rect.end[axis]:
				return Vector2(-1, -1)
		else:
			var u := (rect.position[axis] - a[axis]) / d
			var v := (rect.end[axis] - a[axis]) / d
			entry = maxf(entry, minf(u, v))
			leave = minf(leave, maxf(u, v))
	return Vector2(entry, leave)


# The turns a hose from `a` to `b` makes on its shortest way, pulled tight: round the corners of what
# stands on the floor, and through the big doorway. Empty if it runs straight.
func _route(a: Vector3, b: Vector3) -> PackedVector3Array:
	if a.distance_to(_route_for[0]) < 0.02 and b.distance_to(_route_for[1]) < 0.02:
		return _route_is
	var previous := PackedVector3Array() if _over_roof else _route_is
	_route_for = [a, b]
	_over_roof = false
	_route_is = PackedVector3Array()
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var skip := range(_in_the_way.size()).filter(func(i: int) -> bool: return _in_the_way[i].has_point(a2) or _in_the_way[i].has_point(b2))
	# Lift the nozzle over the roof and the hose can cross it. Otherwise it follows
	# the footprint around the bumper. Crossing points keep the side of the car clear.
	var car_cross := Vector2(-1.0, -1.0)
	if _car_index >= 0 and (skip.has(_car_index) or b.y > _car_box.end.y + _radius):
		car_cross = _crossing(a2, b2, _in_the_way[_car_index])
		if car_cross.y > car_cross.x:
			if not skip.has(_car_index):
				skip.append(_car_index)
			for index in _door_indices:
				if b.y > _supports[index].end.y + _radius and not skip.has(index):
					skip.append(index)
	if _car_index >= 0:
		for index in _door_indices:
			if _in_the_way[_car_index].encloses(_in_the_way[index]) and not skip.has(index):
				skip.append(index)
	var straight := _through_doorway(a, b)
	if straight == Vector3.INF and not _blocked(a2, b2, skip):
		if car_cross.y > car_cross.x:
			_over_roof = true
			for fraction in [car_cross.x, car_cross.y]:
				if fraction <= 0.001 or fraction >= 0.999:
					continue
				var rim := a.lerp(b, fraction)
				var inside := a.lerp(b, lerpf(fraction, (car_cross.x + car_cross.y) * 0.5, 0.15))
				rim.y = maxf(rim.y, _support_height(inside))
				_route_is.append(rim)
		return _route_is
	# Keep the side(s) the player dragged the hose around (snake-style multi-corner wrapping!),
	# peeling corners off as the player retraces their steps and extending around new corners as they continue!
	if straight == Vector3.INF and not previous.is_empty():
		var last := a
		var retained := PackedVector3Array()
		var chain_valid := true
		for i in previous.size():
			var following := previous[i + 1] if i + 1 < previous.size() else b
			if _clear_span(last, following, skip):
				continue
			if not _clear_span(last, previous[i], skip):
				chain_valid = false
				break
			if retained.size() >= 8:
				chain_valid = false
				break
			retained.append(previous[i])
			last = previous[i]
		if chain_valid and not retained.is_empty():
			if _clear_span(last, b, skip):
				_route_is = retained
				_set_route_heights(a, b)
				return _route_is
			# Player stepped around the next corner of the car: route from `last` to `b` so the
			# existing wrap around the car stays anchored instead of flipping through the car!
			var tail_corners := _dijkstra_corners(last, b, skip)
			if not tail_corners.is_empty():
				var combined := retained + tail_corners
				var total_d := 0.0
				var prev_pt := a
				for cp: Vector3 in combined:
					total_d += prev_pt.distance_to(cp)
					prev_pt = cp
				total_d += prev_pt.distance_to(b)
				if combined.size() <= 8 and total_d < MAX_EXTEND * 0.92:
					_route_is = combined
					_set_route_heights(a, b)
					return _route_is
	_route_is = _dijkstra_corners(a, b, skip)
	if _route_is.is_empty() and straight != Vector3.INF:
		_route_is.append(straight)
	if not _route_is.is_empty():
		_set_route_heights(a, b)
	return _route_is


func _dijkstra_corners(a: Vector3, b: Vector3, skip: Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	var spots := PackedVector3Array([a, b])
	for i in _in_the_way.size():
		if skip.has(i):
			continue
		var r := _in_the_way[i]
		for c: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			if _room_box.size == Vector3.ZERO or _room_box.has_point(Vector3(c.x, _room_box.get_center().y, c.y)):
				spots.append(Vector3(c.x, a.y, c.y))
	var far := PackedFloat32Array()
	var came := PackedInt32Array()
	var done := PackedByteArray()
	far.resize(spots.size())
	far.fill(INF)
	came.resize(spots.size())
	came.fill(-1)
	done.resize(spots.size())
	far[0] = 0.0
	while true:
		var near := -1
		for i in spots.size():
			if done[i] == 0 and far[i] < INF and (near < 0 or far[i] < far[near]):
				near = i
		if near < 0 or near == 1:
			break
		done[near] = 1
		for i in spots.size():
			if done[i] == 1 or _blocked(Vector2(spots[near].x, spots[near].z), Vector2(spots[i].x, spots[i].z), skip):
				continue
			var via := _through_doorway(spots[near], spots[i])
			var step := spots[near].distance_to(spots[i]) if via == Vector3.INF else spots[near].distance_to(via) + via.distance_to(spots[i])
			if far[near] + step < far[i]:
				far[i] = far[near] + step
				came[i] = near
	if came[1] < 0:
		return result
	var at := 1
	while came[at] >= 0:
		var via := _through_doorway(spots[came[at]], spots[at])
		if via != Vector3.INF:
			result.insert(0, via)
		at = came[at]
		if at != 0:
			result.insert(0, spots[at])
	return result


func _clear_span(a: Vector3, b: Vector3, skip: Array) -> bool:
	return _through_doorway(a, b) == Vector3.INF and not _blocked(Vector2(a.x, a.z), Vector2(b.x, b.z), skip)


func _set_route_heights(a: Vector3, b: Vector3) -> void:
	# Pulled tight, it climbs or falls evenly from one end to the other, under the doorway's top.
	var gone := PackedFloat32Array()
	var from := Vector2(a.x, a.z)
	var all := 0.0
	for stop: Vector3 in _route_is:
		all += from.distance_to(Vector2(stop.x, stop.z))
		gone.append(all)
		from = Vector2(stop.x, stop.z)
	all += from.distance_to(Vector2(b.x, b.z))
	var wall := 0 if _doorway.size.x < _doorway.size.z else 2
	for i in _route_is.size():
		_route_is[i].y = lerpf(a.y, b.y, gone[i] / maxf(all, 0.001))
		if _doorway.size != Vector3.ZERO and absf(_route_is[i][wall] - _doorway.get_center()[wall]) < 0.001:
			_route_is[i].y = clampf(_route_is[i].y, _doorway.position.y + _radius, _doorway.end.y - _radius)


# How long the shortest way from `a` to `b` is.
func _run(a: Vector3, b: Vector3) -> float:
	var long := 0.0
	var at := a
	for stop: Vector3 in _route(a, b):
		long += at.distance_to(stop)
		at = stop
	return long + at.distance_to(b)


func _floor_under(point: Vector3) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point, point + Vector3.DOWN * 4.0, Layers.WORLD))
	return hit.position.y if hit else point.y - 4.0


func _physics_process(_dt: float) -> void:
	_update_hose()
	var hand := nozzle.holder
	var squeeze := 0.0
	if hand != null:
		var thumb_now: bool = app.grabber.pressing_thumb(hand)
		if thumb_now and not _thumb_was:
			nozzle_valve_open = not nozzle_valve_open
			Sounds.play("knob_click", nozzle.body.global_position, -4.0, 1.2 if nozzle_valve_open else 0.9)
			Haptics.tick(hand, 0.55)
		_thumb_was = thumb_now
		squeeze = app.grabber.trigger_analog(hand)

	var flow := spigot_power() * (1.0 + 0.35 * squeeze) if nozzle_valve_open else 0.0
	if flow <= 0.03:
		_stop_water()
		if hand == null and not _rewinding and nozzle.lies_still() and paid <= 0.0:
			set_physics_process(false)
		return
	if is_instance_valid(WaterDrain.municipal):
		# Meter before the spray reaches the car or divides among the jets.
		var portion := Water.FULL * _dt
		flow = WaterDrain.supply(clampf(flow, 0.2, 1.85) * portion) / portion
		if flow <= 0.0:
			_stop_water()
			return
	spraying = true
	_spray(flow, hand)


func _stop_water() -> void:
	spraying = false
	water.flow = 0.0
	water.arc_points.clear()
	_stream.visible = false
	jet.clear()


# The stream: the path water thrown from the nozzle takes, to the first thing in its way. It is
# looked for in short straight steps, then drawn as the true curve, in many more.
func _spray(flow: float, hand: XRController3D) -> void:
	var dt := get_physics_process_delta_time()
	var pressure := clampf(flow / 1.95, 0.0, 1.0)
	var muzzle := nozzle.body.to_global(_mouth)
	var v0 := (nozzle.body.global_basis * _tip).normalized() * lerpf(3.1, 11.8, pressure)
	if hand != null and flow > 0.85:
		_haptic_cd -= dt
		if _haptic_cd <= 0.0:
			_haptic_cd = 0.048
			Haptics.pulse(hand, lerpf(0.08, 0.34, clampf((flow - 0.85) / 1.1, 0.0, 1.0)), 0.034, lerpf(115.0, 175.0, pressure))
	var fall := Vector3.DOWN * 0.5 * JET_GRAVITY
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(muzzle, muzzle, Layers.WORLD | Layers.HAND_WORLD | Layers.ITEMS | Layers.DOORS | Layers.HINGED | Layers.MOVING, [nozzle.body.get_rid()])
	var struck: Node
	var flight := JET_FLIGHT
	var lands := muzzle + v0 * flight + fall * flight * flight
	var off := Vector3.UP
	var t := 0.0
	while t < JET_FLIGHT:
		ray.from = muzzle + v0 * t + fall * t * t
		ray.to = muzzle + v0 * (t + JET_STEP) + fall * (t + JET_STEP) * (t + JET_STEP)
		var hit := space.intersect_ray(ray)
		if hit:
			flight = t + JET_STEP * ray.from.distance_to(hit.position) / maxf(ray.from.distance_to(ray.to), 0.001)
			struck = hit.collider
			lands = hit.position
			off = hit.normal
			break
		t += JET_STEP
	# A hand of yours in the stream stops it there on the actual visible hand mesh: the water runs off the hand.
	var struck_hand := false
	for c: XRController3D in (app.player.hands if app.player else []):
		if c == hand:
			continue
		# Water.hand_skin_hit_3d finds nothing beyond 30 cm of the hand: skip those points here, which
		# is most of the stream, rather than asking for each.
		var seen := Hands.collision_hand(c)
		var palm: Vector3 = (seen if seen != null else c).global_position
		for i in JET_POINTS:
			var s := flight * i / (JET_POINTS - 1)
			if s <= 0.05:
				continue
			var jet_pt := muzzle + v0 * s + fall * s * s
			if palm.distance_squared_to(jet_pt) > 0.30 * 0.30:
				continue
			var h_hit := Water.hand_skin_hit_3d(c, jet_pt, 0.009)
			if not h_hit.is_empty():
				struck = null
				struck_hand = true
				flight = s
				lands = h_hit.surface_pt
				off = h_hit.normal
				break
	var dirt_removed := 0.0
	if struck and struck.has_meta(&"car_wash"):
		var washed = struck.get_meta(&"car_wash").spray(struck, lands, off, flow, dt, v0.normalized())
		if washed is float or washed is int:
			dirt_removed = float(washed)
	var target_tint := clampf(dirt_removed * 1.35, 0.0, 1.0)
	_runoff_tint = lerpf(_runoff_tint, target_tint, 0.35 if target_tint > _runoff_tint else minf(1.0, dt * 6.0))
	jet.resize(JET_POINTS)
	for i in JET_POINTS:
		var s := flight * i / (JET_POINTS - 1)
		jet[i] = muzzle + v0 * s + fall * s * s
	jet[JET_POINTS - 1] = lands
	var r0 := lerpf(0.005, 0.007, pressure)
	var r1 := lerpf(0.010, 0.016, pressure)
	tube(_stream.mesh, jet, r0, r1, _jet_sides, Vector2.ZERO, true)
	_stream.visible = true
	# The Water falls from just off what the stream struck, carrying the jet's arrival direction, runoff tint
	# and upstream arc path so hands and tilted props deflect pressurized hose spray while systemic Fire.douse
	# extinguishes flames anywhere along the jet.
	var runoff_colour := Water.COLOUR.lerp(Color("#6E4E32", Water.COLOUR.a), _runoff_tint)
	water.set_liquid(runoff_colour)
	water.arc_points = jet
	var impact_vel := v0 + Vector3.DOWN * (JET_GRAVITY * flight)
	water.incoming_speed = impact_vel.length()
	water.incoming_dir = impact_vel.normalized() if impact_vel.length_squared() > 1e-4 else Vector3.DOWN
	water.global_position = lands + off * 0.01 + (Vector3(0.0, 0.014, 0.0) if struck_hand else Vector3.ZERO)
	water.flow = flow if is_instance_valid(WaterDrain.municipal) else clampf(flow, 0.2, 1.85)


# A round tube through `points` (in the world), `sides` round, `r0` wide at its start and `r1` at its
# end, into `mesh`. It is carried round each bend without twisting. `uv` paints all of it one spot of
# the mesh's picture (a palette colour); `banded` lays the picture round and along it instead.
static func tube(mesh: ArrayMesh, points: PackedVector3Array, r0: float, r1: float, sides: int, uv := Vector2.ZERO, banded := false) -> void:
	mesh.clear_surfaces()
	var n := points.size()
	if n < 2:
		return
	# The hose is redrawn most ticks while it is carried. So the engine turns and moves a whole ring at
	# once: going round it here, vertex by vertex, was most of the work.
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	if not banded:
		uvs.resize(n * sides)
		uvs.fill(uv)
	elif _tube_bands.has(Vector2i(n, sides)):
		uvs = _tube_bands[Vector2i(n, sides)]
	else:   # the stream always has as many points
		for i in n:
			for k in sides:
				uvs.append(Vector2(float(k) / sides, float(i) / (n - 1)))
		_tube_bands[Vector2i(n, sides)] = uvs
	if not _tube_ring.has(sides):
		var directions := PackedVector3Array()
		for k in sides:
			directions.append(Vector3(cos(TAU * k / sides), sin(TAU * k / sides), 0))
		_tube_ring[sides] = directions
	var ring: PackedVector3Array = _tube_ring[sides]
	# One list of triangles for the longest tube of this many sides so far: a shorter tube's is the
	# start of it. (A list for each length was made, and kept, every time the hose paid out a little.)
	var count := (n - 1) * sides * 6
	var idx: PackedInt32Array = _tube_indices.get(sides, PackedInt32Array())
	if idx.size() < count:
		var rings := maxi(n, 2 * floori(idx.size() / (sides * 6.0)) + 1)   # room to grow, so it is seldom made again
		idx.resize((rings - 1) * sides * 6)
		for i in rings - 1:
			for k in sides:
				var a := i * sides + k
				var b := i * sides + (k + 1) % sides
				var start := a * 6
				idx[start] = a
				idx[start + 1] = a + sides
				idx[start + 2] = b
				idx[start + 3] = b
				idx[start + 4] = a + sides
				idx[start + 5] = b + sides
		_tube_indices[sides] = idx
	var along := (points[1] - points[0]).normalized()
	var out := along.cross(Vector3.UP)
	out = (out if out.length() > 0.01 else along.cross(Vector3.RIGHT)).normalized()
	for i in n:
		var way := points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]
		var t := way.normalized() if way.length() > 0.00001 else along
		if along.dot(t) < 0.99999 and along.dot(t) > -0.999:
			out = Quaternion(along, t) * out
		along = t
		out = (out - t * out.dot(t)).normalized()
		var turned := Basis(out, t.cross(out), t)
		normals.append_array(Transform3D(turned, Vector3.ZERO) * ring)
		verts.append_array(Transform3D(turned * lerpf(r0, r1, float(i) / (n - 1)), points[i]) * ring)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx if idx.size() == count else idx.slice(0, count)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func tidy() -> void:
	_stop_water()
	nozzle_valve_open = true
	spigot_knob.turn_to(0.0)
	if nozzle.holder:
		app.grabber.release(nozzle.holder)
	nozzle.tidy()
	_rewinding = false
	paid = 0.0
	_update_hose()
	set_physics_process(false)
