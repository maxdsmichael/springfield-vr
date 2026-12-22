# Exterior door leaves share one proximity sensor on the camera. The room
# owns collision at the jambs. Leaves never push a tracked player or trap
# someone who arrived mid-animation via a comfort jump.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const Grammar := preload("res://town/exteriors/grammar.gd")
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

var motion := {}
var opened := {}
const Windows = preload("res://town/lights/windows.gd")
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
	var b := Batch.new()
	b.frame.origin.x = -1.76
	var tint: Color = LEAVES["king-toots"]
	b.box(Vector3(.88,.344,0),Vector3(1.76,.648,.084),tint)
	b.box(Vector3(.88,2.185,0),Vector3(1.76,.202,.084),tint)
	for side in [-1,1]:
		b.box(Vector3(.88+side*.793,1.376,0),Vector3(.174,1.416,.084),tint)
		b.box(Vector3(.88,.345,side*.053),Vector3(1.49,.42,.026),Color("832236"))
		b.box(Vector3(.88,.345,side*.072),Vector3(1.39,.336,.018),tint)
		b.box(Vector3(.088,1.042,side*.085),Vector3(.102,.141,.114),INK)
		b.box(Vector3(.088,1.042,side*.162),Vector3(.116,.097,.067),CREAM)
	for side in [-1,1]:
		b.box(Vector3(.88+side*.263,1.929,0),Vector3(.012,.323,.015),INK)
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
	var b := Batch.new()
	var tint: Color = LEAVES[kind]
	var wood := kind in ["mansion","flanders","milhouse"]
	var brass := CREAM if wood else METAL
	var sill := 1.19 if wood else .21
	var top := 2.119
	var h := top - sill
	b.box(Vector3(x,sill*.5+.009,0),Vector3(.976,sill-.024,.078),tint)
	b.box(Vector3(x,2.205,0),Vector3(.976,.173,.078),tint)
	for post in [-1,1]:
		b.box(Vector3(x+.431*post,sill+h*.5,0),Vector3(.114,h,.078),tint)
		b.box(Vector3(x+.483*post,1.148,0),Vector3(.014,2.26,.088),INK)
	for facing: int in [-1,1]:
		var front := facing * .048
		b.box(Vector3(x,.117,front),Vector3(.895,.121,.018),brass.darkened(.26))
		if wood:
			b.box(Vector3(x,.648,front),Vector3(.738,.775,.021),INK)
			b.box(Vector3(x,.648,front*1.25),Vector3(.704,.741,.024),tint.lightened(.08))
			for j in [1,2]:
				b.box(Vector3(x,sill+h*j/3,front*.49),Vector3(.77,.033,.031),tint)
			b.box(Vector3(x,sill+h*.5,front*.47),Vector3(.033,h,.032),tint)
		var handle := x - side*.411
		b.box(Vector3(handle,1.016,front*1.13),Vector3(.094,.374,.024),INK)
		for y in [.878,1.154]:
			b.box(Vector3(handle,y,.087*facing),Vector3(.043,.05,.081),brass)
		b.box(Vector3(handle,1.016,.128*facing),Vector3(.046,.321,.046),brass)
		if not wood:
			b.box(Vector3(x,.886,front),Vector3(.777,.089,.024),tint)
			b.box(Vector3(x,.886,.067*facing),Vector3(.777,.024,.016),CREAM)
	b.bake(leaf,"Joinery",paint,96)
	var glass := Batch.new()
	glass.panel(x, sill + h * .5, 0, .755, h, Windows.CLEAR)
	glass.bake(leaf,"Glass",_glass,64)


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
			Sounds.play("shop_bell", at + Vector3(0, 1.3, -.5), -6.0)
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
	var b := Batch.new()
	var x := half - 0.016
	var tint: Color = LEAVES[kind]
	if kind == "flanders":
		var glass := Batch.new()
		_fanlight(b, glass, x, tall - 0.02, tint)
		glass.bake(leaf, "Fanlight", _glass, 85)
	else:
		b.box(Vector3(x, tall / 2, 0), Vector3(x * 2, tall - 0.04, 0.072), tint)
	for face: int in [-1, 1]:
		var z := 0.041 * face
		if kind == "flanders":
			for side: int in [-1, 1]:
				var px := x + side * x * 0.43
				b.box(Vector3(px, 0.836, z), Vector3(0.34, 1.194, 0.019), tint.darkened(0.24))
				b.box(Vector3(px, 0.836, z * 1.35), Vector3(0.29, 1.144, 0.017), tint.lightened(0.06))
		else:
			for i in 3:
				var y := 0.46 + i * 0.58
				b.box(Vector3(x, y, z), Vector3(0.62, 0.42, 0.019), tint.darkened(0.24))
				b.box(Vector3(x, y, z * 1.35), Vector3(0.57, 0.37, 0.017), tint.lightened(0.08))
		var knob := Vector3(2 * x - 0.102, 1.062, z * 1.31)
		b.box(knob, Vector3(0.082, 0.172, 0.038), INK)
		for j in 12:
			var a := Vector3.RIGHT.rotated(Vector3.BACK, face * TAU * j / 12)
			var d := Vector3.RIGHT.rotated(Vector3.BACK, face * TAU * (j + 1) / 12)
			var inner := knob + Vector3.BACK * face * 0.009
			var outer := knob + Vector3.BACK * face * 0.083
			b.face(inner + a * 0.028, inner + d * 0.028, outer + d * 0.049,
					CREAM.darkened(0.21), outer + a * 0.049)
			b.face(outer + Vector3.BACK * face * 0.021, outer + a * 0.049, outer + d * 0.049, CREAM)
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


func _fanlight(b: Batch, glass: Batch, x: float, top: float, tint: Color) -> void:
	const R := 0.34
	const Y := 1.62
	b.box(Vector3(x, (Y + 0.02) / 2, 0), Vector3(x * 2, Y - 0.02, 0.072), tint)
	for side: int in [-1, 1]:
		b.box(Vector3(x + side * (x + R) * 0.5, (Y + top) / 2, 0),
				Vector3(x - R, top - Y, 0.072), tint)
	var center := Vector3(x, Y, 0)
	for i in 24:
		var a := Vector3.RIGHT.rotated(Vector3.BACK, PI * i / 24)
		var d := Vector3.RIGHT.rotated(Vector3.BACK, PI * (i + 1) / 24)
		glass.face(center, center + a * R, center + d * R, Windows.CLEAR)
		for side: int in [-1, 1]:
			var c := center + Vector3.BACK * 0.036 * side
			var left := c + (d if side == 1 else a) * R
			var right := c + (a if side == 1 else d) * R
			b.face(left, right, Vector3(right.x, top, right.z), tint,
					Vector3(left.x, top, left.z))
			var ahead := Vector3.BACK * 0.011 * side
			b.face(left + ahead, right + ahead, c + (right - c) * 1.104 + ahead,
					CREAM, c + (left - c) * 1.104 + ahead)
		b.face(center + a * R + Vector3.BACK * 0.036, center + d * R + Vector3.BACK * 0.036,
				center + d * R - Vector3.BACK * 0.036, INK, center + a * R - Vector3.BACK * 0.036)
	b.box(center, Vector3(2 * R + 0.09, 0.045, 0.096), CREAM)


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
	var b := Batch.new()
	var x := -.642*side
	b.box(Vector3(x,1.82,0),Vector3(1.284,3.434,.092),LEAVES["row-03"])
	for facing: int in [-1,1]:
		for y: float in [1.117,2.675]:
			b.box(Vector3(x,y,facing*.052),Vector3(1.047,1.273,.041),Color("582d3c"))
			b.box(Vector3(x,y,facing*.083),Vector3(.914,1.128,.033),Color("cd805f"))
			for j in 5:
				b.box(Vector3(x+(j-2)*.183,y,facing*.102),Vector3(.017,1.12,.014),Color("9a4f38"))
		b.box(Vector3(x,.255,facing*.052),Vector3(1.14,.216,.017),Color("bb7741"))
		b.box(Vector3(-side*1.115,1.413,.106*facing),Vector3(.162,.647,.036),Color("683444"))
		for h: float in [1.19, 1.63]:
			b.box(Vector3(-side*1.115,h,.152*facing),Vector3(.077,.074,.109),Color("db9249"))
		b.box(Vector3(-side*1.115,1.41,.205*facing),Vector3(.054,.488,.057),Color("ffd56d"))
		for h: float in [.439,1.946,3.306]:
			b.box(Vector3(-side*.094,h,.087*facing),Vector3(.186,.086,.039),INK)
	b.bake(leaf,"Oak panels",paint,0)
