extends Node3D
## Static dressing inside the existing plant. Local north runs along -Z.
const Batch = preload("res://town/exteriors/batch.gd")
const INK := Color("#222137")
const IRON := Color("#393a56")
const STEEL := Color("#647e99")
const SILVER := Color("#a4c0c9")
const GOLD := Color("#ffba38")
const COPPER := Color("#d76c42")
const TEAL := Color("#42878c")
const IVORY := Color("#fff2ce")

var _structure := Batch.new()
var _vista := Batch.new()
var _sky := StandardMaterial3D.new()


func setup(app: Node, lots: Array) -> void:
	for lot: Dictionary in lots:
		if lot.id != "plant":
			continue
		var rect: Rect2 = lot.rect
		position = Vector3(rect.position.x, lot.floor, rect.end.y)
		_steelwork()
		_gallery()
		_mains()
		_corridor()
		_windows()
		_structure.bake(self, "Trusses and gallery", app.shells.paint, 62)
		_sky.vertex_color_use_as_albedo = true
		_sky.vertex_color_is_srgb = true
		_sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_vista.bake(self, "River valley beyond the glass", _sky, 62)
		app.house.daylight_changed.connect(_daylight)
		_daylight(app.house.solar_hour)
		_structure = null
		_vista = null
		break


func _daylight(hour: float) -> void:
	var day := smoothstep(5.8, 7.4, hour) * (1.0 - smoothstep(17.3, 19.4, hour))
	_sky.albedo_color = Color("#354069").lerp(Color("#fffaf1"), day)


func _bar(a: Vector3, b: Vector3, width: float, depth: float, color: Color) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.95 else Vector3.RIGHT).normalized()
	var save := _structure.frame
	_structure.frame = save * Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2)
	_structure.box(Vector3.ZERO, Vector3(width, a.distance_to(b), depth), color)
	_structure.frame = save


func _steelwork() -> void:
	# Clear the light hangers and both ceiling trays. A shallower bridge over
	# the central run leaves the suspended guide signs visible from either end.
	for z: float in [-1.44, -6.04, -12.83, -19.94, -23.17, -28.57]:
		_structure.box(Vector3(16, 5.681, z), Vector3(31.98, 0.157, 0.28), IRON)
		_structure.box(Vector3(16, 5.586, z), Vector3(31.98, 0.045, 0.356), STEEL)
		for side: int in [-1, 1]:
			var center := 16.0 + side * 8.61
			_structure.box(Vector3(center, 4.921, z), Vector3(14.78, 0.144, 0.226), IRON)
			_structure.box(Vector3(center, 4.841, z), Vector3(14.78, 0.041, 0.295), STEEL)
			for i in 14:
				var x := center - 7.39 + i * 1.055
				var a := Vector3(x, 4.964 if i % 2 == 0 else 5.59, z)
				var b := Vector3(x + 1.055, 5.59 if i % 2 == 0 else 4.964, z)
				_bar(a, b, 0.095, 0.103, STEEL)
			for i in 8:
				var x := center - 7.39 + i * 2.11
				_structure.box(Vector3(x, 4.977, z), Vector3(0.265, 0.224, 0.245), IRON)
				for face: int in [-1, 1]:
					_structure.panel(x, 4.953, z + face * 0.13, 0.06, 0.063, SILVER)
			var brace := 16.0 + side * 1.25
			_bar(Vector3(brace, 4.96, z), Vector3(16, 5.623, z), 0.104, 0.163, IRON)


func _gallery() -> void:
	var edge := 30.32
	_structure.box(Vector3(31.146, 3.241, -19.69), Vector3(1.692, 0.164, 13.3), IRON)
	_structure.box(Vector3(31.146, 3.328, -19.69), Vector3(1.695, 0.046, 13.32), STEEL)
	for i in 10:
		var z := -13.09 - i * 1.466
		_structure.box(Vector3(edge, 3.848, z), Vector3(0.066, 1.092, 0.066), GOLD)
		_structure.box(Vector3(edge, 3.36, z), Vector3(0.131, 0.201, 0.163), IRON)
		if i % 2 == 0:
			_bar(Vector3(31.93, 2.494, z), Vector3(30.432, 3.175, z), 0.117, 0.13, STEEL)
			_structure.box(Vector3(31.928, 2.766, z), Vector3(0.127, 0.782, 0.279), IRON)
	for y: float in [3.53, 3.96, 4.373]:
		_structure.box(Vector3(edge, y, -19.69), Vector3(0.074, 0.063, 13.32), GOLD)
		for z: float in [-13.09, -26.284]:
			_structure.box(Vector3(31.143, y, z), Vector3(1.67, 0.068, 0.068), GOLD)
	# Looking east, the positive horizontal axis on the wall points south.
	_structure.frame = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(31.988, 0, -19.68))
	for x: float in [-4.52, 4.52]:
		_structure.box(Vector3(x, 4.38, 0.036), Vector3(1.57, 2.05, 0.072), IRON)
		_structure.panel(x, 4.36, 0.077, 1.374, 1.998, TEAL)
		_structure.panel(x, 4.93, 0.086, 0.845, 0.56, INK)
		_structure.panel(x, 4.93, 0.096, 0.728, 0.448, SILVER)
		_structure.box(Vector3(x + 0.475, 4.298, 0.134), Vector3(0.23, 0.076, 0.079), GOLD)
	_structure.panel(0, 4.521, 0.052, 5.296, 1.17, IRON)
	_structure.lettering("EAST GALLERY", Vector3(0, 4.775, 0.075), 4.43, 0.49, IVORY)
	_vent(-2.32, 1.574, 2.26, 0.924)
	_vent(0.416, 1.574, 2.26, 0.924)
	_structure.frame = Transform3D.IDENTITY


func _vent(x: float, y: float, w: float, h: float) -> void:
	_structure.box(Vector3(x, y, 0.038), Vector3(w, h, 0.076), STEEL)
	_structure.panel(x, y, 0.081, w - 0.133, h - 0.134, INK)
	for i in 6:
		_structure.box(Vector3(x, y + (i - 2.5) * (h - 0.154) / 6, 0.109),
				Vector3(w - 0.159, 0.066, 0.074), SILVER)


func _pipe(a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var axis := (b - a).normalized()
	var first := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.95 else Vector3.UP).normalized()
	var p := first * radius
	for i in 12:
		var q := first.rotated(axis, TAU * (i + 1) / 12) * radius
		_structure.face(a + p, a + q, b + q, color, b + p)
		_structure.face(a, a + q, a + p, color)
		_structure.face(b, b + p, b + q, color)
		p = q


func _mains() -> void:
	for i in 3:
		var x := 9.826 + i * 0.531
		var color: Color = [COPPER, TEAL, SILVER][i]
		var radius := 0.171 - i * 0.024
		var y := 4.138 + i * 0.158
		_pipe(Vector3(x, y, -0.04), Vector3(x, y, -22.582), radius, color)
		for j in 8:
			var p := Vector3(x, y, -0.67 - 3.079 * j)
			_pipe(p, p + Vector3.FORWARD * 0.174, radius + 0.049, IRON)
			_pipe(p - Vector3.BACK * 0.069, p + Vector3.FORWARD * 0.104, radius + 0.059, GOLD)
		for z: float in [-0.198, -22.458]:
			var p := Vector3(x, y, z)
			_pipe(p, Vector3(x, 5.78, z), radius, color)
			_pipe(Vector3(x, 5.58, z), Vector3(x, 5.786, z), radius + 0.073, STEEL)
	for z: float in [-6.04, -12.83, -19.94]:
		_structure.box(Vector3(10.285, 3.895, z), Vector3(2.057, 0.124, 0.173), IRON)
		for x: float in [9.344, 11.223]:
			_structure.box(Vector3(x, 4.36, z), Vector3(0.083, 0.952, 0.093), STEEL)
	# Dress the rectangular feed headers already present in the spec.
	for z: float in [-9.0, -16.5]:
		for x: float in [0.818, 1.974, 2.81]:
			_pipe(Vector3(x, 3.4, z), Vector3(x + 0.142, 3.4, z), 0.242, IRON)
		_pipe(Vector3(4.5, 4.813, z), Vector3(4.5, 5.089, z), 0.215, COPPER)
		_pipe(Vector3(4.5, 5.566, z), Vector3(4.5, 5.79, z), 0.34, IRON)



func _corridor() -> void:
	# Stay just inside the yellow paint. Shallow, dark expansion seams only.
	var seam := Color("#593e42")
	for i in 3:
		_structure.box(Vector3(14.291 + i * 1.709, 0.002, -14.226),
				Vector3(0.026, 0.003, 26.524), seam)
	for i in 17:
		var z := -1.718 - 1.562 * i
		_structure.box(Vector3(16, 0.0027, z), Vector3(6.819, 0.003, 0.032), seam)
		for side: int in [-1, 1]:
			var x := 16 + side * 3.22
			_structure.box(Vector3(x, 0.003, z - 0.089), Vector3(0.077, 0.003, 0.078), STEEL)
	for side: int in [-1, 1]:
		var axis := Vector3.RIGHT * side
		var center := Vector3(16 + side * 5.992, 0, -6.815)
		_structure.box(center + Vector3.UP * 1.573, Vector3(0.195, 2.849, 0.03), IRON)
		for i in 7:
			_structure.panel(center.x, 0.352 + i * 0.372, center.z + 0.026, 0.185, 0.175, GOLD)
		_structure.frame = Transform3D(Basis(Vector3.UP, -side * PI / 2),
				Vector3(16, 0, -5.86) + axis * 5.887)
		_structure.box(Vector3(0, 1.573, 0.035), Vector3(1.462, 0.976, 0.072), IRON)
		_structure.panel(0, 1.573, 0.08, 1.354, 0.871, TEAL if side > 0 else COPPER)
		_structure.lettering("EAST" if side > 0 else "WEST", Vector3(0, 1.76, 0.092), 1.139, 0.269, IVORY)
		_structure.lettering("GALLERY" if side > 0 else "TANK HALL",
				Vector3(0, 1.392, 0.092), 1.163, 0.162, IVORY)
		_structure.frame = Transform3D.IDENTITY
	# A continuous datum on the far wall makes the tall blue surfaces legible.
	for y: float in [0.24, 1.055]:
		_structure.panel(16.49, y, -29.984, 11.354, 0.105, STEEL)
	_structure.panel(16.49, 1.743, -29.969, 4.853, 0.882, IRON)
	_structure.panel(16.49, 1.743, -29.959, 4.746, 0.781, TEAL)
	_structure.lettering("NORTH HALL", Vector3(16.49, 1.743, -29.946), 3.988, 0.489, IVORY)
	_vent_wall()
	_grid_wall()


func _vent_wall() -> void:
	_structure.frame = Transform3D(Basis.IDENTITY, Vector3(28.841, 0, -29.99))
	for y: float in [2.143, 3.494]:
		_vent(0, y, 4.562, 1.13)
	_structure.frame = Transform3D.IDENTITY


func _grid_wall() -> void:
	# A blue service grid behind the 7G bay, with twin intake vents to its
	# west. The chunky bars part around the hung sector sign, never across it.
	_structure.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0, -29.99))
	for y: float in [1.45, 3.15]:
		_vent(2.0, y, 1.9, 1.0)
	for i in 7:
		var x := 3.55 + i * 1.22
		if x > 6.5 and x < 10.5:
			_grid_bar(x, 0.25, 2.55)
			_grid_bar(x, 3.85, 5.3)
		else:
			_grid_bar(x, 0.25, 5.3)
	for y: float in [1.35, 4.0, 4.95]:
		_structure.box(Vector3(7.21, y, 0.018), Vector3(7.5, 0.07, 0.036), STEEL)
	_structure.frame = Transform3D.IDENTITY


func _grid_bar(x: float, a: float, b: float) -> void:
	_structure.box(Vector3(x, (a + b) / 2, 0.024), Vector3(0.075, b - a, 0.048), STEEL)


func _windows() -> void:
	# The frames are real geometry. Beyond them, silhouettes occupy a shallow
	# recess, so a glance from the side still sees the mullions in front.
	_window(Transform3D(Basis.IDENTITY, Vector3(16.486, 2.578, -29.996)), 10.906, 2.782, 7)
	_window(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0.006, 3.824, -13.208)), 15.854, 1.637, 10)
	_structure.frame = Transform3D.IDENTITY


func _window(frame: Transform3D, w: float, h: float, panes: int) -> void:
	_structure.frame = frame
	_vista.frame = frame
	_vista.panel(0, h / 2, 0.008, w, h, Color("#95ceed"))
	_vista.panel(0, h * 0.183, 0.018, w, h * 0.366, Color("#c4dfeb"))
	var dx := w / 16
	for i in 16:
		var x := -w / 2 + dx * i
		var ridge := Vector3(x + dx * 0.451, h * (0.405 + 0.155 * sin(i * 7.326)), 0.026)
		var a := Vector3(x, 0, 0.026)
		_vista.face(a, a + Vector3.RIGHT * dx, ridge, Color("#7c81a0"))
		var height := h * (0.142 + 0.049 * sin(i * 4.148))
		_vista.panel(x + dx / 2, height / 2, 0.036, dx, height, Color("#4c657b"))
		for j in 3:
			_vista.panel(x + dx * (0.25 + j * 0.25), height * 0.616, 0.041,
					dx * 0.117, height * 0.217, Color("#d8bf84"))
	for i in 3:
		var x := w * (0.204 + 0.071 * i)
		var height := h * (0.479 + 0.088 * i)
		_vista.panel(x, height / 2, 0.052, 0.122, height, IRON)
		for j in 3:
			_vista.panel(x, height - 0.102 - j * 0.227, 0.061, 0.127, 0.106, COPPER)
	_tower(-w * 0.314, h * 0.758)
	_tower(-w * 0.104, h * 0.922)
	_structure.box(Vector3(0, 0, 0.139), Vector3(w + 0.216, 0.134, 0.275), STEEL)
	_structure.box(Vector3(0, h, 0.098), Vector3(w + 0.176, 0.133, 0.192), IRON)
	_structure.box(Vector3(0, h * 0.464, 0.138), Vector3(w, 0.053, 0.067), IRON)
	for i in panes + 1:
		var x := (float(i) / panes - 0.5) * w
		_structure.box(Vector3(x, h / 2, 0.126), Vector3(0.106, h, 0.104), IRON)
		_structure.box(Vector3(x, h / 2, 0.182), Vector3(0.046, h, 0.032), STEEL)
		for y: float in [0.159, h - 0.161]:
			_structure.box(Vector3(x, y, 0.201), Vector3(0.067, 0.067, 0.033), SILVER)
		if i < panes and i % 3 != 1:
			var p := Vector3(x + 0.116, h * 0.563, 0.089)
			var q := p + Vector3(w / panes * 0.424, h * 0.312, 0)
			var offset := Vector3(0.092, 0, 0)
			_vista.face(p, p + offset, q + offset, Color("#cfebee"), q)


func _tower(x: float, height: float) -> void:
	var profile := [Vector2(0.322, 0), Vector2(0.25, 0.236), Vector2(0.199, 0.534),
			Vector2(0.188, 0.739), Vector2(0.202, 0.9), Vector2(0.224, 1)]
	for i in profile.size() - 1:
		var a: Vector2 = profile[i] * height
		var b: Vector2 = profile[i + 1] * height
		for j in 3:
			var start := [-1.0, -0.311, 0.675, 1.0]
			var color: Color = [Color("#81889f"), Color("#b1b4c1"), Color("#e4dccd")][j]
			_vista.face(Vector3(x + a.x * start[j], a.y, 0.067),
					Vector3(x + a.x * start[j + 1], a.y, 0.067),
					Vector3(x + b.x * start[j + 1], b.y, 0.067), color,
					Vector3(x + b.x * start[j], b.y, 0.067))
	_vista.panel(x, height * 0.984, 0.077, height * 0.459, height * 0.03, IRON)
