# A bath towel holds a finite measure. It can be carried to another room,
# wrung out over a bowl, or left to drip and dry on the floor.
extends Timer

const CAPACITY := .20
const RETAIN := .135
var litres := 0.0
var _cloth: Cloth
var _dry_kg := 0.0
var _last_wet := 0.0
var _grabber: HandGrabber
var _beads: Node
var _basins: Array[Vessel] = []
var _wringing := false
var _edges := PackedInt32Array()
var _samples := PackedVector3Array()


func fit(rag: Cloth, app: Node) -> void:
	_cloth = rag
	rag.linen = self
	_dry_kg = rag.soft.total_mass
	_grabber = app.grabber
	_beads = app.weather.loose_ice.drops
	wait_time = .125
	process_callback = Timer.TIMER_PROCESS_PHYSICS
	timeout.connect(_step)
	add_to_group("bath_linen")
	_edges.append(rag._foot)
	_edges.append(0)
	_edges.append(rag._columns - 1)
	_edges.append((rag._total - 1) * rag._columns)
	_edges.append(rag._total * rag._columns - 1)
	_samples.resize(_edges.size() + 2)
	rag.taken.connect(_held)
	rag.released.connect(_released)
	rag.hit.connect(_wake.unbind(3))
	for tap in app.house.behaviours:
		if tap.has_method("steam_output"):
			for v: Vessel in tap.basins:
				_basins.append(v)
				v.level_changed.connect(_wake)


func _held(_hand: XRController3D) -> void:
	if not self in Water.held_towels:
		Water.held_towels.append(self)
	low_point()
	_wake()


func _released(_hand: XRController3D) -> void:
	Water.held_towels.erase(self)
	_wake()


func _exit_tree() -> void:
	Water.held_towels.erase(self)


func intercept(a: Vector3, b: Vector3, floor_y: float, amount: float) -> float:
	if litres >= CAPACITY or _wringing:
		return 0.0
	for p in _samples:
		if p.y <= a.y and p.y >= floor_y and Water._point_at_y(a, b, p.y).distance_squared_to(p) < .065 * .065:
			return absorb(amount * .6)
	return 0.0


func _wake() -> void:
	if is_stopped() and (_cloth.loose or litres > 0.0):
		start()


func dampness() -> float:
	return litres / CAPACITY


func absorb(amount: float) -> float:
	var taken := clampf(amount, 0.0, CAPACITY - litres)
	litres += taken
	if taken > 0.0:
		_wake()
	return taken


func low_point() -> Vector3:
	var lowest := _cloth.where()
	_samples[_edges.size()] = lowest
	var pin := _cloth._pt(_cloth._point) if _cloth._point >= 0 else lowest
	_samples[_edges.size() + 1] = pin
	if pin.y < lowest.y:
		lowest = pin
	for i in _edges.size():
		var p := _cloth._pt(_edges[i])
		_samples[i] = p
		if p.y < lowest.y:
			lowest = p
	return lowest


func _in_water(low: Vector3) -> Vessel:
	for v in _basins:
		if v.water <= 0.0 or low.y > v.surface().y + .008:
			continue
		# The hem may hang outside a basin while the folded or
		# pinched end is submerged. Test both ends and the centre.
		var top := v.surface().y + .008
		for p in _samples:
			if p.y <= top and v.catches(p + Vector3.UP * .012) > -INF:
				return v
	return null


func _step() -> void:
	var at := low_point()
	var hand := _cloth.holder
	var submerged := _in_water(at) if _cloth.loose else null
	var squeezing := hand != null and _grabber.pulling_trigger(hand)
	if submerged and not squeezing:
		# The tub's level rises faster than the real litres supplied.
		var taken := absorb(minf(submerged.free_water() / submerged.gain, .18 * wait_time))
		submerged.water -= taken * submerged.gain
		if taken > 0.0:
			submerged.stir_ripples_at(at)
	elif litres > 0.0:
		var dry := minf(litres, .00065 * wait_time)
		WaterDrain.record_evaporation(dry)
		litres -= dry
		var drop := 0.0
		if squeezing:
			drop = minf(litres, .16 * wait_time)
		elif hand or not _cloth._sleeping_loose:
			drop = clampf(litres - RETAIN, 0.0, .006 * wait_time)
		if drop > 0.0:
			if squeezing and not _wringing:
				Haptics.thump(hand, .24)
			litres -= drop
			if submerged:
				submerged.add(drop)
			else:
				var hit: Dictionary = _beads.below(at)
				_beads.release(at, drop, hit, _beads.receiver(at, hit))
	_wringing = squeezing
	if hand and litres > .001:
		hand.set_meta("wet_until_ms", Time.get_ticks_msec() + Water.DAMP_MS)
	_show_wet()
	if not hand and (litres <= 0.0 or (submerged and litres >= CAPACITY)) and (not _cloth.loose or _cloth._sleeping_loose):
		stop()


func _show_wet() -> void:
	var wet := dampness()
	if absf(wet - _last_wet) < .025 and not (wet == 0.0 and _last_wet > 0.0):
		return
	_last_wet = wet
	_cloth.soft.total_mass = _dry_kg + litres
	_cloth._paint.set_shader_parameter("damp", wet)


func tidy() -> void:
	stop()
	Water.held_towels.erase(self)
	WaterDrain.record_wiped(litres)
	litres = 0.0
	_wringing = false
	_show_wet()
