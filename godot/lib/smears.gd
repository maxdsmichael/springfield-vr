# What a spray or a lipstick leaves on things: shaving-cream foam that piles up where it lands, and
# lipstick marks. One of each kind for the whole house (Smears.of), each drawn as one MultiMesh: one
# draw call however many puffs or dabs there are. The copies are pooled; when the pool is full, the
# oldest is used again.
#
# Foam flies from a can's spout, falls, and sticks where it lands: on a surface, or in an open palm
# (then it rides on that hand). Landing on foam, it sits on top, so it piles up. It stays a while, then
# sinks away. A palm rubbed over it, a towel, a tissue or a rag wipes it off; a running tap or shower
# rinses it, and so does a hand under one.
#
# A lipstick mark is a line of small flat dabs on a surface. It stays until it is wiped.
#
# Nothing runs while there is none of a kind: its physics step is switched on with the first puff or
# dab and off with the last. While there is some, it looks for wipers and water 12 times a second; a
# wiper outside the box round all of it is passed over at once.
class_name Smears
extends MultiMeshInstance3D

enum Kind { FOAM, LIPSTICK }

const POOL := [192, 768]         # copies of each kind (by Kind)
const PUFF := 0.011              # metres: a foam puff's radius
const DAB := 0.0028              # metres: a lipstick dab's radius
const OFF_SURFACE := 0.0006      # metres a dab lies off its surface, so the two don't flicker
const FOAM_LASTS := 90.0         # seconds foam stays before it starts to sink away
const SINKS := 2.0               # seconds it takes to sink away
const FLIES := 1.5               # seconds a puff may fly before it is lost (out of a window)
const FALL := 9.8                # metres a second squared: foam falls as anything does, from a slow start
const CATCH := 0.05              # metres from a palm a puff lands in it
const IN_PALM := 0.03            # metres from the palm's middle it settles, at most
const WIPE_PALM := 0.075         # metres round a rubbing palm that wipes
const WIPE_CLOTH := 0.095        # and round a held towel, tissue or rag
const RUB := 0.12                # metres a second: a palm moving at least this fast rubs; a still one holds foam
const CHECK_EVERY := 6           # physics steps between looks for wipers, water and age (12 a second at 72 Hz)
const RINSE_ACROSS := 0.14       # metres round a stream's line that it rinses, as the soap bar's lather
const RINSE_DOWN := 1.2          # metres below a stream's mouth it still reaches
const WIPES := ["towel", "tissue", "paper", "mop", "sponge", "rag"]

const FOAM_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

// White foam, bluish where it turns away, with a dark ink rim round its edge: one pass, no outline mesh.
void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 foam = mix(vec3(1.0, 1.0, 0.98), vec3(0.8, 0.86, 0.93), smoothstep(0.35, 0.8, rim));
	ALBEDO = mix(foam, vec3(0.102, 0.063, 0.063), smoothstep(0.86, 0.93, rim));
}
"""

static var _kinds := {}            # Kind -> Smears: one each for the house
static var _foam_shader: Shader
static var _paints := {}           # Kind -> Material, made once
static var _meshes := {}           # Kind -> Mesh, made once
static var _probe := PhysicsRayQueryParameters3D.new()

var kind := Kind.FOAM
var app: Node
var _at := PackedVector3Array()    # each copy's place: in the frame of what it lies on, or the world's
var _out := PackedVector3Array()   # the way its surface faces, in the same frame
var _on: Array[Node3D] = []        # what it lies on and moves with (a hand), or null: it stays put
var _born := PackedFloat32Array()  # when it landed (seconds of play), or -1: free
var _vel := PackedVector3Array()   # a flying puff's speed
var _ignore: Array = []            # a flying puff's [RID] the ray passes through: the can that made it
var _flying: Array[int] = []
var _riding := 0                   # how many ride on a hand: their copies move every step
var _live := 0
var _next := 0
var _high := 0                     # copies shown: one past the highest used
var _clock := 0.0
var _step := 0
var _box := AABB()                 # round every copy lying still in the world: a wiper outside it wipes nothing
var _boxed := false
var _palm_was := {}                # hand -> where its palm was at the last look
var _streams: Array = []           # the house's running water (each tap's Water), found once


# The house's one Smears of this kind, made the first time it is asked for: at load, by the behaviour
# that will make it (spray_bottle.gd, lipstick.gd), so nothing is made during play.
static func of(what: Kind, main: Node) -> Smears:
	var s: Smears = _kinds.get(what)
	if s != null and is_instance_valid(s):
		return s
	s = Smears.new()
	s.kind = what
	s.app = main
	s.name = "Foam" if what == Kind.FOAM else "Lipstick marks"
	_kinds[what] = s
	var home: Node = main.house if main != null and main.get("house") != null else main
	home.add_child(s)
	return s


# The material and mesh for a kind, shared by everything that draws it (and by the warm-up in house.gd).
static func paint(what: Kind) -> Material:
	if not _paints.has(what):
		if what == Kind.FOAM:
			if _foam_shader == null:
				_foam_shader = Shader.new()
				_foam_shader.code = FOAM_SHADER
			var sm := ShaderMaterial.new()
			sm.shader = _foam_shader
			_paints[what] = sm
		else:
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.albedo_color = Color("#D91E36")   # as the mirror's own lipstick strokes
			_paints[what] = m
	return _paints[what]


static func shape(what: Kind) -> Mesh:
	if not _meshes.has(what):
		if what == Kind.FOAM:
			var ball := SphereMesh.new()   # a unit ball; each copy is scaled to its puff
			ball.radius = 1.0
			ball.height = 2.0
			ball.radial_segments = 8
			ball.rings = 5
			_meshes[what] = ball
		else:
			var disc := CylinderMesh.new()   # a flat unit disc across x and z; each copy is turned to its surface
			disc.top_radius = 1.0
			disc.bottom_radius = 1.0
			disc.height = 0.02
			disc.radial_segments = 10
			disc.rings = 1
			disc.cap_bottom = false
			_meshes[what] = disc
	return _meshes[what]


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var count: int = POOL[kind]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = shape(kind)
	mm.instance_count = count
	mm.visible_instance_count = 0
	multimesh = mm
	material_override = paint(kind)
	_at.resize(count)
	_out.resize(count)
	_on.resize(count)
	_born.resize(count)
	_born.fill(-1.0)
	_vel.resize(count)
	_ignore.resize(count)
	set_physics_process(false)


func count() -> int:
	return _live


func flying() -> int:
	return _flying.size()


# Where a copy is now, in the world.
func where(i: int) -> Vector3:
	var on := _on[i]
	return on.global_transform * _at[i] if on != null and is_instance_valid(on) else _at[i]


# Where the copies are now, in the world: all of them, or only those riding on `on` (a hand).
func points(on: Node3D = null) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in _high:
		if _born[i] >= 0.0 and not i in _flying and (on == null or _on[i] == on):
			out.append(where(i))
	return out


# A puff of foam leaves `from` at `speed`. `ignore`: the body it comes out of.
func shoot(from: Vector3, speed: Vector3, ignore: RID = RID()) -> void:
	var i := _take()
	_at[i] = from
	_vel[i] = speed
	_out[i] = Vector3.UP
	_ignore[i] = [ignore] if ignore.is_valid() else []
	_flying.append(i)
	_show(i)


# A copy laid at once where a surface facing `out` is (a lipstick dab), or riding on `on`.
func lay(at: Vector3, out: Vector3, on: Node3D = null) -> void:
	var i := _take()
	_land(i, at, out, on)


func clear() -> void:
	for i in _high:
		_born[i] = -1.0
		_on[i] = null
		multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	_flying.clear()
	_riding = 0
	_live = 0
	_boxed = false
	_next = 0
	_high = 0
	multimesh.visible_instance_count = 0
	set_physics_process(false)


# Wipes every copy within `radius` of `at`, except those riding on `keep` (the hand doing the wiping
# holds its own foam). Returns how many went.
func wipe(at: Vector3, radius: float, keep: Node3D = null) -> int:
	var gone := 0
	var r2 := radius * radius
	if _riding == 0 and (not _boxed or not _box.grow(radius).has_point(at)):
		return 0
	for i in _high:
		if _born[i] >= 0.0 and (keep == null or _on[i] != keep) and not i in _flying and where(i).distance_squared_to(at) < r2:
			_free(i)
			gone += 1
	return gone


func _take() -> int:
	var i := _next
	_next = (_next + 1) % _born.size()
	if _born[i] >= 0.0:   # the pool is full: the oldest goes
		_free(i)
	_born[i] = _clock
	_on[i] = null
	_live += 1
	_high = maxi(_high, i + 1)
	multimesh.visible_instance_count = _high
	set_physics_process(true)
	return i


func _free(i: int) -> void:
	if _born[i] < 0.0:
		return
	_born[i] = -1.0
	if _on[i] != null:
		_riding -= 1
		_on[i] = null
	_flying.erase(i)
	_live -= 1
	multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))


func _land(i: int, at: Vector3, out: Vector3, on: Node3D) -> void:
	_born[i] = _clock
	if kind == Kind.FOAM:
		at = _on_the_pile(i, at, out)
	else:
		at += out * OFF_SURFACE
	if on != null:
		var to_on := on.global_transform.affine_inverse()
		_at[i] = to_on * at
		_out[i] = to_on.basis * out
		_on[i] = on
		_riding += 1
	else:
		_at[i] = at
		_out[i] = out
		_box = _box.expand(at) if _boxed else AABB(at, Vector3.ZERO)
		_boxed = true
	_show(i)


# Foam landing on foam sits on top of it: the highest puff under it, plus most of a puff.
func _on_the_pile(i: int, at: Vector3, out: Vector3) -> Vector3:
	var lift := 0.0
	for j in _high:
		if j == i or _born[j] < 0.0 or j in _flying:
			continue
		var d := where(j) - at
		var up := d.dot(out)
		if (d - out * up).length() < PUFF * 1.3:
			lift = maxf(lift, up + PUFF * 1.2)
	return at + out * lift


func _show(i: int) -> void:
	var out := _out[i]
	var on := _on[i]
	var at := _at[i]
	if on != null and is_instance_valid(on):
		at = on.global_transform * at
		out = (on.global_basis * out).normalized()
	var b: Basis
	if kind == Kind.FOAM:
		var grow := 1.0
		var age := _clock - _born[i]
		if age > FOAM_LASTS:
			grow = clampf(1.0 - (age - FOAM_LASTS) / SINKS, 0.0, 1.0)
		b = _facing(out).scaled(Vector3(1.0, 0.8, 1.0) * PUFF * grow)   # a dollop, a little flat
	else:
		b = _facing(out).scaled(Vector3.ONE * DAB)   # the unit disc is 2 cm thick: a 0.06 mm film
	multimesh.set_instance_transform(i, Transform3D(b, at))


# A turn that takes y to `up`.
static func _facing(up: Vector3) -> Basis:
	var side := up.cross(Vector3.FORWARD if absf(up.y) > 0.9 else Vector3.UP).normalized()
	return Basis(side, up, side.cross(up)).orthonormalized()


func _physics_process(dt: float) -> void:
	_clock += dt
	if not _flying.is_empty():
		_fly(dt)
	if _riding > 0:
		for i in _high:
			if _on[i] != null and _born[i] >= 0.0:
				_show(i)
	_step += 1
	if _step % CHECK_EVERY == 0:
		_look(dt * CHECK_EVERY)
	if _live <= 0:
		_live = 0
		_high = 0
		_next = 0
		_boxed = false
		multimesh.visible_instance_count = 0
		set_physics_process(false)


func _fly(dt: float) -> void:
	var space := get_world_3d().direct_space_state
	var hands: Array = app.player.hands if app != null and app.get("player") != null else []
	for i: int in _flying.duplicate():
		var from := _at[i]
		var v := _vel[i] + Vector3.DOWN * FALL * dt
		var to := from + v * dt
		_vel[i] = v
		for c: XRController3D in hands:   # an open palm under it catches it
			var palm := c.global_transform * Hands.PALM
			if _empty(c) and palm.distance_to(to) < CATCH:
				_flying.erase(i)
				# It settles in the palm, each puff a golden-angle turn round from the last and spread over
				# the palm's middle, so a rope makes a mound there and not a tower.
				var turn := float(i) * 2.39996
				var out := IN_PALM * sqrt(fmod(float(i) * 0.618034, 1.0))
				_land(i, palm + Vector3(cos(turn) * out, 0.0, sin(turn) * out), Vector3.UP, c)
				break
		if not i in _flying:
			continue
		_probe.from = from
		_probe.to = to + v.normalized() * PUFF
		_probe.collision_mask = Layers.WORLD | Layers.HAND_WORLD | Layers.ITEMS
		_probe.exclude = _ignore[i]
		var hit := space.intersect_ray(_probe)
		if not hit.is_empty():
			_flying.erase(i)
			var body := hit.collider as Node3D
			var on: Node3D = body if body is RigidBody3D and not (body as RigidBody3D).freeze else null
			_land(i, hit.position + hit.normal * PUFF * 0.6, hit.normal, on)
		elif _clock - _born[i] > FLIES:
			_free(i)
		else:
			_at[i] = to
			_show(i)


func _empty(c: XRController3D) -> bool:
	return app != null and app.get("grabber") != null and not app.grabber.holding.has(c)


# Every few steps: wipers, water and age.
func _look(dt: float) -> void:
	if app == null or app.get("player") == null:
		return
	for c: XRController3D in app.player.hands:
		var held: Variant = (app.grabber.holding.get(c, {}) as Dictionary).get("thing") if app.grabber.holding.has(c) else null
		if held == null:
			var palm := c.global_transform * Hands.PALM
			var was: Vector3 = _palm_was.get(c, palm)
			_palm_was[c] = palm
			if palm.distance_to(was) / maxf(dt, 0.001) > RUB:
				wipe(palm, WIPE_PALM, c)
		else:
			_palm_was.erase(c)   # let go later, its palm hasn't rubbed from where it was now
			if _wipes(held):
				wipe(held.where(), WIPE_CLOTH)
		if kind == Kind.FOAM and int(c.get_meta("wet_until_ms", 0)) > Time.get_ticks_msec():
			for i in _high:   # a wet hand rinses the foam in it
				if _on[i] == c:
					_free(i)
	if kind == Kind.FOAM:
		_rinse()
		for i in _high:
			if _born[i] < 0.0 or i in _flying:
				continue
			var age := _clock - _born[i]
			if age > FOAM_LASTS + SINKS:
				_free(i)
			elif age > FOAM_LASTS:
				_show(i)


static func _wipes(held: Object) -> bool:
	if held is Cloth:
		return (held as Cloth).rag
	if held is Carried:
		var nm := String((held as Carried).part.name).to_lower()
		for w: String in WIPES:
			if w in nm:
				return true
	return false


# Foam under a running tap or shower washes away.
func _rinse() -> void:
	if _streams.is_empty() and app.get("house") != null:
		for b: Node in app.house.behaviours:   # once: the taps don't change
			if "water" in b and b.water is Water:
				_streams.append(b.water)
	for w in _streams:   # untyped: a freed stream is skipped, not cast
		if not is_instance_valid(w) or (w as Water).flow <= 0.05:
			continue
		var top: Vector3 = (w as Water).global_position
		for i in _high:
			if _born[i] < 0.0 or i in _flying:
				continue
			var p := where(i)
			if p.y < top.y + 0.03 and p.y > top.y - RINSE_DOWN and Vector2(p.x - top.x, p.z - top.z).length() < RINSE_ACROSS:
				_free(i)
