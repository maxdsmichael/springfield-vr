extends Node3D
## Unoccupied scenery. Local +Z is the grille. Dimensions include the bumpers.
const Batch = preload("res://town/exteriors/batch.gd")
const Coachwork = preload("res://town/vehicle/coachwork.gd")
const Layers = preload("res://lib/layers.gd")
const RUBBER := Color("#211f2e", .8)   # alpha names the finish (shaders/finish.gdshader)
const WALL := Color("#3f3b4e", .8)     # the side of a tyre, dusty from the road
const INK := Color("#332739")
const CHROME := Color("#c8d7db", .05)
const STEEL := Color("#566076", .05)
const SKY := Color("#6998b5")
const GLINT := Color("#b3deeb")
const LAMP := Color("#fff0bb")
const AMBER := Color("#f99a32")
const BRAKE := Color("#ba233d")
const SEDAN := 0
const WAGON := 1
const VAN := 2
const NEAR := 34.0       # from here on a car is a few faces in the same colours

var _shell: Coachwork.Hull
var _detail: Coachwork.Hull
var _far: Coachwork.Hull
var _ground: Batch      # the pads and their lines, in plain paint that gets wet and snowed on like the walks
var _body: StaticBody3D
var _place: Transform3D
var _color: Color
var _type: int
var _belt: float
var _wheels: Array[Transform3D] = []


func setup(app: Node, _roads: Dictionary, lots: Array) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/finish.gdshader")
	app.landscape.painted.append(paint)
	var plain := StandardMaterial3D.new()
	plain.vertex_color_use_as_albedo = true
	plain.vertex_color_is_srgb = true
	plain.roughness = 0.69
	var rubber := paint.duplicate() as ShaderMaterial
	rubber.set_shader_parameter("tyre", true)     # tread and ribs
	app.landscape.painted.append(rubber)
	var wheel := _draw_wheel().mesh_with(rubber)
	for lot: Dictionary in lots:
		if lot.id not in ["kwik", "plant", "row-10", "row-12"]:
			continue
		_body = StaticBody3D.new()
		_body.name = str(lot.id) + " parked cars"
		_body.position = lot.entry
		# Block the player and sedan without offering the roof as a jump destination.
		_body.collision_layer = Layers.FURNITURE | Layers.HAND_WORLD
		_body.collision_mask = 0
		add_child(_body)
		_new_row()
		_ground = Batch.new()
		match lot.id:
			"kwik":
				# The tiled forecourt sits just above the painted parking slab, and falls 2 mm from one axle to the other.
				_car(Vector3(4.98, 0.0122, 4.32), 0, SEDAN, Color("#cc2a38"), 0.00077)
			"plant":
				_car(Vector3(-13.415, 0.008, 4.42), PI, WAGON, Color("#277e83"))
				_car(Vector3(-8.395, 0.008, 4.46), 0, VAN, Color("#f6aa36"))
			"row-10":
				# Parallel bay on the shop's east half, away from the west drain.
				_pad(4.52, 2.27, 5.36, 2.61, true)
				_car(Vector3(4.52, 0.009, 2.27), PI / 2, WAGON, Color("#6481b9"))
			"row-12":
				# Short resident court behind the north-facing apartments. Leave
				# the centre stall vacant and the service lane beyond it clear.
				var rear: float = lot.rect.size.y + 3.835
				_pad(-1.25, rear, 8.34, 5.65, false)
				_car(Vector3(-4.03, 0.009, rear), PI, SEDAN, Color("#bc869e"))
				_car(Vector3(1.53, 0.009, rear), 0, VAN, Color("#e4dec8"))
		_finish_row(_body, paint, wheel, NEAR)
		if lot.id == "plant":
			# A separate range keeps the employee cars in their distant
			# model on the public road, including the stop at the booth.
			var employees := Node3D.new()
			employees.name = "East row"
			_body.add_child(employees)
			_new_row()
			_shift_parking()
			_finish_row(employees, paint, wheel, 17.)
		_ground.bake(_body, "Pads", plain, 194)
	_shell = null
	_detail = null
	_far = null
	_ground = null
	_body = null


func _new_row() -> void:
	_shell = Coachwork.Hull.new()
	_detail = Coachwork.Hull.new()
	_far = Coachwork.Hull.new()
	_wheels.clear()


func _finish_row(group: Node3D, paint: Material, wheel: Mesh, reach: float) -> void:
	_shell.bake(group, "Coachwork", paint, reach)
	var shell: GeometryInstance3D = group.get_child(-1)
	_far.bake(group, "Far coachwork", paint, 194)
	var far: GeometryInstance3D = group.get_child(-1)
	# One gives way to the other at the same step, without a margin: in between, neither would show.
	shell.visibility_range_end_margin = 0
	far.visibility_range_begin = shell.visibility_range_end
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = wheel
	copies.instance_count = _wheels.size()
	for i in _wheels.size():
		copies.set_instance_transform(i, _wheels[i])
	var wheels := MultiMeshInstance3D.new()
	wheels.name = "Wheels"
	wheels.multimesh = copies
	wheels.set_meta(&"no_ink", true)
	wheels.visibility_range_end = shell.visibility_range_end
	group.add_child(wheels)
	# bake() takes the shadow from all that is hidden far away. A car needs its own.
	for part: GeometryInstance3D in [shell, far]:
		part.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_detail.bake(group, "Brightwork", paint, reach)
	# The bumpers stay as long as the body they are on. The far copy has bumpers of its own.
	var bright: GeometryInstance3D = group.get_child(-1)
	bright.visibility_range_end = shell.visibility_range_end
	bright.visibility_range_end_margin = 0
	bright.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


# The office shares its asphalt with the employee lot. Leave the drive
# through the east gate free and keep the spaces out of the delivery path.
func _shift_parking() -> void:
	const WIDTH := 2.84
	const ROW := 28.65
	const FRONT := -4.5
	_ground.frame = Transform3D.IDENTITY
	for i in 11:
		var z := FRONT - i*WIDTH
		_ground.box(Vector3(ROW,.009,z),Vector3(5.43,.004,.09),LAMP)
		_ground.box(Vector3(ROW-2.7,.009,z),Vector3(.09,.004,.45),LAMP)
	_ground.box(Vector3(ROW+2.7,.009,FRONT-5.*WIDTH),Vector3(.09,.004,10.*WIDTH),LAMP)
	_car(Vector3(ROW,.003,FRONT-1.5*WIDTH), -PI/2., SEDAN, Color("#9d3e54"))
	_car(Vector3(ROW-.06,.003,FRONT-4.5*WIDTH), PI/2., WAGON, Color("#6992ca"))


func _pad(x: float, z: float, width: float, depth: float, parallel: bool) -> void:
	_ground.box(Vector3(x, 0.004, z), Vector3(width, 0.01, depth), Color("#696a80"))
	var spaces := 1 if parallel else 3
	for i in spaces + 1:
		var at := Vector3(x + (width - 0.22) * (float(i) / spaces - 0.5), 0.011, z)
		_ground.box(at, Vector3(0.071, 0.004, depth - 0.19), LAMP)
		for side: int in [-1, 1]:
			_ground.box(at + Vector3(0, 0.001, side * (depth / 2 - 0.125)),
					Vector3(0.21, 0.005, 0.07), LAMP)


func _car(at: Vector3, yaw: float, model: int, tint: Color, slope := 0.0) -> void:
	_type = model
	_color = tint
	_belt = 1.052 if model == VAN else 0.923
	_place = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, slope), at)
	_ground.frame = _place
	for b: Coachwork.Hull in [_shell, _detail, _far]:
		_measure(b)
	# Dark underneath and behind every gap. The belly stops inboard of the tires.
	_shell.box(Vector3(0, 0.43, 0), Vector3(1.22, 0.42, 3.74), RUBBER)
	_shell.box(Vector3(0, 0.335, 0), Vector3(1.61, 0.05, 1.78), RUBBER)
	_shell.put(Coachwork.TO_SKY)
	_shell.slab(Vector2(1.55, 3.77), 0.10, [RUBBER, Vector2(0, _belt - 0.026), Vector2(0, _belt - 0.020), Vector2(0.775, _belt - 0.020)], 3)
	_shell.put()
	_shell.shell([[Vector2(-0.837, -0.90), Vector2(0.0785, 0.0785)], [Vector2(0.0835, 0.0835), Vector2(0.88, 0.92)]], 0.615)
	for s: int in [-1, 1]:
		_flank(s)
		for axle: float in [-1.297, 1.297]:
			_wheel(s, axle)
	_ends()
	_cabin()
	_from_afar()
	# Darker between the wheels, where no light gets in. The sun draws the shadow of the car itself.
	_shadow(Vector3.ZERO, Vector2(1.18, 3.30), 0.30, Color("#464457"), 0.002)
	_solid(Vector3(0, (_belt + 0.21) / 2, 0), Vector3(1.661, _belt - 0.21, 4.092))


# The body is drawn with its nose towards -Z, with fewer steps than the car that you drive.
func _measure(b: Coachwork.Hull) -> void:
	b.base = _place * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	b.put()
	b.arcs = 16
	b.flare = [Vector2(0, -0.015), Vector2(0.004, 0.0105), Vector2(0.026, -0.0050)]
	b.bends = 5
	b.long = 1.96
	b.half = 0.833
	b.axle = Vector2(1.297, 0.328)
	b.reach = Vector2(0.375, 0.375)
	b.inboard = 0.615
	b.foot = 0.25
	b.sill = 0.31
	b.knee = 0.715
	b.belt = _belt
	b.section = [Vector2(0.25, 0.045), Vector2(0.31, 0.012), Vector2(0.45, 0.001), Vector2(0.741, 0), Vector2(0.79, 0.003),
			Vector2(_belt - 0.055, 0.020), Vector2(_belt - 0.018, 0.036), Vector2(_belt, 0.062)]
	b.seam = 0.741
	b.skirt = [0.31, 0.45, 0.741]
	b.shoulder = [0.741, 0.79, _belt - 0.055, _belt - 0.018, _belt]
	b.coat = _color
	b.sunk = _color.darkened(0.43)
	b.dark = INK
	b.bright = CHROME
	b.rubber = RUBBER


func _solid(center: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.transform = _place.translated_local(center)
	_body.add_child(collider)


func _shadow(at: Vector3, size: Vector2, radius: float, color: Color, height: float) -> void:
	var hub := at + Vector3.UP * height
	var line := Coachwork.Sheet.plate(size, radius, 5)
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		_ground.face(hub, hub + Vector3(a.x, 0, -a.y), hub + Vector3(b.x, 0, -b.y), color)


# The trim on the doors and wings, cut where the panels meet.
func _flank(s: int) -> void:
	var line := _color.darkened(0.41)
	for run: Array in [[-1.80, -0.916], [-0.886, 0.073], [0.089, 0.905], [0.937, 1.80]]:
		_detail.strip(s, run[0], run[1], 0.741, Vector2(0.024, 0.009), line)
	for run: Array in [[-0.826, 0.073], [0.089, 0.870]]:
		_detail.strip(s, run[0], run[1], 0.412, Vector2(0.070, 0.022), INK)
		_detail.strip(s, run[0] + 0.006, run[1] - 0.006, 0.421, Vector2(0.020, 0.032), CHROME)
	for z: float in [-0.688, 0.23]:
		_detail.handle(s, z, 0.654)
	# A mirror on its arm.
	var out := Vector3(s, 1, 1)
	_detail.pipe(PackedVector3Array([Vector3(0.772, _belt + 0.035, -0.769) * out, Vector3(0.866, _belt + 0.108, -0.769) * out]), 0.022, 0.015, INK, 10)
	_detail.put(Basis.IDENTITY, Vector3(s * 0.895, _belt + 0.134, -0.765))
	_detail.slab(Vector2(0.150, 0.113), 0.046, [_color, Vector2(0.0565, -0.0545), Vector2(0.032, -0.0535), Vector2(0.013, -0.0420), Vector2(0, -0.0100),
			Vector2(0, 0.026), INK, Vector2(0.005, 0.035), Vector2(0.0105, 0.0315), Color(GLINT, 0.05), Vector2(0.0105, 0.0315), Vector2(0.0565, 0.0315)], 5)
	_detail.put()


# Lamps, bumpers and plates.
func _ends() -> void:
	for end: int in [-1, 1]:
		var front := end < 0
		var turned := Coachwork.TO_NOSE if front else Basis.IDENTITY
		_shell.put()
		_detail.put()
		var bumper := _shell.bow(end, 0.387, Vector2(0.8215, 2.027), 1.752, 0.12)
		_shell.bar(bumper, Coachwork.Sheet.plate(Vector2(0.157, 0.068), 0.027, 1), Vector3.UP, 0.026, RUBBER)
		var bead := _detail.bow(end, 0.424, Vector2(0.8555, 2.061), 1.775, 0.154)
		var run := Coachwork.Sheet.length(bead)
		_detail.sweep(bead, [CHROME, Vector2(0, 0), Vector2(0.012, 0.002), Vector2(0.019, 0.009), Vector2(0.021, 0.020), Vector2(0.021, run - 0.020),
				Vector2(0.019, run - 0.009), Vector2(0.012, run - 0.002), Vector2(0, run)], 8, Vector2(1, 0.42), Vector3.UP)
		_detail.put(turned, Vector3(0, 0.367, end * 2.084))
		_detail.number_plate(Vector2(0.383, 0.139), LAMP, INK, [0.51, 0.425, 0.34, 0.51, 0.425, 0.34])
		for side: int in [-1, 1]:
			_detail.put(turned, Vector3(side * 0.690, 0.345, end * 1.98))
			_detail.slab(Vector2(0.084, 0.200), 0.030, [RUBBER, Vector2(0, 0), Vector2(0, 0.082), Vector2(0.007, 0.095), Vector2(0.042, 0.101)], 2)
			_lamps(turned, Vector3(side * 0.624, 0.632, end * 1.950), side, front)
		if front:
			_shell.put(turned, Vector3(0, 0.637, -1.950))
			_shell.slab(Vector2(0.868, 0.222), 0.042, [CHROME, Vector2(0, -0.02), Vector2(0, 0.040), Vector2(0.0045, 0.049), Vector2(0.0125, 0.049), INK,
					Vector2(0.0150, 0.014), Vector2(0.111, 0.014)], 5)
			for i in 4:
				var y := (i - 1.5) * 0.046
				_detail.put()
				_detail.sweep(PackedVector3Array([Vector3(-0.420, 0.637 + y, -1.987), Vector3(0.420, 0.637 + y, -1.987)]),
						[STEEL, Vector2(0.010, 0), Vector2(0.010, 0.840)], 6, Vector2(1, 1.2), Vector3.UP)
			_detail.put(turned, Vector3(0, 0.637, -1.985))
			_detail.slab(Vector2(0.078, 0.110), 0.022, [CHROME, Vector2(0, 0), Vector2(0, 0.026), Vector2(0.003, 0.033), Vector2(0.010, 0.037), Vector2(0.039, 0.037)], 4)
		else:
			_detail.put(turned, Vector3(0, 0.700, 1.945))
			_detail.slab(Vector2(0.238, 0.046), 0.018, [CHROME, Vector2(0, -0.01), Vector2(0, 0.034), Vector2(0.004, 0.041), Vector2(0.011, 0.044), Vector2(0.023, 0.044)], 4)
			_detail.put()
			_detail.turn(Vector3(0.532, 0.242, 1.80), Vector3.BACK, [STEEL, Vector2(0.038, 0), Vector2(0.041, 0.270),
					Vector2(0.036, 0.276), INK, Vector2(0.034, 0.200), Vector2(0, 0.200)], 14)
	_shell.put()
	_detail.put()


# One bright housing holds the lamp and the indicator beside it, and goes round the corner with the skin.
func _lamps(turned: Basis, at: Vector3, side: int, front: bool) -> void:
	var first := _shell._points.size()
	_shell.put(turned, at)
	_shell.slab(Vector2(0.352, 0.214), 0.046, [CHROME, Vector2(0, -0.03), Vector2(0, 0.041), Vector2(0.0050, 0.049), Vector2(0.0125, 0.049), INK,
			Vector2(0.0150, 0.028), Vector2(0.107, 0.028)], 5, 1)
	var glass := LAMP if front else BRAKE
	_shell.put(turned, at - Vector3(side * 0.030, 0, 0))
	_shell.slab(Vector2(0.250, 0.172), 0.034, [glass, Vector2(0, 0.028), Vector2(0.002, 0.044), Vector2(0.009, 0.052),
			Vector2(0.022, 0.054), Vector2(0.086, 0.054)], 5, 1)
	_shell.put(turned, at + Vector3(side * 0.133, 0, 0))
	_shell.slab(Vector2(0.050, 0.172), 0.016, [AMBER, Vector2(0, 0.028), Vector2(0.001, 0.044), Vector2(0.005, 0.050), Vector2(0.012, 0.053), Vector2(0.025, 0.053)], 3)
	_shell.wrap(first)
	first = _detail._points.size()
	_detail.put(turned, at + Vector3(-side * 0.030, 0.046, 0))
	_detail.slab(Vector2(0.196, 0.026), 0.012, [Color.WHITE if front else Color("#fc8d76"), Vector2(0, 0.0538), Vector2(0.004, 0.0560), Vector2(0.013, 0.0560)], 2, 1)
	_detail.wrap(first)


func _cabin() -> void:
	var van := _type == VAN
	var short_tail := _type == SEDAN
	var rear := -1.359 if short_tail else -1.928
	var front := 1.564 if van else 1.056
	var top_back := -0.776 if short_tail else -1.731
	var top_front := 1.074 if van else 0.526
	var y: float = [1.427, 1.546, 1.947][_type]
	var inset := 0.701 if van else 0.647
	# Convex hull follows the sloped windscreen and rear hatch for hand contact.
	var shape := ConvexPolygonShape3D.new()
	var corners := PackedVector3Array()
	for x: int in [-1, 1]:
		corners.append_array([Vector3(x * 0.78, _belt, rear), Vector3(x * 0.78, _belt, front), Vector3(x * inset, y, top_back), Vector3(x * inset, y, top_front)])
	shape.points = corners
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = _place
	_body.add_child(collider)
	# From here on the nose looks towards -Z, as in the body below.
	var edge := _shell.section[-1].y
	var tip := _shell.long - edge - 0.008
	# The decks begin under the round corners of the cabin.
	_shell.deck([-front + 0.12, -lerpf(front, tip, 0.35), -lerpf(front, tip, 0.7), -tip + 0.037, -tip + 0.018, -tip + 0.005, -tip])
	_far.deck([-front + 0.12, -tip + 0.018, -tip])
	if short_tail:
		_shell.deck([tip, tip - 0.005, tip - 0.018, tip - 0.037, 1.62, 1.24])
		_far.deck([tip, tip - 0.018, 1.24])
	# The foot of the cabin stands just inside the upper edge of the body, which draws in towards both ends.
	var tail := -rear if short_tail else (tip + 0.004) * 0.992
	var foot := [-front, tail, (_shell.half - edge - 0.004) * (1 - 0.022 * pow(maxf(front, tail) / _shell.long, 2))]
	var head := [-top_front, -top_back, inset]
	var round_off := Vector2(0.11, 0.11 if short_tail else 0.066)
	var length := top_front - top_back
	var middle := -(top_front + top_back) * 0.5
	var wide := inset + 0.0315
	var roof := LAMP if _type == WAGON else _color.lightened(0.109)
	for b: Coachwork.Hull in [_shell, _far]:
		var steps := 5 if b == _shell else 1
		var rings: Array[PackedVector3Array] = [_plan(foot, _belt - 0.030, round_off, steps), _plan(foot, _belt, round_off, steps),
				_plan(head, y, Vector2(0.09, 0.09), steps)]
		b.skin(rings, PackedColorArray([INK, INK, INK]))
		b.put(Coachwork.TO_SKY, Vector3(0, y, middle))
		b.slab(Vector2(wide * 2, length + 0.079), 0.115, [roof, Vector2(0.060, -0.006), Vector2(0.002, -0.004), Vector2(0, 0.014), Vector2(0.007, 0.034),
				Vector2(0.026, 0.055), Vector2(0.075, 0.071), Vector2(0.20, 0.080), Vector2(wide, 0.084)] if b == _shell
				else [roof, Vector2(0.060, -0.006), Vector2(0, 0.004), Vector2(0.007, 0.034), Vector2(0.075, 0.071), Vector2(wide, 0.084)], steps)
		b.put()
	for side: int in [-1, 1]:
		# Seen from outside: lower left, lower right, upper right, upper left.
		var ahead := [Vector3(side * foot[2], _belt, foot[0]), Vector3(side * inset, y, head[0])]
		var astern := [Vector3(side * foot[2], _belt, foot[1]), Vector3(side * inset, y, head[1])]
		if side < 0:
			_glaze(ahead[0], astern[0], astern[1], ahead[1], true)
			_glaze(Vector3(foot[2], _belt, foot[0]), Vector3(-foot[2], _belt, foot[0]), Vector3(-inset, y, head[0]), Vector3(inset, y, head[0]), false)
		else:
			_glaze(astern[0], ahead[0], ahead[1], astern[1], true)
			_glaze(Vector3(-foot[2], _belt, foot[1]), Vector3(foot[2], _belt, foot[1]), Vector3(inset, y, head[1]), Vector3(-inset, y, head[1]), false)
	# The gutter runs all the way round.
	_detail.put(Coachwork.TO_SKY, Vector3(0, y, middle))
	_detail.slab(Vector2(wide * 2, length + 0.079), 0.115, [CHROME, Vector2(0.003, -0.0015), Vector2(-0.0052, 0.0010), Vector2(-0.0062, 0.0045), Vector2(-0.0052, 0.0080),
			Vector2(0.003, 0.0105)], 5)
	_detail.put()
	if _type == WAGON:
		for side: int in [-1, 1]:
			for z: float in [1.37, -0.193]:
				# A foot carries the rail in a clamp.
				_detail.turn(Vector3(side * 0.552, y + 0.070, z), Vector3.UP, [RUBBER, Vector2(0.036, 0), Vector2(0.036, 0.014), Vector2(0.018, 0.026),
						Vector2(0.015, 0.100)], 14)
				_detail.turn(Vector3(side * 0.552, y + 0.181, z - 0.025), Vector3.BACK, [STEEL, Vector2(0.0220, 0), Vector2(0.0290, 0.003),
						Vector2(0.0290, 0.047), Vector2(0.0220, 0.050)], 14)
			for end: int in [-1, 1]:
				_detail.turn(Vector3(side * 0.552, y + 0.066, middle + end * 0.950), Vector3.UP, [RUBBER, Vector2(0.036, 0), Vector2(0.036, 0.020), Vector2(0.022, 0.032)], 14)
			var rail := Coachwork.Sheet.bend([Vector3(side * 0.552, y + 0.072, middle - 0.950), Vector3(side * 0.552, y + 0.181, middle - 0.950),
					Vector3(side * 0.552, y + 0.181, middle + 0.950), Vector3(side * 0.552, y + 0.072, middle + 0.950)], 0.05, 0.27)
			_detail.pipe(rail, 0.0225, 0.0225, CHROME, 12)


# A level cut through the cabin, with round corners. `ends` is (nose, tail, half as wide), `radii` those at the nose and at
# the tail.
func _plan(ends: Array, height: float, radii: Vector2, steps: int) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in 4:
		var astern := i == 0 or i == 3
		var r := radii.y if astern else radii.x
		var hub := Vector2((ends[2] - r) * (1 if i < 2 else -1), ends[1] - r if astern else ends[0] + r)
		for j in steps + 1:
			var way := Vector2.from_angle(PI * 0.5 * (i - 1 + float(j) / steps)) * r
			ring.push_back(Vector3(hub.x + way.x, height, hub.y - way.y))
	return ring


# A side of the cabin: windows with round corners in a bright bead. A van has pressed panels where its load is.
func _glaze(a: Vector3, b: Vector3, c: Vector3, d: Vector3, flank: bool) -> void:
	var normal := (b - a).cross(d - a).normalized()
	var divisions := 1 if not flank else (2 if _type == SEDAN else 3)
	var end := (0.085 if flank else 0.105) / a.distance_to(b)     # room for the round corners of the cabin
	for i in divisions:
		var lo := end if i == 0 else (i + 0.044) / divisions
		var hi := 1.0 - end if i == divisions - 1 else (i + 0.956) / divisions
		var quad: Array[Vector3] = [a.lerp(b, lo).lerp(d.lerp(c, lo), 0.085), a.lerp(b, hi).lerp(d.lerp(c, hi), 0.085),
				a.lerp(b, hi).lerp(d.lerp(c, hi), 0.935), a.lerp(b, lo).lerp(d.lerp(c, lo), 0.935)]
		var blind := _type == VAN and flank and (quad[0].z + quad[1].z) * 0.5 > -0.39
		var over := normal * 0.012
		_far.face(quad[0] + over, quad[1] + over, quad[2] + over, _color if blind else Color(STEEL, 1).lerp(SKY, 0.7), quad[3] + over)
		if blind:
			# Sheet steel, pressed in so that it does not drum. The stripe is painted across it from edge to edge.
			_shell.inlay(quad, 0.055, [_color, Vector2(0, -0.006), Vector2(0.004, 0.0050), Vector2(0.014, 0.0090), Vector3(0.050, 0.0090, 0.042),
					Vector3(0.060, 0.0030, 0.037), Vector3(0.070, 0.0012, 0.034)], 4)
			var rows: Array[PackedVector3Array] = []
			for v: float in [0.150, 0.235]:
				var from := quad[0].lerp(quad[3], v)
				var to := quad[1].lerp(quad[2], v)
				var on := from.direction_to(to)
				var row := PackedVector3Array()
				for step: Vector2 in [Vector2(0.004, 0.0050), Vector2(0.014, 0.0090), Vector2(0.050, 0.0090), Vector2(0.060, 0.0030), Vector2(0.070, 0.0012)]:
					row.insert(row.size() / 2, from + on * step.x + normal * (step.y + 0.0010))
					row.insert(row.size() / 2 + 1, to - on * step.x + normal * (step.y + 0.0010))
				rows.push_back(row)
			_detail.cover(rows, LAMP)
			continue
		var ring := _shell.inlay(quad, 0.060, [CHROME, Vector2(0, -0.014), Vector2(0.002, 0.0080), Vector2(0.0115, 0.0068), INK, Vector2(0.0135, 0.0040)], 5, false)
		var first := _shell._colors.size()
		_shell.pane(ring, SKY)
		# The glass is dark at the bottom, where the doors shut out the light, and mirrors the sky above.
		var low := (_shell.frame * quad[0]).y
		var high := (_shell.frame * quad[3]).y
		for n in range(first, _shell._colors.size()):
			_shell._colors[n] = Color(STEEL, 1).lerp(SKY.lightened(0.10), smoothstep(0, 0.85, (_shell._points[n].y - low) / (high - low)))
		# Two streaks of light.
		over = normal * 0.0055
		for band: Vector2 in [Vector2(0.14, 0.27), Vector2(0.33, 0.375)]:
			var line: Array[Vector3] = []
			for k: Vector2 in [Vector2(band.x, 0.075), Vector2(band.y, 0.075), Vector2(band.y + 0.24, 0.925), Vector2(band.x + 0.24, 0.925)]:
				line.append(quad[0].lerp(quad[1], k.x).lerp(quad[3].lerp(quad[2], k.x), k.y) + over)
			_detail.face(line[0], line[1], line[2], SKY.lerp(GLINT, 0.75), line[3])


# The same car for the far end of the street: its outline, its wheels and its lamps.
func _from_afar() -> void:
	var start := _far.long - _far.corner
	var bend := _far.corner * PI / 4
	var columns := [_far.nose(0), start + bend * 2, start + bend, start, 0.0, -start, -start - bend, -start - bend * 2, -_far.nose(0)].map(
			func(s: float) -> Vector3: return Vector3(s, _far.foot, s))
	columns.reverse()
	for side: int in [-1, 1]:
		_far.panel_of(side, columns, [_far.foot, 0.45, 0.741, _belt - 0.055, _belt], _color)
		_far.strip(side, -1.80, 1.80, 0.741, Vector2(0.024, 0.012), _color.darkened(0.41))
		_far.strip(side, -0.826, 0.870, 0.412, Vector2(0.070, 0.024), INK)
		for z: float in [-1.297, 1.297]:
			_far.turn(Vector3(0, 0.328, z), Vector3.RIGHT * side, [INK, Vector2(0.366, 0.828), Vector2(0, 0.830)], 14)
			_far.turn(Vector3(0, 0.328, z), Vector3.RIGHT * side, [RUBBER, Vector2(0.328, 0.700), Vector2(0.328, 0.840), Vector2(0.306, 0.859), WALL, Vector2(0.220, 0.865),
					CHROME, Vector2(0.205, 0.874), Vector2(0.080, 0.860), STEEL, Vector2(0.060, 0.880), Vector2(0, 0.888)], 14)
	for end: int in [-1, 1]:
		for side: int in [-1, 1]:
			_far.box(Vector3(side * 0.624, 0.632, end * 1.965), Vector3(0.352, 0.214, 0.050), CHROME)
			_far.box(Vector3(side * 0.594, 0.632, end * 1.970), Vector3(0.250, 0.172, 0.054), LAMP if end < 0 else BRAKE)
			_far.box(Vector3(side * 0.757, 0.632, end * 1.970), Vector3(0.050, 0.172, 0.054), AMBER)
		_far.box(Vector3(0, 0.387, end * 1.965), Vector3(1.643, 0.157, 0.150), RUBBER)
		_far.box(Vector3(0, 0.424, end * 1.985), Vector3(1.660, 0.042, 0.150), CHROME)
		_far.box(Vector3(0, 0.367, end * 2.070), Vector3(0.383, 0.139, 0.050), LAMP)
	_far.box(Vector3(0, 0.637, -1.970), Vector3(0.868, 0.222, 0.050), STEEL.darkened(0.3))


# A wheel turned on a lathe, its outside towards +x: tread, round shoulders and a side wall, then a pressed rim with eight
# slots, a cap and five nuts. The shader cuts the tread and draws the ribs (shaders/finish.gdshader).
func _draw_wheel() -> Coachwork.Sheet:
	var b := Coachwork.Sheet.new()
	b.turn(Vector3.ZERO, Vector3.RIGHT, [RUBBER, Vector2(0.306, -0.098), Vector2(0.328, -0.068), Vector2(0.328, 0.066), Vector2(0.322, 0.088),
			WALL, Vector2(0.303, 0.1020), Vector2(0.2235, 0.1075), CHROME, Vector2(0.2140, 0.1175), Vector2(0.1930, 0.1010), Vector2(0.1160, 0.1010)], 40)
	b.turn(Vector3.ZERO, Vector3.RIGHT, [CHROME, Vector2(0.1190, 0.1005), Vector2(0.1150, 0.1065), Vector2(0.0800, 0.1065), STEEL, Vector2(0.0800, 0.1065), Vector2(0.0775, 0.1210),
			Vector2(0.0540, 0.1320), Vector2(0, 0.1360)], 24)
	for i in 8:
		b.put(Basis(Vector3.RIGHT, i * TAU / 8) * Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT))
		b.frame.origin = b.frame.basis * Vector3(0, 0.1530, 0.1010)
		b.slab(Vector2(0.044, 0.056), 0.019, [CHROME, Vector2(-0.0035, 0), Vector2(0, 0.0032), INK, Vector2(0.0020, 0.0010), Vector2(0.022, 0.0006)], 2)
	b.put()
	for i in 5:
		b.turn(Vector3(0.1065, 0, 0) + Vector3.UP.rotated(Vector3.RIGHT, i * TAU / 5) * 0.0975, Vector3.RIGHT,
				[INK, Vector2(0.0155, 0.0004), Vector2(0.0125, 0.0008), CHROME, Vector2(0.0120, 0.0105), Vector2(0.0080, 0.0130), Vector2(0, 0.0130)], 6)
	return b


func _wheel(side: int, z: float) -> void:
	var at := Vector3(0, 0.328, z)
	var axis := Vector3.RIGHT * side
	_shadow(Vector3(side * 0.745, 0, z), Vector2(0.15, 0.17), 0.06, Color(RUBBER, 1), 0.004)
	_wheels.push_back(_place * Transform3D(Basis(Vector3.UP, 0.0 if side > 0 else PI), at + axis * 0.758))
	_solid(at + axis * 0.758, Vector3(0.224, 0.646, 0.598))
