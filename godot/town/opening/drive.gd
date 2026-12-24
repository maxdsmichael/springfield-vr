# Two picture cars for the opening. No controllers, physics bodies or runtime simulation.
extends Node3D

const Cues := preload("res://town/opening/cues.gd")


# Solids, and sheet metal: an open grid of points under one smooth surface.
class Press extends "res://town/exteriors/solids.gd":
	# Half an egg, as (size, way out): how a bar ends.
	const CAP: Array[Vector2] = [Vector2(1,0),Vector2(.93,.38),Vector2(.74,.72),Vector2(.42,.94),Vector2(0,1)]

	# Rows run from left to right and stack from the bottom up, as seen from outside.
	func cover(rows: Array[PackedVector3Array], tint: Color) -> void:
		var wide := rows[0].size()
		var first := _points.size()
		var lean := _lean(rows)
		for j in rows.size():
			_points.append_array(frame * rows[j])
			for i in wide:
				_normals.push_back((frame.basis * lean[j*wide+i]).normalized())
				_colors.push_back(tint)
		for j in rows.size()-1:
			for i in wide-1:
				var a := first+j*wide+i
				# The shorter cut across a slanted face does not fold it.
				if _points[a].distance_squared_to(_points[a+wide+1]) <= _points[a+1].distance_squared_to(_points[a+wide]):
					_triangle(a,a+1,a+wide+1)
					_triangle(a,a+wide+1,a+wide)
				else:
					_triangle(a,a+1,a+wide)
					_triangle(a+1,a+wide+1,a+wide)

	# A panel. Its edges roll over and turn down into the gap round it.
	func press(rows: Array[PackedVector3Array], tint: Color, depth := .014) -> void:
		var lean := _lean(rows)
		var last := Vector2i(rows[0].size()-1,rows.size()-1)
		var steel: Array[PackedVector3Array] = []
		for j in range(-2,last.y+3):
			var row := PackedVector3Array()
			for i in range(-2,last.x+3):
				var u := clampi(i,0,last.x)
				var v := clampi(j,0,last.y)
				var edge_of := rows[v][u]
				var p := edge_of
				var over := maxi(absi(i-u),absi(j-v))
				if over > 0:
					p -= lean[v*(last.x+1)+u].normalized()*(.004 if over == 1 else depth)
				else:
					for next: Vector3 in [rows[v][clampi(u,1,last.x-1)],rows[clampi(v,1,last.y-1)][u]]:
						p += (next-edge_of)*minf(.4,.005/maxf(next.distance_to(edge_of),.0001))
				row.push_back(p)
			steel.push_back(row)
		cover(steel,tint)

	func _lean(rows: Array[PackedVector3Array]) -> PackedVector3Array:
		var wide := rows[0].size()
		var lean := PackedVector3Array()
		lean.resize(wide*rows.size())
		for j in rows.size()-1:
			for i in wide-1:
				var out := (rows[j+1][i+1]-rows[j][i]).cross(rows[j+1][i]-rows[j][i+1])
				for k: int in [i,i+1,i+wide,i+wide+1]:
					lean[j*wide+k] += out
		return lean

	# A bar with a section of its own, rounded off at both ends.
	func rail(path: PackedVector3Array, section: PackedVector2Array, up: Vector3, end: float, tint: Color) -> void:
		var frames := _frames(path,up)
		var last := path.size()-1
		var rings: Array[PackedVector3Array] = []
		for j in range(1-CAP.size(),last+CAP.size()):
			var k := clampi(j,0,last)
			var cap := CAP[absi(j-k)]
			var ring := PackedVector3Array()
			for q in section:
				ring.push_back(path[k]+frames[k]*Vector3(q.x*cap.x,q.y*cap.x,signi(j-k)*cap.y*end))
			rings.push_back(ring)
		var tints := PackedColorArray()
		tints.resize(rings.size())
		tints.fill(tint)
		skin(rings,tints)


class PictureCar extends "res://town/vehicle/coachwork.gd":
	const LONG := 2.165      # half its length without the bumpers
	const TURN := .13        # the corners seen from above
	const KNEE := .66        # over the wheels
	# How far the skin draws in at each height: under at the sill, and over the shoulder to the bonnet.
	const SECTION: Array[Vector2] = [Vector2(.236,.050),Vector2(.305,.014),Vector2(.40,.005),Vector2(KNEE,0),
			Vector2(.77,.008),Vector2(.835,.023),Vector2(.866,.046),Vector2(.880,.085)]
	const LEVELS := [.305,.40,KNEE,.77,.835,.866,.880]
	const WING := [.305,.42,.54,KNEE,.77,.835,.866,.880]
	# The lip round a wheel, from the opening out over the skin: (away from the edge, off the skin).
	const LIP: Array[Vector2] = [Vector2(-.004,-.014),Vector2(-.004,.002),Vector2(.002,.0085),Vector2(.010,.0080),Vector2(.019,-.0015)]
	# Half of a bright strip, from its lower edge to the upper one: (height, off the skin).
	const TRIM: Array[Vector2] = [Vector2(-.0155,-.002),Vector2(-.0135,.0050),Vector2(-.0060,.0088),Vector2(.0060,.0088),
			Vector2(.0135,.0050),Vector2(.0155,-.002)]
	const AHEAD := Basis(Vector3.LEFT,Vector3.UP,Vector3.FORWARD)     # turns a part that is drawn towards +z
	const UPWARDS := Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)
	const DOWNWARDS := Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN)
	const LEAN := .10            # the backs of the seats

	var body := Node3D.new()
	var toy: Node3D
	var door := Node3D.new()
	var paint: String
	var seam: String
	var rolling: Mesh        # one wheel for all eight
	var _seats: ShaderMaterial
	var _when := 0.0
	var _where := Vector3.ZERO

	func assemble(parent: Node3D, wagon: bool) -> void:
		body.name = "Estate" if wagon else "Saloon"
		parent.add_child(body)
		paint = "f34421" if wagon else "ef81b6"
		seam = "9e2924" if wagon else "983766"
		finishes()
		_material.set_shader_parameter("cabin_end", 2.0 if wagon else 1.5)
		var b := Press.new()
		_bodywork(b,wagon)
		_brightwork(b,wagon)
		if wagon:
			_rack(b)
		_show(body,"Panels",b,_material)
		# The street lights the bodywork. The dark cabin gets a share of its own colours and a lamp by the windscreen,
		# for the close-ups of the two steering wheels.
		_seats = _material.duplicate()
		_seats.set_shader_parameter("fill",.42)
		b = Press.new()
		_furnish(b,wagon)
		if wagon:
			_booster(b)
		_show(body,"Upholstery",b,_seats).layers |= Cues.CABIN
		var lamp := OmniLight3D.new()
		lamp.name = "Cabin light"
		lamp.position = Vector3(.1,1.38,-1.15)
		lamp.light_color = Color("fff3dd")
		lamp.light_energy = .9
		lamp.light_specular = 0   # it would show on the headlining
		lamp.omni_range = 3.6
		lamp.light_cull_mask = Cues.CABIN
		body.add_child(lamp)
		_controls(body)
		if wagon:
			_little_wheel()
		for z: float in [-1.39,1.39]:
			for side: int in [-1,1]:
				_wheel(body,side,z)
		var glass := StandardMaterial3D.new()
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		glass.vertex_color_use_as_albedo = true
		glass.vertex_color_is_srgb = true
		glass.roughness = .15
		_glazing(glass,wagon)
		door.name = "Driver door"
		body.add_child(door)
		door.position = Vector3(-.84,0,-.768)
		b = Press.new()
		_door(b,-1)
		_show(door,"Enamel",b,_material,-door.position)
		b = Press.new()
		_card(b,-1,-.759,.241)
		_show(door,"Card",b,_seats,-door.position).layers |= Cues.CABIN

	func _show(parent: Node3D, title: String, b: Press, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
		b.bake(parent,title,mat,0)
		var part: MeshInstance3D = parent.get_child(-1)
		part.position = at
		return part

	# A point of the body's skin. `s` is the way round it from the middle of the right side: over zero to the nose, round
	# the corner and on across the front, and under zero to the tail. So one line of numbers describes every panel.
	# `rise` stretches the shoulder up to the rear window of the wagon.
	func _skin(s: float, y: float, rise := 0.0) -> Vector3:
		var inset := SECTION[-1].y
		for i in range(1,SECTION.size()):
			if y < SECTION[i].x:
				inset = remap(maxf(y,SECTION[0].x),SECTION[i-1].x,SECTION[i].x,SECTION[i-1].y,SECTION[i].y)
				break
		if y > KNEE:
			inset = lerpf(inset,(y-KNEE)*.33,rise)
			y += (y-KNEE)*.43*rise
		var past := absf(s)-LONG+TURN
		var at := Vector2(.9-TURN-maxf(0,past-TURN*PI/2),minf(absf(s),LONG-TURN))
		at += Vector2.from_angle(clampf(past/TURN,0,PI/2))*(TURN-inset)
		return Vector3(at.x*(1-.022*pow(at.y/LONG,2)),y,-signf(s)*at.y*(1-.012*pow(at.x/.9,2)))

	# How high the body stands at a place: the shoulder, or the decks inside it.
	func _top(x: float, z: float) -> float:
		var inset := .9-absf(x)/(1-.022*pow(z/LONG,2))
		for i in range(4,SECTION.size()):
			if inset < SECTION[i].y:
				return remap(maxf(inset,SECTION[i-1].y),SECTION[i-1].y,SECTION[i].y,SECTION[i-1].x,SECTION[i].x)
		return SECTION[-1].x

	# Columns run from the tail to the nose. One is (place at its foot, height of its foot, place over the knee), or a list
	# of (place, height) for every level.
	func _panel(b: Press, side: int, columns: Array, levels: Array, tint: Color, depth := .014, rises := false) -> void:
		var rows: Array[PackedVector3Array] = []
		for j in levels.size():
			var row := PackedVector3Array()
			for c: Variant in columns:
				var p := Vector2.ZERO
				if c is PackedVector2Array:
					p = c[j]
				else:
					p.y = levels[j] if levels[j] >= KNEE else remap(levels[j],levels[0],KNEE,c.y,KNEE)
					p.x = lerpf(c.x,c.z,clampf((p.y-c.y)/(KNEE-c.y),0,1))
				row.push_back(_skin(p.x,p.y,smoothstep(2.03,2.239,-p.x) if rises else 0.)*Vector3(side,1,1))
			if side < 0:
				row.reverse()
			rows.push_back(row)
		b.press(rows,tint,depth)

	# The opening for a wheel, from its middle. Its sides run down to the sill.
	func _arch() -> PackedVector2Array:
		var line := PackedVector2Array([Vector2(-.389,.236)])
		for i in 21:
			line.push_back(Vector2(-cos(PI*i/20)*.385,.322+sin(PI*i/20)*.335))
		line.push_back(Vector2(.389,.236))
		return line

	# How far round the opening for a wheel this height is, as an angle.
	func _climb(y: float) -> float:
		return asin(clampf((y-.322)/.335,0,1))+minf(0,y-.322)*3

	# From a door's edge over the wheel and round the corner of the car. The rear door leans, and leaves only a narrow strip
	# beside the wheel. Columns that start on that side share its width, so they never cross each other or the opening.
	func _wing(foot: float, head: float, end: float) -> Array:
		var line := [Vector3(foot,.305,head)]
		for at in _arch():
			if at.x > -.001:
				line.push_back(Vector3(1.39+at.x,maxf(at.y,.25),1.39+at.x*1.117))
				continue
			var low := maxf(at.y,.305)
			var column := PackedVector2Array()
			for level: float in WING:
				var y := level if level >= KNEE else remap(level,WING[0],KNEE,low,KNEE)
				var edge := maxf(lerpf(foot,head,clampf((y-.305)/(KNEE-.305),0,1))-1.39,-.45)
				var rim := -.389 if y < .322 else -cos(_climb(y))*.385
				column.push_back(Vector2(1.39+lerpf(edge,rim,(_climb(low)+.2)/(_climb(y)+.2)),y))
			line.push_back(column)
		line.push_back(Vector3(1.91,.25,1.91))
		for i in 7:
			var s := LONG-TURN+TURN*PI/2*i/6
			line.push_back(Vector3(s,.25,s))
		if end > line[-1].x+.02:
			line.push_back(Vector3(end,.25,end))
		return line

	# The same panel at the other end of the car.
	func _behind(line: Array) -> Array:
		var back := line.map(func(c: Variant) -> Variant:
				return Vector3(-c.x,c.y,-c.z) if c is Vector3 else Transform2D.FLIP_X*(c as PackedVector2Array))
		back.reverse()
		return back

	# Across the middle of the nose, from right to left.
	func _across(half: float, foot: float) -> Array:
		var line := []
		for x: float in [half,half*.5,0.,-half*.5,-half]:
			line.push_back(Vector3(_nose(x),foot,_nose(x)))
		return line

	# Doors have round lower corners.
	func _leaf(foot: float, head: float, end: float) -> Array:
		var line := []
		for c: Vector2 in [Vector2(0,.327),Vector2(.006,.312),Vector2(.021,.305)]:
			line.push_back(Vector3(foot+c.x,c.y,head+c.x))
		line.push_back(Vector3((foot+end)*.5,.305,(head+end)*.5))
		for c: Vector2 in [Vector2(.021,.305),Vector2(.006,.312),Vector2(0,.327)]:
			line.push_back(Vector3(end-c.x,c.y,end-c.x))
		return line

	# Bonnet and boot, and the strips between them and the windows, share one gentle crown. From the back to the front.
	func _deck(b: Press, lines: Array, tint: Color, ridge := 0.0) -> void:
		var rows: Array[PackedVector3Array] = []
		for z: float in lines:
			var along := clampf((absf(z)-1.)/1.072,0,1)
			var near := maxf(0,.037-2.072+absf(z))/.037
			var wide := .77+.037*sqrt(1-minf(near*near,1))
			var row := PackedVector3Array()
			for part: float in [-1,-.86,-.60,-.50,-.25,0,.25,.50,.60,.86,1]:
				var x := part*wide
				var y := .880+(1-part*part)*(.004*(1-along)+.012*sin(PI*along))
				y += ridge*smoothstep(.62,.48,absf(part))*smoothstep(1,.8,along)*smoothstep(0,.2,along)
				row.push_back(Vector3(x*(1-.022*pow(z/LONG,2)),y,z*(1-.012*pow(x/.9,2))))
			rows.push_back(row)
		b.press(rows,tint)

	# A pillar with soft edges, drawn in level sections. Sizes run across the car and along it. One that stands on the body
	# spreads its foot there, like pressed steel. The others go down behind the edge of a door.
	func _pillar(b: Press, foot: Vector3, head: Vector3, low: Vector2, high: Vector2, tint: Color, stands := true) -> void:
		var rings: Array[PackedVector3Array] = []
		for cut: Vector2 in [Vector2(.015,-.030),Vector2(.015,-.003),Vector2(.0050,.0060),Vector2(0,.0250)] if stands else [Vector2.ZERO]:
			var ring := PackedVector3Array()
			for p in Press.plate(low+Vector2.ONE*cut.x*2,.022+cut.x,3):
				var at := foot
				for i in 4 if stands else 1:
					var y := _top(at.x,at.z)+cut.y if stands else foot.y
					at = foot.lerp(head,inverse_lerp(foot.y,head.y,y))+Vector3(p.x,0,-p.y)
				ring.push_back(at)
			rings.push_back(ring)
		var ring := PackedVector3Array()
		for p in Press.plate(high,.022,3):
			ring.push_back(head+Vector3(p.x,0,-p.y))
		rings.push_back(ring)
		var tints := PackedColorArray()
		tints.resize(rings.size())
		tints.fill(tint)
		b.skin(rings,tints)

	# The last pillar of the wagon goes on from the upper edge of the body's corner. Only a seam is between them.
	func _tail_post(b: Press, side: int, tint: Color) -> void:
		var low := PackedVector3Array()
		var high := PackedVector3Array()
		for i in 9:
			var a := clampf((i-1)*PI/12,0,PI/2)
			var s: float = LONG-TURN+TURN*a-(.080 if i == 0 else 0.)+(.016 if i == 8 else 0.)
			var out := Vector3(cos(a),0,sin(a))
			low.push_back(_skin(-s,.874,smoothstep(2.03,2.239,s))-out*.003)
			high.push_back(Vector3(.766-(.016 if i == 8 else 0.),1.440,1.968-(.070 if i == 0 else 0.))+out*.062)
		var end := low[-1]
		low.append_array([Vector3(.746,end.y,end.z-.018),Vector3(.746,.885,low[0].z+.020),Vector3(.762,.878,low[0].z)])
		high.append_array([Vector3(.746,1.440,2.022),Vector3(.746,1.440,1.925),Vector3(.762,1.440,1.905)])
		var rings: Array[PackedVector3Array] = [low,high]
		for ring in rings:
			for i in ring.size():
				ring[i].x *= side
			if side > 0:
				ring.reverse()
		b.skin(rings,PackedColorArray([tint,tint]))

	func _bodywork(b: Press, wagon: bool) -> void:
		var coat := _tint(paint)
		var shade := _tint(seam)
		var ink := _tint(INK)
		# Underneath, and dark behind every gap.
		b.edge = .025
		b.box(Vector3(0,.2745,0),Vector3(1.30,.195,4.14),ink)
		b.box(Vector3(0,.317,0),Vector3(1.71,.05,1.95),shade)
		b.edge = 0
		for end: int in [-1,1]:
			b.box(Vector3(0,.55,end*.982),Vector3(1.58,.59,.061),ink)
			b.box(Vector3(0,.856,end*1.53),Vector3(1.56,.004,1.03),ink)
		for side: int in [-1,1]:
			b.box(Vector3(side*.313,.175,0),Vector3(.097,.07,3.46),ink)
			# A strip beside the dashboard, level with the edge of the wing.
			var ledge: Array[PackedVector3Array] = []
			for z: float in [-.772,-.830,-.930,-.986]:
				ledge.push_back(PackedVector3Array([Vector3(side*.775-.033,.8795,z),Vector3(side*.775,.8795,z),Vector3(side*.775+.033,.8795,z)]))
			b.press(ledge,coat,.012)
			for s: float in [.768,-.25,_nose(.657)]:
				_gap(b,side,s,s)
			_gap(b,side,-.959,-1.064)
			_gap(b,side,-_nose(.5685),-_nose(.5685),wagon)
			_panel(b,side,_wing(.7705,.7705,2.349),WING,coat)
			_panel(b,side,_behind(_wing(.962,1.067,2.437)),WING,coat,.014,wagon)
			_panel(b,side,_leaf(-.956,-1.061,-.2525),LEVELS,coat)
			_panel(b,side,[-1.001,-.5,0.,.5,1.001].map(func(s: float) -> Vector3: return Vector3(s,.236,s)),[.236,.262,.298],shade)
			for end: int in [-1,1]:
				_housing(b,side,end)
		_door(b,1)
		# Between the lamps, in front and behind.
		var low := [.25,.40,KNEE,.77,.835,.866,.880]
		_panel(b,1,_across(.653,.25),low,coat)
		if wagon:
			_panel(b,1,_behind(_across(.565,.25)),[.25,.33,.443],coat)
			_panel(b,1,_behind(_across(.565,.45)),[.45,.52,KNEE,.77,.835,.866,.880],coat,.014,true)
			b.box(Vector3(0,.447,2.10),Vector3(1.1,.04,.03),shade)
		else:
			_panel(b,1,_behind(_across(.565,.25)),low,coat)
			_deck(b,[2.072,2.069,2.060,2.045,2.0,1.85,1.7,1.607],coat)
			_deck(b,[1.599,1.55,1.50],coat)
		_deck(b,[-1.075,-1.15,-1.3,-1.5,-1.7,-1.88,-2.0,-2.045,-2.060,-2.069,-2.072],coat,.008)
		_deck(b,[-.985,-1.02,-1.067],coat)
		_roof(b,wagon)

	# The dark bottom of a gap between two panels, a finger under the skin. `foot` and `head` are places as in _skin.
	func _gap(b: Press, side: int, foot: float, head: float, rises := false) -> void:
		var rows: Array[PackedVector3Array] = []
		for y: float in [.305 if absf(foot) < LONG-TURN else .25,.40,KNEE,.77,.835,.862]:
			var row := PackedVector3Array()
			for step: int in [-1,1]:
				var s := lerpf(foot,head,clampf((y-.305)/(KNEE-.305),0,1))+step*.02
				var p := _skin(s,y,1. if rises else 0.)
				p -= Vector3(.013,0,0) if absf(s) < LONG-TURN else Vector3(0,0,-.013*signf(s))
				row.push_back(p*Vector3(side,1,1))
			if side < 0:
				row.reverse()
			rows.push_back(row)
		b.cover(rows,_tint(seam))

	# The place on the skin of the nose that lies `x` from the middle.
	func _nose(x: float) -> float:
		return LONG+TURN*(PI/2-2)+.9-x

	# A flared lip folded round the edge of the opening for a wheel, and a dark tub that keeps the road out of the car.
	func _housing(b: Press, side: int, ahead: int) -> void:
		var arch := _arch()
		var lip: Array[PackedVector3Array] = []
		for cut in LIP:
			var row := PackedVector3Array()
			for i in range(-2,arch.size()+2):
				var at := arch[clampi(i,0,arch.size()-1)]
				at.y = maxf(at.y,.236 if at.x < 0 else .250)
				var a := PI*clampf((i-1)/20.,0,1)
				# It dies away at both feet: the three last points share the last centimetre and a half.
				var last := mini(i+2,arch.size()+1-i)
				var full: float = [0.,.7,1.][mini(last,2)]
				if last < 3:
					at.y += [0.,.0035,.0140][last]
				at += Vector2(-cos(a)/.385,sin(a)/.335).normalized()*lerpf(.004,cut.x,full)
				row.push_back((_skin(ahead*(1.39+at.x),at.y)+Vector3(lerpf(-.010,cut.y,full),0,0))*Vector3(side,1,1))
			if side*ahead < 0:
				row.reverse()
			lip.push_back(row)
		b.cover(lip,_tint(paint))
		if side*ahead < 0:
			arch.reverse()
		var tub: Array[PackedVector3Array] = [PackedVector3Array(),PackedVector3Array(),PackedVector3Array()]
		var out := Vector3(side,1,-ahead)
		for at in arch:
			var up := at.y-.322
			tub[0].push_back(Vector3(.655,.25,1.39+at.x*.7)*out)
			tub[1].push_back(Vector3(.655,maxf(.25,.322+up*1.04),1.39+at.x*1.04)*out)
			tub[2].push_back((_skin(ahead*(1.39+at.x*1.02),maxf(.25,.322+up*1.02))-Vector3(.007,0,0))*Vector3(side,1,1))
		b.cover(tub,Color(_tint(INK),.8))

	func _roof(b: Press, wagon: bool) -> void:
		var coat := _tint(paint)
		var shade := _tint(seam)
		var end := 2.075 if wagon else 1.165
		b.frame = Transform3D(UPWARDS,Vector3(0,0,(end-.631)*.5))
		Cues.slab(b,Vector2(1.70,end+.631),.13,[coat,Vector2(.055,1.424),Vector2(.006,1.4245),Vector2(0,1.431),Vector2(0,1.441),
				Vector2(.006,1.456),Vector2(.019,1.474),Vector2(.040,1.490),Vector2(.070,1.502),Vector2(.115,1.5095),
				Vector2(.20,1.5145),Vector2(.38,1.518),Vector2(.85,1.520)],5)
		b.frame = Transform3D.IDENTITY
		for side: int in [-1,1]:
			var out := Vector3(side,1,1)
			_bead(b,side,-.48,end-.15,Vector2(.853,1.436))
			_pillar(b,Vector3(.817,.862,-1.033)*out,Vector3(.801,1.452,-.555)*out,Vector2(.062,.100),Vector2(.060,.085),coat)
			_pillar(b,Vector3(.769,.380,.254)*out,Vector3(.804,1.440,.254)*out,Vector2(.048,.084),Vector2(.058,.076),shade,false)
			if wagon:
				_pillar(b,Vector3(.784,.840,1.088)*out,Vector3(.804,1.440,1.088)*out,Vector2(.048,.082),Vector2(.060,.074),coat,false)
				_tail_post(b,side,coat)
			else:
				_pillar(b,Vector3(.812,.850,1.560)*out,Vector3(.799,1.452,1.074)*out,Vector2(.074,.193),Vector2(.070,.157),coat)
				b.rod(Vector3(.812,.870,1.066)*out,Vector3(.806,1.440,1.066)*out,.0085,_tint(INK),8)
		# Rubber round the glass, with a bright line let into it.
		for pane: Array in [[Vector3(0,1.162,-.79),.68,Vector2(1.575,.735),AHEAD],
				[Vector3(0,1.206,2.018),-.12,Vector2(1.55,.500),Basis.IDENTITY] if wagon else
				[Vector3(0,1.16,1.31),-.68,Vector2(1.575,.715),Basis.IDENTITY]]:
			b.frame = Transform3D(Basis(Vector3.RIGHT,pane[1])*pane[3],pane[0])
			Cues.slab(b,pane[2],.075,[Color(_tint(INK),.8),Vector2(0,-.010),Vector2(0,.005),Vector2(.006,.0095),_tint(STEEL),
					Vector2(.011,.0120),Vector2(.0155,.0095),Color(_tint(INK),.8),Vector2(.0240,.0040),Vector2(.0240,-.010)],4)
		b.frame = Transform3D.IDENTITY

	# A line of bright trim along the skin, half round, with round ends.
	func _strip(b: Press, side: int, from: float, to: float) -> void:
		var steps := ceili((to-from-.028)/.28)
		var marks: Array[Vector2] = [Vector2(from,0),Vector2(from+.0035,.66)]   # (place, how much of the section)
		for i in steps+1:
			marks.push_back(Vector2(lerpf(from+.014,to-.014,float(i)/steps),1))
		marks.append_array([Vector2(to-.0035,.66),Vector2(to,0)])
		var rows: Array[PackedVector3Array] = []
		for cut in TRIM:
			var row := PackedVector3Array()
			for mark in marks:
				row.push_back((_skin(mark.x,.683+cut.x*mark.y)+Vector3(lerpf(-.002,cut.y,mark.y),0,0))*Vector3(side,1,1))
			if side < 0:
				row.reverse()
			rows.push_back(row)
		b.cover(rows,_tint(STEEL))

	# A pull handle on two feet, with its lock behind it.
	func _handle(b: Press, side: int, z: float) -> void:
		var chrome := _tint(STEEL)
		var at := _skin(-z,.772)
		var out := Vector3(side,1,1)
		var bar := Press.bend([(at+Vector3(-.022,0,-.076))*out,(at+Vector3(.022,0,-.070))*out,(at+Vector3(.022,0,.070))*out,
				(at+Vector3(-.022,0,.076))*out],.026,.22)
		b.sweep(bar,[chrome,Vector2(.0165,0),Vector2(.0165,Press.length(bar))],12,Vector2(1,.55),Vector3.UP)
		b.turn((at+Vector3(-.004,0,.112))*out,Vector3(side,0,0),[chrome,Vector2(.0135,.002),Vector2(.0128,.0070),Vector2(.0100,.0086),
				_tint(INK),Vector2(.0060,.0076),Vector2(0,.0070)],14)

	# A bright bead with round ends, under a window or along the roof.
	func _bead(b: Press, side: int, from: float, to: float, at := Vector2(.819,.884)) -> void:
		b.turn(Vector3(side*at.x,at.y,from),Vector3.BACK,[_tint(STEEL),Vector2(0,0),Vector2(.0044,.0012),Vector2(.0064,.0052),
				Vector2(.0064,to-from-.0052),Vector2(.0044,to-from-.0012),Vector2(0,to-from)],8)

	func _door(b: Press, side: int) -> void:
		var coat := _tint(paint)
		var ink := _tint(INK)
		var chrome := _tint(STEEL)
		var out := Vector3(side,1,1)
		_panel(b,side,_leaf(-.2475,-.2475,.765),LEVELS,coat,.045 if side < 0 else .014)
		_strip(b,side,-.240,.758)
		_handle(b,side,.102)
		_bead(b,side,-.745,.2505)
		var arm := Press.flow([Vector3(.842,.868,-.690)*out,Vector3(.885,.903,-.690)*out,Vector3(.950,.945,-.690)*out],3)
		b.sweep(arm,[ink,Vector2(.026,.006),Vector2(.017,.030),Vector2(.0125,Press.length(arm))],10,Vector2(1,.7),Vector3.BACK)
		b.frame.origin = Vector3(1.007*side,.959,-.690)
		Cues.slab(b,Vector2(.183,.103),.049,[coat,Vector2(.0515,-.0375),Vector2(.025,-.0345),Vector2(.009,-.0255),Vector2(.0015,-.010),
				Vector2(0,.006),Vector2(0,.024),chrome,Vector2(.0030,.0305),Vector2(.0075,.0320),_tint(BLUE),Vector2(.0110,.0290),
				Vector2(.0515,.0290)],6)
		b.frame = Transform3D.IDENTITY

	# The way round an end of the car, for its bumper: in plan a round-cornered bow.
	func _bow(end: int, y: float) -> PackedVector3Array:
		var path := PackedVector3Array()
		for i in 21:
			var k := mini(i,20-i)
			var p := Vector2(.888,2.03)
			if k > 0 and k < 8:
				var a := PI/2*(k-1)/6
				p = Vector2(.768+.120*cos(a),2.108+.120*sin(a))
			elif k > 7:
				p = Vector2([.52,.26,0.][k-8],2.228)
			path.push_back(Vector3(p.x if i < 10 else -p.x,y,end*(p.y-.022*pow(p.x/.9,2))))
		return path

	func _brightwork(b: Press, wagon: bool) -> void:
		var coat := _tint(paint)
		var shade := _tint(seam)
		var ink := _tint(INK)
		var chrome := _tint(STEEL)
		var rubber := Color(ink,.8)
		for side: int in [-1,1]:
			_strip(b,side,.776,1.985)
			_strip(b,side,-1.054,-.260)
			_strip(b,side,-1.985,-1.074)
			_handle(b,side,.847)
			_bead(b,side,.2535,1.052)
			# A headlamp in its painted ring: a bright rim, and a shallow dome of glass over the reflector.
			b.turn(Vector3(side*.656,.664,-2.10),Vector3.FORWARD,[shade,Vector2(.157,.030),Vector2(.157,.086),
					Vector2(.1530,.0990),Vector2(.1445,.1050),chrome,Vector2(.1405,.1180),Vector2(.1320,.1275),
					Vector2(.1230,.1280),Vector2(.1170,.1235),_tint("dcb765"),Vector2(.1060,.1300),
					_tint("fbe298"),Vector2(.0720,.1360),_tint("fff3bd"),Vector2(0,.1400)],36)
			b.frame = Transform3D(Basis(Vector3.BACK,side*.5)*AHEAD,Vector3(side*.656-side*.034,.714,-2.2330))
			Cues.slab(b,Vector2(.074,.034),.017,[_tint("fffdf0"),Vector2(0,0),Vector2(.004,.0036),Vector2(.017,.0050)],5)
			b.frame = Transform3D.IDENTITY
			b.turn(Vector3(side*.692,.593,2.12),Vector3.BACK,[shade,Vector2(.112,.010),Vector2(.112,.058),
					Vector2(.1080,.0675),Vector2(.1000,.0705),chrome,Vector2(.0955,.0785),Vector2(.0850,.0765),
					_tint("ff392a"),Vector2(.0640,.0820),_tint("c21d20"),Vector2(.0600,.0805),_tint("ff5a44"),
					Vector2(.0560,.0822),Vector2(0,.0850)],32)
			b.frame.origin = Vector3(side*.382,.620,2.158)
			Cues.slab(b,Vector2(.112,.031),.0155,[chrome,Vector2(0,-.02),Vector2(0,.010),Vector2(.004,.0165),Vector2(.0155,.019)],3)
			b.frame = Transform3D.IDENTITY
			b.turn(Vector3(side*.56,.234,1.86),Vector3.BACK,[chrome,Vector2(.036,0),Vector2(.036,.364),Vector2(.0390,.373),
					Vector2(.0350,.380),ink,Vector2(.0315,.374),Vector2(.0310,.250),Vector2(0,.250)],16)
		# The flap over the filler cap.
		b.turn(_skin(-1.72,.786)-Vector3(.005,0,0),Vector3(1,.13,0).normalized(),[shade,Vector2(.050,.0056),Vector2(.0465,.0058),coat,
				Vector2(.0460,.0040),Vector2(.0450,.0085),Vector2(.0420,.0098),Vector2(0,.0105)],20)
		# Finely rounded outside. The side towards the car needs no more than a cut corner.
		var full := Press.plate(Vector2(.141,.058),.024,4)
		var bars := PackedVector2Array([full[0],full[4]])+full.slice(5,15)+PackedVector2Array([full[15],full[19]])
		for end: int in [-1,1]:
			var turned := AHEAD if end < 0 else Basis.IDENTITY
			b.frame = Transform3D.IDENTITY
			var bow := _bow(end,.361)
			if end > 0:
				bow.reverse()
			b.rail(bow,bars,Vector3.UP,.028,chrome)
			var strip := PackedVector3Array()
			for x: float in [.78,.52,.26,0.,-.26,-.52,-.78]:
				strip.push_back(Vector3(x,.352,end*(2.256-.022*pow(x/.9,2))))
			var run := Press.length(strip)
			b.sweep(strip,[rubber,Vector2(0,0),Vector2(.0145,.004),Vector2(.0185,.020),Vector2(.0185,run-.020),Vector2(.0145,run-.004),
					Vector2(0,run)],8,Vector2(1,.52),Vector3.UP)
			for side: int in [-1,1]:
				b.frame = Transform3D(turned,Vector3(side*.40,.361,end*2.238))
				Cues.slab(b,Vector2(.052,.184),.025,[chrome,Vector2(0,-.02),Vector2(0,.014),Vector2(.0045,.021),rubber,Vector2(.009,.0295),
						Vector2(.026,.032)],3)
			# The front plate hangs in the gap between the grille and the bumper.
			b.frame = Transform3D(turned,Vector3(0,.4935 if end < 0 else .537,end*2.166))
			Cues.slab(b,Vector2(.334,.118 if end < 0 else .131),.012,[ink,Vector2(0,-.02),Vector2(0,.0050),Vector2(.0025,.0070),
					Vector2(.0095,.0070),_tint(CREAM),Vector2(.0110,.0090),Vector2(.0655,.0090)],2)
			for i in 6:
				b.box(Vector3((i-2.5)*.043,0,.0090),Vector3(.022,.061,.003),_tint("556a8c"))
		# Upright bars, set back in a bright frame.
		b.frame = Transform3D(AHEAD,Vector3(0,.662,-2.150))
		Cues.slab(b,Vector2(.958,.221),.050,[chrome,Vector2(0,0),Vector2(0,.063),Vector2(.0035,.0715),Vector2(.0095,.0750),
				Vector2(.0160,.0725),Vector2(.0195,.0650),ink,Vector2(.0195,.0300),Vector2(.1105,.0300)],4)
		for i in 15:
			var x := (i-7)*.0605
			b.sweep(PackedVector3Array([Vector3(x,-.094,.056),Vector3(x,.094,.056)]),[chrome,Vector2(.0165,0),Vector2(.0165,.188)],8,
					Vector2(1,.75),Vector3.RIGHT)
		b.frame = Transform3D.IDENTITY
		if wagon:
			var grip := Press.bend([Vector3(-.122,.930,2.075),Vector3(-.108,.930,2.112),Vector3(.108,.930,2.112),Vector3(.122,.930,2.075)],.02,.3)
			b.sweep(grip,[chrome,Vector2(.0185,0),Vector2(.0185,Press.length(grip))],10,Vector2(1,.55),Vector3.UP)
			b.turn(Vector3(0,.880,-2.013),Vector3.UP,[chrome,Vector2(.021,0),Vector2(.0200,.0060),Vector2(.0100,.0110),Vector2(.0070,.0220),
					Vector2(.0085,.0500)],14)
			b.hoop(Vector3(0,.962,-2.013),Vector3.BACK,.0325,.0088,chrome,22,8)

	# Two rails on rubber feet, joined by three bars.
	func _rack(b: Press) -> void:
		var chrome := _tint(STEEL)
		var rubber := Color(_tint(INK),.8)
		for side: int in [-1,1]:
			# The legs stand upright, so that each foot closes round its pipe.
			var rail := Press.bend([Vector3(side*.644,1.510,-.235),Vector3(side*.644,1.611,-.235),Vector3(side*.644,1.611,1.895),
					Vector3(side*.644,1.510,1.895)],.055,.26)
			b.pipe(rail,.0195,.0195,chrome,16)
			b.rod(Vector3(side*.644,1.510,.83),Vector3(side*.644,1.605,.83),.0145,chrome,12)
			for foot: Vector2 in [Vector2(-.235,.0195),Vector2(.83,.0145),Vector2(1.895,.0195)]:
				b.turn(Vector3(side*.644,1.505,foot.x),Vector3.UP,[rubber,Vector2(.0350,.006),Vector2(.0350,.0150),Vector2(.0325,.0195),
						Vector2(foot.y+.0055,.0240),Vector2(foot.y+.0040,.0315),Vector2(foot.y-.0015,.0335)],26)
		for z: float in [-.115,.844,1.77]:
			var bar := PackedVector3Array([Vector3(-.632,1.600,z),Vector3(.632,1.600,z)])
			b.sweep(bar,[chrome,Vector2(.022,0),Vector2(.022,1.264)],10,Vector2(1,.52),Vector3.BACK)

	# A cushion with soft edges. Its front looks along the z of `turned`. A free one is closed behind.
	func _pad(b: Press, turned: Basis, at: Vector3, size: Vector3, puff: float, tint: Color, steps := 2, free := false) -> void:
		b.frame = Transform3D(turned,at)
		var d := size.z*.5
		var half := minf(size.x,size.y)*.5
		# A narrow pad gets a lower crown, or a ridge runs along its top.
		var crown := minf(puff*.2,maxf(0,half-puff*.95)*.12)
		var layers := [tint,Vector2(0,d-puff),Vector2(puff*.25,d-puff*.35),Vector2(puff*.95,d+puff*.02),Vector2(half,d+puff*.02+crown)]
		if steps > 3:
			layers.insert(3,Vector2(puff*.56,d-puff*.09))
		if free:
			layers = [tint,Vector2(half,-d),Vector2(puff*.75,-d),Vector2(puff*.12,-d+puff*.35),Vector2(0,-d+puff*.9)]+layers.slice(1)
		else:
			layers.insert(1,Vector2(0,-d))
		Cues.slab(b,Vector2(size.x,size.y),minf(puff*1.5,half),layers,steps)
		b.frame = Transform3D.IDENTITY

	# Upholstery in soft pleats, darker down in the seams.
	func _quilt(b: Press, turned: Basis, at: Vector3, size: Vector2, pleats: int, puff: float, tint: Color) -> void:
		b.frame = Transform3D(turned,at)
		var rows: Array[PackedVector3Array] = []
		for v: Vector2 in [Vector2(0,-.4),Vector2(.045,1),Vector2(.955,1),Vector2(1,-.4)]:
			var row := PackedVector3Array()
			for i in pleats*4+1:
				row.push_back(Vector3((i/(pleats*4.)-.5)*size.x,(v.x-.5)*size.y,v.y*puff*[.12,.80,1.,.80][i%4]))
			rows.push_back(row)
		var first := b._colors.size()
		b.cover(rows,tint)
		for i in range(first,b._colors.size()):
			if (i-first)%(pleats*4+1)%4 == 0:
				b._colors[i] = tint.darkened(.42)
		b.frame = Transform3D.IDENTITY

	func _furnish(b: Press, wagon: bool) -> void:
		var hide := _tint(VINYL)
		var pale := _tint(TAN)
		var ink := _tint(INK)
		var chrome := _tint(STEEL)
		var end := 2.075 if wagon else 1.165
		_pad(b,UPWARDS,Vector3(0,.36,0),Vector3(1.60,1.98,.044),.012,hide)
		_pad(b,UPWARDS,Vector3(0,.455,.11),Vector3(.20,1.42,.17),.05,ink)
		_pad(b,Basis.IDENTITY,Vector3(0,.605,-.764),Vector3(1.52,.43,.315),.04,hide)
		_pad(b,DOWNWARDS,Vector3(0,1.412,(end-.638)*.5),Vector3(1.60,end+.49,.03),.010,_tint("7c2452" if wagon else VINYL))
		_dash(b)
		for side: int in [-1,1]:
			_seat(b,side*.40)
			_pad(b,Basis(Vector3.RIGHT,.47),Vector3(side*.40,1.355,-.51),Vector3(.39,.102,.022),.010,hide,3,true)
			b.rod(Vector3(side*.40-.185,1.401,-.488),Vector3(side*.40+.185,1.401,-.488),.0045,chrome)
			if side > 0:
				_card(b,side,-.759,.241)
			_card(b,side,.259,.985)
			# It ends inside the foot of the last pillar, and lies further in than that foot.
			var last := 1.99 if wagon else 1.47
			_pad(b,Basis(Vector3.UP,-side*PI/2),Vector3(side*.783,.862,(last+.99)*.5),Vector3(last-.99,.045,.050),.014,hide)
		_pad(b,UPWARDS,Vector3(0,.505,.736),Vector3(1.53,.418,.238),.05,pale)
		var back := Basis(Vector3.RIGHT,LEAN)*AHEAD
		_pad(b,back,Vector3(0,.928,.975),Vector3(1.48,.552,.166),.05,hide,3,true)
		_quilt(b,back,Vector3(0,.985,.880),Vector2(1.40,.300),15,.020,pale)
		if wagon:
			# A load floor with runners, and the lining of the tailgate.
			_pad(b,UPWARDS,Vector3(0,.853,1.545),Vector3(1.60,1.0,.036),.010,hide)
			for i in 5:
				b.rod(Vector3((i-2)*.31,.8735,1.09),Vector3((i-2)*.31,.8735,2.0),.006,chrome)
			_pad(b,AHEAD,Vector3(0,.900,2.052),Vector3(1.50,.135,.036),.012,hide)
		else:
			_pad(b,UPWARDS,Vector3(0,.868,1.29),Vector3(1.56,.50,.028),.010,hide)
			for side: int in [-1,1]:
				b.frame = Transform3D(UPWARDS,Vector3(side*.45,.884,1.30))
				Cues.slab(b,Vector2(.24,.13),.06,[ink,Vector2(0,-.004),Vector2(0,.003),Vector2(.005,.006),Vector2(.012,.003),Vector2(.065,.004)],6)
			b.frame = Transform3D.IDENTITY

	func _seat(b: Press, x: float) -> void:
		var hide := _tint(VINYL)
		var pale := _tint(TAN)
		var back := Basis(Vector3.RIGHT,LEAN)*AHEAD
		_pad(b,UPWARDS,Vector3(x,.455,.026),Vector3(.622,.444,.150),.035,hide)
		_pad(b,UPWARDS,Vector3(x,.556,.026),Vector3(.606,.440,.066),.030,pale)
		_quilt(b,UPWARDS,Vector3(x,.5960,.036),Vector2(.50,.36),6,.010,pale)
		_pad(b,back,Vector3(x,.791,.277),Vector3(.65,.553,.119),.050,hide,6,true)
		_quilt(b,back,Vector3(x,.790,.2060),Vector2(.53,.401),6,.020,pale)
		_pad(b,back,Vector3(x,1.060,.285),Vector3(.386,.090,.102),.036,hide,5,true)   # wider than the rest that sits in it
		for side: int in [-1,1]:
			b.rod(Vector3(x+side*.09,1.04,.302),Vector3(x+side*.09,1.12,.312),.0075,_tint(STEEL),6)
		_pad(b,back,Vector3(x,1.132,.318),Vector3(.354,.176,.130),.052,pale,6,true)

	# The inside of a door: a padded panel under a rail, with an arm rest, a pull and a pocket.
	func _card(b: Press, side: int, from: float, to: float) -> void:
		var hide := _tint(VINYL)
		var chrome := _tint(STEEL)
		var inwards := Basis(Vector3.UP,-side*PI/2)
		var z := (from+to)*.5
		var long := to-from
		_pad(b,inwards,Vector3(side*.800,.606,z),Vector3(long-.008,.46,.060),.016,_tint(TAN))
		_pad(b,inwards,Vector3(side*.785,.860,z),Vector3(long-.008,.052,.072),.020,hide)
		_pad(b,inwards,Vector3(side*.750,.738,z+.08),Vector3(long*.46,.070,.066),.028,hide,4)
		_pad(b,inwards,Vector3(side*.767,.482,z),Vector3(long*.70,.150,.034),.014,hide)
		b.pipe(Press.bend([Vector3(side*.776,.800,z-.200),Vector3(side*.752,.800,z-.190),Vector3(side*.752,.800,z-.080),
				Vector3(side*.776,.800,z-.070)],.016,.6),.0065,.0065,chrome,6)
		b.turn(Vector3(side*.772,.640,z-.150),Vector3(-side,0,0),[chrome,Vector2(.020,0),Vector2(.018,.006),Vector2(0,.012)],10)
		b.rod(Vector3(side*.762,.640,z-.150),Vector3(side*.750,.572,z-.170),.0055,chrome)

	func _dash(b: Press) -> void:
		var hide := _tint(VINYL)
		var ink := _tint(INK)
		var chrome := _tint(STEEL)
		var cream := _tint(CREAM)
		_pad(b,Basis.IDENTITY,Vector3(0,.888,-.773),Vector3(1.524,.152,.419),.030,hide,2,true)
		_pad(b,UPWARDS,Vector3(0,.960,-.773),Vector3(1.527,.434,.036),.016,ink,5)
		b.rod(Vector3(-.735,.926,-.5535),Vector3(.735,.926,-.5535),.0050,chrome)
		# A round instrument in a hood of its own.
		_pad(b,UPWARDS,Vector3(-.40,.990,-.650),Vector3(.363,.200,.070),.034,ink,5)
		b.turn(Vector3(-.40,.996,-.700),Vector3.BACK,[ink,Vector2(0,0),Vector2(.066,.004),Vector2(.086,.020),Vector2(.0935,.050),
				Vector2(.0935,.185),Vector2(.0885,.194),Vector2(.0825,.188),Vector2(.0815,.166),
				chrome,Vector2(.0790,.1685),Vector2(.0750,.1650),ink.darkened(.4),Vector2(0,.1610)],26)
		for i in 13:
			b.frame = Transform3D(Basis(Vector3.FORWARD,-2.15+i*4.3/12),Vector3(-.40,.996,-.5385))
			b.box(Vector3(0,.061,0),Vector3(.0045,.014 if i%2 == 0 else .009,.002),cream)
		b.frame = Transform3D.IDENTITY
		# The column, with the lever for the indicators.
		b.pipe(PackedVector3Array([Vector3(-.40,.905,-.575),Vector3(-.40,1.022,-.428)]),.036,.031,ink,14)
		b.pipe(Press.flow([Vector3(-.42,1.000,-.452),Vector3(-.485,1.022,-.440),Vector3(-.565,1.046,-.418)],2),.0045,.0045,chrome,6)
		b.ball(Vector3(-.572,1.048,-.416),Vector3(.014,.009,.009),ink,8,6)
		# The radio.
		b.frame.origin = Vector3(0,.887,-.514)
		Cues.slab(b,Vector2(.292,.199),.024,[ink,Vector2(0,-.06),Vector2(0,.0540),Vector2(.0018,.0607),Vector2(.0067,.0657),Vector2(.0135,.0675),
				Vector2(.0995,.0675)],6)
		b.frame.origin.y = .924
		Cues.slab(b,Vector2(.188,.060),.010,[chrome,Vector2(0,.062),Vector2(0,.0700),Vector2(.0025,.0725),Vector2(.0060,.0705),
				_tint("376265"),Vector2(.0065,.0690),Vector2(.030,.0690)],2)
		for i in 11:
			b.box(Vector3((i-5)*.014,0,.0690),Vector3(.0032,.024 if i%2 else .014,.0012),cream)
		b.edge = .0025
		for i in 6:
			b.box(Vector3((i-2.5)*.036,-.060,.0720),Vector3(.030,.026,.018),chrome)
		b.edge = 0
		b.frame = Transform3D.IDENTITY
		for side: int in [-1,1]:
			b.turn(Vector3(side*.120,.924,-.4465),Vector3.BACK,[ink,Vector2(.0225,.003),chrome,Vector2(.0190,.0045),
					Vector2(.0185,.0180),Vector2(.0160,.0212),Vector2(0,.0215)],12)
			# An air vent at each end.
			b.frame.origin = Vector3(side*.655,.892,-.5575)
			Cues.slab(b,Vector2(.128,.066),.014,[chrome,Vector2(0,-.006),Vector2(0,.007),Vector2(.003,.0095),Vector2(.0065,.0070),
					ink,Vector2(.0070,.0010),Vector2(.033,.0010)],2)
			for i in 4:
				b.box(Vector3(0,(i-1.5)*.0125,.0035),Vector3(.112,.0035,.006),ink.lightened(.05))
			b.frame = Transform3D.IDENTITY
		# The glove box.
		b.frame.origin = Vector3(.375,.888,-.5570)
		Cues.slab(b,Vector2(.360,.112),.018,[ink,Vector2(0,-.004),Vector2(0,.0035),hide,Vector2(.0035,.0035),Vector2(.0045,.0065),
				Vector2(.0085,.0085),Vector2(.056,.0095)],3)
		Cues.slab(b,Vector2(.110,.021),.010,[chrome,Vector2(0,.006),Vector2(0,.0130),Vector2(.0025,.0155),Vector2(.0105,.0165)],2)
		b.frame = Transform3D.IDENTITY
		# Between the sun visors.
		b.rod(Vector3(0,1.400,-.560),Vector3(0,1.312,-.594),.0085,ink,8)
		_pad(b,Basis.IDENTITY,Vector3(0,1.292,-.592),Vector3(.271,.086,.036),.018,ink,4,true)
		b.frame.origin = Vector3(0,1.292,-.592)
		Cues.slab(b,Vector2(.250,.066),.022,[chrome,Vector2(0,.012),Vector2(0,.0245),Vector2(.0025,.0260),_tint(BLUE),
				Vector2(.0030,.0250),Vector2(.033,.0250)],3)
		b.frame = Transform3D.IDENTITY
		# Pedals, and the lever for the gears in its rubber boot.
		# Each pedal is a rubber pad on a steel plate, and hangs from under the dashboard on a flat arm.
		for pedal: Array in [[Vector3(-.337,.463,-.545),Vector2(.058,.132)],[Vector3(-.514,.470,-.538),Vector2(.112,.067)]]:
			var at: Vector3 = pedal[0]
			var turned := Basis(Vector3.RIGHT,-.27)
			_pad(b,turned,at,Vector3(pedal[1].x,pedal[1].y,.022),.009,ink,4)
			b.frame = Transform3D(turned,at)
			Cues.slab(b,pedal[1],.013,[chrome,Vector2(.028,-.018),Vector2(.003,-.018),Vector2(.0015,-.010)],3)
			b.frame = Transform3D.IDENTITY
			var hang := Press.flow([Vector3(at.x,.830,-.590),Vector3(at.x,.700,-.592),Vector3(at.x,.560,-.584),at-turned.z*.016],2)
			b.sweep(hang,[chrome,Vector2(.0125,0),Vector2(.0125,Press.length(hang))],8,Vector2(1,.45),Vector3.RIGHT)
		_pad(b,UPWARDS,Vector3(0,.540,.140),Vector3(.172,.370,.092),.030,_tint(TAN))
		b.turn(Vector3(0,.538,-.108),Vector3(0,1,.24).normalized(),[Color(ink,.8),Vector2(.052,-.008),Vector2(.050,.008),Vector2(.034,.016),
				Vector2(.038,.024),Vector2(.026,.032),Vector2(.029,.040),Vector2(.012,.052)],16)
		b.strut(Vector3(0,.575,-.099),Vector3(0,.700,-.069),.0075,chrome,8)
		b.ball(Vector3(0,.716,-.065),Vector3(.025,.027,.025),ink,12,6)

	func _booster(b: Press) -> void:
		# The toy wheel stands on a post of its own, on a padded lap bar.
		soft += ["5a1744","c7569e","891958","be3584","8d1559","aa2372","482044","532354"]
		var back := Basis(Vector3.RIGHT,LEAN)*AHEAD
		_pad(b,UPWARDS,Vector3(.4,.672,-.03),Vector3(.571,.458,.174),.05,_tint("5a1744"),4)
		_pad(b,UPWARDS,Vector3(.4,.766,-.037),Vector3(.477,.403,.069),.034,_tint("c7569e"),4)
		_pad(b,back,Vector3(.4,1.011,.134),Vector3(.516,.634,.107),.045,_tint("891958"),4,true)
		_quilt(b,back,Vector3(.4,1.026,.0695),Vector2(.410,.553),5,.026,_tint("be3584"))
		for s: int in [-1,1]:
			_pad(b,Basis.from_euler(Vector3(LEAN,0,s*-.046))*AHEAD,Vector3(.4+s*.241,1.04,.040),Vector3(.096,.607,.213),.042,_tint("8d1559"),6,true)
			# The arm is narrower than the wing and ends inside it. It is long enough in front to hold the whole lap bar.
			_pad(b,UPWARDS,Vector3(.4+s*.231,.816,-.145),Vector3(.074,.281,.150),.032,_tint("aa2372"),6)
			b.frame = Transform3D(Basis(Vector3.UP,-s*PI/2),Vector3(.4+s*.194,.837,-.219))
			Cues.slab(b,Vector2(.094,.082),.038,[_tint("482044"),Vector2(0,-.004),Vector2(0,.004),Vector2(.0020,.0085),Vector2(.0060,.0100),
					Vector2(.0100,.0085)],6)
			b.frame = Transform3D.IDENTITY
			# Two straps come over the shoulders and meet in a lock.
			var tilt := Basis.from_euler(Vector3(LEAN,0,s*-.217))*AHEAD
			var strap := Press.flow([Vector3(.4+s*.143,1.222,.100),Vector3(.4+s*.141,1.206,.056),Vector3(.4+s*.129,1.136,.040),
					Vector3(.4+s*.090,.960,.016),Vector3(.4+s*.052,.846,-.012),Vector3(.4+s*.022,.815,-.045)],2)
			b.sweep(strap,[_tint("482044"),Vector2(.021,0),Vector2(.021,Press.length(strap))],8,Vector2(1,.24),Vector3.RIGHT)
			b.frame = Transform3D(tilt,Vector3(.4+s*.143,1.214,.066))
			Cues.slab(b,Vector2(.070,.030),.014,[_tint("5a1744"),Vector2(0,-.02),Vector2(0,.002),Vector2(.004,.0055),_tint(INK),Vector2(.0085,.003),
					Vector2(.015,.003)],4)
			b.frame = Transform3D(tilt,Vector3(.4+s*.129,1.136,.036))
			Cues.slab(b,Vector2(.056,.042),.011,[_tint("fda14f"),Vector2(0,-.006),Vector2(0,.006),Vector2(.003,.0095),Vector2(.0085,.0105),
					_tint("d9822f"),Vector2(.0100,.0085),Vector2(.021,.0085)],4)
			b.frame = Transform3D.IDENTITY
		_pad(b,UPWARDS,Vector3(.4,.812,-.056),Vector3(.082,.058,.040),.014,_tint("fda14f"),5)
		_pad(b,UPWARDS,Vector3(.4,.837,-.219),Vector3(.460,.078,.066),.031,_tint("532354"),4,true)
		var post := _tint("201b42")
		b.turn(Vector3(.4,.860,-.222),Vector3.UP,[post,Vector2(.052,0),Vector2(.0505,.007),Vector2(.0440,.0135),Vector2(.0365,.0210),Vector2(.0325,.0340),Vector2(.031,.080),Vector2(.036,.108),
				Vector2(.036,.122),Vector2(.026,.142),Vector2(0,.148)],24)
		b.turn(Vector3(.4,.969,-.190),Vector3(0,-.02,-1).normalized(),[_tint("191b35"),Vector2(0,-.004),Vector2(.024,-.002),Vector2(.030,.006),
				Vector2(.030,.098)],22)

	# The driver's wheel turns with the road, in run().
	func _controls(parent: Node3D) -> void:
		var ink := _tint(INK)
		var chrome := _tint(STEEL)
		var b := Press.new()
		var orange := _tint("ff6540")
		b.sweep(PackedVector3Array([Vector3(0,-.012,0),Vector3(0,.063,0)]),[orange,Vector2(0,0),Vector2(.0038,.002),Vector2(.0014,.073),
				Vector2(0,.075)],6,Vector2(1,.6),Vector3.RIGHT)
		b.turn(Vector3.ZERO,Vector3.BACK,[ink,Vector2(.011,-.002),Vector2(.011,.003),Vector2(.008,.005),Vector2(0,.0055)],12)
		needle = _show(parent,"Speed",b,_seats,Vector3(-.4,.996,-.534))
		b = Press.new()
		var grip := Color(ink,.2)
		b.hoop(Vector3.ZERO,Vector3.BACK,.171,.0165,grip,40,8)
		for out: Vector3 in [Vector3(-1,-.10,0),Vector3(1,-.10,0),Vector3.DOWN]:
			var way := out.normalized()
			b.sweep(Press.flow([way*.045+Vector3.BACK*.004,way*.105+Vector3.FORWARD*.004,way*.163],2),[ink,Vector2(.027,0),Vector2(.0175,.035),
					Vector2(.0150,.080),Vector2(.0195,.120)],8,Vector2(1,.42),way.cross(Vector3.BACK))
		b.turn(Vector3.ZERO,Vector3.BACK,[ink,Vector2(.034,-.085),Vector2(.034,-.040),Vector2(.054,-.026),_tint(VINYL),
				Vector2(.0675,-.010),Vector2(.0675,.008),Vector2(.0600,.0220),Vector2(.0480,.0290),chrome,Vector2(.0425,.0345),
				Vector2(.0390,.0370),Vector2(.0330,.0355),Vector2(0,.0385)],20)
		steering = _show(parent,"Steering",b,_seats,Vector3(-.4,1.055,-.35))
		for part: MeshInstance3D in [needle,steering]:
			part.layers |= Cues.CABIN

	func _little_wheel() -> void:
		var b := Press.new()
		b.hoop(Vector3.ZERO,Vector3.BACK,.127,.0195,_tint("32378f"),48,14)
		for i in 3:
			var way := Vector3.UP.rotated(Vector3.FORWARD,i*TAU/3+PI)
			# From inside the hub to the middle of the rim, wider at both ends.
			b.sweep(PackedVector3Array([way*.030,way*.127]),[_tint("373f9c"),Vector2(.0205,0),Vector2(.0185,.014),Vector2(.0155,.027),Vector2(.0145,.042),
					Vector2(.0150,.058),Vector2(.0170,.072),Vector2(.0185,.080),Vector2(.0185,.097)],14,Vector2(1,.60),way.cross(Vector3.BACK))
		var band := PackedVector3Array()
		for i in 5:
			band.push_back(Vector3.UP.rotated(Vector3.BACK,(i-2)*.055)*.127)
		var run := Press.length(band)
		b.sweep(band,[_tint(CREAM),Vector2(.0170,0),Vector2(.0212,.0012),Vector2(.0222,.0035),Vector2(.0222,run-.0035),Vector2(.0212,run-.0012),
				Vector2(.0170,run)],16)
		b.turn(Vector3.ZERO,Vector3.FORWARD,[_tint("20256b"),Vector2(.030,-.0170),Vector2(.0435,-.0125),Vector2(.0470,-.0030),Vector2(.0470,.0090),
				Vector2(.0440,.0150),Vector2(.0380,.0170),_tint("ffb039"),Vector2(.0372,.0170),Vector2(.0366,.0255),Vector2(.0335,.0300),
				Vector2(.0275,.0315),_tint("ff7137"),Vector2(.0265,.0315),Vector2(.0245,.0350),Vector2(.0150,.0370),Vector2(0,.0375)],32)
		toy = _show(body,"Practice wheel",b,_seats,Vector3(.4,.97,-.299))
		toy.layers |= Cues.CABIN

	# One wheel, turned on a lathe: a tyre with a pale wall, a bright rim with eight holes, and a cap.
	func _tyre() -> Mesh:
		var b := Press.new()
		var ink := _tint(INK)
		var chrome := _tint(STEEL)
		b.turn(Vector3.ZERO,Vector3.RIGHT,[ink,Vector2(0,-.070),Vector2(.250,-.093),Vector2(.297,-.088),Vector2(.3185,-.064),
				Vector2(.322,-.035),Vector2(.322,.035),Vector2(.3185,.064),Vector2(.297,.088),Vector2(.250,.0965),Vector2(.2255,.0985),
				_tint(CREAM),Vector2(.2150,.1035),Vector2(.1875,.1035),chrome,Vector2(.1835,.1105),
				Vector2(.1740,.1100),Vector2(.1640,.1000),Vector2(.1180,.1010),Vector2(.0870,.1070),_tint(EDGE),
				Vector2(.0845,.1160),Vector2(.0560,.1235),Vector2(0,.1260)],40)
		for i in 8:
			b.turn(Vector3(.1003,0,0)+Vector3.UP.rotated(Vector3.RIGHT,i*TAU/8)*.137,Vector3.RIGHT,[chrome,Vector2(.0255,-.002),Vector2(.0230,.0035),
					ink,Vector2(.0205,.0014),Vector2(0,.0014)],12)
		return b.mesh_with(null)

	func _wheel(parent: Node3D, side: int, z: float) -> void:
		var axle := Node3D.new()
		parent.add_child(axle)
		axle.position = Vector3(side*.781,.322,z)
		var part := MeshInstance3D.new()
		part.name = "Wheel"
		part.mesh = rolling
		part.material_override = _tyres
		part.rotation.y = 0. if side > 0 else PI
		part.set_meta(&"no_ink",true)
		axle.add_child(part)
		wheels.append(axle)

	# Clear glass, a little fuller towards the top. Corners run round it from the lower left, seen from outside.
	func _pane(b: Press, a: Vector3, c: Vector3, d: Vector3, e: Vector3, gleam := .17) -> void:
		for band: Array in [[0.,1.,0.,.020,.070 if gleam > 0 else .035],[.14,.29,.22,0.,gleam],[.35,.40,.22,0.,gleam]]:
			if band[4] <= 0:
				continue
			b.face(a.lerp(c,band[0]),a.lerp(c,band[1]),e.lerp(d,band[1]+band[2]),Color(BLUE),e.lerp(d,band[0]+band[2]))
			var n := b._colors.size()
			for i in 4:
				b._colors[n-4+i] = Color(Color.WHITE if band[2] else Color("8fd0f0"),band[3] if i < 2 else band[4])

	func _glazing(glass: Material, wagon: bool) -> void:
		var b := Press.new()
		b.frame = Transform3D(Basis(Vector3.RIGHT,.68)*AHEAD,Vector3(0,1.162,-.79))
		_pane(b,Vector3(-.775,-.355,0),Vector3(.775,-.355,0),Vector3(.775,.355,0),Vector3(-.775,.355,0),0)
		b.frame = Transform3D(Basis(Vector3.RIGHT,-.12),Vector3(0,1.17,2.018)) if wagon else Transform3D(Basis(Vector3.RIGHT,-.68),Vector3(0,1.16,1.31))
		var tall := .275 if wagon else .345
		_pane(b,Vector3(-.775,-tall,0),Vector3(.775,-tall,0),Vector3(.775,tall,0),Vector3(-.775,tall,0),.11)
		b.frame = Transform3D.IDENTITY
		for side: int in [-1,1]:
			if side > 0:
				_side_glass(b,side)
			_pane(b,Vector3(side*.810,.885,1.05 if wagon else 1.50),Vector3(side*.810,.885,.295),Vector3(side*.805,1.435,.295),
					Vector3(side*.805,1.435,1.05 if wagon else 1.09))
			if wagon:
				_pane(b,Vector3(side*.810,.885,1.99),Vector3(side*.810,.885,1.125),Vector3(side*.805,1.435,1.125),Vector3(side*.805,1.435,1.93))
		b.bake(body,"Glazing",glass,0,false)
		if wagon:
			b = Press.new()
			_side_glass(b,-1)
			b.bake(door,"Window",glass,0,false)
			(door.get_child(-1) as Node3D).position = Vector3(.84,0,.768)

	# Runs on past the sloping windscreen.
	func _side_glass(b: Press, side: int) -> void:
		_pane(b,Vector3(side*.810,.885,.215),Vector3(side*.810,.885,-.965),Vector3(side*.805,1.435,-.565),Vector3(side*.805,1.435,.215))

	func run(at: Vector3, yaw: float, distance: float, turn: float, pitch := 0.0) -> void:
		body.transform = Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch), at)
		steering.basis = Basis(Vector3.RIGHT,-.33)*Basis(Vector3.BACK,turn)
		needle.rotation.z = -.55 + .17*sin(distance*.27)
		if toy:
			toy.basis = Basis(Vector3.RIGHT,-.17)*Basis(Vector3.BACK,turn*1.61)
		for axle in wheels:
			var steer := turn*.18 if axle.position.z < 0 else 0.0
			axle.basis = Basis(Vector3.UP,steer)*Basis(Vector3.RIGHT,-distance/.322)
			axle.position.y = .322

	func travelling(marks: Node, seconds: float, slip: float) -> void:
		var dt := seconds-_when
		mark(body.transform, marks, body.position.distance_to(_where)/dt if dt > 0 else 0.0, slip, true)
		_when = seconds
		_where = body.position


const DRIVEWAY_EYE := Vector3(7.786,3.166,20.47)
const DRIVEWAY_AIM := Vector3(9.681,1.927,3.451)
const DRIVEWAY_FOV := 47.0
const STREET := -.333        # where the asphalt is drawn (town/roads.gd), not the land under it
var _saloon := PictureCar.new()
var _wagon := PictureCar.new()
var _parked: Array[Node3D] = []
var _panels: Array[Node3D] = []
var _panel_rest: Array[Transform3D] = []
var _parked_state: Array[bool] = []
var _opener: Node
var _rooms: RoomView
var _driveway := false


func setup(app: Node) -> void:
	_rooms = app.house.view
	_saloon.rolling = _saloon._tyre()
	_wagon.rolling = _saloon.rolling
	_saloon.assemble(self, false)
	_wagon.assemble(self, true)
	for car in [_saloon, _wagon]:
		app.landscape.painted.append_array(car.finishes())
		preload("res://lib/car_shade.gd").under(car.body)
	for item: Node in app.house.behaviours:
		if item.get_script() in [preload("res://behaviours/homers_car.gd"), preload("res://behaviours/marges_car.gd")]:
			_parked.append(item.prop)
		elif item.get_script() == preload("res://behaviours/garage_door.gd"):
			_opener = item
			_panels.assign(item.sections)
	visibility_changed.connect(_visibility)


func _visibility() -> void:
	if not is_visible_in_tree():
		_stage(false)


func _stage(on: bool) -> void:
	if on == _driveway:
		return
	_driveway = on
	# Open the sightline on the cut. The panels still hide the tools until
	# they roll up. The real motor, collisions and saved opening stay put.
	_rooms.staged_shutter = _opener if on else null
	if on:
		for car in _parked:
			_parked_state.append(car.visible)
			car.hide()
		for panel in _panels:
			_panel_rest.append(panel.transform)
	else:
		for i in _parked.size():
			_parked[i].visible = _parked_state[i]
		_parked_state.clear()
		for i in _panels.size():
			_panels[i].transform = _panel_rest[i]
		_panel_rest.clear()


func _lift(fraction: float) -> void:
	# Use the existing roller path without operating the motor or moving its collider.
	if not _opener or _panels.is_empty():
		return
	var feet: Array[Vector3] = _opener._feet
	var height: float = _opener._height
	var run := (height + PI*.1)*fraction
	for i in _panels.size():
		var base := feet[i].y-feet[0].y
		var top := feet[i+1].y-feet[0].y if i+1 < feet.size() else height
		var low: Vector2 = _opener._track(run+base)
		var high: Vector2 = _opener._track(run+top)
		var tip := atan2(high.x-low.x,high.y-low.y)
		var foot := feet[0] + Vector3(0,low.y,-low.x)
		_panels[i].transform = Transform3D(Basis(Vector3.RIGHT,-tip),foot) * Transform3D(Basis(),-feet[i]) * _opener._shut[i]


func _view(camera: Camera3D, eye: Vector3, aim: Vector3, angle: float) -> void:
	camera.fov = angle
	camera.global_transform = Transform3D(Basis.looking_at(aim-eye),eye)


func pose(camera: Camera3D, seconds: float) -> void:
	_stage(seconds >= 60.643907)
	_saloon.body.visible = seconds < 54.095698 or _driveway
	_wagon.body.visible = seconds >= 54.095698
	_saloon.door.rotation.y = 0
	if _driveway:
		_home(camera,seconds)
	elif seconds < 54.095698:
		_sedan(camera,seconds)
	else:
		_steering(camera,seconds)


func _sedan(camera: Camera3D, t: float) -> void:
	var travel := (t-43.585)*12.5
	var swerve := smoothstep(46.41,47.29,t)
	var at := Vector3(-74+travel,STREET,18.31+1.16*swerve)
	var yaw := -PI/2 - .204*sin(PI*swerve)
	_saloon.run(at,yaw,travel,-1.2*sin(PI*swerve)+.08*sin(travel*.56))
	if t < 46.504782:
		var push := smoothstep(43.585,44.233,t)
		var tilt := .014*sin(t*14)
		var eye := Vector3(4.44,1.33,-8.62).lerp(Vector3(.241,1.123+tilt,-2.726),push)
		var aim := Vector3(0,.82,0).lerp(Vector3(-.123,1.091,-.137),push)
		_view(camera,_saloon.body.global_transform * eye,_saloon.body.global_transform * aim,lerpf(32,22,push))
	else:
		_view(camera,Vector3(-29.6,.002,18.381),Vector3(-36,.397,19.45),40)


# Put the wheels where they are at this moment and let them mark the road. The director runs the whole
# drive through this once, before the film starts.
func roll(marks: Node, camera: Camera3D, seconds: float) -> void:
	pose(camera, seconds)
	# The sedan slides as it cuts between the lanes.
	var slip := smoothstep(46.41,46.72,seconds)-smoothstep(47.24,47.63,seconds) if not _driveway else 0.0
	for car in [_saloon, _wagon]:
		if car.body.visible:
			car.travelling(marks, seconds, slip)


func _steering(camera: Camera3D, t: float) -> void:
	# Intercut the wheel and long lens shots. The road always moves past the seats.
	var left := smoothstep(53.9,54.24,t)-smoothstep(54.28,54.79,t)
	var right := smoothstep(54.86,55.19,t)-smoothstep(55.34,55.84,t)
	var skid := smoothstep(56.01,56.48,t)-smoothstep(56.63,57.09,t)
	var turn := 1.21*(left-right+skid)+.21*sin((t-54.1)*5.46)
	var distance := (t-54.095698)*16.5
	var at := Vector3(128.0-distance,STREET,15.17+.33*sin(distance*.2))
	_wagon.run(at,PI/2+.16*turn,distance,turn)
	# The two short honks have separate attacks. Depress the toy hub
	# and let the wheel spring back between them.
	var beep := smoothstep(59.325,59.394,t)-smoothstep(59.55,59.68,t)
	beep += smoothstep(59.787,59.86,t)-smoothstep(60.01,60.17,t)
	_wagon.toy.position.z = -.299+.037*beep
	_wagon.toy.scale = Vector3.ONE*(1.-.146*beep)
	if t >= 54.846448 and t < 55.346948:
		_view(camera,Vector3(105.71,3.61,20.52),Vector3(110.49,.301,15.33),43)
	elif t >= 56.05599 and t < 56.639907:
		_view(camera,Vector3(83.892,-.121,13.73),Vector3(93,.551,15.19),39)
	else:
		var reveal := smoothstep(56.639907,57.31,t)
		var x := lerpf(.4,0,reveal)
		var eye := Vector3(x,1.161+.008*sin(t*19),lerpf(-.73,-1.366,reveal))
		var aim := Vector3(x,1.058+.092*reveal,-.108)
		_view(camera,_wagon.body.global_transform * eye,_wagon.body.global_transform * aim,lerpf(48,43,reveal))
		camera.rotate_object_local(Vector3.FORWARD,.058*turn+.032*beep)


# How high our drive is drawn, from the garage at the level of the house down to the walk and the street (town/home/home.gd,
# _drive: four flat rows, and the last one, from 9.305, is a little steeper). A tyre goes over the gutter at its foot
# without dipping in.
func _height(z: float) -> float:
	return maxf(-.33*maxf(z-3.98,0)/7.5-.0156*clampf((z-9.305)/1.775,0,1),-.328)-.005*clampf((z-13.45)/.52,0,1)


# Both axles stand on it, and the car lies between them.
func _drive(car: PictureCar, x: float, z: float, turn: float) -> void:
	var front := _height(z-1.39)
	var back := _height(z+1.39)
	car.run(Vector3(x,(front+back)*.5,z),0,16-z,turn,asin((front-back)/2.78))


func _home(camera: Camera3D, t: float) -> void:
	var brake := clampf((t-60.975)/1.267,0,1)
	var z := 6.612 + 10.66*pow(1-brake,1.65)
	if t < 60.975:
		# In from the street, as the wagon does below. A wide picture shows it.
		var back := 13.88*(60.975-t)
		var bend := minf(back/2.6,PI/2)
		_saloon.run(Vector3(15.085+2.6*(1-cos(bend))+maxf(0,back-2.6*PI/2),STREET,17.272+2.6*sin(bend)),
				bend,-1.272-back,.12-1.1*sin(2*bend))
	else:
		_drive(_saloon,15.085,z,.12*(1-brake))
	_lift(smoothstep(61.718,62.595,t))
	_saloon.door.rotation.y = -.87*(smoothstep(62.91,63.15,t)-smoothstep(64.18,64.40,t))
	# Let the impacts read through the suspension, with no impulses
	# applied to the player's parked car. The wheels stay on the drive.
	var roof := sin(PI*clampf((t-62.56)/.27,0,1))
	var jolt := sin(PI*clampf((t-64.25)/.35,0,1))
	_saloon.body.position.y -= .058*roof
	_saloon.body.rotate_object_local(Vector3.BACK,.046*jolt)
	for axle in _saloon.wheels:
		axle.position.y = .322+.058*roof-axle.position.x*tan(.046*jolt)
	_wagon.toy.scale = Vector3.ONE
	_wagon.toy.position.z = -.299
	if t < 65.37:
		# Along the street and round into the drive. From the side you see it come.
		var back := 11.4*(65.37-t)
		var bend := minf(back/2.6,PI/2)
		_wagon.run(Vector3(12.748+2.6*(1-cos(bend))+maxf(0,back-2.6*PI/2),STREET,16.692+2.6*sin(bend)),
				bend,-.692-back,-1.1*sin(2*bend))
	else:
		var u := clampf((t-65.37)/1.96,0,1)
		var stop := 1.062 + 15.63*pow(1-u,1.43)
		var align := smoothstep(2.44,5.96,stop)
		_drive(_wagon,13.288-.54*align,stop,.13*sin(PI*align))
	if t < 66.274532:
		var settle := smoothstep(60.643907,62.066,t)
		var eye := DRIVEWAY_EYE.lerp(Vector3(9.65,3.312,13.774),settle)
		var aim := DRIVEWAY_AIM.lerp(Vector3(14.124,1.095,5.268),settle)
		# Follow the bicycle through the foreground without losing its wheels.
		var dip := smoothstep(63.04,64.09,t)-smoothstep(64.96,66.17,t)
		aim += Vector3(-.64,-.83,.94)*dip
		_view(camera,eye,aim,lerpf(DRIVEWAY_FOV,37,settle)+6.3*dip)
	else:
		# The kitchen entrance is on the west wall in this house.
		var pan := smoothstep(66.274532,67.507,t)
		# Ride ahead of the windscreen posts even at the outside of the pan.
		var eye := _wagon.body.global_transform * Vector3(-.57*pan,1.27,-1.22)
		var aim := Vector3(12.771,1.092,-1.642).lerp(Vector3(11.132,1.08,-1.048),pan)
		_view(camera,eye,aim,lerpf(56,53,pan))
