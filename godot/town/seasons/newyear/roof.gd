extends Node3D
## The timber edge along the front gable of Town Hall, up for New Year only. Boards run down both
## slopes from the point to the ends, one more stands on edge along the front, and a cap joins the
## two sides, so the wood is in one piece from end to end. It reads as a bolder version of the
## painted trim behind it. Things land on exactly what is drawn.
##
## It belongs to the town, not to the show: wood that burns, or has burnt, has to stay when the decorations
## come down.
##
## The crash is the only heat there is: the wreck, for a moment, and each hot splinter where it lands. From
## there on this is a wooden roof like any other (lib/blaze.gd).

const Batch := preload("res://town/exteriors/batch.gd")
const IVORY := preload("res://town/opening/civic.gd").IVORY
const PINE := Color("d8a468")
const CREST := Vector3(-55, 13.230, 55.767)    # the top of the gable
const RAKE := atan2(2.061, 5.636)              # how steeply it falls, in radians
const REACH := 5.75 / cos(RAKE)                # metres down the slope
const START := -.018                           # the tops of the two sides meet exactly over the point
const LAYERS := Layers.WORLD | Layers.HAND_WORLD | Layers.FUEL
const WRECK := 1600.0       # kilowatts a square metre under the wreck of the ball
const SPARKS := .34         # for so many seconds, after a fall of the full height
const FALLS := 7.3          # metres a second: how fast that ends
const UNDER := .36          # metres round the point that the wreck covers
const SPLINTER := 700.0     # kilojoules a square metre where a splinter lies
const SPLASH := .25         # metres: it bursts and lights the boards all round it

var keep := func() -> bool: return Fire.blaze.marked(body)
var edge: MeshInstance3D
var body := StaticBody3D.new()
var _dressed := false
var _hot := 0.0             # seconds that the wreck still sparks
var _at := Vector3.ZERO     # and where it lies
var _out := Vector3.UP


func setup(town: Node) -> void:
	var b := Batch.new()
	b.eave = 11.0    # snow lies on these boards as on any other roof
	for side: int in [-1, 1]:
		b.frame = Transform3D(Basis(Vector3.BACK, -side * RAKE), CREST)
		for i in 2:
			_board(b, side, REACH, .05, 55.62 + .165 * i, Vector2(.165, .045), PINE.darkened(.09 * i))
		# Behind the point the deck is a metre deeper, to carry the mast.
		for i in 6:
			_board(b, side, 1.95 / cos(RAKE), .05, 54.60 + .17 * i, Vector2(.17, .045), PINE.darkened(.05 * (i % 3)))
		_board(b, side, REACH, .04, 55.95, Vector2(.05, .20), IVORY)
		_board(b, side, .16, .078, 54.60, Vector2(1.42, .033), IVORY)    # just over the painted trim, which ends at .072
	# The flat top of the cap covers the joint. It is the highest wood on the hall.
	b.frame = Transform3D.IDENTITY
	for i in 3:
		b.box(Vector3(-55, 13.295, 54.60 + (i + .5) * 1.42 / 3), Vector3(.08, .034, 1.42 / 3), IVORY)
	b.box(Vector3(-55, 13.185, 56.01), Vector3(.17, .23, .028), IVORY)
	b.bake(self, "Boards", town.landscape.roofs, 0)
	edge = get_child(0)
	edge.set_meta("extras", {"kind": "part", "material": "wood"})
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(edge.mesh.get_faces())
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.name = "Timber"
	body.collision_mask = 0
	body.set_meta("prop", edge)
	body.add_child(collider)
	add_child(body)
	set_physics_process(false)
	town.house.tidying.connect(follow, CONNECT_DEFERRED)    # after the fire has gone
	follow()


# One board down the slope, in pieces short enough for damage to follow. `size` is across the slope
# and through the board.
func _board(b: Batch, side: int, reach: float, top: float, z: float, size: Vector2, tint: Color) -> void:
	var pieces := ceili((reach - START) / .5)
	var step := (reach - START) / pieces
	for i in pieces:
		b.box(Vector3(side * (START + (i + .5) * step), top - size.y * .5, z + size.x * .5 - CREST.z),
				Vector3(step, size.y, size.x), tint.darkened(.03 * (i % 2)))


# The ball has hit it.
func struck(at: Vector3, normal: Vector3, speed: float) -> void:
	_at = at
	_out = normal
	_hot = SPARKS * speed / FALLS
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	Fire.blaze.strike(_at, _out, UNDER, WRECK, minf(dt, _hot), body)
	_hot -= dt
	set_physics_process(_hot > 0.0)


# The ball draws it as it flies.
func splinter(at: Vector3, way: Vector3) -> void:
	Fire.blaze.throw(at, way, SPLINTER, SPLASH, true)


# New boards for the next show.
func mend() -> void:
	set_physics_process(false)
	Fire.blaze.mend(body)
	follow()


func dress(on: bool) -> void:
	_dressed = on
	if on:
		Fire.blaze.skin_of(body).coat()    # now, and not at midnight
	follow()


func follow() -> void:
	visible = _dressed or keep.call()
	body.collision_layer = LAYERS if visible else 0
