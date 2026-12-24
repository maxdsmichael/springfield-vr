# Behaviour "love_tester": the machine in the corner at Moe's that knows how hot you are. Squeeze the grip and hold on:
# the lamps climb, flutter and settle on a verdict, a bell or a buzzer goes, and then the machine tells you what it
# thinks. Let go too soon and the lamps drop again. It never says the same twice in a row.
#
# Without your own episodes it works the same, but does not talk. Without power it is dark and the grip only clunks.
#
# Its case is five plain boxes in the room's spec. The PC draws the case again (lib/pc_shapes/love_tester.gd). What
# shines is made here for both. Tweens move the lamps, so nothing runs while nobody plays.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")

# From the bottom up: what is on the plate, and the colour behind it.
const VERDICTS := [["WET SOCK", Color("#4f7df0")], ["SOGGY FRIES", Color("#38b4cc")], ["NICE SWEATER", Color("#78c048")],
		["MAYBE FRIDAY", Color("#f0cc48")], ["WARM TOAST", Color("#f69e30")], ["SWOONWORTHY", Color("#f46c34")],
		["FIRE HAZARD", Color("#f23a35")]]
const COLD := 1                                # up to this row the buzzer goes...
const HOT := 5                                 # ...and from this one on the bell rings three times

# Metres. x to its right, y up from the floor, z out from its back.
const FLOOR := Vector3(0, -0.10, -0.25)        # where that begins, from the foot of the box this behaviour is on
const ROW := Vector3(0, 1.065, 0.321)          # the lowest row of the dial
const PITCH := 0.07                            # from one row to the next
const BULB := -0.185
const PLATE := 0.045
const MARQUEE := Vector3(0, 1.695, 0.318)
const HEART := Vector3(-0.052, 1.683, 0.3265)  # it is the O in the big word
const STRIP := Transform3D(Vector3(1, 0, 0), Vector3(0, 0.643, -0.766), Vector3(0, 0.766, 0.643), Vector3(0, 0.917, 0.522))   # what to do, on a little desk before the grip
const HANDLE := Vector3(0, 0.93, 0.45)
const BEACON := Vector3(0, 1.918, 0.17)
const SPEAKER := Vector3(0, 0.53, 0.50)

const CLIMB := 2.3                             # seconds the lamps rise,
const SETTLED := 4.4                           # and when they have made up their mind
const ROUND := 0.0205                          # the handle's radius,
const FROM := 0.0                              # and from where to where a fist goes round it, up from HANDLE
const TO := 0.116
const SINK := 0.005                            # metres the grip gives under a squeeze
const BLINK := 0.14                            # seconds
const REST := 120.0                            # seconds of quiet once it has said all it knows

const INK := Color("#25101c")
const BRASS := Color("#dda858")
const RED := Color("#b5202f")
const IVORY := Color("#ffdfae")
const NAVY := Color("#1c2350")
const BONE := Color("#eadcc0")

const IDLE := 0.55                             # how bright a row is that waits,
const LIT := 1.2                               # one that is lit,
const DARK := 0.18                             # and all that shines when there is no power

var voice: ShowVoice
var hold := Grip.new()
var rows := MultiMesh.new()
var grip := MeshInstance3D.new()
var level := 0.0                               # how many rows are lit,
var bright := PackedFloat32Array()             # and how bright each of them is
var verdict := -1                              # the row it settled on last
var judged := 0                                # how many verdicts it has given, for tests
var powered := true
var testing := false                           # a hand holds on, and the lamps have not settled
var shine: OmniLight3D                         # on the PC the lamps light up whoever stands there

var _app: Node
var _goal := 0
var _step := 0
var _beats := 0
var _run: Tween
var _heart := MeshInstance3D.new()
var _hum := AudioStreamPlayer3D.new()
var _lit := _paint()                           # the paint of all that shines as long as there is power,
var _red := _paint()                           # and of the lamp on top


# It can be taken out of the other hand: whoever shuts last has it, and the test or the voice goes on (_squeeze).
class Grip extends Holdable:
	func can_take(hand: XRController3D) -> bool:
		return hand != holder


func setup(prop: Node3D, main: Node) -> void:
	_app = main
	global_transform = prop.global_transform * Transform3D(Basis.IDENTITY, FLOOR)
	_shine()
	_plain()
	if Settings.pc_detail:
		load("res://lib/pc_shapes/love_tester.gd").draw(self, prop)
	hold.taken.connect(_squeeze)
	hold.released.connect(_let_go)
	grip.add_child(hold)
	voice = ShowVoice.on(self, "moes/tester", SPEAKER)
	voice.rest = REST
	_hum.stream = Sounds.looping("vending_hum")
	_hum.unit_size = Sounds.REACH
	_hum.volume_db = -14.0
	_hum.position = SPEAKER
	add_child(_hum)
	_blink(false)
	_show(0.0)


func _squeeze(hand: XRController3D) -> void:
	_close_round(hand)
	if grip.position != HANDLE:   # passed from the other hand: it never came up
		return
	voice.stop()
	grip.position = HANDLE + Vector3.DOWN * SINK
	Sounds.play("knob_chunk", grip.global_position, -9.0, 1.2)
	if not powered:
		return
	_halt()
	_goal = range(VERDICTS.size()).filter(func(row: int) -> bool: return row != verdict).pick_random()
	_step = 0
	_beats = 0
	testing = true
	_hum.play()
	_run = create_tween()
	_run.tween_method(_climb, 0.0, SETTLED, SETTLED)
	_run.tween_callback(_settle)


# The hand you see goes round the handle, wherever near it your own has shut.
func _close_round(hand: XRController3D) -> void:
	var seen: Node3D = _app.grabber.anchor_of(hand)
	var fingers := Hands.fingers(hand)
	if seen and fingers:
		seen.global_transform = fingers.fit_handle(grip.global_transform, ROUND, FROM, TO, hand.global_transform)
		fingers.close_round(hold.touches, seen.global_transform)


func _let_go(_hand: XRController3D) -> void:
	grip.position = HANDLE
	Sounds.play("knob_click", grip.global_position, -14.0, 0.9)
	if testing:   # too soon: the lamps drop, and there is no verdict
		_halt()
		_run = create_tween()
		_run.tween_method(_show, level, 0.0, 0.09 * level)


# Up fast, a flutter near the top, then down to where it was going all along.
func _climb(t: float) -> void:
	var down := smoothstep(CLIMB, SETTLED, t)
	_show(lerpf(6.3 * smoothstep(0.0, CLIMB, t), _goal + 1.0, down) + 0.8 * sin(t * 10.0) * smoothstep(0.5, 1.5, t) * (1.0 - down))
	if roundi(level) != _step:
		_step = roundi(level)
		# Each relay a little higher than the one below. It is one recorded relay, and more than 3 semitones up it is a toy.
		Sounds.play("tester_relay", to_global(ROW + Vector3.UP * PITCH * _step), 0.0, 0.84 + 0.05 * _step)
		Haptics.tick(hold.holder, 0.14)
	var beat := t * (1.4 + 0.3 * t)   # a heart that beats faster and faster
	_heart.scale = Vector3.ONE * (1.0 + 0.16 * exp(-5.0 * fmod(beat, 1.0)))
	if int(beat) > _beats:
		_beats = int(beat)
		Haptics.thump(hold.holder, lerpf(0.25, 0.6, t / SETTLED))


func _settle() -> void:
	_halt()
	verdict = _goal
	judged += 1
	for row in VERDICTS.size():
		_glow(row, 1.0 if row == verdict else 0.1)
	var cold := verdict <= COLD
	var rings := 3 if verdict >= HOT else 1
	_run = create_tween()
	for i in rings:
		_run.tween_callback(Sounds.play.bind("laundry_done" if cold else "tester_bell", to_global(BEACON), -23.0 if cold else -15.0, 0.8 if cold else 1.0))   # so both are equally loud
		_run.tween_callback(_blink.bind(true))
		_run.tween_interval(BLINK * (8.0 if cold else 1.0))   # as long as the buzzer
		_run.tween_callback(_blink.bind(false))
		_run.tween_interval(BLINK)
	if shine:
		_run.tween_property(shine, "light_energy", 0.0, 3.0)
		_run.tween_callback(shine.hide)
	Haptics.thud(hold.holder, 0.5)
	voice.say(1.3 + 2.0 * BLINK * (rings - 1))


# Whatever it was doing, it stops where it is.
func _halt() -> void:
	testing = false
	if _run:
		_run.kill()
	_hum.stop()
	_heart.scale = Vector3.ONE
	_blink(false)


func _show(rows_lit: float) -> void:
	level = rows_lit
	for row in VERDICTS.size():
		_glow(row, clampf(level - row, 0.0, 1.0))
	if shine:
		shine.visible = level > 0.0
		shine.light_energy = 0.09 * level
		shine.light_color = VERDICTS[clampi(ceili(level), 1, VERDICTS.size()) - 1][1]


func _glow(row: int, share: float) -> void:
	var now := lerpf(IDLE, LIT, share) if powered else DARK
	if not is_equal_approx(bright[row], now):
		bright[row] = now
		rows.set_instance_color(row, VERDICTS[row][1] * now)


func _blink(on: bool) -> void:
	_red.albedo_color = Color.WHITE * (1.5 if on else 0.55 if powered else DARK)


# The town's power (town/main.gd). Alone, without the town, the house's.
func district_changed(on: bool) -> void:
	powered = on
	voice.powered = on
	_halt()
	verdict = -1
	_lit.albedo_color = Color.WHITE * (1.1 if on else DARK)
	_show(0.0)


func supply_changed(on: bool) -> void:
	if not get_meta("room").has_meta("district_on"):
		district_changed(on)


func tidy() -> void:
	_halt()
	verdict = -1
	_show(0.0)
	voice.tidy()


# ---- What shines, for both -------------------------------------------------------------------------------------------

func _shine() -> void:
	var st := _begin()
	_swell(st, Transform3D(Basis.IDENTITY, MARQUEE), plate(Vector2(0.470, 0.225), 0.022), [Vector3(1, 0, 0.8), Vector3(0.985, 0.005, 0.94), Vector3(0.9, 0.008, 1)], IVORY)
	_words(st, Transform3D(Basis.IDENTITY, MARQUEE + Vector3(0, 0.078, 0.009)), "TEST YOUR", Vector2(0.4, 0.034), INK)
	for letter: Array in [["L", -0.150], ["V", 0.052], ["E", 0.150]]:
		_words(st, Transform3D(Basis.IDENTITY, Vector3(letter[1], HEART.y, MARQUEE.z + 0.009)), letter[0], Vector2(0.2, 0.108), RED)
	_swell(st, STRIP, plate(Vector2(0.360, 0.040), 0.005), [Vector3(1, 0.0006, 0.9), Vector3(0.97, 0.0016, 1)], IVORY)
	_words(st, STRIP.translated_local(Vector3.BACK * 0.0022), "SQUEEZE AND HOLD", Vector2(0.33, 0.026), RED)
	for row in VERDICTS.size():
		_words(st, Transform3D(Basis.IDENTITY, ROW + Vector3(PLATE, PITCH * row, 0.0072)), VERDICTS[row][0], Vector2(0.31, 0.026), INK)
	_part(MeshInstance3D.new(), "love tester words", st, _lit)
	_lit.albedo_color = Color.WHITE * 1.1

	st = _begin()
	_swell(st, Transform3D.IDENTITY, heart(0.106), [Vector3(1, 0, 0.6), Vector3(0.94, 0.005, 0.95), Vector3(0.76, 0.010, 1.1), Vector3(0.4, 0.013, 1.25)], RED)
	_part(_heart, "love tester heart", st, _lit).position = HEART

	st = _begin()
	var dome := SphereMesh.new()
	dome.radius = 0.052
	dome.height = 0.060
	dome.is_hemisphere = true
	dome.radial_segments = 24
	dome.rings = 8
	_solid(st, dome, Transform3D.IDENTITY, Color("#ff4438"))
	_part(MeshInstance3D.new(), "love tester lamp", st, _red).position = BEACON

	# Seven plates with a bulb beside each, in one draw.
	st = _begin()
	_swell(st, Transform3D(Basis.IDENTITY, Vector3(PLATE, 0, 0)), plate(Vector2(0.345, 0.054), 0.008), [Vector3(1, 0, 0.55), Vector3(0.988, 0.005, 0.92), Vector3(0.95, 0.006, 1)])
	_swell(st, Transform3D(Basis.IDENTITY, Vector3(BULB, 0, 0)), plate(Vector2.ONE * 0.042, 0.021), [Vector3(1, 0, 0.6), Vector3(0.93, 0.009, 0.85), Vector3(0.72, 0.016, 1), Vector3(0.4, 0.020, 1.2)])
	rows.transform_format = MultiMesh.TRANSFORM_3D
	rows.use_colors = true
	rows.mesh = st.commit()
	rows.instance_count = VERDICTS.size()
	bright.resize(VERDICTS.size())
	for row in VERDICTS.size():
		rows.set_instance_transform(row, Transform3D(Basis.IDENTITY, ROW + Vector3.UP * PITCH * row))
	var dial := MultiMeshInstance3D.new()
	dial.name = "love tester rows"
	dial.multimesh = rows
	dial.material_override = _paint()
	dial.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dial.set_meta("no_ink", true)
	add_child(dial)


# ---- The fittings on the plain case ----------------------------------------------------------------------------------

func _plain() -> void:
	var st := _begin()
	_solid(st, _box(0.372, 0.052, 0.042), STRIP.translated_local(Vector3.FORWARD * 0.021), BRASS)
	_solid(st, _box(0.500, 0.545, 0.012), _at(0, 1.275, 0.313), BRASS)
	_solid(st, _box(0.480, 0.525, 0.012), _at(0, 1.275, 0.315), NAVY)
	_solid(st, _box(0.500, 0.255, 0.012), _at(0, MARQUEE.y, 0.312), BRASS)
	_solid(st, _tube(0.062, 0.020), _at(0, 1.909, BEACON.z), BRASS)
	_solid(st, _tube(0.034, 0.012), _at(0, 0.906, HANDLE.z), BRASS)
	_solid(st, _tube(0.022, 0.030), _at(0, 0.925, HANDLE.z), BRASS)
	_swell(st, Transform3D(Basis.IDENTITY, SPEAKER), heart(0.30), [Vector3(1, 0.001, 0.8), Vector3(0.96, 0.010, 1)], BRASS)
	_swell(st, Transform3D(Basis.IDENTITY, SPEAKER), heart(0.262), [Vector3(1, 0.0105, 1)], INK)
	_part(MeshInstance3D.new(), "love tester fittings", st, _paint())
	st = _begin()
	_solid(st, _tube(0.0185, 0.130), _at(0, 0.055, 0), BONE)
	_solid(st, _tube(0.0205, 0.018), _at(0, 0.128, 0), BRASS)
	_part(grip, "love tester grip", st, _paint()).position = HANDLE


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = Vector3(x, y, z)
	return box


static func _tube(radius: float, height: float) -> CylinderMesh:
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = height
	tube.radial_segments = 20
	tube.rings = 0
	return tube


# ---- Shapes with their light painted in ------------------------------------------------------------------------------

static func _paint() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	return paint


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _part(part: MeshInstance3D, title: String, st: SurfaceTool, paint: Material) -> MeshInstance3D:
	part.name = title
	part.mesh = st.commit()
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.set_meta("no_ink", true)
	add_child(part)
	return part


# Light from above, as on the pool table (lib/pool/furniture.gd).
static func _solid(st: SurfaceTool, shape: PrimitiveMesh, at: Transform3D, tint: Color) -> void:
	var data := shape.get_mesh_arrays()
	for k: int in data[Mesh.ARRAY_INDEX]:
		var n: Vector3 = at.basis * data[Mesh.ARRAY_NORMAL][k]
		st.set_color(tint.darkened(clampf(0.16 - n.y * 0.16 - n.z * 0.05, 0, 0.34)))
		st.add_vertex(at * data[Mesh.ARRAY_VERTEX][k])


# An outline that swells towards you. Each layer is (its size, how far out, how bright), and the last one is shut.
static func _swell(st: SurfaceTool, at: Transform3D, outline: PackedVector2Array, layers: Array[Vector3], tint := Color.WHITE) -> void:
	for k in layers.size():
		var low := layers[k]
		var high := layers[k + 1] if k + 1 < layers.size() else Vector3(0, low.y, low.z)
		for i in outline.size():
			var a := outline[i]
			var b := outline[(i + 1) % outline.size()]
			for corner: Array in [[a, low], [b, high], [b, low], [a, low], [a, high], [b, high]]:
				var layer: Vector3 = corner[1]
				st.set_color(Color(tint.r * layer.z, tint.g * layer.z, tint.b * layer.z))
				st.add_vertex(at * Vector3(corner[0].x * layer.x, corner[0].y * layer.x, layer.y))


# A line of print, as big as fits.
static func _words(st: SurfaceTool, at: Transform3D, words: String, room: Vector2, tint: Color) -> void:
	var text := TextMesh.new()
	text.font = ThemeDB.fallback_font
	text.font_size = 64
	text.curve_step = 1.5
	text.depth = 0
	text.text = words
	var bounds := text.get_aabb()
	var size := minf(room.x / bounds.size.x, room.y / bounds.size.y)
	st.set_color(tint)
	for p in text.get_faces():
		st.add_vertex(at * ((p - bounds.get_center()) * size))


# A rectangle with round corners, or a disc if they meet. Counterclockwise.
static func plate(size: Vector2, radius: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in 24:
		var out := Vector2.from_angle(TAU * (i + 0.5) / 24.0)
		line.push_back((size * 0.5 - Vector2.ONE * radius) * out.sign() + out * radius)
	return line


# Counterclockwise from the notch. The notch and the tip are there twice, which keeps them sharp in a drawing.
static func heart(wide: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	for side: float in [0.0, PI]:
		for i in 25:
			var a := side + PI * i / 24.0
			line.push_back(Vector2(-16.0 * pow(sin(a), 3), 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a) + 2.5) * wide / 32.0)
	return line
