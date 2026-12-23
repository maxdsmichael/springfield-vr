# The tape recorder on the TV with its tapes and their tower, the mask round the picture tube, the displays of the smaller
# sets, and the face of the remote.
# All of it is drawn in millimetres: across, up, and out towards whoever looks at it.
const DEEP := Color("#15171D")         # the bottom of a slot, a seam or a well
const SIGN := Color("#F5F3EB")         # the signs on the keys of the recorder
const SLATE := Color("#343D4B")        # the lip of its slot, and all that goes with it
const WALNUT := Color("#6B3E23")
const INSIDE := Color("#5C331C")       # the tower where nobody polished it
const SHELF := Color("#3D2213")
const HUB := Color("#EAE6DC")
const TAPE := Color("#2E231F")
const STEEL := Color("#B9BDC4")
const PURPLE := Color("#73418B")       # the mask of the big set with its rubber. It slopes away from the lamp, so it is paler than on the Quest
const RUBBER := Color("#4A4047")
const PANEL := Color("#242031")        # the remote: the field with the keys, and what stands out from the body
const RIDGE := Color("#544C62")
const DOOR := Color("#443D4B")
const KEY_SIGN := {true: Color("#F4F1E6"), false: Color("#1A1010")}   # on the red key, on the others
const PALE := Color("#A8BAC4")         # the shell of the small set in the shelter
const CAVE := Color("#5A6475")         # inside the mouth of the recorder

const MOUTH := [Vector2.ZERO, Vector2(191, 25.8), 2.5, 5]
const THIRDS := 2.0 / 3.0              # the set in the rumpus room is the big one at this size

static var _kept := {}                 # what more than one part wears: drawings, and a paint for every room


class Sketch extends "res://lib/pc_shapes/drawn.gd":
	func _init(table := {}) -> void:
		made = table
		look(Vector3.RIGHT, Vector3.UP)

	# Which side of the part is drawn from now on.
	func look(across: Vector3, up: Vector3, at := Vector3.ZERO) -> void:
		frame = Transform3D(Basis(across, up, across.cross(up)).scaled(Vector3.ONE * .001), at * .001)

	# Outlines on top of each other. An oblong or a list of points (counterclockwise) is the outline from there on. A Color is
	# its paint. A Vector2 draws it: moved in by x, at height y. `shut` closes the last one, `foot` the first.
	func around(layers: Array, shut := true, foot := false, grain := Vector3.RIGHT) -> void:
		var rings: Array[PackedVector3Array] = []
		var tints := PackedColorArray()
		var tint := Color.WHITE
		var outline: Variant
		for layer: Variant in layers:
			if layer is Color:
				tint = layer
			elif not layer is Vector2:
				outline = layer
			else:
				var ring := PackedVector3Array()
				for p in inside(outline, layer.x):
					ring.push_back(Vector3(p.x, p.y, layer.y))
				if foot and rings.is_empty():
					rings.push_back(_middle(ring))
					tints.push_back(tint)
				rings.push_back(ring)
				tints.push_back(tint)
		if shut:
			rings.push_back(_middle(rings[-1]))
			tints.push_back(tint)
		skin(rings, tints, grain)

	func _middle(ring: PackedVector3Array) -> PackedVector3Array:
		var middle := Vector3.ZERO
		for p in ring:
			middle += p / ring.size()
		var point := PackedVector3Array()
		point.resize(ring.size())
		point.fill(middle)
		return point

	# A flat face with openings. Every cut parts it at that height, through the middle of an opening: so no piece has a hole.
	func sheet(outline: Variant, height: float, tint: Color, openings := [], cuts := [], grain := Vector3.RIGHT) -> void:
		var whole := inside(outline)
		var first := _points.size()
		var low := -999.0
		for cut: float in cuts + [999.0]:
			var strip := PackedVector2Array([Vector2(-999, low), Vector2(999, low), Vector2(999, cut), Vector2(-999, cut)])
			low = cut
			for part in Geometry2D.intersect_polygons(whole, strip) if cuts else [whole]:
				var piece: PackedVector2Array = part
				for opening: Variant in openings:
					piece = Geometry2D.clip_polygons(piece, inside(opening))[0]
				var from := _points.size()
				for p in piece:
					_points.push_back(frame * Vector3(p.x, p.y, height))
					_normals.push_back(frame.basis.z.normalized())
					_colors.push_back(tint)
				var corners := Geometry2D.triangulate_polygon(piece)
				for i in range(0, corners.size(), 3):
					var a := corners[i]
					var b := corners[i + 1]
					var c := corners[i + 2]
					if (piece[b] - piece[a]).cross(piece[c] - piece[a]) < 0.0:
						b = c
						c = corners[i + 1]
					_indices.append_array([from + a, from + c, from + b])
		if made:
			_piece(first, grain, true)

	# The points of an outline, moved in.
	static func inside(outline: Variant, by := 0.0) -> PackedVector2Array:
		var out := PackedVector2Array()
		if outline is Array:
			var size: Vector2 = outline[1] - Vector2.ONE * by * 2.0
			var steps: int = outline[3]
			for p in plate(size, maxf(outline[2] - by, .02), steps):
				out.push_back(outline[0] + p)
			# And a point halfway up both sides: there sheet() may cut.
			out.insert(steps * 3 + 3, outline[0] - Vector2(size.x * .5, 0))
			out.insert(steps + 1, outline[0] + Vector2(size.x * .5, 0))
			return out
		var points: PackedVector2Array = outline
		if by == 0.0:
			return points
		for i in points.size():
			var along := (points[(i + 1) % points.size()] - points[i - 1]).normalized()
			out.push_back(points[i] + Vector2(-along.y, along.x) * by)
		return out

	# A rectangle with round corners.
	static func oblong(at: Vector2, size: Vector2, radius: float, steps := 3) -> Array:
		return [at, size, radius, steps]

	static func bar(at: Vector2, size: Vector2) -> PackedVector2Array:
		var half := size * .5
		return PackedVector2Array([at - half, at + Vector2(half.x, -half.y), at + half, at + Vector2(-half.x, half.y)])

	static func circle(at: Vector2, radius: float, sides: int) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in sides:
			out.push_back(at + Vector2.from_angle(TAU * i / sides) * radius)
		return out

	# A triangle with blunt corners. It points to the right, or is turned.
	static func arrow(at: Vector2, size: Vector2, turn := 0.0) -> PackedVector2Array:
		var tips: Array[Vector2] = [Vector2(-.5, -.5), Vector2(.5, 0), Vector2(-.5, .5)]
		var out := PackedVector2Array()
		for i in 3:
			var back := tips[i - 1] - tips[i]
			var on := tips[(i + 1) % 3] - tips[i]
			for p: Vector2 in [back * .14, (back + on) * .055, on * .14]:
				out.push_back(at + ((tips[i] + p) * size).rotated(turn))
		return out


# The part wears this drawing from now on. A room gives its light only to paints that its own parts wear, so it has one for them.
static func _wear(part: MeshInstance3D, mesh: Mesh, room := "tv-room") -> void:
	if not _kept.has(room):
		_kept[room] = Sketch.paint().duplicate()
		_kept[room].remove_meta("stuff")
	part.mesh = mesh
	part.material_override = null
	part.set_surface_override_material(0, _kept[room])
	Stuff.show(part, 0)


# ---------- the recorder ----------

# The frame round the mouth, drawn from the middle of the mouth. It is as wide as the brow of the cabinet that carries the
# keys. Its lower bar is the lip, and its upper bar goes under that brow.
static func slot(lip: MeshInstance3D) -> void:
	var d := Sketch.new()
	d.look(Vector3.RIGHT, Vector3.UP, -lip.position * 1000.0)
	d.around([Sketch.oblong(Vector2.ZERO, Vector2(199, 38), 6, 5), Vector2(0, -3), Vector2(0, 5.4), Vector2(.5, 6.8), Vector2(1.7, 7.5),
			MOUTH, Vector2(-1.7, 7.5), Vector2(-.6, 6.8), Vector2(0, 5.4), Vector2(0, -1.4)], false)
	d.dress(lip, "plastic")


# Behind the flap: a tunnel with a sill and two rails that carry the tape. It gets darker on its way in, where no lamp shines.
# The front of the cabinet hides it until open_mouth().
static func throat(deck: Node3D) -> void:
	var d := Sketch.new({CAVE: "dull_plastic", SLATE: "plastic", STEEL: "steel"})
	var layers := [CAVE, MOUTH, Vector2(0, -1.2), Sketch.oblong(Vector2(0, -.7), Vector2(194.6, 31), 2, 5), Vector2(0, -2)]
	for i in 9:
		layers += [CAVE.darkened(.09 * i), Vector2(0, -8 - 6.5 * i)]
	d.around(layers)
	d.edge = .8
	d.box(Vector3(0, -14.6, -4.3), Vector3(194, 3, 4.6), SLATE.lightened(.3))
	for x: float in [-62, 62]:
		d.box(Vector3(x, -15.2, -37), Vector3(6, 3.6, 45), STEEL.darkened(.3))      # low and far back: they do not show under the shut flap
	_hang(d, deck, "vcr throat").set_meta("no_ink", true)


# The PC's model of the cabinet is shut where the mouth is. Once it is in its place (PCDetail), cut the opening into its front.
static func open_mouth(cabinet: MeshInstance3D, deck: Node3D) -> void:
	if cabinet.has_meta("user_model") or cabinet.mesh.get_surface_count() != 1:
		return
	var paint := cabinet.get_surface_override_material(0)
	var shut := cabinet.mesh
	cabinet.mesh = _cut(shut, deck.transform.affine_inverse().scaled(Vector3.ONE * 1000.0))
	for ink: MeshInstance3D in cabinet.find_children("*", "MeshInstance3D", false, false):
		if ink.mesh == shut:
			ink.mesh = cabinet.mesh
	cabinet.set_surface_override_material(0, paint)


# `seen`: from the mesh to the frame of the mouth, in millimetres. The dark pane goes. What is bigger than the opening keeps the
# rest of its face: every side of the opening cuts off what lies outside it.
static func _cut(mesh: Mesh, seen: Transform3D) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var flat: PackedVector3Array = seen * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var count := flat.size()
	var hole := AABB(Vector3(-97.5, -16.5, -12), Vector3(195, 31.5, 60))
	var pane := AABB(Vector3(-104, -17, -2.6), Vector3(208, 34, 1.2))
	var kept := PackedInt32Array()
	var fresh := []                        # new corners: three old ones, and the share of each
	for i in range(0, faces.size(), 3):
		var a := flat[faces[i]]
		var b := flat[faces[i + 1]]
		var c := flat[faces[i + 2]]
		if pane.has_point(a) and pane.has_point(b) and pane.has_point(c):
			continue
		if a.z < -12.0 or b.z < -12.0 or c.z < -12.0 or minf(a.x, minf(b.x, c.x)) > hole.end.x or maxf(a.x, maxf(b.x, c.x)) < hole.position.x \
				or minf(a.y, minf(b.y, c.y)) > hole.end.y or maxf(a.y, maxf(b.y, c.y)) < hole.position.y:
			kept.push_back(faces[i])
			kept.push_back(faces[i + 1])
			kept.push_back(faces[i + 2])
			continue
		var rest: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
		for side: Array in [[Vector3.RIGHT, hole.end.x], [Vector3.LEFT, -hole.position.x], [Vector3.UP, hole.end.y], [Vector3.DOWN, -hole.position.y]]:
			var out: Vector3 = side[0]
			var beyond := Vector3(a.dot(out), b.dot(out), c.dot(out)) - Vector3.ONE * float(side[1])
			var outer: Array[Vector3] = []
			var inner: Array[Vector3] = []
			for k in rest.size():
				var on := rest[(k + 1) % rest.size()]
				var here := beyond.dot(rest[k])
				var there := beyond.dot(on)
				(outer if here > 0.0 else inner).push_back(rest[k])
				if here * there < 0.0:
					var edge := rest[k].lerp(on, here / (here - there))
					outer.push_back(edge)
					inner.push_back(edge)
			for k in range(2, outer.size()):
				for share: Vector3 in [outer[0], outer[k - 1], outer[k]]:
					kept.push_back(count + fresh.size())
					fresh.push_back([faces[i], faces[i + 1], faces[i + 2], share])
			rest = inner
			if rest.size() < 3:
				break
	for what in arrays.size():             # places, normals, colours and so on
		if what == Mesh.ARRAY_INDEX or arrays[what] == null or arrays[what].is_empty():
			continue
		var list: Variant = arrays[what]
		var wide: int = list.size() / count
		for corner: Array in fresh:
			var share: Vector3 = corner[3]
			for k in wide:
				list.push_back(list[corner[0] * wide + k] * share.x + list[corner[1] * wide + k] * share.y + list[corner[2] * wide + k] * share.z)
		arrays[what] = list
	arrays[Mesh.ARRAY_INDEX] = kept
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Stuff.kept(mesh, 0))
	out.surface_set_material(0, mesh.surface_get_material(0))
	return out


# The season glows on the shut flap, a hair in front of it. So only the ridge at its lower edge, for a finger, stands out.
static func flap(part: MeshInstance3D) -> void:
	var d := Sketch.new()
	d.around([Sketch.oblong(Vector2.ZERO, Vector2(189, 24), 2), Vector2(.8, -1.25), Vector2(0, -.6), Vector2(0, .4),
			Vector2(.5, 1.05), Vector2(1.5, 1.28)], true, true)
	d.around([Sketch.oblong(Vector2(0, -9.7), Vector2(182, 3), 1.5), Vector2(0, 1), Vector2(0, 1.9), Vector2(.4, 2.5), Vector2(1, 2.7)])
	d.dress(part, "plastic")


# The upper line lies on the flap and swings with it. Its glass ends where the flap gets round.
static func lay_on(line: Node3D, flap_pivot: Node3D) -> void:
	line.reparent(flap_pivot)
	line.get_child(0).mesh.size = Vector2(.186, .021)


# A soft cap with a shallow dish for the fingertip, and its sign moulded into the dish.
static func key(part: MeshInstance3D, colour: Color, letters: String) -> void:
	var d := Sketch.new({colour: "plastic", SIGN: "plastic"})
	d.around([colour, Sketch.oblong(Vector2.ZERO, Vector2(36, 14), 3.4), Vector2(0, -4.5), Vector2(0, 2.4), Vector2(.45, 3.7), Vector2(1.3, 4.4),
			Vector2(2, 4.5), colour.darkened(.12), Vector2(3, 3.9), Vector2(4.2, 3.4)])
	var signs := []
	match letters:
		"<<":
			signs = [Sketch.arrow(Vector2(-3.1, 0), Vector2(5.4, 6.4), PI), Sketch.arrow(Vector2(2.7, 0), Vector2(5.4, 6.4), PI)]
		">":
			signs = [Sketch.arrow(Vector2(.5, 0), Vector2(6.6, 7.2))]
		">>":
			signs = [Sketch.arrow(Vector2(-2.7, 0), Vector2(5.4, 6.4)), Sketch.arrow(Vector2(3.1, 0), Vector2(5.4, 6.4))]
		"EJ":
			signs = [Sketch.arrow(Vector2(0, 1.2), Vector2(4.4, 7.4), PI * .5), Sketch.oblong(Vector2(0, -2.8), Vector2(7.2, 1.5), .7)]
	for outline in signs:
		d.around([SIGN, outline, Vector2(0, 3.2), Vector2(0, 4.05), Vector2(.25, 4.3)])
	_wear(part, d.mesh_with(null))


# The counter under the slot. Its glass lies on the block of the cabinet, in a frame like the one of the mouth.
static func counter(line: Node3D, deck: Transform3D) -> void:
	line.transform = deck * Transform3D(Basis.IDENTITY, Vector3(0, -.04165, .007))
	var d := Sketch.new({SLATE: "plastic"})
	_frame(d, 1, -10, 3)
	_hang(d, line, "vcr counter frame")


# The frame of a display, drawn from the middle of its glass: where it meets the box behind it, and how far it stands out.
static func _frame(d: Sketch, size: float, back: float, front: float) -> void:
	d.around([SLATE, Sketch.oblong(Vector2.ZERO, Vector2(199, 36.6) * size, 6 * size, 5), Vector2(0, back), Vector2(0, front - 2 * size),
			Vector2(.5 * size, front - .7 * size), Vector2(1.7 * size, front),
			Sketch.oblong(Vector2.ZERO, Vector2(187.5, 24.6) * size, 3 * size, 5), Vector2(-1.7 * size, front),
			Vector2(-.6 * size, front - .7 * size), Vector2(0, front - 2 * size), Vector2(0, -.4)], false)


# The set in the rumpus room has the same box, smaller. One line lies at the bottom of a hollow, the other on a block.
static func displays(lines: Array, room: String) -> void:
	for i in 2:
		var d := Sketch.new({SLATE: "plastic"})
		_frame(d, THIRDS, [6.1, -6.0][i], [8.6, 2.0][i])
		_hang(d, lines[i], "display frame", room)


static func _hang(d: Sketch, on: Node3D, title: String, room := "tv-room") -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	_wear(part, d.mesh_with(null), room)
	on.add_child(part)
	return part


# ---------- the tapes ----------

# All but the shell. The labels go down into their fields, with their words. A big `cover` hides the windows and lies on the ribs.
static func tape(visual: Node3D, reels: Array[MeshInstance3D], spine: MeshInstance3D, top: MeshInstance3D, cover: bool) -> void:
	_reel(reels[0], true)
	_reel(reels[1], false)
	_fittings(visual, not cover)
	_round_off(spine)
	_round_off(top)
	for part in [spine, top] + visual.find_children("*", "Label3D", false, false):
		part.position -= part.basis.z * (.00105 if part.rotation.x == 0.0 else .0008 if cover else .00155)


# Two half shells that meet in a seam, sunken fields for the labels, two windows, ribs for the thumbs, a flap over the tape.
# All tapes share one mesh. Its corners only say how dark a place is, the paint has the colour.
static func shell(part: MeshInstance3D, colour: Color) -> void:
	(part.material_override as StandardMaterial3D).albedo_color = colour
	if not _kept.has("shell"):
		_kept.shell = _shell().mesh_with(null)
	part.mesh = _kept.shell
	Stuff.whole(part, "dull_plastic")


static func _shell() -> Sketch:
	var d := Sketch.new()
	var full := Color.WHITE
	var edge := Color(.8, .8, .8)
	var shade := Color(.36, .36, .36)
	var night := Color(.2, .2, .2)
	# Seen from above, with the flap at the top of the page. At the bottom is the spine with its field.
	d.look(Vector3.RIGHT, Vector3.FORWARD)
	var outlines: Array[PackedVector2Array] = []
	for sunk: float in [0.0, .6]:
		var outline := PackedVector2Array([Vector2(79.2, sunk - 52), Vector2(79.5, -52)])
		for p in Sketch.plate(Vector2(188, 97), 5).slice(0, 4):
			outline.push_back(p - Vector2(0, 3.5))
		# Up the side, with a point wherever a face is cut, to a tight corner at the flap. Then the same on the other side.
		outline.append_array([Vector2(94, -28), Vector2(94, 4), Vector2(94, 10), Vector2(94, 43.5), Vector2(92.5, 45)])
		for i in range(outline.size() - 1, -1, -1):
			outline.push_back(outline[i] * Vector2(-1, 1))
		outlines.push_back(outline)
	d.around([full, outlines[0], Vector2(1.2, -12.5), Vector2(.35, -12.15), Vector2(0, -11.3), Vector2(0, -10.3),
			outlines[1], Vector2(0, -10), Vector2(0, -.4), shade, Vector2(.5, 0), Vector2(0, .4), full, Vector2(0, 10),
			outlines[0], Vector2(0, 10.3), Vector2(0, 11.3), Vector2(.35, 12.15), Vector2(1.2, 12.5)], false)
	var top := Sketch.inside(outlines[0], 1.2)
	var windows := [_window(-36), _window(36)]
	var field := Sketch.oblong(Vector2(0, -28), Vector2(111, 37), 2.5)
	d.sheet(top, 12.5, full, windows + [field], [-28, 10])
	for window: Array in windows:
		d.around([edge, window, Vector2(0, 12.5), Vector2(.8, 11.7), shade, Vector2(.8, 6.5), night])
	d.around([full, field, Vector2(0, 12.5), Vector2(.6, 11.9)])
	d.around([edge, Sketch.arrow(Vector2(0, 36), Vector2(6, 8), PI * .5), Vector2(0, 12.4), Vector2(.3, 12.9)])
	# And from below: two holes for the spindles.
	var under := PackedVector2Array()
	for p in top:
		under.push_back(Vector2(p.x, -p.y))
	under.reverse()
	var holes := [Sketch.circle(Vector2(-36, -4), 14.4, 16), Sketch.circle(Vector2(36, -4), 14.4, 16)]
	for side: Vector3 in [Vector3.FORWARD, Vector3.BACK]:
		d.look(Vector3.RIGHT, side)
		for x: float in [-87.5, -83, -78.5, -74, -69.5, 69.5, 74, 78.5, 83, 87.5]:
			d.around([full, Sketch.bar(Vector2(x, side.z * 6), Vector2(1.9, 62)), Vector2(0, 12.4), Vector2(.45, 13)])
	d.sheet(under, 12.5, full, holes, [-4])
	for hole: PackedVector2Array in holes:
		d.around([edge, hole, Vector2(0, 12.5), Vector2(.7, 11.8), shade, Vector2(.7, 6), night])
	d.look(Vector3.RIGHT, Vector3.UP)
	for x: float in [-88, -85.1, -82.2, 82.2, 85.1, 88]:
		for half: float in [-4.2, 4.2]:
			d.around([full, Sketch.bar(Vector2(x, half), Vector2(1.5, 6.6)), Vector2(0, 51.9), Vector2(.4, 52.5)])
	# The flap, and the pins it turns on. In the gap behind it is its neck, so that nobody looks through.
	var dark := Color(.72, .72, .72)
	d.look(Vector3.LEFT, Vector3.UP)
	d.around([night, Sketch.oblong(Vector2(0, .1), Vector2(186.6, 24.2), 3), Vector2(2, 44), Vector2(2, 46.3), dark, Vector2(0, 46.3), Vector2(0, 50.2), Vector2(.6, 52.2), Vector2(1.9, 53.5), Vector2(3.8, 54)])
	for side: float in [-1, 1]:
		d.look(Vector3.FORWARD * side, Vector3.UP)
		d.around([Color(.5, .5, .5), Sketch.circle(Vector2(49.3 * side, 4.5), 2.5, 10), Vector2(0, 93), Vector2(.4, 93.9)])
	return d


static func _window(x: float) -> Array:
	return Sketch.oblong(Vector2(x, 10), Vector2(47, 33), 5)


# The hub with its six teeth runs through the shell: seen in the window from above and in the spindle hole from below.
static func _reel(part: MeshInstance3D, full: bool) -> void:
	if not _kept.has(full):
		var d := Sketch.new({HUB: "dull_plastic", TAPE: "vinyl"})
		var gear := PackedVector2Array()
		for i in 24:
			gear.push_back(Vector2.from_angle(TAU * i / 24) * (6.3 if i % 4 < 2 else 8.8))
		d.look(Vector3.RIGHT, Vector3.FORWARD, -part.position * Vector3(0, 1000, 0))
		d.around([TAPE, Sketch.circle(Vector2.ZERO, 21.5 if full else 16.5, 24), Vector2(0, 7), Vector2(.3, 9.4), Sketch.circle(Vector2.ZERO, 12.6, 24), Vector2(0, 9.4)], false)
		d.around([HUB, Sketch.circle(Vector2.ZERO, 13, 24), Vector2(0, 9), Vector2(0, 10.4), Vector2(.5, 10.8), gear, Vector2(0, 10.8), Vector2(0, 7)], false)
		d.look(Vector3.RIGHT, Vector3.BACK, -part.position * Vector3(0, 1000, 0))
		d.around([HUB, Sketch.circle(Vector2.ZERO, 12.6, 24), Vector2(0, 7), Vector2(.5, 11.4), gear, Vector2(0, 11.4), Vector2(0, 6.6)], false)
		_kept[full] = d.mesh_with(null)
	_wear(part, _kept[full])


# What all tapes have alike: clear panes in the windows, and five screws in the back.
static func _fittings(visual: Node3D, windows: bool) -> void:
	if not _kept.has("panes"):
		var d := Sketch.new()
		d.look(Vector3.RIGHT, Vector3.FORWARD)
		for x: float in [-36, 36]:
			var pane := Sketch.inside(_window(x), .7)
			d.sheet(pane, 11.8, Color(.8, .9, 1, .1))
			for stripe: Vector2 in [Vector2(-9, 7), Vector2(0, 2.5)]:      # the light on it: where it starts, how wide
				var from := x + stripe.x
				var light := PackedVector2Array([Vector2(from - 10, -10), Vector2(from - 10 + stripe.y, -10), Vector2(from + 10 + stripe.y, 30), Vector2(from + 10, 30)])
				d.sheet(Geometry2D.intersect_polygons(pane, light)[0], 11.85, Color(1, 1, 1, .13))
		var clear := StandardMaterial3D.new()
		clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		clear.vertex_color_use_as_albedo = true
		clear.vertex_color_is_srgb = true
		clear.roughness = .15
		_kept.panes = d.mesh_with(null)
		_kept.clear = clear
		d = Sketch.new({STEEL: "steel", DEEP: "dull_plastic"})
		d.look(Vector3.RIGHT, Vector3.BACK)
		for at: Vector2 in [Vector2(-84, 44), Vector2(84, 44), Vector2(0, 26), Vector2(-84, -37), Vector2(84, -37)]:
			d.sheet(Sketch.circle(at, 3.6, 10), 12.56, DEEP)
			d.around([STEEL, Sketch.circle(at, 2.8, 10), Vector2(0, 12.5), Vector2(.8, 13.1)])
			d.sheet(Sketch.bar(at, Vector2(3.6, .7)), 13.15, DEEP)
			d.sheet(Sketch.bar(at, Vector2(.7, 3.6)), 13.16, DEEP)
		d.sheet(Sketch.circle(Vector2(0, -36), 2.6, 10), 12.56, DEEP)
		_kept.screws = d.mesh_with(null)
	for title: String in ["panes", "screws"] if windows else ["screws"]:
		var part := MeshInstance3D.new()
		part.name = "vhs " + title
		if title == "panes":
			part.mesh = _kept.panes
			part.material_override = _kept.clear
		else:
			_wear(part, _kept.screws)
		part.set_meta("no_ink", true)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end = 3.0
		visual.add_child(part)


# A label is a sheet with round corners and the same print.
static func _round_off(part: MeshInstance3D) -> void:
	var size: Vector2 = part.mesh.size
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var places := PackedVector2Array()
	var normals := PackedVector3Array()
	var faces := PackedInt32Array()
	var outline := Sketch.plate(size, .0018)
	for i in outline.size():
		var p := outline[i]
		points.push_back(Vector3(p.x, p.y, 0))
		places.push_back(Vector2(.5, .5) + Vector2(p.x, -p.y) / size)
		normals.push_back(Vector3.BACK)
		if i > 1:
			faces.append_array([0, i, i - 1])
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = places
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = faces
	part.mesh = ArrayMesh.new()
	part.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	Stuff.whole(part, "card")


# ---------- the tower ----------

# Two sides with a sunken panel between a moulded cap and a plinth. The shelves reach up to the tapes, which hovered.
static func tower(cabinet: MeshInstance3D, shelves: MeshInstance3D) -> void:
	var d := Sketch.new({WALNUT: "oak", INSIDE: "pine"})
	# From above: the front is at the top of the page.
	d.look(Vector3.BACK, Vector3.RIGHT)
	var plan := Sketch.oblong(Vector2(0, 4), Vector2(232, 153), 3)
	d.around([WALNUT, plan, Vector2(1.4, 0), Vector2(0, 1.4), Vector2(0, 19), Vector2(.7, 21), Vector2(2.4, 22.6), Vector2(3, 24.6), Vector2(4.5, 29)])
	d.around([INSIDE, plan, Vector2(4.6, 445.6), WALNUT, Vector2(3.2, 448.6), Vector2(1.2, 450), Vector2(.2, 451.2), Vector2(0, 453), Vector2(0, 456.4),
			Vector2(.9, 458.9), Vector2(3, 460)], true, true)
	var board := Sketch.oblong(Vector2(0, 235), Vector2(145, 440), 1.5, 1)
	var panel := Sketch.oblong(Vector2(0, 235), Vector2(99, 372), 7)
	for side: float in [-1, 1]:
		d.look(Vector3.RIGHT * side, Vector3.UP)
		d.around([INSIDE, board, Vector2(1.4, 98), WALNUT, Vector2(0, 99.4), Vector2(0, 110.6), Vector2(1.4, 112)], false, true, Vector3.UP)
		d.sheet(Sketch.inside(board, 1.4), 112, WALNUT, [panel], [235], Vector3.UP)
		d.around([WALNUT, panel, Vector2(0, 112), Vector2(4.2, 107.8), Vector2(5.6, 107.2), Vector2(7, 107)], true, false, Vector3.UP)
	d.look(Vector3.RIGHT, Vector3.UP)
	d.box(Vector3(-67.5, 238, 0), Vector3(10, 424, 200), INSIDE)
	d.edge = 1.6
	d.box(Vector3(1.5, 35, 0), Vector3(132, 17.4, 200), WALNUT)
	_wear(cabinet, d.mesh_with(null))
	d = Sketch.new({SHELF: "pine"})
	d.edge = 1.6
	for i in range(1, 10):
		d.box(Vector3(1.5, 40.9 + 41 * i, 0), Vector3(130, 5.6, 200), SHELF)
	_wear(shelves, d.mesh_with(null))


# ---------- the other sets ----------

# The mask round the tube of the big set slopes from a round edge down to a rubber lip on the glass. All heights count from the
# back of the tube. The two small sets have theirs in tools/blender/pc_props/electronics.py.
static func mask(screen: MeshInstance3D, front: Vector3) -> void:
	var tube := screen.mesh.get_aabb()
	var across := Vector3.UP.cross(front)
	var half := Vector2(absf(across.dot(tube.size)), tube.size.y) * 500.0
	var d := Sketch.new({PURPLE: "plastic", RUBBER: "dull_plastic"})
	d.look(across, Vector3.UP, (tube.get_center() - front * absf(front.dot(tube.size)) * .5) * 1000.0)
	var outline := PackedVector2Array()
	for i in 96:
		var way := Vector2.from_angle(TAU * i / 96)
		outline.push_back(Vector2(signf(way.x) * pow(absf(way.x), .4), signf(way.y) * pow(absf(way.y), .4)) * half)
	d.around([PURPLE, outline, Vector2(-21, -6), Vector2(-21, 11), Vector2(-18.5, 14.4), Vector2(-13.5, 15.8), Vector2(-7.5, 15.4), Vector2(-1, 14.2),
			Vector2(5, 12), Vector2(10, 9.4), Vector2(12.2, 8.5), RUBBER, Vector2(12.9, 10.2), Vector2(15.4, 10.9), Vector2(18, 9.8), Vector2(19.4, 7.4),
			Vector2(19.4, 0)], false)
	_hang(d, screen, "tube mask").set_meta("no_ink", true)


# The small set carries its two lines of text in a housing on a foot, with a flange on the shell and a seam round it. `upper`
# is the upper one. It is low, so that the handle of the set shows behind it.
static func housing(upper: Node3D, room: String) -> void:
	var d := Sketch.new({PALE: "dull_plastic", DEEP: "dull_plastic"})
	d.around([PALE, Sketch.oblong(Vector2(0, -8), Vector2(140, 40), 8, 7), Vector2(5, -37), Vector2(2, -36.2), Vector2(.5, -34.4), Vector2(0, -32),
			Vector2(0, -.4), Vector2(.4, 1.4), Vector2(1.3, 2.6), Vector2(2.6, 3),
			Sketch.oblong(Vector2(0, -8), Vector2(118, 29.4), 2.5, 7), Vector2(-1.8, 3), Vector2(-.6, 2.2), DEEP, Vector2(0, .6), Vector2(0, -.4)], false, true)
	d.around([DEEP, Sketch.bar(Vector2(0, -8), Vector2(119, 2.2)), Vector2(0, -.4), Vector2(0, .5), Vector2(.4, .9)])
	d.look(Vector3.RIGHT, Vector3.FORWARD)
	d.around([PALE, Sketch.oblong(Vector2(0, 18.5), Vector2(112, 26), 10, 7), Vector2(-5, -33), Vector2(-5, -31), Vector2(-4.4, -30.2), Vector2(-3.3, -29.9),
			Vector2(-.9, -29.9), DEEP, Vector2(-.7, -31), Vector2(0, -31), PALE, Vector2(0, -29.6), Vector2(0, -26)], false)
	_hang(d, upper, "display housing", room)


# ---------- the remote ----------

# A soft key, as smooth as wax. Its sign is printed on it.
static func soft_key(part: MeshInstance3D, colour: Color, mark: String) -> void:
	var power := mark == "power"
	var ink: Color = KEY_SIGN[power]
	var d := Sketch.new({colour: "wax", ink: "wax"})
	d.look(Vector3.RIGHT, Vector3.FORWARD)
	d.around([colour, Sketch.circle(Vector2.ZERO, 8.5, 28) if power else Sketch.oblong(Vector2.ZERO, Vector2(17, 16), 4.6, 4),
			Vector2(0, -3.25), Vector2(0, 1), Vector2(.35, 2.1), Vector2(1.1, 2.85), Vector2(2.2, 3.2), Vector2(3.4, 3.25)])
	var signs := []
	match mark:
		"up":
			signs = [Sketch.arrow(Vector2(-.6, 0), Vector2(7.4, 9), PI)]
		"down":
			signs = [Sketch.arrow(Vector2(.6, 0), Vector2(7.4, 9))]
		"minus":
			signs = [Sketch.oblong(Vector2.ZERO, Vector2(2.2, 9), 1)]
		"plus":
			signs = [Sketch.oblong(Vector2.ZERO, Vector2(2.2, 9), 1), Sketch.oblong(Vector2.ZERO, Vector2(9, 2.2), 1)]
		"power":           # a ring that is open to the front, and a bar in the gap
			var ring := PackedVector2Array()
			for reach: float in [4.6, 3.1]:
				for i in 19:
					ring.push_back(Vector2.from_angle(lerpf(-140, 140, (i if reach > 4 else 18 - i) / 18.0) * PI / 180) * reach)
			signs = [ring, Sketch.oblong(Vector2(-3.2, 0), Vector2(5, 1.5), .7)]
	for i in signs.size():
		d.sheet(signs[i], 3.38 + .03 * i, ink)
	_wear(part, d.mesh_with(null))


# The field with the keys, ridges for the palm, and the door of the batteries. One part, out of sight from afar.
static func face(looks: Node3D, keys: Dictionary, marks: Dictionary, labels: Array[Label3D]) -> MeshInstance3D:
	var d := Sketch.new({PANEL: "laminate", RIDGE: "dull_plastic", DOOR: "dull_plastic", DEEP: "dull_plastic"})
	d.look(Vector3.RIGHT, Vector3.FORWARD)
	var path := [Vector3(31, 0, 0), Vector3(31, 13.5, 0), Vector3(29, 19.6, 0), Vector3(22.5, 23.2, 0), Vector3(4, 24.2, 0), Vector3(-18, 25, 0), Vector3(-46, 25.1, 0),
			Vector3(-68, 24.2, 0), Vector3(-83, 21, 0), Vector3(-92.2, 14, 0), Vector3(-95.5, 0, 0)]
	for i in range(path.size() - 2, -1, -1):
		path.push_back(path[i] * Vector3(1, -1, 1))
	var outline := PackedVector2Array()
	for p in Sketch.flow(path, 3).slice(1):
		outline.push_back(Vector2(p.x, p.y))
	d.around([RIDGE, outline, Vector2(0, 22), Vector2(0, 23.6), Vector2(.35, 24.3), Vector2(.8, 24.6), Vector2(1.2, 24.5), PANEL, Vector2(1.5, 24.2)])
	for title: String in keys:
		var at := Vector2(keys[title].part.position.x, -keys[title].part.position.z) * 1000.0
		var well: Variant = Sketch.circle(at, 9.2, 28) if marks[title] == "power" else Sketch.oblong(at, Vector2(18.2, 17.2), 5.2, 4)
		d.sheet(well, 24.26, DEEP)
	for i in 5:
		d.around([RIDGE, Sketch.oblong(Vector2(46 + 5 * i, 0), Vector2(2.8, 29 - 2 * i), 1.3), Vector2(0, 23), Vector2(0, 24.2), Vector2(.7, 24.8)])
	# From below.
	d.look(Vector3.RIGHT, Vector3.BACK)
	d.sheet(Sketch.oblong(Vector2(41, 0), Vector2(91, 34), 5.5), .1, DEEP)
	d.around([DOOR, Sketch.oblong(Vector2(41, 0), Vector2(89.4, 32.4), 4.7), Vector2(0, -.4), Vector2(0, .4), Vector2(.7, .8)])
	d.sheet(Sketch.arrow(Vector2(66, 0), Vector2(5, 9)), .85, DEEP)
	for i in 3:
		d.around([DOOR, Sketch.oblong(Vector2(72 + 3 * i, 0), Vector2(1.6, 15), .7), Vector2(0, .6), Vector2(.3, 1.3)])
	for label in labels:
		label.position.y = .0246
		if label.text != "POWER":          # between four keys
			label.pixel_size *= .82
	return _hang(d, looks, "Rubber grip and bezel")
