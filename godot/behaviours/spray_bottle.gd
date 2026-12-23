# Behaviour "spray_bottle": a spray you hold and press. The hairspray and the shaving cream are cans
# with a push cap; the perfume is an atomizer with a squeeze bulb. Each sprays from its own nozzle, the
# way that nozzle points (NOZZLES).
#
# Taken in a tracked hand, it stands upright in the fist with its nozzle pointing forward out of the
# hand, so the index finger lies on the push cap (or the bulb). Pull the trigger, or press the top thumb
# button: it sprays for as long as you hold it (a tap still gives a short puff). The hairspray and the
# perfume give a fine mist that drifts and fades; it fogs a mirror it reaches and puts out a small
# flame. The shaving cream gives a rope of white foam instead, which lands and piles up where it falls:
# in a palm, in the tub, on the floor (lib/smears.gd).
extends Node3D

# Each spray's nozzle in its prop's own frame (metres, Godot axes): the point the spray leaves from and
# the way it goes. Measured off the built meshes: the hairspray's and the shaving cream's are the middles
# of the "nozzle hole" and "spout hole" parts in the parents' bathroom spec; the perfume's is the end of
# the game bottle's thin nozzle tube, which points away from its squeeze bulb.
const NOZZLES := {
	"hairspray": [Vector3(-0.0075, 0.127, 0.0), Vector3(-1.0, 0.0, 0.0)],
	"perfume": [Vector3(-0.0444, 0.1014, 0.0241), Vector3(-0.843, 0.0, 0.537)],
	"shaving cream": [Vector3(-0.0345, 0.1725, 0.0), Vector3(-0.94, -0.34, 0.0)],
}
const FOAMS := ["shaving cream"]
const TINTS := {"perfume": Color(1.0, 0.86, 0.97), "hairspray": Color(0.9, 0.96, 1.0)}
const MIN_SPRAY := 0.15           # seconds: a tap of the button still gives a short puff
const PUFF_EVERY := 1.0 / 30.0    # seconds between foam puffs: a rope, each touching the last
const FOAM_SPEED := 0.55          # metres a second out of the spout: foam oozes, it doesn't shoot
const HISS_EVERY := 0.4           # seconds between hisses while it sprays
const FOG_EVERY := 0.1            # seconds between looks for a mirror or a flame in the mist
const MIST_REACH := [0.16, 0.32, 0.48]   # metres along the mist where it fogs a mirror or douses a flame

static var _mist_mesh: SphereMesh
static var _mist_paint: StandardMaterial3D
static var _mist_fade: Gradient
static var _mist_grow: Curve

var app: Node
var prop: MeshInstance3D
var carried: Carried
var nozzle := Vector3.ZERO        # in the prop's frame
var aim := Vector3.FORWARD        # in the prop's frame
var foams := false
var sprays := 0                   # how many times it has been pressed
var spraying := false

var _mist: CPUParticles3D
var _foam: Smears
var _left := 0.0
var _puff_in := 0.0
var _hiss_in := 0.0
var _fog_in := 0.0
var _pressed_was := false
var _mirrors: Array = []


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	carried = prop.get_meta("carried", null)
	set_physics_process(false)
	var data: Array = NOZZLES.get(String(prop.name), [])
	if data.is_empty():   # a spray not measured yet: the middle of its top, spraying forward
		push_warning("spray_bottle: no nozzle measured for %s" % prop.name)
		var box := prop.mesh.get_aabb()
		data = [Vector3(box.get_center().x, box.end.y, box.get_center().z), Vector3.FORWARD]
	nozzle = data[0]
	aim = (data[1] as Vector3).normalized()
	foams = String(prop.name) in FOAMS
	if Settings.pc_detail:
		load("res://lib/pc_shapes/bottles.gd").spray_can(prop)
	if foams:
		_foam = Smears.of(Smears.Kind.FOAM, app)
	else:
		_build_mist()
	if carried == null:
		return
	carried.taken.connect(func(hand: XRController3D):
		_align(hand)
		_pressed_was = _pressing(hand)   # taken with the trigger already in: that is not a press
		set_physics_process(true))
	carried.released.connect(func(_hand: XRController3D):
		stop())


# Where the spray leaves, and the way it goes, in the world now.
func nozzle_point() -> Vector3:
	return carried.body.global_transform * nozzle if carried else prop.global_transform * nozzle


func nozzle_way() -> Vector3:
	return ((carried.body.global_basis if carried else prop.global_basis) * aim).normalized()


func _pressing(hand: XRController3D) -> bool:
	return app.grabber.pulling_trigger(hand) or app.grabber.pressing_thumb(hand)


# Stands it upright in the fist, its nozzle pointing forward out of the hand: the index finger then lies
# on the push cap. Only for a hand the headset tracks: a test's hand keeps the thing as it took it.
func _align(hand: XRController3D) -> void:
	if hand == null or carried == null or not hand.get_has_tracking_data():
		return
	var up := hand.global_basis.y.normalized()
	var fwd := -hand.global_basis.z
	fwd = fwd - up * fwd.dot(up)
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else -hand.global_basis.z.normalized()
	var flat := Vector3(aim.x, 0.0, aim.z)
	flat = flat.normalized() if flat.length_squared() > 0.01 else Vector3.FORWARD
	var mine := Basis(Vector3.UP.cross(flat), Vector3.UP, flat)   # the can's own up and nozzle way...
	var theirs := Basis(up.cross(fwd), up, fwd)                    # ...to the hand's up and forward
	var turned := (theirs * mine.transposed()).orthonormalized()
	var origin := hand.global_transform * Hands.GRIP - turned * carried.box.get_center()
	carried._grip = hand.global_transform.affine_inverse() * Transform3D(turned, origin)
	var seen_hand := Hands.collision_hand(hand)
	if seen_hand != null:
		var anchor := seen_hand.get_parent() as Node3D
		if anchor != null and anchor != hand:
			anchor.transform = carried._grip.affine_inverse()


# The mist: one emitter per spray, sharing one mesh and material with the others (made once).
func _build_mist() -> void:
	if _mist_mesh == null:
		_mist_mesh = SphereMesh.new()
		_mist_mesh.radius = 0.004
		_mist_mesh.height = 0.008
		_mist_mesh.radial_segments = 12 if Settings.pc_detail else 6
		_mist_mesh.rings = 6 if Settings.pc_detail else 3
		_mist_mesh.material = mist_paint()
		_mist_fade = Gradient.new()
		_mist_fade.set_color(0, Color(1, 1, 1, 0.6))
		_mist_fade.set_color(1, Color(1, 1, 1, 0.0))
		_mist_grow = Curve.new()
		_mist_grow.add_point(Vector2(0.0, 0.25))
		_mist_grow.add_point(Vector2(1.0, 1.0))
	_mist = CPUParticles3D.new()
	_mist.name = "spray mist"
	_mist.top_level = true
	_mist.local_coords = false
	_mist.emitting = false
	_mist.amount = 40
	_mist.lifetime = 0.55
	_mist.mesh = _mist_mesh
	_mist.direction = Vector3.FORWARD
	_mist.spread = 9.0
	_mist.initial_velocity_min = 2.2
	_mist.initial_velocity_max = 3.0
	_mist.damping_min = 5.0    # air slows a mist within half a metre
	_mist.damping_max = 6.5
	_mist.gravity = Vector3(0.0, -0.3, 0.0)
	_mist.scale_amount_min = 1.6
	_mist.scale_amount_max = 2.6
	_mist.scale_amount_curve = _mist_grow   # it spreads as it goes, from fine droplets...
	_mist.color = TINTS.get(String(prop.name), Color.WHITE)
	_mist.color_ramp = _mist_fade           # ...to a fading haze
	add_child(_mist)


# The mist's material, shared by every spray (and the warm-up in house.gd).
static func mist_paint() -> StandardMaterial3D:
	if _mist_paint == null:
		_mist_paint = StandardMaterial3D.new()
		_mist_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mist_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mist_paint.vertex_color_use_as_albedo = true
	return _mist_paint


# One press: it sprays until the button is let go, and for MIN_SPRAY at least.
func spray(hand: XRController3D = null) -> void:
	if carried == null or carried.broken:
		return
	sprays += 1
	spraying = true
	_left = MIN_SPRAY
	_puff_in = 0.0
	_hiss_in = 0.0
	_fog_in = 0.0
	_spray_step(0.0, hand if hand != null else carried.holder)
	set_physics_process(true)


func stop() -> void:
	spraying = false
	if _mist:
		_mist.emitting = false


func tidy() -> void:
	stop()
	set_physics_process(false)
	if _foam:
		_foam.clear()


func _physics_process(dt: float) -> void:
	if carried == null or carried.broken:
		stop()
		set_physics_process(false)
		return
	var hand := carried.holder
	var pressing := hand != null and _pressing(hand)
	if pressing and not _pressed_was:
		spray(hand)
	_pressed_was = pressing
	if spraying:
		_left -= dt
		if pressing or _left > 0.0:
			_spray_step(dt, hand)
		else:
			stop()
	if hand == null and not spraying:
		set_physics_process(false)


func _spray_step(dt: float, hand: XRController3D) -> void:
	var from := nozzle_point()
	var way := nozzle_way()
	if foams:
		_puff_in -= dt
		while _puff_in <= 0.0:
			_foam.shoot(from, way * FOAM_SPEED + carried.body.linear_velocity, carried.body.get_rid())
			_puff_in += PUFF_EVERY
	else:
		_mist.global_transform = Transform3D(Basis.IDENTITY, from)   # the emitter's own frame is the world's: `direction` is a world way
		_mist.direction = way
		_mist.emitting = true
		_fog_in -= dt
		if _fog_in <= 0.0:
			_fog_in = FOG_EVERY
			_fog(from, way)
	_hiss_in -= dt
	if _hiss_in <= 0.0:
		_hiss_in = HISS_EVERY
		Sounds.play("spray_mist", from, -6.0 if foams else -2.0, 0.62 if foams else randf_range(0.95, 1.08))
		if hand != null:
			Haptics.tap(hand, 0.3 if foams else 0.5)


# Mists a mirror in front of the nozzle, and douses a small flame the mist reaches.
func _fog(from: Vector3, way: Vector3) -> void:
	if _mirrors.is_empty():   # looked up on the first spray, not every step
		_mirrors = get_tree().get_nodes_in_group("mirrors")
	for dist: float in MIST_REACH:
		var at: Vector3 = from + way * dist
		Fire.douse(get_tree(), at, 0.10, 0.004)
		for m: Node in _mirrors:
			if is_instance_valid(m) and m.has_method("add_mist_patch"):
				m.add_mist_patch(at, 0.13, 0.55)
