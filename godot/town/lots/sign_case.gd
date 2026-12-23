extends RefCounted
## Both cases have a gasket, a top hinge and an opaque lower rail that covers
## the type bins. The glass moves with the rail and catches the same sky as the windows.
const Solids :=preload("res://town/exteriors/solids.gd")
const INK := Color("191721")
const FELT := Color("25232a")
const TRIM := Color("768494")
const SILVER := Color("c0d3e5")
const MINT := Color("d1e1d5")
# What the case is made of (docs/materials.md): the church has bare metal, the school a painted one.
const MADE := {INK: "rubber", FELT: "velvet", TRIM: "steel", SILVER: "steel", MINT: "painted_metal"}
const TOP := 1.902
const PANE := .16


func build(root: Node3D, lid: Hinge, church: bool, paint: Material, glass: Material) -> void:
	var b := Solids.new()
	b.made = MADE
	var casing := SILVER if church else MINT
	var height := 2.604 if church else 2.033
	var body := StaticBody3D.new()
	body.name = "Housing"
	body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	body.collision_mask = 0
	root.add_child(body)
	for side: int in [-1, 1]:
		_leg(b, Vector3(1.33 * side, 0, -.04), height, casing)
		_stop(body, Vector3(1.33 * side, .302, -.04), Vector3(.224, .606, .213))
	var center := Vector3(0, (height + .56) * .5, -.055)
	var size := Vector3(3.462, height - .572, .18)
	# Recess the back plate between the exposed top and bottom edges of the uprights.
	b.edge = .006
	b.box(center, size - Vector3.UP * .018, TRIM)
	_stop(body, center, size)
	b.edge = .012
	for side: int in [-1, 1]:
		b.box(Vector3(1.673 * side, center.y, .055), Vector3(.132, size.y, .211), casing)
		b.box(Vector3(1.605 * side, 1.292, .142), Vector3(.01, 1.225, .03), INK)
		_stop(body, Vector3(1.673 * side, center.y, .1), Vector3(.132, size.y, .13))
	b.box(Vector3(0, .621, .069), Vector3(3.214, .122, .189), casing)
	b.box(Vector3(0, height - .06, .068), Vector3(3.214, .12, .188), casing)
	_stop(body, Vector3(0, .621, .099), Vector3(3.214, .122, .129))
	_stop(body, Vector3(0, height - .06, .099), Vector3(3.214, .12, .129))
	# The letters hang on seventeen slats, each undercut like a clapboard. None has a top, or snow would lie on it
	# behind the glass.
	b.panel(0, 1.292, .037, 3.218, 1.225, INK)
	for j in 17:
		var low := Vector3(-1.587, .8435 + j * .06, .039)
		var lip := low + Vector3(0, .008, .008)
		var run := Vector3.RIGHT * 3.174
		b.face(low, low + run, lip + run, FELT, lip)
		b.panel(0, low.y + .0285, .047, run.x, .041, FELT)
		b.panel(0, low.y + .051, .047, run.x, .004, FELT.lightened(.05))
	if church:
		b.edge = .01
		b.box(Vector3(0, 2.206, .058), Vector3(3.213, .582, .17), INK)
		b.edge = .005
		b.frame = Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 2.206, 0))    # raise() wants it upright
		b.raise(Solids.plate(Vector2(.543, 3.169), .045, 6), Vector2(-1.313, 1.313), [Color("ffea88"), Vector2(0, .14),
				Vector2(0, .143), Vector2(.008, .146), Vector2(1, .146)])
		b.frame = Transform3D.IDENTITY
		b.frame.basis.x *= 1.52
		b.lettering("First Church", Vector3(0, 2.34, .15), 1.85, .223, INK)
		b.lettering("of Springfield", Vector3(0, 2.081, .15), 1.91, .236, INK)
		b.frame = Transform3D.IDENTITY
		_stop(body, Vector3(0, 2.25, .09), Vector3(3.225, .69, .14))
	else:
		b.edge = .012
		b.box(Vector3(0, 1.498, .071), Vector3(3.164, .069, .061), MINT)
		b.strut(Vector3(-1.582, 1.473, .099), Vector3(1.582, 1.473, .099), .007, TRIM, 10)
	b.edge = .004
	# The labelled dividers remain attached to the back when the glass lifts.
	b.box(Vector3(0, .809, .052), Vector3(3.094, .126, .047), TRIM)
	b.edge = 0      # thin strips
	for i in 37:
		b.box(Vector3((i - 18) * .084, .809, .082), Vector3(.007, .125, .023), INK)
	b.edge = .004
	for side: int in [-1, 1]:
		for y: float in [.633, height - .062]:
			var at := Vector3(1.672 * side, y, .1605)
			b.turn(at, Vector3.BACK, [TRIM, Vector2(.015, 0), Vector2(.015, .004), Vector2(.012, .007), Vector2(0, .007)], 16)
			b.panel(at.x, at.y, at.z + .0078, .021, .004, INK)
		# A barrel hinge: three knuckles on one pin.
		b.box(Vector3(side * 1.211, TOP, .162), Vector3(.269, .036, .04), INK)
		b.rod(Vector3(side * 1.211 - .134, TOP, .183), Vector3(side * 1.211 + .134, TOP, .183), .008, TRIM, 10)
		for j in 3:
			b.turn(Vector3(side * 1.211 + (j - 1.5) * .084 + .002, TOP, .183), Vector3.RIGHT, [TRIM if j == 1 else SILVER,
					Vector2(0, 0), Vector2(.0155, 0), Vector2(.0185, .003), Vector2(.0185, .077), Vector2(.0155, .08),
					Vector2(0, .08)], 16)
	b.bake(root, "Enamel and slats", paint, 106)
	# It would float on the lawn without its shadow.
	root.get_node("Enamel and slats").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_cover(root, lid, casing, paint, glass)


# A square post in a shoe on a bolted plate. It goes on up the back of the case as a flat channel.
func _leg(b: Solids, foot: Vector3, height: float, casing: Color) -> void:
	b.frame = Transform3D(Basis(Vector3.RIGHT, -PI / 2), foot)
	b.raise(Solids.plate(Vector2(.35, .36), .035, 4), Vector2(-.005, .005), [TRIM, Vector2(0, -.02), Vector2(0, .012),
			Vector2(.02, .016), Vector2(1, .016)])
	b.frame = Transform3D(Basis.IDENTITY, foot)
	b.edge = .014
	b.box(Vector3(0, .062, 0), Vector3(.27, .106, .26), TRIM)
	b.box(Vector3(0, .285, 0), Vector3(.224, .57, .213), casing)
	b.edge = .01
	b.box(Vector3(0, (height + .485) / 2, -.12), Vector3(.17, height - .665, .04), casing)
	var head := [TRIM, Vector2(.016, 0), Vector2(.0145, .007), Vector2(.008, .0125), Vector2(0, .014)]
	for x: float in [-.153, .153]:
		for z: float in [-.156, .156]:
			b.turn(Vector3(x, .016, z), Vector3.UP, head, 10)
	for x: float in [-.05, .05]:
		for y: float in [.68, (height + .485) / 2, height - .2]:
			b.turn(Vector3(x, y, -.14), Vector3.FORWARD, head, 10)
	b.frame = Transform3D.IDENTITY


func _stop(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.position = center
	collider.shape = box
	body.add_child(collider)


func _cover(root: Node3D, lid: Hinge, casing: Color, paint: Material, glass: Material) -> void:
	var rails := Solids.new()
	rails.made = MADE
	rails.edge = .006
	for s: int in [-1, 1]:
		rails.box(Vector3(s * 1.586, 1.292, PANE), Vector3(.038, 1.218, .05), TRIM)
		rails.box(Vector3(s * 1.561, 1.39, PANE), Vector3(.012, 1.016, .024), INK)
	rails.box(Vector3(0, 1.88, PANE), Vector3(3.15, .04, .049), TRIM)
	rails.box(Vector3(0, .778, PANE), Vector3(3.156, .195, .048), casing)
	rails.box(Vector3(0, .873, PANE), Vector3(3.152, .027, .052), INK)
	rails.lettering("LIFT", Vector3(0, .811, PANE + .026), .183, .047, INK)
	rails.bake(root, "Lift frame", paint, 73)
	var frame := root.get_node("Lift frame") as MeshInstance3D
	var pane := Solids.new()
	pane.panel(0, 1.376, PANE, 3.132, .994, Color(.55, .79, .9, .12))
	# Paired slivers of sky at the outer edges leave the words clear.
	for side: int in [-1, 1]:
		for offset: float in [0., .059]:
			var a := Vector3(1.464 * side + offset - .044, 1.59, PANE + .001)
			var d := Vector3(.048, .197, 0)
			var w := Vector3(.031 if offset == 0 else .013, 0, 0)
			pane.face(a, a + w, a + w + d, Color("d9f2ff59"), a + d)
	pane.bake(frame, "Glass", glass, 63)
	# One bent steel tube with a rubber grip.
	var pull := Solids.new()
	pull.made = MADE
	pull.pipe(Solids.bend([Vector3(-.178, .756, .18), Vector3(-.178, .756, .267), Vector3(.178, .756, .267),
			Vector3(.178, .756, .18)], .035, PI / 8), .0135, .0135, TRIM, 12)
	pull.turn(Vector3(-.125, .756, .267), Vector3.RIGHT, [INK, Vector2(.0135, 0), Vector2(.0165, .002), Vector2(.018, .007),
			Vector2(.018, .243), Vector2(.0165, .248), Vector2(.0135, .25)], 14)
	for s: int in [-1, 1]:
		pull.turn(Vector3(.178 * s, .756, .184), Vector3.BACK, [TRIM, Vector2(.03, 0), Vector2(.0285, .006),
				Vector2(.0135, .009)], 16)
	pull.bake(frame, "Pull", paint, 47)
	frame.add_child(lid)
	lid.stay_open_within = deg_to_rad(37)
	# Once it leaves the support, the weight of the glass finishes the
	# swing. A mouse hand directly under the pane has very little leverage.
	lid.shut_within = deg_to_rad(58)
	lid.within = .106
	lid.build(Vector3(0, TOP, PANE), Vector3(-1, TOP, PANE), [0., 96.], root)
