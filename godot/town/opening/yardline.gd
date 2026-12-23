extends RefCounted
## The two silhouettes seen through and beside the cooling towers.
const Batch := preload("res://town/exteriors/batch.gd")
const INK := Color("271f32")
const CREAM := Color("efcf9c")
const SAND := Color("b58a69")
const RED := Color("9b3836")
const BRICK := Color("79303b")
const TILE := Color("ce543c")
const COPPER := Color("bd5b37")
const METAL := Color("515765")
const STEEL := Color("83919b")
const RUBBER := Color("1c243c")
# What the colours are painted on (docs/materials.md). The yard has a fence of old zinc sheets and a painted sheet-metal
# shed. Walls, roofs, the signs and the dark openings stay plain, and so does the prison above its walls.
const MADE_YARD := {
	Color("5e646e"): "galvanised", Color("6e7580"): "galvanised", Color("70666a"): "galvanised", STEEL: "galvanised",
	METAL: "painted_metal", INK: "painted_metal", Color("853833"): "painted_metal", Color("893a32"): "painted_metal",
	Color("a54b34"): "painted_metal", RUBBER: "rubber"
}
const MADE_PRISON := {BRICK: "brick", SAND: "stone", METAL: "iron", STEEL: "painted_metal"}
const MADE_GATE := {INK: "iron", SAND: "stone", METAL: "iron", STEEL: "steel"}

var _s: Batch
var _d: Batch
var _base: Transform3D
var _lights: Node
var _rng := RandomNumberGenerator.new()


func build(shell: RefCounted, detail: RefCounted, lights: Node, lot: Dictionary) -> void:
	_s = shell as Batch
	_d = detail as Batch
	_lights = lights
	_base = _s.frame
	_rng.seed = 7113
	if lot.id == "row-21":
		_made(MADE_YARD)
		_salvage()
		_made({})      # the next building draws into the same two batches
	else:
		var footprint: Rect2 = lot.rect
		_prison(footprint.size.x, footprint.size.y)
	_zone()


func _made(table: Dictionary) -> void:
	_s.made = table
	_d.made = table


func _zone(origin := Vector3.ZERO, yaw := 0.0) -> void:
	_s.frame = _base * Transform3D(Basis(Vector3.UP, yaw), origin)
	_d.frame = _s.frame


func _bar(a: Vector3, b: Vector3, girth: float, tint: Color) -> void:
	var axis := (b-a).normalized()
	var right := axis.cross(Vector3.UP if absf(axis.y)<.95 else Vector3.RIGHT).normalized()
	var frame := _d.frame
	_d.frame = frame * Transform3D(Basis(right,axis,right.cross(axis)),(a+b)*.5)
	_d.box(Vector3.ZERO,Vector3(girth,a.distance_to(b),girth),tint)
	_d.frame = frame


func _salvage() -> void:
	# The downpipe meets the sheet-metal shed on the west end. A loading
	# canopy and a narrow covered rack carry the long gutters at each end.
	for side: float in [-1,1]:
		_zone(Vector3(side*5.5,0,-11),side*PI/2)
		_fence(22,10)
		_zone(Vector3(0,0,-11+side*11),0 if side>0 else PI)
		_fence(10.7,5)
		_s.box(Vector3(0,5.895,-.535),Vector3(11.14,.17,1.52),Color("853833"))
		_s.box(Vector3(0,5.998,-.558),Vector3(11.20,.036,1.46),COPPER)
		for x: float in [-5.22,-1.96,1.57,5.22]:
			_s.box(Vector3(x,2.905,-.234),Vector3(.145,5.81,.148),METAL)
			for hand: float in [-1,1]:
				if absf(x+hand)>5.5:
					continue
				_bar(Vector3(x,4.97,-.23),Vector3(x+hand,5.84,-.23),.088,STEEL)
	_zone()
	_s.box(Vector3(-3.54,2.90,-1.987),Vector3(3.76,5.80,3.77),Color("893a32"))
	_s.box(Vector3(-3.54,5.749,-2.58),Vector3(3.855,.162,2.82),COPPER)
	_s.box(Vector3(-3.54,2.973,.023),Vector3(3.85,.125,.223),COPPER)
	for i in 6:
		var y := 3.21+i*.409
		_d.box(Vector3(-3.54,y,-.063),Vector3(3.66,.297,.091),Color("a54b34"))
	_s.box(Vector3(-3.57,2.937,.115),Vector3(3.34,.821,.137),INK)
	_s.panel(-3.57,2.937,.195,3.21,.704,Color("ffb647"))
	_s.lettering("USED TIRES", Vector3(-3.57,2.937,.211),2.917,.399,INK)
	# A few sorted stacks stand apart from the rough pile behind them.
	for i in 5:
		var x := -.813 + i*1.226
		for j in 3 + (i*3)%5:
			_tire(Vector3(x,.176+.356*j,-1.11),Vector3.UP,.531,12)
	_heap()


func _fence(width: float, bays: int) -> void:
	var pitch := width/bays
	for i in bays:
		var x := -width*.5 + pitch*(i+.5)
		var tint: Color = [Color("5e646e"),Color("6e7580"),Color("70666a")][i%3]
		_s.box(Vector3(x,1.051,-.086),Vector3(pitch-.044,2.102,.097),tint)
		for j in 7:
			_d.box(Vector3(x+(j-3)*pitch/7,1.035,-.031),Vector3(.061,1.956,.044),tint.lightened(.13))
		_s.box(Vector3(x-pitch*.5,1.13,-.077),Vector3(.136,2.26,.176),METAL)
	_s.box(Vector3(width*.5,1.13,-.077),Vector3(.136,2.26,.176),METAL)
	_s.box(Vector3(0,2.11,-.047),Vector3(width+.039,.094,.217),STEEL)


# A rough inner mass represents the thousands of buried tires. Each
# visible tire sits against a sampled patch with its own pitch and size.
func _heap() -> void:
	var previous := PackedVector3Array()
	var radii := [1.0, .966, .835, .69, .507, .325, .15, .035]
	var levels := [.08, 1.98, 3.34, 4.65, 5.78, 6.74, 7.53, 8.02]
	var count := 24
	for layer in levels.size():
		var ring := PackedVector3Array()
		var y: float = levels[layer]
		for i in count:
			var angle := TAU*(i+.13*layer)/count
			var radial: float = radii[layer]*_rng.randf_range(.918,1.02)
			var x := y*.253 + 4.39*sin(angle)*radial
			var z := -11.45 + 8.43*cos(angle)*radial
			ring.append(Vector3(x, y+_rng.randf_range(-.16,.15), z))
		if layer:
			for i in count:
				var a := previous[i]
				var b := previous[(i+1)%count]
				var c := ring[(i+1)%count]
				var d := ring[i]
				_s.face(a,b,c,RUBBER.lightened(_rng.randf_range(.01,.058)),d)
				if layer == 1 or (layer > 3 and i % (layer-2) != 0):
					continue
				var normal := (b-a).cross(d-a).normalized()
				var surface := (a+b+c+d)*.25
				var tilt := normal.lerp(Vector3.UP,_rng.randf_range(-.12,.59)).normalized()
				tilt = tilt.rotated(Vector3.UP,_rng.randf_range(-.48,.48))
				_tire(surface + normal*.139, tilt, _rng.randf_range(.46,.695), 10)
		previous = ring
	for i in count:
		_s.face(previous[i],previous[(i+1)%count],Vector3(2.02,8.08,-11.45),RUBBER)
	_tire(Vector3(2.01,8.108,-11.47),Vector3(.21,1,-.14).normalized(),.55,12)


# Revolve a hollow tread profile. The dark bore and sloping sidewalls are
# actual surfaces, so the view through the hole moves with the spectator.
func _tire(center: Vector3, axis: Vector3, radius: float, sides: int) -> void:
	var right := axis.cross(Vector3.BACK if absf(axis.z)<.92 else Vector3.RIGHT).normalized()
	var profile := PackedVector2Array([Vector2(.565,-.331),Vector2(.872,-.331),
		Vector2(1,-.192),Vector2(1,.194),Vector2(.859,.331),Vector2(.565,.331)])
	var rubber := RUBBER.lightened(_rng.randf_range(.016,.074))
	var sidewall := Color("394c68").lightened(_rng.randf_range(.0,.091))
	var colors := [rubber, rubber, rubber, sidewall.darkened(.17), sidewall, Color("10152b")]
	# Every tire is another shade, so each brings a table of its own.
	_s.made = {rubber: "rubber", sidewall: "rubber", Color("10152b"): "rubber"}
	for i in sides:
		var a := right.rotated(axis, TAU*i/sides)*radius
		var b := right.rotated(axis, TAU*(i+1)/sides)*radius
		for j in profile.size():
			var p := profile[j]
			var q := profile[(j+1)%profile.size()]
			var lo := center + axis*(p.y*radius)
			var hi := center + axis*(q.y*radius)
			_s.face(lo+a*p.x, lo+b*p.x, hi+b*q.x, colors[j], hi+a*q.x)
	_s.made = MADE_YARD


func _prison(width: float, depth: float) -> void:
	var span := width-6.6
	var run := depth-6.6
	for side: float in [-1,1]:
		_zone(Vector3(0,0,-depth*.5+side*depth*.5),0 if side>0 else PI)
		_cell_block(span,side>0,8)
		_zone(Vector3(side*width*.5,0,-depth*.5),side*PI/2)
		_cell_block(run,false,3)
		_s.box(Vector3(0,9.657,-1.807),Vector3(run,.176,3.34),TILE)
		for end: float in [-1,1]:
			_guard(Vector3(side*(width-3.3)*.5,0,-depth*.5+end*(depth-3.3)*.5))
	_zone()
	# Red tiled shoulders rise to a long clerestory. All roof faces meet
	# on common edges, so the skyline holds up during the overhead pass.
	var center := Vector3(0,9.745,-depth*.5)
	_hip(center,Vector2(span+.184,depth+.36),Vector2(span-2.14,depth-2.14),.674,21)
	for side: float in [-1,1]:
		_zone(Vector3(0,10.419,-depth*.5+side*(depth-2.14)*.5),0 if side>0 else PI)
		_attic(span-2.14,8)
		_zone(Vector3(side*(span-2.14)*.5,10.419,-depth*.5),side*PI/2)
		_attic(depth-2.14,5)
	_zone()
	_s.box(Vector3(0,11.577,-depth*.5),Vector3(span-1.72,.136,depth-1.72),BRICK)
	_hip(Vector3(0,11.645,-depth*.5),Vector2(span-1.72,depth-1.72),
			Vector2(span-4.32,depth-4.32),.48,22)
	_s.box(Vector3(0,12.181,-depth*.5),Vector3(span-4.32,.112,depth-4.32),TILE)
	for x: float in [-6.52,6.52]:
		_s.box(Vector3(x,12.414,-depth*.5),Vector3(1.22,.354,1.62),BRICK)
		_s.box(Vector3(x,12.646,-depth*.5),Vector3(1.39,.11,1.77),SAND)


func _cell_block(span: float, gate: bool, count: int) -> void:
	var cuts: Array[Rect2] = []
	var pitch := (span-.9)/count
	_made(MADE_PRISON)
	for row in 3:
		for i in count:
			var x := (i-(count-1)*.5)*pitch
			var y := 4.276+1.356*row
			_slit(cuts,x,y,1.443,.508,true)
	_s.pierced(0,6.417,0,span,5.994,CREAM,cuts)
	_s.box(Vector3(0,9.579,-.23),Vector3(span+.06,.332,.754),BRICK)
	_s.box(Vector3(0,9.392,.037),Vector3(span,.042,.114),INK)
	_s.box(Vector3(0,1.56,-.163),Vector3(span,3.12,.326),RED)
	_s.box(Vector3(0,.168,.035),Vector3(span,.336,.106),BRICK)
	_s.box(Vector3(0,3.186,-.067),Vector3(span,.132,.361),INK)
	_s.box(Vector3(0,3.336,-.038),Vector3(span,.168,.344),BRICK)
	for i in count:
		var x := (i-(count-1)*.5)*pitch
		if gate and absf(x)<2.6:
			continue
		_s.box(Vector3(x,2.38,.045),Vector3(.801,.251,.096),BRICK)
		_s.panel(x,2.38,.102,.656,.14,INK)
		_d.panel(x,2.394,.111,.537,.041,STEEL)
	if not gate:
		_made({})
		return
	# The yellow lettering field is readable above the dark perimeter.
	_s.box(Vector3(0,8.504,.069),Vector3(17.83,1.256,.156),INK)
	_s.panel(0,8.504,.158,17.68,1.105,Color("ffe49a"))
	_s.lettering("SPRINGFIELD STATE PRISON",Vector3(0,8.504,.181),16.94,.806,Color("552439"))
	_s.box(Vector3(0,1.533,.082),Vector3(4.81,3.066,.222),BRICK)
	_s.panel(0,1.512,.205,4.314,2.888,INK)
	_made(MADE_GATE)      # from here on the dark colour is iron, no longer the dark behind the bars
	for i in 18:
		var x := (i-8.5)*.232
		_d.box(Vector3(x,1.505,.246),Vector3(.103,2.88,.074),METAL)
	for y: float in [.46,1.641,2.712]:
		_s.box(Vector3(0,y,.307),Vector3(4.309,.088,.099),STEEL)
	for side: float in [-1,1]:
		_s.box(Vector3(side*2.283,1.548,.189),Vector3(.241,3.096,.302),SAND)
		_s.box(Vector3(side*2.28,2.603,.391),Vector3(.179,.228,.102),Color("ffbd63"))
	_s.box(Vector3(0,1.56,.323),Vector3(.131,3.11,.164),INK)
	_made({})


func _attic(span: float, count: int) -> void:
	var cuts: Array[Rect2] = []
	for i in count:
		var x := (i-(count-1)*.5)*(span-.96)/count
		_slit(cuts,x,.539,1.305,.519,false)
	_s.pierced(0,.545,0,span,1.09,RED,cuts)


func _slit(cuts: Array[Rect2], x: float, y: float, w: float, h: float, bars: bool) -> void:
	cuts.append(Rect2(x-w/2,y-h/2,w,h))
	_lights.recess(_s.frame,x,y,w,h,-.083,.329)
	for side: float in [-1,1]:
		_s.box(Vector3(x+side*(w+.075)*.5,y,-.013),Vector3(.075,h,.197),INK)
		_s.box(Vector3(x,y+side*(h+.078)*.5,-.013),Vector3(w+.15,.078,.197),INK)
	_s.box(Vector3(x,y-h*.5-.114,.036),Vector3(w+.23,.072,.191),SAND)
	if bars:
		for i in 4:
			_s.box(Vector3(x+(i-1.5)*w*.207,y,.003),Vector3(.051,h,.059),METAL)
	else:
		_s.box(Vector3(x,y,.014),Vector3(.076,h,.082),BRICK)


func _guard(center: Vector3) -> void:
	_zone()
	_s.box(center+Vector3.UP*5.536,Vector3(2.29,4.51,2.29),SAND)
	_s.box(center+Vector3.UP*1.573,Vector3(3.39,3.146,3.39),BRICK)
	_s.box(center+Vector3.UP*3.235,Vector3(3.457,.178,3.457),INK)
	_s.box(center+Vector3.UP*7.931,Vector3(3.474,.239,3.474),RED)
	for i in 4:
		var yaw := i*PI/2
		_zone(center + Vector3.BACK.rotated(Vector3.UP,yaw)*1.65,yaw)
		var cuts: Array[Rect2] = []
		_slit(cuts,0,8.897,2.391,.805,false)
		_s.pierced(0,8.895,0,3.3,1.69,CREAM,cuts)
		for x: float in [-.66,.66]:
			_s.box(Vector3(x,8.897,.009),Vector3(.093,.805,.097),BRICK)
		cuts.clear()
		for y: float in [4.12,5.38,6.64]:
			_slit(cuts,0,y,.411,.65,true)
		_s.pierced(0,5.568,0,3.3,4.488,SAND,cuts)
	_zone()
	_s.box(center+Vector3.UP*9.815,Vector3(3.55,.15,3.55),BRICK)
	_hip(center+Vector3.UP*9.89,Vector2(3.61,3.61),Vector2(.409,.409),1.496,6)
	_s.box(center+Vector3.UP*11.459,Vector3(.447,.146,.447),BRICK)


func _hip(origin: Vector3, low: Vector2, high: Vector2, rise: float, ribs: int) -> void:
	for i in 4:
		var a := Vector3.BACK.rotated(Vector3.UP, i*PI/2)
		var b := Vector3.RIGHT.rotated(Vector3.UP, i*PI/2)
		var scale_low := Vector3(low.x,0,low.y)*.5
		var scale_high := Vector3(high.x,0,high.y)*.5
		var left := origin + (a-b)*scale_low
		var right := origin + (a+b)*scale_low
		var p := origin + Vector3.UP*rise + (a-b)*scale_high
		var q := origin + Vector3.UP*rise + (a+b)*scale_high
		_s.face(left,right,q,TILE if i%2==0 else RED,p)
		for j in ribs:
			var t := (j+.5)/ribs
			_bar(left.lerp(right,t),p.lerp(q,t),.058,Color("b43c33"))
