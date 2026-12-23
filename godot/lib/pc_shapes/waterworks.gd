# What the scripts of the water build themselves: strainers and stoppers, the overflow of a basin, the switch and the lift
# chain of a cistern, the cover of the sump, the rings of a curtain. And the garden tap, the spout of the washbasins and two
# wall plates. The other taps and the china are models (tools/blender/pc_props/bathroom.py), and so are the washer and the
# dryer. All measures are millimetres.
const Drawn := preload("res://lib/pc_shapes/drawn.gd")
const CHROME := Color("c9d1d6")
const SATIN := Color("a9b3ba")      # the flat parts between the polished ones
const RUBBER := Color("2b2c32")
const HOLE := Color("0d1015")       # what you see in a drain
const IRON := Color("606e7b")
const BOLT := Color("8d9aa2")
const BRASS := Color("cfa144")
const OLD_BRASS := Color("b8943c")
const RED := Color("d9443f")
const FLAG_WHITE := Color("f9f8f2")
const FLAG_RED := Color("b31942")
const FLAG_BLUE := Color("0a3161")
const NAVY := Color("012169")
const SCARLET := Color("e4002b")
const MADE := {CHROME: "chrome", SATIN: "steel", RUBBER: "rubber", HOLE: "rubber", IRON: "iron", BOLT: "steel", BRASS: "brass",
		OLD_BRASS: "brass", RED: "painted_metal",
		FLAG_WHITE: "enamel", FLAG_RED: "enamel", FLAG_BLUE: "enamel", NAVY: "enamel", SCARLET: "enamel"}
const ROW := 34.2                   # from one row of slots in the sump cover to the next
static var _meshes := {}            # every sink wears the same strainer
static var _paints := {}            # one for each room: its lamp dims them (House._paint)


# The part wears this drawing from now on.
static func _wear(part: MeshInstance3D, shape: String, draw: Callable, at := Transform3D.IDENTITY) -> void:
	if not _meshes.has(shape):
		var d := Drawn.new()
		d.frame = at * Transform3D(Basis.from_scale(Vector3.ONE * .001), Vector3.ZERO)
		d.made = MADE
		draw.call(d)
		_meshes[shape] = d.mesh_with(Drawn.paint())
	part.mesh = _meshes[shape]
	part.material_override = null
	var room := _room(part)
	part.set_surface_override_material(0, _paint(room))
	Stuff.show(part, 0)
	var house := room.get_parent() as House
	for child in part.get_children():         # with ink on, the new shape gives the outline, and the old creases do not fit it
		if house and child is MeshInstance3D and child.material_override in [house.ink_material, house.line_material]:
			child.mesh = part.mesh if child.material_override == house.ink_material else ArrayMesh.new()


static func _room(part: Node) -> Node:
	while part.get_parent() and not part.get_parent() is House:
		part = part.get_parent()
	return part


static func _paint(room: Node) -> StandardMaterial3D:
	if not _paints.has(room.name):
		_paints[room.name] = Drawn.paint().duplicate()
		_paints[room.name].remove_meta("stuff")
	return _paints[room.name]


# A drawing of a part of the room starts under the middle of the old shape, or at this share of its height.
static func _foot(part: MeshInstance3D, share := 0.0) -> Transform3D:
	var box := part.mesh.get_aabb()
	return Transform3D(Basis.IDENTITY, box.position + box.size * Vector3(.5, share, .5))


# Outlines that lie above each other, as [height, outline], and a Color changes the paint from there on. An outline has x to
# the right and y to the back, and runs counterclockwise seen from above.
static func _stack(d: Drawn, layers: Array, pose := Transform3D.IDENTITY) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := CHROME
	for layer: Variant in layers:
		if layer is Color:
			tint = layer
			continue
		var ring := PackedVector3Array()
		for p: Vector2 in layer[1]:
			ring.push_back(pose * Vector3(p.x, layer[0], -p.y))
		rings.push_back(ring)
		tints.push_back(tint)
	d.skin(rings, tints)


# The outline around two circles, `many` corners on the second and `few` on the first.
static func _drop(a: Vector2, ra: float, b: Vector2, rb: float, many: int, few: int) -> PackedVector2Array:
	var line := PackedVector2Array()
	var way := (b - a).angle()
	var open := PI * .5 + asin((rb - ra) / a.distance_to(b))
	for i in many:
		line.push_back(b + Vector2.from_angle(way + open * (2.0 * i / (many - 1.0) - 1.0)) * rb)
	for i in few:
		line.push_back(a + Vector2.from_angle(way + open + (TAU - 2.0 * open) * i / (few - 1.0)) * ra)
	return line


static func _dot(line: PackedVector2Array) -> PackedVector2Array:
	var middle := Vector2.ZERO
	for p in line:
		middle += p / line.size()
	var out := PackedVector2Array()
	out.resize(line.size())
	out.fill(middle)
	return out


# Makes a colour darker where the light does not get. `how` tells the share of it for a place, in metres.
static func _shade(d: Drawn, from: int, how: Callable) -> void:
	for i in range(from, d._points.size()):
		d._colors[i] = d._colors[i].darkened(how.call(d._points[i]))


# ---------- strainers and stoppers ----------

# The grid over a drain: a polished ring, a plate with eight petals and eight round holes, and the screw that holds it. Drawn
# for a drain of 38 mm. The ground is at 0. The plate lies below it, for there the closed stopper of a washbasin rests. The
# dark in the holes must stay above -.7: the shell of the kitchen sink begins there.
static func strainer(part: MeshInstance3D, radius: float) -> void:
	part.scale = Vector3.ONE * radius / .038
	_wear(part, "strainer", _draw_strainer)


static func _draw_strainer(d: Drawn) -> void:
	for i in 16:
		var way := Vector2.from_angle(PI * i / 8.0)
		var petal := i % 2 == 0
		var half := PI / 12.0 if petal else PI / 24.0
		var around := PackedVector2Array()
		for spot: Array in [[22, -1], [27, -1], [33, -1]] + ([[33, -.4], [33, .4]] if petal else [[33, 0]]) + [[33, 1], [27, 1], [22, 1],
				[12, 1], [7, 1]] + ([[7, .3], [7, -.3]] if petal else [[7, 0]]) + [[7, -1], [12, -1]]:
			around.push_back(way.rotated(half * spot[1]) * spot[0])
		var hole := func(more: float) -> PackedVector2Array:
			if petal:
				return _drop(way * 12.6, 1.7 + more, way * 24.6, 3.6 + more, 8, 6)
			var ring := PackedVector2Array()
			for j in 12:
				ring.push_back(way * 25.0 + way.rotated(PI * (j - 3) / 6.0) * (1.6 + more))
			return ring
		_stack(d, [SATIN, [-.3, around], [-.3, hole.call(.5)], [-.5, hole.call(0.0)], HOLE, [-.55, _dot(hole.call(0.0))]])
	_shade(d, 0, func(p: Vector3) -> float: return .45 if Vector2(p.x, p.z).length() > .0325 else 0.0)
	d.turn(Vector3.ZERO, Vector3.UP, [CHROME, Vector2(38, -1.3), Vector2(38, .3), Vector2(37.3, 1.1), Vector2(35.9, 1.6), Vector2(34.4, 1.3), Vector2(32, -.8)], 48)
	d.turn(Vector3.ZERO, Vector3.UP, [CHROME, Vector2(8.6, -.9), Vector2(7.8, 0), Vector2(6.2, .65), Vector2(3.4, .9), Vector2(0, .95)], 20)
	d.box(Vector3(0, .9, 0), Vector3(7.6, .2, 1.3), HOLE)


# The cap of a washbasin's stopper: turned and polished, with a groove around it and a dent for the fingertip. Below are its
# rubber ring and a stem with four fins.
static func stopper(part: MeshInstance3D) -> void:
	_wear(part, "stopper", _draw_stopper.bind(26.0, 10.0))


static func _draw_stopper(d: Drawn, wide: float, tall: float) -> void:
	var line: Array = [RUBBER, Vector2(0, .5), Vector2(20.6, .5), Vector2(22.8, .2), Vector2(23.9, .9), Vector2(23.9, 1.9), Vector2(23, 2.7),
			CHROME, Vector2(24.8, 2.7), Vector2(25.7, 3.3), Vector2(26, 4.3), Vector2(25.6, 5.5), Vector2(24.4, 6.6), Vector2(22.3, 7.5),
			Vector2(21.5, 7.0), Vector2(20.6, 7.05), Vector2(19.9, 8.05), Vector2(15.8, 9.1), Vector2(11.6, 9.8), Vector2(9, 10),
			Vector2(7.3, 9.85), Vector2(5.6, 9.45), Vector2(3.2, 9.1), Vector2(0, 9.0)]
	d.turn(Vector3.ZERO, Vector3.UP, line.map(func(q: Variant) -> Variant: return q * Vector2(wide / 26.0, tall / 10.0) if q is Vector2 else q), 48)
	var fins := PackedVector2Array()
	for i in 4:
		for p: Vector2 in [Vector2(1.3, -1.3), Vector2(6.2, -1.3), Vector2(7, -.6), Vector2(7, .6), Vector2(6.2, 1.3)]:
			fins.push_back(p.rotated(PI * .5 * i))
	var worn := PackedVector2Array()
	for p in fins:
		worn.push_back(p * .8)
	_stack(d, [CHROME.darkened(.3), [-12, worn], [-11.8, fins], [.6, fins]])
	# The stem slides in a round bush. When the stopper is up, it stands on the middle of the strainer and hides the screw.
	d.turn(Vector3.ZERO, Vector3.UP, [CHROME, Vector2(9, -14.6), Vector2(9, -11.8), Vector2(8.6, -10.9), Vector2(7.8, -10.4), Vector2(2, -10.4)], 28)


# The drain of the bathtub upstairs: a strainer with one cap, wide and low. Pushed in, it lies in the ring. `open` is the same
# cap, up in the air.
static func tub_plug(drain: MeshInstance3D, open: MeshInstance3D) -> void:
	var ground := _foot(drain).translated(Vector3.UP * .0013)
	_wear(drain, "tub drain", _draw_strainer, ground.scaled_local(Vector3.ONE * 37.0 / 38.0))
	var cap := MeshInstance3D.new()
	cap.name = "moving tub plug"
	cap.position = ground.origin
	cap.set_meta("no_ink", true)
	drain.add_child(cap)
	for part: MeshInstance3D in [cap, open]:
		_wear(part, "tub plug", _draw_stopper.bind(31.0, 6.6))
	open.global_position = cap.global_position + Vector3.UP * .013
	open.visibility_changed.connect(func() -> void: cap.visible = not open.visible)


# The hole high in the wall of a basin that saves the floor: a rolled ring in the china. y is the way out of the wall. The
# dark lies in front of it, for the wall is round and comes forward at both ends.
static func overflow(part: MeshInstance3D) -> void:
	_wear(part, "overflow", _draw_overflow)


static func _draw_overflow(d: Drawn) -> void:
	var ring := func(inside: float) -> PackedVector2Array: return Drawn.plate(Vector2(36, 14) - Vector2.ONE * 2.0 * inside, 7.0 - inside, 6)
	_stack(d, [CHROME, [-3, ring.call(0.0)], [1.7, ring.call(0.0)], [2.9, ring.call(.5)], [3.6, ring.call(1.5)], [3.45, ring.call(2.6)], [2.7, ring.call(3.3)],
			CHROME.darkened(.55), [1.7, ring.call(3.4)], HOLE, [1.65, ring.call(7.0)]])


# ---------- toilets ----------

# The switch on the cistern upstairs: a lever with a red tip. The collar stays, and the other two swing about its middle,
# 18 mm behind the middle of the shaft. In a drawing y comes out of the switch.
static func toggle(collar: MeshInstance3D, shaft: MeshInstance3D, tip: MeshInstance3D) -> void:
	_wear(collar, "switch collar", _draw_collar, collar.global_transform.affine_inverse() * shaft.global_transform.translated_local(Vector3.DOWN * .018))
	_wear(shaft, "switch lever", _draw_lever)
	var d := Drawn.new()
	d.frame.basis = Basis.from_scale(Vector3.ONE * .001)
	var line: Array = [Color.WHITE, Vector2(0, -10), Vector2(5, -10), Vector2(6.3, -9.2), Vector2(6.9, -7.4), Vector2(7.2, -4)]
	for i in 8:
		line.push_back(Vector2(7.2 * cos(PI * i / 14.0), 2.6 + 7.4 * sin(PI * i / 14.0)))
	d.turn(Vector3.ZERO, Vector3.UP, line, 28)
	d.dress(tip, "plastic")


# A washer and a nut hold the switch, and a rubber ball keeps the water out.
static func _draw_collar(d: Drawn) -> void:
	d.turn(Vector3.ZERO, Vector3.UP, [CHROME, Vector2(18, -9), Vector2(18, -5), Vector2(17.2, -3.8), Vector2(15.8, -3.4), Vector2(10, -3.4)], 40)
	_stack(d, [CHROME, [-4, _hexagon(15, 1.6)], [1.4, _hexagon(15, 1.6)], [2.9, _hexagon(13.2, 6)], [2.9, _hexagon(10, 9)]])
	d.turn(Vector3.ZERO, Vector3.UP, [RUBBER, Vector2(11.9, 1.5), Vector2(11.7, 3.5), Vector2(11.05, 5.2), Vector2(9.9, 7.1), Vector2(8.3, 8.9), Vector2(6.2, 10.5), Vector2(3.3, 11.75), Vector2(0, 12.2)], 32)


# The lever grows towards the hand. Its rubber skirt slides over the ball. The middle of the ball is at -18.
static func _draw_lever(d: Drawn) -> void:
	d.turn(Vector3(0, -18, 0), Vector3.UP, [RUBBER, Vector2(6.6, 10.4), Vector2(8.3, 10.1), Vector2(8.7, 11), Vector2(7.7, 12.4), Vector2(6.4, 13), Vector2(6.8, 14), Vector2(5.8, 15.2), Vector2(4.7, 15.6), Vector2(4.6, 17), Vector2(3.4, 17.3),
			CHROME, Vector2(3.4, 17.3), Vector2(3.7, 22), Vector2(4.4, 27), Vector2(5, 30), Vector2(5, 36)], 28)
	# Its end is shut, inside the red tip. It has few sides, for the engine finds no triangle under 5 square millimetres: a line
	# from the tip along the lever went through it, down to the tank.
	d.turn(Vector3(0, -18, 0), Vector3.UP, [CHROME, Vector2(5, 36), Vector2(0, 36)], 8)


# A hexagon with round corners. r: to a corner.
static func _hexagon(r: float, soft: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in 6:
		var hub := Vector2.from_angle(PI * i / 3.0) * (r - soft * 1.1547)
		for turned: float in [-1.0, -.33, .33, 1.0]:
			line.push_back(hub + Vector2.from_angle(PI * (i + turned * .5) / 3.0) * soft)
	return line


# In a cistern: the handle turns this arm on the inside of the front wall. A chain of beads hangs from it down to the rubber
# flap over the outlet. The middle of the handle is at 0, x runs along the tank and z to its front.
static func trip_arm(arm: MeshInstance3D, chain: MeshInstance3D) -> void:
	_wear(arm, "trip arm", _draw_trip_arm)
	_wear(chain, "trip chain", _draw_trip_chain)


static func _draw_trip_arm(d: Drawn) -> void:
	var over := Vector3(322, 10, -46)          # the outlet
	d.turn(Vector3.ZERO, Vector3.BACK, [BRASS, Vector2(0, -7), Vector2(5.4, -7), Vector2(6, -6), Vector2(6, 14)], 16)
	_stack(d, [BRASS, [4, _hexagon(6, 1)], [4, _hexagon(9, 1)], [5, _hexagon(10.4, 1.2)], [14, _hexagon(10.4, 1.2)]], Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3.ZERO))
	var path := Drawn.bend([Vector3(0, 0, -3), Vector3(115, 3, -3), Vector3(205, 7, -34), over + Vector3(7, 0, -1)], [40, 60], .2)
	d.pipe(path, 3.2, 2.8, BRASS, 12)
	d.ball(path[-1], Vector3.ONE * 4.2, BRASS, 12, 7)       # the ring of the chain cannot slip off
	d.hoop(over + Vector3(0, -3, 0), Vector3.RIGHT, 5, 1, CHROME, 18, 8)


# It stands on the flap, 274 mm below the ring of the arm: an eye, a link, and beads on a wire.
static func _draw_trip_chain(d: Drawn) -> void:
	d.turn(Vector3.ZERO, Vector3.UP, [CHROME, Vector2(6, -.5), Vector2(6, 1), Vector2(5.2, 1.8), Vector2(0, 2)], 18)
	d.hoop(Vector3(0, 5, 0), Vector3.RIGHT, 3.6, 1.1, CHROME, 16, 8)
	d.hoop(Vector3(0, 10.5, 0), Vector3.BACK, 4, 1, CHROME, 16, 8)
	d.strut(Vector3(0, 15, 0), Vector3(0, 274, 0), .9, CHROME.darkened(.25), 6)
	for i in 35:                              # rounder where they hang above the water
		d.ball(Vector3(0, 270.2 - 7.4 * i, 0), Vector3.ONE * 3.1, CHROME, 16 if i < 6 else 8, 8 if i < 6 else 4)


# The two flags beside the switch: badges of enamel in a polished frame. The old picture lies at 0, the metal behind it at -1.8.
static func badge(part: MeshInstance3D, usa: bool) -> void:
	var size := (part.mesh as QuadMesh).size * 1000.0
	_wear(part, "badge usa" if usa else "badge australia", _draw_badge.bind(size, usa))


static func _draw_badge(d: Drawn, size: Vector2, usa: bool) -> void:
	var up := Basis(Vector3.RIGHT, PI * .5)
	var frame := func(inside: float) -> PackedVector2Array: return Drawn.plate(size + Vector2.ONE * (5.0 - 2.0 * inside), maxf(4.2 - inside, .4), 5)
	_stack(d, [CHROME, [-1.9, frame.call(0.0)], [.1, frame.call(0.0)], [.9, frame.call(.4)], [1.3, frame.call(1.2)], [1.1, frame.call(2.0)], [.2, frame.call(2.5)],
			HOLE, [-.3, frame.call(2.6)], [-.3, frame.call(4.0)]], Transform3D(up, Vector3.ZERO))
	var half := size * .5 - Vector2.ONE * .9
	var plane := func(a: Vector2, b: Vector2, c: Vector2, e: Vector2, high: float, tint: Color) -> void:
		d.face(Vector3(a.x, a.y, high), Vector3(b.x, b.y, high), Vector3(c.x, c.y, high), tint, Vector3(e.x, e.y, high))
	var star := func(at: Vector2, points: int, r: float, waist: float) -> void:
		var line := PackedVector2Array()
		for i in points * 2:
			line.push_back(Vector2.from_angle(PI * .5 + PI * i / points) * r * (waist if i % 2 else 1.0))
		_stack(d, [FLAG_WHITE, [.15, line], [.15, _dot(line)]], Transform3D(up, Vector3(at.x, at.y, 0)))
	if usa:
		var stripe := half.y * 2.0 / 13.0
		var edge := lerpf(-half.x, half.x, .42)
		for i in 13:
			var top := half.y - i * stripe
			var left := edge if i < 7 else -half.x
			plane.call(Vector2(left, top - stripe), Vector2(half.x, top - stripe), Vector2(half.x, top), Vector2(left, top), 0.0, FLAG_WHITE if i % 2 else FLAG_RED)
		var low := half.y - 7.0 * stripe
		plane.call(Vector2(-half.x, low), Vector2(edge, low), Vector2(edge, half.y), Vector2(-half.x, half.y), 0.0, FLAG_BLUE)
		for row in 5:
			for i in 6 - row % 2:
				star.call(Vector2(lerpf(-half.x, edge, (i + .5 + row % 2 * .5) / 6.0), lerpf(half.y, low, (row + .5) / 5.0)), 5, 2.5, .42)
		return
	plane.call(-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y), 0.0, NAVY)
	# The crosses in the corner, drawn on a field of 60 x 30. The red arms of the saltire sit on one side of the white ones.
	var middle := half * Vector2(-.5, .5)
	var cross := func(points: Array, high: float, tint: Color) -> void:
		for way: float in [1.0, -1.0]:       # each half is the other one, turned around
			var p: Array = points.map(func(q: Vector2) -> Vector2: return middle + q * way * half / Vector2(60, 30))
			plane.call(p[0], p[1], p[2], p[3], high, tint)
	cross.call([Vector2(30, 15), Vector2(23.29, 15), Vector2(-30, -11.65), Vector2(-30, -15)], .1, FLAG_WHITE)
	cross.call([Vector2(-30, 15), Vector2(-30, 11.65), Vector2(23.29, -15), Vector2(30, -15)], .1, FLAG_WHITE)
	cross.call([Vector2(0, 0), Vector2(30, -15), Vector2(30, -12.76), Vector2(4.47, 0)], .2, SCARLET)
	cross.call([Vector2(0, 0), Vector2(30, 15), Vector2(25.53, 15), Vector2(0, 2.24)], .2, SCARLET)
	cross.call([Vector2(-5, 0), Vector2(5, 0), Vector2(5, 15), Vector2(-5, 15)], .3, FLAG_WHITE)
	cross.call([Vector2(0, -5), Vector2(30, -5), Vector2(30, 5), Vector2(0, 5)], .3, FLAG_WHITE)
	cross.call([Vector2(-3, 0), Vector2(3, 0), Vector2(3, 15), Vector2(-3, 15)], .4, SCARLET)
	cross.call([Vector2(0, -3), Vector2(30, -3), Vector2(30, 3), Vector2(0, 3)], .4, SCARLET)
	star.call(half * Vector2(-.5, -.5), 7, half.y * .32, .45)
	for spot: Array in [[.5, -.667, 7, .17], [.25, .125, 7, .17], [.5, .667, 7, .17], [.722, .258, 7, .17], [.6, -.083, 5, .1]]:
		star.call(half * Vector2(spot[0], spot[1]), spot[2], half.y * spot[3], .45)


# ---------- what a curtain hangs on ----------

# In a bath: rings on the thin rail under the rod, 5 mm above the cloth. They go through eyelets in its hem. On the stage the
# rod stands behind the cloth, so there it is hooks. Each stands where the cloth is held, and moves only when a hand draws the
# curtain. Seen from the cloth's upper edge, x runs along the rod, y up and z out of the cloth's front.
static func curtain_rings(cloth: Cloth) -> void:
	var hang := Basis(Vector3.UP.cross(cloth._out), Vector3.UP, cloth._out)
	var rod := cloth.part.get_parent().find_child("stage curtain rod", true, false) as MeshInstance3D
	var room := _room(cloth.part)
	var shape := "curtain rings " + String(room.name)
	if not _meshes.has(shape):
		var d := Drawn.new()
		d.frame.basis = Basis.from_scale(Vector3.ONE * .001)
		d.made = MADE
		if rod:
			_draw_stage_hook(d, hang.inverse() * (rod.global_transform * rod.get_aabb().get_center() - cloth._corner) * 1000.0)
		else:
			d.hoop(Vector3(0, 1.2, 0), Vector3.RIGHT, 8.7, 1.3, CHROME, 28, 8)
			d.hoop(Vector3(0, -7.4, 0), Vector3.BACK, 4.4, 1.5, CHROME, 24, 8)
			d.turn(Vector3(0, -7.4, 0), Vector3.BACK, [HOLE, Vector2(0, -1.4), Vector2(3.9, -1.4), Vector2(3.9, 1.4), Vector2(0, 1.4)], 20)
		_meshes[shape] = d.mesh_with(_paint(room))
	var rings := MultiMesh.new()
	rings.transform_format = MultiMesh.TRANSFORM_3D
	rings.mesh = _meshes[shape]
	rings.instance_count = cloth._rings.size()
	var row := MultiMeshInstance3D.new()
	row.name = "curtain rings"
	row.multimesh = rings
	row.top_level = true
	row.set_meta("no_ink", true)
	cloth.part.get_parent().add_child(row)
	row.global_transform = Transform3D.IDENTITY
	# Below its pins the cloth runs forward and back in turn, and an eyelet lies flat in it. A hook keeps to its rod.
	var lean := 0.0 if rod else atan(Cloth.PLEAT * (cloth._rows - 1) / cloth._down.length())
	var put := func() -> void:
		var along := cloth._across.normalized()
		for i in rings.instance_count:
			var turned := Basis(Vector3.RIGHT, lean if i % 2 else -lean) * Basis(Vector3.UP, sin(i * 2.4) * .08)
			rings.set_instance_transform(i, Transform3D(hang * turned, cloth._corner + along * cloth._rings[i]))
	put.call()
	cloth.drawn.connect(put)
	cloth.rehung.connect(put.unbind(1))


# A bent wire: over the rod, down to the back of the hem, and a clip there. From the seats nobody sees it.
static func _draw_stage_hook(d: Drawn, rod: Vector3) -> void:
	var tint := SATIN.darkened(.25)           # as the rod
	var path := PackedVector3Array()
	for i in 17:
		var turned := deg_to_rad(215.0 - 190.0 * i / 16.0)
		path.push_back(Vector3(0, rod.y + 12.4 * sin(turned), rod.z + 12.4 * cos(turned)))
	path.append_array(Drawn.flow([path[-1], Vector3(0, 10, -25), Vector3(0, -1, -11.5), Vector3(0, -6, -4)], 4).slice(1))
	d.pipe(path, 1.9, 1.9, tint, 10)
	d.ball(path[0], Vector3.ONE * 2.7, tint, 12, 6)
	d.body(Vector3(0, -6, -5), Vector3.BACK, Vector3.UP, [tint, [0, Vector2(10, 11), 2], [.6, Vector2(12, 13), 3], [2.4, Vector2(12, 13), 3], [3, Vector2(11, 12), 2.6]], 3)


# ---------- taps ----------

# The behaviour of a tap calls this for each of its props. Most of them stay the models that they are.
static func taps(prop: MeshInstance3D) -> void:
	if prop.name == &"patio tap":
		garden_tap(prop)
	elif prop.name == &"bath taps":
		_wear(prop, "bath spout rose", _draw_spout_rose)
		var rose := MeshInstance3D.new()
		rose.name = "shower rose"
		rose.set_meta("no_ink", true)
		prop.find_child("shower arm", true, false).add_child(rose)
		_wear(rose, "shower rose", _draw_shower_rose)
	var head := prop.find_child("shower head", true, false) as Node3D
	if head:                                  # in one room it hangs on the west wall, in the other on the east
		var out := signf(head.position.x - prop.find_child("shower arm", true, false).position.x)
		var nut := MeshInstance3D.new()
		nut.name = "shower nut"
		nut.position = Vector3(-.039 * out, .022, 0)
		nut.set_meta("no_ink", true)
		head.add_child(nut)
		_wear(nut, "shower nut", _draw_shower_nut)
	var riser := prop.find_child("spout riser", true, false) as Node3D
	if riser:                                 # a washbasin. In one room it stands at the west wall, in the other at the east
		var arm := prop.find_child("spout arm", true, false) as MeshInstance3D
		var west := arm.position.x > riser.position.x
		_wear(arm, "basin spout " + ("west" if west else "east"), _draw_basin_spout, Transform3D(Basis(Vector3.UP, 0.0 if west else PI), Vector3.ZERO))


# The wall plate of the spout over the children's bath. The spout runs 32.5 mm above the foot of the prop. The wall is 25 mm
# behind its middle, and the tiles are 8 mm thick.
static func _draw_spout_rose(d: Drawn) -> void:
	d.turn(Vector3(-25, 32.5, 0), Vector3.RIGHT, [CHROME, Vector2(33, 3), Vector2(33, 10.4), Vector2(32.4, 12), Vector2(31, 13.2), Vector2(28.6, 14.1), Vector2(25.6, 15.2), Vector2(23.8, 17), Vector2(22.7, 20),
			Vector2(22.2, 25), Vector2(21.7, 26.4), Vector2(20.6, 27.3), Vector2(19.2, 27.5), Vector2(14, 27.5)], 48)


# The arm of the shower comes out of the row of tiles that caps the wall: that is 16 mm thick, and the tiles below it 8 mm. So
# this plate is a deep cup.
static func _draw_shower_rose(d: Drawn) -> void:
	d.turn(Vector3(-80, .4, 0), Vector3.RIGHT, [CHROME, Vector2(22, 0), Vector2(22, 19), Vector2(21.6, 20.6), Vector2(20.6, 21.9), Vector2(19, 22.8), Vector2(16, 24.4), Vector2(13.8, 26.8), Vector2(12.4, 30.6),
			Vector2(11.8, 34), Vector2(11.2, 35.2), Vector2(10, 35.7), Vector2(8, 35.7)], 40)


# A round nut with grooves for the fingers. It goes over the plain one of the model, which is 14 mm long.
static func _draw_shower_nut(d: Drawn) -> void:
	var ring := func(r: float, deep: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in 72:
			out.push_back(Vector2.from_angle(TAU * i / 72.0) * (r - deep * pow(.5 - .5 * cos(PI * i / 3.0), 3.0)))
		return out
	_stack(d, [CHROME, [-8.4, ring.call(9.0, 0.0)], [-8.4, ring.call(14.6, 0.0)], [-7.9, ring.call(15.6, 0.0)], [-6.6, ring.call(16.2, .2)], [-5.4, ring.call(16.4, 1.1)],
			[5.4, ring.call(16.4, 1.1)], [6.6, ring.call(16.2, .2)], [7.9, ring.call(15.6, 0.0)], [8.4, ring.call(14.6, 0.0)], [8.4, ring.call(9.0, 0.0)]],
			Transform3D(Basis(Vector3.BACK, -PI * .5), Vector3.ZERO))


# One bent pipe, wide and flat over the basin and round at its mouth. x runs from the wall to the front. The mouth is 35 mm in
# front of the middle and 12 mm below it.
static func _draw_basin_spout(d: Drawn) -> void:
	var path := Drawn.bend([Vector3(-46, 0, 0), Vector3(-16, 3, 0), Vector3(35, 2, 0), Vector3(35, -9.2, 0)], [60, 11], .16)
	var frames := Drawn._frames(path, Vector3.BACK)
	var run := Drawn.length(path)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var far := 0.0
	for i in path.size():
		far += path[i].distance_to(path[i - 1]) if i else 0.0
		var wide := lerpf(9.2, 10.4, smoothstep(0.0, .7, far / run))
		var tall := lerpf(7.4, 8.0, far / run)
		var end := smoothstep(.72, 1.0, far / run)
		rings.push_back(Drawn._ring(path[i], frames[i], Vector2(lerpf(wide, 8.6, end), lerpf(tall, 8.6, end)), 32))
		tints.push_back(CHROME)
	d.skin(rings, tints, Vector3.RIGHT)
	d.turn(Vector3(35, -8, 0), Vector3.DOWN, [CHROME, Vector2(8, 0), Vector2(8.9, .2), Vector2(9.2, .8), Vector2(9.2, 2.8), Vector2(8.9, 3.6), Vector2(8.2, 4.1), Vector2(7.5, 4), Vector2(7.1, 3.4),
			Vector2(6.9, 2), HOLE, Vector2(6.9, 1.8), Vector2(0, 1.8)], 32)


# ---------- the garden tap ----------

# Turned brass: a rose on the wall, a thick body with a hexagon nut, and a spout with a thread for a hose. The wheel is
# painted. The water comes out 180 mm from the wall. x runs along the wall, z out of it.
static func garden_tap(prop: MeshInstance3D) -> void:
	for spot: Array in [["", _draw_rose, .5], ["patio tap pipe", _draw_tap_body, .5], ["patio tap spout", _draw_tap_spout, 0.0], ["moving tap patio", _draw_wheel, 0.0]]:
		var part := (prop.find_child(spot[0], true, false) if spot[0] else prop) as MeshInstance3D
		if part:
			_wear(part, "garden tap " + String(spot[0]), spot[1], _foot(part, spot[2]) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))


static func _draw_rose(d: Drawn) -> void:
	var middle := Vector3(0, 8, 0)            # the pipe comes in above the middle of the old plate
	d.turn(middle + Vector3.FORWARD * 10, Vector3.BACK, [OLD_BRASS, Vector2(45, 0), Vector2(45, 3), Vector2(43.6, 5.4), Vector2(40.5, 6.6), Vector2(31, 7.4), Vector2(26, 9.2), Vector2(22.5, 13), Vector2(20.5, 18),
			Vector2(18.6, 20), Vector2(13.2, 20.4)], 36)
	for x: float in [-34.5, 34.5]:
		d.turn(middle + Vector3(x, 0, -4), Vector3.BACK, [BRASS, Vector2(5.6, 0), Vector2(5.6, 1.7), Vector2(5, 2.9), Vector2(3.8, 3.4), Vector2(0, 3.4)], 16)
		d.box(middle + Vector3(x, 0, -.6), Vector3(7.4, 1.4, .3), HOLE)


# The middle of the pipe is 85 mm from the wall. The wheel turns above z = 55.
static func _draw_tap_body(d: Drawn) -> void:
	d.turn(Vector3(0, 0, -72), Vector3.BACK, [OLD_BRASS, Vector2(13.5, 0), Vector2(13.5, 107.3), Vector2(13.62, 108.3), Vector2(13.9, 109.3), Vector2(14.4, 110.2), Vector2(15.1, 111), Vector2(15.3, 112.5), Vector2(15.3, 124)], 32)
	_stack(d, [OLD_BRASS, [-46, _hexagon(18, 3)], [-45, _hexagon(20.4, 2.4)], [-32, _hexagon(20.4, 2.4)], [-31, _hexagon(18, 3)], [-31, _hexagon(13, 6)]], Transform3D(Basis(Vector3.RIGHT, PI * .5), Vector3.ZERO))
	var bulb: Array = [OLD_BRASS, Vector2(0, -27)]
	for i in range(1, 11):
		bulb.push_back(Vector2(0, -5) + Vector2.from_angle(TAU * (i / 26.0 - .25)) * 22.0)
	d.turn(Vector3(0, 0, 55), Vector3.UP, bulb + [Vector2(16.4, 11)], 36)
	_stack(d, [OLD_BRASS, [8, _hexagon(17.4, 2.4)], [9.4, _hexagon(18.8, 2)], [16.4, _hexagon(18.8, 2)], [18, _hexagon(16.6, 3)], [18, _hexagon(9, 5)]], Transform3D(Basis.IDENTITY, Vector3(0, 0, 55)))
	d.turn(Vector3(0, 0, 55), Vector3.UP, [BRASS, Vector2(8, 17), Vector2(8, 20), Vector2(6.6, 21.6), Vector2(4.6, 22), Vector2(4.6, 28)], 28)


# From the body out and down to the mouth, 19 mm in front of the middle of the old spout.
static func _draw_tap_spout(d: Drawn) -> void:
	var path := Drawn.bend([Vector3(0, 50, -14), Vector3(0, 40, 19), Vector3(0, 6, 19)], 20, .18)
	var run := Drawn.length(path)
	# It grows out of the round body in a small hollow, as one casting.
	var line: Array = [OLD_BRASS, Vector2(16.4, 6), Vector2(16.13, 7.66), Vector2(15.55, 8.3), Vector2(15.15, 9.2), Vector2(14.88, 10.2), Vector2(14.8, 11.1), Vector2(14, run - 16.4), Vector2(16, run - 15.8), Vector2(16.6, run - 14.8), Vector2(16.6, run - 12.2), Vector2(15.8, run - 11.2)]
	for i in 3:                               # the thread
		line.append_array([Vector2(14.6, run - 10.8 + 3.6 * i), Vector2(15.9, run - 9.6 + 3.6 * i), Vector2(15.9, run - 8.4 + 3.6 * i)])
	line.append_array([Vector2(14.8, run), Vector2(12.4, run + .4), Vector2(11.6, run - 1), HOLE, Vector2(11.4, run - 9), Vector2(0, run - 9)])
	d.sweep(path, line, 32)


static func _draw_wheel(d: Drawn) -> void:
	d.hoop(Vector3(0, 11, 0), Vector3.UP, 29, 6, RED, 56, 14)
	for i in 4:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * (i + .5) / 4.0)
		d.sweep(PackedVector3Array([way * 7 + Vector3.UP * 9, way * 25 + Vector3.UP * 11]), [RED, Vector2(6.6, 0), Vector2(5, 9), Vector2(6, 18)], 12, Vector2(1, .7), Vector3.UP.cross(way))
	d.turn(Vector3.ZERO, Vector3.UP, [RED, Vector2(4, 2), Vector2(9.2, 2), Vector2(10.2, 2.5), Vector2(10.6, 3.6), Vector2(10.6, 12.8), Vector2(10, 14.8), Vector2(8.6, 16), Vector2(6.2, 16.4)], 28)
	d.turn(Vector3.ZERO, Vector3.UP, [BRASS, Vector2(6.4, 15.6), Vector2(6.4, 17.6), Vector2(5.8, 18.9), Vector2(4.6, 19.4), Vector2(0, 19.4)], 24)
	d.box(Vector3(0, 19.4, 0), Vector3(8.8, .3, 1.7), HOLE)


# ---------- the sump ----------

# A cover of cast iron: a frame in the concrete with four bolts, and in it a plate with slots. It must stay lower than 3 mm,
# where the film of water on a wet floor lies. `well` has a paint of its own (shaders/sump_grate.gdshader): it is the ground
# below the slots, and the lens of a small lamp in the frame.
static func sump(cover: MeshInstance3D, well: MeshInstance3D) -> void:
	_wear(cover, "sump cover", _draw_sump_cover)
	var d := Drawn.new()
	d.frame.basis = Basis.from_scale(Vector3.ONE * .001)
	_draw_well(d)
	well.mesh = d.mesh_with(null)


static func _draw_sump_cover(d: Drawn) -> void:
	d.turn(Vector3.ZERO, Vector3.UP, [IRON, Vector2(187, 0), Vector2(187, 1), Vector2(185.6, 2.1), Vector2(183.4, 2.6), Vector2(181, 2.1), Vector2(179, 1.2), Vector2(155.4, 1.2),
			Vector2(154, 2.1), Vector2(152.2, 2.6), Vector2(150.5, 2.1), Vector2(149.6, 1), Vector2(149.5, 0)], 60)
	d.turn(Vector3.ZERO, Vector3.UP, [IRON, Vector2(143.8, 0), Vector2(143.8, 1), Vector2(142.4, 2), Vector2(140, 2.5), Vector2(134, 2.45)], 60)
	for turned: float in [0.0, PI]:
		for row in range(-3, 4):
			var y := row * ROW
			var reach := sqrt(117.8 * 117.8 - y * y)
			var around := PackedVector2Array()
			for i in 9:
				var h := y + ROW * (i / 8.0 - .5)
				around.push_back(Vector2(sqrt(137.0 * 137.0 - h * h), h).rotated(turned))
			for i in 9:
				around.push_back(Vector2(0, y - ROW * (i / 8.0 - .5)).rotated(turned))
			var slot := func(more: float) -> PackedVector2Array:
				var line := _drop(Vector2(20.1, y), 9.1 + more, Vector2(reach, y), 9.1 + more, 9, 9)
				for i in line.size():
					line[i] = line[i].rotated(turned)
				return line
			_stack(d, [IRON, [2.5, around], [2.5, slot.call(2.7)], [2.1, slot.call(.9)], [1.1, slot.call(0.0)], IRON.darkened(.6), [.2, slot.call(0.0)]])
		var end := PackedVector2Array()
		for i in 11:
			end.push_back(Vector2.from_angle(PI * .5 + turned + acos(3.5 * ROW / 137.0) * (i / 5.0 - 1.0)) * 137.0)
		_stack(d, [IRON, [2.5, end], [2.5, _dot(end)]])
	for i in 4:
		var at := Vector2(115.3, 115.3).rotated(PI * .5 * i)
		var put := func(line: PackedVector2Array) -> PackedVector2Array:
			for j in line.size():
				line[j] += at
			return line
		_stack(d, [IRON.darkened(.25), [1.1, put.call(_hexagon(11.4, 9.8))], [1.6, put.call(_hexagon(10.8, 9.3))], [1.6, put.call(_hexagon(9, 1.2))], BOLT, [2.1, put.call(_hexagon(9, 1.2))],
				[2.7, put.call(_hexagon(7.7, 5.6))], [2.75, put.call(_dot(_hexagon(8, 6)))]])
	# Feet have polished the edges that stand out.
	var worn := func(p: Vector3) -> float:
		var r := Vector2(p.x, p.z).length()
		return -.3 if absf(r - .1834) < .001 or absf(r - .1522) < .001 or absf(r - .1412) < .0015 else 0.0
	_shade(d, 0, worn)
	var lamp := func(r: float) -> PackedVector2Array: return _drop(Vector2(-10.5, -162.6), r, Vector2(10.5, -162.6), r, 11, 11)
	_stack(d, [BRASS, [1, lamp.call(10.6)], [1.8, lamp.call(10.6)], [2.5, lamp.call(9.8)], [2.65, lamp.call(8.6)], [2.2, lamp.call(7.5)], [1.1, lamp.call(6.8)], HOLE, [1.0, lamp.call(5.0)]])


static func _draw_well(d: Drawn) -> void:
	d.turn(Vector3.ZERO, Vector3.UP, [Vector2(150, .4), Vector2(0, .4)], 48)
	var lamp := func(r: float) -> PackedVector2Array: return _drop(Vector2(-10.5, -162.6), r, Vector2(10.5, -162.6), r, 9, 9)
	_stack(d, [[1.1, lamp.call(6.4)], [1.9, lamp.call(5.8)], [2.5, lamp.call(4.2)], [2.75, lamp.call(2.0)], [2.8, lamp.call(0.0)]])
