extends MultiMeshInstance3D
## Every split-flap card in town: the big countdown and the year on Town Hall, the four lanterns of the
## square, and the lamp posts that carry no badge. They are one mesh and one draw call, and each still
## turns alone. A leaf falls over the hinge and covers the lower half, as in an old railway station.
##
## Numbers are told once, with the moment on the show's own clock. The hall's card turns at once and the
## lamps answer outward from it. A lamp without power goes dark and keeps the number it had.

enum {TURN, RUSH, TRY, BACK}    # a new number, the same in a hurry, a leaf that does not make it, and one that thinks better of it
const TEN := 10           # the cells of the sheet after 0 to 9
const BLANK := 11
const HALL := 0           # the places in the lists below. The street comes after them
const YEAR := 1
const LONE := 5           # the left lantern of the square, seen from the stand
const STREET := 9
const TAKES: Array[float] = [.24, .15, .66, .42]    # seconds each kind of turn needs
const SPREAD := 220.0     # metres a second at which a number runs out over the town...
const LATEST := .32       # ...and the furthest lamps wait no longer than this. All are still again within a second
const LAMP := .74         # metres: how high a card on a lamp is
const CELL := Vector2i(224, 320)

var shown := PackedInt32Array()       # the number each card has, or is turning to
var _front := PackedInt32Array()      # what its leaf covers...
var _behind := PackedInt32Array()     # ...and what comes out from behind it
var _since := PackedFloat32Array()
var _how := PackedByteArray()
var _heard := PackedInt32Array()      # how much of what was told it has followed
var _late := PackedFloat32Array()
var _lit := PackedFloat32Array()
var _block := PackedStringArray()
var _moving := PackedByteArray()
var _told := []                       # [when, number, how]
var _now := INF
var _sorry := -INF                    # when the lone lamp took its seven back. It swings a little after that
var _awake := false                   # something turns, or a lamp has yet to hear a number
var _places: Array[Transform3D] = []


func setup(town: Node) -> void:
	name = "Split-flap cards"
	var hall: String = town.lots[town.index["C3-s2"]].block
	_add(Vector3(-62.2, 7.6, 55.95), 2.4, hall)
	for i in 4:
		_add(Vector3(-47.8 + (i - 1.5) * .92, 7.6, 55.83), 1.12, hall)
	# The square's lanterns wear theirs on top, clear of the badge on the post.
	for z: float in [3.6, -3.6]:
		for x: float in [-3.6, 3.6]:
			_add(Vector3(-55 + x, 3.83, 70 + z), LAMP, hall)
	for i in range(0, town.streets.lamp_mounts.size(), 3):    # festivals/mounts.gd leaves these free
		var post: Transform3D = town.streets.lamp_mounts[i]
		_add(Vector3(0, 2.62, .13), LAMP, town.lots[town.nearest_site(post.origin)].block, post)
	for list: Variant in [shown, _front, _behind, _heard, _moving, _how, _since, _lit]:
		list.resize(_places.size())
	_lit.fill(1.0)
	for i in range(LONE, _places.size()):
		_late.append(minf(_places[i].origin.distance_to(_places[HALL].origin) / SPREAD, LATEST))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true    # with custom data and no colour, an instance is black in Compatibility
	multimesh.mesh = _card()
	multimesh.instance_count = _places.size()
	var span := AABB(_places[0].origin, Vector3.ZERO)
	for i in _places.size():
		multimesh.set_instance_transform(i, _places[i])
		multimesh.set_instance_color(i, Color.WHITE)
		span = span.expand(_places[i].origin)
	multimesh.custom_aabb = span.grow(3.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_meta(&"no_ink", true)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://town/seasons/newyear/flaps.gdshader")
	paint.set_shader_parameter("numbers", _numbers())
	material_override = paint
	rest()


func _add(at: Vector3, high: float, block: String, post := Transform3D.IDENTITY) -> void:
	_places.append(post * Transform3D(Basis.from_scale(Vector3.ONE * high), at))
	_block.append(block)


# A card one metre high: the case, two fixed halves, and the leaf with a front and a back.
func _card() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var iron := Color("2b2738")
	var brass := Color("c8963c")
	for side: int in [-1, 1]:
		_block_of(st, Vector3(side * .385, 0, -.02), Vector3(.05, 1.12, .12), iron)
		_block_of(st, Vector3(0, side * .535, -.02), Vector3(.82, .05, .12), iron)
		_block_of(st, Vector3(side * .375, 0, .045), Vector3(.045, .075, .03), brass)
	_block_of(st, Vector3(0, 0, -.06), Vector3(.8, 1.1, .08), Color("15131d"))
	_block_of(st, Vector3(0, 0, -.16), Vector3(.34, .5, .16), iron)    # the works, and what holds it to a post
	_leaf(st, 1, .006, .5, 0.0)
	_leaf(st, 2, -.5, -.006, 0.0)
	_leaf(st, 3, .006, .5, .014)
	_leaf(st, 4, .006, .5, .002)
	return st.commit()


func _block_of(st: SurfaceTool, at: Vector3, size: Vector3, tint: Color) -> void:
	st.set_color(tint)
	st.set_uv(Vector2.ZERO)
	st.set_uv2(Vector2.ZERO)
	for axis in 3:
		for way: float in [-.5, .5]:
			var out := Vector3.ZERO
			out[axis] = way * 2.0
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			u[(axis + 1) % 3] = size[(axis + 1) % 3] * .5
			v[(axis + 2) % 3] = size[(axis + 2) % 3] * .5
			var c := at + out * size[axis] * .5
			if way < 0.0:
				u = -u
			st.set_normal(out)
			for p: Vector3 in [c - u - v, c + u + v, c + u - v, c - u - v, c - u + v, c + u + v]:
				st.add_vertex(p)


func _leaf(st: SurfaceTool, part: int, low: float, high: float, z: float) -> void:
	st.set_color(Color.WHITE)
	st.set_uv2(Vector2(part, 0))
	var back := part == 4
	st.set_normal(Vector3.FORWARD if back else Vector3.BACK)
	var corners: Array[Vector2] = [Vector2(-1, low), Vector2(-1, high), Vector2(1, high), Vector2(1, low)]
	for i: int in ([0, 2, 1, 0, 3, 2] if back else [0, 1, 2, 0, 2, 3]):
		var p := corners[i]
		# The back carries the lower half, and is read once it has turned over.
		st.set_uv(Vector2(.5 + p.x * .5, .5 + p.y * (1.0 if back else -1.0)))
		st.add_vertex(Vector3(p.x * .347, p.y, z))


# The numbers, drawn once from the project's own font: 0 to 9, then 10, then a blank.
static func _numbers() -> ImageTexture:
	const HIGH := 300
	var writer := TextServerManager.get_primary_interface()
	var face: RID = Menu.font().get_rids()[0]
	var size := Vector2i(HIGH, 0)
	var sheet := Image.create_empty(CELL.x * 12, CELL.y, false, Image.FORMAT_LA8)
	for number in 11:
		var word := Image.create_empty(CELL.x * 2, CELL.y, false, Image.FORMAT_LA8)
		var wide := 0
		var tall := 0
		for letter in str(number):
			var glyph := writer.font_get_glyph_index(face, HIGH, letter.unicode_at(0), 0)
			writer.font_render_glyph(face, size, glyph)
			var drawn := Rect2i(writer.font_get_glyph_uv_rect(face, size, glyph))
			var page := writer.font_get_glyph_texture_idx(face, size, glyph)
			word.blit_rect(writer.font_get_texture_image(face, size, page), drawn, Vector2i(wide, 0))
			wide += drawn.size.x + 10
			tall = maxi(tall, drawn.size.y)
		word.crop(wide - 10, tall)
		word.resize(mini(wide - 10, 190), 262)
		sheet.blit_rect(word, Rect2i(Vector2i.ZERO, word.get_size()),
				Vector2i(number * CELL.x + (CELL.x - word.get_width()) / 2, (CELL.y - 262) / 2))
	sheet.generate_mipmaps()
	return ImageTexture.create_from_image(sheet)


# As before the show, at once: a ten in every lamp, and the old year.
func rest() -> void:
	_told.clear()
	_heard.fill(0)
	_moving.fill(0)
	_now = INF    # whatever was turning has long landed
	_sorry = -INF
	shown.fill(TEN)
	for i in 4:
		shown[YEAR + i] = [2, 0, 2, 6][i]
	for i in shown.size():
		_front[i] = shown[i]
		_behind[i] = shown[i]
		_draw(i, 0.0)
	multimesh.set_instance_transform(LONE, _places[LONE])


# A number for the whole town. TRY lets every leaf start for it and fall back.
func tell(number: int, when: float, how := TURN) -> void:
	_told.append([when, number, how])
	_turn(HALL, number, when, how)


# One card, by itself.
func _turn(i: int, number: int, when: float, how: int) -> void:
	_awake = true
	if how < TRY and shown[i] == number:
		return
	# A leaf that was only trying goes on from where it is.
	var over := _fallen(i, when) if _moving[i] and _how[i] == TRY else 0.0
	_front[i] = number if how == BACK else shown[i]
	_behind[i] = shown[i] if how == BACK else number
	if how != TRY:
		shown[i] = number
	_how[i] = how
	_since[i] = when - .72 * sqrt(over) * TAKES[how]
	_moving[i] = 1


func next_year(when: float) -> void:
	_turn(YEAR + 3, 7, when, TURN)


# The left lantern alone gets its hopes up, and then sees that nobody else did.
func lone(number: int, when: float, how: int) -> void:
	_turn(LONE, number, when, how)
	if how == BACK:
		_sorry = when


func set_power(block: String, on: bool) -> void:
	_awake = true
	for i in _places.size():
		if _block[i] == block:
			_lit[i] = float(on)
			_draw(i, _fallen(i, _now))


# `clock` is the show's. INF puts every card where it is going. Returns false once they all rest.
func tick(clock: float) -> bool:
	_now = clock
	if not _awake:
		return false
	var busy := false
	for i in _places.size():
		if i >= LONE and _heard[i] < _told.size() and _lit[i] > 0.0:
			while _heard[i] < _told.size() and _told[_heard[i]][0] + _late[i - LONE] <= clock:
				var word: Array = _told[_heard[i]]
				_heard[i] += 1
				_turn(i, word[1], word[0] + _late[i - LONE], word[2])
			busy = busy or _heard[i] < _told.size()
		if not _moving[i]:
			continue
		_moving[i] = int(clock - _since[i] < TAKES[_how[i]])
		_draw(i, _fallen(i, clock))
		busy = true
	_awake = busy
	var age := clock - _sorry
	if age < 1.5:
		_awake = true    # it is a little embarrassed about it
		var shy := .10 * exp(-3.2 * age) * sin(15.0 * age) * float(age < 1.4)
		multimesh.set_instance_transform(LONE, _places[LONE] * Transform3D(Basis(Vector3.BACK, shy), Vector3.ZERO))
	return busy


# How far the leaf is over at this moment, 0 to 1.
func _fallen(i: int, clock: float) -> float:
	var u := clampf((clock - _since[i]) / TAKES[_how[i]], 0.0, 1.0)
	match _how[i]:
		TRY:    # over the top, a moment of doubt, and back up
			var doubt := .03 * sin(70.0 * u) * float(u > .25 and u < .6)
			return .60 * smoothstep(0.0, .25, u) * (1.0 - smoothstep(.6, 1.0, u)) + doubt
		BACK:
			return 1.0 - smoothstep(.12, 1.0, u)
	# It falls, and claps down with one small bounce.
	return minf(pow(u / .72, 2.0), 1.0) - .09 * sin(PI * clampf((u - .72) / .28, 0.0, 1.0))


func _draw(i: int, fallen: float) -> void:
	multimesh.set_instance_custom_data(i, Color(_front[i], _behind[i], fallen, _lit[i]))
