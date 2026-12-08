# Behaviour "chandelier": a hanging lamp that tinkles when it is knocked. Everything else is the lamp's
# (behaviour "lamp"): its bulbs glow, and with "ceiling" in its name it is the room's light, which the
# room's light switch or dimmer works.
#
# How it feels: bat it with a hand, or throw something at it, and it swings on its chain (the spec's
# "swings": "down") with a little jingle of glass, louder the harder it was struck. It settles by itself.
#
# It costs nothing while it hangs still: the jingle comes from the physics telling it something touched
# it, not from watching it every frame.
extends "res://behaviours/lamp.gd"

const QUIET_FOR := 0.35   # seconds between two jingles, so a hand resting on it doesn't buzz

var _swinging: Swinging
var jingles := 0          # how many times it has jingled: for the room test
var _next_jingle := 0.0


func setup(the_prop: Node3D, main: Node) -> void:
	super(the_prop, main)
	_swinging = prop.get_meta("swinging") if prop.has_meta("swinging") else null
	if _swinging == null:
		push_error("chandelier %s: it doesn't swing (\"swings\": \"down\" in the spec)" % prop.name)
		return
	_swinging.hit.connect(func(_by: Node3D, at: Vector3, speed: float): jingle(at, speed))
	_swinging.taken.connect(func(_hand: XRController3D): jingle(prop.global_position, 1.0))
	var body := _swinging.body
	body.contact_monitor = true   # a hand brushing it: the physics says so once, when it starts touching
	body.max_contacts_reported = 2
	body.body_entered.connect(func(other: Node):
		if other is CollisionObject3D and other.collision_layer & (Layers.HANDS | Layers.ITEMS):   # not the ceiling it hangs from
			jingle(prop.global_position, maxf(1.0, body.angular_velocity.length() * 0.5)))


# A jingle of glass from where it was struck.
func jingle(at: Vector3, speed: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _next_jingle:
		return
	_next_jingle = now + QUIET_FOR
	jingles += 1
	Sounds.play("chandelier_jingle", at, linear_to_db(clampf(speed / 3.0, 0.25, 1.0)), randf_range(0.94, 1.06))
