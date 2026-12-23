# Cafe swing door. A single proximity volume on the head works for both
# tracked walking and the desktop player. Resting doors cost no frame work.
extends Node3D
const Solids := preload("res://town/exteriors/solids.gd")
const Front := preload("res://town/fronts/neighbors.gd")
const EYE := 1 << 21
const W := 1.484
const RIM := Color("412238")
# What the door is made of (docs/materials.md). The porthole is drawn as a solid colour, so its pane is here too.
const MADE := {
	RIM: "iron", Color("50223d"): "oak/y", Color("852946"): "oak/y",
	Color("e9ad54"): "brass", Color("ad6839"): "brass", Color("e5af58"): "brass",
	Color("c79446"): "brass",
	Color("eda543"): "glass", Color("ffe070"): "glass", Color("fff5bc"): "glass"
}
var leaf := Node3D.new()
var motion: Tween
var open := false


func setup(camera: Node3D, at: Vector3, material: Material) -> void:
	position = at
	add_child(leaf)
	leaf.position = Vector3(-.744,0,.147)
	var b := Solids.new()
	b.made = MADE
	b.edge = .005
	b.box(Vector3(W/2,1.156,0),Vector3(W,2.249,.086),Color("50223d"))
	b.box(Vector3(W + .002, 1.156, 0), Vector3(.009, 2.249, .03), RIM)    # closes the gap at the jamb
	for s: float in [-1,1]:
		b.frame = Transform3D(Basis(Vector3.UP, 0 if s > 0 else PI),Vector3(0 if s > 0 else W,0,0))
		Front.plate(b, Vector3(W/2, 1.15, .042), Vector2(W - .095, 2.146), [Color("852946"), Vector3(0, 0, .010),
				Vector3(0, .005, .010), Vector3(.004, .009, .008)])
		# A half-round brass push plate sits flush with the free edge.
		var hub := Vector3(W/2+s*(W/2-.052),1.04,0)
		var rings: Array[PackedVector3Array] = []
		var tints := PackedColorArray()
		for p: Vector2 in [Vector2(.28, .050), Vector2(.28, .065), Vector2(.277, .070), Vector2(.265, .071), Vector2(.262, .075),
				Vector2(.257, .077), Vector2(0, .077)]:
			var ring := PackedVector3Array()
			for i: int in [0] + range(25) + [24]:    # the ends twice, which keeps the corners at the edge
				ring.push_back(hub + Vector3.UP.rotated(Vector3.BACK, PI * i / 24 - (PI if s < 0 else 0.0)) * p.x + Vector3.BACK * p.y)
			rings.push_back(ring)
			tints.push_back(RIM if p.x > .264 else Color("e9ad54"))
		b.skin(rings, tints)
		for i in 6:
			var way := Vector3.UP.rotated(Vector3.BACK, PI * (i + .5) / 6)
			Front.nail(b, hub + Vector3(way.x * s, way.y, 0) * .23 + Vector3.BACK * .0765, .012, RIM)
		Front.plate(b, Vector3(W/2, .149, .042), Vector2(W - .116, .157), [RIM, Vector3(0, 0, .012), Vector3(0, .024, .012),
				Vector3(.004, .028, .010)])
		Front.plate(b, Vector3(W/2, .149, .070), Vector2(W - .146, .129), [Color("ad6839"), Vector3(0, 0, .010),
				Vector3(0, .005, .010), Vector3(.003, .008, .008)])
		Front.plate(b, Vector3(W/2, .199, .077), Vector2(W - .160, .018), [Color("e5af58"), Vector3(0, 0, .008),
				Vector3(.001, .004, .007), Vector3(.004, .007, .004), Vector3(.007, .008, .001)])
		for x in [.103,W-.103]:
			Front.nail(b, Vector3(x, .143, .0775), .0125, RIM)
		var c := Vector3(W/2,1.65,.049)
		b.turn(c, Vector3.BACK, [RIM, Vector2(.292, 0), Vector2(.292, .012), Vector2(.287, .021), Vector2(.264, .046),
				Color("c79446"), Vector2(.262, .054), Vector2(.257, .060), Vector2(.249, .063), Vector2(.240, .063),
				Vector2(.232, .060), Vector2(.227, .053), RIM, Vector2(.224, .046), Vector2(.210, .014),
				Color("eda543"), Vector2(.175, .014), Color("ffe070"), Vector2(0, .014)], 48)
		for i in 12:
			Front.nail(b, c + Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 12) * .2445 + Vector3.BACK * .0625, .0075, RIM)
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
