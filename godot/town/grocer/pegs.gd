extends Area3D
## The packets hanging over one belt. They swing when a hand or a carried thing
## goes through them, and follow the film's clock while it passes. At rest they
## are ordinary loose things and nothing here runs.

const PULL := 78.0   # a hanging bag this long swings about one and a half times a second
const DRAG := 2.4
const WIDEST := Vector2(.3, .34)

var packets: Array[Carried] = []
var shown: Array[Node3D] = []   # what the film sees: the packets, or doubles for those that are gone
var _lean: Array[Vector2] = []   # towards the shopper, and sideways, in radians
var _speed: Array[Vector2] = []
var _near := {}   # what is among them, and where it was


func setup(all: Array[Carried]) -> void:
	packets = all
	_lean.resize(all.size())
	_speed.resize(all.size())
	var row := AABB(_home(0).origin, Vector3.ZERO)
	for i in all.size():
		row = row.expand(_home(i).origin)
		all[i].taken.connect(func(_hand: XRController3D): _enter(all[i].body))
		all[i].put_back.connect(_settle.bind(i))
	collision_layer = 0
	collision_mask = Layers.HANDS | Layers.ITEMS
	monitorable = false
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = row.size + Vector3(.34, .42, .26)
	add_child(shape)
	position = row.get_center() + Vector3(0, -.12, .02)
	body_entered.connect(func(body: Node3D):
		if not (body is RigidBody3D and body.freeze):   # the packets themselves, at home
			_enter(body))
	body_exited.connect(func(body: Node3D): _near.erase(body))
	set_physics_process(false)


func _home(i: int) -> Transform3D:
	return packets[i].looks.get_meta(&"shelf")


func _enter(body: Node3D) -> void:
	if _near.is_empty():
		Sounds.play("paper_rustle", body.global_position, -16., randf_range(1.05, 1.25))
	_near[body] = _tip(body)
	set_physics_process(true)


# A hand's own middle is its wrist, well short of what touches the bags.
static func _tip(body: Node3D) -> Vector3:
	return body.global_transform * Hands.FINGERS if body is XRToolsCollisionHand else body.global_position


func _settle(i: int) -> void:
	_near.erase(packets[i].body)
	_lean[i] = Vector2.ZERO
	_speed[i] = Vector2(.5, 1.5)
	set_physics_process(true)


# Hangs straight again at once, for the film and for a shop with nobody in it.
func still() -> void:
	_near.clear()
	set_physics_process(false)
	for i in packets.size():
		_lean[i] = Vector2.ZERO
		_speed[i] = Vector2.ZERO
		if packets[i].body.freeze:
			packets[i].looks.transform = _home(i)


func _physics_process(dt: float) -> void:
	var busy := not _near.is_empty()
	for body: Variant in _near.keys():
		if not is_instance_valid(body):
			_near.erase(body)
			continue
		var now := _tip(body)
		var pace: Vector3 = ((now - _near[body]) / dt).limit_length(2.)
		_near[body] = now
		for i in packets.size():
			var away := global_basis.inverse() * (now - packets[i].body.global_position) + Vector3.UP * .13
			if packets[i].body != body and absf(away.x) < .13 and absf(away.y) < .2 and absf(away.z) < .17:
				_speed[i] += Vector2(pace.z, pace.x) * 9. * dt
	for i in packets.size():
		if not packets[i].body.freeze:
			_lean[i] = Vector2.ZERO
			_speed[i] = Vector2.ZERO
			continue
		_speed[i] -= (_lean[i] * PULL + _speed[i] * DRAG) * dt
		_lean[i] += _speed[i] * dt
		# Those behind stop it from swinging in.
		var held := _lean[i].clamp(Vector2(-.04, -WIDEST.y), WIDEST)
		if held != _lean[i]:
			_speed[i] *= -.25
			_lean[i] = held
		if _lean[i].length() + _speed[i].length() * .1 > .002:
			busy = true
		else:
			_lean[i] = Vector2.ZERO
		_hang(packets[i].looks, i, _lean[i])
	set_physics_process(busy)


func _hang(node: Node3D, i: int, lean: Vector2) -> void:
	var home := _home(i)
	node.transform = Transform3D(Basis.from_euler(Vector3(-lean.x, 0, lean.y)) * home.basis, home.origin)


# The air behind a passing camera, from its place along the row and the clock alone.
func stir(x: float, t: float) -> void:
	for i in shown.size():
		var past := x - _home(i).origin.x
		var breath := .009 + .026 * exp(-pow(maxf(absf(past) - .1, 0) * 1.9, 2))
		_hang(shown[i], i, breath * Vector2(.55 * (1. + sin(t * 6.1 + i * 1.9)), sin(t * 8.4 + i * 2.4)))
