extends Node3D
## What hangs over the portico of Town Hall at New Year: a cheap red paper banner on two ropes, the old
## enamel sign it hides, and a blue bucket above it. The show runs without any of it.
##
## The paper is one mesh with one flat solid of its own, so a falling ember can land on it.

signal tipped    # the water is on the paper

const Batch := preload("res://town/exteriors/batch.gd")
const Civic := preload("res://town/opening/civic.gd")
const MIDDLE := Vector3(-55, 9.35, 55.97)
const SIZE := Vector2(9.6, 1.10)
const LEAN := atan2(.28, 1.06)       # its foot hangs further out than its top
const PAPER := Color("cf2f2b")
const WHITE := Color("fff6e4")
const RUST := Color("7d3a20")
const BLUE := Color("2f74c9")
const BUCKET := Vector3(-57.55, 11.62, 56.08)    # the pin it turns on
const DEEP := 10.6                   # metres from there to the steps
const WETS := .75                    # seconds until its water is on the paper
const HOLDS := 9.0                   # litres in it

var paper: MeshInstance3D
var _sheet: StaticBody3D             # the solid of the paper
var _pail := Node3D.new()
var _water := MeshInstance3D.new()
var _pour: Tween
var _full := true


func setup(town: Node) -> void:
	position = MIDDLE
	var sheet := Node3D.new()
	sheet.rotation.x = -LEAN
	add_child(sheet)
	paper = _solid(sheet, "Paper banner", _paper(), town.shells.paint.duplicate(), 0.0, "paper")
	paper.set_meta(&"hangs", true)    # it leans out from the wall, and still burns to nothing (lib/sheets.gd)
	_sheet = sheet.get_child(-1)
	_solid(sheet, "Enamel sign", _enamel(), town.shells.paint, -.044, "metal")
	_ropes(town.shells.paint)
	_bucket(town.shells.paint)


# A sheet with the solid that things land on.
func _solid(parent: Node3D, label: String, b: Batch, paint: Material, z: float, stuff: String) -> MeshInstance3D:
	b.bake(parent, label, paint, 0, false)
	var drawn: MeshInstance3D = parent.get_child(-1)
	drawn.set_meta("extras", {"kind": "part", "material": stuff})
	var body := StaticBody3D.new()
	body.name = label + " solid"
	body.collision_layer = Layers.WORLD | Layers.HAND_WORLD | Layers.FUEL
	body.collision_mask = 0
	body.set_meta("prop", drawn)
	var box := BoxShape3D.new()
	box.size = Vector3(SIZE.x, SIZE.y, .012)
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position.z = z
	body.add_child(collider)
	parent.add_child(body)
	return drawn


# Cheap paper never hangs flat.
static func _wave(x: float, y: float) -> float:
	return .022 * sin(x * 1.9 + .6) + .012 * sin(x * 3.7 + y * 2.0)


func _paper() -> Batch:
	const ACROSS := 40
	const DOWN := 4
	var b := Batch.new()
	for i in ACROSS:
		for j in DOWN:
			var p: Array[Vector3] = []
			for corner: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var x := SIZE.x * (float(corner.x) / ACROSS - .5)
				var y := SIZE.y * (float(corner.y) / DOWN - .5)
				# The top edge sags between the ropes.
				y -= .07 * (1.0 - pow(2.0 * x / SIZE.x, 2.0)) * float(corner.y) / DOWN
				p.append(Vector3(x, y, _wave(x, y)))
			# Darker where it turns away, so that its folds show by night.
			var tint := PAPER.darkened(clampf(.07 + 4.5 * (p[1].z - p[0].z), 0.0, .17))
			b.face(p[0], p[1], p[2], tint, p[3])
			b.face(p[1], p[0], p[3], PAPER.darkened(.25), p[2])
	# White letters cut out by hand and stuck on a few millimetres in front, none of them quite straight.
	# Each is there twice, a little apart, which makes it bold enough to read across the square.
	const TALL := .64
	const APART := .15
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var x := -4.32
	for letter in "HAPPY NEW YEAR":
		if letter == " ":
			x += .36
			continue
		var text := TextMesh.new()
		text.font = ThemeDB.fallback_font
		text.font_size = 64
		text.curve_step = 1.5
		text.depth = 0
		text.text = letter
		var box := text.get_aabb()
		var size := TALL / box.size.y
		var turn := rng.randf_range(-.055, .055)
		var middle := Vector2(x + box.size.x * size * .5, rng.randf_range(-.03, .03) - .03)
		var cut := text.get_faces()
		for copy: float in [-.02, .02]:
			for k in range(0, cut.size(), 3):
				var p: Array[Vector3] = []
				for corner in 3:
					var flat := (cut[k + corner] - box.get_center()) * size
					var at := Vector2(flat.x + copy, flat.y).rotated(turn) + middle
					p.append(Vector3(at.x, at.y, _wave(at.x, at.y) + .008))
				b.face(p[0], p[2], p[1], WHITE)
		x += box.size.x * size + APART
	return b


func _enamel() -> Batch:
	var b := Batch.new()
	var w := SIZE.x - .5
	var h := SIZE.y - .16
	var low := -h * .5 - .03
	b.frame.origin.z = -.040
	b.box(Vector3(0, -.03, -.008), Vector3(w, h, .012), Color("9fb2ad"))
	b.panel(0, -.03, .000, w - .02, h - .02, Civic.BLUE)
	b.panel(0, -.03, .002, w - .12, h - .12, Color("f3efdf"))
	b.lettering("FIRE PREVENTION WEEK", Vector3(0, -.03, .004), w - .6, h - .40, Color("b3322a"))
	# Forty years of weather: chips to the bare iron, and rust that ran from each.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1986
	for i in 26:
		var on_edge := i % 3 != 0
		var at := Vector2(rng.randf_range(-.48, .48) * w, rng.randf_range(-.5, .5) * h - .03)
		if on_edge:
			at.y = (.5 if i % 2 else -.42) * h - .03
		var size := rng.randf_range(.03, .10)
		var points := PackedVector2Array()
		for k in 7:
			var p := at + Vector2.from_angle(k * TAU / 7) * size * rng.randf_range(.5, 1.1)
			points.append(Vector2(p.x, clampf(p.y, low, low + h)))    # the sign ends there
		var ran := maxf(at.y - size * 2.6, low)
		b.panel(at.x, (at.y + ran) * .5, .0045, size * .7, at.y - ran, Color("c79a68"))
		for k in 7:
			b.face(Vector3(at.x, at.y, .0055), Vector3(points[k].x, points[k].y, .0055),
					Vector3(points[(k + 1) % 7].x, points[(k + 1) % 7].y, .0055), RUST.darkened(.35 * float(k % 2)))
	for x: float in [-.5, .5]:
		for y: float in [-.42, .42]:
			b.box(Vector3(x * (w - .12), y * h - .03, .008), Vector3(.05, .05, .01), RUST)
	return b


# From the corners up to two iron hooks in the architrave.
func _ropes(paint: Material) -> void:
	var b := Batch.new()
	for side: int in [-1, 1]:
		var from := Vector3(side * (SIZE.x * .5 - .10), .50, -.13)
		var to := Vector3(side * (SIZE.x * .5 + .06), .84, -.27)
		var along := to - from
		b.frame = Transform3D(Basis(Quaternion(Vector3.UP, along.normalized())), (from + to) * .5)
		b.box(Vector3.ZERO, Vector3(.035, along.length() + .05, .035), Color("c9a86a"))
		b.box(Vector3(0, -along.length() * .5, .02), Vector3(.09, .07, .06), Color("b08f52"))
		b.frame = Transform3D(Basis.IDENTITY, to)
		b.box(Vector3(0, 0, .02), Vector3(.10, .10, .09), Civic.EDGE)
	b.bake(self, "Ropes", paint, 0, false)


# It hangs between two irons beside the clock, and tips to the side, where the whole town can see it go.
func _bucket(paint: Material) -> void:
	var b := Batch.new()
	b.box(Vector3(0, .30, -.03), Vector3(.09, .07, .60), Civic.EDGE)    # the arm out of the wall
	for z: float in [-.30, .29]:
		b.box(Vector3(0, .14, z), Vector3(.05, .34, .03), Civic.EDGE)
	b.bake(self, "Bucket arm", paint, 0, false)
	(get_child(-1) as Node3D).position = BUCKET - MIDDLE
	b = Batch.new()
	const SIDES := 14
	for i in SIDES:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / SIDES)
		var c := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / SIDES)
		var low := Vector3.DOWN * .38
		var top := Vector3.UP * .12
		b.face(a * .19 + low, c * .19 + low, c * .25 + top, BLUE.darkened(.08 * (i % 2)), a * .25 + top)
		b.face(c * .18 + low, a * .18 + low, a * .235 + top, BLUE.darkened(.45), c * .235 + top)
		b.face(low, c * .19 + low, a * .19 + low, BLUE.darkened(.3))
		for ring: float in [-.02, .12]:    # a white band and a white rim, or it is lost in the night
			var r := .238 if ring < 0.0 else .258
			b.face(a * r + Vector3.UP * (ring - .05), c * r + Vector3.UP * (ring - .05), c * (r + .008) + Vector3.UP * ring,
					Color.WHITE, a * (r + .008) + Vector3.UP * ring)
		b.face(Vector3.UP * .06, a * .235 + Vector3.UP * .06, c * .235 + Vector3.UP * .06, Color("9fd6f2"))
	b.bake(_pail, "Blue bucket", paint, 0, false)
	_pail.position = BUCKET - MIDDLE
	add_child(_pail)
	# One sheet of water, a metre long and torn at both ends. `_pouring` stretches it and lets it fall.
	b = Batch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var u := 0.0
	var top := Vector3(-.06, -.12, 0)
	var foot := Vector3(-.32, -.80, 0)
	while u < 1.0:
		u = minf(u + rng.randf_range(.02, .09), 1.0)
		var next_top := Vector3(u * .24 - .06, rng.randf_range(-.24, 0.0), 0)
		var next_foot := Vector3(u - .32, rng.randf_range(-1.0, -.66), 0)
		b.face(foot, next_foot, next_top, Color("5fa8e0").lerp(Color("e6f7ff"), rng.randf()), top)
		top = next_top
		foot = next_foot
	for i in 16:    # and drops that went their own way
		var at := Vector3(rng.randf_range(-.40, .76), rng.randf_range(-1.0, -.2), .02)
		var wide := Vector3.RIGHT * rng.randf_range(.006, .02)
		b.face(at - wide, at + Vector3.DOWN * .04, at + wide, Color("e6f7ff"), at + Vector3.UP * .03)
	var wet := StandardMaterial3D.new()
	wet.vertex_color_use_as_albedo = true
	wet.vertex_color_is_srgb = true
	wet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.cull_mode = BaseMaterial3D.CULL_DISABLED
	wet.albedo_color = Color(1, 1, 1, .75)
	_water.name = "Falling water"
	_water.mesh = b.mesh_with(wet)
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.set_meta(&"no_ink", true)
	_water.position = _pail.position + Vector3(.08, 0, .13)
	add_child(_water)
	_water.hide()


# A new banner and a full bucket.
func rest() -> void:
	if _sheet:
		Fire.blaze.mend(_sheet)
	if _pour:
		_pour.kill()
	_full = true
	_pail.rotation = Vector3.ZERO
	_water.hide()


# Whether the next show needs a new one, or a full bucket.
func spent() -> bool:
	return not _full or Fire.blaze.marked(_sheet)


# Once for each show. It is a plain bucket and needs no power and no clock.
func tip() -> bool:
	if not _full:
		return false
	_full = false
	_pour = create_tween().set_parallel()
	_pour.tween_method(_pouring, 0.0, 2.2, 2.2)
	_pour.tween_callback(_soak).set_delay(WETS)
	return true


# It has stood out there in all weathers, so what is in it is rain. The paper drinks what it can hold, and the
# rest runs down the steps.
func _soak() -> void:
	WaterDrain.caught_rain_litres += HOLDS
	var left := HOLDS
	for i in 9:
		var at := _sheet.to_global(Vector3((i - 4) * SIZE.x / 9.0, 0, .01))
		left -= Fire.wet(at, _sheet.global_basis.z, SIZE.x / 10.0, left / (9 - i), _sheet)    # to its corners
	WaterDrain.record_drain(WaterDrain.storm_at(global_position), left, Water.COLOUR, &"storm_runoff")
	tipped.emit()


func _pouring(t: float) -> void:
	_pail.rotation.z = -1.95 * smoothstep(0.0, .22, t) + .14 * exp(-3.0 * t) * sin(16.0 * t)
	# The front of the water leaves first, and the last of it half a second later.
	var low := 4.9 * pow(maxf(t - .12, 0.0), 2.0)
	var high := 4.9 * pow(maxf(t - .62, 0.0), 2.0)
	_water.visible = t > .12 and high < DEEP
	_water.position.y = _pail.position.y - .18 - high
	_water.scale = Vector3(1.0 + minf(t, 1.0), maxf(minf(low, DEEP) - high, .02), 1.0)
