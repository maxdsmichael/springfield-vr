extends RefCounted
## The dark under a car. A grey sky has no sun to draw a shadow, and a car without one hangs above the road.
## One decal for each car, and all share one picture. For the PC only: a decal is not free on the Quest.

const Marks := preload("res://lib/wheel_marks.gd")
const SIZE := Vector3(2.3, .26, 4.9)   # the box ends below the sills, so the paint keeps its colour

static var _picture: ImageTexture


# `body` stands on the ground with its nose to -z.
static func under(body: Node3D) -> void:
	if _picture == null:
		_picture = _paint()
	var shade := Decal.new()
	shade.name = "Shade"
	shade.texture_albedo = _picture
	shade.size = SIZE
	shade.upper_fade = .9
	shade.lower_fade = .2
	shade.distance_fade_enabled = true
	shade.distance_fade_begin = 60.0
	shade.distance_fade_length = 20.0
	shade.cull_mask &= ~Marks.LAYER   # a track darkens the road that lies in the shade already
	body.add_child(shade)


# Dark below the floor, soft at the edge, and darkest where the four tyres stand.
static func _paint() -> ImageTexture:
	var picture := Image.create_empty(48, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 48:
			var at := Vector2(((x + .5) / 48.0 - .5) * SIZE.x, ((y + .5) / 96.0 - .5) * SIZE.z)
			var edge := maxf(absf(at.x) - .62, absf(at.y) - 1.85)
			var dark := .56 * (1.0 - smoothstep(-.12, .50, edge))
			var tyre := Vector2(absf(at.x) - .70, (absf(at.y) - 1.39) * .72).length()
			picture.set_pixel(x, y, Color(0, 0, 0, maxf(dark, .84 * (1.0 - smoothstep(.06, .34, tyre)))))
	return ImageTexture.create_from_image(picture)
