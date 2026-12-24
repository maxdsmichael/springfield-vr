# The strainer pivots on the shell. Releasing it lowers the moving clamp
# and lets the middle of the wire bed fall away from the resonant head.
extends Node3D

const Shop := preload("res://town/band/workshop.gd")
const DrumSounds := preload("res://town/band/drum_sounds.gd")
const HINGE := Vector3(.205, .645, 0.)
const GRIP := Vector3(.009, .057, 0.)
const SPANS := 12
const WIDTH := .288
const SPAN := WIDTH / SPANS
var grip := Holdable.new()
var paddle: MeshInstance3D
var catch_body := AnimatableBody3D.new()
var anchor: MeshInstance3D
var strands := MultiMesh.new()
var wire_frames: Array[Transform3D] = []
var samples: DrumSounds
var grabber: HandGrabber
var motion: Tween
var slack := 0.
var engage: AudioStreamWAV
var release: AudioStreamWAV
var mechanism: AudioStreamPlayer3D


func build(shop: Shop, bank: DrumSounds, hands: HandGrabber) -> void:
	samples = bank
	grabber = hands
	_load_mechanism()
	shop.part(self, "Snare clamps and tension screw", _frame)
	paddle = shop.part(self, "Throw-off lever", _handle)
	paddle.position = HINGE
	grip.within = .047
	grip.locks_hand = false
	grip.priority = 2
	grip.taken.connect(_taken)
	paddle.add_child(grip)
	catch_body.sync_to_physics = false
	catch_body.collision_mask = 0
	var pick := CollisionShape3D.new()
	pick.shape = BoxShape3D.new()
	pick.shape.size = Vector3(.027, .081, .043)
	pick.position = Vector3(.008, .036, 0)
	catch_body.add_child(pick)
	paddle.add_child(catch_body)
	anchor = shop.part(self, "Snare wire slider", _slider)
	# One draw for the complete wire bed. Only the lever tween moves it.
	strands.transform_format = MultiMesh.TRANSFORM_3D
	strands.mesh = _wires().mesh_with(shop.paint)
	strands.instance_count = SPANS
	wire_frames.resize(SPANS)
	var bed := MultiMeshInstance3D.new()
	bed.name = "Snare wires"
	bed.multimesh = strands
	bed.set_meta(&"no_ink", true)
	add_child(bed)
	_set_slack(0.)


# Optional close-mic cuts of this mechanism, loaded at boot like the
# local orchestra. A missing direction stays silent.
func _load_mechanism() -> void:
	engage = _recording("snare-on.wav")
	release = _recording("snare-off.wav")
	if not engage and not release:
		return
	mechanism = AudioStreamPlayer3D.new()
	mechanism.position = HINGE
	mechanism.bus = preload("res://town/band/players.gd").BUS
	mechanism.unit_size = 1.15
	mechanism.volume_db = -11.
	mechanism.max_db = -10.
	mechanism.max_distance = 9.
	add_child(mechanism)


static func _recording(file: String) -> AudioStreamWAV:
	var path := Media.folder("band").path_join(file)
	if not FileAccess.file_exists(path):
		return null
	var clip := AudioStreamWAV.load_from_file(path)
	if not clip or clip.get_length() > 4.:
		push_warning("Expected a short recording for " + file)
		return null
	clip.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return clip


func present(on: bool) -> void:
	grip.enabled = on
	catch_body.collision_layer = Layers.HAND_WORLD if on else 0


func _taken(hand: XRController3D) -> void:
	toggle()
	Hands.buzz(hand, .32, .027)
	grabber.finish_action(hand)


func toggle() -> void:
	if not grip.enabled:
		return
	samples.engaged = not samples.engaged
	var clip := engage if samples.engaged else release
	if clip:
		mechanism.stream = clip
		mechanism.play()
	if motion:
		motion.kill()
	motion = create_tween()
	motion.tween_method(_set_slack, slack, 0. if samples.engaged else 1., .123).set_trans(Tween.TRANS_SINE)


func _set_slack(value: float) -> void:
	slack = value
	paddle.rotation.z = lerpf(-.15, -2.61, value)
	anchor.position = Vector3(.198, .621 - value * .012, 0)
	# Keep the two end plates fixed while the centre drops 18 mm.
	var start := Vector3(-WIDTH * .5, .5901, 0)
	for i in SPANS:
		var t := (i + 1.) / SPANS
		var end := Vector3(WIDTH * (t - .5), .5901 - .072 * value * t * (1. - t), 0)
		var along := (end - start) / SPAN
		var up := Vector3.BACK.cross(along).normalized()
		wire_frames[i] = Transform3D(Basis(along, up, Vector3.BACK), start)
		strands.set_instance_transform(i, wire_frames[i])
		start = end


static func _frame() -> Shop.S:
	var b := Shop.S.new()
	b.rod(HINGE - Vector3.BACK * .022, HINGE + Vector3.BACK * .022, .006, Shop.T, 9)
	b.rod(Vector3(.193, .605, 0), Vector3(.193, .693, 0), .004, Shop.T, 8)
	b.turn(Vector3(.193, .687, 0), Vector3.UP, [Shop.M, Vector2(0, 0), Vector2(.009, .001),
			Vector2(.009, .014), Shop.I, Vector2(.007, .016), Vector2(0, .016)], 12)
	for i in 12:
		var offset := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.) * .009
		b.rod(Vector3(.193, .690, 0) + offset, Vector3(.193, .699, 0) + offset, .0008, Shop.T, 5)
	for z: float in [-1., 1.]:
		b.rod(HINGE + Vector3.BACK * z * .021, HINGE + Vector3.BACK * z * .024, .0042, Shop.G, 8)
	b.box(Vector3(-.183, .617, 0), Vector3(.014, .024, .046), Shop.T)
	for side: float in [-1., 1.]:
		# Fabric straps wrap under the lower hoop, clear of the shell.
		b.box(Vector3(side * .149, .5887, 0), Vector3(.023, .0026, .040), Shop.M)
		for z: float in [-.011, .011]:
			b.pipe(PackedVector3Array([Vector3(side * .153, .588, z), Vector3(side * .175, .582, z),
					Vector3(side * .191, .583, z), Vector3(side * .192, .613, z)]), .002, .002, Shop.I, 6)
			b.rod(Vector3(-.190, .619, z), Vector3(-.194, .619, z), .004, Shop.M, 7)
	return b


static func _slider() -> Shop.S:
	var b := Shop.S.new()
	b.box(Vector3.ZERO, Vector3(.014, .020, .040), Shop.M)
	for z: float in [-.011, .011]:
		b.rod(Vector3(.007, 0, z), Vector3(.010, 0, z), .003, Shop.I)
	return b


static func _handle() -> Shop.S:
	var b := Shop.S.new()
	for z: float in [-.014, .014]:
		b.rod(Vector3(0, 0, z), Vector3(.009, .055, z), .004, Shop.M, 8)
	b.box(GRIP, Vector3(.011, .027, .037), Shop.I)
	for side: float in [-1., 1.]:
		b.box(GRIP + Vector3.RIGHT * side * .006, Vector3(.003, .021, .031), Shop.G)
		for y: float in [-.006, 0., .006]:
			b.box(GRIP + Vector3(side * .008, y, 0), Vector3(.002, .002, .025), Shop.I)
	return b


static func _wires() -> Shop.S:
	var b := Shop.S.new()
	for j in 12:
		var start := Vector3(0, 0, (j - 5.5) * .0031)
		b.strut(start, start + Vector3.RIGHT * SPAN, .0009, Shop.T if j % 2 else Shop.M, 5)
	return b
