# The laundry float pump has two inlets. Water from the floor drains in by
# gravity. A surcharged storm line can also feed it from below. Both have
# to wait for actual pumping before they count as water leaving the house.
extends WaterDrain

const CAPACITY := 2.4
const FLOAT_ON := 1.55
const SLAB_LIMIT := 5.0
const STEP := 0.2
const LINE_RATING := 40.0   # mm of rain per hour over the connected roofs
const BRANCH_LPS := .95
const MOTOR_DB := -9.0
const MOTOR_PITCH := 1.0
const MOTOR_START := .48   # seconds through the float click and start-up, before the steady loop
const COAST_SECONDS := .32
const WATER := preload("res://shaders/sump_water.gdshader")
var stored_litres := 0.0
var inlet_litres := 0.0
var powered := true
var pumping := false
var _mixture := Water.COLOUR
var _wait := 0.0
var _covers: Array[Node3D] = []
var _float := Timer.new()
var _motor := AudioStreamPlayer3D.new()
var _tail := AudioStreamPlayer3D.new()
var _run_litres := 0.0
var _coast := 0.0
var _inflow := AudioStreamPlayer3D.new()
var _level := 0.0
var _target := 0.0
var _remaining := 0.0
var _grate := material()
var _spill: Water.WaterSheet
var _view: RoomView
var _spill_slot := -1


static func material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/sump_grate.gdshader")
	mat.set_shader_parameter("tint", Color.WHITE)
	return mat


func setup(house: House, laundry: MeshInstance3D) -> void:
	name = "Laundry sump"
	drain_id = &"basement/laundry sump"
	drain_kind = &"sump_pump"
	add_to_group("basement_sump")
	capture_radius = .17
	slope_radius = 2.2
	max_rate_lps = 2.2

	# A flush cover in the existing concrete, centred on the utility tub.
	var tub := laundry.global_transform * laundry.get_aabb()
	global_position = Vector3(tub.get_center().x, tub.position.y, tub.end.z + .72)
	_view = house.view
	var cover := MeshInstance3D.new()
	var well := MeshInstance3D.new()     # what is dark or wet below the slots, and the lens of the lamp
	well.material_override = _grate
	for part: MeshInstance3D in [cover, well]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.set_meta("no_ink", true)
		add_child(part)
		_view.add_room_effect("basement", part)
	load("res://lib/pc_shapes/waterworks.gd").sump(cover, well)

	# A basket or box over the slots stops floor water reaching the well.
	# Contact signals also work with a sleeping prop. No polling an empty floor.
	var opening := Area3D.new()
	opening.collision_layer = 0
	opening.collision_mask = Layers.ITEMS
	opening.monitorable = false
	var shape := CollisionShape3D.new()
	var slot := CylinderShape3D.new()
	slot.radius = .035
	slot.height = .04
	shape.shape = slot
	shape.position.y = .02
	opening.add_child(shape)
	opening.body_entered.connect(_covered)
	opening.body_exited.connect(_uncovered)
	add_child(opening)

	var motor := Sounds.looping("sump_motor") as AudioStreamWAV
	if motor:
		motor.loop_begin = roundi(MOTOR_START * motor.mix_rate)
	_motor.stream = motor
	_motor.unit_size = 1.35
	add_child(_motor)
	_tail.stream = Sounds.stream("sump_tail")
	_tail.unit_size = 1.1
	_tail.max_db = -8.0
	_tail.pitch_scale = .90
	_tail.position.y = .015
	add_child(_tail)
	_inflow.stream = Sounds.looping("sump_inflow")
	_inflow.unit_size = 1.25
	_inflow.max_db = -4.0
	_inflow.position.y = .025
	add_child(_inflow)
	set_physics_process(false)
	_float.process_callback = Timer.TIMER_PROCESS_PHYSICS
	_float.wait_time = STEP
	_float.timeout.connect(_cycle)
	add_child(_float)
	house.tidying.connect(_tidy)
	house.appliance_power_changed.connect(_supply)
	_supply(house.appliances_on)


func _covered(body: Node3D) -> void:
	var item := body.get_meta("holdable") as Carried if body.has_meta("holdable") else null
	if item:
		var size := (body.global_transform * item.box).size
		if minf(size.x, size.z) >= .18:
			_covers.append(body)
			_update()


func _uncovered(body: Node3D) -> void:
	if body in _covers:
		_covers.erase(body)
		_update()


func _supply(on: bool) -> void:
	powered = on
	_grate.set_shader_parameter("powered", powered)
	_update()


func _update() -> void:
	# While pumping the grate stays open. A temporarily full pit still
	# refuses water, without regrading every wet cell at each pump stroke.
	open = _covers.is_empty() and (powered or stored_litres < CAPACITY)
	_grate.set_shader_parameter("fill", stored_litres / CAPACITY)
	if powered and stored_litres > 0.0:
		if _float.is_stopped():
			_float.start()
		if not pumping and (stored_litres >= FLOAT_ON or _wait >= 3.0):
			pumping = true
			_run_litres = 0.0
			_grate.set_shader_parameter("pumping", true)
			if stored_litres > .05:
				_coast = 0.0
				_tail.stop()
				_motor.volume_db = MOTOR_DB
				_motor.pitch_scale = MOTOR_PITCH
				_motor.play()
	else:
		_float.stop()
		_wait = 0.0
		draining_rate = 0.0
		if pumping:
			pumping = false
			_grate.set_shader_parameter("pumping", false)
			if _coast <= 0.0:
				_motor.stop()


func _cycle() -> void:
	if pumping:
		var sent := minf(stored_litres, max_rate_lps * STEP)
		stored_litres -= sent
		_run_litres += sent
		_discharge(sent, _mixture, STEP)
		# Only the last stroke can draw air. A power cut or Tidy may
		# stop a full pump without sending any water down the pipe.
		if stored_litres == 0.0 and _motor.playing:
			_coast = COAST_SECONDS
			_tail.volume_db = lerpf(-26.0, -16.5, minf(_run_litres / FLOAT_ON, 1.0))
			_tail.stream = Sounds.decoded(_tail.stream)
			_tail.play()
			set_physics_process(true)
	else:
		_wait += STEP   # also clear a small last trickle after the rain passes
	_update()


func _fill(litres: float, colour: Color) -> float:
	var taken := minf(litres, CAPACITY - stored_litres)
	if taken <= 0.0:
		return 0.0
	stored_litres += taken
	_mixture = _mixture.lerp(colour, taken / stored_litres)
	_update()
	return taken


func accept_runoff(litres: float, colour: Color, _dt: float) -> float:
	return _fill(litres, colour) if open else 0.0


func backflow(arrived: float, area: float, dt: float) -> float:
	var excess := maxf(0.0, arrived - area * LINE_RATING * dt / 3600.0)
	var branch := minf(excess * .45, BRANCH_LPS * dt)
	var admitted := _fill(branch, Water.COLOUR)
	var below := admitted
	# At the high-water mark the rest continues to the street. Water
	# already on the slab stays there for towels, wet impacts or the grate.
	if branch > admitted and _covers.is_empty():
		var sheet := Water.floor_sheet_at(global_position)
		var wet := sheet.water if sheet else 0.0
		var spill := minf(branch - admitted, SLAB_LIMIT - wet)
		if spill > 0.0:
			# Feed the slots on both sides. Use the actual floor pool, even if
			# a laundry spill got there first.
			var outlet := global_position + Vector3(.072, 0.0, .048)
			if not sheet:
				sheet = Water.place_puddle(self, outlet, spill * .62, Water.COLOUR, null, false)
			else:
				# A spill from the sink may have started under the app root.
				# Paint it with the laundry room when the lights change.
				if sheet.get_parent() != self:
					sheet.reparent(self)
				sheet.add_water(outlet, spill * .62, Water.COLOUR)
			sheet.add_water(global_position - Vector3(.09, 0.0, .036), spill * .38, Water.COLOUR)
			if sheet != _spill:
				_spill = sheet
				sheet.flood_finish(WATER, global_position, _grate.get_shader_parameter("tint"))
				_spill_slot = _view.add_room_effect("basement", sheet, _spill_slot)
			admitted += spill
	inlet_litres += admitted
	_flow_sound(below, admitted - below, dt)
	return admitted


# The storm line still runs with the power off. Only water that makes
# it into the well or through the slots can be heard here.
func _flow_sound(below: float, spill: float, dt: float) -> void:
	if not _covers.is_empty() or below + spill < .01 * dt or dt <= 0.0:
		_remaining = 0.0
		return
	var depth := stored_litres / CAPACITY
	var muffled := lerpf(.06, .16, depth)
	_target = sqrt((below * muffled * muffled + spill * .4 * .4) / (BRANCH_LPS * dt))
	# One continuous take across runoff batches. When the last batch
	# arrives the roof can sleep without sending a final zero flow.
	_remaining = dt + .03
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	# Let the rotor slow under the first bubbles. The recording carries
	# the last drops on its own once both the motor and inflow are quiet.
	if _coast > 0.0:
		_coast = maxf(0.0, _coast - dt)
		if _coast == 0.0:
			_motor.stop()
		else:
			var speed := _coast / COAST_SECONDS
			_motor.pitch_scale = lerpf(.62, MOTOR_PITCH, speed)
			_motor.volume_db = MOTOR_DB + linear_to_db(speed * speed)
	if _target > 0.0 or _level > 0.0:
		_fade_inflow(dt)
	if _coast == 0.0 and _level == 0.0:
		set_physics_process(false)


func _fade_inflow(dt: float) -> void:
	_remaining -= dt
	if _remaining <= 0.0 or not _covers.is_empty():
		_target = 0.0
	var next := move_toward(_level, _target, dt * 1.6)
	if next == 0.0:
		_stop_flow()
	elif next != _level:
		_level = next
		_inflow.volume_db = linear_to_db(_level)
		if not _inflow.playing:
			_inflow.play()


func _stop_flow() -> void:
	_inflow.stop()
	_level = 0.0
	_target = 0.0
	_remaining = 0.0


func _tidy() -> void:
	_coast = 0.0
	_run_litres = 0.0
	_motor.stop()
	_tail.stop()
	_stop_flow()
	set_physics_process(false)
	stored_litres = 0.0
	inlet_litres = 0.0
	drained_litres = 0.0
	mud_drained = 0.0
	last_liquid_colour = Water.COLOUR
	_mixture = Water.COLOUR
	_spill = null
	_update()
