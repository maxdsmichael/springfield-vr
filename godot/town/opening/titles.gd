extends Node3D
## The lettering and the end television are meshes. The clouds are the town sky's own drawings
## (shaders/clouds.gdshaderinc) on flat cards, all in one draw call.
const Batch := preload("res://town/exteriors/batch.gd")
const Solids := preload("res://town/exteriors/solids.gd")
const Cues := preload("res://town/opening/cues.gd")
const GOLD := Color("ffdc4b")
const SKY := Color("67b8f5")
const INK := Color("201832")
const RUBY := Color("a25481")
# The clouds, back to front: [drawing, x, y, z, size, sideways, upward, when it starts, haze].
# A negative size mirrors the drawing. The first are far off and only drift. The bank covers the
# frame, then parts round the title. Its last two come to rest in the lower corners.
const FAR := [
		[7, -7.8, 5.7, -5.6, 3.1, 0., 0., 0., .42], [4, 8.6, 3.5, -5.4, -3.7, 0., 0., 0., .36],
		[3, -11.6, -1.9, -5.2, 3.3, 0., 0., 0., .30], [1, 5.4, -4.6, -5., -3.4, 0., 0., 0., .34]]
const BANK := [
		[1, -6.2, 7.1, 1.6, 8.6, -12.4, 2.2, 1.30, .05], [6, 7.3, 6.8, 1.7, -8.8, 12., 2., 1.36, .05],
		[5, -1.2, 4.1, 1.9, 9.4, -16.6, 1.6, 1.22, .03], [2, 8.8, 2.4, 2.1, 9., 8.9, .7, 1.42, .02],
		[0, -9.6, .7, 2.4, -9.4, -7.4, .3, 1.48, .02], [6, 2.6, .1, 2.7, 9.8, 14.9, -.3, 1.26, 0.],
		[5, 10.6, -3.6, 3.2, -9., 6.1, -.7, 1.60, 0.], [2, -5.4, -3., 3.5, -9.8, -11.6, -.8, 1.34, 0.],
		[0, 6.1, -6.3, 4., 9.2, 4.6, -.45, 1.52, 0.], [5, -6.9, -6.9, 4.3, 9.6, -4., -.3, 1.46, 0.]]
# The bank that comes up over the letters as the camera dives, and hides the cut to the town.
const RISE := [
		[2, -2.6, .75, .32, 4.6, -.4, 0., 5.18, 0.], [6, 2.9, .85, .38, -4.7, .4, 0., 5.24, 0.],
		[0, .5, .35, .46, 5., 0., 0., 5.34, 0.], [5, -1.9, -.55, .54, -4.9, 0., 0., 5.08, 0.],
		[5, .75, -.62, .62, 7.4, 0., 0., 5.16, 0.]]
# The same white, seen from the other side of the cut: placed before the lens, two metres off. The
# nearest is so close that it fills any frame, as the last one before the cut did. Then left and
# right take turns to slide away, nearest first: [drawing, x, y, z, size].
const PART := [
		[7, 1.7, .95, -2.36, -2.5], [1, -1.9, .75, -2.32, 2.9], [6, 2., .1, -2.28, -3.3],
		[2, -1.9, -.35, -2.24, -3.5], [0, 1.9, -.75, -2.2, 3.8], [5, -1.3, -.55, -2.12, -5.4],
		[5, -2.6, -.6, -2., 7.8]]
const CUT := 160.          # the film's first cut, inside the white
const CLEAR := 200.        # by this frame the last cloud has left the picture
const WIDEST := 2.1        # a little over half the width two metres from the lens, at 16:9
const BESIDE := 25.        # metres to the same bank again, on both sides of a wider frame
var _clouds := MultiMeshInstance3D.new()
var _air := ShaderMaterial.new()
var _back := ShaderMaterial.new()
var _letters: Array[Node3D] = []
var _title := Node3D.new()
var _fade := ColorRect.new()
var _set := Node3D.new()
var _room := Node3D.new()   # the walls round the last set, for someone who can look behind them
var _around := false
var _seat := Vector3.ZERO    # where the eye is among the cards
var _grown := Vector3.ONE    # how much larger the whole group is
var _credit: Array[Node3D] = []
var _paint := StandardMaterial3D.new()


func setup() -> void:
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# This canvas is part of the desktop-only stage. An opaque frame also
	# masks residual sky light while the camera is still behind the clouds.
	var matte := CanvasLayer.new()
	add_child(matte)
	matte.add_child(_fade)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.hide()
	visibility_changed.connect(_hide_matte)
	add_child(_title)
	add_child(_set)
	position.y = 260.0
	_backdrop()
	_air.shader = preload("res://town/opening/cloud_card.gdshader")
	_air.set_shader_parameter("cloud_atlas", preload("res://textures/clouds.png"))
	var card := QuadMesh.new()
	card.size = Vector2(2., 1.)
	card.material = _air
	var cards := MultiMesh.new()
	cards.transform_format = MultiMesh.TRANSFORM_3D
	cards.use_custom_data = true
	cards.mesh = card
	cards.instance_count = FAR.size() + BANK.size()*3 + RISE.size()
	_clouds.multimesh = cards
	_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clouds.custom_aabb = AABB(Vector3(-60,-60,-60),Vector3(120,120,120))
	_clouds.set_meta(&"no_ink", true)
	add_child(_clouds)
	var words := ["SPRINGFIELD", "V R"]
	for j in 2:
		var word: String = words[j]
		for i in word.length():
			if word[i] == " ":
				continue
			var letter := Node3D.new()
			_title.add_child(letter)
			_letters.append(letter)
			var span := 1.18 if j==0 else .91
			var x := (i-(word.length()-1)*.5)*span
			letter.position = Vector3(x,1.1-j*2.13+.11*sin(i*2.17),.05*cos(i))
			letter.rotation.z = sin(i*4.1)*.096
			var b := Batch.new()
			for k in 4:
				b.lettering(word[i],Vector3(.032*(3-k),.031*(k-3),.028*k),
						span*1.02,1.48 if j==0 else 1.21, GOLD if k==3 else Color("c27039"))
			b.bake(letter,"Type",_paint,0)
	_receiver()


# The noon sky of the town's dome, from the horizon's pale blue to the deeper blue overhead.
func _backdrop() -> void:
	var fall := Gradient.new()
	fall.offsets = PackedFloat32Array([0., .38, .5, .64, 1.])
	fall.colors = PackedColorArray([Color("0f5cc4"), Color("2474d6"), Color("3f95e4"), Color("7cc3f0"), Color("a9dcf4")])
	var paint := GradientTexture2D.new()
	paint.gradient = fall
	paint.width = 4
	paint.height = 512
	paint.fill_to = Vector2(0,1)
	_back.shader = preload("res://town/opening/title_sky.gdshader")
	_back.set_shader_parameter("noon", paint)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(118,46)
	sheet.material = _back
	var sky := MeshInstance3D.new()
	sky.name = "Title sky"
	sky.mesh = sheet
	sky.position.z = -7
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.set_meta(&"no_ink", true)
	_title.add_child(sky)


# Both sides of the cloud wipe use the same hour and bank of cloud as the street.
func set_sky(hour: float, cover: float, season: String, mode: String, holiday: String) -> void:
	var snow := float(Settings.SNOW_LEVELS.get(mode, 0)) / 3.0
	for material: ShaderMaterial in [_air, _back]:
		material.set_shader_parameter("hour", hour)
		material.set_shader_parameter("overcast", cover)
		material.set_shader_parameter("snow", minf(snow, 1.0))
	_back.set_shader_parameter("fall", season == "autumn")
	_back.set_shader_parameter("rain", mode in ["rain", "storm", "hurricane"])
	_back.set_shader_parameter("gale", mode in ["hurricane", "blizzard"])
	_back.set_shader_parameter("halloween", holiday == "halloween")
	_back.set_shader_parameter("lights", ["christmas", "hanukkah", "holidays", "july4"].find(holiday) + 1)


# The stage looks alike at every hour, so its light is painted on: a soft lamp from the upper left, and a shine where
# an edge turns towards it. A colour that is not quite opaque glows, or brings its own light: it stays as it is.
func _light(b: Solids) -> void:
	var lamp := Vector3(-.36,.72,.59)
	for i in b._points.size():
		var tint := b._colors[i]
		if tint.a == 1.:
			var n := b._normals[i]
			var p := b._points[i]
			var shine := pow(maxf(0.,n.dot((lamp+p.direction_to(Vector3(0,0,6.57))).normalized())),36.)
			var much := (.41+.10*n.y+maxf(0.,n.dot(lamp)))*(1.+.02*p.y-.012*p.x)
			tint = (tint.srgb_to_linear()*much).lerp(Color(1,.93,.90),.26*shine).linear_to_srgb()
		tint.a = 1.
		b._colors[i] = tint


# Rings in one plane or on a gentle slope, from the outside in. Their colours run into each other.
func _blend(b: Solids, rings: Array[PackedVector3Array], tints: Array) -> void:
	var first := b._points.size()
	var plain := PackedColorArray()
	plain.resize(rings.size())
	b.skin(rings,plain)
	for i in b._points.size()-first:
		b._colors[first+i] = tints[i/rings[0].size()]


# How near a point lies to a block: one against it, and nothing from `reach` on.
func _near(p: Vector2, middle: Vector2, half: Vector2, reach: float) -> float:
	return 1.-smoothstep(0.,reach,((p-middle).abs()-half).max(Vector2.ZERO).length())


# The soft shadow of something that stands on a flat face.
func _halo(b: Solids, z: float, size: Vector2, radius: float, reach: float, ground: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := []
	var fall := b.frame.basis.inverse()*Vector3(.3,-.6,0)
	for step: Vector2 in [Vector2(1,0),Vector2(.55,.14),Vector2(.22,.36),Vector2(-.05,.55)]:
		var out := reach*step.x
		var ring := PackedVector3Array()
		for p in Solids.plate(size+Vector2.ONE*out*2,radius+out,7):
			ring.push_back(Vector3(p.x,p.y,z)+fall*out)
		rings.push_back(ring)
		tints.push_back(ground.darkened(step.y))
	_blend(b,rings,tints)


# The last picture: a set from the seventies, with a video player on top.
func _receiver() -> void:
	const EndCard := preload("res://town/opening/end_card.gd")
	const FACE := -.125   # the front of the cabinet
	var b := Solids.new()
	var frame_tint := Color("723966")
	# The wall goes on past the edges of a 32:9 frame. The set throws a wide shadow on it.
	var wall := func(p: Vector2) -> Color:
		var past := ((p-Vector2(.4,-.6)).abs()-Vector2(3.5,2.6)).max(Vector2.ZERO).length()
		var much := lerpf(.60,1.05,smoothstep(0.,2.4,past))-.13*smoothstep(3.6,9.,(p*Vector2(.75,1.)).length())
		return Color((Color("d77996").srgb_to_linear()*much).linear_to_srgb(),.99)
	var near := range(-12,13).map(func(i: int) -> float: return i*.62)
	Cues.sheet(b,[-19.,-14.,-10.]+near+[10.,14.,19.],[-9.,-6.5]+near.slice(5,20)+[6.5,9.],-2.4,wall)
	b.frame.origin = Vector3(0,-.18,-.82)
	Cues.slab(b,Vector2(7.24,5.26),.22,[INK,Vector2(.06,-.55),Vector2(0,-.49),Vector2(0,.50),Vector2(.02,.535),Vector2(.06,.55),
			Vector2(.30,.55)],6)
	b.frame.origin = Vector3(0,-.16,FACE)
	Cues.slab(b,Vector2(7.08,5.09),.17,[RUBY,Vector2(.012,-.27),Vector2(0,-.23),Vector2(0,-.125),Vector2(.008,-.080),Vector2(.028,-.042),
			Vector2(.058,-.016),Vector2(.095,-.003),Vector2(.14,0),Vector2(2.545,0)],6)
	# One sheet over its face has the soft shadows of all that stands on it. They fall to the lower right.
	b.frame.origin = Vector3(0,0,FACE+.002)
	var shaded := func(p: Vector2) -> Color:
		var q := p-Vector2(.035,-.07)
		var much := 1.-.55*_near(q,Vector2(-.49,-.20),Vector2(2.70,2.15),.24)
		much *= 1.-.40*_near(q,Vector2(2.87,-1.27),Vector2(.44,.89),.12)
		for y: float in [1.39,.53]:
			much *= 1.-.55*(1.-smoothstep(.34,.52,q.distance_to(Vector2(2.87,y))))
		return RUBY.darkened(1.-much)
	var right := range(19).map(func(i: int) -> float: return 2.32+i*.06)
	Cues.sheet(b,[-3.40,-3.35,-3.29,-3.0,-1.5,0.,1.5,2.1]+right,[-2.56,-2.51,-2.46,-2.40,-2.32,-2.24,-2.16,-2.05,-1.2,-.45,-.34,-.26,-.18]
			+range(35).map(func(i: int) -> float: return -.08+i*.06)+[2.02,2.07,2.12,2.18,2.24],0,shaded)
	# A moulded frame round the picture.
	b.frame.origin = Vector3(-.49,-.20,FACE)
	Cues.slab(b,Vector2(5.63,4.54),.17,[frame_tint,Vector2(0,-.01),Vector2(0,.052),Vector2(.006,.084),Vector2(.021,.108),Vector2(.043,.117),
			Vector2(.066,.110),Vector2(.084,.090),Vector2(.097,.056),Vector2(.104,.015)],6)
	# The dark mask rises to the tube, and next to it catches the light of the picture.
	b.frame.origin = Vector3(-.49,-.18,.01)
	b.panel(0,0,-.10,5.5,4.4,INK.darkened(.2))
	var mask: Array[PackedVector3Array] = [PackedVector3Array(),PackedVector3Array(),PackedVector3Array(),PackedVector3Array()]
	for i in 96:
		var ray := Vector2.from_angle(i*TAU/96)
		var rim := ray*pow(absf(ray.x)**5+absf(ray.y)**5,-.2)*EndCard.HALF
		var way := rim.normalized()
		var edge := way*minf(2.74/maxf(absf(way.x),.001),2.20/maxf(absf(way.y),.001))
		var high := .27-.03*rim.x*rim.x-.034*rim.y*rim.y
		for k in 4:
			var u: float = [0.,.45,.8,1.004][k]
			var p := edge.lerp(rim,u)
			mask[k].push_back(Vector3(p.x,p.y,lerpf(-.07,high,u*u)))
	_blend(b,mask,[0.,.02,.10,.32].map(func(much: float) -> Color: return Color(INK.darkened(.2).lerp(Color("496de3"),much),.99)))
	_dial(b,Vector3(2.87,1.39,FACE),.66)
	_dial(b,Vector3(2.87,.53,FACE),-1.07)
	# The loudspeaker: ribs over a dark hollow.
	b.frame.origin = Vector3(2.87,-1.27,FACE)
	Cues.slab(b,Vector2(.96,1.86),.07,[Color("cb7698"),Vector2(0,-.004),Vector2(.003,.014),Vector2(.012,.024),Vector2(.024,.024),Vector2(.034,.014),
			Vector2(.038,-.002),Color("332047"),Vector2(.038,.004),Vector2(.48,.004)],4)
	for i in 6:
		b.frame.origin.x = 2.545+i*.13
		Cues.slab(b,Vector2(.066,1.79),.018,[RUBY,Vector2(0,0),Vector2(0,.034),Vector2(.006,.048),Vector2(.017,.056),Vector2(.033,.058)],2)
	_player(b)
	_light(b)
	b.bake(_set,"Tube",_paint,0)
	_walls()
	var tube := EndCard.glass()
	for j in 2:
		var item := EndCard.new()
		_set.add_child(item)
		item.setup(tube, j == 1)
		_credit.append(item)


# A collar with marks, a ribbed knob, and a grip across it with a bright line that points.
func _dial(b: Solids, at: Vector3, turned: float) -> void:
	var pale := Color("88a9c0")
	b.frame = Transform3D(Basis.IDENTITY,at)
	b.turn(Vector3.ZERO,Vector3.BACK,[INK,Vector2(.385,0),Vector2(.385,.076),Vector2(.380,.092),Vector2(.369,.100),Vector2(.342,.100),
			Vector2(.335,.090),Vector2(.334,.050),Vector2(.290,.049)],48)
	for i in 11:
		b.frame.basis = Basis(Vector3.BACK,(i-5)*.47)
		b.panel(0,.356,.1015,.011,.024,pale)
	b.frame.basis = Basis(Vector3.BACK,turned)
	var ribs: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for step: Vector3 in [Vector3(.318,.050,.011),Vector3(.318,.158,.011),Vector3(.314,.172,.009),Vector3(.306,.181,.003),Vector3(.297,.185,0)]:
		var ring := PackedVector3Array()
		for i in 72:
			var ray := Vector2.from_angle(i*TAU/72)*(step.x+(step.z if i%3 == 0 else 0.))
			ring.push_back(Vector3(ray.x,ray.y,step.y))
		ribs.push_back(ring)
		tints.push_back(Color("58779b"))
	b.skin(ribs,tints)
	b.turn(Vector3.ZERO,Vector3.BACK,[pale,Vector2(.299,.180),Vector2(.297,.187),Vector2(.289,.191),Vector2(.280,.189),Vector2(.272,.184),
			Vector2(0,.184)],48)
	_halo(b,.1855,Vector2(.38,.095),.046,.045,pale)
	Cues.slab(b,Vector2(.60,.095),.047,[INK,Vector2(0,.170),Vector2(0,.258),Vector2(.006,.273),Vector2(.018,.283),Vector2(.0475,.286)],5)
	b.frame.origin += b.frame.basis.x*.196
	Cues.slab(b,Vector2(.154,.031),.013,[Color("ffe488"),Vector2(0,.280),Vector2(.002,.289),Vector2(.0155,.290)],3)
	b.frame = Transform3D.IDENTITY


# The video player: a slot with its flap, a lamp, a lit display and a row of keys.
func _player(b: Solids) -> void:
	var coat := Color("322659")
	const FRONT := -.26
	b.frame = Transform3D(Basis.IDENTITY,Vector3(0,2.79,-.56))
	Cues.slab(b,Vector2(3.21,.59),.05,[coat,Vector2(.02,-.30),Vector2(0,-.27),Vector2(0,.255),Vector2(.007,.279),Vector2(.021,.294),Vector2(.042,.299),
			Vector2(.065,.30),Vector2(.295,.30)],5)
	for side: int in [-1,1]:
		b.turn(Vector3(side*1.32,-.345,.17),Vector3.UP,[INK,Vector2(.085,0),Vector2(.095,.012),Vector2(.095,.060)],20)
	b.frame.origin = Vector3(-.3,2.79,FRONT)
	Cues.slab(b,Vector2(2.04,.29),.035,[coat.lightened(.10),Vector2(0,-.002),Vector2(.003,.010),Vector2(.012,.015),Vector2(.022,.010),Vector2(.027,0),
			Color("180e2e"),Vector2(.028,.002),Vector2(.145,.002)],4)
	b.frame.origin.y = 2.797
	Cues.slab(b,Vector2(1.89,.158),.016,[Color("2a1d4b"),Vector2(0,0),Vector2(0,.007),Vector2(.004,.013),Vector2(.013,.016),Vector2(.020,.016),Vector2(.079,.016)],3)
	b.frame.origin.y = 2.746
	Cues.slab(b,Vector2(1.83,.035),.012,[Color("4a3170"),Vector2(0,.012),Vector2(.003,.021),Vector2(.010,.025),Vector2(.0175,.025)],3)
	b.frame.origin = Vector3(.88,2.79,FRONT)
	b.turn(Vector3.ZERO,Vector3.BACK,[INK,Vector2(.064,-.002),Vector2(.062,.008),Vector2(.052,.011),Vector2(.047,.006),
			Color("f46967",.99),Vector2(.046,.008),Vector2(.034,.021),Color("ff938c",.99),Vector2(.030,.023),Vector2(0,.030)],26)
	b.frame.origin.x = 1.21
	Cues.slab(b,Vector2(.262,.152),.022,[INK,Vector2(0,-.002),Vector2(.003,.009),Vector2(.010,.013),Vector2(.019,.009),Vector2(.024,.001)],4)
	Cues.sheet(b,[-.108,-.05,0.,.05,.108],[-.053,-.02,.02,.053],.004,func(p: Vector2) -> Color:
			return Color(SKY.lightened(.28).lerp(SKY.darkened(.10),smoothstep(.1,1.2,(p/Vector2(.105,.05)).length())),.99))
	for i in 5:
		b.frame.origin = Vector3(.852+i*.112,2.628,FRONT)
		Cues.slab(b,Vector2(.088,.040),.012,[Color("594181"),Vector2(0,-.002),Vector2(0,.010),Vector2(.003,.017),Vector2(.010,.020),Vector2(.020,.020)],3)
	b.frame = Transform3D.IDENTITY


# The room round the set, for the ride in a headset. It is darker towards its corners.
func _walls() -> void:
	_set.add_child(_room)
	_room.hide()
	var b := Solids.new()
	for side: Array in [[Vector3(0,-4.2,4.4),Basis(Vector3.RIGHT,-PI/2),Vector2(19.6,14.2),"a8567a"],
			[Vector3(0,6.5,4.4),Basis(Vector3.RIGHT,PI/2),Vector2(19.6,14.2),"e39ab2"],
			[Vector3(0,1.15,11.5),Basis(Vector3.UP,PI),Vector2(19.6,10.7),"c96c8b"],
			[Vector3(9.8,1.15,4.4),Basis(Vector3.UP,-PI/2),Vector2(14.2,10.7),"cf7190"],
			[Vector3(-9.8,1.15,4.4),Basis(Vector3.UP,PI/2),Vector2(14.2,10.7),"cf7190"]]:
		b.frame = Transform3D(side[1],side[0])
		var half: Vector2 = side[2]*.5
		var tint := Color(side[3]).srgb_to_linear()
		var across := [0.,.4,1.,1.9,3.3].map(func(d: float) -> float: return d-half.x)
		var up := [0.,.4,1.,1.9,3.3].map(func(d: float) -> float: return d-half.y)
		Cues.sheet(b,across+[0.]+_mirrored(across),up+[0.]+_mirrored(up),0,func(p: Vector2) -> Color:
				var edge := half-p.abs()
				var much := lerpf(.62,1.04,smoothstep(0.,3.3,edge.x)*smoothstep(0.,3.3,edge.y))
				return Color((tint*much).linear_to_srgb(),.99))
	# Skirting boards.
	b.frame = Transform3D.IDENTITY
	b.edge = .03
	var board := Color("8d4a72")
	for side: int in [-1,1]:
		b.box(Vector3(side*9.76,-4.05,4.4),Vector3(.08,.30,14.2),board)
	b.box(Vector3(0,-4.05,11.46),Vector3(19.6,.30,.08),board)
	b.box(Vector3(0,-4.05,-2.36),Vector3(19.6,.30,.08),board)
	b.edge = 0
	# What the set stands on: a low cupboard with two doors.
	var wood := Color("5c305f")
	b.frame = Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(0,-2.85,-1.1))
	Cues.slab(b,Vector2(6.1,2.1),.09,[Color("7a4275"),Vector2(.30,-.045),Vector2(.012,-.045),Vector2(0,-.034),Vector2(0,.020),Vector2(.008,.036),
			Vector2(.024,.044),Vector2(.06,.045),Vector2(1.05,.045)],4)
	b.frame = Transform3D(Basis.IDENTITY,Vector3(0,-3.47,-1.1))
	Cues.slab(b,Vector2(5.7,1.22),.05,[wood,Vector2(0,-.95),Vector2(0,.90),Vector2(.010,.933),Vector2(.028,.947),Vector2(.05,.95),Vector2(.61,.95)],3)
	b.box(Vector3(0,-.655,-.04),Vector3(5.3,.15,1.7),INK)
	for side: int in [-1,1]:
		b.frame.origin = Vector3(side*1.39,-3.47,-.15)
		_halo(b,.002,Vector2(2.62,1.02),.06,.05,wood)
		Cues.slab(b,Vector2(2.62,1.02),.06,[Color("6d3a6c"),Vector2(0,0),Vector2(0,.030),Vector2(.008,.043),Vector2(.022,.050),Vector2(.12,.050),
				Vector2(.135,.040),Vector2(.15,.036),Vector2(.51,.036)],3)
		b.turn(Vector3(-side*1.18,.10,.045),Vector3.BACK,[Color("ffe488"),Vector2(.030,0),Vector2(.024,.030),Vector2(.042,.052),Vector2(.052,.075),
				Vector2(.044,.096),Vector2(.022,.106),Vector2(0,.108)],20)
	b.frame = Transform3D.IDENTITY
	_light(b)
	b.bake(_room,"Room",_paint,0)


func _mirrored(line: Array) -> Array:
	var other := line.map(func(d: float) -> float: return -d)
	other.reverse()
	return other


func _hide_matte() -> void:
	if not is_visible_in_tree():
		_fade.hide()


func pose(camera: Camera3D, t: float) -> void:
	# Keep the opening dark until frame 25, then reveal the layers over 12 frames.
	_fade.visible = t < 1.57
	if _fade.visible:
		var light := clampf((t*24000./1001.-24.)/12.,0.,1.)
		_fade.color = Color(0,0,0,1.-light)
	_title.visible = t < 7
	_clouds.visible = _title.visible
	_set.visible = not _title.visible
	if _set.visible:
		_credit[0].visible = t < 1810./(24000./1001)
		_credit[1].visible = not _credit[0].visible
		camera.global_transform = Transform3D(Basis.IDENTITY, global_position+Vector3(0,0,6.57))
		camera.fov = 49
		return
	_clouds.transform = Transform3D.IDENTITY
	var wide := _wide(camera) > 1.02
	var d := lerpf(21,1.45,pow(clampf((t-4.3)/2.4,0,1),2.35))
	_seat = Vector3(.03,0,d)
	_grown = Vector3.ONE
	_air.set_shader_parameter("film_time", t)
	_back.set_shader_parameter("film_time", t)
	var n := 0
	for group: Array in [FAR, BANK, RISE]:
		for c: Array in group:
			var at := Vector3(c[1],c[2],c[3])
			var drift := .16*sin(t*.41+n*1.9)
			if group == RISE:
				# Up from below the frame, slowing as it closes over the lens.
				var u := clampf((t-c[7])/1.32,0.,1.)
				at += Vector3(c[5]*(1.-u),-11.5*pow(1.-u,1.7),0)
			else:
				var u := clampf((t-c[7])/3.7,0.,1.)
				var parted := 1.-pow(1.-u*u*(3.-2.*u),1.35)
				at += Vector3(c[5]*parted+drift,c[6]*parted+.05*sin(t*.63+n),0)
				if group == FAR:
					at.x += .11*t
				elif wide:   # drawn before the middle ones, which lie over them
					for side: float in [-1.,1.]:
						_card(n,at+Vector3(side*(BESIDE+absf(c[5])*parted)-c[5]*parted,0,-.05),c[4],c[0],c[8])
						n += 1
			_card(n,at,c[4],c[0],c[8],group != RISE)
			n += 1
	_clouds.multimesh.visible_instance_count = n
	for i in _letters.size():
		var at := 3.01+.045*i
		var u := smoothstep(at,at+.49,t)
		_letters[i].visible = u > .001
		_letters[i].scale = Vector3.ONE*maxf(.01,u*(1+.12*sin((u-.38)*PI*1.6)))
	camera.global_transform = Transform3D(Basis.IDENTITY,global_position+_seat)
	camera.fov = 46


# For the ride in a headset (ride.gd): the real sky and the town below are all round you.
func surround(on: bool) -> void:
	_around = on
	_title.get_node("Title sky").visible = not on
	_room.visible = on


# How much wider the picture is than 16:9.
func _wide(camera: Camera3D) -> float:
	if _around:
		return 2.6
	var size := camera.get_viewport().get_visible_rect().size
	return maxf(1.,size.x/size.y*9./16.)


func _card(i: int, at: Vector3, size: float, drawing: int, haze: float, turns := true) -> void:
	var basis_ := Basis.from_scale(Vector3(size,absf(size),1.))
	if _around and turns:   # to face you: from the side a card is a sheet of paper
		var way := _seat-at*_grown
		basis_ = Basis.from_scale(Vector3.ONE/_grown)*Basis(Vector3.UP,atan2(way.x,way.z))*Basis.from_scale(_grown)*basis_
	_clouds.multimesh.set_instance_transform(i,Transform3D(basis_,at))
	_clouds.multimesh.set_instance_custom_data(i,Color(drawing,haze,i*1.3))


# Over the first second of the town, the same clouds open from the middle of the picture outwards.
func part(camera: Camera3D, frame: float) -> void:
	_title.hide()
	_set.hide()
	_fade.hide()
	_clouds.show()
	# In a wider picture they are as much larger, and part as much further.
	var wide := _wide(camera)
	_seat = Vector3.ZERO
	_grown = Vector3(wide,wide,1.)
	_clouds.global_transform = camera.global_transform.scaled_local(_grown)
	_air.set_shader_parameter("film_time", frame*1001./24000.)
	for i in PART.size():
		var c: Array = PART[i]
		var late := (PART.size()-1-i)*2.1
		var u := clampf((frame-CUT-late)/(CLEAR-CUT-PART.size()*2.1),0.,1.)
		u = pow(u,1.3)
		# Growing as it nears the lens, until the whole card is past the widest frame's edge.
		var size: float = c[4]*(1.+.4*u)
		var gone := signf(c[1] if i < PART.size()-1 else -1.)*(absf(size)+WIDEST)
		var z: float = lerpf(c[3],40.,pow(u,3.)) if _around else c[3]   # past you and away behind
		_card(i,Vector3(lerpf(c[1],gone,u),c[2]*(1.+.5*u),z),size,c[0],0.)
	_clouds.multimesh.visible_instance_count = PART.size()
