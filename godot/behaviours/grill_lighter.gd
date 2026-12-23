# Behaviour "grill_lighter": handheld piezo clicker BBQ / fireplace / stove lighter.
#
# - Operable completely one-handed: squeeze the index trigger OR tap the top thumb button (A/X/B) while
#   holding the lighter to click the piezo spark (`lighter_click` + crisp TruTouch snap) and ignite a
#   swaying cel-shaded blue/gold teardrop flame at the steel wand tip.
# - Tapping the top thumb button latches the flame ON/OFF so you can even toss a lit lighter straight
#   into a lighter-fluid-soaked hollow kettle barbecue bowl from a safe distance!
# - Registers in `Fire.GROUP` (`flame_points()`) so touching its flame to soaked BBQ coals, fireplace
#   logs, or dining-room candlesticks ignites them naturally.
# - Held within a few centimetres of any solid thing, the flame leaves a small scorch mark on it
#   (Fire.scorch_mark): never on water, and "Tidy the room" wipes them.
# - Sleeps (`set_process(false)`) whenever unheld and unlit.
extends Node3D

var app: Node
var prop: MeshInstance3D
var carried: Carried
var lit := false
var latched := false

var _tip_local := Vector3(0.124, 0.008, 0.0)
var _wand_dir_local := Vector3.RIGHT
var _flame_root: Node3D
var _outer_flame: MeshInstance3D
var _inner_flame: MeshInstance3D
var _trigger_was := false
var _thumb_was := false
var _flicker_t := 0.0
var _previous_tip := Vector3.INF


func setup(p: Node3D, main: Node) -> void:
	app = main
	prop = p as MeshInstance3D
	# Keep the previous tip until the wicks, coals and logs have all
	# checked this physics step, then remember the new one.
	process_physics_priority = 1
	add_to_group(Fire.GROUP)
	add_to_group(&"hearth_lighters")

	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried and (h as Carried).looks == prop:
			carried = h as Carried
			break

	_detect_wand_tip()
	_build_flame_meshes()

	if carried != null:
		carried.taken.connect(_on_taken)
		carried.released.connect(_on_released)

	set_physics_process(false)


func _detect_wand_tip() -> void:
	if prop == null or prop.mesh == null:
		return
	var box := prop.mesh.get_aabb()
	var axis := box.get_longest_axis_index()
	var lo := box.position[axis]
	var hi := box.end[axis]
	var span := maxf(hi - lo, 0.01)
	# Compare cross-sectional spread near the - end vs + end: the slender chrome wand is narrower than the red grip!
	var spread_lo := 0.0
	var count_lo := 0
	var spread_hi := 0.0
	var count_hi := 0
	var mid := box.get_center()
	for s in prop.mesh.get_surface_count():
		var verts: PackedVector3Array = prop.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for v in verts:
			var t := (v[axis] - lo) / span
			var d := 0.0
			for a in 3:
				if a != axis:
					d += absf(v[a] - mid[a])
			if t < 0.22:
				spread_lo += d
				count_lo += 1
			elif t > 0.78:
				spread_hi += d
				count_hi += 1
	var avg_lo := spread_lo / float(maxi(count_lo, 1))
	var avg_hi := spread_hi / float(maxi(count_hi, 1))
	var positive_tip := avg_hi <= avg_lo
	_wand_dir_local = Vector3.ZERO
	_wand_dir_local[axis] = 1.0 if positive_tip else -1.0
	# Average vertices right at the slender tip so the flame sits centered on the nozzle!
	var tip_acc := Vector3.ZERO
	var tip_n := 0
	for s in prop.mesh.get_surface_count():
		var verts: PackedVector3Array = prop.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for v in verts:
			var t := (v[axis] - lo) / span
			if (positive_tip and t > 0.94) or (not positive_tip and t < 0.06):
				tip_acc += v
				tip_n += 1
	if tip_n > 0:
		_tip_local = tip_acc / float(tip_n) + _wand_dir_local * 0.008
	else:
		_tip_local = mid + _wand_dir_local * (span * 0.5 + 0.008)


func _build_flame_meshes() -> void:
	_flame_root = Node3D.new()
	_flame_root.name = "LighterFlame"
	_flame_root.visible = false
	prop.add_child(_flame_root)
	_flame_root.position = _tip_local

	var teardrop := _make_teardrop_flame_mesh(0.0085, 0.042)
	_outer_flame = MeshInstance3D.new()
	_outer_flame.set_meta("no_ink", true)
	_outer_flame.mesh = teardrop
	_outer_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var outer_mat := StandardMaterial3D.new()
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.albedo_color = Color(1.0, 0.66, 0.12)
	_outer_flame.material_override = outer_mat
	_flame_root.add_child(_outer_flame)

	_inner_flame = MeshInstance3D.new()
	_inner_flame.set_meta("no_ink", true)
	_inner_flame.mesh = _make_teardrop_flame_mesh(0.0046, 0.021)
	_inner_flame.position = Vector3(0.0, 0.001, 0.0)
	_inner_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var inner_mat := StandardMaterial3D.new()
	inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner_mat.albedo_color = Color(0.32, 0.72, 1.0)
	_inner_flame.material_override = inner_mat
	_flame_root.add_child(_inner_flame)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/fires.gd").small_flame(_outer_flame, _inner_flame, Vector3.ZERO, 0.042, outer_mat.albedo_color, inner_mat.albedo_color)


static func _make_teardrop_flame_mesh(max_r: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof := [
		Vector2(max_r * 0.30, 0.0),
		Vector2(max_r * 0.92, h * 0.18),
		Vector2(max_r * 1.00, h * 0.38),
		Vector2(max_r * 0.72, h * 0.64),
		Vector2(max_r * 0.34, h * 0.86),
		Vector2(max_r * 0.04, h),
	]
	var sides := 10
	var rings: Array = []
	for k in prof.size():
		var r: float = prof[k].x
		var y: float = prof[k].y
		var ring: Array[Vector3] = []
		for s in sides:
			var a := TAU * float(s) / float(sides)
			ring.append(Vector3(cos(a) * r, y, sin(a) * r))
		rings.append(ring)
	for k in range(prof.size() - 1):
		var r0: Array[Vector3] = rings[k]
		var r1: Array[Vector3] = rings[k + 1]
		for s in sides:
			var sn := (s + 1) % sides
			st.add_vertex(r0[s])
			st.add_vertex(r1[sn])
			st.add_vertex(r0[sn])
			st.add_vertex(r0[s])
			st.add_vertex(r1[s])
			st.add_vertex(r1[sn])
	st.generate_normals()
	return st.commit()


func _on_taken(hand: XRController3D) -> void:
	_trigger_was = bool(app.grabber.pulling_trigger(hand)) if (app != null and "grabber" in app and hand != null) else false
	_thumb_was = bool(app.grabber.pressing_thumb(hand)) if (app != null and "grabber" in app and hand != null) else false
	set_physics_process(true)


func _on_released(_hand: XRController3D) -> void:
	_trigger_was = false
	_thumb_was = false
	if not latched:
		set_lit(false)
		set_physics_process(false)


func set_lit(on: bool, click_hand: XRController3D = null) -> void:
	if lit == on and click_hand == null:
		return
	var changed := (lit != on)
	lit = on
	if changed:
		_previous_tip = Vector3.INF
		Fire.changed()
	if _flame_root != null:
		_flame_root.visible = lit
	if changed or click_hand != null:
		Sounds.play("lighter_click", tip_world(), -5.0, randf_range(0.96, 1.06))
		if click_hand != null:
			Haptics.clack(click_hand, 0.56 if lit else 0.34)
	if lit:
		set_physics_process(true)
	elif (carried == null or carried.holder == null) and not latched:
		set_physics_process(false)


func tip_world() -> Vector3:
	return prop.to_global(_tip_local) if prop != null else global_position


func flame_points() -> Array[Vector3]:
	if not lit or prop == null:
		return []
	return [tip_world() + Vector3(0.0, 0.015, 0.0)]


# A spinning, thrown lighter can cross a whole wick in one physics step.
# Only sweep a continuous flight. Picking up, tidying and tracking snaps
# must never leave a line of ignition across the room.
func flame_near(at: Vector3, within: float) -> bool:
	if not lit:
		return false
	var tip := tip_world() + Vector3.UP * 0.015
	if tip.distance_to(at) <= within:
		return true
	if not latched or carried == null or carried.holder or not _previous_tip.is_finite():
		return false
	var travel := tip.distance_to(_previous_tip)
	var max_step := (Carried.TOP_SPEED + Carried.TOP_SPIN * 0.15) * get_physics_process_delta_time()
	if travel < 0.001 or travel > max_step + 0.015:
		return false
	return Geometry3D.get_closest_point_to_segment(at, _previous_tip, tip).distance_to(at) <= within


func douse_at(at: Vector3, radius: float, litres: float) -> bool:
	if not lit or litres <= 0.0005:
		return false
	var t := tip_world() + Vector3(0.0, 0.015, 0.0)
	if t.distance_to(at) > radius + 0.055:
		return false
	latched = false
	Fire.spawn_steam_burst(self, t, 0.30)
	set_lit(false)
	return true


func _physics_process(dt: float) -> void:
	var hand: XRController3D = carried.holder if carried != null else null
	if hand != null and app != null and "grabber" in app:
		var trig := bool(app.grabber.pulling_trigger(hand))
		var thumb := bool(app.grabber.pressing_thumb(hand))
		if thumb and not _thumb_was:
			latched = not latched
			set_lit(latched or trig, hand)
		elif trig != _trigger_was:
			if trig:
				set_lit(true, hand)
			elif not latched:
				set_lit(false, hand)
		_trigger_was = trig
		_thumb_was = thumb

	if not lit:
		if hand == null and not latched:
			set_physics_process(false)
		return

	_flicker_t += dt * 16.0
	# Keep the flame standing upright into the world with a gentle lively flicker!
	var tip := tip_world()
	if Fire.on_water(get_tree(), tip + Vector3(0.0, 0.012, 0.0)):
		douse_at(tip + Vector3(0.0, 0.015, 0.0), 0.10, 0.05)
		return
	_previous_tip = tip + Vector3.UP * 0.015
	var sway_x := sin(_flicker_t * 1.3) * 0.08
	var sway_z := cos(_flicker_t * 1.1) * 0.08
	var up := Vector3(sway_x, 1.0, sway_z).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var fwd := side.cross(up).normalized()
	var stretch := 1.0 + 0.14 * sin(_flicker_t * 2.3)
	_flame_root.global_transform = Transform3D(Basis(side, up * stretch, fwd), tip)
	Fire.scorch_mark(prop.get_world_3d(), tip + Vector3(0.0, 0.015, 0.0), carried.body if carried != null else null, dt)

	# Singe the OTHER hand if the player holds their free fingers right in the lighter flame!
	if app != null and "player" in app and app.player != null:
		for c: XRController3D in app.player.hands:
			if c == null or c == hand:
				continue
			var palm := c.global_transform * Hands.GRIP
			if palm.distance_to(tip + Vector3(0.0, 0.02, 0.0)) < 0.055:
				app.player.singe_hand(c, dt, 0.75)


func tidy() -> void:
	latched = false
	_trigger_was = false
	_thumb_was = false
	set_lit(false)
	set_physics_process(false)
