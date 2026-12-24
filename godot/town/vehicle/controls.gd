# What the person at the wheel asks for now: by hand, by stick or by keys. All three are always on. One object,
# filled again in each step. It knows nothing of cars.
extends RefCounted

# What a screen says in every car.
const KEYS := "W A S D  Drive     Space  Brake     E  Out     R  Home     Mouse  Look     Click  Press, turn"
const PEDAL := .08        # a trigger pulled less than this is a finger lying on it
const STICK := .14        # dead zone of a stick that drives,
const AT_WHEEL := .35     # and of the one under the thumb of a hand that holds the wheel
const STOPPING := .6
const HALTING := .9       # with the menu open. Just not so hard that the tyres slide

var steer := 0.0          # -1 to 1, plus is right
var gas := 0.0            # 0 to 1
var brake := 0.0
var stick := Vector2.ZERO # with no hand on the wheel: the stick that is pushed further, and the keys. Back can brake or go back: the car says which
var by_hand := false      # a hand is on the wheel
var look := 0.0           # while one stick drives, the other one aside: for looking round
var _drives: XRController3D   # whose stick drives. It stays so until that stick is back in the middle
static var headset_off := false   # or it shows something else than this game (driver.gd)


# `flat`: on a screen, where no hand is tracked.
func read(player: Player, grabber: HandGrabber, wheel: Node, flat: bool) -> void:
	gas = 0.0
	brake = 0.0
	stick = Vector2.ZERO
	by_hand = false
	look = 0.0
	var drives: XRController3D = null
	for c in player.hands:
		if not flat and not c.get_has_tracking_data():   # the headset has lost this hand: it is not there
			continue
		var pushed := c.get_vector2("primary")
		if wheel and wheel.held_by(c):
			by_hand = true
			var pull := grabber.trigger_analog(c)
			if pull > PEDAL and c == player.right:
				gas = maxf(gas, pull)
			elif pull > PEDAL:
				brake = maxf(brake, pull)
			gas = maxf(gas, _past(pushed.y, AT_WHEEL))
			brake = maxf(brake, _past(-pushed.y, AT_WHEEL))
		elif pushed.length() > STICK and (drives == null or c == _drives or drives != _drives and pushed.length() > stick.length()):
			look = stick.x
			stick = pushed
			drives = c
		else:
			look = pushed.x
	_drives = drives
	if by_hand:   # you are not turned away from the wheel you hold
		look = 0.0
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


# The menu is open, or nobody looks: the car comes to a stand. No pedal and no stick counts, but a hand on the wheel still
# steers. The right one has the menu's laser: if it squeezes the rim, it lets go. Resting there it stays.
func halt(player: Player, grabber: HandGrabber, wheel: Node, flat: bool) -> void:
	if player.pointer.enabled and wheel and wheel.held_by(player.right) and grabber.grip.call(player.right, HandGrabber.KEEP):
		grabber.release(player.right)
	if wheel and wheel.hands_on() > 0:
		read(player, grabber, wheel, flat)
	stop()
	brake = HALTING


# No gas, and a soft stop. The wheel stays as it is.
func stop() -> void:
	gas = 0.0
	brake = STOPPING
	stick = Vector2.ZERO
	look = 0.0


# Nothing is asked. After getting in or the menu, everything must be let go once.
func idle() -> bool:
	return gas == 0.0 and brake == 0.0 and stick == Vector2.ZERO


# A stick at its corner is full on both axes, as two keys are.
static func corner(v: Vector2) -> Vector2:
	var most := maxf(absf(v.x), absf(v.y))
	return (v * v.length() / most).clampf(-1.0, 1.0) if most > 0.0 else v


static func _past(value: float, dead: float) -> float:
	return clampf((value - dead) / (1.0 - dead), 0.0, 1.0)
