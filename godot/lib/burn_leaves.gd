# Leaves on the ground burn by the square. The field keeps its piles in 24 cm squares (autumn_leaves.gd),
# and each that fire or water reaches is a patch here. What lies in the trash can is one more. A square
# burns from the top, a layer at a time, for as long as there are leaves in it: a heap is alight for half
# a minute and lights the next square, while one dry leaf is ash in five seconds and lights nothing.
# Raked apart, a fire has nothing left to burn.
extends "res://lib/burn_skin.gd"

const Weave := preload("res://lib/burn_weave.gd")
const COVERS := 0.0072     # square metres: what one leaf covers
const RICH := 2.5          # how much bigger a flame lighter fluid makes of them
const EAGER := 4.0         # and how much faster they go
const NONE := []

var field: Node            # lib/autumn_leaves.gd
var in_can := false
var layer := 8             # leaves that cover one square
var _sank := 0             # steps in which its flames are put in their new places


class Pile extends Cell:
	var count := 0         # leaves in it when it was last looked at
	var part := 0.0        # how much of the one on top has burnt
	var oil := 0.0         # seconds that lighter fluid still burns in it


func lay(leaves: Node, can: bool) -> void:
	field = leaves
	in_can = can
	frame = leaves.can if can else leaves
	woven = true
	shifts = true
	eaten = true
	step = 0.3 if can else leaves.CELL
	patch = 0.11 if can else step * step
	layer = roundi(patch / COVERS)
	lasts = 1.0 / layer


func stands() -> bool:
	return field.visible


func fixed() -> bool:
	return false


# The can moves with all that is in it. On the lawn a flame sinks as its pile does.
func stir() -> bool:
	moves = in_can and super()
	if _sank == 0:
		return moves
	_sank -= 1
	return true


func drenched(_kilojoules := 0.0) -> bool:
	return false


# After rain they are damp for a while.
func damp(_cell: Cell) -> float:
	return field._damp if field._damp > 0.3 else 0.0


# The ground under them is not blackened: their ash lies on it. The can they lie in is, like a grill.
func own(cell: Cell) -> Array[RID]:
	if not in_can:
		var at := cell.where()
		var hit: Dictionary = field.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.05, at + Vector3.DOWN * 0.6, Layers.HAND_WORLD))
		if not hit.is_empty() and not _own.has(hit.rid) and not Fuel.on(hit.collider, hit.shape, hit.position).burns:
			_own.append(hit.rid)
	return _own


func contact(_cell: Cell, _at: Vector3, _normal: Vector3, _across: float) -> void:
	pass


func repaint(_cell: Cell) -> void:
	pass   # the leaves themselves are seen to go


func place_of(cell: Cell) -> Vector3:
	return field.can_surface() if in_can else cell.place


func facing_of(cell: Cell) -> Vector3:
	return field.can.global_basis.y if in_can else cell.out


func _leaves(key: Vector3i) -> Array:
	return field.contents if in_can else field._bins.get(Vector2i(key.x, key.z), NONE)


# The leaves in a square, or null where none lie.
func pile_at(key: Vector3i) -> Pile:
	var pile: Pile = cells.get(key)
	if _leaves(key).is_empty():
		if pile:
			pile.fuel = 0.0
		return null
	if pile == null:
		pile = Pile.new()
		pile.skin = self
		pile.key = key
		pile.stuff = Fuel.of("leaves")
		pile.out = Vector3.UP
		cells[key] = pile
	_measure_up(pile)
	return pile


# How many lie in it now, and how high.
func _measure_up(pile: Pile) -> void:
	var its := _leaves(pile.key)
	if its.size() != pile.count:
		pile.count = its.size()
		if not in_can and pile.count > 0:
			var middle := Vector3.ZERO
			for leaf in its:
				middle += leaf.point
			pile.place = middle / pile.count + Vector3.UP * field._depth(pile.count - 1)
			pile.out = field.ground.normal(pile.place)
			_sank = 2
	pile.fuel = maxf(pile.count - pile.part, 0.0)


func _rich(pile: Pile) -> bool:
	return pile.oil > 0.0 or pile.count > 0 and _leaves(pile.key).back().fuel > 0.0


func size(f: Flame, _cover := 1.0) -> void:
	var pile: Pile = f.cell
	super(f, clampf(float(pile.count) / layer, 0.1, 1.0) * (RICH if _rich(pile) else 1.0))
	field.fires.set_process(true)   # heard, as long as it burns


# The whole top layer burns at once.
func burn(cell: Cell, dt: float) -> void:
	var pile: Pile = cell
	_measure_up(pile)
	pile.part += dt * pile.grown * mini(pile.count, layer) / pile.stuff.lasts * (EAGER if _rich(pile) else 1.0)
	pile.oil = maxf(0.0, pile.oil - dt)
	while pile.part >= 1.0 and not _leaves(pile.key).is_empty():
		pile.part -= 1.0
		var leaf = _leaves(pile.key).back()
		if leaf.fuel > 0.0:
			if pile.oil == 0.0:
				Sounds.play("fluid_ignite", place_of(pile), -5.0)
			pile.oil = minf(5.0, pile.oil + 0.8 + leaf.fuel * 150.0)
		field.fires.ash(leaf)
		field.consume(leaf)
	_measure_up(pile)
	if pile.count > 0:
		size(pile.flame)


func used_up(cell: Cell) -> bool:
	cell.fuel = 0.0
	cell.grown = 0.0
	(cell as Pile).part = 0.0
	return false


func next_to(cell: Cell, way: int) -> Cell:
	var to: Vector3i = Weave.WAYS[way]
	return null if in_can else pile_at(cell.key + Vector3i(to.x, 0, to.y))


func cells_within(at: Vector3, _out: Vector3, radius: float, _make := true) -> Array[Cell]:
	var found: Array[Cell] = []
	var lo: Vector2i = field._key(at - Vector3.ONE * radius)
	var hi: Vector2i = field._key(at + Vector3.ONE * radius)
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			if Vector2((x + 0.5) * step - at.x, (z + 0.5) * step - at.z).length() <= radius + step * 0.5:
				var pile := pile_at(Vector3i(x, 0, z))
				if pile and absf(pile.place.y - at.y) < 0.45:
					found.append(pile)
	return found
