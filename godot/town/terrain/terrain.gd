## The lie of the land. One triangulated height field that every builder, collider and shader reads.
##
## Heights are metres above the common grade G. Streets carry the shape: each crossing has a height,
## the run between two crossings is a steady grade with a short curve at either end, and a block's
## lawns hang between its four streets. Every building stands on a level pad.
##
## The surface is made of flat triangles between grid lines. `drape` cuts a mesh along those same
## lines before lifting it, so a kerb, a walk and a lawn 6 mm apart stay 6 mm apart up any hill and
## neighbouring meshes meet without a crack.
extends RefCounted

const Site := preload("res://town/works/site.gd")
const G := -0.34
const BAND := 6.2          # each side of a centre line the ground is level across the street
const STEP := 4.0          # the longest side of a grid cell
const EASE := 8.0          # length of the curve where a grade starts and ends
const LIMITS := Rect2(-254, -164, 568, 506)
# The slab leaves room for the cellar and the shelter at 744. The
# terrain collider must stop outside both or it caps the stairs.
const CORE := Rect2(-9, -20, 29, 33)

# Heights at the crossings, north to south, each row from Reservoir Drive to the Eastern Bypass.
# Evergreen Terrace and Walnut Street are the level valley floor. The opening is filmed on them.
const CROSSINGS := [
	[3.0, 2.2, 2.4, 4.6, 4.0, 0.0, 0.0, 3.0],
	[1.0, 0.0, 0.0, 2.4, 2.2, 3.4, 5.7, 3.6],
	[4.0, 0.0, 0.0, 0.0, 0.0, 0.0, 4.2, 2.6],
	[4.0, 4.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.6],
	[3.6, 6.0, 2.0, 3.2, 3.6, 0.0, 0.0, 0.0],
	[3.6, 6.4, 4.0, 6.0, 7.2, 3.4, 2.0, 1.5],
	[2.0, 3.0, 1.5, 2.6, 3.4, 1.2, 0.6, 0.4],
]
# The four streets between Evergreen Terrace and Walnut Street dip, so rain has somewhere to go.
const SAGS := {2: -0.9, 3: -0.75, 4: -0.8, 5: -0.7}
const SAG_FROM := 26.0
const SAG_TO := 70.0
# Rounded hills inside the blocks: x, z, radius, height.
const MOUNDS := [
	[20.0, -111.0, 30.0, 2.6],     # the crown of Summit Ridge, behind 742
	[-74.0, 119.0, 13.0, 1.5], [-33.0, 151.0, 14.0, 1.6],      # Rose Gardens
	[238.0, 236.0, 14.0, 1.9], [286.0, 190.0, 13.0, 1.6],      # Foundry Park
	[278.0, 228.0, 10.5, -1.25],     # and its rain garden, a hollow
	[-5.0, 46.5, 9.0, 0.75], [36.0, 48.5, 8.0, 0.6], [-4.0, 66.0, 8.0, 0.55],     # Market Square
	# Long low rises where the back gardens meet, so a street's roofs step up and down behind it.
	[-207.0, -111.0, 19.0, 1.7], [-58.0, -112.0, 17.0, 1.3], [101.0, -112.0, 20.0, 1.8],
	[180.0, -110.0, 20.0, 1.6], [262.0, -112.0, 19.0, 1.5], [-203.0, -26.0, 18.0, 1.5],
	[264.0, -24.0, 19.0, 1.7], [-208.0, 212.0, 19.0, 1.6], [-125.0, 214.0, 20.0, 1.9],
	[-53.0, 212.0, 17.0, 1.5], [22.0, 214.0, 20.0, 1.8], [97.0, 212.0, 19.0, 1.7],
	[-204.0, 293.0, 18.0, 1.5], [-129.0, 292.0, 19.0, 1.7], [18.0, 293.0, 20.0, 1.7], [101.0, 292.0, 18.0, 1.4],
]
# Level ground that has to stay at grade: rooms you can enter, and everything the opening films.
const PINNED := [
	Rect2(-149, -37.5, 53, 46.5),     # school, commons and playground
	Rect2(-146, 25, 42, 23),          # promenade
	Rect2(-82, -12, 20, 21),          # church
	Rect2(-13.7, -20, 61.5, 29),      # Flanders, 742, Milhouse
	Rect2(86, -12, 26, 21), Rect2(87.2, -35.8, 25.6, 25),      # Kwik-E-Mart and the drive-in behind it
	Rect2(86, 25, 26, 24),            # retirement castle and its bus
	Rect2(-14, 70, 66, 17),           # Walnut Street shops and Moe's
	Rect2(-67, 43, 24, 44),           # town square and hall
	Rect2(88, 72, 22, 15),            # grocery
	Site.YARD,                        # level from Summit Drive through the office
	Rect2(-154.5, -121, 57, 45),      # Burns Manor
]
# Level where something wide stands, at whatever height the land has there.
const LEVEL := [
	Rect2(-9, 54, 18, 4),             # the pigeons' path
	Rect2(17, 51, 10, 10), Rect2(38.5, 54, 5, 4),              # bandstand, first wheel
	Rect2(-66.5, 122.5, 23, 23),      # fountain and rose beds
	Rect2(-44.8, 110.2, 10.8, 10), Rect2(-74.6, 147.2, 6.4, 6.4),      # lily pond, sundial
	Rect2(267, 195, 13, 12), Rect2(245, 197, 8, 8), Rect2(245, 221, 8, 8),    # Foundry Park
]
# Kerbs. The roadway lies this far under the walks, and dishes a little more along the gutter.
const ROAD_DROP := 0.10
const PAN_DROP := 0.045
const PAN := 3.05
const KERB := 3.5
# The kerb of a block turns its corner on this radius. Round the four corners of the town the outer kerb
# turns about the middle of the crossing instead. Both arcs lie on the level ground of the crossing.
const TURN := BAND - KERB
# A dropped kerb at each end of a zebra: how far it slopes back into the walk, and the lip left at its foot.
# It is level between two points along the kerb and flares out to two more. Metres from the crossing's
# centre on a straight kerb, and metres round the arc from its end.
const SLOPE := 1.6
const LIP := 0.012
const DROPPED := [3.6, 5.1, BAND, 6.9]
const DROPPED_ROUND := [1.1, 1.65]
# Crossings between corners: the school, the manor, the square, the Kwik-E-Mart and the plant.
const MIDBLOCK := [Vector2(-128, 16.98), Vector2(100, 16.98), Vector2(-125, -68), Vector2(6, 95), Vector2(Site.ENTRY.x, Site.ROAD)]


class Patch:
	var xs := PackedFloat32Array()
	var zs := PackedFloat32Array()
	var h := PackedFloat32Array()
	var road := PackedFloat32Array()    # how far the roadway sinks here, and how far a walk does
	var walk := PackedFloat32Array()
	var tilt := PackedVector2Array()    # smooth gradient, for shading only
	# Where the surface folds: for each grid line, a running count along it of the edges that are not
	# flat, and for each cell whether its two triangles differ.
	var fold_x := PackedInt32Array()
	var fold_z := PackedInt32Array()
	var creased := PackedByteArray()
	var walls := []                     # {along_x, at, from, to}, and turn_from or turn_to at a corner
	var piers := []                     # where one stands already: walls that meet share it

	func at(field: PackedFloat32Array, x: float, z: float) -> float:
		var i := clampi(xs.bsearch(x, false) - 1, 0, xs.size() - 2)
		var j := clampi(zs.bsearch(z, false) - 1, 0, zs.size() - 2)
		var u := clampf((x - xs[i]) / (xs[i + 1] - xs[i]), 0.0, 1.0)
		var v := clampf((z - zs[j]) / (zs[j + 1] - zs[j]), 0.0, 1.0)
		var k := j * xs.size() + i
		var n := k + xs.size()
		if u + v <= 1.0:
			return field[k] + u * (field[k + 1] - field[k]) + v * (field[n] - field[k])
		return field[n + 1] + (1.0 - u) * (field[n] - field[n + 1]) + (1.0 - v) * (field[k + 1] - field[n + 1])

	func find_folds() -> void:
		var wide := xs.size()
		var deep := zs.size()
		fold_x.resize(h.size())
		fold_z.resize(h.size())
		for field: PackedFloat32Array in ([h, road, walk] if road.size() else [h]):
			for j in deep - 1:
				for i in wide - 1:
					var k := j * wide + i
					if absf(field[k] + field[k + wide + 1] - field[k + 1] - field[k + wide]) > 0.0001:
						creased[k] = 1
		for i in wide:
			for j in range(1, deep):
				var k := j * wide + i
				var bent := i > 0 and i < wide - 1 and (creased[k - wide] or creased[k - wide - 1])
				if not bent and i > 0 and i < wide - 1:
					for field: PackedFloat32Array in ([h, road, walk] if road.size() else [h]):
						bent = bent or absf((field[k] - field[k - 1]) / (xs[i] - xs[i - 1])
								- (field[k + 1] - field[k]) / (xs[i + 1] - xs[i])) > 0.00003
				fold_x[k] = fold_x[k - wide] + int(bent)
		for j in deep:
			for i in range(1, wide):
				var k := j * wide + i
				var bent := j > 0 and j < deep - 1 and (creased[k - 1] or creased[k - wide - 1])
				if not bent and j > 0 and j < deep - 1:
					for field: PackedFloat32Array in ([h, road, walk] if road.size() else [h]):
						bent = bent or absf((field[k] - field[k - wide]) / (zs[j] - zs[j - 1])
								- (field[k + wide] - field[k]) / (zs[j + 1] - zs[j])) > 0.00003
				fold_z[k] = fold_z[k - 1] + int(bent)

	func gradient(x: float, z: float) -> Vector2:
		var i := clampi(xs.bsearch(x, false) - 1, 0, xs.size() - 2)
		var j := clampi(zs.bsearch(z, false) - 1, 0, zs.size() - 2)
		var u := clampf((x - xs[i]) / (xs[i + 1] - xs[i]), 0.0, 1.0)
		var v := clampf((z - zs[j]) / (zs[j + 1] - zs[j]), 0.0, 1.0)
		var k := j * xs.size() + i
		var n := k + xs.size()
		return tilt[k].lerp(tilt[k + 1], u).lerp(tilt[n].lerp(tilt[n + 1], u), v)


var xs := PackedFloat32Array()      # street centre lines
var zs := PackedFloat32Array()
var midblock := PackedVector2Array()      # where those crossings are. The paint, the gutters and the plough ask here
var _town := Patch.new()
var _blocks: Array[Patch] = []      # by column + row * columns
var _busy := PackedInt32Array()     # summed count of grid cells that are not simply level at grade


func build(roads: Dictionary, lots: Array) -> void:
	xs = PackedFloat32Array(roads.xs)
	zs = PackedFloat32Array(roads.zs)
	_place_crossings(lots)
	_find_turns()
	_town.xs = _lines(xs, LIMITS.position.x, LIMITS.end.x, [CORE.position.x, CORE.end.x], 0)
	_town.zs = _lines(zs, LIMITS.position.y, LIMITS.end.y, [CORE.position.y, CORE.end.y], 1)
	_street_heights()
	_blocks.resize((xs.size() - 1) * (zs.size() - 1))
	for lot: Dictionary in lots:
		var j := _nearest(zs, lot.street)
		var pad := 0.0
		if not _pinned(lot.rect) and lot.id != "home":
			# Stand a step above the street outside the door, and above the drain that takes the roof
			# water. The drain is in the gutter, a kerb lower than the walk.
			pad = maxf(along_avenue(j, lot.entry.x) + 0.12, along_avenue(j, lot.grate.x) - 0.08)
			if maxf(absf(along_avenue(j, lot.entry.x)), absf(along_avenue(j, lot.grate.x))) < 0.001:
				pad = 0.0
		lot["pad"] = pad
	var across := xs.size() - 1
	_spread(func(n: int) -> void: _blocks[n] = _block(n % across, n / across, lots), _blocks.size())
	# Slopes are measured across the seams, so every block has to be there first.
	var patches := [_town] + _blocks
	for patch: Patch in patches:
		patch.tilt.resize(patch.h.size())    # the readers look these up, so they have to be there
		patch.creased.resize(patch.h.size())
	var tilts := []
	tilts.resize(patches.size())
	_spread(func(n: int) -> void:
		tilts[n] = _shade(patches[n]), patches.size())
	for n in patches.size():
		patches[n].tilt = tilts[n]
	_spread(func(n: int) -> void: patches[n].find_folds(), patches.size())
	_measure()


# A crossing moves along its kerb if a roof drain comes through there.
func _place_crossings(lots: Array) -> void:
	midblock.clear()
	for place: Vector2 in MIDBLOCK:
		var x := place.x
		for attempt in 5:
			if not lots.any(func(lot: Dictionary) -> bool:
					return is_equal_approx(lot.street, place.y) and absf(lot.outlet.x - x) < 1.38):
				break
			x = place.x + (1.45 if attempt % 2 == 0 else -1.45) * float(1 + attempt / 2)
		midblock.push_back(Vector2(x, place.y))


# --- questions -------------------------------------------------------------------------------------

func height(x: float, z: float) -> float:
	var patch := patch_at(x, z)
	return patch.at(patch.h, x, z)


# What you stand on: the roadway inside the kerbs, the lawn and the walks outside.
func ground(x: float, z: float) -> float:
	var patch := patch_at(x, z)
	var h := patch.at(patch.h, x, z)
	if patch != _town:
		return h
	var road := on_road(x, z)
	if is_finite(_past_turn(x, z)):
		return h - (_sunk(x, z).x if road else _sunk(x, z).y)
	return h - patch.at(patch.road if road else patch.walk, x, z)


func gradient(x: float, z: float) -> Vector2:
	return patch_at(x, z).gradient(x, z)


func normal(x: float, z: float) -> Vector3:
	var g := gradient(x, z)
	return Vector3(-g.x, 1.0, -g.y).normalized()


func on_road(x: float, z: float) -> bool:
	var past := _past_turn(x, z)
	if is_finite(past):
		return past < -0.001
	return absf(x - xs[_nearest(xs, x)]) < KERB - 0.001 and z > zs[0] - KERB and z < zs[-1] + KERB \
			or absf(z - zs[_nearest(zs, z)]) < KERB - 0.001 and x > xs[0] - KERB and x < xs[-1] + KERB


func along_avenue(j: int, x: float) -> float:
	return _town.at(_town.h, x, zs[j])


func along_street(i: int, z: float) -> float:
	return _town.at(_town.h, xs[i], z)


func patch_at(x: float, z: float) -> Patch:
	var i := xs.bsearch(x, false) - 1
	var j := zs.bsearch(z, false) - 1
	if i < 0 or j < 0 or i >= xs.size() - 1 or j >= zs.size() - 1 \
			or x <= xs[i] + BAND or x >= xs[i + 1] - BAND or z <= zs[j] + BAND or z >= zs[j + 1] - BAND:
		return _town
	return _blocks[j * (xs.size() - 1) + i]


# --- corners ----------------------------------------------------------------------------------------

# A kerb that turns a corner, laid out in rings about the centre of its arc. The roads, the colliders and
# the gutters all take their points from here.
class Turn:
	var centre: Vector2
	var way: Vector2          # signs: which corner of the crossing this is
	var block: bool           # a corner of a block, or else one of the four corners of the town
	var rings: PackedFloat32Array      # from the road to the lawn. INF is the edge of the box it all lies in
	const FACE := 2           # which of them is the kerb face

	func _init(crossing: Vector2, side: Vector2, inside: bool) -> void:
		way = side
		block = inside
		centre = crossing + side * BAND if inside else crossing
		rings = PackedFloat32Array([INF, BAND - PAN, TURN, TURN - 0.1, TURN - SLOPE, BAND - 5.9, 0.0] if inside
				else [0.0, PAN, KERB, KERB + 0.1, 5.9, INF])

	# A quarter turn, from the kerb of the north-south street to the kerb of the other one. The stops
	# fall where the dropped kerbs start and end.
	func angles() -> PackedFloat32Array:
		var level: float = DROPPED_ROUND[0] / TURN
		var stand: float = DROPPED_ROUND[1] / TURN
		var stops := PackedFloat32Array([0.0, level * 0.25, level * 0.5, level * 0.75, level, (level + stand) * 0.5, stand,
				(stand + PI / 4.0) * 0.5, PI / 4.0])
		for k in range(stops.size() - 2, -1, -1):
			stops.push_back(PI / 2.0 - stops[k])
		return stops

	# How far from the arc's centre a ring is in this direction. The lawn and the lanes have square corners.
	func reach(ring: int, angle: float) -> float:
		var r := rings[ring]
		if r == INF:
			r = BAND - PAN if block else BAND
		elif ring != (5 if block else 4):
			return r
		return r / maxf(cos(angle), sin(angle))

	func spot(r: float, angle: float) -> Vector2:
		return centre + way * Vector2(cos(angle), sin(angle)) * (-r if block else r)


var turns: Array[Turn] = []

func _find_turns() -> void:
	for j in zs.size():
		for i in xs.size():
			for side: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var arms := _arms(i, j, side)
				if arms.x == arms.y:
					turns.append(Turn.new(Vector2(xs[i], zs[j]), side, arms.x == 1))


# A point of the drawn ground on one of its rings. The kerb face has two: the road's and the walk's.
func turn_point(turn: Turn, ring: int, angle: float, road: bool) -> Vector3:
	return _sunken(turn.spot(turn.reach(ring, angle), angle), road)


func _sunken(p: Vector2, road: bool) -> Vector3:
	var sunk := _sunk(p.x, p.y)
	return Vector3(p.x, G + height(p.x, p.y) - (sunk.x if road else sunk.y), p.y)


# Does a street leave this crossing on this side, along x and along z?
func _arms(i: int, j: int, side: Vector2) -> Vector2i:
	return Vector2i(int(i < xs.size() - 1 if side.x > 0.0 else i > 0), int(j < zs.size() - 1 if side.y > 0.0 else j > 0))


# Metres behind the kerb face where the kerb turns a corner, less than nothing on the road. Infinite
# wherever the kerbs are straight.
func _past_turn(x: float, z: float) -> float:
	var i := _nearest(xs, x)
	var j := _nearest(zs, z)
	var off := Vector2(x - xs[i], z - zs[j])
	var far := off.abs()
	if maxf(far.x, far.y) > BAND:
		return INF
	var arms := _arms(i, j, off)
	if arms == Vector2i.ONE and minf(far.x, far.y) >= PAN:
		return TURN - far.distance_to(Vector2(BAND, BAND))
	return far.length() - KERB if arms == Vector2i.ZERO else INF


# How far the roadway (x) and the walk (y) have sunk under the lie of the land.
func _sunk(x: float, z: float) -> Vector2:
	# The filmed length of Evergreen Terrace keeps its roadway level with the lawns, so its whole kerb is
	# in the gutter: the dish there is as deep as the drop is elsewhere.
	var film := Rect2(-150, 8, 290, 18)
	var away := Vector2(x, z).distance_to(Vector2(x, z).clamp(film.position, film.end))
	var drop := ROAD_DROP * smoothstep(0.0, 14.0, away)
	var i := _nearest(xs, x)
	var j := _nearest(zs, z)
	var off := Vector2(x - xs[i], z - zs[j])
	var far := off.abs()
	var past := _past_turn(x, z)
	var flat := 1.0       # 1 where the kerb is dropped, down to 0 where it stands
	var full := 0.0       # 0 at a crossing, up to 1 where the filmed gutter has its whole depth
	if is_finite(past):
		if past >= -KERB and _arms(i, j, off) == Vector2i.ONE:
			var angle := atan2(BAND - far.y, BAND - far.x) if far.x < BAND or far.y < BAND else 0.0
			var round_ := TURN * minf(angle, PI / 2.0 - angle)
			flat = 1.0 - clampf((round_ - DROPPED_ROUND[0]) / (DROPPED_ROUND[1] - DROPPED_ROUND[0]), 0.0, 1.0)
		else:
			flat = 0.0
	else:
		# Along x or along z: whichever street this is the edge of.
		var arms := _arms(i, j, off)
		var level := far.y < far.x      # beside the avenue
		if maxf(far.x, far.y) <= BAND:
			level = arms.x == 1 if arms.x != arms.y else far.y < far.x
		var along := far.x if level else far.y
		past = (far.y if level else far.x) - KERB
		flat = clampf((along - DROPPED[0]) / (DROPPED[1] - DROPPED[0]), 0.0, 1.0) \
				* (1.0 - clampf((along - DROPPED[2]) / (DROPPED[3] - DROPPED[2]), 0.0, 1.0))
		full = clampf((along - DROPPED[2]) / (DROPPED[3] - DROPPED[2]), 0.0, 1.0)
		if level:
			for point in midblock:
				if absf(z - point.y) < BAND:
					var here := clampf((absf(x - point.x) - 1.6) / 1.5, 0.0, 1.0)
					flat = maxf(flat, 1.0 - here)
					full = minf(full, here)
	var pan := lerpf(PAN_DROP, PAN_DROP + ROAD_DROP - drop, full)
	return Vector2(drop + pan * clampf((past + KERB - PAN) / (KERB - PAN), 0.0, 1.0),
			(drop + pan - LIP) * flat * (1.0 - clampf(past / SLOPE, 0.0, 1.0)))


# --- using it --------------------------------------------------------------------------------------

# Builders that drape their meshes still lay them out on the flat.
func flat_lots(lots: Array) -> Array:
	var flat := []
	for lot: Dictionary in lots:
		var copy := lot.duplicate()
		copy.floor = G
		copy.entry.y = 0.0 if lot.id == "home" else G
		copy.outlet.y = G
		copy.grate.y = G
		flat.append(copy)
	return flat


# Lift each shape, light or marker by the ground under its middle.
func lift_children(body: Node3D) -> void:
	for child in body.get_children():
		if child is Node3D:
			var at: Vector3 = body.transform * (child as Node3D).position
			(child as Node3D).position.y += height(at.x, at.z)


# Heights for shaders, every two metres. They only need to know roughly how tall a thing is.
func publish() -> void:
	const CELL := 2.0
	var size := Vector2i((LIMITS.size / CELL).ceil()) + Vector2i.ONE
	var reader := Reader.new(self)
	var picture := Image.create_empty(size.x, size.y, false, Image.FORMAT_RF)
	for j in size.y:
		for i in size.x:
			picture.set_pixel(i, j, Color(reader.rise(LIMITS.position.x + i * CELL, LIMITS.position.y + j * CELL), 0, 0))
	_picture = ImageTexture.create_from_image(picture)
	RenderingServer.global_shader_parameter_set(&"town_ground", _picture.get_rid())
	RenderingServer.global_shader_parameter_set(&"town_ground_rect", Vector4(
			LIMITS.position.x - CELL * 0.5, LIMITS.position.y - CELL * 0.5,
			1.0 / (size.x * CELL), 1.0 / (size.y * CELL)))

var _picture: ImageTexture    # the rendering server keeps no reference of its own


# The ground as it is drawn, with a real step at the kerb, so a ball that rolls into a gutter lies in it.
# `ramps` closes that step with a short slope: the body has no step-up, and a wheel should roll over it.
func collider() -> ConcavePolygonShape3D:
	var faces := PackedVector3Array()
	var wide := _town.xs.size() - 1
	for j in _town.zs.size() - 1:
		for i in wide:
			if not _in_town(i, j):
				continue
			var road := _is_road(i, j)
			_solid(faces, _town, i, j, _town.road if road else _town.walk)
			# The kerb face, wherever the next cell is on the other side of it.
			if i + 1 < wide and _in_town(i + 1, j) and _is_road(i + 1, j) != road:
				_step(faces, i + 1, j, i + 1, j + 1)
			if j + 2 < _town.zs.size() and _in_town(i, j + 1) and _is_road(i, j + 1) != road:
				_step(faces, i, j + 1, i + 1, j + 1)
	for patch in _blocks:
		for j in patch.zs.size() - 1:
			for i in patch.xs.size() - 1:
				if not CORE.has_point(Vector2((patch.xs[i] + patch.xs[i + 1]) * 0.5, (patch.zs[j] + patch.zs[j + 1]) * 0.5)):
					_solid(faces, patch, i, j, PackedFloat32Array())
	for turn in turns:
		var angles := turn.angles()
		for k in angles.size() - 1:
			var a := angles[k]
			var b := angles[k + 1]
			for ring in turn.rings.size() - 1:
				var road: bool = ring < turn.FACE
				_facet(faces, turn_point(turn, ring, a, road), turn_point(turn, ring, b, road), turn_point(turn, ring + 1, b, road), turn_point(turn, ring + 1, a, road))
			_facet(faces, turn_point(turn, turn.FACE, a, true), turn_point(turn, turn.FACE, b, true), turn_point(turn, turn.FACE, b, false), turn_point(turn, turn.FACE, a, false))
	return _skin(faces)


func ramps() -> ConcavePolygonShape3D:
	var faces := PackedVector3Array()
	for j in _town.zs.size() - 1:
		for i in _town.xs.size() - 1:
			if not _in_town(i, j) or not _is_road(i, j):
				continue
			var c := []
			var high := 0
			for at: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var lane := absf(_town.xs[at.x] - xs[_nearest(xs, _town.xs[at.x])]) <= PAN + 0.001 \
						or absf(_town.zs[at.y] - zs[_nearest(zs, _town.zs[at.y])]) <= PAN + 0.001
				high += int(not lane)
				c.append(_foot(_town, at.x, at.y, _town.road if lane else _town.walk))
			if high:
				_facet(faces, c[0], c[1], c[2], c[3])
	for turn in turns:
		var angles := turn.angles()
		for k in angles.size() - 1:
			_facet(faces, turn_point(turn, turn.FACE - 1, angles[k], true), turn_point(turn, turn.FACE - 1, angles[k + 1], true),
					turn_point(turn, turn.FACE, angles[k + 1], false), turn_point(turn, turn.FACE, angles[k], false))
	return _skin(faces)


static func _skin(faces: PackedVector3Array) -> ConcavePolygonShape3D:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	return shape


# A cell of the street grid that has ground of its own: not 742, not a lawn, not a rounded corner.
func _in_town(i: int, j: int) -> bool:
	var x := (_town.xs[i] + _town.xs[i + 1]) * 0.5
	var z := (_town.zs[j] + _town.zs[j + 1]) * 0.5
	return not CORE.has_point(Vector2(x, z)) and patch_at(x, z) == _town and not is_finite(_past_turn(x, z))


func _is_road(i: int, j: int) -> bool:
	return on_road((_town.xs[i] + _town.xs[i + 1]) * 0.5, (_town.zs[j] + _town.zs[j + 1]) * 0.5)


func _solid(faces: PackedVector3Array, patch: Patch, i: int, j: int, sink: PackedFloat32Array) -> void:
	var a := _foot(patch, i, j, sink)
	var b := _foot(patch, i + 1, j, sink)
	var c := _foot(patch, i, j + 1, sink)
	var d := _foot(patch, i + 1, j + 1, sink)
	faces.append_array([a, b, c, b, d, c])


func _step(faces: PackedVector3Array, i: int, j: int, to_i: int, to_j: int) -> void:
	_facet(faces, _foot(_town, i, j, _town.road), _foot(_town, to_i, to_j, _town.road),
			_foot(_town, to_i, to_j, _town.walk), _foot(_town, i, j, _town.walk))


static func _facet(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	if a.distance_squared_to(b) > 1e-7 and b.distance_squared_to(c) > 1e-7:
		faces.append_array([a, b, c])
	if c.distance_squared_to(d) > 1e-7 and d.distance_squared_to(a) > 1e-7:
		faces.append_array([a, c, d])


func _foot(patch: Patch, i: int, j: int, sink: PackedFloat32Array) -> Vector3:
	var k := j * patch.xs.size() + i
	return Vector3(patch.xs[i], G + patch.h[k] - (sink[k] if sink.size() else 0.0), patch.zs[j])


# Lay a flat mesh over the hills. `streets` also sinks the roadway between its kerbs.
# Pass and get back [points, normals, colours, indices, stuffs], the last if there are any (batch.gd). Corners are lifted where they stand. Only a
# triangle that crosses a fold in the land is cut, along that fold. The work is shared out over the
# worker threads: the building of the town waits for this, never a frame.
func drape(arrays: Array, streets := false) -> Array:
	var from := Time.get_ticks_msec()
	var points: PackedVector3Array = arrays[0]
	var normals: PackedVector3Array = arrays[1]
	var tints: PackedColorArray = arrays[2]
	var own: PackedFloat32Array = arrays[4] if arrays.size() > 4 else PackedFloat32Array()
	var raised := []
	if streets:
		# Two sides of a kerb share a corner in plan and not in height, so nothing is reused.
		raised.append([PackedVector3Array(), PackedVector3Array()])
		tints = PackedColorArray()
		own = PackedFloat32Array()
	else:
		raised = _share(points.size(), func(begin: int, end: int) -> Array:
			return Reader.new(self).lift(points, normals, begin, end))
	var cut := _share(arrays[3].size(), func(begin: int, end: int) -> Array:
		return Reader.new(self).fold(arrays, streets, begin, end))
	var op: PackedVector3Array = raised[0][0]
	var on: PackedVector3Array = raised[0][1]
	for n in range(1, raised.size()):
		op.append_array(raised[n][0])
		on.append_array(raised[n][1])
	var oi := PackedInt32Array()
	for part: Array in cut:
		var first := op.size()
		op.append_array(part[0])
		on.append_array(part[1])
		tints.append_array(part[2])
		own.append_array(part[5])
		oi.append_array(part[3])
		for i: int in part[4]:
			oi.push_back(first + i)
	spent += Time.get_ticks_msec() - from
	return [op, on, tints, oi, own]

const SHARE := 1500    # corners or indices for one worker, so always whole triangles
const WORKERS := 8     # measured: with every core at it they queue for memory and it takes twice as long
var spent := 0         # milliseconds, for the start-up report
var solid := []        # the bodies house.gd gives the hills


func _share(total: int, work: Callable) -> Array:
	var parts := []
	parts.resize(maxi(1, ceili(total / float(SHARE))))
	var one := func(n: int) -> void:
		parts[n] = work.call(n * SHARE, mini(total, (n + 1) * SHARE))
	_spread(one, parts.size())
	return parts


static func _spread(one: Callable, count: int) -> void:
	if count == 1:
		one.call(0)
	else:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, count, WORKERS, true))


# Reads the land for one worker. It keeps hold of the cell it last looked at: the next corner is
# usually in it too, and workers that all go back to the shared patches queue for them.
class Reader:
	var y := 0.0            # answers from `seek`
	var g := Vector2.ZERO
	var _land: RefCounted
	var _town: Patch
	var _patch: Patch
	var _key := -1
	var _streets_x: PackedFloat32Array
	var _streets_z: PackedFloat32Array
	var _xs: PackedFloat32Array
	var _zs: PackedFloat32Array
	var _h: PackedFloat32Array
	var _road: PackedFloat32Array
	var _walk: PackedFloat32Array
	var _tilt: PackedVector2Array
	var _fold_x: PackedInt32Array
	var _fold_z: PackedInt32Array
	var _creased: PackedByteArray
	var _x0 := INF          # the cell in hand
	var _x1 := -INF
	var _z0 := 0.0
	var _z1 := 0.0
	var _k := 0
	var _wide := 0
	var _flat := false
	var _bent := false
	var _keep := false      # false for a cell of the town grid that lies under a block

	func _init(land: RefCounted) -> void:
		_land = land
		_town = land._town
		_streets_x = land.xs.duplicate()    # its own, so asking costs no queue either
		_streets_z = land.zs.duplicate()
		_enter(_town)

	# Take up the patch that owns a point. The same answer as `patch_at`.
	func _find(x: float, z: float) -> void:
		var i := _streets_x.bsearch(x, false) - 1
		var j := _streets_z.bsearch(z, false) - 1
		var key := -1
		if i >= 0 and j >= 0 and i < _streets_x.size() - 1 and j < _streets_z.size() - 1 \
				and x > _streets_x[i] + BAND and x < _streets_x[i + 1] - BAND \
				and z > _streets_z[j] + BAND and z < _streets_z[j + 1] - BAND:
			key = j * (_streets_x.size() - 1) + i
		if key != _key:
			_key = key
			_enter(_town if key < 0 else _land._blocks[key])

	static func _gap(centres: PackedFloat32Array, at: float) -> float:
		var k := clampi(centres.bsearch(at), 1, centres.size() - 1)
		return minf(absf(at - centres[k - 1]), absf(at - centres[k]))

	func _lane(p: Vector3) -> bool:
		return _gap(_streets_x, p.x) < KERB - 0.001 and p.z > _streets_z[0] - KERB and p.z < _streets_z[-1] + KERB \
				or _gap(_streets_z, p.z) < KERB - 0.001 and p.x > _streets_x[0] - KERB and p.x < _streets_x[-1] + KERB

	func _low(p: Vector3) -> float:
		return 1.0 if p.y < G + 0.0076 and (_gap(_streets_x, p.x) < KERB + 0.002 or _gap(_streets_z, p.z) < KERB + 0.002) else 0.0

	func _enter(patch: Patch) -> void:
		_patch = patch
		_xs = patch.xs
		_zs = patch.zs
		_h = patch.h
		_road = patch.road
		_walk = patch.walk
		_tilt = patch.tilt
		_fold_x = patch.fold_x
		_fold_z = patch.fold_z
		_creased = patch.creased
		_wide = _xs.size()
		_x1 = -INF

	# The land's height and slope at a point.
	func seek(x: float, z: float) -> void:
		if not _keep or x < _x0 or x > _x1 or z < _z0 or z > _z1:
			_find(x, z)
			_cell(x, z)
		if _flat:
			y = 0.0
			g = Vector2.ZERO
			return
		var u := clampf((x - _x0) / (_x1 - _x0), 0.0, 1.0)
		var v := clampf((z - _z0) / (_z1 - _z0), 0.0, 1.0)
		var k := _k
		var n := k + _wide
		if u + v <= 1.0:
			y = _h[k] + u * (_h[k + 1] - _h[k]) + v * (_h[n] - _h[k])
		else:
			y = _h[n + 1] + (1.0 - u) * (_h[n] - _h[n + 1]) + (1.0 - v) * (_h[k + 1] - _h[n + 1])
		g = _tilt[k].lerp(_tilt[k + 1], u).lerp(_tilt[n].lerp(_tilt[n + 1], u), v)

	func rise(x: float, z: float) -> float:
		if not _keep or x < _x0 or x > _x1 or z < _z0 or z > _z1:
			_find(x, z)
			_cell(x, z)
		return _at(_h, clampf((x - _x0) / (_x1 - _x0), 0.0, 1.0), clampf((z - _z0) / (_z1 - _z0), 0.0, 1.0))

	func _cell(x: float, z: float) -> void:
		var i := clampi(_xs.bsearch(x, false) - 1, 0, _wide - 2)
		var j := clampi(_zs.bsearch(z, false) - 1, 0, _zs.size() - 2)
		_x0 = _xs[i]
		_x1 = _xs[i + 1]
		_z0 = _zs[j]
		_z1 = _zs[j + 1]
		_k = j * _wide + i
		_bent = _creased[_k] != 0
		var mx := (_x0 + _x1) * 0.5
		var mz := (_z0 + _z1) * 0.5
		_keep = _key >= 0 or _gap(_streets_x, mx) < BAND or _gap(_streets_z, mz) < BAND \
				or mx < _streets_x[0] or mx > _streets_x[-1] or mz < _streets_z[0] or mz > _streets_z[-1]
		var n := _k + _wide
		_flat = _h[_k] == 0.0 and _h[_k + 1] == 0.0 and _h[n] == 0.0 and _h[n + 1] == 0.0 \
				and _tilt[_k] == Vector2.ZERO and _tilt[_k + 1] == Vector2.ZERO \
				and _tilt[n] == Vector2.ZERO and _tilt[n + 1] == Vector2.ZERO

	# How far the road (1) or a walk (0) has sunk at the point last asked for.
	func _sink(x: float, z: float, deep: float) -> float:
		if _key >= 0:
			return 0.0
		var u := clampf((x - _x0) / (_x1 - _x0), 0.0, 1.0)
		var v := clampf((z - _z0) / (_z1 - _z0), 0.0, 1.0)
		return lerpf(_at(_walk, u, v), _at(_road, u, v), deep)

	func _at(field: PackedFloat32Array, u: float, v: float) -> float:
		var k := _k
		var n := k + _wide
		if u + v <= 1.0:
			return field[k] + u * (field[k + 1] - field[k]) + v * (field[n] - field[k])
		return field[n + 1] + (1.0 - u) * (field[n] - field[n + 1]) + (1.0 - v) * (field[k + 1] - field[n + 1])

	func lift(points: PackedVector3Array, normals: PackedVector3Array, begin: int, end: int) -> Array:
		var op := points.slice(begin, end)
		var on := normals.slice(begin, end)
		for i in op.size():
			var p := op[i]
			seek(p.x, p.z)
			if _flat:
				continue
			p.y += y
			op[i] = p
			var n := on[i]
			on[i] = Vector3(n.x - g.x * n.y, n.y, n.z - g.y * n.y).normalized()
		return [op, on]

	func fold(arrays: Array, streets: bool, begin: int, end: int) -> Array:
		var points: PackedVector3Array = arrays[0]
		var normals: PackedVector3Array = arrays[1]
		var tints: PackedColorArray = arrays[2]
		var index: PackedInt32Array = arrays[3]
		var own: PackedFloat32Array = arrays[4] if arrays.size() > 4 else PackedFloat32Array()
		var ow := PackedFloat32Array()
		var op := PackedVector3Array()
		var on := PackedVector3Array()
		var oc := PackedColorArray()
		var kept := PackedInt32Array()
		var fresh := PackedInt32Array()
		var deep := Vector3.ZERO
		for t in range(begin, end, 3):
			var ia := index[t]
			var ib := index[t + 1]
			var ic := index[t + 2]
			var a := points[ia]
			var b := points[ib]
			var c := points[ic]
			var low := a.min(b).min(c)
			var high := a.max(b).max(c)
			if not streets and (high.x - low.x < 0.8 and high.z - low.z < 0.8 or _land._level(low, high)):
				# A leaf or a chair leg spans no bend worth cutting. Lifting its corners was enough.
				kept.push_back(ia)
				kept.push_back(ib)
				kept.push_back(ic)
				continue
			if streets:
				var mid := (a + b + c) / 3.0
				deep = Vector3.ONE if _lane(mid) else Vector3(_low(a), _low(b), _low(c))
			var plain := _plain(low, high)
			if plain and not streets:
				kept.push_back(ia)
				kept.push_back(ib)
				kept.push_back(ic)
				continue
			if plain:
				var first := op.size()
				for k in 3:
					var i := index[t + k]
					var p := points[i]
					var n := normals[i]
					seek(p.x, p.z)
					p.y += y - _sink(p.x, p.z, deep[k])
					op.push_back(p)
					on.push_back(Vector3(n.x - g.x * n.y, n.y, n.z - g.y * n.y).normalized())
					oc.push_back(tints[i])
					if own:
						ow.append_array(own.slice(i * 4, i * 4 + 4))
					fresh.push_back(first + k)
				continue
			# A corner is its plan position and its share of b and c.
			var whole := PackedVector4Array([Vector4(a.x, a.z, 0, 0), Vector4(b.x, b.z, 1, 0), Vector4(c.x, c.z, 0, 1)])
			var tiles := []
			for strip: PackedVector4Array in _part(whole, _streets_x, 0):
				for piece: PackedVector4Array in _part(strip, _streets_z, 1):
					_bend(tiles, piece)
			var one := tints[ia] == tints[ib] and tints[ia] == tints[ic]
			for tile: PackedVector4Array in tiles:
				var first := op.size()
				for p in tile:
					var share := 1.0 - p.z - p.w
					seek(p.x, p.y)
					var h := y
					if streets:
						h -= _sink(p.x, p.y, share * deep.x + p.z * deep.y + p.w * deep.z)
					op.push_back(Vector3(p.x, a.y * share + b.y * p.z + c.y * p.w + h, p.y))
					var n := normals[ia] * share + normals[ib] * p.z + normals[ic] * p.w
					on.push_back(Vector3(n.x - g.x * n.y, n.y, n.z - g.y * n.y).normalized())
					oc.push_back(tints[ia] if one else tints[ia] * share + tints[ib] * p.z + tints[ic] * p.w)
					if own:
						for k in 3:
							ow.push_back(own[ia * 4 + k] * share + own[ib * 4 + k] * p.z + own[ic * 4 + k] * p.w)
						ow.push_back(own[ia * 4 + 3])     # what it is made of is a number, not a blend
				for k in range(1, tile.size() - 1):
					fresh.push_back(first)
					fresh.push_back(first + k)
					fresh.push_back(first + k + 1)
		return [op, on, oc, kept, fresh, ow]

	# True if no fold runs through this rectangle, so whatever lies on it needs no cutting.
	func _plain(low: Vector3, high: Vector3) -> bool:
		if _keep and low.x >= _x0 and high.x <= _x1 and low.z >= _z0 and high.z <= _z1:
			return not _bent
		_find((low.x + high.x) * 0.5, (low.z + high.z) * 0.5)
		if _key >= 0:
			if low.x < _xs[0] or high.x > _xs[-1] or low.z < _zs[0] or high.z > _zs[-1]:
				return false
		elif not (_gap(_streets_x, low.x) <= BAND + 0.001 and _gap(_streets_x, high.x) <= BAND + 0.001 and high.x - low.x < 3.0 * BAND
				or _gap(_streets_z, low.z) <= BAND + 0.001 and _gap(_streets_z, high.z) <= BAND + 0.001 and high.z - low.z < 3.0 * BAND):
			return false
		var i0 := clampi(_xs.bsearch(low.x + 0.0004, false) - 1, 0, _wide - 2)
		var i1 := clampi(_xs.bsearch(high.x - 0.0004, true), i0 + 1, _wide - 1)
		var j0 := clampi(_zs.bsearch(low.z + 0.0004, false) - 1, 0, _zs.size() - 2)
		var j1 := clampi(_zs.bsearch(high.z - 0.0004, true), j0 + 1, _zs.size() - 1)
		if i1 == i0 + 1 and j1 == j0 + 1:
			return _creased[j0 * _wide + i0] == 0
		for i in range(i0 + 1, i1):
			if _fold_x[j1 * _wide + i] > _fold_x[j0 * _wide + i]:
				return false
		for j in range(j0 + 1, j1):
			if _fold_z[j * _wide + i1] > _fold_z[j * _wide + i0]:
				return false
		return true

	# Cut where the level ground across a street meets a block.
	func _part(shape: PackedVector4Array, centres: PackedFloat32Array, axis: int) -> Array:
		var low := INF
		var high := -INF
		for p in shape:
			low = minf(low, p[axis])
			high = maxf(high, p[axis])
		var lines := PackedFloat32Array()
		var k := centres.bsearch(low - BAND)
		while k < centres.size() and centres[k] - BAND < high:
			lines.push_back(centres[k] - BAND)
			lines.push_back(centres[k] + BAND)
			k += 1
		var pieces := []
		for at in lines:
			if at > low + 0.0004 and at < high - 0.0004:
				shape = _slice(pieces, shape, axis, at)
		if shape.size() > 2:
			pieces.append(shape)
		return pieces

	# Cut one patch's piece along the grid lines that are really folds, then along a cell's diagonal.
	func _bend(tiles: Array, shape: PackedVector4Array) -> void:
		var mid := Vector4.ZERO
		var low := shape[0]
		var high := shape[0]
		for p in shape:
			mid += p
			low = low.min(p)
			high = high.max(p)
		mid /= shape.size()
		_find(mid.x, mid.y)
		var j0 := _zs.bsearch(low.y + 0.0004, false) - 1
		var j1 := _zs.bsearch(high.y - 0.0004, true)
		var i := _xs.bsearch(low.x + 0.0004, true)
		var strips := []
		# An upright face is a line in plan. It still counts the folds of the cells beside it.
		j0 = clampi(j0, 0, _zs.size() - 2)
		j1 = clampi(j1, j0 + 1, _zs.size() - 1) * _wide
		j0 *= _wide
		while i < _wide and _xs[i] < high.x - 0.0004:
			if _fold_x[j1 + i] > _fold_x[j0 + i]:
				shape = _slice(strips, shape, 0, _xs[i])
			i += 1
		if shape.size() > 2:
			strips.append(shape)
		for strip: PackedVector4Array in strips:
			low = strip[0]
			high = strip[0]
			for p in strip:
				low = low.min(p)
				high = high.max(p)
			var i0 := clampi(_xs.bsearch(low.x + 0.0004, false) - 1, 0, _wide - 2)
			var i1 := clampi(_xs.bsearch(high.x - 0.0004, true), i0 + 1, _wide - 1)
			var j := _zs.bsearch(low.y + 0.0004, true)
			var cells := []
			while j < _zs.size() and _zs[j] < high.y - 0.0004:
				if _fold_z[j * _wide + i1] > _fold_z[j * _wide + i0]:
					strip = _slice(cells, strip, 1, _zs[j])
				j += 1
			if strip.size() > 2:
				cells.append(strip)
			for cell: PackedVector4Array in cells:
				_halve(tiles, cell)

	# A cell is two triangles. If they are not one plane, cut along the join.
	func _halve(tiles: Array, cell: PackedVector4Array) -> void:
		var mid := Vector4.ZERO
		for p in cell:
			mid += p
		mid /= cell.size()
		_cell(mid.x, mid.y)
		if not _bent:
			tiles.append(cell)
			return
		var side := PackedFloat32Array()
		var below := false
		var above := false
		for p in cell:
			var s := (p.x - _x0) / (_x1 - _x0) + (p.y - _z0) / (_z1 - _z0) - 1.0
			side.push_back(s)
			below = below or s < -0.0005
			above = above or s > 0.0005
		if not (below and above):
			tiles.append(cell)
			return
		for half: PackedVector4Array in _cut(cell, side):
			if half.size() > 2:
				tiles.append(half)

	# Move everything short of the line to `done` and give back the rest.
	func _slice(done: Array, shape: PackedVector4Array, axis: int, at: float) -> PackedVector4Array:
		var side := PackedFloat32Array()
		var below := false
		var above := false
		for p in shape:
			var s := p[axis] - at
			side.push_back(s)
			below = below or s < -0.0002
			above = above or s > 0.0002
		if not below:
			return shape
		if not above:
			done.append(shape)
			return PackedVector4Array()
		var halves := _cut(shape, side)
		if halves[0].size() > 2:
			done.append(halves[0])
		return halves[1]

	func _cut(shape: PackedVector4Array, side: PackedFloat32Array) -> Array:
		var under := PackedVector4Array()
		var over := PackedVector4Array()
		for k in shape.size():
			var n := (k + 1) % shape.size()
			if side[k] <= 0.0:
				under.push_back(shape[k])
			if side[k] >= 0.0:
				over.push_back(shape[k])
			if side[k] * side[n] < 0.0:
				var p := shape[k].lerp(shape[n], side[k] / (side[k] - side[n]))
				under.push_back(p)
				over.push_back(p)
		return [under, over]


# Whole buildings stand on their pads. Close the wedge under a wall where the lawn falls away.
func foundations(batch: RefCounted, lots: Array) -> void:
	for lot: Dictionary in lots:
		if lot.special or _pinned(lot.rect):
			continue
		var r: Rect2 = lot.rect.grow(0.03)
		var y := G + float(lot.pad)
		var tint := Color("#8d8791") if lot.kind in ["house", "apartment"] else Color("#7a7580")
		var c := [Vector3(r.position.x, y, r.position.y), Vector3(r.position.x, y, r.end.y),
				Vector3(r.end.x, y, r.end.y), Vector3(r.end.x, y, r.position.y)]
		for k in 4:
			var p: Vector3 = c[k]
			var q: Vector3 = c[(k + 1) % 4]
			var drop := Vector3.DOWN * 1.6
			batch.face(p + drop, q + drop, q + Vector3.UP * 0.05, tint, p + Vector3.UP * 0.05)
	# The first batch that has a building in a block draws that block's garden walls.
	for lot: Dictionary in lots:
		var patch := patch_at(lot.rect.get_center().x, lot.rect.get_center().y)
		for wall: Dictionary in patch.walls:
			if not wall.has("built"):
				wall.built = true
				_stone(batch, patch, wall)


# A garden wall with a flat coping that follows the upper lawn, and a pier wherever it stops or turns.
# One flat colour. A pair of stones here and there says "masonry", the way a cartoonist would draw it.
const STONE := [Color("#b3a4a8"), Color("#a99ba6"), Color("#b8a79f")]
const COPING := Color("#d6cbc7ed")    # tagged as a roof is, so snow settles on it and rain darkens it
const PROUD := 0.09     # how far the wall stands above the lawn behind it
const FALL := 0.3       # the most its top steps down in one length

func _stone(batch: RefCounted, patch: Patch, wall: Dictionary) -> void:
	var count := ceili((wall.to - wall.from) / 0.9)
	var run: float = (wall.to - wall.from) / count
	var low := PackedFloat32Array()
	var top := PackedFloat32Array()
	for n in count + 1:
		var t: float = wall.from + n * run
		var p := patch.at(patch.h, t, wall.at - THIN) if wall.along_x else patch.at(patch.h, wall.at - THIN, t)
		var q := patch.at(patch.h, t, wall.at + THIN) if wall.along_x else patch.at(patch.h, wall.at + THIN, t)
		low.push_back(G + minf(p, q))
		top.push_back(G + maxf(p, q))
	# Where the two lawns have met there is nothing to hold back, and a wall would only be a loose slab.
	var n := 0
	while n < count:
		var first := n
		while n < count and maxf(top[n] - low[n], top[n + 1] - low[n + 1]) > 0.14:
			n += 1
		var most := 0.0
		for k in range(first, n + 1):
			most = maxf(most, top[k] - low[k])
		if (n - first) * run > 1.5 and most > 0.3:
			_wall_run(batch, patch, wall, first, n, run, low, top)
		n = maxi(n, first + 1)


func _wall_run(batch: RefCounted, patch: Patch, wall: Dictionary, first: int, last: int, run: float,
		low: PackedFloat32Array, land: PackedFloat32Array) -> void:
	var top := PackedFloat32Array()
	for n in range(first, last + 1):
		top.push_back(land[n] + PROUD)
	# The lawn behind may drop away fast at an end. The wall comes down after it in easy steps.
	if wall.has("turn_from") and first == 0:
		top[0] = maxf(top[0], top[1])
	if wall.has("turn_to") and wall.from + last * run > wall.to - 0.01:
		top[-1] = maxf(top[-1], top[-2])
	for n in range(1, top.size()):
		top[n] = maxf(top[n], top[n - 1] - FALL)
	for n in range(top.size() - 2, -1, -1):
		top[n] = maxf(top[n], top[n + 1] - FALL)
	var tint: Color = STONE[posmod(hash(Vector2i(int(wall.at * 10.0), int(wall.from))), STONE.size())]
	for n in range(first, last):
		var a: float = wall.from + n * run
		var high := top[n - first]
		var high_on := top[n - first + 1]
		var foot := minf(low[n], low[n + 1])
		_length(batch, wall, a, a + run, 0.16, foot - 0.12, foot - 0.12, high, high_on, tint)
		_length(batch, wall, a, a + run, 0.22, high, high_on, high + 0.09, high_on + 0.09, COPING)
		var pick := posmod(hash(Vector3i(n, int(wall.at * 10.0), int(wall.from))), 20)
		var room := minf(high, high_on) - maxf(low[n], low[n + 1])
		if pick < 4 and room > 0.6:
			var y := maxf(low[n], low[n + 1]) + (room - 0.45) * (0.3 + 0.15 * pick)
			_length(batch, wall, a + run * 0.05, a + run * 0.6, 0.17, y, y, y + 0.2, y + 0.2, tint.darkened(0.1))
			_length(batch, wall, a + run * 0.38, a + run * 0.95, 0.17, y + 0.23, y + 0.23, y + 0.42, y + 0.42, tint.darkened(0.06))
	for end in [first, last]:
		var t: float = wall.from + end * run
		if wall.has("turn_from") and end == 0:
			t = wall.turn_from
		elif wall.has("turn_to") and t > wall.to - 0.01:
			t = wall.turn_to
		var spot := Vector2(t, wall.at) if wall.along_x else Vector2(wall.at, t)
		if patch.piers.any(func(other: Vector2) -> bool: return other.distance_to(spot) < 0.6):
			continue
		patch.piers.append(spot)
		var high := top[end - first] + 0.2
		var foot := low[end] - 0.25
		var at := Vector3(spot.x, (high + foot) * 0.5, spot.y)
		batch.box(at, Vector3(0.5, high - foot, 0.5), tint)
		at.y = high + 0.05
		batch.box(at, Vector3(0.62, 0.1, 0.62), COPING)


# A block of wall between two points along it, with its own height at each end.
func _length(batch: RefCounted, wall: Dictionary, a: float, b: float, half: float,
		low_a: float, low_b: float, high_a: float, high_b: float, tint: Color) -> void:
	var c := []
	for side: float in [-half, half]:
		for t: float in [a, b]:
			var x: float = t if wall.along_x else wall.at + side
			var z: float = wall.at + side if wall.along_x else t
			c.append(Vector3(x, low_a if t == a else low_b, z))
			c.append(Vector3(x, high_a if t == a else high_b, z))
	# c: 0/1 near side at a, 2/3 near side at b, 4/5 far side at a, 6/7 far side at b
	var quads := [[2, 0, 1, 3], [4, 6, 7, 5], [0, 4, 5, 1], [6, 2, 3, 7], [1, 5, 7, 3], [0, 2, 6, 4]]
	for q: Array in quads:
		if wall.along_x:
			batch.face(c[q[0]], c[q[1]], c[q[2]], tint, c[q[3]])
		else:
			batch.face(c[q[3]], c[q[2]], c[q[1]], tint, c[q[0]])


# --- shaping ---------------------------------------------------------------------------------------

func _nearest(lines: PackedFloat32Array, at: float) -> int:
	var k := clampi(lines.bsearch(at), 1, lines.size() - 1)
	return k - 1 if at - lines[k - 1] < lines[k] - at else k


func _pinned(r: Rect2) -> bool:
	for zone: Rect2 in PINNED:
		if zone.has_point(r.get_center()):
			return true
	return false


# Grid lines across the town: the edges of every street's parts, then nothing wider than STEP.
func _lines(centres: PackedFloat32Array, from: float, to: float, extra: Array, axis: int) -> PackedFloat32Array:
	var fixed := [from, to] + extra
	for c in centres:
		for d: float in [0.0, PAN, KERB, KERB + 0.1, 5.1, 5.9, BAND, DROPPED[3]]:
			for at: float in [c - d, c + d]:
				if at > from and at < to:
					fixed.append(at)
	var lines := Array(_filled(fixed))
	# These come after the filling, so a crossing does not shift the grid under every lawn on its line.
	if axis == 0:
		for point in midblock:
			for d: float in [-3.1, -1.6, 1.6, 3.1]:
				_line(lines, point.x + d)
	lines.sort()
	return PackedFloat32Array(lines)


static func _filled(fixed: Array) -> PackedFloat32Array:
	fixed.sort()
	var lines := PackedFloat32Array([fixed[0]])
	for k in range(1, fixed.size()):
		var gap: float = fixed[k] - fixed[k - 1]
		if gap < 0.002:
			continue
		var count := ceili(gap / STEP - 0.001)
		for n in range(1, count + 1):
			lines.push_back(lerpf(fixed[k - 1], fixed[k], float(n) / count))
	return lines


static func _run(s: float, length: float, a: float, b: float) -> float:
	s -= BAND
	var e := length - 2.0 * BAND
	var grade := (b - a) / (e - EASE)
	if s <= 0.0:
		return a
	if s >= e:
		return b
	if s < EASE:
		return a + grade * s * s / (2.0 * EASE)
	if s > e - EASE:
		return b - grade * (e - s) * (e - s) / (2.0 * EASE)
	return a + grade * (s - EASE * 0.5)


func _avenue(j: int, x: float) -> float:
	var i := clampi(xs.bsearch(x, false) - 1, 0, xs.size() - 2)
	return _run(clampf(x, xs[0], xs[-1]) - xs[i], xs[i + 1] - xs[i], CROSSINGS[j][i], CROSSINGS[j][i + 1])


func _street(i: int, z: float) -> float:
	var j := clampi(zs.bsearch(z, false) - 1, 0, zs.size() - 2)
	# The hill on each side of 742 is over before it reaches the level gardens.
	var stop := 31.0 if j == 1 and (i == 3 or i == 4) else 0.0
	var h := _run(clampf(z, zs[0], zs[-1]) - zs[j], zs[j + 1] - zs[j] - stop, CROSSINGS[j][i], CROSSINGS[j + 1][i])
	if j == 2 and SAGS.has(i) and z > SAG_FROM and z < SAG_TO:
		h += SAGS[i] * 0.5 * (1.0 - cos(TAU * (z - SAG_FROM) / (SAG_TO - SAG_FROM)))
	return h


func _street_heights() -> void:
	var wide := _town.xs.size()
	for j in _town.zs.size():
		var z := _town.zs[j]
		var row := _nearest(zs, z)
		var off_z := absf(z - zs[row])
		for i in wide:
			var x := _town.xs[i]
			var column := _nearest(xs, x)
			var off_x := absf(x - xs[column])
			var h := 0.0
			if off_z <= BAND + 0.001 or z < zs[0] or z > zs[-1]:
				h = _avenue(row, x)
			elif off_x <= BAND + 0.001 or x < xs[0] or x > xs[-1]:
				h = _street(column, z)
			_town.h.push_back(h)
			var sunk := _sunk(x, z)
			_town.road.push_back(sunk.x)
			_town.walk.push_back(sunk.y)


func _block(i: int, j: int, lots: Array) -> Patch:
	var patch := Patch.new()
	var frame := Rect2(xs[i] + BAND, zs[j] + BAND, xs[i + 1] - xs[i] - 2.0 * BAND, zs[j + 1] - zs[j] - 2.0 * BAND)
	var pads := []      # [rect, height]
	var walks := []     # [rect, height at the door, z at the door, z at the pavement]
	for zone: Rect2 in PINNED:
		if zone.intersects(frame):
			pads.append([zone.intersection(frame), 0.0])
	for lot: Dictionary in lots:
		if lot.rect.intersects(frame) and not _pinned(lot.rect):
			var r: Rect2 = lot.rect.grow(0.05)
			# The front step and the porch stand on the pad too.
			if lot.front == "south":
				r.end.y += 1.2
			else:
				r = Rect2(r.position.x, r.position.y - 1.2, r.size.x, r.size.y + 1.2)
			pads.append([r.intersection(frame), lot.pad])
			var door := r.end.y if lot.front == "south" else r.position.y
			var kerb := frame.end.y if lot.front == "south" else frame.position.y
			if absf(kerb - door) > 1.0:
				walks.append([Rect2(lot.entry.x - 0.9, minf(door, kerb), 1.8, absf(kerb - door)), lot.pad, door, kerb])
			if lot.id == "row-12":     # the flats share their level with the parking court behind
				pads.append([Rect2(74.8, -42.2, 11.2, 7.6), lot.pad])
	var level := []
	for zone: Rect2 in LEVEL:
		if zone.intersects(frame):
			level.append(zone)
	var lines_x := []
	var lines_z := []
	for x in _town.xs:
		if x >= frame.position.x - 0.001 and x <= frame.end.x + 0.001:
			lines_x.append(x)
	for z in _town.zs:
		if z >= frame.position.y - 0.001 and z <= frame.end.y + 0.001:
			lines_z.append(z)
	for r: Rect2 in (pads + walks).map(func(p: Array) -> Rect2: return p[0]) + level:
		for x: float in [r.position.x, r.end.x]:
			_line(lines_x, x)
		for z: float in [r.position.y, r.end.y]:
			_line(lines_z, z)
	for zone: Rect2 in level:
		pads.append([zone, _hang(i, j, frame, zone.get_center().x, zone.get_center().y)])
	var hang := func(x: float, z: float) -> float: return _hang(i, j, frame, x, z)
	_lay(patch, lines_x, lines_z)
	_settle(patch, pads + walks, hang)
	_find_walls(patch, frame, pads, lots)
	if not patch.walls.is_empty():
		# Give each wall its own strip of ground, thin enough to hide inside the stone.
		for wall: Dictionary in patch.walls:
			var lines: Array = lines_z if wall.along_x else lines_x
			while lines.any(func(at: float) -> bool: return absf(absf(at - wall.at) - THIN) < 0.035):
				wall.at += 0.03
			lines.append_array([wall.at - THIN, wall.at + THIN])
		for again in 4:
			_grow_together(patch)
			_turn_corners(patch)
			for wall: Dictionary in patch.walls:
				for end: float in [wall.from, wall.from + 0.8, wall.to - 0.8, wall.to]:
					_line(lines_x if wall.along_x else lines_z, end)
			_lay(patch, lines_x, lines_z)
			_settle(patch, pads + walks, hang)
			var useful := patch.walls.filter(func(wall: Dictionary) -> bool: return _holds(patch, wall))
			if useful.size() < patch.walls.size():
				patch.walls = useful
				patch.h = PackedFloat32Array()
				_settle(patch, pads + walks, hang)
			if not _run_on(patch, frame, pads, lots):
				break
	return patch


# A wall is worth building if it holds back a knee-high step for a few metres.
static func _holds(patch: Patch, wall: Dictionary) -> bool:
	if wall.has("turn_from") or wall.has("turn_to"):
		return true
	var held := 0.0
	var t: float = wall.from
	while t < wall.to:
		var a: float = wall.at - THIN
		var b: float = wall.at + THIN
		var drop := patch.at(patch.h, t, a) - patch.at(patch.h, t, b) if wall.along_x else patch.at(patch.h, a, t) - patch.at(patch.h, b, t)
		held += 0.5 if absf(drop) > 0.35 else 0.0
		t += 0.5
	return held > 3.0


# Two that have been carried on into each other are one wall.
static func _grow_together(patch: Patch) -> void:
	for n in range(patch.walls.size() - 1, 0, -1):
		var wall: Dictionary = patch.walls[n]
		for m in n:
			var other: Dictionary = patch.walls[m]
			if other.along_x == wall.along_x and absf(other.at - wall.at) < 1.6 and other.from < wall.to + 1.0 and other.to > wall.from - 1.0:
				# An end that turned a corner may now be the middle.
				for side: String in ["turn_from", "turn_to"]:
					other.erase(side)
				other.from = minf(other.from, wall.from)
				other.to = maxf(other.to, wall.to)
				patch.walls.remove_at(n)
				break


# Two walls that cross near their ends are the corner of one yard. Neither runs on past the other.
static func _turn_corners(patch: Patch) -> void:
	for wall: Dictionary in patch.walls:
		for other: Dictionary in patch.walls:
			if other.along_x == wall.along_x or wall.at < other.from - 1.0 or wall.at > other.to + 1.0:
				continue
			if absf(wall.from - other.at) < CORNER:
				wall.from = other.at - THIN
				wall.turn_from = other.at
			elif absf(wall.to - other.at) < CORNER:
				wall.to = other.at + THIN
				wall.turn_to = other.at

const CORNER := 4.0


# A wall that stops where the drop is still high leaves a cliff at its end. Carry it on until the two
# sides have nearly met, or something is in the way.
func _run_on(patch: Patch, frame: Rect2, pads: Array, lots: Array) -> bool:
	var longer := false
	for wall: Dictionary in patch.walls:
		for way: float in [-1.0, 1.0]:
			if wall.has("turn_to" if way > 0.0 else "turn_from"):
				continue
			var end: float = wall.to if way > 0.0 else wall.from
			var t := end - way * 0.8
			var drop := absf(patch.at(patch.h, t, wall.at - THIN) - patch.at(patch.h, t, wall.at + THIN)) if wall.along_x \
					else absf(patch.at(patch.h, wall.at - THIN, t) - patch.at(patch.h, wall.at + THIN, t))
			if drop < 0.4:
				continue
			var low := frame.position.x if wall.along_x else frame.position.y
			var high := frame.end.x if wall.along_x else frame.end.y
			var next := clampf(end + way * 2.5, low + VERGE, high - VERGE)
			var added := Rect2(minf(end, next), wall.at - 0.3, absf(next - end), 0.6) if wall.along_x \
					else Rect2(wall.at - 0.3, minf(end, next), 0.6, absf(next - end))
			if absf(next - end) < 0.5 or _in_the_way(added, lots) \
					or pads.any(func(pad: Array) -> bool: return (pad[0] as Rect2).intersects(added)):
				continue
			if way > 0.0:
				wall.to = next
			else:
				wall.from = next
			longer = true
	return longer


# Every front walk stays open.
static func _in_the_way(body: Rect2, lots: Array) -> bool:
	return lots.any(func(lot: Dictionary) -> bool:
		return Rect2(lot.entry.x - 1.6, minf(lot.entry.z, lot.street), 3.2, absf(lot.street - lot.entry.z)).intersects(body))


static func _lay(patch: Patch, lines_x: Array, lines_z: Array) -> void:
	lines_x.sort()
	lines_z.sort()
	patch.xs = PackedFloat32Array(lines_x)
	patch.zs = PackedFloat32Array(lines_z)
	patch.h = PackedFloat32Array()


# Where the lawn beside a level pad would be too steep to mow, two level yards meet at a low stone
# wall instead. It stands halfway to the next pad or walk and runs a little past the building.
const THIN := 0.08
const VERGE := 1.2      # walls keep clear of the poles, benches and boxes that line a walk
const MOWABLE := 0.34

func _find_walls(patch: Patch, frame: Rect2, pads: Array, lots: Array) -> void:
	for pad: Array in pads:
		var r: Rect2 = pad[0]
		if r in LEVEL:
			continue    # a park has no yards to divide
		for side in 4:
			var along_x := side > 1
			var out := -1.0 if side % 2 == 0 else 1.0
			var edge: float = [r.position.x, r.end.x, r.position.y, r.end.y][side]
			var a := (r.position.x if along_x else r.position.y)
			var b := (r.end.x if along_x else r.end.y)
			var limit: float = [frame.position.x, frame.end.x, frame.position.y, frame.end.y][side]
			if absf(limit - edge) < 0.6:
				continue
			var steep := 0.0
			for n in 9:
				var t := lerpf(a + 0.1, b - 0.1, n / 8.0)
				for reach: float in [0.7, 1.4, 2.4]:
					if reach < absf(limit - edge):
						var p := Vector2(t, edge + out * reach) if along_x else Vector2(edge + out * reach, t)
						var q := Vector2(t, edge + out * (reach - 0.7)) if along_x else Vector2(edge + out * (reach - 0.7), t)
						steep = maxf(steep, absf(patch.at(patch.h, p.x, p.y) - patch.at(patch.h, q.x, q.y)) / 0.7)
			if steep < MOWABLE:
				continue
			var from := maxf(a - 2.0, (frame.position.x if along_x else frame.position.y) + VERGE)
			var to := minf(b + 2.0, (frame.end.x if along_x else frame.end.y) - VERGE)
			# The next thing in the way.
			for other: Array in pads:
				var o: Rect2 = other[0]
				var near: float = [o.end.x, o.position.x, o.end.y, o.position.y][side]
				var o_from := o.position.x if along_x else o.position.y
				var o_to := o.end.x if along_x else o.end.y
				if o != r and o_from < to and o_to > from and (near - edge) * out > -0.01 and (limit - near) * out > 0.0:
					limit = near
			var gap := absf(limit - edge)
			if gap < 0.6:
				continue
			var at := edge + out * minf(gap * 0.5, 1.5)
			_add_wall(patch, {"along_x": along_x, "at": at, "from": from, "to": to}, lots)


func _add_wall(patch: Patch, wall: Dictionary, lots: Array) -> void:
	if _in_the_way(Rect2(wall.from, wall.at - 0.3, wall.to - wall.from, 0.6) if wall.along_x
			else Rect2(wall.at - 0.3, wall.from, 0.6, wall.to - wall.from), lots):
		return
	for other: Dictionary in patch.walls:
		if other.along_x == wall.along_x and absf(other.at - wall.at) < 1.6 and other.from < wall.to and other.to > wall.from:
			other.from = minf(other.from, wall.from)
			other.to = maxf(other.to, wall.to)
			return
	patch.walls.append(wall)


# Pads are cut into the hill and the lawn between them settles like a sheet pulled over the edges:
# no bump, and the least slope that joins everything. Further off it goes back to the hill's own shape.
const RETURN := 14.0    # metres over which it does

static func _settle(patch: Patch, pads: Array, hang: Callable) -> void:
	var wide := patch.xs.size()
	var deep := patch.zs.size()
	var base := PackedFloat32Array()
	var off := PackedFloat32Array()     # how far each point is moved from the hill
	var free := PackedInt32Array()
	for j in deep:
		var z := patch.zs[j]
		for i in wide:
			var x := patch.xs[i]
			var h: float = hang.call(x, z)
			var move := 0.0
			var held := i == 0 or j == 0 or i == wide - 1 or j == deep - 1
			if not held:
				for pad: Array in pads:
					if (pad[0] as Rect2).grow(0.04).has_point(Vector2(x, z)):
						move = float(pad[1]) - h
						if pad.size() > 2:
							# A front walk is one even ramp. It does not dip and swell with the lawn beside it.
							move += (hang.call(x, pad[3]) - pad[1]) * (z - pad[2]) / (pad[3] - pad[2])
						held = true
						break
			base.push_back(h)
			off.push_back(move)
			if not held:
				free.push_back(j * wide + i)
	# Weights of the four neighbours. The grid is uneven, so near lines pull harder.
	var pull := PackedVector4Array()
	for k in free:
		var i := k % wide
		var j := k / wide
		var w := patch.xs[i] - patch.xs[i - 1]
		var e := patch.xs[i + 1] - patch.xs[i]
		var n := patch.zs[j] - patch.zs[j - 1]
		var s := patch.zs[j + 1] - patch.zs[j]
		var all := Vector4((n + s) / w, (n + s) / e, (w + e) / n, (w + e) / s)
		# Nothing pulls across a wall.
		for wall: Dictionary in patch.walls:
			var t := patch.xs[i] if wall.along_x else patch.zs[j]
			var side := (patch.zs[j] if wall.along_x else patch.xs[i]) - float(wall.at)
			if absf(side) < THIN + 0.01 and t > wall.from - 0.001 and t < wall.to + 0.001:
				if wall.along_x:
					all = Vector4(all.x, all.y, 0.0 if side > 0.0 else all.z, 0.0 if side < 0.0 else all.w)
				else:
					all = Vector4(0.0 if side > 0.0 else all.x, 0.0 if side < 0.0 else all.y, all.z, all.w)
		pull.push_back(all / (all.x + all.y + all.z + all.w + (w + e) * (n + s) * 0.5 / (RETURN * RETURN)))
	for pass_ in 90:
		var most := 0.0
		for m in free.size():
			var k := free[m]
			var p := pull[m]
			var step := p.x * off[k - 1] + p.y * off[k + 1] + p.z * off[k - wide] + p.w * off[k + wide] - off[k]
			off[k] += 1.6 * step
			most = maxf(most, absf(step))
		if most < 0.0005:
			break
	for k in base.size():
		patch.h.push_back(base[k] + off[k])


# A line closer than this to another would only make slivers. Pads give way by that much.
static func _line(lines: Array, at: float) -> void:
	for other: float in lines:
		if absf(other - at) < 0.03:
			return
	lines.append(at)


# The lawn hangs between the four streets round it (a Coons patch), with any hill of its own on top.
func _hang(i: int, j: int, frame: Rect2, x: float, z: float) -> float:
	var u := (x - frame.position.x) / frame.size.x
	var v := (z - frame.position.y) / frame.size.y
	var north := along_avenue(j, x)
	var south := along_avenue(j + 1, x)
	var west := along_street(i, z)
	var east := along_street(i + 1, z)
	var corners := lerpf(lerpf(CROSSINGS[j][i], CROSSINGS[j][i + 1], u),
			lerpf(CROSSINGS[j + 1][i], CROSSINGS[j + 1][i + 1], u), v)
	var h := lerpf(north, south, v) + lerpf(west, east, u) - corners
	for hill: Array in MOUNDS:
		var far := Vector2(x - hill[0], z - hill[1]).length() / float(hill[2])
		if far < 1.0:
			var edge := minf(minf(x - frame.position.x, frame.end.x - x), minf(z - frame.position.y, frame.end.y - z))
			h += hill[3] * (1.0 - far * far) * (1.0 - far * far) * smoothstep(0.0, 7.0, edge)
	return h


func _shade(patch: Patch) -> PackedVector2Array:
	var tilt := PackedVector2Array()
	tilt.resize(patch.h.size())
	var wide := patch.xs.size()
	var reader := Reader.new(self)
	for j in patch.zs.size():
		for i in wide:
			var x := patch.xs[i]
			var z := patch.zs[j]
			if patch == _town and (x <= LIMITS.position.x or x >= LIMITS.end.x or z <= LIMITS.position.y or z >= LIMITS.end.y):
				continue
			var x0 := x - 1.0
			var x1 := x + 1.0
			var z0 := z - 1.0
			var z1 := z + 1.0
			for wall: Dictionary in patch.walls:
				# The drop at a wall is stone. It must not shade the lawn beside it.
				if wall.along_x and x > wall.from - 0.01 and x < wall.to + 0.01:
					if z < wall.at:
						z1 = minf(z1, wall.at - THIN)
					else:
						z0 = maxf(z0, wall.at + THIN)
				elif not wall.along_x and z > wall.from - 0.01 and z < wall.to + 0.01:
					if x < wall.at:
						x1 = minf(x1, wall.at - THIN)
					else:
						x0 = maxf(x0, wall.at + THIN)
			tilt[j * wide + i] = Vector2((reader.rise(x1, z) - reader.rise(x0, z)) / (x1 - x0),
					(reader.rise(x, z1) - reader.rise(x, z0)) / (z1 - z0))
	return tilt


# Count the grid cells that need any work, summed from the corner, so a mesh on level ground is
# passed straight through.
func _measure() -> void:
	var wide := _town.xs.size()
	_busy.resize(wide * _town.zs.size())
	for j in range(1, _town.zs.size()):
		for i in range(1, wide):
			var k := j * wide + i
			var x := (_town.xs[i] + _town.xs[i - 1]) * 0.5
			var z := (_town.zs[j] + _town.zs[j - 1]) * 0.5
			var patch := patch_at(x, z)
			var work := false
			if patch == _town:
				for n: int in [k, k - 1, k - wide, k - wide - 1]:
					work = work or absf(_town.h[n]) > 0.0001 or _town.road[n] > 0.0001 or _town.walk[n] > 0.0001
			else:
				for a: float in [_town.xs[i - 1], x, _town.xs[i]]:
					for b: float in [_town.zs[j - 1], z, _town.zs[j]]:
						work = work or absf(patch.at(patch.h, a, b)) > 0.0001
			_busy[k] = int(work) + _busy[k - 1] + _busy[k - wide] - _busy[k - wide - 1]


func _level(low: Vector3, high: Vector3) -> bool:
	var i0 := clampi(_town.xs.bsearch(low.x + 0.0005, false) - 1, 0, _town.xs.size() - 2)
	var i1 := clampi(_town.xs.bsearch(high.x - 0.0005, false), i0 + 1, _town.xs.size() - 1)
	var j0 := clampi(_town.zs.bsearch(low.z + 0.0005, false) - 1, 0, _town.zs.size() - 2)
	var j1 := clampi(_town.zs.bsearch(high.z - 0.0005, false), j0 + 1, _town.zs.size() - 1)
	var wide := _town.xs.size()
	return _busy[j1 * wide + i1] - _busy[j0 * wide + i1] - _busy[j1 * wide + i0] + _busy[j0 * wide + i0] == 0
