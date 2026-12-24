extends "res://town/parks/garden.gd"
## Market Square. A village green between the backs of two rows of shops: old trees with seats round
## them, a bandstand strung with lights, and more ways to cross it than the paving allows for.

const MADE_CHAIR := {WOOD: "oak", OAK: "oak"}
const MADE_PICNIC := {
	Color("#fff4e2"): "linen", Color("#e98d84"): "linen", Color("#d8473f"): "linen",      # the checks of the cloth
	Color("#c98d4b"): "wicker", Color("#a86d35"): "wicker", Color("#fffaf0"): "china", Color("#d8a050"): "food",
	# A bottle with its stopper, and a ball with its stripe.
	Color("#7fc0dd"): "glass", Color("#e8574a"): "rubber", IVORY: "rubber",
}


func lay_out() -> void:
	_ground()
	_planting()
	_bandstand(16, 0)
	wheel(Vector3(35, 0, 0))
	round_bed(35, 0, 2.75, 1.0, [[-0.4, &"drift", 0.62, 0.72, [Flora.Dye.YELLOW, Flora.Dye.CORAL]], [0.45, &"drift", 0.62, 0.62, [Flora.Dye.CREAM]]])
	_blossom_bed(0, -20)
	_furniture()


func _ground() -> void:
	mown(PackedVector2Array([Vector2(-19, -13), Vector2(-3, -14), Vector2(12, -14), Vector2(26, -14), Vector2(44, -11), Vector2(45, -4), Vector2(45, 8),
			Vector2(43, 13), Vector2(22, 14), Vector2(8, 14), Vector2(-2, 14), Vector2(-14, 14.5), Vector2(-19.5, 12)]), 0.42)
	# From wall to wall between the shops, and along the front of them. Every end is hidden or is the side of a stripe.
	mown(PackedVector2Array([Vector2(-9, -28), Vector2(12, -28), Vector2(12, -17), Vector2(-9, -17)]), 0.0)
	# The pigeons feed on the level middle of the west walk.
	walk([Vector3(-19, 0, 4.2), Vector3(-14, 0, 4.2), Vector3(-6, 0, 4.2), Vector3(2, 0, 4.4), Vector3(8, 0, 5.4)])
	walk([Vector3(24, 0, 5.0), Vector3(28, 0, 4.2), Vector3(32, 0, 4.6)])
	walk([Vector3(38, 0, 4.6), Vector3(41, 0, 4.2), Vector3(45, 0, 4.2)])
	walk([Vector3(0, -33.1, 4), Vector3(0, -28, 4), Vector3(0, -20, 4), Vector3(-0.5, -13, 3.4), Vector3(-0.7, -7, 3.2), Vector3(0, 0, 4.2)])
	# King Toot's shares a wall with Moe's. The alley through to Walnut is west of the tavern.
	# Start the bend early so the inside edging never folds over itself.
	# The concrete along the three booth windows begins at world z = 70.
	walk([Vector3(0, 0, 3.8), Vector3(-1, 4.2, 2.8), Vector3(-3.4, 7.6, 2.5), Vector3(-6.5, 10.8, 2.2), Vector3(-6.5, 14, 2.2)])
	walk([Vector3(2.4, -18.4, 2.2), Vector3(7.5, -14.8, 1.8), Vector3(15, -13.7, 1.9), Vector3(24, -13.5, 1.9), Vector3(31.0, -10.0, 1.9), Vector3(35, -4, 2.4)])
	walk([Vector3(17, 8, 2.6), Vector3(20.5, 11.4, 1.9), Vector3(27, 12.3, 1.8), Vector3(33, 9.6, 1.9), Vector3(35, 4, 2.4)])
	circle(16, 0, 9)
	circle(35, 0, 5)
	circle(0, -20, 3.9)
	inlay(16, 0, 8.4, 8.75, BRICK.lightened(0.12))
	inlay(16, 0, 5.2, 5.5, BRICK.lightened(0.12))
	for i in 16:
		var out := Vector2.from_angle(TAU * i / 16)
		var side := out.orthogonal() * 0.05
		var a := Vector2(16, 0) + out * 5.5
		var b := Vector2(16, 0) + out * 8.4
		_flat(Vector3(a.x - side.x, INLAY, a.y - side.y), Vector3(b.x - side.x, INLAY, b.y - side.y),
				Vector3(b.x + side.x, INLAY, b.y + side.y), Vector3(a.x + side.x, INLAY, a.y + side.y), EDGING)
	inlay(35, 0, 4.3, 4.6, BRICK.lightened(0.12))
	ways.append(PackedVector3Array([Vector3(4.6, 6.4, 1.8), Vector3(6.6, 6.4, 1.8)]))     # where the picnic lies
	worn([Vector3(-19, -9.5, 0.7), Vector3(-13, -6.2, 0.8), Vector3(-6, -6.0, 0.75), Vector3(-1.5, -9.5, 0.8)])
	worn([Vector3(-19, 9.4, 0.7), Vector3(-14, 5.6, 0.75), Vector3(-6, 5.0, 0.8), Vector3(0.5, 3.0, 0.8)])
	worn([Vector3(1.4, -9, 0.7), Vector3(5, -6.4, 0.75), Vector3(8.4, -4.4, 0.8)])


func _planting() -> void:
	tree(&"oak", -9.6, 9.6, 1.5)
	tree_seat(-9.6, 9.6, 0.42)
	tree(&"oak", 29.2, -5.2, 1.25)
	tree_seat(29.2, -5.2, 0.36)
	tree(&"maple", -10.5, -9.4, 1.32)
	tree(&"blossom", 5.4, -9.3, 1.1)
	tree(&"oak", 27.6, 6.6, 1.05)
	tree(&"blossom", 9.4, 11.4, 0.95)
	tree(&"blossom", 41.6, 9.6, 1.0)
	tree(&"birch", 41.4, -7.6, 1.05)
	tree(&"birch", -16.8, -11.6, 0.95)
	tree(&"blossom", 1.3, 11.5, 1.0)
	tree(&"blossom", 7.2, -26.5, 0.9)
	tree(&"birch", -5.6, -27.0, 0.9)
	# Borders hide the blank backs of the shops. Shrubs stand behind and the flowers come forward.
	var cool := [Flora.Dye.VIOLET, Flora.Dye.PINK, Flora.Dye.CREAM]
	var warm := [Flora.Dye.YELLOW, Flora.Dye.CORAL, Flora.Dye.CREAM, Flora.Dye.RED]
	border([Vector3(-18.6, -15.4, 1.6), Vector3(-14, -15.6, 2.2), Vector3(-9, -15.2, 1.5)],
			[[-0.55, &"shrub", 1.2, 1.25], [0.35, &"drift", 0.72, 0.95, cool]])
	border([Vector3(10.5, -15.9, 1.0), Vector3(15, -15.6, 1.9), Vector3(21, -15.7, 1.7), Vector3(26.4, -14.8, 1.0)],
			[[-0.5, &"shrub", 1.3, 1.2], [-0.2, &"plumes", 3.4, 0.85], [0.42, &"drift", 0.72, 0.95, warm]])
	border([Vector3(29.5, -12.6, 1.4), Vector3(36, -12.2, 2.2), Vector3(44, -12.6, 1.4)],
			[[-0.5, &"rose_bush", 1.0, 1.15, [Flora.Dye.PINK, Flora.Dye.CREAM]], [0.42, &"drift", 0.72, 0.95, cool]])
	border([Vector3(44, 13.7, 1.2), Vector3(37, 13.6, 2.0), Vector3(29, 14.2, 1.1)],
			[[-0.45, &"shrub", 1.25, 1.2], [0.45, &"drift", 0.72, 0.95, warm]])
	border([Vector3(20.6, 15.6, 1.2), Vector3(15, 15.0, 2.2), Vector3(9.6, 16.0, 1.1)],
			[[-0.5, &"rose_bush", 1.0, 1.1, [Flora.Dye.YELLOW, Flora.Dye.CORAL]], [0.42, &"drift", 0.72, 0.95, cool]])
	border([Vector3(-12.4, 16.6, 1.0), Vector3(-16, 16.2, 1.9), Vector3(-19.4, 16.6, 1.2)],
			[[-0.45, &"shrub", 1.2, 1.2], [0.42, &"drift", 0.72, 0.95, warm]])
	# Three curved beds hold the bandstand. The gaps are where people walk in.
	for span: Array in [[-2.75, -1.95], [-1.25, -0.42], [2.05, 2.75], [0.42, 1.0]]:
		var bed := []
		for i in 5:
			var way := Vector2.from_angle(lerpf(span[0], span[1], i / 4.0))
			bed.append(Vector3(16 + way.x * 10.3, way.y * 10.3, 1.0 + 0.7 * sin(PI * i / 4.0)))
		border(bed, [[-0.42, &"drift", 0.62, 0.85, [Flora.Dye.RED, Flora.Dye.CREAM]], [0.42, &"drift", 0.66, 1.0, [Flora.Dye.YELLOW, Flora.Dye.CORAL]]])
	border([Vector3(-17.2, -3.5, 0.7), Vector3(-13.5, -4.0, 1.7), Vector3(-9.6, -3.4, 0.7)],
			[[0.42, &"drift", 0.62, 0.8, warm], [-0.42, &"lavender", 0.52, 1.45]])
	border([Vector3(-17.2, 3.5, 0.7), Vector3(-14.5, 4.0, 1.4), Vector3(-11.6, 3.4, 0.7)],
			[[-0.42, &"drift", 0.62, 0.8, cool], [0.42, &"lavender", 0.52, 1.45]])
	# The mower goes round these.
	sow(&"meadow", 1.3, 11.5, 1.9, 17, 1.0, 0.55)
	sow(&"daisy", -14.0, 11.5, 3.2, 16, 1.1)
	sow(&"daisy", 7.0, -20.5, 2.6, 12, 1.0)
	sow(&"meadow", 8.3, -23.0, 2.4, 9, 0.9, 1.5)
	sow(&"meadow", -5.6, -23.5, 2.2, 8, 0.9, 1.7)
	# The greenway: long grass and bulbs either side, and nothing on the line from the front door.
	for side: float in [-1.0, 1.0]:
		border([Vector3(side * 2.7, -31.5, 0.6), Vector3(side * 3.0, -29.0, 1.25), Vector3(side * 2.7, -26.4, 0.6)], [[0.0, &"drift", 0.60, 0.9, cool if side < 0.0 else warm]])
		sow(&"tuft", side * 6.0, -27.0, 3.0, 12, 1.0, 1.6)
	sow(&"daisy", -4.4, -30.0, 1.6, 8, 1.1)
	sow(&"daisy", 22.0, -9.6, 3.2, 14, 1.0, 0.5)
	sow(&"tuft", 4.0, 9.0, 4.4, 16)
	sow(&"tuft", -14.0, 7.6, 4.0, 14)
	sow(&"tuft", -8.0, -7.5, 5.5, 26, 1.0)
	sow(&"tuft", 27.0, 4.0, 5.0, 18, 1.0, 0.5)


func _furniture() -> void:
	for at: Array in [[-7.6, -3.0, 0.0], [-7.6, 3.0, PI], [3.0, -12.0, -PI / 2 - 0.1], [27.0, -2.95, 0.0], [43.0, 2.95, PI], [27.6, -14.3, 0.35], [39.0, 3.9, 2.4]]:
		bench(at[0], at[1], at[2])
	# These four face the band.
	for turn: float in [PI / 4, 3 * PI / 4, 5 * PI / 4, 7 * PI / 4]:
		var way := Vector2.from_angle(turn)
		bench(16 + way.x * 7.75, way.y * 7.75, atan2(-way.x, -way.y))
	for i in 8:
		var way := Vector2.from_angle(TAU * (i + 0.5) / 8)
		var x := 16 + way.x * 8.55
		var z := way.y * 8.55
		lantern(x, z)
		festoon(Vector3(16 + way.x * 4.35, 3.72, way.y * 4.35), Vector3(x, 3.40, z), 0.55)
	for at: Array in [[-11.4, 2.7], [-2.7, -2.9], [2.7, -25.4], [-2.3, -14.6], [31.4, -3.4], [40.2, -2.9], [8.2, 13.6]]:
		lantern(at[0], at[1])
	bin(-9.2, -2.9)
	bin(25.4, -2.9)
	bin(2.8, 4.4)
	drinking_fountain(2.9, -3.2)
	notice_board(-15.0, -2.75, 0.0, "MARKET SQUARE")
	_picnic(5.6, 6.4, 0.5)


# Evaluates a point on the picnic blanket: 0.018 m flat under every prop, two soft diagonal folds in the open
# fabric, rounded outer corners and a soft rolled hem dropping down onto the grass.
func _cloth_point(u: float, v: float) -> Vector3:
	const HALF := 0.90
	const CORNER := 0.048
	const HEM := 0.052
	var px := u
	var pz := v
	# Softly round the four outer corners.
	var ax := absf(u) - (HALF - CORNER)
	var az := absf(v) - (HALF - CORNER)
	if ax > 0.0 and az > 0.0:
		var d := Vector2(ax, az).length()
		if d > CORNER:
			var sc := CORNER / d
			px = signf(u) * (HALF - CORNER + ax * sc)
			pz = signf(v) * (HALF - CORNER + az * sc)
	var edge_d := minf(HALF - absf(px), HALF - absf(pz))
	var y := 0.018
	if edge_d < HEM:
		var t := clampf(1.0 - edge_d / HEM, 0.0, 1.0)
		# Gentle lip up before rolling smoothly down to meet the turf.
		y = 0.018 + 0.004 * sin(t * PI) - 0.016 * t * t
	# Keep the cloth completely flat beneath the plates, bottle and wicker basket.
	var clear := 1.0
	for keep: Array in [[-0.35, 0.25, 0.16, 0.28], [0.30, 0.42, 0.16, 0.28], [-0.05, -0.25, 0.09, 0.20], [0.40, -0.42, 0.30, 0.44]]:
		var dist := Vector2(px - keep[0], pz - keep[1]).length()
		clear = minf(clear, smoothstep(keep[2], keep[3], dist))
	var hem_fade := smoothstep(0.012, 0.11, edge_d)
	var mask := clear * hem_fade
	# Two soft diagonal fabric ridges across the open areas of the blanket.
	var d1 := ((px + 0.44) * 0.78 + (pz - 0.22) * 0.63) / 0.072
	var s1 := ((px + 0.44) * -0.63 + (pz - 0.22) * 0.78) / 0.56
	var fold1 := 0.015 * exp(-d1 * d1) * maxf(0.0, 1.0 - s1 * s1)
	var d2 := ((px - 0.12) * -0.58 + (pz - 0.52) * 0.81) / 0.068
	var s2 := ((px - 0.12) * 0.81 + (pz - 0.52) * 0.58) / 0.62
	var fold2 := 0.013 * exp(-d2 * d2) * maxf(0.0, 1.0 - s2 * s2)
	y += (fold1 + fold2) * mask
	return Vector3(px, y, pz)


func _cloth_normal(u: float, v: float) -> Vector3:
	const EPS := 0.008
	var pu := _cloth_point(clampf(u + EPS, -0.90, 0.90), v) - _cloth_point(clampf(u - EPS, -0.90, 0.90), v)
	var pv := _cloth_point(u, clampf(v + EPS, -0.90, 0.90)) - _cloth_point(u, clampf(v - EPS, -0.90, 0.90))
	var n := pv.cross(pu)
	return n.normalized() if n.length_squared() > 1e-10 else Vector3.UP


# Somebody has gone to look at the ducks.
func _picnic(x: float, z: float, yaw: float) -> void:
	var saved := mesh.frame
	mesh.frame = saved * _pose(x, z, yaw)
	var things := Solids.new()
	things.land = land
	things.made = MADE_PICNIC
	things.frame = mesh.frame
	var park := mesh
	mesh = things
	const SUB := 7
	var checks := [Color("#fff4e2"), Color("#e98d84"), Color("#d8473f")]
	for i in 6:
		for j in 6:
			var tint: Color = checks[int(i % 2 == 0) + int(j % 2 == 0)]
			var first := things._points.size()
			var u0 := -0.90 + 0.30 * i
			var v0 := -0.90 + 0.30 * j
			for r in SUB + 1:
				var v := v0 + 0.30 * r / SUB
				for c in SUB + 1:
					var u := u0 + 0.30 * c / SUB
					things._points.push_back(things.frame * _cloth_point(u, v))
					things._normals.push_back(things.frame.basis * _cloth_normal(u, v))
					things._colors.push_back(tint)
			var stride := SUB + 1
			for r in SUB:
				for c in SUB:
					var a := first + r * stride + c
					things._indices.append_array([a, a + 1, a + stride + 1, a, a + stride + 1, a + stride])
			if things.made:
				things._piece(first, Vector3.RIGHT)
	mesh.sweep(PackedVector3Array([Vector3(0.40, 0.02, -0.42), Vector3(0.40, 0.26, -0.42)]), [Color("#c98d4b"), Vector2.ZERO, Vector2(0.9, 0), Vector2(1.0, 0.03), Vector2(1.08, 0.2),
			Color("#a86d35"), Vector2(1.13, 0.2), Vector2(1.13, 0.24), Vector2(0.0, 0.24)], 16, Vector2(0.27, 0.19))
	mesh.pipe(Solids.flow([Vector3(0.12, 0.22, -0.42), Vector3(0.22, 0.45, -0.42), Vector3(0.40, 0.53, -0.42), Vector3(0.58, 0.45, -0.42), Vector3(0.68, 0.22, -0.42)], 4), 0.018, 0.018, Color("#a86d35"), 8)
	for plate: Array in [[-0.35, 0.25], [0.30, 0.42]]:
		mesh.turn(Vector3(plate[0], 0.018, plate[1]), Vector3.UP, [
				Color("#fffaf0"), Vector2(0.078, 0.0), Vector2(0.130, 0.019), Vector2(0.134, 0.022),
				Vector2(0.131, 0.0245), Vector2(0.124, 0.024), Vector2(0.095, 0.0205),
				Color("#fffaf0").darkened(0.08), Vector2(0.089, 0.012), Vector2(0.083, 0.0065),
				Color("#fffaf0"), Vector2(0.050, 0.005), Vector2(0.0, 0.0045)], 40)
	mesh.ball(Vector3(-0.35, 0.054, 0.25), Vector3(0.05, 0.035, 0.05), Color("#d8a050"), 16, 10)
	mesh.turn(Vector3(-0.05, 0.018, -0.25), Vector3.UP, [Color("#7fc0dd"), Vector2(0.045, 0), Vector2(0.05, 0.16), Vector2(0.02, 0.21), IVORY, Vector2(0.024, 0.21), Vector2(0.024, 0.24), Vector2(0, 0.24)], 20)
	mesh.frame = saved
	mesh.ball(Vector3(x + 2.1, 0.13, z - 0.7), Vector3.ONE * 0.14, Color("#e8574a"), 16, 10)
	mesh.hoop(Vector3(x + 2.1, 0.13, z - 0.7), Vector3(0.3, 1, 0.2), 0.128, 0.022, IVORY, 20, 6)
	mesh = park
	things.bake(_parent, "Picnic", app.landscape.outdoors, 60.0)
	outings.append(_parent.get_child(-1))


func _bandstand(x: float, z: float) -> void:
	var at := Vector3(x, 0, z)
	# The floor is paving, plain like the walk round it. The alpha marks a floor that stays dry to its edge (outdoors.gdshader).
	mesh.made = {}
	mesh.turn(at, Vector3.UP, [Color(EDGING, 0.92), Vector2(4.55, 0.0), Vector2(4.55, 0.030), Color(IVORY, 0.92), Vector2(4.40, 0.034), Vector2(0.0, 0.034)], 32)
	mesh.made = MADE
	# The roof: a scalloped fascia, a bell curve of copper and a little lantern on top.
	mesh.turn(at, Vector3.UP, [IVORY, Vector2(0.0, 3.52), Vector2(4.62, 3.46), BRICK, Vector2(4.80, 3.46), Vector2(4.80, 3.70), GOLD, Vector2(4.90, 3.72), Vector2(4.90, 3.79),
			COPPER, Vector2(4.80, 3.82), Vector2(3.70, 4.12), Vector2(2.50, 4.62), Vector2(1.50, 5.26), Vector2(0.92, 5.92), IVORY, Vector2(0.80, 5.92), Vector2(0.80, 6.58),
			GOLD, Vector2(1.05, 6.60), Vector2(1.05, 6.68), COPPER, Vector2(0.98, 6.70), Vector2(0.62, 7.02), Vector2(0.24, 7.42), GOLD, Vector2(0.08, 7.52), Vector2(0.05, 7.72)], 32)
	mesh.ball(at + Vector3.UP * 7.80, Vector3.ONE * 0.13, GOLD, 10, 7)
	# The drip line is a hand farther out than the floor. The map stops just inside it, so that none of its
	# square cells shows on the paving.
	app.weather.cover.shade_round(spot(x, z, 3.46), 4.46)
	for i in 8:
		var turn := TAU * (i + 0.5) / 8
		var out := Vector3(cos(turn), 0, sin(turn))
		var foot := at + out * 4.05
		mesh.turn(foot, Vector3.UP, [BRICK, Vector2(0.21, 0.0), Vector2(0.21, 0.34), IVORY, Vector2(0.15, 0.40), Vector2(0.105, 0.55), Vector2(0.095, 3.0), GOLD, Vector2(0.15, 3.05), Vector2(0.15, 3.12), IVORY, Vector2(0.12, 3.16), Vector2(0.12, 3.52)], 12)
		_solid(_pose(foot.x, foot.z, -turn, 1.75), Vector3(0.26, 3.5, 0.26))
		mesh.box(at + out * 0.80 + Vector3.UP * 6.25, Vector3(0.2, 0.5, 0.2), IRON)
		# Curved braces carry the eaves. A rail closes every side but the four with a walk.
		var next := at + Vector3(cos(turn + TAU / 8), 0, sin(turn + TAU / 8)) * 4.05
		for pair: Array in [[foot, next], [next, foot]]:
			var a: Vector3 = pair[0]
			var b: Vector3 = pair[1]
			mesh.pipe(Solids.flow([a + Vector3.UP * 2.72, a.lerp(b, 0.10) + Vector3.UP * 3.10, a.lerp(b, 0.24) + Vector3.UP * 3.32, a.lerp(b, 0.40) + Vector3.UP * 3.42], 4), 0.045, 0.035, IVORY, 6)
		for k in 10:      # scallops along the eaves
			var a := TAU * (i * 10 + k) / 80
			mesh.ball(at + Vector3(cos(a) * 4.80, 3.47, sin(a) * 4.80), Vector3(0.17, 0.16, 0.17), BRICK if k % 2 else IVORY, 8, 5)
		if i % 2 == 0:
			for y: float in [0.28, 0.92]:
				mesh.rod(foot + Vector3.UP * y, next + Vector3.UP * y, 0.035, BRICK, 7)
			for k in range(1, 12):
				var p := foot.lerp(next, k / 12.0)
				mesh.turn(p, Vector3.UP, [IVORY, Vector2(0.018, 0.28), Vector2(0.032, 0.52), Vector2(0.018, 0.66), Vector2(0.018, 0.92)], 6)
			var middle := foot.lerp(next, 0.5)
			_solid(_pose(middle.x, middle.z, PI / 2 - turn - TAU / 16, 0.5), Vector3(foot.distance_to(next), 1.0, 0.1))
	for i in 12:      # and a ring of bulbs under the roof
		var way := Vector2.from_angle(TAU * i / 12)
		live.lamp(spot(x + way.x * 2.6, z + way.y * 2.6, 3.42), Vector3(0.06, 0.07, 0.06), Color("#fff1c9"), 6)
	glow(x, z, 3.0, 9.0, 2.6)
	for chair: Array in [[-1.2, -0.7, 0.5], [0.0, -1.3, 0.0], [1.2, -0.7, -0.5]]:
		_chair(x + chair[0], z + chair[1], chair[2])
		var stand := _pose(x + chair[0], z + chair[1], chair[2]) * Vector3(0, 0, 0.75)
		mesh.rod(stand, stand + Vector3.UP * 1.05, 0.014, IRON)
		for leg in 3:
			mesh.rod(stand + Vector3.UP * 0.22, stand + Vector3(sin(leg * TAU / 3), 0.0, cos(leg * TAU / 3)) * 0.22 + Vector3.UP * 0.035, 0.011, IRON)
		var saved := mesh.frame
		mesh.frame = saved * Transform3D(Basis(Vector3.UP, chair[2] + PI) * Basis(Vector3.RIGHT, -0.35), stand + Vector3.UP * 1.12)
		mesh.box(Vector3.ZERO, Vector3(0.46, 0.32, 0.018), IRON)
		mesh.box(Vector3(0, 0.0, 0.014), Vector3(0.36, 0.25, 0.012), Color("#fff8e6"))
		mesh.frame = saved


func _chair(x: float, z: float, yaw: float) -> void:
	var at := _pose(x, z, yaw)
	var saved := mesh.frame
	mesh.frame = saved * at
	mesh.made = MADE_CHAIR
	for side: float in [-0.18, 0.18]:
		mesh.rod(Vector3(side, 0.03, 0.18), Vector3(side, 0.45, 0.15), 0.016, OAK)
		mesh.pipe(PackedVector3Array([Vector3(side, 0.03, -0.21), Vector3(side, 0.45, -0.17), Vector3(side, 0.88, -0.24)]), 0.016, 0.014, OAK, 6)
	_slat(mesh, Vector3(-0.215, 0.462, 0), Vector3(0.215, 0.462, 0), 0.40, 0.035, WOOD)
	for y: float in [0.66, 0.82]:
		_slat(mesh, Vector3(-0.19, y, -0.20 - (y - 0.6) * 0.14), Vector3(0.19, y, -0.20 - (y - 0.6) * 0.14), 0.024, 0.08, WOOD)
	mesh.made = MADE
	mesh.frame = saved
	_solid(at * _pose(0, 0, 0, 0.24), Vector3(0.42, 0.48, 0.42))


# The front door of 742 looks straight down the greenway at the door of the tavern. This bed stands
# between them, so the tavern appears only as you walk round. Its tree and its shrubs keep their leaves,
# because the view has to stay shut in winter too.
func _blossom_bed(x: float, z: float) -> void:
	var p := Vector3(x, 0, z)
	mesh.made = MADE_MASONRY
	mesh.turn(p, Vector3.UP, [BRICK, Vector2(1.62, 0.0), Vector2(1.62, 0.32), IVORY, Vector2(1.72, 0.33), Vector2(1.75, 0.38), Vector2(1.72, 0.44), Vector2(1.48, 0.45), SOIL, Vector2(1.44, 0.38), Vector2(0.0, 0.46)], 32)
	mesh.made = MADE
	_solid_round(x, z, 1.70, 0.45)
	_solid_round(x, z, 1.35, 2.0)
	var raised := spot(x, z, 0.40)
	green.add(&"magnolia", raised, 0.6, 1.10, Flora.dyed(Flora.Dye.PINK, 1), Vector3.ONE)
	for i in 6:
		var way := Vector2.from_angle(i * TAU / 6 + 0.3)
		green.add(&"shrub", raised + Vector3(way.x * 0.62, 0, way.y * 0.62), i * 1.3, 1.0, i * 7 + 1, Vector3(1.0, 1.95, 1.0))
	for i in 11:
		var way := Vector2.from_angle(i * TAU / 11)
		green.add(&"drift", raised + Vector3(way.x * 1.18, 0, way.y * 1.18), i * 1.9, 0.72, Flora.dyed([Flora.Dye.CREAM, Flora.Dye.YELLOW, Flora.Dye.RED][i % 3], i), Vector3.ONE)
