extends MeshInstance3D
## The snow that lies on one car, as you see it and as a brush finds it.
##
## How much lies is not decided here. The car's own weather works that out for each part of it
## (lib/climate/car_shell.gd): the bonnet over a hot engine, the heated screen, the cold roof. This is
## the shape: one sheet over everything on the car that faces the sky and is not too steep, which stands
## as high as the snow is deep there. It ends in a rounded shoulder that comes down to the paint. It is
## drawn only while snow lies.
##
## A brush, a wiper or a scraper clears a patch by writing down, for that patch, how much snow had come
## down by then. The snow there is what has come down since. lib/drive_snow.gd keeps a shovelled path
## the same way.

const PAINT := preload("res://shaders/car_snow.gdshader")
const CELL := .05            # m: the sheet's mesh, and the patches a brush clears
const BELT := .70            # m up: nothing on a car lies open to the sky below this (sills, bumpers, arches)
const CATCH := .25           # a face is surveyed when it looks up at least this much (the upward part of its facing)
# How steep the car is where snow lies on it as on the flat, and where it slides off: rise over run,
# across the car and along it. Snow on a screen leans on what is under it and stays to 56 degrees or
# more (a screen of the time stands at 41 to 56). Snow on the shoulder of a wing or a roof has nothing
# to lean on: it thins from 35 degrees and is gone at 48.
const HOLDS := Vector2(.7, 1.5)
const SLIDES := Vector2(1.1, 2.3)
const CRACK := .01           # m: a point this far under those on both sides of it looks into a gap
const FIT := .015            # m: the most that two points of the sheet go up to clear a crest between them
const RIDGE := .04           # m: the body may stand this far over a face of the sheet. More is another thing, such as a rail
const STEP := .20            # m: two neighbouring cells further apart in height than this are not one surface
const PATCH := 30            # cells: snow that shows on fewer than this, away from the rest, is not drawn
const SMALLEST := 5          # cells: a surface smaller than this is a door handle or a mirror, and shows no snow
const REACH := .07           # m: a brush this near over the surface, or in the snow, sweeps it
const SEND := 1.0 / 15.0     # seconds between sending the cleared patches to the picture
const SHOWN := .0005         # m: the picture is told when a part's snow has changed by half a millimetre
# Between two samples at the tip of a wiper there are 2 mm. Only two rows are needed:
# the two parts of the windscreen can carry different amounts of snow (the vents warm the foot).
const BINS := 512
const LOW := 1
const HIGH := 2
const PANE := Vector4(.846, -1.009, .657, .754)   # foot (y, z) and direction up the glass
const LIP := .025            # m: the narrow roll of powder in front of the rubber

## Where along the car one part ends and the next begins, front to back, in the car's own frame. The
## parts are the ones lib/climate/car_shell.gd keeps: bonnet, lower screen, screen, roof, back glass, boot.
var ends := PackedFloat32Array([-.98, -.80, -.47, .98, 1.50])
var cells := Vector2i.ZERO
var origin := Vector2.ZERO           # the corner of cell (0, 0), across and along the car
var heights := PackedFloat32Array()  # m up at each cell's middle. NAN where nothing faces the sky
var counts := PackedInt32Array()     # how many cells each part has
## For each part: how much snow has come down on it in all (m), and how much ice has formed (kg/m2).
## A cleared patch holds what these were when it was cleared.
var fallen := PackedFloat32Array()
var glazed := PackedFloat32Array()
var deep := PackedFloat32Array()     # m of snow on each part where nobody has cleared it
var bare := PackedInt32Array()       # cells of each part that a brush has cleared since snow last fell on it
var _bare_at := PackedFloat32Array() # what had come down when the last of them was cleared
var scraped := PackedInt32Array()    # cells of each part that a scraper has cleared since ice last formed on it
var _scraped_at := PackedFloat32Array()
var _cuts: Image                     # R: snow come down when last cleared. G: ice formed when last scraped
var _picture: ImageTexture
var _paint := ShaderMaterial.new()
var _stale := false
var _clock := Timer.new()
var _job: Array = []                 # what the survey of the car found, until the sheet is built from it
var _sent := PackedFloat32Array()
var _sent_fall := PackedFloat32Array()
var _blades: Vector4
var _arc: Vector2
var _passes: Image                 # metres fallen at last contact, indexed by blade angle and part
var _tracks: ImageTexture
var _bank := Vector4.ZERO          # angle, direction, snow being pushed on the lower and upper glass
var _covered := PackedInt32Array() # cells of the weather grid first reached at each angle
var _wiped := Vector2i.ZERO        # how many are still clear in each row
var _since := Vector2.ZERO         # passes before this much snowfall are buried again


## panels: each mesh of the car, with its place in the car's own frame when every lid is shut.
## Returns false for a car with no body to lay snow on.
func fit(panels: Dictionary, back_edges: PackedFloat32Array = PackedFloat32Array()) -> bool:
	name = "Lying snow"
	if not back_edges.is_empty():
		ends = back_edges
	var faces := PackedVector3Array()
	for mesh: MeshInstance3D in panels:
		if mesh.mesh == null:
			continue
		var place: Transform3D = panels[mesh]
		for point in mesh.mesh.get_faces():
			faces.append(place * point)
	if faces.is_empty():
		return false
	for list: PackedFloat32Array in [fallen, glazed, deep, _bare_at, _sent, _sent_fall]:
		list.resize(ends.size() + 1)
		list.fill(0.0)
	counts.resize(ends.size() + 1)
	bare.resize(ends.size() + 1)
	scraped.resize(ends.size() + 1)
	_scraped_at.resize(ends.size() + 1)
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clock.wait_time = SEND
	_clock.one_shot = true
	_clock.timeout.connect(_send)
	add_child(_clock)
	# Finding what faces the sky is done once, here, while the house loads. It is not sent to another
	# thread: the car's glass asks for the sheet's frame at once, so nothing would be gained.
	_job = [faces, PackedFloat32Array(), Vector2i.ZERO, Vector2.ZERO, PackedFloat32Array()]
	_survey(_job)
	return true


# Looks straight down on the car, at points half a cell apart. For each, the highest thing there that
# faces the sky at all. Every second point is the middle of a cell: those are the car's heights. How
# steep the car is, and so whether snow lies on it, is worked out from them. The points between say
# how the body stands between the sheet's own points (_lay).
static func _survey(job: Array) -> void:
	var faces: PackedVector3Array = job[0]
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for point in faces:
		low = low.min(Vector2(point.x, point.z))
		high = high.max(Vector2(point.x, point.z))
	var corner := low - Vector2(CELL, CELL)
	var size := Vector2i(((high - low) / CELL).ceil()) + Vector2i(2, 2)
	var half := CELL * .5
	var wide := size.x * 2 + 1
	var long := size.y * 2 + 1
	var fine := PackedFloat32Array()
	fine.resize(wide * long)
	fine.fill(NAN)
	for f in range(0, faces.size(), 3):
		var a := faces[f]
		var b := faces[f + 1]
		var c := faces[f + 2]
		if maxf(a.y, maxf(b.y, c.y)) < BELT:
			continue
		var normal := (b - a).cross(c - a)
		var area := normal.length()
		if area < 1e-9 or absf(normal.y) < CATCH * area:
			continue
		var x0 := maxi(0, floori((minf(a.x, minf(b.x, c.x)) - corner.x) / half))
		var x1 := mini(wide - 1, ceili((maxf(a.x, maxf(b.x, c.x)) - corner.x) / half))
		var z0 := maxi(0, floori((minf(a.z, minf(b.z, c.z)) - corner.y) / half))
		var z1 := mini(long - 1, ceili((maxf(a.z, maxf(b.z, c.z)) - corner.y) / half))
		# The triangle seen from above, for "is this point in it".
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var ac := Vector2(c.x - a.x, c.z - a.z)
		var flat := ab.x * ac.y - ab.y * ac.x
		if absf(flat) < 1e-9:
			continue
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				var p := Vector2(corner.x + x * half - a.x, corner.y + z * half - a.z)
				var u := (p.x * ac.y - p.y * ac.x) / flat
				var v := (ab.x * p.y - ab.y * p.x) / flat
				if u < -.02 or v < -.02 or u + v > 1.02:
					continue
				var up := a.y + u * (b.y - a.y) + v * (c.y - a.y)
				var i := z * wide + x
				if up >= BELT and not up <= fine[i]:      # NAN compares false, so this takes the first as well
					fine[i] = up
	# The gap between two panels is a few millimetres wide and centimetres deep, and some folds of a
	# body are too steep to be found at all. A point that looks down into one must not set the height of
	# the snow: it would lie in a pit there, and the body would stand through it. Where the points on
	# both sides stand higher, the point takes the height of the lower one. Snow bridges a gap so.
	var mended := fine.duplicate()
	for z in long:
		for x in wide:
			var i := z * wide + x
			# The lower of the two points beside this one, across the car or along it: the higher of those.
			var lip := NAN
			if x > 0 and x < wide - 1 and not is_nan(fine[i - 1]) and not is_nan(fine[i + 1]):
				lip = minf(fine[i - 1], fine[i + 1])
			if z > 0 and z < long - 1 and not is_nan(fine[i - wide]) and not is_nan(fine[i + wide]):
				var other := minf(fine[i - wide], fine[i + wide])
				if is_nan(lip) or other > lip:
					lip = other
			if not is_nan(lip) and (is_nan(fine[i]) or fine[i] < lip - CRACK):
				mended[i] = lip
	fine = mended
	var tops := PackedFloat32Array()
	tops.resize(size.x * size.y)
	for z in size.y:
		for x in size.x:
			tops[z * size.x + x] = fine[(2 * z + 1) * wide + 2 * x + 1]
	job[1] = tops
	job[2] = size
	job[3] = corner
	job[4] = fine


func _ready_now() -> void:
	if _job.is_empty():
		return
	heights = _job[1]
	cells = _job[2]
	origin = _job[3]
	var between: PackedFloat32Array = _job[4]
	_job = []
	_cuts = Image.create_empty(cells.x, cells.y, false, Image.FORMAT_RGF)
	_picture = ImageTexture.create_from_image(_cuts)
	mesh = _sheet(between)
	for z in cells.y:
		var part := part_at(origin.y + (z + .5) * CELL)
		for x in cells.x:
			if not is_nan(heights[z * cells.x + x]):
				counts[part] += 1
	_paint.shader = PAINT
	_paint.set_shader_parameter("cuts", _picture)
	_paint.set_shader_parameter("cell", Vector3(1.0 / cells.x, 1.0 / cells.y, CELL))
	_paint.set_shader_parameter("ends", ends)
	material_override = _paint


# One sheet for each surface of the car that faces the sky. Most cars are one surface. A mirror that
# stands out over a door is another. A sheet has a point at the middle of every cell where snow lies,
# and a ring of points round them, where it does not.
#
# Each point is told how much of its neighbourhood holds snow (_spread). That is 1
# well inside, and one half along the edge. The paint lets the snow stand where it is more than one
# half, and thins it to nothing there. So the snow ends in a soft, rounded line and a sloped rim, and
# not in the steps of the cells with a wall under them. A ledge narrower than three cells shows none.
func _sheet(between: PackedFloat32Array) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var places := PackedVector2Array()      # where in the picture of cleared patches
	var rims := PackedVector2Array()        # x: the share of the neighbourhood. y: how far along the car
	var slopes := PackedFloat32Array()      # how that share changes across and along the car, for each metre
	var index := PackedInt32Array()
	var wide := cells.x
	var total := cells.x * cells.y
	var surface := PackedInt32Array()       # which surface each cell is part of, or -1
	surface.resize(total)
	surface.fill(-1)
	var held := PackedByteArray()           # does snow lie on this cell
	held.resize(total)
	var surfaces := 0
	for start in total:
		if is_nan(heights[start]) or surface[start] >= 0:
			continue
		# Everything that can be reached from this cell without a step up or down.
		var found := PackedInt32Array([start])
		surface[start] = surfaces
		surfaces += 1
		var next := 0
		while next < found.size():
			var cell := found[next]
			next += 1
			var x := cell % wide
			for step: int in [-1, 1, -wide, wide]:
				var other := cell + step
				if other < 0 or other >= total or (step == -1 and x == 0) or (step == 1 and x == wide - 1):
					continue
				if surface[other] < 0 and absf(heights[other] - heights[cell]) <= STEP:      # NAN is never near
					surface[other] = surface[start]
					found.append(other)
		if found.size() >= SMALLEST:
			_lay(found, between, held, points, normals, places, rims, slopes, index)
	# From here on, a height is kept only where snow lies: a brush, a wiper and the car's weather ask.
	for cell in total:
		if not held[cell]:
			heights[cell] = NAN
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = places
	arrays[Mesh.ARRAY_TEX_UV2] = rims
	arrays[Mesh.ARRAY_CUSTOM0] = slopes
	arrays[Mesh.ARRAY_INDEX] = index
	var sheet := ArrayMesh.new()
	if not index.is_empty():
		sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		# The snow stands above the points it was built from.
		sheet.custom_aabb = sheet.get_aabb().grow(.5)
	return sheet


# The sheet over one surface: `found` is its cells, and `between` is the survey at every half cell.
# `held` is told which of the cells snow lies on.
func _lay(found: PackedInt32Array, between: PackedFloat32Array, held: PackedByteArray, points: PackedVector3Array,
		normals: PackedVector3Array, places: PackedVector2Array, rims: PackedVector2Array, slopes: PackedFloat32Array,
		index: PackedInt32Array) -> void:
	# The work is done in a box round the surface, one cell wider than it for the ring.
	var low := cells
	var high := Vector2i(-1, -1)
	for cell in found:
		@warning_ignore("integer_division")
		var here := Vector2i(cell % cells.x, cell / cells.x)
		low = low.min(here)
		high = high.max(here)
	low = (low - Vector2i.ONE).max(Vector2i.ZERO)
	high = (high + Vector2i.ONE).min(cells - Vector2i.ONE)
	var wide := high.x - low.x + 1
	var long := high.y - low.y + 1
	var mine := PackedByteArray()
	mine.resize(wide * long)
	var top := PackedFloat32Array()
	top.resize(wide * long)
	for cell in found:
		@warning_ignore("integer_division")
		var b := (cell / cells.x - low.y) * wide + cell % cells.x - low.x
		mine[b] = 1
		top[b] = heights[cell]
	# How well snow lies on each cell: all of it where the car is not steep, none where it is. This comes
	# from the heights and not from the car's own faces. A body is drawn with few faces: one lies flat
	# enough and the next does not, and the snow's edge would follow every one of them in teeth.
	var steep := PackedVector2Array()       # the slope of each cell, across the car and along it
	steep.resize(wide * long)
	for cell in found:
		var x := cell % cells.x - low.x
		@warning_ignore("integer_division")
		var z := cell / cells.x - low.y
		var b := z * wide + x
		var left := b - 1 if x > 0 and mine[b - 1] else b
		var right := b + 1 if x < wide - 1 and mine[b + 1] else b
		var front := b - wide if z > 0 and mine[b - wide] else b
		var back := b + wide if z < long - 1 and mine[b + wide] else b
		@warning_ignore("integer_division")
		steep[b] = Vector2(absf(top[right] - top[left]) / (maxi(right - left, 1) * CELL),
				absf(top[back] - top[front]) / (maxi((back - front) / wide, 1) * CELL))
	var hold := PackedFloat32Array()
	hold.resize(wide * long)
	for cell in found:
		var x := cell % cells.x - low.x
		@warning_ignore("integer_division")
		var z := cell / cells.x - low.y
		# The slope here is that of the cell and the eight round it together, for the same reason.
		var slope := Vector2.ZERO
		var count := 0
		for near_z in range(maxi(z - 1, 0), mini(z + 2, long)):
			for near_x in range(maxi(x - 1, 0), mini(x + 2, wide)):
				if mine[near_z * wide + near_x]:
					slope += steep[near_z * wide + near_x]
					count += 1
		slope /= count
		var b := z * wide + x
		hold[b] = (1.0 - smoothstep(HOLDS.x, SLIDES.x, slope.x)) * (1.0 - smoothstep(HOLDS.y, SLIDES.y, slope.y))
	# Snow shows where more than half of a cell's neighbourhood holds it. A flat place of a few cells
	# away from the rest, such as the top of a lamp, would show as a chip of snow beside the blanket.
	# The cells round such a place hold none, and the shares are worked out again without them.
	var share := _spread(hold, wide, long)
	var alone := _alone(share, wide, long)
	if not alone.is_empty():
		for b in alone:
			var x := b % wide
			@warning_ignore("integer_division")
			var z := b / wide
			for near_z in range(maxi(z - 4, 0), mini(z + 5, long)):
				for near_x in range(maxi(x - 2, 0), mini(x + 3, wide)):
					hold[near_z * wide + near_x] = 0.0
		share = _spread(hold, wide, long)
		for b in _alone(share, wide, long):
			share[b] = .5      # what is still alone is not drawn either
	for cell in found:
		@warning_ignore("integer_division")
		var b := (cell / cells.x - low.y) * wide + cell % cells.x - low.x
		held[cell] = 1 if hold[b] >= .5 and share[b] > .5 else 0
	# The ring: cells beside the surface take a height that carries its slope on. Twice, so that the
	# ring is two cells wide where a face needs it.
	var known := mine.duplicate()
	for turn in 2:
		var fresh := PackedInt32Array()
		var ups := PackedFloat32Array()
		for z in long:
			for x in wide:
				var b := z * wide + x
				if known[b] or share[b] <= 0.0:
					continue
				var sum := 0.0
				var weight := 0.0
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						var px := x + dx
						var pz := z + dz
						if px < 0 or pz < 0 or px >= wide or pz >= long or not known[pz * wide + px]:
							continue
						var beside := pz * wide + px
						var up := top[beside]
						var qx := px + dx
						var qz := pz + dz
						if qx >= 0 and qz >= 0 and qx < wide and qz < long and known[qz * wide + qx]:
							up += top[beside] - top[qz * wide + qx]
						var near := 2.0 if dx == 0 or dz == 0 else 1.0
						sum += up * near
						weight += near
				if weight > 0.0:
					fresh.append(b)
					ups.append(sum / weight)
		for i in fresh.size():
			top[fresh[i]] = ups[i]
			known[fresh[i]] = 1
	# The faces. One that lies wholly off the snow is left out. The others are cut across the corners
	# that are most alike, so that the line where the snow ends runs straight through them.
	#
	# A face is flat, and the body under it may not be: a wing rolls over to its side, one panel
	# stands a few centimetres over the next, a roof has a lip over the screen. Where the body stands
	# higher than a face, halfway between two of its points, the lower point goes up, as far as the
	# higher one: snow fills the foot of a step. If the body still stands higher, it is a crest between
	# the two, and both go up, as far as FIT. Or the paint would show through the snow in patches. A
	# sharp crest that stands higher than that shows through thin snow, as it does in life.
	var faces := PackedInt32Array()
	var used := PackedByteArray()
	used.resize(wide * long)
	var lift := PackedFloat32Array()
	lift.resize(wide * long)
	var fine_wide := cells.x * 2 + 1
	for z in long - 1:
		for x in wide - 1:
			var b := z * wide + x
			if not (known[b] and known[b + 1] and known[b + wide] and known[b + wide + 1]):
				continue
			if maxf(maxf(share[b], share[b + 1]), maxf(share[b + wide], share[b + wide + 1])) <= .5:
				continue
			var cut := [b, b + wide + 1]
			if absf(share[b] - share[b + wide + 1]) <= absf(share[b + 1] - share[b + wide]):
				faces.append_array([b, b + 1, b + wide + 1, b, b + wide + 1, b + wide])
			else:
				faces.append_array([b, b + 1, b + wide, b + 1, b + wide + 1, b + wide])
				cut = [b + 1, b + wide]
			for corner: int in [b, b + 1, b + wide, b + wide + 1]:
				used[corner] = 1
			# This face's first point, in the survey.
			var first := (2 * (low.y + z) + 1) * fine_wide + 2 * (low.x + x) + 1
			var halves := [[first + 1, b, b + 1], [first + fine_wide, b, b + wide], [first + fine_wide + 2, b + 1, b + wide + 1],
					[first + 2 * fine_wide + 1, b + wide, b + wide + 1], [first + fine_wide + 1, cut[0], cut[1]]]
			for halfway: Array in halves:
				var one: int = halfway[1]
				var two: int = halfway[2]
				var over: float = between[halfway[0]] - (top[one] + top[two]) * .5
				if not (over > 0.0 and over < RIDGE):      # NAN is neither
					continue
				var lower := one if top[one] < top[two] else two
				var foot := minf(2.0 * over, absf(top[one] - top[two]))
				var crest := clampf(over - foot * .5, 0.0, FIT)
				lift[lower] = maxf(lift[lower], foot + crest)
				lift[one + two - lower] = maxf(lift[one + two - lower], crest)
	for b in wide * long:
		top[b] += lift[b]
	# The points.
	var at := PackedInt32Array()
	at.resize(wide * long)
	for z in long:
		for x in wide:
			var b := z * wide + x
			if not used[b]:
				continue
			at[b] = points.size()
			points.append(Vector3(origin.x + (low.x + x + .5) * CELL, top[b], origin.y + (low.y + z + .5) * CELL))
			# The lie of the surface here, from the points on each side. The car's own faces would give
			# it in flat strips, and the snow would show every one of them.
			var left := b - 1 if x > 0 and known[b - 1] else b
			var right := b + 1 if x < wide - 1 and known[b + 1] else b
			var front := b - wide if z > 0 and known[b - wide] else b
			var back := b + wide if z < long - 1 and known[b + wide] else b
			var across := (top[right] - top[left]) / (maxi(right - left, 1) * CELL)
			@warning_ignore("integer_division")
			var along := (top[back] - top[front]) / (maxi((back - front) / wide, 1) * CELL)
			normals.append(Vector3(-across, 1.0, -along).normalized())
			# A point where no snow lies takes the snow of the nearest cell where it does: where a brush
			# cleared that cell, the rim goes with it.
			var cell := b
			if hold[b] < .5 or share[b] <= .5:
				var nearest := 3
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						var px := x + dx
						var pz := z + dz
						var beside := pz * wide + px
						if px < 0 or pz < 0 or px >= wide or pz >= long or hold[beside] < .5 or share[beside] <= .5:
							continue
						if absi(dx) + absi(dz) < nearest:
							nearest = absi(dx) + absi(dz)
							cell = pz * wide + px
			@warning_ignore("integer_division")
			var cz := low.y + cell / wide
			places.append(Vector2((low.x + cell % wide + .5) / cells.x, (cz + .5) / cells.y))
			rims.append(Vector2(share[b], origin.y + (cz + .5) * CELL))
			slopes.append(((share[b + 1] if x < wide - 1 else 0.0) - (share[b - 1] if x > 0 else 0.0)) / (2.0 * CELL))
			slopes.append(((share[b + wide] if z < long - 1 else 0.0) - (share[b - wide] if z > 0 else 0.0)) / (2.0 * CELL))
	for corner in faces:
		index.append(at[corner])


# How much of each cell's neighbourhood holds snow: summed along the rows, then down them. The
# neighbourhood is two cells to each side and four along the car. That is wider than one face of a
# body, so the edge of the snow follows the shape of the car and not its faces. It is longer along the
# car because the sides of a body have dents and folds a few cells long, and the snow's edge would step
# in and out at each.
static func _spread(hold: PackedFloat32Array, wide: int, long: int) -> PackedFloat32Array:
	var rows := PackedFloat32Array()
	rows.resize(wide * long)
	var share := PackedFloat32Array()
	share.resize(wide * long)
	for z in long:
		for x in wide:
			var sum := 0.0
			for near in range(maxi(x - 2, 0), mini(x + 3, wide)):
				sum += hold[z * wide + near]
			rows[z * wide + x] = sum
	for z in long:
		for x in wide:
			var sum := 0.0
			for near in range(maxi(z - 4, 0), mini(z + 5, long)):
				sum += rows[near * wide + x]
			share[z * wide + x] = sum / 45.0
	return share


# The cells where snow would show in a patch of fewer than PATCH cells, away from the rest.
static func _alone(share: PackedFloat32Array, wide: int, long: int) -> PackedInt32Array:
	var alone := PackedInt32Array()
	var seen := PackedByteArray()
	seen.resize(wide * long)
	for start in wide * long:
		if seen[start] or share[start] <= .5:
			continue
		var patch := PackedInt32Array([start])
		seen[start] = 1
		var next := 0
		while next < patch.size():
			var b := patch[next]
			next += 1
			var x := b % wide
			for beside: int in [b - 1 if x > 0 else -1, b + 1 if x < wide - 1 else -1, b - wide, b + wide]:
				if beside < 0 or beside >= wide * long or seen[beside] or share[beside] <= .5:
					continue
				seen[beside] = 1
				patch.append(beside)
		if patch.size() < PATCH:
			alone.append_array(patch)
	return alone


## Which part of the car is this far along it.
func part_at(along: float) -> int:
	var part := 0
	for edge in ends:
		if along > edge:
			part += 1
	return part


## What lies on one part now, from the car's weather: m deep where nobody has cleared it, m come down
## in all, and kg/m2 of ice formed in all. Shown when it has changed enough to see.
func lie(part: int, metres: float, come_down: float, ice_formed: float) -> void:
	# A complete thaw takes the bank at the blade tips with it.
	if _passes and (part == LOW or part == HIGH) and metres == 0.0 and deep[part] > 0.0:
		_passes.fill_rect(Rect2i(0, part - LOW, BINS, 1), Color.BLACK)
		_tracks.update(_passes)
		_wiped[part - LOW] = 0
		_bank[part + 1] = 0.0
		_paint.set_shader_parameter("bank", _bank)
	deep[part] = metres
	fallen[part] = come_down
	glazed[part] = ice_formed
	# The layer is gone, or new snow has buried the cleared patches.
	if bare[part] > 0 and (metres == 0.0 or come_down - _bare_at[part] > .003):
		bare[part] = 0
	if _passes and (part == LOW or part == HIGH) and come_down - _bare_at[part] > .003:
		# Count only freshly cleared cells for heat transfer. The picture and the brush
		# always use the exact depth, even when a storm refills old arcs.
		_since[part - LOW] = fallen[part]
		_wiped[part - LOW] = 0
	if scraped[part] > 0 and ice_formed - _scraped_at[part] > .002:
		scraped[part] = 0
	if absf(metres - _sent[part]) < SHOWN and (metres > 0.0) == (_sent[part] > 0.0) \
			and absf(come_down - _sent_fall[part]) < SHOWN:
		return
	_sent[part] = metres
	_sent_fall[part] = come_down
	_ready_now()
	var lying := PackedVector2Array()
	var any := false
	for i in deep.size():
		lying.append(Vector2(deep[i], fallen[i]))
		any = any or deep[i] > 0.0
	_paint.set_shader_parameter("lying", lying)
	visible = any


## 0 to 1: how much of this part a brush has cleared, and no snow has covered again.
func cleared(part: int) -> float:
	var clean := bare[part]
	if part == LOW or part == HIGH:
		clean = maxi(clean, _wiped[part - LOW])
	return minf(1.0, float(clean) / maxi(counts[part], 1))


## 0 to 1: how much of this part a scraper has cleared, and no ice has covered again.
func scraped_share(part: int) -> float:
	return minf(1.0, float(scraped[part]) / maxi(counts[part], 1))


## m of snow at a point in the car's own frame, or -1 where the car has nothing that faces the sky.
func depth_at(point: Vector3) -> float:
	_ready_now()
	var x := floori((point.x - origin.x) / CELL)
	var z := floori((point.z - origin.y) / CELL)
	if x < 0 or z < 0 or x >= cells.x or z >= cells.y or is_nan(heights[z * cells.x + x]):
		return -1.0
	var part := part_at(point.z)
	return _depth(part, point.x, point.z, _cuts.get_pixel(x, z).r)


## A brush, a glove or a blade at this point of the car's own frame clears the snow within `radius`.
## Returns cubic metres of snow swept, or 0 if it touched none. With `ice`, it also takes the ice.
func clear_at(point: Vector3, radius: float, ice := false) -> float:
	_ready_now()
	var swept := 0.0
	var x0 := maxi(0, floori((point.x - radius - origin.x) / CELL))
	var x1 := mini(cells.x - 1, floori((point.x + radius - origin.x) / CELL))
	var z0 := maxi(0, floori((point.z - radius - origin.y) / CELL))
	var z1 := mini(cells.y - 1, floori((point.z + radius - origin.y) / CELL))
	for z in range(z0, z1 + 1):
		var along := origin.y + (z + .5) * CELL
		var part := part_at(along)
		for x in range(x0, x1 + 1):
			var top := heights[z * cells.x + x]
			if is_nan(top) or Vector2(origin.x + (x + .5) * CELL - point.x, along - point.z).length() > radius:
				continue
			var was := _cuts.get_pixel(x, z)
			var lies := _depth(part, origin.x + (x + .5) * CELL, along, was.r)
			# The brush has to be in the snow, or on the paint under it.
			if point.y < top - REACH or point.y > top + lies + REACH:
				continue
			var frozen := glazed[part] - was.g > 0.0
			if lies <= 0.0 and not (ice and frozen):
				continue
			if lies > 0.0:
				swept += lies * CELL * CELL
				bare[part] += 1
				_bare_at[part] = fallen[part]
			if ice and frozen:
				scraped[part] += 1
				_scraped_at[part] = glazed[part]
			_cuts.set_pixel(x, z, Color(fallen[part], glazed[part] if ice else was.g, 0.0))
	if swept > 0.0 or ice:
		_mark()
	return swept


## Everything on one part goes: a lid was lifted, or the wind of the road took it.
func shed(part: int) -> void:
	_ready_now()
	for z in cells.y:
		if part_at(origin.y + (z + .5) * CELL) != part:
			continue
		for x in cells.x:
			_cuts.set_pixel(x, z, Color(fallen[part], _cuts.get_pixel(x, z).g, 0.0))
	bare[part] = 0
	_mark()


## Fit the blades once. The brush still uses the grid of the whole car. The blades travel
## together, so a single strip of angles records both arcs without cutting steps into their rims.
func fit_wipers(blades: Vector4, arc: Vector2) -> ImageTexture:
	_ready_now()
	_blades = blades
	_arc = arc
	_passes = Image.create_empty(BINS, 2, false, Image.FORMAT_RGF)
	_tracks = ImageTexture.create_from_image(_passes)
	_paint.set_shader_parameter("blade_passes", _tracks)
	_paint.set_shader_parameter("blades", blades)
	_paint.set_shader_parameter("arc", arc)
	_paint.set_shader_parameter("lip", LIP)
	_paint.set_shader_parameter("glass", PANE)
	_covered.resize(2 * BINS)
	for z in cells.y:
		var along := origin.y + (z + .5) * CELL
		var part := part_at(along)
		if part != LOW and part != HIGH:
			continue
		for x in cells.x:
			if is_nan(heights[z * cells.x + x]):
				continue
			var across := origin.x + (x + .5) * CELL
			var bin := _contact(across, along, blades.x)
			if bin < 0:
				bin = _contact(across, along, blades.y)
			if bin >= 0:
				_covered[(part - LOW) * BINS + bin] += 1
	return _tracks


func _bin(angle: float) -> int:
	return clampi(floori(angle * BINS / _arc.y), 0, BINS - 1)


# Project down onto the glass under the snow, as in car_snow.gdshader. The surface of
# a thick blanket may be several centimetres above the rubber.
func _contact(x: float, z: float, pivot: float) -> int:
	var arm := Vector2(pivot - x, (z - PANE.y) / PANE.w)
	var radius := arm.length()
	if radius < _blades.z or radius > _blades.w:
		return -1
	var angle := arm.angle() - _arc.x
	return _bin(angle) if angle >= 0.0 and angle <= _arc.y else -1


func _depth(part: int, x: float, z: float, cut: float) -> float:
	var ridge := 0.0
	if _passes and (part == LOW or part == HIGH):
		for side in 2:
			var arm := Vector2(_blades[side] - x, (z - PANE.y) / PANE.w)
			var radius := arm.length()
			if radius < _blades.z or radius > _blades.w + LIP:
				continue
			var angle := arm.angle() - _arc.x
			if angle < 0.0 or angle > _arc.y:
				continue
			var mark := _passes.get_pixel(_bin(angle), part - LOW)
			if radius > _blades.w:
				ridge = maxf(ridge, mark.g * (1.0 - smoothstep(0.0, LIP, radius - _blades.w)))
			else:
				cut = maxf(cut, mark.r)
				var ahead := (angle - _bank.x) * _bank.y * radius
				if ahead > 0.0:
					ridge = maxf(ridge, _bank[part + 1] * (1.0 - smoothstep(0.0, LIP, ahead)))
	var depth := clampf(fallen[part] - cut, 0.0, deep[part])
	return depth + minf(depth, ridge)


## Mark only the angles the rubber crossed since the previous picture, in either direction.
## Each strip records when it was cleared (R) and the loose snow shed at the tip (G).
## The scraper's ice marks stay in the separate brush texture.
func wipe(start: float, finish: float, limits: Vector2) -> void:
	var first := _bin(minf(start, finish))
	var last := _bin(maxf(start, finish))
	var direction := signf(finish - start)
	if direction != _bank.y:
		_bank = Vector4.ZERO
	_bank.x = finish
	_bank.y = direction
	var changed := false
	var travel := absf(finish - start) * .5 * (_blades.z + _blades.w)
	var spill := 1.0 - exp(-travel / LIP)
	for row in 2:
		var part := row + LOW
		var now := fallen[part]
		var moved := 0.0
		if deep[part] > 0.0 and limits[row] > 0.0:
			for bin in range(first, last + 1):
				var was := _passes.get_pixel(bin, row)
				var loose := minf(deep[part], now - was.r)
				if loose <= 0.0 or loose >= limits[row]:
					continue
				if was.r == 0.0 or was.r < _since[row]:
					_wiped[row] += _covered[row * BINS + bin]
				moved += loose
				_passes.set_pixel(bin, row, Color(now, maxf(loose, was.g), 0))
				changed = true
		# The rubber rolls a little snow ahead of it. It spills off over about one
		# lip width of travel, so the return stroke through clean glass carries none.
		_bank[row + 2] = lerpf(_bank[row + 2], moved / (last - first + 1), spill)
		if moved > 0.0:
			_bare_at[part] = now
	if changed:
		_tracks.update(_passes)
	_paint.set_shader_parameter("bank", _bank)


## Nothing was ever cleared: a new day.
func reset() -> void:
	if _cuts:
		_cuts.fill(Color(0, 0, 0))
		_mark()
	if _passes:
		_passes.fill(Color.BLACK)
		_tracks.update(_passes)
		_bank = Vector4.ZERO
		_paint.set_shader_parameter("bank", _bank)
		_wiped = Vector2i.ZERO
		_since = Vector2.ZERO
	bare.fill(0)
	scraped.fill(0)


## Where a brush and a scraper have been, for somebody who will put it back (car_shell.gd).
func keep() -> Array:
	return [_cuts.duplicate() if _cuts else null, bare.duplicate(), _bare_at.duplicate(), scraped.duplicate(), _scraped_at.duplicate(),
			_passes.duplicate() if _passes else null, _wiped, _since, _bank]


func restore(kept: Array) -> void:
	if _cuts and kept[0]:
		_cuts.copy_from(kept[0])
		_mark()
	bare = kept[1].duplicate()
	_bare_at = kept[2].duplicate()
	scraped = kept[3].duplicate()
	_scraped_at = kept[4].duplicate()
	if _passes and kept[5]:
		_passes.copy_from(kept[5])
		_tracks.update(_passes)
		_wiped = kept[6]
		_since = kept[7]
		_bank = kept[8]
		_paint.set_shader_parameter("bank", _bank)


## The picture of cleared patches, and where it lies on the car: its corner, then one over its size.
## The glass paint reads the ice from it.
func patches() -> ImageTexture:
	_ready_now()
	return _picture


func frame() -> Vector4:
	_ready_now()
	return Vector4(origin.x, origin.y, 1.0 / (cells.x * CELL), 1.0 / (cells.y * CELL))


func _mark() -> void:
	if not _stale:
		_stale = true
		if is_inside_tree():
			_clock.start()
		else:
			_send()


func _send() -> void:
	_stale = false
	_picture.update(_cuts)
