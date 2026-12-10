# Behaviour "hutch": the china hutch's sounds. Its doors, drawer and the china in it are all shared parts
# from the spec (hinges, a slide, loose things that break); this only adds what you hear.
#
# How it sounds: a glass door that swings shut closes with a wooden knock and a little chink of its
# glass; one of the cupboard doors below closes with a duller knock. Opening a door clicks its catch.
#
# It finds the doors by name: the glass doors are the hutch's own parts ("moving hutch door ..."), and
# the cupboard doors are the "hutch base" cupboard's ("hutch base door 1", "door 2").
extends Node3D

var app: Node
var prop: Node3D


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	var room: Node3D = get_meta("room")
	var found := 0
	for node: Node in room.find_children("*hutch*door*", "Node3D", true, false):
		var hinges := node.find_children("*", "Hinge", false, false)
		if hinges.is_empty():
			continue
		var hinge: Hinge = hinges[0]
		var glass := String(node.name).begins_with("moving hutch door")
		if glass and node is MeshInstance3D:
			_fit_door_glass(node as MeshInstance3D, hinge)
		hinge.shut.connect(func(): Sounds.play("hutch_glass_shut" if glass else "hutch_door_shut", hinge.part.global_position))
		hinge.opened.connect(func(): Sounds.play("knob_click", hinge.part.global_position, -8.0, 0.8))
		found += 1
	print("HUTCH %s: %d doors" % [prop.name, found])


func _fit_door_glass(door_node: MeshInstance3D, hinge: Hinge) -> void:
	if door_node.mesh == null:
		return
	var dbox := door_node.mesh.get_aabb()
	var gw := maxf(dbox.size.x - 0.118, 0.12)
	var gh := maxf(dbox.size.y - 0.114, 0.20)
	var mid := dbox.get_center()

	# Strip any opaque cap or fill polygons spanning across the open glass window inside the wooden stiles:
	if door_node.mesh is ArrayMesh:
		var am := door_node.mesh as ArrayMesh
		var new_mesh := ArrayMesh.new()
		var new_ov: Array[Material] = []
		var ink_st := SurfaceTool.new()
		ink_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var has_ink := false
		for s in am.get_surface_count():
			var arr := am.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.is_empty():
				idx.resize(verts.size())
				for k in verts.size():
					idx[k] = k
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var kept := 0
			for t in idx.size() / 3:
				var a := verts[idx[t * 3]]
				var b := verts[idx[t * 3 + 1]]
				var c := verts[idx[t * 3 + 2]]
				var tc := (a + b + c) / 3.0
				var tri_box := AABB(a, Vector3.ZERO).expand(b).expand(c)
				var spans_hole := tri_box.size.x > gw * 0.7 and tri_box.size.y > gh * 0.7
				var inside_hole := absf(tc.x - mid.x) < gw * 0.46 and absf(tc.y - mid.y) < gh * 0.46
				if spans_hole or inside_hole:
					continue
				for k in 3:
					var vi := idx[t * 3 + k]
					if norms.size() == verts.size():
						st.set_normal(norms[vi])
						ink_st.set_normal(norms[vi])
					if uvs.size() == verts.size():
						st.set_uv(uvs[vi])
					st.add_vertex(verts[vi])
					ink_st.add_vertex(verts[vi])
					has_ink = true
				kept += 1
			if kept > 0:
				new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
				new_mesh.surface_set_name(new_mesh.get_surface_count() - 1, am.surface_get_name(s))
				var bm_orig := am.surface_get_material(s)
				if bm_orig != null:
					new_mesh.surface_set_material(new_mesh.get_surface_count() - 1, bm_orig)
				new_ov.append(door_node.get_surface_override_material(s))
		if new_mesh.get_surface_count() > 0:
			door_node.mesh = new_mesh
			for s in new_ov.size():
				door_node.set_surface_override_material(s, new_ov[s])
			for child in door_node.get_children():
				if child is MeshInstance3D and child.material_override == app.house.ink_material:
					(child as MeshInstance3D).mesh = ink_st.commit() if has_ink else ArrayMesh.new()

	var gz := dbox.position.z + 0.006   # just inside the rear (-Z in Godot = +Y north in room) glazed rabbet
	var pane := MeshInstance3D.new()
	pane.name = "hutch door glass"
	pane.set_meta("no_ink", true)
	var bm := BoxMesh.new()
	bm.size = Vector3(gw, gh, 0.003)
	pane.mesh = bm
	var gmat := StandardMaterial3D.new()
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gmat.roughness = 0.2
	gmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	gmat.albedo_color = Color(0.76, 0.89, 0.96, 0.18)
	pane.material_override = gmat
	pane.position = Vector3(mid.x, mid.y, gz)
	door_node.add_child(pane)
	if hinge and hinge.body:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(gw, gh, 0.012)
		cs.shape = shape
		hinge.body.add_child(cs)
		cs.global_transform = pane.global_transform
