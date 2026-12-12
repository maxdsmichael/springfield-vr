# Bake a small overhead height field once. Both the particle shader and the water
# simulation sample it. No collision body or ray query is needed per drop.
extends RefCounted

const SIZE := 512
const SPAN := 48.0
const ORIGIN := Vector2(-16, -24)
const CELL := SPAN / SIZE
var heights := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RF)
var texture: ImageTexture
var tree := AABB()
var umbrella: Node
var canopy := Transform3D.IDENTITY
var radius := 0.0
var upstream := Vector3.UP


func bake(house: House) -> void:
	umbrella = house.get_tree().get_first_node_in_group(&"rain_umbrella")
	heights.fill(Color(-1.0, 0, 0))
	var spans := []
	for room: String in house.view.rooms:
		if not house._yards.has(room):
			var b: AABB = house.view.rooms[room]
			spans.append([b.end.y, _footprint(b.grow(0.12))])
	# The two sides of the house have overlapping gables. Paint the highest
	# surface last, including where one side of a roof has been cut away.
	for roof: Dictionary in house.layout.get("roofs", []):
		var b := bounds(roof.box)
		if roof.name == "treehouse pitched roof":
			tree = b
		var area := _footprint(b)
		var cuts: Array[Rect2i] = []
		for cut: Array in roof.cut:
			cuts.append(_footprint(bounds(cut)))
		for row in range(area.position.y, area.end.y):
			var z := ORIGIN.y + (row + 0.5) * CELL
			var high := b.end.y - b.size.y * absf(z - b.get_center().z) / (0.5 * b.size.z)
			var x := area.position.x
			for cut in cuts:
				if row >= cut.position.y and row < cut.end.y:
					if x < cut.position.x:
						spans.append([high, Rect2i(x, row, cut.position.x - x, 1)])
					x = maxi(x, cut.end.x)
			if x < area.end.x:
				spans.append([high, Rect2i(x, row, area.end.x - x, 1)])
	spans.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for span: Array in spans:
		heights.fill_rect(span[1], Color(span[0], 0, 0))
	texture = ImageTexture.create_from_image(heights)


static func bounds(pair: Array) -> AABB:
	var low := Vector3(pair[0][0], pair[0][1], pair[0][2])
	return AABB(low, Vector3(pair[1][0], pair[1][1], pair[1][2]) - low)


func _footprint(box: AABB) -> Rect2i:
	var a := Vector2i(((Vector2(box.position.x, box.position.z) - ORIGIN) / CELL).floor())
	var b := Vector2i(((Vector2(box.end.x, box.end.z) - ORIGIN) / CELL).ceil())
	return Rect2i(a, b - a).intersection(Rect2i(0, 0, SIZE, SIZE))


func under_roof(p: Vector3) -> bool:
	var uv := (Vector2(p.x, p.z) - ORIGIN) / CELL
	return uv.x >= 0 and uv.y >= 0 and uv.x < SIZE and uv.y < SIZE and heights.get_pixel(int(uv.x), int(uv.y)).r > p.y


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
