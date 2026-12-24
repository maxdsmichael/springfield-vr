extends Node3D
## Street architecture, drawn once at boot. Collision belongs to the town.

const Fittings = preload("res://town/exteriors/fittings.gd")
const Grammar = preload("res://town/exteriors/grammar.gd")
const LANDMARKS := {
	"row-03": preload("res://town/opening/church.gd"),
	"B3-n2": preload("res://town/opening/candy.gd"),
	"B3-n3": preload("res://town/opening/candy.gd"),
	"C3-s2": preload("res://town/opening/civic.gd"),
	"C3-s3": preload("res://town/opening/civic.gd"),
	"E3-n2": preload("res://town/opening/retirement.gd"),
	"E3-s2": preload("res://town/opening/grocery.gd"),
	"row-15": preload("res://town/opening/televisions.gd"),
	"row-17": preload("res://town/opening/televisions.gd"),
	"row-21": preload("res://town/opening/yardline.gd"),
	"F3-s2": preload("res://town/opening/yardline.gd"),
}
const FRONTS := {
	"plant": preload("res://town/fronts/station.gd"),
	"mansion": preload("res://town/fronts/manor.gd"),
	"school": preload("res://town/fronts/academy.gd"),
	"kwik": preload("res://town/fronts/canopy.gd"),
}
# The roofs of these landmarks end at the wall, short of the gutter: two sweet shops, the retirement home and the grocery.
const FLUSH := ["B3-n2", "B3-n3", "E3-n2", "E3-s2"]
const INK := Color("#301d30")
const CREAM := Color("#ffedca")
const METAL := Color("#647286")
const GOLD := Color("#f4b347")
const WALLS := ["ed9f84", "ffc975", "abd4bc", "df91af", "9ebae2", "dabe97", "c6a5d9", "ffdeb2"]
const ROOFS := ["78494a", "625478", "336b74", "af5440", "735240"]
const PAINT := {
	"flanders": ["d99783", "78517d"], "milhouse": ["e6b4cb", "c85d3d"],
	"moes": ["e2ae99", "723958"], "king-toots": ["c66136", "984437"], "kwik": ["ecaa46", "7a4a36"],
	"plant": ["6092ab", "575076"], "plant-office": ["96b5c8", "475474"],
	"school": ["e8bda9", "846882"], "school-commons": ["e8bda9", "846882"], "mansion": ["f2cf92", "47726d"]
}
const SHOPS := ["BAGELS", "ACE AUTO", "RECORDS", "BOOKS", "SUNNY LAUNDRY", "PIZZA", "FLOWERS"]
# One accent and one goods colour per business, in SHOPS order.
const SHOP_TRIM := ["b3543c", "9c3b32", "6c4e86", "3f7257", "4b8fae", "bc4f33", "bf5f88"]
const SHOP_PANE := ["e8c27a", "8e9aa8", "e5b84e", "d8c9a0", "cfe8ee", "e3b24c", "e7a7c0"]
const TIMBER := Color("#8a6148")
const BRICK := Color("#ad5745")
const PLAIN := ["shop", "office", "apartment", "warehouse"]
# The sides and backs of the buildings one can enter. Nobody goes in here and the rooms behind have no openings, so every
# door is shut and every blind is down. Each part stands `x` to the right of the middle, as seen from outside:
# ["door", x], ["shutter", x, width], ["window", x, y, width, height] or ["vent", x, y, width, height].
const BACKS := {
	"kwik": {Vector3.FORWARD: [["door", -4.45], ["vent", -1.35, 2.46, 1.2, .5], ["shutter", 1.9, 2.7],
			["vent", 5.05, 2.46, 1.2, .5]]},      # the stockroom has its door here, too
	"moes": {Vector3.FORWARD: [["door", -2.5], ["window", .35, 2.15, 1.05, .95], ["window", 2.35, 2.15, 1.05, .95]],
			Vector3.LEFT: [["window", -5.6, 1.73, 1.45, 1.28], ["window", -2.75, 1.73, 1.45, 1.28]]},
	"king-toots": {Vector3.FORWARD: [["window", -2.45, 1.9, 1.45, 1.28], ["window", .55, 1.9, 1.45, 1.28],
			["vent", 3.1, 2.75, .9, .45]],
			Vector3.RIGHT: [["window", -3.1, 1.9, 1.45, 1.28], ["window", -.3, 1.9, 1.45, 1.28], ["door", 3.25]]},
	"mansion": {Vector3.RIGHT: [["window", -3.63, 2.71, 1.38, 3.06], ["window", -.27, 2.71, 1.38, 3.06],
			["window", 6.46, 2.71, 1.38, 3.06]],
			Vector3.LEFT: [["window", -3.38, 2.71, 1.38, 3.06], ["window", .46, 2.71, 1.38, 3.06]]},
	"plant": {Vector3.FORWARD: [["shutter", 8.2, 3.2], ["door", 11.9]]},
	"E3-s2": {Vector3.FORWARD: [["door", -5.29], ["shutter", 0, 3.1], ["shutter", 5.29, 3.1], ["vent", -5.29, 4.75, 1.5, .62],
			["vent", 0, 4.75, 1.5, .62], ["vent", 5.29, 4.75, 1.5, .62]],
			Vector3.LEFT: [["vent", -2.9, 4.75, 1.5, .62], ["vent", 2.9, 4.75, 1.5, .62]],
			Vector3.RIGHT: [["vent", -2.9, 4.75, 1.5, .62], ["vent", 2.9, 4.75, 1.5, .62]]},
}
# What the colours are painted on (docs/materials.md). Walls, roofs and signboards stay plain.
# Every lot picks its own trim, so _joinery() makes the table for that.
const MADE_ROOFTOP := {METAL: "galvanised", TIMBER: "timber/y", INK: "painted_metal", GOLD: "brass", Fittings.PANE: "glass"}
# Gutters are painted: bare zinc breaks up in the sun. The last three are the splash ring at the foot of a downpipe and
# the collar in it.
const MADE_DRAIN := {METAL: "painted_metal", INK: "iron",
		Color("#a49fa8"): "concrete", Color("#c2bdc4"): "concrete", Color("#5d6073"): "iron"}
# Hand-made houses pick their pitch. The rest draw one between the two in the grammar.
const PITCH := {"flanders": 32.0, "milhouse": 30.0}

var paint := StandardMaterial3D.new()
var lights := preload("res://town/lights/windows.gd").new()
var chimneys: Array[Vector3] = []     # the top of each stack
var ridges: Array[Vector3] = []       # the far end of each roof ridge
var _cuts := {}
var _holes: Array[Rect2] = []
var _shell: Fittings      # walls, roofs and shadows, seen from anywhere
var _detail: Fittings     # what one sees from the same street
var _drawn := {}          # finished pieces, by name, sizes and colours
var _wares := preload("res://town/exteriors/wares.gd").new()     # what lies in the shop windows
var _rng := RandomNumberGenerator.new()
var _wall: Color
var _roof: Color
var _line: Color    # painted lines and edges: the roof darkened on a house, INK elsewhere
var _kind: String
var _shop := 0      # which business a plain shop lot is, index into SHOPS
var _style := 0     # which storefront construction that shop uses
var _spout: float = INF   # downspout x in the current facade's frame, INF elsewhere
var _pillar := 0.0        # how high the pilaster behind the downspout is, 0 where it stands before a plain wall
var _lived := false       # real rooms stand behind these walls


func setup(app: Node, lots: Array, windows: Array = []) -> void:
	for window: Dictionary in windows:
		var a: Array = window.box[0]
		var b: Array = window.box[1]
		var low := Vector3(a[0], a[1], a[2])
		if not _cuts.has(window.room):
			_cuts[window.room] = []
		_cuts[window.room].append(AABB(low, Vector3(b[0], b[1], b[2]) - low))
	add_child(lights)
	lights.setup()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 1
	# Standalone mesh checks build a block without a whole town.
	var finish: Material = app.landscape.roofs if app.get("landscape") else paint
	var blocks := {}
	for lot: Dictionary in lots:
		if lot.id == "home":
			continue
		if not blocks.has(lot.block):
			blocks[lot.block] = []
		blocks[lot.block].append(lot)
	for block in blocks:
		_shell = Fittings.new()
		_detail = Fittings.new()
		_detail.edge = .007      # frames, sills and shutters stand free of the wall
		for lot: Dictionary in blocks[block]:
			lights.lot(lot)
			_build(lot)
		if app.get("terrain"):
			_shell.frame = Transform3D.IDENTITY
			_shell.eave = INF
			app.terrain.foundations(_shell, blocks[block])
		_shell.bake(self, "Buildings " + str(block), finish, 0)
		_detail.bake(self, "Trim " + str(block), finish, 128)
		_wares.bake(get_node("Windows"), str(block))
	_shell = null
	_detail = null
	_wares = null
	_drawn.clear()
	_cuts.clear()
	lights.finish(paint)


func _build(lot: Dictionary) -> void:
	_kind = lot.kind
	_rng.seed = hash(lot.id)
	_wall = Color(WALLS[_rng.randi() % WALLS.size()])
	_roof = Color(ROOFS[_rng.randi() % ROOFS.size()])
	if PAINT.has(_kind):
		_wall = Color(PAINT[_kind][0])
		_roof = Color(PAINT[_kind][1])
	_line = Grammar.trim(_roof) if _kind in Grammar.HOMES else INK
	_shop = _rng.randi() % SHOPS.size()
	_style = _rng.randi() % 3
	_pillar = 0.0
	_lived = lot.special or BACKS.has(lot.id)
	var rect: Rect2 = lot.rect
	var center := Vector3(rect.get_center().x, lot.floor, rect.get_center().y)
	var h: float = lot.height
	if _kind == "flanders":
		h = 5.4
	elif _kind == "moes":
		h = 4.18
	elif _kind == "king-toots":
		h = 4.48
	_shell.eave = lot.floor + h - .12
	_detail.eave = _shell.eave
	var w := rect.size.x
	var d := rect.size.y
	var house := _kind in Grammar.HOMES
	var front := Vector3.BACK if lot.front == "south" else Vector3.FORWARD
	if LANDMARKS.has(lot.id):
		_shell.frame = Transform3D(Basis(Vector3.UP.cross(front), Vector3.UP, front), center + front*d*.5)
		_detail.frame = _shell.frame
		LANDMARKS[lot.id].new().build(_shell, _detail, lights, lot)
		if BACKS.has(lot.id):
			_plain_walls(lot.id, center, w, h, d)
		_shell.frame = Transform3D(Basis.IDENTITY, center)
		_detail.frame = _shell.frame
		_drain(lot.outlet - center, h, lot.id in FLUSH)
		return
	var rel: Vector3 = lot.outlet - center
	for normal: Vector3 in [front, -front, Vector3.LEFT, Vector3.RIGHT]:
		var horizontal := normal.x == 0
		var span := w if horizontal else d
		var inset: float = Grammar.FACE if lot.special else 0.0
		var origin := center + normal * ((d if horizontal else w) * 0.5 + inset)
		# Keep new trim clear of the downspout, which stands on one long face.
		_spout = rel.x * normal.z if normal.z != 0.0 and signf(rel.z) == normal.z else INF
		_shell.frame = Transform3D(Basis(Vector3.UP.cross(normal), Vector3.UP, normal), origin)
		_detail.frame = _shell.frame
		var is_front := normal == front
		var opening: bool = is_front and lot.special and _kind != "plant-office"
		if _kind in ["school", "school-commons", "plant"] and normal == Vector3.FORWARD:
			opening = true
		var door := -8.0 if _kind == "plant" and not is_front else 0.0
		# One doorway through two walls joins the school to its commons.
		if _kind == "school" and normal == Vector3.RIGHT:
			opening = true
			door = 5.75
		elif _kind == "school-commons" and normal == Vector3.LEFT:
			opening = true
			door = .15
		if _kind in ["moes", "king-toots"] and is_front:
			door = lot.entry.x - center.x
		if lot.special:
			_liner(lot.id, span + .086, lot.height, opening, door)
		if _kind == "plant-office" and normal == Vector3.BACK:
			continue
		if is_front and FRONTS.has(_kind):
			FRONTS[_kind].new().build(_shell, _detail, lights, span + inset * 2, h)
			continue
		if is_front and _kind in ["flanders", "milhouse"]:
			preload("res://town/fronts/neighbors.gd").new().build(_shell, _detail, lights,
					span + inset*2, h, _kind == "flanders", self)
			continue
		if is_front and _kind in ["moes", "king-toots"]:
			var shopfront := preload("res://town/fronts/tavern.gd") if _kind == "moes" else preload("res://town/fronts/king_toots.gd")
			shopfront.new().build(_shell, _detail, lights, span + .12, h, _window_cuts(lot.id), door)
			continue
		_made(_joinery())
		_holes.clear()
		if lot.special:
			_room_side(lot.id, span + inset * 2, h, opening, door)
			continue
		_facade(span, h, opening, is_front, door, house)
		if is_front and _kind != "plant-office":
			_shell.frame.origin.x += door
			_detail.frame = _shell.frame
			if house:
				_made({_line: "painted_wood"})    # the porch roof has the colour of the shutters and stays plain
				# Drawn from the name, so the choices that follow stay as they were.
				_porch(hash("porch/" + str(lot.id)) % 3, h)
			elif _kind == "shop":
				_storefront(span, h)
	_shell.frame = Transform3D(Basis.IDENTITY, center)
	_detail.frame = _shell.frame
	if house or _kind == "mansion":
		_made({_line: "painted_wood"} if house else {})
		_pitched(w, h, d, Grammar.FACE if lot.special and house else 0.0)
	else:
		_made(MADE_ROOFTOP)
		_flat(w, h, d)
	_drain(lot.outlet - center, h)
	if _kind == "school":
		preload("res://town/opening/music.gd").new().build(_shell, _detail, self, paint)
	if _kind == "plant":
		for x in [-11.0, 20.0]:
			_tower(Vector3(x, 0, -36))


# Every lot of a block draws into the same two batches, so _drain() takes the table off again at the end of each.
func _made(table: Dictionary) -> void:
	_shell.made = table
	_detail.made = table


# Doors, windows and shutters. They are steel at the works, in a warehouse and at the Kwik-E-Mart. The first is a
# door leaf, where the grain runs up.
func _joinery() -> Dictionary:
	var frame := "painted_metal" if _kind in ["warehouse", "plant", "plant-office", "kwik"] else "painted_wood"
	return {_roof.lightened(.19): frame + "/y", _roof: frame, _line: frame, CREAM: frame,
			TIMBER: "timber", METAL: "painted_metal", GOLD: "brass"}


# Draws a piece the first time somebody wants it (fittings.gd). Every other one in town is a stamped copy.
# None of them wears the mark of a roof: that would draw courses of tiles on it.
func _put(target: Fittings, at: Vector3, piece: StringName, sizes := []) -> void:
	var key := [piece, sizes, target.made]
	if not _drawn.has(key):
		var made := Fittings.new()
		made.edge = .006
		made.made = target.made
		made.callv(piece, sizes)
		_drawn[key] = made
	(_drawn[key] as Fittings).stamp(target, Transform3D(Basis.IDENTITY, at))


# Once an interior sleeps, its street-facing shell is still there, but
# the back of a single-sided facade is invisible. Keep a return face
# within the wall thickness so the next street can't show through it.
func _liner(id: String, span: float, h: float, opening: bool, door: float) -> void:
	var base := _shell.frame
	_shell.frame = base.rotated_local(Vector3.UP, PI)
	var cuts := _window_cuts(id)
	if opening or (id == "plant-office" and base.basis.z == Vector3.BACK):
		var half := 4.36 if id == "kwik" else 1.0
		if id in ["moes", "king-toots"]:
			half = .75 if id == "moes" else .9
		cuts.append(Rect2(-door - half, 0, 2 * half, 2.3))
	_shell.pierced(0, h * .5, .022, span, h, _wall.darkened(.46), cuts)
	_shell.frame = base


func _window_cuts(id: String) -> Array[Rect2]:
	var local := _shell.frame.affine_inverse()
	var cuts: Array[Rect2] = []
	for box: AABB in _cuts.get(id, []):
		var r := local * box
		if absf(r.get_center().z) < .1 and r.size.z <= .14:
			cuts.append(Rect2(r.position.x, r.position.y, r.size.x, r.size.y))
	return cuts


# Match the room's cuts directly in wall space. The PC manifest has
# already applied the offsets of the pool room and the executive annex.
func _room_side(id: String, span: float, h: float, opening: bool, door: float) -> void:
	var local := _shell.frame.affine_inverse()
	for box: AABB in _cuts.get(id, []):
		var r := local * box
		if absf(r.get_center().z) > .1 or r.size.z > .14:
			continue
		var center := r.get_center()
		var hole := Rect2(r.position.x, r.position.y, r.size.x, r.size.y)
		_holes.append(hole)
		if id == "moes":
			preload("res://town/fronts/tavern.gd").new().side_light(_shell, _detail, lights, hole)
			continue
		lights.clear(_shell.frame, center.x, center.y, r.size.x, r.size.y, center.z)
		_surround(hole, true)
	var side := _shell.frame.basis.z
	if opening and _kind in ["school", "school-commons"] and side.x == 0:
		_entry(door, true, span)
	if id == "school-commons":
		match side:
			Vector3.BACK:
				_canopy(1.6, _roof)
				_sign("COMMONS", 0, 2.78, 2.1, .46, _roof, CREAM, 1.0)
			Vector3.FORWARD:
				_canopy(1.6, _roof)
			Vector3.RIGHT:
				_entry(-3.8, false, span)   # the kitchen's delivery door, always shut
				_wares.boats(_detail)
			Vector3.LEFT:
				_holes.append(Rect2(-1.6, -.1, 7.6, h + .2))   # the school stands against this part
	if id == "flanders":
		# The bedroom storey sits above the playable ground floor.
		for i in 3:
			_window((i - 1) * span * .292, 4.15, 1.36, 1.29, true)
	if id == "plant-office" and _shell.frame.basis.z == Vector3.FORWARD and _holes.is_empty():
		_sign("EXECUTIVE OFFICE", 0, 3, 5, 0.78, _roof, CREAM)
	var parts: Array = BACKS.get(id, {}).get(side, [])
	_fill(parts, span)
	if parts and _kind != "plant" and _kind != "mansion":     # these two have roofs and storeys of their own
		_cornice(span, h, .45, 1)
	_skin(span, h, opening, door)


# The grocery draws its own walls (opening/grocery.gd). Its sides and its back get what a warehouse in town has: a dark foot,
# a line between the storeys, and pillars above it.
func _plain_walls(id: String, center: Vector3, w: float, h: float, d: float) -> void:
	const Grocery := preload("res://town/opening/grocery.gd")
	_kind = "warehouse"
	_wall = Grocery.PEACH
	_roof = Grocery.TEAL.darkened(.25)
	_made(_joinery())
	_spout = INF
	var top := h - .46     # the foot of its teal band
	for normal: Vector3 in BACKS[id]:
		var span := w if normal.x == 0 else d
		_shell.frame = Transform3D(Basis(Vector3.UP.cross(normal), Vector3.UP, normal), center + normal * (d if normal.x == 0 else w) * .5)
		_detail.frame = _shell.frame
		_holes.clear()
		_fill(BACKS[id][normal], span)
		var bays := 3 if normal.x == 0 else 2
		for b in range(1, bays):
			_shell.box(Vector3(span * (float(b) / bays - .5), (3.415 + top) / 2, .016), Vector3(.3, top - 3.415, .05), _wall.darkened(.12))
		_shell.panel(0, 3.35, .026, span, .13, _roof)
		_bands(span, top)


func _fill(parts: Array, span: float) -> void:
	for part: Array in parts:
		var x: float = part[1]
		match part[0]:
			"door":
				_entry(x, false, span)
			"shutter":
				_shutter(x, part[2])
			"window":
				_window(x, part[2], part[3], part[4], false, false, true)
			"vent":
				var size := Vector2(part[3], part[4])
				_shell.box(Vector3(x, part[2], .015), Vector3(size.x + .09, size.y + .09, .03), METAL.darkened(.2))
				_put(_detail, Vector3(x, part[2], 0), &"_louvres", [Rect2(-size / 2, size), .032, roundi(size.y / .09), METAL])


func _skin(span: float, h: float, opening: bool, door: float) -> void:
	if opening:
		_holes.append(Rect2(door - 1, 0, 2, 2.3))
	_shell.pierced(0, h * .5, 0, span, h, _wall, _holes)
	_bands(span, h)


# The dark foot of a wall, the shade under its roof and the boards at its corners.
func _bands(span: float, h: float) -> void:
	_shell.pierced(0, .17, .012, span, .34, _wall.darkened(.32), _holes)
	_detail.pierced(0, .35, .017, span, .03, _line, _holes)
	if _kind not in Grammar.HOMES:
		# A house has real eaves to shade the top of its wall.
		_shell.pierced(0, h - .12, .018, span, .24, _wall.darkened(.24), _holes)
	for side in [-1, 1]:
		_detail.pierced(side * (span / 2 - .09), h / 2, .024, .18, h, _wall.darkened(.16), _holes)


func _facade(span: float, h: float, opening: bool, street: bool, door: float, house: bool) -> void:
	var floors := maxi(1, roundi(h / 3.15))
	var shop := _kind in ["shop", "kwik", "moes"]
	var bay := 3.45 if house or shop else 2.65
	var count := maxi(2, floori((span - 1.0) / bay))
	var pitch := (span - 1.0) / count
	if _kind in ["office", "warehouse"] and floors > 1:
		# Pilaster strips between the upper window columns.
		for b in range(1, count):
			var px := pitch * (b - count * 0.5)
			if absf(px - _spout) < 0.35:
				continue
			var foot := h / floors
			_shell.box(Vector3(px, (h - 0.3 + foot) / 2, 0.016),
					Vector3(0.3, h - 0.3 - foot, 0.05), _wall.darkened(0.12))
	for level in floors:
		if level > 0:
			_shell.panel(0, level * h / floors, 0.026, span, 0.13, _roof)
		if level == 0 and (street or opening):
			# Divide each side independently so even a narrow house gets front windows.
			for side in [-1, 1]:
				var run: float = span / 2 - side * door - 1.95
				if run < 0.94 or (_kind == "plant" and not street and side < 0):
					continue
				var bays := maxi(1, roundi(run / bay))
				var size := run / bays
				for j in bays:
					var x: float = door + side * (1.37 + (j + 0.5) * size)
					if _kind == "plant" and not street and absf(x - door) < 7.25:
						continue
					if _kind == "warehouse":
						_shutter(x, size * 0.89)
					else:
						var width := minf(2.85 if shop else 1.45, size - (0.72 if house else 0.22))
						_window(x, 1.48, width, 1.73 if shop else 1.28, house, true)
			continue
		for i in count:
			var x := pitch * (i - (count - 1) * 0.5)
			var width := minf(2.85 if shop else 1.45, pitch * (0.84 if shop else 0.61))
			if _kind == "plant" and opening and not street and absf(x - door) < width / 2 + 6.1:
				continue
			if street and level > 0 and absf(x) < 3.6 and _kind in ["mansion", "plant"]:
				continue
			if _kind == "warehouse" and level == 0:
				if not street and i % 2 == 0:
					_shutter(x, pitch * 0.91)
				continue
			var y := level * h / floors + 1.48
			var tall := 1.73 if shop else 1.28
			if shop and y + tall / 2 > h - .24:
				# A low upper floor: its windows stand on the moulding of the shop front and end under the cornice.
				var foot := 3.87 if street else y - tall / 2
				tall = h - .24 - foot
				y = foot + tall / 2
			_window(x, y, width, tall, house)
	if _kind in PLAIN:
		_cornice(span, h, .75 if street and _kind == "shop" and h < 4.5 else .45)     # clear of the pilasters
	if street or (opening and _kind != "plant"):
		_entry(door, opening, span)
	_skin(span, h, opening, door)


# A recessed light, not a blue plate. The original goods were drawn on
# the street side of the window. Put the entire display behind the glass.
func _window(x: float, y: float, w: float, h: float, house: bool, display := false, shut := false) -> void:
	var hole := Rect2(x - w / 2 + .11, y - h / 2 + .11, w - .22, h - .22)
	# The painted room widens behind its pane. The wall stays clear of it, under the frame.
	_holes.append(hole.grow(.03))
	var shop := display and _kind == "shop" and w > 1.1
	var depth := 1.26 if shop else minf(1.06, w * .68)
	if shut:
		lights.shut(_shell.frame, x, y, hole.size.x, hole.size.y, .027)
	else:
		lights.recess(_shell.frame, x, y, hole.size.x, hole.size.y, .027, depth, shop, _shop == 0)
	_surround(hole, false)
	if house:
		for side: float in [-1.0, 1.0]:
			_put(_detail, Vector3(x + side * (w / 2 + .137), y, 0), &"blind", [h, _roof])
	if shop:
		_wares.lay(_shop, _detail.frame.translated_local(Vector3.FORWARD * .45), x, y, w, h,
				Color(SHOP_TRIM[_shop]), Color(SHOP_PANE[_shop]), _rng, lights)
	elif (_kind == "apartment" or (_kind == "shop" and y > 2.6)) and _shell.frame.origin.y + y + h / 2 + .35 < _shell.eave:
		# A lintel, where the cornice leaves room for one.
		_shell.edge = .007
		_shell.box(Vector3(x, y + h / 2 + .065, .025), Vector3(w + .26, .15, .09),
				_wall.darkened(.28))
		_shell.edge = 0.0


# Far off, only the flat strips in the shell are left of a window frame.
func _surround(hole: Rect2, real_room: bool) -> void:
	var x := hole.get_center().x
	var y := hole.get_center().y
	var w := hole.size.x
	var h := hole.size.y
	var slim := real_room or _lived or _kind in Grammar.HOMES
	var rim := Grammar.trim(_roof) if slim else INK
	var ledge := METAL.lightened(.3) if _kind in ["plant", "plant-office"] else CREAM
	# The two neighbours have dark sashes in front, as number 742 does, so their other sides match.
	var sash := rim if _kind in PITCH else ledge
	var border: float = Grammar.RING if slim else .11
	for side: float in [-1.0, 1.0]:
		_shell.panel(x + side * (w + border) / 2, y, .022, border, h, rim)
		_shell.panel(x, y + side * (h + border) / 2, .022, w + 2 * border, border, rim)
		_shell.panel(x + side * (w + .061) / 2, y, .025, .061, h, sash)
		_shell.panel(x, y + side * (h + .061) / 2, .025, w + .122, .061, sash)
	_put(_detail, Vector3(x, y, 0), &"window", [hole.size, border, rim, sash, ledge, y < 2.4, real_room])


func _entry(x: float, opening: bool, span := 0.0) -> void:
	lights.entry(_shell.frame, x, opening)
	if _kind == "house":
		_front_door(x)
		return
	var half := 1.0 if opening else 0.57
	var shop := _kind == "shop" and not opening
	var sheltered := shop and _style < 2      # under the awning or the canopy of _storefront()
	_doorcase(x, half, .14, 2.3, .16, not shop, _roof, sheltered)     # a shop has a pane right above the head
	if not opening:
		_door(x, half, 2.3, Rect2(-.33, 1.4, .66, .58), [Rect2(-.36, .235, .72, .80)], INK, sheltered)
	_lamp(x - half - .32, INK)
	if not shop:
		return
	var transom := Rect2(x - .60, 2.45, 1.20, .40)     # two centimetres clear of the room, as in _window()
	_holes.append(transom)
	_shell.pierced(x, 2.65, .02, 1.3, .5, CREAM, [transom])
	_put(_detail, Vector3(x, 2.65, 0), &"transom")
	lights.recess(_shell.frame, x, 2.65, 1.16, .36, .028, .79)
	if _style == 2 and span > 2 * (absf(x) + half + 1.4):
		_blade(x + half + 0.78)


# The same door as the houses you can enter, painted shut.
func _front_door(x: float) -> void:
	var half: float = Grammar.DOOR_HALF
	var tall: float = Grammar.DOOR_TALL
	_doorcase(x, half, Grammar.CASING, tall, .1, true, _line, true)
	# The map of the roofs has the porch in it, so nothing falls on the leaf itself.
	_door(x, half, tall, Rect2(-.33, 1.29, .66, .58),
			[Rect2(-.365, .20, .315, .77), Rect2(.05, .20, .315, .77)], _line, false)
	_lamp(x - .89, _line)     # where the night light expects it


func _doorcase(x: float, half: float, wide: float, tall: float, head: float, cap: bool, tint: Color, sheltered: bool) -> void:
	_shell.edge = .007
	_shell.box(Vector3(x, tall + head / 2, .067), Vector3(2 * (half + wide) + .06, head, .15), tint)
	_shell.edge = 0.0
	_put(_detail, Vector3(x, 0, 0), &"case", [half, wide, tall, head, cap, tint, sheltered])


# A shut door. The pane and the sunk panels are measured from its middle and the step, and are holes in its flat leaf.
func _door(x: float, half: float, tall: float, pane: Rect2, fields: Array, gap: Color, sheltered: bool) -> void:
	var leaf := _roof.lightened(.19)
	var cuts := []
	for r: Rect2 in [pane.grow(.02)] + fields:
		cuts.append(Rect2(r.position + Vector2(x, 0), r.size))
	_holes.append(cuts[0])
	_shell.pierced(x, tall / 2, .045, half * 2, tall, gap, [cuts[0]])
	_shell.pierced(x, tall / 2 - .01, .054, half * 2 - .062, tall - .042, leaf, cuts)
	# A painted room would stand in the real one.
	lights.recess(_shell.frame, x, pane.get_center().y, pane.size.x, pane.size.y, .063, .04 if _lived else .76)
	_put(_detail, Vector3(x, 0, 0), &"door", [half, tall, pane, fields, leaf, _roof, sheltered])


func _lamp(x: float, iron: Color) -> void:
	var others := _detail.made
	_detail.made = {iron: "iron", CREAM: "glass"}
	var at := Vector3(x, 1.98, .114)
	_put(_detail, at, &"lamp", [iron])
	_detail.made = others
	# windows.gd lights the front. The two sides burn with it.
	var lit := Color(Color("fff2b4"), (251 + posmod(hash(_shell.frame.origin), 4)) / 255.0)
	for side: float in [-1.0, 1.0]:
		var low := at + Vector3(side * .085, -.0975, side * .083)
		var run := Vector3(0, 0, -side * .166)
		var up := Vector3.UP * .195
		lights.highlight(_shell.frame, low, low + run, low + run + up, low + up, lit)


# A wordless hung sign, read along the street.
func _blade(x: float) -> void:
	var trim := Color(SHOP_TRIM[_shop])
	var pane := Color(SHOP_PANE[_shop])
	var others := _detail.made
	_detail.made = {METAL: "iron", trim: "painted_wood", pane: "painted_wood", CREAM: "painted_wood"}
	_put(_detail, Vector3(x, 0, 0), &"blade", [_shop, trim, pane])
	_detail.made = others


func _shutter(x: float, w: float) -> void:
	_shell.panel(x, 1.25, 0.034, w, 2.5, INK)
	_shell.panel(x, 1.2, 0.05, w - 0.13, 2.4, METAL)
	_put(_detail, Vector3(x, 0, 0), &"roller", [w])


func _sign(words: String, x: float, y: float, width: float, height: float,
		background: Color, letters: Color, z := 0.32) -> void:
	lights.signboard(_shell.frame, words, x, y, width, height, background, letters, z)
	var depth := z + 0.01 if z < 1.0 else 0.08
	var others := _shell.made
	_shell.made = {}    # the board is there to be read
	_shell.edge = .008
	_shell.box(Vector3(x, y, z - 0.5 * depth), Vector3(width, height, depth), INK)
	_shell.edge = 0.0
	_shell.panel(x, y, z + 0.012, width - 0.08, height - 0.08, background)
	_shell.made = others
	_detail.made = {INK: "painted_wood", letters: "painted_wood"}
	_detail.casing(Rect2(x - width / 2 + .045, y - height / 2 + .045, width - .09, height - .09), [INK,
			Vector2(.048, z - .006), Vector2(.048, z + .023), Vector2(.040, z + .031), Vector2(.010, z + .031),
			Vector2(.002, z + .024), Vector2(-.003, z + .011)])
	_put(_detail, Vector3(x, y, z + 0.027), &"letters", [words, width * 0.89, height * 0.69, letters])
	_detail.made = others


# Every porch has the same beam and two posts. Only the roof on them changes from house to house.
func _porch(style: int, h: float) -> void:
	var base := _shell.frame
	var under: float = Grammar.PORCH_UNDER
	var reach: float = Grammar.PORCH_SHORT
	var half: float = Grammar.PORCH_WIDE / 2
	var eave: float = Grammar.PORCH_EAVE
	var xs: Array = Grammar.porch_posts(_kind)
	var line: float = reach - Grammar.POST / 2
	_put(_detail, Vector3(0, 0, line), &"porch", [xs, _line])
	# Plain and slim enough to hide behind the planed edges, for the shadow and for whoever is far off.
	for x: float in xs:
		_shell.box(Vector3(x, under / 2, line), Vector3(.09, under - .02, .09), _line)
	_shell.box(Vector3((xs[0] + xs[-1]) / 2, under - Grammar.BEAM / 2, line),
			Vector3(xs[-1] - xs[0] + 2 * Grammar.PORCH_END - .02, Grammar.BEAM - .02, .10), _line)
	# The ceiling is boarded, with a moulding along the wall.
	for i in range(-3, 4):
		Grammar.plate(_detail, Vector3.DOWN, _roof.darkened(.5), Vector3(i * .3 - .005, under - .002, .02),
				Vector3(i * .3 + .005, under - .002, .02), Vector3(i * .3 + .005, under - .002, line - .06),
				Vector3(i * .3 - .005, under - .002, line - .06))
	_detail.moulding(Vector3(.02 - half - eave, under, .02), 2 * (half + eave) - .04, Fittings.COVE, _line, 1)
	# Two floors: stay below the bedroom sill. One floor: a gable runs on into the main roof and a hip
	# stops at the gutter, but a plain slope has to tuck under it and gives way to a gable where there
	# is no room.
	var floors := maxi(1, roundi(h / 3.15))
	var room := h / floors + (.68 if floors > 1 else -.01) - under - Grammar.FASCIA
	var slope := tan(deg_to_rad(Grammar.PITCH_PORCH))
	if floors > 1:
		slope = minf(slope, room / (half + eave))
	elif style == 2:
		slope = Grammar.low_hip(2 * (half + eave), h)
	elif style == 1 and room < .6:
		style = 0
	_shell.frame = base.translated_local(Vector3.UP * under)
	_detail.frame = _shell.frame
	match style:
		0:
			# The gable stands a centimetre proud of the beam below it.
			Grammar.gable(_shell, _detail, Rect2(-half, 0, 2 * half, reach + .01),
					Vector4(eave, eave, 0, eave), slope, _roof, _wall)
		1:
			Grammar.lean(_shell, _detail, -half - eave, half + eave, reach + eave,
					minf(slope, room / (reach + eave)), _roof, _wall)
		2:
			Grammar.hip(_shell, _detail, -half - eave, half + eave, reach + eave, slope, _roof)
	_shell.frame = base
	_detail.frame = base


# One of three storefront builds, with the lot's own trade on the sign
# and in the window. The fascia carries the sign; pilasters carry the fascia.
func _storefront(span: float, h: float) -> void:
	var trim := Color(SHOP_TRIM[_shop])
	var dark := trim.darkened(0.25)
	var made := _joinery()
	made[trim] = "painted_wood"
	_made(made)
	_sign(SHOPS[_shop], 0, 3.36, minf(6, span - 1.9), 0.84, _roof, CREAM)
	# On one floor the cornice closes the fascia. Under another floor it has a moulding of its own.
	var top := 3.82 if h > 4.5 else h - .3
	_shell.box(Vector3(0, (2.84 + top) / 2, 0.03), Vector3(span - 1.0, top - 2.84, 0.06), _wall.darkened(0.14))
	if h > 4.5:
		_shell.moulding(Vector3(.615 - span / 2, top, 0), span - 1.23, Fittings.CROWN, _wall.darkened(0.14), 1)
	for side: float in [-1.0, 1.0]:
		_put(_shell, Vector3(side * (span / 2 - 0.42), 0, .03), &"pilaster", [minf(3.94, h - .32), dark])
	if absf(absf(_spout) - span / 2 + .42) < .15:
		_pillar = minf(3.94, h - .32)
	var ha := span / 2 - 0.75
	if _style == 0:
		_awning(ha, trim)
	elif _style == 1:
		_canopy(ha, trim)
	else:
		# No awning: a moulded ledge closes the fascia, and the sign stands on it.
		_shell.moulding(Vector3(-ha - .17, 2.94, 0), ha * 2 + 0.34, Fittings.CROWN, dark)
		for i: int in [-2, -1, 1, 2]:     # the middle belongs to the transom light
			if absf(i * ha * 0.45 - _spout) < 0.3:
				continue
			_put(_detail, Vector3(i * ha * 0.45, 2.845, 0), &"corbel", [Vector3(.12, .15, .095), trim])


# A striped fabric awning with closed ends and folding arms, under the box it rolls up in.
func _awning(ha: float, trim: Color) -> void:
	_shell.moulding(Vector3(-ha - .12, 2.84, 0), ha * 2 + .24, [Vector2(0, .122), Vector2(.074, .120),
			Vector2(.094, .110), Vector2(.104, .092), Vector2(.104, .040), Vector2(.096, .022), Vector2(.080, .014),
			Vector2(0, .014)], trim.darkened(0.35))
	_made({CREAM: "linen", trim: "linen", INK: "iron"})
	var stripes := maxi(4, ceili(ha * 4))
	var dx := ha * 2 / stripes
	for i in stripes:
		_put(_shell, Vector3((i + .5) * dx - ha, 0, 0), &"stripe", [dx, CREAM if i % 2 == 0 else trim])
	for side: float in [-1.0, 1.0]:
		# Its top edge lies in the cloth, so no daylight comes in between them.
		_shell.moulding(Vector3(side * (ha + .003) - .003, 0, 0), .006, [Vector2(0, 2.873), Vector2(.866, 2.556),
				Vector2(.880, 2.547), Vector2(.884, 2.536), Vector2(.884, 2.43), Vector2(0, 2.43)], trim.darkened(0.45), 1)
	_detail.rod(Vector3(-ha, 2.536, .862), Vector3(ha, 2.536, .862), .015, INK, 12)
	var arms := maxi(2, ceili(ha / 1.3))
	for i in arms:
		var ax := lerpf(-ha + 0.15, ha - 0.15, i / float(arms - 1))
		if absf(ax - _spout) < 0.3 or absf(ax) < 0.95:
			continue
		_put(_detail, Vector3(ax, 0, 0), &"arm")


# A rigid slab canopy on tie rods, above the transom light.
func _canopy(ha: float, trim: Color) -> void:
	_shell.edge = .007
	_shell.box(Vector3(0, 2.92, 0.43), Vector3(ha * 2 - .06, 0.08, 0.90), TIMBER)
	for side: float in [-1.0, 1.0]:
		_shell.box(Vector3(side * (ha - .03), 2.78, .43), Vector3(.06, .345, .88), trim)
	_shell.edge = 0.0
	# The board in front, with a lip above and a drip rail below.
	_shell.moulding(Vector3(-ha, 2.6, .86), ha * 2, [Vector2(0, .36), Vector2(.066, .36), Vector2(.074, .352),
			Vector2(.074, .330), Vector2(.060, .316), Vector2(.060, 0), Vector2(0, 0)], trim)
	_detail.moulding(Vector3(-ha - .006, 2.6, .86), ha * 2 + .012, [Vector2(-.006, .064), Vector2(.062, .064),
			Vector2(.074, .054), Vector2(.074, .004), Vector2(.066, -.006), Vector2(-.006, -.006)], trim.darkened(0.4))
	var beams := maxi(2, ceili(ha / .8))
	for i in beams + 1:
		var bx := lerpf(-ha + .3, ha - .3, i / float(beams))
		_detail.box(Vector3(bx, 2.855, .43), Vector3(.07, .06, .85), TIMBER.darkened(.18))
	var rods := maxi(2, ceili(ha / 1.5))
	for i in rods:
		var hx := lerpf(-ha + 0.2, ha - 0.2, i / float(rods - 1))
		# Stay clear of the downspout and of the sign hung on the fascia.
		if absf(hx - _spout) < 0.3 or absf(hx) < minf(6, ha * 2 - 0.4) / 2 + 0.25:
			continue
		_put(_detail, Vector3(hx, 0, 0), &"tie")


# A projecting cap on close brackets crowns every plain street building. The last bracket stays `clear` of the corner.
# `ends` as in moulding(): where the wall round the corner has no cap to meet, a block closes this one.
func _cornice(span: float, h: float, clear: float, ends := 0) -> void:
	var cap := _wall.darkened(0.38)
	_shell.moulding(Vector3(-span / 2, h - .22, 0), span, Fittings.CROWN, cap, ends)
	if ends:
		for side: float in [-1.0, 1.0]:
			_shell.box(Vector3(side * span / 2, h - .271, 0), Vector3(.27, .13, .27), cap)
	_detail.pierced(0, h - 0.345, 0.02, span - 0.1, 0.035, INK, _holes)
	if _kind in ["warehouse", "kwik"]:
		return
	var step := 0.62 if _kind == "office" else (1.6 if _kind == "apartment" else 1.15)
	var size := Vector3(0.09, 0.12, 0.1) if _kind == "office" else Vector3(0.16, 0.2, 0.11)
	var n := maxi(2, floori((span - 1.0) / step))
	for i in n + 1:
		var bx := (i - n * 0.5) * step
		if absf(bx - _spout) < 0.4 or absf(bx) > span / 2 - clear:
			continue
		# The windows of a low upper floor reach up between the brackets.
		var place := Rect2(bx - .18, h - .315 - size.y, .36, size.y)
		if _holes.any(func(hole: Rect2) -> bool: return hole.intersects(place)):
			continue
		_put(_detail, Vector3(bx, h - .315, 0), &"corbel", [size, cap])


func _pitched(w: float, h: float, d: float, inset: float) -> void:
	var home := _kind in Grammar.HOMES
	var depth: float = d / 2 + (Grammar.EAVE if home else .24)
	var rise := 3.6
	if home:
		var pitch: float = PITCH.get(_kind, _rng.randf_range(Grammar.PITCH_LOW, Grammar.PITCH_HIGH))
		rise = minf(depth * tan(deg_to_rad(pitch)), Grammar.RISE_MOST)
	var hip := _kind == "mansion" or (_kind == "house" and _rng.randf() < 0.3)
	var ridge := w / 2
	var top := h + rise + .11
	if hip:
		ridge = _hipped(w / 2 + (Grammar.EAVE if home else .27), depth, h, rise)
	else:
		top = _gabled(w, h, d, rise / depth, inset)
	var chimney := Vector3(ridge * 0.62, top + .78, -0.52)
	_put(_shell, chimney, &"chimney", [BRICK.darkened(.3) if home else INK])
	chimneys.append(_shell.frame * (chimney + Vector3.UP * .2))
	if home:
		ridges.append(_shell.frame * Vector3(-ridge * .8, top + (.08 if hip else 0.0), 0))


# The ridge runs along the street, as it does on number 742, with a vent high in each gable.
func _gabled(w: float, h: float, d: float, slope: float, inset: float) -> float:
	var base := _shell.frame
	var walls := Rect2(-d / 2 - inset, -w / 2 - inset, d + 2 * inset, w + 2 * inset)
	var eave: float = Grammar.EAVE - inset
	var verge: float = Grammar.VERGE - inset
	_shell.frame = base * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, h + .006, 0))
	_detail.frame = _shell.frame
	var peak := Grammar.gable(_shell, _detail, walls, Vector4(eave, eave, verge, verge), slope,
			_roof, _wall)
	for side: float in [-1.0, 1.0]:
		_shell.frame = base * Transform3D(Basis(Vector3.UP, side * PI / 2),
				Vector3(side * (w / 2 + inset), h + peak * .52, 0))
		_detail.frame = _shell.frame
		Grammar.vent(_shell, _detail, Vector3.ZERO, _roof)
		_put(_detail, Vector3.ZERO, &"vent", [Grammar.trim(_roof)])
	_shell.frame = base
	_detail.frame = base
	return h + .006 + peak


func _hipped(half: float, depth: float, h: float, rise: float) -> float:
	var home := _kind in Grammar.HOMES
	var ridge := half - minf(half * 0.68, depth * 0.9)
	var base := _shell.frame
	_shell.box(Vector3(0, h + 0.066, 0), Vector3(half * 2, 0.12, depth * 2),
			_line if home else _roof.darkened(0.25))
	for side in [1, -1]:
		_shell.frame = base * Transform3D(Basis(Vector3.UP, PI if side < 0 else 0.0),
				Vector3(0, h + 0.11, 0))
		_detail.frame = _shell.frame
		var a := Vector3(-half, 0, depth)
		var b := Vector3(half, 0, depth)
		var c := Vector3(ridge, rise, 0)
		var e := Vector3(-ridge, rise, 0)
		_shell.face(a, b, c, _roof, e)
		_shell.face(b, Vector3(half, 0, -depth), c, _roof.darkened(0.13))
		for i in range(1, ceili(depth / 0.48)):
			var t := i * 0.48 / depth
			var left := a.lerp(e, t) + Vector3.UP * 0.02
			var right := b.lerp(c, t) + Vector3.UP * 0.02
			var line := (e - a) * 0.009
			_detail.face(left, right, right + line, _roof.darkened(0.19), left + line)
	_shell.frame = base
	_detail.frame = base
	_shell.box(Vector3(0, h + rise + 0.1, 0), Vector3(ridge * 2 + 0.13, 0.16, 0.26), _roof)
	return ridge


func _flat(w: float, h: float, d: float) -> void:
	# The tavern has its own raised shopfront at the roof's front edge.
	# Stop the slab and side caps behind it, keeping the rear lip in place.
	var inset := .06 if _kind in ["moes", "king-toots"] else 0.
	var depth := d + .2 - inset
	_shell.box(Vector3(0, h + 0.056, -inset*.5), Vector3(w + 0.2, 0.1, depth), _roof.darkened(0.17))
	var exposed := _shell.eave
	_shell.eave = INF     # the mark of a roof would draw tiles on the soft edges
	_shell.edge = .01
	# The coping rests on the side walls. On a landmark it lies three centimetres into them.
	var wall := .37 if _kind in PLAIN else .40
	for side in [-1, 1]:
		var run := depth
		var cut := 0.0
		if _kind == "school-commons":
			# The school's own wall ends this roof on the west. Stop short of the classroom inside it.
			if side == -1:
				run = d*.5 - 1.5
			else:
				cut = .15
		_shell.box(Vector3(side * w / 2, h + .01 + wall / 2, -inset*.5 - (depth-run)*.5), Vector3(0.24, wall, run), _roof)
		if side == 1 and (_kind in Grammar.BARE_FRONTS or _kind == "plant-office"):
			continue     # the works stand against the south side of their office, and a coping would come through the wall
		_shell.box(Vector3(cut * .5, h + 0.2, side * d / 2), Vector3(w + 0.26 - cut, 0.38, 0.22), _roof)
		_shell.box(Vector3(cut * .5, h + 0.45, side * d / 2), Vector3(w + 0.34 - cut, 0.14, 0.37), CREAM)
	_shell.edge = 0.0
	_shell.eave = exposed
	# The boxes inside are for the shadow and for whoever is far off.
	var vent := Vector3(w * 0.25, h + 0.53, -d * 0.16)
	_shell.box(vent, Vector3(1.84, 0.95, 1.38), METAL)
	_shell.box(vent + Vector3.UP * 0.5, Vector3(1.98, 0.11, 1.51), METAL.lightened(0.32))
	_put(_detail, vent, &"cooler")
	for i in maxi(1, floori(d / 5)):
		var sky := Vector3(-w * 0.22, h + 0.17, d * 0.36 - i * 4.6)
		_shell.box(sky, Vector3(w * 0.28 - .02, 0.21, 1.55), METAL)
		if _kind == "kwik":
			# opening/garden.gd puts a frame of its own round these.
			_detail.box(sky + Vector3.UP * 0.14, Vector3(w * 0.28 - 0.17, 0.1, 1.4), Fittings.PANE)
		else:
			_put(_detail, sky, &"skylight", [w * 0.28])
	if _kind in PLAIN:
		_roofscape(w, h, d)


# Water tanks, stair heads and flues give each plain flat roof its own
# skyline. Everything stands in the clear strips between the existing
# vent (x .25w, z -.16d), the skylights (x < -.08w) and the parapets.
func _roofscape(w: float, h: float, d: float) -> void:
	h += .105     # the top of the slab
	var made := MADE_ROOFTOP.duplicate()
	made[_roof.lightened(.19)] = "painted_wood/y"     # the door of the stair head
	_made(made)
	if d >= 5.5:
		var chimney: bool = _kind in ["shop", "apartment"] and _rng.randf() < 0.5
		_put(_shell, Vector3(w / 2 - 0.95, h, -(d / 2 - 0.75)), &"stack" if chimney else &"flue")
	if w >= 9 and d >= 7:
		# the stair head, its door facing the middle of the roof
		_put(_shell, Vector3(0.3, h, -d * 0.3), &"stairs", [_wall.darkened(0.08), _roof])
	if w >= 9 and d >= 9 and (_kind != "shop" or _rng.randf() < 0.5):
		var at := Vector3(w * 0.3, h, d * 0.28)
		_put(_shell, at, &"tank", [_roof])
		_put(_detail, at, &"tank_iron", [_roof])


# `flush`: the roof ends at the wall. A board reaches from there to the gutter, or the sun shines down between them.
func _drain(outlet: Vector3, h: float, flush := false) -> void:
	var home := _kind in Grammar.HOMES
	var pipe := _line if home else METAL
	var made := MADE_DRAIN.duplicate()
	if home:
		made[_line] = "painted_metal"
	_made(made)
	var width := (0.45 - outlet.x) * 2 + (2 * Grammar.VERGE - .06 if home else .3)
	if _kind == "school-commons":
		width -= .3   # it ends at the school's wall
	var base := _shell.frame
	var toward := signf(outlet.z)
	# The gutter hangs from the fascia, so it moves out as the eaves do.
	var out: float = Grammar.EAVE - .165 if home else 0.0
	for side: float in [1.0, -1.0]:
		var z := side * (outlet.z + toward * out)
		if z > 0 and _kind == "plant-office":
			continue     # the inside of the works
		if z > 0 and _kind in Grammar.BARE_FRONTS:
			_shell.box(Vector3(0, h - 0.012, z-.155), Vector3(width, .10, .13), _roof)
			continue
		_shell.frame = base * Transform3D(Basis(Vector3.UP, 0.0 if z > 0 else PI), Vector3(0, h, z))
		_detail.frame = _shell.frame
		_shell.moulding(Vector3(-width / 2, 0, 0), width, Fittings.TROUGH, pipe, 1)     # a strap covers either end
		_put(_detail, Vector3.ZERO, &"gutter", [width, pipe.lightened(.2 if home else .4)])
		if flush:
			_shell.box(Vector3(0, -.022, -.165), Vector3(width, .10, .17), pipe.darkened(.25))
	_shell.frame = base * Transform3D(Basis(Vector3.UP, 0.0 if toward > 0 else PI), outlet)
	_detail.frame = _shell.frame
	# A thin plain pipe throws the shadow and is there from afar.
	_shell.sweep(Fittings.fall(h, out, .6), [pipe, Vector2(.052, .02), Vector2(.052, h - .2)], 6)
	_put(_detail, Vector3.ZERO, &"spout", [h, out, pipe])
	for y: float in [0.26, h * 0.49, h - (.52 if home else .35)]:
		var gap := .25     # to the wall
		if y < _pillar:
			# This pipe stands in front of a pilaster. Its straps are fixed to the foot, the shaft and the cap of that.
			y = .22 if y < .3 else minf(y, _pillar - .07)
			gap = .22 - (.066 if y < .3 else .072 if y > _pillar - .12 else .050)
		_put(_detail, Vector3.UP * y, &"strap", [pipe.darkened(.2) if home else INK, pipe, y < 2.2, gap])
	# The pipe stops just above its collar, and the roof water goes on to the street underground. It comes out of
	# the kerb (runoff/ironwork.gd).
	_put(_detail, Vector3.ZERO, &"collar")
	_shell.frame = base
	_detail.frame = base
	_made({})    # the drain is the last of every lot


# A cooling tower: slanted legs in front of the dark air inlet, a smooth waisted shell and a thick rim. The mark on
# it is painted by sky/cooling.gd, on a cone that is 6.055 wide at 29.65 and grows by .094 a metre. From 26.6 to 32.9
# the shell keeps three centimetres inside that.
func _tower(center: Vector3) -> void:
	var skin := Color("#9889a1")
	_shell.eave = INF     # smooth concrete, no tiles
	var waist := Fittings.flow([Vector3(8.1, 3, 0), Vector3(6.51, 11, 0), Vector3(5.73, 18, 0), Vector3(5.62, 24, 0),
			Vector3(5.735, 26.6, 0), Vector3(6.023, 29.65, 0), Vector3(6.325, 32.9, 0), Vector3(6.60, 35.8, 0)], 3)
	var stops := [INK, Vector2(7.7, 0), Vector2(7.9, 2.1), _roof, Vector2(8.42, 2.0), Vector2(8.5, 2.08),
			Vector2(8.5, 2.7), Vector2(8.42, 2.86), skin]
	for p in waist:
		stops.append(Vector2(p.x, p.y))
	stops.append_array([_roof, Vector2(7.0, 35.8), Vector2(7.08, 35.88), Vector2(7.08, 36.52), Vector2(7.0, 36.6),
			INK, Vector2(6.57, 36.6), Vector2(6.45, 36.4), Vector2(6.22, 31.3)])
	_shell.turn(center, Vector3.UP, stops, 64)
	for i in 32:
		var foot := Vector3.BACK.rotated(Vector3.UP, TAU * (i / 2) / 16) * 8.25
		var head := Vector3.BACK.rotated(Vector3.UP, TAU * (i / 2 + (.5 if i % 2 else -.5)) / 16) * 8.15
		_shell.strut(center + foot, center + head + Vector3.UP * 2.05, .16, skin.darkened(.1), 10)
	# Ribs stiffen the shell.
	for i in 16:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * (i + .5) / 16)
		var side := Vector3.UP.cross(out) * .16
		for j in waist.size() - 1:
			var low := center + out * (waist[j].x + .015) + Vector3.UP * waist[j].y
			var high := center + out * (waist[j + 1].x + .015) + Vector3.UP * waist[j + 1].y
			_shell.face(low - side, low + side, high + side, skin.darkened(0.07), high - side)
