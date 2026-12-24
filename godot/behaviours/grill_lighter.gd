# Behaviour "grill_lighter": handheld piezo clicker BBQ / fireplace / stove lighter.
#
# - Operable completely one-handed: squeeze the index trigger OR tap the top thumb button (A/X/B) while
#   holding the lighter to click the piezo spark (`lighter_click` + crisp TruTouch snap) and ignite a
#   swaying cel-shaded blue/gold teardrop flame at the steel wand tip.
# - Tapping the top thumb button latches the flame ON/OFF so you can even toss a lit lighter straight
#   into a lighter-fluid-soaked hollow kettle barbecue bowl from a safe distance!
# - The flame is one of the house's own (lib/flame.gd, Fire.light): it lights soaked coals, logs and
#   candle wicks, scorches what it is held to, sets paper and cloth alight, and singes the other hand.
# - Sleeps (`set_process(false)`) whenever unheld and unlit.
extends Node3D

var app: Node
var prop: MeshInstance3D
var carried: Carried
var lit := false
var latched := false

var _tip_local := Vector3(0.124, 0.008, 0.0)
var _wand_dir_local := Vector3.RIGHT
var _flame := Fire.Flame.new()
var _trigger_was := false
var _thumb_was := false


func setup(p: Node3D, main: Node) -> void:
	app = main
	prop = p as MeshInstance3D
	add_to_group(Fire.GROUP)
	add_to_group(&"hearth_lighters")

	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried and (h as Carried).looks == prop:
			carried = h as Carried
			break

	_detect_wand_tip()
	_flame.feed = self
	_flame.on = prop
	_flame.at = _tip_local
	_flame.tall = 0.042
	_flame.wide = 0.017
	_flame.gas = 0.45
	_flame.power = 0.1
	_flame.fierce = 0.83
	_flame.sears = 0.75
	if carried != null:
		_flame.own = [carried.body.get_rid()]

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
		if lit:
			Fire.light(_flame)
		else:
			Fire.put_out(_flame)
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


# A few drops put it out. Returns how much that took.
func douse_at(at: Vector3, radius: float, litres: float) -> float:
	if not lit or litres <= 0.0005:
		return 0.0
	var t := tip_world() + Vector3(0.0, 0.015, 0.0)
	if t.distance_to(at) > radius + 0.055:
		return 0.0
	latched = false
	Fire.spawn_steam_burst(self, t, 0.30)
	set_lit(false)
	return 0.0005


func _physics_process(_dt: float) -> void:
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

	# Only a lighter that flies sweeps over what it passes. A hand can snap across the room.
	if hand != null:
		_flame.was = Vector3.INF
	var tip := tip_world()
	if Fire.on_water(get_tree(), tip + Vector3(0.0, 0.012, 0.0)):
		douse_at(tip + Vector3(0.0, 0.015, 0.0), 0.10, 0.05)


func tidy() -> void:
	latched = false
	_trigger_was = false
	_thumb_was = false
	set_lit(false)
	set_physics_process(false)
