# Show-off picket signs, for a video of this build only: reach over a shoulder into an invisible
# backpack and pull out a sign on a stake, in the old cartoon "hold up a sign" gag.
#
# Off unless switched on as the app starts (main.gd): `--signs` after the `--` on a PC, or an empty file
# called `signs` in the app's folder on the Quest (Media.QUEST_DIR), as for the benchmark. Off, this file
# is never even loaded: no nodes, no work. On, both signs are made while the house loads, so the
# shader warm-up draws their paint once, and they wait hidden and out of the physics until a hand
# takes one. To drop the feature, delete this file, tests/rooms/signs.gd and the lines naming them.
#
# Nothing here reads the squeeze (docs/interactions.md). The backpack is a plain Holdable that measures
# from behind the head: the Grabber decides a hand takes it, and it hands that hand on to the next sign
# with grabber.take, as the album passes a hand from a sleeve in its pocket to the loose sleeve. A sign is
# an ordinary Carried thing: it drops, falls and is thrown like any loose thing, and it turns with the
# hand, so a twist of the wrist shows its back. Let go behind the shoulder, it goes back in the backpack.
# "Tidy the room" puts it back too.
extends Node3D

# The backpack: a bar across the back of the shoulders, in the frame of the head turned only about the
# upright. A hand within ROOM of it, plus a hand's own reach (Holdable.within), is in the backpack.
const BEHIND := 0.22     # metres behind the eyes
const BELOW := 0.12      # metres below them: just over the shoulders
const ACROSS := 0.2      # metres to either side, so either hand reaches over either shoulder
const ROOM := 0.07

const INK := Color("1a1010")     # docs/style.md: the ink lines' near-black
const WOOD := Color("b98a5a")
# Each sign: its card's colour, and the lines on each face: [text, letter size in centimetres].
const SIGNS := [
	{"card": Color("f4d35e"), "front": [["WARNING", 10.0], ["to dogs or people", 5.5], ["with headphones on!", 5.5]]},
	{"card": Color("f4f1e6"), "front": [["Door knocking", 6.0], ["and door bell", 6.0], ["sound effects", 6.0], ["now...", 6.0]],
	 "back": [["You've been", 7.0], ["WARNED!", 11.0]]},
]
# A sign's own frame: the middle of the fist, the stake up its y, the front of the card toward +z. In the
# hand that is the fist's tunnel (Carried.grip_at): held as you hold the controller, the card stands
# upright over the fist and its front faces you.
const CARD := Vector3(0.62, 0.44, 0.024)   # foam board
const CARD_LOW := 0.2                       # its bottom edge, above the fist
const STAKE := Vector3(0.038, 0.7, 0.019)  # a one-by-two lath, sawn to a point. Thinner than the card,
const STAKE_LOW := -0.3                     # it runs up inside it, so nothing crosses either face
const POINT := 0.06                          # how long the point is
const TILTS := [-1.6, 2.2, -0.8, 1.5, -2.0]  # degrees each line leans, so it looks lettered by hand
const NUDGES := [0.008, -0.01, 0.004, -0.006, 0.01]   # and metres it sits off the middle

var app: Node
var backpack := Holdable.new()
var signs: Array[Carried] = []
var _next := 0


# A Carried thing that "Tidy the room" puts back in the backpack, not where it was made.
class Sign extends Carried:
	var put_away: Callable

	func tidy() -> void:
		put_away.call(self)


func _init() -> void:
	name = "PicketSigns"


func _ready() -> void:
	app = get_parent()
	backpack.part = app.head
	backpack.locks_hand = false   # the hand goes straight on to a sign
	backpack.measure = _from_backpack
	backpack.taken.connect(_pull_out)
	add_child(backpack)
	var wood := _paint(WOOD)
	var ink := _paint(INK)
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # lettering stays black in any light
	var stake := _stake_mesh()
	var font := _font()
	for i in SIGNS.size():
		var spec: Dictionary = SIGNS[i]
		var body := RigidBody3D.new()
		body.name = "Loose picket sign %d" % (i + 1)
		add_child(body)
		_stow_body(body)
		var card_at := Vector3(0, CARD_LOW + CARD.y / 2.0, 0)
		var stake_at := Vector3(0, STAKE_LOW + STAKE.y / 2.0, 0)
		for shape: Array in [[CARD, card_at], [STAKE, stake_at]]:
			var box := BoxShape3D.new()
			box.size = shape[0]
			var cs := CollisionShape3D.new()
			cs.shape = box
			cs.position = shape[1]
			body.add_child(cs)
		var card := MeshInstance3D.new()
		card.mesh = BoxMesh.new()
		(card.mesh as BoxMesh).size = CARD
		card.material_override = _paint(spec.card)
		card.position = card_at
		body.add_child(card)
		app.house.outline(card)
		app.house.box_lines(card, AABB(-CARD / 2.0, CARD))
		var lath := MeshInstance3D.new()
		lath.mesh = stake
		lath.material_override = wood
		body.add_child(lath)
		app.house.outline(lath)
		var words := MeshInstance3D.new()
		words.name = "Lettering"
		words.mesh = _lettering(spec, font)
		words.material_override = ink
		body.add_child(words)
		var size := AABB(-CARD / 2.0 + card_at, CARD).merge(AABB(Vector3(-STAKE.x / 2.0, STAKE_LOW, -STAKE.z / 2.0), STAKE))
		Matter.apply(body, size, {})
		var picket := Sign.new()
		picket.box = size
		picket.put_away = _stow
		body.add_child(picket)
		picket.released.connect(_let_go.bind(picket))
		signs.append(picket)


# How far a point is from the backpack: what the Grabber measures a hand by.
func _from_backpack(point: Vector3) -> float:
	var local := _shoulders().affine_inverse() * point
	return maxf(local.distance_to(Vector3(clampf(local.x, -ACROSS, ACROSS), -BELOW, BEHIND)) - ROOM, 0.0)


# A point in the backpack, `side` metres right of the middle (left, below 0): where a test reaches.
func behind_shoulder(side := 0.15) -> Vector3:
	return _shoulders() * Vector3(side, -BELOW, BEHIND)


# The head, turned only about the upright: it stands for the shoulders, which nothing tracks.
func _shoulders() -> Transform3D:
	var head: Transform3D = app.head.global_transform
	return Transform3D(Basis(Vector3.UP, head.basis.get_euler().y), head.origin)


# A hand took the backpack: it takes the next sign instead, its stake in the fist. The one the other
# hand holds is passed over; one lying about the house is pulled back out of the backpack.
func _pull_out(hand: XRController3D) -> void:
	var picket := signs[_next]
	if picket.holder != null:
		_next = (_next + 1) % signs.size()
		picket = signs[_next]
	_next = (_next + 1) % signs.size()
	var seen: Node3D = Hands.collision_hand(hand) if Hands.collision_hand(hand) else hand
	var body := picket.body
	body.process_mode = Node.PROCESS_MODE_INHERIT
	body.visible = true
	body.global_transform = seen.global_transform * Transform3D(Basis.IDENTITY, Hands.GRIP)
	app.grabber.take(hand, picket)
	Sounds.play("paper_rustle", body.global_position, -8.0)


# Let go behind the shoulder: back in the backpack. Anywhere else it falls as anything does.
func _let_go(hand: XRController3D, picket: Carried) -> void:
	if backpack.reach_from(Hands.reach_points(hand)) < backpack.within:
		_stow(picket)
		Sounds.play("paper_rustle", hand.global_position, -10.0, 0.85)


func _stow(picket: Carried) -> void:
	if picket.holder:
		return   # "Tidy the room" lets go of everything first; a sign still in a hand stays there
	_stow_body(picket.body)
	Carried.astir.erase(picket)


# Hidden and out of the physics: a sign in the backpack costs nothing, and no hand finds it.
static func _stow_body(body: RigidBody3D) -> void:
	body.freeze = true
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.visible = false
	body.process_mode = Node.PROCESS_MODE_DISABLED


# All the words on a sign, both faces, as one mesh: one draw. Each line is a TextMesh, leaned a little
# and shrunk to fit the card if it is too wide. The back's lines are turned round the stake, not
# mirrored, so they read the right way when the sign is turned.
static func _lettering(spec: Dictionary, font: Font) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var middle := CARD_LOW + CARD.y / 2.0
	var off := CARD.z / 2.0 + 0.0015   # just off the card's face
	for face: String in ["front", "back"]:
		var lines: Array = spec.get(face, [])
		if lines.is_empty():
			continue
		var facing := Transform3D(Basis(Vector3.UP, PI if face == "back" else 0.0), Vector3(0, 0, -off if face == "back" else off))
		var tall := 0.0
		for line: Array in lines:
			tall += line[1] * 0.0115   # each line and the space under it
		var y := middle + tall / 2.0
		for i in lines.size():
			var line: Array = lines[i]
			var text := TextMesh.new()
			text.font = font
			text.text = line[0]
			text.font_size = int(line[1] * 10.0)   # pixels of a thousandth of a metre
			text.pixel_size = 0.001
			text.depth = 0.0                       # its front only: no back to show through the card
			text.curve_step = 1.0                  # a millimetre: smooth enough, and few triangles
			var gap: float = line[1] * 0.0115
			var fit := minf(1.0, (CARD.x - 0.06) / maxf(text.get_aabb().size.x, 0.001))
			var lean := Basis(Vector3.BACK, deg_to_rad(TILTS[i % TILTS.size()])).scaled(Vector3.ONE * fit)
			st.append_from(text, 0, facing * Transform3D(lean, Vector3(NUDGES[i % NUDGES.size()], y - gap / 2.0, 0)))
			y -= gap
	return st.commit()


# A lath sawn to a point, its corners a few millimetres off true, so it looks cut by hand. Flat faces.
static func _stake_mesh() -> ArrayMesh:
	const ROUGH := [0.002, -0.0015, 0.001, -0.002, 0.0015, -0.001, 0.002, 0.0005]
	var foot := STAKE_LOW + POINT
	var top := STAKE_LOW + STAKE.y
	var ring := []   # four corners where the point starts, then four at the top, clockwise seen from above
	for i in 8:
		var sx := -1.0 if i % 4 in [0, 3] else 1.0
		var sz := -1.0 if i % 4 < 2 else 1.0
		ring.append(Vector3(sx * STAKE.x / 2.0 + ROUGH[i], (foot if i < 4 else top) + ROUGH[7 - i], sz * STAKE.z / 2.0 + ROUGH[(i + 3) % 8] * 0.5))
	var tip := Vector3(0.003, STAKE_LOW, 0.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)   # flat faces, as sawn
	var corners := []   # Godot's front faces wind clockwise
	for i in 4:
		var j := (i + 1) % 4
		corners.append_array([ring[i], ring[j], ring[j + 4], ring[i], ring[j + 4], ring[i + 4], ring[j], ring[i], tip])
	corners.append_array([ring[4], ring[5], ring[6], ring[4], ring[6], ring[7]])
	for v: Vector3 in corners:
		st.add_vertex(v)
	st.generate_normals()
	return st.commit()


# A bold, round hand: the first of these the system has (a PC's, the Quest's "casual"). Nothing is added to
# the project for it. Not thickened further (FontVariation's embolden): TextMesh can't fill the outlines
# that makes, and leaves letters out.
static func _font() -> Font:
	# Android's substituted casual font can produce contours TextMesh can't triangulate.
	if OS.has_feature("android"):
		return ThemeDB.fallback_font
	var hand := SystemFont.new()
	hand.font_names = PackedStringArray(["Comic Neue", "Comic Sans MS", "casual", "Chalkboard SE", "Marker Felt", "sans-serif"])
	hand.font_weight = 700
	return hand


static func _paint(colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 1.0
	return m
