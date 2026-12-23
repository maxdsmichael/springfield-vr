extends "res://town/opening/screen.gd"
## The opening from the inside, for a headset. You sit on a small cloud, and it goes where the film's
## camera goes. Your head stays your own: turn and lean as you like. The cloud never turns, tips or rolls.
## It keeps one heading through each piece of the film and takes the next behind a blink, and what you sit
## on stays still round you. That is what keeps a stomach calm.

# Where a new piece starts: the film's cuts that jump, and the way in through the classroom's wall. The
# cuts to and from the wheel of the wagon are left out: you stay on its bonnet.
const PIECES := [0,160,219,320,452,533,647,747,839,935,996,1045,1115,1142,1168,1211,1233,1254,1297,1438,1454,1589,1629,1726]
# Room for a cloud where the film's lens squeezes in. Metres, in the world.
const SHIFT := {219: Vector3(0,.3,0), 452: Vector3(0,.3,0), 747: Vector3(-.5,.35,-.15), 1045: Vector3(1.2,.5,0), 1115: Vector3(0,0,-1.1), 1168: Vector3(0,.7,2.4), 1211: Vector3(0,.7,2.4),
		1233: Vector3(0,.7,2.4), 1589: Vector3(0,.64,-.62)}
const LOW := .81          # no eye is lower: 1.15 m above the street
const SMOOTH := 9         # frames before and after that share in each place: no sudden starts or stops
const HOLD := .5          # frames it stays shut before and after a cut, so a whole picture is dark
const SHUT := 2.5         # frames a blink takes to close
const OPEN := 4.0         # and to open again
const WIDE := 2.6         # how much larger the parting clouds are here than in a 16:9 picture
var _tour: Node
var _player: Node3D
var _view: RoomView
var _rest := Transform3D.IDENTITY     # your head in your own room, level, when you sat down
var _stood := Transform3D.IDENTITY    # where your room was in the town
var _hands := {}                      # your hands -> where they were in it
var _headings := PackedFloat32Array()
var _path := PackedVector3Array()     # where your eyes are at each frame of the film
var _piece := -1
var _level := 0.0                     # how dark playback wants it
var _blink := 0.0
var _tint := Color.BLACK
var _milk := Color.WHITE              # the inside of a cloud at this hour
var _skin := ShaderMaterial.new()


func board(town: Node, tour: Node) -> void:
	_tour = tour
	_player = town.player
	_view = town.house.view
	hide()
	_controls(_player.head, {&"pause": "A", &"seasons": "Y", &"explore": "Sticks", &"replay": "Point", &"recenter": "X", &"screen": "Point", &"skip": "B"},
			town.seasons, tour.playback.toggle_picker)
	_desk_quad.position = Vector3(0, -.60, -1.55)
	_desk_quad.rotation.x = -.38
	_desk_quad.scale = Vector3.ONE * .34
	_panel.position = Vector3(1.24, -.02, -1.30)
	_panel.rotation.y = -.76
	_panel.scale = Vector3.ONE * .42
	for paint: StandardMaterial3D in [(_desk_quad.mesh as QuadMesh).material, (_panel.mesh as QuadMesh).material, (_beam.mesh as QuadMesh).material, _dot.mesh.material]:
		paint.no_depth_test = true   # a wall or a car may be nearer than the buttons
		paint.render_priority = 40   # under the fade
	(_beam.mesh as QuadMesh).material.render_priority = 41
	_dot.mesh.material.render_priority = 42
	_cloud()


# Your seat: two rings of puffs with a cushion in the middle, low enough to look over.
func _cloud() -> void:
	_skin.shader = preload("res://town/opening/seat_cloud.gdshader")
	var puff := SphereMesh.new()
	puff.radius = 1.0
	puff.height = 2.0
	puff.radial_segments = 20
	puff.rings = 10
	puff.material = _skin
	var spots: Array[Transform3D] = []
	for i in 11:
		var a := TAU * i / 11.0
		var size := .25 + .055 * sin(i * 2.4) + .03 * cos(i * 5.1)
		spots.append(Transform3D(Basis.from_scale(Vector3(size * 1.12, size, size * 1.12)),
				Vector3(.80 * sin(a), -1.04 + .03 * sin(i * 1.7), -.74 * cos(a))))
	for i in 7:
		var a := TAU * (i + .4) / 7.0
		spots.append(Transform3D(Basis.from_scale(Vector3(.34, .22, .32)), Vector3(.45 * sin(a), -1.07, -.42 * cos(a))))
	spots.append(Transform3D(Basis.from_scale(Vector3(.52, .24, .48)), Vector3(0, -1.10, 0)))
	for i in 5:   # its underside hangs in smaller lumps
		var a := TAU * (i + .2) / 5.0
		spots.append(Transform3D(Basis.from_scale(Vector3(.36, .20, .34)), Vector3(.46 * sin(a), -1.26, -.42 * cos(a))))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = puff
	batch.instance_count = spots.size()
	for i in spots.size():
		batch.set_instance_transform(i, spots[i])
	var seat := MultiMeshInstance3D.new()
	seat.name = "Cloud"
	seat.multimesh = batch
	seat.layers = LAYER
	seat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seat.set_meta(&"no_ink", true)
	add_child(seat)


func open(_film_camera: Camera3D, _lend: Array[Node]) -> void:
	_stood = _player.global_transform
	for c: XRController3D in [_player.left, _player.right]:   # physics moves your hands, and it rests now
		var hand := Hands.collision_hand(c)
		_hands[hand] = hand.global_transform
		hand.top_level = false
		hand.transform = Transform3D.IDENTITY
	_mask = _eye.cull_mask
	_eye.cull_mask |= LAYER
	_tour._cards.surround(true)
	weathered()
	if _headings.is_empty():
		_plan()
	_piece = -1
	_blink = 0.0
	show_bar(false)
	show()
	_measure()


func weathered() -> void:
	var air: ShaderMaterial = _tour._cards._air
	for item: StringName in [&"hour", &"overcast", &"snow"]:
		_skin.set_shader_parameter(item, air.get_shader_parameter(item))
	var hour: float = air.get_shader_parameter(&"hour") if air.get_shader_parameter(&"hour") != null else 13.2
	var cover: float = air.get_shader_parameter(&"overcast") if air.get_shader_parameter(&"overcast") != null else 0.0
	_milk = Color("5d6a8c").lerp(Color("eeedec").lerp(Color("71808f"), smoothstep(.35, 1.0, cover)),
			smoothstep(5.55, 7.6, hour) * (1.0 - smoothstep(17.3, 19.65, hour)))


func close() -> void:
	_let_go()
	_blink = 0.0
	_eye.cull_mask = _mask
	_tour._cards.surround(false)
	_player.global_transform = _stood
	for hand: Node3D in _hands:
		hand.top_level = true
		hand.global_transform = _hands[hand]
	_hands.clear()


# The way through the film, once, in the dark before it starts. One heading for each piece: the middle of
# all the ways the film looks in it.
func _plan() -> void:
	var wagon: Node3D = _tour._drive._wagon.body
	var car: Node3D = _tour._drive._saloon.body
	for i in PIECES.size():
		var from: int = PIECES[i]
		var to: int = PIECES[i + 1] if i + 1 < PIECES.size() else _tour.FRAMES
		var first := INF
		var most := Vector2.ZERO
		var film := PackedVector3Array()
		for frame in range(from, to):
			_tour.pose(frame)
			var ahead: Vector3 = -_tour.camera.global_basis.z
			var yaw := atan2(-ahead.x, -ahead.z)
			if first == INF:
				first = yaw
			if from != 1297:   # there it is back at the driver, all the way
				var off := angle_difference(first, yaw)
				most = Vector2(minf(most.x, off), maxf(most.y, off))
			var eye: Vector3 = _tour.camera.global_position
			if from == 1297:
				eye = wagon.position + Vector3(-1.9, 2.0, 0)
			elif from == 1045:   # beside the car all the way: the film's camera swings in to it
				eye = car.position + Vector3(2.73, 1.12, .24)
			elif from == 1438:
				eye.x = lerpf(100, eye.x, .3)   # the film whips past the shops
			eye += SHIFT.get(from, Vector3.ZERO)
			eye.y = maxf(eye.y, LOW)
			film.append(eye)
		_headings.append(first + (most.x + most.y) * .5)
		for j in film.size():
			var reach := mini(SMOOTH, mini(j, film.size() - 1 - j))
			var sum := Vector3.ZERO
			for k in range(j - reach, j + reach + 1):
				sum += film[k]
			_path.append(sum / (reach * 2 + 1))


# Where your head is in your own room, and which way you face. The cloud comes under it.
func _measure() -> void:
	var ahead := (-_eye.basis.z).slide(Vector3.UP)
	if ahead.length() < 0.1:   # looking straight up or down
		ahead = _eye.basis.y.slide(Vector3.UP)
	_rest = Transform3D(Basis(Vector3.UP, atan2(-ahead.x, -ahead.z)), _eye.position)


func recenter() -> void:
	_measure()
	_sit()


func _sit() -> void:
	_player.global_transform = global_transform * _rest.affine_inverse()
	# The rain and the sounds are where you are.
	_tour.camera.global_transform = _eye.global_transform


# While the film waits you may drift about: the left stick goes where you look, the right one up and down.
# The cloud keeps its heading here too. follow() brings it back.
func drift(dt: float, look: RefCounted) -> bool:
	var stick: Vector2 = _player.left.get_vector2("primary")
	var lift: float = _player.right.get_vector2("primary").y
	if stick.length() < .2 and absf(lift) < .2:
		return false
	look._remember(_tour.camera)
	var way := Basis(Vector3.UP, _eye.global_rotation.y) * Vector3(stick.x, 0, -stick.y) + Vector3.UP * lift
	var at := global_position + way.limit_length() * 3.4 * minf(dt, .05)
	at.y = maxf(at.y, LOW + _tour._app.terrain.ground(at.x, at.z))
	global_position = at
	_blink = 0.0
	_sit()
	return true


# After the director has posed the film.
func follow(frame: float) -> void:
	var cards: Node3D = _tour._cards
	var piece := PIECES.bsearch(floori(frame), false) - 1
	var from: int = PIECES[piece]
	var to: int = PIECES[piece + 1] if piece + 1 < PIECES.size() else 1 << 20
	var here := mini(floori(frame), _path.size() - 1)
	var eye := _path[here]
	if here + 1 < mini(to, _path.size()):
		eye = eye.lerp(_path[here + 1], frame - here)
	else:   # the last frame of a piece goes on as the one before it did
		eye += (eye - _path[here - 1]) * (frame - here)
	global_transform = Transform3D(Basis(Vector3.UP, _headings[piece]), eye)
	_sit()
	if from == 160 and cards.visible:
		cards._clouds.global_transform = global_transform.scaled_local(Vector3(WIDE, WIDE, 1))
	if piece != _piece:
		_piece = piece
		_view.settle()
	_blink = maxf(1.0 - (frame - from - HOLD) / OPEN if from > 0 else 0.0, 1.0 - (to - frame - HOLD) / SHUT)
	_tint = _milk if from == 160 and frame < 200 or to == 160 else Color.BLACK
	if cards._fade.visible:   # the dark before the title
		_blink = maxf(_blink, cards._fade.color.a)
		_tint = Color.BLACK
		cards._fade.hide()
	if _tour._app.squalls._mode == "hurricane" and not cards.visible:   # its calm eye passes over, and your cloud clears too
		_skin.set_shader_parameter(&"overcast", _tour._app.squalls._sky.get_shader_parameter(&"overcast"))
	_shade()


func draw_frame() -> void:
	pass


func fade(level: float) -> void:
	_level = level
	if _tour.playback.paused:   # nobody waits in the dark. follow() puts the blink back
		_blink = move_toward(_blink, 0.0, .05)
	_shade()


func _shade() -> void:
	# The dark lies over the blink, so a white blink goes dark smoothly too.
	_fade.set_fade_level(self, Color(_tint, clampf(_blink, 0, 1)).blend(Color(0, 0, 0, clampf(_level, 0, 1))))


# A hand in your lap points at the buttons, so pointing alone does not bring them up. The trigger does.
func point(ray: Transform3D) -> bool:
	return super(ray) and _desk_quad.visible
