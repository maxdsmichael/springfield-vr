extends RefCounted
## The trees and hedges of number 742, from the same stock as every other garden in town. The house app's
## own meshes stay where they are, unseen: walkers, snowballs and leaves still bump into them. Three
## trees keep their exact limbs, because a treehouse and a hammock hang from them, and only grow new
## leaves. The bushes at the walls keep their own shape too, and wear the paint of the town's plants.

const Stock := preload("res://town/flora/stock.gd")
const Planter := preload("res://town/flora/planter.gd")
const Growth := preload("res://town/flora/growth.gd")
const Lobes := preload("res://lib/pc_foliage.gd")
const G := -.34
const HONEY := 7       # a seed that stains a fence the colour of the treehouse

# The seed picks the autumn colour, and that has to be the colour of the leaves you rake up below
# (PALETTE in leaf_art.gd).
const LAWN_TREES := {"west lawn tree": [&"maple", 114], "east lawn tree": [&"oak", 81]}
const KEPT_TREES := {"hammock tree north": 5, "hammock tree south": 37, "treehouse oak": 26}
const HEDGES := ["west side hedge", "driveway hedge", "back fence hedge west", "back fence hedge east", "east fence hedge"]
# Blank slabs in the house app, which only sees them from within. Next door looks at the other side.
const FENCES := ["fence west", "fence north", "fence east", "flanders back fence", "perimeter fence rails"]
const BUSHES := ["bay window shrubs", "dining window shrubs", "porch shrub west", "porch shrub east",
		"patio left shrub", "patio right shrub"]

var paint: ShaderMaterial    # on the bushes: a merged copy that you can walk right up to
var _solid := StaticBody3D.new()
var _load: RefCounted        # the snow on 742's trees (branch_snow.gd)


# Before a yard gets its colliders and before the PC detail grows leaf tips on everything.
static func tuck(yard: Node3D) -> void:
	for label: String in LAWN_TREES.keys() + KEPT_TREES.keys() + HEDGES:
		for part: String in [label, label + " trunk"]:
			var mesh := yard.get_node_or_null(part) as MeshInstance3D
			if mesh:
				mesh.visible = false
				mesh.set_meta(&"no_ink", true)
				mesh.set_meta(&"first", mesh.mesh)
	for label: String in FENCES:
		var mesh := yard.get_node_or_null(label) as MeshInstance3D
		if mesh:
			mesh.visible = false
			mesh.set_meta(&"no_ink", true)
	for label: String in BUSHES:
		var mesh := yard.get_node_or_null(label) as MeshInstance3D
		if mesh:
			mesh.set_meta(&"no_batch", true)


# Every plant that is drawn again, for its outline.
static func hidden(yard: Node3D) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in yard.find_children("*", "MeshInstance3D", true, false):
		if mesh.has_meta(&"first"):
			out.append(mesh)
	return out


func plant(town: Node) -> void:
	var beds := Planter.new()
	var hosts := {}
	for yard: String in ["front-porch", "back-yard"]:
		var root: Node = town.house.get_node_or_null(yard)
		if root == null:
			continue
		for label: String in LAWN_TREES:
			var crown := root.get_node_or_null(label) as MeshInstance3D
			if crown:
				_lawn_tree(beds, crown, LAWN_TREES[label][0], LAWN_TREES[label][1])
				hosts[crown] = LAWN_TREES[label][0]
		for label: String in KEPT_TREES:
			var crown := root.get_node_or_null(label) as MeshInstance3D
			if crown:
				var kind := StringName(label)
				_regrow(kind, crown, root.get_node(label + " trunk"), KEPT_TREES[label])
				beds.add(kind, crown.global_position, 0.0, 1.0, KEPT_TREES[label])
				hosts[crown] = kind
		for label: String in HEDGES:
			var row := root.get_node_or_null(label) as MeshInstance3D
			if row:
				_hedge(beds, row.global_transform * (row.get_meta(&"first") as Mesh).get_aabb())
		for label: String in FENCES.slice(0, 4):
			var old := root.get_node_or_null(label) as MeshInstance3D
			if old:
				_fence(beds, old.global_transform * old.get_aabb())
	_solid.collision_layer = Layers.FURNITURE | Layers.HAND_WORLD
	_solid.collision_mask = 0
	town.landscape.add_child(_solid)
	beds.finish(town.landscape, "Garden of 742", 0.0)
	_bushes(town.house)
	_load = town.weather.snow_play.trees
	for tree: RefCounted in _load.trees:
		var kind: Variant = hosts.get(tree.coat[1].get_parent())
		if kind:
			var patch := town.landscape.get_node("Garden of 742").find_child("%s *" % kind, false, false) as MultiMeshInstance3D
			tree.settled = _shed.bind(patch.multimesh)


# Snow that was shaken off is gone from the drawn tree too. The share of it goes to the shader.
func _shed(amount: float, copies: MultiMesh) -> void:
	if _load.level == 0:
		return    # melting: that is the weather's business
	var what := copies.get_instance_custom_data(0)
	what.a = 1.0 - clampf(amount / (_load.COVER[_load.level] * .86), 0.0, 1.0)
	copies.set_instance_custom_data(0, what)


# A tree from the nursery, as high and as wide as the one it stands in for.
static func _lawn_tree(beds: Planter, crown: MeshInstance3D, kind: StringName, seed: int) -> void:
	var box := crown.global_transform * (crown.get_meta(&"first") as Mesh).get_aabb()
	var grown := Stock.plant(kind, posmod(seed, Stock.VARIANTS[kind]))
	var wide := (box.size.x + box.size.z) * .25 / float(grown.canopy)
	var tall: float = (box.end.y - G) / float(grown.height)
	beds.add(kind, Vector3(crown.global_position.x, G, crown.global_position.z), seed * .7, 1.0, seed, Vector3(wide, tall, wide))


# Rows of clipped hedge along the longer side of the old one.
func _hedge(beds: Planter, box: AABB) -> void:
	# In the house app you walk through these. Next door you do not.
	var shape := BoxShape3D.new()
	shape.size = box.size * Vector3(.9, .88, .9)
	var fixture := CollisionShape3D.new()
	fixture.shape = shape
	fixture.position = box.get_center()
	_solid.add_child(fixture)
	var east := box.size.x > box.size.z
	var long := maxf(box.size.x, box.size.z)
	var pieces := roundi(long / .95)
	var middle := box.get_center()
	var stretch := Vector3(long / pieces, (box.end.y - G) / .86, clampf(minf(box.size.x, box.size.z) / .66, .9, 1.25))
	for k in pieces:
		var along := long * ((k + .5) / pieces - .5)
		beds.add(&"hedge", Vector3(middle.x + (along if east else 0.0), G, middle.z + (0.0 if east else along)),
				0.0 if east else PI * .5, 1.0, 742, stretch)


# The board fence of the other back gardens, where the old slab stands. The boards are on the outside.
func _fence(beds: Planter, box: AABB) -> void:
	var north := box.size.x > box.size.z
	var long := maxf(box.size.x, box.size.z)
	var middle := box.get_center()
	var pieces := roundi(long / 2.0)
	for k in pieces:
		var along := long * ((k + .5) / pieces - .5)
		beds.add(&"board", Vector3(middle.x + (along if north else 0.0), G, middle.z + (0.0 if north else along)),
				PI if north else -PI * .5 if middle.x < 5.0 else PI * .5, 1.0, HONEY, Vector3(long / pieces / 2.0, 1.04, 1.0))


# The old limbs under a new crown: one cloud of rounded lobes, seated where the old lobes were.
static func _regrow(kind: StringName, crown: MeshInstance3D, trunk: MeshInstance3D, seed: int) -> Growth:
	Stock.plant(&"oak", 0)    # the stock grows everything on the first call
	Growth.prepare()
	var reader := Lobes.new()
	var seats: Array[AABB] = []
	var old: Mesh = crown.get_meta(&"first")
	for i in old.get_surface_count():
		seats.append_array(reader._lobes(Lobes.Paint.new(old.surface_get_arrays(i))))
	seats.sort_custom(func(a: AABB, b: AABB) -> bool: return a.get_center().y < b.get_center().y)
	var bounds := old.get_aabb()
	var frame := crown.global_transform.affine_inverse() * trunk.global_transform
	var made := []
	for fine: bool in [true, false]:
		var grown := Growth.new()
		grown.fine = fine
		grown._rng.seed = seed
		grown.trunk = .3
		_bark(grown, trunk.get_meta(&"first"), frame)
		var forks := grown.points.duplicate()
		for seat in seats:
			var at := seat.get_center()
			var r := seat.size * .5
			var tone := lerpf(.24, .82, clampf((at.y - bounds.position.y) / bounds.size.y, 0.0, 1.0))
			grown._lobe(at, r, tone, Growth.FOREST)
			if maxf(r.x, r.z) > .4:
				grown._puffs(at, r, 9, tone + .05, Growth.FOREST)
			_bough(grown, forks, at, r)
		grown._close_over()
		grown._leaf_out()
		made.append(grown)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made[0].arrays())
	mesh.resource_name = kind
	var plain: Growth = made[1]
	Stock._plants[[kind, 0]] = {mesh = mesh, trunk = .3, height = bounds.end.y, canopy = bounds.size.x * .5,
			plain = [plain.points, plain.normals, plain.paints, plain.uv, plain.uv2, Stock._as_points(plain.index)]}
	return made[0]


# In winter the crown is gone, and what held it up has to be there.
static func _bough(grown: Growth, forks: PackedVector3Array, seat: Vector3, r: Vector3) -> void:
	var from := Vector3.ZERO
	var best := INF
	for p in forks:
		var far := p.distance_squared_to(seat) + (4.0 if p.y > seat.y else 0.0)
		if far < best:
			best = far
			from = p
	# The trunk ends in a flat cut. Start in the middle of it and as thick, so the limbs grow out of it.
	var middle := Vector3.ZERO
	var count := 0
	for p in forks:
		if p.distance_squared_to(from) < .06:
			middle += p
			count += 1
	middle /= count
	var stub := clampf(middle.distance_to(from), .05, .2)
	var run := seat - middle
	var level := Vector3(run.x, 0, run.z)
	var thick := minf(stub * .8, clampf(r.x * .09, .04, .1))
	# It goes on up, the way the trunk was growing, and then bends over to the leaves in one long curve.
	var over := middle + run * .2 + Vector3.UP * run.length() * .24
	var arch := func(t: float) -> Vector3: return middle.lerp(over, t).lerp(over.lerp(seat, t), t)
	grown._wood([middle - Vector3.UP * stub * .5, arch.call(.14), arch.call(.3), arch.call(.5), arch.call(.75), seat,
			seat + level * .2 + Vector3.UP * run.length() * .12],
			[stub, lerpf(stub, thick, .6), thick, thick * .75, thick * .6, thick * .45, .008], Growth.BROWN, 9)
	# Growth._limb hangs its twigs on the straight line, which a limb as long as these has left.
	var rng := grown._rng
	for k in 5:
		var root: Vector3 = arch.call(.5 + k * .125)
		var out := (level.normalized().rotated(Vector3.UP, (1.0 if k % 2 else -1.0) * rng.randf_range(.5, 1.1)) + Vector3.UP * rng.randf_range(.5, 1.0)).normalized()
		var reach := clampf(r.x, .5, .95) * rng.randf_range(.8, 1.15)
		var fork := root + out * reach * .5
		grown._wood([root, fork, root + out * reach], [thick * .4, thick * .26, .006], Growth.BROWN, 4, 0.0, Growth.TWIG)
		if grown.fine:
			var side := (out.rotated(Vector3.UP, -.9 if k % 2 else .9) + Vector3.UP * .4).normalized()
			grown._wood([fork, fork + side * reach * .5], [thick * .2, .005], Growth.BROWN, 3, 0.0, Growth.TWIG)


static func _bark(grown: Growth, mesh: Mesh, frame: Transform3D) -> void:
	var tint := Growth.BROWN
	tint.a = Growth.BARK
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = frame * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var first := grown.points.size()
		for k in points.size():
			# These trunks never say how far round a corner is. Below 0 the shader works that out (foliage.gdshader).
			grown._point(points[k], frame.basis * normals[k], tint, Vector2(-.25, points[k].y), .5)
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for k in corners:
			grown.index.push_back(first + k)
		if grown.fine:
			_edges(grown, first, corners)


# Which edges of an old trunk run along it, and how thick it is there. It is made of rings with eight corners. So the shortest
# side of a triangle lies in a ring and tells how wide that is, and the longest goes across.
static func _edges(grown: Growth, first: int, corners: PackedInt32Array) -> void:
	var wide := {}
	var along := PackedInt32Array()
	for f in range(0, corners.size(), 3):
		var sides := []
		for k in 3:
			var a := first + corners[f + k]
			var b := first + corners[f + (k + 1) % 3]
			sides.append([grown.points[a].distance_to(grown.points[b]), a, b])
		sides.sort()
		for k: int in sides[0].slice(1):
			var at := grown.points[k].snappedf(.001)
			wide[at] = minf(wide.get(at, INF), sides[0][0] * .5 / sin(PI / 8.0))
		along.append_array(sides[1].slice(1))
	for k in along:
		grown._thick.push_back(wide[grown.points[k].snappedf(.001)])
	grown._along.append_array(along)


# The house's own bushes, in the format of the town's merged copies.
func _bushes(house: Node3D) -> void:
	Stock.paints()
	paint = Stock.afar.duplicate()
	paint.set_shader_parameter("detail", 0.0)
	var tint := Growth.BOX
	tint.a = Growth.NEEDLE
	for yard: String in ["front-porch", "back-yard"]:
		for label: String in BUSHES:
			var bush := house.get_node_or_null(yard + "/" + label) as MeshInstance3D
			if bush == null or bush.mesh == null:
				continue
			var frame := bush.global_transform
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			var points := PackedVector3Array()
			var normals := PackedVector3Array()
			var index := PackedInt32Array()
			var leaf := PackedVector2Array()
			var tone := PackedVector2Array()
			for i in bush.mesh.get_surface_count():
				var arrays := bush.mesh.surface_get_arrays(i)
				var first := points.size()
				points.append_array(arrays[Mesh.ARRAY_VERTEX])
				normals.append_array(arrays[Mesh.ARRAY_NORMAL])
				for k: int in arrays[Mesh.ARRAY_INDEX]:
					index.push_back(first + k)
				# The middle, the light and the dark of the old three paints.
				var light: float = [.38, .6, .14][mini(i, 2)]
				for k in range(first, points.size()):
					leaf.push_back(Vector2(.13 * i, .3))
					tone.push_back(Vector2(light, maxf(0.0, (frame * points[k]).y - G)))
			var colours := PackedColorArray()
			colours.resize(points.size())
			colours.fill(tint)
			var middle := frame * bush.mesh.get_aabb().get_center()
			var roots := PackedColorArray()
			roots.resize(points.size())
			roots.fill(Color(middle.x, middle.z, .5, .5))
			a[Mesh.ARRAY_VERTEX] = points
			a[Mesh.ARRAY_NORMAL] = normals
			a[Mesh.ARRAY_COLOR] = colours
			a[Mesh.ARRAY_TEX_UV] = leaf
			a[Mesh.ARRAY_TEX_UV2] = tone
			a[Mesh.ARRAY_CUSTOM0] = roots.to_byte_array().to_float32_array()
			a[Mesh.ARRAY_INDEX] = index
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {},
					Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			bush.mesh = mesh
			bush.set_surface_override_material(0, paint)
