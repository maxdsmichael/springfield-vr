# Metres from the road, nose towards -Z. Bake the fixed trim into one vertex-coloured surface.
extends RefCounted

const PAINT := "d76068"
const EDGE := "912f42"
const INK := "232433"
const STEEL := "b4c9d0"
const VINYL := "733f46"
const TAN := "d59874"
const CREAM := "ffe4b2"
const BLUE := "75b9c9"

const FINISH := preload("res://shaders/finish.gdshader")
# A part is drawn towards +z. These turn it to the nose of the car, and to the sky.
const TO_NOSE := Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD)
const TO_SKY := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
const TO_ROAD := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
const RECLINE := .10     # the backs of the seats
# The windscreen and the rear window: the middle, the tilt, and the foot and the head as (half as wide, how far up the
# glass from the middle). They stand on the bodywork and follow the pillars, which lean in.
const SCREENS := [[Vector3(0, 1.150, -.79), .68, TO_NOSE, Vector2(.7765, -.348), Vector2(.768, .3215)],
		[Vector3(0, 1.150, 1.31), -.68, Basis.IDENTITY, Vector2(.7705, -.346), Vector2(.764, .3215)]]

var _batch := SurfaceTool.new()
var _material := ShaderMaterial.new()
var _tyres := ShaderMaterial.new()
var steering: Node3D
var soft := [VINYL, TAN]   # padded trim: the shader gives it a grain in place of the shine
var needle: Node3D
var wheels: Array[Node3D] = []
var sprung: Node3D   # all that rides on the springs: car.gd leans it. The wheels stay on the road
var _turned := {}    # the wheel of each side: the outside looks the other way
static var _bevel := PackedInt32Array()


# Solids, and sheet metal: an open grid of points under one smooth surface. The parked cars are drawn with it too.
class Sheet extends "res://town/exteriors/solids.gd":
	# Half an egg, as (size, way out): how a bar ends.
	const CAP: Array[Vector2] = [Vector2(1, 0), Vector2(.90, .45), Vector2(.60, .84), Vector2(0, 1)]
	var base := Transform3D.IDENTITY     # where the whole thing stands

	func put(turned := Basis.IDENTITY, at := Vector3.ZERO) -> void:
		frame = base * Transform3D(turned, at)

	# Rows run from left to right and stack from the bottom up, as seen from outside.
	func cover(rows: Array[PackedVector3Array], tint: Color) -> void:
		var wide := rows[0].size()
		var first := _points.size()
		var lean := _lean(rows)
		for j in rows.size():
			_points.append_array(frame * rows[j])
			for i in wide:
				_normals.push_back((frame.basis * lean[j * wide + i]).normalized())
				_colors.push_back(tint)
		for j in rows.size() - 1:
			for i in wide - 1:
				var a := first + j * wide + i
				_triangle(a, a + 1, a + wide + 1)
				_triangle(a, a + wide + 1, a + wide)

	# A panel. Its edges roll over and turn down into the gap round it, but not where it meets the panel under or over it.
	func press(rows: Array[PackedVector3Array], tint: Color, foot_turns := true, head_turns := true) -> void:
		var lean := _lean(rows)
		var last := Vector2i(rows[0].size() - 1, rows.size() - 1)
		var steel: Array[PackedVector3Array] = []
		for j in range(-1 if foot_turns else 0, last.y + (2 if head_turns else 1)):
			var row := PackedVector3Array()
			for i in range(-1, last.x + 2):
				var u := clampi(i, 0, last.x)
				var v := clampi(j, 0, last.y)
				var rim := rows[v][u]
				var p := rim
				if i != u or j != v:
					p -= lean[v * (last.x + 1) + u].normalized() * .014
				else:
					var inner := clampi(v, 1 if foot_turns else 0, last.y - (1 if head_turns else 0))
					for next: Vector3 in [rows[v][clampi(u, 1, last.x - 1)], rows[inner][u]]:
						p += (next - rim) * minf(.4, .005 / maxf(next.distance_to(rim), .0001))
				row.push_back(p)
			steel.push_back(row)
		cover(steel, tint)

	func _lean(rows: Array[PackedVector3Array]) -> PackedVector3Array:
		var wide := rows[0].size()
		var lean := PackedVector3Array()
		lean.resize(wide * rows.size())
		for j in rows.size() - 1:
			for i in wide - 1:
				var out := (rows[j + 1][i + 1] - rows[j][i]).cross(rows[j + 1][i] - rows[j][i + 1])
				for k: int in [i, i + 1, i + wide, i + wide + 1]:
					lean[j * wide + k] += out
		return lean

	# A block with round corners. Each layer is (how far its edge has moved in, height), from the back to the front.
	# `runs` adds points along the long sides, for a block that is bent afterwards.
	func slab(size: Vector2, radius: float, layers: Array, steps := 3, runs := 0) -> void:
		var rings: Array[PackedVector3Array] = []
		var tints := PackedColorArray()
		var tint := Color.WHITE
		for item: Variant in layers:
			if item is Color:
				tint = item
				continue
			var left: Vector2 = size - Vector2.ONE * item.x * 2
			var outline := plate(left, clampf(radius - item.x, 0, left[left.min_axis_index()] * .5), steps)
			var ring := PackedVector3Array()
			for k in outline.size():
				ring.push_back(Vector3(outline[k].x, outline[k].y, item.y))
				if k % (steps * 2 + 2) == steps * 2 + 1:
					for m in range(1, runs + 1):
						var p := outline[k].lerp(outline[(k + 1) % outline.size()], m / (runs + 1.0))
						ring.push_back(Vector3(p.x, p.y, item.y))
			rings.push_back(ring)
			tints.push_back(tint)
		skin(rings, tints)

	# The same on any four points, which run round it as seen from outside. A third number in a layer is the radius of its
	# corners. A closed one ends flat. The last ring comes back, for a pane().
	func inlay(quad: Array, radius: float, layers: Array, steps := 4, closed := true) -> PackedVector3Array:
		var normal: Vector3 = (quad[1] - quad[0]).cross(quad[3] - quad[0]).normalized()
		var rings: Array[PackedVector3Array] = []
		var tints := PackedColorArray()
		var tint := Color.WHITE
		for item: Variant in layers:
			if item is Color:
				tint = item
				continue
			var ring := PackedVector3Array()
			var r: float = item.z if item is Vector3 else maxf(radius - item.x, .004)
			for i in 4:
				var on: Vector3 = quad[i].direction_to(quad[(i + 1) % 4])
				var back: Vector3 = quad[i].direction_to(quad[(i + 3) % 4])
				var bisect := on.angle_to(back) * .5
				var tip: Vector3 = quad[i] + (on + back) * item.x / sin(bisect * 2) + normal * item.y
				var hub := tip + (on + back).normalized() * r / sin(bisect)
				for j in steps + 1:
					ring.push_back(hub + (tip + back * r / tan(bisect) - hub).slerp(tip + on * r / tan(bisect) - hub, float(j) / steps))
			rings.push_back(ring)
			tints.push_back(tint)
		var last := rings[-1]
		if closed:
			var middle := Vector3.ZERO
			for p in last:
				middle += p / last.size()
			var hub := PackedVector3Array()
			hub.resize(last.size())
			hub.fill(middle)
			rings.push_back(hub)
			tints.push_back(tint)
		skin(rings, tints)
		return last

	# The glass inside such a ring, in level rows: a colour that changes with the height shows wedges in a fan.
	func pane(ring: PackedVector3Array, tint: Color, between := 3) -> void:
		var n := ring.size() / 4
		var rows: Array[PackedVector3Array] = []
		for k in n:
			rows.push_back(PackedVector3Array([ring[n - 1 - k], ring[n + k]]))
		for k in range(1, between + 1):
			var t := k / (between + 1.0)
			rows.push_back(PackedVector3Array([ring[0].lerp(ring[-1], t), ring[n * 2 - 1].lerp(ring[n * 2], t)]))
		for k in n:
			rows.push_back(PackedVector3Array([ring[n * 4 - 1 - k], ring[n * 2 + k]]))
		cover(rows, tint)

	# A soft change of colour over all that was drawn from `first` on, from the middle of a glass to its rim.
	func glow(first: int, middle: Vector3, reach: float, inner: Color, outer: Color) -> void:
		for i in range(first, _colors.size()):
			_colors[i] = inner.lerp(outer, smoothstep(0, reach, _points[i].distance_to(frame * middle)))

	# A bar with a section of its own, rounded off at both ends.
	func bar(path: PackedVector3Array, section: PackedVector2Array, up: Vector3, end: float, tint: Color) -> void:
		var frames := _frames(path, up)
		var last := path.size() - 1
		var rings: Array[PackedVector3Array] = []
		for j in range(1 - CAP.size(), last + CAP.size()):
			var k := clampi(j, 0, last)
			var cap := CAP[absi(j - k)]
			var ring := PackedVector3Array()
			for q in section:
				ring.push_back(path[k] + frames[k] * Vector3(q.x * cap.x, q.y * cap.x, signi(j - k) * cap.y * end))
			rings.push_back(ring)
		var tints := PackedColorArray()
		tints.resize(rings.size())
		tints.fill(tint)
		skin(rings, tints)

	# A cushion, its front towards +z. A free one is closed behind.
	func cushion(size: Vector3, puff: float, tint: Color, steps := 2, free := false) -> void:
		var d := size.z * .5
		var half := minf(size.x, size.y) * .5
		var layers := [tint, Vector2(0, -d)]
		if free:
			layers = [tint, Vector2(half, -d), Vector2(puff * .6, -d + puff * .05), Vector2(0, -d + puff * .85)]
		layers += [Vector2(0, d - puff), Vector2(puff * .25, d - puff * .35), Vector2(puff * .95, d + puff * .02), Vector2(half, d + puff * .22)]
		slab(Vector2(size.x, size.y), minf(puff * 1.5, half), layers, steps)

	# Upholstery in soft pleats, darker down in the seams. `over` is the round edge of a cushion: they roll over it at +y.
	func pleats(size: Vector2, count: int, puff: float, tint: Color, over := 0.0) -> void:
		var end := size.y * .5
		var up := Vector2(0, 1)
		# Each stop is (place along the pleats, height), the way that the stuffing pushes there, and how much of it there is.
		var stops := [[Vector2(-end, 0), up, -.4], [Vector2(-end + size.y * .045, 0), up, 1.]]
		if over > 0:
			for i in 4:
				var out := up.rotated(-PI / 6 * i)
				stops.push_back([Vector2(end - over, -over) + out * over, out, 1.])
			stops += [[Vector2(end, -over * 1.6), Vector2.RIGHT, 1.], [Vector2(end, -over * 2), Vector2.RIGHT, -.4]]
		else:
			stops += [[Vector2(end - size.y * .045, 0), up, 1.], [Vector2(end, 0), up, -.4]]
		var rows: Array[PackedVector3Array] = []
		for stop: Array in stops:
			var row := PackedVector3Array()
			for i in count * 4 + 1:
				var p: Vector2 = stop[0] + stop[1] * stop[2] * puff * [.12, .80, 1., .80][i % 4]
				row.push_back(Vector3((i / (count * 4.) - .5) * size.x, p.x, p.y))
			rows.push_back(row)
		var first := _colors.size()
		cover(rows, tint)
		for i in range(first, _colors.size()):
			if (i - first) % (count * 4 + 1) % 4 == 0:
				_colors[i] = tint.darkened(.42)

	# A flat mark on a plate that looks towards +z.
	func dash(at: Vector3, size: Vector2, tint: Color) -> void:
		var x := Vector3.RIGHT * size.x * .5
		var y := Vector3.UP * size.y * .5
		face(at - x - y, at + x - y, at + x + y, tint, at - x + y)

	# A pillar with soft edges. Its sizes run across the car and along it.
	func post(from: Vector3, to: Vector3, low: Vector2, high: Vector2, tint: Color, radius := .022, steps := 2) -> void:
		var up := from.direction_to(to)
		var across := (Vector3.RIGHT - up * up.x).normalized()
		put(Basis(across, up.cross(across), up), from)
		var rings: Array[PackedVector3Array] = []
		for end: Array in [[low, 0.], [high, from.distance_to(to)]]:
			var ring := PackedVector3Array()
			for p in plate(end[0], radius, steps):
				ring.push_back(Vector3(p.x, p.y, end[1]))
			rings.push_back(ring)
		skin(rings, PackedColorArray([tint, tint]))
		put()


# The body of a car below its windows, nose towards -Z: every panel is pressed and has a gap round it. `s` is the way
# round the skin from the middle of a side: over zero to the nose, round the corner and on across the front, and under
# zero to the tail. So one line of numbers describes any panel.
class Hull extends Sheet:
	var long := 2.155                      # half the length of the skin, without the bumpers
	var half := .89                        # half its width
	var corner := .13                      # the radius of its corners, seen from above
	var axle := Vector2(1.39, .322)        # the middle of a wheel: along the car, and up
	var reach := Vector2(.385, .355)       # the opening round it: half as wide, and how high over the middle
	var inboard := .655                    # how deep the opening is
	var foot := .245                       # the lower edge in front of the wheels and behind them
	var sill := .305                       # and of the doors
	var knee := .69                        # above the wheels
	var seam := .700                       # under a strip of trim: above it a panel needs few points
	var belt := .880                       # the foot of the windows
	# How far the skin draws in at each height: under at the sill, a crease along the shoulder, and over to the bonnet.
	var section: Array[Vector2] = [Vector2(.245, .050), Vector2(.305, .014), Vector2(.42, .003), Vector2(.60, 0), Vector2(.69, .002),
			Vector2(.722, .012), Vector2(.80, .020), Vector2(.845, .032), Vector2(.868, .054), Vector2(.880, .090)]
	var skirt: Array = [.305, .42, .700]      # the rows of a panel up to the seam, and from there on
	var shoulder: Array = [.700, .73, .80, .845, .868, .880]
	# The edge of a wheel arch, from the inside: how far out from the opening, and how far off the skin.
	var flare: Array[Vector2] = [Vector2(0, -.015), Vector2(.002, .0075), Vector2(.008, .0085), Vector2(.018, -.0040)]
	var arcs := 20                         # steps round a wheel, and round a corner
	var bends := 6
	var hood := Vector2(1.07, .62)         # how long the crown of the bonnet is, and that of the boot
	var hems := 1                          # how many rows of points press() adds round a panel
	var slit := .0055                      # the gap beside a door, and half of the one across the nose
	var rip := .0025
	var coat: Color
	var sunk: Color                        # the same paint down in a gap
	var dark: Color
	var bright: Color
	var rubber: Color

	func at(side: int, s: float, y: float) -> Vector3:
		var inset := section[-1].y
		for i in range(1, section.size()):
			if y < section[i].x:
				inset = remap(maxf(y, section[0].x), section[i - 1].x, section[i].x, section[i - 1].y, section[i].y)
				break
		var past := absf(s) - long + corner
		var p := Vector2(half - corner - maxf(0, past - corner * PI / 2), minf(absf(s), long - corner))
		p += Vector2.from_angle(clampf(past / corner, 0, PI / 2)) * (corner - inset)
		return Vector3(side * p.x * (1 - .022 * pow(p.y / long, 2)), y, -signf(s) * p.y * (1 - .012 * pow(p.x / half, 2)))

	# The place on the skin of the nose that lies `x` from the middle.
	func nose(x: float) -> float:
		return long + corner * (PI / 2 - 2) + half - x

	# Every column is (place at its foot, height of its foot, place over the knee), from the tail to the nose. The edge of
	# a door is straight. Over an arch the skin starts upright, or it would fold over the opening.
	func panel_of(side: int, columns: Array, heights: Array, tint: Color, foot_turns := true, head_turns := true, arch := false) -> void:
		var rows: Array[PackedVector3Array] = []
		for level: float in heights:
			var row := PackedVector3Array()
			for c: Vector3 in columns:
				var y := level if level >= knee else remap(level, heights[0], knee, c.y, knee)
				var up := clampf((y - c.y) / (knee - c.y), 0, 1)
				row.push_back(at(side, lerpf(c.x, c.z, up * up if arch and c.y != sill else up), y))
			if side < 0:
				row.reverse()
			rows.push_back(row)
		var first := _points.size()
		press(rows, tint, foot_turns, head_turns)
		if not foot_turns:
			_share(side, columns, heights[0], first + hems)
		if not head_turns:
			_share(side, columns, heights[-1], _points.size() - columns.size() - hems)

	# Where one panel goes on in the next, both take the light of the skin itself along that row, or a crease would show.
	func _share(side: int, columns: Array, y: float, first: int) -> void:
		for i in columns.size():
			var s: float = columns[i if side > 0 else -1 - i].z
			var along := at(side, s + .004, y) - at(side, s - .004, y)
			var up := at(side, s, y + .012) - at(side, s, y - .012)
			_normals[first + i] = (frame.basis * along.cross(up) * side).normalized()

	# How far the skin of the nose lies behind its middle, `x` to the side.
	func _sag(x: float) -> float:
		var over := clampf((absf(x) / .978 - half + corner) / corner, 0, .95)
		return long - (long - corner + corner * sqrt(1 - over * over)) * (1 - .012 * pow(x / half, 2))

	# Lamps follow the corner of the car: bend back what was drawn from `first` on.
	func wrap(first: int) -> void:
		var home := base.affine_inverse()
		for i in range(first, _points.size()):
			var p := home * _points[i]
			var n := home.basis * _normals[i]
			n.x += signf(p.z) * (_sag(p.x + .002) - _sag(p.x - .002)) / .004 * n.z
			p.z -= signf(p.z) * _sag(p.x)
			_points[i] = base * p
			_normals[i] = (base.basis * n).normalized()

	# A panel from its lower edge to the windows.
	func side_of(side: int, columns: Array, from: float, arch := false) -> void:
		panel_of(side, columns, [from] + skirt.slice(1), coat, true, false, arch)
		var few := []
		for c: Vector3 in columns:
			if few.is_empty() or absf(c.z) > long - corner - .01 or c.z - few[-1].z > .16:
				few.push_back(c)
		if few[-1] != columns[-1]:
			few.push_back(columns[-1])
		panel_of(side, few, shoulder, coat, false)

	# The opening for a wheel, from its middle. Its sides run down to the lower edge.
	func opening() -> PackedVector2Array:
		var line := PackedVector2Array([Vector2(-reach.x - .004, foot)])
		for i in arcs + 1:
			line.push_back(Vector2(-cos(PI * i / arcs) * reach.x, axle.y + sin(PI * i / arcs) * reach.y))
		line.push_back(Vector2(reach.x + .004, foot))
		return line

	# From the edge of a door over the wheel and round the corner of the car.
	func wing(low: float, high: float, end: float) -> Array:
		var line := [Vector3(low, sill, high), Vector3(low + .012, sill, high + .012)]
		var arch := opening()
		for i in arch.size():
			# The skin ends a few millimetres outside the opening, under the flare.
			var q := Vector2(0, axle.y) + (arch[i] - Vector2(0, axle.y)) * 1.012
			line.push_back(Vector3(axle.x + q.x, maxf(q.y, sill + .0005 if q.x < 0 else foot),
					axle.x + lerpf(maxf(-reach.x - .045, high - axle.x + .02), reach.x + .045, float(i) / (arch.size() - 1))))
		var start := long - corner
		line.push_back(Vector3((axle.x + reach.x + start) * .5, foot, (axle.x + reach.x + .045 + start) * .5))
		for i in bends + 1:
			var s := start + corner * PI / 2 * i / bends
			line.push_back(Vector3(s, foot, s))
		if end > line[-1].x + .02:
			line.push_back(Vector3(end, foot, end))
		return line

	# The same panel at the other end of the car.
	func behind(line: Array) -> Array:
		var back := line.map(func(c: Vector3) -> Vector3: return Vector3(-c.x, c.y, -c.z))
		back.reverse()
		return back

	# Across the middle of the nose, from right to left.
	func across(span: float) -> Array:
		return [1., .5, 0., -.5, -1.].map(func(part: float) -> Vector3: return Vector3(nose(part * span), foot, nose(part * span)))

	# A door has round lower corners. Each edge is (place at its foot, place over the knee).
	func leaf(from: Vector2, to: Vector2) -> Array:
		var line := []
		var round_off := [Vector2(0, .022), Vector2(.006, .007), Vector2(.021, 0)]
		for c: Vector2 in round_off:
			line.push_back(Vector3(from.x + c.x, sill + c.y, from.y + c.x))
		line.push_back(Vector3((from.x + to.x) * .5, sill, (from.y + to.y) * .5))
		round_off.reverse()
		for c: Vector2 in round_off:
			line.push_back(Vector3(to.x - c.x, sill + c.y, to.y - c.x))
		return line

	# The bonnet, the boot and the strips between them and the windows share one gentle crown: its height, `part` of the way
	# from the middle to the edge.
	func crown(part: float, z: float) -> float:
		var run := hood.x if z < 0 else hood.y
		var along := clampf((absf(z) - long + section[-1].y + .008 + run) / run, 0, 1)
		return belt + (1 - part * part) * (.004 * (1 - along) + .012 * sin(PI * along))

	# The lines run from the back of the car to the front.
	func deck(lines: Array, ridge := 0.0) -> void:
		var rim := half - section[-1].y - .008
		var tip := long - section[-1].y - .008
		var rows: Array[PackedVector3Array] = []
		for z: float in lines:
			var along := clampf((absf(z) - tip + 1.07) / 1.07, 0, 1)
			var near := minf(1, maxf(0, .037 - tip + absf(z)) / .037)
			var row := PackedVector3Array()
			for part: float in ([-1, -.86, -.60, -.50, -.25, 0, .25, .50, .60, .86, 1] if ridge > 0 else [-1, -.75, 0, .75, 1]):
				var x := part * (rim - .037 + .037 * sqrt(1 - near * near))
				var y := crown(part, z)
				y += ridge * smoothstep(.62, .48, absf(part)) * smoothstep(1, .8, along) * smoothstep(0, .2, along)
				row.push_back(Vector3(x * (1 - .022 * pow(z / long, 2)), y, z * (1 - .012 * pow(x / half, 2))))
			rows.push_back(row)
		press(rows, coat)

	# The dark bottom of a gap between two panels, a finger under the skin.
	func gap(side: int, low: float, high: float) -> void:
		var rows: Array[PackedVector3Array] = []
		for y: float in [sill if absf(low) < long - corner else foot, .42, knee, lerpf(knee, belt, .5), belt - .018, belt - .006]:
			var row := PackedVector3Array()
			for step: int in [-1, 1]:
				var s := lerpf(low, high, clampf((y - sill) / (knee - sill), 0, 1)) + step * .02
				row.push_back(at(side, s, y) - (Vector3(side * .013, 0, 0) if absf(s) < long - corner else Vector3(0, 0, -.013 * signf(s))))
			if side < 0:
				row.reverse()
			rows.push_back(row)
		cover(rows, sunk)

	# The edge of a wheel arch flares out. It runs down past the end of the sill, and its feet are closed. Behind it a dark
	# tub keeps the road out of the car.
	func housing(side: int, ahead: int) -> void:
		var arch := opening()
		arch.insert(1, Vector2(-reach.x - .002, sill))      # the skin has a fold there
		arch.insert(arch.size() - 1, Vector2(reach.x + .002, sill))
		if side * ahead < 0:
			arch.reverse()
		var rim: Array[PackedVector3Array] = []
		for step in flare:
			var row := PackedVector3Array()
			for q in arch:
				var p := q + Vector2(q.x, maxf(0, q.y - axle.y)).normalized() * step.x
				row.push_back(at(side, ahead * (axle.x + p.x), p.y) + Vector3(side * step.y, 0, 0))
			row.insert(0, row[0] - Vector3(side * .02, 0, 0))
			row.push_back(row[-1] - Vector3(side * .02, 0, 0))
			rim.push_back(row)
		cover(rim, coat)
		var tub: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
		var out := Vector3(side, 1, -ahead)
		for q in arch:
			var up := q.y - axle.y
			tub[0].push_back(Vector3(inboard, foot, axle.x + q.x * .7) * out)
			tub[1].push_back(Vector3(inboard, maxf(foot, axle.y + up * 1.04), axle.x + q.x * 1.04) * out)
			tub[2].push_back(at(side, ahead * (axle.x + q.x * 1.02), maxf(foot, axle.y + up * 1.02)) - Vector3(side * .007, 0, 0))
		cover(tub, rubber)

	# All panels below the windows. Doors are [edge towards the tail, edge towards the nose], each (foot, over the knee).
	func shell(doors: Array, join: float) -> void:
		var end := nose(join)
		var first: Array = doors[0]
		var last: Array = doors[-1]
		for side: int in [-1, 1]:
			side_of(side, wing(last[1].x + slit, last[1].y + slit, end - rip), sill, true)
			side_of(side, behind(wing(-first[0].x + slit, -first[0].y + slit, end - rip)), sill, true)
			for door: Array in doors:
				side_of(side, leaf(door[0], door[1]), sill)
				gap(side, door[1].x + .003, door[1].y + .003)
			gap(side, first[0].x - .003, first[0].y - .003)
			gap(side, end, end)
			gap(side, -end, -end)
			var run := axle.x - reach.x - .006
			panel_of(side, [-run, -run * .5, 0., run * .5, run].map(func(s: float) -> Vector3: return Vector3(s, foot, s)), [foot, foot + .025, sill - .007], sunk)
			for ahead: int in [-1, 1]:
				housing(side, ahead)
		for line: Array in [across(join - rip), behind(across(join - rip))]:
			panel_of(1, line, [foot] + skirt.slice(1) + shoulder.slice(1), coat)

	# A strip of trim along the skin. Its edges and its ends run down to the paint.
	func strip(side: int, from: float, to: float, y: float, size: Vector2, tint: Color) -> void:
		var stops := [from, from + .008]
		var steps := maxi(1, ceili((to - from) / .28))
		for i in range(1, steps):
			stops.push_back(lerpf(from, to, float(i) / steps))
		stops += [to - .008, to]
		if side < 0:
			stops.reverse()
		var rows: Array[PackedVector3Array] = []
		for across: Vector2 in [Vector2(-.5, 0), Vector2(-.3, .5), Vector2(.3, .5), Vector2(.5, 0)]:
			var row := PackedVector3Array()
			for s: float in stops:
				row.push_back(at(side, s, y + across.x * size.x) + Vector3(side * (0. if s == from or s == to else across.y * size.y) - side * .001, 0, 0))
			rows.push_back(row)
		cover(rows, tint)

	# A pull handle on two feet, and its lock behind it.
	func handle(side: int, s: float, y: float) -> void:
		var here := at(1, s, y)
		var out := Vector3(side, 1, 1)
		var path := Sheet.bend([(here + Vector3(-.010, 0, -.080)) * out, (here + Vector3(.023, 0, -.066)) * out, (here + Vector3(.023, 0, .066)) * out,
				(here + Vector3(-.010, 0, .080)) * out], .020, 1.6 / bends)
		sweep(path, [bright, Vector2(.0165, 0), Vector2(.0165, Sheet.length(path))], bends + 2, Vector2(1, .52), Vector3.UP)
		turn((here + Vector3(-.004, 0, .112)) * out, Vector3(side, 0, 0), [bright, Vector2(.0125, .002), Vector2(.0110, .0075),
				dark, Vector2(0, .0070)], bends * 2)

	# The way round an end of the car, for its bumper. `plan` is (half its width, how far out it is in the middle).
	func bow(end: int, y: float, plan: Vector2, from: float, radius := .115, steps := 5) -> PackedVector3Array:
		var right := [Vector2(plan.x, from)]
		for i in steps + 1:
			right.push_back(plan - Vector2.ONE * radius + Vector2.from_angle(PI / 2 * i / steps) * radius)
		right += [Vector2(plan.x * .5, plan.y)]
		var path := PackedVector3Array()
		for i in right.size() * 2 + 1:
			var k := mini(i, right.size() * 2 - i)
			var p: Vector2 = right[k] if k < right.size() else Vector2(0, plan.y)
			path.push_back(Vector3(p.x if i <= right.size() else -p.x, y, end * (p.y - .022 * pow(p.x / half, 2))))
		return path

	# A number plate in its holder, drawn towards +z: a pressed rim, two bolts, and bars where the number would be.
	func number_plate(size: Vector2, tint: Color, ink: Color, bars: Array) -> void:
		slab(size, .012, [dark, Vector2(0, -.02), Vector2(0, .0050), Vector2(.0085, .0070), tint, Vector2(.0095, .0090),
				Vector2(.0125, .0104), Vector2(size.y * .5, .0092)], 2)
		for i in bars.size():
			dash(Vector3((i - (bars.size() - 1) * .5) * size.x * .125, -.002, .0116), Vector2(size.x * .062, size.y * bars[i]), ink)
		for side: int in [-1, 1]:
			turn(Vector3(side * size.x * .41, 0, .0085), Vector3.BACK, [bright, Vector2(.0065, 0), Vector2(.0050, .0040), Vector2(0, .0050)], 8)


func _part(mesh: PrimitiveMesh, at: Vector3, colour: String, rotation := Vector3.ZERO) -> void:
	var arrays := mesh.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var basis := Basis.from_euler(rotation)
	var tint := _tint(colour)
	for i in arrays[Mesh.ARRAY_INDEX]:
		_batch.set_color(tint)
		_batch.set_normal(basis * normals[i])
		_batch.add_vertex(at + basis * vertices[i])


func _tint(colour: String) -> Color:
	var tint := Color(colour).srgb_to_linear()
	if colour in soft:
		tint.a = .2
	elif colour == STEEL:
		tint.a = .05     # bright metal mirrors the road and the sky
	return tint


func _box(x: float, y: float, z: float, w: float, h: float, d: float, colour: String,
		angle := 0.0, roll := 0.0) -> void:
	var thin := minf(w, minf(h, d))
	if thin < .03:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(w, h, d)
		_part(mesh, Vector3(x, y, z), colour, Vector3(angle, 0, roll))
		return
	# Pressed steel has no sharp edges. Every corner is cut, and each point keeps the normal of its own
	# side, so the light rolls round the cut.
	var basis := Basis.from_euler(Vector3(angle, 0, roll))
	var half := Vector3(w, h, d) * .5
	var cut := minf(.012, thin * .2)
	var tint := _tint(colour)
	if _bevel.is_empty():
		_bevel = _bevels()
	for i in _bevel:
		_batch.set_color(tint)
		_batch.set_normal(basis * _side(i))
		_batch.add_vertex(Vector3(x, y, z) + basis * _point(i, half, cut))


# A cut box has 24 points: corner * 3 + the axis of the side it lies on. A corner's bits are its x, y and z.
static func _side(i: int) -> Vector3:
	var n := Vector3.ZERO
	n[i % 3] = 1.0 if (i / 3) >> (i % 3) & 1 else -1.0
	return n


static func _point(i: int, half: Vector3, cut: float) -> Vector3:
	var p := half - Vector3.ONE * cut
	p[i % 3] += cut
	for k in 3:
		if not (i / 3) >> k & 1:
			p[k] = -p[k]
	return p


static func _bevels() -> PackedInt32Array:
	var flat: Array[Array] = []
	for k in 3:
		var i := 1 << (k + 1) % 3
		var j := 1 << (k + 2) % 3
		for s in 2:
			var c := s << k
			flat.append([c * 3 + k, (c | i) * 3 + k, (c | i | j) * 3 + k, (c | j) * 3 + k])
			for t in 2:   # the cut along k, between the sides across the other two
				var low := s * i | t * j
				var high := low | 1 << k
				flat.append([low * 3 + (k + 1) % 3, high * 3 + (k + 1) % 3, high * 3 + (k + 2) % 3, low * 3 + (k + 2) % 3])
	for c in 8:
		flat.append([c * 3, c * 3 + 1, c * 3 + 2])
	var made := PackedInt32Array()
	for points in flat:
		for n in range(1, points.size() - 1):
			var a := _point(points[0], Vector3.ONE, .2)
			var b := _point(points[n], Vector3.ONE, .2)
			var c := _point(points[n + 1], Vector3.ONE, .2)
			var out := (c - a).cross(b - a).dot(a + b + c) > 0   # seen from outside, the points run clockwise
			made.append_array([points[0], points[n], points[n + 1]] if out else [points[0], points[n + 1], points[n]])
	return made


# The boxes in the batch and what `drawn` holds become one mesh.
func _finish(parent: Node3D, title: String, mat: Material, drawn: Sheet) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	_batch.index()
	_batch.append_from(drawn.mesh_with(null), 0, Transform3D.IDENTITY)
	part.mesh = _batch.commit()
	part.material_override = mat
	parent.add_child(part)
	_batch.clear()
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	return part


# The paint and the tyres. The town's weather settles on both (town/seasons/landscape.gd).
func finishes() -> Array[ShaderMaterial]:
	for paint: ShaderMaterial in [_material, _tyres]:
		paint.shader = FINISH
		paint.set_shader_parameter("srgb", false)
	_tyres.set_shader_parameter("tyre", true)
	return [_material, _tyres]


func build(parent: Node3D) -> void:
	finishes()
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	sprung = Node3D.new()
	sprung.name = "Sprung"
	parent.add_child(sprung)
	var b := _paints(Hull.new())
	_shell(b)
	_greenhouse(b)
	_face(b)
	_finish(sprung, "Coachwork", _material, b)
	var inside := _paints(Hull.new())
	_cabin(inside)
	_instruments(inside)
	_finish(sprung, "Cabin", _material, inside).visibility_range_end = 70
	_windows(sprung)
	_controls(sprung)
	for z: float in [-1.39,1.39]:
		for side: int in [-1,1]:
			_wheel(parent,side,z)


func _paints(b: Hull) -> Hull:
	b.coat = _tint(PAINT)
	b.sunk = _tint(EDGE)
	b.dark = _tint(INK)
	b.bright = _tint(STEEL)
	b.rubber = Color(b.dark, .8)
	return b


func _shell(b: Hull) -> void:
	# Underneath, and dark behind every gap. Narrow the chassis at the axles for tyre clearance.
	_box(0,.285,0,1.29,.20,4.08,INK)
	_box(0,.317,0,1.70,.05,1.95,EDGE)
	_box(0,.862,-.965,1.54,.012,.10,INK)      # and between the windscreen and the dash
	for end: int in [-1,1]:
		_box(0,.55,end*.985,1.58,.58,.06,INK)
		_box(0,.851,end*1.53,1.60,.008,1.04,INK)
		_box(end*.32,.168,0,.097,.071,3.45,INK)
	b.shell([[Vector2(-.956, -1.061), Vector2(-.2525, -.2525)], [Vector2(-.2475, -.2475), Vector2(.765, .765)]], .632)
	b.deck([-1.075, -1.15, -1.3, -1.5, -1.7, -1.88, -2.0, -2.033, -2.045, -2.053, -2.057], .008)
	b.deck([-.985, -1.02, -1.067])
	b.deck([2.057, 2.053, 2.045, 2.033, 1.98, 1.85, 1.7, 1.607])
	b.deck([1.599, 1.55, 1.50])
	for side: int in [-1,1]:
		var out := Vector3(side,1,1)
		b.strip(side, -1.985, -1.066, .700, Vector2(.026, .014), _tint(CREAM))
		b.strip(side, -1.054, -.258, .700, Vector2(.026, .014), _tint(CREAM))
		b.strip(side, -.242, .758, .700, Vector2(.026, .014), _tint(CREAM))
		b.strip(side, .777, 1.985, .700, Vector2(.026, .014), _tint(CREAM))
		b.handle(side, -.10, .774)
		b.handle(side, -.89, .774)
		# A mirror on its arm.
		var arm := Sheet.flow([Vector3(.842,.872,-.690)*out, Vector3(.885,.912,-.690)*out, Vector3(.950,.965,-.690)*out], 3)
		b.sweep(arm, [b.dark, Vector2(.026,.004), Vector2(.018,.028), Vector2(.0130,Sheet.length(arm))], 10, Vector2(1,.7), Vector3.BACK)
		b.put(Basis.IDENTITY, Vector3(side*1.0,.990,-.688))
		b.slab(Vector2(.187,.108), .050, [b.coat, Vector2(.054,-.0415), Vector2(.031,-.0405), Vector2(.014,-.0315), Vector2(.003,-.0140),
				Vector2(0,.004), Vector2(0,.026), b.dark, Vector2(.0045,.0335), Vector2(.0100,.0312), Color(_tint(BLUE), .05),
				Vector2(.0100,.0312), Vector2(.054,.0312)], 5)
		b.put()
	# The flap over the filler cap.
	b.turn(b.at(1,-1.72,.786)-Vector3(.005,0,0), Vector3(1,.13,0), [b.sunk, Vector2(.0535,.0050), Vector2(.0490,.0058), b.coat,
			Vector2(.0480,.0040), Vector2(.0465,.0100), Vector2(.0420,.0120), Vector2(0,.0130)], 22)
	# Slots that let air into the cabin.
	for i in 7:
		for side: int in [-1,1]:
			var x := .20+i*.052
			b.put(TO_SKY, Vector3(side*x,b.crown(x/.79,-1.041),-1.041*(1-.012*pow(x/b.half,2))))
			b.slab(Vector2(.038,.028), .014, [b.coat, Vector2(0,-.0020), Vector2(.0018,.0026), Vector2(.0046,.0012), b.dark,
					Vector2(.014,.0008)], 3)
	b.put()


# The roof on its pillars, and the seals round the windscreen and the rear window.
func _greenhouse(b: Hull) -> void:
	b.put(TO_SKY, Vector3(0,0,.262))
	b.slab(Vector2(1.69,1.79), .13, [b.coat, Vector2(.055,1.416), Vector2(.006,1.4165), Vector2(0,1.4220), Vector2(0,1.4300), Vector2(.006,1.4430),
			Vector2(.021,1.4600), Vector2(.052,1.4745), Vector2(.12,1.4850), Vector2(.30,1.4912), Vector2(.845,1.4940)], 6)
	b.put()
	# The gutter runs all the way round, and under it a painted rail closes the roof over the glass.
	b.put(TO_SKY, Vector3(0,0,.262))
	b.slab(Vector2(1.69,1.79), .13, [b.bright, Vector2(.003,1.4212), Vector2(-.0050,1.4236), Vector2(-.0062,1.4270), Vector2(-.0050,1.4304),
			Vector2(.003,1.4328)], 6)
	b.put(TO_ROAD, Vector3(0,0,.258))
	b.slab(Vector2(1.646,1.710), .07, [b.coat, Vector2(0,-1.424), Vector2(0,-1.3815), Vector2(.0065,-1.3740), Vector2(.0285,-1.3740),
			Vector2(.0350,-1.3815), Vector2(.0350,-1.424)], 5)
	b.put()
	for side: int in [-1,1]:
		var out := Vector3(side,1,1)
		b.post(Vector3(.798,.845,-1.047)*out, Vector3(.787,1.430,-.560)*out, Vector2(.058,.078), Vector2(.054,.062), b.coat, .024, 3)
		b.post(Vector3(.802,.884,.254)*out, Vector3(.795,1.430,.254)*out, Vector2(.050,.084), Vector2(.050,.076), b.dark, .018)
		b.post(Vector3(.794,.840,1.560)*out, Vector3(.785,1.432,1.062)*out, Vector2(.062,.150), Vector2(.058,.112), b.coat, .024, 3)
		b.rod(Vector3(.812,.882,1.066)*out, Vector3(.806,1.430,1.066)*out, .0085, b.dark, 10)
		# The strip under the side windows runs into the pillars.
		b.pipe(Sheet.bend([Vector3(.802,.8835,-1.000)*out, Vector3(.8265,.8835,-.968)*out, Vector3(.8245,.8835,1.448)*out, Vector3(.800,.8835,1.480)*out],
				.03, .3), .0068, .0068, b.bright, 8)
	for i in 2:
		b.inlay(_corners(b, i, 0), 0, [b.rubber, Vector3(0,-.014,.010), Vector3(.001,.0070,.010), b.bright, Vector3(.0085,.0115,.045),
				Vector3(.0160,.0095,.038), b.rubber, Vector3(.0240,.0040,.030), Vector3(.0250,-.010,.029)], 6, false)
	b.put()


# The corners of a screen, `inset` from the edge of its seal, from the lower left on as seen from outside.
func _corners(b: Sheet, i: int, inset: float) -> Array:
	var foot: Vector2 = SCREENS[i][3] + Vector2(-inset, inset)
	var head: Vector2 = SCREENS[i][4] - Vector2(inset, inset)
	b.put(Basis(Vector3.RIGHT, SCREENS[i][1]) * SCREENS[i][2], SCREENS[i][0])
	return [Vector3(-foot.x, foot.y, 0), Vector3(foot.x, foot.y, 0), Vector3(head.x, head.y, 0), Vector3(-head.x, head.y, 0)]


# Nose and tail: lamps, grille, plates, bumpers, exhausts.
func _face(b: Hull) -> void:
	var cream := _tint(CREAM)
	var amber := _tint("ffb745")
	var red := _tint("ff5344")
	for side: int in [-1,1]:
		# Two round lamps share one bright housing.
		var first := b._points.size()
		b.put(TO_NOSE, Vector3(side*.632,.660,-2.150))
		b.slab(Vector2(.404,.204), .100, [b.bright, Vector2(0,-.03), Vector2(0,.042), Vector2(.0050,.0505), Vector2(.0150,.0500),
				b.dark, Vector2(.0175,.0330), Vector2(.102,.0330)], 8, 2)
		for dx: float in [-.09,.09]:
			b.turn(Vector3(dx,0,.030), Vector3.BACK, [b.bright, Vector2(.0860,0), Vector2(.0855,.0175), Vector2(.0810,.0225), Vector2(.0745,.0170)], 32)
			# The glass is a dome, lit from above.
			var glass := b._points.size()
			b.turn(Vector3(dx,0,.030), Vector3.BACK, [cream, Vector2(.0750,.0140), Vector2(.0685,.0255), Vector2(.0520,.0362), Vector2(.0280,.0425), Vector2(0,.0445)], 32)
			b.glow(glass, Vector3(dx,.026,.068), .098, cream.lerp(Color.WHITE,.55), cream.darkened(.42))
		b.wrap(first)
		b.put(Basis(Vector3.UP,side*-.40)*TO_NOSE, Vector3(side*.775,.511,-2.128))
		b.slab(Vector2(.150,.052), .020, [b.bright, Vector2(0,-.05), Vector2(0,.013), Vector2(.0050,.0170), amber, Vector2(.0070,.0150),
				Vector2(.0120,.0222), Vector2(.026,.0230)], 4)
		# The tail lamps.
		first = b._points.size()
		b.put(Basis.IDENTITY, Vector3(side*.633,.667,2.120))
		b.slab(Vector2(.418,.166), .042, [b.bright, Vector2(0,-.02), Vector2(0,.0580), Vector2(.0050,.0660), Vector2(.0140,.0655),
				_tint(EDGE), Vector2(.0170,.0560), red, Vector2(.0200,.0700), Vector2(.0260,.0785), Vector2(.0450,.0820), Vector2(.0830,.0820)], 5, 2)
		for x: float in [-.062,.062]:
			b.box(Vector3(x,0,.0800), Vector3(.0055,.108,.0070), red.darkened(.32))
		b.wrap(first)
		b.put()
		b.turn(Vector3(side*.56,.230,1.84), Vector3.BACK, [b.bright, Vector2(.036,0), Vector2(.036,.372), Vector2(.0395,.382),
				Vector2(.0345,.389), b.dark, Vector2(.0320,.300), Vector2(0,.300)], 14)
	# Four bars, set back in a bright frame, behind a round badge.
	b.put(TO_NOSE, Vector3(0,.681,-2.150))
	b.slab(Vector2(.800,.176), .040, [b.bright, Vector2(0,-.02), Vector2(0,.0420), Vector2(.0050,.0500), Vector2(.0140,.0495),
			b.dark, Vector2(.0165,.0100), Vector2(.088,.0100)], 5)
	for i in 4:
		var y := (i-1.5)*.0375
		b.sweep(PackedVector3Array([Vector3(-.386,y,.030),Vector3(.386,y,.030)]), [b.bright, Vector2(.0095,0), Vector2(.0095,.772)], 6, Vector2(1,1.25), Vector3.UP)
	b.turn(Vector3(0,.002,.020), Vector3.BACK, [b.bright, Vector2(.0480,0), Vector2(.0480,.0260), Vector2(.0440,.0320), Vector2(.0375,.0290),
			_tint(EDGE), Vector2(.0365,.0290), Vector2(.0260,.0330), Vector2(0,.0350)], 24)
	# The boot opens by its lock, under a lamp for the plate.
	b.put()
	b.turn(Vector3(0,.795,2.118), Vector3(0,.14,1), [b.bright, Vector2(.0210,0), Vector2(.0195,.0130), Vector2(.0120,.0140), b.dark, Vector2(0,.0125)], 14)
	b.put(Basis.IDENTITY, Vector3(0,.632,2.130))
	b.slab(Vector2(.300,.030), .014, [b.bright, Vector2(0,-.02), Vector2(0,.0300), Vector2(.0040,.0370), Vector2(.0150,.0400)], 3)
	for end: int in [-1,1]:
		b.put()
		var line := b.bow(end, .380, Vector2(.8850,2.2150), 1.905)
		b.bar(line, Sheet.plate(Vector2(.128,.062),.024,3), Vector3.UP, .026, b.bright)
		# Rubber let into the bumper all the way round.
		b.bar(b.bow(end, .380, Vector2(.9130,2.2430), 1.960, .143), PackedVector2Array([Vector2(.023,-.010), Vector2(.023,.010), Vector2(-.023,.010), Vector2(-.023,-.010)]), Vector3.UP, .010, b.rubber)
		b.put(TO_NOSE if end < 0 else Basis.IDENTITY, Vector3(0,.533,end*2.160))
		b.number_plate(Vector2(.380,.118), cream, _tint("556a8c"), [.50,.50,.50,.50,.50,.50])
	b.put()


func _cabin(b: Hull) -> void:
	var hide := _tint(VINYL)
	var pale := _tint(TAN)
	var chrome := b.bright
	_box(0,.36,0,1.60,.044,1.98,VINYL)
	b.put(TO_SKY, Vector3(0,.455,.11))
	b.cushion(Vector3(.20,1.42,.17), .05, b.dark)
	b.put(Basis.IDENTITY, Vector3(0,.605,-.764))
	b.cushion(Vector3(1.52,.43,.315), .04, hide)
	b.put(TO_ROAD, Vector3(0,1.4085,.258))
	b.cushion(Vector3(1.592,1.656,.022), .008, pale)
	var back := Basis(Vector3.RIGHT,RECLINE)*TO_NOSE
	# One front seat, and a copy of it.
	var seat := Sheet.new()
	seat.put(TO_SKY, Vector3(0,.455,.026))
	seat.cushion(Vector3(.622,.444,.150), .035, hide)
	seat.put(TO_SKY, Vector3(0,.556,.026))
	seat.cushion(Vector3(.606,.440,.066), .030, pale)
	seat.put(TO_SKY, Vector3(0,.5955,.0105))
	seat.pleats(Vector2(.50,.412), 6, .010, pale, .030)
	seat.put(back, Vector3(0,.791,.277))
	seat.cushion(Vector3(.65,.553,.119), .050, hide, 5, true)
	seat.put(back, Vector3(0,.790,.2060))
	seat.pleats(Vector2(.53,.401), 6, .020, pale)
	seat.put()
	for side: int in [-1,1]:
		seat.rod(Vector3(side*.09,1.04,.302), Vector3(side*.09,1.14,.312), .0075, chrome, 10)
	seat.put(back, Vector3(0,1.186,.325))
	seat.cushion(Vector3(.354,.188,.132), .052, pale, 5, true)
	for side: int in [-1,1]:
		b.put(Basis.IDENTITY, Vector3(side*.40,0,0))
		seat.stamp(b)
		# A sun visor on its rod.
		b.put(Basis(Vector3.RIGHT,.47), Vector3(side*.40,1.352,-.51))
		b.cushion(Vector3(.39,.102,.022), .010, hide, 3, true)
		b.put()
		b.rod(Vector3(side*.40-.185,1.398,-.488), Vector3(side*.40+.185,1.398,-.488), .0045, chrome)
		_lining(b, side, -.759, .241)
		_lining(b, side, .259, .985)
		_box(side*.796,.63,.25,.040,.52,.090,INK)     # closes the gap between the two doors
		b.put(Basis(Vector3.UP,-side*PI/2), Vector3(side*.790,.862,1.265))
		b.cushion(Vector3(.55,.045,.060), .014, hide)
	b.put(TO_SKY, Vector3(0,.505,.736))
	b.cushion(Vector3(1.53,.418,.238), .05, pale)
	b.put(back, Vector3(0,.928,.975))
	b.cushion(Vector3(1.48,.552,.166), .05, hide, 3, true)
	b.put(back, Vector3(0,.985,.880))
	b.pleats(Vector2(1.40,.300), 15, .020, pale)
	b.put(TO_SKY, Vector3(0,.868,1.29))
	b.cushion(Vector3(1.56,.50,.028), .010, hide)
	b.put()


# The inside of a door: a padded panel under a rail, with an arm rest, a pull and a winder.
func _lining(b: Hull, side: int, from: float, to: float) -> void:
	var inwards := Basis(Vector3.UP,-side*PI/2)
	var z := (from+to)*.5
	var long := to-from
	for pad: Array in [[Vector3(.800,.606,z),Vector3(long-.008,.46,.060),.016,TAN], [Vector3(.785,.860,z),Vector3(long-.008,.052,.072),.020,VINYL],
			[Vector3(.750,.738,z+.08),Vector3(long*.46,.070,.066),.028,VINYL,5], [Vector3(.767,.482,z),Vector3(long*.70,.150,.034),.014,VINYL]]:
		b.put(inwards, pad[0]*Vector3(side,1,1))
		b.cushion(pad[1], pad[2], _tint(pad[3]), 2 if pad.size() < 5 else pad[4])
	b.put()
	b.pipe(Sheet.bend([Vector3(side*.776,.800,z-.200),Vector3(side*.752,.800,z-.190),Vector3(side*.752,.800,z-.080),
			Vector3(side*.776,.800,z-.070)],.016,.5), .0065, .0065, b.bright, 6)
	b.turn(Vector3(side*.772,.640,z-.150), Vector3(-side,0,0), [b.bright,Vector2(.020,0),Vector2(.018,.006),Vector2(0,.012)], 12)
	b.rod(Vector3(side*.762,.640,z-.150), Vector3(side*.750,.572,z-.170), .0055, b.bright, 8)
	b.ball(Vector3(side*.744,.570,z-.170), Vector3(.012,.012,.012), b.dark, 8, 4)


# Everything within reach of the driver.
func _instruments(b: Hull) -> void:
	var hide := _tint(VINYL)
	var ink := b.dark
	var chrome := b.bright
	var cream := _tint(CREAM)
	# It ends behind the windscreen, which leans over it. The pad is a little paler than what lies in its shade, with a
	# line of stitches along its edge.
	var pad := Color(ink.lightened(.040), .2)
	b.put(Basis.IDENTITY, Vector3(0,.888,-.7443))
	b.cushion(Vector3(1.524,.152,.3615), .030, hide, 2, true)
	b.put(TO_SKY, Vector3(0,.960,-.734))
	b.cushion(Vector3(1.527,.356,.036), .016, pad, 3)
	for i in 44:
		b.dash(Vector3((i-21.5)*.034,-.153,.0190), Vector2(.015,.0024), _tint(TAN))
	b.put()
	b.rod(Vector3(-.750,.926,-.5535), Vector3(-.130,.926,-.5535), .0050, chrome, 8)
	# The speedometer in a hood of its own.
	b.put(TO_SKY, Vector3(-.40,.990,-.650))
	b.cushion(Vector3(.363,.200,.070), .034, ink, 3)
	b.put()
	b.turn(Vector3(-.40,.996,-.678), Vector3.BACK, [ink,Vector2(0,0),Vector2(.066,.004),Vector2(.0935,.050),
			Vector2(.0935,.185),Vector2(.0900,.193),Vector2(.0825,.184),Vector2(.0815,.166),
			chrome,Vector2(.0790,.1685),Vector2(.0750,.1620),ink.darkened(.4),Vector2(0,.1620)], 32)
	for i in 13:
		b.put(Basis(Vector3.FORWARD,-2.15+i*4.3/12), Vector3(-.40,.996,-.5148))
		b.dash(Vector3(0,.060,0), Vector2(.0045,.014 if i%2 == 0 else .009), cream)
	b.put()
	# The column behind the wheel, with the lever for the indicators.
	b.pipe(PackedVector3Array([Vector3(-.40,.790,-.584),Vector3(-.40,.836,-.450)]), .040, .034, ink, 16)
	b.pipe(Sheet.flow([Vector3(-.43,.835,-.462),Vector3(-.500,.862,-.448),Vector3(-.585,.892,-.430)],2), .0045, .0045, chrome, 8)
	b.ball(Vector3(-.590,.894,-.429), Vector3(.015,.010,.010), ink, 10, 6)
	# The radio.
	b.put(Basis.IDENTITY, Vector3(0,.887,-.514))
	b.slab(Vector2(.292,.199), .022, [ink,Vector2(.0995,-.06),Vector2(0,-.06),Vector2(0,.056),Vector2(.004,.064),Vector2(.011,.0675),Vector2(.0995,.0675)], 3)
	b.put(Basis.IDENTITY, Vector3(0,.924,-.514))
	b.slab(Vector2(.188,.060), .010, [chrome,Vector2(0,.062),Vector2(0,.0700),Vector2(.0025,.0725),Vector2(.0060,.0705),
			_tint("376265"),Vector2(.0065,.0690),Vector2(.030,.0690)], 2)
	for i in 11:
		b.dash(Vector3((i-5)*.014,0,.0698), Vector2(.0032,.024 if i%2 else .014), cream)
	b.dash(Vector3(.024,0,.0706), Vector2(.0024,.040), _tint("ff6540"))
	b.edge = .0025
	for i in 6:
		b.box(Vector3((i-2.5)*.036,-.060,.0720), Vector3(.030,.026,.018), chrome)
	b.edge = 0
	for side: int in [-1,1]:
		b.put()
		b.turn(Vector3(side*.120,.924,-.4465), Vector3.BACK, [ink,Vector2(.0225,.003),chrome,Vector2(.0190,.0045),
				Vector2(.0165,.0205),Vector2(0,.0215)], 20)
		b.put(Basis(Vector3.BACK, side*.5), Vector3(side*.120,.924,-.4465))
		b.dash(Vector3(0,.0095,.0222), Vector2(.0032,.0130), ink)
		# An air vent at each end.
		b.put(Basis.IDENTITY, Vector3(side*.655,.877,-.5575))
		b.slab(Vector2(.128,.066), .014, [chrome,Vector2(0,-.006),Vector2(0,.007),Vector2(.003,.0095),Vector2(.0065,.0070),
				ink,Vector2(.0070,.0010),Vector2(.033,.0010)], 2)
		for i in 4:
			b.box(Vector3(0,(i-1.5)*.0125,.0035), Vector3(.112,.0035,.006), ink.lightened(.05))
	# The glove box.
	b.put(Basis.IDENTITY, Vector3(.375,.888,-.5570))
	b.slab(Vector2(.360,.112), .018, [ink,Vector2(0,-.004),Vector2(0,.0035),hide,Vector2(.0035,.0035),Vector2(.0045,.0065),
			Vector2(.0085,.0085),Vector2(.056,.0095)], 3)
	b.slab(Vector2(.110,.021), .010, [chrome,Vector2(0,.006),Vector2(0,.0130),Vector2(.0025,.0155),Vector2(.0105,.0165)], 3)
	# The mirror between the sun visors.
	b.put()
	b.rod(Vector3(0,1.396,-.560), Vector3(0,1.312,-.594), .0085, ink, 10)
	b.put(Basis.IDENTITY, Vector3(0,1.292,-.592))
	b.cushion(Vector3(.271,.086,.036), .018, ink, 4, true)
	b.slab(Vector2(.250,.066), .022, [chrome,Vector2(0,.012),Vector2(0,.0245),Vector2(.0025,.0260),Color(_tint(BLUE),.05),
			Vector2(.0030,.0250),Vector2(.033,.0250)], 4)
	# Pedals with ribs, and the lever for the gears in its rubber boot.
	for pedal: Array in [[Vector3(-.337,.463,-.577),Vector2(.058,.132)],[Vector3(-.514,.470,-.567),Vector2(.112,.067)]]:
		b.put(Basis(Vector3.RIGHT,-.27), pedal[0])
		b.cushion(Vector3(pedal[1].x,pedal[1].y,.022), .009, ink)
		for i in 3:
			b.box(Vector3(0,(i-1)*pedal[1].y*.25,.012), Vector3(pedal[1].x*.7,.005,.005), b.rubber)
	b.put(TO_SKY, Vector3(0,.540,.140))
	b.cushion(Vector3(.172,.370,.092), .030, _tint(TAN))
	b.put()
	b.turn(Vector3(0,.538,-.108), Vector3(0,1,.24), [b.rubber,Vector2(.052,-.008),Vector2(.050,.008),Vector2(.034,.016),
			Vector2(.038,.024),Vector2(.026,.032),Vector2(.029,.040),Vector2(.012,.052)], 16)
	b.strut(Vector3(0,.575,-.099), Vector3(0,.700,-.069), .0075, chrome, 10)
	b.ball(Vector3(0,.716,-.065), Vector3(.025,.027,.025), ink, 14, 7)


# Clear glass, a little fuller towards the top. Two streaks of sky lean across it and fade out on every side. Corners run
# round it from the lower left, seen from outside. `gleam` is left out in front of the driver's eyes.
func _sheet_of_glass(b: Sheet, a: Vector3, c: Vector3, d: Vector3, e: Vector3, gleam := .15) -> void:
	b.face(a, c, d, Color.WHITE, e)
	var first := b._colors.size()-4
	for i in 4:
		b._colors[first+i] = Color(Color("8fd0f0"), .020 if i < 2 else (.070 if gleam > 0 else .035))
	if gleam <= 0:
		return
	var along := (c-a).normalized()
	var up := (e-a).slide(along)
	for streak: Vector2 in [Vector2(.38,.085),Vector2(.545,.030)]:
		var rows: Array[PackedVector3Array] = []
		for v: float in [.03,.30,.65,.97]:
			var middle := a.lerp(e,.5).lerp(c.lerp(d,.5),streak.x) + (up + along*up.length()*.5) * (v-.5)
			rows.push_back(PackedVector3Array([middle-along*streak.y,middle-along*streak.y*.55,middle+along*streak.y*.55,middle+along*streak.y]))
		first = b._colors.size()
		b.cover(rows, Color.WHITE)
		for i in 16:
			b._colors[first+i] = Color(Color.WHITE, gleam * [0.,1.,1.,0.][i%4] * [0.,.75,1.,0.][i/4])


func _windows(parent: Node3D) -> void:
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.vertex_color_use_as_albedo = true
	glass.vertex_color_is_srgb = true
	glass.roughness = .15
	var b := Sheet.new()
	for i in 2:
		var c := _corners(b, i, .012)
		_sheet_of_glass(b, c[0], c[1], c[2], c[3], i * .10)
	b.put()
	for side: int in [-1,1]:
		var out := Vector3(side,1,1)
		for pane: Array in [[.215,-.965,-.565,.215],[1.50,.295,.295,1.09]]:
			var line := [Vector3(.810,.885,pane[0])*out, Vector3(.810,.885,pane[1])*out, Vector3(.805,1.425,pane[2])*out, Vector3(.805,1.425,pane[3])*out]
			if side < 0:
				line = [line[1],line[0],line[3],line[2]]
			_sheet_of_glass(b, line[0], line[1], line[2], line[3])
	_finish(parent, "Glass", glass, b).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _controls(parent: Node3D) -> void:
	var ink := _tint(INK)
	var chrome := _tint(STEEL)
	var b := Hull.new()
	b.sweep(PackedVector3Array([Vector3(0,-.012,0),Vector3(0,.063,0)]), [_tint("ff6540"),Vector2(0,0),Vector2(.0038,.002),Vector2(.0014,.073),
			Vector2(0,.075)], 6, Vector2(1,.6), Vector3.RIGHT)
	b.turn(Vector3.ZERO, Vector3.BACK, [ink,Vector2(.011,-.004),Vector2(.011,.003),Vector2(.008,.005),Vector2(0,.0055)], 14)
	needle = _finish(parent,"Speed",_material,b)
	needle.position = Vector3(-.4,.996,-.508)
	needle.rotation.z = 2.15
	b = Hull.new()
	b.hoop(Vector3.ZERO, Vector3.BACK, .171, .0170, Color(ink.lightened(.030),.2), 48, 10)
	for way: Vector3 in [Vector3(-1,-.10,0).normalized(),Vector3(1,-.10,0).normalized(),Vector3.DOWN]:
		b.sweep(Sheet.flow([way*.045+Vector3.BACK*.004,way*.105+Vector3.FORWARD*.004,way*.163],2), [ink,Vector2(.027,0),Vector2(.0175,.035),
				Vector2(.0150,.080),Vector2(.0195,.120)], 10, Vector2(1,.42), way.cross(Vector3.BACK))
	var stem := [ink,Vector2(.030,-.105),Vector2(.034,-.040)]
	if parent == sprung:   # the column stands still while the wheel turns. The film's cars move their wheel, so there it stays on it
		var still := Hull.new()
		still.turn(Vector3.ZERO, Vector3.BACK, stem, 28)
		var column := _finish(parent,"Column",_material,still)
		column.position = Vector3(-.4,.87,-.35)
		column.rotation.x = -.33
		stem = [ink,Vector2(.034,-.040)]
	b.turn(Vector3.ZERO, Vector3.BACK, stem + [Vector2(.054,-.026),_tint(VINYL),
			Vector2(.0675,-.010),Vector2(.0675,.008),Vector2(.0600,.0220),Vector2(.0480,.0290),chrome,Vector2(.0425,.0345),
			Vector2(.0385,.0370),Vector2(.0330,.0355),Vector2(0,.0385)], 28)
	steering = _finish(parent,"Steering",_material,b)
	steering.position = Vector3(-.4,.87,-.35)
	steering.rotation.x = -.33


# A wheel turned on a lathe, its outside towards +x: tread, round shoulders and a pale wall, then a bright rim with eight
# slots, five nuts and a cap.
func _wheel_mesh(side: int) -> ArrayMesh:
	var b := Hull.new()
	var ink := _tint(INK)
	var chrome := _tint(STEEL)
	b.put(Basis(Vector3.UP, 0. if side > 0 else PI))
	b.turn(Vector3.ZERO, Vector3.RIGHT, [ink,Vector2(0,-.085),Vector2(.302,-.0885),Vector2(.3220,-.058),
			Vector2(.3220,.050),Vector2(.3180,.070),Vector2(.302,.0885),Vector2(.2285,.0985),
			_tint(CREAM),Vector2(.2200,.1025),Vector2(.1885,.1035),chrome,Vector2(.1865,.1100),Vector2(.1800,.1135),
			Vector2(.1640,.0985),Vector2(.1090,.0985)], 48)
	# The cap sits on a flat ring that carries the nuts.
	b.turn(Vector3.ZERO, Vector3.RIGHT, [chrome,Vector2(.1145,.0980),Vector2(.1110,.1040),Vector2(.0800,.1040),_tint(EDGE),Vector2(.0800,.1040),
			Vector2(.0775,.1150),Vector2(.0540,.1230),Vector2(0,.1255)], 28)
	for i in 8:
		b.turn(Vector3(.0980,0,0)+Vector3.UP.rotated(Vector3.RIGHT,i*TAU/8)*.1385, Vector3.RIGHT, [chrome,Vector2(.0240,0),Vector2(.0200,.0032),ink,Vector2(0,.0010)], 12)
	for i in 5:
		b.turn(Vector3(.1040,0,0)+Vector3.UP.rotated(Vector3.RIGHT,i*TAU/5)*.0955, Vector3.RIGHT, [chrome.darkened(.6),Vector2(.0140,.0003),Vector2(.0112,.0008),
				chrome,Vector2(.0108,.0100),Vector2(.0070,.0125),Vector2(0,.0125)], 6)
	return b.mesh_with(null)


func _wheel(parent: Node3D, side: int, z: float) -> void:
	if not _turned.has(side):
		_turned[side] = _wheel_mesh(side)
	var axle := Node3D.new()
	parent.add_child(axle)
	axle.position = Vector3(side*.781,.322,z)
	var part := MeshInstance3D.new()
	part.name = "Wheel"
	part.mesh = _turned[side]
	part.material_override = _tyres
	axle.add_child(part)
	wheels.append(axle)


# Lean the body on its springs, about a line near the axles: nose up by x, right side up by z, radians.
func lean(tilt: Vector3) -> void:
	var middle := Vector3(0, .35, 0)
	var turned := Basis.from_euler(tilt)
	sprung.transform = Transform3D(turned, middle - turned * middle)


# The car is put down somewhere else: no tyre rolled there.
func lift(marks: Node) -> void:
	for axle in wheels:
		marks.lift(axle.get_instance_id())


# Where each tyre meets the road. The tracks and the spray follow from that (lib/wheel_marks.gd).
func mark(at: Transform3D, marks: Node, speed: float, slip := 0.0, brakes := false) -> void:
	for axle in wheels:
		marks.roll(axle.get_instance_id(), at * (axle.position + Vector3.DOWN * .322), .19, speed, slip, brakes)
