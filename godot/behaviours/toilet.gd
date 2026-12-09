# Behaviour "toilet": lift the lid and the seat, press the handle and it flushes. The water in the bowl
# swirls round and sinks away with a rush, then the bowl fills again with a hiss. Written for every
# toilet in the house: the half bath has the first, and the two bathrooms upstairs use it too.
#
# The prop needs these parts, in its room spec (rooms/half-bath/spec.json has one; its sheet explains it):
#   "moving toilet lid"     a "hinge" along the back of the bowl: the lid
#   "moving toilet seat"    a "hinge" along the back of the bowl, just under the lid's: the seat (a "ring")
#   "moving toilet handle"  a "button" pushed down, with a long "travel": the flush lever on the tank
#   "moving toilet water"   a flat "round" with a "mark", lying in the bowl: the water. The mark shows the swirl
# The lid and seat swing by themselves, as every hinge does. This only adds what a toilet does besides:
# the seat lies under the lid, the lid comes down only onto a lowered seat, they clack shut, and the flush.
extends Node3D

const SWIRL := 2.2     # seconds the water swirls and sinks away
const REFILL := 3.5    # seconds the bowl takes to fill again
const FUNNEL := 0.11   # metres: how deep the whirlpool goes at its lowest
const SINKS := 0.06    # metres the middle of the water goes down the whirlpool
const FASTEST := 16.0  # radians a second: how fast it swirls just before it is gone
const UNDER := deg_to_rad(60.0)   # the lid must be lifted this far before a hand can get at the seat
const DOWN := deg_to_rad(10.0)    # the seat must be this near the bowl before the lid comes down onto it
const GAP := deg_to_rad(3.0)      # a lifted seat stops this short of the lid above it

const WHIRL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 water_col : source_color = vec3(0.36, 0.72, 0.91);
uniform float phase = 0.0;
uniform float rush = 0.0;

void fragment() {
	float v = clamp(UV.y, 0.0, 1.0);
	float swirl_a = fract(UV.x * 3.0 + pow(v, 0.80) * 2.15 - phase * 0.46);
	float swirl_b = fract(UV.x * 5.0 + pow(v, 0.90) * 3.10 - phase * 0.74 + 0.37);
	float ribbon = step(0.73 - 0.16 * rush, swirl_a) * (1.0 - smoothstep(0.74, 0.98, v));
	float fine = step(0.82 - 0.11 * rush, swirl_b) * (1.0 - smoothstep(0.56, 0.92, v));
	float jet_cells = fract(sin(floor(UV.x * 28.0 + phase * 3.4) * 91.7 + floor(v * 14.0) * 47.3) * 43758.5453);
	float collar = (1.0 - smoothstep(0.03, 0.24 + 0.09 * rush, v)) * step(0.30 - 0.22 * rush, jet_cells) * clamp(rush * 1.25, 0.18, 1.0);
	vec3 throat = water_col * 0.44;
	vec3 base = mix(water_col * 0.96, throat, smoothstep(0.48, 0.98, v));
	vec3 foam = mix(water_col, vec3(1.0), 0.86);
	ALBEDO = mix(base, foam, clamp(ribbon * 0.84 + fine * 0.50 + collar * 0.92, 0.0, 0.96));
}
"""

const RIM_WASH_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 water_col : source_color = vec3(0.36, 0.72, 0.91);
uniform float phase = 0.0;
uniform float rush = 0.0;
uniform float inner_cut = 0.55;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || r < inner_cut) {
		discard;
	}
	float a = fract(atan(p.y, p.x) / 6.2831853 + 0.5);
	float band = (r - inner_cut) / max(1.0 - inner_cut, 0.02);
	float jets = step(0.42 - 0.26 * rush, fract(a * 8.0 + band * 1.15 - phase * 0.62));
	float bubbles = step(0.48 - 0.24 * rush, fract(sin(floor(a * 36.0 - phase * 4.0) * 113.1 + floor(band * 6.0) * 59.3) * 43758.5));
	float refill_rings = (1.0 - rush) * step(0.60, sin(r * 24.0 - phase * 3.8)) * 0.65;
	vec3 foam = mix(water_col, vec3(1.0), 0.88);
	float bright = clamp(jets * 0.68 * rush + bubbles * 0.56 * rush + smoothstep(0.68, 0.98, band) * 0.65 + refill_rings, 0.0, 0.96);
	ALBEDO = mix(water_col * 0.95, foam, bright);
}
"""

static var _whirl_shader: Shader
static var _rim_shader: Shader

var lid: Hinge
var seat: Hinge
var handle: PushButton
var water: MeshInstance3D
var whirl: MeshInstance3D      # the whirlpool: a curved vortex funnel of water, seen only while it flushes
var flushes := 0               # how many times it has been flushed: for the room's test
var _rim_wash: MeshInstance3D  # aerated rim-jet foam wash hugging the bowl perimeter during flush & refill
var _whirl_mat: ShaderMaterial
var _rim_mat: ShaderMaterial
var _rest: Transform3D         # the water as the room was built
var _t := -1.0                 # seconds into a flush, or -1 when there isn't one
var _turn := 0.0               # how far the water has swirled round
var _phase := 0.0              # unwrapped swirl phase for the vortex shaders
var _seat_top := 0.0           # how far the seat opens, as the spec says
var _round := 1.0              # the water's narrow way over its long way: swirling, it is drawn round


func setup(prop: Node3D, _main: Node) -> void:
	lid = _hinge(prop, "moving toilet lid")
	seat = _hinge(prop, "moving toilet seat")
	handle = PushButton.on(prop.find_child("moving toilet handle", true, false))
	water = prop.find_child("moving toilet water", true, false) as MeshInstance3D
	_rest = water.transform
	for body in water.find_children("*", "StaticBody3D", false, false):   # a hand goes into water: it isn't solid
		body.queue_free()
	seat.allowed = func(_hand: XRController3D) -> bool: return lid.angle() > UNDER
	# A seat lifted under a lid that is only part way up stops just under it, not through it. Only
	# while a hand holds the seat is this watched (the hand may push the lid up ahead of it).
	_seat_top = seat.high
	seat.taken.connect(func(_hand):
		_under_lid()
		set_physics_process(true))
	_build_whirl()
	lid.allowed = func(_hand: XRController3D) -> bool: return seat.angle() < DOWN or lid.angle() < seat.angle()
	lid.shut.connect(func(): Sounds.play("toilet_clack", lid.part.global_position))
	seat.shut.connect(func(): Sounds.play("toilet_clack", seat.part.global_position, -4.0, 1.15))
	handle.pressed.connect(func(hand): flush(hand))
	set_process(false)
	set_physics_process(false)


# The curved trumpet-funnel vortex & aerated rim-jet collar the water swirls down during a flush.
func _build_whirl() -> void:
	var size := (water.global_transform * water.mesh.get_aabb()).size
	_round = minf(size.x, size.z) / maxf(size.x, size.z)
	var wet: Material = water.get_active_material(0)
	var base_col: Color = (wet as BaseMaterial3D).albedo_color if wet is BaseMaterial3D else Color(0.36, 0.72, 0.91)
	if _whirl_shader == null:
		_whirl_shader = Shader.new()
		_whirl_shader.code = WHIRL_SHADER
	if _rim_shader == null:
		_rim_shader = Shader.new()
		_rim_shader.code = RIM_WASH_SHADER

	whirl = MeshInstance3D.new()
	whirl.name = "toilet whirlpool"
	whirl.set_meta("no_ink", true)
	whirl.mesh = _make_funnel_mesh()
	_whirl_mat = ShaderMaterial.new()
	_whirl_mat.shader = _whirl_shader
	_whirl_mat.set_shader_parameter("water_col", base_col)
	whirl.material_override = _whirl_mat
	whirl.visible = false
	water.get_parent().add_child(whirl)

	_rim_wash = MeshInstance3D.new()
	_rim_wash.name = "toilet rim wash"
	_rim_wash.set_meta("no_ink", true)
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.0, 1.0)
	_rim_wash.mesh = quad
	_rim_mat = ShaderMaterial.new()
	_rim_mat.shader = _rim_shader
	_rim_mat.set_shader_parameter("water_col", base_col)
	_rim_wash.material_override = _rim_mat
	_rim_wash.visible = false
	water.get_parent().add_child(_rim_wash)


static func _make_funnel_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RADIAL := 24
	const RINGS := 8
	for j in RINGS:
		var v0 := float(j) / float(RINGS)
		var v1 := float(j + 1) / float(RINGS)
		var r0 := 0.5 * pow(1.0 - v0, 0.62)
		var r1 := 0.5 * pow(1.0 - v1, 0.62)
		var y0 := 0.5 - v0
		var y1 := 0.5 - v1
		for i in RADIAL:
			var u0 := float(i) / float(RADIAL)
			var u1 := float(i + 1) / float(RADIAL)
			var a0 := u0 * TAU
			var a1 := u1 * TAU
			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	return st.commit()


# The seat goes no higher than just under the lid.
func _under_lid() -> void:
	seat.high = clampf(lid.angle() - GAP, 0.0, _seat_top)


func _physics_process(_dt: float) -> void:
	_under_lid()
	if seat.holder == null:
		set_physics_process(false)


func _hinge(prop: Node3D, part_name: String) -> Hinge:
	return prop.find_child(part_name, true, false).find_children("*", "Hinge", false, false)[0]


# The handle goes down: whoosh. Pressing it again mid-flush does nothing, as with a real cistern.
func flush(hand: XRController3D = null) -> void:
	if _t >= 0.0:
		return
	flushes += 1
	_t = 0.0
	_phase = 0.0
	whirl.visible = true
	if _rim_wash:
		_rim_wash.visible = true
	if hand != null:
		Haptics.thump(hand, 0.55)
	Sounds.play("toilet_flush", water.global_position)
	set_process(true)


func flushing() -> bool:
	return _t >= 0.0


# Only while it flushes: a whirlpool opens in the water and deepens, the water turning faster and faster
# as its middle goes down it; then the bowl fills again, slowing to a stop. The water's top is drawn as
# the round surface at the whirlpool's throat, which is where its mark shows the swirl.
func _process(dt: float) -> void:
	var was := _t
	_t += dt
	var low := 0.0   # 0 full, 1 drained
	var speed := 0.0
	var rush := 0.0
	if _t < SWIRL:
		low = _t / SWIRL
		speed = lerpf(2.5, FASTEST, pow(low, 0.85))
		rush = clampf(1.0 - smoothstep(0.65, 1.0, low) * 0.35, 0.0, 1.0)
	else:
		if was < SWIRL:
			Sounds.play("toilet_refill", water.global_position)
		var back := minf((_t - SWIRL) / REFILL, 1.0)
		low = 1.0 - smoothstep(0.0, 1.0, back)
		speed = FASTEST * 0.55 * (1.0 - back)
		rush = (1.0 - back) * 0.45
	_turn = wrapf(_turn + speed * dt, 0.0, TAU)
	_phase += speed * dt * 0.32
	var dip := SINKS * low                                           # how far down the whirlpool the water's top is
	var deep := dip + (FUNNEL - SINKS) * minf(low / 0.3, 1.0)        # the whirlpool opens quickly, and deepens as it drains
	var wide := 1.0 - dip / deep if deep > 0.0 else 1.0              # the funnel's width that far down, as a share
	var oval := lerpf(1.0, _round, smoothstep(0.0, 0.15, low))       # an oval turning in an oval bowl would go through it: round it first
	var squash := _long_way(oval) * wide
	squash.y = 1.0
	water.transform = Transform3D(_rest.basis * Basis(Vector3.UP, _turn) * Basis.from_scale(squash), _rest.origin + Vector3.DOWN * dip)
	whirl.visible = deep > 0.002
	var top := (water.get_parent() as Node3D).global_transform * _rest
	var size := top * water.mesh.get_aabb()
	whirl.global_transform = Transform3D(Basis.from_scale(Vector3(size.size.x, deep, size.size.z)), size.get_center() + Vector3.DOWN * deep / 2.0)
	if _whirl_mat:
		_whirl_mat.set_shader_parameter("phase", _phase)
		_whirl_mat.set_shader_parameter("rush", rush)
	if _rim_wash and _rim_mat:
		_rim_wash.visible = whirl.visible
		_rim_wash.global_transform = Transform3D(Basis.from_scale(Vector3(size.size.x * 1.02, 1.0, size.size.z * 1.02)), size.get_center() + Vector3.UP * 0.002)
		_rim_mat.set_shader_parameter("phase", _phase)
		_rim_mat.set_shader_parameter("rush", rush)
		_rim_mat.set_shader_parameter("inner_cut", clampf(wide * 0.62, 0.24, 0.78))
	if _t >= SWIRL + REFILL:
		_still()


# The scale that makes the water as wide as its narrow way along its long one (both, when 1).
func _long_way(oval: float) -> Vector3:
	var box := water.mesh.get_aabb().size
	return Vector3(oval if box.x > box.z else 1.0, 0.0, oval if box.z > box.x else 1.0)


func _still() -> void:
	_t = -1.0
	water.transform = _rest
	whirl.visible = false
	if _rim_wash:
		_rim_wash.visible = false
	set_process(false)


# "Tidy the room": the bowl is full and still. The lid and seat close by themselves (every hinge does).
func tidy() -> void:
	_still()
