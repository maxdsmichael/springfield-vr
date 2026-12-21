# Exterior door leaves share one proximity sensor on the camera. The room
# owns collision at the jambs. Leaves never push a tracked player or trap
# someone who arrived mid-animation via a comfort jump.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const Entrance := preload("res://town/fronts/swing.gd")
const INK := Color("292038")
const CREAM := Color("ffdb8a")
const METAL := Color("a3b3c7")
const LEAVES := {
	"flanders": Color("954958"), "milhouse": Color("884873"),
	"kwik": Color("344259"), "plant": Color("4d6381"),
	"school": Color("327b81"), "mansion": Color("774132")
}

var motion := {}
var opened := {}
var _glass := StandardMaterial3D.new()


func setup(app: Node, lots: Array) -> void:
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass.albedo_color = Color(.24,.59,.69,.33)
	_glass.roughness = .16
	for lot: Dictionary in lots:
		if not LEAVES.has(lot.id):
			continue
		var root := Node3D.new()
		root.name = lot.id
		add_child(root)
		root.position = lot.entry
		var sliding: bool = lot.id == "kwik" or lot.id == "plant"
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
		b.box(Vector3(x+.481*post,1.148,0),Vector3(.014,2.26,.088),INK)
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
		b.box(Vector3(handle,1.016,front),Vector3(.094,.374,.024),INK)
		for y in [.878,1.154]:
			b.box(Vector3(handle,y,.087*facing),Vector3(.043,.05,.081),brass)
		b.box(Vector3(handle,1.016,.128*facing),Vector3(.046,.321,.046),brass)
		if not wood:
			b.box(Vector3(x,.886,front),Vector3(.777,.089,.024),tint)
			b.box(Vector3(x,.886,.067*facing),Vector3(.777,.024,.016),CREAM)
	b.bake(leaf,"Joinery",paint,96)
	var glass := Batch.new()
	glass.box(Vector3(x,sill+h*.5,0),Vector3(.755,h,.014),Color.WHITE)
	glass.bake(leaf,"Glass",_glass,64)


func _swing(_sensor: Area3D, root: Node3D, sliding: bool, opening: bool) -> void:
	var old := motion.get(root.name) as Tween
	if old and old.is_valid():
		old.kill()
	opened[root.name] = opening
	var pair := create_tween()
	motion[root.name] = pair
	if not opening:
		pair.tween_interval(.49)
	elif not sliding:
		Sounds.play("door_unlatch",root.global_position + Vector3.UP,-11.0)
	var time := .42 if opening else .74
	for i in 2:
		var sign_x := -1 if i == 0 else 1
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
