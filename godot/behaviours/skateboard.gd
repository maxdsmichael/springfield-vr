# Behaviour "skateboard": Bart's skateboard rolls on its wheels.
#
# The board is an ordinary carried thing (a grabbable prop): you pick it up, carry it and throw it like
# anything else, and it lands with a wooden clack. This adds only the wheels. While it sits on its four
# wheels on something, it runs freely along its length, slowing gently, but hardly slides sideways,
# because wheels grip across their way. So set it down moving, or drop it on its wheels as you walk, and
# it rolls on across the floor, rumbling, until it slows to a stop or knocks into something. Upside down
# or on its edge it is just a plank of wood and slides to a stop like one.
#
# How: on its wheels it has no friction of its own (lib/matter.gd's wood friction comes back off its
# wheels), and each physics step this takes away most of its sideways speed and a little of its speed
# along its length. It works only while the board moves: lying still, its body sleeps and so does this.
extends Node3D

const ROLL_DRAG := 0.35      # metres a second, each second: how quickly it slows rolling along its length
const GRIP := 14.0           # how quickly sideways sliding stops on its wheels, each second
const TURN_DRAG := 5.0       # how quickly its wheels stop it spinning round where it stands, each second
const UPRIGHT := 0.85        # how near its top must face up to be on its wheels (the cosine of about 30 degrees)
const STILL := 0.03          # metres a second: slower than this on its wheels, it stops
const RUMBLE := 0.15         # metres a second: rolling faster than this, its wheels rumble

var app: Node
var prop: Node3D
var carried: Carried
var body: RigidBody3D
var rolled := 0.0            # metres it has rolled on its wheels since the room was built: for the room test
var _wood: PhysicsMaterial   # its own friction, off its wheels
var _wheels: PhysicsMaterial
var _rumble: AudioStreamPlayer3D


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	set_physics_process(false)
	carried = prop.get_meta("carried") if prop.has_meta("carried") else null
	if carried == null:
		push_error("skateboard %s: not a grabbable prop" % prop.name)
		return
	body = carried.body
	_wood = body.physics_material_override
	_wheels = PhysicsMaterial.new()
	_wheels.friction = 0.0
	_wheels.bounce = _wood.bounce
	carried.taken.connect(func(_hand): set_physics_process(true))
	carried.released.connect(func(_hand): set_physics_process(true))
	carried.hit.connect(func(_by, _at, _speed): set_physics_process(true))
	body.sleeping_state_changed.connect(func():
		if not body.sleeping:
			set_physics_process(true))
	_rumble = AudioStreamPlayer3D.new()
	_rumble.stream = Sounds.stream("skateboard_roll")
	_rumble.finished.connect(func():   # a short loop of wheel noise, played again while it rolls
		if on_wheels() and absf(_along_speed()) > RUMBLE:
			_rumble.play())
	body.add_child(_rumble)


# Lying on its wheels on something, not in a hand.
func on_wheels() -> bool:
	return carried.holder == null and not body.freeze and body.global_basis.y.dot(Vector3.UP) > UPRIGHT \
			and not body.get_colliding_bodies().is_empty()


# Its length, flat along the floor: the way its wheels roll.
func _length_way() -> Vector3:
	var way := body.global_basis.x
	way.y = 0.0
	return way.normalized() if way.length() > 0.01 else Vector3.RIGHT


func _along_speed() -> float:
	return body.linear_velocity.dot(_length_way())


func _physics_process(dt: float) -> void:
	if body == null or carried.broken:
		set_physics_process(false)
		return
	var wheels := on_wheels()
	body.physics_material_override = _wheels if wheels else _wood
	if not wheels:
		_quiet()
		if carried.holder == null and (body.freeze or body.sleeping):
			set_physics_process(false)
		return
	var length := _length_way()
	var across := Vector3.UP.cross(length).normalized()
	var v := body.linear_velocity
	var along := v.dot(length)
	var side := v.dot(across)
	side -= side * minf(GRIP * dt, 1.0)
	along = signf(along) * maxf(absf(along) - ROLL_DRAG * dt, 0.0)
	if absf(along) < STILL and absf(side) < STILL:
		along = 0.0
		side = 0.0
	body.linear_velocity = length * along + across * side + Vector3.UP * v.y
	var spin := body.angular_velocity
	spin.y -= spin.y * minf(TURN_DRAG * dt, 1.0)
	body.angular_velocity = spin
	rolled += absf(along) * dt
	if absf(along) > RUMBLE:
		var loud := linear_to_db(clampf(absf(along) / 2.0, 0.15, 1.0))
		_rumble.volume_db = loud
		_rumble.pitch_scale = clampf(0.7 + absf(along) * 0.25, 0.7, 1.4)
		if not _rumble.playing:
			_rumble.play()
	else:
		_quiet()
	if along == 0.0 and side == 0.0 and absf(v.y) < STILL and body.angular_velocity.length() < 0.05:
		# (not while it still drops or bounces: put to sleep on the step it lands, it would keep its fall)
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		body.physics_material_override = _wood   # at rest it is wood again, so a wake this misses can't send it gliding
		body.sleeping = true   # come to rest: nothing more to do until something moves it
		set_physics_process(false)


func _quiet() -> void:
	if _rumble and _rumble.playing:
		_rumble.stop()


func tidy() -> void:
	_quiet()
	if body:
		body.physics_material_override = _wood
	set_physics_process(false)
