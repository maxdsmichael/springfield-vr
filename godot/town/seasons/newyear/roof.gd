extends Node3D
## The timber edge along the front gable of Town Hall, up for New Year only. Boards run down both
## slopes from the point to the ends, one more stands on edge along the front, and a cap joins the
## two sides, so the wood is in one piece from end to end. It reads as a bolder version of the
## painted trim behind it. Things land on exactly what is drawn.
##
## It belongs to the town, not to the show: wood that burns has to stay when the decorations come
## down. Whoever burns it sets `keep`, and calls `follow` when its answer changes.

const Batch := preload("res://town/exteriors/batch.gd")
const IVORY := preload("res://town/opening/civic.gd").IVORY
const PINE := Color("d8a468")
const CREST := Vector3(-55, 13.230, 55.767)    # the top of the gable
const RAKE := atan2(2.061, 5.636)              # how steeply it falls, in radians
const REACH := 5.75 / cos(RAKE)                # metres down the slope
const START := -.018                           # the tops of the two sides meet exactly over the point
const LAYERS := Layers.WORLD | Layers.HAND_WORLD

var keep := func() -> bool: return false       # true while it burns or is burnt
var edge: MeshInstance3D
var body := StaticBody3D.new()
var _dressed := false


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
	follow()


# One board down the slope, in pieces short enough for damage to follow. `size` is across the slope
# and through the board.
func _board(b: Batch, side: int, reach: float, top: float, z: float, size: Vector2, tint: Color) -> void:
	var pieces := ceili((reach - START) / .5)
	var step := (reach - START) / pieces
	for i in pieces:
		b.box(Vector3(side * (START + (i + .5) * step), top - size.y * .5, z + size.x * .5 - CREST.z),
				Vector3(step, size.y, size.x), tint.darkened(.03 * (i % 2)))


func dress(on: bool) -> void:
	_dressed = on
	follow()


func follow() -> void:
	visible = _dressed or keep.call()
	body.collision_layer = LAYERS if visible else 0
