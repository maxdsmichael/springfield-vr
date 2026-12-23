# Springfield Elementary. The playable ground floor ends at h. The upper
# classroom envelope wraps around its existing roof and rain hardware.
extends RefCounted

const Solids := preload("res://town/exteriors/solids.gd")
const WALL := Color("#e8bda9")
const PEACH := Color("#f1c7b0")
const PIER := Color("#b99bbc")
const CAP := Color("#846882")
const PLUM := Color("#693e64")
const LIP := Color("#976282")
const BASE := Color("#a57977")
const BLUE := Color("#396da4")
const INK := Color("#291c2a")
const IRON_DARK := Color("#423045")
const BRASS_GOLD := Color("#d9a64a")
const BRASS_LIGHT := Color("#ffe098")
const BRASS_DARK := Color("#82522a")
const CLOCK_FACE := Color("#fff9e6")
const SWEEP_RED := Color("#d94426")

# What the front is made of (docs/materials.md). Walls, the roof, milk glass and the dial stay plain.
const MADE := {
	BASE: "concrete", PIER: "stone", CAP: "stone", LIP: "stone", PLUM: "painted_wood", BLUE: "painted_wood",
	IRON_DARK: "iron", BRASS_GOLD: "brass", BRASS_LIGHT: "brass", BRASS_DARK: "brass",
	Color("#f5dfbf"): "linen", Color("#c8988b"): "painted_wood",      # the roller blinds and the lath in their hem
}

const SOFT := .01      # how far a sill or a frame is cut back at its edges
# The glass pillow of a wall lamp, as layers for Solids.raise().
const MILK := [Vector2(.28, .082), Vector2(.33, .098), Vector2(.45, .111), Vector2(.65, .119), Vector2(1, .122)]
const DEPTH := 15.13
const CENTER := 3.82
const NAME := "SPRINGFIELD ELEMENTARY SCHOOL"

var _holes: Array[Rect2] = []


func build(shell: RefCounted, detail: RefCounted, lights: Node, w: float, h: float) -> void:
	var half_w := w * 0.5
	var roof := h + 2.66
	var front: Transform3D = shell.frame
	shell.made = MADE
	detail.made = MADE
	shell.edge = SOFT
	for side: float in [-1.0, 1.0]:
		var span := half_w - CENTER
		var x := side * (CENTER + span * 0.5)
		# Stay behind the downpipe on the left. The window banks stop
		# short of the pipe and leave a little more wall at the corners.
		_holes.clear()
		shell.box(Vector3(x, 0.16, 0.092), Vector3(span, 0.32, 0.024), BASE)
		shell.box(Vector3(x + side * 0.065, roof + 0.09, -0.045), Vector3(span + 0.13, 0.18, 0.35), CAP)
		shell.box(Vector3(x, roof - 0.13, 0.097), Vector3(span, 0.26, 0.034), PEACH)
		var center := x - side * 0.24
		for row in 2:
			var y := 2.02 if row == 0 else h + 1.31
			var grade_four := side > 0 and row == 0
			_classrooms(shell, detail, lights, center, 2.09 if grade_four else y,
					span - 1.16, row + int(side + 1), grade_four)
		shell.pierced(x, roof * .5, .08, span, roof, WALL, _holes)
		# Close the return to the side skin, including the lower floor.
		_flush(shell, Vector3(side*(half_w+.04), roof*.5, .04), Vector3(.08,roof,.08), WALL)

		# The school sits 65 mm in from this frame on each face.
		var basis := Basis(Vector3.UP, side * PI * 0.5)
		shell.frame = front * Transform3D(basis, Vector3(side * half_w, 0, -DEPTH * 0.5))
		detail.frame = shell.frame
		_upper_wall(shell, detail, lights, DEPTH, h, roof, 2)
		shell.frame = front
		detail.frame = front
	shell.frame = front * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -DEPTH))
	detail.frame = shell.frame
	_upper_wall(shell, detail, lights, w, h, roof, 3)
	shell.frame = front
	detail.frame = front

	_box_span(shell, -half_w, half_w, roof - 0.16, roof, -DEPTH, 0, Color("#756979"))
	for x: float in [-5.4, 5.4]:
		shell.box(Vector3(x, roof + 0.15, -8), Vector3(1.6, 0.30, 1.35), CAP)
		shell.box(Vector3(x, roof + 0.33, -8), Vector3(1.72, 0.06, 1.47), PIER)
	_entry(shell, detail, lights, roof)
	# The next building of the block draws into the same two batches.
	shell.made = {}
	detail.made = {}
	shell.edge = 0


func _upper_wall(shell: RefCounted, detail: RefCounted, lights: Node,
		w: float, h: float, roof: float, count: int) -> void:
	var edge := w * 0.5
	_holes.clear()
	# Side caps butt against the full-width strips at the front and back.
	var cap_edge := edge - 0.22 if is_equal_approx(w, DEPTH) else edge + 0.13
	_box_span(shell, -cap_edge, cap_edge, roof, roof + 0.18, -0.22, 0.13, CAP)
	var step := w / count
	for i in count:
		var x := step * (i + 0.5) - edge
		_classrooms(shell, detail, lights, x, h + 1.31, step - 1.16, i)
	shell.pierced(0, (h+.26+roof)*.5, .08, w, roof-h-.26, WALL, _holes)
	if not is_equal_approx(w, DEPTH):
		for side: float in [-1.0, 1.0]:
			_flush(shell, Vector3(side*(edge+.04),(h+.26+roof)*.5,.04),Vector3(.08,roof-h-.26,.08),WALL)


func _classrooms(shell: RefCounted, detail: RefCounted, lights: Node,
		x: float, y: float, width: float, offset: int, grade_four := false) -> void:
	# The two low library windows have a view from a pupil's seat. Their blinds are inside.
	var height := 2.01 if grade_four else 1.46
	var bank_w := (width - 0.30) * 0.5
	for i in 2:
		var cx := x + (i - 0.5) * (bank_w + 0.30)
		_window(shell, detail, lights, cx, y, bank_w, height, 0.08, 2 if grade_four else 3, -1 if grade_four else offset + i)
	shell.box(Vector3(x, y, 0.12), Vector3(0.30, height, 0.08), PIER)
	shell.box(Vector3(x, y - height * .5 - .06, 0.15), Vector3(width + 0.14, 0.12, 0.14), LIP)
	shell.box(Vector3(x, y + height * .5 + .05, 0.13), Vector3(width + 0.10, 0.10, 0.10), PIER)


func _window(shell: RefCounted, detail: RefCounted, lights: Node,
		x: float, y: float, width: float, height: float, z: float,
		columns: int, offset: int, trim := PLUM) -> void:
	var step := width / columns
	var top := y + height * 0.5
	var rail := y + height * 0.14
	var shade: Array[float] = [0.17, 0.31, 0.24, 0.12, 0.20, 0.39, 0.17]
	var hole := Rect2(x-width*.5+.075, y-height*.5+.075, width-.15, height-.15)
	_holes.append(hole)
	var upper := y > 4.0
	if lights != null:
		# One pane per bank. The crossbars divide it without partitions
		# between adjacent views of the same room.
		if upper:
			lights.recess(shell.frame, x, y, hole.size.x, hole.size.y, z+.022, .85)
		else:
			lights.clear(shell.frame, x, y, hole.size.x, hole.size.y, -.035)
	for i in columns:
		var cx := x + step * (i + 0.5) - width * 0.5
		var drop := height * shade[(offset * 3 + i) % shade.size()]
		if offset >= 0 and not upper:
			shell.box(Vector3(cx, top-drop*.5, -.092), Vector3(step-.005, drop, .008), Color("#f5dfbf"))
			detail.box(Vector3(cx, top-drop, -.092), Vector3(step-.012,.042,.021), Color("#c8988b"))
		if i > 0:
			shell.box(Vector3(cx - step * 0.5, y, z + 0.059),
					Vector3(0.062, height - 0.15, 0.024), trim)
	# Continue the lining through the setback to the playable room.
	_frame_bars(shell, x, y, width, height, .075 if upper else .084, z if upper else -.078, z+.093, trim)
	shell.box(Vector3(x, rail, z + 0.069), Vector3(width - 0.15, 0.067, 0.03), trim)


func _entry(shell: RefCounted, detail: RefCounted, lights: Node, roof: float) -> void:
	_holes.clear()
	var lamp := _bulkhead()
	# Keep the full two-metre opening and the swing of both glazed leaves.
	for side: float in [-1.0, 1.0]:
		var x := side * 2.41
		shell.box(Vector3(side * 3.03, 0.16, 0.17), Vector3(1.58, 0.32, 0.1), BASE)
		shell.box(Vector3(side * 2.02, 1.49, 0.19), Vector3(0.44, 2.98, 0.14), PIER)
		shell.box(Vector3(side * 2.02, .16, .195), Vector3(.484, .32, .19), BASE)
		shell.box(Vector3(side * 2.02, 2.92, .195), Vector3(.484, .12, .19), PIER)
		shell.box(Vector3(side * 1.40, 0.35, 0.155), Vector3(0.80, 0.70, 0.07), BLUE)
		_window(shell, detail, lights, side * 1.40, 1.505, 0.80, 1.61, 0.12, 1, -1, BLUE)
		_window(shell, detail, lights, side * 3.02, 1.55, 1.14, 1.35, 0.12, 2, -1 if side > 0 else 1)
		shell.pierced(x, 1.155, .12, CENTER-1.0, 2.31, PEACH, _holes)
		shell.box(Vector3(side * 3.02, 0.815, 0.19), Vector3(1.26, 0.12, 0.14), LIP)
		lamp.stamp(detail, Transform3D(Basis.IDENTITY, Vector3(side * 2.02, 2.54, .26)))
		if lights:
			_burn(lights, shell.frame, Vector3(side * 2.02, 2.54, .264))
	_window(shell, detail, lights, 0, 2.645, 3.60, 0.67, 0.12, 5, -1, BLUE)
	shell.pierced(0, 2.715, .12, CENTER*2, .81, PEACH, _holes)
	shell.edge = .022
	_box_span(shell, -2.46, 2.46, 2.98, 3.12, 0.09, 0.95, PLUM)      # both start inside the wall
	_box_span(shell, -2.52, 2.52, 3.12, 3.29, 0.2, 1.01, PIER)
	_flush(shell, Vector3(0, roof + .51, -1.6325), Vector3(CENTER * 2, 1.02, 3.735), PEACH)
	_box_span(shell, -CENTER - 0.08, CENTER + 0.08, roof + 1.02, roof + 1.20, -3.58, 0.33, CAP)
	for side: float in [-1.0, 1.0]:
		_window(shell, detail, lights, side * 2.34, roof - 1.35, 1.98, 1.54, 0.235, 2, 2)
		shell.box(Vector3(side * 2.34, roof - 2.18, 0.307), Vector3(2.1, 0.12, 0.144), LIP)
	shell.pierced(0, (3.12+roof)*.5, .235, CENTER*2, roof-3.12, PEACH, _holes)
	# Side cheeks close the step between the clock bay and the wings.
	for side: float in [-1.0, 1.0]:
		_flush(shell, Vector3(side*CENTER, 1.56, .10), Vector3(.012,3.12,.046), PEACH)
		_flush(shell, Vector3(side*CENTER, (3.12+roof)*.5, .1575), Vector3(.012,roof-3.12,.161), PEACH)
	_flush(shell, Vector3(0, 3.1125, .1775), Vector3(CENTER * 2, .015, .115), PEACH)
	_flush(shell, Vector3(0, 2.305, .061), Vector3(2, .01, .118), PEACH)
	_build_school_clock(shell, detail, 0.0, roof - 1.35)
	var sign_y := roof + 0.46
	shell.lettering(NAME, Vector3(0, sign_y, 0.264), 7.08, 0.35, INK)
	if lights != null:
		lights.signboard(shell.frame, NAME, 0, sign_y, 7.48, 0.74, PEACH, INK, 0.235)


# Wall that goes on level with its neighbour keeps sharp edges, or the joint would show as a groove.
func _flush(shell: RefCounted, at: Vector3, size: Vector3, tint: Color) -> void:
	shell.edge = 0
	shell.box(at, size, tint)
	shell.edge = SOFT


# A bulkhead lamp: a cast housing, a pillow of milk glass, and a bent wire guard over it.
func _bulkhead() -> Solids:
	var b := Solids.new()
	b.made = {PLUM: "iron"}    # no window frame here
	b.raise(Solids.plate(Vector2(.23, .4), .07, 5), Vector2(-.085, .085), [PLUM, Vector2(0, -.01), Vector2(0, .062),
			Vector2(.03, .072), Vector2(.1, .077), Vector2(.2, .077), Vector2(.25, .073), Vector2(.27, .064), CLOCK_FACE] + MILK)
	for wire: Array in [[Vector3(.099, -.07, .066), Vector3(0, 0, .077)], [Vector3(.099, .07, .066), Vector3(0, 0, .077)],
			[Vector3(0, .184, .066), Vector3(0, 0, .069)]]:
		var from: Vector3 = wire[0]
		var to := Vector3(-from.x, from.y, from.z) if from.x else Vector3(0, -from.y, from.z)
		b.pipe(Solids.bend([from, from + wire[1], to + wire[1], to], .05, PI / 12), .0065, .0065, PLUM, 10)
	return b


# The glass of a wall lamp shines from dusk to dawn, like the porch lamps of the town (lights/night.gdshader).
func _burn(lights: Node, frame: Transform3D, at: Vector3) -> void:
	var outline := Solids.plate(Vector2(.23, .4), .07, 4)
	var on := func(i: int, layer: Vector2) -> Vector3:
		var p := outline[i % outline.size()]
		p = p.lerp(Vector2(0, clampf(p.y, -.085, .085)), layer.x)
		return at + Vector3(p.x, p.y, layer.y)
	for k in MILK.size() - 1:
		for i in outline.size():
			lights.highlight(frame, on.call(i, MILK[k]), on.call(i + 1, MILK[k]), on.call(i + 1, MILK[k + 1]),
					on.call(i, MILK[k + 1]), Color(Color("fff2b4"), 252 / 255.0))


# A spun iron case with a brass bezel, bolted to the bay. The dial lies 33 mm behind the bezel.
func _build_school_clock(shell: RefCounted, detail: RefCounted, cx: float, cy: float) -> void:
	var dial := Solids.new()
	var fine := Solids.new()
	dial.made = MADE
	fine.made = MADE
	var case := [IRON_DARK, Vector2(.874, .235), Vector2(.874, .396), Vector2(.871, .404), Vector2(.862, .408),
			Vector2(.8, .408), BRASS_GOLD]
	for k in range(1, 9):
		var a := PI * k / 8
		case.append(Vector2(.7515 + .0485 * cos(a), .408 + .036 * sin(a)))
	case.append_array([BRASS_DARK, Vector2(.703, .375), CLOCK_FACE, Vector2(0, .375)])
	dial.turn(Vector3.ZERO, Vector3.BACK, case, 64)
	for i in 16:
		fine.turn(Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + .5) / 16) * .831 + Vector3.BACK * .407, Vector3.BACK,
				[BRASS_GOLD, Vector2(.017, 0), Vector2(.0155, .006), Vector2(.009, .011), Vector2(0, .0125)], 10)

	# A 13 mm minute mark was narrower than a pixel from across the road. Broader, softer painted marks keep the 48
	# minor divisions distinct without tiny dark side faces flashing between pixels on approach.
	for tick in 60:
		var angle := PI * .5 - TAU * tick / 60
		if tick % 5:
			_mark(fine, angle, .632, Vector2(.029, .051), [Color("#82706a"), Vector2(0, .379), Vector2(1, .379)])
			continue
		var major := tick % 15 == 0
		_mark(dial, angle, .605, Vector2(.054, .115) if major else Vector2(.043, .091),
				[INK, Vector2(0, .375), Vector2(0, .381), Vector2(.12, .384), Vector2(1, .384)])
		if major:
			_mark(fine, angle, .605, Vector2(.022, .066), [BRASS_GOLD, Vector2(0, .384), Vector2(.3, .388), Vector2(1, .389)])

	# Ten past ten. Each hand turns in a layer of its own.
	_hand(dial, 145, [Vector2(.012, -.125), Vector2(.024, -.112), Vector2(.026, -.09), Vector2(.022, 0), Vector2(.036, .25),
			Vector2(.036, .29), Vector2(.006, .405)], .388, INK)
	_hand(dial, 30, [Vector2(.01, -.165), Vector2(.021, -.152), Vector2(.023, -.13), Vector2(.021, 0), Vector2(.016, .46),
			Vector2(.004, .545)], .4, INK)
	var weight: Array[Vector2] = []      # a disc balances the red one
	for i in 9:
		weight.append(Vector2(0, -.15) + Vector2.from_angle(PI * (.92 * i / 8 - .5)) * .034)
	weight.append_array([Vector2(.0125, -.1), Vector2(.0085, .5), Vector2(.003, .52)] as Array[Vector2])
	_hand(fine, -52, weight, .411, SWEEP_RED)
	dial.turn(Vector3.BACK * .375, Vector3.BACK, [BRASS_GOLD, Vector2(.03, 0), Vector2(.03, .042), Vector2(.05, .043),
			Vector2(.052, .049), Vector2(.044, .062), Vector2(.026, .071), Vector2(0, .074)], 24)

	var at := Transform3D(Basis.IDENTITY, Vector3(cx, cy, 0))
	dial.stamp(shell, at)
	fine.stamp(detail, at)
	detail.lettering("12", Vector3(cx, cy + 0.44, 0.38), 0.21, 0.145, INK)
	detail.lettering("3", Vector3(cx + 0.45, cy, 0.38), 0.13, 0.145, INK)
	detail.lettering("6", Vector3(cx, cy - 0.44, 0.38), 0.13, 0.145, INK)
	detail.lettering("9", Vector3(cx - 0.45, cy, 0.38), 0.13, 0.145, INK)


# A rounded bar on the dial, pointing at the hub.
func _mark(b: Solids, angle: float, reach: float, size: Vector2, layers: Array) -> void:
	var turned := Basis(Vector3.BACK, angle - PI * .5)
	b.frame = Transform3D(turned, turned.y * reach)
	b.raise(Solids.plate(size, size.x * .3, 2), Vector2(size.x - size.y, size.y - size.x) * .5, layers)
	b.frame = Transform3D.IDENTITY


# A flat hand, 8 mm thick with a soft edge. `half` climbs its right side.
func _hand(b: Solids, degrees: float, half: Array[Vector2], z: float, tint: Color) -> void:
	var outline := PackedVector2Array(half)
	for i in range(half.size() - 1, -1, -1):
		outline.append(half[i] * Vector2(-1, 1))
	b.frame = Transform3D(Basis(Vector3.BACK, deg_to_rad(degrees - 90)), Vector3.ZERO)
	b.raise(outline, Vector2(half[0].y + .02, half[-1].y - .02), [tint, Vector2(1, z), Vector2(0, z), Vector2(0, z + .005),
			Vector2(.15, z + .008), Vector2(1, z + .008)])
	b.frame = Transform3D.IDENTITY


# Axis-aligned box helper from explicit min/max bounds along X, Y and Z.
func _box_span(
	batch: RefCounted,
	x0: float,
	x1: float,
	y0: float,
	y1: float,
	z0: float,
	z1: float,
	tint: Color
) -> void:
	var sx: float = x1 - x0
	var sy: float = y1 - y0
	var sz: float = z1 - z0
	if sx <= 0.0005 or sy <= 0.0005 or sz <= 0.0005:
		return
	batch.box(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(sx, sy, sz), tint)


# 4-bar rectangular picture-frame border without overlapping corner z-fighting (top/bottom full
# width, left/right fitting cleanly between top and bottom).
func _frame_bars(
	batch: RefCounted,
	cx: float,
	cy: float,
	outer_w: float,
	outer_h: float,
	bar_t: float,
	z0: float,
	z1: float,
	tint: Color
) -> void:
	var x0: float = cx - outer_w * 0.5
	var x1: float = cx + outer_w * 0.5
	var y0: float = cy - outer_h * 0.5
	var y1: float = cy + outer_h * 0.5
	_box_span(batch, x0, x1, y1 - bar_t, y1, z0, z1, tint)
	_box_span(batch, x0, x1, y0, y0 + bar_t, z0, z1, tint)
	_box_span(batch, x0, x0 + bar_t, y0 + bar_t, y1 - bar_t, z0, z1, tint)
	_box_span(batch, x1 - bar_t, x1, y0 + bar_t, y1 - bar_t, z0, z1, tint)
