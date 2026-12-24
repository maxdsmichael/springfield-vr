# Shared meshes in the same vertex paint as the school's rehearsal furniture.
extends RefCounted

const S := preload("res://town/exteriors/solids.gd")
const Band := preload("res://town/opening/band.gd")
const W := Band.Winds
const D := Band.Drums
const G := Band.BRASS
const L := W.SHINE
const R := W.VALVE
const I := Band.INK
const M := D.SILVER
const T := Band.METAL
const B := Band.WOOD
const V := Band.RED
const P := Band.PAPER
const SAX_KEYS := 16
const KEY_OUT := Vector3(.30, 0, .954)
var paint: Material
var meshes := {}


func part(parent: Node3D, label: String, build: Callable) -> MeshInstance3D:
	if not meshes.has(label):
		var b: S = build.call()
		meshes[label] = b.mesh_with(paint)
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = meshes[label]
	node.set_meta(&"no_ink", true)
	parent.add_child(node)
	return node


# Split the moving cups and levers from the original stacks. All three saxes
# share these resources, but their pads close independently.
func sax() -> S:
	var keys := []
	for i in SAX_KEYS:
		keys.append(S.new())
	var b := W.saxophone(keys)
	# Two short rockers share the octave linkage, each on its own
	# bearing. A change of register redirects the thumb to the neck.
	var saddle := Vector3(-.034, .655, .003)
	b.ball(saddle, Vector3(.008, .016, .017), I)
	b.rod(saddle, Vector3(-.036, .749, .003), .0027, G)
	for pin: Vector3 in [W.BODY_PIN, W.THUMB_PIN]:
		W._bearing(b, pin, Vector3.BACK)
	keys[15].ball(saddle + Vector3(-.011, .026, 0), Vector3(.005, .014, .016), W.KEY)
	keys[15].rod(saddle + Vector3(-.011, .025, 0), W.THUMB_PIN, .0038, W.KEY)
	var vent := Vector3(-.029, .758, .003)
	W._sax_pad(b, keys[14], vent, Vector3.LEFT, .009)
	keys[14].rod(vent + Vector3.LEFT * .004, W.BODY_PIN, .0035, G)
	# The G sharp paddle opens a cup over the gap between stacks.
	keys[12].frame = Transform3D.IDENTITY
	var g := Vector3(.010, .506, .040)
	W._sax_pad(b, keys[12], g, Vector3.BACK, .013)
	W._bearing(b, W.G_PIN, Vector3.UP)
	keys[12].rod(Vector3(.030, .50, -.049), W.G_PIN, .003, W.KEY)
	keys[12].rod(W.G_PIN, g + Vector3.BACK * .006, .0034, W.KEY)
	for i in SAX_KEYS:
		meshes["Key" + str(i)] = keys[i].mesh_with(paint)
	return b


static func third_slide() -> S:
	var b := S.new()
	var path := S.bend([Vector3(.012, .008, .060), Vector3(.012, .008, .120),
			Vector3(.012, -.024, .120), Vector3(.012, -.024, .060)], .016, .24)
	# Leave the two mouths open where they telescope over the nickel legs.
	var length := S.length(path)
	b.sweep(path, [M, Vector2(.00605, .037), Vector2(.00605, 0),
			G, Vector2(.007, 0), Vector2(.007, length),
			M, Vector2(.00605, length), Vector2(.00605, length - .037)], 16)
	var stop := Vector3(.012, -.008, .021)
	b.rod(stop, stop + Vector3.BACK * .060, .00185, M, 9)
	b.rod(stop + Vector3.BACK * .059, Vector3(.012, -.0176, .080), .003, G, 9)
	b.turn(stop, Vector3.BACK, [L, Vector2(.0016, 0), Vector2(.0038, .001),
			Vector2(.0038, .005), Vector2(.0017, .006)], 8)
	for y: float in [.008, -.024]:
		b.hoop(Vector3(.012, y, .063), Vector3.BACK, .00755, .0012, L, 20)
	W.third_ring(b)
	b.rod(Vector3(.012, -.0304, .098), Vector3(.012, -.034, .098), .0032, G, 8)
	b.rod(Vector3(.006, -.034, .098), Vector3(.018, -.034, .098), .003, L, 9)
	b.rod(Vector3(.012, -.033, .111), Vector3(.012, -.035, .078), .0023, M)
	b.ball(Vector3(.012, -.032, .111), Vector3(.005, .004, .005), M)
	return b


static func trombone(bass := false) -> S:
	var b := S.new()
	# Leadpipe, inner legs and ferrules. The mouthpiece is the origin.
	b.turn(Vector3.ZERO, Vector3.BACK, [M, Vector2(.012, .01), Vector2(.017, 0),
			Vector2(.019, .002), Vector2(.017, .022), Vector2(.009, .044),
			Vector2(.009, .072), G, Vector2(.009, .123)], 14)
	for y: float in [0., -.098]:
		b.turn(Vector3(0, y, .09), Vector3.BACK, [G, Vector2(.008, -.001), Vector2(.012, 0),
				Vector2(.012, .082), M, Vector2(.008, .085), Vector2(.008, .829)], 9)
	b.rod(Vector3(0, 0, .137), Vector3(0, -.098, .137), .008, G)
	# Return round the shoulder, tuning bow and bell.
	var path := S.bend([Vector3(0, -.098, .10), Vector3(0, -.098, -.30),
			Vector3(.089, .088, -.30), Vector3(.089, .088, .56)], .096)
	var run := S.length(path)
	var flare := 1.135 if bass else 1.
	b.sweep(path, [G, Vector2(.010, 0), Vector2(.012, .27), M, Vector2(.014, .272),
			Vector2(.014, .32), G, Vector2(.013, .322), Vector2(.018, run - .33),
			Vector2(.026, run - .16), Vector2(.042, run - .068), Vector2(.069 * flare, run - .022),
			L, Vector2(.104 * flare, run), Vector2(.107 * flare, run + .005), Vector2(.099 * flare, run + .004),
			G, Vector2(.082 * flare, run - .006), R, Vector2(.068, run - .018),
			Vector2(.052, run - .037), Color("c5782b"), Vector2(.039, run - .069),
			W.THROAT, Vector2(.030, run - .102), I, Vector2(.018, run - .23), Vector2(0, run - .26)], 36)
	b.hoop(Vector3(.089, .088, .565), Vector3.BACK, .104 * flare, .0024, L, 48, 7)
	for z: float in [-.155, -.135, .119]:
		b.turn(Vector3(.089, .088, z), Vector3.BACK, [M, Vector2(.010, -.005), Vector2(.017, -.004),
				Vector2(.018, -.003), Vector2(.018, .003), L, Vector2(.017, .004), Vector2(.010, .005)], 16)
	b.rod(Vector3(0, -.091, .137), Vector3(0, -.042, .137), .010, I, 12)
	for z: float in [-.16, .064]:
		b.rod(Vector3(0, -.098, z), Vector3(.089, .088, z), .006, G)
	b.turn(Vector3(.045, -.004, -.16), Vector3.RIGHT, [R, Vector2(.028, -.020),
			L, Vector2(.030, -.014), Vector2(.030, .014), R, Vector2(0, .020)], 12)
	b.pipe(S.bend([Vector3(0, -.098, .072), Vector3(.047, -.092, -.146),
			Vector3(.06, -.018, -.146), Vector3(.06, -.018, .09),
			Vector3(.038, -.080, .09), Vector3(0, -.098, .027)], .028), .009, .009, R, 7)
	b.rod(Vector3(-.010, -.098, .054), Vector3(.036, -.098, .054), .023, G, 16)
	if bass:
		# Second independent rotor and return for the low B through D.
		var wrap := S.bend([Vector3(.012, -.098, -.015), Vector3(.016, -.05, -.065),
				Vector3(.016, -.05, -.25), Vector3(.016, .026, -.25),
				Vector3(.016, .026, -.070), Vector3(.023, -.098, -.015)], .033, .28)
		b.pipe(wrap, .010, .010, G, 10)
		b.rod(Vector3(-.01, -.098, -.015), Vector3(.036, -.098, -.015), .023, R, 16)
		for y: float in [-.05, .026]:
			b.hoop(Vector3(.016, y, -.144), Vector3.BACK, .010, .002, M)
	for j in (2 if bass else 1):
		var c := trigger_pivot(j)
		b.turn(c, Vector3.RIGHT, [R, Vector2(.020, -.006), M, Vector2(.02, .002),
				Vector2(.017, .004), L, Vector2(.008, .0045), Vector2(0, .0045)], 16)
		b.rod(c, c + Vector3.RIGHT * .010, .004, T, 10)
	return b


static func trigger_pivot(j: int) -> Vector3:
	return Vector3(.039, -.098, .054 - j * .069)


static func trigger(j: int) -> S:
	var b := S.new()
	var end := Vector3(.011 if j == 0 else .037, .052 if j == 0 else -.016, .051 if j == 0 else .098)
	b.rod(Vector3(.008, 0, 0), end, .0037, M, 9)
	b.ball(end, Vector3(.018, .006, .013), L, 12, 6)
	return b


static func slide() -> S:
	var b := S.new()
	for y: float in [0., -.098]:
		b.turn(Vector3(0, y, .185), Vector3.BACK, [M, Vector2(.009, 0),
				Vector2(.013, 0), Vector2(.013, .029), G, Vector2(.010, .030),
				Vector2(.010, .636), M, Vector2(.012, .638), Vector2(.012, .662)], 10)
	b.rod(Vector3(0, 0, .206), Vector3(0, -.098, .206), .007, M)
	b.rod(Vector3(0, -.027, .206), Vector3(0, -.083, .206), .0083, G, 12)
	for y: float in [0., -.098]:
		for z: float in [.222, .815]:
			b.hoop(Vector3(0, y, z), Vector3.BACK, .0105, .0015, L, 14, 6)
	b.pipe(S.bend([Vector3(0, 0, .839), Vector3(0, 0, .904),
			Vector3(0, -.098, .904), Vector3(0, -.098, .839)], .049), .010, .010, R, 9)
	b.rod(Vector3(0, -.049, .90), Vector3(0, -.049, .930), .009, I)
	b.rod(Vector3(0, -.089, .889), Vector3(0, -.125, .813), .0038, M)
	b.rod(Vector3(0, -.114, .838), Vector3(0, -.098, .838), .004, M)
	b.ball(Vector3(0, -.125, .813), Vector3(.010, .004, .016), M, 10, 6)
	return b


static func baton() -> S:
	var b := S.new()
	Band.baton(b, Vector3.ZERO, Vector3.UP * .412, P, Color("bf803f"))
	# An inside-out ink edge keeps the white shaft visible over the
	# paper. Both sides use the same mesh and paint as the cork.
	b.turn(Vector3.ZERO, Vector3.UP, [I, Vector2(.00365, .412), Vector2(.0057, .069)], 9)
	b.turn(Vector3.ZERO, Vector3.UP, [I, Vector2(.0093, .005), G, Vector2(.010, .006),
			Vector2(.010, .010), I, Vector2(.0106, .011), Vector2(.0095, .013)], 14)
	b.turn(Vector3.ZERO, Vector3.UP, [M, Vector2(.007, .058), I, Vector2(.0064, .060),
			Vector2(.0063, .064), L, Vector2(.0062, .065), Vector2(.0042, .071)], 14)
	return b

