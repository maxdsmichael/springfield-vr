# Metres from the road, nose towards -Z. Bake the fixed trim into one vertex-coloured surface.
extends RefCounted

const PAINT := "d76068"
const EDGE := "912f42"
const INK := "232433"
const STEEL := "b4c9d0"
const VINYL := "733f46"
const TAN := "d59874"
const CREAM := "ffe4b2"
const BLUE := "75b9c9"

const FINISH := preload("res://shaders/finish.gdshader")

var _batch := SurfaceTool.new()
var _material := ShaderMaterial.new()
var _tyres := ShaderMaterial.new()
var steering: Node3D
var soft := [VINYL, TAN]   # padded trim: the shader gives it a grain in place of the shine
var needle: Node3D
var wheels: Array[Node3D] = []
var sprung: Node3D   # all that rides on the springs: car.gd leans it. The wheels stay on the road
static var _bevel := PackedInt32Array()


func _part(mesh: PrimitiveMesh, at: Vector3, colour: String, rotation := Vector3.ZERO) -> void:
	var arrays := mesh.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var basis := Basis.from_euler(rotation)
	var tint := _tint(colour)
	for i in arrays[Mesh.ARRAY_INDEX]:
		_batch.set_color(tint)
		_batch.set_normal(basis * normals[i])
		_batch.add_vertex(at + basis * vertices[i])


func _tint(colour: String) -> Color:
	var tint := Color(colour).srgb_to_linear()
	if colour in soft:
		tint.a = .2
	return tint


func _box(x: float, y: float, z: float, w: float, h: float, d: float, colour: String,
		angle := 0.0, roll := 0.0) -> void:
	var thin := minf(w, minf(h, d))
	if thin < .03:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(w, h, d)
		_part(mesh, Vector3(x, y, z), colour, Vector3(angle, 0, roll))
		return
	# Pressed steel has no sharp edges. Every corner is cut, and each point keeps the normal of its own
	# side, so the light rolls round the cut.
	var basis := Basis.from_euler(Vector3(angle, 0, roll))
	var half := Vector3(w, h, d) * .5
	var cut := minf(.012, thin * .2)
	var tint := _tint(colour)
	if _bevel.is_empty():
		_bevel = _bevels()
	for i in _bevel:
		_batch.set_color(tint)
		_batch.set_normal(basis * _side(i))
		_batch.add_vertex(Vector3(x, y, z) + basis * _point(i, half, cut))


# A cut box has 24 points: corner * 3 + the axis of the side it lies on. A corner's bits are its x, y and z.
static func _side(i: int) -> Vector3:
	var n := Vector3.ZERO
	n[i % 3] = 1.0 if (i / 3) >> (i % 3) & 1 else -1.0
	return n


static func _point(i: int, half: Vector3, cut: float) -> Vector3:
	var p := half - Vector3.ONE * cut
	p[i % 3] += cut
	for k in 3:
		if not (i / 3) >> k & 1:
			p[k] = -p[k]
	return p


static func _bevels() -> PackedInt32Array:
	var flat: Array[Array] = []
	for k in 3:
		var i := 1 << (k + 1) % 3
		var j := 1 << (k + 2) % 3
		for s in 2:
			var c := s << k
			flat.append([c * 3 + k, (c | i) * 3 + k, (c | i | j) * 3 + k, (c | j) * 3 + k])
			for t in 2:   # the cut along k, between the sides across the other two
				var low := s * i | t * j
				var high := low | 1 << k
				flat.append([low * 3 + (k + 1) % 3, high * 3 + (k + 1) % 3, high * 3 + (k + 2) % 3, low * 3 + (k + 2) % 3])
	for c in 8:
		flat.append([c * 3, c * 3 + 1, c * 3 + 2])
	var made := PackedInt32Array()
	for points in flat:
		for n in range(1, points.size() - 1):
			var a := _point(points[0], Vector3.ONE, .2)
			var b := _point(points[n], Vector3.ONE, .2)
			var c := _point(points[n + 1], Vector3.ONE, .2)
			var out := (c - a).cross(b - a).dot(a + b + c) > 0   # seen from outside, the points run clockwise
			made.append_array([points[0], points[n], points[n + 1]] if out else [points[0], points[n + 1], points[n]])
	return made


func _disc(pos: Vector3, r: float, depth: float, colour: String, side := false) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 24
	mesh.rings = 0
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = depth
	_part(mesh, pos, colour, Vector3(0, 0, PI/2) if side else Vector3(PI/2, 0, 0))


func _finish(parent: Node3D, title: String, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	_batch.index()
	part.mesh = _batch.commit()
	part.material_override = mat
	parent.add_child(part)
	_batch.clear()
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	return part


# The paint and the tyres. The town's weather settles on both (town/seasons/landscape.gd).
func finishes() -> Array[ShaderMaterial]:
	for paint: ShaderMaterial in [_material, _tyres]:
		paint.shader = FINISH
		paint.set_shader_parameter("srgb", false)
	_tyres.set_shader_parameter("tyre", true)
	return [_material, _tyres]


func build(parent: Node3D) -> void:
	finishes()
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	sprung = Node3D.new()
	sprung.name = "Sprung"
	parent.add_child(sprung)
	_shell()
	_cabin()
	_finish(sprung, "Coachwork", _material)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.52, 0.83, 0.97, 0.09)
	_box(0,1.15,-.79,1.58,.71,.006,BLUE,.68)
	_box(0,1.15,1.31,1.58,.71,.006,BLUE,-.68)
	for side: int in [-1,1]:
		_box(side*.805,1.15,.26,.006,.54,1.59,BLUE)
	_finish(sprung,"Glass",glass).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_controls(sprung)
	for z: float in [-1.39,1.39]:
		for side: int in [-1,1]:
			_wheel(parent,side,z)


func _shell() -> void:
	# Narrow the chassis at the axles for tyre clearance.
	_box(0,.29,0,1.30,.23,4.18,INK)
	_box(0,.292,0,1.77,.102,2.02,PAINT)
	_box(0,1.45,.26,1.67,.075,1.76,PAINT)
	_box(0,1.406,.26,1.58,.028,1.63,TAN)
	for side: int in [-1,1]:
		var s := float(side)
		_box(s*.843,.536,0,.084,.498,2.02,PAINT)
		_box(s*.845,.75,0,.09,.18,4.31,PAINT)
		_box(s*.825,.855,.26,.11,.05,2.64,INK)
		_box(0,.75,s*1.58,1.765,.18,1.15,PAINT)
		_box(0,.565,s*.981,1.59,.56,.078,INK)
		_box(0,.47,s*1.97,1.75,.45,.39,PAINT)
		_box(0,.38,s*2.19,1.82,.125,.12,STEEL)
		_box(0,.38,s*2.251,1.78,.045,.009,INK)
		_box(0,.54,s*2.175,.38,.126,.022,CREAM)
		_box(0,.855,s*1.60,1.71,.036,1.09,PAINT)
		_box(s*.81,1.16,-.79,.07,.75,.068,PAINT,.68)
		_box(s*.81,1.16,1.31,.11,.75,.114,PAINT,-.68)
		_box(s*.81,1.15,.252,.075,.56,.088,INK)
		_box(s*.85,.887,.26,.07,.023,2.61,STEEL)
		_box(s*.893,.706,0,.012,.025,4.21,CREAM)
		_box(s*.886,.34,0,.025,.059,2.01,EDGE)
		_box(s*.893,.54,.252,.008,.57,.012,EDGE)
		for z: float in [.10,.89]:
			_box(s*.90,.774,z,.03,.05,.173,EDGE)
			_box(s*.92,.78,z,.027,.026,.15,STEEL)
		_box(s*.90,.94,-.69,.22,.04,.05,INK)
		_box(s*1.0,.99,-.69,.185,.108,.068,PAINT)
		_box(s*1.0,.99,-.654,.166,.089,.01,INK)
		_box(s*1.0,.99,-.647,.149,.074,.008,BLUE)
		_box(s*.632,.658,-2.17,.432,.193,.036,INK)
		for dx: float in [-.09,.09]:
			_disc(Vector3(s*.632+dx,.66,-2.197),.079,.029,CREAM)
		_box(s*.633,.664,2.17,.41,.16,.033,EDGE)
		_box(s*.633,.671,2.191,.361,.095,.024,"ff5344")
		_box(s*.778,.511,-2.176,.148,.047,.03,"ffb745")
		_box(s*.32,.168,0,.097,.071,3.45,INK)
		_disc(Vector3(s*.56,.23,2.03),.039,.39,STEEL)
		_disc(Vector3(s*.56,.23,2.228),.03,.01,INK)
	_box(0,.681,-2.173,.785,.171,.035,INK)
	for i in 4:
		_box(0,.62+.04*i,-2.194,.752,.012,.012,STEEL)
	_disc(Vector3(0,.683,-2.21),.041,.024,EDGE)


func _cabin() -> void:
	_box(0,.36,0,1.60,.044,1.98,VINYL)
	_box(0,.46,.11,.18,.165,1.42,INK)
	_box(0,.54,.09,.172,.084,.47,TAN)
	_box(0,.638,-.082,.024,.15,.025,STEEL,.24)
	_box(0,.714,-.067,.055,.046,.072,INK)
	_box(0,.605,-.764,1.52,.43,.315,VINYL)
	_box(-.337,.463,-.577,.058,.132,.022,INK,-.27)
	_box(-.514,.47,-.567,.112,.067,.022,INK,-.27)
	_box(0,.505,.736,1.53,.238,.418,TAN)
	for side: int in [-1,1]:
		var x := side*.40
		_box(x,.461,.026,.622,.152,.444,VINYL)
		_box(x,.554,.026,.608,.062,.44,TAN)
		_box(x,.791,.277,.65,.553,.119,VINYL,-.12)
		for j in 6:
			_box(x+(j-2.5)*.091,.797,.21,.086,.401,.031,TAN,-.12)
		_box(x,1.12,.323,.354,.188,.136,TAN,-.12)
		_box(x,1.08,.239,.34,.113,.03,VINYL,-.12)
		_box(side*.795,.615,0,.072,.47,1.94,TAN)
		_box(side*.743,.751,-.104,.066,.07,.452,VINYL)
		_box(side*.756,.839,-.26,.02,.031,.122,STEEL)
		_box(x,1.355,-.51,.39,.102,.022,VINYL,.47)
	_box(0,.928,.975,1.48,.552,.166,VINYL,-.12)
	for i in 15:
		_box((i-7)*.095,1.02,.884,.087,.327,.029,TAN,-.12)
	_box(0,1.34,-.59,.026,.142,.028,INK,.52)
	_box(0,1.292,-.592,.271,.086,.037,INK)
	_box(0,1.292,-.572,.249,.066,.009,BLUE)
	_box(0,.889,-.773,1.524,.149,.419,VINYL)
	_box(0,.961,-.773,1.527,.032,.434,INK)
	_box(0,.919,-.556,1.45,.014,.012,STEEL)
	_box(.411,.901,-.55,.129,.021,.013,INK)
	_box(0,.887,-.514,.292,.199,.137,INK)
	_box(0,.922,-.442,.176,.046,.014,"376265")
	for i in 11:
		_box((i-5)*.014,.924,-.433,.003,.023 if i%2 else .013,.006,CREAM)
	for side: int in [-1,1]:
		_disc(Vector3(side*.115,.921,-.429),.021,.037,STEEL)
		for i in 5:
			_box(side*.635,.898+i*.011,-.546,.114,.005,.013,INK)
	for i in 6:
		_box((i-2.5)*.036,.866,-.436,.03,.026,.021,STEEL)
	_box(-.40,.999,-.631,.363,.111,.171,INK)
	_disc(Vector3(-.4,.996,-.54),.081,.022,STEEL)
	_disc(Vector3(-.4,.996,-.526),.074,.01,INK)
	for i in 13:
		var a := -2.15+i*4.3/12
		_box(-.4+.061*sin(a),.996+.061*cos(a),-.518,.004,.012,.006,CREAM,0,-a)


func _controls(parent: Node3D) -> void:
	_box(0,.031,0,.006,.064,.006,"ff6540")
	needle = _finish(parent,"Speed",_material)
	needle.position = Vector3(-.4,.996,-.508)
	needle.rotation.z = 2.15
	var rim := TorusMesh.new()
	rim.inner_radius = .154
	rim.outer_radius = .188
	rim.rings = 40
	rim.ring_segments = 10
	_part(rim,Vector3.ZERO,INK,Vector3(PI/2,0,0))
	_box(0,0,0,.334,.039,.023,INK)
	_box(0,-.097,0,.036,.123,.025,INK)
	_disc(Vector3.ZERO,.068,.059,VINYL)
	_disc(Vector3(0,0,.032),.04,.01,STEEL)
	_disc(Vector3(0,0,-.098),.038,.18,INK)
	steering = _finish(parent,"Steering",_material)
	steering.position = Vector3(-.4,.87,-.35)
	steering.rotation.x = -.33


func _wheel(parent: Node3D, side: int, z: float) -> void:
	_disc(Vector3.ZERO,.322,.19,INK,true)
	_disc(Vector3(side*.092,0,0),.222,.019,CREAM,true)
	_disc(Vector3(side*.101,0,0),.184,.021,STEEL,true)
	_disc(Vector3(side*.112,0,0),.084,.025,EDGE,true)
	for i in 8:
		var a := i*TAU/8
		_disc(Vector3(side*.111,.137*cos(a),.137*sin(a)),.021,.012,INK,true)
	var axle := Node3D.new()
	parent.add_child(axle)
	axle.position = Vector3(side*.781,.322,z)
	_finish(axle,"Wheel",_tyres)
	wheels.append(axle)


# Lean the body on its springs, about a line near the axles: nose up by x, right side up by z, radians.
func lean(tilt: Vector3) -> void:
	var middle := Vector3(0, .35, 0)
	var turned := Basis.from_euler(tilt)
	sprung.transform = Transform3D(turned, middle - turned * middle)


# Where each tyre meets the road. The tracks and the spray follow from that (lib/wheel_marks.gd).
func mark(at: Transform3D, marks: Node, speed: float, slip := 0.0, brakes := false) -> void:
	for axle in wheels:
		marks.roll(axle.get_instance_id(), at * Vector3(axle.position.x, 0, axle.position.z), .19, speed, slip, brakes)
