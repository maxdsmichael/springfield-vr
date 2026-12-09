# Behaviour "fireplace": living-room hearth logs, warm room glow, and ember-spark poker interaction.
# Attached to `fireplace tools` in `living-room/spec.json` so `fireplace` keeps `mantel_clock`.
#
# - Places 3 split oak logs on iron andirons inside the living-room fireplace firebox.
# - Applying the lighter to fueled logs ignites
#   dancing cel-shaded hearth flames, loops `fire_crackle`, and bathes the living room in warm amber
#   firelight (`house.set_glow(room, "fireplace", ...)`).
# - Poking the burning logs with the loose `poker` iron showers bright orange ember sparks with a crisp
#   TruTouch iron-on-charcoal scrape!
# - Singes hands held in the flames and scorches flammable props tossed into the hearth.
extends Node3D

const HEARTH_ROOM_POS := Vector3(0.30, 0.11, -2.38)   # room x=0.30, y=2.38, z=0.11 in room-local Godot space
const IGNITION_FUEL := 0.01

var app: Node
var prop: Node3D
var room: Node3D
var poker: Carried
var lit := false
var fluid_litres := 0.0

var _hearth_root: Node3D
var _log_mat: StandardMaterial3D
var _flames: Array[MeshInstance3D] = []
var _crackle: AudioStreamPlayer3D
var _flicker_t := 0.0
var _smoke_cd := 0.0
var _poke_cd := 0.0


func setup(p: Node3D, main: Node) -> void:
	app = main
	prop = p
	room = get_meta("room") if has_meta("room") else p.get_parent()
	add_to_group(Fire.GROUP)

	var poker_mesh := room.find_child("poker", true, false) if room != null else null
	if poker_mesh != null:
		for h in get_tree().get_nodes_in_group(Holdable.GROUP):
			if h is Carried and (h as Carried).looks == poker_mesh:
				poker = h as Carried
				break

	_build_hearth_logs()

	_crackle = AudioStreamPlayer3D.new()
	_crackle.stream = Sounds.stream("fire_crackle")
	if _crackle.stream is AudioStreamWAV:
		_crackle.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_crackle.unit_size = 1.5
	_crackle.max_distance = 9.0
	_crackle.volume_db = -6.0
	add_child(_crackle)
	_crackle.global_position = coals_world()
	_crackle.finished.connect(func(): if lit: _crackle.play())

	# Wake slowly every quarter-second via lightweight process check only when a fire source exists,
	# or wake immediately when lighter fluid is added or fire sources enter the tree:
	set_physics_process(true)


func _build_hearth_logs() -> void:
	_hearth_root = Node3D.new()
	_hearth_root.name = "HearthLogs"
	add_child(_hearth_root)
	if room != null:
		_hearth_root.global_position = room.to_global(HEARTH_ROOM_POS)
	else:
		_hearth_root.global_position = prop.global_position + Vector3(0.08, 0.11, 1.0)

	_log_mat = StandardMaterial3D.new()
	_log_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_log_mat.albedo_color = Color(0.40, 0.24, 0.13)

	var log_cyl := CylinderMesh.new()
	log_cyl.top_radius = 0.044
	log_cyl.bottom_radius = 0.048
	log_cyl.height = 0.44
	log_cyl.radial_segments = 9

	var poses := [
		Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, 0.10), Vector3(-0.04, 0.04, 0.0)),
		Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, -0.12), Vector3(0.06, 0.04, 0.01)),
		Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.FORWARD, 0.08), Vector3(0.01, 0.105, 0.0)),
	]
	for tr in poses:
		var lg := MeshInstance3D.new()
		lg.mesh = log_cyl
		lg.material_override = _log_mat
		lg.transform = tr
		_hearth_root.add_child(lg)

	var cone := CylinderMesh.new()
	cone.top_radius = 0.004
	cone.bottom_radius = 0.046
	cone.height = 0.22
	cone.radial_segments = 7
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.albedo_color = Color(1.0, 0.58, 0.14)
	for i in 5:
		var fl := MeshInstance3D.new()
		fl.mesh = cone
		fl.material_override = flame_mat
		fl.position = Vector3(randf_range(-0.03, 0.05), 0.16, -0.14 + float(i) * 0.07)
		fl.visible = false
		_hearth_root.add_child(fl)
		_flames.append(fl)


func coals_world() -> Vector3:
	return _hearth_root.global_position if _hearth_root != null else global_position


func flame_points() -> Array[Vector3]:
	if not lit:
		return []
	var c := coals_world()
	return [c + Vector3(0.0, 0.12, -0.10), c + Vector3(0.0, 0.14, 0.0), c + Vector3(0.0, 0.12, 0.10)]


func add_lighter_fluid(amount: float) -> void:
	fluid_litres = clampf(fluid_litres + amount, 0.0, 0.40)
	if lit:
		Sounds.play("stove_ignite", coals_world(), -3.5, 0.94)
		Fire.spawn_puff(self, coals_world() + Vector3(0.04, 0.18, 0.0), Color(1.0, 0.58, 0.12), 0.14, 0.85, 0.55, true)
		fluid_litres = 0.0


func ignite() -> void:
	if lit or fluid_litres < IGNITION_FUEL:
		return
	lit = true
	fluid_litres = 0.0
	for fl in _flames:
		fl.visible = true
	Sounds.play("stove_ignite", coals_world(), -4.0, 0.92)
	_crackle.global_position = coals_world()
	if not _crackle.playing:
		_crackle.play()
	_update_glow()


func _update_glow() -> void:
	if app != null and "house" in app and app.house != null and room != null:
		var pulse := 1.0 + 0.12 * sin(_flicker_t * 2.7)
		app.house.set_glow(room, "fireplace", Color(0.26, 0.13, 0.04) * pulse if lit else Color.BLACK)


func _physics_process(dt: float) -> void:
	var c := coals_world()
	if not lit:
		if fluid_litres >= IGNITION_FUEL:
			if Fire.any_flame_near(get_tree(), c + Vector3(0.02, 0.10, 0.0), 0.25, self, &"hearth_lighters"):
				ignite()
		return

	_flicker_t += dt * 7.0
	_log_mat.albedo_color = Color(0.36, 0.18, 0.09).lerp(Color(0.68, 0.25, 0.08), 0.5 + 0.5 * sin(_flicker_t * 2.1))
	for i in _flames.size():
		var fl := _flames[i]
		fl.scale = Vector3(0.9, 0.82 + 0.34 * sin(_flicker_t * 2.4 + float(i) * 1.4), 0.9)
	_update_glow()

	_smoke_cd -= dt
	if _smoke_cd <= 0.0:
		_smoke_cd = 0.55
		# Up the chimney (mostly stays inside firebox):
		Fire.spawn_puff(self, c + Vector3(0.0, 0.26, randf_range(-0.08, 0.08)), Color(0.98, 0.52, 0.14), 0.022, 0.55, 0.45, false)

	# Poking the burning logs with the fireplace iron poker showers bright ember sparks!
	_poke_cd = maxf(0.0, _poke_cd - dt)
	if poker != null and poker.body != null and _poke_cd <= 0.0:
		var tip := poker.body.global_position
		if tip.distance_to(c + Vector3(0.0, 0.08, 0.0)) < 0.34 and poker.body.linear_velocity.length() > 0.35:
			_poke_cd = 0.22
			Sounds.play("stove_ignite", c, -8.0, 1.35)
			for k in 5:
				Fire.spawn_puff(self, c + Vector3(randf_range(0.0, 0.14), randf_range(0.08, 0.22), randf_range(-0.14, 0.14)),
					Color(1.0, 0.68, 0.16), 0.016, 0.85, 0.42, false)
			if poker.holder != null:
				Haptics.clack(poker.holder, 0.48)

	if app != null and "player" in app and app.player != null:
		for hand: XRController3D in app.player.hands:
			if hand != null and (hand.global_transform * Hands.GRIP).distance_to(c + Vector3(0.04, 0.12, 0.0)) < 0.22:
				app.player.singe_hand(hand, dt, 1.0)


func tidy() -> void:
	lit = false
	fluid_litres = 0.0
	for fl in _flames:
		fl.visible = false
	if _crackle != null:
		_crackle.stop()
	if _log_mat != null:
		_log_mat.albedo_color = Color(0.40, 0.24, 0.13)
	_update_glow()
