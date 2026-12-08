# Behaviour "spray_bottle": Marge's glass perfume atomizer and blue hairspray aerosol can.
#
# One-handed VR operation:
#   - Hold the bottle or can in one hand and squeeze the index trigger (or tap the top thumb button)
#     to puff an aromatic cel mist cloud ("spray_mist") from the top nozzle!
#   - Spraying toward any mirror mists a wipeable condensation patch onto the glass.
extends Node3D

var app: Node
var prop: MeshInstance3D
var carried: Carried
var sprays := 0

var _nozzle_local := Vector3(0.0, 0.11, 0.0)
var _mist: CPUParticles3D
var _trigger_was := false
var _thumb_was := false


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	carried = prop.get_meta("carried", null)
	if carried == null:
		set_physics_process(false)
		return

	_nozzle_local = Vector3(carried.box.get_center().x, carried.box.end.y + 0.008, carried.box.get_center().z)
	_build_mist()

	carried.taken.connect(func(hand: XRController3D):
		_trigger_was = app.grabber.trigger.call(hand)
		_thumb_was = app.grabber.pressing_thumb(hand)
		set_physics_process(true))
	carried.released.connect(func(_hand: XRController3D):
		set_physics_process(false))
	set_physics_process(false)


func _build_mist() -> void:
	_mist = CPUParticles3D.new()
	_mist.name = "spray mist"
	_mist.emitting = false
	_mist.one_shot = true
	_mist.explosiveness = 0.88
	_mist.amount = 16
	_mist.lifetime = 0.48
	var drop := SphereMesh.new()
	drop.radius = 0.009
	drop.height = 0.018
	drop.radial_segments = 6
	drop.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var is_perfume := "perfume" in String(prop.name).to_lower()
	mat.albedo_color = Color(0.95, 0.78, 0.96, 0.55) if is_perfume else Color(0.82, 0.93, 1.0, 0.55)
	drop.material = mat
	_mist.mesh = drop
	_mist.direction = Vector3(0.0, 0.25, -1.0).normalized()
	_mist.spread = 28.0
	_mist.initial_velocity_min = 0.65
	_mist.initial_velocity_max = 1.45
	_mist.damping_min = 2.2
	_mist.damping_max = 3.0
	_mist.gravity = Vector3(0.0, -0.35, 0.0)
	_mist.position = _nozzle_local
	prop.add_child(_mist)


func spray(hand: XRController3D = null) -> void:
	if carried == null or carried.broken:
		return
	sprays += 1
	var h := hand if hand != null else carried.holder
	var aim := (-h.global_basis.z).normalized() if h != null else (-carried.body.global_basis.z).normalized()
	_mist.direction = (prop.global_basis.inverse() * aim).normalized()
	_mist.restart()
	_mist.emitting = true
	var from := carried.body.to_global(_nozzle_local)
	Sounds.play("spray_mist", from, -2.0, randf_range(0.95, 1.08))
	if h != null:
		Haptics.tap(h, 0.52)

	# Mist any mirror directly in front of the nozzle within 0.55 m:
	var target_pt := from + aim * 0.28
	for m: Node in get_tree().get_nodes_in_group("mirrors"):
		if m.has_method("add_mist_patch"):
			m.add_mist_patch(target_pt, 0.13, 0.55)


func _physics_process(_dt: float) -> void:
	if carried == null or carried.holder == null or carried.broken:
		set_physics_process(false)
		return
	var hand := carried.holder
	var trig_now: bool = app.grabber.trigger.call(hand)
	var thumb_now: bool = app.grabber.pressing_thumb(hand)
	if (trig_now and not _trigger_was) or (thumb_now and not _thumb_was):
		spray(hand)
	_trigger_was = trig_now
	_thumb_was = thumb_now
