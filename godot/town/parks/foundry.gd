extends "res://town/parks/garden.gd"
## Foundry Park. The works closed and the grass came back: a siding with one flat wagon left on it, the
## old water tank, birches coming up through cinders. A hollow in the south east fills when it rains.

const CINDER := Color("#c9b19c")
const RUST := Color("#9a4f35")
const HOLLOW := Vector2(17.0, 15.0)      # the dip is in terrain.gd, MOUNDS
const YARD := Vector2(12.0, -12.0)

# The siding, the relics and the plank walk.
const MADE_WORKS := {
	RUST: "iron", Color("#b98a72"): "iron", IRON: "iron", OAK: "timber", STONE: "stone", SOIL: "soil",
	BRICK: "painted_wood", IVORY: "painted_wood",      # the beam of the buffer and its stripes
	# WOOD that the weather has turned grey: the deck of the wagon, and the planks of the walk.
	Color(171.05 / 255, 127.05 / 255, 99.6 / 255): "timber", Color(172.15 / 255, 122.15 / 255, 90.8 / 255): "timber",
	Color("#d8c39a"): "denim",      # the rope along the walk
}
const MADE_PLAY := {
	Color("#d8473f"): "painted_metal", Color("#3f8fd9"): "painted_metal", GOLD: "painted_metal", IRON: "iron",
	Color("#c23f38"): "rubber", Color("#8b8f9f"): "steel",      # the grips and the axle of the seesaw
	Color("#5cae5c"): "painted_wood", WOOD: "timber", OAK: "timber",
	Color("#4f8fd0"): "plastic", Color("#f4dda6"): "soil", Color("#e6c98a"): "soil",      # a bucket and sand
}


func lay_out() -> void:
	_ground()
	_siding()
	_tank(Vector3(-12, 0, -12))
	# The last thing poured here, on end on its plinth.
	plinth(Vector3(-12, 0, 12), "THE LAST CASTING")
	mesh.made = MADE_WORKS
	_cast(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-12, 3.18, 12)), 1.5)
	mesh.made = MADE
	_relics()
	_rain_garden()
	_playground()
	_planting()
	_furniture()


func _ground() -> void:
	mown(PackedVector2Array([Vector2(-20, 3), Vector2(4, 3), Vector2(4, 28), Vector2(-14, 29), Vector2(-20, 14)]), 0.9)
	mown(PackedVector2Array([Vector2(3, -4), Vector2(28, -4), Vector2(28, -19), Vector2(3, -21)]), -0.5)
	walk([Vector3(-35, 0, 3), Vector3(-26, 0.8, 3), Vector3(-14, 0.4, 3), Vector3(0, 0, 3.4), Vector3(12, -0.8, 3), Vector3(25, 0.2, 3), Vector3(35, 0, 3)], CINDER)
	walk([Vector3(0, -32, 3), Vector3(0.6, -24, 2.8), Vector3(1.2, -12, 2.8), Vector3(0, 0, 3.4), Vector3(-1.4, 11, 2.8), Vector3(-0.6, 22, 2.8), Vector3(0, 32, 3)], CINDER)
	circle(0, 0, 4.0, CINDER)
	inlay(0, 0, 2.9, 3.2, BRICK.lightened(0.10))
	circle(-12, 12, 4.2, CINDER)
	circle(-12, -12, 5.0, CINDER)
	# One long loop links the tank, the wheel, the rain garden and the playground.
	walk([Vector3(-12, -8, 2.0), Vector3(-16.4, -3.4, 1.8), Vector3(-17.4, 3.6, 1.8), Vector3(-13.6, 9.4, 2.0)], CINDER)
	walk([Vector3(-9.0, 14.0, 2.0), Vector3(-4.6, 17.6, 1.8), Vector3(-0.8, 19.4, 1.8)], CINDER)
	walk([Vector3(-0.8, 21.0, 1.8), Vector3(6.0, 25.4, 1.8), Vector3(16.0, 27.4, 1.8), Vector3(26.0, 23.0, 1.8), Vector3(28.4, 13.0, 1.8), Vector3(26.0, 4.0, 1.8), Vector3(24.4, 0.6, 2.0)], CINDER)
	walk([Vector3(1.4, -13.6, 2.0), Vector3(4.6, -13.0, 1.8), Vector3(5.5, -12.6, 2.0)], CINDER)
	walk([Vector3(18.6, -11.0, 2.2), Vector3(22.0, -8.0, 1.8), Vector3(23.6, -1.4, 2.0)], CINDER)
	worn([Vector3(-34, 8.6, 0.7), Vector3(-27, 10.6, 0.8), Vector3(-20.5, 8.0, 0.8), Vector3(-17.6, 4.6, 0.8)])
	worn([Vector3(1.6, 8.0, 0.7), Vector3(6.4, 8.2, 0.8), Vector3(12.0, 5.4, 0.8), Vector3(16.0, 0.8, 0.8)])
	for at: Array in [[-28, -14, 3.4], [-22, -25, 3.0], [6, -27, 2.6], [30, -8, 2.6], [-29, 26, 3.0]]:
		patch(at[0], at[1], at[2], Color("#a7937f"))


# --- the old works ---------------------------------------------------------------------------------

func _siding() -> void:
	# The line comes in from the west and stops at a buffer beside the tank. Grass has filled the bed.
	var line_at := Solids.flow([Vector3(-35, 0, -14.4), Vector3(-28, 0, -17.2), Vector3(-20, 0, -19.4), Vector3(-10, 0, -20.2), Vector3(-3.0, 0, -20.2)], 9)
	var bed := PackedVector3Array()
	for p in line_at:
		bed.push_back(Vector3(p.x, p.z, 2.5 + 0.3 * sin(p.x * 1.7)))
	_ribbon(bed, PATCH, Color("#a7937f"))
	var run := Solids.length(line_at)
	var count := int(run / 0.68)
	mesh.made = MADE_WORKS
	for i in count:
		var at := _track(line_at, (i + 0.5) * run / count)
		var saved := mesh.frame
		mesh.frame = saved * at * _pose(0, 0.05 * sin(i * 3.1), 0.03 * sin(i * 5.3))
		_slat(mesh, Vector3(0, 0.035, -1.05), Vector3(0, 0.035, 1.05), 0.24, 0.12, OAK.darkened(0.14 + 0.05 * (i % 3)), Vector3.RIGHT)
		mesh.frame = saved
		if i % 3 == 1:
			var side := 1.25 if i % 2 else -1.25
			var tuft := at * Vector3(0.2, 0, side)
			plant(&"tuft", tuft.x, tuft.z, 1.1)
		if i % 7 == 2:
			var weed := at * Vector3(0.3, 0, 0.0)
			plant(&"daisy", weed.x, weed.z, 0.9)
	for side: float in [-0.72, 0.72]:
		var rail := PackedVector3Array()
		for i in 61:
			var p := _track(line_at, run * i / 60.0) * Vector3(0, 0, side)
			rail.push_back(p)
		for part: Array in [[0.115, 0.065, 0.02, RUST.darkened(0.15)], [0.155, 0.02, 0.05, RUST.darkened(0.15)], [0.215, 0.038, 0.022, Color("#b98a72")]]:
			var lifted := PackedVector3Array()
			for p in rail:
				lifted.push_back(p + Vector3.UP * part[0])
			mesh.sweep(lifted, [part[3], Vector2(1, 0), Vector2(1, Solids.length(lifted))], 6, Vector2(part[1], part[2]), Vector3.BACK)
	_buffer(_track(line_at, run - 0.2))
	_wagon(_track(line_at, run - 8.4))
	mesh.made = MADE
	_track_solid(line_at, run)


func _track_solid(line_at: PackedVector3Array, run: float) -> void:
	for i in 9:
		var at := _track(line_at, run * (i + 0.5) / 9.0)
		for side: float in [-0.72, 0.72]:
			_solid(at * _pose(0, side, 0, 0.11), Vector3(run / 9.0, 0.24, 0.1))


# A place along the track with X the way it runs.
func _track(path: PackedVector3Array, far: float) -> Transform3D:
	for i in path.size() - 1:
		var run := path[i].distance_to(path[i + 1])
		if far <= run or i == path.size() - 2:
			var x := (path[i + 1] - path[i]).normalized()
			return Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), path[i].lerp(path[i + 1], far / run))
		far -= run
	return Transform3D.IDENTITY


func _buffer(at: Transform3D) -> void:
	var saved := mesh.frame
	mesh.frame = saved * at
	for side: float in [-0.72, 0.72]:
		_slat(mesh, Vector3(0.3, -0.05, side), Vector3(0.3, 1.12, side), 0.24, 0.24, OAK)
		_slat(mesh, Vector3(1.5, 0.0, side), Vector3(0.4, 0.95, side), 0.17, 0.17, OAK.darkened(0.1))
		mesh.turn(Vector3(0.12, 1.02, side), Vector3.LEFT, [IRON, Vector2(0.07, -0.05), Vector2(0.07, 0.16), Vector2(0.20, 0.18), Vector2(0.20, 0.24), Vector2(0.0, 0.27)], 14)
	_slat(mesh, Vector3(0.12, 1.02, -1.15), Vector3(0.12, 1.02, 1.15), 0.20, 0.34, BRICK, Vector3.RIGHT)
	for i in 4:
		_slat(mesh, Vector3(0.012, 1.02, -0.84 + 0.56 * i), Vector3(0.012, 1.02, -0.70 + 0.56 * i), 0.03, 0.30, IVORY, Vector3.RIGHT)
	mesh.frame = saved
	_solid(at * _pose(0.6, 0, 0, 0.6), Vector3(1.6, 1.2, 2.3))


# A four wheeled flat wagon that nobody came back for. The park has filled it with flowers.
func _wagon(at: Transform3D) -> void:
	var saved := mesh.frame
	mesh.frame = saved * at
	for x: float in [-1.75, 1.75]:
		for side: float in [-1.0, 1.0]:
			var hub := Vector3(x, 0.66, side * 0.72)
			mesh.turn(hub - Vector3.BACK * 0.06 * side, Vector3.BACK * side, [RUST.darkened(0.2), Vector2(0.0, 0.0), Vector2(0.47, 0.0), Vector2(0.47, 0.03), Vector2(0.42, 0.05), Vector2(0.42, 0.13),
					RUST.lightened(0.08), Vector2(0.36, 0.13), Vector2(0.34, 0.09), Vector2(0.13, 0.09), Vector2(0.13, 0.17), Vector2(0.0, 0.18)], 22)
			mesh.box(hub + Vector3(0, 0.12, side * 0.17), Vector3(0.34, 0.34, 0.12), IRON)
			for spring in 3:
				_slat(mesh, hub + Vector3(-0.44 + 0.09 * spring, 0.34 - 0.045 * spring, side * 0.17), hub + Vector3(0.44 - 0.09 * spring, 0.34 - 0.045 * spring, side * 0.17), 0.09, 0.04, IRON.lightened(0.08))
		mesh.rod(Vector3(x, 0.66, -0.72), Vector3(x, 0.66, 0.72), 0.06, IRON, 8)
	for side: float in [-1.0, 1.0]:
		_slat(mesh, Vector3(-2.95, 1.10, side * 0.86), Vector3(2.95, 1.10, side * 0.86), 0.13, 0.24, RUST)
		for x: float in [-2.6, -0.9, 0.9, 2.6]:
			mesh.box(Vector3(x, 1.24, side * 1.21), Vector3(0.09, 0.20, 0.05), IRON)
		for end: float in [-1.0, 1.0]:
			mesh.turn(Vector3(end * 2.98, 1.08, side * 0.72), Vector3.RIGHT * end, [IRON, Vector2(0.06, 0.0), Vector2(0.06, 0.26), Vector2(0.17, 0.28), Vector2(0.17, 0.33), Vector2(0.0, 0.36)], 12)
	for end: float in [-1.0, 1.0]:
		_slat(mesh, Vector3(end * 2.95, 1.08, -1.12), Vector3(end * 2.95, 1.08, 1.12), 0.12, 0.30, RUST.darkened(0.08), Vector3.RIGHT)
	for i in 17:
		_slat(mesh, Vector3(-2.80 + 0.35 * i, 1.27, -1.20), Vector3(-2.80 + 0.35 * i, 1.27, 1.20), 0.325, 0.075, WOOD.lerp(Color("#a59a94"), 0.45).darkened(0.05 * (i * 5 % 3)), Vector3.RIGHT)
	# Two crates of earth on the deck.
	for x: float in [-1.45, 1.35]:
		for row in 3:
			for side: float in [-1.0, 1.0]:
				_slat(mesh, Vector3(x - 1.12, 1.40 + 0.14 * row, side * 0.80), Vector3(x + 1.12, 1.40 + 0.14 * row, side * 0.80), 0.05, 0.13, OAK.lightened(0.04 * (row % 2)))
				_slat(mesh, Vector3(x + side * 1.12, 1.40 + 0.14 * row, -0.80), Vector3(x + side * 1.12, 1.40 + 0.14 * row, 0.80), 0.05, 0.13, OAK.lightened(0.04 * (row % 2)), Vector3.RIGHT)
		mesh.box(Vector3(x, 1.50, 0), Vector3(2.2, 0.36, 1.56), SOIL)
	mesh.frame = saved
	for x: float in [-1.45, 1.35]:
		for i in 8:
			var p := at * Vector3(x - 0.75 + 0.5 * (i % 4), 0, -0.34 + 0.68 * (i / 4))
			_count += 1
			green.add(&"drift", spot(p.x, p.z, 1.62), i, 0.78, Flora.dyed([Flora.Dye.CORAL, Flora.Dye.YELLOW, Flora.Dye.RED, Flora.Dye.CREAM][(i + int(x > 0.0)) % 4], _count), Vector3.ONE)
	_solid(at * _pose(0, 0, 0, 0.65), Vector3(6.0, 1.3, 2.4))
	for x: float in [-1.45, 1.35]:
		_solid(at * _pose(x, 0, 0, 1.52), Vector3(2.3, 0.46, 1.66))


# The restored water tank on its trestle.
func _tank(p: Vector3) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var foot := p + Vector3(sx * 2.75, 0, sz * 2.75)
			var head := p + Vector3(sx * 2.25, 9.0, sz * 2.25)
			_slat(mesh, foot - Vector3.UP * 0.05, head, 0.46, 0.46, OAK)
			mesh.turn(foot, Vector3.UP, [STONE.darkened(0.12), Vector2(0.58, -0.10), Vector2(0.56, 0.22), STONE, Vector2(0.46, 0.30), Vector2(0.0, 0.30)], 14)
			_solid(Transform3D(Basis.IDENTITY, p + Vector3(sx * 2.6, 2.0, sz * 2.6)), Vector3(0.62, 4.0, 0.62))
	for y: float in [3.1, 6.2]:
		var half := lerpf(2.75, 2.25, y / 9.0)
		var low := lerpf(2.75, 2.25, (y - 2.8) / 9.0)
		for side: float in [-1.0, 1.0]:
			_slat(mesh, p + Vector3(-half, y, side * half), p + Vector3(half, y, side * half), 0.18, 0.30, OAK.darkened(0.12))
			_slat(mesh, p + Vector3(side * half, y, -half), p + Vector3(side * half, y, half), 0.18, 0.30, OAK.darkened(0.12), Vector3.RIGHT)
			mesh.rod(p + Vector3(-low, y - 2.8, side * low), p + Vector3(half, y, side * half), 0.04, IRON)
			mesh.rod(p + Vector3(low, y - 2.8, side * low), p + Vector3(-half, y, side * half), 0.04, IRON)
			mesh.rod(p + Vector3(side * low, y - 2.8, -low), p + Vector3(side * half, y, half), 0.04, IRON)
			mesh.rod(p + Vector3(side * low, y - 2.8, low), p + Vector3(side * half, y, -half), 0.04, IRON)
	for i in 7:
		_slat(mesh, p + Vector3(-3.7, 9.08, -3.0 + i), p + Vector3(3.7, 9.08, -3.0 + i), 0.26, 0.24, OAK.darkened(0.06 * (i % 2)))
	mesh.turn(p, Vector3.UP, [IRON, Vector2(0.0, 9.2), Vector2(3.95, 9.2), BRICK, Vector2(3.95, 9.3), Vector2(3.80, 13.7), IVORY, Vector2(4.05, 13.72), Vector2(4.08, 13.90), COPPER, Vector2(4.30, 13.88), Vector2(3.0, 14.75),
			Vector2(1.4, 15.65), Vector2(0.32, 16.20), GOLD, Vector2(0.20, 16.22), Vector2(0.12, 16.62), Vector2(0.0, 16.66)], 36)
	for i in 36:       # staves
		var out := Vector3(sin(TAU * i / 36), 0, cos(TAU * i / 36))
		_slat(mesh, p + out * 3.94 + Vector3.UP * 9.28, p + out * 3.80 + Vector3.UP * 13.7, 0.60, 0.07, BRICK.darkened(0.05 * (i * 7 % 3)), Vector3.UP.cross(out))
	for y: float in [9.75, 11.0, 12.25, 13.3]:
		mesh.hoop(p + Vector3.UP * y, Vector3.UP, 3.99 - (y - 9.3) * 0.034, 0.045, IRON, 40, 6)
	mesh.made = {}      # a sign, to be read from the street
	mesh.box(p + Vector3(0, 11.6, 3.98), Vector3(5.27, 1.22, 0.30), IVORY)
	mesh.made = MADE
	mesh.lettering("FOUNDRY PARK", p + Vector3(0, 11.6, 4.14), 4.82, 0.83, IRON)
	# The spout swings out over the siding on the north side.
	mesh.pipe(Solids.flow([p + Vector3(0, 9.4, -3.7), p + Vector3(0, 9.0, -4.6), p + Vector3(0, 7.4, -5.6), p + Vector3(0, 5.2, -6.2)], 5), 0.17, 0.15, IRON, 10)
	mesh.turn(p + Vector3(0, 5.25, -6.2), Vector3.DOWN, [IRON, Vector2(0.17, 0.0), Vector2(0.24, 0.35), GOLD, Vector2(0.26, 0.36), Vector2(0.26, 0.42), IRON, Vector2(0.20, 0.42), Vector2(0.0, 0.3)], 12)
	mesh.pipe(PackedVector3Array([p + Vector3(0, 9.2, 0), p + Vector3(0, -0.05, 0)]), 0.16, 0.16, IRON, 10)
	_solid_round(p.x, p.z, 0.2, 3.0)
	# A ladder up the west side, with a cage nobody trusts.
	for side: float in [-0.22, 0.22]:
		mesh.rod(p + Vector3(-2.98, 0.0, side), p + Vector3(-4.12, 13.8, side), 0.03, IRON)
	for i in 34:
		var t := (i + 1) / 35.0
		var at := p + Vector3(lerpf(-2.98, -4.12, t), 13.8 * t, 0)
		mesh.rod(at - Vector3.BACK * 0.22, at + Vector3.BACK * 0.22, 0.018, IRON, 5)


# --- water, play and planting ----------------------------------------------------------------------

func _rain_garden() -> void:
	var floor_y: float = land.height(_origin.x + HOLLOW.x, _origin.z + HOLLOW.y)
	live.hollow(Vector3(_origin.x + HOLLOW.x, land.G + floor_y + 0.20, _origin.z + HOLLOW.y), 8.0, 0.24)
	patch(HOLLOW.x, HOLLOW.y, 5.6, Color("#a7937f"), 0.95, 0.002)
	for i in 46:
		var a := i * 2.4
		var r := 2.7 + 3.1 * fmod(i * 0.618, 1.0)
		var size := 0.10 + 0.22 * fmod(i * 0.37, 1.0)
		boulder(HOLLOW.x + cos(a) * r, HOLLOW.y + sin(a) * r, Vector3(size * 1.2, size * 0.62, size), STONE.lerp(Color("#a7937f"), fmod(i * 0.41, 1.0)))
	for i in 30:
		var a := i * 0.21 + 0.25 * sin(i * 3.0)
		var r := 3.6 + 1.2 * fmod(i * 0.618, 1.0)
		if absf(wrapf(a - 2.5, -PI, PI)) > 0.5:      # leave a place to stand and look
			plant([&"reeds", &"plumes", &"reeds"][i % 3], HOLLOW.x + cos(a) * r, HOLLOW.y + sin(a) * r, 0.95 if i % 3 != 1 else 0.62)
	for i in 26:
		var a := i * 0.245
		var r := 6.0 + 0.9 * sin(i * 2.2)
		if absf(sin(a + 0.09)) * r < 1.6:      # the plank walk
			continue
		plant(&"meadow", HOLLOW.x + cos(a) * r, HOLLOW.y + sin(a) * r, 0.9)
	# A plank walk crosses the middle, high enough to stay dry.
	mesh.made = MADE_WORKS
	var from := Vector2(HOLLOW.x - 9.2, HOLLOW.y + 0.8)
	var to := Vector2(HOLLOW.x + 9.4, HOLLOW.y - 0.8)
	var way := (to - from).normalized()
	var across := way.orthogonal()
	var top := _origin.y + maxf(land.height(_origin.x + from.x, _origin.z + from.y), land.height(_origin.x + to.x, _origin.z + to.y)) + 0.10
	var run := from.distance_to(to)
	var boards := int(run / 0.30)
	# How far the deck is above the ground at `u` of its length. Both ends come down to the grass.
	var deck := func(u: float) -> float:
		var at := from.lerp(to, u)
		var ground: float = _origin.y + land.height(_origin.x + at.x, _origin.z + at.y)
		return lerpf(ground + 0.05, top, smoothstep(0.0, 1.8, minf(u, 1.0 - u) * run)) - ground
	for i in boards:
		var u := (i + 0.5) / boards
		var at := from.lerp(to, u)
		var y: float = deck.call(u)
		_slat(mesh, Vector3(at.x - across.x * 0.72, y, at.y - across.y * 0.72), Vector3(at.x + across.x * 0.72, y, at.y + across.y * 0.72), 0.27, 0.06,
				WOOD.lerp(Color("#a59a94"), 0.35).darkened(0.05 * (i * 5 % 3)), Vector3(way.x, 0, way.y))
	const POSTS := 9
	for side: float in [-0.70, 0.70]:
		var last := Vector3.INF
		for i in POSTS:
			var u := (i + 0.5) / POSTS
			var post := from.lerp(to, u) + across * side
			var y: float = deck.call(u)
			mesh.pipe(PackedVector3Array([Vector3(post.x, -0.1, post.y), Vector3(post.x, y + 0.82, post.y)]), 0.06, 0.055, OAK, 8)
			mesh.ball(Vector3(post.x, y + 0.84, post.y), Vector3(0.075, 0.05, 0.075), OAK.lightened(0.08), 8, 5)
			var knot := Vector3(post.x, y + 0.72, post.y)
			if last != Vector3.INF:      # a rope from post to post
				var rope := Solids.flow([last, last.lerp(knot, 0.5) - Vector3.UP * 0.12, knot], 4)
				mesh.pipe(rope, 0.022, 0.022, Color("#d8c39a"), 6)
				_solid(_pose((last.x + knot.x) * 0.5, (last.z + knot.z) * 0.5, -way.angle(), y + 0.45), Vector3(run / POSTS, 0.9, 0.06))
			last = knot
	mesh.made = MADE
	# Three flat stretches of floor: a ramp, the level middle and a ramp.
	var stops := [0.0, 1.8 / run, 1.0 - 1.8 / run, 1.0]
	for i in 3:
		var a := from.lerp(to, stops[i])
		var b := from.lerp(to, stops[i + 1])
		var ya: float = deck.call(stops[i]) + land.height(_origin.x + a.x, _origin.z + a.y)
		var yb: float = deck.call(stops[i + 1]) + land.height(_origin.x + b.x, _origin.z + b.y)
		var m := (a + b) * 0.5
		var tilt := atan2(yb - ya, a.distance_to(b))
		_solid(Transform3D(Basis(Vector3.UP, -way.angle()) * Basis(Vector3.BACK, tilt), Vector3(m.x, (ya + yb) * 0.5 - land.height(_origin.x + m.x, _origin.z + m.y) - 0.05, m.y)),
				Vector3(Vector2(a.distance_to(b), yb - ya).length() + 0.04, 0.16, 1.44))
	ways.append(PackedVector3Array([Vector3(from.x, from.y, 1.5), Vector3(to.x, to.y, 1.5)]))
	worn([Vector3(-0.6, 17.6, 0.8), Vector3(3.6, 16.4, 0.8), Vector3(from.x + 0.3, from.y, 1.1)])
	worn([Vector3(to.x - 0.3, to.y, 1.1), Vector3(27.6, 13.6, 1.0)])


# What the park found in the grass: a crucible, now full of flowers, and gears too heavy to steal.
func _relics() -> void:
	mesh.made = MADE_WORKS
	mesh.turn(Vector3.ZERO, Vector3.UP, [STONE.darkened(0.14), Vector2(1.45, 0.0), Vector2(1.45, 0.16), STONE, Vector2(1.32, 0.20), Vector2(0.0, 0.20)], 28)
	mesh.turn(Vector3.ZERO, Vector3.UP, [IRON, Vector2(0.62, 0.18), Vector2(0.80, 0.30), Vector2(1.02, 0.80), Vector2(1.08, 1.16), IRON.lightened(0.10), Vector2(1.20, 1.18), Vector2(1.22, 1.30),
			Vector2(1.10, 1.33), SOIL, Vector2(1.00, 1.20), Vector2(0.0, 1.26)], 28)
	mesh.hoop(Vector3(0, 0.72, 0), Vector3.UP, 1.03, 0.045, RUST, 28, 6)
	for side: float in [-1.0, 1.0]:
		mesh.rod(Vector3(side * 1.0, 0.92, 0), Vector3(side * 1.42, 0.92, 0), 0.11, RUST, 12)
	_solid_round(0, 0, 1.15, 1.3)
	for i in 10:
		var way := Vector2.from_angle(TAU * i / 7) * (0.72 if i < 7 else 0.25)
		_count += 1
		green.add(&"drift", spot(way.x, way.y, 1.20), i * 1.3, 0.86, Flora.dyed([Flora.Dye.CORAL, Flora.Dye.YELLOW, Flora.Dye.RED][i % 3], _count), Vector3.ONE)
	for at: Array in [[-24.2, -3.6, 1.25, 0.5, 1.15], [-22.0, -4.4, 0.72, 1.9, 1.30], [8.4, 9.8, 1.05, -0.6, 1.20], [-6.4, 20.6, 0.85, 2.4, 1.25]]:
		_gear(at[0], at[1], at[2], at[3], at[4])
	mesh.made = MADE


# A cast gear that leans in the grass with its foot buried.
func _gear(x: float, z: float, r: float, yaw: float, lean: float) -> void:
	_cast(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lean), Vector3(x, r * sin(lean) * 0.72, z)), r)
	for i in 5:
		var way := Vector2.from_angle(i * 1.3 + yaw) * r * 0.8
		plant(&"meadow" if i % 2 else &"tuft", x + way.x, z + way.y, 0.8)


func _cast(at: Transform3D, r: float) -> void:
	var saved := mesh.frame
	mesh.frame = saved * at
	mesh.turn(Vector3(0, -0.09, 0), Vector3.UP, [RUST, Vector2(r * 0.72, 0.0), Vector2(r * 0.96, 0.0), Vector2(r, 0.03), Vector2(r, 0.15), Vector2(r * 0.96, 0.18), Vector2(r * 0.72, 0.18), RUST.darkened(0.2), Vector2(r * 0.72, 0.0)], 32)
	mesh.turn(Vector3(0, -0.12, 0), Vector3.UP, [RUST.lightened(0.06), Vector2(r * 0.10, 0.0), Vector2(r * 0.22, 0.0), Vector2(r * 0.22, 0.24), Vector2(r * 0.10, 0.24), IRON, Vector2(r * 0.10, 0.0)], 18)
	var teeth := int(r * 16.0)
	for i in teeth:
		var out := Vector3(cos(TAU * i / teeth), 0, sin(TAU * i / teeth))
		_slat(mesh, out * r * 0.97, out * (r + 0.13), 0.15, 0.17, RUST.darkened(0.04 * (i % 2)), Vector3.UP.cross(out))
	for i in 5:
		var out := Vector3(cos(TAU * i / 5), 0, sin(TAU * i / 5))
		mesh.strut(out * r * 0.18, out * r * 0.76, r * 0.075, RUST.darkened(0.08), 8)
	mesh.frame = saved
	_solid(at, Vector3(r * 1.9, 0.2, r * 1.9))


func _playground() -> void:
	var x := YARD.x
	var z := YARD.y
	_polygon(ring(x, z, 7.0, 80, 0.06, 0.82), EDGE, WOOD.darkened(0.1))
	_polygon(ring(x, z, 6.8, 80, 0.06, 0.82), FILL + 0.003, Color("#c98f5c"))
	for i in 60:       # bark chips
		var at := Vector2.from_angle(i * 2.4) * 6.0 * sqrt((i + 0.5) / 60.0)
		patch(x + at.x, z + at.y * 0.8, 0.10 + 0.05 * (i % 3), Color("#b0764a") if i % 2 else Color("#dba873"), 0.5, INLAY + 0.002)
	mesh.made = MADE_PLAY
	_swings(x - 2.6, z - 2.4)
	_slide(x + 3.0, z + 0.4)
	_seesaw(x - 2.4, z + 2.9, 0.35)
	# A sand pit with a bucket left in it.
	_polygon(ring(x + 3.4, z - 3.2, 1.45, 24), INLAY + 0.004, Color("#f4dda6"))
	mesh.hoop(Vector3(x + 3.4, 0.08, z - 3.2), Vector3.UP, 1.5, 0.10, OAK, 24, 7)
	mesh.turn(Vector3(x + 3.0, 0.03, z - 3.0), Vector3.UP, [Color("#4f8fd0"), Vector2(0.0, 0.0), Vector2(0.09, 0.0), Vector2(0.125, 0.20), Vector2(0.135, 0.21), Color("#f4dda6"), Vector2(0.115, 0.18), Vector2(0.0, 0.18)], 14)
	for i in 3:
		mesh.turn(Vector3(x + 3.5 + 0.26 * i, 0.02, z - 3.5 + 0.1 * (i % 2)), Vector3.UP, [Color("#e6c98a"), Vector2(0.13, 0.0), Vector2(0.10, 0.17), Vector2(0.0, 0.19)], 12)
	mesh.made = MADE


func _swings(x: float, z: float) -> void:
	const TALL := 2.45
	for side: float in [-1.85, 1.85]:
		for lean: float in [-0.95, 0.95]:
			mesh.pipe(PackedVector3Array([Vector3(x + side, -0.05, z + lean), Vector3(x + side * 0.97, TALL, z)]), 0.055, 0.05, Color("#d8473f"), 9)
			_solid(_pose(x + side, z + lean * 0.62, 0, 0.8), Vector3(0.14, 1.6, 0.5))
		mesh.ball(Vector3(x + side * 0.97, TALL, z), Vector3.ONE * 0.085, GOLD, 10, 7)
	mesh.rod(Vector3(x - 1.8, TALL, z), Vector3(x + 1.8, TALL, z), 0.05, Color("#d8473f"), 10)
	for k in 2:
		var at := x - 0.85 + 1.7 * k
		var seat := Solids.new()
		var belt := Solids.flow([Vector3(-0.225, -1.895, 0), Vector3(-0.13, -1.935, 0), Vector3(0, -1.9425, 0), Vector3(0.13, -1.935, 0), Vector3(0.225, -1.895, 0)], 4)
		swing(seat, 0.05, 0.21, belt, 0.19, Color("#3f8fd9") if k else GOLD, Color("#8b8f9f"), IRON)
		for side: float in [-0.21, 0.21]:      # a strap round the beam holds each hook
			seat.turn(Vector3(side - 0.02, 0, 0), Vector3.RIGHT, [Color("#8b8f9f"), Vector2(0.048, 0), Vector2(0.058, 0.005), Vector2(0.058, 0.035), Vector2(0.048, 0.04)], 16)
		live.solid(seat, Transform3D(Basis.IDENTITY, spot(at, z, TALL)), Lively.SWING, Vector2(1, 0))
		_solid(_pose(at, z, 0, 0.52), Vector3(0.5, 0.08, 0.2))


# One swing under a beam at the origin: a rubber belt on two covered cables, with bare links at both ends. `low` is
# where the hooks come out, `out` how far apart they are. The school's swings hang the same way (grounds.gd).
static func swing(shape: Solids, low: float, out: float, belt: PackedVector3Array, wide: float, tint: Color, metal: Color, cover: Color) -> void:
	const PITCH := 0.0266      # from link to link, each pulling on the next
	const COVERED := Vector2(0.0125, 0.038)
	var lines := []
	for p in belt:      # the corners of the belt are cut round
		var half := wide * 0.5 - 0.0125 - 0.03 * pow(maxf(0.0, 1.0 - absf(absf(p.x) - absf(belt[0].x)) / 0.07), 2.0)
		lines.push_back(PackedVector2Array([Vector2(-half, 0), Vector2(half, 0)]))
	sheet(shape, belt, lines, 0.025, tint, Vector3.FORWARD)
	for end: Vector3 in [belt[0], belt[-1]]:
		var hold := Vector3(signf(end.x) * out, -low, 0)
		shape.pipe(Solids.flow([hold + Vector3(0, 0.01, 0), hold + Vector3(0, -0.012, 0), hold + Vector3(0.0147, -0.0265, 0), hold + Vector3(0.0147, -0.0435, 0),
				hold + Vector3(0, -0.052, 0), hold + Vector3(-0.0147, -0.0435, 0), hold + Vector3(-0.0147, -0.0265, 0)], 3), 0.006, 0.005, metal, 6)
		var head := hold + Vector3(0, -0.0593, 0)
		var up := (head - end).normalized()
		var side := up.cross(Vector3.FORWARD)
		# A bent bar holds the belt. The end of the belt is rolled round it.
		var corner := Vector3(0, 0, wide * 0.5 - 0.008)
		var foot := end + up * wide * 0.6
		shape.pipe(Solids.bend([end, end + corner, foot, end - corner, end], [0.014, 0.012, 0.014], 0.6), 0.006, 0.006, metal, 6)
		shape.turn(end - corner * 0.84, corner, [tint, Vector2.ZERO, Vector2(0.014, 0.002), Vector2(0.019, 0.008),
				Vector2(0.019, corner.z * 1.68 - 0.008), Vector2(0.014, corner.z * 1.68 - 0.002), Vector2(0, corner.z * 1.68)], 10)
		var saved := shape.frame
		for i in 8:
			var at := head - up * PITCH * i if i < 4 else foot + up * PITCH * (i - 4)
			shape.frame = saved * Transform3D(Basis(side, up * 1.4, side.cross(up)), at)
			shape.hoop(Vector3.ZERO, Vector3.BACK if i % 2 == int(i < 4) else Vector3.RIGHT, 0.0135, 0.004, metal, 10, 5)
		shape.frame = saved
		var from := head - up * (PITCH * 3.0 + 0.004)
		var run := from.distance_to(foot) - PITCH * 3.0 - 0.004
		shape.turn(from, -up, [metal, Vector2.ZERO, Vector2(0.015, 0.001), Vector2(0.0185, 0.006), Vector2(0.0185, 0.034), COVERED, cover, COVERED,
				Vector2(COVERED.x, run - COVERED.y), metal, Vector2(COVERED.x, run - COVERED.y), Vector2(0.0185, run - 0.034), Vector2(0.0185, run - 0.006), Vector2(0.015, run - 0.001), Vector2(0, run)], 10)


# A sheet of one thickness with a round rim, laid along a path. Every point of the path has a line of its own: the
# sheet's middle from left to right, seen from the far end. sweep() can only follow with a round section.
static func sheet(shape: Solids, path: PackedVector3Array, lines: Array, thick: float, tint: Color, across: Vector3) -> void:
	var frames := Solids._frames(path, across)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for j in range(-2, path.size() + 2):
		var i := clampi(j, 0, path.size() - 1)
		var past := PI * 0.25 * (j - i)      # two smaller rings close either end
		var at := path[i] + frames[i].z * sin(past) * thick * 0.5
		var line: PackedVector2Array = lines[i]
		var last := line.size() - 1
		var ring := PackedVector3Array()
		for back in 2:
			for n in line.size():
				var k := last - n if back else n
				var out := (line[mini(k + 1, last)] - line[maxi(k - 1, 0)]).normalized().orthogonal() * (-1.0 if back else 1.0)
				for turned in (4 if n == last else 1):
					var q := line[k] + out.rotated(PI * 0.25 * turned) * cos(past) * thick * 0.5
					ring.push_back(at + frames[i].x * q.x + frames[i].y * q.y)
		rings.push_back(ring)
		tints.push_back(tint)
	shape.skin(rings, tints)


func _slide(x: float, z: float) -> void:
	var red := Color("#d8473f")
	var blue := Color("#3f8fd9")
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			mesh.pipe(PackedVector3Array([Vector3(x + sx, -0.05, z + sz), Vector3(x + sx, 2.65, z + sz)]), 0.055, 0.055, blue, 9)
	_slat(mesh, Vector3(x - 0.55, 1.52, z), Vector3(x + 0.55, 1.52, z), 1.10, 0.07, WOOD)
	mesh.turn(Vector3(x, 2.58, z), Vector3.UP, [red.darkened(0.2), Vector2(0.0, 0.02), Vector2(0.98, 0.0), red, Vector2(0.98, 0.05), Vector2(0.55, 0.42), Vector2(0.0, 0.92)], 20)
	mesh.ball(Vector3(x, 3.54, z), Vector3.ONE * 0.10, GOLD, 10, 7)
	for side: float in [-0.5, 0.5]:
		for y: float in [1.85, 2.2]:
			mesh.rod(Vector3(x - 0.5, y, z + side), Vector3(x + 0.5, y, z + side), 0.03, blue)
	# The chute runs out to the south east, with a lip on each side.
	var chute := Solids.flow([Vector3(x + 0.45, 1.58, z), Vector3(x + 0.95, 1.42, z), Vector3(x + 2.1, 0.62, z), Vector3(x + 2.7, 0.33, z), Vector3(x + 3.15, 0.30, z)], 4)
	mesh.sweep(chute, [GOLD, Vector2(1, 0), Vector2(1, Solids.length(chute))], 10, Vector2(0.27, 0.030), Vector3.BACK)
	for side: float in [-0.27, 0.27]:
		var lip := PackedVector3Array()
		for p in chute:
			lip.push_back(p + Vector3(0, 0.08, side))
		mesh.pipe(lip, 0.045, 0.045, red, 8)
	mesh.rod(Vector3(x + 2.75, -0.05, z), Vector3(x + 2.75, 0.32, z), 0.05, blue)
	for i in 6:
		mesh.rod(Vector3(x - 1.05 + 0.095 * i, 0.22 + 0.25 * i, z - 0.30), Vector3(x - 1.05 + 0.095 * i, 0.22 + 0.25 * i, z + 0.30), 0.03, GOLD)
	for side: float in [-0.32, 0.32]:
		mesh.pipe(PackedVector3Array([Vector3(x - 1.15, -0.05, z + side), Vector3(x - 0.52, 1.58, z + side), Vector3(x - 0.50, 2.2, z + side)]), 0.04, 0.04, blue, 8)
	_solid(_pose(x, z, 0, 0.8), Vector3(1.15, 1.6, 1.15))
	_solid(_pose(x + 1.8, z, 0, 0.35), Vector3(2.6, 0.7, 0.6))


func _seesaw(x: float, z: float, yaw: float) -> void:
	var saved := mesh.frame
	mesh.frame = saved * _pose(x, z, yaw)
	mesh.turn(Vector3(0, 0, 0), Vector3.UP, [Color("#3f8fd9"), Vector2(0.24, -0.04), Vector2(0.22, 0.08), Vector2(0.09, 0.40), Vector2(0.09, 0.455), Vector2(0.076, 0.478), Vector2(0.0, 0.488)], 20)
	mesh.frame = mesh.frame * Transform3D(Basis(Vector3.BACK, 0.19), Vector3(0, 0.54, 0))
	var board := mesh.frame
	_slat(mesh, Vector3(-1.75, 0, 0), Vector3(1.75, 0, 0), 0.24, 0.07, Color("#5cae5c"))
	for side: float in [-1.0, 1.0]:
		# The seat is wider than the board, so it has an underside too.
		mesh.frame = board * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(side * 1.54, 0, 0))
		mesh.raise(Solids.plate(Vector2(0.36, 0.32), 0.09, 5), Vector2.ZERO, [GOLD, Vector2(1.0, 0.034), Vector2(0.08, 0.034), Vector2(0.0, 0.044), Vector2(0.0, 0.064), Vector2(0.03, 0.075), Vector2(0.10, 0.080), Vector2(1.0, 0.081)])
		# One of two plates under the board. The axle runs through them and the top of the cone.
		mesh.frame = board * Transform3D(Basis.IDENTITY, Vector3(-0.0144, -0.075, side * 0.100))
		mesh.raise(Solids.plate(Vector2(0.15, 0.13), 0.055, 4), Vector2.ZERO, [IRON, Vector2(1.0, -0.007), Vector2(0.05, -0.007), Vector2(0.0, -0.004), Vector2(0.0, 0.004), Vector2(0.05, 0.007), Vector2(1.0, 0.007)])
		mesh.frame = board
		mesh.turn(Vector3(-0.0144, -0.075, side * 0.09), Vector3.BACK * side, [Color("#8b8f9f"), Vector2(0.032, 0.0), Vector2(0.032, 0.035), Vector2(0.026, 0.043), Vector2(0.0, 0.047)], 14)
		mesh.turn(Vector3(side * 1.18, 0.033, 0), Vector3.UP, [IRON, Vector2(0.048, 0.0), Vector2(0.046, 0.008), Vector2(0.026, 0.016), Vector2(0.021, 0.03), Vector2(0.021, 0.25)], 12)
		mesh.turn(Vector3(side * 1.18, 0.28, -0.05), Vector3.BACK, [IRON, Vector2(0.0, 0.0), Vector2(0.027, 0.004), Vector2(0.027, 0.096), Vector2(0.0, 0.1)], 12)
		for hand: float in [-1.0, 1.0]:
			mesh.turn(Vector3(side * 1.18, 0.28, hand * 0.045), Vector3.BACK * hand, [Color("#c23f38"), Vector2(0.027, 0.0), Vector2(0.034, 0.004), Vector2(0.034, 0.012), Vector2(0.025, 0.018),
					Vector2(0.026, 0.100), Vector2(0.032, 0.108), Vector2(0.031, 0.118), Vector2(0.018, 0.125), Vector2(0.0, 0.127)], 16)
	mesh.frame = saved
	_solid(_pose(x, z, yaw, 0.35), Vector3(3.4, 0.5, 0.3))


func _planting() -> void:
	# Birches seeded themselves along the siding and up both rises.
	for at: Array in [[-31, -22, 1.05], [-27.4, -24.6, 0.9], [-23.6, -27.4, 1.1], [-17.6, -26.2, 0.95], [-30.4, -9.0, 1.0], [-26.6, -9.8, 0.8],
			[23.4, -24.0, 1.1], [27.6, -21.4, 0.95], [29.4, -26.0, 1.05], [20.4, -28.2, 0.85], [-30.6, 28.0, 0.95], [-20.4, 28.4, 1.0]]:
		tree(&"birch", at[0], at[1], at[2])
	for at: Array in [[-29.6, 14.6, 1.05], [31.6, 26.6, 1.1], [30.8, 6.6, 0.95], [11.6, 30.0, 1.0], [-10.4, -28.6, 1.05], [9.6, -28.0, 0.9]]:
		tree(&"pine", at[0], at[1], at[2])
	tree(&"oak", -23.4, 22.4, 1.45)
	tree_seat(-23.4, 22.4, 0.40)
	tree(&"maple", -5.2, 25.6, 1.15)
	tree(&"maple", 30.6, -13.4, 1.05)
	tree(&"oak", 5.6, 13.4, 1.0)
	tree(&"willow", 24.0, 22.4, 0.95)
	tree(&"maple", -23.6, 6.4, 1.0)
	for at: Array in [[-28, -14.0, 4.6, 24], [-19.0, -24.4, 4.0, 18], [-5.0, -25.6, 4.0, 16], [25.6, -24.0, 5.4, 28], [-27.4, 22.6, 5.0, 24], [30.6, 15.6, 3.2, 14], [13.0, 24.0, 2.4, 9], [-31.6, 5.4, 2.6, 9], [31.4, -4.6, 2.6, 9]]:
		sow(&"meadow", at[0], at[1], at[2], at[3], 1.05)
	for at: Array in [[-24.6, -13.4, 2.6, 6], [-15.0, -23.6, 2.4, 5], [4.2, -23.4, 1.8, 4], [30.4, -18.0, 2.2, 5], [-18.6, 18.4, 1.8, 4], [-31.0, 19.4, 2.0, 4], [32.0, 10.6, 1.6, 4]]:
		sow(&"plumes", at[0], at[1], at[2], at[3], 0.95)
	var rusty := [Flora.Dye.CORAL, Flora.Dye.YELLOW]
	for side: float in [-1.0, 1.0]:
		border([Vector3(side * 4.6, 3.2, 0.6), Vector3(side * 5.0, 4.4, 1.3), Vector3(side * 3.6, 5.6, 0.7)], [[0.0, &"drift", 0.62, 0.95, rusty]])
		border([Vector3(side * 4.6, -3.2, 0.6), Vector3(side * 5.2, -4.6, 1.3), Vector3(side * 4.4, -5.8, 0.7)], [[0.0, &"drift", 0.62, 0.95, [Flora.Dye.VIOLET, Flora.Dye.CREAM]]])
	round_bed(-12, 12, 2.75, 1.0, [[-0.4, &"lavender", 0.5, 1.4], [0.45, &"drift", 0.62, 0.66, [Flora.Dye.CREAM, Flora.Dye.YELLOW]]])
	for at: Array in [[-24, -5.0, 4.4, 18], [8.6, 5.6, 4.0, 14], [-5.0, -5.6, 3.6, 12], [8.0, 19.6, 4.6, 16], [22, 5.0, 3.6, 12], [-14.0, 22.0, 5.0, 18]]:
		sow(&"tuft", at[0], at[1], at[2], at[3])
	sow(&"daisy", -26.0, 6.4, 3.0, 13, 1.1, 0.6)
	sow(&"daisy", 10.0, 3.8, 3.0, 13, 1.1, 0.4)


func _furniture() -> void:
	for at: Array in [[-20.0, -2.2, 0.0], [9.0, 2.2, PI], [20.4, -2.8, 0.0], [-3.5, 14.6, PI / 2], [13.4, -4.6, PI], [-9.0, 17.0, PI], [7.0, 21.8, PI / 2 + 0.7]]:
		bench(at[0], at[1], at[2])
	picnic_table(-7.4, 6.6, 0.3)
	picnic_table(-19.6, 12.4, 0.9)
	picnic_table(6.2, -5.4, 0.2)
	for at: Array in [[-24.0, 2.9], [-9.0, -2.0], [8.0, -2.9], [24.4, -2.4], [-1.2, -9.6], [-3.4, 8.2], [1.9, 25.2], [2.8, -26.0], [-8.0, -8.0], [29.6, 9.6], [4.0, -15.4], [19.9, -12.8]]:
		lantern(at[0], at[1])
	for at: Array in [[-21.8, -1.9], [10.8, 1.6], [3.2, -8.2], [-3.4, 12.6]]:
		bin(at[0], at[1])
	drinking_fountain(3.4, -10.6)
	notice_board(-31.0, -2.6, 0.0, "FOUNDRY PARK")
