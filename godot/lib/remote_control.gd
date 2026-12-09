# Buttons on a thing you carry: a TV remote.
#
# How it feels: pick it up like anything loose (it is a Carried thing). Press its buttons with a
# fingertip of your other hand: each is a shared PushButton riding on it, so your finger points by itself
# as it comes near, the button goes in, and it clicks. The hand that holds it never presses its buttons
# with a finger, and a finger that slides over a button from the side doesn't either (PushButton), so
# taking it, holding it and passing it from hand to hand press nothing.
#
# Pull the trigger of the hand that holds it and that presses the first button (power), as pointing a
# remote and pressing does. Only a pull that starts once the remote has been in that hand a moment
# counts: a hand closing on it shuts its grip and then its trigger, and that is taking it, not pressing.
#
# It says which button with `pressed`. What a press does is up to whoever made it (behaviours/tv.gd).
#
#   var remote := RemoteControl.make(carried, [["power", Color.RED, Vector2(-0.07, 0)], ...])
#   remote.pressed.connect(func(key: String): ...)
#
# Each button is [name, colour, where on the top face (along its length, across it), metres from its
# middle, and optionally a mark: "up" or "down" for a small arrow]. The thing lies with its top up, as the
# room built it; along is its own x, across its own z.
class_name RemoteControl
extends Node

signal pressed(key: String)

const BUTTON := Vector3(0.014, 0.005, 0.012)   # long, tall, wide
const TRAVEL := 0.003
const REACH := 0.008        # a fingertip this near a button's middle presses it: on the button itself, no wider
const SETTLE := 0.4         # seconds in a hand before that hand's trigger can press: closing on it is not a press
const INK := Color(0.1, 0.06, 0.06)

var carried: Carried
var buttons := {}           # name -> PushButton
var _first := ""            # the trigger presses this one
var _trigger_was := true    # the trigger, last frame; true until the hand that holds it has let it go
var _hand: XRController3D   # the hand that has it,
var _in_hand := 0.0         # and for how long, in seconds


static func make(thing: Carried, layout: Array, house: House) -> RemoteControl:
	var remote := RemoteControl.new()
	remote.name = "remote control"
	remote.carried = thing
	var looks: Node3D = thing.looks if thing.looks else thing.body
	var top := thing.box.end.y
	for b: Array in layout:
		var key: String = b[0]
		var face := MeshInstance3D.new()
		face.name = "remote button " + key
		face.mesh = BoxMesh.new()
		face.mesh.size = BUTTON
		face.material_override = _paint(b[1])
		looks.add_child(face)
		face.position = Vector3(b[2].x, top + BUTTON.y / 2.0 - 0.002, b[2].y)
		house.outline(face)
		if b.size() > 3:   # a small arrow lying on its top, pointing along the remote
			var arrow := MeshInstance3D.new()
			arrow.mesh = PrismMesh.new()
			arrow.mesh.size = Vector3(0.007, 0.006, 0.001)
			arrow.material_override = _paint(INK)
			var forward := Vector3.LEFT if b[3] == "up" else Vector3.RIGHT   # "up" points to its front end, -x
			arrow.transform = Transform3D(Basis(forward.cross(Vector3.UP), forward, Vector3.UP), Vector3(0, BUTTON.y / 2.0 + 0.0005, 0))
			face.add_child(arrow)
		var button := PushButton.new()
		face.add_child(button)
		button.build(Vector3.DOWN, TRAVEL)
		button.radius = REACH
		button.pressed.connect(func(_hand): remote._press(key))
		remote.buttons[key] = button
		if remote._first == "":
			remote._first = key
	looks.add_child(remote)
	return remote


static func _paint(colour: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = colour
	return paint


func _press(key: String) -> void:
	Sounds.play("knob_click", carried.body.global_position, -8.0, 1.8)   # a small plastic click
	pressed.emit(key)


func _process(dt: float) -> void:
	var hand := carried.holder
	if hand != _hand:   # taken, or passed to the other hand: that hand's trigger must be let go first
		_hand = hand
		_in_hand = 0.0
		_trigger_was = true
	_in_hand += dt
	var pulling := hand != null and PushButton.grabber != null and PushButton.grabber.pulling_trigger(hand)
	if pulling and not _trigger_was and _in_hand > SETTLE:
		Hands.buzz(hand, 0.4, 0.04)
		_press(_first)
	_trigger_was = pulling or hand == null
