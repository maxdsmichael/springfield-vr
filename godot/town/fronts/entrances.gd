# Exterior door leaves share one proximity sensor on the camera. The room
# owns collision at the jambs. Leaves never push a tracked player or trap
# someone who arrived mid-animation via a comfort jump.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const Solids := preload("res://town/exteriors/solids.gd")
const Grammar := preload("res://town/exteriors/grammar.gd")
const Front := preload("res://town/fronts/neighbors.gd")
const Entrance := preload("res://town/fronts/swing.gd")
const INK := Color("292038")
const CREAM := Color("ffdb8a")
const METAL := Color("a3b3c7")
const LEAVES := {
	"row-03": Color("965043"), "king-toots": Color("ad3036"),
	"flanders": Color("824584"), "milhouse": Color("b53f35"),
	"kwik": Color("858D9B"), "plant": Color("4d6381"),
	"school": Color("396da4"), "school-commons": Color("396da4"), "mansion": Color("774132")
}
# What the doors are made of (docs/materials.md). First the wooden ones with brass on them: King Toot's,
# Flanders, Milhouse and the mansion.
const MADE := {
	INK: "iron", CREAM: "brass",
	Color("ad3036"): "painted_wood/y", Color("832236"): "painted_wood/y",
	Color("824584"): "painted_wood/y", Color("b53f35"): "painted_wood/y",
	Color("774132"): "mahogany/y"
}
# The tall panes: the school's painted doors, and the metal sliders of the Kwik-E-Mart and the plant.
const MADE_GLAZED := {
	INK: "iron", CREAM: "painted_metal", METAL: "steel",
	Color("396da4"): "painted_wood/y", Color("858d9b"): "painted_metal", Color("4d6381"): "painted_metal"
}
# The dark line round a leaf is a rubber seal on the glazed doors and a wooden bead on the mansion's.
const MADE_SEAL := {INK: "rubber"}
const MADE_BEAD := {INK: "mahogany"}
# Round the fanlight the cream is a painted moulding, not brass.
const MADE_FANLIGHT := {INK: "painted_wood", CREAM: "painted_wood", Color("824584"): "painted_wood/y"}
const MADE_CHURCH := {
	Color("965043"): "oak/y", Color("582d3c"): "oak/y", Color("cd805f"): "oak/y", Color("9a4f38"): "oak/y",
	Color("bb7741"): "brass", Color("db9249"): "brass", Color("ffd56d"): "brass",
	Color("683444"): "iron", INK: "iron"
}

# The bead that holds a pane, for Front.surround(): out from the opening, and height above the glass.
const GLAZING := [Vector2(.018, .038), Vector2(.0175, .043), Vector2(.013, .0475), Vector2(.006, .0475), Vector2(.001, .043),
		Vector2(0, .037), Vector2(0, .014), Vector2(-.008, .010), Vector2(-.008, 0)]

var motion := {}
var opened := {}
const Windows = preload("res://town/lights/windows.gd")
const Nave := preload("res://town/opening/nave.gd")
var _glass: ShaderMaterial


func setup(app: Node, lots: Array) -> void:
	_glass = app.shells.lights.glazing
	for lot: Dictionary in lots:
		if not LEAVES.has(lot.id):
			continue
		var root := Node3D.new()
		root.name = lot.id
		add_child(root)
		root.position = lot.entry
		var sliding: bool = lot.id == "kwik" or lot.id == "plant"
		if lot.id == "row-03":
			for side: int in [-1,1]:
				_church_leaf(root,side,app.shells.paint)
			_pews(root, app.player)
			var nave := Nave.new()
			nave.name = "Nave"
			root.add_child(nave)
			nave.setup(app)
		elif lot.id == "king-toots":
			_music_leaf(root, app.shells.paint)
		elif lot.id == "milhouse" or lot.id == "flanders":
			_residential(root, lot.id, app.shells.paint)
		else:
			for side: int in [-1,1]:
				_leaf(root, side, lot.id, sliding, app.shells.paint)
		var near := Area3D.new()
		near.collision_layer = 0
		near.collision_mask = Entrance.EYE
		var shape := CollisionShape3D.new()
		var volume := BoxShape3D.new()
		volume.size = Vector3(4,3.45,6.08)
		shape.position = Vector3(0,1.45,.27)
		shape.shape = volume
		near.add_child(shape)
		near.area_entered.connect(_swing.bind(root,sliding,true))
		near.area_exited.connect(_swing.bind(root,sliding,false))
		root.add_child(near)
		opened[root.name] = false


func _music_leaf(root: Node3D, paint: Material) -> void:
	var leaf := Node3D.new()
	root.add_child(leaf)
	# Hinge against the right return so the open leaf clears the display aisle.
	leaf.position = Vector3(.88,0,-.399)
	var b := Solids.new()
	b.made = MADE
	b.frame.origin.x = -1.76
	var tint: Color = LEAVES["king-toots"]
	var half := Solids.new()
	half.made = MADE
	var pane := Rect2(-.706, .668, 1.412, 1.416)
	var panel := Rect2(-.745, .135, 1.49, .42)
	_boards(half, Rect2(-.88, .02, 1.76, 2.266), .042, tint, [pane, panel])
	Front.surround(half, Vector3(0, pane.get_center().y, .003), pane.size, GLAZING, tint)
	Front.plate(half, Vector3(0, .345, .042), panel.size, [Color("832236"), Vector3.ZERO, Vector3(.003, .008, .003),
			Vector3(.010, .013, .006), Vector3(.020, .014, .008), Vector3(.030, .010, .010), Vector3(.036, .002, .010),
			Vector3(.042, -.006, .010), tint, Vector3(.048, -.008, .010), Vector3(.056, -.008, .010), Vector3(.085, .004, .010),
			Vector3(.093, .006, .008)], 2)
	var knob := _knob()
	for turn: float in [0.0, PI]:
		var way := Basis(Vector3.UP, turn)
		half.stamp(b, Transform3D(way, Vector3(.88, 0, 0)))
		knob.stamp(b, Transform3D(way, Vector3(.088, 1.042, 0) + way * Vector3.BACK * .042))
	_hinges(b, 1.764, [.3, 1.15, 2.0], -.049)
	for side: int in [-1, 1]:
		b.rod(Vector3(.88 + side * .263, 1.768, 0), Vector3(.88 + side * .263, 2.09, 0), .0055, INK, 10)
		b.hoop(Vector3(.88 + side * .263, 1.788, 0), Vector3.RIGHT, .010, .0035, INK, 16, 8)
	# The board that hangs from them is there to be read, so it stays plain.
	b.made = {}
	b.edge = .006
	b.box(Vector3(.88,1.652,0),Vector3(.677,.257,.041),INK)
	b.lettering("OPEN",Vector3(.88,1.652,.024),.55,.16,CREAM)
	b.frame = Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)
	b.lettering("THANK YOU",Vector3(.88,1.652,.024),.59,.14,CREAM)
	b.bake(leaf,"Shop door",paint,96)
	var glass := Batch.new()
	glass.panel(-.88,1.376,0,1.412,1.416,Windows.CLEAR)
	glass.bake(leaf,"Glass",_glass,64)


func _leaf(root: Node3D, side: int, kind: String, sliding: bool, paint: Material) -> void:
	var leaf := Node3D.new()
	root.add_child(leaf)
	leaf.position = Vector3(side*.984,0,.279 if sliding else .152)
	var x := -side * .49
	var b := Solids.new()
	var tint: Color = LEAVES[kind]
	var wood := kind == "mansion"
	var brass := CREAM if wood else METAL
	var made := MADE if wood else MADE_GLAZED
	var bead := MADE_BEAD if wood else MADE_SEAL
	var sill := 1.19 if wood else .21
	var top := 2.119
	var h := top - sill
	# One side of the leaf, from the glass outwards. The other side is the same drawing.
	var half := Solids.new()
	half.made = made
	var panes := [Rect2(-.374, sill, .748, h)] if wood else [Rect2(-.374, sill, .748, .8415 - sill), Rect2(-.374, .9305, .748, top - .9305)]
	var panel := Rect2(-.369, .2605, .738, .775)
	_boards(half, Rect2(-.488, .021, .976, 2.2705), .039, tint, panes + ([panel] if wood else []))
	for pane: Rect2 in panes:
		Front.surround(half, Vector3(0, pane.get_center().y, 0), pane.size, GLAZING, tint)
	Front.plate(half, Vector3(0, .117, .039), Vector2(.895, .121), [brass.darkened(.26), Vector3(0, 0, .010),
			Vector3(0, .005, .010), Vector3(.002, .008, .009), Vector3(.006, .009, .006)], 4)
	for i in 6:
		Front.screw(half, Vector3((i % 3 - 1) * .420, .117 + (i / 3 - .5) * .080, .048), .0055, brass)
	if wood:
		half.made = bead
		Front.plate(half, Vector3(0, .648, .039), panel.size, [INK, Vector3.ZERO, Vector3(.002, .007, .003), Vector3(.007, .0105, .005),
				Vector3(.013, .009, .006), Vector3(.019, .001, .008)], 2, false)
		half.made = made
		Front.plate(half, Vector3(0, .648, .039), panel.size, [tint.lightened(.08), Vector3(.019, .001, .008), Vector3(.024, -.008, .008),
				Vector3(.034, -.008, .008), Vector3(.080, .004, .008), Vector3(.088, .006, .006)], 2)
		half.edge = .007
		for j: int in [1, 2]:
			half.box(Vector3(0, sill + h * j / 3, .0235), Vector3(.77, .033, .031), tint)
		half.box(Vector3(0, sill + h * .5, .0226), Vector3(.033, h, .032), tint)
	else:
		# The push bar lies on the rail between the two panes and ends short of the pull.
		Front.plate(half, Vector3(0, .886, .039), Vector2(.716, .050), [tint, Vector3(0, 0, .006), Vector3(0, .016, .006),
				Vector3(.002, .020, .006), Vector3(.007, .022, .005)])
		Front.plate(half, Vector3(0, .886, .060), Vector2(.704, .024), [CREAM, Vector3(0, 0, .012), Vector3(0, .005, .012),
				Vector3(.002, .010, .010), Vector3(.006, .014, .006), Vector3(.010, .015, .002)], 4)
	var pull := Solids.new()
	pull.made = made
	Front.plate(pull, Vector3(0, 0, .036), Vector2(.094, .374), [INK, Vector3(0, 0, .018), Vector3(0, .009, .018),
			Vector3(.002, .013, .017), Vector3(.006, .015, .014)], 4)
	for end: int in [-1, 1]:
		Front.screw(pull, Vector3(0, end * .170, .051), .006, brass)
	_pull(pull, Vector3(0, 0, .051), .138, .077, .0165, brass, brass)
	for turn: float in [0.0, PI]:
		var way := Basis(Vector3.UP, turn)
		half.stamp(b, Transform3D(way, Vector3(x, 0, 0)))
		pull.stamp(b, Transform3D(way, Vector3(x - side * .411, 1.016, 0)))
	b.made = made
	if not sliding:
		_hinges(b, side * .002, [.3, 1.15, 2.0], -.046)
	b.made = bead
	b.edge = .003
	for post: int in [-1, 1]:
		# The strip also closes the gap beside the leaf, or the hall would show there.
		var more := .003 if post != side else 0.0 if sliding else .014
		b.box(Vector3(x + post * (.483 + more / 2), 1.148, 0), Vector3(.014 + more, 2.26, .088), INK)
	b.bake(leaf,"Joinery",paint,96)
	var glass := Batch.new()
	glass.panel(x, sill + h * .5, 0, .755, h, Windows.CLEAR)
	glass.bake(leaf,"Glass",_glass,64)


# One side of a leaf: its soft edge from the middle of its thickness out, and its face round the openings.
func _boards(b: Solids, face: Rect2, thick: float, tint: Color, openings: Array) -> void:
	var at := face.get_center()
	Front.plate(b, Vector3(at.x, at.y, 0), face.size, [tint, Vector3(0, 0, .004), Vector3(0, thick - .004, .004),
			Vector3(.004, thick, .002)], 2, false)
	b.pierced(at.x, at.y, thick, face.size.x - .008, face.size.y - .008, tint, openings)


# The knuckles a leaf turns on. They sit on the inside, where it swings to.
func _hinges(b: Solids, x: float, heights: Array, z: float) -> void:
	for y: float in heights:
		b.turn(Vector3(x, y - .05, z), Vector3.UP, [INK, Vector2.ZERO, Vector2(.0075, 0), Vector2(.0095, .003),
				Vector2(.0095, .097), Vector2(.0075, .1), Vector2(0, .1)], 12)


# A pull bent from one bar. Each end stands on a rosette.
func _pull(b: Solids, at: Vector3, half: float, reach: float, r: float, foot: Color, grip: Color) -> void:
	var up := Vector3.UP * half
	var out := Vector3.BACK * reach
	b.pipe(Solids.bend([at - up, at - up + out, at + up + out, at + up], r * 2.2, .262), r, r, grip, 16)
	for end: int in [-1, 1]:
		b.turn(at + up * end, Vector3.BACK, [foot, Vector2(r * 1.9, 0), Vector2(r * 1.9, .004), Vector2(r * 1.7, .008),
				Vector2(r * 1.35, .011), Vector2(r * 1.2, .016), Vector2(r * .95, .017)], 20)


func _swing(_sensor: Area3D, root: Node3D, sliding: bool, opening: bool) -> void:
	var old := motion.get(root.name) as Tween
	if old and old.is_valid():
		old.kill()
	opened[root.name] = opening
	var at := root.global_position + Vector3.UP
	# Standing on the edge of the sensor does not ring the bell again.
	if sliding and opening and absf(root.get_child(0).position.x) < 1.2:
		Sounds.play("shop_door_open", at + Vector3.UP, -9.0)
		if root.name == &"kwik":
			Sounds.play("shop_bell", at + Vector3(0, 1.3, -.5), -16.0)
	var pair := create_tween()
	motion[root.name] = pair
	if not opening:
		pair.tween_interval(.49)
		if sliding:
			pair.tween_callback(Sounds.play.bind("shop_door_close", at + Vector3.UP, -9.0))
	elif not sliding:
		Sounds.play("door_unlatch",at,-11.0)
	var time := .42 if opening else .74
	if sliding:
		time = .62 if opening else .8  # as long as the recorded motor runs
	var single := root.name in [&"milhouse", &"flanders", &"king-toots"]
	for i in (1 if single else 2):
		var sign_x := -1 if i == 0 and root.name != &"king-toots" else 1
		var target := sign_x * (-1.57 if opening else 0.0)
		if sliding:
			target = sign_x * (1.971 if opening else .984)
		if i == 1:
			pair.parallel()
		pair.tween_property(root.get_child(i), "position:x" if sliding else "rotation:y",
				target, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not opening and not sliding:
		pair.tween_callback(_close.bind(root.global_position))


func _close(at: Vector3) -> void:
	Sounds.play("door_latch",at + Vector3.UP,-11.0)


# Both leaf styles pivot inward from the left jamb. Keep the proximity
# trigger and tween shared with the other entrances.
func _residential(root: Node3D, kind: String, paint: Material) -> void:
	var half: float = Grammar.DOOR_HALF
	var tall: float = Grammar.DOOR_TALL
	var leaf := Node3D.new()
	leaf.position = Vector3(-half + 0.016, 0, 0.062)
	root.add_child(leaf)
	var x := half - 0.016
	var tint: Color = LEAVES[kind]
	var b := Solids.new()
	# One side of the leaf, from the middle of its thickness outwards. The other side is the same drawing.
	var side := Solids.new()
	side.made = MADE
	var openings := []
	if kind == "flanders":
		var glass := Batch.new()
		openings.append(_fanlight(side, b, glass, x, tall - 0.024, tint))
		glass.bake(leaf, "Fanlight", _glass, 85)
		for i: int in [-1, 1]:
			openings.append(Rect2(i * 0.1865 - 0.1485, 0.239, 0.297, 1.194))
	else:
		for i in 3:
			openings.append(Rect2(-0.31, 0.25 + i * 0.58, 0.62, 0.42))
	_boards(side, Rect2(-x, 0.02, 2 * x, tall - 0.04), 0.036, tint, openings)
	for i in range(1 if kind == "flanders" else 0, openings.size()):
		var at: Vector2 = openings[i].get_center()
		Front.plate(side, Vector3(at.x, at.y, 0.036), openings[i].size, [tint.darkened(0.24), Vector3.ZERO,
				Vector3(.002, .007, .002), Vector3(.007, .0105, .004), Vector3(.013, .010, .006), Vector3(.018, .006, .008),
				Vector3(.022, -.002, .008), Vector3(.026, -.010, .008), tint.lightened(0.06), Vector3(.030, -.0125, .008),
				Vector3(.036, -.0125, .008), Vector3(.066, -.003, .008), Vector3(.074, -.001, .006)], 2)
	b.made = MADE
	var knob := _knob()
	for turn: float in [0.0, PI]:
		var way := Basis(Vector3.UP, turn)
		side.stamp(b, Transform3D(way, Vector3(x, 0, 0)))
		knob.stamp(b, Transform3D(way, Vector3(2 * x - 0.102, 1.062, 0) + way * Vector3.BACK * 0.036))
	_hinges(b, -0.004, [0.28, 1.05, 1.82], -0.043)
	# A board at the foot throws the rain clear of the sill.
	Front.moulding(b, [Vector3(0.012, .066, 0.036), Vector3(2 * x - 0.012, .066, 0.036)], [Vector2(0, -.030),
			Vector2(0, .036), Vector2(.005, .035), Vector2(.021, -.002), Vector2(.0245, -.009), Vector2(.0245, -.017),
			Vector2(.021, -.0215), Vector2(.013, -.0225), Vector2(.010, -.030)], tint, .003)
	# Rubber closes the gap at the jambs, or the hall would show beside the leaf.
	b.made = MADE_SEAL
	for edge: float in [-0.0068, 2 * x + 0.0068]:
		b.box(Vector3(edge, tall / 2, 0), Vector3(0.0176, tall - 0.04, 0.03), INK)
	b.box(Vector3(x, tall - 0.0108, 0), Vector3(2 * x + 0.031, 0.0206, 0.03), INK)
	b.bake(leaf, "Wood and brass", paint, 96)
	# Match the wall round the door in neighbors.gd. Nothing solid travels with
	# the leaf, so the sensor can open it around an arriving player.
	var frame := StaticBody3D.new()
	frame.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	frame.collision_mask = 0
	root.add_child(frame)
	for wall: Rect2 in [Rect2(-1, 0, 1 - half, 2.3), Rect2(half, 0, 1 - half, 2.3),
			Rect2(-half, tall, 2 * half, 2.3 - tall)]:
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(wall.size.x, wall.size.y, Grammar.FACE)
		collider.shape = shape
		collider.position = Vector3(wall.get_center().x, wall.get_center().y, Grammar.FACE / 2)
		frame.add_child(collider)


# A half-round window with five panes. One cream moulding runs all the way round it, on each side of the leaf.
# Answers the opening it needs in the boards.
func _fanlight(side: Solids, b: Solids, glass: Batch, x: float, top: float, tint: Color) -> Rect2:
	const R := 0.34
	const Y := 1.62
	const STEPS := 28
	var way := func(i: float) -> Vector3: return Vector3.RIGHT.rotated(Vector3.BACK, PI * i / STEPS)
	side.made = MADE_FANLIGHT
	var middle := Vector3(0, Y, 0.036)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for p: Vector2 in [Vector2(.034, 0), Vector2(.034, .007), Vector2(.030, .012), Vector2(.022, .014), Vector2(.014, .011),
			Vector2(.008, .013), Vector2(.001, .012), Vector2(-.003, .007), Vector2(-.003, -.004), Vector2(-.003, -.036)]:
		var ring := PackedVector3Array()
		for i in STEPS + 1:
			ring.push_back(middle + way.call(i) * (R + p.x) + Vector3.BACK * p.y)
		for end: int in [-1, 1]:
			var corner := middle + Vector3(end * (R + p.x), -maxf(p.x, 0), p.y)
			ring.append_array([corner, corner])
		rings.push_back(ring)
		tints.push_back(INK if p.y < -.01 else CREAM)
	side.skin(rings, tints)
	var wide := R + 0.02
	for i in STEPS:
		var hub := Vector3(x, Y, 0)
		glass.face(hub, hub + way.call(i) * R, hub + way.call(i + 1) * R, Windows.CLEAR)
		var right: Vector3 = middle + way.call(i) * wide
		var left: Vector3 = middle + way.call(i + 1) * wide
		side.face(left, right, Vector3(right.x, top, right.z), tint, Vector3(left.x, top, left.z))
	side.made = MADE
	b.made = MADE_FANLIGHT
	var arc := PackedVector3Array()
	for i in 15:
		arc.push_back(Vector3(x, Y, 0) + way.call(i * 2) * .10)
	b.sweep(arc, [CREAM, Vector2(.009, 0), Vector2(.009, Solids.length(arc))], 8)
	for i in range(1, 5):
		var bar: Vector3 = way.call(i * STEPS / 5.0)
		b.strut(Vector3(x, Y, 0) + bar * .10, Vector3(x, Y, 0) + bar * R, .009, CREAM, 8)
	return Rect2(-wide, Y - 0.02, 2 * wide, top - Y + 0.02)


# A turned knob on an iron plate, with the keyhole under it. It looks towards +Z.
func _knob() -> Solids:
	var b := Solids.new()
	b.made = MADE
	Front.plate(b, Vector3(0, -.022, 0), Vector2(.080, .172), [INK, Vector3(0, 0, .024), Vector3(0, .003, .024),
			Vector3(.002, .006, .022), Vector3(.007, .008, .018), Vector3(.012, .0085, .014)], 5)
	for y: float in [-.095, .051]:
		Front.screw(b, Vector3(0, y, .0085), .0052, CREAM)
	var shine := CREAM.darkened(0.21)
	b.turn(Vector3(0, 0, .0085), Vector3.BACK, [shine, Vector2(.028, 0), Vector2(.028, .003), Vector2(.0255, .0065),
			Vector2(.018, .009), Vector2(.0135, .013), Vector2(.0118, .021), Vector2(.0125, .031), Vector2(.0175, .039), CREAM,
			Vector2(.029, .046), Vector2(.040, .0545), Vector2(.0465, .064), Vector2(.049, .075), Vector2(.0475, .086),
			Vector2(.042, .096), Vector2(.0325, .1045), Vector2(.021, .110), Vector2(.010, .1128), Vector2(0, .1136)], 28)
	b.turn(Vector3(0, -.066, .0085), Vector3.BACK, [CREAM, Vector2(.0135, 0), Vector2(.0135, .0015), Vector2(.0115, .003),
			Vector2(0, .003)], 20)
	b.turn(Vector3(0, -.063, .0115), Vector3.BACK, [INK, Vector2(.0042, .0004), Vector2(0, .0004)], 12)
	b.panel(0, -.0695, .0119, .0036, .010, INK)
	return b


# The cushion is low enough that a standing player in the aisle cannot
# always reach it. The top of the armrest offers a second grip on each end.
class Pew extends Holdable:
	const TOP := AABB(Vector3(-1.97,-.04,-.23),Vector3(3.94,.16,.46))
	const ARM := AABB(Vector3(1.969,.32,-.42),Vector3(.19,.1,.87))

	func _reach_box() -> AABB:
		return AABB(Vector3(-ARM.end.x, TOP.position.y, ARM.position.z),
				Vector3(ARM.end.x * 2., ARM.end.y - TOP.position.y, ARM.size.z))

	func reach(point: Vector3) -> float:
		var p := part.to_local(point)
		p.x = absf(p.x)
		return minf(p.distance_to(p.clamp(TOP.position, TOP.end)), p.distance_to(p.clamp(ARM.position, ARM.end)))


func _pews(root: Node3D, player: Player) -> void:
	var seats := Node3D.new()
	seats.name = "Pews"
	root.add_child(seats)
	seats.process_mode = PROCESS_MODE_DISABLED
	var near := Area3D.new()
	near.collision_layer = 0
	near.collision_mask = Entrance.EYE
	var shape := CollisionShape3D.new()
	var volume := BoxShape3D.new()
	volume.size = Vector3(14., 4., 12.)
	shape.position = Vector3(0, 1.45, -6.)
	shape.shape = volume
	near.add_child(shape)
	near.area_entered.connect(func(_eye: Area3D): seats.process_mode = PROCESS_MODE_INHERIT)
	near.area_exited.connect(func(_eye: Area3D): seats.process_mode = PROCESS_MODE_DISABLED)
	root.add_child(near)
	for side: int in [-1,1]:
		for i in 7:
			var seat := Node3D.new()
			seat.position = Vector3(side*3.336,.627,-2.267-i*1.264)
			seats.add_child(seat)
			var grip := Pew.new()
			grip.priority = -1
			grip.within = .06
			grip.locks_hand = false
			seat.add_child(grip)
			grip.taken.connect(func(hand: XRController3D):
				var x := clampf(seat.to_local(hand.global_position).x, -1.69, 1.69)
				# Stand in the aisle on the side you sat on. No head or
				# controller should land inside the next row's book rack.
				var aisle := root.to_global(Vector3(side*.67,.077,seat.position.z))
				player.sit(seat.to_global(Vector3(x,.705,0)), 0., aisle))


func _church_leaf(root: Node3D, side: int, paint: Material) -> void:
	var leaf := Node3D.new()
	root.add_child(leaf)
	leaf.position = Vector3(side*1.294,0,.134)
	var b := Solids.new()
	var x := -.642*side
	var half := Solids.new()
	half.made = MADE_CHURCH
	_boards(half, Rect2(-.642, .103, 1.284, 3.434), .046, LEAVES["row-03"], [])
	for y: float in [1.117, 2.675]:
		Front.surround(half, Vector3(0, y, .046), Vector2(.914, 1.128), [Vector2(.0695, 0), Vector2(.0675, .008), Vector2(.061, .014),
				Vector2(.050, .016), Vector2(.045, .021), Vector2(.036, .026), Vector2(.025, .0265), Vector2(.012, .022),
				Vector2(0, .021)], Color("582d3c"))
		half.panel(0, y, .080, .910, 1.124, Color("9a4f38"))
		# Six boards side by side. Their planed edges leave a dark groove at each joint.
		half.edge = .007
		var seams := [-.457, -.366, -.183, 0.0, .183, .366, .457]
		for j in 6:
			half.box(Vector3((seams[j] + seams[j + 1]) / 2, y, .073), Vector3(seams[j + 1] - seams[j] - .009, 1.128, .053), Color("cd805f"))
		half.edge = 0.0
	Front.plate(half, Vector3(0, .255, .046), Vector2(1.14, .216), [Color("bb7741"), Vector3(0, 0, .014), Vector3(0, .008, .014),
			Vector3(.003, .012, .012), Vector3(.008, .0135, .008)], 4)
	for i in 10:
		Front.nail(half, Vector3((i % 5 - 2) * .268, .255 + (i / 5 - .5) * .166, .059), .008, Color("db9249"))
	var pull := Solids.new()
	pull.made = MADE_CHURCH
	Front.plate(pull, Vector3(0, 0, .046), Vector2(.162, .647), [Color("683444"), Vector3(0, 0, .034), Vector3(0, .060, .034),
			Vector3(.003, .066, .032), Vector3(.009, .070, .028), Vector3(.016, .071, .022)], 6)
	for i in 4:
		Front.nail(pull, Vector3((i % 2 - .5) * .100, (i / 2 - .5) * .580, .117), .009, Color("db9249"))
	_pull(pull, Vector3(0, 0, .117), .220, .088, .022, Color("db9249"), Color("ffd56d"))
	# An iron strap with its barrel at the jamb.
	var strap := Solids.new()
	strap.made = MADE_CHURCH
	Front.plate(strap, Vector3(0, 0, .046), Vector2(.186, .086), [INK, Vector3(0, 0, .020), Vector3(0, .030, .020),
			Vector3(.003, .036, .018), Vector3(.009, .039, .013)], 5)
	for i in 3:
		Front.nail(strap, Vector3((i - 1) * .054, 0, .085), .011, INK)
	for turn: float in [0.0, PI]:
		var way := Basis(Vector3.UP, turn)
		half.stamp(b, Transform3D(way, Vector3(x, 0, 0)))
		pull.stamp(b, Transform3D(way, Vector3(-side * 1.115, 1.411, 0)))
		for h: float in [.439, 1.946, 3.306]:
			strap.stamp(b, Transform3D(way, Vector3(-side * .094, h, 0)))
	b.made = MADE_CHURCH
	for h: float in [.439, 1.946, 3.306]:
		b.turn(Vector3(0, h - .062, -.062), Vector3.UP, [INK, Vector2.ZERO, Vector2(.013, 0), Vector2(.017, .004), Vector2(.017, .120),
				Vector2(.013, .124), Vector2(0, .124)], 16)
	b.bake(leaf,"Oak panels",paint,0)
