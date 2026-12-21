# The two readouts show the same amount, in cents. Only key presses
# and changes to the store's power supply update the LED segments.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const KEYS := ["7","8","9","4","5","6","1","2","3","clear","0","cash"]
const MASK := [63, 6, 91, 79, 102, 109, 125, 7, 127, 111]
const POS := [Vector2(0,1),Vector2(.56,.5),Vector2(.56,-.5),Vector2(0,-1),
		Vector2(-.56,-.5),Vector2(-.56,.5),Vector2.ZERO]
const INK := Color("271d2b")
const COIN := Color("c2c0b7")
const BRASS := Color("e3ad54")
var drawer: Slide
var cents := 0
var _new_sale := true
var _block: String
var _powered := true
var _display := MultiMeshInstance3D.new()
var _segments := MultiMesh.new()
var _keys: Array[PushButton] = []


func setup(app: Node, site: Dictionary, origin: Vector3, paint: Material) -> void:
	global_position = origin
	var register: Node = app.house.get_node("kwik/cash register")
	var tray := register.find_child("moving register drawer",true,false) as MeshInstance3D
	drawer = tray.find_children("*","Slide",false,false)[0] as Slide
	drawer.shut_sound = "till_shut"
	_money(tray, paint)
	for k: String in KEYS:
		var key := register.find_child("moving till key " + k,true,false) as MeshInstance3D
		var button := PushButton.on(key)
		# The rectangular caps are 44 mm apart along the short axis.
		# The default circumscribed targets overlap neighbouring rows.
		button.radius = .021
		_keys.append(button)
		button.pressed.connect(_pressed.bind(k))
		var bounds := key.mesh.get_aabb()
		var top := bounds.get_center() + Vector3.UP * (bounds.size.y / 2 + .0012)
		var cap := Batch.new()
		cap.frame = Transform3D(Basis(Vector3.FORWARD,Vector3.LEFT,Vector3.UP),top)
		cap.lettering(k.to_upper(), Vector3.ZERO, .058, .021, INK)
		cap.bake(key,"Legend",paint,15)
	_readouts(paint)
	_block = site.block
	app.grid.power_changed.connect(_power)
	_power(_block,app.grid.has_power(app.index.kwik))


func _money(tray: MeshInstance3D, paint: Material) -> void:
	# All notes and coin stacks ride in a single insert attached to the sliding mesh.
	var insert := Batch.new()
	insert.frame = tray.global_transform.affine_inverse() * global_transform
	insert.box(Vector3(9.233,.988,-2.056), Vector3(.295,.014,.302), INK)
	for i in 5:
		var z := -1.91 - i * .073
		insert.box(Vector3(9.243,1.01,z),Vector3(.273,.030,.005),Color("61403d"))
	insert.box(Vector3(9.293,1.007,-2.056),Vector3(.008,.028,.299),INK)
	for i in 4:
		var z := -1.9465 - i * .073
		var h: float = [.013, .009, .021, .015][i]
		insert.box(Vector3(9.214,.995+h/2,z),Vector3(.128,h,.059),Color("acbc8a"))
		insert.box(Vector3(9.214,.996+h,z),Vector3(.119,.002,.051),Color("55724d"))
		insert.box(Vector3(9.214,.998+h,z),Vector3(.045,.002,.034),Color("a9cb90"))
		insert.box(Vector3(9.169,1.001+h,z),Vector3(.066,.005,.007),BRASS)
		insert.box(Vector3(9.138,.996+h/2,z),Vector3(.006,.008+h,.007),BRASS)
		# Offset the two stacks in each change well.
		for n in 2:
			var at := Vector3(9.319+n*.034, .995, z + (n-.5)*.027)
			var height := Vector3.UP * (.006 + .003*((i+n*3)%6))
			for j in 10:
				var a := Vector3.RIGHT.rotated(Vector3.UP, j*TAU/10)*.016
				var b := Vector3.RIGHT.rotated(Vector3.UP, (j+1)*TAU/10)*.016
				insert.face(at + height,at + a + height,at + b + height,BRASS if i==0 else COIN)
				insert.face(at+a,at+b,at+b+height,Color("868190"),at+a+height)
	insert.box(Vector3(9.404,.984,-2.056),Vector3(.004,.03,.023),BRASS)
	insert.box(Vector3(9.407,.984,-2.056),Vector3(.002,.02,.004),INK)
	insert.bake(tray,"Change",paint,16)


func _readouts(paint: Material) -> void:
	var surround := Batch.new()
	surround.box(Vector3(9.127,1.204,-1.972),Vector3(.024,.004,.117),INK)
	surround.box(Vector3(9.128,1.226,-1.972),Vector3(.002,.043,.099),Color("fff6df"))
	for row in 4:
		var width := .041 + (row%3)*.012
		surround.box(Vector3(9.13,1.212+.009*row,-2+width/2),Vector3(.002,.002,width),INK)
	surround.box(Vector3(9.203,1.155,-2.056),Vector3(.004,.054,.286),Color("281f22"))
	surround.frame = Transform3D(Basis(Vector3.UP,PI/2), Vector3(9.206,1.155,-2.056))
	surround.lettering("KWIK-E-MART",Vector3.ZERO,.203,.027,BRASS)
	surround.frame = Transform3D.IDENTITY
	for x in [9.154,9.054]:
		surround.box(Vector3(x,1.284,-2.082),Vector3(.008,.059,.264),Color("162529"))
	surround.bake(self,"Readouts",paint,32)
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = Color("8fffc1")
	var bar := BoxMesh.new()
	bar.size = Vector3.ONE
	bar.material = light
	_segments.transform_format = MultiMesh.TRANSFORM_3D
	_segments.mesh = bar
	_segments.instance_count = 2*(7*5+1)
	_display.multimesh = _segments
	_display.name = "Total"
	_display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_display.visibility_range_end = 24
	add_child(_display)


func _show() -> void:
	var count := 0
	for dir in [-1,1]:
		var value := cents
		var face := Transform3D(Basis(Vector3.UP,dir*PI/2),Vector3(9.104+dir*.056,1.284,-2.082))
		for digit in 5:
			var mask: int = MASK[value % 10]
			var x := .087 - digit*.042 - (.009 if digit >= 2 else 0.0)
			for i in 7:
				if (mask & (1 << i)) == 0:
					continue
				var span := Vector3(.019,.0035,.002) if i in [0,3,6] else Vector3(.0035,.017,.002)
				var p: Vector2 = POS[i] * .021
				var local := Transform3D(Basis.from_scale(span),Vector3(x+p.x,p.y,0))
				_segments.set_instance_transform(count,face * local)
				count += 1
			value /= 10
			if digit >= 2 and value == 0:
				break
		var dot := Transform3D(Basis.from_scale(Vector3(.005,.005,.002)),Vector3(.02,-.02,0))
		_segments.set_instance_transform(count,face * dot)
		count += 1
	_segments.visible_instance_count = count


func _power(block: String, powered: bool) -> void:
	if block != _block:
		return
	_powered = powered
	_display.visible = powered
	cents = 0
	_new_sale = true
	if powered:
		_show()


func _pressed(_hand: XRController3D, key: String) -> void:
	Sounds.play("till_key", to_global(Vector3(9.29,1.1,-2.056)), -9.0)
	if not _powered:
		return
	if key == "cash":
		if drawer.body.freeze:  # only a shut drawer has a catch to lift
			Sounds.play("till_open", drawer.body.global_position, -4.0)
		drawer.spring_open(2.35)
		_new_sale = true
		return
	if _new_sale or key == "clear":
		cents = 0
	_new_sale = false
	if key != "clear" and cents < 10000:
		cents = cents * 10 + int(key)
	_show()
