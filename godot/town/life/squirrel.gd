extends MeshInstance3D
## One squirrel, always under an oak near you. It sits and eats, hops to the next spot, and when you
## come close it winds its way up the trunk and keeps the trunk between you and itself.
## A slow timer looks round. Frames are only spent while it runs or you walk about below it.

const Shapes := preload("res://town/life/shapes.gd")
const Stock := preload("res://town/flora/stock.gd")
const SHY := 5.0           # how close you get
const BOLD := 10.0         # how far you go before it comes down
const PERCH := 2.15        # up the trunk of a full-grown oak
const TURNS := 1.3         # round the trunk on its way up

enum {FEED, HOP, DASH, CLIMB, HIDE, DESCEND}

var state := FEED
var tree := []             # the oak it lives in, as the planter lists it
var _town: Node
var _paint: ShaderMaterial
var _oaks: Array = []
var _rings := {}           # variant -> [height, middle of the trunk, radius] from the ground up
var _look := Timer.new()
var _rng := RandomNumberGenerator.new()
var _on := false
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _done := 0.0           # metres along the present move
var _turn := 0.0           # where it is on the trunk
var _high := 0.0
var _way := 1.0
var _stride := 0.0
var _wait := 0.0


func setup(town: Node, paint: ShaderMaterial) -> void:
	_town = town
	_paint = paint
	_rng.seed = 77
	mesh = _build(paint)
	set_meta(&"no_ink", true)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-.3, -.1, -.4), Vector3(.6, .6, .8))
	hide()
	set_process(false)
	for oak: Array in Stock.rooted.get(&"oak", []):
		if _yard(oak).size() >= 2:
			_oaks.append(oak)
	for variant: int in Stock.VARIANTS.oak:
		# The trunk is the first thing the oak grows: six rings of seventeen corners (growth.gd).
		var points: PackedVector3Array = Stock.plant(&"oak", variant).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var rings := []
		for r in 5:
			var middle := Vector3.ZERO
			for k in 16:
				middle += points[r * 17 + k] / 16.0
			rings.append([middle.y, middle, points[r * 17 + 2].distance_to(middle)])
		_rings[variant] = rings
	_look.wait_time = .4
	_look.timeout.connect(_watch)
	add_child(_look)


func come(on: bool) -> void:
	if on == _on or _oaks.is_empty():
		return
	_on = on
	if on:
		_look.start()
	elif not visible:
		_look.stop()


# Places on the grass by this tree: off the pavement and clear of every wall.
func _yard(oak: Array) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var foot: Vector3 = oak[0]
	for k in 12:
		var at := foot + Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) * (.85 + .11 * k)
		var free := true
		for x: float in _town.terrain.xs:
			free = free and absf(at.x - x) > 6.3
		for z: float in _town.terrain.zs:
			free = free and absf(at.z - z) > 6.3
		var lot: Dictionary = _town.lots[_town.nearest_site(at)]
		if free and not lot.rect.grow(.5).has_point(Vector2(at.x, at.z)):
			at.y = _town.terrain.G + _town.terrain.ground(at.x, at.z)
			if absf(at.y - foot.y) < .5:
				spots.append(at)
	return spots


func _eye() -> Vector3:
	return _town.head.global_position


func _unseen(at: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	var way := at - camera.global_position
	return way.length() > 32.0 or way.normalized().dot(-camera.global_basis.z) < .25


func _watch() -> void:
	var eye := _eye()
	if not _on:
		if not visible or _unseen(global_position):
			hide()
			set_process(false)
			_look.stop()
		return
	if tree.is_empty() or not visible or eye.distance_to(global_position) > 38.0:
		if not visible or _unseen(global_position):
			_move_house(eye)
		return
	var near := Vector2(eye.x - tree[0].x, eye.z - tree[0].z).length()
	match state:
		FEED:
			_wait -= _look.wait_time
			if eye.distance_to(global_position) < SHY:
				_flee()
			elif _wait <= 0.0:
				var spots := _yard(tree)
				_go(HOP, spots[_rng.randi() % spots.size()])
		HIDE:
			set_process(near < BOLD)     # only while there is somebody to hide from
			_wait = 3.0 if near < BOLD else _wait - _look.wait_time
			if _wait <= 0.0:
				state = DESCEND
				set_process(true)


func _move_house(eye: Vector3) -> void:
	hide()
	var best := []
	var least := INF
	for oak: Array in _oaks:
		var d: float = eye.distance_to(oak[0])
		if d > 9.0 and d < least and _unseen(oak[0]):
			best = oak
			least = d
	if best.is_empty() or least > 60.0:
		return
	tree = best
	var spots := _yard(tree)
	global_position = spots[_rng.randi() % spots.size()]
	rotation = Vector3(0, _rng.randf() * TAU, 0)
	state = FEED
	_wait = 4.0
	set_process(false)
	_paint.set_shader_parameter("running", 0.0)
	show()


func _go(how: int, to: Vector3) -> void:
	state = how
	_from = global_position
	_to = to
	_done = 0.0
	set_process(true)


func _flee() -> void:
	# To the foot of the trunk on its own side, then up and round, away from you.
	var out: Vector3 = (global_position - tree[0]) * Vector3(1, 0, 1)
	_turn = atan2(out.x, out.z)
	var eye: Vector3 = _eye() - tree[0]
	_way = -1.0 if wrapf(atan2(eye.x, eye.z) - _turn, -PI, PI) > 0.0 else 1.0
	_high = .28
	_wait = 0.0
	_go(DASH, _on_trunk().origin)


# The bark at its present height and turn: +y out of the trunk and +z along the way it climbs.
func _on_trunk() -> Transform3D:
	# The oaks at 742 are stretched to fit the garden. Their height and
	# trunk width can differ even when they use the same nursery stock.
	var frame: Basis = tree[3]
	var rings: Array = _rings[tree[4]]
	var y := _high / frame.y.length()
	var k := 0
	while k < rings.size() - 2 and rings[k + 1][0] < y:
		k += 1
	var u := clampf((y - rings[k][0]) / (rings[k + 1][0] - rings[k][0]), 0.0, 1.0)
	var middle: Vector3 = rings[k][1].lerp(rings[k + 1][1], u)
	var out := Vector3(sin(_turn), 0, cos(_turn))
	var at: Vector3 = tree[0] + frame * middle \
			+ out * (lerpf(rings[k][2], rings[k + 1][2], u) * frame.x.length() + .004)
	at.y = tree[0].y + _high
	return Transform3D(Basis(out.cross(Vector3.UP), out, Vector3.UP).orthonormalized(), at)


func _process(dt: float) -> void:
	var speed := 0.0
	match state:
		HOP, DASH:
			var run := _from.distance_to(_to)
			speed = 3.4 if state == DASH else 1.5
			_done += speed * dt
			var u := minf(1.0, _done / maxf(run, .05))
			var at := _from.lerp(_to, u)
			at.y = maxf(at.y, _town.terrain.G + _town.terrain.ground(at.x, at.z)) + .055 * absf(sin(_done * 13.0))
			global_position = at
			var way := _to - _from
			if run > .05:
				global_basis = global_basis.slerp(Basis(Vector3.UP, atan2(way.x, way.z)), minf(1.0, dt * 14.0)).orthonormalized()
			if u >= 1.0:
				if state == DASH:
					state = CLIMB
				else:
					state = FEED
					global_position = _to
					_wait = _rng.randf_range(2.5, 7.0)
		CLIMB, DESCEND:
			# In bursts, with a stop to look in between.
			var up := state == CLIMB
			_wait -= dt
			if _wait < -.55:
				_wait = .16 if up else .35
			speed = (3.0 if up else 1.5) if _wait <= 0.0 else 0.0
			var top: float = PERCH * (tree[3] as Basis).y.length()
			_high += (speed if up else -speed) * dt * .82
			_turn += _way * speed * dt * .82 * TURNS * TAU / top
			_cling(up, dt)
			if up and _high >= top:
				state = HIDE
				_wait = 3.0
			elif not up and _high <= .25:
				var spots := _yard(tree)
				_go(HOP, spots[_rng.randi() % spots.size()])
		HIDE:
			var eye: Vector3 = _eye() - tree[0]
			var off := wrapf(atan2(eye.x, eye.z) + PI * .86 - _turn, -PI, PI)     # not quite behind: it peeps
			if absf(off) > .22 or _wait < 0.0:
				speed = 1.6
				_way = signf(off)
				_turn += _way * minf(absf(off), speed * dt / .3)
			_cling(true, dt)
	_stride += speed * dt
	_paint.set_shader_parameter("stride", _stride)
	_paint.set_shader_parameter("running", 1.0 if state == HIDE else move_toward(_paint.get_shader_parameter("running"), 1.0 if state != FEED else 0.0, dt * 7.0))
	if state == FEED:
		_paint.set_shader_parameter("running", 0.0)
		set_process(false)


func _cling(head_up: bool, dt: float) -> void:
	var bark := _on_trunk()
	global_position = bark.origin
	# It leans into the spiral, and comes down head first as squirrels do.
	var lean := -_way * .62 * (1.0 if state != HIDE else .35)
	var pose := bark.basis * Basis(Vector3.UP, lean if head_up else PI - lean)
	global_basis = global_basis.orthonormalized().slerp(pose.orthonormalized(), minf(1.0, dt * 12.0)).orthonormalized()


func _build(paint: Material) -> Mesh:
	var s := Shapes.new()
	var fur := Color("#b5622f")
	var dark := Color("#8b4523")
	var cream := Color("#f3dcb8")
	s.ball(Vector3(0, .055, -.030), Vector3(.042, .046, .058), fur, Basis.IDENTITY, cream, -.62, 24, 16)
	s.ball(Vector3(0, .058, .032), Vector3(.034, .036, .056), fur, Basis(Vector3.RIGHT, -.12), cream, -.45, 24, 16)
	s.part(2)
	s.ball(Vector3(0, .092, .092), Vector3(.029, .029, .036), fur, Basis(Vector3.RIGHT, .15), cream, -.5, 24, 16)
	s.ball(Vector3(0, .084, .122), Vector3(.015, .013, .015), cream, Basis.IDENTITY, Color.TRANSPARENT, 0.0, 16, 10)
	s.ball(Vector3(0, .089, .136), Vector3(.0058, .0050, .0045), Color("#2b2230"), Basis.IDENTITY, Color.TRANSPARENT, 0.0, 12, 8)
	for side: float in [-1.0, 1.0]:
		s.ball(Vector3(side * .0235, .100, .108), Vector3(.0066, .0078, .0072), Color("#2b2230"), Basis.IDENTITY, Color.TRANSPARENT, 0.0, 14, 10)
		s.ball(Vector3(side * .0285, .1035, .1115), Vector3(.0022, .0022, .0022), Color("#fff6e2"), Basis.IDENTITY, Color.TRANSPARENT, 0.0, 8, 6)
		s.ball(Vector3(side * .019, .124, .078), Vector3(.0075, .0170, .0095), dark, Basis(Vector3.BACK, -side * .25), Color.TRANSPARENT, 0.0, 14, 10)
	s.part(3)
	for side: float in [-1.0, 1.0]:
		s.tube([Vector3(side * .022, .056, .060), Vector3(side * .021, .030, .054), Vector3(side * .015, .016, .052), Vector3(side * .010, .012, .056), Vector3(side * .009, .012, .061)],
				[.013, .0095, .0072, .0068, 0.0], dark, 12)
	s.part(5)
	# A small acorn held between the lowered paws right under the chin while sitting.
	s.ball(Vector3(0, .014, .058), Vector3(.0085, .0105, .0085), Color("#7a441f"), Basis(Vector3.RIGHT, .35), Color.TRANSPARENT, 0.0, 14, 10)
	s.ball(Vector3(0, .019, .054), Vector3(.0092, .0050, .0092), Color("#462814"), Basis(Vector3.RIGHT, .35), Color.TRANSPARENT, 0.0, 14, 8)
	s.part(4)
	for side: float in [-1.0, 1.0]:
		s.ball(Vector3(side * .036, .044, -.034), Vector3(.018, .032, .034), fur, Basis(Vector3.RIGHT, .3), Color.TRANSPARENT, 0.0, 18, 12)
		s.ball(Vector3(side * .038, .009, -.012), Vector3(.0110, .0085, .032), dark, Basis.IDENTITY, Color.TRANSPARENT, 0.0, 16, 10)
	# The tail is flat, straight and nearly as long as the rest. The shader curls it.
	s.part(1)
	var first := s._p.size()
	var line := []
	var thick := []
	for k in 21:
		var u := k / 20.0
		line.append(Vector3(0, 0, -.22 * u))
		thick.append(.040 * pow(sin(PI * clampf(u * .88 + .10, 0.0, 1.0)), .75) if k < 20 else 0.0)
	s.tube(line, thick, dark, 24)
	for v in range(first, s._p.size()):
		s._uv[v] = Vector2(0, -s._p[v].z / .22)
		if s._n[v].y > .35:
			s._c[v] = Color(fur, .1)
	return s.mesh(paint)
