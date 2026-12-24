extends Node3D
## The town square: a paved cross of walks meeting at a circular hub, with the
## sculpted bronze monument to the town founder at its middle. The hall stands
## directly north (-Z) and the courthouse east (+X), so the north walk runs to
## the hall steps and the figure faces south over the open square. Everything
## is batched into two static surfaces; obstacles and the pedestal carry box
## collision, the walks none. Only the two tablets of the pedestal wake, when
## you come near: a hand laid on one is heard, and tells of the founder.

const Batch := preload("res://town/exteriors/batch.gd")
const Seasons := preload("res://town/seasons/landscape.gd")
const Flora := preload("res://town/flora/flora.gd")
const ShowVoice := preload("res://lib/show_voice.gd")
const Plate := preload("res://town/touch_plate.gd")
const PALM := -16.0   # decibels: a hand laid on the stone, well under the voice that follows

# The square's block in absolute world metres: X -64.7..-45.3, Z 56..85,
# flat ground at -0.34. The batch frame carries the offset, so every
# measurement below is local to the hub centre at ground level.
const GROUND := -0.34
const CENTER := Vector3(-55.0, GROUND, 70.0)

const IRON := Color("35344b")
const IVORY := Color("ffe6bb")
const GOLD := Color("edac4d")
const WOOD := Color("994c34")
const PATH := Color("deb693")
const BRICK := Color("ad5141")
const PAVER := Color("c8977e")
const STONE := Color("c3cad1")
const STONE_LIGHT := Color("d8dde3")
const STONE_DARK := Color("a8b0b9")
const TABLET := Color("e9ecef")
# The paving stays plain, like every walk in town.
const MADE := {
	IRON: "iron", GOLD: "brass", WOOD: "timber",
	STONE: "stone", STONE_LIGHT: "stone", STONE_DARK: "stone", TABLET: "veined_marble",
	Color("6b4636"): "soil"
}
const MADE_GRATE := {STONE_DARK: "iron", Color("6b4636"): "soil"}

var _landscape: Seasons
var _mesh: Batch
var _body: StaticBody3D
var _green: Flora.Planter
var tablets := {}   # "statue" in front and "motto" behind -> its touch plate
var voices := {}    # the same -> its clips from the owner's own episodes. Without them it is stone


func setup(app: Node) -> void:
	_green = app.green
	_landscape = app.landscape
	_body = StaticBody3D.new()
	_body.name = "Square fixtures"
	_body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	_body.collision_mask = 0
	add_child(_body)
	_start()
	_paving()
	_pedestal()
	preload("res://town/opening/sculpture.gd").new().cast(_mesh, 2.65)
	# The monument is the block's landmark, so it is never range-culled.
	_mesh.bake(self, "Founder monument", _landscape.outdoors, 0)
	_start()
	_greenery()
	_mesh.bake(self, "Square gardens", _landscape.outdoors, 235)
	_mesh = null
	_tablet(app, "statue", 0)
	_tablet(app, "motto", PI)


# The plate lies on the letters, where the box round the die stops the hand that you see.
func _tablet(app: Node, group: String, turn: float) -> void:
	var way := Basis(Vector3.UP, turn)
	var plate := Plate.new()
	add_child(plate)
	plate.transform = Transform3D(way, CENTER + way * Vector3(0, 1.6, 1.04))
	# Not on the plate: that sleeps as soon as you step back, and would take the voice with it.
	var voice: ShowVoice = ShowVoice.on(self, "town-square/" + group, plate.position)
	voice.player.unit_size = 4.0   # out of doors, and people step back to look up at him
	plate.setup(Vector3(1.74, 1.14, .2), voice)
	plate.sounds = true   # a hand on stone is heard, whether he has something to say or not
	plate.touched.connect(func() -> void:
		Sounds.play("monument_palm", plate.global_position, PALM)
		voice.toggle())
	app.house.tidying.connect(voice.tidy)
	tablets[group] = plate
	voices[group] = voice


func _start() -> void:
	_mesh = Batch.new()
	_mesh.frame = Transform3D(Basis.IDENTITY, CENTER)


func _solid(at: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.transform = _mesh.frame.translated_local(at)
	_body.add_child(collider)


func _block(at: Vector3, size: Vector3, tint: Color) -> void:
	_mesh.box(at, size, tint)
	_solid(at, size)


# Rings run from bottom to top as (radius, height). A zero radius closes
# the surface at a point, so a profile that starts and ends at zero is sealed.
func _lathe(at: Vector3, rings: Array, colors: Array, sides: int = 12) -> void:
	for i in sides:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / sides)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / sides)
		for j in rings.size() - 1:
			var low: Vector2 = rings[j]
			var high: Vector2 = rings[j + 1]
			var p := at + Vector3.UP * low.y
			var q := at + Vector3.UP * high.y
			var tint: Color = colors[j % colors.size()]
			if high.x == 0:
				_mesh.face(p + a * low.x, p + b * low.x, q, tint)
			elif low.x == 0:
				_mesh.face(p, q + b * high.x, q + a * high.x, tint)
			else:
				_mesh.face(p + a * low.x, p + b * low.x, q + b * high.x, tint, q + a * high.x)


# A lathe whose axis runs from a to b, for limbs and anything else that
# does not stand upright. Rings are (radius, distance along the axis).
func _path(x: float, z: float, w: float, d: float, y: float = 0.016, color: Color = PATH) -> void:
	var p := Vector3(x - w * 0.5, y, z - d * 0.5)
	var a := Vector3.RIGHT * w
	var b := Vector3.BACK * d
	_mesh.face(p, p + b, p + a + b, color, p + a)


func _disc(r: float, y: float, tint: Color, sides: int = 28) -> void:
	_lathe(Vector3(0, y, 0), [Vector2(r, 0), Vector2(0, 0)], [tint], sides)


# The cross walks reach every edge of the block: hall to the north, street to
# the south, courthouse to the east. Each overlapping course sits a few
# millimetres above the one below it, so no two faces share a plane.
func _paving() -> void:
	_path(0, 0.5, 3.0, 29.0, 0.016)
	_path(0, 0, 19.4, 3.0, 0.018)
	for side: int in [-1, 1]:
		_path(side * 1.62, 0.5, 0.14, 29.0, 0.020, BRICK)
		_path(0, side * 1.62, 19.4, 0.14, 0.022, BRICK)
	_disc(6.2, 0.025, IVORY)
	_disc(5.7, 0.028, PATH)
	_disc(3.0, 0.031, BRICK)
	_disc(2.7, 0.034, STONE_LIGHT)
	var saved := _mesh.frame
	for i in 12:
		_mesh.frame = saved * Transform3D(Basis(Vector3.UP, TAU * i / 12.0), Vector3.ZERO)
		_path(0, 4.3, 0.10, 2.6, 0.037, PAVER)
	_mesh.frame = saved


# Pale weathered stone: two steps, a base moulding, the die with its carved
# tablets, a cornice and the top plinth the bronze stands on. Each course
# sinks a little into the one below so nothing is coplanar.
func _pedestal() -> void:
	_mesh.made = MADE
	_mesh.box(Vector3(0, 0.24, 0), Vector3(3.4, 0.52, 3.4), STONE_DARK)
	_mesh.box(Vector3(0, 0.66, 0), Vector3(2.75, 0.36, 2.75), STONE)
	_mesh.box(Vector3(0, 0.86, 0), Vector3(2.18, 0.16, 2.18), STONE_LIGHT)
	_mesh.box(Vector3(0, 1.55, 0), Vector3(2.0, 1.5, 2.0), STONE)
	_mesh.box(Vector3(0, 2.41, 0), Vector3(2.3, 0.26, 2.3), STONE_LIGHT)
	_mesh.box(Vector3(0, 2.58, 0), Vector3(1.75, 0.14, 1.75), STONE)
	_mesh.box(Vector3(0, 1.60, 0.975), Vector3(1.74, 1.14, 0.11), TABLET)
	_mesh.lettering("JEBEDIAH", Vector3(0, 1.84, 1.036), 1.40, 0.34, IRON)
	_mesh.lettering("SPRINGFIELD", Vector3(0, 1.44, 1.036), 1.52, 0.30, IRON)
	_mesh.lettering("EST. 1796", Vector3(0, 1.17, 1.036), 0.72, 0.15, IRON)
	# The rear tablet faces the hall and carries the town motto.
	_mesh.box(Vector3(0, 1.60, -0.975), Vector3(1.74, 1.14, 0.11), TABLET)
	var saved := _mesh.frame
	_mesh.frame = saved * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	_mesh.lettering("A NOBLE SPIRIT", Vector3(0, 1.92, 1.036), 1.50, 0.22, IRON)
	_mesh.lettering("EMBIGGENS", Vector3(0, 1.62, 1.036), 1.24, 0.22, IRON)
	_mesh.lettering("THE SMALLEST MAN", Vector3(0, 1.32, 1.036), 1.50, 0.22, IRON)
	_mesh.frame = saved
	_solid(Vector3(0, 0.24, 0), Vector3(3.4, 0.52, 3.4))
	_solid(Vector3(0, 0.66, 0), Vector3(2.75, 0.36, 2.75))
	_solid(Vector3(0, 1.55, 0), Vector3(2.08, 1.5, 2.08))   # out to the letters, where a hand lies on them
	_solid(Vector3(0, 2.41, 0), Vector3(2.3, 0.26, 2.3))
	# One box stops thrown things at the bronze itself, high over any hand.
	_solid(Vector3(0, 4.57, 0.1), Vector3(1.78, 3.94, 1.8))


# The founder in warm bronze, about three metres of him, facing south down
# the main walk: left boot planted, right boot up on the bear, right arm
# flung high toward the horizon, left hand resting on his long musket. Every
# limb is a sealed lathe, so the silhouette reads clean from any side.
func _greenery() -> void:
	_mesh.made = MADE
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			_lantern(sx * 3.6, sz * 3.6)
			# Each bench turns to face the monument across the hub.
			_bench(sx * 5.6, sz * 5.6, atan2(-sx, -sz))
	# Clipped hedge and one band of flowers follow the curve of the hub, a quarter at a time. The
	# colours answer each other across the monument.
	for q in 4:
		var middle := q * PI / 2 + PI / 4
		_hedge(middle)
		var colour: Flora.Dye = Flora.Dye.RED if q % 2 else Flora.Dye.YELLOW
		for k in 9:
			_plant(&"drift", middle + (k - 4) * 0.115, 6.75, 0.62, Flora.dyed(Flora.Dye.CREAM, k + q * 9))
			_plant(&"drift", middle + (k - 4) * 0.108, 7.35, 0.85, Flora.dyed(colour, k + q * 9))
	# Beds beside the north walk lead the eye up to the hall.
	for side: int in [-1, 1]:
		_bed(side * 2.75, -11.0, 5.4)
		_bed(side * 2.75, 10.8, 4.6)
		# Two matched rows of maples, with room for the hall and the bronze between them.
		for z: float in [-11.6, -6.6, 6.8, 12.6]:
			_tree(side * 7.5, z, 0.92 if absf(z) < 7.0 else 1.04)


func _at(turn: float, reach: float) -> Vector3:
	return CENTER + Vector3(sin(turn) * reach, 0, cos(turn) * reach)


func _plant(kind: StringName, turn: float, reach: float, size: float, seed: int) -> void:
	_green.add(kind, _at(turn, reach), turn * 3.0 + reach, size, seed)


# Low box between the lamps, set round the hub in one curve on a stone kerb.
func _hedge(middle: float) -> void:
	const REACH := 3.85
	for k in 4:
		var turn := middle + (k - 1.5) * 0.135
		var at := Vector3(sin(turn), 0, cos(turn)) * REACH
		_green.add(&"hedge", CENTER + at + Vector3.UP * 0.06, turn, 1.0, 61, Vector3(0.60, 0.62, 0.80))
		var saved := _mesh.frame
		_mesh.frame = saved * Transform3D(Basis(Vector3.UP, turn), at)
		_mesh.box(Vector3(0, 0.07, 0), Vector3(0.58, 0.16, 0.66), STONE_DARK)
		_solid(Vector3(0, 0.30, 0), Vector3(0.56, 0.60, 0.60))
		_mesh.frame = saved


# A long bed on the lawn beside a walk: box at both ends, two colours in rows between them.
func _bed(x: float, z: float, long: float) -> void:
	_mesh.box(Vector3(x, 0.05, z), Vector3(1.30, 0.14, long), STONE_DARK)
	_mesh.box(Vector3(x, 0.08, z), Vector3(1.12, 0.12, long - 0.18), Color("6b4636"))
	_solid(Vector3(x, 0.10, z), Vector3(1.30, 0.24, long))
	var count := floori(long / 0.62)
	for i in count:
		var at := z + (i - (count - 1) * 0.5) * 0.62
		for row: int in [-1, 1]:
			var near := signf(x) * row < 0.0
			_green.add(&"drift", CENTER + Vector3(x + row * 0.28, 0.10, at), i * 1.7 + row, 0.62 if near else 0.78,
					Flora.dyed(Flora.Dye.CREAM if near else [Flora.Dye.RED, Flora.Dye.YELLOW][(i / 2) % 2], i * 2 + row + 1), Vector3.ONE)
	for end: float in [-0.5, 0.5]:
		_green.add(&"shrub", CENTER + Vector3(x, 0.08, z + end * (long - 0.5)), 0.4, 0.85, 14, Vector3.ONE)


func _lantern(x: float, z: float) -> void:
	# The base ring sits just over the hub paving, sealed underneath.
	var p := Vector3(x, 0.03, z)
	_lathe(p, [Vector2(0, 0), Vector2(0.23, 0), Vector2(0.19, 0.47), Vector2(0.08, 0.6),
			Vector2(0.064, 2.82), Vector2(0.23, 2.95), Vector2(0.29, 3.43),
			Vector2(0.36, 3.45), Vector2(0, 3.75)],
			[IRON, IRON, GOLD, IRON, IRON, IVORY, GOLD, IRON], 8)
	_solid(p + Vector3.UP * 1.5, Vector3(0.24, 3.1, 0.24))


func _bench(x: float, z: float, yaw: float) -> void:
	var saved := _mesh.frame
	_mesh.frame = saved * Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z))
	for side: int in [-1, 1]:
		_mesh.box(Vector3(side * 0.78, 0.21, 0), Vector3(0.11, 0.46, 0.46), IRON)
		_mesh.box(Vector3(side * 0.78, 0.65, -0.24), Vector3(0.08, 0.64, 0.08), IRON)
	for i in 3:
		_mesh.box(Vector3(0, 0.46, (i - 1) * 0.17), Vector3(2, 0.07, 0.16), WOOD)
		_mesh.box(Vector3(0, 0.68 + 0.135 * i, -0.18), Vector3(2, 0.115, 0.057), WOOD)
	_solid(Vector3(0, 0.245, 0), Vector3(2, 0.49, 0.52))
	_solid(Vector3(0, 0.755, -0.21), Vector3(2, 0.53, 0.12))
	_mesh.frame = saved


func _tree(x: float, z: float, size: float) -> void:
	var root := Vector3(x, 0, z)
	var seed := absi(hash(root))
	var grown := Flora.tree(&"maple", seed, size)
	_landscape.understory.plant(CENTER + root, grown.canopy * 1.25)
	_green.add(&"maple", CENTER + root, float(seed % 628) * 0.01, size, seed)
	_solid(root + Vector3.UP * 1.3, Vector3(grown.trunk * 1.8, 2.6, grown.trunk * 1.8))
	# A square of iron grating round the trunk, as in any town that is proud of its trees.
	_mesh.made = MADE_GRATE
	_mesh.box(root + Vector3.UP * 0.006, Vector3(1.5, 0.03, 1.5), STONE_DARK)
	_mesh.box(root + Vector3.UP * 0.012, Vector3(1.26, 0.03, 1.26), Color("6b4636"))
	_mesh.made = MADE
