# Behaviour "air_vent": the high wall return grille in the TV room.
#
# Held onto the east wall by two slotted steel mounting screws. Touching a screw with the garage's
# spinning cordless drill (or twisting a screwdriver across its slot) backs the screw out with metallic
# ratcheting clicks until it drops free. Back out both screws and the grille pops off the wall as a loose
# metal cover, revealing the dark duct recess behind it! "Tidy the room" re-mounts the grille and screws.
extends Node3D

const SCREW_OFFSETS := [Vector3(-0.0165, 0.0505, -0.126), Vector3(-0.0165, 0.0505, 0.126)]
const UNSCREW_TIME := 0.35
const TOOL_REACH := 0.088

var app: Node
var prop: MeshInstance3D
var screws: Array[MeshInstance3D] = []
var screw_progress: Array[float] = [0.0, 0.0]
var screw_out: Array[bool] = [false, false]
var detached := false
var vent_carried: Carried

var _home_xform: Transform3D
var _duct_recess: MeshInstance3D
var _static_collider: CollisionObject3D
var _tick_accum := 0.0


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	_home_xform = prop.global_transform
	for child in prop.get_children():
		if child is StaticBody3D:
			_static_collider = child

	# Dark recessed duct opening flush on the wall behind the vent cover:
	_duct_recess = MeshInstance3D.new()
	_duct_recess.name = "duct recess"
	var dm := BoxMesh.new()
	dm.size = Vector3(0.004, 0.082, 0.256)
	_duct_recess.mesh = dm
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = Color(0.08, 0.07, 0.10)
	_duct_recess.material_override = dmat
	_duct_recess.top_level = true
	add_child(_duct_recess)
	_duct_recess.global_transform = _home_xform * Transform3D(Basis.IDENTITY, Vector3(0.013, 0.0505, 0.0))

	var screw_mesh := CylinderMesh.new()
	screw_mesh.top_radius = 0.0055
	screw_mesh.bottom_radius = 0.0055
	screw_mesh.height = 0.016
	screw_mesh.radial_segments = 8
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color("#C9D1D6")
	smat.roughness = 0.4
	for i in 2:
		var s := MeshInstance3D.new()
		s.name = "vent screw %d" % (i + 1)
		s.mesh = screw_mesh
		s.material_override = smat
		s.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), SCREW_OFFSETS[i])
		prop.add_child(s)
		if Settings.pc_detail:
			load("res://lib/pc_shapes/housefittings.gd").vent_screw(s)
		app.house.outline(s)
		screws.append(s)


func unscrew(index: int, by_amount: float, tool_hand: XRController3D = null) -> void:
	if detached or index < 0 or index >= screws.size() or screw_out[index]:
		return
	screw_progress[index] = clampf(screw_progress[index] + by_amount, 0.0, 1.0)
	var s := screws[index]
	var spin_angle := screw_progress[index] * TAU * 5.0
	var out_shift := Vector3(-0.022 * screw_progress[index], 0.0, 0.0)
	s.transform = Transform3D(Basis(Vector3.RIGHT, spin_angle) * Basis(Vector3.BACK, PI * 0.5), SCREW_OFFSETS[index] + out_shift)
	_tick_accum += by_amount
	if _tick_accum >= 0.20:
		_tick_accum = 0.0
		Sounds.play("knob_click", s.global_position, -14.0, 1.35)
		if tool_hand:
			Haptics.tick(tool_hand, 0.42)
	if screw_progress[index] >= 1.0:
		screw_out[index] = true
		s.visible = false
		Sounds.play("land_metal", s.global_position, -16.0, 1.45)
		if tool_hand:
			Haptics.clack(tool_hand, 0.65)
		if screw_out[0] and screw_out[1]:
			_pop_vent_loose()


func _pop_vent_loose() -> void:
	if detached:
		return
	detached = true
	if _static_collider:
		_static_collider.collision_layer = 0
	if vent_carried == null:
		var solids := app.house as Node3D
		vent_carried = Carried.make(prop, solids, {"material": "metal", "mass": 0.45})
	vent_carried.enabled = true
	vent_carried.body.process_mode = Node.PROCESS_MODE_INHERIT
	vent_carried.body.freeze = false
	vent_carried.body.sleeping = false
	vent_carried.body.global_transform = _home_xform.translated(Vector3(-0.025, 0.0, 0.0))
	vent_carried.body.linear_velocity = Vector3(-0.45, 0.12, 0.0)
	vent_carried.body.angular_velocity = Vector3(0.4, 0.2, 1.8)
	Sounds.play("land_metal", prop.global_position, -3.0, 1.05)


func _physics_process(dt: float) -> void:
	if detached or app == null or app.player == null or app.grabber.holding.is_empty():   # empty hands: the usual case, and nothing to look up
		return
	for hand: XRController3D in app.player.hands:
		var held: Variant = app.grabber.held(hand)
		if not held is Carried:
			continue
		var c := held as Carried
		var bname := String(c.body.name).to_lower()
		var is_drill: bool = bool(c.body.get_meta("drill_spinning", false))
		var is_driver := "screwdriver" in bname
		if not is_drill and not is_driver:
			continue
		var tip: Vector3 = c.body.to_global(c.body.get_meta("tool_tip_local", Vector3.ZERO)) if c.body.has_meta("tool_tip_local") else (c.body.global_transform * c.box.get_center())
		if is_driver and not c.body.has_meta("tool_tip_local"):
			# Screwdriver blade tip is at the narrow end of its vertical shaft:
			var tip_a := c.body.to_global(Vector3(0.0, c.box.position.y, 0.0))
			var tip_b := c.body.to_global(Vector3(0.0, c.box.end.y, 0.0))
			tip = tip_a if tip_a.distance_to(prop.global_position) < tip_b.distance_to(prop.global_position) else tip_b
		var rate := (float(c.body.get_meta("drill_speed", 1.0)) / UNSCREW_TIME) if is_drill else (clampf(c.body.angular_velocity.length() * 0.25 + c.moving().length() * 1.4, 0.25, 1.8) / UNSCREW_TIME)
		for i in screws.size():
			if not screw_out[i] and tip.distance_to(screws[i].global_position) <= TOOL_REACH:
				unscrew(i, rate * dt, hand)


func tidy() -> void:
	detached = false
	for i in screws.size():
		screw_progress[i] = 0.0
		screw_out[i] = false
		screws[i].visible = true
		screws[i].transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), SCREW_OFFSETS[i])
	if vent_carried != null:
		if vent_carried.holder:
			app.grabber.release(vent_carried.holder)
		vent_carried.enabled = false
		vent_carried.body.freeze = true
		vent_carried.body.linear_velocity = Vector3.ZERO
		vent_carried.body.angular_velocity = Vector3.ZERO
		vent_carried.body.global_transform = _home_xform
		vent_carried.body.process_mode = Node.PROCESS_MODE_DISABLED
	prop.global_transform = _home_xform
	if _static_collider:
		_static_collider.collision_layer = Layers.WORLD | Layers.HAND_WORLD
