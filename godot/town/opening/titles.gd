extends Node3D
## The lettering, billowing cloud banks and the end television are all meshes.
const Batch := preload("res://town/exteriors/batch.gd")
const GOLD := Color("ffdc4b")
const SKY := Color("67b8f5")
const INK := Color("201832")
const RUBY := Color("a25481")
var _clouds: Array[Node3D] = []
var _letters: Array[Node3D] = []
var _title := Node3D.new()
var _fade := ColorRect.new()
var _set := Node3D.new()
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
	var sky := Batch.new()
	sky.panel(0,0,-7,118,80,SKY)
	sky.bake(_title,"Morning",_paint,0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 742
	for j in 8:
		var bank := Node3D.new()
		_title.add_child(bank)
		_clouds.append(bank)
		var b := Batch.new()
		for i in 13:
			var x := (i-6)*1.41
			var y := rng.randf_range(-.51,.52)
			var r := rng.randf_range(1.01,2.16)
			var height := rng.randf_range(1.,2.06)
			_disc(b,Vector3(x,y,.01*i),r,height,Color("e2aaa5"))
			_disc(b,Vector3(x,y+.09,.01*i+.003),r-.02,height-.04,Color("f1d6be"))
			_disc(b,Vector3(x,y+.38,.01*i+.006),r*.91,height*.8,Color("fff2d5"))
		b.bake(bank,"Cloud",_paint,0)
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


func _disc(b: RefCounted, p: Vector3, w: float, h: float, tint: Color) -> void:
	for k in 32:
		var a := Vector2.from_angle(k*TAU/32.)
		var c := Vector2.from_angle((k+1)*TAU/32.)
		b.face(p,p+Vector3(w*a.x,h*a.y,0),p+Vector3(w*c.x,h*c.y,0),tint)


func _receiver() -> void:
	var b := Batch.new()
	b.panel(0,0,-2.4,26,18,Color("d77996"))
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
	# The director switches between two cues. Both use the same tube,
	# camera and raster so nothing moves underneath a scanning phone.
	var tube := QuadMesh.new()
	tube.size = Vector2(5.24,4.22)
	for j in 2:
		var signal_material := ShaderMaterial.new()
		signal_material.shader = preload("res://town/opening/tube.gdshader")
		signal_material.set_shader_parameter(&"artwork",preload("res://town/opening/broadcast.svg"))
		signal_material.set_shader_parameter(&"closing",j == 1)
		var item := MeshInstance3D.new()
		item.mesh = tube
		item.material_override = signal_material
		item.position = Vector3(-.49,-.18,.01)
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		item.set_meta(&"no_ink",true)
		_set.add_child(item)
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
	_set.visible = not _title.visible
	if _set.visible:
		_credit[0].visible = t < 1810./(24000./1001)
		_credit[1].visible = not _credit[0].visible
		camera.global_transform = Transform3D(Basis.IDENTITY, global_position+Vector3(0,0,6.57))
		camera.fov = 49
		return
	for i in _clouds.size():
		var side := 1. if i%2 else -1.
		var row := floorf(i*.5)
		var x := 8.64+(6.4+row*1.26)*smoothstep(1.27,5.87,t)+.9*sin(t*.54+i)
		_clouds[i].position = Vector3(x*side, (row-1.5)*3.1, 3.1+row*.62+i*.016)
	for i in _letters.size():
		var at := 3.01+.045*i
		var u := smoothstep(at,at+.49,t)
		_letters[i].visible = u > .001
		_letters[i].scale = Vector3.ONE*maxf(.01,u*(1+.12*sin((u-.38)*PI*1.6)))
	var d := lerpf(21,1.45,pow(clampf((t-4.3)/2.4,0,1),2.35))
	camera.global_transform = Transform3D(Basis.IDENTITY,global_position+Vector3(.03,0,d))
	camera.fov = 46
