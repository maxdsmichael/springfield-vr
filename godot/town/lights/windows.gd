# Night faces for the PC town. The exterior builder supplies its actual
# frame at each opening, including mirrored walls and offset entrances.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const WARM := [Color("ffd283"), Color("ffe2a8"), Color("ffb978"), Color("ffd79d")]
const COOL := [Color("b2dee5"), Color("ffeabf"), Color("8bc6d8"), Color("c8e8dc")]
const CLEAR := Color(.55, .79, .9, .12)
const BOOKS := [Color("9c6755"), Color("597789"), Color("d3983e"), Color("765473")]
const CLOTH := [Color("c75757"), Color("589488"), Color("805889"), Color("bf884b")]
const REACH := 112.0    # let the trim outlast the light
# The lamps beside the doors, in hours after noon: the first comes on, and each next group so much later.
# Then the same for going out in the morning. night.gdshader draws them and fixtures.gd lights the step below.
const PORCH := Vector4(5.3, .16, 18.2, .2)
# The shops do the same, each with its windows and its sign: ten groups, which count on from the four at the doors.
const SHOP := Vector4(5.2, .1, 18.0, .1)

var glazing := ShaderMaterial.new()
# The buildings that have window glass: lot id -> [its block, its number among that block's]. The glass of a
# block is one mesh, so each pane carries that number, and the air indoors is looked up by it
# (lib/climate/town_air.gd, glazing.gdshader).
var glazed := {}
var rows := {}        # block -> its row in that table
var _slots := {}      # block -> how many of its buildings have glass so far
var _slot := -1
var _site := ""
var _block := ""
var _panes := Node3D.new()
var _blocks := {}
var _lining: Batch
var _inside: Batch
var _glass: Batch
var _paint := ShaderMaterial.new()
var _batches := {}
var _parts := {}
var _power := {}
var _batch: Batch
var _kind := ""
var _seed := 0
var _night := false
var sconces := []     # [where, lot id, group]: a lamp beside a front door. fixtures.gd lights them
var spills := []      # [where, lot id, width, group]: a lit shop window at street level
var _id := ""


func setup() -> void:
	_panes.name = "Windows"
	get_parent().add_child(_panes)
	glazing.shader = preload("res://town/lights/glazing.gdshader")
	_paint.shader = preload("res://town/lights/night.gdshader")
	_paint.set_shader_parameter("porch_hours", PORCH)
	_paint.set_shader_parameter("shop_hours", SHOP)
	visible = _night


func lot(site: Dictionary) -> void:
	_batch = null
	_slot = -1
	_site = ""
	if site.id == "home":
		return
	var block: String = site.block
	_site = site.id
	_block = block
	if not _batches.has(block):
		_batches[block] = Batch.new()
		_blocks[block] = [Batch.new(), Batch.new(), Batch.new()]
	_lining = _blocks[block][0]
	_inside = _blocks[block][1]
	_glass = _blocks[block][2]
	_batch = _batches[block]
	_kind = site.kind
	_seed = hash(site.id)
	_id = site.id


func finish(paint: Material) -> void:
	for block: String in _blocks:
		var b: Array = _blocks[block]
		b[0].bake(_panes, "Reveals " + block, paint, 0)
		b[1].bake(_panes, "Furnishings " + block, paint, 69)
		b[2].bake(_panes, "Glass " + block, glazing, 162)
	_blocks.clear()
	_lining = null
	_inside = null
	_glass = null
	for block: String in _batches:
		var batch: Batch = _batches[block]
		var count := get_child_count()
		batch.bake(self, "Night " + block, _paint, REACH)
		if count == get_child_count():
			continue
		var part := get_child(count) as MeshInstance3D
		_parts[block] = part
		part.visible = _power.get(block, true)
	_batch = null
	_batches.clear()


func set_night(on: bool) -> void:
	_night = on
	visible = on


# Lamps come on through the evening, one window at a time (night.gdshader).
func set_hour(hour: float) -> void:
	visible = hour < 7.0 or hour >= 17.2
	_paint.set_shader_parameter("hour", hour)


# How much of a lamp's light shows. By day it is there and nobody sees it, and it grows as the sky darkens.
static func dusk(hour: float) -> float:
	return smoothstep(17.2, 18.7, hour) + 1.0 - smoothstep(5.4, 6.9, hour)


static func porch(hour: float, group: int) -> bool:
	var late := fposmod(hour + 12.0, 24.0)
	var turn := group if group < 4 else group - 4
	var hours := PORCH if group < 4 else SHOP
	return late >= hours.x + hours.y * turn and late <= hours.z + hours.w * turn


func set_power(block: String, on: bool) -> void:
	_power[block] = on
	if _parts.has(block):
		_parts[block].visible = on
	var glass := _panes.get_node_or_null("Glass " + block) as GeometryInstance3D
	if glass:
		glass.set_instance_shader_parameter(&"supply", float(on))


func set_daylight(amount: float, low: Color, high: Color) -> void:
	glazing.set_shader_parameter("daylight", amount)
	glazing.set_shader_parameter("sky_low", Vector3(low.r, low.g, low.b))
	glazing.set_shader_parameter("sky_high", Vector3(high.r, high.g, high.b))


# How strong the colours of stained glass are now, as glazing.gdshader has it. A mirror asks (behaviours/mirror.gd).
func burn(block: String) -> float:
	return lerpf(.53 if _power.get(block, true) else .53 * .25, 1.0, glazing.get_shader_parameter("daylight"))


# Fixed glass lives next to the light switch, never under it. The back
# walls of unbuilt rooms can light up without painting over the window.
# weathered: it stands between the building's air and the street, so it can mist and frost. Glass that
# does not (a chiller's door, a bus) says no.
func clear(frame: Transform3D, x: float, y: float, w: float, h: float, z: float, weathered := true) -> void:
	_glass.frame = frame
	if not weathered or _site == "":
		_glass.panel(x, y, z, w, h, CLEAR)
		return
	if _slot < 0:
		_slot = _slots.get(_block, 0)
		_slots[_block] = _slot + 1
		if not rows.has(_block):
			rows[_block] = rows.size()
		glazed[_site] = [_block, _slot]
	# Clear glass takes its colour from the sky, not from this. So two bytes of it are free: red for the
	# building's number in its block, green for the block's row.
	_glass.panel(x, y, z, w, h, Color(_slot / 255.0, rows[_block] / 255.0, CLEAR.b, CLEAR.a))
	_glass.window_pane(w, h)


func facet(frame: Transform3D, a: Vector3, b: Vector3, c: Vector3, tint: Color,
		d := Vector3.INF) -> void:
	_glass.frame = frame
	_glass.face(a, b, c, tint, d)


# A number for one lamp, in the spare alpha byte: 0 to 239 for a window, then the shops, then the door lamps.
static func _own(tint: Color, key: int) -> Color:
	return Color(tint, posmod(hash(key), 240) / 255.0)


# Everything a shop leaves on all night has the shop's number.
func _open(tint: Color) -> Color:
	return Color(tint, (240 + posmod(_seed, 10)) / 255.0)


# A window on a real room that knows nothing of it: the blind is down, close behind the pane.
func shut(frame: Transform3D, x: float, y: float, w: float, h: float, z: float) -> void:
	recess(frame, x, y, w, h, z, .04)
	var drop := h * (.78 + .05 * (posmod(hash(_inside.frame.origin), 5)))
	_inside.panel(0, (h - drop) * .5, -.022, w, drop, Color("d8b887"))
	_inside.panel(0, h * .5 - drop, -.018, w, .034, Color("705456"))


# Real, shallow spaces for the buildings that have no walkable floor plan.
# The reveal flares out behind the sill so both eyes can look past the frame. `spread`: how far, at most. Windows that
# stand side by side without a wall between them pass 0, or the back walls of two neighbours lie in one plane and flicker.
func recess(frame: Transform3D, x: float, y: float, w: float, h: float, z: float,
		depth: float, showcase := false, bakery := false, spread := .21, mullion := 0.) -> void:
	clear(frame, x, y, w, h, z)
	var placement := frame.translated_local(Vector3(x, y, z))
	_lining.frame = placement
	_inside.frame = placement
	_batch.frame = placement
	var key := hash(placement.origin) ^ _seed
	var shop := _kind in ["shop", "kwik", "moes"] and y < 2.35
	var home := _kind in ["house", "apartment", "milhouse", "mansion", "flanders"]
	var palette := WARM if home or shop else COOL
	var tint: Color = palette[(key >> 9) & 3]
	var lit := shop or (key % 100 < (76 if home else 34))
	var wall := Color("67506a").lerp(tint, .13 + .08 * (key % 4))
	if showcase:
		wall = Color("f5c688")
	# A row of adjoining offices shares each post. Start the reveal behind
	# the post and stop just short of its centre, even on the night layer.
	var flare := minf(spread, depth * .25)
	var side_flare := flare
	if mullion > 0.:
		w -= .75 * mullion
		side_flare = minf(flare, .25 * mullion)
	var a := Vector3(-.5 * w, -.5 * h, 0)
	var b := Vector3(-a.x, a.y, 0)
	var c := Vector3(-a.x, -a.y, 0)
	var d := Vector3(a.x, -a.y, 0)
	var left := Vector3(-side_flare, 0, -depth)
	var right := Vector3(side_flare, 0, -depth)
	var low := Vector3.DOWN * flare
	var high := Vector3.UP * flare
	_lining.face(a, b, b + right + low, wall.darkened(.51), a + left + low)
	_lining.face(b, c, c + right + high, wall.darkened(.32), b + right + low)
	_lining.face(c, d, d + left + high, wall.lightened(.18), c + right + high)
	_lining.face(d, a, a + left + low, wall.darkened(.22), d + left + high)
	_lining.panel(0, 0, -depth, w + 2 * side_flare, h + 2 * flare, wall)
	if showcase:
		_showcase(w, h, depth, key, bakery)
		return
	if shop and w > 1.1:
		# One light does for two windows side by side.
		var before: Vector3 = spills[-1][0] if spills and spills[-1][1] == _id else Vector3.INF
		var here := placement * Vector3(0, -.2, 1.3)
		if before.distance_to(here) > 3.4:
			spills.append([here, _id, w, 4 + posmod(_seed, 10)])
	if lit:
		_batch.panel(0, 0, -depth + .025, w + 2 * side_flare, h + 2 * flare, _open(tint) if shop else _own(tint, key))
	if w < .54 or h < .6 or depth < .38:
		return
	if home and key & 4:
		_drapes(w, h, key)
	elif not shop and key & 8:
		var drop := h * (.09 + .055 * ((key >> 5) & 3))
		_inside.panel(0, (h - drop) * .5, -.072, w, drop, Color("d8b887"))
		_inside.panel(0, h * .5 - drop, -.082, w, .034, Color("705456"))
	# Merchandise in the front window has its own deck and stock.
	if shop:
		return
	var wood := Color("684958") if home else Color("424060")
	var side := 1.0 if key & 2 else -1.0
	var shelf := Vector3(side * .21 * w, -.28 * h, -.66 * depth)
	_inside.box(shelf - Vector3.UP * (.13 * h), Vector3(w * .49, .26 * h, depth * .33), wood)
	match (key >> 4) % 3:
		0:
			_inside.box(shelf + Vector3.UP * .11, Vector3(.04, .22, .04), wood.darkened(.32))
			var shade := Color("f3ac7e") if home else Color("78acc1")
			_inside.box(shelf + Vector3.UP * .26, Vector3(minf(.32, w * .34), .18, .15), shade)
		1:
			for i in 3:
				var height := .21 + .06 * ((i + key) % 3)
				var p := shelf + Vector3((i - 1) * w * .095, .5 * height, 0)
				_inside.box(p, Vector3(.084 * w, height, depth * .21), BOOKS[(key + i) % 4])
		2:
			_inside.box(shelf + Vector3(0, .145, 0), Vector3(.31 * w, .29, .06), wood.darkened(.5))
			_inside.panel(shelf.x, shelf.y + .15, shelf.z + .038, .265 * w, .24, Color("80a1ab"))


func _showcase(w: float, h: float, depth: float, key: int, bakery: bool) -> void:
	var amount := 1 if key & 1 else -1
	var board := amount * w * .17
	var wood := Color("81433c")
	var rim := Color("fbc977")
	_inside.panel(0, -.37 * h, -depth + .04, w + .35, h * .5, wood)
	_inside.panel(0, -.12 * h, -depth + .053, w + .35, .052, rim)
	_inside.panel(board, .195 * h, -depth + .092, w * .43, h * .42, wood)
	_inside.panel(board, .195 * h, -depth + .105, w * .39, h * .37, Color("2a4243"))
	if bakery:
		var labels := ["BAGELS", "PLAIN   65c", "SESAME   75c"]
		for j in labels.size():
			var at := Vector3(board, (.305 - j * .11) * h, -depth + .117)
			var chalk := rim if j == 0 else Color("ffefc4")
			_inside.lettering(labels[j], at, .34 * w, .092 * h, chalk)
			_batch.lettering(labels[j], at + Vector3.BACK * .01, .34 * w, .092 * h, _open(chalk.darkened(.28)))
	for j in (0 if bakery else 4):
		var y := (.32 - j * .081) * h
		var line := .18 + .012 * ((key + j) % 6)
		_inside.panel(board + amount * .055 * w, y, -depth + .118, w * line, .024, rim)
		_inside.panel(board - amount * .124 * w, y, -depth + .118, w * .055, .024, rim)
	_inside.box(Vector3(-amount * w * .31, .018, -.68 * depth),
			Vector3(.048, h, .065), wood.darkened(.38))
	_inside.box(Vector3(0, h * .431, -.27), Vector3(w * .86, .067, .09), wood)
	_batch.panel(0, h * .415, -.219, w * .83, .028, _open(Color("ffe6b8")))
	_batch.panel(0, -.12 * h, -depth + .071, w, .029, _open(Color("ffb669")))
	_batch.panel(0, -.5 * h + .085, -.182, w * .91, .034, _open(Color("ffdf9b")))


func _drapes(w: float, h: float, key: int) -> void:
	var cloth: Color = CLOTH[(key >> 6) & 3]
	for side: float in [-1.0, 1.0]:
		var p := Vector3(side * w * .5, -h * .5, -.085)
		var q := p + Vector3.UP * (h * .39)
		var r := p + Vector3.UP * h
		var fold := Vector3(-side * w, 0, -.035)
		var hem := p + fold * .18
		var waist := q + fold * .089
		var crown := r + fold * .235
		if side > 0:
			_inside.face(hem, p, q, cloth.darkened(.2), waist)
			_inside.face(waist, q, r, cloth, crown)
		else:
			_inside.face(p, hem, waist, cloth, q)
			_inside.face(q, waist, crown, cloth.lightened(.09), r)


# A tint that brings a number of its own keeps it, so the sides of a door lamp burn with its front.
func highlight(frame: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_batch.frame = frame
	_batch.face(a, b, c, tint if tint.a < 1.0 else _open(tint), d)


func luminous(frame: Transform3D, glyph: String, at: Vector3, w: float, h: float, tint: Color) -> void:
	_batch.frame = frame
	_batch.lettering(glyph, at, w, h, _open(tint))


func entry(frame: Transform3D, x: float, opening: bool) -> void:
	if not _batch:
		return
	_batch.frame = frame
	var half := 1.0 if opening else 0.57
	var group := posmod(hash(frame.origin), 4)
	sconces.append([frame * Vector3(x - half - .32, 2.0, .75), _id, group])
	# The sconce's front face is at .125 + .085. Leave its rim showing.
	_batch.panel(x - half - 0.32, 1.98, 0.212, 0.164, 0.195, Color(Color("fff2b4"), (251 + group) / 255.0))


func signboard(frame: Transform3D, words: String, x: float, y: float, width: float,
		height: float, background: Color, letters: Color, z: float) -> void:
	if not _batch:
		return
	_batch.frame = frame
	# Light signs with dark type from behind. On dark signs only the
	# original lettering lights up, including the pink tavern name.
	if background.get_luminance() > letters.get_luminance():
		_batch.panel(x, y, z + 0.018, width - 0.1, height - 0.1, _open(background))
	else:
		_batch.lettering(words, Vector3(x, y, z + 0.03), width * 0.89, height * 0.69, _open(letters))
