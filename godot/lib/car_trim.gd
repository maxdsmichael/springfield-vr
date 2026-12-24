# Original cabin trim. Each door liner and the fixed cabin use one vertex-coloured surface.
# Geometry is built at load time so the seats, dials and armrests never need a per-frame update.
extends RefCounted

var surface := SurfaceTool.new()
var paint := StandardMaterial3D.new()

func _init() -> void:
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.94
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for point: Vector3 in [a, b, c, a, c, d]:
		surface.set_color(colour)
		surface.set_normal(normal)
		surface.add_vertex(point)

# Four octagonal rings give the vinyl a bevel at its top and bottom and soften the corners in plan.
func cushion(at: Vector3, size: Vector3, colour: Color, tilt := 0.0) -> void:
	var half := size * 0.5
	var bevel := minf(minf(size.x, size.z) * 0.16, size.y * 0.16)
	var rings: Array[PackedVector3Array] = []
	for layer in 4:
		var end := layer == 0 or layer == 3
		var x := half.x - (bevel if end else 0.0)
		var z := half.z - (bevel if end else 0.0)
		var y := [-half.y, -half.y + bevel, half.y - bevel, half.y][layer] as float
		var cut := minf(x, z) * 0.23
		var ring := PackedVector3Array()
		for corner: Vector2 in [Vector2(-x + cut, -z), Vector2(x - cut, -z), Vector2(x, -z + cut), Vector2(x, z - cut), Vector2(x - cut, z), Vector2(-x + cut, z), Vector2(-x, z - cut), Vector2(-x, -z + cut)]:
			ring.append(at + Vector3(corner.x, y, corner.y).rotated(Vector3.RIGHT, tilt))
		rings.append(ring)
	for i in 8:
		var j := (i + 1) % 8
		for layer in 3:
			_face(rings[layer][i], rings[layer][j], rings[layer + 1][j], rings[layer + 1][i], colour)
	# Triangulate each flat cap from its first corner.
	for i in range(1, 7):
		for layer in [0, 3]:
			var ring := rings[layer]
			var ids := [0, i, i + 1] if layer == 3 else [0, i + 1, i]
			var normal := Vector3.UP.rotated(Vector3.RIGHT, tilt) * (1.0 if layer == 3 else -1.0)
			for index: int in ids:
				surface.set_color(colour)
				surface.set_normal(normal)
				surface.add_vertex(ring[index])

func finish(parent: Node3D, title: String, stuff := "vinyl") -> MeshInstance3D:
	surface.index()
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = surface.commit()
	part.material_override = paint
	Stuff.whole(part, stuff)
	parent.add_child(part)
	return part

# Static details share a mesh, including all the small tick marks and seams.
func bar(at: Vector3, size: Vector3, colour: Color, turn := 0.0) -> void:
	var b := Basis(Vector3.BACK, turn).scaled_local(size * .5)
	for axis in 3:
		var u := b[(axis + 1) % 3]
		var v := b[(axis + 2) % 3]
		var h := b[axis]
		_face(at+h-u-v, at+h-u+v, at+h+u+v, at+h+u-v, colour)
		_face(at-h-u-v, at-h+u-v, at-h+u+v, at-h-u+v, colour)


static func block(parent: Node3D, title: String, at: Vector3, size: Vector3, colour: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.name = title
	mi.position = at
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(colour)
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func letter(parent: Node3D, words: String, at: Vector3, height: float, colour := Color("#FFE7B3")) -> Label3D:
	var tag := Label3D.new()
	tag.text = words
	tag.font_size = 36
	tag.pixel_size = height / 30.0
	tag.outline_size = 0
	tag.modulate = colour
	tag.position = at
	tag.double_sided = false
	parent.add_child(tag)
	return tag


# Like a moving part from the room builder, the face stops the visible finger.
static func solid(mesh: MeshInstance3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.HAND_WORLD
	body.collision_mask = 0
	body.set_meta("surface", "plastic")
	body.set_meta("prop", mesh)
	var shape := CollisionShape3D.new()
	shape.shape = mesh.mesh.create_convex_shape()
	body.add_child(shape)
	mesh.add_child(body)


static func button(mesh: MeshInstance3D, travel: float) -> PushButton:
	solid(mesh)
	var key := PushButton.new()
	mesh.add_child(key)
	key.build(Vector3.FORWARD, travel)
	return key


func _gauge(at: Vector3, r: float, angle: float) -> void:
	var white := Color("#FBE6BE")
	for i in 24:
		var p := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 24.0)
		var q := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i+1) / 24.0)
		_face(at+p*r, at+p*(r-.003), at+q*(r-.003), at+q*r, Color("#AE9388"))
	for i in 17:
		var a := lerpf(-2.1, 2.1, float(i)/16)
		bar(at + Vector3.UP.rotated(Vector3.BACK, a) * (r-.011),
				Vector3(.0024,.012 if i%2 == 0 else .006,.002), white if i > 2 else Color("#E76852"), a)
	bar(at + Vector3.UP.rotated(Vector3.BACK, angle) * (.29*r) + Vector3.BACK*.003,
			Vector3(.004,r,.003), Color("#FD784D"), angle)
	bar(at + Vector3.BACK*.004, Vector3(.011,.011,.004), white)


# A single soft contact patch, which lies as flat as the ground under the wheels. In the town it goes with the car
# and does not lean with its body.
func contact(frame: Node3D, sedan: bool) -> void:
	var half_length := 1.965 if sedan else 2.29
	var shade := Color("#362337", .43)
	var fade := Color("#362337", 0.0)
	var centre := Vector3(0, .005, 0)
	# Make a rounded rectangle with an inset dark centre and a pale rolled edge.
	var outline := PackedVector3Array()
	for i in 4:
		var x := 1.0 if i < 2 else -1.0
		var z := 1.0 if i == 1 or i == 2 else -1.0
		for j in 5:
			var a := (i-1)*PI*.5 + j*PI*.125
			outline.append(Vector3(x*.715 + .32*cos(a), 0, z*(half_length-.32) + .32*sin(a)))
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i+1)%outline.size()]
		var u := a * Vector3(.77,1,.89)
		var v := b * Vector3(.77,1,.89)
		for p: Vector3 in [Vector3.ZERO,u,v,u,a,b,u,b,v]:
			surface.set_color(fade if p==a or p==b else shade)
			surface.set_normal(Vector3.UP)
			surface.add_vertex(centre + p)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var patch := finish(frame, "shade under car")
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func cabin(prop: Node3D, sedan: bool) -> MeshInstance3D:
	var carpet := Color("#493841")
	var vinyl := Color("#76485D") if sedan else Color("#A45F50")
	var piping := Color("#B97A7B")
	var charcoal := Color("#38313C")
	# Kick panels and the broad dashboard join the cabin to the sill and the base of the windscreen.
	cushion(Vector3(0, .824, -.665), Vector3(1.54, .133, .263), Color("#523C49"))
	for side in [-1, 1]:
		cushion(Vector3(side * 0.825, 0.40, 0.19), Vector3(0.13, 0.13, 1.95), Color("#654851"))
		cushion(Vector3(side * 0.785, 0.59, -0.73), Vector3(0.09, 0.41, 0.22), carpet)
	cushion(Vector3(0, 0.34, 0.32), Vector3(1.70, 0.065, 2.92), carpet)
	if sedan:
		cushion(Vector3(0,.77,1.329), Vector3(1.58,.22,.43), vinyl)
		for x in [-.52,.52]:
			cushion(Vector3(x,.89,1.342), Vector3(.225,.022,.12), charcoal)
	for row in 2:
		var z := 0.08 + row * (.74 if sedan else .88)
		for side in [-1, 1]:
			var x: float = side * 0.41
			cushion(Vector3(x, 0.49, z), Vector3(0.72, 0.18, 0.58), vinyl)
			cushion(Vector3(x, 0.72, z + 0.26), Vector3(0.69, 0.48, 0.145), vinyl, 0.14)
			cushion(Vector3(x, 1.015, z + 0.30), Vector3(0.33, 0.15, 0.14), piping, 0.14)
			for seam in [-1, 0, 1]:
				cushion(Vector3(x + seam * 0.12, 0.584, z), Vector3(0.012, 0.008, 0.42), piping)
				cushion(Vector3(x + seam * 0.12, 0.73, z + 0.182), Vector3(0.012, 0.32, 0.008), piping, 0.14)
	cushion(Vector3(0, 0.45, -0.14), Vector3(0.18, 0.15, 0.80), charcoal)
	# Belt buckles, seat rails and two rubber foot pedals.
	for side in [-1,1]:
		cushion(Vector3(side*.111,.582,.126),Vector3(.052,.066,.072),charcoal)
		bar(Vector3(side*.111,.617,.126),Vector3(.036,.011,.025),Color("#E65D45"))
		for row in 2:
			cushion(Vector3(side*.41,.398,.08+row*.8),Vector3(.55,.075,.45),carpet)
	if not Settings.pc_detail:   # there a driver moves them, so lib/pc_shapes/cabins.gd makes them one by one
		for x in [-.49,-.335]:
			bar(Vector3(x,.51,-.535), Vector3(.021,.18,.054), charcoal)
			cushion(Vector3(x,.46,-.473), Vector3(.094,.062,.11), charcoal,-.28)
			for j in range(-2,3):
				bar(Vector3(x+j*.014,.46,-.415), Vector3(.005,.043,.008),Color("#705A62"))
		if not sedan:
			cushion(Vector3(0,.58,-.23), Vector3(.035,.20,.035), Color("#A19AA0"), -.18)
			cushion(Vector3(0,.68,-.25), Vector3(.08,.055,.055), charcoal)
		_instruments(prop, sedan, charcoal)
	# Thin rear-view mirror, stem, sun visors and a small overhead map light.
	cushion(Vector3(0,1.206,-.471),Vector3(.032,.124,.036),charcoal)
	cushion(Vector3(0,1.153,-.46),Vector3(.242,.078,.039),charcoal)
	cushion(Vector3(0,1.153,-.438),Vector3(.223,.06,.009),Color("#A5BCC7"))
	if not Settings.pc_detail:   # nor do these stand still there
		for x in [-.366,.366]:
			cushion(Vector3(x,1.237,-.337),Vector3(.38,.03,.169),Color("#B98271"),.1)
	cushion(Vector3(0,1.247,.345),Vector3(.16,.028,.111),Color("#DDC4A0"))
	return finish(prop, "sedan cabin trim" if sedan else "wagon cabin trim")


func _instruments(prop: Node3D, sedan: bool, charcoal: Color) -> void:
	# Instrument binnacle, recessed gauges, walnut fascia, glove box, slatted vents and heater levers.
	var wood := Color("#99583B") if sedan else Color("#844E3D")
	var bright := Color("#DDC4A0")
	cushion(Vector3(0,.752,-.561),Vector3(1.49,.266,.071),wood)
	cushion(Vector3(-.433,.867,-.557), Vector3(.404,.182,.134),charcoal)
	cushion(Vector3(-.433,.862,-.492), Vector3(.38,.154,.017),Color("#1D2429"))
	_gauge(Vector3(-.437,.868,-.48),.071,2.08)
	_gauge(Vector3(-.558,.863,-.48),.046,-.44)
	_gauge(Vector3(-.311,.863,-.48),.046,1.14)
	letter(prop,"E     F",Vector3(-.558,.842,-.475),.013)
	letter(prop,"C     H",Vector3(-.311,.842,-.475),.013)
	for i in 5:
		var direction := Vector3.UP.rotated(Vector3.BACK, 2.1 - 1.05*i)
		letter(prop, str(20*i), Vector3(-.437,.868,-.475) + direction*.044, .009)
	letter(prop,"MPH",Vector3(-.437,.879,-.475),.009)
	bar(Vector3(-.437,.893,-.478),Vector3(.053,.014,.002), Color("#100E14"))
	letter(prop,"0742  6", Vector3(-.437,.893,-.475),.010)
	letter(prop,"P   R   N   D   2   1",Vector3(-.426,.805,-.474),.011)
	bar(Vector3(-.466,.797,-.476),Vector3(.011,.004,.004),Color("#FE6956"))
	cushion(Vector3(.424,.716,-.526),Vector3(.456,.166,.021),charcoal)
	cushion(Vector3(.424,.717,-.513),Vector3(.442,.153,.014),wood)
	cushion(Vector3(.424,.762,-.497),Vector3(.089,.022,.026),bright)
	for x in [-.69,.27,.45,.625]:
		var w := .09 if x < 0 else .145
		cushion(Vector3(x,.845,-.527),Vector3(w,.063,.04),charcoal)
		for j in 4:
			bar(Vector3(x,.824+j*.014,-.504),Vector3(w-.018,.004,.008),Color("#9E8480"))
		bar(Vector3(x+.01,.847,-.497),Vector3(.008,.038,.007),bright)
	for i in 2:
		bar(Vector3(-.03,.684-i*.035,-.516),Vector3(.276,.019,.029),charcoal)
		for j in 8:
			bar(Vector3(-.138+j*.031,.684-i*.035,-.5),Vector3(.02,.005,.004),
					Color("#63BAD5").lerp(Color("#EE7046"),j/7.0) if i==0 else bright)
		cushion(Vector3(-.091+i*.11,.684-i*.035,-.489),Vector3(.029,.023,.032),bright)


func liner(prop: Node3D, panel: MeshInstance3D, side: float, rear: bool) -> MeshInstance3D:
	var z := 0.66 if rear else -0.30
	var width := 0.71 if rear else 0.90
	cushion(Vector3(side * 0.85, 0.62, z), Vector3(0.045, 0.39, width), Color("#794F5B"))
	cushion(Vector3(side * 0.806, 0.66, z), Vector3(0.09, 0.064, width * 0.58), Color("#A77679"))
	cushion(Vector3(side * 0.817, 0.755, z - width * 0.22), Vector3(0.035, 0.03, 0.13), Color("#CBC0B5"))
	# Manual window winder, chrome shaft and a pocket with a contrasting rolled edge.
	cushion(Vector3(side*.805,.56,z-.23), Vector3(.047,.023,.117), Color("#CCC0B1"))
	cushion(Vector3(side*.773,.56,z-.18), Vector3(.04,.042,.04), Color("#493F47"))
	cushion(Vector3(side*.8,.489,z+.04), Vector3(.05,.065,width*.55), Color("#593444"))
	cushion(Vector3(side*.8,.527,z+.04), Vector3(.057,.014,width*.56), Color("#BF8179"))
	if not rear:
		# A short stalk and a dark rubber gasket set the glass back inside the wing mirror.
		cushion(Vector3(side * 0.88, 0.875, -0.68), Vector3(0.15, 0.045, 0.075), Color("#493F47"))
		cushion(Vector3(side * 0.975, 0.90, -0.68), Vector3(0.16, 0.099, 0.12), Color("#624754"))
		cushion(Vector3(side * 0.975, 0.90, -0.618), Vector3(0.139, 0.076, 0.009), Color("#A3B8C2"))
	var trim := finish(prop, "wagon inner door trim")
	trim.reparent(panel, true)
	return trim
