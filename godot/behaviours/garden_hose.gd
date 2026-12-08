# Behaviour "garden_hose": coiled garage wall hose with spigot valve and spraying brass nozzle.
#
# How it works in VR:
#   - Twist the red east-wall spigot wheel to turn on water pressure—or while holding the grabbable solid
#     brass nozzle in one hand, tap your top thumb button to click the nozzle's shutoff valve open/closed,
#     and squeeze the index trigger for a high-pressure jet!
#   - An 8-segment dark-green flexible rubber hose connects the wall reel to the brass nozzle (up to 4.6 m).
#   - Shoots a curved ballistic cel water jet across the garage/driveway that feeds a real Water stream at
#     its landing zone—so putting your other VR hand into the spray diverts the stream off your fingers,
#     washes soot off singed skin, fills buckets/pots/mugs, and splashes puddles!
extends Node3D

const HOSE_MAX := 4.6
const HOSE_BITS := 8
const ARC_BITS := 6
const JET_GRAVITY := 9.8
const REEL_OUT_LOCAL := Vector3(-0.12, 0.14, 0.24)
const NOZZLE_HOME_LOCAL := Vector3(-0.165, 0.40, 0.26)
const SPIGOT_LOCAL := Vector3(-0.11, 0.44, 0.0)

var app: Node
var prop: Node3D
var spigot_knob: Knob
var nozzle: Carried
var water: Water
var nozzle_valve_open := true
var spraying := false

var _hose_bits: Array[MeshInstance3D] = []
var _arc_bits: Array[MeshInstance3D] = []
var _thumb_was := false
var _last_nozzle_pos := Vector3.INF


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop
	_build_spigot()
	_build_nozzle_and_hose()
	_build_jet()
	_update_hose(true)
	set_physics_process(false)


func _build_spigot() -> void:
	var wheel := MeshInstance3D.new()
	wheel.name = "moving hose spigot"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.042
	cm.bottom_radius = 0.042
	cm.height = 0.016
	cm.radial_segments = 10
	wheel.mesh = cm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color("#D93B2B")
	rmat.roughness = 0.6
	wheel.material_override = rmat
	wheel.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), SPIGOT_LOCAL)
	prop.add_child(wheel)
	app.house.outline(wheel)

	spigot_knob = Knob.new()
	spigot_knob.axis = Vector3.UP
	spigot_knob.low = 0.0
	spigot_knob.high = deg_to_rad(180.0)
	spigot_knob.ticks = 6
	wheel.add_child(spigot_knob)
	spigot_knob.turned.connect(func(_steps: int):
		_wake_if_needed())


func _build_nozzle_and_hose() -> void:
	var body := RigidBody3D.new()
	body.name = "Loose hose nozzle"
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.038, 0.038, 0.145)
	col.shape = bs
	body.add_child(col)

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color("#D9A83A")
	brass_mat.roughness = 0.38
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color("#276B39")
	grip_mat.roughness = 0.85

	var sleeve := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.014
	sm.bottom_radius = 0.017
	sm.height = 0.088
	sm.radial_segments = 10
	sleeve.mesh = sm
	sleeve.material_override = grip_mat
	sleeve.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.025))
	body.add_child(sleeve)
	app.house.outline(sleeve)

	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.008
	tm.bottom_radius = 0.015
	tm.height = 0.056
	tm.radial_segments = 10
	tip.mesh = tm
	tip.material_override = brass_mat
	tip.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -0.045))
	body.add_child(tip)
	app.house.outline(tip)

	var box := AABB(Vector3(-0.019, -0.019, -0.074), Vector3(0.038, 0.038, 0.148))
	Matter.apply(body, box, {"material": "metal", "mass": 0.32})
	add_child(body)
	# Default pose on the reel: pointing down-west (-X, -Y) so if you turn the spigot on without touching it, it sprays into the garage!
	var home_basis := Basis(Vector3.UP, deg_to_rad(90.0)) * Basis(Vector3.RIGHT, deg_to_rad(-35.0))
	body.global_transform = Transform3D(home_basis, prop.to_global(NOZZLE_HOME_LOCAL))

	nozzle = Carried.new()
	nozzle.box = box
	nozzle.kind = Matter.of({"material": "metal"})
	nozzle.has_place = true
	body.add_child(nozzle)
	nozzle.taken.connect(_on_nozzle_taken)
	nozzle.released.connect(func(_c: XRController3D): _wake_if_needed())

	var hose_cyl := CylinderMesh.new()
	hose_cyl.top_radius = 0.011
	hose_cyl.bottom_radius = 0.011
	hose_cyl.height = 1.0
	hose_cyl.radial_segments = 7
	hose_cyl.rings = 0
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color("#2D7D3E")
	hmat.roughness = 0.8
	for i in HOSE_BITS:
		var seg := MeshInstance3D.new()
		seg.name = "hose bit %d" % (i + 1)
		seg.mesh = hose_cyl
		seg.material_override = hmat
		seg.top_level = true
		add_child(seg)
		_hose_bits.append(seg)


func _build_jet() -> void:
	water = Water.new()
	water.name = "hose water"
	water.top_level = true
	add_child(water)
	if nozzle and nozzle.body:
		water.past = [nozzle.body.get_rid()]

	var arc_cyl := CylinderMesh.new()
	arc_cyl.top_radius = 0.0065
	arc_cyl.bottom_radius = 0.0085
	arc_cyl.height = 1.0
	arc_cyl.radial_segments = 7
	arc_cyl.rings = 0
	var streak_mat := ShaderMaterial.new()
	streak_mat.shader = Shader.new()
	streak_mat.shader.code = Water.STREAKS
	streak_mat.set_shader_parameter("water", Water.COLOUR)
	for i in ARC_BITS:
		var seg := MeshInstance3D.new()
		seg.name = "jet arc %d" % (i + 1)
		seg.mesh = arc_cyl
		seg.material_override = streak_mat
		seg.top_level = true
		seg.visible = false
		add_child(seg)
		_arc_bits.append(seg)


func _on_nozzle_taken(hand: XRController3D) -> void:
	_thumb_was = app.grabber.pressing_thumb(hand)
	# Align brass nozzle tip (-Z_local) straight with controller aim (-Z):
	nozzle._grip = Transform3D(Basis.IDENTITY, Hands.GRIP - Vector3(0, 0, 0.02))
	nozzle._wanted = (hand.global_transform * nozzle._grip).origin
	set_physics_process(true)


func spigot_flow() -> float:
	if spigot_knob == null:
		return 0.0
	return clampf(spigot_knob.angle / deg_to_rad(120.0), 0.0, 1.0)


func open_spigot(fraction := 1.0) -> void:
	if spigot_knob:
		spigot_knob.turn_to(clampf(fraction, 0.0, 1.0) * deg_to_rad(150.0))
	_wake_if_needed()


func _wake_if_needed() -> void:
	var active := spigot_flow() > 0.02 or (nozzle != null and (nozzle.holder != null or not nozzle.lies_still()))
	if active:
		set_physics_process(true)
	else:
		_hide_jet()
		_update_hose(false)
		set_physics_process(false)


func _hide_jet() -> void:
	spraying = false
	if water:
		water.flow = 0.0
	for seg in _arc_bits:
		seg.visible = false


func _update_hose(force: bool) -> void:
	if nozzle == null:
		return
	var anchor := prop.to_global(REEL_OUT_LOCAL)
	var tail := nozzle.body.to_global(Vector3(0, 0, 0.07))
	var pull := tail - anchor
	if pull.length() > HOSE_MAX:
		if nozzle.holder:
			app.grabber.release(nozzle.holder)
		var clamped := anchor + pull.normalized() * HOSE_MAX
		nozzle.body.global_position += clamped - tail
		nozzle.body.linear_velocity -= pull.normalized() * maxf(nozzle.body.linear_velocity.dot(pull.normalized()), 0.0)
		tail = nozzle.body.to_global(Vector3(0, 0, 0.07))
		pull = tail - anchor
	if not force and tail.distance_to(_last_nozzle_pos) < 0.001:
		return
	_last_nozzle_pos = tail
	var sag := sqrt(maxf(HOSE_MAX * HOSE_MAX - pull.length_squared(), 0.0)) * 0.24
	var pts: Array[Vector3] = []
	for i in HOSE_BITS + 1:
		var t := float(i) / float(HOSE_BITS)
		var p := anchor.lerp(tail, t) - Vector3(0.0, sag * 4.0 * t * (1.0 - t), 0.0)
		p.y = maxf(p.y, 0.016)
		pts.append(p)
	for i in HOSE_BITS:
		var seg := pts[i + 1] - pts[i]
		if seg.length() < 0.002:
			_hose_bits[i].visible = false
			continue
		_hose_bits[i].visible = true
		_hose_bits[i].global_transform = Transform3D(Basis(Quaternion(Vector3.UP, seg.normalized())).scaled_local(Vector3(1.0, seg.length(), 1.0)), (pts[i] + pts[i + 1]) * 0.5)


func _physics_process(_dt: float) -> void:
	_update_hose(false)
	var hand := nozzle.holder if nozzle else null
	var trig_boost := 0.0
	if hand != null:
		var thumb_now: bool = app.grabber.pressing_thumb(hand)
		if thumb_now and not _thumb_was:
			nozzle_valve_open = not nozzle_valve_open
			if nozzle_valve_open and spigot_flow() < 0.1:
				# Convenience when testing/playing one-handed: clicking the nozzle valve open cracks the spigot if shut!
				spigot_knob.turn_to(deg_to_rad(120.0))
			Sounds.play("knob_click", nozzle.body.global_position, -4.0, 1.2 if nozzle_valve_open else 0.9)
			Haptics.tick(hand, 0.55)
		_thumb_was = thumb_now
		var raw_t := hand.get_float("trigger")
		trig_boost = raw_t if raw_t > 0.02 else (1.0 if app.grabber.trigger.call(hand) else 0.0)

	var base_flow := spigot_flow()
	var eff_flow := (base_flow * (0.65 + 0.55 * trig_boost)) if nozzle_valve_open else 0.0
	if eff_flow <= 0.03:
		_hide_jet()
		if hand == null and nozzle.lies_still():
			set_physics_process(false)
		return

	spraying = true
	var muzzle := nozzle.body.to_global(Vector3(0, 0, -0.075))
	var aim := (-nozzle.body.global_basis.z).normalized()
	var speed := lerpf(3.2, 7.6, clampf(eff_flow, 0.0, 1.2))
	var v0 := aim * speed
	var space := get_world_3d().direct_space_state
	var mask := Layers.WORLD | Layers.HAND_WORLD | Layers.ITEMS
	var excl: Array[RID] = [nozzle.body.get_rid()]

	var pts: Array[Vector3] = [muzzle]
	var hit_end := muzzle + aim * 1.2
	var total_t := 0.58
	for i in ARC_BITS:
		var t1 := total_t * float(i + 1) / float(ARC_BITS)
		var p_prev := pts[pts.size() - 1]
		var p_next := muzzle + v0 * t1 + Vector3(0.0, -0.5 * JET_GRAVITY * t1 * t1, 0.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p_prev, p_next, mask, excl))
		if not hit.is_empty():
			pts.append(hit.position)
			hit_end = hit.position
			break
		pts.append(p_next)
		hit_end = p_next

	for i in ARC_BITS:
		if i + 1 < pts.size():
			var seg := pts[i + 1] - pts[i]
			if seg.length() >= 0.004:
				_arc_bits[i].visible = true
				var widen := lerpf(0.75, 1.35, float(i) / float(ARC_BITS))
				_arc_bits[i].global_transform = Transform3D(Basis(Quaternion(Vector3.UP, seg.normalized())).scaled_local(Vector3(widen, seg.length(), widen)), (pts[i] + pts[i + 1]) * 0.5)
			else:
				_arc_bits[i].visible = false
		else:
			_arc_bits[i].visible = false

	# Position the vertical Water delivery node 28 cm above the arc's landing zone (or hand in the arc!)
	# so hand-diversion, vessel filling, soap wetting, and puddle splashing all work seamlessly!
	var drop_top := hit_end + Vector3(0.0, 0.26, 0.0)
	if app and app.player:
		for c: XRController3D in app.player.hands:
			if c == hand:
				continue
			var palm := c.global_transform * Hands.PALM
			for k in pts.size() - 1:
				var closest := Geometry3D.get_closest_point_to_segment(palm, pts[k], pts[k + 1])
				if palm.distance_to(closest) < 0.09:
					drop_top = Vector3(palm.x, palm.y + 0.14, palm.z)
					break
	water.global_position = drop_top
	water.flow = clampf(eff_flow, 0.2, 1.2)


func tidy() -> void:
	_hide_jet()
	nozzle_valve_open = true
	if spigot_knob:
		spigot_knob.turn_to(0.0)
	if nozzle:
		if nozzle.holder:
			app.grabber.release(nozzle.holder)
		nozzle.tidy()
	_update_hose(true)
	set_physics_process(false)
