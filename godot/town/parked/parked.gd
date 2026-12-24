extends Node3D
## Unoccupied scenery. Local +Z is the grille. Dimensions include the bumpers.
const Batch = preload("res://town/exteriors/batch.gd")
const Layers = preload("res://lib/layers.gd")
const RUBBER := Color("#211f2e", .8)   # alpha names the finish (shaders/finish.gdshader)
const INK := Color("#332739")
const CHROME := Color("#c8d7db")
const STEEL := Color("#566076")
const SKY := Color("#6998b5")
const GLINT := Color("#b3deeb")
const LAMP := Color("#fff0bb")
const AMBER := Color("#f99a32")
const BRAKE := Color("#ba233d")
const SEDAN := 0
const WAGON := 1
const VAN := 2

var _shell: Batch
var _detail: Batch
var _body: StaticBody3D
var _color: Color
var _type: int
var _belt: float


func setup(app: Node, _roads: Dictionary, lots: Array) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/finish.gdshader")
	app.landscape.painted.append(paint)
	for lot: Dictionary in lots:
		if lot.id not in ["kwik", "plant", "row-10", "row-12"]:
			continue
		_body = StaticBody3D.new()
		_body.name = str(lot.id) + " parked cars"
		_body.position = lot.entry
		# Block the player and sedan without offering the roof as a jump destination.
		_body.collision_layer = Layers.FURNITURE | Layers.HAND_WORLD
		_body.collision_mask = 0
		add_child(_body)
		_shell = Batch.new()
		_detail = Batch.new()
		match lot.id:
			"kwik":
				# The tiled forecourt sits just above the painted parking slab.
				_car(Vector3(4.98, 0.0137, 4.32), 0, SEDAN, Color("#cc2a38"))
			"plant":
				_car(Vector3(-13.415, 0.008, 4.42), PI, WAGON, Color("#277e83"))
				_car(Vector3(-8.395, 0.008, 4.46), 0, VAN, Color("#f6aa36"))
			"row-10":
				# Parallel bay on the shop's east half, away from the west drain.
				_pad(4.52, 2.27, 5.36, 2.61, true)
				_car(Vector3(4.52, 0.009, 2.27), PI / 2, WAGON, Color("#6481b9"))
			"row-12":
				# Short resident court behind the north-facing apartments. Leave
				# the centre stall vacant and the service lane beyond it clear.
				var rear: float = lot.rect.size.y + 3.835
				_pad(-1.25, rear, 8.34, 5.65, false)
				_car(Vector3(-4.03, 0.009, rear), PI, SEDAN, Color("#bc869e"))
				_car(Vector3(1.53, 0.009, rear), 0, VAN, Color("#e4dec8"))
		_shell.bake(_body, "Coachwork", paint, 194)
		_detail.bake(_body, "Brightwork", paint, 96)
	_shell = null
	_detail = null
	_body = null


func _pad(x: float, z: float, width: float, depth: float, parallel: bool) -> void:
	_shell.box(Vector3(x, 0.004, z), Vector3(width, 0.01, depth), Color("#696a80", .8))
	var spaces := 1 if parallel else 3
	for i in spaces + 1:
		var at := Vector3(x + (width - 0.22) * (float(i) / spaces - 0.5), 0.011, z)
		_shell.box(at, Vector3(0.071, 0.004, depth - 0.19), LAMP)
		for side: int in [-1, 1]:
			_shell.box(at + Vector3(0, 0.001, side * (depth / 2 - 0.125)),
					Vector3(0.21, 0.005, 0.07), LAMP)


func _car(at: Vector3, yaw: float, model: int, tint: Color) -> void:
	_type = model
	_color = tint
	_belt = 1.052 if model == VAN else 0.923
	_shell.frame = Transform3D(Basis(Vector3.UP, yaw), at)
	_detail.frame = _shell.frame
	# Actual solid sides follow the wheel wells. The belly stops inboard of the tires.
	_shell.box(Vector3(0, 0.453, 0), Vector3(1.245, 0.496, 3.88), RUBBER)
	for s: int in [-1, 1]:
		_flank(s)
		for axle: float in [-1.297, 1.297]:
			_wheel(s, axle)
	# Close the underside behind the arches and cap the full-width wheel wells.
	for s: int in [-1, 1]:
		var edge := Vector3(0.614 * s, 0.691, 0)
		_shell.box(edge, Vector3(0.025, 0.185, 3.906), RUBBER)
		_shell.box(Vector3(0, 0.31, 1.942 * s), Vector3(1.65, 0.092, 0.055), RUBBER)
	_ends()
	_cabin()
	_shadow(Vector3.ZERO, 0.817, 2.052, Color("#464457", .8), 0.002)
	_solid(Vector3(0, (_belt + 0.21) / 2, 0), Vector3(1.661, _belt - 0.21, 4.092))


func _solid(center: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.transform = _shell.frame.translated_local(center)
	_body.add_child(collider)


func _shadow(at: Vector3, width: float, depth: float, color: Color, height: float) -> void:
	var hub := at + Vector3.UP * height
	var scale := Vector3(width, 0, depth)
	var a := Vector3.BACK * scale
	for i in 16:
		var b := Vector3.BACK.rotated(Vector3.UP, (i + 1) * TAU / 16) * scale
		_shell.face(hub, hub + a, hub + b, color)
		a = b


func _flank(s: int) -> void:
	var profile: Array[Vector2] = [Vector2(-1.96, 0.306)]
	for wheel: float in [-1.297, 1.297]:
		profile.append(Vector2(wheel - 0.39, 0.242))
		for j in 11:
			var angle := j * PI / 10
			profile.append(Vector2(wheel - cos(angle) * 0.375, 0.328 + sin(angle) * 0.375))
		profile.append(Vector2(wheel + 0.39, 0.242))
	profile.append(Vector2(1.96, 0.306))
	for j in profile.size() - 1:
		var ia := j if s > 0 else profile.size() - 1 - j
		var ib := ia + s
		var u := profile[ia]
		var v := profile[ib]
		var a := Vector3(s * 0.833, u.y, u.x)
		var b := Vector3(s * 0.833, v.y, v.x)
		var lift := Vector3.UP * 0.035
		var inner := Vector3.LEFT * s * 0.218
		_shell.face(a, b, b + inner, RUBBER, a + inner)
		_shell.face(a + lift, b + lift, b, _color.darkened(0.43), a)
		_shell.face(a + lift, Vector3(a.x, 0.774, a.z), Vector3(b.x, 0.774, b.z),
				_color, b + lift)
	var rear := Vector3(s * 0.833, 0.774, -s * 1.96)
	var nose := Vector3(s * 0.833, 0.774, s * 1.96)
	var up := Vector3(-s * 0.053, _belt - 0.774, 0)
	_shell.face(rear, rear + up, nose + up, _color.lightened(0.12), nose)
	_detail.box(Vector3(s * 0.837, 0.407, 0), Vector3(0.018, 0.067, 1.807), INK)
	_detail.box(Vector3(s * 0.849, 0.429, 0), Vector3(0.009, 0.019, 1.791), CHROME)
	_detail.box(Vector3(s * 0.836, 0.737, 0), Vector3(0.014, 0.027, 3.914), _color.darkened(0.41))
	for z: float in [-0.837, 0.081, 0.92]:
		_detail.box(Vector3(s * 0.836, 0.527, z), Vector3(0.014, 0.487, 0.013), INK)
		if z < 0.9:
			_detail.box(Vector3(s * 0.844, 0.654, z + 0.149), Vector3(0.041, 0.037, 0.158), CHROME)
	_detail.box(Vector3(s * 0.826, _belt + 0.084, 0.769), Vector3(0.17, 0.041, 0.058), INK)
	_detail.box(Vector3(s * 0.895, _belt + 0.134, 0.769), Vector3(0.148, 0.113, 0.104), _color)
	_detail.box(Vector3(s * 0.895, _belt + 0.134, 0.714), Vector3(0.124, 0.089, 0.011), GLINT)



func _ends() -> void:
	var saved := _shell.frame
	for front: bool in [true, false]:
		_shell.frame = saved * Transform3D(Basis(Vector3.UP, 0.0 if front else PI), Vector3.ZERO)
		_detail.frame = _shell.frame
		_shell.panel(0, 0.54, 1.96, 1.666, 0.468, _color)
		_shell.face(Vector3(-0.833, 0.774, 1.96), Vector3(0.833, 0.774, 1.96),
				Vector3(0.78, _belt, 1.96), _color, Vector3(-0.78, _belt, 1.96))
		_shell.box(Vector3(0, 0.387, 1.987), Vector3(1.711, 0.159, 0.148), RUBBER)
		_detail.box(Vector3(0, 0.422, 2.059), Vector3(1.675, 0.044, 0.02), CHROME)
		_detail.box(Vector3(0, 0.367, 2.078), Vector3(0.383, 0.139, 0.034), LAMP)
		for i in 6:
			_detail.panel((i - 2.5) * 0.047, 0.372, 2.098, 0.023, 0.071 - i % 3 * 0.012, INK)
		if front:
			_shell.box(Vector3(0, 0.637, 1.974), Vector3(0.877, 0.227, 0.058), INK)
			for i in 4:
				_detail.box(Vector3(0, 0.559 + i * 0.049, 2.008), Vector3(0.836, 0.017, 0.014), STEEL)
			_detail.box(Vector3(0, 0.636, 2.024), Vector3(0.077, 0.109, 0.031), CHROME)
		else:
			_detail.box(Vector3(0, 0.691, 1.978), Vector3(0.237, 0.045, 0.043), CHROME)
			_detail.box(Vector3(0.532, 0.242, 1.924), Vector3(0.108, 0.086, 0.298), STEEL)
			_detail.panel(0.532, 0.242, 2.076, 0.083, 0.057, INK)
		for side: int in [-1, 1]:
			_shell.box(Vector3(side * 0.624, 0.629, 1.978), Vector3(0.354, 0.214, 0.05), INK)
			_shell.panel(side * 0.601, 0.632, 2.009, 0.257, 0.166, LAMP if front else BRAKE)
			_detail.panel(side * 0.757, 0.632, 2.009, 0.049, 0.166, AMBER)
			_detail.panel(side * 0.605, 0.677, 2.013, 0.221, 0.031,
					Color.WHITE if front else Color("#fc8d76"))
			_detail.box(Vector3(side * 0.735, 0.33, 1.964), Vector3(0.088, 0.214, 0.216), RUBBER)
	_shell.frame = saved
	_detail.frame = saved


func _cabin() -> void:
	var van := _type == VAN
	var short_tail := _type == SEDAN
	var rear := -1.359 if short_tail else -1.928
	var front := 1.564 if van else 1.056
	var top_back := -0.776 if short_tail else -1.731
	var top_front := 1.074 if van else 0.526
	var y: float = [1.427, 1.546, 1.947][_type]
	var inset := 0.701 if van else 0.647
	var a := Vector3(-0.78, _belt, rear)
	var b := Vector3(0.78, _belt, rear)
	var c := Vector3(0.78, _belt, front)
	var d := Vector3(-0.78, _belt, front)
	var p := Vector3(-inset, y, top_back)
	var q := Vector3(inset, y, top_back)
	var r := Vector3(inset, y, top_front)
	var t := Vector3(-inset, y, top_front)
	# Convex hull follows the sloped windscreen and rear hatch for hand contact.
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([a, b, c, d, p, q, r, t])
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = _shell.frame
	_body.add_child(collider)
	var edge := Vector3(-0.78, _belt, -1.96)
	_shell.face(edge, a, b, _color, Vector3(0.78, _belt, -1.96))
	_shell.face(d, Vector3(-0.78, _belt, 1.96), Vector3(0.78, _belt, 1.96), _color, c)
	_pane(d, c, r, t, false)
	_pane(b, a, p, q, false)
	_pane(a, d, t, p, true)
	_pane(c, b, q, r, true)
	var length := top_front - top_back
	var middle := (top_front + top_back) * 0.5
	var roof := LAMP if _type == WAGON else _color.lightened(0.109)
	_shell.box(Vector3(0, y + 0.038, middle), Vector3(inset * 2 + 0.063, 0.089, length + 0.079), roof)
	if _type == WAGON:
		for side: int in [-1, 1]:
			for z: float in [-1.37, 0.193]:
				_detail.box(Vector3(side * 0.552, y + 0.127, z), Vector3(0.054, 0.111, 0.083), RUBBER)
			_detail.box(Vector3(side * 0.552, y + 0.181, middle), Vector3(0.048, 0.047, 1.952), CHROME)


# Order each plane from lower left around to upper left as seen from outside.
func _pane(a: Vector3, b: Vector3, c: Vector3, d: Vector3, flank: bool) -> void:
	var normal := (b - a).cross(d - a).normalized()
	_shell.face(a, b, c, INK, d)
	var divisions := 1 if not flank else (2 if _type == SEDAN else 3)
	for i in divisions:
		var lo := (i + 0.044) / divisions
		var hi := (i + 0.956) / divisions
		var left := a.lerp(b, lo)
		var right := a.lerp(b, hi)
		var upper_left := d.lerp(c, lo)
		var upper_right := d.lerp(c, hi)
		var offset := normal * 0.009
		var p := left.lerp(upper_left, 0.073) + offset
		var q := right.lerp(upper_right, 0.073) + offset
		var r := right.lerp(upper_right, 0.923) + offset
		var t := left.lerp(upper_left, 0.923) + offset
		var panel := _type == VAN and flank and (left.z + right.z) * 0.5 < 0.39
		if panel:
			_shell.face(p, q, r, _color, t)
			_detail.face(p.lerp(t, 0.15) + offset, q.lerp(r, 0.15) + offset,
					q.lerp(r, 0.224) + offset, LAMP, p.lerp(t, 0.224) + offset)
			continue
		_shell.face(p, q, r, SKY, t)
		_detail.face(p + offset, q + offset, q.lerp(r, 0.21) + offset,
				STEEL, p.lerp(t, 0.21) + offset)
		var start := p.lerp(t, 0.26)
		var end := q.lerp(r, 0.26)
		var line := t.lerp(r, 0.46)
		_detail.face(start.lerp(end, 0.136) + offset, start.lerp(end, 0.259) + offset,
				t.lerp(r, 0.611) + offset, GLINT, line + offset)



func _wheel(side: int, z: float) -> void:
	var at := Vector3(0, 0.328, z)
	var axis := Vector3.RIGHT * side
	_shadow(Vector3(side * 0.753, 0, z), 0.186, 0.254, RUBBER, 0.004)
	var lower := Vector3.DOWN
	# Radii and offsets follow the inside bead, tread, shoulder and polished rim.
	var profile: Array[Vector2] = [
		Vector2(0.286, 0.644), Vector2(0.328, 0.674), Vector2(0.328, 0.818),
		Vector2(0.302, 0.862), Vector2(0.239, 0.868), Vector2(0.209, 0.86),
		Vector2(0.189, 0.876), Vector2(0.151, 0.88), Vector2(0.131, 0.867),
		Vector2(0.079, 0.876), Vector2(0.069, 0.908)]
	var colors := [RUBBER, RUBBER, INK, RUBBER, INK, STEEL, CHROME, STEEL, RUBBER, CHROME]
	for i in 16:
		var next := Vector3.DOWN.rotated(axis, TAU * (i + 1) / 16)
		var outer := at + axis * 0.908
		_shell.face(outer, outer + lower * 0.069, outer + next * 0.069, STEEL)
		var inside := at + axis * 0.644
		_shell.face(inside, inside + next * 0.286, inside + lower * 0.286, RUBBER)
		for j in profile.size() - 1:
			var start := profile[j]
			var finish := profile[j + 1]
			var a := at + axis * start.y
			var b := at + axis * finish.y
			var tint: Color = CHROME if j == 8 and i % 2 == 0 else colors[j]
			_shell.face(a + lower * start.x, a + next * start.x,
					b + next * finish.x, tint, b + lower * finish.x)
		lower = next
	_solid(at + axis * 0.758, Vector3(0.224, 0.646, 0.598))
