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
uniform float spin_dir = 1.0;

void fragment() {
	float v = clamp(UV.y, 0.0, 1.0);
	float u = (spin_dir >= 0.0) ? UV.x : (1.0 - UV.x);
	float swirl_a = fract(u * 3.0 + pow(v, 0.80) * 2.15 - phase * 0.46);
	float swirl_b = fract(u * 5.0 + pow(v, 0.90) * 3.10 - phase * 0.74 + 0.37);
	float ribbon = step(0.73 - 0.16 * rush, swirl_a) * (1.0 - smoothstep(0.74, 0.98, v));
	float fine = step(0.82 - 0.11 * rush, swirl_b) * (1.0 - smoothstep(0.56, 0.92, v));
	float jet_cells = fract(sin(floor(u * 28.0 + phase * 3.4) * 91.7 + floor(v * 14.0) * 47.3) * 43758.5453);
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
uniform float spin_dir = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || r < inner_cut) {
		discard;
	}
	float a_raw = fract(atan(p.y, p.x) / 6.2831853 + 0.5);
	float a = (spin_dir >= 0.0) ? a_raw : (1.0 - a_raw);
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
static var _usa_flag_tex: ImageTexture
static var _aus_flag_tex: ImageTexture

var lid: Hinge
var seat: Hinge
var handle: PushButton
var coriolis_switch: PushButton
var spin_dir := 1.0            # +1.0 Northern Hemisphere (USA, default), -1.0 Southern Hemisphere (Australia!)
var southern_hemisphere := false
var water: MeshInstance3D
var whirl: MeshInstance3D      # the whirlpool: a curved vortex funnel of water, seen only while it flushes
var flushes := 0               # how many times it has been flushed: for the room's test
var _coriolis_lever: Node3D
var _coriolis_face_normal := Vector3.FORWARD
var _rim_wash: MeshInstance3D  # aerated rim-jet foam wash hugging the bowl perimeter during flush & refill
var _whirl_mat: ShaderMaterial
var _rim_mat: ShaderMaterial
var _rest: Transform3D         # the water as the room was built
var _t := -1.0                 # seconds into a flush, or -1 when there isn't one
var _turn := 0.0               # how far the water has swirled round
var _phase := 0.0              # unwrapped swirl phase for the vortex shaders
var _seat_top := 0.0           # how far the seat opens, as the spec says
var _round := 1.0              # the water's narrow way over its long way: swirling, it is drawn round


func setup(prop: Node3D, main: Node) -> void:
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
	_setup_coriolis_switch(prop, main)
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
	_turn = wrapf(_turn + speed * spin_dir * dt, 0.0, TAU)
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
		_whirl_mat.set_shader_parameter("spin_dir", spin_dir)
	if _rim_wash and _rim_mat:
		_rim_wash.visible = whirl.visible
		_rim_wash.global_transform = Transform3D(Basis.from_scale(Vector3(size.size.x * 1.02, 1.0, size.size.z * 1.02)), size.get_center() + Vector3.UP * 0.002)
		_rim_mat.set_shader_parameter("phase", _phase)
		_rim_mat.set_shader_parameter("rush", rush)
		_rim_mat.set_shader_parameter("spin_dir", spin_dir)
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


# "Tidy the room": the bowl is full and still, and any Coriolis switch flips back to USA.
func tidy() -> void:
	_still()
	if coriolis_switch != null and southern_hemisphere:
		set_southern_hemisphere(false, null, true)


# S06E16 "Bart vs. Australia": USA (top) / Australia (bottom) Coriolis toggle switch on the upstairs
# kids' bathroom toilet tank. Defaults to USA (+1.0 spin); flipping to Australia reverses water spin (-1.0)!
func _setup_coriolis_switch(prop: Node3D, main: Node) -> void:
	var box_mi := prop.find_child("coriolis switch box", true, false) as MeshInstance3D
	var sw_node := prop.find_child("moving coriolis switch", true, false) as Node3D
	if box_mi == null or sw_node == null or box_mi.mesh == null:
		return
	coriolis_switch = PushButton.on(sw_node)
	if coriolis_switch == null:
		return

	if _usa_flag_tex == null:
		_usa_flag_tex = _make_usa_flag_texture()
	if _aus_flag_tex == null:
		_aus_flag_tex = _make_aus_flag_texture()

	var wb := box_mi.global_transform * box_mi.mesh.get_aabb()
	var sw_wb := (sw_node as MeshInstance3D).global_transform * (sw_node as MeshInstance3D).mesh.get_aabb() if sw_node is MeshInstance3D else wb
	var thin_axis := wb.size.min_axis_index()
	var n := Vector3.ZERO
	n[thin_axis] = 1.0 if sw_wb.get_center()[thin_axis] >= wb.get_center()[thin_axis] else -1.0
	_coriolis_face_normal = n
	var face_center := wb.get_center()
	face_center[thin_axis] = wb.end[thin_axis] if n[thin_axis] > 0.0 else wb.position[thin_axis]

	var right_dir := Vector3.UP.cross(n).normalized()
	var plaque_basis := Basis(right_dir, Vector3.UP, n).orthonormalized()
	var flag_w := clampf((wb.size.x if thin_axis == 2 else wb.size.z) * 0.78, 0.075, 0.115)
	var flag_h := flag_w * 0.56

	# Top USA flag plaque & bottom Australian flag plaque on the steel switch housing:
	for entry in [
		{"name": "coriolis flag usa", "tex": _usa_flag_tex, "dy": 0.074},
		{"name": "coriolis flag aus", "tex": _aus_flag_tex, "dy": -0.074},
	]:
		var fmi := MeshInstance3D.new()
		fmi.name = entry.name
		fmi.set_meta("no_ink", true)
		var qm := QuadMesh.new()
		qm.size = Vector2(flag_w, flag_h)
		fmi.mesh = qm
		var fmat := StandardMaterial3D.new()
		fmat.albedo_texture = entry.tex
		fmat.roughness = 0.85
		fmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		fmi.material_override = fmat
		prop.add_child(fmi)
		fmi.global_transform = Transform3D(plaque_basis, face_center + Vector3(0.0, float(entry.dy), 0.0) + n * 0.0018)

	# Physical pivoting chrome & red-rubber-tipped toggle lever arm centered on the switch collar:
	_coriolis_lever = Node3D.new()
	_coriolis_lever.name = "coriolis lever pivot"
	prop.add_child(_coriolis_lever)
	_coriolis_lever.global_transform = Transform3D(plaque_basis, Vector3(face_center.x, sw_wb.get_center().y, face_center.z) + n * 0.008)

	var shaft_mi := MeshInstance3D.new()
	shaft_mi.name = "coriolis lever shaft"
	var shaft_cyl := CylinderMesh.new()
	shaft_cyl.top_radius = 0.0042
	shaft_cyl.bottom_radius = 0.0052
	shaft_cyl.height = 0.036
	shaft_cyl.radial_segments = 10
	shaft_mi.mesh = shaft_cyl
	var chrome_mat := StandardMaterial3D.new()
	chrome_mat.albedo_color = Color("#DCE4EC")
	chrome_mat.roughness = 0.45
	chrome_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	shaft_mi.material_override = chrome_mat
	shaft_mi.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, 0.018))
	_coriolis_lever.add_child(shaft_mi)

	var tip_mi := MeshInstance3D.new()
	tip_mi.name = "coriolis lever tip"
	var tip_cap := CapsuleMesh.new()
	tip_cap.radius = 0.0072
	tip_cap.height = 0.020
	tip_cap.radial_segments = 10
	tip_cap.rings = 4
	tip_mi.mesh = tip_cap
	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color("#D9382E")
	red_mat.roughness = 0.55
	red_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	tip_mi.material_override = red_mat
	tip_mi.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, 0.038))
	_coriolis_lever.add_child(tip_mi)

	if main != null and "house" in main and main.house != null:
		main.house.outline(shaft_mi)
		main.house.outline(tip_mi)

	coriolis_switch.pressed.connect(func(hand: XRController3D):
		set_southern_hemisphere(not southern_hemisphere, hand, false))
	set_southern_hemisphere(false, null, true)


func set_southern_hemisphere(south: bool, hand: XRController3D = null, silent := false) -> void:
	southern_hemisphere = south
	spin_dir = -1.0 if south else 1.0
	if _whirl_mat != null:
		_whirl_mat.set_shader_parameter("spin_dir", spin_dir)
	if _rim_mat != null:
		_rim_mat.set_shader_parameter("spin_dir", spin_dir)
	if _coriolis_lever != null:
		var tilt := deg_to_rad(36.0 if south else -36.0)
		var base_b := Basis(Vector3.UP.cross(_coriolis_face_normal).normalized(), Vector3.UP, _coriolis_face_normal).orthonormalized()
		_coriolis_lever.global_basis = base_b * Basis(Vector3.RIGHT, tilt)
	if not silent and coriolis_switch != null:
		Sounds.play("knob_chunk", coriolis_switch.part.global_position, -3.0, 0.94 if south else 1.08)
		Haptics.tick(hand, 0.55, 165.0)


static func _make_usa_flag_texture() -> ImageTexture:
	const W := 156
	const H := 88
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var red := Color("#B31942")
	var white := Color("#F9F8F2")
	var blue := Color("#0A3161")
	var ink := Color("#1A1010")
	for y in H:
		var stripe := mini(int(float(y) * 13.0 / float(H)), 12)
		var c := red if (stripe % 2 == 0) else white
		for x in W:
			img.set_pixel(x, y, c)
	var cw := int(W * 0.42)
	var ch := int(float(H) * 7.0 / 13.0)
	for y in range(3, ch):
		for x in range(3, cw):
			img.set_pixel(x, y, blue)
	for r in 5:
		var sy := 7 + int(float(r) * float(ch - 13) / 4.0)
		var cols := 6 if (r % 2 == 0) else 5
		var x_off := 8 if (r % 2 == 0) else 13
		for k: int in cols:
			var sx: int = x_off + int(float(k) * float(cw - 16) / 5.0)
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					if absi(dx) + absi(dy) <= 1 and sx + dx < cw - 2 and sy + dy < ch - 1:
						img.set_pixel(sx + dx, sy + dy, white)
	_draw_flag_border(img, ink)
	return ImageTexture.create_from_image(img)


static func _make_aus_flag_texture() -> ImageTexture:
	const W := 156
	const H := 88
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var navy := Color("#012169")
	var red := Color("#E4002B")
	var white := Color("#F9F8F2")
	var ink := Color("#1A1010")
	img.fill(navy)
	var cw := W / 2
	var ch := H / 2
	for y in range(3, ch):
		for x in range(3, cw):
			var u := float(x - 3) / float(cw - 3)
			var v := float(y - 3) / float(ch - 3)
			var diag := minf(absf(u - v), absf(u - (1.0 - v)))
			if absf(u - 0.5) < 0.085 or absf(v - 0.5) < 0.13:
				img.set_pixel(x, y, red)
			elif absf(u - 0.5) < 0.145 or absf(v - 0.5) < 0.22:
				img.set_pixel(x, y, white)
			elif diag < 0.055:
				img.set_pixel(x, y, red)
			elif diag < 0.115:
				img.set_pixel(x, y, white)
	_stamp_star(img, int(W * 0.25), int(H * 0.73), 7, white)
	_stamp_star(img, int(W * 0.74), int(H * 0.21), 4, white)
	_stamp_star(img, int(W * 0.63), int(H * 0.44), 4, white)
	_stamp_star(img, int(W * 0.84), int(H * 0.39), 4, white)
	_stamp_star(img, int(W * 0.79), int(H * 0.54), 3, white)
	_stamp_star(img, int(W * 0.74), int(H * 0.79), 5, white)
	_draw_flag_border(img, ink)
	return ImageTexture.create_from_image(img)


static func _stamp_star(img: Image, cx: int, cy: int, rad: int, col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for dy: int in range(-rad, rad + 1):
		for dx: int in range(-rad, rad + 1):
			var ax: int = absi(dx)
			var ay: int = absi(dy)
			var keep: bool = (ax <= 1 and ay <= rad) or (ay <= 1 and ax <= rad) or (ax + ay <= rad)
			if keep and cx + dx >= 3 and cx + dx < w - 3 and cy + dy >= 3 and cy + dy < h - 3:
				img.set_pixel(cx + dx, cy + dy, col)


static func _draw_flag_border(img: Image, ink: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			if x < 3 or x >= w - 3 or y < 3 or y >= h - 3:
				img.set_pixel(x, y, ink)
