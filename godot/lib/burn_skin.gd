# What fire and water have done to one thing, kept in small patches of its surface. A patch is made when
# heat or water first reaches it, and only there: a wall with one scorched corner has two or three. It
# remembers how hot it is, how wet, how much of it is left to burn and how black it is.
#
# The patches lie in the thing's own frame, so its damage goes where it goes, and two chairs cut from one
# mesh burn apart. What they say is drawn from a small picture with one dot for each patch, laid over the
# thing by its place and not by its corners (shaders/burn.gdshaderinc): a wall is two triangles, and most
# things have no room for a picture of their own. Hard things blacken under a second, burnt copy of their
# mesh. Paper is drawn with a shader that also leaves out what is gone, and its shape for hands and for
# the floor shrinks to what is left. Cloth keeps its patches on its own weave: burn_weave.gd.
extends RefCounted

const Fuel := preload("res://lib/fuel.gd")
const Flame := preload("res://lib/flame.gd")
const Sheets := preload("res://lib/sheets.gd")
const CHAR := preload("res://shaders/char.gdshader")
const CHAR_SUNLIT := preload("res://shaders/char_sunlit.gdshader")
const SHEET := preload("res://shaders/burnt_sheet.gdshader")
const INK := preload("res://shaders/burnt_ink.gdshader")
const LINES := preload("res://shaders/burnt_line.gdshader")

const SCALDS := 80.0       # kelvin above the air: where water boils
const DRIES := 0.0008      # litres a square metre loses to the air each second
const HOTTEST := 1100.0
const CHARS := 180.0       # kelvin above the air where a surface starts to brown
const SOOTS := 14.0        # seconds of flame that blacken something that cannot burn
const SMUTS := 8.0         # kilowatts a square metre: less than that is only warmth from the side
const FINE := 0.05         # metres: the smallest patch
const COARSE := 0.2        # the largest on a thing in a room
const MOST := 16384        # dots in one picture
const LEFT := 0.12         # when this share of a sheet is left, the rest goes with it
const CROWD := 120.0       # kilowatts a square metre: however many flames lick at one patch, it takes in no more
const HEAVY := 3.0         # kilograms: a cardboard box as heavy as this is full of something


class Cell:
	var skin: RefCounted
	var key: Vector3i
	var stuff: Fuel.Stuff
	var place: Vector3       # the spot last heated, and the way it faces, in the skin's frame
	var out: Vector3
	var met: Vector3         # where that heat struck it: at the edge of a sheet, not the same place
	var hot := 0.0           # kelvin above the air, at its hottest spot
	var spot := 0.0          # metres from the middle of that spot to its edge
	var film := 0.0          # litres of water on a square metre
	var free := 0.0          # as much of that as is in nobody's book: rain, or what it was dipped in
	var fuel := 1.0          # 1 whole .. 0 burnt out
	var char := 0.0          # 0 clean .. 1 black
	var flame: Flame         # while it burns
	var grown := 0.0         # how much of the patch burns: a lighter lights a corner of it
	var told := 0.0          # when all this was last worked out
	var rained := -2000000   # the millisecond in which rain, or the rain that lay there, was last counted on it
	var room := CROWD * 2.0  # kilojoules it can still take in just now
	var shone := -100.0      # when a fire's glow last fell on it (lib/blaze.gd _glow)
	var beside := []         # the patch next to it in each of eight directions, once found. false: nothing there
	var cools := false       # the Blaze is watching it cool or dry
	var fresh := false       # to be painted again

	func where() -> Vector3:
		return skin.place_of(self)

	func facing() -> Vector3:
		return skin.facing_of(self)

	# Whether it can burn still: not ash, not stone.
	func ready() -> bool:
		return flame == null and stuff.burns and fuel > 0.0

	# Bring it up to now: it has cooled and dried since it was last looked at.
	func settle(now: float) -> void:
		var dt := now - told
		if dt <= 0.0:
			return
		told = now
		room = minf(room + CROWD * dt, CROWD * 2.0)
		if hot > 0.0:
			hot *= exp(-Fuel.AIR * dt / stuff.heats)
			if hot < 1.0 and dt > 0.2:   # nobody heats it any more: what warms it slowly does so a little each step
				hot = 0.0
				spot = 0.0
		if film > 0.0:
			_dry(minf(film, DRIES * dt))

	# `flux` kilowatts a square metre fall on it for some seconds, on a spot `across` metres in radius.
	# While it is wet the heat goes into the water. `quick`: how much faster than that it warms. A flame
	# crosses a small patch sooner than a big one. Returns whether it has now got hot enough to burn.
	func heat(flux: float, seconds: float, across: float, now: float, fierce := false, quick := 1.0) -> bool:
		settle(now)
		if not fierce:
			seconds = minf(seconds, room / maxf(flux, 0.001))
			room -= flux * seconds
		seconds *= quick
		if seconds <= 0.0 or flux <= 0.0 or skin.drenched(flux * seconds * skin.patch):
			return false
		if film > 0.0:
			var energy := flux * seconds
			var warms := maxf(0.0, (SCALDS - hot) * stuff.heats)
			if energy <= warms:
				hot += energy / stuff.heats
				return false
			hot = maxf(hot, SCALDS)
			var boiled := minf(film, (energy - warms) / stuff.boils)
			_dry(boiled)
			if film > 0.0:
				return false
			seconds *= 1.0 - (warms + boiled * stuff.boils) / energy
		hot = minf(HOTTEST, hot + flux / Fuel.AIR * (1.0 - exp(-Fuel.AIR * seconds / stuff.heats)))
		if flame:
			return false
		spot = maxf(spot, minf(across, skin.step * 0.6))
		var reached := minf(1.0, 2.0 * spot / skin.step)
		reached *= reached
		if stuff.burns and hot > CHARS:
			blacken(reached * seconds * (hot - CHARS) / 300.0 / (stuff.lasts * 0.06))
		elif flux > SMUTS and (not stuff.burns or char < 0.25):   # soot
			blacken(reached * seconds * minf(1.0, flux / 30.0) / SOOTS)
		return hot >= stuff.catches and ready()

	func blacken(more: float) -> void:
		if more > 0.0 and char < stuff.takes:
			char = minf(stuff.takes, char + more)
			skin.repaint(self)

	# It is offered `most` litres. It boils off what cools it, keeps what it can hold and returns how
	# much it took. `counted`: false for water that is in nobody's book. `keeps`: false where the water lies
	# as a puddle.
	func soak(most: float, now: float, counted := true, keeps := true) -> float:
		settle(now)
		var boiled := minf(most, maxf(0.0, hot - 60.0) * stuff.heats / stuff.boils * skin.patch)
		if boiled > 0.0:
			hot -= boiled * stuff.boils / (stuff.heats * skin.patch)
			if counted:
				WaterDrain.record_evaporation(boiled)
		var kept := minf(most - boiled, maxf(0.0, stuff.holds - film) * skin.patch) if keeps else 0.0
		film += kept / skin.patch
		if counted:
			WaterDrain.soaked_litres += kept
		else:
			free += kept / skin.patch
		if boiled > 0.0 or kept > 0.0:
			skin.repaint(self)
		return boiled + kept

	func _dry(by: float) -> void:
		var was := _dampness()
		if film - by < 1e-7:
			by = film
		film -= by
		var counted: float = maxf(0.0, by - free) * skin.patch
		free = maxf(0.0, free - by)
		if counted > 0.0:
			WaterDrain.record_evaporation(counted)
			WaterDrain.soaked_litres -= counted
		if (skin.eaten or skin.leafy) and _dampness() != was:   # what only blackens looks the same wet
			skin.repaint(self)

	func _dampness() -> int:   # in as many steps as anyone sees
		return ceili(film / stuff.holds * 12.0)


static var _probe := PhysicsRayQueryParameters3D.new()

var body: Node3D          # what a ray meets
var shape := -1           # the one shape of it this skin is for, where a body stands for many things
var many := false
var woven := false        # it says itself what lies beside a patch: a poster, or a cloth (burn_weave.gd)
var shifts := false       # and what lies there comes and goes: leaves (burn_leaves.gd)
var frame: Node3D         # what the patches are measured in
var thing: Holdable       # the loose thing, door or drawer it is, or null
var house: Node           # for what must be hidden with its room
var cells := {}           # Vector3i -> Cell
var step := COARSE        # metres across a patch
var patch := 0.04         # square metres of one
var lasts := 1.0          # how much longer than the table says it burns, being thicker
var eaten := false        # it burns away
var leafy := false        # a plant: its leaves burn away, and it stays
var spent := 0            # patches that are gone
var burning := 0          # patches that burn
var seen_at: Transform3D  # where it was last step, while it burns (blaze.gd)
var moves := false
var sheds := false        # it is made of something that cannot burn: water runs off it
var bridges := false      # its body is a hull, which bridges the gaps between a chair's legs (trace)
var box: AABB

var _from: Vector3        # the picture's corner, a dot's size, how many dots, and along which side the
var _size: Vector3        # thing is so thin that its two faces are two layers (or, burning away, one)
var _grid: Vector3i
var _thin: Vector3
var _rim := 0             # 1: a sheet, whose edges are part of its outer squares
var _bytes := PackedByteArray()
var _map: ImageTexture
var _fresh: Array[Cell] = []
var _meshes: Array[MeshInstance3D] = []
var _dressed := []        # what was changed to show it, to put back
var _own: Array[RID] = []
var _off: Array[Node] = []   # its bodies, once it has burnt away
var _struck: MeshInstance3D  # the part of it a look has just met: what a new patch is made of


func wrap(on: Node3D, which := -1, app: Node = null) -> void:
	body = on
	shape = which
	many = which >= 0
	house = app.get("house") if app else null
	thing = Holdable.of(on)
	frame = on
	if on is CollisionObject3D:
		_own = [on.get_rid()]
	_measure()


# It hangs on nothing that moves.
func fixed() -> bool:
	return thing == null and body is StaticBody3D and not body is AnimatableBody3D


# The bodies that a patch's own flame does not heat: it stands on them, and creeps over them instead.
func own(_cell: Cell) -> Array[RID]:
	return _own


# Whether it has moved since the last step.
func stir() -> bool:
	var at := frame.global_transform
	moves = at != seen_at
	seen_at = at
	return moves


# A paper towel and a bath towel keep their own count of the water in them. Heat goes into that first.
# Returns whether there was some.
func drenched(kilojoules := 0.0) -> bool:
	if not thing is PaperTowel or thing.soaked <= 0.002:
		return false
	thing.soaked -= minf(thing.soaked, kilojoules / Fuel.BOILS)
	return true


# How much of the water it can hold is on a patch as fire first comes to it: a thing remembers for a while
# where it touched water. 0 to 1.
func damp(cell: Cell) -> float:
	return 1.0 if thing is Carried and thing.wet_at(place_of(cell)) else 0.0


# How big a flame one of its patches makes. `cover`: how much of the patch has fuel on it.
func size(f: Flame, cover := 1.0) -> void:
	var across := step * sqrt(cover)
	f.cover = cover
	f.wide = across * 0.9
	f.power = f.cell.stuff.gives * patch * cover
	f.tall = maxf(0.06, 0.235 * pow(f.power, 0.4) - 1.02 * across)


# A patch has burnt for some seconds more: `fuel` is what is left of it.
func burn(cell: Cell, dt: float) -> void:
	cell.fuel -= dt * cell.grown / (cell.stuff.lasts * lasts)


# Whether a hand that holds it still has some of it to hold.
func in_grip(hand: XRController3D) -> bool:
	return thing.reach(hand.global_transform * Hands.GRIP) < thing.within + 0.04


func _measure() -> void:
	var root: Node = null
	if thing:
		root = thing.seen()
	elif body.has_meta(&"prop"):
		root = body.get_meta(&"prop")
	if shape >= 0:   # one shape of many: its own node is its frame
		frame = body.shape_owner_get_owner(body.shape_find_owner(shape))
		box = _shape_box(frame.shape)
	elif thing is Carried:
		box = thing.box
	elif root is MeshInstance3D and root.mesh:
		box = body.global_transform.affine_inverse() * root.global_transform * root.mesh.get_aabb()
	else:
		box = _shapes_box()
	if shape < 0:
		if root is MeshInstance3D:
			_meshes.append(root)
		if thing is Carried and root:   # parts that ride on it and have no body of their own
			_gather(root)
	var stuff := Fuel.on(body, shape)
	sheds = not stuff.burns
	var sides := [box.size.x, box.size.y, box.size.z]
	sides.sort()
	bridges = thing is Carried and sides[0] > 0.03
	# Paper and cloth burn away where they are a thing by themselves, or hang there thin. A bed, a book in its
	# row, and a box too heavy to be empty only blacken.
	eaten = stuff.eaten and not _meshes.is_empty()
	if eaten and thing is Carried:
		eaten = thing.body.mass < HEAVY and (stuff.name != "cloth" or sides[0] < 0.15)
	elif eaten:
		eaten = fixed() and Sheets.burns_away(_meshes[0])
		woven = eaten
	leafy = not _meshes.is_empty() and _meshes[0].has_meta(&"burnt_paint")
	lasts = clampf(sides[0] / stuff.thick, 1.0, 2.5 if stuff.eaten else 4.0) if stuff.burns else 1.0
	step = clampf(sides[2] / 6.0, FINE, COARSE if sides[2] < 4.0 else (0.25 if sides[2] < 9.0 else 0.4))
	if leafy:   # it burns by the bough
		step = clampf(sides[2] / 5.0, 0.3, 0.9)
	_lay_out()
	while _grid.x * _grid.y * _grid.z > MOST:
		step *= 1.25
		_lay_out()
	patch = step * minf(step, sides[1] + sides[0])
	_rim = 1 if eaten and _thin.length_squared() == 1.0 else 0
	woven = woven and _rim == 1   # a heap or a slanting awning is no sheet: fire feels its way over it


func _lay_out() -> void:
	for a in 3:
		var side := box.size[a]
		if side < step * 1.5:
			_thin[a] = 1.0
			_grid[a] = 1 if eaten else 2
			_size[a] = maxf(side, 0.001)
			_from[a] = box.position[a] - _size[a] * 0.5
		else:   # a dot of air at each end: what a face there is painted with
			_thin[a] = 0.0
			_grid[a] = ceili(side / step - 0.001) + 2
			_size[a] = side / (_grid[a] - 2)
			_from[a] = box.position[a] - _size[a]


func _gather(node: Node) -> void:
	for child in node.get_children():
		if child is Holdable or child.has_meta(&"carried") or child is CollisionObject3D or child is Vessel:
			continue
		if child is MeshInstance3D and child.mesh and not child.get_meta(&"no_ink", false) and not _is_line(child) \
				and not child.get_children().any(func(n: Node) -> bool: return n is Holdable):
			_meshes.append(child)
		_gather(child)


static func _is_line(mesh: MeshInstance3D) -> bool:
	return mesh.name == &"Lines" or String(mesh.name).begins_with("Ink")


func _shapes_box() -> AABB:
	var all := AABB()
	for owner_id in body.get_shape_owners() if body is CollisionObject3D else []:
		var at: Transform3D = body.shape_owner_get_transform(owner_id)
		for i in body.shape_owner_get_shape_count(owner_id):
			var one: AABB = at * _shape_box(body.shape_owner_get_shape(owner_id, i))
			all = all.merge(one) if all.has_volume() else one
	return all


static func _shape_box(form: Shape3D) -> AABB:
	if form is BoxShape3D:
		return AABB(form.size * -0.5, form.size)
	if form is CylinderShape3D or form is CapsuleShape3D:
		return AABB(Vector3(-form.radius, form.height * -0.5, -form.radius), Vector3(form.radius * 2.0, form.height, form.radius * 2.0))
	var points: PackedVector3Array = form.points if form is ConvexPolygonShape3D else form.get_faces() if form is ConcavePolygonShape3D else PackedVector3Array()
	if points.is_empty():
		return AABB(Vector3.ONE * -0.1, Vector3.ONE * 0.2)
	var all := AABB(points[0], Vector3.ZERO)
	for p in points:
		all = all.expand(p)
	return all


# Whether what it was the skin of is still there: not freed, not in pieces, not taken out of the world.
func stands() -> bool:
	return is_instance_valid(body) and body.is_inside_tree() and body.process_mode != Node.PROCESS_MODE_DISABLED and is_instance_valid(frame)


func place_of(cell: Cell) -> Vector3:
	return frame.global_transform * cell.place


func facing_of(cell: Cell) -> Vector3:
	return (frame.global_basis * cell.out).normalized()


# The patch at a place in the world, facing that way. It is made now if it is new, unless `make` is false.
func cell_at(at: Vector3, normal: Vector3, make := true) -> Cell:
	var to_local := frame.global_transform.affine_inverse()
	var p := to_local * at
	var n := (to_local.basis * normal).normalized()
	var q := (p + n * _size * 0.5 - _from) / _size
	var key := Vector3i.ZERO
	for a in 3:
		if _thin[a] == 0.0:
			key[a] = clampi(floori(q[a]), _rim, _grid[a] - 1 - _rim)
		elif _grid[a] == 2 and n[a] >= 0.0:
			key[a] = 1
	var cell: Cell = cells.get(key)
	if cell == null and make:
		cell = Cell.new()
		cell.skin = self
		cell.key = key
		cell.stuff = Fuel.of(Fuel.of_part(_struck, thing)) if _struck and _struck != _meshes[0] else Fuel.on(body, shape, at)
		_put(cell, p, n)
		cells[key] = cell
	return cell


# Lit at its edge, a sheet burns on its face, or it could not creep on.
func _put(cell: Cell, at: Vector3, out: Vector3) -> void:
	cell.met = at
	if _rim and absf(out.dot(_thin)) < 0.5:
		at = (at - out * _size * 0.5) * (Vector3.ONE - _thin) + (box.position + box.size) * _thin
		out = _thin
	cell.place = at
	cell.out = out


# Where a line first meets what is drawn of it. Puts the place and the way it faces into `hit`, and returns
# whether there is one.
func trace(from: Vector3, to: Vector3, hit: Dictionary) -> bool:
	var nearest := INF
	for mesh in _meshes:
		if not is_instance_valid(mesh) or mesh.mesh == null or not mesh.visible:
			continue
		var faces := mesh.mesh.generate_triangle_mesh()   # the mesh keeps it: made once
		if faces == null:
			continue
		var to_mesh := mesh.global_transform.affine_inverse()
		var met := faces.intersect_segment(to_mesh * from, to_mesh * to)
		if met.is_empty():
			continue
		var at: Vector3 = mesh.global_transform * (met.position as Vector3)
		var off := from.distance_squared_to(at)
		if off < nearest:
			nearest = off
			_struck = mesh
			var out := (to_mesh.basis.transposed() * (met.normal as Vector3)).normalized()
			hit.position = at
			hit.normal = out if out.dot(from - at) >= 0.0 else -out
	return nearest < INF


# The patches of a disc on it, from the middle out.
func cells_within(at: Vector3, out: Vector3, radius: float, make := true) -> Array[Cell]:
	var found: Array[Cell] = []
	if bridges:   # the last look was at some other part of it, perhaps
		trace(at + out * 0.03, at - out * 0.03, {})
	var side := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
	var other := out.cross(side)
	var n := (frame.global_basis.inverse() * out).normalized()
	# A slope cuts the corners off some patches: a look at every step would miss those.
	var gap := step if maxf(absf(n.x), maxf(absf(n.y), absf(n.z))) > 0.98 or woven else step * 0.5
	var rings := mini(ceili(radius / gap - 0.3), 5 if gap == step else 8)
	for ring in rings + 1:
		for i in range(-ring, ring + 1):
			for j in range(-ring, ring + 1):
				if maxi(absi(i), absi(j)) != ring or ring > 0 and Vector2(i, j).length() * gap > radius + step * 0.3:
					continue
				var spot := at + (side * i + other * j) * gap
				var cell := cell_at(spot, out, make and (ring == 0 or thing != null))
				if cell == null and make and _goes_on(spot, out):
					cell = cell_at(spot, out)
				if cell and not found.has(cell):
					found.append(cell)
	return found


# Whether its surface goes on here, beside a place that was struck: a wall has windows in it.
func _goes_on(at: Vector3, out: Vector3) -> bool:
	_probe.from = at + out * step * 0.3
	_probe.to = at - out * step * 0.3
	_probe.collision_mask = body.collision_layer
	var hit := body.get_world_3d().direct_space_state.intersect_ray(_probe)
	return not hit.is_empty() and hit.collider == body


# A poster is one layer of squares, however it curls: the next square lies a step along its two long sides,
# and a look right through that finds the paper. `way`: one of eight, going round.
func next_to(cell: Cell, way: int) -> Cell:
	var thin := _thin.max_axis_index()
	var a := (thin + 1) % 3
	var b := (thin + 2) % 3
	var go := Vector3i.ZERO
	go[a] = roundi(cos(way * PI / 4.0))
	go[b] = roundi(sin(way * PI / 4.0))
	var key: Vector3i = cell.key + go
	if key[a] < 1 or key[b] < 1 or key[a] > _grid[a] - 2 or key[b] > _grid[b] - 2:
		return null
	if cells.has(key):
		return cells[key]
	for back: float in [0.5, 0.2]:   # its middle, or, where a sleeve ends in it, the near part
		var p := _from + (Vector3(key) + Vector3.ONE * 0.5 - Vector3(go) * (0.5 - back)) * _size
		for side: float in [cell.out[thin], -cell.out[thin]]:
			p[thin] = box.get_center()[thin] + signf(side + 0.0001) * (box.size[thin] * 0.5 + 0.004)
			var q := p
			q[thin] = box.get_center()[thin] * 2.0 - p[thin]
			_probe.from = frame.global_transform * p
			_probe.to = frame.global_transform * q
			_probe.collision_mask = body.collision_layer
			var hit := body.get_world_3d().direct_space_state.intersect_ray(_probe)
			if not hit.is_empty() and hit.collider == body:
				return cell_at(hit.position, hit.normal)
	return null


# One way over the surface at a patch, in the skin's frame. The other seven are turned from it.
func side_of(cell: Cell) -> Vector3:
	return cell.out.cross(Vector3.UP if absf(cell.out.y) < 0.9 else Vector3.RIGHT).normalized()


# A flame that moves along heats a new spot, not the old one more: what the old one had is lost.
func contact(cell: Cell, at: Vector3, normal: Vector3, across: float) -> void:
	if cell.flame or cell.spot > step * 0.45:
		return
	var was := cell.met
	_put(cell, frame.global_transform.affine_inverse() * at, (frame.global_basis.inverse() * normal).normalized())
	var off := was.distance_to(cell.met)
	if off > across:
		cell.hot *= clampf(1.5 - 0.5 * off / across, 0.0, 1.0)


# A patch burnt out. Returns whether the whole thing has gone with it.
func used_up(cell: Cell) -> bool:
	cell.fuel = 0.0
	cell.char = 1.0
	repaint(cell)
	if not eaten:
		return false
	spent += 1
	var whole := 1
	for a in 3:
		if _thin[a] == 0.0:
			whole *= _grid[a] - 2
	if _thin == Vector3.ZERO or _thin.length_squared() < 0.5:   # a box: only its faces
		whole = int(2.0 * (box.size.x * box.size.y + box.size.y * box.size.z + box.size.z * box.size.x) / (step * step))
	if spent >= whole * (1.0 - LEFT):
		return true
	_shrink()
	return false


# Nothing is left of something that hung on a wall. Its bodies go: the one for hands and the one for feet.
func vanish() -> void:
	for mesh in _meshes:
		if is_instance_valid(mesh):
			mesh.hide()
			_off.append(mesh)
	var prop: Variant = body.get_meta(&"prop") if body.has_meta(&"prop") else null
	for other in body.get_parent().get_children() if prop else [body]:
		if other == body or other is CollisionObject3D and other.has_meta(&"prop") and other.get_meta(&"prop") == prop:
			other.process_mode = Node.PROCESS_MODE_DISABLED
			_off.append(other)


# A sheet that has burnt back is only as big as what is left of it, for hands and for the floor.
func _shrink() -> void:
	if not thing is Carried or _thin.length_squared() != 1.0:
		return
	var lo := Vector3i.MAX
	var hi := Vector3i.MIN
	var a := 1 if _thin.x == 1.0 else 0
	var b := 1 if _thin.z == 1.0 else 2
	for i in range(1, _grid[a] - 1):
		for j in range(1, _grid[b] - 1):
			var key := Vector3i.ZERO
			key[a] = i
			key[b] = j
			var cell: Cell = cells.get(key)
			if cell == null or cell.fuel > 0.0:
				lo = lo.min(key)
				hi = hi.max(key)
	if lo == Vector3i.MAX:
		return
	var left := box
	for axis: int in [a, b]:
		left.position[axis] = _from[axis] + lo[axis] * _size[axis]
		left.size[axis] = (hi[axis] - lo[axis] + 1) * _size[axis]
	if left.size.length_squared() < thing.box.size.length_squared() * 0.98:
		thing.burn_back(left)


# --- what is seen of it ---

func repaint(cell: Cell) -> void:
	if not cell.fresh:
		cell.fresh = true
		_fresh.append(cell)


func stale() -> bool:
	return not _fresh.is_empty()


# Puts what changed into the picture. The picture is made, and laid over the thing, the first time there
# is something to see.
func paint() -> void:
	if _map == null:
		if not _fresh.any(func(c: Cell) -> bool: return c.char > 0.02):
			for c in _fresh:
				c.fresh = false
			_fresh.clear()
			return
		coat()
		_fresh.assign(cells.values())
	var changed := false
	for c in _fresh:
		c.fresh = false
		var glow := 0.55 + 0.45 * c.flame.strength if c.flame else clampf((c.hot - 330.0) / 400.0, 0.0, 1.0) * c.char
		if _dot(c.key, int(c.char * 255.0), int(glow * 255.0),
				int(clampf(1.15 - c.fuel * 1.6, 0.0, 1.0) * 255.0) if eaten or leafy else 0,
				int(clampf(c.film / maxf(c.stuff.holds, 0.01), 0.0, 1.0) * 255.0)):
			changed = true
			if not woven or thing == null:   # a cloth has no other side
				_spill(c.key)
	_fresh.clear()
	if changed:
		_map.update(_picture())


# One dot of the picture. Returns whether it was another before.
func _dot(key: Vector3i, black: int, glow: int, gone: int, wet: int) -> bool:
	var i := (key.x + _grid.x * (key.y + _grid.y * key.z)) * 4
	if _bytes[i] == black and _bytes[i + 1] == glow and _bytes[i + 2] == gone and _bytes[i + 3] == wet:
		return false
	_bytes[i] = black
	_bytes[i + 1] = glow
	_bytes[i + 2] = gone
	_bytes[i + 3] = wet
	return true


# The air along the edges of a box has dots too, and so has the air at its corners and round a sheet. Nothing is
# painted there, but the last bit of a face is mixed with them. Each is as black as the blackest it lies
# beside, and gone when they all are.
func _spill(key: Vector3i) -> void:
	for a in 3:
		if _thin[a] > 0.0 or key[a] != 1 and key[a] != _grid[a] - 2:
			continue
		var over := key
		over[a] = 0 if key[a] == 1 else _grid[a] - 1
		var sides := 0
		var black := 0
		var glow := 0
		var gone := 255
		var wet := 0
		for b in 3:
			if _thin[b] > 0.0 or over[b] != 0 and over[b] != _grid[b] - 1:
				continue
			sides += 1
			var beside := over
			beside[b] = 1 if over[b] == 0 else _grid[b] - 2
			var i := (beside.x + _grid.x * (beside.y + _grid.y * beside.z)) * 4
			black = maxi(black, _bytes[i])
			glow = maxi(glow, _bytes[i + 1])
			gone = mini(gone, _bytes[i + 2])
			wet = maxi(wet, _bytes[i + 3])
		# On a board that thin, one side is an edge already, unless fire has been at the edge itself.
		if (sides >= 2 or _thin != Vector3.ZERO and not cells.has(over)) and _dot(over, black, glow, gone, wet):
			_spill(over)


# The blank picture, on the thing. Something that is going to burn at a known moment has it laid beforehand.
func coat() -> void:
	if _map == null:
		_bytes.resize(_grid.x * _grid.y * _grid.z * 4)
		_bytes.fill(0)
		_map = ImageTexture.create_from_image(_picture())
		_dress()


func _picture() -> Image:
	return Image.create_from_data(_grid.x, _grid.y * _grid.z, false, Image.FORMAT_RGBA8, _bytes)


func _dress() -> void:
	for mesh in _meshes:
		if eaten or leafy:
			if mesh.has_meta(&"batched"):
				Sheets.take_out(mesh, house.view, _room_of(mesh))
			if leafy:
				var burnt: ShaderMaterial = mesh.get_meta(&"burnt_paint")
				_aim(burnt, mesh)
				_dressed.append([mesh, -1, mesh.material_override])
				mesh.material_override = burnt
			else:
				_dress_sheet(mesh)
			continue
		var own_paint := mesh.get_active_material(0) as BaseMaterial3D if mesh.mesh.get_surface_count() > 0 else null
		if own_paint and own_paint.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:   # a round label on a square
			continue
		# A copy, not an overlay: the room's one big mesh draws most things for them, some wear a coat of
		# snow already, and the copy darkens with its room. It is kept for the next fire, never freed: the
		# rooms' view has it in its lists.
		var copy := mesh.get_node_or_null(^"Burn") as MeshInstance3D
		if copy == null:
			copy = MeshInstance3D.new()
			copy.name = "Burn"
			copy.set_meta(&"no_ink", true)
			copy.set_meta(&"joins_paint", true)   # one mesh more to light with its room (House._join_paint_list)
			copy.layers = mesh.layers
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			copy.material_override = ShaderMaterial.new()
			copy.material_override.shader = CHAR_SUNLIT if mesh.has_meta(&"sunlit") else CHAR
			mesh.add_child(copy)
			var room := _room_of(mesh)
			if thing and thing.roams() and house and house.view:
				house.view.add_loose_effect(thing, copy)
			elif house and house.view and not house.view.add_over(mesh, copy) and room:
				house.view.add_room_effect(room, copy)
		copy.mesh = mesh.mesh
		_aim(copy.material_override, mesh)
		copy.material_override.set_shader_parameter(&"tint", _tint(mesh))
		copy.material_override.set_shader_parameter(&"soot", 1.0 if sheds else 0.0)
		_dressed.append([copy])


# The room of the house a mesh is in, by name.
func _room_of(mesh: Node) -> String:
	while mesh and mesh.get_parent() != house:
		mesh = mesh.get_parent()
	return String(mesh.name) if mesh and house and house.view and house.view.rooms.has(String(mesh.name)) else ""


# How the light of its room darkens a mesh now (House._paint_one).
static func _tint(mesh: MeshInstance3D) -> Color:
	var on := mesh.get_active_material(0) if mesh.mesh.get_surface_count() > 0 else null
	if on is ShaderMaterial:
		var said: Variant = on.get_shader_parameter(&"tint")
		return said if said is Color else Color.WHITE
	var paint := on as BaseMaterial3D
	if paint == null or not paint.has_meta(&"lit"):
		return Color.WHITE
	var lit: Color = paint.get_meta(&"lit")
	return Color(paint.albedo_color.r / maxf(lit.r, 0.001), paint.albedo_color.g / maxf(lit.g, 0.001), paint.albedo_color.b / maxf(lit.b, 0.001)).clamp()


# Paper changes its own paint: a hole must show what is behind it. Its outline goes with it.
func _dress_sheet(mesh: MeshInstance3D) -> void:
	mesh.set_meta(&"burnt", true)
	Fire.unmark(mesh)   # the small marks on it would hang over the holes
	for i in mesh.mesh.get_surface_count():
		var was := mesh.get_active_material(i)
		var burnt := ShaderMaterial.new()
		burnt.shader = SHEET
		_aim(burnt, mesh)
		if was is BaseMaterial3D:
			mesh.set_meta(&"reflection_paint", was)   # a mirror reads colours only from these
			burnt.set_shader_parameter(&"paint", was.get_meta(&"lit", was.albedo_color))
			burnt.set_shader_parameter(&"tint", _tint(mesh))
			if was.albedo_texture:
				burnt.set_shader_parameter(&"picture", was.albedo_texture)
			burnt.set_shader_parameter(&"corners", (2.0 if was.vertex_color_is_srgb else 1.0) if was.vertex_color_use_as_albedo else 0.0)
		if mesh.material_override:
			_dressed.append([mesh, -1, mesh.material_override])
			mesh.material_override = burnt
			break
		_dressed.append([mesh, i, mesh.get_surface_override_material(i)])
		mesh.set_surface_override_material(i, burnt)
	for line in mesh.get_children():
		if line is MeshInstance3D and _is_line(line):
			var ink := ShaderMaterial.new()
			ink.shader = LINES if line.name == &"Lines" else INK
			_aim(ink, mesh)
			for width: StringName in [&"ink", &"width_px"]:   # as the Outlines setting has them
				var set_to: Variant = line.material_override.get_shader_parameter(width) if line.material_override is ShaderMaterial else null
				if set_to != null:
					ink.set_shader_parameter(width, set_to)
			_dressed.append([line, -1, line.material_override])
			line.material_override = ink


# The Outlines setting, for the ink of burnt paper: it has paints of its own.
func show_ink(silhouette: float, line_width: float) -> void:
	for entry: Array in _dressed:
		if entry.size() == 3 and is_instance_valid(entry[0]) and _is_line(entry[0]) and entry[0].material_override is ShaderMaterial:
			entry[0].material_override.set_shader_parameter(&"ink", silhouette)
			entry[0].material_override.set_shader_parameter(&"width_px", line_width)


# Tells a paint where the picture lies on this mesh.
func _aim(paint_on: ShaderMaterial, mesh: Node3D) -> void:
	paint_on.set_shader_parameter(&"burn_map", _map)
	paint_on.set_shader_parameter(&"burn_from", _from)
	paint_on.set_shader_parameter(&"burn_cell", _size)
	paint_on.set_shader_parameter(&"burn_grid", Vector3(_grid))
	paint_on.set_shader_parameter(&"burn_thin", _thin)
	paint_on.set_shader_parameter(&"burn_to", frame.global_transform.affine_inverse() * mesh.global_transform)


# As it was before the fire. Its water is wiped off.
func clear() -> void:
	for cell: Cell in cells.values():
		if cell.film > cell.free:
			WaterDrain.soaked_litres -= (cell.film - cell.free) * patch
			WaterDrain.record_wiped((cell.film - cell.free) * patch)
		cell.skin = null
	cells.clear()
	_fresh.clear()
	spent = 0
	for entry: Array in _dressed:
		if not is_instance_valid(entry[0]):
			continue
		if entry.size() == 1:
			entry[0].mesh = null
		elif entry[1] == -1:
			entry[0].material_override = entry[2]
		else:
			entry[0].set_surface_override_material(entry[1], entry[2])
	_dressed.clear()
	for mesh in _meshes:
		if is_instance_valid(mesh):
			mesh.remove_meta(&"reflection_paint")
			mesh.remove_meta(&"burnt")
			if mesh.has_meta(&"drawn_in") and not mesh.has_meta(&"batched"):
				Sheets.put_back(mesh)
	_map = null
	for other in _off:
		if other is MeshInstance3D and is_instance_valid(other):
			other.show()
		elif is_instance_valid(other):
			other.process_mode = Node.PROCESS_MODE_INHERIT
	_off.clear()
	if is_instance_valid(thing) and thing is Carried:
		thing.mend()
