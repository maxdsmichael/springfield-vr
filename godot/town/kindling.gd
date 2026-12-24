## What a fire can take hold of in the town. A street of houses is drawn as one mesh and stands there as
## one body of boxes, and a garden's fences and trees are drawn by the hundred. None of that can burn by
## itself. So when a fire comes near, the faces of the buildings round it are cut out of that mesh and stood
## up as small solids, sorted by what they are made of, and each plant and length of fence there gets a
## solid of its own. They lie on the FUEL layer, where only fire looks for them. Each remembers its own
## damage, so a house and its twin across the street never share any. Until then none of it exists.
extends Node3D

const Stock := preload("res://town/flora/stock.gd")
const Planter := preload("res://town/flora/planter.gd")
const Sheets := preload("res://lib/sheets.gd")
const Fuel := preload("res://lib/fuel.gd")
const Paints := preload("res://town/exteriors/paints.gd")

const PIECE := 6.0        # metres across: a building is cut into pieces of about this size
const SMALLEST := 1.5     # or less, where a lot is drawn in little room
const MOST := 4500        # corners in a piece. One joins the physics in a step
const SPECK := 0.0001     # square metres: the strokes of small print are too fine to matter
const SQUARE := 32.0      # metres: the squares buildings and furniture are listed by
const GOES := [&"cloth", &"paper", &"leaves"]   # nothing is left of these, so they are taken out of the mesh they are part of
const BED := 8.0          # metres: the squares plants are listed by
const CROWN := 14.0       # metres round a tree's foot where its crown may still be

# What leaves are on it in winter, and what has none then. Flowers and grass are not worth a fire's while.
const EVERGREEN: Array[StringName] = [&"pine", &"cypress", &"hedge", &"topiary"]
const LEAFY: Array[StringName] = [&"oak", &"maple", &"poplar", &"birch", &"blossom", &"willow", &"shrub", &"bloom_shrub", &"rose",
		&"rose_bush", &"climber", &"magnolia"]
const TIMBER: Array[StringName] = [&"board", &"picket", &"rail", &"shed"]
const RAKED := &"leaves"      # the piles in the yards, in autumn
const FLAT := 0.08            # metres: paper as thin as that is gone when it has burnt


class Lot:
	var place: Rect2
	var runs := []        # [points, corners, from, to, stuff, mesh, colours]
	var packed := []      # or, for a thing with a mesh to itself, the shape of that: [bytes, how many they were]
	var pieces: Array[Piece] = []
	var cut: Array[Piece] = []   # the worker's own, until it is done: nobody else looks at it
	var task := -1        # it is being cut up on a worker
	var on: Variant       # not a building but a thing with a mesh to itself: a bench, a shelf, the yards of a block
	var mesh: Mesh        # that mesh: a worker asks no node
	var paints := {}      # and what its colours stand for


class Piece:
	var stuff: StringName
	var points := PackedVector3Array()   # three for each triangle
	var tints := PackedColorArray()      # only of cloth, which burns away
	var spans := []                      # and where it is drawn: [mesh, first corner, corners]
	var arrays := []
	var mesh: ArrayMesh
	var box: AABB
	var own := false                     # of a thing with a mesh to itself, and not of a building
	var on: Variant                      # that thing, or what is left of it: seasons take theirs away
	var asked := false


var pieces := 0             # how many stand there now, for a test
var _lots := {}             # name -> Lot, while the town is built
var _squares := {}          # Vector2i -> [Lot]
var _cutting: Array[Lot] = []
var _beds := {}             # Vector2i -> [[kind, planting, asked]]
var _wishes := []           # [place, metres] of fires near a lot that is still being cut
var _queue := []            # [metres from the fire, what]: a Piece, or a plant's entry
var _forms := {}            # [kind, variant] -> what its solids are made from
var _bare: Array[CollisionShape3D] = []   # crowns that have no leaves in winter
var _raked: Array[CollisionShape3D] = []
var _season := 0            # summer, spring, autumn, winter


# Before the buildings go up.
func setup(lots: Array) -> void:
	set_physics_process(false)
	Stock.burnt.clear()
	Paints.drawn.clear()
	Paints.building = true
	for lot: Dictionary in lots:
		var here := Lot.new()
		here.place = lot.rect
		_lots[lot.id] = here
		_file(here)


func _file(lot: Lot) -> void:
	var lo := Vector2i((lot.place.position / SQUARE).floor())
	var hi := Vector2i((lot.place.end / SQUARE).floor())
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			_squares.get_or_add(Vector2i(x, y), []).append(lot)


# Two batches full of buildings, just baked. They keep only their points and corners here.
func take(batches: Array) -> void:
	for batch: RefCounted in batches:
		for i: int in batch.marks.size():
			var mark: Array = batch.marks[i]
			var end: int = batch.marks[i + 1][0] if i + 1 < batch.marks.size() else batch._indices.size()
			if mark[2] == &"" or end == mark[0] or not _lots.has(mark[1]):
				continue
			var tints := PackedColorArray()
			if mark[2] in GOES:
				for c in range(mark[0], end):
					tints.append(batch._colors[batch._indices[c]])
			_lots[mark[1]].runs.append([batch._points, batch._indices, mark[0], end, mark[2], batch.mesh, tints])


func _plant(kind: StringName, planting: Array) -> void:
	var bed := Vector2i((Vector2(planting[0].x, planting[0].z) / BED).floor())
	_beds.get_or_add(bed, []).append([kind, planting, false])


# Once everything has been planted, and before whoever lives there clears the list.
func plant() -> void:
	for kind: StringName in Stock.rooted:
		if not (kind in EVERGREEN or kind in LEAFY or kind in TIMBER or kind == RAKED):
			continue
		for planting: Array in Stock.rooted[kind]:
			_plant(kind, planting)


# Once all has been built. `walls`: the bodies that stand in for all this.
func open(walls: Array) -> void:
	var builders := _furnish()
	Paints.drawn.clear()
	Paints.building = false
	for body: StaticBody3D in get_tree().root.find_children("*", "StaticBody3D", true, false):
		var drawn: MeshInstance3D = body.get_meta(&"prop") as MeshInstance3D if body.has_meta(&"prop") else null
		var unseen := drawn != null and drawn.has_meta(&"no_ink") and not drawn.visible    # the garden of 742 draws that one again
		if unseen:
			body.collision_layer &= ~Layers.FUEL
		if not body.collision_layer & Layers.HAND_WORLD:
			continue
		if body in walls or unseen or builders.has(_top(body)) and Fuel.name_on(body) == "unknown":
			body.set_meta(&"stands_in", true)
		else:
			body.collision_layer |= Layers.FUEL
	Fire.blaze.meets &= ~Layers.HAND_WORLD
	Fire.blaze.near.append(near)


# What else the town has built, whoever built it: all that is painted by its corners, in colours that have
# names. Returns whose bodies then only stand in for something.
func _furnish() -> Dictionary:
	var builders := {}
	var twins := {}
	var things: Array[Lot] = []
	for mesh: MeshInstance3D in get_parent().find_children("*", "MeshInstance3D", true, false):
		if not Paints.drawn.has(mesh.mesh) or mesh.has_meta(&"extras"):   # that one has a body of its own
			continue
		var by: Node = mesh.get_parent()
		while by.get_script() == null and not by.has_meta(&"made_by"):
			by = by.get_parent()
		var thing := Lot.new()
		thing.paints = Paints.of(by.get_meta(&"made_by") if by.has_meta(&"made_by") else by.get_script())
		if not thing.paints[&"tints"].any(func(paint: Array) -> bool: return paint[1] and Fuel.TABLE[String(paint[1])].has("catches")):
			continue   # nothing of it can burn
		var box := mesh.global_transform * mesh.mesh.get_aabb()
		thing.runs = [null]
		thing.packed = Paints.drawn[mesh.mesh]
		if twins.has(mesh.mesh):   # cloth and paper are taken out of a mesh as they burn away: out of this one only
			mesh.mesh = mesh.mesh.duplicate()
		twins[mesh.mesh] = true
		thing.on = mesh
		thing.mesh = mesh.mesh
		thing.place = Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		_file(thing)
		things.append(thing)
		builders[_top(mesh)] = true
	# Most of it no fire ever comes near. Packed it is a sixth as big.
	var pack := func(i: int) -> void:
		var shape := var_to_bytes(things[i].packed)
		things[i].packed = [shape.compress(FileAccess.COMPRESSION_ZSTD), shape.size()]
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(pack, things.size(), -1, true))
	return builders


# Whoever of the town's builders this belongs to.
func _top(node: Node) -> Node:
	while node.get_parent() and node.get_parent() != get_parent():
		node = node.get_parent()
	return node


# In winter there is nothing on most trees to burn but their twigs, and nobody rakes leaves but in autumn.
func dress(season: int) -> void:
	_season = season
	for crown in _bare:
		crown.disabled = season == 3
	for pile in _raked:
		pile.disabled = season != 2


# A fire at `at` may soon reach what is this near to it.
func near(at: Vector3, reach: float) -> void:
	var here := Vector2(at.x, at.z)
	var far := reach + 4.0
	var lo := Vector2i(((here - Vector2.ONE * far) / SQUARE).floor())
	var hi := Vector2i(((here + Vector2.ONE * far) / SQUARE).floor())
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for lot: Lot in _squares.get(Vector2i(x, y), []):
				if lot.runs.is_empty() or not lot.place.grow(far).has_point(here):
					continue
				if lot.pieces.is_empty():
					_wishes.append([at, reach])
					if lot not in _cutting:
						_cutting.append(lot)
					set_physics_process(true)
				else:
					_ask(lot, at, reach)
	far = reach + CROWN
	lo = Vector2i(((here - Vector2.ONE * far) / BED).floor())
	hi = Vector2i(((here + Vector2.ONE * far) / BED).floor())
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for plant: Array in _beds.get(Vector2i(x, y), []):
				if plant[2]:
					continue
				var foot: Vector3 = plant[1][0]
				var wide: float = 1.5 if plant[0] in TIMBER else Stock.plant(plant[0], plant[1][4]).canopy * (plant[1][3] as Basis).x.length()
				var gap := here.distance_to(Vector2(foot.x, foot.z)) - wide
				if gap < reach:
					plant[2] = true
					_queue.append([gap, plant])
	if not _queue.is_empty():
		set_physics_process(true)


func _ask(lot: Lot, at: Vector3, reach: float) -> void:
	if lot.mesh:
		if not is_instance_valid(lot.on) or not lot.on.is_visible_in_tree():   # its season is over
			return
		at = lot.on.global_transform.affine_inverse() * at
	for piece in lot.pieces:
		if piece.asked:
			continue
		var gap := at - at.clamp(piece.box.position, piece.box.end)
		if gap.length_squared() < reach * reach:
			piece.asked = true
			_queue.append([gap.length(), piece])


func _exit_tree() -> void:
	if not _cutting.is_empty() and _cutting[0].task >= 0:
		WorkerThreadPool.wait_for_task_completion(_cutting[0].task)
		_cutting[0].task = -1


# One piece a step, the nearest first.
func _physics_process(_dt: float) -> void:
	if not _cutting.is_empty():   # one at a time
		var lot := _cutting[0]
		if lot.task < 0:
			lot.task = WorkerThreadPool.add_task(_cut.bind(lot))
		elif WorkerThreadPool.is_task_completed(lot.task):
			WorkerThreadPool.wait_for_task_completion(lot.task)
			_cutting.remove_at(0)
			lot.pieces = lot.cut
			lot.packed = []
			lot.runs = [] if lot.pieces.is_empty() else [null]   # they are in the pieces now
			for wish: Array in _wishes:
				if lot.place.grow(wish[1] + 4.0).has_point(Vector2(wish[0].x, wish[0].z)):
					_ask(lot, wish[0], wish[1])
	if _cutting.is_empty():
		_wishes.clear()
	if _queue.is_empty():
		set_physics_process(not _cutting.is_empty())
		return
	var next := 0
	for i in _queue.size():
		if _queue[i][0] < _queue[next][0]:
			next = i
	var what: Variant = _queue[next][1]
	_queue.remove_at(next)
	if what is Piece:
		_join(what)
	else:
		_root(what[0], what[1])


# --- buildings ---

# On a worker: every triangle of the lot goes to the piece of its place and its stuff.
static func _cut(lot: Lot) -> void:
	var bins := {}
	for run: Array in _sort_out(lot) if lot.mesh else lot.runs:
		var points: PackedVector3Array = run[0]
		var corners: PackedInt32Array = run[1]
		var stuff: StringName = run[4]
		var cloth := stuff in GOES
		if not Fuel.TABLE[String(stuff)].has("catches"):
			stuff = &"plaster"    # no fire can live on it: one solid does for all of them
		for c in range(run[2], run[3], 3):
			var a := points[corners[c]]
			var b := points[corners[c + 1]]
			var d := points[corners[c + 2]]
			if lot.mesh and (b - a).cross(d - a).length_squared() < 4.0 * SPECK * SPECK:
				continue
			var key := [stuff, floori((a.x + b.x + d.x) / (3.0 * PIECE)), floori((a.z + b.z + d.z) / (3.0 * PIECE))]
			var piece: Piece = bins.get(key)
			if piece == null:
				piece = Piece.new()
				piece.stuff = stuff
				bins[key] = piece
			piece.points.append(a)
			piece.points.append(b)
			piece.points.append(d)
			if cloth:
				for k in 3:
					piece.tints.append(run[6][c - run[2] + k])
				if not piece.spans.is_empty() and piece.spans[-1][0] == run[5] and piece.spans[-1][1] + piece.spans[-1][2].size() == c:
					piece.spans[-1][2].append_array(corners.slice(c, c + 3))
				else:
					piece.spans.append([run[5], c, corners.slice(c, c + 3)])
	var whole: Array[Piece] = []
	for piece: Piece in bins.values():
		_split(piece, PIECE * 0.5, whole)
	for piece in whole:
		piece.own = lot.mesh != null
		piece.on = lot.on
		_finish(piece)
	lot.cut = whole


# A thing with a mesh to itself says what it is made of only by its colours. What has no name cannot burn.
static func _sort_out(lot: Lot) -> Array:
	var shape: Array = bytes_to_var(lot.packed[0].decompress(lot.packed[1], FileAccess.COMPRESSION_ZSTD))
	var points: PackedVector3Array = shape[0]
	var corners: PackedInt32Array = shape[1]
	var colours: PackedColorArray = shape[2]
	var paints := lot.paints.duplicate()   # others may be asking it now
	var runs := []
	var from := 0
	var stuff := &""
	for c in range(0, corners.size() + 1, 3):
		var next := Paints.stuff_of(colours[corners[c]], paints, &"plaster") if c < corners.size() else &""
		if next != stuff and c > from:
			var tints := PackedColorArray()
			if stuff in GOES:
				for k in range(from, c):
					tints.append(colours[corners[k]])
			runs.append([points, corners, from, c, stuff, lot.mesh, tints])
			from = c
		stuff = next
	return runs


# A room full of shelves has too many triangles in one square.
static func _split(piece: Piece, size: float, into: Array[Piece]) -> void:
	if piece.points.size() <= MOST or size < SMALLEST or piece.stuff in GOES:
		into.append(piece)
		return
	var bins := {}
	for i in range(0, piece.points.size(), 3):
		var middle := (piece.points[i] + piece.points[i + 1] + piece.points[i + 2]) / 3.0
		var key := Vector3i((middle / size).floor())
		var part: Piece = bins.get(key)
		if part == null:
			part = Piece.new()
			part.stuff = piece.stuff
			bins[key] = part
		part.points.append(piece.points[i])
		part.points.append(piece.points[i + 1])
		part.points.append(piece.points[i + 2])
	for part: Piece in bins.values():
		_split(part, size * 0.5, into)


static func _finish(piece: Piece) -> void:
	var normals := PackedVector3Array()
	piece.box = AABB(piece.points[0], Vector3.ZERO)
	for i in range(0, piece.points.size(), 3):
		var a := piece.points[i]
		var b := piece.points[i + 1]
		var c := piece.points[i + 2]
		piece.box = piece.box.expand(a).expand(b).expand(c)
		var out := (c - a).cross(b - a).normalized()
		normals.append(out)
		normals.append(out)
		normals.append(out)
	piece.arrays.resize(Mesh.ARRAY_MAX)
	piece.arrays[Mesh.ARRAY_VERTEX] = piece.points
	piece.arrays[Mesh.ARRAY_NORMAL] = normals
	if not piece.tints.is_empty():
		piece.arrays[Mesh.ARRAY_COLOR] = piece.tints


func _join(piece: Piece) -> void:
	if piece.own and not is_instance_valid(piece.on):   # it was taken away meanwhile
		return
	var on: Node3D = piece.on if piece.own else self
	piece.mesh = ArrayMesh.new()
	piece.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, piece.arrays)
	piece.arrays = []
	var drawn := _drawn(piece.mesh, piece.stuff, Transform3D.IDENTITY, on)
	if piece.own:   # as the mesh that drew it: a shelf in a shop throws no shadow and is not seen from the hills
		for key: StringName in [&"cast_shadow", &"visibility_range_end", &"visibility_range_end_margin", &"visibility_range_fade_mode"]:
			drawn.set(key, on.get(key))
	if piece.stuff in GOES:
		if piece.stuff != &"paper" or piece.box.size.y < FLAT:   # an awning slants, leaves lie in a heap, and the news on a path
			drawn.set_meta(&"hangs", true)
		drawn.material_override = on.get_active_material(0) if piece.own else get_parent().shells.paint
		for span: Array in piece.spans:
			Sheets.note(drawn, span[0], 0, span[1], span[2])
	var form := ConcavePolygonShape3D.new()
	form.backface_collision = true
	form.set_faces(piece.points)
	var body := _solid(drawn, piece.stuff)
	_stand(body, form, Transform3D.IDENTITY)
	on.add_child(body)
	piece.points = PackedVector3Array()
	piece.spans = []


# What the town draws of it is part of a bigger mesh. This one stays unseen, and is there to be measured,
# blackened over, and drawn by itself once it burns away.
func _drawn(mesh: Mesh, stuff: StringName, at := Transform3D.IDENTITY, on: Node3D = self) -> MeshInstance3D:
	var drawn := MeshInstance3D.new()
	drawn.mesh = mesh
	drawn.transform = at
	for mark: StringName in [&"no_ink", &"batched", &"sunlit"]:
		drawn.set_meta(mark, true)
	drawn.set_meta(&"fuel", String(stuff))
	on.add_child(drawn)
	RenderingServer.instance_set_base(drawn.get_instance(), RID())
	return drawn


func _solid(drawn: MeshInstance3D, stuff: StringName) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.FUEL
	body.collision_mask = 0
	body.set_meta(&"prop", drawn)
	body.set_meta(&"burns", String(stuff))
	pieces += 1
	return body


static func _stand(body: StaticBody3D, form: Shape3D, at: Transform3D, stuff := &"") -> CollisionShape3D:
	var solid := CollisionShape3D.new()
	solid.shape = form
	solid.transform = at
	if stuff:
		solid.set_meta(&"burns", String(stuff))
	body.add_child(solid)
	return solid


# --- plants and fences ---

func _root(kind: StringName, planting: Array) -> void:
	var at := Transform3D(planting[3], planting[0])
	var key := [kind, planting[4]]
	if not _forms.has(key):
		_forms[key] = _form(kind, planting[4])
	var form: Dictionary = _forms[key]
	var drawn := _drawn(form.mesh, form.stuff, at)
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # its shadow is another's (planter.gd)
	var body := _solid(drawn, form.stuff)
	body.transform = Transform3D(at.basis.orthonormalized(), at.origin)
	var scale := at.basis.get_scale()
	if kind in TIMBER:
		var box := BoxShape3D.new()
		box.size = (form.box.size * scale).max(Vector3.ONE * 0.02)
		_stand(body, box, Transform3D(Basis.IDENTITY, form.box.get_center() * scale))
	else:
		if form.trunk > 0.0:
			var trunk := CylinderShape3D.new()
			trunk.radius = form.trunk * scale.x * 1.35   # wider than the post that stands in for it
			trunk.height = form.stem * scale.y
			_stand(body, trunk, Transform3D(Basis.IDENTITY, Vector3.UP * trunk.height * 0.5), &"wood")
			body.set_meta(&"stem", Vector2(trunk.radius + 0.05, trunk.height))
		var crown := ConvexPolygonShape3D.new()
		var points: PackedVector3Array = form.crown
		crown.points = Transform3D(Basis.from_scale(scale), Vector3.ZERO) * points
		var solid := _stand(body, crown, Transform3D.IDENTITY, form.stuff)
		if kind in LEAFY:
			_bare.append(solid)
			solid.disabled = _season == 3
		elif kind == RAKED:
			_raked.append(solid)
			solid.disabled = _season != 2
		if planting.size() > 6:
			_note(drawn, kind, planting)
	add_child(body)


# Where the town draws this plant (planter.gd): one of many copies near the eye, and a stretch of a bigger
# mesh far off. When its leaves begin to go it is taken out of both, and drawn by itself.
func _note(drawn: MeshInstance3D, kind: StringName, planting: Array) -> void:
	drawn.set_meta(&"copy_of", [planting[5], planting[6]])
	drawn.set_meta(&"drawn_in", [])
	if planting.size() > 7:
		var plain: PackedVector3Array = Transform3D(Basis.IDENTITY, Vector3.ONE * planting[9]) * (Stock.plant(kind, planting[4]).plain[5] as PackedVector3Array)
		Sheets.note(drawn, planting[7], 0, planting[8], PackedInt32Array(Array(plain.to_byte_array().to_float32_array())))
	var traits := Planter._traits(planting[2])
	traits.b = 1.0 if kind in Stock.SMALL else 0.25 if kind in Stock.EARLY else 0.0
	drawn.set_meta(&"burnt_paint", Stock.burnt_paint(traits))


# Worked out once for each kind that a fire has come near: the hull of its leaves, and its stem.
static func _form(kind: StringName, variant: int) -> Dictionary:
	var plant := Stock.plant(kind, variant)
	if kind in TIMBER:
		var plain: Array = plant.plain
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = plain[0]
		arrays[Mesh.ARRAY_NORMAL] = plain[1]
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(Array((plain[5] as PackedVector3Array).to_byte_array().to_float32_array()))
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return {mesh = mesh, box = mesh.get_aabb(), stuff = &"wood"}
	var drawn: Array = plant.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = plant.plain[0] if plant.has("plain") else drawn[Mesh.ARRAY_VERTEX]
	var paints: PackedColorArray = plant.plain[2] if plant.has("plain") else drawn[Mesh.ARRAY_COLOR]
	var leaves := PackedVector3Array()
	var low := INF
	for i in points.size():
		if paints[i].a < 0.3:
			leaves.append(points[i])
			low = minf(low, points[i].y)
	if leaves.is_empty():
		leaves = points
		low = 0.0
	var hull := PackedVector3Array()
	for i in 48:   # the outermost leaf each way is enough for a ball of them
		var y := 1.0 - 2.0 * (i + 0.5) / 48.0
		var way := Vector3(cos(i * 2.39996) * sqrt(1.0 - y * y), y, sin(i * 2.39996) * sqrt(1.0 - y * y))
		var best := leaves[0]
		for leaf in leaves:
			if leaf.dot(way) > best.dot(way):
				best = leaf
		if not hull.has(best):
			hull.append(best)
	return {mesh = plant.mesh, crown = hull, trunk = plant.trunk if low > 0.3 else 0.0, stem = low + 0.3,
			stuff = &"leaves" if kind == RAKED else &"foliage"}
