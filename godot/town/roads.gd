# Pavement is drawn in batches. The single slab under the roads and the
# walkable rooms share a grade, so a tire cannot catch a seam at a crossing.
extends Node3D

const Batch = preload("res://town/exteriors/batch.gd")
const G := -0.34
const ASPHALT := Color("#696b82")
const PATH := Color("#b1a49e")
const CURB := Color("#bcb8bc")
const GRASS := Color("#6bad5b")
const PALE := Color("#fff2c8")
const INK := Color("#322842")
const PAINT := Color("#ffca59")
var _road := Batch.new()
var _marks := Batch.new()
var _prop := Batch.new()
var _material := StandardMaterial3D.new()
var _solid := StaticBody3D.new()
var _wet := ShaderMaterial.new()


func setup(app: Node, roads: Dictionary, lots: Array) -> void:
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 1
	_wet.shader = preload("res://town/asphalt.gdshader")
	_solid.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	_solid.collision_mask = 0
	_solid.name = "Street walls"
	add_child(_solid)
	var xs: Array = roads.xs
	var zs: Array = roads.zs
	# Leave the stairwell and basement clear. The built porch covers the yard.
	_grass(-254, -164, 314, -18)
	_grass(-254, 14, 314, 342)
	_grass(-254, -18, -2.5, 14)
	_grass(17, -18, 314, 14)
	for i in xs.size():
		for j in zs.size():
			var x: float = xs[i]
			var z: float = zs[j]
			_square(_road, x, z, 7, 7, .007, ASPHALT)
			if j < zs.size() - 1:
				_stretch(x, z, zs[j + 1] - z, false)
			if i < xs.size() - 1:
				_stretch(z, x, xs[i + 1] - x, true)
			if i > 0 and j > 0 and i < xs.size() - 1 and j < zs.size() - 1:
				_street_sign(x + 5.5, z + 5.5, roads.streets[i], roads.avenues[j])
	for lot: Dictionary in lots:
		var r: Rect2 = lot.rect
		if not lot.special:
			_block(Vector3(r.get_center().x, G + lot.height * .5, r.get_center().y),
					Vector3(r.size.x, lot.height, r.size.y))
		if lot.id == "home" or lot.id == "plant-office":
			continue
		var a: Vector3 = lot.entry
		var end: float = lot.street - signf(lot.street - a.z) * 5.9
		var width := 2.8 if lot.special else 1.35
		_square(_marks, a.x, (end + a.z) * .5, width, absf(end - a.z), .012, PATH)
		if lot.special:
			# A little brass service cover at each named property.
			_square(_marks, a.x - 1.18, a.z + 1.2, .34, .23, .014, INK)
			_square(_marks, a.x - 1.18, a.z + 1.2, .30, .19, .015, PAINT)
	# Public paths between the opposite crosswalk and both sides of the square.
	_square(_marks, 6, 47.5, 3, 49.24, .013, PATH)
	_square(_marks, 8.95, 71.5, 8.9, 3, .013, PATH)
	_square(_marks, 12.0, 79.77, 2.3, 13.54, .013, PATH)
	_square(_marks, 8.0, 87.6, 10.3, 2.12, .012, PATH)
	_square(_marks, -128, -16, 2.75, 12, .012, PATH)
	# Commercial premises open onto a continuous forecourt, right up to the
	# rain channels. The narrow lane between the shops leads back to the green.
	_paving(-14.1, 27.3, 85, 89.10)
	_paving(91.35, 108.5, 4.0, 11.08)
	_square(_marks, 12.35, 79.0, 3.14, 11.98, .0135, Color("867a86"))
	# The west service wing at the tavern is set back from the main bar.
	for z: float in [78.0,84.4]:
		_block(Vector3(-1.39,G+1.36,z), Vector3(5.18,2.72,1.05))
	for x: float in [166,197]:
		var tower := CylinderShape3D.new()
		tower.radius = 8.45
		tower.height = 23.7
		_shape(tower, Vector3(x,G+11.85,105))
	for x: float in [-254,314]:
		_block(Vector3(x,1,89),Vector3(.3,3,506))
	for z: float in [-164,342]:
		_block(Vector3(30,1,z),Vector3(568,3,.3))
	_road.bake(self, "Street surface", _wet, 0)
	_marks.bake(self, "Walking paths", _material, 0)
	_prop.bake(self, "Street signs", _material, 0)
	_road = null
	_marks = null
	_prop = null
	app.weather.climate_changed.connect(_climate.bind(app.weather))
	_climate(app.weather)


func _paving(left: float, right: float, front: float, back: float) -> void:
	var cols := ceili((right-left)/1.70)
	var rows := ceili((back-front)/1.42)
	var w := (right-left)/cols
	var d := (back-front)/rows
	_square(_marks,(left+right)/2,(front+back)/2,right-left,back-front,.0131,Color("736a7c"))
	for j in rows:
		for i in cols:
			var x := left + w*(i+.5)
			var z := front + d*(j+.5)
			var variation := .028 * ((i*13 + j*7) % 4)
			_square(_marks,x,z,w-.018,d-.018,.0137,Color("ababbc").darkened(variation))
			_square(_marks,x,z+d*.5-.019,w-.024,.019,.0144,Color("bcb8b8"))


func _climate(weather: Node) -> void:
	_wet.set_shader_parameter("rain", 1.0 if weather.stormy() else .55 if weather.mode == "rain" else 0.0)
	_wet.set_shader_parameter("snow", .8 if weather.mode in Settings.SNOW_LEVELS else 0.0)


func _grass(x: float, z: float, x1: float, z1: float) -> void:
	_square(_marks, (x+x1)/2, (z+z1)/2, x1-x, z1-z, -.004, GRASS)


func _square(b: Batch, x: float, z: float, w: float, d: float, rise: float, color: Color) -> void:
	var p := Vector3(x - w * .5, G + rise, z - d * .5)
	var dx := Vector3(w,0,0)
	var dz := Vector3(0,0,d)
	b.face(p, p + dz, p + dz + dx, color, p + dx)


func _strip(b: Batch, hor: bool, at: float, along: float, w: float, length_m: float, h: float, color: Color) -> void:
	if hor:
		_square(b, along, at, length_m, w, h, color)
	else:
		_square(b, at, along, w, length_m, h, color)


func _stretch(line: float, start: float, length_m: float, hor: bool) -> void:
	var mid := start + length_m * .5
	_strip(_road, hor, line, mid, 7, length_m-7, .007, ASPHALT)
	var n := floori((length_m - 16.0)/5.0)
	for i in n:
		_strip(_marks, hor, line, mid + (i-(n-1)*.5)*5, .098, 2.55, .009, PAINT)
	for side: float in [-1.0,1.0]:
		var curb := line + side * 3.55
		_strip(_marks, hor, curb, mid, .10, length_m-7, .015, CURB)
		# Cap the eight-millimetre step. At grate height the player can
		# otherwise see the green lot through the edge of the road.
		var pos := Vector3(mid,G+.008,curb) if hor else Vector3(curb,G+.008,mid)
		var size := Vector3(length_m-7,.013,.101) if hor else Vector3(.101,.013,length_m-7)
		_marks.box(pos,size,CURB.darkened(.23))
		_strip(_marks, hor, line + side * 4.75, mid, 2.3, length_m-7, .012, PATH)
		var segments := floori((length_m - 12.0)/2.0)
		for j in segments:
			_strip(_marks, hor, line + side * 4.76, start+6+j*2, 2.27, .023, .013, CURB)
		for k in 10:
			_strip(_marks, hor, line+(k-4.5)*.66, mid + side * (length_m*.5 - 4.75), .34, 2, .010, PALE)
		_strip(_marks, hor, line + side * 1.74, mid + side*(length_m*.5 - 6.53), 3.1, .21, .009, PALE)


func _street_sign(x: float, z: float, street: String, avenue: String) -> void:
	_prop.frame = Transform3D(Basis.IDENTITY, Vector3(x, G, z))
	_prop.box(Vector3(0,1.37,0),Vector3(.075,2.74,.075),Color("#636172"))
	for side in 4:
		_prop.frame.basis = Basis(Vector3.UP, side * PI/2)
		var h := 2.67 if side%2 == 0 else 2.37
		if side < 2:
			_prop.box(Vector3(0,h,0),Vector3(1.95,.284,.068),INK)
		_prop.panel(0,h,.035,1.916,.25,PALE)
		_prop.panel(0,h,.036,1.88,.217,Color("#15786a"))
		_prop.lettering(avenue if side%2 == 0 else street,Vector3(0,h,.038),1.78,.172,Color.WHITE)
	_prop.frame = Transform3D.IDENTITY


func _shape(shape: Shape3D, at: Vector3) -> void:
	var child := CollisionShape3D.new()
	child.shape = shape
	child.position = at
	_solid.add_child(child)


func _block(at: Vector3, dimensions: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = dimensions
	_shape(box, at)
