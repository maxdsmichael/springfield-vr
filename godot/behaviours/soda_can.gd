# Behaviour "soda_can": Homer's crimson-red 355 ml pop-top aluminum beverage can (models/soda_can.glb).
#
# - Starts sealed and chilled (`0.355 L` of carbonated `Water.AMBER` liquid).
# - Pull the index trigger or tap the thumb button one-handed while holding the can (or pinch the pull-tab
#   with your free hand) to crack open the aluminum pop-tab (`bottle_pop` + `bottle_fizz`), pivot the tab,
#   open the dark drink aperture, and unseal the `Vessel`.
# - Once popped open, bring the rim to your mouth to sip it down, or tip it over to pour a golden stream
#   (which wets floors/vessels and even douses flames systemically!). `Tidy` refills and reseals it.
# - Opened, somebody may remark on it (lib/drink_talk.gd).
extends Node3D

const DrinkTalk := preload("res://lib/drink_talk.gd")
const CAPACITY := 0.355
const EMPTY_MASS := 0.032
const DRINK_NEAR := 0.16
const DRINK_RATE := 0.11

var app: Node
var prop: MeshInstance3D
var carried: Carried
var body: RigidBody3D
var vessel: Vessel
var sealed := true

var _open_hole: MeshInstance3D
var _tab_hold: Holdable
var _trigger_armed := false
var _sip_cd := 0.0


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop as MeshInstance3D
	app = main
	carried = prop.get_meta("carried") if (prop != null and prop.has_meta("carried")) else null
	if prop == null or carried == null:
		push_error("soda_can: %s needs tag \"grabbable\" (Carried)" % (the_prop.name if the_prop else "?"))
		return
	body = carried.body
	var box := prop.mesh.get_aabb() if prop.mesh != null else AABB(Vector3(-0.033, 0.0, -0.033), Vector3(0.066, 0.122, 0.066))
	var top_y := box.end.y
	var bot_y := box.position.y

	vessel = _find_or_make_vessel()
	vessel.holds = CAPACITY
	vessel.water = CAPACITY
	vessel.set_liquid(Water.AMBER)
	vessel.sealed = true
	vessel.deep = maxf(top_y - bot_y - 0.008, 0.09)
	vessel.bottom = Vector2(0.028, 0.028)
	vessel.mouth = Vector2(0.011, 0.011)
	vessel.position = Vector3(box.get_center().x, bot_y + 0.004, box.get_center().z)

	# Dark recessed drink hole shown once the pop-tab is cracked open:
	_open_hole = MeshInstance3D.new()
	_open_hole.name = "DrinkOpening"
	_open_hole.set_meta("no_ink", true)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.0082
	cyl.bottom_radius = 0.0082
	cyl.height = 0.0016
	cyl.radial_segments = 12
	_open_hole.mesh = cyl
	var hmat := StandardMaterial3D.new()
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.albedo_color = Color(0.08, 0.07, 0.09)
	_open_hole.material_override = hmat
	_open_hole.position = Vector3(box.get_center().x + 0.010, top_y - 0.0012, box.get_center().z)
	_open_hole.visible = false
	prop.add_child(_open_hole)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/bottles.gd").mouth(_open_hole)

	# Off-hand tab pinch target on top of the lid:
	var tab_spot := Node3D.new()
	tab_spot.position = Vector3(box.get_center().x, top_y, box.get_center().z)
	prop.add_child(tab_spot)
	_tab_hold = Holdable.new()
	_tab_hold.part = tab_spot
	_tab_hold.within = 0.028
	_tab_hold.priority = 2
	_tab_hold.allowed = func(hand: XRController3D) -> bool:
		return sealed and carried.holder != null and hand != carried.holder
	_tab_hold.taken.connect(func(hand: XRController3D):
		if app != null and "grabber" in app and app.grabber != null:
			app.grabber.release(hand)
		open_can(hand))
	tab_spot.add_child(_tab_hold)
	DrinkTalk.fit(app)

	vessel.set_process(false)   # shut, there is nothing to show or to pour: it need not look every frame
	_sync_mass()
	carried.taken.connect(func(hand: XRController3D):
		_trigger_armed = not (app != null and "grabber" in app and app.grabber.pulling_trigger(hand))
		set_physics_process(true))
	carried.released.connect(func(_hand: XRController3D):
		if sealed or carried.holder == null:
			set_physics_process(false))
	set_physics_process(false)


func _find_or_make_vessel() -> Vessel:
	for ch in prop.get_children():
		if ch is Vessel:
			return ch as Vessel
	var v := Vessel.new()
	v.body = body
	prop.add_child(v)
	return v


func rim_world() -> Vector3:
	return _open_hole.global_position if _open_hole != null else prop.global_position


func open_can(hand: XRController3D = null) -> void:
	if not sealed:
		return
	sealed = false
	if vessel != null:
		vessel.sealed = false
		vessel.set_process(true)
	if _open_hole != null:
		_open_hole.visible = true
	var at := rim_world()
	Sounds.play("bottle_pop", at, -3.5, 1.14)
	Sounds.play("bottle_fizz", at, -6.0, 1.05)
	DrinkTalk.remark(app, "cola", at, 1.6)
	if hand != null:
		Haptics.clack(hand, 0.58)
	Fire.spawn_puff(self, at + Vector3(0.0, 0.015, 0.0), Color(0.98, 0.96, 0.88), 0.016, 0.04, 0.35, false)


func _sync_mass() -> void:
	if body != null and vessel != null:
		body.mass = EMPTY_MASS + maxf(0.0, vessel.water)


func _physics_process(dt: float) -> void:
	var hand: XRController3D = carried.holder if carried != null else null
	if hand == null:
		set_physics_process(false)
		return
	if sealed and app != null and "grabber" in app and app.grabber != null:
		var trig := bool(app.grabber.pulling_trigger(hand))
		var thumb := bool(app.grabber.pressing_thumb(hand))
		if not trig:
			_trigger_armed = true
		elif _trigger_armed:
			open_can(hand)
		if sealed and thumb:
			open_can(hand)

	if not sealed and vessel != null and vessel.free_water() > 0.001:
		if app != null and "head" in app and app.head != null:
			var mouth: Vector3 = (app.head as Node3D).global_position + Vector3(0.0, -0.07, 0.0)
			if rim_world().distance_to(mouth) < DRINK_NEAR:
				vessel.take(DRINK_RATE * dt, &"drunk")
				_sip_cd -= dt
				if _sip_cd <= 0.0:
					_sip_cd = 0.38
					Sounds.play("fluid_glug", rim_world(), -10.0, randf_range(1.02, 1.16))
		_sync_mass()


func tidy() -> void:
	sealed = true
	if vessel != null:
		vessel.water = CAPACITY
		vessel.sealed = true
	if _open_hole != null:
		_open_hole.visible = false
	DrinkTalk.tidy(app)
	_sync_mass()
	set_physics_process(false)
