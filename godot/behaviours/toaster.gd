# Push or pull the lever down and it latches. At the middle setting
# it pops up two seconds later with a spring snap and a recorded bell.
#
# The lever is all of the game's lever, its knob and the stem behind it, and runs straight down the slot
# in the toaster's end: the spec gives it the travel, and the button holds it near the bottom (`stays`).
#
# The prop needs one split part with a "button" that is pushed down (rooms/kitchen/spec.json):
#   "moving toaster lever"
# Only the detailed appliance has a heat fade and a browning control.
#
# With the player's own episodes, pushed down with no bread in it, somebody remembers some advice about
# toasters. The lever stays down until he has finished, or until a hand takes it to lift it. Two pieces,
# then some minutes of just the toaster (clips/kitchen/toaster, docs/audio-and-clips.md).
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const REST := 240.0   # seconds of just the toaster after the last piece
const TOASTS := 2.0   # seconds
const STEP := PI / 5.0
const WARM := .35

var lever: PushButton
var dial: Knob
var lift: MeshInstance3D
var heat := 0.0
var duration := TOASTS
var _case: MeshInstance3D
var _timer: Timer
var _powered := true
var bread: Array[Carried] = []
var voice: ShowVoice
var shade := PackedFloat32Array([0.0, 0.0])
var _slots := PackedInt32Array([0, 1])
const FACING := Basis(Vector3.UP, PI / 6.0)


func setup(prop: Node3D, _main: Node) -> void:
	set_process(false)
	lever = PushButton.on(prop.find_child("moving toaster lever", true, false))
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = TOASTS
	_timer.timeout.connect(_pop)
	add_child(_timer)
	lever.pressed.connect(_on_pressed)
	voice = ShowVoice.on(prop, "kitchen/toaster", prop.to_local(lever.part.global_position))
	voice.rest = REST
	voice.ended.connect(func(_whole: bool) -> void: _pop())
	if lever.grip:
		lever.grip.taken.connect(func(_hand: XRController3D) -> void:
			if voice.talking():
				_pop())


func fit_controls(shell: MeshInstance3D, drawings: Dictionary, paint: Material) -> void:
	_case = shell
	# Only the paddle is a push target. The support under both slots
	# rides on the same transform and adds no second joint or poll.
	lift = MeshInstance3D.new()
	lift.name = "Bread lift"
	lift.mesh = drawings["toast-lift"]
	lift.material_override = paint
	lever.part.add_child(lift)
	var knob := MeshInstance3D.new()
	knob.name = "Browning dial"
	knob.mesh = drawings["toast-dial"]
	knob.material_override = paint
	knob.position = FACING * Vector3(-.041, .067, .156)
	knob.basis = FACING * Basis(Vector3.RIGHT, PI / 2.0)
	shell.add_child(knob)
	preload("res://lib/car_trim.gd").solid(knob)
	dial = Knob.new()
	dial.axis = Vector3.DOWN
	dial.low = -3 * STEP
	dial.high = 3 * STEP
	dial.ticks = 6
	dial.priority = 2
	knob.add_child(dial)
	dial.within = .044
	dial.released.connect(_set_shade)
	if drawings.has("bread-slice") and lever.thing:
		for i in 2:
			var slice := MeshInstance3D.new()
			slice.name = "bread slice %d" % (i+1)
			slice.mesh = drawings["bread-slice"]
			slice.material_override = paint
			shell.get_parent().add_child(slice)
			slice.global_transform = shell.global_transform * _rack(i)
			# A soft landing. Use the same grab and impact path as the other food.
			var info := {"tag":"grabbable", "material":"cloth", "mass":.036}
			slice.set_meta("extras", info)
			var item := Carried.make(slice, lever.thing.body.get_parent(), info)
			slice.set_meta("carried", item)
			item.sit_on(lever.thing)
			item.released.connect(_replace.bind(i))
			item.taken.connect(_lift_slice.bind(i))
			bread.append(item)
		lever.stroke_changed.connect(_ride)
		_separate()


func _rack(slot: int) -> Transform3D:
	return Transform3D(FACING, FACING * Vector3(-.022 if slot == 0 else .022, .157 - lever.depth, 0))


func _ride() -> void:
	for i in bread.size():
		if bread[i].seat == lever.thing:
			bread[i].move_seat(_rack(_slots[i]))


func _lift_slice(_hand: XRController3D, i: int) -> void:
	bread[i].priority = 0
	bread[i].within = .08
	_separate()


# Let go just above either empty slot. The wire guides centre the slice.
func _replace(hand: XRController3D, i: int) -> void:
	var item := bread[i]
	if item.seat or item.holder or lever.stays:
		return
	var local := FACING.inverse() * _case.to_local(item.body.global_position)
	if absf(local.x) > .078 or absf(local.z) > .10 or local.y < .14 or local.y > .29:
		return
	var slot := 0 if local.x < 0.0 else 1
	if bread[1-i].seat == lever.thing and slot == _slots[1-i]:
		slot = 1-slot
	_slots[i] = slot
	item.body.freeze = true
	item.body.linear_velocity = Vector3.ZERO
	item.body.angular_velocity = Vector3.ZERO
	item.body.global_transform = _case.global_transform * _rack(slot)
	item.sit_on(lever.thing, false)
	_separate()
	Haptics.clack(hand, .16)


# The metal guide separates the slots. Lifting one slice sideways should
# never knock its neighbour loose through the divider.
func _separate() -> void:
	if bread[0].seat == lever.thing or bread[1].seat == lever.thing:
		bread[0].body.add_collision_exception_with(bread[1].body)
	else:
		bread[0].body.remove_collision_exception_with(bread[1].body)


func _brown(i: int, amount: float) -> void:
	shade[i] = clampf(amount, 0.0, 1.0)
	# A second cycle keeps browning this particular slice.
	var golden := Color("#FFCB87")
	var color := Color.WHITE.lerp(golden, minf(shade[i]*2, 1.0))
	color = color.lerp(Color("#62311E"), smoothstep(.48, 1.0, shade[i]))
	var tint := color.srgb_to_linear()
	bread[i].looks.set_instance_shader_parameter(&"toast_tint", Vector4(tint.r, tint.g, tint.b, 1.0))


func _set_shade(_hand: XRController3D) -> void:
	var setting := roundi(dial.angle / STEP)
	dial.turn_to(setting * STEP)
	var next := TOASTS + setting * .32
	if lever.stays and not _timer.is_stopped():
		# Keep the time already toasted if the dial moves mid-cycle.
		_timer.start(maxf(.01, _timer.time_left + next - duration))
	duration = next


func _process(dt: float) -> void:
	if lever.stays:
		for i in bread.size():
			if bread[i].seat == lever.thing and shade[i] < 1.0:
				_brown(i, shade[i] + dt / 4.5)
	var was_warm := heat > WARM
	heat = move_toward(heat, 1.0 if lever.stays else 0.0, dt * (2.75 if lever.stays else 1.28))
	# Tell the shared grip feedback only on a change. A second pulse
	# here would cut the first one short on a physical controller.
	if lever.thing and was_warm != (heat > WARM):
		lever.thing.body.set_meta(&"warm_case", heat > WARM)
	_case.set_instance_shader_parameter(&"coil_heat", heat)
	if heat == 0.0 or (heat == 1.0 and bread.is_empty()):
		set_process(false)


func supply_changed(powered: bool) -> void:
	_powered = powered
	if not powered and lever.stays:
		_timer.stop()
		lever.stays = false   # the magnet releases the spring without the toast-ready bell
		set_process(heat > 0.0)
		Sounds.play("toaster_pop", lever.part.global_position)
	voice.powered = powered


func _on_pressed(hand: XRController3D) -> void:
	if lever.stays or not _powered:
		return
	lever.stays = true
	if lever.grip and lever.grip.holder:   # latched at the bottom: let go of the pinch cleanly
		lever.grip.enabled = false
		lever.grip.set_deferred("enabled", true)
	if hand:
		Haptics.clack(hand, 0.75)
	Sounds.play("toaster_down", lever.part.global_position)
	var empty := bread.all(func(slice: Carried) -> bool: return slice.seat != lever.thing)
	if not empty or not voice.say(0.7):   # talking, the voice's end is what pops it
		_timer.start(duration)
	set_process(dial != null)


func _pop() -> void:
	if not lever.stays:
		return
	lever.stays = false
	voice.stop()
	set_process(heat > 0.0)
	Sounds.play("toaster_pop", lever.part.global_position)
	Sounds.play("toaster_ding", lever.part.global_position)


# "Tidy the room": cancel any toast in flight and bring the lever back up silently.
func tidy() -> void:
	if _timer:
		_timer.stop()
	lever.stays = false
	voice.tidy()
	if dial:
		for i in bread.size():
			_slots[i] = i
			bread[i].tidy()
			bread[i].priority = 1
			bread[i].within = .04
			_brown(i, 0.0)
		if not bread.is_empty():
			_separate()
		dial.turn_to(0.0)
		duration = TOASTS
		heat = 0.0
		if lever.thing:
			lever.thing.body.set_meta(&"warm_case", false)
		_case.set_instance_shader_parameter(&"coil_heat", 0.0)
		set_process(false)
