# Behaviour "soap_bar": slippery pink bathroom bar of soap (models/soap_bar.glb).
#
# Gets wet and covered in white cel lather bubbles under any running tap, hose spray, filled basin/tub,
# or wet VR hand. Squeeze the index trigger while holding a wet bar—or wave your wet hand briskly—and
# the bar squirts right out of your fist across the bathroom with a cartoon "soap_slip" FWOOP!
extends Node3D

const SLIP_HAND_SPEED := 1.45
const DRY_RATE := 0.045

var app: Node
var prop: MeshInstance3D
var carried: Carried
var wetness := 0.0
var slips := 0

var _foam_root: Node3D
var _trigger_was := false
var _slip_cooldown := 0.0
var _streams: Array[Water] = []


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	carried = prop.get_meta("carried", null)
	if carried == null:
		set_physics_process(false)
		return

	_build_lather_bubbles()

	carried.taken.connect(func(hand: XRController3D):
		_trigger_was = app.grabber.pulling_trigger(hand)
		if int(hand.get_meta("wet_until_ms", 0)) > Time.get_ticks_msec():
			wet(0.75)
		set_physics_process(true))
	carried.released.connect(func(_hand: XRController3D):
		if wetness <= 0.01:
			set_physics_process(false))
	set_physics_process(false)


func _build_lather_bubbles() -> void:
	_foam_root = Node3D.new()
	_foam_root.name = "soap lather"
	_foam_root.visible = false
	prop.add_child(_foam_root)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/bottles.gd").lather(_foam_root, prop.mesh.get_aabb())
		return

	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.albedo_color = Color(0.97, 0.99, 1.0)
	var offsets := [
		[Vector3(-0.022, 0.018, 0.008), 0.009],
		[Vector3(0.018, 0.019, -0.006), 0.011],
		[Vector3(0.004, 0.021, 0.012), 0.008],
		[Vector3(-0.010, 0.017, -0.014), 0.007],
		[Vector3(0.028, 0.015, 0.010), 0.007],
	]
	for item: Array in offsets:
		var b := MeshInstance3D.new()
		b.set_meta("no_ink", true)
		var sm := SphereMesh.new()
		sm.radius = item[1]
		sm.height = float(item[1]) * 2.0
		sm.radial_segments = 8
		sm.rings = 4
		b.mesh = sm
		b.material_override = bmat
		b.position = item[0]
		_foam_root.add_child(b)


func wet(amount := 1.0) -> void:
	wetness = clampf(maxf(wetness, amount), 0.0, 1.0)
	if _foam_root:
		_foam_root.visible = wetness > 0.15
	set_physics_process(true)


func _check_water_exposure(dt: float) -> void:
	var pos := carried.body.global_position
	# 1. Held by a recently wetted VR hand:
	if carried.holder and int(carried.holder.get_meta("wet_until_ms", 0)) > Time.get_ticks_msec():
		wet(minf(wetness + dt * 2.5, 1.0))
	# 2. Under any running tap or hose stream:
	if app and app.house:
		if _streams.is_empty() or not is_instance_valid(_streams[0]):
			_find_streams()
		for w in _streams:   # untyped: a freed stream must be skipped, not cast
			if is_instance_valid(w) and (w as Water).flow > 0.05:
				var top := (w as Water).global_position
				if pos.y < top.y + 0.03 and pos.y > top.y - 1.2 and Vector2(pos.x - top.x, pos.z - top.z).length() < 0.14:
					wet(1.0)
					return
	# 3. Resting inside a basin or bathtub with standing water:
	for v: Vessel in get_tree().get_nodes_in_group(Vessel.GROUP):
		if v.free_water() > 0.02 and pos.distance_to(v.surface()) < maxf(v.mouth.x, v.mouth.y) * 0.65:
			wet(1.0)
			return


# The taps', hose's and coffee maker's streams: looked for once among the ~115 behaviours, not every tick.
func _find_streams() -> void:
	_streams.clear()
	for b: Node in app.house.behaviours:
		if "water" in b and b.water is Water:
			_streams.append(b.water)


func slip_out_of_hand(hand: XRController3D) -> void:
	if carried == null or carried.holder != hand:
		return
	var vel := carried.moving()
	var shoot_dir := (-hand.global_basis.z + Vector3(0.0, 0.55, 0.0)).normalized()
	if vel.length() > 0.6:
		shoot_dir = (vel.normalized() + Vector3(0.0, 0.42, 0.0)).normalized()
	var at := carried.body.global_position
	app.grabber.release(hand)
	carried.body.freeze = false
	carried.body.sleeping = false
	carried.body.linear_velocity = shoot_dir * 4.2
	carried.body.angular_velocity = Vector3(6.0, 11.0, -5.0)
	slips += 1
	_slip_cooldown = 0.38
	carried.enabled = false
	Sounds.play("soap_slip", at, 0.0, randf_range(0.95, 1.08))
	Haptics.pulse(hand, 0.80, 0.055, 195.0)
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	if carried == null:
		set_physics_process(false)
		return
	if _slip_cooldown > 0.0:
		_slip_cooldown -= dt
		if _slip_cooldown <= 0.0:
			carried.enabled = true
	_check_water_exposure(dt)

	var hand := carried.holder
	if hand != null:
		var trig_now: bool = app.grabber.pulling_trigger(hand)
		var squeezed := trig_now and not _trigger_was
		_trigger_was = trig_now
		if wetness > 0.22 and (squeezed or carried.moving().length() > SLIP_HAND_SPEED):
			slip_out_of_hand(hand)
			return

	if wetness > 0.0:
		wetness = maxf(0.0, wetness - DRY_RATE * dt)
		if _foam_root:
			_foam_root.visible = wetness > 0.15
	if wetness <= 0.005 and _slip_cooldown <= 0.0 and carried.holder == null:
		set_physics_process(false)


func tidy() -> void:
	wetness = 0.0
	_slip_cooldown = 0.0
	if carried:
		carried.enabled = true
	if _foam_root:
		_foam_root.visible = false
	set_physics_process(false)
