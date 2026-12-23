# Behaviour "workbench": Homer's garage workbench, cordless power drill, and bench vice.
#
# Cordless drill (one-handed VR tool):
#   - Grabbing the drill off the backboard seats its pistol handle naturally in your palm with the chuck
#     and steel bit pointing along your aim line. The hand you see holds the handle: palm on its side,
#     fingers round its front under the trigger guard. So that fingers can close into the crook
#     between handle and barrel, the drill is felt as its real pieces (handle, barrel, guard, trigger,
#     chuck and bit), not as one lump round them all.
#   - Analog index trigger controls variable chuck speed, pitch-modulated motor whine ("drill_whir"),
#     and Quest 3 VCM motor-torque vibration.
#   - Top thumb button on the holding hand clicks the 3D cross-bolt forward/reverse selector one-handed!
#   - Touching the spinning bit to the TV room air vent's mounting screws backs them right out.
#
# Bench vice:
#   - Turning the vice's own handle (the spec's part "moving vice handle", a knob between two stops)
#     winds its jaw ("moving vice jaw", a slide) out and in on its screw: VICE_TURNS whole turns for
#     the jaw's whole run, anticlockwise to open. Only the handle moves the jaw: a hand can't pull it.
#   - Wound in onto a loose thing that lies between the jaws, the jaw stops at it and holds it: the
#     handle turns no further in, and no hand can take the thing until the handle is wound back.
#
# The home-made spice rack at the end of the bench: with your own episodes, pick it up and you hear about such
# racks (clips/garage/spice-rack, docs/audio-and-clips.md). Pick it up again and the voice stops.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
# In the drill's own frame: it hangs bit down (-y), its handle sticking out north (-z).
const BIT_TIP_LOCAL := Vector3(0.002, -0.253, 0.063)
const CHUCK_LOCAL := Vector3(0.002, -0.0175, 0.0635)   # the middle of its chuck
const HANDLE_LOCAL := Vector3(0.0, 0.214, -0.065)      # the middle of its handle
const HANDLE_THICK := 0.076
const SELECTOR_LOCAL := Vector3(0.0, 0.143, 0.035)     # through the barrel, over the trigger
# Where the middle of the handle lies in the hand you see (lib/hands.gd): beside the palm, which
# faces -x on a right hand, with its front edge at the knuckles, so the fingers go round its front.
const IN_HAND := Vector3(-HANDLE_THICK / 2.0 - 0.012, -0.012, 0.008)
const VICE_TURNS := 2.0
const RACK_AFTER := 0.5     # seconds from picking up the spice rack to the voice
const RACK_REST := 120.0    # seconds of quiet after it
const VICE_LOOSE := 0.003   # metres the jaw is wound back off a thing before it lets go of it

var app: Node
var prop: Node3D
var drill_mesh: MeshInstance3D
var drill_carried: Carried
var direction := 1             # +1 forward (clockwise), -1 reverse (unscrew)
var drill_speed := 0.0         # 0..1 current variable trigger speed
var direction_toggles := 0
var vice_knob: Knob
var gripped: Carried           # what the vice holds
var rack: Carried              # the crooked spice rack
var rack_voice: ShowVoice

var _chuck_spinner: Node3D
var _dir_bolt: MeshInstance3D
var _whir: AudioStreamPlayer3D
var _thumb_was := false
var _was_spinning := false
var _aim_grip: Transform3D
var _unhooking := false
var _buzz_cd := 0.0
var vice_jaw: Slide
var _bite := 0.0               # how far out the jaw stands on what it holds


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop
	_setup_drill()
	_setup_vice()
	_setup_rack()
	set_physics_process(false)


func _setup_rack() -> void:
	var looks := prop.get_parent().find_child("spice rack", true, false)
	if looks == null:
		return
	rack = looks.get_meta("carried")
	rack_voice = ShowVoice.on(looks, "garage/spice-rack", rack.box.get_center())
	rack_voice.pause = RACK_REST
	rack_voice.player.process_mode = Node.PROCESS_MODE_ALWAYS   # walk away and it is said to its end
	rack.taken.connect(func(_hand): rack_voice.toggle(RACK_AFTER))


func _setup_drill() -> void:
	var room := prop.get_parent()
	drill_mesh = prop.find_child("drill", true, false) as MeshInstance3D
	if drill_mesh == null and room != null:
		drill_mesh = room.find_child("drill", true, false) as MeshInstance3D
	if drill_mesh == null:
		return
	drill_carried = drill_mesh.get_meta("carried", null)
	if drill_carried == null:
		return

	drill_carried.body.set_meta("tool_tip_local", BIT_TIP_LOCAL)
	drill_carried.body.set_meta("drill_spinning", false)
	drill_carried.body.set_meta("drill_speed", 0.0)
	drill_carried.body.set_meta("drill_direction", direction)

	_feel_drill_pieces()

	# The chuck's sleeve, which is what is seen to spin: six-sided, and wide enough to hold the whole
	# of the game's chuck inside it, so nothing of that shows through. It ends flat against the
	# collar above, and the bit comes out of its other end.
	_chuck_spinner = Node3D.new()
	_chuck_spinner.name = "drill chuck spinner"
	_chuck_spinner.position = CHUCK_LOCAL
	drill_mesh.add_child(_chuck_spinner)
	var sleeve := MeshInstance3D.new()
	sleeve.name = "drill chuck sleeve"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.027
	cm.bottom_radius = 0.027
	cm.height = 0.058
	cm.radial_segments = 6
	cm.rings = 0
	sleeve.mesh = cm
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color("#2B2E33")
	dark_mat.roughness = 0.7
	sleeve.material_override = dark_mat
	_chuck_spinner.add_child(sleeve)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/toolbox.gd").chuck(sleeve)
	app.house.outline(sleeve)

	# The forward/reverse selector: a bolt right through the barrel over the trigger, a little
	# longer than the barrel is thick. It stands out on the side it is pushed to.
	_dir_bolt = MeshInstance3D.new()
	_dir_bolt.name = "direction selector"
	var bm := BoxMesh.new()
	bm.size = Vector3(HANDLE_THICK + 0.008, 0.012, 0.012)
	_dir_bolt.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("#D93B2B")
	_dir_bolt.material_override = bmat
	_dir_bolt.position = SELECTOR_LOCAL + Vector3(0.008 * direction, 0, 0)
	drill_mesh.add_child(_dir_bolt)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/toolbox.gd").selector(_dir_bolt, bm.size.x)
	app.house.outline(_dir_bolt)

	_whir = AudioStreamPlayer3D.new()
	_whir.stream = Sounds.looping("drill_whir")
	_whir.unit_size = 1.6
	drill_mesh.add_child(_whir)
	var walls := get_tree().get_first_node_in_group(SoundWalls.GROUP) as SoundWalls
	if walls != null:
		walls.place(_whir)

	drill_carried.taken.connect(_on_drill_taken)
	drill_carried.released.connect(_on_drill_released)


# The drill's body is one lump round all of it as the house makes it, which fills the crook between
# handle and barrel: fingers stop at the lump, and lie flat in the air. Here it is felt as six
# pieces, each the shape of its own part of the mesh.
func _feel_drill_pieces() -> void:
	var groups: Array[PackedVector3Array] = []
	for i in 6:
		groups.append(PackedVector3Array())
	var faces := drill_mesh.mesh.get_faces()
	for i in range(0, faces.size(), 3):
		var mid := (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
		var wide := maxf(absf(faces[i].x), maxf(absf(faces[i + 1].x), absf(faces[i + 2].x)))
		var g := 2   # the barrel
		if mid.y < 0.04:
			g = 0   # collar, chuck and bit
		elif wide < 0.015 and mid.y < 0.168 and mid.z < 0.02:   # the thin parts in the crook:
			g = 5 if mid.z > -0.02 and mid.y > 0.125 else (3 if mid.z < -0.04 else 4)   # the trigger, the guard's upright, its bar
		elif mid.z < 0.0 and mid.y > 0.168:
			g = 1   # the handle
		for k in 3:
			groups[g].append(faces[i + k])
	var body := drill_carried.body
	for old in body.find_children("*", "CollisionShape3D", false, false):
		old.free()
	for points: PackedVector3Array in groups:
		if points.size() < 4:
			continue
		var shape := CollisionShape3D.new()
		shape.shape = ConvexPolygonShape3D.new()
		shape.shape.points = points
		body.add_child(shape)


func _setup_vice() -> void:
	vice_jaw = prop.find_child("moving vice jaw", false, false).find_children("*", "Slide", false, false)[0]
	vice_knob = prop.find_child("moving vice handle", true, false).find_children("*", "Knob", false, false)[0]
	vice_jaw.enabled = false       # the screw holds the jaw: only the handle moves it
	vice_jaw.shut_within = 0.0
	vice_jaw.body.freeze = true
	vice_knob.measure = vice_knob.box_reach   # taken anywhere along its bar, not only at its hub
	vice_knob.turned.connect(func(_steps: int): _wind())


# The handle has turned: the jaw goes where its screw puts it, unless something is in the way.
func _wind() -> void:
	var want := clampf(vice_knob.angle / (VICE_TURNS * TAU), 0.0, 1.0) * vice_jaw.high
	var releasing := false
	if gripped:
		if want > _bite + VICE_LOOSE:
			releasing = true
		else:
			want = _bite
	elif want < vice_jaw.offset():
		_close_on(want)
		if gripped:
			want = _bite
	vice_jaw.set_offset(want)
	vice_jaw.body.freeze = true   # it stands where the screw has it, whatever leans on it
	if releasing:
		_let_go(true)
	if gripped and vice_knob.angle < vice_knob.low:
		vice_knob.turn_to(vice_knob.low)


# The gap between the jaws while the jaw stands `out` metres out, in the world: [where it is, how big].
# `along` is the world axis the jaw runs on, and `fixed` where the bench's own jaw face is on it.
func _gap(out: float) -> Dictionary:
	var jaw := vice_jaw.part as MeshInstance3D
	var at_rest: AABB = vice_jaw._rest * jaw.mesh.get_aabb()
	var along: int = vice_jaw._axis.abs().max_axis_index()
	var opens := signf(vice_jaw._axis[along])
	var fixed := at_rest.end[along] if opens < 0.0 else at_rest.position[along]
	var middle := at_rest.get_center()
	middle[along] = fixed + opens * out / 2.0
	var size := at_rest.size
	size[along] = out
	return {"middle": middle, "size": size, "along": along, "fixed": fixed, "opens": opens}


# World [lo, hi] span along `gap.along` of the part of `carried` that actually lies between the vice jaws.
# Measuring the clipped mesh triangles (rather than the axis-aligned box of a tilted bounding box) lets a
# tool held at a natural VR hand angle seat flush against both jaws without an air gap.
func _jaw_span(carried: Carried, gap: Dictionary) -> Vector2:
	var along: int = gap.along
	var u := (along + 1) % 3
	var v := (along + 2) % 3
	var u_lo: float = gap.middle[u] - gap.size[u] * 0.5
	var u_hi: float = gap.middle[u] + gap.size[u] * 0.5
	var v_lo: float = gap.middle[v] - gap.size[v] * 0.5
	var v_hi: float = gap.middle[v] + gap.size[v] * 0.5
	var lo := INF
	var hi := -INF
	var all_lo := INF
	var all_hi := -INF
	if carried.looks is MeshInstance3D and (carried.looks as MeshInstance3D).mesh != null:
		var xf := (carried.looks as MeshInstance3D).global_transform
		var faces: PackedVector3Array = xf * (carried.looks as MeshInstance3D).mesh.get_faces()   # into the world in one go
		var sides := PackedFloat64Array()   # the gap's four sides for one edge, as [p, q] pairs: reused, not made anew each edge
		sides.resize(8)
		var n := faces.size()
		var i := 0
		while i + 2 < n:
			i += 3
			for e in 3:
				var p0: Vector3 = faces[i - 3 + e]
				var p1: Vector3 = faces[i - 3 + (e + 1) % 3]
				all_lo = minf(all_lo, p0[along])
				all_hi = maxf(all_hi, p0[along])
				var t0 := 0.0
				var t1 := 1.0
				var du := p1[u] - p0[u]
				var dv := p1[v] - p0[v]
				var ok := true
				sides[0] = -du
				sides[1] = p0[u] - u_lo
				sides[2] = du
				sides[3] = u_hi - p0[u]
				sides[4] = -dv
				sides[5] = p0[v] - v_lo
				sides[6] = dv
				sides[7] = v_hi - p0[v]
				for k in 4:
					var p_val: float = sides[2 * k]
					var q_val: float = sides[2 * k + 1]
					if absf(p_val) < 1e-8:
						if q_val < 0.0:
							ok = false
							break
					else:
						var r := q_val / p_val
						if p_val < 0.0:
							t0 = maxf(t0, r)
						else:
							t1 = minf(t1, r)
						if t0 > t1:
							ok = false
							break
				if ok:
					var a0 := lerpf(p0[along], p1[along], t0)
					var a1 := lerpf(p0[along], p1[along], t1)
					lo = minf(lo, minf(a0, a1))
					hi = maxf(hi, maxf(a0, a1))
	if lo <= hi:
		return Vector2(lo, hi)
	if all_lo <= all_hi:
		return Vector2(all_lo, all_hi)
	var box: AABB = carried.body.global_transform * carried.box
	return Vector2(box.position[along], box.end[along])


# How far across `along` a thing could be at the most, as _jaw_span measures it: the box round its
# mesh, or round its body. The handle turns a little each frame, and the jaw is mostly still far from
# what is between them; this spares measuring every triangle of it each time.
static func _most_across(carried: Carried, along: int) -> float:
	var most: float = (carried.body.global_transform * carried.box).size[along]
	if carried.looks is MeshInstance3D and (carried.looks as MeshInstance3D).mesh != null:
		var looks := carried.looks as MeshInstance3D
		most = maxf(most, (looks.global_transform * looks.mesh.get_aabb()).size[along])
	return most


# Winding in to `want` metres: the widest loose thing between the jaws that is wider than that is
# pushed up against the bench's jaw and held there.
func _close_on(want: float) -> void:
	var gap := _gap(vice_jaw.offset())
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = BoxShape3D.new()
	ask.shape.size = gap.size
	ask.transform.origin = gap.middle
	ask.collision_mask = Layers.ITEMS
	var along: int = gap.along
	var widest := want
	var thing: Carried = null
	var thing_span := Vector2.ZERO
	for found: Dictionary in get_world_3d().direct_space_state.intersect_shape(ask):
		var carried := found.collider.get_meta("holdable", null) as Carried
		if carried == null or carried.broken:
			continue
		if _most_across(carried, along) <= widest:   # can't be wider than that: no need to measure it closely
			continue
		var span := _jaw_span(carried, gap)
		var wide := minf(span.y - span.x, vice_jaw.offset())
		if wide > widest:
			widest = wide
			thing = carried
			thing_span = span
	if thing == null:
		return
	if thing.holder:
		app.grabber.release(thing.holder)
	if thing.second_holder:
		app.grabber.release(thing.second_holder)
	var body := thing.body
	body.freeze = true
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.global_position[along] += gap.fixed - (thing_span.y if gap.opens < 0.0 else thing_span.x)
	thing.enabled = false   # no hand takes it out of a shut vice
	gripped = thing
	_bite = widest
	vice_knob.low = _bite / vice_jaw.high * VICE_TURNS * TAU   # the handle turns no further in
	Sounds.play("vice_grip", gap.middle, -6.0)
	if vice_knob.holder:
		Haptics.thud(vice_knob.holder, 0.7)


# Wound back off it: the jaws open and gravity takes the unclamped item so it falls instead of floating in mid-air.
func _let_go(drop := true) -> void:
	var released := gripped
	gripped = null
	_bite = 0.0
	vice_knob.low = 0.0
	if released:
		released.enabled = true
		if drop and is_instance_valid(released.body) and released.holder == null and released.seat == null:
			released.body.freeze = false
			released.body.sleeping = false
			released.body.linear_velocity = Vector3.ZERO
			released.body.angular_velocity = Vector3.ZERO
			Carried.astir[released] = true


func _on_drill_taken(hand: XRController3D) -> void:
	_thumb_was = app.grabber.pressing_thumb(hand)
	# The bit (the drill's -y) points where the hand points (-z) and the handle (its -z) hangs down
	# in the fist (-y), nose down a little as a pistol sits. The handle lies beside the palm, on the
	# side the palm faces: -x on a right hand, +x on a left.
	var grip_basis := Basis(Vector3.RIGHT, deg_to_rad(-10.0)) * Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)
	var in_hand := IN_HAND * Vector3(-1.0 if Hands.side(hand) == "left" else 1.0, 1, 1)
	var grip_origin := in_hand - grip_basis * HANDLE_LOCAL
	_aim_grip = Transform3D(grip_basis, grip_origin)
	# The bit hangs down against the backboard. Turning it while the peg
	# is still inside the handle can lever the drill into the wall. Keep
	# the initial grip from Carried until the tool slides off the peg.
	_unhooking = drill_carried.body.global_position.distance_to(drill_carried._home.origin) < .02
	if not _unhooking:
		_aim_drill(hand)
	var anchor: Node3D = app.grabber.anchor_of(hand)
	if is_instance_valid(anchor):
		anchor.transform = _aim_grip.affine_inverse()
		if Hands.fingers(hand):
			Hands.fingers(hand).close_round(drill_carried.touches, anchor.global_transform)
	set_physics_process(true)


func _aim_drill(hand: XRController3D) -> void:
	_unhooking = false
	drill_carried._grip = _aim_grip
	drill_carried._wanted = (hand.global_transform * _aim_grip).origin


func _on_drill_released(_hand: XRController3D) -> void:
	_stop_drill()
	set_physics_process(false)


func toggle_direction(hand: XRController3D = null) -> void:
	direction = -direction
	direction_toggles += 1
	_show_direction()
	if drill_carried:
		drill_carried.body.set_meta("drill_direction", direction)
	if drill_mesh:
		Sounds.play("knob_click", drill_mesh.global_position, -4.0, 1.25 if direction > 0 else 0.95)
	var h := hand if hand != null else (drill_carried.holder if drill_carried else null)
	if h != null:
		Haptics.tick(h, 0.62)


# Red forwards, green backwards, as dark as the lamps of the garage make it.
func _show_direction() -> void:
	if _dir_bolt == null:
		return
	_dir_bolt.position.x = SELECTOR_LOCAL.x + 0.008 * direction
	var colour := Color("#D93B2B") if direction > 0 else Color("#3FB964")
	var paint := _dir_bolt.material_override as StandardMaterial3D
	var dark: Color = paint.albedo_color / paint.get_meta("lit", paint.albedo_color)
	paint.set_meta("lit", colour)
	paint.albedo_color = colour * dark
	Stuff.follow(paint, colour)


func _read_trigger_analog(hand: XRController3D) -> float:
	var raw: float = float(app.grabber.trigger_analog(hand))
	if raw <= 0.0:
		return 0.0
	if raw > 0.03 and Hands.trigger_amount(hand) > 0.02:
		# Precision feathering curve: cracking the trigger past the 3% switch threshold immediately
		# creeps the planetary chuck slowly (8%), gives fine low-speed control across partial pull,
		# and hits 100% full torque at full pull.
		var norm := clampf((raw - 0.03) / 0.97, 0.0, 1.0)
		return lerpf(0.08, 1.0, pow(norm, 1.35))
	return raw


func _stop_drill() -> void:
	drill_speed = 0.0
	_was_spinning = false
	if _whir and _whir.playing:
		_whir.stop()
	if drill_carried and is_instance_valid(drill_carried.body):
		drill_carried.body.set_meta("drill_spinning", false)
		drill_carried.body.set_meta("drill_speed", 0.0)


func _physics_process(dt: float) -> void:
	if drill_carried == null or drill_carried.holder == null:
		_stop_drill()
		set_physics_process(false)
		return
	var hand := drill_carried.holder
	if _unhooking:
		# The peg points west. Leave room for the grip and the bit,
		# including when the wrist points straight at the east wall.
		var back := drill_carried._home.origin.x
		var tip: Vector3 = hand.global_transform * (_aim_grip * BIT_TIP_LOCAL)
		if drill_carried.body.global_position.x < back - .12 and tip.x < back - .04:
			_aim_drill(hand)

	var thumb_now: bool = app.grabber.pressing_thumb(hand)
	if thumb_now and not _thumb_was:
		toggle_direction(hand)
	_thumb_was = thumb_now

	var target_speed := _read_trigger_analog(hand)
	# Cordless DC/brushless hand drill has near-instant armature torque (~22 ms to full speed) and an
	# electric chuck brake on release (~30 ms) — no slow minigun wind-up!
	var accel := 45.0 if target_speed >= drill_speed else 32.0
	drill_speed = move_toward(drill_speed, target_speed, dt * accel)
	var spinning := drill_speed > 0.04
	drill_carried.body.set_meta("drill_spinning", spinning)
	drill_carried.body.set_meta("drill_speed", drill_speed)

	if spinning:
		if not _was_spinning:
			Haptics.tick(hand, 0.25)
		_was_spinning = true
		_chuck_spinner.rotate_y(direction * lerpf(4.5, 46.0, drill_speed) * dt)
		if _whir:
			_whir.pitch_scale = lerpf(0.38, 1.16, drill_speed)
			_whir.volume_db = linear_to_db(lerpf(0.24, 0.95, drill_speed))
			if not _whir.playing:
				_whir.play()
		_buzz_cd -= dt
		if _buzz_cd <= 0.0:
			_buzz_cd = clampf(lerpf(0.068, 0.036, drill_speed), 0.036, 0.068)
			Haptics.pulse(hand, lerpf(0.14, 0.55, drill_speed), 0.034, lerpf(95.0, 192.0, drill_speed))
	else:
		_was_spinning = false
		if _whir and _whir.playing:
			_whir.stop()


func tidy() -> void:
	if rack_voice:
		rack_voice.tidy()
	_stop_drill()
	direction = 1
	_show_direction()
	_let_go(false)
	vice_knob.turn_to(0.0)
	vice_jaw.set_offset(0.0)
	vice_jaw.body.freeze = true
	set_physics_process(false)
