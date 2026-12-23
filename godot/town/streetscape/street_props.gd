# Procedural geometry generators for all suburban streetscape props:
#   - Cast-iron & cedar slat park/sidewalk benches
#   - Fluted municipal fire hydrants
#   - Curbside rural mailboxes (static & hollow tactile) + corner blue postal drop-boxes
#   - Creosote timber utility poles, crossarms, insulators, transformers & catenary wires
#   - Boulevard gooseneck & heritage acorn street lamp posts with emissive night globes
#   - Slatted park litter receptacles & ribbed galvanized curbside trash cans
#   - Cantilevered barrel-vault suburban bus shelters with benches & route drums
#
# Local prop frame convention:
#   Origin (0, 0, 0) sits at ground level (`roads.floor`), +Y is up, +Z faces forward
#   toward the adjacent sidewalk and road center, and +X points right along the sidewalk.
# Trees, hedges and shrubs are in town/flora/flora.gd.
extends RefCounted

const MeshBuilder := preload("res://town/streetscape/mesh_builder.gd")
const Solids := preload("res://town/exteriors/solids.gd")

const MAILBOX_COLORS := [
	Color("#CFD6DD"),   # Galvanized brushed steel
	Color("#2E4A62"),   # Suburban slate navy
	Color("#35684D"),   # Hunter green
	Color("#EFECE2"),   # Classic cream enamel
	Color("#7A3E2E"),   # Barn red-brown
]

# The MADE tables say what each colour of a prop is painted on (docs/materials.md). All props of a block share
# one builder, so every prop sets its own table before it draws.
const MADE_BENCH := {
	Color("#2D343C"): "iron", Color("#20252B"): "iron", Color("#858E98"): "steel",
	Color("#BA6D36"): "timber", Color("#9C5229"): "timber",
}


# Builds a cast-iron park/sidewalk bench with wooden slats, facing +Z toward the sidewalk.
static func add_bench(mb: RefCounted, xf: Transform3D, wood_variant := 0) -> void:
	var variant := posmod(wood_variant, 2)
	_place(mb, xf, "bench %d" % variant, _draw_bench.bind(Color("#9C5229") if variant else Color("#BA6D36")))


static func _draw_bench(wood: Color) -> Solids:
	var prop := Solids.new()
	prop.made = MADE_BENCH
	var iron := Color("#2D343C")
	var iron_dark := Color("#20252B")
	var bolt := Color("#858E98")
	var flat := Vector2(1.0, 0.74)     # the bars of a frame are wider than they are thick
	# Three cast frames.
	for x: float in [-0.66, 0.0, 0.66]:
		prop.frame.origin.x = x
		prop.edge = 0.01
		for z: float in [0.19, -0.21]:
			prop.box(Vector3(0.0, -0.006, z), Vector3(0.075, 0.068, 0.10), iron_dark)
		prop.edge = 0.0
		# The rear leg goes on behind the slats as the post of the back.
		var post := PackedVector3Array([Vector3(0.0, 0.01, -0.222), Vector3(0.0, 0.16, -0.203), Vector3(0.0, 0.30, -0.194), Vector3(0.0, 0.43, -0.212),
				Vector3(0.0, 0.56, -0.2515), Vector3(0.0, 0.80, -0.31), Vector3(0.0, 0.862, -0.334)])
		var run := Solids.length(post)
		prop.sweep(post, [iron, Vector2(0.021, 0.0), Vector2(0.018, run - 0.01), Vector2(0.011, run), Vector2(0.0, run + 0.003)], 6, flat, Vector3.RIGHT)
		var leg := PackedVector3Array([Vector3(0.0, 0.01, 0.2), Vector3(0.0, 0.13, 0.18), Vector3(0.0, 0.27, 0.173), Vector3(0.0, 0.42, 0.186)])
		if x != 0.0:
			leg.append(Vector3(0.0, 0.54, 0.183))
		run = Solids.length(leg)
		prop.sweep(leg, [iron, Vector2(0.021, 0.0), Vector2(0.0165, run)], 6, flat, Vector3.RIGHT)
		prop.box(Vector3(0.0, 0.406, -0.005), Vector3(0.03, 0.036, 0.39), iron_dark)
		var arch := Solids.flow([Vector3(0.0, 0.148, -0.204), Vector3(0.0, 0.19, -0.01), Vector3(0.0, 0.148, 0.178)], 2)
		prop.sweep(arch, [iron_dark, Vector2(0.015, 0.0), Vector2(0.015, Solids.length(arch))], 6, flat, Vector3.RIGHT)
		if x != 0.0:
			# The arm comes out between two slats and rolls up into a scroll on top of the front leg.
			var arm := PackedVector3Array([Vector3(0.0, 0.6155, -0.265), Vector3(0.0, 0.6305, -0.2), Vector3(0.0, 0.636, -0.1)])
			for i in 17:
				var turn := 5.8 * i / 16.0 * (0.72 + 0.28 * i / 16.0)     # shorter steps where the bend is wide
				var r := 0.05 - 0.0058 * turn
				arm.append(Vector3(0.0, 0.572 + cos(turn) * r, 0.182 + sin(turn) * r))
			run = Solids.length(arm)
			prop.sweep(arm, [iron, Vector2(0.017, 0.0), Vector2(0.0205, Solids.length(arm.slice(0, 2))), Vector2(0.0135, run - 0.022),
					Vector2(0.0172, run - 0.011), Vector2(0.0144, run - 0.001), Vector2(0.0075, run + 0.0056), Vector2(0.0, run + 0.0075)], 8, flat, Vector3.RIGHT)
			prop.turn(Vector3(0.0, 0.4615, 0.1845), Vector3.UP, [iron, Vector2(0.032, 0.0), Vector2(0.0295, 0.0065), Vector2(0.012, 0.0105)], 12)
	prop.frame = Transform3D.IDENTITY
	# One rod ties the frames together.
	prop.strut(Vector3(-0.685, 0.183, -0.01), Vector3(0.685, 0.183, -0.01), 0.013, iron_dark, 10)
	for side: float in [-1.0, 1.0]:
		_bolt(prop, Vector3(side * 0.677, 0.183, -0.01), Vector3(side, 0.0, 0.0), 0.021, iron, 8)

	prop.edge = 0.008
	for at: Vector2 in [Vector2(0.441, -0.15), Vector2(0.437, -0.04), Vector2(0.441, 0.07), Vector2(0.445, 0.18)]:
		prop.box(Vector3(0.0, at.x, at.y), Vector3(1.54, 0.034, 0.092), wood.lightened(0.05))
		for x: float in [-0.66, 0.0, 0.66]:
			if x == 0.0 or at.y < 0.1:      # at the front the arm stands there
				_bolt(prop, Vector3(x, at.x + 0.0165, at.y), Vector3.UP, 0.0125, bolt)
	for at: Vector2 in [Vector2(0.565, -0.222), Vector2(0.680, -0.250), Vector2(0.795, -0.278)]:
		prop.frame = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-13.0)), Vector3(0.0, at.x, at.y))
		prop.box(Vector3.ZERO, Vector3(1.54, 0.088, 0.032), wood.lightened(0.05))
		for x: float in [-0.66, 0.0, 0.66]:
			_bolt(prop, Vector3(x, 0.0, 0.0155), Vector3.BACK, 0.0125, bolt)
	return prop


# The round head of a bolt, with fewer sides than _rivet(): for props that stand in every street.
static func _bolt(prop: Solids, at: Vector3, out: Vector3, r: float, tint: Color, sides := 8) -> void:
	prop.turn(at, out, [tint, Vector2(r, 0.0), Vector2(r * 0.74, r * 0.38), Vector2(0.0, r * 0.52)], sides)


# Rectangles with round corners, stacked from the back to the front: a plate, a pressed panel or, where it goes back
# down on the inside, a frame. A stop is (how far in, height, corner radius). A Color paints what follows.
static func _stack(prop: Solids, size: Vector2, stops: Array, steps := 3) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	for stop: Variant in stops:
		if stop is Color:
			tint = stop
			continue
		var reach: Vector2 = (size - Vector2.ONE * stop.x * 2.0).max(Vector2.ZERO)     # all the way in, it is a line
		var ring := PackedVector3Array()
		for p in Solids.plate(reach, minf(stop.z, minf(reach.x, reach.y) * 0.5), steps):
			ring.append(Vector3(p.x, p.y, stop.y))
		rings.append(ring)
		tints.append(tint)
	prop.skin(rings, tints)


# The pad keeps the grain of the walks.
const MADE_HYDRANT := {
	Color("#D83B2D"): "painted_metal", Color("#A9291E"): "painted_metal", Color("#F0C432"): "painted_metal",
	Color("#DCE2E8"): "chrome", Color("#8D959E"): "steel",
}


# Builds a municipal cast-iron fire hydrant with steamer & side hose nozzles.
static func add_hydrant(mb: RefCounted, xf: Transform3D, yellow_bonnet := false) -> void:
	_place(mb, xf, "hydrant yellow" if yellow_bonnet else "hydrant", _draw_hydrant.bind(Color("#F0C432") if yellow_bonnet else Color("#D83B2D")))


static func _draw_hydrant(bonnet: Color) -> Solids:
	var prop := Solids.new()
	prop.made = MADE_HYDRANT
	var red := Color("#D83B2D")
	var red_dark := Color("#A9291E")
	var cap := Color("#DCE2E8")
	var bolt := Color("#8D959E")
	# The concrete pad. Then the casting: a flange on the ground, the barrel, two plates bolted together, the bonnet.
	prop.turn(Vector3.ZERO, Vector3.UP, [Color("#A5A7BA"), Vector2(0.212, -0.05), Vector2(0.212, 0.009), Vector2(0.204, 0.019), Vector2(0.165, 0.02)], 24)
	prop.turn(Vector3.ZERO, Vector3.UP, [
		red_dark, Vector2(0.172, 0.015), Vector2(0.172, 0.047), Vector2(0.163, 0.058), Vector2(0.139, 0.06),
		red, Vector2(0.1255, 0.082), Vector2(0.1145, 0.5),
		red_dark, Vector2(0.1445, 0.526), Vector2(0.1445, 0.554),
		bonnet, Vector2(0.15, 0.554), Vector2(0.15, 0.576), Vector2(0.1455, 0.5815), Vector2(0.127, 0.584),
		Vector2(0.1228, 0.6084), Vector2(0.1118, 0.6373), Vector2(0.0933, 0.6626), Vector2(0.0684, 0.6825), Vector2(0.049, 0.6922),
	], 24)
	prop.turn(Vector3.ZERO, Vector3.UP, [bonnet, Vector2(0.056, 0.686), Vector2(0.056, 0.703), Vector2(0.049, 0.71), Vector2(0.02, 0.712)], 14)
	_five_sided(prop, Vector3(0.0, 0.708, 0.0), Vector3.UP, 0.037, 0.052, cap)
	for i in 6:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0)
		_bolt(prop, out * 0.151 + Vector3.UP * 0.057, Vector3.UP, 0.0165, bolt, 6)
		_bolt(prop, out.rotated(Vector3.UP, TAU / 12.0) * 0.1365 + Vector3.UP * 0.5805, Vector3.UP, 0.0105, bolt, 6)
	for i in 4:      # cast ribs, from the flange up to the lower plate
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 0.5) / 4.0)
		prop.strut(out * 0.128 + Vector3.UP * 0.055, out * 0.1163 + Vector3.UP * 0.52, 0.0105, red_dark, 6)
	# Two hose nozzles at the sides. Each cap has two lugs, a nut for the wrench and a chain to the next rib, so that it
	# does not get lost.
	for side: float in [-1.0, 1.0]:
		var out := Vector3(side, 0.0, 0.0)
		var at := Vector3(0.0, 0.43, 0.0)
		prop.turn(at, out, [red, Vector2(0.061, 0.096), Vector2(0.0515, 0.135),
				cap, Vector2(0.0575, 0.136), Vector2(0.0575, 0.156), Vector2(0.0543, 0.1635), Vector2(0.0475, 0.1668), Vector2(0.0, 0.1685)], 18)
		_five_sided(prop, at + out * 0.167, out, 0.021, 0.017, cap)
		for up: float in [-1.0, 1.0]:
			prop.turn(at + out * 0.1465 + Vector3.UP * up * 0.0535, Vector3.UP * up, [cap, Vector2(0.0125, 0.0), Vector2(0.0105, 0.013), Vector2(0.0, 0.0175)], 6)
		var hang := Solids.flow([Vector3(side * 0.1465, 0.362, 0.0), Vector3(side * 0.133, 0.336, 0.0484), Vector3(side * 0.1003, 0.345, 0.0842)], 2)
		for i in 4:
			var along := (hang[i + 1] - hang[i]).normalized()
			var lie := along.cross(Vector3.UP).normalized().rotated(along, PI * 0.5 * ((i + 1) % 2))
			prop.frame = Transform3D(Basis(along * 1.5, lie, along.cross(lie)), (hang[i] + hang[i + 1]) * 0.5)
			prop.hoop(Vector3.ZERO, Vector3.UP, 0.0125, 0.0038, bolt, 8, 3)
		prop.frame = Transform3D.IDENTITY
	# The big nozzle for the engine, toward the street.
	var low := Vector3(0.0, 0.34, 0.0)
	prop.turn(low, Vector3.BACK, [red, Vector2(0.085, 0.082), Vector2(0.0735, 0.142),
			cap, Vector2(0.0815, 0.1435), Vector2(0.0815, 0.169), Vector2(0.0778, 0.178), Vector2(0.069, 0.1822), Vector2(0.0, 0.184)], 20)
	_five_sided(prop, low + Vector3.BACK * 0.1825, Vector3.BACK, 0.027, 0.02, cap)
	for i in 3:
		var out := Vector3.DOWN.rotated(Vector3.BACK, TAU * i / 3.0)
		prop.turn(low + Vector3.BACK * 0.157 + out * 0.077, out, [cap, Vector2(0.014, 0.0), Vector2(0.0115, 0.014), Vector2(0.0, 0.019)], 6)
	return prop


# The nut of a hydrant has five flat sides, so that only the right wrench turns it.
static func _five_sided(prop: Solids, at: Vector3, out: Vector3, r: float, height: float, tint: Color) -> void:
	var pose := Basis(Quaternion(Vector3.BACK, out))
	var rings: Array[PackedVector3Array] = []
	for stop: Vector2 in [Vector2(r, 0.0), Vector2(r * 0.93, height * 0.84), Vector2(r * 0.76, height), Vector2(0.0, height)]:
		var ring := PackedVector3Array()
		for i in 5:
			var corner := at + pose * Vector3(cos(TAU * i / 5.0) * stop.x, sin(TAU * i / 5.0) * stop.x, stop.y)
			ring.append_array([corner, corner])     # twice, so that it stays sharp
		rings.append(ring)
	prop.skin(rings, PackedColorArray([tint, tint, tint, tint]))


# Props drawn once with Solids, by name. Every street gets copies.
static var _drawn := {}


# Draw a prop the first time it is needed and copy it into a block.
static func _place(mb: RefCounted, xf: Transform3D, name: String, draw: Callable, surf := MeshBuilder.SURF_OPAQUE) -> void:
	if not _drawn.has(name):
		var fresh: Solids = draw.call()
		if surf == MeshBuilder.SURF_OPAQUE:      # the undersides are darker, as on everything else in the street
			for i in fresh._colors.size():
				fresh._colors[i] = MeshBuilder.shade(fresh._colors[i], fresh._normals[i])
		_drawn[name] = fresh
	var block := Solids.Batch.new()              # packed arrays are shared: what this one gets, the block gets
	block._points = mb._verts[surf]
	block._normals = mb._norms[surf]
	block._colors = mb._cols[surf]
	block._indices = mb._idx[surf]
	block._own = mb._own[surf]
	_drawn[name].stamp(block, xf)


# The round head of a rivet, a nail or a bolt.
static func _rivet(prop: Solids, at: Vector3, out: Vector3, r: float, tint: Color) -> void:
	prop.turn(at, out, [tint, Vector2(r, 0), Vector2(r * .76, r * .52), Vector2(0, r * .8)], 10)


# A strip of sheet metal along a path. Its edges are thinner than its middle and its ends are round.
static func _strip(prop: Solids, path: PackedVector3Array, across: Vector3, wide: float, thick: float, tint: Color, sides := 8) -> void:
	var run := Solids.length(path)
	var nib := wide * .24
	prop.sweep(path, [tint, Vector2.ZERO, Vector2(.62, 0), Vector2(.90, nib * .4), Vector2(1, nib),
			Vector2(1, run - nib), Vector2(.90, run - nib * .4), Vector2(.62, run), Vector2(0, run)], sides, Vector2(wide, thick) * .5, across)


# The first five are MAILBOX_COLORS: one box is bare zinc, the others are painted.
const MADE_MAILBOX := {
	Color("#CFD6DD"): "galvanised", Color("#2E4A62"): "painted_metal", Color("#35684D"): "painted_metal",
	Color("#EFECE2"): "painted_metal", Color("#7A3E2E"): "painted_metal",
	Color("#5D4129"): "timber", Color("#745337"): "timber", Color("#2B3038"): "galvanised",
	Color("#8A929A"): "steel", Color("#E23B2B"): "painted_metal", Color("#D9B44A"): "brass",
	Color("#F6F2E4"): "paper", Color("#3F8FD9"): "paper",
}


# Builds a static merged curbside rural mailbox (post, brace, arched tunnel box, door & red flag).
static func add_rural_mailbox_static(
	mb: RefCounted, xf: Transform3D,
	box_color: Color, flag_up: bool
) -> void:
	add_rural_mailbox_body(mb, xf, box_color, false)
	# Static closed door at front (+Z = +0.24).
	var door_xf := xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.01, 0.24))
	append_mailbox_door_geometry(mb, door_xf, box_color)
	# Static red signal flag at side (+X = +0.118, Y = 1.11, Z = +0.12).
	var flag_rot := Basis(Vector3.RIGHT, -PI * 0.5 if flag_up else 0.0)
	var flag_xf := xf * Transform3D(flag_rot, Vector3(0.118, 1.11, 0.12))
	append_mailbox_flag_geometry(mb, flag_xf)


# The timber post with its board and brace, and the tunnel of bent sheet. When `hollow_interior` is true (for the
# mailboxes that a hand can open), the sheet goes on inside, where a letter lies.
static func add_rural_mailbox_body(
	mb: RefCounted, xf: Transform3D,
	box_color: Color, hollow_interior: bool
) -> void:
	_place(mb, xf, "mailbox %s %s" % [box_color.to_html(), hollow_interior], _draw_mailbox.bind(box_color, hollow_interior))


# Appends arched mailbox door geometry around door hinge origin (0, 0, 0) = mailbox local (0, 1.01, +0.24).
static func append_mailbox_door_geometry(mb: RefCounted, door_xf: Transform3D, box_color: Color) -> void:
	_place(mb, door_xf, "mailbox door " + box_color.to_html(), _draw_mailbox_door.bind(box_color))


# Appends red signal flag geometry around pivot origin (0, 0, 0) = mailbox local (+0.118, 1.11, +0.12).
# Rest angle (0 deg) points forward along +Z; rotating -90 deg around +X raises flag upright (+Y).
static func append_mailbox_flag_geometry(mb: RefCounted, flag_xf: Transform3D) -> void:
	_place(mb, flag_xf, "mailbox flag", _draw_mailbox_flag)


# The end of the tunnel and its door: a half circle on straight sides, with small round corners below.
static func _arch(half: float, foot: float, spring: float) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for j in 4:
		outline.push_back(Vector2(half - .016, foot + .016) + Vector2.from_angle(PI * (j / 6.0 - .5)) * .016)
	for j in 17:
		outline.push_back(Vector2(0, spring) + Vector2.from_angle(PI * j / 16.0) * half)
	for j in 4:
		outline.push_back(Vector2(.016 - half, foot + .016) + Vector2.from_angle(PI * (j / 6.0 + 1.0)) * .016)
	return outline


# Press sheet metal into that shape. Each layer is (in from the edge, forward), in millimetres, from back to front.
static func _press(prop: Solids, half: float, foot: float, spring: float, layers: Array) -> void:
	for i in layers.size():
		if layers[i] is Vector2:
			layers[i] = Vector2(layers[i].x / half, layers[i].y) * .001
	prop.raise(_arch(half, foot, spring), Vector2(foot + half, spring), layers)


static func _draw_mailbox(box_color: Color, hollow: bool) -> Solids:
	var post := Color("#5D4129")
	var board := Color("#745337")
	var steel := Color("#8A929A")
	var trim := box_color.darkened(.18)
	var inside := Color("#2B3038")
	var prop := Solids.new()
	prop.made = MADE_MAILBOX

	# A square cedar post, a board across it, and a brace whose ends are let into both.
	prop.edge = .009
	prop.box(Vector3(0, .455, -.06), Vector3(.10, 1.01, .10), post)
	prop.box(Vector3(0, .98, 0), Vector3(.18, .04, .44), board)
	prop.frame = Transform3D(Basis(Vector3.RIGHT, .5466), Vector3(0, .8175, .0635))
	prop.box(Vector3.ZERO, Vector3(.052, .383, .052), board)
	for y: float in [-.12, .11]:
		_rivet(prop, Vector3(0, y, .025), Vector3.BACK, .011, steel)
	prop.frame = Transform3D.IDENTITY

	# The tunnel: an end plate in a rolled rim, two beads that keep the sheet stiff, and the rim behind the door.
	var layers := [trim, Vector2(110, -233), Vector2(14, -233), box_color, Vector2(6.6, -237.8), Vector2(2.7, -240.8),
			Vector2(-2.3, -240.1), Vector2(-5.3, -236.2), Vector2(-4.6, -231.3), Vector2(0, -228),
			Vector2(0, -158), Vector2(-3.6, -148), Vector2(0, -138), Vector2(0, 100), Vector2(-3.6, 110), Vector2(0, 120),
			Vector2(0, 226.5), Vector2(-4.6, 229.8), Vector2(-5.3, 234.7), Vector2(-2.3, 238.6), Vector2(2.7, 239.3)]
	if hollow:
		layers.append_array([Vector2(8, 237), Vector2(12, 232), inside, Vector2(12, 231), Vector2(12, -224), Vector2(110, -224)])
	else:
		layers.append_array([inside, Vector2(8, 236), Vector2(110, 236)])
	_press(prop, .11, 1.0, 1.14, layers)

	# The spring catch on top holds the door shut.
	_strip(prop, PackedVector3Array([Vector3(0, 1.252, .150), Vector3(0, 1.253, .200), Vector3(0, 1.2585, .222), Vector3(0, 1.2595, .242),
			Vector3(0, 1.2545, .255), Vector3(0, 1.257, .262), Vector3(0, 1.264, .266)]), Vector3.RIGHT, .036, .0044, steel)
	_rivet(prop, Vector3(0, 1.2535, .178), Vector3.UP, .008, steel)

	if hollow:
		var paper := Color("#F6F2E4")
		prop.edge = .002
		prop.frame = Transform3D(Basis(Vector3.UP, .14), Vector3(0, 1.0125, .03))
		prop.box(Vector3(0, .0055, 0), Vector3(.125, .011, .21), paper)
		prop.edge = 0.0
		prop.box(Vector3(.038, .0114, .072), Vector3(.026, .0012, .030), Color("#3F8FD9"))
		for z: float in [-.012, .004, .020]:
			prop.box(Vector3(-.012, .0112, z), Vector3(.054, .0008, .005), paper.darkened(.45))
	return prop


static func _draw_mailbox_door(box_color: Color) -> Solids:
	var steel := Color("#8A929A")
	var face := box_color.lightened(.04)
	var prop := Solids.new()
	prop.made = MADE_MAILBOX
	# A shallow pan with a rolled rim and a pressed panel.
	_press(prop, .106, .011, .13, [box_color.darkened(.22), Vector2(106, 3), Vector2(9, 3), Vector2(4, 0), Vector2(-1, -.3),
			face, Vector2(-5, 3), Vector2(-6.6, 6.2), Vector2(-5.6, 9.6), Vector2(-1.5, 12), Vector2(4, 12), Vector2(9.5, 7.5),
			box_color.darkened(.04), Vector2(18, 7.5), Vector2(22, 11.5), face, Vector2(106, 11.5)])
	# The tab to pull is curled over, so that no edge cuts a finger.
	var curl := PackedVector3Array([Vector3(0, .172, .0125)])
	for j in 7:
		curl.push_back(Vector3(0, .198, .0225) + Vector3(0, 0, -.0098).rotated(Vector3.RIGHT, j * .66))
	_strip(prop, curl, Vector3.RIGHT, .048, .0048, steel)
	# It turns on a pin through three knuckles.
	prop.turn(Vector3(-.088, 0, .001), Vector3.RIGHT, [steel, Vector2.ZERO, Vector2(.0055, .001), Vector2(.0078, .003), Vector2(.0078, .057),
			Vector2(.0052, .059), Vector2(.0078, .061), Vector2(.0078, .115), Vector2(.0052, .117), Vector2(.0078, .119),
			Vector2(.0078, .173), Vector2(.0055, .175), Vector2(0, .176)], 8)
	return prop


static func _draw_mailbox_flag() -> Solids:
	var red := Color("#E23B2B")
	var brass := Color("#D9B44A")
	var prop := Solids.new()
	prop.made = MADE_MAILBOX
	# One piece of sheet: a round end on the rivet, an arm and a wide blade. Here x runs back and y up.
	var outline := PackedVector2Array()
	for turn: Array in [[Vector2(-.162, 0), .010, 180.0, 90.0, 2], [Vector2(0, 0), .0135, 270.0, 180.0, 6],
			[Vector2(-.095, .018), .008, 270.0, -90.0, 2], [Vector2(-.113, .046), .010, 0.0, 90.0, 2],
			[Vector2(-.162, .046), .010, 90.0, 90.0, 2]]:
		for j in turn[4] + 1:
			outline.push_back(turn[0] + Vector2.from_angle(deg_to_rad(turn[2] + turn[3] * j / turn[4])) * turn[1])
	prop.frame = Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3.ZERO)
	_cut(prop, outline, Vector2(-.138, 0), .002, .012, .0025, red)
	prop.frame = Transform3D.IDENTITY
	prop.turn(Vector3(-.0075, 0, 0), Vector3.RIGHT, [brass, Vector2(.011, 0), Vector2(.011, .010)], 10)
	_rivet(prop, Vector3(.0115, 0, 0), Vector3.RIGHT, .0105, brass)
	return prop


# A flat piece of sheet with cut back edges. All of its outline can be seen from `heart`.
static func _cut(prop: Solids, outline: PackedVector2Array, heart: Vector2, back: float, front: float, soft: float,
		tint: Color) -> void:
	var rings: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(),
			PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var tints := PackedColorArray()
	var n := outline.size()
	for i in n:
		var p := outline[i]
		var before := (p - outline[i - 1]).normalized()
		var after := (outline[(i + 1) % n] - p).normalized()
		var way := (before + after).normalized()
		var inner := p + Vector2(-way.y, way.x) * soft / maxf(way.dot(before), .5)
		rings[0].push_back(Vector3(heart.x, heart.y, back))
		rings[1].push_back(Vector3(inner.x, inner.y, back))
		rings[2].push_back(Vector3(p.x, p.y, back + soft * 1.4))
		rings[3].push_back(Vector3(p.x, p.y, front - soft * 1.4))
		rings[4].push_back(Vector3(inner.x, inner.y, front))
		rings[5].push_back(Vector3(heart.x, heart.y, front))
	for ring in rings:
		tints.push_back(tint)
	prop.skin(rings, tints)


const MADE_DROPBOX := {
	Color("#2B5B9E"): "painted_metal", Color("#1E4276"): "painted_metal", Color("#396EB8"): "painted_metal",
	Color("#356BB3"): "painted_metal", Color("#F4F1E6"): "painted_metal", Color("#D83B2D"): "painted_metal",
	Color("#19202B"): "painted_metal", Color("#7D8690"): "galvanised", Color("#D5DCE2"): "chrome",
}


# Builds a classic US blue municipal corner mail drop-box (0.52 x 0.48 x 1.18 m).
static func add_postal_dropbox(mb: RefCounted, xf: Transform3D, include_static_chute := true) -> void:
	_place(mb, xf, "dropbox", _draw_dropbox)
	if include_static_chute:
		append_dropbox_chute_geometry(mb, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.85, 0.255)))


# Appends pull-down letter chute hopper around hinge origin (0, 0, 0) = dropbox local (0.0, 0.85, +0.255).
static func append_dropbox_chute_geometry(mb: RefCounted, chute_xf: Transform3D) -> void:
	_place(mb, chute_xf, "chute", _draw_chute)


# The side of the letter box as a line round it, `cut` metres in from the edge: two round corners and an arched top.
# At x, counterclockwise from the foot of the back. INF gives the line up the middle, where the side closes.
static func _box_line(x: float, cut: float) -> PackedVector3Array:
	var closed := cut == INF
	if closed:
		cut = 0.0
	var r := maxf(0.035 - cut, 0.018)
	var line := PackedVector3Array()
	for i in 37:
		var p: Vector2
		if i < 6 or i > 30:
			var turn := (i - 5) * PI / 10.0 if i < 6 else PI + (i - 31) * PI / 10.0
			p = Vector2((0.24 - cut - r) * (1.0 if i < 6 else -1.0), 0.16 + cut + r) + Vector2.from_angle(turn) * r
		else:
			p = Vector2(0.0, 0.92) + Vector2.from_angle((i - 6) * PI / 24.0) * Vector2(0.24 - cut, 0.25 - cut)
		line.append(Vector3(x, clampf(p.y, 0.42, 0.92), 0.0) if closed else Vector3(x, p.y, -p.x))
	return line


static func _draw_dropbox() -> Solids:
	var prop := Solids.new()
	prop.made = MADE_DROPBOX
	var blue := Color("#2B5B9E")
	var blue_dark := Color("#1E4276")
	var blue_top := Color("#396EB8")
	var card := Color("#F4F1E6")
	var red := Color("#D83B2D")
	var throat := Color("#19202B")
	var chrome := Color("#D5DCE2")

	# One sheet goes up the front, over the top and down the back. A rolled bead joins it to the sides, which lie a
	# little deeper and have a pressed field.
	var edge := [Vector2(0.196, 0.0)]
	for i in 7:
		var turn := deg_to_rad(148.0 - 36.0 * i)
		edge.append(Vector2(0.2495 + 0.0105 * cos(turn), 0.0055 - 0.0105 * sin(turn)))
	edge.append(Vector2(edge[-1].x, INF))
	for stops: Array in [edge, [Vector2(0.2525, 0.043), Vector2(0.2556, 0.0495), Vector2(0.2572, 0.058), Vector2(0.2572, INF)]]:
		var tints := PackedColorArray()
		tints.resize(stops.size())
		tints.fill(blue)
		for side: float in [1.0, -1.0]:
			var rings: Array[PackedVector3Array] = []
			for at: Vector2 in stops:
				rings.append(_box_line(side * at.x, at.y))
			if side < 0.0:
				rings.reverse()
			prop.skin(rings, tints)
	# Between them the front has a real hole for the chute.
	var middle: Array[PackedVector3Array] = []
	for x: float in [-0.196, 0.196]:
		var whole := _box_line(x, 0.0)
		var ring := whole.slice(0, 27)
		for at: Vector2 in [Vector2(1.031, 0.215), Vector2(1.031, 0.099), Vector2(0.835, 0.099), Vector2(0.835, 0.24)]:
			ring.append_array([Vector3(x, at.x, at.y), Vector3(x, at.x, at.y)])
		ring.append_array(whole.slice(31))
		middle.append(ring)
	prop.skin(middle, PackedColorArray([blue, blue]))
	for i in prop._points.size():      # lighter toward the top
		if prop._points[i].y > 0.92 and absf(prop._points[i].x) < 0.241:
			prop._colors[i] = blue.lerp(blue_top, minf((prop._points[i].y - 0.92) / 0.16, 1.0))
	prop.frame.origin = Vector3(0.0, 0.933, 0.0)
	_stack(prop, Vector2(0.392, 0.194), [throat, Vector3(0.0, 0.235, 0.012), Vector3(0.0, 0.1, 0.012), Vector3(0.097, 0.1, 0.0)])
	_stack(prop, Vector2(0.428, 0.236), [blue, Vector3(0.0, 0.185, 0.026), Vector3(0.0, 0.2525, 0.026), Vector3(0.0065, 0.259, 0.0195),
			Vector3(0.02, 0.259, 0.014), Vector3(0.0265, 0.2535, 0.01), blue_dark, Vector3(0.0265, 0.17, 0.01)], 6)

	for stripe: Array in [[0.76, 0.032, red], [0.792, 0.022, card]]:
		prop.frame.origin.y = stripe[0]
		_stack(prop, Vector2(0.42, stripe[1]), [stripe[2], Vector3(0.0, 0.239, 0.006), Vector3(0.0, 0.2425, 0.006), Vector3(0.0015, 0.244, 0.0045),
				Vector3(stripe[1] * 0.5, 0.244, 0.0)], 2)
	# The door for the postman, with a dark gap round it, two hinges and a lock.
	prop.frame.origin.y = 0.47
	_stack(prop, Vector2(0.446, 0.54), [blue_dark, Vector3(0.0, 0.2404, 0.027), Vector3(0.02, 0.2404, 0.01)])
	_stack(prop, Vector2(0.438, 0.532), [blue, Vector3(0.0, 0.236, 0.023), Vector3(0.0, 0.2425, 0.023), Vector3(0.004, 0.2465, 0.019), Vector3(0.219, 0.2465, 0.0)])
	for y: float in [-0.19, 0.19]:
		prop.rod(Vector3(-0.2205, y - 0.034, 0.245), Vector3(-0.2205, y + 0.034, 0.245), 0.0068, blue_top, 10)
	prop.frame.origin = Vector3(0.166, 0.355, 0.246)
	prop.turn(Vector3.ZERO, Vector3.BACK, [chrome, Vector2(0.021, 0.0), Vector2(0.021, 0.003), Vector2(0.018, 0.006), Vector2(0.0, 0.0068)], 18)
	_stack(prop, Vector2(0.0055, 0.018), [throat, Vector3(0.0, 0.0071, 0.0026), Vector3(0.00275, 0.0071, 0.0)], 2)
	# The times of collection behind a slim frame: a heading and two columns, as plain bars.
	prop.frame.origin = Vector3(0.0, 0.62, 0.0)
	_stack(prop, Vector2(0.284, 0.224), [blue_top, Vector3(0.0, 0.2445, 0.016), Vector3(0.0, 0.25, 0.016), Vector3(0.0035, 0.253, 0.0125),
			Vector3(0.0095, 0.253, 0.0085), Vector3(0.012, 0.2505, 0.007)])
	_stack(prop, Vector2(0.264, 0.204), [card, Vector3(0.0, 0.2498, 0.006), Vector3(0.102, 0.2498, 0.0)], 1)
	var bars := [Rect2(-0.108, 0.052, 0.216, 0.034)]
	for i in 4:
		bars.append(Rect2(-0.108, 0.012 - 0.028 * i, 0.078, 0.011))
		bars.append(Rect2(-0.012, 0.012 - 0.028 * i, 0.12, 0.011))
	for bar: Rect2 in bars:
		prop.frame.origin = Vector3(bar.get_center().x, 0.62 + bar.get_center().y, 0.0)
		_stack(prop, bar.size, [blue, Vector3(0.0, 0.2503, 0.004), Vector3(bar.size.y * 0.5, 0.2503, 0.0)], 1)

	prop.frame = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.565, 0.0))
	_stack(prop, Vector2(0.4, 0.63), [blue, Vector3(0.0, 0.239, 0.024), Vector3(0.0065, 0.2424, 0.0175), Vector3(0.015, 0.2442, 0.01), Vector3(0.2, 0.2442, 0.0)])
	for x: float in [-0.21, 0.21]:
		for z: float in [-0.19, 0.19]:
			prop.frame = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(x, 0.0, z))     # z is up
			_stack(prop, Vector2.ONE * 0.084, [blue_dark, Vector3(0.0, -0.05, 0.018), Vector3(0.0, 0.012, 0.018), Vector3(0.007, 0.02, 0.012), Vector3(0.042, 0.02, 0.0)])
			_stack(prop, Vector2.ONE * 0.056, [blue_dark, Vector3(-0.007, 0.018, 0.016), Vector3(0.0, 0.034, 0.012), Vector3(0.0, 0.13, 0.012), Vector3(-0.009, 0.165, 0.016),
					Vector3(-0.009, 0.195, 0.016)])     # it goes on inside the box
	return prop


static func _draw_chute() -> Solids:
	var prop := Solids.new()
	prop.made = MADE_DROPBOX
	var blue := Color("#356BB3")
	var zinc := Color("#7D8690")
	var chrome := Color("#D5DCE2")
	prop.frame.origin.y = 0.0825
	_stack(prop, Vector2(0.36, 0.165), [blue, Vector3(0.0825, -0.018, 0.0), Vector3(0.006, -0.018, 0.012), Vector3(0.0, -0.012, 0.018), Vector3(0.0, 0.0105, 0.018),
			Vector3(0.0065, 0.018, 0.0125), Vector3(0.017, 0.018, 0.01), Vector3(0.0205, 0.0155, 0.008), Vector3(0.0825, 0.0155, 0.0)], 4)
	prop.frame.origin.y = 0.0
	prop.pipe(Solids.bend([Vector3(-0.072, 0.142, 0.01), Vector3(-0.072, 0.142, 0.045), Vector3(0.072, 0.142, 0.045), Vector3(0.072, 0.142, 0.01)], 0.018, 0.26), 0.0085, 0.0085, chrome, 12)
	for x: float in [-0.072, 0.072]:
		prop.turn(Vector3(x, 0.142, 0.0145), Vector3.BACK, [chrome, Vector2(0.0155, 0.0), Vector2(0.0155, 0.0035), Vector2(0.012, 0.006), Vector2(0.007, 0.0065)], 14)
	for x: float in [-0.12, 0.0, 0.12]:
		prop.rod(Vector3(x - 0.03, -0.001, 0.0), Vector3(x + 0.03, -0.001, 0.0), 0.0095, zinc, 10)
	# Behind the door hangs a tray of sheet metal: two cheeks, half an oval each, and a floor that follows their edge.
	prop.frame.basis = Basis(Vector3.UP, PI * 0.5)     # z runs to the right, x to the back
	var cheek := PackedVector2Array()
	var floor_line := PackedVector3Array()
	for i in 15:
		var out := Vector2.from_angle((i - 7) * PI / 14.0)
		cheek.append(Vector2(-0.0425, 0.081) + out * Vector2(0.085, 0.069))
		if i < 9:
			floor_line.append(Vector3(-0.0425 + out.x * 0.0815, 0.081 + out.y * 0.0655, 0.0))
	for x: float in [-0.166, 0.166]:
		prop.frame.origin = Vector3(x, 0.0, -0.0545)
		prop.raise(cheek, Vector2(0.05, 0.11), [zinc, Vector2(1.0, -0.003), Vector2(0.05, -0.003), Vector2(0.0, -0.0015), Vector2(0.0, 0.0015), Vector2(0.05, 0.003), Vector2(1.0, 0.003)])
	prop.frame.origin = Vector3(0.0, 0.0, -0.0545)
	var rings: Array[PackedVector3Array] = []
	for stop: Vector2 in [Vector2(-0.165, 0.0), Vector2(-0.164, 0.002), Vector2(0.164, 0.002), Vector2(0.165, 0.0)]:
		var ring := PackedVector3Array()
		for up: float in [-1.0, 1.0]:
			for k in floor_line.size():
				var i := k if up < 0.0 else floor_line.size() - 1 - k
				var way := floor_line[mini(i + 1, floor_line.size() - 1)] - floor_line[maxi(i - 1, 0)]
				ring.append(floor_line[i] + Vector3(-way.y, way.x, 0.0).normalized() * up * stop.y + Vector3(0.0, 0.0, stop.x))
		rings.append(ring)
	prop.skin(rings, PackedColorArray([zinc, zinc, zinc, zinc]))
	return prop


const MADE_POLE := {
	Color("#4A301D"): "timber", Color("#5F3F27"): "timber", Color("#4E331F"): "timber",
	Color("#838B94"): "galvanised", Color("#5B626B"): "galvanised",
	Color("#71B8C4"): "china", Color("#E8EEF0"): "china", Color("#23262D"): "rubber",
}


# Builds a tapered creosote timber utility pole with double crossarms, steel V-braces,
# porcelain insulators, and optional pole-top transformer. Returns the 5 world-space
# insulator wire tie points [upper_0, upper_1, upper_2, lower_0, lower_1].
static func add_utility_pole(mb: RefCounted, xf: Transform3D, has_transformer: bool) -> PackedVector3Array:
	_place(mb, xf, "pole", _draw_pole)
	if has_transformer:
		_place(mb, xf, "transformer", _draw_transformer)
	return xf * PackedVector3Array([Vector3(.112, 7.10, -.68), Vector3(.112, 7.10, -.06), Vector3(.112, 7.10, .68),
			Vector3(.116, 6.44, -.52), Vector3(.116, 6.44, .52)])


static func _draw_pole() -> Solids:
	var wood := Color("#5F3F27")
	var zinc := Color("#838B94")
	var zinc_dark := Color("#5B626B")
	var teal := Color("#71B8C4")
	var white := Color("#E8EEF0")
	var prop := Solids.new()
	prop.made = MADE_POLE
	prop.turn(Vector3.ZERO, Vector3.UP, [wood, Vector2(.1425, .32), Vector2(.122, 4.2), Vector2(.102, 7.28),
			Color("#4A301D"), Vector2(.088, 7.335), Vector2(.055, 7.37), Vector2(0, 7.38)], 28)

	# Long cracks, where the wood has dried: at eye level on each side.
	for crack: Array in [[.86, .62, 1.52], [.05, 1.86, 3.10], [2.55, .95, 2.35], [-1.75, 1.10, 2.05]]:
		_crack(prop, crack[0], crack[1], crack[2], wood.darkened(.62))

	# Sheet zinc keeps mowers and dogs off its foot: a rolled top, one seam and the nails in it.
	prop.turn(Vector3.ZERO, Vector3.UP, [zinc, Vector2(.1525, -.06), Vector2(.1475, .312), Vector2(.1512, .318),
			Vector2(.1520, .328), Vector2(.1500, .338), Vector2(.1410, .342)], 28)
	prop.frame = Transform3D(Basis(Vector3.UP, .55) * Basis(Vector3.RIGHT, -.0135), Vector3.ZERO)
	prop.edge = .002
	prop.box(Vector3(0, .125, .1515), Vector3(.034, .365, .006), zinc)
	prop.edge = 0.0
	for y: float in [.05, .13, .21, .29]:
		_bolt(prop, Vector3(0, y, .1540), Vector3.BACK, .0085, zinc_dark, 6)

	# The plate with its number, on two nails at eye level. The figures are only bars.
	prop.frame = Transform3D(Basis(Vector3.UP, .35), Vector3(0, 1.62, 0))
	_stack(prop, Vector2(.058, .098), [zinc, Vector3(0, .130, .010), Vector3(0, .1375, .010), Vector3(.0025, .1395, .0075), Vector3(.029, .1395, 0)], 2)
	for y: float in [-.0385, .0385]:
		_bolt(prop, Vector3(0, y, .1390), Vector3.BACK, .0055, zinc_dark, 6)
	for bar: Vector2 in [Vector2(.016, .034), Vector2(0, .034), Vector2(-.016, .022)]:
		prop.box(Vector3(0, bar.x, .1396), Vector3(bar.y, .0075, .002), zinc_dark)
	prop.frame = Transform3D.IDENTITY

	# Bent steel steps, out of reach from the ground.
	for i in 6:
		var y := 2.60 + i * .52
		var side := -1.0 if i % 2 == 0 else 1.0
		prop.pipe(Solids.bend([Vector3(side * .10, y, 0), Vector3(side * .205, y, 0), Vector3(side * .205, y + .038, 0)], .016, .8),
				.0095, .0095, zinc_dark, 5)

	# The crossarms run along local +-Z, across the wires. Each is let into the pole and bolted through it.
	for spec: Array in [[6.94, 1.62, .112], [6.30, 1.36, .116]]:
		var y: float = spec[0]
		var reach: float = spec[1] * .36
		var x: float = spec[2]
		prop.edge = .010
		prop.box(Vector3(x, y, 0), Vector3(.095, .11, spec[1]), Color("#4E331F"))
		prop.edge = 0.0
		prop.box(Vector3(x + .0495, y, 0), Vector3(.006, .062, .062), zinc)
		_nut(prop, Vector3(x + .0525, y, 0), Vector3.RIGHT, .018, zinc_dark)
		_nut(prop, Vector3(-.100, y, 0), Vector3.LEFT, .018, zinc_dark)
		# Two flat braces, from one bolt on the pole to the face of the arm.
		for side: float in [-1.0, 1.0]:
			_strip(prop, PackedVector3Array([Vector3(.106, y - .47, side * -.012), Vector3(.112, y - .42, side * .012),
					Vector3(x + .0515, y - .062, side * (reach - .02)), Vector3(x + .0515, y + .012, side * (reach + .028))]),
					Vector3(0, side * .55, -.83), .036, .007, zinc, 6)
			_nut(prop, Vector3(x + .0535, y - .015, side * (reach + .010)), Vector3.RIGHT, .013, zinc_dark)
		_nut(prop, Vector3(.110, y - .44, 0), Vector3.RIGHT, .018, zinc_dark)

	# Pin insulators. The wires are tied into their necks.
	for z: float in [-.68, -.06, .68]:
		_insulator(prop, Vector3(.112, 6.995, z), [teal, Vector2(.013, .016), Vector2(.046, .012), Vector2(.049, .024), Vector2(.032, .044),
				Vector2(.042, .058), Vector2(.025, .096), white, Vector2(.036, .117), Vector2(.034, .132), Vector2(0, .142)])
	for z: float in [-.52, .52]:
		_insulator(prop, Vector3(.116, 6.355, z), [white, Vector2(.013, .014), Vector2(.043, .010), Vector2(.045, .022), Vector2(.027, .050),
				Vector2(.026, .090), teal, Vector2(.035, .100), Vector2(.033, .113), Vector2(0, .122)])
	return prop


# A dry crack along the shaft: open in the middle, thin at both ends.
static func _crack(prop: Solids, angle: float, low: float, high: float, tint: Color) -> void:
	var p := PackedVector3Array()
	for at: Vector2 in [Vector2(0, 0), Vector2(.0065, .34), Vector2(.0035, .62), Vector2(-.0010, 1), Vector2(-.0050, .55), Vector2(-.0020, .28)]:
		var y := lerpf(low, high, at.y)
		p.push_back(Vector3(at.x, y, .1437 - (y - .32) * .00528).rotated(Vector3.UP, angle))
	prop.face(p[0], p[1], p[5], tint)
	prop.face(p[1], p[2], p[4], tint, p[5])
	prop.face(p[2], p[3], p[4], tint)


# A lead that hangs in one bow. Each end leaves along its own pull.
static func _lead(prop: Solids, a: Vector3, pull_a: Vector3, b: Vector3, pull_b: Vector3, r: float, tint: Color) -> void:
	var path := PackedVector3Array()
	for j in 13:
		path.push_back(a.bezier_interpolate(a + pull_a, b + pull_b, b, j / 12.0))
	prop.pipe(path, r, r, tint, 4)


# A nut, with the end of its bolt.
static func _nut(prop: Solids, at: Vector3, out: Vector3, r: float, tint: Color) -> void:
	prop.turn(at, out, [tint, Vector2(r, 0), Vector2(r, r * .8), Vector2(0, r * 1.2)], 6)


# A bell of china on a steel pin, which goes through the arm.
static func _insulator(prop: Solids, at: Vector3, bell: Array) -> void:
	var zinc := Color("#5B626B")
	prop.strut(at, at + Vector3.UP * .02, .0135, zinc, 6)
	prop.turn(at, Vector3.UP, bell, 8)
	_nut(prop, at + Vector3.DOWN * .11, Vector3.DOWN, .017, zinc)


static func _draw_transformer() -> Solids:
	var zinc := Color("#838B94")
	var zinc_dark := Color("#5B626B")
	var white := Color("#E8EEF0")
	var black := Color("#23262D")
	var prop := Solids.new()
	prop.made = MADE_POLE
	# A can of oil: a rolled foot, two pressed ribs, and a lid held by a clamping ring.
	var can := Vector3(0, 0, -.34)
	prop.turn(can, Vector3.UP, [zinc_dark, Vector2(0, 4.850), Vector2(.184, 4.850), Vector2(.205, 4.840),
			zinc, Vector2(.2125, 4.854), Vector2(.2125, 5.002), Vector2(.2205, 5.024), Vector2(.2125, 5.046),
			Vector2(.2125, 5.338), Vector2(.2205, 5.360), Vector2(.2125, 5.382), Vector2(.2125, 5.538),
			zinc_dark, Vector2(.224, 5.543), Vector2(.2285, 5.557), Vector2(.2285, 5.573), Vector2(.213, 5.588)], 24)
	prop.turn(can, Vector3.UP, [white, Vector2(.213, 5.585), Vector2(.200, 5.605), Vector2(.115, 5.633), Vector2(0, 5.643)], 24)
	for side: float in [-1.0, 1.0]:
		prop.pipe(Solids.bend([can + Vector3(side * .20, 5.44, -.05), can + Vector3(side * .258, 5.44, -.05), can + Vector3(side * .258, 5.505, -.05),
				can + Vector3(side * .20, 5.505, -.05)], .022, .8), .008, .008, zinc_dark, 5)

	# Bushings of china on the lid. A lead goes from one to the high wires and from the other to the low ones.
	for i in 2:
		var foot := can + Vector3(.08 - .16 * i, 5.628, 0)
		prop.turn(foot, Vector3.UP, [white, Vector2(.032, 0), Vector2(.031, .028), Vector2(.046, .040), Vector2(.027, .056),
				Vector2(.027, .080), Vector2(.040, .092), Vector2(.023, .107),
				zinc_dark, Vector2(.015, .150), Vector2(.015, .186), Vector2(0, .190)], 8)
		if i:
			_lead(prop, foot + Vector3.UP * .18, Vector3(-.12, .50, -.05), Vector3(.112, 7.10, -.68), Vector3(-.18, -.12, .04), .0075, black)
		else:
			_lead(prop, foot + Vector3.UP * .18, Vector3(.12, .30, -.05), Vector3(.116, 6.44, -.52), Vector3(.22, -.12, .04), .0075, black)

	# Two steel plates hang it on the pole, each with a band around the wood.
	for y: float in [4.98, 5.44]:
		var r := .122 - (y - 4.2) * .0065
		prop.edge = .004
		prop.box(Vector3(0, y, -.110), Vector3(.27, .06, .050), zinc_dark)
		prop.edge = 0.0
		prop.turn(Vector3(0, y, 0), Vector3.UP, [zinc, Vector2(r - .002, -.020), Vector2(r + .006, -.018), Vector2(r + .006, .018), Vector2(r - .002, .020)], 14)
		for side: float in [-1.0, 1.0]:
			_nut(prop, Vector3(side * .114, y, -.086), Vector3.BACK, .013, zinc_dark)

	# The service pipe climbs the pole in clips. Its hood looks down, so that no rain gets in.
	var way := Vector3(-.9285, 0, -.3714)
	var low := way * .171 + Vector3.DOWN * .06
	var high := way * .1325 + Vector3.UP * 5.31
	var mouth := way * .220 + Vector3.UP * 5.255
	prop.pipe(Solids.bend([low, high, mouth + Vector3.UP * .055, mouth], .04, .8), .0165, .0165, zinc_dark, 10)
	prop.turn(mouth, Vector3.DOWN, [zinc_dark, Vector2(.016, -.016), Vector2(.027, -.006), Vector2(.031, .036), black, Vector2(0, .030)], 8)
	for y: float in [.62, 2.1, 3.9]:
		prop.turn(low.lerp(high, (y + .06) / 5.37), high - low, [zinc, Vector2(.0165, -.013), Vector2(.0215, 0), Vector2(.0165, .013)], 10)
		for side: float in [-.24, .24]:          # an ear on each side, with its nail
			prop.frame = Transform3D(Basis(way.cross(Vector3.UP), Vector3.UP, -way).rotated(Vector3.UP, side), Vector3.ZERO)
			prop.box(Vector3(0, y, -.1455 + y * .0053), Vector3(.044, .026, .007), zinc)
			_nut(prop, Vector3(side * -.02, y, -.1485 + y * .0053), Vector3.FORWARD, .008, zinc_dark)
		prop.frame = Transform3D.IDENTITY
	# Two leads hang out of it and go on to the side of the can.
	for i in 2:
		var lug := can + Vector3(-.184, 5.30 + i * .11, .106)
		prop.turn(lug, Vector3(-.866, 0, .5), [white, Vector2(.021, 0), Vector2(.019, .018), Vector2(0, .024)], 6)
		_lead(prop, mouth + Vector3(0, -.02, .012 - .024 * i), Vector3(-.05, -.18, 0), lug + Vector3(-.018, 0, .010),
				Vector3(-.15 - .08 * i, -.22 - .05 * i, -.04), .0065, black)
	return prop


# Strings catenary-sagging overhead wires between matching insulator tie points of two poles.
static func add_wire_span(
	mb: RefCounted, ties_a: PackedVector3Array, ties_b: PackedVector3Array, sag_scale := 1.0
) -> void:
	mb.made = {}     # always overhead: a black line from below
	var wire_dark := Color("#23262D")
	var wire_mid := Color("#323640")
	var count := mini(ties_a.size(), ties_b.size())
	var segs := 12
	for w in count:
		var pa := ties_a[w]
		var pb := ties_b[w]
		var span := pa.distance_to(pb)
		if span < 1.0:
			continue
		var base_sag := clampf(span * 0.0155, 0.20, 0.58) * sag_scale * (1.12 if w >= 3 else 1.0)
		var pts := PackedVector3Array()
		var rads := PackedFloat32Array()
		var r_wire := 0.017 if w < 3 else 0.015
		for s in segs + 1:
			var t := float(s) / float(segs)
			var sag := 4.0 * t * (1.0 - t) * base_sag
			var p := pa.lerp(pb, t) - Vector3(0.0, sag, 0.0)
			pts.append(p)
			rads.append(r_wire)
		mb.add_tube(pts, rads, 5, wire_dark, wire_mid, true, false, false)


# The globes stay plain: they glow.
const MADE_LAMP := {
	Color("#2B4336"): "iron", Color("#1E3027"): "iron", Color("#323842"): "iron", Color("#23272F"): "iron",
	Color("#D9B44A"): "brass", Color("#F7F1DC"): "enamel",
}


# Builds either a gooseneck boulevard lamp post (style 0) or a heritage acorn park lamp (style 1),
# emitting its glowing glass globe into SURF_LANTERN for O(1) `set_night(on)` toggling!
static func add_lamp_post(mb: RefCounted, xf: Transform3D, style := 0) -> void:
	style = posmod(style, 2)
	_place(mb, xf, "lamp %d" % style, _draw_lamp.bind(style))
	_place(mb, xf, "globe %d" % style, _draw_globe.bind(style), MeshBuilder.SURF_LANTERN)


# Both lamps stand on the same casting: a moulded plinth, a hollowed drum and a brass ring under the column.
static func _draw_lamp(style: int) -> Solids:
	var iron := Color("#323842") if style else Color("#2B4336")
	var dark := Color("#23272F") if style else Color("#1E3027")
	var brass := Color("#D9B44A")
	var top := 2.96 if style else 3.84
	var prop := Solids.new()
	prop.made = MADE_LAMP
	prop.turn(Vector3.ZERO, Vector3.UP, [dark, Vector2(.184, -.05), Vector2(.184, .036), Vector2(.176, .046), iron, Vector2(.158, .049),
			Vector2(.166, .060), Vector2(.167, .076), Vector2(.158, .089), Vector2(.138, .096)], 30)
	_flutes(prop, Vector2(.1475, .092), Vector2(.112, .69), .017, iron)
	prop.turn(Vector3.ZERO, Vector3.UP, [brass, Vector2(.108, .682), Vector2(.121, .691), Vector2(.128, .708), Vector2(.128, .728),
			Vector2(.121, .745), Vector2(.097, .757)], 22)
	prop.turn(Vector3.ZERO, Vector3.UP, [iron, Vector2(.104, .748), Vector2(.101, .766), Vector2(.087, .789), Vector2(.0775, .818), Vector2(.074, .86),
			Vector2(.052, top)], 18)
	prop.turn(Vector3(0, top, 0), Vector3.UP, [brass, Vector2(.050, -.022), Vector2(.063, -.016), Vector2(.069, 0), Vector2(.063, .016), Vector2(.044, .024)], 12)
	if style:
		_lamp_acorn(prop, iron, dark, brass)
	else:
		_lamp_crook(prop, iron, brass)
	return prop


# A drum with eight round hollows, which run out at both ends.
static func _flutes(prop: Solids, low: Vector2, high: Vector2, depth: float, tint: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for stop: Vector2 in [Vector2(0, 0), Vector2(.09, 1), Vector2(.91, 1), Vector2(1, 0)]:
		var line := low.lerp(high, stop.x)
		var ring := PackedVector3Array()
		for i in 8:
			for p: Vector2 in [Vector2(-.15, 0), Vector2(.15, 0), Vector2(.25, .74), Vector2(.5, 1), Vector2(.75, .74)]:
				ring.push_back(Vector3(line.x - p.y * stop.y * depth, line.y, 0).rotated(Vector3.UP, (i + p.x) * TAU / 8.0))
		rings.push_back(ring)
		tints.push_back(tint)
	var first := prop._points.size()
	prop.skin(rings, tints, Vector3.UP)
	for i in range(first, prop._points.size()):
		prop._colors[i] = [tint.lightened(.12), tint.lightened(.12), tint.darkened(.18), tint, tint.darkened(.18)][(i - first) % 5]


# A shepherd's crook with a scroll in it, and an enamelled shade.
static func _lamp_crook(prop: Solids, iron: Color, brass: Color) -> void:
	var path := PackedVector3Array([Vector3(0, 3.85, 0)])
	for j in 13:
		path.push_back(Vector3(0, 4.265, .275) + Vector3(0, .275, 0).rotated(Vector3.RIGHT, PI * (j / 12.0 - .5)))
	prop.sweep(path, [iron, Vector2(.045, 0), Vector2(.031, Solids.length(path))], 9)
	var scroll := PackedVector3Array([Vector3(0, 4.06, .030)])
	for j in 26:
		var t := j / 25.0
		scroll.push_back(Vector3(0, 4.265, .162) + Vector3(0, 0, -lerpf(.128, .030, t)).rotated(Vector3.RIGHT, t * 7.6))
	prop.pipe(scroll, .0165, .011, iron, 4)
	prop.ball(scroll[-1], Vector3.ONE * .023, brass, 8, 5)
	var at := Vector3(0, 4.35, .55)
	prop.turn(at, Vector3.DOWN, [brass, Vector2(.030, 0), Vector2(.041, .004), Vector2(.046, .018), Vector2(.042, .032), Vector2(.050, .044), Vector2(.066, .066)], 12)
	prop.turn(at, Vector3.DOWN, [iron, Vector2(.055, .062), Vector2(.100, .080), Vector2(.146, .106), Vector2(.186, .139), Vector2(.2155, .173),
			Vector2(.2155, .182), Color("#F7F1DC"), Vector2(.204, .182), Vector2(.165, .148), Vector2(.115, .116), Vector2(.055, .100)], 24)


# A cup and four bars hold the glass, under a cap with a ball on it.
static func _lamp_acorn(prop: Solids, iron: Color, dark: Color, brass: Color) -> void:
	prop.turn(Vector3.ZERO, Vector3.UP, [iron, Vector2(.044, 2.975), Vector2(.044, 3.004), brass, Vector2(.050, 3.002), Vector2(.079, 3.013),
			Vector2(.099, 3.033), Vector2(.110, 3.060), Vector2(.114, 3.092), dark, Vector2(.122, 3.094), Vector2(.127, 3.103), Vector2(.127, 3.125),
			Vector2(.088, 3.137)], 20)
	for i in 4:
		var bar := PackedVector3Array()
		for p: Vector2 in [Vector2(.116, 3.125), Vector2(.138, 3.180), Vector2(.1515, 3.250), Vector2(.155, 3.320), Vector2(.1505, 3.390), Vector2(.136, 3.455), Vector2(.112, 3.515)]:
			bar.push_back(Vector3(p.x, p.y, 0).rotated(Vector3.UP, PI * (i * .5 + .25)))
		prop.pipe(bar, .0085, .0085, iron, 5)
	prop.turn(Vector3.ZERO, Vector3.UP, [dark, Vector2(.06, 3.522), Vector2(.127, 3.505), Vector2(.136, 3.509), Vector2(.136, 3.520), iron, Vector2(.127, 3.527), Vector2(.111, 3.553),
			Vector2(.078, 3.582), Vector2(.022, 3.600)], 20)
	prop.turn(Vector3.ZERO, Vector3.UP, [brass, Vector2(.026, 3.596), Vector2(.014, 3.612), Vector2(.024, 3.626), Vector2(.028, 3.641),
			Vector2(.022, 3.658), Vector2(.009, 3.671), Vector2(0, 3.688)], 10)


# The glass is painted, not lit: warm at both ends and white in the middle.
static func _draw_globe(style: int) -> Solids:
	var amber := Color("#F4C86A")
	var core := Color("#FFFCE6")
	var prop := Solids.new()
	if style:
		prop.turn(Vector3.ZERO, Vector3.UP, [core, Vector2(.092, 3.128), Vector2(.117, 3.160), Vector2(.1345, 3.205), Vector2(.145, 3.262), Vector2(.1485, 3.325),
				Vector2(.144, 3.390), Vector2(.127, 3.455), Vector2(.095, 3.525)], 18)
	else:
		prop.turn(Vector3(0, 0, .55), Vector3.UP, [core, Vector2(0, 3.918), Vector2(.038, 3.925), Vector2(.0725, 3.944), Vector2(.100, 3.9745), Vector2(.1175, 4.013), Vector2(.1235, 4.055),
				Vector2(.1205, 4.092), Vector2(.109, 4.134), Vector2(.064, 4.256)], 18)
	var low := prop._points[0].y
	var high := prop._points[-1].y
	for i in prop._points.size():
		var h := (prop._points[i].y - low) / (high - low)
		prop._colors[i] = core.lerp(amber, clampf(maxf(1.0 - h / .28, (h - .62) / .30), 0, 1))
	return prop


# The litter bin, the trash can and its lid.
const MADE_CAN := {
	Color("#2B4336"): "iron", Color("#20242A"): "painted_metal", Color("#D9B44A"): "brass",
	Color("#A25E30"): "timber", Color("#8D4F26"): "timber",
	Color("#9BA3AB"): "galvanised", Color("#5F666E"): "galvanised",
	Color("#A4ACB4"): "galvanised", Color("#6E7680"): "galvanised",
}


# Builds either a slatted municipal park litter bin (style 0) or a fluted galvanized
# curbside steel trash can (style 1). When `include_lid == false` on style 1, builds
# a hollow dark interior drum so lifting the tactile lid shows the inside of the can!
static func add_refuse_can(
	mb: RefCounted, xf: Transform3D,
	style := 0, include_lid := true
) -> void:
	mb.made = MADE_CAN
	if posmod(style, 2) == 0:
		# Style 0: Slatted Wood & Dark-Green Iron Municipal Park Litter Receptacle.
		var iron := Color("#2B4336")
		var liner := Color("#20242A")
		var slat_a := Color("#A25E30")
		var slat_b := Color("#8D4F26")

		mb.add_lathe(xf, [
			[-0.04, 0.22, iron],
			[0.05, 0.22, iron],
			[0.06, 0.192, liner],
			[0.72, 0.198, liner],
		], 10, liner, false, false, true)
		# Bottom and top dark-green iron retaining hoops.
		mb.add_lathe(xf, [[0.08, 0.232], [0.13, 0.232]], 10, iron, true, true, true)
		mb.add_lathe(xf, [[0.67, 0.238], [0.73, 0.238]], 10, iron, true, true, true)

		# Ten vertical beveled oak slats around liner drum.
		for si in 10:
			var ang := TAU * float(si) / 10.0
			var s_xf := xf * Transform3D(Basis(Vector3.UP, -ang), Vector3(cos(ang) * 0.216, 0.0, sin(ang) * 0.216))
			var sc := slat_a if (si % 2 == 0) else slat_b
			mb.add_box_y(s_xf, 0.032, 0.06, 0.74, 0.095, sc)

		# Four arched hood uprights & domed rain cover leaving open 360-degree throw-in throat.
		for hi in 4:
			var hang := TAU * float(hi) / 4.0 + PI * 0.25
			var hdir := Vector3(cos(hang), 0.0, sin(hang))
			mb.add_tube(
				PackedVector3Array([
					xf * (hdir * 0.224 + Vector3(0.0, 0.72, 0.0)),
					xf * (hdir * 0.210 + Vector3(0.0, 0.89, 0.0)),
				]),
				PackedFloat32Array([0.016, 0.015]),
				4, iron, iron, false, false, false
			)
		mb.add_lathe(xf, [
			[0.87, 0.246, iron],
			[0.94, 0.160, iron],
			[0.98, 0.035, Color("#D9B44A")],
		], 10, iron, true, true, true)
	else:
		# Style 1: a zinc can. Its wall is one sheet, pressed into ribs and left plain at the foot and the brim.
		var galv := Color("#9BA3AB")
		var galv_dark := Color("#5F666E")
		mb.add_lathe(xf, [[-0.04, 0.196], [0.022, 0.2]], 32, galv, true, true, false)
		_sheet(mb, xf, [[0.02, 0.193, 0], [0.075, 0.196, 0], [0.1, 0.197, RIB], [0.6, 0.216, RIB], [0.625, 0.217, 0], [0.7, 0.22, 0]], 80, galv)
		_sheet(mb, xf, [[0.694, 0.22, 0], [0.697, 0.227, 0], [0.707, 0.231, 0], [0.717, 0.227, 0], [0.72, 0.22, 0], [0.717, 0.215, 0]], 32, galv)
		if not include_lid:      # the lid lifts, so there is an inside
			_sheet(mb, xf, [[0.717, 0.215, 0], [0.625, 0.214, 0], [0.6, 0.213, RIB], [0.1, 0.194, RIB], [0.08, 0.193, 0], [0.03, 0.19, 0], [0.028, 0.0, 0]], 80, galv_dark)
		for side_s: float in [-1.0, 1.0]:
			# A stiff wire loop on a plate that bridges the ribs.
			mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(side_s * 0.226, 0.56, 0.0)), Vector3(0.006, 0.034, 0.13), galv_dark)
			var loop := PackedVector3Array()
			var wire := PackedFloat32Array()
			for i in 9:
				var turn := PI * i / 8.0
				loop.append(xf * Vector3(side_s * (0.227 + 0.034 * sin(turn)), 0.56 - 0.02 * sin(turn), 0.046 * cos(turn)))
				wire.append(0.0048)
			mb.add_tube(loop, wire, 6, galv_dark, galv_dark, false, false, true)

		if include_lid:
			var tilt := Basis(Vector3.BACK, deg_to_rad(2.5))
			var lid_xf := xf * Transform3D(tilt, Vector3(0.0, 0.72, -0.225))
			append_trash_lid_geometry(mb, lid_xf)


# Appends stepped conical galvanized trash can lid around rear rim hinge origin (0, 0, 0)
# = can local (0.0, 0.72, -0.225), so lid center sits at lid-local (0.0, 0.0, +0.225).
static func append_trash_lid_geometry(mb: RefCounted, lid_xf: Transform3D) -> void:
	mb.made = MADE_CAN
	var galv := Color("#A4ACB4")
	var galv_dark := Color("#6E7680")
	var c_xf := lid_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.225))
	# A rolled edge, a skirt that goes over the brim, and a dome with one pressed step.
	_sheet(mb, c_xf, [[-0.012, 0.238, 0], [-0.015, 0.243, 0], [-0.01, 0.248, 0], [-0.004, 0.244, 0], [0.012, 0.241, 0]], 40, galv)
	_sheet(mb, c_xf, [[0.012, 0.241, 0], [0.022, 0.236, 0], [0.033, 0.216, 0], [0.045, 0.2, 0], [0.049, 0.19, 0], [0.066, 0.15, 0],
			[0.078, 0.105, 0], [0.086, 0.055, 0], [0.089, 0.0, 0]], 40, galv)
	_sheet(mb, c_xf, [[0.085, 0.0, 0], [0.074, 0.105, 0], [0.042, 0.19, 0], [0.008, 0.234, 0], [-0.012, 0.238, 0]], 40, galv_dark)
	# The handle: a strap bent over the middle, along x.
	var strap := PackedVector3Array()
	var thick := PackedFloat32Array()
	for at: Vector2 in [Vector2(-0.075, 0.082), Vector2(-0.066, 0.1), Vector2(-0.058, 0.122), Vector2(-0.045, 0.132), Vector2(0.0, 0.135),
			Vector2(0.045, 0.132), Vector2(0.058, 0.122), Vector2(0.066, 0.1), Vector2(0.075, 0.082)]:
		strap.append(c_xf * Vector3(at.x, at.y, 0.0))
		thick.append(0.0075)
	mb.add_tube(strap, thick, 8, galv_dark, galv_dark, false, false, true)


const RIB := 0.013     # how far the ribs of a zinc can stand out

# Sheet metal, turned round the middle and pressed into 16 ribs where a ring asks for them. A ring is its height, its
# radius and how far the ribs stand out there. Rings that go up show the outside, rings that go down the inside.
static func _sheet(mb: RefCounted, xf: Transform3D, rings: Array, sides: int, col: Color) -> void:
	var points: Array[PackedVector3Array] = []
	for ring: Array in rings:
		var row := PackedVector3Array()
		for s in sides:
			var turn := TAU * s / sides
			var r: float = ring[1] + ring[2] * (0.5 + 0.5 * cos(turn * 16.0))
			row.append(Vector3(cos(turn) * r, ring[0], sin(turn) * r))
		points.append(row)
	var normals: Array[PackedVector3Array] = []
	var paints: Array[PackedColorArray] = []
	for i in rings.size():
		var row := PackedVector3Array()
		var paint := PackedColorArray()
		var ribbed: float = signf(rings[i][2])
		for s in sides:
			var up := points[mini(i + 1, rings.size() - 1)][s] - points[maxi(i - 1, 0)][s]
			var ring := points[i] if rings[i][1] > 0.0 else points[i - 1]
			var out := up.cross(ring[(s + 1) % sides] - ring[(s - 1 + sides) % sides])
			var n := (xf.basis * out).normalized()
			row.append(n)
			# Less light gets down between the ribs.
			paint.append(MeshBuilder.shade(col, n, 1.0 - ribbed * 0.34 * (0.5 - 0.5 * cos(TAU * s / sides * 16.0))))
		normals.append(row)
		paints.append(paint)
	var first: int = mb.corners()
	for i in rings.size() - 1:
		for s in sides:
			var t := (s + 1) % sides
			mb.add_quad(xf * points[i][s], xf * points[i][t], xf * points[i + 1][t], xf * points[i + 1][s],
					normals[i][s], normals[i][t], normals[i + 1][t], normals[i + 1][s],
					paints[i][s], paints[i][t], paints[i + 1][t], paints[i + 1][s])
	mb.piece(first, col, xf.basis)


# The glass and the glints drawn on it stay plain.
const MADE_SHELTER := {
	Color("#2B5C68"): "painted_metal", Color("#1E424B"): "painted_metal", Color("#396F7C"): "painted_metal",
	Color("#326977"): "painted_metal", Color("#EAE5D7"): "painted_metal",
	Color("#FED90F"): "painted_metal", Color("#E0672B"): "painted_metal",
	Color("#BA6D36"): "timber", Color("#D9B44A"): "brass", Color("#858E98"): "steel",
}


# Builds a cantilevered barrel-vault suburban bus shelter (3.06 m wide x 1.18 m deep x 2.50 m tall)
# facing +Z toward the sidewalk: three glazed bays at the back, one at each side, a waiting bench on brackets,
# and transit route drum clevis mounts.
static func add_bus_shelter(mb: RefCounted, xf: Transform3D, include_static_drum := false) -> void:
	_place(mb, xf, "shelter", _draw_shelter)
	# One clear sheet in every bay, and on it the light of the sky as two slanting bands that fade out at their ends.
	var glint := Color("#F4F9FD")
	for bay: Array in _bays():
		var pane: Transform3D = xf * (bay[0] as Transform3D)
		var out := pane.basis.z
		var half: float = bay[1] * 0.5 - 0.012
		mb.add_flat_quad(pane * Vector3(-half, 0.817, 0.0), pane * Vector3(half, 0.817, 0.0), pane * Vector3(half, 2.183, 0.0), pane * Vector3(-half, 2.183, 0.0),
				out, Color(0.56, 0.79, 0.94, 0.30), 1.0, 1.0, MeshBuilder.SURF_GLASS)
		var along := Vector3(-0.53, 0.848, 0.0)
		for band: Array in [[-0.10, 0.12, 0.52, 0.22], [0.0, 0.03, 0.40, 0.30]]:
			var wide := Vector3(band[1] * 0.5 / along.y, 0.0, 0.0)
			for i in 3:
				var ends: Array = []
				for k in 2:
					var far: float = [-1.0, -0.45, 0.45, 1.0][i + k] * band[2]
					ends.append(Vector3(band[0], 1.56, 0.003) + along * far)
				var from := Color(glint, 0.0 if i == 0 else band[3])
				var to := Color(glint, 0.0 if i == 2 else band[3])
				mb.add_quad(pane * (ends[0] - wide), pane * (ends[0] + wide), pane * (ends[1] + wide), pane * (ends[1] - wide),
						out, out, out, out, from, from, to, to, MeshBuilder.SURF_GLASS)

	if include_static_drum:
		append_timetable_drum_geometry(mb, xf * Transform3D(Basis.IDENTITY, Vector3(1.32, 1.36, 0.02)))


# Where the glazed bays stand, with +Z out of the pane, and how wide they are. They reach a little into the posts.
static func _bays() -> Array:
	var side := Basis(Vector3.UP, PI * 0.5)
	return [
		[Transform3D(Basis.IDENTITY, Vector3(-0.97, 0.0, -0.5)), 0.90], [Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.5)), 0.88],
		[Transform3D(Basis.IDENTITY, Vector3(0.97, 0.0, -0.5)), 0.90],
		[Transform3D(side, Vector3(-1.46, 0.0, 0.0)), 0.92], [Transform3D(side, Vector3(1.46, 0.0, 0.0)), 0.92],
	]


static func _draw_shelter() -> Solids:
	var prop := Solids.new()
	prop.made = MADE_SHELTER
	var teal := Color("#2B5C68")
	var dark := Color("#1E424B")
	var field := Color("#396F7C")
	var wood := Color("#BA6D36")
	var brass := Color("#D9B44A")
	var bolt := Color("#858E98")

	# Six round posts on bolted plates, with the beams on top.
	for at: Vector2 in [Vector2(-1.46, -0.5), Vector2(1.46, -0.5), Vector2(-1.46, 0.5), Vector2(1.46, 0.5), Vector2(-0.48, -0.5), Vector2(0.48, -0.5)]:
		prop.frame = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(at.x, 0.0, at.y))     # z is up
		_stack(prop, Vector2.ONE * 0.15, [dark, Vector3(0.0, -0.05, 0.022), Vector3(0.0, 0.016, 0.022), Vector3(0.008, 0.025, 0.014), Vector3(0.075, 0.025, 0.0)])
		for i in 4:
			_bolt(prop, Vector3(0.055 * (1 - i / 2 * 2), 0.055 * (1 - i % 2 * 2), 0.0245), Vector3.BACK, 0.0115, bolt, 6)
		prop.turn(Vector3.ZERO, Vector3.BACK, [teal, Vector2(0.061, 0.024), Vector2(0.061, 0.045), Vector2(0.055, 0.054), Vector2(0.048, 0.058), Vector2(0.048, 2.165),
				dark, Vector2(0.056, 2.177), Vector2(0.056, 2.21)], 16)
	prop.frame = Transform3D.IDENTITY
	prop.edge = 0.012
	for z: float in [-0.5, 0.5]:
		prop.box(Vector3(0.0, 2.24, z), Vector3(3.04, 0.09, 0.09), dark)
	for x: float in [-1.46, 1.46]:
		prop.box(Vector3(x, 2.24, 0.0), Vector3(0.09, 0.09, 0.93), dark)
	prop.edge = 0.004
	prop.box(Vector3(0.0, 2.255, 0.552), Vector3(2.96, 0.036, 0.018), Color("#FED90F"))
	prop.box(Vector3(0.0, 2.222, 0.552), Vector3(2.96, 0.024, 0.018), Color("#E0672B"))
	prop.edge = 0.0
	_vault(prop)

	# Under every pane is a sheet with a pressed field, between two rails. The pane sits in a gasket with round corners.
	for bay: Array in _bays():
		var at: Transform3D = bay[0]
		var width: float = bay[1]
		prop.frame = at
		prop.edge = 0.008
		for y: float in [0.16, 0.78]:
			prop.box(Vector3(0.0, y, 0.0), Vector3(width + 0.02, 0.05, 0.055), dark)
		prop.edge = 0.0
		prop.box(Vector3(0.0, 0.47, 0.0), Vector3(width, 0.58, 0.03), teal)
		for turn: float in [0.0, PI]:
			prop.frame = at * Transform3D(Basis(Vector3.UP, turn), Vector3(0.0, 0.47, 0.0))
			_stack(prop, Vector2(width - 0.14, 0.44), [field, Vector3(0.0, 0.0145, 0.036), Vector3(0.009, 0.021, 0.027), Vector3(0.22, 0.021, 0.0)])
		prop.frame = at.translated_local(Vector3(0.0, 1.5, 0.0))
		_stack(prop, Vector2(width, 1.39), [dark, Vector3(0.0, 0.015, 0.001), Vector3(0.018, 0.015, 0.045), Vector3(0.025, 0.008, 0.038), Vector3(0.025, -0.008, 0.038),
				Vector3(0.018, -0.015, 0.045), Vector3(0.0, -0.015, 0.001)], 4)

	# The bench hangs on three cast brackets.
	for x: float in [-0.72, 0.0, 0.72]:
		prop.frame = Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.0))
		prop.edge = 0.006
		prop.box(Vector3(0.0, 0.312, -0.474), Vector3(0.07, 0.235, 0.014), dark)
		prop.box(Vector3(0.0, 0.411, -0.275), Vector3(0.036, 0.038, 0.4), dark)
		prop.edge = 0.0
		var brace := Solids.flow([Vector3(0.0, 0.222, -0.47), Vector3(0.0, 0.243, -0.36), Vector3(0.0, 0.31, -0.22), Vector3(0.0, 0.40, -0.10)], 2)
		prop.sweep(brace, [dark, Vector2(0.018, 0.0), Vector2(0.015, Solids.length(brace))], 8, Vector2(1.0, 0.8), Vector3.RIGHT)
	prop.frame = Transform3D.IDENTITY
	prop.edge = 0.008
	for z: float in [-0.36, -0.24, -0.12]:
		prop.box(Vector3(0.0, 0.447, z), Vector3(1.84, 0.034, 0.092), wood.lightened(0.05))
		for x: float in [-0.72, 0.0, 0.72]:
			_bolt(prop, Vector3(x, 0.4635, z), Vector3.UP, 0.0125, bolt)
	prop.box(Vector3(0.0, 0.7, -0.45), Vector3(1.84, 0.08, 0.036), wood.lightened(0.05))
	for x: float in [-0.48, 0.48]:
		_bolt(prop, Vector3(x, 0.7, -0.4325), Vector3.BACK, 0.0125, bolt)
	prop.edge = 0.0

	# Two arms hold the axle of the Transit Route Drum, centered at (+1.32, 1.36, +0.02). They are bolted through the glass.
	for y: float in [1.135, 1.585]:
		prop.turn(Vector3(1.46, y, 0.02), Vector3.RIGHT, [dark, Vector2(0.0, -0.02), Vector2(0.024, -0.02), Vector2(0.034, -0.012), Vector2(0.034, 0.012), Vector2(0.024, 0.02), Vector2(0.0, 0.02)], 26)
		_bolt(prop, Vector3(1.479, y, 0.02), Vector3.RIGHT, 0.0125, bolt, 8)
		prop.strut(Vector3(1.445, y, 0.02), Vector3(1.34, y, 0.02), 0.012, dark, 12)
		prop.turn(Vector3(1.32, y - 0.018, 0.02), Vector3.UP, [brass, Vector2(0.0, 0.0), Vector2(0.021, 0.0), Vector2(0.026, 0.005), Vector2(0.026, 0.031), Vector2(0.021, 0.036), Vector2(0.0, 0.036)], 16)
	return prop


# The roof is a shallow vault: a steel deck, a cream ceiling on two rafters, and one rolled rim round both.
static func _vault(prop: Solids) -> void:
	var dark := Color("#1E424B")
	var deck := PackedVector3Array()
	for i in 17:
		var t := i / 16.0
		deck.append(Vector3(0.0, 2.315 + 0.76 * t * (1.0 - t), lerpf(-0.6, 0.6, t)))
	var line := deck.duplicate()
	line.append(deck[16])
	for i in range(16, -1, -1):
		line.append(deck[i] + Vector3.DOWN * 0.055)
		if i == 16:
			line.append(line[-1])
	line.append(line[-1])
	line.append(deck[0])
	var ends: Array[PackedVector3Array] = [Transform3D(Basis.IDENTITY, Vector3.LEFT * 1.545) * line, Transform3D(Basis.IDENTITY, Vector3.RIGHT * 1.545) * line]
	var first := prop._points.size()
	prop.skin(ends, PackedColorArray([Color("#326977"), Color("#326977")]))
	for i in range(first, prop._points.size()):
		if prop._normals[i].y < -0.5:
			prop._colors[i] = Color("#EAE5D7")
	for x: float in [-1.46, -0.48, 0.48, 1.46]:
		var seam := Transform3D(Basis.IDENTITY, Vector3(x, 0.004, 0.0)) * deck
		seam[0].y -= 0.03                      # the ends sink into the rim
		seam[16].y -= 0.03
		prop.sweep(seam, [dark, Vector2(0.022, 0.0), Vector2(0.022, Solids.length(seam))], 6, Vector2(1.0, 0.95), Vector3.RIGHT)
		if absf(x) < 1.0:
			var rafter := PackedVector3Array([Vector3(x, 2.25, -0.5)])
			for i in range(2, 15):
				rafter.append(deck[i] + Vector3(x, -0.062, 0.0))
			rafter.append(Vector3(x, 2.25, 0.5))
			prop.sweep(rafter, [dark, Vector2(0.026, 0.0), Vector2(0.026, Solids.length(rafter))], 8, Vector2(1.0, 0.75), Vector3.RIGHT)
	# The rim starts and ends in the middle of the rear edge.
	var way: Array = [Vector3(0.0, 2.2875, -0.6)]
	var bends := []
	for side: float in [1.0, -1.0]:
		way.append(Vector3(side * 1.56, 2.2875, -0.6 * side))
		bends.append(0.055)
		for i in range(2, 15):
			var p := deck[i if side > 0.0 else 16 - i]
			way.append(Vector3(side * 1.56, p.y - 0.0275, p.z))
			bends.append(0.0)
		way.append(Vector3(side * 1.56, 2.2875, 0.6 * side))
		bends.append(0.055)
	way.append(way[0])
	var rim := Solids.bend(way, bends, 0.35)
	prop.sweep(rim, [dark, Vector2(0.036, 0.0), Vector2(0.036, Solids.length(rim))], 12)


# The printed route lines stay plain, so they read well.
const MADE_TIMETABLE := {
	Color("#244C56"): "painted_metal", Color("#F6F2E4"): "paper", Color("#D9B44A"): "brass",
}


# Appends the 3-sided triangular Transit Route Map Prism around drum-local (0, 0, 0)
# = shelter-local (+1.32, 1.36, +0.02), spinning about local +Y.
static func append_timetable_drum_geometry(mb: RefCounted, drum_xf: Transform3D) -> void:
	_place(mb, drum_xf, "drum", _draw_drum)


static func _draw_drum() -> Solids:
	var prop := Solids.new()
	prop.made = MADE_TIMETABLE
	var steel := Color("#244C56")
	var card := Color("#F6F2E4")
	prop.turn(Vector3(0.0, -0.225, 0.0), Vector3.UP, [Color("#D9B44A"), Vector2(0.0, 0.0), Vector2(0.011, 0.0), Vector2(0.014, 0.004), Vector2(0.014, 0.446), Vector2(0.011, 0.45), Vector2(0.0, 0.45)], 12)
	# A prism with round edges between two caps. A stop is (reach of the sharp corner, height, radius of the edge).
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for stop: Vector3 in [Vector3(0.0, -0.2, 0.0), Vector3(0.108, -0.2, 0.012), Vector3(0.118, -0.195, 0.015), Vector3(0.118, -0.18, 0.015), Vector3(0.112, -0.176, 0.013), Vector3(0.106, -0.176, 0.011),
			Vector3(0.106, 0.176, 0.011), Vector3(0.112, 0.176, 0.013), Vector3(0.118, 0.18, 0.015), Vector3(0.118, 0.195, 0.015), Vector3(0.108, 0.2, 0.012), Vector3(0.0, 0.2, 0.0)]:
		var ring := PackedVector3Array()
		for i in 3:
			var out := TAU * i / 3.0
			for k in 5:
				var p := Vector2.from_angle(out) * (stop.x - 2.0 * stop.z) + Vector2.from_angle(out + (k - 2) * PI / 6.0) * stop.z
				ring.append(Vector3(p.x, stop.y, -p.y))
		rings.append(ring)
		tints.append(steel)
	prop.skin(rings, tints)

	# A printed map on each of its three faces: a banner, a line with a branch, and three round stops with their times.
	var routes := [
		Color("#FED90F"),   # Route 1: Yellow Line
		Color("#E0672B"),   # Route 2: Orange Line
		Color("#2F8C74"),   # Route 3: Teal Line
	]
	for i in 3:
		var turn := TAU * (i + 0.5) / 3.0
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var face := Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), out * 0.053)
		prop.frame = face
		_stack(prop, Vector2(0.146, 0.31), [card, Vector3(0.0, 0.0, 0.01), Vector3(0.0, 0.002, 0.01), Vector3(0.0015, 0.0035, 0.0085), Vector3(0.073, 0.0035, 0.0)])
		var shapes := [[Vector2(0.0, 0.122), Vector2(0.132, 0.04), 0.006, routes[i]], [Vector2(-0.022, -0.015), Vector2(0.014, 0.165), 0.007, routes[i]],
				[Vector2(0.012, 0.025), Vector2(0.068, 0.014), 0.007, routes[i]]]
		for y: float in [-0.095, -0.015, 0.065]:
			shapes.append([Vector2(0.027, y), Vector2(0.05, 0.008), 0.003, steel])
		for shape: Array in shapes:
			prop.frame = face.translated_local(Vector3(shape[0].x, shape[0].y, 0.0041))
			_stack(prop, shape[1], [shape[3], Vector3(0.0, 0.0, shape[2]), Vector3(minf(shape[1].x, shape[1].y) * 0.5, 0.0, 0.0)])
		prop.frame = face
		for y: float in [-0.095, -0.015, 0.065]:
			prop.turn(Vector3(-0.022, y, 0.0046), Vector3.BACK, [steel, Vector2(0.0135, 0.0), Vector2(0.0, 0.0)], 22)
			prop.turn(Vector3(-0.022, y, 0.0051), Vector3.BACK, [card, Vector2(0.0068, 0.0), Vector2(0.0, 0.0)], 18)
	return prop
