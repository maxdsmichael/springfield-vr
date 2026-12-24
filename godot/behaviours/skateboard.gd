# Behaviour "skateboard": Bart's skateboard rolls on its wheels.
#
# The board is an ordinary carried thing (a grabbable prop): you pick it up, carry it and throw it like
# anything else, and its deck lands with a wooden clack. This adds how it rolls, and how it sounds as it comes down
# on its wheels; lib/interact/wheels.gd turns the wheels and leaves their track outdoors. While it sits on its four
# wheels on something, it runs freely along its length, slowing gently, but hardly slides sideways,
# because wheels grip across their way. So set it down moving, or drop it on its wheels as you walk, and
# it rolls on across the floor, rumbling, until it slows to a stop or knocks into something. Upside down
# or on its edge it is just a plank of wood and slides to a stop like one.
#
# How: on its wheels it has no friction of its own (lib/matter.gd's wood friction comes back off its
# wheels), and each physics step this takes away most of its sideways speed and a little of its speed
# along its length. It works only while the board moves: lying still, its body sleeps and so does this.
#
# In grass, sand, gravel and bare earth its small wheels sink in and stop it within a metre or two: tread().
#
# In a hand it can be struck against the ground, a wall, anything: _strikes(). The end or the flat of the deck slaps, the
# wheels clack, a lawn or a rug only thuds. Dragged along by a hand it scrapes.
#
# You can ride it (lib/interact/board_ride.gd). Then the ride sets its place, and this only makes its sound.
extends Node3D

const ROLL_DRAG := 0.35      # metres a second, each second: how quickly it slows rolling along its length
const GRIP := 14.0           # how quickly sideways sliding stops on its wheels, each second
const SNOW_DRAG := 2.6       # and how much more than ROLL_DRAG in the deepest snow
const TURN_DRAG := 5.0       # how quickly its wheels stop it spinning round where it stands, each second
const UPRIGHT := 0.85        # how near its top must face up to be on its wheels (the cosine of about 30 degrees)
const STILL := 0.03          # metres a second: slower than this on its wheels, it stops
const HOLDS := .15           # and sideways it stands from this on: soft wheels do not creep down across a slope,
const STEEP := .42           # if that is less steep than this (the sine of 25 degrees). Grass holds it on any
const RUMBLE := 0.15         # metres a second: rolling faster than this, its wheels rumble
const LOUD := 4.5            # and at this speed they are as loud as they get
const ON_TAIL := .6          # with only one axle on the ground, in a tail stop or a hop, they are so much softer
const LANDS := 0.3           # metres a second: its wheels meet the ground more slowly than this without a sound
const LANDED := 0.4          # seconds: the other axle and a small bounce are the same landing

const PAVED := Layers.PAVING # the paving where the town draws it (board_ride.gd, _pave)
const RUG := .035            # metres: what lies so little over a floor is a rug or a threshold, and wheels stand on it
const GRASS_DRAG := 5.5      # metres a second, each second, that grass takes from it with all four wheels in it
const SINK := .003           # metres its wheels press into the grass you see. More, and the lawn would cut them off in a straight line
const UNDER := .006          # so much lower than the solid land the town draws its lawns (roads.gd, GRASS_RISE)
const SINKS := .25           # metres a second: so quickly they go down into it, and up again onto a pavement
const NEAR := .022           # metres: the ground you see may be so far off the one that the physics has
const DIGS := .015           # square metres: the smaller, the more a wheel turns the board that comes into the grass before the others

const SLAP := .45            # metres a second: whatever touches slower than this only leans
const AGAIN := .11           # seconds: so soon after a slap the rest of the board coming down belongs to it
const CLEAR := .07           # and for so long nothing may have touched, or it is the same slap still
const TOUCHES := .004        # metres: nearer than this it touches
const LEAPS := .15           # seconds off the ground that still count as rolling
const SOON := .05            # seconds: if an end of the deck is there so soon after a wheel, it is the end that one hears
const TRIPS := .25           # metres a second up in one step: more than that is a kerb, a threshold, or nothing: _tripped()
const SCRAPES := .15         # metres a second along the ground
const SCRAPES_AFTER := .2    # seconds of that, or each slap would scrape too

const SWISH := .6            # metres a second: more slowly than this it goes into grass without a swish
const SHORT := .65           # seconds: for so long the first recording of the grass lasts it,
const LONGER := .95          # and the second
const BY_HAND := .5          # pushed to and fro by a hand it rolls so much softer than with your weight on it
const TILE := .04            # metres: the blades round a wheel are the same again after so much
const TUFT := .088           # and so far from the middle of them the lawn must go on: two squares, and a blade that leans out
const CORNERS: Array[Vector2] = [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]
const GROWS := .09           # seconds until they are up

# The PC's deck, as its drawing has it (tools/blender/pc_props/toys.py), metres from its middle:
const UNDERSIDE := -.0082    # all of the deck is over this, and the trucks are under it
const BENDS := Vector2(.254, .300)   # there its ends begin to bend up, and there they go on straight,
const BENT := .314           # radians, so steeply
const LENGTHS := [-.401, -.300, -.265, .265, .300, .401]   # where _plate() cuts it into slices
const WIDTHS := [-.101, -.080, -.044, .044, .080, .101]
const HAND := .036           # half the width of a hand: so far beside a wheel it finds room
const GripFit := preload("res://lib/grip_fit.gd")
const LAWN := Color("#6bad5bd9")   # the paint of the town's lawns and the mark that they are one (roads.gd, GRASS)

var app: Node
var prop: Node3D
var carried: Carried
var body: RigidBody3D
var rolled := 0.0            # metres it has rolled on its wheels since the room was built: for the room test
var _wood: PhysicsMaterial   # its own friction, off its wheels
var _wheels: PhysicsMaterial
var _in_hand: PhysicsMaterial   # a hand presses it on: it must not bounce, or it would rattle under it
var _rumble: AudioStreamPlayer3D
var _tar: AudioStreamPlayer3D   # the same on the asphalt of a street,
var _on_tar := 0.0           # 0 to 1, as the one sound goes over into the other
var _planks: AudioStreamPlayer3D   # and on a wooden floor
var _on_planks := 0.0
var _pile: AudioStreamPlayer3D   # and on carpet and rugs
var _on_pile := 0.0
var _on_hard := 1.0          # and down to 0 as its wheels go into the grass
var _grass: AudioStreamPlayer3D   # there this is heard, once
var _hushing: Tween
var ridden := false
var pace := 0.0              # metres a second, from the ride
var lifted := 0.0            # and how many of its axles are in the air, 0 to 2: in a tail stop, or in a hop over a kerb
var _fall := 0.0             # how fast it went down onto its wheels one step ago, metres a second,
var _fell := 0.0             # and two steps ago
var _landed := INF           # seconds since a landing was heard
var _rested := false         # it lay still one step ago

var paving: StaticBody3D     # set by the town, on_ground(): its paving, where it is drawn,
var grit: StaticBody3D       # its gravel and worn earth,
var lids: StaticBody3D       # the lids in the street,
var turf: StaticBody3D       # those of its lawns that it does not draw UNDER the land,
var lawn: RID                # and its land. What is not paved there is grass
var _firm := true            # the body stands on the paving itself, as on any other thing. Rolling it does not: _wade()
var soft := 0.0              # of the ground that tread() was last asked about: 1 is grass, sand, gravel or earth, 0 all else
var made := ""               # and what that is made of indoors: "wood", "carpet"...
var _blades := false         # the last soft ground it found was grass
var held := 0.0              # how much of the board is in something soft, 0 to 1. The ride tells it too
var _ray := PhysicsRayQueryParameters3D.new()
var _built := PhysicsRayQueryParameters3D.new()   # looks for what is built on the land, and goes through that itself
var _seen: RemoteTransform3D              # hangs what you see of it on the body: _wade() moves it a little
var _rims: Array[Vector3] = []            # the lowest point of each wheel, on the board,
var _off: Array[float] = []               # and how far over the body's you see it
var _settled := true                      # all of that as it should be: no wheel is on its way into the grass or out of it
var _hubs := []                           # the wheels as lib/interact/wheels.gd has them, in the same order,
var _hub_high := 0.0                      # and how high their hubs are on the board
var _in_grass: Array[bool] = [false, false, false, false]
var _tufts: Array[MeshInstance3D] = []    # a few blades for each of them,
var _squares: Array[Vector2] = [Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF]   # the square each wheel is in,
var _stand: Array[Vector2] = [Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF]     # the one its blades stand round: INF, there is no room for them,
var _grown: Array[float] = [0.0, 0.0, 0.0, 0.0]   # and how far they are up, 0 to 1
var _lay := 0.0                           # on its back or its side: so much higher you see it than the body is
var _axles: Array[float] = [0.0, 0.0]     # how soft it is under the front one and the back one
var _aloft := 0.0                         # seconds since it was on its wheels

var _was := Transform3D.IDENTITY      # where it was one step ago,
var _before := Transform3D.IDENTITY   # and two
var _past: Array[Transform3D] = [_was, _was, _was]   # and those two, and three
var _went := Vector3.INF              # how it rolled on from there. INF: it did not roll,
var _spun := Vector3.ZERO             # and turned
var _trips := 0            # so many steps running it was thrown up: _tripped()
var _free: Array[float] = [INF, INF]   # seconds since it last touched something flat, and something upright
var _hard := 0.0             # how hard the last slap was, metres a second
var _row := 0                # and from which of the two rows of recordings
var _slides := 0.0           # seconds its deck has been sliding along something,
var _slid := 0.0             # how fast, metres a second,
var _slid_at := Vector3.ZERO # and where
var _scrape: AudioStreamPlayer3D
var _hull := PackedVector3Array()   # the outermost points of the deck and its trucks
var _push := 0.0             # how fast a hand rolls it along on its wheels, metres a second,
var _pushed := 0.0           # for how many seconds no wheel has touched,
var _rolls_at := Vector3.ZERO   # and where one did


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	set_physics_process(false)
	carried = prop.get_meta("carried") if prop.has_meta("carried") else null
	if carried == null:
		push_error("skateboard %s: not a grabbable prop" % prop.name)
		return
	body = carried.body
	if Settings.pc_detail:
		_finish()
		_shape_ends.call_deferred()       # the PC's drawing of it comes in when the whole house is built
		body.max_contacts_reported = 16   # four wheels and an end, on the paving and on the land just under it
	_ray.exclude = [body.get_rid()]
	_built.exclude = [body.get_rid()]
	_built.collision_mask = Layers.HAND_WORLD
	for part: Node in body.get_children():
		if part is CollisionShape3D and part.has_meta("prop"):
			_rims.append(Vector3(part.position.x, carried.box.position.y, part.position.z))
			_off.append(0.0)
			for wheel in body.get_node("Wheels").wheels if body.has_node("Wheels") else []:
				if absf(wheel.rest.origin.x - part.position.x) < .05 and absf(wheel.rest.origin.z - part.position.z) < .05:
					_hubs.append(wheel)
					_hub_high = wheel.rest.origin.y
		elif part is RemoteTransform3D:
			_seen = part
	_begin_at(body.global_transform)
	_wood = body.physics_material_override
	_wheels = PhysicsMaterial.new()
	_wheels.friction = 0.0
	_wheels.bounce = _wood.bounce
	_in_hand = PhysicsMaterial.new()
	_in_hand.friction = _wood.friction
	_in_hand.bounce = 0.0
	carried.taken.connect(func(_hand):
		set_physics_process(true)
		Sounds.play("skateboard_lift", body.global_position, -16.0))
	carried.released.connect(func(_hand): set_physics_process(true))
	carried.hit.connect(func(_by, _at, _speed): set_physics_process(true))
	body.sleeping_state_changed.connect(func():
		if not body.sleeping:
			set_physics_process(true))
	body.body_shape_entered.disconnect(carried._sound_contact)
	body.body_shape_entered.connect(_sound_contact)
	_rumble = _rolling("skateboard_roll")
	_tar = _rolling("skateboard_roll_street")
	_planks = _rolling("skateboard_roll_wood")
	_pile = _rolling("skateboard_roll_carpet")
	_grass = AudioStreamPlayer3D.new()
	body.add_child(_grass)


func _begin_at(place: Transform3D) -> void:
	_was = place
	_before = place
	_past.fill(place)


func _rolling(sound: String) -> AudioStreamPlayer3D:
	var rolling := AudioStreamPlayer3D.new()
	rolling.stream = Sounds.looping(sound)
	body.add_child(rolling)
	return rolling


# On the PC build its paint gets a skin, and the top of its deck is grip tape. The drawing (skateboard in
# tools/blender/pc_props/toys.py) gives the tape the only paint here that has a picture: that of the speck of
# wall which the light model hides in its deck. The stripe is sprayed on the tape, in the paint of the old one.
func _finish() -> void:
	var board := carried.looks as MeshInstance3D
	var tape := ShaderMaterial.new()
	tape.shader = load("res://shaders/grip.gdshader")
	tape.set_shader_parameter("tint", Color.WHITE)   # set, so House._paint gives it the room's light
	for i in board.mesh.get_surface_count():
		var flat := board.mesh.surface_get_material(i) as BaseMaterial3D
		if flat == null:
			continue
		if flat.albedo_texture:
			board.set_surface_override_material(i, tape)
			continue
		var steel := flat.albedo_color.s < .12 and flat.albedo_color.v < .8   # the trucks are the only grey on it
		board.set_surface_override_material(i, _paint(Color(flat.albedo_color, .05) if steel else flat.albedo_color))
		if i == 4:   # the stripe, as the drawing counts them
			tape.set_shader_parameter("stripe", flat.albedo_color)
	_shade()


# Where a wheel stands it is dark round its foot. The lamps in a room make no shadow so small, and without one the wheels seem
# to float. It hangs on the board and reaches a centimetre down, so off the ground there is none.
func _shade() -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color(0, 0, 0, .85))
	fade.set_color(1, Color(0, 0, 0, 0))
	fade.add_point(.5, Color(0, 0, 0, .42))
	var spot := GradientTexture2D.new()
	spot.width = 64
	spot.height = 64
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(.5, .5)
	spot.fill_to = Vector2(1.0, .5)
	spot.gradient = fade
	for part: Node in body.get_children():
		if part is CollisionShape3D and part.has_meta("prop"):
			var shade := Decal.new()
			shade.texture_albedo = spot
			shade.size = Vector3(.098, .026, .104)
			shade.upper_fade = .6
			shade.lower_fade = .6
			shade.distance_fade_enabled = true
			shade.distance_fade_begin = 7.0
			shade.distance_fade_length = 2.0
			carried.looks.add_child(shade)
			shade.position = Vector3(part.position.x, carried.box.position.y, part.position.z)


func _paint(colour: Color) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/finish.gdshader")
	paint.set_shader_parameter("colour", colour)
	paint.set_shader_parameter("tint", Color.WHITE)   # set, so House._paint gives it the room's light
	return paint


# The light model's deck is flat, and its body was made from that. The PC's has both ends bent up: with the old body its
# ends would go into the floor, and a slap would stop short of it. So the flat part, the nose, the tail and each truck get a
# hull. The trucks apart, for else the flat part would be as thick as they reach down, and no finger could come under it.
func _shape_ends() -> void:
	var looks := carried.looks as MeshInstance3D
	var middle := carried.box.get_center().x
	var deck := PackedVector3Array()
	var parts: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for i in looks.mesh.get_surface_count():
		for at: Vector3 in looks.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			var along := at.x - middle
			if at.y < UNDERSIDE:
				parts[3 if along > 0.0 else 4].append(at)
				continue
			deck.append(at)
			if absf(along) < .30:
				parts[0].append(at)
			if absf(along) > .28:
				parts[1 if along > 0.0 else 2].append(at)
	for i in 5:
		if parts[i].size() < 8:   # still the light model
			return
	for i in 5:
		var hull := ConvexPolygonShape3D.new()
		hull.points = _few(parts[i])
		var part: CollisionShape3D = body.get_child(0) if i == 0 else CollisionShape3D.new()
		part.shape = hull
		if i:
			body.add_child(part)
		_hull.append_array(hull.points)
		if i < 3:
			part.set_meta("deck", true)
	body.set_meta("plate", _plate(deck, middle))


# The deck for a hand that closes round its edge (lib/grip_fit.gd): thin slices of it, so that a finger lies in its hollow and
# follows its bends, and the line of its edge.
func _plate(deck: PackedVector3Array, middle: float) -> GripFit.Plate:
	var plate := GripFit.Plate.new()
	var one := CollisionShape3D.new()
	one.shape = ConvexPolygonShape3D.new()
	for x in LENGTHS.size() - 1:
		for z in WIDTHS.size() - 1:
			var points := PackedVector3Array()
			for at in deck:
				if at.x - middle > LENGTHS[x] - .006 and at.x - middle < LENGTHS[x + 1] + .006 and at.z > WIDTHS[z] - .008 and at.z < WIDTHS[z + 1] + .008:
					points.append(at)
			if points.size() > 7:
				one.shape.points = _few(points)
				plate.parts.append(GripFit.Surface.new(AABB(), one))
	one.free()
	var wheels: Array[AABB] = []
	for part: Node in body.get_children():   # and the wheels and the trucks
		if part is CollisionShape3D and not part.has_meta("deck"):
			plate.parts.append(GripFit.Surface.new(AABB(), part))
			if part.has_meta("prop"):
				wheels.append(plate.parts[-1].bounds.grow(HAND))
	# The outermost points, seen from above, lie halfway up the round edge.
	var high := {}
	var flat := PackedVector2Array()
	for at in deck:
		flat.append(Vector2(at.x, at.z))
		high[flat[-1]] = at.y
	flat = Geometry2D.convex_hull(flat)   # closed: the last point is the first
	if not Geometry2D.is_polygon_clockwise(flat):   # so that _outward() in there points outward
		flat.reverse()
	for i in flat.size() - 1:
		var from := Vector3(flat[i].x, high[flat[i]], flat[i].y)
		var to := Vector3(flat[i + 1].x, high[flat[i + 1]], flat[i + 1].y)
		var steps := ceili(from.distance_to(to) / .008)
		for k in steps:
			var at := from.lerp(to, float(k) / steps)
			var bent := BENT * smoothstep(BENDS.x, BENDS.y, absf(at.x - middle)) * signf(at.x - middle)
			plate.edge.append(at)
			plate.ups.append(Vector3(-sin(bent), cos(bent), 0.0))
			plate.taken.append(int(wheels.any(func(w: AABB) -> bool: return w.has_point(at))))
	return plate


# The outermost of these points, some seventy ways: enough for a round end, and few enough for the physics.
func _few(points: PackedVector3Array) -> PackedVector3Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)
	points = mesh.create_convex_shape(true, false).points   # only the hull of the thousands: quick
	var found := PackedVector3Array()
	for k in 24:
		for up: float in [-1.0, 0.0, 1.0]:
			var way := Vector3(cos(TAU * k / 24.0), up, sin(TAU * k / 24.0))
			var best := points[0]
			for at in points:
				if at.dot(way) > best.dot(way):
					best = at
			if not found.has(best):
				found.append(best)
	return found


# Lying on its wheels on something, not in a hand.
func on_wheels() -> bool:
	return carried.holder == null and not body.freeze and body.global_basis.y.dot(Vector3.UP) > UPRIGHT \
			and not body.get_colliding_bodies().is_empty()


# Its length, flat along the floor: the way its wheels roll.
func _length_way() -> Vector3:
	var way := body.global_basis.x
	way.y = 0.0
	return way.normalized() if way.length() > 0.01 else Vector3.RIGHT


func _along_speed() -> float:
	return body.linear_velocity.dot(_length_way())


func ride(on: bool) -> void:
	ridden = on
	pace = 0.0
	_stand_on_paving(true)
	_begin_at(body.global_transform)
	_no_grass()
	if not on:   # wherever the ride had its wheels, there they stay
		_wade(0.0, 0.0)
	set_physics_process(true)


# ---------- what it stands on ----------

# The town tells it what ground it has.
func on_ground(the_paving: StaticBody3D, the_grit: StaticBody3D, the_lids: StaticBody3D, the_turf: StaticBody3D, the_land: RID) -> void:
	paving = the_paving
	grit = the_grit
	lids = the_lids
	turf = the_turf
	lawn = the_land
	_built.exclude = [body.get_rid(), lawn]
	body.collision_mask |= PAVED
	if Settings.pc_detail and app.get("landscape"):
		_sow(app.landscape.outdoors)


# The town's lawns are flat, their blades are painted. So a wheel that presses into one ends in a straight line. A few real
# blades stand round each wheel and hide it. They have the paint of the lawn itself, so they are as green, as brown or as wet.
# The same little square of them lies side by side, so they can stay where they grow while the wheel goes on: _part_grass().
func _sow(paint: Material) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var blades := []
	for i in 15:
		blades.append([Vector2(dice.randf(), dice.randf()) * TILE, dice.randf() * TAU, dice.randf_range(.009, .017), dice.randf_range(.002, .007), dice.randf_range(.92, 1.2)])
	var points := PackedVector3Array()
	var ups := PackedVector3Array()
	var tints := PackedColorArray()
	for x in range(-2, 2):
		for z in range(-2, 2):
			for blade: Array in blades:
				var root := Vector3(blade[0].x + x * TILE, -.001, blade[0].y + z * TILE)
				var side: Vector3 = Vector3(cos(blade[1]), 0, sin(blade[1])) * .0013
				var tip: Vector3 = root + Vector3.UP * blade[2] + side.cross(Vector3.UP).normalized() * blade[3]
				points.append_array([root - side, root + side, tip, root + side, root - side, tip])
				for k in 6:
					ups.append(Vector3.UP)
					var tone: float = blade[4] * (1.0 if k % 3 == 2 else .8)
					tints.append(Color(LAWN.r * tone, LAWN.g * tone, LAWN.b * tone, LAWN.a))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = ups
	arrays[Mesh.ARRAY_COLOR] = tints
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	for i in _rims.size():
		var tuft := MeshInstance3D.new()
		tuft.mesh = mesh
		tuft.material_override = paint
		tuft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tuft.top_level = true
		tuft.hide()
		app.add_child(tuft)   # not here: this hides with its room
		_tufts.append(tuft)


# The blades come to each wheel that stands in grass, in whole squares: none of them moves. They grow up in a moment, and
# only where all of them stand in the lawn. Under snow there are none.
func _part_grass() -> void:
	var bare := _in_grass.has(true) and snow_drag(body.global_position) < SNOW_DRAG * .2
	for i in _tufts.size():
		var tuft := _tufts[i]
		tuft.visible = _in_grass[i] and bare
		if not tuft.visible:
			_squares[i] = Vector2.INF
			_grown[i] = 0.0
			continue
		var at: Vector3 = body.global_transform * _seen.transform * (_rims[i] + Vector3.UP * (_hubs[i].rest.origin.y - _hub_high + SINK))
		var up := (body.global_basis * _seen.transform.basis.y).normalized()
		var square := Vector2(roundf(at.x / TILE), roundf(at.z / TILE))
		if square != _squares[i]:
			_squares[i] = square
			_stand[i] = _in_lawn(square, at, up)
		tuft.visible = _stand[i].is_finite()
		if not tuft.visible:
			_grown[i] = 0.0
			continue
		var x := _stand[i].x * TILE
		var z := _stand[i].y * TILE
		var high := _plane(x, z, at, up)
		_grown[i] = minf(_grown[i] + get_physics_process_delta_time() / GROWS, 1.0)
		tuft.global_transform = Transform3D(Basis(Vector3(1, -up.x / up.y, 0), Vector3.UP * _grown[i], Vector3(0, -up.z / up.y, 1)), Vector3(x, high, z))


# The square nearest to this one round which it is lawn at all four corners. INF: there is none near.
func _in_lawn(square: Vector2, at: Vector3, up: Vector3) -> Vector2:
	for k in 4:
		var out := Vector2.ZERO
		var lawns := 0
		for corner: Vector2 in CORNERS:
			var x := square.x * TILE + corner.x * TUFT
			var z := square.y * TILE + corner.y * TUFT
			if _is_lawn(Vector3(x, _plane(x, z, at, up), z)):
				lawns += 1
			else:
				out += corner
		if lawns == 4:
			return square
		if out == Vector2.ZERO:   # none of them, or two across
			break
		square -= out.sign()
	return Vector2.INF


# How high the ground is at x, z, if it goes on from `at` as steeply as it is under the board.
func _plane(x: float, z: float, at: Vector3, up: Vector3) -> float:
	return at.y - ((x - at.x) * up.x + (z - at.z) * up.z) / up.y


func _is_lawn(at: Vector3) -> bool:
	var was := soft   # tread() is asked for a wheel, and here it is none
	var were := _blades
	var floor_was := made
	soft = 0.0
	var met := _below(at)
	if met:
		tread(met)
	var lawns := soft > 0.0 and _blades
	soft = was
	_blades = were
	made = floor_was
	return lawns


# On: the body is where you see it, and the paving holds it up. Off: it rolls, _wade().
func _stand_on_paving(on: bool) -> void:
	if _firm == on:
		return
	_firm = on
	if on:
		body.global_transform *= _seen.transform
		_seen.transform = Transform3D.IDENTITY
		_off.fill(0.0)
	if paving == null:
		return
	for one: StaticBody3D in [paving, grit, lids, turf]:
		if on:
			body.remove_collision_exception_with(one)
		else:
			body.add_collision_exception_with(one)


# What a ray met under a wheel, as the wheel feels it: sets `soft`, and gives back how high the lowest point of the wheel
# comes to lie. In the house a rug or a threshold may lie over the floor that the ray met.
func tread(met: Dictionary) -> float:
	soft = 0.0
	made = ""
	var high: float = met.position.y
	if met.collider == paving or met.collider == lids:
		return high
	if met.collider == grit:
		soft = 1.0
		_blades = false
		return high
	if met.collider == turf and turf:
		soft = 1.0
		_blades = true
		return high - SINK
	if met.rid == lawn:
		_ray.from = met.position + Vector3.UP * .001   # a storm drain or a garden's patch may lie a little under the land
		_ray.to = met.position + Vector3.DOWN * UNDER * .9
		_ray.collision_mask = PAVED
		var patch := body.get_world_3d().direct_space_state.intersect_ray(_ray)
		if patch and (patch.collider == paving or patch.collider == lids):
			return patch.position.y
		_built_on(met)
		if made == "" or made == "grass":   # else it is the floor of a shop, which lies level with the land under it
			made = ""
			soft = 1.0
			_blades = true
			return (patch.position.y if patch and patch.collider == turf else high - UNDER) - SINK
	var over := _built_on(met)
	if over.is_empty():
		return high
	if made == "grass":
		soft = 1.0
		_blades = true
		return over.position.y - SINK
	return maxf(high, over.position.y)


# What a wheel stands on there that is built: a floor, a rug or a threshold. Sets `made`.
func _built_on(met: Dictionary) -> Dictionary:
	_built.from = met.position + Vector3.UP * RUG
	_built.to = met.position + Vector3.DOWN * .02
	var over := body.get_world_3d().direct_space_state.intersect_ray(_built)
	made = Matter.surface(over.collider, over.shape, over.position) if over else ""
	return over


# Its wheels are on carpet or a rug.
func on_pile() -> bool:
	return made == "carpet" or made == "cloth"


# An axle comes onto something soft, or off it: how soft it is there now, and in how many seconds the board will stand if
# that is grass. Coming there at speed it is heard, and after it nothing rolls. Grass has a recording with both axles in it.
func step_onto(axle: int, how_soft: float, speed: float, lasts: float) -> void:
	if how_soft > 0.0 and held == 0.0 and _blades and speed > SWISH and snow_drag(body.global_position) < SNOW_DRAG * .2:
		_swish(speed, lasts)
	if how_soft > .5 and _axles[axle] <= .5 and speed > .4 and not _grass.playing:
		Sounds.play("land_soft", body.global_position, linear_to_db(clampf(speed / LOUD, .1, 1.0)) - (3.0 if held == 0.0 else 9.0), randf_range(.92, 1.0))
	_axles[axle] = how_soft
	held = (_axles[0] + _axles[1]) * .5
	if ridden:
		for i in _rims.size():
			if (_rims[i].x > carried.box.get_center().x) == (axle == 0):
				_in_grass[i] = how_soft > 0.0 and _blades


# Each recording slows down by itself, so its loudness is set once, by the rule of the rolling. Which one: by how long it lasts.
func _swish(speed: float, lasts: float) -> void:
	var takes := Sounds.takes("skateboard_grass")
	if takes.is_empty():
		return
	if _hushing:
		_hushing.kill()
		_hushing = null
	var part := minf(speed / LOUD, 1.0)
	_grass.stream = Sounds.decoded(takes[mini(int(lasts > SHORT) + int(lasts > LONGER), takes.size() - 1)])
	_grass.volume_db = linear_to_db(sqrt(part))
	_grass.pitch_scale = lerpf(.95, 1.05, part)
	_grass.play()


# It stands, or is out of the grass, before the recording is over.
func _hush() -> void:
	if _grass and _grass.playing and _hushing == null:
		_hushing = create_tween()
		_hushing.tween_property(_grass, "volume_db", -60.0, .1)
		_hushing.tween_callback(_grass.stop)


# What is under a point near the ground, as the town draws it, or else as it is solid.
func _below(at: Vector3) -> Dictionary:
	_ray.from = at + Vector3.UP * .048
	_ray.to = at + Vector3.DOWN * .032
	_ray.collision_mask = PAVED
	var met := body.get_world_3d().direct_space_state.intersect_ray(_ray) if paving else {}
	if met.is_empty():
		_ray.collision_mask = Layers.WORLD
		met = body.get_world_3d().direct_space_state.intersect_ray(_ray)
	return met


# As it rolls, you see it a little higher or lower than the physics has it, and tipped as its wheels stand. The town's land
# lies up to 16 mm under the paving that is drawn on it. The body rolls on that land all the same, for it is smooth: at each
# joint and lid of the drawn paving it would trip. A rug lies over the floor. And in grass each wheel sinks in for itself, so
# the end that gets there first dips.
# Gives back how far to its left side the wheels are that stand in grass, in metres, all together: they pull the board round.
func _wade(speed: float, dt: float) -> float:
	var fresh := _firm
	_stand_on_paving(false)
	_lay = 0.0
	var middle := carried.box.get_center()
	middle.y = carried.box.position.y
	if fresh and paving:   # down onto the land with it, before it falls there
		_ray.from = body.global_transform * middle + Vector3.UP * .02
		_ray.to = _ray.from + Vector3.DOWN * (.02 + NEAR)
		_ray.collision_mask = Layers.WORLD
		var land := body.get_world_3d().direct_space_state.intersect_ray(_ray)
		if land:
			body.global_position.y += land.position.y - _ray.from.y + .02
	_settled = true
	var aside := 0.0
	var front := 0.0
	var back := 0.0
	var high := 0.0
	var along := Vector2.ZERO    # how much higher toward the nose: the sum over the wheels, and what to divide it by
	var across := Vector2.ZERO   # and toward its left side
	for i in _rims.size():
		var low := body.global_transform * _rims[i]
		var arm := _rims[i] - middle
		var gap := 0.0
		soft = 0.0
		var met := _below(low)
		if met:
			gap = tread(met) - low.y
			if absf(gap) > NEAR:   # in the air
				gap = 0.0
		if arm.x > 0.0:
			front += soft * .5
		else:
			back += soft * .5
		aside -= soft * arm.z
		_in_grass[i] = soft > 0.0 and _blades
		_off[i] = gap if fresh else move_toward(_off[i], gap, SINKS * dt)
		_settled = _settled and _off[i] == gap
		high += _off[i] / _rims.size()
		along += Vector2(_off[i] * arm.x, arm.x * arm.x)
		across += Vector2(_off[i] * arm.z, arm.z * arm.z)
	var x := Vector3(1.0, along.x / along.y, 0.0).normalized()
	var y := Vector3(0.0, across.x / across.y, 1.0).cross(x).normalized()
	var tipped := Basis(x, y, x.cross(y))
	_seen.transform = Transform3D(tipped, middle + Vector3.UP * high - tipped * middle)
	for i in _hubs.size():   # where the ground is twisted a board is not: then the trucks give, and each wheel stands for itself
		var arm := _rims[i] - middle
		_hubs[i].rest.origin.y = _hub_high + _off[i] - high - arm.x * along.x / along.y - arm.z * across.x / across.y
	_part_grass()
	step_onto(0, front, speed, speed / GRASS_DRAG)
	step_onto(1, back, speed, speed / GRASS_DRAG)
	return aside


# Where two triangles of the land meet, the physics now and then throws a wheel up that has nothing before it. Then that step
# is taken back, and it rolls on as if there were none.
func _tripped(dt: float) -> bool:
	var now := body.linear_velocity
	if not _went.is_finite() or now.y - _went.y < TRIPS or now.dot(_went) < _went.length_squared() * .2:
		return false
	var there := _before.translated(_went * dt)
	_ray.collision_mask = Layers.WORLD
	for rim in _rims:   # whatever stands up by a centimetre under the front of a wheel is a real thing
		var at := there * rim + _went.normalized() * .03
		_ray.from = at + Vector3.UP * .06
		_ray.to = at + Vector3.UP * .01
		if body.get_world_3d().direct_space_state.intersect_ray(_ray):
			return false
	body.global_transform = there
	body.linear_velocity = _went
	body.angular_velocity = _spun
	_was = there
	return true


# In a hand, in the air or on its back.
func _pull_out() -> void:
	_stand_on_paving(true)
	_axles.fill(0.0)
	held = 0.0
	_no_grass()


func _no_grass() -> void:
	for wheel in _hubs:
		wheel.rest.origin.y = _hub_high
	if _in_grass.has(true):
		_in_grass.fill(false)
		_part_grass()


# How far what you see there lies over a point that touches it, or 0 if there is nothing.
func _over(at: Vector3) -> float:
	var met := _below(at)
	var off := tread(met) - at.y if met else 0.0
	if absf(off) > NEAR:
		return 0.0
	return off + SINK if soft > 0.0 and _blades else off   # a deck lies on the blades, it is no wheel that cuts in


# Lying on its back or its side the body has the solid land under it, and a lawn is drawn lower. So you see it lower, with its
# lowest points at both ends in the blades. Gives back whether it is there. In a hand or in the air it comes back to the body.
func _lie(dt: float) -> bool:
	var gap := 0.0
	if carried.holder == null and paving and not _hull.is_empty() and not body.get_colliding_bodies().is_empty():
		var middle := carried.box.get_center().x
		var nose := Vector3(0, INF, 0)
		var tail := nose
		for spot in _hull:
			var at := body.global_transform * spot
			if spot.x > middle:
				nose = at if at.y < nose.y else nose
			else:
				tail = at if at.y < tail.y else tail
		gap = (_over(nose) + _over(tail)) * .5
	soft = 0.0
	_lay = move_toward(_lay, gap, SINKS * dt)
	_seen.transform = Transform3D(Basis.IDENTITY, body.global_basis.inverse() * Vector3.UP * _lay)
	return absf(_lay - gap) < .0005


# One of the three landings, 0 the softest. The ride asks for them too.
func land(hard: int, loud: float, at: Vector3) -> AudioStreamPlayer3D:
	_landed = 0.0
	var takes := Sounds.takes("skateboard_land")
	if takes.is_empty():
		return null
	return Sounds.play_stream(Sounds.decoded(takes[clampi(hard, 0, takes.size() - 1)]), at, loud, randf_range(.96, 1.04), &"Master", 3.0)


# Dropped, or put down by a hand, it is heard as its wheels meet the ground: the harder, the louder. By then the physics
# has stopped it, in one step or in two, so what counts is how fast it was before, and in a hand no more than the hand.
func _meet_ground(dt: float) -> void:
	var fall := minf(-carried.moving().dot(body.global_basis.y), carried.landing_speed())
	var hard := maxf(_fall, _fell)
	_fell = _fall
	_fall = fall
	if hard < LANDS or fall > hard * .5 or _landed < (AGAIN if carried.holder else LANDED) or body.global_basis.y.y < UPRIGHT:
		return
	var at := _stands_at()
	if not at.is_finite():   # stopped by the hand, or by a wall at its side
		return
	var loud := linear_to_db(clampf(hard / 4.0, .1, 1.0))   # as Carried has it for a knock
	var cue := _answer(at)
	var end := _end_comes(at, Vector3.UP, dt)
	if end > 0.0:
		_slap(false, maxf(hard, end), at, cue)
		return
	if Matter.cushioned(cue):   # grass or a rug: no wheel clacks on that
		_landed = 0.0
		Sounds.play(cue, at, loud)
	else:
		land(int(hard), loud, at)
	_hard = hard
	if carried.holder:
		_feel(hard, Matter.cushioned(cue))


# Where something is under it, or INF. A wall that it touches with its side is not. The physics tells of the ground up to 2 cm
# early, so a hand that stops it within that is heard too: a true landing is told of just as early.
func _stands_at() -> Vector3:
	var now := PhysicsServer3D.body_get_direct_state(body.get_rid())
	for i in now.get_contact_count():
		if now.get_contact_local_normal(i).y > .7:
			return now.get_contact_collider_position(i)
	return Vector3.INF


# Against another loose thing, a door or a drawer it sounds as any plank does. All else is heard in _strikes().
func _sound_contact(rid: RID, other: Node, other_shape: int, shape: int) -> void:
	if Holdable.of(other):
		carried._sound_contact(rid, other, other_shape, shape)


# ---------- struck against something ----------

# The ground at a point, as one hears it: the cue of a lawn or a rug that takes the blow, or of metal, glass or china that
# rings. "" is stone or wood: then the board itself is heard. The land, the slab under the house, a floor and the paving lie
# close over each other, and the uppermost counts.
func _answer(at: Vector3) -> String:
	var space := body.get_world_3d().direct_space_state
	_ray.from = at + Vector3.UP * .05
	_ray.to = at + Vector3.DOWN * .05
	_ray.collision_mask = Layers.HAND_WORLD | PAVED
	var met := space.intersect_ray(_ray)
	if met.is_empty():
		_ray.collision_mask = Layers.WORLD
		met = space.intersect_ray(_ray)
	if met.is_empty() or met.collider == paving:
		return ""
	if met.collider == lids:
		return "knock_metal"
	if met.collider == grit or met.collider == turf or met.rid == lawn:
		return "land_soft"
	return _voice(met.collider, met.shape, met.position)


func _voice(other: Node, shape: int, at: Vector3) -> String:
	var cue := Matter.knock_on(other, shape, "wood", at)
	return cue if Matter.cushioned(cue) or cue in ["knock_metal", "knock_ceramic", "knock_plastic", "land_glass"] else ""


# Looks in each step at what it touches. When a part of it comes against something, and nothing did a moment ago, that is a
# slap: as hard as that part went into it. The physics tells of a contact up to 2 cm early, and one that a hand stops short
# of is no contact: so the gap is measured here.
func _strikes(dt: float) -> void:
	var here := body.global_transform
	var now := PhysicsServer3D.body_get_direct_state(body.get_rid())
	_free[0] += dt
	_free[1] += dt
	var flat := false
	var upright := false
	var slides := 0.0
	var rolls := -1.0
	var out := Vector3.ZERO
	var carries := Player.carried_speed()
	for i in now.get_contact_count():
		var shape := now.get_contact_local_shape(i)
		var wheel := _is_wheel(shape)
		var away := now.get_contact_local_normal(i)
		var at := now.get_contact_collider_position(i)
		var spot := _was.affine_inverse() * now.get_contact_local_position(i)
		var place := here * spot
		var gap := (place - at).dot(away)
		if gap > TOUCHES:
			continue
		var went := (place - _was * spot) / dt - carries
		if wheel and away.y > .7:
			if absf(went.dot(here.basis.z.cross(away))) > rolls:   # square to its axle
				rolls = absf(went.dot(here.basis.z.cross(away)))
				_rolls_at = at
			if here.basis.y.y > UPRIGHT:   # it stands on them: _meet_ground() has that
				continue
		if gap < -out.length():
			out = away * -gap
		var level := away.y > .5
		if _free[0 if level else 1] > CLEAR:
			var other := now.get_contact_collider_object(i) as Node
			var hard := maxf(-went.dot(away), carries.dot(away) - (_was * spot - _before * spot).dot(away) / dt)
			if hard > SLAP and other and Holdable.of(other) == null:
				var end := _end_comes(at, away, dt) if wheel else 0.0
				_slap(wheel and end == 0.0, maxf(hard, end), at, _answer(at) if level else _voice(other, now.get_contact_collider_shape(i), at))
		flat = flat or level
		upright = upright or not level
		if not wheel:
			var along := (went - away * went.dot(away)).length()
			if along > slides:
				slides = along
				_slid_at = at
	if flat:
		_free[0] = 0.0
	if upright:
		_free[1] = 0.0
	if carried.holder and out.length() > .002:   # a hand drives it into the ground a little, and the physics lets up to 2 cm of that be
		body.global_position += out
		here = body.global_transform
	_past[2] = _before
	_before = _was
	_was = here
	_past[1] = _before
	_past[0] = _was
	if slides > SCRAPES and carried.holder:
		_slid = slides
		_slides = minf(_slides + dt, SCRAPES_AFTER + .05)
	else:   # it chatters, so a step without a touch is no end of it
		_slides = maxf(_slides - dt, 0.0)
	_drag(_slid if _slides > SCRAPES_AFTER else 0.0, _slid_at)
	_pushed = 0.0 if rolls >= 0.0 else _pushed + dt
	if rolls >= 0.0:
		_push = rolls
		if rolls > RUMBLE and carried.holder:
			var met := _below(_rolls_at)
			if met:
				tread(met)
				if soft > 0.0:   # through grass or gravel no wheel is heard rolling
					_push = 0.0
			for hand: XRController3D in [carried.holder, carried.second_holder]:
				Haptics.rub(hand, _push, LOUD, .15)
	elif _pushed > CLEAR or not carried.holder:
		_push = 0.0


# Tipped so far that nose or tail is there with the wheels, or a moment before or after them: how fast it came, or 0. Coming down
# flat it does not count how fast the whole board is, only how it turns: then the ends stay where they are, up in the air.
func _end_comes(at: Vector3, away: Vector3, dt: float) -> float:
	if carried.holder == null:
		return 0.0
	var middle := carried.box.get_center().x
	var on := _was.affine_inverse() * at
	var now := body.global_transform
	var most := 0.0
	for i in _past.size():   # now, and .04 seconds back: by the time the wheels tell of it, the end may have been there
		var then := _past[i]
		var falls := (then * on - now * on).dot(away)
		for spot in _hull:
			if absf(spot.x - middle) < .3:
				continue
			var there := now * spot
			var comes := (then * spot - there).dot(away)
			if comes > SLAP * dt and comes > most * dt and (there - at).dot(away) < maxf(TOUCHES * 2.0, (comes - falls) * SOON / dt):
				most = comes / dt
		now = then
	return most


func _is_wheel(shape: int) -> bool:
	return body.shape_owner_get_owner(body.shape_find_owner(shape)).has_meta("prop")


# One slap, one sound: what else of the board comes down with it is not heard, nor is a tremble after it.
func _slap(wheel: bool, hard: float, at: Vector3, cue: String) -> void:
	if _landed < AGAIN or (_landed < AGAIN * 2.0 and hard < _hard * .6):
		return
	_landed = 0.0
	_hard = hard
	var loud := linear_to_db(sqrt(clampf(hard / 4.0, .05, 1.0)))
	_feel(hard, Matter.cushioned(cue))
	if cue:
		Sounds.play(cue, at, loud, randf_range(.95, 1.05))
	elif wheel:
		land(int(hard), loud, at)
	else:
		_row = 1 - _row   # the two rows in turn, so never the same recording twice running
		var takes := Sounds.takes("skateboard_slap_b" if _row else "skateboard_slap")
		if takes.is_empty():
			takes = Sounds.takes("skateboard_tail")
		if takes:   # the light one at 1 metre a second, the hardest from 4 on, and now and then the next to it
			var take := clampi(roundi(hard - 1.0 + randf_range(-.6, .6)), 0, takes.size() - 1)
			Sounds.play_stream(Sounds.decoded(takes[take]), at, loud + randf_range(-1.0, 1.0), randf_range(.95, 1.05), &"Master", 3.0)


# In each hand that holds it. After the physics step, so it comes after the plain knock that Carried gives every held thing.
func _feel(hard: float, dull: bool) -> void:
	var strength := lerpf(.25, 1.0, clampf(hard / 4.0, 0.0, 1.0))
	for hand: XRController3D in [carried.holder, carried.second_holder]:
		if hand == null:
			continue
		if dull:
			Haptics.pulse(hand, strength * .5, .047, 109.0)
		else:
			Haptics.thud(hand, strength)


# Pulled along by a hand with an end or its deck on the ground, it scrapes: one recording after another. Not on a lawn or a rug.
func _drag(speed: float, at: Vector3) -> void:
	if speed < SCRAPES or _answer(at):
		if is_instance_valid(_scrape):
			var fade := create_tween()
			fade.tween_property(_scrape, "volume_db", -60.0, .1)
			fade.tween_callback(_scrape.queue_free)
			_scrape = null
		return
	if not is_instance_valid(_scrape) or _scrape.get_playback_position() > _scrape.stream.get_length() - .1:
		_scrape = Sounds.play("skateboard_scrape", at, -60.0, randf_range(.96, 1.04))
	if _scrape:
		_scrape.global_position = at
		_scrape.volume_db = linear_to_db(clampf(speed / 3.0, .08, 1.0)) - 3.0
		for hand: XRController3D in [carried.holder, carried.second_holder]:
			Haptics.rub(hand, speed, 3.0, .22)


func _physics_process(dt: float) -> void:
	if body == null or carried.broken:
		set_physics_process(false)
		return
	_landed += dt
	if ridden:
		rolled += pace * dt
		_rumbling(pace, dt, lerpf(1.0, ON_TAIL, lifted))
		_part_grass()
		return
	_meet_ground(dt)
	_strikes(dt)
	var wheels := on_wheels()
	body.physics_material_override = _wheels if wheels else _in_hand if carried.holder else _wood
	_aloft = 0.0 if wheels else _aloft + dt
	if not wheels:
		_went = Vector3.INF
		var lies := true
		if _aloft > LEAPS or carried.holder:   # a small leap at the edge of a lawn is no way out of it
			_pull_out()
			_rumbling(_push, dt, BY_HAND)      # to and fro on its wheels in a hand it rolls as well
			_hush()
			lies = _lie(dt)
		if carried.holder == null and lies and (body.freeze or body.sleeping):
			set_physics_process(false)
		return
	var tripped := _tripped(dt)
	var length := _length_way()
	var across := Vector3.UP.cross(length).normalized()
	var v := body.linear_velocity
	var along := v.dot(length)
	var side := v.dot(across)
	side -= side * minf(GRIP * dt, 1.0)
	if absf(side) < HOLDS and (held > .5 or absf(body.global_basis.z.y) < STEEP):
		side = 0.0
	var aside := _wade(absf(along), dt)
	var drag := ROLL_DRAG + GRASS_DRAG * held + snow_drag(body.global_position)
	along = signf(along) * maxf(absf(along) - drag * dt, 0.0)
	var spin := body.angular_velocity
	spin.y -= spin.y * minf(TURN_DRAG * dt, 1.0)
	if absf(along) < STILL and absf(side) < STILL:
		along = 0.0
		side = 0.0
		if absf(spin.y) < .3:   # it has wheels without friction: on a slope it would creep round for ever
			spin.y = 0.0
	body.linear_velocity = length * along + across * side + Vector3.UP * v.y
	if held < 1.0 and absf(along) > .3:   # one side of it is in the grass, and the other rolls on
		spin.y += signf(along) * aside * GRASS_DRAG * .25 / DIGS * dt
	body.angular_velocity = spin
	_trips = _trips + 1 if tripped else 0
	_went = Vector3.INF if _trips > 2 else body.linear_velocity   # but never four steps running: it might be a wall after all
	_spun = spin
	rolled += absf(along) * dt
	_rumbling(absf(along), dt)
	var rests := _settled and along == 0.0 and side == 0.0 and absf(v.y) < STILL and body.angular_velocity.length() < 0.05
	if rests and _rested:
		# (not while it still drops or bounces: put to sleep on the step it lands, it would keep its fall. And only in the
		# second step of rest: one that is let go standing on its tail has not begun to fall in the first)
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		body.physics_material_override = _wood   # at rest it is wood again, so a wake this misses can't send it gliding
		body.sleeping = true   # come to rest: nothing more to do until something moves it
		_landed = INF          # and when it comes down again, that is another landing
		set_physics_process(false)
	_rested = rests and not body.sleeping


func snow_drag(at: Vector3) -> float:
	return SNOW_DRAG * app.house.wheel_marks.snow_at(at) if "house" in app and app.house else 0.0


# From nothing at RUMBLE up to LOUD it gets louder and higher. On a street it is the sound of asphalt, on a wooden floor that
# of planks, and on carpet a dull one. In grass nothing rolls, and whatever creeps through it is silent.
func _rumbling(speed: float, dt: float, part := 1.0) -> void:
	_on_hard = move_toward(_on_hard, 1.0 - held, dt / .06)
	if speed <= RUMBLE or held == 0.0:
		_hush()
	if speed <= RUMBLE or _on_hard == 0.0:
		_quiet()
		return
	var land: RefCounted = app.get("terrain")
	var at := body.global_position
	var tar := float(land != null and land.on_road(at.x, at.z))
	var planks := float(made == "wood" and tar == 0.0)
	var pile := float(on_pile() and tar == 0.0)
	var goes_on := _rumble.playing or _tar.playing or _planks.playing or _pile.playing
	_on_tar = move_toward(_on_tar, tar, dt / .2) if goes_on else tar   # from silence it begins with the right one
	_on_planks = move_toward(_on_planks, planks, dt / .2) if goes_on else planks
	_on_pile = move_toward(_on_pile, pile, dt / .2) if goes_on else pile
	var loud := loud_at(speed) * _on_hard * part
	_roll_on(_rumble, loud * sqrt(maxf(1.0 - _on_tar - _on_planks - _on_pile, 0.0)), .7 + minf(speed, LOUD) * .155)
	_roll_on(_tar, loud * sqrt(_on_tar), .7 + minf(speed, LOUD) * .1)
	_roll_on(_planks, loud * sqrt(_on_planks), .7 + minf(speed, LOUD) * .155)
	_roll_on(_pile, loud * sqrt(_on_pile), .7 + minf(speed, LOUD) * .1)


static func loud_at(speed: float) -> float:
	return sqrt(minf(speed / LOUD, 1.0)) * smoothstep(RUMBLE, .6, speed)


func _roll_on(rolling: AudioStreamPlayer3D, loud: float, pitch: float) -> void:
	if loud <= 0.0 or rolling.stream == null:
		rolling.stop()
		return
	rolling.volume_db = linear_to_db(loud)
	rolling.pitch_scale = pitch
	if not rolling.playing:
		rolling.play(randf() * rolling.stream.get_length())


func _quiet() -> void:
	for rolling: AudioStreamPlayer3D in [_rumble, _tar, _planks, _pile]:
		if rolling and rolling.playing:
			rolling.stop()


func tidy() -> void:
	ridden = false   # it lies in its room again: a ride on it ends
	_quiet()
	_hush()
	if _seen:
		_seen.transform = Transform3D.IDENTITY   # and lies there as its room was built
		_lay = 0.0
		_push = 0.0
		_pull_out()
	_drag(0.0, Vector3.ZERO)
	_begin_at(body.global_transform if body else Transform3D.IDENTITY)   # or it would have flown here
	_went = Vector3.INF
	if body:
		body.physics_material_override = _wood
	set_physics_process(false)
