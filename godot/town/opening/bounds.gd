extends RefCounted
## Town furniture shares the same placement frames as its visible meshes.

const Civic := preload("res://town/opening/civic.gd")

var _street: Node
var _origin: Vector3


func install(street: Node, lot: Dictionary) -> void:
	_street = street
	_origin = lot.entry
	if lot.id == "school":
		# The school spec supports the risers. Block the seated sections above
		# them and the conductor's desk, leaving the centre aisle clear.
		_origin = preload("res://town/opening/music.gd").ROOM.origin
		for side: int in [-1,1]:
			_box(side*2.105,.735,8.07,2.96,1.47,4.91)
		_box(0,.639,4.33,1.04,1.278,.58)
		return
	var r: Rect2 = lot.rect
	if lot.id == "row-03":
		_church()
		return
	if Civic.BAYS.has(lot.id):
		_civic(r.size.x, r.size.y, lot.height, Civic.BAYS[lot.id])
		return
	var t := .14
	var w := r.size.x
	var d := r.size.y
	var h := 3.47
	var y := 2.44
	_box(0, h + .1, -d/2, w, .2, d)
	_box(0, h/2, -d + t/2, w, h, t)
	_box(w/2 - t/2, h/2, -d/2, t, h, d)
	for side: int in [-1, 1]:
		_box(side*(w+2)/4, h/2, -t/2, w/2-1, h, t)
	_box(0, (h+y)/2, -t/2, 2, h-y, t)
	_box(-w/2+t/2, h/2, -d/2, t, h, d)
	_market()


func _box(x: float, y: float, z: float, w: float, h: float, d: float) -> void:
	_street._block(_origin + Vector3(x,y,z), Vector3(w,h,d))


func _market() -> void:
	for z: float in [-2.65, -5.24]:
		_box(-4.22, .47, z, 4.56, .94, 1.2)
		_box(-5.75, 1.48, z-.36, 1.4, 1.08, .38)
		_box(-4.455, 1.264, z-.30, .8, .648, .54)
		_box(-4.45, 1.798, z-.39, .086, .43, .086)
		_box(-4.45, 2.19, z-.39, .34, .36, .34)
		_box(-2.95, 1.244, z-.05, .051, .608, .051)
		_box(-2.95, 1.531, z-.05, .31, .166, .1)
		_box(-2.33, 1.17, z-.16, .58, .46, .69)
	_box(-4.23, 1.105, -2.422, .71, .33, .35)
	for x: float in [2.04, 4.8]:
		_box(x,.86,-4.5,.94,1.72,4.22)
	_box(7.29,.625,-4.5,.98,1.25,4.22)
	_box(0,1.18,-8.415,14.4,2.36,.89)


# Town Hall and the court house. One can climb the steps, stand between the columns and knock at the doors.
func _civic(w: float, d: float, h: float, bay: float) -> void:
	var back: float = Civic.SETBACK
	var ceiling: float = h - Civic.PORTICO
	var landing: float = Civic.FOOT - Civic.TREAD * (Civic.STEPS - 1)
	_box(0, h/2, -(d+back)/2, w, h, d-back)
	for side: int in [-1, 1]:
		_box(side*(w+bay)/4, h/2, -back/2, (w-bay)/2, h, back)
	_box(0, (h+ceiling)/2, -back/2, bay, h-ceiling, back)
	_box(0, Civic.PORCH/2, (landing-back)/2, bay, Civic.PORCH, back+landing)
	_box(0, 3.0, -2.55, 3.62, 3.9, .36)
	for x: float in Civic.columns(bay):
		_box(x, 1.24, Civic.COLUMN_Z, 1.08, .35, 1.08)
		_box(x, (ceiling+1.4)/2, Civic.COLUMN_Z, .76, ceiling-1.4, .76)
	# The body has no step-up, so the treads carry it on a slope along their edges.
	var slope := ConvexPolygonShape3D.new()
	var corners := PackedVector3Array()
	for side: int in [-1, 1]:
		for p: Vector2 in [Vector2(Civic.FOOT + Civic.TREAD, 0), Vector2(landing, Civic.PORCH), Vector2(landing, 0)]:
			corners.append(Vector3(side*bay/2, p.y, p.x))
	slope.points = corners
	_street._shape(slope, _origin)
	for side: int in [-1, 1]:
		var rail := ConvexPolygonShape3D.new()
		var line := PackedVector3Array()
		for p: Vector2 in [Vector2(.66, 0), Vector2(.66, .9), Vector2(-.86, Civic.PORCH), Vector2(-.86, 1.98)]:
			for x: float in [-.03, .03]:
				line.append(Vector3(side*Civic.RAIL + x, p.y, p.x))
		rail.points = line
		_street._shape(rail, _origin)


func _church() -> void:
	_box(0,.019,-7.5,12.84,.117,14.78)
	_box(0,.027,.191,3.46,.091,.644)
	_box(0,3.2,-14.914,13,6.4,.172)
	_box(0,4.972,0,2.63,2.85,.18)
	for s: int in [-1,1]:
		_box(s*1.804,1.931,1.782,.243,3.862,.266)
		_box(s*1.804,.4,1.782,.364,.8,.404)
		_box(s*6.416,3.2,-7.5,.168,6.4,15)
		_box(s*3.908,3.2,-.084,5.184,6.4,.168)
		_box(s*1.42,1.9,.064,.22,3.8,.47)
		for i in 7:
			var z := -2.251-i*1.264
			_box(s*3.336,.352,z,4.288,.549,.61)
			_box(s*3.336,.902,z+.313,4.25,.652,.223)
			for edge: int in [-1,1]:
				_box(s*3.336+edge*2.064,.552,z,.178,.954,.848)
		_box(s*1.821,.746,-12.971,.5,.74,.5)
		_box(-4.47+s*.56,.743,-13.354,.83,.713,.797)
		_box(-4.47+s*.56,1.447,-13.703,.83,.831,.111)
	_box(0,.172,-13.022,12.594,.216,3.741)
	_box(0,.322,-13.352,12.628,.134,2.997)
	_box(0,1.021,-12.678,1.372,1.289,.945)
	_box(4.577,2.05,-13.87,2.634,3.34,.672)
	_box(4.577,1.147,-13.069,1.45,.079,.526)
	for side: int in [-1,1]:
		_box(4.577+side*.682,.971,-13.051,.091,1.162,.476)
	_box(4.577,.7,-12.429,1.566,.63,.452)
	_box(-4.47,2.348,-14.16,1.391,3.87,.103)
	_box(0,2.68,-14.48,.219,4.54,.202)
	_box(0,1.623,-12.678,1.627,.225,.921)
