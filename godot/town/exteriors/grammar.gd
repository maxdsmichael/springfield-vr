extends RefCounted
## What every house on Evergreen Terrace shares, in metres above its own lawn. Number 742 sets these.
## A house stays itself through its storeys, gable, wall colour, porch roof, shutters, fence and tree.
## The functions build the shared parts, so one change here reaches every house.

const Batch = preload("res://town/exteriors/batch.gd")

const HOMES := ["house", "milhouse", "flanders"]

# The front door: one leaf. The leaf, its collider and the hole in the wall all read these.
const DOOR_HALF := 0.5
const DOOR_TALL := 2.1

# The porch reaches out over the step on two posts, which stand clear of the door.
# The generated houses have smaller gardens, so theirs is shorter.
const PORCH_WIDE := 2.4
const PORCH_REACH := 1.8
const PORCH_SHORT := 1.55
const PORCH_UNDER := 2.5
const PORCH_EAVE := 0.14
const PORCH_END := 0.12      # the beam runs this far past the middle of each end post
const POST_X := 1.08
const POST := 0.12
const BEAM := 0.12

# Roofs, in degrees. Low roofs over big boxes stop at RISE_MOST.
const PITCH_LOW := 30.0
const PITCH_HIGH := 36.0
const PITCH_PORCH := 28.0
const RISE_MOST := 3.4
const EAVE := 0.4
const VERGE := 0.28
const FASCIA := 0.14
const COURSE := 0.48

# Trim is the house's own roof colour, darkened. Never plain black. On 742 the step is 0.19, but
# its roof is brighter than most.
const TRIM_DARK := 0.3
const UNDER_DARK := 0.12   # undersides are always in shade, so they start out lighter
const CASING := 0.08
const RING := 0.087

# Grass always shows between the walk and the drive.
const WALK := 1.35
const DRIVE := 2.4
# Both the paving and the headless drainage plan need the edges of 742's double drive.
const HOME_DRIVE := Vector2(11.47, 16.37)

# Walls you can walk behind stand this far outside their plot, clear of the room's own.
const FACE := 0.065

# The neighbours' garages, seen from above and measured from the middle of the front door on the face
# of the wall: x along the street, z towards it. Walls, colliders and drives all read these. The east
# wall of Flanders' ends inside the wall of the house.
const GARAGES := {
	"flanders": Rect2(-7.1, -8.665, 3.57, 7.0),
	"milhouse": Rect2(4.8, -18.745, 3.4, 5.2),
}
const GARAGE_WALL := 2.6


static func trim(tiles: Color) -> Color:
	return tiles.darkened(TRIM_DARK)


# Where the porch posts stand, left and right of the door. Milhouse's porch stretches away from
# the bay window beside it.
static func porch_posts(kind: String) -> Array:
	return [-1.8, 0.89] if kind == "milhouse" else [-POST_X, POST_X]


# How high a porch roof may rise before it meets a sill or the main gutter.
static func porch_room(h: float) -> float:
	var floors := maxi(1, roundi(h / 3.15))
	return h / floors + (.68 if floors > 1 else -.01) - PORCH_UNDER - FASCIA


# Which roof a house has on its porch: 0 a gable, 1 one plain slope, 2 a hip. It is drawn from the name.
# The holiday badges hang on the front of it (town/seasons/festivals/mounts.gd).
static func porch_style(id: String, h: float) -> int:
	var style := hash("porch/" + id) % 3
	# One floor leaves no room for a plain slope under the gutter.
	return 0 if style == 1 and h < 4.725 and porch_room(h) < .6 else style


# The porch and garage of a house in the world, as the rain map wants them: dry underneath.
static func shelters(lot: Dictionary) -> Array:
	var xs := porch_posts(lot.kind)
	var reach := PORCH_REACH if lot.special else PORCH_SHORT
	var plans := {Rect2(xs[0] - PORCH_END, 0.0, xs[1] - xs[0] + PORCH_END * 2.0, reach): PORCH_UNDER}
	if GARAGES.has(lot.kind):
		plans[GARAGES[lot.kind]] = GARAGE_WALL
	var roofs := []
	for plan: Rect2 in plans:
		var corner := plan.position if lot.front == "south" else -plan.end
		roofs.append({"rect": Rect2(Vector2(lot.entry.x, lot.entry.z) + corner, plan.size),
				"floor": lot.floor, "height": plans[plan]})
	return roofs


# A flat piece that faces `out` whichever way its corners run, so mirrored halves share one line.
static func plate(batch: Batch, out: Vector3, tint: Color, a: Vector3, b: Vector3, c: Vector3,
		d := Vector3.INF) -> void:
	if (b - a).cross(c - a).dot(out) > 0.0:
		batch.face(a, b, c, tint, d)
	elif d == Vector3.INF:
		batch.face(a, c, b, tint)
	else:
		batch.face(a, d, c, tint, b)


# A gabled roof. Local Z runs along the ridge and y = 0 is the top of the wall. `walls` is the plan
# below it and `reach` the overhang past each side: left, right, back, front. A side with no
# overhang dies into a taller wall. Everything you can see from the lawn is closed: without an
# underside, the edge board hangs in the sky like a wire. Returns the height of the ridge.
static func gable(shell: Batch, detail: Batch, walls: Rect2, reach: Vector4, slope: float,
		tiles: Color, wall: Color) -> float:
	var dark := trim(tiles)
	var under := tiles.darkened(UNDER_DARK)
	var mid := walls.get_center().x
	var half := walls.size.x * 0.5
	var peak := FASCIA + (half + maxf(reach.x, reach.y)) * slope
	var back := walls.position.y - reach.z
	var front := walls.end.y + reach.w
	var drop := Vector3.DOWN * FASCIA
	# The ceiling of a porch, or the attic floor over a room that has gone to sleep. It meets the
	# eave boards just inside the wall.
	var west := walls.position.x + (0.02 if reach.x > 0.0 else 0.0)
	var east := walls.end.x - (0.02 if reach.y > 0.0 else 0.0)
	var wall_stuff := shell.of(&"wood")
	var was := detail.of(&"shingle")
	plate(shell, Vector3.DOWN, under, Vector3(west, 0, walls.position.y), Vector3(east, 0, walls.position.y),
			Vector3(east, 0, walls.end.y), Vector3(west, 0, walls.end.y))
	for side: float in [-1.0, 1.0]:
		var over := reach.x if side < 0.0 else reach.y
		var tip := half + over
		var a := Vector3(mid + side * tip, peak - tip * slope, back)
		var b := Vector3(a.x, a.y, front)
		var c := Vector3(mid, peak, front)
		var d := Vector3(mid, peak, back)
		shell.of(&"shingle")
		plate(shell, Vector3(side * slope, 1, 0), tiles, a, b, c, d)
		shell.of(&"wood")
		plate(shell, Vector3(-side * slope, -1, 0), under, a + drop, b + drop, c + drop, d + drop)
		courses(detail, a, b, c, d, tiles)
		# The eave is boxed in: a fascia in front and a flat board back to the wall.
		var inner := mid + side * (half - 0.02)
		if over > 0.0:
			plate(shell, Vector3(side, 0, 0), dark, a, b, b + drop, a + drop)
			plate(shell, Vector3.DOWN, under, a + drop, b + drop,
					Vector3(inner, b.y - FASCIA, front), Vector3(inner, a.y - FASCIA, back))
		for end: float in [-1.0, 1.0]:
			var out := reach.z if end < 0.0 else reach.w
			if out <= 0.0:
				continue
			var low := a if end < 0.0 else b
			var high := d if end < 0.0 else c
			plate(shell, Vector3(0, 0, end), dark, low, high, high + drop, low + drop)
			if over <= 0.0:
				continue
			# Close the end of that box, so no gap shows beside the gable.
			var foot := Vector3(inner, low.y - FASCIA, low.z)
			var head := foot + Vector3.UP * (over + 0.02) * slope
			var into := Vector3(0, 0, -end * out)
			plate(shell, Vector3(0, 0, end), dark, low + drop, foot, head)
			plate(shell, Vector3(-side, 0, 0), dark, foot, head, head + into, foot + into)
	shell.of(wall_stuff)
	for end: float in [-1.0, 1.0]:
		if (reach.z if end < 0.0 else reach.w) <= 0.0:
			continue
		var z := walls.position.y if end < 0.0 else walls.end.y
		var top := peak - FASCIA * 0.5
		var left := Vector3(walls.position.x, top - half * slope, z)
		var right := Vector3(walls.end.x, left.y, z)
		plate(shell, Vector3(0, 0, end), wall, Vector3(left.x, -0.006, z), Vector3(right.x, -0.006, z),
				right, left)
		plate(shell, Vector3(0, 0, end), wall, left, right, Vector3(mid, top, z))
	var cap := clampf(half * 0.07, 0.1, 0.22)
	shell.of(&"shingle")
	# Folded over the ridge. The upright sides of a box would stay bare when it snows.
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(mid + side * cap, peak + 0.035 - cap * slope, back - 0.01)
		var fold := Vector3(mid, peak + 0.035, back - 0.01)
		var run := Vector3.BACK * (front - back + 0.02)
		plate(shell, Vector3(side * slope, 1, 0), tiles.darkened(0.1), foot, foot + run, fold + run, fold)
	shell.of(wall_stuff)
	detail.of(was)
	return peak


# A porch roof that leans on the wall at z = 0: one plain slope with boarded ends.
# y = 0 is the porch ceiling.
static func lean(shell: Batch, detail: Batch, left: float, right: float, front: float, slope: float,
		tiles: Color, wall: Color) -> void:
	var dark := trim(tiles)
	var a := Vector3(left, FASCIA, front)
	var b := Vector3(right, FASCIA, front)
	var rise := Vector3(0, front * slope, -front)
	var drop := Vector3.DOWN * FASCIA
	var wall_stuff := shell.of(&"shingle")
	var was := detail.of(&"shingle")
	plate(shell, Vector3(0, 1, slope), tiles, a, b, b + rise, a + rise)
	courses(detail, a, b, b + rise, a + rise, tiles)
	shell.of(&"wood")
	plate(shell, Vector3.BACK, dark, a, b, b + drop, a + drop)
	plate(shell, Vector3.DOWN, tiles.darkened(UNDER_DARK), a + drop, b + drop, Vector3(right, 0, 0),
			Vector3(left, 0, 0))
	for side: float in [-1.0, 1.0]:
		var low := a if side < 0.0 else b
		var foot := Vector3(low.x, FASCIA, 0)
		var proud := Vector3(side * 0.012, 0, 0)
		plate(shell, Vector3(side, 0, 0), dark, low, foot, foot + drop, low + drop)
		plate(shell, Vector3(side, 0, 0), wall, low, foot, low + rise)
		plate(shell, Vector3(side, 0, 0), dark, low + proud, low + rise + proud, low + rise + proud + drop,
				low + proud + drop)
	shell.of(wall_stuff)
	detail.of(was)


# The slope of a hipped porch on a one-storey house: its peak stops at the main gutter. Any higher and
# it pokes through the roof behind like a chimney pot.
static func low_hip(width: float, h: float) -> float:
	return minf(tan(deg_to_rad(PITCH_PORCH)), (h - PORCH_UNDER) / (width * 0.5))


# A hipped porch roof. It falls away on its three open sides from a short ridge that runs back into
# the wall at z = 0. y = 0 is the porch ceiling.
static func hip(shell: Batch, detail: Batch, left: float, right: float, front: float, slope: float,
		tiles: Color) -> void:
	var dark := trim(tiles)
	var mid := (left + right) * 0.5
	var run := minf((right - left) * 0.5, front)
	var top := Vector3(mid, FASCIA + (right - left) * 0.5 * slope, front - run)
	var head := Vector3(mid, top.y, 0)
	var a := Vector3(left, FASCIA, front)
	var b := Vector3(right, FASCIA, front)
	var drop := Vector3.DOWN * FASCIA
	var wall_stuff := shell.of(&"shingle")
	var was := detail.of(&"shingle")
	plate(shell, Vector3(0, 1, slope), tiles, a, b, top)
	courses(detail, a, b, top, top, tiles)
	shell.of(&"wood")
	plate(shell, Vector3.BACK, dark, a, b, b + drop, a + drop)
	plate(shell, Vector3.DOWN, tiles.darkened(UNDER_DARK), a + drop, b + drop, Vector3(right, 0, 0),
			Vector3(left, 0, 0))
	for side: float in [-1.0, 1.0]:
		var low := a if side < 0.0 else b
		var foot := Vector3(low.x, FASCIA, 0)
		var out := Vector3(side * slope, 1, 0)
		shell.of(&"shingle")
		plate(shell, out, tiles.darkened(0.07), low, foot, head, top)
		courses(detail, low, foot, head, top, tiles)
		shell.of(&"wood")
		plate(shell, Vector3(side, 0, 0), dark, low, foot, foot + drop, low + drop)
	shell.of(wall_stuff)
	detail.of(was)


# Shadow lines where one row of shingles laps the next. The slope runs from a-b up to d-c.
static func courses(detail: Batch, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tiles: Color) -> void:
	var along := (b - a).normalized()
	var up := (d - a) - along * (d - a).dot(along)
	var run := Vector2(up.x, up.z).length()
	var out := along.cross(up)
	if out.y < 0.0:
		out = -out
	for i in range(1, ceili(run / COURSE)):
		var t := i * COURSE / run
		var left := a.lerp(d, t) + Vector3.UP * 0.02
		var right := b.lerp(c, t) + Vector3.UP * 0.02
		var lap := 0.05 / up.length()
		plate(detail, out, tiles.darkened(0.19), left, right, right + (c - b) * lap, left + (d - a) * lap)


# Square posts and the beam they carry. The top of the beam meets the porch ceiling at `under`.
static func posts(shell: Batch, xs: Array, z: float, under: float, tint: Color) -> void:
	var tall := under - BEAM
	var was := shell.of(&"wood")
	for x: float in xs:
		shell.box(Vector3(x, 0.05, z), Vector3(POST + 0.06, 0.1, POST + 0.06), tint)
		shell.box(Vector3(x, (tall + 0.1) * 0.5, z), Vector3(POST, tall - 0.1, POST), tint)
	shell.box(Vector3((xs[0] + xs[-1]) * 0.5, under - BEAM * 0.5, z),
			Vector3(xs[-1] - xs[0] + 2 * PORCH_END, BEAM, POST), tint)
	shell.of(was)


# A louvred vent, high in a gable.
static func vent(shell: Batch, detail: Batch, at: Vector3, tiles: Color) -> void:
	var was := [shell.of(&"wood"), detail.of(&"wood")]
	shell.box(at + Vector3.BACK * 0.02, Vector3(0.52, 0.46, 0.06), trim(tiles))
	shell.panel(at.x, at.y, at.z + 0.053, 0.42, 0.36, tiles.darkened(0.2))
	for i in 3:
		detail.panel(at.x, at.y + (i - 1) * 0.11, at.z + 0.058, 0.42, 0.04, trim(tiles))
	shell.of(was[0])
	detail.of(was[1])
