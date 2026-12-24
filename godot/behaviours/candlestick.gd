# Behaviour "candlestick": dining-room brass candlesticks with lightable & blow-out-able taper candles.
#
# - Touch the wick with any flame (the lighter, a stove burner, a burning curtain, or the other lit
#   candle!) and it lights. Unlit, it costs nothing: it is told when a flame comes near (kindle).
# - Lit, its flame is one of the house's own (lib/flame.gd): carry it through the house at Night, and
#   mind the curtains.
# - Blows out with a puff of white smoke if swung sharply (`> 2.2 m/s`) or waved out by a VR hand (`> 1.45 m/s`).
extends Node3D

var app: Node
var prop: Node3D
var carried: Carried
var lit := false

var _wick_local := Vector3(0.0, 0.33, 0.0)
var _flame := Fire.Flame.new()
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

	_flame.feed = self
	_flame.on = prop
	_flame.at = _wick_local
	_flame.tall = 0.036
	_flame.wide = 0.017
	_flame.gas = 0.35
	_flame.power = 0.06
	_flame.fierce = 0.53
	_flame.sears = 0.65
	_flame.spares = false
	if carried != null:
		_flame.own = [carried.body.get_rid()]
	Fire.waits(self, true)
	set_physics_process(false)

	# Tiny dark wick:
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


func wick_world() -> Vector3:
	return prop.to_global(_wick_local) if prop != null else global_position


func flame_points() -> Array[Vector3]:
	if not lit:
		return []
	return [wick_world() + Vector3(0.0, 0.014, 0.0)]


# A flame has come near (lib/blaze.gd).
func kindle(by: Fire.Flame) -> bool:
	var w := wick_world()
	if not Fire.reaches(by, w, 0.11, _flame.own):
		return false
	if not Fire.on_water(get_tree(), w + Vector3(0.0, 0.01, 0.0)):
		set_lit(true)
	return true


# A few drops put it out. Returns how much that took.
func douse_at(at: Vector3, radius: float, litres: float) -> float:
	if not lit or litres <= 0.0005:
		return 0.0
	var w := wick_world() + Vector3(0.0, 0.014, 0.0)
	if w.distance_to(at) > radius + 0.055:
		return 0.0
	Fire.spawn_steam_burst(self, w, 0.30)
	set_lit(false)
	return 0.0005


func set_lit(on: bool) -> void:
	if lit == on:
		return
	lit = on
	_burn(on)
	if not lit:
		Fire.spawn_puff(self, wick_world() + Vector3(0.0, 0.015, 0.0), Color(0.88, 0.88, 0.90), 0.020, 0.28, 0.75, false)
	_refresh_room_glow()


func _burn(on: bool) -> void:
	if on:
		Fire.light(_flame)
	else:
		Fire.put_out(_flame)
	Fire.waits(self, not on)
	set_physics_process(on)


func _refresh_room_glow() -> void:
	if app == null or not ("house" in app) or app.house == null or not has_meta("room"):
		return
	var room: Node3D = get_meta("room")
	app.house.set_glow(room, "candle_" + String(prop.name), Color(0.09, 0.05, 0.015) if lit else Color.BLACK)


func _physics_process(dt: float) -> void:
	var w := wick_world()
	if Fire.on_water(get_tree(), w + Vector3(0.0, 0.01, 0.0)):
		douse_at(w + Vector3(0.0, 0.014, 0.0), 0.10, 0.05)
		return

	# Swing fast or tip upside-down -> candle blows out!
	if carried != null and carried.body != null:
		if carried.body.linear_velocity.length() > 2.25 or prop.global_basis.y.y < -0.25:
			set_lit(false)
			return

	# Wave a hand briskly across the wick -> blows out. (Hold fingers in the flame and they singe: lib/blaze.gd.)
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


func tidy() -> void:
	_hand_prev.clear()
	if lit:
		lit = false
		_burn(false)
		_refresh_room_glow()
