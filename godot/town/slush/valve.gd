# Each short spring paddle has its own cup detector. Collision wakes it,
# then the actual vessel opening decides whether the drink can enter.
extends Area3D

signal filled   # a cup is as full as it gets, and the paddle springs back

const Batch := preload("res://town/exteriors/batch.gd")
const SPOUT := Vector3(0,.166,.113)
const LPS := .16
const STOP := .84  # Leave room to carry the drink without spilling.
# What each colour is painted on (docs/materials.md): the paddle, and its pad in the colour of the drink (slush.gd).
const MADE := {Color("393456"): "dull_plastic", Color("d02945"): "plastic", Color("803aab"): "plastic"}
var _grid: Node
var _site: int
var _tint: Color
var _cups: Array[Vessel] = []
var _paddle := Node3D.new()
var _stream := MeshInstance3D.new()
var _pour := AudioStreamPlayer3D.new()


func setup(grid: Node, site: int, paint: Material, tint: Color) -> void:
	set_physics_process(false)
	_grid = grid
	_site = site
	_tint = tint
	collision_layer = 0
	collision_mask = Layers.ITEMS
	monitorable = false
	var sensor := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.084,.114,.096)
	sensor.shape = box
	sensor.position = Vector3(0,.102,.099)
	add_child(sensor)
	body_entered.connect(_enter)
	body_exited.connect(_leave)
	grid.power_changed.connect(_power)
	add_child(_paddle)
	var plate := Batch.new()
	plate.made = MADE
	plate.box(Vector3(0,.115,.086),Vector3(.061,.116,.016),Color("393456"))
	plate.box(Vector3(0,.101,.094),Vector3(.053,.068,.009),tint)
	plate.bake(_paddle,"Cup paddle",paint,56)
	var jet := CylinderMesh.new()
	jet.radial_segments = 8
	jet.rings = 0
	jet.top_radius = .006
	jet.bottom_radius = .0045
	jet.height = 1.0
	var syrup := StandardMaterial3D.new()
	syrup.albedo_color = tint
	syrup.roughness = .28
	jet.material = syrup
	_stream.mesh = jet
	_stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stream.set_meta("no_ink",true)
	_stream.hide()
	add_child(_stream)
	_pour.stream = Sounds.looping("slush_pour")
	_pour.position = SPOUT
	_pour.volume_db = -15.0
	_pour.unit_size = 1.3
	_pour.max_distance = 7.0
	add_child(_pour)


func _cup(body: Node3D) -> Vessel:
	var cup := Vessel.on_body(body)
	if cup:
		return cup
	# The desktop preview may run without --pc-detail and its vessel cache.
	if not body.has_meta(&"holdable"):
		return null
	var item := body.get_meta(&"holdable") as Carried
	if item and item.looks:
		for child in item.looks.get_children():
			if child is Vessel and child.body == body:
				return child
	return null


func _enter(body: Node3D) -> void:
	if not body is RigidBody3D:
		return
	var cup := _cup(body)
	if cup == null or cup.drains != 0.0 or cup.gain != 1.0 or cup in _cups:
		return
	_cups.append(cup)
	(body as RigidBody3D).sleeping_state_changed.connect(_wake)
	_wake()


func _leave(body: Node3D) -> void:
	for cup in _cups:
		if is_instance_valid(cup) and cup.body == body:
			(body as RigidBody3D).sleeping_state_changed.disconnect(_wake)
			_cups.erase(cup)
			_stop()
			_wake()
			return


func _power(block: String, on: bool) -> void:
	if block == _grid.block_of(_site):
		if on:
			_wake()
		else:
			_stop()


func _wake() -> void:
	set_physics_process(not _cups.is_empty() and _grid.has_power(_site))


func _stop(watch := false) -> void:
	if _stream.visible:
		_stream.hide()
		_pour.stop()
		Sounds.play("knob_click", _pour.global_position, -14.0, .9)
		_paddle.position.z = 0
	set_physics_process(watch)


func _physics_process(dt: float) -> void:
	var nozzle := to_global(SPOUT)
	var moving := false
	for cup in _cups:
		if not is_instance_valid(cup) or not is_instance_valid(cup.body):
			continue
		var body := cup.body as RigidBody3D
		var room := cup.holds * STOP - cup.water
		if room <= .000001:
			continue
		moving = moving or (not body.freeze and not body.sleeping)
		# Carried drives the visible mug via a RemoteTransform3D. The solid can
		# already be outside the spout before its mesh or area exit catches up.
		var solid := body.global_transform * cup.transform
		var probe := solid.affine_inverse() * nozzle
		if absf(probe.x) > cup.mouth.x or absf(probe.z) > cup.mouth.y:
			continue
		if cup.global_basis.y.normalized().y < .975 or cup.catches(nozzle) == -INF:
			continue
		var rim := to_local(cup.to_global(Vector3.UP * cup.deep))
		var contact := rim.z - minf(cup.mouth.x,cup.mouth.y)
		if rim.y < .083 or rim.y > SPOUT.y or contact > .093:
			continue
		# Credit only this tick's metered delivery. Vessel.add blends existing
		# contents and preserves ice. There is no separate free-flow source.
		if not is_instance_valid(WaterDrain.municipal):
			break
		var litres := WaterDrain.supply(minf(room,LPS*dt),"kwik")
		if litres <= 0:
			break
		cup.add(litres,_tint)
		if _stream.visible and cup.holds * STOP - cup.water <= .000001:   # not for the drop that had dried off a full one
			filled.emit()
		cup.stir_ripples_at(nozzle)
		_paddle.position.z = clampf(contact-.099,-.065,0)
		var length := maxf(.001,nozzle.y-cup.surface().y)
		_stream.position = SPOUT + Vector3.DOWN * (length*.5)
		_stream.scale.y = length
		if not _stream.visible:
			_stream.show()
			_pour.play(randf() * 3.0)
			Sounds.play("knob_click", nozzle, -12.0)
		# Ice is thicker than the soda in the recording, and a cup's note rises as it fills.
		_pour.pitch_scale = lerpf(.74, .92, cup.water / cup.holds)
		return
	_stop(moving)
