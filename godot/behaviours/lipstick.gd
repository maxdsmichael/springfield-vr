# Behaviour "lipstick": Marge's sculpted black, gold & 45°-beveled ruby-red vanity lipstick.
#
# Touch the beveled ruby-red bullet tip to Marge's vanity mirror (or any bathroom mirror in the house!)
# and glide your hand across the glass to draw fine cel-red 3D strokes (smiley faces, notes) right on the
# inner mirror surface. Wiping the mirror with your bare hand, a cloth towel, torn paper, or a pulled
# tissue erases the marks!
extends Node3D

const TIP_LOCAL := Vector3(0.0, 0.082, 0.0)

var app: Node
var prop: MeshInstance3D
var carried: Carried
var marks_drawn := 0

var _stroke_id := 1
var _touching_mirror := false
var _tip_local := TIP_LOCAL


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	carried = prop.get_meta("carried", null)
	if carried == null:
		set_physics_process(false)
		return

	var box := prop.mesh.get_aabb() if prop.mesh != null else AABB(Vector3(-0.011, 0.0, -0.011), Vector3(0.022, 0.075, 0.022))
	var cx := box.get_center().x
	var cz := box.get_center().z
	var y0 := box.position.y
	var total_h := maxf(box.size.y, 0.074)

	# Hide any old baked crease/outline child from the raw low-poly block so our sculpted 3-part
	# cosmetic tube (matte-black base + gold swivel sleeve + 45°-beveled ruby bullet) is crisp:
	for ch in prop.get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).visible = false

	# 1. Matte-black designer square-chamfered base case (bottom 44% of tube):
	var base_h := total_h * 0.44
	var base_box := BoxMesh.new()
	base_box.size = Vector3(0.020, base_h, 0.020)
	var base_st := SurfaceTool.new()
	base_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	base_st.append_from(base_box, 0, Transform3D(Basis.IDENTITY, Vector3(cx, y0 + base_h * 0.5, cz)))
	prop.mesh = base_st.commit()
	var black_mat := StandardMaterial3D.new()
	black_mat.albedo_color = Color("#1F1A22")
	black_mat.roughness = 0.75
	black_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	prop.material_override = black_mat
	app.house.outline(prop)

	# 2. Gleaming gold metallic swivel cylinder + gold ring collar (middle 30%):
	var gold_h := total_h * 0.30
	var gold_mi := MeshInstance3D.new()
	gold_mi.name = "lipstick gold sleeve"
	var gold_st := SurfaceTool.new()
	gold_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var collar := CylinderMesh.new()
	collar.top_radius = 0.0102
	collar.bottom_radius = 0.0102
	collar.height = 0.004
	collar.radial_segments = 14
	gold_st.append_from(collar, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.002, 0.0)))
	var sleeve := CylinderMesh.new()
	sleeve.top_radius = 0.0086
	sleeve.bottom_radius = 0.0088
	sleeve.height = gold_h
	sleeve.radial_segments = 14
	gold_st.append_from(sleeve, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, gold_h * 0.5, 0.0)))
	gold_mi.mesh = gold_st.commit()
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#E8B93C")
	gold_mat.roughness = 0.55
	gold_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	gold_mi.material_override = gold_mat
	gold_mi.position = Vector3(cx, y0 + base_h, cz)
	prop.add_child(gold_mi)
	app.house.outline(gold_mi)

	# 3. Sculpted 45°-beveled ruby-red lipstick bullet cresting out of the gold sleeve:
	var bullet_h := total_h * 0.33
	var nib := MeshInstance3D.new()
	nib.name = "lipstick nib"
	nib.mesh = _build_beveled_bullet(0.0074, bullet_h, 16)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color("#D91E36")
	rmat.roughness = 0.45
	rmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	nib.material_override = rmat
	nib.position = Vector3(cx, y0 + base_h + gold_h - 0.002, cz)
	_tip_local = nib.position + Vector3(0.0, bullet_h, -0.003)
	prop.add_child(nib)
	app.house.outline(nib)

	carried.taken.connect(func(hand: XRController3D):
		_align_pen_grip(hand)
		_stroke_id += 1
		_touching_mirror = false
		set_physics_process(true))
	carried.released.connect(func(_hand: XRController3D):
		_touching_mirror = false
		set_physics_process(false))
	set_physics_process(false)


static func _build_beveled_bullet(radius: float, height: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_bot: Array[Vector3] = []
	var ring_top: Array[Vector3] = []
	var bevel_low := height * 0.50
	for i in segs:
		var a := TAU * float(i) / float(segs)
		var x := cos(a) * radius
		var z := sin(a) * radius
		# Slanted 45° cosmetic flat face facing +Z, peaking at -Z:
		var t := (-sin(a) + 1.0) * 0.5
		var top_y := lerpf(bevel_low, height, t)
		var taper := lerpf(1.0, 0.86, t)
		ring_bot.append(Vector3(x, 0.0, z))
		ring_top.append(Vector3(x * taper, top_y, z * taper))

	var top_center := Vector3.ZERO
	for v in ring_top:
		top_center += v
	top_center /= float(segs)
	var bevel_n := Vector3(0.0, 0.72, 0.69).normalized()

	for i in segs:
		var j := (i + 1) % segs
		var b0 := ring_bot[i]
		var b1 := ring_bot[j]
		var t0 := ring_top[i]
		var t1 := ring_top[j]
		var n0 := Vector3(b0.x, 0.0, b0.z).normalized()
		var n1 := Vector3(b1.x, 0.0, b1.z).normalized()

		# Cylindrical side wall:
		st.set_normal(n0); st.add_vertex(b0)
		st.set_normal(n0); st.add_vertex(t0)
		st.set_normal(n1); st.add_vertex(t1)

		st.set_normal(n0); st.add_vertex(b0)
		st.set_normal(n1); st.add_vertex(t1)
		st.set_normal(n1); st.add_vertex(b1)

		# Slanted 45° beveled cosmetic top cap:
		st.set_normal(bevel_n); st.add_vertex(top_center)
		st.set_normal(bevel_n); st.add_vertex(t1)
		st.set_normal(bevel_n); st.add_vertex(t0)

	return st.commit()


func _align_pen_grip(hand: XRController3D) -> void:
	if hand == null or carried == null:
		return
	# Point the lipstick bullet forward along the controller's extended fingers (-Z) like a marker pen
	# whenever grabbed by a tracked VR hand (leave un-tracked test controller grips undisturbed):
	if not hand.get_has_tracking_data():
		return
	var target_up := (-hand.global_basis.z).normalized()
	var ref_right := hand.global_basis.x.normalized()
	var fwd := target_up.cross(ref_right).normalized()
	var right_ax := target_up.cross(-fwd).normalized()
	var world_basis := Basis(right_ax, target_up, -fwd).orthonormalized()
	var grip_origin := hand.global_transform * Hands.GRIP - world_basis * Vector3(0.0, 0.025, 0.0)
	carried._grip = hand.global_transform.affine_inverse() * Transform3D(world_basis, grip_origin)
	var seen_hand := Hands.collision_hand(hand)
	if seen_hand != null:
		var anchor := seen_hand.get_parent() as Node3D
		if anchor != null and anchor != hand:
			anchor.transform = carried._grip.affine_inverse()


func tip_world() -> Vector3:
	return carried.body.to_global(_tip_local)


func _physics_process(_dt: float) -> void:
	if carried == null or carried.holder == null:
		set_physics_process(false)
		return
	var tip := tip_world()
	var on_any := false
	for m: Node in get_tree().get_nodes_in_group("mirrors"):
		if m.has_method("project_point") and m.has_method("add_lipstick_point"):
			var proj: Dictionary = m.project_point(tip)
			if proj.inside and absf(float(proj.dist)) <= 0.045:
				on_any = true
				if m.add_lipstick_point(tip, _stroke_id):
					marks_drawn += 1
					Haptics.pulse(carried.holder, 0.16, 0.020, 160.0)
				break
	if not on_any and _touching_mirror:
		_stroke_id += 1
	_touching_mirror = on_any
