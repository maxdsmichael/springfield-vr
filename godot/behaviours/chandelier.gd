# Behaviour "chandelier": a hanging brass lamp that knocks and rattles when it is struck. Everything else is the
# lamp's (behaviour "lamp"): its candle bulbs glow, and with "ceiling" in its name it is the room's light, which the
# room's light switch or dimmer works.
#
# How it feels: bat it with a hand, or throw something at it, and it swings on its chain (the spec's
# "swings": "down") with a knock on its brass, louder the harder it was struck. If that set it swinging, its arms
# and cups rattle softly a moment later. It settles by itself.
#
# It costs nothing while it hangs still: the knock comes from the physics telling it something touched
# it, not from watching it every frame.
extends "res://behaviours/lamp.gd"

const QUIET_FOR := 0.35   # seconds between two knocks, so a hand resting on it doesn't buzz
const RATTLES := 0.3      # seconds from the knock to the rattle, when the lamp is about as far out as it swings
const SWUNG := 0.12       # radians it must have turned by then, or it only trembled

var _swinging: Swinging
var knocks := 0           # how many times it has been struck: for the room test
var _next_knock := 0.0


func setup(the_prop: Node3D, main: Node) -> void:
	super(the_prop, main)
	_swinging = prop.get_meta("swinging") if prop.has_meta("swinging") else null
	if _swinging == null:
		push_error("chandelier %s: it doesn't swing (\"swings\": \"down\" in the spec)" % prop.name)
		return
	_swinging.hit.connect(func(_by: Node3D, at: Vector3, speed: float): knock(at, speed))
	_swinging.taken.connect(func(hand: XRController3D): knock(hand.global_position, 1.0))
	var body := _swinging.body
	body.contact_monitor = true   # a hand brushing it: the physics says so once, when it starts touching
	body.max_contacts_reported = 2
	body.body_entered.connect(func(other: Node):
		if other is CollisionObject3D and other.collision_layer & (Layers.HANDS | Layers.ITEMS):   # not the ceiling it hangs from
			knock(other.global_position, maxf(1.0, body.angular_velocity.length() * 0.5)))


# A knock on the brass where it was struck.
func knock(at: Vector3, speed: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _next_knock:
		return
	_next_knock = now + QUIET_FOR
	knocks += 1
	var loud := linear_to_db(clampf(speed / 3.0, 0.25, 1.0))
	Sounds.play("chandelier_knock", at, loud, randf_range(0.94, 1.06))
	get_tree().create_timer(RATTLES).timeout.connect(_rattle.bind(loud))


# The lamp's own loose parts, from the middle of it. The recordings are 11 dB softer than the knocks.
func _rattle(loud: float) -> void:
	var body := _swinging.body
	if body.global_basis.y.angle_to(_swinging._rest.basis.y) > SWUNG:
		Sounds.play("chandelier_sway", body.to_global(_swinging.box.get_center()), loud, randf_range(0.94, 1.06))
