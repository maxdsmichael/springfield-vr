# Cafe swing door. A single proximity volume on the head works for both
# tracked walking and the desktop player. Resting doors cost no frame work.
extends Node3D
const Batch := preload("res://town/exteriors/batch.gd")
const EYE := 1 << 21
const W := 1.484
const RIM := Color("412238")
var leaf := Node3D.new()
var motion: Tween
var open := false


func setup(camera: Node3D, at: Vector3, material: Material) -> void:
	position = at
	add_child(leaf)
	leaf.position = Vector3(-.744,0,.147)
	var b := Batch.new()
	b.box(Vector3(W/2,1.156,0),Vector3(W,2.249,.086),Color("50223d"))
	for s: float in [-1,1]:
		b.frame = Transform3D(Basis(Vector3.UP, 0 if s > 0 else PI),Vector3(0 if s > 0 else W,0,0))
		b.panel(W/2,1.15,.051,W-.095,2.146,Color("852946"))
		# A half-round brass push plate sits flush with the free edge.
		var hub := Vector3(W/2+s*(W/2-.052),1.04,.071)
		for i in 18:
			var a := Vector3.UP.rotated(Vector3.BACK, i*PI/18)
			var c := Vector3.UP.rotated(Vector3.BACK, (i+1)*PI/18)
			a.x *= s
			c.x *= s
			if s < 0:
				var swap := a
				a = c
				c = swap
			b.face(hub,hub+a*.263,hub+c*.263,Color("e9ad54"))
			b.face(hub+a*.263,hub+a*.28,hub+c*.28,RIM,hub+c*.263)
			if i%3 == 1:
				b.box(hub+(a+c)*.115, Vector3.ONE*.024, RIM)
		b.box(Vector3(W/2,.149,.056),Vector3(W-.116,.157,.029),RIM)
		b.panel(W/2,.149,.078,W-.146,.129,Color("ad6839"))
		b.panel(W/2,.199,.085,W-.148,.018,Color("e5af58"))
		for x in [.103,W-.103]:
			b.box(Vector3(x,.143,.083),Vector3(.023,.023,.019),RIM)
		for i in 36:
			var a := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/36)
			var next := Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+1)/36)
			var c := Vector3(W/2,1.65,.049)
			b.face(c+a*.292,c+next*.292,c+next*.261+Vector3.BACK*.06,RIM,c+a*.261+Vector3.BACK*.06)
			c.z += .06
			var brass := Color("f7d57d") if i in [10,11,12,13,14,28,29] else Color("c79446")
			b.face(c+a*.261,c+next*.261,c+next*.228,brass,c+a*.228)
			b.face(c+a*.228,c+next*.228,c+next*.21-Vector3.BACK*.046,RIM,c+a*.21-Vector3.BACK*.046)
			c.z -= .046
			b.face(c+a*.21,c+next*.21,c+next*.175,Color("eda543"),c+a*.175)
			b.face(c,c+a*.175,c+next*.175,Color("ffe070"))
			if i%3 == 0:
				b.box(c + a*.243 + Vector3.BACK*.049,Vector3.ONE*.013,RIM)
		b.face(Vector3(.58,1.55,.071),Vector3(.64,1.55,.071),Vector3(.883,1.771,.071),
				Color("fff5bc"),Vector3(.823,1.771,.071))
	b.bake(leaf,"Brass and oak",material,0)
	var eye := Area3D.new()
	eye.collision_layer = EYE
	eye.collision_mask = 0
	eye.monitoring = false
	var marker := CollisionShape3D.new()
	var trigger := SphereShape3D.new()
	trigger.radius = .035
	marker.shape = trigger
	eye.add_child(marker)
	camera.add_child(eye)
	var near := Area3D.new()
	near.collision_layer = 0
	near.collision_mask = EYE
	var region := CollisionShape3D.new()
	var volume := BoxShape3D.new()
	volume.size = Vector3(4.5,3.5,6.0)
	region.shape = volume
	region.position = Vector3(0,1.38,.33)
	near.add_child(region)
	near.area_entered.connect(_swing.bind(true))
	near.area_exited.connect(_swing.bind(false))
	add_child(near)


func _swing(_sensor: Area3D, opening: bool) -> void:
	open = opening
	if motion and motion.is_valid():
		motion.kill()
	motion = create_tween()
	if opening:
		Sounds.play("door_unlatch", leaf.to_global(Vector3(W,1.04,0)), -9.0)
	else:
		motion.tween_interval(.45)
	var angle := -1.605 if opening else 0.0
	var time := .46 if opening else .77
	motion.tween_property(leaf, "rotation:y", angle, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not opening:
		motion.tween_callback(_latched)


func _latched() -> void:
	Sounds.play("door_latch", leaf.to_global(Vector3(W,1.04,0)), -10.0)
