# Behaviour "chandelier": a hanging brass lamp that knocks and rattles when it is struck. Everything else is the
# lamp's (behaviour "lamp"): its candle bulbs glow, and with "ceiling" in its name it is the room's light, which the
# room's light switch or dimmer works.
#
# How it feels: bat it with a hand or a broom, or throw something at it, and it swings on its chain (the spec's
# "swings": "down") with a knock on its brass, louder the harder it was struck: a brush is hardly heard. Its arms
# and cups rattle softly each time it swings back, softer and softer, until it only trembles. It settles by itself.
#
# It costs nothing while it hangs still: the knock comes from the physics telling it something touched
# it, and the lamp is watched for its rattles only until it hangs still again.
extends "res://behaviours/lamp.gd"

const QUIET_FOR := 0.35   # seconds between two knocks, so a hand resting on it doesn't buzz
const BLOW := 1.0         # metres a second: struck faster than this it is a blow, slower a tap
const WIDE := 0.155       # radians (9 degrees): it rattles when it swings back from further out than this, not when it trembles
const LIVELY := 0.5       # radians a second: nor when a hand moves it more slowly than this
const TOP_TURN := 5.0     # and this is the fastest it swings. A hard blow makes it jump faster than that for a moment

var _swinging: Swinging
var knocks := 0           # how many times it has been struck: for the room test
var _next_knock := 0.0    # physics step
var _out := 0.0           # how far out it hung a step ago, in radians
var _turning := Vector3.ZERO   # and how it turned then, in radians a second
var _outward := false     # whether it was on its way out
var _fastest := 0.0       # the fastest it has turned on that way
var _looked := 0          # the physics step this was in


func setup(the_prop: Node3D, main: Node) -> void:
	super(the_prop, main)
	_swinging = prop.get_meta("swinging") if prop.has_meta("swinging") else null
	if _swinging == null:
		push_error("chandelier %s: it doesn't swing (\"swings\": \"down\" in the spec)" % prop.name)
		return
	_swinging.hit.connect(func(_by: Node3D, at: Vector3, speed: float): knock(at, speed))
	_swinging.taken.connect(func(hand: XRController3D): knock(hand.global_position, _hand_speed(hand)))
	var body := _swinging.body
	body.contact_monitor = true   # a hand brushing it: the physics says so once, when it starts touching
	body.max_contacts_reported = 2
	body.body_entered.connect(_touched)
	body.sleeping_state_changed.connect(set_physics_process.bind(true))


# Something begins to touch it. How hard, that is how fast the hand or the thing goes: the lamp itself hardly turns yet. Or it
# was swinging, against a hand that keeps still: then as fast as it went a step before.
# A thing that strikes it also sends a `hit` in this step, which knows the very spot and the speed there. So this knock
# waits for the end of the step, and is heard only if no hit has knocked by then (QUIET_FOR): from a hand or a brush.
func _touched(other: Node) -> void:
	if not other is CollisionObject3D or not other.collision_layer & (Layers.HANDS | Layers.ITEMS):   # the ceiling it hangs from
		return
	var hung := _swinging.body.global_transform
	var local: Vector3 = hung.affine_inverse() * other.global_position
	var at := hung * local.clamp(_swinging.box.position, _swinging.box.end)   # on the lamp: a broom's middle is far from it
	var thing := Holdable.of(other) as Carried
	var speed := thing.impact_speed(at) if thing else _hand_speed(other.get_parent())
	knock.call_deferred(at, maxf(speed, _turning.cross(at - _swinging._pivot).length()))


# Metres a second: your real hand's, as the Grabber has it for a throw. The hand you see has been stopped by the lamp.
func _hand_speed(hand: Node) -> float:
	return app.grabber._speeds.get(hand, 0.0)


# A knock on the brass where it was struck, as loud at a speed as a thing that lands (Carried.sound_impact). Takes 1
# and 2 were recorded as taps, 3 and 4 as blows, and all four are equally loud.
func knock(at: Vector3, speed: float) -> void:
	set_physics_process(true)   # struck or taken, it may be woken without a word from the physics (Swinging._wake)
	var now := Engine.get_physics_frames()
	if now < _next_knock:
		return
	_next_knock = now + QUIET_FOR * Engine.physics_ticks_per_second
	var take := (3 if speed > BLOW else 1) + knocks % 2   # never the same one twice
	knocks += 1
	Sounds.play("chandelier_knock_%d" % take, at, linear_to_db(clampf(speed / 4.0, 0.07, 1.0)), randf_range(0.94, 1.06))


# Its loose parts rattle as it turns back, from the middle of it. (Struck off its middle it swings in an oval: then where
# it is furthest out.) How fast it swung there says how loud, so a swing that dies rattles softer each time. These
# recordings are 11 dB softer than the knocks.
func _physics_process(_dt: float) -> void:
	var body := _swinging.body
	var out := body.global_basis.y.angle_to(_swinging._rest.basis.y)
	var now := Engine.get_physics_frames()
	if now > _looked + 1:   # it hung still, or its room rested and it swung on unwatched: begin anew
		_out = out
		_outward = false
	_looked = now
	_turning = body.angular_velocity
	if out >= _out:
		_outward = _outward or out > _out
		_fastest = maxf(_fastest, _turning.length())
	else:
		if _outward and _out > WIDE and _fastest > LIVELY:
			Sounds.play("chandelier_sway", body.to_global(_swinging.box.get_center()), linear_to_db(minf(_fastest, TOP_TURN) / 8.0), randf_range(0.94, 1.06))
		_outward = false
		_fastest = _turning.length()
	_out = out
	if body.sleeping and out <= 0.03:   # the physics lets it sleep in a slow swing too, but then Swinging wakes it again
		set_physics_process(false)


func tidy() -> void:
	super()
	_out = 0.0   # it has just gone home at once, which is no swing back
