extends Node3D
## The lettering and the end television are meshes. The clouds are the town sky's own drawings
## (shaders/clouds.gdshaderinc) on flat cards, all in one draw call.
const Batch := preload("res://town/exteriors/batch.gd")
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


func _disc(b: RefCounted, p: Vector3, w: float, h: float, tint: Color) -> void:
	for k in 32:
		var a := Vector2.from_angle(k*TAU/32.)
		var c := Vector2.from_angle((k+1)*TAU/32.)
		b.face(p,p+Vector3(w*a.x,h*a.y,0),p+Vector3(w*c.x,h*c.y,0),tint)


func _receiver() -> void:
	var b := Batch.new()
	b.panel(0,0,-2.4,38,18,Color("d77996"))   # past the edges of a 32:9 frame
	b.box(Vector3(0,2.79,-.56),Vector3(3.21,.59,.6),Color("322659"))
	b.panel(0,3.045,-.25,3.09,.034,Color("594181"))
	b.panel(-.3,2.79,-.24,1.98,.23,Color("180e2e"))
	b.panel(-.3,2.746,-.23,1.83,.035,Color("392454"))
	_disc(b,Vector3(.88,2.79,-.23),.046,.046,Color("f46967"))
	b.panel(1.21,2.79,-.23,.21,.1,SKY)
	b.box(Vector3(0,-.18,-.82),Vector3(7.24,5.26,1.1),INK)
	b.box(Vector3(0,-.16,-.26),Vector3(7.08,5.09,.27),RUBY)
	b.panel(0,2.332,-.12,7.02,.064,Color("d687a3"))
	b.panel(0,-2.62,-.12,7.02,.105,Color("713869"))
	b.panel(-.49,-.20,-.11,5.63,4.54,Color("723966"))
	b.box(Vector3(-.49,-.18,-.16),Vector3(5.52,4.41,.29),INK)
	for j in 2:
		var p := Vector3(2.87,1.39-j*.86,.04)
		_disc(b,p+Vector3(0,-.027,-.02),.409,.409,Color("773b68"))
		_disc(b,p,.385,.385,INK)
		_disc(b,p+Vector3.BACK*.008,.333,.333,Color("58779b"))
		_disc(b,p+Vector3(.0,.03,.016),.309,.301,Color("88a9c0"))
		b.frame = Transform3D(Basis(Vector3.BACK,.66 if j==0 else -1.07),p)
		b.box(Vector3(0,0,.073),Vector3(.64,.095,.096),INK)
		b.panel(.196,0,.124,.154,.031,Color("ffe488"))
		b.frame = Transform3D.IDENTITY
	for i in 7:
		b.panel(2.48+i*.13,-1.28,-.092,.089,1.77,Color("cb7698"))
		b.box(Vector3(2.48+i*.13,-1.26,-.08),Vector3(.068,1.73,.14),Color("332047"))
	b.bake(_set,"Tube",_paint,0)
	_set.add_child(_room)
	_room.hide()
	b = Batch.new()
	b.box(Vector3(0,-3.5,-1.1),Vector3(5.7,1.38,1.9),Color("5c305f"))   # what the set stands on
	b.box(Vector3(0,-2.85,-1.1),Vector3(6.1,.09,2.1),Color("7a4275"))
	b.box(Vector3(0,-4.3,4.4),Vector3(20,.2,14.4),Color("a8567a"))
	b.box(Vector3(0,6.6,4.4),Vector3(20,.2,14.4),Color("e39ab2"))
	b.box(Vector3(0,1.2,11.6),Vector3(20,11,.2),Color("c96c8b"))
	for side: int in [-1,1]:
		b.box(Vector3(9.9*side,1.2,4.4),Vector3(.2,11,14.4),Color("cf7190"))
	b.bake(_room,"Room",_paint,0)
	const EndCard := preload("res://town/opening/end_card.gd")
	var tube := EndCard.glass()
	for j in 2:
		var item := EndCard.new()
		_set.add_child(item)
		item.setup(tube, j == 1)
		_credit.append(item)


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
