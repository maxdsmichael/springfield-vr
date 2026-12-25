extends Node3D
## The PC sedan has the carpet, struts and wire striker in its drawing.
## Fit the trim around them in the same closed body coordinates as sedan.py.
## The original surfaces still take every collision and hand contact.

const Drawn := preload("res://lib/pc_shapes/drawn.gd")
const FELT := Color("705967")
const NAP := Color("594857")
const HEM := Color("8e7380")
const INK := Color("221d29")
const RUBBER := Color("39333f")
const SEAL := Color("514c59")
const CAP := Color("534d59")
const RIB := Color("736d77")
const STEEL := Color("8d909d")
const BRIGHT := Color("d3d4d2")
const PINK := Color("d77699")
const MADE := {FELT: "carpet", NAP: "carpet", HEM: "denim", INK: "dull_plastic",
		RUBBER: "rubber", SEAL: "rubber", CAP: "dull_plastic", RIB: "dull_plastic",
		STEEL: "steel", BRIGHT: "chrome", PINK: "painted_metal"}

var _lid: Hinge
var _fixed := MeshInstance3D.new()
var _light := OmniLight3D.new()


func fit(body: MeshInstance3D, lid: Hinge) -> void:
	name = "Inside trunk lid"
	_lid = lid
	transform = lid.part.transform.affine_inverse()
	lid.part.add_child(self)
	var bin := Drawn.new()
	bin.made = MADE
	_well(bin)
	_sill(bin)
	_mount(body, _fixed, "Luggage compartment", bin)
	var cover := Drawn.new()
	cover.made = MADE
	_under_lid(cover)
	_mount(self, MeshInstance3D.new(), "Lid lining", cover)
	_lamp()
	_sleep()
	lid.unlatched.connect(_wake)
	lid.opened.connect(_wake)
	lid.shut.connect(_sleep)


static func _mount(parent: Node3D, part: MeshInstance3D, title: String, drawing: Drawn) -> void:
	part.name = title
	part.set_meta("no_ink", true)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	drawing.dress(part)


# The lamp tilts with the lid. Watch its transform only while the catch is
# loose. Tidy can put it straight back at rest without a closing stroke.
func _wake() -> void:
	_fixed.show()
	show()
	set_notify_transform(true)


func _sleep() -> void:
	set_notify_transform(false)
	_light.hide()
	_fixed.hide()
	hide()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and visible and _lid:
		var tilt := absf(_lid.angle())
		if tilt < Hinge.LATCHED and _lid.body.freeze and not _lid.stays:
			_sleep()
		else:
			_light.visible = tilt > deg_to_rad(24.)


static func _pin(d: Drawn, at: Vector3, axis: Vector3, paint := STEEL) -> void:
	d.turn(at, axis, [INK, Vector2(.009, -.001), Vector2(.009, .0006),
			paint, Vector2(.007, .0014), Vector2(.006, .0025), Vector2(0., .0025)], 8)


static func _well(d: Drawn) -> void:
	# The nearest gift is only 5 mm from the rear seat. Keep the flat
	# backing inside that allowance and the fasteners above the bows.
	d.panel(0., .656, 1.594, 1.288, .364, FELT)
	d.panel(0., .647, 1.595, .006, .345, NAP.darkened(.35))
	d.edge = .002
	d.box(Vector3(0,.831,1.598), Vector3(1.283,.021,.014), NAP)
	d.strut(Vector3(-.634,.82,1.603), Vector3(.634,.82,1.603), .003, HEM)
	for side: int in [-1, 1]:
		for x: float in [.046,.37,.573]:
			_pin(d, Vector3(x*side,.788,1.595), Vector3.BACK, CAP)
		# Quarter panels, with a small hatch for changing a tail light bulb.
		d.frame = Transform3D(Basis(Vector3.UP, -side*PI/2.), Vector3(.64*side,0,1.882))
		d.face(Vector3(-.291,.474,.005), Vector3(0.,.474,.005),
				Vector3(0.,.824,.005), NAP, Vector3(-.291,.815+.022*side,.005))
		d.face(Vector3(0.,.474,.005), Vector3(.291,.474,.005),
				Vector3(.291,.815-.022*side,.005), NAP, Vector3(0.,.824,.005))
		var at := Vector3(.167*side,.612,.005)
		d.body(at, Vector3.BACK, Vector3.UP, [INK, [-.001,Vector2(.165,.161),.022],
				[.001,Vector2(.165,.161),.022], FELT, [.003,Vector2(.155,.151),.018]], 3)
		_pin(d, at + Vector3(0,.05,.003), Vector3.BACK, RIB)
		d.pipe(Drawn.bend([Vector3(-.285*side,.674,.006),Vector3(-.191*side,.674,.006),
				Vector3(-.056*side,.478,.006)], .07), .004, .004, FELT, 6)
		d.strut(Vector3(-.288,.478,.005), Vector3(.288,.478,.005), .006, INK)
		d.frame = Transform3D.IDENTITY
		# A socket for the foot of the existing gas strut.
		d.box(Vector3(side*.636,.809,1.77), Vector3(.015,.046,.071), STEEL)
		_pin(d, Vector3(side*.628,.807,1.75), Vector3.LEFT*side)
		_pin(d, Vector3(side*.628,.807,1.791), Vector3.LEFT*side)
	# A bound edge and the flat webbing tab for lifting the spare wheel cover.
	d.frame = Transform3D(Basis(Vector3.RIGHT,-PI/2.), Vector3(0.,.474,1.887))
	d.panel(0.,-.248,0.,1.25,.005,INK)
	d.panel(0.,-.241,0.,1.25,.004,HEM)
	d.box(Vector3(0.,-.256,.001), Vector3(.047,.036,.003), NAP)
	d.box(Vector3(0.,-.269,.003), Vector3(.044,.008,.002), HEM)
	d.frame = Transform3D.IDENTITY


static func _sill(d: Drawn) -> void:
	# The skirt rolls over the spot-welded back panel. It encloses the
	# exposed return and both ends of the gutter in one continuous moulding.
	d.body(Vector3(0.,0.,2.22), Vector3.UP, Vector3.FORWARD, [
			INK, [.726,Vector2(1.323,.095),.009], CAP, [.736,Vector2(1.331,.101),.009],
			[.772,Vector2(1.338,.1),.012], [.782,Vector2(1.344,.092),.013],
			[.785,Vector2(1.333,.088),.015]], 4)
	d.edge = .0018
	for side: int in [-1, 1]:
		for i in 18:
			d.box(Vector3((.107+i*.028)*side,.7858,2.198), Vector3(.008,.003,.033), RIB)
		for x in [.089,.604]:
			_pin(d,Vector3(x*side,.785,2.198),Vector3.UP,RUBBER)
	# A flattened foot fills the gutter below the compressible bead.
	var seal := Drawn.bend([Vector3(-.653,.836,1.593), Vector3(-.653,.825,1.84),
			Vector3(-.653,.786,2.238), Vector3(.653,.786,2.238),
			Vector3(.653,.825,1.84), Vector3(.653,.836,1.593)], [.09,.027,.027,.09], .26)
	var foot := seal.duplicate()
	for i in foot.size():
		foot[i].x += .004 * signf(foot[i].x)
	d.sweep(foot,[RUBBER,Vector2(.024,0),Vector2(.024,Drawn.length(foot))],10,Vector2(.45,1.),Vector3.UP)
	d.sweep(seal,[SEAL,Vector2(.010,0),Vector2(.010,Drawn.length(seal))],10,Vector2(1.1,1.),Vector3.UP)
	# The original wire loop lands here with the lid closed.
	d.frame = Transform3D(Basis(Vector3.RIGHT,-PI/2.), Vector3(0.,.785,2.194))
	d.body(Vector3.ZERO,Vector3.BACK,Vector3.UP,[INK,[-.001,Vector2(.145,.048),.009],
			[.001,Vector2(.145,.048),.009], STEEL,[.003,Vector2(.134,.042),.009]],3)
	d.body(Vector3.ZERO,Vector3.BACK,Vector3.UP,[BRIGHT,[.003,Vector2(.066,.029),.008],
			[.004,Vector2(.063,.026),.006], INK,[.0045,Vector2(.053,.018),.005]],3)
	d.box(Vector3(-.012,0,.0048),Vector3(.01,.019,.002),STEEL)
	for side: int in [-1,1]:
		_pin(d,Vector3(side*.05,0,.003),Vector3.BACK,BRIGHT)
		d.box(Vector3(side*.05,0,.0056),Vector3(.008,.0017,.0006),INK)
	d.frame = Transform3D.IDENTITY


static func _under_lid(d: Drawn) -> void:
	# Local +Z is down into the trunk. The rigid backing board bridges
	# the crown. All pins, the pull pocket and the lamp sit flush with it.
	d.frame = _board()
	d.body(Vector3.ZERO,Vector3.BACK,Vector3.UP,[INK,[.024,Vector2(.971,.458),.036],
			[.04,Vector2(.974,.462),.035],HEM,[.042,Vector2(.961,.448),.032],
			NAP,[.045,Vector2(.949,.436),.03]],4)
	d.edge = .002
	for side: int in [-1,1]:
		for x: float in [.185,.418]:
			for z in [-.18,.18]:
				_pin(d,Vector3(side*x,z,.045),Vector3.BACK,RUBBER)
		_pin(d,Vector3(side*.442,0,.045),Vector3.BACK,RUBBER)
	# Moulded hand recess on the passenger side and lamp bezel.
	d.body(Vector3(.271,.085,0.),Vector3.BACK,Vector3.UP,[INK,[.044,Vector2(.174,.068),.028],
			CAP,[.052,Vector2(.168,.064),.026],RIB,[.056,Vector2(.151,.048),.02],
			INK,[.049,Vector2(.129,.033),.016]],4)
	d.body(Vector3(0,.117,0.),Vector3.BACK,Vector3.UP,[INK,[.044,Vector2(.18,.065),.01],
			CAP,[.052,Vector2(.175,.062),.009],STEEL,[.055,Vector2(.158,.05),.007]],3)
	for side: int in [-1,1]:
		d.box(Vector3(.071*side,.117,.058),Vector3(.003,.042,.002),BRIGHT)
	var metal := d._points.size()
	d.frame = Transform3D(Basis(Vector3.RIGHT,PI/2.), Vector3(0,0,1.908))
	for side: int in [-1,1]:
		# A pressed channel and a rubber stop beside the hinge arm.
		d.body(Vector3(side*.531,.019,0.),Vector3.BACK,Vector3.UP,[PINK,
				[.02,Vector2(.078,.452),.037],[.035,Vector2(.065,.431),.03],
				PINK.lightened(.18),[.038,Vector2(.048,.415),.023]],3)
		d.turn(Vector3(side*.548,.273,.022),Vector3.BACK,[INK,Vector2(.02,0),
				Vector2(.018,.009),RUBBER,Vector2(.015,.014),Vector2(0,.014)],12)
		# Raised washers over the two bolts in each existing hinge plate.
		for offset in [-.034,.034]:
			_pin(d,Vector3(.526*side+offset,-.253,.032),Vector3.BACK,BRIGHT)
	# The wire loop and its inner reinforcement plate.
	d.body(Vector3(0,.286,0.),Vector3.BACK,Vector3.UP,[INK,[.021,Vector2(.176,.074),.017],
			STEEL,[.026,Vector2(.156,.065),.014]],3)
	for x in [-.057,.057]:
		_pin(d, Vector3(x,.286,.026),Vector3.BACK,BRIGHT)
	# The pressed metal follows the crown of the original outer sheet.
	for i in range(metal, d._points.size()):
		var p := d._points[i]
		var back := p.z - 1.554
		var crown := .018 - .058 * (p.z - 2.) * (p.z - 2.)
		d._points[i].y += .865 - .013*back - .10*back*back + crown * (1. - p.x*p.x / (.664*.664))


static func _board() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, PI/2. + .074), Vector3(0.,.86,1.908))


func _lamp() -> void:
	var at := _board() * Vector3(0.,.117,.057)
	var lens := Drawn.new()
	lens.body(Vector3.ZERO,Vector3.DOWN,Vector3.BACK,[Color.WHITE,
			[-.003,Vector2(.15,.043),.006],[.001,Vector2(.144,.038),.005]],3)
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://shaders/glow.gdshader")
	glow.set_shader_parameter("light",Color("ffd397"))
	glow.set_shader_parameter("colour",Color("e9aa5e"))
	glow.set_shader_parameter("bulb_radius",.086)
	var glass := MeshInstance3D.new()
	glass.name = "Luggage lamp"
	glass.mesh = lens.mesh_with(glow)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_light)
	_light.position = at + Vector3.DOWN * .054
	_light.light_color = Color("ffd4a0")
	_light.light_energy = .27
	_light.light_specular = .18
	_light.omni_attenuation = .84
	_light.omni_range = .92
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 4.
	_light.distance_fade_length = 2.
	_light.add_child(glass)
	glass.position = Vector3.UP * .054
	glass.rotation.x = .074
