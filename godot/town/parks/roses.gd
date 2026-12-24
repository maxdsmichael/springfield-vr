extends "res://town/parks/garden.gd"
## Rose Gardens. A formal garden round a fountain: clipped hedges, one colour of rose to a bed, arches
## over the walks and a pergola. The corners are looser. A lily pond, an orchard on a rise, a sundial
## among lavender and a willow with a seat.

const POND := Vector2(15.6, -18.8)      # on a level pad of its own in terrain.gd, clear of the fountain's


func lay_out() -> void:
	_ground()
	_fountain()
	_quarters()
	for z: float in [-12.8, -15.6, -18.4, -21.2, 12.8, 15.6, 18.4, 21.2]:
		_arch(z)
	_pergola()
	_pond()
	_sundial(-16.4, 16.4)
	_edges()
	_furniture()


func _ground() -> void:
	mown(PackedVector2Array([Vector2(-25, -30), Vector2(25, -30), Vector2(25, 30), Vector2(-25, 30)]), PI / 4, 1.7)
	walk([Vector3(0, -31, 3.8), Vector3(0, -20, 3.6), Vector3(0, -6, 3.6)])
	walk([Vector3(0, 6, 3.6), Vector3(0, 20, 3.6), Vector3(0, 31, 3.8)])
	walk([Vector3(-25, 0, 3.8), Vector3(-15, 0, 3.6), Vector3(-6, 0, 3.6)])
	walk([Vector3(6, 0, 3.6), Vector3(15, 0, 3.6), Vector3(25, 0, 3.8)])
	circle(0, 0, 6.6)
	inlay(0, 0, 5.9, 6.2, BRICK.lightened(0.15))
	inlay(0, 0, 3.0, 3.3, BRICK.lightened(0.15))
	for i in 24:
		var out := Vector2.from_angle(TAU * i / 24)
		var side := out.orthogonal() * 0.04
		var a := out * 3.3
		var b := out * 5.9
		_flat(Vector3(a.x - side.x, INLAY, a.y - side.y), Vector3(b.x - side.x, INLAY, b.y - side.y),
				Vector3(b.x + side.x, INLAY, b.y + side.y), Vector3(a.x + side.x, INLAY, a.y + side.y), EDGING)
	# A ring walk behind the rose beds, and a loop into each corner.
	var round := []
	for i in 25:
		var way := Vector2.from_angle(TAU * i / 24)
		round.append(Vector3(way.x * 11.6, way.y * 11.6, 1.5))
	walk(round)
	walk([Vector3(8.6, -8.0, 1.6), Vector3(9.4, -13.0, 1.6), Vector3(8.4, -20.0, 1.7), Vector3(11.2, -26.4, 1.7), Vector3(18.0, -26.8, 1.6), Vector3(23.2, -21.0, 1.6), Vector3(22.0, -10.0, 1.6), Vector3(19.0, -4.5, 1.6), Vector3(18.6, -1.5, 1.8)])
	walk([Vector3(-8.6, 8.0, 1.6), Vector3(-11.6, 11.8, 1.6), Vector3(-13.2, 13.2, 2.0)])
	circle(-16.4, 16.4, 4.4)
	walk([Vector3(-19.5, 13.3, 1.8), Vector3(-22.2, 8.0, 1.6), Vector3(-21.8, 1.5, 1.8)])
	worn([Vector3(8.4, 8.2, 0.7), Vector3(12.0, 12.6, 0.8), Vector3(17.5, 16.0, 0.8), Vector3(23, 23, 0.7)])
	worn([Vector3(-8.4, -8.2, 0.7), Vector3(-13.0, -11.0, 0.8), Vector3(-17.0, -14.6, 0.8)])


func _fountain() -> void:
	var at := Vector3.ZERO
	mesh.turn(at, Vector3.UP, [STONE.darkened(0.14), Vector2(2.72, 0.0), Vector2(2.72, 0.10), STONE, Vector2(2.58, 0.14), Vector2(2.54, 0.38), STONE.lightened(0.18),
			Vector2(2.66, 0.42), Vector2(2.68, 0.48), Vector2(2.62, 0.53), Vector2(2.32, 0.53), Vector2(2.28, 0.48), Color("#5f93a6"), Vector2(2.28, 0.18), Vector2(0.0, 0.18)], 40)
	mesh.turn(at, Vector3.UP, [STONE, Vector2(0.62, 0.18), Vector2(0.62, 0.46), Vector2(0.40, 0.56), Vector2(0.24, 0.70), Vector2(0.21, 0.98), Vector2(0.30, 1.12), STONE.darkened(0.10), Vector2(0.70, 1.22),
			Vector2(1.08, 1.40), STONE.lightened(0.18), Vector2(1.16, 1.46), Vector2(1.16, 1.51), Vector2(1.08, 1.53), Color("#5f93a6"), Vector2(1.02, 1.44), Vector2(0.18, 1.36),
			STONE, Vector2(0.15, 1.40), Vector2(0.12, 1.78), Vector2(0.20, 1.88), STONE.lightened(0.18), Vector2(0.24, 1.96), Vector2(0.10, 2.04), Vector2(0.05, 2.14), Vector2(0.0, 2.14)], 32)
	for i in 8:       # shells that hold up the bowl
		var way := Vector3(cos(TAU * i / 8), 0, sin(TAU * i / 8))
		mesh.ball(way * 0.72 + Vector3.UP * 1.18, Vector3(0.13, 0.11, 0.13), STONE.lightened(0.10), 8, 5)
	live.water(spot(0, 0, 0.42), ring(0, 0, 2.29, 40), 1.34)
	live.water(spot(0, 0, 1.50), ring(0, 0, 1.06, 32), 0.55)
	live.veil(spot(0, 0, 1.52), 1.155, 1.36, 1.10)
	for i in 8:
		var way := Vector2.from_angle(TAU * i / 8)
		live.jet(spot(way.x * 0.05, way.y * 0.05, 2.13), spot(way.x * 0.56, way.y * 0.56, 1.50), 0.42, 0.018)
	for i in 12:
		var way := Vector2.from_angle(TAU * (i + 0.5) / 12)
		live.jet(spot(way.x * 2.18, way.y * 2.18, 0.47), spot(way.x * 1.42, way.y * 1.42, 0.42), 0.85, 0.018)
	_solid_round(0, 0, 2.68, 0.53)
	_solid_round(0, 0, 0.9, 2.0)


# Four beds round the fountain. Each has a low hedge all round it and one colour of rose.
func _quarters() -> void:
	var colours := [Flora.Dye.RED, Flora.Dye.YELLOW, Flora.Dye.PINK, Flora.Dye.CREAM]
	for q in 4:
		var middle := q * PI / 2 + PI / 4
		var half_in := PI / 4 - 2.45 / 7.4
		var half_out := PI / 4 - 2.45 / 10.2
		var inner := arc(0, 0, 7.4, middle - half_in, middle + half_in)
		var outer := arc(0, 0, 10.2, middle + half_out, middle - half_out)
		hedge(inner + outer, 0.42, 0.46, true)
		var bed := []
		for i in 5:
			var way := Vector2.from_angle(lerpf(middle - half_in, middle + half_in, 0.08 + 0.21 * i))
			bed.append(Vector3(way.x * 8.8, way.y * 8.8, 2.3))
		border(bed, [[-0.50, &"rose_bush", 0.82, 0.90, [colours[q]]], [0.06, &"rose_bush", 0.86, 1.08, [colours[q]]], [0.60, &"rose_bush", 0.86, 0.95, [colours[q]]]], false)
		# A cone of yew marks each corner of the crossing.
		for side: float in [-1.0, 1.0]:
			var way := Vector2.from_angle(middle + side * (half_in - 0.02))
			plant(&"cypress", way.x * 8.8, way.y * 8.8, 0.36)


# An iron arch over the north and south walks, with roses climbing up both sides to meet in the middle.
func _arch(z: float) -> void:
	const HALF := 2.12
	const TALL := 2.05
	var path := [Vector3(-HALF, -0.05, 0)]
	for i in 9:
		var a := PI * i / 8
		path.append(Vector3(-cos(a) * HALF, TALL + sin(a) * 1.15, 0))
	path.append(Vector3(HALF, -0.05, 0))
	for side: float in [-0.30, 0.30]:
		var hoop := PackedVector3Array()
		for p: Vector3 in path:
			hoop.push_back(p + Vector3(0, 0, z + side))
		mesh.pipe(hoop, 0.028, 0.028, COPPER.darkened(0.25), 7)
	var line_up := PackedVector3Array(path)
	var run := Solids.length(line_up)
	for i in 11:
		var at := _along(line_up, run * (i + 0.5) / 11.0)
		mesh.rod(at.origin + Vector3(0, 0, z - 0.30), at.origin + Vector3(0, 0, z + 0.30), 0.013, COPPER.darkened(0.25), 5)
	var colour: Flora.Dye = [Flora.Dye.PINK, Flora.Dye.CREAM, Flora.Dye.RED, Flora.Dye.CORAL][int(absf(z) * 0.36) % 4]
	var count := 11
	for i in count:
		var at := _along(line_up, run * (i + 0.5) / count)
		_count += 1
		var place := at.origin + at.basis.y * (0.03 if i % 2 else 0.08)
		green.add(&"climber", spot(place.x, z + (0.12 if i % 2 else -0.12), place.y), 0.0, 0.92, Flora.dyed(colour, _count), Vector3(1.12, 1.0, 1.35), at.basis)
	# Bulbs among the leaves, so the walk is not a black tunnel after dark.
	for i in 5:
		var bulb := _along(line_up, run * (0.26 + 0.12 * i)).origin - Vector3.UP * 0.16
		live.lamp(spot(bulb.x, z, bulb.y), Vector3(0.045, 0.06, 0.045), Color("#fff1c9"), 6)
	for side: float in [-1.0, 1.0]:
		_solid(_pose(side * HALF, z, 0.0, 1.0), Vector3(0.12, 2.1, 0.66))
		dyed(&"drift", colour, side * (HALF + 0.42), z, 0.7)


# A place `far` along a line, with X the way it runs and Y away from the middle of the arch.
func _along(path: PackedVector3Array, far: float) -> Transform3D:
	for i in path.size() - 1:
		var run := path[i].distance_to(path[i + 1])
		if far <= run or i == path.size() - 2:
			var x := (path[i + 1] - path[i]).normalized()
			return Transform3D(Basis(x, Vector3(-x.y, x.x, 0), Vector3.BACK), path[i].lerp(path[i + 1], far / run))
		far -= run
	return Transform3D.IDENTITY


# Stone pillars and oak rafters over the west walk.
func _pergola() -> void:
	for i in 5:
		var x := -23.0 + 2.35 * i
		for side: float in [-1.0, 1.0]:
			var z := side * 2.35
			mesh.turn(Vector3(x, 0, z), Vector3.UP, [STONE.darkened(0.14), Vector2(0.27, -0.10), Vector2(0.27, 0.16), STONE, Vector2(0.19, 0.22), Vector2(0.165, 2.36), STONE.lightened(0.15), Vector2(0.26, 2.42), Vector2(0.26, 2.52), Vector2(0.0, 2.52)], 14)
			_solid_round(x, z, 0.24, 2.5)
			for k in 5:
				_count += 1
				var turn := k * 1.9 + i
				green.add(&"climber", spot(x + cos(turn) * 0.13, z + sin(turn) * 0.13, 0.36 + 0.46 * k), 0.0, 0.70 + 0.10 * sin(k * 2.7 + i), Flora.dyed(Flora.Dye.VIOLET if i % 2 else Flora.Dye.PINK, _count),
						Vector3(0.95, 1.0, 1.0), Basis(Vector3.UP, turn) * Basis(Vector3.BACK, PI / 2))
	for side: float in [-1.0, 1.0]:
		_slat(mesh, Vector3(-23.9, 2.60, side * 2.35), Vector3(-12.7, 2.60, side * 2.35), 0.17, 0.17, OAK)
	for i in 15:
		var x := -23.5 + 0.75 * i
		_slat(mesh, Vector3(x, 2.76, -3.0), Vector3(x, 2.76, 3.0), 0.09, 0.17, WOOD.darkened(0.06 * (i % 2)), Vector3.RIGHT)
		for k in 3:
			_count += 1
			var z := -2.4 + 2.4 * k + 0.5 * sin(i * 2.3 + k)
			green.add(&"climber", spot(x, z, 2.92), 0.4 * sin(i * 1.7) + (PI / 2 if k == 1 else 0.0), 1.0, Flora.dyed([Flora.Dye.VIOLET, Flora.Dye.PINK, Flora.Dye.CREAM][(i / 2 + k) % 3], _count), Vector3(1.0, 0.8, 1.2))


func _pond() -> void:
	var shape := PackedVector2Array()
	for i in 44:
		var a := TAU * i / 44
		var r := 4.5 * (1.0 + 0.10 * cos(2.0 * a + 0.5) + 0.07 * sin(3.0 * a))
		shape.push_back(Vector2(cos(a), sin(a)) * r)
	var rim := PackedVector3Array()
	var bed := PackedVector2Array()
	for i in 45:
		var p := shape[i % 44]
		rim.push_back(Vector3(POND.x + p.x * 1.03, 0.17, POND.y + p.y * 1.03))
		if i < 44:
			bed.push_back(POND + p)
	_polygon(bed, 0.03, Color("#41707c"))
	# Coping stones, each a little different from the next.
	for i in 44:
		var a := rim[i]
		var b := rim[i + 1]
		_slat(mesh, a.lerp(b, 0.03), a.lerp(b, 0.97), 0.44, 0.38, STONE.darkened(0.07 * float((i * 7) % 4) / 3.0))
	live.water(spot(POND.x, POND.y, 0.23), shape)
	var koi := [Color("#f07a32"), Color("#fff3e2"), Color("#f2a03a"), Color("#e4562f"), Color("#fff3e2"), Color("#f4c04a"), Color("#ef7f3a")]
	for i in koi.size():
		live.koi(spot(POND.x, POND.y, 0.242), 2.3 + 0.35 * (i % 4), 0.44 + 0.05 * (i % 3), koi[i], Color("#fff3e2") if i % 2 == 0 else Color("#e4562f"))
	live.duck(spot(POND.x, POND.y, 0.235), 2.5, Color("#fff8ea"), Color("#fff8ea"))
	live.duck(spot(POND.x, POND.y, 0.235), 1.7, Color("#a98362"), Color("#2f7a56"))
	live.duck(spot(POND.x, POND.y, 0.235), 3.0, Color("#b3906e"), Color("#a07a58"))
	for at: Array in [[-2.5, -1.7, 1.2], [-1.5, -2.6, 1.0], [2.6, 1.5, 1.15], [3.2, 0.3, 0.9], [-3.2, 0.5, 0.95], [1.5, 2.7, 0.9]]:
		_count += 1
		green.add(&"lily", spot(POND.x + at[0], POND.y + at[1], 0.245), at[0], at[2], _count, Vector3.ONE)
	for i in 9:
		var a := -2.7 + 0.24 * i
		plant(&"reeds", POND.x + cos(a) * 5.6, POND.y + sin(a) * 5.1, 1.1)
	for i in 6:
		var a := -2.6 + 0.37 * i
		plant(&"plumes" if i % 2 else &"shrub", POND.x + cos(a) * 6.6, POND.y + sin(a) * 5.7, 0.85 if i % 2 else 1.1)
	for i in 5:
		var a := 1.9 + 0.36 * i
		dyed(&"drift", Flora.Dye.VIOLET, POND.x + cos(a) * 5.5, POND.y + sin(a) * 5.4, 0.8)
	for i in 22:       # you can step up on the edge, not into the water
		var p := shape[i * 2]
		var q := shape[(i * 2 + 2) % 44]
		var m := POND + (p + q) * 0.515
		_solid(_pose(m.x, m.y, -(q - p).angle(), 0.17), Vector3(p.distance_to(q) + 0.05, 0.38, 0.42))
	_solid_round(POND.x, POND.y, 3.9, 0.2)


func _sundial(x: float, z: float) -> void:
	var at := Vector3(x, 0, z)
	mesh.turn(at, Vector3.UP, [STONE.darkened(0.14), Vector2(1.05, 0.0), Vector2(1.05, 0.14), STONE, Vector2(0.85, 0.16), Vector2(0.85, 0.30), Vector2(0.36, 0.32), Vector2(0.24, 0.46), Vector2(0.19, 0.78),
			Vector2(0.30, 0.94), STONE.lightened(0.18), Vector2(0.60, 1.00), Vector2(0.60, 1.08), GOLD, Vector2(0.54, 1.09), Vector2(0.0, 1.10)], 28)
	# The blade points north.
	var a := at + Vector3(0, 1.10, 0.30)
	var b := at + Vector3(0, 1.10, -0.34)
	var c := at + Vector3(0, 1.56, -0.34)
	mesh.face(a, b, c, IRON)
	mesh.face(c, b, a, IRON)
	mesh.rod(a, c, 0.014, IRON)
	for i in 12:
		var out := Vector3(sin(TAU * i / 12), 0, cos(TAU * i / 12))
		mesh.ball(at + out * 0.45 + Vector3.UP * 1.10, Vector3.ONE * (0.032 if i % 3 == 0 else 0.018), IRON, 6, 4)
	_solid_round(x, z, 1.05, 0.3)
	_solid_round(x, z, 0.6, 1.1)
	for q in 4:
		var middle := q * PI / 2      # the walks come in on the diagonals
		hedge(arc(x, z, 3.55, middle - 0.42, middle + 0.42, 0.7), 0.38, 0.42)
		for ring_at: Array in [[3.0, 0.40, 6], [2.55, 0.36, 5]]:
			for i: int in ring_at[2]:
				var way := Vector2.from_angle(lerpf(middle - ring_at[1], middle + ring_at[1], i / float(ring_at[2] - 1)))
				plant(&"lavender", x + way.x * ring_at[0], z + way.y * ring_at[0], 1.35)


func _edges() -> void:
	# Trees close the garden off from its streets. The hedge in front of them opens at the gates.
	for side: float in [-1.0, 1.0]:
		for x: float in [-23.0, -15.5, -8.0, 8.0, 15.5, 23.0]:
			if side < 0.0 and x > 10.0:
				continue
			tree([&"poplar", &"blossom", &"poplar", &"poplar", &"blossom", &"poplar"][int(x + 23.0) / 8], x, side * 27.6, 0.95 + 0.08 * sin(x))
		hedge([Vector2(-25.0, side * 30.2), Vector2(-14.0, side * 30.2), Vector2(-3.4, side * 30.2)], 0.95, 0.75)
		hedge([Vector2(3.4, side * 30.2), Vector2(14.0, side * 30.2), Vector2(25.0, side * 30.2)], 0.95, 0.75)
		hedge([Vector2(side * 25.2, -29.8), Vector2(side * 25.2, -16.0), Vector2(side * 25.2, -3.4)], 0.95, 0.75)
		hedge([Vector2(side * 25.2, 3.4), Vector2(side * 25.2, 16.0), Vector2(side * 25.2, 29.8)], 0.95, 0.75)
		gate(0, side * 30.6, Vector2(2.35, 0), Flora.Dye.PINK)
		gate(side * 24.8, 0, Vector2(0, 2.35), Flora.Dye.CREAM)
	tree(&"willow", 23.0, -27.0, 1.15)
	# The rise in the north west has the oldest tree in the garden.
	tree(&"oak", -19.0, -16.4, 1.5)
	tree_seat(-19.0, -16.4, 0.41)
	sow(&"meadow", -18.0, -22.5, 4.2, 18, 0.95, 0.5)
	sow(&"daisy", -14.5, -13.0, 3.4, 16, 1.1)
	sow(&"tuft", -20.0, -9.5, 3.4, 14)
	sow(&"tuft", -8.0, -22.0, 4.0, 14, 1.0, 1.4)
	sow(&"tuft", 9.0, 17.0, 4.0, 14, 1.0, 1.4)
	sow(&"daisy", -10.0, 22.5, 3.0, 14, 1.0)
	# An orchard on the other one.
	for at: Array in [[12.4, 18.6, 0.95], [18.6, 11.2, 0.9], [18.2, 21.6, 1.05], [13.6, 24.4, 0.9], [23.4, 14.6, 0.85], [9.0, 23.8, 0.85]]:
		tree(&"blossom", at[0], at[1], at[2])
	sow(&"meadow", 17.0, 18.4, 6.4, 30, 0.85)
	sow(&"daisy", 14.0, 14.5, 4.6, 24, 1.1)
	# Long borders face the south and east walks.
	border([Vector3(-3.5, 13.0, 0.8), Vector3(-4.0, 18.0, 1.6), Vector3(-3.5, 24.0, 0.9)],
			[[0.5, &"rose_bush", 1.0, 1.05, [Flora.Dye.CORAL, Flora.Dye.CREAM]], [-0.5, &"lavender", 0.52, 1.4]])
	border([Vector3(3.5, 13.0, 0.8), Vector3(4.0, 18.0, 1.6), Vector3(3.5, 24.0, 0.9)],
			[[-0.5, &"rose_bush", 1.0, 1.05, [Flora.Dye.CORAL, Flora.Dye.CREAM]], [0.5, &"lavender", 0.52, 1.4]])
	for side: float in [-1.0, 1.0]:
		border([Vector3(13.4, side * 3.2, 0.7), Vector3(17.0, side * 3.7, 1.5), Vector3(22.6, side * 3.2, 0.8)] if side > 0.0 else [Vector3(20.6, side * 3.2, 0.7), Vector3(22.0, side * 3.4, 1.1), Vector3(23.6, side * 3.2, 0.7)],
				[[-0.42, &"drift", 0.66, 0.9, [Flora.Dye.VIOLET, Flora.Dye.PINK]], [0.42, &"drift", 0.66, 0.9, [Flora.Dye.CREAM, Flora.Dye.YELLOW]]])
	for at: Array in [[6.4, 6.4, Color("#ffcf4a")], [-6.4, -6.6, Color("#fff6e6")], [-15.0, 14.0, Color("#9fc4ff")], [16.0, 17.0, Color("#ffcf4a")], [-7.0, 7.0, Color("#f59a3c")], [4.2, 19.0, Color("#fff6e6")]]:
		live.butterfly(spot(at[0], at[1], 1.0), at[2])


func _furniture() -> void:
	for q in 4:
		var way := Vector2.from_angle(q * PI / 2 + PI / 4)
		bench(way.x * 5.35, way.y * 5.35, atan2(-way.x, -way.y))
	bench(7.2, -16.6, PI / 2)
	bench(14.6, -11.2, PI)
	bench(-16.4, 21.4, PI)
	bench(-21.4, 16.4, PI / 2)
	bench(-13.6, -2.75, 0.0)
	bench(12.3, 5.75, -2.0)
	for at: Array in [[-2.45, -17.0], [2.45, 17.0], [-12.6, 2.9], [13.0, -2.5], [2.5, -26.2], [-2.5, 26.2], [23.0, 2.5], [6.8, -23.6], [-11.2, 13.8]]:
		lantern(at[0], at[1])
	glow(0, 0, 2.7, 9.0, 1.7)      # and one over the fountain
	bin(7.2, -2.5)
	bin(-7.4, 2.5)
	bin(8.0, -14.6)
	notice_board(-3.2, 28.2, 0.0, "ROSE GARDENS")
