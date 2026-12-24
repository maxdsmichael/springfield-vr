# Behaviour "toilet": lift the lid and the seat, press the handle and it flushes. The water in the bowl
# swirls round and sinks away with a rush, then the bowl fills again with a hiss. Written for every
# toilet in the house: the half bath has the first, and the two bathrooms upstairs use it too.
#
# The prop needs these parts, in its room spec (rooms/half-bath/spec.json has one; its sheet explains it):
#   "moving toilet lid"     a "hinge" along the back of the bowl: the lid
#   "moving toilet seat"    a "hinge" along the back of the bowl, just under the lid's: the seat (a "ring")
#   "moving toilet handle"  a "button" pushed down, with a long "travel": the flush lever on the tank
#   "moving toilet water"   a flat "round" at the full waterline inside the bowl
# The lid and seat swing by themselves, as every hinge does. This only adds what a toilet does besides:
# the seat lies under the lid, the lid comes down only onto a lowered seat, they clack shut, and the flush.
#
# With the player's own episodes, a flush in the house takes the cold water from somebody in the shower of
# another bathroom. Flushed again soon he shouts something worse, four times; then the shower is empty for
# some minutes. The shouts are clips/bathroom/shower (docs/audio-and-clips.md). From the shower itself, two
# walls and a floor away, nothing would be left of them, so they come dull out of this room's wall or
# ceiling where it is nearest to that shower, as if through the pipes.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
# The bathrooms of the house itself, and the one each is heard in. The same toilets stand in town, too.
const SHOWERS := {"half-bath": "bathroom", "parents-bathroom": "bathroom", "bathroom": "parents-bathroom"}
const SCALDED := 5.7   # seconds after the handle: the tank has drawn the cold water. Its hiss drowns him, so he is heard when that ends
const AGAIN := 22.0    # seconds within which another flush makes it worse
const EMPTY := 240.0   # seconds before anybody is in the shower again
const BEHIND := -1.5   # decibels: how loud he is through that wall
const DULL := 1200.0   # Hz: above this he is dull, like the far side of a shut door

const SWIRL := 2.2     # seconds the water swirls and sinks away
const REFILL := 3.5    # seconds the bowl takes to fill again
const SINKS := 0.038   # the outside waterline follows the taper of the porcelain
const FUNNEL := 0.038  # additional depth at the centre, above the bottom of the bowl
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
	// UV runs from the lip to the centre. Break up the foam with the same
	// moving waves as the water so it travels instead of flickering in place.
	float inward = UV.y;
	float a = UV.x * 6.2831853 + inward * 3.8 - phase;
	float wave = sin(3.0 * a + 0.24 * sin(5.0 * a + phase));
	float arcs = smoothstep(0.63, 0.77, wave) * smoothstep(0.15, 0.5, sin(2.0 * a - inward * 15.0));
	float rim = 1.0 - smoothstep(0.05, 0.16, inward + 0.036 * sin(9.0 * a));
	float foam = max(arcs, rim) * (1.0 - smoothstep(0.64, 0.9, inward));
	vec3 pool = water_col * (1.0 - rush * 0.58 * smoothstep(0.42, 0.96, inward));
	ALBEDO = mix(pool, vec3(0.91, 0.98, 1.0), foam * rush);
#ifdef SEE_THROUGH
	// Leave the obstruction visible through standing water. Keep the
	// clean glints at the waterline and the foam on the moving crest.
	float line = 1.0 - smoothstep(0.025, 0.07, inward);
	float dash = smoothstep(0.91, 0.96, cos(3.0 * a + inward * 4.0))
			* smoothstep(0.35, 0.43, inward) * (1.0 - smoothstep(0.43, 0.51, inward));
	ALBEDO = mix(ALBEDO, vec3(0.92, 0.99, 1.0), max(line, dash) * 0.68);
	ALPHA = mix(0.55, 0.95, max(rush, max(line, dash)));
#endif
}
"""

static var _whirl_shader: Shader
static var _clear_shader: Shader
static var _usa_flag_tex: ImageTexture
static var _aus_flag_tex: ImageTexture
static var _shouted_at := -INF   # when the last flush that he answered was, in any of the bathrooms

var lid: Hinge
var seat: Hinge
var handle: PushButton
var coriolis_switch: FlipSwitch
var spin_dir := 1.0            # +1.0 Northern Hemisphere (USA, default), -1.0 Southern Hemisphere (Australia!)
var southern_hemisphere := false
var water: MeshInstance3D
var whirl: MeshInstance3D      # the whirlpool: a curved vortex funnel of water, seen only while it flushes
var flushes := 0               # how many times it has been flushed: for the room's test
var plumbing: Node             # on PC the water levels come from the cistern and bowl
var bather: ShowVoice          # in the shower of another bathroom, or null in town
var _pipes := Vector3.INF      # where he is heard, in this room; INF if that shower isn't there
var _whirl_mat: ShaderMaterial
var _pool: AABB       # full water surface in the bowl's parent frame
var _t := -1.0                 # seconds into a flush, or -1 when there isn't one
var _phase := 0.0              # unwrapped swirl phase for the vortex shaders
var _seat_top := 0.0           # how far the seat opens, as the spec says


func setup(prop: Node3D, main: Node) -> void:
	lid = _hinge(prop, "moving toilet lid")
	seat = _hinge(prop, "moving toilet seat")
	handle = PushButton.on(prop.find_child("moving toilet handle", true, false))
	water = prop.find_child("moving toilet water", true, false) as MeshInstance3D
	_pool = water.transform * water.mesh.get_aabb()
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
	var room := String(get_meta("room").name) if has_meta("room") else ""
	if SHOWERS.has(room):
		bather = ShowVoice.shared(main.house, "bathroom/shower")
		bather.player.max_db = BEHIND
		bather.player.attenuation_filter_cutoff_hz = DULL
		bather.player.attenuation_filter_db = -8.0 / (1.0 - db_to_linear(BEHIND))   # Godot dulls by the share that is lost
		main.house.finished_loading.connect(func() -> void:
			var other: Node = main.house.get_node_or_null(SHOWERS[room])
			var shower: Node3D = other.find_child("shower head", true, false) if other else null
			if shower and main.house.view.rooms.has(room):
				var here: AABB = main.house.view.rooms[room].grow(-0.1)
				_pipes = shower.global_position.clamp(here.position, here.end), CONNECT_ONE_SHOT)
	set_process(false)
	set_physics_process(false)


# One continuous oval surface from edge to drain. Only the foam rotates.
func _build_whirl() -> void:
	if _whirl_shader == null:
		_whirl_shader = Shader.new()
		_whirl_shader.code = WHIRL_SHADER
	_whirl_mat = ShaderMaterial.new()
	_whirl_mat.shader = _whirl_shader
	var wet := water.get_active_material(0) as BaseMaterial3D
	if wet:
		_whirl_mat.set_shader_parameter("water_col", wet.albedo_color)
	whirl = MeshInstance3D.new()
	whirl.name = "toilet whirlpool"
	whirl.set_meta("no_ink", true)
	if wet:
		# Either surface may be hidden when the mirror first sees this room.
		water.set_meta("reflection_colour", wet.albedo_color)
		whirl.set_meta("reflection_colour", wet.albedo_color)
	whirl.mesh = _make_funnel_mesh()
	whirl.material_override = _whirl_mat
	whirl.visible = false
	water.get_parent().add_child(whirl)
	_shape_pool(0.0, 0.0)


func show_submerged_items() -> void:
	# Installed with the PC cistern, before House warms hidden materials.
	if _clear_shader == null:
		_clear_shader = Shader.new()
		_clear_shader.code = "#define SEE_THROUGH\n" + WHIRL_SHADER
	_whirl_mat.shader = _clear_shader
	whirl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _make_funnel_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RADIAL := 40
	const RINGS := 12
	for j in RINGS:
		var v0 := float(j) / float(RINGS)
		var v1 := float(j + 1) / float(RINGS)
		var r0 := 0.5 * pow(1.0 - v0, 0.62)
		var r1 := 0.5 * pow(1.0 - v1, 0.62)
		var y0 := -v0 * v0
		var y1 := -v1 * v1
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
	if plumbing and not plumbing.begin(hand):
		return
	flushes += 1
	_t = 0.0
	_phase = 0.0
	# The handle may be pressed after this frame's process pass. Never show
	# the unit mesh at the room origin, even for the first draw.
	_shape_pool(0.0, 0.0)
	water.visible = false
	whirl.visible = true
	if hand != null:
		Haptics.thump(hand, 0.55)
	Sounds.play("toilet_flush", water.global_position)
	set_process(plumbing == null)
	if _pipes.is_finite():
		_scald()


# He starts with the first shout, or with the second if the first was all you heard last time.
func _scald() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var since := now - _shouted_at
	if since > AGAIN and since < EMPTY:
		return
	var next := bather.number + 1 if since <= AGAIN else (2 if bather.number == 1 else 1)
	bather.player.global_position = _pipes
	if bather.say(SCALDED, next):
		_shouted_at = now


func flushing() -> bool:
	return _t >= 0.0


func _process(dt: float) -> void:
	var was := _t
	_t += dt
	if was < SWIRL and _t >= SWIRL:
		Sounds.play("toilet_refill", water.global_position)
	if _t >= SWIRL + REFILL:
		_still()
		return
	var drain := smoothstep(0.0, SWIRL, _t)
	var refill := smoothstep(SWIRL, SWIRL + REFILL, _t)
	var low := drain - refill
	var rush := smoothstep(0.0, 0.32, _t) * (1.0 - smoothstep(SWIRL - 0.18, SWIRL + 0.85, _t))
	var speed := lerpf(2.5, FASTEST, drain) * (1.0 - refill)
	_phase += speed * spin_dir * dt * 0.46
	_shape_pool(low, rush)


func _shape_pool(low: float, rush: float, rise := 0.0) -> void:
	var lip := _pool.get_center()
	lip.y = _pool.end.y - SINKS * low + rise
	# The bowl narrows by about a fifth over the waterline's travel.
	var width := 1.0 - 0.20 * low + rise * 2.5
	var depth := maxf(0.0001, FUNNEL * rush * low)
	var size := Vector3(_pool.size.x * width, depth, _pool.size.z * width)
	whirl.transform = Transform3D(Basis.from_scale(size), lip)
	_whirl_mat.set_shader_parameter("phase", _phase)
	_whirl_mat.set_shader_parameter("rush", rush)


func _still() -> void:
	_t = -1.0
	water.visible = true
	whirl.visible = false
	set_process(false)


# "Tidy the room": the bowl is full and still, and any Coriolis switch flips back to USA.
func tidy() -> void:
	if plumbing:
		plumbing.tidy()
	_still()
	if bather:
		bather.tidy()
		_shouted_at = -INF
	if coriolis_switch != null:
		set_southern_hemisphere(false, null, true)


# S06E16 "Bart vs. Australia": USA (top) / Australia (bottom) Coriolis toggle switch on the upstairs
# kids' bathroom toilet tank. Defaults to USA (+1.0 spin); flipping to Australia reverses water spin (-1.0)!
func _setup_coriolis_switch(prop: Node3D, main: Node) -> void:
	var box_mi := prop.find_child("coriolis switch box", true, false) as MeshInstance3D
	var collar := prop.find_child("coriolis switch collar", true, false) as MeshInstance3D
	if box_mi == null or collar == null:
		return

	if _usa_flag_tex == null:
		_usa_flag_tex = _make_usa_flag_texture()
	if _aus_flag_tex == null:
		_aus_flag_tex = _make_aus_flag_texture()

	var wb := box_mi.global_transform * box_mi.mesh.get_aabb()
	var centre := collar.global_transform * collar.mesh.get_aabb().get_center()
	var thin_axis := wb.size.min_axis_index()
	var n := Vector3.ZERO
	n[thin_axis] = 1.0 if centre[thin_axis] >= wb.get_center()[thin_axis] else -1.0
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
		if Settings.pc_detail:
			load("res://lib/pc_shapes/waterworks.gd").badge(fmi, entry.name.ends_with("usa"))

	# The collar stays bolted to the tank. Only the shaft and red tip rotate.
	var pivot := Node3D.new()
	pivot.name = "coriolis lever pivot"
	pivot.set_meta("extras", {"tag": "moves"})   # the mirror follows both pieces
	prop.add_child(pivot)
	pivot.global_transform = Transform3D(plaque_basis, centre)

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
	pivot.add_child(shaft_mi)

	var tip_mi := MeshInstance3D.new()
	tip_mi.name = "moving coriolis switch"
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
	pivot.add_child(tip_mi)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/waterworks.gd").toggle(collar, shaft_mi, tip_mi)

	if main != null and "house" in main and main.house != null:
		main.house.outline(shaft_mi)
		main.house.outline(tip_mi)

	coriolis_switch = FlipSwitch.new()
	coriolis_switch.build(pivot, tip_mi, deg_to_rad(36.0), main.grabber)
	coriolis_switch.flipped.connect(set_southern_hemisphere)


func set_southern_hemisphere(south: bool, hand: XRController3D = null, silent := false) -> void:
	southern_hemisphere = south
	spin_dir = -1.0 if south else 1.0
	if coriolis_switch != null and (silent or coriolis_switch.down != south):
		coriolis_switch.set_down(south)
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
