# What the town's own shapes are made of (docs/materials.md): every corner knows its place in its piece, in metres,
# a copy and a slope keep it, and every name in a table is a stuff we have.
extends Node

const Solids := preload("res://town/exteriors/solids.gd")
const Builder := preload("res://town/streetscape/mesh_builder.gd")
const WOOD := Color("8a5a33")
const METAL := Color("c9a43a")
const PLAIN := Color("4477aa")
var _bad := 0


func run(app: Node) -> void:
	_check(Stuff.on(), "the materials are built")
	var made := {WOOD: "oak", METAL: "brass"}
	_check(Stuff.find(made, WOOD) == "oak" and Stuff.find(made, WOOD.darkened(.3)) == "oak" and Stuff.find(made, METAL.lightened(.2)) == "brass"
			and Stuff.find(made, PLAIN) == "" and Stuff.find(made, Color.BLACK) == "" and Stuff.find(made, Color.WHITE) == "", "a shade counts as its colour, another colour does not")

	var b := Solids.new()
	b.made = made
	b.frame = Transform3D(Basis(Vector3.UP, .7).scaled(Vector3.ONE * 2.0), Vector3(30, 1, -20))
	b.box(Vector3.ZERO, Vector3(.1, 1.0, .2), WOOD)
	b.box(Vector3.ONE, Vector3.ONE, PLAIN)
	b.rod(Vector3.ZERO, Vector3(0, 0, .8), .02, METAL)
	b.turn(Vector3.ZERO, Vector3.UP, [WOOD, Vector2(.2, 0), Vector2(.2, .03), METAL, Vector2(.1, .05)], 12)
	b.panel(0, 0, 0, .3, .9, WOOD)
	var mesh := b.mesh_with(null)
	_look(mesh, "boxes, rods and panels")
	var own: PackedFloat32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	var reach := _reach(own, 0, 24)
	_check(reach.is_equal_approx(Vector3(2.0, .4, .2)), "a box's longest side is its grain %s" % reach)
	_check(own.slice(24 * 4, 48 * 4).count(0.0) == 96, "a colour that is not in the table stays plain")
	reach = _reach(own, own.size() / 4 - 4, own.size() / 4)
	_check(reach.is_equal_approx(Vector3(1.8, 0, .6)), "a tall panel has upright grain %s" % reach)
	var deck := Solids.new()
	deck.made = {WOOD: "floorboards"}
	deck.box(Vector3(7, 0, 0), Vector3(3, .1, 1), WOOD)
	reach = _reach(deck.mesh_with(null).surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0], 0, 24)
	_check(reach.is_equal_approx(Vector3(3, 1, .1)), "the boards of a deck lie side by side %s" % reach)
	var pair := Solids.new()
	b.stamp(pair)
	b.stamp(pair, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * .5), Vector3(4, 0, 0)))
	pair.box(Vector3.ZERO, Vector3.ONE, WOOD)
	mesh = pair.mesh_with(null)
	_look(mesh, "copies")
	var copy: PackedFloat32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	reach = _reach(copy, own.size() / 4, own.size() / 4 + 24)
	_check(reach.is_equal_approx(Vector3(1.0, .2, .1)) and copy[own.size()] != own[0], "a copy half as big is cut from another piece %s" % reach)

	var props := Builder.new()
	props.made = made
	props.add_box(Transform3D(Basis(Vector3.UP, .4), Vector3(5, 0, 5)), Vector3(.1, .2, 1.5), WOOD)
	props.add_lathe(Transform3D.IDENTITY, [[0, .1], [.5, .1, METAL], [1.2, .05]], 8, WOOD)
	props.add_tube(PackedVector3Array([Vector3.ZERO, Vector3(0, 1, 0), Vector3(1, 1.5, 0)]), PackedFloat32Array([.05, .05, .03]), 6, METAL, METAL.darkened(.3))
	props.add_bevel_box_y(Transform3D.IDENTITY, .4, 0, .3, .5, .03, WOOD, WOOD.lightened(.1))
	mesh = props.commit(null)
	_look(mesh, "street furniture")
	reach = _reach(mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0], 0, 24)
	_check(reach.is_equal_approx(Vector3(1.5, .1, .2)), "a street box too %s" % reach)

	var block := Solids.new()
	block.edge = .01
	block.box(Vector3.UP, Vector3(.1, 1.0, .2), WOOD)
	props = Builder.new()
	props.edge = .01
	props.add_box(Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.UP), Vector3(.1, 1.0, .2), WOOD)
	for soft: Mesh in [block.mesh_with(null), props.commit(null)]:
		var arrays := soft.surface_get_arrays(0)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var inside := 0.0      # what a closed shape holds, if every face looks out
		for i in range(0, ids.size(), 3):
			inside -= at[ids[i]].dot(at[ids[i + 1]].cross(at[ids[i + 2]])) / 6.0
		_check(at.size() == 24 and ids.size() == 132 and is_equal_approx(inside, .0197467), "a box with soft edges is closed %.7f" % inside)

	# Down a slope: more corners, and all of them still know.
	var land: RefCounted = app.terrain
	b = Solids.new()
	b.made = made
	b.land = land
	for i in 40:
		b.box(Vector3(land.xs[0] + 8.0 + 12.0 * i, land.G + .5, land.zs[-1] - 20.0), Vector3(11, 1, .1), WOOD if i % 2 else METAL)
	var corners := b._points.size()
	b.bake(self, "Fence", null, 0)
	mesh = (get_child(-1) as MeshInstance3D).mesh
	_look(mesh, "a fence on a hill (%d corners from %d)" % [mesh.surface_get_array_len(0), corners])

	var wrong := []
	var tables := 0
	for file in _scripts("res://town"):
		var consts: Dictionary = (load(file) as GDScript).get_script_constant_map()
		for label: String in consts:
			if not label.begins_with("MADE"):
				continue
			tables += 1
			for known: Color in consts[label]:
				var word: String = consts[label][known]
				if Stuff.kind(word.get_slice("/", 0)) < 1.0 or "/" in word and not word.get_slice("/", 1) in ["x", "y", "z"]:
					wrong.append("%s %s: %s" % [file.trim_prefix("res://town/"), label, word])
	_check(wrong.is_empty() and tables > 0, "%d tables name stuffs that exist %s" % [tables, wrong])

	var all := 0
	var dressed := 0
	var torn := []
	var most := {}
	for part: MeshInstance3D in app.find_children("*", "MeshInstance3D", true, false):
		if not part.mesh is ArrayMesh or app.house.is_ancestor_of(part):
			continue
		for s in part.mesh.get_surface_count():
			all += part.mesh.surface_get_array_len(s)
			var paint := part.get_active_material(s) as ShaderMaterial
			if Stuff.kept(part.mesh, s) and (paint == null or "place(VERTEX, CUSTOM0)" in paint.shader.code):   # plants keep other things there
				dressed += part.mesh.surface_get_array_len(s)
				most[part.mesh.surface_get_array_len(s)] = app.get_path_to(part)
				if _torn(part.mesh, s):
					torn.append(app.get_path_to(part))
	_check(torn.is_empty(), "no triangle in town is of two stuffs %s" % [torn.slice(0, 5)])
	print("  corners in town %d, with a place in a stuff %d (%.1f MB)" % [all, dressed, dressed * 16 / 1048576.0])
	var sizes := most.keys()
	sizes.sort()
	for size: int in sizes.slice(-5):
		print("    ", size, " ", most[size])
	print("MATERIALS ", "ok" if _bad == 0 else "FAILED %d" % _bad)
	get_tree().quit(1 if _bad else 0)


func _look(mesh: ArrayMesh, what: String) -> void:
	_check(Stuff.kept(mesh, 0) != 0 and mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0].size() == mesh.surface_get_array_len(0) * 4
			and not _torn(mesh, 0), what)


# A triangle whose corners name two stuffs would show every stuff in between. One stretched in its piece would smear.
func _torn(mesh: ArrayMesh, surface: int) -> bool:
	var arrays := mesh.surface_get_arrays(surface)
	var own: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for t in range(0, index.size(), 3):
		var w := own[index[t] * 4 + 3]
		if own[index[t + 1] * 4 + 3] != w or own[index[t + 2] * 4 + 3] != w or w > 0.0 and w < 1.0:
			return true
	return false


func _reach(own: PackedFloat32Array, from: int, to: int) -> Vector3:
	var box := AABB(Vector3(own[from * 4], own[from * 4 + 1], own[from * 4 + 2]), Vector3.ZERO)
	for i in range(from, to):
		box = box.expand(Vector3(own[i * 4], own[i * 4 + 1], own[i * 4 + 2]))
	return box.size.snappedf(.001)


func _scripts(folder: String) -> PackedStringArray:
	var out := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			out.append(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		out.append_array(_scripts(folder.path_join(inner)))
	return out


func _check(ok: bool, what: String) -> void:
	print("  ", "ok   " if ok else "FAIL ", what)
	_bad += int(not ok)
