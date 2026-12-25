# Static landmarks. Coordinates are metres above the street plan's common grade.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const Flora := preload("res://town/flora/flora.gd")
const Foundry := preload("res://town/parks/foundry.gd")      # the school hangs its swings and bends its sheets like the park
const Solids := preload("res://town/exteriors/solids.gd")
const IRON := Color("313744")
const GOLD := Color("efb34f")
const STONE := Color("e4bf89")
const TRIM := Color("fcdfae")
const SLATE := Color("396861")
const GLASS := Color(.55,.79,.9,.12)
const CREAM := Color("fff4cd")
const RED := Color("c24d40")
const BLUE := Color("3177a4")
const STEEL := Color("96b2b9")
const RUBBER := Color("46465a")
const ORANGE := Color("ed8d36")

# What is not in a table stays plain on purpose: walls, signs, paving, hedges, lamps.
const MADE_ESTATE := {
	STONE: "stone", TRIM: "stone", IRON: "iron", GOLD: "brass", SLATE: "painted_metal",
	Color("704831"): "bark/y", Color("72533e"): "bark/y", Color("74513d"): "bark/y",      # the stems of the topiary
}
const MADE_PLINTH := {STONE: "stone", TRIM: "stone", SLATE: "stone", CREAM: "stone", GOLD: "brass"}
# Green bronze is dull like a casting. The other rings are gilded.
const MADE_RINGS := {SLATE: "iron", GOLD: "brass", Color("ed9b34"): "brass", Color("a06a36"): "brass", Color("ffc13d"): "brass"}
const MADE_BOOTH := {SLATE: "painted_metal", BLUE: "painted_metal", CREAM: "painted_wood", GOLD: "brass"}
# On the guard's desk: a radio, a logbook, a thermos, and the chair behind it.
const MADE_DESK := {IRON: "dull_plastic", STEEL: "steel", RED: "painted_metal", BLUE: "card", CREAM: "paper",
	RUBBER: "vinyl", SLATE: "vinyl"}
const MADE_PLAY := {RED: "painted_metal", BLUE: "painted_metal", GOLD: "painted_metal", CREAM: "painted_metal",
	STEEL: "steel", RUBBER: "rubber", IRON: "iron", Color("4c7a5c"): "painted_metal"}
const MADE_BENCH := {STONE: "timber", SLATE: "iron"}      # as every other bench in town
const MADE_PLANT := {IRON: "iron", STEEL: "galvanised", ORANGE: "painted_metal", BLUE: "painted_metal",
	RED: "painted_metal", CREAM: "painted_metal"}
const MADE_FOOTING := {STEEL: "concrete"}      # under a post

var _mesh: Batch
var _glass: Batch
var _solid: StaticBody3D
var _green := Flora.Planter.new()


func setup(app: Node, lots: Array) -> void:
	for lot: Dictionary in lots:
		if lot.id not in ["school", "plant", "mansion"]:
			continue
		_solid = StaticBody3D.new()
		_solid.name = str(lot.id) + " grounds"
		_solid.position.y = lot.floor
		_solid.collision_layer = Layers.WORLD | Layers.HAND_WORLD
		add_child(_solid)
		_mesh = Batch.new()
		_glass = Batch.new()
		match lot.id:
			"school": _playground()
			"plant":
				# The drawing and the guard booth colliders move as one.
				_solid.position.z = lot.entry.z - 156.0
				_works(lot.outlet.x)
			"mansion": _estate(lot.outlet.x)
		_mesh.bake(_solid, "Grounds", app.landscape.outdoors, 150)
		_glass.bake(_solid, "Booth glass", app.shells.lights.glazing, 150)
	_green.finish(self, "Formal planting", 0.0)
	_green = null
	_mesh = null
	_glass = null


func _block(center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.transform = Transform3D(basis, center)
	_solid.add_child(collider)


func _box(x: float, y: float, z: float, w: float, h: float, d: float, tint: Color,
		solid := false) -> void:
	var at := Vector3(x, y, z)
	var size := Vector3(w, h, d)
	_mesh.box(at, size, tint)
	if solid:
		_block(at, size)


func _beam(a: Vector3, b: Vector3, width: float, depth: float, tint: Color,
		solid := false, round_bar := false, taper := 1.0) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < .99 else Vector3.RIGHT).normalized()
	var basis := Basis(x, y, x.cross(y))
	var center := (a + b) * .5
	var size := Vector3(width, a.distance_to(b), depth)
	if solid:
		_block(center, size, basis)
	if not round_bar:
		_mesh.frame = Transform3D(basis, center)
		_mesh.box(Vector3.ZERO, size, tint)
		_mesh.frame = Transform3D.IDENTITY
		return
	var p := basis.x * width * .5
	for i in range(1, 9):
		var angle := i * TAU / 8
		var q := (cos(angle) * basis.x * width + sin(angle) * basis.z * depth) * .5
		_mesh.face(a + p, b + p * taper, b + q * taper, tint, a + q)
		_mesh.face(a, a + p, a + q, tint)
		_mesh.face(b, b + q * taper, b + p * taper, tint)
		p = q


func _post(x: float, z: float, y: float, h: float, diameter: float, tint: Color,
		taper := 1.0, solid := false) -> void:
	_beam(Vector3(x,y,z), Vector3(x,y+h,z), diameter, diameter, tint, solid, true, taper)


func _sign(words: String, x: float, y: float, z: float, w: float, h: float,
		paint: Color, ink: Color) -> void:
	var others := _mesh.made
	_mesh.made = {}
	_box(x,y,z,w,h,.075,ink)
	_box(x,y,z+.04,w-.09,h-.09,.026,paint)
	_mesh.lettering(words, Vector3(x,y,z+.058), w-.23, h-.18, ink)
	_mesh.made = others


func _estate(drain: float) -> void:
	_mesh.made = MADE_ESTATE
	# Leave an inspection gap above the underground run in the west section.
	_rail(-153,-77,drain-.84,-77)
	_rail(drain+.84,-77,-128.67,-77)
	_rail(-121.33,-77,-100,-77)
	_rail(-153,-77,-153,-120)
	_rail(-100,-77,-100,-120)
	_rail(-153,-120,-100,-120)
	for side: int in [-1,1]:
		var x := -125 + 3.65 * side
		_box(x,1.52,-77,.85,3.04,.85,STONE,true)
		for y: float in [.17, .42, 2.51, 2.87, 3.09]:
			_box(x,y,-77,1.03,.12,1.03,TRIM)
		_post(x,-77,3.15,.16,.60,IRON,.61)
		_post(x,-77,3.31,.43,.35,CREAM,1.32)
		_post(x,-77,3.74,.23,.64,SLATE,.08)
		_sign("B",x,1.93,-76.54,.53,.68,SLATE,GOLD)
		# Twin wrought-iron leaves held open inside their piers.
		var hinge := x-side*.53
		_block(Vector3(hinge,1.35,-78.69),Vector3(.12,2.59,2.94))
		for y: float in [.21,.38,1.95]:
			_box(hinge,y,-78.69,.11,.095,2.94,IRON)
		for i in 14:
			var z := -77.28-i*.216
			var top := 2.25+.61*pow(float(i)/13,2)
			_box(hinge,(top+.18)/2,z,.048,top-.18,.052,IRON)
			_post(hinge,z,top,.16,.113,GOLD,.035)
			_post(hinge,z,1.77,.082,.088,GOLD)
		for j in 4:
			var z := -77.57-j*.71
			for dz: float in [-.30,.30]:
				for dy: float in [-.50,.50]:
					_beam(Vector3(hinge,1.13,z+dz),Vector3(hinge,1.13+dy,z),.04,.042,GOLD)
		for z: float in [-81.5,-83.75]:
			_topiary(-125 + 5.2*side,z)
		_box(-125+16.8*side,.36,-93,1.75,.72,21,Color("396747"),true)
		for i in 8:
			_post(-125+16.8*side,-102+i*2.6,.7,.66,1.73,Color("568557"),.78)
	_booth(-117,-80.25,SLATE,STONE,"ESTATE SECURITY")
	_sign("BURNS MANOR",-132.14,1.37,-76.66,4.86,1.02,SLATE,GOLD)
	_rear_garden()


# The gallery and its central pane look due north along x = -125.
# Keep the middle open above the armillary so the peaks are still visible.
func _rear_garden() -> void:
	var center := Vector3(-125, 0, -111)
	# Tile the whole crossing, including its compass rose, on one plane.
	# The gravel arms end exactly at the four sides of the tiled square.
	for side: float in [-1, 1]:
		_walk(-125, -111 + side * 4.6, 1.9, 4.6)
		_walk(-125 + side * 8.05, -111, 11.5, 1.9)
		for sign_z: float in [-1, 1]:
			_parterre(center, side, sign_z)
			var pot := center + Vector3(side * 10, 0, sign_z * 2.25)
			_post(pot.x, pot.z, 0, .59, .71, STONE, 1.32)
			_post(pot.x, pot.z, .53, .15, 1.08, TRIM)
			_post(pot.x, pot.z, .62, .74, .18, Color("704831"))
			_plant(&"topiary", pot + Vector3.UP * .64, 1.15, 0)
			_block(pot + Vector3.UP * 1.04, Vector3(.73, 2.08, .73))
			_cypress(-125 + side * 12.17, -111 + sign_z * 4.63, 5.3)
		_cypress(-125 + side * 4.94, -116.81, 6.85)
		_cypress(-125 + side * 2.71, -116.85, 4.16)
		_cypress(-125 + side * 7.17, -116.66, 5.62)
	_mesh.made = {}      # The compass rose is paving.
	var rose := center + Vector3.UP * .018
	for i in 16:
		var a := Vector3.BACK.rotated(Vector3.UP, i * TAU / 16)
		var b := Vector3.BACK.rotated(Vector3.UP, (i + 1) * TAU / 16)
		var p := rose + a * (2.3 / maxf(absf(a.x), absf(a.z)))
		var q := rose + b * (2.3 / maxf(absf(b.x), absf(b.z)))
		var u := rose + a * (1.16 if i % 2 else 2.01)
		var v := rose + b * (2.01 if i % 2 else 1.16)
		_mesh.face(rose, u, v, SLATE if i % 2 else Color("678e85"))
		_mesh.face(u, rose + a * 2.12, rose + b * 2.12, CREAM, v)
		_mesh.face(rose + a * 2.12, p, q, Color("b37655"), rose + b * 2.12)
	_armillary(center)


func _walk(x: float, z: float, width: float, depth: float) -> void:
	var right := Vector3.RIGHT * width
	var back := Vector3.BACK * depth
	var a := Vector3(x, .018, z) - (right + back) / 2
	var crosswise := width > depth
	var across := back if crosswise else right
	var run := right if crosswise else back
	for i in 3:
		var lo: float = [0, .085, .915][i]
		var hi: float = [.085, .915, 1][i]
		var p := a + across * lo
		var q := a + across * hi
		var color := Color("efd09f") if i == 1 else Color("b37655")
		if crosswise:
			_mesh.face(p, q, q + run, color, p + run)
		else:
			_mesh.face(p, p + run, q + run, color, q)


# A continuous clipped box hedge around each bed. Chamfer the inside
# corner to follow the paving and leave generous space around the plinth.
func _parterre(center: Vector3, sx: float, sz: float) -> void:
	var outline := PackedVector2Array([
		Vector2(1.32, 2.66), Vector2(1.32, 5.29), Vector2(7.87, 5.29),
		Vector2(7.87, 1.32), Vector2(2.66, 1.32)])
	if sx * sz < 0:
		outline.reverse()
	var mirror := Vector3(sx, 1, sz)
	var middle := center + Vector3(4.595, 0, 3.305) * mirror
	var hedge := Color("2d6746")
	var leaf := Color("65954c")
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i+1) % outline.size()]
		var p := center + Vector3(a.x, 0, a.y) * mirror
		var q := center + Vector3(b.x, 0, b.y) * mirror
		var u := p + Vector3.UP * .34
		var v := q + Vector3.UP * .34
		var r := middle + (p - middle) * Vector3(.88, 0, .80) + Vector3.UP * .41
		var s := middle + (q - middle) * Vector3(.88, 0, .80) + Vector3.UP * .41
		_mesh.face(p, q, v, hedge, u)
		_mesh.face(u, v, s, leaf, r)
		_mesh.face(r, s, middle + Vector3.UP * .31, Color("3a7046"))
	# The collision follows the planted area, leaving the diagonal corner free.
	_block(center + Vector3(5.265, .185, 3.305) * mirror, Vector3(5.21, .37, 3.97))
	_block(center + Vector3(1.99, .185, 3.975) * mirror, Vector3(1.34, .37, 2.63))
	for i in 14:
		var angle := TAU * i / 14
		_plant(&"tulip" if i % 3 else &"daisy", Vector3(middle.x + sx * 2.5 * cos(angle), .33, middle.z + sz * 1.2 * sin(angle)),
				1.25, 5 if sz > 0 else 4)
	_post(middle.x, middle.z, .26, .39, .165, Color("74513d"))
	_plant(&"topiary", middle + Vector3.UP * .38, .98, 0)


func _cypress(x: float, z: float, height: float) -> void:
	var seed := absi(hash(Vector2(x, z)))
	var plant := Flora.tree(&"cypress", seed, 1.0)
	_plant(&"cypress", Vector3(x, 0, z), height * 1.12 / plant.height, seed)
	_block(Vector3(x, height * .28, z), Vector3(height * .147, height * .56, height * .147))


func _plant(kind: StringName, at: Vector3, size: float, seed: int) -> void:
	_green.add(kind, at + Vector3.UP * _solid.position.y, float(seed % 63) * .1, size, seed)


# A smooth oval with a lighter upper shoulder and a dark, tucked underside.
func _crown(center: Vector3, radius: float, rise: float, color: Color, sides: int) -> void:
	sides = maxi(sides, 12)
	var tints := [color.darkened(.17), color.darkened(.17), color, color, color.lightened(.14), color.lightened(.14)]
	for i in sides:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / sides) * radius
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i+1) / sides) * radius
		for j in 6:
			var lo := (j - 3) * PI / 6
			var hi := lo + PI / 6
			var foot := center + Vector3.UP * rise * sin(lo)
			var top := center + Vector3.UP * rise * sin(hi)
			if j == 0:
				_mesh.face(foot, top + b * cos(hi), top + a * cos(hi), tints[j])
			elif j == 5:
				_mesh.face(foot + a * cos(lo), foot + b * cos(lo), top, tints[j])
			else:
				_mesh.face(foot + a * cos(lo), foot + b * cos(lo), top + b * cos(hi), tints[j], top + a * cos(hi))


func _armillary(base: Vector3) -> void:
	# A stepped sandstone plinth with a turned bronze seat. Share each
	# profile edge rather than stacking independently capped cylinders.
	var profile := PackedVector2Array([
		Vector2(.92, 0), Vector2(.92, .19), Vector2(.78, .26), Vector2(.78, .39),
		Vector2(.53, .52), Vector2(.43, 1.07), Vector2(.63, 1.17), Vector2(.63, 1.29),
		Vector2(.33, 1.29), Vector2(.23, 1.49), Vector2(0, 1.49)])
	_mesh.made = MADE_PLINTH
	var finishes := [STONE, TRIM, SLATE, TRIM, STONE, TRIM, CREAM, STONE, SLATE, GOLD]
	for i in 12:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / 12)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i+1) / 12)
		for j in finishes.size():
			var start := profile[j]
			var end := profile[j+1]
			var p := base + Vector3.UP * start.y
			var q := base + Vector3.UP * end.y
			if end.x == 0:
				_mesh.face(p + a * start.x, p + b * start.x, q, finishes[j])
			else:
				_mesh.face(p + a * start.x, p + b * start.x, q + b * end.x,
						finishes[j], q + a * end.x)
	_block(base + Vector3.UP * .24, Vector3(1.49, .48, 1.49))
	_block(base + Vector3.UP * .91, Vector3(.94, .86, .94))
	var hub := base + Vector3.UP * 2.65
	var axis := Vector3(.56, .82, .11).normalized()
	var across := axis.cross(Vector3.BACK).normalized()
	var bronze := Color("a06a36")
	_mesh.made = MADE_RINGS
	_orbit(hub, Vector3.RIGHT, Vector3.UP, 1.27, .132, SLATE)
	_orbit(hub, axis, across.rotated(axis, 1.13), 1.14, .093, GOLD)
	_orbit(hub, across, axis.cross(across), 1.25, .122, Color("ed9b34"))
	_beam(hub - axis * 1.55, hub + axis * 1.54, .091, .091, bronze, false, true)
	_beam(hub + axis * 1.51, hub + axis * 1.95, .31, .31, GOLD, false, true, .025)
	_crown(hub - axis * 1.51, .157, .16, GOLD, 8)
	_crown(hub, .392, .398, Color("ffc13d"), 12)
	# Keep collision on the lower arc, out of the open centre.
	_block(base + Vector3.UP * 1.47, Vector3(1.32, .32, .19))
	for side: float in [-1, 1]:
		_block(hub + Vector3(side * 1.16, -.34, 0), Vector3(.19, 1.57, .18))


func _orbit(hub: Vector3, u: Vector3, v: Vector3, radius: float, width: float, tint: Color) -> void:
	var half_depth := u.cross(v) * .052
	for i in 32:
		var t := i * TAU / 32
		var theta := (i+1) * TAU / 32
		var a := u * cos(t) + v * sin(t)
		var b := u * cos(theta) + v * sin(theta)
		var p := hub + a * radius
		var q := hub + b * radius
		var r := q - b * width
		var s := p - a * width
		_mesh.face(p+half_depth, q+half_depth, r+half_depth, tint, s+half_depth)
		_mesh.face(s-half_depth, r-half_depth, q-half_depth, tint, p-half_depth)
		_mesh.face(p-half_depth, q-half_depth, q+half_depth, tint.lightened(.21), p+half_depth)
		_mesh.face(r-half_depth, s-half_depth, s+half_depth, tint.darkened(.29), r+half_depth)


func _topiary(x: float, z: float) -> void:
	_post(x,z,0,.52,.64,STONE,1.43,true)
	_post(x,z,.5,.13,1.0,TRIM)
	_post(x,z,.63,.49,.15,Color("72533e"))
	_plant(&"topiary", Vector3(x, .60, z), 1.08, 0)
	_block(Vector3(x, 1.5, z), Vector3(.9, 1.7, .9))


func _rail(x: float, z: float, ex: float, ez: float) -> void:
	var a := Vector3(x,0,z)
	var run := Vector3(ex-x,0,ez-z)
	var bays := ceili(run.length()/4.8)
	_beam(a+Vector3.UP*.23,a+run+Vector3.UP*.23,.43,.43,STONE)
	_beam(a+Vector3.UP*1.07,a+run+Vector3.UP*1.07,.23,.23,IRON)
	_beam(a+Vector3.UP*1.89,a+run+Vector3.UP*1.89,.082,.082,IRON)
	_block(a+run*.5+Vector3.UP*1.07,run.abs()+Vector3(.32,2.14,.32))
	for i in bays:
		var base := a + run * i / bays
		_box(base.x,1.15,base.z,.49,2.30,.49,STONE)
		_box(base.x,2.31,base.z,.64,.15,.64,TRIM)
		for j in 12:
			var p := base + run * (j+.5)/(12*bays)
			_box(p.x,1.23,p.z,.049,1.66,.049,IRON)
			_post(p.x,p.z,2.06,.15,.111,GOLD,.035)


func _booth(x: float, z: float, trim: Color, wall: Color, label: String) -> void:
	# The locked hut keeps its original collision envelope.
	_block(Vector3(x,1.37,z),Vector3(3.08,2.74,2.55))
	var others := _mesh.made
	_mesh.made = MADE_BOOTH
	_box(x,.575,z,3.08,1.15,2.55,wall)
	_box(x,2.48,z,3.08,.40,2.55,wall)
	_box(x,.16,z,3.18,.32,2.65,trim)
	_box(x,2.29,z,3.23,.15,2.74,trim)
	for side: int in [-1,1]:
		_glass.panel(x,1.71,z+side*1.26,3,1.06,GLASS)
		var edge := Vector3(x+side*1.5,1.18,z-1.26)
		var along := Vector3(0,0,2.52)
		var up := Vector3(0,1.06,0)
		_glass.face(edge,edge+along,edge+along+up,GLASS,edge+up)
		_box(x+side*1.5,1.71,z,.088,1.08,.071,trim)
		for corner: int in [-1,1]:
			_box(x+corner*1.5,1.71,z+side*1.26,.17,1.12,.17,trim)
			_box(x+corner*.52,1.71,z+side*1.26,.065,1.07,.09,trim)
	_box(x,1.15,z,3.35,.108,2.86,CREAM)
	_box(x,2.76,z,3.57,.24,3.01,trim)
	_box(x,2.92,z,3.32,.094,2.79,wall)
	_box(x,1.07,z-1.39,.84,2.14,.074,trim)
	_box(x-.27,1.05,z-1.46,.15,.055,.081,GOLD)
	if not label.is_empty():
		_sign(label,x,.73,z+1.30,2.63,.56,trim,CREAM)
	# The sill doubles as the guard's desk. A radio, logbook and thermos
	# give a sense of depth even when looking straight through the hut.
	_mesh.made = MADE_DESK
	_box(x-.63,1.34,z+.93,.46,.272,.18,IRON)
	_box(x-.63,1.384,z+1.025,.39,.098,.018,STEEL)
	_box(x-.49,1.388,z+1.038,.014,.076,.012,RED)
	_post(x-.80,z+.92,1.47,.31,.019,IRON)
	_box(x+.07,1.221,z+.89,.46,.034,.33,BLUE)
	_box(x+.08,1.244,z+.89,.42,.012,.31,CREAM)
	_box(x+.08,1.254,z+.89,.012,.01,.31,IRON)
	_post(x+.74,z+.94,1.204,.32,.126,RED)
	_post(x+.74,z+.94,1.524,.055,.122,STEEL)
	_box(x-.24,1.45,z-.48,.51,.48,.12,RUBBER)
	_box(x-.24,1.46,z-.405,.46,.39,.045,SLATE)
	_mesh.made = {}      # the lamp over it
	_box(x,2.16,z+.12,1.06,.11,.29,IRON)
	_box(x,2.098,z+.12,.99,.045,.22,CREAM)
	_mesh.made = others


func _playground() -> void:
	# Two separate play pads, clear of the through path between school and street.
	_box(-138,.009,-25,12,.018,17,Color("ae7861"))
	_box(-118,.009,-25,12,.018,17,Color("598b87"))
	var bench := _draw_bench()
	for x: float in [-138,-118]:
		for s: int in [-1,1]:
			_box(x+s*5.72,.023,-25,.078,.008,16.265,CREAM)
			_box(x,.023,-25+s*8.17,11.42,.008,.075,CREAM)
		_bench(bench,x,-35.32)
		_bench(bench,x,-15.1)
	_mesh.made = MADE_PLAY
	# Climbing frame with alternating blue and yellow horizontal tubes. Every crossing sits in a round clamp.
	var play := Solids.new()
	play.made = MADE_PLAY
	var foot := _turned(Vector3.UP,[RUBBER,Vector2(.076,0),Vector2(.076,.045),Vector2(.066,.07),Vector2(.0355,.09)],16)
	var cap := _turned(Vector3.UP,[CREAM,Vector2(.0355,0),Vector2(.0475,.005),Vector2(.0475,.03),Vector2(.036,.055),Vector2(.019,.067),Vector2(0,.07)],16)
	var joint := _turned(Vector3.UP,[STEEL,Vector2(.0355,-.038),Vector2(.0475,-.031),Vector2(.0475,.031),Vector2(.0355,.038)],16)
	var gold := _turned(Vector3.RIGHT,[GOLD,Vector2(.0225,.03),Vector2(.0225,.91)],12)
	var blue := _turned(Vector3.BACK,[BLUE,Vector2(.0225,.03),Vector2(.0225,.91)],12)
	for i in 5:
		for j in 4:
			var x := -141.8 + i*.94
			var z := -23.0 + j*.94
			var h := 2.12 if i in [1,2,3] and j in [1,2] else 1.1
			play.strut(Vector3(x,0,z),Vector3(x,h,z),.0355,RED,16)
			_block(Vector3(x,h*.5,z),Vector3(.071,h,.071))
			foot.stamp(_mesh,Transform3D(Basis.IDENTITY,Vector3(x,0,z)))
			cap.stamp(_mesh,Transform3D(Basis.IDENTITY,Vector3(x,h-.045,z)))
			for k in (4 if h > 2 else 2):
				var y := .51*(k+1)
				var at := Transform3D(Basis.IDENTITY,Vector3(x,y,z))
				joint.stamp(_mesh,at)
				if i < 4 and (k < 2 or i in [1,2]):
					gold.stamp(_mesh,at)
					_block(Vector3(x+.47,y,z),Vector3(.94,.054,.054))
				if j < 3 and (k < 2 or j == 1):
					blue.stamp(_mesh,at)
					_block(Vector3(x,y,z+.47),Vector3(.054,.054,.94))
	_slide(-135,-29)
	# Double swing frame. A sleeve holds the legs to the beam on either side.
	for x: float in [-121.4,-115.6]:
		for s: int in [-1,1]:
			var low := Vector3(x,0,-28+s*1.44)
			play.strut(low,Vector3(x,2.84,-28),.057,BLUE,16)
			_bar(low,Vector3(x,2.86,-28),.114)
			# The leg leans out of the middle of its foot, so the foot needs a closed top.
			play.turn(low,Vector3.UP,[STEEL,Vector2(.115,0),Vector2(.115,.08),Vector2(.1,.115),Vector2(.05,.13),Vector2(0,.13)],16)
		play.strut(Vector3(x,.94,-28.98),Vector3(x,.94,-27.02),.045,GOLD,14)
		_block(Vector3(x,.94,-28),Vector3(.089,.093,1.96))
		play.turn(Vector3(x-.11,2.84,-28),Vector3.RIGHT,[STEEL,Vector2(.064,0),Vector2(.079,.012),Vector2(.079,.208),Vector2(.064,.22)],16)
	play.turn(Vector3(-121.59,2.84,-28),Vector3.RIGHT,[RED,Vector2.ZERO,Vector2(.036,.008),Vector2(.056,.028),Vector2(.065,.06),
		Vector2(.065,6.12),Vector2(.056,6.152),Vector2(.036,6.172),Vector2(0,6.18)],16)
	_block(Vector3(-118.5,2.84,-28),Vector3(6.18,.13,.14))
	play.stamp(_mesh)
	var swing := Solids.new()
	swing.made = MADE_PLAY
	Foundry.swing(swing,.165,.42,Solids.flow([Vector3(-.305,-2.29,0),Vector3(-.2,-2.35,0),Vector3(0,-2.36,0),
		Vector3(.2,-2.35,0),Vector3(.305,-2.29,0)],4),.28,RUBBER,STEEL,RUBBER)
	_mesh.edge = .014      # for the blocks that the hooks come out of
	for x: float in [-120.02,-116.98]:
		swing.stamp(_mesh,Transform3D(Basis.IDENTITY,Vector3(x,2.84,-28)))
		_block(Vector3(x,.46,-28),Vector3(.49,.067,.28))
		for s: int in [-1,1]:
			_bar(Vector3(x+s*.305,.55,-28),Vector3(x+s*.42,2.82,-28),.027)
			_box(x+s*.42,2.79,-28,.094,.23,.18,IRON)
	# Two trees outside the low classroom windows, east of the path through the middle sash.
	_cypress(-120.55, 7.55, 4.25)
	_cypress(-118.0, 8.25, 5.1)
	# A row of cypresses borders the front court.
	for i in 3:
		_cypress(-114+.28*sin(i*2.4),3.5-i*1.87,5.9+.62*cos(i*1.9))
	_mesh.edge = 0.0
	# The kitchen's yard, behind its fence on Oak Avenue.
	_box(-97.375,.009,-7.85,2.85,.018,8.9,Color("b7ada3"))
	_box(-94.925,.009,-7.5,2.05,.018,3,Color("b7ada3"))
	for i in 2:
		var tint: Color = [Color("4c7a5c"),BLUE][i]
		var z := -11.35+i*1.5
		_box(-98.2,.60,z,.86,.98,1.18,tint,true)
		_box(-98.17,1.12,z,.95,.07,1.27,tint.darkened(.3))
		_box(-97.75,.93,z,.05,.05,.72,STEEL)
		for s: int in [-1,1]:
			_box(-97.94,.065,z+s*.46,.13,.13,.07,RUBBER)
	_mesh.made = {}
	# Hopscotch tiles, facing a child approaching from the school doors.
	var count := 1
	for row in 7:
		var pair := row in [2,4,6]
		for i in (2 if pair else 1):
			var x := -117.65 + (i-.5)*.63 if pair else -117.65
			var z := -18.66-row*.66
			_box(x,.025,z,.61,.01,.63,CREAM)
			_box(x,.032,z,.56,.011,.58,RED if pair else BLUE)
			_mesh.frame = Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(x,.043,z))
			_mesh.lettering(str(count),Vector3.ZERO,.43,.33,CREAM)
			_mesh.frame = Transform3D.IDENTITY
			count += 1


# One turned part, drawn once and stamped wherever it is needed.
func _turned(axis: Vector3, profile: Array, sides: int) -> Solids:
	var part := Solids.new()
	part.made = MADE_PLAY
	part.turn(Vector3.ZERO,axis,profile,sides)
	return part


# Only the solid box round a slanted tube, as _beam makes it.
func _bar(a: Vector3, b: Vector3, width: float) -> void:
	var y := (b-a).normalized()
	var x := y.cross(Vector3.BACK).normalized()
	_block((a+b)*.5,Vector3(width,a.distance_to(b),width),Basis(x,y,x.cross(y)))


func _slide(x: float, z: float) -> void:
	var play := Solids.new()
	play.made = MADE_PLAY
	var foot: Array = [RUBBER,Vector2(.086,0),Vector2(.086,.045),Vector2(.076,.07),Vector2(.035,.09),Vector2(0,.09)]      # closed, for the ladder leans
	play.edge = .014
	play.box(Vector3(x,1.88,z),Vector3(1.48,.16,1.45),RED)
	_block(Vector3(x,1.88,z),Vector3(1.48,.16,1.45))
	for s: int in [-1,1]:
		for along: int in [-1,1]:
			var at := Vector3(x+.66*s,0,z+.66*along)
			play.strut(at,at+Vector3.UP*2.82,.0525,BLUE,16)
			_block(at+Vector3.UP*1.42,Vector3(.105,2.84,.105))
			play.turn(at,Vector3.UP,foot,16)
			play.turn(at+Vector3.UP*2.8,Vector3.UP,[GOLD,Vector2(.05,-.034),Vector2(.075,-.024),Vector2(.075,.036),Vector2(.06,.072),Vector2(.033,.093),Vector2(0,.1)],16)
		play.strut(Vector3(x+.66*s,2.81,z-.655),Vector3(x+.66*s,2.81,z+.655),.04,BLUE,14)
		_block(Vector3(x+.66*s,2.81,z),Vector3(.094,.092,1.31))
		for i in 6:
			play.strut(Vector3(x+.66*s,1.95,z-.5+i*.2),Vector3(x+.66*s,2.80,z-.5+i*.2),.0225,BLUE,10)
		_block(Vector3(x+.66*s,2.38,z),Vector3(.08,.83,1.24))
		var low := Vector3(x+.41*s,0,z-1.46)
		var high := Vector3(x+.41*s,2.57,z-.44)
		play.strut(low,high,.0415,GOLD,16)
		play.ball(high,Vector3.ONE*.0415,GOLD,16,8)
		play.turn(low,Vector3.UP,foot,16)
		_bar(low,high,.083)
	for i in 7:
		# The top of a rung is where the top of its solid step is.
		play.turn(Vector3(x-.41,.261+i*.249,z-1.36+i*.099),Vector3.RIGHT,[RED,Vector2(.033,.03),Vector2(.033,.064),Vector2(.0225,.07),
			Vector2(.0225,.75),Vector2(.033,.756),Vector2(.033,.79)],12)
		_block(Vector3(x,.25+i*.249,z-1.36+i*.099),Vector3(.85,.067,.16))
	var points := [Vector3(x,1.91,z+.72),Vector3(x,1.84,z+1.16),
		Vector3(x,.54,z+3.61),Vector3(x,.38,z+4.06),Vector3(x,.35,z+4.76)]
	for i in 4:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i+1]
		# Use the same lateral axis through every change in slope.
		var along := (b-a).normalized()
		var basis := Basis(Vector3.RIGHT,along,Vector3.RIGHT.cross(along))
		var center := (a+b)*.5
		var size := Vector3(.80,a.distance_to(b)+.018,.085)
		_block(center,size,basis)
		for s: int in [-1,1]:
			_block(center+Vector3(s*.405,.084,0),Vector3(.075,size.y,.25),basis)
	# A painted trough with a steel bed in it, bent smoothly over those boxes. At the foot the rims come down and the end rolls over.
	points[4] = Vector3(x,.3545,z+4.65)
	points.push_back(Vector3(x,.30,z+4.695))
	var run := Solids.bend(points,[1.6,1.3,1.3,.05],.1)
	var frames := Solids._frames(run,Vector3.RIGHT)
	var trough := []
	var bed := []
	var rims := [PackedVector3Array(),PackedVector3Array()]
	for i in run.size():
		var rim := lerpf(.172,.1,smoothstep(z+3.9,z+4.65,run[i].z))
		trough.push_back(_trough(.405,.0305,rim,.06))
		bed.push_back(_trough(.396,.0395,.095,.051))
		for s in 2:
			rims[s].push_back(run[i]+frames[i].y*rim+Vector3.RIGHT*(s*.81-.405))
	Foundry.sheet(play,run,trough,.012,RED,Vector3.RIGHT)
	Foundry.sheet(play,run,bed,.006,STEEL,Vector3.RIGHT)
	for s in 2:
		play.pipe(rims[s],.036,.036,RED,12)
		play.ball(rims[s][0],Vector3.ONE*.036,RED,12,6)
		play.ball(rims[s][-1],Vector3.ONE*.036,RED,12,6)
		var leg := Vector3(x+s*.56-.28,0,z+4.32)
		play.strut(leg,leg+Vector3.UP*.385,.035,BLUE,14)
		play.turn(leg,Vector3.UP,foot,16)
	play.rod(Vector3(x-.35,.364,z+4.32),Vector3(x+.35,.364,z+4.32),.028,BLUE,12)
	_block(Vector3(x,.168,z+4.32),Vector3(.65,.336,.21))
	play.stamp(_mesh)


# Across a chute, from rim to rim: two walls that turn into the floor with a bend of radius r.
static func _trough(half: float, bottom: float, rim: float, r: float) -> PackedVector2Array:
	var line := PackedVector2Array([Vector2(-half,rim)])
	for i in 10:
		line.push_back(Vector2((half-r)*(1 if i > 4 else -1),bottom+r)+Vector2.from_angle(PI+PI/8*(i-int(i > 4)))*r)
	line.push_back(Vector2(half,rim))
	return line


# Boards on three cast frames, after the benches of the streets (street_props.gd). It is stamped four times.
static func _draw_bench() -> Solids:
	var prop := Solids.new()
	prop.made = MADE_BENCH
	var flat := Vector2(1.5,1)
	for x: float in [-.92,0,.92]:
		# The back leg runs up behind the boards. At the ends the front leg turns over into the arm.
		var post := Solids.flow([Vector3(x,.012,-.214),Vector3(x,.17,-.196),Vector3(x,.40,-.188),Vector3(x,.64,-.207),Vector3(x,.975,-.245)],2)
		var run := Solids.length(post)
		prop.sweep(post,[SLATE,Vector2(.021,0),Vector2(.0155,.1),Vector2(.0145,run-.008),Vector2(.009,run),Vector2(0,run+.002)],8,flat,Vector3.RIGHT)
		var leg := Solids.flow([Vector3(x,.012,.212),Vector3(x,.16,.192),Vector3(x,.33,.180),Vector3(x,.46,.184)],2)
		if x:
			leg.append_array(Solids.flow([Vector3(x,.46,.184),Vector3(x,.62,.212),Vector3(x,.71,.178),Vector3(x,.737,.09),Vector3(x,.734,-.06),Vector3(x,.7285,-.21)],3).slice(1))
			prop.turn(Vector3(x,.494,.188),Vector3.UP,[SLATE,Vector2(.034,0),Vector2(.031,.006),Vector2(.014,.011)],12)
		run = Solids.length(leg)
		var tip := .0092 if x else .0165      # the arm goes in between two boards
		prop.sweep(leg,[SLATE,Vector2(.021,0),Vector2(.0155,.1),Vector2(.0165,run-.10),Vector2(tip,run-.062),Vector2(tip,run)],8,flat,Vector3.RIGHT)
		prop.edge = .006
		prop.box(Vector3(x,.431,0),Vector3(.034,.034,.39),SLATE)
		prop.sweep(Solids.flow([Vector3(x,.15,-.197),Vector3(x,.20,0),Vector3(x,.15,.192)],3),[SLATE,Vector2(.0125,0),Vector2(.0125,.40)],6,flat,Vector3.RIGHT)
		for z: float in [-.214,.212]:
			prop.turn(Vector3(x,0,z),Vector3.UP,[SLATE,Vector2(.043,-.02),Vector2(.043,.012),Vector2(.036,.019),Vector2(.014,.024)],12)
	prop.edge = .009
	var bolt := [SLATE,Vector2(.013,0),Vector2(.010,.005),Vector2(0,.007)]
	for j in 4:
		prop.box(Vector3(0,.4715,-.18+j*.12),Vector3(2.48,.046,.104),STONE)
		for x: float in [-.92,0,.92]:
			if j < 3 or not x:      # at the front the arm stands there
				prop.turn(Vector3(x,.494,-.18+j*.12),Vector3.UP,bolt,6)
	for j in 3:
		prop.frame = Transform3D(Basis(Vector3.RIGHT,-.10),Vector3(0,.66+j*.137,-.166-j*.0145))
		prop.box(Vector3.ZERO,Vector3(2.48,.117,.044),STONE)
		for x: float in [-.92,0,.92]:
			prop.turn(Vector3(x,0,.0215),Vector3.BACK,bolt,6)
	return prop


func _bench(prop: Solids, x: float, z: float) -> void:
	prop.stamp(_mesh,Transform3D(Basis.IDENTITY,Vector3(x,0,z)))
	_block(Vector3(x,.241,z),Vector3(2.48,.48,.49))
	_block(Vector3(x,.75,z-.18),Vector3(2.48,.51,.112))


func _works(drain: float) -> void:
	_mesh.made = MADE_PLANT
	# Short fence sections on the street side leave the two service drives usable.
	_wire(144.55,104,144.55,164.22)
	_wire(209.48,104,209.48,164.22)
	_wire(144.55,104,153,104)
	_wire(153,104,161,104)
	_trefoil(Vector3(153.+8./3.,1.53,104.072))
	_wire(161,104,209.48,104)
	_wire(154.72,164.22,drain-.94,164.22)
	_wire(drain+.94,164.22,173.36,164.22)
	_wire(180.64,164.22,182.13,164.22)
	_wire(185.87,164.22,196.43,164.22)
	_wire(206.32,164.22,209.48,164.22)
	_booth(184,162.60,BLUE,STEEL,"")
	for x: float in [173.36,180.64]:
		_box(x,1.46,164.22,.52,2.92,.54,IRON,true)
		for i in 7:
			_box(x,.22+.39*i,164.22,.533,.142,.55,ORANGE)
		_post(x,164.22,2.92,.126,.32,IRON)
		_post(x,164.22,3.046,.28,.23,GOLD,.81)
		_box(x,.48,162.79,.68,.96,.75,STEEL,true)
		_box(x,.99,162.79,.45,.14,.44,IRON)
		for i in 10:
			_box(x,1.23+i*.32,162.79,.116,.32,.155,IRON if i%2 else GOLD)
		_block(Vector3(x,2.67,162.79),Vector3(.116,3.23,.155))
		_box(x,1.38,164.56,.32,.42,.155,STEEL)
		_box(x,1.45,164.65,.235,.088,.022,SLATE)
	# Twin feed lines enter an elevated distribution rack to the west of the cooling towers.
	for i in 2:
		var x := 149.38+i*2.42
		var color := ORANGE if i == 0 else BLUE
		_post(x,111,0,5.47,1.92,STEEL,1,true)
		_post(x,111,5.47,.57,1.92,STEEL,.21)
		_post(x,111,6.03,.21,.49,IRON)
		for h: float in [.23,1.81,4.42,5.29]:
			_post(x,111,h,.155,2.01,color)
		_post(x,129,0,3.29,.52,color,1,true)
		_beam(Vector3(x,3.29,111.86),Vector3(x,3.29,129),.52,.52,color,true,true)
		_post(x,129,3.28,.26,.52,color,.21)
		for j in 6:
			var z := 113.61+j*2.88
			_beam(Vector3(x,3.29,z),Vector3(x,3.29,z+.13),.63,.63,IRON,false,true)
		_sign("F"+str(11+i),x,4.02,112.02,.92,.54,IRON,CREAM)
	for z: float in [114.1,120.24,126.38]:
		for x: float in [148.27,152.91]:
			_box(x,1.47,z,.234,2.94,.234,IRON,true)
			_mesh.made = MADE_FOOTING
			_box(x,.24,z,.63,.48,.62,STEEL,true)
			_mesh.made = MADE_PLANT
		_box(150.59,2.94,z,4.93,.18,.26,IRON,true)


# A small enamel diamond fastened to one of the rear fence posts.
func _trefoil(at: Vector3) -> void:
	_mesh.frame = Transform3D(Basis(Vector3.BACK, PI/4.), at)
	_mesh.box(Vector3.ZERO,Vector3(.66,.66,.04),IRON)
	_mesh.panel(0.,0.,.021,.60,.60,Color("ffce30"))
	_mesh.frame = Transform3D(Basis.IDENTITY, at + Vector3.BACK * .024)
	for i in 36:
		var a := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/36.)
		var b := Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+1)/36.)
		_mesh.face(Vector3.ZERO,a*.044,b*.044,IRON)
		if i%12 < 6:
			_mesh.face(a*.067,a*.243,b*.243,IRON,b*.067)
	_mesh.frame = Transform3D.IDENTITY


func _wire(x: float, z: float, ex: float, ez: float) -> void:
	var a := Vector3(x,0,z)
	var run := Vector3(ex-x,0,ez-z)
	var bays := ceili(run.length()/3.65)
	_block(a+run*.5+Vector3.UP*1.26,run.abs()+Vector3(.151,2.52,.151))
	for i in range(bays+1):
		var base := a + run*i/bays
		_box(base.x,1.32,base.z,.116,2.64,.116,IRON)
		_mesh.made = MADE_FOOTING
		_box(base.x,.162,base.z,.264,.324,.264,STEEL)
		_mesh.made = MADE_PLANT
		if i == bays:
			break
		var end := base+run/bays
		_beam(base+Vector3.UP*.25,end+Vector3.UP*2.31,.034,.034,STEEL)
		_beam(base+Vector3.UP*2.31,end+Vector3.UP*.25,.034,.034,STEEL)
		for j in 8:
			var p := base+run*(j+.5)/(bays*8)
			_box(p.x,1.28,p.z,.023,2.12,.023,STEEL)
	for h: float in [.21,.81,1.36,1.91,2.31,2.52]:
		var r := .068 if h == .21 or h == 2.31 else .026
		_beam(a+Vector3.UP*h,a+run+Vector3.UP*h,r,r,IRON)
