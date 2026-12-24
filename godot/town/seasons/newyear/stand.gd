extends Node3D
## The desk the show is run from: a brass START button, a blue pull for the bucket over the banner, and
## a striped square with nothing in it, until a red handle pops out. All of it can be reached standing
## or seated, with either hand or the mouse, and all of it sleeps while nobody is near.

signal started
signal pulled      # the red handle
signal bucket      # the blue one

const Civic := preload("res://town/opening/civic.gd")
const Trim := preload("res://lib/car_trim.gd")
const MeshBuilder := preload("res://town/streetscape/mesh_builder.gd")
const EYE := preload("res://town/fronts/swing.gd").EYE
const AT := Vector3(-57.70, -.34, 85.45)
const HIGH := .95                    # metres: the front of the desk. Its top slopes up from there
const SLOPE := .35                   # radians
const FACE := .22                    # its front is this far from its middle
const RAIL := FACE + .30               # and the foot rail this far
const OUT := FACE + .115             # a handle that is out...
const IN := OUT - .15                # ...and one that is hidden behind the front
const SIDE := .36                    # START is this far left of the middle, the blue handle this far right
# A handle comes down and a little towards you. Straight down is enough to pull it, but a mouse can hardly
# do that to a thing at your waist: the hand swings round your eye.
const DOWN := Vector3(0, -.8, .6)
const TUG := .08                     # metres
const BLUE := Color("2f74c9")
const RED := Color("d8332c")
const WOOD := Color("6d3b2c")
const WOOD_LIGHT := Color("864c3a")
const WOOD_DARK := Color("4a251a")
const WOOD_SHADOW := Color("2d1610")
const CREAM_BRIGHT := Color("fff6e4")
const HAZARD_YELLOW := Color("f6c02c")
const HAZARD_DARK := Color("261f28")
const SLOT_DARK := Color("161219")
const ENAMEL_IRON := Color("9fb2ad")
const ENAMEL_RUST := Color("7d3a20")
const IRON := Color("4b4350")
# What the paints are on, for a fire (town/kindling.gd). The names with WOOD and IRON in them say it themselves.
const MADE := {"#fff2c7": "wood", "#fff5d6": "wood", "#673f38": "wood",    # panels, the top and the letters
	"#edc688": "metal", "BLUE": "metal", "RED": "metal", "CREAM_BRIGHT": "metal", "HAZARD_YELLOW": "metal",
	"HAZARD_DARK": "metal", "ENAMEL_RUST": "metal"}

var start: PushButton
var handle: PushButton
var pail: PushButton
var _controls := Node3D.new()
var _slide := Node3D.new()           # the red handle rides out on this
var _solid := StaticBody3D.new()     # the desk, for hands and feet and for a fire
var _lamp := ShaderMaterial.new()    # START
var _alarm := ShaderMaterial.new()   # the plate and the red handle, which light up together


func setup(town: Node) -> void:
	position = AT
	_lamp.shader = preload("res://town/seasons/newyear/clock.gdshader")
	_alarm.shader = _lamp.shader
	_desk(town.shells.paint)
	_controls.name = "Controls"
	add_child(_controls)
	_start_button()
	_controls.add_child(_slide)
	handle = _pull(_slide, RED, _alarm, false)
	pail = _pull(_controls, BLUE, town.shells.paint, true)
	start.pressed.connect(func(_hand: XRController3D) -> void: started.emit())
	handle.pressed.connect(func(_hand: XRController3D) -> void:
		if handle.grip.enabled:    # a thing thrown at the desk knocks it too, while it is still inside
			_stay(handle, pulled))
	pail.pressed.connect(func(_hand: XRController3D) -> void: _stay(pail, bucket))
	_controls.process_mode = PROCESS_MODE_DISABLED
	var near := Area3D.new()
	near.collision_layer = 0
	near.collision_mask = EYE
	var room := BoxShape3D.new()
	room.size = Vector3(6, 4, 6)
	var shape := CollisionShape3D.new()
	shape.shape = room
	shape.position = Vector3(0, 1.5, 0)
	near.add_child(shape)
	near.area_entered.connect(func(_eye: Area3D) -> void: _controls.process_mode = PROCESS_MODE_INHERIT)
	near.area_exited.connect(func(_eye: Area3D) -> void: _controls.process_mode = PROCESS_MODE_DISABLED)
	add_child(near)
	rest()


func _desk_top() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, SLOPE - PI / 2), Vector3(0, HIGH + .085, 0))


func _desk(paint: Material) -> void:
	var mb := MeshBuilder.new()
	_desk_base_and_body(mb)
	_desk_front_bays(mb)
	_desk_rear_and_sides(mb)
	_desk_foot_rail(mb)
	_desk_sloped_top(mb)
	var drawn := _bake(mb, self, "Desk", paint, 60.0)
	_desk_solid(drawn)
	_plate()


# Grounded stepped plinth, recessed wainscot pedestal, corner pilasters, waist rail, and corbelled chest.
func _desk_base_and_body(mb: MeshBuilder) -> void:
	var id := Transform3D.IDENTITY
	# Recessed dark toe-kick block and four bevelled corner block feet sitting flush on y = 0.
	mb.add_box_y(id, 1.10, .000, .031, .40, WOOD_SHADOW, .95)
	for side_x: int in [-1, 1]:
		for side_z: int in [-1, 1]:
			var foot_xf := Transform3D(Basis.IDENTITY, Vector3(float(side_x) * .545, 0.0, float(side_z) * .190))
			mb.add_bevel_box_y(foot_xf, .16, .000, .034, .14, .007, WOOD_DARK, WOOD)
	# Stepped plinth skirt sitting cleanly on the 0.034 feet, plus 45-degree chamfered water-table cap.
	mb.add_bevel_box_y(id, 1.24, .034, .106, .51, .010, WOOD_DARK, WOOD)
	mb.add_bevel_box_y(id, 1.20, .106, .140, .47, .022, WOOD, WOOD_LIGHT)
	# Brass boot-scuff corner plates on the two front plinth corners.
	for side_x: int in [-1, 1]:
		var sx := float(side_x)
		mb.add_box(Transform3D(Basis.IDENTITY, Vector3(sx * .598, .068, .243)), Vector3(.056, .052, .036), Civic.BRONZE)
		_bolt(mb, Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(sx * .598, .068, .261)), .005, .004, Civic.GOLD)

	# Narrower lower lectern pedestal waist (y = 0.140..0.560) framed by four proud corner pilasters.
	mb.add_box_y(id, 1.07, .138, .560, .392, WOOD)
	var front_panel_xf := Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3.ZERO)
	for side_x: int in [-1, 1]:
		var sx := float(side_x)
		var bay_xf := Transform3D(Basis.IDENTITY, Vector3(sx * .255, .350, 0.0)) * front_panel_xf
		mb.add_bevel_box_y(bay_xf, .41, .196, .205, .33, .008, Civic.IVORY.darkened(.08), Civic.IVORY)
		mb.add_bevel_box_y(bay_xf, .33, .205, .210, .25, .006, Civic.IVORY, Civic.CREAM)
	# Central front muntin stile with a slim vertical brass trim bead.
	mb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, .350, .204)), Vector3(.068, .39, .016), WOOD)
	mb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, .350, .216)), Vector3(.018, .34, .008), Civic.GOLD)

	# Overhanging bevelled waist / chair-rail belt moulding dividing pedestal from upper control chest.
	mb.add_bevel_box_y(id, 1.20, .556, .594, .474, .013, WOOD_DARK, WOOD_LIGHT)

	# Four chamfered corner pilaster posts rising from plinth to upper frieze, plus corbel brackets.
	for side_x: int in [-1, 1]:
		var sx := float(side_x)
		for side_z: int in [-1, 1]:
			var sz := float(side_z)
			var post_xf := Transform3D(Basis.IDENTITY, Vector3(sx * .542, 0.0, sz * .184))
			mb.add_bevel_box_y(post_xf, .086, .136, .930, .086, .014, WOOD_DARK, WOOD)
			mb.add_bevel_box_y(post_xf, .100, .553, .597, .100, .010, WOOD_DARK, WOOD_LIGHT)
			# Sculpted wooden corbel bracket & diagonal brace strut supporting the overhanging sloped top.
			var corbel_xf := Transform3D(Basis.IDENTITY, Vector3(sx * .542, 0.0, sz * .224))
			mb.add_bevel_box_y(corbel_xf, .066, .795, .930, .056, .009, WOOD_DARK, WOOD_LIGHT)
			mb.add_tube(
				PackedVector3Array([
					Vector3(sx * .542, .685, sz * .196),
					Vector3(sx * .542, .835, sz * .234),
				]),
				PackedFloat32Array([.020, .022]),
				4, WOOD_DARK, WOOD, false, true, true
			)
			# Stamped brass reinforcing strap (6 mm proud of corbel face) and bolt head.
			var strap_n := Basis(Vector3.RIGHT, sz * PI * .5)
			mb.add_box(Transform3D(Basis.IDENTITY, Vector3(sx * .542, .886, sz * .255)), Vector3(.042, .062, .006), Civic.GOLD)
			_bolt(mb, Transform3D(strap_n, Vector3(sx * .542, .886, sz * .258)), .006, .0045, Civic.BRONZE)

	# Upper control chest frieze & trapezoidal gable wedge closing cleanly under the sloped top.
	mb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, .926, -.004)), Vector3(1.14, .020, .432), WOOD_DARK)
	var g_x := .562
	var g_zf := .175
	var g_zb := -.215
	var g_y0 := .924
	var g_yf := .932
	var g_yb := 1.086
	for side_x: int in [-1, 1]:
		var gx := float(side_x) * g_x
		var out_x := Vector3.RIGHT * float(side_x)
		mb.add_flat_quad(
			Vector3(gx, g_y0, g_zb), Vector3(gx, g_y0, g_zf),
			Vector3(gx, g_yf, g_zf), Vector3(gx, g_yb, g_zb),
			out_x, WOOD
		)
	mb.add_flat_quad(
		Vector3(g_x, g_y0, g_zb), Vector3(-g_x, g_y0, g_zb),
		Vector3(-g_x, g_yb, g_zb), Vector3(g_x, g_yb, g_zb),
		Vector3.FORWARD, WOOD
	)
	var rear_frieze_xf := Transform3D(Basis(Vector3.RIGHT, -PI * .5), Vector3(0.0, 1.005, 0.0))
	mb.add_bevel_box_y(rear_frieze_xf, .96, .215, .222, .105, .007, Civic.IVORY.darkened(.08), Civic.IVORY)


# Three upper front bays: BALL DROP plaque, sunken 3D hazard recess for red handle, and blue lever + enamel sign.
func _desk_front_bays(mb: MeshBuilder) -> void:
	var front_out := Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3.ZERO)
	var recess_hole := Rect2(-.138, .636, .276, .256)
	# Full-thickness front chest panel pierced cleanly by the central emergency handle alcove.
	_pierced_wall(
		mb, Transform3D.IDENTITY, 0.0, .762, .198, FACE, 1.02, .338,
		[recess_hole], Civic.IVORY, WOOD_DARK, WOOD_DARK
	)
	# Two vertical mahogany divider stiles with brass accent beads framing the three control bays.
	for side_x: int in [-1, 1]:
		var sx := float(side_x)
		mb.add_box(Transform3D(Basis.IDENTITY, Vector3(sx * .186, .762, .212)), Vector3(.042, .336, .030), WOOD)
		mb.add_box(Transform3D(Basis.IDENTITY, Vector3(sx * .186, .762, .231)), Vector3(.014, .300, .008), Civic.GOLD)

	# Left Bay (-SIDE): framed civic "BALL DROP" plaque with miniature brass time-ball emblem.
	var bd_at := Vector3(-SIDE, .762, 0.0)
	mb.add_bevel_box_y(Transform3D(Basis.IDENTITY, bd_at) * front_out, .292, FACE, .228, .248, .006, WOOD_DARK, WOOD)
	mb.add_bevel_box_y(Transform3D(Basis.IDENTITY, bd_at) * front_out, .268, .228, .233, .224, .004, Civic.BRONZE, Civic.GOLD)
	_raw_panel(mb, Transform3D.IDENTITY, -SIDE, .762, .237, .248, .204, CREAM_BRIGHT)
	# Little brass rooftop time-ball on a mast above "BALL DROP".
	mb.add_box(Transform3D(Basis.IDENTITY, Vector3(-SIDE, .836, .2395)), Vector3(.006, .028, .005), Civic.BRONZE)
	mb.add_lathe(
		Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(-SIDE, .816, .237)),
		[[.000, .022, Civic.BRONZE], [.005, .025, Civic.GOLD], [.009, .016, CREAM_BRIGHT]],
		10, Civic.GOLD, true, false, true
	)
	for ray_i in 4:
		var ang := TAU * float(ray_i) / 4.0 + PI * .25
		var r_basis := Basis(Vector3.BACK, ang)
		mb.add_box(Transform3D(r_basis, Vector3(-SIDE + cos(ang) * .034, .816 + sin(ang) * .034, .2395)), Vector3(.014, .004, .004), Civic.GOLD)
	_lettering(mb, Transform3D.IDENTITY, "BALL DROP", Vector3(-SIDE, .724, .241), .232, .056, Civic.EDGE)

	# Center Bay (0.0): real 3D sunken alcove (z = 0.162..0.220) + deep pop-out pocket + bold hazard frame.
	var rx0 := recess_hole.position.x
	var rx1 := recess_hole.end.x
	var ry0 := recess_hole.position.y
	var ry1 := recess_hole.end.y
	var rz_back := .162
	var rz_wall := .198
	var crimson_side := Color("6b1a17")
	var crimson_back := Color("9e2622")
	# Four sunken alcove cheek walls joining front wall inner face (.198) to recess back (.162).
	mb.add_flat_quad(Vector3(rx0, ry0, rz_back), Vector3(rx1, ry0, rz_back), Vector3(rx1, ry0, rz_wall), Vector3(rx0, ry0, rz_wall), Vector3.UP, crimson_side)
	mb.add_flat_quad(Vector3(rx0, ry1, rz_wall), Vector3(rx1, ry1, rz_wall), Vector3(rx1, ry1, rz_back), Vector3(rx0, ry1, rz_back), Vector3.DOWN, crimson_side)
	mb.add_flat_quad(Vector3(rx0, ry0, rz_wall), Vector3(rx0, ry1, rz_wall), Vector3(rx0, ry1, rz_back), Vector3(rx0, ry0, rz_back), Vector3.RIGHT, crimson_side)
	mb.add_flat_quad(Vector3(rx1, ry0, rz_back), Vector3(rx1, ry1, rz_back), Vector3(rx1, ry1, rz_wall), Vector3(rx1, ry0, rz_wall), Vector3.LEFT, crimson_side)
	# Recess backplate pierced by the upper horizontal pop-out aperture (for the red bar) & twin vertical guide slots.
	var pocket_holes: Array[Rect2] = [
		Rect2(-.122, .834, .244, .050),
		Rect2(-.087, .666, .034, .170),
		Rect2(.053, .666, .034, .170),
	]
	_pierced_wall(
		mb, Transform3D.IDENTITY, 0.0, .764, .138, rz_back, .282, .262,
		pocket_holes, crimson_back, SLOT_DARK, SLOT_DARK
	)
	_raw_panel(mb, Transform3D.IDENTITY, 0.0, .764, .134, .276, .256, SLOT_DARK)
	# Machined steel runner guides flanking the twin vertical slide slots inside the recess.
	for slot_side: int in [-1, 1]:
		for cheek: int in [-1, 1]:
			var cx := float(slot_side) * .070 + float(cheek) * .022
			mb.add_box(Transform3D(Basis.IDENTITY, Vector3(cx, .750, .1655)), Vector3(.008, .168, .007), Civic.STONE)
	# Bevelled charcoal hazard surround with bold raised 3D safety-yellow carnival stripe blocks.
	for hy: float in [.622, .906]:
		mb.add_bevel_box_y(Transform3D(Basis.IDENTITY, Vector3(0.0, hy, 0.0)) * front_out, .276, FACE, .232, .028, .004, HAZARD_DARK.darkened(.2), HAZARD_DARK)
	for side_x: int in [-1, 1]:
		mb.add_bevel_box_y(Transform3D(Basis.IDENTITY, Vector3(float(side_x) * .152, .764, 0.0)) * front_out, .028, FACE, .232, .256, .004, HAZARD_DARK.darkened(.2), HAZARD_DARK)
	var h_count := 8
	var h_step := .276 / float(h_count)
	for i in h_count:
		var sx := -.138 + (float(i) + .5) * h_step
		if i % 2 == 0:
			mb.add_box(Transform3D(Basis.IDENTITY, Vector3(sx, .906, .234)), Vector3(h_step - .002, .022, .004), HAZARD_YELLOW)
		else:
			mb.add_box(Transform3D(Basis.IDENTITY, Vector3(sx, .622, .234)), Vector3(h_step - .002, .022, .004), HAZARD_YELLOW)
	var v_count := 8
	var v_step := .256 / float(v_count)
	for i in v_count:
		var sy := .636 + (float(i) + .5) * v_step
		for side_x: int in [-1, 1]:
			if (i + (0 if side_x < 0 else 1)) % 2 == 0:
				mb.add_box(Transform3D(Basis.IDENTITY, Vector3(float(side_x) * .152, sy, .234)), Vector3(.022, v_step - .002, .004), HAZARD_YELLOW)
	# Four bolted iron corner blocks tying the hazard frame together.
	for cx_s: int in [-1, 1]:
		for cy_y: float in [.622, .906]:
			var cpos := Vector3(float(cx_s) * .152, cy_y, 0.0)
			mb.add_bevel_box_y(Transform3D(Basis.IDENTITY, cpos) * front_out, .028, FACE, .235, .028, .004, HAZARD_DARK, Civic.STONE.darkened(.15))
			_bolt(mb, Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(cpos.x, cpos.y, .235)), .0045, .004, Civic.STONE)

	# Right Bay (+SIDE): bevelled blue steel lever escutcheon + crooked chipped porcelain-enamel bucket sign.
	var blue_plate := BLUE.darkened(.30)
	var blue_rim := BLUE.lightened(.12)
	mb.add_bevel_box_y(Transform3D(Basis.IDENTITY, Vector3(SIDE, .820, 0.0)) * front_out, .254, FACE, .228, .184, .005, blue_plate, blue_rim)
	_raw_panel(mb, Transform3D.IDENTITY, SIDE, .820, .2315, .230, .160, blue_plate)
	for sx: float in [-.108, .108]:
		for sy: float in [-.072, .072]:
			_bolt(mb, Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(SIDE + sx, .820 + sy, .232)), .0045, .0035, Civic.STONE)
	for slot_side: int in [-1, 1]:
		var slot_x := SIDE + float(slot_side) * .070
		_raw_panel(mb, Transform3D.IDENTITY, slot_x, .820, .235, .034, .136, SLOT_DARK)
		for cheek: int in [-1, 1]:
			mb.add_box(Transform3D(Basis.IDENTITY, Vector3(slot_x + float(cheek) * .021, .820, .235)), Vector3(.007, .140, .007), Civic.STONE)

	# Tiny enamel bucket sign screwed slightly crooked right beneath the blue pull handle (committee retrofit!).
	var sign_xf := Transform3D(Basis(Vector3.BACK, -.055), Vector3(SIDE, .656, 0.0))
	_enamel_bucket_sign(mb, sign_xf, FACE)


# Tiny vitreous-enamel bucket badge (iron backing, blue border, cream porcelain, tipped pail, 3 screws & 1 rust chip).
func _enamel_bucket_sign(mb: MeshBuilder, xf: Transform3D, z_base: float) -> void:
	var out_xf := xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3.ZERO)
	mb.add_bevel_box_y(out_xf, .204, z_base, z_base + .007, .092, .003, ENAMEL_IRON.darkened(.2), ENAMEL_IRON)
	_raw_panel(mb, xf, 0.0, 0.0, z_base + .0105, .194, .082, BLUE)
	_raw_panel(mb, xf, 0.0, 0.0, z_base + .0140, .176, .064, CREAM_BRIGHT)
	# Tipped blue rain bucket graphic pouring three droplets on the left half of the enamel sign.
	var icon_xf := xf * Transform3D(Basis(Vector3.BACK, -.48), Vector3(-.052, .002, z_base + .0175))
	var fn := (xf.basis * Vector3.BACK).normalized()
	mb.add_quad(
		icon_xf * Vector3(-.014, -.018, 0.0), icon_xf * Vector3(.014, -.018, 0.0),
		icon_xf * Vector3(.020, .018, 0.0), icon_xf * Vector3(-.020, .018, 0.0),
		fn, fn, fn, fn, BLUE, BLUE, BLUE, BLUE
	)
	_raw_panel(mb, icon_xf, 0.0, .017, .0035, .044, .0055, Color.WHITE)
	_raw_panel(mb, icon_xf, 0.0, .001, .0035, .036, .0045, Color.WHITE)
	for drop: Vector2 in [Vector2(-.026, -.004), Vector2(-.018, -.015), Vector2(-.029, -.019)]:
		_raw_panel(mb, xf, drop.x, drop.y, z_base + .0175, .006, .010, Color("4b9be0"))
	# Bold dark-ink label beside the bucket icon so standing and seated operators can read it at night.
	_lettering(mb, xf, "WATER", Vector3(.032, -.002, z_base + .018), .104, .036, Civic.EDGE)
	# Three brass screws, and one chipped rusty bottom-right corner where the enamel cracked.
	for corner: Vector2 in [Vector2(-.080, .025), Vector2(.080, .025), Vector2(-.080, -.025)]:
		_bolt(mb, xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(corner.x, corner.y, z_base + .0145)), .004, .0035, Civic.GOLD)
	_raw_panel(mb, xf, .079, -.024, z_base + .0175, .020, .016, ENAMEL_RUST)
	_raw_panel(mb, xf, .081, -.032, z_base + .0175, .010, .014, Color("c79a68"))


# Framed side panels with heavy drop carry handles, plus a hinged rear service door and power conduit.
func _desk_rear_and_sides(mb: MeshBuilder) -> void:
	# Left & Right sides: Basis(Vector3.BACK, -sx * PI/2) maps local +Y outward along sx * Vector3.RIGHT!
	for side_x: int in [-1, 1]:
		var sx := float(side_x)
		var side_out := Basis(Vector3.BACK, -sx * PI * .5)
		mb.add_box(Transform3D(Basis.IDENTITY, Vector3(sx * .535, .760, 0.0)), Vector3(.032, .336, .356), WOOD)
		var low_xf := Transform3D(side_out, Vector3(0.0, .350, 0.0))
		mb.add_bevel_box_y(low_xf, .33, .536, .546, .276, .008, Civic.IVORY.darkened(.08), Civic.IVORY)
		mb.add_bevel_box_y(low_xf, .25, .546, .551, .206, .006, Civic.IVORY, Civic.CREAM)
		var high_xf := Transform3D(side_out, Vector3(0.0, .760, 0.0))
		mb.add_bevel_box_y(high_xf, .25, .551, .559, .276, .007, Civic.IVORY.darkened(.08), Civic.IVORY)
		# Bolted wrought-iron side carry handle so two workers can haul the stand onto the square.
		mb.add_bevel_box_y(Transform3D(side_out, Vector3(0.0, .755, 0.0)), .068, .559, .568, .184, .004, IRON, Civic.STONE.darkened(.35))
		for hz: float in [-.076, .076]:
			_bolt(mb, Transform3D(side_out, Vector3(sx * .568, .755, hz)), .0045, .004, Civic.GOLD)
		for hz: float in [-.056, .056]:
			mb.add_lathe(Transform3D(side_out, Vector3(sx * .567, .755, hz)), [[.000, .012], [.014, .012]], 6, IRON, false, false, true)
		mb.add_tube(
			PackedVector3Array([
				Vector3(sx * .575, .755, -.056),
				Vector3(sx * .602, .722, -.050),
				Vector3(sx * .604, .712, 0.0),
				Vector3(sx * .602, .722, .050),
				Vector3(sx * .575, .755, .056),
			]),
			PackedFloat32Array([.010, .011, .011, .011, .010]),
			5, IRON, Civic.STONE.darkened(.3), true, true, true
		)

	# Rear face (-Z): mahogany frame, recessed service access door, twin brass butt hinges, latch, and conduit.
	var back_out := Transform3D(Basis(Vector3.RIGHT, -PI * .5), Vector3.ZERO)
	var back_panel_xf := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	mb.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, .760, -.191)), Vector3(1.02, .336, .024), WOOD)
	# Dark door-seam reveal at z = -0.2075 (4.5 mm proud of -0.203 wall) and bevelled access door at -0.211..-0.220.
	_raw_panel(mb, back_panel_xf, 0.0, .510, .2075, .70, .68, WOOD_SHADOW)
	mb.add_bevel_box_y(Transform3D(Basis.IDENTITY, Vector3(0.0, .510, 0.0)) * back_out, .676, .211, .220, .656, .007, WOOD_DARK, WOOD)
	mb.add_bevel_box_y(Transform3D(Basis.IDENTITY, Vector3(0.0, .685, 0.0)) * back_out, .56, .220, .226, .22, .006, Civic.IVORY.darkened(.08), Civic.IVORY)
	mb.add_bevel_box_y(Transform3D(Basis.IDENTITY, Vector3(0.0, .350, 0.0)) * back_out, .56, .220, .226, .28, .006, Civic.IVORY.darkened(.08), Civic.IVORY)
	# Two brass butt hinges on left jamb (x = -0.340) and a slightly tilted brass turn-latch on right jamb.
	for hy: float in [.290, .730]:
		mb.add_lathe(Transform3D(Basis.IDENTITY, Vector3(-.340, hy - .032, -.225)), [[.000, .0085], [.064, .0085]], 6, Civic.GOLD, true, true, true)
		mb.add_box(Transform3D(Basis.IDENTITY, Vector3(-.362, hy, -.212)), Vector3(.036, .052, .008), Civic.BRONZE)
		mb.add_box(Transform3D(Basis.IDENTITY, Vector3(-.318, hy, -.223)), Vector3(.038, .052, .006), Civic.BRONZE)
	var latch_xf := Transform3D(Basis(Vector3.BACK, .24), Vector3(.336, .520, -.226))
	mb.add_box(latch_xf, Vector3(.064, .020, .008), Civic.GOLD)
	_bolt(mb, Transform3D(Basis(Vector3.RIGHT, -PI * .5), Vector3(.348, .520, -.230)), .0055, .005, Civic.BRONZE)

	# Galvanized cable junction box & curved conduit elbow diving cleanly to a bolted floor flange at y = 0.
	mb.add_bevel_box_y(Transform3D(Basis.IDENTITY, Vector3(-.425, .235, 0.0)) * back_out, .076, .204, .238, .092, .005, Civic.STONE.darkened(.3), Civic.STONE)
	mb.add_tube(
		PackedVector3Array([
			Vector3(-.425, .195, -.224),
			Vector3(-.425, .150, -.250),
			Vector3(-.425, .095, -.258),
			Vector3(-.425, .016, -.258),
		]),
		PackedFloat32Array([.016, .016, .016, .016]),
		5, Civic.STONE.darkened(.2), Civic.STONE, true, false, false
	)
	mb.add_lathe(
		Transform3D(Basis.IDENTITY, Vector3(-.425, 0.0, -.258)),
		[[.000, .038, Civic.STONE.darkened(.3)], [.014, .034, Civic.STONE], [.024, .021, Civic.STONE]],
		8, Civic.STONE, false, true, true
	)


# Tubular polished brass foot rail with turned ball finials, wall escutcheons, and floor-supported stanchions.
func _desk_foot_rail(mb: MeshBuilder) -> void:
	var rail_bright := Civic.GOLD.lightened(.14)
	var bar_xf := Transform3D(Basis(Vector3.BACK, -PI * .5), Vector3(0.0, .22, RAIL))
	mb.add_lathe(
		bar_xf,
		[
			[-.606, .006, Civic.BRONZE],
			[-.592, .030, rail_bright],
			[-.574, .022, Civic.GOLD],
			[.574, .022, Civic.GOLD],
			[.592, .030, rail_bright],
			[.606, .006, Civic.BRONZE],
		],
		8, Civic.GOLD, true, true, true
	)
	for x: float in [-.46, .46]:
		# Cast-brass wall escutcheon bolted to the front pedestal.
		var wall_xf := Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(x, .22, .196))
		mb.add_lathe(wall_xf, [[.000, .044, Civic.BRONZE], [.014, .038, Civic.GOLD], [.024, .022, Civic.BRONZE]], 8, Civic.GOLD, false, false, true)
		# Horizontal tubular bracket arm out to RAIL.
		var arm_xf := Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(x, .22, .216))
		mb.add_lathe(arm_xf, [[.000, .017, Civic.GOLD], [RAIL - .216, .017, Civic.GOLD]], 8, Civic.GOLD, true, false, false)
		# Cast-brass T-junction collar wrapping the foot rail.
		var col_xf := Transform3D(Basis(Vector3.BACK, -PI * .5), Vector3(x, .22, RAIL))
		mb.add_lathe(col_xf, [[-.024, .028, Civic.BRONZE], [-.016, .031, rail_bright], [.016, .031, rail_bright], [.024, .028, Civic.BRONZE]], 8, Civic.GOLD, true, true, true)
		# Turned vertical floor pedestal resting flush on y = 0.000 so the rail doesn't float.
		var leg_xf := Transform3D(Basis.IDENTITY, Vector3(x, 0.0, RAIL))
		mb.add_lathe(
			leg_xf,
			[
				[.000, .048, Civic.BRONZE],
				[.016, .044, Civic.GOLD],
				[.028, .023, Civic.BRONZE],
				[.202, .019, Civic.GOLD],
			],
			8, Civic.GOLD, true, true, false
		)


# Moulded sloped lectern top, rounded wrist rail, brass corner brackets, turned START collar, and bucket plaque.
# Kept strictly at or below the original rear ridge height (1.1215 m) so the view to the roof stays free.
func _desk_sloped_top(mb: MeshBuilder) -> void:
	var top_xf := _desk_top()

	# Stepped cornice underside slab (lz = -0.028..0.000) and warm cream lectern control surface at lz = 0.000.
	mb.add_bevel_box_y(
		top_xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(0.0, -.007, 0.0)),
		1.19, -.028, -.014, .472, .006, WOOD_DARK, WOOD
	)
	mb.add_bevel_box_y(
		top_xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(0.0, -.007, 0.0)),
		1.23, -.014, .000, .492, .005, WOOD, Civic.CREAM
	)
	# Raised bevelled mahogany gallery mouldings on left, right, and rear (staying below y = 1.1215 m).
	for side_x: int in [-1, 1]:
		var sx := float(side_x)
		mb.add_bevel_box_y(
			top_xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(sx * .597, -.007, 0.0)),
			.036, .000, .0055, .490, .0025, WOOD_DARK, WOOD_LIGHT
		)
	mb.add_bevel_box_y(
		top_xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(0.0, .222, 0.0)),
		1.158, .000, .0050, .032, .0025, WOOD_DARK, WOOD_LIGHT
	)
	# Smooth rounded walnut bullnose wrist-rail along the operator's front edge (lz <= +0.0025: zero label occlusion!).
	var wrist_xf := top_xf * Transform3D(Basis(Vector3.BACK, -PI * .5), Vector3(0.0, -.250, -.0115))
	mb.add_lathe(
		wrist_xf,
		[[-.616, .006, WOOD_DARK], [-.608, .014, WOOD], [.608, .014, WOOD_LIGHT], [.616, .006, WOOD_DARK]],
		8, WOOD_LIGHT, true, true, true
	)
	# Four non-overlapping L-shaped brass corner protector brackets (3.5 mm proud of wood rails, below y = 1.121 m).
	for side_x: int in [-1, 1]:
		var sx := float(side_x)
		for is_rear: bool in [false, true]:
			var cy := .208 if is_rear else -.237
			var sy := 1.0 if is_rear else -1.0
			var z_top := .0088 if is_rear else .0065
			var z_h := z_top + .004
			var z_mid := z_top - z_h * .5
			mb.add_box(top_xf * Transform3D(Basis.IDENTITY, Vector3(sx * .579, cy, z_mid)), Vector3(.076, .034, z_h), Civic.GOLD)
			mb.add_box(top_xf * Transform3D(Basis.IDENTITY, Vector3(sx * .600, cy - sy * .039, z_mid)), Vector3(.034, .044, z_h), Civic.GOLD)
			_bolt(mb, top_xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(sx * .556, cy, z_top)), .004, .003, Civic.BRONZE)

	# Slim inlaid brass zone divider strips flanking the central emergency plate.
	for side_x: int in [-1, 1]:
		mb.add_box(top_xf * Transform3D(Basis.IDENTITY, Vector3(float(side_x) * .216, -.005, .0018)), Vector3(.007, .39, .0036), Civic.BRONZE)

	# Left Top (-SIDE): proper turned cast-brass collar & bolted octagonal flange round START.
	var start_xf := top_xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(-SIDE, .035, 0.0))
	mb.add_lathe(
		start_xf,
		[[.000, .104, Civic.BRONZE], [.005, .100, Civic.BRONZE], [.007, .090, Civic.GOLD]],
		8, Civic.BRONZE, false, false, true
	)
	for bolt_i in 4:
		var bang := TAU * float(bolt_i) / 4.0 + PI * .25
		var bx := -SIDE + cos(bang) * .083
		var by := .035 + sin(bang) * .083
		_bolt(mb, top_xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(bx, by, .0068)), .0065, .0055, Civic.GOLD.lightened(.18))
	# Stepped 20-sided spun-brass safety shroud bezel (tops out at lz = 0.025, 7 mm below pressed button crown).
	var collar_sides := 20
	mb.add_lathe(
		start_xf,
		[
			[.006, .088, Civic.BRONZE],
			[.011, .085, Civic.GOLD],
			[.014, .088, Civic.BRONZE],
			[.021, .082, Civic.GOLD],
			[.025, .074, Color("ffe596")],
			[.025, .064, Color("ffe596")],
		],
		collar_sides, Civic.GOLD, true, false, false
	)
	# Inward-facing dark bronze bore wall and recessed shadow well around the glowing START plunger.
	var well_col := Color("1c1310")
	var bore_top := Color("6e4514")
	var well_center := top_xf * Vector3(-SIDE, .035, .0035)
	var well_n := (top_xf.basis * Vector3.BACK).normalized()
	for i in collar_sides:
		var a0 := TAU * float(i) / float(collar_sides)
		var a1 := TAU * float(i + 1) / float(collar_sides)
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		var p0_lo := top_xf * Vector3(-SIDE + d0.x * .0635, .035 + d0.y * .0635, .0035)
		var p1_lo := top_xf * Vector3(-SIDE + d1.x * .0635, .035 + d1.y * .0635, .0035)
		var p1_hi := top_xf * Vector3(-SIDE + d1.x * .0640, .035 + d1.y * .0640, .0250)
		var p0_hi := top_xf * Vector3(-SIDE + d0.x * .0640, .035 + d0.y * .0640, .0250)
		var mid := (d0 + d1).normalized()
		var in_dir := -(top_xf.basis * Vector3(mid.x, mid.y, 0.0)).normalized()
		mb.add_flat_quad(p0_lo, p1_lo, p1_hi, p0_hi, in_dir, bore_top, .65, 1.0)
		mb.add_flat_tri(well_center, p0_lo, p1_lo, well_n, well_col)
	# High-contrast ivory-and-brass "START" nameplate below the brass collar.
	mb.add_bevel_box_y(
		top_xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(-SIDE, -.138, 0.0)),
		.228, .000, .006, .072, .003, Civic.BRONZE, Civic.GOLD
	)
	_raw_panel(mb, top_xf, -SIDE, -.138, .0095, .210, .056, CREAM_BRIGHT)
	_lettering(mb, top_xf, "START", Vector3(-SIDE, -.138, .013), .182, .048, Civic.EDGE)

	# Right Top (+SIDE): domed vitreous-enamel bucket emblem plaque & matching ivory-and-brass "BUCKET" nameplate.
	mb.add_bevel_box_y(
		top_xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(SIDE, .035, 0.0)),
		.204, .000, .006, .196, .003, ENAMEL_IRON.darkened(.2), ENAMEL_IRON
	)
	mb.add_bevel_box_y(
		top_xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(SIDE, .035, 0.0)),
		.192, .006, .010, .184, .003, BLUE.darkened(.2), BLUE
	)
	_raw_panel(mb, top_xf, SIDE, .035, .0135, .168, .160, CREAM_BRIGHT)
	_raw_panel(mb, top_xf, SIDE, .035, .0170, .152, .144, BLUE)
	_little_bucket(mb, top_xf, Vector3(SIDE, -.018, .0205), 1.05)
	for corner_x: float in [-.078, .078]:
		for corner_y: float in [-.072, .072]:
			if corner_x > 0.0 and corner_y < 0.0:
				_raw_panel(mb, top_xf, SIDE + .074, .035 - .068, .0205, .022, .020, ENAMEL_RUST)
			else:
				_bolt(mb, top_xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(SIDE + corner_x, .035 + corner_y, .0138)), .0045, .0035, Civic.GOLD)
	mb.add_bevel_box_y(
		top_xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(SIDE, -.138, 0.0)),
		.236, .000, .006, .072, .003, Civic.BRONZE, Civic.GOLD
	)
	_raw_panel(mb, top_xf, SIDE, -.138, .0095, .218, .056, CREAM_BRIGHT)
	_lettering(mb, top_xf, "BUCKET", Vector3(SIDE, -.138, .013), .196, .048, Civic.EDGE)


# Few primitive boxes, cylinders, and one 8-point convex wedge matching every drawn part of the desk.
func _desk_solid(drawn: MeshInstance3D) -> void:
	var body := _solid
	body.name = "Desk solid"
	body.collision_layer = Layers.FURNITURE | Layers.HAND_WORLD
	body.collision_mask = 0
	body.set_meta("surface", "wood")
	body.set_meta("prop", drawn)

	_add_box_shape(body, Vector3(1.24, .14, .51), Vector3(0.0, .07, 0.0))
	_add_box_shape(body, Vector3(1.16, .45, .45), Vector3(0.0, .365, 0.0))
	# Upper chest split round the sunken front emergency recess so hands & the popping handle clear it.
	_add_box_shape(body, Vector3(1.17, .35, .38), Vector3(0.0, .76, -.03))
	_add_box_shape(body, Vector3(.44, .35, .075), Vector3(-.365, .76, .198))
	_add_box_shape(body, Vector3(.44, .35, .075), Vector3(.365, .76, .198))
	for side_x: int in [-1, 1]:
		_add_box_shape(body, Vector3(.048, .085, .17), Vector3(float(side_x) * .585, .73, 0.0))
	_add_box_shape(body, Vector3(.075, .25, .065), Vector3(-.425, .125, -.24))

	# Sloped top & upper gable wedge as one tight 8-vertex convex prism.
	var top_xf := _desk_top()
	var hull := ConvexPolygonShape3D.new()
	hull.points = PackedVector3Array([
		Vector3(-.615, .922, .245),
		Vector3(.615, .922, .245),
		Vector3(.615, .922, -.235),
		Vector3(-.615, .922, -.235),
		top_xf * Vector3(-.615, -.252, .013),
		top_xf * Vector3(.615, -.252, .013),
		top_xf * Vector3(.615, .236, .013),
		top_xf * Vector3(-.615, .236, .013),
	])
	var top_col := CollisionShape3D.new()
	top_col.shape = hull
	body.add_child(top_col)

	# Turned brass collar round START (tops at lz = 0.025, staying below pressed button crown at 0.032).
	_add_cyl_shape(
		body, .088, .024,
		top_xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(-SIDE, .035, .013))
	)

	# Foot rail bar, twin horizontal arms, and twin vertical floor pedestals.
	_add_cyl_shape(body, .024, 1.21, Transform3D(Basis(Vector3.FORWARD, PI * .5), Vector3(0.0, .22, RAIL)))
	for side_x: int in [-1, 1]:
		var sx := float(side_x) * .46
		_add_cyl_shape(body, .018, RAIL - FACE, Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(sx, .22, (FACE + RAIL) * .5)))
		_add_cyl_shape(body, .022, .22, Transform3D(Basis.IDENTITY, Vector3(sx, .11, RAIL)))

	add_child(body)


# Backlit central warning plate in a bevelled cast-brass bezel with corner screws and red inner border.
func _plate() -> void:
	var mb := MeshBuilder.new()
	var top_xf := _desk_top()
	var frame_xf := top_xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3.ZERO)
	mb.add_bevel_box_y(frame_xf, .372, .000, .012, .332, .007, Civic.BRONZE, Civic.GOLD)
	for sx: float in [-.168, .168]:
		for sy: float in [-.148, .148]:
			_bolt(mb, top_xf * Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(sx, sy, .0118)), .005, .004, Civic.GOLD.lightened(.18))
	_raw_panel(mb, top_xf, 0.0, 0.0, .0155, .344, .304, Color("ffd773"))
	# Crisp red inner warning border strips 3.5 mm proud of the glowing yellow acrylic face.
	for sy: float in [-.138, .138]:
		_raw_panel(mb, top_xf, 0.0, sy, .0190, .322, .006, RED)
	for sx: float in [-.158, .158]:
		_raw_panel(mb, top_xf, sx, 0.0, .0190, .006, .270, RED)
	_lettering(mb, top_xf, "IN CASE OF", Vector3(0.0, .102, .0195), .278, .055, Civic.EDGE)
	_lettering(mb, top_xf, "2026,", Vector3(0.0, .025, .0195), .195, .062, Civic.EDGE)
	_lettering(mb, top_xf, "PULL", Vector3(0.0, -.074, .0195), .258, .098, RED)
	_bake(mb, self, "Plate", _alarm, 60.0)


# Enamel relief bucket emblem with rolled rim, belly band, and water splash on the top plaque.
func _little_bucket(mb: MeshBuilder, xf: Transform3D, at: Vector3, size: float) -> void:
	var cream := CREAM_BRIGHT
	var splash := Color("9fd6f2")
	var fn := (xf.basis * Vector3.BACK).normalized()
	var p0 := xf * (at + Vector3(-.034, 0.0, 0.0) * size)
	var p1 := xf * (at + Vector3(.034, 0.0, 0.0) * size)
	var p2 := xf * (at + Vector3(.048, .086, 0.0) * size)
	var p3 := xf * (at + Vector3(-.048, .086, 0.0) * size)
	mb.add_quad(p0, p1, p2, p3, fn, fn, fn, fn, cream, cream, cream, cream)
	_raw_panel(mb, xf, at.x, at.y + .090 * size, at.z + .0035, .112 * size, .011 * size, Color.WHITE)
	_raw_panel(mb, xf, at.x, at.y + .044 * size, at.z + .0035, .084 * size, .008 * size, BLUE)
	for drop: Vector2 in [Vector2(-.030, .108), Vector2(0.0, .115), Vector2(.030, .108)]:
		_raw_panel(mb, xf, at.x + drop.x * size, at.y + drop.y * size, at.z, .010 * size, .015 * size, splash)


# A brass cap in a collar. Its sides are darker than its top, so it still looks round when it is lit.
func _start_button() -> void:
	var desk := Node3D.new()
	desk.transform = _desk_top()
	_controls.add_child(desk)
	var mb := MeshBuilder.new()
	var lathe_xf := Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3.ZERO)
	mb.add_lathe(
		lathe_xf,
		[
			[-.022, .060, Color("734512"), true],
			[.005, .058, Color("8f5a1a"), true],
			[.015, .053, Color("e6a532"), true],
			[.020, .045, Color("fff0b0"), true],
			[.022, .034, Color("f2b23a"), true],
		],
		20, Color("f2b23a"), true, false, true
	)
	var part := _bake(mb, desk, "START button", _lamp, 60.0)
	part.position = Vector3(-SIDE, .035, .024)
	Trim.solid(part)
	start = PushButton.new()
	part.add_child(start)
	start.build(Vector3.FORWARD, .014)


# A turned bar on two arms that slides down its slots. Only a hand that takes it moves it.
func _pull(parent: Node3D, tint: Color, paint: Material, with_bucket: bool) -> PushButton:
	var mb := MeshBuilder.new()
	var raw := not with_bucket
	var ferrule := tint.lightened(.26)
	var dark_tint := tint.darkened(.18)
	var bar_xf := Transform3D(Basis(Vector3.BACK, -PI * .5), Vector3.ZERO)
	mb.add_lathe(
		bar_xf,
		[
			[-.114, .008, ferrule, raw],
			[-.108, .022, ferrule, raw],
			[-.094, .022, ferrule, raw],
			[-.088, .017, dark_tint, raw],
			[.000, .0195, tint.lightened(.08), raw],
			[.088, .017, dark_tint, raw],
			[.094, .022, ferrule, raw],
			[.108, .022, ferrule, raw],
			[.114, .008, ferrule, raw],
		],
		8, tint, true, true, true
	)
	for side: int in [-1, 1]:
		var sx := float(side) * .070
		# Clevis collar wrapping the grip bar and chamfered steel slide arm reaching back into the slot.
		var clevis_xf := Transform3D(Basis(Vector3.BACK, -PI * .5), Vector3(sx, 0.0, 0.0))
		mb.add_lathe(
			clevis_xf,
			[[-.013, .0205, Civic.STONE.darkened(.15), raw], [.013, .0205, Civic.STONE.lightened(.08), raw]],
			8, Civic.STONE, true, true, true
		)
		var arm_xf := Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3(sx, 0.0, -.210))
		mb.add_lathe(
			arm_xf,
			[[.000, .011, Civic.STONE.darkened(.18), raw], [.198, .011, Civic.STONE, raw]],
			6, Civic.STONE, false, true, false
		)
	if with_bucket:
		const SIDES := 12
		# Brass mounting boss & miniature Town Hall rain bucket with white belly stripe, white rim, and bail.
		mb.add_lathe(
			Transform3D.IDENTITY,
			[[.016, .018, Civic.BRONZE], [.022, .026, Civic.GOLD]],
			8, Civic.GOLD, false, false, false
		)
		mb.add_lathe(
			Transform3D.IDENTITY,
			[
				[.021, .030, tint.darkened(.15)],
				[.051, .036, tint],
				[.053, .038, Color.WHITE],
				[.059, .0385, Color.WHITE],
				[.061, .0375, tint],
				[.090, .0425, tint.lightened(.10)],
				[.092, .0445, Color.WHITE],
				[.097, .0445, Color.WHITE],
				[.097, .0405, Color.WHITE],
			],
			SIDES, tint, true, true, false
		)
		var water_y := .086
		var inner_col := tint.darkened(.42)
		var water_col := Color("9fd6f2")
		for i in SIDES:
			var a0 := TAU * float(i) / float(SIDES)
			var a1 := TAU * float(i + 1) / float(SIDES)
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var in_dir := -((d0 + d1) * .5).normalized()
			mb.add_flat_quad(
				d0 * .0395 + Vector3.UP * water_y, d1 * .0395 + Vector3.UP * water_y,
				d1 * .0405 + Vector3.UP * .097, d0 * .0405 + Vector3.UP * .097,
				in_dir, inner_col
			)
			mb.add_flat_tri(
				Vector3.UP * water_y,
				d1 * .0395 + Vector3.UP * water_y,
				d0 * .0395 + Vector3.UP * water_y,
				Vector3.UP, water_col
			)
		# Resting wire bail tilted backwards so total height stays within 0.098 m.
		mb.add_tube(
			PackedVector3Array([
				Vector3(-.044, .092, 0.0),
				Vector3(-.034, .096, -.026),
				Vector3(0.0, .097, -.038),
				Vector3(.034, .096, -.026),
				Vector3(.044, .092, 0.0),
			]),
			PackedFloat32Array([.0028, .0028, .0028, .0028, .0028]),
			4, Civic.STONE, Color.WHITE, false, true, true
		)
	var bar := _bake(mb, parent, "Bucket pull" if with_bucket else "Red handle", paint, 60.0)
	bar.position = Vector3(SIDE if with_bucket else 0.0, .86, OUT)
	Trim.solid(bar)
	var pull := PushButton.new()
	bar.add_child(pull)
	pull.build(DOWN, TUG)
	pull.by_grab = true
	pull.grip.within = .07
	return pull


func _bake(mb: MeshBuilder, parent: Node, label: String, paint: Material, distance: float) -> MeshInstance3D:
	var mesh: ArrayMesh = mb.commit(paint)
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.set_meta(&"no_ink", true)
	if distance > 0.0:
		var radius := mesh.get_aabb().size.length() * .5
		var margin := clampf(distance * .18, 3., 24.)
		instance.visibility_range_end = distance + radius + margin
		instance.visibility_range_end_margin = margin
		if RenderingServer.get_current_rendering_method() == "forward_plus":
			instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _raw_panel(mb: MeshBuilder, xf: Transform3D, x: float, y: float, z: float, w: float, h: float, tint: Color) -> void:
	var hw := w * .5
	var hh := h * .5
	var fn := (xf.basis * Vector3.BACK).normalized()
	mb.add_quad(
		xf * Vector3(x - hw, y - hh, z),
		xf * Vector3(x + hw, y - hh, z),
		xf * Vector3(x + hw, y + hh, z),
		xf * Vector3(x - hw, y + hh, z),
		fn, fn, fn, fn,
		tint, tint, tint, tint
	)


func _bolt(mb: MeshBuilder, xf: Transform3D, r: float, h: float, tint: Color) -> void:
	mb.add_lathe(xf, [[.000, r, tint.darkened(.18)], [h, r * .82, tint]], 5, tint, false, false, true)


# Full-thickness wall clipped against rectangular openings, closing every cut jamb cleanly.
func _pierced_wall(
	mb: MeshBuilder, xf: Transform3D,
	x: float, y: float, z0: float, z1: float, w: float, h: float,
	holes: Array[Rect2], front_col: Color, back_col: Color, jamb_col: Color
) -> void:
	var full := Rect2(x - w * .5, y - h * .5, w, h)
	var pieces: Array[Rect2] = [full]
	for hole: Rect2 in holes:
		for i in range(pieces.size() - 1, -1, -1):
			var r: Rect2 = pieces[i]
			if not r.intersects(hole):
				continue
			var cut: Rect2 = r.intersection(hole)
			pieces.remove_at(i)
			if cut.position.x - r.position.x > .0001:
				pieces.append(Rect2(r.position.x, r.position.y, cut.position.x - r.position.x, r.size.y))
			if r.end.x - cut.end.x > .0001:
				pieces.append(Rect2(cut.end.x, r.position.y, r.end.x - cut.end.x, r.size.y))
			if cut.position.y - r.position.y > .0001:
				pieces.append(Rect2(cut.position.x, r.position.y, cut.size.x, cut.position.y - r.position.y))
			if r.end.y - cut.end.y > .0001:
				pieces.append(Rect2(cut.position.x, cut.end.y, cut.size.x, r.end.y - cut.end.y))
	var fwd := (xf.basis * Vector3.BACK).normalized()
	var up := (xf.basis * Vector3.UP).normalized()
	var right := (xf.basis * Vector3.RIGHT).normalized()
	for r: Rect2 in pieces:
		var x0 := r.position.x
		var x1 := r.end.x
		var y0 := r.position.y
		var y1 := r.end.y
		mb.add_flat_quad(xf * Vector3(x0, y0, z1), xf * Vector3(x1, y0, z1), xf * Vector3(x1, y1, z1), xf * Vector3(x0, y1, z1), fwd, front_col)
		mb.add_flat_quad(xf * Vector3(x1, y0, z0), xf * Vector3(x0, y0, z0), xf * Vector3(x0, y1, z0), xf * Vector3(x1, y1, z0), -fwd, back_col)
	for hole: Rect2 in holes:
		var cut: Rect2 = full.intersection(hole)
		if cut.size.x <= .0001 or cut.size.y <= .0001:
			continue
		var hx0 := cut.position.x
		var hx1 := cut.end.x
		var hy0 := cut.position.y
		var hy1 := cut.end.y
		mb.add_flat_quad(xf * Vector3(hx0, hy0, z0), xf * Vector3(hx1, hy0, z0), xf * Vector3(hx1, hy0, z1), xf * Vector3(hx0, hy0, z1), up, jamb_col)
		mb.add_flat_quad(xf * Vector3(hx0, hy1, z1), xf * Vector3(hx1, hy1, z1), xf * Vector3(hx1, hy1, z0), xf * Vector3(hx0, hy1, z0), -up, jamb_col)
		mb.add_flat_quad(xf * Vector3(hx0, hy0, z1), xf * Vector3(hx0, hy1, z1), xf * Vector3(hx0, hy1, z0), xf * Vector3(hx0, hy0, z0), right, jamb_col)
		mb.add_flat_quad(xf * Vector3(hx1, hy0, z0), xf * Vector3(hx1, hy1, z0), xf * Vector3(hx1, hy1, z1), xf * Vector3(hx1, hy0, z1), -right, jamb_col)


func _lettering(mb: MeshBuilder, xf: Transform3D, words: String, at: Vector3, width: float, height: float, tint: Color) -> void:
	var text := TextMesh.new()
	text.font = ThemeDB.fallback_font
	text.font_size = 64
	text.curve_step = 2.0
	text.depth = 0.0
	text.text = words
	var bounds: AABB = text.get_aabb()
	var scale := minf(width / bounds.size.x, height / bounds.size.y)
	var triangles: PackedVector3Array = text.get_faces()
	var offset := at - bounds.get_center() * scale
	var fn := (xf.basis * Vector3.BACK).normalized()
	for i in range(0, triangles.size(), 3):
		var v0 := xf * (offset + triangles[i] * scale)
		var v1 := xf * (offset + triangles[i + 1] * scale)
		var v2 := xf * (offset + triangles[i + 2] * scale)
		mb.add_tri(v0, v1, v2, fn, fn, fn, tint, tint, tint)


func _add_box_shape(body: StaticBody3D, size: Vector3, at: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = at
	body.add_child(shape)


func _add_cyl_shape(body: StaticBody3D, radius: float, height: float, xf: Transform3D) -> void:
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	var shape := CollisionShape3D.new()
	shape.shape = cyl
	shape.transform = xf
	body.add_child(shape)


func _stay(pull: PushButton, what: Signal) -> void:
	if not pull.stays:
		pull.stays = true    # it stays down until the show starts over
		what.emit()


# With a new desk, if a fire has been at it.
func rest() -> void:
	Fire.blaze.mend(_solid)
	for pull: PushButton in [handle, pail]:
		if pull.grip.holder:
			PushButton.grabber.finish_action(pull.grip.holder)    # it goes out of the hand that still has it
		pull.stays = false
		pull.down = false
		pull.depth = 0.0
		pull.part.position = Vector3(pull.part.position.x, .86, OUT)
	pop(-1.0)


func burnt() -> bool:
	return Fire.blaze.marked(_solid)


# The red handle, so many seconds after it was let out. It springs, and cannot be taken before it is there.
func pop(since: float) -> void:
	var far := 1.0 - exp(-13.0 * since) * cos(24.0 * since) if since > 0.0 else 0.0
	_slide.position.z = lerpf(IN - OUT, 0.0, far)
	_slide.visible = since > 0.0
	_slide.process_mode = PROCESS_MODE_INHERIT if since > 0.0 else PROCESS_MODE_DISABLED   # no hand meets it in there
	handle.grip.enabled = since > .1
	_alarm.set_shader_parameter("power", 1.7 if since > 0.0 else .2)


# START: 0 without power, a glow while it waits, and bright during a show.
func lit(much: float) -> void:
	if _lamp.get_shader_parameter("power") != much:    # asked in every tick of the fall
		_lamp.set_shader_parameter("power", much)
