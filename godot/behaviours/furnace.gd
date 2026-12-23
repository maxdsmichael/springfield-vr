# Behaviour "furnace": the upright gas furnace on the basement's north wall.
#
# Swing open the hinged sheet-metal burner access door ("moving furnace burner door") to inspect the
# dark firebox and four roaring blue-and-orange cel gas burner ribbons inside (registered in Fire.GROUP).
extends Node3D

var app: Node
var prop: Node3D
var door: Hinge
var flame_roots: Array[Node3D] = []
var lit_burners: Array[bool] = [true, true, true, true]
var _heat_time := 0.0


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop
	var door_part := prop.find_child("moving furnace burner door", true, false)
	if door_part:
		var hinges := door_part.find_children("*", "Hinge", false, false)
		if not hinges.is_empty():
			door = hinges[0]
			door.opened.connect(func(): set_physics_process(lit_burners.has(true)))
			door.shut.connect(func(): set_physics_process(false))
			door.opened.connect(func(): Sounds.play("mirror_cabinet_open", door.part.global_position, -2.0, 0.78))
			door.shut.connect(func(): Sounds.play("laundry_shut", door.part.global_position, -3.0, 0.88))
		if door_part is MeshInstance3D:
			_fit_sight_glass(door_part as MeshInstance3D)

	var box := (prop as MeshInstance3D).mesh.get_aabb()
	var base_y := box.position.y
	# Dark recessed combustion chamber behind the hinged lower burner door:
	var chamber := MeshInstance3D.new()
	chamber.name = "furnace firebox"
	var cm := BoxMesh.new()
	cm.size = Vector3(0.52, 0.46, 0.36)
	chamber.mesh = cm
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cmat.albedo_color = Color(0.07, 0.06, 0.08)
	chamber.material_override = cmat
	# Furnace faces south (+Z_godot); its front face is at local z ≈ +0.34:
	chamber.position = Vector3(0.0, base_y + 0.37, 0.14)
	prop.add_child(chamber)

	var pipe_mat := StandardMaterial3D.new()
	pipe_mat.albedo_color = Color("#3D4449")
	var pipe_mesh := CylinderMesh.new()
	pipe_mesh.top_radius = 0.012
	pipe_mesh.bottom_radius = 0.012
	pipe_mesh.height = 0.30
	pipe_mesh.radial_segments = 8

	var blue_mat := StandardMaterial3D.new()
	blue_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blue_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	blue_mat.albedo_color = Color(0.24, 0.68, 1.0)
	var tip_mat := StandardMaterial3D.new()
	tip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tip_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tip_mat.albedo_color = Color(1.0, 0.62, 0.16)
	var cone_mesh := PrismMesh.new()
	cone_mesh.size = Vector3(0.038, 0.088, 0.024)
	var core_mesh := PrismMesh.new()
	core_mesh.size = Vector3(0.024, 0.056, 0.028)
	var tubes: Array[MeshInstance3D] = []

	for i in 4:
		var x_off := -0.15 + float(i) * 0.10
		var tube := MeshInstance3D.new()
		tube.mesh = pipe_mesh
		tube.material_override = pipe_mat
		tube.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x_off, base_y + 0.21, 0.16))
		prop.add_child(tube)
		tubes.append(tube)

		var f_root := Node3D.new()
		f_root.name = "burner flame %d" % (i + 1)
		f_root.position = Vector3(x_off, base_y + 0.25, 0.24)
		var outer := MeshInstance3D.new()
		outer.mesh = cone_mesh
		outer.material_override = tip_mat
		f_root.add_child(outer)
		var inner := MeshInstance3D.new()
		inner.mesh = core_mesh
		inner.material_override = blue_mat
		f_root.add_child(inner)
		prop.add_child(f_root)
		flame_roots.append(f_root)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/fires.gd").furnace(prop, chamber, tubes, flame_roots, app.house)
	add_to_group(Fire.GROUP)
	set_physics_process(false)


# Nothing can reach a burner while the access door is latched.
func _physics_process(dt: float) -> void:
	_heat_time += dt
	if _heat_time < 0.16:
		return
	for i in flame_roots.size():
		if lit_burners[i]:
			Fire.scorch_above(get_world_3d(), flame_roots[i].global_position, 0.058, 0.10, _heat_time)
	_heat_time = 0.0


func flame_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for i in flame_roots.size():
		if i < lit_burners.size() and lit_burners[i]:
			pts.append(flame_roots[i].global_position)
	return pts


# Carves a real rectangular sight-glass aperture through `moving furnace burner door` right behind
# `furnace flame window` and converts `furnace flame window` into translucent heat-resistant glass so
# you can peer inside and see the four roaring blue-and-orange gas burner flames when the door is shut!
func _fit_sight_glass(door_mi: MeshInstance3D) -> void:
	var win := door_mi.find_child("furnace flame window", false, false) as MeshInstance3D
	if win == null or win.mesh == null:
		return
	var gmat := StandardMaterial3D.new()
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gmat.roughness = 0.2
	gmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	gmat.albedo_color = Color(0.96, 0.72, 0.36, 0.26)
	win.material_override = gmat
	win.set_meta("no_ink", true)
	for child in win.get_children():
		if child is MeshInstance3D and app and "house" in app and child.material_override == app.house.ink_material:
			(child as MeshInstance3D).mesh = ArrayMesh.new()

	var dbox := door_mi.mesh.get_aabb()
	var wbox := win.transform * win.mesh.get_aabb()
	var hx0 := maxf(dbox.position.x + 0.01, wbox.position.x)
	var hx1 := minf(dbox.end.x - 0.01, wbox.end.x)
	var hy0 := maxf(dbox.position.y + 0.01, wbox.position.y)
	var hy1 := minf(dbox.end.y - 0.01, wbox.end.y)
	if hx1 <= hx0 or hy1 <= hy0:
		return

	var base_mat := door_mi.get_active_material(0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var strips := [
		AABB(Vector3(dbox.position.x, dbox.position.y, dbox.position.z), Vector3(dbox.size.x, hy0 - dbox.position.y, dbox.size.z)),
		AABB(Vector3(dbox.position.x, hy1, dbox.position.z), Vector3(dbox.size.x, dbox.end.y - hy1, dbox.size.z)),
		AABB(Vector3(dbox.position.x, hy0, dbox.position.z), Vector3(hx0 - dbox.position.x, hy1 - hy0, dbox.size.z)),
		AABB(Vector3(hx1, hy0, dbox.position.z), Vector3(dbox.end.x - hx1, hy1 - hy0, dbox.size.z)),
	]
	for sb: AABB in strips:
		if sb.size.x <= 0.0005 or sb.size.y <= 0.0005:
			continue
		var bm := BoxMesh.new()
		bm.size = sb.size
		st.append_from(bm, 0, Transform3D(Basis.IDENTITY, sb.get_center()))
	var carved := st.commit()
	if base_mat != null and carved.get_surface_count() > 0:
		carved.surface_set_material(0, base_mat)
	door_mi.mesh = carved
	if base_mat != null:
		door_mi.set_surface_override_material(0, base_mat)
		Stuff.whole(door_mi, "painted_metal")
	for child in door_mi.get_children():
		if child is MeshInstance3D and app and "house" in app and child.material_override == app.house.ink_material:
			(child as MeshInstance3D).mesh = carved


func douse_at(at: Vector3, radius: float, litres: float) -> bool:
	if litres < 0.002 or (door != null and door.angle() < deg_to_rad(10.0)):
		return false
	var any_out := false
	for i in flame_roots.size():
		if not lit_burners[i]:
			continue
		if flame_roots[i].global_position.distance_to(at) <= radius + 0.09:
			lit_burners[i] = false
			flame_roots[i].visible = false
			Fire.spawn_steam_burst(self, flame_roots[i].global_position, 0.45)
			any_out = true
	if any_out:
		Fire.changed()
		if not lit_burners.has(true):
			set_physics_process(false)
	return any_out


func tidy() -> void:
	set_physics_process(false)
	_heat_time = 0.0
	for i in flame_roots.size():
		lit_burners[i] = true
		flame_roots[i].visible = true
	Fire.changed()
	if door:
		door.set_angle(0.0)
