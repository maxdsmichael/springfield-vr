extends RefCounted
## The grass beside the birch in Market Square. A gap between two handles leads to another set of teeth.

# Head position on the lawn, then the direction of the handle in degrees from east towards south.
# Stagger the two sides so a step back from one puts you on the next. Leave the path clear.
const LEAF := [
	Vector3(-0.05, 1.36, 180), Vector3(0.04, 0.80, -4), Vector3(-0.06, 0.25, 184),
	Vector3(0.05, -0.32, 2), Vector3(-0.04, -0.86, 180), Vector3(0.06, -1.41, -44),
	Vector3(-0.92, 1.70, 133), Vector3(0.88, 1.43, 49), Vector3(-0.90, -1.16, 233),
]
const GARDEN := [
	Vector3(0.15, 1.99, 68), Vector3(-0.34, 1.93, 103), Vector3(0.50, 1.15, 12),
	Vector3(-0.62, 0.80, 168), Vector3(0.69, 0.25, -4), Vector3(-0.68, -0.35, 187),
	Vector3(0.72, -0.88, -22), Vector3(-0.38, -1.47, 261),
]


const SLOTS := [-0.615, -0.205, 0.205, 0.615]


class Patch extends Node3D:
	var hooks: Array[Transform3D] = []
	var occupied := {}


# Four places to put seventeen rakes. Hold one upright and slip the collar between two pins.
# The rack is a temporary home. Tidy the house always puts it back in the grass.
class ParkRake extends Carried:
	var patch: Patch
	var collar: float
	var slot := -1

	func _on_taken(hand: XRController3D) -> void:
		_unhook()
		super._on_taken(hand)
		set_physics_process(true)

	func _on_released(hand: XRController3D) -> void:
		super._on_released(hand)
		if body.global_basis.y.y < 0.88:
			return
		var neck := body.to_global(Vector3.UP * collar)
		for i in patch.hooks.size():
			if i not in patch.occupied and neck.distance_to(patch.hooks[i].origin) < 0.18:
				patch.occupied[i] = self
				slot = i
				secured = true
				go_back(hand)
				set_physics_process(false)
				return

	func _place() -> Transform3D:
		if slot < 0:
			return super._place()
		return patch.hooks[slot].translated_local(Vector3.DOWN * collar)

	func _unhook() -> void:
		patch.occupied.erase(slot)
		slot = -1
		secured = false

	func tidy() -> void:
		_unhook()
		super.tidy()
		set_physics_process(false)


# Each rake is a normal loose tool. Share the garage mesh, its ink and collision shape. Moving one
# changes just its entries in the MultiMeshes. A field of still rakes has no frame callback.
class Drawing extends MeshInstance3D:
	const HIDDEN := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
	var batches: Array[MultiMesh]
	var index: int

	func _ready() -> void:
		set_notify_transform(true)
		_draw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSFORM_CHANGED:
			_draw()

	func _draw() -> void:
		var pose := get_parent_node_3d().transform
		# A shared batch is culled at the park. Draw a tool on its own if you take it across town.
		var away := pose.origin.length_squared() > 100.0
		if away and visible:
			return
		visible = away
		for batch in batches:
			batch.set_instance_transform(index, HIDDEN if away else pose)


static func lay_out(app: Node, park: Node3D, centre: Vector3, rail: Transform3D) -> void:
	var yard := app.house.get_node_or_null("yard_tools (garden tool rack)") as Node
	if not yard:
		return   # a partial build without a garage
	var patch := Patch.new()
	for slot: float in SLOTS:
		patch.hooks.append(rail * Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(slot, 0.02, 0.17)))
	patch.name = "Rake return"
	park.add_child(patch)
	patch.global_position = centre
	_scatter(app, patch, yard, yard.tools[0], LEAF)
	_scatter(app, patch, yard, yard.tools[1], GARDEN)


static func _scatter(app: Node, patch: Patch, yard: Node, model: Carried, places: Array) -> void:
	var batches: Array[MultiMesh] = []
	for piece: MeshInstance3D in [model.looks] + model.looks.get_children():
		if (piece != model.looks and not piece.visible) or not piece.mesh or piece.mesh.get_surface_count() == 0:
			continue
		var draw := MultiMeshInstance3D.new()
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = piece.mesh
		batch.instance_count = places.size()
		draw.multimesh = batch
		draw.material_override = piece.material_override
		draw.cast_shadow = piece.cast_shadow
		draw.visibility_range_end = 45.0 if piece == model.looks else 16.0
		patch.add_child(draw)
		batches.append(batch)
	var hull := model.body.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D
	for i in places.size():
		var p: Vector3 = places[i]
		var rake := RigidBody3D.new()
		rake.name = "%s %d" % [model.looks.name, i + 1]
		var drawing := Drawing.new()
		drawing.mesh = model.looks.mesh
		drawing.hide()
		drawing.visibility_range_end = 45.0
		drawing.batches = batches
		drawing.index = i
		rake.add_child(drawing)
		rake.mass = model.body.mass
		rake.physics_material_override = model.body.physics_material_override
		var solid := CollisionShape3D.new()
		solid.shape = hull.shape
		rake.add_child(solid)
		var where: Vector3 = patch.global_position + Vector3(p.x, 0, p.y)
		var head: Vector3 = app._on_ground(where)
		var angle := deg_to_rad(p.z)
		var grip: Vector3 = app._on_ground(where + Vector3(cos(angle), 0, sin(angle)) * (model.box.size.y - 0.04))
		# The forged teeth curve towards local +X. Tilt along the slope with the teeth pointing up.
		var along := head.direction_to(grip)
		var side := along.cross(Vector3.UP).normalized()
		var basis := Basis(side.cross(along), -along, side)
		var at := head - patch.global_position + Vector3.UP * (0.004 - model.box.position.x)
		rake.transform = Transform3D(basis, at + along * (model.box.end.y - 0.04))
		patch.add_child(rake)
		var tool := ParkRake.new()
		tool.patch = patch
		# Distance from the end of the grip to the shoulder in yard_machines.shaft.
		tool.collar = model.box.position.y + (1.18 if model == yard.tools[0] else 1.145)
		tool.box = model.box
		tool.kind = model.kind
		tool.looks = drawing
		rake.add_child(tool)
		tool.set_physics_process(false)
		rake.sleeping_state_changed.connect(func() -> void: tool.set_physics_process(not tool.lies_still()))
		yard.watch_rake(tool)
