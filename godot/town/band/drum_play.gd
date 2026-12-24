# Visitor strokes stay independent of the conductor's clock. Sweep each
# tracked tip through the real surfaces once, including between VR frames.
extends Node3D

const Shop := preload("res://town/band/workshop.gd")
const Band := Shop.Band
const Battery := preload("res://town/band/battery.gd")
const Players := preload("res://town/band/players.gd")
const Stick := preload("res://town/band/baton.gd")
const Surface := preload("res://town/band/drum_surface.gd")
const Strainer := preload("res://town/band/strainer.gd")
const Voices := preload("res://town/band/drum_sounds.gd")
const PROBE := Layers.WORLD | Layers.HAND_WORLD | Layers.MOVING | Layers.DOORS

# Keep the drawn bead on the struck surface while the tracked wrist
# follows through. Pivot about the grip without shortening the stick.
class Beater extends Stick:
	var stop := Plane()

	func _process(dt: float) -> void:
		super._process(dt)
		if holder and stop.normal != Vector3.ZERO:
			part.global_transform = constrained(part.global_transform)

	func constrained(pose: Transform3D) -> Transform3D:
		var palm := pose * (Vector3.UP * balance)
		var aim := pose.basis.y
		var reach := length - balance
		var gap := stop.distance_to(palm)
		if gap < 0. or gap + stop.normal.dot(aim) * reach >= 0.:
			return pose
		var tangent := aim.slide(stop.normal)
		if tangent.length_squared() < .00001:
			tangent = pose.basis.z.slide(stop.normal)
		var down := gap / reach
		var direction := tangent.normalized() * sqrt(maxf(0., 1. - down * down)) - stop.normal * down
		var basis_at := Basis(Quaternion(aim, direction.normalized())) * pose.basis
		return Transform3D(basis_at, palm - basis_at.y * balance)


class Stroke:
	var tool: Object
	var tip := Vector3.INF
	var contact := Vector3.ZERO
	var normal := Vector3.ZERO
	var wait := 0.

	func reset() -> void:
		if tool is Beater:
			tool.stop = Plane()
		tip = Vector3.INF
		normal = Vector3.ZERO
		wait = 0.
		tool = null

var strainer: Strainer
var samples := Voices.new()
var surfaces: Array[Surface] = []
var sticks: Array[Beater] = []
var _automatic: Array[Node3D] = []
class Voice extends AudioStreamPlayer3D:
	var bowl := -1
	var base_rate := 1.

var voices: Array[Voice] = []
var _timpani: Battery.Timpani
var _rates := {}
var _app: Node
var _cursor := 0
var _near := 0
var ready_to_play := false
var _tracking: Array[Stroke] = []
var _ray := PhysicsRayQueryParameters3D.new()
var _swing: MeshInstance3D
var _rebound: Tween


func build(app: Node, shop: Shop, players: Players, units: Array) -> void:
	_app = app
	name = "Play the drums"
	set_physics_process(false)
	process_mode = PROCESS_MODE_PAUSABLE
	if not samples.load_hits():
		push_warning("Reimport the drum recordings as 32 kHz mono PCM.")
		return
	Players._room_bus()
	players.drums = samples
	for i in 20:
		var voice := Voice.new()
		voice.bus = Players.BUS
		voice.unit_size = 1.55
		voice.max_distance = 24.
		add_child(voice)
		voices.append(voice)
	_ray.collision_mask = PROBE
	for hand in app.hands:
		_tracking.append(Stroke.new())
	if units.is_empty():
		var snare := Band.place(-1, 2, 1) * Band._turned(.35, Vector3(0, 0, .16))
		_snare(snare, shop)
		var bass := Band.place(1, 2, 2) * Band._turned(-.10, Vector3(-.02, 0, -.12))
		var cradle := bass * Transform3D(Basis(Vector3.RIGHT, -.16), Vector3(0, .610, 0))
		_drum(cradle * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.BACK * .1795),
				&"bass", "kick", .355, .359)
		_detector(snare.origin, Vector2(3.7, 3.9))
		_detector(bass.origin, Vector2(3.7, 3.9))
	else:
		for unit in units:
			var at: Transform3D = unit.stage.transform * unit.head.transform
			if unit is Battery or unit.seat == Players.Parts.SNARE:
				for stroke in unit.sticks:
					if not unit is Battery or stroke != unit.hammer:
						_automatic.append(stroke.stick)
			if unit is Battery:
				if unit.timpani:
					_timpani = unit.timpani
					_timpani.changed.connect(_retune)
				_gallery(unit.seat, at, shop)
			elif unit.seat == Players.Parts.SNARE:
				_snare(at, shop)
				_detector(at.origin, Vector2(3.7, 3.9))
	if not get_viewport().use_xr:
		_swing = shop.part(self, "Maple drumstick", _stick)
		_swing.hide()
	_app.opening.camera_active.connect(_camera)
	visibility_changed.connect(_enable)
	_camera(_app.opening.active)


func _gallery(seat: int, at: Transform3D, shop: Shop) -> void:
	match seat:
		7:
			_snare(at.translated_local(Battery.TARGETS[1] - Vector3.UP * .723), shop)
			_drum(at * Transform3D(Basis(Vector3.LEFT, PI / 2), Battery.KICK), &"kick", "kick", .265, .401)
			_drum(at.translated_local(Battery.TARGETS[4]), &"high", "high", .139, .211)
			_drum(at.translated_local(Battery.TARGETS[5]), &"low", "low", .164, .211)
			_detector(Vector3(3., 0, -2.19), Vector2(5.6, 6.8))
		18:
			for i in 3:
				var skin: StringName = Battery.Timpani.NAMES[i]
				_drum(at.translated_local(Battery.Timpani.CENTRES[i]), skin,
						"low" if i < 2 else "high", Battery.Timpani.RADII[i], .366)
				# Soft and hard takes differ slightly in pitch even on one head.
				for clip: AudioStreamWAV in samples.groups[skin].clips:
					var hz := Battery.Timpani.recorded_hz(clip, [43, 46, 53][i])
					_rates[clip] = Battery.Timpani.centre_hz(i) / hz
		30, 31:
			for i in 2:
				_drum(at.translated_local(Battery.BONGO[i]), &"bongoH" if i == 0 else &"bongoL",
						"high", Battery.BONGO_RADIUS[i], Battery.BONGO_DEPTH[i])


func _drum(at: Transform3D, skin: StringName, edge: String, radius: float, depth: float) -> void:
	var drum := Surface.new()
	drum.name = skin
	drum.fit(at, skin, edge, radius, depth)
	drum.struck.connect(_sound)
	add_child(drum)
	surfaces.append(drum)


func _snare(at: Transform3D, shop: Shop) -> void:
	_drum(at.translated_local(Vector3.UP * .723), &"snare", "snare", .176, .132)
	strainer = Strainer.new()
	add_child(strainer)
	strainer.transform = at
	strainer.build(shop, samples, _app.grabber)
	shop.part(self, "Stick clips", _rack).transform = at
	for i in 2:
		var wood := shop.part(self, "Maple drumstick", _stick)
		var stick := Beater.new()
		stick.handle = AABB(Vector3(-.010, .036, -.010), Vector3(.020, .164, .020))
		stick.balance = .125
		stick.length = .398
		wood.add_child(stick)
		var butt := Vector3(.059 + i * .084, .786, -.238)
		stick.guide(at * Transform3D(Basis(Vector3.RIGHT, PI), butt))
		sticks.append(stick)


static func _stick() -> Shop.S:
	var b := Shop.S.new()
	Shop.D._stick(b, Vector3.ZERO, Vector3.UP)
	for y: float in [.044, .052, .151]:
		b.rod(Vector3.UP * y, Vector3.UP * (y + .003), .0082, Shop.V, 10)
	return b


static func _rack() -> Shop.S:
	var b := Shop.S.new()
	b.rod(Vector3.UP * .353, Vector3(.101, .353, -.238), .007, Shop.T)
	b.rod(Vector3(.101, .353, -.238), Vector3(.101, .494, -.238), .006, Shop.M)
	b.box(Vector3(.101, .487, -.238), Vector3(.124, .021, .019), Shop.T)
	for x: float in [.059, .143]:
		b.turn(Vector3(x, .357, -.238), Vector3.UP, [Shop.T, Vector2(0, 0), Vector2(.017, .014),
				Vector2(.017, .144), Shop.M, Vector2(.019, .146), Vector2(.019, .156),
				Shop.I, Vector2(.013, .156), Vector2(.013, .027), Vector2(0, .027)], 12)
	return b


func _detector(centre: Vector3, size: Vector2) -> void:
	var zone := Area3D.new()
	zone.collision_layer = 0
	zone.collision_mask = preload("res://town/fronts/swing.gd").EYE
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(size.x, 3.8, size.y)
	zone.position = centre + Vector3.UP * 1.2
	zone.add_child(box)
	zone.area_entered.connect(_proximity.bind(1))
	zone.area_exited.connect(_proximity.bind(-1))
	add_child(zone)


func _proximity(_eye: Area3D, change: int) -> void:
	_near += change
	_enable()


func performing(on: bool) -> void:
	# Keep the playing surfaces clear between performances.
	for stick in _automatic:
		stick.visible = on


func _camera(active: bool) -> void:
	visible = not active
	_enable()


func _enable() -> void:
	var on := _near > 0 and is_visible_in_tree()
	ready_to_play = on
	strainer.present(on)
	for stick in sticks:
		stick.present(on)
		if not on:
			stick.stop = Plane()
			if stick.holder:
				_app.grabber.release(stick.holder)
			stick.tidy()
	if not on:
		for stroke in _tracking:
			stroke.reset()
		if _swing:
			_swing.hide()
	# Desktop presses arrive through Travel. Only tracked hands need polling.
	set_physics_process(on and get_viewport().use_xr)


func _blocked() -> bool:
	return not ready_to_play or _app.menu.visible or _app.seasons.is_open() or get_tree().paused


func _physics_process(dt: float) -> void:
	var blocked := _blocked()
	for i in _tracking.size():
		var hand: XRController3D = _app.hands[i]
		var state := _tracking[i]
		var tool: Holdable = _app.grabber.held(hand)
		if blocked or not hand.get_has_tracking_data() or (tool and tool not in sticks):
			state.reset()
			continue
		if tool != state.tool:
			state.reset()
			state.tool = tool
		var beater := tool as Beater
		var tip := beater.tip() if beater else Hands.fingertip(hand)
		var speed := sweep(state, tip, dt)
		if beater:
			beater.stop = Plane(state.normal, state.contact) if state.normal != Vector3.ZERO else Plane()
		if speed > 0.:
			Hands.buzz(hand, clampf(speed * .18, .09, .72), .019)


func sweep(state: Stroke, tip: Vector3, dt: float) -> float:
	var before := state.tip
	state.tip = tip
	state.wait = maxf(0., state.wait - dt)
	# A new hand, a pickup, a teleport and a tracking jump are not strokes.
	if before == Vector3.INF or before.distance_squared_to(tip) > .45 * .45 or dt > .10:
		state.normal = Vector3.ZERO
		return 0.
	if state.normal != Vector3.ZERO:
		var offset := tip - state.contact
		if state.normal.dot(offset) < .012 and offset.length_squared() < .09:
			return 0.
		state.normal = Vector3.ZERO
		return 0.
	if state.wait > 0. or before.distance_squared_to(tip) < .000001:
		return 0.
	_ray.from = before
	_ray.to = tip
	var touch := get_world_3d().direct_space_state.intersect_ray(_ray)
	if touch.is_empty() or not touch.collider is Surface:
		return 0.
	state.contact = touch.position
	state.normal = touch.normal
	var speed := state.normal.dot(before - tip) / maxf(.001, dt)
	if speed < .17:
		return 0.
	state.wait = .026
	touch.collider.strike(state.contact, speed, state.tool is Beater)
	return speed


# Exactly one attack on the Q downstroke. Travel has already cast against
# walls, desks and hands, so the closest visible surface wins.
func tap(touch: Dictionary) -> bool:
	if touch.is_empty() or _blocked() or touch.normal.is_zero_approx():
		return false
	if touch.collider == strainer.catch_body:
		strainer.toggle()
		return true
	if not touch.collider is Surface:
		return false
	var speed := 1.75
	if Input.is_key_pressed(KEY_SHIFT):
		speed = 3.7
	elif Input.is_key_pressed(KEY_CTRL):
		speed = .55
	touch.collider.strike(touch.position, speed, true)
	if _swing:
		_bounce(touch.position, touch.normal)
	return true


func _bounce(at: Vector3, out: Vector3) -> void:
	if _rebound:
		_rebound.kill()
	var across := out.cross(_app.head.global_basis.x).normalized()
	if across.is_zero_approx():
		across = out.cross(_app.head.global_basis.y).normalized()
	var shaft := (-out + across.cross(out) * .72).normalized()
	var basis_at := Basis(across, shaft, across.cross(shaft))
	_swing.global_transform = Transform3D(basis_at, at - shaft * .398)
	_swing.show()
	_rebound = create_tween()
	_rebound.tween_property(_swing, "global_position", _swing.global_position + out * .122, .118).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_rebound.tween_callback(_swing.hide)


func _sound(voice: StringName, point: Vector3, speed: float, with_stick: bool) -> void:
	if _blocked():
		return
	var intensity := clampf((speed - .15) / 3.4, 0., 1.)
	var db := lerpf(-23., -5., sqrt(intensity))
	if String(voice).ends_with("_shell"):
		db -= 2.
	var player := voices[_cursor]
	_cursor = (_cursor + 1) % voices.size()
	player.global_position = point
	player.stream = samples.take(voice, intensity, with_stick)
	player.bowl = Battery.Timpani.NAMES.find(voice) if _timpani else -1
	player.base_rate = _rates.get(player.stream, 1.)
	player.pitch_scale = player.base_rate * _timpani.ratio[player.bowl] if player.bowl >= 0 else 1.
	player.volume_db = db
	player.max_db = db + 1.
	player.play()


func _retune(bowl: int, ratio: float) -> void:
	for voice in voices:
		if voice.bowl == bowl and voice.playing:
			voice.pitch_scale = voice.base_rate * ratio
