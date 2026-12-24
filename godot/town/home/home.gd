extends RefCounted
## Number 742 as one more lot on Evergreen Terrace. The house app builds it with a piece of street, a
## lawn and paths of its own. In the town those would show as a patch in another colour, so here the
## town's paving runs past the front, and the town's paint covers the lot and the walls.

const Batch := preload("res://town/exteriors/batch.gd")
const Garden := preload("res://town/home/garden.gd")
const Verges := preload("res://lib/drive_verges.gd")
const SNOW := preload("res://town/home/snow.gdshader")
const G := -.34
const LOT := Rect2(-2.5, -18.0, 20.1, 29.08)    # up to the public walk at z 11.08. The east verge ends at 17.6
const LAWN := 17.0         # the yards' own ground stops here
const WALK_END := 13.38    # the far edge of the public walk
const DRIVE := preload("res://town/exteriors/grammar.gd").HOME_DRIVE
const GABLE := Color("#4d6b86")
const SQUARE := 1.68       # as long as the squares of a front walk next door
const SUNLESS := 1 << 14   # a layer to draw on that the sun leaves out (fronts)

# The house app's own street. The town has one.
const STREET := ["street", "kerb", "sidewalk", "driveway", "street storm drain"]
# Drawn again by grounds(). You still walk on these.
const GROUND := ["ground", "front walk", "side garden path", "driveway slope", "patio slab", "patio path east",
		"side path north", "side path turn"]
# The public walk is wider here than in the house app. These stood on it.
const PULLED_BACK := {"mailbox": .62, "mailbox post": .62, "west side hedge": .66, "driveway hedge": .28}
# The west hedge is wider than the gap to the house next door, whose front wall stands at z 5.48. It ends here.
const NEXT_DOOR := 5.6


# Before a yard gets its colliders.
static func tuck(yard: Node3D) -> void:
	for thing: String in PULLED_BACK:
		var node := yard.get_node_or_null(thing) as Node3D
		if node:
			node.set_meta(&"stood", node.transform)
			node.position.z -= PULLED_BACK[thing]
	var hedge := yard.get_node_or_null("west side hedge") as MeshInstance3D
	if hedge:
		var box := yard.transform * hedge.transform * hedge.get_aabb()
		var left := minf((box.end.z - NEXT_DOOR) / box.size.z, 1.0)
		hedge.scale.z *= left
		hedge.position.z = lerpf((yard.transform.affine_inverse() * box.end).z, hedge.position.z, left)
	for label: String in STREET + GROUND:
		var mesh := yard.get_node_or_null(label) as MeshInstance3D
		if mesh:
			mesh.visible = false
			mesh.set_meta(&"no_ink", true)
			mesh.set_meta(&"public", label in STREET)
	Garden.tuck(yard)


# One mesh holds the bars of every grate. Leave out the ones in the road. The PC detail brings a mesh of its
# own, so this waits until that is in.
static func grates(house: Node3D) -> void:
	var bars := house.get_node_or_null("front-porch/drain covers") as MeshInstance3D
	if bars:
		var frame := bars.global_transform
		bars.mesh = _sift(bars.mesh, func(p: Vector3) -> bool: return (frame * p).z < WALK_END)


# The concrete of the steps and the landings, in the colour of the walks.
static func concrete(yard: Node3D, tint: Color) -> void:
	for mesh: MeshInstance3D in yard.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.get_surface_override_material_count():
			var paint := mesh.get_surface_override_material(i) as BaseMaterial3D
			if paint and "concrete" in paint.resource_name or paint and paint.resource_name == "shell threshold":
				paint.albedo_color = tint
			elif paint and paint.resource_name == "shell attic":
				# The pane in the garage gable is painted, not glass. Bright blue, it shone at night and in a storm.
				paint.albedo_color = GABLE


# The outlines of what tuck() hid or moved.
static func ink(yard: Node3D, outline: Node3D) -> void:
	var gone: Array[AABB] = []
	for label: String in STREET + GROUND:
		var mesh := yard.get_node_or_null(label) as MeshInstance3D
		if mesh and label != "ground":
			gone.append((mesh.transform * mesh.get_aabb()).grow(.04))
	for label: String in Garden.FENCES.slice(0, 4):     # their rails lie within a hand of them
		var slab := yard.get_node_or_null(label) as MeshInstance3D
		if slab:
			gone.append((slab.transform * slab.get_aabb()).grow(.1))
	# What was moved or planted again goes without an outline. The town draws none unless you
	# ask for them.
	for thing: String in ["mailbox", "mailbox post"]:
		var part := yard.get_node_or_null(thing) as MeshInstance3D
		if part:
			var was := part.transform * part.get_aabb()
			was.position.z += PULLED_BACK[thing]
			gone.append(was.grow(.04))
	# A tree wraps round its treehouse, so go by the corners of its mesh and not by its box.
	var stood := {}
	for mesh in Garden.hidden(yard):
		var was: Transform3D = mesh.get_meta(&"stood", mesh.transform)
		for p in mesh.mesh.get_faces():
			stood[Vector3i((was * p / .2).round())] = true
	var away := func(p: Vector3) -> bool:
		return stood.has(Vector3i((p / .2).round())) or gone.any(func(b: AABB) -> bool: return b.has_point(p))
	var keep := func(p: Vector3) -> bool: return not away.call(p)
	for mesh: MeshInstance3D in outline.find_children("Ink", "MeshInstance3D", true, false):
		mesh.mesh = _sift(mesh.mesh, keep)
	for mesh: MeshInstance3D in yard.find_children("Lines", "MeshInstance3D", false, false):
		mesh.mesh = _sift(mesh.mesh, keep)


# The same mesh without the triangles that have no corner worth keeping.
static func _sift(mesh: Mesh, keep: Callable) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var old: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var good := PackedByteArray()
		good.resize(points.size())
		for i in points.size():
			good[i] = 1 if keep.call(points[i]) else 0
		var left := PackedInt32Array()
		for i in range(0, old.size(), 3):
			if good[old[i]] or good[old[i + 1]] or good[old[i + 2]]:
				left.append_array([old[i], old[i + 1], old[i + 2]])
		if left.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = left
		var custom: int = mesh.surface_get_format(s) & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, custom)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s))
	return out


# The plain painted walls and trim of the yards get the paint every other house has: wet, snow, splashes.
static func walls(house: Node3D, paint: Material) -> void:
	for yard: String in house.layout.get("yards", {}):
		for batch: MeshInstance3D in house.get_node(yard).find_children("*StaticBatch*", "MeshInstance3D", true, false):
			for i in batch.mesh.get_surface_count():
				var plain := batch.get_active_material(i) as StandardMaterial3D
				if plain and plain.vertex_color_use_as_albedo and plain.albedo_texture == null:
					batch.set_surface_override_material(i, paint)


# In the letter box and under the cellar doors. The map of the roofs knows nothing as small as those.
const SHELTERED := ["mailbox floor", "morning newspaper", "cellar dark well"]

# What is drawn on its own, with a paint of its own: roofs, doors, the letter box flag, the treehouse. They get
# the same wet and snow as a film on top (coat.gdshader). Not what you can pick up, nor what glows, nor
# anything smaller than a hand: each is one more draw. The bushes get wet in their own paint, which sways,
# and a film that stands still would show through it in stripes.
static func coated(house: Node3D) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	for yard: String in ["front-porch", "back-yard"]:
		var root := house.get_node_or_null(yard)
		if root == null:
			continue
		for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if mesh.visible and mesh.mesh and mesh.get_aabb().get_longest_axis_size() > .2 and not mesh.get_meta(&"batched", false) and not mesh.has_meta(&"no_ink") \
					and not String(mesh.name) in Garden.BUSHES + SHELTERED \
					and not String(root.get_path_to(mesh)).begins_with("homers car") and _solid(mesh, root):
				out.append(mesh)
	for door: String in ["garage/garage door opener", "tv-room/patio door"]:
		for mesh: MeshInstance3D in house.get_node(door).find_children("moving *", "MeshInstance3D", true, false):
			if _solid(mesh, house) and not String(mesh.name).begins_with("Ink"):
				out.append(mesh)
	return out


# A door belongs to the room behind it, and goes as dark as that when its lamps are off. The side towards the
# street is out of doors. It gets a paint on the mesh itself, which the house app never dims (house.gd, _paint).
#
# The garage door is cut in two along its middle. A shadow of the sun starts a few centimetres past what throws it
# (town/main.gd, _sun_shadows), and the door is no thicker: every ledge on the inside shone through as a row of
# bright dashes. Shut, moving or under the ceiling, that side never sees the sun, so it stands on a layer that the
# sun leaves out.
static func fronts(house: Node3D) -> void:
	var opener := house.get_node("garage/garage door opener")
	var doors: Array[Node] = opener.find_children("moving garage door section *", "MeshInstance3D", true, false)
	var middle := (doors[0].global_transform * doors[0].get_aabb()).get_center().z as float
	doors.append(house.get_node("front-hall/front door"))
	for door: MeshInstance3D in doors:
		if String(door.name).begins_with("Ink"):
			continue
		var garage := opener.is_ancestor_of(door)
		var split := ArrayMesh.new()
		var paints: Array[Material] = []
		var lining := split              # the front door stays in one piece: open, the sun does shine on its inside
		var lining_paints := paints
		if garage:
			lining = ArrayMesh.new()
			lining_paints = []
		for i in door.mesh.get_surface_count():
			var arrays := door.mesh.surface_get_arrays(i)
			var points: PackedVector3Array = door.global_transform * arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var inner := PackedInt32Array()
			var outer := PackedInt32Array()
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for k in range(0, index.size(), 3):
				var street := (door.global_basis * normals[index[k]]).normalized().z > .7
				if garage:
					street = minf(points[index[k]].z, minf(points[index[k + 1]].z, points[index[k + 2]].z)) > middle
				var side := outer if street else inner
				side.append_array([index[k], index[k + 1], index[k + 2]])
			for out: bool in [false, true]:
				var side := outer if out else inner
				if side.is_empty():
					continue
				arrays[Mesh.ARRAY_INDEX] = side
				(split if out else lining).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Stuff.kept(door.mesh, i))
				var paint := door.get_active_material(i)
				if out:
					paint = paint.duplicate()
					paint.remove_meta("stuff")    # the grain dims with its paint, so this side gets one of its own (pc_stuff.gd)
					if paint is BaseMaterial3D:
						paint.albedo_color = paint.get_meta("lit", paint.albedo_color)
					split.surface_set_material(split.get_surface_count() - 1, paint)
				(paints if out else lining_paints).append(null if out else paint)
		if split.get_surface_count() == 0:      # a rib: all of it is on the inside
			house.view.relayer(door, SUNLESS)
			continue
		if garage and lining.get_surface_count():
			var inside := MeshInstance3D.new()
			inside.name = "Inside"
			inside.mesh = lining
			for i in lining_paints.size():
				inside.set_surface_override_material(i, lining_paints[i])
			inside.layers = SUNLESS
			inside.cast_shadow = door.cast_shadow
			inside.set_meta(&"no_ink", true)
			door.add_child(inside)
			house.view.add_room_effect("garage", inside)
		door.mesh = split
		for i in paints.size():
			door.set_surface_override_material(i, paints[i])


static func _solid(mesh: MeshInstance3D, root: Node) -> bool:
	for i in mesh.mesh.get_surface_count():
		var paint := mesh.get_active_material(i)
		var plain := paint as BaseMaterial3D
		if plain and (plain.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or plain.emission_enabled
				or plain.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED):
			return false
		if paint is ShaderMaterial and not paint.shader in [preload("res://shaders/pc_roof.gdshader"),
				Stuff.version(preload("res://shaders/lantern_wood.gdshader")), preload("res://shaders/pc_glaze.gdshader")]:
			return false
	var on: Node = mesh
	while on and on != root:
		if on.has_meta(&"holdable") or on.has_meta(&"push_button"):
			return false
		on = on.get_parent()
	return true


# Everything underfoot, into the same batch as the walks. `roads` is roads.gd in the middle of its setup.
static func grounds(roads: Node3D, house: Node3D, marks: Batch) -> void:
	var verge := PackedVector3Array()
	for yard: String in ["front-porch", "back-yard"]:
		var ground := house.get_node_or_null(yard + "/ground") as MeshInstance3D
		if ground == null:
			continue
		# Both yards have a strip along the east side. One is enough.
		var from := -4.84 if yard == "front-porch" else LOT.position.y
		var frame := ground.global_transform
		var faces := ground.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var shape := PackedVector3Array([frame * faces[i], frame * faces[i + 1], frame * faces[i + 2]])
			_lawn(marks, _clip(_clip(shape, from, 1.0), LOT.end.y, -1.0), roads.GRASS)
	_verge(marks, house, verge, roads.GRASS)
	if not verge.is_empty():
		var bank := ConcavePolygonShape3D.new()
		bank.backface_collision = true
		bank.set_faces(verge)
		roads._shape(bank, Vector3.ZERO)
	for label: String in GROUND:
		for yard: String in ["front-porch", "back-yard"]:
			var mesh := house.get_node_or_null(yard + "/" + label) as MeshInstance3D
			if mesh and label != "ground" and label != "driveway slope":
				_path(roads, marks, mesh.global_transform * mesh.get_aabb())
	_drive(roads, marks)
	_trim(marks)


# The house app only shows the front of the house up close. From the gardens round it you see what the other
# houses have and this one left out: a plinth, boards along the gables and a frame in the garage window.
const WALL := Color("#e89d93")
const TRIM := Color("#704025")
# Corners of the outer walls as x and z, with the outside on the right of the run. They stop at the steps
# and at the drive.
const WALLS := [
	[Vector2(8.84, -7.08), Vector2(8.84, -4.84), Vector2(4.25, -4.84)],
	[Vector2(2.65, -4.84), Vector2(-.24, -4.84), Vector2(-.24, 5.48), Vector2(4.44, 5.48)],
	[Vector2(6.84, 5.48), Vector2(10.52, 5.48), Vector2(10.52, 3.88), Vector2(11.4, 3.88)],
	[Vector2(16.44, 3.88), Vector2(16.96, 3.88), Vector2(16.96, -2.44), Vector2(15.76, -2.44), Vector2(15.76, -7.08), Vector2(8.84, -7.08)],
]
# The upper edges of the gables: x, then z and height of both ends, north end first. The one round the
# chimney comes in two pieces. Where two roofs meet, the boards run on into each other.
const GABLES := [
	[12.15, -2.93, 5.30, 1.47, 8.48], [12.15, 1.47, 8.48, 5.87, 5.30],
	[10.71, -5.24, 5.30, -.64, 8.48], [10.71, -.64, 8.48, .54, 7.63],
	[-.67, -5.24, 5.30, -.64, 8.48], [-.67, -.64, 8.48, .54, 7.63], [-.67, .29, 7.63, 1.47, 8.48],
	[-.67, 1.47, 8.48, 2.38, 7.82], [-.67, 3.48, 7.03, 5.87, 5.30],
	[15.99, -7.36, 2.64, -4.8, 3.34], [15.99, -4.8, 3.34, -2.24, 2.64], [8.81, -7.36, 2.64, -4.87, 3.32],
]

static func _trim(marks: Batch) -> void:
	for wall: Array in WALLS:
		for i in wall.size() - 1:
			var a := Vector3(wall[i].x, G, wall[i].y)
			var run := Vector3(wall[i + 1].x, G, wall[i + 1].y) - a
			var along := run.normalized()
			marks.frame = Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), a)
			marks.panel(run.length() * .5, .17, .012, run.length() + .024, .34, WALL.darkened(.32))
			marks.panel(run.length() * .5, .35, .012, run.length() + .024, .03, TRIM)
	for g: Array in GABLES:
		var run := Vector3(0, g[4] - g[2], g[3] - g[1])
		var along := run.normalized()
		marks.frame = Transform3D(Basis(Vector3.RIGHT, along.cross(Vector3.RIGHT), along), Vector3(g[0], g[2], g[1]))
		marks.box(Vector3(0, -.075, run.length() * .5), Vector3(.06, .17, run.length()), TRIM)
	marks.frame = Transform3D.IDENTITY
	for z: float in [-5.48, -3.8]:
		marks.box(Vector3(15.775, 1.5, z), Vector3(.03, 1.2, .08), TRIM)
	marks.box(Vector3(15.775, 2.14, -4.64), Vector3(.03, .08, 1.76), TRIM)
	marks.box(Vector3(15.785, .87, -4.64), Vector3(.05, .06, 1.84), TRIM)


# Lawns lie 6 mm lower next door. Only the edge of the lot comes down to them: the walls stand on the rest.
# Where the drive meets the walk, its verges come down with it.
static func _level(p: Vector3) -> Vector3:
	var edge := p.x < LOT.position.x + .001 or p.x > LAWN - .001 or p.z < LOT.position.y + .001 or p.z > LOT.end.y - .001
	return p - Vector3.UP * (.006 * float(edge) + .0156 * _ease(p) * float(p.y > G + .001 and not edge)
			+ .0096 * _ease(p) * float(p.y > G + .001 and edge))


static func _ease(p: Vector3) -> float:
	return clampf((p.z - 9.58) / (LOT.end.y - 9.58), 0.0, 1.0)


static func _lawn(marks: Batch, shape: PackedVector3Array, tint: Color) -> void:
	for i in range(2, shape.size()):
		var a := _level(shape[0])
		var b := _level(shape[i - 1])
		var c := _level(shape[i])
		var out := (b - a).cross(c - a)
		if out.length_squared() < 1e-9:
			continue
		if out.y > 0.0:
			marks.face(a, b, c, tint)
		else:
			marks.face(a, c, b, tint)
		# Flat green, also on the banks: the light would pick out every fold.
		for k in range(marks._normals.size() - 3, marks._normals.size()):
			marks._normals[k] = Vector3.UP


# Keeps the part of a flat shape on one side of a line across the lot.
static func _clip(shape: PackedVector3Array, z: float, side: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var da := (a.z - z) * side
		var db := (b.z - z) * side
		if da >= 0.0:
			out.append(a)
		if da * db < 0.0:
			out.append(a.lerp(b, da / (da - db)))
	return out


# The east bank of the drive runs on past the edge of the yard's own ground.
static func _verge(marks: Batch, house: Node3D, faces: PackedVector3Array, tint: Color) -> void:
	var bank := Verges.new()
	bank.setup(house.layout)
	var xs := [LAWN]
	for stop: Array in bank.across:
		if stop[0] > LAWN + .001:
			xs.append(stop[0])
	var zs := []
	for stop: Array in bank.along:
		if stop[0] < 9.58:
			zs.append(stop[0])
	zs.append_array([9.58, LOT.end.y])
	for k in zs.size() - 1:
		for i in xs.size() - 1:
			var spot := func(x: float, z: float) -> Vector3: return Vector3(x, G + bank.rise(x, z), z)
			var a: Vector3 = spot.call(xs[i], zs[k])
			var b: Vector3 = spot.call(xs[i], zs[k + 1])
			var c: Vector3 = spot.call(xs[i + 1], zs[k + 1])
			var d: Vector3 = spot.call(xs[i + 1], zs[k])
			faces.append_array([a, b, c, a, c, d])
			_lawn(marks, PackedVector3Array([a, b, c, d]), tint)


# Concrete squares along the longer side, like every walk in the street. All in one tint: a single darker
# square looks like a trapdoor.
static func _path(roads: Node3D, marks: Batch, box: AABB) -> void:
	var area := Rect2(box.position.x, box.position.z, box.size.x, box.size.z).intersection(LOT)
	var east := area.size.x > area.size.y
	var long := area.size.x if east else area.size.y
	var count := maxi(1, roundi(long / SQUARE))
	var wide := maxi(1, roundi((area.size.y if east else area.size.x) / 2.3))
	const J := .01
	for i in count:
		for j in wide:
			var cell := Vector2(area.size.x / (count if east else wide), area.size.y / (wide if east else count))
			var at := area.position + cell * (Vector2(i, j) if east else Vector2(j, i))
			roads._slab(marks, at.x, at.y, at.x + cell.x, at.y + cell.y, roads.SKIRT_LOW, roads.WALK_RISE - .0008,
					roads.WALK_JOINT, roads.CURB_SIDE, 15)
			roads._slab(marks, at.x + J, at.y + J, at.x + cell.x - J, at.y + cell.y - J, roads.SKIRT_LOW,
					roads.WALK_RISE, roads.PATH, roads.CURB_SIDE, 0)


# The slope up to the garage: two squares wide, flush with the walk at its foot.
static func _drive(roads: Node3D, marks: Batch) -> void:
	const TOP := 3.98
	const ROWS := 4
	const J := .011
	var long := LOT.end.y - TOP
	var at := func(x: float, z: float) -> Vector3:
		var p := Vector3(x, -.33 * (z - TOP) / 7.5, z)
		return p - Vector3.UP * .0156 * _ease(p)
	var quad := func(x0: float, x1: float, z0: float, z1: float, tint: Color) -> void:
		marks.face(at.call(x0, z0), at.call(x0, z1), at.call(x1, z1), tint, at.call(x1, z0))
	var mid := (DRIVE.x + DRIVE.y) * .5
	for k in ROWS:
		var z0 := TOP + long * k / ROWS
		var z1 := TOP + long * (k + 1) / ROWS
		for x: float in [DRIVE.x, mid]:
			quad.call(x + (J if x == mid else 0.0), x + mid - DRIVE.x - (0.0 if x == mid else J), z0 + (J if k else 0.0), z1, roads.PATH)
		if k:
			quad.call(DRIVE.x, DRIVE.y, z0, z0 + J, roads.WALK_JOINT)
		quad.call(mid - J, mid + J, z0 + (J if k else 0.0), z1, roads.WALK_JOINT)
		for x: float in [DRIVE.x, DRIVE.y]:
			var a: Vector3 = at.call(x, z0)
			var b: Vector3 = at.call(x, z1)
			var low := Vector3.DOWN * .03
			if x == DRIVE.x:
				marks.face(a + low, b + low, b, roads.CURB_SIDE, a)
			else:
				marks.face(b + low, a + low, a, roads.CURB_SIDE, b)


# Icicles along the front and the back eaves, from the same bunch as next door (weather/winter.gd).
static func icicles(winter: Node3D, house: Node3D) -> void:
	var spots: Array[Transform3D] = []
	var ice: Array[Color] = []
	for roof: Dictionary in house.layout.get("roofs", []):
		if not roof.name in ["roof", "house back roof"]:
			continue
		var top := house.get_node_or_null(roof.room + "/" + roof.name) as MeshInstance3D
		if top == null:
			continue
		var box := top.global_transform * top.get_aabb()
		var z := box.end.z - .05 if roof.name == "roof" else box.position.z + .05
		for i in floori(box.size.x / winter.CLUSTER):
			var key := hash(Vector2i(i * 977, roundi(z * 10.0)))
			if key % 100 > 62:
				continue
			var turn := Basis(Vector3.UP, PI if key & 128 else 0.0).scaled(Vector3(1, .6 + .7 * ((key >> 8) % 100) / 100.0, 1))
			spots.append(Transform3D(turn, Vector3(box.position.x + (i + .5) * winter.CLUSTER, box.position.y + .02, z)))
			ice.append(Color(0, 0, 0))
	winter._scatter("Icicles 742", winter._bunch(), spots, ice, 62.0)


# The water in the grate that used to be in the street, seen without the grate.
static func sump(runoff: Node3D) -> void:
	if runoff._sump:
		runoff._sump.mesh = null


# The town paints snow on the ground itself, and so on this lot. The blanket the shovel works on only shows
# where it differs: ground laid bare, thrown heaps, and the drifts of a house snowed in.
static func snow(town: Node, drive: MeshInstance3D) -> void:
	if drive.mesh == null:
		return
	var roads := preload("res://town/roads.gd")
	var paved: Array[Rect2] = [Rect2(LOT.position.x, LOT.end.y, LOT.size.x, WALK_END - LOT.end.y),
			Rect2(DRIVE.x, 3.7, DRIVE.y - DRIVE.x, 8.0)]
	if drive.porch.size.x > 0.0:
		paved.append(Rect2(drive.porch.position.x, drive.porch.position.z, drive.porch.size.x, drive.porch.size.z))
	for label: String in GROUND:
		for yard: String in ["front-porch", "back-yard"]:
			var mesh := town.house.get_node_or_null(yard + "/" + label) as MeshInstance3D
			if mesh and label != "ground" and label != "driveway slope":
				var b := mesh.global_transform * mesh.get_aabb()
				paved.append(Rect2(b.position.x, b.position.z, b.size.x, b.size.z))
	var reach := Rect2(LOT.position, Vector2(LOT.size.x, WALK_END - LOT.position.y))
	var arrays := drive.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var shape: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var bare := PackedColorArray()
	bare.resize(points.size())
	drive.lift.resize(points.size())
	var columns: int = drive._xs.size()
	for i in points.size():
		var at := Vector2(points[i].x, points[i].z)
		var cell := Vector2i(i % columns, i / columns)
		if not reach.has_point(at):
			# The street has a plough. Nothing to dig there, by hand or by eye.
			shape[i] = Vector2.ZERO
			var ground: Color = drive._ground.get_pixelv(cell)
			drive._ground.set_pixelv(cell, Color(ground.r, 0, 0))
			continue
		bare[i] = roads.GRASS
		var dug := INF    # how far it is to the nearest walk
		for area in paved:
			dug = minf(dug, at.distance_to(at.clamp(area.position, area.end)))
			if area.has_point(at):
				bare[i] = roads.PATH
				points[i].y = maxf(points[i].y, G + roads.WALK_RISE)
				break
		var inside := minf(minf(at.x - LOT.position.x, LOT.end.x - at.x), minf(at.y - LOT.position.y, LOT.end.y - at.y))
		# Deep drifts die away before the lot line, and before the walks and the drive: the whole town sweeps
		# those, so untouched they look like the ones next door.
		shape[i].y = smoothstep(0.0, 3.5, inside) * smoothstep(0.0, 1.1, dug)
		drive.lift[i] = absf(shape[i].x) * shape[i].y
	var kept := PackedInt32Array()
	var old: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, old.size(), 3):
		if shape[old[i]].x != 0.0 or shape[old[i + 1]].x != 0.0 or shape[old[i + 2]].x != 0.0:
			kept.append_array([old[i], old[i + 1], old[i + 2]])
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV2] = shape
	arrays[Mesh.ARRAY_COLOR] = bare
	arrays[Mesh.ARRAY_INDEX] = kept
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	drive.mesh = mesh
	drive.paint.shader = SNOW
