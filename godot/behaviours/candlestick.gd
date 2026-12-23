# Behaviour "candlestick": dining-room brass candlesticks with lightable & blow-out-able taper candles.
#
# - Touch the wick with any `Fire.GROUP` flame (`grill_lighter`, stove burner, or the other lit candle!)
#   to light a warm cel-shaded teardrop candle flame.
# - Registers in `Fire.GROUP` while lit so you can carry a lit candlestick through the house at Night!
# - Blows out with a puff of white smoke if swung sharply (`> 2.2 m/s`) or waved out by a VR hand (`> 1.45 m/s`).
extends Node3D

var app: Node
var prop: Node3D
var carried: Carried
var lit := false

var _wick_local := Vector3(0.0, 0.33, 0.0)
var _flame_root: Node3D
var _flicker_t := 0.0
var _hand_prev := {}


func setup(p: Node3D, main: Node) -> void:
	app = main
	prop = p
	add_to_group(Fire.GROUP)

	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried and (h as Carried).looks == prop:
			carried = h as Carried
			break

	# Find the cream candle cylinder child ("dining candle south" / "dining candle north") for exact wick top:
	var best_top := -INF
	var top_pt := Vector3(0.0, 0.33, 0.0)
	for child in [prop] + prop.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
			var mi := child as MeshInstance3D
			var b := mi.mesh.get_aabb()
			var local_tr := Transform3D.IDENTITY if mi == prop else mi.transform
			var candidate := local_tr * Vector3(b.get_center().x, b.end.y, b.get_center().z)
			if candidate.y > best_top:
				best_top = candidate.y
				top_pt = candidate
	_wick_local = top_pt + Vector3(0.0, 0.006, 0.0)

	# Tiny dark wick + hidden cel flame:
	var wick := MeshInstance3D.new()
	var wc := CylinderMesh.new()
	wc.top_radius = 0.0012
	wc.bottom_radius = 0.0015
	wc.height = 0.012
	wc.radial_segments = 6
	wick.mesh = wc
	var wmat := StandardMaterial3D.new()
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wmat.albedo_color = Color(0.14, 0.12, 0.12)
	wick.material_override = wmat
	prop.add_child(wick)
	wick.position = _wick_local - Vector3(0.0, 0.003, 0.0)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/fires.gd").wick(wick)

	_flame_root = Node3D.new()
	_flame_root.visible = false
	prop.add_child(_flame_root)
	_flame_root.position = _wick_local

	var outer := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.001
	cone.bottom_radius = 0.0085
	cone.height = 0.036
	cone.radial_segments = 8
	outer.mesh = cone
	outer.position = Vector3(0.0, 0.016, 0.0)
	var omat := StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.albedo_color = Color(1.0, 0.72, 0.18)
	outer.material_override = omat
	_flame_root.add_child(outer)

	var inner := MeshInstance3D.new()
	var ic := CylinderMesh.new()
	ic.top_radius = 0.0008
	ic.bottom_radius = 0.0042
	ic.height = 0.015
	ic.radial_segments = 6
	inner.mesh = ic
	inner.position = Vector3(0.0, 0.007, 0.0)
	var imat := StandardMaterial3D.new()
	imat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	imat.albedo_color = Color(0.32, 0.68, 1.0)
	inner.material_override = imat
	_flame_root.add_child(inner)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/fires.gd").small_flame(outer, inner, Vector3(0, -0.002, 0), 0.036, omat.albedo_color, imat.albedo_color)


func wick_world() -> Vector3:
	return prop.to_global(_wick_local) if prop != null else global_position


func flame_points() -> Array[Vector3]:
	if not lit:
		return []
	return [wick_world() + Vector3(0.0, 0.014, 0.0)]


func douse_at(at: Vector3, radius: float, litres: float) -> bool:
	if not lit or litres <= 0.0005:
		return false
	var w := wick_world() + Vector3(0.0, 0.014, 0.0)
	if w.distance_to(at) > radius + 0.055:
		return false
	Fire.spawn_steam_burst(self, w, 0.30)
	set_lit(false)
	return true


func set_lit(on: bool) -> void:
	if lit == on:
		return
	lit = on
	Fire.changed()
	if _flame_root != null:
		_flame_root.visible = lit
	if not lit:
		Fire.spawn_puff(self, wick_world() + Vector3(0.0, 0.015, 0.0), Color(0.88, 0.88, 0.90), 0.020, 0.28, 0.75, false)
	_refresh_room_glow()


func _refresh_room_glow() -> void:
	if app == null or not ("house" in app) or app.house == null or not has_meta("room"):
		return
	var room: Node3D = get_meta("room")
	app.house.set_glow(room, "candle_" + String(prop.name), Color(0.09, 0.05, 0.015) if lit else Color.BLACK)


func _physics_process(dt: float) -> void:
	var w := wick_world()
	if not lit:   # a flame near first: that is a quick question, and nearly always no (Fire._gather)
		if Fire.any_flame_near(get_tree(), w, 0.11, self) and not Fire.on_water(get_tree(), w + Vector3(0.0, 0.01, 0.0)):
			set_lit(true)
		return
	if Fire.on_water(get_tree(), w + Vector3(0.0, 0.01, 0.0)):
		douse_at(w + Vector3(0.0, 0.014, 0.0), 0.10, 0.05)
		return

	_flicker_t += dt * 12.0
	var up := Vector3(sin(_flicker_t * 1.2) * 0.07, 1.0, cos(_flicker_t * 0.9) * 0.07).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	_flame_root.global_transform = Transform3D(Basis(side, up * (1.0 + 0.10 * sin(_flicker_t * 2.1)), side.cross(up).normalized()), w)
	# Held to anything solid, the flame leaves a scorch mark on it, as the lighter's does.
	Fire.scorch_mark(prop.get_world_3d(), w + Vector3(0.0, 0.015, 0.0), carried.body if carried != null else null, dt * 0.65)

	# Swing fast or tip upside-down -> candle blows out!
	if carried != null and carried.body != null:
		if carried.body.linear_velocity.length() > 2.25 or prop.global_basis.y.y < -0.25:
			set_lit(false)
			return

	# Wave a hand briskly across the wick -> blows out; hold fingers still in flame -> singes!
	if app != null and "player" in app and app.player != null and dt > 0.0001:
		for hand: XRController3D in app.player.hands:
			if hand == null:
				continue
			var palm := hand.global_transform * Hands.GRIP
			var prev: Vector3 = _hand_prev.get(hand, palm)
			_hand_prev[hand] = palm
			var speed := palm.distance_to(prev) / dt
			var d := palm.distance_to(w + Vector3(0.0, 0.015, 0.0))
			if d < 0.14 and speed > 1.45 and (carried == null or carried.holder != hand):
				set_lit(false)
				return
			elif d < 0.055:
				app.player.singe_hand(hand, dt, 0.65)


func tidy() -> void:
	_hand_prev.clear()
	if lit:
		lit = false
		Fire.changed()
		if _flame_root != null:
			_flame_root.visible = false
		_refresh_room_glow()
