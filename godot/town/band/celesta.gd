# The MIDI chair and the visitor share one action. The 33-part book
# keeps its own piano. In that seating plan these keys are free to play.
extends "res://lib/interact/keybed.gd"
const Cabinet := preload("res://town/band/celesta_case.gd")
const Shop := Cabinet.Shop
const Players := preload("res://town/band/players.gd")
const Parts := Players.Parts
const Fixtures := preload("res://town/opening/bounds.gd")
const PLACE := Transform3D(Basis(Vector3.UP, -.105), Vector3(-.313, .012, -1.315))
const REST := Vector3(0., Cabinet.LID, .053)
const SOUND := Vector3(0., .846, Cabinet.BAR)
const WHITE := 36
const KEYS := 61
const THROW := .044
const DAMP := .155

var board: Array[MultiMesh] = []
var hammers := MultiMesh.new()
var pads := MultiMesh.new()
var solid := StaticBody3D.new()
var pedal: MeshInstance3D
var unit := AudioStreamPlayer3D.new()
var samples: Players
var line: Array = []
var edges: Array[Vector2] = []
var cursor := 0
var edge := 0
var strokes: Array[Parts.Note] = []
var order := PackedInt32Array()
var slots := PackedInt32Array()
var pivots := PackedVector3Array()
var struck := PackedFloat32Array()
var finger := PackedFloat32Array()
var attack := PackedFloat32Array()
var automatic := PackedFloat32Array()
var owners := {}
var prev := {}
var manual: Array[int] = []
var ringing: Array[int] = []
var voices: Array[Players.Bell] = []
var levels := PackedFloat32Array()
var fade := PackedFloat32Array()
var sustain := false
var foot := false
var near := false
var _tracked: Array = []
var _hammer := PackedFloat32Array()
var _key_depth := PackedFloat32Array()
var _pads := PackedFloat32Array()


func build(game: Node, shop: Shop, bank: Players, score: Parts) -> void:
	app = game
	samples = bank
	name = "Celesta"
	transform = PLACE
	set_process(false)
	length = Cabinet.WIDTH
	depth = .15
	high = .026
	_frame = global_transform.translated_local(Vector3(-length * .5, Cabinet.HEIGHT, Cabinet.FRONT))
	layout_keys(Parts.CELESTA_LOW, WHITE)
	var body := Cabinet.cabinet()
	var ranks := {}
	order.resize(KEYS)
	# Share four notched white profiles and one ebony profile. The
	# hammers and dampers use one additional draw each for both ranks.
	for k in KEYS:
		var dark := k >= WHITE
		var left: bool = not dark and black[k] >= 0
		var right: bool = not dark and black[k + 1] >= 0
		var mask := int(left) + 2 * int(right) + 4 * int(dark)
		if not ranks.has(mask):
			var mm := MultiMesh.new()
			var shape := Cabinet.key(spans[k].y - spans[k].x, BLACK_LONG if dark else depth, dark, left, right)
			_bank(mm, shape, shop, "Ebony" if dark else "Ivory")
			ranks[mask] = mm
		var rank: MultiMesh = ranks[mask]
		board.append(rank)
		slots.append(rank.instance_count)
		rank.instance_count += 1
		order[midi[k] - Parts.CELESTA_LOW] = k
		var x := (spans[k].x + spans[k].y - length) * .5
		Cabinet.bar(body, x, midi[k], dark)
		pivots.append(Vector3(x, Cabinet.level(dark) - Cabinet.FELT_RADIUS, Cabinet.PIN))
	shop.part(self, "Lacquer and steel bars", func(): return body)
	pedal = shop.part(self, "Sustain pedal", Cabinet.pedal)
	pedal.position = Cabinet.PEDAL
	_bank(hammers, Cabinet.hammer(), shop, "Felt hammers")
	_bank(pads, Cabinet.damper(), shop, "Dampers")
	hammers.instance_count = KEYS
	pads.instance_count = KEYS
	for buffer: PackedFloat32Array in [struck, finger, attack, automatic, levels, fade, _hammer, _key_depth, _pads]:
		buffer.resize(KEYS)
	struck.fill(1.)
	fade.fill(-1.)
	_poses_at_rest()
	if score:
		line = score.lines[Parts.KEYBOARD]
		edges = score.pedal
		for n: Parts.Note in line:
			n.lane = order[n.key - Parts.CELESTA_LOW]
	_contacts()
	unit.bus = Players.BUS
	unit.position = SOUND
	unit.unit_size = 2.6
	unit.max_distance = 24.
	add_child(unit)
	for k in KEYS:
		voices.append(Players.Bell.new(unit))
	key_pressed.connect(_ring)
	key_released.connect(_release)
	app.opening.camera_active.connect(_camera)


func _bank(mm: MultiMesh, shape: Shop.S, shop: Shop, label: String) -> void:
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = shape.mesh_with(shop.paint)
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.name = label
	inst.set_meta(&"no_ink", true)
	add_child(inst)


func _contacts() -> void:
	solid.name = "Celesta frame"
	solid.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	solid.collision_mask = 0
	add_child(solid)
	Fixtures.fit(solid, Transform3D(Basis.IDENTITY, Vector3(0, .545, -.086)), Vector3(1.02, 1.08, .498))
	# A continuous stop below the keys lets a finger glide. The Q
	# pointer uses this same surface, then resolves the black keys first.
	Fixtures.fit(solid, Transform3D(Basis.IDENTITY, Vector3(0, .697, .248)), Vector3(.846, .084, .17))
	for x: float in [-.468, .468]:
		Fixtures.fit(solid, Transform3D(Basis.IDENTITY, Vector3(x, .421, .246)), Vector3(.086, .735, .170))
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = preload("res://town/fronts/swing.gd").EYE
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 3.2, 1.7)
	var detector := CollisionShape3D.new()
	detector.shape = box
	detector.position = Vector3(0, 1.25, .648)
	area.add_child(detector)
	area.area_entered.connect(func(_eye: Area3D): _near(true))
	area.area_exited.connect(func(_eye: Area3D): _near(false))
	add_child(area)


func _camera(filming: bool) -> void:
	visible = not filming
	solid.collision_layer = 0 if filming else Layers.WORLD | Layers.HAND_WORLD
	_near(near)


func _near(on: bool) -> void:
	near = on
	set_process(on and visible)
	if not is_processing():
		_quiet()


func _poses_at_rest() -> void:
	_hammer.fill(-1.)
	_key_depth.fill(-1.)
	_pads.fill(-1.)
	for k in KEYS:
		_pose(k)


func key_pose(k: int) -> Transform3D:
	var dark := k >= WHITE
	var angle := atan2(BLACK_DIP if dark else DIP, BLACK_LONG if dark else depth)
	var pin := Vector3(pivots[k].x, Cabinet.HEIGHT, Cabinet.FRONT - depth)
	return Transform3D(Basis(Vector3.RIGHT, angle * _key_depth[k]), pin)


func hammer_pose(k: int) -> Transform3D:
	var swing := Basis(Vector3.RIGHT, -.218 * (1. - _hammer[k]))
	return Transform3D(swing, pivots[k])


func pad_pose(k: int) -> Transform3D:
	var pad := Vector3(pivots[k].x, Cabinet.level(k >= WHITE) - _pads[k] * .011, Cabinet.BAR - .035)
	return Transform3D(Basis.IDENTITY, pad)


func _pose(k: int) -> void:
	var travel := maxf(finger[k], automatic[k])
	if travel != _key_depth[k]:
		_key_depth[k] = travel
		board[k].set_instance_transform(slots[k], key_pose(k))
	var rise := maxf(attack[k], maxf(.0, 1. - smoothstep(.005, .063, struck[k])))
	if rise != _hammer[k]:
		_hammer[k] = rise
		hammers.set_instance_transform(k, hammer_pose(k))
	var open := 1. if foot or sustain else minf(1., travel * 2.8)
	if _pads[k] != open:
		_pads[k] = open
		pads.set_instance_transform(k, pad_pose(k))


func _foot() -> void:
	pedal.rotation.x = .103 if foot or sustain else 0.
	for k in KEYS:
		_pose(k)


func rewind() -> void:
	cursor = 0
	edge = 0
	foot = false
	strokes.clear()
	automatic.fill(0.)
	attack.fill(0.)
	_foot()


func perform(time: float) -> void:
	if line.is_empty():
		return
	while edge < edges.size() and edges[edge].x <= time:
		foot = edges[edge].y > .5
		_foot()
		edge += 1
	while cursor < line.size() and line[cursor].start <= time + THROW:
		strokes.append(line[cursor])
		cursor += 1
	# Clear the active keys first. Combine overlapping strokes before
	# updating the meshes, so a release never cancels a new strike.
	for n in strokes:
		automatic[n.lane] = 0.
		attack[n.lane] = 0.
	for n in strokes:
		var k := n.lane
		var age := time - n.start
		var press := smoothstep(-THROW, 0., age)
		var lift := 1. - smoothstep(n.end, n.end + .050, time)
		automatic[k] = maxf(automatic[k], press * lift)
		var hit := press * (1. - smoothstep(.008, .066, age))
		attack[k] = maxf(attack[k], hit)
	for i in range(strokes.size() - 1, -1, -1):
		var n := strokes[i]
		_pose(n.lane)
		if time >= maxf(n.end + .050, n.start + .066):
			strokes.remove_at(i)

# Use the house keybed's ownership count. Two fingers may hold the
# same note, and the automatic performance can overlap a visitor's key.
func _show_key(k: int, is_down: bool) -> void:
	if not manual.has(k):
		manual.append(k)
	if is_down:
		finger[k] = 1.
		struck[k] = 0.
		_pose(k)


func _ring(k: int, speed: float) -> void:
	if not ringing.has(k):
		ringing.append(k)
	var index := midi[k] - Parts.CELESTA_LOW
	levels[k] = lerpf(-20., -6., smoothstep(0., .93, speed))
	fade[k] = -1.
	voices[k].strike(samples.bells[index], levels[k], samples.rates[index])


func _release(k: int) -> void:
	if not sustain and not foot:
		fade[k] = 0.


func _dampen(dt: float) -> void:
	for i in range(ringing.size() - 1, -1, -1):
		var k := ringing[i]
		if fade[k] < 0. and down[k] == 0 and not sustain and not foot:
			fade[k] = 0.
		if fade[k] >= 0.:
			fade[k] += dt
		var voice := voices[k]
		if not voice.playing or fade[k] >= DAMP:
			voice.stop()
			ringing.remove_at(i)
		elif fade[k] >= 0.:
			var t := fade[k] / DAMP
			voice.level(levels[k] - 44. * t * t)


func _quiet() -> void:
	for c: XRController3D in app.hands:
		if _pointing.get(c, false):
			Hands.clear_pose(c, self)
	_pointing.clear()
	for k in manual:
		down[k] = 0
		finger[k] = 0.
		struck[k] = 1.
		_pose(k)
	if sustain:
		sustain = false
		_foot()
	manual.clear()
	owners.clear()
	prev.clear()
	_tracked.clear()
	for k in ringing:
		voices[k].stop()
	ringing.clear()


func _touch(who: Variant, at: Vector3, dt: float) -> void:
	var p := _frame.affine_inverse() * at
	if not prev.has(who):
		_tracked.append(who)
	var was: int = owners.get(who, -1)
	var hit := contact(p)
	var k := int(hit.x)
	var before: float = prev.get(who, p.y + .009)
	prev[who] = p.y
	if k == was and k >= 0 and hit.y > LIFT:
		return
	if was >= 0:
		_let_go(was)
		owners.erase(who)
	if k >= 0 and hit.y >= PRESS:
		var speed := clampf((before - p.y) / maxf(dt, .001), .12, 1.)
		if who is XRController3D:
			Haptics.clack(who, .14 + speed * .20)
		_press(k, speed)
		owners[who] = k


func _process(dt: float) -> void:
	if app.menu.visible or app.seasons.is_open() or get_tree().paused:
		if not prev.is_empty() or not manual.is_empty() or not ringing.is_empty() or sustain or not _pointing.is_empty():
			_quiet()
		return
	_point_fingers()
	var push := not get_viewport().use_xr and Input.is_key_pressed(KEY_CTRL)
	var tips := PushButton.tips()
	for tip: Array in tips:
		var who: Variant = tip[2]
		if who is XRController3D and app.grabber.held(who):
			continue
		if who is XRController3D and app.grabber.pulling_trigger(who):
			push = true
		_touch(who, tip[0], dt)
	# A desktop Q release removes its tip, as does loss of tracking.
	if prev.size() > 0:
		for j in range(_tracked.size() - 1, -1, -1):
			var who: Variant = _tracked[j]
			var found := false
			for tip: Array in tips:
				if tip[2] == who and not (who is XRController3D and app.grabber.held(who)):
					found = true
					break
			if not found:
				if owners.has(who):
					_let_go(owners[who])
					owners.erase(who)
				prev.erase(who)
				_tracked.remove_at(j)
	if sustain != push:
		sustain = push
		_foot()
	for i in range(manual.size() - 1, -1, -1):
		var k := manual[i]
		struck[k] += dt
		if down[k] == 0:
			finger[k] = move_toward(finger[k], 0., dt / .05)
		_pose(k)
		if finger[k] == 0. and struck[k] >= .063:
			manual.remove_at(i)
	_dampen(dt)
