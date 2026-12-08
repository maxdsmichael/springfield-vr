# Behaviour "lipstick": Marge's ruby-red vanity lipstick.
#
# Touch the sculpted red bullet tip to Marge's vanity mirror (or any bathroom mirror in the house!)
# and glide your hand across the glass to draw smooth cel-red 3D strokes right on the mirror surface.
# Wiping the mirror with your bare hand, a cloth towel, torn paper, or a pulled tissue erases the marks!
extends Node3D

const TIP_LOCAL := Vector3(0.0, 0.084, 0.0)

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

	var box := prop.mesh.get_aabb() if prop.mesh != null else AABB(Vector3(-0.011, -0.037, -0.011), Vector3(0.022, 0.075, 0.022))
	var top_mid := Vector3(box.get_center().x, box.end.y, box.get_center().z)

	# Sculpted ruby-red lipstick bullet tip cresting the gold/plastic tube:
	var nib := MeshInstance3D.new()
	nib.name = "lipstick nib"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0045
	cm.bottom_radius = 0.0075
	cm.height = 0.018
	cm.radial_segments = 10
	nib.mesh = cm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color("#D92038")
	rmat.roughness = 0.35
	nib.material_override = rmat
	nib.position = top_mid + Vector3(0.0, 0.005, 0.0)
	_tip_local = nib.position + Vector3(0.0, 0.009, 0.0)
	prop.add_child(nib)
	app.house.outline(nib)

	carried.taken.connect(func(_hand: XRController3D):
		_stroke_id += 1
		_touching_mirror = false
		set_physics_process(true))
	carried.released.connect(func(_hand: XRController3D):
		_touching_mirror = false
		set_physics_process(false))
	set_physics_process(false)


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
					Haptics.pulse(carried.holder, 0.18, 0.024, 155.0)
				break
	if not on_any and _touching_mirror:
		_stroke_id += 1
	_touching_mirror = on_any
