# Bake a small overhead height field once. Both the particle shader and the water
# simulation sample it. No collision body or ray query is needed per drop.
extends RefCounted

const SIZE := 512
const SPAN := 48.0
const ORIGIN := Vector2(-16, -24)
const CELL := SPAN / SIZE
var heights := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RF)
var origin := ORIGIN
var span_m := SPAN
var cells := SIZE
var pitch := CELL
var texture: ImageTexture
var tree := AABB()
var umbrella: Node
var canopy := Transform3D.IDENTITY
var radius := 0.0
var upstream := Vector3.UP
var driving := false


func bake(house: House) -> void:
	if house.layout.has("town_rooms"):
		# Keep the original texel pitch at 742. Every outlying roof also
		# shelters its occupants and any vessel carried through the door.
		# Shift by 512 whole rows to cover the north plant and its office.
		# The southern lots still fit, and texel centres stay on the same grid.
		origin = Vector2(-256, -240)
		cells = 6144
		span_m = cells * pitch
		heights = Image.create_empty(cells, cells, false, Image.FORMAT_RH)
	umbrella = house.get_tree().get_first_node_in_group(&"rain_umbrella")
	heights.fill(Color(-100.0, 0, 0))    # open sky, even over the lowest street
	# The open steps to the shelter drop below the usual ground plane.
	for yard: String in house.layout.get("yards", {}):
		var area := bounds(house.layout.yards[yard])
		if area.position.y < -1.0:
			heights.fill_rect(_footprint(area), Color(area.position.y, 0, 0))
	var spans := []
	for lot: Dictionary in house.layout.get("facades", []):
		var r: Rect2 = lot.rect
		var area := AABB(Vector3(r.position.x, lot.floor, r.position.y), Vector3(r.size.x, lot.height, r.size.y))
		spans.append([area.end.y, _footprint(area)])
	for room: String in house.view.rooms:
		if not house._yards.has(room):
			var b: AABB = house.view.rooms[room]
			spans.append([b.end.y, _footprint(b.grow(0.12))])
	# A bay stands out from the wall under a hood of its own, which reaches a hand past the glass.
	for bay in house.bays:
		var glass: AABB = bay.center.global_transform * bay.center.get_aabb()
		for leaf in bay.leaves:
			glass = glass.merge(leaf.part.global_transform * leaf.part.get_aabb())
		spans.append([glass.end.y + .1, _footprint(glass.grow(.19))])
	# The two sides of the house have overlapping gables. Paint the highest
	# surface last, including where one side of a roof has been cut away.
	for roof: Dictionary in house.layout.get("roofs", []):
		var b := bounds(roof.box)
		if roof.name == "treehouse pitched roof":
			tree = b
		# Scan parallel to the ridge in either orientation. A cut at
		# the garage wall must stay clear all the way up to the verge.
		var along := 1 if roof.get("axis") == "north" else 0
		var across := 1 - along
		var axis := Vector3.AXIS_X if along == 1 else Vector3.AXIS_Z
		var area := _footprint(b)
		var cuts: Array[Rect2i] = []
		for cut: Array in roof.cut:
			cuts.append(_footprint(bounds(cut)))
		cuts.sort_custom(func(a: Rect2i, c: Rect2i) -> bool: return a.position[along] < c.position[along])
		for row in range(area.position[across], area.end[across]):
			var distance := origin[across] + (row + .5) * pitch - b.get_center()[axis]
			var high := b.end.y - b.size.y * absf(distance) / (.5 * b.size[axis])
			var start := area.position[along]
			for cut in cuts:
				if row >= cut.position[across] and row < cut.end[across]:
					var stop := mini(cut.position[along], area.end[along])
					if start < stop:
						spans.append([high, _run(along, row, start, stop)])
					start = maxi(start, cut.end[along])
			if start < area.end[along]:
				spans.append([high, _run(along, row, start, area.end[along])])
	spans.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for span: Array in spans:
		heights.fill_rect(span[1], Color(span[0], 0, 0))
	texture = ImageTexture.create_from_image(heights)


# A roof put up after the bake: a bandstand, a bus shelter. Call publish() once when all of them stand.
func shade(area: Rect2, high: float) -> void:
	var rect := _footprint(AABB(Vector3(area.position.x, 0, area.position.y), Vector3(area.size.x, 1, area.size.y)))
	heights.fill_rect(rect, Color(high, 0, 0))


# The same for a round roof. `eave` is a point in the middle, at the height it keeps dry below.
func shade_round(eave: Vector3, r: float) -> void:
	var at := (Vector2(eave.x, eave.z) - origin) / pitch
	r /= pitch
	for y in range(ceili(at.y - r - .5), floori(at.y + r - .5) + 1):
		var half := sqrt(maxf(r * r - pow(y + .5 - at.y, 2.0), 0.0))
		heights.fill_rect(Rect2i(roundi(at.x - half), y, roundi(half * 2.0), 1), Color(eave.y, 0, 0))


func publish() -> void:
	texture.update(heights)


static func _run(along: int, row: int, start: int, stop: int) -> Rect2i:
	return Rect2i(start, row, stop - start, 1) if along == 0 else Rect2i(row, start, 1, stop - start)


static func bounds(pair: Array) -> AABB:
	var low := Vector3(pair[0][0], pair[0][1], pair[0][2])
	return AABB(low, Vector3(pair[1][0], pair[1][1], pair[1][2]) - low)


func _footprint(box: AABB) -> Rect2i:
	var a := Vector2i(((Vector2(box.position.x, box.position.z) - origin) / pitch).floor())
	var b := Vector2i(((Vector2(box.end.x, box.end.z) - origin) / pitch).ceil())
	return Rect2i(a, b - a).intersection(Rect2i(0, 0, cells, cells))


func under_roof(p: Vector3) -> bool:
	var uv := (Vector2(p.x, p.z) - origin) / pitch
	return uv.x >= 0 and uv.y >= 0 and uv.x < cells and uv.y < cells and heights.get_pixel(int(uv.x), int(uv.y)).r > p.y


# A wall also shelters a strip of ground downwind. Match the six
# height samples in rain_cover.gdshaderinc. Snow retains its vertical
# cover even when a gust blows the apparent flakes almost sideways.
func in_rain_shadow(p: Vector3) -> bool:
	if under_roof(p):
		return true
	if driving:
		for height: float in SHADOW_HEIGHTS:
			if under_roof(p + upstream * height):
				return true
	return false


const SHADOW_HEIGHTS := [.35, .95, 1.65, 2.6, 3.9, 5.4]


func follow(wind: Vector2, speed: float) -> void:
	upstream = Vector3(-wind.x / speed, 1.0, -wind.y / speed)
	radius = umbrella.radius() if umbrella else 0.0
	if radius > 0.0:
		canopy = umbrella.canopy()


# Project a point back along the blowing rain to the umbrella's tilted rim.
# At the edge only part of the listener is sheltered, so the sound blends.
func shelter(p: Vector3, feather := 0.0) -> float:
	if radius <= 0.0:
		return 0.0
	var n := canopy.basis.y
	var cosine := upstream.dot(n)
	if absf(cosine) < 0.001:
		return 0.0
	var from_rim := p - canopy.origin
	var t := -from_rim.dot(n) / cosine
	if t < 0.0:
		return 0.0
	var distance := (from_rim + upstream * t).length()
	if feather == 0.0:
		return 1.0 if distance <= radius else 0.0
	return 1.0 - smoothstep(radius - feather, radius + feather, distance)
