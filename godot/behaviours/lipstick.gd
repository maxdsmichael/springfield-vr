# Behaviour "lipstick": Marge's lipstick. A dark case with a gold sleeve, and a cap: the cap is a loose
# part in the spec, so a hand takes it off and it goes back on when let go near its place.
#
# With the cap off, pull the trigger (or press the top thumb button) while holding it: the case twists
# and the red stick winds up out of the sleeve. Again, it winds back down; putting the cap back on winds
# it down too. Its tip drawn along a surface leaves a red line: on a mirror's glass the mirror draws it
# (mirror.gd), on anything else that stays put the house's lipstick marks do (lib/smears.gd). A palm
# rubbed over a mark, a towel or a tissue wipes it away.
#
# Held like a pen (in a tracked hand), the stick points forward along the fingers.
extends Node3D

const STICK_R := 0.0058        # metres: the stick's radius, inside the sleeve's 8.5 mm
const STICK_H := 0.02          # metres: its length
const DOWN := 0.035            # metres up the case its foot is, wound down: its top just inside the sleeve
const WINDS := 0.017           # metres it winds up: 1.6 cm of it shows
const TWIST := 0.35            # seconds a twist takes
const TIP := 0.016             # metres from its foot to the middle of its slanted face
const TOUCH := 0.006           # metres past the tip a surface still takes colour (it presses in a little)
const ON_GLASS := 0.015        # metres off a mirror's glass the tip still draws there
const STEP := 0.0015           # metres between dabs of a mark
const GAP := 0.03              # a faster stroke than this between two steps is filled in; further is a new stroke

static var _stick_mesh: ArrayMesh
static var _stick_paint: StandardMaterial3D
static var _probe := PhysicsRayQueryParameters3D.new()

var app: Node
var prop: MeshInstance3D
var carried: Carried
var cap: Carried
var stick: MeshInstance3D
var up := 0.0                  # how far it is wound up: 0 down, 1 up
var marks_drawn := 0

var _want := 0.0
var _pressed_was := false
var _stroke_id := 1
var _last := Vector3.INF       # the last dab of this stroke
var _marks: Smears
var _mirrors: Array = []


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	carried = prop.get_meta("carried", null)
	set_physics_process(false)
	var cap_mesh := prop.find_child("lipstick cap", true, false) as Node3D
	if cap_mesh != null:
		cap = cap_mesh.get_meta("carried", null)
	_marks = Smears.of(Smears.Kind.LIPSTICK, app)
	stick = MeshInstance3D.new()
	stick.name = "lipstick stick"
	stick.mesh = stick_mesh()
	stick.material_override = stick_paint()
	Stuff.whole(stick, "wax")
	if Settings.pc_detail:
		load("res://lib/pc_shapes/bottles.gd").lipstick(prop, cap_mesh)
	prop.add_child(stick)
	_place_stick()
	app.house.outline(stick)
	if carried == null:
		return
	carried.taken.connect(func(hand: XRController3D):
		_align_pen_grip(hand)
		_pressed_was = _pressing(hand)
		_new_stroke()
		set_physics_process(true))
	carried.released.connect(func(_hand: XRController3D):
		up = _want   # let go mid-twist, it finishes at once
		_place_stick()
		set_physics_process(false))
	if cap != null:
		# On the case, the cap comes off only in the hand that isn't holding the lipstick. A hand reaching
		# for the lipstick on the vanity takes the whole of it: the cap, riding on it, would otherwise win
		# (a rider is taken first within 4 cm, and the case is 3.3 cm tall).
		cap.allowed = func(hand: XRController3D) -> bool:
			return not cap_on() or (carried.holder != null and carried.holder != hand)
		cap.put_back.connect(func():   # the cap won't go on over the stick: it winds down first
			_want = 0.0
			up = 0.0
			_place_stick())


func cap_on() -> bool:
	return cap != null and cap.seat == carried


func tip_world() -> Vector3:
	return carried.body.global_transform * _tip()


func _tip() -> Vector3:
	return Vector3(0.0, DOWN + WINDS * up + TIP, 0.0)


func _place_stick() -> void:
	stick.position = Vector3(0.0, DOWN + WINDS * up, 0.0)


func _pressing(hand: XRController3D) -> bool:
	return app.grabber.pulling_trigger(hand) or app.grabber.pressing_thumb(hand)


# One twist: up if it is down, down if it is up. Not with the cap on.
func twist(hand: XRController3D = null) -> void:
	if cap_on():
		return
	_want = 0.0 if _want > 0.5 else 1.0
	Sounds.play("knob_click", tip_world(), -16.0, 1.4)
	if hand != null:
		Haptics.tap(hand, 0.25)


func tidy() -> void:
	_want = 0.0
	up = 0.0
	_place_stick()
	_marks.clear()


func _physics_process(dt: float) -> void:
	var hand := carried.holder
	if hand == null:
		set_physics_process(false)
		return
	var pressing := _pressing(hand)
	if pressing and not _pressed_was:
		twist(hand)
	_pressed_was = pressing
	if up != _want:
		up = move_toward(up, _want, dt / TWIST)
		_place_stick()
	if up > 0.9 and not cap_on():
		_draw(hand)
	else:
		_new_stroke()


func _new_stroke() -> void:
	_stroke_id += 1
	_last = Vector3.INF


# The tip on a mirror's glass draws there; on anything else that stays put, a mark.
func _draw(hand: XRController3D) -> void:
	var tip := tip_world()
	if _mirrors.is_empty():   # looked up when first drawing, not every step
		_mirrors = get_tree().get_nodes_in_group("mirrors")
	for m: Node in _mirrors:
		if is_instance_valid(m) and m.has_method("project_point") and m.has_method("add_lipstick_point"):
			var proj: Dictionary = m.project_point(tip)
			if proj.inside and absf(float(proj.dist)) <= ON_GLASS:
				if m.add_lipstick_point(tip, _stroke_id):
					marks_drawn += 1
					Haptics.pulse(hand, 0.16, 0.02, 160.0)
				return
	var along := carried.body.global_basis.y.normalized()
	_probe.from = tip - along * 0.012
	_probe.to = tip + along * TOUCH
	_probe.collision_mask = Layers.WORLD | Layers.HAND_WORLD
	_probe.exclude = [carried.body.get_rid()] + ([cap.body.get_rid()] if cap != null else [])
	var hit := get_world_3d().direct_space_state.intersect_ray(_probe)
	if hit.is_empty() or not hit.collider is StaticBody3D:   # a mark would be left behind by a thing that moves
		_new_stroke()
		return
	var at: Vector3 = hit.position
	var out: Vector3 = hit.normal
	if _last.is_finite() and _last.distance_to(at) < STEP:
		return
	if _last.is_finite() and _last.distance_to(at) < GAP:   # fill the line in from the last dab
		var steps := int(_last.distance_to(at) / STEP)
		for i in range(1, steps):
			_marks.lay(_last.lerp(at, float(i) / steps), out)
	_marks.lay(at, out)
	_last = at
	marks_drawn += 1
	Haptics.pulse(hand, 0.16, 0.02, 160.0)


func _align_pen_grip(hand: XRController3D) -> void:
	if hand == null or carried == null:
		return
	# Point the stick forward along the controller's extended fingers (-Z), like a pen, whenever taken by
	# a tracked hand (a test's untracked hand keeps it as it took it):
	if not hand.get_has_tracking_data():
		return
	var target_up := (-hand.global_basis.z).normalized()
	var ref_right := hand.global_basis.x.normalized()
	var fwd := target_up.cross(ref_right).normalized()
	var right_ax := target_up.cross(-fwd).normalized()
	var world_basis := Basis(right_ax, target_up, -fwd).orthonormalized()
	var grip_origin := hand.global_transform * Hands.GRIP - world_basis * Vector3(0.0, 0.025, 0.0)
	carried._grip = hand.global_transform.affine_inverse() * Transform3D(world_basis, grip_origin)
	var seen_hand := Hands.collision_hand(hand)
	if seen_hand != null:
		var anchor := seen_hand.get_parent() as Node3D
		if anchor != null and anchor != hand:
			anchor.transform = carried._grip.affine_inverse()


# The stick: a cylinder with a slanted face, peaking on the -z side. Made once for every lipstick.
static func stick_mesh() -> ArrayMesh:
	if _stick_mesh == null and Settings.pc_detail:
		_stick_mesh = load("res://lib/pc_shapes/bottles.gd").stick()
	if _stick_mesh != null:
		return _stick_mesh
	const SEGS := 16
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_bot: Array[Vector3] = []
	var ring_top: Array[Vector3] = []
	for i in SEGS:
		var a := TAU * float(i) / float(SEGS)
		var x := cos(a) * STICK_R
		var z := sin(a) * STICK_R
		var t := (-sin(a) + 1.0) * 0.5   # 0 on the +z side, 1 on the -z side
		var taper := lerpf(1.0, 0.86, t)
		ring_bot.append(Vector3(x, 0.0, z))
		ring_top.append(Vector3(x * taper, lerpf(STICK_H * 0.5, STICK_H, t), z * taper))
	var top_middle := Vector3.ZERO
	for v in ring_top:
		top_middle += v
	top_middle /= float(SEGS)
	var slant := Vector3(0.0, 0.72, 0.69).normalized()
	for i in SEGS:
		var j := (i + 1) % SEGS
		var n0 := Vector3(ring_bot[i].x, 0.0, ring_bot[i].z).normalized()
		var n1 := Vector3(ring_bot[j].x, 0.0, ring_bot[j].z).normalized()
		for corner: Array in [[n0, ring_bot[i]], [n1, ring_top[j]], [n0, ring_top[i]], [n0, ring_bot[i]], [n1, ring_bot[j]], [n1, ring_top[j]]]:
			st.set_normal(corner[0])
			st.add_vertex(corner[1])
		for v: Vector3 in [top_middle, ring_top[i], ring_top[j]]:
			st.set_normal(slant)
			st.add_vertex(v)
	_stick_mesh = st.commit()
	return _stick_mesh


static func stick_paint() -> StandardMaterial3D:
	if _stick_paint == null:
		_stick_paint = StandardMaterial3D.new()
		_stick_paint.albedo_color = Color("#D91E36")
		_stick_paint.roughness = 0.45
		_stick_paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return _stick_paint
