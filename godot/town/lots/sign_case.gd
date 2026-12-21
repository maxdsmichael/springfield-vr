extends RefCounted
## Both cases have a gasket, a top hinge and an opaque lower rail that covers
## the type bins. The glass moves with the rail and catches the same sky as the windows.
const Batch := preload("res://town/exteriors/batch.gd")
const INK := Color("191721")
const FELT := Color("25232a")
const TRIM := Color("768494")
const SILVER := Color("c0d3e5")
const MINT := Color("d1e1d5")
const TOP := 1.902
const PANE := .16


func build(root: Node3D, lid: Hinge, church: bool, paint: Material, glass: Material) -> void:
	var b := Batch.new()
	var casing := SILVER if church else MINT
	var height := 2.604 if church else 2.033
	var body := StaticBody3D.new()
	body.name = "Housing"
	body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	body.collision_mask = 0
	root.add_child(body)
	for side: int in [-1, 1]:
		var leg := Vector3(1.33 * side, .302, -.04)
		var size := Vector3(.224, .606, .213)
		b.box(leg, size, casing)
		b.box(leg + Vector3.DOWN * .245, Vector3(.27, .116, .26), TRIM)
		_stop(body, leg, size)
	var center := Vector3(0, (height + .56) * .5, -.055)
	var size := Vector3(3.462, height - .572, .18)
	# Recess the back plate between the exposed top and bottom edges of the uprights.
	b.box(center, size - Vector3.UP * .018, TRIM)
	_stop(body, center, size)
	for side: int in [-1, 1]:
		b.box(Vector3(1.673 * side, center.y, .055), Vector3(.132, size.y, .211), casing)
		b.panel(1.609 * side, center.y, .163, .014, size.y, INK)
		_stop(body, Vector3(1.673 * side, center.y, .1), Vector3(.132, size.y, .13))
	b.box(Vector3(0, .621, .069), Vector3(3.214, .122, .189), casing)
	b.box(Vector3(0, height - .06, .068), Vector3(3.214, .12, .188), casing)
	_stop(body, Vector3(0, .621, .099), Vector3(3.214, .122, .129))
	_stop(body, Vector3(0, height - .06, .099), Vector3(3.214, .12, .129))
	b.panel(0, 1.292, .037, 3.218, 1.225, INK)
	for j in 17:
		b.panel(0, .87 + j * .06, .04, 3.174, .053, FELT)
	if church:
		b.box(Vector3(0, 2.206, .058), Vector3(3.213, .582, .17), INK)
		b.panel(0, 2.206, .146, 3.169, .543, Color("ffea88"))
		b.frame.basis.x *= 1.52
		b.lettering("First Church", Vector3(0, 2.34, .15), 1.85, .223, INK)
		b.lettering("of Springfield", Vector3(0, 2.081, .15), 1.91, .236, INK)
		b.frame = Transform3D.IDENTITY
		_stop(body, Vector3(0, 2.25, .09), Vector3(3.225, .69, .14))
	else:
		b.box(Vector3(0, 1.498, .071), Vector3(3.164, .069, .061), MINT)
		b.panel(0, 1.473, .103, 3.164, .016, TRIM)
	# The labelled dividers remain attached to the back when the glass lifts.
	b.box(Vector3(0, .809, .052), Vector3(3.094, .126, .047), TRIM)
	for i in 37:
		b.box(Vector3((i - 18) * .084, .809, .082), Vector3(.007, .125, .023), INK)
	for side: int in [-1, 1]:
		for y: float in [.633, height - .062]:
			b.box(Vector3(1.672 * side, y, .163), Vector3(.022, .022, .009), TRIM)
		b.box(Vector3(side * 1.211, TOP, .166), Vector3(.269, .044, .055), INK)
		for j in 3:
			b.box(Vector3(side * 1.211 + (j - 1) * .084, TOP, .173),
					Vector3(.079, .039, .055), TRIM if j == 1 else SILVER)
	b.bake(root, "Enamel and slats", paint, 106)
	_cover(root, lid, casing, paint, glass)


func _stop(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.position = center
	collider.shape = box
	body.add_child(collider)


func _cover(root: Node3D, lid: Hinge, casing: Color, paint: Material, glass: Material) -> void:
	var rails := Batch.new()
	for s: int in [-1, 1]:
		rails.box(Vector3(s * 1.586, 1.292, PANE), Vector3(.038, 1.218, .05), TRIM)
		rails.box(Vector3(s * 1.561, 1.39, PANE), Vector3(.012, 1.016, .024), INK)
	rails.box(Vector3(0, 1.88, PANE), Vector3(3.15, .04, .049), TRIM)
	rails.box(Vector3(0, .778, PANE), Vector3(3.156, .195, .048), casing)
	rails.box(Vector3(0, .873, PANE), Vector3(3.152, .027, .052), INK)
	rails.lettering("LIFT", Vector3(0, .811, PANE + .026), .183, .047, INK)
	rails.bake(root, "Lift frame", paint, 73)
	var frame := root.get_node("Lift frame") as MeshInstance3D
	var pane := Batch.new()
	pane.panel(0, 1.376, PANE, 3.132, .994, Color(.55, .79, .9, .12))
	# Paired slivers of sky at the outer edges leave the words clear.
	for side: int in [-1, 1]:
		for offset: float in [0., .059]:
			var a := Vector3(1.464 * side + offset - .044, 1.59, PANE + .001)
			var d := Vector3(.048, .197, 0)
			var w := Vector3(.031 if offset == 0 else .013, 0, 0)
			pane.face(a, a + w, a + w + d, Color("d9f2ff59"), a + d)
	pane.bake(frame, "Glass", glass, 63)
	var pull := Batch.new()
	for s: int in [-1, 1]:
		pull.box(Vector3(.17 * s, .756, .22), Vector3(.041, .038, .1), TRIM)
	pull.box(Vector3(0, .756, .267), Vector3(.389, .038, .041), INK)
	pull.box(Vector3(0, .767, .277), Vector3(.34, .018, .024), TRIM)
	pull.bake(frame, "Pull", paint, 47)
	frame.add_child(lid)
	lid.stay_open_within = deg_to_rad(37)
	# Once it leaves the support, the weight of the glass finishes the
	# swing. A mouse hand directly under the pane has very little leverage.
	lid.shut_within = deg_to_rad(58)
	lid.within = .106
	lid.build(Vector3(0, TOP, PANE), Vector3(-1, TOP, PANE), [0., 96.], root)
