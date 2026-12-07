# A piece of cloth: a curtain, a rag. It is real cloth physics (a soft body), so it hangs in folds,
# gives when a hand or a thrown thing goes through it, and can be taken by any spot and carried.
#
# Two sorts:
#   "curtain"  hangs by its top edge for good. Pull it and let go, and it falls back. It never goes
#              further back than the back of its pattern: what it hangs in front of (a wall, a window).
#   "rag"      is folded over a rail until a hand takes it or something knocks it; from then on it is
#              loose, and lies where it lands. The spec says where the rail is ("rail"), and the rag
#              lies on top of it, a flap behind and the rest in front.
#
# A room spec switches one on by giving a moving part "cloth" (docs/room-spec.md). The part itself is
# only the pattern: the cloth takes its place, size and colour, and the part is hidden.
class_name Cloth
extends Holdable

const WEAVE := 0.06          # metres between the points of the cloth: finer looks better and costs more.
                             # It must stay near the size of the ball in a palm (Hands.PALM_SIZE), or hands slip through
const PLEAT := 0.012         # how far alternate columns stand out, so a hanging cloth shows folds
const SWINGS := 1.5          # seconds a rag swings after the door it hangs on has stopped
const KNOCKED := 0.12        # a rag pushed this far out of place comes off its rail
const NEAR := 0.3            # hands further than this from where it hangs aren't measured point by point
const DRAWN := 400.0         # dots to the metre of the picture drawn on it
const INK := Color(0.08, 0.06, 0.08)
const LINE := 0.006          # metres: its drawn edge and fold lines
const DROPS := 0.3           # seconds a rag falls before it can catch on furniture again
const BEHIND := 0.45         # how much of a rag hangs behind its rail, as a share of what hangs in front
const CLEAR := 0.005         # metres: how far a folded rag stands off its rail, front and back
const LIFT := 0.006          # metres: it is drawn this far above its points, clear of what it lies on
const LIGHTEST := 0.1        # kilograms: a lighter cloth than this flutters about
const BACKSTOP := 0.4        # metres: how thick the block behind a curtain is. Thick, so no point swings through in one step

var soft: SoftBody3D
var rag := false
var loose := false           # a rag that has come off
var _corner: Vector3         # top corner of the sheet, in the world
var _across: Vector3         # along its top edge, the full width
var _down: Vector3           # down its side, the full drop
var _out: Vector3            # the way it faces
var _columns := 2
var _rows := 2
var _paint: ShaderMaterial
var _pattern: MeshInstance3D
var _point := -1             # the point a hand holds
var _in_hand: Vector3        # where that point is, in the hand's own frame
var _foot := 0               # a point on the bottom edge, to notice a rag being knocked
var _flap := 0               # rows of a rag that hang behind its rail
var _fold := 0.03            # metres: how far apart the two sides of a folded rag hang
var _total := 2              # all its rows: for a rag, the flap, the two on the rail, and the front
var _pins: Array[int] = []   # the points it hangs by
var _on: Node3D              # the moving part it hangs on, or null: the room
var _on_part := []           # where each pin is on that part, in the part's frame
var _on_was: Transform3D     # where that part was last step
var _swung := 0.0            # seconds since that part last moved: a rag swinging on an opening door has not been knocked
var _foot_rest: Vector3


# `on` is the part it hangs on, when that part moves (a rag on an oven door's bar): its pins go along.
# `rail` is the bar a rag is folded over, in the world. None: it is folded where the pattern's top is.
static func make(pattern: MeshInstance3D, sort: String, on: Node3D = null, rail := AABB()) -> Cloth:
	var cloth := Cloth.new()
	cloth._on = on
	cloth.rag = sort == "rag"
	cloth._pattern = pattern
	# The pattern is a thin upright sheet: its thin side is the way it faces, its height is the drop.
	var box := pattern.global_transform * pattern.mesh.get_aabb()
	var thin := Vector3(box.size.x, INF, box.size.z).min_axis_index()
	var wide := 2 if thin == 0 else 0
	cloth._out[thin] = 1.0
	var prop := pattern.get_parent() as MeshInstance3D   # it faces away from what it hangs on
	if prop and (box.get_center() - prop.global_transform * prop.mesh.get_aabb().get_center())[thin] < 0.0:
		cloth._out[thin] = -1.0
	cloth._across[wide] = box.size[wide]
	cloth._down = Vector3(0, -box.size.y, 0)
	cloth._corner = Vector3(box.position.x, box.end.y, box.position.z) + cloth._out * box.size[thin] / 2.0
	if cloth.rag:   # folded over its rail: it lies on the rail's top and hangs just clear of its front and back
		var over := rail if rail.has_volume() else box
		cloth._fold = over.size[thin] + 2.0 * CLEAR
		cloth._corner.y = over.end.y
		cloth._corner[thin] = over.get_center()[thin] + cloth._out[thin] * cloth._fold / 2.0
		cloth._down.y = box.position.y - over.end.y   # its hem stays where the pattern's is
	cloth._columns = maxi(2, roundi(box.size[wide] / WEAVE)) + 1
	cloth._rows = maxi(2, roundi(-cloth._down.y / WEAVE)) + 1
	cloth._paint = ShaderMaterial.new()
	cloth._paint.shader = load("res://shaders/cloth.gdshader")
	cloth._flap = maxi(1, roundi((cloth._rows - 1) * BEHIND)) if cloth.rag else 0
	cloth._total = cloth._rows + (cloth._flap + 1 if cloth.rag else 0)
	var drop := -cloth._down.y * (cloth._total - 1.0) / (cloth._rows - 1.0)   # the whole sheet, both sides of the rail
	cloth._paint.set_shader_parameter("tint", Color.WHITE)
	cloth._paint.set_shader_parameter("lift", LIFT)
	cloth._paint.set_shader_parameter("picture", _drawing(Matter.colour_of(pattern), Vector2(box.size[wide], drop), 0 if cloth.rag else roundi(box.size[wide] / 0.08)))   # no fold strokes on a rag: one would run over the rail and look like a slit
	pattern.visible = false
	pattern.add_child(cloth)
	if not cloth.rag:   # a window has no wall in it, and a swinging cloth's points go through a thin one: a thick block, felt only by cloth
		var stop := StaticBody3D.new()
		stop.collision_layer = Layers.PUSHERS
		stop.collision_mask = 0
		var block := CollisionShape3D.new()
		block.shape = BoxShape3D.new()
		block.shape.size = (cloth._across.abs() + Vector3(0, box.size.y, 0) + cloth._out.abs() * BACKSTOP) + Vector3.ONE * 0.2 - cloth._out.abs() * 0.2
		stop.add_child(block)
		pattern.add_child(stop)
		stop.global_transform = Transform3D(Basis.IDENTITY, box.get_center() - cloth._out * (box.size[thin] + BACKSTOP) / 2.0)
	return cloth


# The cartoon look, drawn on the cloth so it bends with it: an inked edge all round, and a few strokes
# down it for folds.
static func _drawing(colour: Color, size: Vector2, folds: int) -> ImageTexture:
	var picture := Image.create_empty(maxi(8, int(size.x * DRAWN)), maxi(8, int(size.y * DRAWN)), true, Image.FORMAT_RGB8)
	picture.fill(colour)
	var line := maxi(2, int(LINE * DRAWN))
	var w := picture.get_width()
	var h := picture.get_height()
	for edge: Rect2i in [Rect2i(0, 0, w, line), Rect2i(0, h - line, w, line), Rect2i(0, 0, line, h), Rect2i(w - line, 0, line, h)]:
		picture.fill_rect(edge, INK)
	for fold in folds:   # each a different length, the same every time
		var top := 0.05 + 0.12 * ((fold * 37) % 5) / 5.0
		var bottom := 0.45 + 0.45 * ((fold * 53) % 7) / 7.0
		picture.fill_rect(Rect2i(int(w * (fold + 0.5) / folds), int(h * top), line, int(h * (bottom - top))), INK)
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)


func _ready() -> void:
	part = _pattern
	within = 0.07
	locks_hand = false   # the cloth comes with the hand, not the hand with the cloth
	priority = 1         # a hand on a rag takes the rag, not the door it hangs on
	taken.connect(_on_taken)
	released.connect(_on_released)
	_hang()


# Make the cloth afresh, hanging where the pattern was.
func _hang() -> void:
	if soft:
		soft.queue_free()
	_point = -1
	loose = false
	# A curtain hangs from its top row. A rag is folded over its rail: a flap behind, the rest in front,
	# held by a row on each side of the rail's top (hung from one row, the two halves would hang as one
	# sheet). Rows run from the flap's hem up to the rail, across it, and down the front.
	var rows := _total
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in rows:
		var behind := rag and row <= _flap
		var below := float(_flap - row if behind else row - (_flap + 1 if rag else 0))   # rows below the rail
		for column in _columns:
			var pleat := _out * (PLEAT if column % 2 == 0 else -PLEAT) * minf(below, 1.0)
			if rag:   # a rag's folds stand out from its rail on both sides, never into it
				pleat = _out * (PLEAT if column % 2 == 0 else 0.0) * minf(below, 1.0) * (-1.0 if behind else 1.0)
			st.set_normal(_out)
			st.set_uv(Vector2(column / (_columns - 1.0), row / (rows - 1.0)))
			st.add_vertex(_corner + _across * column / (_columns - 1.0) + _down * below / (_rows - 1.0) + pleat - (_out * _fold if behind else Vector3.ZERO))
	for row in rows - 1:
		for column in _columns - 1:
			var i := row * _columns + column
			for corner in [i, i + 1, i + _columns, i + 1, i + _columns + 1, i + _columns]:
				st.add_index(corner)
	soft = SoftBody3D.new()
	soft.name = "Cloth " + _pattern.name
	soft.mesh = st.commit()
	soft.material_override = _paint
	soft.top_level = true   # its points live in the world, wherever the prop it belongs to stands
	soft.collision_layer = Layers.MOVING
	# Hands push it from either side, and so do thrown things. A curtain stops at the walls. A rag, once
	# off its rail, also lies on the floor and the furniture.
	soft.collision_mask = Layers.PUSHERS | Layers.ITEMS | (0 if rag else Layers.WORLD)
	var kind: Dictionary = Matter.KINDS.cloth   # how all cloth hangs is one line there
	soft.total_mass = maxf(_across.length() * _down.length() * rows / _rows * kind.sheet, LIGHTEST)
	soft.linear_stiffness = kind.stiff
	soft.damping_coefficient = kind.settles
	soft.drag_coefficient = kind.drag
	soft.simulation_precision = 4
	soft.set_meta("holdable", self)
	_pattern.get_parent().add_child(soft)
	soft.global_transform = Transform3D.IDENTITY
	_pins.clear()
	for pinned_row in ([_flap, _flap + 1] if rag else [0]):
		for column in _columns:
			_pins.append(pinned_row * _columns + column)
			soft.set_point_pinned(_pins.back(), true)
	_on_part = _pins.map(func(pin): return _on.global_transform.affine_inverse() * soft.get_point_transform(pin)) if _on else []
	_foot = (rows - 1) * _columns + _columns / 2
	_foot_rest = _corner + _across * (_columns / 2) / (_columns - 1.0) + _down
	_foot_rest -= soft.get_point_transform(_pins[0])   # measured from a pin: what it hangs on may move (an oven door)


func tidy() -> void:
	if _on:   # what it hangs on goes back first, or the rag would be hung where a shut door isn't
		for other: Holdable in _on.find_children("*", "Holdable", false, false):
			other.tidy()
	_hang()


func reach(point: Vector3) -> float:
	if not loose:   # cheap first: how far from the sheet as it hangs
		var from_corner := point - _corner
		var on_sheet := _corner + _across * clampf(from_corner.dot(_across) / _across.length_squared(), 0.0, 1.0) + _down * clampf(from_corner.dot(_down) / _down.length_squared(), 0.0, 1.0)
		if point.distance_to(on_sheet) > NEAR:
			return point.distance_to(on_sheet)
	return point.distance_to(soft.get_point_transform(_nearest(point)))


func can_take(_hand: XRController3D) -> bool:   # also out of the other hand
	return true


func _nearest(point: Vector3) -> int:
	var best := _columns
	var best_distance := INF
	for i in range(0 if rag else _columns, _columns * _total):   # a curtain's top edge stays on its rail
		var d := point.distance_squared_to(soft.get_point_transform(i))
		if d < best_distance:
			best_distance = d
			best = i
	return best


func _on_taken(c: XRController3D) -> void:
	_let_go()   # taken out of the other hand
	if rag:
		_come_off()
	_point = _nearest(c.global_position)
	_in_hand = c.global_transform.affine_inverse() * soft.get_point_transform(_point)
	soft.set_point_pinned(_point, true)


func _on_released(_c: XRController3D) -> void:
	_let_go()


func _let_go() -> void:
	if _point >= 0:
		soft.set_point_pinned(_point, false)
	_point = -1


# A rag leaves its rail, and from now on lies on the floor and the furniture.
func _come_off() -> void:
	if loose:
		return
	loose = true
	soft.collision_mask |= Layers.WORLD   # the floor and the walls
	for pin in _pins:
		soft.set_point_pinned(pin, false)
	# It hung through its rail, and would catch on it: it drops clear first.
	var falling := soft
	get_tree().create_timer(DROPS).timeout.connect(func():
		if is_instance_valid(falling):
			falling.collision_mask |= Layers.HAND_WORLD)


func _physics_process(_dt: float) -> void:
	if _point >= 0 and holder:   # the held point goes where the hand goes; the rest of the cloth follows it
		PhysicsServer3D.soft_body_move_point(soft.get_physics_rid(), _point, holder.global_transform * _in_hand)
	if _on and not loose:   # its pins go with what it hangs on
		_swung = _swung + _dt if _on.global_transform.is_equal_approx(_on_was) else 0.0
		_on_was = _on.global_transform
		for i in _pins.size():
			PhysicsServer3D.soft_body_move_point(soft.get_physics_rid(), _pins[i], _on.global_transform * _on_part[i])
	if rag and not loose and (_on == null or _swung > SWINGS) and out_of_place() > KNOCKED:
		_come_off()


# How far its hem is from where it hangs at rest, metres.
func out_of_place() -> float:
	return (soft.get_point_transform(_foot) - soft.get_point_transform(_pins[0])).distance_to(_foot_rest)
