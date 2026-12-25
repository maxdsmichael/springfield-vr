extends RefCounted
## From Summit Drive the pale towers sit behind two red reactor buildings.
## Measurements are relative to the occupied plant lot. The map and the
## plumes share these dimensions with the mesh.

const Solids := preload("res://town/exteriors/solids.gd")
const COURT := Rect2(-92, -157, 184, 111)
const TOWERS: Array[Vector2] = [Vector2(-39, -122), Vector2(39, -122)]
const HEIGHT := 96.0
const RADIUS := 27.5
const RIM := 21.0
const MARK := 66.0
const BLOCKS: Array[Rect2] = [Rect2(-38,-91,34,34), Rect2(4,-91,34,34)]
const REACTOR := Vector2(21,19)
const PUMP := Rect2(-73,-92,23,26)
const TANKS := Rect2(45,-86,31,18)
const RETURN_WING := Rect2(52,-68,21,14)
const GATE_X := -20.0

const INK := Color("282338")
const IRON := Color("434763")
const RAIL := Color("6e7290")
const STONE := Color("c4c4ce")
const ALLOY := Color("bdcad2")
const BLUE := Color("5450a8")
const TEAL := Color("65afb3")
const SEA := Color("367786")
const WALL := Color("a36ab0")
const TRIM := Color("653e74")
const ROOF := Color("be90c4")
const RED := Color("df6851")
const RED_EDGE := Color("9f3c3e")
const RED_INK := Color("5e2c3a")
const OCHRE := Color("e79441")
const SAND := Color("efbe85")
const GOLD := Color("ffce40")
const GLASS := Color("81bad2")
const LAMP := Color("ffe4a8")
const BEACON := Color("ff4334")

var _works := Solids.new()
var _near := Solids.new()
var _markers := Solids.new()
var _lights: Node3D
var _base: Transform3D


static func origin(lot: Dictionary) -> Vector3:
	var c := (lot.rect as Rect2).get_center()
	return Vector3(c.x, lot.floor, c.y)


func build(parent: Node3D, lot: Dictionary, paint: Material, lights: Node3D) -> void:
	_lights = lights
	_base = Transform3D(Basis.IDENTITY, origin(lot))
	# Turn both painted atoms slightly towards the approach.
	var tower := _tower()
	for p: Vector2 in TOWERS:
		_at(p.x, p.y, -signf(p.x) * .18)
		tower.stamp(_works)
		for i in 4:
			var arm := Vector3.BACK.rotated(Vector3.UP, TAU * i / 4.)
			_beacon(arm * (RIM - .62) + Vector3.UP * HEIGHT)
	_works.eave = _base.origin.y + .02
	_near.eave = _works.eave
	_feeds()
	for block: Rect2 in BLOCKS:
		_reactor(block)
	_pump_house()
	_tank_farm()
	_yard()
	var site := Node3D.new()
	site.name = "Power station"
	parent.add_child(site)
	_works.bake(site, "Generating station", paint, 0)
	_near.bake(site, "Switchyard fittings", paint, 115.)
	# Safety lamps remain visible across the valley, even in a power cut.
	# The windows and loading-bay lights are on the district's night circuit.
	var warning := StandardMaterial3D.new()
	warning.vertex_color_use_as_albedo = true
	warning.vertex_color_is_srgb = true
	warning.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_markers.bake(site, "Airway beacons", warning, 0, false)


func _at(x: float, z: float, yaw := 0.) -> void:
	_works.frame = _base * Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0., z))
	_near.frame = _works.frame
	_markers.frame = _works.frame


func _beacon(at: Vector3) -> void:
	_works.box(at + Vector3.UP * .19, Vector3(.75,.45,.75), INK)
	_markers.box(at + Vector3.UP * .67, Vector3(.61,.59,.61), BEACON)


# The waist is high and the mouth is a little narrower than the foot.
# The badge is projected onto exactly this curve.
static func _radius(y: float) -> float:
	var t := (y - 57.) / 57.
	return 16.8 + 9.32 * t * t


static func _tower() -> Solids:
	var t := Solids.new()
	# A pale shoe with a single dark seam around the whole base.
	var profile := [INK, Vector2(RADIUS, 0), Vector2(RADIUS,.56),
			ALLOY, Vector2(RADIUS,3.05), Color("e3e2e3"), Vector2(RADIUS-.46,3.36),
			Vector2(_radius(3.36)+.12,3.36), IRON, Vector2(_radius(3.78),3.78), STONE]
	for i in range(1, 23):
		var y := lerpf(3.78, HEIGHT - 1.12, i / 22.)
		profile.append(Vector2(_radius(y), y))
	profile.append_array([IRON, Vector2(RIM,HEIGHT-.75), ALLOY, Vector2(RIM,HEIGHT),
			Color(Color("efecdf"),.93), Vector2(RIM-1.11,HEIGHT), IRON, Vector2(RIM-1.38,HEIGHT-.42),
			INK, Vector2(RIM-2.,HEIGHT-6.), Vector2(0.,HEIGHT-6.)])
	t.turn(Vector3.ZERO, Vector3.UP, profile, 64)
	_atom(t)
	return t


static func _arc(p: Vector2, lift: float) -> Vector3:
	var r := _radius(p.y + MARK) + .065 + lift
	var angle := p.x / _radius(MARK)
	return Vector3(r * sin(angle), MARK + p.y, r * cos(angle))


static func _atom(t: Solids) -> void:
	# One upright orbit, two tilted. A line painted on the curved wall
	# keeps its weight even at a grazing angle from the service road.
	for orbit in 3:
		for j in 40:
			var a := Vector2.from_angle(TAU * j / 40.)
			var b := Vector2.from_angle(TAU * (j + 1) / 40.)
			var points := PackedVector3Array()
			for ray: Vector2 in [a, b]:
				for offset: float in [-.365, .365]:
					var xy := (ray * Vector2(3.04 + offset, 8.42 + offset)).rotated(PI * orbit / 3.)
					points.push_back(_arc(xy, orbit * .025))
			t.face(points[0], points[1], points[3], INK, points[2])
	for j in 24:
		var a := Vector2.from_angle(TAU * j / 24.)
		var b := Vector2.from_angle(TAU * (j + 1) / 24.)
		t.face(_arc(Vector2.ZERO, .10), _arc(a * 1.52, .10), _arc(b * 1.52, .10), INK)
		t.face(_arc(Vector2.ZERO, .15), _arc(a * .89, .15), _arc(b * .89, .15), Color("ede5d5"))


# Twin water mains round the feet, with a raised span and a saddle under each joint.
func _feeds() -> void:
	for side: int in [-1, 1]:
		_at(0., TOWERS[0].y)
		for row in 2:
			var y := 3.75 + 2.35 * row
			var x := side * (12. + row * 2.55)
			var path := Solids.bend([Vector3(side * 20., y, 1.), Vector3(x, y, 1.),
					Vector3(x, y, 32.)], 3.)
			_works.pipe(path, .98, .98, OCHRE if row else TEAL, 10)
			for z: float in [6., 14., 22.]:
				_works.strut(Vector3(x, y, z), Vector3(x, y, z + .58), 1.13, IRON, 10)
				_near.box(Vector3(x, y * .5, z + .29), Vector3(.68, y, .52), RAIL)


# Draw the daylight panes once. Only the lit ones go into the town's timed night batch.
func _window(x: float, y: float, z: float, width: float, h: float, bay: int) -> void:
	var dx := width * .5
	var dy := h * .5
	_works.panel(x, y, z, width, h, IRON)
	var w := dx - .16
	var v := dy - .16
	var face := z + .05
	_works.panel(x, y, face, w * 2., v * 2., GLASS if bay % 3 else ALLOY)
	if bay % 5 != 1:
		var tint := LAMP if bay % 4 else Color("b2dee5")
		_lights.highlight(_works.frame, Vector3(x - w, y - v, face + .05),
				Vector3(x + w, y - v, face + .05), Vector3(x + w, y + v, face + .05),
				Vector3(x - w, y + v, face + .05), tint)
	var bars := maxi(2, roundi(width / 1.45))
	for j in range(1, bars):
		_near.box(Vector3(x - dx + j * width / bars, y, z + .13), Vector3(.114, h, .11), IRON)
	if h > 2.:
		_near.box(Vector3(x, y + h * .18, z + .13), Vector3(width, .13, .12), IRON)


# The red vessels have flat ends and a barrel roof, like an upside-down U.
# Both rings and the narrow bevel follow that same contour over the crown.
func _reactor(block: Rect2) -> void:
	var c := block.get_center()
	var side := signf(c.x)
	_annex(block, 11.7, WALL, TRIM)
	var r := REACTOR.x * .5
	var d := REACTOR.y * .5
	var spring := 35.
	var foot := 11.82
	var edge := PackedVector2Array([Vector2(-r,foot),Vector2(r,foot)])
	for j in 21:
		edge.append(Vector2(0, spring) + Vector2.from_angle(PI * j / 20.) * r)
	var spine := Vector2(foot, spring)
	_works.raise(edge, spine, [RED_EDGE, Vector2(1.,-d), Vector2(0.,-d),
			Color(RED,.93), Vector2(0.,d-.49), RED_INK, Vector2(0.,d), Vector2(.043,d),
			RED_EDGE, Vector2(.064,d+.19), RED, Vector2(1.,d+.19)])
	for z in [-6., 4.8]:
		_works.raise(edge, spine, [RED_INK, Vector2(.01,z-.65), Vector2(-.034,z-.65),
				Color(RED_EDGE,.93), Vector2(-.061,z-.47), Vector2(-.061,z+.46),
				RED_INK, Vector2(-.05,z+.67), Vector2(.01,z+.67)])
	_works.box(Vector3(0,12.43,0),Vector3(22.95,1.17,20.86),RED_INK)
	_works.box(Vector3(0,13.15,0),Vector3(22.39,.45,20.41),RED_EDGE)
	# The short vent is offset from the seams. Its foot sits in the roof.
	_works.box(Vector3(0,spring+r+.69,-1.2),Vector3(4.3,2.14,3.16),RED_EDGE)
	_works.box(Vector3(0,spring+r+1.86,-1.2),Vector3(4.68,.38,3.49),RED_INK)
	_beacon(Vector3(0,spring+r+2.05,-1.2))
	for i in 3:
		var x := (i-1)*9.1
		_works.box(Vector3(x,12.22,13.18),Vector3(2.75,.64,2.48),TRIM)
		_works.box(Vector3(x,12.66,13.18),Vector3(3.04,.29,2.76),ROOF)
	# Conduits leave the crown's side of the roof, loop over the parapet
	# and drop down beside the roller door.
	for i in 2:
		var x := side * (11.65 + 1.56 * i)
		var y := 14.56 + .8 * i
		var z := 18.3 + .97 * i
		_works.pipe(Solids.bend([Vector3(x,11.8,9.), Vector3(x,y,9.),
				Vector3(x,y,z), Vector3(x,3.,z),Vector3(x,3.,16.)],1.09),.53,.53,RAIL,10)
		for h in [5.08,9.18]:
			_near.strut(Vector3(x,h,z),Vector3(x,h+.43,z),.66,IRON,10)
		_near.box(Vector3(x,9.3,(17.+z)*.5),Vector3(.54,.34,z-17.),IRON)
	_bay(0.,17.)


# The compound has a few broad washes of colour. Keep its dark bands,
# recessed upper windows and narrow doorways legible from the hillside.
func _annex(rect: Rect2, h: float, wall: Color, trim: Color) -> void:
	var c := rect.get_center()
	_at(c.x,c.y)
	var w := rect.size.x
	var d := rect.size.y
	_works.box(Vector3(0,h*.5,0),Vector3(w,h,d),wall)
	_works.box(Vector3(0,.42,0),Vector3(w+.32,.84,d+.32),trim)
	_works.box(Vector3(0,h-.28,0),Vector3(w+.59,.67,d+.59),trim)
	_works.box(Vector3(0,h+.12,0),Vector3(w+.44,.23,d+.44),wall.lightened(.17))
	for side in 4:
		_at(c.x,c.y,side*PI*.5)
		var width := w if side%2 == 0 else d
		var front := (d if side%2 == 0 else w)*.5
		var n := roundi(width/4.2)
		for i in n:
			var x := (i-(n-1)*.5)*width/n
			_window(x,h-3.45,front+.055,2.42,1.91,i+side)
		for s: int in [-1,1]:
			_works.box(Vector3(s*(width*.5-.39),h*.5,front),Vector3(.73,h,.49),trim)
		if side != 2:
			_door(-width*.5+2.44,front)
	_at(c.x,c.y)


func _pump_house() -> void:
	_annex(PUMP, 8.5, TEAL, SEA)
	# The green pump building has one broad drum with a mushroom cap.
	_works.turn(Vector3.ZERO, Vector3.UP, [SEA,Vector2(9.2,8.6),Vector2(9.2,10.1),
			TEAL,Vector2(8.73,10.45),Vector2(8.73,23.5),SEA,Vector2(9.2,23.8),
			Vector2(9.2,24.63),TEAL,Vector2(8.73,25.05),Vector2(7.61,26.36),
			Vector2(5.21,27.12),ALLOY,Vector2(3.1,27.12),Vector2(3.1,30.9),
			SEA,Vector2(2.7,31.5),TEAL,Vector2(1.4,31.5),Vector2(1.4,37.54),
			SEA,Vector2(2.94,37.54),Vector2(2.94,38.43),ALLOY,Vector2(2.91,38.43),
			Vector2(2.91,39.38),SEA,Vector2(1.2,39.38),Vector2(1.2,40.36),Vector2(0.,40.36)],32)
	_beacon(Vector3.UP*40.36)
	for s: int in [-1,1]:
		var x := 4.4*s
		_works.pipe(Solids.bend([Vector3(x,8.7,11.52),Vector3(x,22.3,11.52),
				Vector3(x,22.3,6.)],1.7),.91,.91,SEA,12)
		for y in [10.6,19.56]:
			_near.strut(Vector3(x,y,11.52),Vector3(x,y+.34,11.52),1.04,ALLOY,12)
	_works.box(Vector3(6.,.45,16.22),Vector3(6.1,.9,5.8),IRON)
	_works.turn(Vector3(6,0,16.22),Vector3.UP,[RAIL,Vector2(1.,.9),Vector2(1.,4.7),
			OCHRE,Vector2(2.45,4.7),Vector2(2.45,7.75),SAND,Vector2(2.64,7.75),
			Vector2(2.64,8.12),Vector2(.6,9.57),Vector2(0.,9.57)],16)


func _tank_farm() -> void:
	_annex(TANKS,10.,WALL,TRIM)
	for i in 3:
		var at := Vector3((i-1)*9.4,0.,0.)
		_works.turn(at,Vector3.UP,[TRIM,Vector2(4.15,10.1),Vector2(4.15,10.91),
				SAND,Vector2(3.97,10.91),Vector2(3.97,16.52),
				OCHRE,Vector2(4.26,16.52),Vector2(4.26,17.18),
				SAND,Vector2(.85,17.62),RAIL,Vector2(.85,17.9),Vector2(0.,17.9)],20)
		var down := at + Vector3.BACK * 3.97
		_near.strut(down + Vector3.UP*10.2, down + Vector3.UP*16.58,.18,IRON)
	# Tall blue shaft and a lower return in front of the end tank.
	_annex(RETURN_WING,7.4,BLUE,IRON)
	_works.box(Vector3(5.6,12.,.4),Vector3(7.,12.,9.), BLUE)
	_works.box(Vector3(5.6,18.,.4),Vector3(7.45,.57,9.25),INK)
	for i in 3:
		_window(5.6,9.03+3.24*i,4.96,4.79,1.86,i)
	_works.pipe(Solids.bend([Vector3(2.23,15.06,.69),Vector3(-6.3,15.06,.69),
			Vector3(-6.3,7.42,.69)],1.45),.81,.81,RAIL,12)


func _door(x: float, z: float) -> void:
	_near.box(Vector3(x, 1.26, z + .14), Vector3(1.42, 2.52, .28), INK)
	_near.panel(x, 1.21, z + .30, 1.24, 2.32, TEAL)
	_near.panel(x, 1.8, z + .32, .56, .65, GLASS)
	_near.box(Vector3(x + .4, 1.08, z + .37), Vector3(.22,.05,.14), ALLOY)


func _bay(x: float, z: float) -> void:
	_works.box(Vector3(x, 2.47, z + .18), Vector3(4.86,4.94,.42), INK)
	_works.panel(x, 2.39, z + .43, 4.4, 4.6, RAIL)
	_near.panel(x, 3.2, z + .47, 4.4, .52, INK)
	for j in 5:
		_near.panel(x + (j - 2) * .83, 3.2, z + .5, .65, .35, GLASS)
	for j in 10:
		if j != 7:
			_near.panel(x, .33 + j * .4, z + .45, 4.4, .055, IRON)
	for side: int in [-1,1]:
		_near.rod(Vector3(x + side * 2.51,.04,z + .88), Vector3(x + side * 2.51,1.26,z + .88), .115, GOLD)
		_near.strut(Vector3(x + side * 2.51,.88,z + .88), Vector3(x + side * 2.51,1.04,z + .88), .12, INK)


func _yard() -> void:
	_at(0., 0.)
	var middle := COURT.get_center()
	_works.box(Vector3(middle.x,-.19,middle.y), Vector3(COURT.size.x,.44,COURT.size.y), Color("938b91"))
	# A high pair of pipes bridge the space between the buildings on
	# either side. Leave the drive through the middle of the site clear.
	for side: int in [-1,1]:
		for i in 2:
			var z := -78.+4.*i
			var y := 5.75+i
			_works.strut(Vector3(37.*side,y,z),Vector3(52.*side,y,z),.83,RAIL,10)
			for x: float in [38.64,41.,44.42,49.32]:
				_near.strut(Vector3(x*side,y,z),Vector3((x+.37)*side,y,z),.98,IRON,10)
			_works.box(Vector3(41.2*side,(y-.78)*.5,z),Vector3(.62,y-.78,.75),IRON)
			_works.box(Vector3(41.2*side,y-.76,z),Vector3(1.5,.35,2.2),TEAL)
	# The fenced pad belongs to the works. Roads and the walkable
	# security entrance end on the other side of the approach.
	for s: int in [-1, 1]:
		_at(s * 91.56, middle.y, s * PI / 2.)
		_fence(-55., 55., false)
		_at(80. * s, -128.)
		_pylon(s)
	_at(0., COURT.position.y + .47, PI)
	_fence(-91.58, 91.58, false)
	_at(0., COURT.end.y - .55)
	_fence(-91.58, GATE_X - 4.27, true)
	_fence(GATE_X + 4.27, 91.58, true)
	_at(GATE_X, COURT.end.y - .55)
	_gate()
	_at(-77.,-56.)
	_switches(3)
	_at(83.,-56.)
	_switches(1)
	_apron()


func _fence(left: float, right: float, front: bool) -> void:
	var x := (left + right) * .5
	var w := right - left
	_works.box(Vector3(x,.5,0), Vector3(w,1.,.39), RAIL)
	_works.box(Vector3(x,2.34,0), Vector3(w,.18,.17), IRON)
	_works.box(Vector3(x, .92, 0), Vector3(w,.18,.46), ALLOY)
	var bays := ceili(w / 4.)
	for i in bays + 1:
		var a := lerpf(left, right, i / float(bays))
		_works.box(Vector3(a,1.29,0), Vector3(.16,2.58,.16), IRON)
		if front and i < bays:
			for j in 5:
				var b := a + (j + 1) * w / bays / 6.
				_near.panel(b, 1.62, 0, .072, 1.3, IRON)
			if i % 5 == 1:
				_works.box(Vector3(a,3.03,0), Vector3(.19,6.06,.21), RAIL)
				_works.box(Vector3(a,6.11,0), Vector3(1.43,.64,.47), IRON)
				_window(a,6.1,.26,1.42,.61,i - 1)


func _gate() -> void:
	# Only the employee entrance carries the name. The loading yard
	# is behind a pair of closed, cross-braced sliding gates.
	for s: int in [-1,1]:
		_works.box(Vector3(s*4.27,1.38,0),Vector3(.33,2.76,.41),IRON)
		_works.box(Vector3(s*2.05,1.24,-.05),Vector3(4.02,2.41,.23),SEA)
		_near.box(Vector3(s*.085,1.24,.07),Vector3(.16,2.5,.16),IRON)
		for y in [.14,2.42]:
			_works.box(Vector3(s*2.05,y,.05),Vector3(4.03,.14,.22),IRON)
		for j in 11:
			_near.panel(s*(.19+j*.36),1.26,.085,.068,2.19,TEAL)
		_near.strut(Vector3(.08*s,.19,.12),Vector3(s*4.,2.4,.12),.088,IRON)
		_near.box(Vector3(s*4.27,.68,0),Vector3(.68,1.36,.77),GOLD)
		for j in 3:
			_near.box(Vector3(s*4.27,.3+j*.36,0),Vector3(.69,.15,.79),INK)
	_near.box(Vector3(0.,1.37,.18),Vector3(.69,.26,.14),IRON)
	_near.box(Vector3(0.,1.21,.32),Vector3(.27,.3,.15),OCHRE)
	_near.box(Vector3(4.27,1.91,.4),Vector3(.52,.85,.22),INK)
	_near.panel(4.27,2.13,.52,.32,.21,BEACON)


func _switches(count: int) -> void:
	_works.box(Vector3(0.,.33,0.), Vector3(count * 8. - 1.,.66,10.), RAIL)
	for i in count:
		var x := (2 * i + 1 - count) * 4.
		_works.box(Vector3(x,2.58,0.), Vector3(5.44,4.1,5.94), TEAL)
		for j in 10:
			_near.box(Vector3(x - 2.4 + j * .53,2.35,3.12), Vector3(.2,3.11,.58), IRON)
		_works.box(Vector3(x,4.64,0.), Vector3(5.96,.37,6.3), IRON)
		for j in [-1,0,1]:
			var arm := Vector3(x + j * 1.7, 4.76, 1.)
			_works.strut(arm, arm + Vector3.UP * 2.41, .26, INK)
			for k in 5:
				_near.strut(arm + Vector3.UP * (.31 + .37*k), arm + Vector3.UP * (.51 + .37*k), .46, SAND, 8)
			_near.rod(arm + Vector3.UP * 2.34, arm + Vector3.UP * 2.62, .29, OCHRE)
		_works.rod(Vector3(x - 2.46,5.89,-1.69), Vector3(x + 2.46,5.89,-1.69), .73, ALLOY, 10)
		for s in [-1,1]:
			_near.box(Vector3(x + s * 1.36, 5.,-1.69), Vector3(.3,.91,.68), RAIL)


# Open steelwork on the outside of the pair leaves sky between the towers.
func _pylon(side: int) -> void:
	for i in 4:
		var a := Vector3(1.,0.,1.).rotated(Vector3.UP, PI * i / 2.)
		var b := a.rotated(Vector3.UP, PI / 2.)
		for j in 6:
			var foot := a * (3.75 - .45 * j) + Vector3.UP * (j * 5.)
			var head := a * (3.3 - .45 * j) + Vector3.UP * ((j + 1) * 5.)
			_works.strut(foot, head, .24, IRON, 4)
			_works.strut(foot, head + (b - a) * (3.3 - .45 * j), .17, IRON, 4)
			_works.strut(foot, foot + (b - a) * (3.75 - .45 * j), .14, RAIL, 4)
		_works.strut(a * 1.05 + Vector3.UP * 30., Vector3.UP * 34., .21, IRON, 4)
	for j in 3:
		var y := 29.54 - 4.72 * j
		var reach := 6.89 + 1.24 * j
		_works.box(Vector3(0,y,0), Vector3(reach * 2.,.43,1.), IRON)
		for s: int in [-1,1]:
			var end := Vector3(s * (reach - .35), y, 0.)
			_works.strut(Vector3(0,y - 3.,0.), end, .2, IRON, 4)
			_works.strut(end, end - Vector3.UP * 1.51, .25, OCHRE)
			# Wires at the outer end drop to the substation clear of the pump house.
			if side == s:
				var path := PackedVector3Array()
				for k in 11:
					var t := k / 10.
					var p := end.lerp(Vector3(s * (3. + (j - 1) * 1.7),7.32,73.), t)
					p.y -= 1.51 * (1. - t) + 3.8 * sin(PI * t)
					path.push_back(p)
				_works.pipe(path, .068, .068, INK, 4)


# The yellow lines stop at the shutters. Scuff the centre stripe where
# trucks turn into the bays, and leave a few drums against the wall.
func _apron() -> void:
	_near.frame = _base * Transform3D(Basis(Vector3.RIGHT, -PI / 2.), Vector3(0.,.035,0.))
	for block: Rect2 in BLOCKS:
		var x := block.get_center().x
		for s: int in [-1,1]:
			_near.panel(x+s*2.86,54.08,0.,.17,5.7,GOLD)
		_near.panel(x,51.3,0.,5.64,.17,GOLD)
	for j in 16:
		_near.panel(-44. + 5.*j,49.4,0.,2.06,.18,SAND)
	for x in [-77.,83.]:
		_near.panel(x,50.79,0.,7.68 if x > 0 else 23.68,.33,GOLD)
	_at(-13.6,-55.46)
	for p: Vector3 in [Vector3.ZERO,Vector3(1.11,0.,0.),Vector3(1.41,0.,1.03)]:
		_near.turn(p,Vector3.UP,[IRON,Vector2(.48,.03),Vector2(.48,.12),
				OCHRE,Vector2(.45,.12),Vector2(.45,.34),INK,Vector2(.47,.34),Vector2(.47,.41),
				GOLD,Vector2(.45,.41),Vector2(.45,1.),INK,Vector2(.47,1.),Vector2(.47,1.08),
				OCHRE,Vector2(.45,1.08),Vector2(.45,1.3),IRON,Vector2(.48,1.3),
				Vector2(.48,1.38),Vector2(0.,1.38)],12)
