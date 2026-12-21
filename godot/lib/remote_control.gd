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
# Nobody holding it, it does nothing at all each frame: a hand taking it wakes it.
#
# It says which button with `pressed`. What a press does is up to whoever made it (behaviours/tv.gd).
#
#   var remote := RemoteControl.make(carried, [["power", Color.RED, Vector2(-0.07, 0), "power"], ...], house,
#           [["POWER", Vector2(-0.055, 0)], ...])
#   remote.pressed.connect(func(key: String): ...)
#
# Each button is [name, colour, where on the top face (along its length, across it), metres from its
# middle, and optionally its mark, moulded into its top: "power" (a round button with the power sign),
# "up" or "down" (an arrow), "plus" or "minus"]. The words are printed on the top: [text, where]. The
# thing lies with its top up, as the room built it; along is its own x (its front end, which points at
# the set, is -x), across its own z.
class_name RemoteControl
extends Node

signal pressed(key: String)

const BUTTON := Vector3(0.017, 0.0065, 0.016)   # long, tall, wide; a round one is as wide as it is long
const SUNK := 0.002          # a button sits this far down into the top, so it stands 4.5 mm proud
const TRAVEL := 0.0035       # pressed home, it sits nearly flush: you see which one went in
const REACH := 0.008         # a fingertip this near a button's middle presses it: on the button itself, no wider
const SETTLE := 0.4          # seconds in a hand before that hand's trigger can press: closing on it is not a press
const INK := Color("#1A1010")
const PRINT := Color("#F4F1E6")   # the words, and the power sign on the red button: off-white
const LABEL_RANGE := 1.5     # metres: the words are drawn only this near (holding it, or sitting by it)

static var _paint: StandardMaterial3D   # every button's one material: their colours are in their meshes
static var _font: Font

var carried: Carried
var buttons := {}           # name -> PushButton
var marks := {}             # name -> its mark, "" for none
var labels: Array[Label3D] = []
var _first := ""            # the trigger presses this one
var _trigger_was := true    # the trigger, last frame; true until the hand that holds it has let it go
var _hand: XRController3D   # the hand that has it,
var _in_hand := 0.0         # and for how long, in seconds
var _player: Player
var _centred := false
var _repeat := 0.0
var _key := ""


static func make(thing: Carried, layout: Array, house: House, words := []) -> RemoteControl:
	var remote := RemoteControl.new()
	remote.name = "remote control"
	remote.carried = thing
	var looks: Node3D = thing.looks if thing.looks else thing.body
	var top := thing.box.end.y
	for b: Array in layout:
		var key: String = b[0]
		var mark: String = b[3] if b.size() > 3 else ""
		var face := MeshInstance3D.new()
		face.name = "remote button " + key
		face.mesh = _cap(b[1], mark)
		face.material_override = _material()
		looks.add_child(face)
		face.position = Vector3(b[2].x, top - SUNK + BUTTON.y / 2.0, b[2].y)
		house.outline(face)   # it and its outline stop being drawn at the distances every small thing does (house.gd)
		var button := PushButton.new()
		face.add_child(button)
		button.build(Vector3.DOWN, TRAVEL)
		button.radius = REACH
		button.pressed.connect(func(_hand): remote._press(key))
		remote.buttons[key] = button
		remote.marks[key] = mark
		if remote._first == "":
			remote._first = key
	if _font == null:
		_font = Menu.font()
	for w: Array in words:
		var label := Label3D.new()
		label.name = "remote label " + w[0]
		label.text = w[0]
		label.font = _font
		label.font_size = 48
		label.pixel_size = 0.00013
		label.modulate = PRINT
		label.outline_size = 0
		label.shaded = true
		label.visibility_range_end = LABEL_RANGE
		# Lying on the top, read from the end you hold: the words run across it, their tops toward its front.
		label.transform = Transform3D(Basis(Vector3.FORWARD, Vector3.LEFT, Vector3.UP), Vector3(w[1].x, top + 0.0004, w[1].y))
		looks.add_child(label)
		remote.labels.append(label)
	looks.add_child(remote)
	return remote


static func _material() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.roughness = .78
		_paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
	return _paint


# One button's mesh, its middle at its origin: a cap rounded off at its corners (round, for power), its
# mark lying on its top in ink (off-white on a red button). Its underside is never seen: it is sunk into the remote.
static func _cap(colour: Color, mark: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := BUTTON.y / 2.0
	var ring := PackedVector2Array()   # its outline seen from above: x along it, y across it
	if mark == "power":
		for i in 20:
			ring.append(Vector2.from_angle(TAU * i / 20.0) * BUTTON.x / 2.0)
	else:
		var r := 0.003
		var half := Vector2(BUTTON.x, BUTTON.z) / 2.0 - Vector2(r, r)
		var quarters: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
		for corner in 4:   # round from +x +y, corner by corner
			var middle := half * quarters[corner]
			for k in 4:
				ring.append(middle + Vector2.from_angle(PI / 2.0 * (corner + k / 3.0)) * r)
	var n := ring.size()
	for i in n:
		var a := ring[i]
		var b := ring[(i + 1) % n]
		var na := _out(ring, i)
		var nb := _out(ring, (i + 1) % n)
		var side := [Vector3(a.x, -h, a.y), Vector3(b.x, -h, b.y), Vector3(b.x, h, b.y), Vector3(a.x, h, a.y)]
		var normals := [na, nb, nb, na]
		_quad(st, colour, side, normals, na + nb)
		_tri(st, colour, [Vector3(0, h, 0), Vector3(a.x, h, a.y), Vector3(b.x, h, b.y)], [Vector3.UP, Vector3.UP, Vector3.UP], Vector3.UP)
	var ink := PRINT if mark == "power" else INK
	var y := h + 0.0002   # just above the top, so it never flickers into it
	match mark:
		"up", "down":   # an arrow pointing to the front end (-x) for up, the back for down
			var tip := -0.005 if mark == "up" else 0.005
			_tri(st, ink, [Vector3(tip, y, 0), Vector3(-tip * 0.6, y, -0.005), Vector3(-tip * 0.6, y, 0.005)], [Vector3.UP, Vector3.UP, Vector3.UP], Vector3.UP)
		"plus", "minus":   # a bar across it, read from the end you hold; and one along it for plus
			_flat(st, ink, Rect2(-0.001, -0.0045, 0.002, 0.009), y)
			if mark == "plus":
				_flat(st, ink, Rect2(-0.0045, -0.001, 0.009, 0.002), y)
		"power":   # a ring open toward the front, and a bar through the gap
			var steps := 14
			for i in steps:
				var from := Vector2.LEFT.rotated(deg_to_rad(40.0 + 280.0 * i / steps))
				var to := Vector2.LEFT.rotated(deg_to_rad(40.0 + 280.0 * (i + 1) / steps))
				var ring_band := [Vector3(from.x * 0.0033, y, from.y * 0.0033), Vector3(to.x * 0.0033, y, to.y * 0.0033),
						Vector3(to.x * 0.0046, y, to.y * 0.0046), Vector3(from.x * 0.0046, y, from.y * 0.0046)]
				_quad(st, ink, ring_band, [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], Vector3.UP)
			_flat(st, ink, Rect2(-0.0056, -0.00065, 0.005, 0.0013), y)
	return st.commit()


static func _out(ring: PackedVector2Array, i: int) -> Vector3:   # outward, square to the outline at corner i
	var d := ring[(i + 1) % ring.size()] - ring[i - 1]
	return Vector3(d.y, 0, -d.x).normalized()


static func _flat(st: SurfaceTool, colour: Color, r: Rect2, y: float) -> void:   # a flat rectangle facing up: x along, y across
	var corners := [Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y)]
	_quad(st, colour, corners, [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], Vector3.UP)


static func _quad(st: SurfaceTool, colour: Color, p: Array, normals: Array, out: Vector3) -> void:
	_tri(st, colour, [p[0], p[1], p[2]], [normals[0], normals[1], normals[2]], out)
	_tri(st, colour, [p[0], p[2], p[3]], [normals[0], normals[2], normals[3]], out)


# One triangle seen from `out`. Godot draws a face whose corners go clockwise as you look at it.
static func _tri(st: SurfaceTool, colour: Color, p: Array, normals: Array, out: Vector3) -> void:
	var order := [0, 2, 1] if (p[1] - p[0]).cross(p[2] - p[0]).dot(out) > 0.0 else [0, 1, 2]
	for i: int in order:
		st.set_color(colour)
		st.set_normal(normals[i])
		st.add_vertex(p[i])


func _ready() -> void:
	set_process(false)   # nothing to watch until a hand takes it
	carried.taken.connect(_taken)
	carried.released.connect(_released)


func thumb_controls(player: Player) -> void:
	_player = player
	# Nose (-X) along the forearm, buttons tilted up toward the thumb.
	var face := Basis(Vector3.RIGHT, deg_to_rad(19)) * Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)
	carried.grip_pose = Transform3D(face, Hands.GRIP - face * Vector3(.049, .002, 0))
	# One surface for the inset panel, finger ridges and battery door.
	var trim := preload("res://lib/car_trim.gd").new()
	var top := carried.box.end.y
	trim.cushion(Vector3(-.029, top-.001, 0), Vector3(.116, .0025, .048), Color("#242031"))
	for i in 5:
		var distance := .046 + .005*i
		trim.cushion(Vector3(distance, top-.0006, 0), Vector3(.0028,.0025,.029-.002*i), Color("#544C62"))
	var bottom := carried.box.position.y
	trim.cushion(Vector3(.041, bottom+.0002, 0), Vector3(.091,.0014,.034), Color("#201E29"))
	trim.cushion(Vector3(.041, bottom-.0001, 0), Vector3(.088,.0018,.031), Color("#443D4B"))
	for i in 3:
		trim.bar(Vector3(.070 + .003*i, bottom-.001, 0), Vector3(.0014,.001,.014), Color("#282632"))
	for label in labels:
		label.position.y = top + .0009
	var panel := trim.finish(carried.looks, "Rubber grip and bezel")
	panel.set_meta("no_ink", true)
	panel.visibility_range_end = LABEL_RANGE


func _taken(hand: XRController3D) -> void:
	# A pass has no release event for the old hand.
	if _hand and _player:
		_player.reserve_stick(_hand, false)
	_hand = hand
	_in_hand = 0.0
	_trigger_was = true
	_centred = false
	_key = ""
	if _player:
		_player.reserve_stick(hand, true)
	set_process(true)


func _released(hand: XRController3D) -> void:
	if _player:
		_player.reserve_stick(hand, false)
	_hand = null
	set_process(false)


func _click(key: String) -> void:
	var button: PushButton = buttons[key]
	if not button.down:
		button.knock(carried.body, _hand)
		Haptics.tick(_hand, .34, 185.0)


func _rock(axis: Vector2, dt: float) -> void:
	if axis.length_squared() < .28*.28:
		_centred = true
		_key = ""
		return
	if not _centred or _in_hand < .18:
		return
	if _key.is_empty():
		if maxf(absf(axis.x), absf(axis.y)) < .66:
			return
		if absf(axis.x) > absf(axis.y):
			_key = "volume up" if axis.x > 0.0 else "volume down"
		else:
			_key = "channel up" if axis.y > 0.0 else "channel down"
		_click(_key)
		_repeat = .46
	elif (_key == "volume up" and axis.x > .55) or (_key == "volume down" and axis.x < -.55):
		_repeat -= dt
		if _repeat <= 0.0:
			_click(_key)
			_repeat = .235


func _press(key: String) -> void:
	Sounds.play("knob_click", carried.body.global_position, -8.0, 1.8)   # a small plastic click
	pressed.emit(key)


func _process(dt: float) -> void:
	if _player and _player.pointer.enabled:
		_centred = false
		_trigger_was = true
		_key = ""
		return
	_in_hand += dt
	if _player:
		_rock(_player.thumb.call(_hand), dt)
	var pulling := PushButton.grabber != null and PushButton.grabber.pulling_trigger(_hand)
	if pulling and not _trigger_was and _in_hand > SETTLE:
		_click(_first)
	_trigger_was = pulling
