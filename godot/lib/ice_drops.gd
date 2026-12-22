# Water between a melting block and the floor. One batch draws the beads.
# Check the landing again on arrival so a mug can move out of the way.
extends MultiMeshInstance3D

class Drop:
	var start: Vector3
	var height: float
	var age: float
	var litres: float
	var tint: Color

var _drops: Array[Drop] = []
var _count := 0
var _probe := PhysicsRayQueryParameters3D.new()
var _sound_in := 0.0
var _snow: Node


func setup(limit: int, snow: Node) -> void:
	_snow = snow
	_probe.collision_mask = Layers.WORLD | Layers.HAND_WORLD | Layers.DOORS | Layers.HINGED
	set_meta("no_ink", true)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bead := SphereMesh.new()
	bead.radius = .004
	bead.height = .011
	bead.radial_segments = 10
	bead.rings = 5
	bead.material = Water.paint()
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = bead
	multimesh.instance_count = limit
	for i in limit:
		_drops.append(Drop.new())
	tidy()


func total() -> float:
	var litres := 0.0
	for i in _count:
		litres += _drops[i].litres
	return litres


func tidy() -> void:
	WaterDrain.record_wiped(total())
	_count = 0
	_sound_in = 0.0
	multimesh.visible_instance_count = 0
	set_physics_process(false)


func below(at: Vector3) -> Dictionary:
	_probe.from = at
	_probe.to = at + Vector3.DOWN * Water.FALLS
	return get_world_3d().direct_space_state.intersect_ray(_probe)


func receiver(at: Vector3, hit: Dictionary) -> Vessel:
	return Water.catching_vessel(at, at + Vector3.DOWN * Water.FALLS, hit)


func _height(at: Vector3, hit: Dictionary, into: Vessel) -> float:
	if into:
		return into.surface().y
	return hit.position.y if hit else at.y - Water.FALLS


func release(at: Vector3, amount: float, hit: Dictionary, into: Vessel, tint := Water.COLOUR) -> void:
	var y := _height(at, hit, into)
	# Already touching the surface, or the reserve is busy. Let all
	# the water through, even if a bead cannot be shown for this drop.
	if at.y - y < .025 or _count == _drops.size():
		_deposit(at, amount, hit, into, false, tint)
		return
	var d := _drops[_count]
	d.start = at
	d.height = y
	d.litres = amount
	d.tint = tint
	d.age = 0.0
	_count += 1
	set_physics_process(true)


func _deposit(at: Vector3, litres: float, hit: Dictionary, into: Vessel, fell: bool, tint: Color) -> void:
	if fell:
		var end := Vector3(at.x, _height(at, hit, into), at.z)
		if _snow.melt_at_fire(at, end, .004, litres):
			return
	if into:
		into.add(litres, tint)
		if fell:
			into.stir_ripples_at(at)
	elif hit and hit.normal.y > .65:
		# The sweep above already tested for a flame and intervening lids.
		if fell and Settings.pc_detail:
			Water.land_spill(get_tree().current_scene, at, hit, litres, tint, false, _sound_in <= 0.0)
			if _sound_in <= 0.0:
				_sound_in = .12
		else:
			Water.place_puddle(get_tree().current_scene, hit.position, litres, tint, hit.collider, false)
			if fell and _sound_in <= 0.0 and Matter.surface(hit.collider) == "wood":
				Sounds.play("rain_drip", hit.position, -14.0, randf_range(.96, 1.04))
				_sound_in = .38
	else:
		WaterDrain.record_evaporation(litres)


func _physics_process(dt: float) -> void:
	_sound_in -= dt
	var i := 0
	while i < _count:
		var d := _drops[i]
		var previous := d.start + Vector3.DOWN * (4.905 * d.age * d.age)
		d.age += dt
		var at := d.start + Vector3.DOWN * (4.905 * d.age * d.age)
		var paper := PaperTowel.under_drop(previous, at)
		if at.y <= d.height or paper:
			var hit := below(d.start)
			var into := receiver(d.start, hit)
			d.height = _height(d.start, hit, into)
			# A dish can move in front of the towel during the fall.
			if paper and at.y <= d.height:
				paper = PaperTowel.under_drop(previous, Vector3(at.x, d.height, at.z)) if previous.y > d.height else null
			if paper or at.y <= d.height:
				if paper:
					if not _snow.melt_at_fire(d.start, at, .004, d.litres):
						paper.absorb(d.litres, d.tint)
						WaterDrain.record_wiped(d.litres)
				else:
					_deposit(d.start, d.litres, hit, into, true, d.tint)
				_count -= 1
				_drops[i] = _drops[_count]
				_drops[_count] = d
				continue
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		i += 1
	multimesh.visible_instance_count = _count
	if not _count:
		set_physics_process(false)
