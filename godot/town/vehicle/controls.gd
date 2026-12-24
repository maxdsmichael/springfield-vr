# What the person at the wheel asks for now: by hand, by stick or by keys. All three are always on. One object,
# filled again in each step. It knows nothing of cars.
extends RefCounted

const PEDAL := .08        # a trigger pulled less than this is a finger lying on it
const STICK := .14        # dead zone of a stick that drives,
const AT_WHEEL := .35     # and of the one under the thumb of a hand that holds the wheel
const STOPPING := .6

var steer := 0.0          # -1 to 1, plus is right
var gas := 0.0            # 0 to 1
var brake := 0.0
var stick := Vector2.ZERO # with no hand on the wheel: the stick that is pushed further, and the keys. Back can brake or go back: the car says which
var by_hand := false      # a hand is on the wheel


# `flat`: on a screen, where no hand is tracked.
func read(player: Player, grabber: HandGrabber, wheel: Node, flat: bool) -> void:
	gas = 0.0
	brake = 0.0
	stick = Vector2.ZERO
	by_hand = false
	for c in player.hands:
		if not flat and not c.get_has_tracking_data():   # the headset has lost this hand: it is not there
			continue
		var pushed := c.get_vector2("primary")
		if wheel.held_by(c):
			by_hand = true
			var pull := grabber.trigger_analog(c)
			if pull > PEDAL and c == player.right:
				gas = maxf(gas, pull)
			elif pull > PEDAL:
				brake = maxf(brake, pull)
			gas = maxf(gas, _past(pushed.y, AT_WHEEL))
			brake = maxf(brake, _past(-pushed.y, AT_WHEEL))
		elif pushed.length() > stick.length():
			stick = pushed
	if by_hand:   # the other hand's stick is for looking round
		stick = Vector2.ZERO
		steer = -wheel.angle / wheel.high
		return
	stick = corner(stick)
	stick.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	stick.y += float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
	stick = Vector2(_past(stick.x, STICK) - _past(-stick.x, STICK), _past(stick.y, STICK) - _past(-stick.y, STICK))
	steer = stick.x
	gas = maxf(stick.y, 0.0)
	brake = float(Input.is_physical_key_pressed(KEY_SPACE))


# The menu is open: no gas, and a soft stop. The wheel stays as it is.
func stop() -> void:
	gas = 0.0
	brake = STOPPING
	stick = Vector2.ZERO


# Nothing is asked. After getting in or the menu, everything must be let go once.
func idle() -> bool:
	return gas == 0.0 and brake == 0.0 and stick == Vector2.ZERO


# A stick at its corner is full on both axes, as two keys are.
static func corner(v: Vector2) -> Vector2:
	var most := maxf(absf(v.x), absf(v.y))
	return (v * v.length() / most).clampf(-1.0, 1.0) if most > 0.0 else v


static func _past(value: float, dead: float) -> float:
	return clampf((value - dead) / (1.0 - dead), 0.0, 1.0)
