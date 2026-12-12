# Behaviour "tissue_box": Marge's vanity pop-up facial tissue box.
#
# Pinch the white folded tissue cresting out of the top slot to pull out a loose fluttering tissue
# ("Loose tissue", Carried) straight into your hand while the next tissue pops up! Pulled tissues wipe
# water puddles, steamed bathroom mirrors, and lipstick drawings clean.
extends Node3D

const MAX_TISSUES := 8
const TISSUE_COLOUR := Color(0.97, 0.97, 0.95)

var app: Node
var prop: MeshInstance3D
var box_carried: Carried
var slot_pull: Holdable
var tissues: Array[Carried] = []
var pulled_count := 0

var _crest_mesh: MeshInstance3D


class TissueSlotPull extends Holdable:
	var owner_box: Node

	func _init(tb: Node) -> void:
		owner_box = tb
		priority = 2
		within = 0.05   # the tissue, not the box below it: a hand round the box is 6 cm or more from here
		locks_hand = false

	func reach(point: Vector3) -> float:
		return point.distance_to(owner_box._crest_mesh.global_position)

	func _reach_frame() -> Node3D:
		return owner_box._crest_mesh

	func _reach_box() -> AABB:
		return AABB(Vector3(-0.035, -0.03, -0.02), Vector3(0.07, 0.06, 0.04))

	func where() -> Vector3:
		return owner_box._crest_mesh.global_position


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	box_carried = prop.get_meta("carried", null)

	_crest_mesh = MeshInstance3D.new()
	_crest_mesh.name = "pop up tissue"
	var qm := BoxMesh.new()
	qm.size = Vector3(0.068, 0.056, 0.004)
	_crest_mesh.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = TISSUE_COLOUR
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_crest_mesh.material_override = mat
	# Standing up out of the game's own tissue, its foot in it. At 13.8 cm it floated 1.5 cm above it.
	_crest_mesh.transform = Transform3D(Basis(Vector3.FORWARD, deg_to_rad(14.0)), Vector3(0.0, 0.118, 0.0))
	prop.add_child(_crest_mesh)
	app.house.box_lines(_crest_mesh, AABB(-qm.size * 0.5, qm.size))

	slot_pull = TissueSlotPull.new(self)
	_crest_mesh.add_child(slot_pull)
	slot_pull.taken.connect(_on_slot_pulled)
	set_physics_process(false)


func _on_slot_pulled(hand: XRController3D) -> void:
	pull_tissue(hand)


func pull_tissue(hand: XRController3D = null) -> Carried:
	var spawn_at := _crest_mesh.global_position + Vector3(0.0, 0.03, 0.0)
	var size := Vector3(0.14, 0.14, 0.004)
	var body := RigidBody3D.new()
	body.name = "Loose tissue"
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.14, 0.14, 0.008)
	col.shape = bs
	body.add_child(col)

	var looks := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	looks.mesh = bm
	looks.material_override = _crest_mesh.material_override
	body.add_child(looks)
	app.house.box_lines(looks, AABB(-size * 0.5, size))

	var box := AABB(-size * 0.5, size)
	Matter.apply(body, box, {"material": "paper", "mass": 0.015})
	body.linear_damp = 3.2   # flutters gently like light tissue paper!
	add_child(body)
	body.global_position = spawn_at

	var c := Carried.new()
	c.box = box
	c.kind = Matter.of({"material": "paper"})
	body.add_child(c)
	tissues.append(c)
	pulled_count += 1
	while tissues.size() > MAX_TISSUES:
		_discard_tissue(tissues.pop_front())

	Sounds.play("paper_rustle", spawn_at, -3.0, randf_range(1.05, 1.22))
	if hand != null:
		Haptics.tap(hand, 0.35)
		app.grabber.call_deferred("take", hand, c)
	return c


func _discard_tissue(c: Carried) -> void:
	if not is_instance_valid(c) or not is_instance_valid(c.body):
		return
	if c.holder:
		app.grabber.release(c.holder)
	for lines in c.body.find_children("*", "MeshInstance3D", true, false):
		app.house.line_nodes.erase(lines)
	c.body.queue_free()


func tidy() -> void:
	for c in tissues:
		_discard_tissue(c)
	tissues.clear()
