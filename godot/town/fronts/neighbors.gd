extends RefCounted
## The fronts of the two neighbours you can visit. All dimensions are metres from the middle of the
## front door, on the face of the wall. Door, porch, roof and trim come from the shared grammar.
const Batch = preload("res://town/exteriors/batch.gd")
const Grammar = preload("res://town/exteriors/grammar.gd")
const INK := Color("#392635")
const PEARL := Color("#fff1cd")
const HONEY := Color("#ffc76a")
const SALMON := Color("#d99783")
const STUCCO := Color("#e6b4cb")
const GRAPE := Color("#78517d")
const TERRA := Color("#c85d3d")
const BRASS := Color("#d89840")

var _wall: Batch
var _trim: Batch
var _lights: Node
var _bay_glass: StaticBody3D
var _base: Transform3D
var _holes: Array[Rect2] = []
var _paint: Color
var _tiles: Color
var _line: Color

enum View { ROOM, BAY, UPSTAIRS, CURTAIN }


func build(shell: RefCounted, detail: RefCounted, lights: Node, w: float, h: float,
		flanders: bool, architecture: Node3D) -> void:
	_wall = shell as Batch
	_trim = detail as Batch
	_lights = lights
	_base = _wall.frame
	_holes.clear()
	_paint = SALMON if flanders else STUCCO
	_tiles = GRAPE if flanders else TERRA
	_line = Grammar.trim(_tiles)
	if flanders:
		_next_door(h)
		_hall(Color("#f3ccba"), Color("#7a4b2a"))
	else:
		_bay_glass = StaticBody3D.new()
		_bay_glass.name = "Bay glass"
		_bay_glass.collision_layer = Layers.WORLD | Layers.HAND_WORLD
		_bay_glass.collision_mask = 0
		_bay_glass.set_meta("surface", "glass")
		architecture.add_child(_bay_glass)
		_bungalow(h)
		_hall(Color("#c4c3e8"), Color("#4a5d80"))
	_wall.frame = _base
	_trim.frame = _base
	var run := (w - 2.0) * 0.5
	var case: float = Grammar.DOOR_HALF + Grammar.CASING
	for side: int in [-1, 1]:
		_wall.pierced(side * (1.0 + run * 0.5), h * 0.5, 0, run, h, _paint, _holes)
		var x := side * (w / 2 + case) / 2
		_wall.panel(x, 0.17, 0.011, w / 2 - case, 0.34, _paint.darkened(0.31))
		_trim.panel(x, 0.36, 0.019, w / 2 - case, 0.04, _line)
		_trim.panel(side * (w / 2 - 0.09), h / 2, 0.024, 0.18, h, _paint.darkened(0.16))
	_wall.pierced(0, (h + 2.3) / 2, 0, 2, h - 2.3, _paint, _holes)
	if flanders:
		# Clapboards, up to the door casing.
		_holes.append(Rect2(-case, 0, 2 * case, Grammar.DOOR_TALL + 0.1))
		for row in range(1, floori(h / 0.224)):
			_trim.pierced(0, row * 0.224, 0.009, w, 0.023, _paint.darkened(0.098), _holes)
	_doorway()
	_lantern()


# The room leaves an opening 2.0 by 2.3. Fill it in round a single door, level with the wall. The leaf
# and the colliders in entrances.gd read the same numbers.
func _doorway() -> void:
	var half: float = Grammar.DOOR_HALF
	var tall: float = Grammar.DOOR_TALL
	var case: float = Grammar.CASING
	var thick: float = Grammar.FACE
	for side: int in [-1, 1]:
		_wall.box(Vector3(side * (1 + half) / 2, 1.15, -thick / 2), Vector3(1 - half, 2.3, thick), _paint)
		_wall.box(Vector3(side * (half + case / 2), tall / 2, 0.043), Vector3(case, tall, 0.086), _line)
	_wall.box(Vector3(0, (tall + 2.3) / 2, -thick / 2), Vector3(2 * half, 2.3 - tall, thick), _paint)
	_wall.box(Vector3(0, tall + 0.05, 0.053), Vector3(2 * (half + case) + 0.06, 0.1, 0.106), _line)
	# A sill bridges the gap between the hall floor and the porch slab.
	_wall.box(Vector3(0, 0.003, 0), Vector3(2 * half, 0.03, 0.17), _line.darkened(0.3))


# The same wall seen from the hall, in the room's own paint with its skirting and a door casing.
func _hall(paint: Color, wood: Color) -> void:
	var half: float = Grammar.DOOR_HALF
	var tall: float = Grammar.DOOR_TALL
	var case: float = Grammar.CASING
	for side: int in [-1, 1]:
		_wall.box(Vector3(side * (1 + half) / 2, 1.15, -0.0675), Vector3(1 - half, 2.3, 0.005), paint)
		_trim.box(Vector3(side * (1 + half + case) / 2, 0.05, -0.0775),
				Vector3(1 - half - case, 0.1, 0.015), wood)
		_trim.box(Vector3(side * (half + case / 2), tall / 2, -0.08), Vector3(case, tall, 0.02), wood)
	_wall.box(Vector3(0, (tall + 2.3) / 2, -0.0675), Vector3(2 * half, 2.3 - tall, 0.005), paint)
	_trim.box(Vector3(0, tall + case / 2, -0.08), Vector3(2 * (half + case), case, 0.02), wood)


# The lamp stands between the door and the porch post, where the night light expects it.
func _lantern() -> void:
	var p := Vector3(-0.89, 1.98, 0.125)
	_wall.box(p - Vector3.BACK * 0.045, Vector3(0.155, 0.36, 0.18), INK)
	_wall.box(p, Vector3(0.189, 0.226, 0.17), HONEY)
	_lights.entry(_base, 0.0, false)
	for side: int in [-1, 1]:
		_trim.box(p + Vector3.UP * side * 0.129, Vector3(0.246, 0.047, 0.234), INK)
		_trim.box(p + Vector3(side * 0.088, 0, 0.089), Vector3(0.016, 0.229, 0.016), BRASS)
	_trim.box(Vector3(0.82, 1.15, 0.015), Vector3(0.074, 0.132, 0.05), BRASS)
	_trim.box(Vector3(0.82, 1.15, 0.045), Vector3(0.038, 0.038, 0.024), PEARL)


# Tall and tidy: every window lines up over or beside the door, and the garage is a wing to the west.
func _next_door(h: float) -> void:
	_sash(-2.11, 1.69, 1.29, 1.41, 2)
	_sash(2.25, 1.69, 1.1, 1.41, 2, View.CURTAIN)
	_wall.box(Vector3(0, h / 2 + 0.3, 0.02), Vector3(7.13, 0.13, 0.036), _tiles)
	for x: float in [-2.11, 2.25]:
		_flower_box(x, 0.85)
		_sash(x, 4.15, 1.06, 1.34, 2, View.UPSTAIRS)
		for side: int in [-1, 1]:
			_shutter(x + side * 0.69, 4.15, 1.34)
	_sash(0, 4.265, 1.41, 1.11, 2, View.UPSTAIRS)
	_flower_box(0, 3.53)
	_porch("flanders", h)
	_garage("flanders")


# Low and wide: a hipped porch, a bay window and a garage at the end of a long drive.
func _bungalow(h: float) -> void:
	_sash(-3.81, 1.62, 1.16, 1.52, 1)
	_sash(-2.60, 1.62, 1.16, 1.52, 1)
	_wall.box(Vector3(-3.205, 0.771, 0.094), Vector3(2.46, 0.102, 0.244), _line)
	_bay(1.867, 0.998)
	_porch("milhouse", h)
	_garage("milhouse")
	# A brass chime hangs in the corner of the porch, out of the way of heads.
	var hub := Vector3(-1.6, 2.29, 1.46)
	_rod(hub, hub + Vector3.UP * 0.21, 0.011, INK)
	_rod(hub, hub + Vector3.UP * 0.039, 0.106, _line)
	for i in 5:
		var p := hub + Vector3.BACK.rotated(Vector3.UP, TAU * i / 5) * 0.079
		var q := p - Vector3.UP * (0.094 + 0.015 * i)
		_rod(p, q, 0.008, INK)
		_rod(q, q - Vector3.UP * (0.262 + i * 0.017), 0.017, BRASS if i % 2 else _line)


func _porch(id: String, h: float) -> void:
	var xs: Array = Grammar.porch_posts(id)
	var under: float = Grammar.PORCH_UNDER
	var reach: float = Grammar.PORCH_REACH
	var eave: float = Grammar.PORCH_EAVE
	var left: float = xs[0] - Grammar.PORCH_END
	var right: float = xs[1] + Grammar.PORCH_END
	Grammar.posts(_wall, xs, reach - Grammar.POST / 2, under, _line)
	_wall.frame = _base.translated_local(Vector3.UP * under)
	_trim.frame = _wall.frame
	if id == "flanders":
		Grammar.gable(_wall, _trim, Rect2(left, 0, right - left, reach + 0.01),
				Vector4(eave, eave, 0, eave), tan(deg_to_rad(Grammar.PITCH_PORCH)), _tiles, _paint)
	else:
		Grammar.hip(_wall, _trim, left - eave, right + eave, reach + eave,
				Grammar.low_hip(right - left + 2 * eave, h), _tiles)
	_wall.frame = _base
	_trim.frame = _base


# A garage with its gable to the street, as on number 742. Flanders' leans on the house to its east.
func _garage(id: String) -> void:
	var plan: Rect2 = Grammar.GARAGES[id]
	var w := plan.size.x
	var d := plan.size.y
	var h: float = Grammar.GARAGE_WALL
	_wall.frame = _base.translated_local(Vector3(plan.get_center().x, 0, plan.end.y))
	_trim.frame = _wall.frame
	_wall.box(Vector3(0, h / 2, -d / 2), Vector3(w, h, d), _paint)
	_wall.box(Vector3(0, 0.17, -d / 2), Vector3(w + 0.022, 0.34, d + 0.022), _paint.darkened(0.31))
	_trim.box(Vector3(0, 0.355, -d / 2), Vector3(w + 0.034, 0.03, d + 0.034), _line)
	var door := _paint.lightened(0.28)
	var wide: float = Grammar.DRIVE
	_wall.box(Vector3(0, 1.1, 0.03), Vector3(wide + 0.24, 2.2, 0.06), _line)
	for j in 5:
		var y := 0.215 + j * 0.418
		_wall.box(Vector3(0, y, 0.062), Vector3(wide, 0.396, 0.036), door)
		for k in 4:
			var x := (k - 1.5) * wide * 0.24
			_trim.panel(x, y, 0.082, wide * 0.21, 0.27, door.darkened(0.16))
			_trim.panel(x, y + 0.012, 0.086, wide * 0.19, 0.225, door.lightened(0.1))
	_trim.box(Vector3(0, 0.422, 0.1), Vector3(0.207, 0.044, 0.046), INK)
	# A gutter and its pipe on the open side.
	var edge: float = -w / 2 - Grammar.EAVE - 0.06
	_wall.box(Vector3(edge, h - 0.01, -d / 2), Vector3(0.13, 0.13, d + 2 * Grammar.VERGE - 0.06), _line)
	_wall.box(Vector3(-w / 2 - 0.06, (h - 0.35) / 2, -0.24), Vector3(0.1, h - 0.35, 0.1), _line)
	_rod(Vector3(-w / 2 - 0.06, h - 0.37, -0.24), Vector3(edge, h - 0.05, -0.24), 0.05, _line)
	_wall.frame = _wall.frame.translated_local(Vector3.UP * (h + 0.006))
	_trim.frame = _wall.frame
	var peak := Grammar.gable(_wall, _trim, Rect2(-w / 2, -d, w, d), Vector4(Grammar.EAVE,
			0.0 if id == "flanders" else Grammar.EAVE, Grammar.VERGE, Grammar.VERGE),
			tan(deg_to_rad(Grammar.PITCH_PORCH)), _tiles, _paint)
	Grammar.vent(_wall, _trim, Vector3(0, peak * 0.45, 0), _tiles)
	if id == "flanders":
		# This long side faces the cross street, so it gets a window too. It is not part of the front
		# wall, so its opening is dropped again.
		_wall.frame = _base * Transform3D(Basis(Vector3.UP, -PI / 2),
				Vector3(plan.position.x, 0, plan.get_center().y))
		_trim.frame = _wall.frame
		_sash(0, 1.62, 1.3, 1.1, 2, View.CURTAIN)
		_holes.pop_back()
	_wall.frame = _base
	_trim.frame = _base


func _bay(x: float, w: float) -> void:
	# Two wall openings straddle the foyer pier. Glass sits only on the
	# three outer faces, leaving a single shared bay beyond the pier.
	_holes.append(Rect2(1.09, 1.39, .61, .77))
	_holes.append(Rect2(1.90, 1.04, .74, 1.12))
	var front := 0.422
	var outer := 0.353
	var left := x - w / 2
	var right := x + w / 2
	_wall.frame = _base.translated_local(Vector3(0, 0, front))
	_trim.frame = _wall.frame
	_sash(x, 1.601, w, 1.334, 2, View.BAY)
	for side: int in [-1, 1]:
		var corner := left if side < 0 else right
		var span := Vector2(outer, front).length()
		var pivot := Vector3(corner + side * outer / 2, 0, front / 2)
		var yaw := Basis(Vector3.UP, side * atan2(front, outer))
		_wall.frame = _base * Transform3D(yaw, pivot)
		_trim.frame = _wall.frame
		_sash(0, 1.601, span, 1.334, 1, View.BAY)
	_wall.frame = _base
	_trim.frame = _base
	# One continuous sill follows all three panes, including the mitres.
	var ledge := PackedVector3Array([
		Vector3(left - outer - 0.234, 0.896, -0.005),
		Vector3(left - 0.094, 0.896, front + 0.2),
		Vector3(right + 0.094, 0.896, front + 0.2),
		Vector3(right + outer + 0.234, 0.896, -0.005)])
	var up := Vector3.UP * 0.076
	for i in 4:
		var p := ledge[i]
		var q := ledge[(i + 1) % 4]
		_wall.face(p, q, q + up, PEARL, p + up)
	_wall.face(ledge[0] + up, ledge[1] + up, ledge[2] + up, PEARL, ledge[3] + up)
	_wall.face(ledge[3], ledge[2], ledge[1], PEARL, ledge[0])
	var slab := ConvexPolygonShape3D.new()
	var points := ledge.duplicate()
	for point in ledge:
		points.append(point + up)
	slab.points = points
	_bay_shape(_base, slab)
	# Hipped red hood over the three projecting window faces.
	var eave := w / 2 + 0.374
	var back_left := Vector3(x - eave, 2.318, -0.008)
	var back_right := Vector3(x + eave, 2.318, -0.008)
	var front_left := Vector3(x - eave, 2.318, 0.625)
	var front_right := Vector3(x + eave, 2.318, 0.625)
	var peak_left := Vector3(left, 2.711, -0.009)
	var peak_right := Vector3(right, 2.711, -0.009)
	_wall.face(front_left, front_right, peak_right, TERRA, peak_left)
	_wall.face(back_left, front_left, peak_left, TERRA.darkened(0.14))
	_wall.face(front_right, back_right, peak_right, TERRA.darkened(0.1))
	_wall.box(Vector3(x, 2.285, 0.305), Vector3(eave * 2, 0.069, 0.644), _line)
	var hood := BoxShape3D.new()
	hood.size = Vector3(eave * 2, .069, .644)
	_bay_shape(_base.translated_local(Vector3(x, 2.285, .305)), hood)
	for i in range(1, 4):
		var t := i * 0.219
		var a := front_left.lerp(peak_left, t) + Vector3.UP * 0.011
		var b := front_right.lerp(peak_right, t) + Vector3.UP * 0.011
		_trim.box((a + b) / 2, Vector3(b.x - a.x, 0.023, 0.029), TERRA.darkened(0.17))


func _bay_shape(at: Transform3D, shape: Shape3D) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = at
	_bay_glass.add_child(collision)


func _sash(x: float, y: float, w: float, h: float, panes: int, view := View.ROOM) -> void:
	var opening := Vector2(w - .21, h - .21)
	if view != View.BAY:
		_holes.append(Rect2(Vector2(x, y) - opening * .5, opening))
	match view:
		View.ROOM:
			# Match the room's pane collider halfway through its 60 mm wall.
			_lights.clear(_wall.frame, x, y, opening.x, opening.y, -.035)
		View.BAY:
			_lights.clear(_wall.frame, x, y, opening.x, opening.y, .017)
			# Extend each box 2 cm under the corner posts so there is
			# no diagonal gap between panes, even at the mitres.
			var sheet := BoxShape3D.new()
			sheet.size = Vector3(w + .04, h, .016)
			_bay_shape(_wall.frame.translated_local(Vector3(x, y, .017)), sheet)
		View.UPSTAIRS:
			_lights.recess(_wall.frame, x, y, opening.x, opening.y, .017, 1.24)
		View.CURTAIN:
			# The room behind has no opening here, so these curtains stay drawn.
			_lights.recess(_wall.frame, x, y, opening.x, opening.y, .03, .04)
			for i in 8:
				_trim.panel(x + (i - 3.5) * opening.x / 8, y, .008, opening.x / 8, opening.y,
						PEARL.darkened(.05 + .09 * (i % 2)))
	var back := -.025 if view == View.BAY else -.005
	var depth := .043 - back
	for side: int in [-1, 1]:
		_wall.box(Vector3(x + side * (w - .105) * .5, y, back + depth * .5),
				Vector3(.105, h, depth), _line.darkened(.35))
		_wall.box(Vector3(x, y + side * (h - .105) * .5, back + depth * .5),
				Vector3(opening.x, .105, depth), _line.darkened(.35))
		_wall.box(Vector3(x + side * (w / 2 - 0.061), y, 0.074), Vector3(0.108, h, 0.085), _line)
		_wall.box(Vector3(x, y + side * (h / 2 - 0.062), 0.074), Vector3(w - 0.218, 0.102, 0.084), _line)
		_trim.box(Vector3(x + side * (w / 2 - 0.119), y, 0.086),
				Vector3(0.024, h - 0.182, 0.034), _line)
	for i in range(1, panes):
		var px := x + (w - 0.205) * (float(i) / panes - 0.5)
		_wall.box(Vector3(px, y, 0.086), Vector3(0.056, h - 0.19, 0.049), _line)
	if view == View.BAY:
		for side: float in [-1.0, 1.0]:
			_wall.box(Vector3(x, y + side * opening.y / 6, .087),
					Vector3(opening.x, .041, .075), _line)
	else:
		_wall.box(Vector3(x, y + h * .129, .087), Vector3(w - .211, .056, .075), _line)
	if view != View.BAY:
		_wall.box(Vector3(x, y - h / 2, 0.093), Vector3(w + 0.049, 0.076, 0.214), PEARL)


func _shutter(x: float, y: float, height: float) -> void:
	_wall.box(Vector3(x, y, 0.05), Vector3(0.275, height, 0.082), _tiles)
	for i in 11:
		_trim.box(Vector3(x, y + (i - 5) * 0.103, 0.091),
				Vector3(0.206, 0.051, 0.056), _tiles.lightened(0.11))


func _flower_box(x: float, y: float) -> void:
	_wall.box(Vector3(x, y, 0.135), Vector3(1.624, 0.182, 0.281), _line)
	_trim.box(Vector3(x, y + 0.07, 0.141), Vector3(1.684, 0.053, 0.297), _line.lightened(0.21))
	for i in 12:
		var p := Vector3(x + (i - 5.5) * 0.127, y + 0.073, 0.218)
		var tip := p + Vector3(0.017 * sin(i), 0.142 + 0.048 * cos(i * 5), 0.061)
		_rod(p, tip, 0.056, Color("#42743d"), 0.712)
		_rod(tip, tip + Vector3.UP * 0.076, 0.049, HONEY if i % 3 else Color("#ed6a7c"), 0.7)


func _rod(a: Vector3, b: Vector3, r: float, tint: Color, scale := 1.0) -> void:
	var axis := (b - a).normalized()
	var start := axis.cross(Vector3.RIGHT).normalized()
	var p := start * r
	for i in 8:
		var q := start.rotated(axis, TAU * (i + 1) / 8) * r
		_trim.face(a + p, a + q, b + q * scale, tint, b + p * scale)
		_trim.face(a, a + q, a + p, tint)
		_trim.face(b, b + p * scale, b + q * scale, tint)
		p = q
